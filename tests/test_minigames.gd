extends SceneTree
## Joue chaque mini-jeu avec des stratégies simples et vérifie les étoiles obtenues.
## Lancement : godot --headless --path . -s tests/test_minigames.gd

# Chargés au lancement (et non en preload) : ils utilisent les autoloads Game et Sfx,
# qui n'existent pas encore quand ce script est compilé.
var Dosage: GDScript
var Basting: GDScript
var Cooking: GDScript
var _errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.get_node("Game").save_path = "user://test_save.json"
	Dosage = load("res://scripts/minigames/dosage.gd")
	Basting = load("res://scripts/minigames/basting.gd")
	Cooking = load("res://scripts/minigames/cooking.gd")
	_check(Dosage != null and Basting != null and Cooking != null, "mini-jeux chargés")
	if _errors > 0:
		quit(1)
		return
	_test_dosage()
	_test_basting()
	_test_cooking()
	print("Test mini-jeux : %s" % ("OK" if _errors == 0 else "%d erreur(s)" % _errors))
	quit(1 if _errors > 0 else 0)


func _open(script: GDScript) -> Control:
	var game: Control = script.new()
	root.add_child(game)
	game.set_process(false)  # le test fait avancer le temps lui-même
	return game


func _test_dosage() -> void:
	_check(Dosage.spoon_points(0.95) == 2 and Dosage.spoon_points(0.8) == 1, "dosage : parfait / juste")
	_check(Dosage.spoon_points(0.4) == 0 and Dosage.spoon_points(1.19) == 0, "dosage : pas assez / déborde")
	# Chaque cuillère arrêtée à ras bord : 3 étoiles.
	var game := _open(Dosage)
	_check(game.spoons.size() == 10, "dosage : 10 cuillerées (2+2+2+1+1+1+1)")
	while not game.finished:
		game._pause = 0.0
		game.fill = 0.97
		game.stop_spoon()
	_check(game.stars == 3 and game.perfects == 10, "dosage parfait : %d étoiles" % game.stars)
	game.free()
	# On ne touche jamais : tout déborde, 1 étoile.
	game = _open(Dosage)
	for i in 400:
		game._process(0.05)
	_check(game.finished and game.stars == 1, "dosage sans toucher : %d étoile(s)" % game.stars)
	game.free()


func _test_basting() -> void:
	var game := _open(Basting)
	var origin: Vector2 = game.pig_origin()
	for y in range(0, 12, 2):  # quelques allers-retours sur tout le cochon
		for x in range(0, 24):
			game.paint_at(origin + (Vector2(x, y) + Vector2(0.5, 0.5)) * Basting.ZOOM)
	game._process(0.1)
	_check(game.finished and game.stars == 3, "badigeon complet : %d %%, %d étoiles" % [roundi(game.coverage() * 100), game.stars])
	game.free()
	game = _open(Basting)
	game._process(Basting.DURATION + 0.1)
	_check(game.finished and game.stars == 1, "badigeon sans toucher : %d étoile(s)" % game.stars)
	game.free()


func _test_cooking() -> void:
	# Cuisinier attentif : tourne toutes les 2 s, remet une bûche quand le feu baisse, sert quand c'est doré.
	var game := _open(Cooking)
	var t := 0.0
	while not game.finished and t < 120.0:
		game.simulate(0.1)
		t += 0.1
		if game.exposure >= 2.0:
			game.turn()
		if game.heat < 0.45:
			game.add_log()
		if game.sides[0] >= 0.72 and game.sides[1] >= 0.72:
			game.serve()
	_check(game.finished and game.stars == 3, "cuisson attentive : %d étoiles en %.0f s, %d tours" % [game.stars, t, game.turns])
	game.free()
	# Ne tourne jamais : une face carbonise, 1 étoile.
	game = _open(Cooking)
	t = 0.0
	while not game.finished and t < 120.0:
		game.simulate(0.1)
		t += 0.1
		if game.heat < 0.45:
			game.add_log()
	_check(game.finished and game.stars == 1, "cuisson sans tourner : %d étoile(s) après %.0f s" % [game.stars, t])
	game.free()
	# Sert tout de suite : pas cuit, 1 étoile.
	game = _open(Cooking)
	game.serve()
	_check(game.stars == 1, "cuisson servie crue : %d étoile(s)" % game.stars)
	game.free()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		printerr("ÉCHEC : ", what)
	else:
		print("  ok : ", what)
