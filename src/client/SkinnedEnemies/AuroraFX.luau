-- Arauto da Aurora | seda celeste e filetes de ouro.
local FX={}
local Regalia=require(script.Parent.RegaliaFX)
local Art=require(script.Parent.FlorescerFX)
local Pluma=require(script.Parent.PlumaAurora)
local V,R=Vector3.new,Color3.fromRGB
local C,N=ColorSequenceKeypoint.new,NumberSequenceKeypoint.new
local sin,cos,clamp=math.sin,math.cos,math.clamp
local sun=ColorSequence.new({C(0,R(255,161,39)),C(.38,R(255,225,124)),C(.71,R(255,249,213)),C(1,R(255,198,78))})
local sky=ColorSequence.new({C(0,R(87,187,255)),C(.35,R(111,237,255)),C(.76,R(241,249,255)),C(1,R(255,206,135))})
local haze=NumberSequence.new({N(0,1),N(.19,.77),N(.53,.49),N(.83,.74),N(1,1)})
local silk=NumberSequence.new({N(0,1),N(.23,.66),N(.57,.4),N(.88,.76),N(1,1)})
local thread=NumberSequence.new({N(0,1),N(.23,.24),N(.67,.08),N(.89,.35),N(1,1)})
local function ribbon(s,name,width,palette,isSilk,soft)
 local l={a=Art.point(s.m,name),b=Art.point(s.m,name.."Fim"),pieces={},w=width*s.k}
 for i=1,(if soft then 2 else 1) do
  local z=Instance.new("Beam")
  z.Name=name
  z.Attachment0,z.Attachment1=l.a,l.b
  z.Enabled=false
  z.LightInfluence=0
  z.Segments=16
  z.FaceCamera=true
  z.LightEmission=if isSilk then .38 else .57
  z.Transparency=if i==2 then haze elseif isSilk then silk else thread
  z.Color=palette
  z.Brightness=if isSilk then 1.07 else 1.24
  if i==2 then
   z.Texture=s.tex.Glow
   z.TextureMode=Enum.TextureMode.Stretch
   z.TextureLength=1
   z.TextureSpeed=0
   z.Brightness=.93
  end
  z.Parent=s.m
  l.pieces[i]=z
 end
 table.insert(s.lines,l)
 return l
end
local function show(l,on)
 if l.on==on then return end
 l.on=on
 for _,z in l.pieces do z.Enabled=on end
end
local function draw(l,a,b,c,d,w)
 Art.curve(l,a,b,c,d)
 show(l,true)
 for i,z in l.pieces do
  z.Width0=l.w*w*(if i==2 then math.min(13,2.6/l.w) else 1)
  z.Width1=z.Width0*(if i==2 then .84 else .16)
 end
end
local function pos(b) return b.TransformedWorldCFrame.Position end
function FX.new(m,h,tex,isLocal,st)
 local s={m=m,k=h/11.6173,tex=tex,t=0,dt=0,lines={},pool={},cursor=0,batch=0,nextAt=0}
 s.regalia=Regalia.new(m,tex,st,false)
 local scale=m.Size/m.MeshSize
 for d=-1,1,2 do
  local side=if d==1 then "Right" else "Left"
  local function bone(n) return st.bones[side..n] end
  local r={hand=bone("Hand"),elbow=bone("LowerArm"),ankle=bone("Foot"),knee=bone("LowerLeg")}
  s[d]=r
  for j=1,3 do
   local b=bone("Wing"..j)
   r[j]={b=b,inv=b.WorldCFrame:ToObjectSpace(m.CFrame)}
  end
  local function bind(j,x,y,z)
   return r[j].inv*(V(d*x,y,z)*scale)
  end
  -- Pontos em espaço da malha nas três rêmiges externas.
  r.tips={bind(3,4.65,4.96,.66),bind(3,5.21,3.69,.67),bind(3,5.07,2.91,.79)}
  r.ridge=bind(2,2.85,3.12,.72)
  r.base=bind(1,1.57,1.34,.61)
  r.low=bind(2,3.08,.66,.69)
  r.high=ribbon(s,"Aurora",.169,sun,false,true)
  r.filament=ribbon(s,"Refração",.115,sky,false,true)
  r.wisp=ribbon(s,"Seda",.43,sky,true,true)
  r.edge=ribbon(s,"Ouro",.081,sun,false,false)
  r.sash=ribbon(s,"Véu",.48,sky,true,true)
  r.hem=ribbon(s,"Bainha",.103,sun,false,false)
  r.brace=ribbon(s,"Manopla",.115,sun,false,true)
  r.step=ribbon(s,"Passo",.155,sky,false,true)
  r.heart=ribbon(s,"Alvorada",.085,sun,false,true)
 end
 for i=1,(if isLocal then 10 else 6) do
  s.pool[i]=Pluma.new(Art.point(m,"Remige"))
 end
 return s
end
function FX.hide(s)
 if not s.on then return end
 s.on=false
 for _,l in s.lines do show(l,false) end
 Regalia.hide(s.regalia)
 Pluma.clear(s)
end
local function release(s,r,d,x,z,launch,count)
 local dir=x.Unit
 for i=1,count do
  local j=if i==1 then s.batch%2+1 else 3
  local pt=r[3].b.TransformedWorldCFrame*r.tips[j]
  local vec=(dir+z.Unit*(if i==1 then .54 else -.26)).Unit
  Pluma.release(s,pt,vec,d,s.batch*2.17+i*1.82+d,launch)
 end
end
function FX.update(s,st,dt,dist)
 if st.hidden or st.inkHidden or st.abHid or st.dashOn or st.hum.Health<=0 or dist>96 then FX.hide(s) return end
 s.dt+=dt
 local far=dist>53 or st.reducedFX
 if not (st.isLocal and dist<=53 and (st.moveK or 0)>.05) and s.on and s.dt<(if far then .064 else .022) then return end
 dt=math.min(s.dt,.15)
 s.dt=0
 s.t+=dt
 local t,k=s.t,s.k
 local cf=st.visualCF
 local y,z=cf.UpVector*k,-cf.LookVector*k
 local wind=z*math.min(st.pv.MoveSpeedNorm or 0,1.5)
 local fly=st.flyK or 0
 local ph=st.wingPh or 0
 local beat=sin(ph-.59)
 local transition=false
 if not s.on then s.air=fly>.26 s.prev=beat
 elseif fly>.34 and not s.air then s.air=true transition=true
 elseif fly<.22 and s.air then s.air=false transition=true end
 s.on=true
 local sweep=s.air and fly>.79 and s.prev>.12 and beat<=.12 and t>s.nextAt
 local emit=not far and (transition or sweep)
 if emit then
  s.batch+=1
  s.nextAt=t+(if transition then 1.28 else 2.36)
 end
 s.prev=beat
 local hips,chest=pos(st.bones.Hips),pos(st.bones.Chest)
 for d=-1,1,2 do
  local r=s[d]
  local x=cf.RightVector*(k*d)
  local a,b=sin(2.06*t+.44*d),cos(2.96*t+d)
  local from=r[1].b.TransformedWorldCFrame*r.base
  local crest=r[2].b.TransformedWorldCFrame*r.ridge
  local low=r[2].b.TransformedWorldCFrame*r.low
  local wing=r[3].b.TransformedWorldCFrame
  local tip,edge=wing*r.tips[1],wing*r.tips[3]
  local toward=(tip-from).Unit*k
  local normal=(tip-edge).Unit*k
  local lift=normal*(.28+.17*a+.14*fly)
  local curl=tip+toward*(.44+.13*b+.36*fly)+wind*.65
  draw(r.high,from,crest+lift*.67-z*.52,tip-normal*2.68-z*.58,tip+normal*(.38+.16*a),1+.18*a)
  draw(r.wisp,low,low+toward*1.67-lift*1.73+z*.34,edge+toward*(1.11+.31*b)+z*.18,curl+normal*(.26+.15*a),1+.17*b+.24*fly)
  local hip=hips+x*.48
  local cuff=pos(r.hand)
  local elbow=pos(r.elbow)
  local leg,foot=pos(r.knee),pos(r.ankle)
  local endPt=foot+x*(.96+.49*a)+z*(1.54+.35*b)+wind*2.15+y*(.5+.24*b+.75*fly)
  local p1=hip+x*(1.53+.21*b)-y*.86-z*.74
  local p2=leg-x*.29+y*.12+z*(1.66+.28*a)+wind*1.19
  draw(r.sash,hip-z*.35,p1,p2,endPt,1+.23*a)
  draw(r.hem,hip-z*.37,p1+x*.16,p2+y*(.25+.29*a),endPt+y*.22,1+.12*b)
  if far then
   show(r.edge,false) show(r.filament,false) show(r.heart,false) show(r.brace,false) show(r.step,false)
  else
   draw(r.edge,low,low+toward*1.57-lift*1.93,edge+toward*(1.42+.28*b),curl+normal*(.28+.25*a),1+.26*a)
   local glint=wing*r.tips[2]
   draw(r.filament,from-z*.34,crest-z*.49-normal*(1.41+.45*a),edge-z*.38-normal*.54,glint-z*.18,.84+.25*b)
   draw(r.heart,chest+x*1.33-z*.22,chest+x*.85-y*.71-z*.93,hips+x*.23+y*.88-z*.88,hips+x*.07-z*.6,.96+.21*a)
   draw(r.brace,elbow+x*.13+y*.32,elbow+x*.93-z*.44,cuff-x*.15-y*.13-z*.48,cuff-x*.34+y*.06+z*.18,1+.22*b)
   draw(r.step,leg+x*.46+y*.58,leg+x*.74-z*.86,foot-x*.48+y*.63-z*.62,foot+x*.48-z*.47,.88+.22*a)
  end
  if emit then release(s,r,d,x,z,s.air,if transition then 2 else 1) end
 end
 Regalia.update(s.regalia,st,t,far)
 Pluma.update(s,dt)
end
return FX