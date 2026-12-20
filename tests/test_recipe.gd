extends SceneTree
## Joue toute la recette sans interface, pour vérifier qu'aucune étape ne bloque.
## Lancement : godot --headless --path . -s tests/test_recipe.gd

const Recipe := preload("res://scripts/recipe.gd")

var _errors := 0


func _initialize() -> void:
	var game: Node = root.get_node("Game")
	game.save_path = "user://test_save.json"  # ne pas écraser la vraie partie
	game.reset()
	_check(not game.can_act("camp"), "pas d'action avant d'avoir les objets")
	for step in Recipe.STEPS:
		_check(game.step()["id"] == step["id"], "étape attendue : %s" % step["id"])
		if step["id"] == "peluches":
			_check(game.tokens == 6, "jetons reçus en arrivant à la pince : %d" % game.tokens)
			var claw_index: int = Recipe.STEPS.find(step)
			_check(Recipe.STEPS[claw_index + 1]["id"] == "deguster", "la pince juste avant de manger")
		elif not game.is_done("table"):
			_check(game.tokens == 0, "%s : pas encore de jetons" % step["id"])
		var other := "chef" if step["station"] == "camp" else "camp"
		for item in step.get("needs", {}):
			for i in step["needs"][item]:
				game.add_item(item)
			_check(Recipe.ITEMS.has(item), "objet connu : %s" % item)
		if step.has("sound"):
			_check(ResourceLoader.exists("res://assets/sounds/%s.wav" % step["sound"]), "son trouvé : %s" % step["sound"])
		for spawn in step.get("spawns", []):
			_check(Recipe.ITEMS.has(spawn[0]), "objet à faire apparaître connu : %s" % spawn[0])
		_check(game.deliver(other) == 0, "%s : rien ne se dépose à la mauvaise station" % step["id"])
		game.deliver(step["station"])
		if step.has("minigame"):
			_check(ResourceLoader.exists("res://scripts/minigames/%s.gd" % step["minigame"]), "mini-jeu trouvé : %s" % step["minigame"])
			_check(game.can_act(step["station"]), "%s : mini-jeu possible" % step["id"])
			game.finish_minigame(3)
		for i in step.get("gestures", 0):
			_check(game.can_act(step["station"]), "%s : geste %d possible" % [step["id"], i + 1])
			game.act()
		_check(game.is_done(step["id"]), "%s : étape terminée" % step["id"])
		_check(game.inventory.is_empty(), "%s : sac vide après l'étape" % step["id"])
	_check(game.is_finished(), "recette terminée")
	_check(game.tokens == 6, "méchoui parfait : 6 jetons pour la pince (%d)" % game.tokens)
	var rating: Array = game.rating()
	_check(rating[0] == 24 and rating[1] == 24 and rating[2] == "Digne d'un grand chef !", "note parfaite : %s" % [rating])
	_check(game.rating_title(7, 9) == "Délicieux !" and game.rating_title(3, 9) == "Correct", "appréciations")
	for sound in ["pickup", "deliver", "clink", "oops", "step_done", "finish", "oink", "squeal", "crackle", "sizzle",
			"step_grass_1", "step_grass_2", "step_grass_3"]:
		_check(ResourceLoader.exists("res://assets/sounds/%s.wav" % sound), "son trouvé : %s" % sound)
	# Ce qui est posé sur la table au fil de la recette.
	var idx := func(id: String) -> int:
		for i in Recipe.STEPS.size():
			if Recipe.STEPS[i]["id"] == id:
				return i
		return -1
	var on_table := func(id: String, delivered: Dictionary) -> Array:
		return Recipe.table_items(idx.call(id), delivered).map(func(e: Array) -> String: return e[1])
	_check(on_table.call("broche", {}) == [], "table : vide au début")
	_check(on_table.call("cochon", {"cochon": 1}) == ["cochon"], "table : le cochon apporté au chef")
	_check(on_table.call("marinade", {"sel": 1, "poivre": 1}) == ["cochon", "sel", "poivre"], "table : épices apportées une à une")
	_check(on_table.call("farce", {"tomate": 1}) == ["cochon", "marinade", "tomate"], "table : marinade préparée, épices parties")
	_check(on_table.call("fourrer", {}) == ["cochon", "marinade", "farce"], "table : farce préparée, ingrédients partis")
	_check(on_table.call("masser", {}) == ["marinade"], "table : cochon et farce partis au feu")
	_check(on_table.call("cuire", {}) == [], "table : marinade partie au feu")
	_check(Recipe.table_items(Recipe.STEPS.size(), {}) == [], "table : vide à la fin")
	for step in Recipe.STEPS:
		if step.has("product"):
			_check(Recipe.ITEMS.has(step["product"]), "préparation connue : %s" % step["product"])
		for item in step.get("uses", []):
			_check(Recipe.ITEMS.has(item), "objet utilisé connu : %s" % item)
	game.reset()
	_check(game.step_index == 0 and not game.is_done("broche"), "remise à zéro")
	_check(game.tokens == 0, "remise à zéro : plus de jetons")
	_check(not game.scores.has("peluches") and game.rating()[1] == 24, "la pince n'est pas notée")
	print("Test recette : %s" % ("OK" if _errors == 0 else "%d erreur(s)" % _errors))
	quit(1 if _errors > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		printerr("ÉCHEC : ", what)
