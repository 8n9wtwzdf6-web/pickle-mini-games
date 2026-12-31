import bpy as b, json, math, os, sys
from mathutils import Matrix as M,Vector as V
from collections import defaultdict
from pathlib import Path
from math import pi
b.ops.wm.read_factory_settings(use_empty=True)
s=b.context.scene
s.render.engine='CYCLES';s.cycles.samples=int(os.getenv('SAMPLES','6'));s.cycles.max_bounces=2;s.cycles.use_denoising=False
s.render.resolution_x=1920;s.render.resolution_y=1080;s.render.resolution_percentage=int(os.getenv('PCT','100'))
s.view_settings.view_transform='AgX';s.view_settings.look='AgX - High Contrast'
s.world=b.data.worlds.new('Firmament');s.world.use_nodes=True
bg=s.world.node_tree.nodes.get('Background')
shape={}
for t,op,kw in [('Ball',b.ops.mesh.primitive_uv_sphere_add,dict(segments=14,ring_count=9,radius=.5)),('Block',b.ops.mesh.primitive_cube_add,dict(size=1)),('Cylinder',b.ops.mesh.primitive_cylinder_add,dict(vertices=96,radius=.5,depth=1))]:
 op(**kw);o=b.context.object;me=o.data;R=M.Rotation(pi/2,3,'Y') if t=='Cylinder' else M.Identity(3)
 shape[t]=([R@v.co for v in me.vertices],[list(p.vertices) for p in me.polygons]);b.data.objects.remove(o,do_unlink=True)
bags=defaultdict(lambda:[[],[]])
T=M(((1,0,0),(0,0,-1),(0,1,0)))
for name,t,h,lit,size,cf in json.load(open('Solaris.json')):
 vs,fs=bags[name,t,h,lit];off=len(vs);p=T@V(cf[:3]);A=T@M([cf[i:i+3] for i in (3,6,9)])@M.Diagonal(V(size))
 vs.extend([p+A@v for v in shape[t][0]]);fs.extend([[v+off for v in f] for f in shape[t][1]])
for idx,x,y,z,angle,scale in json.load(open('Details.json')):
 raw=Path('src/Mesh%d.luau'%idx).read_text().split('[==[')[1].split(']==]')[0]
 palette,verts,tris=json.loads(raw)
 A=T@M.Rotation(math.radians(angle),3,'Y');P=T@V((x,y,z))
 pts=[P+A@V(verts[j:j+3])*(scale/10000) for j in range(0,len(verts),3)]
 for j in range(0,len(tris),4):
  a,bb,c,m=tris[j:j+4];h=palette[m-1]
  vs,fs=bags['Biome'+str(idx),'Facets',h,False];off=len(vs)
  vs.extend([pts[a-1],pts[bb-1],pts[c-1]]);fs.append([off,off+1,off+2])

materials={}
for (name,t,h,lit),(vs,fs) in bags.items():
 me=b.data.meshes.new(name);me.from_pydata(vs,[],fs);me.update()
 o=b.data.objects.new(name,me);s.collection.objects.link(o)
 if t=='Ball':me.polygons.foreach_set('use_smooth',[True]*len(fs))
 if (h,lit) not in materials:
  m=b.data.materials.new(h);m.use_nodes=True;bs=m.node_tree.nodes.get('Principled BSDF')
  col=tuple((j/255)**2.2 for j in bytes.fromhex(h))+(1,)
  bs.inputs['Base Color'].default_value=col;m.diffuse_color=col
  bs.inputs['Roughness'].default_value=.39
  if lit:bs.inputs['Emission Color'].default_value=col;bs.inputs['Emission Strength'].default_value=2.45
  materials[h,lit]=m
 me.materials.append(materials[h,lit])
cam=b.data.objects.new('Overview',b.data.cameras.new('Solaris'));s.collection.objects.link(cam);s.camera=cam
cam.data.type='ORTHO';cam.data.ortho_scale=258;cam.location=(0,-240,210);cam.rotation_euler=(V((0,0,-1))-cam.location).to_track_quat('-Z','Y').to_euler()
sun=b.data.lights.new('Key','SUN');ob=b.data.objects.new('Sunlight',sun);s.collection.objects.link(ob);sun.angle=.13
s.use_nodes=True;nt=s.node_tree;nt.nodes.clear();rl=nt.nodes.new('CompositorNodeRLayers');gl=nt.nodes.new('CompositorNodeGlare');gl.glare_type='FOG_GLOW';gl.quality='HIGH';gl.threshold=1.39;gl.size=8;out=nt.nodes.new('CompositorNodeComposite');nt.links.new(rl.outputs[0],gl.inputs[0]);nt.links.new(gl.outputs[0],out.inputs[0])
for ar in b.context.screen.areas:
 if ar.type=='VIEW_3D':ar.spaces.active.region_3d.view_perspective='CAMERA';ar.spaces.active.shading.color_type='MATERIAL'
for mode in sys.argv[sys.argv.index('--')+1:]:
 day=mode=='Day'
 bg.inputs[0].default_value=(.18,.43,1,1) if day else (.085,.042,.26,1)
 bg.inputs[1].default_value=.77 if day else .75
 sun.energy=3.45 if day else 2.35;sun.color=(1,.89,.77) if day else (1,.35,.15)
 ob.rotation_euler=(.49,-.43,-.42) if day else (1.09,-.55,-.64)
 s.render.filepath=os.path.abspath('Solaris_'+mode+'.png')
 if mode=="Day":b.ops.wm.save_as_mainfile(filepath=os.path.abspath('Solaris.blend'),compress=True)
 b.ops.render.render(write_still=True)
