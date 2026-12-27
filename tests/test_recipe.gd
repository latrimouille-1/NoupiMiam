extends SceneTree
## Joue toute la recette sans interface, pour vérifier qu'aucune étape ne bloque.
## Lancement : godot --headless --path . -s tests/test_recipe.gd

const Recipe := preload("res://scripts/recipe.gd")

var _errors := 0


func _initialize() -> void:
	var game: Node = root.get_node("Game")
	game.save_path = "user://test_save.json"  # ne pas écraser la vraie partie
	root.get_node("Game").difficulty = "normal"  # les réglages testés sont ceux du niveau « Normal »
	game.reset()
	_check(not game.can_act("camp"), "pas d'action avant d'avoir les objets")
	_check(game.step_count() == Recipe.STEPS.size() - 1, "sans l'œuf d'or, l'étape cachée n'est pas comptée")
	_play(game, false)
	_check(game.is_finished(), "recette terminée")
	_check(not game.is_done("couver"), "sans l'œuf d'or, l'étape cachée n'est pas faite (pas d'œuf au feu)")
	_check(game.tokens == 6, "méchoui parfait : 6 jetons pour la pince (%d)" % game.tokens)
	var rating: Array = game.rating()
	_check(rating[0] == 30 and rating[1] == 30 and rating[2] == "Digne d'un grand chef !", "note parfaite : %s" % [rating])
	_check(game.rating_title(7, 9) == "Délicieux !" and game.rating_title(3, 9) == "Correct", "appréciations")
	for sound in ["pickup", "deliver", "clink", "oops", "step_done", "finish", "oink", "squeal", "crackle", "sizzle",
			"step_grass_1", "step_grass_2", "step_grass_3", "oink_2", "oink_3", "snort", "oink_panic"]:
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
	_check(game.tokens == 0 and game.arrows == 0 and game.plushies.is_empty() and game.pops.is_empty(),
			"remise à zéro : plus de jetons, de flèches, de peluches ni de pièces de l'arc")
	# Pièces de l'arc : elles jaillissent des objets prévus (« pops »), et se ramassent.
	game.add_item("branche", 2)
	_check(game.pops.size() == 1 and game.pops[0]["item"] == "bois_arc" and game.pops[0]["cell"] == [3, 9],
			"le bois d'if jaillit de la 3e branche : %s" % [game.pops])
	game.add_item("branche", 1)
	_check(game.pops.size() == 1, "rien ne jaillit des autres branches")
	game.pick_pop(game.pops[0]["id"])
	_check(game.pops.is_empty() and game.has_item("bois_arc"), "bois d'if ramassé")
	var popping := 0
	var bundles := 0
	for s in Recipe.STEPS:
		for i in s.get("pops", {}):
			popping += 1
			_check(i < s["spawns"].size(), "%s : la pièce jaillit d'un objet qui existe" % s["id"])
			if s["pops"][i] == "fleches":
				bundles += 1
	var arc_step: Dictionary = Recipe.STEPS[Recipe.STEPS.find(Recipe.STEPS.filter(func(s): return s["id"] == "arc")[0])]
	_check(bundles == arc_step["needs"]["fleches"], "autant de paquets de flèches à trouver que l'arc en demande")
	# Partie commencée avant l'arrivée de l'arc : les pièces manquantes apparaissent près du feu.
	game.reset()
	while game.step()["id"] != "arc":
		game.step_index += 1
	game.inventory.clear()
	game.add_item("fleches")
	_check(game.ensure_gear() == 6 and game.ensure_gear() == 0, "pièces manquantes ajoutées une seule fois (%d)" % game.pops.size())
	game.reset()
	_check(not game.scores.has("peluches") and game.rating()[1] == 30, "la pince n'est pas notée")
	# Avec l'œuf d'or : l'étape cachée « couver » se joue, avant le combat.
	game.reset()
	_play(game, true)
	_check(game.is_finished() and game.golden_egg and not game.has_item("oeuf_or") and game.is_done("couver"),
			"recette avec l'œuf d'or terminée, l'œuf couvé")
	game.reset()
	_check(not game.golden_egg and not game.barbu, "remise à zéro : plus d'œuf d'or")
	print("Test recette : %s" % ("OK" if _errors == 0 else "%d erreur(s)" % _errors))
	quit(1 if _errors > 0 else 0)


## Joue toute la recette ; with_egg : l'œuf d'or est attrapé à la pince.
func _play(game: Node, with_egg: bool) -> void:
	for step in Recipe.STEPS:
		if step.has("requires") and not with_egg:
			_check(game.step()["id"] != step["id"], "%s : étape cachée sautée" % step["id"])
			continue
		_check(game.step()["id"] == step["id"], "étape attendue : %s" % step["id"])
		if step["id"] == "peluches":
			_check(game.tokens == 6, "jetons reçus en arrivant à la pince : %d" % game.tokens)
			var claw_index: int = Recipe.STEPS.find(step)
			_check(Recipe.STEPS[claw_index + 1]["id"] == "couver" and Recipe.STEPS[claw_index + 2]["id"] == "defense"
					and Recipe.STEPS[claw_index + 3]["id"] == "deguster",
					"la pince, (l'œuf d'or à couver), puis la défense du repas, puis on mange")
			if with_egg:
				game.catch_golden_egg()  # attrapé à la pince : il est dans le sac
				_check(game.has_item("oeuf_or") and game.step_count() == Recipe.STEPS.size(), "œuf d'or : l'étape cachée apparaît")
		elif not game.is_done("table"):
			_check(game.tokens == 0, "%s : pas encore de jetons" % step["id"])
		var other := "chef" if step["station"] == "camp" else "camp"
		for item in step.get("needs", {}):
			for i in step["needs"][item] - game.inventory.count(item):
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
		if step.get("battle", false):
			_check(not game.can_act(step["station"]), "%s : pas de bouton d'action pendant le combat" % step["id"])
			_check(game.arrows == 15, "carquois plein pour le combat : %d flèches" % game.arrows)
			game.win_battle()
		for i in step.get("gestures", 0):
			_check(game.can_act(step["station"]), "%s : geste %d possible" % [step["id"], i + 1])
			game.act()
		_check(game.is_done(step["id"]), "%s : étape terminée" % step["id"])
		var expected: Array = ["oeuf_or"] if with_egg and step["id"] == "peluches" else []
		_check(game.inventory == expected, "%s : sac vide après l'étape (sauf l'œuf d'or à couver)" % step["id"])


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		printerr("ÉCHEC : ", what)
