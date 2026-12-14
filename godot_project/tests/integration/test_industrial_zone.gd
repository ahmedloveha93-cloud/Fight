class_name TestIndustrialZone
extends RefCounted

## Phase 3 & 3B integration tests verifying the Industrial Power District:
## modular architectural scenes/materials, exact ZoneAnchors, Filmic lighting &
## mobile OmniLight budget, Engine.max_fps=30 config enforcement, dynamic WALK/RUN
## obstacle collision, stealth corridor & substation access, and 4-wall containment.

const INDUSTRIAL_WORLD_SCENE_PATH: String = "res://scenes/main/industrial_zone_world.tscn"

const REQUIRED_ZONE_GROUPS: Array[String] = [
	"Ground",
	"SurfaceDetails",
	"Perimeter",
	"MainRoadZone",
	"IndustrialYard",
	"PowerSubstation",
	"NorthStealthCorridor",
	"SouthWarehouseZone",
	"ZoneAnchors"
]

const EXPECTED_ZONE_ANCHORS: Dictionary = {
	"PlayerEntrySpawn": Vector3(-22.0, 0.0, 14.0),
	"MainRoadChokepoint": Vector3(-6.0, 0.0, 13.0),
	"CentralYardConflictZone": Vector3(1.5, 0.0, 1.0),
	"SoundLureChokePoint": Vector3(3.5, 0.0, 9.5),
	"MachineOutpostPatrolA": Vector3(14.5, 0.0, -12.5),
	"MachineOutpostPatrolB": Vector3(21.5, 0.0, -19.0),
	"SubstationObjectiveGate": Vector3(11.5, 0.0, -13.5),
	"SubstationNorthBreach": Vector3(13.7, 0.0, -22.5),
	"SubstationRearEntrance": Vector3(26.5, 0.0, -5.5),
	"InfectedNestWarehouse": Vector3(10.0, 0.0, 21.5),
	"InfectedEastShoulder": Vector3(20.5, 0.0, 15.5),
	"NorthStealthLaneMid": Vector3(-5.0, 0.0, -24.5),
	"SouthStealthLaneMid": Vector3(10.0, 0.0, 28.0)
}


static func run_all(tree: SceneTree) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	results.append(_test_industrial_zone_structure_markers_and_lighting(tree))
	results.append(await _test_industrial_zone_navigation_and_obstacle_collision(tree))
	results.append(await _test_industrial_zone_stealth_and_substation_access(tree))
	results.append(await _test_industrial_zone_perimeter_containment_physics(tree))
	return results


static func _test_industrial_zone_structure_markers_and_lighting(tree: SceneTree) -> Dictionary:
	var test_name: String = "IndustrialZone architecture, ZoneAnchors, Filmic/OmniLight budget & Engine.max_fps=30 enforcement"
	var tree_root: Window = tree.root if tree != null else null
	var prev_max_fps: int = Engine.max_fps
	var prev_root_camera: Camera3D = tree_root.get_camera_3d() if tree_root != null else null
	var prev_root_children: int = tree_root.get_child_count() if tree_root != null else 0

	var isolated_viewport: SubViewport = null
	var world: TestWorld = null
	var err: String = ""

	if tree_root == null:
		err = "SceneTree root Window is null."
	else:
		var packed: PackedScene = ResourceLoader.load(INDUSTRIAL_WORLD_SCENE_PATH) as PackedScene
		if packed == null:
			err = "Could not load " + INDUSTRIAL_WORLD_SCENE_PATH
		else:
			var raw: Node = packed.instantiate()
			world = raw as TestWorld
			if world == null:
				if raw != null:
					raw.free()
				err = "Root of industrial_zone_world.tscn must be TestWorld."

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
		var env_geo: Node3D = world.get_node_or_null("EnvironmentGeometry") as Node3D
		var configured_fps_cap: int = int(ProjectSettings.get_setting("application/run/max_fps", 30))

		if Engine.max_fps != configured_fps_cap:
			err = "IndustrialZone world._ready() failed to enforce configured Engine.max_fps=%d (got %s)." % [
				configured_fps_cap, str(Engine.max_fps)
			]
		elif tree_root.get_camera_3d() != prev_root_camera:
			err = "IndustrialZone Camera3D leaked onto tree_root during isolated verification."
		elif light == null or light.directional_shadow_mode != DirectionalLight3D.SHADOW_ORTHOGONAL:
			err = "IndustrialZone DirectionalLight3D missing or not using SHADOW_ORTHOGONAL."
		elif light.directional_shadow_max_distance > 35.0:
			err = "Directional shadow max distance exceeds mobile budget (%s > 35.0)." % str(light.directional_shadow_max_distance)
		elif world_env == null or world_env.environment == null:
			err = "IndustrialZone missing WorldEnvironment or Environment."
		elif world_env.environment.tonemap_mode != Environment.TONE_MAPPER_FILMIC:
			err = "IndustrialZone must preserve TONE_MAPPER_FILMIC (2), got %s." % str(world_env.environment.tonemap_mode)
		elif world_env.environment.reflected_light_source != Environment.REFLECTION_SOURCE_DISABLED:
			err = "IndustrialZone must keep reflected_light_source DISABLED."
		elif env_geo == null:
			err = "IndustrialZone missing EnvironmentGeometry (industrial_sector_01.tscn)."

		# Verify local OmniLight3D budget for low-end Android Mobile Renderer.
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

		# Verify every MeshInstance3D in the sector + modular props has valid mesh and active material.
		if err.is_empty():
			var mesh_nodes: Array[Node] = env_geo.find_children("*", "MeshInstance3D", true, false)
			if mesh_nodes.size() < 40:
				err = "Unexpectedly low architectural MeshInstance3D count (%d)." % mesh_nodes.size()
			else:
				for node in mesh_nodes:
					var mi: MeshInstance3D = node as MeshInstance3D
					if mi.mesh == null:
						err = "MeshInstance3D '%s' has null mesh." % str(mi.name)
						break
					if mi.get_active_material(0) == null:
						err = "MeshInstance3D '%s' has null active material." % str(mi.name)
						break

		if err.is_empty():
			for group_name in REQUIRED_ZONE_GROUPS:
				if env_geo.get_node_or_null(group_name) == null:
					err = "Missing industrial sector zone group: " + group_name
					break

		if err.is_empty():
			var ground_col: CollisionShape3D = env_geo.get_node_or_null("Ground/CollisionShape3D") as CollisionShape3D
			var ground_box: BoxShape3D = ground_col.shape as BoxShape3D if ground_col != null else null
			if ground_box == null:
				err = "Missing Ground/CollisionShape3D BoxShape3D."
			else:
				var half_x: float = ground_box.size.x * 0.5
				var half_z: float = ground_box.size.z * 0.5
				var ground_top_y: float = ground_col.global_position.y + ground_box.size.y * 0.5
				var anchors_root: Node = env_geo.get_node_or_null("ZoneAnchors")

				for anchor_name in EXPECTED_ZONE_ANCHORS.keys():
					var expected_pos: Vector3 = EXPECTED_ZONE_ANCHORS[anchor_name] as Vector3
					var marker: Marker3D = anchors_root.get_node_or_null(str(anchor_name)) as Marker3D
					if marker == null:
						err = "Missing ZoneAnchors Marker3D: " + str(anchor_name)
						break
					var pos: Vector3 = marker.global_position
					if absf(pos.x) >= half_x or absf(pos.z) >= half_z or pos.y < ground_top_y - 0.1:
						err = "Anchor %s outside playable Ground footprint: %s" % [str(anchor_name), str(pos)]
						break
					if pos.distance_to(expected_pos) > 0.05:
						err = "ZoneAnchor %s drifted from approved coordinates (%s != %s)." % [
							str(anchor_name), str(pos), str(expected_pos)
						]
						break

		if err.is_empty():
			var spawn_marker: Marker3D = env_geo.get_node_or_null("ZoneAnchors/PlayerEntrySpawn") as Marker3D
			if world.player == null:
				err = "IndustrialZone missing Player."
			elif world.player.global_position.distance_to(spawn_marker.global_position) > 0.5:
				err = "Player spawn %s does not match PlayerEntrySpawn %s." % [
					str(world.player.global_position), str(spawn_marker.global_position)
				]

	# Single-exit cleanup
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
			err = "tree_root active Camera3D changed after IndustrialZone cleanup."
		elif tree_root.get_child_count() != prev_root_children:
			err = "tree_root child count changed after cleanup (%d -> %d)." % [
				prev_root_children, tree_root.get_child_count()
			]

	if not err.is_empty():
		return _fail(test_name, err)
	return _pass(test_name)


static func _test_industrial_zone_navigation_and_obstacle_collision(tree: SceneTree) -> Dictionary:
	var test_name: String = "IndustrialZone dynamic WALK/RUN navigation & WestCheckpointBooth collision"
	var packed: PackedScene = ResourceLoader.load(INDUSTRIAL_WORLD_SCENE_PATH) as PackedScene
	if packed == null:
		return _fail(test_name, "Could not load " + INDUSTRIAL_WORLD_SCENE_PATH)

	var raw_inst: Node = packed.instantiate()
	var world: TestWorld = raw_inst as TestWorld
	if world == null:
		if raw_inst != null:
			raw_inst.free()
		return _fail(test_name, "Root of industrial_zone_world.tscn must be TestWorld.")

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
		err = "IndustrialZone missing Player, ThirdPersonCamera, TouchControls, or EnvironmentGeometry."
	elif not player.is_on_floor():
		err = "Player did not settle onto industrial Ground (y=%s)." % str(player.global_position.y)

	var booth_col: CollisionShape3D = env_geo.get_node_or_null("MainRoadZone/WestCheckpointBooth/CollisionShape3D") as CollisionShape3D if err.is_empty() else null
	var booth_box: BoxShape3D = booth_col.shape as BoxShape3D if booth_col != null else null
	var player_col: CollisionShape3D = player.get_node_or_null("CollisionShape3D") as CollisionShape3D if player != null else null
	var player_cap: CapsuleShape3D = player_col.shape as CapsuleShape3D if player_col != null else null

	if err.is_empty() and (booth_box == null or player_cap == null):
		err = "Missing WestCheckpointBooth BoxShape3D or Player CapsuleShape3D."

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

		var walk_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
		var expected_walk: float = player.walk_speed
		if z_start - player.global_position.z < 0.7:
			err = "Player did not advance North on MainRoadZone in WALK mode (z=%s)." % str(player.global_position.z)
		elif walk_speed < expected_walk * 0.80 or walk_speed > expected_walk * 1.18:
			err = "IndustrialZone WALK speed out of expected %.2f m/s band: got %.3f." % [expected_walk, walk_speed]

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

		for _i in range(40):
			await tree.physics_frame

		var run_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
		if not controls.is_run_mode_active() or run_speed < player.run_speed * 0.78:
			err = "IndustrialZone RUN mode speed check failed (active=%s, speed=%.3f, target=%.2f)." % [
				str(controls.is_run_mode_active()), run_speed, player.run_speed
			]

	if err.is_empty():
		for _i in range(60):
			await tree.physics_frame

		var booth_south_face_z: float = booth_col.global_position.z + booth_box.size.z * 0.5
		var min_allowed_z: float = booth_south_face_z + player_cap.radius - 0.10
		if player.global_position.z < min_allowed_z:
			err = "Player penetrated WestCheckpointBooth! z=%.3f (min allowed %.3f, face=%.3f)." % [
				player.global_position.z, min_allowed_z, booth_south_face_z
			]
		elif not player.is_on_wall() and absf(player.velocity.z) > 0.35:
			err = "Player did not register collision stop against WestCheckpointBooth (z=%.3f, vz=%.3f)." % [
				player.global_position.z, player.velocity.z
			]
		elif not player.is_on_floor():
			err = "Player lost ground contact after checkpoint collision (y=%.3f)." % player.global_position.y

	if controls != null:
		controls.reset_all_touches()
	world.queue_free()
	await tree.process_frame
	await tree.process_frame

	if not err.is_empty():
		return _fail(test_name, err)
	return _pass(test_name)


static func _test_industrial_zone_stealth_and_substation_access(tree: SceneTree) -> Dictionary:
	var test_name: String = "IndustrialZone stealth corridors & PowerSubstation entrances remain physically unobstructed"
	var packed: PackedScene = ResourceLoader.load(INDUSTRIAL_WORLD_SCENE_PATH) as PackedScene
	if packed == null:
		return _fail(test_name, "Could not load " + INDUSTRIAL_WORLD_SCENE_PATH)

	var raw_inst: Node = packed.instantiate()
	var world: TestWorld = raw_inst as TestWorld
	if world == null:
		if raw_inst != null:
			raw_inst.free()
		return _fail(test_name, "Root of industrial_zone_world.tscn must be TestWorld.")

	tree.root.add_child(world)
	await tree.process_frame
	for _i in range(3):
		await tree.physics_frame

	var player: PlayerController = world.player
	var cam_rig: ThirdPersonCamera = world.third_person_camera
	var controls: TouchControls = world.touch_controls
	var err: String = ""

	var joy_origin: Vector2 = Vector2.ZERO
	var joy_drag_radius: float = 0.0
	if player == null or cam_rig == null or controls == null:
		err = "IndustrialZone missing Player, ThirdPersonCamera, or TouchControls."
	else:
		var joy_layout: Dictionary = _compute_safe_joystick_touch(controls)
		if not bool(joy_layout.get("ok", false)):
			err = str(joy_layout.get("error", "Could not compute safe joystick touch coordinate."))
		else:
			joy_origin = joy_layout["origin"] as Vector2
			joy_drag_radius = float(joy_layout["drag_radius"])

	if err.is_empty():
		var routes: Array[Dictionary] = [
			{
				"label": "NorthStealthCorridorWestToMid",
				"start": Vector3(-16.0, 0.0, -26.8),
				"drag": Vector2(joy_drag_radius, 0.0),
				"frames": 180,
				"axis": "x",
				"sign": 1.0,
				"min_delta": 10.0
			},
			{
				"label": "NorthStealthMidToBreachApproach",
				"start": Vector3(2.0, 0.0, -26.8),
				"drag": Vector2(joy_drag_radius, 0.0),
				"frames": 160,
				"axis": "x",
				"sign": 1.0,
				"min_delta": 9.5
			},
			{
				"label": "SubstationNorthBreachEntry",
				"start": Vector3(13.7, 0.0, -26.0),
				"drag": Vector2(0.0, joy_drag_radius),
				"frames": 90,
				"axis": "z",
				"sign": 1.0,
				"min_delta": 5.0
			},
			{
				"label": "SubstationWestGateEntry",
				"start": Vector3(8.5, 0.0, -13.5),
				"drag": Vector2(joy_drag_radius, 0.0),
				"frames": 90,
				"axis": "x",
				"sign": 1.0,
				"min_delta": 5.0
			},
			{
				"label": "SouthStealthAlleyBypass",
				"start": Vector3(3.0, 0.0, 28.0),
				"drag": Vector2(joy_drag_radius, 0.0),
				"frames": 130,
				"axis": "x",
				"sign": 1.0,
				"min_delta": 7.5
			}
		]

		for route in routes:
			controls.reset_all_touches()
			controls.set_run_mode(true)

			player.velocity = Vector3.ZERO
			player.global_position = route["start"] as Vector3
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
			touch_drag.position = joy_origin + (route["drag"] as Vector2)
			controls._input(touch_drag)

			for _f in range(int(route["frames"])):
				await tree.physics_frame

			var start_p: Vector3 = route["start"] as Vector3
			var end_p: Vector3 = player.global_position
			var axis: String = str(route["axis"])
			var dir_sign: float = float(route["sign"])
			var delta: float = ((end_p.x - start_p.x) if axis == "x" else (end_p.z - start_p.z)) * dir_sign
			if delta < float(route["min_delta"]):
				err = "Route '%s' appears obstructed! Traveled %.2f m (expected >= %.2f m, pos=%s)." % [
					str(route["label"]), delta, float(route["min_delta"]), str(end_p)
				]
				break
			elif not player.is_on_floor():
				err = "Route '%s' lost ground contact (y=%.2f)." % [str(route["label"]), end_p.y]
				break

	if controls != null:
		controls.reset_all_touches()
	world.queue_free()
	await tree.process_frame
	await tree.process_frame

	if not err.is_empty():
		return _fail(test_name, err)
	return _pass(test_name)


static func _test_industrial_zone_perimeter_containment_physics(tree: SceneTree) -> Dictionary:
	var test_name: String = "IndustrialZone 4-wall physics containment (player cannot exit playable perimeter)"
	var packed: PackedScene = ResourceLoader.load(INDUSTRIAL_WORLD_SCENE_PATH) as PackedScene
	if packed == null:
		return _fail(test_name, "Could not load " + INDUSTRIAL_WORLD_SCENE_PATH)

	var raw_inst: Node = packed.instantiate()
	var world: TestWorld = raw_inst as TestWorld
	if world == null:
		if raw_inst != null:
			raw_inst.free()
		return _fail(test_name, "Root of industrial_zone_world.tscn must be TestWorld.")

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
		err = "IndustrialZone missing Player, ThirdPersonCamera, TouchControls, or EnvironmentGeometry."
	elif player_cap == null or ground_box == null:
		err = "Missing Player CapsuleShape3D or Ground BoxShape3D."
	elif north_col == null or south_col == null or west_col == null or east_col == null:
		err = "Missing one or more Perimeter CollisionShape3D nodes."

	var north_box: BoxShape3D = north_col.shape as BoxShape3D if north_col != null else null
	var south_box: BoxShape3D = south_col.shape as BoxShape3D if south_col != null else null
	var west_box: BoxShape3D = west_col.shape as BoxShape3D if west_col != null else null
	var east_box: BoxShape3D = east_col.shape as BoxShape3D if east_col != null else null

	if err.is_empty() and (north_box == null or south_box == null or west_box == null or east_box == null):
		err = "All 4 perimeter walls must use valid BoxShape3D colliders."

	var inner_north_z: float = 0.0
	var inner_south_z: float = 0.0
	var inner_west_x: float = 0.0
	var inner_east_x: float = 0.0
	var ground_top_y: float = 0.0

	if err.is_empty():
		inner_north_z = north_col.global_position.z + north_box.size.z * 0.5
		inner_south_z = south_col.global_position.z - south_box.size.z * 0.5
		inner_west_x = west_col.global_position.x + west_box.size.x * 0.5
		inner_east_x = east_col.global_position.x - east_box.size.x * 0.5
		ground_top_y = ground_col.global_position.y + ground_box.size.y * 0.5

		var span_x: float = inner_east_x - inner_west_x
		var span_z: float = inner_south_z - inner_north_z
		var ground_min_x: float = ground_col.global_position.x - ground_box.size.x * 0.5
		var ground_max_x: float = ground_col.global_position.x + ground_box.size.x * 0.5
		var ground_min_z: float = ground_col.global_position.z - ground_box.size.z * 0.5
		var ground_max_z: float = ground_col.global_position.z + ground_box.size.z * 0.5

		if north_box.size.x < span_x or south_box.size.x < span_x:
			err = "North/South perimeter walls do not fully seal West-to-East span (%.2f)." % span_x
		elif west_box.size.z < span_z or east_box.size.z < span_z:
			err = "West/East perimeter walls do not fully seal North-to-South span (%.2f)." % span_z
		elif minf(minf(north_box.size.y, south_box.size.y), minf(west_box.size.y, east_box.size.y)) < 3.0:
			err = "Perimeter wall height below 3.0m minimum barrier."
		elif ground_min_x > inner_west_x or ground_max_x < inner_east_x or ground_min_z > inner_north_z or ground_max_z < inner_south_z:
			err = "Ground collider does not extend under the entire enclosed perimeter."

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
		var radius: float = player_cap.radius
		var probes: Array[Dictionary] = [
			{
				"wall": "PerimeterNorth",
				"start": Vector3(0.0, ground_top_y, inner_north_z + 3.0),
				"drag": Vector2(0.0, -joy_drag_radius),
				"axis": "z",
				"sign": -1.0,
				"face": inner_north_z
			},
			{
				"wall": "PerimeterSouth",
				"start": Vector3(0.0, ground_top_y, inner_south_z - 3.0),
				"drag": Vector2(0.0, joy_drag_radius),
				"axis": "z",
				"sign": 1.0,
				"face": inner_south_z
			},
			{
				"wall": "PerimeterWest",
				"start": Vector3(inner_west_x + 3.0, ground_top_y, 13.0),
				"drag": Vector2(-joy_drag_radius, 0.0),
				"axis": "x",
				"sign": -1.0,
				"face": inner_west_x
			},
			{
				"wall": "PerimeterEast",
				"start": Vector3(inner_east_x - 3.0, ground_top_y, 13.0),
				"drag": Vector2(joy_drag_radius, 0.0),
				"axis": "x",
				"sign": 1.0,
				"face": inner_east_x
			}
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

			var hit_wall_during_run: bool = false
			for _f in range(75):
				await tree.physics_frame
				if player.is_on_wall():
					hit_wall_during_run = true

			var wall_name: String = str(probe["wall"])
			var axis: String = str(probe["axis"])
			var dir_sign: float = float(probe["sign"])
			var face: float = float(probe["face"])
			var start_pos: Vector3 = probe["start"] as Vector3
			var end_pos: Vector3 = player.global_position
			var coord_start: float = start_pos.z if axis == "z" else start_pos.x
			var coord_end: float = end_pos.z if axis == "z" else end_pos.x
			var traveled: float = (coord_end - coord_start) * dir_sign
			var overshoot: float = (coord_end - (face - dir_sign * radius)) * dir_sign

			if traveled < 1.5:
				err = "%s containment probe barely moved toward wall (traveled=%.2f m)." % [wall_name, traveled]
				break
			elif overshoot > 0.10:
				err = "%s breached! Player exited boundary (coord=%.3f, wall_face=%.3f, radius=%.2f)." % [
					wall_name, coord_end, face, radius
				]
				break
			elif not hit_wall_during_run and not player.is_on_wall():
				err = "%s did not register physics wall collision (coord=%.3f, face=%.3f)." % [
					wall_name, coord_end, face
				]
				break
			elif not player.is_on_floor() or absf(end_pos.y - ground_top_y) > 0.25:
				err = "%s containment lost floor stability (y=%.3f, ground_top=%.3f)." % [
					wall_name, end_pos.y, ground_top_y
				]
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
		return {"ok": false, "error": "Computed joystick touch point crossed split_x (%s)." % str(split_x)}

	return {
		"ok": true,
		"origin": candidate,
		"drag_radius": maxf(joystick.max_radius * 1.4, 120.0)
	}


static func _pass(name: String) -> Dictionary:
	return {"name": name, "category": "integration", "status": "PASSED", "reason": ""}


static func _fail(name: String, reason: String) -> Dictionary:
	return {"name": name, "category": "integration", "status": "FAILED", "reason": reason}
