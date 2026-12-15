class_name TestVerticalSlice
extends RefCounted

## Phase 3C Environment-First integration tests verifying the Vertical Slice:
## real glTF geometry (zero PrimitiveMesh), Filmic + fog + mobile lighting budget,
## Engine.max_fps=30 preservation, decoupled Player VisualMesh + CharacterVisualMount
## without mutating player.tscn/TestWorld, unobstructed routes, building collision,
## and 4-wall physics containment.

const VERTICAL_SLICE_WORLD_SCENE_PATH: String = "res://scenes/main/vertical_slice_world.tscn"
const BASE_TEST_WORLD_SCENE_PATH: String = "res://scenes/main/test_world.tscn"
const MAX_BUILDING_COLLISION_FRAMES: int = 300
const MAX_WEST_BYPASS_FRAMES: int = 120

const REQUIRED_GROUPS: Array[String] = [
	"Ground",
	"SurfaceDetails",
	"Decals",
	"OvergrowthWeeds",
	"Perimeter",
	"SubstationBuilding",
	"SubstationBuildingVisual",
	"PowerSubstationYard",
	"MainRoadZone",
	"StorytellingProps",
	"ZoneAnchors"
]

const EXPECTED_ANCHORS: Dictionary = {
	"PlayerEntrySpawn": Vector3(0.0, 0.0, 10.8),
	"RoadCheckpointHero": Vector3(-2.8, 0.0, 8.2),
	"SubstationFrontDoor": Vector3(7.5, 0.0, -2.5),
	"SubstationGarageBay": Vector3(3.0, 0.0, -2.5),
	"GeneratorPadApproach": Vector3(-6.2, 0.0, -2.0),
	"TransformerYardWest": Vector3(-8.0, 0.0, -8.0)
}


static func run_all(tree: SceneTree) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	results.append(_test_vertical_slice_assets_lighting_and_player_decoupling(tree))
	results.append(await _test_vertical_slice_navigation_and_building_collision(tree))
	results.append(await _test_vertical_slice_perimeter_containment(tree))
	return results


static func _test_vertical_slice_assets_lighting_and_player_decoupling(tree: SceneTree) -> Dictionary:
	var test_name: String = "VerticalSlice real glTF assets (0 PrimitiveMesh), mobile lighting budget & decoupled Player mount"
	var tree_root: Window = tree.root if tree != null else null
	var prev_max_fps: int = Engine.max_fps
	var prev_root_camera: Camera3D = tree_root.get_camera_3d() if tree_root != null else null
	var prev_root_children: int = tree_root.get_child_count() if tree_root != null else 0

	var isolated_viewport: SubViewport = null
	var world: VerticalSliceWorld = null
	var base_world: TestWorld = null
	var err: String = ""

	if tree_root == null:
		err = "SceneTree root Window is null."
	else:
		var packed: PackedScene = ResourceLoader.load(VERTICAL_SLICE_WORLD_SCENE_PATH) as PackedScene
		if packed == null:
			err = "Could not load " + VERTICAL_SLICE_WORLD_SCENE_PATH
		else:
			var raw: Node = packed.instantiate()
			world = raw as VerticalSliceWorld
			if world == null:
				if raw != null:
					raw.free()
				err = "Root of vertical_slice_world.tscn must be VerticalSliceWorld."

	if err.is_empty():
		Engine.max_fps = 120

		isolated_viewport = SubViewport.new()
		isolated_viewport.own_world_3d = true
		isolated_viewport.size = Vector2i(320, 180)
		isolated_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

		tree_root.add_child(isolated_viewport)
		isolated_viewport.add_child(world)

		var light: DirectionalLight3D = world.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
		var world_env: WorldEnvironment = world.get_node_or_null("WorldEnvironment") as WorldEnvironment
		var probe: ReflectionProbe = world.get_node_or_null("ReflectionProbe") as ReflectionProbe
		var env_geo: Node3D = world.get_node_or_null("EnvironmentGeometry") as Node3D
		var configured_fps_cap: int = int(ProjectSettings.get_setting("application/run/max_fps", 30))

		if Engine.max_fps != configured_fps_cap:
			err = "VerticalSliceWorld._ready() failed to enforce configured Engine.max_fps=%d (got %s)." % [
				configured_fps_cap, str(Engine.max_fps)
			]
		elif tree_root.get_camera_3d() != prev_root_camera:
			err = "VerticalSlice Camera3D leaked onto tree_root during isolated verification."
		elif light == null or light.directional_shadow_mode != DirectionalLight3D.SHADOW_ORTHOGONAL:
			err = "VerticalSlice DirectionalLight3D missing or not using SHADOW_ORTHOGONAL."
		elif light.directional_shadow_max_distance > 35.0:
			err = "Directional shadow max distance exceeds mobile budget (%s > 35.0)." % str(light.directional_shadow_max_distance)
		elif world_env == null or world_env.environment == null:
			err = "VerticalSlice missing WorldEnvironment or Environment."
		elif world_env.environment.tonemap_mode != Environment.TONE_MAPPER_FILMIC:
			err = "VerticalSlice must use TONE_MAPPER_FILMIC (2), got %s." % str(world_env.environment.tonemap_mode)
		elif not world_env.environment.fog_enabled:
			err = "VerticalSlice Environment must enable atmospheric depth fog."
		elif probe == null or probe.update_mode != ReflectionProbe.UPDATE_ONCE or probe.box_projection:
			err = "VerticalSlice ReflectionProbe missing or not configured as static UPDATE_ONCE without box_projection."
		elif env_geo == null:
			err = "VerticalSlice missing EnvironmentGeometry (vertical_slice_substation.tscn)."

		if err.is_empty():
			var omni_nodes: Array[Node] = world.find_children("*", "OmniLight3D", true, false)
			if omni_nodes.size() > 2:
				err = "Excessive OmniLight3D count (%d > 2) for mobile budget." % omni_nodes.size()
			else:
				for light_node in omni_nodes:
					var omni: OmniLight3D = light_node as OmniLight3D
					if omni.shadow_enabled:
						err = "Local OmniLight3D '%s' must keep shadow_enabled = false for Mali-G71." % str(omni.name)
						break

		if err.is_empty():
			if world.player == null:
				err = "VerticalSlice missing Player."
			else:
				var visual_mesh: Node3D = world.player.get_node_or_null("VisualMesh") as Node3D
				var facing: Node3D = world.player.get_node_or_null("FacingIndicator") as Node3D
				if visual_mesh == null or visual_mesh.visible:
					err = "VerticalSlice must hide primitive Player/VisualMesh cleanly."
				elif facing == null or facing.visible:
					err = "VerticalSlice must hide primitive Player/FacingIndicator cleanly."
				elif world.character_visual_mount == null or world.character_visual_mount.get_parent() != world.player:
					err = "VerticalSlice must create Player/CharacterVisualMount integration hook."

		# Ensure base TestWorld / player.tscn remains visually untouched.
		if err.is_empty():
			var base_packed: PackedScene = ResourceLoader.load(BASE_TEST_WORLD_SCENE_PATH) as PackedScene
			if base_packed == null:
				err = "Could not load base " + BASE_TEST_WORLD_SCENE_PATH
			else:
				base_world = base_packed.instantiate() as TestWorld
				if base_world == null or base_world.get_node_or_null("Player/VisualMesh") == null:
					err = "Base TestWorld failed integrity check."
				else:
					var base_vis: Node3D = base_world.get_node_or_null("Player/VisualMesh") as Node3D
					if not base_vis.visible:
						err = "Base TestWorld Player/VisualMesh was altered (expected visible = true)."

		if err.is_empty():
			var mesh_nodes: Array[Node] = env_geo.find_children("*", "MeshInstance3D", true, false)
			var multimesh_nodes: Array[Node] = env_geo.find_children("*", "MultiMeshInstance3D", true, false)
			if mesh_nodes.size() < 40:
				err = "Unexpectedly low real-asset MeshInstance3D count in VerticalSlice (%d)." % mesh_nodes.size()
			elif multimesh_nodes.size() < 4:
				err = "VerticalSliceBatcher expected >= 4 MultiMeshInstance3D batches (got %d)." % multimesh_nodes.size()
			else:
				for node in mesh_nodes:
					var mi: MeshInstance3D = node as MeshInstance3D
					if mi.mesh == null:
						err = "VerticalSlice MeshInstance3D '%s' has null mesh." % str(mi.name)
						break
					if mi.mesh is PrimitiveMesh:
						err = "Forbidden PrimitiveMesh found in VerticalSlice environment: '%s'." % str(mi.name)
						break
					if mi.get_active_material(0) == null:
						err = "VerticalSlice MeshInstance3D '%s' has null active material." % str(mi.name)
						break
				if err.is_empty():
					for mm_node in multimesh_nodes:
						var mmi: MultiMeshInstance3D = mm_node as MultiMeshInstance3D
						if mmi.multimesh == null or mmi.multimesh.mesh == null:
							err = "VerticalSlice MultiMeshInstance3D '%s' has null multimesh/mesh." % str(mmi.name)
							break
						if mmi.multimesh.mesh is PrimitiveMesh:
							err = "Forbidden PrimitiveMesh in VerticalSlice MultiMeshInstance3D '%s'." % str(mmi.name)
							break
						if mmi.multimesh.instance_count <= 0:
							err = "Empty MultiMeshInstance3D '%s' (instance_count=0)." % str(mmi.name)
							break
						if mmi.material_override == null and mmi.multimesh.mesh.surface_get_material(0) == null:
							err = "VerticalSlice MultiMeshInstance3D '%s' has null surface material." % str(mmi.name)
							break

		if err.is_empty():
			for group_name in REQUIRED_GROUPS:
				if env_geo.get_node_or_null(group_name) == null:
					err = "Missing VerticalSlice zone group: " + group_name
					break
			if err.is_empty():
				var lines_node: Node = env_geo.get_node_or_null("PowerSubstationYard/OverheadPowerLines")
				if lines_node == null or lines_node.get_child_count() < 2:
					err = "Missing PowerSubstationYard/OverheadPowerLines catenary spans."

		if err.is_empty():
			var ground_col: CollisionShape3D = env_geo.get_node_or_null("Ground/CollisionShape3D") as CollisionShape3D
			var ground_box: BoxShape3D = ground_col.shape as BoxShape3D if ground_col != null else null
			var anchors_root: Node = env_geo.get_node_or_null("ZoneAnchors")
			if ground_box == null or anchors_root == null:
				err = "Missing Ground BoxShape3D or ZoneAnchors."
			else:
				var half_x: float = ground_box.size.x * 0.5
				var half_z: float = ground_box.size.z * 0.5
				for anchor_name in EXPECTED_ANCHORS.keys():
					var expected_pos: Vector3 = EXPECTED_ANCHORS[anchor_name] as Vector3
					var marker: Marker3D = anchors_root.get_node_or_null(str(anchor_name)) as Marker3D
					if marker == null:
						err = "Missing ZoneAnchors Marker3D: " + str(anchor_name)
						break
					var pos: Vector3 = marker.global_position
					if absf(pos.x) >= half_x or absf(pos.z) >= half_z:
						err = "Anchor %s outside Ground bounds: %s" % [str(anchor_name), str(pos)]
						break
					if pos.distance_to(expected_pos) > 0.05:
						err = "Anchor %s drifted (%s != %s)." % [str(anchor_name), str(pos), str(expected_pos)]
						break
				if err.is_empty():
					for tac_anchor in ["StealthNorthAlley", "StealthEastFlank", "NoiseHubGenerator", "RooftopVantage"]:
						var tm: Marker3D = anchors_root.get_node_or_null(tac_anchor) as Marker3D
						if tm == null:
							err = "Missing tactical ZoneAnchors Marker3D: " + tac_anchor
							break

		if err.is_empty():
			var spawn_marker: Marker3D = env_geo.get_node_or_null("ZoneAnchors/PlayerEntrySpawn") as Marker3D
			if world.player.global_position.distance_to(spawn_marker.global_position) > 0.5:
				err = "Player spawn %s does not match PlayerEntrySpawn %s." % [
					str(world.player.global_position), str(spawn_marker.global_position)
				]

	if base_world != null and is_instance_valid(base_world):
		base_world.free()
		base_world = null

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
			err = "tree_root active Camera3D changed after VerticalSlice cleanup."
		elif tree_root.get_child_count() != prev_root_children:
			err = "tree_root child count changed after VerticalSlice cleanup (%d -> %d)." % [
				prev_root_children, tree_root.get_child_count()
			]

	if not err.is_empty():
		return _fail(test_name, err)
	return _pass(test_name)


static func _test_vertical_slice_navigation_and_building_collision(tree: SceneTree) -> Dictionary:
	var test_name: String = "VerticalSlice WALK/RUN navigation, West yard bypass & SubstationBuilding collision"
	var packed: PackedScene = ResourceLoader.load(VERTICAL_SLICE_WORLD_SCENE_PATH) as PackedScene
	if packed == null:
		return _fail(test_name, "Could not load " + VERTICAL_SLICE_WORLD_SCENE_PATH)

	var raw_inst: Node = packed.instantiate()
	var world: VerticalSliceWorld = raw_inst as VerticalSliceWorld
	if world == null:
		if raw_inst != null:
			raw_inst.free()
		return _fail(test_name, "Root of vertical_slice_world.tscn must be VerticalSliceWorld.")

	tree.root.add_child(world)
	await tree.process_frame
	for _i in range(4):
		await tree.physics_frame

	var player: PlayerController = world.player
	var cam_rig: ThirdPersonCamera = world.third_person_camera
	var controls: TouchControls = world.touch_controls
	var env_geo: Node3D = world.get_node_or_null("EnvironmentGeometry") as Node3D
	var err: String = ""

	if player == null or cam_rig == null or controls == null or env_geo == null:
		err = "VerticalSlice missing Player, ThirdPersonCamera, TouchControls, or EnvironmentGeometry."
	elif not player.is_on_floor():
		err = "Player did not settle onto VerticalSlice Ground (y=%s)." % str(player.global_position.y)

	var bldg_body: StaticBody3D = env_geo.get_node_or_null("SubstationBuilding") as StaticBody3D if err.is_empty() else null
	var bldg_col: CollisionShape3D = env_geo.get_node_or_null("SubstationBuilding/CollisionShape3D") as CollisionShape3D if err.is_empty() else null
	var bldg_box: BoxShape3D = bldg_col.shape as BoxShape3D if bldg_col != null else null
	var player_col: CollisionShape3D = player.get_node_or_null("CollisionShape3D") as CollisionShape3D if player != null else null
	var player_cap: CapsuleShape3D = player_col.shape as CapsuleShape3D if player_col != null else null

	if err.is_empty() and (bldg_body == null or bldg_box == null or player_cap == null):
		err = "Missing SubstationBuilding StaticBody3D/BoxShape3D or Player CapsuleShape3D."

	var joy_origin: Vector2 = Vector2.ZERO
	var joy_drag_radius: float = 0.0
	if err.is_empty():
		var joy_layout: Dictionary = _compute_safe_joystick_touch(controls)
		if not bool(joy_layout.get("ok", false)):
			err = str(joy_layout.get("error", "Could not compute safe joystick touch coordinate."))
		else:
			joy_origin = joy_layout["origin"] as Vector2
			joy_drag_radius = float(joy_layout["drag_radius"])

	var bldg_south_face_z: float = 0.0
	var expected_contact_z: float = 0.0
	var telemetry_pos: Vector3 = player.global_position if player != null else Vector3.ZERO
	var telemetry_vz: float = player.velocity.z if player != null else 0.0
	var telemetry_remaining_contact: float = 0.0
	var telemetry_remaining_face: float = 0.0
	var telemetry_run_frames: int = 0
	var telemetry_total_frames: int = 0
	var telemetry_peak_run_speed: float = 0.0
	var telemetry_on_wall: bool = false
	var telemetry_collider: String = "none"
	var west_bypass_frames: int = 0

	if err.is_empty():
		bldg_south_face_z = bldg_col.global_position.z + bldg_box.size.z * 0.5
		expected_contact_z = bldg_south_face_z + player_cap.radius

		var joy_press := InputEventScreenTouch.new()
		joy_press.index = 0
		joy_press.pressed = true
		joy_press.position = joy_origin
		controls._input(joy_press)

		var joy_up := InputEventScreenDrag.new()
		joy_up.index = 0
		joy_up.position = joy_origin + Vector2(0.0, -joy_drag_radius)
		controls._input(joy_up)

		var z_start: float = player.global_position.z
		for _i in range(45):
			await tree.physics_frame
			telemetry_total_frames += 1

		var walk_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
		if z_start - player.global_position.z < 0.7:
			err = "Player did not walk North along central roadway (z=%s)." % str(player.global_position.z)
		elif walk_speed < player.walk_speed * 0.80 or walk_speed > player.walk_speed * 1.18:
			err = "VerticalSlice WALK speed outside %.2f m/s band (got %.3f)." % [player.walk_speed, walk_speed]

		telemetry_pos = player.global_position
		telemetry_vz = player.velocity.z
		telemetry_remaining_contact = maxf(0.0, player.global_position.z - expected_contact_z)
		telemetry_remaining_face = maxf(0.0, player.global_position.z - bldg_south_face_z)
		telemetry_on_wall = player.is_on_wall()

	if err.is_empty():
		var run_center: Vector2 = controls.run_button.get_global_rect().get_center()
		var run_press := InputEventScreenTouch.new()
		run_press.index = 1
		run_press.pressed = true
		run_press.position = run_center
		controls._input(run_press)

		var run_release := InputEventScreenTouch.new()
		run_release.index = 1
		run_release.pressed = false
		run_release.position = run_center
		controls._input(run_release)

		var min_allowed_z: float = expected_contact_z - 0.10
		var hit_substation_collider: bool = false
		var collided_with_building: bool = false
		var equivalent_stop_frames: int = 0

		for frame_idx in range(1, MAX_BUILDING_COLLISION_FRAMES + 1):
			await tree.physics_frame
			telemetry_run_frames = frame_idx
			telemetry_total_frames += 1

			var horiz_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
			if horiz_speed > telemetry_peak_run_speed:
				telemetry_peak_run_speed = horiz_speed

			if player.global_position.z < min_allowed_z:
				break

			var hit_building_slide: bool = false
			for slide_idx in range(player.get_slide_collision_count()):
				var col: KinematicCollision3D = player.get_slide_collision(slide_idx)
				if col == null:
					continue
				if col.get_normal().z > 0.5:
					var collider: Object = col.get_collider()
					telemetry_collider = str((collider as Node).name) if collider is Node else str(collider)
					if collider == bldg_body:
						hit_building_slide = true
						hit_substation_collider = true
						break

			var near_building_face: bool = player.global_position.z <= expected_contact_z + 0.15
			if hit_building_slide and player.is_on_wall() and near_building_face:
				collided_with_building = true
				break

			if hit_substation_collider and near_building_face and absf(player.velocity.z) <= 0.20:
				equivalent_stop_frames += 1
				if equivalent_stop_frames >= 3:
					collided_with_building = true
					break
			else:
				equivalent_stop_frames = 0

		if collided_with_building:
			for _settle in range(2):
				await tree.physics_frame
				telemetry_run_frames += 1
				telemetry_total_frames += 1
				if player.global_position.z < min_allowed_z:
					break

		telemetry_pos = player.global_position
		telemetry_vz = player.velocity.z
		telemetry_remaining_contact = maxf(0.0, player.global_position.z - expected_contact_z)
		telemetry_remaining_face = maxf(0.0, player.global_position.z - bldg_south_face_z)
		telemetry_on_wall = player.is_on_wall()

		if not controls.is_run_mode_active() or telemetry_peak_run_speed < player.run_speed * 0.85:
			err = "VerticalSlice RUN mode speed check failed (active=%s, peak_speed=%.3f, target=%.2f, pos=%s, remaining=%.3fm, frames=%d)." % [
				str(controls.is_run_mode_active()), telemetry_peak_run_speed, player.run_speed,
				str(telemetry_pos), telemetry_remaining_contact, telemetry_run_frames
			]
		elif player.global_position.z < min_allowed_z:
			err = "Player penetrated SubstationBuilding! pos=%s (min_allowed_z=%.3f, remaining=%.3fm, frames=%d, collider=%s)." % [
				str(telemetry_pos), min_allowed_z, telemetry_remaining_contact, telemetry_run_frames, telemetry_collider
			]
		elif not hit_substation_collider or not collided_with_building:
			err = "Player did not collide cleanly with SubstationBuilding collider within %d run frames (pos=%s, vz=%.3f, remaining=%.3fm, on_wall=%s, collider=%s)." % [
				MAX_BUILDING_COLLISION_FRAMES, str(telemetry_pos), telemetry_vz,
				telemetry_remaining_contact, str(telemetry_on_wall), telemetry_collider
			]
		elif absf(player.velocity.z) > 0.35:
			err = "Player wall-directed velocity did not settle near zero after SubstationBuilding collision (pos=%s, vz=%.3f, remaining=%.3fm, frames=%d, collider=%s)." % [
				str(telemetry_pos), telemetry_vz, telemetry_remaining_contact, telemetry_run_frames, telemetry_collider
			]
		elif not player.is_on_floor():
			err = "Player lost ground contact after SubstationBuilding collision (pos=%s, frames=%d, collider=%s)." % [
				str(telemetry_pos), telemetry_run_frames, telemetry_collider
			]

	# Also verify the West bypass lane beside SubstationYardFenceFront is traversable.
	if err.is_empty():
		controls.reset_all_touches()
		controls.set_run_mode(true)
		player.velocity = Vector3.ZERO
		player.global_position = Vector3(-14.5, 0.0, 2.0)
		cam_rig._target_yaw_rad = 0.0
		cam_rig._current_yaw_rad = 0.0
		cam_rig.yaw_pivot.rotation.y = 0.0
		cam_rig.global_position = player.global_position + Vector3(0.0, 1.45, 0.0)
		await tree.physics_frame
		telemetry_total_frames += 1

		var bypass_press := InputEventScreenTouch.new()
		bypass_press.index = 0
		bypass_press.pressed = true
		bypass_press.position = joy_origin
		controls._input(bypass_press)

		var bypass_drag := InputEventScreenDrag.new()
		bypass_drag.index = 0
		bypass_drag.position = joy_origin + Vector2(0.0, -joy_drag_radius)
		controls._input(bypass_drag)

		for bypass_idx in range(1, MAX_WEST_BYPASS_FRAMES + 1):
			await tree.physics_frame
			west_bypass_frames = bypass_idx
			telemetry_total_frames += 1
			if player.global_position.z <= -4.2 or player.is_on_wall():
				break

		if player.global_position.z > -4.0 or not player.is_on_floor():
			err = "West bypass lane beside SubstationYardFenceFront was obstructed (pos=%s, frames=%d)." % [
				str(player.global_position), west_bypass_frames
			]

	var final_pos: Vector3 = player.global_position if player != null else telemetry_pos
	print("[VerticalSlice][NavigationAndCollision] status=%s bldg_pos=%s bldg_vz=%.3f remaining_contact=%.3fm remaining_face=%.3fm run_frames=%d peak_run_speed=%.3f on_wall=%s collider=%s west_bypass_frames=%d final_pos=%s total_frames=%d" % [
		"PASSED" if err.is_empty() else "FAILED",
		str(telemetry_pos),
		telemetry_vz,
		telemetry_remaining_contact,
		telemetry_remaining_face,
		telemetry_run_frames,
		telemetry_peak_run_speed,
		str(telemetry_on_wall),
		telemetry_collider,
		west_bypass_frames,
		str(final_pos),
		telemetry_total_frames
	])

	if controls != null:
		controls.reset_all_touches()
	world.queue_free()
	await tree.process_frame
	await tree.process_frame

	if not err.is_empty():
		return _fail(test_name, err)
	return _pass(test_name)


static func _test_vertical_slice_perimeter_containment(tree: SceneTree) -> Dictionary:
	var test_name: String = "VerticalSlice 4-wall physics containment (player cannot exit 32x32m compound)"
	var packed: PackedScene = ResourceLoader.load(VERTICAL_SLICE_WORLD_SCENE_PATH) as PackedScene
	if packed == null:
		return _fail(test_name, "Could not load " + VERTICAL_SLICE_WORLD_SCENE_PATH)

	var raw_inst: Node = packed.instantiate()
	var world: VerticalSliceWorld = raw_inst as VerticalSliceWorld
	if world == null:
		if raw_inst != null:
			raw_inst.free()
		return _fail(test_name, "Root of vertical_slice_world.tscn must be VerticalSliceWorld.")

	tree.root.add_child(world)
	await tree.process_frame
	for _i in range(3):
		await tree.physics_frame

	var player: PlayerController = world.player
	var cam_rig: ThirdPersonCamera = world.third_person_camera
	var controls: TouchControls = world.touch_controls
	var env_geo: Node3D = world.get_node_or_null("EnvironmentGeometry") as Node3D
	var err: String = ""

	var player_col: CollisionShape3D = player.get_node_or_null("CollisionShape3D") as CollisionShape3D if player != null else null
	var player_cap: CapsuleShape3D = player_col.shape as CapsuleShape3D if player_col != null else null
	var ground_col: CollisionShape3D = env_geo.get_node_or_null("Ground/CollisionShape3D") as CollisionShape3D if env_geo != null else null
	var ground_box: BoxShape3D = ground_col.shape as BoxShape3D if ground_col != null else null
	var north_col: CollisionShape3D = env_geo.get_node_or_null("Perimeter/PerimeterNorth/CollisionShape3D") as CollisionShape3D if env_geo != null else null
	var south_col: CollisionShape3D = env_geo.get_node_or_null("Perimeter/PerimeterSouth/CollisionShape3D") as CollisionShape3D if env_geo != null else null
	var west_col: CollisionShape3D = env_geo.get_node_or_null("Perimeter/PerimeterWest/CollisionShape3D") as CollisionShape3D if env_geo != null else null
	var east_col: CollisionShape3D = env_geo.get_node_or_null("Perimeter/PerimeterEast/CollisionShape3D") as CollisionShape3D if env_geo != null else null

	if player == null or cam_rig == null or controls == null or env_geo == null:
		err = "VerticalSlice missing Player, ThirdPersonCamera, TouchControls, or EnvironmentGeometry."
	elif player_cap == null or ground_box == null or north_col == null or south_col == null or west_col == null or east_col == null:
		err = "Missing Player/Ground/Perimeter CollisionShape3D."

	var joy_origin: Vector2 = Vector2.ZERO
	var joy_drag_radius: float = 0.0
	if err.is_empty():
		var joy_layout: Dictionary = _compute_safe_joystick_touch(controls)
		if not bool(joy_layout.get("ok", false)):
			err = str(joy_layout.get("error", "Could not compute safe joystick touch coordinate."))
		else:
			joy_origin = joy_layout["origin"] as Vector2
			joy_drag_radius = float(joy_layout["drag_radius"])

	if err.is_empty():
		var north_box: BoxShape3D = north_col.shape as BoxShape3D
		var south_box: BoxShape3D = south_col.shape as BoxShape3D
		var west_box: BoxShape3D = west_col.shape as BoxShape3D
		var east_box: BoxShape3D = east_col.shape as BoxShape3D

		var inner_north_z: float = north_col.global_position.z + north_box.size.z * 0.5
		var inner_south_z: float = south_col.global_position.z - south_box.size.z * 0.5
		var inner_west_x: float = west_col.global_position.x + west_box.size.x * 0.5
		var inner_east_x: float = east_col.global_position.x - east_box.size.x * 0.5
		var ground_top_y: float = ground_col.global_position.y + ground_box.size.y * 0.5
		var radius: float = player_cap.radius

		var probes: Array[Dictionary] = [
			{"wall": "PerimeterNorth", "start": Vector3(0.0, ground_top_y, inner_north_z + 3.0), "drag": Vector2(0.0, -joy_drag_radius), "axis": "z", "sign": -1.0, "face": inner_north_z},
			{"wall": "PerimeterSouth", "start": Vector3(0.0, ground_top_y, inner_south_z - 3.0), "drag": Vector2(0.0, joy_drag_radius), "axis": "z", "sign": 1.0, "face": inner_south_z},
			{"wall": "PerimeterWest", "start": Vector3(inner_west_x + 3.0, ground_top_y, 10.5), "drag": Vector2(-joy_drag_radius, 0.0), "axis": "x", "sign": -1.0, "face": inner_west_x},
			{"wall": "PerimeterEast", "start": Vector3(inner_east_x - 3.0, ground_top_y, 10.5), "drag": Vector2(joy_drag_radius, 0.0), "axis": "x", "sign": 1.0, "face": inner_east_x}
		]

		for probe in probes:
			controls.reset_all_touches()
			controls.set_run_mode(true)
			player.velocity = Vector3.ZERO
			player.global_position = probe["start"] as Vector3
			cam_rig._target_yaw_rad = 0.0
			cam_rig._current_yaw_rad = 0.0
			cam_rig.yaw_pivot.rotation.y = 0.0
			cam_rig.global_position = player.global_position + Vector3(0.0, 1.45, 0.0)
			await tree.physics_frame

			var touch_down := InputEventScreenTouch.new()
			touch_down.index = 0
			touch_down.pressed = true
			touch_down.position = joy_origin
			controls._input(touch_down)

			var touch_drag := InputEventScreenDrag.new()
			touch_drag.index = 0
			touch_drag.position = joy_origin + (probe["drag"] as Vector2)
			controls._input(touch_drag)

			var hit_wall: bool = false
			for _f in range(75):
				await tree.physics_frame
				if player.is_on_wall():
					hit_wall = true

			var axis: String = str(probe["axis"])
			var dir_sign: float = float(probe["sign"])
			var face: float = float(probe["face"])
			var end_pos: Vector3 = player.global_position
			var coord_start: float = (probe["start"] as Vector3).z if axis == "z" else (probe["start"] as Vector3).x
			var coord_end: float = end_pos.z if axis == "z" else end_pos.x
			var traveled: float = (coord_end - coord_start) * dir_sign
			var overshoot: float = (coord_end - (face - dir_sign * radius)) * dir_sign

			if traveled < 1.5:
				err = "%s probe barely moved (traveled=%.2f m)." % [str(probe["wall"]), traveled]
				break
			elif overshoot > 0.10:
				err = "%s breached (coord=%.3f, face=%.3f)." % [str(probe["wall"]), coord_end, face]
				break
			elif not hit_wall and not player.is_on_wall():
				err = "%s did not register physics collision." % str(probe["wall"])
				break
			elif not player.is_on_floor():
				err = "%s lost floor contact (y=%.3f)." % [str(probe["wall"]), end_pos.y]
				break

	if controls != null:
		controls.reset_all_touches()
	world.queue_free()
	await tree.process_frame
	await tree.process_frame

	if not err.is_empty():
		return _fail(test_name, err)
	return _pass(test_name)


static func _compute_safe_joystick_touch(controls: TouchControls) -> Dictionary:
	if controls == null or controls.virtual_joystick == null:
		return {"ok": false, "error": "TouchControls missing VirtualJoystick."}
	var joystick: VirtualJoystick = controls.virtual_joystick
	var joy_rect: Rect2 = joystick.get_global_rect()
	var split_x: float = joy_rect.position.x + joy_rect.size.x * controls.split_screen_ratio
	var candidate := Vector2(
		clampf(joy_rect.position.x + joy_rect.size.x * 0.22, joy_rect.position.x + 24.0, split_x - 24.0),
		clampf(joy_rect.position.y + joy_rect.size.y * 0.45, joy_rect.position.y + 40.0, joy_rect.end.y - 40.0)
	)
	var walk_rect: Rect2 = controls.walk_button.get_global_rect() if controls.walk_button != null else Rect2()
	var run_rect: Rect2 = controls.run_button.get_global_rect() if controls.run_button != null else Rect2()
	if walk_rect.has_point(candidate) or run_rect.has_point(candidate):
		candidate.y = minf(walk_rect.position.y, run_rect.position.y) - 60.0
	if candidate.x >= split_x:
		return {"ok": false, "error": "Computed joystick touch crossed split_x."}
	return {"ok": true, "origin": candidate, "drag_radius": maxf(joystick.max_radius * 1.4, 120.0)}


static func _pass(name: String) -> Dictionary:
	return {"name": name, "category": "integration", "status": "PASSED", "reason": ""}


static func _fail(name: String, reason: String) -> Dictionary:
	return {"name": name, "category": "integration", "status": "FAILED", "reason": reason}
