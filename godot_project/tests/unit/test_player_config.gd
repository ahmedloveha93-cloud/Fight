class_name TestPlayerConfig
extends RefCounted

## Unit tests for PlayerController scene structure, movement constants,
## direction-only joystick with WALK/RUN mode speed selection, and keyboard support.

const PLAYER_SCENE_PATH: String = "res://scenes/player/player.tscn"
const TOUCH_SCENE_PATH: String = "res://scenes/ui/touch_controls.tscn"


static func run_all(tree_root: Window) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	results.append(_test_player_scene_and_defaults())
	results.append(_test_walk_run_mode_and_keyboard_support(tree_root))
	return results


static func _test_player_scene_and_defaults() -> Dictionary:
	var test_name: String = "Player scene & movement configuration defaults"
	var packed: Resource = ResourceLoader.load(PLAYER_SCENE_PATH)
	if packed == null or not (packed is PackedScene):
		return _fail(test_name, "Could not load PackedScene at " + PLAYER_SCENE_PATH)

	var instance: Node = (packed as PackedScene).instantiate()
	if not (instance is CharacterBody3D) or not (instance is PlayerController):
		if instance != null:
			instance.free()
		return _fail(test_name, "Player root must be CharacterBody3D with PlayerController script.")

	var player: PlayerController = instance as PlayerController
	var col_shape: CollisionShape3D = player.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var cam_target: Node3D = player.get_node_or_null("CameraPivotTarget") as Node3D

	var err: String = ""
	if col_shape == null or not (col_shape.shape is CapsuleShape3D):
		err = "Missing CollisionShape3D with CapsuleShape3D."
	elif cam_target == null:
		err = "Missing CameraPivotTarget child node."
	elif not is_equal_approx(player.walk_speed, 1.8):
		err = "Expected walk_speed = 1.8, got %s" % str(player.walk_speed)
	elif not is_equal_approx(player.run_speed, 4.6):
		err = "Expected run_speed = 4.6, got %s" % str(player.run_speed)
	elif not is_equal_approx(player.ground_acceleration, 9.5):
		err = "Expected ground_acceleration = 9.5, got %s" % str(player.ground_acceleration)
	elif not is_equal_approx(player.ground_deceleration, 12.0):
		err = "Expected ground_deceleration = 12.0, got %s" % str(player.ground_deceleration)
	elif player.run_speed <= player.walk_speed * 2.0:
		err = "run_speed must be clearly faster than walk_speed."

	player.free()
	if not err.is_empty():
		return _fail(test_name, err)
	return _pass(test_name)


static func _test_walk_run_mode_and_keyboard_support(tree_root: Window) -> Dictionary:
	var test_name: String = "Player direction-only joystick with WALK/RUN modes & keyboard support"
	var player: PlayerController = null
	var controls: TouchControls = null
	var err: String = ""

	if tree_root == null:
		err = "SceneTree root Window is null."
	else:
		var packed_player: PackedScene = ResourceLoader.load(PLAYER_SCENE_PATH) as PackedScene
		var packed_touch: PackedScene = ResourceLoader.load(TOUCH_SCENE_PATH) as PackedScene
		if packed_player == null or packed_touch == null:
			err = "Could not load player or touch controls scene."
		else:
			player = packed_player.instantiate() as PlayerController
			controls = packed_touch.instantiate() as TouchControls
			if player == null or controls == null:
				err = "Failed to instantiate PlayerController or TouchControls."

	if err.is_empty():
		tree_root.add_child(controls)
		var joystick: VirtualJoystick = controls.virtual_joystick
		if joystick == null or controls.walk_button == null or controls.run_button == null:
			err = "TouchControls._ready() failed to initialize virtual_joystick or WALK/RUN buttons."
		else:
			player.set_touch_controls(controls)

			# 1. Idle joystick -> zero speed.
			player._update_desired_movement_input()
			var idle_speed: float = player._target_move_speed

			# 2. WALK mode (default): both partial and full joystick pull stay at walk_speed (1.8).
			controls.set_run_mode(false)
			joystick.begin_touch(Vector2(200.0, 400.0))
			joystick.update_touch(Vector2(200.0, 365.0))
			player._update_desired_movement_input()
			var walk_partial_speed: float = player._target_move_speed
			var walk_partial_dir: Vector2 = player._input_direction_2d

			joystick.update_touch(Vector2(200.0, 280.0))
			player._update_desired_movement_input()
			var walk_full_speed: float = player._target_move_speed

			# 3. RUN mode: both partial and full joystick pull use run_speed (4.6).
			controls.set_run_mode(true)
			joystick.update_touch(Vector2(235.0, 400.0))
			player._update_desired_movement_input()
			var run_partial_speed: float = player._target_move_speed
			var run_partial_dir: Vector2 = player._input_direction_2d

			joystick.update_touch(Vector2(320.0, 400.0))
			player._update_desired_movement_input()
			var run_full_speed: float = player._target_move_speed

			# 4. Switch back to WALK mid-movement -> returns immediately to walk_speed (1.8).
			controls.set_run_mode(false)
			player._update_desired_movement_input()
			var back_to_walk_speed: float = player._target_move_speed

			joystick.end_touch()
			player._update_desired_movement_input()
			var post_release_speed: float = player._target_move_speed

			# 5. Keyboard fallback (WASD + sprint action) remains functional.
			Input.action_press("move_forward")
			player._update_desired_movement_input()
			var kb_walk_speed: float = player._target_move_speed
			Input.action_press("sprint")
			player._update_desired_movement_input()
			var kb_run_speed: float = player._target_move_speed
			Input.action_release("sprint")
			Input.action_release("move_forward")

			if not is_equal_approx(idle_speed, 0.0):
				err = "Expected idle speed 0.0, got %s" % str(idle_speed)
			elif not is_equal_approx(walk_partial_speed, 1.8) or not is_equal_approx(walk_full_speed, 1.8):
				err = "WALK mode must hold 1.8 regardless of joystick magnitude (got partial=%s, full=%s)." % [
					str(walk_partial_speed), str(walk_full_speed)
				]
			elif not walk_partial_dir.is_equal_approx(Vector2(0.0, -1.0)):
				err = "Joystick did not pass normalized direction in WALK mode: %s" % str(walk_partial_dir)
			elif not is_equal_approx(run_partial_speed, 4.6) or not is_equal_approx(run_full_speed, 4.6):
				err = "RUN mode must hold 4.6 regardless of joystick magnitude (got partial=%s, full=%s)." % [
					str(run_partial_speed), str(run_full_speed)
				]
			elif not run_partial_dir.is_equal_approx(Vector2(1.0, 0.0)):
				err = "Joystick did not pass normalized direction in RUN mode: %s" % str(run_partial_dir)
			elif not is_equal_approx(back_to_walk_speed, 1.8):
				err = "Switching RUN -> WALK failed to restore 1.8 target speed (got %s)." % str(back_to_walk_speed)
			elif not is_equal_approx(post_release_speed, 0.0):
				err = "Expected 0.0 target speed after joystick release, got %s" % str(post_release_speed)
			elif not is_equal_approx(kb_walk_speed, 1.8) or not is_equal_approx(kb_run_speed, 4.6):
				err = "Keyboard movement/sprint regression (walk=%s, run=%s)." % [
					str(kb_walk_speed), str(kb_run_speed)
				]

	Input.action_release("sprint")
	Input.action_release("move_forward")

	if controls != null and is_instance_valid(controls):
		controls.reset_all_touches()
		if controls.get_parent() != null:
			controls.get_parent().remove_child(controls)
		controls.free()
	if player != null and is_instance_valid(player):
		player.free()

	if not err.is_empty():
		return _fail(test_name, err)
	return _pass(test_name)


static func _pass(name: String) -> Dictionary:
	return {"name": name, "category": "unit", "status": "PASSED", "reason": ""}


static func _fail(name: String, reason: String) -> Dictionary:
	return {"name": name, "category": "unit", "status": "FAILED", "reason": reason}
