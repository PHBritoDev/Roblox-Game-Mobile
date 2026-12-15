-- Ourivesaria das duas evoluções celestes.
local M={}
local Art=require(script.Parent.FlorescerFX)
local V,R=Vector3.new,Color3.fromRGB
local C,N=ColorSequenceKeypoint.new,NumberSequenceKeypoint.new
local sin,cos=math.sin,math.cos
local gold=ColorSequence.new({C(0,R(252,150,34)),C(.36,R(255,210,86)),C(.7,R(255,247,192)),C(1,R(255,183,62))})
local ice=ColorSequence.new({C(0,R(73,132,243)),C(.37,R(115,246,253)),C(.76,R(255,244,243)),C(1,R(226,130,245))})
local fade=NumberSequence.new({N(0,1),N(.19,.25),N(.51,.04),N(.82,.19),N(1,1)})
local veil=NumberSequence.new({N(0,1),N(.23,.66),N(.63,.34),N(1,1)})
local function make(s,part,name,col,width,glow)
 local a,b=Art.point(part,name),Art.point(part,name.."Fim")
 local l={a=a,b=b,pieces={},width=width}
 for i=1,(if glow then 2 else 1) do
  local z=Instance.new("Beam")
  z.Attachment0,z.Attachment1=a,b
  z.Name=name
  z.FaceCamera=true
  z.Enabled=false
  z.Segments=14
  z.Color=col
  z.LightInfluence=0
  z.LightEmission=.48
  z.Brightness=if i==1 then 1.31 else .94
  z.Transparency=if i==1 then fade else veil
  if i==2 then
   z.Texture=s.tex.Glow
   z.TextureMode=Enum.TextureMode.Stretch
   z.TextureLength=1
   z.TextureSpeed=0
  end
  z.Parent=part
  l.pieces[i]=z
 end
 table.insert(s.all,l)
 return l
end
local function draw(l,a,b,c,d,k)
 Art.curve(l,a,b,c,d)
 for i,z in l.pieces do
  z.Width0=l.width*k*(if i==2 then 10 else 1)
  z.Width1=z.Width0*(if i==2 then .7 else .24)
  z.Enabled=true
 end
end
function M.new(m,tex,st,final)
 local s={tex=tex,all={},final=final}
 local w=st.weapons[1]
 if w then
  s.w=w.part
  s.wl={}
  for d=-1,1,2 do
   local r={make(s,m,"FioSolar",gold,.092,true),make(s,m,"Cintilacao",ice,if final then .18 else .154,true)}
   if final then r[3]=make(s,m,"Veredito",ice,.117,true) end
   s.wl[d]=r
  end
 end
 if not final then
  local h=st.bones.Head
  s.pivot=h.WorldCFrame:PointToObjectSpace(m.CFrame*V(0,3.77*m.Size.Y/10,0))
  for d=-1,1,2 do
   s[d]={make(s,m,"ArcoBoreal",ice,.178,true),make(s,m,"PenaSolar",gold,.114,true),make(s,m,"Reflexo",ice,.08,false)}
  end
  s.gem=make(s,m,"Prisma",gold,.112,true)
 end
 return s
end
function M.hide(s)
 for _,l in s.all do for _,z in l.pieces do z.Enabled=false end end
end
function M.update(s,st,t,far)
 local w=s.w
 if w then
  if st.wHidden or w.Transparency>=1 or w.LocalTransparencyModifier>=1 then
   for _,r in s.wl do for _,l in r do for _,z in l.pieces do z.Enabled=false end end end
  else
   local cf=w.CFrame
   local len=w.Size.Y
   for d=-1,1,2 do
    local r=s.wl[d]
    local function p(x,y,z) return cf*V(x*w.Size.X*d,y*len,z*w.Size.Z*d) end
    local u=(t/(if s.final then 2.35 else 3.8)+.09*d)%1
    local k=sin(math.pi*u)^2
    if s.final then
     draw(r[1],p(.29,-.14,.12),p(.18,.17,.21),p(.21,.32,.17),p(.015,.49,.05),.77+.5*k)
     draw(r[3],p(0,-.16,.47),p(-.08,.05,.41),p(.08,.23,.32),p(0,.47,.2),.58+.49*k)
    else
     draw(r[1],p(.03,.15,.52),p(.21,.24,.55),p(.115,.37,.44),p(.015,.479,.14),.85+.32*k)
    end
    local y=if s.final then -.19+u*.65 else .127+u*.32
    local z=if s.final then .45-.25*u else .54-.37*u
    local f=1-.66*u*u
    draw(r[2],p(-.16*f,y-.047,z),p(-.08*f,y-.016,z+.03),p(.09*f,y+.013,z+.03),p(.16*f,y+.038,z),.012+k)
   end
  end
 end
 if s.final then return end
 local h=st.bones.Head
 local cf=st.visualCF
 local a=h.TransformedWorldCFrame*s.pivot
 local y,z=cf.UpVector,-cf.LookVector
 local beat=sin(2.42*t)
 local center=a+y*(.28+.067*beat)-z*.36
 for d=-1,1,2 do
  local r=s[d]
  local x=cf.RightVector*d
  local f=sin(t*2.42+d)
  local endPt=a+x*(1.18+.11*f)+y*(.91+.18*f)+z*.27
  draw(r[1],center-x*.13,center+x*.42+y*.67,endPt-y*.89-x*.35,endPt,.93+.16*f)
  draw(r[2],a+x*.14-z*.24,a+x*.83+y*.1-z*.46,a+x*.86+y*.19+z*.29,a+x*1.48+y*(.61+.14*f)+z*.41,.88+.18*f)
  draw(r[3],a+x*.31+y*.05,a+x*.74+y*.22,a+x*1.06-z*.11,a+x*1.21+y*.45+z*.18,.89)
 end
 draw(s.gem,center-y*.11,center+y*.13,center+y*.32,center+y*(.72+.08*beat),1.13)
end
return M