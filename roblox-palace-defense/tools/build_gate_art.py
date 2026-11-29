"""Blender background script: save an editable gate roof, a GLB, and a review render."""
import math, sys
from pathlib import Path
import bpy
from mathutils import Vector

out=Path(sys.argv[sys.argv.index('--')+1]);out.mkdir(parents=True,exist_ok=True)
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)

def material(name,rgb):
    m=bpy.data.materials.new(name);m.diffuse_color=(*rgb,1);m.use_nodes=True
    b=m.node_tree.nodes.get('Principled BSDF');b.inputs['Base Color'].default_value=(*rgb,1);b.inputs['Roughness'].default_value=.72
    return m

tile=material('기와 · charcoal',(.075,.095,.13)); edge=material('용마루 · slate',(.22,.25,.28)); timber=material('목재 · vermilion',(.39,.053,.033)); teal=material('단청 · jade',(.035,.31,.22)); cream=material('단청 · ivory',(.72,.56,.32))

def mesh(name,vs,faces,mat):
    m=bpy.data.meshes.new(name);m.from_pydata(vs,[],faces);m.update();o=bpy.data.objects.new(name,m);bpy.context.collection.objects.link(o);o.data.materials.append(mat);return o

def box(name,x,y,z,w,d,h,mat):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,y,z));o=bpy.context.object;o.name=name;o.dimensions=(w,d,h);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.data.materials.append(mat);return o

def tube(name,points,r,mat):
    c=bpy.data.curves.new(name,'CURVE');c.dimensions='3D';c.bevel_depth=r;c.bevel_resolution=1;s=c.splines.new('POLY');s.points.add(len(points)-1)
    for p,v in zip(s.points,points):p.co=(*v,1)
    o=bpy.data.objects.new(name,c);bpy.context.collection.objects.link(o);o.data.materials.append(mat);bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o;bpy.ops.object.convert(target='MESH')

def roof(w,d,z,height):
    def point(u,v):
        a=abs(v);return (u*w*(.37+.13*a),v*d/2,z+height*(1-a)**1.7+(abs(u)**7)*a*a*.035*w)
    nu,nv=24,16; vs=[point(-1+2*i/nu,-1+2*j/nv) for j in range(nv+1) for i in range(nu+1)]
    faces=[]
    for j in range(nv):
        for i in range(nu):
            k=j*(nu+1)+i;faces.append((k,k+1,k+nu+2,k+nu+1))
    o=mesh('Curved tiled roof',vs,faces,tile);mod=o.modifiers.new('Tile thickness','SOLIDIFY');mod.thickness=.24
    for i in range(25):
        u=-1+2*i/24; tube('Tile rib',[tuple(a+(0,0,.12)[k] for k,a in enumerate(point(u,-1+2*j/16))) for j in range(17)],.12,edge)
    for v in (-1,0,1):tube('Eave or ridge',[point(-1+2*i/24,v) for i in range(25)],.35,edge)
    for y in (-d*.46,d*.46):
        box('Painted eave beam',0,y,z-.45,w*.92,.65,.82,timber)
        for i in range(-9,10):
            x=i*w*.043;box('Dancheong jade',x,y*1.012,z-.35,w*.027,.72,.37,teal);box('Dancheong ivory',x,y*1.019,z-.38,w*.008,.74,.25,cream)

roof(114,50,0,8.8);roof(80,36,9.6,6.7)
assets=list(bpy.context.scene.objects);bpy.ops.object.select_all(action='SELECT');bpy.ops.export_scene.gltf(filepath=str(out/'Palace-Gate-Roof.glb'),export_format='GLB',use_selection=True)
# Presentation-only supports and lighting; they are excluded from the GLB.
for x in (-41,-15,15,41):box('Review column',x,0,-7.5,3,3,15,timber)
box('Review plinth',0,0,-15.5,101,30,1,edge)
scene=bpy.context.scene;scene.render.engine='BLENDER_EEVEE_NEXT';scene.render.resolution_x=1000;scene.render.resolution_y=680;scene.render.resolution_percentage=100
bpy.ops.object.camera_add(location=(100,145,83));cam=bpy.context.object;cam.rotation_euler=(Vector((0,0,0))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=142;cam.data.clip_end=500;scene.camera=cam
for pos,power,size in [((45,30,95),150000,70),((-48,-30,48),90000,45)]:
    bpy.ops.object.light_add(type='AREA',location=pos);light=bpy.context.object;light.data.energy=power;light.data.shape='DISK';light.data.size=size;light.rotation_euler=(-light.location).to_track_quat('-Z','Y').to_euler()
scene.world.use_nodes=True;scene.world.node_tree.nodes.get('Background').inputs[0].default_value=(.15,.18,.23,1);scene.world.node_tree.nodes.get('Background').inputs[1].default_value=.55
scene.render.filepath=str(out/'Palace-Gate-Roof.png');bpy.ops.wm.save_as_mainfile(filepath=str(out/'Palace-Gate-Roof.blend'));bpy.ops.render.render(write_still=True)
print('Completed gate art',len(assets))
