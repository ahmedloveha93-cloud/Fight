class_name VerticalSliceWorld
extends TestWorld

## Operational world controller for Phase 3C Visual Quality Vertical Slice.
## Preserves all TestWorld player/camera/touch/FPS bindings untouched while
## hiding the primitive capsule mesh in favor of an empty CharacterVisualMount
## socket ready for the upcoming rigged human survivor character.

var character_visual_mount: Node3D = null


func _ready() -> void:
	super._ready()
	_prepare_player_visual_mount()


func _prepare_player_visual_mount() -> void:
	if player == null:
		return

	var visual_mesh: Node3D = player.get_node_or_null("VisualMesh") as Node3D
	if visual_mesh != null:
		visual_mesh.visible = false

	var facing_indicator: Node3D = player.get_node_or_null("FacingIndicator") as Node3D
	if facing_indicator != null:
		facing_indicator.visible = false

	var existing_mount: Node3D = player.get_node_or_null("CharacterVisualMount") as Node3D
	if existing_mount != null:
		character_visual_mount = existing_mount
	else:
		character_visual_mount = Node3D.new()
		character_visual_mount.name = "CharacterVisualMount"
		player.add_child(character_visual_mount)


func attach_human_character_scene(character_scene: PackedScene) -> Node3D:
	if character_scene == null:
		return null
	if character_visual_mount == null:
		_prepare_player_visual_mount()
	if character_visual_mount == null:
		return null

	for child in character_visual_mount.get_children():
		child.queue_free()

	var instance: Node3D = character_scene.instantiate() as Node3D
	if instance != null:
		character_visual_mount.add_child(instance)
	return instance
