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
	var rating: Array = game.rating()
	_check(rating[0] == 24 and rating[1] == 24 and rating[2] == "Digne d'un grand chef !", "note parfaite : %s" % [rating])
	_check(game.rating_title(7, 9) == "Délicieux !" and game.rating_title(3, 9) == "Correct", "appréciations")
	for sound in ["pickup", "deliver", "clink", "oops", "step_done", "finish", "oink", "squeal", "crackle", "sizzle",
			"step_grass_1", "step_grass_2", "step_grass_3"]:
		_check(ResourceLoader.exists("res://assets/sounds/%s.wav" % sound), "son trouvé : %s" % sound)
	game.reset()
	_check(game.step_index == 0 and not game.is_done("broche"), "remise à zéro")
	print("Test recette : %s" % ("OK" if _errors == 0 else "%d erreur(s)" % _errors))
	quit(1 if _errors > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		printerr("ÉCHEC : ", what)
