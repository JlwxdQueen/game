@tool
extends RefCounted
# Scene-tree operations shared by EditorUndoRedoManager and headless UndoRedo tests.
static func release_external_owners(node: Node, subtree: Node) -> void:
	if node.owner != null and node.owner != subtree and not subtree.is_ancestor_of(node.owner): node.owner = null
	for child in node.get_children(): release_external_owners(child,subtree)

static func own(node: Node, level: Node) -> void:
	if node.owner == null: node.owner = level
	for child in node.get_children(): own(child,level)

static func attach(parent: Node, node: Node, level: Node) -> void:
	release_external_owners(node,node)
	parent.add_child(node)
	own(node,level)

static func move(node: Node, source: Node, target: Node, level: Node) -> void:
	source.remove_child(node)
	attach(target,node,level)

static func manual_records(level: Node) -> Array:
	var records: Array = []
	var layer := level.get_node_or_null("Manual")
	if layer == null: return records
	for node in layer.get_children():
		if not node.has_meta("placement"): continue
		var item: Dictionary = node.get_meta("placement").duplicate(true)
		item.at = [node.position.x,node.position.y,node.position.z]
		item.rotation = rad_to_deg(node.rotation.y)
		item.scale = node.scale.x
		records.append(item)
	return records

static func swap_generated(level: Node, old: Node, replacement: Node, data: Dictionary) -> void:
	level.remove_child(old)
	attach(level,replacement,level)
	replacement.name = "Generated"
	level.set_meta("toolkit_config",data.duplicate(true))
