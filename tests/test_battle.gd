extends SceneTree
## Combat contre les pigeons pirates : nids, tirs, peluches gardiennes, capitaine, victoire et défaite.
## Lancement : godot --headless --path . -s tests/test_battle.gd

var Battle: GDScript
var _errors := 0
var _hero: Node2D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.get_node("Game").save_path = "user://test_save.json"
	root.get_node("Game").difficulty = "normal"  # les réglages testés sont ceux du niveau « Normal »
	Battle = load("res://scripts/battle.gd")
	_hero = Node2D.new()
	root.add_child(_hero)
	_test_lost()
	_test_guards()
	_test_shooting_and_win()
	_test_melee()
	_test_waves()
	_test_egg_and_barbu()
	_test_dialogue()
	await _test_main_scene()
	await _test_barbu_at_table()
	print("Test combat : %s" % ("OK" if _errors == 0 else "%d erreur(s)" % _errors))
	quit(1 if _errors > 0 else 0)


func _battle(nests: Array, guardians: Array, arrows: int) -> Node2D:
	var battle: Node2D = Battle.new()
	root.add_child(battle)
	battle.set_process(false)
	battle.setup(Vector2(140, 124), nests, guardians, arrows, _hero)
	return battle


func _run_for(battle: Node2D, seconds: float, step := 0.05) -> void:
	var t := 0.0
	while t < seconds and not battle.over:
		battle.simulate(step)
		t += step


## Sans rien faire et sans peluche, les pigeons mangent tout le méchoui : perdu.
func _test_lost() -> void:
	var battle := _battle([Vector2(88, 223), Vector2(360, 95)], [], 0)
	_hero.global_position = Vector2(600, 400)  # loin de tout
	var lost := []
	battle.lost.connect(func() -> void: lost.append(true))
	_run_for(battle, 20.0)
	_check(battle.pigeons.size() > 0, "des pigeons sortent des nids")
	_run_for(battle, 600.0)
	_check(battle.over and lost.size() == 1 and battle.meal == 0.0, "méchoui dévoré : perdu")
	battle.free()


## Les peluches chassent les pigeons qui s'approchent de la table (mais pas le capitaine).
func _test_guards() -> void:
	_check(Battle.guardian_list({"panda": 2, "pyjama": 1}) == ["panda", "panda", "pyjama"], "une gardienne par peluche gagnée")
	var battle := _battle([Vector2(900, 900)], ["panda", "nounours", "pyjama"], 0)
	battle.nests[0]["timer"] = 999.0  # un nid lointain et calme : le combat ne s'arrête pas pendant le test
	var pigeon: Dictionary = battle.spawn_pigeon("corsaire", Vector2(140, 60))
	_run_for(battle, 6.0)
	_check(pigeon["state"] == "flee" and battle.meal > 95.0, "une peluche chasse le pigeon (méchoui : %d)" % battle.meal)
	var captain: Dictionary = battle.spawn_pigeon("capitaine", Vector2(140, 80))
	for i in 200:
		battle.simulate(0.05)
	_check(captain["state"] == "eat", "le capitaine ne craint pas les peluches")
	battle.free()


## Tirer sur les nids, puis sur le capitaine : gagné. Les flèches se ramassent.
func _test_shooting_and_win() -> void:
	var nest := Vector2(300, 100)
	var battle := _battle([nest], ["panda"], Battle.NEST_HP + 1)
	battle.nests[0]["timer"] = 999.0  # pas de pigeon pour détourner les flèches
	var won := []
	battle.won.connect(func() -> void: won.append(true))
	_hero.global_position = Vector2(600, 400)
	_check(battle.current_target() == null and not battle.shoot(), "pas de tir sans cible à portée")
	_hero.global_position = nest + Vector2(0, 60)
	for i in Battle.NEST_HP:  # il faut NEST_HP flèches pour un nid
		battle._cooldown = 0.0
		_check(battle.shoot(), "flèche %d tirée" % (i + 1))
		for k in 20:
			battle.simulate(0.05)
	_check(battle.nests.is_empty(), "nid détruit en %d flèches" % Battle.NEST_HP)
	_check(battle.arrows == 1 and battle.dropped.size() == Battle.NEST_HP, "flèches au sol (%d), 1 au carquois" % battle.dropped.size())
	_hero.global_position = battle.dropped[0]
	battle.simulate(0.01)
	_check(battle.arrows >= 2 and battle.arrows == 1 + (Battle.NEST_HP - battle.dropped.size()), "flèches ramassées en marchant dessus (%d)" % battle.arrows)
	battle.arrows = 20
	battle.dropped.clear()
	_run_for(battle, 3.0)
	_check(battle.captain_called, "le capitaine arrive quand il n'y a plus de nids")
	var captain: Dictionary = battle.pigeons.filter(func(p: Dictionary) -> bool: return p["type"] == "capitaine")[0]
	var shots := 0
	for i in 400:
		_hero.global_position = captain["pos"] + Vector2(0, 40)
		if battle.shoot():
			shots += 1
		battle.simulate(0.05)
		if battle.captain_dizzy():
			break
	_check(battle.captain_dizzy() and captain["hp"] == 1 and shots >= Battle.KINDS["capitaine"]["hp"] - 1,
			"capitaine sonné en %d flèches (1 point de vie)" % shots)
	for i in 30:  # les flèches ne l'achèvent pas
		_hero.global_position = captain["pos"] + Vector2(0, 40)
		battle.shoot()
		battle.simulate(0.05)
	_check(captain["hp"] == 1 and not battle.over, "les flèches ne peuvent pas achever le capitaine")
	var meal_before: float = battle.meal
	for i in 40:
		battle.simulate(0.05)
	_check(battle.meal == meal_before, "sonné, le capitaine ne mange plus")
	_hero.global_position = captain["pos"] - Vector2(Battle.MELEE_REACH, -4)
	battle._melee_cooldown = 0.0
	_check(battle.melee(), "coup de boobs")
	_check(won.size() == 1 and battle.knocked_out and battle.over, "le capitaine achevé d'un coup de boobs : gagné")
	_check(battle.pigeons.all(func(p: Dictionary) -> bool: return p["state"] == "flee"), "tous les pigeons s'enfuient")
	battle.free()


## Coup de boobs : les pigeons tout près sont écrasés et éjectés ; un blindé perd 2 points.
func _test_melee() -> void:
	var battle := _battle([Vector2(900, 900)], [], 0)
	battle.nests[0]["timer"] = 999.0
	_hero.global_position = Vector2(300, 300)
	var near: Dictionary = battle.spawn_pigeon("corsaire", Vector2(310, 296))
	var armored: Dictionary = battle.spawn_pigeon("blinde", Vector2(306, 300))
	var far: Dictionary = battle.spawn_pigeon("corsaire", Vector2(380, 300))
	_check(battle.melee(), "coup de boobs lancé")
	_check(near["state"] == "flee" and near["squash"] > 0.0, "pigeon proche écrasé puis éjecté")
	_check(armored["hp"] == 1 and armored["state"] != "flee", "blindé : 2 points de moins (%d)" % armored["hp"])
	_check(far["state"] != "flee", "pigeon loin : pas touché")
	_check(not battle.melee(), "il faut attendre avant le coup suivant")
	battle.free()


## Avec l'Œuf d'or : trois vagues de pigeons différents après les nids, puis le capitaine.
func _test_waves() -> void:
	var battle := _battle([Vector2(900, 900)], [], 0)
	battle.waves_enabled = true
	battle.nests.clear()
	var seen := []
	for i in 4000:
		battle.simulate(0.05)
		for p in battle.pigeons:
			if p["state"] != "flee":
				if not p["type"] in seen:
					seen.append(p["type"])
				if p["type"] != "capitaine":
					battle.scare(p)  # on les chasse aussitôt
		if battle.captain_called:
			break
	_check(seen.slice(0, 3) == ["rapide", "blinde", "voltigeur"], "trois vagues dans l'ordre : %s" % [seen])
	_check(battle.captain_called and battle.phase == "captain", "puis le capitaine")
	battle.free()


## L'œuf d'or éclot pendant le combat ; le Barbu se recharge avec des câlins puis chasse les pigeons.
func _test_egg_and_barbu() -> void:
	var battle := _battle([Vector2(900, 900)], [], 0)
	battle.nests[0]["timer"] = 999.0
	battle.egg_point = Vector2(330, 130)
	var hatched := []
	battle.egg_hatching.connect(func() -> void: hatched.append(true))
	_run_for(battle, Battle.HATCH_TIME + 1.0)
	_check(hatched.size() == 1 and battle.paused, "l'œuf éclot au bout de %d s (combat en pause)" % Battle.HATCH_TIME)
	battle.spawn_barbu(Vector2(330, 134))
	battle.paused = false
	_hero.global_position = Vector2(600, 400)
	_check(not battle.hug(), "pas de câlin de loin")
	_hero.global_position = Vector2(336, 134)
	for i in 4:
		battle._hug_cooldown = 0.0
		_check(battle.hug(), "câlin %d" % (i + 1))
	_check(battle.barbu["battery"] == 100.0 and battle.barbu["active"], "batteries pleines : il se bat")
	_check(not battle.hug(), "plus besoin de câlin")
	var pigeon: Dictionary = battle.spawn_pigeon("corsaire", battle.meal_point + Vector2(0, -40))
	_run_for(battle, 8.0)
	_check(pigeon["state"] == "flee", "le Barbu chasse un pigeon")
	_check(battle.barbu["battery"] < 100.0, "ça use ses batteries (%d %%)" % battle.barbu["battery"])
	_run_for(battle, 60.0)
	_check(battle.barbu["battery"] == 0.0 and not battle.barbu["active"], "batteries vides : il s'arrête")
	_hero.global_position = battle.barbu["pos"]
	battle._hug_cooldown = 0.0
	_check(battle.hug() and battle.barbu["battery"] == Battle.HUG_CHARGE, "il faut de nouveaux câlins")
	battle.free()


## Boîte de dialogue Game Boy : on finit la ligne, puis on passe à la suivante.
func _test_dialogue() -> void:
	var box: Control = load("res://scripts/gb_dialogue.gd").new()
	root.add_child(box)
	box.set_process(false)
	var done := []
	box.finished.connect(func() -> void: done.append(true))
	box.play([["CAPITAINE ROUCOULE", "Tremblez !"], ["TOI", "Jamais !"]])
	_check(box.is_typing(), "le texte s'écrit lettre par lettre")
	box.advance()
	_check(not box.is_typing() and box.index == 0, "toucher finit la ligne")
	box.advance()
	_check(box.index == 1 and box.is_typing(), "toucher encore passe à la réplique suivante")
	box.advance()
	box.advance()
	_check(done.size() == 1 and not box.visible, "fin du dialogue")
	box.free()


## Le pré à l'étape du combat (« Réessayer » : sans cinématique) : le combat démarre.
func _test_main_scene() -> void:
	var game: Node = root.get_node("Game")
	game.reset()
	while game.step()["id"] != "defense":
		game.step_index += 1
	game.arrows = 15
	game.plushies = {"panda": 1}
	game.skip_intro = true
	change_scene_to_file("res://scenes/main.tscn")
	for i in 10:
		await process_frame
	var main := current_scene
	_check(main._battle != null and main._battle.arrows == 15 and main._battle.guards.size() == 1, "combat lancé dans le pré")
	_check(main._battle.nests.size() == 4, "quatre nids dans les arbres")
	_check(main._battle.egg_point == null and not main.get_node("Entities/Camp").egg.visible and not main._battle.waves_enabled,
			"sans l'œuf d'or attrapé : pas d'œuf au feu, pas d'éclosion, pas de vagues")
	_check(not main.action_box.visible, "pas de bouton d'action pendant le combat")
	_check(main._joystick.visible, "joystick visible pendant le combat")
	var player: Node2D = main.get_node("Entities/Player")
	var start := player.global_position
	main._joystick.move_to(main._joystick.center() + Vector2(Joystick.RADIUS, 0))
	for i in 10:
		await physics_frame
	main._joystick.release()
	_check(player.global_position.x > start.x + 5.0, "le joystick fait marcher l'héroïne")
	main._battle._melee_cooldown = 0.0
	_check(main._battle.melee() and player.attacking, "coup de boobs : animation")
	await create_timer(1.2).timeout
	_check(not player.attacking, "elle se redresse après le coup")
	main._battle.meal = 0.0
	for i in 5:
		await process_frame
	_check(main._in_cutscene and main.get_node("UI").get_children().any(func(c): return c.get_script() == load("res://scripts/game_over.gd")),
			"défaite : écran de fin dramatique")
	game.reset()


## Après le combat, le Barbu (s'il est né) reste et mange le méchoui à table avec l'héroïne.
func _test_barbu_at_table() -> void:
	var game: Node = root.get_node("Game")
	for with_barbu in [false, true]:
		game.reset()
		game.golden_egg = with_barbu
		game.barbu = with_barbu
		while game.step()["id"] != "deguster":
			game.step_index += 1
		change_scene_to_file("res://scenes/main.tscn")
		for i in 10:
			await process_frame
		var table: Node2D = current_scene.get_node("Entities/Table")
		_check(table.barbu.visible == with_barbu, "Barbu à table : %s" % ("oui" if with_barbu else "non (pas d'œuf)"))
		if with_barbu:
			game.deliver("table")
			_check(table._barbu_bites == 0, "pas encore de bouchée avant le quiz")
			game.finish_minigame(3)  # le Noupi Quizz est fini : on mange
			await create_timer(0.3).timeout
			_check(table._barbu_bites == 1 and table.get_children().any(func(c): return c is Label and c.text == "Miam !"),
					"il prend une bouchée avec l'héroïne")
			_check(game.is_finished() and table.barbu.visible and table.barbu.frame == 2, "repu, il reste à table à la fin")
	game.reset()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		printerr("ÉCHEC : ", what)
	else:
		print("  ok : ", what)
