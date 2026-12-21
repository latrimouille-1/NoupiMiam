extends MiniGame
## Mini-jeu « Passer le videur » : choisir la bonne tenue (tout en noir, rien de voyant), puis répondre
## à ses questions. Une mauvaise réponse : « Heute nicht. »… et on réessaie (une erreur de plus).

const HERO := preload("res://assets/sprites/hero.png")
const BOUNCER := preload("res://assets/sprites/bouncer.png")
## [question, bonne réponse, mauvaise, mauvaise] ; l'ordre des réponses est mélangé à l'affichage.
const ROUNDS := [
	["Le haut ?", "T-shirt noir", "Chemise hawaïenne", "Pull de Noël"],
	["Les lunettes ?", "Lunettes noires", "Lunettes de ski", "Masque de plongée"],
	["Les chaussures ?", "Bottes noires", "Tongs", "Chaussons lapin"],
	["« Qui joue ce soir ? »", "DJ Noupi", "Céline Dion", "Le chef du méchoui"],
	["« Tu vas prendre des photos ? »", "Nein. Jamais.", "Oui, plein de selfies !", "Juste une ou deux"],
]

var index := 0
var errors := 0
var answers: Array = []            # réponses de la question en cours, mélangées
var _buttons: Array[Button] = []
var _line := "Le videur te regarde de haut en bas…"
var _shake := 0.0


func _ready() -> void:
	super()
	setup("Passer le videur", "Choisis ta tenue, puis réponds au videur. Ici, on aime le noir et la discrétion.")
	_show_round()


func _show_round() -> void:
	for b in _buttons:
		b.queue_free()
	_buttons.clear()
	answers = ROUNDS[index].slice(1)
	answers.shuffle()
	for i in answers.size():
		var button := Button.new()
		button.text = answers[i]
		button.focus_mode = FOCUS_NONE
		button.add_theme_font_size_override("font_size", 10)
		button.anchor_left = (i + 0.0) / 3.0
		button.anchor_right = (i + 1.0) / 3.0
		button.anchor_top = 1.0
		button.anchor_bottom = 1.0
		button.offset_left = 6
		button.offset_right = -6
		button.offset_top = -38
		button.offset_bottom = -10
		var choice: String = answers[i]
		button.pressed.connect(func() -> void: choose(choice))
		add_child(button)
		_buttons.append(button)


## Choisit une réponse (le texte d'un des boutons).
func choose(answer: String) -> bool:
	if finished:
		return false
	if answer != ROUNDS[index][1]:
		errors += 1
		_line = "Le videur : « Heute nicht. » … (Réessaie.)"
		_shake = 0.4
		Sfx.play("oops")
		return false
	Sfx.play("clink", 0.1)
	index += 1
	if index >= ROUNDS.size():
		_end()
		return true
	_line = ["Le videur : Hm.", "Le videur : … Mouais.", "Le videur : Continue.", "Le videur : Hm-hm."][index % 4]
	_show_round()
	return true


static func stars_for(error_count: int) -> int:
	if error_count == 0:
		return 3
	if error_count <= 2:
		return 2
	return 1


func _end() -> void:
	for b in _buttons:
		b.queue_free()
	_buttons.clear()
	var message := "Le videur s'écarte sans un mot. Tu entres au Bunker !"
	if errors > 0:
		message += " (après %d « Heute nicht »)" % errors
	finish(stars_for(errors), message)


func _process(delta: float) -> void:
	_shake = maxf(0.0, _shake - delta)
	queue_redraw()


func _draw_game() -> void:
	var font := get_theme_default_font()
	var shake := Vector2(sin(_shake * 60.0) * 3.0 * _shake / 0.4, 0)
	# La porte d'acier, le videur à droite, l'héroïne à gauche avec ce qu'elle a choisi.
	draw_rect(Rect2(size.x / 2.0 - 30, 44, 60, 100), Color(0.22, 0.22, 0.25))
	draw_rect(Rect2(size.x / 2.0 - 34, 40, 68, 3), Color(0.8, 0.35, 1.0))
	draw_texture_rect(BOUNCER, Rect2(Vector2(size.x / 2.0 + 40, 62) + shake, Vector2(80, 80)), false)
	draw_texture_rect(HERO, Rect2(size.x / 2.0 - 84, 92, 48, 48), false)
	for k in index:  # ce qui est validé
		if k < 3:
			draw_string(font, Vector2(8, 70 + k * 14), "+ " + ROUNDS[k][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.6, 1.0, 0.6))
	var q: String = ROUNDS[mini(index, ROUNDS.size() - 1)][0] if not finished else ""
	draw_string(font, Vector2(0, 160), q, HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, Color(1.0, 0.85, 0.4))
	draw_string(font, Vector2(0, 46), _line, HORIZONTAL_ALIGNMENT_CENTER, size.x, 10, Color.WHITE)
	draw_string(font, Vector2(8, 158), "%d/%d" % [index, ROUNDS.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.8, 0.8, 0.9))
