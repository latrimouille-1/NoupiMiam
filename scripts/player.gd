extends CharacterBody2D
## Déplacement au clavier (PC) ou en gardant le doigt appuyé sur l'écran (mobile).

@export var speed := 70.0

var _touch_target = null  # Vector2 en coordonnées monde, ou null

@onready var sprite: Sprite2D = $Sprite2D


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_touch_target = _to_world(event) if event.pressed else null
	elif event is InputEventScreenDrag:
		_touch_target = _to_world(event)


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
