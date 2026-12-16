extends RefCounted
const Factory = preload("res://scripts/toolkit/asset_factory.gd")

static func own(node: Node, root: Node) -> void:
	if node != root and node.owner == null: node.owner = root
	for child in node.get_children(): own(child,root)

static func clear_external_owners(node: Node, old_root: Node) -> void:
	if node.owner == old_root: node.owner = null
	for child in node.get_children(): clear_external_owners(child,old_root)

static func skeleton(parent: Node) -> Node3D:
	var root := Node3D.new()
	root.name = "ToolkitLevel"
	root.set_meta("toolkit_scene",1)
	parent.add_child(root)
	for title in ["Generated","Manual"]:
		var layer := Node3D.new()
		layer.name = title
		root.add_child(layer)
	return root

static func safe_path(path: String) -> bool:
	return path.begins_with("res://") and path.ends_with(".tscn") and not ".." in path and not path.begins_with("res://.godot/") and not path.begins_with("res://addons/")

static func restore_manual(root: Node3D, path: String, preserve_manual: bool = true) -> Dictionary:
	if not safe_path(path): return {"ok":false,"errors":["Output must be a project .tscn outside addons/.godot; no parent traversal"]}
	if FileAccess.file_exists(path):
		var existing: Resource = ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE)
		if not existing is PackedScene: return {"ok":false,"errors":["Output is not a PackedScene"]}
		var old: Node = existing.instantiate()
		if old.get_meta("toolkit_scene",0) != 1:
			old.free()
			return {"ok":false,"errors":["Refusing to overwrite a scene not owned by toolkit"]}
		if preserve_manual:
			var manual := old.get_node_or_null("Manual")
			if manual:
				for child in manual.get_children():
					clear_external_owners(child,old)
					manual.remove_child(child)
					root.get_node("Manual").add_child(child)
		old.free()
	return {"ok":true,"errors":[]}

static func save(root: Node3D, path: String, preserve_manual: bool = true) -> Dictionary:
	var checked := restore_manual(root,path,preserve_manual)
	if not checked.ok: return checked
	Factory.freeze(root.get_node("Generated"),root)
	own(root,root)
	var packed := PackedScene.new()
	var error := packed.pack(root)
	if error != OK: return {"ok":false,"errors":["Cannot pack scene: " + str(error)]}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var temporary := path.trim_suffix(".tscn") + ".toolkit-tmp."+str(Time.get_ticks_usec())+".tscn"
	error = ResourceSaver.save(packed,temporary)
	if error == OK: error = DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),ProjectSettings.globalize_path(path))
	return {"ok":error == OK,"output":path,"errors":[] if error == OK else ["Save failed: " + str(error)]}
