extends Area2D
## Objet à ramasser : disparaît quand le joueur marche dessus.

const Recipe := preload("res://scripts/recipe.gd")

@export var item_name := "tomate"


func _ready() -> void:
	$Sprite2D.texture = Recipe.item_texture(item_name)
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		Game.add_item(item_name)
		queue_free()
