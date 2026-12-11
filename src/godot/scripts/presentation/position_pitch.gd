extends Control
class_name PositionPitch
## The child's position picker: a small pitch (our half and the middle) with
## one round chip per position of the chosen format, where that player stands.
## Tapping a chip selects that position.

## Emitted when the child taps a position (not when select() is called).
signal chosen(position_id: String)

const DOT := 46.0
const LABEL_WIDTH := 92.0
## Picker height per format: more players need more room between rows.
const HEIGHTS := {5: 360.0, 8: 400.0, 11: 460.0}
## One-line names under the chips (the full name is on the player card).
const SHORT_NAMES := {
	"gk": ["Gardien", "Doelman"], "cb": ["Défenseur", "Verdediger"],
	"lb": ["Arr. gauche", "Linksachter"], "rb": ["Arr. droit", "Rechtsachter"],
	"lcb": ["Central G", "Centraal L"], "rcb": ["Central D", "Centraal R"],
	"dm": ["Milieu déf.", "Verd. midden"], "cm": ["Milieu", "Midden"],
	"lcm": ["Milieu G", "Midden L"], "rcm": ["Milieu D", "Midden R"],
	"lm": ["Milieu G", "Midden L"], "rm": ["Milieu D", "Midden R"],
	"lw": ["Ailier G", "Links"], "rw": ["Ailier D", "Rechts"], "st": ["Attaquant", "Spits"],
}

var selected_id := ""
var _team_size := 5
var _language := "fr"
var _dots: Dictionary = {}
var _labels: Dictionary = {}

## Show the positions of `team_size`, with `selected` highlighted.
func setup(team_size: int, selected: String, language: String) -> PositionPitch:
	_team_size = team_size
	_language = language
	custom_minimum_size = Vector2(0.0, float(HEIGHTS.get(team_size, 400.0)))
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for child in get_children():
		child.queue_free()
	_dots.clear()
	_labels.clear()
	for entry: Dictionary in ScenarioData.positions_for(team_size):
		var id := String(entry.get("id", ""))
		var dot := Button.new()
		dot.name = "Position_" + id
		dot.text = short_name(String(entry.get("role", "")), language)
		dot.custom_minimum_size = Vector2(DOT, DOT)
		dot.size = Vector2(DOT, DOT)
		dot.add_theme_font_override("font", MangaUi.HEADLINE_FONT)
		dot.add_theme_font_size_override("font_size", 17)
		dot.pressed.connect(func() -> void:
			select(id)
			chosen.emit(id))
		add_child(dot)
		_dots[id] = dot
		var label := Label.new()
		var names: Array = SHORT_NAMES.get(id, [])
		label.text = String(names[0 if language == "fr" else 1]) if names.size() == 2 else String(entry.get(language, entry.get("fr", "")))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.clip_text = true
		label.size = Vector2(LABEL_WIDTH, 0.0)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override("font_size", 12)
		label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
		label.add_theme_constant_override("outline_size", 4)
		add_child(label)
		_labels[id] = label
	select(selected)
	_place()
	return self

func _ready() -> void:
	resized.connect(_place)

## Highlight `id` (the first position when it is not in this format).
func select(id: String) -> void:
	selected_id = String(ScenarioData.position_for(_team_size, id).get("id", ""))
	for key: String in _dots:
		var on: bool = key == selected_id
		var dot := _dots[key] as Button
		for state in ["normal", "hover", "pressed", "focus"]:
			var style := StyleBoxFlat.new()
			style.bg_color = MangaUi.GOLD if on else Color("#17334b")
			style.set_corner_radius_all(int(DOT / 2.0))
			style.set_border_width_all(3)
			style.border_color = MangaUi.INK if on else Color("#e9f2ff")
			style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
			style.shadow_size = 1
			style.shadow_offset = Vector2(2.0, 3.0)
			dot.add_theme_stylebox_override(state, style)
		for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			dot.add_theme_color_override(color_name, MangaUi.INK if on else Color.WHITE)
		dot.add_theme_color_override("font_outline_color", MangaUi.INK)
		dot.add_theme_constant_override("outline_size", 0 if on else 4)
		var label := _labels[key] as Label
		label.add_theme_color_override("font_color", MangaUi.GOLD if on else Color.WHITE)

## Where a field point (0..100 across, 34..136 from the far side to our goal)
## sits inside a picker of `area` size, leaving room for chips and names.
static func to_local_point(field: Vector2, area: Vector2) -> Vector2:
	var x := 30.0 + clampf(field.x / 100.0, 0.0, 1.0) * maxf(area.x - 60.0, 1.0)
	var y := 26.0 + clampf((field.y - 34.0) / 102.0, 0.0, 1.0) * maxf(area.y - 78.0, 1.0)
	return Vector2(x, y)

func _place() -> void:
	for entry: Dictionary in ScenarioData.positions_for(_team_size):
		var id := String(entry.get("id", ""))
		if not _dots.has(id):
			continue
		var center := to_local_point(Vector2(float(entry.get("x", 50.0)), float(entry.get("y", 70.0))), size)
		(_dots[id] as Button).position = center - Vector2(DOT, DOT) * 0.5
		var label := _labels[id] as Label
		label.position = Vector2(clampf(center.x - LABEL_WIDTH * 0.5, 0.0, maxf(size.x - LABEL_WIDTH, 0.0)), center.y + DOT * 0.5 + 1.0)
	queue_redraw()

func _draw() -> void:
	var area := Rect2(Vector2.ZERO, size)
	draw_style_box(MangaUi.panel_style(Color("#2f8a45"), 14, 3), area)
	var inner := area.grow(-8.0)
	# Mown stripes.
	var stripes := 7
	for index in range(stripes):
		if index % 2 == 0:
			var stripe_height := inner.size.y / float(stripes)
			draw_rect(Rect2(inner.position + Vector2(0.0, stripe_height * index), Vector2(inner.size.x, stripe_height)), Color(1.0, 1.0, 1.0, 0.06))
	var line := Color(1.0, 1.0, 1.0, 0.75)
	# Halfway line and centre circle (field y = 70), our penalty box and goal.
	var halfway := to_local_point(Vector2(50.0, 70.0), size)
	draw_line(Vector2(inner.position.x, halfway.y), Vector2(inner.end.x, halfway.y), line, 2.0)
	draw_arc(halfway, (to_local_point(Vector2(50.0, 82.0), size).y - halfway.y), 0.0, TAU, 40, line, 2.0)
	var box_top := to_local_point(Vector2(22.0, 118.0), size)
	var box_end := to_local_point(Vector2(78.0, 140.0), size)
	draw_rect(Rect2(box_top, Vector2(box_end.x - box_top.x, inner.end.y - box_top.y)), line, false, 2.0)
	draw_rect(Rect2(area.end.x * 0.5 - 30.0, inner.end.y - 5.0, 60.0, 5.0), Color.WHITE)

## Two letters for a role on its chip, in the child's language.
static func short_name(role: String, language: String) -> String:
	var french := {"GK": "G", "CB": "DC", "FB": "AR", "CM": "MC", "W": "AI", "ST": "AT"}
	var dutch := {"GK": "DM", "CB": "CV", "FB": "AC", "CM": "MV", "W": "FL", "ST": "SP"}
	return String((french if language == "fr" else dutch).get(role, role))
