extends RefCounted

# Photo-derived albedo carries age and surface detail; lighting remains real-time.
static var cache: Dictionary = {}
const TILES := {
	"asphalt": "quiet_asphalt", "concrete": "plain_concrete", "roof": "roof_alt", "metal": "metal",
	"stone": "stone", "brick_alt": "brick_tan", "hvac": "hvac", "manhole": "manhole",
	"liquor": "liquor", "pizza": "pizza", "barber": "barber", "entry_door": "entry_door",
	"awning_blue": "awning_blue", "awning_red": "awning_red", "tar_patch": "tar_patch",
	"bag": "bag", "cardboard": "cardboard", "adverts": "adverts",
	"fabric": "fabric", "car_paint": "car_paint", "rubber": "rubber",
	"wood": "wood", "paper": "paper", "awning": "awning", "dumpster": "dumpster",
	"window": "window", "window_lit": "window", "shopfront": "shopfront", "door": "entry_door",
	"shutter": "shutter", "sign_deli": "sign_deli", "sign_records": "sign_records", "paint": "road_paint",
}
const PANELS := ["window", "window_lit", "shopfront", "door", "shutter", "sign_deli", "sign_records", "hvac", "manhole", "entry_door", "liquor", "pizza", "barber", "adverts"]

static func get_material(kind: String, tint: Color) -> Material:
	var key := kind if kind in ["asphalt", "concrete"] else kind + tint.to_html()
	if cache.has(key):
		return cache[key]
	if kind in ["asphalt", "concrete"]:
		var ground := ShaderMaterial.new()
		ground.shader = preload("res://scripts/shaders/urban_ground.gdshader")
		ground.set_shader_parameter("albedo_map", load("res://assets/textures/ps2/" + TILES[kind] + ".png"))
		ground.set_shader_parameter("slabs", kind == "concrete")
		ground.set_shader_parameter("tint", Color("d9d8d5") if kind == "asphalt" else Color("e8e4da"))
		cache[key] = ground
		return ground
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.94
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var tile: String = TILES.get(kind, "")
	if kind == "brick":
		tile = "brick_red" if tint.r > tint.g * 1.12 else "brick_tan"
	if not tile.is_empty():
		m.albedo_texture = load("res://assets/textures/ps2/" + tile + ".png")
		# Photo colours replace flat tints; retain subtle per-building variation.
		m.albedo_color = Color.WHITE.lerp(tint, 0.23)
		if kind == "metal" or kind == "dumpster" or kind == "wood":
			m.albedo_color = tint.lightened(0.28)
		if kind in PANELS:
			m.albedo_color = Color.WHITE
			m.texture_repeat = false
		else:
			m.uv1_triplanar = true
			m.uv1_triplanar_sharpness = 8.0
			var scale := 0.65 if kind.begins_with("brick") else (0.2 if kind == "concrete" else (0.25 if kind in ["stone", "roof"] else 0.125))
			if kind in ["wood", "paper", "awning", "awning_blue", "awning_red", "dumpster", "bag", "cardboard"]:
				scale = 0.65
			m.uv1_scale = Vector3.ONE * scale
	if kind in ["fabric", "car_paint", "rubber"]:
		m.albedo_color = tint
		m.uv1_scale = Vector3.ONE * 0.5
	if kind == "tar_patch":
		m.albedo_color = tint.lightened(0.6)
	if kind == "car_paint":
		m.metallic = 0.12
		m.roughness = 0.72
	if kind == "metal":
		m.metallic = 0.08
		m.roughness = 0.86
	if kind == "glass":
		m.metallic = 0.08
		m.roughness = 0.63
	if kind == "window" or kind == "shopfront" or kind == "door":
		m.roughness = 0.76
	if kind == "window_lit":
		m.emission_enabled = true
		m.emission = Color("443a27")
		m.emission_energy_multiplier = 0.25
	if kind == "lamp":
		m.emission_enabled = true
		m.emission = tint
		m.emission_energy_multiplier = 0.45
	if kind == "water":
		m.metallic = 0.15
		m.roughness = 0.5
	if kind == "manhole":
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.4
	if kind == "paint":
		m.albedo_color = tint.darkened(0.12)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.25
		m.uv1_scale = Vector3.ONE * 0.8
	cache[key] = m
	return m

static func apply(node: Node3D, kind: String, tint: Color) -> void:
	for child in node.get_children():
		if child is MeshInstance3D:
			child.material_override = get_material(kind, tint)

static func panel(parent: Node3D, at: Vector3, size: Vector2, kind: String, angle: float = 0.0) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	mesh.mesh = quad
	mesh.position = at
	mesh.rotation.y = angle
	mesh.material_override = get_material(kind, Color.WHITE)
	parent.add_child(mesh)
	return mesh
