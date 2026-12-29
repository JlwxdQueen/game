@tool
extends RefCounted

const Profile = preload("res://scripts/building_profile.gd")
const CATEGORIES = ["buildings", "architecture", "roads", "vehicles", "street", "industrial", "port", "vegetation", "signage", "decals", "materials", "characters"]
var entries: Dictionary = {}
var errors: Array[String] = []

func scan(folder: String = "res://resources/toolkit/assets") -> void:
	entries.clear()
	errors.clear()
	var files := DirAccess.get_files_at(folder)
	files.sort()
	for file in files:
		if not file.ends_with(".json"):
			continue
		var data = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(file)))
		if not data is Array:
			errors.append(file + ": expected array")
			continue
		for entry in data:
			register(entry, file)

func register(entry: Variant, source: String = "API") -> bool:
	if not entry is Dictionary:
		errors.append(source + ": expected asset object")
		return false
	var id := str(entry.get("id", ""))
	if id.is_empty() or entries.has(id):
		errors.append(source + ": missing or duplicate id " + id)
		return false
	if not entry.get("category", "") in CATEGORIES or not entry.get("kind", "") in ["profile", "scene", "recipe", "material", "road"]:
		errors.append(id + ": unknown category/kind")
		return false
	var size = entry.get("size", [])
	if not size is Array or size.size() != 3 or size.any(func(v): return not (v is float or v is int) or v <= 0):
		errors.append(id + ": size must contain three positive numbers")
		return false
	if not entry.get("zones", null) is Array or not entry.get("collision", null) is bool or not entry.get("materials", null) is Array:
		errors.append(id + ": zones, collision and materials metadata required")
		return false
	if entry.kind in ["scene","profile"] and (not entry.get("path",null) is String or not entry.path.begins_with("res://")):
		errors.append(id + ": scene/profile requires project resource path")
		return false
	if entry.has("path") and (not entry.path is String or not ResourceLoader.exists(entry.path)):
		errors.append(id + ": missing resource " + str(entry.path))
		return false
	if entry.kind in ["scene","profile"]:
		var resource: Resource = load(entry.path)
		if (entry.kind == "scene" and not resource is PackedScene) or (entry.kind == "profile" and not resource is Profile):
			errors.append(id + ": resource type does not match asset kind")
			return false
	if entry.kind == "recipe" and not entry.get("recipe","") in ["yard","storefront","planting","street_finish","trash_cluster","bench","food_cart","papers","crate","container","shopfront","warehouse"]:
		errors.append(id + ": unknown recipe; register a PackedScene for a new model")
		return false
	entries[id] = entry.duplicate(true)
	return true

func list_assets(category: String = "") -> Array:
	var result: Array = []
	for id in entries.keys():
		if category.is_empty() or entries[id].category == category:
			result.append(entries[id].duplicate(true))
	result.sort_custom(func(a, b): return a.id < b.id)
	return result
