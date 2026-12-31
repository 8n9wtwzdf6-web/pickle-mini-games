local RS=game:GetService("ReplicatedStorage")
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local S=require(RS:WaitForChild("Siege"))
local Pipe=RS:WaitForChild("SiegeWire")
local input,state=Pipe:WaitForChild("Input"),Pipe:WaitForChild("State")
Players.CharacterAutoLoads=false
local s=S.new()
local windows={}
local epoch=1
local humans=0
local function identity(plr)
	-- Studio multi-client players can have negative test UserIds.
	return plr.UserId>0 and plr.UserId or 100000000000-math.min(0,plr.UserId)
end
local function send(plr)
	local p=S.snapshot(s,identity(plr));p.epoch=epoch
	state:FireClient(plr,p)
end
local function balance()
	humans=0
	for _ in pairs(s.users) do humans+=1 end
end
input.OnServerEvent:Connect(function(plr,action,x,z,held,key)
	if type(action)~="string" then return end
	local u=identity(plr)
	local now=os.clock()
	local w=windows[plr] or {time=now,n=0,join=-math.huge};windows[plr]=w
	if now-w.time>=1 then w.time=now;w.n=0 end
	w.n+=1
	if w.n>40 then return end
	if action=="move" then S.input(s,u,x,z,held,key)
	elseif action=="join" and type(x)=="string" and #x<=12 and S.roles[x] and now-w.join>=.6 then
		w.join=now
		if s.done then
			local old=s;s=S.new();epoch+=1
			-- Claim the requesting player first so an earlier iteration cannot take the requested role or seat.
			S.claim(s,u,x)
			for _,other in ipairs(Players:GetPlayers()) do
				if other~=plr then
					local row=old.users[identity(other)]
					if row then S.claim(s,identity(other),row.role) end
				end
			end
		end
		S.claim(s,u,x);balance();send(plr)
	elseif action=="hello" and w.n<=4 then send(plr) end
end)
Players.PlayerRemoving:Connect(function(plr)
	windows[plr]=nil;S.release(s,identity(plr));balance()
	if humans==0 then s=S.new();epoch+=1 end
end)
local sim,sync=0,0
Run.Heartbeat:Connect(function(dt)
	if humans>0 then
		sim=math.min(.24,sim+dt)
		while sim>=S.rules.tick do
			S.step(s,S.rules.tick)
			sim-=S.rules.tick
		end
	end
	sync+=dt
	if sync>=.083 then
		sync%=.083
		for _,plr in ipairs(Players:GetPlayers()) do send(plr) end
	end
end)
