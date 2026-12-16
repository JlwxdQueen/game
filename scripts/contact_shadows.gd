extends Node3D

# Cheap local grounding supplements SSAO; no additional shadow maps or colliders.
const SHADER = preload("res://scripts/shaders/contact_shadow.gdshader")
static var materials: Dictionary = {}
var tracked: Array[Dictionary] = []

static func stamp(parent: Node3D, at: Vector3, size: Vector2, strength: float = 0.26) -> MeshInstance3D:
	if not materials.has(strength):
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter("strength", strength)
		materials[strength] = material
	var mesh := MeshInstance3D.new()
	mesh.name = "ContactOcclusion"
	var plane := PlaneMesh.new()
	plane.size = size
	mesh.mesh = plane
	mesh.position = at
	mesh.material_override = materials[strength]
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	return mesh

func follow(actor: Node3D, size: Vector2, strength: float) -> void:
	tracked.append({"actor": actor, "mesh": stamp(self, Vector3.ZERO, size, strength)})

func _process(_delta: float) -> void:
	for entry in tracked:
		var actor: Node3D = entry.actor
		var mesh: MeshInstance3D = entry.mesh
		mesh.visible = actor.visible
		if actor.get("driving") == true:
			mesh.visible = false
		mesh.global_position = Vector3(actor.global_position.x, 0.105, actor.global_position.z)
		mesh.rotation.y = actor.global_rotation.y
