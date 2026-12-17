extends Node2D
## Feu de camp : affiche le tourne-broche, le feu et le cochon selon l'avancement.

const RAW := Color.WHITE
const COOKED := Color(0.8, 0.5, 0.3)

var _time := 0.0

@onready var fire: Sprite2D = $Fire
@onready var spit: Sprite2D = $Spit
@onready var pig: Sprite2D = $Pig
@onready var crackle: AudioStreamPlayer2D = $Crackle


func _ready() -> void:
	Game.step_changed.connect(refresh)
	Game.progress_changed.connect(refresh)
	crackle.stream = Sfx.stream("crackle")
	crackle.finished.connect(crackle.play)  # en boucle tant que le feu brûle
	refresh()


func _process(delta: float) -> void:
	_time += delta
	fire.frame = int(_time * 6.0) % 2


func refresh() -> void:
	spit.visible = Game.is_done("broche")
	fire.visible = Game.is_done("feu")
	if fire.visible and not crackle.playing:
		crackle.play()
	elif not fire.visible:
		crackle.stop()
	pig.visible = Game.is_done("fourrer") and not Game.is_done("deguster")
	var cooked := 0.0
	if Game.is_done("cuire"):
		cooked = 1.0
	elif Game.step().get("id") == "cuire":
		cooked = float(Game.gestures) / Game.gestures_needed()
	pig.modulate = RAW.lerp(COOKED, cooked)
