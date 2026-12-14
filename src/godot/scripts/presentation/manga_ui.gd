extends RefCounted
class_name MangaUi
## The manga look shared by every menu and HUD: thick ink outlines, hard
## offset shadows (a comic panel printed on paper), slanted buttons that look
## in motion, condensed heavy titles, and a speed-line backdrop. Screens call
## these helpers instead of building their own StyleBoxFlat.

## Ink: the outline and shadow colour of every panel and title.
const INK := Color("#070a14")
const GOLD := Color("#ffd23f")
const PAPER := Color("#fff8e6")
const BACKDROP_SHADER: Shader = preload("res://src/godot/shaders/canvas_ui_manga_backdrop.gdshader")
## Horizontal slant of buttons (StyleBoxFlat.skew.x).
const BUTTON_SKEW := -0.07

## Title and button font: Barlow Condensed ExtraBold Italic (SIL Open Font
## License, assets/fonts/OFL-BarlowCondensed.txt), the title font of the web game.
const HEADLINE_FONT: FontFile = preload("res://assets/fonts/BarlowCondensed-ExtraBoldItalic.ttf")
## Bold body text (speech bubbles): Andika Bold (SIL Open Font License,
## assets/fonts/OFL-Andika.txt), made for children learning to read.
const BODY_BOLD_FONT: FontFile = preload("res://assets/fonts/Andika-Bold.ttf")

## The title font (missing glyphs such as emoji fall back to the system).
static func headline_font() -> Font:
	return HEADLINE_FONT

## A comic-panel box: ink border, hard shadow down-right.
static func panel_style(color: Color, radius: int = 12, border: int = 3) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = INK
	style.set_border_width_all(border)
	style.set_corner_radius_all(radius)
	style.shadow_color = Color(INK, 0.85)
	style.shadow_size = 1
	style.shadow_offset = Vector2(4.0, 5.0)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	return style

## A slanted action button: ink border, thicker at the bottom, a light rim on top.
static func button_style(color: Color, state: String = "normal") -> StyleBoxFlat:
	var style := panel_style(color, 10, 3)
	style.skew = Vector2(BUTTON_SKEW, 0.0)
	style.border_width_bottom = 6
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	match state:
		"hover", "focus":
			style.bg_color = color.lightened(0.14)
			style.border_color = Color("#1a1200")
		"pressed":
			style.bg_color = color.darkened(0.12)
			style.border_width_bottom = 3
			style.border_width_top = 5
			style.shadow_offset = Vector2(2.0, 2.0)
		"disabled":
			style.bg_color = color.lerp(Color("#3a4656"), 0.7)
	return style

## Give `button` the manga look in `color`, for every state.
static func style_button(button: Button, color: Color, font_size: int = 0) -> void:
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, button_style(color, state))
	button.add_theme_font_override("font", headline_font())
	if font_size > 0:
		button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", GOLD)
	button.add_theme_color_override("font_outline_color", INK)
	button.add_theme_constant_override("outline_size", 6)

## Turn `label` into a manga title: condensed heavy font, thick ink outline
## and a hard shadow.
static func style_title(label: Label, font_size: int = 0, color: Color = GOLD) -> void:
	label.add_theme_font_override("font", headline_font())
	if font_size > 0:
		label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", INK)
	label.add_theme_constant_override("outline_size", maxi(6, label.get_theme_font_size("font_size") / 4))
	label.add_theme_color_override("font_shadow_color", Color(INK, 0.9))
	label.add_theme_constant_override("shadow_offset_x", 3)
	label.add_theme_constant_override("shadow_offset_y", 4)

## Full-screen speed-line backdrop; `accent` tints the lines and dots.
static func backdrop(accent: Color = Color("#487acc")) -> ColorRect:
	var rect := ColorRect.new()
	rect.name = "MangaBackdrop"
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = BACKDROP_SHADER
	material.set_shader_parameter("accent_color", accent)
	rect.material = material
	return rect

## Style big labels as titles wherever screens add them (deferred, so the
## screen has set the label's size and colour first). Call once per tree.
static func watch_tree(tree: SceneTree, min_size: int = 24) -> void:
	tree.node_added.connect(func(node: Node) -> void:
		if node is Label:
			_style_if_title.call_deferred(node as Label, min_size))

static func _style_if_title(label: Label, min_size: int) -> void:
	if not is_instance_valid(label) or label.has_theme_font_override("font") or not label.has_theme_font_size_override("font_size"):
		return
	# Icons (one or two symbols) keep their own font.
	if label.get_theme_font_size("font_size") >= min_size and label.text.strip_edges().length() > 2:
		style_title(label, 0, label.get_theme_color("font_color"))
