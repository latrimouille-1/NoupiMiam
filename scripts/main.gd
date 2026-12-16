extends Node2D
## Monde de test : un pré entouré d'arbres, le chef et une tomate.

const TILE := 16
const WORLD_TILES := Vector2i(40, 24)
const TreeScene := preload("res://scenes/tree.tscn")

@onready var dialogue_panel: PanelContainer = $UI/Dialogue
@onready var dialogue_label: Label = $UI/Dialogue/Label
@onready var basket_label: Label = $UI/Basket


func _ready() -> void:
	var world_size := WORLD_TILES * TILE
	$Ground.region_rect = Rect2(Vector2.ZERO, world_size)
	var cam: Camera2D = $Entities/Player/Camera2D
	cam.limit_right = world_size.x
	cam.limit_bottom = world_size.y
	_plant_trees()

	$Entities/Chef.talk.connect(_show_dialogue)
	$Entities/Chef.talk_ended.connect(dialogue_panel.hide)
	Game.inventory_changed.connect(_refresh_basket)
	dialogue_panel.hide()
	_refresh_basket()


func _plant_trees() -> void:
	# Bordure d'arbres pour fermer le monde.
	for x in WORLD_TILES.x:
		_add_tree(Vector2i(x, 0))
		_add_tree(Vector2i(x, WORLD_TILES.y - 1))
	for y in range(1, WORLD_TILES.y - 1):
		_add_tree(Vector2i(0, y))
		_add_tree(Vector2i(WORLD_TILES.x - 1, y))
	# Quelques arbres décoratifs.
	for cell in [Vector2i(8, 6), Vector2i(9, 6), Vector2i(15, 14), Vector2i(22, 5),
			Vector2i(27, 17), Vector2i(28, 17), Vector2i(31, 9), Vector2i(12, 18)]:
		_add_tree(cell)


func _add_tree(cell: Vector2i) -> void:
	var tree := TreeScene.instantiate()
	tree.position = Vector2(cell * TILE) + Vector2(TILE, TILE) / 2.0
	$Entities/Trees.add_child(tree)


func _show_dialogue(text: String) -> void:
	dialogue_label.text = text
	dialogue_panel.show()


func _refresh_basket() -> void:
	var carried := ", ".join(Game.inventory) if not Game.inventory.is_empty() else "rien"
	basket_label.text = "Sac : %s   |   Recette : %d ingrédient(s)" % [carried, Game.basket.size()]
