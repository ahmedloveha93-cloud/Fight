class_name TestTouchMultitouch
extends RefCounted

## Unit tests for VirtualJoystick dead zone/clamping and TouchControls multitouch index ownership.

const TOUCH_SCENE_PATH: String = "res://scenes/ui/touch_controls.tscn"


static func run_all(tree_root: Window) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	results.append(_test_joystick_deadzone_and_proportional_output(tree_root))
	results.append(_test_simultaneous_multitouch_and_cross_half_isolation(tree_root))
	results.append(_test_walk_run_mode_buttons_and_3finger_multitouch(tree_root))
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


static func _test_walk_run_mode_buttons_and_3finger_multitouch(tree_root: Window) -> Dictionary:
	var test_name: String = "WALK/RUN mode buttons, visual highlight & 3-finger multitouch isolation"
	var controls: TouchControls = null
	var err: String = ""

	var packed: PackedScene = ResourceLoader.load(TOUCH_SCENE_PATH) as PackedScene
	if packed == null:
		err = "Could not load " + TOUCH_SCENE_PATH
	else:
		controls = packed.instantiate() as TouchControls
		if controls == null:
			err = "Root node must use TouchControls script."

	if err.is_empty():
		tree_root.add_child(controls)
		var walk_btn: Button = controls.walk_button
		var run_btn: Button = controls.run_button
		if walk_btn == null or run_btn == null:
			err = "Missing WalkButton or RunButton inside TouchControls."
		else:
			var walk_rect: Rect2 = walk_btn.get_global_rect()
			var run_rect: Rect2 = run_btn.get_global_rect()
			var split_x: float = tree_root.get_visible_rect().size.x * controls.split_screen_ratio
			var joystick: VirtualJoystick = controls.virtual_joystick
			var joy_rect: Rect2 = joystick.get_global_rect() if joystick != null else Rect2()
			var joy_resting_center_y: float = joy_rect.position.y + joy_rect.size.y - (joystick.max_radius + 48.0) if joystick != null else 0.0
			var joy_ring_top_y: float = joy_resting_center_y - joystick.max_radius if joystick != null else 0.0
			var joy_max_knob_top_y: float = joy_ring_top_y - joystick.knob_radius if joystick != null else 0.0

			if joystick == null:
				err = "Missing VirtualJoystick inside TouchControls."
			elif walk_rect.size.x < 48.0 or walk_rect.size.y < 48.0 or run_rect.size.x < 48.0 or run_rect.size.y < 48.0:
				err = "WALK/RUN touch targets smaller than 48px (walk=%s, run=%s)." % [str(walk_rect.size), str(run_rect.size)]
			elif walk_rect.end.x >= split_x or run_rect.end.x >= split_x:
				err = "WALK/RUN buttons intrude into right-half camera area (split_x=%s)." % str(split_x)
			elif walk_rect.end.y > joy_ring_top_y - 24.0 or run_rect.end.y > joy_ring_top_y - 24.0:
				err = "WALK/RUN buttons overlap resting joystick ring (end.y=%s, %s; ring_top=%s)." % [
					str(walk_rect.end.y), str(run_rect.end.y), str(joy_ring_top_y)
				]
			elif walk_rect.end.y > joy_max_knob_top_y - 12.0 or run_rect.end.y > joy_max_knob_top_y - 12.0:
				err = "WALK/RUN buttons overlap full upward joystick knob area (end.y=%s, %s; knob_top=%s)." % [
					str(walk_rect.end.y), str(run_rect.end.y), str(joy_max_knob_top_y)
				]
			elif controls.is_run_mode_active():
				err = "TouchControls must initialize in WALK mode."

			var walk_style_initial: StyleBox = walk_btn.get_theme_stylebox("normal")
			var run_style_initial: StyleBox = run_btn.get_theme_stylebox("normal")
			if err.is_empty() and walk_style_initial == run_style_initial:
				err = "Active WALK button and inactive RUN button must have distinct visual styles."

			if err.is_empty():
				# Scenario A: Joystick (finger 0) + Camera (finger 1) active, tap RUN (finger 2) -> slight drag -> release.
				var j_press := InputEventScreenTouch.new()
				j_press.index = 0
				j_press.pressed = true
				j_press.position = Vector2(200.0, 400.0)
				controls._input(j_press)

				var j_drag := InputEventScreenDrag.new()
				j_drag.index = 0
				j_drag.position = Vector2(300.0, 400.0)
				controls._input(j_drag)

				var c_press := InputEventScreenTouch.new()
				c_press.index = 1
				c_press.pressed = true
				c_press.position = Vector2(960.0, 360.0)
				controls._input(c_press)

				var c_drag := InputEventScreenDrag.new()
				c_drag.index = 1
				c_drag.position = Vector2(915.0, 340.0)
				controls._input(c_drag)

				var r_press := InputEventScreenTouch.new()
				r_press.index = 2
				r_press.pressed = true
				r_press.position = run_rect.get_center()
				controls._input(r_press)

				var r_jitter := InputEventScreenDrag.new()
				r_jitter.index = 2
				r_jitter.position = run_rect.get_center() + Vector2(6.0, -4.0)
				controls._input(r_jitter)

				var r_release := InputEventScreenTouch.new()
				r_release.index = 2
				r_release.pressed = false
				r_release.position = run_rect.get_center()
				controls._input(r_release)

				var c_drag_after := InputEventScreenDrag.new()
				c_drag_after.index = 1
				c_drag_after.position = Vector2(935.0, 340.0)
				controls._input(c_drag_after)

				var cam_delta: Vector2 = controls.consume_camera_drag_delta()
				var joy_out: Vector2 = controls.get_move_vector()
				var walk_style_after_run: StyleBox = walk_btn.get_theme_stylebox("normal")
				var run_style_after_run: StyleBox = run_btn.get_theme_stylebox("normal")

				if not controls.is_run_mode_active():
					err = "Finger 2 tap on RUN button failed to activate RUN mode."
				elif run_style_after_run == walk_style_after_run or run_style_after_run == run_style_initial:
					err = "Button visual styles did not update to highlight active RUN button."
				elif not joy_out.is_equal_approx(Vector2(1.0, 0.0)):
					err = "Button tap disrupted joystick output: %s" % str(joy_out)
				elif not cam_delta.is_equal_approx(Vector2(-25.0, -20.0)):
					err = "Button tap/jitter disrupted camera drag delta: %s" % str(cam_delta)

			if err.is_empty():
				# Tap WALK while joystick and camera remain held -> smooth switch back to WALK.
				var w_press := InputEventScreenTouch.new()
				w_press.index = 2
				w_press.pressed = true
				w_press.position = walk_rect.get_center()
				controls._input(w_press)

				var w_release := InputEventScreenTouch.new()
				w_release.index = 2
				w_release.pressed = false
				w_release.position = walk_rect.get_center()
				controls._input(w_release)

				if controls.is_run_mode_active():
					err = "Finger 2 tap on WALK button failed to switch back to WALK mode."

			if err.is_empty():
				# Scenario B: Hold RUN button FIRST (finger 0), then simultaneously drag joystick (finger 1) + camera (finger 2).
				controls.reset_all_touches()
				var b_hold := InputEventScreenTouch.new()
				b_hold.index = 0
				b_hold.pressed = true
				b_hold.position = run_rect.get_center()
				controls._input(b_hold)

				var j2_press := InputEventScreenTouch.new()
				j2_press.index = 1
				j2_press.pressed = true
				j2_press.position = Vector2(200.0, 400.0)
				controls._input(j2_press)

				var j2_drag := InputEventScreenDrag.new()
				j2_drag.index = 1
				j2_drag.position = Vector2(300.0, 400.0)
				controls._input(j2_drag)

				var c2_press := InputEventScreenTouch.new()
				c2_press.index = 2
				c2_press.pressed = true
				c2_press.position = Vector2(960.0, 360.0)
				controls._input(c2_press)

				var c2_drag := InputEventScreenDrag.new()
				c2_drag.index = 2
				c2_drag.position = Vector2(975.0, 360.0)
				controls._input(c2_drag)

				if not controls.is_run_mode_active():
					err = "Button-first press did not activate RUN mode."
				elif not controls.get_move_vector().is_equal_approx(Vector2(1.0, 0.0)):
					err = "Holding RUN button blocked finger 1 from claiming joystick."
				elif not controls.consume_camera_drag_delta().is_equal_approx(Vector2(15.0, 0.0)):
					err = "Holding RUN button blocked finger 2 from dragging camera."

	if controls != null and is_instance_valid(controls):
		controls.reset_all_touches()
		if controls.get_parent() != null:
			controls.get_parent().remove_child(controls)
		controls.free()

	if not err.is_empty():
		return _fail(test_name, err)
	return _pass(test_name)


static func _pass(name: String) -> Dictionary:
	return {"name": name, "category": "unit", "status": "PASSED", "reason": ""}


static func _fail(name: String, reason: String) -> Dictionary:
	return {"name": name, "category": "unit", "status": "FAILED", "reason": reason}
