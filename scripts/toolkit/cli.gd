extends SceneTree
const Library = preload("res://scripts/toolkit/asset_library.gd")
const Toolkit = preload("res://scripts/toolkit/district_tool.gd")
const Factory = preload("res://scripts/toolkit/asset_factory.gd")
const Export = preload("res://scripts/toolkit/scene_export.gd")
const Validator = preload("res://scripts/toolkit/world_validator.gd")

func _initialize() -> void:
	call_deferred("run")

func fail(message: String) -> Dictionary:
	return {"ok":false,"errors":[{"message":message}]}

func read_config(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return fail("Config not found: " + path)
	var parser := JSON.new()
	var error := parser.parse(FileAccess.get_file_as_string(path))
	if error != OK: return fail("Invalid JSON at line %d: %s" % [parser.get_error_line(),parser.get_error_message()])
	if not parser.data is Dictionary: return fail("Expected a JSON object")
	return {"ok":true,"data":parser.data}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var result: Dictionary = await execute(args)
	print("TOOLKIT_RESULT " + JSON.stringify(result))
	quit(0 if result.get("ok",false) else 1)

func execute(args: PackedStringArray) -> Dictionary:
	if args.is_empty(): return fail("Usage: ./dev assets|roads|asset|scatter|traffic|plan|validate|build|validate-scene|capture|showcase ...")
	var library := Library.new()
	library.scan()
	if not library.errors.is_empty(): return {"ok":false,"errors":library.errors}
	if args[0] == "assets": return {"ok":true,"errors":[],"categories":Library.CATEGORIES,"assets":library.list_assets(args[1] if args.size()>1 else "")}
	if args[0] == "showcase":
		return await preload("res://scripts/toolkit/showcase_audit.gd").new().run(root, library, args.slice(1))
	if args.size() < 2: return fail("Command requires a config or scene path")
	if args[0] in ["validate-scene","capture"]:
		if not ResourceLoader.exists(args[1]): return fail("Scene not found: "+args[1])
		var packed: Resource = ResourceLoader.load(args[1],"",ResourceLoader.CACHE_MODE_IGNORE)
		if not packed is PackedScene: return fail("Not a PackedScene")
		var scene: Node = packed.instantiate()
		if not scene is Node3D or scene.get_meta("toolkit_scene",0) != 1:
			scene.free()
			return fail("Expected a toolkit Node3D scene")
		root.add_child(scene)
		var result := Validator.inspect(scene)
		if args[0] == "capture" and result.ok:
			if args.size() < 3 or not args[2].begins_with("res://") or not args[2].ends_with(".png") or ".." in args[2]:
				result = fail("capture requires project output.png")
			else:
				root.size = Vector2i(1280,800)
				for i in range(8): await process_frame
				await RenderingServer.frame_post_draw
				var error := root.get_texture().get_image().save_png(args[2])
				result["ok"] = error == OK
				result["capture"] = args[2]
				if error != OK: result.errors.append({"message":"Cannot save capture: "+str(error)})
		scene.free()
		return result
	var loaded := read_config(args[1])
	if not loaded.ok: return loaded
	var data: Dictionary = loaded.data
	if args[0] == "asset":
		if args.size()<3 or not library.entries.has(data.get("asset","")) or not data.get("options",{}) is Dictionary: return fail("asset requires a known asset, options object and output.tscn")
		var entry: Dictionary = library.entries[data.asset]
		var errors := Factory.check(entry,data.get("options",{}))
		if not errors.is_empty(): return {"ok":false,"errors":errors}
		if not entry.kind in ["profile","scene","recipe"]: return fail("Non-placeable asset kind")
		var scene := Export.skeleton(root)
		Factory.create(scene.get_node("Generated"),entry,data.get("options",{}))
		var result := Export.save(scene,args[2])
		scene.free()
		return result
	var schema_errors := Toolkit.schema(data)
	if not schema_errors.is_empty(): return {"ok":false,"errors":schema_errors}
	var network := preload("res://scripts/toolkit/road_builder.gd").plan(data.get("roads",[]))
	if args[0] == "roads":
		network["ok"] = network.errors.is_empty()
		return network
	if not network.errors.is_empty(): return {"ok":false,"errors":network.errors}
	if args[0] == "traffic":
		var result := preload("res://scripts/toolkit/traffic_builder.gd").plan(network,data.get("traffic",{}))
		result["ok"] = result.errors.is_empty()
		return result
	if args[0] == "scatter":
		var result := preload("res://scripts/toolkit/placement.gd").scatter(data.get("scatter",[]),data.get("zones",{}),library.entries,network,[],data.get("protected",[]),int(data.get("seed",2003)))
		result["ok"] = result.errors.is_empty()
		return result
	if not args[0] in ["plan","validate","build"]: return fail("Unknown command: " + args[0])
	if args[0] == "build":
		if args.size()<3 or not Export.safe_path(args[2]): return fail("build requires a safe project output.tscn")
		var manual_by_id := {}
		for item in data.get("manual",[]) + Toolkit.manual_from_file(args[2]): manual_by_id[str(item.get("id",""))] = item
		data.manual = manual_by_id.values()
	var description := Toolkit.plan(data)
	if not description.ok: return {"ok":false,"errors":description.errors}
	var result := {"ok":true,"errors":[],"counts":{"roads":description.network.segments.size(),"placements":description.placements.size(),"lanes":description.traffic.lanes.size()}}
	if args[0] == "plan": result["plan"] = description
	if args[0] != "build": return result
	var scene := Toolkit.build(root,data,description)
	# Legacy batching is deliberately confined to this isolated process, before
	# any Manual content is restored. Never invoke it inside the editor tree.
	if data.get("batch",true):
		preload("res://scripts/city_mesh_batch.gd").finish(scene.get_node("Generated"))
		await process_frame
	var restored := Export.restore_manual(scene,args[2])
	if not restored.ok:
		scene.free()
		return restored
	var validation := Validator.inspect(scene)
	if not validation.ok:
		scene.free()
		return validation
	result["scene_counts"] = validation.counts
	result["warnings"] = validation.warnings
	result.merge(Export.save(scene,args[2],false),true)
	scene.free()
	return result
