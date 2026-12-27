extends MiniGame
## Mini-jeu « Le mur tagué » : taguer un grand « N » à la bombe, point par point, en rythme.
## Chaque point s'allume sur un temps (un cercle se resserre dessus) : on le touche pile sur le temps.

const BPM := 100.0
const COUNT_IN := 4                ## temps d'attente avant le premier point
const PERFECT := 0.12              ## secondes d'écart pour « Pile ! »
const GOOD := 0.25                 ## secondes d'écart pour « Bien »
const HIT_RADIUS := 16.0
const PAINT := Color(1.0, 0.3, 0.65)

var dots: Array[Vector2] = []      # le tracé, en coordonnées du mini-jeu
var results: Array[int] = []       # pour chaque point : -1 à venir, 0 raté, 1 bien, 2 pile
var elapsed := 0.0
var _last_tick := -1
var _flashes: Array = []           # [position, texte, âge]


func _ready() -> void:
	super()
	setup("Le mur tagué", "Touche chaque point quand le cercle se referme dessus, en rythme avec la basse !")


func _layout() -> void:
	if not dots.is_empty():
		return
	var base := Vector2(size.x / 2.0 - 50, 170)
	var h := 100.0
	for k in 4:  # montant gauche, de bas en haut
		dots.append(base + Vector2(0, -h * k / 3.0))
	for k in range(1, 5):  # diagonale vers le bas
		dots.append(base + Vector2(100.0 * k / 4.0, -h + h * k / 4.0))
	for k in range(1, 5):  # montant droit, de bas en haut
		dots.append(base + Vector2(100, -h * k / 4.0))
	results.resize(dots.size())
	results.fill(-1)


func beat_len() -> float:
	return 60.0 / BPM


## Moment où il faut toucher le point i.
func dot_time(i: int) -> float:
	return (COUNT_IN + i) * beat_len()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap(event.position)


## Touche le mur à cet endroit (at : le moment, par défaut maintenant).
func tap(pos: Vector2, at := -1.0) -> int:
	_layout()
	if finished:
		return -1
	var now := elapsed if at < 0.0 else at
	for i in dots.size():
		if results[i] != -1 or pos.distance_to(dots[i]) > HIT_RADIUS * minf(Game.tolerance(), 1.5):
			continue
		var gap := absf(now - dot_time(i))
		if gap > good() * 2.0:
			continue  # trop tôt : on ignore
		results[i] = 2 if gap <= PERFECT * Game.tolerance() else (1 if gap <= good() else 0)
		Sfx.play("spray", 0.1)
		_flashes.append([dots[i], ["Raté", "Bien", "Pile !"][results[i]], 0.0])
		_check_end()
		return results[i]
	return -1


func _process(delta: float) -> void:
	for f in _flashes:
		f[2] += delta
	_flashes = _flashes.filter(func(f: Array) -> bool: return f[2] < 0.6)
	queue_redraw()
	if not finished:
		simulate(delta)


func simulate(delta: float) -> void:
	_layout()
	elapsed += delta
	var tick := int(elapsed / beat_len())
	if tick != _last_tick:
		_last_tick = tick
		Sfx.play("blip", 0.0, -8.0 if tick >= COUNT_IN else -2.0)
	for i in dots.size():  # point laissé passer : raté
		if results[i] == -1 and elapsed > dot_time(i) + good() * 2.0:
			results[i] = 0
			_flashes.append([dots[i], "Raté", 0.0])
	_check_end()


## Fenêtre « Bien » (plus large quand c'est facile).
func good() -> float:
	return GOOD * Game.tolerance()


func score() -> int:
	var total := 0
	for r in results:
		total += maxi(0, r)
	return total


static func stars_for(points: int, max_points: int) -> int:
	var k := float(points) / max_points
	if k >= 0.85:
		return 3
	if k >= 0.5:
		return 2
	return 1


func _check_end() -> void:
	if finished or results.has(-1):
		return
	var s := stars_for(score(), dots.size() * 2)
	finish(s, "Tag « N » signé : %d points sur %d. Le mur est à toi !" % [score(), dots.size() * 2])


func _draw_game() -> void:
	_layout()
	# Le mur de béton, couvert de vieux tags.
	var wall := Rect2(20, 40, size.x - 40, 150)
	draw_rect(wall, Color(0.5, 0.5, 0.52))
	var font := get_theme_default_font()
	draw_string(font, wall.position + Vector2(10, 30), "TECHNO", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.3, 0.8, 0.9, 0.35))
	draw_string(font, wall.position + Vector2(wall.size.x - 70, 140), "4/4", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1.0, 0.85, 0.2, 0.35))
	# La peinture : entre deux points réussis, un trait épais.
	for i in dots.size():
		if results[i] > 0:
			draw_circle(dots[i], 7.0, PAINT)
			if i > 0 and results[i - 1] > 0:
				draw_line(dots[i - 1], dots[i], PAINT, 10.0)
		elif results[i] == 0:
			draw_circle(dots[i], 4.0, Color(PAINT, 0.35))
	# Le prochain point : il clignote, un cercle se referme dessus.
	for i in dots.size():
		if results[i] != -1:
			continue
		var until := dot_time(i) - elapsed
		if until > beat_len() * 2.0:
			draw_circle(dots[i], 3.0, Color(1, 1, 1, 0.25))
			continue
		var k := clampf(until / (beat_len() * 2.0), 0.0, 1.0)
		draw_arc(dots[i], 6.0 + 22.0 * k, 0, TAU, 24, Color(1, 1, 1, 0.9), 2.0)
		draw_circle(dots[i], 6.0, Color(1, 1, 1, 0.8))
	for f in _flashes:
		draw_string(font, f[0] + Vector2(-20, -14 - f[2] * 20), f[1], HORIZONTAL_ALIGNMENT_CENTER, 40, 9, Color(1, 1, 0.6, 1.0 - f[2] / 0.6))
	if elapsed < dot_time(0):
		var n := COUNT_IN - int(elapsed / beat_len())
		draw_string(font, Vector2(0, 120), str(n), HORIZONTAL_ALIGNMENT_CENTER, size.x, 28, Color.WHITE)
	draw_string(font, Vector2(8, size.y - 10), "Points : %d" % score(), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)
