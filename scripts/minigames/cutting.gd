extends MiniGame
## Mini-jeu « Découper le cochon » : trancher le cochon le long des pointillés,
## d'un trait de haut en bas. Plus le trait suit la ligne, plus la tranche est belle.

const PIG := preload("res://assets/sprites/pig_spit.png")
const ZOOM := 6.0
const LINES := [0.24, 0.42, 0.6, 0.78]  ## position des lignes sur la largeur du cochon
const MIN_COVER := 0.6       ## le trait doit couvrir au moins 60 % de la hauteur du cochon
const ACCEPT_DISTANCE := 30.0  ## au-delà, le trait est trop loin de toute ligne
const PERFECT_DEVIATION := 5.0  ## écart moyen (pixels) pour une tranche parfaite
const GOOD_DEVIATION := 10.0
const COOKED := Color(0.8, 0.5, 0.3)

var cuts := {}  # indice de ligne -> points (2, 1 ou 0)
var _stroke := PackedVector2Array()
var _slashes: Array = []  # [début, fin, vie restante]
var _feedback := ""
var _feedback_color := Color.WHITE


func _ready() -> void:
	super()
	setup("Découper le cochon", "Tranche d'un trait de haut en bas, bien le long des pointillés !")


func pig_rect() -> Rect2:
	var pig_size := Vector2(PIG.get_size()) * ZOOM
	return Rect2((size - pig_size) / 2.0 + Vector2(0, -2), pig_size)


func line_x(i: int) -> float:
	var rect := pig_rect()
	return rect.position.x + LINES[i] * rect.size.x


func _process(delta: float) -> void:
	if finished:
		return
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


static func cut_points(deviation: float) -> int:
	if deviation <= PERFECT_DEVIATION:
		return 2
	if deviation <= GOOD_DEVIATION:
		return 1
	return 0


## Un trait du doigt (liste de points). Renvoie la ligne coupée, ou -1 si le trait ne compte pas.
func cut_stroke(points: PackedVector2Array) -> int:
	if finished or points.size() < 2:
		return -1
	var rect := pig_rect()
	var top := INF
	var bottom := -INF
	var sum_x := 0.0
	for p in points:
		top = minf(top, p.y)
		bottom = maxf(bottom, p.y)
		sum_x += p.x
	var cover := (minf(bottom, rect.end.y) - maxf(top, rect.position.y)) / rect.size.y
	if cover < MIN_COVER:
		_say("Tranche d'un trait, de haut en bas !", Color(1.0, 0.85, 0.4))
		return -1
	# La ligne pas encore coupée la plus proche du trait.
	var mean_x := sum_x / points.size()
	var best := -1
	for i in LINES.size():
		if not cuts.has(i) and (best < 0 or absf(line_x(i) - mean_x) < absf(line_x(best) - mean_x)):
			best = i
	if best < 0 or absf(line_x(best) - mean_x) > ACCEPT_DISTANCE:
		_say("Suis les pointillés !", Color(1.0, 0.85, 0.4))
		return -1
	# Écart moyen à la ligne, sur la hauteur du cochon.
	var deviation := 0.0
	var counted := 0
	for p in points:
		if p.y >= rect.position.y and p.y <= rect.end.y:
			deviation += absf(p.x - line_x(best))
			counted += 1
	deviation /= maxi(1, counted)
	var won := cut_points(deviation)
	cuts[best] = won
	_slashes.append([points[0], points[points.size() - 1], 0.3])
	Sfx.play("chop")
	match won:
		2:
			_say("Tranche parfaite !", Color(0.6, 1.0, 0.5))
		1:
			_say("Belle tranche.", Color(1.0, 0.85, 0.4))
		_:
			_say("Un peu de travers…", Color(1.0, 0.45, 0.4))
	if cuts.size() >= LINES.size():
		var total := 0
		for c in cuts.values():
			total += c
		var result := stars_for_ratio(float(total) / (LINES.size() * 2))
		var messages := ["Des tranches un peu tordues…", "De belles tranches !", "Découpé comme un vrai chef !"]
		finish(result, messages[result - 1])
	return best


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
	for slash in _slashes:
		draw_line(slash[0], slash[1], Color(1, 1, 1, slash[2] / 0.3), 2.0)
	if _stroke.size() >= 2:
		draw_polyline(_stroke, Color(1, 1, 1, 0.8), 2.0)
	draw_string(font, Vector2(0, rect.end.y + 22), "Tranches : %d / %d" % [cuts.size(), LINES.size()],
			HORIZONTAL_ALIGNMENT_CENTER, size.x, 10)
	if _feedback != "":
		draw_string(font, Vector2(0, rect.end.y + 38), _feedback, HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, _feedback_color)
