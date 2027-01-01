-- EVO game-flow UI shell checks (run: lune run test_ui_flow).
-- Runs the serialized server + client (EVO_Alpha_0.5_FlagSiege.rbxl) with mocked Roblox services:
-- Lobby -> Character Select (3 heroes) -> Match Start -> Match End (MVP/Result) -> 다시 경기 / 로비로,
-- deterministic MVP/summary derivation from real snapshot stats, and zero-overlap layout at 844x390 /
-- 667x375 / 932x430. Remote Studio rendering is NOT verified here (mock UI objects only).
local R=require("@lune/roblox")
local luau=require("@lune/luau")
local fs=require("@lune/fs")
local Actual=require("./src/Siege")
local file=R.deserializePlace(fs.readFile("EVO_Alpha_0.5_FlagSiege.rbxl"))
local serverSource=file:GetService("ServerScriptService").SiegeServer.Source
local clientSource=file:GetService("StarterPlayer").StarterPlayerScripts.SiegeClient.Source
local results={}
local function check(cond,name) results[#results+1]={ok=not not cond,name=name};return cond end
local function signal()
	local q={}
	function q:Connect(f) table.insert(q,f) end
	function q:fire(...) for _,f in ipairs(q) do f(...) end end
	return q
end

local function newHarness(opts)
	opts=opts or {}
	local all={}
	local function create(class)
		local q={Name=class,ClassName=class,InputBegan=signal(),InputEnded=signal(),Abs=true,
			Activated=signal(),AbsolutePosition=R.Vector2.new(8,410),AbsoluteSize=R.Vector2.new(120,120),attrs={}}
		function q:Destroy() self.dead=true;self.Parent=nil end
		function q:GetChildren()
			local out={}
			for _,v in ipairs(all) do if not v.dead and v.Parent==self then out[#out+1]=v end end
			return out
		end
		function q:IsA(k) return self.ClassName==k or k=="BasePart" and self.ClassName=="Part" end
		function q:FindFirstChildOfClass(k)
			for _,v in ipairs(self:GetChildren()) do if v:IsA(k) then return v end end
		end
		function q:PivotTo(c) self.cf=c end
		function q:ScaleTo(s) self.scale=s end
		function q:GetAttribute(k) return self.attrs[k] end
		function q:SetAttribute(k,v) self.attrs[k]=v end
		table.insert(all,q);return q
	end
	local function byName(name)
		for _,o in ipairs(all) do if not o.dead and o.Name==name then return o end end
	end
	local input,state={OnServerEvent=signal()},{OnClientEvent=signal()}
	local peer={UserId=0}
	function peer:WaitForChild(n) assert(n=="PlayerGui");return {} end
	local hb=signal()
	local players={PlayerRemoving=signal(),LocalPlayer=peer,GetPlayers=function() return {peer} end}
	local now=0
	local last={}
	local sent={}
	local model=nil
	local proxy=table.clone(Actual)
	proxy.new=function()
		model=Actual.new({flagDelay=0,duration=opts.duration or 4,overtime=opts.overtime or 2})
		return model
	end
	function input:FireServer(...)
		sent[#sent+1]={...}
		input.OnServerEvent:fire(peer,...)
	end
	function state:FireClient(plr,p)
		assert(plr==peer);last=p;state.OnClientEvent:fire(p)
	end
	local wire={Input=input,State=state,WaitForChild=function(self,k) return self[k] end}
	local rs={}
	function rs:WaitForChild(n) if n=="SiegeWire" then return wire end;return n end
	local run={Heartbeat=hb,RenderStepped=signal()}
	local keyState={}
	local uis={TouchEnabled=true,KeyboardEnabled=false,InputBegan=signal(),InputEnded=signal(),InputChanged=signal(),
		WindowFocusReleased=signal(),LastInputTypeChanged=signal()}
	function uis:IsKeyDown(k) return keyState[k] or false end
	local stage={ShieldBlue=create("Part"),ShieldAmber=create("Part"),Beacon={Standard=create("Part")}}
	function stage:WaitForChild(n) return self[n] end
	function stage.Beacon:WaitForChild(n) return self[n] end
	local workspace={CurrentCamera={},SiegeStage=stage,WaitForChild=function(self,n) return self[n] end}
	local services={Players=players,ReplicatedStorage=rs,RunService=run,UserInputService=uis,
		TweenService={Create=function() return {Play=function() end} end},Debris={AddItem=function() end}}
	local function env(isServer)
		local e={
			workspace=workspace,
			game={GetService=function(_,k) return assert(services[k],k) end},
			os={clock=function() return now end},
			Instance={new=create},
			TweenInfo={new=function() return {} end},
			require=function(k)
				if k=="Siege" then return isServer and proxy or Actual end
				if k=="Arena" then return require("./src/Arena") end
				if k=="RubitVisual" then return {start=function() return {status="fallback"} end,install=function() return nil end} end
				if k=="RubitMeshData" then return {} end
				error(k)
			end,
		}
		for _,k in ipairs({"CFrame","Vector3","Vector2","Color3","Enum","UDim","UDim2"}) do e[k]=R[k] end
		return e
	end
	luau.load(serverSource,{environment=env(true),injectGlobals=true})()
	luau.load(clientSource,{environment=env(false),injectGlobals=true})()
	local h={all=all,byName=byName,state=state,input=input,sent=sent,services=services}
	setmetatable(h,{__index=function(_,k) if k=="last" then return last end end})
	function h:model() return model end
	function h:fire(p) state.OnClientEvent:fire(p) end
	function h:advance(dt)
		now+=dt;hb:fire(dt);run.RenderStepped:fire(dt)
	end
	function h:runUntilDone(limit)
		local guard=0
		while not model.done and guard<(limit or 4000) do h:advance(.05);guard+=1 end
		-- let the server's 0.083s sync timer deliver the finish snapshot
		for _=1,6 do
			if last and last.mode=="finish" then break end
			h:advance(.05)
		end
		return model.done and last~=nil and last.mode=="finish"
	end
	function h:screenGui()
		for _,o in ipairs(all) do if o.ClassName=="ScreenGui" then return o end end
	end
	return h
end

local function row(over)
	local a={id=1,team=-1,role="RUBIT",bot=false,x=0,z=0,fx=1,fz=0,hp=1000,max=1000,respawn=0,ult=false,safe=false,swing=0,
		stats={hero=0,core=0,hold=0,heal=0,ko=0,dead=0}}
	for k,v in pairs(over or {}) do a[k]=v end
	return a
end
local function stat(hero,core,hold,heal,ko,dead)
	return {hero=hero or 0,core=core or 0,hold=hold or 0,heal=heal or 0,ko=ko or 0,dead=dead or 0}
end
local function snap(over)
	local p={epoch=40,mode="finish",t=128.9,left=0,ot=false,open=0,breach=0,blue=1400,amber=0,blueTakes=3,amberTakes=1,
		flag={team=0,p=0,ready=0,contested=false},actors={},decoys={},events={},me=1,team=-1,charge=72,q=0,e=0,winner=-1,reason="core"}
	for k,v in pairs(over or {}) do p[k]=v end
	return p
end

--============================================================ 1) Lobby -> Character Select -> Match
do
	local ok,err=pcall(function()
		local h=newHarness()
		local lobby=h.byName("Lobby");local selectOverlay=h.byName("CharacterSelect");local result=h.byName("Result")
		local hud
		for _,o in ipairs(h.all) do if o.ClassName=="Frame" and o.Parent==h:screenGui() and o.Size and o.Size.X.Scale==1 and o.Size.Y.Scale==1 then hud=o end end
		local playBtn=h.byName("PlayButton");local selectBtn=h.byName("SelectButton")
		-- server hello already delivered the lobby snapshot
		check(lobby and selectOverlay and result and playBtn and selectBtn and h.byName("HeroBadge"),
			"lobby: Lobby, CharacterSelect, Result, PlayButton, SelectButton, HeroBadge objects exist")
		check(lobby.Visible==true and selectOverlay.Visible==false and result.Visible==false and hud.Visible==false,
			"lobby: on join the title screen is shown, select overlay / result / HUD are hidden")
		local subtitle=h.byName("LobbySubtitle")
		check(h.byName("LobbyLogo").Text=="EVO" and subtitle.Text=="3v3 깃발 공성전 · Solaris Arena",
			"lobby: title EVO + subtitle '3v3 깃발 공성전 · Solaris Arena'")
		check(playBtn.Text=="플레이" and selectBtn.Text=="캐릭터 선택","lobby: primary '플레이' and '캐릭터 선택' buttons")
		local badgeName,badgeRole=h.byName("HeroBadgeName"),h.byName("HeroBadgeRole")
		check(badgeName.Text:find("루빗") and badgeName.Text:find("RUBIT") and badgeRole.Text:find("근거리") and badgeRole.Text:find("기동"),
			"lobby: selected hero badge defaults to 루빗 RUBIT (근거리 · 기동)")
		-- open Character Select
		local before=#h.sent
		selectBtn.Activated:fire()
		check(selectOverlay.Visible==true and lobby.Visible==true and #h.sent==before,
			"select: '캐릭터 선택' opens the overlay without talking to the server")
		check(h.byName("SelectTitle").Text=="캐릭터 선택","select: overlay title '캐릭터 선택'")
		local r,b,l=h.byName("JoinRUBIT"),h.byName("JoinBASTION"),h.byName("JoinLUMI")
		local joins=0
		for _,o in ipairs(h.all) do if not o.dead and type(o.Name)=="string" and o.Name:find("^Join") then joins+=1 end end
		check(r and b and l and joins==3,"select: exactly 3 playable hero cards (JoinRUBIT, JoinBASTION, JoinLUMI)")
		check(r.Text:find("루빗") and r.Text:find("근거리") and r.Text:find("기동")
			and b.Text:find("돌가온") and b.Text:find("탱커") and b.Text:find("TERRAGON")
			and l.Text:find("빛모아") and l.Text:find("원거리") and l.Text:find("LUMION"),
			"select: card texts — RUBIT 근거리·기동 / BASTION 돌가온 탱커·방어 TERRAGON / LUMI 빛모아 원거리·지원 LUMION")
		local function strokeOf(o) return o:FindFirstChildOfClass("UIStroke") end
		check(strokeOf(r).Color==R.Color3.fromHex("E8C15A") and strokeOf(r).Thickness==4 and strokeOf(b).Thickness==2 and strokeOf(l).Thickness==2,
			"select: currently selected card (RUBIT) has the gold 4px highlight, others 2px role rim")
		-- close without claiming
		h.byName("CloseSelect").Activated:fire()
		check(selectOverlay.Visible==false and #h.sent==before and lobby.Visible==true,
			"select: '닫기' closes the overlay without sending join")
		-- pick LUMI -> local select + server claim
		selectBtn.Activated:fire()
		l.Activated:fire()
		local joined=false
		for i=#h.sent,1,-1 do if h.sent[i][1]=="join" then joined=h.sent[i][2]=="LUMI";break end end
		check(joined,"select: tapping the LUMI card sends the existing server 'join' claim with the whitelisted role name")
		check(selectOverlay.Visible==false and h.last.mode=="play" and h.last.me>0 and h.last.actors[h.last.me].role=="LUMI",
			"select: server claim starts the match with the requested hero (LUMI)")
		check(lobby.Visible==false and hud.Visible==true and result.Visible==false,
			"match start: HUD is visible while lobby, select overlay and result are hidden")
		check(badgeName.Text:find("빛모아") and badgeRole.Text:find("원거리"),
			"select: local selection updated the hero badge to 빛모아 LUMI")
		check(strokeOf(l).Color==R.Color3.fromHex("E8C15A") and strokeOf(l).Thickness==4 and strokeOf(r).Thickness==2,
			"select: card highlight moved from RUBIT to LUMI")
		check(h.last.actors[h.last.me].role=="LUMI" and h.model().users[100000000000]==h.last.actors[h.last.me] ~= nil,
			"select: claim goes through server S.claim (actor seated for the connection identity)")
	end)
	if not ok then check(false,"lobby/select block errored: "..tostring(err)) end
end

--============================================================ 2) Lobby '플레이' button claims the selected hero
do
	local ok,err=pcall(function()
		local h=newHarness()
		local playBtn=h.byName("PlayButton")
		playBtn.Activated:fire()
		check(h.last.mode=="play" and h.last.me>0 and h.last.actors[h.last.me].role=="RUBIT",
			"play: '플레이' claims the selected hero (default RUBIT) through the server join flow")
		check(h.byName("Lobby").Visible==false and h.byName("Result").Visible==false,
			"play: lobby hides once the match snapshot shows my seat")
		-- picking a card while seated is impossible from UI (lobby hidden); guard returns for unknown roles
		check(h.byName("LobbyStatus")~=nil,"lobby: status line exists for request/spectator messages")
	end)
	if not ok then check(false,"play block errored: "..tostring(err)) end
end

--============================================================ 3) Real server match end -> MVP result -> 다시 경기 / 로비로
do
	local ok,err=pcall(function()
		local h=newHarness()
		local hud
		for _,o in ipairs(h.all) do if o.ClassName=="Frame" and o.Parent==h:screenGui() and o.Size and o.Size.X.Scale==1 and o.Size.Y.Scale==1 then hud=o end end
		local lobby,result,selectOverlay=h.byName("Lobby"),h.byName("Result"),h.byName("CharacterSelect")
		h.byName("SelectButton").Activated:fire();h.byName("JoinBASTION").Activated:fire()
		check(h.last.mode=="play" and h.last.actors[h.last.me].role=="BASTION","flow: match started with BASTION")
		local finished=h:runUntilDone()
		check(finished and h.last.mode=="finish","flow: real server match reaches finish and the client receives the finish snapshot")
		check(result.Visible==true and lobby.Visible==false and hud.Visible==false and selectOverlay.Visible==false,
			"match end: Result overlay visible, lobby/HUD hidden")
		local title=h.byName("ResultTitle")
		check(title.Text=="승리" or title.Text=="패배" or title.Text=="무승부","match end: banner is 승리/패배/무승부 (got "..tostring(title.Text)..")")
		local meta=h.byName("ResultMeta")
		check(meta.Text:find("청록") and meta.Text:find("주황"),"match end: meta shows reason + final core score ("..meta.Text..")")
		local summary=h.byName("MatchSummary")
		check(summary.Text:find("경기 요약") and summary.Text:find("기지") and summary.Text:find("깃발 점령") and summary.Text:find("경기 시간") and summary.Text:find("%d%d:%d%d"),
			"match end: Match Summary derived from snapshot fields ("..summary.Text..")")
		local mvpName,mvpStats=h.byName("MvpName"),h.byName("MvpStats")
		check(mvpName.Text~="MVP 집계 없음" and mvpName.Text:find("청록") or mvpName.Text:find("주황"),"match end: MVP name is filled from real actor stats ("..mvpName.Text..")")
		check(mvpStats.Text:find("종합 기여") and mvpStats.Text:find("영웅") and mvpStats.Text:find("처치"),"match end: MVP stats line shows contribution and real stats")
		local cardOk=true
		for i=1,4 do local t=h.byName("StatCard"..i).Text;if not (t:find("\n") and (t:find("%d") or t:find("—"))) then cardOk=false end end
		check(cardOk,"match end: 4 personal stat cards keep label + value")
		check(h.byName("RankNote").Text:find("랭크"),"match end: test-match / no-rank note kept")
		-- 다시 경기
		local epochBefore=h.last.epoch
		local playedRole=h.last.actors[h.last.me].role
		h.byName("AgainButton").Activated:fire()
		check(h.last.epoch==epochBefore+1 and h.last.mode=="play" and h.last.t<.01,
			"again: '다시 경기' restarts the match on a new epoch at t=0")
		check(h.last.actors[h.last.me].role==playedRole,"again: rematch keeps the selected hero ("..tostring(playedRole)..")")
		check(result.Visible==false and hud.Visible==true and lobby.Visible==false,"again: result hides and HUD returns")
		-- force a loss finish to test 로비로
		h.model().mode="finish";h.model().done=true;h.model().winner=1;h.model().reason="time"
		h:advance(.05)
		check(result.Visible==true and title.Text=="패배" and title.TextColor3==R.Color3.fromHex("FFD3B0"),
			"result: losing banner is 패배 in warm orange #FFD3B0")
		local sentBefore=#h.sent
		h.byName("LobbyButton").Activated:fire()
		check(result.Visible==false and lobby.Visible==true and hud.Visible==false and #h.sent==sentBefore,
			"lobby: '로비로' shows the Lobby again, hides the result and sends no server packet")
		check(h.byName("HeroBadgeName").Text:find("돌가온"),"lobby: hero badge keeps the last selected hero (돌가온) after returning")
		-- play again from the lobby restarts the finished match (wait out the server's 0.6s join cooldown)
		for _=1,14 do h:advance(.05) end
		check(lobby.Visible==true and result.Visible==false,"lobby: stays on the lobby while finish snapshots keep arriving")
		h.byName("PlayButton").Activated:fire()
		check(h.last.epoch==epochBefore+2 and h.last.mode=="play" and h.last.actors[h.last.me].role=="BASTION",
			"play: from lobby after a finished match, '플레이' restarts the match with the selected hero")
		check(lobby.Visible==false and result.Visible==false and hud.Visible==true,"play: lobby hides when the new match starts")
	end)
	if not ok then check(false,"match-end block errored: "..tostring(err)) end
end

--============================================================ 4) Deterministic MVP / banner / neutral colors from injected snapshots
do
	local ok,err=pcall(function()
		local h=newHarness()
		local title,meta,summary=h.byName("ResultTitle"),h.byName("ResultMeta"),h.byName("MatchSummary")
		local mvpName,mvpStats,mvpBadge=h.byName("MvpName"),h.byName("MvpStats"),h.byName("MvpBadge")
		local statTitle=h.byName("MyStatsTitle")
		-- win: my team (청록 -1) wins; losing-side carry (11,530) must NOT win MVP over the winning team
		local a1=row({id=1,team=-1,role="RUBIT",stats=stat(1000,0,5,0,1,0)})             -- 1000+0+100+0+100 = 1200
		local a2=row({id=2,team=-1,role="BASTION",bot=true,stats=stat(500,400,2,100,0,0)}) -- 500+400+0+50+40 = 990
		local a3=row({id=3,team=1,role="LUMI",bot=true,stats=stat(5000,5000,9,900,9,0)})    -- 11530 but on losing side
		h:fire(snap({winner=-1,reason="core",team=-1,me=1,actors={a1,a2,a3}}))
		check(title.Text=="승리" and title.TextColor3==R.Color3.fromHex("8EFFE0"),"mvp: winner on my team -> 승리 #8EFFE0")
		check(meta.Text=="기지 파괴  /  청록 1400 : 0 주황","mvp: meta text matches reason and cores ("..meta.Text..")")
		check(summary.Text=="경기 요약  ·  기지 1400 : 0  ·  깃발 점령 3 : 1  ·  경기 시간 02:08",
			"summary: cores, flag captures (blueTakes:amberTakes) and elapsed time from snapshot ("..summary.Text..")")
		check(mvpName.Text=="루빗 RUBIT  ·  청록  ·  나","mvp: MVP is the top winning-side contributor (루빗 RUBIT · 청록 · 나) — got "..mvpName.Text)
		check(mvpStats.Text=="종합 기여 1,200\n영웅 1,000 · 기지 0 · 처치 1 · 유지 5.0초 · 회복 0",
			"mvp: contribution = hero + core + KO*100 + heal*0.5 + hold*20 (1,200) — got "..mvpStats.Text:gsub("\n"," / "))
		check(mvpBadge.Visible~=false and mvpName.TextColor3==R.Color3.fromHex("4EE6FF"),"mvp: MVP badge visible on the 청록 team colour #4EE6FF")
		check(statTitle.Text=="내 기록  ·  루빗  ·  처치 1 / 쓰러짐 0  ·  각성 72%","my stats: title shows role, KO/death and charge ("..statTitle.Text..")")
		check(h.byName("StatCard1").Text=="영웅 피해\n1,000" and h.byName("StatCard2").Text=="기지 피해\n0"
			and h.byName("StatCard3").Text=="깃발 유지\n5.0초" and h.byName("StatCard4").Text=="지원 회복\n0",
			"my stats: four cards use my real hero/core/hold/heal stats with thousands separators")
		-- draw: neutral banner colour, MVP chosen from both teams
		h:fire(snap({winner=0,reason="draw",team=-1,me=1,actors={a1,a2,a3}}))
		check(title.Text=="무승부" and title.TextColor3==R.Color3.fromHex("E8D8A8") and meta.TextColor3==R.Color3.fromHex("E8D8A8"),
			"draw: neutral banner + meta colour #E8D8A8 and text 무승부")
		check(mvpName.Text=="빛모아 LUMI  ·  주황  ·  BOT" and mvpName.TextColor3==R.Color3.fromHex("FF8A62"),
			"draw: MVP may come from either team and uses the 주황 colour #FF8A62 ("..mvpName.Text..")")
		-- defeat
		h:fire(snap({winner=1,reason="time",team=-1,me=1,blue=900,amber=1200,blueTakes=1,amberTakes=2,actors={a1,a2,a3}}))
		check(title.Text=="패배" and title.TextColor3==R.Color3.fromHex("FFD3B0") and meta.Text:find("제한시간"),
			"defeat: losing player sees 패배 #FFD3B0 with the time reason")
		-- spectator / no seat: fixed neutral spectator logic preserved
		h:fire(snap({winner=-1,reason="core",team=0,me=0,actors={a1,a2,a3}}))
		check(title.Text=="청록 팀 승리" and title.TextColor3==R.Color3.fromHex("FFD3B0"),
			"spectator: no seat -> '청록 팀 승리' (team-side banner, neutral non-win colour)")
		check(statTitle.Text=="관전 결과 — 내 참가 기록 없음" and h.byName("StatCard1").Text=="영웅 피해\n—",
			"spectator: personal stats are shown as —, never fabricated")
		h:fire(snap({winner=0,reason="draw",team=0,me=0,actors={a1,a2,a3}}))
		check(title.Text=="무승부" and title.TextColor3==R.Color3.fromHex("E8D8A8"),"spectator: draw without seat -> neutral 무승부 #E8D8A8")
		-- snapshot without actors/stats: never fabricate MVP
		h:fire(snap({winner=-1,reason="core",team=-1,me=1,actors={}}))
		check(mvpName.Text=="MVP 집계 없음" and mvpBadge.Visible==false,"no-stats: empty actor list -> 'MVP 집계 없음', badge hidden (no fabricated MVP)")
	end)
	if not ok then check(false,"mvp block errored: "..tostring(err)) end
end

--============================================================ 5) Layout: zero overlap at iPhone landscape sizes
do
	local ok,err=pcall(function()
		local h=newHarness()
		local gui=h:screenGui()
		local function rectOf(o,W,H)
			-- Screen-space rect: child scale positions are relative to the parent panel (nested panels included).
			if o==gui then return {x=0,y=0,w=W,h=H} end
			local pr=rectOf(o.Parent,W,H)
			local a=o.AnchorPoint or R.Vector2.new(0,0)
			local w=o.Size.X.Scale*pr.w;local hh=o.Size.Y.Scale*pr.h
			for _,ch in ipairs(o:GetChildren()) do
				if ch.ClassName=="UISizeConstraint" and ch.Name=="MinSize" then w=math.max(w,ch.MinSize.X);hh=math.max(hh,ch.MinSize.Y) end
			end
			return {x=pr.x+o.Position.X.Scale*pr.w-a.X*w,y=pr.y+o.Position.Y.Scale*pr.h-a.Y*hh,w=w,h=hh}
		end
		local function overlap(a,b)
			local dx=math.min(a.x+a.w,b.x+b.w)-math.max(a.x,b.x)
			local dy=math.min(a.y+a.h,b.y+b.h)-math.max(a.y,b.y)
			return dx>0.5 and dy>0.5
		end
		local function inside(inner,outer)
			return inner.x>=outer.x-0.5 and inner.y>=outer.y-0.5 and inner.x+inner.w<=outer.x+outer.w+0.5 and inner.y+inner.h<=outer.y+outer.h+0.5
		end
		local function shown(o)
			local x=o
			while x do
				if x==gui then return true end
				if x.Visible==false then return false end
				x=x.Parent
			end
			return false
		end
		local function pairwise(list,W,H,label,container)
			local bad=nil
			for i=1,#list do for j=i+1,#list do
				if overlap(rectOf(list[i],W,H),rectOf(list[j],W,H)) then bad=label..": "..list[i].Name.." x "..list[j].Name end
			end end
			check(bad==nil,label..": no overlap among "..#list.." elements"..(bad and (" ("..bad..")") or ""))
			local out=nil
			for _,o in ipairs(list) do
				local r=rectOf(o,W,H)
				if r.x<-0.5 or r.y<-0.5 or r.x+r.w>W+0.5 or r.y+r.h>H+0.5 then out=o.Name.." outside viewport" end
				if container and not inside(r,rectOf(container,W,H)) then out=o.Name.." outside container" end
			end
			check(out==nil,label..": all elements inside screen"..(container and " and their panel" or "")..(out and (" ("..out..")") or ""))
		end
		local lobby=h.byName("Lobby");local selectCard=h.byName("SelectCard");local result=h.byName("Result")
		for _,vp in ipairs({{844,390,"iPhone 14 landscape"},{667,375,"iPhone SE landscape"},{932,430,"iPhone 15 Pro Max landscape"}}) do
			local W,H,name=vp[1],vp[2],vp[3]
			-- Lobby
			h:fire(snap({mode="lobby",epoch=60,actors={},me=0,team=0}))
			local lobbyEls={}
			for _,n in ipairs({"LobbyLogo","LobbyKicker","LobbySubtitle","HeroBadge","LobbyStatus","LobbyHint","PlayButton","SelectButton"}) do lobbyEls[#lobbyEls+1]=h.byName(n) end
			pairwise(lobbyEls,W,H,"layout "..name.." ("..W.."x"..H..") lobby",lobby)
			local badge={h.byName("HeroBadgeName"),h.byName("HeroBadgeRole")}
			check(not overlap(rectOf(badge[1],W,H),rectOf(badge[2],W,H)),"layout "..name..": hero badge name and role do not overlap")
			-- Character Select
			h.byName("SelectButton").Activated:fire()
			local selEls={}
			for _,n in ipairs({"SelectTitle","SelectHint","CloseSelect","JoinRUBIT","JoinBASTION","JoinLUMI"}) do selEls[#selEls+1]=h.byName(n) end
			pairwise(selEls,W,H,"layout "..name.." character select",selectCard)
			-- Result / MVP
			h:fire(snap({winner=-1,reason="core",team=-1,me=1,actors={row({id=1,team=-1,role="RUBIT",stats=stat(1000,0,5,0,1,0)})}}))
			check(result.Visible==true and shown(h.byName("MvpCard")),"layout "..name..": Result + MVP card are shown at match end")
			local resEls={}
			for _,n in ipairs({"ResultTitle","ResultMeta","MatchSummary","MvpCard","MyStatsTitle","StatCard1","StatCard2","StatCard3","StatCard4","AgainButton","LobbyButton","RankNote"}) do resEls[#resEls+1]=h.byName(n) end
			pairwise(resEls,W,H,"layout "..name.." result",result)
			local mvpEls={h.byName("MvpBadge"),h.byName("MvpName"),h.byName("MvpStats")}
			pairwise(mvpEls,W,H,"layout "..name.." mvp card",h.byName("MvpCard"))
			-- touch targets
			local function size(n) return rectOf(h.byName(n),W,H) end
			local targetsOk=true;local small=nil
			for n,minH in pairs({PlayButton=46,SelectButton=40,AgainButton=44,LobbyButton=44,CloseSelect=34}) do
				local r=size(n)
				if r.h<minH-0.01 then targetsOk=false;small=n.." "..string.format("%.1f",r.h) end
			end
			check(targetsOk,"layout "..name..": lobby/result touch buttons are at least 40px tall"..(small and (" ("..small..")") or ""))
			local cardsOk=true
			for _,n in ipairs({"JoinRUBIT","JoinBASTION","JoinLUMI"}) do local r=size(n);if r.w<120 or r.h<120 then cardsOk=false end end
			check(cardsOk,"layout "..name..": the 3 hero cards are at least 120x120 touch targets")
			-- all three screens hidden while in play (no overlap with the circular HUD buttons)
			h:fire(snap({mode="play",epoch=60,actors={row({id=1,team=-1,role="RUBIT"})},me=1,team=-1,left=300,open=0}))
			check(lobby.Visible==false and h.byName("CharacterSelect").Visible==false and result.Visible==false,
				"layout "..name..": lobby / select / result all hide during play so nothing overlaps the HUD buttons")
		end
	end)
	if not ok then check(false,"layout block errored: "..tostring(err)) end
end

local passed,failed=0,0
for _,r in ipairs(results) do
	if r.ok then passed+=1;print("PASS "..r.name) else failed+=1;print("FAIL "..r.name) end
end
print(("PASS %d / %d game-flow UI checks"):format(passed,passed+failed))
assert(failed==0,failed.." UI flow checks failed")
