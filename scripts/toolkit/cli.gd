extends SceneTree
const Library = preload("res://scripts/toolkit/asset_library.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var library := Library.new()
	library.scan()
	var result: Dictionary = {"ok": library.errors.is_empty(), "errors": library.errors}
	if args.size() > 0 and args[0] == "assets":
		result["categories"] = Library.CATEGORIES
		result["assets"] = library.list_assets(args[1] if args.size() > 1 else "")
	elif args.size() > 1 and args[0] == "roads":
		var data = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
		if data is Dictionary:
			result = preload("res://scripts/toolkit/road_builder.gd").plan(data.get("roads", []))
			result["ok"] = result.errors.is_empty()
		else:
			result = {"ok":false,"errors":["Invalid JSON config"]}
	else:
		result = {"ok": false, "errors": ["Unknown command"]}
	print("TOOLKIT_RESULT " + JSON.stringify(result))
	quit(0 if result.ok else 1)
