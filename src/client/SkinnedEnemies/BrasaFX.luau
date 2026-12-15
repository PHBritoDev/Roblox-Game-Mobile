-- Brasa Viva. Pontos da superfície medidos na malha TT3, em pose de importação.
-- Cada amostra guarda os dois ossos dominantes e o peso do segundo.
local Brasa={}
local V,RGB=Vector3.new, Color3.fromRGB
local clamp,sin,cos,pi=math.clamp,math.sin,math.cos,math.pi
local paths={
	{"Peito",0.12,{0.1,2.27,-0.837,"Spine2","RightShoulder",0.34},{0.11,2,-0.925,"Spine2","RightShoulder",0.29},{0.06,1.76,-0.842,"Spine2","Spine",0.37},{0.11,1.48,-0.808,"Spine","Spine2",0.48},{0.1,1.15,-0.849,"Spine","Hips",0.48},{0.09,0.84,-0.844,"Hips","Spine",0.3}},
	{"Dorso",0.15,{0.12,2.15,1.044,"Spine2","RightShoulder",0.46},{0.09,1.88,0.925,"Spine2","RightShoulder",0.37},{0.1,1.58,0.772,"Spine2","Spine",0.38},{0.15,1.31,0.364,"Spine","Spine2",0.35},{0.13,0.92,0.153,"Hips","Spine",0.22},{0.09,0.6,0.416,"Hips","LeftUpperLeg",0.22}},
	{"Manto",0.17,{0.1,0.46,0.524,"Hips","LeftUpperLeg",0.29},{0.28,0.12,0.54,"Hips","RightUpperLeg",0.48},{0.26,-0.31,0.682,"RightUpperLeg","LeftUpperLeg",0.42},{0.41,-0.82,0.767,"RightUpperLeg","LeftUpperLeg",0.32},{0.48,-1.26,0.833,"RightUpperLeg","LeftUpperLeg",0.29},{0.41,-1.83,0.973,"RightUpperLeg","RightLowerLeg",0.36},{0.5,-2.28,1.067,"RightLowerLeg","RightUpperLeg",0.45},{0.36,-2.8,1.189,"RightLowerLeg","RightUpperLeg",0.3}},
	{"MantoL",0.12,{-0.24,0.35,0.379,"Hips","LeftUpperLeg",0.49},{-0.52,-0.12,0.546,"LeftUpperLeg","Hips",0.17},{-0.63,-0.54,0.624,"LeftUpperLeg","RightUpperLeg",0.13},{-0.96,-1.03,0.597,"LeftUpperLeg","LeftLowerLeg",0.09},{-1.07,-1.48,0.744,"LeftUpperLeg","LeftLowerLeg",0.24},{-1.38,-1.97,0.819,"LeftUpperLeg","LeftLowerLeg",0.49},{-1.48,-2.42,0.911,"LeftLowerLeg","LeftUpperLeg",0.31}},
	{"MantoR",0.092,{0.5,0.26,0.485,"RightUpperLeg","Hips",0.47},{0.74,-0.24,0.587,"RightUpperLeg","LeftUpperLeg",0.17},{1.08,-0.75,0.552,"RightUpperLeg","LeftUpperLeg",0.08},{1.25,-1.2,0.62,"RightUpperLeg","RightLowerLeg",0.12},{1.56,-1.68,0.72,"RightUpperLeg","RightLowerLeg",0.32},{1.82,-2.1,0.774,"RightLowerLeg","RightUpperLeg",0.47}},
	{"OmbroL",0.129,{-0.87,2.14,-0.601,"LeftShoulder","Spine2",0.2},{-1.24,2.2,-0.58,"LeftShoulder","LeftUpperArm",0.32},{-1.59,2.39,-0.322,"LeftUpperArm","LeftShoulder",0.36},{-1.75,2.09,-0.319,"LeftUpperArm","LeftShoulder",0.15},{-1.91,1.69,-0.25,"LeftUpperArm","LeftLowerArm",0.1},{-2,1.38,-0.312,"LeftUpperArm","LeftLowerArm",0.26}},
	{"OmbroR",0.126,{1.03,2.12,-0.605,"RightShoulder","Spine2",0.23},{1.44,2.21,-0.5,"RightShoulder","RightUpperArm",0.36},{1.69,2.39,-0.37,"RightUpperArm","RightShoulder",0.46},{1.87,2.14,-0.239,"RightUpperArm","RightShoulder",0.19},{2.03,1.77,-0.232,"RightUpperArm","RightShoulder",0.06},{2.16,1.39,-0.335,"RightUpperArm","RightLowerArm",0.16}},
	{"CostaL",0.118,{-0.16,1.84,0.746,"Spine2","LeftShoulder",0.45},{-0.65,1.59,0.585,"LeftShoulder","Spine2",0.38},{-1.04,1.43,0.841,"LeftUpperArm","LeftShoulder",0.45},{-1.13,1.12,0.769,"LeftUpperArm","LeftShoulder",0.41}},
	{"CostaR",0.122,{0.25,1.85,0.855,"Spine2","RightShoulder",0.43},{0.78,1.62,0.629,"RightShoulder","Spine2",0.38},{1.12,1.46,0.83,"RightShoulder","RightUpperArm",0.49},{1.31,1.24,0.793,"RightUpperArm","RightShoulder",0.42},{1.32,1.11,0.764,"RightUpperArm","RightShoulder",0.43}},
	{"BracoL",0.164,{-2.07,1.46,-0.335,"LeftUpperArm","LeftLowerArm",0.28},{-2.26,1.18,-0.143,"LeftLowerArm","LeftUpperArm",0.23},{-2.48,0.96,-0.246,"LeftLowerArm","LeftUpperArm",0.05},{-2.67,0.83,-0.259,"LeftLowerArm"},{-2.95,0.62,-0.284,"LeftLowerArm","LeftHand",0.1},{-3.14,0.5,-0.489,"LeftLowerArm","LeftHand",0.38}},
	{"BracoR",0.132,{2.32,1.46,-0.324,"RightUpperArm","RightLowerArm",0.2},{2.54,1.11,-0.157,"RightLowerArm","RightUpperArm",0.26},{2.77,0.95,-0.275,"RightLowerArm","RightUpperArm",0.06},{2.96,0.79,-0.27,"RightLowerArm"},{3.22,0.6,-0.306,"RightLowerArm","RightHand",0.08},{3.45,0.52,-0.515,"RightLowerArm","RightHand",0.33}},
	{"PulsoL",0.149,{-2.15,1.48,0.554,"LeftUpperArm","LeftLowerArm",0.27},{-2.39,1.14,0.519,"LeftLowerArm","LeftUpperArm",0.25},{-2.58,0.94,0.492,"LeftLowerArm","LeftUpperArm",0.07},{-2.88,0.79,0.531,"LeftLowerArm","LeftUpperArm",0.02},{-3.05,0.59,0.385,"LeftLowerArm","LeftHand",0.09},{-3.36,0.36,0.219,"LeftLowerArm","LeftHand",0.45}},
	{"PulsoR",0.13,{2.39,1.45,0.564,"RightUpperArm","RightLowerArm",0.23},{2.54,1.14,0.503,"RightLowerArm","RightUpperArm",0.34},{2.7,0.99,0.487,"RightLowerArm","RightUpperArm",0.17},{2.97,0.81,0.531,"RightLowerArm","RightUpperArm",0.06},{3.24,0.66,0.436,"RightLowerArm","RightHand",0.05},{3.43,0.4,0.226,"RightLowerArm","RightHand",0.25}},
	{"GrevaL",0.113,{-0.78,-0.4,-0.677,"LeftUpperLeg","Hips",0.05},{-0.93,-0.78,-0.786,"LeftUpperLeg","RightUpperLeg",0.02},{-1.03,-1.28,-0.883,"LeftUpperLeg"},{-1.19,-1.7,-0.389,"LeftUpperLeg","LeftLowerLeg",0.11},{-1.25,-2.12,-0.907,"LeftLowerLeg","LeftUpperLeg",0.41},{-1.14,-2.54,-0.836,"LeftLowerLeg","LeftUpperLeg",0.1},{-1.35,-3.04,-0.458,"LeftLowerLeg"},{-1.4,-3.62,-0.334,"LeftLowerLeg","LeftFoot",0.07}},
	{"GrevaR",0.114,{1.09,-0.52,-0.703,"RightUpperLeg","LeftUpperLeg",0.03},{1.19,-0.97,-0.8,"RightUpperLeg"},{1.32,-1.35,-0.879,"RightUpperLeg"},{1.27,-1.81,-0.85,"RightUpperLeg","RightLowerLeg",0.15},{1.46,-2.14,-0.931,"RightLowerLeg","RightUpperLeg",0.46},{1.37,-2.56,-0.812,"RightLowerLeg","RightUpperLeg",0.11},{1.5,-3.04,-0.544,"RightLowerLeg"},{1.57,-3.6,-0.333,"RightLowerLeg","RightFoot",0.05}}
}

-- A crosta esfria no rastro. O âmbar fica na frente do fluxo.
local C,N=ColorSequenceKeypoint.new,NumberSequenceKeypoint.new
local crust=ColorSequence.new({C(0,RGB(131,14,4)),C(.56,RGB(230,44,1)),C(1,RGB(255,85,3))})
local molten=ColorSequence.new({C(0,RGB(255,85,3)),C(.62,RGB(255,168,11)),C(.84,RGB(255,196,48)),C(1,RGB(245,76,3))})

local function attach(m,name)
	local a=Instance.new("Attachment")
	a.Name=name
	a.Parent=m
	return a
end

local function ribbon(m,tex,tip,hot)
	local a,b=attach(m,"Leito"),attach(m,"Frente")
	local z=Instance.new("Beam")
	z.Name="Magma"
	z.Attachment0,z.Attachment1=a,b
	z.Segments=6
	z.FaceCamera=true
	z.Enabled=false
	z.LightInfluence=0
	z.LightEmission=.21
	z.Brightness=1.6
	z.Color=if tip then molten else crust
	z.Transparency=if tip then NumberSequence.new({N(0,.11),N(.78,.04),N(1,.49)}) else NumberSequence.new(.84,.11)
	z.Parent=a
	local shine
	if tip and hot then
		shine=z:Clone()
		shine.Name="CalorDoVeio"
		shine.Texture=tex.Glow
		shine.TextureSpeed=0
		shine.LightEmission=.57
		shine.Color=ColorSequence.new(RGB(255,47,2),RGB(255,122,3))
		shine.Transparency=NumberSequence.new(.1)
		shine.Brightness=2.25
		shine.Parent=a
	end
	return {a=a,b=b,z=z,shine=shine}
end

local function frame(p,x)
	if x.Magnitude<.0001 then return CFrame.new(p) end
	x=x.Unit
	local z=x:Cross(if math.abs(x.Z)<.95 then Vector3.zAxis else Vector3.yAxis).Unit
	return CFrame.fromMatrix(p,x,z:Cross(x),z)
end

local function render(item,a,b,da,db,w1,w2)
	local z=item.z
	local len=(b-a).Magnitude
	if len<.015 then
		z.Enabled=false
		if item.shine then item.shine.Enabled=false end
		return
	end
	item.a.WorldCFrame=frame(a,da)
	item.b.WorldCFrame=frame(b,db)
	z.CurveSize0=math.min(len*.48,da.Magnitude)
	z.CurveSize1=math.min(len*.48,db.Magnitude)
	z.Width0,z.Width1=w1*.245,w2*.245
	z.Enabled=true
	local halo=item.shine
	if halo then
		halo.CurveSize0,halo.CurveSize1=z.CurveSize0,z.CurveSize1
		halo.Width0,halo.Width1=w1*1.62,w2*1.61
		halo.Enabled=true
	end
end

local function stopRiver(r)
	r.first.z.Enabled=false
	r.last.z.Enabled=false
	if r.last.shine then r.last.shine.Enabled=false end
end

-- Catmull-Rom mantém o veio aderido à superfície enquanto a ponta avança.
local function sample(pts,t)
	local n=#pts
	local k=clamp(t,0,1)*(n-1)
	local j=math.min(n-1,math.floor(k)+1)
	local f=k-j+1
	local p,q=pts[j],pts[j+1]
	local a=(q-pts[math.max(1,j-1)])*.5
	local b=(pts[math.min(n,j+2)]-p)*.5
	local d=q-p
	local c=3*d-2*a-b
	local e=a+b-2*d
	return p+(a+(c+e*f)*f)*f, (a+(2*c+3*e*f)*f)*(n-1)
end

local function stream(r,head,tail,w)
	local mid=tail+(head-tail)*.64
	local a,x=sample(r.points,tail)
	local b,y=sample(r.points,mid)
	local c,z=sample(r.points,head)
	local left,right=(mid-tail)/3,(head-mid)/3
	render(r.first,a,b,x*left,y*left,w*.09,w*.84)
	render(r.last,b,c,y*right,z*right,w*.84,w*.49)
	r.endPos=c
end

local function river(s,mesh,name,width,seed,tex)
	local r={name=name,w=width*4.6,phase=seed,points={},bind={},first=ribbon(mesh,tex),last=ribbon(mesh,tex,true,s.localGlow)}
	table.insert(s.list,r)
	s.byName[name]=r
	return r
end

local function mantle(s,mesh,tex,track)
	local at=attach(mesh,"Reverberacao")
	local glow=Instance.new("BillboardGui")
	glow.Name="Rescaldo"
	glow.Enabled=false
	glow.Size=UDim2.fromScale(2.7,2.8)
	glow.LightInfluence=0
	glow.Brightness=1.65
	glow.Parent=at
	local img=Instance.new("ImageLabel")
	img.BackgroundTransparency=1
	img.Size=UDim2.fromScale(1,1)
	img.Image=tex.Glow
	img.ImageColor3=RGB(255,72,4)
	img.Parent=glow
	local ember=Instance.new("ParticleEmitter")
	ember.Name="Fagulhas"
	ember.Enabled=false
	ember.Rate=0
	ember.Texture=tex.Spark
	ember.EmissionDirection=Enum.NormalId.Top
	ember.Lifetime=NumberRange.new(.46,.81)
	ember.Speed=NumberRange.new(1.6,3.3)
	ember.Drag=1.4
	ember.SpreadAngle=Vector2.new(36,36)
	ember.Acceleration=V(0,3.4,0)
	ember.LightEmission=.78
	ember.LightInfluence=0
	ember.Brightness=2.6
	ember.Orientation=Enum.ParticleOrientation.VelocityParallel
	ember.Color=ColorSequence.new(RGB(255,201,55),RGB(213,34,2))
	ember.Size=NumberSequence.new(.19,.02)
	ember.Transparency=NumberSequence.new(.04,1)
	ember.Parent=at
	table.insert(s.vents,{at=at,glow=glow,img=img,ember=ember,track=s.byName[track]})
end

local function droplet(mesh,tex)
	local d=Instance.new("Part")
	d.Name="GotaBasalto"
	d.Shape=Enum.PartType.Ball
	d.Anchored=true
	d.CanCollide=false
	d.CanTouch=false
	d.CanQuery=false
	d.CastShadow=false
	d.Material=Enum.Material.Neon
	d.Color=RGB(255,99,13)
	d.Transparency=1
	d.Size=Vector3.one*.12
	d.Parent=mesh
	local a=attach(d,"Contato")
	local vapor=Instance.new("ParticleEmitter")
	vapor.Name="VaporBreve"
	vapor.Enabled=false
	vapor.Rate=0
	vapor.Texture=tex.Smoke
	vapor.Lifetime=NumberRange.new(.32,.49)
	vapor.Speed=NumberRange.new(1,1.8)
	vapor.Acceleration=V(0,2.4,0)
	vapor.SpreadAngle=Vector2.new(18,18)
	vapor.Rotation=NumberRange.new(-90,90)
	vapor.RotSpeed=NumberRange.new(-40,40)
	vapor.Color=ColorSequence.new(RGB(255,173,92),RGB(148,124,116))
	vapor.Size=NumberSequence.new(.29,.82)
	vapor.Transparency=NumberSequence.new(.42,1)
	vapor.Parent=a
	return {part=d,vapor=vapor,cord=ribbon(mesh,tex),timer=0}
end

function Brasa.new(mesh,h,tex,isLocal,st)

	local s={list={},byName={},localGlow=isLocal,t=0,dt=0,drop=droplet(mesh,tex),nextAt=2.15,count=0,h=h,binds={}}
	local scale=mesh.Size/mesh.MeshSize
	local function bind(name)
		if not name then return end
		local record=s.binds[name]
		if not record then
			local b=st.bones[name]
			record={bone=b,inv=b.WorldCFrame:ToObjectSpace(mesh.CFrame)}
			s.binds[name]=record
		end
		return record
	end
	for i,path in paths do
		local r=river(s,mesh,path[1],path[2],(i*.382)%1,tex)
		for j=3,#path do
			local v=path[j]
			local pos=V(v[1],v[2],v[3]+math.sign(v[3])*(if path[1]:find('Manto') then .105 else .056))*scale
			local a,b=bind(v[4]),bind(v[5])
			table.insert(r.bind,{a=a,pa=a.inv*pos,b=b,pb=b and b.inv*pos,w=v[6]})
		end
	end
	s.vents={}
	for _,name in {"OmbroL","OmbroR","PulsoL","PulsoR","MantoL","MantoR","GrevaL","GrevaR"} do
		mantle(s,mesh,tex,name)
	end
	local weapon=st.weapons[1] and st.weapons[1].part
	if weapon then
		s.blade=weapon
		for _,sign in {-1,1} do
			local r=river(s,weapon,"Fio"..sign,.185,0,tex)
			r.blade=true
			r.raw={V(0,.424,.022*sign),V(-.008,.34,.045*sign),V(.009,.245,.042*sign),
				V(-.007,.15,.041*sign),V(.004,.055,.046*sign),V(-.009,-.006,.042*sign),V(0,-.079,.043*sign)}
			local edge=river(s,weapon,"Borda"..sign,.122,0,tex)
			edge.blade=true
			edge.edge=true
			edge.raw={V(.004,.253,.036*sign),V(.021,.246,.031*sign),V(.036,.226,.024*sign),
				V(.052,.211,.013*sign),V(.066,.19,.007*sign),V(.075,.18,.002*sign)}
		end
	end
	if isLocal then
		local a=attach(mesh,"Calor")
		a.Position=V(-.1,.02,-.31)*h
		local light=Instance.new("PointLight")
		light.Color=RGB(255,121,50)
		light.Shadows=false
		light.Enabled=false
		light.Range=.86*h
		light.Parent=a
		s.light=light
	end
	local rp=RaycastParams.new()
	rp.FilterType=Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances={st.model,st.visual}
	rp.RespectCanCollide=true
	s.ray=rp
	return s
end

local function clearDrop(d)
	d.mode=nil
	d.part.Transparency=1
	d.cord.z.Enabled=false
	d.vapor:Clear()
end

function Brasa.hide(s)
	if not s.on then return end
	s.on=false
	for _,r in s.list do
		stopRiver(r)
	end
	for _,v in s.vents do v.glow.Enabled=false v.ember:Clear() end
	if s.light then s.light.Enabled=false end
	clearDrop(s.drop)
	s.nextAt=s.t+2
end

local function updateDrop(s,st,dt,canDrip)
	local d=s.drop
	local p=d.part
	if not d.mode then
		if not canDrip or s.t<s.nextAt then return end
		local fromBlade=s.count%3~=1 and s.blade~=nil
		local src=if fromBlade then s.byName["Borda1"] else s.byName.PulsoL
		if not src or not src.last.z.Enabled or src.head<.935 then return end
		if fromBlade and (st.wHidden or s.blade.CFrame.RightVector.Y>-.45) then return end
		d.blade=fromBlade
		d.source=src
		d.mode="form"
		d.timer=0
		d.radius=if fromBlade then .158 else .122
		p.Color=RGB(255,119,16)
		s.nextAt=s.t+3.05+.42*sin(s.t*1.73)
		s.count+=1
	end
	d.timer+=dt
	if d.mode=="form" then
		if not canDrip or (d.blade and (st.wHidden or s.blade.CFrame.RightVector.Y>-.32)) then clearDrop(d) return end
		local u=clamp(d.timer/.48,0,1)
		local at=d.source.endPos
		local thick=d.radius*(.32+.68*math.sqrt(u))
		local bottom=at-Vector3.yAxis*(.037+.078*u+.19*u^4)
		p.Size=V(thick,thick*(1+.55*u),thick)
		p.CFrame=CFrame.new(bottom)
		p.Transparency=1-clamp(4*u,0,1)
		render(d.cord,at,bottom,-Vector3.yAxis*.06,-Vector3.yAxis*.1,.46*(1-.93*u^3),thick*3)
		if u>=1 then
			d.cord.z.Enabled=false
			d.mode="air"
			d.timer=0
			local v=st.root.AssemblyLinearVelocity
			d.vel=V(v.X*.32,-1.8,v.Z*.32)
		end
	elseif d.mode=="air" then
		local dv=V(0,-39*dt,0)
		local step=(d.vel+dv*.5)*dt
		local hit=workspace:Raycast(p.Position,step,s.ray)
		d.vel+=dv
		if hit then
			if hit.Normal.Y<.4 then clearDrop(d) return end
			d.mode="contact"
			d.timer=0
			local n=hit.Normal
			local x=n:Cross(Vector3.zAxis).Unit
			p.CFrame=CFrame.fromMatrix(hit.Position+n*.03,x,n)
			p.Size=V(.26,.065,.23)
			d.vapor:Emit(2)
		elseif d.timer>.93 then
			clearDrop(d)
		else
			p.CFrame+=step
			p.Size=V(d.radius,d.radius*(1.6+math.min(.9,d.timer*3)),d.radius)
		end
	else
		local u=clamp(d.timer/.52,0,1)
		local w=.24+.29*(1-(1-u)^5)
		p.Size=V(w,.057,w*.81)
		p.Color=RGB(255,128,19):Lerp(RGB(66,19,14),u^.62)
		p.Transparency=u*u
		if u>=1 then clearDrop(d) end
	end
end

function Brasa.update(s,st,dt,dist)
	if st.hidden or st.inkHidden or st.abHid or st.dashOn or st.hum.Health<=0 or dist>104 then
		Brasa.hide(s)
		return
	end
	s.dt+=dt
	if s.on and dist>46 and s.dt<.053 then return end
	dt=math.min(s.dt,.12)
	s.dt=0
	s.t+=dt
	s.on=true
	local t=s.t
	local speed=st.pv.MoveSpeedNorm or 0
	local pressure=.5+.28*sin(2.3*t)+.22*sin(3.72*t)
	if s.light then
		s.light.Enabled=true
		s.light.Brightness=1.01+.29*pressure
	end
	for _,b in s.binds do b.cf=b.bone.TransformedWorldCFrame end
	local blade=s.blade
	local scale=blade and blade.Size/blade.MeshSize
	local upright=blade and blade.CFrame.RightVector.Y<-.32
	for i,r in s.list do
		r.skipped=false
		if (r.blade and st.wHidden) or ((dist>62 or st.reducedFX) and (i%2==0 or r.edge)) then
			r.skipped=true
			stopRiver(r)
			continue
		end
		local points=r.points
		if r.blade then
			for j,v in r.raw do points[j]=blade.CFrame*(v*scale) end
		else
			for j,n in r.bind do
				local a=n.a.cf*n.pa
				points[j]=if n.b then a:Lerp(n.b.cf*n.pb,n.w) else a
			end
		end
		local head,tail,w
		if r.blade then
			if r.edge then
				head=clamp((t%3.34-.52)/1.56,.02,1)
				tail=clamp((t%3.34-2.5)/.85,0,.97)
				if not upright and s.drop.mode~="form" then head=.03 tail=0 end
				w=r.w*.95
			else
				local phase=(t/3.34)%1
				head=clamp(phase*1.8+.08,0,1)
				tail=clamp(phase*1.82-.81,0,.985)
				w=r.w*(1.23+.2*pressure)
			end
		else
			local u=(t/(2.78+.21*(i%5))+r.phase)%1
			head=clamp(u*1.74+.055+.029*sin(4*pi*u),0,1)
			tail=clamp((u-.41)*1.69,0,.998)
			w=r.w*(.61+.44*sin(pi*u)+.12*pressure)
		end
		if s.drop.mode=="form" and s.drop.source==r then head=1 tail=math.min(tail,.7) end
		r.head=head
		if head-tail<.048 then
			stopRiver(r)
		else
			stream(r,head,tail,w*clamp((head-tail)*3,0,1))
		end
	end
	for i,v in s.vents do
		local r=v.track
		local visible=dist<60 and not r.skipped and #r.points>=2 and r.head~=nil
		v.glow.Enabled=visible
		if visible then
			local center=sample(r.points,.42+.26*sin(2.13*t+2*i))
			local normal=st.visualCF.RightVector*(if i%2==1 then -1 else 1)
			v.at.WorldCFrame=CFrame.new(center+normal*(if i<5 then .24 else .095))
			v.img.ImageTransparency=.83-.18*sin(pi*r.head)-.05*pressure
			if r.head>=.91 and not v.hot and dist<43 then
				v.ember:Emit(if i<5 then 2 else 1)
			end
			v.hot=r.head>=.91
		end
	end
	if dist<45 then
		updateDrop(s,st,dt,speed<.93 and st.hum.FloorMaterial~=Enum.Material.Air and not st.wHidden and not (st.weapons[1] and st.weapons[1].trail and st.weapons[1].trail.Enabled))
	elseif s.drop.mode then clearDrop(s.drop) end
end

return Brasa
