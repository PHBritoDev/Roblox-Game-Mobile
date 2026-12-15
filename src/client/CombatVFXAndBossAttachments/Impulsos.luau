-- O referencial dos pés é o mesmo de SkinnedEnemies. A marca fica no lugar do impulso.
local RS=game:GetService("ReplicatedStorage")
local Run=game:GetService("RunService")
local brush=require(RS:WaitForChild("TracoVivo"))
local tex=require(RS:WaitForChild("VFXKit")).TEX
local V,C=Vector3.new,Color3.fromRGB
local sin,cos,pi=math.sin,math.cos,math.pi
local themes={
 TT1={C(244,72,136),C(255,225,215),tex.Petal,9},
 TT2={C(205,6,91),C(255,178,213),tex.Petal,16},
 TT3={C(247,42,0),C(255,186,44),tex.Spark,19},
 TT4={C(243,19,0),C(255,143,7),tex.Shard,15},
 TT5={C(123,12,194),C(219,105,255),tex.Shard,11},
 TT6={C(197,1,29),C(255,44,31),tex.Spark,13},
 TT7={C(0,132,203),C(88,255,250),tex.Petal,12},
 TT8={C(255,139,8),C(255,240,137),tex.Flare,15}
}
local gold={C(232,126,5),C(255,247,146)}
local ice={C(18,85,232),C(108,236,255)}
local dark={C(24,3,36),nil,true}
local function radial(a,r,y) return V(cos(a)*r,y,sin(a)*r) end
local function draw(s,u)
 local air,land=s.air,s.land
 local id=s.id
 local e=1-(1-u)^3
 local fade=math.min(1,(1-u)*2.15)
 local power=fade*math.min(1,.28+u*10)
 local R=s.radius
 local Y=if land then .26 else 1
 local spin=if air then -1 else 1
 local n=0
 local function ink(a,b,c,d,w,pal,tail)
  n+=1
  if not s.lines[n] then
   local t=pal or s.theme
   s.lines[n]=brush(s.host,t[1],t[2],t[3]==true)
  end
  s.lines[n](a*R,b*R,c*R,d*R,w*power*R,tail)
 end
 local rise=Y*(.26+.74*e)
 if id=="TT1" then
  -- Uma pequena flor vista de cima.
  for j=1,5 do
   local a=j*2*pi/5+u*.44
   ink(radial(a,.1,0),radial(a-.81,e,.07),radial(a+.68,e,.12),radial(a,.12,.18*rise),.055)
  end
 elseif id=="TT2" then
  -- Coroa de pétalas em relevo e duas fitas que se cruzam.
  for j=1,7 do
   local a=j*2*pi/7+spin*e*.97
   local k=.86*e
   local top=radial(a,k,rise*(.51+.12*sin(j*3+u*4)))
   ink(radial(a-.45,.36*e,0),radial(a-.4,k,.14*rise),top+radial(a-.5,.1,0),top,.058)
   ink(top,top+radial(a+.94,.18,-.05),radial(a+.58,k,.08*rise),radial(a+.45,.36*e,0),.037,nil,.5)
  end
  for d=-1,1,2 do
   ink(V(-e*d,.03,-.28),V(-e*d,.27*rise,1.17),V(.54*d,.34*rise,1.24),V(e*d,rise,.22),.043)
  end
 elseif id=="TT3" then
  -- A crosta quebra em segmentos e jorra nos pontos de ruptura.
  for j=1,6 do
   local a=j*pi/3+.17*spin
   local b=radial(a+spin*.32*sin(j*2.45),(.45+.11*cos(j*4))*e,.025)
   local c=radial(a,(.93+.19*sin(j*8))*e,.018)
   ink(Vector3.zero,b*.31,b*.69,b,.099)
   ink(b,b:Lerp(c,.3),b:Lerp(c,.7),c,.065)
   ink(b,b,radial(a+.45,.62*e,.025),radial(a+.54,.76*e,.025),.036)
   ink(b,b+radial(a,.04,.51*rise),radial(a,.67,.78*rise),radial(a,.82*e,rise*(.25+.2*cos(j*2))-.1*u),.077)
  end
 elseif id=="TT4" then
  -- Duas garras de três lâminas abrindo para trás.
  for d=-1,1,2 do
   for j=0,2 do
    local r=.57+.23*j
    local high=rise*(1.24-.28*j)
    local tip=V(d*r*e,high,spin*(.58-.39*j))
    local foot=V(.12*d,.02,.16*j-.32)
    ink(foot,V(d*r*.6,-.05,-.2),V(d*r*1.35*e,.42*high,.33),tip,.11)
    ink(foot,V(d*.4,.04,.04),V(d*r*e,.25*high,.65),tip,.027,gold)
   end
  end
 elseif id=="TT5" then
  -- Raízes negras em espiral. Cada ponta brota de uma bifurcação.
  for j=1,5 do
   local a=2*pi*j/5+.65*e*spin
   local b=radial(a+.85,.35,.39*rise)
   local c=radial(a-.58,1.23*e,.12*rise)
   local tip=radial(a+.33,.86*e,(.61+.27*sin(j*2))*rise)
   ink(Vector3.zero,b,c,tip,.165,dark)
   ink(V(0,.03,0),b+V(0,.06,0),c+V(0,.04,0),tip,.041)
   local fork=(3*b+3*c+tip)/8
   ink(fork,radial(a,.78*e,.18*rise),radial(a+.32,.83*e,.43*rise),radial(a+.58,1.09*e,.36*rise),.056)
  end
 elseif id=="TT6" then
  -- Olho aberto no plano inclinado, fecha a pupila antes de sumir.
  local open=rise*math.min(1,fade*1.8)
  local function eye(x,y) return V(x*e,(.51+y)*open,y*.75) end
  for d=-1,1,2 do
   local a,b,c,z=eye(-1.13,0),eye(-.21,.6*d),eye(.35,.6*d),eye(1.13,0)
   ink(a,b,c,z,.37,dark,.45)
   ink(a,eye(-.28,.68*d),eye(.31,.68*d),z,.083,nil,.48)
   ink(eye(0,0),eye(.03*d,.17*d),eye(.03*d,.28*d),eye(0,.43*d),.172)
   ink(eye(.24*d,-.02),eye(.74*d,-.86),eye(1.3*d,-.3),eye(1.35*d,.28),.05)
  end
 elseif id=="TT7" then
  -- Uma batida de asas. As penas externas abrem primeiro.
  for d=-1,1,2 do
   for j=0,4 do
    local x=d*(1.34-.106*j)*e
    local y=(1.21-.275*j)*rise
    local tip=V(x,y,spin*(.36-j*.088))
    local foot=V(d*.075,0,.08)
    ink(foot,V(x*.29,.19*rise,.2),V(x*.77,y*.51,.41),tip,.082)
    ink(tip,V(x*.82,y*.63,.3),V(x*.49,y*.21,.15),foot,.021,gold,.45)
   end
  end
 else
  -- Seis pontas com facetas azuis e raios verticais em sequência.
  for j=1,6 do
   local a=j*pi/3+spin*e*.43
   local b=radial(a-.524,.43*e,.035)
   local z=radial(a+.524,.43*e,.035)
   local tip=radial(a,1.17*e,.08*rise)
   ink(b,b,tip,tip,.066,gold,.33)
   ink(tip,tip,z,z,.054,ice,.44)
   local h=(if j%2==1 then .95 else .53)*rise
   ink(tip,radial(a,e,h*.16),radial(a-.19*spin,.67*e,h*.64),radial(a-.26*spin,.54*e,h),.052,gold)
  end
 end
 -- Só as faíscas altas acompanham a subida. O desenho de baixo não desliza.
 local lift=Vector3.zero
 if not land and s.root.Parent then
  local delta=s.host.CFrame:VectorToObjectSpace(s.root.Position-s.from)
  if delta.Magnitude<32 then lift=delta end
 end
 for i,item in s.motes do
  local a,g,img=item[1],item[2],item[3]
  local j=i*2.39996
  local k=.5+.5*sin(7.13*i)
  local r=(.42+.69*k)*e
  local h=(.36+.86*(1-k))*4*u*(1-u)*Y
  local size=.164
  if id=="TT1" or id=="TT2" then
   j+=u*spin*(if id=="TT1" then 1.4 else 3.4)
   h*=.81 size=.213
  elseif id=="TT3" or id=="TT4" then
   r*=1.12 h*=1.2 size=.145
  elseif id=="TT5" then
   h*=u r=.8*e+.21*cos(i+u*5) j-=u*1.8
  elseif id=="TT6" then
   r=1.38*(1-u) h*=.46 size=.115
  elseif id=="TT7" then
   h*=.9 r*=1.28 size=.183
  else
   j=pi/3*i+spin*e*.43 r=(i>6 and .61 or 1.17)*e
   if i<=6 then h=.08*rise end
   size=.255
  end
  if not land and i%2==0 and (id~="TT8" or i>6) then
   local f=.52+.38*k
   if id=="TT2" or id=="TT5" then j+=spin*u*3 end
   if id=="TT7" or id=="TT4" then j=if i%4==0 then .13 else pi-.13 end
   a.Position=lift*f+radial(j,.24+.19*k,h*.36)*R
   size*=1.14
  else
   a.Position=radial(j,r,h)*R
  end
  local width=R*size*power*(.58+.54*k)
  g.Size=UDim2.fromScale(width,width)
  img.ImageTransparency=1-power
  img.Rotation=if id=="TT8" then 45 else i*47+spin*u*192
 end
end

local active={}
local loop
local function step(dt)
 for i=#active,1,-1 do
  local s=active[i]
  s.age+=dt
  if s.age>=s.life or not s.host.Parent or not s.char.Parent or s.id~=s.char:GetAttribute("Skin") then
   s.host:Destroy()
   table.remove(active,i)
  else
   draw(s,s.age/s.life)
  end
 end
 if #active==0 then loop:Disconnect() loop=nil end
end
return function(char,kind)
 local id=char and char:GetAttribute("Skin")
 local pal=themes[id]
 if not pal then return false end
 local air=kind=="DoubleJump"
 local land=kind=="PlayerLand"
 if id=="TT1" and (air or land) then return false end
 local root=char:FindFirstChild("HumanoidRootPart")
 local hum=char:FindFirstChildOfClass("Humanoid")
 if not root or not hum or hum.Health<=0 then return true end
 local feet=root.Position-Vector3.yAxis*(root.Size.Y*.5+hum.HipHeight)
 local yaw=Vector3.yAxis:Cross(root.CFrame.RightVector)
 local host=Instance.new("Part")
 host.Name="Impulso_"..id.."_"..kind
 host.Anchored=true host.CanCollide=false host.CanTouch=false host.CanQuery=false
 host.CastShadow=false host.Transparency=1 host.Size=Vector3.one*.1
 local origin=feet+Vector3.yAxis*(if air then .28 else .14)
 host.CFrame=CFrame.lookAt(origin,origin+(if yaw.Magnitude>.01 then yaw.Unit else -Vector3.zAxis))
 host.Parent=workspace
 game:GetService("Debris"):AddItem(host,2)
 local h=math.clamp(tonumber(char:GetAttribute("SkinH")) or 9,7,11)
 local s={root=root,from=root.Position,id=id,char=char,host=host,theme=pal,lines={},motes={},age=0,air=air,land=land,
  life=if land then .34 elseif air then .69 else .57,
  radius=h*(if land then .329 elseif air then .53 else .454)}
 for i=1,if land then 6 else pal[4] do
  local a=Instance.new("Attachment",host)
  local gui=Instance.new("BillboardGui",a)
  gui.LightInfluence=0 gui.Brightness=1.67
  local img=Instance.new("ImageLabel")
  img.BackgroundTransparency=1 img.Size=UDim2.fromScale(1,1)
  img.Image=pal[3] img.ImageColor3=if i%3==1 then pal[1] else pal[2]
  img.Parent=gui
  s.motes[i]={a,gui,img}
 end
 table.insert(active,s)
 if not loop then loop=Run.RenderStepped:Connect(step) end
 return true
end