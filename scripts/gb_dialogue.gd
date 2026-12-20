class_name GbDialogue
extends Control
## Boîte de dialogue façon Game Boy : cadre blanc à double bordure noire, police à chasse fixe,
## le texte s'écrit lettre par lettre avec un petit bip, et une flèche clignote quand on peut continuer.
## On touche l'écran (ou Espace / Entrée) pour finir la ligne, puis pour passer à la suivante.
##   dialogue.play([["CAPITAINE", "Tremblez !"], ["", "Un texte sans nom."]])
##   await dialogue.finished

signal finished

const FONT := preload("res://assets/fonts/DejaVuSansMono-Bold.ttf")
const CHARS_PER_SECOND := 45.0
const BOX_HEIGHT := 62.0
const FONT_SIZE := 9

var lines: Array = []    # [nom, texte] ; nom vide : pas de nom affiché
var index := 0
var shown := 0.0         # lettres déjà écrites de la ligne en cours
var _time := 0.0
var _label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP  # on touche n'importe où pour avancer, comme le bouton A
	add_to_group("touch_ui")
	var font := FONT.duplicate() as FontFile
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	_label = Label.new()
	_label.add_theme_font_override("font", font)
	_label.add_theme_font_size_override("font_size", FONT_SIZE)
	_label.add_theme_color_override("font_color", Color(0.06, 0.06, 0.08))
	_label.add_theme_constant_override("line_spacing", 1)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_label)
	resized.connect(_layout)
	_layout()
	hide()


func box_rect() -> Rect2:
	return Rect2(6, size.y - BOX_HEIGHT - 6, size.x - 12, BOX_HEIGHT)


func _layout() -> void:
	var box := box_rect().grow(-9)
	_label.position = box.position
	_label.size = Vector2(box.size.x - 8, box.size.y)


## Affiche ces répliques l'une après l'autre ; « finished » part après la dernière.
func play(new_lines: Array) -> void:
	lines = new_lines
	index = 0
	show()
	_start_line()


func _start_line() -> void:
	var speaker: String = lines[index][0]
	_label.text = (speaker + " :\n" if speaker != "" else "") + lines[index][1]
	shown = float(speaker.length() + 3) if speaker != "" else 0.0  # le nom s'affiche d'un coup
	_label.visible_characters = int(shown)
	queue_redraw()


func is_typing() -> bool:
	return visible and int(shown) < _label.text.length()


## Bouton A : finit la ligne en cours, ou passe à la suivante.
func advance() -> void:
	if not visible:
		return
	if is_typing():
		shown = _label.text.length()
		_label.visible_characters = -1
		return
	index += 1
	if index >= lines.size():
		hide()
		finished.emit()
		return
	Sfx.play("blip")
	_start_line()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_accept"):
		advance()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	if is_typing():
		var before := int(shown)
		shown = minf(shown + CHARS_PER_SECOND * delta, _label.text.length())
		_label.visible_characters = int(shown)
		if int(shown) / 3 != before / 3 and _label.text[mini(int(shown), _label.text.length() - 1)] != " ":
			Sfx.play("blip", 0.0, -8.0)
	queue_redraw()


func _draw() -> void:
	var box := box_rect()
	var ink := Color(0.06, 0.06, 0.08)
	draw_rect(box, Color(0.97, 0.97, 0.94))
	draw_rect(box, ink, false, 2.0)               # bordure extérieure épaisse
	draw_rect(box.grow(-4), ink, false, 1.0)      # et le filet intérieur, comme sur Game Boy
	if not is_typing() and fmod(_time, 0.8) < 0.5:  # flèche qui clignote : on peut continuer
		var tip := Vector2(box.end.x - 12, box.end.y - 8)
		draw_colored_polygon(PackedVector2Array([tip + Vector2(-4, -5), tip + Vector2(4, -5), tip]), ink)
