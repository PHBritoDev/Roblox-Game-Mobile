-- Juiz Celestial | vitral do solstício
local FX={}
local Art=require(script.Parent.FlorescerFX)
local Regalia=require(script.Parent.RegaliaFX)
local Pluma=require(script.Parent.PlumaAurora)
local V,R=Vector3.new,Color3.fromRGB
local C,N=ColorSequenceKeypoint.new,NumberSequenceKeypoint.new
local sin,cos,pi=math.sin,math.cos,math.pi
local gold=ColorSequence.new({C(0,R(225,119,17)),C(.27,R(255,180,36)),C(.59,R(255,242,158)),C(.83,R(255,204,79)),C(1,R(241,142,21))})
local opal=ColorSequence.new({C(0,R(114,79,232)),C(.3,R(125,135,255)),C(.72,R(94,214,255)),C(1,R(255,246,205))})
local cut=NumberSequence.new({N(0,1),N(.16,.03),N(.72,.11),N(1,1)})
local shade=NumberSequence.new({N(0,1),N(.29,.59),N(.65,.5),N(1,1)})
local function line(s,name,w,palette,soft)
 local m=s.m
 local l={a=Art.point(m,name),b=Art.point(m,name.."Fim"),pieces={},w=w*s.k}
 for i=1,(if soft then 2 else 1) do
  local z=Instance.new("Beam")
  z.Name=name
  z.FaceCamera=true
  z.Enabled=false
  z.Attachment0,z.Attachment1=l.a,l.b
  z.Segments=if name=="Raio" then 5 else 15
  z.LightInfluence=0
  z.LightEmission=if palette==gold then .33 else .21
  z.Color=palette
  z.Transparency=if i==1 then cut else shade
  z.Brightness=if i==1 then 1.42 else 1.11
  if i==2 then
   z.Texture=s.tex.Glow
   z.TextureMode=Enum.TextureMode.Stretch
   z.TextureSpeed=0
   z.TextureLength=1
  end
  z.Parent=m
  l.pieces[i]=z
 end
 table.insert(s.lines,l)
 return l
end
local function off(l)
 if not l.on then return end
 for _,z in l.pieces do z.Enabled=false end
 l.on=false
end
local function arc(l,a,b,c,d,v,endRatio)
 Art.curve(l,a,b,c,d)
 for i,z in l.pieces do
  z.Width0=l.w*v*(if i==1 then 1 else 11)
  z.Width1=z.Width0*(if i==1 then (endRatio or .13) else .72)
  if not l.on then z.Enabled=true end
 end
 l.on=true
end
local function ray(l,a,b,w)
 arc(l,a,a:Lerp(b,.25),a:Lerp(b,.75),b,w,.012)
end
-- Placas de ouro sobre os motivos pintados, orientadas pela pele original.
local function tile(m,name,size,color,mat)
 local p=Instance.new("Part")
 p.Name=name
 p.Size=size
 p.Material=mat
 p.Color=color
 p.Anchored=true
 p.CanCollide=false
 p.CanTouch=false
 p.CanQuery=false
 p.CastShadow=false
 p.Transparency=1
 p.Parent=m
 return p
end
local function brooch(s,r,left,right,weight,point,width,side,tilt)
 local w=width*s.k
 local l=r[left]
 local b=r[right]
 local f=CFrame.new(point*s.scale)*CFrame.Angles(0,tilt*r.d,0)*CFrame.Angles(0,0,pi/4)
 local o={a=l,b=b,wa=weight,ca=l.inv*f,cb=b.inv*f,sign=side,w=w}
 o.gold=tile(s.m,"Escudo",V(w,w,w*.135),R(240,169,52),Enum.Material.Metal)
 o.ivory=tile(s.m,"Marfim",V(w*.79,w*.79,w*.106),R(255,239,200),Enum.Material.SmoothPlastic)
 o.mark=tile(s.m,"Safira",V(w*.52,w*.52,w*.08),R(91,108,199),Enum.Material.Glass)
 o.star=tile(s.m,"Ponta",V(.086*w,w*1.66,.074*w),R(255,226,118),Enum.Material.Neon)
 o.cross=tile(s.m,"Estrela",V(.84*w,.088*w,.08*w),R(255,245,191),Enum.Material.Neon)
 table.insert(s.plates,o)
end
local function showPlate(o,on)
 local alpha=if on then 0 else 1
 o.gold.Transparency=alpha o.ivory.Transparency=alpha o.mark.Transparency=alpha o.star.Transparency=alpha o.cross.Transparency=alpha
end
function FX.new(m,h,tex,isLocal,st)
 local s={m=m,k=h/10.96447,scale=m.Size/m.MeshSize,tex=tex,lines={},plates={},pool={},cursor=0,t=0,dt=0,stage=0,nextAt=0}
 s.reg=Regalia.new(m,tex,st,true)
 for d=-1,1,2 do
  local r={d=d,rays={}}
  s[d]=r
  local side=if d==1 then "Right" else "Left"
  for _,name in {"Wing1","Wing2","Wing3","Hand","LowerArm","UpperArm","Shoulder"} do
   local b=st.bones[side..name]
   r[name]={b=b,inv=b.WorldCFrame:ToObjectSpace(m.CFrame)}
  end
  local function fix(x,y,z) return V(d*x,y,z) end
  brooch(s,r,"Wing1","Wing2",.15,fix(2.29,1.54,.78),.88,1,-.21)
  brooch(s,r,"Wing1","Wing2",.13,fix(2.34,1.33,.26),.82,-1,-.23)
  brooch(s,r,"Hand","LowerArm",.18,fix(2.64,-1.02,-.36),.78,-1,-.24)
  brooch(s,r,"UpperArm","Shoulder",.31,fix(1.06,1.34,-.8),.64,-1,-.32)
  r.upper=line(s,"PrimeiraOrdem",.158,gold,true)
  r.quill=line(s,"Ráquis",.103,gold,true)
  r.frost=line(s,"Cristal",.088,opal,false)
  r.middle=line(s,"SegundaOrdem",.143,opal,true)
  r.lower=line(s,"TerceiraOrdem",.145,gold,true)
  r.bow=line(s,"Ogiva",.082,gold,true)
  r.vault=line(s,"DuploArco",.057,opal,false)
  r.mantle=line(s,"Manto",.246,opal,true)
  r.trim=line(s,"Bordado",.098,gold,false)
  r.robe=line(s,"Estola",.135,gold,true)
  r.armor=line(s,"Couraça",.134,opal,true)
  r.flare=line(s,"Meridiano",.24,gold,true)
  for j=1,7 do
   r.rays[j]=line(s,"Raio",if j%2==0 then .077 else .15,if j==2 or j==6 then opal else gold,false)
  end
 end
 s.sun=line(s,"Zênite",.20,gold,true)
 s.star=line(s,"Coroa",.134,gold,true)
 for i=1,(if isLocal then 12 else 6) do s.pool[i]=Pluma.new(Art.point(m,"PenaDoJuiz")) end
 if isLocal then
  s.light=Instance.new("PointLight")
  s.light.Color=R(255,213,138)
  s.light.Range=7*s.k
  s.light.Enabled=false
  s.light.Parent=Art.point(m,"LuzRefletida")
 end
 return s
end
function FX.hide(s)
 if not s.on then return end
 s.on=false
 for _,o in s.plates do showPlate(o,false) end
 for _,l in s.lines do off(l) end
 if s.light then s.light.Enabled=false end
 Regalia.hide(s.reg)
 Pluma.clear(s)
end
local function transform(rec)
 rec.frame=rec.b.TransformedWorldCFrame
 rec.mesh=rec.frame*rec.inv
end
local function skin(s,r)
 transform(r.Wing1) transform(r.Wing2) transform(r.Wing3)
 transform(r.Hand) transform(r.LowerArm) transform(r.UpperArm) transform(r.Shoulder)
 local function at(n,x,y,z,other,f)
  local v=V(r.d*x,y,z)*s.scale
  local p=n.mesh*v
  return if other then p:Lerp(other.mesh*v,f) else p
 end
 r.high=at(r.Wing3,5.11,5,1.03)
 r.fan=at(r.Wing3,4.93,3.55,.81,r.Wing2,.03)
 r.elbow=at(r.Wing2,3.8,2.18,.76,r.Wing3,.07)
 -- As asas inferiores usam os pesos da mão e do antebraço.
 r.mid=at(r.Hand,5.28,-2,.5,r.LowerArm,.17)
 r.low=at(r.Hand,4.06,-4,.08)
 r.knot=at(r.Hand,3.35,-1.06,.51,r.LowerArm,.22)
 r.start=at(r.Wing1,2.32,1.6,.67,r.Wing2,.17)
end
function FX.update(s,st,dt,dist)
 if st.hidden or st.inkHidden or st.abHid or st.dashOn or st.hum.Health<=0 or dist>105 then FX.hide(s) return end
 s.dt+=dt
 local far=dist>52 or st.reducedFX
 if not (st.isLocal and dist<=52 and (st.moveK or 0)>.05) and s.on and s.dt<(if far then .054 else .016) then return end
 dt=math.min(.14,s.dt)
 s.dt=0
 s.t+=dt
 local t,k=s.t,s.k
 local cf=st.visualCF
 local y,z=cf.UpVector*k,-cf.LookVector*k
 local dx=cf.RightVector*k
 local fly=st.flyK or 0
 local ph=st.wingPh or 0
 local flap=sin(ph-.6)
 local beat=.5+.5*sin(2.35*t)
 local pulse=.22*beat+.24*fly
 local hips=st.bones.Hips.TransformedWorldCFrame.Position
 local chest=st.bones.Chest.TransformedWorldCFrame.Position
 local axis=chest-y*.75+z*2.02
 local crown=chest+y*4.08+z*.27
 local wind=z*math.min(st.pv.MoveSpeedNorm or 0,1.55)
 local event=false
 if not s.on then
  s.air=fly>.26
  s.prev=flap
 elseif not s.air and fly>.35 then
  s.air=true event=true
 elseif s.air and fly<.21 then
  s.air=false event=true
 end
 local sweep=s.air and fly>.8 and s.prev>0 and flap<=0 and t>s.nextAt
 s.prev=flap
 local emit=not far and (event or sweep)
 if emit then
  s.stage=s.stage+1
  s.nextAt=t+(if event then 1.32 else 1.92)
 end
 if s.light then
  s.light.Enabled=true
  s.light.Parent.WorldPosition=chest-z*2.73-y*1.22
  s.light.Brightness=.69+.41*beat
 end
 local apex=crown+y*(.27+.13*beat)+z*1.72
 arc(s.sun,apex-y*.86,apex-y*.37,apex+y*.28,apex+y*.73,.91+.21*beat,.48)
 arc(s.star,apex-dx*.55,apex-dx*.24,apex+dx*.24,apex+dx*.55,.88+.23*beat,1)
 for d=-1,1,2 do
  local r=s[d]
  skin(s,r)
  local x=dx*d
  local a=sin(2.71*t+.63*d)
  local b=cos(1.94*t+d)
  local edge=axis+x*(5.71+pulse+.16*a)+y*(.21+.23*b)
  local tip=r.high
  local fan=r.fan
  local out=(tip-r.start).Unit*k
  arc(r.upper,r.start+z*.24,r.elbow+z*.77,fan-out*.4+z*.83,tip+out*.57,1.1+pulse)
  arc(r.middle,r.knot+z*.22,r.knot+x*1.34+y*.43+z*.46,r.mid+y*.63+z*.28,r.mid+x*.66-y*.17,1+.15*a)
  arc(r.lower,r.knot-z*.31,r.knot+x*.43-y*.55-z*.62,r.low+x*.13+y*1.5-z*.38,r.low-y*.38+wind*.38,.91+pulse)
  arc(r.bow,crown+z*1.77-x*.34,axis+x*3.35+y*(5.24+pulse),edge-x*.74+y*1.57,edge+x*.63,1.12,.73)
  ray(r.flare,axis+x*2.7,edge+x*(1.87+.26*b),.91+pulse)
  local hem=hips+x*(2.5+.34*b)-y*(3.96+.31*a)+z*1.25+wind*1.33
  arc(r.mantle,hips+x*.62,hips+x*1.25-y*1.93-z*.38,hem-x*(1.18+.23*a)-y*.52,hem,1+.25*b)
  arc(r.armor,chest+x*1.41-z*.42,chest+x*.76-z*1.74,hips+x*.34+y*.46-z*1.38,hips-z*.95,1.08+pulse)
  if far then
   off(r.trim) off(r.robe) off(r.vault) off(r.quill) off(r.frost)
   for _,l in r.rays do off(l) end
  else
   local front=r.start-z*.47
   arc(r.quill,front,r.elbow-z*.74,fan-out*.48-z*.52,tip-z*.17,1.08+.26*a)
   arc(r.frost,r.knot-z*.88,r.knot+x*1.15-y*.6-z*.73,r.low+x*.32+y*1.38-z*.38,r.low-y*.17,1.13+.2*b)
   arc(r.trim,hips+x*.5,hips+x*1.05-y*1.79-z*.34,hem-x*1.19-y*.77,hem+x*.36+y*.18,1.05)
   arc(r.robe,hips+x*.4-z*.41,hips+x*1.55-y*.48-z*1.32,hips+x*.47-y*2.6-z*1.28,hips+x*(.96+.16*b)-y*4.32-z*.24,1.1)
   arc(r.vault,crown-y*.18+z*1.69,axis+x*3.23+y*4.34,edge-x*1.24+y*1.65,edge,1.08,.73)
   for j,l in r.rays do
    local theta=(j-4)*.174+.037*sin(t*1.63)
    local v=x*cos(theta)+y*sin(theta)
    local reach=if j%2==0 then 6.02 else 6.59
    local start=axis+v*(2.98+.19*a)
    local stop=axis+v*(reach+.39*sin(t*2.19-j*.75)+pulse)
    ray(l,start,stop,if j==4 then .45 else .94+.25*sin(t*2.19-j*.75))
   end
  end
  if emit then
   local function plume(pt,j)
    Pluma.release(s,pt,(x+z*(j*.46-.69)).Unit,d,2.62*s.stage+1.56*j+d,s.air)
   end
   if event then plume(tip,1) plume(r.mid,2) plume(r.low,3)
   else plume(fan,1) plume(if s.stage%2==0 then r.mid else r.low,2) end
  end
 end
 for _,o in s.plates do
  local f=(o.a.frame*o.ca):Lerp(o.b.frame*o.cb,o.wa)
  o.gold.CFrame=f
  o.ivory.CFrame=f*CFrame.new(0,0,o.sign*.133*o.w)
  o.mark.CFrame=f*CFrame.new(0,0,o.sign*.202*o.w)
  local star=f*CFrame.new(0,0,o.sign*.262*o.w)*CFrame.Angles(0,0,-pi/4)
  o.star.CFrame=star
  o.cross.CFrame=star
  if not s.on then showPlate(o,true) end
 end
 s.on=true
 Regalia.update(s.reg,st,t,far)
 Pluma.update(s,dt)
end
-- A mão anatômica foi pesada no antebraço. Os ossos Hand do
-- Juiz movem os dois leques inferiores, inclusive os vértices externos.
function FX.wings(st)
 local chest=st.bones.Chest
 local torso=chest.TransformedWorldCFrame*st.restModel.Chest:Inverse()
 local k=st.H/10.96447
 local fly=st.flyK or 0
 local ph=st.wingPh or 0
 for d=-1,1,2 do
  local side=if d==1 then "Right" else "Left"
  local hand=st.bones[side.."Hand"]
  local axis=V(1.36*d,st.restModel.Hips.Position.Y+.48*k,.06*k)
  local beat=sin(ph-1.06+d*.13)
  local target=torso*CFrame.new(axis)*CFrame.Angles(0,-d*(.07+.19*fly),d*(.065+.07*beat+fly*(.08+.15*beat)))*CFrame.new(-axis)*st.restModel[side.."Hand"]
  hand.Transform=(hand.Parent.TransformedWorldCFrame*hand.CFrame):ToObjectSpace(target)
 end
end
-- Mantém o centro do punho. O limite é relativo ao peito, inclusive
-- nas viradas do combo e quando o corpo inclina durante o voo.
function FX.guard(st,w,wk)
 local chest=st.bones.Chest
 local torso=chest.TransformedWorldCFrame*chest.WorldCFrame:ToObjectSpace(st.bodyMesh.CFrame)
 local h=w.gripY*wk
 local cf=w.part.CFrame
 local pivot=cf*V(0,h,0)
 local a=torso:PointToObjectSpace(pivot)
 -- Corrigir a articulação e não deslocar a arma dentro da mão.
 if a.Z> -1.61 then
  local upper=st.bones.RightUpperArm
  local bind=upper.Parent.TransformedWorldCFrame*upper.CFrame
  local origin=torso:PointToObjectSpace(bind.Position)
  local dir=a-origin
  local r=dir.Magnitude
  if r>.001 then
   local lateral=V(dir.X,dir.Y,0)
   local reach=math.clamp(1.61+origin.Z,.05,.95*r)
   local target=if lateral.Magnitude>.01 then lateral.Unit else Vector3.xAxis
   target=target*math.sqrt(math.max(0,r*r-reach*reach))-Vector3.zAxis*reach
   local rot=CFrame.fromRotationBetweenVectors(torso:VectorToWorldSpace(dir.Unit),torso:VectorToWorldSpace(target.Unit))
   local turn=CFrame.new(bind.Position)*rot*CFrame.new(-bind.Position)
   upper.Transform=bind:ToObjectSpace(turn*bind*upper.Transform)
   cf=turn*cf
   pivot=cf*V(0,h,0)
   a=torso:PointToObjectSpace(pivot)
   w.part.CFrame=cf
  end
 end
 local v=torso:VectorToObjectSpace(cf.UpVector)
 local limit=math.clamp(.23+.53*math.max(0,a.Z+1.65),.23,.83)
 if v.Z> -limit then
  local goal=torso:VectorToWorldSpace(V(v.X,v.Y,-limit).Unit)
  local edge=cf.RightVector-goal*cf.RightVector:Dot(goal)
  if edge.Magnitude>.001 then
   w.part.CFrame=CFrame.fromMatrix(pivot,edge.Unit,goal)*CFrame.new(0,-h,0)
  end
 end
end
return FX