extends "res://tests/unit/unit_test.gd"
## The shared manga look: ink panels, slanted buttons, titles, backdrop.

func test_panels_have_ink_border_and_hard_shadow() -> void:
	var style := MangaUi.panel_style(Color("#123456"))
	assert_eq(style.border_color, MangaUi.INK, "ink outline")
	assert_true(style.border_width_left >= 3, "thick outline")
	assert_true(style.shadow_offset.x > 0.0 and style.shadow_offset.y > 0.0, "shadow down-right")
	assert_true(style.shadow_size <= 1, "hard shadow, not a blur")

func test_buttons_are_slanted_and_sink_when_pressed() -> void:
	var normal := MangaUi.button_style(Color("#b94b34"))
	var pressed := MangaUi.button_style(Color("#b94b34"), "pressed")
	assert_true(normal.skew.x < 0.0, "slanted like a speed panel")
	assert_true(normal.border_width_bottom > pressed.border_width_bottom, "pressed button loses its depth")
	assert_true(pressed.bg_color.v < normal.bg_color.v, "pressed is darker")

func test_style_button_covers_every_state() -> void:
	var button := Button.new()
	MangaUi.style_button(button, Color("#245b8b"), 22)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		assert_true(button.has_theme_stylebox_override(state), state)
	assert_true(button.has_theme_font_override("font"), "headline font")
	button.free()

func test_titles_get_font_and_outline() -> void:
	var label := Label.new()
	MangaUi.style_title(label, 32)
	assert_eq(label.get_theme_font_size("font_size"), 32, "size")
	assert_true(label.get_theme_constant("outline_size") >= 6, "ink outline")
	assert_eq(label.get_theme_font("font"), MangaUi.HEADLINE_FONT, "Barlow Condensed (OFL), shipped with the game")
	label.free()

func test_backdrop_uses_the_speed_line_shader() -> void:
	var rect := MangaUi.backdrop(Color("#3fae6a"))
	var material := rect.material as ShaderMaterial
	assert_true(material != null and material.shader == MangaUi.BACKDROP_SHADER, "backdrop shader")
	assert_eq(rect.mouse_filter, Control.MOUSE_FILTER_IGNORE, "never steals taps")
	rect.free()
