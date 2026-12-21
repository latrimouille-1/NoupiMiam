extends SceneTree
## Menu des niveaux et Berlin : la bande suit l'héroïne, le videur parle, la sauvegarde garde les deux niveaux.
## Lancement : godot --headless --path . -s tests/test_berlin.gd

var _errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game: Node = root.get_node("Game")
	game.save_path = "user://test_save.json"
	game.reset()
	_check(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/menu.tscn", "le jeu s'ouvre sur le menu")
	# La bande : rien tant que le méchoui n'est pas fini, puis les peluches et le Barbu de la partie.
	_check(game.crew_plushies.is_empty() and not game.crew_barbu, "pas de bande au départ")
	game.plushies = {"panda": 2, "pyjama": 1}
	game.barbu = true
	game.golden_egg = true
	while not game.is_finished():
		game.step_index += 1
	game.step_index -= 1
	game.gestures = game.gestures_needed()
	game._check_complete()
	_check(game.is_finished() and game.crew_plushies == {"panda": 2, "pyjama": 1} and game.crew_barbu,
			"méchoui fini : la bande part à Berlin (%s)" % [game.crew_plushies])
	game.reset()
	_check(game.crew_plushies == {"panda": 2, "pyjama": 1} and game.crew_barbu, "« Rejouer » le pré ne renvoie pas la bande")

	# Le menu : deux niveaux, chacun avec son état.
	change_scene_to_file("res://scenes/menu.tscn")
	for i in 5: await process_frame
	var menu := current_scene
	_check(menu.cards.size() == 2, "deux niveaux au menu")
	_check(menu.status("meadow") == "nouvelle partie" and menu.status("berlin") == "nouveau !", "états des niveaux au menu")
	menu.cards[1].pressed.emit()
	for i in 10: await process_frame
	var berlin := current_scene
	_check(berlin.name == "Berlin" and game.current_stage == "berlin", "la carte Berlin ouvre Berlin")
	_check(berlin.followers.size() == 3, "le Barbu et deux peluches suivent l'héroïne (%d)" % berlin.followers.size())
	await create_timer(0.3).timeout
	_check(berlin._dialogue.visible, "première visite : l'arrivée à Berlin est racontée")
	for i in 100:
		if not berlin._dialogue.visible:
			break
		berlin._dialogue.advance()
		await create_timer(0.05).timeout
	_check(not berlin._dialogue.visible and game.berlin_position != null, "après l'arrivée, Berlin est sauvegardé")
	# On marche vers la droite : la bande suit, à la file.
	var player: Node2D = berlin.player
	var start: Vector2 = player.global_position
	for i in 90:
		berlin._joystick.move_to(berlin._joystick.center() + Vector2(Joystick.RADIUS, 0))
		await physics_frame
	berlin._joystick.release()
	await create_timer(0.5).timeout
	_check(player.global_position.x > start.x + 40, "elle marche dans Berlin")
	var first: Node2D = berlin.followers[0]
	_check(first.position.x < player.global_position.x - 6 and first.position.distance_to(player.global_position) < 24,
			"le premier compagnon la suit de près (%s / %s)" % [first.position, player.global_position])
	_check(berlin.followers[2].position.x < berlin.followers[1].position.x, "les compagnons marchent à la file")
	# Sauvegarde : la position de Berlin ne touche pas celle du pré.
	game.player_position = Vector2(100, 100)
	game.save_game()
	_check(game.berlin_position.distance_to(player.global_position) < 1.0 and game.player_position == Vector2(100, 100),
			"Berlin et le pré gardent chacun la position de l'héroïne")
	game.load_game()
	_check(game.berlin_position != null and game.crew_barbu and game.crew_plushies.has("panda"), "Berlin et la bande rechargés")
	# Le videur : « Pas ce soir. »
	player.global_position = berlin.BOUNCER_POS + Vector2(30, 6)
	await physics_frame
	player.global_position = berlin.BOUNCER_POS + Vector2(8, 6)
	for i in 5: await physics_frame
	_check(berlin._dialogue.visible and String(berlin._dialogue.lines[1][1]).contains("Heute nicht"), "le videur refuse l'entrée")
	_check(berlin._music.playing, "on entend la techno du club")
	_check(berlin.objective.text == berlin.OBJECTIVE_GO, "avant : l'objectif dit d'aller voir le videur")
	for i in 100:
		if not berlin._dialogue.visible:
			break
		berlin._dialogue.advance()
		await create_timer(0.05).timeout
	_check(game.berlin_bouncer_met and berlin.objective.text == berlin.OBJECTIVE_END, "après : l'objectif dit que Berlin s'arrête là pour l'instant")
	# Il ne refait pas son discours tout de suite : juste « Heute nicht. »
	player.global_position = berlin.BOUNCER_POS + Vector2(40, 30)
	for i in 3: await physics_frame
	player.global_position = berlin.BOUNCER_POS + Vector2(8, 6)
	for i in 3: await physics_frame
	_check(not berlin._dialogue.visible and berlin.get_children().any(func(c): return c is Label and c.text == "Heute nicht."),
			"pendant l'attente, il répond juste « Heute nicht. »")
	# Toutes les quelques secondes, il refoule le premier de la file ; la file reste pleine.
	var front: Node2D = berlin._clubbers[0]
	berlin._bouncer_timers(berlin.REFUSE_EVERY + 0.1)
	_check(not front in berlin._clubbers and berlin._clubbers.size() == berlin.QUEUE.size(),
			"le videur refoule le premier de la file, un autre arrive")
	# Retour au menu.
	berlin._on_menu()
	for i in 5: await process_frame
	_check(current_scene.name == "Menu" and current_scene.status("berlin") == "en construction", "retour au menu")
	game.reset()
	game.crew_plushies = {}
	game.crew_barbu = false
	game.berlin_position = null
	game.berlin_bouncer_met = false
	game.save_game(false)
	print("Test Berlin : %s" % ("OK" if _errors == 0 else "%d erreur(s)" % _errors))
	quit(1 if _errors > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		printerr("ÉCHEC : ", what)
	else:
		print("  ok : ", what)
