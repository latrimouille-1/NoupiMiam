class_name StageTransition
extends CanvasLayer
## Passage d'un niveau au suivant : la nuit tombe, un train de nuit traverse l'écran avec l'héroïne et sa bande
## aux fenêtres, sous la silhouette de la ville d'arrivée. Un message, puis la scène suivante.
## Toucher l'écran passe l'animation.

signal finished

const HERO := preload("res://assets/sprites/hero.png")
const BARBU := preload("res://assets/sprites/barbu.png")
const Plushies := preload("res://scripts/plushies.gd")
const FONT := preload("res://assets/fonts/DejaVuSansMono-BoldOblique.ttf")
const DURATION := 5.0
const TRAIN_LENGTH := 4             ## wagons

var title := "Méchoui terminé !"
var subtitle := ""
var destination := "Direction Berlin…"
var next_scene := ""                ## scène chargée à la fin (vide : on émet juste « finished »)
var elapsed := 0.0
var _canvas: Control
var _done := false
var _riders: Array = []             # [texture, image (hframes), échelle]


func _ready() -> void:
	layer = 50
	_canvas = Control.new()
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.draw.connect(_draw_scene)
	_canvas.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and elapsed > 0.6:
			_finish())
	add_child(_canvas)
	_riders.append([HERO, 1, 1.0])
	if Game.barbu or Game.crew_barbu:
		_riders.append([BARBU, 4, 1.0])
	var crew: Dictionary = Game.crew_plushies if not Game.crew_plushies.is_empty() else Game.plushies
	for id in Plushies.ORDER:
		if crew.get(id, 0) > 0:
			_riders.append([Plushies.texture(id), 1, 0.75])
	Sfx.play("powerup", 0.0)


func _process(delta: float) -> void:
	elapsed += delta
	_canvas.queue_redraw()
	if elapsed >= DURATION:
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()
	if next_scene != "":
		get_tree().change_scene_to_file(next_scene)
	queue_free()  # le train est posé à la racine : il ne part pas tout seul avec l'ancienne scène


func _draw_scene() -> void:
	var size := _canvas.size
	var fade := clampf(elapsed / 0.6, 0.0, 1.0)
	# Le ciel de nuit, puis les étoiles.
	_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(0.07, 0.05, 0.16, fade))
	if fade < 1.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 30:
		var p := Vector2(rng.randf() * size.x, rng.randf() * size.y * 0.55)
		var twinkle := 0.5 + 0.5 * sin(elapsed * 3.0 + i)
		_canvas.draw_rect(Rect2(p, Vector2(1, 1)), Color(1, 1, 1, 0.4 + 0.5 * twinkle))
	# La ville au loin : immeubles et la tour de télévision.
	var ground := size.y * 0.72
	rng.seed = 3
	var x := 0.0
	while x < size.x:
		var w := rng.randf_range(16, 34)
		var h := rng.randf_range(18, 46)
		_canvas.draw_rect(Rect2(x, ground - h, w - 2, h), Color(0.14, 0.12, 0.26))
		for wy in range(int(ground - h) + 4, int(ground) - 4, 7):
			for wx in range(int(x) + 3, int(x + w) - 4, 6):
				if rng.randf() < 0.35:
					_canvas.draw_rect(Rect2(wx, wy, 2, 3), Color(1.0, 0.85, 0.45, 0.8))
		x += w
	var tower := Vector2(size.x * 0.72, ground)
	_canvas.draw_rect(Rect2(tower.x - 2, ground - 92, 4, 92), Color(0.2, 0.18, 0.34))
	_canvas.draw_circle(Vector2(tower.x, ground - 74), 7.0, Color(0.24, 0.22, 0.4))
	_canvas.draw_line(Vector2(tower.x, ground - 92), Vector2(tower.x, ground - 106), Color(0.3, 0.28, 0.45), 1.0)
	if fmod(elapsed, 1.0) < 0.5:
		_canvas.draw_circle(Vector2(tower.x, ground - 106), 1.5, Color(1.0, 0.2, 0.2))
	# Les rails.
	var rail := ground + 22
	_canvas.draw_rect(Rect2(0, ground, size.x, size.y - ground), Color(0.1, 0.09, 0.14))
	_canvas.draw_line(Vector2(0, rail + 1), Vector2(size.x, rail + 1), Color(0.45, 0.45, 0.5), 1.0)
	for tx in range(0, int(size.x), 8):
		_canvas.draw_rect(Rect2(tx, rail + 2, 4, 2), Color(0.3, 0.22, 0.16))
	# Le train : il entre par la gauche, ralentit au milieu, repart à droite.
	var k := clampf((elapsed - 0.6) / (DURATION - 1.0), 0.0, 1.0)
	var glide := k - sin(k * TAU) / TAU * 0.85
	var car_w := 78.0
	var train_w := car_w * TRAIN_LENGTH
	var head_x := lerpf(-40.0, size.x + train_w, glide)
	var bump := sin(elapsed * 14.0) * 0.5
	var rider := 0
	for c in TRAIN_LENGTH:
		var car := Rect2(head_x - (c + 1) * car_w, rail - 30 + bump, car_w - 4, 28)
		_canvas.draw_rect(car, Color(0.92, 0.92, 0.95))
		_canvas.draw_rect(Rect2(car.position.x, car.end.y - 7, car.size.x, 3), Color(0.85, 0.15, 0.25))
		for wnd in 3:
			var w := Rect2(car.position.x + 6 + wnd * 24, car.position.y + 5, 18, 12)
			_canvas.draw_rect(w, Color(1.0, 0.86, 0.5))
			if c > 0 and wnd == 1 and rider < _riders.size():  # un passager par wagon, à la fenêtre du milieu
				var r: Array = _riders[rider]
				var tex: Texture2D = r[0]
				var frame_w: float = tex.get_width() / float(r[1])
				var scale: float = r[2]
				var dest := Rect2(w.position + Vector2(1, 12 - 14 * scale), Vector2(16, 16) * scale)
				_canvas.draw_texture_rect_region(tex, dest, Rect2(0, 0, frame_w, tex.get_height()))
				rider += 1
		for wheel in [car.position.x + 12, car.end.x - 12]:
			_canvas.draw_circle(Vector2(wheel, car.end.y + 1), 3.0, Color(0.2, 0.2, 0.24))
	# La locomotive (nez arrondi) devant.
	var nose := Rect2(head_x - 4, rail - 30 + bump, 26, 28)
	_canvas.draw_rect(Rect2(nose.position, Vector2(14, 28)), Color(0.92, 0.92, 0.95))
	_canvas.draw_circle(nose.position + Vector2(14, 14), 14.0, Color(0.92, 0.92, 0.95))
	_canvas.draw_rect(Rect2(nose.position.x + 4, nose.position.y + 5, 16, 9), Color(0.25, 0.3, 0.4))
	_canvas.draw_rect(Rect2(nose.position.x, nose.end.y - 7, 26, 3), Color(0.85, 0.15, 0.25))
	# Les textes.
	var appear := clampf((elapsed - 0.7) / 0.4, 0.0, 1.0)
	_canvas.draw_string(FONT, Vector2(0, 34), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, Color(1.0, 0.45, 0.75, appear))
	if subtitle != "":
		_canvas.draw_string(FONT, Vector2(0, 52), subtitle, HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, Color(1.0, 0.85, 0.4, appear))
	var go := clampf((elapsed - 1.8) / 0.4, 0.0, 1.0)
	_canvas.draw_string(FONT, Vector2(0, 74), destination, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, Color(0.6, 0.85, 1.0, go))
	if elapsed > 1.5:
		_canvas.draw_string(FONT, Vector2(0, size.y - 6), "(touche l'écran pour passer)", HORIZONTAL_ALIGNMENT_CENTER, size.x, 8, Color(1, 1, 1, 0.45))
