-- Blender coordinates are rotated into Roblox space during export.
local Rubbit = {}
local assets = game:GetService("AssetService")
local store = game:GetService("ReplicatedStorage")
local json = game:GetService("HttpService")
local cache, keepAlive, status = {}, {}, {}
local function create(index)
 local raw = json:JSONDecode(require(store:WaitForChild("Mesh"..index)))
 local palette, verts, faces = raw[1],raw[2],raw[3]
 local mesh = assert(assets:CreateEditableMesh(),"Mesh budget unavailable")
 local colors,ids = {},{}
 for i,h in ipairs(palette) do colors[i]=mesh:AddColor(Color3.fromHex(h),1) end
 local low,high=Vector3.new(99,99,99),Vector3.new(-99,-99,-99)
 for i=1,#verts,3 do
  local pt=Vector3.new(verts[i],verts[i+1],verts[i+2])/10000
  ids[#ids+1]=mesh:AddVertex(pt)
  low=Vector3.new(math.min(low.X,pt.X),math.min(low.Y,pt.Y),math.min(low.Z,pt.Z))
  high=Vector3.new(math.max(high.X,pt.X),math.max(high.Y,pt.Y),math.max(high.Z,pt.Z))
 end
 for i=1,#faces,4 do
  local fid=mesh:AddTriangle(ids[faces[i]],ids[faces[i+1]],ids[faces[i+2]])
  local co=colors[faces[i+3]]
  mesh:SetFaceColors(fid,{co,co,co})
  if i%2400==1 then task.wait() end
 end
 local part=assets:CreateMeshPartAsync(Content.fromObject(mesh),{CollisionFidelity=Enum.CollisionFidelity.Box})
 part.Name="RubbitMesh"
 part.Anchored=true
 part.CanCollide=false
 part.CanTouch=false
 part.CanQuery=false
 part.Color=Color3.new(1,1,1)
 part.Material=Enum.Material.SmoothPlastic
 part.DoubleSided=true
 local span=high-low
 local scale=index>=48 and 1 or ({2.12,2.21,2.27,2.61})[index] or (index==43 and 16 or index>=44 and 5 or index>=41 and 12 or ({7.9,9,10.5,12.7})[(index-1)%4+1])/math.max(span.X,span.Y,span.Z)
 part.Size=(high-low)*scale
 part.CFrame=CFrame.new((high+low)*(.5*scale))
 local m=Instance.new("Model")
 m.Name="EVO_Rubbit_"..index
 local pivot=Instance.new("Part")
 pivot.Anchored=true
 pivot.Size=Vector3.new(.1,.1,.1)
 pivot.Transparency=1
 pivot.CanCollide=false
 pivot.CanQuery=false
 pivot.CanTouch=false
 pivot.CFrame=CFrame.new()
 pivot.Parent=m
 m.PrimaryPart=pivot
 part.Parent=m
 keepAlive[index]=mesh
 cache[index]=m
 status[index]="BLENDER"
end
function Rubbit.request(i)
 if status[i] then return end
 status[i]="LOADING"
 task.spawn(function()
  local ok,err=pcall(create,i)
  if not ok then status[i]="BASIC" warn("EVO | MESH "..i.." | "..tostring(err)) end
 end)
end
function Rubbit.preload() Rubbit.request(1) end
function Rubbit.state(i) return status[i] or "LOADING" end
function Rubbit.copy(i)
 if cache[i] then return cache[i]:Clone() end
 return nil
end
return Rubbit
