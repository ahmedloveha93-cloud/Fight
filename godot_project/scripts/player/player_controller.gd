class_name PlayerController
extends CharacterBody3D

## Third-person CharacterBody3D controller supporting proportional touch joystick and desktop WASD.

@export_group("Movement Speeds")
@export var walk_speed: float = 1.8
@export var run_speed: float = 4.6
@export_range(0.1, 0.75, 0.05) var walk_cruise_start: float = 0.45
@export_range(0.1, 0.95, 0.05) var run_input_threshold: float = 0.78

@export_group("Acceleration & Turning")
@export var ground_acceleration: float = 9.5
@export var ground_deceleration: float = 12.0
@export var air_acceleration: float = 4.0
@export var turn_speed: float = 10.0

@export_group("Input & Physics")
@export_range(0.0, 0.5, 0.01) var input_dead_zone: float = 0.08
@export var gravity_multiplier: float = 1.0
@export var max_fall_speed: float = 30.0

@onready var camera_pivot_target: Node3D = $CameraPivotTarget

var _camera: ThirdPersonCamera = null
var _touch_controls: TouchControls = null
var _gravity: float = 9.8
var _input_direction_2d: Vector2 = Vector2.ZERO
var _target_move_speed: float = 0.0


func _ready() -> void:
	process_physics_priority = 0
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))


func _physics_process(delta: float) -> void:
	_apply_gravity(delta)
	_apply_movement(delta)
	move_and_slide()


func set_camera_node(camera_node: ThirdPersonCamera) -> void:
	_camera = camera_node


func set_touch_controls(controls: TouchControls) -> void:
	_touch_controls = controls


func get_camera_target() -> Node3D:
	return camera_pivot_target


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y = maxf(velocity.y - _gravity * gravity_multiplier * delta, -max_fall_speed)
	elif velocity.y < 0.0:
		velocity.y = 0.0


func _apply_movement(delta: float) -> void:
	_update_desired_movement_input()

	var move_dir_3d: Vector3 = Vector3.ZERO
	if _input_direction_2d != Vector2.ZERO:
		var horizontal_basis: Basis = _camera.get_horizontal_basis() if _camera != null else Basis.IDENTITY
		var cam_forward: Vector3 = -horizontal_basis.z
		var cam_right: Vector3 = horizontal_basis.x

		move_dir_3d = (cam_right * _input_direction_2d.x) + (cam_forward * -_input_direction_2d.y)
		move_dir_3d.y = 0.0
		if move_dir_3d.length_squared() > 0.0001:
			move_dir_3d = move_dir_3d.normalized()
			var desired_yaw: float = atan2(-move_dir_3d.x, -move_dir_3d.z)
			rotation.y = lerp_angle(rotation.y, desired_yaw, 1.0 - exp(-turn_speed * delta))

	var target_horizontal: Vector2 = Vector2(move_dir_3d.x, move_dir_3d.z) * _target_move_speed
	var current_horizontal: Vector2 = Vector2(velocity.x, velocity.z)

	var accel_rate: float
	if _target_move_speed > 0.0:
		accel_rate = ground_acceleration if is_on_floor() else air_acceleration
	else:
		accel_rate = ground_deceleration if is_on_floor() else air_acceleration

	var next_horizontal: Vector2 = current_horizontal.move_toward(target_horizontal, accel_rate * delta)
	velocity.x = next_horizontal.x
	velocity.z = next_horizontal.y


func _update_desired_movement_input() -> void:
	var touch_vector: Vector2 = Vector2.ZERO
	if _touch_controls != null:
		touch_vector = _touch_controls.get_move_vector()

	if touch_vector.length() > 0.001:
		var magnitude: float = clampf(touch_vector.length(), 0.0, 1.0)
		_input_direction_2d = touch_vector.normalized()
		_target_move_speed = _map_analog_magnitude_to_speed(magnitude)
		return

	var desktop_vector: Vector2 = Input.get_vector(
		"move_left",
		"move_right",
		"move_forward",
		"move_backward",
		input_dead_zone
	)
	if desktop_vector.length_squared() > 0.0001:
		_input_direction_2d = desktop_vector.normalized()
		_target_move_speed = run_speed if Input.is_action_pressed("sprint") else walk_speed
		return

	_input_direction_2d = Vector2.ZERO
	_target_move_speed = 0.0


func _map_analog_magnitude_to_speed(magnitude: float) -> float:
	var effective_walk_start: float = minf(walk_cruise_start, maxf(run_input_threshold - 0.05, 0.05))
	if magnitude <= effective_walk_start:
		var creep_t: float = magnitude / maxf(effective_walk_start, 0.01)
		return walk_speed * clampf(creep_t, 0.0, 1.0)

	if magnitude <= run_input_threshold:
		return walk_speed

	var run_t: float = (magnitude - run_input_threshold) / maxf(1.0 - run_input_threshold, 0.01)
	return lerpf(walk_speed, run_speed, clampf(run_t, 0.0, 1.0))
