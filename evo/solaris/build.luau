local modules={"Rubbit"}
for i=1,53 do table.insert(modules,"Mesh"..i) end
local R = require("@lune/roblox")
local fs = require("@lune/fs")
local A = require("./src/Arena")(R)
local d = R.Instance.new("DataModel")
local function make(parent, class, name, source)
	local a = R.Instance.new(class)
	a.Name = name
	if source then
		a.Source = fs.readFile("src/" .. source .. ".luau")
	end
	a.Parent = parent
	return a
end
local w = d:GetService("Workspace")
w.StreamingEnabled = false
local camera = make(w, "Camera", "Camera")
camera.CFrame = R.CFrame.lookAt(R.Vector3.new(0, 151, 142), R.Vector3.new(0, 0, 0))
camera.Focus = R.CFrame.new()
w.CurrentCamera = camera
local field = make(w, "Folder", "Solaris")
A.map(field)
local light = d:GetService("Lighting")
light.Brightness = 2
light.ClockTime = 14
light.Ambient = R.Color3.fromRGB(135, 145, 170)
light.OutdoorAmbient=R.Color3.fromHex("A8B9D6")
light.GlobalShadows=true
local bloom=make(light,"BloomEffect","SolarHalo")
bloom.Intensity=.28
bloom.Size=23
bloom.Threshold=1.12
local grade=make(light,"ColorCorrectionEffect","SolarisGrade")
grade.Saturation=.17
grade.Contrast=.075
local rs = d:GetService("ReplicatedStorage")
make(rs, "ModuleScript", "Arena", "Arena")
make(rs, "ModuleScript", "Match", "Match")
for _,n in modules do
 make(rs,"ModuleScript",n,n)
end
local sp = make(d:GetService("StarterPlayer"), "StarterPlayerScripts", "StarterPlayerScripts")
make(sp, "LocalScript", "EVO", "Client")
local srv = make(d:GetService("ServerScriptService"), "Script", "Solo")
srv.Source = "game:GetService('Players').CharacterAutoLoads = false"
for _, n in { "RUBBIT", "PIP", "ZIPP", "ROLLY", "PRIZ", "BOT", "LUMION", "TERRAGON", "SOLARION" } do
	for _, lv in { 1, 5, 9, 15 } do
		local obj = A.actor(n, lv, lv == 15)
		assert(obj.PrimaryPart and #obj:GetChildren() > 4)
		obj:Destroy()
	end
end
local bytes = R.serializePlace(d)
fs.writeFile("EVO_Alpha_0.7.rbxl", bytes)
local copy = R.deserializePlace(bytes)
assert(#copy:GetService("Workspace").Solaris:GetChildren() > 400)
for _, x in copy:GetDescendants() do
	if x:IsA("LuaSourceContainer") then
		print(x:GetFullName(), #x.Source)
		assert(#x.Source > 40)
	end
end
assert(copy:GetService("ReplicatedStorage").Match.Source == fs.readFile("src/Match.luau"))
assert(copy:GetService("ReplicatedStorage").Arena.Source == fs.readFile("src/Arena.luau"))
assert(copy:GetService("StarterPlayer").StarterPlayerScripts.EVO.Source == fs.readFile("src/Client.luau"))
for _, item in copy:GetService("Workspace").Solaris:GetChildren() do
	assert(item.Anchored and item.Size.X > 0)
end
for _,n in modules do
 assert(copy:GetService("ReplicatedStorage")[n].Source==fs.readFile("src/"..n..".luau"))
end
print(#bytes, #field:GetChildren())
