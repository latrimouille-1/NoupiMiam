extends SceneTree
## Menu des niveaux et toute la nuit de Berlin : la rue (accordéon, graffiti, videur), le club (danse, platines),
## l'invasion, le vestiaire et le combat contre les vampires, gagné puis perdu.
## Lancement : godot --headless --path . -s tests/test_berlin.gd

var _errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game: Node = root.get_node("Game")
	game.save_path = "user://test_save.json"
	root.get_node("Game").difficulty = "normal"  # les réglages testés sont ceux du niveau « Normal »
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
	await _skip(berlin)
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
	_check(berlin.objective.text.begins_with("Étape 1/7"), "l'objectif donne l'étape 1/7 (%s)" % berlin.objective.text)
	_check(berlin._music.playing, "on entend la techno du club")
	# Le videur, avant d'être prête : « Heute nicht. »
	player.global_position = berlin.BOUNCER_POS + Vector2(30, 6)
	await physics_frame
	player.global_position = berlin.BOUNCER_POS + Vector2(8, 6)
	for i in 5: await physics_frame
	_check(berlin._dialogue.visible and String(berlin._dialogue.lines[1][1]).contains("Heute nicht"), "le videur refuse l'entrée")
	await _skip(berlin)
	player.global_position = berlin.BOUNCER_POS + Vector2(40, 30)
	for i in 3: await physics_frame
	player.global_position = berlin.BOUNCER_POS + Vector2(8, 6)
	for i in 3: await physics_frame
	_check(not berlin._dialogue.visible and berlin.get_children().any(func(c): return c is Label and c.text == "Heute nicht."),
			"pendant l'attente, il répond juste « Heute nicht. »")
	var front: Node2D = berlin._clubbers[0]
	berlin._bouncer_timers(berlin.REFUSE_EVERY + 0.1)
	_check(not front in berlin._clubbers and berlin._clubbers.size() == berlin.QUEUE.size(),
			"le videur refoule le premier de la file, un autre arrive")
	# La porte reste fermée tant que le videur n'est pas convaincu.
	player.global_position = berlin.DOOR_IN
	for i in 5: await physics_frame
	player.global_position = berlin.START
	for i in 3: await physics_frame
	_check(current_scene == berlin, "la porte du club est fermée au début")
	# La rue : accordéon, graffiti, videur.
	for id in ["busker", "graffiti", "bouncer"]:
		player.global_position = berlin.spots[berlin.Story.STEPS[game.berlin_index]["spot"]] + Vector2(160, 0)
		for i in 3: await physics_frame
		_check(not berlin.action_button.visible, "%s : pas de bouton loin du lieu" % id)
		await _play_step(berlin, id, 3)
	_check(game.berlin_scores == {"busker": 3, "graffiti": 3, "bouncer": 3}, "la rue : trois mini-jeux notés (%s)" % [game.berlin_scores])
	_check(game.berlin_step()["id"] == "dance" and berlin.objective.text.begins_with("Étape 4/7"), "ensuite : danser au club")
	_check(menu_status() == "étape 4/7", "le menu montre l'étape de Berlin")
	# On entre au club.
	berlin.enter_club()
	for i in 10: await process_frame
	var club := current_scene
	_check(club.name == "Club" and game.current_stage == "club", "on entre au club")
	_check(club.followers.size() == 3 and not club.invaded(), "la bande entre aussi, la fête bat son plein")
	await create_timer(0.3).timeout
	await _skip(club)
	_check(game.club_position != null, "le club est sauvegardé après l'arrivée")
	await _play_step(club, "dance", 2)
	await _play_step(club, "dj", 3)
	await create_timer(1.2).timeout  # Thibo tombe du plafond, puis il parle
	await _skip(club)
	_check(club.invaded() and club._dj.texture == club.CLUBBERS_VAMP, "après les platines : l'invasion, le DJ est mordu")
	_check(club.objective.text.begins_with("Étape 6/7"), "objectif : le vestiaire")
	# On ne s'enfuit pas pendant l'invasion.
	club._leave()
	await process_frame
	_check(current_scene == club, "on ne quitte pas le club pendant l'invasion")
	await _play_step(club, "cloakroom", 3)
	_check(club.player.outfit == club.HUNTER, "elle porte la tenue de chasseuse de vampires")
	_check(club.battle != null and game.berlin_step()["id"] == "fight", "le combat commence")
	await _skip(club)
	# Le combat : un robot soigne les fêtards et frappe les méchants.
	var phases: Array = []
	club.battle.phase_changed.connect(func(p): phases.append(p))
	var won := [false]
	club.battle.won.connect(func(): won[0] = true)
	var shield := [false]
	var battle: Node2D = club.battle
	for frame in 6000:
		if won[0]:
			break
		if club._dialogue.visible:
			club._dialogue.advance()
		elif not battle.paused:
			_bot(club, battle, shield)
		await process_frame
	_check(phases == ["alex", "nouknouk", "nouknouk_down"], "les phases : Alex der Apotheker, sa femme Nouknouk, puis elle tombe (%s)" % [phases])
	_check(shield[0], "Alex est protégé tant que Nouknouk est là")
	_check(won[0] and battle.saved_count() == club.dancers.size(), "combat gagné, tous les fêtards guéris")
	await _skip(club)
	await create_timer(1.6).timeout
	_check(game.berlin_finished() and club._end_panel != null and is_instance_valid(club._end_panel), "fin de Berlin : le tableau des étoiles")
	_check(game.berlin_rating() == [17, 18], "Berlin noté sur 18 (%s)" % [game.berlin_rating()])
	_check(not club.invaded() and club._music.pitch_scale > 0.95, "la fête reprend")
	_check(menu_status() == "fini, 17/18 étoiles", "le menu montre la note de Berlin")
	# Sauvegarde : le club reprend où on en était.
	game.save_game()
	game.load_game()
	_check(game.berlin_finished() and game.berlin_scores.size() == 6 and game.club_position != null, "Berlin terminé rechargé")
	# Le combat perdu : tous les fêtards mordus.
	game.berlin_index = game.BerlinStory.index_of("fight")
	game.save_game()
	club._on_menu()
	for i in 5: await process_frame
	current_scene.open("berlin")
	for i in 10: await process_frame
	club = current_scene
	_check(club.name == "Club" and club.battle != null and club.player.outfit == club.HUNTER,
			"depuis le menu, on reprend le combat au club, en tenue")
	await _skip(club)
	for c in club.battle.clubbers:
		club.battle.turn(c, "pill")
	for i in 5: await process_frame
	_check(club.battle.over and club.get_node("UI").get_children().any(func(c): return c.get_script() == club.GameOver),
			"tous mordus : NUIT ÉTERNELLE")
	# « Rejouer Berlin » : retour à la sortie du métro.
	var screen: Node = club.get_node("UI").get_children().filter(func(c): return c.get_script() == club.GameOver)[0]
	screen.restart.emit()
	for i in 10: await process_frame
	_check(current_scene.name == "Berlin" and game.berlin_index == 0 and game.berlin_scores.is_empty()
			and game.crew_barbu, "« Rejouer Berlin » repart de la rue, la bande reste")
	current_scene._on_menu()
	for i in 5: await process_frame
	_check(current_scene.name == "Menu", "retour au menu")
	game.reset()
	game.reset_berlin()
	game.crew_plushies = {}
	game.crew_barbu = false
	game.save_game(false)
	print("Test Berlin : %s" % ("OK" if _errors == 0 else "%d erreur(s)" % _errors))
	quit(1 if _errors > 0 else 0)


func menu_status() -> String:
	return load("res://scripts/menu.gd").status("berlin")


## Fait défiler les dialogues en cours.
func _skip(stage: Node) -> void:
	for i in 200:
		if not stage._dialogue.visible:
			await create_timer(0.1).timeout
			if not stage._dialogue.visible:
				return
		stage._dialogue.advance()
		await create_timer(0.02).timeout


## Va au lieu de l'étape, touche le bouton d'action, et réussit le mini-jeu avec ces étoiles.
func _play_step(stage: Node, id: String, stars: int) -> void:
	_check(game_step() == id, "étape attendue : %s (%s)" % [id, game_step()])
	stage.player.global_position = stage.spots[stage.Story.STEPS[stage.Story.index_of(id)]["spot"]]
	for i in 3: await physics_frame
	await process_frame
	_check(stage.action_button.visible, "%s : le bouton d'action apparaît sur place (%s)" % [id, stage.action_button.text])
	stage.action_button.pressed.emit()
	await _skip(stage)
	_check(stage._minigame != null, "%s : le mini-jeu s'ouvre" % id)
	if stage._minigame == null:
		return
	stage._minigame.done.emit(stars)
	await _skip(stage)
	_check(stage.Story.index_of(game_step()) > stage.Story.index_of(id), "%s : étape suivante" % id)


func game_step() -> String:
	return root.get_node("Game").berlin_step().get("id", "fin")


## Le robot du combat : un fêtard mordu à soigner d'abord, sinon le méchant qu'on peut frapper.
func _bot(club: Node, battle: Node2D, shield: Array) -> void:
	var target: Node2D = null
	for c in battle.clubbers:
		if c["vamp"]:
			target = c["node"]
			break
	if target == null:
		for id in ["thibo", "nouknouk", "alex"]:
			if battle.alive(id):
				target = battle.villains[id]["node"]
				break
	if target == null:
		return
	if battle.alive("nouknouk") and battle.alive("alex") and not shield[0]:
		var hp: int = battle.villains["alex"]["hp"]
		club.player.global_position = battle.villains["alex"]["node"].position + Vector2(-10, 0)
		battle._slash_cd = 0.0
		battle.stunned = 0.0
		battle.slash()
		shield[0] = battle.villains["alex"]["hp"] == hp
		return
	club.player.global_position = target.position + Vector2(-10, 0)
	battle.slash()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		printerr("ÉCHEC : ", what)
	else:
		print("  ok : ", what)
