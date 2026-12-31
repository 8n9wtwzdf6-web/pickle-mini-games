import bpy as b,glob,os
for file in sorted(glob.glob('assets/*.glb')):
 b.ops.wm.read_factory_settings(use_empty=True)
 assert 'FINISHED' in b.ops.import_scene.gltf(filepath=os.path.abspath(file))
 objects=[o for o in b.context.scene.objects if o.type=='MESH']
 assert len(objects)>0
 print('PASS GLB',file,len(objects),sum(len(o.data.polygons) for o in objects))
