-- Shared procedural art, no external asset IDs.
return function(R)
	local V, C, I, E, K = R.Vector3, R.CFrame, R.Instance, R.Enum, R.Color3
	local v, c = V.new, C.new
	local function rot(x, y, z)
		return C.Angles(math.rad(x), math.rad(y), math.rad(z))
	end
	local cyan, orange, white, gold, dark = "1CDEFF", "FF843D", "F4F6FE", "FFCC56", "132746"
	local A = {}
	function A.part(parent, name, color, size, cf, shape, glow)
		local p = I.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Color = K.fromHex(color)
		p.Material = glow and E.Material.Neon or E.Material.SmoothPlastic
		if shape == "Ball" and (size.X ~= size.Y or size.X ~= size.Z) then
			-- Explicit ellipsoids retain the length of ears, scarf and leaves.
			local mesh = I.new("SpecialMesh")
			mesh.MeshType = E.MeshType.Sphere
			mesh.Parent = p
		else
			p.Shape = E.PartType[shape or "Block"]
		end
		p.Size = size
		p.CFrame = cf
		p.CastShadow = not glow
		p.Parent = parent
		return p
	end
	local P = A.part
	function A.disc(f, name, color, x, y, z, r, h, lit)
		return P(f, name, color, v(h, r * 2, r * 2), c(x, y, z) * rot(0, 0, 90), "Cylinder", lit)
	end
	local D = A.disc
	function A.ring(f, col, x, y, z, r, n, w)
		for i = 1, n do
			P(
				f,
				"Arc",
				col,
				v(2 * r * math.tan(math.pi / n) + 0.05, 0.16, w or 0.32),
				c(x, y, z) * rot(0, i * 360 / n, 0) * c(0, 0, r),
				nil,
				true
			)
		end
	end
 function A.core(f)
  local sun=P(f,"Sun","FF8D08",v(6.8,6.8,6.8),c(0,7,0),"Ball",true)
  local paths={}
  for j=1,3 do
   local r=6.3+j*1.51
   for i=1,36 do
    local m=rot(0,j*60,j==3 and 17 or 56)*rot(0,i*10,0)*c(0,0,r)
    local part=P(f,"Orbit",j==3 and "FFEF96" or "FFB024",v(r*.177,.17,.19),c(0,7,0)*m,nil,true)
    table.insert(paths,{part,m})
   end
  end
  return sun,paths
 end
 function A.details()
  local rows={}
  for _,s in {-1,1} do
   table.insert(rows,{s<0 and 50 or 51,104*s,.37,-2.6,0,.91})
   for _,l in {-1,1} do
    for _,x in {32,64} do table.insert(rows,{48,x*s,.14,(x==32 and 12 or 20)*l,s*l*18,x==32 and .86 or 1.03}) end
    for _,x in {24,58,86} do table.insert(rows,{49,x*s,.15,(x==58 and 8 or 21)*l,22*s*l,x==58 and .85 or 1}) end
    for j=1,5 do
     local x=9+j*18
     table.insert(rows,{53,x*s,-5.9,l*(52-math.max(0,x-64)*.34),17*j,.91+.16*(j%3)})
    end
   end
   for j=-2,2 do table.insert(rows,{52,j*56,-14,(s==1 and 152 or -90),15*j,.8+.12*(j%2)}) end
  end
  return rows
 end
 function A.detailId(n,x)
  if n=="Prism" or n=="Shard" then return x<0 and 50 or 51 end
  return ({Reeds=49,Tower=52,Window=52,Crag=53})[n]
 end
 function A.map(f)
  local ivory,brass,ink,turf,sea="FFF1D6","DF9B41","233960","57A735","005577"
  local function block(n,k,x,y,z,w,h,d,a,g)
   return P(f,n,k,v(w,h,d),c(x,y,z)*rot(0,a or 0,0),nil,g)
  end
  local function orb(n,k,x,y,z,w,h,d,g)
   return P(f,n,k,v(w,h,d),c(x,y,z),"Ball",g)
  end
  local function arc(n,k,x,y,z,r,h,d,start,stop,count,g)
   local step=(stop-start)/count
   for i=1,count do
    local a=start+(i-.5)*step
    P(f,n,k,v(2*r*math.tan(math.rad(step)/2)+.04,h,d),c(x,y,z)*rot(0,a,0)*c(0,0,r),nil,g)
   end
  end
  local function ring(k,x,y,z,r,w,g)
   arc("Filigree",k,x,y,z,r,.085,w,0,360,r>12 and 48 or 24,g)
  end
  local function garden(x,z,dy)
   for j=0,4 do
    local t=j*2.4
    local X,Z=x+2.6*math.cos(t),z+2.1*math.sin(t)
    orb("Hedge",({"218451","54AA33","90CE38"})[j%3+1],X,dy+.54,Z,3.9,2.35,3.25)
    orb("Bloom",j%2==0 and "FFE893" or "FFF4FE",X+.51,dy+1.61,Z,.66,.47,.65)
   end
  end
  local function capsule(y,h,r,k,n)
   block(n,k,0,y,0,128,h,2*r)
   for _,s in {-1,1} do D(f,n,k,64*s,y-.018,0,r,h) end
  end
  capsule(-7.8,6,53,ink,"Hull")
  capsule(-4,6.5,57,"8391AB","Hull")
  capsule(-1.2,2,58,brass,"Belt")
  capsule(-.37,.74,57.6,"FAE4CD","Promenade")
  capsule(.043,.067,28,turf,"Garden")
  for _,s in {-1,1} do
   local col=s<0 and "19DEFF" or "FF7621"
   local x=64*s
   for _,q in {{58,1.2,2.8,1.6,ivory},{57,2.62,.21,.64,brass},{55,.07,.1,.48,brass},{53,.065,.08,.17,"FFCC63"},{28,.094,.09,.46,brass},{58,-3.8,.52,.43,col},{56,-7,.83,1.6,ink}} do
    arc("Crown",q[5],x,q[2],0,q[1],q[3],q[4],s==1 and 0 or 180,s==1 and 180 or 360,40,q[5]==col)
    block("Railing",q[5],0,q[2],s*q[1],128,q[3],q[4],0,q[5]==col)
   end
   for j=-7,7 do
    local a=90*s+j*11
    local X,Z=x+56*math.sin(math.rad(a)),56*math.cos(math.rad(a))
    block("Buttress",ivory,X,-3,Z,2.6,10,4,a)
    if math.abs(j)>1 then garden(X,Z,1.46) end
    block("Joint","D6B8A4",x+40.7*math.sin(math.rad(a)),.024,40.7*math.cos(math.rad(a)),.085,.04,25,a)
   end
   for j=-9,9 do block("Joint","D7BDA7",j*7,.024,41*s,.073,.04,25) end
   for _,lane in {-1,1} do
    local z=lane*40
    for j=1,4 do
     local xx=s*(j*15+1)
     for _,v1 in {-1,1} do block("Sprint",col,xx,.098,z+v1*1.1,.42,.07,2.8,s*v1*32,true) end
    end
    for _,xx in {44,77} do
     D(f,"Camp","F2D4A0",s*xx,.096,lane*(xx==44 and 17 or 15),7.36,.088)
     D(f,"Camp",ivory,s*xx,.14,lane*(xx==44 and 17 or 15),6.79,.068)
    end
    for _,xx in {29,59,87} do
     local Z=lane*(xx==59 and 9 or 21)
     for j=-3,3 do
      for k=-1,1 do
       local h=1.55+(j*j+3*k+12)%5*.48
       P(f,"Reeds",({"1A9467","41C784","91E652"})[(j+k)%3+1],v(1.04,h,.93),c(s*(xx==29 and 24 or xx)+j*1.1,h/2,Z+k*1.03)*rot(k*11,13*j,j*5))
      end
     end
    end
    for _,xx in {32,64} do
     local X,Z=s*xx,lane*(xx==32 and 11 or 21)
     garden(X,Z,0)
     local a=lane==1 and 0 or 180
     arc("Bench",ivory,X,1,Z,5.3,2,1.36,a-62,a+62,7)
     arc("BenchCap",brass,X,2.07,Z,5.3,.19,1.43,a-62,a+62,7)
    end
    local X,Z=65*s,59*lane
    local frame=c(X,lane==1 and -9 or 0,Z)*rot(0,s*lane*13,0)
    local function stand(n,k,a,b,d,w,h,l,g)
     P(f,n,k,v(w,h,l),frame*c(a,b,d*lane),nil,g)
    end
    stand("Tribune",ink,0,1,3,39,7,10)
    for j=0,3 do
     stand("Tier","506E98",0,3+j*.84,j*1.65-3,38,.88,1.67)
     for k=-10,10 do stand("Fans",({col,"FFF4D2","F9B939","3187D9","FF9787"})[(k*7+j*j)%5+1],k*1.71,3.71+j*.84,j*1.65-3,1.1,.76,1.1) end
    end
    stand("Jumbotron",brass,0,9,5,38,9.3,1.7)
    stand("Panel",s<0 and "1546A1" or "AF3824",0,9,5+lane,36,8,.44)
    for _,side in {-1,1} do
     for j=1,3 do
      P(f,"Wing",j==1 and ivory or col,v(9-j,1.16,.38),frame*c(side*(9-j*1.5),12-j*1.55,5*lane+1.36)*rot(0,0,side*17),nil,true)
     end
     stand("Spire",ivory,side*18.5,5.2,3,1.67,15,3)
    end
    P(f,"Crest","FFF296",v(4.3,4.3,.65),frame*c(0,9,5*lane+1.5)*rot(0,0,45),nil,true)
    stand("Roof",ivory,0,14,4,41,1.17,3)
    stand("Strip",col,0,13.42,4+lane*3,39,.34,.45,true)
    for j=1,4 do garden(s*(j*8+8),lane*56,1.2) end
    for j=-2,2 do stand("Lightbar","FFEB90",j*6,13.62,4+lane*1.88,4.7,.48,.42,true) end
    for _,side in {-1,1} do
     P(f,"Fin",brass,v(1.19,15,3.3),frame*c(side*19.4,7.2,4*lane)*rot(0,0,-side*16))
     P(f,"FinLight","FFF4CE",v(.48,14,.56),frame*c(side*19.4,7.2,4*lane+1.78)*rot(0,0,-side*16),nil,true)
    end
    for j=1,6 do
     local xx=s*(12+j*13)
     orb("Crag","536583",xx,-10,lane*(50-math.max(0,xx*s-62)*.24),14,13+j%3*5,14)
    end
   end
   local bx=98*s
   for j,q in {{18,brass},{17.3,ivory},{13.6,col},{12.9,"ECE3DA"},{7,ink},{6,brass},{5,sea}} do D(f,"Sanctum",q[2],bx,j*.052,0,q[1],.09,j==3) end
   for _,a in {-1,1} do
    arc("Gate",ivory,bx,1.8,0,17,3.5,1.85,90*s+a*32-23,90*s+a*32+23,8)
    arc("GateTrim",brass,bx,3.61,0,17,.33,2,90*s+a*32-23,90*s+a*32+23,8)
   end
   for j=-1,1 do
    local h=j==0 and 5.5 or 3.2
    P(f,"Prism",col,v(h*.83,h*1.32,h*.83),c(bx+6*s+j*3.8,1+h*.91,-2.6-j*j)*rot(35,45,45),nil,true)
    P(f,"Shard",s<0 and "A7FBFF" or "FFF189",v(h*.46,h*.46,h*.46),c(bx+6*s+j*3.8,h*.83+1,-2.6-j*j+h*.53)*rot(45,0,35))
   end
   ring(col,bx,.5,0,8.8,.28,true)
   D(f,"Launch","8133DC",s*82,.21,0,4,.18)
   ring("EF83FF",s*82,.37,0,3.8,.43,true)
   for j=-1,1 do for _,a in {-1,1} do block("Boost","FFE5FF",s*82+j*1.62,.36,a*.83,.43,.12,2.1,-s*a*34,true) end end
   for _,xx in {0,32,93} do
    local zz=s*(xx==93 and 50 or (xx==0 and 66.8 or 59))
    if xx==0 then block("Weir","008BB7",0,.4,s*62.8,7.72,.84,8.4) end
    for _,mirror in (xx==0 and {1} or {-1,1}) do
    local X=xx*mirror
    for j=-4,4 do
     local h=27+(j*j%3)*3
     block("Cascade",({"4DADFF","8CE5FF","CBF7FF"})[j%3+1],X+j*.85,-h*.5+1.6,zz,.89,h,1.16,0,j%3==1)
     orb("Spray","EBFAFF",X+j*.89,1.43,zz,1.62,1.27,1.8)
     end
    end
   end
  end
  for _,s in {-1,1} do
   block("Walk","DFCAA6",51*s,.119,0,66,.094,5.7)
   for _,a in {-1,1} do
    for j=1,3 do
     local px=98*s+18*s*math.sin(j*.38)
     local pz=a*18*math.cos(j*.38)
     block("Pylon",ivory,px,2.72,pz,1.8,5.46,1.8,45)
     block("GateLamp","FFCD48",px,5.54,pz,1.72,.42,1.72,45,true)
    end
    for j=1,4 do
     local X=34*s+11*j*s
     local Z=24*a
     D(f,"Meadow","62AE38",X,.071+j*.002,Z,4.2+(j%2)*.75,.053)
    end
   end
   block("Walk",ivory,0,.12,s*29,8,.084,21)
   for _,j in {1,2,3,4} do
    block("Steps",brass,s*(21+j),.213,0,.19,.095,7.5)
    block("Steps",brass,0,.213,s*(21+j),7.5,.095,.19)
   end
   for _,t in {-1,1} do
    for _,xx in {44,77} do
     local prevX,prevZ=s*57,0
     for j=1,10 do
      local u=j/10
      local nextX=s*(57+(xx-57)*u*u*(3-2*u))
      local nextZ=t*(xx==44 and 17 or 15)*u
      local dx,dz=nextX-prevX,nextZ-prevZ
      block("Trail","E7CF9E",(prevX+nextX)/2,.103+j*.003+(xx==44 and .014 or 0),(prevZ+nextZ)/2,3.52,.037,math.sqrt(dx*dx+dz*dz)+1.14,math.deg(math.atan2(dx,dz)))
      prevX,prevZ=nextX,nextZ
     end
    end
   end
  end
  for _,s in {0,-1,1} do
   local z,r=46*s,s==0 and 21 or 13
   for j,k in {brass,ivory,ink,sea} do D(f,"Observatory",k,0,.175+j*.031,z,r-({0,.58,1.8,2.3})[j],.058) end
   for _,u in {.22,.54,.8} do ring("FFD065",0,.35,z,r*u,.19,true) end
   for j=1,12 do
    P(f,"Dial",brass,v(.14,.054,r*.6),c(0,.338,z)*rot(0,j*30,0)*c(0,0,r*.5))
   end
   for j=1,4 do
    local a=j*90
    arc("Balustrade",ivory,0,1.12,z,r-1,1.85,1.63,a+16,a+74,8)
    arc("Cap",brass,0,2.11,z,r-1,.22,1.75,a+16,a+74,8)
    arc("Inlay",cyan,0,1.55,z,r-.16,.26,.14,a+16,a+74,8,true)
   end
   D(f,"Star","FFBE37",0,.36,z,1.89,.052,true)
  end
  for _,sx in {-1,1} do
   for _,sz in {-1,1} do
    for _,x in {44,77} do
     local z=sz*(x==44 and 17 or 15)
     ring("CB9B61",sx*x,.193,z,5.8,.23,false)
     D(f,"Nest","DBC59C",sx*x,.185,z,2.4,.052)
     for j=1,3 do
      orb("Rock","A4BFA8",sx*(x+5+j),.56,z+sz*(2+j%2),1.8,1.3,1.69)
     end
    end
    for _,x in {23,53,85} do
     garden(sx*x,sz*(x==23 and 18 or 24),.24)
    end
    for j=0,6 do
     local x=sx*(17+j*12)
     local z=sz*(57-math.max(0,math.abs(x)-65)*.25)
     for a=-1,1 do
      local h=3+(a*a+j*5)%7
      orb("Vine",a==0 and "60A42B" or "348047",x+a*1.2,-h*.45,z+sz*1.35,2.03,h,2.22)
     end
    end
    for j=0,3 do
     local x=sx*(25+j*22)
     for a=-1,1 do
      local z=sz*(83+j%2*13)
      orb("Mist","E1F0FF",x+a*9,-38+a*4,z,39,26,38)
     end
    end
   end
  end
  for _,q in {-1,1} do
   for _,a in {-1,1} do
    local X,Z=q*24,a*30
    D(f,"Medic","1E7150",X,.19,Z,3.76,.17)
    ring("ABF951",X,.32,Z,3.42,.39,true)
    for j=1,3 do
     local x=q*(18+j*10)
     block("OuterWall",ink,x,-3.6,58*a,9.83,5.3,1.52)
     block("RimLight","28E7FF",x,-2.32,58.87*a,9.36,.29,.36,0,true)
     block("OuterGold",brass,x,-6.3,58*a,10.02,.8,2.19)
    end
    for j=1,5 do
     local X=95*q;local z=a*(33+j*1.21)
     block("Guide",q<0 and cyan or orange,X-(j-3)*q,.103,z,3.2,.13,.42,35*a*q,true)
    end
   end
  end
  for _,side in {-1,1} do
   for i=-2,2 do
    local a=i*16
    local r=20
    local base=c(0,-5,45*side)*rot(0,a,0)*c(0,0,r*side)
    P(f,"Keel",ivory,v(1.42,9,2.1),base)
    P(f,"KeelLight","FFD063",v(.48,8,.52),base*c(0,0,side*1.13),nil,true)
   end
  end
  for _,q in {{21,-6,5,"1D416B"},{19,-9,2,brass},{16,-11,2,"FFAF24"},{14,-13,3,ink}} do
   D(f,"Reactor",q[4],0,q[2],45,q[1],q[3],q[2]==-11)
  end
  for j=-12,12 do
   for i=1,3 do
    local X=j*11.5+math.sin(j*14+i)*6
    local Z=38+i*12+4*math.cos(j*3.21)
    local y=-52+4*math.sin(i*5+j*.68)
    orb("Cloud","D4E8FF",X,y,Z,36,22,32)
    orb("Mist","F1F7FF",X+4,y+8,Z,21,15,21)
   end
  end
  for j=1,132 do
   local a=j*2.4
   local X,Z=(149+j%5*19)*math.sin(a),(93+j%7*12)*math.cos(a)
   local y=-53+j%6*2
   orb("Cloud","DCEEFF",X,y,Z,49,20,36)
   orb("Cloud","F4F7FF",X+7,y+7,Z,32,24,32)
  end
  for _,s in {-1,1} do
   for j=-2,2 do
    local X,Z=j*56,(s==1 and 152 or -90)
    D(f,"Skyport",ivory,X,-15,Z,16,3)
    ring(cyan,X,-13,Z,15,.68,true)
    for k=-3,3 do
     local h=9+(k*k+j*j)%5*3
     block("Tower","C4E4FB",X+k*3,h/2-8,Z+math.sin(k)*4,2.48,h,3)
     block("Window",cyan,X+k*3,h/2-8,Z+math.sin(k)*4+1.53,.42,h,.19,0,true)
    end
   end
  end
 end
	-- All creatures point toward local -Z. Invisible pivot keeps every pose grounded.
	function A.actor(name, lv, ult)
		local model = I.new("Model")
		model.Name = name
		local root = P(model, "Pivot", dark, v(0.1, 0.1, 0.1), c())
		root.Transparency = 1
		model.PrimaryPart = root
		local function b(col, x, y, z, w, h, d, ang, lit)
			return P(model, "Piece", col, v(w, h, d), c(x, y, z) * rot(0, 0, ang or 0), "Ball", lit)
		end
		local function face(y, z, shade)
			for _, a in { -1, 1 } do
				b(shade, a * 0.59, y, z, 0.35, 0.53, 0.26, 12 * a, true)
			end
		end
		if name == "SOLARION" then
			local metal = "1B1D34"
			local brass = "D18631"
			b(metal, 0, 2.23, 0.45, 3.24, 2.94, 5.72)
			b("393352", 0, 2.94, 1.08, 2.6, 1.27, 3.8)
			for _, a in { -1, 1 } do
				for _, z in { -1.52, 2.18 } do
					local x = a * (z < 0 and 1.48 or 1.22)
					b(metal, x, 1.65, z, 1.26, 2.86, 1.55, -a * 9)
					b(brass, x, 1, z, 1.36, 0.55, 1.46)
					b(metal, x, 0.5, z - 0.41, 1.56, 1.02, 1.96)
					for j = -1, 1 do
						b(gold, x + j * 0.42, 0.39, z - 1.13, 0.37, 0.46, 0.72)
					end
					b(brass, x, 2.49, z, 1.56, 1.28, 1.66)
					b(metal, x, 2.68, z, 1.62, 1.17, 1.66)
				end
			end
			b("BB5920", 0, 3.27, -1.94, 4.15, 4.08, 2.64)
			for i = 0, 15 do
				local cf = c(0, 3.38, -2.12) * rot(0, 0, 22.5 * i) * c(0, 1.91, 0) * rot(29, 0, -11)
				P(
					model,
					"SolarMane",
					i % 2 == 0 and "FCB83A" or "E1781D",
					v(0.94, i % 2 == 0 and 2.42 or 1.92, 1.12),
					cf,
					"Ball"
				)
				if i % 2 == 0 then
					P(model, "SolarEdge", "FFF0A7", v(0.2, 1.68, 0.25), cf * c(0, 0.15, -0.5), "Ball", true)
				end
			end
			b(metal, 0, 3.65, -3.04, 3.48, 3.15, 2.6)
			for _, a in { -1, 1 } do
				b(brass, a * 1.24, 4.85, -2.92, 0.99, 1.07, 0.65)
				b(metal, a * 1.24, 4.89, -3.15, 0.66, 0.75, 0.44)
				b(gold, a * 0.75, 4.12, -4.06, 0.87, 0.39, 0.34, a * 25, true)
				b(brass, a * 0.49, 3.38, -4.13, 1.18, 0.89, 1.09)
				b(white, a * 0.61, 2.99, -4.41, 0.24, 0.77, 0.24)
			end
			b("101522", 0, 3.74, -4.57, 0.92, 0.54, 0.59)
			b(gold, 0, 4.9, -3.58, 0.62, 1.12, 0.48, 0, true)
			for i = 0, 10 do
				b(metal, math.sin(i * 0.31) * 1.52, 2.37 + i * 0.22, 2.82 + i * 0.28, 0.62, 0.68, 0.72)
			end
			b("FB911C", 0, 4.72, 5.65, 1.15, 1.63, 1.05)
			b(gold, 0, 5.09, 5.65, 0.67, 1.19, 0.72, 0, true)
		elseif name == "RUBBIT" then
			local fur = ult and "241739" or white
			local pink = ult and "FF32DC" or "FFABB9"
			b(fur, 0, 1.55, 0, 2.6, 2.7, 2.4)
			b(fur, 0, 3.3, -0.4, 3.4, 2.8, 3)
			for _, a in { -1, 1 } do
				local tilt = lv < 5 and a == -1 and 44 or -a * 19
				local ear = c(a * 0.87, 4.22, -0.25) * rot(27, 0, tilt)
				P(model, "Ear", fur, v(1.17, 4.2, 1.04), ear * c(0, 1.37, 0), "Ball")
				P(model, "EarPink", pink, v(0.72, 3.32, 0.46), ear * c(0, 1.47, -0.4), "Ball", ult)
				b(fur, a * 1.3, 1.8, -0.5, ult and 1.7 or 0.86, 1.65, 1.2, 22 * a)
				b(white, a * 0.77, 0.55, -0.45, 1.15, 1, 1.8)
			end
			face(3.35, -1.8, ult and pink or dark)
			b("FF8798", 0, 3, -1.93, 0.4, 0.25, 0.23)
			b("F23448", 0, 2.26, 0, 3.15, 0.8, 2.86)
			P(model, "Ribbon", "DF183F", v(1.42, 0.62, 5.9), c(-1.35, 2.8, 2.55) * rot(-10, -25, 4), "Ball")
			b("FF2A49", -1.38, 2.3, 0.65, 1.46, 1.27, 1.4)
			P(model, "Ribbon", "FF4354", v(1.1, 0.59, 4.8), c(1.21, 2.7, 2.07) * rot(-8, 24, 0), "Ball")
			for _, a in { -1, 1 } do
				b("FF98AA", a * 0.99, 3.05, -1.59, 0.51, 0.24, 0.23)
				b(white, a * 0.59, 3.47, -1.945, 0.12, 0.14, 0.11)
			end
			b(white, 0, 1.45, 1.27, 0.9, 0.9, 0.9)
			if lv >= 5 and not ult then
				local h = lv >= 9 and 5.35 or 2.8
				local k = lv >= 9 and 1.65 or 0.88
				b("241739", 0, h, 2.8, k * 2.3, k * 2.4, k * 2)
				for _, a in { -1, 1 } do
					b("241739", a * k * 0.55, h + k * 1.25, 2.8, k * 0.8, k * 2, k * 0.7, -22 * a)
					b("FF33C6", a * k * 0.7, h + k * 0.35, 2.8 - k * 0.72, 0.5, 0.38, 0.42, 18 * a, true)
				end
			end
		else
			local palette = {
				PIP = "73EC93",
				ZIPP = gold,
				ROLLY = "4F83ED",
				PRIZ = "B871F0",
				BOT = orange,
				LUMION = cyan,
				TERRAGON = orange,
				SOLARION = gold,
			}
			local col = palette[name]
			b(white, 0, 1.6, 0, 3.9, 3.3, 3.5)
			b(dark, 0, 1.8, -1.18, 3.36, 2.05, 1.6)
			face(1.85, -1.96, col)
			for _, a in { -1, 1 } do
				b(col, a * 1.1, 0.49, 0, 1.25, 1, 1.65)
				if name == "PIP" then
					b(col, a * 0.8, 3.6, 0, 1.2, 2.3, 0.9, -55 * a)
				elseif name == "ZIPP" or name == "LUMION" then
					b(col, 2 * a, 2.65, 0.3, 3.9, 1.08, 1.95, 32 * a, true)
				elseif name == "PRIZ" then
					b(col, a * 0.9, 3.7, 1, 1.3, 2.7, 1.4, -22 * a)
				elseif name == "BOT" then
					b(col, a * 2.1, 1.7, -0.6, 1.6, 2, 1.6)
				else
					b(col, a * 0.75, 2.55, 0.85, 2.6, 2.4, 3)
				end
			end
		end
		return model
	end
	return A
end
