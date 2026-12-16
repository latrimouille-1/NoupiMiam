extends Node
## État global du jeu : inventaire et avancement de la recette (autoload « Game »).

signal inventory_changed
signal step_changed      ## une étape vient d'être terminée (ou la partie recommence)
signal progress_changed  ## un objet apporté ou un geste fait dans l'étape en cours

const Recipe := preload("res://scripts/recipe.gd")

var inventory: Array[String] = []  # objets portés par le joueur
var step_index := 0                # étape en cours dans Recipe.STEPS
var delivered := {}                # objets déjà apportés pour l'étape en cours
var gestures := 0                  # gestes déjà faits pour l'étape en cours


func reset() -> void:
	inventory.clear()
	step_index = 0
	delivered = {}
	gestures = 0
	inventory_changed.emit()
	step_changed.emit()


func step() -> Dictionary:
	return Recipe.STEPS[step_index] if step_index < Recipe.STEPS.size() else {}


func step_count() -> int:
	return Recipe.STEPS.size()


func is_finished() -> bool:
	return step_index >= Recipe.STEPS.size()


func is_done(step_id: String) -> bool:
	for i in step_index:
		if Recipe.STEPS[i]["id"] == step_id:
			return true
	return false


func add_item(item: String) -> void:
	inventory.append(item)
	inventory_changed.emit()


func has_item(item: String) -> bool:
	return item in inventory


## Objets portés, regroupés : {objet: quantité}.
func carried() -> Dictionary:
	var counts := {}
	for item in inventory:
		counts[item] = counts.get(item, 0) + 1
	return counts


## Ce qu'il reste à apporter pour l'étape en cours : {objet: quantité}.
func missing() -> Dictionary:
	var result := {}
	var needs: Dictionary = step().get("needs", {})
	for item in needs:
		var left: int = needs[item] - delivered.get(item, 0)
		if left > 0:
			result[item] = left
	return result


func needs_met() -> bool:
	return missing().is_empty()


func gestures_needed() -> int:
	return step().get("gestures", 0)


## Le joueur arrive à une station : il y dépose ce que l'étape en cours demande.
## Renvoie le nombre d'objets déposés.
func deliver(station: String) -> int:
	if is_finished() or step()["station"] != station:
		return 0
	var moved := 0
	var left := missing()
	for item in left:
		for i in left[item]:
			if not has_item(item):
				break
			inventory.erase(item)
			delivered[item] = delivered.get(item, 0) + 1
			moved += 1
	if moved > 0:
		inventory_changed.emit()
		progress_changed.emit()
	_check_complete()
	return moved


## Le bouton d'action est-il utilisable à cette station ?
func can_act(station: String) -> bool:
	return not is_finished() and step()["station"] == station \
			and needs_met() and gestures < gestures_needed()


func act() -> void:
	if is_finished() or not needs_met():
		return
	gestures += 1
	progress_changed.emit()
	_check_complete()


func _check_complete() -> void:
	if is_finished() or not needs_met() or gestures < gestures_needed():
		return
	step_index += 1
	delivered = {}
	gestures = 0
	step_changed.emit()
