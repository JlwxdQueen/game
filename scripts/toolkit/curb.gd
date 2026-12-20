@tool
extends RefCounted

const Materials = preload("res://scripts/city_materials.gd")
const Primitive = preload("res://scripts/presentation/primitive_factory.gd")
const RADIUS = .9
const WIDTH = .24

static func xyz(p: Vector2, height: float) -> Vector3:
	return Vector3(p.x,height,p.y)

# Orient each face explicitly so mirrored corners also survive backface culling.
static func face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3) -> void:
	var points := [a,b,c]
	if not c.is_equal_approx(d): points.append_array([a,c,d])
	if (b-a).cross(c-a).dot(outward) > 0: points.reverse()
	for p in points: st.add_vertex(p)

static func emit(parent: Node3D, st: SurfaceTool, center: Vector2, kind: String, title: String) -> void:
	st.generate_normals()
	st.index()
	var root := Node3D.new()
	root.name = title
	root.position = xyz(center,0)
	parent.add_child(root,true)
	var part := MeshInstance3D.new()
	part.mesh = st.commit()
	var pivot := part.mesh.get_aabb().get_center()
	root.position += pivot
	part.position = -pivot
	part.material_override = Materials.get_material(kind,Color("797669"))
	root.add_child(part)

# A stone lip, with the back of the ramp at the unchanged pavement datum.
static func run(parent: Node3D, origin: Vector2, axis: Vector2, inward: Vector2, length: float, depth: float, lowered := false, curved := false) -> void:
	var stone := SurfaceTool.new()
	var slab := SurfaceTool.new()
	stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	slab.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cuts := [0.0,1.0]
	if lowered: cuts = [0.0,.2,.8,1.0]
	if curved: cuts = [0.0,.25,.5,.75,1.0]
	var last: Array = []
	for t: float in cuts:
		var n := inward
		var point := axis*length*t
		if curved:
			n = axis*cos(t*PI/2)+inward*sin(t*PI/2)
			point = (axis+inward-n)*RADIUS
		var h := .038 if lowered and t > 0 and t < 1 else .154
		var edge := point+n*minf(depth,WIDTH)
		var row := [xyz(point,0),xyz(point,h-.026),xyz(point+n*.026,h),xyz(edge,h),xyz(edge,.14),xyz(point+n*depth,.14)]
		if not last.is_empty():
			var front := xyz(-n,0)
			face(stone,last[0],row[0],row[1],last[1],front)
			face(stone,last[1],row[1],row[2],last[2],front+Vector3.UP)
			face(stone,last[2],row[2],row[3],last[3],Vector3.UP)
			if not lowered: face(stone,last[3],row[3],row[4],last[4],-front)
			if depth > WIDTH:
				var index := 3 if lowered else 4
				face(slab,last[index],row[index],row[5],last[5],Vector3.UP)
		last = row
	emit(parent,stone,origin,"stone","CurbArc" if curved else ("CurbCut" if lowered else "Curb"))
	if depth > WIDTH: emit(parent,slab,origin,"concrete","SidewalkSlope")

static func grate(parent: Node3D, at: Vector2, axis: Vector2, normal: Vector2, y: float) -> void:
	for i in range(-1,8):
		var size := Vector2(.76,.38) if i == -1 else Vector2(.038,.32)
		var p := at if i == -1 else at+axis*(i-3.5)*.09
		var tint := Color("242420") if i == -1 else Color("695e50")
		var part := Primitive.block(parent,"StormDrain",xyz(axis.abs()*size.x+normal.abs()*size.y,.009),xyz(p,y+(.006 if i == -1 else .015)),tint,false)
		Materials.apply(part,"metal" if i >= 0 else "plain",tint)
