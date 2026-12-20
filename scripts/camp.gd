extends Node2D
## Feu de camp : tourne-broche, feu et cochon, avec leurs animations.
## - le cochon tourne d'un quart de tour à chaque « Tourner » et dore au fil de la cuisson ;
## - la graisse goutte et grésille, la fumée monte, le feu s'embrase quand on tourne ;
## - petites gerbes de particules pour fourrer, badigeonner, découper et quand c'est cuit.

const Recipe := preload("res://scripts/recipe.gd")
const RAW := Color.WHITE
const COOKED := Color(0.8, 0.5, 0.3)
const PIG_FROM := "fourrer"    # le cochon est sur la broche après cette étape...
const PIG_UNTIL := "table"     # ... et jusqu'à la table mise (il passe alors dans le plat)

var _time := 0.0
var _turn := 0.0           # angle affiché de la broche (radians)
var _turn_target := 0.0    # angle visé : un quart de tour de plus à chaque « Tourner »
var _turn_tween: Tween
var _last_step := -1
var _last_gestures := 0
var _pig_y := 0.0          # hauteur du cochon sur la broche

@onready var fire: Sprite2D = $Fire
@onready var spit: Sprite2D = $Spit
@onready var pig: Sprite2D = $Pig
@onready var crackle: AudioStreamPlayer2D = $Crackle
@onready var sizzle: AudioStreamPlayer2D = $Sizzle

var egg: Sprite2D          # l'œuf d'or qui couve près des braises (images : œuf, fêlé, coquille ouverte)
var egg_progress := 0.0    # de 0 à 1 : l'œuf tremble de plus en plus avant d'éclore (réglé par le combat)
var egg_hatching := false  # la cinématique d'éclosion anime l'œuf elle-même
var smoke: CPUParticles2D
var drips: CPUParticles2D
var burst: CPUParticles2D


func _ready() -> void:
	_pig_y = pig.position.y
	egg = Sprite2D.new()
	egg.texture = preload("res://assets/sprites/golden_egg_anim.png")
	egg.hframes = 3
	egg.position = Vector2(19, -4)
	add_child(egg)
	smoke = _particles(Vector2(0, -26), 14, 2.4, Color(0.55, 0.55, 0.58, 0.55))
	smoke.direction = Vector2.UP
	smoke.spread = 12.0
	smoke.gravity = Vector2(3, -6)
	smoke.initial_velocity_min = 5.0
	smoke.initial_velocity_max = 10.0
	smoke.scale_amount_min = 2.0
	smoke.scale_amount_max = 3.0
	smoke.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	smoke.emission_rect_extents = Vector2(5, 1)
	smoke.color_ramp = _fade(Color(0.6, 0.6, 0.62, 0.6))

	drips = _particles(Vector2(0, -13), 5, 0.35, Color(1.0, 0.8, 0.3))
	drips.gravity = Vector2(0, 90)
	drips.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	drips.emission_rect_extents = Vector2(7, 0)

	burst = _particles(Vector2(0, -18), 12, 0.5, Color.WHITE)
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.spread = 180.0
	burst.gravity = Vector2(0, 60)
	burst.initial_velocity_min = 20.0
	burst.initial_velocity_max = 40.0
	burst.emitting = false

	crackle.stream = Sfx.stream("crackle")
	crackle.finished.connect(crackle.play)  # en boucle tant que le feu brûle
	sizzle.stream = Sfx.stream("sizzle")
	sizzle.finished.connect(sizzle.play)
	Game.step_changed.connect(_on_step_changed)
	Game.progress_changed.connect(_on_progress)
	_remember()
	_turn = Game.gestures * PI / 2.0 if _step_id() == "cuire" else 0.0
	_turn_target = _turn
	refresh()


func _particles(pos: Vector2, amount: int, lifetime: float, color: Color) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = pos
	p.amount = amount
	p.lifetime = lifetime
	p.color = color
	p.emitting = false
	add_child(p)
	return p


func _fade(color: Color) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, color)
	g.set_color(1, Color(color, 0.0))
	return g


func _process(delta: float) -> void:
	_time += delta
	if egg.visible and not egg_hatching:  # il tremble, de plus en plus fort, puis se fêle
		var shake := 0.15 + egg_progress * 1.2
		egg.rotation = sin(_time * (3.0 + egg_progress * 14.0)) * 0.12 * shake
		egg.frame = 1 if egg_progress >= 0.6 else 0
	fire.frame = int(_time * 6.0) % 2
	# La broche : scale.y = cos(angle) donne l'illusion que le cochon tourne autour de la tige.
	pig.scale.y = cos(_turn) if absf(cos(_turn)) > 0.15 else signf(cos(_turn)) * 0.15


func refresh() -> void:
	egg.visible = Game.is_done("couver") and not Game.barbu
	spit.visible = Game.is_done("broche")
	fire.visible = Game.is_done("feu")
	pig.visible = Game.is_done(PIG_FROM) and not Game.is_done(PIG_UNTIL)
	var cooking := fire.visible and pig.visible and not Game.is_done("decouper")
	var cooked := 0.0
	if Game.is_done("cuire"):
		cooked = 1.0
	elif _step_id() == "cuire":
		cooked = float(Game.gestures) / Game.gestures_needed()
	pig.modulate = RAW.lerp(COOKED, cooked)
	# Pendant la découpe, le cochon rétrécit à chaque tranche.
	var cut := 0.0
	if Game.is_done("decouper"):
		cut = 1.0
	elif _step_id() == "decouper":
		cut = float(Game.gestures) / Game.gestures_needed()
	pig.scale.x = lerpf(1.0, 0.45, cut)

	smoke.emitting = fire.visible
	smoke.speed_scale = 1.6 if cooking else 1.0
	drips.emitting = cooking
	_loop(crackle, fire.visible)
	_loop(sizzle, cooking)


func _loop(player: AudioStreamPlayer2D, on: bool) -> void:
	if on and not player.playing:
		player.play()
	elif not on and player.playing:
		player.stop()


func _step_id() -> String:
	return Game.step().get("id", "")


func _remember() -> void:
	_last_step = Game.step_index
	_last_gestures = Game.gestures


func _on_progress() -> void:
	var gesture := Game.step_index == _last_step and Game.gestures > _last_gestures
	_remember()
	refresh()
	if gesture:
		_on_gesture(_step_id())


func _on_step_changed() -> void:
	var finished_one := Game.step_index > 0 and Game.step_index == _last_step + 1
	_remember()
	refresh()
	if finished_one:
		var done: String = Recipe.STEPS[Game.step_index - 1]["id"]
		_on_gesture(done)  # le dernier geste de l'étape
		_on_step_done(done)


## Petite animation à chaque appui sur le bouton d'action.
func _on_gesture(step_id: String) -> void:
	match step_id:
		"fourrer":
			_squish(Vector2(1.15, 0.85))
		"masser":
			_burst(Color(1.0, 0.85, 0.4), 6)  # éclats de marinade
			_squish(Vector2(1.08, 0.92))
		"cuire":
			# On part de l'angle visé, pas de l'angle affiché : en tapant vite,
			# la broche ne s'arrête jamais de travers.
			_turn_to(_turn_target + PI / 2.0, 0.25)
			_flare()
		"decouper":
			_burst(Color(0.75, 0.45, 0.25), 8)  # morceaux de viande
		"feu":
			_flare()
		"broche":
			_burst(Color(0.56, 0.34, 0.23), 5)  # copeaux de bois


func _on_step_done(step_id: String) -> void:
	match step_id:
		"fourrer":  # le cochon arrive sur la broche
			create_tween().tween_property(pig, "scale:x", 1.0, 0.35).from(0.3) \
					.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		"cuire":  # cuit à point : gerbe dorée, et le cochon finit à l'endroit
			_burst(Color(1.0, 0.9, 0.4), 12)
			_turn_to(ceilf(_turn_target / TAU) * TAU, 0.5)


func _turn_to(angle: float, duration: float) -> void:
	_turn_target = angle
	if _turn_tween:
		_turn_tween.kill()
	_turn_tween = create_tween()
	_turn_tween.tween_property(self, "_turn", angle, duration) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Le cochon s'écrase un instant (scale.y étant piloté par la broche, on joue sur x et la hauteur).
func _squish(amount: Vector2) -> void:
	var base_x := pig.scale.x
	var tween := create_tween()
	tween.tween_property(pig, "scale:x", base_x * amount.x, 0.08)
	tween.tween_property(pig, "scale:x", base_x, 0.15).set_trans(Tween.TRANS_BACK)
	var bounce := create_tween()
	bounce.tween_property(pig, "position:y", _pig_y + (1.0 - amount.y) * 10.0, 0.08)
	bounce.tween_property(pig, "position:y", _pig_y, 0.15)


func _flare() -> void:
	var tween := create_tween()
	tween.tween_property(fire, "scale", Vector2(1.3, 1.5), 0.08)
	tween.tween_property(fire, "scale", Vector2.ONE, 0.3)


func _burst(color: Color, amount: int) -> void:
	burst.color = color
	burst.amount = amount
	burst.restart()
