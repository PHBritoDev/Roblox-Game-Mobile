-- Coroa de Pétalas | cerejeira chorona. Duas hastes nascem nas costas,
-- abrem em leque e terminam em cachos que balançam com atraso.
local Coroa = {}
local Art = require(script.Parent:WaitForChild("FlorescerFX"))
local V, rgb = Vector3.new, Color3.fromRGB
local sin,cos,pi,clamp = math.sin,math.cos,math.pi,math.clamp
local C,N = ColorSequenceKeypoint.new,NumberSequenceKeypoint.new
local branch = ColorSequence.new({C(0,rgb(112,29,104)),C(.35,rgb(236,61,138)),C(.76,rgb(255,183,111)),C(1,rgb(255,228,188))})
local silk = ColorSequence.new({C(0,rgb(244,104,185)),C(.43,rgb(255,161,206)),C(1,rgb(188,78,245))})
local fade = NumberSequence.new({N(0,1),N(.21,.52),N(.52,.26),N(.81,.35),N(1,1)})
local haze = NumberSequence.new({N(0,1),N(.26,.64),N(.58,.44),N(.8,.67),N(1,1)})
local function stroke(mesh,h,texture,name,w0,w1,palette,glow)
	local a,b=Art.point(mesh,name),Art.point(mesh,name.."Ponta")
	local s={a=a,b=b,pieces={}}
	for i=1,(glow and 2 or 1) do
		local z=Instance.new("Beam")
		z.Name=name
		z.Attachment0,z.Attachment1=a,b
		z.Segments=14
		z.FaceCamera=true
		z.LightInfluence=0
		z.Color=palette
		z.LightEmission=if i==1 then .28 else .56
		z.Brightness=1.24
		z.Enabled=false
		if i==1 then
			z.Width0,z.Width1=h*w0,h*w1
			z.Transparency=fade
		else
			z.Width0,z.Width1=h*glow,h*glow*.68
			z.Texture=texture
			z.TextureMode=Enum.TextureMode.Stretch
			z.TextureLength=1
			z.TextureSpeed=0
			z.Transparency=haze
		end
		z.Parent=a
		s.pieces[i]=z
	end
	return s
end

local function sample(s,t)
	local v=1-t
	return s.p0*v^3 + s.p1*(3*v*v*t) + s.p2*(3*v*t*t) + s.p3*t^3
end

local function blossom(mesh,full)
	local f=Art.flower(mesh)
	f.at.Name="FlorAncestral"
	f.bb.Name="Yaezakura"
	if full and f.art.ImageContent.SourceType==Enum.ContentSourceType.Object then
		local center=f.art:Clone()
		f.art.ImageColor3=rgb(255,119,176)
		center.Size=UDim2.fromScale(.73,.73)
		center.Rotation=36
		center.ZIndex=2
		center.Parent=f.art
	end
	return f
end

function Coroa.new(mesh,h,tex,isLocal)
	local s={h=h,arms={},time=0,elapsed=0,travel=0,gate=.45,side=-1,bloom=0,turn=0}
	for _,k in {-1,1} do
		local arm={side=k,buds={},lines={
			stroke(mesh,h,tex.Glow,"Ramo",.015,.004,branch,.162),
			stroke(mesh,h,tex.Glow,"Garfo",.009,.002,branch,.094),
			stroke(mesh,h,tex.Glow,"Pendente",.008,.002,silk),
			stroke(mesh,h,tex.Glow,"Seda",.015,.001,silk,.21),
			stroke(mesh,h,tex.Glow,"Bainha",.008,.002,branch,.104)
		}}
		for i=1,6 do arm.buds[i]=blossom(mesh,i==1 or i==4) end
		table.insert(s.arms,arm)
	end
	if isLocal then
		local at=Art.point(mesh,"ReflexoCoroa")
		at.Position=V(.1,.15,-.39)*h
		local light=Instance.new("PointLight")
		light.Color=rgb(255,183,203)
		light.Enabled=false
		light.Brightness=1.13
		light.Range=h*.91
		light.Shadows=false
		light.Parent=at
		s.fill=light
	end
	return s
end

local function show(s,on)
	s.on=on
	if s.fill then s.fill.Enabled=on end
	for _,arm in s.arms do
		for _,line in arm.lines do
			for _,z in line.pieces do z.Enabled=on end
		end
		if not on then
			arm.age=nil
			for _,f in arm.buds do f.bb.Enabled=false end
		end
	end
end

function Coroa.hide(s)
	if not s.on then return end
	show(s,false)
	s.prev,s.dir=nil,nil
	s.travel,s.bloom,s.turn=0,0,0
	s.gate,s.started=.3,false
end

local function compose(s,arm,st,dt,delta,far)
	local k,h,t,cf=arm.side,s.h,s.time,st.visualCF
	local bones=st.bones
	local function bone(name) return bones[name].TransformedWorldCFrame.Position end
	local function off(x,y,z) return cf:VectorToWorldSpace(V(k*x,y,z)*h) end
	local function at(x,y,z) return cf.Position+off(x,y,z) end
	local run,move=st.runK or 0,st.moveK or 0
	local drift=move*(.10+.15*run)
	local pitch=t*1.46+k*.82
	local ease=.019*sin(pitch)+.014*sin(t*.85)
	local spread=.046*s.bloom+.04*move+k*s.turn*.043
	local base=bone("Hips")
	local shoulder=bone(if k<0 then "LeftUpperArm" else "RightUpperArm")
	local elbow=bone(if k<0 then "LeftLowerArm" else "RightLowerArm")
	local tail=bone("Tail3")
	local L,F=arm.lines,arm.buds
	local tip=shoulder:Lerp(at(.123,.735,.025),.49)+off(.158+ease+spread,.139+ease+.017*k-.066*move,.17+drift)
	local outer=tip+off(.099+.03*cos(pitch),.036*sin(pitch-.7)-.102,-.075)
	local sway=.032*sin(pitch-1.13)+.063*k*s.turn
	Art.curve(L[1],base+off(-.055,-.026,.135),base+off(.215,-.026,.31+drift),
		tip+off(-.206,.126+ease,-.017),tip+off(.074,-.038,.024))
	Art.curve(L[2],sample(L[1],.41),tip+off(.055,-.33,.013),outer+off(-.108,.082+ease,-.04),outer+off(.046,-.019,0))
	local tassel=outer+off(sway-.019,-.174+.054*cos(pitch),.082+drift*.8)
	Art.curve(L[3],outer+off(-.065,.03,0),outer+off(.076,-.009,.02),tassel+off(-.055,.086,0),tassel)
	-- A seda contorna a cintura e recebe o balanço da cauda na barra.
	local cuff=elbow:Lerp(at(.216,.623,0),.6)+off(.063,.012,-.052)
	local hem=at(.34+sway,.061+.036*sin(pitch-.72),.18+drift*1.62)
	local waist=base+off(.046,.021,-.127)
	Art.curve(L[4],cuff+off(.009,.044,.042),cuff+off(.131,-.159,-.21),
		tail:Lerp(at(.097,.229,.16),.73)+off(-.08,.012,.035),hem)
	Art.curve(L[5],waist+off(-.147,.12,.032),base+off(.154,-.194,-.285),at(.49+sway,.412+.069*sin(pitch),.027),at(.149,.044,.138+drift))
	local open=1+.11*s.bloom
	Art.place(F[1],sample(L[1],.865),h*.111*open,14*sin(pitch),.95)
	Art.place(F[2],sample(L[2],.79),h*.068,31*cos(pitch),.89)
	Art.place(F[3],sample(L[3],.82),h*(.045+.009*sin(pitch)),32*sin(pitch-.8),.83)
	Art.place(F[4],sample(L[4],.56+.099*sin(pitch-.94)),h*.079*open,28*sin(pitch),.94)
	Art.place(F[6],sample(L[1],.722),h*.048,39*cos(pitch),.89)
	if far then
		F[6].bb.Enabled=false
		F[2].bb.Enabled=false
		F[3].bb.Enabled=false
	end
	local f=F[5]
	if not arm.age then f.bb.Enabled=false return end
	local u=arm.age/1.32
	if u>=1 or far then arm.age=nil f.bb.Enabled=false return end
	-- A flor solta se abre, descreve uma volta parcial e se desfaz junto à barra.
	arm.source+=delta*(.9-.45*u)
	local a=pi*u*1.17
	local pos=arm.source + arm.axis*h*(.103*sin(2*a)-.19*u)
		+arm.back*h*(.23*sin(a)-.08*u) + V(0,h*(.061*sin(5*u)-.648*u^1.36),0)
	Art.place(f,pos,h*.086*clamp(u*7,0,1)*clamp((1-u)*4,0,1),k*(u*165+22*sin(8*u)),.6+.34*cos(8*u)^2)
	arm.age+=dt
end

function Coroa.update(s,st,dt,d)
	if st.hidden or st.inkHidden or st.abHid or st.dashOn or st.hum.Health<=0 or d>108 then
		Coroa.hide(s)
		return
	end
	s.elapsed+=dt
	if s.on and d>52 and s.elapsed<.05 then return end
	dt=s.elapsed
	s.elapsed=0
	local cf=st.visualCF
	local root=st.root.Position
	local delta=if s.prev then root-s.prev else V(0,0,0)
	if delta.Magnitude>s.h*1.6 then Coroa.hide(s) return end
	if not s.on then show(s,true) end
	local flat=V(delta.X,0,delta.Z)
	local look=cf.LookVector
	local bend=if s.dir then s.dir:Cross(look).Y else 0
	s.prev,s.dir=root,look
	s.turn+=(clamp(bend/math.max(.004,dt)*.24,-1,1)-s.turn)*clamp(dt*6,0,1)
	s.time+=math.min(dt,.12)*(1+.22*(st.moveK or 0))
	s.bloom=math.max(0,s.bloom-dt*1.05)
	s.gate-=dt
	local grounded=st.hum.FloorMaterial~=Enum.Material.Air
	if grounded and d<60 and flat.Magnitude>.002 and (st.moveK or 0)>.28 then
		s.travel+=flat.Magnitude/s.h
		if s.gate<=0 and s.on and s.arms[1].lines[1].p0 and (s.travel>3.7 or math.abs(s.turn)>.32 or (not s.started and s.travel>.9)) then
			s.bloom=1
			s.started=true
			s.travel=0
			s.gate=1.55
			local arm=s.arms[if s.side<0 then 1 else 2]
			arm.source=arm.buds[2].at.WorldPosition
			arm.axis=cf.RightVector*s.side
			arm.back=-cf.LookVector
			arm.age=0
			s.side=-s.side
		end
	elseif (st.moveK or 0)<.05 then
		s.travel=0
		s.started=false
	end
	for _,arm in s.arms do compose(s,arm,st,dt,flat,d>66 or st.reducedFX) end
end

return Coroa
