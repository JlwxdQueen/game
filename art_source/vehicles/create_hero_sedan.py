import bpy, math, mathutils, bmesh, json, os, random
from mathutils import Vector
ROOT=os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
os.makedirs(ROOT+'/.toolkit-cache/hero-sedan', exist_ok=True)
os.makedirs(ROOT+'/assets/models/hero_sedan', exist_ok=True)
OUT=ROOT+'/assets/models/hero_sedan'
NAME='Hero Sedan 1991'
assert not bpy.data.collections.get(NAME), 'Collection already exists'
col=bpy.data.collections.new(NAME); bpy.context.scene.collection.children.link(col)
# Project texture atlas, with baked window reflections and weathered panel details.
atlas=bpy.data.images.load(ROOT+'/assets/textures/fleet_panels.png',check_existing=True)
# Small original fascia / steel wheel texture, using restrained noise and soft details.
W,H=256,128
rng=random.Random(1931)
def pixel(x,y):
    n=rng.uniform(-.018,.018)
    if y<48: # front fascia: bumper moulding, lamps, grille
        if 5<=y<=42 and (6<=x<=78 or 177<=x<=249):
            c=(.66,.65,.56) if x not in range(6,19) and x not in range(237,250) else (.53,.28,.10)
            if x%5==0: c=tuple(v*.83 for v in c)
            if y in (5,6,41,42): c=tuple(v*.65 for v in c)
        elif 88<=x<=167 and 9<=y<=38:
            c=(.27,.28,.26) if x%7<2 else (.10,.12,.12)
        else: c=(.15,.16,.15)
    elif y<96: # tail fascia, red horizontal lenses + plate
        if 6<=x<=91 or 164<=x<=249:
            c=(.42,.105,.085) if y<84 else (.28,.065,.05)
            if x%6==0 or y in (49,94): c=tuple(v*.72 for v in c)
            if 70<=x<=91 or 164<=x<=185:
                c=(.54,.48,.39) if 66<=y<=77 else c
        elif 108<=x<=147 and 59<=y<=83: c=(.55,.53,.42)
        else: c=(.14,.15,.14)
    else: # hubcap strip used with planar UV (32x32)
        dx=(x%32)-15.5; dy=y-111.5; r=math.hypot(dx,dy)
        c=(.43,.44,.42) if r<14.5 else (.14,.15,.15)
        if 9<r<12 and math.cos(math.atan2(dy,dx)*8)>.45: c=(.19,.20,.19)
        if r<4: c=(.34,.35,.34)
        if 13<r<14.5: c=(.53,.54,.51)
    return tuple(max(0,min(1,v+n)) for v in c)+(1,)
img=bpy.data.images.new('Hero sedan fascia',width=W,height=H,alpha=False)
img.pixels.foreach_set([v for y in range(H) for x in range(W) for v in pixel(x,y)])
img.filepath_raw=OUT+'/fascia.png'; img.file_format='PNG'; img.save(); img.pack()

def mat(name,image,rough,metal):
    m=bpy.data.materials.new(name); m.use_nodes=True
    p=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    p.inputs['Roughness'].default_value=rough; p.inputs['Metallic'].default_value=metal
    tex=m.node_tree.nodes.new('ShaderNodeTexImage'); tex.image=image
    tint=m.node_tree.nodes.new('ShaderNodeVertexColor'); tint.layer_name='Tint'
    mix=m.node_tree.nodes.new('ShaderNodeMixRGB'); mix.blend_type='MULTIPLY'; mix.inputs[0].default_value=1
    l=m.node_tree.links; l.new(tex.outputs['Color'],mix.inputs[1]); l.new(tint.outputs['Color'],mix.inputs[2]); l.new(mix.outputs[0],p.inputs['Base Color'])
    return m
paintmat=mat('Hero | Fleet panels',atlas,.72,.12)
fasciamat=mat('Hero | Fascia and hubcaps',img,.86,.08)
rubber=bpy.data.images.load(ROOT+'/assets/textures/ps2/rubber.png',check_existing=True)
rubbermat=mat('Hero | Rubber',rubber,.94,0)
# each independent part has one surface, consistent with Godot's static batcher
PAINT=(.27,.105,.14,1); DARK=(.17,.055,.085,1); FADE=(.32,.14,.17,1); WHITE=(1,1,1,1); TRIM=(.20,.20,.19,1)
parts=[]
def tile(n):
    x=n%2*256; y=n//2*128
    return ((x+8)/512,1-(y+120)/512,(x+248)/512,1-(y+8)/512)
def rect(x0,y0,x1,y1): return (x0,y0,x1,y1)
def uvrect(r):
    a,b,c,d=r; return [(a,b),(c,b),(c,d),(a,d)]
def chunk(name,material,faces):
    verts=[]; polys=[]; uv=[]; colors=[]
    for pts,coords,tint in faces:
        idx=len(verts); verts.extend(pts); polys.append(tuple(range(idx,idx+len(pts)))); uv.extend(coords); colors.extend([tint]*len(pts))
    mesh=bpy.data.meshes.new(name); mesh.from_pydata(verts,[],polys); mesh.update()
    u=mesh.uv_layers.new(name='UVMap'); c=mesh.color_attributes.new(name='Tint',type='BYTE_COLOR',domain='CORNER')
    for i,loop in enumerate(mesh.loops): u.data[i].uv=uv[i]; c.data[i].color_srgb=colors[i]
    ob=bpy.data.objects.new(name,mesh); col.objects.link(ob); mesh.materials.append(material); parts.append(ob)
    return ob

def add(f,pts,region,tint=WHITE): f.append((pts,uvrect(region),tint))
# longitudinal silhouette: front +Y, Z up; lower side edge follows wheel arches.
# Station tuple y, width at belt, deck height, lower edge height.
axles=[-1.49,1.52]; stations=[]
for y,w,h in [(-2.61,.87,.82),(-2.48,.96,.89),(-2.0,.97,.90),(-1.15,.98,.92),(.012,.98,.925),(.027,.98,.925),(1.20,.97,.91),(2.05,.96,.85),(2.48,.92,.79),(2.61,.85,.77)]: stations.append((y,w,h,.32))
# arch points follow tire radius with 5 intermediate segments; preserve body curves
for a in axles:
    for j in range(7):
        angle=math.pi*j/6; y=a+.395*math.cos(angle); low=.34+.395*math.sin(angle)
        stations.append((y,.975,.91,low))
stations.sort(); f=[]
for i in range(len(stations)-1):
    ya,wa,ha,la=stations[i]; yb,wb,hb,lb=stations[i+1]
    # three bands: lower side, shoulder bevel, deck. Texture scale localized to door areas.
    for s in [-1,1]:
        # door tile spanning each actual door; continuous UV across subsections, not per face.
        def sideuv(y,z):
            mid=(ya+yb)/2
            start,end=(-1.15,1.20)
            u0,v0,u1,v1=tile(4 if -1.15<=mid<=1.20 else 3)
            if not -1.15<=mid<=1.20: start,end=(-2.61,-1.15) if mid<0 else (1.20,2.61)
            return (u0+(u1-u0)*max(0,min(1,(y-start)/(end-start))), v0+(v1-v0)*max(0,min(1,(z-.32)/.48)))
        for band in [0,1]:
            if band==0:
                pts=[(s*(wa-.025),ya,la),(s*(wb-.025),yb,lb),(s*wb,yb,hb-.12),(s*wa,ya,ha-.12)]
                # arch apex can exceed belt band: clamp shoulder above arch
                pts[0]=(pts[0][0],ya,min(la,ha-.125)); pts[1]=(pts[1][0],yb,min(lb,hb-.125))
                coords=[sideuv(p[1],p[2]) for p in pts]; tint=DARK if .012 <= ya and yb <= .027 else PAINT
            else:
                pts=[(s*wa,ya,ha-.12),(s*wb,yb,hb-.12),(s*(wb-.085),yb,hb),(s*(wa-.085),ya,ha)]
                coords=[(.58+(p[1]+2.61)/5.22*.34,.57+(p[2]-(ha-.12))*.65) for p in pts]; tint=FADE
            if s<0: pts.reverse(); coords.reverse()
            f.append((pts,coords,tint))
    # roof of lower body, hood/trunk continuous with main body; tile repeats along longitudinal strips only by continuous UV
    region=tile(2 if ya>=1.0 else 3)
    a,b,c,d=region
    if ya>=1: b=max(b,.56) # exclude grille stripe from the hood UV
    if ya>=1: y0,y1=1.,2.61
    elif yb<=-1: y0,y1=-2.61,-1.
    else: y0,y1=-1.,1.
    def dv(y):return b+(d-b)*max(0,min(1,(y-y0)/(y1-y0)))
    pts=[(-wa+.085,ya,ha),(wa-.085,ya,ha),(wb-.085,yb,hb),(-wb+.085,yb,hb)]
    f.append((pts,[(a,dv(ya)),(c,dv(ya)),(c,dv(yb)),(a,dv(yb))],FADE))
    # underbody between wheels: enough to hide through car from low angles
    add(f,[(-wa+.025,ya,la),(-wb+.025,yb,lb),(wb-.025,yb,lb),(wa-.025,ya,la)],tile(3),DARK)
# end caps
for s in [-1,1]:
    y,w,h,l=stations[0 if s<0 else -1]
    pts=[(-w+.025,y,l),(w-.025,y,l),(w-.085,y,h),(-w+.085,y,h)]
    if s>0: pts.reverse()
    add(f,pts,tile(3),PAINT)
chunk('Body shell',paintmat,f)
# cabin; hood longer and lower than roof, trunk distinct; inset windows with tinted pillars.
f=[]
base=[(-.86,-1.32,.92),(.86,-1.32,.92),(.86,1.18,.92),(-.86,1.18,.92)]
roof=[(-.70,-.72,1.43),(.70,-.72,1.43),(.70,.56,1.43),(-.70,.56,1.43)]
# front/back glass inset within actual body using grid strips as frame
for e in range(4):
    j=(e+1)%4; A,B,C,D=map(Vector,(base[e],base[j],roof[j],roof[e]))
    def p(u,v):return tuple(A.lerp(B,u).lerp(D.lerp(C,u),v))
    cuts=[0,.055,.47,.52,.945,1] if e in (1,3) else [0,.055,.945,1]
    for k in range(len(cuts)-1):
        a,b=cuts[k:k+2]
        for lo,hi in [(0,.075),(.075,.94),(.94,1)]:
            glass=lo==.075 and k not in (0,len(cuts)-2) and not(e in (1,3) and k==2)
            add(f,[p(a,lo),p(b,lo),p(b,hi),p(a,hi)],tile(0 if e==2 else 1) if glass else tile(3),WHITE if glass else PAINT)
add(f,roof,tile(3),FADE)
chunk('Cabin and four windows',paintmat,f)
# facade texture on shallow geometry; front +Y, rear -Y
f=[]
for s in (-1,1):
    y=s*2.613; z0,z1=(.53,.765) if s==1 else (.54,.81)
    pts=[(-.82,y,z0),(.82,y,z0),(.82,y,z1),(-.82,y,z1)]
    if s==1: pts.reverse()
    add(f,pts,(0,0.008,1,47/128) if s==1 else (0,49/128,1,95/128))
chunk('Textured front and tail',fasciamat,f)
# boxes with actual outward winding computed by bmesh later
f=[]
def box(center,size,region=tile(3),tint=TRIM):
    x,y,z=center; a,b,c=[v/2 for v in size]
    v=[(x+i*a,y+j*b,z+k*c) for k in (-1,1) for j in (-1,1) for i in (-1,1)]
    for ids in [(0,2,3,1),(4,5,7,6),(0,1,5,4),(2,6,7,3),(0,4,6,2),(1,3,7,5)]: add(f,[v[i] for i in ids],region,tint)
for s in (-1,1):
    box((0,s*2.605,.42),(1.80,.15,.15))
    box((s*.99,.88,.99),(.20,.17,.12),tile(3),PAINT)
    box((s*.92,.9,.94),(.15,.08,.07))
chunk('Bumpers and mirrors',paintmat,f)
for side in (-1,1):
    for k,y in enumerate(axles):
        f=[]; sides=12; r=.34; cx=side*.87; z=.34
        rings=[]
        for x,rad in [(cx-side*.105,r),(cx+side*.075,r),(cx+side*.105,.30)]:
            rings.append([(x,y+rad*math.cos(i*math.tau/sides),z+rad*math.sin(i*math.tau/sides)) for i in range(sides)])
        for a,b in zip(rings,rings[1:]):
            for i in range(sides): add(f,[a[i],a[(i+1)%sides],b[(i+1)%sides],b[i]],(0,0,1,1),TRIM)
        for ring in [rings[0][::-1],rings[-1]]:
            for i in range(1,sides-1): f.append(([ring[0],ring[i],ring[i+1]],[(.5,.5),(.7,.5),(.5,.7)],TRIM))
        chunk(f'Tire {side} {k}',rubbermat,f)
        x=side*.978; ring=[(x,y+.205*math.cos(i*math.tau/sides),z+.205*math.sin(i*math.tau/sides)) for i in range(sides)]
        f=[]
        for i in range(sides):
            p=[(x,y,z),ring[i],ring[(i+1)%sides]]
            uv=[((15.5+(a[1]-y)/.205*14)/256,(111.5+(a[2]-z)/.205*14)/128) for a in p]
            if side<0:p.reverse();uv.reverse()
            f.append((p,uv,WHITE))
        chunk(f'Hubcap {side} {k}',fasciamat,f)
# Orient normal per face using known outward vector for shells/parts; weld disconnected faces then recalc for closed components.
for ob in parts:
    bm=bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=0.00001)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces)); bm.to_mesh(ob.data); bm.free(); ob.data.update()
    # planar surfaces are open; explicitly face outwards
    if ob.name.startswith(('Textured','Hubcap')):
        bm=bmesh.new(); bm.from_mesh(ob.data)
        for p in bm.faces:
            center=p.calc_center_median(); axis=1 if ob.name.startswith('Textured') else 0
            if p.normal[axis]*center[axis]<0:p.normal_flip()
        bm.to_mesh(ob.data);bm.free();ob.data.update()
# Source collection in separate scene so the existing unsaved Blender scene is untouched.
source=bpy.data.scenes.new('Hero Sedan source'); source.collection.children.link(col); source.unit_settings.system='METRIC'
for ob in parts:
    ob.data.calc_loop_triangles()
print('parts',len(parts),'triangles',sum(len(o.data.loop_triangles) for o in parts))
# Bake only the native mesh arrays for Godot (Blender +Y is Godot -Z).
output=[]
for ob in parts:
    me=ob.data; me.calc_loop_triangles(); vs=[]; norms=[]; uvs=[]; cols=[]
    for tri in me.loop_triangles:
        # Godot front faces are clockwise.
        for li in reversed(tri.loops):
            p=me.vertices[me.loops[li].vertex_index].co; n=tri.normal; uv=me.uv_layers.active.data[li].uv; co=me.color_attributes['Tint'].data[li].color_srgb
            vs.extend((p.x,p.z,-p.y)); norms.extend((n.x,n.z,-n.y)); uvs.extend((uv.x,1-uv.y)); cols.extend(co)
    output.append(dict(name=ob.name,material=[paintmat,fasciamat,rubbermat].index(ob.data.materials[0]),vertices=vs,normals=norms,uv=uvs,colors=cols))
with open(ROOT+'/.toolkit-cache/hero-sedan/mesh.json','w') as stream:json.dump(output,stream)
# Pack project texture inputs inside isolated editable source.
atlas.pack(); rubber.pack()
bpy.data.libraries.write(ROOT+'/art_source/vehicles/hero_sedan.blend',{source},fake_user=True,compress=True)
# Show the isolated source scene; keep the prior unsaved scene intact.
bpy.context.window.scene=source
for o in bpy.context.selected_objects:o.select_set(False)
for o in parts:o.select_set(True)
bpy.context.view_layer.objects.active=parts[0]
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        area.spaces.active.region_3d.view_location=(0,0,.7)
        area.spaces.active.region_3d.view_distance=9
        area.spaces.active.region_3d.view_rotation=Vector((6,-8,5)).to_track_quat('Z','Y')
        area.spaces.active.shading.type='MATERIAL'
print('saved source and geometry',os.path.exists(ROOT+'/art_source/vehicles/hero_sedan.blend'))
