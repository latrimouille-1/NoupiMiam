class_name BerlinStage
extends Node2D
## Ce que la rue de Berlin et le club ont en commun : le joystick, la bande qui suit l'héroïne,
## les dialogues Game Boy, l'objectif en haut, le bouton d'action près du lieu de l'étape en cours,
## et les mini-jeux. La scène doit avoir $Entities/Player et $UI (Objective, Menu, Sound, Version).

const Story := preload("res://scripts/berlin_story.gd")
const Plushies := preload("res://scripts/plushies.gd")
const BARBU := preload("res://assets/sprites/barbu.png")
const HUNTER := preload("res://assets/sprites/hero_hunter.png")
const FOLLOW_GAP := 14.0
const SPOT_RADIUS := 26.0
const MINIGAMES := {
	"busker": preload("res://scripts/minigames/busker.gd"),
	"graffiti": preload("res://scripts/minigames/graffiti.gd"),
	"bouncer": preload("res://scripts/minigames/bouncer.gd"),
	"dance": preload("res://scripts/minigames/dance.gd"),
	"dj": preload("res://scripts/minigames/dj.gd"),
	"cloakroom": preload("res://scripts/minigames/cloakroom.gd"),
}

var place := ""                    ## "street" ou "club"
var followers: Array[Follower] = []
var spots := {}                    ## id -> position du lieu où l'on lance le mini-jeu
var beat := 0.0                    ## temps de la musique, en battements
var _trail: Array[Vector2] = []
var _dialogue: GbDialogue
var _joystick: Joystick
var _talking := false
var _minigame: MiniGame = null
var action_button: TouchButton

@onready var entities: Node2D = $Entities
@onready var player: CharacterBody2D = $Entities/Player
@onready var objective: Label = $UI/Objective


## À appeler dans _ready() de la scène, une fois le décor posé.
func setup_stage(stage_place: String, world_size: Vector2, start: Vector2, saved) -> void:
	place = stage_place
	Game.current_stage = "berlin" if place == "street" else "club"
	var cam: Camera2D = player.get_node("Camera2D")
	cam.limit_right = int(world_size.x)
	cam.limit_bottom = int(world_size.y)
	player.surface = "concrete"
	player.show_bow = false
	if Game.berlin_done("cloakroom"):
		player.set_outfit(HUNTER)
	player.global_position = start if saved == null else saved
	cam.reset_smoothing()

	_joystick = Joystick.new()
	$UI.add_child(_joystick)
	$UI.move_child(_joystick, 0)
	player.joystick = _joystick
	action_button = TouchButton.new()
	action_button.font_size = 12
	action_button.anchor_left = 1.0
	action_button.anchor_right = 1.0
	action_button.anchor_top = 1.0
	action_button.anchor_bottom = 1.0
	action_button.offset_left = -100
	action_button.offset_right = -10
	action_button.offset_top = -74
	action_button.offset_bottom = -44
	action_button.pressed.connect(_on_action)
	action_button.hide()
	$UI.add_child(action_button)
	_dialogue = GbDialogue.new()
	$UI.add_child(_dialogue)
	$UI/Menu.pressed.connect(_on_menu)
	$UI/Sound.pressed.connect(func() -> void:
		Game.set_sound_on(not Game.sound_on)
		Sfx.apply_mute()
		_refresh_sound())
	_refresh_sound()
	var version: String = ProjectSettings.get_setting("application/config/version", "?")
	$UI/Version.text = "v%s" % version
	_spawn_followers()
	refresh_objective()


func _refresh_sound() -> void:
	$UI/Sound.text = "Son : %s" % ("oui" if Game.sound_on else "non")


func _on_menu() -> void:
	Game.save_game()
	get_tree().change_scene_to_file("res://scenes/menu.tscn")


## L'objectif en haut de l'écran : l'étape en cours de Berlin.
func refresh_objective() -> void:
	if Game.berlin_finished():
		var rating: Array = Game.berlin_rating()
		objective.text = "Nuit techno terminée : %d/%d étoiles ! Danse tant que tu veux, ou touche « Menu »." % rating
		return
	var step := Game.berlin_step()
	objective.text = "Étape %d/%d · %s : %s" % [Game.berlin_index + 1, Story.STEPS.size(), step["title"], step["goal"]]


# --- Chaque image -----------------------------------------------------------------

func _process(delta: float) -> void:
	_record_trail()
	for i in followers.size():
		followers[i].target = _trail_point((i + 1) * FOLLOW_GAP)
	_update_action()


## Le bouton d'action apparaît près du lieu de l'étape en cours.
func _update_action() -> void:
	var spot := current_spot()
	var show := spot != "" and not _talking and _minigame == null \
			and player.global_position.distance_to(spots[spot]) <= SPOT_RADIUS
	action_button.visible = show
	if show:
		action_button.text = action_text()


## Le texte du bouton d'action (à redéfinir pour un bouton propre à la scène, comme « Entrer »).
func action_text() -> String:
	return Game.berlin_step().get("action", "Action")


## Le lieu de l'étape en cours, s'il est dans cette scène ; sinon "".
func current_spot() -> String:
	var step := Game.berlin_step()
	if step.get("place", "") != place or not step.has("spot") or not spots.has(step["spot"]):
		return ""
	return step["spot"]


func _on_action() -> void:
	var step := Game.berlin_step()
	if current_spot() == "" or _talking:
		return
	if step.get("talk", "") != "":
		await say([_line(step["talk"])])
	open_minigame(step["minigame"])


## « Nom : texte » devient [NOM, texte] pour la boîte de dialogue.
static func _line(text: String) -> Array:
	var cut := text.find(" : ")
	if cut > 0 and cut < 24:
		return [text.substr(0, cut).to_upper(), text.substr(cut + 3)]
	return ["", text]


func open_minigame(id: String) -> void:
	_minigame = MINIGAMES[id].new()
	_minigame.done.connect(_on_minigame_done)
	$UI.add_child(_minigame)
	player.set_frozen(true)
	_joystick.release()
	_show_hud(false)
	minigame_opened(id)


## Le décor de l'écran (objectif, boutons, joystick) se cache derrière les mini-jeux.
func _show_hud(on: bool) -> void:
	for n in ["Objective", "Menu", "Sound", "Version"]:
		$UI.get_node(n).visible = on
	_joystick.visible = on


## À redéfinir : un mini-jeu vient de s'ouvrir (pour couper la musique, par exemple).
func minigame_opened(_id: String) -> void:
	pass


func _on_minigame_done(stars: int) -> void:
	_minigame.queue_free()
	_minigame = null
	player.set_frozen(false)
	_show_hud(true)
	var step := Game.berlin_step()
	Game.finish_berlin_step(stars)
	refresh_objective()
	minigame_closed(step["id"])
	if step.get("done", "") != "":
		await say([_line(step["done"])])
	step_done(step["id"])


## À redéfinir : le mini-jeu est fermé (avant le texte de fin d'étape).
func minigame_closed(_id: String) -> void:
	pass


## À redéfinir : une étape vient de se terminer (après son texte de fin).
func step_done(_id: String) -> void:
	pass


# --- Dialogues ---------------------------------------------------------------------

func say(lines: Array) -> void:
	_talking = true
	player.set_frozen(true)
	_joystick.release()
	_dialogue.play(lines)
	await _dialogue.finished
	player.set_frozen(false)
	_talking = false


## Une petite bulle de texte qui s'envole au-dessus de quelqu'un.
func bubble(who: Node2D, text: String, color := Color.WHITE) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 8)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 3)
	label.position = who.global_position + Vector2(-22, -34)
	label.z_index = 20
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	label.material = unshaded  # lisible dans la nuit
	add_child(label)
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", label.position.y - 8.0, 1.6)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.6).set_delay(1.0)
	tween.tween_callback(label.queue_free)
	return label


# --- La bande : peluches et Barbu à la trace --------------------------------------

func _spawn_followers() -> void:
	var crew: Array = []
	if Game.crew_barbu:
		crew.append([BARBU, 4, 1.0])
	for id in Plushies.ORDER:
		if Game.crew_plushies.get(id, 0) > 0:
			crew.append([Plushies.texture(id), 1, 0.7])
	_trail.clear()
	for i in crew.size() * int(FOLLOW_GAP) + 2:  # au départ, la bande est alignée derrière elle
		_trail.append(player.global_position + Vector2(float(crew.size() * FOLLOW_GAP - i), 0))
	for i in crew.size():
		var f := Follower.new()
		f.setup(crew[i][0], crew[i][1], crew[i][2])
		f.position = _trail_point((i + 1) * FOLLOW_GAP)
		f.set_meta("barbu", i == 0 and Game.crew_barbu)
		entities.add_child(f)
		followers.append(f)


func _record_trail() -> void:
	var pos := player.global_position
	if _trail.is_empty() or _trail[-1].distance_to(pos) >= 1.0:
		_trail.append(pos)
		if _trail.size() > 400:
			_trail.pop_front()


## Le point du chemin à cette distance derrière l'héroïne.
func _trail_point(distance: float) -> Vector2:
	var left := distance
	for i in range(_trail.size() - 1, 0, -1):
		var seg := _trail[i].distance_to(_trail[i - 1])
		if seg >= left:
			return _trail[i].lerp(_trail[i - 1], left / seg)
		left -= seg
	return _trail[0] if not _trail.is_empty() else player.global_position


## Un objet du décor dans les entités (triées par hauteur), avec un petit pied solide.
func prop(pos: Vector2, foot: Vector2, draw: Callable) -> Node2D:
	var body := StaticBody2D.new()
	body.position = pos
	var shape := RectangleShape2D.new()
	shape.size = foot
	var collision := CollisionShape2D.new()
	collision.shape = shape
	collision.position = Vector2(0, -foot.y / 2.0)
	body.add_child(collision)
	var art := Node2D.new()
	art.draw.connect(draw.bind(art))
	body.add_child(art)
	entities.add_child(body)
	return body


## Des murs (rectangles) dans un seul corps statique.
func walls(rects: Array) -> void:
	var body := StaticBody2D.new()
	body.name = "Walls"
	for rect in rects:
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		var collision := CollisionShape2D.new()
		collision.shape = shape
		collision.position = rect.get_center()
		body.add_child(collision)
	add_child(body)
