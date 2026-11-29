local fs = require('@lune/fs')
local R = require('@lune/roblox')
local source = fs.readFile('roblox-palace-defense/ServerScriptService/01_PalaceWorld.server.lua')
local extract = string.match(source, '(local function placeGateRoof%b()%s.-)\nend\n')
assert(extract, 'gate roof placement function is missing')
local fn = assert(loadstring(extract .. '\nend\nreturn placeGateRoof'))
local template, report, pivot, clone = nil, {}, nil, nil
local storage = {FindFirstChild = function(_, key) assert(key=='GateRoof'); return template end}
local function makeTemplate(kind, mesh, throws)
    local part = R.Instance.new('Part')
    part.Anchored = false
    local children = mesh and {{IsA=function(_,cls) return cls=='MeshPart' or cls=='BasePart' end, CanCollide=true, CanTouch=true, CanQuery=true, Anchored=false}} or {part}
    clone = {GetDescendants=function() return children end, PivotTo=function(_, value) assert(not throws,'test pivot failure');pivot=value end, Destroy=function(self) self.destroyed=true end}
    return {Archivable=true, IsA=function(_, cls) return cls==kind end, Clone=function() return clone end}, children
end
setfenv(fn, setmetatable({ReplicatedStorage=storage,CFrame=R.CFrame,warn=function(s) table.insert(report,s) end}, {__index=getfenv()}))
local placeGateRoof = fn()
local parent = {};local function place()return placeGateRoof(parent,470)end
assert(not place() and #report==1, 'missing model signals fallback')
template = makeTemplate('Folder', true);assert(not place())
template = makeTemplate('Model', false);assert(not place() and clone.destroyed)
template = makeTemplate('Model', true, true);assert(not place() and clone.destroyed)
local parts;template, parts = makeTemplate('Model', true);assert(place())
assert(pivot.Position == R.Vector3.new(0,55,470) and clone.Parent==parent)
assert(parts[1].Anchored and not parts[1].CanCollide and not parts[1].CanTouch and not parts[1].CanQuery)
print('PASS: missing/wrong/empty/failed-pivot fallback; model anchor and visual-only mesh')
