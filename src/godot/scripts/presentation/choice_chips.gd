extends GridContainer
class_name ChoiceChips
## Big tappable choices, one of them selected: easier with a finger than a
## drop-down list. The selected chip is gold with dark ink.

## Emitted when the child taps a chip (not when select() is called).
signal chosen(id: String)

var selected_id := ""
var _buttons: Dictionary = {}

## Fill the chips: `options` is an Array of [id, caption].
func setup(options: Array, selected: String, column_count: int, font_size: int = 18, height: float = 50.0) -> ChoiceChips:
	columns = column_count
	add_theme_constant_override("h_separation", 10)
	add_theme_constant_override("v_separation", 10)
	for option: Array in options:
		var id := String(option[0])
		var button := Button.new()
		button.name = "Chip_" + id
		button.text = String(option[1])
		button.custom_minimum_size.y = height
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.add_theme_font_size_override("font_size", font_size)
		button.pressed.connect(func() -> void:
			select(id)
			chosen.emit(id))
		add_child(button)
		_buttons[id] = button
	select(selected)
	return self

## Show `id` as the selected chip.
func select(id: String) -> void:
	selected_id = id
	for key: String in _buttons:
		var button := _buttons[key] as Button
		var on := key == id
		MangaUi.style_button(button, MangaUi.GOLD if on else Color("#17334b"), int(button.get_theme_font_size("font_size")))
		# Narrow chips: thin side margins so "11 contre 11" stays on one line.
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			var style := button.get_theme_stylebox(state).duplicate() as StyleBoxFlat
			if style != null:
				style.content_margin_left = 4.0
				style.content_margin_right = 4.0
				button.add_theme_stylebox_override(state, style)
		button.add_theme_color_override("font_color", MangaUi.INK if on else Color.WHITE)
		button.add_theme_color_override("font_hover_color", MangaUi.INK if on else Color.WHITE)
		button.add_theme_color_override("font_pressed_color", MangaUi.INK if on else Color.WHITE)
		button.add_theme_color_override("font_focus_color", MangaUi.INK if on else Color.WHITE)
		button.add_theme_constant_override("outline_size", 0 if on else 5)
