extends MiniGame
## Mini-jeu « Badigeonner le cochon » : passer le doigt sur le cochon pour le couvrir
## de marinade avant la fin du temps. Le cochon est découpé en cases (un pixel du sprite
## chacune) ; on compte celles qui sont couvertes.

const PIG := preload("res://assets/sprites/pig_spit.png")
const ZOOM := 6.0            ## taille d'un pixel du cochon à l'écran
const BRUSH_RADIUS := 2.2    ## rayon du pinceau, en pixels du cochon
const DURATION := 12.0       ## secondes
const GLAZE := Color(0.62, 0.33, 0.12, 0.7)

var cells := {}                   # pixels du cochon à couvrir : Vector2i -> true
var painted := {}                 # Vector2i -> true
var time_left := DURATION * Game.tolerance()
var _brush = null                 # dernière position du pinceau (Vector2) ou null
var _sound_time := 0.0


func _ready() -> void:
	super()
	setup("Badigeonner le cochon", "Passe le doigt sur tout le cochon pour l'enduire de marinade !")
	var image := PIG.get_image()
	if image.is_compressed():
		image.decompress()
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a > 0.5:
				cells[Vector2i(x, y)] = true


## Coin haut-gauche du cochon à l'écran.
func pig_origin() -> Vector2:
	return (size - Vector2(PIG.get_size()) * ZOOM) / 2.0 + Vector2(0, -4)


func coverage() -> float:
	return float(painted.size()) / maxf(1.0, cells.size())


static func stars_for(cover: float) -> int:
	if cover >= 0.95:
		return 3
	if cover >= 0.75:
		return 2
	return 1


func _process(delta: float) -> void:
	if finished:
		return
	time_left -= delta
	_sound_time -= delta
	if coverage() >= 0.98 or time_left <= 0.0:
		_end()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			paint_at(event.position)
		else:
			_brush = null
		accept_event()
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		# On peint tout le trait, pas seulement le point d'arrivée (le doigt va vite).
		var from: Vector2 = _brush if _brush != null else event.position
		var steps := maxi(1, int(from.distance_to(event.position) / (ZOOM * 0.8)))
		for i in range(1, steps + 1):
			paint_at(from.lerp(event.position, float(i) / steps))
		accept_event()


## Peint autour d'une position à l'écran. Renvoie le nombre de cases nouvellement couvertes.
func paint_at(screen_pos: Vector2) -> int:
	if finished:
		return 0
	_brush = screen_pos
	var center := (screen_pos - pig_origin()) / ZOOM
	var added := 0
	var r := ceili(BRUSH_RADIUS)
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var cell := Vector2i(floori(center.x) + dx, floori(center.y) + dy)
			if (Vector2(cell) + Vector2(0.5, 0.5)).distance_to(center) <= BRUSH_RADIUS:
				if cells.has(cell) and not painted.has(cell):
					painted[cell] = true
					added += 1
	if added > 0 and _sound_time <= 0.0:
		Sfx.play("brush")
		_sound_time = 0.12
	return added


func _end() -> void:
	var cover := coverage()
	var result := stars_for(cover)
	var messages := ["Il manque de la marinade par endroits…", "Bien badigeonné !", "Enduit de partout, parfait !"]
	finish(result, "%s\nCochon couvert à %d %%." % [messages[result - 1], roundi(cover * 100.0)])


func _draw_game() -> void:
	var origin := pig_origin()
	var pig_size := Vector2(PIG.get_size()) * ZOOM
	draw_texture_rect(PIG, Rect2(origin, pig_size), false)
	for cell in painted:
		draw_rect(Rect2(origin + Vector2(cell) * ZOOM, Vector2(ZOOM, ZOOM)), GLAZE)
	if _brush != null and not finished:
		draw_arc(_brush, BRUSH_RADIUS * ZOOM, 0, TAU, 20, Color(1, 1, 1, 0.6), 1.0)

	# Temps restant et pourcentage couvert.
	var font := get_theme_default_font()
	var bar := Rect2(size.x / 2.0 - 80, size.y - 58, 160, 6)
	draw_rect(bar, Color(0.2, 0.2, 0.25))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(time_left / (DURATION * Game.tolerance()), 0, 1), bar.size.y)),
			Color(0.87, 0.44, 0.15))
	draw_rect(bar, Color.WHITE, false, 1.0)
	draw_string(font, Vector2(0, size.y - 64), "Couvert : %d %%" % roundi(coverage() * 100.0),
			HORIZONTAL_ALIGNMENT_CENTER, size.x, 11)
