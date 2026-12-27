extends SceneTree
## La difficulté : le réglage (menu, sauvegarde), « Normal » inchangé, et surtout le niveau « Facile »
## (et « Très facile ») joués par des robots maladroits : mini-jeux plus indulgents, combats gagnables.
## Lancement : godot --headless --path . -s tests/test_difficulty.gd

var _errors := 0
var game: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	game = root.get_node("Game")
	game.save_path = "user://test_save.json"
	game.difficulty = "normal"
	_test_setting()
	await _test_menu()
	_test_minigames()
	_test_pigeon_tuning()
	_test_pigeon_battles()
	await _test_vampire_fights()
	game.difficulty = "normal"
	game.reset()
	game.reset_berlin()
	game.crew_plushies = {}
	game.crew_barbu = false
	game.save_game(false)
	print("Test difficulté : %s" % ("OK" if _errors == 0 else "%d erreur(s)" % _errors))
	quit(1 if _errors > 0 else 0)


# --- Le réglage ---------------------------------------------------------------------

func _test_setting() -> void:
	_check(game.DIFFICULTIES == ["tres_facile", "facile", "normal", "difficile"], "quatre niveaux, du plus doux au plus dur")
	_check(game.tolerance() == 1.0 and game.pace() == 1.0 and game.threat() == 1.0 and game.tough(7) == 7,
			"« Normal » : tous les réglages d'origine")
	var changed := [0]
	game.difficulty_changed.connect(func(): changed[0] += 1)
	game.set_difficulty("facile")
	_check(game.difficulty == "facile" and changed[0] == 1 and game.difficulty_name() == "Facile", "choisir « Facile »")
	_check(game.tolerance() > 1.0 and game.pace() < 1.0 and game.threat() < 1.0 and game.tough(7) < 7,
			"« Facile » : fenêtres plus larges, tout plus lent, méchants moins nombreux et moins solides")
	game.set_difficulty("n'importe quoi")
	_check(game.difficulty == "facile", "un niveau inconnu est ignoré")
	game.reset()
	game.reset_berlin()
	_check(game.difficulty == "facile", "rejouer un niveau garde la difficulté")
	game.difficulty = "normal"
	game.load_game()
	_check(game.difficulty == "facile", "la difficulté est sauvegardée")
	for level in game.DIFFICULTIES:
		game.difficulty = level
		_check(game.tough(1) == 1, "%s : jamais moins d'un point de vie" % level)
	game.difficulty = "difficile"
	_check(game.tolerance() < 1.0 and game.threat() > 1.0, "« Difficile » : plus exigeant que « Normal »")
	game.difficulty = "normal"


func _test_menu() -> void:
	game.set_difficulty("normal")
	change_scene_to_file("res://scenes/menu.tscn")
	for i in 5: await process_frame
	var menu := current_scene
	_check(menu.difficulty_buttons.size() == 4, "le menu propose les quatre niveaux")
	var normal: Button = menu.difficulty_buttons["normal"]
	var lit: Color = normal.get_theme_stylebox("normal").bg_color
	menu.difficulty_buttons["facile"].pressed.emit()
	await process_frame
	_check(game.difficulty == "facile", "toucher « Facile » dans le menu choisit la difficulté")
	_check(menu.difficulty_buttons["facile"].get_theme_stylebox("normal").bg_color == lit
			and normal.get_theme_stylebox("normal").bg_color != lit, "le bouton du niveau choisi est allumé")
	# Elle reste choisie en revenant au menu.
	change_scene_to_file("res://scenes/menu.tscn")
	for i in 5: await process_frame
	_check(current_scene.difficulty_buttons["facile"].get_theme_stylebox("normal").bg_color == lit, "le menu se souvient du niveau")


# --- Les mini-jeux : un joueur un peu à côté gagne plus d'étoiles en « Facile » ---------

func _open(path: String) -> Control:
	var g: Control = load(path).new()
	root.add_child(g)
	g.set_process(false)
	return g


## Joue le mini-jeu dans les deux niveaux et renvoie [étoiles en normal, étoiles en facile].
func _both(play: Callable) -> Array:
	var stars := []
	for level in ["normal", "facile"]:
		game.difficulty = level
		stars.append(play.call())
	game.difficulty = "normal"
	return stars


func _test_minigames() -> void:
	var s: Array
	# Graffiti : chaque point touché 0,3 s trop tard.
	s = _both(func() -> int:
		var g := _open("res://scripts/minigames/graffiti.gd")
		g.simulate(0.0)
		for i in g.dots.size():
			g.tap(g.dots[i], g.dot_time(i) + 0.3)
		var r: int = g.stars
		g.free()
		return r)
	_check(s == [1, 2], "graffiti, 0,3 s en retard : 1 étoile en normal, 2 en facile (%s)" % [s])
	# Danse : chaque note 0,13 s en retard.
	s = _both(func() -> int:
		var g := _open("res://scripts/minigames/dance.gd")
		for i in g.CHART.size():
			g.hit(g.CHART[i][1], g.note_time(i) + 0.13)
		var r: int = g.stars
		g.free()
		return r)
	_check(s == [1, 3], "danse, 0,13 s en retard : 1 étoile en normal, 3 en facile (%s)" % [s])
	# Platines : chaque disque calé à 1,4 BPM près.
	s = _both(func() -> int:
		var g := _open("res://scripts/minigames/dj.gd")
		for i in g.RECORDS:
			g.set_pitch(g.perfect_pitch() + 1.4 / g.base_bpm)
			g.mix()
		var r: int = g.stars
		g.free()
		return r)
	_check(s == [2, 3], "platines, à 1,4 BPM près : 2 étoiles en normal, 3 en facile (%s)" % [s])
	# Vestiaire : sans erreur mais en 15 s.
	var Cloak: GDScript = load("res://scripts/minigames/cloakroom.gd")
	s = _both(func() -> int: return Cloak.stars_for(0, 15.0))
	_check(s == [2, 3], "vestiaire en 15 s : 2 étoiles en normal, 3 en facile (%s)" % [s])
	game.difficulty = "facile"
	var cloak := _open("res://scripts/minigames/cloakroom.gd")
	var zones_apart := true
	for a in cloak.ITEMS:
		for b in cloak.ITEMS:
			if a != b and cloak.zone_center(a).distance_to(cloak.zone_center(b)) <= cloak.zone_radius():
				zones_apart = false
	_check(cloak.zone_radius() > cloak.ZONE_RADIUS and zones_apart, "vestiaire : places plus grandes, le centre de chacune hors des autres")
	cloak.free()
	game.difficulty = "normal"
	# Les réglages de précision, un peu à côté.
	var Tripods: GDScript = load("res://scripts/minigames/tripods.gd")
	s = _both(func() -> int: return Tripods.hit_points(0.07))
	_check(s == [1, 2], "trépieds, un peu à côté : « bien » en normal, « parfait » en facile (%s)" % [s])
	var Cutting: GDScript = load("res://scripts/minigames/cutting.gd")
	s = _both(func() -> int: return Cutting.cut_points(3.0, 5.0))
	_check(s == [1, 2], "découpe, un trait qui tremble : 1 point en normal, 2 en facile (%s)" % [s])
	var Table: GDScript = load("res://scripts/minigames/table_setting.gd")
	s = _both(func() -> int: return Table.place_points(7.0))
	_check(s == [1, 2], "couverts posés à 7 pixels : 1 point en normal, 2 en facile (%s)" % [s])
	var Claw: GDScript = load("res://scripts/minigames/claw.gd")
	var grabs := []
	for level in ["normal", "facile"]:
		game.difficulty = level
		grabs.append(Claw.grab_result(7.0))
	_check(grabs == ["slip", "catch"], "pince à 7 pixels : la peluche glisse en normal, attrapée en facile (%s)" % [grabs])
	var StuffPig: GDScript = load("res://scripts/minigames/stuff_pig.gd")
	s = _both(func() -> int: return StuffPig.stars_for(1, 30.0))
	_check(s == [2, 3], "fourrer le cochon en 30 s : 2 étoiles en normal, 3 en facile (%s)" % [s])
	# Le temps donné et les vitesses.
	game.difficulty = "facile"
	var basting := _open("res://scripts/minigames/basting.gd")
	_check(basting.time_left > basting.DURATION, "badigeon : plus de temps (%.0f s)" % basting.time_left)
	basting.free()
	var stuffing := _open("res://scripts/minigames/stuffing.gd")
	_check(stuffing.show_time() > stuffing.SHOW_TIME, "farce : le chef montre chaque ingrédient plus longtemps")
	stuffing.free()
	var busker := _open("res://scripts/minigames/busker.gd")
	busker.simulate(0.7)  # il joue la première note
	_check(busker._timer > busker.NOTE_TIME, "accordéon : il joue plus lentement (%.2f s par note)" % busker._timer)
	busker.free()
	var tripods := _open("res://scripts/minigames/tripods.gd")
	_check(tripods.speed < tripods.START_SPEED, "trépieds : le curseur va moins vite")
	tripods.free()
	var dance := _open("res://scripts/minigames/dance.gd")
	_check(dance.fall() > dance.FALL, "danse : les notes tombent moins vite")
	dance.free()
	game.difficulty = "normal"


# --- Le combat des pigeons ---------------------------------------------------------------

func _test_pigeon_tuning() -> void:
	var Battle: GDScript = load("res://scripts/battle.gd")
	var b: Node2D = Battle.new()
	root.add_child(b)
	b.set_process(false)
	game.difficulty = "normal"
	_check(b.wave_count(Battle.WAVES[0]) == 7 and b.max_pigeons() == Battle.MAX_PIGEONS, "pigeons : en normal, les vagues d'origine")
	game.difficulty = "facile"
	_check(b.wave_count(Battle.WAVES[0]) < 7 and b.max_pigeons() < Battle.MAX_PIGEONS, "pigeons : vagues plus petites en facile")
	_check(b.hatch_duration() < Battle.HATCH_TIME, "l'œuf d'or éclot plus tôt en facile")
	game.difficulty = "normal"
	b.free()


## Un joueur maladroit (lent, en retard pour tirer), avec l'œuf d'or (trois vagues de plus) et une peluche.
## Renvoie le reste du méchoui (0 : perdu).
func _pigeon_fight(level: String, skill: String, trial: int) -> float:
	game.difficulty = level
	seed(1000 + trial)
	var Battle: GDScript = load("res://scripts/battle.gd")
	var meal := Vector2(140, 124)
	var hero := Node2D.new()
	root.add_child(hero)
	hero.global_position = Vector2(176, 150)
	var b: Node2D = Battle.new()
	root.add_child(b)
	b.set_process(false)
	b.setup(meal, [Vector2(88, 223), Vector2(360, 95), Vector2(200, 303), Vector2(568, 127)], ["panda"], 15, hero, true, Vector2(330, 130))
	b.egg_hatching.connect(func() -> void:
		b.spawn_barbu(Vector2(340, 134))
		b.paused = false)
	var speed: float = {"moyen": 60.0, "faible": 50.0}[skill]
	var reaction_time: float = {"moyen": 0.5, "faible": 1.0}[skill]
	var t := 0.0
	var reaction := 0.0
	while not b.over and t < 300.0:
		var dt := 0.05
		t += dt
		reaction -= dt
		var goal: Vector2 = meal + Vector2(0, 30)
		var eating: Array = b.pigeons.filter(func(p): return p["state"] == "eat")
		var captains: Array = b.pigeons.filter(func(p): return p["type"] == "capitaine")
		if b.captain_dizzy():
			goal = captains[0]["pos"] - Vector2(b.MELEE_REACH, -4)
			if hero.global_position.distance_to(goal) < 6.0:
				b.melee()
		elif b.barbu != null and not b.barbu["active"] and skill == "moyen" and eating.size() <= 1:
			goal = b.barbu["pos"]
			b.hug()
		elif b.arrows < 3 and not b.dropped.is_empty():
			goal = b.dropped[0]
		elif not eating.is_empty():
			goal = eating[0]["pos"] + Vector2(0, 40)
		elif not b.nests.is_empty():
			var best: Dictionary = b.nests[0]
			for n in b.nests:
				if n["pos"].distance_to(hero.global_position) < best["pos"].distance_to(hero.global_position):
					best = n
			goal = best["pos"] + Vector2(0, 50)
		elif not captains.is_empty():
			goal = captains[0]["pos"] + Vector2(0, 40)
		var to: Vector2 = goal - hero.global_position
		if to.length() > 4:
			hero.global_position += to.normalized() * minf(speed * dt, to.length())
		if reaction <= 0.0 and b.shoot():
			reaction = reaction_time
		b.simulate(dt)
	var left: float = b.meal if b.over else 0.0
	b.free()
	hero.free()
	return left


func _test_pigeon_battles() -> void:
	for spec in [["facile", "moyen", 4, 60.0], ["facile", "faible", 3, 1.0], ["tres_facile", "faible", 4, 50.0]]:
		var wins := 0
		var worst := 100.0
		for trial in 4:
			var left := _pigeon_fight(spec[0], spec[1], trial)
			if left > 0.0:
				wins += 1
			worst = minf(worst, left)
		_check(wins >= spec[2] and (spec[3] <= 1.0 or worst >= spec[3]),
				"pigeons et œuf d'or, %s, joueur %s : %d victoires sur 4 (pire : %d %% du méchoui)" % [spec[0], spec[1], wins, worst])
	game.difficulty = "normal"


# --- La nuit des vampires --------------------------------------------------------------

## Un joueur qui ne pense qu'aux méchants, lent et lent à réagir. Renvoie [gagné, fêtards sains au pire].
func _vampire_fight(level: String, hero_speed: float, reaction: float) -> Array:
	game.difficulty = level
	game.reset_berlin()
	game.crew_barbu = false
	game.crew_plushies = {}
	game.berlin_index = game.BerlinStory.index_of("fight")
	change_scene_to_file("res://scenes/club.tscn")
	for i in 5: await process_frame
	var club := current_scene
	var battle: Node2D = club.battle
	battle.set_process(false)  # le temps du combat suit celui du robot
	var result := [""]
	battle.won.connect(func(): result[0] = "gagné")
	battle.lost.connect(func(): result[0] = "perdu")
	var t := 0.0
	var lowest := 99
	var think := 0.0
	var target: Node2D = null
	while result[0] == "" and t < 300.0:
		var dt := 1.0 / 60.0
		t += dt
		if club._dialogue.visible:
			club._dialogue.advance()
			club._dialogue.advance()
		else:
			lowest = mini(lowest, battle.saved_count())
			think -= dt
			if think <= 0.0 or target == null or not is_instance_valid(target):
				think = reaction
				target = null
				for id in ["thibo", "nouknouk", "alex"]:
					if battle.alive(id):
						target = battle.villains[id]["node"]
						break
			if target != null and is_instance_valid(target) and battle.stunned <= 0.0:
				var d: Vector2 = target.position + Vector2(-8, 0) - club.player.global_position
				club.player.global_position += d.limit_length(hero_speed * dt)
				if d.length() < 14.0:
					battle.slash()
			battle.simulate(dt)
		await process_frame
	return [result[0] == "gagné", lowest]


func _test_vampire_fights() -> void:
	var r: Array = await _vampire_fight("facile", 50.0, 0.5)
	_check(r[0] and r[1] >= 4, "vampires, facile, joueur brouillon : gagné, au pire %d/10 fêtards sains" % r[1])
	r = await _vampire_fight("facile", 35.0, 1.2)
	_check(r[0], "vampires, facile, joueur maladroit : gagné (au pire %d/10)" % r[1])
	r = await _vampire_fight("tres_facile", 35.0, 1.2)
	_check(r[0] and r[1] >= 7, "vampires, très facile, joueur maladroit : gagné, au pire %d/10 fêtards sains" % r[1])
	r = await _vampire_fight("normal", 50.0, 0.5)
	_check(not r[0], "vampires, normal, joueur brouillon : perdu (c'est bien le niveau d'origine)")
	game.difficulty = "normal"


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		printerr("ÉCHEC : ", what)
	else:
		print("  ok : ", what)
