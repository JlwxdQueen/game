extends RefCounted

const Stage = preload("res://scripts/toolkit/showcase_stage.gd")
const Inspect = preload("res://scripts/toolkit/showcase_inspection.gd")
const Fingerprint = preload("res://scripts/toolkit/showcase_fingerprint.gd")
const CACHE := "res://.toolkit-cache/showcase-audit"
const CAPTURE_SIZE := Vector2i(640, 400)
const TILE_SIZE := Vector2i(320, 200)
const COLUMNS := 4
const PAGE_CAPACITY := 12
const STANDARD_SAMPLE := 3

var viewport: SubViewport
var stage: Node3D
var label: Label
var cache := CACHE
var settings := {}
var fingerprint := Fingerprint.new()

static func fail(message: String) -> Dictionary:
	return {"ok":false, "errors":[message]}

func run(window: Window, library: RefCounted, args: PackedStringArray) -> Dictionary:
	var options := parse(args)
	if not options.ok:
		return options
	cache = options.cache
	if options.action == "accept":
		return accept(options)
	var entries: Array = []
	for id in options.ids:
		if not library.entries.has(id):
			return fail("Unknown asset: " + id)
	for entry in library.list_assets():
		if options.action == "check":
			entries.append(entry)
		elif entry.kind in ["recipe", "profile", "scene"]:
			if options.ids.is_empty() or entry.id in options.ids:
				entries.append(entry)
		elif entry.id in options.ids:
			return fail("Asset has no standalone showcase model: " + entry.id)
	if options.action == "check":
		return check_catalog(window, entries)
	if DisplayServer.get_name() == "headless":
		return fail("Image capture requires a rendering display")
	setup(window)
	var result := await capture(entries, options.mode)
	viewport.free()
	return result

func parse(args: PackedStringArray) -> Dictionary:
	if args.is_empty() or not args[0] in ["review", "check", "accept"]:
		return fail("Usage: ./dev showcase review [--mode quick|standard|exhaustive] [--id ID] | check | accept MANIFEST [--id ID]")
	var options := {"ok":true, "action":args[0], "mode":"standard", "ids":[], "cache":CACHE, "manifest":""}
	var cursor := 1
	if options.action == "accept":
		if args.size() < 2:
			return fail("accept requires a review manifest")
		options.manifest = args[1]
		cursor = 2
	while cursor < args.size():
		if cursor + 1 >= args.size():
			return fail("Missing argument for " + args[cursor])
		var value := args[cursor+1]
		match args[cursor]:
			"--mode":
				if options.action != "review" or not value in ["quick", "standard", "exhaustive"]:
					return fail("Invalid review mode: " + value)
				options.mode = value
			"--id":
				if options.action == "check":
					return fail("check always validates the full catalog")
				options.ids.append(value)
			"--cache":
				if not value.begins_with("res://.toolkit-cache/") or ".." in value or "\\" in value:
					return fail("Cache must be inside res://.toolkit-cache/")
				options.cache = value.trim_suffix("/")
			_:
				return fail("Unknown showcase option: " + args[cursor])
		cursor += 2
	return options

func check_catalog(window: Window, entries: Array) -> Dictionary:
	var result := {"ok":true, "catalog":entries.size(), "placeable":0, "issues":{}, "warning_assets":0}
	var container := Node3D.new()
	window.add_child(container)
	for entry in entries:
		var metadata := Inspect.metadata(entry)
		if metadata.errors.is_empty() and entry.kind in ["recipe", "profile", "scene"]:
			result.placeable += 1
			var subject: Node3D = Stage.Factory.create(container, entry)
			var inspected := Inspect.model(entry, subject)
			metadata.errors.append_array(inspected.errors)
			metadata.warnings.append_array(inspected.warnings)
			subject.free()
		if not metadata.errors.is_empty() or not metadata.warnings.is_empty():
			result.issues[entry.id] = metadata
		if not metadata.warnings.is_empty():
			result.warning_assets += 1
		result.ok = result.ok and metadata.errors.is_empty()
	container.free()
	return result

func setup(window: Window) -> void:
	viewport = SubViewport.new()
	viewport.size = CAPTURE_SIZE
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	window.add_child(viewport)
	stage = Stage.new()
	viewport.add_child(stage)
	label = Label.new()
	label.position = Vector2(12, 354)
	label.size = Vector2(616, 42)
	label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	viewport.add_child(label)
	settings = {
		"schema":1, "size":str(CAPTURE_SIZE), "views":Stage.VIEW_COUNT, "label":str(label.position),
		"font_size":28, "engine":Engine.get_version_info()["string"],
		"platform":OS.get_name(), "renderer":RenderingServer.get_current_rendering_method(),
		"driver":RenderingServer.get_current_rendering_driver_name(),
		"adapter":RenderingServer.get_video_adapter_name(),
	}

func capture(entries: Array, mode: String) -> Dictionary:
	var run_path := cache.path_join("runs").path_join(str(OS.get_process_id()) + "-" + str(Time.get_ticks_usec()))
	if mkdir(run_path) != OK:
		return fail("Cannot create " + run_path)
	var result := {
		"ok":true, "mode":mode, "manifest":run_path.path_join("manifest.json"),
		"changed":[], "unchanged":0, "identical":0, "cache_hits":0, "sheets":[],
		"pairs":[], "game_frames":[], "detail_candidates":[], "assets":{},
	}
	var categories := {}
	var active: Array = []
	for entry in entries:
		var metadata := Inspect.metadata(entry)
		if not metadata.errors.is_empty():
			return fail(str(entry.id) + ": " + str(metadata.errors))
		stage.stage(entry)
		var key := fingerprint.key(entry, stage, settings)
		var folder := cache.path_join("images").path_join(entry.id).path_join(key)
		var baseline := read_json(cache.path_join("accepted").path_join(entry.id + ".json"))
		var frames := view_paths(folder)
		var cached := frames.all(func(path): return FileAccess.file_exists(path))
		result.cache_hits += int(cached)
		if mode != "exhaustive" and baseline.get("key") == key and cached:
			result.unchanged += 1
			continue
		if not cached:
			if mkdir(folder) != OK:
				return fail("Cannot create " + folder)
			label.text = entry.id
			for index in Stage.VIEW_COUNT:
				if FileAccess.file_exists(frames[index]):
					continue
				stage.orbit(index)
				var image: Image = await stage.capture_frame()
				if save_image(image, frames[index]) != OK:
					return fail("Cannot save " + frames[index])
		var digests: Array = frames.map(func(path): return FileAccess.get_sha256(path))
		var old_digests: Array = baseline.get("digests", [])
		var preferred := primary_view(entry)
		var changed_views: Array = range(Stage.VIEW_COUNT)
		if old_digests.size() == Stage.VIEW_COUNT and mode != "exhaustive":
			changed_views = changed_views.filter(func(i): return digests[i] != old_digests[i])
			if changed_views.is_empty():
				result.identical += 1
				continue
		var hero: int = preferred if preferred in changed_views else changed_views[0]
		var item := {
			"id":entry.id, "key":key, "category":entry.category, "digests":digests,
			"hero":hero, "changed_views":changed_views, "views":frames
		}
		result.assets[entry.id] = item
		result.changed.append(entry.id)
		active.append(entry)
		if not categories.has(entry.category):
			categories[entry.category] = []
		categories[entry.category].append(item)
		if old_digests.size() == Stage.VIEW_COUNT and valid_key(baseline.get("key")):
			var previous := view_paths(cache.path_join("images").path_join(entry.id).path_join(baseline.key))
			if FileAccess.file_exists(previous[hero]) and old_digests[hero] != digests[hero]:
				var pair := run_path.path_join("pair-" + entry.id + ".png")
				if compose([previous[hero], frames[hero]], 2, pair) != OK:
					return fail("Cannot compose " + pair)
				result.pairs.append(pair)
	for category in categories:
		var items: Array = categories[category]
		var pages := page_sizes(items.size())
		var start := 0
		for page in pages.size():
			var tiles: Array = []
			for item in items.slice(start, start + pages[page]):
				tiles.append(item.views[item.hero])
			var path := run_path.path_join("%s-%02d.png" % [category, page+1])
			if compose(tiles, COLUMNS, path) != OK:
				return fail("Cannot compose " + path)
			result.sheets.append(path)
			start += pages[page]
	if mode != "quick":
		var sampled := {}
		for entry in sample(active):
			var item: Dictionary = result.assets[entry.id]
			var extra: Array = item.changed_views.filter(func(view): return view != item.hero)
			if not extra.is_empty():
				var view: int = (item.hero + 4) % Stage.VIEW_COUNT
				result.detail_candidates.append(item.views[view if view in extra else extra[0]])
			var path: String = item.views[0].get_base_dir().path_join("game.png")
			if not FileAccess.file_exists(path):
				stage.stage(entry)
				stage.game_camera()
				label.text = entry.id
				if save_image(await stage.capture_frame(), path) != OK:
					return fail("Cannot save " + path)
			var accepted := read_json(cache.path_join("accepted").path_join(entry.id + ".json"))
			var prior: String = str(accepted.get("game_digest", ""))
			item["game_digest"] = FileAccess.get_sha256(path)
			if prior != item.game_digest:
				sampled[entry.id] = path
		result.game_frames = sampled.values()
	if write_json(result.manifest, result) != OK:
		return fail("Cannot save " + result.manifest)
	result.erase("assets")
	return result

static func sample(entries: Array) -> Array:
	var result: Array = []
	var categories := {}
	for entry in entries:
		if not categories.has(entry.category):
			result.append(entry)
			categories[entry.category] = true
			if result.size() == STANDARD_SAMPLE:
				return result
	for entry in entries:
		if result.size() == STANDARD_SAMPLE:
			break
		if entry not in result:
			result.append(entry)
	return result

static func primary_view(entry: Dictionary) -> int:
	if entry.has("showcase_view"):
		return int(entry.showcase_view)
	match entry.category:
		"roads", "decals": return 0
		"vehicles": return 3 # Front three-quarter view: vehicle nose points along -Z.
	return 1

static func page_sizes(count: int) -> Array[int]:
	if count > PAGE_CAPACITY and count < 16:
		return [8, count - 8]
	var pages := ceili(float(count) / PAGE_CAPACITY)
	var sizes: Array[int] = []
	for index in pages:
		sizes.append(floori(float(count) / pages) + int(index < count % pages))
	return sizes

static func view_paths(folder: String) -> Array:
	return range(Stage.VIEW_COUNT).map(func(index): return folder.path_join("view-%d.png" % index))

static func compose(paths: Array, columns: int, output: String) -> Error:
	columns = mini(columns, paths.size())
	var rows := ceili(float(paths.size()) / columns)
	var image := Image.create_empty(columns * TILE_SIZE.x, rows * TILE_SIZE.y, false, Image.FORMAT_RGBA8)
	image.fill(Color("#24272b"))
	for index in paths.size():
		var tile := Image.load_from_file(paths[index])
		if tile == null or tile.is_empty():
			return ERR_FILE_CORRUPT
		tile.convert(Image.FORMAT_RGBA8)
		tile.resize(TILE_SIZE.x, TILE_SIZE.y, Image.INTERPOLATE_LANCZOS)
		image.blit_rect(tile, Rect2i(Vector2i.ZERO, TILE_SIZE),
			Vector2i(index % columns, floori(float(index) / columns)) * TILE_SIZE)
	return save_image(image, output)

func accept(options: Dictionary) -> Dictionary:
	var path: String = options.manifest
	if not path.begins_with(cache.path_join("runs") + "/") or ".." in path or path.get_file() != "manifest.json":
		return fail("Expected a manifest from showcase review in this cache")
	var manifest := read_json(path)
	if not manifest.get("ok", false) or not manifest.get("assets") is Dictionary:
		return fail("Invalid review manifest")
	var ids: Array = options.ids if not options.ids.is_empty() else manifest.assets.keys()
	for id in ids:
		if not manifest.assets.has(id) or not (str(id).is_valid_identifier() or str(id).replace("-", "_").is_valid_identifier()):
			return fail("ID absent from review manifest: " + str(id))
		var item: Variant = manifest.assets[id]
		if not item is Dictionary or not valid_key(item.get("key")) or not item.get("digests") is Array or item.digests.size() != Stage.VIEW_COUNT:
			return fail("Invalid capture record for " + id)
		var frames := view_paths(cache.path_join("images").path_join(id).path_join(item.key))
		for index in frames.size():
			if not FileAccess.file_exists(frames[index]) or FileAccess.get_sha256(frames[index]) != item.digests[index]:
				return fail("Capture missing or changed since review: " + frames[index])
	var output := cache.path_join("accepted")
	if mkdir(output) != OK:
		return fail("Cannot create " + output)
	for id in ids:
		if write_json(output.path_join(id + ".json"), manifest.assets[id]) != OK:
			return fail("Cannot record acceptance for " + id)
	return {"ok":true, "accepted":ids}

static func valid_key(key: Variant) -> bool:
	return key is String and key.length() == 64 and key.is_valid_hex_number() and not key.begins_with("-") and not key.begins_with("+")

static func mkdir(path: String) -> Error:
	return DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))

static func save_image(image: Image, path: String) -> Error:
	var temporary := path + ".tmp-" + str(OS.get_process_id())
	var error := image.save_png(temporary)
	return DirAccess.rename_absolute(temporary, path) if error == OK else error

static func read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return {}
	return json.data

static func write_json(path: String, data: Dictionary) -> Error:
	var temporary := path + ".tmp-" + str(OS.get_process_id())
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	var stored := file.store_string(JSON.stringify(data))
	file.close()
	return DirAccess.rename_absolute(temporary, path) if stored else ERR_FILE_CANT_WRITE
