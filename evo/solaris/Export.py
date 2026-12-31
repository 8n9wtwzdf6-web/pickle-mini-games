import bpy as b,json,os
from pathlib import Path
from mathutils import Vector as V
d=Path(os.getcwd());out=d/'assets'
for i,name in enumerate(['01_Sprout','02_Shade','03_Nightmare','04_Eclipse'],1):
 b.ops.object.select_all(action='DESELECT')
 root=b.data.objects[name];root.location=(0,0,0);root.rotation_euler=(0,0,0)
 a=list(root.children)
 for q in a:q.select_set(True)
 b.context.view_layer.objects.active=a[0];b.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM')
 b.ops.object.join();ob=b.context.object;ob.name='Rubbit_'+name
 b.ops.object.transform_apply(location=True,rotation=True,scale=True)
 mod=ob.modifiers.new('Mobile','DECIMATE');mod.ratio=.38 if i!=3 else .263;mod.use_collapse_triangulate=True
 b.ops.object.modifier_apply(modifier=mod.name)
 me=ob.data;me.calc_loop_triangles()
 colors=[];verts=[];faces=[]
 for p in me.vertices:
  x,y,z=p.co; verts.extend([round(-x*10000),round(z*10000),round(y*10000)])
 for t in me.loop_triangles:
  mat=ob.material_slots[t.material_index].material
  h=''.join('%02x'%round(255*(12.92*c if c<=.0031308 else 1.055*c**(1/2.4)-.055)) for c in mat.diffuse_color[:3])
  if h not in colors:colors.append(h)
  faces.extend([v+1 for v in t.vertices]+[colors.index(h)+1])
 data=json.dumps([colors,verts,faces],separators=(',',':'))
 print(name,len(verts)//3,len(faces)//4,len(data),flush=True)
 assert len(faces)//4<19000
 (d/'src'/('Mesh%d.luau'%i)).write_text('return [==['+data+']==]')
 b.ops.export_scene.gltf(filepath=str(out/(ob.name+'.glb')),use_selection=True,export_format='GLB',export_animations=False,export_yup=True)
