extends RefCounted

# Parcel edges preserve the previous collision footprint; height and frontage vary.
const Profiles := {
	"red_corner": preload("res://resources/buildings/red_corner.tres"),
	"brown_walkup": preload("res://resources/buildings/brown_walkup.tres"),
	"cream_retail": preload("res://resources/buildings/cream_retail.tres"),
	"tall_tenement": preload("res://resources/buildings/tall_tenement.tres"),
	"brownstone": preload("res://resources/buildings/brownstone.tres"),
	"converted_loft": preload("res://resources/buildings/converted_loft.tres"),
	"corner_deli": preload("res://resources/buildings/corner_deli.tres"),
}

func build(builder: RefCounted) -> void:
	parcel(builder,"HomeApartment",Vector2(-72,6),Vector2(22,16),"red_corner")
	parcel(builder,"HomeApartment",Vector2(-72,22),Vector2(22,16),"brown_walkup")
	parcel(builder,"HomeApartment",Vector2(-24,4),Vector2(24,12),"cream_retail")
	parcel(builder,"HomeApartment",Vector2(-24,20),Vector2(24,20),"tall_tenement")
	parcel(builder,"HomeApartment",Vector2(-72,55),Vector2(22,10),"brownstone")
	parcel(builder,"HomeApartment",Vector2(-72,65),Vector2(22,10),"converted_loft")
	parcel(builder,"CourtyardApartment",Vector2(-14,61),Vector2(8,18),"brown_walkup")
	parcel(builder,"HomeShop",Vector2(-32,52),Vector2(10,8),"corner_deli")
	builder.building("GarageRow",Vector2(-24,90),Vector3(24,4,8),Color("73665b"))

func parcel(builder: RefCounted, title: String, at: Vector2, footprint: Vector2, id: String) -> void:
	var profile: Resource = Profiles[id]
	builder.building(title,at,Vector3(footprint.x,profile.height,footprint.y),profile.brick_tint,profile)
