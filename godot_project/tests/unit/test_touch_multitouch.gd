class_name TestTouchMultitouch
extends RefCounted

## Unit tests for VirtualJoystick dead zone/clamping and TouchControls multitouch index ownership.

const TOUCH_SCENE_PATH: String = "res://scenes/ui/touch_controls.tscn"


static func run_all(tree_root: Window) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	results.append(_test_joystick_deadzone_and_proportional_output(tree_root))
	results.append(_test_simultaneous_multitouch_and_cross_half_isolation(tree_root))
	return results


static func _test_joystick_deadzone_and_proportional_output(tree_root: Window) -> Dictionary:
	var test_name: String = "VirtualJoystick dead zone & proportional clamped output"
	var packed: Resource = ResourceLoader.load(TOUCH_SCENE_PATH)
	if packed == null or not (packed is PackedScene):
		return _fail(test_name, "Could not load " + TOUCH_SCENE_PATH)

	var controls: TouchControls = (packed as PackedScene).instantiate() as TouchControls
	if controls == null:
		return _fail(test_name, "Root node must use TouchControls script.")

	tree_root.add_child(controls)
	var joystick: VirtualJoystick = controls.virtual_joystick
	if joystick == null:
		tree_root.remove_child(controls)
		controls.free()
		return _fail(test_name, "Missing VirtualJoystick child.")

	# Touch left half at (200, 400).
	var press := InputEventScreenTouch.new()
	press.index = 0
	press.pressed = true
	press.position = Vector2(200.0, 400.0)
	controls._input(press)

	# Move 5 px (inside 13.5 px dead zone for max_radius=90, dead_zone=0.15).
	var small_drag := InputEventScreenDrag.new()
	small_drag.index = 0
	small_drag.position = Vector2(205.0, 400.0)
	controls._input(small_drag)
	var dead_output: Vector2 = controls.get_move_vector()

	# Move far beyond max_radius (200 px right): output must clamp to length 1.0.
	var full_drag := InputEventScreenDrag.new()
	full_drag.index = 0
	full_drag.position = Vector2(400.0, 400.0)
	controls._input(full_drag)
	var full_output: Vector2 = controls.get_move_vector()

	# Release finger 0: output must reset to zero and deactivate.
	var release := InputEventScreenTouch.new()
	release.index = 0
	release.pressed = false
	release.position = Vector2(400.0, 400.0)
	controls._input(release)
	var post_release_output: Vector2 = controls.get_move_vector()
	var still_active: bool = joystick.is_active()

	tree_root.remove_child(controls)
	controls.free()

	if dead_output != Vector2.ZERO:
		return _fail(test_name, "Output inside dead zone must be Vector2.ZERO, got %s" % str(dead_output))
	if not full_output.is_equal_approx(Vector2(1.0, 0.0)):
		return _fail(test_name, "Full right drag must normalize/clamp to (1, 0), got %s" % str(full_output))
	if post_release_output != Vector2.ZERO or still_active:
		return _fail(test_name, "Joystick did not reset cleanly on finger release.")

	return _pass(test_name)


static func _test_simultaneous_multitouch_and_cross_half_isolation(tree_root: Window) -> Dictionary:
	var test_name: String = "Multitouch independence, cross-half drag & conflicting touch rejection"
	var packed: PackedScene = ResourceLoader.load(TOUCH_SCENE_PATH) as PackedScene
	if packed == null:
		return _fail(test_name, "Could not load " + TOUCH_SCENE_PATH)

	var controls: TouchControls = packed.instantiate() as TouchControls
	tree_root.add_child(controls)

	var vp_width: float = tree_root.get_visible_rect().size.x
	var left_x: float = vp_width * 0.2
	var right_x: float = vp_width * 0.8

	# Finger 0 claims left joystick.
	var j_press := InputEventScreenTouch.new()
	j_press.index = 0
	j_press.pressed = true
	j_press.position = Vector2(left_x, 360.0)
	controls._input(j_press)

	# Finger 1 claims right camera.
	var c_press := InputEventScreenTouch.new()
	c_press.index = 1
	c_press.pressed = true
	c_press.position = Vector2(right_x, 360.0)
	controls._input(c_press)

	# Finger 2 attempts conflicting press on left half: must be ignored.
	var conflict_press := InputEventScreenTouch.new()
	conflict_press.index = 2
	conflict_press.pressed = true
	conflict_press.position = Vector2(left_x * 0.5, 300.0)
	controls._input(conflict_press)

	# Drag finger 0 across the midline onto the right half; must control ONLY joystick, never camera.
	var j_cross_drag := InputEventScreenDrag.new()
	j_cross_drag.index = 0
	j_cross_drag.position = Vector2(right_x, 360.0)
	controls._input(j_cross_drag)

	var cam_delta_after_joystick_cross: Vector2 = controls.consume_camera_drag_delta()
	var joy_after_cross: Vector2 = controls.get_move_vector()

	# Drag finger 1 across onto the left half; must control ONLY camera, never joystick.
	var c_cross_drag := InputEventScreenDrag.new()
	c_cross_drag.index = 1
	c_cross_drag.position = Vector2(right_x - 45.0, 340.0)
	controls._input(c_cross_drag)

	var cam_delta_from_finger1: Vector2 = controls.consume_camera_drag_delta()

	# Release finger 1 (camera): joystick (finger 0) must stay active and unaffected.
	var c_release := InputEventScreenTouch.new()
	c_release.index = 1
	c_release.pressed = false
	c_release.position = Vector2(right_x - 45.0, 340.0)
	controls._input(c_release)

	var joy_after_cam_release: Vector2 = controls.get_move_vector()
	var joy_still_active: bool = controls.virtual_joystick.is_active()

	controls.reset_all_touches()
	tree_root.remove_child(controls)
	controls.free()

	if cam_delta_after_joystick_cross != Vector2.ZERO:
		return _fail(test_name, "Joystick touch leaked into camera delta: %s" % str(cam_delta_after_joystick_cross))
	if not joy_after_cross.is_equal_approx(Vector2(1.0, 0.0)):
		return _fail(test_name, "Joystick lost ownership when crossing midline: %s" % str(joy_after_cross))
	if not cam_delta_from_finger1.is_equal_approx(Vector2(-45.0, -20.0)):
		return _fail(test_name, "Camera drag delta mismatch: %s" % str(cam_delta_from_finger1))
	if not joy_still_active or not joy_after_cam_release.is_equal_approx(Vector2(1.0, 0.0)):
		return _fail(test_name, "Releasing camera finger interrupted joystick finger.")

	return _pass(test_name)


static func _pass(name: String) -> Dictionary:
	return {"name": name, "category": "unit", "status": "PASSED", "reason": ""}


static func _fail(name: String, reason: String) -> Dictionary:
	return {"name": name, "category": "unit", "status": "FAILED", "reason": reason}
