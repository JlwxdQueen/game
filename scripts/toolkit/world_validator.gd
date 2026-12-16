extends RefCounted
const Toolkit = preload("res://scripts/toolkit/district_tool.gd")
const Library = preload("res://scripts/toolkit/asset_library.gd")
const Placement = preload("res://scripts/toolkit/placement.gd")
const Roads = preload("res://scripts/toolkit/road_builder.gd")

static func issue(node: Node, message: String) -> Dictionary:
	var result := {"node":str(node.get_path()),"message":message}
	if node is Node3D: result["at"] = [node.global_position.x,node.global_position.y,node.global_position.z]
	return result

static func inspect(root: Node3D) -> Dictionary:
	var errors: Array = []
	var warnings: Array = []
	var config: Dictionary = root.get_meta("toolkit_config",{})
	var budgets: Dictionary = config.get("budgets",{})
	var nodes: Array[Node] = [root]
	var materials := {}
	var meshes := 0
	var multimeshes := 0
	var shapes := 0
	var network := Roads.plan(config.get("roads",[]))
	var cursor := 0
	while cursor < nodes.size():
		var node: Node = nodes[cursor]
		cursor += 1
		for child in node.get_children(): nodes.append(child)
		if node is Node3D and (not node.transform.origin.is_finite() or not node.scale.is_finite() or node.scale.x <= 0 or node.scale.y <= 0 or node.scale.z <= 0):
			errors.append(issue(node,"Invalid/non-positive transform"))
		if node is MeshInstance3D or node is MultiMeshInstance3D:
			var mesh: Mesh = node.mesh if node is MeshInstance3D else (node.multimesh.mesh if node.multimesh else null)
			if mesh == null:
				errors.append(issue(node,"Missing mesh resource"))
				continue
			meshes += 1
			if node is MultiMeshInstance3D: multimeshes += node.multimesh.instance_count
			if node.material_override: materials[node.material_override.get_instance_id()] = true
			else:
				for index in range(mesh.get_surface_count()):
					var material: Material = mesh.surface_get_material(index)
					if node is MeshInstance3D and node.get_surface_override_material(index): material = node.get_surface_override_material(index)
					if material: materials[material.get_instance_id()] = true
					else: warnings.append(issue(node,"Mesh surface has no assigned material"))
		if node is CollisionShape3D:
			shapes += 1
			if node.shape == null or node.disabled:
				errors.append(issue(node,"Missing or disabled collision shape"))
			elif node.shape is BoxShape3D and (node.shape.size.x <= 0 or node.shape.size.y <= 0 or node.shape.size.z <= 0):
				errors.append(issue(node,"Collision box has non-positive size"))
		if node is CollisionShape3D and node.shape is BoxShape3D and node.get_parent().name != "Ground":
			var bounds: AABB = node.global_transform * AABB(-node.shape.size/2,node.shape.size)
			var area := Rect2(bounds.position.x,bounds.position.z,bounds.size.x,bounds.size.z)
			var ancestor: Node = node
			while ancestor != root and not ancestor.has_meta("placement"): ancestor = ancestor.get_parent()
			var item: Dictionary = ancestor.get_meta("placement",{})
			var zone: Dictionary = config.get("zones",{}).get(item.get("zone",""),{})
			if bounds.position.y < 1 and not zone.get("allow_road",false):
				for segment in network.segments:
					if Roads.rect(segment).intersects(area): errors.append(issue(node,"Actual collider blocks carriageway: "+str(segment.id)))
			if bounds.position.y < 1:
				for route in config.get("protected",[]):
					if Placement.zone_rect(route).intersects(area): errors.append(issue(node,"Actual collider blocks protected route: "+str(route.get("id",""))))
		if node is StaticBody3D and node.find_children("*","CollisionShape3D",true,false).is_empty():
			errors.append(issue(node,"Static body without collision shape"))
	for pair in [["nodes",nodes.size(),int(budgets.get("nodes",18000))],["materials",materials.size(),int(budgets.get("materials",120))],["meshes",meshes,int(budgets.get("meshes",12000))]]:
		if pair[1] > pair[2]: errors.append({"message":str(pair[0])+" budget exceeded","count":pair[1],"limit":pair[2]})
	var placements: Array = []
	for layer in [root.get_node_or_null("Generated"),root.get_node_or_null("Manual")]:
		if layer == null: continue
		for node in layer.get_children():
			if node.has_meta("placement"):
				var item: Dictionary = node.get_meta("placement").duplicate(true)
				item.at = [node.position.x,node.position.y,node.position.z]
				item.rotation = rad_to_deg(node.rotation.y)
				item.scale = node.scale.x
				if not is_equal_approx(node.scale.x,node.scale.z) or not is_equal_approx(node.scale.x,node.scale.y): errors.append(issue(node,"Nonuniform scale is unsupported by placement envelope validation"))
				placements.append(item)
				var minimum_y := INF
				for visual in node.find_children("*","MeshInstance3D",true,false):
					if visual.mesh == null or visual.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: continue
					var visual_bounds: AABB = visual.global_transform*visual.get_aabb()
					minimum_y = minf(minimum_y,visual_bounds.position.y)
				var surface: float = config.get("zones",{}).get(item.get("zone",""),{}).get("y",0)
				var kind: String = config.get("zones",{}).get(item.get("zone",""),{}).get("kind","")
				if minimum_y != INF and not kind in ["roof","facade"] and minimum_y-surface > .25:
					errors.append(issue(node,"Visible geometry floats above placement surface"))
			elif layer.name == "Manual":
				warnings.append(issue(node,"Unregistered manual object: geometry/collision checked; placement envelope needs metadata"))
	if not config.is_empty():
		var check := config.duplicate(true)
		check.erase("profile")
		check.lots = []
		check.scatter = []
		check.manual = []
		check.placements = placements
		check.traffic = {"routes":config.get("traffic",{}).get("routes",[])}
		var report := Toolkit.plan(check)
		for error in report.errors: errors.append(error)
		# An edited native scene must retain every configured colliding placement.
		var library := Library.new()
		library.scan()
		for layer in [root.get_node_or_null("Generated"),root.get_node_or_null("Manual")]:
			if layer == null: continue
			for node in layer.get_children():
				var id: String = node.get_meta("asset_id","")
				if library.entries.has(id) and library.entries[id].collision and node.find_children("*","CollisionShape3D",true,false).is_empty(): errors.append(issue(node,"Registered colliding asset has no collision shape"))
	return {"ok":errors.is_empty(),"errors":errors,"warnings":warnings,"counts":{"nodes":nodes.size(),"meshes":meshes,"multimesh_instances":multimeshes,"materials":materials.size(),"colliders":shapes,"placements":placements.size()}}
