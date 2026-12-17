extends CharacterBody2D
## Cochon de lait : se promène, et s'enfuit quand le joueur approche.
## Il court un peu moins vite que le joueur : on l'attrape en le coinçant ou en insistant.

@export var walk_speed := 22.0
@export var flee_speed := 58.0
@export var scare_distance := 64.0

var _dir := Vector2.ZERO
var _wander_time := 0.0

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	$CatchZone.body_entered.connect(_on_body_entered)
	# Le joueur ne doit pas l'écraser contre les murs : on l'attrape par la CatchZone.
	var player := get_tree().get_first_node_in_group("player") as PhysicsBody2D
	if player:
		add_collision_exception_with(player)


func _physics_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player and global_position.distance_to(player.global_position) < scare_distance:
		velocity = (global_position - player.global_position).normalized() * flee_speed
	else:
		_wander_time -= delta
		if _wander_time <= 0.0:
			_wander_time = randf_range(1.0, 2.5)
			_dir = Vector2.ZERO if randf() < 0.3 else Vector2.from_angle(randf() * TAU)
		velocity = _dir * walk_speed
	if velocity.x != 0.0:
		sprite.flip_h = velocity.x < 0.0
	move_and_slide()


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		Game.add_item("cochon")
		queue_free()
