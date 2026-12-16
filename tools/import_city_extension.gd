extends SceneTree
const NAMES := ["quiet_asphalt", "plain_concrete", "roof_alt", "stone", "hvac", "manhole", "entry_door", "liquor", "awning_blue", "awning_red", "pizza", "barber", "tar_patch", "bag", "cardboard", "adverts"]
func _initialize() -> void:
	var atlas := Image.load_from_file(ProjectSettings.globalize_path("res://assets/textures/ps2-city-extension.png"))
	for i in NAMES.size():
		var area := Rect2i(i % 4 * atlas.get_width() / 4, i / 4 * atlas.get_height() / 4, atlas.get_width() / 4, atlas.get_height() / 4)
		var image := atlas.get_region(area)
		image.resize(256, 256, Image.INTERPOLATE_LANCZOS)
		if NAMES[i] == "manhole":
			image.convert(Image.FORMAT_RGBA8)
			for y in 256:
				for x in 256:
					var pixel := image.get_pixel(x, y)
					pixel.a = 1.0 - smoothstep(0.47, 0.495, Vector2(x / 256.0 - 0.5, y / 256.0 - 0.5).length())
					image.set_pixel(x, y, pixel)
		image.save_png("res://assets/textures/ps2/" + NAMES[i] + ".png")
	var photo := Image.load_from_file(ProjectSettings.globalize_path("res://assets/textures/ps2/asphalt.png"))
	photo.convert(Image.FORMAT_RGBA8)
	for y in photo.get_height():
		for x in photo.get_width():
			var p := photo.get_pixel(x, y)
			var v := p.r * 0.299 + p.g * 0.587 + p.b * 0.114
			photo.set_pixel(x, y, Color(0.06, 0.055, 0.05, (1.0 - smoothstep(0.07, 0.19, v)) * 0.72))
	photo.save_png("res://assets/textures/ps2/crack_decal.png")
	print("Imported extension and separate large-crack mask")
	quit()
