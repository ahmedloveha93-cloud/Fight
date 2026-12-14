class_name TouchControls
extends CanvasLayer

## Manages multitouch ownership independently for movement (left half),
## WALK/RUN mode buttons (bottom-left), and camera (right half).

@export_range(0.1, 0.9, 0.05) var split_screen_ratio: float = 0.5

@onready var virtual_joystick: VirtualJoystick = $VirtualJoystick
@onready var walk_button: Button = $ModeButtons/WalkButton
@onready var run_button: Button = $ModeButtons/RunButton

var _joystick_touch_index: int = -1
var _camera_touch_index: int = -1
var _mode_button_touch_indices: Array[int] = []
var _last_camera_touch_pos: Vector2 = Vector2.ZERO
var _camera_drag_delta: Vector2 = Vector2.ZERO
var _run_mode_active: bool = false

var _walk_active_style: StyleBoxFlat = null
var _run_active_style: StyleBoxFlat = null
var _inactive_style: StyleBoxFlat = null


func _ready() -> void:
	_init_button_styles()
	if walk_button != null:
		walk_button.pressed.connect(set_run_mode.bind(false))
	if run_button != null:
		run_button.pressed.connect(set_run_mode.bind(true))
	_update_mode_button_visuals()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_handle_screen_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_handle_screen_drag(event as InputEventScreenDrag)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		reset_all_touches()


func set_run_mode(active: bool) -> void:
	if _run_mode_active == active:
		return
	_run_mode_active = active
	_update_mode_button_visuals()


func is_run_mode_active() -> bool:
	return _run_mode_active


func get_move_vector() -> Vector2:
	if virtual_joystick == null:
		return Vector2.ZERO
	return virtual_joystick.get_output()


func consume_camera_drag_delta() -> Vector2:
	var delta: Vector2 = _camera_drag_delta
	_camera_drag_delta = Vector2.ZERO
	return delta


func reset_all_touches() -> void:
	_joystick_touch_index = -1
	_camera_touch_index = -1
	_mode_button_touch_indices.clear()
	_last_camera_touch_pos = Vector2.ZERO
	_camera_drag_delta = Vector2.ZERO
	if virtual_joystick != null:
		virtual_joystick.end_touch()


func _handle_screen_touch(touch_event: InputEventScreenTouch) -> void:
	if touch_event.pressed and not touch_event.canceled:
		if _try_handle_mode_button_press(touch_event):
			return

		var viewport_width: float = get_viewport().get_visible_rect().size.x
		var split_x: float = viewport_width * split_screen_ratio

		if touch_event.position.x < split_x:
			# Left half: claim only if joystick is currently unassigned and index is not camera's.
			if _joystick_touch_index == -1 and touch_event.index != _camera_touch_index:
				_joystick_touch_index = touch_event.index
				if virtual_joystick != null:
					virtual_joystick.begin_touch(_to_joystick_local(touch_event.position))
		else:
			# Right half: claim only if camera is currently unassigned and index is not joystick's.
			if _camera_touch_index == -1 and touch_event.index != _joystick_touch_index:
				_camera_touch_index = touch_event.index
				_last_camera_touch_pos = touch_event.position
	else:
		if _mode_button_touch_indices.has(touch_event.index):
			_mode_button_touch_indices.erase(touch_event.index)
			return

		# Release or OS cancellation clears only the matching touch index.
		if touch_event.index == _joystick_touch_index:
			_joystick_touch_index = -1
			if virtual_joystick != null:
				virtual_joystick.end_touch()
		elif touch_event.index == _camera_touch_index:
			_camera_touch_index = -1
			_last_camera_touch_pos = Vector2.ZERO


func _handle_screen_drag(drag_event: InputEventScreenDrag) -> void:
	if _mode_button_touch_indices.has(drag_event.index):
		return

	# Route drag strictly by assigned touch index, even if the finger crosses screen halves.
	if drag_event.index == _joystick_touch_index:
		if virtual_joystick != null:
			virtual_joystick.update_touch(_to_joystick_local(drag_event.position))
	elif drag_event.index == _camera_touch_index:
		_camera_drag_delta += drag_event.position - _last_camera_touch_pos
		_last_camera_touch_pos = drag_event.position


func _try_handle_mode_button_press(touch_event: InputEventScreenTouch) -> bool:
	if touch_event.index == _joystick_touch_index or touch_event.index == _camera_touch_index:
		return false

	if walk_button != null and walk_button.visible and walk_button.get_global_rect().has_point(touch_event.position):
		set_run_mode(false)
		if not _mode_button_touch_indices.has(touch_event.index):
			_mode_button_touch_indices.append(touch_event.index)
		return true

	if run_button != null and run_button.visible and run_button.get_global_rect().has_point(touch_event.position):
		set_run_mode(true)
		if not _mode_button_touch_indices.has(touch_event.index):
			_mode_button_touch_indices.append(touch_event.index)
		return true

	return false


func _init_button_styles() -> void:
	_walk_active_style = _create_button_style(
		Color(0.14, 0.48, 0.56, 0.88),
		Color(0.55, 0.92, 0.98, 0.95)
	)
	_run_active_style = _create_button_style(
		Color(0.76, 0.50, 0.14, 0.90),
		Color(1.0, 0.86, 0.45, 0.98)
	)
	_inactive_style = _create_button_style(
		Color(0.10, 0.12, 0.15, 0.58),
		Color(0.45, 0.50, 0.58, 0.65)
	)


func _create_button_style(bg_color: Color, border_color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg_color
	box.border_color = border_color
	box.set_border_width_all(2)
	box.set_corner_radius_all(8)
	return box


func _update_mode_button_visuals() -> void:
	if walk_button != null:
		var walk_style: StyleBoxFlat = _inactive_style if _run_mode_active else _walk_active_style
		_apply_button_style(walk_button, walk_style, not _run_mode_active)
	if run_button != null:
		var run_style: StyleBoxFlat = _run_active_style if _run_mode_active else _inactive_style
		_apply_button_style(run_button, run_style, _run_mode_active)


func _apply_button_style(button: Button, style: StyleBoxFlat, is_active: bool) -> void:
	if style != null:
		button.add_theme_stylebox_override("normal", style)
		button.add_theme_stylebox_override("hover", style)
		button.add_theme_stylebox_override("pressed", style)
	var text_color: Color = Color(1.0, 1.0, 1.0, 1.0) if is_active else Color(0.76, 0.80, 0.85, 0.85)
	button.add_theme_color_override("font_color", text_color)
	button.add_theme_color_override("font_hover_color", text_color)
	button.add_theme_color_override("font_pressed_color", text_color)


func _to_joystick_local(canvas_position: Vector2) -> Vector2:
	if virtual_joystick == null:
		return canvas_position
	return virtual_joystick.get_global_transform_with_canvas().affine_inverse() * canvas_position
