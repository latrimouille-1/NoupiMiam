extends CharacterBody2D
## Déplacement avec le joystick à l'écran (mobile) ou les flèches du clavier (PC).

@export var speed := 70.0
@export var step_interval := 0.3  ## secondes entre deux bruits de pas
@export var surface := "grass"    ## sol sous ses pieds : "grass" (le pré) ou "concrete" (Berlin)
@export var show_bow := true      ## l'arc à la main (le pré, une fois fabriqué)

signal slammed  ## le coup de boobs touche (au moment où elle s'abat)

const HERO_TEXTURE := preload("res://assets/sprites/hero.png")
const LIFT_TEXTURE := preload("res://assets/sprites/hero_lift.png")

var joystick: Joystick     # le joystick à l'écran (posé par le pré)
var outfit: Texture2D = HERO_TEXTURE  ## sa tenue (Berlin : la tenue de chasseuse de vampires)
var attacking := false
var _step_time := 0.0
var _slam_tween: Tween
var _sprite_home := Vector2.ZERO

@onready var sprite: Sprite2D = $Sprite2D
var bow: Sprite2D  # l'arc à la main, une fois fabriqué


func _ready() -> void:
	_sprite_home = sprite.position
	bow = Sprite2D.new()
	bow.texture = preload("res://assets/sprites/bow.png")
	bow.scale = Vector2(0.55, 0.55)
	bow.position = Vector2(6, -7)
	add_child(bow)
	Game.step_changed.connect(_update_bow)
	_update_bow()


func _update_bow() -> void:
	bow.visible = show_bow and Game.is_done("arc") and not attacking


## Change de tenue (et l'image de l'héroïne).
func set_outfit(texture: Texture2D) -> void:
	outfit = texture
	sprite.texture = texture


## Gèle le joueur (pendant un mini-jeu ou une cinématique) : il ne bouge plus.
func set_frozen(frozen: bool) -> void:
	set_physics_process(not frozen)
	velocity = Vector2.ZERO


## Coup de boobs : elle soulève sa poitrine à deux mains, se cambre en tremblotant, saute,
## puis s'abat poitrine la première vers la cible. Renvoie le Tween (fini au bout de LIFT + SLAM secondes).
const LIFT := 0.32
const SLAM := 0.12
const RECOVER := 0.22
func slam(toward_right: bool) -> Tween:
	attacking = true
	z_index = 30  # au-dessus des pigeons (dessinés par le combat)
	var side := 1.0 if toward_right else -1.0
	sprite.flip_h = not toward_right
	bow.visible = false
	sprite.texture = LIFT_TEXTURE
	if _slam_tween:
		_slam_tween.kill()
	var tween := create_tween()
	_slam_tween = tween
	# Elle soulève et se cambre (vers l'arrière), étirée vers le haut, avec un petit saut et un tremblement.
	tween.tween_method(func(t: float) -> void:
		var jiggle := sin(t * 40.0) * 0.08 * (1.0 - t)
		sprite.scale = Vector2(0.85 - jiggle, 1.35 + jiggle)
		sprite.rotation = -side * 0.25 * t
		sprite.position = _sprite_home + Vector2(-side * 2.0 * t, -7.0 * sin(t * PI * 0.5)), 0.0, 1.0, LIFT)
	# SMASH : elle s'abat en avant, écrasée.
	tween.tween_property(sprite, "rotation", side * 0.75, SLAM).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(sprite, "position", _sprite_home + Vector2(side * 9.0, 3.0), SLAM).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(sprite, "scale", Vector2(1.45, 0.75), SLAM)
	tween.tween_callback(func() -> void: slammed.emit())
	tween.tween_interval(0.12)
	# Elle se redresse en rebondissant.
	tween.tween_property(sprite, "rotation", 0.0, RECOVER).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(sprite, "position", _sprite_home, RECOVER).set_trans(Tween.TRANS_BACK)
	tween.parallel().tween_property(sprite, "scale", Vector2.ONE, RECOVER).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void:
		sprite.texture = outfit
		z_index = 0
		attacking = false
		_update_bow())
	return tween


## Câlin : elle se serre contre lui un instant (petit écrasement).
func hug_pose() -> void:
	var tween := create_tween()
	tween.tween_property(sprite, "scale", Vector2(1.15, 0.9), 0.1)
	tween.tween_property(sprite, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _physics_process(delta: float) -> void:
	var dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if dir == Vector2.ZERO and joystick != null and joystick.is_visible_in_tree():
		dir = joystick.vector
	if attacking:
		dir = Vector2.ZERO  # pendant le coup, elle ne bouge pas
	velocity = dir * speed
	if dir.x != 0.0:
		sprite.flip_h = dir.x < 0.0
		bow.flip_h = sprite.flip_h
		bow.position.x = -6.0 if sprite.flip_h else 6.0
	move_and_slide()
	_footsteps(delta)


## Bruits de pas (dans l'herbe ou sur le béton), seulement quand le joueur avance vraiment (pas contre un mur).
func _footsteps(delta: float) -> void:
	if get_real_velocity().length() < speed * 0.3:
		_step_time = 0.05  # le prochain pas sonne dès qu'on repart
		return
	_step_time -= delta
	if _step_time <= 0.0:
		Sfx.footstep(surface)
		_step_time = step_interval
