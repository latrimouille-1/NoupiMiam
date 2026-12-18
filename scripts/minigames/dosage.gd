extends MiniGame
## Mini-jeu « Doser la marinade » : la cuillère se remplit toute seule ;
## il faut appuyer quand elle est pleine à ras bord, sans la faire déborder.
## Une cuillerée par cuillère à soupe de la recette : 2 de sel, 2 de poivre, etc.

const Recipe := preload("res://scripts/recipe.gd")
const SPOONS := [["sel", 2], ["poivre", 2], ["ail", 2], ["paprika", 1], ["origan", 1], ["basilic", 1], ["thym", 1]]
const COLORS := {
	"sel": Color(0.95, 0.95, 0.97), "poivre": Color(0.25, 0.24, 0.26), "ail": Color(0.9, 0.85, 0.66),
	"paprika": Color(0.78, 0.2, 0.14), "origan": Color(0.45, 0.62, 0.26), "basilic": Color(0.3, 0.66, 0.2),
	"thym": Color(0.58, 0.63, 0.46),
}
const PERFECT := Vector2(0.9, 1.05)  ## plein à ras bord
const GOOD := Vector2(0.75, 1.12)    ## un peu juste ou un peu trop
const OVERFLOW := 1.2                ## au-delà, ça déborde
const START_SPEED := 0.75            ## cuillères par seconde au début
const SPEED_STEP := 0.06             ## de plus en plus vite
const PAUSE := 0.6                   ## pause entre deux cuillerées

var spoons: Array[String] = []  # une entrée par cuillerée
var index := 0
var fill := 0.0
var speed := START_SPEED
var points := 0
var perfects := 0  # cuillerées pleines à ras bord
var _pause := 0.0
var _feedback := ""
var _feedback_color := Color.WHITE
var _last_fill := 0.0
var _textures := {}  # chargées d'avance : un chargement pendant _draw() s'affiche en carré blanc


func _ready() -> void:
	super()
	setup("Doser la marinade", "Appuie quand la cuillère est pleine à ras bord… sans la faire déborder !")
	for spoon in SPOONS:
		_textures[spoon[0]] = Recipe.item_texture(spoon[0])
		for i in spoon[1]:
			spoons.append(spoon[0])
	add_button("Stop !", 1, stop_spoon)


func _process(delta: float) -> void:
	if finished:
		return
	if _pause > 0.0:
		_pause -= delta
		if _pause <= 0.0:
			fill = 0.0
			_feedback = ""
	else:
		fill += speed * delta
		if fill >= OVERFLOW:
			_judge()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		stop_spoon()
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		stop_spoon()


## Le joueur arrête la cuillère.
func stop_spoon() -> void:
	if finished or _pause > 0.0:
		return
	_judge()


static func spoon_points(value: float) -> int:
	if value >= PERFECT.x and value <= PERFECT.y:
		return 2
	if value >= GOOD.x and value <= GOOD.y:
		return 1
	return 0


static func stars_for(score: int, best: int) -> int:
	var ratio := float(score) / best
	if ratio >= 0.85:
		return 3
	if ratio >= 0.55:
		return 2
	return 1


func _judge() -> void:
	var p := spoon_points(fill)
	points += p
	_last_fill = fill
	match p:
		2:
			_feedback = "Parfait !"
			perfects += 1
			_feedback_color = Color(0.6, 1.0, 0.5)
			Sfx.play("pickup")
		1:
			_feedback = "Un peu juste" if fill < PERFECT.x else "Un peu trop"
			_feedback_color = Color(1.0, 0.85, 0.4)
			Sfx.play("deliver")
		_:
			_feedback = "Ça déborde !" if fill > GOOD.y else "Pas assez !"
			_feedback_color = Color(1.0, 0.45, 0.4)
			Sfx.play("stuff")
	index += 1
	speed += SPEED_STEP
	if index >= spoons.size():
		var result := stars_for(points, spoons.size() * 2)
		var messages := ["La marinade est un peu approximative…", "Bonne marinade !", "Dosage parfait, chef !"]
		finish(result, "%s\n%d cuillerées parfaites sur %d." % [
			messages[result - 1], perfects, spoons.size()])
	else:
		_pause = PAUSE


func _draw_game() -> void:
	if spoons.is_empty():
		return
	var item: String = spoons[mini(index, spoons.size() - 1)]
	var color: Color = COLORS[item]
	var center := Vector2(size.x / 2.0, size.y / 2.0 + 14.0)

	# L'ingrédient, à gauche.
	draw_texture_rect(_textures[item], Rect2(center + Vector2(-150, -48), Vector2(64, 64)), false)
	var font := get_theme_default_font()
	var done_of_item := 0
	var total_of_item := 0
	for i in spoons.size():
		if spoons[i] == item:
			total_of_item += 1
			if i < index:
				done_of_item += 1
	var label := "%s\ncuillère %d / %d" % [Recipe.item_name(item), mini(done_of_item + 1, total_of_item), total_of_item]
	draw_multiline_string(font, center + Vector2(-170, 30), label, HORIZONTAL_ALIGNMENT_CENTER, 104, 10)

	# La cuillère : une jauge qui se remplit de bas en haut.
	var gauge := Rect2(center + Vector2(-22, -66), Vector2(44, 100))
	var h := gauge.size.y / OVERFLOW
	draw_rect(gauge, Color(0.2, 0.2, 0.25))
	var shown := _last_fill if _pause > 0.0 else fill
	var level := minf(shown, OVERFLOW) * h
	draw_rect(Rect2(gauge.position.x, gauge.end.y - level, gauge.size.x, level), color)
	# Zone « parfait » et ras bord.
	var y_perfect_top := gauge.end.y - PERFECT.y * h
	var y_perfect_bottom := gauge.end.y - PERFECT.x * h
	draw_rect(Rect2(gauge.position.x - 6, y_perfect_top, 4, y_perfect_bottom - y_perfect_top), Color(0.5, 1.0, 0.4))
	draw_rect(Rect2(gauge.end.x + 2, y_perfect_top, 4, y_perfect_bottom - y_perfect_top), Color(0.5, 1.0, 0.4))
	draw_line(Vector2(gauge.position.x - 8, gauge.end.y - h), Vector2(gauge.end.x + 8, gauge.end.y - h), Color.WHITE, 1.0)
	draw_rect(Rect2(gauge.position.x, gauge.position.y, gauge.size.x, gauge.size.y - h), Color(1, 0.3, 0.3, 0.25))
	draw_rect(gauge, Color.WHITE, false, 1.0)
	draw_string(font, Vector2(gauge.end.x + 10, gauge.end.y - h + 4), "ras bord", HORIZONTAL_ALIGNMENT_LEFT, -1, 9)

	# Message et progression, à droite.
	if _feedback != "":
		draw_string(font, center + Vector2(50, -10), _feedback, HORIZONTAL_ALIGNMENT_LEFT, 120, 14, _feedback_color)
	for i in spoons.size():
		var dot := Vector2(size.x / 2.0 - spoons.size() * 6.0 + i * 12.0 + 6.0, gauge.end.y + 12.0)
		draw_circle(dot, 4.0, COLORS[spoons[i]] if i < index else Color(0.3, 0.3, 0.35))
		draw_arc(dot, 4.0, 0, TAU, 12, Color.WHITE, 1.0)
