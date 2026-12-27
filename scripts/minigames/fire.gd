extends MiniGame
## Mini-jeu « Allumer le feu », en deux temps :
## 1. frotter le silex : glisser vite le doigt de gauche à droite ; chaque aller-retour fait
##    des étincelles et remplit la jauge (elle redescend si on fait une pause, mais on finit
##    toujours par y arriver, même en frottant lentement) ;
## 2. souffler sur la braise : garder le doigt sur « Souffler » pour que la flamme reste
##    dans la zone, ni trop faible ni trop forte, jusqu'à ce que le feu prenne.
## Plus c'est rapide et régulier, plus on gagne d'étoiles.

enum Phase { STRIKE, BLOW }

const SPARK_PER_RUB := 0.05      ## jauge gagnée à chaque changement de sens (20 en tout)
const MIN_RUB := 18.0            ## longueur minimale d'un geste (pixels) pour compter
const SPARK_DECAY := 0.1         ## la jauge redescend de tant par seconde…
const DECAY_DELAY := 0.8         ## … après tant de secondes sans étincelle
const ZONE := Vector2(0.45, 0.75)  ## flamme idéale pendant le souffle
const BLOW_RISE := 0.55          ## la flamme monte de tant par seconde quand on souffle
const FLAME_DROP := 0.35         ## et retombe de tant sinon
const CATCH_TIME := 3.0          ## secondes dans la zone pour que le feu prenne
const PIT := preload("res://assets/sprites/pit.png")
const FIRE := preload("res://assets/sprites/fire.png")
const FLINT := preload("res://assets/sprites/flint.png")

var phase := Phase.STRIKE
var charge := 0.0
var flame := 0.2
var blowing := false      # vrai pendant que le bouton « Souffler » est enfoncé (ou Entrée)
var in_zone_time := 0.0
var off_zone_time := 0.0  # temps hors de la zone pendant le souffle
var elapsed := 0.0
var _rub_dir := 0
var _since_spark := 0.0
var _rub_len := 0.0
var _sparks: Array = []   # [position, vitesse, vie restante]
var _button_held := false
var _blow_button: Button
var _time := 0.0


func _ready() -> void:
	super()
	setup("Allumer le feu", "Frotte le silex : glisse vite le doigt de gauche à droite !")
	_blow_button = add_button("Souffler", 1, func() -> void: pass)
	_blow_button.button_down.connect(func() -> void: _button_held = true)
	_blow_button.button_up.connect(func() -> void: _button_held = false)
	_blow_button.visible = false


func _process(delta: float) -> void:
	if finished:
		return
	blowing = _button_held or Input.is_action_pressed("ui_accept")
	simulate(delta)
	queue_redraw()


func simulate(delta: float) -> void:
	elapsed += delta
	_time += delta
	match phase:
		Phase.STRIKE:
			# Ne compte que le temps passé au-delà du délai, même si delta est grand.
			var idle_before := maxf(0.0, _since_spark - DECAY_DELAY)
			_since_spark += delta
			var idle := maxf(0.0, _since_spark - DECAY_DELAY) - idle_before
			charge = maxf(0.0, charge - SPARK_DECAY / Game.tolerance() * idle)
		Phase.BLOW:
			flame = clampf(flame + (BLOW_RISE if blowing else -FLAME_DROP) * Game.pace() * delta, 0.0, 1.0)
			if flame >= ZONE.x and flame <= ZONE.y:
				in_zone_time += delta
			else:
				off_zone_time += delta
			if flame >= 1.0:  # trop soufflé : la braise s'éparpille un peu
				flame = 0.6
				Sfx.play("flint")
			if in_zone_time >= CATCH_TIME / Game.tolerance():
				_end()
	for spark in _sparks:
		spark[0] += spark[1] * delta
		spark[1].y += 120.0 * delta
		spark[2] -= delta
	_sparks = _sparks.filter(func(s: Array) -> bool: return s[2] > 0.0)


func _gui_input(event: InputEvent) -> void:
	if phase == Phase.STRIKE and event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		rub(event.relative.x)
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	# Au clavier : gauche / droite en alternance pour frotter.
	if event.is_action_pressed("ui_left"):
		rub(-MIN_RUB - 2.0)
	elif event.is_action_pressed("ui_right"):
		rub(MIN_RUB + 2.0)


## Le doigt glisse de dx pixels. Un changement de sens après un geste assez long fait une étincelle.
func rub(dx: float) -> void:
	if phase != Phase.STRIKE or finished or dx == 0.0:
		return
	var dir := 1 if dx > 0.0 else -1
	if dir != _rub_dir:
		if _rub_len >= MIN_RUB:
			charge += SPARK_PER_RUB * Game.tolerance()
			_since_spark = 0.0
			_spark_burst()
			Sfx.play("flint")
			if charge >= 1.0:
				_start_blow()
				return
		_rub_dir = dir
		_rub_len = 0.0
	_rub_len += absf(dx)


func _spark_burst() -> void:
	var origin := Vector2(size.x / 2.0, size.y / 2.0 - 4.0)
	for i in 6:
		_sparks.append([origin, Vector2(randf_range(-60, 60), randf_range(-80, -20)), randf_range(0.3, 0.6)])


func _start_blow() -> void:
	phase = Phase.BLOW
	charge = 1.0
	flame = 0.2
	setup("Allumer le feu", "Garde le doigt sur « Souffler » pour que la flamme reste dans la zone !")
	_blow_button.visible = true


func _end() -> void:
	var result := stars_for(elapsed, off_zone_time)
	var messages := ["Le feu a fini par prendre…", "Joli feu !", "Un feu allumé en un clin d'œil !"]
	finish(result, "%s\nAllumé en %d secondes." % [messages[result - 1], roundi(elapsed)])


static func stars_for(total_time: float, off_zone: float) -> int:
	if total_time <= 10.0 and off_zone <= 1.5:
		return 3
	if total_time <= 18.0:
		return 2
	return 1


func _draw_game() -> void:
	var font := get_theme_default_font()
	var center := Vector2(size.x / 2.0, size.y / 2.0)
	if phase == Phase.STRIKE:
		draw_texture_rect(FLINT, Rect2(center + Vector2(-32, -40), Vector2(64, 64)), false)
		# Deux flèches qui s'écartent et se rapprochent : « glisse de gauche à droite ».
		var gap := 44.0 + sin(_time * 8.0) * 6.0
		for side in [-1.0, 1.0]:
			var tip := center + Vector2(side * gap, 34)
			draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-side * 8, -5), tip + Vector2(-side * 8, 5)]),
					Color.WHITE)
			draw_line(tip + Vector2(-side * 8, 0), tip + Vector2(-side * 20, 0), Color.WHITE, 2.0)
		_draw_gauge(Rect2(center.x - 80, size.y - 52, 160, 8), charge, "Étincelles", Color(1.0, 0.85, 0.3))
	else:
		draw_texture_rect(PIT, Rect2(center + Vector2(-40, -36), Vector2(80, 80)), false)
		var height := 0.3 + flame * 1.2
		var frame := int(_time * 8.0) % 2
		var flame_size := Vector2(48, 48 * height)
		draw_texture_rect_region(FIRE, Rect2(center + Vector2(-flame_size.x / 2.0, 22 - flame_size.y), flame_size),
				Rect2(frame * 16, 0, 16, 16))
		# Jauge de flamme verticale avec sa zone.
		var gauge := Rect2(center.x + 90, center.y - 50, 14, 90)
		draw_rect(gauge, Color(0.2, 0.2, 0.25))
		draw_rect(Rect2(gauge.position.x, gauge.end.y - flame * gauge.size.y, gauge.size.x, flame * gauge.size.y),
				Color(1.0, 0.55, 0.15))
		draw_rect(Rect2(gauge.position.x - 4, gauge.end.y - ZONE.y * gauge.size.y, 3, (ZONE.y - ZONE.x) * gauge.size.y),
				Color(0.55, 1.0, 0.45))
		draw_rect(gauge, Color.WHITE, false, 1.0)
		draw_string(font, Vector2(gauge.position.x - 16, gauge.position.y - 4), "Flamme", HORIZONTAL_ALIGNMENT_LEFT, -1, 9)
		_draw_gauge(Rect2(center.x - 80, size.y - 52, 160, 8), in_zone_time / (CATCH_TIME / Game.tolerance()), "Le feu prend",
				Color(0.55, 1.0, 0.45))
	for spark in _sparks:
		draw_rect(Rect2(spark[0], Vector2(2, 2)), Color(1.0, 0.9, 0.3, clampf(spark[2] * 2.0, 0.0, 1.0)))


func _draw_gauge(rect: Rect2, value: float, label: String, color: Color) -> void:
	var font := get_theme_default_font()
	draw_rect(rect, Color(0.2, 0.2, 0.25))
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(value, 0.0, 1.0), rect.size.y)), color)
	draw_rect(rect, Color.WHITE, false, 1.0)
	draw_string(font, Vector2(rect.position.x, rect.position.y - 3), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 9)
