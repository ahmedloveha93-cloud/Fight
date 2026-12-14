class_name TestPlayerConfig
extends RefCounted

## Unit tests for PlayerController scene structure, movement constants, and speed curve.

const PLAYER_SCENE_PATH: String = "res://scenes/player/player.tscn"


static func run_all() -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	results.append(_test_player_scene_and_defaults())
	results.append(_test_speed_curve_walk_plateau_and_run())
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
	elif not is_equal_approx(player.walk_cruise_start, 0.45):
		err = "Expected walk_cruise_start = 0.45, got %s" % str(player.walk_cruise_start)
	elif not is_equal_approx(player.run_input_threshold, 0.78):
		err = "Expected run_input_threshold = 0.78, got %s" % str(player.run_input_threshold)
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


static func _test_speed_curve_walk_plateau_and_run() -> Dictionary:
	var test_name: String = "Player analog speed curve (creep -> steady walk -> run)"
	var packed: PackedScene = ResourceLoader.load(PLAYER_SCENE_PATH) as PackedScene
	if packed == null:
		return _fail(test_name, "Could not load " + PLAYER_SCENE_PATH)

	var player: PlayerController = packed.instantiate() as PlayerController
	var s_zero: float = player._map_analog_magnitude_to_speed(0.0)
	var s_half_creep: float = player._map_analog_magnitude_to_speed(0.225)
	var s_walk_start: float = player._map_analog_magnitude_to_speed(0.45)
	var s_walk_mid: float = player._map_analog_magnitude_to_speed(0.62)
	var s_walk_end: float = player._map_analog_magnitude_to_speed(0.78)
	var s_run_mid: float = player._map_analog_magnitude_to_speed(0.89)
	var s_run_max: float = player._map_analog_magnitude_to_speed(1.0)
	player.free()

	if not is_equal_approx(s_zero, 0.0):
		return _fail(test_name, "Speed at 0.0 must be 0.0, got %s" % str(s_zero))
	if absf(s_half_creep - 0.9) > 0.02:
		return _fail(test_name, "Speed at 0.225 expected ~0.9, got %s" % str(s_half_creep))
	if not is_equal_approx(s_walk_start, 1.8) or not is_equal_approx(s_walk_mid, 1.8) or not is_equal_approx(s_walk_end, 1.8):
		return _fail(
			test_name,
			"Walk plateau [0.45..0.78] must hold 1.8 m/s (got %s, %s, %s)." % [
				str(s_walk_start), str(s_walk_mid), str(s_walk_end)
			]
		)
	if absf(s_run_mid - 3.2) > 0.02:
		return _fail(test_name, "Mid-sprint speed at 0.89 expected ~3.2, got %s" % str(s_run_mid))
	if not is_equal_approx(s_run_max, 4.6):
		return _fail(test_name, "Max sprint speed at 1.0 expected 4.6, got %s" % str(s_run_max))

	return _pass(test_name)


static func _pass(name: String) -> Dictionary:
	return {"name": name, "category": "unit", "status": "PASSED", "reason": ""}


static func _fail(name: String, reason: String) -> Dictionary:
	return {"name": name, "category": "unit", "status": "FAILED", "reason": reason}
