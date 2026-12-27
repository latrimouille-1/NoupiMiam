extends MiniGame
## Mini-jeu « Faire cuire le cochon » : chaque face du cochon a sa jauge de cuisson.
## - la face tournée vers le feu cuit, de plus en plus vite si on ne la tourne pas : il faut tourner ;
## - le feu baisse tout seul : on remet une bûche (trop de feu, et ça brûle) ;
## - on sert quand les deux faces sont dorées. Trop tôt : pas cuit ; trop tard : brûlé.

const PIG := preload("res://assets/sprites/pig_spit.png")
const FIRE := preload("res://assets/sprites/fire.png")
const ZOOM := 5.0
const IDEAL := 0.75             ## cuisson parfaite
const GOLDEN := Vector2(0.65, 0.85)  ## zone dorée sur les jauges
const BURNT := 1.0              ## au-delà, c'est brûlé
const CHARRED := 1.25           ## complètement carbonisé : la partie s'arrête
const COOK_RATE := 0.07         ## cuisson par seconde à plein feu
const EXPOSURE_BOOST := 0.35    ## la face du bas cuit plus vite à chaque seconde sans tourner
const HEAT_DECAY := 0.045       ## le feu baisse de tant par seconde
const LOG_HEAT := 0.3           ## une bûche ranime le feu de tant
const RAW := Color(0.93, 0.67, 0.71)
const COOKED := Color(0.75, 0.45, 0.22)
const BURNT_COLOR := Color(0.18, 0.12, 0.1)

var sides: Array[float] = [0.0, 0.0]  # cuisson de chaque face, de 0 (cru) à 1 (brûlé)
var down := 0                          # face tournée vers le feu
var exposure := 0.0                    # secondes depuis le dernier tour
var heat := 0.7                        # force du feu, de 0 à 1
var turns := 0
var _flip := 0.0                       # animation du retournement (0 = rien, 1 = début)
var _time := 0.0
var _sizzle: AudioStreamPlayer


func _ready() -> void:
	super()
	setup("Faire cuire le cochon",
			"Tourne souvent, garde le feu vif, et sers quand les deux faces sont dorées !")
	add_button("Bûche", -1, add_log)
	add_button("Servir", 0, serve)
	add_button("Tourner", 1, turn)
	_sizzle = AudioStreamPlayer.new()
	_sizzle.stream = Sfx.stream("sizzle")
	_sizzle.finished.connect(_sizzle.play)
	add_child(_sizzle)
	_sizzle.play()


func _process(delta: float) -> void:
	if finished:
		return
	simulate(delta)
	_time += delta
	_flip = maxf(0.0, _flip - delta * 4.0)
	_sizzle.volume_db = linear_to_db(clampf(heat, 0.05, 1.0)) - 4.0
	queue_redraw()


## Fait avancer la cuisson (séparé de _process pour les tests).
func simulate(delta: float) -> void:
	heat = maxf(0.05, heat - HEAT_DECAY * Game.pace() * delta)
	exposure += delta
	var rate := COOK_RATE * Game.pace() * heat * (1.0 + exposure * EXPOSURE_BOOST)
	sides[down] = minf(CHARRED, sides[down] + rate * delta)
	if sides[down] >= CHARRED:
		finish(1, "Oh non, le cochon est carbonisé !\nPense à le tourner plus souvent.")


func turn() -> void:
	if finished:
		return
	down = 1 - down
	exposure = 0.0
	turns += 1
	_flip = 1.0
	Sfx.play("creak")


func add_log() -> void:
	if finished:
		return
	heat = minf(1.0, heat + LOG_HEAT)
	Sfx.play("hammer")


func serve() -> void:
	if finished:
		return
	var result := stars_for(sides)
	var worst := maxf(absf(sides[0] - IDEAL), absf(sides[1] - IDEAL))
	var message := "Cuisson parfaite, bien doré de partout !"
	if sides[0] >= BURNT or sides[1] >= BURNT:
		message = "Une face est brûlée…"
	elif result < 3 and minf(sides[0], sides[1]) < IDEAL - 0.08:
		message = "Pas tout à fait cuit…" if worst > 0.16 else "Presque doré, encore un peu !"
	elif result < 3:
		message = "Un peu trop grillé." if worst > 0.16 else "Bien cuit, un peu trop grillé par endroits."
	finish(result, message)


static func stars_for(cooking: Array[float]) -> int:
	if cooking[0] >= BURNT or cooking[1] >= BURNT:
		return 1
	var worst := maxf(absf(cooking[0] - IDEAL), absf(cooking[1] - IDEAL))
	if worst <= 0.08:
		return 3
	if worst <= 0.16:
		return 2
	return 1


## Teinte du sprite du cochon (le même doré que sur le feu de camp).
static func pig_tint(value: float) -> Color:
	if value <= IDEAL:
		return Color.WHITE.lerp(Color(0.8, 0.5, 0.3), value / IDEAL)
	return Color(0.8, 0.5, 0.3).lerp(Color(0.25, 0.18, 0.15), clampf((value - IDEAL) / (CHARRED - IDEAL), 0.0, 1.0))


## Couleur des jauges.
static func side_color(value: float) -> Color:
	if value <= IDEAL:
		return RAW.lerp(COOKED, value / IDEAL)
	return COOKED.lerp(BURNT_COLOR, clampf((value - IDEAL) / (CHARRED - IDEAL), 0.0, 1.0))


func _draw_game() -> void:
	var font := get_theme_default_font()
	var center := Vector2(size.x / 2.0, size.y / 2.0 + 4.0)
	var up := 1 - down

	# Le feu, dont la hauteur suit la force.
	var flame := Vector2(16, 16) * ZOOM * Vector2(1.0, 0.5 + heat * 0.7)
	var frame := int(_time * 6.0) % 2
	draw_texture_rect_region(FIRE, Rect2(center + Vector2(-flame.x / 2.0, 52 - flame.y), flame),
			Rect2(frame * 16, 0, 16, 16))

	# Le cochon : on voit la face du dessus ; il s'aplatit pendant qu'on le retourne.
	var pig_size := Vector2(PIG.get_size()) * ZOOM
	var squash := absf(cos(_flip * PI)) if _flip > 0.0 else 1.0
	var pig_rect := Rect2(center.x - pig_size.x / 2.0, center.y - 14 - pig_size.y * squash / 2.0,
			pig_size.x, pig_size.y * maxf(squash, 0.1))
	draw_texture_rect(PIG, pig_rect, false, pig_tint(sides[up] if _flip < 0.5 else sides[down]))
	draw_line(Vector2(center.x - pig_size.x / 2.0 - 16, center.y - 14), Vector2(center.x + pig_size.x / 2.0 + 16, center.y - 14),
			Color(0.6, 0.65, 0.7), 2.0)

	# Fumée noire quand la face du bas brûle.
	if sides[down] > GOLDEN.y:
		for i in 6:
			var t := fmod(_time * 0.8 + i / 6.0, 1.0)
			draw_circle(center + Vector2(sin(i * 2.3 + _time) * 20.0, -20 - t * 50.0), 3.0 + t * 4.0,
					Color(0.15, 0.15, 0.15, 0.6 * (1.0 - t)))
		draw_string(font, Vector2(0, center.y - 58), "Ça brûle, tourne !", HORIZONTAL_ALIGNMENT_CENTER, size.x, 12,
				Color(1, 0.45, 0.35))

	# Jauges des deux faces.
	for face in 2:
		var x := center.x - 150.0 if face == 0 else center.x + 130.0
		_draw_gauge(Rect2(x, center.y - 60, 20, 100), sides[face], face == down)
		draw_string(font, Vector2(x - 20, center.y - 64), "Face %d" % (face + 1), HORIZONTAL_ALIGNMENT_CENTER, 60, 10)

	# Force du feu.
	var bar := Rect2(center.x - 50, size.y - 50, 100, 6)
	draw_rect(bar, Color(0.2, 0.2, 0.25))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * heat, bar.size.y)), Color(1.0, 0.55, 0.15))
	draw_rect(bar, Color.WHITE, false, 1.0)
	draw_string(font, Vector2(bar.position.x - 30, bar.end.y + 1), "Feu", HORIZONTAL_ALIGNMENT_LEFT, -1, 9)


func _draw_gauge(rect: Rect2, value: float, on_fire: bool) -> void:
	var h := rect.size.y / CHARRED
	draw_rect(rect, Color(0.2, 0.2, 0.25))
	var level := minf(value, CHARRED) * h
	draw_rect(Rect2(rect.position.x, rect.end.y - level, rect.size.x, level), side_color(value))
	# Zone dorée et limite « brûlé ».
	var top := rect.end.y - GOLDEN.y * h
	var bottom := rect.end.y - GOLDEN.x * h
	draw_rect(Rect2(rect.position.x - 4, top, 3, bottom - top), Color(1.0, 0.85, 0.3))
	draw_rect(Rect2(rect.end.x + 1, top, 3, bottom - top), Color(1.0, 0.85, 0.3))
	draw_line(Vector2(rect.position.x, rect.end.y - BURNT * h), Vector2(rect.end.x, rect.end.y - BURNT * h),
			Color(1, 0.3, 0.3), 1.0)
	draw_rect(rect, Color.WHITE, false, 1.0)
	if on_fire:  # petite flamme sous la face qui cuit
		var base := Vector2(rect.get_center().x, rect.end.y + 4)
		draw_colored_polygon(PackedVector2Array([base + Vector2(-5, 8), base + Vector2(5, 8), base]), Color(1.0, 0.6, 0.15))
