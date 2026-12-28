extends SceneTree

# Shared visual: unchanged body and four independent wheel pivots.
const FRONT_AXLE := -1.52
const REAR_AXLE := 1.49
const WHEEL_HEIGHT := 0.34
const WHEEL_X := 0.87

func _initialize() -> void:
	var data: Array = JSON.parse_string(FileAccess.get_file_as_string("res://.toolkit-cache/hero-sedan/mesh.json"))
	var textures := [preload("res://assets/textures/fleet_panels.png"), preload("res://assets/models/hero_sedan/fascia.png"), preload("res://assets/textures/ps2/rubber.png")]
	var roughness := [0.72, 0.86, 0.94]
	var metallic := [0.12, 0.08, 0.0]
	var names := ["FleetPanels", "FasciaAndCaps", "Rubber"]
	var visual := Node3D.new()
	visual.name = "HeroSedanVisual"
	var materials: Array[StandardMaterial3D] = []
	for mat_id in range(3):
		var material := StandardMaterial3D.new()
		material.resource_name = names[mat_id]
		material.albedo_texture = textures[mat_id]
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = roughness[mat_id]
		material.metallic = metallic[mat_id]
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		materials.append(material)
	for side in [0, -1, 1, -2, 2]:
		var parent := visual
		var pivot := Vector3.ZERO
		if side != 0:
			pivot = Vector3(signf(side) * WHEEL_X, WHEEL_HEIGHT, FRONT_AXLE if absi(side) == 1 else REAR_AXLE)
			parent = Node3D.new()
			parent.name = ("Front" if absi(side) == 1 else "Rear") + ("Left" if side < 0 else "Right")
			parent.position = pivot
			visual.add_child(parent)
			parent.owner = visual
		for mat_id in range(3):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var count := 0
			for part in data:
				if int(part.material) != mat_id or wheel_side(str(part.name)) != side:
					continue
				var v: Array = part.vertices
				var n: Array = part.normals
				var uv: Array = part.uv
				var co: Array = part.colors
				for i in range(v.size()/3):
					st.set_normal(Vector3(n[i*3], n[i*3+1], n[i*3+2]))
					st.set_uv(Vector2(uv[i*2], uv[i*2+1]))
					st.set_color(Color(co[i*4], co[i*4+1], co[i*4+2], co[i*4+3]))
					st.add_vertex(Vector3(v[i*3],v[i*3+1],v[i*3+2]) - pivot)
					count += 1
			if count == 0:
				continue
			st.index()
			var node := MeshInstance3D.new()
			node.name = names[mat_id]
			node.mesh = st.commit()
			node.material_override = materials[mat_id]
			parent.add_child(node)
			node.owner = visual
	var packed := PackedScene.new()
	assert(packed.pack(visual) == OK)
	var result := ResourceSaver.save(packed,"res://assets/models/hero_sedan/hero_sedan_visual.tscn")
	print("HERO_EXPORT ", result)
	visual.free()
	quit(result)


func wheel_side(part_name: String) -> int:
	# Index 1 is the +Y axle in the Blender source (Godot -Z).
	if part_name in ["Tire -1 1", "Hubcap -1 1"]:
		return -1
	if part_name in ["Tire 1 1", "Hubcap 1 1"]:
		return 1
	if part_name in ["Tire -1 0", "Hubcap -1 0"]:
		return -2
	if part_name in ["Tire 1 0", "Hubcap 1 0"]:
		return 2
	return 0
