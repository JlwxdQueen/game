extends SceneTree

func _initialize() -> void:
	call_deferred("capture")

func save_frame(path: String) -> void:
	for i in 35:
		await process_frame
	await RenderingServer.frame_post_draw
	print("Saved ", path, ": ", root.get_texture().get_image().save_png(path))

func capture() -> void:
	var world: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	world.begin_turn()
	await save_frame("res://prototype-preview.png")
	world.set_process(false)
	for child in world.get_children():
		if child is CanvasLayer:
			child.visible = false
	world.camera.global_position = Vector3(-48, 26, 42)
	world.camera.look_at(Vector3(-48, 0, 24))
	await save_frame("res://reference-street-preview.png")
	world.camera.global_position = Vector3(-32, 26, 80)
	world.camera.look_at(Vector3(-32, 0, 62))
	await save_frame("res://reference-courtyard-preview.png")
	world.camera.far = 600
	world.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	world.camera.size = 93
	world.camera.global_position = Vector3(-46, 75, 96)
	world.camera.look_at(Vector3(-46, 0, 34))
	await save_frame("res://demo-block-overview.png")
	world.camera.far = 600
	world.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	world.camera.size = 230
	world.camera.global_position = Vector3(0, 205, 145)
	world.camera.look_at(Vector3.ZERO)
	await save_frame("res://district-overview.png")
	print("Objects: ", Performance.get_monitor(Performance.OBJECT_NODE_COUNT), " draw calls: ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	world.queue_free()
	await process_frame
	quit()
