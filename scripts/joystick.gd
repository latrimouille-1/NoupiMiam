class_name Joystick
extends Control
## Joystick virtuel, en bas à gauche, à moitié transparent pour voir le pré dessous.
## C'est la seule commande de déplacement au doigt (au clavier : les flèches).
## Il garde son doigt (index du toucher) : on peut appuyer sur les boutons avec un autre doigt.

const RADIUS := 26.0   ## rayon du socle
const KNOB := 11.0     ## rayon de la manette
const MARGIN := 46.0   ## distance du centre aux bords gauche et bas
const DEAD_ZONE := 0.15
const MOUSE := -10     ## « doigt » de la souris (PC)

var vector := Vector2.ZERO  # direction et force, longueur de 0 à 1
var _touch := -1
var _knob := Vector2.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.5
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			release())


func center() -> Vector2:
	return Vector2(MARGIN, size.y - MARGIN)


## Zone où un doigt prend le joystick (un peu plus grande que le socle).
func in_zone(pos: Vector2) -> bool:
	return pos.distance_to(center()) <= RADIUS * 1.9


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var pos: Vector2 = make_input_local(event).position
		if event.pressed and _touch == -1 and in_zone(pos):
			_touch = event.index
			move_to(pos)
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == _touch:
			release()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		if event.index == _touch:
			move_to(make_input_local(event).position)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var pos: Vector2 = make_input_local(event).position
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			if _touch >= 0 and in_zone(pos):  # la souris imitée par le doigt du joystick : rien d'autre ne la reçoit
				get_viewport().set_input_as_handled()
			return
		if event.pressed and _touch == -1 and in_zone(pos):
			_touch = MOUSE
			move_to(pos)
			get_viewport().set_input_as_handled()
		elif not event.pressed and _touch == MOUSE:
			release()
	elif event is InputEventMouseMotion and _touch == MOUSE and event.device != InputEvent.DEVICE_ID_EMULATION:
		move_to(make_input_local(event).position)


## Le doigt est à cette position (coordonnées du joystick).
func move_to(pos: Vector2) -> void:
	_knob = (pos - center()).limit_length(RADIUS)
	vector = _knob / RADIUS
	if vector.length() < DEAD_ZONE:
		vector = Vector2.ZERO
	queue_redraw()


func release() -> void:
	_touch = -1
	_knob = Vector2.ZERO
	vector = Vector2.ZERO
	queue_redraw()


func _draw() -> void:
	var c := center()
	draw_circle(c, RADIUS + 2.0, Color(0, 0, 0, 0.35))
	draw_circle(c, RADIUS, Color(1, 1, 1, 0.25))
	draw_arc(c, RADIUS, 0, TAU, 32, Color.WHITE, 1.5)
	for k in 4:  # petites flèches vers les quatre directions
		var d := Vector2.from_angle(k * PI / 2.0)
		var tip := c + d * (RADIUS - 4.0)
		draw_colored_polygon(PackedVector2Array([tip, tip - d * 4.0 + d.orthogonal() * 3.0, tip - d * 4.0 - d.orthogonal() * 3.0]),
				Color(1, 1, 1, 0.8))
	draw_circle(c + _knob, KNOB, Color(0.95, 0.95, 1.0, 0.9 if _touch != -1 else 0.7))
	draw_arc(c + _knob, KNOB, 0, TAU, 24, Color(0.13, 0.12, 0.2), 1.5)
