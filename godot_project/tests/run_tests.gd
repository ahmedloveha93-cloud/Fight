extends SceneTree

## Headless / CLI test runner for the Phase 1 Godot 4.3 survival project.
## Run via:
##   godot --headless --path godot_project -s res://tests/run_tests.gd

const REPORT_TXT_PATH: String = "res://tests/reports/test_report.txt"
const REPORT_JSON_PATH: String = "res://tests/reports/test_report.json"
const MAX_TIMEOUT_SECONDS: float = 60.0

const TestPlayerConfigScript = preload("res://tests/unit/test_player_config.gd")
const TestCameraRigScript = preload("res://tests/unit/test_camera_rig.gd")
const TestTouchMultitouchScript = preload("res://tests/unit/test_touch_multitouch.gd")
const TestWorldSimulationScript = preload("res://tests/integration/test_world_simulation.gd")

const ANDROID_DEVICE_ONLY_CHECKS: Array[String] = [
	"Thermal throttling and sustained smoothness on Mali-G71 MP2 (Samsung Galaxy A7 2018)",
	"Real capacitive multitouch screen responsiveness, palm/edge behavior, and ergonomics",
	"Mobile GPU rendering correctness (Vulkan Mobile / Compatibility shaders, zero black screen)",
	"Battery consumption and 5-10 minute continuous play stability on physical Android hardware"
]

var _elapsed: float = 0.0
var _finished: bool = false


func _initialize() -> void:
	call_deferred("_run_suite_async")


func _process(delta: float) -> bool:
	_elapsed += delta
	if not _finished and _elapsed >= MAX_TIMEOUT_SECONDS:
		_finished = true
		var timeout_results: Array[Dictionary] = [
			{
				"name": "Test Runner Watchdog",
				"category": "runner",
				"status": "FAILED",
				"reason": "Test suite timed out after %.1f seconds." % MAX_TIMEOUT_SECONDS
			}
		]
		_write_reports(timeout_results, 1)
		printerr("[TEST_RUNNER] TIMEOUT after %.1f seconds." % MAX_TIMEOUT_SECONDS)
		quit(1)
		return true
	return false


func _run_suite_async() -> void:
	var results: Array[Dictionary] = []

	# 1. Code & Scene Integrity checks
	results.append_array(_check_core_project_resources())

	# 2. Unit Tests (pure GDScript logic & scene component configurations)
	results.append_array(TestPlayerConfigScript.run_all())
	results.append_array(TestCameraRigScript.run_all(root))
	results.append_array(TestTouchMultitouchScript.run_all(root))

	# 3. 3D Simulation Integration Tests
	results.append_array(await TestWorldSimulationScript.run_all(self))

	var failed_count: int = 0
	for item in results:
		if item.get("status", "") == "FAILED":
			failed_count += 1

	var exit_code: int = 1 if failed_count > 0 else 0
	_write_reports(results, exit_code)
	_print_console_summary(results, exit_code)

	_finished = true
	quit(exit_code)


func _check_core_project_resources() -> Array[Dictionary]:
	var checks: Array[Dictionary] = []
	var required_resources: Array[String] = [
		"res://scenes/debug/diagnostic_loader.tscn",
		"res://scenes/main/test_world.tscn",
		"res://scenes/player/player.tscn",
		"res://scenes/camera/third_person_camera.tscn",
		"res://scenes/ui/touch_controls.tscn",
		"res://scripts/player/player_controller.gd",
		"res://scripts/camera/third_person_camera.gd",
		"res://scripts/ui/touch_controls.gd",
		"res://scripts/ui/virtual_joystick.gd",
		"res://scripts/main/test_world.gd",
		"res://scripts/debug/diagnostic_loader.gd"
	]

	var missing: PackedStringArray = PackedStringArray()
	var unloadable: PackedStringArray = PackedStringArray()

	for path in required_resources:
		if not ResourceLoader.exists(path):
			missing.append(path)
		else:
			var res: Resource = ResourceLoader.load(path)
			if res == null:
				unloadable.append(path)

	if missing.is_empty() and unloadable.is_empty():
		checks.append({
			"name": "Core scenes and GDScript resources load cleanly",
			"category": "code_and_scenes",
			"status": "PASSED",
			"reason": ""
		})
	else:
		var reason_parts: PackedStringArray = PackedStringArray()
		if not missing.is_empty():
			reason_parts.append("Missing: " + ", ".join(missing))
		if not unloadable.is_empty():
			reason_parts.append("Failed to load: " + ", ".join(unloadable))
		checks.append({
			"name": "Core scenes and GDScript resources load cleanly",
			"category": "code_and_scenes",
			"status": "FAILED",
			"reason": " | ".join(reason_parts)
		})

	return checks


func _write_reports(results: Array[Dictionary], exit_code: int) -> void:
	var reports_dir_abs: String = ProjectSettings.globalize_path("res://tests/reports")
	DirAccess.make_dir_recursive_absolute(reports_dir_abs)

	var total_executed: int = results.size()
	var passed: int = 0
	var failed: int = 0
	var failures: Array[Dictionary] = []

	for r in results:
		if r.get("status", "") == "PASSED":
			passed += 1
		else:
			failed += 1
			failures.append(r)

	var unable_count: int = ANDROID_DEVICE_ONLY_CHECKS.size()
	var next_recommendation: String
	if failed > 0:
		next_recommendation = "Fix the failed test(s) listed below and re-run the test suite before exporting APK."
	else:
		next_recommendation = "All automated code, scene, and headless simulation checks passed. Next step: export APK and verify on a physical Android device."

	var lines: PackedStringArray = PackedStringArray()
	lines.append("================================================================")
	lines.append("GODOT 4.3 AUTOMATED TEST REPORT (HEADLESS / SIMULATION)")
	lines.append("================================================================")
	lines.append("Summary for Review:")
	lines.append("  - Executed Automated Tests : %d" % total_executed)
	lines.append("  - Passed                   : %d" % passed)
	lines.append("  - Failed                   : %d" % failed)
	lines.append("  - Not Runnable Here (Phone): %d" % unable_count)
	lines.append("  - Overall Automated Status : %s" % ("PASSED" if exit_code == 0 else "FAILED"))
	lines.append("  - Recommended Next Step    : " + next_recommendation)
	lines.append("")
	lines.append("----------------------------------------------------------------")
	lines.append("TIER SEPARATION (WHAT THIS RUN PROVES vs DOES NOT PROVE)")
	lines.append("----------------------------------------------------------------")
	lines.append("  [1] Code & Scene Integrity   : EXECUTED here (scripts & .tscn loading)")
	lines.append("  [2] Headless 3D Simulation   : EXECUTED here (physics, walk/run, collision, multitouch logic)")
	lines.append("  [3] Android APK Build/Sign   : EXECUTED separately in GitHub Actions export/apksigner steps")
	lines.append("  [4] Physical Android Device  : NOT RUNNABLE in CI/headless (requires real phone)")
	lines.append("")
	lines.append("----------------------------------------------------------------")
	lines.append("DETAILED AUTOMATED RESULTS")
	lines.append("----------------------------------------------------------------")
	for r in results:
		var line: String = "[%s] (%s) %s" % [
			str(r.get("status", "UNKNOWN")),
			str(r.get("category", "general")),
			str(r.get("name", "unnamed"))
		]
		lines.append(line)
		var reason: String = str(r.get("reason", ""))
		if not reason.is_empty():
			lines.append("         Reason: " + reason)

	lines.append("")
	lines.append("----------------------------------------------------------------")
	lines.append("CHECKS REQUIRING PHYSICAL ANDROID DEVICE (NOT RUN IN HEADLESS)")
	lines.append("----------------------------------------------------------------")
	for item in ANDROID_DEVICE_ONLY_CHECKS:
		lines.append("  [NOT_RUN_ON_CI] " + item)

	var txt_file := FileAccess.open(REPORT_TXT_PATH, FileAccess.WRITE)
	if txt_file != null:
		txt_file.store_string("\n".join(lines) + "\n")
		txt_file.close()

	var payload: Dictionary = {
		"overall_status": "PASSED" if exit_code == 0 else "FAILED",
		"exit_code": exit_code,
		"summary": {
			"total_executed": total_executed,
			"passed": passed,
			"failed": failed,
			"unable_to_run_in_ci": unable_count,
			"recommended_next_step": next_recommendation
		},
		"results": results,
		"android_device_only_checks": ANDROID_DEVICE_ONLY_CHECKS
	}
	var json_file := FileAccess.open(REPORT_JSON_PATH, FileAccess.WRITE)
	if json_file != null:
		json_file.store_string(JSON.stringify(payload, "\t") + "\n")
		json_file.close()


func _print_console_summary(results: Array[Dictionary], exit_code: int) -> void:
	print("=== GODOT AUTOMATED TEST SUITE ===")
	var passed: int = 0
	var failed: int = 0
	for r in results:
		var status: String = str(r.get("status", "UNKNOWN"))
		if status == "PASSED":
			passed += 1
		else:
			failed += 1
		print("[%s] (%s) %s" % [status, str(r.get("category", "")), str(r.get("name", ""))])
		var reason: String = str(r.get("reason", ""))
		if not reason.is_empty():
			print("  -> Reason: " + reason)
	print("Summary: executed=%d, passed=%d, failed=%d, android_only=%d, exit_code=%d" % [
		results.size(), passed, failed, ANDROID_DEVICE_ONLY_CHECKS.size(), exit_code
	])
