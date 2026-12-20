extends Node3D
## Shared staging, framing and capture for the interactive viewer and batch audit.
const Factory = preload("res://scripts/toolkit/asset_factory.gd")
const Roads = preload("res://scripts/toolkit/road_builder.gd")
const CityEnvironment = preload("res://scripts/presentation/city_environment.gd")
const VIEW_COUNT := 8
const GAME_OFFSET := Vector3(0, 26, 18)
const CAMERA_FOV := 49.0
const CAMERA_FAR := 250.0

var camera := Camera3D.new()
var subject: Node3D
var model: Node3D
var pivot := Vector3.ZERO
var radius := 1.0

func _ready() -> void:
	add_child(camera)
	camera.fov = CAMERA_FOV
	camera.far = CAMERA_FAR
	CityEnvironment.build(self)

func stage(entry: Dictionary) -> void:
	if subject:
		subject.free()
	subject = Node3D.new()
	add_child(subject)
	model = Factory.create(subject, entry)
	var box := visible_bounds(model, true)
	if box.size == Vector3.ZERO:
		var size := Vector3(entry.size[0], entry.size[1], entry.size[2])
		box = AABB(-size * .5, size)
	pivot = box.get_center()
	radius = maxf(.6, box.size.length() * 1.23)
	var pavement := "asphalt" if entry.category in ["roads", "vehicles", "decals"] else "concrete"
	Roads.box(subject, "Stage", Rect2(-100, -100, 200, 200), -.11, .22, pavement, Color.WHITE)
	orbit(0)

static func visible_bounds(node: Node3D, shadow_casters_only := false) -> AABB:
	var box := AABB()
	for part in node.find_children("*", "VisualInstance3D", true, false):
		if not part is GeometryInstance3D or not part.is_visible_in_tree():
			continue
		if shadow_casters_only and part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			continue
		var bounds: AABB = part.global_transform * part.get_aabb()
		box = bounds if box.size == Vector3.ZERO else box.merge(bounds)
	return box

func orbit(angle: int) -> void:
	var pitch := .83 if pivot.y < .18 else .38
	var offset := Vector3(0, sin(pitch), cos(pitch)).rotated(Vector3.UP, angle * PI / 4)
	camera.position = pivot + offset * radius
	camera.look_at(pivot)

func game_camera() -> void:
	var target := Vector3(pivot.x, 0, pivot.z)
	camera.position = target + GAME_OFFSET
	camera.look_at(target)

func capture_frame() -> Image:
	for frame in 4:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image
