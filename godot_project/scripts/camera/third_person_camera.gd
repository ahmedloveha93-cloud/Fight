class_name ThirdPersonCamera
extends Node3D

## Smooth third-person orbit camera with collision avoidance and independent touch/mouse input.

@export_group("Follow")
@export var follow_target_offset: Vector3 = Vector3.ZERO
@export_range(1.0, 30.0, 0.5) var follow_smooth_speed: float = 14.0
@export_range(1.5, 10.0, 0.1) var camera_distance: float = 3.8:
	set(value):
		camera_distance = value
		_apply_camera_settings()

@export_group("Rotation")
@export_range(0.05, 1.5, 0.01) var touch_sensitivity: float = 0.22
@export_range(0.05, 1.5, 0.01) var mouse_sensitivity: float = 0.20
@export_range(0.1, 3.0, 0.05) var rotation_speed: float = 1.0
@export_range(1.0, 40.0, 0.5) var rotation_smooth_speed: float = 18.0
@export_range(-85.0, 0.0, 1.0) var min_pitch_degrees: float = -55.0:
	set(value):
		min_pitch_degrees = value
		_update_pitch_bounds_cache()
@export_range(0.0, 85.0, 1.0) var max_pitch_degrees: float = 35.0:
	set(value):
		max_pitch_degrees = value
		_update_pitch_bounds_cache()
@export var invert_y: bool = false

@export_group("Comfort & Collision")
@export var max_input_delta_pixels: float = 120.0
@export_range(0.05, 0.5, 0.01) var collision_margin: float = 0.12:
	set(value):
		collision_margin = value
		_apply_camera_settings()

@onready var yaw_pivot: Node3D = $YawPivot
@onready var pitch_pivot: Node3D = $YawPivot/PitchPivot
@onready var spring_arm: SpringArm3D = $YawPivot/PitchPivot/SpringArm3D
@onready var camera_3d: Camera3D = $YawPivot/PitchPivot/SpringArm3D/Camera3D

var _follow_target: Node3D = null
var _touch_controls: TouchControls = null

var _target_yaw_rad: float = 0.0
var _target_pitch_rad: float = deg_to_rad(-18.0)
var _current_yaw_rad: float = 0.0
var _current_pitch_rad: float = deg_to_rad(-18.0)
var _min_pitch_rad: float = deg_to_rad(-55.0)
var _max_pitch_rad: float = deg_to_rad(35.0)
var _mouse_drag_delta: Vector2 = Vector2.ZERO


func _ready() -> void:
	# Ensure camera follow and pivot rotation execute after PlayerController physics movement.
	process_physics_priority = 10
	_update_pitch_bounds_cache()
	_apply_camera_settings()
	if camera_3d != null:
		camera_3d.position = Vector3.ZERO
		camera_3d.make_current()
	_current_yaw_rad = _target_yaw_rad
	_current_pitch_rad = _target_pitch_rad
	yaw_pivot.rotation.y = _current_yaw_rad
	pitch_pivot.rotation.x = _current_pitch_rad


func _input(event: InputEvent) -> void:
	# Desktop testing: rotate only while right mouse button is actively dragged.
	if event is InputEventMouseButton:
		var mouse_button := event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_RIGHT and not mouse_button.pressed:
			_mouse_drag_delta = Vector2.ZERO
	elif event is InputEventMouseMotion:
		if Input.is_action_pressed("camera_rotate_hold"):
			var mouse_motion := event as InputEventMouseMotion
			_mouse_drag_delta += mouse_motion.relative


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_mouse_drag_delta = Vector2.ZERO


func _physics_process(delta: float) -> void:
	_process_rotation(delta)
	_process_follow(delta)


func set_follow_target(target: Node3D) -> void:
	_follow_target = target
	if _follow_target != null and is_inside_tree():
		global_position = _follow_target.global_position + follow_target_offset


func set_touch_controls(controls: TouchControls) -> void:
	_touch_controls = controls


func add_excluded_rid(rid: RID) -> void:
	if spring_arm != null and rid.is_valid():
		spring_arm.add_excluded_object(rid)


func get_horizontal_basis() -> Basis:
	if yaw_pivot != null and yaw_pivot.is_inside_tree():
		return Basis(Vector3.UP, yaw_pivot.global_rotation.y)
	return Basis(Vector3.UP, _current_yaw_rad)


func _update_pitch_bounds_cache() -> void:
	_min_pitch_rad = deg_to_rad(minf(min_pitch_degrees, max_pitch_degrees))
	_max_pitch_rad = deg_to_rad(maxf(min_pitch_degrees, max_pitch_degrees))


func _apply_camera_settings() -> void:
	if spring_arm != null:
		if not is_equal_approx(spring_arm.spring_length, camera_distance):
			spring_arm.spring_length = camera_distance
		if not is_equal_approx(spring_arm.margin, collision_margin):
			spring_arm.margin = collision_margin


func _process_rotation(delta: float) -> void:
	var mouse_delta: Vector2 = _mouse_drag_delta.limit_length(max_input_delta_pixels)
	_mouse_drag_delta = Vector2.ZERO

	var touch_delta: Vector2 = Vector2.ZERO
	if _touch_controls != null:
		touch_delta = _touch_controls.consume_camera_drag_delta().limit_length(max_input_delta_pixels)

	var yaw_degrees: float = (touch_delta.x * touch_sensitivity + mouse_delta.x * mouse_sensitivity) * rotation_speed
	var pitch_degrees: float = (touch_delta.y * touch_sensitivity + mouse_delta.y * mouse_sensitivity) * rotation_speed
	if invert_y:
		pitch_degrees = -pitch_degrees

	_target_yaw_rad -= deg_to_rad(yaw_degrees)
	_target_pitch_rad = clampf(_target_pitch_rad - deg_to_rad(pitch_degrees), _min_pitch_rad, _max_pitch_rad)

	var rot_alpha: float = 1.0 - exp(-rotation_smooth_speed * delta)
	_current_yaw_rad = lerp_angle(_current_yaw_rad, _target_yaw_rad, rot_alpha)
	_current_pitch_rad = lerpf(_current_pitch_rad, _target_pitch_rad, rot_alpha)

	yaw_pivot.rotation.y = _current_yaw_rad
	pitch_pivot.rotation.x = _current_pitch_rad


func _process_follow(delta: float) -> void:
	if _follow_target == null:
		return

	var desired_position: Vector3 = _follow_target.global_position + follow_target_offset
	var follow_alpha: float = 1.0 - exp(-follow_smooth_speed * delta)
	global_position = global_position.lerp(desired_position, follow_alpha)
