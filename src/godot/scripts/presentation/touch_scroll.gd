extends Node
class_name TouchScroll
## Drag-to-scroll for every ScrollContainer on screen, on touch screens.
##
## Menus are mostly buttons, and a button keeps the finger for itself: the
## built-in ScrollContainer drag then only works in the gaps between them. This
## node watches touches before the interface does: a vertical slide that starts
## anywhere in a scroll area moves it (with inertia), and the button under the
## finger is released without being pressed. A tap still presses the button.

## Distance (in interface pixels) a finger travels before a touch becomes a slide.
const DRAG_THRESHOLD := 10.0
## How fast a flick slows down (per second, exponential).
const FRICTION := 5.0

var _scroll: ScrollContainer
var _touch_index := -1
var _start := Vector2.ZERO
var _last := Vector2.ZERO
var _last_ms := 0
var _dragging := false
var _velocity := 0.0

## True while a finger is sliding a scroll area.
func is_dragging() -> bool:
	return _dragging

func _input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch != null:
		if touch.pressed and _touch_index == -1:
			_begin(touch.index, touch.position)
		elif not touch.pressed and touch.index == _touch_index:
			_touch_index = -1
			_dragging = false
		return
	var drag := event as InputEventScreenDrag
	if drag != null and drag.index == _touch_index:
		_move(drag.position)
		return
	# Touches also arrive as mouse motion: while sliding, the interface must
	# not see it (no hover, no built-in drag on top of this one).
	if _dragging and event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()

func _begin(index: int, point: Vector2) -> void:
	_scroll = scroll_at(get_tree().root, point)
	if _scroll == null:
		return
	_touch_index = index
	_start = point
	_last = point
	_last_ms = Time.get_ticks_msec()
	_dragging = false
	_velocity = 0.0
	# This node does the dragging; the built-in drag would double it.
	_scroll.scroll_deadzone = 100000

func _move(point: Vector2) -> void:
	if not is_instance_valid(_scroll):
		_touch_index = -1
		return
	var travel := point - _start
	if not _dragging:
		if absf(travel.y) < DRAG_THRESHOLD or absf(travel.y) < absf(travel.x):
			return
		_dragging = true
		release_buttons(_scroll)
	var bar := _scroll.get_v_scroll_bar()
	var step := point.y - _last.y
	bar.value -= step
	var now := Time.get_ticks_msec()
	var seconds := maxf(float(now - _last_ms) / 1000.0, 0.001)
	_velocity = lerpf(_velocity, -step / seconds, 0.6)
	_last = point
	_last_ms = now
	get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if _touch_index != -1 or absf(_velocity) < 8.0 or not is_instance_valid(_scroll):
		return
	var bar := _scroll.get_v_scroll_bar()
	var before := bar.value
	bar.value += _velocity * delta
	_velocity *= exp(-FRICTION * delta)
	if is_equal_approx(bar.value, before):
		_velocity = 0.0

## The visible scroll area under `point` that can scroll vertically (the
## innermost one), or null. Sliders are left to themselves.
static func scroll_at(root: Node, point: Vector2) -> ScrollContainer:
	var found: ScrollContainer = null
	for node in root.find_children("*", "ScrollContainer", true, false):
		var scroll := node as ScrollContainer
		if scroll.is_visible_in_tree() and scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED and scroll.get_global_rect().has_point(point):
			found = scroll
	if found != null:
		for node in found.find_children("*", "Slider", true, false):
			var slider := node as Control
			if slider.is_visible_in_tree() and slider.get_global_rect().has_point(point):
				return null
	return found

## Release every button in `scroll` without pressing it (the finger slid).
static func release_buttons(scroll: Node) -> void:
	for node in scroll.find_children("*", "BaseButton", true, false):
		var button := node as BaseButton
		if not button.disabled:
			# Disabling a button drops the press in progress.
			button.disabled = true
			button.disabled = false
