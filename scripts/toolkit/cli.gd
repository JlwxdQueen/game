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
	elif args.size() > 1 and args[0] == "traffic":
		var data = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
		if data is Dictionary:
			var network := preload("res://scripts/toolkit/road_builder.gd").plan(data.get("roads",[]))
			result = preload("res://scripts/toolkit/traffic_builder.gd").plan(network,data.get("traffic",{}))
			result.errors.append_array(network.errors)
			result["ok"] = result.errors.is_empty()
		else: result = {"ok":false,"errors":["Invalid config"]}
	elif args.size() > 1 and args[0] == "scatter":
		var data = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
		if data is Dictionary:
			var network := preload("res://scripts/toolkit/road_builder.gd").plan(data.get("roads",[]))
			result = preload("res://scripts/toolkit/placement.gd").scatter(data.get("scatter",[]),data.get("zones",{}),library.entries,network,[],data.get("protected",[]),int(data.get("seed",2003)))
			result.errors.append_array(network.errors)
			result["ok"] = result.errors.is_empty()
		else: result = {"ok":false,"errors":["Invalid config"]}
	elif args.size() > 2 and args[0] == "asset":
		var data = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
		if data is Dictionary and library.entries.has(data.get("asset", "")):
			var entry: Dictionary = library.entries[data.asset]
			var factory = preload("res://scripts/toolkit/asset_factory.gd")
			var errors: Array = factory.check(entry,data.get("options",{}))
			if errors.is_empty() and entry.kind in ["profile","scene","recipe"]:
				var exporter = preload("res://scripts/toolkit/scene_export.gd")
				var scene: Node3D = exporter.skeleton(root)
				factory.create(scene.get_node("Generated"),entry,data.get("options",{}))
				result = exporter.save(scene,args[2])
				scene.free()
			else: result = {"ok":false,"errors":errors if not errors.is_empty() else ["Asset kind cannot be instantiated"]}
		else: result = {"ok":false,"errors":["Invalid config or unknown asset"]}
	else:
		result = {"ok": false, "errors": ["Unknown command"]}
	print("TOOLKIT_RESULT " + JSON.stringify(result))
	quit(0 if result.ok else 1)
