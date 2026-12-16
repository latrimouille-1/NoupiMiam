extends CharacterBody2D
## Déplacement au clavier (PC) ou en gardant le doigt appuyé sur l'écran (mobile).

@export var speed := 70.0

var _touch_target = null  # Vector2 en coordonnées monde, ou null
var _touch_on_ui := false  # le doigt est posé sur un bouton : on ne bouge pas

@onready var sprite: Sprite2D = $Sprite2D


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_touch_on_ui = event.pressed and _is_on_ui(event.position)
		_touch_target = _to_world(event) if event.pressed and not _touch_on_ui else null
	elif event is InputEventScreenDrag and not _touch_on_ui:
		_touch_target = _to_world(event)


## Les boutons de l'interface (groupe « touch_ui ») ne doivent pas faire marcher le joueur.
func _is_on_ui(screen_pos: Vector2) -> bool:
	for control: Control in get_tree().get_nodes_in_group("touch_ui"):
		if control.is_visible_in_tree() and control.get_global_rect().has_point(screen_pos):
			return true
	return false


func _to_world(event: InputEvent) -> Vector2:
	return to_global(make_input_local(event).position)


func _physics_process(_delta: float) -> void:
	var dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if dir == Vector2.ZERO and _touch_target != null:
		var to_target: Vector2 = _touch_target - global_position
		if to_target.length() > 3.0:
			dir = to_target.normalized()
	velocity = dir * speed
	if dir.x != 0.0:
		sprite.flip_h = dir.x < 0.0
	move_and_slide()
