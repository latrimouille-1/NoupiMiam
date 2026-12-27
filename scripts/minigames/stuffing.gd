extends MiniGame
## Mini-jeu « La farce » : le chef montre dans quel ordre mettre les ingrédients dans le saladier,
## puis il faut les toucher dans le même ordre. Trois recettes de plus en plus longues (3, 4, 5).
## Une erreur ne fait pas recommencer : le bon ingrédient clignote et on continue.

const Recipe := preload("res://scripts/recipe.gd")
const ITEMS := ["tomate", "oignon", "pain", "pomme"]
const ROUNDS := [3, 4, 5]
const SHOW_TIME := 0.75   ## durée de chaque ingrédient montré par le chef
const ROUND_PAUSE := 0.9  ## pause avant la recette suivante

var round_index := 0
var sequence: Array[String] = []
var progress := 0       # ingrédients déjà bien placés dans la recette en cours
var errors := 0
var showing := true     # le chef montre la recette : on ne peut pas toucher
var _show_time := 0.0
var _textures := {}     # chargées d'avance (pas de chargement pendant _draw)
var _flash := {}        # ingrédient -> temps de surbrillance restant
var _expected := ""     # ingrédient attendu, montré après une erreur
var _feedback := ""
var _feedback_color := Color.WHITE


func _ready() -> void:
	super()
	setup("La farce", "Retiens l'ordre du chef, puis touche les ingrédients dans le même ordre.")
	for item in ITEMS:
		_textures[item] = Recipe.item_texture(item)
	_start_round()


func _start_round(pause := 0.0) -> void:
	sequence.clear()
	for i in ROUNDS[round_index]:
		var item: String = ITEMS.pick_random()
		while i >= 2 and item == sequence[i - 1] and item == sequence[i - 2]:
			item = ITEMS.pick_random()  # pas trois fois le même à la suite
		sequence.append(item)
	progress = 0
	showing = true
	_expected = ""
	_show_time = -pause


func _process(delta: float) -> void:
	if finished:
		return
	simulate(delta)
	queue_redraw()


func simulate(delta: float) -> void:
	if showing:
		_show_time += delta
		if _show_time >= show_time() * sequence.size() + 0.2:
			showing = false
			_feedback = "À toi !"
			_feedback_color = Color.WHITE
	for item in _flash.keys():
		_flash[item] -= delta
		if _flash[item] <= 0.0:
			_flash.erase(item)


## Ingrédient montré par le chef en ce moment (ou "" entre deux).
func shown_item() -> String:
	if not showing or _show_time < 0.0:
		return ""
	var i := int(_show_time / show_time())
	if i >= sequence.size() or fmod(_show_time, show_time()) > show_time() * 0.8:
		return ""
	return sequence[i]


## Rectangle de l'ingrédient à toucher, en bas de l'écran.
func item_rect(i: int) -> Rect2:
	var w := 48.0
	var gap := 16.0
	var left := (size.x - ITEMS.size() * w - (ITEMS.size() - 1) * gap) / 2.0
	return Rect2(left + i * (w + gap), size.y - 60, w, w)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in ITEMS.size():
			if item_rect(i).grow(4).has_point(event.position):
				pick(ITEMS[i])
		accept_event()


func pick(item: String) -> void:
	if finished or showing:
		return
	_flash[item] = 0.25
	if item == sequence[progress]:
		progress += 1
		_expected = ""
		Sfx.play("pickup")
		if progress >= sequence.size():
			round_index += 1
			if round_index >= ROUNDS.size():
				_end()
			else:
				_feedback = "Bravo ! Recette suivante…"
				_feedback_color = Color(0.6, 1.0, 0.5)
				Sfx.play("stir")
				_start_round(ROUND_PAUSE)
	else:
		errors += 1
		_expected = sequence[progress]
		_feedback = "Pas celui-là !"
		_feedback_color = Color(1.0, 0.45, 0.4)
		Sfx.play("stuff")


static func stars_for(mistakes: int) -> int:
	if mistakes == 0:
		return 3
	if mistakes <= 2:
		return 2
	return 1


func _end() -> void:
	var result := stars_for(errors)
	var messages := ["La farce est un peu en désordre…", "Bonne farce !", "Une farce parfaite, sans une erreur !"]
	var detail := "Aucune erreur." if errors == 0 else "%d erreur%s." % [errors, "s" if errors > 1 else ""]
	finish(result, "%s\n%s" % [messages[result - 1], detail])


func _draw_game() -> void:
	var font := get_theme_default_font()
	var center := Vector2(size.x / 2.0, size.y / 2.0 - 8.0)

	# Bulle du chef : l'ingrédient montré, ou le saladier qui se remplit.
	var bubble := Rect2(center + Vector2(-40, -40), Vector2(80, 66))
	draw_rect(bubble, Color(1, 1, 1, 0.1))
	draw_rect(bubble, Color.WHITE, false, 1.0)
	var shown := shown_item()
	if shown != "":
		draw_texture_rect(_textures[shown], Rect2(bubble.get_center() - Vector2(24, 24), Vector2(48, 48)), false)
	elif not showing:
		# Saladier : un demi-cercle, et les ingrédients déjà mis.
		var bowl := bubble.get_center() + Vector2(0, 6)
		draw_arc(bowl, 24.0, 0.0, PI, 16, Color(0.85, 0.85, 0.9), 3.0)
		draw_line(bowl + Vector2(-26, 0), bowl + Vector2(26, 0), Color(0.85, 0.85, 0.9), 2.0)
		for i in progress:
			draw_texture_rect(_textures[sequence[i]], Rect2(bowl + Vector2(-22 + i * 9, -12), Vector2(16, 16)), false)
	draw_string(font, Vector2(0, bubble.position.y - 4), "Recette %d / %d" % [mini(round_index + 1, ROUNDS.size()), ROUNDS.size()],
			HORIZONTAL_ALIGNMENT_CENTER, size.x, 10)

	# Points de progression de la recette en cours.
	for i in sequence.size():
		var dot := Vector2(size.x / 2.0 - sequence.size() * 6.0 + i * 12.0 + 6.0, bubble.end.y + 8)
		draw_circle(dot, 3.5, Color(0.6, 1.0, 0.5) if i < progress else Color(0.3, 0.3, 0.35))
	if _feedback != "" and not (showing and _show_time >= 0.0):
		draw_string(font, Vector2(center.x + 52, center.y), _feedback, HORIZONTAL_ALIGNMENT_LEFT, 130, 11, _feedback_color)
	elif showing and _show_time >= 0.0:
		draw_string(font, Vector2(center.x + 52, center.y), "Regarde bien…", HORIZONTAL_ALIGNMENT_LEFT, 130, 11)

	# Les ingrédients à toucher.
	for i in ITEMS.size():
		var rect := item_rect(i)
		var item: String = ITEMS[i]
		var tint := Color(1, 1, 1, 0.35) if showing else Color.WHITE
		draw_rect(rect, Color(1, 1, 1, 0.08))
		draw_texture_rect(_textures[item], rect.grow(-8), false, tint)  # 32 px : pile 2 fois le sprite
		if _flash.has(item):
			draw_rect(rect, Color.WHITE, false, 2.0)
		elif item == _expected and int(Time.get_ticks_msec() / 250) % 2 == 0:
			draw_rect(rect, Color(1.0, 0.85, 0.3), false, 2.0)
		else:
			draw_rect(rect, Color(1, 1, 1, 0.3), false, 1.0)


## Durée de chaque ingrédient montré (plus longue quand c'est facile).
func show_time() -> float:
	return SHOW_TIME / Game.pace()
