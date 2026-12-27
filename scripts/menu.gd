extends Control
## Menu d'accueil : le titre et les niveaux disponibles. On touche une carte pour jouer.

const FONT := preload("res://assets/fonts/DejaVuSansMono-BoldOblique.ttf")
const HERO := preload("res://assets/sprites/hero.png")
const Recipe := preload("res://scripts/recipe.gd")
## Les niveaux : id, titre, sous-titre, vignette, scène.
const STAGES := [
	{"id": "meadow", "title": "1. Le Méchoui", "place": "Le pré", "thumb": "res://assets/sprites/thumb_meadow.png",
		"scene": "res://scenes/main.tscn"},
	{"id": "berlin", "title": "2. Nuit techno", "place": "Berlin", "thumb": "res://assets/sprites/thumb_berlin.png",
		"scene": "res://scenes/berlin.tscn"},
]
const CARD_SIZE := Vector2(150, 118)

var cards: Array[Button] = []
var difficulty_buttons := {}       ## niveau de difficulté -> son bouton
var reset_button: Button
var confirm_panel: PanelContainer   ## « Tout effacer ? » (caché tant qu'on n'a pas touché le bouton)
var _time := 0.0
var _stars: Array[Vector2] = []


func _ready() -> void:
	Game.current_stage = ""
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in 40:
		_stars.append(Vector2(rng.randf(), rng.randf() * 0.6))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	row.set_anchors_and_offsets_preset(PRESET_CENTER)
	row.grow_horizontal = GROW_DIRECTION_BOTH
	row.grow_vertical = GROW_DIRECTION_BOTH
	row.position.y += 6
	add_child(row)
	for stage in STAGES:
		var card := _card(stage)
		row.add_child(card)
		cards.append(card)
	_difficulty_row()
	_reset_controls()
	var version := Label.new()
	version.text = "v%s" % ProjectSettings.get_setting("application/config/version", "?")
	version.add_theme_font_size_override("font_size", 8)
	version.anchor_left = 1.0
	version.anchor_right = 1.0
	version.anchor_top = 1.0
	version.anchor_bottom = 1.0
	version.offset_left = -40.0
	version.offset_right = -4.0
	version.offset_top = -12.0
	version.offset_bottom = -1.0
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(version)


## « Effacer la partie », en haut à gauche, avec une confirmation : on ne l'efface pas par erreur.
func _reset_controls() -> void:
	reset_button = Button.new()
	reset_button.text = "Effacer la partie"
	reset_button.focus_mode = FOCUS_NONE
	reset_button.add_to_group("touch_ui")
	reset_button.add_theme_font_size_override("font_size", 9)
	reset_button.anchor_left = 1.0
	reset_button.anchor_right = 1.0
	reset_button.offset_left = -92.0  # en haut à droite, loin du titre
	reset_button.offset_right = -6.0
	reset_button.offset_top = 6.0
	reset_button.offset_bottom = 24.0
	reset_button.pressed.connect(func() -> void: confirm_panel.show())
	add_child(reset_button)
	confirm_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.08, 0.16, 0.97)
	style.set_border_width_all(2)
	style.border_color = Color(1.0, 0.4, 0.45)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)
	confirm_panel.add_theme_stylebox_override("panel", style)
	confirm_panel.set_anchors_and_offsets_preset(PRESET_CENTER)
	confirm_panel.grow_horizontal = GROW_DIRECTION_BOTH
	confirm_panel.grow_vertical = GROW_DIRECTION_BOTH
	confirm_panel.add_to_group("touch_ui")
	confirm_panel.hide()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	confirm_panel.add_child(box)
	box.add_child(_text("Tout effacer ?", 13, Color(1.0, 0.6, 0.6)))
	var info := _text("Le Méchoui et Berlin recommencent à zéro,\npeluches et Barbu compris.\nLa difficulté et le son sont gardés.", 9, Color(0.9, 0.9, 0.95))
	box.add_child(info)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	for spec in [["Effacer", reset_everything], ["Annuler", func() -> void: confirm_panel.hide()]]:
		var button := Button.new()
		button.text = spec[0]
		button.focus_mode = FOCUS_NONE
		button.add_theme_font_size_override("font_size", 11)
		button.custom_minimum_size = Vector2(70, 22)
		button.pressed.connect(spec[1])
		row.add_child(button)
	add_child(confirm_panel)


## Efface tout et recharge le menu (les cartes affichent « nouvelle partie »).
func reset_everything() -> void:
	Game.reset_all()
	Sfx.play("oops", 0.0)
	get_tree().reload_current_scene()


## La difficulté : une rangée de boutons sous les cartes ; celui du niveau choisi est allumé.
func _difficulty_row() -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	row.anchor_left = 0.0
	row.anchor_right = 1.0
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.offset_left = 0.0
	row.offset_right = -40.0  # la version, en bas à droite
	row.offset_top = -26.0
	row.offset_bottom = -6.0
	add_child(row)
	var label := _text("Difficulté :", 9, Color(0.85, 0.85, 0.95))
	row.add_child(label)
	for level in Game.DIFFICULTIES:
		var button := Button.new()
		button.text = Game.DIFFICULTY_NAMES[level]
		button.focus_mode = FOCUS_NONE
		button.add_to_group("touch_ui")
		button.add_theme_font_size_override("font_size", 9)
		button.custom_minimum_size = Vector2(52, 18)
		button.pressed.connect(func() -> void:
			Game.set_difficulty(level)
			Sfx.play("clink", 0.0)
			_refresh_difficulty())
		row.add_child(button)
		difficulty_buttons[level] = button
	_refresh_difficulty()


func _refresh_difficulty() -> void:
	for level in difficulty_buttons:
		var on: bool = level == Game.difficulty
		var button: Button = difficulty_buttons[level]
		for state in ["normal", "hover", "pressed"]:
			var style := StyleBoxFlat.new()
			style.bg_color = Color(0.85, 0.35, 0.65) if on else Color(0.1, 0.09, 0.16, 0.9)
			style.set_border_width_all(1)
			style.border_color = Color(1.0, 0.6, 0.85) if on else Color(0.45, 0.4, 0.6)
			style.set_corner_radius_all(4)
			style.set_content_margin_all(2)
			button.add_theme_stylebox_override(state, style)
		button.add_theme_color_override("font_color", Color.WHITE if on else Color(0.75, 0.75, 0.85))


func _card(stage: Dictionary) -> Button:
	var card := Button.new()
	card.custom_minimum_size = CARD_SIZE
	card.focus_mode = FOCUS_NONE
	card.add_to_group("touch_ui")
	var accent := Color(0.95, 0.55, 0.3) if stage["id"] == "meadow" else Color(0.75, 0.35, 1.0)
	for state in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.1, 0.09, 0.16, 0.92) if state != "pressed" else accent.darkened(0.5)
		style.set_border_width_all(2)
		style.border_color = accent if state != "normal" else accent.darkened(0.2)
		style.set_corner_radius_all(6)
		card.add_theme_stylebox_override(state, style)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	box.offset_left = 6
	box.offset_right = -6
	box.offset_top = 6
	box.offset_bottom = -4
	box.add_theme_constant_override("separation", 1)
	box.mouse_filter = MOUSE_FILTER_IGNORE
	card.add_child(box)
	var thumb := TextureRect.new()
	if ResourceLoader.exists(stage["thumb"]):
		thumb.texture = load(stage["thumb"])
	thumb.custom_minimum_size = Vector2(CARD_SIZE.x - 12, 66)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	thumb.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_child(thumb)
	box.add_child(_text(stage["title"], 12, Color.WHITE))
	box.add_child(_text(stage["place"] + " · " + status(stage["id"]), 8, accent.lightened(0.3)))
	card.pressed.connect(func() -> void: open(stage["id"]))
	return card


func _text(text: String, size_px: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	return label


## Où en est le joueur dans ce niveau.
static func status(stage_id: String) -> String:
	if stage_id == "meadow":
		if Game.is_finished():
			var rating: Array = Game.rating()
			return "fini, %d/%d étoiles" % [rating[0], rating[1]]
		if Game.step_index == 0 and Game.gestures == 0 and Game.inventory.is_empty():
			return "nouvelle partie"
		return "étape %d/%d" % [Game.step_number(), Game.step_count()]
	if stage_id == "berlin":
		if Game.berlin_finished():
			var stars: Array = Game.berlin_rating()
			return "fini, %d/%d étoiles" % [stars[0], stars[1]]
		if Game.berlin_position == null and Game.berlin_index == 0:
			return "nouveau !"
		return "étape %d/%d" % [Game.berlin_index + 1, Game.BerlinStory.STEPS.size()]
	return ""


## La scène où reprendre Berlin : la rue, ou le club si elle y est déjà entrée.
static func berlin_scene() -> String:
	return "res://scenes/club.tscn" if Game.berlin_done("bouncer") else "res://scenes/berlin.tscn"


func open(stage_id: String) -> void:
	for stage in STAGES:
		if stage["id"] == stage_id:
			Sfx.play("pickup", 0.0)
			var scene: String = berlin_scene() if stage_id == "berlin" else stage["scene"]
			get_tree().change_scene_to_file(scene)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


## Fond : ciel de nuit étoilé, le titre qui ondule, l'héroïne qui sautille.
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.06, 0.16))
	draw_rect(Rect2(0, size.y * 0.55, size.x, size.y * 0.45), Color(0.12, 0.09, 0.22))
	for i in _stars.size():
		var a := 0.4 + 0.4 * sin(_time * 2.0 + i)
		draw_rect(Rect2(_stars[i] * size, Vector2.ONE), Color(1, 1, 1, a))
	var title := "NoupiMiam"
	var size_px := 22
	var width := FONT.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var x := size.x / 2.0 - width / 2.0 + 10
	var hop := absf(sin(_time * 3.0)) * 3.0
	draw_texture_rect(HERO, Rect2(x - 26, 12 - hop, 20, 20), false)
	for i in title.length():
		var ch := title[i]
		var y := 30 + sin(_time * 3.0 + i * 0.5) * 1.5
		var color := Color(1.0, 0.45, 0.7) if i < 5 else Color(1.0, 0.85, 0.35)
		draw_string_outline(FONT, Vector2(x, y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 5, Color(0.15, 0.04, 0.12))
		draw_string(FONT, Vector2(x, y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
		x += FONT.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var sub := "Choisis un niveau"
	var sw := FONT.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	draw_string(FONT, Vector2(size.x / 2.0 - sw / 2.0, 44), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.8, 0.8, 0.9))
