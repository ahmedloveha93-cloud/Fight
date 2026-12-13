class_name TouchControls
extends CanvasLayer

## Manages multitouch ownership independently for movement (left half) and camera (right half).

@export_range(0.1, 0.9, 0.05) var split_screen_ratio: float = 0.5

@onready var virtual_joystick: VirtualJoystick = $VirtualJoystick

var _joystick_touch_index: int = -1
var _camera_touch_index: int = -1
var _last_camera_touch_pos: Vector2 = Vector2.ZERO
var _camera_drag_delta: Vector2 = Vector2.ZERO


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_handle_screen_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_handle_screen_drag(event as InputEventScreenDrag)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		reset_all_touches()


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
	_last_camera_touch_pos = Vector2.ZERO
	_camera_drag_delta = Vector2.ZERO
	if virtual_joystick != null:
		virtual_joystick.end_touch()


func _handle_screen_touch(touch_event: InputEventScreenTouch) -> void:
	if touch_event.pressed and not touch_event.canceled:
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
		# Release or OS cancellation clears only the matching touch index.
		if touch_event.index == _joystick_touch_index:
			_joystick_touch_index = -1
			if virtual_joystick != null:
				virtual_joystick.end_touch()
		elif touch_event.index == _camera_touch_index:
			_camera_touch_index = -1
			_last_camera_touch_pos = Vector2.ZERO


func _handle_screen_drag(drag_event: InputEventScreenDrag) -> void:
	# Route drag strictly by assigned touch index, even if the finger crosses screen halves.
	if drag_event.index == _joystick_touch_index:
		if virtual_joystick != null:
			virtual_joystick.update_touch(_to_joystick_local(drag_event.position))
	elif drag_event.index == _camera_touch_index:
		_camera_drag_delta += drag_event.position - _last_camera_touch_pos
		_last_camera_touch_pos = drag_event.position


func _to_joystick_local(canvas_position: Vector2) -> Vector2:
	if virtual_joystick == null:
		return canvas_position
	return virtual_joystick.get_global_transform_with_canvas().affine_inverse() * canvas_position
