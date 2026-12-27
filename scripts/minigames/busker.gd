extends MiniGame
## Mini-jeu « Le musicien du métro » : il joue une mélodie sur son accordéon (les touches s'allument),
## il faut la rejouer. Trois mélodies de plus en plus longues ; une fausse note : il la rejoue.

const PADS := 4
const ROUNDS := [3, 4, 5]          ## nombre de notes de chaque mélodie
const NOTE_TIME := 0.5             ## durée d'une note quand il joue
const COLORS := [Color(0.95, 0.35, 0.45), Color(0.98, 0.78, 0.25), Color(0.35, 0.85, 0.55), Color(0.35, 0.6, 1.0)]

var round_index := 0
var melody: Array[int] = []        # toute la mélodie (on en joue le début à chaque manche)
var state := "listen"              # listen (il joue), play (à toi), over
var entered := 0                   # notes déjà rejouées
var mistakes := 0
var _timer := 0.6
var _shown := -1                   # note qu'il est en train de jouer
var _lit := {}                     # touche -> temps d'allumage restant
var _time := 0.0


func _ready() -> void:
	super()
	setup("Le musicien du métro", "Écoute sa mélodie, puis rejoue-la en touchant les touches dans le même ordre.")
	for i in ROUNDS[-1]:
		melody.append(randi() % PADS)


func length() -> int:
	return ROUNDS[round_index]


func pad_rect(i: int) -> Rect2:
	var w := 60.0
	var gap := 10.0
	var left := (size.x - PADS * w - (PADS - 1) * gap) / 2.0
	return Rect2(left + i * (w + gap), size.y - 74, w, 56)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in PADS:
			if pad_rect(i).has_point(event.position):
				press(i)


## Touche une touche de l'accordéon.
func press(i: int) -> void:
	if state != "play" or finished:
		return
	_light(i)
	if i == melody[entered]:
		entered += 1
		if entered >= length():
			round_index += 1
			if round_index >= ROUNDS.size():
				state = "over"
				_end()
			else:
				_start_listen(1.0)
	else:
		mistakes += 1
		Sfx.play("oops")
		_start_listen(1.2)  # il rejoue la même mélodie


func _light(i: int) -> void:
	_lit[i] = 0.3
	Sfx.play("busker_%d" % (i + 1), 0.0, -2.0)


func _start_listen(delay: float) -> void:
	state = "listen"
	entered = 0
	_shown = -1
	_timer = delay


func _process(delta: float) -> void:
	_time += delta
	for i in _lit.keys():
		_lit[i] -= delta
		if _lit[i] <= 0.0:
			_lit.erase(i)
	queue_redraw()
	if not finished:
		simulate(delta)


func simulate(delta: float) -> void:
	if state != "listen":
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_shown += 1
	if _shown >= length():
		state = "play"
		return
	_light(melody[_shown])
	_timer = NOTE_TIME / Game.pace()


static func stars_for(mistake_count: int) -> int:
	if mistake_count == 0:
		return 3
	if mistake_count <= 2:
		return 2
	return 1


func _end() -> void:
	var message := "Bravo, l'oreille absolue !" if mistakes == 0 else "Mélodies rejouées avec %d fausse%s note%s." % [mistakes, "s" if mistakes > 1 else "", "s" if mistakes > 1 else ""]
	finish(stars_for(mistakes), message)


func _draw_game() -> void:
	# Le couloir du métro : carrelage, le musicien et son accordéon.
	draw_rect(Rect2(0, 40, size.x, 80), Color(0.85, 0.82, 0.7))
	for x in range(0, int(size.x), 12):
		for y in range(40, 120, 8):
			draw_rect(Rect2(x + (4 if (y / 8) % 2 else 0), y, 11, 7), Color(0.9, 0.88, 0.78))
	draw_rect(Rect2(0, 112, size.x, 8), Color(0.12, 0.32, 0.75))
	var c := Vector2(size.x / 2.0, 90)
	var bounce := absf(sin(_time * 6.0)) * 2.0 if state == "listen" else 0.0
	draw_circle(c + Vector2(0, -22 - bounce), 7, Color(0.9, 0.75, 0.6))      # tête
	draw_rect(Rect2(c.x - 10, c.y - 30 - bounce, 20, 5), Color(0.2, 0.2, 0.3)) # bonnet
	draw_rect(Rect2(c.x - 9, c.y - 15 - bounce, 18, 22), Color(0.45, 0.3, 0.5))
	var squeeze := 4.0 + 3.0 * sin(_time * 8.0) if state == "listen" else 4.0
	draw_rect(Rect2(c.x - 14 - squeeze, c.y - 10, 8, 14), Color(0.8, 0.15, 0.2))
	draw_rect(Rect2(c.x + 6 + squeeze, c.y - 10, 8, 14), Color(0.8, 0.15, 0.2))
	for k in 4:
		draw_line(Vector2(c.x - 6 - squeeze + k * (12 + 2 * squeeze) / 3.0, c.y - 10), Vector2(c.x - 6 - squeeze + k * (12 + 2 * squeeze) / 3.0, c.y + 4), Color(0.2, 0.2, 0.2))
	var font := get_theme_default_font()
	var status := "Écoute bien…" if state == "listen" else ("À toi ! (%d/%d)" % [entered, length()] if state == "play" else "")
	draw_string(font, Vector2(0, 132), status, HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, Color.WHITE)
	draw_string(font, Vector2(8, 132), "Mélodie %d/%d" % [mini(round_index + 1, ROUNDS.size()), ROUNDS.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.8, 0.8, 0.9))
	for i in PADS:
		var r := pad_rect(i)
		var lit := _lit.has(i)
		draw_rect(r, COLORS[i] if lit else COLORS[i].darkened(0.55))
		draw_rect(r, Color.WHITE if lit else COLORS[i].darkened(0.2), false, 2.0)
		draw_string(font, r.position + Vector2(0, 34), ["Do", "Mi", "Sol", "Do"][i], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 11, Color.WHITE)
