-- Florescer • brisa em três gestos. Tudo pertence ao clone local da malha.
local Florescer = {}
local V = Vector3.new
local sin, cos, pi, clamp = math.sin, math.cos, math.pi, math.clamp
local rgb = Color3.fromRGB
local U = UDim2.fromScale
local ink, attempted

-- Uma única corola compartilhada. Cinco pétalas fendidas, nervuras, pólen e borda rosada.
local function paint()
	local n = 96
	local size = Vector2.new(n,n)
	local img = game:GetService("AssetService"):CreateEditableImage({Size=size})
	if not img then return end
	local data = buffer.create(n*n*4)
	local step = 2*pi/5
	for y=0,n-1 do
		for x=0,n-1 do
			local u,v = (x-47.5)/43,(y-47.5)/43
			local r = math.sqrt(u*u+v*v)
			local a = math.atan2(u,-v)
			local k = math.floor(a/step+.5)
			local q = math.abs(a-step*k)/(.5*step)
			local edge = (.99+.025*sin(k*8)) * math.sqrt(math.max(0,1-q^3)) - .155*math.max(0,1-q*5)
			local margin = math.max(.32-r, edge-r)
			local alpha = clamp(margin*37+.55,0,1)
			if alpha>0 then
				local vein = math.max(0,cos(q*14))^9 * math.max(0,1-r)
				local blush = clamp((.74-r)*1.48 + .27*q^2 + .33*vein,0,1)
				local rim = clamp(1-margin*18,0,1)
				local red,green,blue = 255-44*blush-40*rim, 239-190*blush-98*rim, 246-129*blush-53*rim
				local ray = (a*10/(2*pi)+.5)%1-.5
				local dot = (ray*.18)^2+(r-.242-.045*cos(a*5))^2
				if r<.11 or dot<.0013 then
					red,green,blue=255,216,110
				elseif r<.25 and math.abs(ray)*r<.013 then
					red,green,blue=255,185,156
				end
				local i = (y*n+x)*4
				buffer.writeu8(data,i,red)
				buffer.writeu8(data,i+1,math.max(0,green))
				buffer.writeu8(data,i+2,blue)
				buffer.writeu8(data,i+3,255*alpha)
			end
		end
	end
	img:WritePixelsBuffer(Vector2.zero,size,data)
	ink=img
end

local function petal(parent,x,y,w,h,angle,col)
	local p=Instance.new("Frame")
	p.AnchorPoint=Vector2.new(.5,.5)
	p.Position=U(x,y)
	p.Size=U(w,h)
	p.Rotation=angle
	p.BorderSizePixel=0
	p.BackgroundColor3=col
	local round=Instance.new("UICorner")
	round.CornerRadius=UDim.new(.5,0)
	round.Parent=p
	p.Parent=parent
end

local function point(mesh,name)
	local p=Instance.new("Attachment")
	p.Name=name
	p.Parent=mesh
	return p
end

local function flower(mesh)
	local at=point(mesh,"Sakura")
	local bb=Instance.new("BillboardGui")
	bb.Name="Flor"
	bb.Enabled=false
	bb.LightInfluence=.08
	bb.Brightness=1.26
	bb.MaxDistance=116
	bb.Parent=at
	local art=Instance.new("ImageLabel")
	art.BackgroundTransparency=1
	art.Size=U(1,1)
	art.AnchorPoint=Vector2.new(.5,.5)
	art.Position=U(.5,.5)
	if ink then
		art.ImageContent=Content.fromObject(ink)
	else
		-- Alternativa sem APIs de imagem ou com orçamento gráfico esgotado.
		for i=0,4 do
			local a=i*2*pi/5
			petal(art,.5+.265*sin(a),.5-.265*cos(a),.32,.44,i*72,rgb(255,192,217))
			petal(art,.5+.145*sin(a),.5-.145*cos(a),.12,.22,i*72,rgb(230,66,124))
		end
		petal(art,.5,.5,.16,.16,0,rgb(255,222,136))
	end
	art.Parent=bb
	return {at=at,bb=bb,art=art}
end

local function place(f,pos,size,angle,tilt)
	f.at.WorldPosition=pos
	f.bb.Size=U(size,size*tilt)
	f.art.Rotation=angle
	f.bb.Enabled=size>.025
end

local C,N=ColorSequenceKeypoint.new, NumberSequenceKeypoint.new
local colors=ColorSequence.new({C(0,rgb(255,82,143)),C(.47,rgb(255,116,175)),C(.8,rgb(255,215,211)),C(1,rgb(255,147,189))})
local function strand(mesh,h,tex,scale)
	local a,b=point(mesh,"BrisaRaiz"),point(mesh,"BrisaPonta")
	local pieces={}
	for i=1,2 do
		local z=Instance.new("Beam")
		z.Name=if i==1 then "Aquarela" else "Filamento"
		z.Attachment0,z.Attachment1=a,b
		z.FaceCamera=true
		z.Segments=14
		z.Color=colors
		z.LightInfluence=0
		z.LightEmission=if i==1 then .52 else .32
		z.Brightness=1.25
		local opacity=if i==1 then .44 else .49
		z.Transparency=NumberSequence.new({N(0,1),N(.21,1-.53*opacity),N(.52,1-opacity),N(.77,1-.68*opacity),N(1,1)})
		local width=h*scale*(if i==1 then .203 else .007)
		z.Width0,z.Width1=width,width*.42
		z.Texture=if i==1 then tex.Glow else ""
		z.TextureMode=Enum.TextureMode.Stretch
		z.TextureLength=1
		z.TextureSpeed=0
		z.Enabled=false
		z.Parent=a
		pieces[i]=z
	end
	return {a=a,b=b,pieces=pieces}
end

local function orient(pos,d)
	local x=d.Unit
	local z=x:Cross(Vector3.zAxis)
	if z.Magnitude<.001 then z=x:Cross(Vector3.yAxis) end
	return CFrame.fromMatrix(pos,x,z.Unit:Cross(x),z.Unit)
end

local function curve(s,p0,p1,p2,p3)
	local d0,d1=p1-p0,p3-p2
	if d0.Magnitude<.001 or d1.Magnitude<.001 then return end
	s.p0,s.p1,s.p2,s.p3=p0,p1,p2,p3
	s.a.WorldCFrame=orient(p0,d0)
	s.b.WorldCFrame=orient(p3,d1)
	for _,z in s.pieces do
		z.CurveSize0,z.CurveSize1=d0.Magnitude,d1.Magnitude
	end
end

function Florescer.new(mesh,h,tex,isLocal)
	if not attempted then
		attempted=true
		pcall(paint)
	end
	local s={lines={},flowers={},dist=0,nextDrop=1.3,index=0,time=0,elapsed=0,h=h}
	for i,scale in {1,.79,.66,.8} do
		s.lines[i]=strand(mesh,h,tex,scale)
	end
	for i=1,5 do s.flowers[i]=flower(mesh) end
	-- Um único rebote rosa para ler a madeira à noite, só no avatar local.
	if isLocal then
		local at=point(mesh,"ReflexoSakura")
		at.Position=V(-.16,.15,-.38)*h
		local fill=Instance.new("PointLight")
		fill.Enabled=false
		fill.Color=rgb(255,183,200)
		fill.Shadows=false
		fill.Brightness=.94
		fill.Range=.89*h
		fill.Parent=at
		s.fill=fill
	end
	s.petals={}
	for i=1,6 do
		local at=point(mesh,"Petala")
		local bb=Instance.new("BillboardGui")
		bb.Enabled=false
		bb.LightInfluence=.07
		bb.Brightness=1.37
		bb.Parent=at
		local art=Instance.new("ImageLabel")
		art.BackgroundTransparency=1
		art.AnchorPoint=Vector2.new(.5,.5)
		art.Position=U(.5,.5)
		art.Size=U(1,1)
		art.Image=tex.Petal
		art.ImageColor3=if i%2==0 then rgb(255,125,171) else rgb(255,216,225)
		art.Parent=bb
		s.petals[i]={at=at,bb=bb,art=art}
	end
	return s
end

function Florescer.hide(s)
	if not s.on then return end
	s.on=false
	if s.fill then s.fill.Enabled=false end
	s.prev=nil
	s.dist=0
	for _,l in s.lines do
		for _,z in l.pieces do z.Enabled=false end
	end
	for _,f in s.petals do f.bb.Enabled=false end
	for _,f in s.flowers do
		f.bb.Enabled=false
		f.age=nil
	end
end

local paths={1,1,2,3,4,2}
local function release(s,f,cf,side,drift,seed,origin)
	f.age=0
	f.origin=origin
	f.wind=cf.RightVector*side*s.h
	f.drift=drift
	f.seed=seed
	f.life=1.08+.13*sin(seed)
end

function Florescer.update(s,st,dt,d)
	if st.hidden or st.inkHidden or st.abHid or st.dashOn or st.hum.Health<=0 or d>110 then
		Florescer.hide(s)
		return
	end
	s.elapsed+=dt
	if d>54 and s.elapsed<.05 and s.on then return end
	dt=s.elapsed
	s.elapsed=0
	if not s.on then
		s.on=true
		if s.fill then s.fill.Enabled=true end
		for _,l in s.lines do
			for _,z in l.pieces do z.Enabled=true end
		end
	end
	local h,b,cf=s.h,st.bones,st.visualCF
	local run=st.runK or 0
	local move=st.moveK or 0
	s.time+=math.min(dt,.1)*(1+.36*move)
	local t=s.time
	local function offset(x,y,z)
		return cf:VectorToWorldSpace(V(x,y,z)*h)
	end
	local function bone(name)
		return b[name].TransformedWorldCFrame.Position
	end
	local hips=bone("Hips")
	local wind=.024*sin(t*1.7)+.012*sin(t*.79)
	local drag=move*(.08+.12*run)
	local left=bone("LeftUpperArm"):Lerp(bone("LeftLowerArm"),.31)+offset(-.088+wind,.04+.024*sin(t*1.91),.048+.047*cos(t)+drag*.38)
	local right=bone("RightLowerArm"):Lerp(bone("RightHand"),.24)+offset(.10+wind*.6,.015*sin(t*2.1),.045+.055*sin(t*1.41)+drag*.42)
	local hem=hips+offset(-.203+.026*cos(t),-.201+.027*cos(t*1.63),.092+drag)
	-- Duas correntes em S com defasagem. A barra vira para trás na corrida.
	local sweep=.09*sin(t*1.52)
	local base=cf.Position+offset(-.34+sweep,.065,.23+drag)
	local tip=cf.Position+offset(.23+sweep,.045,.16+drag)
	curve(s.lines[1],base,hips+offset(.01+sweep,-.21,-.24+drag),left+offset(-.35+sweep,-.3,.09),left+offset(.03,.063,.012))
	curve(s.lines[2],tip,hips+offset(.42-sweep,-.24,.23+drag),hips+offset(.02+sweep,-.15,-.25),right+offset(.084,.075,-.045))
	curve(s.lines[3],hem+offset(-.09,-.088,-.012),hips+offset(-.25+wind,.05,.35+drag),hips+offset(.23,.16+.08*sin(t),.23+drag),right+offset(.12,-.114,.02))
	curve(s.lines[4],hips+offset(.018,-.08,-.155),right+offset(.09,-.094,-.28),right+offset(.117,.012,.093),bone("RightUpperArm")+offset(-.021,.037,.112))
	-- Pétalas presas às mesmas linhas de vento. Sem emitir durante o repouso.
	for i,f in s.petals do
		local path=s.lines[paths[i]]
		if d>64 or not path.p0 then f.bb.Enabled=false continue end
		local u=(i*.47+t*(.19+.014*i))%1
		local v=1-u
		local pos=path.p0*v^3+path.p1*(3*v*v*u)+path.p2*(3*v*u*u)+path.p3*u^3
		local phase=t*2.8+i*3
		local size=h*(.060+.015*cos(i*2))*sin(pi*u)^.75
		place(f,pos+offset(.039*sin(phase),.021*cos(phase),.038*sin(phase*.8)),size,52*cos(phase)+i*41,.68+.28*sin(phase))
	end
	local flowers=s.flowers
	local phase=.9+.1*sin(t*1.72)
	place(flowers[1],left,h*.105*phase,16*sin(t*1.3),.92+.07*sin(t))
	place(flowers[2],right,h*.083*(1.78-phase),-28+20*cos(t),.89+.09*cos(t*1.7))
	place(flowers[3],hem,h*.069*(.87+.12*cos(t*2)),32+25*sin(t),.87+.12*cos(t*1.8))

	-- Só solta flores após deslocamento no chão. Dois lugares reutilizados, sem fila de partículas.
	local pos=st.root.Position
	local delta=if s.prev then pos-s.prev else Vector3.zero
	s.prev=pos
	local flat=V(delta.X,0,delta.Z)
	local distance=flat.Magnitude
	local grounded=st.hum.FloorMaterial~=Enum.Material.Air
	if distance>h*1.6 then
		Florescer.hide(s)
		return
	elseif grounded and move>.32 and d<63 and distance>0 then
		s.dist+=distance/h
		if s.dist>=s.nextDrop and t>=(s.ready or 0) then
			local f=if not flowers[4].age then flowers[4] elseif not flowers[5].age then flowers[5] else nil
			if f then
				s.index+=1
				local side=if s.index%2==1 then -1 else 1
				local source=if side==-1 then flowers[1] else flowers[2]
				release(s,f,cf,side,flat.Unit*h*(.13+.085*run),t,source.at.WorldPosition)
				s.ready=t+1.35
				s.dist=0
				s.nextDrop=2.35+.6*cos(s.index*2.4)
			end
		end
	end
	for i=4,5 do
		local f=flowers[i]
		if not f.age then continue end
		f.age+=dt
		local u=f.age/f.life
		if u>=1 then
			f.age=nil
			f.bb.Enabled=false
		else
			-- A brisa carrega a flor nos primeiros passos e perde força com a queda.
			if f.age>dt then f.origin+=flat*(.85-.38*u) end
			local flutter=sin(u*9+f.seed)
			local p=f.origin+f.wind*(.18*sin(u*pi)+.072*u*flutter)
				+f.drift*(1-math.exp(-3*u))+Vector3.yAxis*h*(.034*sin(u*5)-.57*u^1.48)
			local w=h*.086*clamp(u*8,0,1)*clamp((1-u)*4,0,1)
			place(f,p,w,math.deg(f.seed)+u*160+19*flutter,.53+.43*math.abs(cos(u*7)))
		end
	end
end

-- A Coroa compartilha só a arte da flor e as operações geométricas.
Florescer.flower = function(mesh)
	if not attempted then
		attempted=true
		pcall(paint)
	end
	return flower(mesh)
end
Florescer.point = point
Florescer.curve = curve
Florescer.place = place

return Florescer
