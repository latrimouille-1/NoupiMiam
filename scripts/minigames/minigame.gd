class_name MiniGame
extends Control
## Base des mini-jeux : fond, titre, consigne, boutons, et écran de résultat avec 1 à 3 étoiles.
## Un mini-jeu dessine son contenu dans _draw_game() et appelle finish(étoiles, message).
## Le signal « done » part quand le joueur appuie sur « Continuer ». On ne peut pas perdre :
## au pire, on gagne une étoile.

signal done(stars: int)

const STAR_FULL := preload("res://assets/sprites/star_full.png")
const STAR_EMPTY := preload("res://assets/sprites/star_empty.png")
const BACKGROUND := Color(0.08, 0.07, 0.12, 0.94)

var stars := 0
var finished := false

var _title: Label
var _hint: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	add_to_group("touch_ui")  # le joueur ne doit pas marcher quand on touche le mini-jeu
	_title = _label("", 14, Vector2(0, 4))
	_hint = _label("", 10, Vector2(0, 22))
	resized.connect(queue_redraw)


## Titre et consigne affichés en haut.
func setup(title: String, hint: String) -> void:
	_title.text = title
	_hint.text = hint


func _label(text: String, size: int, pos: Vector2) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 3)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	label.offset_left = 8
	label.offset_right = -8
	label.offset_top = pos.y
	label.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(label)
	return label


## Gros bouton ancré en bas de l'écran. side : -1 à gauche, 0 au centre, 1 à droite.
func add_button(text: String, side: int, on_pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = FOCUS_NONE
	button.add_theme_font_size_override("font_size", 11)
	button.custom_minimum_size = Vector2(84, 28)
	var anchor := 0.5 + 0.5 * side
	button.anchor_left = anchor
	button.anchor_right = anchor
	button.anchor_top = 1.0
	button.anchor_bottom = 1.0
	button.offset_top = -36
	button.offset_bottom = -8
	match side:
		-1:
			button.offset_left = 8
			button.offset_right = 92
		0:
			button.offset_left = -42
			button.offset_right = 42
		1:
			button.offset_left = -92
			button.offset_right = -8
	button.pressed.connect(on_pressed)
	add_child(button)
	return button


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND)
	_draw_game()


## À redéfinir : dessin du mini-jeu.
func _draw_game() -> void:
	pass


## Fin du mini-jeu : affiche le résultat ; « Continuer » envoie le signal done.
## show_stars : false pour un mini-jeu sans note (la pince à peluches).
func finish(result_stars: int, message: String, show_stars := true) -> void:
	if finished:
		return
	finished = true
	stars = clampi(result_stars, 1, 3)
	for child in get_children():
		if child is Button:
			child.disabled = true
	Sfx.play("step_done" if stars < 3 else "finish", 0.0)

	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.13, 0.12, 0.2, 0.97)
	style.set_border_width_all(1)
	style.border_color = Color.WHITE
	style.set_corner_radius_all(3)
	style.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_and_offsets_preset(PRESET_CENTER)
	panel.grow_horizontal = GROW_DIRECTION_BOTH
	panel.grow_vertical = GROW_DIRECTION_BOTH
	add_child(panel)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)

	var text := Label.new()
	text.text = message
	text.add_theme_font_size_override("font_size", 11)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.custom_minimum_size = Vector2(200, 0)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(text)
	if show_stars:
		box.add_child(star_row(stars, 3))

	var next := Button.new()
	next.text = "Continuer"
	next.focus_mode = FOCUS_NONE
	next.add_theme_font_size_override("font_size", 11)
	next.custom_minimum_size = Vector2(96, 26)
	next.size_flags_horizontal = SIZE_SHRINK_CENTER
	next.pressed.connect(func() -> void: done.emit(stars))
	box.add_child(next)


## Étoiles selon la part des points obtenus : 85 % et plus → 3, 55 % et plus → 2, sinon 1.
static func stars_for_ratio(ratio: float) -> int:
	if ratio >= 0.85:
		return 3
	if ratio >= 0.55:
		return 2
	return 1


## Rangée d'étoiles (pleines puis vides), réutilisée par l'écran de fin.
static func star_row(count: int, total: int, scale := 2) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 2)
	for i in total:
		var star := TextureRect.new()
		star.texture = STAR_FULL if i < count else STAR_EMPTY
		star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		star.custom_minimum_size = Vector2(9, 9) * scale
		row.add_child(star)
	return row
