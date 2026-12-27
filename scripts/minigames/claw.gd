extends MiniGame
## Mini-jeu « Pince à peluches », avant de manger : les étoiles des mini-jeux ont rapporté
## des jetons (Game.tokens), et chaque jeton permet un essai.
## La pince va et vient au-dessus des peluches ; on la lâche au bon moment.
## - pile au-dessus d'une peluche : elle l'attrape et la dépose dans la sortie (gagnée !) ;
## - un peu à côté : elle l'attrape, mais la peluche glisse en remontant ;
## - trop loin : la pince se referme sur du vide.
## Pas d'étoiles : les peluches gagnées vont dans la collection (Game.plushies), pour la suite du jeu.
## « Plus tard » ferme le mini-jeu sans finir l'étape (done renvoie -1).
## L'œuf d'or : une pièce cachée, une seule dans la vitrine, plus petite, qui roule d'un côté à l'autre
## et qu'il faut attraper presque au pixel près. Attrapé, il se dévoile (« Pièce cachée ! ») et va dans le sac.

const Plushies := preload("res://scripts/plushies.gd")
const MACHINE_SIZE := Vector2(240, 156)
const ZOOM := 1.5                ## taille des peluches (sprites 20x20)
const CATCH_DISTANCE := 5.0      ## écart (pixels) entre la pince et la peluche pour l'attraper bien...
const SLIP_DISTANCE := 11.0      ## ... pour l'attraper mal (elle glisse en remontant)
const SPEED_MIN := 60.0          ## vitesse de la pince (pixels / s), tirée au hasard à chaque essai
const SPEED_MAX := 85.0
const DOWN_TIME := 0.7
const CLOSE_TIME := 0.25
const UP_TIME := 0.7
const CARRY_SPEED := 90.0
const RELEASE_TIME := 0.45
const CHUTE_WIDTH := 40.0        ## la sortie, à gauche de la vitrine
const SLOTS := 6                 ## nombre de peluches dans la vitrine
const EGG := "oeuf_or"
const EGG_CHANCE := 1.0          ## probabilité que l'œuf d'or soit dans la vitrine (1.0 : à chaque partie)
const EGG_CATCH := 2.5           ## l'œuf d'or : bien plus dur à attraper...
const EGG_SLIP := 7.0
const EGG_ROLL := 7.0            ## ... et il roule de ± 7 pixels
const EGG_ROLL_SPEED := 1.6

enum State { AIM, DOWN, CLOSE, UP, CARRY, RELEASE, REVEAL, OVER }

var state := State.AIM
var claw_x := 30.0       # position de la pince, depuis le bord gauche de la vitrine
var depth := 0.0         # 0 : en haut, 1 : en bas, sur les peluches
var closed := false
var prizes: Array = []   # peluches dans la vitrine : {"id", "x", "fall"} (fall : hauteur restant à tomber)
var held = null          # peluche tenue par la pince (même forme), ou null
var won: Array[String] = []
var last_result := ""    # « catch », « slip » ou « miss » : résultat du dernier essai
var _speed := 70.0
var _dir := 1.0
var _timer := 0.0
var _target = null       # peluche visée par l'essai en cours
var _slipped := false
var _textures := {}
var _feedback := ""
var _feedback_color := Color.WHITE
var _drop_button: Button
var _later_button: Button
var _egg_texture: Texture2D
var _egg_won := false
var _time := 0.0
var _reveal_time := 0.0
var _reveal_button: Button


func _ready() -> void:
	super()
	setup("Pince à peluches", "Lâche la pince pile au-dessus d'une peluche !")
	for id in Plushies.ORDER:
		_textures[id] = Plushies.texture(id)
	_egg_texture = load("res://assets/sprites/golden_egg.png")
	var egg_slot := randi_range(1, SLOTS - 2) if not Game.golden_egg and randf() < EGG_CHANCE else -1
	for i in SLOTS:
		var id: String = EGG if i == egg_slot else Plushies.ORDER.pick_random()
		prizes.append({"id": id, "x": slot_x(i) + randf_range(-3.0, 3.0), "fall": 0.0})
	_drop_button = add_button("Lâcher", 1, drop)
	_later_button = add_button("Plus tard", 1, _on_later)
	_later_button.offset_top -= 34
	_later_button.offset_bottom -= 34
	_new_try()
	if Game.tokens <= 0:  # plus de jeton (partie quittée pendant le dernier essai) : on termine l'étape
		_end_try.call_deferred()


func machine_rect() -> Rect2:
	return Rect2(Vector2(size.x / 2.0 - 168.0, 48.0), MACHINE_SIZE)


func slot_x(i: int) -> float:
	return CHUTE_WIDTH + 22.0 + i * 31.0


func claw_min() -> float:
	return 18.0


func claw_max() -> float:
	return MACHINE_SIZE.x - 18.0


func _new_try() -> void:
	_speed = randf_range(SPEED_MIN, SPEED_MAX) * Game.pace()
	state = State.AIM
	closed = false
	depth = 0.0
	_target = null
	_slipped = false


static func grab_result(distance: float, egg := false) -> String:
	var k := Game.tolerance()
	if distance <= (EGG_CATCH if egg else CATCH_DISTANCE) * k:
		return "catch"
	if distance <= (EGG_SLIP if egg else SLIP_DISTANCE) * k:
		return "slip"
	return "miss"


## Position d'une peluche dans la vitrine (l'œuf d'or roule d'un côté à l'autre).
func prize_x(prize: Dictionary) -> float:
	if prize["id"] == EGG and prize["fall"] <= 0.0:
		return prize["x"] + sin(_time * EGG_ROLL_SPEED) * EGG_ROLL
	return prize["x"]


## La peluche la plus proche de la pince (ou null si la vitrine est vide).
func nearest_prize():
	var best = null
	for prize in prizes:
		if best == null or absf(prize_x(prize) - claw_x) < absf(prize_x(best) - claw_x):
			best = prize
	return best


## Lâche la pince (bouton, Espace / Entrée). Un jeton est utilisé.
func drop() -> void:
	if finished or state != State.AIM or not Game.use_token():
		return
	state = State.DOWN
	_timer = 0.0
	_target = nearest_prize()
	last_result = grab_result(absf(prize_x(_target) - claw_x), _target["id"] == EGG) if _target != null else "miss"
	_feedback = ""
	Sfx.play("creak")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		if state == State.REVEAL:
			close_reveal()
		else:
			drop()
		get_viewport().set_input_as_handled()


func _on_later() -> void:
	if state == State.AIM:
		done.emit(-1)  # on revient plus tard : les jetons restants sont gardés


func _process(delta: float) -> void:
	if finished:
		return
	if state == State.REVEAL:
		_process_reveal(delta)
	simulate(delta)
	_drop_button.disabled = state != State.AIM
	_later_button.disabled = state != State.AIM
	_drop_button.visible = state != State.REVEAL
	_later_button.visible = state != State.REVEAL
	queue_redraw()


func simulate(delta: float) -> void:
	_time += delta
	for prize in prizes:  # une peluche lâchée retombe dans la vitrine
		prize["fall"] = maxf(0.0, prize["fall"] - 220.0 * delta)
	_timer += delta
	match state:
		State.AIM:
			claw_x += _dir * _speed * delta
			if claw_x >= claw_max():
				claw_x = claw_max()
				_dir = -1.0
			elif claw_x <= claw_min():
				claw_x = claw_min()
				_dir = 1.0
		State.DOWN:
			depth = minf(1.0, _timer / DOWN_TIME)
			if depth >= 1.0:
				state = State.CLOSE
				_timer = 0.0
		State.CLOSE:
			closed = true
			if _timer >= CLOSE_TIME:
				if last_result == "miss":
					_say("Raté !", Color(1.0, 0.45, 0.4))
					Sfx.play("oops")
				else:
					held = _target
					held["x"] = prize_x(held)  # l'œuf d'or s'arrête de rouler
					prizes.erase(held)
					Sfx.play("pickup")
				state = State.UP
				_timer = 0.0
		State.UP:
			depth = maxf(0.0, 1.0 - _timer / UP_TIME)
			if held != null and last_result == "slip" and depth <= 0.5 and not _slipped:
				_slipped = true
				held["x"] = clampf(claw_x, slot_x(0), slot_x(SLOTS - 1))
				held["fall"] = 0.5 * _drop_height()
				prizes.append(held)
				held = null
				_say("Ça a glissé !", Color(1.0, 0.85, 0.4))
				Sfx.play("oops")
			if depth <= 0.0:
				if held != null:
					state = State.CARRY
				else:
					_end_try()
		State.CARRY:
			var target := CHUTE_WIDTH / 2.0
			claw_x = move_toward(claw_x, target, CARRY_SPEED * delta)
			if is_equal_approx(claw_x, target):
				state = State.RELEASE
				_timer = 0.0
				closed = false
		State.RELEASE:
			if _timer >= RELEASE_TIME and held["id"] == EGG:
				held = null
				_egg_won = true
				Game.catch_golden_egg()
				prizes.append({"id": Plushies.ORDER.pick_random(), "x": _free_slot(), "fall": _drop_height()})
				_open_reveal()
			elif _timer >= RELEASE_TIME:
				var id: String = held["id"]
				held = null
				won.append(id)
				Game.add_plushie(id)
				_say("Gagné : %s !" % Plushies.plush_name(id), Color(0.6, 1.0, 0.5))
				Sfx.play("step_done")
				# Une nouvelle peluche prend la place libre.
				prizes.append({"id": Plushies.ORDER.pick_random(), "x": _free_slot(), "fall": _drop_height()})
				_end_try()


## La pièce cachée se dévoile : rayons dorés, l'œuf qui flotte, et sa description.
func _open_reveal() -> void:
	state = State.REVEAL
	_reveal_time = 0.0
	_title.hide()
	_hint.hide()
	Sfx.play("sparkle", 0.0)
	_reveal_button = add_button("Super !", 0, close_reveal)


func close_reveal() -> void:
	if state != State.REVEAL or _reveal_time < 0.6:
		return
	_reveal_button.queue_free()
	_reveal_button = null
	_title.show()
	_hint.show()
	_end_try()


func _drop_height() -> float:
	return MACHINE_SIZE.y - 40.0


func _free_slot() -> float:
	var best := slot_x(0)
	var best_gap := -1.0
	for i in SLOTS:
		var gap := INF
		for prize in prizes:
			gap = minf(gap, absf(prize["x"] - slot_x(i)))
		if gap > best_gap:
			best_gap = gap
			best = slot_x(i)
	return best


func _end_try() -> void:
	if Game.tokens > 0:
		_new_try()
		return
	state = State.OVER
	var stars := 3 if not won.is_empty() or _egg_won else 1
	var message := "Plus de jetons ! "
	if won.is_empty() and not _egg_won and Game.plushies.is_empty() and not Game.golden_egg:
		# Personne ne repart les mains vides : la machine lâche une peluche toute seule.
		var gift: String = Plushies.ORDER.pick_random()
		won.append(gift)
		Game.add_plushie(gift)
		Sfx.play("powerup", 0.0)
		message += "La machine a eu pitié : une peluche tombe toute seule dans la trappe ! "
	if _egg_won:
		var names := won.map(func(id: String) -> String: return Plushies.plush_name(id))
		message += "Tu as gagné l'Œuf d'or%s ! Pose-le près du feu de camp." % ((", " + ", ".join(names)) if not won.is_empty() else "")
	elif won.is_empty():
		message += "Pas de peluche cette fois… Tu retenteras ta chance au prochain méchoui. À table !"
	else:
		var names := won.map(func(id: String) -> String: return Plushies.plush_name(id))
		message += "Tu as gagné : %s. À table !" % ", ".join(names)
	finish(stars, message, false)


func _say(text: String, color: Color) -> void:
	_feedback = text
	_feedback_color = color


func _draw_plush(id: String, bottom_center: Vector2) -> void:
	if id == EGG:
		var egg_size := Vector2(16, 16) * ZOOM
		draw_texture_rect(_egg_texture, Rect2(bottom_center - Vector2(egg_size.x / 2.0, egg_size.y - 4.0 * ZOOM), egg_size), false)
		var glint := bottom_center + Vector2(-3, -15) * ZOOM / 1.5
		if int(_time * 2.0) % 3 == 0:  # petit éclat qui scintille
			draw_line(glint + Vector2(-3, 0), glint + Vector2(3, 0), Color(1, 1, 0.85), 1.0)
			draw_line(glint + Vector2(0, -3), glint + Vector2(0, 3), Color(1, 1, 0.85), 1.0)
		return
	var tex: Texture2D = _textures[id]
	var plush_size := Vector2(tex.get_size()) * ZOOM
	draw_texture_rect(tex, Rect2(bottom_center - Vector2(plush_size.x / 2.0, plush_size.y), plush_size), false)


func _draw_game() -> void:
	var font := get_theme_default_font()
	var machine := machine_rect()
	var origin := machine.position
	var floor_y := machine.end.y - 4.0
	var rail_y := origin.y + 8.0

	# La vitrine : cadre, vitre sombre, reflets.
	draw_rect(machine.grow(5), Color(0.85, 0.35, 0.5))
	draw_rect(machine.grow(5), Color(0.13, 0.12, 0.2), false, 1.0)
	draw_rect(machine, Color(0.12, 0.14, 0.25))
	for k in 2:
		var x0 := origin.x + 150.0 + k * 14.0
		draw_line(Vector2(x0, origin.y + 4), Vector2(x0 - 40, origin.y + 60), Color(1, 1, 1, 0.08), 3.0)
	# La sortie, à gauche.
	var chute := Rect2(origin.x, floor_y - 16, CHUTE_WIDTH, machine.end.y - floor_y + 16)
	draw_rect(chute, Color(0.05, 0.05, 0.1))
	draw_rect(Rect2(origin.x + CHUTE_WIDTH, floor_y - 22, 3, 26), Color(0.85, 0.35, 0.5))
	draw_string(font, Vector2(origin.x, floor_y - 3), "SORTIE", HORIZONTAL_ALIGNMENT_CENTER, CHUTE_WIDTH, 7, Color(1, 1, 1, 0.6))

	# Les peluches dans la vitrine.
	for prize in prizes:
		_draw_plush(prize["id"], Vector2(origin.x + prize_x(prize), floor_y - prize["fall"]))

	# Le rail, le câble et la pince.
	draw_line(Vector2(origin.x + 4, rail_y), Vector2(machine.end.x - 4, rail_y), Color(0.7, 0.7, 0.75), 2.0)
	var reach := floor_y - 34.0 - rail_y  # en bas, la pince est sur le haut des peluches
	var head := Vector2(origin.x + claw_x, rail_y + 6.0 + depth * reach)
	draw_line(Vector2(head.x, rail_y), head, Color(0.8, 0.8, 0.85), 1.0)
	draw_rect(Rect2(head - Vector2(6, 3), Vector2(12, 5)), Color(0.75, 0.75, 0.8))
	var spread := 4.0 if closed else 9.0
	for side in [-1.0, 1.0]:
		var knee := head + Vector2(side * spread, 7)
		var tip := head + Vector2(side * (spread - 3.0), 12)
		draw_polyline(PackedVector2Array([head + Vector2(side * 3, 2), knee, tip]), Color(0.75, 0.75, 0.8), 2.0)
	if held != null:
		var hold_bottom := head + Vector2(0, 32)
		if state == State.RELEASE:  # elle tombe dans la sortie
			hold_bottom.y += (floor_y + 10 - hold_bottom.y) * minf(1.0, _timer / RELEASE_TIME)
		_draw_plush(held["id"], hold_bottom)

	# À droite : jetons et collection.
	var panel_x := machine.end.x + 12.0
	var panel_w := size.x - panel_x - 6.0
	draw_string(font, Vector2(panel_x, origin.y + 6), "Jetons : %d" % Game.tokens, HORIZONTAL_ALIGNMENT_CENTER, panel_w, 11, Color(1.0, 0.85, 0.3))
	draw_string(font, Vector2(panel_x, origin.y + 26), "Collection", HORIZONTAL_ALIGNMENT_CENTER, panel_w, 9)
	for i in Plushies.ORDER.size():
		var id: String = Plushies.ORDER[i]
		var count: int = Game.plushies.get(id, 0)
		var cx := panel_x + panel_w * (i + 0.5) / Plushies.ORDER.size()
		var icon := Rect2(Vector2(cx - 10, origin.y + 32), Vector2(20, 20))
		draw_texture_rect(_textures[id], icon, false, Color.WHITE if count > 0 else Color(0, 0, 0, 0.6))
		draw_string(font, Vector2(cx - 10, icon.end.y + 9), "x%d" % count, HORIZONTAL_ALIGNMENT_CENTER, 20, 8,
				Color.WHITE if count > 0 else Color(0.5, 0.5, 0.55))

	if Game.golden_egg:  # la pièce cachée, sous la collection
		draw_texture_rect(_egg_texture, Rect2(Vector2(panel_x + panel_w / 2.0 - 10, origin.y + 70), Vector2(20, 20)), false)
		draw_string(font, Vector2(panel_x, origin.y + 98), "Œuf d'or !", HORIZONTAL_ALIGNMENT_CENTER, panel_w, 8, Color(1.0, 0.85, 0.3))

	if _feedback != "":
		var pos := Vector2(origin.x, origin.y + 30)
		draw_string_outline(font, pos, _feedback, HORIZONTAL_ALIGNMENT_CENTER, MACHINE_SIZE.x, 12, 4, Color.BLACK)
		draw_string(font, pos, _feedback, HORIZONTAL_ALIGNMENT_CENTER, MACHINE_SIZE.x, 12, _feedback_color)

	if state == State.REVEAL:
		_draw_reveal(font)


func _process_reveal(delta: float) -> void:
	_reveal_time += delta


func _draw_reveal(font: Font) -> void:
	var k := minf(1.0, _reveal_time / 0.5)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.1, 0.88 * k))
	var c := Vector2(size.x / 2.0, 84.0)
	for i in 12:  # rayons dorés qui tournent
		var a := _reveal_time * 0.6 + i * TAU / 12.0
		draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a - 0.12) * 120.0 * k, c + Vector2.from_angle(a + 0.12) * 120.0 * k]),
				Color(1.0, 0.8, 0.25, 0.18))
	var egg_size := Vector2(48, 48) * k
	var bob := sin(_reveal_time * 3.0) * 3.0
	draw_texture_rect(_egg_texture, Rect2(c - egg_size / 2.0 + Vector2(0, bob), egg_size), false)
	for i in 5:  # étincelles autour
		var a := _reveal_time * 1.7 + i * TAU / 5.0
		var p := c + Vector2(cos(a) * 34.0, sin(a) * 22.0)
		draw_line(p + Vector2(-2, 0), p + Vector2(2, 0), Color(1, 1, 0.8), 1.0)
		draw_line(p + Vector2(0, -2), p + Vector2(0, 2), Color(1, 1, 0.8), 1.0)
	if _reveal_time < 0.4:
		return
	var title := "PIÈCE CACHÉE !"
	draw_string_outline(font, Vector2(0, 30), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, 5, Color(0.35, 0.18, 0.02))
	draw_string(font, Vector2(0, 30), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, Color(1.0, 0.85, 0.3))
	var lines := [
		"L'Œuf d'or des Anciens",
		"Il est tout chaud… et quelque chose bouge à l'intérieur !",
		"Pose-le près du feu de camp : il lui faut du temps pour éclore.",
	]
	for i in lines.size():
		var y := 130.0 + i * 14.0
		var size_px := 12 if i == 0 else 9
		draw_string_outline(font, Vector2(0, y), lines[i], HORIZONTAL_ALIGNMENT_CENTER, size.x, size_px, 3, Color.BLACK)
		draw_string(font, Vector2(0, y), lines[i], HORIZONTAL_ALIGNMENT_CENTER, size.x, size_px,
				Color(1.0, 0.9, 0.5) if i == 0 else Color.WHITE)
