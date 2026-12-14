class_name TestWorldSimulation
extends RefCounted

## Integration tests that instantiate the real Phase 1 scenes and verify
## 3D physics gravity, walk/run joystick movement, wall collision, and camera occlusion.

const DIAGNOSTIC_SCENE_PATH: String = "res://scenes/debug/diagnostic_loader.tscn"
const WORLD_SCENE_PATH: String = "res://scenes/main/test_world.tscn"


static func run_all(tree: SceneTree) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	results.append(await _test_diagnostic_loader_stages_and_wiring(tree))
	results.append(await _test_3d_physics_movement_and_collision(tree))
	results.append(await _test_camera_spring_arm_obstacle_retraction(tree))
	return results


static func _test_diagnostic_loader_stages_and_wiring(tree: SceneTree) -> Dictionary:
	var test_name: String = "Diagnostic loader + real TestWorld stage wiring"
	var packed: Resource = ResourceLoader.load(DIAGNOSTIC_SCENE_PATH)
	if packed == null or not (packed is PackedScene):
		return _fail(test_name, "Could not load " + DIAGNOSTIC_SCENE_PATH)

	var loader: Node = (packed as PackedScene).instantiate()
	if loader == null:
		return _fail(test_name, "Failed to instantiate " + DIAGNOSTIC_SCENE_PATH)

	tree.root.add_child(loader)
	# Allow call_deferred("_run_diagnostic_stages") and its awaited frame to complete.
	for _i in range(4):
		await tree.process_frame

	var status_label: Label = loader.get_node_or_null("DiagnosticOverlay/StatusPanel/MarginContainer/StatusLabel") as Label
	var world: TestWorld = loader.get_node_or_null("TestWorld") as TestWorld

	var err: String = ""
	if world == null:
		err = "DiagnosticLoader did not instantiate TestWorld."
	elif world.player == null or not (world.player is CharacterBody3D):
		err = "TestWorld missing Player (CharacterBody3D)."
	elif world.third_person_camera == null or world.third_person_camera.camera_3d == null:
		err = "TestWorld missing ThirdPersonCamera or Camera3D."
	elif tree.root.get_camera_3d() != world.third_person_camera.camera_3d:
		err = "Active viewport Camera3D does not match ThirdPersonCamera.camera_3d."
	elif world.touch_controls == null or world.touch_controls.virtual_joystick == null:
		err = "TestWorld missing TouchControls or VirtualJoystick."
	elif status_label == null:
		err = "DiagnosticOverlay StatusLabel missing."
	elif status_label.text.find("[FAIL]") != -1:
		err = "DiagnosticOverlay reported stage failure:\n" + status_label.text
	elif status_label.text.find("[OK] 5. World elements loaded") == -1:
		err = "DiagnosticOverlay did not reach stage 5:\n" + status_label.text

	loader.queue_free()
	await tree.process_frame
	await tree.process_frame

	if not err.is_empty():
		return _fail(test_name, err)
	return _pass(test_name)


static func _test_3d_physics_movement_and_collision(tree: SceneTree) -> Dictionary:
	var test_name: String = "3D physics floor settle, walk/run movement & WallNorth non-penetration"
	var packed: PackedScene = ResourceLoader.load(WORLD_SCENE_PATH) as PackedScene
	if packed == null:
		return _fail(test_name, "Could not load " + WORLD_SCENE_PATH)

	var raw_inst: Node = packed.instantiate()
	var world: TestWorld = raw_inst as TestWorld
	if world == null:
		if raw_inst != null:
			raw_inst.free()
		return _fail(test_name, "Root of test_world.tscn must be TestWorld.")

	tree.root.add_child(world)
	for _i in range(4):
		await tree.physics_frame

	var player: PlayerController = world.player
	var controls: TouchControls = world.touch_controls
	var err: String = ""

	if player == null or controls == null:
		err = "TestWorld missing Player or TouchControls reference."
	elif not player.is_on_floor():
		err = "Player did not settle onto Ground after physics frames (y=%s)." % str(player.global_position.y)

	if err.is_empty():
		# Phase A: Walk speed test via touch joystick displacement ~0.66 -> remapped 0.60 (steady walk plateau = 1.8 m/s).
		var origin := Vector2(200.0, 400.0)
		var press := InputEventScreenTouch.new()
		press.index = 0
		press.pressed = true
		press.position = origin
		controls._input(press)

		var walk_drag := InputEventScreenDrag.new()
		walk_drag.index = 0
		walk_drag.position = origin + Vector2(0.0, -59.4)
		controls._input(walk_drag)

		var z_before_walk: float = player.global_position.z
		for _i in range(45):
			await tree.physics_frame

		var walk_speed_actual: float = Vector2(player.velocity.x, player.velocity.z).length()
		var walk_delta_z: float = z_before_walk - player.global_position.z

		if walk_delta_z < 0.7:
			err = "Player barely moved forward during walk phase (delta_z=%s)." % str(walk_delta_z)
		elif walk_speed_actual < 1.45 or walk_speed_actual > 2.15:
			err = "Walk speed out of expected ~1.8 m/s range: got %s m/s." % str(walk_speed_actual)

	if err.is_empty():
		# Phase B: Run speed test via full joystick pull (magnitude = 1.0 -> 4.6 m/s).
		var run_drag := InputEventScreenDrag.new()
		run_drag.index = 0
		run_drag.position = Vector2(200.0, 200.0)
		controls._input(run_drag)

		for _i in range(45):
			await tree.physics_frame

		var run_speed_actual: float = Vector2(player.velocity.x, player.velocity.z).length()
		if run_speed_actual < 3.6:
			err = "Run speed did not accelerate clearly above walk speed (got %s m/s, expected > 3.6)." % str(run_speed_actual)

	if err.is_empty():
		# Phase C: Continue running into WallNorth (centered at z=-10, front face at z=-9.5, capsule radius=0.35).
		for _i in range(150):
			await tree.physics_frame

		if player.global_position.z < -9.30:
			err = "Player penetrated WallNorth obstacle! z=%s (expected >= -9.30)." % str(player.global_position.z)
		elif not player.is_on_wall() and absf(player.velocity.z) > 0.35:
			err = "Player did not register WallNorth collision/stop (z=%s, vz=%s)." % [
				str(player.global_position.z), str(player.velocity.z)
			]

	if controls != null:
		controls.reset_all_touches()
	world.queue_free()
	await tree.process_frame
	await tree.process_frame

	if not err.is_empty():
		return _fail(test_name, err)
	return _pass(test_name)


static func _test_camera_spring_arm_obstacle_retraction(tree: SceneTree) -> Dictionary:
	var test_name: String = "ThirdPersonCamera SpringArm3D collision retraction against WallNorth"
	var packed: PackedScene = ResourceLoader.load(WORLD_SCENE_PATH) as PackedScene
	if packed == null:
		return _fail(test_name, "Could not load " + WORLD_SCENE_PATH)

	var raw_inst: Node = packed.instantiate()
	var world: TestWorld = raw_inst as TestWorld
	if world == null:
		if raw_inst != null:
			raw_inst.free()
		return _fail(test_name, "Root of test_world.tscn must be TestWorld.")
	tree.root.add_child(world)
	await tree.physics_frame

	var cam_rig: ThirdPersonCamera = world.third_person_camera
	if cam_rig == null or cam_rig.spring_arm == null:
		world.queue_free()
		await tree.process_frame
		await tree.process_frame
		return _fail(test_name, "TestWorld missing ThirdPersonCamera or SpringArm3D.")
	cam_rig.set_follow_target(null)
	# Place rig 1.2 m in front of WallNorth (front face z=-9.5) and point SpringArm3D (+Z local) toward -Z (WallNorth).
	cam_rig.global_position = Vector3(0.0, 1.45, -8.3)
	cam_rig._target_yaw_rad = PI
	cam_rig._current_yaw_rad = PI
	cam_rig._target_pitch_rad = 0.0
	cam_rig._current_pitch_rad = 0.0
	cam_rig.yaw_pivot.rotation.y = PI
	cam_rig.pitch_pivot.rotation.x = 0.0

	for _i in range(5):
		await tree.physics_frame

	var hit_length: float = cam_rig.spring_arm.get_hit_length()
	var full_length: float = cam_rig.spring_arm.spring_length

	world.queue_free()
	await tree.process_frame
	await tree.process_frame

	if hit_length >= full_length - 0.5:
		return _fail(
			test_name,
			"SpringArm3D did not retract against WallNorth (hit_length=%s, full_length=%s)." % [
				str(hit_length), str(full_length)
			]
		)

	return _pass(test_name)


static func _pass(name: String) -> Dictionary:
	return {"name": name, "category": "integration", "status": "PASSED", "reason": ""}


static func _fail(name: String, reason: String) -> Dictionary:
	return {"name": name, "category": "integration", "status": "FAILED", "reason": reason}
