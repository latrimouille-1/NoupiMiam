extends MiniGame
## Mini-jeu « Le vestiaire » : les vampires arrivent ! Faire glisser chaque pièce de la tenue de chasseuse
## au bon endroit sur l'héroïne : lunettes noires, manteau de cuir, bottes, et en dernier le sabre dans le dos
## (pas de sabre tant qu'elle n'est pas changée). Vite !

const HERO := preload("res://assets/sprites/hero.png")
const HUNTER := preload("res://assets/sprites/hero_hunter.png")
const ITEMS := ["lunettes", "manteau", "bottes", "sabre"]
const NAMES := {"lunettes": "Lunettes noires", "manteau": "Manteau de cuir", "sabre": "Sabre", "bottes": "Bottes"}
## Place de chaque pièce sur l'héroïne, en fraction de son image (0 à 1).
const ZONES := {"lunettes": Vector2(0.5, 0.3), "manteau": Vector2(0.5, 0.66), "sabre": Vector2(0.95, 0.12), "bottes": Vector2(0.5, 0.94)}
const ZONE_RADIUS := 14.0

var placed := {}                   # pièce -> true
var errors := 0
var elapsed := 0.0
var dragging := ""
var drag_pos := Vector2.ZERO
var _shake := 0.0
var _note := 0.0                   # « D'abord la tenue ! » affiché encore ce temps-là


func _ready() -> void:
	super()
	setup("Le vestiaire", "Les vampires arrivent ! Fais glisser chaque pièce de ta tenue au bon endroit, le sabre en dernier. Vite !")


func hero_rect() -> Rect2:
	return Rect2(size.x * 0.58 - 56, 50, 112, 112)


func zone_center(item: String) -> Vector2:
	var r := hero_rect()
	return r.position + ZONES[item] * r.size


## Taille des places sur l'héroïne (un peu plus grandes quand c'est facile, sans se chevaucher).
func zone_radius() -> float:
	return ZONE_RADIUS * minf(Game.tolerance(), 1.4)


func tray_rect(i: int) -> Rect2:
	return Rect2(14, 52 + i * 30, 96, 26)


func _gui_input(event: InputEvent) -> void:
	if finished:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			for i in ITEMS.size():
				if not placed.has(ITEMS[i]) and tray_rect(i).has_point(event.position):
					dragging = ITEMS[i]
					drag_pos = event.position
		elif dragging != "":
			drop(dragging, event.position)
			dragging = ""
	elif event is InputEventMouseMotion and dragging != "":
		drag_pos = event.position


## Lunettes, manteau et bottes sont en place : elle est changée, le sabre peut aller dans son dos.
func dressed() -> bool:
	for item in ITEMS:
		if item != "sabre" and not placed.has(item):
			return false
	return true


## Lâche une pièce ici : "placed" (à sa place), "wrong" (sur une autre place : erreur), "off" (à côté),
## ou "early" (le sabre avant d'être changée : il revient, sans erreur).
func drop(item: String, pos: Vector2) -> String:
	if placed.has(item) or finished:
		return "off"
	if item == "sabre" and not dressed():  # le sabre se porte sur la tenue : il revient au vestiaire
		_note = 1.5
		Sfx.play("blip")
		return "early"
	if pos.distance_to(zone_center(item)) <= zone_radius():
		placed[item] = true
		Sfx.play("clink" if item != "sabre" else "slash", 0.1)
		if placed.size() == ITEMS.size():
			_end()
		return "placed"
	for other in ITEMS:
		if other != item and pos.distance_to(zone_center(other)) <= zone_radius():
			errors += 1
			_shake = 0.3
			Sfx.play("oops")
			return "wrong"
	return "off"


func _process(delta: float) -> void:
	_shake = maxf(0.0, _shake - delta)
	_note = maxf(0.0, _note - delta)
	if not finished:
		elapsed += delta
	queue_redraw()


static func stars_for(error_count: int, seconds: float) -> int:
	var k := Game.tolerance()
	if error_count == 0 and seconds <= 12.0 * k:
		return 3
	if error_count <= 2 and seconds <= 22.0 * k:
		return 2
	return 1


func _end() -> void:
	Sfx.play("powerup", 0.0)
	finish(stars_for(errors, elapsed), "Tenue de chasseuse enfilée en %d s ! Les vampires n'ont qu'à bien se tenir." % int(elapsed))


func _draw_game() -> void:
	var font := get_theme_default_font()
	# Le comptoir du vestiaire et ses cintres.
	draw_rect(Rect2(8, 46, 108, 128), Color(0.25, 0.18, 0.14))
	for i in ITEMS.size():
		var r := tray_rect(i)
		var done := placed.has(ITEMS[i])
		draw_rect(r, Color(0.15, 0.12, 0.2) if not done else Color(0.1, 0.1, 0.1, 0.4))
		draw_rect(r, Color(0.8, 0.6, 1.0, 0.3 if done else 0.9), false, 1.0)
		if not done and dragging != ITEMS[i]:
			_draw_item(ITEMS[i], r.position + Vector2(14, 13))
		draw_string(font, r.position + Vector2(28, 17), NAMES[ITEMS[i]], HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1, 1, 1, 0.4 if done else 1.0))
	# L'héroïne en grand : la tenue apparaît quand tout est en place.
	var hr := hero_rect()
	hr.position.x += sin(_shake * 50.0) * 3.0 * (_shake / 0.3)
	draw_texture_rect(HUNTER if placed.size() == ITEMS.size() else HERO, hr, false)
	for item in placed:
		if placed.size() < ITEMS.size():
			_draw_item(item, zone_center(item))
	for item in ITEMS:
		if not placed.has(item) and (item != "sabre" or dressed()):
			draw_arc(zone_center(item), zone_radius(), 0, TAU, 20, Color(1, 1, 1, 0.25 + 0.2 * sin(elapsed * 5.0)), 1.0)
	if dragging != "":
		_draw_item(dragging, drag_pos)
	draw_string(font, Vector2(size.x - 70, 60), "%d s" % int(elapsed), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.4, 0.4) if elapsed > 12.0 else Color.WHITE)
	if _note > 0.0:
		draw_string(font, Vector2(hero_rect().position.x - 40, hero_rect().end.y + 12), "Le sabre en dernier : d'abord la tenue !",
				HORIZONTAL_ALIGNMENT_CENTER, hero_rect().size.x + 80, 9, Color(1.0, 0.85, 0.4))
	if errors > 0:
		draw_string(font, Vector2(size.x - 70, 76), "Erreurs : %d" % errors, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1.0, 0.6, 0.6))


func _draw_item(item: String, c: Vector2) -> void:
	match item:
		"lunettes":
			draw_rect(Rect2(c.x - 10, c.y - 3, 8, 5), Color(0.05, 0.05, 0.08))
			draw_rect(Rect2(c.x + 2, c.y - 3, 8, 5), Color(0.05, 0.05, 0.08))
			draw_line(Vector2(c.x - 2, c.y - 2), Vector2(c.x + 2, c.y - 2), Color(0.3, 0.3, 0.35), 1.0)
		"manteau":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -10), c + Vector2(8, -10), c + Vector2(11, 10), c + Vector2(-11, 10)]), Color(0.12, 0.1, 0.12))
			draw_line(c + Vector2(0, -10), c + Vector2(0, 10), Color(0.3, 0.25, 0.3), 1.0)
		"sabre":
			draw_line(c + Vector2(-10, 10), c + Vector2(8, -8), Color(0.82, 0.84, 0.9), 2.0)
			draw_line(c + Vector2(6, -11), c + Vector2(11, -6), Color(0.6, 0.45, 0.2), 2.0)
			draw_line(c + Vector2(8, -8), c + Vector2(12, -12), Color(0.15, 0.12, 0.14), 3.0)
		"bottes":
			draw_rect(Rect2(c.x - 9, c.y - 8, 6, 12), Color(0.1, 0.1, 0.12))
			draw_rect(Rect2(c.x + 3, c.y - 8, 6, 12), Color(0.1, 0.1, 0.12))
			draw_rect(Rect2(c.x - 9, c.y + 2, 9, 4), Color(0.1, 0.1, 0.12))
			draw_rect(Rect2(c.x + 3, c.y + 2, 9, 4), Color(0.1, 0.1, 0.12))
