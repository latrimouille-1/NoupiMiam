extends MiniGame
## Mini-jeu « Planter les trépieds » : un curseur va et vient sur une barre ;
## il faut taper quand il est dans la zone verte pour enfoncer chaque branche.
## 6 branches, 3 par trépied. La zone change de place, et le curseur accélère.

const BRANCHES := 6
const PERFECT_HALF := 0.05  ## demi-largeur de la zone parfaite (barre de 0 à 1)
const GOOD_HALF := 0.12     ## demi-largeur de la zone correcte
const START_SPEED := 0.9    ## longueurs de barre par seconde
const SPEED_STEP := 0.12
const PAUSE := 0.45

var marker := 0.0
var direction := 1.0
var speed := START_SPEED * Game.pace()
var zone_center := 0.5
var hits: Array[int] = []  # points de chaque branche : 2, 1 ou 0
var _pause := 0.0
var _feedback := ""
var _feedback_color := Color.WHITE


func _ready() -> void:
	super()
	setup("Planter les trépieds", "Tape quand le curseur est dans la zone verte pour enfoncer chaque branche !")
	add_button("Taper !", 1, hit)
	_new_zone()


func _new_zone() -> void:
	zone_center = randf_range(0.2, 0.8)


func _process(delta: float) -> void:
	if finished:
		return
	simulate(delta)
	queue_redraw()


func simulate(delta: float) -> void:
	if _pause > 0.0:
		_pause -= delta
		return
	marker += direction * speed * delta
	if marker >= 1.0:
		marker = 2.0 - marker
		direction = -1.0
	elif marker <= 0.0:
		marker = -marker
		direction = 1.0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		hit()
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		hit()


static func hit_points(offset: float) -> int:
	if absf(offset) <= PERFECT_HALF * Game.tolerance():
		return 2
	if absf(offset) <= GOOD_HALF * Game.tolerance():
		return 1
	return 0


func hit() -> void:
	if finished or _pause > 0.0:
		return
	var p := hit_points(marker - zone_center)
	hits.append(p)
	Sfx.play("hammer")
	match p:
		2:
			_feedback = "En plein dans le mille !"
			_feedback_color = Color(0.6, 1.0, 0.5)
		1:
			_feedback = "Bien enfoncée."
			_feedback_color = Color(1.0, 0.85, 0.4)
		_:
			_feedback = "Elle penche un peu…"
			_feedback_color = Color(1.0, 0.45, 0.4)
	speed += SPEED_STEP * Game.pace()
	if hits.size() >= BRANCHES:
		var total := 0
		for h in hits:
			total += h
		var result := stars_for_ratio(float(total) / (BRANCHES * 2))
		var messages := ["Les trépieds tiennent… à peu près.", "De bons trépieds !", "Des trépieds solides comme le roc !"]
		finish(result, messages[result - 1])
	else:
		_pause = PAUSE
		_new_zone()


func _draw_game() -> void:
	var font := get_theme_default_font()
	var center := Vector2(size.x / 2.0, size.y / 2.0)
	var outline := Color(0.13, 0.13, 0.2)
	var wood := Color(0.56, 0.34, 0.23)

	# Les deux trépieds se montent branche après branche.
	for t in 2:
		var top := center + Vector2(-90.0 if t == 0 else 90.0, -48.0)
		for i in 3:
			var index := t * 3 + i
			var foot := top + Vector2((i - 1) * 22.0, 62.0)
			if index < hits.size():
				var tilt := Vector2(10.0 if hits[index] == 0 else 0.0, 0.0)  # branche ratée : elle penche
				draw_line(top + tilt, foot, outline, 6.0)
				draw_line(top + tilt, foot, wood, 3.0)
			elif index == hits.size():
				draw_dashed_line(top, foot, Color(1, 1, 1, 0.5), 1.0, 4.0)
		draw_circle(top, 3.0, outline if t * 3 < hits.size() else Color(1, 1, 1, 0.3))
	draw_line(Vector2(0, center.y + 15), Vector2(size.x, center.y + 15), Color(0.3, 0.5, 0.2), 2.0)

	# La barre de visée.
	var bar := Rect2(center.x - 120, size.y - 66, 240, 12)
	draw_rect(bar, Color(0.2, 0.2, 0.25))
	draw_rect(Rect2(bar.position.x + (zone_center - GOOD_HALF * Game.tolerance()) * bar.size.x, bar.position.y,
			GOOD_HALF * Game.tolerance() * 2.0 * bar.size.x, bar.size.y), Color(0.35, 0.6, 0.3))
	draw_rect(Rect2(bar.position.x + (zone_center - PERFECT_HALF * Game.tolerance()) * bar.size.x, bar.position.y,
			PERFECT_HALF * Game.tolerance() * 2.0 * bar.size.x, bar.size.y), Color(0.55, 1.0, 0.45))
	draw_rect(bar, Color.WHITE, false, 1.0)
	var mx := bar.position.x + marker * bar.size.x
	draw_colored_polygon(PackedVector2Array([Vector2(mx - 5, bar.position.y - 8), Vector2(mx + 5, bar.position.y - 8),
			Vector2(mx, bar.position.y - 1)]), Color.WHITE)
	draw_line(Vector2(mx, bar.position.y), Vector2(mx, bar.end.y), Color.WHITE, 2.0)

	draw_string(font, Vector2(0, bar.position.y - 14), "Branche %d / %d" % [mini(hits.size() + 1, BRANCHES), BRANCHES],
			HORIZONTAL_ALIGNMENT_CENTER, size.x, 10)
	if _feedback != "":
		draw_string(font, Vector2(0, bar.end.y + 16), _feedback, HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, _feedback_color)
