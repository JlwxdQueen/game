extends RefCounted

const Materials = preload("res://scripts/city_materials.gd")
# Sign, enamel, width-weighted bays (D door, S shutter), awning, projection.
const TYPES = {
	"deli":["FULTON  DELI","435544",["shopfront",5,"D",1.5,"liquor",2.5],"awning",1.6],
	"taproom":["KELLY'S   •   BAR","523731",["D",1.5,"liquor",3,"liquor",3,"window",1.5],"awning_red",.68],
	"grill":["PIZZA   &   GRILL","874739",["pizza",3.75,"D",1.5,"pizza",3.75],"awning_red",1.45],
	"pawn":["PAWN    •    CASH FOR GOLD","705638",["S",2,"shopfront",5.5,"D",1.5],"",0],
	"laundry":["COIN LAUNDRY   24 HR","435967",["window",3,"window",3,"D",1.5,"D",1.5],"awning_blue",1.12],
	"barber":["FLAT TOP   BARBER","844a43",["barber",3,"D",1.5,"barber",3,"S",1.5],"awning_red",.98],
	"radio_tv":["TV   •   HI-FI   •   BEEPER","343e4a",["shopfront",5,"window",2.5,"D",1.5],"awning_blue",.64],
	"pharmacy":["RIVERSIDE   PHARMACY","436354",["D",1.5,"D",1.5,"shopfront",6],"awning",1.27],
	"auto_shop":["AUTO REPAIR   •   TIRES","574841",["S",3.75,"S",3.75,"D",1.5],"",0],
	"vacant":["","595a51",["S",4,"S",3.5,"D",1.5],"",0]
}

static func create(street, id: String, at := Vector3.ZERO, yaw := 0.0) -> Node3D:
	var root: Node3D = street.root_at(at,yaw,street.target)
	var spec: Array = TYPES[id]
	var tint: String = spec[1]
	var bays: Array = spec[2]
	var depth: float = spec[4]
	street.box(root,Vector3(9.6,2.77,.16),Vector3(0,1.385,.08),"756956","stone")
	var x := -4.5
	for i in range(0,bays.size(),2):
		var tile: String = bays[i]
		var w: float = bays[i+1]
		var center := x+w*.5
		var sill := .67 if id == "taproom" else .23
		if tile == "D" or tile == "S": sill = .035
		var z := .205 if tile == "D" else (.37 if tile == "S" else .5)
		street.box(root,Vector3(.105,2.58,.5),Vector3(x,1.29,.29),tint,"metal")
		street.box(root,Vector3(w-.1,2.51,z-.16),Vector3(center,1.255,(z+.16)*.5),tint,"wood" if id == "taproom" else "metal")
		var panel := "door" if tile == "D" else ("shutter" if tile == "S" else tile)
		Materials.panel(root,Vector3(center,(2.43+sill)/2,z+.015),Vector2(w-.15,2.43-sill),panel)
		if tile == "D":
			street.box(root,Vector3(w,.07,.63),Vector3(center,.035,.48),"817869","stone")
			street.box(root,Vector3(.057,.67,.085),Vector3(center+.44,1,.28),"aaa385","metal")
		elif tile == "S":
			street.box(root,Vector3(w,.22,.46),Vector3(center,2.49,.45),"55574f","metal")
			if id == "vacant":
				street.decal(root,Vector3(center,1.1,.4),Vector2(w-.18,1.72),"street_tag")
				street.box(root,Vector3(w,.17,.1),Vector3(center,1.4,.48),"715c42","wood").rotation.z = .14
		else:
			street.box(root,Vector3(w,.095,.21),Vector3(center,sill,.51),tint,"metal")
			if id == "laundry":
				for dx in [-.83,0,.83]:
					street.box(root,Vector3(.78,.93,.12),Vector3(center+dx,.73,.6),"b6b5a8","metal")
					street.tube(root,Vector3(center+dx,.73,.68),.306,.065,"918c7e").rotation.x = PI/2
					street.tube(root,Vector3(center+dx,.73,.72),.226,.036,"304244").rotation.x = PI/2
				Materials.panel(root,Vector3(center-.77,1.66,.53),Vector2(.58,.8),"adverts")
			elif id == "pawn":
				for j in 12: street.box(root,Vector3(.04,2.3,.04),Vector3(x+.25+j*.45,1.35,.59),"373933","metal")
			elif id == "radio_tv":
				for j in 3:
					street.box(root,Vector3(.71,.61,.18),Vector3(center+(j-1)*.77,.65,.62),"343634","metal")
					Materials.panel(root,Vector3(center+(j-1)*.77,.65,.72),Vector2(.59,.47),"window")
			elif w > 3:
				street.box(root,Vector3(.075,2.2,.09),Vector3(center,1.34,.54),tint,"metal")
				Materials.panel(root,Vector3(x+.45,1.2,.53),Vector2(.59,.78),"adverts")
		x += w
	street.box(root,Vector3(.15,2.6,.5),Vector3(4.5,1.3,.29),tint,"metal")
	street.box(root,Vector3(9.65,.83,.44),Vector3(0,2.98,.33),tint,"metal")
	if id == "deli":
		Materials.panel(root,Vector3(0,2.98,.56),Vector2(9.5,.79),"sign_deli")
	elif id == "vacant":
		street.poster(root,Vector3(3.66,1.55,.27),"FOR LEASE",1)
	else:
		street.text(root,Vector3(0,3.04,.57),spec[0],.48,"ddd5ae")
	if depth > 0:
		var cover: Node3D = street.box(root,Vector3(9.55,.12,depth),Vector3(0,2.63,.53+depth*.5),tint,spec[3])
		cover.rotation.x = .18
		street.box(root,Vector3(9.55,.2,.08),Vector3(0,2.54-depth*.09,.5+depth),tint,spec[3])
	if id == "pharmacy":
		for size in [Vector3(.77,.22,.14),Vector3(.22,.77,.14)]:
			street.box(root,size,Vector3(-4,3,.65),"bac7a5","plain")
	if id == "barber":
		for i in 8: street.tube(root,Vector3(-4.42,1.16+i*.14,.73),.114,.14,["984133","d2c7af","455773","d2c7af"][i%4])
	if id in ["taproom","pawn","auto_shop"]:
		street.box(root,Vector3(1,.52,.62),Vector3(4,2.97,.61),"857f6f","metal")
		Materials.panel(root,Vector3(4,2.97,.93),Vector2(1,.52),"hvac")
	street.decal(root,Vector3(0,.35,.55),Vector2(9.5,.7),"wall_grime")
	return root
