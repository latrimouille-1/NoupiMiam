extends Node
## État global du jeu : inventaire et avancement de la recette (autoload « Game »).
## La partie est sauvegardée à chaque changement, et rechargée au lancement.

signal inventory_changed
signal step_changed      ## une étape vient d'être terminée (ou la partie recommence)
signal progress_changed  ## un objet apporté ou un geste fait dans l'étape en cours
signal plushies_changed  ## une peluche gagnée à la pince

const Recipe := preload("res://scripts/recipe.gd")
const Plushies := preload("res://scripts/plushies.gd")
const SAVE_VERSION := 1
const TOKENS_STEP := "peluches"  ## en arrivant à cette étape, on reçoit des jetons

var save_path := "user://save.json"  # modifiable par les tests
var inventory: Array[String] = []  # objets portés par le joueur
var step_index := 0                # étape en cours dans Recipe.STEPS
var delivered := {}                # objets déjà apportés pour l'étape en cours
var gestures := 0                  # gestes déjà faits pour l'étape en cours
var picked: Array[int] = []        # objets de l'étape en cours déjà ramassés (indice dans « spawns »)
var player_position = null         # Vector2 sauvegardé, ou null pour la position de départ
var scores := {}                   # étoiles gagnées à chaque mini-jeu : id d'étape -> 1 à 3
var sound_on := true
var vibration_on := true
var tokens := 0                    # jetons pour la pince à peluches (gagnés avec les étoiles)
var plushies := {}                 # peluches gagnées : id -> nombre, gardées d'une partie à l'autre


func _ready() -> void:
	load_game()


# --- Sauvegarde ------------------------------------------------------------

## track_player : relève d'abord la position actuelle du joueur.
func save_game(track_player := true) -> void:
	var player: Node2D = null
	if is_inside_tree():  # pas encore le cas pendant le démarrage du moteur
		player = get_tree().get_first_node_in_group("player")
	if track_player and player:
		player_position = player.global_position
	var data := {
		"version": SAVE_VERSION,
		"step": step()["id"] if not is_finished() else "fin",
		"inventory": inventory,
		"delivered": delivered,
		"gestures": gestures,
		"picked": picked,
		"scores": scores,
		"player": [player_position.x, player_position.y] if player_position != null else null,
		"sound_on": sound_on,
		"vibration_on": vibration_on,
		"tokens": tokens,
		"plushies": plushies,
	}
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))


## Recharge la sauvegarde. Renvoie false s'il n'y en a pas (ou si elle est illisible).
func load_game() -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not data is Dictionary or data.get("version") != SAVE_VERSION:
		return false
	# L'étape est retrouvée par son nom : si la recette a changé entre-temps, on repart de zéro.
	var index := Recipe.STEPS.size() if data["step"] == "fin" else _step_index_of(data["step"])
	if index < 0:
		return false
	step_index = index
	inventory.assign(data["inventory"])
	delivered = {}
	for item in data["delivered"]:
		delivered[item] = int(data["delivered"][item])
	gestures = int(data["gestures"])
	picked.assign(data["picked"].map(func(i): return int(i)))
	scores = {}
	for step_id in data.get("scores", {}):
		scores[step_id] = int(data["scores"][step_id])
	if step().has("minigame"):
		gestures = 0  # un mini-jeu interrompu (appli fermée) se rejoue en entier
	player_position = Vector2(data["player"][0], data["player"][1]) if data["player"] != null else null
	sound_on = data.get("sound_on", true)
	vibration_on = data.get("vibration_on", true)
	tokens = int(data.get("tokens", 0))
	plushies = {}
	var saved_plushies: Dictionary = data.get("plushies", {})
	for id in saved_plushies:
		if Plushies.PLUSHIES.has(id):
			plushies[id] = int(saved_plushies[id])
	return true


func _step_index_of(step_id: String) -> int:
	for i in Recipe.STEPS.size():
		if Recipe.STEPS[i]["id"] == step_id:
			return i
	return -1


func _notification(what: int) -> void:
	# Android met l'appli en pause (appel, changement d'appli) ou la ferme.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()


# --- Partie ----------------------------------------------------------------

func reset() -> void:
	inventory.clear()
	step_index = 0
	delivered = {}
	gestures = 0
	picked.clear()
	scores = {}
	tokens = 0  # les peluches, elles, restent
	player_position = null  # « Rejouer » : retour à la position de départ
	save_game(false)
	inventory_changed.emit()
	step_changed.emit()


func set_sound_on(on: bool) -> void:
	sound_on = on
	save_game()


func set_vibration_on(on: bool) -> void:
	vibration_on = on
	save_game()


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


## Ramasse un objet. spawn_index : sa place dans la liste « spawns » de l'étape (-1 sinon).
func add_item(item: String, spawn_index := -1) -> void:
	inventory.append(item)
	if spawn_index >= 0:
		picked.append(spawn_index)
	save_game()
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
	if step().has("minigame"):
		return 1  # le mini-jeu compte comme un seul geste
	return step().get("gestures", 0)


## Fin du mini-jeu de l'étape en cours : on note les étoiles (s'il est noté) et l'étape se termine.
func finish_minigame(stars: int) -> void:
	if is_finished() or not step().has("minigame"):
		return
	if step().has("rating"):
		scores[step()["id"]] = clampi(stars, 1, 3)
	act()


## Note finale : [étoiles gagnées, étoiles possibles, appréciation].
func rating() -> Array:
	var total := 0
	var best := 0
	for s in Recipe.STEPS:
		if s.has("rating"):
			best += 3
			total += scores.get(s["id"], 0)
	return [total, best, rating_title(total, best)]


static func rating_title(total: int, best: int) -> String:
	var ratio := float(total) / maxi(1, best)
	if ratio >= 0.9:
		return "Digne d'un grand chef !"
	if ratio >= 0.6:
		return "Délicieux !"
	return "Correct"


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
		save_game()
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
	save_game()
	progress_changed.emit()
	_check_complete()


func _check_complete() -> void:
	if is_finished() or not needs_met() or gestures < gestures_needed():
		return
	step_index += 1
	delivered = {}
	gestures = 0
	picked.clear()
	if step().get("id", "") == TOKENS_STEP:  # les étoiles gagnées deviennent des jetons
		tokens += Plushies.tokens_for(rating()[0])
	save_game()
	step_changed.emit()


# --- Pince à peluches ------------------------------------------------------

## Utilise un jeton. Renvoie false s'il n'y en a plus.
func use_token() -> bool:
	if tokens <= 0:
		return false
	tokens -= 1
	save_game()
	return true


func add_plushie(id: String) -> void:
	plushies[id] = plushies.get(id, 0) + 1
	save_game()
	plushies_changed.emit()
