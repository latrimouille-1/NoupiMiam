extends MiniGame
## Mini-jeu « Fourrer le cochon », sur la table du chef : le cochon est couché sur le dos, le ventre ouvert.
## 1. Farcir : faire glisser 6 cuillerées de farce du saladier jusque dans le ventre.
##    Une cuillerée lâchée à côté s'écrase sur la table (une erreur).
## 2. Coudre : toucher les 6 points de couture dans l'ordre, en zigzag le long du ventre.
##    Toucher un autre point que le suivant est une erreur.
## Étoiles : selon les erreurs et le temps.

const SCOOPS := 6                ## cuillerées pour remplir le ventre
const STITCHES := 6              ## points de couture
const DROP_RADIUS := 26.0        ## tolérance autour de l'ouverture du ventre
const STITCH_RADIUS := 9.0       ## tolérance pour toucher un point de couture
const PINK := Color(0.96, 0.7, 0.72)
const PINK_DARK := Color(0.82, 0.48, 0.52)
const OUTLINE := Color(0.25, 0.12, 0.16)
const STUFFING := Color(0.72, 0.5, 0.26)

var phase := "fill"              # fill, sew, done
var filled := 0
var spills: Array = []           # positions des cuillerées écrasées sur la table
var sewn := 0                    # points de couture faits
var misses := 0
var elapsed := 0.0
var spoon = null                 # position de la cuillère pleine (Vector2) pendant qu'on la porte, ou null
var _squish := 0.0
var _close := 0.0                # le ventre se referme à la fin


func _ready() -> void:
	super()
	setup("Fourrer le cochon", "Fais glisser la farce du saladier jusque dans le ventre du cochon !")


func errors() -> int:
	return spills.size() + misses


static func stars_for(error_count: int, seconds: float) -> int:
	var k := Game.tolerance()
	if error_count <= 1 and seconds <= 24.0 * k:
		return 3
	if error_count <= 3 and seconds <= 40.0 * k:
		return 2
	return 1


# --- Géométrie ---------------------------------------------------------------

func pig_center() -> Vector2:
	return Vector2(size.x * 0.58, 118.0)


## Centre de l'ouverture du ventre (sur le dessus : le cochon est sur le dos).
func slit_center() -> Vector2:
	return pig_center() + Vector2(6, -30)


func bowl_center() -> Vector2:
	return Vector2(size.x * 0.17, 150.0)


## Les points de couture, de gauche à droite, en zigzag de part et d'autre de l'ouverture.
func stitch_points() -> Array:
	var result := []
	for i in STITCHES:
		var x := -42.0 + i * 84.0 / (STITCHES - 1)
		result.append(slit_center() + Vector2(x, -5.0 if i % 2 == 0 else 5.0))
	return result


# --- Gestes ------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if finished:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			press(event.position)
		else:
			release(event.position)
	elif event is InputEventMouseMotion and spoon != null:
		spoon = event.position
	elif event is InputEventMouseMotion and phase == "sew" and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_touch_stitch(event.position, false)  # on peut aussi coudre en glissant d'un point à l'autre


## Doigt posé : prend une cuillerée au saladier, ou touche un point de couture.
func press(pos: Vector2) -> void:
	if phase == "fill" and pos.distance_to(bowl_center()) <= 26.0:
		spoon = pos
		Sfx.play("stir", 0.1, -4.0)
	elif phase == "sew":
		_touch_stitch(pos, true)


## Doigt levé : la cuillerée tombe dans le ventre... ou à côté.
func release(pos: Vector2) -> void:
	if spoon == null:
		return
	spoon = null
	if pos.distance_to(slit_center()) <= DROP_RADIUS * minf(Game.tolerance(), 1.5):
		filled += 1
		_squish = 0.25
		Sfx.play("stuff")
		if filled >= SCOOPS:
			phase = "sew"
			setup("Fourrer le cochon", "Recouds le ventre : touche les points de couture dans l'ordre !")
	elif pos.distance_to(bowl_center()) > 26.0:  # reposée dans le saladier : rien de perdu
		spills.append(pos)
		Sfx.play("oops")


func _touch_stitch(pos: Vector2, count_misses: bool) -> void:
	var points := stitch_points()
	if sewn >= points.size():
		return
	if pos.distance_to(points[sewn]) <= STITCH_RADIUS * minf(Game.tolerance(), 1.5):
		sewn += 1
		Sfx.play("brush", 0.15)
		if sewn >= points.size():
			phase = "done"
			_end()
		return
	if not count_misses:
		return
	for i in points.size():
		if i != sewn and pos.distance_to(points[i]) <= STITCH_RADIUS * minf(Game.tolerance(), 1.5):
			misses += 1  # pas le bon point : le fil fait un nœud
			Sfx.play("oops")
			return


func _process(delta: float) -> void:
	if finished:
		_close = minf(1.0, _close + delta * 3.0)
		queue_redraw()
		return
	elapsed += delta
	_squish = maxf(0.0, _squish - delta)
	queue_redraw()


func _end() -> void:
	var result := stars_for(errors(), elapsed)
	var message := "Cochon farci et recousu en %d s" % int(elapsed)
	message += " sans une miette perdue !" if errors() == 0 else (" (%d erreur%s)." % [errors(), "s" if errors() > 1 else ""])
	finish(result, message)


# --- Dessin --------------------------------------------------------------------

func _draw_game() -> void:
	var font := get_theme_default_font()
	# La table du chef.
	draw_rect(Rect2(0, 92, size.x, size.y - 92), Color(0.55, 0.36, 0.22))
	for k in 5:
		draw_line(Vector2(0, 104 + k * 22), Vector2(size.x, 104 + k * 22), Color(0.45, 0.28, 0.17), 1.0)
	for spot in spills:  # farce écrasée sur la table
		draw_circle(spot, 5.0, STUFFING.darkened(0.15))
		draw_circle(spot + Vector2(4, 2), 3.0, STUFFING.darkened(0.15))
	_draw_pig()
	_draw_bowl()
	# Jauge de remplissage, puis compteur de points de couture.
	var gauge := Rect2(Vector2(size.x - 60, 52), Vector2(48, 7))
	draw_rect(gauge.grow(1), OUTLINE)
	draw_rect(Rect2(gauge.position, Vector2(gauge.size.x * filled / SCOOPS, gauge.size.y)), STUFFING)
	draw_string(font, gauge.position + Vector2(0, -3), "Farce %d/%d" % [filled, SCOOPS], HORIZONTAL_ALIGNMENT_LEFT, -1, 8)
	if phase != "fill":
		draw_string(font, gauge.position + Vector2(0, 20), "Couture %d/%d" % [sewn, STITCHES], HORIZONTAL_ALIGNMENT_LEFT, -1, 8)
	draw_string(font, Vector2(8, 60), "%d s" % int(elapsed), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1, 1, 1, 0.8))
	if errors() > 0:
		draw_string(font, Vector2(8, 72), "Erreurs : %d" % errors(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1.0, 0.6, 0.55))
	# La cuillère pleine qu'on porte.
	if spoon != null:
		draw_line(spoon + Vector2(6, 6), spoon + Vector2(18, 18), Color(0.8, 0.8, 0.85), 2.0)
		draw_circle(spoon, 6.0, Color(0.8, 0.8, 0.85))
		draw_circle(spoon + Vector2(0, -1), 4.5, STUFFING)


func _draw_pig() -> void:
	var c := pig_center()
	var squish := 1.0 + 0.06 * sin(_squish / 0.25 * PI)
	var body := Vector2(88, 38) * Vector2(squish, 2.0 - squish)
	# Pattes en l'air (il est sur le dos), puis le corps.
	for x in [-50.0, -26.0, 30.0, 54.0]:
		var leg := Rect2(c + Vector2(x - 5, -body.y - 12), Vector2(10, 22))
		draw_rect(leg.grow(1.5), OUTLINE)
		draw_rect(leg, PINK)
		draw_rect(Rect2(leg.position, Vector2(10, 4)), Color(0.4, 0.3, 0.3))
	_ellipse(c, body + Vector2(2, 2), OUTLINE)
	_ellipse(c, body, PINK)
	_ellipse(c + Vector2(0, 10), body * Vector2(0.85, 0.55), Color(1.0, 0.8, 0.82))  # ventre plus clair
	# La tête à gauche, le groin, une oreille ; la queue en tire-bouchon à droite.
	var head := c + Vector2(-body.x - 8, 6)
	draw_circle(head, 25.0, OUTLINE)
	draw_circle(head, 23.5, PINK)
	draw_colored_polygon(PackedVector2Array([head + Vector2(4, -20), head + Vector2(20, -30), head + Vector2(16, -12)]), PINK_DARK)
	_ellipse(head + Vector2(-17, 6), Vector2(9, 11), OUTLINE)
	_ellipse(head + Vector2(-17, 6), Vector2(7.5, 9.5), PINK_DARK)
	draw_circle(head + Vector2(-19, 2), 1.8, OUTLINE)
	draw_circle(head + Vector2(-19, 10), 1.8, OUTLINE)
	draw_line(head + Vector2(-4, -6), head + Vector2(2, -4), OUTLINE, 1.5)  # œil fermé
	var tail := c + Vector2(body.x, -4)
	draw_arc(tail + Vector2(6, 0), 5.0, PI, TAU * 1.2, 12, PINK_DARK, 2.5)
	# L'ouverture du ventre, plus ou moins pleine, puis la couture.
	var s := slit_center()
	var open := 1.0 - _close
	_ellipse(s, Vector2(48, 9 * open + 1), OUTLINE)
	if open > 0.05:
		_ellipse(s, Vector2(46, 8 * open), Color(0.45, 0.16, 0.2))
		var fill := float(filled) / SCOOPS
		if fill > 0.0:
			_ellipse(s + Vector2(0, 2 * (1.0 - fill)), Vector2(44 * fill + 2, 7 * fill * open), STUFFING)
	if phase != "fill":
		var points := stitch_points()
		for i in range(1, sewn):
			draw_line(points[i - 1], points[i], Color(0.95, 0.95, 0.9), 1.5)
		for i in points.size():
			var p: Vector2 = points[i]
			if i < sewn:
				draw_circle(p, 2.0, Color(0.95, 0.95, 0.9))
			elif i == sewn:  # le prochain point clignote
				var r := 4.0 + sin(elapsed * 8.0) * 1.2
				draw_arc(p, r, 0, TAU, 16, Color(1.0, 0.9, 0.3), 1.5)
				draw_circle(p, 1.8, Color(1.0, 0.9, 0.3))
			else:
				draw_circle(p, 1.8, Color(1, 1, 1, 0.6))


func _draw_bowl() -> void:
	var b := bowl_center()
	_ellipse(b + Vector2(0, -4), Vector2(28, 8), OUTLINE)
	_ellipse(b + Vector2(0, -4), Vector2(26, 6.5), STUFFING)
	for k in 5:  # morceaux de tomate, pomme, pain
		draw_circle(b + Vector2(-16 + k * 8, -5 + (k % 2) * 2), 2.0, [Color(0.85, 0.25, 0.2), Color(0.95, 0.9, 0.6), Color(0.6, 0.8, 0.3)][k % 3])
	draw_colored_polygon(PackedVector2Array([b + Vector2(-28, -4), b + Vector2(28, -4), b + Vector2(18, 16), b + Vector2(-18, 16)]),
			Color(0.35, 0.55, 0.75))
	draw_polyline(PackedVector2Array([b + Vector2(-28, -4), b + Vector2(-18, 16), b + Vector2(18, 16), b + Vector2(28, -4)]), OUTLINE, 1.5)
	if phase == "fill":
		draw_string(get_theme_default_font(), b + Vector2(-30, 30), "Prends ici", HORIZONTAL_ALIGNMENT_CENTER, 60, 8, Color(1, 1, 1, 0.8))


func _ellipse(center: Vector2, radius: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 32:
		var a := i * TAU / 32.0
		points.append(center + Vector2(cos(a) * radius.x, sin(a) * radius.y))
	draw_colored_polygon(points, color)
