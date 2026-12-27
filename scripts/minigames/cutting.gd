extends MiniGame
## Mini-jeu « Découper le cochon » : trancher le cochon le long des pointillés,
## d'un trait de haut en bas. Plus le trait suit la ligne, plus la tranche est belle.

const PIG := preload("res://assets/sprites/pig_spit.png")
const ZOOM := 6.0
const LINES := [0.24, 0.42, 0.6, 0.78]  ## position des lignes sur la largeur du cochon
const MIN_COVER := 0.6        ## en dessous de 60 % de la hauteur du cochon, le trait ne compte pas
const FULL_COVER := 0.9       ## en dessous de 90 %, la tranche n'est pas faite jusqu'au bout : un point de moins
const ACCEPT_DISTANCE := 9.0  ## plus loin de toute ligne, c'est une entaille ratée (une erreur)
const PERFECT_MEAN := 2.0     ## écart moyen à la ligne (pixels) pour une tranche parfaite...
const PERFECT_MAX := 4.0      ## ... sans jamais s'en écarter de plus de 4 pixels
const GOOD_MEAN := 4.0
const GOOD_MAX := 7.0
const SAMPLE_STEP := 2.0      ## le trait est mesuré tous les 2 pixels, même si le doigt va vite
const COOKED := Color(0.8, 0.5, 0.3)

var cuts := {}  # indice de ligne -> points (2, 1 ou 0)
var errors := 0  # entailles à côté des pointillés
var _scars: Array = []  # [début, fin] des entailles ratées, qui restent sur la viande
var _stroke := PackedVector2Array()
var _slashes: Array = []  # [début, fin, vie restante]
var _feedback := ""
var _feedback_color := Color.WHITE


func _ready() -> void:
	super()
	setup("Découper le cochon", "Tranche d'un trait de haut en bas, pile sur les pointillés : à côté, tu abîmes la viande !")


func pig_rect() -> Rect2:
	var pig_size := Vector2(PIG.get_size()) * ZOOM
	return Rect2((size - pig_size) / 2.0 + Vector2(0, -2), pig_size)


func line_x(i: int) -> float:
	var rect := pig_rect()
	return rect.position.x + LINES[i] * rect.size.x


func _process(delta: float) -> void:
	if finished:
		return
	for scar in _scars:  # entailles ratées
		draw_line(scar[0], scar[1], Color(0.45, 0.15, 0.1), 2.0)
	for slash in _slashes:
		slash[2] -= delta
	_slashes = _slashes.filter(func(s: Array) -> bool: return s[2] > 0.0)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_stroke = PackedVector2Array([event.position])
		else:
			_stroke.append(event.position)
			cut_stroke(_stroke)
			_stroke = PackedVector2Array()
		accept_event()
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and not _stroke.is_empty():
		_stroke.append(event.position)
		accept_event()


static func cut_points(mean: float, worst: float) -> int:
	var k := Game.tolerance()
	if mean <= PERFECT_MEAN * k and worst <= PERFECT_MAX * k:
		return 2
	if mean <= GOOD_MEAN * k and worst <= GOOD_MAX * k:
		return 1
	return 0


## Points du trait tous les SAMPLE_STEP pixels : un geste rapide ne donne que quelques points
## au doigt, qu'il faut relier pour mesurer tout le trait.
static func resample(points: PackedVector2Array) -> PackedVector2Array:
	var result := PackedVector2Array([points[0]])
	for i in range(1, points.size()):
		var a := points[i - 1]
		var b := points[i]
		var steps := maxi(1, ceili(a.distance_to(b) / SAMPLE_STEP))
		for k in range(1, steps + 1):
			result.append(a.lerp(b, float(k) / steps))
	return result


## Un trait du doigt (liste de points). Renvoie la ligne coupée, ou -1 si le trait ne compte pas.
func cut_stroke(points: PackedVector2Array) -> int:
	if finished or points.size() < 2:
		return -1
	var rect := pig_rect()
	var inside := PackedVector2Array()  # le trait, sur la hauteur du cochon seulement
	for p in resample(points):
		if p.y >= rect.position.y and p.y <= rect.end.y:
			inside.append(p)
	var top := INF
	var bottom := -INF
	var sum_x := 0.0
	for p in inside:
		top = minf(top, p.y)
		bottom = maxf(bottom, p.y)
		sum_x += p.x
	var cover := (bottom - top) / rect.size.y if inside.size() >= 2 else 0.0
	if cover < MIN_COVER:
		_say("Tranche d'un trait, de haut en bas !", Color(1.0, 0.85, 0.4))
		return -1
	var mean_x := sum_x / inside.size()
	if mean_x < rect.position.x or mean_x > rect.end.x:
		_say("Tranche le cochon !", Color(1.0, 0.85, 0.4))
		return -1
	# La ligne la plus proche du trait.
	var best := 0
	for i in LINES.size():
		if absf(line_x(i) - mean_x) < absf(line_x(best) - mean_x):
			best = i
	if absf(line_x(best) - mean_x) > ACCEPT_DISTANCE * Game.tolerance():
		errors += 1
		_scars.append([inside[0], inside[inside.size() - 1]])
		Sfx.play("oops")
		_say("Pas là ! Tu abîmes la viande.", Color(1.0, 0.45, 0.4))
		return -1
	if cuts.has(best):
		_say("Celle-là est déjà tranchée.", Color(1.0, 0.85, 0.4))
		return -1
	# Écart à la ligne : en moyenne et au pire, sur toute la hauteur du cochon.
	var mean := 0.0
	var worst := 0.0
	for p in inside:
		var d := absf(p.x - line_x(best))
		mean += d
		worst = maxf(worst, d)
	mean /= inside.size()
	var won := cut_points(mean, worst)
	var complete := cover >= FULL_COVER
	if not complete:
		won = maxi(0, won - 1)
	cuts[best] = won
	_slashes.append([inside[0], inside[inside.size() - 1], 0.3])
	Sfx.play("chop")
	if not complete:
		_say("Pas jusqu'au bout…", Color(1.0, 0.45, 0.4))
	else:
		match won:
			2:
				_say("Tranche parfaite !", Color(0.6, 1.0, 0.5))
			1:
				_say("Un peu de travers.", Color(1.0, 0.85, 0.4))
			_:
				_say("Tranche ratée…", Color(1.0, 0.45, 0.4))
	if cuts.size() >= LINES.size():
		var result := stars_for(cuts.values(), errors)
		var messages := ["Des tranches un peu tordues…", "De belles tranches !", "Découpé comme un vrai chef !"]
		finish(result, messages[result - 1])
	return best


## Étoiles : les points des tranches (2 par tranche parfaite), moins 1 par entaille ratée.
static func stars_for(cut_values: Array, error_count: int) -> int:
	var total := 0
	for c in cut_values:
		total += c
	return stars_for_ratio(float(total - error_count) / (LINES.size() * 2))


func _say(text: String, color: Color) -> void:
	_feedback = text
	_feedback_color = color


func _draw_game() -> void:
	var font := get_theme_default_font()
	var rect := pig_rect()
	draw_texture_rect(PIG, rect, false, COOKED)
	for i in LINES.size():
		var x := line_x(i)
		if cuts.has(i):  # tranche faite : une fente sombre
			draw_line(Vector2(x, rect.position.y - 4), Vector2(x, rect.end.y + 4), BACKGROUND, 3.0)
		else:
			draw_dashed_line(Vector2(x, rect.position.y - 6), Vector2(x, rect.end.y + 6), Color.WHITE, 1.0, 4.0)
	for scar in _scars:  # entailles ratées
		draw_line(scar[0], scar[1], Color(0.45, 0.15, 0.1), 2.0)
	for slash in _slashes:
		draw_line(slash[0], slash[1], Color(1, 1, 1, slash[2] / 0.3), 2.0)
	if _stroke.size() >= 2:
		draw_polyline(_stroke, Color(1, 1, 1, 0.8), 2.0)
	var count := "Tranches : %d / %d" % [cuts.size(), LINES.size()]
	if errors > 0:
		count += "   Entailles ratées : %d" % errors
	draw_string(font, Vector2(0, rect.end.y + 22), count,
			HORIZONTAL_ALIGNMENT_CENTER, size.x, 10)
	if _feedback != "":
		draw_string(font, Vector2(0, rect.end.y + 38), _feedback, HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, _feedback_color)
