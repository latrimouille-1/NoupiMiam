extends MiniGame
## Mini-jeu « Les platines » : le disque de gauche tourne à 128 BPM ; celui de droite, plus vite ou plus lent.
## On règle le curseur de vitesse (à droite) jusqu'à ce que les deux voyants clignotent ensemble,
## puis on touche « Enchaîner ». Trois disques.

const LEFT_BPM := 128.0
const RANGE := 0.16                ## le curseur va de -16 % à +16 %
const RECORDS := 3
const COLORS := [Color(1.0, 0.35, 0.65), Color(0.3, 0.9, 1.0)]

var record := 0
var base_bpm := 0.0                # vitesse du disque de droite, curseur au milieu
var pitch := 0.0                   # position du curseur, de -RANGE à +RANGE
var points := 0
var gaps: Array[float] = []        # écart de tempo à chaque enchaînement
var _time := 0.0
var _dragging := false
var _spin := [0.0, 0.0]


func _ready() -> void:
	super()
	setup("Les platines", "Glisse le curseur de vitesse jusqu'à ce que les deux voyants clignotent ensemble, puis « Enchaîner ».")
	add_button("Enchaîner", 0, mix)
	_new_record()


func _new_record() -> void:
	var p := randf_range(0.05, 0.12) * (1.0 if randf() < 0.5 else -1.0)
	base_bpm = LEFT_BPM / (1.0 + p)
	pitch = 0.0


func right_bpm() -> float:
	return base_bpm * (1.0 + pitch)


## Place le curseur (de -RANGE à +RANGE).
func set_pitch(value: float) -> void:
	pitch = clampf(value, -RANGE, RANGE)


## Le pitch qu'il faudrait pour être parfaitement calé (utile aux tests).
func perfect_pitch() -> float:
	return LEFT_BPM / base_bpm - 1.0


func fader_rect() -> Rect2:
	return Rect2(size.x - 44, 52, 22, 120)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed and fader_rect().grow(12).has_point(event.position)
		if _dragging:
			_drag_to(event.position.y)
	elif event is InputEventMouseMotion and _dragging:
		_drag_to(event.position.y)


func _drag_to(y: float) -> void:
	var r := fader_rect()
	var k := clampf((y - r.position.y) / r.size.y, 0.0, 1.0)
	set_pitch(lerpf(RANGE, -RANGE, k))  # en haut : plus vite


## Enchaîne le disque : note l'écart de tempo. Renvoie cet écart (en BPM).
func mix() -> float:
	if finished:
		return 0.0
	var gap := absf(right_bpm() - LEFT_BPM)
	gaps.append(gap)
	points += 2 if gap <= 1.0 * Game.tolerance() else (1 if gap <= 3.0 * Game.tolerance() else 0)
	Sfx.play("scratch", 0.05)
	record += 1
	if record >= RECORDS:
		_end()
	else:
		_new_record()
	return gap


static func stars_for(total_points: int) -> int:
	if total_points >= 5:
		return 3
	if total_points >= 3:
		return 2
	return 1


func _end() -> void:
	var worst := 0.0
	for g in gaps:
		worst = maxf(worst, g)
	finish(stars_for(points), "Trois disques enchaînés ! Plus grand écart : %.1f BPM. La piste n'a rien remarqué." % worst)


func _process(delta: float) -> void:
	_time += delta
	_spin[0] += delta * LEFT_BPM / 60.0 * 1.2
	_spin[1] += delta * right_bpm() / 60.0 * 1.2
	queue_redraw()


func _draw_game() -> void:
	var font := get_theme_default_font()
	draw_rect(Rect2(10, 46, size.x - 20, 132), Color(0.14, 0.14, 0.17))
	for side in 2:
		var c := Vector2(size.x * (0.27 if side == 0 else 0.6), 112)
		var bpm := LEFT_BPM if side == 0 else right_bpm()
		draw_circle(c, 44, Color(0.08, 0.08, 0.1))
		for k in 4:
			draw_arc(c, 18 + k * 6, 0, TAU, 32, Color(0.2, 0.2, 0.24), 1.0)
		draw_circle(c, 12, COLORS[side])
		var a: float = _spin[side] * TAU / 4.0
		draw_line(c, c + Vector2.from_angle(a) * 40, Color(1, 1, 1, 0.5), 2.0)
		# Le voyant : il s'allume sur chaque temps du disque.
		var phase := fmod(_time * bpm / 60.0, 1.0)
		var on := phase < 0.25
		draw_circle(c + Vector2(0, -56), 6, COLORS[side] if on else COLORS[side].darkened(0.7))
		var label := "128 BPM" if side == 0 else "? BPM"
		draw_string(font, Vector2(c.x - 40, 172), label, HORIZONTAL_ALIGNMENT_CENTER, 80, 9, Color.WHITE)
	# Le curseur de vitesse.
	var r := fader_rect()
	draw_rect(Rect2(r.position.x + 9, r.position.y, 4, r.size.y), Color(0.4, 0.4, 0.45))
	draw_line(Vector2(r.position.x, r.get_center().y), Vector2(r.end.x, r.get_center().y), Color(1, 1, 1, 0.4), 1.0)
	var y := lerpf(r.position.y, r.end.y, (RANGE - pitch) / (2.0 * RANGE))
	draw_rect(Rect2(r.position.x, y - 6, r.size.x, 12), Color(0.85, 0.85, 0.9))
	draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(0.2, 0.2, 0.2), 2.0)
	draw_string(font, Vector2(r.position.x - 30, r.position.y - 2), "+ vite", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)
	draw_string(font, Vector2(r.position.x - 30, r.end.y + 10), "- vite", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)
	# L'aiguille d'écart, au milieu : à gauche trop lent, à droite trop rapide.
	var gap := clampf((right_bpm() - LEFT_BPM) / 12.0, -1.0, 1.0)
	var mc := Vector2(size.x * 0.435, 64)
	draw_arc(mc, 16, PI * 1.15, PI * 1.85, 16, Color(1, 1, 1, 0.4), 2.0)
	draw_line(mc, mc + Vector2.from_angle(-PI / 2 + gap * 0.9) * 16, Color(0.4, 1.0, 0.5) if absf(gap) < 0.09 else Color(1.0, 0.5, 0.3), 2.0)
	draw_string(font, Vector2(14, 60), "Disque %d/%d" % [mini(record + 1, RECORDS), RECORDS], HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)
