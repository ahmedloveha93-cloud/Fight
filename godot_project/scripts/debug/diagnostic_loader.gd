extends Node

## Phase 3 bootstrapper that loads the real industrial_zone_world.tscn
## and displays each startup stage on screen to isolate black-screen failures.

const MAIN_SCENE_PATH: String = "res://scenes/main/industrial_zone_world.tscn"

@onready var error_backdrop: ColorRect = $DiagnosticOverlay/ErrorBackdrop
@onready var status_panel: PanelContainer = $DiagnosticOverlay/StatusPanel
@onready var status_label: Label = $DiagnosticOverlay/StatusPanel/MarginContainer/StatusLabel

var _lines: PackedStringArray = PackedStringArray()


func _ready() -> void:
	if error_backdrop != null:
		error_backdrop.visible = false

	_append_line("[OK] 1. App started")
	_append_line("     OS: %s | Renderer: %s" % [
		OS.get_name(),
		str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "unknown"))
	])
	_append_line("     GPU: %s" % RenderingServer.get_video_adapter_name())

	call_deferred("_run_diagnostic_stages")


func _run_diagnostic_stages() -> void:
	if not ResourceLoader.exists(MAIN_SCENE_PATH):
		_fail_stage("2. Main scene missing at: " + MAIN_SCENE_PATH)
		return

	var loaded_resource: Resource = ResourceLoader.load(MAIN_SCENE_PATH)
	if loaded_resource == null or not (loaded_resource is PackedScene):
		_fail_stage("2. Failed to load PackedScene: " + MAIN_SCENE_PATH)
		return

	var world_instance: Node = (loaded_resource as PackedScene).instantiate()
	if world_instance == null:
		_fail_stage("2. Failed to instantiate: " + MAIN_SCENE_PATH)
		return

	add_child(world_instance)
	_append_line("[OK] 2. Main scene loaded")

	# Wait one frame so TestWorld._ready() and all child _ready() callbacks finish.
	await get_tree().process_frame

	var player: Node = world_instance.get_node_or_null("Player")
	if player == null or not (player is CharacterBody3D) or not player.is_inside_tree():
		_fail_stage("3. Player creation/tree check failed")
		return
	_append_line("[OK] 3. Player created")

	var cam_rig: Node = world_instance.get_node_or_null("ThirdPersonCamera")
	var cam: Camera3D = world_instance.get_node_or_null(
		"ThirdPersonCamera/YawPivot/PitchPivot/SpringArm3D/Camera3D"
	) as Camera3D
	var active_cam: Camera3D = get_viewport().get_camera_3d()
	if cam_rig == null or cam == null or not cam.current or active_cam != cam:
		_fail_stage(
			"4. Camera activation failed (rig=%s, cam=%s, current=%s, active=%s)" % [
				str(cam_rig != null),
				str(cam != null),
				str(cam.current if cam != null else false),
				str(active_cam.name if active_cam != null else "null")
			]
		)
		return
	_append_line("[OK] 4. Camera activated")

	var missing_world_nodes: PackedStringArray = PackedStringArray()
	for node_path in ["EnvironmentGeometry/Ground", "WorldEnvironment", "DirectionalLight3D", "TouchControls"]:
		var node: Node = world_instance.get_node_or_null(node_path)
		if node == null or not node.is_inside_tree():
			missing_world_nodes.append(node_path)

	if not missing_world_nodes.is_empty():
		_fail_stage("5. Missing world elements: " + ", ".join(missing_world_nodes))
		return
	_append_line("[OK] 5. World elements loaded")


func _append_line(line: String) -> void:
	_lines.append(line)
	if status_label != null:
		status_label.text = "\n".join(_lines)
	print("[DIAGNOSTIC] ", line)


func _fail_stage(message: String) -> void:
	_lines.append("[FAIL] " + message)
	if error_backdrop != null:
		error_backdrop.visible = true
	if status_label != null:
		status_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35, 1.0))
		status_label.text = "\n".join(_lines)
	push_error("[DIAGNOSTIC] " + message)
