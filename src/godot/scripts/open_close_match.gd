extends Control
class_name OpenCloseMatch

signal match_finished(report: Dictionary)

var _session: SessionData
var _rounds: Array[Dictionary] = []
var _round_index: int = 0
var _correct_count: int = 0
var _remaining_seconds: float = 0.0
var _answered: bool = false
var _question_label: Label
var _player_label: Label
var _progress_label: Label
var _timer_label: Label
var _timer_bar: ProgressBar
var _answer_row: HBoxContainer
var _feedback_panel: PanelContainer
var _feedback_title: Label
var _feedback_text: Label
var _continue_button: Button
var _ball_marker: MeshInstance3D

## Receive the shared player session before this screen enters the scene tree.
func configure(session_data: SessionData) -> void:
	_session = session_data

func _ready() -> void:
	if _session == null:
		return
	_build_pitch()
	_build_interface()
	_rounds = ScenarioData.create_open_close_rounds()
	_show_round()
	set_process(true)

func _process(delta: float) -> void:
	if _answered or _rounds.is_empty():
		return
	_remaining_seconds = maxf(0.0, _remaining_seconds - delta)
	_timer_bar.value = _remaining_seconds
	_timer_label.text = "%.1f s" % _remaining_seconds
	if _remaining_seconds <= 0.0:
		_answer("")

func _build_pitch() -> void:
	var viewport_container := SubViewportContainer.new()
	viewport_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	viewport_container.stretch = true
	viewport_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(viewport_container)

	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport_container.add_child(viewport)

	var world := Node3D.new()
	viewport.add_child(world)
	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#071321")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#8fa6c3")
	environment.ambient_light_energy = 0.35
	environment_node.environment = environment
	world.add_child(environment_node)

	var camera := Camera3D.new()
	camera.position = Vector3(0.0, 62.0, 82.0)
	camera.fov = 48.0
	world.add_child(camera)
	camera.look_at(Vector3(0.0, 0.0, 0.0), Vector3.UP)

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-48.0, -25.0, 0.0)
	key_light.light_color = Color("#fff0cf")
	key_light.light_energy = 1.4
	world.add_child(key_light)

	var fill_light := DirectionalLight3D.new()
	fill_light.rotation_degrees = Vector3(-36.0, 145.0, 0.0)
	fill_light.light_color = Color("#8ebcff")
	fill_light.light_energy = 0.4
	world.add_child(fill_light)
	_add_pitch_meshes(world)
	_add_players(world)
	_ball_marker = _mesh_instance(SphereMesh.new(), Color("#fff1a8"))
	_ball_marker.scale = Vector3.ONE * 0.8
	_ball_marker.position = Vector3(0.0, 0.65, 0.0)
	world.add_child(_ball_marker)

func _add_pitch_meshes(world: Node3D) -> void:
	_add_box(world, Vector3(0.0, -0.15, 0.0), Vector3(66.0, 0.3, 94.0), Color("#102a25"))
	_add_box(world, Vector3(0.0, 0.02, 0.0), Vector3(60.0, 0.08, 88.0), Color("#246d49"))
	for stripe_index in range(8):
		var shade := Color("#2b7950") if stripe_index % 2 == 0 else Color("#236844")
		_add_box(world, Vector3(0.0, 0.075, -38.5 + float(stripe_index) * 11.0), Vector3(60.0, 0.035, 11.0), shade)
	var white := Color("#e9f2df")
	_add_box(world, Vector3(-29.5, 0.12, 0.0), Vector3(0.18, 0.04, 86.0), white)
	_add_box(world, Vector3(29.5, 0.12, 0.0), Vector3(0.18, 0.04, 86.0), white)
	_add_box(world, Vector3(0.0, 0.12, -43.0), Vector3(59.0, 0.04, 0.18), white)
	_add_box(world, Vector3(0.0, 0.12, 43.0), Vector3(59.0, 0.04, 0.18), white)
	_add_box(world, Vector3(0.0, 0.12, 0.0), Vector3(59.0, 0.04, 0.16), white)
	var center_mark := CylinderMesh.new()
	center_mark.top_radius = 0.32
	center_mark.bottom_radius = 0.32
	center_mark.height = 0.05
	var center_dot := _mesh_instance(center_mark, white)
	center_dot.position = Vector3(0.0, 0.17, 0.0)
	world.add_child(center_dot)
	_add_goal(world, -44.0)
	_add_goal(world, 44.0)

func _add_goal(world: Node3D, z_position: float) -> void:
	var goal_color := Color("#f4f4e8")
	for side: int in [-1, 1]:
		_add_box(world, Vector3(float(side) * 5.2, 2.3, z_position), Vector3(0.22, 4.6, 0.22), goal_color)
	_add_box(world, Vector3(0.0, 4.6, z_position), Vector3(10.6, 0.22, 0.22), goal_color)

func _add_players(world: Node3D) -> void:
	var positions := ScenarioData.positions_for(_session.team_size)
	for position: Dictionary in positions:
		var x_value := (float(position.get("x", 50.0)) - 50.0) * 0.52
		var z_value := (float(position.get("y", 67.0)) - 67.0) * 0.52
		var is_selected := String(position.get("id", "")) == _session.position_id
		_add_player(world, Vector3(x_value, 0.0, z_value), Color("#d75236"), is_selected)
		_add_player(world, Vector3(-x_value, 0.0, -z_value), Color("#366eb8"), false)

func _add_player(world: Node3D, location: Vector3, shirt_color: Color, selected: bool) -> void:
	var player := Node3D.new()
	player.position = location
	world.add_child(player)
	if selected:
		var ring := CylinderMesh.new()
		ring.top_radius = 1.0
		ring.bottom_radius = 1.0
		ring.height = 0.08
		var marker := _mesh_instance(ring, Color("#ffd66b"))
		marker.position.y = 0.09
		player.add_child(marker)
	var torso := CapsuleMesh.new()
	torso.radius = 0.62
	torso.height = 1.9
	var body := _mesh_instance(torso, shirt_color)
	body.position.y = 1.15
	player.add_child(body)
	var head := SphereMesh.new()
	head.radius = 0.47
	head.height = 0.94
	var face := _mesh_instance(head, Color("#d9a078"))
	face.position.y = 2.35
	player.add_child(face)

func _add_box(parent: Node3D, location: Vector3, dimensions: Vector3, color: Color, rotation_y: float = 0.0) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = dimensions
	var instance := _mesh_instance(box, color)
	instance.position = location
	instance.rotation.y = rotation_y
	parent.add_child(instance)
	return instance

func _mesh_instance(mesh: Mesh, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	instance.material_override = material
	return instance

func _build_interface() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	margin.add_child(layout)

	var title := Label.new()
	title.text = Localization.text("match_title", _session.language)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color("#ffd66b"))
	layout.add_child(title)

	_player_label = Label.new()
	var position: Dictionary = ScenarioData.position_for(_session.team_size, _session.position_id)
	var position_name := String(position.get(_session.language, position.get("fr", "")))
	_player_label.text = "%s  ·  %s  ·  %d" % [_session.player_name, position_name, _session.team_size]
	_player_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_player_label.add_theme_font_size_override("font_size", 18)
	layout.add_child(_player_label)

	var instruction := Label.new()
	instruction.text = Localization.text("match_instructions", _session.language)
	instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instruction.add_theme_font_size_override("font_size", 18)
	layout.add_child(instruction)

	var status_row := HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 12)
	layout.add_child(status_row)
	_progress_label = Label.new()
	_progress_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_label.add_theme_font_size_override("font_size", 18)
	status_row.add_child(_progress_label)
	_timer_bar = ProgressBar.new()
	_timer_bar.custom_minimum_size = Vector2(100, 24)
	_timer_bar.show_percentage = false
	_timer_bar.max_value = float(ScenarioData.MATCH_SETTINGS["decision_time_seconds"])
	status_row.add_child(_timer_bar)
	_timer_label = Label.new()
	_timer_label.custom_minimum_size.x = 64
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_timer_label.add_theme_font_size_override("font_size", 18)
	status_row.add_child(_timer_label)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(spacer)

	_question_label = Label.new()
	_question_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_question_label.add_theme_font_size_override("font_size", 36)
	_question_label.add_theme_color_override("font_color", Color.WHITE)
	layout.add_child(_question_label)

	_answer_row = HBoxContainer.new()
	_answer_row.add_theme_constant_override("separation", 16)
	_answer_row.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_child(_answer_row)
	var open_button := _action_button(Localization.text("open_action", _session.language), Color("#b94b34"))
	open_button.pressed.connect(func() -> void: _answer("open"))
	_answer_row.add_child(open_button)
	var close_button := _action_button(Localization.text("close_action", _session.language), Color("#23568b"))
	close_button.pressed.connect(func() -> void: _answer("close"))
	_answer_row.add_child(close_button)

	_feedback_panel = PanelContainer.new()
	_feedback_panel.visible = false
	_feedback_panel.add_theme_stylebox_override("panel", _feedback_style())
	layout.add_child(_feedback_panel)
	var feedback_content := VBoxContainer.new()
	feedback_content.add_theme_constant_override("separation", 10)
	_feedback_panel.add_child(feedback_content)
	_feedback_title = Label.new()
	_feedback_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_title.add_theme_font_size_override("font_size", 24)
	feedback_content.add_child(_feedback_title)
	_feedback_text = Label.new()
	_feedback_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_text.add_theme_font_size_override("font_size", 20)
	feedback_content.add_child(_feedback_text)
	_continue_button = _action_button(Localization.text("continue", _session.language), Color("#17334b"))
	_continue_button.pressed.connect(_advance_round)
	feedback_content.add_child(_continue_button)

func _action_button(caption: String, color: Color) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0, 68)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 24)
	button.add_theme_color_override("font_color", Color.WHITE)
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(14)
	button.add_theme_stylebox_override("normal", style)
	var hover := style.duplicate() as StyleBoxFlat
	hover.bg_color = color.lightened(0.14)
	button.add_theme_stylebox_override("hover", hover)
	return button

func _feedback_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#0b1c2ee8")
	style.border_color = Color("#f4bd4f")
	style.set_border_width_all(2)
	style.set_corner_radius_all(16)
	style.content_margin_left = 18.0
	style.content_margin_top = 14.0
	style.content_margin_right = 18.0
	style.content_margin_bottom = 14.0
	return style

func _show_round() -> void:
	if _round_index >= _rounds.size():
		_finish_match()
		return
	_answered = false
	_remaining_seconds = float(ScenarioData.MATCH_SETTINGS["decision_time_seconds"])
	_timer_bar.max_value = _remaining_seconds
	_timer_bar.value = _remaining_seconds
	_timer_label.text = "%.1f s" % _remaining_seconds
	_progress_label.text = Localization.text("situation_count", _session.language) % [_round_index + 1, _rounds.size()]
	var team_has_ball := bool(_rounds[_round_index].get("team_has_ball", false))
	_question_label.text = Localization.text("your_team_has_ball" if team_has_ball else "other_team_has_ball", _session.language)
	_answer_row.visible = true
	_feedback_panel.visible = false
	_ball_marker.position = Vector3(-12.0 if team_has_ball else 12.0, 0.65, -2.0 if team_has_ball else 2.0)

func _answer(action: String) -> void:
	if _answered:
		return
	_answered = true
	var team_has_ball := bool(_rounds[_round_index].get("team_has_ball", false))
	var expected_action := "open" if team_has_ball else "close"
	var correct := action == expected_action
	if correct:
		_correct_count += 1
		_feedback_title.text = Localization.text("correct", _session.language)
		_feedback_title.add_theme_color_override("font_color", Color("#9bf0b1"))
	else:
		_feedback_title.text = Localization.text("too_late" if action.is_empty() else "try_again", _session.language)
		_feedback_title.add_theme_color_override("font_color", Color("#ffd66b"))
	var role_tip := ScenarioData.feedback_for(_session.position_id, _session.team_size, _session.language, team_has_ball)
	if correct:
		_feedback_text.text = role_tip
	else:
		var expected_label_key := "open_action" if expected_action == "open" else "close_action"
		var correction := Localization.text("correct_choice", _session.language) % Localization.text(expected_label_key, _session.language)
		_feedback_text.text = correction + "\n" + role_tip
	_answer_row.visible = false
	_feedback_panel.visible = true
	_continue_button.grab_focus()

func _advance_round() -> void:
	_round_index += 1
	_show_round()

func _finish_match() -> void:
	var total := _rounds.size()
	var accuracy := float(_correct_count) / maxf(float(total), 1.0)
	var stars := 3 if accuracy >= float(ScenarioData.MATCH_SETTINGS["three_star_accuracy"]) else 0
	match_finished.emit({"correct": _correct_count, "total": total, "accuracy": accuracy, "stars": stars})
