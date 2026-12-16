extends Area2D
## Zone d'interaction (le chef, le feu de camp) : prévient quand le joueur entre ou sort.

signal player_entered(station_id: String)
signal player_exited(station_id: String)

@export var station_id := ""


func _ready() -> void:
	add_to_group("station")
	body_entered.connect(func(body: Node2D) -> void:
		if body.is_in_group("player"):
			player_entered.emit(station_id))
	body_exited.connect(func(body: Node2D) -> void:
		if body.is_in_group("player"):
			player_exited.emit(station_id))
