extends Area2D
## Ingrédient à ramasser : disparaît quand le joueur marche dessus.

@export var item_name := "tomate"


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		Game.add_item(item_name)
		queue_free()
