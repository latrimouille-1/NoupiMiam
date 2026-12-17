extends Node
## Effets sonores (autoload « Sfx ») : Sfx.play("pickup").
## Les sons sont dans assets/sounds/ ; on peut remplacer un .wav par un vrai son du même nom.
## Le bouton « Son » coupe tout le bus Master, y compris les sons placés dans le monde.

const POOL_SIZE := 8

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
