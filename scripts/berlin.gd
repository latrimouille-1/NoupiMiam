extends BerlinStage
## Niveau 2 : Berlin la nuit, dans la rue. Béton, rues, un Späti, le métro, et le club techno « le Bunker »
## dont on entend les basses à travers les murs. Trois étapes ici : le musicien du métro, le mur tagué,
## puis le videur ; ensuite la porte s'ouvre et l'on entre au club (scenes/club.tscn).

const City := preload("res://scripts/berlin_city.gd")
const LAMP := preload("res://assets/sprites/lamp.png")
const CLUBBERS := preload("res://assets/sprites/clubbers.png")
const BOUNCER := preload("res://assets/sprites/bouncer.png")
const TILE := 16
const BPM := 128.0
const START := Vector2(120, 330)          ## sortie du métro
const NIGHT := Color(0.42, 0.42, 0.62)
const LAMPS := [Vector2(40, 116), Vector2(136, 116), Vector2(232, 116), Vector2(424, 116), Vector2(520, 116),
		Vector2(632, 116), Vector2(728, 116), Vector2(56, 214), Vector2(200, 214), Vector2(440, 214),
		Vector2(600, 214), Vector2(312, 300), Vector2(392, 300), Vector2(312, 430), Vector2(392, 430)]
const QUEUE := [Vector2(566, 402), Vector2(548, 406), Vector2(530, 401), Vector2(512, 405), Vector2(494, 400), Vector2(476, 404)]
const BOUNCER_POS := Vector2(614, 396)
const BUSKER_POS := Vector2(160, 292)
const DOOR_IN := Vector2(593, 388)        ## on entre au club en marchant ici, une fois le videur convaincu
const FROM_CLUB := Vector2(600, 410)      ## où l'on ressort du club
const CLUB_EAR := 170.0                   ## plus près que ça du club, tout le monde danse
const REFUSE_EVERY := 9.0                 ## toutes les 9 s, le videur refoule le premier de la file
const PITCH_COOLDOWN := 30.0              ## son discours à l'héroïne, pas plus d'une fois toutes les 30 s

var _clubbers: Array[Sprite2D] = []
var _music: AudioStreamPlayer2D
var _neon: Node2D
var _city: Node2D
var _guard: Sprite2D
var _busker: Node2D
var _wall_art: Node2D
var _refuse_timer := REFUSE_EVERY
var _pitch_cooldown := 0.0               ## secondes avant qu'il refasse son discours à l'héroïne
var _notes: Array = []                    # notes de musique qui s'envolent du club : [position, âge]
var _note_timer := 0.0
var _entering := false


func _ready() -> void:
	_city = City.new()
	add_child(_city)
	move_child(_city, 0)
	var size := City.world_size()
	const MARGIN := 64.0
	var rects := [
		Rect2(-MARGIN, -MARGIN, size.x + 2 * MARGIN, MARGIN),                 # haut
		Rect2(-MARGIN, size.y - TILE, size.x + 2 * MARGIN, MARGIN + TILE),     # bas (la clôture de chantier)
		Rect2(-MARGIN, -MARGIN, MARGIN + 4, size.y + 2 * MARGIN),             # gauche
		Rect2(size.x - 4, -MARGIN, MARGIN + 4, size.y + 2 * MARGIN),          # droite
		City._px(City.UBAHN),
	]
	for b in City.BUILDINGS:
		rects.append(City._px(b["rect"]))
	walls(rects)
	_place_props()
	_place_busker()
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
	spots = {"busker": BUSKER_POS + Vector2(0, 14), "wall": City._px(City.GRAFFITI_WALL).get_center() + Vector2(0, 22),
			"bouncer": BOUNCER_POS + Vector2(-6, 12), "door": DOOR_IN + Vector2(4, 10)}
	var first_visit: bool = Game.berlin_position == null
	setup_stage("street", size, START, Game.berlin_position)
	var door := Area2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 9.0
	var shape := CollisionShape2D.new()
	shape.shape = circle
	door.add_child(shape)
	door.position = DOOR_IN
	door.body_entered.connect(func(body: Node2D) -> void:
		if body == player and Game.berlin_done("bouncer"):
			enter_club.call_deferred())
	add_child(door)
	if Game.berlin_done("bouncer"):
		_guard.position.x += 16  # il s'est écarté de la porte
	if first_visit:
		_intro.call_deferred()


## Le videur a dit « Rein. » mais l'étape suivante est dans le club : on guide vers la porte d'acier.
func _door_step() -> bool:
	return Game.berlin_done("bouncer") and not Game.berlin_finished() and Game.berlin_step().get("place", "") == "club"


func current_spot() -> String:
	return "door" if _door_step() else super()


func action_text() -> String:
	return "Entrer" if _door_step() else super()


func _on_action() -> void:
	if _door_step():
		enter_club()
		return
	super()


func refresh_objective() -> void:
	super()
	if _door_step():
		objective.text = "Étape %d/%d · Entre dans le Bunker : la porte d'acier est ouverte, juste à côté du videur !" % [
			Game.berlin_index + 1, Story.STEPS.size()]


## Entre au club (la porte d'acier est ouverte).
func enter_club() -> void:
	if _entering or not is_inside_tree():  # la porte et le bouton « Entrer » en même temps : une seule fois
		return
	_entering = true
	Game.berlin_position = FROM_CLUB
	Game.save_game(false)
	get_tree().change_scene_to_file("res://scenes/club.tscn")


func minigame_opened(_id: String) -> void:
	_music.stream_paused = true


func minigame_closed(_id: String) -> void:
	_music.stream_paused = false
	_wall_art.get_child(1).queue_redraw()


func step_done(id: String) -> void:
	if id == "bouncer":
		var tween := _guard.create_tween()
		tween.tween_property(_guard, "position:x", BOUNCER_POS.x + 16, 0.6)
		bubble(_guard, "Rein.")


# --- Le décor ------------------------------------------------------------------

func _place_props() -> void:
	for pos in LAMPS:
		var lamp := Sprite2D.new()
		lamp.texture = LAMP
		lamp.offset = Vector2(0, -16)
		var body := prop(pos, Vector2(4, 3), func(_n: Node2D) -> void: pass)
		body.add_child(lamp)
	# Le panneau du métro : un grand « U » blanc sur fond bleu.
	prop(Vector2(68, 262), Vector2(4, 3), func(n: Node2D) -> void:
		n.draw_rect(Rect2(-1, -26, 2, 26), Color(0.5, 0.52, 0.56))
		n.draw_rect(Rect2(-7, -38, 14, 14), Color(0.12, 0.32, 0.75))
		n.draw_string(City.FONT, Vector2(-4, -27), "U", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE))
	# Le feu piéton du coin de rue, avec son petit bonhomme vert à chapeau.
	prop(Vector2(306, 122), Vector2(3, 3), func(n: Node2D) -> void:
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
		prop(car[0], Vector2(32, 10), func(n: Node2D) -> void:
			n.draw_rect(Rect2(-17, -14, 34, 10), tint)
			n.draw_rect(Rect2(-10, -20, 20, 7), tint.darkened(0.1))
			n.draw_rect(Rect2(-8, -19, 7, 5), Color(0.2, 0.25, 0.35))
			n.draw_rect(Rect2(1, -19, 7, 5), Color(0.2, 0.25, 0.35))
			n.draw_circle(Vector2(-10, -4), 3.5, Color(0.1, 0.1, 0.12))
			n.draw_circle(Vector2(10, -4), 3.5, Color(0.1, 0.1, 0.12)))
	# Poubelles orange et vélos.
	for pos in [Vector2(150, 106), Vector2(600, 106), Vector2(280, 226)]:
		prop(pos, Vector2(8, 4), func(n: Node2D) -> void:
			n.draw_rect(Rect2(-5, -11, 10, 11), Color(0.95, 0.5, 0.1))
			n.draw_rect(Rect2(-6, -12, 12, 2), Color(0.8, 0.38, 0.06)))
	for pos in [Vector2(250, 104), Vector2(484, 226)]:
		prop(pos, Vector2(14, 3), func(n: Node2D) -> void:
			for dx in [-5, 5]:
				n.draw_arc(Vector2(dx, -4), 4, 0, TAU, 12, Color(0.15, 0.15, 0.18), 1.5)
			n.draw_line(Vector2(-5, -4), Vector2(0, -9), Color(0.85, 0.2, 0.3), 1.5)
			n.draw_line(Vector2(0, -9), Vector2(5, -4), Color(0.85, 0.2, 0.3), 1.5)
			n.draw_line(Vector2(-2, -9), Vector2(3, -9), Color(0.85, 0.2, 0.3), 1.5))
	# Barrières de chantier rouges et blanches au bout des rues.
	for pos in [Vector2(8, 160), Vector2(760, 160), Vector2(352, 470)]:
		var vertical: bool = pos.y > 400
		prop(pos, Vector2(64, 4) if vertical else Vector2(6, 64), func(n: Node2D) -> void:
			var length := 64
			for k in 8:
				var c := Color(0.9, 0.15, 0.15) if k % 2 == 0 else Color(0.95, 0.95, 0.95)
				if vertical:
					n.draw_rect(Rect2(-length / 2 + k * 8, -10, 8, 4), c)
				else:
					n.draw_rect(Rect2(-3, -length / 2 + k * 8 - 6, 6, 8), c))
	# Le mur tagué de la place.
	var wall := City._px(City.GRAFFITI_WALL)
	_wall_art = prop(Vector2(wall.get_center().x, wall.end.y), wall.size, func(n: Node2D) -> void:
		City.draw_graffiti_wall(n)
		if Game.berlin_done("graffiti"):  # la signature de l'héroïne, en grand et en rose
			n.draw_string(City.FONT, Vector2(-30, -4), "NOUPI", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1.0, 0.3, 0.65)))
	# La barrière de la file d'attente, en métal.
	prop(Vector2(515, 414), Vector2(150, 4), func(n: Node2D) -> void:
		var c := Color(0.7, 0.72, 0.76)
		n.draw_line(Vector2(-75, -9), Vector2(75, -9), c, 1.5)
		n.draw_line(Vector2(-75, -3), Vector2(75, -3), c, 1.0)
		for x in range(-75, 76, 25):
			n.draw_line(Vector2(x, -10), Vector2(x, 0), c, 1.5))
	# Arbres dans leurs grilles, le long du trottoir.
	for pos in [Vector2(88, 214), Vector2(520, 214), Vector2(680, 214)]:
		prop(pos, Vector2(6, 4), func(n: Node2D) -> void:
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
		var body := prop(QUEUE[i], Vector2(10, 4), func(_n: Node2D) -> void: pass)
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


## Le musicien du métro, avec son accordéon et son chapeau pour les pièces.
func _place_busker() -> void:
	_busker = prop(BUSKER_POS, Vector2(10, 4), func(n: Node2D) -> void:
		var bob := absf(sin(beat * PI)) * 1.5
		n.draw_circle(Vector2(0, -19 - bob), 5, Color(0.9, 0.75, 0.6))
		n.draw_rect(Rect2(-5, -25 - bob, 10, 4), Color(0.2, 0.2, 0.3))
		n.draw_rect(Rect2(-5, -14, 10, 12), Color(0.45, 0.3, 0.5))
		n.draw_rect(Rect2(-4, -2, 3, 2), Color(0.15, 0.15, 0.2))
		n.draw_rect(Rect2(1, -2, 3, 2), Color(0.15, 0.15, 0.2))
		var squeeze := 1.5 + 1.5 * sin(beat * PI)
		n.draw_rect(Rect2(-9 - squeeze, -12, 5, 8), Color(0.8, 0.15, 0.2))
		n.draw_rect(Rect2(4 + squeeze, -12, 5, 8), Color(0.8, 0.15, 0.2))
		n.draw_rect(Rect2(-4, -10, 8, 4), Color(0.9, 0.9, 0.85))
		n.draw_arc(Vector2(12, -1), 3, PI, TAU, 8, Color(0.3, 0.2, 0.15), 2.0))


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
	if Game.berlin_done("bouncer"):  # la porte est ouverte : un mur de lumière violette
		_neon.draw_rect(door, Color(0.45, 0.15, 0.7, 0.6 + 0.4 * maxf(0.0, 1.0 - fmod(beat, 1.0) * 3.0)))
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



# --- Chaque image : la musique, la bande, les fêtards qui dansent ---------------

func _process(delta: float) -> void:
	super(delta)
	if _music.playing:
		beat = _music.get_playback_position() * BPM / 60.0
	else:
		beat += delta * BPM / 60.0
	_bouncer_timers(delta)
	var near_club := player.global_position.distance_to(City.CLUB_DOOR.get_center()) < CLUB_EAR
	for f in followers:
		f.beat_time = beat if near_club else -1.0
	var k := fmod(beat, 1.0)
	for i in _clubbers.size():  # tout le monde hoche la tête sur le kick
		var s := _clubbers[i]
		s.offset.y = -8.0 - 2.0 * maxf(0.0, 1.0 - fmod(k + i * 0.13, 1.0) * 4.0)
	_busker.get_child(1).queue_redraw()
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


# --- Le videur ---------------------------------------------------------------------

func _intro() -> void:
	var lines: Array = [
		["", "Berlin. Minuit passé. Ça sent le béton mouillé, le kebab et l'aventure."],
		["TOI", "Vous entendez ce boum-boum ? Un club techno ! On y va !"],
	]
	if Game.crew_barbu:
		lines.append(["LE BARBU", "Mes batteries vibrent au rythme des basses. Je suis chargé à bloc !"])
	if not Game.crew_plushies.is_empty():
		lines.append(["", "Tes peluches sautillent derrière toi, prêtes à danser."])
	lines.append(["", "Mais pour entrer au Bunker, il faut connaître le quartier… Commence par le musicien du métro, juste à côté."])
	await say(lines)
	Game.save_game()


## Le videur fait son travail : il refoule régulièrement le premier de la file.
func _bouncer_timers(delta: float) -> void:
	_pitch_cooldown = maxf(0.0, _pitch_cooldown - delta)
	if _talking or _minigame != null:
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
	var body := prop(QUEUE[-1] + Vector2(-60, 0), Vector2(10, 4), func(_n: Node2D) -> void: pass)
	body.add_child(s)
	body.modulate.a = 0.0
	var come := body.create_tween()
	come.tween_property(body, "modulate:a", 1.0, 0.5).set_delay(0.8)
	come.parallel().tween_property(body, "position", QUEUE[-1], 1.2).set_delay(0.8)
	_clubbers.append(s)



## On s'approche du videur : tant qu'on n'est pas prête, il refuse (pas plus d'un discours toutes les 30 s).
func _talk_to_bouncer() -> void:
	if _talking or _minigame != null:
		return
	if Game.berlin_done("bouncer"):
		bubble(_guard, "Rein.")
		return
	if Game.berlin_step().get("id", "") == "bouncer":
		return  # c'est l'étape du videur : le bouton « Tenter » s'affiche
	if _pitch_cooldown > 0.0:  # il vient de lui parler : juste un regard noir
		bubble(_guard, "Heute nicht.")
		return
	_pitch_cooldown = PITCH_COOLDOWN
	_refuse_timer = REFUSE_EVERY
	var lines: Array = [
		["LE VIDEUR", "…"],
		["LE VIDEUR", "Heute nicht. Pas ce soir."],
		["TOI", "Quoi ?! Mais on a fait tout ce chemin !"],
		["LE VIDEUR", "Tu ne connais même pas le quartier. Reviens quand tu l'auras fait chanter."],
	]
	if Game.crew_barbu:
		lines.insert(3, ["LE BARBU", "Même pour un câlin ?"])
	lines.append(["", "(Objectif : " + Game.berlin_step().get("goal", "") + ")"])
	await say(lines)
