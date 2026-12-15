-- Lenho Profano: espinhos de sombra que crescem como os chifres do rig.
local FX={}
local Art=require(script.Parent.FlorescerFX)
local rgb,C,N=Color3.fromRGB,ColorSequenceKeypoint.new,NumberSequenceKeypoint.new
local sin,cos=math.sin,math.cos
local edge=ColorSequence.new({C(0,rgb(52,5,45)),C(.34,rgb(137,32,168)),C(.69,rgb(215,100,252)),C(1,rgb(98,42,193))})
local ink=ColorSequence.new(rgb(12,1,15),rgb(4,0,13))
local fade=NumberSequence.new({N(0,1),N(.17,.09),N(.72,.02),N(.94,.13),N(1,1)})
local function thorn(m,tex,w,name)
 local a,b=Art.point(m,name),Art.point(m,name.."Fim")
 local l={a=a,b=b,pieces={},w=w}
 for i=1,3 do
  local z=Instance.new("Beam")
  z.Name=name
  z.Attachment0,z.Attachment1=a,b
  z.FaceCamera=true
  z.Segments=18
  z.Enabled=false
  z.LightInfluence=0
  z.Color=if i==1 then ink else edge
  z.LightEmission=if i==1 then 0 else .34
  z.Brightness=if i==2 then 1.63 else 1
  z.ZOffset=({.028,.009,-.018})[i]
  z.Transparency=fade
  if i==3 then
   z.Texture=tex.Glow
   z.TextureMode=Enum.TextureMode.Stretch
   z.TextureLength=1
   z.TextureSpeed=0
   z.Brightness=.74
  end
  z.Parent=m
  l.pieces[i]=z
 end
 return l
end
local function draw(l,a,b,c,d,k)
 Art.curve(l,a,b,c,d)
 for i,z in l.pieces do
  local w=l.w*(if i==1 then .74 elseif i==2 then 1 else 4.4)
  z.Width0=w*k
  z.Width1=w*(if i==3 then .46 else .015)
  z.Enabled=true
 end
end
function FX.new(m,h,tex,isLocal,st)
 local s={t=0,dt=0,lines={},k=h/9.8}
 local function add(name,w)
  local l=thorn(m,tex,w*s.k,name)
  table.insert(s.lines,l)
  return l
 end
 for d=-1,1,2 do
  s[d]={add("Galho",.65),add("Aculeo",.32),add("Garra",.48),add("Espora",.41),add("Raiz",.61),add("Costela",.33),add("Casca",.44),add("Uncino",.29)}
 end
 s.tail=add("Cauda",.56)
 s.barb=add("Ferrão",.31)
 if isLocal then
  s.light=Instance.new("PointLight")
  s.light.Color=rgb(174,62,226)
  s.light.Range=h*.69
  s.light.Enabled=false
  s.light.Parent=Art.point(m,"ReflexoProfano")
 end
 return s
end
function FX.hide(s)
 if not s.on then return end
 s.on=false
 if s.light then s.light.Enabled=false end
 for _,l in s.lines do for _,z in l.pieces do z.Enabled=false end end
end
function FX.update(s,st,dt,dist)
 if st.hidden or st.inkHidden or st.abHid or st.dashOn or st.hum.Health<=0 or dist>85 then FX.hide(s) return end
 s.dt+=dt
 if not (st.isLocal and dist<=42 and (st.moveK or 0)>.05) and s.on and s.dt<(if dist>42 then .066 else .024) then return end
 s.t+=math.min(s.dt,.13)
 s.dt=0
 s.on=true
 local t,k=s.t,s.k
 local cf=st.visualCF
 local y,z=cf.UpVector*k,-cf.LookVector*k
 local function p(n) return st.bones[n].TransformedWorldCFrame.Position end
 local chest,hip=p("Chest"),p("Hips")
 local wind=z*math.min(st.pv.MoveSpeedNorm or 0,1.6)
 local pulse=.5+.5*sin(2.35*t)
 if s.light then
  s.light.Parent.WorldPosition=hip+y*.48-z*2
  s.light.Brightness=1.62+.51*pulse
  s.light.Enabled=true
 end
 for d=-1,1,2 do
  local side=if d==1 then "Right" else "Left"
  local l=s[d]
  local x=cf.RightVector*(d*k)
  local shoulder,elbow,hand=p(side.."UpperArm"),p(side.."LowerArm"),p(side.."Hand")
  local knee,ankle=p(side.."LowerLeg"),p(side.."Foot")
  local a=sin(t*2.35+d*.78)
  local b=cos(t*3.18+d*1.35)
  local c=sin(t*4.3+d)
  local w=.93+.13*a
  local horn=shoulder+x*(.95+.28*b)+y*(1.52+.36*a)+z*.53+wind
  draw(l[1],chest+x*.27+z*.22,shoulder+x*1.6-y*.14+z*.75,shoulder+x*(.34+.22*c)+y*1.08+z*.66+wind,horn,w)
  draw(l[2],shoulder+z*.33,shoulder+x*.95+z*.76,shoulder+x*1.31+y*(.63+.15*c)+z*.74,shoulder+x*(1.62+.18*a)+y*(.79+.21*b)+wind,.87+.17*b)
  draw(l[3],hand-y*.22,hand+x*.91+z*.14,elbow+x*(.17+.21*b)-z*.24,elbow+x*(.98+.19*a)+y*(.67+.23*b)+wind,w)
  draw(l[4],ankle-y*.12-z*.23,ankle+x*.72-z*.67,knee-x*.15-z*.52,knee+x*(.84+.14*b)+y*(.5+.23*a)+wind,w)
  draw(l[5],hip+x*.27+z*.19,hip+x*1.23-y*.7+z,hip+x*(.63+.22*b)-y*1.84+z*1.4+wind,hip+x*(1.45+.21*a)-y*(2.13+.57*b)+z*1.15+wind*1.4,1.07-.15*b)
  draw(l[6],chest+x*.94-z*.17,chest+x*.89-y*.42-z*.8,hip+x*.18+y*1.27-z*.7,hip+x*.025+y*(.41+.19*a)-z*.46,.92+.14*b)
  draw(l[7],hip+z*.34,hip+x*.18+y*.93+z*1.14,chest+x*1.14-y*.48+z*.87,shoulder+x*.45+y*(.63+.23*a)+z*.36,w)
  draw(l[8],hip+x*.44+z*.16,hip+x*1.17-z*.65,hip+x*(.57+.19*c)+y*.68-z*.58,hip+x*1.31+y*(1.11+.15*b)-z*.37,w)
 end
 local base,mid,tip=p("Tail2"),p("Tail3"),p("Tail4")
 local out=((tip-mid).Unit+cf.UpVector*.86).Unit*k
 draw(s.tail,base,mid+z*.75,tip+out*.84+z*.48,tip+out*(1+.23*sin(t*3))+y*(1.1+.33*cos(t*2))+z*.36,1+.15*pulse)
 draw(s.barb,mid,tip+z*.46,tip+out*1.18+z*.46,tip+out*(1.28+.22*sin(t*3))+y*1.06+wind,.95)
end
return FX