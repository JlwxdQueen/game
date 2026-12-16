@tool
extends EditorPlugin
const Edits = preload("res://scripts/toolkit/edit_operations.gd")
const Library = preload("res://scripts/toolkit/asset_library.gd")
const Placement = preload("res://scripts/toolkit/placement.gd")
var dock: VBoxContainer
var assets: ItemList
var transforms: LineEdit
var stamp_index := 0
var options: LineEdit
var height: SpinBox
var brush: CheckBox
var paint: CheckBox
var config: LineEdit
var status: Label
var library: RefCounted
var last_point := Vector3.INF

func _enter_tree() -> void:
	library = Library.new()
	library.scan()
	dock = VBoxContainer.new()
	dock.name = "World Toolkit"
	config = LineEdit.new()
	config.text = "res://resources/toolkit/examples/residential.json"
	config.tooltip_text = "JSON config path"
	dock.add_child(config)
	button("Preview config / replace Generated",preview)
	button("Validate current level",validate_level)
	assets = ItemList.new()
	assets.custom_minimum_size = Vector2(220,180)
	for entry in library.list_assets():
		if entry.kind in ["profile","scene","recipe"]:
			assets.add_item(entry.id + "  [" + entry.category + "]")
			assets.set_item_metadata(assets.item_count-1,entry.id)
	dock.add_child(assets)
	options = LineEdit.new()
	options.text = "{}"
	options.tooltip_text = 'Asset options JSON, e.g. {"floors":3,"paint":"714a45"}'
	dock.add_child(options)
	transforms = LineEdit.new()
	transforms.text = '{"seed":2003,"spacing":3,"rotation_min":0,"rotation_max":0,"scale_min":1,"scale_max":1}'
	transforms.tooltip_text = "Placement / brush settings JSON"
	dock.add_child(transforms)
	paint = CheckBox.new()
	paint.text = "Paint asset (left click in 3D)"
	dock.add_child(paint)
	brush = CheckBox.new()
	brush.text = "Brush (drag; spacing 3m)"
	dock.add_child(brush)
	height = SpinBox.new()
	height.min_value = -10
	height.max_value = 40
	height.step = .01
	height.prefix = "Surface Y "
	height.tooltip_text = "Fallback placement plane; use zone surface height"
	dock.add_child(height)
	button("Promote selected Generated object to Manual",promote)
	button("Delete selected Manual object",erase)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.text = "Select asset; open a toolkit preview. Manual survives regeneration."
	dock.add_child(status)
	add_control_to_dock(DOCK_SLOT_RIGHT_UL,dock)
	set_input_event_forwarding_always_enabled()

func button(title: String, callback: Callable) -> void:
	var control := Button.new()
	control.text = title
	control.pressed.connect(callback)
	dock.add_child(control)

func _exit_tree() -> void:
	remove_control_from_docks(dock)
	dock.queue_free()

func invoke(args: Array) -> Dictionary:
	# Reuse the fail-closed CLI wrapper, including its 120s process timeout.
	# Python is already a dependency of ./test and ./dev in this project.
	var output: Array = []
	var command := PackedStringArray([ProjectSettings.globalize_path("res://tools/dev.py")])
	command.append_array(PackedStringArray(args))
	var code := OS.execute("python3",command,output,true)
	var joined := "\n".join(output)
	var report = JSON.parse_string(joined)
	if report is Dictionary and report.has("ok") and (code == 0) == bool(report.ok): return report
	return {"ok":false,"errors":["Toolkit wrapper failed: "+joined]}

func show_result(result: Dictionary) -> void:
	status.text = JSON.stringify(result)

func preview() -> void:
	if not FileAccess.file_exists(config.text):
		status.text = "Config file not found"
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(config.text))
	if not data is Dictionary:
		status.text = "Invalid JSON object"
		return
	var level := get_editor_interface().get_edited_scene_root()
	if level != null and level.get_meta("toolkit_scene",0) == 1:
		data["manual"] = Edits.manual_records(level)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.toolkit-cache"))
	var file := FileAccess.open("res://.toolkit-cache/editor-config.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	# Preview is a disposable candidate; live Manual remains in the edited scene.
	var candidate := "res://.toolkit-cache/candidate.tscn"
	if FileAccess.file_exists(candidate): DirAccess.remove_absolute(ProjectSettings.globalize_path(candidate))
	var result := invoke(["build","res://.toolkit-cache/editor-config.json",candidate])
	if not result.get("ok",false):
		show_result(result)
		return
	var scene: PackedScene = ResourceLoader.load(candidate,"",ResourceLoader.CACHE_MODE_IGNORE)
	if level == null or level.get_meta("toolkit_scene",0) != 1:
		get_editor_interface().open_scene_from_path(candidate)
		show_result(result)
		return
	var temporary := scene.instantiate()
	var replacement := temporary.get_node("Generated")
	Edits.release_external_owners(replacement,replacement)
	temporary.remove_child(replacement)
	var old := level.get_node("Generated")
	var undo := get_undo_redo()
	undo.create_action("Toolkit regenerate Generated")
	undo.add_do_method(self,"swap_generated",level,old,replacement,data)
	undo.add_undo_method(self,"swap_generated",level,replacement,old,level.get_meta("toolkit_config",{}))
	undo.add_do_reference(replacement)
	undo.add_undo_reference(old)
	undo.commit_action()
	temporary.free()
	show_result(result)

func swap_generated(level: Node, old: Node, replacement: Node, data: Dictionary) -> void:
	Edits.swap_generated(level,old,replacement,data)

func own(node: Node, level: Node) -> void:
	Edits.own(node,level)

func validate_level() -> void:
	var level := get_editor_interface().get_edited_scene_root()
	if level == null or level.get_meta("toolkit_scene",0) != 1:
		status.text = "Open a toolkit scene first."
		return
	# Save a temporary snapshot, never overwrite the edited scene.
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.toolkit-cache"))
	var packed := PackedScene.new()
	if packed.pack(level) != OK:
		status.text = "Cannot pack current level"
		return
	ResourceSaver.save(packed,"res://.toolkit-cache/validate.tscn")
	show_result(invoke(["validate-scene","res://.toolkit-cache/validate.tscn"]))

func cached_asset(id: String, settings: Dictionary) -> Node3D:
	var key := str((id+JSON.stringify(settings)).sha256_text())
	var path := "res://.toolkit-cache/asset_"+key+".tscn"
	if not FileAccess.file_exists(path):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.toolkit-cache"))
		var file := FileAccess.open("res://.toolkit-cache/asset.json",FileAccess.WRITE)
		file.store_string(JSON.stringify({"asset":id,"options":settings}))
		file.close()
		var result := invoke(["asset","res://.toolkit-cache/asset.json",path])
		if not result.get("ok",false):
			show_result(result)
			return null
	var scene: PackedScene = ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE)
	var root := scene.instantiate()
	var item: Node3D = root.get_node("Generated").get_child(0)
	item.get_parent().remove_child(item)
	root.free()
	return item

func _forward_3d_gui_input(camera: Camera3D, event: InputEvent) -> int:
	if not paint.button_pressed or assets.get_selected_items().is_empty(): return AFTER_GUI_INPUT_PASS
	var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	var drag: bool = brush.button_pressed and event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT != 0
	if not click and not drag: return AFTER_GUI_INPUT_PASS
	var level := get_editor_interface().get_edited_scene_root()
	if level == null or level.get_meta("toolkit_scene",0) != 1:
		status.text = "Open a toolkit preview first."
		return AFTER_GUI_INPUT_STOP
	var origin := camera.project_ray_origin(event.position)
	var direction := camera.project_ray_normal(event.position)
	var hit = Plane(Vector3.UP,height.value).intersects_ray(origin,direction)
	var query := PhysicsRayQueryParameters3D.create(origin,origin+direction*1000)
	var surface := camera.get_world_3d().direct_space_state.intersect_ray(query)
	if not surface.is_empty() and surface.normal.y > .9: hit = surface.position
	if hit == null: return AFTER_GUI_INPUT_STOP
	var point: Vector3 = hit
	# Grid snap avoids submillimetre drift; explicit plane is deterministic in editor.
	point = point.snapped(Vector3(.25,.01,.25))
	var placement_options = JSON.parse_string(transforms.text)
	if not placement_options is Dictionary:
		status.text = "Placement settings must be a JSON object"
		return AFTER_GUI_INPUT_STOP
	if drag and point.distance_to(last_point) < maxf(.25,float(placement_options.get("spacing",3))): return AFTER_GUI_INPUT_STOP
	var id: String = assets.get_item_metadata(assets.get_selected_items()[0])
	var settings = JSON.parse_string(options.text)
	if not settings is Dictionary:
		status.text = "Options must be a JSON object"
		return AFTER_GUI_INPUT_STOP
	var entry: Dictionary = library.entries[id]
	var data: Dictionary = level.get_meta("toolkit_config",{})
	var network := preload("res://scripts/toolkit/road_builder.gd").plan(data.get("roads",[]))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(placement_options.get("seed",2003))+stamp_index
	var angle := rng.randf_range(float(placement_options.get("rotation_min",0)),float(placement_options.get("rotation_max",0)))
	var size := rng.randf_range(float(placement_options.get("scale_min",1)),float(placement_options.get("scale_max",1)))
	if size <= 0 or size > 2:
		status.text = "Scale must be >0 and <=2"
		return AFTER_GUI_INPUT_STOP
	var item := {"asset":id,"at":[point.x,point.y,point.z],"rotation":angle,"scale":size,"options":settings}
	var occupied: Array = []
	for layer in [level.get_node("Generated"),level.get_node("Manual")]:
		for other in layer.get_children():
			if other.has_meta("placement"):
				var existing: Dictionary = other.get_meta("placement").duplicate(true)
				existing.at = [other.position.x,other.position.y,other.position.z]
				if library.entries.has(existing.asset): occupied.append(Placement.footprint(existing,library.entries[existing.asset]))
	var valid_zone := ""
	for zone_id in data.get("zones",{}):
		var zone: Dictionary = data.zones[zone_id]
		if Placement.allowed(item,entry,zone,network,occupied,data.get("protected",[])).is_empty():
			valid_zone = zone_id
			break
	if valid_zone.is_empty():
		status.text = "No allowed free zone at this point/surface; check Y and config."
		return AFTER_GUI_INPUT_STOP
	item.zone = valid_zone
	item.id = "manual_"+str(Time.get_ticks_usec())
	var node := cached_asset(id,settings)
	if node == null: return AFTER_GUI_INPUT_STOP
	node.position = point
	node.rotation.y = deg_to_rad(angle)
	node.scale = Vector3.ONE*size
	stamp_index += 1
	node.set_meta("placement",item)
	var manual := level.get_node("Manual")
	var undo := get_undo_redo()
	undo.create_action("Toolkit paint " + id)
	undo.add_do_method(self,"attach",manual,node,level)
	undo.add_undo_method(manual,"remove_child",node)
	undo.add_do_reference(node)
	undo.commit_action()
	last_point = point
	status.text = "Placed " + id + " in " + valid_zone
	return AFTER_GUI_INPUT_STOP

func attach(parent: Node, node: Node, level: Node) -> void:
	Edits.attach(parent,node,level)

func selected_item(layer_name: String) -> Node:
	var level := get_editor_interface().get_edited_scene_root()
	if level == null: return null
	var layer := level.get_node_or_null(layer_name)
	if layer == null: return null
	for selected in get_editor_interface().get_selection().get_selected_nodes():
		var node: Node = selected
		while node != null and node != level:
			if node.get_parent() == layer: return node
			node = node.get_parent()
	return null

func erase() -> void:
	var node := selected_item("Manual")
	if node == null: return
	var parent := node.get_parent()
	var level := get_editor_interface().get_edited_scene_root()
	var undo := get_undo_redo()
	undo.create_action("Toolkit erase Manual")
	undo.add_do_method(parent,"remove_child",node)
	undo.add_undo_method(self,"attach",parent,node,level)
	undo.add_undo_reference(node)
	undo.commit_action()

func promote() -> void:
	var node := selected_item("Generated")
	if node == null or not node.has_meta("placement"): return
	var level := get_editor_interface().get_edited_scene_root()
	var source := node.get_parent()
	var target := level.get_node("Manual")
	var undo := get_undo_redo()
	undo.create_action("Toolkit promote to Manual")
	undo.add_do_method(self,"move",node,source,target,level)
	undo.add_undo_method(self,"move",node,target,source,level)
	undo.commit_action()

func move(node: Node, source: Node, target: Node, level: Node) -> void:
	Edits.move(node,source,target,level)

func _handles(object: Object) -> bool:
	return object is Node3D
