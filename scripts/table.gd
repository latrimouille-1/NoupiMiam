extends Node2D
## La table à côté du chef :
## - ce qu'on apporte au chef y est posé (le cochon, les pots d'épices, les ingrédients de la farce) ;
## - après un mini-jeu de préparation, les ingrédients disparaissent et le saladier préparé apparaît ;
## - ce qui part au feu de camp (cochon, farce, marinade) quitte la table une fois l'étape finie ;
## - enfin, la table est mise (assiettes, couverts, verres) avec le plat du méchoui,
##   qui se vide à chaque « Déguster » ;
## - les peluches gagnées à la pince s'assoient sur la table pour le repas ;
## - le Barbu (né de l'œuf d'or) reste après le combat et s'attable : il mange le méchoui avec l'héroïne.

const Recipe := preload("res://scripts/recipe.gd")
const Plushies := preload("res://scripts/plushies.gd")
const EAT_STEP := "deguster"
const TOP_LEFT := Vector2(-28, -24)  ## coin haut-gauche du sprite de la table (56x24)
const BACK_ROW := 8.0                ## hauteur des deux rangées sur le plateau (pixels du sprite)
const FRONT_ROW := 14.0
const ITEM_SCALE := 0.55             ## les objets du pré sont réduits sur la table...
const BIG_SCALE := 0.8               ## ... sauf le cochon et les saladiers
const BIG_ITEMS := ["cochon", "marinade", "farce"]

var _sprites := {}  # clé (étape:objet:n) -> Sprite2D posé sur la table
var _ready_done := false
var _plush_sprites := {}  # id de peluche -> Sprite2D
var barbu: Sprite2D       # le Barbu attablé, derrière le couvert de droite
var _barbu_bites := 0

@onready var setting: Sprite2D = $Setting
@onready var dish: Sprite2D = $Dish
@onready var items: Node2D = $Items


func _ready() -> void:
	barbu = Sprite2D.new()
	barbu.texture = preload("res://assets/sprites/barbu.png")
	barbu.hframes = 4
	barbu.offset = Vector2(0, -8)
	barbu.position = Vector2(21, -19)
	add_child(barbu)
	move_child(barbu, 0)  # derrière la table : on ne voit que le haut, il est assis
	Game.step_changed.connect(_on_step_changed)
	Game.progress_changed.connect(refresh)
	Game.inventory_changed.connect(refresh)  # un dépôt au chef change ce qui est sur la table
	Game.plushies_changed.connect(refresh)
	refresh()
	_ready_done = true


func refresh() -> void:
	var set_up := Game.is_done("table")
	setting.visible = set_up
	dish.visible = set_up and not Game.is_done(EAT_STEP)
	# Le plat se vide à chaque bouchée.
	var eaten := 0.0
	if Game.step().get("id", "") == EAT_STEP:
		eaten = float(Game.gestures) / Game.gestures_needed()
	dish.scale = Vector2.ONE * lerpf(1.0, 0.6, eaten)
	_place_items(Recipe.table_items(Game.step_index, Game.delivered))
	_place_plushies()
	_place_barbu()


## Le Barbu s'attable une fois les pigeons vaincus, et prend une bouchée à la fin du repas.
func _place_barbu() -> void:
	var seated := Game.barbu and Game.is_done("defense")
	if seated and not barbu.visible and _ready_done:
		barbu.create_tween().tween_property(barbu, "scale", Vector2.ONE, 0.35).from(Vector2.ZERO) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	barbu.visible = seated
	barbu.frame = 2 if Game.is_finished() else 0  # repu : bras écartés
	# Une bouchée quand le repas se termine (après le Noupi Quizz).
	var bites: int = 1 if Game.is_done(EAT_STEP) else 0
	if seated and _ready_done and bites > _barbu_bites:
		_bite()
	_barbu_bites = bites


## Une bouchée : il se penche sur le plat, mâche, et « Miam ! » s'envole au-dessus de son chapeau.
func _bite() -> void:
	var tween := barbu.create_tween()
	tween.tween_property(barbu, "position:y", -16.0, 0.08)
	tween.tween_property(barbu, "position:y", -19.0, 0.12)
	for k in 3:  # il mâche
		tween.tween_property(barbu, "scale", Vector2(1.1, 0.9), 0.07)
		tween.tween_property(barbu, "scale", Vector2.ONE, 0.07)
	var label := Label.new()
	label.text = "Miam !"
	label.add_theme_font_size_override("font_size", 8)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 3)
	label.position = barbu.position + Vector2(-12, -34)
	label.z_index = 5
	add_child(label)
	var float_up := label.create_tween().set_parallel()
	float_up.tween_property(label, "position:y", label.position.y - 10.0, 0.9)
	float_up.tween_property(label, "modulate:a", 0.0, 0.9).set_delay(0.3)
	float_up.chain().tween_callback(label.queue_free)


## Une peluche de chaque sorte gagnée, assise sur la table (entre les deux couverts, derrière le plat).
func _place_plushies() -> void:
	var owned: Array = []
	if Game.is_done("defense"):  # pendant le combat, elles montent la garde autour de la table
		owned = Plushies.ORDER.filter(func(id: String) -> bool: return Game.plushies.get(id, 0) > 0)
	for id in _plush_sprites.keys():
		if id not in owned:
			_plush_sprites[id].queue_free()
			_plush_sprites.erase(id)
	for i in owned.size():
		var id: String = owned[i]
		var sprite: Sprite2D = _plush_sprites.get(id)
		if sprite == null:
			sprite = Sprite2D.new()
			sprite.texture = Plushies.texture(id)
			sprite.offset = Vector2(0, -10)
			sprite.scale = Vector2.ONE * 0.6
			add_child(sprite)
			move_child(sprite, items.get_index())  # derrière le plat et les couverts
			_plush_sprites[id] = sprite
			if _ready_done:
				sprite.create_tween().tween_property(sprite, "scale", Vector2.ONE * 0.6, 0.3).from(Vector2.ZERO) \
						.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		sprite.position = TOP_LEFT + Vector2(28.0 + (i - (owned.size() - 1) / 2.0) * 10.0, 7.0)


## Pose les objets sur la table, sur deux rangées : ce qui arrive saute en place,
## ce qui s'en va rétrécit et disparaît, le reste glisse à sa nouvelle place.
func _place_items(list: Array) -> void:
	var keys: Array[String] = []
	var count := {}
	for entry in list:
		var base := "%s:%s" % entry
		count[base] = count.get(base, 0) + 1
		keys.append("%s:%d" % [base, count[base]])

	for key in _sprites.keys():
		if key not in keys:
			var gone: Sprite2D = _sprites[key]
			_sprites.erase(key)
			if _ready_done:
				var tween := gone.create_tween()
				tween.tween_property(gone, "scale", Vector2.ZERO, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
				tween.tween_callback(gone.queue_free)
			else:
				gone.queue_free()

	var positions := layout(keys.size())
	for i in keys.size():
		var key := keys[i]
		var item: String = list[i][1]
		var full := Vector2.ONE * (BIG_SCALE if item in BIG_ITEMS else ITEM_SCALE)
		var sprite: Sprite2D = _sprites.get(key)
		if sprite == null:
			sprite = Sprite2D.new()
			sprite.texture = Recipe.item_texture(item)
			sprite.offset = Vector2(0, -7)  # posé par le bas sur le plateau
			sprite.position = positions[i]
			items.add_child(sprite)
			_sprites[key] = sprite
			if _ready_done:
				sprite.scale = Vector2.ZERO
				sprite.create_tween().tween_property(sprite, "scale", full, 0.3) \
						.set_delay(0.04 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			else:
				sprite.scale = full
		elif _ready_done and sprite.position != positions[i]:
			sprite.create_tween().tween_property(sprite, "position", positions[i], 0.25)
		else:
			sprite.position = positions[i]
		items.move_child(sprite, i)  # la rangée du fond d'abord, celle de devant par-dessus


## Places de n objets sur le plateau : une rangée jusqu'à 4 objets, sinon deux
## (celle du fond un peu plus remplie).
static func layout(n: int) -> Array[Vector2]:
	var result: Array[Vector2] = []
	var rows := [n] if n <= 4 else [ceili(n / 2.0), n / 2]
	for r in rows.size():
		var y: float = FRONT_ROW if rows.size() == 1 else (BACK_ROW if r == 0 else FRONT_ROW)
		var in_row: int = rows[r]
		for k in in_row:
			var x := 28.0 + (k - (in_row - 1) / 2.0) * (44.0 / maxf(in_row, 4.0) + (2.0 if r == 1 else 0.0))
			result.append(TOP_LEFT + Vector2(x, y))
	return result


func _on_step_changed() -> void:
	var was_hidden := not setting.visible
	refresh()
	if was_hidden and setting.visible:  # la table vient d'être mise : tout apparaît d'un coup
		for sprite in [setting, dish]:
			create_tween().tween_property(sprite, "scale", Vector2.ONE, 0.35).from(Vector2(0.4, 0.4)) \
					.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
