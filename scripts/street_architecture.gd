extends RefCounted
const Materials = preload("res://scripts/city_materials.gd")
const Contact = preload("res://scripts/contact_shadows.gd")
const HVAC = preload("res://scenes/props/roof_hvac.tscn")
const Vent = preload("res://scenes/props/vent_stack.tscn")
const FireEscape = preload("res://scenes/props/fire_escape.tscn")
const Meter = preload("res://scenes/props/parking_meter.tscn")
var builder: RefCounted
var world: Node3D

func build(parent: Node3D, source: RefCounted) -> void:
	world = parent
	builder = source
	for building in world.get_tree().get_nodes_in_group("map_building"):
		var profile: Resource = building.get_meta("building_profile") if building.has_meta("building_profile") else null
		var apartment: bool = profile != null and profile.floors > 1
		var commercial: bool = (profile != null and profile.floors == 1) or building.name.begins_with("GarageRow")
		if not apartment and not commercial:
			continue
		var area: Rect2 = building.get_meta("map_rect")
		var size := Vector3(area.size.x, building.position.y * 2.0, area.size.y)
		var variant: int = profile.roof_layout if profile != null else 0
		if apartment:
			silhouette(building, size, profile.cornice if profile != null else 0)
			escape(building, size, profile)
		roof(building, size, variant)
	for at in [Vector3(-56.2, 0, 18), Vector3(-56.2, 0, 58), Vector3(-39.6, 0, 11)]:
		module(world, Meter, at, PI / 2)

func module(parent: Node3D, scene: PackedScene, at: Vector3, angle: float = 0.0, size: Vector3 = Vector3.ONE) -> Node3D:
	var instance := scene.instantiate() as Node3D
	parent.add_child(instance)
	instance.position = at
	instance.rotation.y = angle
	instance.scale = size
	return instance

func trim(parent: Node3D, size: Vector3, at: Vector3, kind: String = "stone", color: Color = Color("9c9787")) -> void:
	builder.detail(parent, "ArchitecturalTrim", size, at, kind, color)

func silhouette(building: Node3D, size: Vector3, variant: int) -> void:
	var h := size.y * 0.5
	# Full edge treatment; shapes catch shadows instead of being painted lines.
	for x in [-1, 1]:
		for z in [-1, 1]:
			for floor_y in range(0, int(size.y), 2):
				trim(building, Vector3(0.21, 0.42, 0.21), Vector3(x * size.x * 0.5, -h + floor_y + 0.3, z * size.z * 0.5))
		for y in range(3, int(size.y) - 1, 3):
			if y < size.y - 0.5:
				trim(building, Vector3(0.19, 0.09, size.z + 0.25), Vector3(x * size.x * 0.5, -h + y, 0))
	# Different upper cornices and parapet steps break the matching-box silhouettes.
	var face := 1 if building.position.x < -48 else -1
	trim(building, Vector3(0.32 + variant * 0.045, 0.15 + variant * 0.025, size.z + 0.35), Vector3(face * size.x * 0.5, h - 0.4, 0))
	for i in range(-int(size.z * 0.5) + 1, int(size.z * 0.5), 3):
		trim(building, Vector3(0.23, 0.19, 0.18), Vector3(face * (size.x * 0.5 + 0.08), h - 0.65, i))
	# Separate residential entrance: corner brownstone opens onto the cross street.
	var entry := Node3D.new()
	building.add_child(entry)
	var profile: Resource = building.get_meta("building_profile") if building.has_meta("building_profile") else null
	var brownstone: bool = profile != null and profile.id == "brownstone"
	entry.position = Vector3(0, -h, -size.z * 0.5 - 0.05) if brownstone else Vector3(face * (size.x * 0.5 + 0.05), -h, -size.z * 0.5 + 1.4)
	entry.rotation.y = PI if brownstone else face * PI / 2
	for x in [-0.8, 0.8]:
		trim(entry, Vector3(0.18, 2.6, 0.45), Vector3(x, 1.3, 0.2))
	trim(entry, Vector3(1.9, 0.22, 0.6), Vector3(0, 2.65, 0.2))
	Materials.panel(entry, Vector3(0, 1.3, 0.06), Vector2(1.5, 2.6), "entry_door")
	trim(entry, Vector3(1.85, 0.12, 0.85), Vector3(0, 0.06, 0.4))
	# Mount AC modules on selected side windows rather than evenly on every window.
	for point in [Vector3(face * (size.x * 0.5 + 0.4), -h + 3.9, -size.z * 0.05), Vector3(face * (size.x * 0.5 + 0.4), -h + 6.4, size.z * 0.31)]:
		if point.y < h:
			module(building, HVAC, point, face * PI / 2)
	# Ground-wall occlusion remains local; it does not dim the whole scene.
	for z in [-1, 1]:
		Contact.stamp(world, Vector3(building.position.x, 0.1, building.position.z + z * (size.z * 0.5 + 0.15)), Vector2(size.x + 0.8, 1.0), 0.23)
	for x in [-1, 1]:
		Contact.stamp(world, Vector3(building.position.x + x * (size.x * 0.5 + 0.15), 0.1, building.position.z), Vector2(1.0, size.z + 0.8), 0.23)

func roof(building: Node3D, size: Vector3, variant: int) -> void:
	var h := size.y * 0.5
	var at := Vector3(-size.x * 0.2, h + 0.18, -size.z * 0.18)
	module(building, HVAC, at, PI / 2 * variant, Vector3(1.6, 1.4, 1.4))
	module(building, Vent, Vector3(size.x * 0.32, h + 0.15, -size.z * 0.3))
	if variant != 1:
		module(building, Vent, Vector3(size.x * 0.32 - 1.4, h + 0.15, -size.z * 0.3 + 0.6), 0, Vector3(0.8, 0.7, 0.8))
	trim(building, Vector3(2.2, 0.09, 2.0), at - Vector3(0, 0.02, 0), "roof", Color("6b6a61"))
	Contact.stamp(building, at + Vector3(0, 0.01, 0), Vector2(3.0, 2.7), 0.3)
	# Repair pieces have different proportions and no repeating giant roof seams.
	for i in range(1 + variant % 3):
		trim(building, Vector3(2.1 + i * 0.7, 0.02, 1.5), Vector3(-size.x * 0.23, h + 0.15, -size.z * 0.05 + i * 2.2), "tar_patch", Color("737369"))
	# Utility runs hug the roof; rooftop objects are clustered around a service route.
	trim(building, Vector3(size.x * 0.5, 0.05, 0.05), Vector3(0, h + 0.23, size.z * 0.2), "plain", Color("343d38"))
	trim(building, Vector3(0.05, 0.05, size.z * 0.45), Vector3(-size.x * 0.25, h + 0.23, 0), "plain", Color("343d38"))

	var profile: Resource = building.get_meta("building_profile") if building.has_meta("building_profile") else null
	if profile != null:
		var shack_height := 1.65 if variant % 2 == 0 else 1.2
		trim(building, Vector3(2.4, shack_height, 2.3), Vector3(size.x * 0.17, h + 0.15 + shack_height * 0.5, size.z * 0.18), "brick", profile.brick_tint)
		trim(building, Vector3(2.65, 0.1, 2.55), Vector3(size.x * 0.17, h + 0.2 + shack_height, size.z * 0.18), "roof", Color("77766b"))
		trim(building, Vector3(0.9, 1.35, 1.0), Vector3(size.x * 0.38, h + 0.8, size.z * 0.34), "brick", profile.brick_tint)
		if variant % 2 == 1:
			var antenna := Vector3(size.x * 0.17, h + shack_height + 1.2, size.z * 0.18)
			trim(building, Vector3(0.045, 2.1, 0.045), antenna, "plain", Color("3b423e"))
			for i in 3:
				trim(building, Vector3(1.7 - i * 0.3, 0.035, 0.035), antenna + Vector3(0, i * 0.4, 0), "plain", Color("3b423e"))


func escape(building: Node3D, size: Vector3, profile: Resource) -> void:
	if profile == null or profile.floors < 2:
		return
	var face := 1.0 if building.position.x < -48 else -1.0
	var instance := FireEscape.instantiate() as Node3D
	instance.floors = profile.floors
	instance.floor_spacing = 2.7
	building.add_child(instance)
	instance.position = Vector3(face * (size.x * 0.5 + 0.08), -size.y * 0.5, profile.escape_offset)
	instance.rotation.y = face * PI / 2
