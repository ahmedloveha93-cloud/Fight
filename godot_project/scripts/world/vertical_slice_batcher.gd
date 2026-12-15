class_name VerticalSliceBatcher
extends Node3D

## Mobile GPU optimizer for VerticalSliceSubstation:
## 1. Converts repeated modular fence panels, fence posts, and overgrown weed
##    clumps into MultiMeshInstance3D batches (eliminating ~144 draw calls).
## 2. Disables expensive shadow-pass casting on flat decals, ground cables,
##    chainlink panels, curbs, and tiny (<0.6m) ground clutter.
## 3. Applies conservative distance culling on small clutter for Mali-G71 mobile.


func _ready() -> void:
	_batch_container_to_multimesh("Perimeter/PerimeterFenceVisuals", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, 0.0)
	# Keep batched weeds (2 draw calls, shadow OFF) always visible so a single 31m AABB never pops all 21 clumps at once.
	_batch_container_to_multimesh("OvergrowthWeeds", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, 0.0)
	_apply_shadow_and_cull_budget()


func _batch_container_to_multimesh(rel_path: String, shadow_mode: GeometryInstance3D.ShadowCastingSetting, vis_end: float) -> void:
	var container: Node3D = get_node_or_null(rel_path) as Node3D
	if container == null:
		return

	var children: Array[Node] = container.get_children()
	if children.is_empty():
		return

	var inv_container: Transform3D = container.global_transform.affine_inverse()
	var buckets: Dictionary = {} # mesh + material_override key -> Dictionary

	for child in children:
		if child is MultiMeshInstance3D:
			continue
		var c3d: Node3D = child as Node3D
		if c3d == null:
			continue
		# Skip corner posts/custom gate if any; batch uniform panels, posts, and weeds.
		var cname: String = str(c3d.name)
		if cname.begins_with("Corner"):
			continue

		var leaves: Array[Node] = c3d.find_children("*", "MeshInstance3D", true, false)
		if leaves.is_empty():
			continue

		for leaf in leaves:
			var mi: MeshInstance3D = leaf as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			var mesh_key: String = str(mi.mesh.resource_path)
			if mesh_key.is_empty():
				mesh_key = str(mi.mesh.get_instance_id())
			var mat_key: String = str(mi.material_override.get_instance_id()) if mi.material_override != null else "default"
			var key: String = "%s|%s" % [mesh_key, mat_key]
			if not buckets.has(key):
				buckets[key] = {
					"mesh": mi.mesh,
					"mat_override": mi.material_override,
					"transforms": []
				}
			var rel_xform: Transform3D = inv_container * mi.global_transform
			(buckets[key]["transforms"] as Array).append(rel_xform)

		container.remove_child(c3d)
		c3d.queue_free()

	var idx: int = 0
	for key in buckets.keys():
		var data: Dictionary = buckets[key] as Dictionary
		var xforms: Array = data["transforms"] as Array
		if xforms.is_empty():
			continue
		var mesh_res: Mesh = data["mesh"] as Mesh
		var mesh_aabb: AABB = mesh_res.get_aabb()
		var batch_aabb: AABB = AABB()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh_res
		mm.instance_count = xforms.size()
		for i in range(xforms.size()):
			var xform: Transform3D = xforms[i] as Transform3D
			mm.set_instance_transform(i, xform)
			var inst_aabb: AABB = xform * mesh_aabb
			batch_aabb = inst_aabb if i == 0 else batch_aabb.merge(inst_aabb)
		mm.custom_aabb = batch_aabb

		var mmi := MultiMeshInstance3D.new()
		mmi.name = "BatchMultiMesh_%d" % idx
		mmi.multimesh = mm
		mmi.cast_shadow = shadow_mode
		if data["mat_override"] != null:
			mmi.material_override = data["mat_override"] as Material
		if vis_end > 0.0:
			mmi.visibility_range_end = vis_end
			mmi.visibility_range_end_margin = 4.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		container.add_child(mmi)
		idx += 1


func _apply_shadow_and_cull_budget() -> void:
	# Flat decals & ground-hugging cables/overhead wires do not need shadow map draws
	for no_shadow_group in ["Decals", "OverheadPowerLines"]:
		var grp: Node = get_node_or_null(no_shadow_group)
		if grp != null:
			_set_descendant_shadow_and_cull(grp, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, 0.0)

	# Keep fence corner frames crisp without shadow aliasing
	var perim_vis: Node = get_node_or_null("Perimeter/PerimeterFenceVisuals")
	if perim_vis != null:
		for c in perim_vis.get_children():
			if str(c.name).begins_with("Corner"):
				_set_descendant_shadow_and_cull(c, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, 0.0)

	# Small clutter (<0.6m) & floor cables: skip shadow map pass + gently cull far away
	var small_clutter_prefixes: PackedStringArray = PackedStringArray([
		"Jerrycan", "TrashBag", "AbandonedTyre", "ManholeCover", "RoadCurb",
		"GeneratorCable", "CanopyTieRods", "SouthDoorSconce", "WallEastSconce",
		"SouthFireExtinguisher", "WallWestPowerBox"
	])
	for node in find_children("*", "Node3D", true, false):
		var nname: String = str(node.name)
		for prefix in small_clutter_prefixes:
			if nname.begins_with(prefix):
				var cull_dist: float = 28.0 if (prefix == "Jerrycan" or prefix == "TrashBag" or prefix == "AbandonedTyre") else 0.0
				_set_descendant_shadow_and_cull(node, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, cull_dist)
				break


func _set_descendant_shadow_and_cull(root_node: Node, shadow_mode: GeometryInstance3D.ShadowCastingSetting, vis_end: float) -> void:
	if root_node is GeometryInstance3D:
		var gi: GeometryInstance3D = root_node as GeometryInstance3D
		gi.cast_shadow = shadow_mode
		if vis_end > 0.0:
			gi.visibility_range_end = vis_end
			gi.visibility_range_end_margin = 4.0
			gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	for leaf in root_node.find_children("*", "GeometryInstance3D", true, false):
		var gi2: GeometryInstance3D = leaf as GeometryInstance3D
		gi2.cast_shadow = shadow_mode
		if vis_end > 0.0:
			gi2.visibility_range_end = vis_end
			gi2.visibility_range_end_margin = 4.0
			gi2.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
