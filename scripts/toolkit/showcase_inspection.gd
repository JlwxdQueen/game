extends RefCounted

const Stage = preload("res://scripts/toolkit/showcase_stage.gd")
const Validator = preload("res://scripts/toolkit/world_validator.gd")
const Materials = preload("res://scripts/city_materials.gd")
const Roads = preload("res://scripts/toolkit/road_builder.gd")
const Factory = preload("res://scripts/toolkit/asset_factory.gd")

static func problem(result: Dictionary, level: String, message: String) -> void:
	result[level].append({"message":message})

static func metadata(entry: Dictionary) -> Dictionary:
	var result := {"errors":Factory.check(entry, {}), "warnings":[]}
	if not str(entry.id).is_valid_identifier() and not str(entry.id).replace("-", "_").is_valid_identifier():
		problem(result, "errors", "ID must be safe to use as a file name")
	var hero: Variant = entry.get("showcase_view", 1)
	if not (hero is float or hero is int) or hero < 0 or hero >= Stage.VIEW_COUNT or hero != int(hero):
		problem(result, "errors", "showcase_view must be an integer from 0 to 7")
	if not entry.materials.all(func(material): return material is String and not material.is_empty()):
		problem(result, "errors", "Material metadata must contain nonempty names")
	if entry.kind == "material":
		var kind: String = entry.get("material", "")
		if not kind in Materials.TILES and kind != "brick":
			problem(result, "errors", "Unknown material: " + kind)
		else:
			Materials.get_material(kind, Color.WHITE)
	if entry.kind == "road":
		var network := Roads.plan([{"id":"showcase", "template":entry.id, "points":[[0, 0], [0, entry.size[2]]]}])
		for issue in network.errors:
			problem(result, "errors", str(issue))
	return result

static func model(entry: Dictionary, subject: Node3D) -> Dictionary:
	var result := Validator.inspect(subject)
	var bounds := Stage.visible_bounds(subject)
	result["size"] = [bounds.size.x, bounds.size.y, bounds.size.z]
	if bounds.size == Vector3.ZERO or not bounds.is_finite():
		problem(result, "errors", "Missing or non-finite visual bounds")
	else:
		var declared := Vector3(entry.size[0], entry.size[1], entry.size[2])
		var tolerance := declared * .10 + Vector3.ONE * .05
		for axis in 3:
			if absf(bounds.size[axis] - declared[axis]) > tolerance[axis]:
				result.warnings.append({"message":"Visual size differs from catalog envelope",
					"declared":entry.size, "measured":result.size})
				break
		# Many legacy props intentionally sink into pavement or mount off the ground.
		if bounds.position.y < -.25 or bounds.position.y > .25:
			problem(result, "warnings", "Visual bounds are offset from the placement plane")
	if entry.collision and result.counts.colliders == 0:
		problem(result, "warnings", "Catalog expects collision but asset has no CollisionShape3D")
	elif not entry.collision and result.counts.colliders > 0:
		problem(result, "warnings", "Asset has collision despite catalog metadata")
	for node in subject.find_children("*", "Node3D", true, false):
		if not node.transform.basis.is_finite() or node.transform.basis.determinant() <= 0:
			result.errors.append(Validator.issue(node, "Invalid or mirrored orientation"))
		if node is CollisionShape3D and node.shape is BoxShape3D:
			var size: Vector3 = node.shape.size
			var collider: AABB = node.global_transform * AABB(-size / 2, size)
			if not collider.intersects(bounds.grow(.025)):
				result.warnings.append(Validator.issue(node, "Collider does not intersect visual bounds"))
	result["ok"] = result.errors.is_empty()
	return result
