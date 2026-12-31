import bpy as b, math, json, random
from math import sin,cos,pi,tau
from mathutils import Vector as V,Matrix as M
from pathlib import Path
b.ops.wm.read_factory_settings(use_empty=True)
rng=random.Random(172);u=rng.uniform
b.ops.mesh.primitive_ico_sphere_add(subdivisions=2,radius=1)
o=b.context.object;ico=([v.co.copy() for v in o.data.vertices],[list(p.vertices) for p in o.data.polygons]);b.data.objects.remove(o,do_unlink=True)
mats={}
def geo(pts,faces,k):
 a=len(vs);vs.extend(pts)
 for j,f in enumerate(faces):
  fs.append([i+a for i in f]);cs.append(k if isinstance(k,str) else k[j%len(k)])
def ball(k,x,y,z,a,d,h):
 geo([(x+p.x*a*u(.89,1.1),y+p.y*d*u(.89,1.1),z+p.z*h*u(.91,1.08)) for p in ico[0]],ico[1],k)
def loft(k,x,y,rows,n=8,ang=0):
 pts=[];faces=[]
 for j,row in enumerate(rows):
  z,r,*shift=row;dx,dy=shift or [0,0]
  for i in range(n):
   t=ang+tau*i/n
   pts.append((x+dx+r*cos(t),y+dy+r*sin(t),z))
   if j:
    a=(j-1)*n+i;c=(j-1)*n+(i+1)%n;faces.append([a,c,c+n,a+n])
 faces.extend([list(reversed(range(n))),list(range(len(pts)-n,len(pts)))])
 geo(pts,faces,k)
def leaf(x,y,z,a,w,h,l,k):
 X,Y=cos(a),sin(a)
 geo([(x-w*Y,y+w*X,z),(x+w*Y,y-w*X,z),(x+l*X,y+l*Y,z+h),(x+l*.42*X,y+l*.42*Y,z+h*.65)],[(0,1,3),(1,2,3),(2,0,3),(0,2,1)],k)
def bush(x,y,z,s):
 for j in range(12):
  leaf(x,y,z,j*2.4,.32*s,u(.46,1.42)*s,u(.65,1.63)*s,['126F50','37AD57','93CE3C','E1F553'][j%4])
def tree(x,y,z,s):
 loft(['79462D','57342A','A56739'],x,y,[(z,.72*s),(z+2*s,.4*s,.22,0),(z+4*s,.26*s,-.14,.12)],7)
 for j in range(6):
  t=tau*j/5;d=1.53*s if j!=5 else .14
  ball(['118052','3FA844','219448','6FBA36','38A74E','9BCC3D'][j],x+cos(t)*d,y+sin(t)*d,z+s*(3.68+.41*(j%3)+(1 if j==5 else 0)),s*1.92,s*1.81,s*1.6)
def begin():
 global vs,fs,cs
 vs=[];fs=[];cs=[]
def save(i,name):
 me=b.data.meshes.new(name);me.from_pydata(vs,[],fs);me.update()
 ob=b.data.objects.new(name,me);b.context.scene.collection.objects.link(ob)
 keys=list(dict.fromkeys(cs))
 for k in keys:
  if k not in mats:
   m=b.data.materials.new(k);m.diffuse_color=tuple((v/255)**2.2 for v in bytes.fromhex(k))+(1,);mats[k]=m
  me.materials.append(mats[k])
 for p,k in zip(me.polygons,cs):p.material_index=keys.index(k)
 me.calc_loop_triangles()
 flat=[round(q*10000) for x,y,z in vs for q in (x,z,-y)]
 faces=[v for f in me.loop_triangles for v in [*[j+1 for j in f.vertices],f.material_index+1]]
 data=json.dumps([keys,flat,faces],separators=(',',':'))
 assert len(data)<190000,(i,len(data))
 Path('src/Mesh%d.luau'%i).write_text('return [==['+data+']==]')
 print(name,len(faces)//4,len(data));ob.location=((i-48)%3*32,(i-48)//3*34,0)
begin()
for j in range(11):
 a=tau*j/11;x,y=4.35*cos(a),3.1*sin(a);h=u(1.4,2.76)
 loft(['77919B','A5B3A5','637986','BEC5AD'],x,y,[(-.15,1.8),(h*.75,1.61),(h,1.23)],6,a)
 bush(x*1.28,y*1.3,.19,.81)
loft('669D38',0,0,[(0,4.7),(2.14,4.16)],13)
tree(-1.58,.12,1.68,1.16);tree(2.13,.56,1.8,.87)
for j in range(5):
 x=-1.2+j*.51
 loft(['49DCF5','ABF6FF','268FDB'],x,-3.9,[(.16,.36,0,-.79),(2.36,.33),(2.4,.31,0,.6)],6)
save(48,'Canopy spring')
begin()
for i in range(13):
 for j in range(6):
  x=(i-6)*.79+u(-.22,.22);y=(j-2.5)*.74;h=u(1.66,4.25)
  loft(['0C825A','1AA36D','42D483','9BE859'],x,y,[(0,.56),(.7*h,.33,.13,0),(h,.014,u(.17,.91),u(-.5,.5))],4,i)
  leaf(x,y,.04,i+j,.36,h*.74,1.15,'58BB4B')
save(49,'Jade blades')
for idx,cols in [(50,['0C59BA','0896E4','1AF0FF','D6FFFF','34BEFF','0252A8']),(51,['CB370C','FF600C','FFAC10','FFF6A3','FFCE3D','F6480E'])]:
 begin()
 for z,r,h,k in [(0,6,.55,'213556'),(.55,5.7,.36,'E79B36'),(.91,4.79,.49,cols[0]),(1.4,4.72,.21,'FFDF78')]:
  loft(k,0,0,[(z,r),(z+h,r-.16)],32)
 for j in range(7):
  a=tau*j/6;d=3.13 if j<6 else 0;h=(6.67+j%2*1.49) if j<6 else 14.8;r=1.52 if j<6 else 3.12
  loft(cols,d*cos(a),d*sin(a),[(1.6,r*.38),(h*.71,r,.27*d*cos(a),.27*d*sin(a)),(h,.012,.49*d*cos(a),.49*d*sin(a))],6,.31)
  if j<6:loft(['BC6B20','FFCF54','FFEBA0'],5*cos(a),5*sin(a),[(.66,.91),(2.23,.75),(3.69,.019,cos(a)*.79,sin(a)*.79)],5)
 save(idx,'Azure prism' if idx==50 else 'Sun prism')
begin()
for j in range(21):
 a=j*2.4;d=u(0,10);h=u(3,11)+(10-d)*1.82
 x,y=cos(a)*d,sin(a)*d
 loft(['BCCBFF','F4FCFF','619CD8','95EFFF'],x,y,[(0,1.7),(h*.8,1.33),(h,.09)],6)
for z,r,k in [(-3,12,'2E6396'),(-1.2,14,'F8C457'),(-.62,13.5,'FFFFE3')]:loft(k,0,0,[(z-1.7,r*.72),(z,r)],36)
save(52,'Nimbus district')
begin()
for j in range(15):
 a=j*2.4;d=u(0,6.1);h=u(7,19)
 loft(['394779','6773A1','485D87','273965'],cos(a)*d,sin(a)*d,[(-h,.06),(-4,2.9),(0,3.1)],5,a)
for j in range(9):
 x=j*1.46-6;z=u(-9,-3)
 for k in range(6):leaf(x,-5,z*k/6,k*2.4,.76,-1.83,1.14,['358232','6CBA39','2D613D'][k%3])
save(53,'Hanging basalt')
for ar in b.context.screen.areas:
 if ar.type=='VIEW_3D':ar.spaces.active.shading.color_type='MATERIAL';ar.spaces.active.region_3d.view_distance=100;ar.spaces.active.region_3d.view_location=(32,17,0)
b.ops.wm.save_as_mainfile(filepath=str(Path.cwd()/'Biomes.blend'),compress=True)
