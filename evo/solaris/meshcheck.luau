-- Check serialized data, including all face, vertex and color references.
local fs=require("@lune/fs")
local R=require("@lune/roblox")
local serde=require("@lune/serde")
local luau=require("@lune/luau")
local store=R.deserializePlace(fs.readFile("EVO_Alpha_0.7.rbxl")):GetService("ReplicatedStorage")
local function mock()
 local v,c,f=0,0,0
 return {
  AddColor=function(_,a,b) assert(b==1) c+=1 return c end,
  AddVertex=function(_,p) assert(p.Magnitude<45) v+=1 return v end,
  AddTriangle=function(_,a,b,k) assert(a and b and k and a~=b and a~=k and b~=k) f+=1 return f end,
  SetFaceColors=function(_,face,co) assert(face==f and co[1] and co[1]<=c and co[2]==co[3]) end
 }
end
local assets={CreateEditableMesh=mock,CreateMeshPartAsync=function()return R.Instance.new("MeshPart")end}
local env={Vector3=R.Vector3,Enum=R.Enum,Instance=R.Instance,Color3=R.Color3,CFrame=R.CFrame,Content={fromObject=function(m)return m end},
task={spawn=function(fn)fn()end,wait=function()end},
game={GetService=function(_,key)
 if key=="ReplicatedStorage" then return {WaitForChild=function(_,n)return store[n] end}
 elseif key=="AssetService" then return assets
 else return {JSONDecode=function(_,raw)return serde.decode("json",raw)end} end
end},require=function(o)return luau.load(o.Source)()end}
local m=luau.load(store.Rubbit.Source,{environment=env,injectGlobals=true})()
m.preload()
for i=1,53 do
 m.request(i)
 assert(m.state(i)=="BLENDER")
 local model=m.copy(i)
 assert(model.PrimaryPart and model.RubbitMesh.Size.Y>0.2)
 local raw=serde.decode("json",luau.load(store["Mesh"..i].Source)())
 print("PASS mock mesh build",i,#raw[2]/3,#raw[3]/4,model.RubbitMesh.Size)
end
