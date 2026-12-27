extends Node
## État global du jeu : inventaire et avancement de la recette (autoload « Game »).
## La partie est sauvegardée à chaque changement, et rechargée au lancement.

signal inventory_changed
signal step_changed      ## une étape vient d'être terminée (ou la partie recommence)
signal progress_changed  ## un objet apporté ou un geste fait dans l'étape en cours
signal plushies_changed  ## une peluche gagnée à la pince
signal berlin_changed    ## Berlin : une étape vient d'être terminée (ou Berlin recommence)
signal pops_changed      ## une pièce de l'arc vient de jaillir (ou a été ramassée)
signal difficulty_changed

const Recipe := preload("res://scripts/recipe.gd")
const Plushies := preload("res://scripts/plushies.gd")
const BerlinStory := preload("res://scripts/berlin_story.gd")
const SAVE_VERSION := 1
const TOKENS_STEP := "peluches"  ## en arrivant à cette étape, on reçoit des jetons
## Niveaux de difficulté, du plus doux au plus dur. « normal » est le jeu tel qu'il a été réglé à l'origine.
const DIFFICULTIES := ["tres_facile", "facile", "normal", "difficile"]
const DIFFICULTY_NAMES := {"tres_facile": "Très facile", "facile": "Facile", "normal": "Normal", "difficile": "Difficile"}
## Réglages de chaque niveau (multiplicateurs ; 1.0 en normal) :
## tolerance : fenêtres de rythme, zones de précision, temps donné (plus grand = plus facile) ;
## pace : vitesse de ce qu'il faut suivre ou attraper (plus petit = plus facile) ;
## threat : nombre, appétit et rythme des méchants (plus petit = plus facile) ;
## toughness : points de vie des méchants (arrondis, jamais moins de 1).
const DIFFICULTY_TUNING := {
	"tres_facile": {"tolerance": 2.0, "pace": 0.6, "threat": 0.45, "toughness": 0.5},
	"facile": {"tolerance": 1.5, "pace": 0.8, "threat": 0.6, "toughness": 0.7},
	"normal": {"tolerance": 1.0, "pace": 1.0, "threat": 1.0, "toughness": 1.0},
	"difficile": {"tolerance": 0.75, "pace": 1.2, "threat": 1.3, "toughness": 1.3},
}

var save_path := "user://save.json"  # modifiable par les tests
var inventory: Array[String] = []  # objets portés par le joueur
var step_index := 0                # étape en cours dans Recipe.STEPS
var delivered := {}                # objets déjà apportés pour l'étape en cours
var gestures := 0                  # gestes déjà faits pour l'étape en cours
var picked: Array[int] = []        # objets de l'étape en cours déjà ramassés (indice dans « spawns »)
var player_position = null         # Vector2 sauvegardé, ou null pour la position de départ
var scores := {}                   # étoiles gagnées à chaque mini-jeu : id d'étape -> 1 à 3
var sound_on := true
var difficulty := "normal"         # un réglage : il reste quand on rejoue un niveau
var vibration_on := true
var tokens := 0                    # jetons pour la pince à peluches (gagnés avec les étoiles)
var plushies := {}                 # peluches gagnées à la pince : id -> nombre (remis à zéro à chaque partie)
var pops: Array = []               # pièces de l'arc jaillies, pas encore ramassées : {"id", "item", "cell": [x, y]}
var arrows := 0                    # flèches dans le carquois (l'arc fabriqué)
var golden_egg := false            # l'œuf d'or a été attrapé à la pince (débloque l'étape « couver » et les vagues)
var barbu := false                 # l'œuf a éclos pendant le combat : le Barbu est là
var crew_plushies := {}            # l'équipe qui suit l'héroïne à Berlin : peluches de la dernière partie finie
var crew_barbu := false            # ... et le Barbu, s'il était né
var berlin_index := 0              # Berlin : étape en cours dans BerlinStory.STEPS
var berlin_scores := {}            # Berlin : étoiles des mini-jeux, id d'étape -> 1 à 3
var club_position = null           # Vector2 : où l'héroïne était dans le club, ou null
var berlin_position = null         # Vector2 : où l'héroïne était dans Berlin, ou null
var current_stage := ""            # niveau affiché : "meadow" (le pré), "berlin", ou "" (menu)
var skip_intro := false            # « Réessayer le combat » : pas de nouvelle cinématique (non sauvegardé)


func _ready() -> void:
	load_game()


# --- Sauvegarde ------------------------------------------------------------

## track_player : relève d'abord la position actuelle du joueur.
func save_game(track_player := true) -> void:
	var player: Node2D = null
	if is_inside_tree():  # pas encore le cas pendant le démarrage du moteur
		player = get_tree().get_first_node_in_group("player")
	if track_player and player:
		if current_stage == "berlin":
			berlin_position = player.global_position
		elif current_stage == "club":
			club_position = player.global_position
		elif current_stage == "meadow":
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
		"difficulty": difficulty,
		"vibration_on": vibration_on,
		"tokens": tokens,
		"plushies": plushies,
		"pops": pops,
		"arrows": arrows,
		"golden_egg": golden_egg,
		"barbu": barbu,
		"crew_plushies": crew_plushies,
		"crew_barbu": crew_barbu,
		"berlin_step": berlin_step()["id"] if not berlin_finished() else "fin",
		"berlin_scores": berlin_scores,
		"club": [club_position.x, club_position.y] if club_position != null else null,
		"berlin": [berlin_position.x, berlin_position.y] if berlin_position != null else null,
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
	difficulty = data.get("difficulty", "normal")
	if not difficulty in DIFFICULTIES:
		difficulty = "normal"
	vibration_on = data.get("vibration_on", true)
	tokens = int(data.get("tokens", 0))
	plushies = {}
	pops = []
	for pop in data.get("pops", []):
		if pop is Dictionary and Recipe.ITEMS.has(pop.get("item", "")):
			pops.append({"id": str(pop["id"]), "item": pop["item"], "cell": [int(pop["cell"][0]), int(pop["cell"][1])]})
	arrows = int(data.get("arrows", 0))
	golden_egg = bool(data.get("golden_egg", false))
	barbu = bool(data.get("barbu", false))
	var saved_plushies: Dictionary = data.get("plushies", {})
	for id in saved_plushies:
		if Plushies.PLUSHIES.has(id):
			plushies[id] = int(saved_plushies[id])
	crew_plushies = {}
	var saved_crew: Dictionary = data.get("crew_plushies", {})
	for id in saved_crew:
		if Plushies.PLUSHIES.has(id):
			crew_plushies[id] = int(saved_crew[id])
	crew_barbu = bool(data.get("crew_barbu", false))
	var saved_step: String = str(data.get("berlin_step", "busker"))
	berlin_index = BerlinStory.STEPS.size() if saved_step == "fin" else maxi(0, BerlinStory.index_of(saved_step))
	berlin_scores = {}
	var saved_scores: Dictionary = data.get("berlin_scores", {})
	for id in saved_scores:
		berlin_scores[id] = int(saved_scores[id])
	var club = data.get("club")
	club_position = Vector2(club[0], club[1]) if club is Array and club.size() == 2 else null
	var berlin = data.get("berlin")
	berlin_position = Vector2(berlin[0], berlin[1]) if berlin is Array and berlin.size() == 2 else null
	if is_finished() and crew_plushies.is_empty() and not crew_barbu:
		_update_crew()  # partie finie avant l'arrivée de Berlin
	return true


## La partie du méchoui est finie : ses peluches et le Barbu partent avec l'héroïne à Berlin.
func _update_crew() -> void:
	crew_plushies = plushies.duplicate()
	crew_barbu = barbu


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
	tokens = 0
	plushies = {}
	pops = []
	arrows = 0
	golden_egg = false
	barbu = false
	player_position = null  # « Rejouer » : retour à la position de départ
	save_game(false)
	inventory_changed.emit()
	step_changed.emit()


## Tout recommencer à zéro : les deux niveaux, les peluches et le Barbu qui suivent l'héroïne.
## Les réglages (difficulté, son, vibreur) sont gardés.
func reset_all() -> void:
	crew_plushies = {}
	crew_barbu = false
	reset()
	reset_berlin()


func set_difficulty(level: String) -> void:
	if not level in DIFFICULTIES or level == difficulty:
		return
	difficulty = level
	save_game(false)
	difficulty_changed.emit()


func difficulty_name() -> String:
	return DIFFICULTY_NAMES[difficulty]


## Fenêtres, zones et temps : multiplier ce qui aide le joueur (une tolérance, une durée).
func tolerance() -> float:
	return DIFFICULTY_TUNING[difficulty]["tolerance"]


## Vitesse de ce qu'il faut suivre ou attraper (curseur, cochon, mélodie…).
func pace() -> float:
	return DIFFICULTY_TUNING[difficulty]["pace"]


## Agressivité des méchants : appétit, morsures, apparitions (diviser les intervalles par ce nombre).
func threat() -> float:
	return DIFFICULTY_TUNING[difficulty]["threat"]


## Points de vie d'un méchant selon la difficulté.
func tough(hp: int) -> int:
	return maxi(1, roundi(hp * DIFFICULTY_TUNING[difficulty]["toughness"]))


func set_sound_on(on: bool) -> void:
	sound_on = on
	save_game()


func set_vibration_on(on: bool) -> void:
	vibration_on = on
	save_game()


func step() -> Dictionary:
	return Recipe.STEPS[step_index] if step_index < Recipe.STEPS.size() else {}


## Nombre d'étapes affiché : sans les étapes cachées qui ne sont pas débloquées.
func step_count() -> int:
	var count := 0
	for s in Recipe.STEPS:
		if _unlocked(s):
			count += 1
	return count


## Numéro de l'étape en cours, pour l'affichage (1 pour la première).
func step_number() -> int:
	var number := 1
	for i in step_index:
		if _unlocked(Recipe.STEPS[i]):
			number += 1
	return number


## Étape cachée (« requires ») : seulement si la condition est remplie.
func _unlocked(s: Dictionary) -> bool:
	match s.get("requires", ""):
		"golden_egg":
			return golden_egg
	return true


func is_finished() -> bool:
	return step_index >= Recipe.STEPS.size()


## Étape terminée ? Une étape cachée qui a été sautée (œuf d'or pas attrapé) ne compte pas comme faite.
func is_done(step_id: String) -> bool:
	for i in step_index:
		if Recipe.STEPS[i]["id"] == step_id:
			return _unlocked(Recipe.STEPS[i])
	return false


## Ramasse un objet. spawn_index : sa place dans la liste « spawns » de l'étape (-1 sinon).
## Si l'étape le prévoit (« pops »), une pièce de l'arc jaillit de l'objet ramassé.
func add_item(item: String, spawn_index := -1) -> void:
	inventory.append(item)
	if spawn_index >= 0:
		picked.append(spawn_index)
		var step_pops: Dictionary = step().get("pops", {})
		var pop_id := "%s:%d" % [step()["id"], spawn_index]
		if step_pops.has(spawn_index) and not pops.any(func(p: Dictionary) -> bool: return p["id"] == pop_id):
			var cell: Vector2i = step()["spawns"][spawn_index][1]
			pops.append({"id": pop_id, "item": step_pops[spawn_index], "cell": [cell.x, cell.y]})
			pops_changed.emit()
	save_game()
	inventory_changed.emit()


## Ramasse une pièce de l'arc jaillie.
func pick_pop(pop_id: String) -> void:
	for pop in pops:
		if pop["id"] == pop_id:
			pops.erase(pop)
			inventory.append(pop["item"])
			save_game()
			inventory_changed.emit()
			pops_changed.emit()
			return


## Étape de l'arc : si des pièces manquent (partie commencée avant leur arrivée, par exemple),
## elles apparaissent près du feu de camp. Renvoie le nombre de pièces ajoutées.
const FALLBACK_CELLS := [Vector2i(19, 8), Vector2i(20, 10), Vector2i(19, 12), Vector2i(21, 12), Vector2i(22, 9),
		Vector2i(21, 7), Vector2i(18, 13)]
func ensure_gear() -> int:
	if is_finished() or step().get("id", "") != "arc":
		return 0
	var added := 0
	var needs: Dictionary = step()["needs"]
	for item in needs:
		var have: int = delivered.get(item, 0) + inventory.count(item)
		for pop in pops:
			if pop["item"] == item:
				have += 1
		for i in needs[item] - have:
			var cell: Vector2i = FALLBACK_CELLS[(pops.size() + added) % FALLBACK_CELLS.size()]
			pops.append({"id": "secours:%s:%d" % [item, i], "item": item, "cell": [cell.x, cell.y]})
			added += 1
	if added > 0:
		save_game()
		pops_changed.emit()
	return added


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
	if step().has("minigame") or step().get("battle", false):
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
	return not is_finished() and step()["station"] == station and not step().get("battle", false) \
			and needs_met() and gestures < gestures_needed()


## Combat gagné : les pigeons sont partis, l'étape se termine.
func win_battle() -> void:
	if is_finished() or not step().get("battle", false):
		return
	gestures = gestures_needed()
	save_game()
	_check_complete()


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
	while not is_finished() and not _unlocked(step()):  # étape cachée pas débloquée : on la saute
		step_index += 1
	delivered = {}
	gestures = 0
	picked.clear()
	if step().get("id", "") == TOKENS_STEP:  # les étoiles gagnées deviennent des jetons
		tokens += Plushies.tokens_for(rating()[0])
	if Recipe.STEPS[step_index - 1]["id"] == "arc":  # l'arc est fabriqué : le carquois est plein
		arrows = Recipe.STEPS[step_index - 1]["needs"]["fleches"] * Recipe.ARROWS_PER_BUNDLE
	if is_finished():
		_update_crew()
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


## L'œuf d'or attrapé à la pince : il va dans le sac, l'étape « couver » est débloquée.
func catch_golden_egg() -> void:
	golden_egg = true
	inventory.append("oeuf_or")
	save_game()
	inventory_changed.emit()


func hatch_barbu() -> void:
	barbu = true
	save_game()


func add_plushie(id: String) -> void:
	plushies[id] = plushies.get(id, 0) + 1
	save_game()
	plushies_changed.emit()


# --- Berlin (niveau 2) -----------------------------------------------------

func berlin_step() -> Dictionary:
	return BerlinStory.STEPS[berlin_index] if berlin_index < BerlinStory.STEPS.size() else {}


func berlin_finished() -> bool:
	return berlin_index >= BerlinStory.STEPS.size()


func berlin_done(step_id: String) -> bool:
	var i := BerlinStory.index_of(step_id)
	return i >= 0 and i < berlin_index


## L'étape de Berlin en cours est faite (avec les étoiles de son mini-jeu, s'il y en a un).
func finish_berlin_step(stars := 0) -> void:
	if berlin_finished():
		return
	if berlin_step().has("minigame"):
		berlin_scores[berlin_step()["id"]] = clampi(stars, 1, 3)
	berlin_index += 1
	save_game()
	berlin_changed.emit()


## Note de Berlin : [étoiles gagnées, étoiles possibles].
func berlin_rating() -> Array:
	var total := 0
	for id in berlin_scores:
		total += berlin_scores[id]
	return [total, BerlinStory.RATED.size() * 3]


## « Rejouer » Berlin : on repart de la sortie du métro (la bande reste).
func reset_berlin() -> void:
	berlin_index = 0
	berlin_scores = {}
	berlin_position = null
	club_position = null
	save_game(false)
	berlin_changed.emit()
