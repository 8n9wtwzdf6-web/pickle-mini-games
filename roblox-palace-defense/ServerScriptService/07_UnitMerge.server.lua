--[[ ============================================================
  07_UnitMerge  (Script)
  붙여넣는 곳 : ServerScriptService → Script, 이름 "07_UnitMerge"  (06 뒤)

  자동 합성 — 같은 주인의 같은 병종·같은 ★ 등급 3기가 모이면 1기가 ★ 등급 상승
    ★1 → ★2 : 체력·공격력 ×3.3, 크기 ×1.2
    ★2 → ★3 : 체력·공격력 ×3.3 (누적 ×10.9), 크기 ×1.4   (최대 ★3)
  나머지 2기는 사라져 유닛 상한(UNIT_CAP) 자리가 비므로, 상한에 걸린 뒤에도 계속 강해질 수 있다.
  공격력은 유닛별 u.t 를 원본 테이블을 가리키는 복사본(__index)으로 바꿔 적용하므로
  02 의 기존 전투 코드(t.atk, t.cd, t.ranged …)를 고치지 않는다.
  합성 대상은 owner 가 있는 유닛뿐 (주인이 나간 유닛은 제외).
  ============================================================ ]]

local Shared = require(game:GetService("ReplicatedStorage"):WaitForChild("PalaceShared"))
local Core = require(script.Parent:WaitForChild("PalaceCore"))

local MAX_STAR = 3
local MUL = { 1, 3.3, 10.9 }
local SIZE = { 1, 1.2, 1.4 }
local STAR_COLOR = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(120, 210, 255), Color3.fromRGB(255, 214, 90) }

local function tFor(kind, star)
	local base = Shared.UNITS[kind]
	if star <= 1 then return base end
	return setmetatable({ atk = base.atk * MUL[star] }, { __index = base })
end

local function setStarMarks(u, star)
	local model = u.model
	for _, ch in ipairs(model:GetChildren()) do
		if ch.Name == "StarMark" then ch:Destroy() end
	end
	local sc = model:GetScale()
	local pivot = model:GetPivot()
	for i = 1, star do
		local p = Instance.new("Part")
		p.Name = "StarMark"
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch, p.CanQuery = false, false
		p.Size = Vector3.new(1, 1, 0.3) * sc
		p.Color = STAR_COLOR[star]
		p.Material = Enum.Material.Neon
		p.CFrame = pivot * CFrame.new((i - (star + 1) / 2) * 1.6 * sc, 11 * sc, 0) * CFrame.Angles(0, 0, math.pi / 4)
		p.Parent = model
	end
end

local function merge(a, b, c)
	local star = (a.star or 1) + 1
	for _, x in ipairs({ b, c }) do
		x.dead = true
		if x.model then x.model:Destroy() end
	end
	local base = Shared.UNITS[a.kind]
	a.star = star
	a.t = tFor(a.kind, star)
	a.maxHp = base.hp * MUL[star]
	a.hp = a.maxHp
	pcall(function() a.model:ScaleTo(a.model:GetScale() * SIZE[star] / SIZE[star - 1]) end)
	pcall(setStarMarks, a, star)
	if Core.hooks and Core.hooks.burst then
		Core.hooks.burst(a.x, 4, a.z, STAR_COLOR[star], 24, 9)
	end
	if a.owner then
		Core.notify(a.owner, ("%s ★%d 합성 완성! 체력·공격력 대폭 상승"):format(base.name or a.kind, star), star == MAX_STAR and "gold" or "info")
	end
end

local function scan()
	local groups = {}
	for _, u in ipairs(Core.units) do
		if not u.dead and u.owner and u.model and u.model.Parent then
			local star = u.star or 1
			if star < MAX_STAR then
				local k = u.owner.UserId .. ":" .. u.kind .. ":" .. star
				local g = groups[k]
				if not g then g = {}; groups[k] = g end
				table.insert(g, u)
			end
		end
	end
	for _, g in pairs(groups) do
		while #g >= 3 do
			local a, b, c = table.remove(g), table.remove(g), table.remove(g)
			merge(a, b, c)
		end
	end
end

task.spawn(function()
	while true do
		task.wait(1)
		local ok, err = pcall(scan)
		if not ok then warn("[PalaceDefense] 07_UnitMerge 오류: " .. tostring(err)) end
	end
end)

print("[PalaceDefense] 07_UnitMerge 시작 — 같은 병종 3기 자동 합성 (최대 ★3)")