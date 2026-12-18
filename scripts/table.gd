extends Node2D
## La table à côté du chef : vide, puis mise (assiettes, couverts, verres) avec le plat du méchoui,
## qu'on mange à chaque « Déguster ».

const EAT_STEP := "deguster"

@onready var setting: Sprite2D = $Setting
@onready var dish: Sprite2D = $Dish


func _ready() -> void:
	Game.step_changed.connect(_on_step_changed)
	Game.progress_changed.connect(refresh)
	refresh()


func refresh() -> void:
	var set_up := Game.is_done("table")
	setting.visible = set_up
	dish.visible = set_up and not Game.is_done(EAT_STEP)
	# Le plat se vide à chaque bouchée.
	var eaten := 0.0
	if Game.step().get("id", "") == EAT_STEP:
		eaten = float(Game.gestures) / Game.gestures_needed()
	dish.scale = Vector2.ONE * lerpf(1.0, 0.6, eaten)


func _on_step_changed() -> void:
	var was_hidden := not setting.visible
	refresh()
	if was_hidden and setting.visible:  # la table vient d'être mise : tout apparaît d'un coup
		for sprite in [setting, dish]:
			create_tween().tween_property(sprite, "scale", Vector2.ONE, 0.35).from(Vector2(0.4, 0.4)) \
					.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
