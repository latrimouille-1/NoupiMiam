extends SceneTree
## Le passage d'un niveau à l'autre et les cas où l'on pouvait rester coincé :
## la pince sans jeton, « Effacer la partie », le train du méchoui vers Berlin, la porte du club,
## la fin de Berlin.
## Lancement : godot --headless --path . -s tests/test_flow.gd

var _errors := 0
var Transition: GDScript
var game: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	game = root.get_node("Game")
	Transition = load("res://scripts/stage_transition.gd")
	game.save_path = "user://test_save.json"
	game.difficulty = "normal"
	game.reset_all()
	await _test_claw_without_tokens()
	await _test_claw_consolation()
	await _test_reset_all()
	await _test_meadow_to_berlin()
	await _test_club_door()
	await _test_berlin_end()
	game.reset_all()
	game.difficulty = "normal"
	game.save_game(false)
	print("Test enchaînements : %s" % ("OK" if _errors == 0 else "%d erreur(s)" % _errors))
	quit(1 if _errors > 0 else 0)


func _to_step(id: String) -> void:
	game.reset()
	while game.step()["id"] != id:
		game.step_index += 1
	game.save_game(false)


## La partie a été quittée pendant le dernier essai : plus de jeton, l'étape « peluches » pas finie.
## En rouvrant la pince, elle se termine tout de suite (avec une peluche de consolation).
func _test_claw_without_tokens() -> void:
	_to_step("peluches")
	game.tokens = 0
	var claw: Control = load("res://scripts/minigames/claw.gd").new()
	root.add_child(claw)
	for i in 3: await process_frame
	_check(claw.finished, "pince sans jeton : elle se termine tout de suite, plus de blocage")
	var stars := [-99]
	claw.done.connect(func(s): stars[0] = s)
	claw.done.emit(claw.stars)  # « Continuer »
	game.finish_minigame(stars[0])
	_check(game.step()["id"] != "peluches", "l'étape des peluches est finie : on peut aller à table")
	_check(game.plushies.size() == 1, "et on repart avec une peluche de consolation (%s)" % [game.plushies])
	claw.free()


## Tous les jetons utilisés sans rien attraper : la machine lâche une peluche toute seule.
func _test_claw_consolation() -> void:
	_to_step("peluches")
	game.tokens = 2
	var claw: Control = load("res://scripts/minigames/claw.gd").new()
	root.add_child(claw)
	claw.set_process(false)
	var guard := 0
	while not claw.finished and guard < 5000:
		guard += 1
		if claw.state == claw.State.AIM:
			# La pince lâchée le plus loin possible de toute peluche.
			claw.claw_x = claw.claw_min() if absf(claw.prize_x(claw.nearest_prize()) - claw.claw_min()) > 30 else claw.claw_max()
			claw.drop()
		claw.simulate(0.05)
	_check(claw.finished and game.tokens == 0, "pince : les deux jetons sont joués")
	_check(game.plushies.values().reduce(func(a, b): return a + b, 0) == 1 and claw.won.size() == 1,
			"aucune peluche attrapée : la machine en lâche une toute seule (%s)" % [game.plushies])
	claw.free()
	# Avec une peluche déjà gagnée, pas de cadeau en plus.
	_to_step("peluches")
	game.plushies = {"panda": 1}
	game.tokens = 0
	claw = load("res://scripts/minigames/claw.gd").new()
	root.add_child(claw)
	for i in 3: await process_frame
	_check(claw.finished and game.plushies == {"panda": 1}, "déjà une peluche : pas de cadeau en plus")
	claw.free()


func _test_reset_all() -> void:
	game.difficulty = "facile"
	_to_step("table")
	game.berlin_index = 3
	game.berlin_scores = {"busker": 3}
	game.crew_plushies = {"panda": 1}
	game.crew_barbu = true
	game.save_game(false)
	change_scene_to_file("res://scenes/menu.tscn")
	for i in 5: await process_frame
	var menu := current_scene
	_check(menu.reset_button.visible and not menu.confirm_panel.visible, "menu : bouton « Effacer la partie »")
	menu.reset_button.pressed.emit()
	_check(menu.confirm_panel.visible, "il demande confirmation")
	var cancel: Button = _button(menu.confirm_panel, "Annuler")
	cancel.pressed.emit()
	_check(not menu.confirm_panel.visible and game.step_index > 0 and game.berlin_index == 3, "« Annuler » : rien n'est effacé")
	menu.reset_button.pressed.emit()
	_button(menu.confirm_panel, "Effacer").pressed.emit()
	for i in 5: await process_frame
	_check(game.step_index == 0 and game.berlin_index == 0 and game.berlin_scores.is_empty()
			and game.crew_plushies.is_empty() and not game.crew_barbu, "« Effacer » : les deux niveaux recommencent à zéro")
	_check(game.difficulty == "facile", "la difficulté est gardée")
	game.load_game()
	_check(game.step_index == 0 and game.berlin_index == 0, "l'effacement est sauvegardé")
	_check(current_scene.name == "Menu" and current_scene.status("meadow") == "nouvelle partie"
			and current_scene.status("berlin") == "nouveau !", "le menu affiche deux niveaux neufs")
	game.difficulty = "normal"


## Fin du méchoui : le dernier mot du chef, puis le train de nuit, puis Berlin.
func _test_meadow_to_berlin() -> void:
	game.reset_all()
	game.plushies = {"pyjama": 1}
	while not game.is_finished():
		game.step_index += 1
	game.step_index -= 1
	game.save_game(false)
	change_scene_to_file("res://scenes/main.tscn")
	for i in 10: await process_frame
	var main := current_scene
	_check(main.name == "Main", "le pré, à la dernière étape")
	game.gestures = game.gestures_needed()
	for item in game.step().get("needs", {}):
		game.delivered[item] = game.step()["needs"][item]
	game._check_complete()
	_check(game.is_finished(), "le méchoui est terminé")
	await create_timer(main.BERLIN_DELAY + 0.5).timeout
	var transition := root.get_children().filter(func(n): return n.get_script() == Transition)
	_check(transition.size() == 1, "le petit train pour Berlin démarre tout seul")
	if transition.size() == 1:
		_check(transition[0].subtitle.contains("étoiles") and transition[0].destination.contains("Berlin"),
				"avec un message : « %s » / « %s »" % [transition[0].subtitle, transition[0].destination])
	await create_timer(Transition.DURATION + 0.5).timeout
	for i in 5: await process_frame
	_check(current_scene.name == "Berlin" and game.current_stage == "berlin", "puis on arrive à Berlin")
	_check(current_scene.followers.size() == 1, "avec la peluche du méchoui")
	_check(root.get_children().filter(func(n): return n.get_script() == Transition).is_empty(), "le train est reparti")
	# Revenir au pré terminé : l'écran de fin propose « Direction Berlin ».
	game.berlin_position = null
	current_scene._on_menu()
	for i in 5: await process_frame
	current_scene.open("meadow")
	for i in 10: await process_frame
	main = current_scene
	var berlin_button: Button = main.get_node("UI/End/Box/Buttons/Berlin")
	_check(main.end_panel.visible and berlin_button.visible, "écran de fin du méchoui : bouton « Direction Berlin »")
	await create_timer(main.BERLIN_DELAY + 0.5).timeout
	_check(root.get_children().filter(func(n): return n.get_script() == Transition).is_empty(),
			"en revenant au pré terminé, on n'est pas renvoyé à Berlin sans le demander")
	berlin_button.pressed.emit()
	await process_frame
	var t := root.get_children().filter(func(n): return n.get_script() == Transition)
	_check(t.size() == 1, "« Direction Berlin » lance le train")
	if t.size() == 1:
		t[0]._canvas.gui_input.emit(_tap())  # trop tôt : pas encore
		await create_timer(0.8).timeout
		t[0]._canvas.gui_input.emit(_tap())  # toucher l'écran passe l'animation
		for i in 5: await process_frame
	_check(current_scene.name == "Berlin", "toucher l'écran passe le train")


## Après le videur, l'étape suivante est dans le club : un bouton « Entrer » à la porte.
func _test_club_door() -> void:
	game.reset_berlin()
	game.berlin_index = game.BerlinStory.index_of("dance")
	game.berlin_position = Vector2(640, 400)
	change_scene_to_file("res://scenes/berlin.tscn")
	for i in 5: await process_frame
	var street := current_scene
	_check(street.objective.text.contains("Entre dans le Bunker"), "l'objectif dit d'entrer dans le club (%s)" % street.objective.text)
	_check(not street.action_button.visible, "loin de la porte : pas de bouton")
	street.player.global_position = street.spots["door"] + Vector2(0, 4)
	for i in 3: await physics_frame
	await process_frame
	_check(street.action_button.visible and street.action_button.text == "Entrer", "devant la porte : bouton « Entrer »")
	street.action_button.pressed.emit()
	for i in 10: await process_frame
	_check(current_scene.name == "Club", "« Entrer » : on est dans le club")


func _test_berlin_end() -> void:
	game.reset_berlin()
	for id in game.BerlinStory.RATED:
		game.berlin_scores[id] = 3
	game.berlin_index = game.BerlinStory.STEPS.size()
	game.club_position = Vector2(256, 200)
	change_scene_to_file("res://scenes/club.tscn")
	for i in 5: await process_frame
	var club := current_scene
	club._show_end()
	await process_frame
	var texts: Array = club._end_panel.find_children("*", "Label", true, false).map(func(l): return l.text)
	_check(texts.any(func(t): return t.contains("niveau 3")), "fin de Berlin : le niveau 3 est annoncé")
	_check(_button(club._end_panel, "Menu") != null, "et un bouton « Menu »")


func _button(node: Node, text: String) -> Button:
	for b in node.find_children("*", "Button", true, false):
		if b.text == text:
			return b
	return null


func _tap() -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.pressed = true
	e.button_index = MOUSE_BUTTON_LEFT
	return e


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		printerr("ÉCHEC : ", what)
	else:
		print("  ok : ", what)
