extends Node2D
## La nuit des vampires, dans le club. Les fêtards (Sprite2D posés par le club) dansent ; les vampires
## les transforment. L'héroïne, en tenue de chasseuse, les guérit d'un coup de sabre et frappe les méchants.
##   1. Thibo, le raver mordu, mord les fêtards ; chaque fêtard mordu mord à son tour (plus lentement).
##   2. Alex der Apotheker distribue ses pilules : chaque fêtard qui en avale une devient vampire.
##   3. Presque vaincu, il appelle sa femme Nouknouk : ses « Bretagne indépendante ! » repoussent l'héroïne
##      et sa bande, et tant qu'elle est là, le pharmacien ne craint rien.
## Si tous les fêtards deviennent vampires : perdu. Le pharmacien vaincu : gagné.

signal won
signal lost
signal phase_changed(phase: String)  ## "alex" (Thibo est vaincu), "nouknouk" (elle arrive), "nouknouk_down"

const CLUBBERS := preload("res://assets/sprites/clubbers.png")
const CLUBBERS_VAMP := preload("res://assets/sprites/clubbers_vamp.png")
const TEXTURES := {
	"thibo": preload("res://assets/sprites/vamp_thibo.png"),
	"alex": preload("res://assets/sprites/vamp_alex.png"),
	"nouknouk": preload("res://assets/sprites/vamp_nouknouk.png"),
}
const NAMES := {"thibo": "Thibo", "alex": "Alex der Apotheker", "nouknouk": "Nouknouk"}
const HP := {"thibo": 6, "alex": 10, "nouknouk": 6}
const SPEED := {"thibo": 34.0, "alex": 26.0, "nouknouk": 22.0}
const BITE_RANGE := 11.0
const THIBO_BITE := 2.2          ## secondes entre deux morsures de Thibo
const VAMP_BITE := 4.5           ## ... d'un fêtard mordu
const VAMP_SPEED := 18.0
const PILL_EVERY := 2.4          ## une pilule toutes les 2,4 s
const PILL_RANGE := 90.0         ## le pharmacien lance ses pilules de loin
const KEEP_AWAY := 46.0          ## ... et recule quand l'héroïne approche
const THIBO_HOP_BITE := 1.2      ## après un coup, Thibo s'envole et mord vite ailleurs
const SHOUT_EVERY := 4.5         ## un « Bretagne indépendante ! » toutes les 4,5 s
const SHOUT_REACH := 64.0
const SHOUT_PUSH := 38.0
const SHOUT_STUN := 0.7
const SLASH_RANGE := 24.0
const SLASH_COOLDOWN := 0.4
const CALL_WIFE_AT := 4          ## points de vie d'Alex quand il appelle sa femme Nouknouk
const BARBU_CURE := 5.0          ## le Barbu guérit un fêtard proche toutes les 5 s
const PLUSH_CURE := 9.0          ## une peluche, toutes les 9 s
const CREW_REACH := 34.0

var clubbers: Array = []         # {"node": Sprite2D, "vamp": bool, "cd": float, "home": Vector2}
var villains := {}               # id -> {"node": Sprite2D, "hp": int, "cd": float}
var phase := "thibo"             # thibo, alex, won
var wife_called := false
var paused := false
var over := false
var stunned := 0.0
var player: CharacterBody2D
var area := Rect2()              ## là où tout le monde se déplace (la piste et ses abords)
var _stage: Node                 # la scène du club (pour les bulles et la bande)
var _entities: Node2D
var _slash_cd := 0.0
var _crew_cd := {}               # compagnon -> temps avant sa prochaine guérison
var _effects: Array = []         # [type, position, âge, extra]
var _time := 0.0


## nodes : les fêtards (Sprite2D, déjà dans les entités).
func setup(stage: Node, hero: CharacterBody2D, nodes: Array, walk_area: Rect2) -> void:
	_stage = stage
	player = hero
	area = walk_area
	_entities = hero.get_parent()
	z_index = 25
	for n in nodes:
		clubbers.append({"node": n, "vamp": false, "cd": randf_range(3.0, VAMP_BITE) / Game.threat(), "home": n.position})


func spawn(id: String, pos: Vector2) -> Dictionary:
	var s := Sprite2D.new()
	s.texture = TEXTURES[id]
	s.offset = Vector2(0, -8)
	s.scale = Vector2(1.25, 1.25)
	s.position = pos
	_entities.add_child(s)
	villains[id] = {"node": s, "hp": Game.tough(HP[id]), "max": Game.tough(HP[id]), "cd": 1.5 / Game.threat()}
	_effects.append(["poof", pos, 0.0, null])
	return villains[id]


func alive(id: String) -> bool:
	return villains.has(id)


func saved_count() -> int:
	return clubbers.filter(func(c: Dictionary) -> bool: return not c["vamp"]).size()


func _process(delta: float) -> void:
	_time += delta
	simulate(delta)
	queue_redraw()


func simulate(delta: float) -> void:
	for e in _effects:
		e[2] += delta
	_effects = _effects.filter(func(e: Array) -> bool: return e[2] < 0.6)
	if paused or over:
		return
	_slash_cd = maxf(0.0, _slash_cd - delta)
	if stunned > 0.0:
		stunned -= delta
		if stunned <= 0.0:
			player.set_frozen(false)
	for id in villains.keys():
		_villain(id, delta)
	for c in clubbers:
		_clubber(c, delta)
	_crew(delta)
	if saved_count() == 0:
		over = true
		player.set_frozen(false)
		lost.emit()


# --- Les méchants -------------------------------------------------------------------

func _villain(id: String, delta: float) -> void:
	var v: Dictionary = villains[id]
	var node: Sprite2D = v["node"]
	v["cd"] -= delta
	node.offset.y = -8.0 - absf(sin(_time * 6.0 + node.position.x)) * 2.0
	if id == "nouknouk":  # elle avance vers l'héroïne et crie
		_move(node, player.global_position, SPEED[id] * Game.pace() * delta)
		if v["cd"] <= 0.0:
			v["cd"] = SHOUT_EVERY / Game.threat()
			shout(node.position)
		return
	var target := _nearest(node.position, false)
	if target.is_empty():
		return
	var tpos: Vector2 = target["node"].position
	if id == "alex":  # il garde ses distances et lance ses pilules de loin
		var from_hero := node.position - player.global_position
		if from_hero.length() < KEEP_AWAY:
			_move(node, node.position + from_hero.normalized() * 20.0, SPEED[id] * Game.pace() * delta)
		elif node.position.distance_to(tpos) > pill_range() * 0.7:
			_move(node, tpos, SPEED[id] * Game.pace() * delta)
		if node.position.distance_to(tpos) <= pill_range() and v["cd"] <= 0.0:
			v["cd"] = PILL_EVERY / Game.threat()
			_effects.append(["throw", node.position, 0.0, tpos])
			turn(target, "pill")
		return
	_move(node, tpos, SPEED[id] * Game.pace() * delta)
	if node.position.distance_to(tpos) <= BITE_RANGE and v["cd"] <= 0.0:
		v["cd"] = THIBO_BITE / Game.threat()
		turn(target, "bite")


## « Bretagne indépendante ! » : une onde qui repousse l'héroïne et sa bande, et la sonne un instant.
func shout(from: Vector2) -> void:
	Sfx.play("bretagne", 0.0)
	_effects.append(["wave", from, 0.0, null])
	_stage.bubble(villains["nouknouk"]["node"], "Bretagne indépendante !", Color(1.0, 0.9, 0.5))
	var to := player.global_position - from
	if to.length() <= SHOUT_REACH:
		var away := to.normalized() if to.length() > 0.1 else Vector2.DOWN
		player.global_position = _clamp(player.global_position + away * SHOUT_PUSH / Game.tolerance())
		player.set_frozen(true)
		stunned = SHOUT_STUN / Game.tolerance()
		for f in _stage.followers:
			f.position = _clamp(f.position + away * SHOUT_PUSH * 0.7)


## Un fêtard devient vampire (mordu, ou après une pilule).
func turn(c: Dictionary, how: String) -> void:
	if c["vamp"]:
		return
	c["vamp"] = true
	c["cd"] = VAMP_BITE / Game.threat()
	c["node"].texture = CLUBBERS_VAMP
	Sfx.play("bite" if how == "bite" else "pill", 0.1)
	_effects.append([how, c["node"].position, 0.0, null])
	_stage.bubble(c["node"], "CHOMP !" if how == "bite" else "Gloups…", Color(1.0, 0.4, 0.4))


func cure(c: Dictionary) -> void:
	if not c["vamp"]:
		return
	c["vamp"] = false
	c["cd"] = VAMP_BITE / Game.threat()
	c["node"].texture = CLUBBERS
	_effects.append(["cure", c["node"].position, 0.0, null])
	_stage.bubble(c["node"], "Guéri !", Color(0.6, 1.0, 0.6))


# --- Les fêtards --------------------------------------------------------------------

func _clubber(c: Dictionary, delta: float) -> void:
	var node: Sprite2D = c["node"]
	if not c["vamp"]:  # il danse sur place
		node.offset.y = -8.0 - absf(sin(_time * 8.4 + node.position.x * 0.1)) * 2.0
		return
	node.offset.y = -8.0
	c["cd"] -= delta
	var target := _nearest(node.position, false)
	if target.is_empty():
		return
	var tpos: Vector2 = target["node"].position
	_move(node, tpos, VAMP_SPEED * Game.pace() * delta)
	if node.position.distance_to(tpos) <= BITE_RANGE and c["cd"] <= 0.0:
		c["cd"] = VAMP_BITE / Game.threat()
		turn(target, "bite")


## La bande aide : le Barbu et les peluches guérissent les fêtards mordus tout près d'eux.
func _crew(delta: float) -> void:
	for f in _stage.followers:
		var every: float = (BARBU_CURE if f.get_meta("barbu", false) else PLUSH_CURE) / Game.tolerance()
		_crew_cd[f] = _crew_cd.get(f, every) - delta
		if _crew_cd[f] > 0.0:
			continue
		var target := _nearest(f.position, true)
		if not target.is_empty() and target["node"].position.distance_to(f.position) <= CREW_REACH:
			cure(target)
			_crew_cd[f] = every


# --- L'héroïne -----------------------------------------------------------------------

## Coup de sabre : guérit les fêtards mordus tout près, et frappe les méchants à portée.
func slash() -> bool:
	if paused or over or _slash_cd > 0.0 or stunned > 0.0:
		return false
	_slash_cd = SLASH_COOLDOWN
	var pos := player.global_position
	var right: bool = not player.sprite.flip_h
	_effects.append(["slash", pos, 0.0, right])
	Sfx.play("slash", 0.08)
	for c in clubbers:
		if c["vamp"] and c["node"].position.distance_to(pos) <= slash_range():
			cure(c)
	for id in villains.keys():
		if villains.has(id) and villains[id]["node"].position.distance_to(pos) <= slash_range() + 4.0:
			hit(id)
	return true


func hit(id: String) -> void:
	var v: Dictionary = villains[id]
	var node: Sprite2D = v["node"]
	if id == "alex" and alive("nouknouk"):
		_stage.bubble(node, "Bouclier de Nouknouk !", Color(1.0, 0.9, 0.5))
		return
	v["hp"] -= 1
	Sfx.play("hit", 0.1)
	var away := (node.position - player.global_position).normalized()
	node.position = _clamp(node.position + away * 12.0)
	node.create_tween().tween_property(node, "modulate", Color.WHITE, 0.25).from(Color(3, 3, 3))
	if id == "alex" and v["hp"] <= Game.tough(CALL_WIFE_AT) and not wife_called:
		wife_called = true
		paused = true
		phase_changed.emit("nouknouk")
		return
	if v["hp"] > 0:
		if id == "thibo":
			_bat_hop(v)
		return
	_effects.append(["poof", node.position, 0.0, null])
	node.queue_free()
	villains.erase(id)
	match id:
		"thibo":
			phase = "alex"
			paused = true
			phase_changed.emit("alex")
		"nouknouk":
			phase_changed.emit("nouknouk_down")
		"alex":
			phase = "won"
			over = true
			for c in clubbers:
				cure(c)
			for other in villains.keys():
				villains[other]["node"].queue_free()
			villains.clear()
			player.set_frozen(false)
			won.emit()


## Thibo touché se change en chauve-souris et file mordre le fêtard le plus loin de l'héroïne.
func _bat_hop(v: Dictionary) -> void:
	var node: Sprite2D = v["node"]
	var far := {}
	var far_d := -1.0
	for c in clubbers:
		var d: float = c["node"].position.distance_to(player.global_position)
		if not c["vamp"] and d > far_d:
			far_d = d
			far = c
	if far.is_empty():
		return
	_effects.append(["poof", node.position, 0.0, null])
	_stage.bubble(node, "Flap flap !", Color(0.8, 0.7, 1.0))
	node.position = _clamp(far["node"].position + Vector2(12, 0))
	_effects.append(["poof", node.position, 0.0, null])
	v["cd"] = THIBO_HOP_BITE / Game.threat()


# --- Difficulté (Game.difficulty) : en « normal », ce sont les constantes du haut. ---

## Portée du sabre (un peu plus large quand c'est facile).
func slash_range() -> float:
	return SLASH_RANGE * (1.0 + (Game.tolerance() - 1.0) * 0.5)


## Portée des lancers de pilules (plus courte quand c'est facile).
func pill_range() -> float:
	return PILL_RANGE * (0.5 + 0.5 * Game.threat())


# --- Outils ---------------------------------------------------------------------------

func _nearest(from: Vector2, vamp: bool) -> Dictionary:
	var best := {}
	var best_d := INF
	for c in clubbers:
		if c["vamp"] == vamp:
			var d: float = c["node"].position.distance_to(from)
			if d < best_d:
				best_d = d
				best = c
	return best


func _move(node: Node2D, to: Vector2, step: float) -> void:
	var d := to - node.position
	if d.length() > 1.0:
		node.position = _clamp(node.position + d.normalized() * minf(step, d.length()))
		if absf(d.x) > 0.5:
			node.flip_h = d.x < 0.0


func _clamp(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, area.position.x, area.end.x), clampf(p.y, area.position.y, area.end.y))


# --- Dessin : coups de sabre, ondes, points de vie ---------------------------------------

func _draw() -> void:
	for e in _effects:
		var p: Vector2 = e[1] + Vector2(0, -8)
		var k: float = e[2] / 0.6
		match e[0]:
			"slash":
				var dir := 0.0 if e[3] else PI
				draw_arc(p, 16.0 + 6.0 * k, dir - 1.1, dir + 1.1, 14, Color(0.9, 0.95, 1.0, 1.0 - k), 3.0)
				draw_arc(p, 11.0 + 6.0 * k, dir - 0.8, dir + 0.8, 10, Color(1, 1, 1, 0.6 * (1.0 - k)), 1.5)
			"wave":
				draw_arc(p, 10.0 + SHOUT_REACH * k, 0, TAU, 32, Color(1.0, 0.85, 0.4, 1.0 - k), 3.0)
			"bite":
				draw_circle(p, 6.0 * (1.0 - k), Color(0.9, 0.1, 0.2, 0.8))
			"pill":
				draw_rect(Rect2(p + Vector2(-3, -12 - 10 * k), Vector2(6, 3)), Color(0.9, 0.2, 0.3, 1.0 - k))
				draw_rect(Rect2(p + Vector2(0, -12 - 10 * k), Vector2(3, 3)), Color(1, 1, 1, 1.0 - k))
			"throw":
				var at: Vector2 = (e[1] as Vector2).lerp(e[3], minf(1.0, k * 2.0)) + Vector2(0, -14 - sin(minf(1.0, k * 2.0) * PI) * 16.0)
				draw_rect(Rect2(at + Vector2(-3, 0), Vector2(6, 3)), Color(0.9, 0.2, 0.3))
				draw_rect(Rect2(at, Vector2(3, 3)), Color.WHITE)
			"cure":
				draw_arc(p, 4.0 + 12.0 * k, 0, TAU, 16, Color(0.6, 1.0, 0.6, 1.0 - k), 2.0)
			"poof":
				for a in 6:
					draw_circle(p + Vector2.from_angle(a * TAU / 6.0) * 14.0 * k, 4.0 * (1.0 - k), Color(0.6, 0.5, 0.7, 1.0 - k))
	for id in villains:
		var v: Dictionary = villains[id]
		var node: Sprite2D = v["node"]
		var top := node.position + Vector2(-12, -30)
		draw_rect(Rect2(top, Vector2(24, 3)), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(top, Vector2(24.0 * v["hp"] / v["max"], 3)), Color(1.0, 0.3, 0.35))
		if id == "alex" and alive("nouknouk"):
			draw_arc(node.position + Vector2(0, -10), 14, 0, TAU, 24, Color(1.0, 0.9, 0.5, 0.5 + 0.3 * sin(_time * 8.0)), 1.5)
