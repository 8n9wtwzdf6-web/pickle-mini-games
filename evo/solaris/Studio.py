import bmesh
names=['Bubblekong','Turbo','Cosmo','Volke','Jipper','Inky','Moffle','Piac','Batz','Lumion','Terragon','Solarion','Pip','Zipp','Rolly','Priz']
rows=[[0,1,2],[3,4,5],[6,7,8],[9,10,11,12,13,14,15]][page-1]
fns=[fish,turbo,cosmo]+[globals().get(s.lower()) for s in names[3:]]
def add(name,polys,vs,cs):
 me=B.data.meshes.new(name);me.from_pydata(vs,[],polys);me.update()
 ob=B.data.objects.new(name,me);C.objects.link(ob)
 keys=list(dict.fromkeys(q[0] for q in cs))
 for k in keys:me.materials.append(mats[k])
 for poly,(k,smooth) in zip(me.polygons,cs):poly.material_index=keys.index(k);poly.use_smooth=smooth
 return ob
def text(txt,x,z,size,k='w'):
 font=B.data.curves.new(txt,'FONT');font.body=txt;font.align_x='CENTER';font.align_y='CENTER';font.size=size;font.space_character=1.1;font.materials.append(mats[k])
 o=B.data.objects.new(txt,font);C.objects.link(o);o.location=(x,-3.1,z);o.rotation_euler=(pi/2,0,0)
def export(ob,idx):
 B.ops.object.select_all(action='DESELECT');B.context.view_layer.objects.active=ob;ob.select_set(True)
 me=ob.data;me.calc_loop_triangles()
 mod=ob.modifiers.new('Mobile','DECIMATE');mod.ratio=min(.92,5100/len(me.loop_triangles));mod.use_collapse_triangulate=True
 B.ops.object.modifier_apply(modifier=mod.name)
 me=ob.data;me.calc_loop_triangles()
 colors=[P[m.name] for m in me.materials];verts=[];faces=[]
 for vert in me.vertices:
  x,y,z=vert.co;verts.extend([round(-x*10000),round(z*10000),round(y*10000)])
 for t in me.loop_triangles:faces.extend([j+1 for j in t.vertices]+[t.material_index+1])
 data=json.dumps([colors,verts,faces],separators=(',',':'))
 assert len(data)<190000
 (D/'src'/('Mesh%d.luau'%idx)).write_text('return [==['+data+']==]')
 print('MESH',idx,ob.name,len(verts)//3,len(faces)//4,flush=True)
 B.ops.export_scene.gltf(filepath=str(A/(ob.name+'.glb')),use_selection=True,export_format='GLB',export_animations=False)
for row,j in enumerate(rows):
 C=B.data.collections.new(names[j]);S.collection.children.link(C)
 for i in (range(1,5) if page!=4 else [1]):
  vs=[];fs=[];cs=[]
  fns[j](i)
  name=names[j]+('_'+['Lv01','Lv05','Lv09','Ult'][i-1] if page!=4 else '')
  ob=add(name,fs,vs,cs)
  angle={'Cosmo':.27,'Volke':.31,'Jipper':.67,'Piac':.43,'Solarion':.58,'Terragon':.38,'Rolly':.44,'Priz':.24}.get(names[j],.13)
  if j==1 and i==4:angle=.21
  ang=Matrix.Rotation(angle,3,'Z')
  orig=[ang@V(p) for p in vs];lo=[min(v[q] for v in orig) for q in range(3)];hi=[max(v[q] for v in orig) for q in range(3)]
  scale=min(4.41/(hi[0]-lo[0]),3.65/(hi[2]-lo[2]))*(.75+.084*(i-1) if page!=4 else 1)
  for u in ob.data.vertices:u.co.z-=lo[2]
  export(ob,5+j*4+i-1 if page!=4 else 41+j-9)
  if page==4:
   x=(-6+6*row if row<3 else -7.5+(row-3)*5);z=1.03 if row<3 else -3.97
  else:x=(i-2.5)*5;z=5.03-row*5.12-1.8
  ob.rotation_euler.z=angle;ob.scale=(scale,)*3;ob.location=(x-(hi[0]+lo[0])*.5*scale,0,z)
  label=names[j].upper() if page==4 else names[j].upper()+'    /    '+['01','05','09','ULT'][i-1]
  text(label,x,z-.35,.30,'m' if i==4 or j in [9,10,11] else 'w')
  vs=[];fs=[];cs=[]
  ball('glass',x,1.8,z+.04,1.57,.15,.082,n=22)
  box('rim',x,3.8,z+1.71,2.4,.10,2.465)
  box('bg',x,3.62,z+1.71,2.38,.061,2.44)
  add('Tile '+name,fs,vs,cs)
C=B.data.collections.new('Lighting');S.collection.children.link(C)
def look(o,p):o.rotation_euler=(V(p)-o.location).to_track_quat('-Z','Y').to_euler()
for xyz,energy,size,color in [((-5,-9,9),2350,9,(1,.91,.85)),((7,-8,1),1650,8,(.78,.89,1)),((-6,-6,-5),1000,6,(1,.92,.95)),((0,3,8),2350,7,(.56,.77,1))]:
 l=B.data.lights.new('Softbox','AREA');l.energy=energy;l.size=size;l.color=color
 ob=B.data.objects.new('Studio',l);C.objects.link(ob);ob.location=xyz;look(ob,(0,0,0))
cam=B.data.objects.new('Cast',B.data.cameras.new('Camera'));C.objects.link(cam);S.camera=cam
cam.data.type='ORTHO';cam.data.ortho_scale=20.7;cam.location=(0,-42,2.84);look(cam,(0,0,.14 if page!=4 else .66))
for ar in B.context.screen.areas:
 if ar.type=='VIEW_3D':ar.spaces.active.region_3d.view_perspective='CAMERA';ar.spaces.active.shading.color_type='MATERIAL'
S.render.filepath=str(A/f'Cast_{page}.png')
B.ops.object.select_all(action='DESELECT')
B.ops.wm.save_as_mainfile(filepath=str(A/f'EVO_Cast_{page}.blend'),compress=True)
B.ops.render.render(write_still=True)
