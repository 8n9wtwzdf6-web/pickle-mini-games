local R=require("@lune/roblox")
local fs=require("@lune/fs")
local serde=require("@lune/serde")
local place=R.deserializePlace(fs.readFile("EVO_Alpha_0.7.rbxl"))
local f=place:GetService("Workspace").Solaris
local A=require("./src/Arena")(R)
local c,v=R.CFrame.new,R.Vector3.new
for _,s in {-1,1} do
 for _,z in {-40,40} do
  for _,x in {s*34,s*70} do
   local k=s<0 and "32DEFA" or "FF7147"
   A.ring(f,k,x,.74,z,7.95,28,.18)
   A.ring(f,k,x,4.1,z,4.48,28,.54)
   for _,a in {-1,1} do A.part(f,"Goal","FFD057",v(.64,4.1,.64),c(x+a*4.48,2.05,z)) end
  end
 end
end
A.core(f)
local rows={}
for _,p in f:GetChildren() do
 if A.detailId(p.Name,p.CFrame.Position.X) then continue end
 local sz=p.Size
 local shape=p:FindFirstChildOfClass("SpecialMesh") and "Ball" or p.Shape.Name
 table.insert(rows,{p.Name,shape,p.Color:ToHex(),p.Material.Name=="Neon",{sz.X,sz.Y,sz.Z},{p.CFrame:GetComponents()}})
end
fs.writeFile("Solaris.json",serde.encode("json",rows))
fs.writeFile("Details.json",serde.encode("json",A.details()))
print(#rows)
