extends StaticBody2D
## Le chef : donne la quête de la tomate quand le joueur s'approche.

signal talk(text: String)
signal talk_ended


func _ready() -> void:
	$TalkZone.body_entered.connect(_on_player_near)
	$TalkZone.body_exited.connect(_on_player_left)


func _on_player_near(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	talk.emit(_dialogue())


func _on_player_left(body: Node2D) -> void:
	if body.is_in_group("player"):
		talk_ended.emit()


func _dialogue() -> String:
	match Game.tomato_quest:
		Game.Quest.NOT_STARTED:
			Game.tomato_quest = Game.Quest.IN_PROGRESS
			return "Chef : Bonjour ! Je veux cuisiner un bon petit plat... Peux-tu me trouver une tomate ?"
		Game.Quest.IN_PROGRESS:
			if Game.has_item("tomate"):
				Game.give_to_chef("tomate")
				Game.tomato_quest = Game.Quest.DONE
				return "Chef : Oh, une belle tomate ! Merci ! Notre recette avance."
			return "Chef : La tomate doit se cacher quelque part dans le pré..."
		_:
			return "Chef : Reviens bientôt pour la suite de la recette !"
