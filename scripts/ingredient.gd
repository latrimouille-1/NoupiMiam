extends Area2D
## Objet à ramasser : disparaît quand le joueur marche dessus.

const Recipe := preload("res://scripts/recipe.gd")

@export var item_name := "tomate"
@export var spawn_index := -1  ## place dans la liste « spawns » de l'étape
@export var pop_id := ""       ## pièce de l'arc jaillie d'un autre objet (Game.pops)


func _ready() -> void:
	$Sprite2D.texture = Recipe.item_texture(item_name)
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		Sfx.play("pickup")
		if pop_id != "":
			Game.pick_pop(pop_id)
		else:
			Game.add_item(item_name, spawn_index)
		queue_free()
