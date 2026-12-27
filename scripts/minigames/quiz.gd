extends MiniGame
## Mini-jeu « Noupi Quizz » : le grand quiz télé du soir, pendant qu'on mange le méchoui.
## Le chef présente ; l'équipe des Méchouis (l'héroïne, et le Barbu s'il est né) affronte
## les Roucouleurs (les pigeons pirates vaincus, revenus en candidats).
## Trois manches :
##   1. « Questions croustillantes » : questions loufoques, trois réponses au choix ;
##   2. « Cochon ou Pigeon ? » : à qui ça correspond ? Deux boutons, très peu de temps ;
##   3. « Le Grand Final » : des questions sur la partie qu'on vient de jouer.
## Chaque bonne réponse : un point et une bouchée de méchoui. Étoiles selon les bonnes réponses.

const FONT_BOLD := preload("res://assets/fonts/DejaVuSansMono-Bold.ttf")
const FONT_SLANT := preload("res://assets/fonts/DejaVuSansMono-BoldOblique.ttf")
const HERO := preload("res://assets/sprites/hero.png")
const CHEF := preload("res://assets/sprites/chef.png")
const BARBU := preload("res://assets/sprites/barbu.png")
const CAPTAIN := preload("res://assets/sprites/pigeon_capitaine_anim.png")
const CORSAIR := preload("res://assets/sprites/pigeon_corsaire_anim.png")
const PINK := Color(1.0, 0.36, 0.62)
const TEAL := Color(0.25, 0.9, 0.85)
const GOLD := Color(1.0, 0.84, 0.25)
const NIGHT := Color(0.16, 0.06, 0.26)

const ROUNDS := [
	{"name": "Questions croustillantes", "count": 4, "time": 10.0},
	{"name": "Cochon ou Pigeon ?", "count": 6, "time": 4.0},
	{"name": "Le Grand Final", "count": 3, "time": 10.0},
]
## Manche 1 : [question, bonne réponse, mauvaise, mauvaise] (l'ordre est mélangé à l'affichage).
const CRISPY := [
	["Quel est le cri du cochon ?", "Groin groin", "Cot cot", "Meuh"],
	["Que fait-on rôtir pour un méchoui ?", "Une bête entière", "Des spaghettis", "Une raclette"],
	["Combien de pattes a un cochon de lait ?", "4", "2", "Ça dépend du lait"],
	["Un pigeon pirate de l'espace mange surtout…", "Des miettes", "Des étoiles filantes", "Du fromage lunaire"],
	["Avec quoi badigeonne-t-on le méchoui ?", "Un balai à marinade", "Une brosse à dents", "Un pigeon"],
	["Que dit-on avant de manger ?", "Bon appétit !", "À l'abordage !", "Roucoulou !"],
	["Qu'est-ce qu'un trépied ?", "Un support à 3 pieds", "Un pied très fatigué", "Un pigeon à 3 pattes"],
	["Un méchoui doré et croustillant est…", "Cuit à point", "Déguisé", "En vacances"],
	["Le meilleur ami de l'archère, c'est…", "Son arc", "Un nid de pigeons", "Une tondeuse"],
]
## Manche 2 : [phrase, "cochon" ou "pigeon"].
const PIG_OR_PIGEON := [
	["Il fait « groin groin »", "cochon"], ["Il roucoule", "pigeon"], ["Il a conquis douze planètes", "pigeon"],
	["Il adore se rouler dans la boue", "cochon"], ["Il a fini farci", "cochon"], ["Il pilote une soucoupe volante", "pigeon"],
	["Il porte un casque d'astronaute", "pigeon"], ["Il a une queue en tire-bouchon", "cochon"], ["Il niche dans les arbres", "pigeon"],
	["Il tourne à la broche", "cochon"], ["Il veut PLUS DE MIETTES", "pigeon"], ["On l'a massé à la marinade", "cochon"],
]
## Manche 3 : sur la partie. Les questions marquées « barbu » ou « oeuf » ne viennent qu'avec l'œuf d'or.
const FINAL := [
	["Combien de branches pour UN trépied ?", "3", "2", "6", ""],
	["Combien de cuillères de sel dans la marinade ?", "2", "1", "3", ""],
	["Comment s'appelle le capitaine des pigeons ?", "Roucoule", "Plumeau", "Picorette", ""],
	["Combien de flèches dans ton carquois au départ ?", "15", "5", "10", ""],
	["Quelle peluche porte un pyjama ?", "L'ourson", "Le panda", "Le vieux nounours", ""],
	["Combien de câlins pour recharger le Barbu ?", "4", "2", "10", "barbu"],
	["Où faut-il couver l'œuf d'or ?", "Près du feu", "Au frigo", "Sous le chef", "oeuf"],
]
const HOST_GOOD := ["Bonne réponse !", "Excellent !", "Ça croustille !", "Bravo, c'est juste !", "Miam, c'est ça !"]
const HOST_BAD := ["Eh non !", "Raté !", "Aïe aïe aïe…", "Même un pigeon le savait !"]
const RIVAL_CHANCE := 0.45       ## les Roucouleurs marquent aussi, de temps en temps

var questions: Array = []        # {"round", "text", "answers": [...], "correct": index}
var index := 0
var state := "intro"             # intro, banner, question, feedback, over
var score := 0
var rival := 0
var time_left := 0.0
var last_good := false
var _timer := 0.0
var _host_line := ""
var _time := 0.0
var _buttons: Array[Button] = []
var _with_barbu := false


func _ready() -> void:
	super()
	setup("", "")
	_with_barbu = Game.barbu
	build_questions()
	_timer = 2.2
	_host_line = "Bonsoir et bienvenue au NOUPI QUIZZ !"
	Sfx.play("finish", 0.0, -6.0)


## Tire les questions des trois manches (mélangées).
func build_questions() -> void:
	questions.clear()
	var crispy := CRISPY.duplicate()
	crispy.shuffle()
	for q in crispy.slice(0, ROUNDS[0]["count"]):
		questions.append(_multiple(0, q[0], q[1], q.slice(2, 4)))
	var binary := PIG_OR_PIGEON.duplicate()
	binary.shuffle()
	for q in binary.slice(0, ROUNDS[1]["count"]):
		questions.append({"round": 1, "text": q[0], "answers": ["Cochon", "Pigeon"], "correct": 0 if q[1] == "cochon" else 1})
	var final := FINAL.filter(func(q: Array) -> bool:
		return q[4] == "" or (q[4] == "barbu" and Game.barbu) or (q[4] == "oeuf" and Game.golden_egg))
	final.shuffle()
	# Avec l'œuf d'or, une question sur lui (ou le Barbu) en premier.
	final.sort_custom(func(a: Array, b: Array) -> bool: return a[4] != "" and b[4] == "")
	for q in final.slice(0, ROUNDS[2]["count"]):
		questions.append(_multiple(2, q[0], q[1], q.slice(2, 4)))


func _multiple(round_index: int, text: String, good: String, bad: Array) -> Dictionary:
	var answers := [good] + bad
	answers.shuffle()
	return {"round": round_index, "text": text, "answers": answers, "correct": answers.find(good)}


func current() -> Dictionary:
	return questions[index] if index < questions.size() else {}


## Répond à la question en cours (index de la réponse, -1 : temps écoulé).
func answer(choice: int) -> void:
	if state != "question":
		return
	var q := current()
	last_good = choice == q["correct"]
	if last_good:
		score += 1
		_host_line = HOST_GOOD.pick_random()
		Sfx.play("eat", 0.1)  # une bouchée de méchoui
	else:
		_host_line = (HOST_BAD.pick_random() + " C'était : " + q["answers"][q["correct"]]) if choice >= 0 \
				else "Temps écoulé ! C'était : " + q["answers"][q["correct"]]
		Sfx.play("oops")
	if randf() < RIVAL_CHANCE:
		rival += 1
	state = "feedback"
	_timer = 1.3
	_clear_buttons()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if finished:
		return
	simulate(delta)


func simulate(delta: float) -> void:
	match state:
		"intro", "banner", "feedback":
			_timer -= delta
			if _timer <= 0.0:
				_next()
		"question":
			time_left -= delta
			if time_left <= 0.0:
				answer(-1)


## Passe à la suite : bandeau de manche, question, ou fin.
func _next() -> void:
	if state == "feedback":
		index += 1
	if index >= questions.size():
		_end()
		return
	var q := current()
	var new_round: bool = index == 0 or questions[index - 1]["round"] != q["round"]
	if state != "banner" and new_round:
		state = "banner"
		_timer = 1.6
		_host_line = "Manche %d : %s" % [q["round"] + 1, ROUNDS[q["round"]]["name"]]
		Sfx.play("step_done", 0.0, -4.0)
		return
	state = "question"
	time_left = ROUNDS[q["round"]]["time"] * Game.tolerance()
	_host_line = ""
	_make_buttons(q["answers"])


func _make_buttons(answers: Array) -> void:
	_clear_buttons()
	var count := answers.size()
	var width := (size.x - 16.0 - (count - 1) * 6.0) / count
	for i in count:
		var button := Button.new()
		button.text = answers[i]
		button.focus_mode = FOCUS_NONE
		button.add_theme_font_size_override("font_size", 10 if count > 2 else 12)
		button.clip_text = true
		for state_name in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
			button.add_theme_color_override(state_name, Color.WHITE)
		button.position = Vector2(8.0 + i * (width + 6.0), size.y - 40.0)
		button.size = Vector2(width, 30)
		var style := StyleBoxFlat.new()
		style.bg_color = [PINK, TEAL, GOLD][i % 3].darkened(0.35)
		style.set_corner_radius_all(6)
		style.set_border_width_all(2)
		style.border_color = [PINK, TEAL, GOLD][i % 3]
		button.add_theme_stylebox_override("normal", style)
		button.add_theme_stylebox_override("hover", style)
		var pressed_style := style.duplicate()
		pressed_style.bg_color = style.border_color
		button.add_theme_stylebox_override("pressed", pressed_style)
		var choice := i
		button.pressed.connect(func() -> void: answer(choice))
		add_child(button)
		_buttons.append(button)


func _clear_buttons() -> void:
	for button in _buttons:
		button.queue_free()
	_buttons.clear()


static func stars_for(good: int, total: int) -> int:
	var ratio := float(good) / maxf(1.0, total)
	if ratio >= 0.85:
		return 3
	if ratio >= 0.6:
		return 2
	return 1


func _end() -> void:
	state = "over"
	var message := "Score : Méchouis %d – Roucouleurs %d. " % [score, rival]
	if score > rival:
		message += "Les Méchouis remportent le Noupi Quizz… et le méchoui est englouti !"
	elif score == rival:
		message += "Égalité ! Le chef coupe la dernière tranche en deux."
	else:
		message += "Les pigeons gagnent le quiz… mais c'est toi qui as mangé le méchoui !"
	finish(stars_for(score, questions.size()), message)


# --- Dessin : le plateau télé ------------------------------------------------

func _draw_game() -> void:
	# Fond du studio : dégradé violet, projecteurs qui balaient, sol en damier.
	draw_rect(Rect2(Vector2.ZERO, size), NIGHT)
	for k in 6:
		var a := sin(_time * 0.8 + k * 1.3) * 0.5
		var base := Vector2(size.x * (k + 0.5) / 6.0, size.y + 10)
		var tip := base + Vector2.from_angle(-PI / 2 + a) * 260.0
		var side := Vector2.from_angle(a) * 22.0
		draw_colored_polygon(PackedVector2Array([base, tip - side, tip + side]), Color([PINK, TEAL, GOLD][k % 3], 0.08))
	for x in int(size.x / 16.0) + 1:
		for y in 2:
			var c := Color(0.3, 0.12, 0.45) if (x + y) % 2 == 0 else Color(0.22, 0.08, 0.34)
			draw_rect(Rect2(x * 16, 150 + y * 16, 16, 16), c)
	_draw_logo(Vector2(size.x / 2.0, 22))
	_draw_desks()
	# Le chef présentateur, au micro.
	var host := Vector2(size.x / 2.0, 72)
	draw_texture_rect(CHEF, Rect2(host - Vector2(16, 16), Vector2(32, 32)), false)
	draw_line(host + Vector2(10, 4), host + Vector2(14, -6), Color(0.2, 0.2, 0.25), 2.0)
	draw_circle(host + Vector2(14, -7), 2.5, Color(0.35, 0.35, 0.4))
	# La question, ou la réplique du présentateur.
	var box := Rect2(Vector2(14, 96), Vector2(size.x - 28, 44))
	_panel(box)
	if state == "question":
		var q := current()
		var label := "Manche %d · question %d/%d" % [q["round"] + 1, index + 1, questions.size()]
		draw_string(FONT_BOLD, box.position + Vector2(6, 10), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, TEAL)
		_wrapped(q["text"], box.grow(-6), 10, Color.WHITE, 16)
		var bar := Rect2(box.position + Vector2(0, box.size.y + 3), Vector2(box.size.x, 3))
		draw_rect(bar, Color(1, 1, 1, 0.15))
		var k: float = time_left / (ROUNDS[q["round"]]["time"] * Game.tolerance())
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)), GOLD if k > 0.3 else PINK)
	elif _host_line != "":
		var color := TEAL if state == "feedback" and last_good else (PINK if state == "feedback" else GOLD)
		_wrapped("Chef : " + _host_line, box.grow(-6), 10, color, 8)
	if state == "banner":  # bandeau de manche qui traverse l'écran
		var y := 150.0
		draw_rect(Rect2(0, y, size.x, 22), Color(PINK, 0.92))
		var text: String = ROUNDS[current()["round"]]["name"].to_upper()
		_outlined(Vector2(size.x / 2.0, y + 16), text, 13, Color.WHITE)


## Le logo : « NOUPI QUIZZ », lettres qui ondulent, sur une étoile qui tourne, avec un groin rose.
func _draw_logo(center: Vector2) -> void:
	var burst := PackedVector2Array()
	for i in 24:
		var r := 26.0 if i % 2 == 0 else 15.0
		burst.append(center + Vector2.from_angle(i * TAU / 24.0 + _time * 0.4) * Vector2(r * 3.2, r * 0.75))
	draw_colored_polygon(burst, Color(GOLD, 0.25))
	var text := "NOUPI QUIZZ"
	var size_px := 17
	var width := FONT_SLANT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var x := center.x - width / 2.0 + 8.0
	# Le groin, à gauche du titre.
	var snout := Vector2(x - 16, center.y)
	draw_circle(snout, 8.0, Color(0.3, 0.05, 0.15))
	draw_circle(snout, 7.0, PINK)
	draw_circle(snout + Vector2(-2.5, 0), 1.6, Color(0.3, 0.05, 0.15))
	draw_circle(snout + Vector2(2.5, 0), 1.6, Color(0.3, 0.05, 0.15))
	for i in text.length():
		var ch := text[i]
		var w := FONT_SLANT.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
		var y := center.y + 6 + sin(_time * 4.0 + i * 0.6) * 1.5
		var color: Color = [PINK, TEAL, GOLD][i % 3] if i < 5 else Color.WHITE
		draw_string_outline(FONT_SLANT, Vector2(x, y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 5, Color(0.2, 0.02, 0.15))
		draw_string(FONT_SLANT, Vector2(x, y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
		x += w


## Les deux pupitres : les Méchouis à gauche, les Roucouleurs à droite, avec leurs scores.
func _draw_desks() -> void:
	var left := Rect2(Vector2(10, 62), Vector2(96, 28))
	var right := Rect2(Vector2(size.x - 106, 62), Vector2(96, 28))
	# Candidats derrière les pupitres.
	draw_texture_rect(HERO, Rect2(left.position + Vector2(10, -26), Vector2(26, 26)), false)
	if _with_barbu:
		draw_texture_rect_region(BARBU, Rect2(left.position + Vector2(38, -26), Vector2(26, 26)), Rect2(0, 0, 16, 16))
	draw_texture_rect_region(CAPTAIN, Rect2(right.position + Vector2(36, -26), Vector2(-26, 26)), Rect2(48, 0, 16, 16))
	draw_texture_rect_region(CORSAIR, Rect2(right.position + Vector2(64, -24), Vector2(-24, 24)), Rect2(48, 0, 16, 16))
	for d in [[left, "LES MÉCHOUIS", score, PINK], [right, "LES ROUCOULEURS", rival, TEAL]]:
		var r: Rect2 = d[0]
		var color: Color = d[3]
		draw_rect(r, color.darkened(0.55))
		draw_rect(r, color, false, 2.0)
		draw_string(FONT_BOLD, r.position + Vector2(0, 10), d[1], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 7, Color.WHITE)
		_outlined(r.position + Vector2(r.size.x / 2.0, 25), str(d[2]), 13, GOLD)
	# L'assiette de méchoui qui se vide à chaque bonne réponse.
	var plate := left.position + Vector2(76, -6)
	draw_circle(plate, 7.0, Color(0.95, 0.95, 0.95))
	var left_bites := maxi(0, 5 - score / 2)
	for k in left_bites:
		draw_circle(plate + Vector2(-4 + (k % 3) * 4, -1 + (k / 3) * 3), 2.0, Color(0.7, 0.4, 0.2))


func _panel(r: Rect2) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.02, 0.1, 0.9)
	style.set_corner_radius_all(6)
	style.set_border_width_all(2)
	style.border_color = GOLD
	draw_style_box(style, r)


func _wrapped(text: String, r: Rect2, size_px: int, color: Color, top: float) -> void:
	var font := get_theme_default_font()
	var lines := _wrap(font, text, r.size.x, size_px)
	for i in lines.size():
		draw_string(font, r.position + Vector2(0, top + i * (size_px + 2)), lines[i], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, size_px, color)


static func _wrap(font: Font, text: String, width: float, size_px: int) -> Array:
	var lines := []
	var line := ""
	for word in text.split(" "):
		var attempt := word if line == "" else line + " " + word
		if font.get_string_size(attempt, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > width and line != "":
			lines.append(line)
			line = word
		else:
			line = attempt
	if line != "":
		lines.append(line)
	return lines


func _outlined(center: Vector2, text: String, size_px: int, color: Color) -> void:
	var w := FONT_SLANT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	draw_string_outline(FONT_SLANT, center - Vector2(w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 4, Color(0.2, 0.02, 0.15))
	draw_string(FONT_SLANT, center - Vector2(w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
