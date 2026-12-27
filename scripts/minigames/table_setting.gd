extends MiniGame
## Mini-jeu « Mettre la table » : faire glisser assiettes, fourchettes, couteaux et verres
## depuis le plateau jusqu'aux deux sets de table (un pour le joueur, un pour le chef).
## Règle : assiette au milieu, fourchette à gauche, couteau à droite, verre en haut à droite.
## Un objet posé au mauvais endroit revient sur le plateau (une erreur) ; bien placé, il reste
## où on l'a lâché : plus il est près de sa place exacte, plus il rapporte.

const ITEMS := ["assiette", "fourchette", "couteau", "verre"]
const TEXTURES := {
	"assiette": preload("res://assets/sprites/plate.png"),
	"fourchette": preload("res://assets/sprites/fork.png"),
	"couteau": preload("res://assets/sprites/knife.png"),
	"verre": preload("res://assets/sprites/glass.png"),
}
## Place de chaque objet par rapport au centre du set de table.
const SLOTS := {
	"assiette": Vector2(0, 6),
	"fourchette": Vector2(-31, 6),
	"couteau": Vector2(31, 6),
	"verre": Vector2(34, -24),
}
const RULES := {
	"assiette": "L'assiette va au milieu du set !",
	"fourchette": "La fourchette va à gauche de l'assiette !",
	"couteau": "Le couteau va à droite de l'assiette !",
	"verre": "Le verre va en haut à droite !",
}
const PLACES := 2              ## deux couverts : le joueur et le chef
const ZOOM := 2.0              ## taille des objets (sprites 16x16)
const MAT_SIZE := Vector2(118, 78)
const DRAG_OFFSET := Vector2(0, -18)  ## l'objet tiré est un peu au-dessus du doigt, pour le voir
const MAX_OFFSET := 10.0       ## un objet accepté est ramené à cette distance de sa place au plus
const PERFECT_DISTANCE := 5.0  ## à 5 pixels de sa place ou moins : 2 points
const GOOD_DISTANCE := 11.0    ## à 11 pixels ou moins : 1 point

var placed: Array[Dictionary] = []  # pour chaque set : objet -> position (écran)
var points := 0
var errors := 0
var dragging := ""                  # objet tenu par le doigt
var drag_position := Vector2.ZERO   # où l'objet tenu est dessiné (doigt + décalage)
var _feedback := ""
var _feedback_color := Color.WHITE
var _shake := 0.0                   # le plateau tremble après une erreur


func _ready() -> void:
	super()
	setup("Mettre la table", "Glisse chaque objet sur un set : assiette au milieu, fourchette à gauche, couteau à droite, verre en haut à droite.")
	for i in PLACES:
		placed.append({})


func _process(delta: float) -> void:
	if finished:
		return
	_shake = maxf(0.0, _shake - delta)
	queue_redraw()


## Le dessus de la table.
func table_rect() -> Rect2:
	return Rect2(16, 55, size.x - 32, 92)


func mat_center(place: int) -> Vector2:
	var table := table_rect()
	return Vector2(table.position.x + table.size.x * (0.25 + 0.5 * place), table.get_center().y)


func mat_rect(place: int) -> Rect2:
	return Rect2(mat_center(place) - MAT_SIZE / 2.0, MAT_SIZE)


func slot_position(place: int, item: String) -> Vector2:
	return mat_center(place) + SLOTS[item]


## Case du plateau, en bas de l'écran.
func tray_rect(i: int) -> Rect2:
	var w := 40.0
	var gap := 14.0
	var left := (size.x - ITEMS.size() * w - (ITEMS.size() - 1) * gap) / 2.0
	return Rect2(left + i * (w + gap), size.y - w - 12, w, w)


## Combien il reste de cet objet sur le plateau.
func remaining(item: String) -> int:
	var count := PLACES
	for place in placed:
		if place.has(item):
			count -= 1
	return count - (1 if dragging == item else 0)


func placed_count() -> int:
	var count := 0
	for place in placed:
		count += place.size()
	return count


func _gui_input(event: InputEvent) -> void:
	if finished:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			for i in ITEMS.size():
				if tray_rect(i).grow(4).has_point(event.position) and remaining(ITEMS[i]) > 0:
					dragging = ITEMS[i]
					drag_position = event.position + DRAG_OFFSET
					Sfx.play("pickup")
		elif dragging != "":
			var item := dragging
			dragging = ""
			drop(item, event.position + DRAG_OFFSET)
		accept_event()
	elif event is InputEventMouseMotion and dragging != "":
		drag_position = event.position + DRAG_OFFSET
		accept_event()


static func place_points(distance: float) -> int:
	if distance <= PERFECT_DISTANCE * Game.tolerance():
		return 2
	if distance <= GOOD_DISTANCE * Game.tolerance():
		return 1
	return 0


## Pose un objet à cet endroit. Renvoie "placed", "wrong" (mauvaise place, une erreur),
## "taken" (déjà un objet pareil sur ce set) ou "off" (pas sur un set).
func drop(item: String, point: Vector2) -> String:
	if finished:
		return "off"
	var place := -1
	for i in PLACES:
		if mat_rect(i).grow(6).has_point(point):
			place = i
	if place < 0:
		_say("Pose-le sur un set de table.", Color(1.0, 0.85, 0.4))
		return "off"
	# La place la plus proche du point où on lâche l'objet.
	var nearest := ""
	for other in ITEMS:
		if nearest == "" or point.distance_to(slot_position(place, other)) < point.distance_to(slot_position(place, nearest)):
			nearest = other
	if nearest != item:
		errors += 1
		_shake = 0.3
		Sfx.play("oops")
		_say(RULES[item], Color(1.0, 0.45, 0.4))
		return "wrong"
	if placed[place].has(item):
		_say("Il y a déjà %s ici." % _with_article(item), Color(1.0, 0.85, 0.4))
		return "taken"
	var slot := slot_position(place, item)
	var distance := point.distance_to(slot)
	placed[place][item] = slot + (point - slot).limit_length(MAX_OFFSET)
	var won := place_points(distance)
	points += won
	Sfx.play("clink")
	match won:
		2:
			_say("Pile à sa place !", Color(0.6, 1.0, 0.5))
		1:
			_say("Bien.", Color(1.0, 0.85, 0.4))
		_:
			_say("Un peu de travers…", Color(1.0, 0.45, 0.4))
	if placed_count() >= PLACES * ITEMS.size():
		var result := stars_for(points, errors)
		var messages := ["La table est mise… à peu près !", "Une jolie table !", "Une table digne d'un grand restaurant !"]
		finish(result, messages[result - 1])
	return "placed"


## Étoiles : les points de précision, moins 2 par erreur, sur 16.
static func stars_for(total_points: int, error_count: int) -> int:
	var best := PLACES * ITEMS.size() * 2
	return stars_for_ratio(float(total_points - 2 * error_count) / best)


func _with_article(item: String) -> String:
	return ("une " if item == "assiette" or item == "fourchette" else "un ") + item


func _say(text: String, color: Color) -> void:
	_feedback = text
	_feedback_color = color


func _draw_item(item: String, center: Vector2, alpha := 1.0) -> void:
	var tex: Texture2D = TEXTURES[item]
	var item_size := Vector2(tex.get_size()) * ZOOM
	draw_texture_rect(tex, Rect2(center - item_size / 2.0, item_size), false, Color(1, 1, 1, alpha))


func _draw_game() -> void:
	var font := get_theme_default_font()
	# La table en bois et ses deux sets.
	var table := table_rect()
	draw_rect(table.grow(3), Color(0.13, 0.12, 0.2))
	draw_rect(table, Color(0.85, 0.63, 0.4))
	for i in range(1, 6):
		var x := table.position.x + table.size.x * i / 6.0
		draw_line(Vector2(x, table.position.y), Vector2(x, table.end.y), Color(0.56, 0.34, 0.23), 1.0)
	for place in PLACES:
		var mat := mat_rect(place)
		draw_rect(mat, Color(0.85, 0.3, 0.3))
		draw_rect(mat.grow(-4), Color(0.95, 0.9, 0.82))
		draw_rect(mat, Color(0.6, 0.2, 0.2), false, 1.0)
		draw_string(font, Vector2(mat.position.x, mat.end.y - 5), "Toi" if place == 0 else "Chef",
				HORIZONTAL_ALIGNMENT_CENTER, mat.size.x, 8, Color(0.6, 0.2, 0.2))
		# L'assiette d'abord, pour que le reste soit dessiné par-dessus.
		for item in ITEMS:
			if placed[place].has(item):
				_draw_item(item, placed[place][item])

	# Le plateau avec ce qu'il reste à poser.
	var shake := Vector2(sin(_shake * 60.0) * 3.0 * _shake / 0.3, 0)
	for i in ITEMS.size():
		var item: String = ITEMS[i]
		var cell := tray_rect(i)
		cell.position += shake
		var left := remaining(item)
		draw_rect(cell, Color(0.2, 0.2, 0.25))
		draw_rect(cell, Color(0.8, 0.8, 0.85) if left > 0 else Color(0.4, 0.4, 0.45), false, 1.0)
		if left > 0:
			_draw_item(item, cell.get_center())
		draw_string(font, cell.end + Vector2(-12, -3), "%d" % left, HORIZONTAL_ALIGNMENT_LEFT, -1, 9,
				Color.WHITE if left > 0 else Color(0.5, 0.5, 0.55))

	if dragging != "":
		_draw_item(dragging, drag_position, 0.85)
	if _feedback != "":
		draw_string(font, Vector2(0, table.end.y + 12), _feedback, HORIZONTAL_ALIGNMENT_CENTER, size.x, 10, _feedback_color)
