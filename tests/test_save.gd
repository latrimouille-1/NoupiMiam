extends SceneTree
## Vérifie la sauvegarde : aller-retour, recette modifiée, objets déjà ramassés.
## Lancement : godot --headless --path . -s tests/test_save.gd

const Recipe := preload("res://scripts/recipe.gd")
const TEST_SAVE := "user://test_save.json"

var _errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game: Node = root.get_node("Game")
	game.save_path = TEST_SAVE
	root.get_node("Game").difficulty = "normal"  # les réglages testés sont ceux du niveau « Normal »
	game.reset()

	# Étape 1 en cours : branches 0 et 1 ramassées (une déposée), tige (objet 6) portée.
	game.add_item("branche", 0)
	game.deliver("camp")
	game.add_item("branche", 1)
	game.add_item("tige", 6)
	game.player_position = Vector2(300, 200)
	game.scores = {"marinade": 2}
	game.save_game(false)

	game.inventory.clear()
	game.step_index = 4
	game.picked.clear()
	_check(game.load_game(), "la sauvegarde se recharge")
	_check(game.step()["id"] == "broche", "étape retrouvée")
	_check(game.inventory == (["branche", "tige"] as Array[String]), "sac retrouvé : %s" % [game.inventory])
	_check(game.delivered == {"branche": 1}, "objets déposés retrouvés : %s" % [game.delivered])
	_check(game.picked == ([0, 1, 6] as Array[int]), "objets ramassés retrouvés : %s" % [game.picked])
	_check(game.player_position == Vector2(300, 200), "position du joueur retrouvée")
	_check(game.scores == {"marinade": 2}, "étoiles des mini-jeux retrouvées : %s" % [game.scores])

	# Le pré ne fait réapparaître que les objets pas encore ramassés.
	change_scene_to_file("res://scenes/main.tscn")
	for i in 5:
		await physics_frame
	var main := current_scene
	var items := []
	for node in main.get_node("Entities").get_children():
		if node.get_script() and node.get_script().resource_path.ends_with("ingredient.gd"):
			items.append(node.spawn_index)
	items.sort()
	# -1 : le paquet de flèches qui a jailli de la 1re branche, pas encore ramassé.
	_check(items == [-1, 2, 3, 4, 5], "objets restants dans le pré (et la pièce d'arc jaillie) : %s" % [items])
	_check(main.get_node("Entities/Player").global_position == Vector2(300, 200), "joueur replacé")

	# Une sauvegarde d'une étape qui n'existe plus est ignorée.
	var file := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "step": "etape-supprimee"}))
	file = null
	_check(not game.load_game(), "sauvegarde d'une recette modifiée ignorée")

	# Partie terminée : on la retrouve terminée.
	game.step_index = Recipe.STEPS.size()
	game.save_game(false)
	game.step_index = 0
	_check(game.load_game() and game.is_finished(), "partie terminée retrouvée")

	# Jetons et peluches : sauvegardés ; « Rejouer » garde les peluches mais pas les jetons.
	game.tokens = 2
	game.plushies = {}
	game.add_plushie("panda")
	game.add_plushie("panda")
	game.add_plushie("pyjama")
	game.tokens = 0
	_check(game.load_game() and game.tokens == 2 and game.plushies == {"panda": 2, "pyjama": 1},
			"jetons et peluches retrouvés : %d, %s" % [game.tokens, game.plushies])
	_check(game.use_token() and game.tokens == 1, "un jeton utilisé")
	game.reset()
	_check(game.tokens == 0 and game.plushies.is_empty(), "« Rejouer » remet jetons et peluches à zéro")
	# Pièces de l'arc jaillies mais pas encore ramassées, et flèches.
	game.pops = [{"id": "feu:3", "item": "corde", "cell": [44, 15]}]
	game.arrows = 12
	game.save_game(false)
	game.pops = []
	game.arrows = 0
	_check(game.load_game() and game.pops.size() == 1 and game.pops[0]["item"] == "corde" and game.pops[0]["cell"] == [44, 15]
			and game.arrows == 12, "pièces de l'arc et flèches retrouvées : %s" % [game.pops])
	game.reset()
	# L'œuf d'or attrapé et le Barbu déjà né (pour « Réessayer le combat »).
	game.catch_golden_egg()
	game.hatch_barbu()
	game.golden_egg = false
	game.barbu = false
	_check(game.load_game() and game.golden_egg and game.barbu and game.has_item("oeuf_or"), "œuf d'or et Barbu retrouvés")
	game.reset()
	_check(not game.golden_egg and not game.barbu, "« Rejouer » : plus d'œuf d'or ni de Barbu")

	DirAccess.remove_absolute(TEST_SAVE)
	print("Test sauvegarde : %s" % ("OK" if _errors == 0 else "%d erreur(s)" % _errors))
	quit(1 if _errors > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		printerr("ÉCHEC : ", what)
