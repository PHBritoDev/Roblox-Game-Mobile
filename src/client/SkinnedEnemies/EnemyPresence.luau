-- Pontos de superfície no referencial do modelo, medidos a partir de Head em repouso.
-- Em Sakura os pontos são normalizados separadamente pelos três eixos de Rig_Head.
local RS=game:GetService("ReplicatedStorage")
local Tex=require(RS:WaitForChild("VFXKit")).TEX
local M={}
local V,C,cf=Vector3.new,Color3.fromRGB,CFrame.new
local sin,cos,pi=math.sin,math.cos,math.pi
local atlas={
 -- largura / altura, proporção da fenda, ângulo, centros
 E01={.049,.87,0,{.0566,.1627,-.10784},{-.07257,.16271,-.10773}},
 E02={.039,.51,21,{.05013,.09724,.00894},{-.0553,.1016,.00987}},
 E03={.027,.28,24,{.0331,.00562,-.13177},{-.03179,.00569,-.13289}},
 E04={.034,.39,30,{.03389,-.09138,-.04262},{-.03246,-.09143,-.04179}},
 E05={.014,.43,32,{.03136,.07395,-.17075},{-.03111,.07466,-.17138}},
 E06={.022,.32,34,{.03967,-.03702,-.0129},{-.00727,-.02786,-.02823}},
 E07={.019,.29,26,{-.00239,-.01241,-.05885},{-.04055,-.01375,-.05319}},
 E08={.016,.37,35,{.02513,.01060,-.04202},{-.00956,.01013,-.04837}},
 E09={.016,.85,0,{.00676,-.01459,-.06112},{-.04027,-.0154,-.04878},{.00697,-.04049,-.05175},{-.03745,-.04163,-.04301}},
 E10={.021,.78,8,{.02847,-.04783,-.13162},{-.02752,-.04501,-.13245}},
 E11={.046,.62,7,{.04684,.05381,-.13309},{-.04973,.06114,-.13299}},
 E12={.027,.64,8,{.03237,.04220,-.11485},{-.02811,.04273,-.11705}},
 E13={.021,.75,6,{.01715,.00297,-.03656},{-.03008,.00444,-.03638}},
 E14={.018,.68,10,{.01686,.06393,-.05738},{-.0233,.06503,-.05758}},
 E15={.018,.77,6,{.02155,.0418,-.10569},{-.02305,.04181,-.10501}},
 EnemyWeak_N2={.075,1,0,{.12889,-.25034,-.32665},{-.12452,-.25044,-.33094}},
 EnemyStrong_N3={.237,.24,23,{.17704,.02119,-.42563},{-.1825,.01821,-.42350}},
 MiniBoss_N4={.061,.28,27,{.08308,-.27671,-.13814},{-.07806,-.28037,-.15474}},
 FinalBoss_N5={.119,.28,29,{.12543,-.12357,-.36402},{-.13236,-.13087,-.35537}}
}
local function solid(parent,name,size,tint)
 local p=Instance.new("Part")
 p.Name=name p.Anchored=true p.CastShadow=false p.CanQuery=false p.CanCollide=false p.CanTouch=false
 p.Size=size p.Material=Enum.Material.Neon p.Color=tint p.Transparency=1
 p.Parent=parent
 return p
end
local function sprite(host,tex,size,col,alpha)
 local img=Instance.new("ImageLabel")
 img.BackgroundTransparency=1 img.AnchorPoint=Vector2.new(.5,.5)
 img.Position=UDim2.fromScale(.5,.5) img.Size=UDim2.fromScale(size.X,size.Y)
 img.Image=tex img.ImageColor3=col img.ImageTransparency=alpha img.Parent=host
 return img
end
local function newEyes(s,a)
 local rest=not s.classic and s.restModel.Head
 local unit=if s.classic then s.head.Size else Vector3.one*(s.importH or s.H)
 local eyes={}
 for i=4,#a do
  local lower=i>5
  local w=unit.X*a[1]*.92*(if lower then .72 else 1)
  local p=solid(s.model,"OlharRubro",V(w,w*a[2],w*.27),C(185,1,5))
  -- O primitivo Ball renderiza uma esfera mesmo em olhos estreitos.
  -- Malha elipsoidal curta, com o eixo longo acompanhando a pálpebra.
  local mesh=Instance.new("SpecialMesh")
  mesh.MeshType=Enum.MeshType.Sphere
  mesh.Scale=if a[2]>.56 then V(.55,.52,.68) else V(.77,.69,.68)
  mesh.Parent=p
  local q=a[i]
  local loc=cf(unit*V(q[1],q[2],q[3]))*cf(0,0,-w*.088)*CFrame.Angles(0,0,math.rad(a[3])*(if i%2==0 then 1 else -1))
  if rest then loc=rest.Rotation:Inverse()*loc end
  local glow=Instance.new("BillboardGui")
  glow.Name="Reflexo" glow.Size=UDim2.fromScale(w*2.57,w*2.57)
  glow.AlwaysOnTop=false glow.LightInfluence=0 glow.Brightness=1.5
  glow.Enabled=false glow.Parent=p
  local bloom=sprite(glow,Tex.Glow,Vector2.new(.88,.29+.4*a[2]),C(255,0,6),if lower then .68 elseif s.skin=="E04" then .08 elseif a[2]>.56 then .22 else .39)
  local iris=sprite(glow,Tex.Glow,Vector2.new(.30,.16),C(255,186,156),.09)
  iris.ZIndex=2
  local vertical=s.skin=="E10" or s.skin=="E08"
  local streak=sprite(glow,Tex.Glow,if vertical then Vector2.new(.069,1) else Vector2.new(.96,.046),C(255,22,22),if lower then .72 else .23)
  table.insert(eyes,{p=p,rel=loc,gui=glow,iris=iris,line=streak,w=w})
 end
 s.gaze=eyes
end
local function gaze(s,on,dist)
 local a=atlas[s.skin]
 if not a then return end
 local h=if s.classic then s.head else s.bones.Head
 if not h then return end
 if not on or dist>185 or (not s.gaze and dist>166) then
  if s.gaze then for _,e in s.gaze do e.p:Destroy() end s.gaze=nil end
  return
 end
 if not s.gaze then newEyes(s,a) end
 local world=if s.classic then h.CFrame else h.TransformedWorldCFrame
 local cam=workspace.CurrentCamera.CFrame
 local visible=dist<160
 for _,e in s.gaze do
  local pose=world*e.rel
  local front=pose.LookVector:Dot((cam.Position-pose.Position).Unit)
  local facing=math.clamp((front-.06)*3.4,0,1)
  e.p.CFrame=pose
  e.p.Transparency=1-facing*.74
  e.gui.Enabled=visible and front>.27
  if e.gui.Enabled then
   e.gui.StudsOffsetWorldSpace=pose.LookVector*e.w*.165
   local right=world.RightVector
   if not s.classic then right=(world*s.restModel.Head.Rotation:Inverse()).RightVector end
   e.line.Rotation=math.deg(math.atan2(-right:Dot(cam.UpVector),right:Dot(cam.RightVector)))%180
   e.iris.ImageTransparency=.17+.06*sin(3*s.t)
  end
 end
end
local brush=require(RS:WaitForChild("TracoVivo"))
local palettes={
 FinalBoss_N5={C(243,19,98),C(255,193,211),Tex.Petal,21},
 E04={C(255,49,0),C(255,190,35),Tex.Spark,24},
 E10={C(222,3,36),C(255,54,65),Tex.Shard,18},
 E15={C(5,155,254),C(255,203,64),Tex.Flare,16}
}
local function sigil(host,pal,flower)
 local a=Instance.new("Attachment",host)
 local g=Instance.new("BillboardGui",a)
 g.LightInfluence=0 g.Brightness=1.6
 sprite(g,Tex.Glow,Vector2.one,pal[1],.12)
 if flower then
  for i=0,4 do
   local r=i*pi*.4
   local petal=sprite(g,Tex.Petal,Vector2.new(.28,.37),pal[2],.02)
   petal.Position=UDim2.fromScale(.5+.18*sin(r),.5-.18*cos(r))
   petal.Rotation=i*72
  end
 end
 local star=sprite(g,Tex.Flare,Vector2.one*(if flower then .42 else .79),if flower then C(255,217,72) else pal[2],0)
 return function(pos,size,angle)
  a.Position=pos g.Size=UDim2.fromScale(size,size)
  star.Rotation=angle
 end
end
local function awaken(s,pal)
 local host=solid(s.model,"Furia_"..s.skin,Vector3.one*.1,pal[1])
 local socket=Instance.new("Attachment",host)
 local lamp=Instance.new("PointLight",socket)
 lamp.Shadows=false lamp.Color=pal[1]:Lerp(pal[2],.27) lamp.Brightness=0
 local f={host=host,lamp=lamp,k=0,lines={},motes={},nodes={}}
 for i=1,6 do f.nodes[i]=sigil(host,pal,s.skin=="FinalBoss_N5" and i<=4) end
 for i=1,14 do
  local n=(i-1)%7+1
  if s.skin=="E10" and (n==1 or n==3) then
   f.lines[i]=brush(host,C(20,1,33),nil,true)
  elseif s.skin=="E15" then
   f.lines[i]=if n%2==1 then brush(host,C(240,133,8),C(255,233,134)) else brush(host,C(0,130,255),C(106,245,255))
  else f.lines[i]=brush(host,pal[1],pal[2]) end
 end
 for i=1,pal[4] do
  local a=Instance.new("Attachment",host)
  local gui=Instance.new("BillboardGui",a)
  gui.LightInfluence=0 gui.Brightness=1.85 gui.AlwaysOnTop=false
  local img=sprite(gui,pal[3],Vector2.one,if i%3==1 then pal[2] else pal[1],.15)
  f.motes[i]={a,gui,img}
 end
 s.mantle=f
end
local function draw(s,f,dist)
 local k=f.k
 local t=s.t
 local H=if s.classic then s.root.Size.Y else s.H
 local base=if s.classic then s.root.CFrame else s.visualCF
 if not base then return end
 local chest=if s.classic then s.model:FindFirstChild("Rig_Torso") else s.bones.Chest or s.bones.Spine
 local center=if not chest then base.Position elseif s.classic then chest.Position else chest.TransformedWorldCFrame.Position
 local cf0=cf(center)*base.Rotation
 f.host.CFrame=cf0
 local sak=s.skin=="FinalBoss_N5"
 local lava=s.skin=="E04"
 local night=s.skin=="E10"
 f.lamp.Parent.Position=V(0,.008,-.192)*H
 f.lamp.Range=H*.68
 f.lamp.Enabled=dist<90
 f.lamp.Brightness=(if s.skin=="E15" then .85 else 2.06)*k*(.87+.13*sin(t*2.65))
 local function limb(name,def)
  local b=if s.classic then s.model:FindFirstChild("Rig_"..name) else s.bones[name]
  if not b then return def end
  return cf0:PointToObjectSpace(if s.classic then b.Position else b.TransformedWorldCFrame.Position)/H
 end
 local function line(i,a,b,c,d,w)
  f.lines[i](a*H,b*H,c*H,d*H,w*H*k)
 end
 for j,side in {"Right","Left"} do
  local d=if j==1 then 1 else -1
  local function v(x,y,z) return V(x*d,y,z) end
  local i=7*(j-1)
  local wave=sin(t*2.4+j*.82)
  local x=.029*wave
  local y=.038*cos(t*1.76+j*.53)
  local hand=limb(side.."Hand",v(.23,-.18,0))
  local function mark(n,p,w)
   f.nodes[j+2*n](p*H,w*H*k*(.95+.08*wave),t*18*d+45*n)
  end
  if sak then
   -- Um ramo abre em dois botões. A cauda de seda se enrosca ao redor do braço.
   local a,b,c=v(.47+x,.245+y,.06),v(.34+x,.385+y,.085),v(.435+x,-.117+y,-.08)
   local fork=v(.365+x,.055,.045)
   line(i+1,v(.06,-.39,.09),v(.32,-.31,.06),v(.49+x,.04,.04),a,.043)
   line(i+2,fork,v(.44,.18,.06),v(.24+x,.22,.07),b,.026)
   line(i+3,fork,v(.47+x,.08,.06),v(.57,.12,.05),v(.52+x,.21+y,.07),.016)
   line(i+4,v(.06,-.32,.14),v(.29,-.4,-.24),v(.52,-.25,-.16),c,.024)
   line(i+5,c,v(.42,.01,-.05),v(.27,.04,.02),v(.14,-.06,.14),.018)
   line(i+6,v(.16,-.39,.16),v(.49,-.24,.14),v(.53,.06,.08),a,.012)
   line(i+7,v(.09,.04,.15),v(.25,.06,.15),v(.2,.24,.1),b,.017)
   mark(0,a,.254) mark(1,b,.173) mark(2,c,.165)
  elseif lava then
   -- Três línguas de fogo deslocadas em fase, com cristas afiadas.
   for n=1,3 do
    local h=sin(4.9*t+2*n+j)*.72+.28*cos(t*7.2+n)
    local foot=v(.09+n*.056,-.29+n*.025,.07)
    local tip=v(.30+.092*n+.037*h,.045+n*.066+.065*cos(t*4+n+j),-.04)
    local a=v(.46+.02*n,-.28+x,-.12)
    local b=v(.19+.075*n+.065*h,.065,-.13)
    line(i+2*n-1,foot,a,b,tip,.055+.015*h)
    line(i+2*n,foot,a+v(.07,.02,.04),b+v(.07,.016,-.06),tip+v(.02,-.094+y,0),.023)
   end
   line(i+7,hand,hand+v(.19,-.065,-.11),hand+v(.05+x,.15,-.05),hand+v(.138+x,.27+y,0),.044)
   mark(0,hand,.28) mark(1,v(.39+x,-.058+y,-.1),.38) mark(2,v(.48+x,.12+y,-.08),.19)
  elseif night then
   -- Foices de sombra com fio vermelho e duas fendas vivas.
   local c=v(.48+x,-.09+y,-.136)
   for n=1,2 do
    local tip=v(.455+.132*n+x,.46-.42*n+y,.02)
    local a=v(.45+.15*n,.18-.4*n,-.19)
    local b=v(.26+.12*n+x,-.42+.25*n,-.155)
    local start=v(.05,-.31+.19*n,.09)
    line(i+n*2-1,start,b,a,tip,.129)
    line(i+n*2,start,b+v(.03,.054,-.025),a+v(.015,.045,-.025),tip,.03)
   end
   local l,r=c-v(.125,.023,0),c+v(.125,.023,0)
   line(i+5,l,c+v(-.03,.063,0),c+v(.052,.052,0),r,.024)
   line(i+6,r,c+v(.03,-.06,0),c+v(-.052,-.05,0),l,.017)
   line(i+7,c+v(0,.055,0),c,c,c-v(0,.066,0),.031)
   mark(0,c,.19) mark(1,hand,.19) mark(2,v(.51+x,-.26+y,-.08),.11)
  else
   -- Meridianos do astrolábio, com fragmentos de ouro sob as asas.
   local a,b=v(.025,.417+.013*wave,.17),v(.598+x,.05+y,.12)
   local endP=v(.36+x,-.357+y,-.04)
   line(i+1,a,v(.32,.419,.18),v(.54+x,.27,.18),b,.021)
   line(i+2,a,v(.26,.37,.12),v(.43,.27,.12),b,.011)
   line(i+3,b,v(.65,-.13,.11),v(.4,-.41,.12),v(.125,-.414+y,.05),.019)
   line(i+4,v(.05,-.18,.05),v(.19,-.37,-.14),v(.48,-.39,-.04),v(.63+x,-.195+y,0),.024)
   line(i+5,v(.135,-.16,-.036),v(.205,-.234,-.14),v(.28,-.3,-.09),endP,.028)
   line(i+6,hand,hand+v(.093,-.035,-.1),hand+v(.118,-.155,-.1),endP,.014)
   line(i+7,b+v(0,.111,0),b,b,b-v(0,.125,0),.021)
   mark(0,a,.157) mark(1,b,.24) mark(2,endP,.148)
  end
 end
 for i,obj in f.motes do
  local a,gui,img=obj[1],obj[2],obj[3]
  gui.Enabled=dist<95 or i%2==1
  if not gui.Enabled then continue end
  local d=if i%2==0 then 1 else -1
  local u=(i*.618034+t*(if lava then .66 elseif night then .32 else .235))%1
  local p=u*pi*1.52+i*1.31+sin(t*.83+i)*.45
  local q=sin(u*pi)
  local size
  if sak then
   a.Position=V(d*(.418+.133*sin(p)),.392-.754*u,.11*cos(p)-.045)*H
   size=.069 img.Rotation=p*57
  elseif lava then
   a.Position=V(d*(.265+.264*u+.089*sin(p)),-.21+.49*u,.08*cos(p))*H
   size=.061 img.Rotation=90-d*(10+12*sin(p))
  elseif night then
   a.Position=V(d*(.61-.37*u+.072*sin(p)),-.32+.4*u,.09*cos(p))*H
   size=.076 img.Rotation=45+d*32*u
  else
   a.Position=V(d*(.26+.31*sin(pi*u)),.31-.6*u,.09*cos(p))*H
   size=.097 img.Rotation=45
  end
  gui.Size=UDim2.fromScale(size*H*q*k,size*H*q*k)
  img.ImageTransparency=1-.9*q*k
 end
end
function M.clear(s)
 if s.gaze then for _,eye in s.gaze do eye.p:Destroy() end s.gaze=nil end
 if s.mantle then s.mantle.host:Destroy() s.mantle=nil end
end
function M.update(s,dt,dist)
 local m=s.model
 local state=m:GetAttribute("ActionState")
 if s.hidden or s.inkHidden or s.dashOn or state=="Hidden" or state=="Defeated" or dist>190 or (m:GetAttribute("Health") or 1)<=0 then
  M.clear(s) return
 end
 gaze(s,RS:GetAttribute("AuroraEventActive")==true,dist)
 local pal=palettes[s.skin]
 local active=pal and m:GetAttribute("BossFury")==true and dist<168
 if active and not s.mantle then awaken(s,pal) end
 local f=s.mantle
 if f then
  f.k+=( (if active then 1 else 0)-f.k)*(1-math.exp(-dt*5))
  if not active and f.k<.025 then f.host:Destroy() s.mantle=nil else draw(s,f,dist) end
 end
end
local classic={}
local nextCheck=0
function M.classic(folder,dt,cam)
 if not folder then return end
 if os.clock()>=nextCheck then
  nextCheck=os.clock()+.45
  for _,m in folder:GetChildren() do
   local key=m:GetAttribute("EnemyKey")
   if not classic[m] and not m:GetAttribute("Skin") and atlas[key] then
    local h=m:FindFirstChild("Rig_Head")
    local root=m:FindFirstChild("HumanoidRootPart")
    if h and root then classic[m]={classic=true,model=m,skin=key,root=root,head=h,t=0} end
   end
  end
 end
 local event=RS:GetAttribute("AuroraEventActive")==true
 for m,s in classic do
  if not s.head.Parent or not s.root.Parent or m.Parent~=folder or m:GetAttribute("Skin") then
   M.clear(s) classic[m]=nil
  elseif event or s.gaze or s.mantle or m:GetAttribute("BossFury") then
   s.t+=dt
   M.update(s,dt,(s.root.Position-cam).Magnitude)
  end
 end
end
return M