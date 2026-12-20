extends RefCounted

const Materials = preload("res://scripts/city_materials.gd")
const Contact = preload("res://scripts/contact_shadows.gd")
static var wire: StandardMaterial3D

# One double-sided, clipped diamond lattice instead of individual rods.
static func mesh_fence(root: Node3D, width: float, height: float) -> void:
	if not wire:
		wire = StandardMaterial3D.new()
		wire.albedo_color = Color("575b56")
		wire.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sign_x: int in [-1,1]:
		for i in range(-ceili(height/.19),ceili(width/.19)):
			var start := i*.19
			var a := Vector3((maxf(0,start)-width*.5)*sign_x,maxf(0,-start)+.08,0)
			var b := Vector3((minf(width,start+height)-width*.5)*sign_x,minf(height,width-start)+.08,0)
			var delta := Vector3(.012,0,0)
			for vertex in [a,b,a+delta,b,b+delta,a+delta]:
				st.set_normal(Vector3.BACK)
				st.add_vertex(vertex)
	st.index()
	var part := MeshInstance3D.new()
	part.mesh = st.commit()
	part.material_override = wire
	root.add_child(part)

static func create(street, id: String, size: Vector3) -> void:
	var root: Node3D = street.root_at(Vector3.ZERO)
	var w := size.x
	var h := size.y
	var iron := "414a47"
	match id:
		"brick_wall","concrete_wall":
			street.box(root,Vector3(w,h-.1,.28),Vector3(0,(h-.1)/2,0),"8c5643","brick" if id == "brick_wall" else "stone",true)
			street.box(root,Vector3(w,.1,.38),Vector3(0,h-.05,0),"928770","stone")
			for x in [-1,1]: street.box(root,Vector3(.32,h,.4),Vector3((w*.5-.16)*x,h/2,0),"756b5b","stone")
			street.decal(root,Vector3(0,.39,.148),Vector2(w-.64,.78),"wall_grime")
		"chainlink","iron_fence","yard_gate","wicket":
			for x in [-1,1]: street.box(root,Vector3(.09,h,.09),Vector3((w*.5-.045)*x,h*.5,0),iron,"metal")
			for y in [.08,h-.1]: street.box(root,Vector3(w,.067,.06),Vector3(0,y,0),iron,"metal")
			if id == "chainlink": mesh_fence(root,w-.1,h-.18)
			else:
				var count := ceili(w/.19)
				for i in count:
					street.box(root,Vector3(.037,h-.1,.046),Vector3(w*((i+.5)/count-.5),h*.5,0),iron,"metal")
				if id != "iron_fence":
					street.box(root,Vector3(w,.59,.07),Vector3(0,.4,0),"555f59","metal")
					street.box(root,Vector3(.086,h,.11),Vector3(0,h/2,0),iron,"metal")
					Materials.panel(root,Vector3(.29,1.29,.062),Vector2(.42,.36),"adverts")
			var barrier: Node3D = street.box(root,Vector3(w,h,.12),Vector3(0,h/2,0),iron,"metal",true)
			barrier.get_child(0).free()
		"garage","tool_shed":
			var z := size.z*.5-.21
			street.box(root,Vector3(w-.25,h-.22,z*2),Vector3(0,(h-.22)*.5,0),"866353","brick" if id == "garage" else "metal",true)
			street.box(root,Vector3(w,.22,size.z),Vector3(0,h-.11,0),"777668","roof")
			for x in [-1,1]:
				street.box(root,Vector3(.13,.22,size.z),Vector3(x*(w-.13)*.5,h-.05,0),"817862","stone")
			Materials.panel(root,Vector3(0,1.22,z+.01),Vector2(w-.66,2.4),"shutter" if id == "garage" else "entry_door")
			street.box(root,Vector3(w-.48,.16,.24),Vector3(0,2.45,z+.07),iron,"metal")
			street.decal(root,Vector3(0,.51,z+.024),Vector2(w-.55,1),"wall_grime")
		"dumpster":
			street.box(root,Vector3(2,1.13,1.17),Vector3(0,.65,0),"365548","dumpster",true)
			for x in [-.52,.52]:
				street.box(root,Vector3(1,.115,1.28),Vector3(x,1.25,0),"323833","metal").rotation.x = .064
				for z in [-.46,.46]: street.tube(root,Vector3(x,.089,z),.086,.1,"343632").rotation.x = PI/2
			Materials.panel(root,Vector3(.37,.79,.594),Vector2(.46,.29),"adverts")
			for i in 5:
				var p := Vector3(street.random.randf_range(-.92,.88),.009+i*.002,street.random.randf_range(.66,1.11))
				street.box(root,Vector3(.3,.006,.225),p,"aca790","paper").rotation.y = i
		"pallet":
			for i in 3: street.box(root,Vector3(.1,.11,1),Vector3((i-1)*.52,.055,0),"81674f","wood")
			for i in 6: street.box(root,Vector3(1.2,.056,.136),Vector3(0,.135,(i-2.5)*.165),"967c60","wood")
		"oil_drum":
			street.tube(root,Vector3.UP*.45,.314,.9,"69453a").material_override = Materials.get_material("metal",Color("804235"))
			for y in [.1,.64,.89]: street.tube(root,Vector3.UP*y,.328,.04,"504941")
			var solid: Node3D = street.box(root,Vector3(.52,.9,.52),Vector3.UP*.45,iron,"metal",true)
			solid.get_child(0).free()
		"wheel_stop":
			street.box(root,Vector3(1.85,.29,.34),Vector3.UP*.145,"888176","stone",true)
			for x in [-.67,.67]: street.box(root,Vector3(.13,.02,.34),Vector3(x,.29,0),"c4b172","paint")
		"service_pad":
			street.box(root,Vector3(w,.054,size.z),Vector3.UP*.027,"8c887f","roof")
			preload("res://scripts/toolkit/curb.gd").grate(root,Vector2(1.1,.84),Vector2.RIGHT,Vector2.DOWN,.054)
		"news_rack":
			for i in 2:
				var x := (i-.5)*.64
				var tint := "7c4338" if i else "496170"
				street.box(root,Vector3(.58,.14,.53),Vector3(x,.07,0),iron,"metal")
				street.box(root,Vector3(.32,.44,.28),Vector3(x,.33,0),tint,"metal")
				street.box(root,Vector3(.6,.81,.54),Vector3(x,.92,0),tint,"metal")
				Materials.panel(root,Vector3(x,.86,.28),Vector2(.48,.49),"adverts")
				street.text(root,Vector3(x,1.21,.28),"DAILY" if i else "NEWS",.105,"c4baa1")
		"corner_signal":
			street.tube(root,Vector3.UP*2.6,.105,5.2,iron,.076)
			street.box(root,Vector3(2.5,.12,.14),Vector3(1.17,5.13,0),iron,"metal")
			street.box(root,Vector3(.51,1.31,.43),Vector3(2.1,4.52,0),"b28337","metal")
			for i in 3:
				street.tube(root,Vector3(2.1,4.93-i*.41,.24),.146,.09,"9a4e37" if i==0 else "253235").rotation.x = PI/2
			street.box(root,Vector3(2.28,.39,.09),Vector3(.6,3.38,.13),"375c4e","metal")
			street.text(root,Vector3(.6,3.38,.19),"FULTON ST",.21,"d9d4bf")
		"street_lamp":
			street.tube(root,Vector3.UP*2.9,.095,5.8,iron,.065)
			street.tube(root,Vector3.UP*.34,.18,.68,iron,.14)
			street.box(root,Vector3(.08,.09,1.32),Vector3(0,5.77,.6),iron,"metal")
			street.box(root,Vector3(.44,.19,.81),Vector3(0,5.72,1.32),iron,"metal")
			street.box(root,Vector3(.39,.06,.74),Vector3(0,5.61,1.32),"b3ae94","plain")
		"hydrant":
			street.tube(root,Vector3.UP*.39,.164,.78,"833e30").material_override = Materials.get_material("metal",Color("873425"))
			street.tube(root,Vector3.UP*.93,.056,.079,iron)
			street.tube(root,Vector3(0,.37,.16),.117,.19,iron).rotation.x = PI/2
			for y in [.09,.68]: street.tube(root,Vector3.UP*y,.212,.08,"533d36")
			street.tube(root,Vector3.UP*.83,.18,.14,"64504a",.09)
			street.tube(root,Vector3.UP*.48,.096,.52,"5a4540").rotation.z = PI/2
	Contact.stamp(root,Vector3.UP*.012,Vector2(w+.55,size.z+.62),.33)
