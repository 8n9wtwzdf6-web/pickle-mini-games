import bpy as B, math, os,json,sys
from math import pi,sin,cos
from mathutils import Vector as V, Matrix
from pathlib import Path
out=Path(os.getcwd())/'assets';out.mkdir(exist_ok=True)
B.ops.wm.read_factory_settings(use_empty=True)
S=B.context.scene
S.render.engine='CYCLES';S.cycles.samples=54;S.cycles.use_denoising=False;S.cycles.max_bounces=3
S.render.resolution_x=2160;S.render.resolution_y=996;S.render.resolution_percentage=100
S.view_settings.view_transform='AgX';S.view_settings.look='AgX - Medium High Contrast'
S.world=B.data.worlds.new('Violet skylight');S.world.use_nodes=True
S.world.node_tree.nodes.get('Background').inputs[0].default_value=(.25,.29,.47,1)
S.world.node_tree.nodes.get('Background').inputs[1].default_value=.62
colors={'snow':'FAF5FC','milk':'FFF4EB','peach':'FF8497','rose':'E53966','scarf':'E31337','flare':'FF493D','wine':'810C32','pupil':'160D25','shine':'FFFFFF','brow':'271331','iris':'893A40','inside':'530E36','tongue':'FF5B78','night':'201334','ink':'100B21','violet':'42216A','pink':'FF168A','light':'FF88D9','ice':'DDD8FA','gold':'FFBF39','stage':'192243','edge':'424579'}
mats={}
def linear(x):
 t=x/255;return t/12.92 if t<.04045 else ((t+.055)/1.055)**2.4
for k,h in colors.items():
 m=B.data.materials.new(k);m.use_nodes=True
 col=tuple(linear(i) for i in bytes.fromhex(h))+(1,)
 m.diffuse_color=col; bs=m.node_tree.nodes.get('Principled BSDF')
 bs.inputs['Base Color'].default_value=col;bs.inputs['Roughness'].default_value=.23 if k in ['pupil','iris','pink'] else .49
 if k in ('pink','light','shine','gold'):
  bs.inputs['Emission Color'].default_value=col;bs.inputs['Emission Strength'].default_value=2.3 if k=='pink' else .55
 mats[k]=m
def obj(name,vs,fs,key):
 me=B.data.meshes.new(name);me.from_pydata(vs,[],fs);me.update()
 ob=B.data.objects.new(name,me);C.objects.link(ob);ob.parent=root;me.materials.append(mats[key])
 for p in me.polygons:p.use_smooth=True
 return ob
def loft(name,rows,k,n=14):
 vs=[];fs=[]
 for i,(center,u,v) in enumerate(rows):
  for j in range(n):
   a=j*2*pi/n;vs.append(V(center)+V(u)*cos(a)+V(v)*sin(a))
   if i:
    q=(i-1)*n+j;z=(i-1)*n+(j+1)%n;fs.append((q,z,z+n,q+n))
 fs.extend([tuple(reversed(range(n))),tuple(range(len(vs)-n,len(vs)))])
 return obj(name,vs,fs,k)
def ball(name,k,p,r,tilt=0,n=14,h=9):
 R=Matrix.Rotation(tilt,3,'Y')
 return loft(name,[(V(p)+R@V((0,0,r[2]*sin(a))),R@V((r[0]*cos(a),0,0)),(0,r[1]*cos(a),0)) for a in [-1.53+3.06*i/h for i in range(h+1)]],k,n)
def stroke(name,k,pts,r,flat=1,n=9,steps=3):
 P=[V(p) for p in pts];rows=[];ls=[]
 for j in range(len(P)-1):
  a,b,c,d=P[max(0,j-1)],P[j],P[j+1],P[min(len(P)-1,j+2)]
  for q in range(steps):
   t=q/steps;ls.append((b+.5*t*((c-a)+t*((2*a-5*b+4*c-d)+t*(-a+3*b-3*c+d))),r[j]*(1-t)+r[j+1]*t))
 ls.append((P[-1],r[-1]))
 ref=V((0,1,0))
 for i,(p,w) in enumerate(ls):
  tang=(ls[min(i+1,len(ls)-1)][0]-ls[max(0,i-1)][0]).normalized()
  if abs(tang.dot(ref))>.96:ref=V((1,0,0))
  u=ref.cross(tang).normalized();ref=tang.cross(u).normalized()
  rows.append((p,u*w,ref*w*flat))
 return loft(name,rows,k,n)
def ear(s,k,base,high,spread,flop=False,shadow=False):
 x,y,z=base
 def loc(t):return (x+s*(spread*t+(.28*t*t if flop else 0)),y+.34*t*t,z+high*(t-(.65*t**3 if flop else 0)))
 pts=[loc(t) for t in [0,.27,.53,.76,.93,1]]
 w=.35 if shadow else .255
 stroke('Ear',k,pts,[.105,w*.85,w,w*.78,w*.43,.012],.59,12)
 if not shadow:
  path=[V(loc(t))+V((0,-o,0)) for t,o in [(.14,.112),(.37,.144),(.59,.15),(.77,.122),(.9,.074)]]
  stroke('Inner ear','pink' if k=='night' else 'peach',path,[.02,.124,.151,.092,.008],.34)
def monster(x,y,z,size=1):
 def p(a,b,c):return(x+a*size,y+b*size,z+c*size)
 def t(name,k,Q,r,flat=1):stroke(name,k,[p(*q) for q in Q],[w*size for w in r],flat,n=9)
 t('Living shadow','ink',[(-.54,0,-z/size+.04),(.52,.03,-z/size+.32),(.25,.18,-1.58),(-.24,.22,-1.05),(0,.14,-.33)],[.03,.24,.45,.89,.79],.7)
 ball('Nightmare','night',p(0,0,0),(1.16*size,.87*size,.94*size),n=22,h=13)
 for a in [-1,1]:
  t('Horns','night',[(.46*a,.1,.5),(.69*a,.14,1.22),(1.13*a,.26,1.87),(1.62*a,.38,2.11),(1.83*a,.3,2.08)],[.28,.41,.3,.14,.005],.58)
  t('Brow flame','violet',[(.8*a,-.29,.1),(1.29*a,.03,.48),(1.58*a,.07,.56)],[.31,.124,.008],.42)
  t('Glare','pink',[(.17*a,-.876,.02),(.43*a,-.813,.14),(.7*a,-.68,.325),(.85*a,-.53,.48)],[.01,.148,.093,.008],.39)
  t('Haunt','night',[(.55*a,.27,-.76),(1.49*a,.24,-.54),(1.91*a,-.15,-.93),(1.96*a,-.42,-1.32)],[.5,.54,.44,.32])
  ball('Paw','night',p(1.92*a,-.53,-1.35),(.56*size,.54*size,.55*size))
  for j in range(3):
   xx=1.55+j*.37
   t('Talon','violet',[(xx*a,-.68,-1.31),(xx*a,-1,-1.56),((xx-.1)*a,-1.18,-1.84),((xx-.25)*a,-1.24,-2.01+.1*j)],[.15,.19,.12,.006])
 for j in range(-4,5):
  xx=j*.175;zz=-.38+.39*xx*xx;yy=-.855+.32*xx*xx
  t('Grin','ice',[(xx,yy,zz+.068),(xx,yy-.01,zz-.133-.045*(j%2))],[.112,.005],.42)
def rabbit(i):
 baby=i==1;ult=i==4;fur='night' if ult else 'snow'
 z=[0,1.48,1.7,1.85,2.27][i];w=1.02 if baby else (.87 if ult else .96)
 ball('Chest',fur,(0,.05,z*.535),(.72 if ult else .59,.57,z*.436),n=18)
 ball('Bib','milk',(0,-.353,z*.47),(.46,.216,.52))
 ball('Tail','snow',(0,.654,z*.38),(.37,.38,.37))
 for a in [-1,1]:
  x=a*(.76 if ult else .43)
  stroke('Leg',fur,[(x*.63,.06,z*.44),(x,.015,.48),(x,-.09,.21)],[.245,.32,.21],1.07)
  ball('Foot','milk',(x,-.235,.244),(.35,.499,.243))
  for j in [-1,0,1]:ball('Toe','snow',(x+j*.148,-.555,.207),(.128,.213,.147),n=8,h=5)
  reach=(1.53 if a==1 else 1.28) if ult else (.73 if baby else .96)
  pts=[(.39*a,0,z*.66),(.72*a,-.04,z*.53),(reach*a,-.27,z*.4+.11*a)]
  if ult:
   pts=[(.46*a,0,1.61),(1.01*a,-.12,1.53+.28*a),(reach*a,-.63-.32*a,1.21+.5*a)]
   ball('Mantle','violet',(.71*a,-.05,1.61+.12*a),(.426,.416,.416))
  stroke('Arm' ,fur,pts,[.215,.32 if ult else .205,.33 if ult else .172],1.1)
  ball('Mitten',fur,pts[-1],(.48,.45,.48) if ult else (.238,.25,.252))
  if ult:
   for j in [-1,0,1]:
    xx=reach*a+j*.26
    stroke('Claw','pink',[(xx,pts[-1][1]-.26,pts[-1][2]),(xx,pts[-1][1]-.49,pts[-1][2]-.15),(xx-.12*a,pts[-1][1]-.62,pts[-1][2]-.59)],[.119,.103,.004],.8)
 # A shaped head narrows at forehead and swells at the cheeks.
 rows=[]
 for j in range(17):
  a=-1.54+j*3.08/16
  rows.append(((0,-.117,z+.84*sin(a)),(w*cos(a)*(1-.13*sin(a)),0,0),(0,.825*cos(a),0)))
 loft('Head',rows,fur,28)
 for a in [-1,1]:
  ear(a,fur,(a*.34,-.04,z+.54),1.72 if baby else (2.16 if ult else 1.75),.48 if not ult else .92,baby and a==-1)
  if i==2 and a==1:ball('Dusk mark','violet',(.749,.204,z+2.01),(.171,.118,.285),.32)
  for j in [0,1]:
   stroke('Cheek tuft', 'milk' if ult else fur,[(a*.62,-.35,z-.35+j*.17),(a*.916,-.318,z-.38+j*.18),(a*(1.09+.065*j),-.26,z-.32+j*.24)],[.155,.114,.004],.74)
  x=a*.405; eyeZ=z+.059
  ball('Eye', 'pink' if ult else 'pupil',(x,-.868,eyeZ),(.19 if baby else .157,.093,.24 if baby else .195),a*.3,n=16)
  if not ult:
   ball('Iris','iris',(x,-.946,eyeZ-.072),(.119,.025,.092),n=12,h=6)
   ball('Catchlight','shine',(x-.05,-.966,eyeZ+.08),(.056,.027,.06),n=10,h=6)
   ball('Spark','shine',(x+.04,-.965,eyeZ-.054),(.019,.015,.021),n=8,h=5)
   ball('Blush','peach',(a*.649,-.731,z-.157),(.14,.041,.069),-.15*a)
  if baby:stroke('Brow','brow',[(a*.29,-.844,z+.373),(a*.434,-.768,z+.434),(a*.596,-.675,z+.42)],[.01,.035,.002],.6)
  else:stroke('Brow','violet' if ult else 'brow',[(a*.148,-.97,z+.12),(a*.315,-.958,z+.204),(a*.58,-.815,z+.36),(a*.672,-.75,z+.39)],[.013,.059,.048,.002],.76)
 ball('Smile','inside',(0,-.898,z-.234),(.235,.058,.193))
 ball('Tongue','tongue',(0,-.949,z-.316),(.146,.03,.078))
 for a in [-1,1]:
  ball('Muzzle','milk',(a*.114,-.94,z-.109),(.148,.067,.09),-.22*a)
  stroke('Fang','shine',[(a*.117,-.965,z-.166),(a*.095,-.966,z-.249)],[.048,.005])
 ball('Nose','rose',(0,-1.018,z-.04),(.089,.051,.055))
 # Wrapped neckerchief and two wind-swept ends
 neck=z-.584
 ball('Velvet collar','scarf',(0,-.003,neck),(.812,.74,.247),n=22)
 stroke('Fold','flare',[(-.65,-.41,neck+.05),(-.19,-.735,neck-.113),(.33,-.682,neck-.055),(.715,-.33,neck+.116)],[.047,.076,.068,.028])
 ball('Knot','scarf',(-.69,-.16,neck),(.26,.26,.252))
 for j in [0,1]:
  end=-1.9-j*.39-(.33 if ult else 0)
  stroke('Silk','scarf' if j else 'flare',[(-.61,-.08,neck),(-.98,.018,neck+.14-j*.147),(-1.43,.19,neck+.41-j*.33),(end,.32,neck+.297-j*.43),(end-.21,.33,neck+.13-j*.385)],[.118,.177,.208,.111,.006],.36)
 if ult:
  for a in [-1,1]:
   stroke('Moon brow','violet',[(a*.16,-.972,z+.125),(a*.4,-.947,z+.22),(a*.81,-.62,z+.51)],[.015,.082,.004],.66)
   stroke('Moon blaze','milk',[(a*.12,-.56,1.03),(a*.37,-.464,1.29),(a*.62,-.37,1.48)],[.08,.14,.005],.65)
   stroke('Tuft','night',[(a*.14,-.28,z+.66),(a*.23,-.18,z+.94),(a*.42,-.08,z+1.18)],[.18,.122,.008])
 if i==2:
  ball('Wisp','night',(1.4,.29,1.87),(.444,.39,.38))
  for a in [-1,1]:
   stroke('Flicker','night',[(1.4+a*.14,.29,2.07),(1.46+a*.2,.33,2.42),(1.33+a*.27,.36,2.78)],[.1,.156,.003],.68)
   ball('Wisp gaze','pink',(1.4+a*.162,-.069,1.91),(.109,.042,.05),-a*.4)
  stroke('Smoke','night',[(.36,.37,.19),(1.45,.38,.58),(1.14,.37,1.13),(1.43,.33,1.71)],[.013,.129,.173,.246])
 if i==3:monster(.12,1.32,4.65,1.02)
names=['01_Sprout','02_Shade','03_Nightmare','04_Eclipse']
roots=[]
for i in range(1,5):
 C=B.data.collections.new(names[i-1]);S.collection.children.link(C)
 root=B.data.objects.new(names[i-1],None);C.objects.link(root); roots.append(root)
 rabbit(i); B.context.view_layer.update()
 root.location.x=[-6.38,-2.6,2.03,7.02][i-1]
 root.rotation_euler.z=[.19,.11,-.10,-.22][i-1]
C=B.data.collections.new('Studio');S.collection.children.link(C);root=None
def look(o,p):o.rotation_euler=(V(p)-o.location).to_track_quat('-Z','Y').to_euler()
def light(p,en,size,col):
 l=B.data.lights.new('Softbox','AREA');l.energy=en;l.shape='DISK';l.size=size;l.color=col
 o=B.data.objects.new('Softbox',l);C.objects.link(o);o.location=p;look(o,(0,0,2))
light((-5,-6,11),2100,7,(1,.83,.71));light((7,-5,7),1450,6,(.67,.79,1));light((2,4,9),2450,5,(.9,.42,1));light((-8,2,5),720,4,(.4,.75,1))
B.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.105));B.context.object.data.materials.append(mats['stage'])
for i,o in enumerate(roots):
 for z,r,k in [(-.059,1.69,'edge'),(-.015,1.62,'stage')]:
  B.ops.mesh.primitive_cylinder_add(vertices=64,radius=r,depth=.068,location=(o.location.x,0,z));B.context.object.data.materials.append(mats[k])
cam=B.data.objects.new('Lineup',B.data.cameras.new('Camera'));C.objects.link(cam);S.camera=cam
cam.data.type='ORTHO';cam.data.ortho_scale=18.8;cam.location=(0,-32,9.85);look(cam,(0,0,3.33))
# A keyed idle loop on each separate model root
S.frame_start=1;S.frame_end=48;S.render.fps=24
for j,o in enumerate(roots):
 for f,h in [(1,0),(13,.075+.02*j),(25,0),(37,.075+.02*j),(49,0)]:
  o.location.z=h;o.keyframe_insert(data_path="location",frame=f)
S.frame_set(1)
S.render.filepath=str(out/'Rubbit_Lineup.png')
for area in B.context.screen.areas:
 if area.type=='VIEW_3D':area.spaces.active.region_3d.view_perspective='CAMERA';area.spaces.active.shading.color_type='MATERIAL'
B.ops.object.select_all(action='DESELECT')
B.ops.wm.save_as_mainfile(filepath=str(out/'EVO_Rubbit.blend'))
B.ops.render.render(write_still=True)
