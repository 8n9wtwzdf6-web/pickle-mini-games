#!/usr/bin/env python3
"""Roblox 런타임 없이 07_UnitMerge · PalaceCore 를 돌리는 헤드리스 스텁 테스트 (lupa/LuaJIT).

검증 항목
  · 3기 합성: ★2 로 올라가고 체력·공격력 배수가 적용되며 나머지 2기는 사라진다
  · ScaleTo 지면(y) 보정: 확대 후에도 발밑 피벗 y 가 그대로다 (WorldPivot/PivotTo)
  · 15% 잭팟: 1+1 대성공 시 같은 병종 1기가 더 소환되고 배너가 뜬다
  · PalaceCore: 어명 배수(피의 칙령 +50%), 금전 이자, 승급 조건, 코옵 자리 배정
"""
import os
import sys

from lupa import LuaRuntime, LuaError

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

STUB = r"""
-- ---------------------------------------------------------------- Roblox 스텁
local log = { spawned = {}, banners = {}, notices = {} }
_G.log = log

Instance = {}
local function newInstance(cls)
  local inst = { ClassName = cls, Name = cls, children = {}, Parent = nil }
  inst.WaitForChild = function(self, name) return name end
  inst.FindFirstChild = function(self) return nil end
  inst.GetChildren = function(self) return {} end
  inst.FireClient = function() end
  inst.FireAllClients = function(self, a, b, c) log.lastBanner = { a, b, c } end
  inst.IsA = function() return false end
  return inst
end
Instance.new = function(cls) return newInstance(cls) end

Random = { new = function() return { NextInteger = function(_, a, b) return a end } end }
Color3 = {}
Color3.fromRGB = function(r, g, b) return { r = r, g = g, b = b } end
Enum = { Material = { Neon = "Neon" }, PartType = { Cylinder = "Cylinder", Ball = "Ball" } }

local function vec(x, y, z)
  local v = { X = x or 0, Y = y or 0, Z = z or 0 }
  return setmetatable(v, { __index = { Magnitude = 0 } })
end
Vector3 = { new = function(x, y, z) return vec(x, y, z) end, xAxis = vec(1,0,0), yAxis = vec(0,1,0) }

local CF = {}
CF.__index = function(t, k)
  if k == "Position" then return { X = t.X, Y = t.Y, Z = t.Z } end
  return nil
end
CF.__mul = function(a, b)
  return setmetatable({ X = a.X + b.X, Y = a.Y + b.Y, Z = a.Z + b.Z }, CF)
end
CF.__sub = function(a, b)
  return setmetatable({ X = a.X - b.X, Y = a.Y - b.Y, Z = a.Z - b.Z }, CF)
end
local function cframe(x, y, z)
  return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, CF)
end
CFrame = {
  new = function(a, b, c)
    if type(a) == "table" then return cframe(a.X, a.Y, a.Z) end
    return cframe(a, b, c)
  end,
  Angles = function() return cframe(0, 0, 0) end,
  lookAt = function(a) return cframe(a.X, a.Y, a.Z) end,
}

local players = {}
local PlayersService = {
  GetPlayers = function() return players end,
  PlayerAdded = { Connect = function() end },
  PlayerRemoving = { Connect = function() end },
}
game = {
  GetService = function(self, name)
    if name == "Players" then return PlayersService end
    return newInstance(name)
  end,
  BindToClose = function() end,
}
_G.players = players

task = {
  spawn = function(fn) end,          -- 백그라운드 루프는 돌리지 않는다
  delay = function(_, fn) end,
  wait = function() end,
}

-- 모델 스텁: 피벗 이동/확대를 기록한다
local Model = {}
Model.__index = Model
function Model:GetScale() return self.scale end
function Model:ScaleTo(factor)
  self.scale = self.scale * factor
  self.scaleCount = (self.scaleCount or 0) + 1
  if self.shiftOnScale then self.pivotY = self.pivotY * factor end  -- 실제 엔진에서 생길 수 있는 y 틀어짐을 흉내
  if self.onScaleTo then self.onScaleTo(self) end
end
function Model:GetPivot() return cframe(self.x, self.pivotY, self.z) end
function Model:PivotTo(cf)
  self.x, self.pivotY, self.z = cf.X, cf.Y, cf.Z
  self.pivotCalls = (self.pivotCalls or 0) + 1
end
function Model:GetChildren() return self.children end
function Model:Destroy() self.destroyed = true end
function Model:GetAttribute(name) return self.attributes and self.attributes[name] end
local function makeModel(x, y, z, scale)
  return setmetatable({ x = x or 0, pivotY = y or 0, z = z or 0, scale = scale or 1,
    children = {}, PrimaryPart = { Name = "Root" }, attributes = {}, Parent = { Name = "Units" } }, Model)
end
_G.makeModel = makeModel
"""

MERGE_TEST = r"""
local Shared = require("Shared")
local Core = require("Core")

local results = {}
local function check(name, pass, detail)
  results[#results + 1] = { name = name, pass = pass and true or false, detail = detail or "" }
end

local function unit(kind, x, z, owner, home)
  local m = makeModel(x, 0, z, 1)
  return { kind = kind, t = Shared.UNITS[kind], model = m, x = x, z = z, y = 0,
    hp = Shared.UNITS[kind].hp, maxHp = Shared.UNITS[kind].hp, owner = owner,
    home = home or { x = x, z = z }, dead = false, star = 1 }
end

math.randomseed(1)
Core.hooks.spawnUnit = function(kind, x, z, home, owner)
  local u = unit(kind, x, z, owner, home)
  table.insert(Core.units, u)
  table.insert(log.spawned, { kind = kind, x = x, z = z })
  return u
end
Core.hooks.banner = function(title, sub, style)
  table.insert(log.banners, { title = title, sub = sub, style = style })
end

local function survivor(group)
  for _, u in ipairs(group) do
    if not u.dead and (u.star or 1) > 1 then return u end
  end
  return nil
end

-- 1) 3기 합성: ★1 3기 → ★2 1기
local owner = { UserId = 7, Name = "테스터" }
local g1 = { unit("uibyeong", 10, 440, owner), unit("uibyeong", 12, 441, owner), unit("uibyeong", 14, 442, owner) }
g1[1].model.shiftOnScale = true   -- ScaleTo 후 y 가 틀어지는 상황 강제
g1[1].model.pivotY = 6
g1[2].model.shiftOnScale = true
g1[2].model.pivotY = 6
g1[3].model.shiftOnScale = true
g1[3].model.pivotY = 6
for _, u in ipairs(g1) do table.insert(Core.units, u) end
_G.__run_scan()
local s1 = survivor(g1)
check("merge.survivor", s1 ~= nil, s1 and tostring(s1.star) or "none")
if s1 then
  check("merge.star2", s1.star == 2, "star=" .. tostring(s1.star))
  check("merge.hp3.3x", math.abs(s1.maxHp - Shared.UNITS.uibyeong.hp * 3.3) < 0.01, "hp=" .. tostring(s1.maxHp))
  check("merge.atk3.3x", math.abs(s1.t.atk - Shared.UNITS.uibyeong.atk * 3.3) < 0.01, "atk=" .. tostring(s1.t.atk))
  check("merge.scaled", s1.model.scale > 1, "scale=" .. tostring(s1.model.scale))
  check("merge.groundPivotKept", math.abs(s1.model.pivotY - 6) < 1e-9, "pivotY=" .. tostring(s1.model.pivotY))
  check("merge.pivotRestored", (s1.model.pivotCalls or 0) >= 1, "pivotCalls=" .. tostring(s1.model.pivotCalls))
end
local dead = 0
for _, u in ipairs(g1) do if u.dead then dead = dead + 1 end end
check("merge.consumes2", dead == 2, "dead=" .. dead)

-- 2) 잭팟: ★2 3기 → ★3 + 15% 1+1 추가 소환
local g2 = { unit("uibyeong", 20, 450, owner), unit("uibyeong", 22, 451, owner), unit("uibyeong", 24, 452, owner) }
for _, u in ipairs(g2) do
  u.star = 2
  u.maxHp = Shared.UNITS.uibyeong.hp * 3.3
  u.hp = u.maxHp
  table.insert(Core.units, u)
end
local before = #log.spawned
local beforeBanners = #log.banners
local oldRandom = math.random
math.random = function() return 0 end   -- 잭팟(15%) 강제 발동
_G.__run_scan()
math.random = oldRandom
local s2 = survivor(g2)
check("merge.star3", s2 ~= nil and s2.star == 3, s2 and ("star=" .. tostring(s2.star)) or "none")
check("merge.jackpotExtraUnit", #log.spawned > before, "spawned=" .. tostring(#log.spawned - before))
check("merge.jackpotBanner", #log.banners > beforeBanners and log.banners[#log.banners].title == "1+1 대성공!",
  #log.banners > beforeBanners and log.banners[#log.banners].title or "none")

-- 3) PalaceCore: 시작 자원 · 어명 배수 · 승급 · 코옵 자리
local pd = Core.getData(owner)
check("core.startMoney", pd.money == Shared.CFG.START_MONEY, "money=" .. tostring(pd.money))
Core.world.edicts.blood = 1
check("core.edictBloodAtk", math.abs(Core.atkBuffMul(nil) - 1.5) < 1e-6, "mul=" .. tostring(Core.atkBuffMul(nil)))
Core.world.edicts.bounty = 1
check("core.edictBountyGold", math.abs(Core.edictMul("gold") - 1.2) < 1e-6, "gold=" .. tostring(Core.edictMul("gold")))
check("core.canRankUpFalse", Core.canRankUp(pd) == false, "rank=" .. tostring(pd.rank))
pd.money = 500; pd.exp = 200
check("core.canRankUpTrue", Core.canRankUp(pd) == true, "")
local post = Core.postFor(owner)
check("core.coopPost", post ~= nil and post.id ~= nil, post and post.id or "nil")

return results
"""

CORE_TEST = r"""
local Core = require("Core")
local Shared = require("Shared")
local res = {}
local function check(n, p, d) res[#res + 1] = { name = n, pass = p and true or false, detail = d or "" } end
check("core.hasHooks", Core.hooks.spawnOrb ~= nil and Core.hooks.applyEdict ~= nil and Core.hooks.banner ~= nil, "")
check("core.postsCount", #Shared.COOP_POSTS == 4, tostring(#Shared.COOP_POSTS))
check("core.edictsCount", #Shared.EDICTS == 5, tostring(#Shared.EDICTS))
check("core.routesCount", #Shared.ROUTES == 4, tostring(#Shared.ROUTES))
check("core.spawnsCount", #Shared.SPAWNS == 4, tostring(#Shared.SPAWNS))
check("core.newEnemies", Shared.ENEMIES.split ~= nil and Shared.ENEMIES.splitmini ~= nil and Shared.ENEMIES.goblin ~= nil, "")
check("core.boltUnit", Shared.UNITS.bolt ~= nil and Shared.UNITS.bolt.bolt == true, "")
check("core.critCfg", Shared.CFG.CRIT_CHANCE == 0.15 and Shared.CFG.CRIT_MULT == 2.5, "")
check("core.orbCfg", Shared.CFG.ORB_CHANCE == 0.12 and Shared.CFG.ORB_PICK == 12, "")
return res
"""


def main():
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute(STUB)

    shared_src = open(os.path.join(ROOT, "ReplicatedStorage/PalaceShared.lua"), encoding="utf-8").read()
    core_src = open(os.path.join(ROOT, "ServerScriptService/PalaceCore.lua"), encoding="utf-8").read()
    merge_src = open(os.path.join(ROOT, "ServerScriptService/07_UnitMerge.server.lua"), encoding="utf-8").read()

    # require 스텁: PalaceShared / PalaceCore 를 돌려준다
    lua.execute("""
    local loaded = {}
    require = function(name)
      if name == "Shared" or name == "PalaceShared" then return loaded.Shared end
      if name == "Core" or name == "PalaceCore" then return loaded.Core end
      error("unexpected require: " .. tostring(name))
    end
    _G.__loaded = loaded
    """)

    try:
        lua.execute("_G.__loaded.Shared = (function()\n" + shared_src + "\nend)()")
    except LuaError as exc:
        print("FAIL Shared does not load:", exc)
        return 1
    try:
        lua.execute("_G.__loaded.Core = (function()\n" + core_src + "\nend)()")
    except LuaError as exc:
        print("FAIL PalaceCore does not load:", exc)
        return 1

    # 07: script/task 스텁 + scan 함수 노출
    merge_body = merge_src.replace(
        'local Shared = require(game:GetService("ReplicatedStorage"):WaitForChild("PalaceShared"))',
        'local Shared = require("Shared")').replace(
        'local Core = require(script.Parent:WaitForChild("PalaceCore"))',
        'local Core = require("Core")')
    merge_body = merge_body.replace("task.spawn(function()",
        "_G.__run_scan = function() local ok, err = pcall(scan); if not ok then _G.__scanErr = err end end\ntask.spawn(function()", 1)
    try:
        lua.execute("_G.__script = { Parent = { WaitForChild = function(_, n) return n end } };\n"
                    "script = _G.__script;\n"
                    "(function()\n" + merge_body + "\nend)();")
    except LuaError as exc:
        print("FAIL 07_UnitMerge does not load:", exc)
        return 1

    extra = lua.execute(CORE_TEST)
    results = lua.execute(MERGE_TEST)

    err = lua.eval("_G.__scanErr")
    if err is not None:
        print("scan error:", err)
    rows = []
    for i in range(1, len(extra) + 1):
        r = extra[i]
        rows.append((r["name"], r["pass"], r["detail"]))
    for i in range(1, len(results) + 1):
        r = results[i]
        rows.append((r["name"], r["pass"], r["detail"]))

    fails = 0
    for name, ok, detail in rows:
        print(("PASS " if ok else "FAIL ") + name + ("  " + str(detail) if detail else ""))
        if not ok:
            fails += 1
    print(f"\n{len(rows) - fails}/{len(rows)} passed")
    return 0 if fails == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
