class_name TestPerformanceSettings
extends RefCounted

## Unit tests verifying Phase 2 runtime application of 30 FPS cap,
## active Viewport 3D scaling, Mobile Renderer settings, TestWorld lighting/shadows,
## and true 2-second window behavior + zero-cost disable on PerfOverlay.

const WORLD_SCENE_PATH: String = "res://scenes/main/test_world.tscn"
const PERF_OVERLAY_SCENE_PATH: String = "res://scenes/debug/perf_overlay.tscn"


static func run_all(tree_root: Window) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	results.append(_test_runtime_fps_cap_and_viewport_scaling(tree_root))
	results.append(_test_world_runtime_cap_enforcement_and_lighting(tree_root))
	results.append(_test_perf_overlay_2s_window_and_disable(tree_root))
	return results


static func _test_runtime_fps_cap_and_viewport_scaling(tree_root: Window) -> Dictionary:
	var test_name: String = "Runtime 30 FPS cap, 60Hz physics, Mobile Renderer & active Viewport scaling"
	var max_fps_setting: int = int(ProjectSettings.get_setting("application/run/max_fps", 0))
	var physics_tps: int = int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second", 60))
	var renderer_main: String = str(ProjectSettings.get_setting("rendering/renderer/rendering_method", ""))
	var renderer_mobile: String = str(ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile", ""))
	var msaa_3d: int = int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d", -1))
	var etc2_astc: bool = bool(ProjectSettings.get_setting("rendering/textures/vram_compression/import_etc2_astc", false))
	var scale_mode_setting: int = int(ProjectSettings.get_setting("rendering/scaling_3d/mode", -1))
	var scale_val_setting: float = float(ProjectSettings.get_setting("rendering/scaling_3d/scale", 1.0))

	if max_fps_setting != 30:
		return _fail(test_name, "Expected application/run/max_fps = 30, got %s" % str(max_fps_setting))
	if Engine.max_fps != 30:
		return _fail(test_name, "Expected Engine.max_fps = 30 at runtime startup, got %s" % str(Engine.max_fps))
	if physics_tps != 60:
		return _fail(test_name, "Physics tick rate must remain 60 Hz, got %s" % str(physics_tps))
	if renderer_main != "mobile" or renderer_mobile != "mobile":
		return _fail(test_name, "Mobile renderer must be enabled (got main=%s, mobile=%s)" % [renderer_main, renderer_mobile])
	if msaa_3d != 0:
		return _fail(test_name, "MSAA 3D must remain disabled (0) for mobile, got %s" % str(msaa_3d))
	if not etc2_astc:
		return _fail(test_name, "ETC2/ASTC texture compression must remain enabled.")
	if scale_mode_setting != 0 or not is_equal_approx(scale_val_setting, 0.75):
		return _fail(test_name, "ProjectSettings scaling_3d expected mode=0, scale=0.75 (got mode=%s, scale=%s)" % [
			str(scale_mode_setting), str(scale_val_setting)
		])
	if tree_root.scaling_3d_mode != Viewport.SCALING_3D_MODE_BILINEAR:
		return _fail(test_name, "Runtime root Viewport.scaling_3d_mode expected BILINEAR (0), got %s" % str(tree_root.scaling_3d_mode))
	if not is_equal_approx(tree_root.scaling_3d_scale, 0.75):
		return _fail(test_name, "Runtime root Viewport.scaling_3d_scale expected 0.75, got %s" % str(tree_root.scaling_3d_scale))

	return _pass(test_name)


static func _test_world_runtime_cap_enforcement_and_lighting(tree_root: Window) -> Dictionary:
	var test_name: String = "TestWorld runtime FPS cap enforcement, single-pass shadow & clear ambient lighting"
	var prev_max_fps: int = Engine.max_fps
	var prev_root_camera: Camera3D = tree_root.get_camera_3d() if tree_root != null else null
	var prev_root_children: int = tree_root.get_child_count() if tree_root != null else 0

	var isolated_viewport: SubViewport = null
	var world: Node = null
	var err: String = ""

	if tree_root == null:
		err = "SceneTree root Window is null."
	else:
		var packed: Resource = ResourceLoader.load(WORLD_SCENE_PATH)
		if packed == null or not (packed is PackedScene):
			err = "Could not load " + WORLD_SCENE_PATH
		else:
			world = (packed as PackedScene).instantiate()
			if world == null:
				err = "Could not instantiate " + WORLD_SCENE_PATH

	if err.is_empty():
		# Temporarily perturb Engine.max_fps and verify TestWorld._ready() actively enforces 30 FPS at runtime.
		Engine.max_fps = 120

		# Isolate TestWorld inside a dedicated SubViewport so Camera3D.make_current(), WorldEnvironment,
		# and CanvasLayers never affect tree_root's active camera or World3D, while still triggering real _ready().
		isolated_viewport = SubViewport.new()
		isolated_viewport.own_world_3d = true
		isolated_viewport.size = Vector2i(320, 180)
		isolated_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

		tree_root.add_child(isolated_viewport)
		isolated_viewport.add_child(world)

		var enforced_max_fps: int = Engine.max_fps
		var root_camera_during_test: Camera3D = tree_root.get_camera_3d()
		var light: DirectionalLight3D = world.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
		var world_env: WorldEnvironment = world.get_node_or_null("WorldEnvironment") as WorldEnvironment
		var perf_overlay: Node = world.get_node_or_null("PerfOverlay")

		if enforced_max_fps != 30:
			err = "TestWorld._ready() failed to enforce Engine.max_fps = 30 (got %s)" % str(enforced_max_fps)
		elif root_camera_during_test != prev_root_camera:
			err = "TestWorld leaked Camera3D activation onto tree_root despite SubViewport isolation."
		elif light == null:
			err = "Missing DirectionalLight3D in TestWorld."
		elif light.directional_shadow_mode != DirectionalLight3D.SHADOW_ORTHOGONAL:
			err = "DirectionalLight3D must use SHADOW_ORTHOGONAL (single pass), got %s" % str(light.directional_shadow_mode)
		elif world_env == null or world_env.environment == null:
			err = "Missing WorldEnvironment or Environment resource."
		elif world_env.environment.ambient_light_source != Environment.AMBIENT_SOURCE_COLOR:
			err = "Environment ambient_light_source must be COLOR (2), got %s" % str(world_env.environment.ambient_light_source)
		elif world_env.environment.ambient_light_energy < 0.75:
			err = "Environment ambient_light_energy too dim (%s < 0.75)." % str(world_env.environment.ambient_light_energy)
		elif world_env.environment.ambient_light_color.get_luminance() < 0.40:
			err = "Environment ambient_light_color too dark (%s)." % str(world_env.environment.ambient_light_color)
		elif world_env.environment.reflected_light_source != Environment.REFLECTION_SOURCE_DISABLED:
			err = "Environment reflected_light_source must be DISABLED for mobile performance."
		elif world_env.environment.tonemap_mode != Environment.TONE_MAPPER_LINEAR:
			err = "Environment tonemap_mode expected LINEAR (0), got %s" % str(world_env.environment.tonemap_mode)
		elif perf_overlay == null or not (perf_overlay is PerfOverlay):
			err = "TestWorld missing toggleable PerfOverlay child."

	# Single-exit cleanup guaranteed across all execution paths (GDScript has no try/finally).
	if world != null and is_instance_valid(world):
		if world.get_parent() != null:
			world.get_parent().remove_child(world)
		world.free()
		world = null

	if isolated_viewport != null and is_instance_valid(isolated_viewport):
		if isolated_viewport.get_parent() != null:
			isolated_viewport.get_parent().remove_child(isolated_viewport)
		isolated_viewport.free()
		isolated_viewport = null

	Engine.max_fps = prev_max_fps

	if err.is_empty():
		if tree_root.get_camera_3d() != prev_root_camera:
			err = "tree_root active Camera3D changed after TestWorld cleanup."
		elif tree_root.get_child_count() != prev_root_children:
			err = "tree_root child count changed after TestWorld cleanup (%d -> %d)." % [
				prev_root_children, tree_root.get_child_count()
			]

	if not err.is_empty():
		return _fail(test_name, err)
	return _pass(test_name)


static func _test_perf_overlay_2s_window_and_disable(tree_root: Window) -> Dictionary:
	var test_name: String = "PerfOverlay 2s measurement window accuracy & zero-cost disable"
	var packed: Resource = ResourceLoader.load(PERF_OVERLAY_SCENE_PATH)
	if packed == null or not (packed is PackedScene):
		return _fail(test_name, "Could not load " + PERF_OVERLAY_SCENE_PATH)

	var overlay: PerfOverlay = (packed as PackedScene).instantiate() as PerfOverlay
	if overlay == null:
		return _fail(test_name, "PerfOverlay scene root must use PerfOverlay script.")

	tree_root.add_child(overlay)
	overlay.set_overlay_enabled(true)

	# Single sub-threshold sample must NOT report misleading spike FPS.
	overlay.record_frame_sample(5.0)
	var initial_snap: Dictionary = overlay.get_snapshot()

	# Fill a full 2-second window: 59 frames at 33.0ms (1.947s) + 2 over-budget frames at 40.0ms (total 2.027s, 61 frames).
	overlay.set_overlay_enabled(true)
	for _i in range(59):
		overlay.record_frame_sample(33.0)
	for _j in range(2):
		overlay.record_frame_sample(40.0)

	# Feed 1 extra frame in the NEXT window: completed 2s window stats must remain intact (not reset to 0/1).
	overlay.record_frame_sample(33.0)
	var completed_snap: Dictionary = overlay.get_snapshot()

	var proc_when_on: bool = overlay.is_processing()
	var panel_vis_on: bool = overlay.metrics_panel.visible if overlay.metrics_panel != null else false

	overlay.set_overlay_enabled(false)
	var proc_when_off: bool = overlay.is_processing()
	var panel_vis_off: bool = overlay.metrics_panel.visible if overlay.metrics_panel != null else true

	tree_root.remove_child(overlay)
	overlay.free()

	if float(initial_snap.get("fps", -1.0)) != 0.0 or int(initial_snap.get("window_frames", -1)) != 0:
		return _fail(test_name, "Single-frame sample emitted premature FPS instead of waiting for minimum window: %s" % str(initial_snap))
	if not bool(completed_snap.get("window_ready", false)):
		return _fail(test_name, "2-second window failed to mark window_ready after 2.027s of samples.")
	if int(completed_snap.get("window_frames", 0)) != 61 or int(completed_snap.get("over_budget_frames", 0)) != 2:
		return _fail(test_name, "Completed 2s window stats corrupted/reset on next frame: %s" % str(completed_snap))
	if float(completed_snap.get("fps", 0.0)) < 25.0 or float(completed_snap.get("fps", 0.0)) > 35.0:
		return _fail(test_name, "Completed 2s window FPS out of expected ~30 FPS range: %s" % str(completed_snap))
	if int(completed_snap.get("fps_cap", 0)) != 30:
		return _fail(test_name, "Expected fps_cap = 30, got %s" % str(completed_snap))
	if not proc_when_on or not panel_vis_on:
		return _fail(test_name, "PerfOverlay failed to activate processing and panel visibility.")
	if proc_when_off or panel_vis_off:
		return _fail(test_name, "PerfOverlay did not disable _process and hide panel when turned off.")

	return _pass(test_name)


static func _pass(name: String) -> Dictionary:
	return {"name": name, "category": "performance_config", "status": "PASSED", "reason": ""}


static func _fail(name: String, reason: String) -> Dictionary:
	return {"name": name, "category": "performance_config", "status": "FAILED", "reason": reason}
