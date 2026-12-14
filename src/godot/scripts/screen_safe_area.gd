extends RefCounted
class_name ScreenSafeArea

static func insets_for(safe_rect: Rect2, full_rect: Rect2) -> Dictionary:
	return {
		"left": maxf(0.0, safe_rect.position.x - full_rect.position.x),
		"top": maxf(0.0, safe_rect.position.y - full_rect.position.y),
		"right": maxf(0.0, full_rect.end.x - safe_rect.end.x),
		"bottom": maxf(0.0, full_rect.end.y - safe_rect.end.y)
	}

static func apply_to_screen(screen: Control) -> void:
	if OS.get_name() != "iOS" or not is_instance_valid(screen):
		return
	var viewport := screen.get_viewport()
	if viewport == null:
		return
	var device_safe_rect := Rect2(DisplayServer.get_display_safe_area())
	var viewport_safe_rect := device_safe_rect * viewport.get_final_transform().affine_inverse()
	var insets := insets_for(viewport_safe_rect, viewport.get_visible_rect())
	for child: Node in screen.get_children():
		if child is ScrollContainer:
			var scroll := child as ScrollContainer
			scroll.offset_left += float(insets["left"])
			scroll.offset_top += float(insets["top"])
			scroll.offset_right -= float(insets["right"])
			scroll.offset_bottom -= float(insets["bottom"])
		elif child is MarginContainer:
			var margin := child as MarginContainer
			for edge in ["left", "top", "right", "bottom"]:
				var current := margin.get_theme_constant("margin_" + edge)
				margin.add_theme_constant_override("margin_" + edge, current + roundi(float(insets[edge])))
