class_name TestWorld
extends Node3D

## Wires the Phase 1 test scene dependencies cleanly between player, camera, and touch UI.

@onready var player: PlayerController = $Player
@onready var third_person_camera: ThirdPersonCamera = $ThirdPersonCamera
@onready var touch_controls: TouchControls = $TouchControls


func _ready() -> void:
	var configured_max_fps: int = int(ProjectSettings.get_setting("application/run/max_fps", 30))
	if configured_max_fps > 0 and Engine.max_fps != configured_max_fps:
		Engine.max_fps = configured_max_fps

	if player != null and third_person_camera != null:
		player.set_camera_node(third_person_camera)
		third_person_camera.set_follow_target(player.get_camera_target())
		third_person_camera.add_excluded_rid(player.get_rid())

	if player != null and touch_controls != null:
		player.set_touch_controls(touch_controls)

	if third_person_camera != null and touch_controls != null:
		third_person_camera.set_touch_controls(touch_controls)
