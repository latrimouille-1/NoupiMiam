extends SceneTree
## Les six mini-jeux musicaux de Berlin, joués par de petits robots : parfait, moyen, raté.
## Lancement : godot --headless --path . -s tests/test_berlin_minigames.gd

var _errors := 0
var Busker: GDScript
var Graffiti: GDScript
var Bouncer: GDScript
var Dance: GDScript
var Dj: GDScript
var Cloakroom: GDScript


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.get_node("Game").save_path = "user://test_save.json"
	root.get_node("Game").difficulty = "normal"  # les réglages testés sont ceux du niveau « Normal »
	Busker = load("res://scripts/minigames/busker.gd")
	Graffiti = load("res://scripts/minigames/graffiti.gd")
	Bouncer = load("res://scripts/minigames/bouncer.gd")
	Dance = load("res://scripts/minigames/dance.gd")
	Dj = load("res://scripts/minigames/dj.gd")
	Cloakroom = load("res://scripts/minigames/cloakroom.gd")
	for script in [Busker, Graffiti, Bouncer, Dance, Dj, Cloakroom]:
		_check(script != null and script.can_instantiate(), "mini-jeu chargé : %s" % (script.resource_path if script else "?"))
	if _errors > 0:
		quit(1)
		return
	_test_busker()
	_test_graffiti()
	_test_bouncer()
	_test_dance()
	_test_dj()
	_test_cloakroom()
	print("Test mini-jeux de Berlin : %s" % ("OK" if _errors == 0 else "%d erreur(s)" % _errors))
	quit(1 if _errors > 0 else 0)


func _open(script: GDScript) -> Control:
	var game: Control = script.new()
	root.add_child(game)
	game.set_process(false)
	return game


## L'accordéoniste : on écoute, puis on rejoue la mélodie (avec ou sans fausses notes).
func _play_busker(wrong_notes: int) -> Control:
	var game := _open(Busker)
	var wrong := wrong_notes
	var guard := 0
	while not game.finished and guard < 5000:
		guard += 1
		if game.state == "play":
			if wrong > 0:
				wrong -= 1
				game.press((game.melody[game.entered] + 1) % Busker.PADS)
			else:
				game.press(game.melody[game.entered])
		else:
			game.simulate(0.1)
	return game


func _test_busker() -> void:
	_check(Busker.stars_for(0) == 3 and Busker.stars_for(2) == 2 and Busker.stars_for(5) == 1, "accordéon : étoiles")
	var game := _play_busker(0)
	_check(game.finished and game.stars == 3 and game.round_index == Busker.ROUNDS.size(), "accordéon : sans fausse note, 3 étoiles")
	game.free()
	game = _play_busker(2)
	_check(game.finished and game.stars == 2 and game.mistakes == 2, "accordéon : 2 fausses notes, 2 étoiles")
	game.free()
	# Pendant qu'il joue, on ne peut pas taper.
	game = _open(Busker)
	game.press(0)
	_check(game.mistakes == 0 and game.entered == 0, "accordéon : on attend qu'il ait fini de jouer")
	game.free()


func _test_graffiti() -> void:
	_check(Graffiti.stars_for(24, 24) == 3 and Graffiti.stars_for(14, 24) == 2 and Graffiti.stars_for(5, 24) == 1, "graffiti : étoiles")
	var game := _open(Graffiti)
	game.simulate(0.0)
	_check(game.dots.size() == 12, "graffiti : 12 points pour le N")
	# Au rythme : chaque point pile au bon temps.
	var perfect := 0
	for i in game.dots.size():
		if game.tap(game.dots[i], game.dot_time(i) + 0.03) == 2:
			perfect += 1
	_check(perfect == game.dots.size(), "graffiti : chaque point pile (%d)" % perfect)
	_check(game.finished and game.stars == 3 and game.score() == 24, "graffiti : en rythme, 3 étoiles (%d)" % game.score())
	game.free()
	# Un peu en retard : « Bien » partout.
	game = _open(Graffiti)
	game.simulate(0.0)
	for i in game.dots.size():
		game.tap(game.dots[i], game.dot_time(i) + 0.2)
	_check(game.finished and game.stars == 2 and game.score() == 12, "graffiti : un peu en retard, 2 étoiles (%d)" % game.score())
	game.free()
	# On ne fait rien : tout est raté, 1 étoile.
	game = _open(Graffiti)
	var guard := 0
	while not game.finished and guard < 1000:
		guard += 1
		game.simulate(0.1)
	_check(game.finished and game.stars == 1 and game.score() == 0, "graffiti : sans rien faire, 1 étoile")
	game.free()
	# Trop tôt : on ignore le tap.
	game = _open(Graffiti)
	game.simulate(0.0)
	_check(game.tap(game.dots[0], 0.0) == -1 and game.results[0] == -1, "graffiti : un tap bien trop tôt ne compte pas")
	game.free()


func _test_bouncer() -> void:
	_check(Bouncer.stars_for(0) == 3 and Bouncer.stars_for(2) == 2 and Bouncer.stars_for(4) == 1, "videur : étoiles")
	var game := _open(Bouncer)
	for r in Bouncer.ROUNDS:
		_check(game.answers.size() == 3 and game.answers.has(r[1]), "videur : trois réponses dont la bonne (%s)" % r[0])
		game.choose(r[1])
	_check(game.finished and game.stars == 3, "videur : sans faute, 3 étoiles")
	game.free()
	game = _open(Bouncer)
	_check(not game.choose("Chemise hawaïenne") and game.index == 0 and game.errors == 1, "videur : une mauvaise réponse, on reste sur la question")
	game.choose("Céline Dion")
	for r in Bouncer.ROUNDS:
		game.choose(r[1])
	_check(game.finished and game.stars == 2, "videur : 2 erreurs, 2 étoiles")
	game.free()


func _test_dance() -> void:
	var game := _open(Dance)
	for i in Dance.CHART.size():
		game.hit(Dance.CHART[i][1], game.note_time(i) + 0.02)
	_check(game.finished and game.stars == 3 and game.score() == Dance.CHART.size() * 2, "danse : en rythme, 3 étoiles")
	game.free()
	# Une note sur deux.
	game = _open(Dance)
	for i in Dance.CHART.size():
		if i % 2 == 0:
			game.hit(Dance.CHART[i][1], game.note_time(i))
	var guard := 0
	while not game.finished and guard < 2000:
		guard += 1
		game.simulate(0.1)
	_check(game.finished and game.stars == 1, "danse : une note sur deux, 1 étoile (%d)" % game.score())
	game.free()
	# Un couloir sans note proche : rien ne se passe.
	game = _open(Dance)
	_check(game.hit(0, 0.0) == -1, "danse : toucher sans note ne compte pas")
	game.free()


func _test_dj() -> void:
	_check(Dj.stars_for(6) == 3 and Dj.stars_for(3) == 2 and Dj.stars_for(1) == 1, "DJ : étoiles")
	var game := _open(Dj)
	for i in Dj.RECORDS:
		var need: float = game.perfect_pitch()
		_check(absf(need) >= 0.04 and absf(need) <= 0.14, "DJ : le disque %d est décalé (%.2f)" % [i, need])
		game.set_pitch(need)
		_check(game.mix() < 0.01, "DJ : disque %d calé" % i)
	_check(game.finished and game.stars == 3, "DJ : trois disques calés, 3 étoiles")
	game.free()
	# Sans toucher au curseur : décalé à chaque fois.
	game = _open(Dj)
	for i in Dj.RECORDS:
		game.mix()
	_check(game.finished and game.stars == 1, "DJ : sans caler, 1 étoile")
	game.free()


func _test_cloakroom() -> void:
	_check(Cloakroom.stars_for(0, 8.0) == 3 and Cloakroom.stars_for(0, 15.0) == 2 and Cloakroom.stars_for(1, 10.0) == 2
			and Cloakroom.stars_for(3, 10.0) == 1, "vestiaire : étoiles")
	var game := _open(Cloakroom)
	_check(game.drop("bottes", game.zone_center("lunettes")) == "wrong" and game.errors == 1, "vestiaire : bottes sur les yeux, erreur")
	_check(game.drop("bottes", Vector2(2, 2)) == "off" and game.errors == 1, "vestiaire : lâchée à côté, sans erreur")
	_check(game.drop("sabre", game.zone_center("sabre")) == "early" and not game.placed.has("sabre") and game.errors == 1,
			"vestiaire : pas de sabre dans le dos avant d'être changée")
	for item in Cloakroom.ITEMS:
		_check(game.drop(item, game.zone_center(item)) == "placed", "vestiaire : %s en place" % item)
	_check(game.finished and game.stars == 2, "vestiaire : une erreur, 2 étoiles")
	game.free()
	game = _open(Cloakroom)
	for item in Cloakroom.ITEMS:
		game.drop(item, game.zone_center(item))
	_check(game.finished and game.stars == 3, "vestiaire : vite et sans faute, 3 étoiles")
	game.free()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		printerr("ÉCHEC : ", what)
	else:
		print("  ok : ", what)
