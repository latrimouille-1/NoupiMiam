extends MiniGame
## Mini-jeu « La piste de danse » : des flèches de lumière tombent sur trois couloirs, au rythme de la techno ;
## on touche le couloir quand la lumière arrive sur la ligne. L'héroïne et sa bande dansent à côté.

const Plushies := preload("res://scripts/plushies.gd")
const HERO := preload("res://assets/sprites/hero.png")
const BARBU := preload("res://assets/sprites/barbu.png")
const BPM := 128.0
const LANES := 3
const COUNT_IN := 4
const FALL := 1.3                  ## secondes pour tomber du haut jusqu'à la ligne
const PERFECT := 0.1
const GOOD := 0.2
const COLORS := [Color(1.0, 0.3, 0.65), Color(0.3, 0.9, 1.0), Color(0.75, 1.0, 0.3)]
## La chorégraphie : [temps (en battements après le décompte), couloir].
const CHART := [
	[0, 0], [1, 1], [2, 2], [3, 1], [4, 0], [5, 2], [6, 0], [7, 2],
	[8, 1], [8.5, 1], [9, 0], [10, 2], [10.5, 2], [11, 1], [12, 0], [13, 1],
	[14, 2], [15, 1], [16, 0], [16.5, 1], [17, 2], [18, 1], [18.5, 0], [19, 1],
	[20, 0], [21, 2], [22, 1], [23, 1],
]

var elapsed := 0.0
var results: Array[int] = []       # -1 à venir, 0 raté, 1 bien, 2 pile
var _music: AudioStreamPlayer
var _flash := [0.0, 0.0, 0.0]
var _labels: Array = []            # [couloir, texte, âge]


func _ready() -> void:
	super()
	setup("La piste de danse", "Touche le couloir quand la lumière arrive sur la ligne blanche !")
	results.resize(CHART.size())
	results.fill(-1)
	_music = AudioStreamPlayer.new()
	_music.stream = Sfx.stream("techno_inside")
	add_child(_music)
	if is_processing():
		_music.play()


func beat_len() -> float:
	return 60.0 / BPM


func note_time(i: int) -> float:
	return (COUNT_IN + float(CHART[i][0])) * beat_len()


func lane_rect(lane: int) -> Rect2:
	var w := 56.0
	var left := size.x / 2.0 - w * LANES / 2.0
	return Rect2(left + lane * w, 44, w - 4, size.y - 52)


func hit_y() -> float:
	return size.y - 30.0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for lane in LANES:
			var r := lane_rect(lane)
			if event.position.x >= r.position.x and event.position.x < r.end.x:
				hit(lane)


## Touche un couloir (at : le moment, par défaut maintenant). Renvoie le résultat, ou -1 si rien à toucher.
func hit(lane: int, at := -1.0) -> int:
	if finished:
		return -1
	var now := elapsed if at < 0.0 else at
	_flash[lane] = 0.15
	var best := -1
	var best_gap := 99.0
	for i in CHART.size():
		if results[i] == -1 and CHART[i][1] == lane:
			var gap := absf(now - note_time(i))
			if gap < best_gap:
				best_gap = gap
				best = i
	if best < 0 or best_gap > good() * 2.0:
		return -1
	results[best] = 2 if best_gap <= PERFECT * Game.tolerance() else (1 if best_gap <= good() else 0)
	_labels.append([lane, ["Raté", "Bien", "Pile !"][results[best]], 0.0])
	_check_end()
	return results[best]


func _process(delta: float) -> void:
	for lane in LANES:
		_flash[lane] = maxf(0.0, _flash[lane] - delta)
	for l in _labels:
		l[2] += delta
	_labels = _labels.filter(func(l: Array) -> bool: return l[2] < 0.5)
	queue_redraw()
	if not finished:
		simulate(delta)


func simulate(delta: float) -> void:
	elapsed += delta
	for i in CHART.size():
		if results[i] == -1 and elapsed > note_time(i) + good() * 2.0:
			results[i] = 0
			_labels.append([CHART[i][1], "Raté", 0.0])
	_check_end()


## Temps de chute d'une note (plus lent quand c'est facile).
func fall() -> float:
	return FALL / Game.pace()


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
	if k >= 0.55:
		return 2
	return 1


func _check_end() -> void:
	if finished or results.has(-1):
		return
	if _music:
		_music.stop()
	Sfx.play("cheer", 0.0, -4.0)
	finish(stars_for(score(), CHART.size() * 2), "Toute la piste danse avec vous ! %d points sur %d." % [score(), CHART.size() * 2])


func _draw_game() -> void:
	var font := get_theme_default_font()
	var beat := elapsed / beat_len()
	var pulse := maxf(0.0, 1.0 - fmod(beat, 1.0) * 3.0)
	# Sol de la piste : dalles lumineuses qui changent au rythme.
	for x in range(0, int(size.x), 24):
		for y in range(40, int(size.y), 24):
			var k := (x / 24 + y / 24 + int(beat)) % 3
			draw_rect(Rect2(x, y, 23, 23), Color(COLORS[k], 0.12 + 0.12 * pulse))
	# Les couloirs, la ligne, les lumières qui tombent.
	for lane in LANES:
		var r := lane_rect(lane)
		draw_rect(r, Color(0, 0, 0, 0.45))
		draw_rect(Rect2(r.position.x, hit_y() - 2, r.size.x, 4), Color(1, 1, 1, 0.5 + 0.5 * _flash[lane] / 0.15))
	for i in CHART.size():
		if results[i] != -1:
			continue
		var until := note_time(i) - elapsed
		if until > fall() or until < -good() * 2.0:
			continue
		var lane: int = CHART[i][1]
		var r := lane_rect(lane)
		var y := hit_y() - (until / fall()) * (hit_y() - r.position.y)
		var c := r.position.x + r.size.x / 2.0
		draw_colored_polygon(PackedVector2Array([Vector2(c - 14, y - 6), Vector2(c + 14, y - 6), Vector2(c, y + 8)]), COLORS[lane])
	for l in _labels:
		var r := lane_rect(l[0])
		draw_string(font, Vector2(r.position.x, hit_y() - 14 - l[2] * 20), l[1], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 9, Color(1, 1, 0.7, 1.0 - l[2] / 0.5))
	# L'héroïne et sa bande, qui sautent sur le temps.
	var crew: Array = [HERO]
	if Game.crew_barbu:
		crew.append(BARBU)
	for id in Plushies.ORDER:
		if Game.crew_plushies.get(id, 0) > 0:
			crew.append(Plushies.texture(id))
	for i in crew.size():
		var side := -1 if i % 2 == 0 else 1
		var x := size.x / 2.0 + side * (110 + (i / 2) * 26)
		var hop := pulse * 4.0 * (1.0 if (int(beat) + i) % 2 == 0 else 0.6)
		var tex: Texture2D = crew[i]
		var rect := Rect2(x - 12, size.y - 52 - hop, 24, 24)
		if tex == BARBU:
			draw_texture_rect_region(tex, rect, Rect2(32 if int(beat) % 2 == 0 else 0, 0, 16, 16))
		else:
			draw_texture_rect(tex, rect, false)
	if elapsed < note_time(0) - fall():
		draw_string(font, Vector2(0, 110), "Prêts ?", HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, Color.WHITE)
	draw_string(font, Vector2(8, size.y - 8), "Points : %d" % score(), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)
