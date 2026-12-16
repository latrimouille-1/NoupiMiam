extends Node
## État global du jeu : inventaire et avancement des quêtes.

signal inventory_changed

enum Quest { NOT_STARTED, IN_PROGRESS, DONE }

var inventory: Array[String] = []   # ingrédients portés par le joueur
var basket: Array[String] = []      # ingrédients donnés au chef (la recette)
var tomato_quest: Quest = Quest.NOT_STARTED


func add_item(item: String) -> void:
	inventory.append(item)
	inventory_changed.emit()


func has_item(item: String) -> bool:
	return item in inventory


func give_to_chef(item: String) -> void:
	inventory.erase(item)
	basket.append(item)
	inventory_changed.emit()
