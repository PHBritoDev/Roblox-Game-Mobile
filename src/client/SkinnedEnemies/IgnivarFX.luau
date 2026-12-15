-- Garra de Ignivar | veios das asas e lâminas térmicas
local FX={}
local Art=require(script.Parent.FlorescerFX)
local V,R=Vector3.new,Color3.fromRGB
local sin,cos=math.sin,math.cos
local N,C=NumberSequenceKeypoint.new,ColorSequenceKeypoint.new
local heat=ColorSequence.new({C(0,R(164,9,6)),C(.34,R(255,68,4)),C(.63,R(255,192,45)),C(.86,R(255,79,4)),C(1,R(207,11,4))})
local fade=NumberSequence.new({N(0,1),N(.22,.16),N(.54,.04),N(.87,.13),N(1,1)})
local function vein(m,tex,name,w)
 local a,b=Art.point(m,name),Art.point(m,name.."Fim")
 local l={a=a,b=b,pieces={},w=w}
 for i=1,2 do
  local z=Instance.new("Beam")
  z.Name=name
  z.Attachment0,z.Attachment1=a,b
  z.FaceCamera=true
  z.Segments=14
  z.Enabled=false
  z.LightInfluence=0
  z.LightEmission=.62
  z.Brightness=1.6
  z.Color=heat
  z.Transparency=fade
  if i==2 then
   z.Color=ColorSequence.new(R(255,39,3),R(255,65,3))
   z.Texture=tex.Glow
   z.TextureMode=Enum.TextureMode.Stretch
   z.TextureLength=1
   z.TextureSpeed=0
   z.Brightness=1.08
  end
  z.Parent=m
  l.pieces[i]=z
 end
 return l
end
local function draw(l,a,b,c,d,k)
 Art.curve(l,a,b,c,d)
 for i,z in l.pieces do
  local w=l.w*k*(if i==1 then 1 else 10)
  z.Width0,z.Width1=w,w*(if i==1 then .045 else .43)
  z.Enabled=true
 end
end
local function vent(m,tex)
 local a=Art.point(m,"Forja")
 local e=Instance.new("ParticleEmitter")
 e.Enabled=false
 e.Texture=tex.Spark
 e.Lifetime=NumberRange.new(.32,.68)
 e.Speed=NumberRange.new(1.3,3.6)
 e.SpreadAngle=Vector2.new(31,31)
 e.Acceleration=V(0,4,0)
 e.LightEmission=.85
 e.LightInfluence=0
 e.Brightness=3
 e.Orientation=Enum.ParticleOrientation.VelocityParallel
 e.Color=ColorSequence.new(R(255,211,75),R(255,43,0))
 e.Size=NumberSequence.new(.23,.015)
 e.Transparency=NumberSequence.new(0,1)
 e.Parent=a
 return e
end
function FX.new(m,h,tex,isLocal,st)
 local s={arms={},t=0,dt=0,k=h/9.8}
 for d=-1,1,2 do
  local side=if d==1 then "Right" else "Left"
  local function bone(n) return st.bones[side..n] end
  local r={wing=bone("Wing3"),base=bone("Wing1"),hand=bone("Hand"),arm=bone("LowerArm"),leg=bone("LowerLeg"),foot=bone("Foot"),lines={},ash=vent(m,tex),coal=vent(m,tex)}
  s.arms[d]=r
  for i,w in {.22,.32,.14,.19,.15,.28,.17,.15} do
   r.lines[i]=vein(m,tex,({"Crista","Labareda","Farpa","Membrana","Veio","Foice","Unha","Greva"})[i],w*s.k)
  end
  local tr=Instance.new("Trail")
  tr.Name="CorteQuente"
  tr.Attachment0,tr.Attachment1=r.lines[6].a,r.lines[6].b
  tr.Enabled=false
  tr.Lifetime=.16
  tr.MinLength=.08
  tr.Color=ColorSequence.new(R(255,155,19),R(222,17,0))
  tr.LightEmission=.74
  tr.Transparency=NumberSequence.new(.44,1)
  tr.WidthScale=NumberSequence.new(1,0)
  tr.Parent=m
  r.tr=tr
 end
 if isLocal then
  s.light=Instance.new("PointLight")
  s.light.Color=R(255,92,34)
  s.light.Range=h*.83
  s.light.Enabled=false
  s.light.Parent=Art.point(m,"Reflexo")
 end
 return s
end
function FX.hide(s)
 if not s.on then return end
 s.on=false
 if s.light then s.light.Enabled=false end
 for _,r in s.arms do
  for _,l in r.lines do for _,z in l.pieces do z.Enabled=false end end
  r.tr.Enabled=false
  r.tr:Clear()
  r.ash:Clear()
  r.coal:Clear()
 end
end
local function pos(b) return b.TransformedWorldCFrame.Position end
function FX.update(s,st,dt,dist)
 if st.hidden or st.inkHidden or st.abHid or st.dashOn or st.hum.Health<=0 or dist>92 then FX.hide(s) return end
 s.dt+=dt
 if s.on and dist>46 and s.dt<.055 then return end
 s.t+=math.min(s.dt,.12)
 s.dt=0
 s.on=true
 local t,k=s.t,s.k
 local cf=st.visualCF
 local y,z=cf.UpVector*k,-cf.LookVector*k
 local fly=st.flyK or 0
 local wind=math.min(st.pv.MoveSpeedNorm or 0,1.5)
 local pulse=.5+.5*sin(3.6*t)
 if s.light then
  s.light.Parent.WorldPosition=pos(st.bones.Spine2)-z*2.4-y*.9
  s.light.Brightness=2.35+.45*pulse
  s.light.Enabled=true
 end
 for d,r in s.arms do
  local x=cf.RightVector*(d*k)
  local l=r.lines
  local a,b=pos(r.base),pos(r.wing)
  local u=(b-a).Unit:Lerp((x+y*.18).Unit,.52-.24*fly).Unit*k
  local f=sin(7*t+d)+.42*cos(11*t-d)
  local ridge=b-u*.24+y*1.22
  local tip=b+u*1.56+y*.79
  local gust=z*(wind*.88+.36*fly)
  local reach=1+.13*f+.57*fly+.18*pulse
  draw(l[1],a,b-u+y*1.62,ridge+y*.5,tip,1+.22*pulse)
  draw(l[2],ridge-u*.3,ridge+u*1.72+y*.18,tip+y*(.56+.31*f)+gust,tip+(u*1.44+y*(1.24+.2*f))*reach+gust*2,reach)
  draw(l[3],b+y*.25,tip-y*.54,tip+u*.7+gust,tip+u*reach*1.8+y*(.23-.24*f)+gust,1+.23*f)
  draw(l[4],ridge+z*.22,ridge+u*.88+z*.38,b+u*.49+z*.5,b+u*.8-y*.69+z*.28,1+.25*pulse)
  local h,e=pos(r.hand),pos(r.arm)
  local v=(h-e).Unit*k
  local o=(x-v*x:Dot(v)/(k*k)).Unit*k
  local knuckle=h+v*1.15+o*.18-z*.3
  local hook=h+v*1.86-o*.96-z*.64
  draw(l[5],e,e+o*.89-z*.43,h+o*.32-z*.74,knuckle,1+.16*f)
  draw(l[6],h-z*.41,knuckle+o*.56,knuckle+v*1.55-o*.44-z*.65,hook,1+.24*pulse)
  draw(l[7],h-o*.23-z*.36,h+v*1.51-o*.27-z*1.14,hook-o*.32,hook-v*.35-o*.37,1+.15*f)
  local shin=pos(r.leg)
  draw(l[8],pos(r.foot)-z*.65,shin+x*.77-z*.63,shin+x*.43-z*.71,shin+y*(.96+.18*f)+x*.9+gust,1+.22*f)
  r.tr.Enabled=dist<48 and (fly>.45 or (st.act~=nil and st.act~=false))
  local beat=math.floor(t*2.3+d*.18)
  if beat~=r.beat and dist<52 then
   r.beat=beat
   r.ash.Parent.WorldCFrame=CFrame.new(tip)
   r.coal.Parent.WorldCFrame=CFrame.new(knuckle)
   r.ash:Emit(if fly>.4 then 4 else 2)
   r.coal:Emit(2)
  end
 end
end
return FX