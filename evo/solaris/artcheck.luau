local R=require("@lune/roblox")
local fs=require("@lune/fs")
local luau=require("@lune/luau")
local place=R.deserializePlace(fs.readFile("EVO_Alpha_0.7.rbxl"))
local script=place:GetService("StarterPlayer").StarterPlayerScripts.EVO.Source
local A=require("./src/Arena")(R)
local chunk=script:sub(script:find("local crystals=",1,true),script:find("local mobIds=",1,true)-1)
for _,hd in {true,false} do
 local pieces={}
 for _,p in place:GetService("Workspace").Solaris:GetChildren() do
  table.insert(pieces,{Name=p.Name,Position=p.CFrame.Position,CFrame=p.CFrame,Material=p.Material,Size=p.Size,IsA=function()return true end})
 end
 local count=0
 local env={A=table.clone(A),v=R.Vector3.new,c=R.CFrame.new,CFrame=R.CFrame,Enum=R.Enum,workspace={WaitForChild=function()return {GetChildren=function()return pieces end}end},task={spawn=function(f)f()end},Rubbit={request=function()end,state=function()return hd and "BLENDER" or "BASIC" end,copy=function(id)
 return {RubbitMesh={},ScaleTo=function(_,s)assert(s>0)end,PivotTo=function(_,cf)assert(cf.Position.Magnitude<230)count+=1 end}
 end}}
 env.A.part=function()return {}end
 local inspect=luau.load(chunk.."\nreturn #crystals,#falls",{environment=env,injectGlobals=true})
 local n,f=inspect()
 assert(count==(hd and 52 or 0) and f>0 and n==(hd and 22 or 12))
 for _,p in pieces do if A.detailId(p.Name,p.Position.X) then assert((p.Transparency==1)==hd)end end
 print("PASS scenery placement and fallback",hd,count,n,f)
end
