extends Node2D
## Niveau 2 : Berlin la nuit. Béton, rues, un Späti, le métro, et le club techno « le Bunker »
## dont on entend les basses à travers les murs. Les peluches et le Barbu (s'il est né au pré)
## suivent l'héroïne. Pour l'instant on explore : le club n'ouvre pas encore ses portes.

const City := preload("res://scripts/berlin_city.gd")
const Plushies := preload("res://scripts/plushies.gd")
const LAMP := preload("res://assets/sprites/lamp.png")
const CLUBBERS := preload("res://assets/sprites/clubbers.png")
const BOUNCER := preload("res://assets/sprites/bouncer.png")
const BARBU := preload("res://assets/sprites/barbu.png")
const TILE := 16
const BPM := 128.0
const START := Vector2(120, 330)          ## sortie du métro
const NIGHT := Color(0.42, 0.42, 0.62)
const LAMPS := [Vector2(40, 116), Vector2(136, 116), Vector2(232, 116), Vector2(424, 116), Vector2(520, 116),
		Vector2(632, 116), Vector2(728, 116), Vector2(56, 214), Vector2(200, 214), Vector2(440, 214),
		Vector2(600, 214), Vector2(312, 300), Vector2(392, 300), Vector2(312, 430), Vector2(392, 430)]
const QUEUE := [Vector2(566, 402), Vector2(548, 406), Vector2(530, 401), Vector2(512, 405), Vector2(494, 400), Vector2(476, 404)]
const BOUNCER_POS := Vector2(614, 396)
const FOLLOW_GAP := 14.0                  ## distance entre deux compagnons sur le chemin
const CLUB_EAR := 170.0                   ## plus près que ça du club, tout le monde danse
const REFUSE_EVERY := 9.0                 ## toutes les 9 s, le videur refoule le premier de la file
const PITCH_COOLDOWN := 30.0              ## son grand discours à l'héroïne, pas plus d'une fois toutes les 30 s
const OBJECTIVE_GO := "Berlin, la nuit · Le club techno « le Bunker » est en bas à droite : va parler au videur, devant la porte violette."
const OBJECTIVE_END := "Berlin : fin pour l'instant · Le videur ne te laissera pas entrer avant la prochaine version (mini-jeux, club et vampires à venir). Touche « Menu » pour revenir."

var followers: Array[Follower] = []
var beat := 0.0                           ## temps de la musique, en battements
var _trail: Array[Vector2] = []           ## le chemin de l'héroïne, du plus ancien au plus récent
var _clubbers: Array[Sprite2D] = []
var _music: AudioStreamPlayer2D
var _neon: Node2D
var _city: Node2D
var _dialogue: GbDialogue
var _joystick: Joystick
var _talking := false
var _guard: Sprite2D
var _refuse_timer := REFUSE_EVERY
var _pitch_cooldown := 0.0               ## secondes avant qu'il refasse son discours à l'héroïne
var _notes: Array = []                    # notes de musique qui s'envolent du club : [position, âge]
var _note_timer := 0.0

@onready var entities: Node2D = $Entities
@onready var player: CharacterBody2D = $Entities/Player
@onready var objective: Label = $UI/Objective


func _ready() -> void:
	Game.current_stage = "berlin"
	_city = City.new()
	add_child(_city)
	move_child(_city, 0)
	var size := City.world_size()
	var cam: Camera2D = player.get_node("Camera2D")
	cam.limit_right = int(size.x)
	cam.limit_bottom = int(size.y)
	player.surface = "concrete"
	player.show_bow = false
	_build_walls(size)
	_place_props()
	_place_club_people()
	_add_lights()
	var shade := CanvasModulate.new()
	shade.color = NIGHT
	add_child(shade)
	_music = AudioStreamPlayer2D.new()
	_music.stream = Sfx.stream("techno_outside")
	_music.position = City.CLUB_DOOR.get_center()
	_music.max_distance = 700.0
	_music.attenuation = 1.6
	add_child(_music)
	_music.play()

	_joystick = Joystick.new()
	$UI.add_child(_joystick)
	$UI.move_child(_joystick, 0)
	player.joystick = _joystick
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
	objective.text = OBJECTIVE_END if Game.berlin_bouncer_met else OBJECTIVE_GO

	var first_visit: bool = Game.berlin_position == null
	player.global_position = START if first_visit else Game.berlin_position
	cam.reset_smoothing()
	_spawn_followers()
	if first_visit:
		_intro.call_deferred()


func _refresh_sound() -> void:
	$UI/Sound.text = "Son : %s" % ("oui" if Game.sound_on else "non")


func _on_menu() -> void:
	Game.save_game()
	get_tree().change_scene_to_file("res://scenes/menu.tscn")


# --- Le décor ------------------------------------------------------------------

func _build_walls(size: Vector2) -> void:
	var walls := StaticBody2D.new()
	walls.name = "Walls"
	const MARGIN := 64.0
	var rects := [
		Rect2(-MARGIN, -MARGIN, size.x + 2 * MARGIN, MARGIN),                 # haut
		Rect2(-MARGIN, size.y - TILE, size.x + 2 * MARGIN, MARGIN + TILE),     # bas (la clôture de chantier)
		Rect2(-MARGIN, -MARGIN, MARGIN + 4, size.y + 2 * MARGIN),             # gauche
		Rect2(size.x - 4, -MARGIN, MARGIN + 4, size.y + 2 * MARGIN),          # droite
	]
	for b in City.BUILDINGS:
		rects.append(City._px(b["rect"]))
	rects.append(City._px(City.UBAHN))
	for rect in rects:
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		var collision := CollisionShape2D.new()
		collision.shape = shape
		collision.position = rect.get_center()
		walls.add_child(collision)
	add_child(walls)


## Un objet du décor dans les entités (triées par hauteur), avec un petit pied solide.
func _prop(pos: Vector2, foot: Vector2, draw: Callable) -> Node2D:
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


func _place_props() -> void:
	for pos in LAMPS:
		var lamp := Sprite2D.new()
		lamp.texture = LAMP
		lamp.offset = Vector2(0, -16)
		var body := _prop(pos, Vector2(4, 3), func(_n: Node2D) -> void: pass)
		body.add_child(lamp)
	# Le panneau du métro : un grand « U » blanc sur fond bleu.
	_prop(Vector2(68, 262), Vector2(4, 3), func(n: Node2D) -> void:
		n.draw_rect(Rect2(-1, -26, 2, 26), Color(0.5, 0.52, 0.56))
		n.draw_rect(Rect2(-7, -38, 14, 14), Color(0.12, 0.32, 0.75))
		n.draw_string(City.FONT, Vector2(-4, -27), "U", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE))
	# Le feu piéton du coin de rue, avec son petit bonhomme vert à chapeau.
	_prop(Vector2(306, 122), Vector2(3, 3), func(n: Node2D) -> void:
		n.draw_rect(Rect2(-1, -22, 2, 22), Color(0.3, 0.32, 0.34))
		n.draw_rect(Rect2(-4, -34, 8, 13), Color(0.12, 0.12, 0.14))
		n.draw_rect(Rect2(-2, -31, 4, 3), Color(0.25, 0.05, 0.05))
		n.draw_rect(Rect2(-2, -27, 1, 1), Color(0.3, 1.0, 0.4))
		n.draw_rect(Rect2(-1, -27, 2, 4), Color(0.3, 1.0, 0.4))
		n.draw_rect(Rect2(-2, -28, 4, 1), Color(0.3, 1.0, 0.4)))
	# Voitures garées.
	for car in [[Vector2(72, 184), Color(0.55, 0.65, 0.78)], [Vector2(560, 184), Color(0.85, 0.8, 0.62)],
			[Vector2(456, 140), Color(0.7, 0.25, 0.22)]]:
		var tint: Color = car[1]
		_prop(car[0], Vector2(32, 10), func(n: Node2D) -> void:
			n.draw_rect(Rect2(-17, -14, 34, 10), tint)
			n.draw_rect(Rect2(-10, -20, 20, 7), tint.darkened(0.1))
			n.draw_rect(Rect2(-8, -19, 7, 5), Color(0.2, 0.25, 0.35))
			n.draw_rect(Rect2(1, -19, 7, 5), Color(0.2, 0.25, 0.35))
			n.draw_circle(Vector2(-10, -4), 3.5, Color(0.1, 0.1, 0.12))
			n.draw_circle(Vector2(10, -4), 3.5, Color(0.1, 0.1, 0.12)))
	# Poubelles orange et vélos.
	for pos in [Vector2(150, 106), Vector2(600, 106), Vector2(280, 226)]:
		_prop(pos, Vector2(8, 4), func(n: Node2D) -> void:
			n.draw_rect(Rect2(-5, -11, 10, 11), Color(0.95, 0.5, 0.1))
			n.draw_rect(Rect2(-6, -12, 12, 2), Color(0.8, 0.38, 0.06)))
	for pos in [Vector2(250, 104), Vector2(484, 226)]:
		_prop(pos, Vector2(14, 3), func(n: Node2D) -> void:
			for dx in [-5, 5]:
				n.draw_arc(Vector2(dx, -4), 4, 0, TAU, 12, Color(0.15, 0.15, 0.18), 1.5)
			n.draw_line(Vector2(-5, -4), Vector2(0, -9), Color(0.85, 0.2, 0.3), 1.5)
			n.draw_line(Vector2(0, -9), Vector2(5, -4), Color(0.85, 0.2, 0.3), 1.5)
			n.draw_line(Vector2(-2, -9), Vector2(3, -9), Color(0.85, 0.2, 0.3), 1.5))
	# Barrières de chantier rouges et blanches au bout des rues.
	for pos in [Vector2(8, 160), Vector2(760, 160), Vector2(352, 470)]:
		var vertical: bool = pos.y > 400
		_prop(pos, Vector2(64, 4) if vertical else Vector2(6, 64), func(n: Node2D) -> void:
			var length := 64
			for k in 8:
				var c := Color(0.9, 0.15, 0.15) if k % 2 == 0 else Color(0.95, 0.95, 0.95)
				if vertical:
					n.draw_rect(Rect2(-length / 2 + k * 8, -10, 8, 4), c)
				else:
					n.draw_rect(Rect2(-3, -length / 2 + k * 8 - 6, 6, 8), c))
	# Le mur tagué de la place.
	var wall := City._px(City.GRAFFITI_WALL)
	_prop(Vector2(wall.get_center().x, wall.end.y), wall.size, City.draw_graffiti_wall)
	# La barrière de la file d'attente, en métal.
	_prop(Vector2(515, 414), Vector2(150, 4), func(n: Node2D) -> void:
		var c := Color(0.7, 0.72, 0.76)
		n.draw_line(Vector2(-75, -9), Vector2(75, -9), c, 1.5)
		n.draw_line(Vector2(-75, -3), Vector2(75, -3), c, 1.0)
		for x in range(-75, 76, 25):
			n.draw_line(Vector2(x, -10), Vector2(x, 0), c, 1.5))
	# Arbres dans leurs grilles, le long du trottoir.
	for pos in [Vector2(88, 214), Vector2(520, 214), Vector2(680, 214)]:
		_prop(pos, Vector2(6, 4), func(n: Node2D) -> void:
			n.draw_rect(Rect2(-7, -3, 14, 6), Color(0.3, 0.3, 0.32))
			n.draw_rect(Rect2(-1, -14, 3, 12), Color(0.35, 0.24, 0.16))
			n.draw_circle(Vector2(0, -20), 9.0, Color(0.16, 0.36, 0.22))
			n.draw_circle(Vector2(-3, -23), 5.0, Color(0.22, 0.46, 0.28)))


## La file d'attente devant le club, et le videur à côté de la porte.
func _place_club_people() -> void:
	for i in QUEUE.size():
		var s := Sprite2D.new()
		s.texture = CLUBBERS
		s.hframes = 4
		s.frame = i % 4
		s.flip_h = true  # tournés vers la porte
		s.offset = Vector2(0, -8)
		var body := _prop(QUEUE[i], Vector2(10, 4), func(_n: Node2D) -> void: pass)
		body.add_child(s)
		_clubbers.append(s)
	var guard := Sprite2D.new()
	guard.texture = BOUNCER
	guard.offset = Vector2(0, -8)
	guard.scale = Vector2(1.15, 1.15)
	guard.position = BOUNCER_POS
	guard.flip_h = true
	entities.add_child(guard)
	_guard = guard
	var zone := Area2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 24.0
	var collision := CollisionShape2D.new()
	collision.shape = circle
	zone.add_child(collision)
	zone.position = BOUNCER_POS + Vector2(0, -4)
	zone.body_entered.connect(func(body: Node2D) -> void:
		if body == player:
			_talk_to_bouncer())
	add_child(zone)


## Lampadaires (lumière chaude), néons du club, du Späti et du métro.
func _add_lights() -> void:
	var glow := GradientTexture2D.new()
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	glow.width = 128
	glow.height = 128
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	glow.gradient = gradient
	for pos in LAMPS:
		_light(glow, pos + Vector2(0, -20), Color(1.0, 0.85, 0.6), 0.9, 0.85)
	_light(glow, City.CLUB_DOOR.get_center() + Vector2(0, 6), Color(0.7, 0.3, 1.0), 1.3, 0.9)
	_light(glow, Vector2(256, 88), Color(1.0, 0.95, 0.6), 1.0, 0.6)      # vitrine du Späti
	_light(glow, Vector2(68, 240), Color(0.4, 0.6, 1.0), 0.9, 0.5)        # le « U » du métro
	_neon = Node2D.new()
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_neon.material = unshaded
	_neon.z_index = 1
	_neon.draw.connect(_draw_neon)
	add_child(_neon)


func _light(texture: Texture2D, pos: Vector2, color: Color, energy: float, scale_k: float) -> void:
	var light := PointLight2D.new()
	light.texture = texture
	light.position = pos
	light.color = color
	light.energy = energy
	light.texture_scale = scale_k
	add_child(light)


## Ce qui brille dans la nuit : fenêtres allumées, néon du club, notes de musique.
func _draw_neon() -> void:
	for w in _city.lit_windows():
		_neon.draw_rect(w, Color(1.0, 0.85, 0.45, 0.85))
	var door: Rect2 = City.CLUB_DOOR
	var pulse := 0.6 + 0.4 * maxf(0.0, 1.0 - fmod(beat, 1.0) * 3.0)
	_neon.draw_rect(Rect2(door.position.x - 6, door.position.y - 6, door.size.x + 12, 2), Color(0.8, 0.35, 1.0, pulse))
	_neon.draw_rect(Rect2(232, 59, 48, 9), Color(0.1, 0.1, 0.12))
	_neon.draw_string(City.FONT, Vector2(236, 66), "SPÄTI", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1.0, 0.35, 0.6))
	for note in _notes:
		var p: Vector2 = note[0]
		var a: float = 1.0 - note[1] / 2.5
		var c := Color(0.85, 0.5, 1.0, a)
		_neon.draw_circle(p, 2.0, c)
		_neon.draw_line(p + Vector2(1.5, 0), p + Vector2(1.5, -7), c, 1.0)
		_neon.draw_line(p + Vector2(1.5, -7), p + Vector2(4.5, -5), c, 1.0)


# --- Chaque image : la musique, la bande qui suit, les fêtards qui dansent ------

func _process(delta: float) -> void:
	if _music.playing:
		beat = _music.get_playback_position() * BPM / 60.0
	else:
		beat += delta * BPM / 60.0
	_record_trail()
	_bouncer_timers(delta)
	var near_club := player.global_position.distance_to(City.CLUB_DOOR.get_center()) < CLUB_EAR
	for i in followers.size():
		followers[i].target = _trail_point((i + 1) * FOLLOW_GAP)
		followers[i].beat_time = beat if near_club else -1.0
	var k := fmod(beat, 1.0)
	for i in _clubbers.size():  # tout le monde hoche la tête sur le kick
		var s := _clubbers[i]
		s.offset.y = -8.0 - 2.0 * maxf(0.0, 1.0 - fmod(k + i * 0.13, 1.0) * 4.0)
	# Des notes s'échappent du toit du club, au rythme.
	_note_timer -= delta
	if _note_timer <= 0.0:
		_note_timer = 60.0 / BPM * 2.0
		_notes.append([Vector2(randf_range(480, 700), 260), 0.0])
	for note in _notes:
		note[1] += delta
		note[0] += Vector2(sin(note[1] * 3.0) * 0.3, -18.0 * delta)
	_notes = _notes.filter(func(n: Array) -> bool: return n[1] < 2.5)
	_neon.queue_redraw()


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


# --- Dialogues ---------------------------------------------------------------------

func _say(lines: Array) -> void:
	_talking = true
	player.set_frozen(true)
	_joystick.release()
	_dialogue.play(lines)
	await _dialogue.finished
	player.set_frozen(false)
	_talking = false


func _intro() -> void:
	var lines: Array = [
		["", "Berlin. Minuit passé. Ça sent le béton mouillé, le kebab et l'aventure."],
		["TOI", "Vous entendez ce boum-boum ? Un club techno ! On y va !"],
	]
	if Game.crew_barbu:
		lines.append(["LE BARBU", "Mes batteries vibrent au rythme des basses. Je suis chargé à bloc !"])
	if not Game.crew_plushies.is_empty():
		lines.append(["", "Tes peluches sautillent derrière toi, prêtes à danser."])
	await _say(lines)
	Game.save_game()


## Le videur fait son travail : il refoule régulièrement le premier de la file.
func _bouncer_timers(delta: float) -> void:
	_pitch_cooldown = maxf(0.0, _pitch_cooldown - delta)
	if _talking:
		return
	_refuse_timer -= delta
	if _refuse_timer <= 0.0:
		_refuse_timer = REFUSE_EVERY
		refuse_front()


## « Heute nicht. » : le premier de la file repart, tête basse ; les autres avancent, un nouveau arrive.
func refuse_front() -> void:
	bubble(_guard, "Heute nicht.")
	if _clubbers.is_empty():
		return
	var front: Node2D = _clubbers.pop_front().get_parent()
	var leave := front.create_tween()
	leave.tween_interval(0.6)
	# Il contourne le bout de la barrière, puis s'éloigne en s'effaçant.
	leave.tween_property(front, "position", Vector2(598, front.position.y), 0.5)
	leave.tween_property(front, "position", Vector2(598, 440), 0.6)
	leave.tween_property(front, "position", Vector2(560, 470), 0.8)
	leave.parallel().tween_property(front, "modulate:a", 0.0, 0.8)
	leave.tween_callback(front.queue_free)
	for i in _clubbers.size():
		_clubbers[i].get_parent().create_tween().tween_property(_clubbers[i].get_parent(), "position", QUEUE[i], 0.8).set_delay(0.8)
	var s := Sprite2D.new()
	s.texture = CLUBBERS
	s.hframes = 4
	s.frame = randi() % 4
	s.flip_h = true
	s.offset = Vector2(0, -8)
	var body := _prop(QUEUE[-1] + Vector2(-60, 0), Vector2(10, 4), func(_n: Node2D) -> void: pass)
	body.add_child(s)
	body.modulate.a = 0.0
	var come := body.create_tween()
	come.tween_property(body, "modulate:a", 1.0, 0.5).set_delay(0.8)
	come.parallel().tween_property(body, "position", QUEUE[-1], 1.2).set_delay(0.8)
	_clubbers.append(s)


## Une petite bulle de texte qui s'envole au-dessus de quelqu'un.
func bubble(who: Node2D, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 8)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 3)
	label.position = who.position + Vector2(-22, -34)
	label.z_index = 20
	label.material = _neon.material  # lisible dans la nuit
	label.name = "Bubble"
	add_child(label)
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", label.position.y - 8.0, 1.6)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.6).set_delay(1.0)
	tween.tween_callback(label.queue_free)


func _talk_to_bouncer() -> void:
	if _talking:
		return
	if _pitch_cooldown > 0.0:  # il vient de lui parler : juste un regard noir
		bubble(_guard, "Heute nicht.")
		return
	_pitch_cooldown = PITCH_COOLDOWN
	_refuse_timer = REFUSE_EVERY
	var lines: Array = [
		["LE VIDEUR", "…"],
		["LE VIDEUR", "Heute nicht. Pas ce soir."],
		["TOI", "Quoi ?! Mais on a fait tout ce chemin !"],
		["LE VIDEUR", "Le Bunker n'ouvre pas encore. Reviens à la prochaine version. Et change de tenue."],
	]
	if Game.crew_barbu:
		lines.insert(3, ["LE BARBU", "Même pour un câlin ?"])
	lines.append(["", "C'est tout pour Berlin dans cette version : la suite (mini-jeux, club, vampires) arrive bientôt !"])
	await _say(lines)
	Game.berlin_bouncer_met = true
	Game.save_game()
	objective.text = OBJECTIVE_END
