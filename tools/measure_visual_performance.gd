extends SceneTree
var world: Node3D
var results: Array = []
func _initialize() -> void:
	call_deferred("measure")
func sample(label: String) -> void:
	for i in 45:
		await process_frame
	var started := Time.get_ticks_usec()
	var draw_calls := 0.0
	var primitives := 0.0
	for i in 180:
		await process_frame
		draw_calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		primitives += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	var duration := (Time.get_ticks_usec() - started) / 1000000.0
	var result := {"view":label, "frames":180, "elapsed_seconds":duration, "observed_fps":180.0/duration, "mean_draw_calls":draw_calls/180.0, "mean_primitives":primitives/180.0}
	results.append(result)
	print(JSON.stringify(result))
func measure() -> void:
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	world.begin_turn()
	await sample("home_gameplay_1280x800")
	world.set_process(false)
	world.camera.global_position = Vector3(-48,26,42)
	world.camera.look_at(Vector3(-48,0,24))
	await sample("reference_street_1280x800")
	var file := FileAccess.open("res://visual-performance.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"renderer":"Forward+ Metal", "device":RenderingServer.get_video_adapter_name(), "notes":"Visible window on this Mac; measured cadence includes vsync and OS scheduling, not an uncapped GPU benchmark.", "views":results}, "\t"))
	world.queue_free()
	await process_frame
	quit()
