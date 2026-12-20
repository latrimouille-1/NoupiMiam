extends Node2D
## Combat contre les pigeons pirates de l'espace, autour du repas.
## - les nids dans les arbres font apparaître des pigeons (corsaires et astro-pirates),
##   qui volent jusqu'au méchoui et le mangent ;
## - l'héroïne tire à l'arc (bouton « Tirer ») : la flèche part vers le pigeon ou le nid le plus proche
##   à portée. Un pigeon touché s'enfuit ; un nid tombe après 4 flèches. Les flèches retombent au sol
##   et se ramassent en marchant dessus ;
## - les peluches gagnées à la pince gardent la table : elles chassent les pigeons qui s'approchent ;
## - quand tous les nids sont détruits, le Capitaine Roucoule descend en personne (7 flèches),
##   et appelle des corsaires en renfort tant qu'il est là ;
## - gagné quand le capitaine s'enfuit ; perdu si le méchoui est entièrement mangé.
## La logique (simulate) ne dépend pas de l'affichage : les tests la font tourner sans écran.

signal won
signal lost

const Plushies := preload("res://scripts/plushies.gd")
const TEXTURES := {
	"corsaire": preload("res://assets/sprites/pigeon_corsaire_anim.png"),
	"astro": preload("res://assets/sprites/pigeon_astro_anim.png"),
	"capitaine": preload("res://assets/sprites/pigeon_capitaine_anim.png"),
	"nid": preload("res://assets/sprites/nest.png"),
	"fleche": preload("res://assets/sprites/arrow.png"),
}
const MEAL_MAX := 100.0
const EAT_RATE := {"corsaire": 1.6, "astro": 1.3, "capitaine": 4.0}  ## bouchées par seconde
const SPEED := {"corsaire": 26.0, "astro": 38.0, "capitaine": 20.0}  ## pixels par seconde
const CAPTAIN_HP := 7
const ESCORT_INTERVAL := 4.5    ## le capitaine appelle un corsaire en renfort toutes les 4,5 secondes
const NEST_HP := 4
const NEST_INTERVAL := 5.0       ## un pigeon par nid toutes les 5 secondes
const MAX_PIGEONS := 8
const WALKER_CHANCE := 0.4       ## part des pigeons qui se posent et finissent à pied
const LAND_DISTANCE := 56.0      ## ils se posent à cette distance du méchoui
const WALK_FACTOR := 0.75        ## à pied, ils vont à 75 % de leur vitesse en vol
const FLY_HEIGHT := 6.0          ## hauteur de vol (écart entre le pigeon et son ombre)
## Images des bandes d'animation (pigeon_*_anim.png) : vol 0-2, marche 3-6, picore 7.
const FLY_FRAMES := [0, 1, 2, 1]
const WALK_FRAMES := [5, 6, 4, 3]  # la tête jaillit en avant puis reste en place pendant que le corps avance
const WALK_STEP := 2.5             ## pixels parcourus par image de marche
const RANGE := 110.0             ## portée de l'arc
const SHOT_COOLDOWN := 0.5
const ARROW_SPEED := 240.0
const PICK_RADIUS := 10.0        ## pour ramasser une flèche au sol
const GUARD_RADIUS := 46.0       ## les peluches chassent les pigeons à cette distance
const GUARD_COOLDOWN := {"panda": 2.0, "nounours": 3.0, "pyjama": 2.5}
## Places des peluches autour de la table (par rapport au plat).
const GUARD_SPOTS := [Vector2(-38, 12), Vector2(38, 12), Vector2(0, 32), Vector2(-24, 30), Vector2(24, 30), Vector2(0, -22)]

var meal := MEAL_MAX
var arrows := 0
var pigeons: Array = []   # {"type", "pos", "hp", "state" (fly/eat/flee), "offset", "t", "flee_dir"}
var nests: Array = []     # {"pos", "hp", "timer"}
var flying: Array = []    # flèches en vol : {"pos", "target", "last"}
var dropped: Array = []   # flèches au sol (positions)
var guards: Array = []    # {"id", "home", "timer", "hop"}
var captain_called := false
var over := false
var meal_point := Vector2.ZERO  # le plat, que les pigeons visent
var player: Node2D               # l'héroïne (ou un simple Node2D dans les tests)
var dish: Node2D                 # le plat sur la table : il rapetisse quand les pigeons mangent
var _cooldown := 0.0
var _time := 0.0
var _captain_delay := -1.0
var _escort_timer := ESCORT_INTERVAL
var _hud: Control
var _plush_textures := {}  # chargées d'avance : pas de chargement pendant _draw
var _meal_bar: ProgressBar
var _info: Label
var _shoot_button: Button


## table_point : position du plat ; nest_points : arbres où les pigeons ont fait leurs nids.
func setup(table_point: Vector2, nest_points: Array, guardian_ids: Array, arrow_count: int, hero: Node2D) -> void:
	meal_point = table_point
	player = hero
	arrows = arrow_count
	for i in nest_points.size():
		nests.append({"pos": nest_points[i], "hp": NEST_HP, "timer": 1.0 + i * 1.0})
	for id in Plushies.ORDER:
		_plush_textures[id] = Plushies.texture(id)
	for i in mini(guardian_ids.size(), GUARD_SPOTS.size()):
		var id: String = guardian_ids[i]
		guards.append({"id": id, "home": table_point + GUARD_SPOTS[i], "timer": 0.5 * i, "hop": 0.0, "to": Vector2.ZERO})
	z_index = 20  # les pigeons volent au-dessus des arbres


## Les peluches gardiennes : une par peluche gagnée.
static func guardian_list(plushies: Dictionary) -> Array:
	var result := []
	for id in Plushies.ORDER:
		for i in plushies.get(id, 0):
			result.append(id)
	return result


# --- Interface -------------------------------------------------------------

## Barre du méchoui, nids restants, et le bouton « Tirer », dans la couche d'interface.
func build_hud(ui: CanvasLayer) -> void:
	_hud = Control.new()
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_hud)
	var box := VBoxContainer.new()
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.offset_left = -70
	box.offset_right = 70
	box.offset_top = 36
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(box)
	_info = Label.new()
	_info.add_theme_font_size_override("font_size", 9)
	_info.add_theme_color_override("font_outline_color", Color.BLACK)
	_info.add_theme_constant_override("outline_size", 3)
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_info)
	_meal_bar = ProgressBar.new()
	_meal_bar.max_value = MEAL_MAX
	_meal_bar.show_percentage = false
	_meal_bar.custom_minimum_size = Vector2(140, 7)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.13, 0.12, 0.2, 0.9)
	bg.set_border_width_all(1)
	bg.border_color = Color.WHITE
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.87, 0.44, 0.15)
	_meal_bar.add_theme_stylebox_override("background", bg)
	_meal_bar.add_theme_stylebox_override("fill", fill)
	box.add_child(_meal_bar)
	_shoot_button = Button.new()
	_shoot_button.focus_mode = Control.FOCUS_NONE
	_shoot_button.add_theme_font_size_override("font_size", 12)
	_shoot_button.anchor_left = 1.0
	_shoot_button.anchor_right = 1.0
	_shoot_button.anchor_top = 1.0
	_shoot_button.anchor_bottom = 1.0
	_shoot_button.offset_left = -96
	_shoot_button.offset_right = -8
	_shoot_button.offset_top = -44
	_shoot_button.offset_bottom = -8
	_shoot_button.add_to_group("touch_ui")
	_shoot_button.pressed.connect(shoot)
	_hud.add_child(_shoot_button)
	_update_hud()


func remove_hud() -> void:
	if _hud:
		_hud.queue_free()
		_hud = null


func _update_hud() -> void:
	if _hud == null:
		return
	_meal_bar.value = meal
	var left := nests.size()
	_info.text = ("Méchoui : %d %%   Nids : %d" % [ceili(meal), left]) if not captain_called \
			else "Méchoui : %d %%   Le capitaine !" % ceili(meal)
	_shoot_button.text = "Tirer (%d)" % arrows
	_shoot_button.disabled = over or arrows <= 0 or current_target() == null


func _unhandled_input(event: InputEvent) -> void:
	if not over and event.is_action_pressed("ui_accept"):
		shoot()
		get_viewport().set_input_as_handled()


# --- Logique ---------------------------------------------------------------

func _process(delta: float) -> void:
	simulate(delta)
	_update_hud()
	if dish:
		dish.scale = Vector2.ONE * lerpf(0.35, 1.0, meal / MEAL_MAX)
	queue_redraw()


func simulate(delta: float) -> void:
	if over:
		return
	_time += delta
	_cooldown = maxf(0.0, _cooldown - delta)
	_update_nests(delta)
	_update_pigeons(delta)
	_update_arrows(delta)
	_update_guards(delta)
	_pick_up_arrows()
	if nests.is_empty() and not captain_called:
		if _captain_delay < 0.0:
			_captain_delay = 2.0
		_captain_delay -= delta
		if _captain_delay <= 0.0:
			call_captain()
	if captain_called and _captain_alive():
		_escort_timer -= delta
		if _escort_timer <= 0.0:
			_escort_timer = ESCORT_INTERVAL
			if pigeons.size() < MAX_PIGEONS:  # un corsaire descend du ciel, d'un côté ou de l'autre
				spawn_pigeon("corsaire", meal_point + Vector2.from_angle(randf_range(-PI * 0.9, -PI * 0.1)) * 170.0)
	if meal <= 0.0:
		meal = 0.0
		over = true
		lost.emit()
	elif captain_called and not _has_enemies():
		over = true
		won.emit()


func _captain_alive() -> bool:
	for p in pigeons:
		if p["type"] == "capitaine" and p["state"] != "flee":
			return true
	return false


func _has_enemies() -> bool:
	for p in pigeons:
		if p["state"] != "flee":
			return true
	return false


func _update_nests(delta: float) -> void:
	for nest in nests:
		nest["timer"] -= delta
		if nest["timer"] <= 0.0:
			nest["timer"] = NEST_INTERVAL
			if pigeons.size() < MAX_PIGEONS:
				spawn_pigeon("astro" if randf() < 0.35 else "corsaire", nest["pos"])


func spawn_pigeon(type: String, at: Vector2) -> Dictionary:
	var pigeon := {"type": type, "pos": at, "hp": CAPTAIN_HP if type == "capitaine" else 1, "state": "fly",
			"offset": Vector2(randf_range(-10, 10), randf_range(-4, 4)), "t": randf() * TAU, "flee_dir": Vector2.UP,
			"walker": type != "capitaine" and randf() < WALKER_CHANCE, "alt": FLY_HEIGHT, "steps": 0.0, "right": false}
	pigeons.append(pigeon)
	return pigeon


## Image d'animation du pigeon : battements d'ailes en vol, marche avec la tête qui va et vient,
## coups de bec quand il mange.
static func pigeon_frame(p: Dictionary) -> int:
	match p["state"]:
		"walk":
			return WALK_FRAMES[int(p["steps"] / WALK_STEP) % WALK_FRAMES.size()]
		"eat":
			if p["alt"] > 0.0 and not p["walker"]:
				return FLY_FRAMES[int(p["t"] * 12.0) % FLY_FRAMES.size()]  # il se pose sur le plat
			return 7 if int(p["t"] * 5.0) % 2 == 0 else 3
		"flee":
			return FLY_FRAMES[int(p["t"] * 18.0) % FLY_FRAMES.size()]  # il bat des ailes plus vite
	return FLY_FRAMES[int(p["t"] * 12.0) % FLY_FRAMES.size()]


## Le Capitaine Roucoule descend du ciel, au-dessus du repas.
func call_captain() -> void:
	captain_called = true
	spawn_pigeon("capitaine", meal_point + Vector2(0, -150))
	Sfx.play("coo", 0.0)


func _update_pigeons(delta: float) -> void:
	for p in pigeons:
		p["t"] += delta
		match p["state"]:
			"fly":
				var target: Vector2 = meal_point + p["offset"]
				var to: Vector2 = target - p["pos"]
				p["right"] = to.x > 0.0
				if to.length() <= 3.0:
					p["state"] = "eat"
				elif p["walker"] and to.length() <= LAND_DISTANCE:
					p["state"] = "walk"  # il se pose et finit à pied
				else:
					var wobble := Vector2(0, sin(p["t"] * 6.0) * 10.0) * delta  # vol un peu ondulant
					p["pos"] += to.normalized() * minf(SPEED[p["type"]] * delta, to.length()) + wobble
			"walk":
				var to: Vector2 = meal_point + p["offset"] - p["pos"]
				p["alt"] = maxf(p["alt"] - 30.0 * delta, 0.0)
				if to.length() <= 3.0:
					p["state"] = "eat"
				else:
					var step := minf(SPEED[p["type"]] * WALK_FACTOR * delta, to.length())
					p["pos"] += to.normalized() * step
					p["steps"] += step
			"eat":
				p["alt"] = maxf(p["alt"] - 30.0 * delta, 0.0)
				meal -= EAT_RATE[p["type"]] * delta
			"flee":
				p["alt"] = minf(p["alt"] + 30.0 * delta, FLY_HEIGHT)
				p["right"] = p["flee_dir"].x > 0.0
				p["pos"] += p["flee_dir"] * 90.0 * delta
	pigeons = pigeons.filter(func(p: Dictionary) -> bool:
		return p["state"] != "flee" or p["pos"].distance_to(meal_point) < 400.0)


## Le pigeon s'enfuit (touché par une flèche, ou chassé par une peluche).
func scare(p: Dictionary) -> void:
	if p["state"] == "flee":
		return
	p["state"] = "flee"
	var away: Vector2 = p["pos"] - meal_point
	p["flee_dir"] = (away.normalized() if away.length() > 1.0 else Vector2.RIGHT) * 0.6 + Vector2(0, -0.8)
	p["flee_dir"] = p["flee_dir"].normalized()


## Cible du prochain tir : le pigeon (pas en fuite) ou le nid le plus proche à portée.
func current_target():
	if player == null:
		return null
	var best = null
	var best_distance := RANGE
	for p in pigeons:
		if p["state"] != "flee" and p["pos"].distance_to(player.global_position) <= best_distance:
			best = p
			best_distance = p["pos"].distance_to(player.global_position)
	for nest in nests:
		if nest["pos"].distance_to(player.global_position) <= best_distance:
			best = nest
			best_distance = nest["pos"].distance_to(player.global_position)
	return best


## Tire une flèche vers la cible la plus proche. Renvoie true si une flèche est partie.
func shoot() -> bool:
	if over or arrows <= 0 or _cooldown > 0.0:
		return false
	var target = current_target()
	if target == null:
		return false
	arrows -= 1
	_cooldown = SHOT_COOLDOWN
	flying.append({"pos": player.global_position + Vector2(0, -8), "target": target, "last": target["pos"]})
	Sfx.play("twang")
	return true


func _update_arrows(delta: float) -> void:
	for arrow in flying.duplicate():
		var target = arrow["target"]
		if target != null and (target in pigeons or target in nests):
			arrow["last"] = target["pos"]  # la flèche suit sa cible
		else:
			arrow["target"] = null
		var to: Vector2 = arrow["last"] - arrow["pos"]
		var step := ARROW_SPEED * delta
		if to.length() > step:
			arrow["pos"] += to.normalized() * step
			continue
		flying.erase(arrow)
		if arrow["target"] != null:
			_hit(arrow["target"])
		# La flèche retombe au sol, on pourra la ramasser.
		dropped.append(arrow["last"] + Vector2(randf_range(-6, 6), 12))


func _hit(target: Dictionary) -> void:
	Sfx.play("hit")
	if target in nests:
		target["hp"] -= 1
		if target["hp"] <= 0:
			nests.erase(target)
			Sfx.play("crack")
		return
	if target["state"] == "flee":
		return
	target["hp"] -= 1
	if target["hp"] <= 0:
		scare(target)
		Sfx.play("coo")


func _update_guards(delta: float) -> void:
	for guard in guards:
		guard["hop"] = maxf(0.0, guard["hop"] - delta)
		guard["timer"] -= delta
		if guard["timer"] > 0.0:
			continue
		for p in pigeons:
			# Le capitaine ne craint pas les peluches : il faut l'arc.
			if p["state"] != "flee" and p["type"] != "capitaine" and p["pos"].distance_to(guard["home"]) <= GUARD_RADIUS:
				scare(p)
				guard["timer"] = GUARD_COOLDOWN[guard["id"]]
				guard["hop"] = 0.3
				guard["to"] = p["pos"]
				Sfx.play("brush")
				break


func _pick_up_arrows() -> void:
	if player == null:
		return
	for spot in dropped.duplicate():
		if spot.distance_to(player.global_position) <= PICK_RADIUS:
			dropped.erase(spot)
			arrows += 1
			Sfx.play("pickup", 0.06, -6.0)


# --- Dessin ----------------------------------------------------------------

func _draw() -> void:
	for spot in dropped:  # flèches plantées dans l'herbe
		draw_line(spot + Vector2(-3, -4), spot + Vector2(2, 1), Color(0.55, 0.34, 0.23), 1.0)
		draw_rect(Rect2(spot + Vector2(-4, -5), Vector2(2, 2)), Color(0.85, 0.2, 0.25))
	for nest in nests:
		var nest_tex: Texture2D = TEXTURES["nid"]
		draw_texture(nest_tex, nest["pos"] - Vector2(8, 8))
		for k in nest["hp"]:  # points de vie du nid
			draw_rect(Rect2(nest["pos"] + Vector2(-5 + k * 4, 4), Vector2(3, 2)), Color(1.0, 0.85, 0.3))
	for guard in guards:
		var pos: Vector2 = guard["home"]
		if guard["hop"] > 0.0:  # petit bond vers le pigeon chassé
			var k := sin(guard["hop"] / 0.3 * PI)
			pos = pos.lerp(guard["to"], 0.5 * k) + Vector2(0, -8 * k)
		var tex: Texture2D = _plush_textures[guard["id"]]
		draw_texture_rect(tex, Rect2(pos - Vector2(7, 14), Vector2(14, 14)), false)
	for p in pigeons:
		var tex: Texture2D = TEXTURES[p["type"]]
		var frame := pigeon_frame(p)
		var bob := sin(p["t"] * 12.0) * 1.5 if frame < 3 else 0.0  # léger tangage en vol
		draw_circle(p["pos"] + Vector2(0, 4 + p["alt"]), 4.0, Color(0, 0, 0, 0.25))  # ombre
		var rect := Rect2(p["pos"] - Vector2(8, 12 - bob), Vector2(16, 16))
		if p["right"]:  # les sprites regardent à gauche
			rect = Rect2(rect.position + Vector2(16, 0), Vector2(-16, 16))
		draw_texture_rect_region(tex, rect, Rect2(frame * 16, 0, 16, 16))
		if p["type"] == "capitaine":
			for k in p["hp"]:
				draw_rect(Rect2(p["pos"] + Vector2(-11 + k * 4, -16), Vector2(3, 2)), Color(1.0, 0.3, 0.3))
	for arrow in flying:
		var dir: Vector2 = (arrow["last"] - arrow["pos"]).normalized()
		draw_set_transform(arrow["pos"], dir.angle(), Vector2(0.7, 0.7))
		draw_texture(TEXTURES["fleche"], Vector2(-8, -2.5))
		draw_set_transform(Vector2.ZERO)
	# Viseur sur la prochaine cible.
	var target = current_target()
	if target != null and not over:
		var c: Vector2 = target["pos"]
		var r := 7.0 + sin(_time * 8.0)
		for k in 4:
			var a := k * PI / 2.0 + _time
			draw_line(c + Vector2.from_angle(a) * r, c + Vector2.from_angle(a) * (r + 3), Color(1, 0.3, 0.3), 1.0)
	_draw_offscreen_nests()


## Petites flèches au bord de l'écran vers les nids qu'on ne voit pas.
func _draw_offscreen_nests() -> void:
	var view := get_viewport_rect()
	var to_world := get_canvas_transform().affine_inverse()
	var world_view := Rect2(to_world * view.position, view.size / get_canvas_transform().get_scale())
	var inner := world_view.grow(-14)
	for nest in nests:
		if world_view.has_point(nest["pos"]):
			continue
		var center := world_view.get_center()
		var dir: Vector2 = (nest["pos"] - center).normalized()
		var edge := Vector2(clampf(center.x + dir.x * 1000, inner.position.x, inner.end.x),
				clampf(center.y + dir.y * 1000, inner.position.y, inner.end.y))
		var side := dir.orthogonal()
		draw_colored_polygon(PackedVector2Array([edge + dir * 6, edge - dir * 3 + side * 4, edge - dir * 3 - side * 4]),
				Color(1.0, 0.85, 0.3))
