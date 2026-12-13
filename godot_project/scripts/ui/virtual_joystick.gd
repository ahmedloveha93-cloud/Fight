class_name VirtualJoystick
extends Control

## Floating virtual joystick rendered at the touch origin on the left half of the screen.

@export_group("Behavior")
@export_range(30.0, 220.0, 1.0) var max_radius: float = 90.0
@export_range(0.0, 0.8, 0.01) var dead_zone: float = 0.15
@export var hide_when_inactive: bool = true

@export_group("Appearance")
@export_range(12.0, 80.0, 1.0) var knob_radius: float = 34.0
@export var base_color: Color = Color(1.0, 1.0, 1.0, 0.18)
@export var border_color: Color = Color(1.0, 1.0, 1.0, 0.45)
@export var dead_zone_color: Color = Color(1.0, 1.0, 1.0, 0.18)
@export var knob_color: Color = Color(0.85, 0.95, 0.95, 0.72)

var _active: bool = false
var _origin: Vector2 = Vector2.ZERO
var _knob_position: Vector2 = Vector2.ZERO
var _output: Vector2 = Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	queue_redraw()


func begin_touch(screen_position: Vector2) -> void:
	_active = true
	_origin = screen_position
	_knob_position = screen_position
	_output = Vector2.ZERO
	queue_redraw()


func update_touch(screen_position: Vector2) -> void:
	if not _active:
		return

	var offset: Vector2 = screen_position - _origin
	var distance: float = offset.length()
	var effective_radius: float = maxf(max_radius, 1.0)

	if distance > effective_radius:
		offset = offset.normalized() * effective_radius
		distance = effective_radius

	_knob_position = _origin + offset

	var normalized_distance: float = clampf(distance / effective_radius, 0.0, 1.0)
	if normalized_distance <= dead_zone:
		_output = Vector2.ZERO
	else:
		# Remap displacement outside the dead zone smoothly from 0.0 to 1.0.
		var remapped_magnitude: float = (normalized_distance - dead_zone) / maxf(1.0 - dead_zone, 0.001)
		_output = offset.normalized() * clampf(remapped_magnitude, 0.0, 1.0)

	queue_redraw()


func end_touch() -> void:
	_active = false
	_origin = Vector2.ZERO
	_knob_position = Vector2.ZERO
	_output = Vector2.ZERO
	queue_redraw()


func get_output() -> Vector2:
	return _output


func is_active() -> bool:
	return _active


func _draw() -> void:
	if not _active and hide_when_inactive:
		return

	var draw_origin: Vector2 = _origin
	var draw_knob: Vector2 = _knob_position
	if not _active:
		draw_origin = Vector2(max_radius + 48.0, size.y - max_radius - 48.0)
		draw_knob = draw_origin

	draw_circle(draw_origin, max_radius, base_color)
	draw_arc(draw_origin, max_radius, 0.0, TAU, 48, border_color, 2.5, true)

	if dead_zone > 0.0:
		draw_arc(draw_origin, max_radius * dead_zone, 0.0, TAU, 32, dead_zone_color, 1.5, true)

	draw_circle(draw_knob, knob_radius, knob_color)
