extends RefCounted

const Materials = preload("res://scripts/city_materials.gd")
const Contact = preload("res://scripts/contact_shadows.gd")
static var turf: StandardMaterial3D
static var leaves: StandardMaterial3D

# Combine all tilted cards into one indexed surface per plant. Horizontal
# layers keep foliage visible from the high gameplay camera.
static func tuft(st: SurfaceTool, at: Vector3, size: Vector2, tile: int, yaw: float) -> void:
	var cell := Vector2(tile%2,floori(tile*.5))*.5
	var corners := [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]
	for i in (2 if tile == 3 else 3):
		var basis := Basis(Vector3.UP,yaw+i*1.95)*Basis(Vector3.RIGHT,[-.16,-.58,-1.31][i])
		for index in [0,1,2,0,2,3]:
			var uv: Vector2 = corners[index]
			var p := (uv-Vector2.ONE*.5)*size
			st.set_uv(cell+Vector2.ONE*.004+uv*.492)
			st.set_normal((basis.z+Vector3.UP).normalized())
			st.add_vertex(at+basis*Vector3(p.x,-p.y,0))

static func branch(street, root: Node3D, a: Vector3, b: Vector3, radius: float) -> void:
	var part: MeshInstance3D = street.cylinder(root,(a+b)*.5,radius,a.distance_to(b),"544938",radius*.57)
	part.mesh.radial_segments = 6
	part.mesh.rings = 0
	part.quaternion = Quaternion(Vector3.UP,(b-a).normalized())
	part.material_override = Materials.get_material("wood",Color("514537"))

static func create(street, id: String) -> void:
	if leaves == null:
		leaves = StandardMaterial3D.new()
		leaves.albedo_texture = preload("res://assets/textures/street_foliage.png")
		leaves.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		leaves.alpha_scissor_threshold = .43
		leaves.cull_mode = BaseMaterial3D.CULL_DISABLED
		leaves.roughness = 1
		leaves.albedo_color = Color("bcc0ad")
	var rng: RandomNumberGenerator = street.random
	var root: Node3D = street.root_at(Vector3.ZERO)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var phase := rng.randf_range(0,TAU)
	if id in ["plane_tree","locust_tree","tree_guard"]:
		var wide := id == "plane_tree"
		var height := 4.2 if wide else (3.4 if id == "locust_tree" else 2.85)
		var fork := Vector3(.1,height*.64,-.08)
		branch(street,root,Vector3.ZERO,fork,.185 if wide else .127)
		branch(street,root,fork,Vector3(-.2,height+.65,0),.115)
		for i in 6:
			var direction := Vector3.RIGHT.rotated(Vector3.UP,phase+i*2.4)
			var radius := (1.35 if wide else .86)*rng.randf_range(.73,1.08)
			var tip := Vector3.UP*(height+i*.24-.46)+direction*radius
			branch(street,root,fork.lerp(Vector3.UP*height,i*.12),tip,.075)
			tuft(st,tip,Vector2(2.8 if wide else 1.94,2.38)*rng.randf_range(.86,1.13),0 if wide else 1,phase+i)
		tuft(st,Vector3.UP*(height+1.15),Vector2(2.6,2.1),0 if wide else 1,phase)
		var body := StaticBody3D.new()
		body.add_to_group("police_obstacle")
		root.add_child(body)
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(.76,.52,1.54) if id == "tree_guard" else Vector3(.32,1.9,.32)
		shape.position.y = shape.shape.size.y*.5
		body.add_child(shape)
		Contact.stamp(root,Vector3.UP*.042,Vector2(2.1,2.2),.34)
		street.box(root,Vector3(.76,.035,1.55),Vector3.UP*.018,"55483a","wood")
		if id == "tree_guard":
			for x in [-.36,.36]:
				for z in [-.74,.74]:
					street.box(root,Vector3(.048,.48,.048),Vector3(x,.24,z),"393d38","metal")
				for y in [.16,.42]:
					street.box(root,Vector3(.04,.04,1.5),Vector3(x,y,0),"393d38","metal")
					street.box(root,Vector3(.72,.04,.04),Vector3(0,y,x*2.06),"393d38","metal")
		for i in 4:
			var pos := Vector3(.26,.044,rng.randf_range(-.59,.59))
			if i%2: pos.x *= -1
			tuft(st,pos+Vector3.UP*.12,Vector2(.27,.29),3,i)
		for i in 10:
			var at := Vector3(rng.randf_range(-.59,.59),.007,rng.randf_range(-.99,.99))
			if absf(at.x)<.38 and absf(at.z)<.775: at.y += .035
			street.box(root,Vector3(.083,.006,.134),at,"836939","fabric").rotation.y = i*1.7
	else:
		var lawn := id in ["vacant_strip","flower_bed","lawn"]
		if lawn:
			if not turf:
				turf = Materials.get_material("fabric",Color("73724c")).duplicate()
				turf.albedo_texture = preload("res://assets/textures/ps2/plain_concrete.png")
				turf.uv1_scale = Vector3.ONE*0.85
				turf.albedo_color = Color("89915b")
			var bed: Node3D = street.box(root,Vector3(3,.044,1.35),Vector3.UP*.022,"696947","fabric")
			bed.get_child(0).material_override = turf
			for i in 12:
				var pos := Vector3(rng.randf_range(-1.39,1.39),.082,(.58 if i%2 else -.58))
				tuft(st,pos,Vector2(.29,rng.randf_range(.13,.25)),2 if i%3 else 3,i)
		if id == "flower_bed":
			for z in [-.64,.64]: street.box(root,Vector3(3,.17,.07),Vector3(0,.085,z),"695645","brick")
		for i in (8 if lawn else 3):
			var grass := id in ["weeds","lawn"] or (id == "vacant_strip" and i%3)
			var h := rng.randf_range(.2,.48) if grass else rng.randf_range(.6,.95)
			if id == "lawn": h *= .33
			var x := rng.randf_range(-1,1) if lawn else (i-1)*.29
			var at := Vector3(x,h*.48,rng.randf_range(-.2,.2))
			tuft(st,at,Vector2(h*1.2,h),3 if grass else 2,phase+i)
			if id == "flower_bed":
				street.box(root,Vector3(.12,.081,.11),at+Vector3.UP*h*.36,"a27454","fabric")
		Contact.stamp(root,Vector3.UP*.055,Vector2(2.6 if lawn else 1.45,.95),.27)
	st.index()
	var canopy := MeshInstance3D.new()
	canopy.mesh = st.commit()
	canopy.material_override = leaves
	root.add_child(canopy)
