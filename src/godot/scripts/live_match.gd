extends Control
class_name LiveMatch

signal match_finished(report: Dictionary)

var _session: SessionData
var _rounds: Array[Dictionary] = []
var _round_index := 0
var _correct := 0
var _scenario_events: Array[Dictionary] = []
var _decision_started_ms := 0
var _first_move_ms := -1
var _consecutive_errors := 0
var _team_goals := 0
var _opponent_goals := 0
var _remaining := 0.0
var _phase_duration := 0.0
var _halftime_remaining := 0.0
## True when no decision is open (between phases, half-time, scenes).
var _answered := true
## The decision of the phase is open: touches move the child.
var _deciding := false
## The last place the child asked for this phase (Vector2.INF: none).
var _last_tap := Vector2.INF
## Scenes move the child themselves: no finger steering then.
var _child_scripted := false
## Who has the ball (null while it travels or after a kick-off reset).
var _ball_owner: PlayerCharacter = null
var _ball_flying := false
var _pass_done := false
## Web pace: mistakes give a little more time, fast good reads a little less.
var _pace := 1.0
## Wrong or late answers in a row (the yellow zone shows after two).
var _bad_run := 0
## How often each moment came up (web G.used).
var _used: Dictionary = {}
var _runs: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _finished := false
var _pitch: Dictionary = {}
var _move_target := Vector2(50.0, 100.0)
var _markers: Control
var _screen_fx: Control
var _progress: ProgressBar
var _round_label: Label
var _score_label: Label
var _prompt: Label
var _feedback_panel: PanelContainer
## Bottom of the screen: Spirit gauge above the feedback bubble; grows upward
## so a long tip never runs off the screen.
var _bottom_stack: VBoxContainer
var _feedback: Label
## The Spirit gauge: good placements fill it; a good placement with a full
## gauge becomes a special technique (MatchTechniqueStage).
var _spirit: SpiritGauge
var _stage: MatchTechniqueStage
var _spirit_bar: ProgressBar
var _spirit_label: Label
var _effects_overlay: Control
var _header: Control
var _technique_banner: Label
## Dribbles done this match (reported for the skill trophies).
var _skills_done: Array[String] = []
## Seconds left of the quick camera return after a technique cinematic.
var _camera_return := 0.0

func configure(session_data: SessionData) -> void:
	_session = session_data

func _ready() -> void:
	if _session == null:
		return
	_build_pitch()
	_build_interface()
	_build_spirit()
	_rng.randomize()
	set_process(true)
	_run_live()

func _build_pitch() -> void:
	var viewport := MangaPitch.create_view(self)
	_pitch = TacticalRules.build_pitch(viewport, _session, {})
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.06, 0.10, 0.10)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_markers = _MarkerOverlay.new()
	_markers.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_markers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_markers)
	_screen_fx = _ScreenFx.new()
	_screen_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_screen_fx)

func _build_interface() -> void:
	var header := VBoxContainer.new()
	header.anchor_left = 0.0
	header.anchor_top = 0.0
	header.anchor_right = 1.0
	header.anchor_bottom = 0.0
	header.offset_left = 20.0
	header.offset_top = 38.0
	header.offset_right = -20.0
	header.offset_bottom = 255.0
	header.add_theme_constant_override("separation", 7)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(header)
	_header = header
	var position: Dictionary = ScenarioData.position_for(_session.team_size, _session.position_id)
	var position_name := String(position.get(_session.language, position.get("fr", "")))
	header.add_child(MatchAudio.create_match_header(
		Localization.text("mode_live", _session.language),
		"%s  ·  %s  ·  %d" % [_session.player_name, position_name, _session.team_size]
	))
	_round_label = Label.new()
	_round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_round_label.add_theme_font_size_override("font_size", 17)
	header.add_child(_round_label)
	_score_label = Label.new()
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score_label.add_theme_font_size_override("font_size", 19)
	_score_label.add_theme_color_override("font_color", Color("#ffffff"))
	header.add_child(_score_label)
	_prompt = Label.new()
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt.add_theme_font_size_override("font_size", 16)
	header.add_child(_prompt)
	_progress = ProgressBar.new()
	_progress.custom_minimum_size.y = 16
	_progress.show_percentage = false
	header.add_child(_progress)
	var instruction := Label.new()
	instruction.text = Localization.text("live_instruction", _session.language)
	instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	instruction.add_theme_font_size_override("font_size", 14)
	instruction.add_theme_color_override("font_color", Color("#e9f2ff"))
	header.add_child(instruction)

	_bottom_stack = VBoxContainer.new()
	_bottom_stack.anchor_left = 0.04
	_bottom_stack.anchor_top = 1.0
	_bottom_stack.anchor_right = 0.96
	_bottom_stack.anchor_bottom = 1.0
	_bottom_stack.offset_top = -76.0
	_bottom_stack.offset_bottom = -18.0
	_bottom_stack.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bottom_stack.alignment = BoxContainer.ALIGNMENT_END
	_bottom_stack.add_theme_constant_override("separation", 10)
	_bottom_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bottom_stack)
	# Manga speech bubble: paper, ink outline, hard shadow.
	_feedback_panel = PanelContainer.new()
	_feedback_panel.custom_minimum_size.y = 58.0
	var panel_style := MangaUi.panel_style(Color(MangaUi.PAPER, 0.96), 18, 3)
	panel_style.content_margin_top = 8.0
	panel_style.content_margin_bottom = 8.0
	_feedback_panel.add_theme_stylebox_override("panel", panel_style)
	_feedback_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_stack.add_child(_feedback_panel)
	_feedback = Label.new()
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback.add_theme_font_override("font", MangaUi.BODY_BOLD_FONT)
	_feedback.add_theme_font_size_override("font_size", 17)
	_feedback.add_theme_color_override("font_color", MangaUi.INK)
	_feedback_panel.add_child(_feedback)

func _build_spirit() -> void:
	_spirit = SpiritGauge.new(MangaPitch.catalog().tuning.get("spirit", {}))
	_effects_overlay = Control.new()
	_effects_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_effects_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_effects_overlay)
	_stage = MatchTechniqueStage.new()
	_stage.name = "TechniqueStage"
	add_child(_stage)
	_stage.setup(_pitch, _effects_overlay, _session.language)
	_stage.finished.connect(_on_technique_finished)
	# Name of the technique, shown where the HUD was while it plays.
	_technique_banner = Label.new()
	_technique_banner.anchor_right = 1.0
	_technique_banner.offset_top = 46.0
	_technique_banner.offset_bottom = 110.0
	_technique_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_technique_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_technique_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MangaUi.style_title(_technique_banner, 34)
	_technique_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_technique_banner.modulate.a = 0.0
	add_child(_technique_banner)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_stack.add_child(row)
	_bottom_stack.move_child(row, 0)
	_spirit_label = Label.new()
	MangaUi.style_title(_spirit_label, 18)
	row.add_child(_spirit_label)
	_spirit_bar = ProgressBar.new()
	_spirit_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spirit_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_spirit_bar.show_percentage = false
	_spirit_bar.max_value = 1.0
	_spirit_bar.custom_minimum_size.y = 18
	var back := MangaUi.panel_style(Color(0.04, 0.09, 0.15, 0.9), 8, 3)
	back.shadow_offset = Vector2(2.0, 3.0)
	back.content_margin_left = 3.0
	back.content_margin_right = 3.0
	back.content_margin_top = 3.0
	back.content_margin_bottom = 3.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#ff8a1f")
	fill.set_corner_radius_all(7)
	_spirit_bar.add_theme_stylebox_override("background", back)
	_spirit_bar.add_theme_stylebox_override("fill", fill)
	row.add_child(_spirit_bar)
	_spirit.changed.connect(func(_value: int) -> void: _refresh_spirit())
	_refresh_spirit()

## The rival's name for the score line ("LES VOLCANS").
func _rival_name() -> String:
	var away := _pitch.get("away") as TeamData
	return away.display_name(_session.language).to_upper() if away != null else "?"

func _refresh_spirit() -> void:
	if _spirit_bar == null:
		return
	var full := _spirit.is_full()
	_spirit_label.text = Localization.text("spirit_full" if full else "spirit", _session.language)
	var bar := create_tween()
	bar.tween_property(_spirit_bar, "value", _spirit.ratio(), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var fill := _spirit_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if fill != null:
		fill.bg_color = Color("#ffd23f") if full else Color("#ff8a1f")

func _process(delta: float) -> void:
	if is_instance_valid(_screen_fx):
		_screen_fx.set("moving", false)
	if _finished:
		return
	var staging := _stage != null and _stage.is_playing()
	# During a technique the cinematic has the screen: HUD and rings step aside.
	if _header != null:
		_header.modulate.a = move_toward(_header.modulate.a, 0.0 if staging else 1.0, delta * 5.0)
	if _markers != null:
		_markers.visible = not staging
	if _technique_banner != null:
		_technique_banner.modulate.a = move_toward(_technique_banner.modulate.a, 1.0 if staging else 0.0, delta * 5.0)
	if staging:
		# The technique owns the camera and the ball until it is over.
		_camera_return = 0.8
		return
	_camera_return = maxf(0.0, _camera_return - delta)
	_update_camera(delta)
	# The ball stays at the feet of whoever has it.
	if _ball_owner != null and is_instance_valid(_ball_owner) and not _ball_flying:
		_keep_ball_at_feet(0.0, _ball_node(), _ball_owner)
	if _deciding:
		_remaining = maxf(0.0, _remaining - delta)
		_progress.value = _remaining
	var player: Node3D = _pitch.get("player")
	if is_instance_valid(player) and not _child_scripted:
		var current := _player_field_position(player)
		var next := current.move_toward(_move_target, float(ScenarioData.MATCH_SETTINGS["live_player_speed"]) * delta)
		# The child's player slides around the others instead of walking through them.
		next = BallPath.push_out(next, _other_field_positions(player), float(ScenarioData.MATCH_SETTINGS.get("min_player_gap", 4.0)))
		var running := next.distance_to(current) > 0.05
		if is_instance_valid(_screen_fx):
			_screen_fx.set("moving", running and _deciding)
		# The manga player runs, turns and stops from its own motion (track_motion).
		player.position = TacticalRules.field_to_world(next, 0.0)

## Moments of the child's role for this format (all themes, as the web live match).
func _live_pool() -> Array[Dictionary]:
	var slot := ScenarioData.position_for(_session.team_size, _session.position_id)
	return ScenarioData.role_pool(_session.team_size, String(slot.get("role", "CM")))

## The whole live match, ported from the web game's runLive: one long match
## where every phase starts where the last one ended (the ball's new carrier
## and spot pick the next moment), with a half-time kick-off.
func _run_live() -> void:
	var slot := ScenarioData.position_for(_session.team_size, _session.position_id)
	var pool := _live_pool()
	var phases := int(ScenarioData.MATCH_SETTINGS["live_phase_count"])
	var half := phases / 2
	var first_ball := "open" if _rng.randf() < 0.5 else "close"
	var st := {"poss": first_ball, "target": Vector2(50.0, 76.0) if first_ball == "open" else Vector2(50.0, 62.0), "turn": false, "counter": false}
	_kickoff_reset()
	for k in range(phases):
		if k == half:
			_answered = true
			MatchAudio.play_whistle()
			_prompt.text = Localization.text("live_half_time", _session.language)
			_show_toast(Localization.text("live_half_time", _session.language), "close")
			_halftime_remaining = 1.1
			await _wait(1.1)
			if not is_inside_tree():
				return
			_halftime_remaining = 0.0
			_kickoff_reset()
			var second := "close" if first_ball == "open" else "open"
			st = {"poss": second, "target": Vector2(50.0, 76.0) if second == "open" else Vector2(50.0, 62.0), "turn": false, "counter": false}
			MatchAudio.play_whistle()
		_round_index = k
		var pick := WebRules.pick_live(pool, slot, String(st["poss"]), st["target"], _used, _rng)
		if pick.is_empty():
			break
		st = await _flow_phase(pick, st)
		if st.is_empty() or not is_inside_tree():
			return
	MatchAudio.play_whistle()
	_finish_match()

## One phase (web flowPhase): both teams flow into the moment's shape, the
## ball goes to its carrier, and the child has the decision time to run to
## the right place. Returns the next phase's possession (web `st`).
func _flow_phase(pick: Dictionary, st: Dictionary) -> Dictionary:
	_answered = false
	_child_scripted = false
	var phases := int(ScenarioData.MATCH_SETTINGS["live_phase_count"])
	var blend := float(_round_index) / maxf(float(phases - 1), 1.0)
	var total := lerpf(float(ScenarioData.MATCH_SETTINGS["live_time_start"]), float(ScenarioData.MATCH_SETTINGS["live_time_end"]), blend) * clampf(_pace, 0.85, 1.25)
	var c := WebRules.compose(pick["sit"], _session.team_size, _session.position_id, _rng, 1 if bool(pick["flip"]) else 0)
	_support_the_ball(c)
	var scenario := ScenarioData.from_composition(pick["sit"], c)
	if _round_index < _rounds.size():
		_rounds[_round_index] = scenario
	else:
		_rounds.append(scenario)
	_pitch["scenario"] = scenario
	var us: Array = _pitch.get("team_players", [])
	var them: Array = _pitch.get("opponents", [])
	var me: Node3D = _pitch.get("player")
	# Everyone except the child flows into the new shape at running speed.
	for i in range(us.size()):
		if us[i] != me:
			_run_to(us[i], c["us"][i], 0.38, 1.5)
	for i in range(them.size()):
		_run_to(them[i], c["them"][i], 0.38, 1.5)
	var is_open := bool(c["is_open"])
	var carrier := (us if is_open else them)[int(c["carrier"])] as PlayerCharacter
	var carrier_spot: Vector2 = c["us" if is_open else "them"][int(c["carrier"])]
	# After two mistakes in a row a yellow zone shows roughly where to go.
	var hint := _bad_run >= int(ScenarioData.MATCH_SETTINGS["hint_after_errors"])
	scenario.erase("hint")
	if hint:
		var r := WebRules.radius(_session.team_size).x
		var ideal: Vector2 = c["ideal"]
		scenario["hint"] = [clampf(ideal.x + (_rng.randf() - 0.5) * r * 0.9, 6.0, 94.0), clampf(ideal.y + (_rng.randf() - 0.5) * r * 0.9, 8.0, 134.0), r * 1.7]
	_pitch["hint_visible"] = hint
	_pitch["show_target"] = false
	_update_score_line()
	_prompt.text = Localization.text("your_team_has_ball" if is_open else "other_team_has_ball", _session.language)
	_show_toast(Localization.text("live_hint_zone" if hint else ("live_get_free" if is_open else "live_close_down"), _session.language), "plain")
	MatchAudio.play_call()
	_markers.queue_redraw()
	# The choice is open from now on, even while the ball is travelling.
	_phase_duration = total
	_remaining = total
	_progress.max_value = total
	_progress.value = total
	_decision_started_ms = Time.get_ticks_msec()
	_first_move_ms = -1
	_last_tap = Vector2.INF
	if is_instance_valid(me):
		_move_target = _player_field_position(me)
	_deciding = true
	_pass_done = false
	_ball_to_carrier(carrier, carrier_spot, is_open, total)
	_drift_towards_ball(carrier, total)
	while _remaining > 0.0:
		await get_tree().process_frame
		if not is_inside_tree():
			return {}
	_deciding = false
	_answered = true
	while not _pass_done:
		await get_tree().process_frame
		if not is_inside_tree():
			return {}
	var answer := {}
	var ms := (_first_move_ms - _decision_started_ms) if _first_move_ms >= 0 else int(total * 1000.0)
	if _last_tap != Vector2.INF:
		answer = {"kind": "tap", "point": _last_tap}
	else:
		# No touch: only standing really well counts, so waiting never wins.
		var here := _player_field_position(me) if is_instance_valid(me) else Vector2(50.0, 70.0)
		var judged := WebRules.judge(c, {"kind": "tap", "point": here})
		var near := here.distance_to(judged["best"])
		answer = {"kind": "tap", "point": here} if judged["res"] == "good" and near <= WebRules.radius(_session.team_size).x * 0.55 else {"kind": "late"}
	return await _flow_resolve(c, answer, ms, total, carrier, st)

## Team mates support the ball like a real team (web flowPhase): forwards go
## ahead of it, the back line moves up behind it, never onto a good spot.
func _support_the_ball(c: Dictionary) -> void:
	var slots: Array = ScenarioData.positions_for(_session.team_size)
	var by: float = c["ball"].y
	var goods: Array[Vector2] = [c["ideal"]]
	for alt: Dictionary in c["alts"]:
		goods.append(alt["p"])
	var us: Array = c["us"]
	for i in range(us.size()):
		if i == int(c["me_idx"]) or i == 0 or (bool(c["is_open"]) and i == int(c["carrier"])):
			continue
		var role := String(slots[i].get("role", ""))
		var o: Vector2 = us[i]
		var y := o.y
		if bool(c["is_open"]):
			if role == "ST":
				y = minf(y, maxf(16.0, by - 16.0))
			elif role == "W" or role == "CM":
				y = minf(y, maxf(22.0, by - 7.0))
			else:
				y = minf(y, maxf(40.0, by + 24.0))
		elif role == "ST":
			y = maxf(y, minf(by - 4.0, 70.0))
		elif role == "W" or role == "CM":
			y = maxf(y, minf(by + 6.0, 104.0))
		var q := Vector2(o.x, clampf(y, 10.0, 128.0))
		if is_equal_approx(q.y, o.y):
			continue
		var free := true
		for g in goods:
			if g.distance_to(q) < 14.0:
				free = false
		for j in range(us.size()):
			if j != i and (us[j] as Vector2).distance_to(q) < 9.0:
				free = false
		if free:
			us[i] = q

## The ball goes to the phase's carrier: a pass between team mates, or it
## rolls to him after a turnover; then he carries it on while the child
## decides (web flowPhase passP). Sets _pass_done when the ball is his.
func _ball_to_carrier(carrier: PlayerCharacter, spot: Vector2, is_open: bool, total: float) -> void:
	var start_ms := Time.get_ticks_msec()
	var previous := _ball_owner
	if previous == carrier:
		_run_to(carrier, spot, 0.3, 0.9)
	else:
		_run_to(carrier, spot, 0.26, 0.8)
		var far := _ball_field().distance_to(spot)
		if previous != null and _team_of(previous) == _team_of(carrier):
			await _kick(spot, clampf(far * 0.007, 0.3, 0.85))
		else:
			_ball_owner = null
			await _roll(spot, clampf(far * 0.01, 0.26, 0.8))
		if not is_inside_tree():
			return
		_set_owner(carrier)
		carrier.perform(PlayerCharacter.State.CONTROL, 0.0, "focused")
	_pass_done = true
	# The carrier keeps moving with the ball while the child decides.
	var left := total - float(Time.get_ticks_msec() - start_ms) / 1000.0
	if _deciding and left > 0.25 and carrier != _keeper(_team_of(carrier)):
		var here := _player_field_position(carrier)
		var walk := create_tween()
		_track(carrier, walk)
		walk.tween_property(carrier, "position", TacticalRules.field_to_world(Vector2(here.x, clampf(here.y + (-7.0 if is_open else 7.0), 8.0, 132.0)), 0.0), left)

## A moment into the phase, everyone not running edges towards the ball.
func _drift_towards_ball(carrier: PlayerCharacter, total: float) -> void:
	await _wait(0.7)
	if not _deciding or not is_inside_tree():
		return
	var left := maxf(0.3, _remaining)
	var ball := _ball_field()
	var index := 0
	for key in ["team_players", "opponents"]:
		for node: Variant in _pitch.get(key, []):
			index += 1
			var body := node as Node3D
			if body == carrier or body == _pitch.get("player") or body == _keeper(String(key)) or _is_running(body):
				continue
			var at := _player_field_position(body)
			var to := Vector2(clampf(at.x + (ball.x - at.x) * 0.06 + sin(index * 2.3) * 1.6, 5.0, 95.0), clampf(at.y + (ball.y - at.y) * 0.06 + cos(index * 1.7) * 1.6, 8.0, 132.0))
			var drift := create_tween()
			_track(body, drift)
			drift.tween_property(body, "position", TacticalRules.field_to_world(to, 0.0), left)

## What happens after the decision (web flowResolve): the score of the
## answer, then the ball moves on (pass, shot, goal, turnover, save) and the
## next phase's possession and ball spot are returned.
func _flow_resolve(c: Dictionary, answer: Dictionary, ms: int, total: float, carrier: PlayerCharacter, st: Dictionary) -> Dictionary:
	var judged := WebRules.judge(c, answer)
	var res := String(judged["res"])
	var is_open := bool(c["is_open"])
	var good := res == "good"
	var fast := float(ms) < total * 500.0
	var bad := res == "wrong" or res == "late"
	var me := _pitch.get("player") as PlayerCharacter
	var role := String(c["role"])
	_child_scripted = true
	# Pace: mistakes slow the next phases a little, fast good reads speed them up.
	_bad_run = _bad_run + 1 if bad else 0
	_pace = clampf(_pace * (1.12 if bad else (0.95 if good and fast else 1.0)), 0.8, 1.4)
	_scenario_events.append({"id": String(c["id"]), "state": String(c["state"]), "correct": good, "response_ms": ms if answer.get("kind") != "late" else -1})
	if good:
		_correct += 1
		_consecutive_errors = 0
		MatchAudio.play_correct()
	elif bad:
		_consecutive_errors += 1
		MatchAudio.play_miss()
	if res != "close":
		_spirit.register_decision(good, ms if answer.get("kind") != "late" else -1)
	var tip: Dictionary = judged["tip"]
	var tip_text := String(tip.get(_session.language, ""))
	if good:
		var cheer := Localization.text("live_good" if tip == c["tip"] else "live_also_good", _session.language)
		_show_toast(cheer + ("  " + Localization.text("live_quick_switch", _session.language) if bool(st.get("turn", false)) else ""), "good")
	elif res == "close":
		_show_toast(Localization.text("live_close", _session.language), "close")
	else:
		_show_toast((Localization.text("too_late", _session.language) + " " if res == "late" else "") + tip_text, "bad")
	_pitch["show_target"] = not good
	_markers.queue_redraw()
	if not good:
		MatchAudio.speak(tip_text, _session.language)
	_team_shift(c, carrier)
	var r := _rng.randf()
	var us: Array = _pitch.get("team_players", [])
	var them: Array = _pitch.get("opponents", [])
	var my_spot := _player_field_position(me)
	if is_open:
		if good:
			# Free: the child gets the ball. Near their goal it becomes a shot,
			# from deep the child's pass finds the striker.
			if r < (0.2 if role == "GK" else (0.5 if my_spot.y < 74.0 else 0.32)):
				var scored := await _flow_shot(true, fast)
				if not is_inside_tree():
					return {}
				_show_toast(Localization.text("live_goal_by" if scored else "live_assist_by", _session.language) % _session.player_name, "good")
				return {"poss": "close", "target": Vector2(50.0, 62.0), "turn": false, "counter": false}
			await _pass_to(me)
			if _rng.randf() < 0.22:
				var lost := await _mate_loses()
				if not is_inside_tree():
					return {}
				_show_toast(Localization.text("live_lost_close", _session.language), "bad")
				return {"poss": "close", "target": lost, "turn": true, "counter": false}
			var at := _player_field_position(me)
			return {"poss": "open", "target": Vector2(clampf(at.x, 10.0, 90.0), clampf(at.y - 16.0, 20.0, 130.0)), "turn": false, "counter": bool(st.get("counter", false))}
		# Not free: the team plays on without the child; sometimes the ball is lost.
		if _rng.randf() < (0.2 if res == "close" else 0.42):
			var cut := await _intercept(carrier, me)
			return {} if not is_inside_tree() else {"poss": "close", "target": cut, "turn": true, "counter": false}
		if _ball_field().y < 56.0 and _rng.randf() < 0.16:
			await _flow_shot(false, false)
			return {} if not is_inside_tree() else {"poss": "close", "target": Vector2(50.0, 62.0), "turn": false, "counter": false}
		var mate := _freest_mate()
		await _pass_to(mate)
		var mate_spot := _player_field_position(mate)
		return {} if not is_inside_tree() else {"poss": "open", "target": Vector2(clampf(mate_spot.x, 10.0, 90.0), clampf(mate_spot.y - 6.0, 20.0, 130.0)), "turn": false, "counter": false}
	if good:
		await _win_ball(me, fast and role != "GK")
		return {} if not is_inside_tree() else {"poss": "open", "target": _player_field_position(me), "turn": true, "counter": true}
	if res == "close":
		await _save_ball()
		_show_toast(Localization.text("live_saved_open", _session.language), "close")
		return {} if not is_inside_tree() else {"poss": "open", "target": _ball_field(), "turn": true, "counter": false}
	if _ball_field().y > 88.0 or r < 0.22:
		await _conceded(carrier)
		return {} if not is_inside_tree() else {"poss": "open", "target": Vector2(50.0, 76.0), "turn": false, "counter": false}
	# They keep playing: a pass forward, or the carrier runs at our goal.
	var carrier_spot := _player_field_position(carrier)
	var forward: PlayerCharacter = null
	for node: Variant in them:
		var other := node as PlayerCharacter
		if other == carrier or other == _keeper("opponents"):
			continue
		var y := _player_field_position(other).y
		if y > carrier_spot.y + 4.0 and (forward == null or y > _player_field_position(forward).y):
			forward = other
	if forward != null and _rng.randf() < 0.6:
		var fw := _player_field_position(forward)
		var to := Vector2(fw.x, clampf(fw.y + 8.0, 20.0, 106.0))
		_run_to(forward, to, 0.22, 0.52)
		await _kick(to, clampf(_ball_field().distance_to(to) * 0.006, 0.28, 0.7))
		if not is_inside_tree():
			return {}
		_set_owner(forward)
		return {"poss": "close", "target": to, "turn": false, "counter": false}
	var run_to := Vector2(clampf(50.0 + (carrier_spot.x - 50.0) * 0.7, 8.0, 92.0), clampf(carrier_spot.y + 18.0, 20.0, 104.0))
	await _run_to(carrier, run_to, 0.3, 0.7).finished
	return {} if not is_inside_tree() else {"poss": "close", "target": run_to, "turn": false, "counter": false}

## After the answer the team mates take their next shape (web teamShift).
func _team_shift(c: Dictionary, carrier: PlayerCharacter) -> void:
	var us: Array = _pitch.get("team_players", [])
	var ball := _ball_field()
	for i in range(us.size()):
		var mate := us[i] as Node3D
		if mate == carrier or mate == _pitch.get("player") or i == 0 or i == int(c["presser"]):
			continue
		var at := _player_field_position(mate)
		if bool(c["is_open"]):
			_run_to(mate, Vector2(clampf(50.0 + (at.x - 50.0) * 1.18, 5.0, 95.0), clampf(at.y - 5.0, 10.0, 128.0)), 0.6, 1.1)
		else:
			var cx := 50.0 + (ball.x - 50.0) * 0.3
			_run_to(mate, Vector2(cx + (at.x - cx) * 0.82, clampf(at.y + 4.0, 10.0, 128.0)), 0.6, 1.1)

## A pass to `target`, who controls it (web flowPassTo).
func _pass_to(target: PlayerCharacter) -> void:
	var spot := _player_field_position(target)
	var far := _ball_field().distance_to(spot)
	target.face_towards(_ball_node().global_position)
	await _kick(spot, clampf(far * 0.0065, 0.26, 0.7))
	if not is_inside_tree():
		return
	_set_owner(target)
	target.perform(PlayerCharacter.State.CONTROL, 0.0, "focused")

## A shot at their goal (web flowShot). `via_me`: the ball comes to the
## child first; from deep the child's pass finds the striker, who scores.
## A full Spirit gauge turns the child's own shot into a special technique.
## Returns whether the child scored.
func _flow_shot(via_me: bool, fast: bool) -> bool:
	var me := _pitch.get("player") as PlayerCharacter
	if via_me:
		await _pass_to(me)
		if not is_inside_tree():
			return false
	var shooter := me
	var scored := true
	if not via_me or _player_field_position(me).y > 64.0:
		scored = false
		shooter = _most_advanced_mate()
		var to := Vector2(clampf(_player_field_position(shooter).x, 28.0, 72.0), 30.0)
		_run_to(shooter, to, 0.3, 0.7)
		await _kick(to, clampf(_ball_field().distance_to(to) * 0.006, 0.38, 0.75))
		if not is_inside_tree():
			return false
		_set_owner(shooter)
	else:
		var at := _player_field_position(me)
		var to := Vector2(clampf(at.x + (50.0 - at.x) * 0.5, 12.0, 88.0), maxf(22.0, minf(at.y - 8.0, 34.0)))
		if _spirit.is_full() and not _stage.is_playing():
			var technique := MatchTechniqueStage.choose(MangaPitch.catalog(), me.data, String(ScenarioData.position_for(_session.team_size, _session.position_id).get("role", "")), _session.stars_earned, "open")
			if technique != null and _stage.play(technique, me):
				_spirit.consume()
				_technique_banner.text = "" if MatchTechniqueStage.shouts_its_name(technique) else "⚡ " + technique.display_name(_session.language).to_upper()
				var outcome: Array = await _stage.finished
				if not is_inside_tree():
					return false
				if bool(outcome[1]):
					await _goal(true, me)
					return true
				_set_owner(me)
		elif fast:
			_start_skill(me, String(ScenarioData.position_for(_session.team_size, _session.position_id).get("role", "")), true)
			await _wait(float(MangaPitch.settings().get("skill_seconds", 1.3)))
			if not is_inside_tree():
				return false
		await _run_to(me, to, 0.24, 0.65).finished
		if not is_inside_tree():
			return false
	if not via_me:
		_show_toast(Localization.text("live_goal_without_you", _session.language), "close")
	var aim := Vector2(50.0 + _rng.randf_range(-6.0, 6.0), -1.5)
	_keeper_dive("opponents", aim)
	await _kick(aim, 0.32, true)
	if not is_inside_tree():
		return false
	await _goal(true, shooter)
	return scored

## The team mate furthest forward gets the ball and loses it (web flowMateLoses).
func _mate_loses() -> Vector2:
	var mate := _most_advanced_mate()
	var at := _player_field_position(mate)
	var to := Vector2(clampf(at.x, 10.0, 90.0), clampf(at.y - 3.0, 18.0, 124.0))
	_run_to(mate, to, 0.22, 0.52)
	await _kick(to, clampf(_ball_field().distance_to(to) * 0.006, 0.3, 0.7))
	if not is_inside_tree():
		return to
	_set_owner(mate)
	var fight := Vector2(clampf(to.x + (50.0 - to.x) * 0.2, 8.0, 92.0), clampf(to.y - 7.0, 14.0, 124.0))
	var thief := _nearest_character("opponents", fight, _keeper("opponents"))
	_run_to(thief, fight + Vector2(1.0, -1.5), 0.42, 0.42)
	await _run_to(mate, fight + Vector2(0.0, 1.5), 0.44, 0.44).finished
	thief.perform(PlayerCharacter.State.TACKLE, 0.0, "fierce")
	_set_owner(thief)
	MatchAudio.play_miss()
	return _player_field_position(thief)

## The pass to the child is cut: an opponent steps into the line (web flowIntercept).
func _intercept(carrier: PlayerCharacter, me: PlayerCharacter) -> Vector2:
	var a := _player_field_position(carrier)
	var b := _player_field_position(me)
	var axis := b - a
	var length_squared := maxf(axis.length_squared(), 1.0)
	var thief: PlayerCharacter = null
	var best := INF
	var cut := (a + b) * 0.5
	for node: Variant in _pitch.get("opponents", []):
		var other := node as PlayerCharacter
		if other == _keeper("opponents"):
			continue
		var at := _player_field_position(other)
		var u := clampf((at - a).dot(axis) / length_squared, 0.3, 0.9)
		var on_line := a + axis * u
		if at.distance_to(on_line) < best:
			best = at.distance_to(on_line)
			thief = other
			cut = on_line
	_run_to(thief, cut, 0.38, 0.38)
	thief.perform(PlayerCharacter.State.TACKLE, 0.0, "fierce")
	await _kick(cut, clampf(_ball_field().distance_to(cut) * 0.006, 0.28, 0.62))
	if not is_inside_tree():
		return cut
	_set_owner(thief)
	me.perform(PlayerCharacter.State.DEJECTED, 0.0, "sad")
	return cut

## The child wins the ball (web flowWin, with sceneWin's dribble when fast).
func _win_ball(me: PlayerCharacter, dribble: bool) -> void:
	me.perform(PlayerCharacter.State.TACKLE, 0.0, "fierce")
	await _kick(_player_field_position(me), clampf(_ball_field().distance_to(_player_field_position(me)) * 0.006, 0.26, 0.62))
	if not is_inside_tree():
		return
	_set_owner(me)
	me.perform(PlayerCharacter.State.CONTROL, 0.0, "focused")
	if dribble:
		_start_skill(me, String(ScenarioData.position_for(_session.team_size, _session.position_id).get("role", "")), true)
		await _wait(float(MangaPitch.settings().get("skill_seconds", 1.3)))

## Nearly right: a team mate (or the keeper near goal) rescues the ball (web flowSave).
func _save_ball() -> void:
	var saver := _keeper("team_players")
	if _ball_field().y <= 88.0:
		var ball := _ball_field()
		var best := INF
		for node: Variant in _pitch.get("team_players", []):
			var mate := node as PlayerCharacter
			if mate == _pitch.get("player") or mate == _keeper("team_players"):
				continue
			if _player_field_position(mate).distance_to(ball) < best:
				best = _player_field_position(mate).distance_to(ball)
				saver = mate
	await _pass_to(saver)

## They run at our goal and score (web flowConceded).
func _conceded(carrier: PlayerCharacter) -> void:
	var at := _player_field_position(carrier)
	await _run_to(carrier, Vector2(50.0 + (at.x - 50.0) * 0.55, maxf(at.y, 108.0)), 0.26, 0.7).finished
	if not is_inside_tree():
		return
	var aim := Vector2(56.0, 141.5)
	_keeper_dive("team_players", aim)
	await _kick(aim, 0.32, true)
	if not is_inside_tree():
		return
	await _goal(false, carrier)

## A goal: score, crowd, both teams react, then the kick-off spot.
func _goal(ours: bool, scorer: PlayerCharacter) -> void:
	if ours:
		_team_goals += 1
	else:
		_opponent_goals += 1
	MatchAudio.play_goal()
	if is_instance_valid(_screen_fx):
		_screen_fx.call("trigger_impact", true)
	_animate_team_reactions(ours, null if ours else _pitch.get("player"))
	if ours and is_instance_valid(scorer):
		scorer.perform(PlayerCharacter.State.CELEBRATE, 0.0, "joy")
	_update_score_line(true)
	_prompt.text = Localization.text("live_goal_banner", _session.language)
	await _wait(0.9 if ours else 0.7)
	if is_inside_tree():
		_kickoff_reset()

## The keeper of `team_key` dives towards `aim` (a field point).
func _keeper_dive(team_key: String, aim: Vector2) -> void:
	var keeper := _keeper(team_key)
	if keeper == null:
		return
	var at := _player_field_position(keeper)
	var side := 1.0 if aim.x < 50.0 else -1.0
	_run_to(keeper, Vector2(50.0 + side * 9.0, at.y), 0.36, 0.36)
	keeper.perform(PlayerCharacter.State.SAVE, 0.0, "fierce")

## The ball back on the centre spot, nobody's (web kickoffReset).
func _kickoff_reset() -> void:
	_set_owner(null)
	var ball := _ball_node()
	if is_instance_valid(ball):
		ball.position = TacticalRules.field_to_world(Vector2(50.0, 70.0), MangaPitch.ball_radius())

## The owner of the ball kicks it to `target` (web kick): he turns, swings,
## and only then does the ball leave his foot. `power`: a shot.
func _kick(target: Vector2, seconds: float, power: bool = false) -> void:
	var kicker := _ball_owner
	var destination := TacticalRules.field_to_world(target, MangaPitch.ball_radius())
	if kicker != null:
		kicker.face_towards(destination)
		kicker.perform(PlayerCharacter.State.SHOT if power else PlayerCharacter.State.PASS, 0.0, "fierce" if power else "focused")
		await _wait(0.165 if power else 0.14)
		if not is_inside_tree():
			return
	await _roll(target, seconds)

## The ball travels to `target` on its own, over anyone in the way.
func _roll(target: Vector2, seconds: float) -> void:
	_set_owner(null)
	MatchAudio.play_ball()
	var ball := _ball_node()
	_ball_flying = true
	var flight := ball.create_tween()
	_fly_ball(flight, ball, Vector3.INF, TacticalRules.field_to_world(target, MangaPitch.ball_radius()), seconds)
	await flight.finished
	_ball_flying = false

## `node` runs to the field point (web runTo): the time follows the distance
## at the web run speed, between `min_s` and `max_s`. A new run replaces the
## last one. Returns the run's tween.
func _run_to(node: Node3D, point: Vector2, min_s: float, max_s: float) -> Tween:
	var to := Vector2(clampf(point.x, 3.0, 97.0), clampf(point.y, 2.0, 138.0))
	var seconds := clampf(_player_field_position(node).distance_to(to) / WebRules.tune("run_speed", 38.0) + 0.16, min_s, max_s)
	var run := create_tween()
	_track(node, run)
	run.tween_property(node, "position", TacticalRules.field_to_world(to, 0.0), seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return run

## Remember `tween` as the one moving `node`, stopping the previous one.
func _track(node: Node3D, tween: Tween) -> void:
	var previous: Variant = _runs.get(node)
	if previous is Tween and (previous as Tween).is_valid():
		(previous as Tween).kill()
	_runs[node] = tween

func _is_running(node: Node3D) -> bool:
	var run: Variant = _runs.get(node)
	return run is Tween and (run as Tween).is_valid() and (run as Tween).is_running()

## Wait `seconds` of match time (paused with the screen).
func _wait(seconds: float) -> void:
	var timer := create_tween()
	timer.tween_interval(maxf(seconds, 0.01))
	await timer.finished

func _set_owner(owner: PlayerCharacter) -> void:
	_ball_owner = owner
	_pitch["carrier"] = owner

func _ball_node() -> Node3D:
	return _pitch.get("ball") as Node3D

func _ball_field() -> Vector2:
	var ball := _ball_node()
	return TacticalRules.world_to_field(ball.position) if is_instance_valid(ball) else Vector2(50.0, 70.0)

func _team_of(node: Node3D) -> String:
	return "team_players" if (_pitch.get("team_players", []) as Array).has(node) else "opponents"

func _keeper(team_key: String) -> PlayerCharacter:
	var team: Array = _pitch.get(team_key, [])
	return team[0] as PlayerCharacter if not team.is_empty() else null

## The team mate furthest forward (not the child, not the keeper).
func _most_advanced_mate() -> PlayerCharacter:
	var best: PlayerCharacter = null
	for node: Variant in _pitch.get("team_players", []):
		var mate := node as PlayerCharacter
		if mate == _pitch.get("player") or mate == _keeper("team_players"):
			continue
		if best == null or _player_field_position(mate).y < _player_field_position(best).y:
			best = mate
	return best if best != null else _pitch.get("player") as PlayerCharacter

## The team mate with the most room around him (web freeMate).
func _freest_mate() -> PlayerCharacter:
	var best: PlayerCharacter = null
	var best_room := -1.0
	for node: Variant in _pitch.get("team_players", []):
		var mate := node as PlayerCharacter
		if mate == _pitch.get("player") or mate == _ball_owner or mate == _keeper("team_players"):
			continue
		var room := INF
		for other: Variant in _pitch.get("opponents", []):
			room = minf(room, _player_field_position(other as Node3D).distance_to(_player_field_position(mate)))
		if room > best_room:
			best_room = room
			best = mate
	return best if best != null else _keeper("team_players")

## A short message in the feedback panel (web liveToast). kind: good,
## close, bad or plain.
func _show_toast(text: String, kind: String) -> void:
	_feedback.text = text
	var colours := {"good": Color("#11683a"), "close": Color("#9a4a00"), "bad": Color("#b3261e"), "plain": MangaUi.INK}
	_feedback.add_theme_color_override("font_color", colours.get(kind, MangaUi.INK))

func _update_score_line(pop: bool = false) -> void:
	var phases := int(ScenarioData.MATCH_SETTINGS["live_phase_count"])
	var half := phases / 2
	var k := _round_index
	var step := 25.0 / float(half)
	var minute := roundi(1.0 + k * step) if k < half else roundi(26.0 + (k - half) * step)
	_round_label.text = "%d'  ·  %d / %d" % [minute, k + 1, phases]
	_score_label.text = Localization.text("live_score", _session.language) % [_team_goals, _rival_name(), _opponent_goals]
	if pop:
		_score_label.pivot_offset = _score_label.size * 0.5
		_score_label.scale = Vector2.ONE * 0.82
		var celebration := create_tween()
		celebration.tween_property(_score_label, "scale", Vector2.ONE * 1.12, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		celebration.tween_property(_score_label, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

## The tactical camera drifts a little with the child's player; after a
## technique cinematic it flies back quickly.
func _update_camera(delta: float) -> void:
	var camera: Camera3D = _pitch.get("camera")
	var player: Node3D = _pitch.get("player")
	if not is_instance_valid(camera) or not is_instance_valid(player):
		return
	var follow_target := Vector3(player.position.x * 0.10, 0.0, player.position.z * 0.10)
	var camera_home := Vector3(0.0, 62.0, 82.0) + follow_target
	var return_speed := 7.0 if _camera_return > 0.0 else 1.8
	camera.position = camera.position.lerp(camera_home, minf(delta * return_speed, 1.0))
	camera.look_at(follow_target, Vector3.UP)

func _input(event: InputEvent) -> void:
	if not _deciding:
		return
	var point := Vector2.ZERO
	var pressed := false
	if event is InputEventScreenTouch and event.pressed:
		point = event.position
		pressed = true
	elif event is InputEventScreenDrag:
		point = event.position
		pressed = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		point = event.position
		pressed = true
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		point = event.position
		pressed = true
	if not pressed or point.y < 265.0 or point.y > size.y - 90.0 or MatchAudio.is_over_header(self, point):
		return
	var field_position := TacticalRules.touch_to_field(point, size, _pitch)
	if bool(field_position.get("valid", false)):
		if _first_move_ms < 0:
			_first_move_ms = Time.get_ticks_msec()
		_move_target = field_position["point"]
		# The web game judges the place the child last asked for.
		_last_tap = _move_target
		get_viewport().set_input_as_handled()

func _on_technique_finished(_technique_id: String, goal: bool) -> void:
	var player := _pitch.get("player") as PlayerCharacter
	if not goal and is_instance_valid(player):
		player.perform(PlayerCharacter.State.CELEBRATE, 1.2, "joy")

func _animate_team_reactions(our_team_scored: bool, controlled_player: Node3D) -> int:
	var celebrating: Array = _pitch.get("team_players" if our_team_scored else "opponents", [])
	var reacting: Array = _pitch.get("opponents" if our_team_scored else "team_players", [])
	var animated := 0
	for index in range(celebrating.size()):
		var player := celebrating[index] as Node3D
		if not is_instance_valid(player) or player == controlled_player:
			continue
		if MangaPitch.react(player, PlayerCharacter.State.CELEBRATE) > 0.0:
			animated += 1
	for index in range(reacting.size()):
		var player := reacting[index] as Node3D
		if not is_instance_valid(player) or player == controlled_player:
			continue
		if MangaPitch.react(player, PlayerCharacter.State.DEJECTED) > 0.0:
			animated += 1
	return animated

## Nearest character of `team_key` ("team_players" or "opponents") to a field
## point, other than `skip`.
func _nearest_character(team_key: String, point: Vector2, skip: Node3D) -> PlayerCharacter:
	var best: PlayerCharacter = null
	var best_distance := INF
	for node: Variant in _pitch.get(team_key, []):
		var character := node as PlayerCharacter
		if not is_instance_valid(character) or character == skip or not character.visible:
			continue
		var distance := _player_field_position(character).distance_to(point)
		if distance < best_distance:
			best_distance = distance
			best = character
	return best

func _fly_ball(tween: Tween, ball: Node3D, from: Vector3, to: Vector3, seconds: float) -> void:
	var flight := {"start": from, "peak": 0.0}
	# Decided when this step of the tween begins: where the ball is (Vector3.INF
	# = wherever it is then) and how high it must go over the players in the way.
	tween.tween_callback(func() -> void:
		if flight["start"] == Vector3.INF:
			flight["start"] = ball.position
		flight["peak"] = _pass_height(flight["start"], to))
	tween.tween_method(func(progress: float) -> void: _apply_ball_flight(progress, ball, flight["start"], to, flight["peak"]), 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(ball, "rotation", ball.rotation + Vector3(TAU * 1.6, 0.0, TAU * 1.2), seconds)

func _start_skill(character: PlayerCharacter, role: String, fast: bool) -> void:
	if not is_instance_valid(character):
		return
	var skill_id := MatchTechniqueStage.pick_skill(role, fast, _skills_done)
	_skills_done.append(skill_id)
	var technique := MangaPitch.catalog().technique(skill_id)
	var seconds := float(MangaPitch.settings().get("skill_seconds", 1.3))
	character.perform(PlayerCharacter.State.TECHNIQUE, seconds, "focused", technique.animation if technique != null else "skill_" + skill_id)
	if _stage != null and technique != null:
		_stage.vfx.play("dust", {"target": character})
		_feedback.text = "⚡ %s\n%s" % [technique.display_name(_session.language), _feedback.text.get_slice("\n", 0)]

func _keep_ball_at_feet(_progress: float, ball: Node3D, character: PlayerCharacter) -> void:
	if is_instance_valid(ball) and is_instance_valid(character):
		ball.global_position = character.rig.anchor_position("ball_carry")

## Peak of a pass from `origin` to `destination`: a low arc, a high one for
## shots, and over the head of anyone standing on the line (BallPath).
func _pass_height(origin: Vector3, destination: Vector3) -> float:
	var base := 4.0 if destination.z < -35.0 or destination.z > 35.0 else 1.8
	var tuning := MangaPitch.settings()
	return BallPath.peak_height(origin, destination, _body_positions(), base,
		float(tuning.get("ball_clearance", 1.4)), float(tuning.get("body_height", 4.2)), float(tuning.get("max_ball_height", 9.0)))

## Feet of every visible player on the pitch, in world units.
func _body_positions() -> Array[Vector3]:
	var result: Array[Vector3] = []
	for key in ["team_players", "opponents"]:
		for node: Variant in _pitch.get(key, []):
			if node is Node3D and is_instance_valid(node) and (node as Node3D).visible:
				result.append((node as Node3D).position)
	return result

func _apply_ball_flight(progress: float, ball: Node3D, origin: Vector3, destination: Vector3, peak: float = 1.8) -> void:
	if not is_instance_valid(ball):
		return
	var position := origin.lerp(destination, progress)
	position.y += sin(progress * PI) * peak
	position.y = maxf(position.y, MangaPitch.ball_radius())
	ball.position = position

## Field positions of every player except `me`.
func _other_field_positions(me: Node3D) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for body in _body_positions():
		if not body.is_equal_approx(me.position):
			result.append(TacticalRules.world_to_field(body))
	return result

func _player_field_position(player: Node3D) -> Vector2:
	return TacticalRules.world_to_field(player.position)

func _finish_match() -> void:
	if _finished:
		return
	_finished = true
	var accuracy := float(_correct) / maxf(float(_rounds.size()), 1.0)
	_deciding = false
	_answered = true
	_prompt.text = Localization.text("live_full_time", _session.language)
	_feedback.text = Localization.text("live_result_score", _session.language) % [_team_goals, _opponent_goals]
	match_finished.emit({
		"correct": _correct,
		"total": _rounds.size(),
		"accuracy": accuracy,
		"stars": 3 if accuracy >= float(ScenarioData.MATCH_SETTINGS["three_star_accuracy"]) else 0,
		"team_goals": _team_goals,
		"opponent_goals": _opponent_goals,
		"scenario_events": _scenario_events,
		"techniques": _stage.played.duplicate() if _stage != null else [],
		"skills": _skills_done.duplicate()
	})

class _ScreenFx extends Control:
	var moving := false
	var flash_alpha := 0.0

	func _process(delta: float) -> void:
		if flash_alpha > 0.0:
			flash_alpha = maxf(0.0, flash_alpha - delta * 2.8)
			queue_redraw()
		elif moving:
			queue_redraw()

	func trigger_impact(goal: bool) -> void:
		flash_alpha = 0.42 if goal else 0.15
		queue_redraw()

	func _draw() -> void:
		if flash_alpha > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.84, 0.47, flash_alpha * 0.34), true)
		if not moving:
			return
		var tick := float(Time.get_ticks_msec()) * 0.42
		for index in range(9):
			var y := fposmod(tick + float(index) * 103.0, maxf(size.y, 1.0))
			var alpha := 0.08 + float(index % 3) * 0.025
			draw_line(Vector2(0.0, y), Vector2(30.0 + float(index % 4) * 7.0, y - 22.0), Color(0.90, 0.96, 1.0, alpha), 2.0, true)
			draw_line(Vector2(size.x, y + 34.0), Vector2(size.x - 26.0 - float(index % 4) * 7.0, y + 7.0), Color(0.90, 0.96, 1.0, alpha), 2.0, true)

class _MarkerOverlay extends Control:
	func _draw() -> void:
		if not is_instance_valid(get_parent()):
			return
		var mode := get_parent() as LiveMatch
		if mode == null or mode._round_index >= mode._rounds.size():
			return
		TacticalRules.draw_markers(self, mode._pitch, size, mode._rounds[mode._round_index], [], bool(mode._pitch.get("hint_visible", false)), bool(mode._pitch.get("show_target", false)), mode._session.team_size)
