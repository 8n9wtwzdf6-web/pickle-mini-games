-- Executes the delivered server and client source with mocked Roblox services and real Lune datatypes.
local R=require("@lune/roblox")
local luau=require("@lune/luau")
local fs=require("@lune/fs")
local Actual=require("./src/Siege")
local function signal()
	local q={}
	function q:Connect(f) table.insert(q,f) end
	function q:fire(...) for _,f in ipairs(q) do f(...) end end
	return q
end
local file=R.deserializePlace(fs.readFile("EVO_Alpha_0.5_FlagSiege.rbxl"))
local serverSource=file:GetService("ServerScriptService").SiegeServer.Source
local clientSource=file:GetService("StarterPlayer").StarterPlayerScripts.SiegeClient.Source
local function inspect(mobile)
	local all={}
	local function create(class)
		local q={Name=class,ClassName=class,InputBegan=signal(),InputEnded=signal(),Abs=true,
			Activated=signal(),AbsolutePosition=R.Vector2.new(8,410),AbsoluteSize=R.Vector2.new(120,120)}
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
		table.insert(all,q);return q
	end
	local function byName(name)
		for _,o in ipairs(all) do if not o.dead and o.Name==name then return o end end
		error("Missing GUI: "..name)
	end
	local input,state={OnServerEvent=signal()},{OnClientEvent=signal()}
	local peer={UserId=0}
	function peer:WaitForChild(n) assert(n=="PlayerGui");return {} end
	local h=signal()
	local players={PlayerRemoving=signal(),LocalPlayer=peer,GetPlayers=function() return {peer} end}
	local now=0
	local last={}
	local model
	local proxy=table.clone(Actual)
	proxy.new=function()
		model=Actual.new({flagDelay=0})
		return model
	end
	function input:FireServer(...) input.OnServerEvent:fire(peer,...) end
	function state:FireClient(plr,p)
		assert(plr==peer);last=p;state.OnClientEvent:fire(p)
	end
	local wire={Input=input,State=state,WaitForChild=function(self,k) return self[k] end}
	local rs={WaitForChild=function(_,n) return n end}
	function rs:WaitForChild(n) if n=="SiegeWire" then return wire end;return n end
	local run={Heartbeat=h,RenderStepped=signal()}
	local keyState={}
	local uis={TouchEnabled=mobile,KeyboardEnabled=not mobile,InputBegan=signal(),InputEnded=signal(),InputChanged=signal(),WindowFocusReleased=signal(),LastInputTypeChanged=signal()}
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
	local function tick(n)
		for _=1,n do
			now+=.05;h:fire(.05);run.RenderStepped:fire(.05)
		end
	end
	luau.load(serverSource,{environment=env(true),injectGlobals=true})()
	luau.load(clientSource,{environment=env(false),injectGlobals=true})()
	assert(players.CharacterAutoLoads==false and last.mode=="lobby")
	byName("JoinRUBIT").Activated:fire()
	tick(3);assert(last.mode=="play" and last.me>0 and #last.actors==6)
	local a=model.actors[last.me];local init=a.x
	if mobile then
		local pad
		for _,o in ipairs(all) do if o.ClassName=="Frame" and o.AbsoluteSize and o.Position and o.Position.X.Scale>.015 and o.Position.X.Scale<.017 then pad=o;break end end
		assert(pad)
		local i={UserInputType=R.Enum.UserInputType.Touch,Position=R.Vector3.new(126,470,0)}
		pad.InputBegan:fire(i);tick(5);assert(a.x>init+.5)
		uis.InputEnded:fire(i)
	else
		keyState[R.Enum.KeyCode.D]=true;tick(5);assert(a.x>init+.5)
		keyState[R.Enum.KeyCode.D]=false
	end
	for _,v in ipairs(model.actors) do if v~=a then v.x=45*v.team;v.z=32;v.hp=0;v.deadUntil=now+50 end end
	a.x,a.z,a.safe=0,0,0
	model.flag.p=5.97;model.flag.team=a.team
	tick(3)
	assert(model.open==-a.team and stage.ShieldAmber.Transparency==1 and byName("Objective").Text:find("보호막 해제"))
	a.x,a.z=61,0;model.cores[1]=50
	if mobile then byName("ActionF").Activated:fire()
	else uis.InputBegan:fire({KeyCode=R.Enum.KeyCode.F,UserInputType=R.Enum.UserInputType.Keyboard},false) end
	tick(3)
	assert(last.mode=="finish" and last.winner==-1 and last.actors[a.id].stats.core==50)
	assert(last.reason=="core")
	print("PASS serialized server/client: start, 3v3 seats, move, flag HUD, shield state, F damage, results ("..(mobile and "touch" or "PC")..")")
end
inspect(false)
inspect(true)
