"""Deterministic, original low-resolution tiling materials; no external assets."""
import math, random, struct, zlib
from pathlib import Path
OUT=Path(__file__).resolve().parents[1]/'assets/textures'
OUT.mkdir(parents=True,exist_ok=True)
def save(name, fn):
    rng=random.Random(492)
    rows=[]
    for y in range(256):
        row=bytearray()
        for x in range(256):
            c=fn(x,y,rng)
            row.extend(max(0,min(255,int(v))) for v in c)
        rows.append(b'\0'+row)
    def chunk(t,d): return struct.pack('>I',len(d))+t+d+struct.pack('>I',zlib.crc32(t+d)&0xffffffff)
    (OUT/(name+'.png')).write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',256,256,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(b''.join(rows),9))+chunk(b'IEND',b''))
def noise(x,y,cells):
    xx=x*cells/256; yy=y*cells/256
    ix=int(xx); iy=int(yy); fx=xx-ix; fy=yy-iy
    fx=fx*fx*(3-2*fx); fy=fy*fy*(3-2*fy)
    def h(a,b):
        n=((a%cells)*374761393+(b%cells)*668265263+92)&0xffffffff
        n=((n^(n>>13))*1274126177)&0xffffffff
        return ((n^(n>>16))&65535)/32767.5-1
    return (h(ix,iy)*(1-fx)+h(ix+1,iy)*fx)*(1-fy)+(h(ix,iy+1)*(1-fx)+h(ix+1,iy+1)*fx)*fy
def brick(x,y,r):
    row=y//16; xx=(x+(row%2)*32)%64
    joint=y%16<2 or xx<2
    tone=156 if joint else 216+12*math.sin((x+(row%2)*32)//64*7+row*13)
    tone+=r.uniform(-5,5)+14*noise(x,y,8)+9*noise(x,y,3)
    return (tone,tone*.96,tone*.9)
def asphalt(x,y,r):
    n=r.uniform(-5,5)+13*noise(x,y,8)+9*noise(x,y,24)
    v=103+n
    return(v*.94,v*.97,v)
def concrete(x,y,r):
    joint=x%64<2 or y%64<2
    v=(139 if joint else 205)+r.uniform(-5,5)+12*noise(x,y,5)
    return(v,v*.98,v*.92)
def roof(x,y,r):
    v=101+r.uniform(-7,7)+7*math.sin(x*.04)*math.sin(y*.07)
    if y%64<2:v-=24
    return(v,v*1.03,v*1.04)
def metal(x,y,r):
    v=193+24*math.sin(x*math.pi/8)+r.uniform(-8,8)
    if y>220 and (x*7+y*13)%31<12:v-=35
    return(v,v*.99,v*.94)
for name,fn in [('brick',brick),('asphalt',asphalt),('concrete',concrete),('roof',roof),('metal',metal)]:save(name,fn)
