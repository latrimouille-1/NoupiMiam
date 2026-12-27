extends CharacterBody2D
## Cochon de lait : se promène, et s'enfuit quand le joueur approche.
## Il court un peu moins vite que le joueur : on l'attrape en le coinçant ou en insistant.
## Il grogne (plusieurs grognements, plus aigus et plus fréquents quand il s'enfuit),
## et de petits « groin groin » s'envolent au-dessus de lui.

const CALM_SOUNDS := ["oink", "oink_2", "oink_3", "snort"]
const PANIC_SOUNDS := ["oink_panic", "oink_3", "oink_panic"]
const CALM_TEXTS := ["groin", "groin groin", "groin ?", "sniff sniff"]
const PANIC_TEXTS := ["GROIN !", "groin groin !", "GROOOIN !", "groin ! groin !", "Gruiiik !"]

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
	# Le joueur ne doit pas l'écraser contre les murs : on l'attrape par la CatchZone.
	var player := get_tree().get_first_node_in_group("player") as PhysicsBody2D
	if player:
		add_collision_exception_with(player)


func _physics_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var scared := player != null and global_position.distance_to(player.global_position) < scare_distance
	_oink_time -= delta
	var surprised := scared and not _fleeing
	_fleeing = scared
	if (surprised and _oink_time > 0.3) or _oink_time <= 0.0:
		_oink()  # il grogne de temps en temps, et aussitôt quand on le surprend
	if scared:
		velocity = (global_position - player.global_position).normalized() * flee_speed * Game.pace()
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
	voice.stream = Sfx.stream((PANIC_SOUNDS if _fleeing else CALM_SOUNDS).pick_random())
	voice.pitch_scale = randf_range(0.9, 1.15)
	voice.play()
	_say((PANIC_TEXTS if _fleeing else CALM_TEXTS).pick_random())
	# Pourchassé, il grogne bien plus souvent.
	_oink_time = randf_range(0.7, 1.4) if _fleeing else randf_range(3.0, 6.0)


## Petit texte qui s'envole au-dessus du cochon, un peu de côté, puis s'efface.
func _say(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 8 if not _fleeing else 9)
	label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.8) if not _fleeing else Color(1.0, 0.5, 0.65))
	label.add_theme_color_override("font_outline_color", Color(0.3, 0.1, 0.15))
	label.add_theme_constant_override("outline_size", 3)
	label.z_index = 10
	get_parent().add_child(label)
	label.reset_size()
	label.global_position = global_position + Vector2(randf_range(-14, 14) - label.size.x / 2.0, -26)
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "position", label.position + Vector2(randf_range(-6, 6), -14), 1.1)
	tween.tween_property(label, "rotation", randf_range(-0.2, 0.2), 1.1)
	tween.tween_property(label, "modulate:a", 0.0, 0.5).set_delay(0.6)
	tween.chain().tween_callback(label.queue_free)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		Sfx.play("squeal", 0.04)
		Game.add_item("cochon")
		queue_free()
