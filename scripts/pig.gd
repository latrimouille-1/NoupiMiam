extends CharacterBody2D
## Cochon de lait : se promène, et s'enfuit quand le joueur approche.
## Il court un peu moins vite que le joueur : on l'attrape en le coinçant ou en insistant.

@export var walk_speed := 22.0
@export var flee_speed := 58.0
@export var scare_distance := 64.0

var _dir := Vector2.ZERO
var _wander_time := 0.0
var _fleeing := false
var _oink_time := 2.0  # délai avant le prochain grognement

@onready var sprite: Sprite2D = $Sprite2D
@onready var voice: AudioStreamPlayer2D = $Voice


func _ready() -> void:
	$CatchZone.body_entered.connect(_on_body_entered)
	voice.stream = Sfx.stream("oink")
	# Le joueur ne doit pas l'écraser contre les murs : on l'attrape par la CatchZone.
	var player := get_tree().get_first_node_in_group("player") as PhysicsBody2D
	if player:
		add_collision_exception_with(player)


func _physics_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var scared := player != null and global_position.distance_to(player.global_position) < scare_distance
	_oink_time -= delta
	if (scared and not _fleeing and _oink_time < 1.0) or _oink_time <= 0.0:
		_oink()  # il grogne de temps en temps, et quand on le surprend
	_fleeing = scared
	if scared:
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


func _oink() -> void:
	voice.pitch_scale = randf_range(0.9, 1.15)
	voice.play()
	_oink_time = randf_range(3.0, 6.0)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		Sfx.play("squeal")
		Game.add_item("cochon")
		queue_free()
