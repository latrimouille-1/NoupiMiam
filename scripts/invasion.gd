extends Node2D
## Cinématique de l'invasion, après la pince à peluches :
## le ciel s'assombrit, la soucoupe des Pigeons Pirates arrive au-dessus du repas, le Capitaine Roucoule
## annonce la conquête du monde (dialogues façon Game Boy), l'héroïne appelle ses peluches,
## puis les pigeons vont nicher dans les arbres. Le signal « finished » lance le combat.

signal finished

const Plushies := preload("res://scripts/plushies.gd")
const SAUCER := preload("res://assets/sprites/pigeon_soucoupe.png")
const TEXTURES := {
	"corsaire": preload("res://assets/sprites/pigeon_corsaire_anim.png"),
	"astro": preload("res://assets/sprites/pigeon_astro_anim.png"),
	"capitaine": preload("res://assets/sprites/pigeon_capitaine_anim.png"),
}
const FLY_FRAMES := [0, 1, 2, 1]
const NIGHT := Color(0.62, 0.5, 0.82)

var meal_point := Vector2.ZERO
var _flyers: Array = []  # pigeons de la cinématique : ils battent des ailes
var _time := 0.0
var nest_points: Array = []
var guardian_ids: Array = []
var guard_spots: Array = []
var dialogue: GbDialogue
var shade: CanvasModulate


func _process(delta: float) -> void:
	_time += delta
	for i in _flyers.size():
		var sprite: Sprite2D = _flyers[i]
		if not is_instance_valid(sprite):
			continue
		sprite.frame = FLY_FRAMES[int(_time * 12.0 + i * 1.7) % FLY_FRAMES.size()]
		var moved: float = sprite.position.x - sprite.get_meta("last_x", sprite.position.x)
		if absf(moved) > 0.05:
			sprite.flip_h = moved > 0.0  # les sprites regardent à gauche
		sprite.set_meta("last_x", sprite.position.x)


## Un pigeon pirate qui vole (bande d'animation, images de vol).
func _pigeon(type: String, pos: Vector2) -> Sprite2D:
	var sprite := _sprite(TEXTURES[type], pos)
	sprite.hframes = 8
	_flyers.append(sprite)
	return sprite


func _sprite(tex: Texture2D, pos: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = tex
	sprite.position = pos
	add_child(sprite)
	return sprite


func _tween_to(node: Node2D, pos: Vector2, duration: float) -> Tween:
	var tween := create_tween()
	tween.tween_property(node, "position", pos, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return tween


func _say(lines: Array) -> void:
	dialogue.play(lines)
	await dialogue.finished


## Les répliques de l'invasion. called : les peluches appelées à l'aide (peut être vide).
static func invasion_lines() -> Array:
	return [
		["???", "ROUCOULOUUUU !! Tremblez, misérables Terriens !"],
		["CAPITAINE ROUCOULE", "Nous sommes les PIGEONS PIRATES de la Galaxie Grise ! Douze planètes conquises… et pas une miette laissée derrière nous !"],
		["CAPITAINE ROUCOULE", "Ce méchoui sera notre premier butin. Ce soir, votre festin… Demain, LE MONDE ENTIER !"],
		["CORSAIRE", "Rrrou rrrou ! On va nicher dans vos arbres ! Des milliers d'œufs ! Une armée de pigeons !"],
		["CAPITAINE ROUCOULE", "Pigeons de l'espace… À L'ABORDAAAAGE !!"],
	]


static func call_lines(called: Array) -> Array:
	if called.is_empty():
		return [["TOI", "Personne pour m'aider… Tant pis ! Ce méchoui, je le défendrai seule !"]]
	var names: Array = []
	for id in Plushies.ORDER:
		if id in called:
			names.append(Plushies.plush_name(id))
	return [["TOI", "Pas touche à notre méchoui ! %s… À MOI ! Protégez le repas !" % ", ".join(names)]]


const CHEF_LINES := [
	["CHEF", "Ils construisent des nids dans les arbres ! Tant qu'il en restera un, il en viendra d'autres !"],
	["CHEF", "Prends ton arc et touche « Tirer » : la flèche part vers le pigeon ou le nid le plus proche. Ramasse tes flèches tombées !"],
]


func play() -> void:
	await _say([["CHEF", "Quelles belles peluches ! Bon, passons à table… Mais… qu'est-ce que c'est que ce bruit, là-haut ?"]])
	# Le ciel s'assombrit, la soucoupe approche.
	create_tween().tween_property(shade, "color", NIGHT, 1.2)
	Sfx.play("ufo", 0.0)
	Sfx.vibrate([200, 0.5])
	var saucer := _sprite(SAUCER, meal_point + Vector2(-230, -150))
	await _tween_to(saucer, meal_point + Vector2(0, -62), 2.2).finished
	# L'équipage descend de la soucoupe.
	var crew := []
	for spec in [["corsaire", Vector2(-44, -36)], ["astro", Vector2(44, -40)], ["corsaire", Vector2(64, -16)],
			["capitaine", Vector2(0, -38)]]:
		var pigeon := _pigeon(spec[0], saucer.position)
		_tween_to(pigeon, meal_point + spec[1], 0.6)
		crew.append(pigeon)
		Sfx.play("coo", 0.15, -4.0)
		await get_tree().create_timer(0.35).timeout
	await get_tree().create_timer(0.5).timeout
	await _say(invasion_lines())

	# L'héroïne appelle ses peluches : elles surgissent autour de la table.
	await _say(call_lines(guardian_ids))
	for i in mini(guardian_ids.size(), guard_spots.size()):
		var plush := _sprite(Plushies.texture(guardian_ids[i]), meal_point + guard_spots[i] + Vector2(0, -7))
		plush.scale = Vector2.ZERO
		create_tween().tween_property(plush, "scale", Vector2(0.7, 0.7), 0.3) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		Sfx.play("pickup")
		await get_tree().create_timer(0.25).timeout

	# Le capitaine remonte dans sa soucoupe ; les autres partent nicher dans les arbres.
	_tween_to(crew[3], saucer.position, 0.6)
	for i in 3:
		_tween_to(crew[i], nest_points[i % nest_points.size()], 1.4)
	await get_tree().create_timer(0.7).timeout
	crew[3].hide()
	await _tween_to(saucer, meal_point + Vector2(0, -260), 1.2).finished
	await _say(CHEF_LINES)
	create_tween().tween_property(shade, "color", Color(0.88, 0.85, 0.95), 0.8)
	finished.emit()
	queue_free()


## Fin du combat gagné : le capitaine jure de revenir, la soucoupe s'en va.
func play_victory() -> void:
	var saucer := _sprite(SAUCER, meal_point + Vector2(0, -70))
	var captain := _pigeon("capitaine", meal_point + Vector2(0, -40))
	await _say([
		["CAPITAINE ROUCOULE", "Grrrou… Des peluches ?! Une archère ?! Ce n'était pas dans nos plans !"],
		["CAPITAINE ROUCOULE", "Retraite, pigeons ! Ce n'est qu'un au revoir, Terriens… Nous reviendrons ! Avec PLUS DE MIETTES !"],
		["TOI", "C'est ça ! Et ne revenez pas !"],
	])
	_tween_to(captain, saucer.position, 0.4)
	await get_tree().create_timer(0.4).timeout
	captain.hide()
	Sfx.play("ufo", 0.0)
	await _tween_to(saucer, meal_point + Vector2(260, -220), 1.4).finished
	create_tween().tween_property(shade, "color", Color.WHITE, 0.8)
	await get_tree().create_timer(0.8).timeout
	finished.emit()
	queue_free()
