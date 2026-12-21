extends Control
## Écran de défaite, façon années 80 / Vice City : le pré passe en noir et blanc teinté de rose,
## la caméra se rapproche lentement du plat vide, un soleil couchant à rayures se lève derrière
## un grand titre penché en rose néon, sur un accord de synthé dramatique.
## Puis deux boutons : retenter le combat, ou tout recommencer.

signal retry
signal restart

const TITLE_FONT := preload("res://assets/fonts/DejaVuSansMono-BoldOblique.ttf")
const NEON := Color(1.0, 0.3, 0.72)
const CYAN := Color(0.25, 0.95, 1.0)
const SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount = 0.0;
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float g = dot(c, vec3(0.3, 0.59, 0.11));
	vec3 duo = mix(vec3(0.16, 0.03, 0.24), vec3(1.0, 0.62, 0.8), g);  // violet nuit -> rose
	COLOR = vec4(mix(c, duo, amount), 1.0);
}
"""

var title := "MÉCHOUI DÉVORÉ"     ## modifiables avant d'ajouter l'écran (Berlin a les siens)
var lines: Array = ["Les Pigeons Pirates ont englouti le méchoui.", "Ce soir, le pré. Demain… le monde."]
var button_texts: Array = ["Réessayer le combat", "Rejouer depuis le début"]
var _t := 0.0
var _filter: ColorRect
var _buttons: HBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	add_to_group("touch_ui")
	_filter = ColorRect.new()
	_filter.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_filter.mouse_filter = MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = SHADER
	_filter.material = material
	add_child(_filter)
	create_tween().tween_method(func(v: float) -> void: material.set_shader_parameter("amount", v), 0.0, 1.0, 1.5)
	Sfx.play("doom", 0.0)

	_buttons = HBoxContainer.new()
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.add_theme_constant_override("separation", 10)
	_buttons.anchor_left = 0.0
	_buttons.anchor_right = 1.0
	_buttons.anchor_top = 1.0
	_buttons.anchor_bottom = 1.0
	_buttons.offset_top = -40
	_buttons.offset_bottom = -12
	_buttons.modulate.a = 0.0
	add_child(_buttons)
	for spec in [[button_texts[0], retry], [button_texts[1], restart]]:
		var button := Button.new()
		button.text = spec[0]
		button.focus_mode = FOCUS_NONE
		button.add_theme_font_size_override("font_size", 11)
		button.custom_minimum_size = Vector2(130, 26)
		var sig: Signal = spec[1]
		button.pressed.connect(func() -> void: sig.emit())
		_buttons.add_child(button)
	create_tween().tween_property(_buttons, "modulate:a", 1.0, 0.6).set_delay(2.6)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var center := Vector2(size.x / 2.0, size.y * 0.42)
	var appear := clampf((_t - 0.8) / 0.6, 0.0, 1.0)
	if appear <= 0.0:
		return
	# Soleil couchant à rayures, qui monte derrière le titre.
	var sun_r := 46.0
	var sun_c := center + Vector2(0, 14 + 30 * (1.0 - appear))
	for y in range(-int(sun_r), int(sun_r)):
		var k := float(y + sun_r) / (2.0 * sun_r)
		if y > 0 and (y / 4) % 2 == 1:
			continue  # bandes vides dans le bas du soleil
		var half := sqrt(sun_r * sun_r - y * y)
		var color := Color(1.0, 0.82, 0.3).lerp(Color(1.0, 0.25, 0.6), k)
		color.a = appear * 0.95
		draw_line(sun_c + Vector2(-half, y), sun_c + Vector2(half, y), color, 1.0)
	# Ligne d'horizon néon.
	draw_line(Vector2(0, sun_c.y + sun_r), Vector2(size.x, sun_c.y + sun_r), Color(CYAN, appear), 2.0)

	# Grand titre penché, rose néon à halo cyan ; il arrive en grandissant un peu trop, puis se pose.
	var font_size := 30
	var scale_k := 1.0 + 0.4 * pow(1.0 - appear, 2.0)
	var text_w := TITLE_FONT.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_set_transform(center, -0.06, Vector2(scale_k, scale_k))
	var pos := Vector2(-text_w / 2.0, 10)
	draw_string_outline(TITLE_FONT, pos + Vector2(3, 3), title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color(CYAN, 0.5 * appear))
	draw_string_outline(TITLE_FONT, pos, title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color(0.1, 0.0, 0.16, appear))
	draw_string(TITLE_FONT, pos, title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(NEON, appear))
	draw_set_transform(Vector2.ZERO)

	var sub_a := clampf((_t - 1.8) / 0.8, 0.0, 1.0)
	for i in lines.size():
		var y := center.y + 52 + i * 13
		draw_string_outline(TITLE_FONT, Vector2(0, y), lines[i], HORIZONTAL_ALIGNMENT_CENTER, size.x, 10, 4, Color(0, 0, 0, sub_a))
		draw_string(TITLE_FONT, Vector2(0, y), lines[i], HORIZONTAL_ALIGNMENT_CENTER, size.x, 10, Color(1, 1, 1, sub_a))
