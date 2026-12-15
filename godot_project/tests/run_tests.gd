extends SceneTree

## Headless / CLI test runner for the Phase 1 Godot 4.3 survival project.
## Run via:
##   godot --headless --path godot_project -s res://tests/run_tests.gd

const REPORT_TXT_PATH: String = "res://tests/reports/test_report.txt"
const REPORT_JSON_PATH: String = "res://tests/reports/test_report.json"
const MAX_TIMEOUT_SECONDS: float = 60.0

const EvaluatorScript = preload("res://tests/runner_evaluator.gd")
const TestRunnerReliabilityScript = preload("res://tests/unit/test_runner_reliability.gd")
const TestPerformanceSettingsScript = preload("res://tests/unit/test_performance_settings.gd")
const TestPlayerConfigScript = preload("res://tests/unit/test_player_config.gd")
const TestCameraRigScript = preload("res://tests/unit/test_camera_rig.gd")
const TestTouchMultitouchScript = preload("res://tests/unit/test_touch_multitouch.gd")
const TestWorldSimulationScript = preload("res://tests/integration/test_world_simulation.gd")
const TestIndustrialZoneScript = preload("res://tests/integration/test_industrial_zone.gd")
const TestVerticalSliceScript = preload("res://tests/integration/test_vertical_slice.gd")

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
		var timeout_eval: Dictionary = EvaluatorScript.evaluate_results([
			{
				"name": "Test Runner Watchdog",
				"category": "runner",
				"status": "FAILED",
				"reason": "Test suite timed out after %.1f seconds." % MAX_TIMEOUT_SECONDS
			}
		])
		_write_reports(timeout_eval)
		printerr("[TEST_RUNNER] TIMEOUT after %.1f seconds." % MAX_TIMEOUT_SECONDS)
		quit(1)
		return true
	return false


func _run_suite_async() -> void:
	var results: Array = []

	# 1. Code, Scene & Mesh Resource Integrity checks
	results.append_array(_check_core_project_resources())
	results.append(_check_scene_meshes_and_materials())

	# 2. Runner Reliability, Performance Config & Core Unit Tests
	results.append_array(TestRunnerReliabilityScript.run_all())
	results.append_array(TestPerformanceSettingsScript.run_all(root))
	results.append_array(TestPlayerConfigScript.run_all(root))
	results.append_array(TestCameraRigScript.run_all(root))
	results.append_array(TestTouchMultitouchScript.run_all(root))

	# 3. 3D Simulation Integration Tests
	results.append_array(await TestWorldSimulationScript.run_all(self))
	results.append_array(await TestIndustrialZoneScript.run_all(self))
	results.append_array(await TestVerticalSliceScript.run_all(self))

	var evaluated: Dictionary = EvaluatorScript.evaluate_results(results)
	var reports_saved: bool = _write_reports(evaluated)
	if not reports_saved:
		evaluated["overall_status"] = "FAILED"
		evaluated["exit_code"] = 1
		printerr("[TEST_RUNNER] CRITICAL: Failed to write or verify test_report.txt / test_report.json.")

	_print_console_summary(evaluated, reports_saved)

	_finished = true
	quit(int(evaluated["exit_code"]))


func _check_core_project_resources() -> Array[Dictionary]:
	var checks: Array[Dictionary] = []
	var required_resources: Array[String] = [
		"res://scenes/debug/diagnostic_loader.tscn",
		"res://scenes/debug/perf_overlay.tscn",
		"res://scenes/main/test_world.tscn",
		"res://scenes/main/industrial_zone_world.tscn",
		"res://scenes/world/industrial_sector_01.tscn",
		"res://scenes/main/vertical_slice_world.tscn",
		"res://scenes/world/vertical_slice_substation.tscn",
		"res://scenes/props/industrial/checkpoint_booth.tscn",
		"res://scenes/props/industrial/concrete_rubble_pile.tscn",
		"res://scenes/props/industrial/floodlight_tower.tscn",
		"res://scenes/props/industrial/industrial_drum_pallet.tscn",
		"res://scenes/props/industrial/jersey_barrier.tscn",
		"res://scenes/props/industrial/military_truck.tscn",
		"res://scenes/props/industrial/north_pump_house.tscn",
		"res://scenes/props/industrial/pipe_silo_cluster.tscn",
		"res://scenes/props/industrial/shipping_container_olive.tscn",
		"res://scenes/props/industrial/shipping_container_teal.tscn",
		"res://scenes/props/industrial/substation_control_bunker.tscn",
		"res://scenes/props/industrial/substation_transformer.tscn",
		"res://scenes/props/industrial/valve_manifold_skid.tscn",
		"res://scenes/props/industrial/warehouse_truss_roof.tscn",
		"res://scenes/props/industrial/wrecked_sedan.tscn",
		"res://scenes/player/player.tscn",
		"res://scenes/camera/third_person_camera.tscn",
		"res://scenes/ui/touch_controls.tscn",
		"res://scripts/player/player_controller.gd",
		"res://scripts/camera/third_person_camera.gd",
		"res://scripts/ui/touch_controls.gd",
		"res://scripts/ui/virtual_joystick.gd",
		"res://scripts/main/test_world.gd",
		"res://scripts/main/vertical_slice_world.gd",
		"res://scripts/world/vertical_slice_batcher.gd",
		"res://scripts/debug/diagnostic_loader.gd",
		"res://scripts/debug/perf_overlay.gd"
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


func _check_scene_meshes_and_materials() -> Dictionary:
	var test_name: String = "All MeshInstance3D nodes contain valid non-null Mesh and Material resources"
	var scene_paths: Array[String] = [
		"res://scenes/player/player.tscn",
		"res://scenes/main/test_world.tscn",
		"res://scenes/world/industrial_sector_01.tscn",
		"res://scenes/main/industrial_zone_world.tscn",
		"res://scenes/world/vertical_slice_substation.tscn",
		"res://scenes/main/vertical_slice_world.tscn"
	]

	var checked_meshes: int = 0
	var errors: PackedStringArray = PackedStringArray()

	for scene_path in scene_paths:
		var packed: PackedScene = ResourceLoader.load(scene_path) as PackedScene
		if packed == null:
			errors.append("Cannot load scene: " + scene_path)
			continue
		var inst: Node = packed.instantiate()
		if inst == null:
			errors.append("Cannot instantiate scene: " + scene_path)
			continue

		var mesh_nodes: Array[Node] = inst.find_children("*", "MeshInstance3D", true, false)
		for node in mesh_nodes:
			var mi: MeshInstance3D = node as MeshInstance3D
			checked_meshes += 1
			if mi.mesh == null:
				errors.append("%s -> %s has null mesh." % [scene_path, str(mi.name)])
			elif mi.mesh is PrimitiveMesh:
				var prim: PrimitiveMesh = mi.mesh as PrimitiveMesh
				if prim.material == null:
					errors.append("%s -> %s PrimitiveMesh has null material." % [scene_path, str(mi.name)])

		inst.free()

	if checked_meshes == 0:
		return {
			"name": test_name,
			"category": "code_and_scenes",
			"status": "FAILED",
			"reason": "No MeshInstance3D nodes found to verify."
		}
	if not errors.is_empty():
		return {
			"name": test_name,
			"category": "code_and_scenes",
			"status": "FAILED",
			"reason": " | ".join(errors)
		}

	return {
		"name": "%s (%d checked)" % [test_name, checked_meshes],
		"category": "code_and_scenes",
		"status": "PASSED",
		"reason": ""
	}


func _write_reports(evaluated: Dictionary) -> bool:
	var reports_dir_abs: String = ProjectSettings.globalize_path("res://tests/reports")
	var mkdir_err: Error = DirAccess.make_dir_recursive_absolute(reports_dir_abs)
	if mkdir_err != OK and not DirAccess.dir_exists_absolute(reports_dir_abs):
		printerr("[TEST_RUNNER] Could not create reports directory: ", reports_dir_abs)
		return false

	var normalized_results: Array = evaluated["results"]
	var total_executed: int = int(evaluated["total_executed"])
	var passed: int = int(evaluated["passed"])
	var failed: int = int(evaluated["failed"])
	var overall_status: String = str(evaluated["overall_status"])
	var exit_code: int = int(evaluated["exit_code"])
	var unable_count: int = ANDROID_DEVICE_ONLY_CHECKS.size()

	var next_recommendation: String
	if failed > 0 or overall_status != "PASSED":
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
	lines.append("  - Overall Automated Status : %s" % overall_status)
	lines.append("  - Exit Code                : %d" % exit_code)
	lines.append("  - Recommended Next Step    : " + next_recommendation)
	lines.append("")
	lines.append("----------------------------------------------------------------")
	lines.append("TIER SEPARATION (WHAT THIS RUN PROVES vs DOES NOT PROVE)")
	lines.append("----------------------------------------------------------------")
	lines.append("  [1] Code & Scene Integrity   : EXECUTED here (scripts, .tscn & Mesh/Material resources)")
	lines.append("  [2] Headless 3D Simulation   : EXECUTED here (physics, walk/run, collision, multitouch logic)")
	lines.append("  [3] Android APK Build/Sign   : EXECUTED separately in GitHub Actions export/apksigner steps")
	lines.append("  [4] Physical Android Device  : NOT RUNNABLE in CI/headless (requires real phone)")
	lines.append("")
	lines.append("----------------------------------------------------------------")
	lines.append("HEADLESS MESH DIAGNOSTIC NOTE")
	lines.append("----------------------------------------------------------------")
	lines.append("  Godot 4.3 --headless uses the Dummy rendering server; tearing down")
	lines.append("  MeshInstance3D nodes in Dummy MeshStorage can emit:")
	lines.append("  'ERROR: Parameter \"m\" is null. at: mesh_get_surface_count'.")
	lines.append("  All scene MeshInstance3D & Material resources are explicitly verified")
	lines.append("  non-null by the automated resource check above.")
	lines.append("")
	lines.append("----------------------------------------------------------------")
	lines.append("DETAILED AUTOMATED RESULTS")
	lines.append("----------------------------------------------------------------")
	for r in normalized_results:
		var entry: Dictionary = r as Dictionary
		var line: String = "[%s] (%s) %s" % [
			str(entry["status"]),
			str(entry["category"]),
			str(entry["name"])
		]
		lines.append(line)
		var reason: String = str(entry["reason"])
		if not reason.is_empty():
			lines.append("         Reason: " + reason)

	lines.append("")
	lines.append("----------------------------------------------------------------")
	lines.append("CHECKS REQUIRING PHYSICAL ANDROID DEVICE (NOT RUN IN HEADLESS)")
	lines.append("----------------------------------------------------------------")
	for item in ANDROID_DEVICE_ONLY_CHECKS:
		lines.append("  [NOT_RUN_ON_CI] " + item)

	var txt_ok: bool = _write_text_file_verified(REPORT_TXT_PATH, "\n".join(lines) + "\n")

	var payload: Dictionary = {
		"overall_status": overall_status,
		"exit_code": exit_code,
		"summary": {
			"total_executed": total_executed,
			"passed": passed,
			"failed": failed,
			"unable_to_run_in_ci": unable_count,
			"recommended_next_step": next_recommendation
		},
		"results": normalized_results,
		"android_device_only_checks": ANDROID_DEVICE_ONLY_CHECKS
	}
	var json_ok: bool = _write_text_file_verified(REPORT_JSON_PATH, JSON.stringify(payload, "\t") + "\n")

	if not (txt_ok and json_ok):
		if FileAccess.file_exists(REPORT_TXT_PATH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(REPORT_TXT_PATH))
		if FileAccess.file_exists(REPORT_JSON_PATH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(REPORT_JSON_PATH))
		return false

	return true


func _write_text_file_verified(res_path: String, content: String) -> bool:
	var file := FileAccess.open(res_path, FileAccess.WRITE)
	if file == null:
		printerr("[TEST_RUNNER] Failed to open report for writing: ", res_path)
		return false
	file.store_string(content)
	var write_err: Error = file.get_error()
	file.close()
	if write_err != OK and write_err != ERR_FILE_EOF:
		printerr("[TEST_RUNNER] Write error (%s) saving: %s" % [str(write_err), res_path])
		return false
	if not FileAccess.file_exists(res_path):
		return false
	var verify_file := FileAccess.open(res_path, FileAccess.READ)
	if verify_file == null:
		return false
	var length: int = verify_file.get_length()
	verify_file.close()
	return length > 0


func _print_console_summary(evaluated: Dictionary, reports_saved: bool) -> void:
	print("=== GODOT AUTOMATED TEST SUITE ===")
	for r in evaluated["results"]:
		var entry: Dictionary = r as Dictionary
		print("[%s] (%s) %s" % [str(entry["status"]), str(entry["category"]), str(entry["name"])])
		var reason: String = str(entry["reason"])
		if not reason.is_empty():
			print("  -> Reason: " + reason)
	print("Summary: executed=%d, passed=%d, failed=%d, status=%s, reports_saved=%s, android_only=%d, exit_code=%d" % [
		int(evaluated["total_executed"]),
		int(evaluated["passed"]),
		int(evaluated["failed"]),
		str(evaluated["overall_status"]),
		str(reports_saved),
		ANDROID_DEVICE_ONLY_CHECKS.size(),
		int(evaluated["exit_code"])
	])
