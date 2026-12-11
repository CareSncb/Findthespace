extends SceneTree
## Headless unit test runner.
## Usage (Git Bash, from the project folder):
##   "<Godot console exe>" --headless --path . -s res://tests/unit/run_unit_tests.gd
## Exit code 0 when every test passes, 1 otherwise.

const SUITES: Array[String] = [
	"res://tests/unit/data/test_game_catalog.gd",
	"res://tests/unit/match/test_spirit_gauge.gd",
	"res://tests/unit/match/test_technique_selector.gd",
	"res://tests/unit/match/test_avatar_stats.gd",
	"res://tests/unit/characters/test_player_character.gd",
	"res://tests/unit/presentation/test_match_director.gd",
	"res://tests/unit/presentation/test_vfx_library.gd",
	"res://tests/unit/presentation/test_technique_player.gd",
	"res://tests/unit/presentation/test_technique_sounds.gd",
	"res://tests/unit/presentation/test_match_technique_stage.gd",
	"res://tests/unit/tactics/test_scenarios.gd",
	"res://tests/unit/match/test_trophy_book.gd",
	"res://tests/unit/match/test_ball_path.gd",
	"res://tests/unit/match/test_web_rules.gd",
	"res://tests/unit/presentation/test_manga_ui.gd",
	"res://tests/unit/presentation/test_menu_controls.gd",
	"res://tests/unit/characters/test_kit_mesh.gd",
	"res://tests/unit/characters/test_face_painter.gd",
	"res://tests/unit/characters/test_hair_builder.gd",
	"res://tests/unit/characters/test_manga_rig.gd"
]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var passed := 0
	var failed := 0
	for path: String in SUITES:
		var script: GDScript = load(path)
		if script == null:
			printerr("LOAD FAILED ", path)
			failed += 1
			continue
		for method: Dictionary in script.get_script_method_list():
			var name := String(method.get("name", ""))
			if not name.begins_with("test_"):
				continue
			var suite: RefCounted = script.new()
			suite.set("tree", self)
			suite.call("before_each")
			await suite.call(name)
			suite.call("after_each")
			suite.call("free_owned")
			Engine.time_scale = 1.0
			var failures: Array = suite.get("failures")
			if failures.is_empty():
				passed += 1
				print("  ok   ", path.get_file().get_basename(), ".", name)
			else:
				failed += 1
				print("  FAIL ", path.get_file().get_basename(), ".", name)
				for message: Variant in failures:
					print("         - ", message)
	print("\n%d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
