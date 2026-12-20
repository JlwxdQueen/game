@tool
extends RefCounted

const Materials = preload("res://scripts/city_materials.gd")
const Contact = preload("res://scripts/contact_shadows.gd")
const Curb = preload("res://scripts/toolkit/curb.gd")
const Primitive = preload("res://scripts/presentation/primitive_factory.gd")
static var palette := {}

static func decal(parent: Node3D, at: Vector3, size: Vector2, tile: String, angle := 0.0) -> MeshInstance3D:
	if not palette.has(tile):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/textures/"+tile+".png")
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = .64 if tile == "wall_grime" else .85
		m.roughness = 1
		palette[tile] = m
	var quad := Materials.panel(parent,at,size,"paper")
	quad.rotation = Vector3(-PI/2,angle,0)
	quad.material_override = palette[tile]
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return quad

static func repair(parent: Node3D, at: Vector3, size: Vector2, kind: String) -> void:
	var shape := [Vector2(-.5,-.46),Vector2(.4,-.5),Vector2(.5,-.32),Vector2(.46,.13),Vector2(.29,.15),Vector2(.32,.48),Vector2(-.36,.5),Vector2(-.5,.4)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in shape.size():
		for p in [Vector2.ZERO,shape[i],shape[(i+1)%shape.size()]]:
			st.set_normal(Vector3.UP)
			st.add_vertex(Curb.xyz(p*size,0))
	st.index()
	var part := MeshInstance3D.new()
	part.mesh = st.commit()
	part.position = at
	if not palette.has(kind):
		var mat: Material = Materials.get_material("concrete" if kind.begins_with("slab") else "asphalt",Color.WHITE).duplicate()
		mat.set_shader_parameter("tint",{"slab_old":Color("bbb9ae"),"slab_new":Color("eae8df"),"patch":Color("bdbdb8"),"resurface":Color("ccccc6")}[kind])
		if kind == "slab_new": mat.set_shader_parameter("albedo_map",preload("res://assets/textures/ps2/sidewalk.png"))
		palette[kind] = mat
	part.material_override = palette[kind]
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)

static func wear(parent: Node3D, start: Vector2, axis: Vector2, normal: Vector2, length: float, half: float, depth: float, key: int) -> void:
	if length < 20 or half < 3: return
	var side := 1 if key%2 == 0 else -1
	var angle := 0.0 if axis.y else PI/2
	var where := start+axis*length*(.26+.09*(key%3))
	var lane := where+normal*side*half*.44
	decal(parent,Curb.xyz(lane,.036),Vector2(2.2,6.6),"ps2/tire_scuffs",angle)
	if length >= 30:
		var spot := start+axis*length*.67-normal*side*half*.43
		repair(parent,Curb.xyz(spot,.029),axis*(2.5+key%4)+normal*minf(half*.56,2.4),"patch" if key%3 else "resurface")
		decal(parent,Curb.xyz(spot+axis*1.6,.037),Vector2(2.45,3.8),"ps2/crack_decal",angle)
	if depth < 1.5: return
	var flank := where-normal*side*(half-.19)
	Contact.stamp(parent,Curb.xyz(flank,.035),axis*8+normal*.8,.26)
	decal(parent,Curb.xyz(flank,.034),Vector2(7,.5),"wall_grime",angle+PI/2)
	var slab := where+normal*side*(half+1)
	repair(parent,Curb.xyz(slab,.144),axis*1.43+normal*1.08,"slab_old" if key%2 else "slab_new")

static func parking(parent: Node3D, size: Vector2) -> void:
	var marks := Node3D.new()
	parent.add_child(marks)
	marks.add_to_group("street_decoration_root")
	for sign_z in [-1,1]:
		for sign_x in [-1,1]:
			var p := Vector3((size.x/2-.23)*sign_x,.009,sign_z*(size.y/2-.08))
			Primitive.block(marks,"ParkingTick",Vector3(.44,.004,.09),p,Color.WHITE,false).get_child(0).material_override = Materials.get_material("paint",Color("aaa99a"))

static func oil(parent: Node3D) -> void:
	Contact.stamp(parent,Vector3(.13,.009,.64),Vector2(1.05,1.52),.4)
	Contact.stamp(parent,Vector3(-.21,.01,.34),Vector2(.57,.72),.4)

static func create(parent: Node3D, id: String, size: Vector2) -> void:
	match id:
		"curb_straight": Curb.run(parent,Vector2(-1,-.12),Vector2.RIGHT,Vector2.DOWN,2,.24)
		"curb_ramp": Curb.run(parent,Vector2(-1.4,-.45),Vector2.RIGHT,Vector2.DOWN,2.8,.9,true)
		"curb_round": Curb.run(parent,Vector2(-.45,-.45),Vector2.RIGHT,Vector2.DOWN,0,.9,false,true)
		"curb_square":
			Curb.run(parent,Vector2(-.45,-.45),Vector2.RIGHT,Vector2.DOWN,.9,.24)
			Curb.run(parent,Vector2(-.45,-.21),Vector2.DOWN,Vector2.RIGHT,.66,.24)
		"storm_grate": Curb.grate(parent,Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,0)
		"iron_cover": Materials.panel(parent,Vector3.UP*.005,size,"manhole").rotation.x = -PI/2
		"oil_stain": oil(parent)
		"parking_bay": parking(parent,size)
		"patch","resurface","slab_new","slab_old": repair(parent,Vector3.UP*.005,size,id)
		"cracks","tire_marks","gutter_dirt":
			decal(parent,Vector3.UP*.008,size,{"cracks":"ps2/crack_decal","tire_marks":"ps2/tire_scuffs","gutter_dirt":"wall_grime"}[id])
		"stop_line","zebra":
			var count := 9 if id == "zebra" else 1
			for i in count:
				var pitch := size.x/count
				Primitive.block(parent,"Crosswalk",Vector3(pitch*(.55 if count > 1 else 1),.006,size.y),Vector3((i+.5)*pitch-size.x/2,.006,0),Color("c4c2b6"),false)

# Preserve the placement transform and the existing shared contact shader.
# Four planes along a building perimeter cost one draw per building.
static func perimeter(node: Node3D, size: Vector3) -> void:
	var sample := Contact.stamp(node,Vector3.ZERO,Vector2.ONE,.35)
	var edge := MultiMeshInstance3D.new()
	edge.multimesh = MultiMesh.new()
	edge.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	edge.multimesh.mesh = sample.mesh
	edge.multimesh.instance_count = 4
	edge.material_override = sample.material_override
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sample.free()
	node.add_child(edge)
	var grime := MultiMeshInstance3D.new()
	grime.multimesh = MultiMesh.new()
	grime.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	grime.multimesh.instance_count = 4
	var texture := decal(node,Vector3.ZERO,Vector2.ONE,"wall_grime")
	grime.multimesh.mesh = texture.mesh
	grime.material_override = texture.material_override
	grime.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	texture.free()
	node.add_child(grime)
	for i in 4:
		var normal := Vector3.RIGHT if i<2 else Vector3.BACK
		var span := Vector3(1.7,1,size.z*1.35) if i<2 else Vector3(size.x*1.35,1,1.7)
		var center := normal*size*(.5 if i%2 else -.5)
		edge.multimesh.set_instance_transform(i,Transform3D(Basis.from_scale(span),center+Vector3.UP*.012))
		var orientation := Basis(Vector3.UP,PI/2 if i<2 else 0.0)*Basis(Vector3.RIGHT,-PI/2)
		var scale := Basis.from_scale(Vector3(size.z if i<2 else size.x,.82,1))
		grime.multimesh.set_instance_transform(i,Transform3D(orientation*scale,center+Vector3.UP*.009))

static func ground_asset(node: Node3D, entry: Dictionary, zone: Dictionary) -> void:
	if node.has_meta("body_size"):
		perimeter(node,node.get_meta("body_size"))
	if entry.id == "meter":
		Contact.stamp(node,Vector3.UP*.008,Vector2(.6,.65),.37)
	if entry.category != "vehicles": return
	Contact.stamp(node,Vector3.UP*.014,Vector2(entry.size[0]*1.48,entry.size[2]*1.25),.57)
	if zone.kind != "parking": return
	var area := Rect2(zone.rect[0],zone.rect[1],zone.rect[2],zone.rect[3])
	var axes := Vector2(sin(node.rotation.y),cos(node.rotation.y)).abs()
	if minf(axes.x,axes.y) > .001: return
	var extent := axes*6+Vector2(axes.y,axes.x)*2
	if area.grow(.001).encloses(Rect2(Vector2(node.position.x,node.position.z)-extent/2,extent)):
		parking(node,Vector2(2,6)/node.scale.x)
		if hash(str(node.name))%3 != 0: oil(node)
