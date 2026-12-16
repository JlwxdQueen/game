"""Original grime and graffiti masks for the reference street, generated without dependencies."""
import math, random, struct, zlib
from pathlib import Path
OUT=Path(__file__).resolve().parents[1]/'assets/textures'
N=128

def write(name,pixels):
    def chunk(t,d):return struct.pack('>I',len(d))+t+d+struct.pack('>I',zlib.crc32(t+d)&0xffffffff)
    rows=b''.join(b'\0'+bytes(pixels[y*N*4:(y+1)*N*4]) for y in range(N))
    (OUT/(name+'.png')).write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',N,N,8,6,0,0,0))+chunk(b'IDAT',zlib.compress(rows,9))+chunk(b'IEND',b''))
r=random.Random(9203)
streaks=[(r.uniform(0,N),r.uniform(2,10),r.uniform(.2,.8)) for _ in range(25)]
p=[]
for y in range(N):
    for x in range(N):
        a=(y/N)**2*.38
        for cx,w,strength in streaks:
            a+=math.exp(-((x-cx)/w)**2)*strength*(.2+.8*y/N)
        a=min(.65,a)*r.uniform(.7,1)
        p.extend((44,40,33,int(a*255)))
write('wall_grime',p)
# Broad hand-drawn strokes: the tag is readable at game distance, not fine lettering.
p=[0]*(N*N*4)
def line(a,b,width,color):
    ax,ay=a; bx,by=b
    for y in range(max(0,int(min(ay,by)-width-2)),min(N,int(max(ay,by)+width+3))):
        for x in range(max(0,int(min(ax,bx)-width-2)),min(N,int(max(ax,bx)+width+3))):
            t=max(0,min(1,((x-ax)*(bx-ax)+(y-ay)*(by-ay))/max(1,(bx-ax)**2+(by-ay)**2)))
            d=math.hypot(x-ax-t*(bx-ax),y-ay-t*(by-ay))
            if d<width:
                i=(y*N+x)*4
                p[i:i+4]=(*color,int(min(1,width-d)*220))
strokes=[((12,43),(30,40)),((12,43),(9,84)),((9,64),(27,61)),((9,84),(30,80)),((36,82),(51,39)),((51,39),(62,79)),((41,66),(57,64)),((86,40),(69,44)),((69,44),(68,60)),((68,60),(84,65)),((84,65),(81,80)),((81,80),(63,83)),((91,43),(118,39)),((103,42),(99,82)),((10,95),(112,86))]
for a,b in strokes:line((a[0]+2,a[1]+3),(b[0]+2,b[1]+3),4,(47,43,43))
for a,b in strokes:line(a,b,2.4,(165,158,132))
write('street_tag',p)
