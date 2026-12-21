extends Node2D
## Berlin la nuit : le sol (béton, trottoirs, rues), les immeubles et le club, dessinés en code.
## Le niveau (berlin.gd) reprend les mêmes rectangles pour poser les murs.

const TILE := 16
const WORLD_TILES := Vector2i(48, 30)
const GROUND := preload("res://assets/sprites/berlin_ground.png")  # béton, asphalte, trottoir
const FONT := preload("res://assets/fonts/DejaVuSansMono-Bold.ttf")

const ROADS := [Rect2i(0, 8, 48, 4), Rect2i(20, 0, 4, 30)]
const SIDEWALKS := [Rect2i(0, 6, 48, 2), Rect2i(0, 12, 48, 2), Rect2i(18, 0, 2, 30), Rect2i(24, 0, 2, 30)]
## Immeubles : le toit en haut, la façade (« facade » tuiles) en bas, côté rue.
const BUILDINGS := [
	{"id": "platte", "rect": Rect2i(0, 0, 14, 6), "facade": 3, "wall": Color(0.62, 0.6, 0.56), "roof": Color(0.36, 0.36, 0.38)},
	{"id": "spaeti", "rect": Rect2i(14, 0, 4, 6), "facade": 3, "wall": Color(0.55, 0.42, 0.36), "roof": Color(0.32, 0.3, 0.3)},
	{"id": "altbau", "rect": Rect2i(26, 0, 10, 6), "facade": 3, "wall": Color(0.82, 0.72, 0.56), "roof": Color(0.5, 0.28, 0.22)},
	{"id": "platte2", "rect": Rect2i(36, 0, 12, 6), "facade": 3, "wall": Color(0.56, 0.62, 0.6), "roof": Color(0.34, 0.36, 0.36)},
	{"id": "club", "rect": Rect2i(29, 15, 16, 9), "facade": 4, "wall": Color(0.46, 0.46, 0.47), "roof": Color(0.3, 0.3, 0.31)},
]
const CLUB_DOOR := Rect2(Vector2(584, 360), Vector2(18, 24))   ## porte en acier du club (en pixels)
const GRAFFITI_WALL := Rect2i(10, 21, 7, 1)                    ## mur tagué sur la place (sa base)
const UBAHN := Rect2i(5, 16, 4, 2)                             ## escalier du métro

var _windows: Array = []  # [Rect2, allumée ?]


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1989
	for b in BUILDINGS:
		var r := _px(b["rect"])
		var facade_top: float = r.end.y - b["facade"] * TILE
		if b["id"] == "club":
			continue  # pas de fenêtres au club : un bunker
		var step: int = 12 if b["id"] != "altbau" else 16
		var x: float = r.position.x + 5
		while x + 6 <= r.end.x - 4:
			var y: float = facade_top + 5
			while y + 7 <= r.end.y - 9:
				if not (b["id"] == "spaeti"):
					_windows.append([Rect2(x, y, 6, 8 if b["id"] == "altbau" else 6), rng.randf() < 0.35])
				y += 13
			x += step


static func _px(r: Rect2i) -> Rect2:
	return Rect2(r.position * TILE, r.size * TILE)


static func world_size() -> Vector2:
	return Vector2(WORLD_TILES * TILE)


## Fenêtres allumées (dessinées sans l'ombre de la nuit, par la couche des néons).
func lit_windows() -> Array:
	return _windows.filter(func(w: Array) -> bool: return w[1]).map(func(w: Array) -> Rect2: return w[0])


func _draw() -> void:
	# Sol : béton partout, puis trottoirs et rues.
	for y in WORLD_TILES.y:
		for x in WORLD_TILES.x:
			draw_texture_rect_region(GROUND, Rect2(x * TILE, y * TILE, TILE, TILE), Rect2(0, 0, TILE, TILE))
	for r in SIDEWALKS:
		_fill_tiles(r, 2)
	for r in ROADS:
		_fill_tiles(r, 1)
	_draw_markings()
	for b in BUILDINGS:
		_draw_building(b)
	_draw_ubahn()
	# Clôture de chantier tout en bas.
	var bottom := (WORLD_TILES.y - 1) * TILE
	for x in range(0, WORLD_TILES.x * TILE, 8):
		draw_line(Vector2(x, bottom + 2), Vector2(x, bottom + 14), Color(0.5, 0.52, 0.56), 1.0)
	draw_line(Vector2(0, bottom + 3), Vector2(WORLD_TILES.x * TILE, bottom + 3), Color(0.6, 0.62, 0.66), 1.0)
	draw_line(Vector2(0, bottom + 9), Vector2(WORLD_TILES.x * TILE, bottom + 9), Color(0.6, 0.62, 0.66), 1.0)


func _fill_tiles(r: Rect2i, kind: int) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			draw_texture_rect_region(GROUND, Rect2(x * TILE, y * TILE, TILE, TILE), Rect2(kind * TILE, 0, TILE, TILE))


## Lignes blanches, passages piétons et bordures de trottoir.
func _draw_markings() -> void:
	var white := Color(0.85, 0.85, 0.8)
	var cross := _px(Rect2i(20, 8, 4, 4))
	# Ligne au milieu de la rue horizontale, puis de la rue verticale (pas dans le carrefour).
	for x in range(0, WORLD_TILES.x * TILE, 24):
		if x + 12 < cross.position.x - 34 or x > cross.end.x + 34:
			draw_rect(Rect2(x, 159, 12, 2), white)
	for y in range(0, WORLD_TILES.y * TILE, 24):
		if y + 12 < cross.position.y - 34 or y > cross.end.y + 34:
			draw_rect(Rect2(351, y, 2, 12), white)
	# Passages piétons (zébras) autour du carrefour.
	for k in 8:
		draw_rect(Rect2(cross.position.x - 30, 130 + k * 8, 26, 4), white)
		draw_rect(Rect2(cross.end.x + 4, 130 + k * 8, 26, 4), white)
		draw_rect(Rect2(322 + k * 8, cross.position.y - 30, 4, 26), white)
		draw_rect(Rect2(322 + k * 8, cross.end.y + 4, 4, 26), white)
	# Bordures : un trait sombre entre trottoir et chaussée.
	var curb := Color(0.3, 0.3, 0.34)
	draw_line(Vector2(0, 128), Vector2(cross.position.x, 128), curb)
	draw_line(Vector2(cross.end.x, 128), Vector2(WORLD_TILES.x * TILE, 128), curb)
	draw_line(Vector2(0, 192), Vector2(cross.position.x, 192), curb)
	draw_line(Vector2(cross.end.x, 192), Vector2(WORLD_TILES.x * TILE, 192), curb)
	draw_line(Vector2(320, 0), Vector2(320, 128), curb)
	draw_line(Vector2(320, 192), Vector2(320, WORLD_TILES.y * TILE), curb)
	draw_line(Vector2(384, 0), Vector2(384, 128), curb)
	draw_line(Vector2(384, 192), Vector2(384, WORLD_TILES.y * TILE), curb)


func _draw_building(b: Dictionary) -> void:
	var r := _px(b["rect"])
	var facade_top: float = r.end.y - b["facade"] * TILE
	var wall: Color = b["wall"]
	draw_rect(Rect2(r.position, Vector2(r.size.x, facade_top - r.position.y)), b["roof"])
	# Toit : bordure claire, quelques bouches d'aération.
	draw_rect(Rect2(r.position.x, facade_top - 3, r.size.x, 3), Color(b["roof"]).lightened(0.25))
	for k in int(r.size.x / 48):
		draw_rect(Rect2(r.position.x + 12 + k * 48, r.position.y + 8, 10, 7), Color(b["roof"]).darkened(0.3))
	draw_rect(Rect2(r.position.x, facade_top, r.size.x, r.end.y - facade_top), wall)
	# Plaques de béton (Plattenbau) ou bandeaux (Altbau).
	if String(b["id"]).begins_with("platte") or b["id"] == "club":
		for x in range(int(r.position.x), int(r.end.x), 24):
			draw_line(Vector2(x, facade_top), Vector2(x, r.end.y), wall.darkened(0.12))
		for y in range(int(facade_top), int(r.end.y), 12):
			draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), wall.darkened(0.12))
	elif b["id"] == "altbau":
		draw_rect(Rect2(r.position.x, facade_top + 2, r.size.x, 2), wall.lightened(0.2))
		draw_rect(Rect2(r.position.x, r.end.y - 10, r.size.x, 10), wall.darkened(0.2))
	draw_rect(Rect2(r.position.x, r.end.y - 2, r.size.x, 2), wall.darkened(0.35))
	for w in _windows:
		var rect: Rect2 = w[0]
		if r.encloses(rect):
			draw_rect(rect, Color(0.12, 0.13, 0.2))
			draw_rect(rect, wall.darkened(0.4), false, 1.0)
	match b["id"]:
		"spaeti":  # le Späti : vitrine, auvent rayé, caisses de boissons devant
			draw_rect(Rect2(r.position.x + 6, r.end.y - 26, r.size.x - 12, 16), Color(0.95, 0.85, 0.5))
			for k in 7:
				draw_rect(Rect2(r.position.x + 2 + k * 9, facade_top + 2, 5, 8), Color(0.2, 0.55, 0.35) if k % 2 == 0 else Color(0.92, 0.92, 0.88))
			draw_rect(Rect2(r.position.x + 4, r.end.y - 8, 12, 8), Color(0.75, 0.2, 0.15))
			draw_rect(Rect2(r.position.x + 18, r.end.y - 8, 12, 8), Color(0.2, 0.3, 0.7))
		"altbau":  # porte cochère
			draw_rect(Rect2(r.get_center().x - 8, r.end.y - 20, 16, 20), Color(0.3, 0.18, 0.12))
			draw_arc(Vector2(r.get_center().x, r.end.y - 20), 8, PI, TAU, 10, Color(0.3, 0.18, 0.12), 3.0)
		"platte", "platte2":  # entrée d'immeuble
			draw_rect(Rect2(r.get_center().x - 7, r.end.y - 16, 14, 16), Color(0.25, 0.27, 0.3))
			draw_rect(Rect2(r.get_center().x - 7, r.end.y - 16, 14, 16), Color(0.5, 0.55, 0.6), false, 1.0)
		"club":
			_draw_club(r, facade_top)


## Le club : un bunker de béton, sans enseigne, une porte en acier ; les basses font trembler les murs.
func _draw_club(r: Rect2, facade_top: float) -> void:
	# Grand toit plat avec cheminées d'usine.
	for k in 3:
		var c := Vector2(r.position.x + 40 + k * 70, r.position.y + 30)
		draw_circle(c, 9.0, Color(0.38, 0.36, 0.36))
		draw_circle(c, 6.0, Color(0.14, 0.12, 0.14))
	# Bandes de béton brut, traces de coulures sous le toit.
	for x in range(int(r.position.x) + 6, int(r.end.x), 17):
		draw_line(Vector2(x, facade_top + 1), Vector2(x, facade_top + 8 + (x % 5) * 3), Color(0.36, 0.36, 0.38), 1.0)
	# Porte en acier et petite lampe au-dessus.
	draw_rect(CLUB_DOOR, Color(0.2, 0.21, 0.23))
	draw_rect(CLUB_DOOR, Color(0.55, 0.56, 0.6), false, 1.0)
	draw_line(CLUB_DOOR.position + Vector2(CLUB_DOOR.size.x / 2, 0), CLUB_DOOR.position + Vector2(CLUB_DOOR.size.x / 2, CLUB_DOOR.size.y), Color(0.12, 0.12, 0.14))
	draw_string(FONT, Vector2(r.position.x + 12, r.end.y - 16), "BUNKER", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.32, 0.32, 0.34))


## Entrée du métro : un escalier qui descend, une rambarde, et le panneau bleu « U ».
func _draw_ubahn() -> void:
	var r := _px(UBAHN)
	draw_rect(r, Color(0.22, 0.22, 0.26))
	for k in 5:
		draw_rect(Rect2(r.position.x + 4, r.position.y + 3 + k * 5, r.size.x - 8, 3), Color(0.4, 0.4, 0.44).darkened(k * 0.12))
	draw_rect(r, Color(0.66, 0.68, 0.72), false, 2.0)


## Le mur tagué (dessiné par le niveau, comme un objet : on peut passer derrière).
## n : le nœud qui dessine, placé au milieu de la base du mur.
static func draw_graffiti_wall(n: Node2D) -> void:
	var w := GRAFFITI_WALL.size.x * TILE
	var wall := Rect2(-w / 2.0, -36, w, 36)
	n.draw_rect(Rect2(wall.position.x, wall.position.y - 4, wall.size.x, 4), Color(0.6, 0.6, 0.62))
	n.draw_rect(wall, Color(0.5, 0.5, 0.52))
	# Tags : des lettres rondes et des traits de couleur.
	var colors := [Color(0.95, 0.3, 0.6), Color(0.3, 0.85, 0.95), Color(1.0, 0.85, 0.2), Color(0.5, 0.95, 0.4)]
	n.draw_string(FONT, wall.position + Vector2(6, 18), "TECHNO", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, colors[0])
	n.draw_string(FONT, wall.position + Vector2(56, 14), "4/4", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, colors[1])
	n.draw_string(FONT, wall.position + Vector2(82, 22), "NOUPI", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, colors[2])
	for k in 5:
		n.draw_line(wall.position + Vector2(4 + k * 22, 26), wall.position + Vector2(16 + k * 22, 32 - k), colors[k % 4], 2.0)
