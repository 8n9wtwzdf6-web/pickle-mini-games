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
  inst.OnServerEvent = { Connect = function() end }
  inst.OnClientEvent = { Connect = function() end }
  inst.MouseButton1Click = { Connect = function() end }
  inst.FireAllClients = function(self, a, b, c) log.lastBanner = { a, b, c } end
  inst.IsA = function() return false end
  return inst
end
Instance.new = function(cls) return newInstance(cls) end

Random = { new = function(seed)
  local state = (tonumber(seed) or 1) % 2147483647
  if state <= 0 then state = state + 2147483646 end
  local rng = {}
  function rng:NextInteger(a, b)
    state = (state * 16807) % 2147483647
    local r = (state - 1) / 2147483646
    return math.floor(a + (b - a + 1) * r)
  end
  function rng:NextNumber(a, b)
    state = (state * 16807) % 2147483647
    local r = (state - 1) / 2147483646
    return r
  end
  return rng
end }
Color3 = {}
Color3.fromRGB = function(r, g, b) return { r = r, g = g, b = b } end
Color3.new = function(r, g, b) return { r = r, g = g, b = b } end
Enum = { Material = { Neon = "Neon", Slate = "Slate", Metal = "Metal", Foil = "Foil", ForceField = "ForceField", SmoothPlastic = "SmoothPlastic" },
  PartType = { Cylinder = "Cylinder", Ball = "Ball", Block = "Block" },
  Font = { GothamBlack = "GothamBlack", GothamBold = "GothamBold", Gotham = "Gotham" },
  ProductPurchaseDecision = { PurchaseGranted = "granted", NotProcessedYet = "not_processed" } }
UDim = { new = function(a, b) return { a = a, b = b } end }
UDim2 = { new = function(a, b, c, d) return { a = a, b = b, c = c, d = d } end }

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
  GetPlayerByUserId = function(_, id)
    for _, pl in ipairs(players) do if pl.UserId == id then return pl end end
    return nil
  end,
  PlayerAdded = { Connect = function() end },
  PlayerRemoving = { Connect = function() end },
}

-- DataStore: 세션 안에서 값을 기억하는 가짜 저장소 (구매 이력 중복 지급 검사용)
local dsData = {}
local function makeStore(name)
  local store = {}
  store.GetAsync = function(_, key) return dsData[name .. "/" .. key] end
  store.SetAsync = function(_, key, value) dsData[name .. "/" .. key] = value; return true end
  store.UpdateAsync = function(_, key, fn) local v = fn(); dsData[name .. "/" .. key] = v; return v end
  return store
end
local DataStoreService = { GetDataStore = function(_, name) return makeStore(name) end }

local RunService = { IsStudio = function() return true end }
workspace = newInstance("Workspace")
local MarketplaceService = {
  UserOwnsGamePassAsync = function() return false end,
  PromptProductPurchase = function() end,
  PromptGamePassPurchase = function() end,
  PromptGamePassPurchaseFinished = { Connect = function() end },
}

game = {
  GetService = function(self, name)
    if name == "Players" then return PlayersService end
    if name == "DataStoreService" then return DataStoreService end
    if name == "RunService" then return RunService end
    if name == "MarketplaceService" then return MarketplaceService end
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

V9_TEST = r"""
local Shared = require("Shared")
local Core = require("Core")

local results = {}
local function check(name, pass, detail)
  results[#results + 1] = { name = name, pass = pass and true or false, detail = detail or "" }
end

check("v9.version", Shared.VERSION == "9.0", Shared.VERSION)

-- 1) 광장 / 전투 모드 · SUBPLACE 훅
check("v9.plazaSpawn", Shared.PLAZA and Shared.PLAZA.spawn.z == 302 and Shared.PLAZA.battleSpawn.z == 445,
  tostring(Shared.PLAZA and Shared.PLAZA.spawn.z))
check("v9.subplaceHook", Shared.PLAZA.SUBPLACE_ID == 0, tostring(Shared.PLAZA.SUBPLACE_ID))
check("v9.modes", #Shared.MODES == 2 and Shared.MODES[1].id == "plaza" and Shared.MODES[2].id == "battle", "")

-- 2) 월드 보스
check("v9.bossCycle", Shared.bossCycleAt(3600 * 5 + 10) == 5, tostring(Shared.bossCycleAt(3600 * 5 + 10)))
local nm1 = Shared.bossName(0)
local nm2 = Shared.bossName(1)
check("v9.bossNames", nm1.ko == "역병 대왕" and nm2.ko == "왜구 함대" and nm1.en == "Plague King", nm1.ko .. "/" .. nm2.ko)
local r1 = Shared.bossReward(1)
local r2 = Shared.bossReward(2)
local r5 = Shared.bossReward(5)
local r30 = Shared.bossReward(30)
check("v9.bossRewardTop", r1.tier == "mythic" and r1.jade == 300 and r1.gear == true, tostring(r1.jade))
check("v9.bossRewardMid", r2.tier == "jade" and r5.tier == "arena" and r30.jade == 60, tostring(r5.jade))
local rank = Shared.bossRank({ { name = "A", dmg = 10 }, { name = "B", dmg = 90, me = true }, { name = "C", dmg = 40 } })
check("v9.bossRank", rank[1].name == "B" and Shared.myPlace(rank) == 1 and rank[3].name == "A", rank[1].name)

-- 3) 환생
check("v9.rebirthMul", math.abs(Shared.rebirthMul(4) - 2.0) < 1e-9, tostring(Shared.rebirthMul(4)))
local owner1 = { UserId = 501, Name = "환생테스터" }
local pd1 = Core.getData(owner1)
pd1.slot5 = false
Core.world.wave = 10
local bad = Core.doRebirth(pd1, 10)
check("v9.rebirthLocked", bad.ok == false and bad.reason == "wave", tostring(bad.reason))
Core.world.wave = 31
pd1.money = 9999
local rb = Core.doRebirth(pd1, 31)
check("v9.rebirthOk", rb.ok == true and rb.rebirths == 1 and math.abs(rb.mul - 1.25) < 1e-9, tostring(rb.mul))
check("v9.rebirthTokens", rb.tokens == 3 and pd1.rebirthTokens == 3, tostring(rb.tokens))
check("v9.rebirthSlot5", rb.unlockedSlot5 == true and pd1.slot5 == true, tostring(pd1.slot5))
check("v9.rebirthReset", pd1.money == Shared.CFG.START_MONEY and Core.world.wave == 0, tostring(pd1.money))
check("v9.rebirthGainMul", Core.gainMul(pd1) >= 1.25, tostring(Core.gainMul(pd1)))

-- 4) 시련의 탑
check("v9.towerReq", Shared.towerReq(1) == 170 and Shared.towerReq(100) > Shared.towerReq(50), tostring(Shared.towerReq(100)))
local pdT = Core.getData({ UserId = 502, Name = "탑테스터" })
local t0 = Core.towerInfo(pdT)
check("v9.towerStart", t0.cleared == 0 and t0.next == 1 and t0.max == 100, tostring(t0.req))
local tf = Core.towerFight(pdT)
check("v9.towerFight", tf.ok == true and ((tf.win == true and pdT.towerFloor == 1) or (tf.win == false and pdT.towerFloor == 0)), tostring(tf.win))
pdT.towerFloor = 99
local tBig = Core.towerInfo(pdT)
check("v9.towerGate", tBig.req > t0.req and tBig.maxed == false, tostring(tBig.req))
pdT.towerFloor = 100
local tMax = Core.towerInfo(pdT)
check("v9.towerMax", tMax.maxed == true and Core.towerFight(pdT).reason == "max", tostring(tMax.cleared))

-- 5) 주간 한정
local wk = Shared.weeklyHero(1735689600)
local wk2 = Shared.weeklyHero(1735689600 + Shared.WEEKLY.WEEK)
check("v9.weeklyRotate", wk.id ~= wk2.id and wk.tier == "mythic", wk.id .. "/" .. wk2.id)
local pdW = Core.getData({ UserId = 503, Name = "한정테스터" })
pdW.jade = 5000
local wInfo = Core.weeklyInfo(pdW)
check("v9.weeklyInfo", wInfo.limit == 40 and wInfo.cost == 80 and wInfo.nextSec > 0, tostring(wInfo.limit))
local wSum = Core.weeklySummon(pdW, 10)
check("v9.weeklySummon", wSum.ok == true and wSum.count == 10 and wSum.cost == 720, tostring(wSum.cost))
local got = false
for _ = 1, 4 do
  local r = Core.weeklySummon(pdW, 10)
  if r.got then got = true end
end
check("v9.weeklyPity", got == true and pdW.limited[wInfo.hero.id] == true, tostring(pdW.weekPity))
check("v9.weeklyLimitedAtk", Core.limitedAtk(pdW) > 0, tostring(Core.limitedAtk(pdW)))

-- 6) 거래소
local market = Core.tradeMarket(20260101)
check("v9.tradeListings", #market == 6 and market[1].kind == "gear" and market[4].kind == "shard", tostring(#market))
local pdM = Core.getData({ UserId = 504, Name = "거래테스터" })
pdM.jade = 3000
local buy = Core.tradeBuy(pdM, market[1], market[1].id)
check("v9.tradeBuy", buy.ok == true and buy.price == market[1].price, tostring(buy.price))
local again = Core.tradeBuy(pdM, market[1], market[1].id)
check("v9.tradeSold", again.ok == false and again.reason == "sold", tostring(again.reason))
Core.grantGear(pdM, "iron_sword", true)
local sell = Core.tradeSell(pdM, "gear", "iron_sword")
check("v9.tradeSell", sell.ok == true and sell.price > 0, tostring(sell.price))
pdM.jade = 0
local poor = Core.tradeBuy(pdM, market[2], market[2].id)
check("v9.tradeNoJade", poor.ok == false and poor.reason == "jade", tostring(poor.reason))

-- 7) 친구 초대
local code = Shared.inviteCode(777)
check("v9.inviteCode", Shared.validInviteCode(code) and code ~= Shared.inviteCode(778), code)
check("v9.inviteBonus", math.abs(Shared.inviteBonus(2) - 1.30) < 1e-9, tostring(Shared.inviteBonus(2)))
local pdI = Core.getData({ UserId = 505, Name = "초대테스터" })
local own = Core.inviteOf(pdI, 505)
local red = Core.redeemInvite(pdI, "INVITE-QWER", own.code)
check("v9.inviteRedeem", red.ok == true and pdI.inviteFriends == 1 and red.jade >= Shared.INVITE.JADE, tostring(red.jade))
local selfRed = Core.redeemInvite(pdI, own.code, own.code)
check("v9.inviteSelf", selfRed.ok == false and selfRed.reason == "self", tostring(selfRed.reason))
local dupRed = Core.redeemInvite(pdI, "INVITE-QWER", own.code)
check("v9.inviteUsed", dupRed.ok == false and dupRed.reason == "used", tostring(dupRed.reason))

-- 8) 기간제 이용권
local pdP = Core.getData({ UserId = 506, Name = "이용권테스터" })
local g1 = Core.passGrant(pdP, "speed", 24, 1000000)
check("v9.pass1d", g1.ok == true and g1.left == 24 * 3600 and g1.expiresAt == 1000000 + 86400, tostring(g1.left))
local g2 = Core.passGrant(pdP, "speed", 24, 1000000)
check("v9.passExtend", g2.left == 48 * 3600, tostring(g2.left))
check("v9.passActive", Core.passActive(pdP, "speed", 1000000 + 3600) == true
  and Core.passActive(pdP, "speed", 1000000 + 60 * 3600) == false, "")
check("v9.passLabel", Core.passLabel(23 * 3600 * 1000 + 1800000, "ko") == "23시간 30분"
  and Core.passLabel(6 * 86400 * 1000 + 23 * 3600 * 1000, "en") == "6d 23h",
  Core.passLabel(23 * 3600 * 1000 + 1800000, "ko"))
Core.syncPassFlags(pdP, 1000000)
check("v9.passFlags", pdP.passFlags.speed == 1, tostring(pdP.passFlags.speed))
local gOld = Core.passGrant(pdP, "nope", 24)
check("v9.passUnknown", gOld.ok == false and gOld.reason == "unknown", tostring(gOld.reason))

-- 9) 위인 레벨 · 1~5차 전직
local pdH = Core.getData({ UserId = 507, Name = "전직테스터" })
Core.heroXpAdd(pdH, "h_yisunsin", 900)
check("v9.heroLevel", Core.heroLevel(pdH, "h_yisunsin") >= 10, tostring(Core.heroLevel(pdH, "h_yisunsin")))
local early = Core.heroAdvance(pdH, "h_yisunsin")
check("v9.heroAdvance", early.ok == true and early.job == 1 and math.abs(early.mul - 1.12) < 1e-9, tostring(early.job))
check("v9.heroJobLabel", Shared.heroJobLabel(1, "ko") == "[1차 장수]" and Shared.heroJobLabel(1, "en") == "[Tier 1 General]",
  Shared.heroJobLabel(1, "ko"))
check("v9.heroMulJob", math.abs(Shared.heroMul("h_yisunsin", false, 1) - (Shared.HERO_BY_ID.h_yisunsin.mul * 1.12)) < 1e-9,
  tostring(Shared.heroMul("h_yisunsin", false, 1)))
Core.heroXpAdd(pdH, "h_yisunsin", 95000)
local chain = {}
for _ = 1, 5 do chain[#chain + 1] = Core.heroAdvance(pdH, "h_yisunsin") end
check("v9.heroJobMax", Core.heroJob(pdH, "h_yisunsin") == 5 and chain[#chain].ok == false, tostring(Core.heroJob(pdH, "h_yisunsin")))
check("v9.heroNext", Shared.heroNextTier(5) == nil and Shared.heroNextTier(0).lv == 10, "")
local pdD = Core.getData({ UserId = 508, Name = "덱경험치" })
pdD.deck = { "h_militia" }
local add = Core.deckXpAdd(pdD, 120)
check("v9.deckXp", add == 1 and Core.heroRec(pdD, "h_militia").xp == 120, tostring(add))

-- 10) 저장본
local snap = Core.buildSave(pdP, {})
check("v9.saveVersion", snap.saveVersion == 9 and snap.passes ~= nil and snap.heroes ~= nil, tostring(snap.saveVersion))
check("v9.saveRebirth", snap.rebirths == (pdP.rebirths or 0) and snap.towerFloor == (pdP.towerFloor or 0), "")
local pdZ = Core.newData()
Core.v9ApplyFrom(pdZ, { rebirths = 3, towerFloor = 12, towerBest = 15, passes = { speed = { expiresAt = 9999999999, hours = 24 } },
  heroes = { h_eulji = { xp = 5000, job = 2 } }, inviteFriends = 2 })
check("v9.applyFields", pdZ.rebirths == 3 and pdZ.towerFloor == 12 and pdZ.inviteFriends == 2, tostring(pdZ.rebirths))
check("v9.applyPass", Core.passActive(pdZ, "speed", 1000) == true, "")
check("v9.applyHero", Core.heroJob(pdZ, "h_eulji") == 2 and Core.heroLevel(pdZ, "h_eulji") > 20, tostring(Core.heroLevel(pdZ, "h_eulji")))

-- 11) 동상 · 라이드 보조
local board = { { name = "가", power = 100 }, { name = "나", power = 900 }, { name = "다", power = 400 } }
table.sort(board, function(a, b) return a.power > b.power end)
check("v9.statueTop", board[1].name == "나", board[1].name)
check("v9.raidHelpers", Core.v9StartRaid ~= nil and Core.v9FinishRaid ~= nil and Core.v9RaidPayload ~= nil
  and Core.setMode ~= nil and Core.buildStatue ~= nil, "")

return results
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

PBR_TEST = r"""
local Shared = require("Shared")
local res = {}
local function check(n, p, d) res[#res + 1] = { name = n, pass = p and true or false, detail = d or "" } end

local PBR = Shared.PBR
check("pbr.table", PBR ~= nil and Shared.V12_VERSION == "12.0", Shared.V12_VERSION)
check("pbr.presets", PBR and PBR.LIGHTING.dusk ~= nil and PBR.LIGHTING.day ~= nil and PBR.LIGHTING.night ~= nil,
  PBR and tostring(PBR.DEFAULT_PRESET) or "nil")
check("pbr.defaultDusk", PBR and PBR.DEFAULT_PRESET == "dusk", PBR and PBR.DEFAULT_PRESET or "nil")
local d = PBR and PBR.preset("dusk") or nil
check("pbr.duskClock", d ~= nil and d.clockTime > 17 and d.clockTime < 20, d and d.clockTime or "nil")
check("pbr.duskWarm", d ~= nil and d.outdoor[1] > d.outdoor[2] and d.outdoor[2] > d.outdoor[3],
  d and table.concat(d.outdoor, ",") or "nil")
check("pbr.atmosphere", PBR and PBR.ATMOSPHERE.density > 0.2 and PBR.ATMOSPHERE.haze > 0.5, PBR and PBR.ATMOSPHERE.density or "nil")
check("pbr.torch", PBR and PBR.TORCH.brightness > 1 and PBR.TORCH.range >= 20, PBR and PBR.TORCH.range or "nil")
check("pbr.torchNames", PBR and PBR.isTorch("Lantern_A") and PBR.isTorch("화로_1") and not PBR.isTorch("Gate"),
  PBR and tostring(PBR.isTorch("Lantern_A")) or "nil")
check("pbr.presetFallback", PBR and PBR.preset("nope").name == "dusk", PBR and PBR.preset("nope").name or "nil")
check("pbr.surfaceHint", PBR and #PBR.SURFACE_HINT == 4, PBR and #PBR.SURFACE_HINT or "nil")
check("pbr.bloom", PBR and PBR.BLOOM.intensity > 0 and PBR.BLOOM.threshold < 1, PBR and PBR.BLOOM.threshold or "nil")
return res
"""

I18N_TEST = r"""
local Shared = require("Shared")
local res = {}
local function check(n, p, d) res[#res + 1] = { name = n, pass = p and true or false, detail = d or "" } end

-- 1) HUD 문구 KO / EN
check("i18n.enWave", Shared.T("en", "hud.wave", 3, 7) == "Wave 3 · Foes 7", Shared.T("en", "hud.wave", 3, 7))
check("i18n.koWave", Shared.T("ko", "hud.wave", 3, 7) == "웨이브 3 · 적 7", Shared.T("ko", "hud.wave", 3, 7))
check("i18n.enThrone", Shared.T("en", "hud.throne") == "Throne", Shared.T("en", "hud.throne"))
check("i18n.enJade", Shared.T("en", "hud.jade", 50) == "Jade 50", Shared.T("en", "hud.jade", 50))
check("i18n.fallback", Shared.T("en", "no.such.key") == "no.such.key", "fallback")
check("i18n.stringArgs", Shared.T("en", "hud.wave", "3", "7") == "Wave 3 · Foes 7", Shared.T("en", "hud.wave", "3", "7"))
check("i18n.floatArgs", Shared.T("ko", "hud.sec", 3.0) == "3초", Shared.T("ko", "hud.sec", 3.0))

local missing = {}
for k in pairs(Shared.I18N.ko) do if Shared.I18N.en[k] == nil then missing[#missing + 1] = k end end
for k in pairs(Shared.I18N.en) do if Shared.I18N.ko[k] == nil then missing[#missing + 1] = k end end
check("i18n.keyParity", #missing == 0, table.concat(missing, ","))

-- 2) 이름 (신분·구역·건물·유닛·스킬)
check("i18n.rankEn", Shared.rankName(0, "en") == "Slave" and Shared.rankName(4, "en") == "King",
  Shared.rankName(0, "en") .. "/" .. Shared.rankName(4, "en"))
check("i18n.rankKo", Shared.rankName(2, "ko") == "무관", Shared.rankName(2, "ko"))
check("i18n.zoneEn", Shared.zoneName("gate", "en") == "Gate · Gwanghwamun", Shared.zoneName("gate", "en"))
check("i18n.buildingEn", Shared.buildingName("jumak", "en") == "Tavern", Shared.buildingName("jumak", "en"))
check("i18n.buildingDescEn", #Shared.buildingDesc("smith", "en") > 4, Shared.buildingDesc("smith", "en"))
check("i18n.unitEn", Shared.unitName("geumwi", "en") == "Royal Guard", Shared.unitName("geumwi", "en"))
check("i18n.enemyEn", Shared.enemyName("boss", "en") == "Wraith Captain", Shared.enemyName("boss", "en"))
check("i18n.skillEn", Shared.skillName(0, "en") == "Grinding Gather", Shared.skillName(0, "en"))
check("i18n.skillKo", Shared.skillName(0, "ko") == "억척 채집", Shared.skillName(0, "ko"))
check("i18n.costTextEn", Shared.costText({ money = 60, wood = 8, stone = 0 }, "en") == "60 Gold · Wood 8",
  Shared.costText({ money = 60, wood = 8, stone = 0 }, "en"))
check("i18n.costTextKo", Shared.costText({ money = 60, wood = 8, stone = 0 }, "ko") == "60냥 · 목재 8",
  Shared.costText({ money = 60, wood = 8, stone = 0 }, "ko"))

-- 3) 서버가 보낸 한국어 문장 → 영어 (알림·배너)
check("i18n.trJackpot", Shared.tr("en", "1+1 대성공!") == "1+1 JACKPOT!", Shared.tr("en", "1+1 대성공!"))
check("i18n.trWave", Shared.tr("en", "웨이브 5") == "Wave 5", Shared.tr("en", "웨이브 5"))
check("i18n.trRift", Shared.tr("en", "역병 균열 개방!") == "Plague Rift Opened!", Shared.tr("en", "역병 균열 개방!"))
check("i18n.trLeftover", not Shared.tr("en", "역병 균열 개방!"):find("[가-힣]"), Shared.tr("en", "역병 균열 개방!"))
check("i18n.trKoNoop", Shared.tr("ko", "1+1 대성공!") == "1+1 대성공!", Shared.tr("ko", "1+1 대성공!"))
check("i18n.trNotice", Shared.tr("en", " 건설 완료 (Gate 3번 터)"):find("built") ~= nil,
  Shared.tr("en", " 건설 완료 (Gate 3번 터)"))
check("i18n.langDetect", Shared.langFromLocale("ko-kr") == "ko" and Shared.langFromLocale("en-us") == "en"
  and Shared.langFromLocale(nil) == "en", Shared.langFromLocale("ko-kr"))

-- 4) 수익화 카탈로그 (id = 0 자리표시자 · 한 곳만 고치면 된다)
check("monetize.passCatalog", Shared.GAMEPASSES.DoubleSpeed.id == 0 and Shared.GAMEPASSES.VIPRoyal.id == 0
  and Shared.GAMEPASSES.LuckySummon.id == 0, "")
check("monetize.productCatalog", Shared.DEV_PRODUCTS.Jade100.jade == 100 and Shared.DEV_PRODUCTS.Jade500.jade == 550,
  tostring(Shared.DEV_PRODUCTS.Jade100.id))
check("monetize.startJade", Shared.CFG.START_JADE == 50, tostring(Shared.CFG.START_JADE))
check("monetize.jadeCost", Shared.gachaCost(1) == 50 and Shared.gachaCost(5) == 225, "")
check("monetize.pityLimit", Shared.gachaPityLimit(false) == 40 and Shared.gachaPityLimit(true) == 30, "")

-- 5) 소환 확률 · 천장
check("gacha.common", Shared.gachaTier(0.99, 0, 40) == "common", Shared.gachaTier(0.99, 0, 40))
check("gacha.legendary", Shared.gachaTier(0.01, 0, 40) == "legendary", Shared.gachaTier(0.01, 0, 40))
check("gacha.epic", Shared.gachaTier(0.10, 0, 40) == "epic", Shared.gachaTier(0.10, 0, 40))
check("gacha.rare", Shared.gachaTier(0.30, 0, 40) == "rare", Shared.gachaTier(0.30, 0, 40))
check("gacha.pity", Shared.gachaTier(0.99, 39, 40) == "legendary", Shared.gachaTier(0.99, 39, 40))
check("gacha.luckyRate", Shared.gachaTier(0.04, 0, 30, true) == "legendary" and Shared.gachaTier(0.04, 0, 40) == "epic",
  Shared.gachaTier(0.04, 0, 30, true) .. "/" .. Shared.gachaTier(0.04, 0, 40))
check("gacha.poolAll", #Shared.gachaPoolOf("common") > 0 and #Shared.gachaPoolOf("rare") > 0
  and #Shared.gachaPoolOf("epic") > 0 and #Shared.gachaPoolOf("legendary") > 0, "")
local badTier = 0
for _, item in ipairs(Shared.GACHA.POOL) do
  if not Shared.GACHA.TIERS[item.tier] or not item.ko or not item.en then badTier = badTier + 1 end
end
check("gacha.poolLocalized", badTier == 0, tostring(badTier))
check("gacha.rewardLookup", Shared.gachaReward("royal3") ~= nil and Shared.gachaReward("nope") == nil, "")

return res
"""

MONETIZE_TEST = r"""
local Shared = require("Shared")
local Core = require("Core")
local res = {}
local function check(n, p, d) res[#res + 1] = { name = n, pass = p and true or false, detail = d or "" } end

local player = { UserId = 4242, Name = "테스터", Parent = true }
player.CharacterAdded = { Connect = function() end }
table.insert(players, player)
local pd = Core.getData(player)

-- 원격으로 나간 payload 를 기록
local sent = {}
local MON = Core.getRemote(Shared.REMOTES.MONETIZE)
MON.FireClient = function(_, _, payload) table.insert(sent, payload) end
local notices = {}
Core.notify = function(_, text, kind) table.insert(notices, tostring(text)) end

local M = Core.monetize
check("monetize.hooksExposed", M ~= nil and M.grantProduct ~= nil and M.processReceipt ~= nil, "")

-- 1) 새 플레이어는 옥패 50개로 시작한다
check("monetize.startJade", pd.jade == Shared.CFG.START_JADE, tostring(pd.jade))

-- 2) 옥패 상품 지급
M.grantProduct(player, "Jade100")
check("monetize.jadeProduct", pd.jade == Shared.CFG.START_JADE + 100, tostring(pd.jade))
M.grantProduct(player, "Jade500")
check("monetize.jadeProduct2", pd.jade == Shared.CFG.START_JADE + 100 + 550, tostring(pd.jade))

-- 3) 어좌 복원 상품
Core.world.throneMax = 1000
Core.world.throneHp = 100
M.grantProduct(player, "ThroneRevive")
check("monetize.throneRevive", Core.world.throneMax == 1150 and Core.world.throneHp > 500,
  Core.world.throneMax .. "/" .. math.floor(Core.world.throneHp))

-- 4) ProcessReceipt — 지급 · 중복 영수증 무시
Shared.DEV_PRODUCTS.Jade100.id = 9001
pd.jade = 0
local first = M.processReceipt({ PurchaseId = "rcpt-1", PlayerId = 4242, ProductId = 9001 })
local afterFirst = pd.jade
local second = M.processReceipt({ PurchaseId = "rcpt-1", PlayerId = 4242, ProductId = 9001 })
check("monetize.receiptGranted", first == Enum.ProductPurchaseDecision.PurchaseGranted, tostring(first))
check("monetize.receiptGrant", afterFirst == 100, tostring(afterFirst))
check("monetize.receiptIdempotent", second == Enum.ProductPurchaseDecision.PurchaseGranted and pd.jade == afterFirst,
  tostring(second) .. " jade=" .. tostring(pd.jade))
local unknown = M.processReceipt({ PurchaseId = "rcpt-2", PlayerId = 4242, ProductId = 424242 })
check("monetize.receiptUnknown", unknown == Enum.ProductPurchaseDecision.NotProcessedYet, tostring(unknown))
Shared.DEV_PRODUCTS.Jade100.id = 0

-- 5) V9: 영구 게임패스 → 7일 기간제 이용권 (왕실 후원 +25%)
local beforeGain = Core.gainMul(pd)
M.unlockPass(player, "VIPRoyal")
check("monetize.passRoyal", Core.passActive(pd, "royal") and Core.passLeft(pd, "royal") > 160 * 3600,
  tostring(Core.passLeft(pd, "royal")))
check("monetize.passGain", math.abs(Core.gainMul(pd) - beforeGain * 1.25) < 1e-6, tostring(Core.gainMul(pd)))
local leftOnce = Core.passLeft(pd, "royal")
M.unlockPass(player, "VIPRoyal")
check("monetize.passRenew", Core.passLeft(pd, "royal") > leftOnce + 160 * 3600,
  tostring(Core.passLeft(pd, "royal")))

-- 6) 소환 1회 — 옥패 차감 · 결과 1개 · 천장 +1
pd.jade = 200
pd.gachaPity = 0
sent = {}
math.random = function(a, b) if a and b then return a end return 0.99 end   -- 일반 등급
M.doGacha(player, 1)
local payload = sent[#sent]
check("gacha.payload", payload ~= nil and payload.kind == "gacha" and #payload.results == 1,
  payload and tostring(#payload.results) or "none")
check("gacha.spendsJade", pd.jade == 150 and payload.jade == 150, tostring(pd.jade))
check("gacha.pityUp", payload.pity == 1 and pd.gachaPity == 1, tostring(pd.gachaPity))
check("gacha.tierCommon", payload.results[1].tier == "common", payload.results[1].tier)

-- 7) 5회 소환 — 결과 5개 · 옥패 225 차감
pd.jade = 500
pd.gachaPity = 0
sent = {}
M.doGacha(player, 5)
check("gacha.fiveResults", #sent[#sent].results == 5, tostring(#sent[#sent].results))
check("gacha.fiveCost", pd.jade == 275, tostring(pd.jade))

-- 8) 천장 — 39회 쌓이면 다음은 전설 확정 (황금 변이 포함)
pd.jade = 60
pd.gachaPity = Shared.GACHA.PITY - 1
pd.gachaPower = 0
sent = {}
math.random = function(a, b) if a and b then return a end return 0.02 end   -- 전설 + 황금 변이
M.doGacha(player, 1)
local legend = sent[#sent]
check("gacha.pityLegendary", legend.results[1].tier == "legendary", legend.results[1].tier)
check("gacha.goldenVariant", legend.results[1].golden == true, tostring(legend.results[1].golden))
check("gacha.pityReset", pd.gachaPity == 0 and pd.gachaPower == 1, pd.gachaPity .. "/" .. pd.gachaPower)
check("gacha.legendaryCost", pd.jade == 10, tostring(pd.jade))   -- 옥패 60 - 50 = 10

-- 9) 옥패 부족
pd.jade = 10
sent = {}
M.doGacha(player, 1)
check("gacha.notEnough", #sent[#sent].results == 0 and pd.jade == 10, tostring(pd.jade))

-- 10) 상점 payload (이름·설명·보유·테스트 모드)
local shop = M.shopPayload(player)
check("shop.payloadLists", #shop.products == 4 and #shop.passes == 5, tostring(#shop.products) .. "/" .. tostring(#shop.passes))
check("shop.studioFlag", shop.studio == true, tostring(shop.studio))
local royalRow = nil
for _, row in ipairs(shop.passes) do if row.key == "royal" then royalRow = row end end
check("shop.passOwned", royalRow ~= nil and royalRow.owned == true and royalRow.leftText ~= nil,
  royalRow and tostring(royalRow.key) or "none")
check("shop.passTiers", royalRow ~= nil and #royalRow.tiers == 2 and royalRow.tiers[1].hours == 24
  and royalRow.tiers[2].hours == 168, royalRow and tostring(#royalRow.tiers) or "none")
check("shop.localized", shop.products[1].nameEn == "100 Jade" and shop.products[1].name == "옥패 100",
  shop.products[1].name .. "/" .. shop.products[1].nameEn)

return res
"""


PROGRESS_TEST = r"""
local Shared = require("Shared")
local Core = require("Core")
local res = {}
local function check(n, p, d) res[#res + 1] = { name = n, pass = p and true or false, detail = d or "" } end

-- 1) V5 공용 표 (사파리판과 같은 수치)
check("v5.version", Shared.VERSION == "9.0", tostring(Shared.VERSION))
check("v5.heroes", #Shared.HEROES >= 12, tostring(#Shared.HEROES))
check("v5.heroPool", #Shared.heroPoolOf("legendary") >= 3 and #Shared.heroPoolOf("common") >= 3, "")
check("v5.heroMul", math.abs(Shared.heroMul("h_dragon", false) - 1.75) < 1e-6
  and math.abs(Shared.heroMul("h_dragon", true) - 2.8) < 1e-6, tostring(Shared.heroMul("h_dragon", true)))
check("v5.slots", Shared.DECK_SLOTS == 4, tostring(Shared.DECK_SLOTS))
check("v5.speedPass", Shared.GAMEPASSES.GameSpeed2x ~= nil and Shared.GAMEPASSES.GameSpeed2x.id == 0, "")
check("v5.speedMul", Shared.speedMul({ GameSpeed2x = true }) == 2 and Shared.speedMul({}) == 1, "")
check("v5.stages", #Shared.STAGE_ORDER == 4 and Shared.stageMul("nightmare", "hp") == 2.4
  and Shared.stageMul("normal", "gold") == 1, "")
check("v5.missions", #Shared.MISSIONS == 3 and Shared.MISSION_BY_ID.kill20.goal == 20, "")

-- 2) 코드: 순수 함수 · 중복 방지 · 대소문자/공백 무시
local used = {}
local r1 = Shared.redeemCode(used, " welcome ")
check("v5.codeOk", r1.ok and r1.jade == 100 and r1.gold == 500 and used.WELCOME == true, tostring(r1.jade))
local r2 = Shared.redeemCode(used, "WELCOME")
check("v5.codeDup", (not r2.ok) and r2.reason == "used", tostring(r2.reason))
check("v5.codeInvalid", Shared.redeemCode(used, "NOPE").reason == "invalid", "")
check("v5.codeEmpty", Shared.redeemCode(used, "  ").reason == "empty", "")

-- 3) 09_Progression: 덱 · 코드 지급 · 임무 · 스테이지 · 배속
local P = Core.progression
check("v5.progressionExposed", P ~= nil and P.equip ~= nil and P.redeem ~= nil and P.payload ~= nil, "")
local player = { UserId = 777, Name = "V5" }
table.insert(players, player)
local pd = Core.getData(player)

pd.cards = { h_militia = { n = 1, g = false }, h_spear = { n = 2, g = true } }
pd.deck = {}
check("v5.equip", P.equip(pd, "h_militia") == true and pd.deck[1] == "h_militia", "")
check("v5.equipDup", P.equip(pd, "h_militia") == false, "")
check("v5.equipLocked", P.equip(pd, "h_dragon") == false, "")
check("v5.equipFill", P.equip(pd, "h_spear") == true and #pd.deck == 2, tostring(#pd.deck))
check("v5.unequip", P.unequip(pd, "h_spear") == true and #pd.deck == 1, "")
local p2 = { UserId = 778, Name = "V5b" }
local pd2 = Core.getData(p2)
check("v5.equipLockedNew", P.equip(pd2, "h_militia") == false and #(pd2.deck or {}) == 0, "")

pd.usedCodes = {}
pd.jade = 10; pd.money = 100
local cr = P.redeem(pd, "palace2026")
check("v5.redeemGrant", cr.ok and pd.jade == 210 and pd.money == 1100, tostring(pd.jade) .. "/" .. tostring(pd.money))
local cr2 = P.redeem(pd, "PALACE2026")
check("v5.redeemDup", (not cr2.ok) and cr2.reason == "used" and pd.jade == 210, tostring(cr2.reason))

Core.progress.bump("kill20", 20)
local m = P.todayProg(pd)
check("v5.missionProgress", (m.prog.kill20 or 0) >= 20, tostring(m.prog.kill20))
pd.jade = 0
local mc = P.claimMission(pd, "kill20")
check("v5.missionClaim", mc.ok and pd.jade == 60, tostring(pd.jade))
local mc2 = P.claimMission(pd, "kill20")
check("v5.missionOnce", (not mc2.ok) and mc2.reason == "claimed", tostring(mc2.reason))
check("v5.missionUnmet", P.claimMission(pd, "merge1").reason == "unmet", "")

check("v5.setStage", P.setStage(pd, "nightmare") == true and Core.world.stage == "nightmare" and pd.stage == "nightmare", "")
check("v5.setStageBad", P.setStage(pd, "nope") == false, "")
check("v5.speedOn", P.setSpeed(pd, true) == true and Core.world.speed == 2, tostring(Core.world.speed))
check("v5.speedOff", P.setSpeed(pd, false) == true and Core.world.speed == 1, tostring(Core.world.speed))

-- 4) 덱 소환: 카드 배율(황금 포함)이 실제 유닛에 적용되고 공용 표는 오염되지 않는다
local spawned = {}
Core.hooks.spawnUnit = function(kind, x, z, home, owner)
  local u = { kind = kind, x = x, z = z, hp = 90, maxHp = 90,
    t = { atk = 10, rng = 4, spd = 9, cd = 1 }, dead = false, home = home }
  table.insert(spawned, u)
  return u
end
pd.deck = { "h_militia", "h_spear" }
local n = P.spawnDeck(player)
check("v5.spawnDeck", n == 2 and #spawned == 2, tostring(n))
check("v5.spawnDeckMul", math.abs(spawned[1].maxHp - 90 * 1.10) < 0.01 and math.abs(spawned[1].t.atk - 11.0) < 0.01,
  tostring(spawned[1].maxHp) .. "/" .. tostring(spawned[1].t.atk))
check("v5.spawnDeckGolden", math.abs(spawned[2].maxHp - 90 * 1.22 * 1.6) <= 1, tostring(spawned[2].maxHp))
check("v5.sharedUnitsSafe", Shared.UNITS.uibyeong.atk == 11, tostring(Shared.UNITS.uibyeong.atk))

-- 5) 소환이 영구 카드를 지급하고 빈 덱 칸에 자동 장착한다
local M = Core.monetize
pd.cards = {}
pd.deck = {}
pd.jade = 500
local oldRandom = math.random
math.random = function(a, b) if a and b then return a end return 0.99 end   -- 일반 등급
M.rollSummons(player, pd, 1)
math.random = oldRandom
local count = 0
for _ in pairs(pd.cards) do count = count + 1 end
check("v5.gachaCard", count == 1 and #pd.deck == 1, tostring(count) .. "/" .. tostring(#pd.deck))

-- 6) payload 는 덱 · 카드 · 임무 · 스테이지를 모두 담는다
pd.deck = { "h_militia" }
local pay = P.payload(pd)
check("v5.payload", pay.kind == "progress" and #pay.deck == 1 and #pay.cards >= 1
  and pay.stage == "nightmare" and pay.missions.prog.kill20 >= 20, pay.stage)

return res
"""

V6_TEST = r"""
local Shared = require("Shared")
local Core = require("Core")
local res = {}
local function check(n, p, d) res[#res + 1] = { name = n, pass = p and true or false, detail = d or "" } end

-- 1) 장비 표 (사파리판과 같은 15종 · 4칸 · 5등급)
check("v6.version", Shared.VERSION == "9.0", tostring(Shared.VERSION))
check("v6.gearCount", #Shared.GEAR == 18, tostring(#Shared.GEAR))
check("v6.gearSlots", #Shared.GEAR_SLOTS == 4 and Shared.GEAR_SLOTS[1] == "weapon" and Shared.GEAR_SLOTS[4] == "aura",
  table.concat(Shared.GEAR_SLOTS, ","))
local slots, rarities = {}, {}
for _, it in ipairs(Shared.GEAR) do
  slots[it.slot] = true
  rarities[it.rarity] = true
end
local slotN, rarN = 0, 0
for _ in pairs(slots) do slotN = slotN + 1 end
for _ in pairs(rarities) do rarN = rarN + 1 end
check("v6.gearCoverage", slotN == 4 and rarN == 5, slotN .. "/" .. rarN)
check("v6.gearBilingual", Shared.GEAR_BY_ID.dragon_flame_sword.ko == "용염검"
  and Shared.GEAR_BY_ID.dragon_flame_sword.en == "Dragon Flame Sword", "")
check("v6.starterGear", #Shared.STARTER_GEAR == 2 and Shared.GEAR_BY_ID[Shared.STARTER_GEAR[1]] ~= nil, "")

-- 2) 능력치 합산 · 배율
local totals = Shared.gearStatTotals({ weapon = "dragon_flame_sword", hat = "gwangmu_crown" })
check("v6.gearTotals", totals.atk == 85 and totals.rng == 45, totals.atk .. "/" .. totals.rng)
check("v6.gearMul", math.abs(Shared.gearMul({ weapon = "dragon_flame_sword" }, "atk") - 1.85) < 1e-6,
  tostring(Shared.gearMul({ weapon = "dragon_flame_sword" }, "atk")))
check("v6.gearBest", Shared.gearBest({ iron_sword = true, dragon_flame_sword = true }, "weapon").id == "dragon_flame_sword", "")
check("v6.gearPool", #Shared.gearPoolOf("mythic") == 4 and #Shared.gearPoolOf("common") == 2,
  tostring(#Shared.gearPoolOf("mythic")))
check("v6.gearSlotPool", #Shared.gearSlotPool("weapon") == 5, tostring(#Shared.gearSlotPool("weapon")))

-- 3) 지급 · 장착 · 최적 장착 · 해제
local player = { UserId = 9001, Name = "V6" }
table.insert(players, player)
local pd = Core.getData(player)
local g = Core.gearOf(pd)
check("v6.gearStartEmpty", next(g.owned) == nil, "")
local r1 = Core.grantGear(pd, "iron_sword")
check("v6.grantGear", r1 and not r1.dup and g.owned.iron_sword and g.equipped.weapon == "iron_sword", "")
local r2 = Core.grantGear(pd, "iron_sword")
check("v6.grantDupCommon", r2 and r2.dup and r2.jade == 0, tostring(r2 and r2.jade))
local jadeBefore = pd.jade
Core.grantGear(pd, "dragon_flame_sword")
local r3 = Core.grantGear(pd, "dragon_flame_sword")
check("v6.grantDupMythic", r3 and r3.dup and pd.jade == jadeBefore + 60, tostring(pd.jade - jadeBefore))
check("v6.equipLocked", Core.equipGear(pd, "jade_dragon_aura") == false, "")
Core.grantGear(pd, "gwangmu_crown")
Core.grantGear(pd, "jade_dragon_aura")
check("v6.equipGear", Core.equipGear(pd, "gwangmu_crown") == true and g.equipped.hat == "gwangmu_crown", "")
local changed = Core.equipBestGear(pd)
check("v6.equipBest", changed >= 1 and g.equipped.area == nil and g.equipped.aura == "jade_dragon_aura"
  and g.equipped.weapon == "dragon_flame_sword", tostring(changed))
local totals2 = Core.gearTotals(player)
check("v6.coreTotals", totals2.atk == 85 and totals2.rng == 45 and totals2.spd == 30,
  totals2.atk .. "/" .. totals2.rng .. "/" .. totals2.spd)
-- 장비가 실제 공격력 배율에 들어간다 (대장간·어명 없음)
check("v6.coreAtkMul", math.abs(Core.atkBuffMul(player) - 1.85) < 1e-6, tostring(Core.atkBuffMul(player)))
check("v6.gearCrit", math.abs(Core.gearCrit(player) - 0.10) < 1e-6, tostring(Core.gearCrit(player)))
check("v6.unequipGear", Core.unequipGear(pd, "weapon") == true and g.equipped.weapon == nil, "")
check("v6.unequipAll", Core.unequipAllGear(pd) >= 1 and next(g.equipped) == nil, "")

-- 4) 위인 5인 · 전용 스킬
check("v6.heroes20", #Shared.HEROES == 20, tostring(#Shared.HEROES))
check("v6.greatFigures", #Shared.GREAT_FIGURES == 5, tostring(#Shared.GREAT_FIGURES))
local sk = Shared.heroSkillOf("h_yisunsin")
check("v6.skillCrane", sk and sk.id == "crane" and sk.cd == 14 and sk.ko == "학익진 포격" and sk.en == "Crane Wing Bombardment",
  sk and sk.en or "nil")
check("v6.skillKo", Shared.heroSkillName("h_eulji", "ko") == "살수 수공", Shared.heroSkillName("h_eulji", "ko"))
check("v6.skillDesc", #Shared.heroSkillDesc("h_heojun", "en") > 4, Shared.heroSkillDesc("h_heojun", "en"))
local allSkills = true
for _, h in ipairs(Shared.GREAT_FIGURES) do
  if not Shared.heroSkillOf(h.id) then allSkills = false end
end
check("v6.allGreatFiguresHaveSkills", allSkills, "")

-- 5) 09_Progression: GEAR2026 코드 · payload · 덱 소환 스킬
local P = Core.progression
pd.usedCodes = {}
local cr = P.redeem(pd, "gear2026")
check("v6.codeGear", cr.ok and #cr.gear == 3 and g.owned.jade_bow and g.owned.crimson_cape, tostring(#(cr.gear or {})))
local cr2 = P.redeem(pd, "GEAR2026")
check("v6.codeGearOnce", (not cr2.ok) and cr2.reason == "used", tostring(cr2.reason))

pd.cards = { h_militia = { n = 1, g = false }, h_yisunsin = { n = 1, g = true } }
pd.deck = { "h_militia", "h_yisunsin" }
local pay = P.payload(pd)
check("v6.payloadGear", pay.gear ~= nil and pay.gear.count >= 5 and pay.gear.total == 18, tostring(pay.gear and pay.gear.count))
local foundSkill = false
for _, c in ipairs(pay.cards) do
  if c.id == "h_yisunsin" then foundSkill = c.skill == "crane" and c.skillKo == "학익진 포격" and c.skillCd == 14 end
end
check("v6.payloadSkill", foundSkill, "")

local spawned = {}
Core.hooks.spawnUnit = function(kind, x, z, home, owner)
  local u = { kind = kind, x = x, z = z, hp = 90, maxHp = 90, t = { atk = 10, rng = 4, spd = 9, cd = 1 }, dead = false, home = home }
  table.insert(spawned, u)
  return u
end
P.spawnDeck(player)
local withSkill = 0
for _, u in ipairs(spawned) do
  if u.skill then withSkill = withSkill + 1 end
end
check("v6.spawnDeckSkill", withSkill == 1 and spawned[#spawned].heroId == "h_yisunsin", tostring(withSkill))

return res
"""

V7_TEST = r"""
local Shared = require("Shared")
local Core = require("Core")
local res = {}
local function check(n, p, d) res[#res + 1] = { name = n, pass = p and true or false, detail = d or "" } end

-- 1) 버전 · 결투장 등급 5단계
check("v7.version", Shared.VERSION == "9.0", tostring(Shared.VERSION))
check("v7.tiers", #Shared.ARENA_TIERS == 5 and Shared.ARENA_TIERS[1].ko == "훈련병"
  and Shared.ARENA_TIERS[5].ko == "어사대장" and Shared.ARENA_TIERS[5].en == "Inspector Marshal", tostring(#Shared.ARENA_TIERS))
check("v7.tierIndex", Shared.arenaTierIndex(0) == 0 and Shared.arenaTierIndex(249) == 0
  and Shared.arenaTierIndex(250) == 1 and Shared.arenaTierIndex(700) == 2
  and Shared.arenaTierIndex(1500) == 3 and Shared.arenaTierIndex(3000) == 4, "")
check("v7.tierName", Shared.arenaTierName(260, "ko") == "수문장" and Shared.arenaTierName(260, "en") == "Gatekeeper", "")
local nt, left = Shared.arenaNextTier(240)
check("v7.nextTier", nt and nt.id == "gatekeeper" and left == 10, tostring(left))
local ntMax, leftMax = Shared.arenaNextTier(3200)
check("v7.nextTierMax", ntMax == nil and leftMax == 0, "")

-- 2) 전투력 = 덱 4칸 + 장비 4칸 + 신분
check("v7.powerEmpty", Shared.arenaPower({}, nil, {}, 0) == 100, tostring(Shared.arenaPower({}, nil, {}, 0)))
check("v7.powerStarter", Shared.arenaPower({ "h_militia" }, nil, { weapon = "iron_sword", hat = "bamboo_hat" }, 0) == 192,
  tostring(Shared.arenaPower({ "h_militia" }, nil, { weapon = "iron_sword", hat = "bamboo_hat" }, 0)))
check("v7.powerGolden", Shared.arenaPower({ { id = "h_dragon", g = true } }, nil, {}, 0) == 212,
  tostring(Shared.arenaPower({ { id = "h_dragon", g = true } }, nil, {}, 0)))
check("v7.powerRank", Shared.arenaPower({ "h_militia" }, nil, {}, 4) == 100 + 44 + 160, "")
check("v7.powerCards", Shared.arenaPower({ "h_militia" }, { h_militia = { g = true } }, {}, 0) == 170,
  tostring(Shared.arenaPower({ "h_militia" }, { h_militia = { g = true } }, {}, 0)))
local rp = {}
for _, r in ipairs(Shared.ARENA_RIVALS) do rp[#rp + 1] = Shared.arenaRivalPower(r) end
local ascending = true
for i = 2, #rp do if rp[i] <= rp[i - 1] then ascending = false end end
check("v7.rivals", #Shared.ARENA_RIVALS == 6 and rp[1] == 188 and rp[6] == 1253 and ascending,
  table.concat(rp, "/"))

-- 3) 전적 · 등급 변화
local rec = { points = 240, wins = 2, losses = 1 }
local ch = Shared.arenaApplyRecord(rec, true, { points = 30 })
check("v7.applyWin", rec.points == 270 and rec.wins == 3 and ch.tierBefore == 0 and ch.tierAfter == 1 and ch.up == true,
  rec.points .. "/" .. ch.tierAfter)
local rec2 = { points = 5, wins = 0, losses = 0 }
local ch2 = Shared.arenaApplyRecord(rec2, false, { points = -10 })
check("v7.applyLossFloor", rec2.points == 0 and rec2.losses == 1 and ch2.up == false, tostring(rec2.points))

-- 4) 보상 범위
local w0, w9 = Shared.arenaRewards(true, 0), Shared.arenaRewards(true, 0.999)
check("v7.rewardWin", w0.points == 25 and w0.jade == 30 and w0.gold == 300, w0.points .. "/" .. w0.jade .. "/" .. w0.gold)
check("v7.rewardWinMax", w9.points == 35 and w9.jade == 80 and w9.gold == 800, w9.points .. "/" .. w9.jade .. "/" .. w9.gold)
local lr = Shared.arenaRewards(false, 0.5)
check("v7.rewardLoss", lr.points == -10 and lr.jade == 0 and lr.gold >= 60 and lr.gold <= 120, lr.gold)

-- 5) 대결 시뮬레이션: 결정론 · 스킬 발동 · 체력 0
local function side(deck, gear, rank) return Shared.arenaSide(deck, nil, gear, rank or 0, "s") end
local weak = side({ "h_militia" }, {}, 0)
local strong = side(Shared.ARENA_RIVALS[6].deck, Shared.ARENA_RIVALS[6].gear, 4)
local d1 = Shared.arenaDuel(weak, strong, 3)
local weak2, strong2 = side({ "h_militia" }, {}, 0), side(Shared.ARENA_RIVALS[6].deck, Shared.ARENA_RIVALS[6].gear, 4)
local d2 = Shared.arenaDuel(weak2, strong2, 3)
check("v7.duelLose", d1.win == false and d1.actions == d2.actions and #d1.events == #d2.events,
  tostring(d1.win) .. "/" .. tostring(d1.actions))
check("v7.duelHp", d1.aHp == 0 and d1.bHp > 0, d1.aHp .. "/" .. d1.bHp)
local last = d1.events[#d1.events]
check("v7.duelEnd", last.kind == "end" and last.winner == "b", tostring(last.kind))
local skills = {}
for _, e in ipairs(d1.events) do if e.skill then skills[e.skill] = (skills[e.skill] or 0) + 1 end end
local skillKinds = 0
for _ in pairs(skills) do skillKinds = skillKinds + 1 end
check("v7.duelSkills", skillKinds >= 1, tostring(skillKinds))

-- 같은 편성끼리도 승부가 나고 60수 안에 끝난다 · 회복(동의보감) 이벤트도 나온다
local mirror = { "h_heojun", "h_yisunsin", "h_gangamchan", "h_gyebaek" }
local heals = 0
for seed = 1, 6 do
  local m1, m2 = Shared.arenaSide(mirror, nil, {}, 1, "a"), Shared.arenaSide(mirror, nil, {}, 1, "b")
  local d = Shared.arenaDuel(m1, m2, seed)
  if d.actions > 0 and d.actions <= Shared.ARENA.MAX_ACTIONS then heals = heals end
  for _, e in ipairs(d.events) do if e.kind == "heal" then heals = heals + 1 end end
end
check("v7.duelHeal", heals > 0, tostring(heals))

-- 6) 프리셋 매칭
local near = Shared.arenaNearestRivals(300, 3)
check("v7.nearRivals", #near == 3 and near[1].id == "kim_dolsoe", tostring(#near))
local nearTop = Shared.arenaNearestRivals(2000, 3)
check("v7.nearRivalsTop", #nearTop == 3 and nearTop[3].id == "mu_myeong", nearTop[3].id)

-- 7) 10_PvPArena: 전투력 · 상대 3명 · 접속자 우선
local A = Core.arena
check("v7.arenaExposed", A ~= nil and A.playDuel ~= nil and A.payload ~= nil and A.pickOpponents ~= nil, "")
local player = { UserId = 9500, Name = "V7" }
table.insert(players, player)
local pd = Core.getData(player)
pd.cards = { h_militia = { n = 1, g = false }, h_dragon = { n = 1, g = true } }
pd.deck = { "h_militia", "h_dragon" }
Core.grantGear(pd, "dragon_flame_sword")
local expectPower = Shared.arenaPower(pd.deck, pd.cards, Core.gearOf(pd).equipped, pd.rank)
check("v7.powerOf", A.powerOf(pd) == expectPower and expectPower > 200, tostring(A.powerOf(pd)))
local ops = A.pickOpponents(player, pd, {}, {})
check("v7.opponents3", #ops == 3, tostring(#ops))
local allRival = true
for _, op in ipairs(ops) do if op.kind ~= "rival" then allRival = false end end
check("v7.opponentsRival", allRival, ops[1].kind)
local pay = A.payload(player, pd, ops)
check("v7.payload", pay.kind == "arena" and pay.power == expectPower and #pay.opponents == 3
  and pay.tierKo == "훈련병" and pay.tierEn == "Trainee" and pay.winMin == 25 and pay.winMax == 35,
  pay.tierKo)
local tierOk = true
for _, op in ipairs(pay.opponents) do
  if op.tierIndex ~= Shared.arenaTierIndex(op.points or 0) then tierOk = false end
end
check("v7.rivalTier", tierOk and pay.opponents[1].points == 0, tostring(pay.opponents[1].points))
local p2 = { UserId = 9501, Name = "Live2" }
table.insert(players, p2)
local pd2 = Core.getData(p2)
pd2.deck = { "h_militia" }
local opsLive = A.pickOpponents(player, pd, { p2, player }, {})
local hasLive = false
for _, op in ipairs(opsLive) do if op.kind == "live" then hasLive = true end end
check("v7.opponentsLive", hasLive, opsLive[1].kind .. "/" .. #opsLive)

-- 8) 서버 대결: 보상 지급 · 전적 갱신 · 연출 이벤트
pd.jade = 100
pd.money = 500
pd.arena = { points = 0, wins = 0, losses = 0 }
local target = A.rivalOpponent(Shared.ARENA_RIVALS[1])
local duelRes = A.playDuel(player, pd, target, 5)
local expect = Shared.arenaRewards(duelRes.duel.win, (5 % 97) / 97)
check("v7.playDuel", #duelRes.duel.events > 3 and duelRes.reward.points == expect.points, tostring(#duelRes.duel.events))
check("v7.playDuelRecord", pd.arena.points == math.max(0, expect.points) and pd.arena.wins + pd.arena.losses == 1,
  pd.arena.points .. "/" .. pd.arena.wins .. "/" .. pd.arena.losses)
check("v7.playDuelJade", pd.jade == 100 + expect.jade and pd.money >= 500 + 60,
  pd.jade .. "/" .. pd.money)

-- 9) 저장 · 복원 (DataStore payload)
local snap = Core.buildSave(pd, {})
check("v7.saveArena", snap.arena ~= nil and snap.arena.points == pd.arena.points and snap.arenaVersion == 7,
  tostring(snap.arena and snap.arena.points))
local pd3 = Core.newData()
Core.applySave(pd3, snap)
check("v7.restoreArena", pd3.arena.points == pd.arena.points and pd3.arena.wins == pd.arena.wins, tostring(pd3.arena.points))
check("v7.restoreDeck", #pd3.deck == 2 and pd3.cards.h_dragon ~= nil, tostring(#pd3.deck))
local pd4 = Core.newData()
Core.applySave(pd4, { v = 2, arena = { points = 300, wins = 9, losses = 2 } })
check("v7.restoreTier", Shared.arenaTierIndex(pd4.arena.points) == 1 and pd4.arena.losses == 2, "")

-- 10) 문구 (KO/EN) · 서버 알림 번역
check("v7.i18nTab", Shared.T("en", "lobby.tabArena") == "Arena" and Shared.T("ko", "lobby.tabArena") == "결투장", "")
check("v7.i18nTier", Shared.T("en", "arena.tier", "Gatekeeper", 260) == "Gatekeeper · 260 pts",
  Shared.T("en", "arena.tier", "Gatekeeper", 260))
local evText = Shared.arenaEventText({ kind = "attack", heroId = "h_militia", targetId = "h_archer", dmg = 42 }, "en")
check("v7.eventTextEn", evText == "Gate Militia Captain → Rampart Archer 42", evText)
local evKo = Shared.arenaEventText({ kind = "skill", heroId = "h_yisunsin", targetId = "h_archer", dmg = 88, skill = "crane" }, "ko")
check("v7.eventTextKo", evKo:find("학익진 포격") ~= nil and evKo:find("88") ~= nil, evKo)
local trWin = Shared.tr("en", "결투 승리! 점수 +30 · 옥패 +40 · 금전 +500")
check("v7.trWin", trWin == "Duel won! +30 · Jade +40 · Gold +500", trWin)
local trTier = Shared.tr("en", "결투장 등급 상승! 수문장")
check("v7.trTier", trTier == "Arena tier up! Gatekeeper", trTier)
local trLose = Shared.tr("en", "결투 패배 · 점수 -10 · 금전 +80")
check("v7.trLose", trLose == "Duel lost · -10 · Gold +80", trLose)

return res
"""


V8_TEST = r"""
local Core = require("Core")
local Shared = require("Shared")
local res = {}
local function check(n, p, d) res[#res + 1] = { name = n, pass = p and true or false, detail = d or "" } end

-- 1) 버전 · 덱 4+1
check("v8.version", Shared.VERSION == "9.0", tostring(Shared.VERSION))
check("v8.slots", Shared.DECK_SLOT_BASE == 4 and Shared.DECK_SLOT_MAX == 5, tostring(Shared.DECK_SLOT_MAX))
check("v8.slot5Default", Shared.deckSlotCount({}) == 4 and Shared.deckSlotCount({ slot5 = true }) == 5, "")

-- 2) 위인 8인 (신화 2 · 전설 3 · 영웅 3) · 전용 스킬 8종
local fighters = {}
for _, h in ipairs(Shared.HEROES) do if h.skill then fighters[#fighters + 1] = h end end
local tiers = { mythic = 0, legendary = 0, epic = 0 }
for _, h in ipairs(fighters) do tiers[h.tier] = (tiers[h.tier] or 0) + 1 end
check("v8.heroCount8", #fighters == 8, tostring(#fighters))
check("v8.heroTiers", tiers.mythic == 2 and tiers.legendary == 3 and tiers.epic == 3,
  tostring(tiers.mythic) .. "/" .. tostring(tiers.legendary) .. "/" .. tostring(tiers.epic))
local skillIds = {}
for _, h in ipairs(fighters) do skillIds[h.skill] = true end
check("v8.skillIds", skillIds.crane and skillIds.hunmin and skillIds.hwarang and skillIds.tangeum
  and skillIds.salsu and skillIds.gwijoo and skillIds.elixir and skillIds.hwangsan, tostring(#fighters))
local sejong = Shared.heroSkillOf("h_sejong")
check("v8.hunminText", sejong and sejong.ko == "훈민정음 어명" and sejong.en == "Hunminjeongeum Edict" and sejong.cd == 16,
  sejong and sejong.ko or "nil")
check("v8.heroQuotes", Shared.heroQuote("h_sejong", "en") ~= "" and Shared.heroQuote("h_shinlip", "ko") ~= "", "")

-- 3) 황금 5번째 칸: 코드 HERO5 · 황금 패스 · 50웨이브
local player = { UserId = 9800, Name = "V8" }
table.insert(players, player)
local pd = Core.getData(player)
check("v8.slot5Locked", pd.slot5 ~= true and Shared.deckSlotCount(pd) == 4, "")
local notYet = Shared.checkSlot5Milestone(pd, 49)
check("v8.milestone49", notYet == false and pd.slot5 ~= true, "")
local at50 = Shared.checkSlot5Milestone(pd, 50)
check("v8.milestone50", at50 == true and pd.slot5 == true and Shared.deckSlotCount(pd) == 5, "")
check("v8.unlockOnce", Shared.unlockSlot5(pd, "again") == false, "")
local pd2 = Core.getData({ UserId = 9801, Name = "V8b" })
pd2.cards = { h_yisunsin = { n = 1 }, h_sejong = { n = 1 }, h_eulji = { n = 1 }, h_gangamchan = { n = 1 }, h_kimyusin = { n = 1 }, h_heojun = { n = 1 } }
local codeRes = Core.progression.redeem(pd2, "HERO5")
check("v8.codeHero5", codeRes.ok and codeRes.slot5 == true and pd2.slot5 == true, tostring(codeRes.reason))
for _, id in ipairs({ "h_yisunsin", "h_sejong", "h_eulji", "h_gangamchan", "h_kimyusin" }) do
  Core.progression.equip(pd2, id)
end
check("v8.deckFive", #pd2.deck == 5, tostring(#pd2.deck))
local passPd = Core.getData({ UserId = 9802, Name = "V8c" })
check("v8.passCatalog", Shared.GAMEPASSES.GoldenSlot ~= nil and Shared.GAMEPASSES.GoldenSlot.id == 0, "")
Shared.unlockSlot5(passPd, "Golden Pass")
check("v8.passUnlock", passPd.slot5 == true and passPd.slot5Source == "Golden Pass", tostring(passPd.slot5Source))

-- 4) 인연 시너지 4종
local savior = Shared.synBonus({ "h_yisunsin", "h_eulji" })
check("v8.synSavior", math.abs(savior.atk - 1.25) < 1e-6 and savior.count == 1, tostring(savior.atk))
local genius = Shared.synBonus({ "h_gangamchan", "h_kimyusin" })
check("v8.synGenius", math.abs(genius.cd - 0.8) < 1e-6 and math.abs(genius.critDmg - 1.3) < 1e-6, tostring(genius.cd))
local peace = Shared.synBonus({ { id = "h_sejong" }, "h_heojun" })
check("v8.synPeace", math.abs(peace.gold - 1.2) < 1e-6 and math.abs(peace.jade - 1.2) < 1e-6 and peace.heal == 6, tostring(peace.heal))
local last = Shared.synBonus({ "h_gyebaek", "h_shinlip" })
check("v8.synLastStand", math.abs(last.boss - 1.35) < 1e-6, tostring(last.boss))
local none = Shared.synBonus({ "h_militia" })
check("v8.synNone", none.count == 0 and none.atk == 1, tostring(none.count))
local listKo = Shared.synergyList({ "h_yisunsin", "h_eulji" }, "ko")
local listEn = Shared.synergyList({ "h_yisunsin", "h_eulji" }, "en")
local anyOn = false
for _, s in ipairs(listEn) do if s.on and s.name == "Saviors of the Nation" then anyOn = true end end
check("v8.synList", #listKo == 4 and listKo[1].on and anyOn and listKo[1].desc:find("25") ~= nil, tostring(#listKo))

-- 5) 필드 적용: ATK +25% · 보스 +35%
local bossPlayer = { UserId = 9805, Name = "V8f" }
table.insert(players, bossPlayer)
local bp = Core.getData(bossPlayer)
bp.deck = { "h_gyebaek", "h_shinlip" }
check("v8.bossMulOwner", math.abs(Core.bossDmgMul(bossPlayer) - 1.35) < 1e-6, tostring(Core.bossDmgMul(bossPlayer)))
Core.grantGear(bp, "joseon_blade")
Core.equipGear(bp, "joseon_blade")
bp.deck = { "h_kimyusin", "h_shinlip" }
check("v8.bossMulGear", math.abs(Core.bossDmgMul(bossPlayer) - 1.3) < 1e-6, tostring(Core.bossDmgMul(bossPlayer)))
local atkPlayer = { UserId = 9809, Name = "V8atk" }
table.insert(players, atkPlayer)
local ap = Core.getData(atkPlayer)
ap.deck = { "h_yisunsin" }
local soloAtk = Core.atkBuffMul(atkPlayer)
ap.deck = { "h_yisunsin", "h_eulji" }
local duoAtk = Core.atkBuffMul(atkPlayer)
check("v8.fieldAtk", math.abs(duoAtk / soloAtk - 1.25) < 1e-6, tostring(duoAtk) .. "/" .. tostring(soloAtk))

-- 6) 전용 장비 매칭 5종
local exPd = Core.getData({ UserId = 9806, Name = "V8g" })
for _, id in ipairs({ "dragon_flame_sword", "gwangmu_crown", "lightning_spear", "joseon_blade", "jade_charm", "jade_dragon_aura", "white_tiger_aura" }) do
  Core.grantGear(exPd, id)
end
exPd.deck = { "h_yisunsin", "h_sejong", "h_eulji", "h_kimyusin", "h_heojun" }
Core.equipGear(exPd, "dragon_flame_sword")
local exY = Shared.exclusiveBonus(exPd.deck, Core.gearOf(exPd).equipped)
check("v8.exYisunsin", math.abs(exY.craneAoe - 1.4) < 1e-6 and exY.burn == 2, tostring(exY.craneAoe))
Core.equipGear(exPd, "gwangmu_crown")
local exS = Shared.exclusiveBonus(exPd.deck, Core.gearOf(exPd).equipped)
check("v8.exSejong", math.abs(exS.stun - 1.5) < 1e-6 and math.abs(exS.buffDur - 1.5) < 1e-6, tostring(exS.stun))
Core.equipGear(exPd, "lightning_spear")
exPd.deck = { "h_eulji", "h_gangamchan", "h_sejong", "h_heojun" }
local exChain = Shared.exclusiveBonus(exPd.deck, Core.gearOf(exPd).equipped)
check("v8.exChain", exChain.chain == 3, tostring(exChain.chain))
Core.equipGear(exPd, "joseon_blade")
Core.equipGear(exPd, "white_tiger_aura")
exPd.deck = { "h_kimyusin", "h_gyebaek", "h_sejong", "h_heojun" }
local exB = Shared.exclusiveBonus(exPd.deck, Core.gearOf(exPd).equipped)
check("v8.exBlade", math.abs(exB.crit - 0.15) < 1e-6 and math.abs(exB.boss - 0.3) < 1e-6, tostring(exB.crit))
Core.equipGear(exPd, "jade_charm")
exPd.deck = { "h_heojun", "h_sejong" }
local exH = Shared.exclusiveBonus(exPd.deck, Core.gearOf(exPd).equipped)
check("v8.exHealer", math.abs(exH.heal - 0.5) < 1e-6, tostring(exH.heal))
local badge = Shared.exclusiveBadge("jade_charm", exPd.deck, Core.gearOf(exPd).equipped)
check("v8.exBadge", badge ~= nil and badge.id == "healer", badge and badge.id or "nil")
local exList = Shared.exclusiveList(exPd.deck, Core.gearOf(exPd).equipped, "en")
check("v8.exList", #exList >= 1 and exList[1].desc ~= "", tostring(#exList))

-- 7) 병사 각성
local awPd = Core.getData({ UserId = 9807, Name = "V8h" })
awPd.cards = { h_militia = { n = 3 } }
awPd.jade = 400
local awRes = Core.progression.awaken(awPd, "h_militia")
local awHero = awRes.ok and Shared.HERO_BY_ID[awRes.hero] or nil
check("v8.awaken", awRes.ok == true and awHero ~= nil and awHero.skill ~= nil, tostring(awRes.reason))
check("v8.awakenCost", awPd.jade == 100 and awPd.cards.h_militia == nil, tostring(awPd.jade))
check("v8.awakenBlocked", Core.progression.awaken(awPd, "h_yisunsin").reason == "not-soldier", "")
awPd.cards.h_archer = { n = 1 }
check("v8.awakenCards", Core.progression.awaken(awPd, "h_archer").reason == "cards", "")
local awList = Shared.awakenable({ h_militia = { n = 3 }, h_spear = { n = 1 } })
check("v8.awakenableList", #awList == 2 and awList[1].ok == true and awList[2].ok == false, tostring(#awList))

-- 8) 결투장: 5칸 · 시너지 · 새 스킬
local arenaPd = Core.getData({ UserId = 9808, Name = "V8i" })
arenaPd.cards = { h_yisunsin = { n = 1 }, h_eulji = { n = 1 }, h_gangamchan = { n = 1 }, h_kimyusin = { n = 1 }, h_sejong = { n = 1 } }
arenaPd.deck = { "h_yisunsin", "h_eulji", "h_gangamchan", "h_kimyusin" }
local p4 = Shared.arenaPower(arenaPd.deck, arenaPd.cards, Core.gearOf(arenaPd).equipped, 0)
arenaPd.deck = { "h_yisunsin", "h_eulji", "h_gangamchan", "h_kimyusin", "h_sejong" }
local p5 = Shared.arenaPower(arenaPd.deck, arenaPd.cards, Core.gearOf(arenaPd).equipped, 0)
check("v8.arenaFive", p5 > p4, tostring(p4) .. "/" .. tostring(p5))
local side5 = Shared.arenaSide(arenaPd.deck, arenaPd.cards, {}, 0, "me")
check("v8.arenaSide5", #side5.heroes == 5, tostring(#side5.heroes))
local plain = Shared.arenaSide({ "h_yisunsin" }, nil, {}, 0, "solo")
local paired = Shared.arenaSide({ "h_yisunsin", "h_eulji" }, nil, {}, 0, "duo")
local function teamAtk(side)
  local t = 0
  for _, h in ipairs(side.heroes) do t = t + h.atk end
  return t
end
local expectPaired = (Shared.ARENA.BASE_ATK + paired.power * Shared.ARENA.ATK_PER_POWER) * 1.25
local expectPlain = (Shared.ARENA.BASE_ATK + plain.power * Shared.ARENA.ATK_PER_POWER)
check("v8.arenaSynAtk", math.abs(teamAtk(paired) - expectPaired) < 0.01 and math.abs(teamAtk(plain) - expectPlain) < 0.01,
  tostring(teamAtk(paired)) .. "/" .. tostring(expectPaired))
local duelDeck = { "h_sejong", "h_kimyusin", "h_shinlip", "h_heojun" }
local seen = {}
for seed = 1, 6 do
  local a, b = Shared.arenaSide(duelDeck, nil, {}, 1, "a"), Shared.arenaSide(duelDeck, nil, {}, 1, "b")
  local d = Shared.arenaDuel(a, b, seed)
  for _, e in ipairs(d.events) do if e.skill then seen[e.skill] = (seen[e.skill] or 0) + 1 end end
  check("v8.duelEnds" .. seed, d.actions > 0 and d.actions <= Shared.ARENA.MAX_ACTIONS, tostring(d.actions))
end
check("v8.duelNewSkills", (seen.hunmin or 0) + (seen.hwarang or 0) + (seen.tangeum or 0) >= 3,
  tostring(seen.hunmin) .. "/" .. tostring(seen.hwarang) .. "/" .. tostring(seen.tangeum))

-- 9) 저장 · 복원 (slot5)
arenaPd.slot5 = true
local snap2 = Core.buildSave(arenaPd, {})
check("v8.saveSlot5", snap2.slot5 == true and snap2.saveVersion == 9, tostring(snap2.slot5))
local restored = Core.newData()
Core.applySave(restored, snap2)
check("v8.restoreSlot5", restored.slot5 == true, tostring(restored.slot5))

-- 10) 문구 (KO/EN)
check("v8.i18nSlot5", Shared.T("en", "slot5.unlock") == "Unlock 5th golden slot" and Shared.T("ko", "slot5.unlock") == "5번째 황금 칸 해금",
  Shared.T("en", "slot5.unlock"))
check("v8.i18nSyn", Shared.T("en", "syn.savior") == "Saviors of the Nation" and Shared.T("ko", "syn.genius") == "천재 병법가", "")
check("v8.i18nAwaken", Shared.T("en", "awaken.title") == "Awakening", Shared.T("en", "awaken.title"))
check("v8.i18nHeroTier", Shared.heroTierName("mythic", "en") == "Mythic" and Shared.heroTierName("mythic", "ko") == "신화", "")
check("v8.trSlot5", Shared.tr("en", "황금 5번째 칸 해금!") == "Golden 5th slot unlocked!", Shared.tr("en", "황금 5번째 칸 해금!"))
local v8Phrases = {
  "황금 5번째 칸 해금!", "황금 칸 해금!", "각성!", "세종대왕", "김유신", "신립",
  "훈민정음 어명", "화랑 통일검", "탄금대 기병돌격",
  "구국의 명장", "천재 병법가", "태평성대", "결사 항전",
  "조선 명검", "거북선 깃발", "용포 도포",
}
local koLeft = 0
for _, text in ipairs(v8Phrases) do
  if Shared.tr("en", text):find("[가-힣]") then koLeft = koLeft + 1 end
end
check("v8.phraseHangul", koLeft == 0, tostring(koLeft))

return res
"""

V10_TEST = r"""
local Shared = require("Shared")
local Core = require("Core")
local V10 = Shared.V10
local res = {}
local function check(n, p, d) res[#res + 1] = { name = n, pass = p and true or false, detail = d or "" } end

check("v10.version", Shared.V10_VERSION == "10.0" and V10.version() == "10.0", tostring(Shared.V10_VERSION))
check("v10.jobs5", #V10.JOBS == 5 and V10.JOB_BY_ID.warrior ~= nil and V10.JOB_BY_ID.lancer ~= nil,
  tostring(#V10.JOBS))
local atkSet = {}
for _, j in ipairs(V10.JOBS) do
  atkSet[tostring(j.atk) .. "/" .. tostring(j.crit) .. "/" .. tostring(j.rng)] = true
  check("v10.weapon." .. j.id, type(j.weapon) == "string" and #j.weapon > 0, j.weapon)
end
check("v10.jobsDistinct", (function() local n = 0 for _ in pairs(atkSet) do n = n + 1 end return n end)() == 5, "")

-- 스킬 트리
local nodes = V10.SKILL_TREES.warrior
check("v10.treeNodes", #nodes >= 6, tostring(#nodes))
local hasActive, hasPassive = false, false
for _, n in ipairs(nodes) do
  if n.kind == "active" then hasActive = true end
  if n.kind == "passive" then hasPassive = true end
end
check("v10.treeKinds", hasActive and hasPassive, "")

-- 경험치 곡선
check("v10.xpNeed1", V10.xpNeed(1) >= 50 and V10.xpNeed(1) <= 60, tostring(V10.xpNeed(1)))
check("v10.xpMonotonic", V10.xpNeed(50) > V10.xpNeed(10) and V10.xpNeed(199) > V10.xpNeed(100), tostring(V10.xpNeed(199)))
check("v10.levelFromXp", V10.levelFromXp(0) == 1 and V10.levelFromXp(V10.CUM[10]) == 10, tostring(V10.levelFromXp(V10.CUM[10])))
check("v10.levelCap", V10.levelFromXp(999999999) == 200 and V10.xpNeed(200) == 0, tostring(V10.levelFromXp(999999999)))

-- 강화
check("v10.enhanceChance", V10.enhanceChance(0) > V10.enhanceChance(20) and V10.enhanceChance(20) > V10.enhanceChance(45),
  tostring(V10.enhanceChance(0)) .. "/" .. tostring(V10.enhanceChance(45)))
check("v10.enhanceCost", V10.enhanceCost(10) > V10.enhanceCost(0) and V10.enhanceCost(49) > V10.enhanceCost(20),
  tostring(V10.enhanceCost(49)))
check("v10.star50", V10.starBonus(50).tier == 5 and V10.starBonus(50).atkPct >= 125 and V10.starBonus(50).critAdd == 10, "")

-- 보석
check("v10.gems4", #V10.GEM_TYPES == 4 and V10.GEM_BY_ID.ruby and V10.GEM_BY_ID.diamond, "")
check("v10.gemValue", V10.gemValue("ruby", 2).atkPct == 8 and V10.gemValue("diamond", 5).hpPct == 35,
  tostring(V10.gemValue("ruby", 2).atkPct))
check("v10.synth", V10.gemSynth(3) and not V10.gemSynth(2), "")

-- 펫 · 망토
check("v10.pets4", #V10.PETS == 4 and V10.PET_BY_ID.zhuque.lvReq == 60, "")
check("v10.petAura", V10.petAura("qinglong", 1).atkPct == 8 and V10.petAura("qinglong", 20).atkPct > 19,
  tostring(V10.petAura("qinglong", 20).atkPct))
check("v10.capeTier", V10.capeTier(1).lv == 1 and V10.capeTier(10).lv == 10, V10.capeTier(10).en)

-- 경험치 버프 중첩 (+50 상한)
local now = 1000000000
check("v10.buffNone", V10.buffPct({}, now) == 0, "")
check("v10.buffCard", V10.buffPct({ cardUntil = now + 60 }, now) == 20, "")
check("v10.buffStack", V10.buffPct({ cardUntil = now + 60, hotUntil = now + 60 }, now) == 50, "")
check("v10.buffExpired", V10.buffPct({ cardUntil = now - 1, hotUntil = now + 60 }, now) == 30, "")

-- 오프라인
local noPass = V10.offlineReward({ lastLogoutAt = now - 7200, aipass = false, lv = 50, zone = "z2" }, now)
check("v10.offlineNeedsPass", noPass.ok == false and noPass.reason == "pass", tostring(noPass.reason))
local off = V10.offlineReward({ lastLogoutAt = now - 3 * 3600, aipass = true, lv = 50, zone = "z2" }, now)
check("v10.offlineReward", off.ok == true and off.hours == 3 and off.xp > 0 and off.gold > 0 and off.gems >= 1,
  tostring(off.xp) .. "/" .. tostring(off.gold))
local capped = V10.offlineReward({ lastLogoutAt = now - 30 * 3600, aipass = true, lv = 50, zone = "z2" }, now)
check("v10.offlineCap", capped.ok == true and capped.hours == 12, tostring(capped.hours))

-- 보정치
local mods0 = V10.mods({ job = "warrior", lv = 1 })
check("v10.modsBase", mods0.job == "warrior" and mods0.atkMul > 1.17 and mods0.hpMul > 1.27,
  tostring(mods0.atkMul))
local mods1 = V10.mods({ job = "warrior", lv = 50, skillLv = { w_rage = 5 }, cape = 3 })
check("v10.modsSkill", mods1.atkMul > mods0.atkMul + 0.2, tostring(mods1.atkMul))
local mods2 = V10.mods({ job = "mage", lv = 120, pet = "zhuque", pets = { zhuque = 10 },
  sockets = { iron_sword = { { t = "ruby", g = 5 } } } })
check("v10.modsPetGem", mods2.atkMul > 1.24 and mods2.parts.atkPct >= 40, tostring(mods2.parts.atkPct))

-- 사냥터 몬스터 풀
local sawSplit, sawCaster = false, false
local rng = Random.new(7)
for i = 1, 60 do
  local batches = Shared.waveQueue(8, rng, "z2")
  for _, batch in ipairs(batches) do
    for _, it in ipairs(batch) do
      if it.kind == "split" then sawSplit = true end
      if it.kind == "caster" then sawCaster = true end
      if not Shared.ENEMIES[it.kind] then check("v10.poolKindValid", false, it.kind) end
    end
  end
end
check("v10.zonePool", sawSplit and sawCaster, tostring(sawSplit) .. "/" .. tostring(sawCaster))

-- 저장 · 복원
local pd = Core.newData()
pd.v10 = V10.newState()
pd.v10.job = "mage"
pd.v10.xp = V10.CUM[42]
pd.v10.enhance = { iron_sword = 37 }
pd.v10.own = { aihunt = true, aipass = true }
pd.v10.gems = { ruby = { [2] = 4 } }
local snap = Core.buildSave(pd, {})
check("v10.saveFields", snap.v10 ~= nil and snap.v10Version == 10 and snap.v10.job == "mage", tostring(snap.v10Version))
local back = Core.newData()
Core.applySave(back, snap)
check("v10.restore", back.v10 and back.v10.job == "mage" and back.v10.enhance.iron_sword == 37 and
  back.v10.own.aipass == true and back.v10.gems.ruby[2] == 4,
  back.v10 and tostring(back.v10.job) or "nil")
check("v10.restoreLevel", V10.levelFromXp(back.v10.xp) == 42, tostring(V10.levelFromXp(back.v10.xp)))

-- 12_V10Progression 이 붙인 훅
check("v10.killHook", Core.progress.v10Kill ~= nil and Core.progress.v10Wave ~= nil, "")
local pd2 = Core.newData()
pd2.money = 100000
local before = V10.levelFromXp(pd2.v10 and pd2.v10.xp or 0)
local r = Core.progress.v10Kill and Core.progress.v10Kill(pd2, { t = { exp = 12 } }) or nil
check("v10.killXp", r ~= nil and r.xp > 0 and pd2.v10 and pd2.v10.xp > 0, r and tostring(r.xp) or "nil")
local wavesBefore = pd2.v10 and pd2.v10.quests.waves or 0
Core.progress.v10Wave(pd2, 3)
check("v10.waveQuest", (pd2.v10.quests.waves or 0) == wavesBefore + 1, tostring(pd2.v10.quests.waves))

-- 문구
check("v10.jobName", V10.jobName("archer", "en") == "Archer" and V10.jobName("archer", "ko") == "신궁", "")
check("v10.zoneName", V10.zoneName("z5", "en") == "Dark Demon Palace", V10.zoneName("z5", "en"))
return res
"""

V11_TEST = r"""
local Core = require("Core")
local Shared = require("Shared")
local V11 = Shared.V11
local V10 = Shared.V10
local res = {}
local function check(n, p, d) res[#res + 1] = { name = n, pass = p and true or false, detail = d or "" } end

check("v11.version", Shared.V11_VERSION == "11.0" and V11.version() == "11.0", tostring(Shared.V11_VERSION))
check("v11.remote", Shared.REMOTES.V11 == "PalaceV11", tostring(Shared.REMOTES.V11))

-- 1) 이벤트 던전 3종
check("v11.dungeons3", #V11.DUNGEON_ORDER == 3 and V11.DUNGEONS.exp and V11.DUNGEONS.rush and V11.DUNGEONS.boss, "")
check("v11.expTickets", V11.DUNGEONS.exp.tickets == 3 and V11.DUNGEONS.exp.waves == 3 and V11.DUNGEONS.exp.xpMul == 6, "")
check("v11.rushDur", V11.DUNGEONS.rush.dur == 180 and V11.DUNGEONS.rush.pack >= 2, tostring(V11.DUNGEONS.rush.dur))
check("v11.bossRespawn", V11.DUNGEONS.boss.respawn == 180 and V11.DUNGEONS.boss.hpMul >= 20, tostring(V11.DUNGEONS.boss.respawn))
check("v11.fieldBosses", #V11.FIELD_BOSSES == 3 and V11.FIELD_BOSSES[3].tier == 3, tostring(#V11.FIELD_BOSSES))

-- 2) 문파
check("v11.guildLevels", #V11.GUILD_LEVELS == 12 and V11.guildLevel(0) == 1 and V11.guildLevel(1550) == 3, tostring(V11.guildLevel(1550)))
check("v11.guildNext", V11.guildNeedNext(1550) == 3500 and V11.guildNeedNext(200000) == 160000, tostring(V11.guildNeedNext(1550)))
check("v11.guilds3", #V11.GUILDS == 3 and V11.GUILD_BY_ID.cheonha.power > 2000000, "")
check("v11.guildShop", #V11.GUILD_SHOP == 7 and V11.GUILD_SHOP_BY_ID.g_gear100.needLv == 8, tostring(#V11.GUILD_SHOP))
check("v11.guildWar", V11.GUILD_WAR.rounds == 5 and V11.GUILD_WAR.winCoins == 320 and V11.GUILD_WAR.winJade == 60, "")
local win = V11.guildWarWindow(os.time())
check("v11.warWindow", type(win.open) == "boolean" and win.finish > win.start, tostring(win.open))

-- 3) Lv.10 단위 장비 20단계 × 3종
check("v11.tiers20", #V11.TIERS == 20 and V11.TIERS[1].lv == 10 and V11.TIERS[20].lv == 200, tostring(#V11.TIERS))
local allThree = true
for _, row in ipairs(V11.TIERS) do if #row.items ~= 3 then allThree = false end end
check("v11.tierKinds", allThree, "")
local w10 = V11.TIERS[1].items[1].atk
local w200 = V11.TIERS[20].items[1].atk
check("v11.tierScale", w200 > w10 * 10 and V11.TIERS[20].rarity == "mythic", tostring(w10) .. "/" .. tostring(w200))
check("v11.tierGear60", #V11.TIER_GEAR == 60 and V11.TIER_BY_ID.t100_armor.slot == "hat", tostring(#V11.TIER_GEAR))
check("v11.tierInGearTable", Shared.GEAR_BY_ID.t40_weapon ~= nil and Shared.GEAR_BY_ID.t40_weapon.atk > 0, "")
local dropId = V11.tierDropId(105, 0, nil)
check("v11.tierDrop", V11.TIER_BY_ID[dropId] ~= nil and string.find(dropId, "^t1") ~= nil, tostring(dropId))

-- 4) 차수 강화
check("v11.chasu3", V11.CHASU_MAX == 3 and V11.CHASU[2].col == "#3b82f6" and V11.CHASU[3].col == "#ef4444" and V11.CHASU[4].col == "#a855f7", "")
check("v11.chasuBonus", V11.chasuBonus(3).atkPct == 38 and V11.chasuBonus(3).critAdd == 12 and V11.chasuBonus(1).atkPct == 10, "")
local c1 = V11.chasuCost(0)
check("v11.chasuCost", c1.n == 1 and c1.stars == 10 and c1.gold == 24000 and V11.chasuCost(3) == nil, tostring(c1.stars))
local mods = V11.mods({ chasu = { t40_weapon = 1, t60_armor = 3 } }, { weapon = "t40_weapon", hat = "t60_armor", aura = "iron_sword" })
check("v11.chasuMods", mods.chasu == 3 and mods.atkPct == 48 and mods.critAdd == 15 and mods.col == "#a855f7",
  tostring(mods.atkPct) .. "/" .. tostring(mods.chasu))

-- 5) 개인 상점 시세
check("v11.itemValueGem", V11.itemValue("gem", "ruby:4") == 16000 and V11.itemValue("gem", "diamond:5") == 42000, "")
check("v11.itemValueGear", V11.itemValue("gear", "t100_weapon") == V11.tierValue(9), tostring(V11.itemValue("gear", "t100_weapon")))

-- 6) 상태 · 저장 · 복원
local st = V11.newState()
check("v11.newState", st.version == 11 and st.tickets.exp == 3 and st.guild.pvp.rating == 1000 and type(st.chasu) == "table", "")
local pd = Core.newData()
pd.v11 = V11.newState()
pd.v11.tickets.exp = 1
pd.v11.chasu.t40_weapon = 2
pd.v11.tiers.t40_weapon = 1
pd.v11.guild.id = "cheonha"
pd.v11.guild.contrib = 1550
pd.v11.stall.listings = { { id = 1, kind = "gem", ref = "ruby:3", price = 9000 } }
pd.v11.rushBest = { score = 720, kills = 60 }
local snap = Core.buildSave(pd, {})
check("v11.saveFields", snap.v11 ~= nil and snap.v11Version == 11 and snap.v11.tickets.exp == 1, tostring(snap.v11Version))
local back = Core.newData()
Core.applySave(back, snap)
check("v11.restore", back.v11 ~= nil and back.v11.chasu.t40_weapon == 2 and back.v11.guild.id == "cheonha" and
  back.v11.guild.contrib == 1550 and back.v11.rushBest.score == 720, back.v11 and tostring(back.v11.guild.id) or "nil")
check("v11.restoreStall", back.v11 and #back.v11.stall.listings == 1 and back.v11.stall.listings[1].price == 9000, "")

-- 7) 13_V11Endgame 훅
check("v11.killHook", Core.progress.v11Kill ~= nil, "")
check("v11.hooks", type(Core.hooks) == "table", "")

-- 필드 드랍: 여러 번 죽여 보석/장비가 한 번이라도 나오는지
local pd2 = Core.getData({ UserId = 9101, Name = "브이일레븐" })
pd2.v10 = V10.newState()
pd2.v10.xp = V10.CUM[60]
pd2.v11 = V11.newState()
local gotGem, gotGear = false, false
for i = 1, 80 do
  local r = Core.progress.v11Kill(pd2, { kind = "zombie", t = { exp = 10 } })
  if r and #r.gems > 0 then gotGem = true end
  if r and r.gear then gotGear = true end
end
check("v11.fieldDrop", gotGem and gotGear, tostring(gotGem) .. "/" .. tostring(gotGear))
local tierOwned = 0
for _ in pairs(pd2.v11.tiers) do tierOwned = tierOwned + 1 end
check("v11.dropCount", (pd2.v11.drops or 0) > 0 and tierOwned > 0, tostring(pd2.v11.drops) .. "/" .. tostring(tierOwned))

-- 필드 보스 처치 보상
local before = { jade = pd2.jade or 0, kills = pd2.v11.boss.kills or 0 }
local bossRes = Core.progress.v11Kill(pd2, { kind = "boss", v11boss = true, t = { exp = 60 } })
check("v11.bossReward", bossRes.boss == true and (pd2.jade or 0) >= before.jade + 80 and
  (pd2.v11.boss.kills or 0) == before.kills + 1, tostring(bossRes.gear))
check("v11.bossTimer", (pd2.v11.boss.nextAt or 0) > os.time() + 100, tostring(pd2.v11.boss.nextAt))

-- Lv.10 장비 지급 → 자동 장착 (차수 없는 장비)
pd2.v11.chasu = {}
local g = Core.grantGear(pd2, "t150_weapon", true)
check("v11.grantTier", g ~= nil and g.dup == false and Core.gearOf(pd2).owned.t150_weapon == true, "")

-- ================================================================ V11.1 부적(3택 카드)
local B = Shared.BOON
check("boon.version", Shared.BOON_VERSION == "11.1" and B.version() == "11.1", tostring(Shared.BOON_VERSION))
check("boon.remote", Shared.REMOTES.BOON == "PalaceBoon", tostring(Shared.REMOTES.BOON))
check("boon.cards13", #B.CARDS == 13 and #B.ORDER == 13, tostring(#B.CARDS))
local rarSet, bilingual = {}, true
for _, card in ipairs(B.CARDS) do
  rarSet[card.rarity] = true
  if not (card.ko and card.en and card.koDesc and card.enDesc and card.icon) then bilingual = false end
  if not B.RARITY[card.rarity] then bilingual = false end
end
local rarCount = 0
for _ in pairs(rarSet) do rarCount = rarCount + 1 end
check("boon.rarities4", rarCount == 4, tostring(rarCount))
check("boon.bilingual", bilingual, "")

-- 중첩 · 최대치
local bo = B.newState()
check("boon.cleanStart", B.count(bo) == 0 and B.mul(bo, "atk") == 1, "")
B.addStack(bo, "iron"); B.addStack(bo, "iron"); B.addStack(bo, "dragon")
check("boon.stacks", B.stack(bo, "iron") == 2 and B.stack(bo, "dragon") == 1 and B.count(bo) == 2, tostring(B.stack(bo, "iron")))
check("boon.mulAtk", math.abs(B.mul(bo, "atk") - (1 + 0.12 * 2) * 1.35) < 0.0001, tostring(B.mul(bo, "atk")))
local bo2 = B.newState()
B.addStack(bo2, "tax"); B.addStack(bo2, "tax")
check("boon.mulGold", math.abs(B.mul(bo2, "gold") - (1 + 0.15 * 2)) < 0.0001, tostring(B.mul(bo2, "gold")))
B.addStack(bo2, "scholar")
check("boon.mulXp", math.abs(B.mul(bo2, "xp") - 1.2) < 0.0001, tostring(B.mul(bo2, "xp")))
local bo3 = B.newState()
for _ = 1, 3 do B.addStack(bo3, "frost") end
check("boon.mulSlow", math.abs(B.mul(bo3, "slow") - 0.92 * 0.92 * 0.92) < 0.0001, tostring(B.mul(bo3, "slow")))
for _ = 1, 3 do B.addStack(bo3, "talisman") end
check("boon.mulSkill", math.abs(B.mul(bo3, "skill") - 0.76) < 0.0001, tostring(B.mul(bo3, "skill")))
local bo4 = B.newState()
for _ = 1, 9 do B.addStack(bo4, "wall") end          -- 최대 5
check("boon.maxClamp", B.stack(bo4, "wall") == 5 and B.addStack(bo4, "wall") == false, tostring(B.stack(bo4, "wall")))
local bo5 = B.newState()
B.addStack(bo5, "jade"); B.addStack(bo5, "jade")
check("boon.jadeBonus", B.jadeBonus(bo5) == 4, tostring(B.jadeBonus(bo5)))

-- 3택 오퍼
local bo6 = B.newState()
local ids = B.roll(bo6, 7, Core.rng, 3)
local uniq = {}
for _, id in ipairs(ids) do uniq[id] = (uniq[id] or 0) + 1 end
local dup = false
for _, n in pairs(uniq) do if n > 1 then dup = true end end
check("boon.roll3", #ids == 3 and not dup, table.concat(ids, ","))
local everyCard = B.newState()
for _, card in ipairs(B.CARDS) do
  for _ = 1, card.max do B.addStack(everyCard, card.id) end
end
check("boon.rollMaxed", #B.roll(everyCard, 9, Core.rng, 3) == 0 and #B.eligible(everyCard) == 0, "")
check("boon.best", B.best({ "iron", "jade", "tax" }, B.newState()) == "jade", tostring(B.best({ "iron", "jade", "tax" }, B.newState())))
check("boon.name", B.name("iron", "en") == "Iron Edge" and B.name("iron", "ko") == "무쇠 검결", B.name("iron", "en"))
check("boon.summary", string.find(B.summary(bo, "ko"), "무쇠 검결 2") ~= nil, B.summary(bo, "ko"))

-- 전투 반영: 금전 · 경험치 · 공격력
local bp = Core.newData()
Core.boonsOf(bp).tax = 2
local beforeMoney = bp.money
Core.addMoney(bp, 100)
local goldGain = bp.money - beforeMoney
check("boon.goldLive", math.abs(goldGain - 100 * Core.gainMul(bp)) < 0.001 and goldGain > 100, tostring(goldGain))
local beforeExp = bp.exp
Core.addExp(bp, 100)
check("boon.xpLive", (bp.exp - beforeExp) > 100, tostring(bp.exp - beforeExp))
local bp2 = Core.newData()
Core.boonsOf(bp2).iron = 2
check("boon.atkLive", math.abs(Core.atkBuffMul(bp2) - Core.boonMul(bp2, "atk")) < 0.001 and Core.boonMul(bp2, "atk") > 1.2,
  tostring(Core.atkBuffMul(bp2)))
check("boon.worldNone", Core.worldBoonMul("slow") == 1 and Core.worldBoonMul("heal") == 1, "")

-- 저장 · 복원 (모르는 id · 최대치 초과는 버린다)
local bp3 = Core.newData()
bp3.boons = { iron = 2, dragon = 1, jade = 9, bogus = 3 }
local snap3 = Core.buildSave(bp3, {})
check("boon.save", type(snap3.boons) == "table" and snap3.boons.iron == 2, tostring(snap3.boonVersion))
local back3 = Core.newData()
Core.applySave(back3, snap3)
check("boon.restore", back3.boons.iron == 2 and back3.boons.dragon == 1 and back3.boons.bogus == nil and back3.boons.jade == 2,
  tostring(back3.boons.jade))
check("boon.reset", Core.resetBoons(back3) == true and Core.boonsOf(back3).iron == nil, "")

-- 훅 (02 가 웨이브 클리어 때 부른다)
check("boon.hooks", type(Core.hooks.boonWave) == "function" and type(Core.hooks.boonReset) == "function", "")
return res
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
    money_src = open(os.path.join(ROOT, "ServerScriptService/08_Monetization.server.lua"), encoding="utf-8").read()
    prog_src = open(os.path.join(ROOT, "ServerScriptService/09_Progression.server.lua"), encoding="utf-8").read()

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

    # 08: MarketplaceService / DataStore 스텁 위에서 수익화·소환을 돌린다
    money_body = money_src.replace(
        'local Shared = require(ReplicatedStorage:WaitForChild("PalaceShared"))',
        'local Shared = require("Shared")').replace(
        'local Core = require(script.Parent:WaitForChild("PalaceCore"))',
        'local Core = require("Core")')
    try:
        lua.execute("(function()\n" + money_body + "\nend)();")
    except LuaError as exc:
        print("FAIL 08_Monetization does not load:", exc)
        return 1

    # 09: 덱 · 코드 · 임무 · 스테이지 · 배속
    prog_body = prog_src.replace(
        'local Shared = require(ReplicatedStorage:WaitForChild("PalaceShared"))',
        'local Shared = require("Shared")').replace(
        'local Core = require(script.Parent:WaitForChild("PalaceCore"))',
        'local Core = require("Core")')
    try:
        lua.execute("(function()\n" + prog_body + "\nend)();")
    except LuaError as exc:
        print("FAIL 09_Progression does not load:", exc)
        return 1

    # 11: V9 광장/동상/월드 보스 (workspace · DataStore 스텁 위에서 로드)
    wb_src = open(os.path.join(ROOT, "ServerScriptService/11_WorldBossRaid.server.lua"), encoding="utf-8").read()
    wb_body = wb_src.replace(
        'local Shared = require(ReplicatedStorage:WaitForChild("PalaceShared"))',
        'local Shared = require("Shared")').replace(
        'local Core = require(script.Parent:WaitForChild("PalaceCore"))',
        'local Core = require("Core")')
    try:
        lua.execute("(function()\n" + wb_body + "\nend)();")
    except LuaError as exc:
        print("FAIL 11_WorldBossRaid does not load:", exc)
        return 1

    # 12: V10 성장 (직업 · Lv.200 · 강화 · 보석 · 사방신 · 출석 · 버프 · AI)
    v10_src = open(os.path.join(ROOT, "ServerScriptService/12_V10Progression.server.lua"), encoding="utf-8").read()
    v10_body = v10_src.replace(
        'local Shared = require(ReplicatedStorage:WaitForChild("PalaceShared"))',
        'local Shared = require("Shared")').replace(
        'local Core = require(script.Parent:WaitForChild("PalaceCore"))',
        'local Core = require("Core")')
    try:
        lua.execute("(function()\n" + v10_body + "\nend)();")
    except LuaError as exc:
        print("FAIL 12_V10Progression does not load:", exc)
        return 1

    # 13: V11 이벤트 던전 · 문파 · 개인 상점 · Lv.10 장비 · 차수 강화
    v11_src = open(os.path.join(ROOT, "ServerScriptService/13_V11Endgame.server.lua"), encoding="utf-8").read()
    v11_body = v11_src.replace(
        'local Shared = require(ReplicatedStorage:WaitForChild("PalaceShared"))',
        'local Shared = require("Shared")').replace(
        'local Core = require(script.Parent:WaitForChild("PalaceCore"))',
        'local Core = require("Core")')
    try:
        lua.execute("(function()\n" + v11_body + "\nend)();")
    except LuaError as exc:
        print("FAIL 13_V11Endgame does not load:", exc)
        return 1

    # 10: V7 결투장 (전투력 · 상대 · 서버 대결 · 보상)
    arena_src = open(os.path.join(ROOT, "ServerScriptService/10_PvPArena.server.lua"), encoding="utf-8").read()
    arena_body = arena_src.replace(
        'local Shared = require(ReplicatedStorage:WaitForChild("PalaceShared"))',
        'local Shared = require("Shared")').replace(
        'local Core = require(script.Parent:WaitForChild("PalaceCore"))',
        'local Core = require("Core")')
    try:
        lua.execute("(function()\n" + arena_body + "\nend)();")
    except LuaError as exc:
        print("FAIL 10_PvPArena does not load:", exc)
        return 1

    progress = lua.execute(PROGRESS_TEST)
    v9res = lua.execute(V9_TEST)
    v8res = lua.execute(V8_TEST)
    v6res = lua.execute(V6_TEST)
    v7res = lua.execute(V7_TEST)
    extra = lua.execute(CORE_TEST)
    v10res = lua.execute(V10_TEST)
    v11res = lua.execute(V11_TEST)
    i18n = lua.execute(I18N_TEST)
    pbr = lua.execute(PBR_TEST)
    monetize = lua.execute(MONETIZE_TEST)
    results = lua.execute(MERGE_TEST)

    err = lua.eval("_G.__scanErr")
    if err is not None:
        print("scan error:", err)
    rows = []
    for block in (i18n, pbr, progress, v6res, v7res, v8res, v9res, v10res, v11res, extra, monetize, results):
        for i in range(1, len(block) + 1):
            r = block[i]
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
