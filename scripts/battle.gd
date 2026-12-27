extends Node2D
## Combat contre les pigeons pirates de l'espace, autour du repas.
## - les nids dans les arbres font apparaître des pigeons (corsaires et astro-pirates),
##   qui volent (ou finissent à pied) jusqu'au méchoui et le mangent ;
## - l'héroïne tire à l'arc (bouton « Tirer ») : la flèche part vers le pigeon ou le nid le plus proche
##   à portée. Un pigeon touché s'enfuit ; un nid tombe après 4 flèches. Les flèches retombent au sol
##   et se ramassent en marchant dessus ;
## - « Coup de boobs » : elle soulève sa poitrine et l'abat sur les pigeons tout proches (écrasés, éjectés) ;
## - les peluches gagnées à la pince gardent la table : elles chassent les pigeons qui s'approchent ;
## - avec l'Œuf d'or : trois vagues de pigeons différents après les nids, et l'œuf qui couve près du feu
##   éclot au bout d'un moment : le Barbu en sort. Il se recharge avec des câlins (bouton « Câlin »),
##   puis chasse les pigeons jusqu'à ce que ses batteries soient vides ;
## - enfin le Capitaine Roucoule descend en personne : les flèches le sonnent (il lui reste 1 point),
##   et seul un coup de boobs l'achève. Le combat est gagné ; perdu si le méchoui est entièrement mangé.
## La logique (simulate) ne dépend pas de l'affichage : les tests la font tourner sans écran.

signal won
signal lost
signal egg_hatching  ## l'œuf d'or va éclore : le combat est en pause pendant la cinématique

const Plushies := preload("res://scripts/plushies.gd")
const TEXTURES := {
	"corsaire": preload("res://assets/sprites/pigeon_corsaire_anim.png"),
	"astro": preload("res://assets/sprites/pigeon_astro_anim.png"),
	"capitaine": preload("res://assets/sprites/pigeon_capitaine_anim.png"),
	"nid": preload("res://assets/sprites/nest.png"),
	"fleche": preload("res://assets/sprites/arrow.png"),
	"barbu": preload("res://assets/sprites/barbu.png"),
	"oeuf": preload("res://assets/sprites/golden_egg_anim.png"),
}
const MEAL_MAX := 100.0
## Les pigeons. Les trois dernières sortes n'arrivent qu'en vagues, avec l'Œuf d'or.
## sprite : la bande d'animation utilisée ; tint : teinte ; hp : flèches pour le chasser.
const KINDS := {
	"corsaire": {"sprite": "corsaire", "eat": 1.6, "speed": 26.0, "hp": 1, "tint": Color.WHITE},
	"astro": {"sprite": "astro", "eat": 1.3, "speed": 38.0, "hp": 1, "tint": Color.WHITE},
	"capitaine": {"sprite": "capitaine", "eat": 4.0, "speed": 20.0, "hp": 7, "tint": Color.WHITE},
	"rapide": {"sprite": "corsaire", "eat": 1.0, "speed": 64.0, "hp": 1, "tint": Color(1.0, 0.62, 0.4)},     # rase-mottes : très rapides
	"blinde": {"sprite": "corsaire", "eat": 2.4, "speed": 15.0, "hp": 3, "tint": Color(0.62, 0.72, 0.95)},  # blindés : lents, 3 flèches
	"voltigeur": {"sprite": "astro", "eat": 1.4, "speed": 34.0, "hp": 1, "tint": Color(0.62, 1.0, 0.62)},   # zigzaguent et esquivent
}
const WAVES := [
	{"name": "Vague 1 : les Rase-Mottes", "hint": "très rapides !", "kind": "rapide", "count": 7, "interval": 1.0},
	{"name": "Vague 2 : les Blindés", "hint": "il faut 3 flèches, ou un coup de boobs !", "kind": "blinde", "count": 5, "interval": 1.8},
	{"name": "Vague 3 : les Voltigeurs", "hint": "ils esquivent une flèche sur trois !", "kind": "voltigeur", "count": 7, "interval": 1.1},
]
const WAVE_PAUSE := 3.0          ## secondes entre deux vagues
const DODGE_CHANCE := 0.33       ## un voltigeur esquive une flèche sur trois
const ZIGZAG := 26.0             ## amplitude du zigzag des voltigeurs
const ESCORT_INTERVAL := 4.5    ## le capitaine appelle un corsaire en renfort toutes les 4,5 secondes
const DIZZY_TIME := 8.0          ## sonné (1 point de vie), le capitaine ne mange plus... pendant 8 secondes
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
const MELEE_RANGE := 26.0        ## coup de boobs : portée autour du point d'impact
const MELEE_REACH := 10.0        ## l'impact est un peu devant elle
const MELEE_COOLDOWN := 0.9
const MELEE_DAMAGE := 2
const GUARD_RADIUS := 46.0       ## les peluches chassent les pigeons à cette distance
const GUARD_COOLDOWN := {"panda": 2.0, "nounours": 3.0, "pyjama": 2.5}
## Places des peluches autour de la table (par rapport au plat).
const GUARD_SPOTS := [Vector2(-38, 12), Vector2(38, 12), Vector2(0, 32), Vector2(-24, 30), Vector2(24, 30), Vector2(0, -22)]
const HATCH_TIME := 35.0         ## secondes de combat avant que l'œuf d'or éclose
## Le Barbu.
const HUG_RANGE := 22.0
const HUG_CHARGE := 25.0         ## un câlin : +25 % de batterie (4 câlins pour le recharger)
const HUG_COOLDOWN := 0.35
const BATTERY_DRAIN := 3.0       ## % par seconde quand il se bat
const SWAT_COST := 5.0           ## % par coup
const BARBU_SPEED := 50.0
const BARBU_REACH := 12.0
const BARBU_COOLDOWN := 0.9
const BARBU_PATROL := 95.0       ## il chasse les pigeons à cette distance du méchoui
const BARBU_POST := Vector2(30, 22)  ## sa place près de la table, quand il n'y a personne à chasser

var meal := MEAL_MAX
var arrows := 0
var pigeons: Array = []   # {"type", "pos", "hp", "state" (fly/walk/eat/flee), "offset", "t", "flee_dir", ...}
var nests: Array = []     # {"pos", "hp", "timer"}
var flying: Array = []    # flèches en vol : {"pos", "target", "last"}
var dropped: Array = []   # flèches au sol (positions)
var guards: Array = []    # {"id", "home", "timer", "hop"}
var effects: Array = []   # dessins passagers : {"kind", "pos", "t", "dur", "text"}
var phase := "nests"      # nests, waves, captain, ko
var wave_index := -1
var waves_enabled := false
var captain_called := false
var knocked_out := false  # le capitaine est achevé d'un coup de boobs
var knockout_pos := Vector2.ZERO
var over := false
var paused := false       # pendant une cinématique (l'œuf qui éclot)
var meal_point := Vector2.ZERO  # le plat, que les pigeons visent
var player: Node2D               # l'héroïne (ou un simple Node2D dans les tests)
var dish: Node2D                 # le plat sur la table : il rapetisse quand les pigeons mangent
var camp: Node2D                 # le feu de camp, où couve l'œuf (pour son tremblement)
var egg_point = null             # Vector2 : l'œuf d'or qui couve, ou null
var hatch_time := 0.0
var barbu = null                 # le Barbu : {"pos", "battery", "active", "cooldown", "swat", "right", "t"}, ou null
var _cooldown := 0.0
var _melee_cooldown := 0.0
var _hug_cooldown := 0.0
var _time := 0.0
var _phase_delay := -1.0
var _wave_spawned := 0
var _wave_timer := 0.0
var _escort_timer := ESCORT_INTERVAL
var _banner := ""
var _banner_hint := ""
var _banner_time := 0.0
var _hud: Control
var _plush_textures := {}  # chargées d'avance : pas de chargement pendant _draw
var _meal_bar: ProgressBar
var _info: Label
var _shoot_button: TouchButton
var _melee_button: TouchButton
var _hug_button: TouchButton
var _banner_label: Label
var _font: Font


## table_point : position du plat ; nest_points : arbres où les pigeons ont fait leurs nids.
## with_waves : l'Œuf d'or a été trouvé (vagues) ; egg : où couve l'œuf, s'il n'a pas encore éclos ;
## with_barbu : le Barbu est déjà né (« Réessayer le combat »).
func setup(table_point: Vector2, nest_points: Array, guardian_ids: Array, arrow_count: int, hero: Node2D,
		with_waves := false, egg = null, with_barbu := false) -> void:
	meal_point = table_point
	player = hero
	arrows = arrow_count
	waves_enabled = with_waves
	egg_point = egg
	for i in nest_points.size():
		nests.append({"pos": nest_points[i], "hp": Game.tough(NEST_HP), "timer": (1.0 + i * 1.0) / Game.threat()})
	for id in Plushies.ORDER:
		_plush_textures[id] = Plushies.texture(id)
	for i in mini(guardian_ids.size(), GUARD_SPOTS.size()):
		var id: String = guardian_ids[i]
		guards.append({"id": id, "home": table_point + GUARD_SPOTS[i], "timer": 0.5 * i, "hop": 0.0, "to": Vector2.ZERO})
	if with_barbu:
		spawn_barbu(table_point + BARBU_POST)
	if player != null and player.has_signal("slammed"):
		player.slammed.connect(_melee_impact)
	z_index = 20  # les pigeons volent au-dessus des arbres
	_font = load("res://assets/fonts/DejaVuSansMono-BoldOblique.ttf")


## Les peluches gardiennes : une par peluche gagnée.
static func guardian_list(plushies: Dictionary) -> Array:
	var result := []
	for id in Plushies.ORDER:
		for i in plushies.get(id, 0):
			result.append(id)
	return result


# --- Interface -------------------------------------------------------------

## Barre du méchoui, informations, bandeau des vagues et boutons, dans la couche d'interface.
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
	_banner_label = Label.new()
	_banner_label.add_theme_font_override("font", _font)
	_banner_label.add_theme_font_size_override("font_size", 14)
	_banner_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	_banner_label.add_theme_color_override("font_outline_color", Color(0.25, 0.05, 0.15))
	_banner_label.add_theme_constant_override("outline_size", 5)
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.anchor_right = 1.0
	_banner_label.offset_top = 66
	_banner_label.offset_bottom = 104
	_banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_banner_label)
	_shoot_button = _button(Rect2(-96, -44, 88, 36), shoot)
	_melee_button = _button(Rect2(-96, -84, 88, 34), melee)
	_melee_button.text = "Coup de boobs"
	_melee_button.font_size = 10
	_melee_button.accent = Color(1.0, 0.75, 0.85)
	_hug_button = _button(Rect2(-188, -44, 84, 36), hug)
	_hug_button.text = "Câlin"
	_hug_button.accent = Color(1.0, 0.6, 0.75)
	_update_hud()


## Bouton multi-doigts en bas à droite (rect : décalages depuis le coin).
func _button(rect: Rect2, action: Callable) -> TouchButton:
	var button := TouchButton.new()
	button.anchor_left = 1.0
	button.anchor_right = 1.0
	button.anchor_top = 1.0
	button.anchor_bottom = 1.0
	button.offset_left = rect.position.x
	button.offset_top = rect.position.y
	button.offset_right = rect.end.x
	button.offset_bottom = rect.end.y
	button.pressed.connect(func() -> void: action.call())
	_hud.add_child(button)
	return button


func remove_hud() -> void:
	if _hud:
		_hud.queue_free()
		_hud = null


func _update_hud() -> void:
	if _hud == null:
		return
	_hud.visible = not paused
	_meal_bar.value = meal
	var text := "Méchoui : %d %%   " % ceili(meal)
	match phase:
		"nests":
			text += "Nids : %d" % nests.size()
		"waves":
			text += WAVES[maxi(wave_index, 0)]["name"].get_slice(" :", 0)
		_:
			text += "Achève-le : coup de boobs !" if captain_dizzy() else "Le capitaine !"
	_info.text = text
	_shoot_button.text = "Tirer (%d)" % arrows
	_shoot_button.disabled = over or arrows <= 0 or current_target() == null
	_melee_button.disabled = over or _melee_cooldown > 0.0
	_hug_button.visible = can_hug()
	var show := _banner_time > 0.0
	_banner_label.visible = show
	if show:
		_banner_label.text = _banner + "\n" + _banner_hint
		_banner_label.modulate.a = clampf(_banner_time, 0.0, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if over or paused:
		return
	if event.is_action_pressed("ui_accept"):
		shoot()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_B:
			melee()
		elif event.keycode == KEY_C:
			hug()


# --- Logique ---------------------------------------------------------------

func _process(delta: float) -> void:
	if not paused:
		simulate(delta)
	_update_effects(delta)
	_update_hud()
	if dish:
		dish.scale = Vector2.ONE * lerpf(0.35, 1.0, meal / MEAL_MAX)
	queue_redraw()


func simulate(delta: float) -> void:
	if over or paused:
		return
	_time += delta
	_cooldown = maxf(0.0, _cooldown - delta)
	_melee_cooldown = maxf(0.0, _melee_cooldown - delta)
	_hug_cooldown = maxf(0.0, _hug_cooldown - delta)
	_banner_time = maxf(0.0, _banner_time - delta)
	_update_nests(delta)
	_update_pigeons(delta)
	_update_arrows(delta)
	_update_guards(delta)
	_update_barbu(delta)
	_update_egg(delta)
	_pick_up_arrows()
	_update_phase(delta)
	if knocked_out:
		return
	if meal <= 0.0:
		meal = 0.0
		over = true
		lost.emit()


## Les étapes du combat : les nids, puis les vagues (avec l'Œuf d'or), puis le capitaine.
func _update_phase(delta: float) -> void:
	match phase:
		"nests":
			if nests.is_empty():
				if _wait(delta, 2.0):
					if waves_enabled:
						phase = "waves"
						_start_wave(0)
					else:
						call_captain()
		"waves":
			var wave: Dictionary = WAVES[wave_index]
			if _wave_spawned < wave_count(wave):
				_wave_timer -= delta
				if _wave_timer <= 0.0:
					_wave_timer = wave["interval"] / Game.threat()
					_wave_spawned += 1
					spawn_pigeon(wave["kind"], _sky_point())
			elif not _has_enemies() and _wait(delta, WAVE_PAUSE):
				if wave_index + 1 < WAVES.size():
					_start_wave(wave_index + 1)
				else:
					call_captain()
		"captain":
			var captain = _captain()
			if captain != null and captain["state"] != "flee":
				_escort_timer -= delta
				if _escort_timer <= 0.0:
					_escort_timer = ESCORT_INTERVAL / Game.threat()
					if pigeons.size() < max_pigeons():
						spawn_pigeon("corsaire", _sky_point())
				if captain.get("dizzy", 0.0) > 0.0:
					captain["dizzy"] -= delta
					if captain["dizzy"] <= 0.0:  # il reprend ses esprits
						captain["hp"] = Game.tough(3)
						_effect("text", captain["pos"] + Vector2(0, -18), 1.0, "Il se réveille !")


## Petite attente entre deux étapes du combat. Renvoie true quand elle est finie.
func _wait(delta: float, duration: float) -> bool:
	if _phase_delay < 0.0:
		_phase_delay = duration
	_phase_delay -= delta
	if _phase_delay <= 0.0:
		_phase_delay = -1.0
		return true
	return false


func _start_wave(index: int) -> void:
	wave_index = index
	_wave_spawned = 0
	_wave_timer = 0.5
	_banner = WAVES[index]["name"]
	_banner_hint = WAVES[index]["hint"]
	_banner_time = 3.0
	Sfx.play("wave", 0.0)


## Un point dans le ciel, autour du repas, d'où arrivent les renforts.
func _sky_point() -> Vector2:
	return meal_point + Vector2.from_angle(randf_range(-PI * 0.95, -PI * 0.05)) * 170.0


func _captain():
	for p in pigeons:
		if p["type"] == "capitaine":
			return p
	return null


## Le capitaine est sonné (1 point de vie) : il attend le coup de boobs final.
func captain_dizzy() -> bool:
	var captain = _captain()
	return captain != null and captain.get("dizzy", 0.0) > 0.0


func _has_enemies() -> bool:
	for p in pigeons:
		if p["state"] != "flee":
			return true
	return false


func _update_nests(delta: float) -> void:
	for nest in nests:
		nest["timer"] -= delta
		if nest["timer"] <= 0.0:
			nest["timer"] = NEST_INTERVAL / Game.threat()
			if pigeons.size() < max_pigeons():
				spawn_pigeon("astro" if randf() < 0.35 else "corsaire", nest["pos"])


# --- Difficulté (Game.difficulty) : en « normal », ce sont les constantes ci-dessus. ---

## Nombre de pigeons d'une vague.
func wave_count(wave: Dictionary) -> int:
	return maxi(3, roundi(wave["count"] * Game.threat()))


## Pigeons en même temps au plus.
func max_pigeons() -> int:
	return maxi(3, roundi(MAX_PIGEONS * Game.threat()))


## Temps avant que l'œuf d'or éclose (plus tôt quand c'est facile).
func hatch_duration() -> float:
	return HATCH_TIME / Game.tolerance()


func spawn_pigeon(type: String, at: Vector2) -> Dictionary:
	var walker := type != "capitaine" and randf() < WALKER_CHANCE
	if type == "blinde":
		walker = true   # trop lourds : ils finissent toujours à pied
	elif type in ["rapide", "voltigeur"]:
		walker = false
	var pigeon := {"type": type, "pos": at, "hp": Game.tough(KINDS[type]["hp"]), "state": "fly",
			"offset": Vector2(randf_range(-10, 10), randf_range(-4, 4)), "t": randf() * TAU, "flee_dir": Vector2.UP,
			"walker": walker, "alt": FLY_HEIGHT, "steps": 0.0, "right": false, "squash": 0.0, "spin": 0.0}
	pigeons.append(pigeon)
	return pigeon


## Image d'animation du pigeon : battements d'ailes en vol, marche avec la tête qui va et vient,
## coups de bec quand il mange.
static func pigeon_frame(p: Dictionary) -> int:
	match p["state"]:
		"walk":
			return WALK_FRAMES[int(p["steps"] / WALK_STEP) % WALK_FRAMES.size()]
		"eat":
			if p.get("dizzy", 0.0) > 0.0:
				return 3
			if p["alt"] > 0.0 and not p["walker"]:
				return FLY_FRAMES[int(p["t"] * 12.0) % FLY_FRAMES.size()]  # il se pose sur le plat
			return 7 if int(p["t"] * 5.0) % 2 == 0 else 3
		"flee":
			return FLY_FRAMES[int(p["t"] * 18.0) % FLY_FRAMES.size()]  # il bat des ailes plus vite
	return FLY_FRAMES[int(p["t"] * 12.0) % FLY_FRAMES.size()]


## Le Capitaine Roucoule descend du ciel, au-dessus du repas.
func call_captain() -> void:
	phase = "captain"
	captain_called = true
	spawn_pigeon("capitaine", meal_point + Vector2(0, -150))
	_banner = "Le Capitaine Roucoule !"
	_banner_hint = "Sonne-le à l'arc, puis achève-le d'un coup de boobs !"
	_banner_time = 3.5
	Sfx.play("coo", 0.0)


func _update_pigeons(delta: float) -> void:
	for p in pigeons:
		p["t"] += delta
		p["squash"] = maxf(0.0, p["squash"] - delta)
		if p["squash"] > 0.0:
			continue  # écrasé par le coup de boobs : il ne bouge plus un instant
		var speed: float = KINDS[p["type"]]["speed"] * Game.pace()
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
					if p["type"] == "voltigeur" and to.length() > 20.0:  # zigzag de côté
						wobble += to.normalized().orthogonal() * cos(p["t"] * 5.0) * ZIGZAG * 5.0 * delta
					p["pos"] += to.normalized() * minf(speed * delta, to.length()) + wobble
			"walk":
				var to: Vector2 = meal_point + p["offset"] - p["pos"]
				p["alt"] = maxf(p["alt"] - 30.0 * delta, 0.0)
				p["right"] = to.x > 0.0
				if to.length() <= 3.0:
					p["state"] = "eat"
				else:
					var step := minf(speed * WALK_FACTOR * delta, to.length())
					p["pos"] += to.normalized() * step
					p["steps"] += step
			"eat":
				p["alt"] = maxf(p["alt"] - 30.0 * delta, 0.0)
				if p.get("dizzy", 0.0) <= 0.0:  # sonné, le capitaine ne mange plus
					meal -= KINDS[p["type"]]["eat"] * Game.threat() * delta
			"flee":
				p["alt"] = minf(p["alt"] + 30.0 * delta, FLY_HEIGHT)
				p["right"] = p["flee_dir"].x > 0.0
				p["pos"] += p["flee_dir"] * 90.0 * delta
	pigeons = pigeons.filter(func(p: Dictionary) -> bool:
		return p["state"] != "flee" or p["pos"].distance_to(meal_point) < 400.0)


## Le pigeon s'enfuit (touché par une flèche, chassé par une peluche, éjecté par un coup de boobs).
func scare(p: Dictionary) -> void:
	if p["state"] == "flee":
		return
	p["state"] = "flee"
	var away: Vector2 = p["pos"] - meal_point
	p["flee_dir"] = (away.normalized() if away.length() > 1.0 else Vector2.RIGHT) * 0.6 + Vector2(0, -0.8)
	p["flee_dir"] = p["flee_dir"].normalized()


## Blesse un pigeon. Le capitaine ne descend pas sous 1 point : il est sonné, il faut l'achever au corps à corps.
func damage(p: Dictionary, amount: int) -> void:
	if p["state"] == "flee":
		return
	if p["type"] == "capitaine":
		if p["hp"] <= 1:
			return
		p["hp"] = maxi(1, p["hp"] - amount)
		if p["hp"] == 1:
			p["dizzy"] = DIZZY_TIME * Game.tolerance()
			_effect("text", p["pos"] + Vector2(0, -20), 1.4, "Sonné !")
			Sfx.play("coo", 0.1)
		return
	p["hp"] -= amount
	if p["hp"] <= 0:
		scare(p)
		Sfx.play("coo")
	else:
		_effect("text", p["pos"] + Vector2(0, -14), 0.6, "Clang !")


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
	if over or paused or arrows <= 0 or _cooldown > 0.0:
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
	if target in nests:
		Sfx.play("hit")
		target["hp"] -= 1
		if target["hp"] <= 0:
			nests.erase(target)
			Sfx.play("crack")
		return
	if target["state"] == "flee":
		return
	if target["type"] == "voltigeur" and randf() < DODGE_CHANCE * Game.threat():
		_effect("text", target["pos"] + Vector2(0, -14), 0.7, "Esquive !")
		return
	Sfx.play("hit")
	damage(target, 1)


# --- Coup de boobs ---------------------------------------------------------

## Lance le coup de boobs (l'impact arrive quand elle s'abat : _melee_impact).
## Renvoie true si le coup part.
func melee() -> bool:
	if over or paused or _melee_cooldown > 0.0 or player == null:
		return false
	if player.get("attacking"):
		return false
	_melee_cooldown = MELEE_COOLDOWN
	var right := _melee_side()
	if player.has_method("slam"):
		player.slam(right)  # l'animation appelle _melee_impact au bon moment (signal « slammed »)
	else:
		_melee_impact()
	return true


## Elle frappe du côté du pigeon le plus proche (sinon du côté où elle regarde).
func _melee_side() -> bool:
	var best = null
	for p in pigeons:
		if p["state"] != "flee" and p["pos"].distance_to(player.global_position) <= MELEE_RANGE * 2.0:
			if best == null or p["pos"].distance_to(player.global_position) < best["pos"].distance_to(player.global_position):
				best = p
	if best != null:
		return best["pos"].x >= player.global_position.x
	var sprite = player.get_node_or_null("Sprite2D")
	return sprite == null or not sprite.flip_h


func impact_point() -> Vector2:
	var right := _melee_side()
	return player.global_position + Vector2(MELEE_REACH if right else -MELEE_REACH, -4)


func _melee_impact() -> void:
	if over:
		return
	var at := impact_point()
	Sfx.play("boing")
	_shake(3.0)
	_effect("boing", at + Vector2(0, -16), 0.8, "BOING !")
	_effect("ring", at + Vector2(0, 4), 0.45)
	_effect("ring", at + Vector2(0, 4), 0.7)
	for k in 4:
		_effect("dust", at + Vector2(randf_range(-12, 12), randf_range(0, 6)), 0.5)
	for p in pigeons.duplicate():
		if p["state"] == "flee" or p["pos"].distance_to(at) > MELEE_RANGE:
			continue
		if p["type"] == "capitaine" and p["hp"] <= 1:
			_knockout(p)
			return
		p["squash"] = 0.25  # écrasé comme une crêpe, puis éjecté en vrille
		p["spin"] = 1.0
		p["alt"] = 0.0
		_effect("stars", p["pos"] + Vector2(0, -12), 0.9)
		damage(p, MELEE_DAMAGE)


## Le capitaine est achevé : tous les pigeons s'enfuient, le combat est gagné (cinématique ensuite).
func _knockout(captain: Dictionary) -> void:
	knocked_out = true
	knockout_pos = captain["pos"]
	phase = "ko"
	pigeons.erase(captain)
	for p in pigeons:
		scare(p)
	_shake(6.0)
	_effect("ko", captain["pos"] + Vector2(0, -24), 1.6, "K.O. !")
	over = true
	won.emit()


## Secoue la caméra de l'héroïne.
func _shake(strength: float) -> void:
	var cam = player.get_node_or_null("Camera2D") if player != null else null
	if cam == null or not is_inside_tree():
		return
	var tween := create_tween()
	for k in 6:
		tween.tween_property(cam, "offset", Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength * (1.0 - k / 6.0), 0.04)
	tween.tween_property(cam, "offset", Vector2.ZERO, 0.04)


# --- Peluches, l'œuf d'or et le Barbu --------------------------------------

func _update_guards(delta: float) -> void:
	for guard in guards:
		guard["hop"] = maxf(0.0, guard["hop"] - delta)
		guard["timer"] -= delta
		if guard["timer"] > 0.0:
			continue
		for p in pigeons:
			# Le capitaine ne craint pas les peluches, ni les blindés.
			if p["state"] != "flee" and p["type"] not in ["capitaine", "blinde"] and p["pos"].distance_to(guard["home"]) <= GUARD_RADIUS:
				scare(p)
				guard["timer"] = GUARD_COOLDOWN[guard["id"]]
				guard["hop"] = 0.3
				guard["to"] = p["pos"]
				Sfx.play("brush")
				break


func _update_egg(delta: float) -> void:
	if egg_point == null:
		return
	hatch_time += delta
	if camp != null:
		camp.egg_progress = clampf(hatch_time / hatch_duration(), 0.0, 1.0)
	if hatch_time >= hatch_duration():
		paused = true
		egg_hatching.emit()


## Le Barbu sort de l'œuf (après la cinématique) : batteries à plat.
func spawn_barbu(at: Vector2) -> void:
	egg_point = null
	barbu = {"pos": at, "battery": 0.0, "active": false, "cooldown": 0.0, "swat": 0.0, "right": false, "t": 0.0, "hug": 0.0}


func can_hug() -> bool:
	if barbu == null or over or paused or player == null:
		return false
	# En train de se recharger (pas encore plein), ou pour le remettre à niveau quand il est à moitié vide.
	var needs: bool = barbu["battery"] < 100.0 and (not barbu["active"] or barbu["battery"] <= 50.0)
	return needs and player.global_position.distance_to(barbu["pos"]) <= HUG_RANGE


## Un câlin au Barbu : +25 % de batterie. Pleine, il part défendre le méchoui.
func hug() -> bool:
	if not can_hug() or _hug_cooldown > 0.0:
		return false
	_hug_cooldown = HUG_COOLDOWN
	barbu["battery"] = minf(100.0, barbu["battery"] + HUG_CHARGE * Game.tolerance())
	barbu["hug"] = 0.4
	_effect("heart", barbu["pos"] + Vector2(randf_range(-6, 6), -18), 0.9)
	_effect("heart", player.global_position + Vector2(randf_range(-6, 6), -18), 0.9)
	Sfx.play("hug")
	if player.has_method("hug_pose"):
		player.hug_pose()
	if barbu["battery"] >= 100.0:
		barbu["active"] = true
		_effect("text", barbu["pos"] + Vector2(0, -24), 1.6, "Batteries chargées !")
		Sfx.play("powerup", 0.0)
	return true


func _update_barbu(delta: float) -> void:
	if barbu == null:
		return
	barbu["t"] += delta
	barbu["swat"] = maxf(0.0, barbu["swat"] - delta)
	barbu["hug"] = maxf(0.0, barbu["hug"] - delta)
	barbu["cooldown"] = maxf(0.0, barbu["cooldown"] - delta)
	if not barbu["active"]:
		return
	barbu["battery"] -= BATTERY_DRAIN / Game.tolerance() * delta
	if barbu["battery"] <= 0.0:
		barbu["battery"] = 0.0
		barbu["active"] = false
		_effect("text", barbu["pos"] + Vector2(0, -24), 1.6, "Batterie vide… un câlin ?")
		return
	# Il va vers le pigeon le plus proche du méchoui, sinon il retourne à sa place.
	var target = null
	for p in pigeons:
		if p["state"] != "flee" and p["pos"].distance_to(meal_point) <= BARBU_PATROL:
			if target == null or p["pos"].distance_to(barbu["pos"]) < target["pos"].distance_to(barbu["pos"]):
				target = p
	var goal: Vector2 = target["pos"] + Vector2(0, 6) if target != null else meal_point + BARBU_POST
	var to: Vector2 = goal - barbu["pos"]
	if to.length() > 1.0:
		barbu["right"] = to.x > 0.0
	if target != null and to.length() <= BARBU_REACH:
		if barbu["cooldown"] <= 0.0:  # PAF !
			barbu["cooldown"] = BARBU_COOLDOWN
			barbu["swat"] = 0.25
			barbu["battery"] = maxf(0.0, barbu["battery"] - SWAT_COST)
			_effect("text", target["pos"] + Vector2(0, -16), 0.6, "Paf !")
			Sfx.play("hit", 0.15)
			damage(target, 1)
	elif to.length() > 2.0:
		barbu["pos"] += to.normalized() * minf(BARBU_SPEED * delta, to.length())


func _pick_up_arrows() -> void:
	if player == null:
		return
	for spot in dropped.duplicate():
		if spot.distance_to(player.global_position) <= PICK_RADIUS:
			dropped.erase(spot)
			arrows += 1
			Sfx.play("pickup", 0.06, -6.0)


# --- Effets ----------------------------------------------------------------

func _effect(kind: String, pos: Vector2, duration: float, text := "") -> void:
	effects.append({"kind": kind, "pos": pos, "t": 0.0, "dur": duration, "text": text})


func _update_effects(delta: float) -> void:
	for e in effects:
		e["t"] += delta
	effects = effects.filter(func(e: Dictionary) -> bool: return e["t"] < e["dur"])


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
	if egg_point != null:  # l'œuf qui couve : sa jauge d'éclosion
		var k := clampf(hatch_time / hatch_duration(), 0.0, 1.0)
		var bar := Rect2(egg_point + Vector2(-8, -16), Vector2(16, 3))
		draw_rect(bar.grow(1), Color(0.13, 0.12, 0.2, 0.9))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)), Color(1.0, 0.82, 0.25))
	for guard in guards:
		var pos: Vector2 = guard["home"]
		if guard["hop"] > 0.0:  # petit bond vers le pigeon chassé
			var k := sin(guard["hop"] / 0.3 * PI)
			pos = pos.lerp(guard["to"], 0.5 * k) + Vector2(0, -8 * k)
		var tex: Texture2D = _plush_textures[guard["id"]]
		draw_texture_rect(tex, Rect2(pos - Vector2(7, 14), Vector2(14, 14)), false)
	_draw_barbu()
	for p in pigeons:
		_draw_pigeon(p)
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
	_draw_effects()
	_draw_offscreen_nests()


func _draw_pigeon(p: Dictionary) -> void:
	var kind: Dictionary = KINDS[p["type"]]
	var tex: Texture2D = TEXTURES[kind["sprite"]]
	var frame := pigeon_frame(p)
	var bob := sin(p["t"] * 12.0) * 1.5 if frame < 3 else 0.0  # léger tangage en vol
	draw_circle(p["pos"] + Vector2(0, 4 + p["alt"]), 4.0, Color(0, 0, 0, 0.25))  # ombre
	var scale := Vector2.ONE
	if p["squash"] > 0.0:
		scale = Vector2(1.7, 0.4)  # aplati comme une crêpe
	var feet: Vector2 = p["pos"] + Vector2(0, 4 - bob)
	var angle := 0.0
	if p["state"] == "flee" and p["spin"] > 0.0:
		angle = p["t"] * 14.0  # éjecté en vrille
	draw_set_transform(feet, angle, scale)
	var rect := Rect2(Vector2(-8, -16), Vector2(16, 16))
	if p["right"]:  # les sprites regardent à gauche
		rect = Rect2(Vector2(8, -16), Vector2(-16, 16))
	draw_texture_rect_region(tex, rect, Rect2(frame * 16, 0, 16, 16), kind["tint"])
	draw_set_transform(Vector2.ZERO)
	if p["type"] == "blinde" and p["state"] != "flee":  # casque d'acier et ses points de blindage
		for k in p["hp"]:
			draw_rect(Rect2(p["pos"] + Vector2(-5 + k * 4, -16), Vector2(3, 2)), Color(0.75, 0.82, 0.95))
	if p["type"] == "capitaine":
		for k in p["hp"]:
			draw_rect(Rect2(p["pos"] + Vector2(-11 + k * 4, -16), Vector2(3, 2)), Color(1.0, 0.3, 0.3))
		if p.get("dizzy", 0.0) > 0.0:  # sonné : des étoiles lui tournent autour de la tête
			for k in 3:
				var a := _time * 5.0 + k * TAU / 3.0
				_star(p["pos"] + Vector2(cos(a) * 8.0, -14 + sin(a) * 2.5), 2.0)


func _draw_barbu() -> void:
	if barbu == null:
		return
	var pos: Vector2 = barbu["pos"]
	draw_circle(pos + Vector2(0, 4), 5.0, Color(0, 0, 0, 0.25))
	var frame := 0
	if not barbu["active"]:
		frame = 3  # endormi, batteries vides
	if barbu["swat"] > 0.0:
		frame = 1
	if barbu["hug"] > 0.0:
		frame = 2
	var hop := 0.0
	if barbu["active"] and barbu["swat"] <= 0.0:
		hop = absf(sin(barbu["t"] * 10.0)) * 1.5  # il trottine
	var rect := Rect2(pos + Vector2(-8, -12 - hop), Vector2(16, 16))
	if barbu["right"]:
		rect = Rect2(rect.position + Vector2(16, 0), Vector2(-16, 16))
	draw_texture_rect_region(TEXTURES["barbu"], rect, Rect2(frame * 16, 0, 16, 16))
	# Sa batterie, au-dessus de son chapeau.
	var b := Rect2(pos + Vector2(-6, -20), Vector2(11, 5))
	draw_rect(b.grow(1), Color(0.13, 0.12, 0.2))
	draw_rect(Rect2(b.end.x + 1, b.position.y + 1, 1, 3), Color(0.13, 0.12, 0.2))
	var level: float = barbu["battery"] / 100.0
	var color := Color(0.4, 0.95, 0.4) if level > 0.5 else (Color(1.0, 0.85, 0.3) if level > 0.2 else Color(1.0, 0.3, 0.3))
	if level <= 0.0 and int(_time * 3.0) % 2 == 0:
		draw_rect(b, Color(1.0, 0.3, 0.3, 0.6))  # batterie vide qui clignote
	draw_rect(Rect2(b.position, Vector2(b.size.x * level, b.size.y)), color)
	if not barbu["active"] and _font:
		var z := "z" if int(_time * 2.0) % 2 == 0 else "zZ"
		draw_string(_font, pos + Vector2(6, -14), z, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color.WHITE)
	if can_hug():  # un cœur l'appelle
		var y := sin(_time * 4.0) * 1.5
		_heart(pos + Vector2(0, -27 + y), 1.0, Color(1.0, 0.45, 0.65))


func _draw_effects() -> void:
	for e in effects:
		var k: float = e["t"] / e["dur"]
		var pos: Vector2 = e["pos"]
		match e["kind"]:
			"ring":
				draw_arc(pos, 4.0 + 30.0 * k, 0, TAU, 24, Color(1.0, 0.97, 0.8, 1.0 - k), 2.0)
			"dust":
				draw_circle(pos + Vector2(0, -6 * k), 2.0 + 3.0 * k, Color(0.9, 0.85, 0.7, 0.8 * (1.0 - k)))
			"stars":
				for i in 3:
					var a: float = e["t"] * 9.0 + i * TAU / 3.0
					_star(pos + Vector2(cos(a) * 7.0, sin(a) * 2.5), 2.0)
			"heart":
				_heart(pos + Vector2(0, -10 * k), 1.0, Color(1.0, 0.45, 0.65, 1.0 - k))
			"boing", "ko":
				# Gros texte de BD qui jaillit, grossit puis s'efface.
				var pop := minf(1.0, k * 6.0)
				var size_px := int((16 if e["kind"] == "boing" else 22) * (0.6 + 0.6 * pop - 0.2 * k))
				var alpha := 1.0 if k < 0.7 else (1.0 - k) / 0.3
				var color := Color(1.0, 0.85, 0.25, alpha) if e["kind"] == "boing" else Color(1.0, 0.35, 0.55, alpha)
				_outlined(pos + Vector2(0, -6 * k), e["text"], size_px, color)
			"text":
				_outlined(pos + Vector2(0, -8 * k), e["text"], 8, Color(1, 1, 1, 1.0 - k * k))


func _outlined(pos: Vector2, text: String, size_px: int, color: Color) -> void:
	if _font == null:
		return
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var at := pos - Vector2(width / 2.0, 0)
	draw_string_outline(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, maxi(3, size_px / 4), Color(0.15, 0.05, 0.12, color.a))
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)


func _star(c: Vector2, r: float) -> void:
	var points := PackedVector2Array()
	for i in 8:
		points.append(c + Vector2.from_angle(i * PI / 4.0) * (r if i % 2 == 0 else r * 0.4))
	draw_colored_polygon(points, Color(1.0, 0.95, 0.4))


func _heart(c: Vector2, s: float, color: Color) -> void:
	draw_circle(c + Vector2(-1.5, 0) * s, 1.8 * s, color)
	draw_circle(c + Vector2(1.5, 0) * s, 1.8 * s, color)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-3.2, 0.6) * s, c + Vector2(3.2, 0.6) * s, c + Vector2(0, 4.0) * s]), color)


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
