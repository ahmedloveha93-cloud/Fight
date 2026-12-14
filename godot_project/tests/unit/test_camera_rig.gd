class_name TestCameraRig
extends RefCounted

## Unit tests for ThirdPersonCamera scene hierarchy, SpringArm3D single-distance ownership, and pitch clamping.

const CAMERA_SCENE_PATH: String = "res://scenes/camera/third_person_camera.tscn"


static func run_all(tree_root: Window) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	results.append(_test_camera_hierarchy_and_zero_local_offset(tree_root))
	results.append(_test_camera_pitch_clamping_and_horizontal_basis(tree_root))
	return results


static func _test_camera_hierarchy_and_zero_local_offset(tree_root: Window) -> Dictionary:
	var test_name: String = "Camera hierarchy, SpringArm3D distance ownership & active Camera3D"
	var packed: Resource = ResourceLoader.load(CAMERA_SCENE_PATH)
	if packed == null or not (packed is PackedScene):
		return _fail(test_name, "Could not load " + CAMERA_SCENE_PATH)

	var cam_rig: ThirdPersonCamera = (packed as PackedScene).instantiate() as ThirdPersonCamera
	if cam_rig == null:
		return _fail(test_name, "Root node must use ThirdPersonCamera script.")

	tree_root.add_child(cam_rig)

	var err: String = ""
	if cam_rig.yaw_pivot == null or cam_rig.pitch_pivot == null or cam_rig.spring_arm == null or cam_rig.camera_3d == null:
		err = "Missing one or more required camera rig child nodes."
	elif not cam_rig.camera_3d.position.is_equal_approx(Vector3.ZERO):
		err = "Camera3D local position must be Vector3.ZERO so SpringArm3D alone owns distance (got %s)." % str(cam_rig.camera_3d.position)
	elif not is_equal_approx(cam_rig.spring_arm.spring_length, cam_rig.camera_distance):
		err = "SpringArm3D.spring_length (%s) does not match camera_distance (%s)." % [str(cam_rig.spring_arm.spring_length), str(cam_rig.camera_distance)]
	elif cam_rig.spring_arm.collision_mask != 1:
		err = "SpringArm3D collision_mask expected 1 (world geometry), got %s." % str(cam_rig.spring_arm.collision_mask)
	elif not cam_rig.camera_3d.current:
		err = "Camera3D must be marked current on initialization."

	tree_root.remove_child(cam_rig)
	cam_rig.free()

	if not err.is_empty():
		return _fail(test_name, err)
	return _pass(test_name)


static func _test_camera_pitch_clamping_and_horizontal_basis(tree_root: Window) -> Dictionary:
	var test_name: String = "Camera pitch clamping & horizontal basis stability"
	var packed: PackedScene = ResourceLoader.load(CAMERA_SCENE_PATH) as PackedScene
	if packed == null:
		return _fail(test_name, "Could not load " + CAMERA_SCENE_PATH)

	var cam_rig: ThirdPersonCamera = packed.instantiate() as ThirdPersonCamera
	if cam_rig == null:
		return _fail(test_name, "Root node must use ThirdPersonCamera script.")

	tree_root.add_child(cam_rig)

	var min_pitch_deg: float = cam_rig.min_pitch_degrees
	var max_pitch_deg: float = cam_rig.max_pitch_degrees

	# Simulate strong upward and downward mouse drags while right mouse action is not required via internal delta.
	cam_rig._mouse_drag_delta = Vector2(50.0, -5000.0)
	cam_rig._process_rotation(0.016)
	var upper_pitch_deg: float = rad_to_deg(cam_rig._target_pitch_rad)

	cam_rig._mouse_drag_delta = Vector2(0.0, 5000.0)
	for _i in range(10):
		cam_rig._mouse_drag_delta = Vector2(0.0, 120.0)
		cam_rig._process_rotation(0.016)
	var lower_pitch_deg: float = rad_to_deg(cam_rig._target_pitch_rad)

	var basis: Basis = cam_rig.get_horizontal_basis()

	tree_root.remove_child(cam_rig)
	cam_rig.free()

	if upper_pitch_deg > max_pitch_deg + 0.01:
		return _fail(test_name, "Upper pitch exceeded max_pitch_degrees: %s > %s" % [str(upper_pitch_deg), str(max_pitch_deg)])
	if lower_pitch_deg < min_pitch_deg - 0.01:
		return _fail(test_name, "Lower pitch fell below min_pitch_degrees: %s < %s" % [str(lower_pitch_deg), str(min_pitch_deg)])
	if absf(basis.z.y) > 0.0001 or absf(basis.x.y) > 0.0001:
		return _fail(test_name, "Horizontal basis leaked vertical Y component: %s" % str(basis))

	return _pass(test_name)


static func _pass(name: String) -> Dictionary:
	return {"name": name, "category": "unit", "status": "PASSED", "reason": ""}


static func _fail(name: String, reason: String) -> Dictionary:
	return {"name": name, "category": "unit", "status": "FAILED", "reason": reason}
