extends RefCounted
## Hash shared construction scripts and the external resources actually used by the staged model.
const Stage = preload("res://scripts/toolkit/showcase_stage.gd")

var hashes := {}
var shared := {}
var path_pattern := RegEx.create_from_string("res://[A-Za-z0-9_./-]+\\.(?:gd|gdshader|gdshaderinc|tres|tscn|png|jpg|webp|svg|res|mesh|glb)\\b")

func file_hash(path: String) -> String:
	if not hashes.has(path):
		hashes[path] = FileAccess.get_sha256(path) if FileAccess.file_exists(path) else ""
	return hashes[path]

func dependencies(path: String, paths: Dictionary, scripts_only := false) -> void:
	if not path.begins_with("res://") or "::" in path or paths.has(path):
		return
	var suffix := path.get_extension()
	if scripts_only and suffix != "gd":
		return
	var digest := file_hash(path)
	if digest.is_empty():
		return
	paths[path] = digest
	var import_path := path + ".import"
	if FileAccess.file_exists(import_path):
		paths[import_path] = file_hash(import_path)
	if suffix in ["gd", "gdshader", "gdshaderinc"]:
		for match_path in path_pattern.search_all(FileAccess.get_file_as_string(path)):
			dependencies(match_path.get_string(), paths, scripts_only)
	elif suffix in ["tscn", "tres", "scn", "res", "glb", "gltf", "mesh"]:
		for dependency in ResourceLoader.get_dependencies(path):
			# Godot may return uid::res://fallback or a plain resource path.
			var parts := dependency.split("::")
			var resolved := ResourceUID.uid_to_path(parts[0]) if parts[0].begins_with("uid://") else parts[0]
			dependencies(resolved if not resolved.is_empty() else parts[-1], paths)

func visit_resource(resource: Resource, paths: Dictionary, seen: Dictionary) -> void:
	if resource == null or seen.has(resource.get_instance_id()):
		return
	seen[resource.get_instance_id()] = true
	dependencies(resource.resource_path, paths)
	if resource is Material:
		for property in resource.get_property_list():
			if property.type == TYPE_OBJECT and property.usage & PROPERTY_USAGE_STORAGE:
				var child: Variant = resource.get(property.name)
				if child is Resource:
					visit_resource(child, paths, seen)

func key(entry: Dictionary, stage: Node3D, settings: Dictionary) -> String:
	if shared.is_empty():
		dependencies("res://scripts/toolkit/showcase_stage.gd", shared, true)
		dependencies("res://project.godot", shared)
		dependencies("res://override.cfg", shared)
	var paths := shared.duplicate()
	dependencies(entry.get("path", ""), paths)
	var seen := {}
	for node in stage.subject.find_children("*", "Node3D", true, false):
		dependencies(node.scene_file_path, paths)
		if node.get_script():
			dependencies(node.get_script().resource_path, paths, true)
		if node is MeshInstance3D or node is MultiMeshInstance3D:
			var mesh: Mesh = node.mesh if node is MeshInstance3D else (node.multimesh.mesh if node.multimesh else null)
			visit_resource(mesh, paths, seen)
			visit_resource(node.material_override, paths, seen)
			visit_resource(node.material_overlay, paths, seen)
			if mesh:
				for index in mesh.get_surface_count():
					var material: Material = node.get_active_material(index) if node is MeshInstance3D else mesh.surface_get_material(index)
					visit_resource(material, paths, seen)
	return JSON.stringify([entry, settings, paths], "", true, true).sha256_text()
