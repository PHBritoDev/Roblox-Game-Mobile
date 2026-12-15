-- Caldeira de Ignivar. O chão mantém a escala da zona de dano do servidor.
local RS=game.ReplicatedStorage
local Run=game:GetService("RunService")
local Debris=game:GetService("Debris")
local kit=require(RS:WaitForChild("VFXKit"))
local tex=kit.TEX
local event=RS:WaitForChild("RPGRemotes"):WaitForChild("CombatVFXEvent")
local V,C=Vector3.new,Color3.fromRGB
local hot,gold,red,coal=C(255,248,196),C(255,163,27),C(246,50,5),C(74,16,17)
local rand=Random.new()
local mobile=game:GetService("UserInputService").TouchEnabled
local function now() return workspace:GetServerTimeNow() end
local function near(pos,dist) return (workspace.CurrentCamera.CFrame.Position-pos).Magnitude<dist end
local function fire(obj,size,rate)
 local f=Instance.new("ParticleEmitter")
 f.Name="LinguaDeMagma"
 f.Texture=tex.AuraFlame
 f.FlipbookLayout=Enum.ParticleFlipbookLayout.Grid4x4
 f.FlipbookMode=Enum.ParticleFlipbookMode.OneShot
 f.Color=ColorSequence.new({ColorSequenceKeypoint.new(0,hot),ColorSequenceKeypoint.new(.25,gold),ColorSequenceKeypoint.new(.68,red),ColorSequenceKeypoint.new(1,coal)})
 f.LightEmission=.62 f.Brightness=2.3
 f.Size=NumberSequence.new({NumberSequenceKeypoint.new(0,size*.53),NumberSequenceKeypoint.new(.32,size),NumberSequenceKeypoint.new(1,.04)})
 f.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,.13),NumberSequenceKeypoint.new(.61,.21),NumberSequenceKeypoint.new(1,1)})
 f.Lifetime=NumberRange.new(.37,.68) f.Speed=NumberRange.new(size*.47,size*1.38)
 f.Acceleration=V(0,9,0) f.SpreadAngle=Vector2.new(23,23)
 f.Rotation=NumberRange.new(-26,26) f.RotSpeed=NumberRange.new(-45,45)
 f.Rate=rate f.Parent=obj
 return f
end
local function point(obj,p)
 local a=Instance.new("Attachment") a.Name="Escoria" a.Position=p a.Parent=obj return a
end
local function arc(host,col,w)
 local a,b=point(host,Vector3.zero),point(host,Vector3.zero)
 local bm=Instance.new("Beam")
 bm.Attachment0=a bm.Attachment1=b bm.FaceCamera=true bm.Segments=12
 bm.Color=col bm.Brightness=1.55 bm.LightEmission=.53 bm.Width0=w bm.Width1=.03
 bm.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,.72),NumberSequenceKeypoint.new(.22,.03),NumberSequenceKeypoint.new(.72,.12),NumberSequenceKeypoint.new(1,1)})
 bm.Parent=host
 return function(p0,p1,p2,p3,width)
  local u,v=p1-p0,p3-p2
  a.Position=p0 b.Position=p3
  if u.Magnitude>.001 then a.Axis=u.Unit end
  if v.Magnitude>.001 then b.Axis=v.Unit end
  bm.CurveSize0=u.Magnitude bm.CurveSize1=v.Magnitude
  bm.Width0=width
 end,bm
end
local function radial(a) return V(math.cos(a),0,math.sin(a)) end
local up=Vector3.yAxis
local function rupture(host,r,low)
 local n=if low then 5 else 9
 local jets={}
 for i=1,n do
  local az=i*math.pi*2/n
  local stroke,b=arc(host,ColorSequence.new(gold,red),3)
  b.Brightness=2.1 b.LightEmission=.66
  local wind,w=arc(host,ColorSequence.new(C(255,209,135),C(168,211,235)),1)
  w.Texture=tex.Trail w.TextureSpeed=2.3
  jets[i]={az,stroke,wind,rand:NextNumber(.6,1.25),b,w}
 end
 local lt=Instance.new("PointLight",host) lt.Range=39 lt.Color=gold lt.Brightness=5
 local t0=os.clock()
 local con
 con=Run.RenderStepped:Connect(function()
  local t=(os.clock()-t0)/1.12
  if t>=1 or not host.Parent then
   con:Disconnect() lt:Destroy()
   for _,j in jets do j[5]:Destroy() j[6]:Destroy() end
   return
  end
  lt.Brightness=5*(1-t)^4
  for _,j in jets do
   local a=j[1]+.9*t
   local x,z=radial(a),radial(a+math.pi*.5)
   local h=r*j[4]*math.sin(t*math.pi)^.7
   local reach=r*(.09+1.15*(1-(1-t)^3))
   local base=x*(reach*.58)+up*.22
   -- Narizes de fogo desabam para fora enquanto a pressão enrola no sentido contrário.
   j[2](base,base+up*h*1.7-z*4,x*reach+up*h*1.34+z*3,x*(reach+3)+up*(h*.52+.4)+z*7,2.9*(1-t)^1.4)
   local u=j[1]-t*1.6
   local w=reach*(1.17+.21*j[4])
   j[3](radial(u)*w+up*.8,radial(u+.54)*w*1.2+up*(1+h*.22),radial(u+1.08)*w*1.19+up*(h*.42+1),radial(u+1.61)*w+up*(1+h*.68),2.05*(1-t)^.7)
  end
 end)
end
local function pool(pos,d,sword)
 local life=d.ends-now()
 if life<=0 or not near(pos,240) then return end
 local r=d.r
 local low=mobile or not near(pos,92)
 local host=Instance.new("Part")
 host.Name=if sword then "CaldeiraReal" else "Braseiro"
 host.Size=V(1,.05,1) host.Anchored=true host.Transparency=1
 host.CanTouch=false host.CanQuery=false host.CanCollide=false host.CastShadow=false
 host.CFrame=CFrame.new(pos+up*.24) host.Parent=workspace
 Debris:AddItem(host,life+.8)
 local effects={}
 local floor,images=kit.plane("Basalto",host.CFrame*CFrame.Angles(0,rand:NextNumber(0,6.28),0),Vector2.new(r*2,r*2),tex.Crack,red,1.75)
 for _,img in images do img.ImageTransparency=if sword then .12 else .31 end
 Debris:AddItem(floor,life)
 local n=if sword then (if low then 9 else 15) else (if low then 3 else 5)
 local offset=rand:NextNumber(0,6.28)
 local f=fire(host,if sword then 11 else 3,if sword then 9 else 3)
 f:Emit(if sword then 12 else 2)
 table.insert(effects,f)
 local params=RaycastParams.new()
 params.RespectCanCollide=true
 params.FilterDescendantsInstances={workspace:FindFirstChild("DreamcoreRPGEnemies"),game.Players.LocalPlayer.Character}
 local function surface(v)
  local hit=workspace:Raycast(pos+v+up*3.3,-up*7,params)
  return if hit then v+up*(hit.Position.Y-pos.Y) else v
 end
 for i=1,n do
  local a=offset+i*2*math.pi/n
  local x,z=radial(a),radial(a+1.57)
  local p=surface(x*r*rand:NextNumber(.44,.91))
  local endPt=surface(radial(a+.39)*r)
  local brim,b=arc(host,ColorSequence.new(gold,red),1)
  brim(Vector3.zero,p*.3-z*r*.19,p+z*r*.13,endPt,if sword then 1.6 else .88)
  table.insert(effects,b)
  local at=point(host,p)
  local flame=fire(at,if sword then 5.4 else 2.8,if sword then 6 else 3)
  flame:Emit(2)
  table.insert(effects,flame)
 end
 if sword then rupture(host,r,low) end
 task.delay(life,function()
  for _,v in effects do if v.Parent then v.Enabled=false end end
 end)
end
event.OnClientEvent:Connect(function(kind,pos,_,mode,data)
 if kind=="Caldera" then pool(pos,data,mode=="Fenda") end
end)
local enemies=workspace:WaitForChild("DreamcoreRPGEnemies")
local lit={}
local function watch(m)
 local function update()
  if m:GetAttribute("CalderaUntil") then lit[m]=true end
 end
 m:GetAttributeChangedSignal("CalderaUntil"):Connect(update)
 update()
end
enemies.ChildAdded:Connect(watch)
for _,m in enemies:GetChildren() do watch(m) end
local function maintain(root,enabled,blade)
 local name=if blade then "FioIncandescente" else "Combustao"
 local old=root:FindFirstChild(name)
 if old then
  if not enabled then
   old.Name="Cinzas"
   for _,a in old:GetChildren() do if a:IsA("ParticleEmitter") then a.Enabled=false end end
   Debris:AddItem(old,.7)
  end
  return
 end
 if not enabled then return end
 local a=point(root,Vector3.zero) a.Name=name
 if blade then
  local tip,base=root:FindFirstChild("BladeTip"),root:FindFirstChild("BladeBase")
  for i=1,3 do
   local f=fire(a,1.55,12)
   f.LockedToPart=true
   if tip and base then
    local pos=base.Position:Lerp(tip.Position,(i-.35)/3)
    f.Shape=Enum.ParticleEmitterShape.Box
    f.VelocityInheritance=0
    if i==1 then a.Position=pos else
     local node=point(root,pos) node.Name="Fagulha"
     f.Parent=node
     a:GetPropertyChangedSignal("Name"):Once(function() f.Enabled=false Debris:AddItem(node,.7) end)
    end
   end
  end
 else
  local sz=math.clamp(root.Size.Y*1.28,3.5,10)
  a.Position=V(0,-sz*.28,0)
  local f=fire(a,sz*.73,if mobile then 9 else 13)
  f.VelocityInheritance=.45
  f:Emit(4)
  -- Duas faíscas laterais sobem pelas costelas, fora do volume do torso.
  for _,d in {-1,1} do
   local at=point(root,V(d*root.Size.X*.41,sz*(if d==1 then .08 else -.07),root.Size.Z*.26))
   local tongues=fire(at,sz*.48,if mobile then 6 else 10)
   tongues.ZOffset=.38
   tongues.VelocityInheritance=.6
   tongues:Emit(3)
   a:GetPropertyChangedSignal("Name"):Once(function() tongues.Enabled=false Debris:AddItem(at,.7) end)
  end
 end
end
while task.wait(.12) do
 local t=now()
 for m in lit do
  if not m.Parent or (m:GetAttribute("CalderaUntil") or 0)<=t then lit[m]=nil end
  local r=m:FindFirstChild("HumanoidRootPart")
  if r then maintain(r,(m:GetAttribute("CalderaUntil") or 0)>t and near(r.Position,185),false) end
 end
 local q=RS:FindFirstChild("SkinRigQuery")
 if q then
  for _,p in game.Players:GetPlayers() do
   local c=p.Character
   if c and c:GetAttribute("Skin")=="TT3" then
    local rig=q:Invoke(c)
    local w=rig and rig.weapons and rig.weapons[1]
    if w and w.Parent then maintain(w,(c:GetAttribute("LavaEdgeUntil") or 0)>t and w.LocalTransparencyModifier<.5,true) end
   end
  end
 end
end