class_name PerfOverlay
extends CanvasLayer

## Ultra-lightweight, toggleable on-device runtime performance monitor.
## Tracks frame times over true 2-second measurement windows with zero per-frame allocations
## and refreshes label text only twice per second.

@export var overlay_enabled: bool = true
@export_range(0.25, 2.0, 0.25) var ui_refresh_interval_sec: float = 0.5
@export_range(0.5, 5.0, 0.5) var measurement_window_sec: float = 2.0
@export var frame_budget_ms: float = 33.333

@onready var metrics_panel: PanelContainer = $TopRightContainer/MetricsPanel
@onready var metrics_label: Label = $TopRightContainer/MetricsPanel/MarginContainer/MetricsLabel
@onready var toggle_button: Button = $TopRightContainer/ToggleButton

# Active accumulating 2-second window counters
var _window_frames: int = 0
var _window_elapsed_sec: float = 0.0
var _window_over_budget: int = 0

# Latest completed 2-second window snapshot (prevents reset spikes / 0-of-1 flicker)
var _has_completed_window: bool = false
var _completed_fps: float = 0.0
var _completed_avg_ms: float = 0.0
var _completed_over_budget: int = 0
var _completed_window_frames: int = 0

var _ui_refresh_accum_sec: float = 0.0
var _last_frame_ms: float = 0.0
var _prev_ticks_usec: int = 0


func _ready() -> void:
	_prev_ticks_usec = Time.get_ticks_usec()
	if toggle_button != null:
		toggle_button.pressed.connect(_on_toggle_pressed)
	set_overlay_enabled(overlay_enabled)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_prev_ticks_usec = Time.get_ticks_usec()


func set_overlay_enabled(enabled: bool) -> void:
	overlay_enabled = enabled
	set_process(enabled)
	if metrics_panel != null:
		metrics_panel.visible = enabled
	if toggle_button != null:
		toggle_button.text = "PERF: ON" if enabled else "PERF: OFF"
	if enabled:
		_prev_ticks_usec = Time.get_ticks_usec()
		_ui_refresh_accum_sec = 0.0
		_reset_active_window()
		_clear_completed_window()
		_refresh_label()


func record_frame_sample(frame_ms: float) -> void:
	var clamped_ms: float = clampf(frame_ms, 0.01, 2000.0)
	_last_frame_ms = clamped_ms
	var sample_sec: float = clamped_ms / 1000.0

	_window_frames += 1
	_window_elapsed_sec += sample_sec
	_ui_refresh_accum_sec += sample_sec
	if clamped_ms > frame_budget_ms:
		_window_over_budget += 1

	if _window_elapsed_sec >= measurement_window_sec and _window_frames > 0:
		_completed_window_frames = _window_frames
		_completed_over_budget = _window_over_budget
		_completed_avg_ms = (_window_elapsed_sec * 1000.0) / float(_window_frames)
		_completed_fps = float(_window_frames) / _window_elapsed_sec
		_has_completed_window = true
		_reset_active_window()


func get_snapshot() -> Dictionary:
	var cap: int = Engine.max_fps
	var out_fps: float = 0.0
	var out_avg_ms: float = 0.0
	var out_over: int = 0
	var out_frames: int = 0
	var window_ready: bool = _has_completed_window

	if _has_completed_window:
		out_fps = _completed_fps
		out_avg_ms = _completed_avg_ms
		out_over = _completed_over_budget
		out_frames = _completed_window_frames
	elif _window_frames >= 2 and _window_elapsed_sec >= 0.25:
		out_fps = float(_window_frames) / _window_elapsed_sec
		out_avg_ms = (_window_elapsed_sec * 1000.0) / float(_window_frames)
		out_over = _window_over_budget
		out_frames = _window_frames

	return {
		"enabled": overlay_enabled,
		"window_ready": window_ready,
		"fps": out_fps,
		"engine_fps": Engine.get_frames_per_second(),
		"last_frame_ms": _last_frame_ms,
		"avg_frame_ms": out_avg_ms,
		"over_budget_frames": out_over,
		"window_frames": out_frames,
		"window_seconds": measurement_window_sec,
		"frame_budget_ms": frame_budget_ms,
		"fps_cap": cap,
		"cap_status": ("Capped %d FPS" % cap) if cap > 0 else "Uncapped"
	}


func _process(_delta: float) -> void:
	var now_usec: int = Time.get_ticks_usec()
	var frame_ms: float = float(now_usec - _prev_ticks_usec) / 1000.0
	_prev_ticks_usec = now_usec

	record_frame_sample(frame_ms)

	if _ui_refresh_accum_sec >= ui_refresh_interval_sec:
		_ui_refresh_accum_sec = 0.0
		_refresh_label()


func _reset_active_window() -> void:
	_window_frames = 0
	_window_elapsed_sec = 0.0
	_window_over_budget = 0


func _clear_completed_window() -> void:
	_has_completed_window = false
	_completed_fps = 0.0
	_completed_avg_ms = 0.0
	_completed_over_budget = 0
	_completed_window_frames = 0


func _refresh_label() -> void:
	if metrics_label == null:
		return
	var snap: Dictionary = get_snapshot()
	var cap_text: String = str(snap["cap_status"])
	var out_fps: float = float(snap["fps"])
	var out_avg_ms: float = float(snap["avg_frame_ms"])
	var out_over: int = int(snap["over_budget_frames"])
	var out_frames: int = int(snap["window_frames"])

	if out_frames == 0:
		metrics_label.text = "FPS: Measuring... | %s\nWindow (2s): collecting..." % cap_text
		return

	metrics_label.text = (
		"FPS: %.1f | Frame: %.1f ms (avg %.1f)\n" % [out_fps, _last_frame_ms, out_avg_ms]
		+ "2s >33.33ms: %d/%d | %s" % [out_over, out_frames, cap_text]
	)


func _on_toggle_pressed() -> void:
	set_overlay_enabled(not overlay_enabled)
