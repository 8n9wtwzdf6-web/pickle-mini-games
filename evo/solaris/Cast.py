import bpy as B,math,os,json,sys
from math import sin,cos,pi
from mathutils import Vector as V,Matrix
from pathlib import Path
D=Path.cwd(); A=D/'assets'
page=int(sys.argv[-1])
B.ops.wm.read_factory_settings(use_empty=True)
S=B.context.scene
S.render.engine='CYCLES';S.cycles.samples=int(os.getenv('SAMPLES','20'));S.cycles.use_denoising=False;S.cycles.max_bounces=3
S.render.resolution_x=1800;S.render.resolution_y=1420 if page!=4 else 995;S.render.resolution_percentage=int(os.getenv('PCT','100'))
S.view_settings.view_transform='AgX';S.view_settings.look='AgX - Medium High Contrast'
S.world=B.data.worlds.new('Sky');S.world.use_nodes=True
S.world.node_tree.nodes.get('Background').inputs[0].default_value=(.41,.45,.68,1)
S.world.node_tree.nodes.get('Background').inputs[1].default_value=.6
P=dict(w='FFF9EE',k='121229',u='292447',b='1278E8',a='11E8F8',o='FF6516',y='FFBE20',r='FA2247',p='FF288E',g='33DC93',l='AAEF24',v='8338D3',d='44297A',f='FFC799',i='9AD9FF',s='B3BEE0',z='FF9059',m='FFEA9B',t='109C9B',bg='10152F',rim='304771',glass='253965')
mats={}
for k,h in P.items():
 col=tuple((i/255)**2.2 for i in bytes.fromhex(h))+(1,)
 m=B.data.materials.new(k);m.use_nodes=True;m.diffuse_color=col;bs=m.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=col
 bs.inputs['Roughness'].default_value=.32 if k in ['b','y','s','k','a'] else .49
 if k in ['s','y']:bs.inputs['Metallic'].default_value=.42
 if k in ['a','p','l','m']:
  bs.inputs['Emission Color'].default_value=col;bs.inputs['Emission Strength'].default_value=.37
 mats[k]=m
def geo(points,faces,k,smooth=True):
 j=len(vs);vs.extend(points);fs.extend([tuple(j+a for a in f) for f in faces]);cs.extend([(k,smooth)]*len(faces))
def loft(rows,k,n=10):
 pts=[];faces=[]
 for i,(p,u,v) in enumerate(rows):
  for j in range(n):
   t=2*pi*j/n;pts.append(V(p)+V(u)*cos(t)+V(v)*sin(t))
   if i:
    a=(i-1)*n+j;b=(i-1)*n+(j+1)%n;faces.append((a,b,b+n,a+n))
 faces.extend([tuple(reversed(range(n))),tuple(range(len(pts)-n,len(pts)))])
 geo(pts,faces,k)
def R(a=0):return Matrix.Rotation(a,3,'Y')
def ball(k,x,y,z,w,h=None,d=None,a=0,n=12):
 h=h or w;d=d or w;M=R(a)
 loft([(V((x,y,z))+M@V((0,0,d*sin(t))),M@V((w*cos(t),0,0)),(0,h*cos(t),0)) for t in [-1.51+3.02*j/(n//2+1) for j in range(n//2+2)]],k,n)
def box(k,x,y,z,w,h,d,a=0):
 geo([V((x,y,z))+R(a)@V((w*i,h*j,d*q)) for q in [-1,1] for j in [-1,1] for i in [-1,1]],[(0,2,3,1),(4,5,7,6),(0,1,5,4),(2,6,7,3),(0,4,6,2),(1,3,7,5)],k,False)
def tube(k,Q,r,flat=1,n=8):
 ps=[V(p) for p in Q];rows=[];ref=V((0,1,0))
 for j,p in enumerate(ps):
  t=(ps[min(j+1,len(ps)-1)]-ps[max(0,j-1)]).normalized()
  if abs(t.dot(ref))>.98:ref=V((1,0,0))
  u=ref.cross(t).normalized();ref=t.cross(u).normalized()
  rad=r[j] if isinstance(r,list) else r
  rows.append((p,u*rad,ref*rad*flat))
 loft(rows,k,n)
def loop(k,x,y,z,r,w,ang=0,tilt=0,stretch=1):
 M=R(ang)@Matrix.Rotation(tilt,3,'X')
 Q=[V((x,y,z))+M@V((r*cos(j*pi/16),0,r*stretch*sin(j*pi/16))) for j in range(33)]
 tube(k,Q,w,n=6)
def cone(k,p,q,w,n=8):tube(k,[p,q],[w,.008],n=n)
def eye(x,y,z,size=.16,ang=0,k='k'):
 ball(k,x,y,z,size,.65*size,1.28*size,ang)
 ball('w',x-size*.27,y-.55*size,z+.46*size,size*.32,n=8)
def eyes(y,z,x=.34,r=.15,angry=False):
 for a in [-1,1]:
  eye(a*x,y,z,r,a*.18)
  if angry:tube('k',[(a*(x-r),y-r*.7,z+r*.5),(a*x,y-r*.67,z+r),(a*(x+r*1.45),y-r*.46,z+r*1.63)],[.026,r*.36,.01])
def smile(y,z,w=.25):
 ball('k',0,y,z,w,.066,w*.62)
 ball('r',0,y-.054,z-w*.24,w*.61,.034,w*.29)
def star(x,y,z,r,k='y'):
 pts=[(x,y,z)]+[(x+r*(1 if j%2==0 else .5)*sin(j*pi/5),y,z+r*(1 if j%2==0 else .5)*cos(j*pi/5)) for j in range(10)]
 geo(pts,[(0,(j+1)%10+1,j+1) for j in range(10)],k,False)
def fish(i):
 z=1.25 if i<3 else 1.89;y=-.12 if i<3 else -1.1
 if i>=3:
  c='b' if i==3 else 't'
  ball(c,0,.29,1.69,1.43,.88,1.52)
  ball(c,0,.12,3.22,.87,.74,.83)
  ball('i',0,-.49,3.02,.55,.35,.43);eyes(-.527,3.45,.33,.132,True);smile(-.817,3,.34)
  for a in [-1,1]:
   ball(c,a*1.31,0,2.47,.86,.81,.85)
   tube(c,[(a*1.31,0,2.51),(a*1.98,0,1.84),(a*1.73,-.49,1.05)],[.58,.63,.46])
   ball('a',a*.71,.06,.4,.55,.66,.41)
   if i==4:
    tube('b',[(a*.38,.33,2.32),(a*1.34,.41,3.28),(a*2.39,.23,3.26),(a*2.71,.05,2.4),(a*2.31,-.42,1.75)],[.18,.51,.52,.34,.01])
    for j in range(4):ball('i',a*(1.1+j*.35),.12,3.62+.21*sin(j),.24,n=9)
    cone('y',(a*.33,0,3.82),(a*.66,0,4.4),.24)
 if i>1:
  for a in [-1,1]:
   x=a*(1.44 if i==2 else 1.77)
   ball('b',x,-.71,.86,.76,.76,.75)
   for j in range(-1,2):ball('a',x+.35*j,-1.29,1,.215,.22,.32,n=9)
   loop('i',x,-.28,.87,.65,.075,tilt=.31)
 else:loop('a',0,.36,1.28,1.31,.041)
 ball('o',0,y,z,.97,.91,.93,n=20)
 ball('f',0,y-.21,z-.31,.826,.764,.631,n=16)
 for a in [-1,1]:
  ball('y',a*.95,y,z,.32,.21,.23,a*.58)
  for j in range(3):cone('m',(a*(.21+.27*j),y-.42,z+.67-.12*j),(a*(.27+.39*j),y-.59,z+1.04-.18*j),.143)
  ball('r',a*.57,y-.75,z-.147,.14,.049,.092)
 eyes(y-.853,z+.123,.341,.13,i>1)
 loop('o',0,y-.987,z-.21,.169,.062)
 ball('k',0,y-.99,z-.21,.14,.06,.145)
def wheel(x,y,z,r):
 for j in range(18):
  t=pi*j/9;box('k',x+r*cos(t),y,z+r*sin(t),r*.154,r*.28,r*.172,-t)
 loop('u',x,y,z,r*.86,r*.23)
 loop('l',x,y-.275*r,z,.81*r,.105*r)
 ball('u',x,y,z,r*.75,r*.23,r*.75)
 star(x,y-.26*r,z,.552*r)
def turbo(i):
 if i==4:
  loop('k',0,.25,1.64,1.54,.31)
  loop('l',0,-.19,1.64,1.55,.101)
  for j in range(24):
   t=j*pi/12;box('u',1.66*cos(t),.19,1.64+1.66*sin(t),.2,.365,.208,-t)
  loop('y',0,-.14,1.64,1.98,.035)
 elif i>=2:
  tube('g',[(0,.32,1),(.68,.58,.58),(1.33,.58,.78),(1.62,.51,1.65),(1.55,.29,2.27)],[.27,.245,.19,.151,.142])
  wheel(1.53,.18,2.43,.53 if i==2 else 1.04)
 else:tube('g',[(0,.14,.85),(.86,.47,.4),(1.32,.26,.7),(1.27,.21,1.17),(.98,.15,1.1),(1.12,.12,.88)],[.21,.23,.17,.14,.1,.016])
 h=.18 if i==4 else 0
 ball('g',0,0,1+h,.57,.45,.77);ball('m',0,-.31,.97+h,.392,.223,.59)
 ball('g',0,-.11,1.98+h,1.01,.68,.68,n=18)
 ball('m',0,-.437,1.79+h,.82,.48,.32)
 for a in [-1,1]:
  ball('g',a*.552,-.33,2.17+h,.445,.442,.49)
  ball('y',a*.556,-.647,2.19+h,.344,.193,.356)
  eye(a*.531,-.825,2.19+h,.136)
  x=a*.461
  tube('g',[(x*.62,0,.91+h),(x*1.21,-.11,.642+h),(x,-.3,.39+h)],.165)
  ball('w',x,-.394,.182+h,.359,.55,.147);ball('r',x,-.396,.325+h,.35,.541,.227)
  for j in range(2):box('w',x,-.66+j*.123,.51+h,.19,.043,.039)
  tube('g',[(a*.36,0,1.26+h),(a*.79,-.09,1.06+h),(a*.881,-.43,1.53+h)],[.198,.135,.161]);ball('g',a*.88,-.431,1.56+h,.192)
 smile(-.913,1.73+h,.262)
 if i==4:box('k',0,-.846,1.51,1,.084,.065);star(0,-.947,1.5,.249)
def cosmo(i):
 r=.78+i*.204;x=.54
 ball('y',0,0,.36,1.83,.636,.383)
 tube('y',[(-.22,0,.42),(-.91,-.15,.54),(-1.22,-.35,1.05),(-1.16,-.39,1.62)],[.52,.51,.433,.398])
 ball('y',-1.15,-.417,1.61,.549,.472,.468)
 for a in [-1,1]:
  X=-1.15+a*.42
  tube('y',[(-1.15+a*.241,-.427,1.81),(X,-.47,2.41)],[.13,.095]);ball('y',X,-.47,2.45,.281)
  ball('w',X,-.652,2.48,.25,.124,.242);eye(X,-.75,2.488,.145)
 ball('k',-1.15,-.875,1.58,.207,.052,.163);ball('r',-1.15,-.922,1.513,.122,.031,.07)
 z=r+.37
 ball('v' if i<3 else 'd',x,.14,z,r,r*.74,r,n=20)
 if i>=3:
  ball('k',x,-.58*r,z,r*.687,.31,r*.687,n=18)
  loop('p',x,-.76*r,z,r*.706,.07)
  loop('y',x,-.77*r,z,r*.747,.033)
 else:
  tube('m',[(x+r*(.03+j*.021)*cos(j*.306),-.63*r,z+r*(.03+j*.021)*sin(j*.306)) for j in range(38)],.046,n=6)
 if i>=2:
  loop('y',x,-.28,z,r*1.24,.068,-.39,1.21)
  for j in range(4):ball(['a','o','p','y'][j],x+.81*r*cos(j*1.42),-.72*r,z+.81*r*sin(j*1.42),.086+.023*j,n=9)
 if i==4:
  loop('a',x,-.41,z,r*1.31,.044,.69,1.224)
  for j in range(9):ball('v' if j%2 else 'p',x+1.96*cos(j*.698),-.096,z+1.89*sin(j*.698),.11,n=7)
def volcano(x,y,z,w):
 loft([( (x,y,z+t*w),(r*w,0,0),(0,r*w,0)) for t,r in [(0,.93),(.72,.59),(1,.42),(1,.29),(.81,.25)]],'u',9)
 loop('o',x,y,z+w,w*.4,.09*w,tilt=pi/2)
 for j in range(6):
  t=j*pi/3
  tube('o',[(x+.4*w*cos(t),y+.4*w*sin(t),z+1.04*w),(x+.66*w*cos(t+.26),y+.66*w*sin(t+.26),z+.61*w),(x+.86*w*cos(t),y+.86*w*sin(t),z+.22*w)],[.12*w,.075*w,.008])
 for j in [-1,0,1]:
  cone('o',(x+j*w*.14,y,z+w),(x+j*w*.62,y,z+w*(1.97-.44*abs(j))),w*.218)
  ball('y',x+j*w*.38,y,z+w*(1.29+.22*(j==0)),.116*w,n=8)
def volke(i):
 ball('k',0,0,1.21,.96,.832,1.22,n=18)
 ball('w',0,-.37,1.076,.808,.598,.972,n=16)
 for a in [-1,1]:
  ball('o',a*.49,-.34,.187,.46,.64,.183)
  ball('w',a*.349,-.653,1.61,.403,.254,.454)
  eye(a*.311,-.899,1.66,.141)
  tube('i',[(a*.1,-.956,1.78),(a*.456,-.881,1.986),(a*.877,-.711,2.06)],[.033,.103,.006])
  ball('k' if i==1 else 'u',a*1.023,0,1.23,.324,.41,.78,-a*(.51 if i<3 else .91))
  if i>1:
   tube('o',[(a*.83,-.33,1.53),(a*1.08,-.435,1.25),(a*1.04,-.419,1.08),(a*1.41,-.27,.893)],.045)
  if i==4:
   ball('u',a*1.39,-.305,.754,.636,.626,.65)
   for j in [-1,0,1]:ball('o',a*1.39+j*.29,-.822,.761,.14,.117,.27)
 cone('o',(0,-.89,1.47),(0,-1.36,1.35),.218)
 if i==1:ball('o',.45,.21,2.169,.226)
 else:
  volcano(0,.56,1.73,[0,0,.67,1.11,1.17][i])
  if i==4:
   for a in [-1,1]:volcano(1.02*a,.59,1.68,.784)
def jipper(i):
 big=i==4
 ball('b',0,0,1.48,1.19,1.76,1.12,n=20)
 ball('w',0,-.286,1.082,1.157,1.56,.817,n=18)
 tube('b',[(0,1.09,1.45),(.24,1.79,1.22),(.54,2.51,1.35)],[.71,.44,.204])
 for a in [-1,1]:
  cone('b',(.53,2.39,1.38),(.45,2.92,1.39+a*.91),.31)
  tube('b',[(a*.82,.19,1.23),(a*1.41,.42,1.03),(a*2.08,.831,.805)],[.45,.322,.016],.49)
  eye(a*.762,-1.172,1.96,.188,-.31*a,'y' if big else 'k')
  if i>1:tube('k',[(a*.537,-1.469,1.928),(a*.745,-1.27,2.184),(a*.91,-.893,2.267)],[.036,.09,.004])
 tube('b',[(0,.21,2.16),(0,.32,2.809),(0,.83,3.361)],[.546,.296,.004],.75)
 h=.83 if big else .245+.039*i
 ball('d' if big else 'k',0,-1.591,1.237,1.018,.356,h,n=20)
 for j in range(11):
  t=(j-5)*.226;x=.99*sin(t)
  for a in [-1,1]:
   if i==1 and j%2:continue
   box('s' if i>=2 else 'w',x,-1.934+.188*x*x,1.237+a*(h-.093)*cos(t),.085,.092,.12,a*t*.43)
 box('o',.774,-2.06,1.21,.15,.124,.16)
 loop('o',.847,-2.116,.856,.19,.08,-.29,0,1.72)
 if i>=3:
  for j in range(24):
   t=j*pi/12;box('s',1.86*cos(t),1.12,1.593+1.57*sin(t),.169,.116,.093,-t)
  loop('v',0,1.15,1.593,1.96,.114,stretch=.855)
 if big:
  for j,k in enumerate(['p','v','a']):loop(k,0,-1.972,1.22,.52-j*.131,.044,tilt=.38)
  star(0,-2.011,1.22,.17)
def inky(i):
 z=1.635
 for j in range(8):
  a=j*pi/4+.31;x=cos(a);y=sin(a)
  spray=j in [0,3] and i>=2 or j in [4,7] and i>=3 or i==4
  h=(1.34+1.05*(j%2)+.48*sin(a)) if spray else .379
  if i==4:h=1.61+1.56*sin(a)
  X=1.94*x if not spray else 2.11*x
  Y=1.27*y
  Q=[(.46*x,.46*y,1.236),(1.02*x,.91*y,.71), (1.49*x,1.14*y,.246+.27*h),(X,Y,h)]
  tube('o',Q,[.318,.276,.226,.159 if spray else .05],n=10)
  for j2 in range(2):ball('f',Q[2][0]+j2*.092,Q[2][1]-.159,Q[2][2]+j2*.116,.072,n=7)
  if spray:
   col=['a','p','l','y','r','v','g','i'][j]
   ball('s',X,Y,h,.245,.224,.26)
   ball('k',X,Y-.149,h+.117,.138)
   tube(col,[(X,Y-.19,h+.123),(X+x*.32,Y-.29,h+.43),(X+x*.62,Y-.31,h+.53),(X+x*.86,Y-.344,h+.43)],[.042,.103,.067,.009])
   ball(col,X+x*.976,Y-.33,h+.31,.067,n=8)
 ball('o',0,0,z,1.062,.957,1.038,n=18)
 eyes(-.904,1.764,.382,.17,i>1);smile(-.958,1.424,.201)
 ball('k',0,.037,2.339,1.082,.932,.584,-.16)
 ball('k',-.71,-.545,2.38,.91,.68,.098,-.16)
 box('p',.621,-.689,2.267,.33,.069,.073,-.14)
 if i>=3:star(-.073,-.909,2.575,.276,'y' if i==4 else 'w')
 if i==4:
  for a in [-1,0,1]:cone('y',(a*.316,0,2.851),(a*.456,0,3.548-.203*abs(a)),.22)
def moffle(i):
 z=1.18+.18*i
 for j in range(12):
  t=j*pi/6;ball('s' if i<3 else 'v',1.03*cos(t),0,z+.81*sin(t),.49,.65,.52,n=10)
 ball('u',0,-.33,z,1.01,.78,.9)
 for a in [-1,1]:
  ball('k',a*1.17,-.53,z+.18,.46,.15,.19,.26*a)
  ball('y',a*.37,-1.06,z,.19,.07,.088,-.14*a)
  tube('w',[(-.11*a,-1.106,z-.2),(.11*a,-1.106,z-.39)],.028)
  for b in [-1,1]:
   x=a*(.64+b*.21)
   tube('k' if i<3 else 'y',[(x,b*.31,z-.76),(x+.16*a,b*.31,z-1.32),(x-.1*a,b*.31,z-1.29),(x+.06*a,b*.31,0)],[.15,.12,.1,.06])
  if i<3:cone('y',(.83*a,-.38,z+.63),(1.26*a,-.53,z+1.05+i*.18),.25)
  else:
   tube('y',[(a*(1.19+(.81-j*.018)*cos(2.48-j*.23)),-.66-j*.01,z+.57+(.81-j*.018)*sin(2.48-j*.23)) for j in range(29)],[.24-j*.006 for j in range(29)])
  if i>=2:tube('y',[(1.7*a,0,z+.21),(1.98*a,0,z-.41),(1.69*a,0,z-.37),(2.05*a,0,z-1.13)],[.05,.13,.12,.01])
 if i==4:
  loop('y',0,.56,z,2.06,.049);star(0,-.97,z+.55,.32)
def piac(i):
 h=.83+.22*i
 ball('g' if i<4 else 'k',0,.19,h,.82,.67,h)
 ball('l',0,-.4,h,.59,.29,h*.76)
 tube('g',[(0,.4,.5),(-.95,.88,.33),(-1.51,.73,.64),(-1.96,.38,1.23)],[.42,.34,.19,.019])
 for a in [-1,1]:
  ball('g',a*.58,-.11,.22,.36,.58,.23)
  tube('g' if i<4 else 'u',[(.61*a,0,h+.26),(1.04*a,-.16,h),(1.55*a,-.28,h+.15*i)],[.24,.2,.16])
  ball('l',1.55*a,-.29,h+.15*i,.24)
  ball('r',.19*a,-.8,h+.18,.23,.12,.18)
  ball('g',.43*a,0,h+1.2,.47,.56,.64)
  ball('w',.43*a,-.42,h+1.3,.31,.24,.39);eye(.43*a,-.64,h+1.3,.137)
  ball('t',a*.36,-1.13,h+1.11,.09,.12,.07)
 w=.78+.113*i
 ball('k',0,-.73,h+.69,w,.76,.36)
 ball('g',0,-.76,h+.97,w,.77,.29)
 ball('l',0,-.77,h+.44,w,.73,.16)
 for j in range(-4,5):
  x=w*j/5;y=-.74-.76*(1-(x/w)**2)**.5
  box('w',x,y,h+.72,w*.093,.085,.132)
  if j not in [-4,-1,3] and i>=2:box('k',x-w*.1,y-.085,h+.79,.055,.055,.089)
 if i>=3:
  for a in [-1,1]:
   x=1.59*a;ball('y',x,0,h+1.28,.2,.11,.13);box('y',x+.15,0,h+1.57,.038,.05,.31);box('y',x+.29,0,h+1.86,.18,.05,.08,.24)
 if i==4:
  for j in range(21):
   t=-2.13+j*.213;box('w',2.32*sin(t),.65,h+.12+2.32*cos(t),.229,.11,.34,t)
   if j%7 not in [2,6]:box('k',2.13*sin(t+.106),.49,h+.12+2.13*cos(t+.106),.119,.07,.2,t+.106)
def batz(i):
 ball('d',0,0,1.1,.59,.55,.84)
 ball('v',0,-.15,1.91,.96,.68,.81)
 for a in [-1,1]:
  ball('v',a*.75,0,2.53,.48,.27,.94,.43*a);ball('p',a*.78,-.216,2.58,.315,.12,.69,.43*a)
  ball('u',a*.31,-.23,.39,.19,.27,.24)
  for j in range(3):cone('w',(a*j*.21,-.54,1.39),(a*j*.25,-.57,.8+.12*j),.23)
  w=.62+.34*i
  for j in range(3):
   tube('d',[(a*.48,.14,1.29),(a*(.9+.39*w),.1,1.85),(a*(.9+w*(1-.16*j)),0,2.52-.84*j)],[.26,.57,.01],flat=.49)
  if i>=2:
   for x,z,r in [(1.39,1.66,.55 if i==2 else .67)]+([(2.38,2.18,.35),(2.16,1.11,.31)] if i==4 else []):
    ball('k',x*a,-.32,z,r,.22,r)
    loop('p',x*a,-.47,z,r*.87,.065);ball('v',x*a,-.55,z,r*.47,.1,r*.47)
    if i>=3:loop('a',x*a,-.63,z,r*.36,.033)
  cone('w',(a*.18,-.826,1.76),(a*.14,-.854,1.55),.082)
 eyes(-.79,2,.35,.16,i>=3);smile(-.812,1.71,.23)
 if i==4:star(0,-.811,2.39,.22)
def lumion(i):
 ball('w',0,0,2,.72,.62,1.04)
 for a in [-1,1]:
  for j in range(6):
   tube(['y','w','a','w','i','t'][j],[(a*.36,.13,2.26),(a*1.59,.15,2.56-j*.21),(a*(3.42-j*.225),.35,4.48-j*.66)],[.17,.32,.014],flat=.52)
  for j in range(3):cone('y',(a*.47,-.13,2.25),(a*(1.53+j*.32),-.21,2.54+.4*j),.21)
  cone('a',(a*.29,.15,1.76),(a*1.3,.47,.14),.33)
  cone('y',(.27*a,0,3.2),(.72*a,.12,4.19),.22)
 cone('w',(0,0,1.69),(0,.04,-.18),.47)
 ball('w',0,-.26,3,.71,.61,.71);eyes(-.831,3.04,.315,.14,True)
 cone('y',(0,-.83,2.93),(0,-1.18,2.53),.22);star(0,-.673,1.99,.39,'a');loop('y',0,.62,3.33,1,.06)
def terragon(i):
 ball('o',0,0,1.1,1.96,1.64,1.24)
 for j in range(9):
  t=j*2*pi/9;x=1.48*sin(t);y=1.21*cos(t)
  ball('u',x,y,1.45,.62,.59,.75,n=8);cone('k',(x,y,1.7),(1.22*x,1.2*y,2.42),.44)
 volcano(0,0,1.97,1.19)
 for a in [-1,1]:
  for b in [-1,1]:
   ball('k',1.41*a,1.12*b,.55,.65,.6,.64)
   for j in range(3):ball('o',1.41*a+.25*(j-1),1.12*b-.51,.33,.102,.17,.17)
 ball('u',0,-1.66,1,.94,.72,.77)
 for a in [-1,1]:
  ball('y',a*.44,-2.27,1.14,.245,.115,.106,-.33*a)
  cone('o',(a*.61,-2,.73),(a*.86,-2.17,1.12),.17)
def solarion(i):
 ball('k',0,.29,1.53,1.08,1.7,1.04)
 for a in [-1,1]:
  for b in [-1,1]:
   ball('u',a*.74,b*1.13,.88,.43,.48,.82);ball('y',a*.74,b*1.13-.16,.3,.47,.58,.31)
 tube('y',[(0,1.23,1.41),(1.61,1.69,1.79),(2.31,1.29,2.84),(2.24,1.11,3.57)],.125)
 star(2.24,1.12,3.57,.46)
 for j in range(18):
  t=j*pi/9;r=2.18 if j%2==0 else 1.87
  cone('o' if j%2 else 'y',(.86*sin(t),-1,2.42+.86*cos(t)),(r*sin(t),-1.02,2.42+r*cos(t)),.47)
 loop('y',0,-1.35,2.42,1.21,.22);ball('k',0,-1.46,2.42,1.14,.77,1.17)
 for a in [-1,1]:
  ball('m',a*.45,-2.17,2.49,.25,.088,.103,-.32*a)
  ball('y',a*.21,-2.17,2.05,.31,.18,.24)
  cone('w',(a*.39,-2.23,2),(a*.35,-2.24,1.65),.092)
 ball('k',0,-2.37,2.21,.18,.11,.119);star(0,-2.19,2.99,.29)
def bot(k):
 ball('w',0,0,1,1,.83,.89)
 ball('k',0,-.65,1.05,.784,.29,.548)
 for a in [-1,1]:
  ball('a',a*.305,-.919,1.067,.093,.046,.188)
  ball(k,a*.43,-.16,.23,.265,.42,.204)
  ball(k,a*.924,0,1,.217,.38,.36)
def pip(i):
 bot('g');tube('t',[(0,0,1.7),(0,0,2.22)],.075)
 for a in [-1,1]:ball('g' if a==1 else 'l',a*.37,0,2.29,.52,.22,.24,-a*.48)
def zipp(i):
 bot('y')
 for a in [-1,1]:
  for j in range(2):ball('i',a*1.02,.29,1.2+.5*j,.43,.18,.8,a*(1.34-.59*j))
  tube('k',[(a*.29,0,1.75),(a*.53,0,2.18)],.045);ball('y',a*.53,0,2.18,.15)
 for j in range(3):box('y',0,-.832,1.56+.092*j,.25-.064*j,.055,.04)
def rolly(i):
 bot('b')
 for j in range(4):ball('b' if j%2==0 else 't',0,.25+j*.36,1.09-j*.096,1.07-j*.073,.41,1.07-j*.07)
 tube('b',[(-.13,1.23,.81),(-1.29,1.25,.45),(-1.61,.41,.71),(-1.31,.28,1.28)],[.43,.36,.29,.068])
def priz(i):
 bot('v')
 for a in [-1,1]:
  cone('v',(a*.59,0,1.52),(a*.83,0,2.27),.34)
  cone('p',(a*.59,-.17,1.55),(a*.8,-.12,2.08),.17)
 for j in range(4):
  tube(['d','v','p','v'][j],[(.39,.47,.61),(1.48,.67,1.11),(1.81-j*.31,.68,1.93),(2.25-j*.63,.44,2.62+.39*j)],[.23,.42,.44,.006],n=5)
 star(0,-.825,1.58,.199,'v')
