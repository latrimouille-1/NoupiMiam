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
var TableSetting: GDScript
var Claw: GDScript
var StuffPig: GDScript
var Quiz: GDScript
var _errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.get_node("Game").save_path = "user://test_save.json"
	root.get_node("Game").difficulty = "normal"  # les réglages testés sont ceux du niveau « Normal »
	Dosage = load("res://scripts/minigames/dosage.gd")
	Basting = load("res://scripts/minigames/basting.gd")
	Cooking = load("res://scripts/minigames/cooking.gd")
	Tripods = load("res://scripts/minigames/tripods.gd")
	Fire = load("res://scripts/minigames/fire.gd")
	Stuffing = load("res://scripts/minigames/stuffing.gd")
	Cutting = load("res://scripts/minigames/cutting.gd")
	TableSetting = load("res://scripts/minigames/table_setting.gd")
	Claw = load("res://scripts/minigames/claw.gd")
	StuffPig = load("res://scripts/minigames/stuff_pig.gd")
	Quiz = load("res://scripts/minigames/quiz.gd")
	for script in [Dosage, Basting, Cooking, Tripods, Fire, Stuffing, Cutting, TableSetting, Claw, StuffPig, Quiz]:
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
	_test_table()
	_test_claw()
	_test_stuff_pig()
	_test_quiz()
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
	_check(Cutting.cut_points(1.5, 3.0) == 2 and Cutting.cut_points(1.5, 7.0) == 1 and Cutting.cut_points(5.0, 6.0) == 0,
			"découpe : points selon l'écart moyen et l'écart maximal")
	# Traits bien droits sur chaque ligne : 3 étoiles.
	var game := _open(Cutting)
	var rect: Rect2 = game.pig_rect()
	for i in Cutting.LINES.size():
		var x: float = game.line_x(i)
		_check(game.cut_stroke(PackedVector2Array([Vector2(x + 1, rect.position.y - 5), Vector2(x, rect.get_center().y),
				Vector2(x - 1, rect.end.y + 5)])) == i, "découpe : trait %d accepté" % i)
	_check(game.finished and game.stars == 3, "découpe parfaite : %d étoiles" % game.stars)
	game.free()
	# Trait trop court, ou hors du cochon : refusé sans erreur.
	game = _open(Cutting)
	rect = game.pig_rect()
	var x0: float = game.line_x(0)
	_check(game.cut_stroke(PackedVector2Array([Vector2(x0, rect.position.y), Vector2(x0, rect.position.y + 10)])) == -1,
			"découpe : trait trop court refusé")
	_check(game.cut_stroke(PackedVector2Array([Vector2(rect.position.x - 60, rect.position.y), Vector2(rect.position.x - 60, rect.end.y)])) == -1
			and game.errors == 0, "découpe : trait hors du cochon refusé")
	# Geste rapide en biais (deux points seulement, hors du cochon) : mesuré sur tout le trait, pas parfait.
	var x1: float = game.line_x(1)
	_check(game.cut_stroke(PackedVector2Array([Vector2(x1 - 10, rect.position.y - 10), Vector2(x1 + 10, rect.end.y + 10)])) == 1
			and game.cuts[1] == 0, "découpe : geste rapide en biais = tranche ratée (%s)" % game.cuts.get(1))
	# Entaille entre deux lignes : une erreur, et rien n'est coupé.
	var between: float = (game.line_x(2) + game.line_x(3)) / 2.0
	_check(game.cut_stroke(PackedVector2Array([Vector2(between, rect.position.y - 4), Vector2(between, rect.end.y + 4)])) == -1
			and game.errors == 1, "découpe : entaille entre deux lignes = erreur")
	# Ligne déjà coupée : refusée, sans erreur.
	_check(game.cut_stroke(PackedVector2Array([Vector2(x1, rect.position.y - 4), Vector2(x1, rect.end.y + 4)])) == -1
			and game.errors == 1, "découpe : ligne déjà coupée refusée")
	# Bien droit mais pas jusqu'au bout : un point de moins.
	var x2: float = game.line_x(2)
	game.cut_stroke(PackedVector2Array([Vector2(x2, rect.position.y - 4), Vector2(x2, rect.position.y + rect.size.y * 0.75)]))
	_check(game.cuts.get(2) == 1, "découpe : tranche pas finie = 1 point (%s)" % game.cuts.get(2))
	# Légèrement penché (5 pixels au pire) : 1 point.
	var x3: float = game.line_x(3)
	game.cut_stroke(PackedVector2Array([Vector2(x3 - 5, rect.position.y), Vector2(x3 + 5, rect.end.y)]))
	_check(game.cuts.get(3) == 1, "découpe : trait penché = 1 point (%s)" % game.cuts.get(3))
	game.free()
	# Traits en zigzag : 1 étoile.
	game = _open(Cutting)
	rect = game.pig_rect()
	for i in Cutting.LINES.size():
		var x: float = game.line_x(i)
		var zigzag := PackedVector2Array()
		for k in 9:
			zigzag.append(Vector2(x + (8.0 if k % 2 == 0 else -8.0), rect.position.y + k * rect.size.y / 8.0))
		game.cut_stroke(zigzag)
	_check(game.finished and game.stars == 1, "découpe en zigzag : %d étoile(s)" % game.stars)
	game.free()
	# Étoiles : 8 points sur 8 = 3 ; une seule entaille ratée en plus fait perdre la 3e étoile.
	_check(Cutting.stars_for([2, 2, 2, 2], 0) == 3 and Cutting.stars_for([2, 2, 2, 1], 1) == 2
			and Cutting.stars_for([1, 1, 1, 1], 1) == 1, "découpe : étoiles")


func _test_table() -> void:
	_check(TableSetting.place_points(3.0) == 2 and TableSetting.place_points(9.0) == 1 and TableSetting.place_points(14.0) == 0,
			"table : points de précision")
	# Tout pile à sa place : 3 étoiles.
	var game := _open(TableSetting)
	for place in 2:
		for item in TableSetting.ITEMS:
			_check(game.drop(item, game.slot_position(place, item) + Vector2(1, -1)) == "placed", "table : %s posé" % item)
	_check(game.finished and game.stars == 3 and game.errors == 0, "table parfaite : %d étoiles" % game.stars)
	game.free()
	# Hors des sets, place déjà prise, mauvais côté.
	game = _open(TableSetting)
	_check(game.drop("assiette", Vector2(2, 2)) == "off" and game.errors == 0, "table : hors du set, pas d'erreur")
	_check(game.drop("fourchette", game.slot_position(0, "couteau")) == "wrong" and game.errors == 1, "table : fourchette à droite = erreur")
	_check(game.remaining("fourchette") == 2, "table : la fourchette revient sur le plateau")
	game.drop("assiette", game.slot_position(1, "assiette"))
	_check(game.drop("assiette", game.slot_position(1, "assiette")) == "taken" and game.remaining("assiette") == 1, "table : place déjà prise")
	# Objet accepté mais lâché de travers : ramené près de sa place.
	var far: Vector2 = game.slot_position(0, "verre") + Vector2(12, -12)
	_check(game.drop("verre", far) == "placed", "table : verre de travers accepté")
	_check(game.placed[0]["verre"].distance_to(game.slot_position(0, "verre")) <= TableSetting.MAX_OFFSET + 0.01, "table : verre ramené près de sa place")
	game.free()
	# Glisser-déposer au doigt depuis le plateau.
	game = _open(TableSetting)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = game.tray_rect(1).get_center()
	game._gui_input(press)
	_check(game.dragging == "fourchette" and game.remaining("fourchette") == 1, "table : fourchette prise sur le plateau")
	var release := press.duplicate()
	release.pressed = false
	release.position = game.slot_position(0, "fourchette") - TableSetting.DRAG_OFFSET
	game._gui_input(release)
	_check(game.dragging == "" and game.placed[0].has("fourchette") and game.points == 2, "table : fourchette glissée à sa place")
	game.free()
	# Beaucoup d'erreurs : 1 étoile.
	_check(TableSetting.stars_for(16, 0) == 3 and TableSetting.stars_for(16, 3) == 2 and TableSetting.stars_for(8, 3) == 1, "table : étoiles")


## Fait tourner la pince jusqu'à la fin de l'essai en cours (retour en visée ou fin de partie).
func _claw_until_aim(game: Control) -> void:
	for i in 400:
		game.simulate(0.05)
		if game.state == game.State.AIM or game.finished:
			return


func _test_claw() -> void:
	var g: Node = root.get_node("Game")
	g.plushies = {}
	_check(Claw.grab_result(3.0) == "catch" and Claw.grab_result(8.0) == "slip" and Claw.grab_result(20.0) == "miss",
			"pince : attrapée / glisse / ratée")
	# Pile au-dessus : la peluche est gagnée, une nouvelle prend sa place.
	g.tokens = 3
	var game := _open(Claw)
	var target: Dictionary = game.prizes.filter(func(p: Dictionary) -> bool: return p["id"] != Claw.EGG)[2]
	game.claw_x = target["x"] + 1.0
	game.drop()
	_check(g.tokens == 2 and game.last_result == "catch", "pince : un jeton par essai")
	_claw_until_aim(game)
	_check(game.won == [target["id"]] and g.plushies.get(target["id"]) == 1, "pince : peluche gagnée (%s)" % [game.won])
	_check(game.prizes.size() == Claw.SLOTS, "pince : une nouvelle peluche dans la vitrine")
	# Un peu à côté : elle glisse et retombe dans la vitrine.
	var prize: Dictionary = game.prizes[0]
	game.claw_x = prize["x"] + 8.0
	game.drop()
	_claw_until_aim(game)
	_check(game.last_result == "slip" and game.won.size() == 1 and game.prizes.size() == Claw.SLOTS, "pince : la peluche glisse")
	# Trop loin (au-dessus de la sortie) : ratée, et plus de jetons : fin.
	game.claw_x = Claw.CHUTE_WIDTH / 2.0
	game.drop()
	_claw_until_aim(game)
	_check(game.last_result == "miss" and game.finished and g.tokens == 0, "pince : ratée, plus de jetons, fin")
	game.free()
	# « Plus tard » : on quitte sans finir l'étape (-1), les jetons restent.
	g.tokens = 2
	game = _open(Claw)
	var result := []
	game.done.connect(func(s: int) -> void: result.append(s))
	game._on_later()
	_check(result == [-1] and g.tokens == 2, "pince : « Plus tard » garde les jetons")
	game.free()
	g.tokens = 0
	# Sans jeton, la pince ne descend pas.
	game = _open(Claw)
	game.drop()
	_check(game.state == game.State.AIM, "pince : rien sans jeton")
	# La pince va et vient sans sortir de la vitrine.
	for i in 200:
		game.simulate(0.05)
		if game.claw_x < game.claw_min() - 0.01 or game.claw_x > game.claw_max() + 0.01:
			break
	_check(game.claw_x >= game.claw_min() - 0.01 and game.claw_x <= game.claw_max() + 0.01, "pince : reste dans la vitrine")
	game.free()
	g.plushies = {}
	_test_golden_egg()


## L'œuf d'or : un seul dans la vitrine, plus dur à attraper ; attrapé, il se dévoile et va dans le sac.
func _test_golden_egg() -> void:
	var g: Node = root.get_node("Game")
	g.reset()
	_check(Claw.grab_result(4.0, true) == "slip" and Claw.grab_result(2.0, true) == "catch" and Claw.grab_result(4.0) == "catch",
			"œuf d'or : bien plus dur à attraper qu'une peluche")
	g.tokens = 2
	var game := _open(Claw)
	var eggs: Array = game.prizes.filter(func(p: Dictionary) -> bool: return p["id"] == Claw.EGG)
	_check(eggs.size() == 1, "œuf d'or : un seul dans la vitrine")
	var egg: Dictionary = eggs[0]
	var positions := []
	for i in 30:
		game.simulate(0.1)
		positions.append(game.prize_x(egg))
	_check(positions.max() - positions.min() > 6.0, "œuf d'or : il roule")
	game.claw_x = game.prize_x(egg)
	game.drop()
	_check(game.last_result == "catch", "œuf d'or : attrapé pile au-dessus")
	for i in 200:
		game.simulate(0.05)
		if game.state == game.State.REVEAL:
			break
	_check(game.state == game.State.REVEAL and g.golden_egg and g.has_item("oeuf_or"), "œuf d'or : pièce cachée dévoilée, dans le sac")
	_check(game.prizes.all(func(p: Dictionary) -> bool: return p["id"] != Claw.EGG), "œuf d'or : plus dans la vitrine")
	game._process_reveal(1.0)
	game.close_reveal()
	_check(game.state == game.State.AIM and g.tokens == 1, "œuf d'or : on continue avec les jetons restants")
	game.free()
	g.tokens = 1
	game = _open(Claw)
	_check(game.prizes.all(func(p: Dictionary) -> bool: return p["id"] != Claw.EGG), "œuf d'or : une seule fois par partie")
	game.free()
	g.reset()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		printerr("ÉCHEC : ", what)
	else:
		print("  ok : ", what)


## Fourrer le cochon (sur la table) : six cuillerées dans le ventre, puis six points de couture.
func _test_stuff_pig() -> void:
	_check(StuffPig.stars_for(0, 15.0) == 3 and StuffPig.stars_for(2, 30.0) == 2 and StuffPig.stars_for(5, 20.0) == 1
			and StuffPig.stars_for(0, 60.0) == 1, "farcir : étoiles")
	var game := _open(StuffPig)
	game.press(Vector2(2, 2))
	_check(game.spoon == null, "farcir : rien à prendre hors du saladier")
	for i in StuffPig.SCOOPS:
		game.press(game.bowl_center())
		_check(game.spoon != null, "farcir : cuillerée %d prise" % (i + 1))
		game.release(game.slit_center() + Vector2(4, 3))
	_check(game.filled == StuffPig.SCOOPS and game.phase == "sew" and game.errors() == 0, "farcir : ventre rempli, on coud")
	var points: Array = game.stitch_points()
	game.press(points[3])
	_check(game.misses == 1 and game.sewn == 0, "farcir : mauvais point de couture = erreur")
	for p in points:
		game.press(p)
	_check(game.finished and game.stars == 3 and game.sewn == StuffPig.STITCHES, "farcir : cochon recousu, 3 étoiles (%d)" % game.stars)
	game.free()
	# Farce renversée à côté : une erreur ; reposée dans le saladier : rien.
	game = _open(StuffPig)
	game.press(game.bowl_center())
	game.release(game.bowl_center() + Vector2(3, 0))
	_check(game.spills.is_empty() and game.filled == 0, "farcir : cuillerée reposée dans le saladier")
	game.press(game.bowl_center())
	game.release(Vector2(game.size.x - 10, 20))
	_check(game.spills.size() == 1 and game.filled == 0, "farcir : farce renversée sur la table")
	game.free()


## Le Noupi Quizz : trois manches, une bonne réponse = un point.
func _test_quiz() -> void:
	var g: Node = root.get_node("Game")
	g.reset()
	_check(Quiz.stars_for(13, 13) == 3 and Quiz.stars_for(9, 13) == 2 and Quiz.stars_for(4, 13) == 1, "quiz : étoiles")
	for q in Quiz.CRISPY + Quiz.FINAL:
		_check(q[1] != q[2] and q[1] != q[3] and q[2] != q[3], "quiz : trois réponses différentes (%s)" % q[0])
	var game := _open(Quiz)
	var total := 0
	for r in Quiz.ROUNDS:
		total += r["count"]
	_check(game.questions.size() == total, "quiz : %d questions" % game.questions.size())
	_check(not game.questions.any(func(q): return q["text"].contains("Barbu") or q["text"].contains("œuf")),
			"quiz : pas de question sur l'œuf d'or sans l'avoir eu")
	var rounds_seen := {}
	var guard := 0
	while not game.finished and guard < 2000:
		guard += 1
		if game.state == "question":
			var q: Dictionary = game.current()
			rounds_seen[q["round"]] = true
			_check(q["answers"].size() == (2 if q["round"] == 1 else 3), "quiz : bon nombre de réponses")
			_check(game._buttons.size() == q["answers"].size(), "quiz : un bouton par réponse")
			game._buttons[q["correct"]].pressed.emit()
		game.simulate(0.1)
	_check(game.finished and game.score == total and game.stars == 3, "quiz : sans faute, 3 étoiles (%d/%d)" % [game.score, total])
	_check(rounds_seen.size() == 3, "quiz : trois manches jouées")
	game.free()
	# Personne ne répond : le temps s'écoule à chaque question, 1 étoile.
	game = _open(Quiz)
	guard = 0
	while not game.finished and guard < 5000:
		guard += 1
		game.simulate(0.1)
	_check(game.finished and game.score == 0 and game.stars == 1, "quiz : temps écoulé partout, 1 étoile")
	game.free()
	# Avec l'œuf d'or et le Barbu : une question sur eux au Grand Final.
	g.golden_egg = true
	g.barbu = true
	game = _open(Quiz)
	_check(game.questions.any(func(q): return q["round"] == 2 and (q["text"].contains("Barbu") or q["text"].contains("œuf"))),
			"quiz : question sur l'œuf d'or ou le Barbu au final")
	game.free()
	g.reset()
