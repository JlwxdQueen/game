extends GutTest

const Audit = preload("res://scripts/toolkit/showcase_audit.gd")
const Fingerprint = preload("res://scripts/toolkit/showcase_fingerprint.gd")
const Library = preload("res://scripts/toolkit/asset_library.gd")
const Stage = preload("res://scripts/toolkit/showcase_stage.gd")

func test_page_sizes_and_mode_defaults() -> void:
	assert_eq(Audit.page_sizes(0), [])
	assert_eq(Audit.page_sizes(4), [4])
	assert_eq(Audit.page_sizes(12), [12])
	assert_eq(Audit.page_sizes(15), [8, 7])
	assert_eq(Audit.page_sizes(21), [11, 10])
	assert_eq(Audit.page_sizes(25), [9, 8, 8])
	assert_eq(Audit.new().parse(PackedStringArray(["review"])).mode, "standard")
	assert_false(Audit.new().parse(PackedStringArray(["review", "--mode", "typo"])).ok)

func test_selected_assets_have_stable_keys_sensitive_to_content_and_settings() -> void:
	var library := Library.new()
	library.scan()
	var stage := Stage.new()
	add_child_autofree(stage)
	var fingerprint := Fingerprint.new()
	var settings := {"resolution":"640x400"}
	for id in ["sedan", "hvac", "papers", "red_corner"]:
		assert_true(library.entries.has(id), id)
		var entry: Dictionary = library.entries[id]
		stage.stage(entry)
		var key := fingerprint.key(entry, stage, settings)
		stage.stage(entry)
		assert_eq(fingerprint.key(entry, stage, settings), key, id)
		assert_ne(fingerprint.key(entry, stage, {"resolution":"1280x800"}), key, id)
		var changed := entry.duplicate(true)
		changed["showcase_view"] = 2
		assert_ne(fingerprint.key(changed, stage, settings), key, id)

func test_compact_sheet_pair_and_explicit_acceptance() -> void:
	var audit := Audit.new()
	audit.cache = "res://.toolkit-cache/showcase-test-" + str(OS.get_process_id()) + "-" + str(Time.get_ticks_usec())
	var key := "sample".sha256_text()
	var paths := Audit.view_paths(audit.cache.path_join("images/sedan").path_join(key))
	var run := audit.cache.path_join("runs/test")
	assert_eq(Audit.mkdir(paths[0].get_base_dir()), OK)
	assert_eq(Audit.mkdir(run), OK)
	var digests: Array = []
	for index in paths.size():
		var fixture := Image.create_empty(32, 20, false, Image.FORMAT_RGBA8)
		fixture.fill(Color.RED if index == 0 else Color.BLUE)
		assert_eq(Audit.save_image(fixture, paths[index]), OK)
		digests.append(FileAccess.get_sha256(paths[index]))
	var pair := run.path_join("pair.png")
	assert_eq(Audit.compose(paths.slice(0, 2), 2, pair), OK)
	var image := Image.load_from_file(pair)
	assert_eq(image.get_size(), Vector2i(640, 200))
	assert_eq(image.get_pixel(10, 10), Color.RED)
	assert_eq(image.get_pixel(330, 10), Color.BLUE)
	var sheet := run.path_join("sheet.png")
	assert_eq(Audit.compose(paths, 4, sheet), OK)
	assert_eq(Image.load_from_file(sheet).get_size(), Vector2i(1280, 400))
	var manifest := run.path_join("manifest.json")
	var options := {"manifest":manifest, "ids":[]}
	assert_eq(Audit.write_json(manifest, {"ok":true, "assets":{"sedan":{"key":key, "digests":digests}}}), OK)
	var accepted := audit.cache.path_join("accepted/sedan.json")
	assert_false(FileAccess.file_exists(accepted))
	assert_true(audit.accept(options).ok)
	assert_eq(Audit.read_json(accepted).key, key)
	assert_eq(DirAccess.remove_absolute(paths[0]), OK)
	assert_false(audit.accept(options).ok)

class FixtureStage extends "res://scripts/toolkit/showcase_stage.gd":
	var color := Color.WHITE
	var direction := 0

	func stage(entry: Dictionary) -> void:
		super.stage(entry)
		color = Color(entry.get("paint", "ffffff"))

	func orbit(angle: int) -> void:
		super.orbit(angle)
		direction = angle

	func capture_frame() -> Image:
		var frame := Image.create_empty(32, 20, false, Image.FORMAT_RGBA8)
		frame.fill(color.darkened(direction / 16.0))
		return frame

func test_review_reports_only_changed_views_after_acceptance() -> void:
	var audit := Audit.new()
	audit.cache = "res://.toolkit-cache/showcase-review-test-" + str(OS.get_process_id()) + "-" + str(Time.get_ticks_usec())
	audit.stage = FixtureStage.new()
	audit.label = Label.new()
	add_child_autofree(audit.stage)
	add_child_autofree(audit.label)
	var library := Library.new()
	library.scan()
	var entries: Array = []
	for id in ["sedan", "hvac", "papers", "red_corner"]:
		entries.append(library.entries[id])
	var initial := await audit.capture(entries, "standard")
	assert_true(initial.ok, str(initial))
	assert_eq(initial.sheets.size(), 4)
	assert_eq(initial.game_frames.size(), 3)
	assert_eq(initial.detail_candidates.size(), 3)
	var pending := await audit.capture(entries, "quick")
	assert_eq(pending.cache_hits, 4)
	assert_eq(pending.changed.size(), 4)
	assert_eq(pending.game_frames.size(), 0)
	assert_true(audit.accept({"manifest":initial.manifest, "ids":[]}).ok)
	var unchanged := await audit.capture(entries, "standard")
	assert_eq(unchanged.unchanged, 4)
	assert_eq(unchanged.sheets, [])
	entries[0]["paint"] = "ee6600"
	var changed := await audit.capture(entries, "quick")
	assert_eq(changed.unchanged, 3)
	assert_eq(changed.changed, ["sedan"])
	assert_eq(changed.sheets.size(), 1)
	assert_eq(changed.pairs.size(), 1)
	entries[0]["showcase_view"] = 2
	assert_true(audit.accept({"manifest":changed.manifest, "ids":[]}).ok)
	var same_pixels := await audit.capture(entries, "quick")
	assert_eq(same_pixels.identical, 1)
	assert_eq(same_pixels.sheets, [])


class ChangedHeroTexture extends "res://scripts/toolkit/showcase_fingerprint.gd":
	var texture_seen := false

	func file_hash(path: String) -> String:
		var digest := super.file_hash(path)
		if path == "res://assets/textures/characters/harbor.png":
			texture_seen = true
			return ("different pixels:" + digest).sha256_text()
		return digest


func test_hero_fingerprint_includes_external_atlas() -> void:
	var library := Library.new()
	library.scan()
	assert_true(library.entries.has("hero"))
	if not library.entries.has("hero"): return
	var entry: Dictionary = library.entries.hero
	var stage := Stage.new()
	add_child_autofree(stage)
	stage.stage(entry)
	var settings := {"resolution":"640x400"}
	var original := Fingerprint.new().key(entry, stage, settings)
	assert_eq(Fingerprint.new().key(entry, stage, settings), original)
	var changed := ChangedHeroTexture.new()
	assert_ne(changed.key(entry, stage, settings), original)
	assert_true(changed.texture_seen)


func test_hero_review_skips_accepted_unchanged_views() -> void:
	var library := Library.new()
	library.scan()
	assert_true(library.entries.has("hero"))
	if not library.entries.has("hero"): return
	var audit := Audit.new()
	audit.cache = "res://.toolkit-cache/showcase-hero-test-%s-%s" % [OS.get_process_id(), Time.get_ticks_usec()]
	audit.stage = FixtureStage.new()
	audit.label = Label.new()
	add_child_autofree(audit.stage)
	add_child_autofree(audit.label)
	var entries := [library.entries.hero]
	var initial := await audit.capture(entries, "standard")
	assert_true(initial.ok, str(initial))
	if not initial.ok: return
	assert_eq(initial.changed, ["hero"])
	assert_eq(initial.sheets.size(), 1)
	assert_eq(initial.game_frames.size(), 1)
	assert_true(audit.accept({"manifest":initial.manifest, "ids":["hero"]}).ok)
	var unchanged := await audit.capture(entries, "standard")
	assert_true(unchanged.ok, str(unchanged))
	assert_eq(unchanged.unchanged, 1)
	assert_eq(unchanged.cache_hits, 1)
	assert_eq(unchanged.sheets, [])
	assert_eq(unchanged.game_frames, [])
