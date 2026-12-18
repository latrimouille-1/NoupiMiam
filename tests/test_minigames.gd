extends SceneTree
## Joue chaque mini-jeu avec des stratégies simples et vérifie les étoiles obtenues.
## Lancement : godot --headless --path . -s tests/test_minigames.gd

# Chargés au lancement (et non en preload) : ils utilisent les autoloads Game et Sfx,
# qui n'existent pas encore quand ce script est compilé.
var Dosage: GDScript
var Basting: GDScript
var Cooking: GDScript
var Tripods: GDScript
var Fire: GDScript
var Stuffing: GDScript
var Cutting: GDScript
var _errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.get_node("Game").save_path = "user://test_save.json"
	Dosage = load("res://scripts/minigames/dosage.gd")
	Basting = load("res://scripts/minigames/basting.gd")
	Cooking = load("res://scripts/minigames/cooking.gd")
	Tripods = load("res://scripts/minigames/tripods.gd")
	Fire = load("res://scripts/minigames/fire.gd")
	Stuffing = load("res://scripts/minigames/stuffing.gd")
	Cutting = load("res://scripts/minigames/cutting.gd")
	for script in [Dosage, Basting, Cooking, Tripods, Fire, Stuffing, Cutting]:
		_check(script != null and script.can_instantiate(), "mini-jeu chargé : %s" % (script.resource_path if script else "?"))
	# La scène principale (qui précharge tous les mini-jeux) doit se charger avec son script.
	var main_scene: PackedScene = load("res://scenes/main.tscn")
	var main := main_scene.instantiate() if main_scene else null
	_check(main != null and main.has_method("_open_minigame"), "scène principale chargée avec son script")
	if main:
		main.free()
	if _errors > 0:
		quit(1)
		return
	_test_dosage()
	_test_basting()
	_test_cooking()
	_test_tripods()
	_test_fire()
	_test_stuffing()
	_test_cutting()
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


func _test_tripods() -> void:
	_check(Tripods.hit_points(0.02) == 2 and Tripods.hit_points(0.1) == 1 and Tripods.hit_points(0.3) == 0, "trépieds : points")
	# Toujours en plein dans la zone : 3 étoiles.
	var game := _open(Tripods)
	while not game.finished:
		game._pause = 0.0
		game.marker = game.zone_center
		game.hit()
	_check(game.stars == 3 and game.hits.size() == 6, "trépieds parfaits : %d étoiles" % game.stars)
	game.free()
	# Toujours à côté : 1 étoile.
	game = _open(Tripods)
	while not game.finished:
		game._pause = 0.0
		game.marker = 0.0 if game.zone_center > 0.5 else 1.0
		game.hit()
	_check(game.stars == 1, "trépieds ratés : %d étoile(s)" % game.stars)
	game.free()
	# Le curseur fait bien des allers-retours sans sortir de la barre.
	game = _open(Tripods)
	var inside := true
	for i in 300:
		game.simulate(0.05)
		inside = inside and game.marker >= 0.0 and game.marker <= 1.0
	_check(inside, "trépieds : le curseur reste sur la barre")
	game.free()


func _test_fire() -> void:
	# Frotte vite (4 allers-retours par seconde), puis souffle pour garder la flamme dans la zone.
	var game := _open(Fire)
	var t := 0.0
	var dir := 1.0
	while game.phase == Fire.Phase.STRIKE and t < 30.0:
		game.rub(25.0 * dir)
		dir = -dir
		game.simulate(0.125)
		t += 0.125
	_check(game.phase == Fire.Phase.BLOW, "feu : la braise prend après %.1f s de frottement" % t)
	while not game.finished and t < 60.0:
		game.blowing = game.flame < 0.6
		game.simulate(0.05)
		t += 0.05
	_check(game.finished and game.stars == 3, "feu rapide et régulier : %d étoiles en %.1f s" % [game.stars, t])
	game.free()
	# Frotte lentement (un aller-retour par seconde, la jauge redescend entre deux) : moins d'étoiles.
	game = _open(Fire)
	t = 0.0
	while game.phase == Fire.Phase.STRIKE and t < 60.0:
		game.rub(25.0 * dir)
		dir = -dir
		game.simulate(1.0)
		t += 1.0
	while not game.finished and t < 120.0:
		game.blowing = game.flame < 0.6
		game.simulate(0.05)
		t += 0.05
	_check(game.finished and game.stars < 3, "feu lent : %d étoile(s) en %.0f s" % [game.stars, t])
	game.free()
	# Des petits gestes trop courts ne font pas d'étincelles.
	game = _open(Fire)
	for i in 40:
		game.rub(5.0 * (1.0 if i % 2 == 0 else -1.0))
	_check(game.charge == 0.0, "feu : les gestes trop courts ne comptent pas")
	game.free()


func _test_stuffing() -> void:
	# Bonne mémoire : on attend la fin de la démonstration, puis on suit la recette.
	var game := _open(Stuffing)
	var guard := 0
	while not game.finished and guard < 2000:
		guard += 1
		if game.showing:
			game.simulate(0.1)
		else:
			game.pick(game.sequence[game.progress])
	_check(game.finished and game.stars == 3 and game.errors == 0, "farce sans erreur : %d étoiles" % game.stars)
	game.free()
	# On ne peut pas toucher pendant que le chef montre la recette.
	game = _open(Stuffing)
	var before: int = game.progress
	game.pick(game.sequence[0])
	_check(game.progress == before and game.errors == 0, "farce : pas de clic pendant la démonstration")
	# Une erreur avant chaque bon ingrédient : 1 étoile.
	guard = 0
	while not game.finished and guard < 2000:
		guard += 1
		if game.showing:
			game.simulate(0.1)
		else:
			var wrong := "pain" if game.sequence[game.progress] != "pain" else "pomme"
			game.pick(wrong)
			game.pick(game.sequence[game.progress])
	_check(game.finished and game.stars == 1 and game.errors == 12, "farce avec erreurs : %d étoile(s), %d erreurs" % [game.stars, game.errors])
	game.free()


func _test_cutting() -> void:
	# Traits bien droits sur chaque ligne : 3 étoiles.
	var game := _open(Cutting)
	var rect: Rect2 = game.pig_rect()
	for i in Cutting.LINES.size():
		var x: float = game.line_x(i)
		_check(game.cut_stroke(PackedVector2Array([Vector2(x + 1, rect.position.y - 5), Vector2(x, rect.get_center().y),
				Vector2(x - 1, rect.end.y + 5)])) == i, "découpe : trait %d accepté" % i)
	_check(game.finished and game.stars == 3, "découpe parfaite : %d étoiles" % game.stars)
	game.free()
	# Trait trop court ou trop loin des lignes : refusé.
	game = _open(Cutting)
	rect = game.pig_rect()
	var x0: float = game.line_x(0)
	_check(game.cut_stroke(PackedVector2Array([Vector2(x0, rect.position.y), Vector2(x0, rect.position.y + 10)])) == -1,
			"découpe : trait trop court refusé")
	_check(game.cut_stroke(PackedVector2Array([Vector2(rect.position.x - 60, rect.position.y), Vector2(rect.position.x - 60, rect.end.y)])) == -1,
			"découpe : trait hors du cochon refusé")
	# Traits en zigzag : 1 étoile.
	for i in Cutting.LINES.size():
		var x: float = game.line_x(i)
		var zigzag := PackedVector2Array()
		for k in 9:
			zigzag.append(Vector2(x + (14.0 if k % 2 == 0 else -14.0), rect.position.y + k * rect.size.y / 8.0))
		game.cut_stroke(zigzag)
	_check(game.finished and game.stars == 1, "découpe en zigzag : %d étoile(s)" % game.stars)
	game.free()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		printerr("ÉCHEC : ", what)
	else:
		print("  ok : ", what)
