extends Node2D
## Le pré : le chef, le feu de camp, la table et les étapes du méchoui.

const TILE := 16
const WORLD_TILES := Vector2i(48, 30)
const Recipe := preload("res://scripts/recipe.gd")
const TreeScene := preload("res://scenes/tree.tscn")
const IngredientScene := preload("res://scenes/ingredient.tscn")
const PigScene := preload("res://scenes/pig.tscn")
const PIG_CELL := Vector2i(36, 20)
const Plushies := preload("res://scripts/plushies.gd")
const Battle := preload("res://scripts/battle.gd")
const Invasion := preload("res://scripts/invasion.gd")
const GameOver := preload("res://scripts/game_over.gd")
const MenuScript := preload("res://scripts/menu.gd")
const Transition := preload("res://scripts/stage_transition.gd")
const BERLIN_DELAY := 3.5         ## secondes pour lire le dernier mot du chef avant le train pour Berlin
## Arbres où les pigeons pirates font leurs nids (des arbres décoratifs du pré).
const NEST_CELLS := [Vector2i(5, 14), Vector2i(22, 6), Vector2i(12, 19), Vector2i(35, 8)]
const BATTLE_SHADE := Color(0.88, 0.85, 0.95)
const MINIGAMES := {
	"dosage": preload("res://scripts/minigames/dosage.gd"),
	"basting": preload("res://scripts/minigames/basting.gd"),
	"cooking": preload("res://scripts/minigames/cooking.gd"),
	"tripods": preload("res://scripts/minigames/tripods.gd"),
	"fire": preload("res://scripts/minigames/fire.gd"),
	"stuffing": preload("res://scripts/minigames/stuffing.gd"),
	"cutting": preload("res://scripts/minigames/cutting.gd"),
	"table_setting": preload("res://scripts/minigames/table_setting.gd"),
	"claw": preload("res://scripts/minigames/claw.gd"),
	"stuff_pig": preload("res://scripts/minigames/stuff_pig.gd"),
	"quiz": preload("res://scripts/minigames/quiz.gd"),
}

var _near := {}  # stations où se trouve le joueur
var _minigame: MiniGame = null  # mini-jeu ouvert, s'il y en a un
var _pop_nodes := {}            # pièces de l'arc posées dans le pré : id -> noeud
var _battle: Node2D = null      # le combat contre les pigeons, s'il est en cours
var _in_cutscene := false
var _dialogue: GbDialogue
var _shade: CanvasModulate
var _joystick: Joystick

@onready var entities: Node2D = $Entities
@onready var dialogue_panel: PanelContainer = $UI/Dialogue
@onready var dialogue_label: Label = $UI/Dialogue/Label
@onready var objective_label: Label = $UI/Hud/Objective
@onready var bag_label: Label = $UI/Hud/Bag
@onready var action_box: Control = $UI/ActionBox
@onready var action_button: Button = $UI/ActionBox/Action
@onready var progress_bar: ProgressBar = $UI/ActionBox/Progress
@onready var end_panel: Control = $UI/End
@onready var sound_button: Button = $UI/Sound
@onready var vibration_button: Button = $UI/Vibration


func _ready() -> void:
	Game.current_stage = "meadow"
	var world_size := WORLD_TILES * TILE
	$Ground.region_rect = Rect2(Vector2.ZERO, world_size)
	var cam: Camera2D = $Entities/Player/Camera2D
	cam.limit_right = world_size.x
	cam.limit_bottom = world_size.y
	_plant_trees()
	_build_walls(world_size)

	for station in get_tree().get_nodes_in_group("station"):
		station.player_entered.connect(_on_station_entered)
		station.player_exited.connect(_on_station_exited)
	Game.inventory_changed.connect(_refresh_ui)
	Game.progress_changed.connect(_refresh_ui)
	Game.step_changed.connect(_on_step_changed)
	Game.pops_changed.connect(func() -> void: _sync_pops.call_deferred(true))
	action_button.pressed.connect(_on_action)
	$UI/End/Box/Restart.pressed.connect(_on_restart)
	_add_berlin_button()
	sound_button.pressed.connect(_on_sound_toggled)
	vibration_button.pressed.connect(_on_vibration_toggled)

	_add_version_label()
	_add_end_collection()
	dialogue_panel.hide()
	dialogue_panel.offset_left = 96.0  # à droite du joystick
	_joystick = Joystick.new()
	$UI.add_child(_joystick)
	$UI.move_child(_joystick, 0)  # sous les boutons et les dialogues
	$Entities/Player.joystick = _joystick
	if Game.player_position != null:  # partie sauvegardée : on reprend au même endroit
		$Entities/Player.global_position = Game.player_position
		cam.reset_smoothing()
	_shade = CanvasModulate.new()
	add_child(_shade)
	_dialogue = GbDialogue.new()
	$UI.add_child(_dialogue)
	_spawn_step_objects()
	_sync_pops(false)
	if Game.step().get("battle", false):
		_start_defense.call_deferred(not Game.skip_intro)
	_refresh_ui()


func _unhandled_input(event: InputEvent) -> void:
	# Clavier : Espace ou Entrée font la même chose que le bouton d'action.
	if event.is_action_pressed("ui_accept") and action_box.visible and _minigame == null:
		_on_action()


func _plant_trees() -> void:
	# Bordure d'arbres pour fermer le monde.
	for x in WORLD_TILES.x:
		_add_tree(Vector2i(x, 0))
		_add_tree(Vector2i(x, WORLD_TILES.y - 1))
	for y in range(1, WORLD_TILES.y - 1):
		_add_tree(Vector2i(0, y))
		_add_tree(Vector2i(WORLD_TILES.x - 1, y))
	# Quelques arbres décoratifs.
	for cell in [Vector2i(8, 6), Vector2i(9, 6), Vector2i(15, 17), Vector2i(22, 6),
			Vector2i(29, 20), Vector2i(30, 20), Vector2i(35, 8), Vector2i(12, 19),
			Vector2i(40, 24), Vector2i(41, 24), Vector2i(24, 21), Vector2i(5, 14)]:
		_add_tree(cell)


## Murs invisibles sur toute la bordure d'arbres : les boîtes de collision des arbres
## laissent des trous entre elles, assez grands pour que le cochon (ou le joueur) passe.
func _build_walls(world_size: Vector2) -> void:
	const MARGIN := 64.0  # les murs débordent vers l'extérieur, pour ne rien laisser filer
	var walls := StaticBody2D.new()
	walls.name = "Walls"
	for rect in [
		Rect2(-MARGIN, -MARGIN, world_size.x + 2 * MARGIN, MARGIN + TILE),          # haut
		Rect2(-MARGIN, world_size.y - TILE, world_size.x + 2 * MARGIN, MARGIN + TILE),  # bas
		Rect2(-MARGIN, -MARGIN, MARGIN + TILE, world_size.y + 2 * MARGIN),          # gauche
		Rect2(world_size.x - TILE, -MARGIN, MARGIN + TILE, world_size.y + 2 * MARGIN),  # droite
	]:
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		var collision := CollisionShape2D.new()
		collision.shape = shape
		collision.position = rect.get_center()
		walls.add_child(collision)
	add_child(walls)


func _add_tree(cell: Vector2i) -> void:
	var tree := TreeScene.instantiate()
	tree.position = _cell_center(cell)
	$Entities/Trees.add_child(tree)


func _cell_center(cell: Vector2i) -> Vector2:
	return Vector2(cell * TILE) + Vector2(TILE, TILE) / 2.0


## Fait apparaître les objets (et le cochon) de l'étape en cours,
## sauf ceux déjà ramassés avant la dernière sauvegarde.
func _spawn_step_objects() -> void:
	var step := Game.step()
	var spawns: Array = step.get("spawns", [])
	for i in spawns.size():
		if i in Game.picked:
			continue
		var ingredient := IngredientScene.instantiate()
		ingredient.item_name = spawns[i][0]
		ingredient.spawn_index = i
		ingredient.position = _cell_center(spawns[i][1])
		entities.add_child(ingredient)
	if step.get("id", "") == "arc":
		Game.ensure_gear()  # pièces de l'arc manquantes : elles apparaissent près du feu de camp
	if step.get("pig", false) and not Game.has_item("cochon"):
		var pig := PigScene.instantiate()
		pig.position = _cell_center(PIG_CELL)
		entities.add_child(pig)


func _on_station_entered(station_id: String) -> void:
	_near[station_id] = true
	var before := Game.step_index
	if Game.deliver(station_id) > 0:
		Sfx.play("deliver")
	if Game.step_index == before:  # sinon _on_step_changed a déjà parlé
		_show_dialogue(_station_text(station_id))
	_refresh_ui()


func _on_station_exited(station_id: String) -> void:
	_near.erase(station_id)
	if _near.is_empty():
		dialogue_panel.hide()
	_refresh_ui()


func _on_step_changed() -> void:
	if Game.step_index > 0:  # pas au moment de « Rejouer »
		Sfx.play("finish" if Game.is_finished() else "step_done", 0.0)
	# Différé : l'étape peut se terminer pendant un signal de la physique,
	# où l'on n'a pas le droit d'ajouter des zones de collision.
	_spawn_step_objects.call_deferred()
	if Game.step().get("battle", false):
		_start_defense.call_deferred(true)
		return
	var text := ""
	if Game.step_index > 0:
		text = Recipe.STEPS[Game.step_index - 1]["done"]
		if Game.barbu and Recipe.STEPS[Game.step_index - 1]["id"] == "deguster":
			text += "\nLe Barbu : Le meilleur méchoui de la galaxie ! Merci pour les câlins !"
	for station_id in _near:
		var next := _station_text(station_id)
		if next != "":
			text += "\n" + next
	_show_dialogue(text)
	_refresh_ui()
	if Game.is_finished() and Game.step_index > 0:  # le méchoui vient de se terminer : en route pour Berlin
		_go_to_berlin_soon()


## Le méchoui est fini : on laisse lire le dernier mot du chef, puis le train de nuit part pour Berlin.
func _go_to_berlin_soon() -> void:
	await get_tree().create_timer(BERLIN_DELAY).timeout
	if is_inside_tree() and Game.is_finished():
		go_to_berlin()


## Le petit train de nuit, puis Berlin (la rue, ou le club si elle y était déjà entrée).
func go_to_berlin() -> void:
	if get_tree().root.get_children().any(func(n): return n.get_script() == Transition):
		return
	Game.save_game()
	var rating := Game.rating()
	var transition: CanvasLayer = Transition.new()
	transition.title = "Méchoui terminé !"
	transition.subtitle = "%d étoiles sur %d · %s" % [rating[0], rating[1], rating[2]]
	transition.destination = "Direction Berlin pour une nuit techno…"
	transition.next_scene = MenuScript.berlin_scene()
	get_tree().root.add_child(transition)


## Pièces de l'arc jaillies (Game.pops) : on fait apparaître celles qui manquent dans le pré.
## live : elles viennent de jaillir de l'objet ramassé, elles font un petit bond.
func _sync_pops(live: bool) -> void:
	var ids := {}
	for pop in Game.pops:
		ids[pop["id"]] = true
		if _pop_nodes.has(pop["id"]) and is_instance_valid(_pop_nodes[pop["id"]]):
			continue
		var ingredient := IngredientScene.instantiate()
		ingredient.item_name = pop["item"]
		ingredient.pop_id = pop["id"]
		var start := _cell_center(Vector2i(pop["cell"][0], pop["cell"][1]))
		# Elle retombe assez loin pour qu'on la voie bondir, du côté opposé au joueur.
		var side := -1.0 if $Entities/Player.position.x > start.x else 1.0
		if start.x + side * 28 < 24 or start.x + side * 28 > WORLD_TILES.x * 16 - 24:
			side = -side
		var land := start + Vector2(side * 28, 10)
		ingredient.position = land
		entities.add_child(ingredient)
		_pop_nodes[pop["id"]] = ingredient
		if live:  # elle jaillit de l'objet ramassé et retombe à côté
			var sprite: Node2D = ingredient.get_node("Sprite2D")
			ingredient.position = start
			ingredient.monitoring = false  # pas ramassée pendant le bond
			var tween := ingredient.create_tween().set_parallel()
			tween.tween_property(ingredient, "position", land, 0.45)
			tween.tween_property(sprite, "position:y", sprite.position.y - 14, 0.22).set_ease(Tween.EASE_OUT)
			tween.chain().tween_property(sprite, "position:y", sprite.position.y, 0.23).set_ease(Tween.EASE_IN)
			tween.chain().tween_callback(func() -> void: ingredient.monitoring = true)
			Sfx.play("pickup", 0.2)
	for id in _pop_nodes.keys():
		if not ids.has(id):
			if is_instance_valid(_pop_nodes[id]):
				_pop_nodes[id].queue_free()
			_pop_nodes.erase(id)


# --- Défense du repas ---------------------------------------------------------

func _meal_point() -> Vector2:
	return $Entities/Table.position + Vector2(0, -16)


func _nest_points() -> Array:
	return NEST_CELLS.map(func(cell: Vector2i) -> Vector2: return _cell_center(cell) + Vector2(0, -9))


## L'invasion (cinématique), puis le combat. intro : false pour « Réessayer le combat ».
func _start_defense(intro: bool) -> void:
	if _battle != null or _in_cutscene:
		return
	Game.skip_intro = false
	dialogue_panel.hide()
	var guardians := Battle.guardian_list(Game.plushies)
	var camp: Node2D = $Entities/Camp
	var egg = camp.egg.global_position if Game.is_done("couver") and not Game.barbu else null
	if intro:
		_in_cutscene = true
		$Entities/Player.set_frozen(true)
		_refresh_ui()
		var scene := Invasion.new()
		scene.z_index = 20
		scene.meal_point = _meal_point()
		scene.nest_points = _nest_points()
		scene.guardian_ids = guardians
		scene.guard_spots = Battle.GUARD_SPOTS
		scene.dialogue = _dialogue
		scene.shade = _shade
		add_child(scene)
		scene.play()
		await scene.finished
		_in_cutscene = false
		$Entities/Player.set_frozen(false)
	else:
		_shade.color = BATTLE_SHADE
	_battle = Battle.new()
	add_child(_battle)
	_battle.setup(_meal_point(), _nest_points(), guardians, Game.arrows, $Entities/Player,
			Game.golden_egg, egg, Game.barbu)
	_battle.dish = $Entities/Table/Dish
	_battle.camp = camp
	_battle.build_hud($UI)
	_battle.won.connect(_on_battle_won)
	_battle.lost.connect(_on_battle_lost)
	_battle.egg_hatching.connect(_on_egg_hatching)
	_refresh_ui()


## L'œuf d'or éclot près du feu : la caméra y va, le Barbu sort, puis le combat reprend.
func _on_egg_hatching() -> void:
	_in_cutscene = true
	$Entities/Player.set_frozen(true)
	_refresh_ui()
	var camp: Node2D = $Entities/Camp
	var cam: Camera2D = $Entities/Player/Camera2D
	var to_egg: Vector2 = camp.egg.global_position - $Entities/Player.global_position
	await create_tween().tween_property(cam, "offset", to_egg, 0.8).set_trans(Tween.TRANS_SINE).finished
	var scene := Invasion.new()
	scene.z_index = 20
	scene.dialogue = _dialogue
	scene.shade = _shade
	add_child(scene)
	camp.egg_hatching = true
	scene.play_hatch(camp.egg)
	await scene.finished
	Game.hatch_barbu()
	_battle.spawn_barbu(camp.egg.global_position + Vector2(18, 12))
	await create_tween().tween_property(cam, "offset", Vector2.ZERO, 0.6).set_trans(Tween.TRANS_SINE).finished
	_in_cutscene = false
	$Entities/Player.set_frozen(false)
	_battle.paused = false
	_refresh_ui()


func _on_battle_won() -> void:
	_battle.remove_hud()
	_in_cutscene = true
	_refresh_ui()
	await get_tree().create_timer(0.5).timeout  # le temps de voir le « K.O. ! »
	$Entities/Player.set_frozen(true)
	var scene := Invasion.new()
	scene.z_index = 20
	scene.meal_point = _meal_point()
	scene.dialogue = _dialogue
	scene.shade = _shade
	add_child(scene)
	scene.play_victory(_battle.knockout_pos, _battle.barbu != null)
	await scene.finished
	_battle.queue_free()
	_battle = null
	_in_cutscene = false
	$Entities/Player.set_frozen(false)
	Game.win_battle()


## Le méchoui est dévoré : écran de défaite, la caméra se rapproche du plat vide.
func _on_battle_lost() -> void:
	_battle.remove_hud()
	_in_cutscene = true
	$Entities/Player.set_frozen(true)
	dialogue_panel.hide()
	_refresh_ui()
	var cam: Camera2D = $Entities/Player/Camera2D
	var tween := create_tween().set_parallel()
	tween.tween_property(cam, "zoom", Vector2(1.6, 1.6), 3.0).set_trans(Tween.TRANS_SINE)
	tween.tween_property(cam, "offset", _meal_point() - $Entities/Player.global_position, 3.0).set_trans(Tween.TRANS_SINE)
	for node in [$UI/Hud, sound_button, vibration_button, $UI/Version]:
		node.hide()
	var screen := GameOver.new()
	$UI.add_child(screen)
	screen.retry.connect(func() -> void:
		Game.skip_intro = true
		get_tree().reload_current_scene())
	screen.restart.connect(_on_restart)


func _on_action() -> void:
	for station_id in _near:
		if Game.can_act(station_id):
			if Game.step().has("minigame"):
				_open_minigame(Game.step()["minigame"])
			else:
				Sfx.play(Game.step().get("sound", ""))
				Game.act()
			return


func _open_minigame(minigame_id: String) -> void:
	_minigame = MINIGAMES[minigame_id].new()
	_minigame.done.connect(_on_minigame_done)
	$UI.add_child(_minigame)
	$Entities/Player.set_frozen(true)
	dialogue_panel.hide()
	_refresh_ui()


## Numéro de version, en petit sous les boutons du son et du vibreur.
func _add_version_label() -> void:
	var label := Label.new()
	label.name = "Version"
	label.text = "v%s" % ProjectSettings.get_setting("application/config/version", "?")
	label.add_theme_font_size_override("font_size", 8)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 3)
	label.modulate = Color(1, 1, 1, 0.75)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.anchor_left = 1.0
	label.anchor_right = 1.0
	label.offset_left = -62.0
	label.offset_right = -7.0
	label.offset_top = 44.0
	label.offset_bottom = 56.0
	$UI.add_child(label)
	# Retour au menu des niveaux (la partie est sauvegardée).
	var menu := Button.new()
	menu.name = "Menu"
	menu.text = "Menu"
	menu.focus_mode = Control.FOCUS_NONE
	menu.add_theme_font_size_override("font_size", 10)
	menu.add_to_group("touch_ui")
	menu.anchor_left = 1.0
	menu.anchor_right = 1.0
	menu.offset_left = -62.0
	menu.offset_right = -6.0
	menu.offset_top = 57.0
	menu.offset_bottom = 75.0
	menu.pressed.connect(func() -> void:
		Game.save_game()
		get_tree().change_scene_to_file("res://scenes/menu.tscn"))
	$UI.add_child(menu)


## Écran de fin : « Direction Berlin », à côté de « Rejouer ».
func _add_berlin_button() -> void:
	var restart: Button = $UI/End/Box/Restart
	var row := HBoxContainer.new()
	row.name = "Buttons"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	var box: VBoxContainer = $UI/End/Box
	box.add_child(row)
	box.move_child(row, restart.get_index())
	restart.reparent(row)
	var berlin := Button.new()
	berlin.name = "Berlin"
	berlin.text = "Direction Berlin"
	berlin.custom_minimum_size = restart.custom_minimum_size
	berlin.focus_mode = Control.FOCUS_NONE
	berlin.add_theme_font_size_override("font_size", 11)
	berlin.pressed.connect(go_to_berlin)
	row.add_child(berlin)


## Écran de fin : la collection de peluches, au-dessus de « Rejouer ».
func _add_end_collection() -> void:
	var box: VBoxContainer = $UI/End/Box
	var collection := HBoxContainer.new()
	collection.name = "Collection"
	collection.alignment = BoxContainer.ALIGNMENT_CENTER
	collection.add_theme_constant_override("separation", 4)
	box.add_child(collection)
	box.move_child(collection, box.get_node("Buttons").get_index())


## stars < 0 : mini-jeu quitté avant la fin (« Plus tard » à la pince) ; l'étape reste à faire.
func _on_minigame_done(stars: int) -> void:
	_minigame.queue_free()
	_minigame = null
	$Entities/Player.set_frozen(false)
	if stars >= 0:
		Game.finish_minigame(stars)
	_refresh_ui()


## Écran de fin : les étoiles de chaque mini-jeu et l'appréciation du méchoui.
func _fill_end_panel() -> void:
	var rating := Game.rating()
	$UI/End/Box/Title.text = "Bon appétit ! %s" % rating[2]
	$UI/End/Box/Text.text = "Le méchoui de cochon de lait est prêt : %d étoiles sur %d." % [rating[0], rating[1]]
	var scores: VBoxContainer = $UI/End/Box/Scores
	for child in scores.get_children():
		child.queue_free()
	# Deux colonnes « nom + étoiles », pour que les 7 mini-jeux tiennent sur l'écran du téléphone.
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 1)
	scores.add_child(grid)
	for step in Recipe.STEPS:
		if not step.has("rating"):
			continue
		var name_label := Label.new()
		name_label.text = step["rating"]
		name_label.add_theme_font_size_override("font_size", 10)
		name_label.custom_minimum_size = Vector2(62, 0)
		grid.add_child(name_label)
		grid.add_child(MiniGame.star_row(Game.scores.get(step["id"], 0), 3, 1))
	# Les peluches gagnées à la pince.
	var collection: HBoxContainer = $UI/End/Box/Collection
	for child in collection.get_children():
		child.queue_free()
	if Game.barbu:  # le Barbu, né de l'œuf d'or, à côté des peluches
		var portrait := AtlasTexture.new()
		portrait.atlas = load("res://assets/sprites/barbu.png")
		portrait.region = Rect2(32, 0, 16, 16)
		var icon := TextureRect.new()
		icon.texture = portrait
		icon.custom_minimum_size = Vector2(20, 20)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		collection.add_child(icon)
	for id in Plushies.ORDER:
		var count: int = Game.plushies.get(id, 0)
		if count <= 0:
			continue
		var icon := TextureRect.new()
		icon.texture = Plushies.texture(id)
		icon.custom_minimum_size = Vector2(20, 20)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		collection.add_child(icon)
		var label := Label.new()
		label.text = "x%d" % count
		label.add_theme_font_size_override("font_size", 9)
		collection.add_child(label)


func _on_sound_toggled() -> void:
	Game.set_sound_on(not Game.sound_on)
	Sfx.apply_mute()
	_refresh_ui()


func _on_vibration_toggled() -> void:
	Game.set_vibration_on(not Game.vibration_on)
	Sfx.vibrate([30, 0.5])  # pour sentir que c'est réactivé
	_refresh_ui()


func _on_restart() -> void:
	Game.reset()
	get_tree().reload_current_scene()


## Ce qui s'affiche quand le joueur est à une station.
func _station_text(station_id: String) -> String:
	if Game.is_finished():
		return "Chef : Merci pour ce délicieux méchoui !" if station_id == "chef" else ""
	var step := Game.step()
	if step["station"] != station_id:
		return step["chef"] if station_id == "chef" else ""
	if not Game.needs_met():
		if Game.delivered.is_empty():
			return step["chef"] if station_id == "chef" else "Il faut : %s." % Recipe.describe(Game.missing())
		return "Il manque encore : %s." % Recipe.describe(Game.missing())
	if Game.barbu and step["id"] == "deguster":
		return step.get("act", "") + "\nLe Barbu : Je t'ai gardé une place ! Ça sent rudement bon…"
	return step.get("act", "")


func _show_dialogue(text: String) -> void:
	dialogue_label.text = text.strip_edges()
	# Pendant l'invasion et le combat, seule la boîte façon Game Boy parle.
	dialogue_panel.visible = dialogue_label.text != "" and not _in_cutscene and _battle == null


func _refresh_ui() -> void:
	if Game.is_finished():
		objective_label.text = "Le méchoui est prêt !"
	else:
		var step := Game.step()
		objective_label.text = "Étape %d/%d · %s : %s" % [
			Game.step_number(), Game.step_count(), step["title"], step["goal"]]
	var bag := Recipe.describe(Game.carried())
	bag_label.text = "Sac : %s" % (bag if bag != "" else "rien")

	var acting := false
	for station_id in _near:
		acting = acting or Game.can_act(station_id)
	acting = acting and _minigame == null and not _in_cutscene
	action_box.visible = acting
	if acting:
		action_button.text = Game.step()["action"]
		progress_bar.max_value = Game.gestures_needed()
		progress_bar.value = Game.gestures
	if Game.is_finished() and not end_panel.visible:
		_fill_end_panel()
	end_panel.visible = Game.is_finished() and _minigame == null
	_joystick.visible = _minigame == null and not _in_cutscene and not end_panel.visible
	sound_button.text = "Son : oui" if Game.sound_on else "Son : non"
	vibration_button.text = "Vibreur : oui" if Game.vibration_on else "Vibreur : non"
