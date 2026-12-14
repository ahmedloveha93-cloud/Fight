extends Node

## Standalone performance & stability benchmark scene for Phase 1.
## Runs completely isolated from test_world.tscn / diagnostic_loader.tscn.
## CLI usage:
##   godot --headless --path godot_project res://tests/performance/perf_benchmark.tscn -- --duration=3 --auto-quit

const WORLD_SCENE_PATH: String = "res://scenes/main/test_world.tscn"
const TEST_WORLD_SCRIPT = preload("res://scripts/main/test_world.gd")
const PERF_REPORT_TXT_PATH: String = "res://tests/reports/perf_report.txt"
const PERF_REPORT_JSON_PATH: String = "res://tests/reports/perf_report.json"

@export var duration_seconds: float = 10.0
@export var target_fps: float = 30.0
@export var warmup_frames: int = 3
@export var auto_quit: bool = false

@onready var stats_label: Label = $PerfHud/PanelContainer/MarginContainer/StatsLabel

var _world: Node3D = null
var _errors: PackedStringArray = PackedStringArray()
var _elapsed_sec: float = 0.0
var _total_frames: int = 0
var _measured_frames: int = 0
var _frame_time_sum_ms: float = 0.0
var _min_frame_time_ms: float = 999999.0
var _max_frame_time_ms: float = 0.0
var _over_budget_frames: int = 0
var _stalls_over_250ms: int = 0
var _prev_ticks_usec: int = 0
var _touch_active: bool = false
var _completed: bool = false


func _ready() -> void:
	_parse_cli_args()
	_load_world_for_benchmark()
	_prev_ticks_usec = Time.get_ticks_usec()
	_update_hud_text()


func _parse_cli_args() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var i: int = 0
	while i < args.size():
		var arg: String = args[i]
		if arg.begins_with("--duration="):
			duration_seconds = maxf(float(arg.substr("--duration=".length())), 0.5)
		elif arg == "--duration" and i + 1 < args.size():
			duration_seconds = maxf(float(args[i + 1]), 0.5)
			i += 1
		elif arg.begins_with("--target-fps="):
			target_fps = maxf(float(arg.substr("--target-fps=".length())), 1.0)
		elif arg == "--auto-quit":
			auto_quit = true
		i += 1


func _load_world_for_benchmark() -> void:
	if not ResourceLoader.exists(WORLD_SCENE_PATH):
		_errors.append("World scene missing: " + WORLD_SCENE_PATH)
		return

	var packed: Resource = ResourceLoader.load(WORLD_SCENE_PATH)
	if packed == null or not (packed is PackedScene):
		_errors.append("Failed to load PackedScene: " + WORLD_SCENE_PATH)
		return

	var instance: Node = (packed as PackedScene).instantiate()
	if instance == null or not (instance is Node3D) or instance.get_script() != TEST_WORLD_SCRIPT:
		if instance != null:
			instance.queue_free()
		_errors.append("Instantiated scene root is not TestWorld.")
		return

	_world = instance as Node3D
	add_child(_world)
	var perf_overlay: Node = _world.get_node_or_null("PerfOverlay")
	if perf_overlay != null and perf_overlay.has_method("set_overlay_enabled"):
		perf_overlay.call("set_overlay_enabled", false)


func _process(delta: float) -> void:
	if _completed:
		return

	var now_usec: int = Time.get_ticks_usec()
	var wall_frame_ms: float = float(now_usec - _prev_ticks_usec) / 1000.0
	_prev_ticks_usec = now_usec

	_total_frames += 1
	_elapsed_sec += delta

	if not _errors.is_empty():
		_finish_benchmark()
		return

	_drive_synthetic_gameplay(_elapsed_sec)

	var budget_ms: float = 1000.0 / maxf(target_fps, 1.0)
	if _total_frames > warmup_frames:
		_measured_frames += 1
		_frame_time_sum_ms += wall_frame_ms
		_min_frame_time_ms = minf(_min_frame_time_ms, wall_frame_ms)
		_max_frame_time_ms = maxf(_max_frame_time_ms, wall_frame_ms)
		if wall_frame_ms > budget_ms:
			_over_budget_frames += 1
		if wall_frame_ms > 250.0:
			_stalls_over_250ms += 1

	_validate_world_health()
	_update_hud_text()

	if _elapsed_sec >= duration_seconds:
		_finish_benchmark()


func _drive_synthetic_gameplay(t: float) -> void:
	if _world == null:
		return
	var controls: Node = _world.get_node_or_null("TouchControls")
	if controls == null:
		return

	var joy_origin := Vector2(200.0, 420.0)
	var cam_origin := Vector2(960.0, 360.0)

	if not _touch_active:
		_touch_active = true
		var p0 := InputEventScreenTouch.new()
		p0.index = 0
		p0.pressed = true
		p0.position = joy_origin
		controls.call("_input", p0)

		var p1 := InputEventScreenTouch.new()
		p1.index = 1
		p1.pressed = true
		p1.position = cam_origin
		controls.call("_input", p1)

	# Orbit joystick direction smoothly to exercise walk/run & turning continuously.
	var angle: float = t * 1.4
	var j_drag := InputEventScreenDrag.new()
	j_drag.index = 0
	j_drag.position = joy_origin + Vector2(cos(angle), sin(angle)) * 90.0
	controls.call("_input", j_drag)

	var c_drag := InputEventScreenDrag.new()
	c_drag.index = 1
	c_drag.position = cam_origin + Vector2(sin(t * 2.0) * 80.0, cos(t * 1.3) * 20.0)
	controls.call("_input", c_drag)


func _validate_world_health() -> void:
	if _world == null:
		return
	var player: Node3D = _world.get_node_or_null("Player") as Node3D
	if player == null or not is_instance_valid(player):
		_errors.append("Player became invalid during benchmark.")
	elif not player.global_position.is_finite():
		_errors.append("Player position became non-finite (NaN/Inf).")
	elif player.global_position.y < -10.0:
		_errors.append("Player fell through ground (y=%s)." % str(player.global_position.y))

	var cam_rig: Node3D = _world.get_node_or_null("ThirdPersonCamera") as Node3D
	if cam_rig == null or not is_instance_valid(cam_rig):
		_errors.append("ThirdPersonCamera became invalid during benchmark.")


func _update_hud_text() -> void:
	if stats_label == null:
		return
	var avg_ms: float = _frame_time_sum_ms / float(maxi(_measured_frames, 1))
	var avg_fps: float = 1000.0 / maxf(avg_ms, 0.01) if _measured_frames > 0 else 0.0
	var min_fps: float = 1000.0 / maxf(_max_frame_time_ms, 0.01) if _measured_frames > 0 else 0.0

	stats_label.text = (
		"PERF BENCHMARK (Standalone)\n"
		+ "Elapsed: %.1fs / %.1fs | Target: %.0f FPS (<= %.2f ms)\n" % [_elapsed_sec, duration_seconds, target_fps, 1000.0 / target_fps]
		+ "Avg FPS: %.1f | Min FPS: %.1f\n" % [avg_fps, min_fps]
		+ "Avg Frame: %.2f ms | Max Frame: %.2f ms\n" % [avg_ms, _max_frame_time_ms]
		+ "Over Budget (>33.33ms): %d | Stalls (>250ms): %d | Errors: %d" % [_over_budget_frames, _stalls_over_250ms, _errors.size()]
	)


func _finish_benchmark() -> void:
	_completed = true
	if _world != null:
		var controls: Node = _world.get_node_or_null("TouchControls")
		if controls != null and controls.has_method("reset_all_touches"):
			controls.call("reset_all_touches")

	var avg_ms: float = _frame_time_sum_ms / float(maxi(_measured_frames, 1)) if _measured_frames > 0 else 0.0
	var avg_fps: float = 1000.0 / maxf(avg_ms, 0.01) if avg_ms > 0.0 else 0.0
	var min_fps: float = 1000.0 / maxf(_max_frame_time_ms, 0.01) if _max_frame_time_ms > 0.0 else 0.0
	var budget_ms: float = 1000.0 / maxf(target_fps, 1.0)
	var renderer_name: String = str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "unknown"))
	var gpu_adapter: String = RenderingServer.get_video_adapter_name()
	var is_headless: bool = DisplayServer.get_name() == "headless"

	var status: String = "PASSED"
	if not _errors.is_empty():
		status = "FAILED"
	elif not is_headless and _measured_frames > 0 and avg_fps < maxf(target_fps - 2.0, 1.0):
		status = "WARNING_BELOW_TARGET"

	_write_perf_reports(
		status,
		avg_fps,
		min_fps,
		avg_ms,
		budget_ms,
		renderer_name,
		gpu_adapter,
		is_headless
	)
	_update_hud_text()

	print("=== GODOT PERFORMANCE BENCHMARK ===")
	print("Status: %s | Display: %s | Duration: %.2fs | Measured Frames: %d" % [
		status, DisplayServer.get_name(), _elapsed_sec, _measured_frames
	])
	print("Avg FPS: %.2f | Min FPS: %.2f | Avg Frame: %.2f ms | Max Frame: %.2f ms" % [
		avg_fps, min_fps, avg_ms, _max_frame_time_ms
	])
	print("Over %.2f ms: %d | Stalls > 250ms: %d | Errors: %d" % [
		budget_ms, _over_budget_frames, _stalls_over_250ms, _errors.size()
	])

	if auto_quit:
		get_tree().quit(0 if _errors.is_empty() else 1)


func _write_perf_reports(
	status: String,
	avg_fps: float,
	min_fps: float,
	avg_ms: float,
	budget_ms: float,
	renderer_name: String,
	gpu_adapter: String,
	is_headless: bool
) -> void:
	var reports_dir_abs: String = ProjectSettings.globalize_path("res://tests/reports")
	DirAccess.make_dir_recursive_absolute(reports_dir_abs)

	var project_max_fps: int = int(ProjectSettings.get_setting("application/run/max_fps", 0))
	var engine_max_fps: int = Engine.max_fps
	var scaling_mode: int = int(ProjectSettings.get_setting("rendering/scaling_3d/mode", 0))
	var scaling_scale: float = float(ProjectSettings.get_setting("rendering/scaling_3d/scale", 1.0))

	var lines: PackedStringArray = PackedStringArray()
	lines.append("================================================================")
	lines.append("GODOT 4.3 PERFORMANCE & STABILITY BENCHMARK REPORT")
	lines.append("================================================================")
	lines.append("Benchmark Status   : " + status)
	lines.append("Environment        : OS=%s | Display=%s | Renderer=%s | GPU=%s" % [
		OS.get_name(), DisplayServer.get_name(), renderer_name, gpu_adapter
	])
	lines.append("FPS Cap & Scaling  : project_max_fps=%d | engine_max_fps=%d | 3d_scale=%.2f (mode=%d)" % [
		project_max_fps, engine_max_fps, scaling_scale, scaling_mode
	])
	lines.append("Duration           : %.2f s (configured %.2f s)" % [_elapsed_sec, duration_seconds])
	lines.append("Target FPS         : %.1f FPS (Frame budget: %.2f ms)" % [target_fps, budget_ms])
	lines.append("Measured Frames    : %d (warmup skipped: %d)" % [_measured_frames, warmup_frames])
	lines.append("Average FPS        : %.2f" % avg_fps)
	lines.append("Minimum FPS        : %.2f" % min_fps)
	lines.append("Average Frame Time : %.2f ms" % avg_ms)
	lines.append("Max Frame Time     : %.2f ms" % _max_frame_time_ms)
	lines.append("Over-Budget Frames : %d (> %.2f ms)" % [_over_budget_frames, budget_ms])
	lines.append("Major Stalls       : %d (> 250.00 ms)" % _stalls_over_250ms)
	lines.append("Runtime Errors     : %d" % _errors.size())
	if not _errors.is_empty():
		for err in _errors:
			lines.append("  [ERROR] " + err)
	lines.append("")
	lines.append("IMPORTANT HARDWARE LIMITATION:")
	if is_headless:
		lines.append("  This run executed with Godot's headless/dummy display driver.")
		lines.append("  It verifies script/physics CPU stability and stall-free ticking,")
		lines.append("  but does NOT measure Android Mali-G71 MP2 GPU frame pacing,")
		lines.append("  mobile shader compilation, thermal throttling, or battery draw.")
	else:
		lines.append("  Compare these device/desktop timings against your target Android phone")
		lines.append("  (Samsung Galaxy A7 2018 / Mali-G71 MP2) across 5-10 minutes of play.")

	var txt_file := FileAccess.open(PERF_REPORT_TXT_PATH, FileAccess.WRITE)
	if txt_file != null:
		txt_file.store_string("\n".join(lines) + "\n")
		txt_file.close()

	var payload: Dictionary = {
		"status": status,
		"is_headless": is_headless,
		"os": OS.get_name(),
		"display_driver": DisplayServer.get_name(),
		"renderer": renderer_name,
		"gpu_adapter": gpu_adapter,
		"project_max_fps": project_max_fps,
		"engine_max_fps": engine_max_fps,
		"scaling_3d_mode": scaling_mode,
		"scaling_3d_scale": scaling_scale,
		"duration_seconds": _elapsed_sec,
		"target_fps": target_fps,
		"frame_budget_ms": budget_ms,
		"measured_frames": _measured_frames,
		"average_fps": avg_fps,
		"min_fps": min_fps,
		"avg_frame_time_ms": avg_ms,
		"max_frame_time_ms": _max_frame_time_ms,
		"over_budget_frames": _over_budget_frames,
		"stalls_over_250ms": _stalls_over_250ms,
		"errors": Array(_errors)
	}
	var json_file := FileAccess.open(PERF_REPORT_JSON_PATH, FileAccess.WRITE)
	if json_file != null:
		json_file.store_string(JSON.stringify(payload, "\t") + "\n")
		json_file.close()
