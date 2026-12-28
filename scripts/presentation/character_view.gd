extends RefCounted
## Owns only the visual subtree. The actor keeps its capsule, transform,
## input, health and weapon. A stable pivot preserves the death pose across
## visual replacements and remains the legacy Player.model adapter.

const FABRIC = preload("res://assets/textures/ps2/fabric.png")
const HURT_COLOR := Color("fff2de")

var model: Node3D
var body_material: StandardMaterial3D
var _base_color := Color.WHITE
var _hurt := false


func _init(host: Node3D) -> void:
	model = Node3D.new()
	host.add_child(model)
	restore_default()


func restore_default() -> void:
	_clear_visual()
	add_box(Vector3(0.65, 1.05, 0.42), Vector3(0, 0.85, 0), Color("8d8159"))
	add_box(Vector3(0.46, 0.46, 0.46), Vector3(0, 1.6, 0), Color("b29b7b"))
	add_box(Vector3(0.23, 0.34, 0.29), Vector3(-0.19, 0.22, 0), Color("39494d"))
	add_box(Vector3(0.23, 0.34, 0.29), Vector3(0.19, 0.22, 0), Color("39494d"))
	set_hurt(_hurt)


func add_box(size: Vector3, offset: Vector3, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.95
	material.albedo_texture = FABRIC
	material.uv1_triplanar = true
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if body_material == null:
		body_material = material
		_base_color = color
	mesh.material_override = material
	mesh.position = offset
	model.add_child(mesh)


## Install a detached visual-only subtree. The caller identifies the body
## mesh and, for imported models, its tinted surface. An override takes
## precedence over a surface material; only that material is made unique.
## On invalid input the current visual is untouched and ownership is not taken.
func replace_visual(visual: Node3D, tint_mesh: MeshInstance3D, surface: int = -1) -> bool:
	if not is_instance_valid(visual) or not is_instance_valid(tint_mesh):
		return false
	if visual.get_parent() != null or visual.is_inside_tree() or visual.is_queued_for_deletion():
		return false
	if visual != tint_mesh and not visual.is_ancestor_of(tint_mesh):
		return false
	if _has_physics(visual):
		return false
	var source: Material = tint_mesh.material_override
	if surface >= 0:
		if tint_mesh.mesh == null or surface >= tint_mesh.mesh.get_surface_count():
			return false
		source = tint_mesh.get_active_material(surface)
	elif surface != -1:
		return false
	if not source is StandardMaterial3D:
		return false
	var local_material := source.duplicate() as StandardMaterial3D
	_clear_visual()
	if tint_mesh.material_override != null or surface == -1:
		tint_mesh.material_override = local_material
	else:
		tint_mesh.set_surface_override_material(surface, local_material)
	body_material = local_material
	_base_color = local_material.albedo_color
	model.add_child(visual)
	set_hurt(_hurt)
	return true


func _has_physics(node: Node) -> bool:
	if node is CollisionObject3D or node is CollisionShape3D or node is CollisionPolygon3D:
		return true
	for child in node.get_children():
		if _has_physics(child):
			return true
	return false


func _clear_visual() -> void:
	for child in model.get_children():
		model.remove_child(child)
		child.queue_free()
	body_material = null


func set_hurt(value: bool) -> void:
	_hurt = value
	body_material.albedo_color = HURT_COLOR if value else _base_color


func show_death() -> void:
	model.rotation.z = PI / 2


func restore_health() -> void:
	model.rotation = Vector3.ZERO
	set_hurt(false)
