-- Olho do Abismo | Rasgos de eclipse
-- Cada fenda é orientada pela última articulação da asa. A pressão
-- sai do esterno, percorre as membranas e abre a sombra em duas etapas.
local FX={}
local Art=require(script.Parent.FlorescerFX)
local V,R=Vector3.new,Color3.fromRGB
local N,C=NumberSequenceKeypoint.new,ColorSequenceKeypoint.new
local sin,cos,clamp=math.sin,math.cos,math.clamp
local rim=ColorSequence.new({C(0,R(93,0,15)),C(.22,R(255,0,22)),C(.43,R(255,74,61)),C(.62,R(255,0,9)),C(1,R(121,0,41))})
local vein=ColorSequence.new({C(0,R(70,0,22)),C(.35,R(227,0,22)),C(.68,R(255,37,31)),C(1,R(150,0,6))})
local black=ColorSequence.new(R(5,0,9),R(0,0,2))
local red=ColorSequence.new(R(255,0,21),R(153,0,23))
local mist=NumberSequence.new({N(0,1),N(.28,.26),N(.63,.19),N(1,1)})
local taper=NumberSequence.new({N(0,1),N(.12,.13),N(.61,.03),N(.9,.23),N(1,1)})
local cut=NumberSequence.new({N(0,.06),N(.49,0),N(.85,.09),N(1,1)})
local function line(s,name,style)
 local m=s.mesh
 local l={a=Art.point(m,name),b=Art.point(m,name.."Fim"),pieces={}}
 local function layer(palette,depth,energy,alpha,mult,glow)
  local z=Instance.new("Beam")
  z.Name=name
  z.Attachment0,z.Attachment1=l.a,l.b
  z.Color=palette
  z.ZOffset=depth
  z.Segments=if style=="rasgo" then 6 else 12
  z.FaceCamera=true
  z.LightInfluence=0
  z.LightEmission=if palette==black then 0 else .48
  z.Brightness=energy
  z.Transparency=alpha
  if glow then
   z.Texture=s.tex.Glow
   z.TextureMode=Enum.TextureMode.Stretch
   z.TextureLength=1
   z.TextureSpeed=0
  end
  z.Enabled=false
  z.Parent=m
  table.insert(l.pieces,z)
  s.layers[z]=mult*s.k
 end
 if style=="rasgo" then
  local alpha=if name=="Canela" then taper else cut
  layer(black,.045,1,alpha,.77)
  layer(rim,.022,1.84,alpha,1)
  layer(red,-.05,1.75,mist,4.7,true)
 elseif style=="estilha" then
  layer(black,.026,1,cut,.83)
  layer(vein,.01,1.25,cut,1)
 elseif style=="sombra" then
  layer(black,.027,1,taper,1)
  layer(red,-.01,1.9,mist,4,true)
 else
  layer(vein,.02,1.74,taper,1)
  layer(red,-.016,1.4,mist,9,true)
 end
 table.insert(s.lines,l)
 return l
end
local function show(l,on)
 if l.on==on then return end
 l.on=on
 for _,z in l.pieces do z.Enabled=on end
end
local function paint(s,l,a,b,c,d,w,endWidth)
 if w<.005 then show(l,false) return end
 Art.curve(l,a,b,c,d)
 show(l,true)
 for _,z in l.pieces do
  local m=s.layers[z]
  z.Width0=m*w
  z.Width1=m*(endWidth or .006)
 end
end
function FX.new(m,h,tex,isLocal,st)
 local s={localPlayer=isLocal,mesh=m,k=h/10.4,tex=tex,lines={},layers={},wings={},t=0,dt=0}
 for d=-1,1,2 do
  local side=if d==1 then "Right" else "Left"
  local arm={side=side}
  s[d]=arm
  arm.rib=line(s,"Costela")
  arm.leg=line(s,"Canela","rasgo")
  arm.wrist=line(s,"Pulso")
  arm.chest=line(s,"Torax","sombra")
  for j=1,2 do
   local pre=side..(if j==1 then "Wing" else "WingB")
   local bone=st.bones[pre.."3"]
   local wing={d=d,j=j,bone=bone,base=st.bones[pre.."1"],mid=st.bones[pre.."2"],
    inv=bone.WorldCFrame:ToObjectSpace(m.CFrame),main=line(s,"Vazio","rasgo"),
    back=line(s,"Contracorte","rasgo"),chip=line(s,"Obsidiana","estilha"),
    scar=line(s,"Ruptura"),root=line(s,"Nervo"),split=line(s,"Fenda","estilha")}
   table.insert(s.wings,wing)
  end
 end
 s.spine=line(s,"Fosso","rasgo")
 s.tail=line(s,"Cauda")
 s.sternum=line(s,"Fulgor")
 if isLocal then
  s.light=Instance.new("PointLight")
  s.light.Color=R(255,28,41)
  s.light.Range=7.2*s.k
  s.light.Enabled=false
  s.light.Parent=Art.point(m,"ReflexoAbissal")
 end
 return s
end
function FX.hide(s)
 if not s.on then return end
 s.on=false
 for _,l in s.lines do show(l,false) end
 if s.light then s.light.Enabled=false end
end
local function pos(b) return b.TransformedWorldCFrame.Position end
local function beat(t)
 local a=t%3.68
 local b=clamp(1-math.abs(a-.48)*2.6,0,1)
 local c=clamp(1-math.abs(a-1.01)*1.32,0,1)
 return b*b*.75+c*c
end
local function wing(s,r,t,fly,wind,far)
 local d,j=r.d,r.j
 local upper=j==1
 local phase=t-.23*j+.074*d
 local pressure=beat(phase)
 local a=sin(2.6*phase+j)
 local b=cos(4.15*phase+d)
 local frame=r.bone.TransformedWorldCFrame*r.inv
 local x=frame.RightVector*d*s.k
 local y=frame.UpVector*(if upper then s.k else -s.k)
 local z=-frame.LookVector*s.k
 local hub=frame.Position+x*(if upper then 2.12 else 2.97)+y*(if upper then 3.83 else .35)+z*.29
 local joint=pos(r.mid)
 local start=pos(r.base)
 local reach=(if upper then 1 else .88)+.13*fly
 local point=hub+x*(if upper then 2.71 else 1.34)-y*(if upper then .56 else -1.49)+z*.31
 local gap=.09*pressure+.11*a
 local origin=point+x*((if upper then .59 else 1.12)+gap)+y*(if upper then .32 else -.15)-z*.23+wind*.22
 local axis=(if upper then x*.55+y*.95 else x*.36+y*.98)*reach
 local across=(if upper then x*.8-y*.7 else x-y*.16)
 local stretch=1+.16*a+.19*pressure
 local w=(.62+.09*b+.31*pressure+.1*fly)*reach
 local top=origin+axis*(2.03*stretch)+across*(.27+.11*b)+wind*.47
 local bottom=origin-axis*(1.64+.21*b+.37*pressure)-across*.32
 local split=origin-across*.27-axis*.09
 paint(s,r.main,split,origin+axis*.85+across*.52,top-axis*.74-across*.44,top,w)
 paint(s,r.back,origin+across*.14+axis*.19,origin-axis*.43-across*.56,bottom+axis*.58+across*.31,bottom,w*.86)
 if far then
  show(r.chip,false)
  show(r.scar,false)
  show(r.split,false)
  show(r.root,false)
  return
 else
  local f=(phase*.63)%1
  local shard=origin+across*(.78-.38*f+.08*b)+axis*(1.43-2.32*f)
  paint(s,r.chip,shard,shard+axis*.08-across*.08,shard+axis*.33,shard+axis*(.55+.26*b)+across*.17,.21*sin(f*math.pi))
  local endPt=point-z*.63
  local mark=hub-z*.61
  paint(s,r.scar,mark,mark+x*1.1+y*.24,endPt-x*.62+y*.48,endPt,.135+.094*pressure)
  local fork=origin-axis*.3-across*.08
  local blade=origin+axis*(.62+.55*pressure)+across*(.89+.22*b)
  paint(s,r.split,fork,fork+axis*.39,blade-axis*.36-across*.32,blade,.28+.14*pressure)
 end
 local root=start+z*.48
 if upper then
  paint(s,r.root,root,root+x*.8-y*.57+z*.28,joint+z*.92-x*.23,hub+z*.61,.17+.175*beat(phase+.22))
 else
  paint(s,r.root,root,start+y*1.05+z*.92,joint+y*1.12+z*.74,hub+z*.62,.18+.16*beat(phase+.22))
 end
end
function FX.update(s,st,dt,dist)
 if st.hidden or st.inkHidden or st.abHid or st.dashOn or st.hum.Health<=0 or dist>88 then FX.hide(s) return end
 s.dt+=dt
 if not (st.isLocal and dist<=46 and (st.moveK or 0)>.05) and s.on and s.dt<(if dist>46 then .073 elseif not s.localPlayer then .034 else .022) then return end
 s.t+=math.min(s.dt,.14)
 s.dt=0
 s.on=true
 local t,k=s.t,s.k
 local cf=st.visualCF
 local y,z=cf.UpVector*k,-cf.LookVector*k
 local fly=st.flyK or 0
 local wind=z*math.min(st.pv.MoveSpeedNorm or 0,1.6)
 local p=beat(t)
 local hip,chest=pos(st.bones.Hips),pos(st.bones.Chest)
 if s.light then
  s.light.Parent.WorldPosition=hip-z*2.5
  s.light.Brightness=1.57+p*1.46
  s.light.Enabled=true
 end
 local far=dist>46 or st.reducedFX
 for _,r in s.wings do wing(s,r,t,fly,wind,far) end
 local x0=cf.RightVector*k
 local hub=hip+y*.13-z*.81
 paint(s,s.spine,hub+y*.5,hub-y*.13-x0*.21,hub+x0*.22-y*.4,hub-y*1.21,.87+.13*p)
 paint(s,s.sternum,chest-z*.69+y*.16,chest-z*.9-y*.63+x0*.21,hub-x0*.22+y*.26-z*.24,hub-y*.53-z*.12,.11+.12*p)
 for d=-1,1,2 do
  local r=s[d]
  local x=x0*d
  local b=st.bones
  local arm,hand=pos(b[r.side.."LowerArm"]),pos(b[r.side.."Hand"])
  local foot,knee=pos(b[r.side.."Foot"]),pos(b[r.side.."LowerLeg"])
  local wave=sin(t*2.9+d)
  paint(s,r.chest,hub+y*.04,chest-z*.91-y*.62+x*.28,chest-z*.76-y*.94+x*.95,chest+x*1.33-z*.19+y*.08,.48+.13*p)
  if far then
   show(r.rib,false)
   show(r.wrist,false)
  else
   paint(s,r.rib,hub-y*.23,hub+x*.82-z*.21,hip+x*.55+y*.5-z*.65,chest+x*1.11-z*.52-y*.48,.11+.19*p)
   paint(s,r.wrist,arm+y*.29,arm+x*.82+z*.21,hand+x*.51-y*.24,hand-y*.35-z*.21,.23+.15*beat(t-.3))
  end
  paint(s,r.leg,foot-z*.56,knee+x*.64-y*1.6-z*.73,knee+x*.23-z*.7,knee+x*.49+y*(1.34+.25*wave)+wind*.42,.45+.16*beat(t-.51))
 end
 local b=st.bones
 local ta,tb,tc=pos(b.Tail2),pos(b.Tail3),pos(b.Tail4)
 paint(s,s.tail,ta+z*.38,tb+z*.86-y*.93,tc+z*.58-y*.42,tc+(tc-tb).Unit*k*1.6+y*.97,.21+.14*beat(t-.45))
end
return FX