extends Node
## Effets sonores et vibrations (autoload « Sfx ») : Sfx.play("pickup").
## Les sons sont dans assets/sounds/ ; on peut remplacer un .wav par un vrai son du même nom.
## Le bouton « Son » coupe tout le bus Master, y compris les sons placés dans le monde.
## Le bouton « Vibreur » coupe les vibrations (téléphone seulement).

const POOL_SIZE := 8
const FOOTSTEPS := {
	"grass": ["step_grass_1", "step_grass_2", "step_grass_3"],
	"concrete": ["step_concrete_1", "step_concrete_2", "step_concrete_3"],
}

## Vibration jouée avec un son : [durée en ms, force de 0 à 1].
## Plusieurs paires à la suite font un motif : [ms, force, pause en ms, ms, force...].
const HAPTICS := {
	"pickup": [18, 0.35],
	"deliver": [30, 0.5],
	"hammer": [45, 0.9],
	"flint": [25, 0.6],
	"whisk": [15, 0.3],
	"stir": [15, 0.25],
	"stuff": [35, 0.5],
	"brush": [12, 0.2],
	"creak": [20, 0.35],
	"chop": [40, 0.8],
	"eat": [30, 0.4],
	"step_done": [40, 0.5, 90, 60, 0.7],
	"finish": [60, 0.6, 120, 60, 0.6, 120, 160, 1.0],
	"squeal": [120, 0.9],
	"clink": [12, 0.3],
	"oops": [50, 0.45],
	"twang": [15, 0.3],
	"hit": [35, 0.6],
	"crack": [70, 0.9],
	"doom": [600, 1.0],
	"boing": [60, 0.9],
	"hug": [25, 0.3],
	"powerup": [40, 0.5, 60, 40, 0.7],
	"hatch": [80, 0.8, 100, 120, 1.0],
	"wave": [150, 0.7],
	"sparkle": [30, 0.4],
	"slash": [35, 0.7],
	"bite": [60, 0.8],
	"bretagne": [120, 0.9, 80, 120, 0.9, 80, 200, 1.0],
	"pill": [20, 0.3],
	"spray": [15, 0.2],
	"scratch": [30, 0.4],
}

var _players: Array[AudioStreamPlayer] = []
var _streams := {}


func _ready() -> void:
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	apply_mute()


func stream(sound: String) -> AudioStream:
	if not _streams.has(sound):
		_streams[sound] = load("res://assets/sounds/%s.wav" % sound)
	return _streams[sound]


## pitch_jitter : petite variation de hauteur pour que les sons répétés lassent moins.
func play(sound: String, pitch_jitter := 0.06, volume_db := 0.0) -> void:
	if sound == "":
		return
	var player := _free_player()
	player.stream = stream(sound)
	player.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	player.volume_db = volume_db
	player.play()
	if HAPTICS.has(sound):
		vibrate(HAPTICS[sound])


## Un pas (son discret, sans vibration) : dans l'herbe ou sur le béton.
func footstep(surface := "grass") -> void:
	play(FOOTSTEPS.get(surface, FOOTSTEPS["grass"]).pick_random(), 0.12, -10.0)


## Vibre selon un motif [ms, force, pause, ms, force, ...].
func vibrate(pattern: Array) -> void:
	if not Game.vibration_on or not OS.has_feature("mobile"):
		return
	var i := 0
	while i < pattern.size():
		Input.vibrate_handheld(pattern[i], pattern[i + 1])
		if i + 2 >= pattern.size():
			break
		await get_tree().create_timer((pattern[i] + pattern[i + 2]) / 1000.0).timeout
		i += 3


func _free_player() -> AudioStreamPlayer:
	for player in _players:
		if not player.playing:
			return player
	# Tous occupés : on reprend celui qui joue depuis le plus longtemps.
	var oldest := _players[0]
	for player in _players:
		if player.get_playback_position() > oldest.get_playback_position():
			oldest = player
	return oldest


func apply_mute() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), not Game.sound_on)


func _exit_tree() -> void:
	_streams.clear()  # libère les sons en quittant
