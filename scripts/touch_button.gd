class_name TouchButton
extends Control
## Bouton tactile multi-doigts : il marche même quand un autre doigt tient le joystick
## (les boutons ordinaires ne reçoivent que le premier doigt).

signal pressed

const STYLE_COLOR := Color(0.1, 0.1, 0.16, 0.72)
const STYLE_PRESSED := Color(0.35, 0.3, 0.5, 0.85)

var text := "":
	set(value):
		text = value
		queue_redraw()
var disabled := false:
	set(value):
		disabled = value
		queue_redraw()
var font_size := 12
var accent := Color.WHITE  ## couleur du texte
var _flash := 0.0


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group("touch_ui")


func _gui_input(event: InputEvent) -> void:
	var down := false
	if event is InputEventScreenTouch and event.pressed:
		down = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
			and event.device != InputEvent.DEVICE_ID_EMULATION:  # la souris imitée par un doigt : déjà compté
		down = true
	if down:
		accept_event()
		press()


## Appuie sur le bouton (aussi utilisé par les tests).
func press() -> void:
	if disabled or not is_visible_in_tree():
		return
	_flash = 0.15
	queue_redraw()
	pressed.emit()


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash -= delta
		queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	var box := StyleBoxFlat.new()
	box.bg_color = STYLE_PRESSED if _flash > 0.0 else STYLE_COLOR
	box.set_corner_radius_all(5)
	box.set_border_width_all(1)
	box.border_color = Color(1, 1, 1, 0.35 if disabled else 0.8)
	draw_style_box(box, rect)
	var font := get_theme_default_font()
	var y := (size.y + font.get_ascent(font_size) - font.get_descent(font_size)) / 2.0
	draw_string(font, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size,
			Color(accent, 0.4) if disabled else accent)
