class_name Follower
extends Node2D
## Un compagnon qui suit l'héroïne à la trace (une peluche, ou le Barbu), en sautillant quand il avance.
## Le niveau lui donne la position à rejoindre à chaque image (un point du chemin parcouru par l'héroïne).

var sprite: Sprite2D
var target := Vector2.ZERO
var beat_time := -1.0      ## temps de la musique (en battements) : il hoche la tête dessus ; -1 : pas de musique
var _hop := 0.0
var _home := Vector2.ZERO


## texture : l'image du compagnon ; frames : nombre d'images dans la bande (la 1re sert) ; scale_k : taille.
func setup(texture: Texture2D, frames := 1, scale_k := 1.0) -> void:
	sprite = Sprite2D.new()
	sprite.texture = texture
	sprite.hframes = frames
	sprite.scale = Vector2.ONE * scale_k
	var h := texture.get_height() * scale_k
	sprite.position = Vector2(0, -h / 2.0)
	_home = sprite.position
	add_child(sprite)
	target = position


func _process(delta: float) -> void:
	var to := target - position
	var dist := to.length()
	if dist > 1.0:
		position += to * minf(1.0, delta * 8.0)
		if absf(to.x) > 0.5:
			sprite.flip_h = to.x < 0.0
		_hop += delta * 14.0
	else:
		_hop = 0.0
	var y := -absf(sin(_hop)) * 3.0 if dist > 1.0 else 0.0
	var squash := 1.0
	if beat_time >= 0.0 and dist <= 1.0:  # à l'arrêt près du club : il hoche la tête en rythme
		var k := fmod(beat_time, 1.0)
		y = -2.0 * maxf(0.0, 1.0 - k * 4.0)
		squash = 1.0 + 0.08 * maxf(0.0, 1.0 - k * 3.0)
	sprite.position = _home + Vector2(0, y)
	sprite.scale.y = absf(sprite.scale.x) * (2.0 - squash) if beat_time >= 0.0 else absf(sprite.scale.x)
