extends SceneTree
## Pousse le cochon contre chaque bord du pré et vérifie qu'il reste dedans.
## Lancement : godot --headless --path . -s tests/test_borders.gd
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var game := root.get_node("Game")
	game.save_path = "user://test_save.json"  # ne pas écraser la vraie partie
	root.get_node("Game").difficulty = "normal"  # les réglages testés sont ceux du niveau « Normal »
	game.reset()
	change_scene_to_file("res://scenes/main.tscn")
	for i in 5: await physics_frame
	var main := current_scene
	while game.step()["id"] != "cochon":  # l'étape de la chasse au cochon
		game.step_index += 1
	game.step_changed.emit()
	for i in 5: await physics_frame
	var player: Node2D = main.get_node("Entities/Player")
	var world := Rect2(Vector2(16, 16), Vector2(48 * 16 - 32, 30 * 16 - 32))
	var pig: Node2D
	for n in main.get_node("Entities").get_children():
		if n.get_script() and n.get_script().resource_path.ends_with("pig.gd"):
			pig = n
	pig.get_node("CatchZone").monitoring = false  # on veut le pousser, pas l'attraper
	var escaped := 0
	# [position du cochon, décalage du joueur] pour chaque bord, à plusieurs hauteurs
	var cases := []
	for y in [40, 104, 200, 280, 376, 440]:
		cases.append([Vector2(40, y + 4), Vector2(30, 0)])
		cases.append([Vector2(728, y + 4), Vector2(-30, 0)])
	for x in [60, 200, 400, 600]:
		cases.append([Vector2(x, 40), Vector2(0, 30)])
		cases.append([Vector2(x, 445), Vector2(0, -30)])
	for c in cases:
		pig.global_position = c[0]
		player.global_position = c[0] + c[1]
		for t in 240:
			var to_pig: Vector2 = pig.global_position - player.global_position
			player.joystick.move_to(player.joystick.center() + to_pig.normalized() * Joystick.RADIUS)  # on pousse le joystick vers le cochon
			await physics_frame
		if not world.grow(2).has_point(pig.global_position):
			escaped += 1
			printerr("ÉCHEC : le cochon sort du pré, départ ", c[0], " -> ", pig.global_position)
	print("Test bordures : %s" % ("OK" if escaped == 0 else "%d évasion(s) sur %d" % [escaped, cases.size()]))
	quit(1 if escaped > 0 else 0)
