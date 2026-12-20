extends Node3D
## F6 catalog viewer. Left/right orbit, up/down change model, S saves eight views.
const Library = preload("res://scripts/toolkit/asset_library.gd")
const Stage = preload("res://scripts/toolkit/showcase_stage.gd")
@export var category := ""
@export var initial_asset := "tree_guard"
var entries: Array = []
var index := 0
var angle := 0
var stage := Stage.new()
var caption := Label.new()
var capturing := false

func _ready() -> void:
	var library := Library.new()
	library.scan()
	for item in library.list_assets(category):
		if item.kind in ["recipe","profile","scene"]:
			if item.id == initial_asset: index = entries.size()
			entries.append(item)
	add_child(stage)
	add_child(caption)
	caption.position = Vector2(18,16)
	if entries.is_empty():
		caption.text = "No placeable assets"
		return
	select_asset(index)

func select_asset(next: int) -> void:
	index = posmod(next, entries.size())
	stage.stage(entries[index])
	orbit(0)

func orbit(next: int) -> void:
	angle = posmod(next,Stage.VIEW_COUNT)
	stage.orbit(angle)
	caption.text = "%s  /  %s    %d / 8    ↑ ↓   Model     ← →   View     S   Save" % [entries[index].category,entries[index].id,angle+1]

func _unhandled_key_input(event: InputEvent) -> void:
	if capturing or entries.is_empty() or not event.is_pressed() or event.is_echo(): return
	match event.keycode:
		KEY_LEFT: orbit(angle-1)
		KEY_RIGHT: orbit(angle+1)
		KEY_UP: select_asset(index-1)
		KEY_DOWN: select_asset(index+1)
		KEY_S: await save_views()

func save_views() -> void:
	capturing = true
	var previous := angle
	var path := "res://.toolkit-cache/showcase/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	var sheet := Image.create_empty(4*384,2*240,false,Image.FORMAT_RGBA8)
	for i in Stage.VIEW_COUNT:
		orbit(i)
		var image: Image = await stage.capture_frame()
		image.resize(384,240,Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(image,Rect2i(0,0,384,240),Vector2i(i%4*384,floori(i/4.0)*240))
	var output := path+str(entries[index].id)+".png"
	if sheet.save_png(output) != OK: push_error("Could not save "+output)
	orbit(previous)
	capturing = false
