extends Node

const MAIN_SCENE: PackedScene = preload("res://src/godot/scenes/main.tscn")

const SCENE_PATHS: Array[String] = [
	"res://src/godot/scenes/profile_setup.tscn",
	"res://src/godot/scenes/player_select.tscn",
	"res://src/godot/scenes/match_hub.tscn",
	"res://src/godot/scenes/training_hub.tscn",
	"res://src/godot/scenes/open_close_match.tscn",
	"res://src/godot/scenes/choose_position_match.tscn",
	"res://src/godot/scenes/true_match.tscn",
	"res://src/godot/scenes/live_match.tscn",
	"res://src/godot/scenes/theme_match.tscn",
	"res://src/godot/scenes/progress_dashboard.tscn",
	"res://src/godot/scenes/parent_dashboard.tscn",
	"res://src/godot/scenes/coach_series_hub.tscn"
]
const VIEWPORT_SIZES: Array[Vector2i] = [Vector2i(390, 844), Vector2i(430, 932), Vector2i(375, 667)]
const TEAM_SIZES: Array[int] = [5, 8, 11]
const LANGUAGES: Array[String] = ["fr", "nl"]

func _ready() -> void:
	call_deferred("_run_smoke")

func _run_smoke() -> void:
	var failures: Array[String] = []
	_check_progress_rules(failures)
	_check_position_summaries(failures)
	await _check_progress_detail_ui(failures)
	_check_reaction_tracking(failures)
	_check_daily_limits(failures)
	_check_coach_series(failures)
	_check_profile_deletion(failures)
	_check_coach_reports(failures)
	_check_safe_area(failures)
	_check_portrait_configuration(failures)
	_check_audio_assets(failures)
	await _check_app_startup(failures)
	await _check_coach_editor(failures)
	var session := SessionData.new()
	session.player_name = "Test"
	session.team_size = 5
	session.position_id = "gk"
	var loaded_count := 0
	var live_actions_checked := false
	var parent_access_checked := false
	var daily_limit_ui_checked := false
	var progress_filter_checked := false
	var kit_lock_checked := false
	var training_banner_checked := false
	var hub_layout_checked := false
	var open_close_layout_checked := false
	for language in LANGUAGES:
		session.language = language
		for viewport_size in VIEWPORT_SIZES:
			get_tree().root.size = viewport_size
			for team_size in TEAM_SIZES:
				session.team_size = team_size
				for scene_path in SCENE_PATHS:
					var packed := load(scene_path) as PackedScene
					if packed == null:
						failures.append("Impossible de charger " + scene_path)
						continue
					var screen := packed.instantiate() as Control
					if screen == null:
						failures.append("La scène n'est pas un écran Control : " + scene_path)
						continue
					if screen is ProfileSetup:
						screen.configure(session, true)
					elif screen is ThemeMatch:
						screen.configure(session, "daily")
					else:
						screen.call("configure", session)
					if screen is MatchHub and not daily_limit_ui_checked:
						session.daily_match_limit = 3
						session.daily_match_date = Time.get_date_string_from_system()
						session.daily_matches_played = 3
					get_tree().root.add_child(screen)
					if screen is ProfileSetup and not kit_lock_checked:
						if not screen._kit_picker.is_item_disabled(1):
							failures.append("Le maillot à 3 étoiles n’est pas verrouillé au départ.")
						if not ProfileSetup.is_kit_unlocked(1, 3):
							failures.append("Le seuil de déblocage du second maillot est incorrect.")
						kit_lock_checked = true
					if screen is TrainingHub and not training_banner_checked:
						var training_banner := screen.find_child("TrainingRunBanner", true, false) as TextureRect
						if training_banner == null or training_banner.texture == null:
							failures.append("L’illustration tactique originale n’est pas intégrée au hub d’entraînement.")
						training_banner_checked = true
					if screen is MatchHub and not hub_layout_checked:
						# Each way to play is a card whose one-line description wraps,
						# and the child picks format and position on the menu itself.
						var mode_card := screen.find_child("Mode_open_close", true, false) as Button
						var descriptions_wrap := mode_card != null and mode_card.custom_minimum_size.y >= 88.0
						if mode_card != null:
							for label: Label in mode_card.find_children("*", "Label", true, false):
								if label.text == Localization.text("match_instructions", session.language):
									descriptions_wrap = descriptions_wrap and label.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART
						var position_pitch := screen.find_child("PositionPitch", true, false) as PositionPitch
						var format_chips := screen.find_child("FormatChips", true, false) as ChoiceChips
						var picker_ok := position_pitch != null and format_chips != null and format_chips.get_child_count() == 3 and position_pitch.find_children("Position_*", "Button", false, false).size() == ScenarioData.positions_for(session.team_size).size()
						for mode_key: String in ["open_close", "choose_place", "true_match", "live", "training"]:
							if screen.find_child("Mode_" + mode_key, true, false) == null:
								picker_ok = false
						if not descriptions_wrap or not picker_ok:
							failures.append("Le titre ou les boutons du hub ne s’adaptent pas au texte portrait.")
						hub_layout_checked = true
					if screen is OpenCloseMatch and not open_close_layout_checked:
						var match_header := screen.find_child("MatchHeader", true, false) as VBoxContainer
						var top_row := match_header.get_child(0) as HBoxContainer if match_header != null and match_header.get_child_count() > 0 else null
						var quick_controls := top_row.get_child(2) as HBoxContainer if top_row != null and top_row.get_child_count() > 2 else null
						if top_row == null or top_row.get_node_or_null("QuitMatch") == null or quick_controls == null or quick_controls.get_child_count() != 3 or screen._question_label.autowrap_mode != TextServer.AUTOWRAP_WORD_SMART or screen._answer_row.get_child_count() != 2:
							failures.append("L’exercice ouvrir/fermer ne conserve pas ses titres, commandes audio et réponses dans une présentation portrait.")
						open_close_layout_checked = true
					if screen is ProgressDashboard and not progress_filter_checked:
						session.match_history = [
							{"mode": "open_close", "team_size": 5, "correct": 1, "total": 2, "reaction_ms_total": 1000, "reaction_count": 1},
							{"mode": "live", "team_size": 11, "correct": 2, "total": 2, "reaction_ms_total": 3000, "reaction_count": 1}
						]
						screen._history_mode = "live"
						screen._history_format = 11
						screen._refresh_history()
						var active_rows := 0
						var selected_row: Label
						for row: Node in screen._history_rows.get_children():
							if not row.is_queued_for_deletion():
								active_rows += 1
								selected_row = row as Label
						var trend: Array[float] = []
						if screen._history_chart != null:
							trend = screen._history_chart.values()
						if not screen._history_summary.text.begins_with("1 séance") or not screen._history_summary.text.contains("3.0 s") or active_rows != 1 or selected_row == null or not selected_row.text.contains("Gardien") or not selected_row.text.contains("11 v 11") or trend.size() != 1 or not is_equal_approx(trend[0], 100.0):
							failures.append("Les filtres d’historique par mode et format ne fonctionnent pas.")
						session.match_history.clear()
						progress_filter_checked = true
					if screen is MatchHub and not daily_limit_ui_checked:
						await get_tree().process_frame
						var limited_card := screen.find_child("Mode_open_close", true, false) as Button
						if limited_card == null or not limited_card.disabled:
							failures.append("Le hub laisse démarrer un match alors que le quota est atteint.")
						session.daily_match_limit = 0
						daily_limit_ui_checked = true
					if screen is LiveMatch and not live_actions_checked:
						var match_header := screen.find_child("MatchHeader", true, false) as VBoxContainer
						var top_row := match_header.get_child(0) as HBoxContainer if match_header != null and match_header.get_child_count() > 0 else null
						var quick_controls := top_row.get_child(2) as HBoxContainer if top_row != null and top_row.get_child_count() > 2 else null
						if top_row == null or top_row.get_child_count() != 3 or top_row.get_node_or_null("QuitMatch") == null or quick_controls == null or quick_controls.get_child_count() != 3 or match_header.get_child_count() != 2 or not (match_header.get_child(1) is Label):
							failures.append("L’en-tête du match direct ne réserve pas de rangée lisible à ses commandes audio et au prénom.")
						var player: Node3D = screen._pitch.get("player")
						screen._animate_phase_action("good", "open", {"target": [42.0, 38.0]}, false, player)
						screen._animate_phase_action("good", "open", {"target": [50.0, 32.0]}, true, player)
						if screen._animate_team_reactions(true, player) < 2 or screen._animate_team_reactions(false, player) < 2:
							failures.append("Un but ne déclenche pas les célébrations et réactions des deux équipes.")
						live_actions_checked = true
					if screen is ParentDashboard and not parent_access_checked:
						var dots := screen._gate.find_child("PinDots", true, false) as Label
						for key: String in ["1", "2", "3", "4"]:
							screen._on_pin_key(key, dots)
						if screen._gate.is_queued_for_deletion():
							failures.append("Un code parental erroné a ouvert l’espace parent.")
						for key: String in ["0", "0", "0", "0"]:
							screen._on_pin_key(key, dots)
						await get_tree().process_frame
						await get_tree().process_frame
						if screen.find_children("*", "ScrollContainer", true, false).is_empty():
							failures.append("Le code parental valide n’ouvre pas le tableau de bord.")
						parent_access_checked = true
					await get_tree().process_frame
					await get_tree().process_frame
					if not is_instance_valid(screen) or screen.is_queued_for_deletion():
						failures.append("L'écran s'est fermé pendant son initialisation : " + scene_path)
					else:
						loaded_count += 1
					screen.free()
					await get_tree().process_frame
	_check_coach_match(failures)
	if failures.is_empty():
		print("OK : %d chargements, 12 écrans × 3 formats × 3 tailles portrait × 2 langues." % loaded_count)
		await _quit_cleanly(0)
	else:
		for failure in failures:
			push_error(failure)
		await _quit_cleanly(1)

func _quit_cleanly(exit_code: int) -> void:
	var audio := get_node_or_null("/root/MatchAudio")
	if audio != null:
		audio.stop_all()
	await get_tree().create_timer(0.25).timeout
	get_tree().quit(exit_code)

func _check_coach_series(failures: Array[String]) -> void:
	for team_size: int in TEAM_SIZES:
		var series := CoachSeriesData.create_series("Test coach", team_size, String(ScenarioData.positions_for(team_size)[0].get("id", "gk")))
		series["questions"].append(CoachSeriesData.default_question(team_size))
		var imported := CoachSeriesData.import_code(CoachSeriesData.export_code(series))
		if imported.is_empty():
			failures.append("L’aller-retour import/export coach échoue au format %d." % team_size)
			continue
		var scenarios := CoachSeriesData.to_scenarios(imported)
		if scenarios.size() != 1 or scenarios[0].get("players_us", []).size() != team_size:
			failures.append("La conversion d’une série coach échoue au format %d." % team_size)
	if not CoachSeriesData.import_code("coach=!!!").is_empty():
		failures.append("L’import coach accepte un code mal formé.")
	var invalid_point_series := CoachSeriesData.create_series("Donnée invalide", 5, "gk")
	var invalid_question := CoachSeriesData.default_question(5)
	invalid_question["u"][0] = ["not-a-number", 50]
	invalid_point_series["questions"].append(invalid_question)
	if not CoachSeriesData.import_code(CoachSeriesData.export_code(invalid_point_series)).is_empty():
		failures.append("L’import coach accepte une coordonnée non numérique.")
	var persistence_source := SessionData.new()
	var saved_series := CoachSeriesData.create_series("Sauvegarde", 5, "gk")
	saved_series["questions"].append(CoachSeriesData.default_question(5))
	persistence_source.coach_series = [saved_series]
	var persistence_target := SessionData.new()
	persistence_target._apply_profile_data(persistence_source._profile_data())
	if persistence_target.coach_series.size() != 1:
		failures.append("Les séries coach ne sont pas incluses dans les données de profil.")
	persistence_source.active_profile_id = "test"
	persistence_source.player_name = "Test"
	persistence_source.stars_earned = 12
	var backup := persistence_source.create_backup_code()
	persistence_target.active_profile_id = "test"
	persistence_target.player_name = "Test"
	persistence_target.stars_earned = 0
	if not persistence_target.restore_backup_code(backup) or persistence_target.stars_earned != 12:
		failures.append("La sauvegarde/restauration d’un profil valide échoue.")
	if persistence_target.restore_backup_code("code-invalide"):
		failures.append("La restauration accepte un code malformé.")
	persistence_target.daily_match_limit = 5
	persistence_target.reset_progress()
	if persistence_target.matches_played != 0 or persistence_target.daily_match_limit != 5:
		failures.append("La remise à zéro modifie mal la progression ou le réglage de limite parentale.")

func _check_coach_match(failures: Array[String]) -> void:
	var session := SessionData.new()
	session.language = "fr"
	session.team_size = 11
	session.position_id = "gk"
	var series := CoachSeriesData.create_series("Série 5v5", 5, "gk")
	series["questions"].append(CoachSeriesData.default_question(5))
	var match_screen := load("res://src/godot/scenes/true_match.tscn").instantiate() as TrueMatch
	match_screen.configure_coach_series(session, series)
	get_tree().root.add_child(match_screen)
	await get_tree().process_frame
	await get_tree().process_frame
	if match_screen._rounds.size() != 1 or match_screen._pitch.get("team_players", []).size() != 5:
		failures.append("Une série 5v5 importée ne s’initialise pas correctement sur un profil 11v11.")
	var crowd := match_screen._pitch["world"].find_child("StadiumCrowd", true, false) as MultiMeshInstance3D
	if crowd == null or crowd.multimesh.instance_count < 150:
		failures.append("La tribune ne contient pas la foule 3D mutualisée attendue.")
	if match_screen._pitch["world"].find_child("StadiumScoreboard", true, false) == null:
		failures.append("L’écran de stade détaillé manque dans le terrain tactique.")
	match_screen.free()
	await get_tree().process_frame

func _check_safe_area(failures: Array[String]) -> void:
	var insets := ScreenSafeArea.insets_for(Rect2(0.0, 48.0, 390.0, 772.0), Rect2(0.0, 0.0, 390.0, 844.0))
	if not is_equal_approx(float(insets["top"]), 48.0) or not is_equal_approx(float(insets["bottom"]), 24.0):
		failures.append("Le calcul des marges sûres iPhone est incorrect.")

func _check_portrait_configuration(failures: Array[String]) -> void:
	if int(ProjectSettings.get_setting("display/window/handheld/orientation", 0)) != 1:
		failures.append("Le projet Godot n’est pas configuré en portrait.")
	if int(ProjectSettings.get_setting("display/window/size/viewport_width", 0)) != 390 or int(ProjectSettings.get_setting("display/window/size/viewport_height", 0)) != 844:
		failures.append("La résolution de conception n’est pas le format portrait 390×844.")
	var export_config := ConfigFile.new()
	if export_config.load("res://export_presets.cfg") != OK:
		failures.append("Le preset iOS ne peut pas être lu pour vérifier son orientation.")
		return
	var plist_content := String(export_config.get_value("preset.0.options", "application/additional_plist_content", ""))
	var device_family := int(export_config.get_value("preset.0.options", "application/targeted_device_family", -1))
	if device_family != 0 or not plist_content.contains("UISupportedInterfaceOrientations~iphone") or not plist_content.contains("UIInterfaceOrientationPortrait") or plist_content.contains("UIInterfaceOrientationLandscape"):
		failures.append("Le preset d’export iOS ne verrouille pas le plist sur le portrait iPhone.")
	var exclude_filter := String(export_config.get_value("preset.0", "exclude_filter", ""))
	for excluded_folder in ["docs/*", "production/*", "prototypes/*", "tests/*", "tools/*"]:
		if not exclude_filter.contains(excluded_folder):
			failures.append("Le dossier %s (captures, outils, tests) n'est pas exclu du paquet iOS." % excluded_folder)

func _check_audio_assets(failures: Array[String]) -> void:
	var audio := get_node_or_null("/root/MatchAudio")
	if audio == null:
		failures.append("Le gestionnaire audio global n’est pas chargé.")
		return
	var menu_music := audio.get("_hub_music_stream") as AudioStreamWAV
	var match_music := audio.get("_match_music_stream") as AudioStreamWAV
	if menu_music == null or match_music == null or menu_music.data.is_empty() or match_music.data.is_empty() or menu_music.data == match_music.data:
		failures.append("Les deux boucles musicales originales ne sont pas construites ou sont identiques.")
		return
	if menu_music.loop_mode != AudioStreamWAV.LOOP_FORWARD or match_music.loop_mode != AudioStreamWAV.LOOP_FORWARD or menu_music.get_length() < 3.9 or match_music.get_length() < 3.9:
		failures.append("Les boucles de musique n’ont pas une durée ou un réglage de répétition correct.")
	for stream_name: String in ["_success_stream", "_miss_stream", "_tap_stream", "_ball_stream", "_goal_stream", "_whistle_stream", "_call_stream"]:
		var stream := audio.get(stream_name) as AudioStreamWAV
		if stream == null or stream.data.is_empty():
			failures.append("L’effet audio %s est absent." % stream_name)

func _check_app_startup(failures: Array[String]) -> void:
	var app := MAIN_SCENE.instantiate() as Control
	if app == null:
		failures.append("La scène principale ne s’instancie pas.")
		return
	get_tree().root.size = Vector2i(390, 844)
	get_tree().root.add_child(app)
	for _frame in range(4):
		await get_tree().process_frame
	if not is_instance_valid(app.get("_current_screen")):
		failures.append("Le lancement ne présente pas d’écran d’accueil ou de sélection de profil.")
	var session: SessionData = app.get("_session")
	session.profiles = [{"id": "smoke-existing", "player_name": "Test", "language": "fr", "team_size": 5, "position_id": "gk"}]
	app.call("_on_profile_deleted")
	await get_tree().process_frame
	await get_tree().process_frame
	if not (app.get("_current_screen") is PlayerSelect):
		failures.append("Après une suppression, l’application ne revient pas à la sélection des profils restants.")
	session.profiles.clear()
	app.call("_on_profile_deleted")
	await get_tree().process_frame
	await get_tree().process_frame
	if not (app.get("_current_screen") is ProfileSetup):
		failures.append("Après la suppression du dernier profil, l’application ne revient pas à la création d’un profil.")
	app.free()
	await get_tree().process_frame

func _check_profile_deletion(failures: Array[String]) -> void:
	var session := SessionData.new()
	session.player_name = "Smoke Delete"
	session.active_profile_id = "smoke-delete-%d" % Time.get_ticks_usec()
	session.profiles = [session._profile_data()]
	var store_path := ProjectSettings.globalize_path("res://.godot/find_the_space_smoke_delete_%d.json" % Time.get_ticks_usec())
	if not session.delete_active_profile(store_path):
		failures.append("La suppression du profil ne met pas à jour le magasin local.")
		return
	var file := FileAccess.open(store_path, FileAccess.READ)
	if file == null:
		failures.append("Le test de suppression ne peut pas relire son magasin isolé.")
	else:
		var parsed: Variant = JSON.parse_string(file.get_as_text())
		file.close()
		if not (parsed is Dictionary) or not parsed.get("profiles", []).is_empty() or not String(parsed.get("active_profile_id", "")).is_empty():
			failures.append("La suppression n’efface pas le profil et l’identifiant actif du magasin.")
	if FileAccess.file_exists(store_path):
		DirAccess.remove_absolute(store_path)

func _check_coach_reports(failures: Array[String]) -> void:
	var session := SessionData.new()
	session.player_name = "Jules"
	session.matches_played = 3
	session.decisions_correct = 7
	session.decisions_total = 10
	session.reaction_ms_total = 3000
	session.reaction_count = 3
	session.match_history = [
		{"team_size": 11, "position_id": "st", "correct": 4, "total": 6},
		{"team_size": 11, "position_id": "st", "correct": 5, "total": 6}
	]
	var dashboard := load("res://src/godot/scenes/parent_dashboard.tscn").instantiate() as ParentDashboard
	dashboard.configure(session)
	get_tree().root.add_child(dashboard)
	for language in LANGUAGES:
		session.language = language
		var report := dashboard._build_coach_report()
		var expected_position := "Attaquant" if language == "fr" else "Spits"
		if not report.contains(Localization.text("parent_report_positions", language)) or not report.contains(expected_position) or not report.contains("75%") or not report.contains("1.0 s"):
			failures.append("Le rapport coach ne contient pas les données de poste, précision et réaction en %s." % language)
	dashboard.free()
	await get_tree().process_frame

func _check_coach_editor(failures: Array[String]) -> void:
	var session := SessionData.new()
	session.language = "fr"
	session.team_size = 5
	session.position_id = "gk"
	var editor := load("res://src/godot/scenes/coach_series_hub.tscn").instantiate() as CoachSeriesHub
	editor.configure(session)
	get_tree().root.add_child(editor)
	await get_tree().process_frame
	await get_tree().process_frame
	var field: Control = editor._field
	var initial_player: Array = editor._draft["u"][0].duplicate()
	field.call("_apply_touch", Vector2(field.size.x * 0.30, field.size.y * 0.60))
	if editor._draft["u"][0] == initial_player:
		failures.append("Le toucher ne déplace pas un joueur dans l’éditeur coach.")
	editor._placing_target = true
	editor._refresh_field()
	field.call("_apply_touch", field.size * 0.5)
	if editor._draft["k"][0] == [50, 50]:
		failures.append("Le toucher ne déplace pas la cible pédagogique coach.")
	editor._add_question()
	if session.coach_series.size() != 1 or session.coach_series[0]["questions"].size() != 1:
		failures.append("L’éditeur coach ne sauvegarde pas une situation créée.")
	editor.free()
	await get_tree().process_frame

func _check_progress_rules(failures: Array[String]) -> void:
	var cases: Array[Dictionary] = [
		{"accuracy": 0.19, "stars": 0},
		{"accuracy": 0.20, "stars": 1},
		{"accuracy": 0.44, "stars": 1},
		{"accuracy": 0.45, "stars": 2},
		{"accuracy": 0.69, "stars": 2},
		{"accuracy": 0.70, "stars": 3},
		{"accuracy": 1.0, "stars": 3}
	]
	for test_case: Dictionary in cases:
		var actual := ScenarioData.stars_for_accuracy(float(test_case["accuracy"]))
		if actual != int(test_case["stars"]):
			failures.append("Seuil d’étoiles incorrect à %s : %d au lieu de %d" % [test_case["accuracy"], actual, test_case["stars"]])
	var session := SessionData.new()
	session.record_training("press2:8:cm", {"correct": 5, "total": 6})
	session.record_training("press2:8:cm", {"correct": 3, "total": 6})
	if ProgressDashboard.training_best_for(session.training_best, "press2", 8, "cm") != 5:
		failures.append("Le carnet n’affiche pas le meilleur score d’entraînement enregistré par format et poste.")
	var runs := ProgressDashboard.training_runs_for(session.training_history, "press2", 8, "cm")
	var trend := ProgressDashboard.summarize_training_runs(runs)
	if runs.size() != 2 or int(trend.get("last_correct", -1)) != 3 or int(trend.get("last_total", -1)) != 6 or int(trend.get("change_points", 0)) != -33:
		failures.append("L’historique d’entraînement ne conserve pas le dernier score et sa tendance depuis la première séance.")
	session.training_best["back"] = 4
	if ProgressDashboard.training_best_for(session.training_best, "back", 8, "cm") != 4:
		failures.append("Le carnet ne reprend pas un ancien score d’entraînement sauvegardé sans clé de contexte.")
	var restored := SessionData.new()
	restored._apply_profile_data(session._profile_data())
	if ProgressDashboard.training_best_for(restored.training_best, "press2", 8, "cm") != 5:
		failures.append("Le score d’entraînement contextualisé ne survit pas à la sauvegarde du profil.")
	var restored_runs := ProgressDashboard.training_runs_for(restored.training_history, "press2", 8, "cm")
	if restored_runs.size() != 2 or int(ProgressDashboard.summarize_training_runs(restored_runs).get("change_points", 0)) != -33:
		failures.append("La progression par exercice ne survit pas à la sérialisation du profil.")
	restored.reset_progress()
	if not restored.training_history.is_empty():
		failures.append("La remise à zéro conserve les anciennes tendances d’entraînement.")

func _check_reaction_tracking(failures: Array[String]) -> void:
	var session := SessionData.new()
	session.record_match({"correct": 1, "total": 2, "stars": 1, "scenario_events": [
		{"id": "open-1", "state": "open", "correct": true, "response_ms": 800},
		{"id": "open-2", "state": "close", "correct": false, "response_ms": 1200},
		{"id": "open-3", "state": "close", "correct": false, "response_ms": -1}
	]}, "true_match")
	if session.reaction_ms_total != 2000 or session.reaction_count != 2:
		failures.append("Les temps de décision valides ne sont pas agrégés correctement.")
	var stored := session._profile_data()
	var restored := SessionData.new()
	restored._apply_profile_data(stored)
	if restored.reaction_ms_total != 2000 or restored.reaction_count != 2:
		failures.append("Les statistiques de temps de décision ne survivent pas à la sérialisation du profil.")
	if restored.match_history.size() != 1 or int(restored.match_history[0].get("reaction_count", 0)) != 2 or int(restored.match_history[0].get("open_correct", 0)) != 1 or int(restored.match_history[0].get("open_total", 0)) != 1 or int(restored.match_history[0].get("close_total", 0)) != 2:
		failures.append("L’historique d’une séance ne conserve pas les temps de décision et les choix ouvrir/fermer.")
	var long_saved_history: Array[Dictionary] = []
	for index in range(SessionData.MATCH_HISTORY_LIMIT + 5):
		long_saved_history.append({"date": str(index), "mode": "open_close", "correct": 1, "total": 2})
	var long_history_profile := SessionData.new()
	long_history_profile._apply_profile_data({"player_name": "Test", "match_history": long_saved_history})
	if long_history_profile.match_history.size() != SessionData.MATCH_HISTORY_LIMIT or String(long_history_profile.match_history[0].get("date", "")) != "5":
		failures.append("La migration native tronque l’historique avant le plafond de 80 séances du jeu historique.")
	var recorded_history_profile := SessionData.new()
	for index in range(SessionData.MATCH_HISTORY_LIMIT + 5):
		recorded_history_profile.record_match({"correct": 1, "total": 2, "team_goals": index}, "open_close")
	if recorded_history_profile.match_history.size() != SessionData.MATCH_HISTORY_LIMIT or int(recorded_history_profile.match_history[0].get("goals", -1)) != 5:
		failures.append("La session native ne conserve pas les 80 résultats les plus récents pendant une partie.")
	restored.reset_progress()
	if restored.reaction_ms_total != 0 or restored.reaction_count != 0:
		failures.append("La remise à zéro conserve les anciennes statistiques de décision.")

func _check_position_summaries(failures: Array[String]) -> void:
	var history: Array[Dictionary] = [
		{"team_size": 11, "position_id": "st", "correct": 4, "total": 6},
		{"team_size": 5, "position_id": "gk", "correct": 3, "total": 4},
		{"team_size": 11, "position_id": "st", "correct": 5, "total": 6}
	]
	var summaries := ProgressDashboard.summarize_positions(history)
	if summaries.size() != 2 or int(summaries[0].get("team_size", 0)) != 11 or String(summaries[0].get("position_id", "")) != "st" or int(summaries[0].get("correct", 0)) != 9 or int(summaries[0].get("total", 0)) != 12 or int(summaries[0].get("matches", 0)) != 2:
		failures.append("Les résultats du carnet ne s’agrègent pas par format et par poste.")
	var mode_history: Array[Dictionary] = [
		{"mode": "open_close", "team_size": 5, "position_id": "gk", "correct": 3, "total": 4, "open_correct": 2, "open_total": 2, "close_correct": 1, "close_total": 2},
		{"mode": "coach:series-a", "team_size": 5, "position_id": "gk", "correct": 2, "total": 3},
		{"mode": "coach:series-b", "team_size": 5, "position_id": "gk", "correct": 3, "total": 3},
		{"mode": "live", "team_size": 5, "position_id": "gk", "correct": 3, "total": 4, "goals": 2, "conceded": 1},
		{"mode": "live", "team_size": 5, "position_id": "gk", "correct": 2, "total": 4, "goals": 0, "conceded": 1}
	]
	var mode_summaries := ProgressDashboard.summarize_modes(mode_history)
	var coach_summary: Dictionary = {}
	var open_close_summary: Dictionary = {}
	var live_summary: Dictionary = {}
	for summary: Dictionary in mode_summaries:
		match String(summary.get("mode", "")):
			"coach": coach_summary = summary
			"open_close": open_close_summary = summary
			"live": live_summary = summary
	if mode_summaries.size() != 3 or int(coach_summary.get("matches", 0)) != 2 or int(coach_summary.get("correct", 0)) != 5 or int(coach_summary.get("wins", 0)) != 2:
		failures.append("Les statistiques historiques par niveau/mode n’agrègent pas les séries et résultats correctement.")
	if int(open_close_summary.get("open_correct", 0)) != 2 or int(open_close_summary.get("open_total", 0)) != 2 or int(open_close_summary.get("close_correct", 0)) != 1 or int(open_close_summary.get("close_total", 0)) != 2:
		failures.append("Le carnet ne restitue pas les statistiques séparées des choix ouvrir et fermer.")
	if int(open_close_summary.get("wins", 0)) != 1 or int(open_close_summary.get("draws", 0)) != 0 or int(open_close_summary.get("losses", 0)) != 0:
		failures.append("Le bilan par décisions ne reprend pas les règles victoire/nul/défaite du jeu historique.")
	if int(live_summary.get("wins", 0)) != 1 or int(live_summary.get("draws", 0)) != 0 or int(live_summary.get("losses", 0)) != 1:
		failures.append("Le bilan victoires/défaites du match en direct est incorrect.")
	var series := ProgressDashboard.accuracy_series(history)
	if series.size() != 3 or not is_equal_approx(series[0], 100.0 * 4.0 / 6.0) or not is_equal_approx(series[2], 100.0 * 5.0 / 6.0):
		failures.append("La courbe du carnet ne conserve pas les taux de réussite chronologiques.")
	var long_history: Array[Dictionary] = []
	for index in range(9):
		long_history.append({"correct": index, "total": 10})
	var recent_series := ProgressDashboard.accuracy_series(long_history)
	if recent_series.size() != 8 or not is_equal_approx(recent_series[0], 10.0) or not is_equal_approx(recent_series[7], 80.0):
		failures.append("La courbe ne limite pas son affichage aux huit séances les plus récentes.")
	var empty_attempt: Array[Dictionary] = [{"correct": 0, "total": 0}]
	var empty_series := ProgressDashboard.accuracy_series(empty_attempt)
	if empty_series.size() != 1 or not is_equal_approx(empty_series[0], 0.0):
		failures.append("La courbe ne gère pas les séances qui ne contiennent aucune décision.")
	if OpenCloseMatch.question_font_size_for_height(667.0) != 24 or OpenCloseMatch.question_font_size_for_height(932.0) != 30:
		failures.append("Le titre de possession ne s’adapte pas aux hauteurs portrait courtes et longues.")

func _check_progress_detail_ui(failures: Array[String]) -> void:
	var session := SessionData.new()
	session.language = "fr"
	session.player_name = "Test"
	session.team_size = 5
	session.position_id = "gk"
	session.match_history = [
		{"mode": "open_close", "team_size": 5, "position_id": "gk", "correct": 3, "total": 4, "open_correct": 2, "open_total": 2, "close_correct": 1, "close_total": 2},
		{"mode": "live", "team_size": 5, "position_id": "gk", "correct": 3, "total": 4, "goals": 2, "conceded": 1}
	]
	session.training_history = {"press2:5:gk": [{"correct": 2, "total": 6}, {"correct": 4, "total": 6}]}
	var screen := ProgressDashboard.new()
	screen.configure(session)
	get_tree().root.add_child(screen)
	await get_tree().process_frame
	var trends := screen.find_child("TrainingTrendCard", true, false) as Control
	var modes := screen.find_child("ModeSummaryTitle", true, false) as Label
	var coach_mode_name := screen._mode_name("coach")
	var progress_bars := trends.find_children("*", "ProgressBar", true, false) if trends != null else []
	var outcomes_found := 0
	var split_found := false
	for label: Label in screen.find_children("*", "Label", true, false):
		if label.text.begins_with("Victoires "):
			outcomes_found += 1
		if label.text.begins_with("Ouvrir 2/2"):
			split_found = true
	if trends == null or progress_bars.size() != 6 or modes == null or coach_mode_name != "Série coach" or outcomes_found != 2 or not split_found:
		failures.append("Le carnet n’affiche pas les six courbes d’exercice et les résultats tactiques détaillés.")
	screen.queue_free()
	await get_tree().process_frame

func _check_daily_limits(failures: Array[String]) -> void:
	var session := SessionData.new()
	session.daily_match_limit = 3
	session.daily_match_date = Time.get_date_string_from_system()
	session.daily_matches_played = 3
	if session.can_start_session():
		failures.append("La limite quotidienne n’a pas bloqué la 4e séance.")
	session.daily_match_date = "2000-01-01"
	if not session.can_start_session():
		failures.append("Le compteur quotidien n’a pas repris à zéro le jour suivant.")
	session.record_match({"correct": 2, "total": 4, "stars": 1}, "open_close")
	if session.matches_played_today() != 1:
		failures.append("Le compteur quotidien n’a pas enregistré une nouvelle séance.")
	if session.decisions_total != 4:
		failures.append("Le total des décisions n’a pas été conservé.")
