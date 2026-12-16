extends SceneTree

# Import a generated albedo sheet into deliberately small game textures.
# This is an asset build step; gameplay never slices or resizes images.
const NAMES := ["brick_red", "brick_tan", "sidewalk", "asphalt", "roof", "metal", "window", "shopfront", "shutter", "sign_deli", "sign_records", "wood", "paper", "awning", "dumpster", "paint"]
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Pass the atlas file after --")
		quit(1)
		return
	var atlas := Image.load_from_file(args[0])
	if atlas == null:
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute("res://assets/textures/ps2")
	for i in NAMES.size():
		var area := Rect2i(i % 4 * atlas.get_width() / 4, i / 4 * atlas.get_height() / 4, atlas.get_width() / 4, atlas.get_height() / 4)
		var tile := atlas.get_region(area)
		tile.resize(128 if NAMES[i] == "asphalt" else 256, 128 if NAMES[i] == "asphalt" else 256, Image.INTERPOLATE_LANCZOS)
		var err := tile.save_png("res://assets/textures/ps2/" + NAMES[i] + ".png")
		if err != OK:
			quit(1)
			return
		if NAMES[i] == "paint":
			tile.convert(Image.FORMAT_RGBA8)
			for y in 256:
				for x in 256:
					var pixel := tile.get_pixel(x, y)
					var value := pixel.r * 0.299 + pixel.g * 0.587 + pixel.b * 0.114
					var alpha := smoothstep(0.055, 0.20, value)
					tile.set_pixel(x, y, Color(0.65 + value * 0.35, 0.65 + value * 0.35, 0.65 + value * 0.35, alpha))
			tile.save_png("res://assets/textures/ps2/road_paint.png")
	var metal := atlas.get_region(Rect2i(atlas.get_width() / 4, atlas.get_height() / 4, atlas.get_width() / 4, atlas.get_height() / 4))
	metal.resize(256, 256, Image.INTERPOLATE_LANCZOS)
	for name in ["fabric", "car_paint", "rubber"]:
		var derived := metal.duplicate() as Image
		derived.convert(Image.FORMAT_RGB8)
		for y in 256:
			for x in 256:
				var p := derived.get_pixel(x, y)
				var value := p.r * 0.299 + p.g * 0.587 + p.b * 0.114
				var shade := 0.68 + value * 0.3 if name == "fabric" else 0.8 + value * 0.19
				derived.set_pixel(x, y, Color(shade, shade, shade))
		derived.save_png("res://assets/textures/ps2/" + name + ".png")
	# Soft alpha stencil for old tyre scuffs, composited over photographic asphalt.
	var tracks := Image.create(128, 256, false, Image.FORMAT_RGBA8)
	for y in 256:
		for x in 128:
			var u := float(x) / 128.0
			var v := float(y) / 256.0
			var curve := sin(v * 2.8) * 0.1
			var d := minf(absf(u - 0.28 - curve), absf(u - 0.72 - curve))
			var edge := 1.0 - smoothstep(0.028, 0.065, d)
			var fade := sin(v * PI) * (0.65 + 0.35 * sin(y * 0.9))
			tracks.set_pixel(x, y, Color(0.065, 0.06, 0.05, edge * fade * 0.32))
	tracks.save_png("res://assets/textures/ps2/tire_scuffs.png")
	print("Imported 16 low-resolution material tiles and chipped paint mask")
	quit()
