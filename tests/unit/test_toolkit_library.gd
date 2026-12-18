extends "res://addons/gut/test.gd"
const Library = preload("res://scripts/toolkit/asset_library.gd")
func test_existing_assets_resolve_and_return_copies() -> void:
	var library := Library.new()
	library.scan()
	assert_eq(library.errors.size(), 0, str(library.errors))
	assert_eq(library.list_assets("buildings").size(), 11)
	assert_eq(library.list_assets("vehicles").size(), 4)
	var assets := library.list_assets()
	assets[0].size[0] = 999
	assert_ne(library.entries[assets[0].id].size[0], 999.0)
func test_invalid_or_duplicate_registration_is_rejected() -> void:
	var library := Library.new()
	library.scan()
	assert_false(library.register(library.entries.sedan))
	assert_false(library.register({"id":"bad"}))
	var entry: Dictionary = library.entries.sedan.duplicate(true)
	entry.id = "missing"
	entry.path = "res://absent.tscn"
	assert_false(library.register(entry))
	assert_false(library.entries.has("missing"))
	entry.id = "wrong_resource_type"
	entry.path = "res://resources/buildings/red_corner.tres"
	assert_false(library.register(entry))
	assert_false(library.register({"id":"unknown_recipe","category":"street","kind":"recipe","recipe":"absent","size":[1,1,1],"zones":["courtyard"],"collision":false,"materials":[]}))
