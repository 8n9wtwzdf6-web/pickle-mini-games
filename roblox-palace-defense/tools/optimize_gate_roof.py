"""Run with Blender: blender -b --python optimize_gate_roof.py -- INPUT.glb OUTPUT.glb"""
import sys
from pathlib import Path

import bpy

source, output = map(Path, sys.argv[sys.argv.index('--') + 1:])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(source))
objects = [o for o in bpy.context.scene.objects if o.type == 'MESH']
assert len(objects) in (214, 5), len(objects)
groups = {}
for obj in objects:
    assert len(obj.data.materials) == 1, obj.name
    groups.setdefault(obj.data.materials[0].name, []).append(obj)
assert len(groups) == 5, groups.keys()
joined = []
for material, group in sorted(groups.items()):
    bpy.ops.object.select_all(action='DESELECT')
    for obj in group:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = group[0]
    if len(group) > 1:
        bpy.ops.object.join()
    obj = bpy.context.object
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    obj.name = material.split(' · ')[-1].title()
    obj.data.name = obj.name
    obj.data.calc_loop_triangles()
    triangles = len(obj.data.loop_triangles)
    if triangles > 9900:
        decimate = obj.modifiers.new('Mesh triangle budget', 'DECIMATE')
        decimate.ratio = 9800 / triangles
        bpy.ops.object.modifier_apply(modifier=decimate.name)
        obj.data.calc_loop_triangles()
    print(obj.name, len(group), len(obj.data.loop_triangles))
    assert len(obj.data.loop_triangles) <= 10000
    joined.append(obj)
bpy.ops.object.select_all(action='DESELECT')
for obj in joined:
    obj.select_set(True)
output.parent.mkdir(parents=True, exist_ok=True)
bpy.ops.export_scene.gltf(filepath=str(output), export_format='GLB', use_selection=True)
