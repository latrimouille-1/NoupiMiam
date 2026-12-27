extends BerlinStage
## Le Bunker, à l'intérieur : piste à dalles lumineuses, cabine du DJ sur la scène, vestiaire à gauche,
## bar à droite. On danse, on tient les platines… puis les vampires arrivent : vestiaire, tenue de
## chasseuse, et la nuit des vampires (club_battle.gd).

const Battle := preload("res://scripts/club_battle.gd")
const GameOver := preload("res://scripts/game_over.gd")
const CLUBBERS := preload("res://assets/sprites/clubbers.png")
const CLUBBERS_VAMP := preload("res://assets/sprites/clubbers_vamp.png")
const THIBO := preload("res://assets/sprites/vamp_thibo.png")
const FONT := preload("res://assets/fonts/DejaVuSansMono-Bold.ttf")
const WORLD := Vector2(512, 336)
const BPM := 128.0
const CUSTOM_MUSIC := ["res://assets/music/club.ogg", "res://assets/music/club.mp3", "res://assets/music/club.wav"]
const CUSTOM_BPM := 128.0          ## tempo de sa propre musique (à ajuster pour que les danseurs suivent le rythme)
const START := Vector2(256, 300)            ## juste après la porte
const FLOOR := Rect2(144, 112, 224, 128)    ## la piste de danse (dalles lumineuses)
const WALK := Rect2(56, 70, 392, 250)       ## là où les personnages du combat peuvent aller
const BOOTH := Rect2(212, 56, 88, 22)       ## la cabine du DJ
const DJ_POS := Vector2(256, 58)
const CLOAK := Rect2(14, 88, 26, 96)        ## le vestiaire (cintres)
const BAR := Rect2(460, 88, 14, 112)
const EXIT := Vector2(256, 330)
const DANCERS := [Vector2(170, 130), Vector2(214, 126), Vector2(300, 128), Vector2(344, 134), Vector2(160, 186),
		Vector2(200, 214), Vector2(318, 196), Vector2(352, 222), Vector2(236, 228), Vector2(288, 160)]
const PARTY := Color(0.66, 0.6, 0.8)
const BLOOD := Color(0.78, 0.4, 0.45)

var battle: Node2D = null
var dancers: Array[Sprite2D] = []
var _dj: Sprite2D
var _thibo_idle: Sprite2D               # Thibo, le raver mordu, qui attend près de la cabine (avant le combat)
var _music: AudioStreamPlayer
var _shade: CanvasModulate
var _neon: Node2D
var _slash_button: TouchButton
var _hud: Label
var _lights: Array[PointLight2D] = []
var _time := 0.0
var _end_panel: Control


func _ready() -> void:
	var first_visit: bool = Game.club_position == null
	walls([
		Rect2(-64, -64, WORLD.x + 128, 64 + 48),        # mur du fond (enceintes)
		Rect2(-64, -64, 64 + 8, WORLD.y + 128),           # gauche
		Rect2(WORLD.x - 8, -64, 72, WORLD.y + 128),       # droite
		Rect2(-64, WORLD.y - 8, 64 + 240, 72),            # bas, à gauche de la porte
		Rect2(272, WORLD.y - 8, 400, 72),                 # bas, à droite de la porte
		Rect2(256 - 16, WORLD.y + 6, 32, 64),             # derrière la porte
		BOOTH, CLOAK.grow_individual(0, 0, 8, 0), BAR,
	])
	var room := Node2D.new()
	room.draw.connect(_draw_room.bind(room))
	add_child(room)
	move_child(room, 0)
	_place_people()
	_add_lights()
	_shade = CanvasModulate.new()
	add_child(_shade)
	_music = AudioStreamPlayer.new()
	_music.stream = club_music()
	_music.volume_db = -5.0 if _music.stream == Sfx.stream("techno_inside") else -3.0
	add_child(_music)
	_music.play()
	spots = {"dancefloor": FLOOR.get_center(), "dj": Vector2(256, 92), "cloakroom": Vector2(62, 136)}
	setup_stage("club", WORLD, START, Game.club_position)
	_hud = Label.new()
	_hud.add_theme_font_size_override("font_size", 9)
	_hud.add_theme_color_override("font_outline_color", Color.BLACK)
	_hud.add_theme_constant_override("outline_size", 3)
	_hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hud.offset_left = -80
	_hud.offset_right = 80
	_hud.offset_top = -16
	_hud.offset_bottom = -2
	$UI.add_child(_hud)
	var exit := Area2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 10.0
	var shape := CollisionShape2D.new()
	shape.shape = circle
	exit.add_child(shape)
	exit.position = EXIT
	exit.body_entered.connect(func(body: Node2D) -> void:
		if body == player:
			_leave.call_deferred())
	add_child(exit)
	_apply_mood()
	if Game.berlin_step().get("id", "") == "fight":
		_begin_fight.call_deferred(false)
	elif first_visit:
		_intro.call_deferred()


## L'ambiance selon l'avancement : la fête, puis l'invasion (lumière rouge, musique ralentie), puis la fête.
func invaded() -> bool:
	return Game.berlin_done("dj") and not Game.berlin_finished()


func _apply_mood() -> void:
	_shade.color = BLOOD if invaded() else PARTY
	_music.pitch_scale = 0.82 if invaded() else 1.0
	_dj.texture = CLUBBERS_VAMP if invaded() else CLUBBERS
	_thibo_idle.visible = invaded() and Game.berlin_step().get("id", "") == "cloakroom"
	for i in _lights.size():
		_lights[i].color = Color(1.0, 0.15, 0.2) if invaded() else [Color(1.0, 0.3, 0.7), Color(0.3, 0.8, 1.0), Color(0.7, 1.0, 0.3)][i % 3]


func _intro() -> void:
	await say([
		["", "Le Bunker. Des murs de béton, de la fumée, et un mur de basses qui te traverse."],
		["TOI", "Waouh… Allez la bande, au milieu de la piste !"],
	])
	Game.save_game()


## Ressortir dans la rue (pas pendant la nuit des vampires).
func _leave() -> void:
	if battle != null or _talking:
		return
	if invaded():
		bubble(player, "Pas question de fuir !")
		player.global_position = EXIT + Vector2(0, -24)
		return
	Game.club_position = EXIT + Vector2(0, -20)
	Game.save_game(false)
	get_tree().change_scene_to_file("res://scenes/berlin.tscn")


func minigame_opened(_id: String) -> void:
	_music.stream_paused = true


func minigame_closed(_id: String) -> void:
	_music.stream_paused = false


func step_done(id: String) -> void:
	match id:
		"dj":
			await _invasion()
		"cloakroom":
			player.set_outfit(HUNTER)
			_begin_fight(true)


# --- Les personnages et le décor --------------------------------------------------------

func _place_people() -> void:
	for i in DANCERS.size():
		var s := Sprite2D.new()
		s.texture = CLUBBERS
		s.hframes = 4
		s.frame = i % 4
		s.offset = Vector2(0, -8)
		s.position = DANCERS[i]
		s.flip_h = i % 2 == 0
		entities.add_child(s)
		dancers.append(s)
	_dj = Sprite2D.new()
	_dj.texture = CLUBBERS
	_dj.hframes = 4
	_dj.frame = 2
	_dj.offset = Vector2(0, -8)
	_dj.position = DJ_POS
	entities.add_child(_dj)
	var phones := Node2D.new()  # son casque
	phones.draw.connect(func() -> void:
		phones.draw_arc(Vector2(0, -12), 6, PI, TAU, 8, Color(0.85, 0.85, 0.9), 1.5)
		phones.draw_rect(Rect2(-7, -12, 3, 4), Color(0.85, 0.2, 0.3))
		phones.draw_rect(Rect2(4, -12, 3, 4), Color(0.85, 0.2, 0.3)))
	_dj.add_child(phones)
	_thibo_idle = Sprite2D.new()
	_thibo_idle.texture = THIBO
	_thibo_idle.offset = Vector2(0, -8)
	_thibo_idle.scale = Vector2(1.25, 1.25)
	_thibo_idle.position = Vector2(300, 96)
	entities.add_child(_thibo_idle)
	# Le barman et ses caisses de Club-Mate.
	var barman := Sprite2D.new()
	barman.texture = CLUBBERS
	barman.hframes = 4
	barman.frame = 3
	barman.offset = Vector2(0, -8)
	barman.position = Vector2(488, 140)
	barman.flip_h = true
	entities.add_child(barman)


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
	for i in 3:
		var light := PointLight2D.new()
		light.texture = glow
		light.energy = 1.1
		light.texture_scale = 1.0
		add_child(light)
		_lights.append(light)
	_neon = Node2D.new()
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_neon.material = unshaded
	_neon.z_index = 1
	_neon.draw.connect(_draw_neon)
	add_child(_neon)


## La salle : béton, piste, scène, vestiaire, bar.
func _draw_room(n: Node2D) -> void:
	n.draw_rect(Rect2(Vector2.ZERO, WORLD), Color(0.27, 0.27, 0.29))
	for x in range(0, int(WORLD.x), 32):
		n.draw_line(Vector2(x, 48), Vector2(x, WORLD.y), Color(0.22, 0.22, 0.24))
	n.draw_rect(Rect2(0, 0, WORLD.x, 48), Color(0.3, 0.3, 0.32))  # mur du fond
	for x in [40, 128, 368, 456]:  # les enceintes
		n.draw_rect(Rect2(x - 18, 6, 36, 42), Color(0.08, 0.08, 0.1))
		n.draw_circle(Vector2(x, 18), 8, Color(0.18, 0.18, 0.2))
		n.draw_circle(Vector2(x, 36), 10, Color(0.18, 0.18, 0.2))
	n.draw_rect(Rect2(196, 40, 120, 44), Color(0.14, 0.14, 0.16))  # la scène
	n.draw_rect(BOOTH, Color(0.1, 0.1, 0.12))
	n.draw_circle(BOOTH.position + Vector2(22, 10), 8, Color(0.05, 0.05, 0.06))
	n.draw_circle(BOOTH.position + Vector2(66, 10), 8, Color(0.05, 0.05, 0.06))
	n.draw_rect(Rect2(BOOTH.position.x + 38, BOOTH.position.y + 4, 12, 12), Color(0.3, 0.3, 0.34))
	# Le vestiaire : comptoir et cintres.
	n.draw_rect(Rect2(8, 80, 34, 112), Color(0.24, 0.17, 0.12))
	for k in 7:
		n.draw_line(Vector2(12, 92 + k * 14), Vector2(36, 92 + k * 14), Color(0.5, 0.5, 0.55), 1.0)
		n.draw_rect(Rect2(14 + (k % 3) * 6, 94 + k * 14, 8, 10), [Color(0.1, 0.1, 0.12), Color(0.35, 0.2, 0.3), Color(0.2, 0.25, 0.35)][k % 3])
	n.draw_rect(Rect2(40, 88, 8, 96), Color(0.35, 0.25, 0.18))
	n.draw_string(FONT, Vector2(10, 76), "VESTIAIRE", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(0.7, 0.7, 0.75))
	# Le bar et ses bouteilles.
	n.draw_rect(BAR, Color(0.35, 0.25, 0.18))
	n.draw_rect(Rect2(476, 80, 30, 128), Color(0.14, 0.12, 0.12))
	for k in 10:
		n.draw_rect(Rect2(480 + (k % 3) * 8, 88 + k * 11, 4, 8), Color(0.95, 0.75, 0.25))
	n.draw_string(FONT, Vector2(462, 76), "BAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(0.7, 0.7, 0.75))
	# La porte, en bas.
	n.draw_rect(Rect2(240, WORLD.y - 10, 32, 10), Color(0.05, 0.05, 0.06))


## Ce qui brille : la piste qui change au rythme, les lasers de la cabine.
func _draw_neon() -> void:
	var b := beat
	var pulse := maxf(0.0, 1.0 - fmod(b, 1.0) * 3.0)
	var colors := [Color(1.0, 0.3, 0.7), Color(0.3, 0.8, 1.0), Color(0.7, 1.0, 0.3)]
	if invaded():
		colors = [Color(0.8, 0.05, 0.15), Color(0.4, 0.0, 0.1), Color(0.6, 0.1, 0.2)]
	for x in range(int(FLOOR.position.x), int(FLOOR.end.x), 16):
		for y in range(int(FLOOR.position.y), int(FLOOR.end.y), 16):
			var k := (x / 16 + y / 16 + int(b)) % 3
			_neon.draw_rect(Rect2(x + 1, y + 1, 14, 14), Color(colors[k], 0.18 + 0.2 * pulse))
	for i in 5:  # lasers
		var a := sin(_time * 0.9 + i * 1.3) * 0.9 + PI / 2.0
		var from := Vector2(256, 60)
		_neon.draw_line(from, from + Vector2.from_angle(a) * 260.0, Color(colors[i % 3], 0.35), 1.0)


# --- Chaque image -----------------------------------------------------------------------

## Sa propre musique pour le club : un fichier posé dans assets/music/ (club.ogg, club.mp3 ou club.wav).
## Il joue en boucle à la place de la techno du jeu. Sans fichier, c'est la techno du jeu.
## (assets/music/ n'est pas envoyé sur GitHub : la musique reste sur l'ordinateur où on exporte l'APK.)
static func club_music() -> AudioStream:
	for path in CUSTOM_MUSIC:
		if ResourceLoader.exists(path):
			var stream: AudioStream = load(path)
			if stream is AudioStreamOggVorbis or stream is AudioStreamMP3:
				stream.loop = true
			elif stream is AudioStreamWAV:
				stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
				stream.loop_end = int(stream.get_length() * stream.mix_rate)
			return stream
	return Sfx.stream("techno_inside")


## Le tempo sur lequel les danseurs et les lumières bougent.
func music_bpm() -> float:
	return BPM if _music == null or _music.stream == Sfx.stream("techno_inside") else CUSTOM_BPM


func _process(delta: float) -> void:
	super(delta)
	_time += delta
	if _music.playing:
		beat = _music.get_playback_position() * music_bpm() * _music.pitch_scale / 60.0
	else:
		beat += delta * music_bpm() / 60.0
	var k := fmod(beat, 1.0)
	if battle == null:
		for i in dancers.size():
			dancers[i].offset.y = -8.0 - 2.5 * maxf(0.0, 1.0 - fmod(k + i * 0.17, 1.0) * 4.0)
	for f in followers:
		f.beat_time = beat if battle == null else -1.0
	_dj.offset.y = -8.0 - 1.5 * maxf(0.0, 1.0 - k * 4.0)
	for i in _lights.size():
		_lights[i].position = FLOOR.get_center() + Vector2(sin(_time * (0.7 + i * 0.3) + i * 2.0) * 90.0, cos(_time * (0.5 + i * 0.2) + i) * 50.0)
	_neon.queue_redraw()
	if _slash_button != null and battle != null:
		_slash_button.visible = not _talking and not battle.over
	_hud.visible = not _talking
	if battle != null and not battle.over:
		_hud.text = "Fêtards sauvés : %d/%d" % [battle.saved_count(), dancers.size()]
	else:
		_hud.text = ""


# --- L'invasion et la nuit des vampires ---------------------------------------------------

func _invasion() -> void:
	player.set_frozen(true)
	var tween := create_tween()
	tween.tween_property(_music, "pitch_scale", 0.82, 1.2)
	tween.parallel().tween_property(_shade, "color", BLOOD, 1.2)
	Sfx.play("hiss", 0.0)
	_thibo_idle.visible = true
	_thibo_idle.position = Vector2(300, 20)
	_thibo_idle.create_tween().tween_property(_thibo_idle, "position", Vector2(272, 66), 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.8).timeout
	Sfx.play("bite", 0.0)
	_dj.texture = CLUBBERS_VAMP
	bubble(_dj, "CHOMP !", Color(1.0, 0.4, 0.4))
	_thibo_idle.create_tween().tween_property(_thibo_idle, "position", Vector2(300, 96), 0.4)
	await say([
		["THIBO", "Peace, love… and BITES ! Moi c'est Thibo, et la piste est à nous !"],
		["LE DJ", "Mmmh… soif… de… Club-Mate… et de SANG…"],
		["TOI", "Des vampires ! Et je suis en t-shirt. Il me faut ma tenue de chasseuse… au vestiaire !"],
	])
	_apply_mood()
	player.set_frozen(false)


## Le combat commence (fresh : juste après le vestiaire ; sinon, on revient en pleine bataille).
func _begin_fight(fresh: bool) -> void:
	_thibo_idle.visible = false
	battle = Battle.new()
	add_child(battle)
	battle.setup(self, player, dancers, WALK)
	battle.spawn("thibo", Vector2(300, 96))
	battle.phase_changed.connect(_on_phase)
	battle.won.connect(_on_won)
	battle.lost.connect(_on_lost)
	_slash_button = TouchButton.new()
	_slash_button.text = "Sabre"
	_slash_button.font_size = 13
	_slash_button.accent = Color(0.85, 0.9, 1.0)
	_slash_button.anchor_left = 1.0
	_slash_button.anchor_right = 1.0
	_slash_button.anchor_top = 1.0
	_slash_button.anchor_bottom = 1.0
	_slash_button.offset_left = -84
	_slash_button.offset_right = -10
	_slash_button.offset_top = -64
	_slash_button.offset_bottom = -14
	_slash_button.pressed.connect(func() -> void: battle.slash())
	$UI.add_child(_slash_button)
	battle.paused = true
	var lines: Array = [["TOI", "Lunettes noires, manteau de cuir, sabre. À nous deux, les vampires !"]] if fresh \
			else [["", "La nuit des vampires continue…"]]
	lines.append(["", "Touche « Sabre » près d'un fêtard mordu pour le guérir, et frappe Thibo, le raver mordu ! Si tous les fêtards sont mordus, c'est perdu."])
	if Game.crew_barbu or not Game.crew_plushies.is_empty():
		lines.append(["", "Ta bande t'aide : elle guérit les fêtards mordus tout près d'elle."])
	await say(lines)
	battle.paused = false


func _on_phase(phase: String) -> void:
	match phase:
		"alex":
			await say([
				["THIBO", "Aïe ! Mon flow… Je me tire !"],
				["", "Thibo se change en chauve-souris et s'envole par une bouche d'aération."],
				["???", "Wer braucht Pillen ? Qui veut une pilule ? Pilules de nuit éternelle, pas chères !"],
				["ALEX DER APOTHEKER", "Alex der Apotheker, pour vous servir. Une pilule, et la fête ne finit JAMAIS !"],
				["TOI", "Ce type en culotte de peau distribue des pilules de vampire ! Arrête-le !"],
			])
			battle.spawn("alex", Vector2(256, 300))
			battle.paused = false
		"nouknouk":
			await say([
				["ALEX DER APOTHEKER", "Aïe, aïe ! Au secours ! Nouknouk, mein Schatz, viens m'aider !"],
				["NOUKNOUK", "BRETAGNE INDÉPENDANTE !"],
				["TOI", "Sa femme ! Elle le protège… Il faut d'abord la faire taire, elle."],
			])
			battle.spawn("nouknouk", Vector2(140, 260))
			battle.paused = false
		"nouknouk_down":
			bubble(player, "Plus de bouclier !", Color(0.6, 1.0, 0.6))
			if battle.alive("alex"):
				bubble(battle.villains["alex"]["node"], "Nouknouk ?!", Color(1.0, 0.9, 0.5))


func _on_won() -> void:
	Game.finish_berlin_step()
	Sfx.play("cheer", 0.0)
	var tween := create_tween()
	tween.tween_property(_music, "pitch_scale", 1.0, 1.5)
	tween.parallel().tween_property(_shade, "color", PARTY, 1.5)
	await say([
		["ALEX DER APOTHEKER", "Meine Pillen ! Mes pilules ! Vous n'avez pas fini d'entendre parler de moi !"],
		["", "Alex se change en chauve-souris et disparaît dans la fumée. Au loin, on entend : « Bretagne indépendante !… »"],
		["LE DJ", "Quoi ? Où suis-je ? Pourquoi j'ai envie de Club-Mate ?"],
		["TOI", "La nuit est sauvée. Et maintenant… on DANSE !"],
	])
	if Game.crew_barbu:
		await say([["LE BARBU", "Mes batteries sont à fond. Câlin de victoire ?"]])
	_apply_mood()
	refresh_objective()
	_show_end()
	battle.queue_free()
	battle = null


func _on_lost() -> void:
	var screen := GameOver.new()
	screen.title = "NUIT ÉTERNELLE"
	screen.lines = ["Tous les fêtards sont devenus vampires.", "Le Bunker ne fermera plus jamais."]
	screen.button_texts = ["Réessayer le combat", "Rejouer Berlin"]
	$UI.add_child(screen)
	screen.retry.connect(func() -> void: get_tree().reload_current_scene())
	screen.restart.connect(func() -> void:
		Game.reset_berlin()
		get_tree().change_scene_to_file("res://scenes/berlin.tscn"))


## Écran de fin : les étoiles des 6 mini-jeux de Berlin.
func _show_end() -> void:
	var rating: Array = Game.berlin_rating()
	_end_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.08, 0.16, 0.95)
	style.set_border_width_all(2)
	style.border_color = Color(0.8, 0.35, 1.0)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(8)
	_end_panel.add_theme_stylebox_override("panel", style)
	_end_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_end_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_end_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_end_panel.add_to_group("touch_ui")
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	_end_panel.add_child(box)
	var title := Label.new()
	title.text = "Nuit techno réussie ! %d/%d étoiles" % rating
	title.add_theme_font_size_override("font_size", 13)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	box.add_child(grid)
	for id in Story.RATED:
		var name := Label.new()
		name.text = Story.STEPS[Story.index_of(id)]["title"]
		name.add_theme_font_size_override("font_size", 9)
		grid.add_child(name)
		grid.add_child(MiniGame.star_row(Game.berlin_scores.get(id, 0), 3))
	var next := Label.new()
	next.text = "C'est la fin du niveau 2 : le niveau 3 arrive bientôt !"
	next.add_theme_font_size_override("font_size", 9)
	next.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	next.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(next)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	for spec in [["Continuer la fête", func() -> void: _end_panel.queue_free()],
			["Rejouer Berlin", func() -> void:
				Game.reset_berlin()
				get_tree().change_scene_to_file("res://scenes/berlin.tscn")],
			["Menu", _on_menu]]:
		var button := Button.new()
		button.text = spec[0]
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 10)
		button.pressed.connect(spec[1])
		row.add_child(button)
	$UI.add_child(_end_panel)
