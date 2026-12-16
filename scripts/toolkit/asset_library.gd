@tool
extends RefCounted

const CATEGORIES = ["buildings", "architecture", "roads", "vehicles", "street", "industrial", "port", "vegetation", "signage", "decals", "materials"]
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
	if entry.has("path") and not ResourceLoader.exists(entry.path):
		errors.append(id + ": missing resource " + str(entry.path))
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
