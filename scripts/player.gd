extends CharacterBody2D
## Déplacement au clavier (PC) ou en gardant le doigt appuyé sur l'écran (mobile).

@export var speed := 70.0
@export var step_interval := 0.3  ## secondes entre deux bruits de pas

var _touch_target = null  # Vector2 en coordonnées monde, ou null
var _touch_on_ui := false  # le doigt est posé sur un bouton : on ne bouge pas
var _step_time := 0.0

@onready var sprite: Sprite2D = $Sprite2D
var bow: Sprite2D  # l'arc à la main, une fois fabriqué


func _ready() -> void:
	bow = Sprite2D.new()
	bow.texture = preload("res://assets/sprites/bow.png")
	bow.scale = Vector2(0.55, 0.55)
	bow.position = Vector2(6, -7)
	add_child(bow)
	Game.step_changed.connect(_update_bow)
	_update_bow()


func _update_bow() -> void:
	bow.visible = Game.is_done("arc")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_touch_on_ui = event.pressed and _is_on_ui(event.position)
		_touch_target = _to_world(event) if event.pressed and not _touch_on_ui else null
	elif event is InputEventScreenDrag and not _touch_on_ui:
		_touch_target = _to_world(event)


## Gèle le joueur (pendant un mini-jeu) : il ne bouge plus et oublie le doigt posé.
func set_frozen(frozen: bool) -> void:
	set_physics_process(not frozen)
	set_process_unhandled_input(not frozen)
	_touch_target = null
	_touch_on_ui = false


## Les boutons de l'interface (groupe « touch_ui ») ne doivent pas faire marcher le joueur.
func _is_on_ui(screen_pos: Vector2) -> bool:
	for control: Control in get_tree().get_nodes_in_group("touch_ui"):
		if control.is_visible_in_tree() and control.get_global_rect().has_point(screen_pos):
			return true
	return false


func _to_world(event: InputEvent) -> Vector2:
	return to_global(make_input_local(event).position)


func _physics_process(delta: float) -> void:
	var dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if dir == Vector2.ZERO and _touch_target != null:
		var to_target: Vector2 = _touch_target - global_position
		if to_target.length() > 3.0:
			dir = to_target.normalized()
	velocity = dir * speed
	if dir.x != 0.0:
		sprite.flip_h = dir.x < 0.0
		bow.flip_h = sprite.flip_h
		bow.position.x = -6.0 if sprite.flip_h else 6.0
	move_and_slide()
	_footsteps(delta)


## Bruits de pas dans l'herbe, seulement quand le joueur avance vraiment (pas contre un mur).
func _footsteps(delta: float) -> void:
	if get_real_velocity().length() < speed * 0.3:
		_step_time = 0.05  # le prochain pas sonne dès qu'on repart
		return
	_step_time -= delta
	if _step_time <= 0.0:
		Sfx.footstep()
		_step_time = step_interval
