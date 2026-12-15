-- Pluma de marfim, com ráquis dourada e duas barbas assimétricas.
-- Uma única textura compartilhada por todas as instâncias locais.
local Pluma={}
local U,R,V=UDim2.fromScale,Color3.fromRGB,Vector3.new
local sin,cos,abs,clamp=math.sin,math.cos,math.abs,math.clamp
local tried,atlas=false,nil
local function paint()
 local n=128
 local im=game:GetService("AssetService"):CreateEditableImage({Size=Vector2.new(n,n)})
 if not im then return end
 local data=buffer.create(n*n*4)
 for j=0,n-1 do
  local y=j/n
  local u=clamp((y-.045)/.745,0,1)
  local stem=.42+.36*(y-.55)^2+.1*sin(4.1*y)
  local width=sin(math.pi*u)^.81*(.115+.09*u)
  for i=0,n-1 do
   local x=i/n-stem
   local h=abs(x)
   local f=y+h*(.51+.27*u)
   local vane=width*(if x<0 then 1.06 else .79)
   local red,g,b,alpha=0,0,0,0
   if h<vane then
    local gap=if x<0 then math.min(abs(f-.385),abs(f-.589),abs(f-.70)) else math.min(abs(f-.285),abs(f-.476),abs(f-.65))
    local light=sin(312*f)*5
    red,g,b=if x<0 then 255 else 208,if x<0 then 244+light else 234+light,if x<0 then 204+light else 255
    alpha=clamp((vane-h)*125,0,1)*clamp((gap-.13*h+.006)*130,0,1)
    if vane-h<.012 then red,g,b=255,238,189 end
   end
   if y>.075 and y<.957 and h<.004+.009*y then
    red,g,b,alpha=255,195,87,1
   end
   if alpha>0 then
    local a=(i+j*n)*4
    buffer.writeu8(data,a,red)
    buffer.writeu8(data,a+1,g)
    buffer.writeu8(data,a+2,b)
    buffer.writeu8(data,a+3,255*alpha)
   end
  end
 end
 im:WritePixelsBuffer(Vector2.zero,im.Size,data)
 atlas=im
end
local function sliver(parent,x,y,w,h,angle,color)
 local f=Instance.new("Frame")
 f.BorderSizePixel=0
 f.BackgroundColor3=color
 f.AnchorPoint=Vector2.new(.5,.5)
 f.Position=U(x,y)
 f.Size=U(w,h)
 f.Rotation=angle
 local c=Instance.new("UICorner")
 c.CornerRadius=UDim.new(1,0)
 c.Parent=f
 f.Parent=parent
end
function Pluma.new(at)
 if not tried then tried=true pcall(paint) end
 local bb=Instance.new("BillboardGui")
 bb.Name="PlumaAurora"
 bb.LightInfluence=.06
 bb.Brightness=1.28
 bb.MaxDistance=76
 bb.Enabled=false
 bb.Parent=at
 local img=Instance.new("ImageLabel")
 img.AnchorPoint=Vector2.new(.5,.5)
 img.Position=U(.5,.5)
 img.Size=U(1,1)
 img.BackgroundTransparency=1
 if atlas then
  img.ImageContent=Content.fromObject(atlas)
 else
  -- Alternativa para aparelhos sem orçamento para imagens editáveis.
  for i=0,2 do
   sliver(img,.49-i*.028,.28+.155*i,.187,.43-i*.04,16-i*10,R(255,245,212))
   sliver(img,.593-i*.034,.32+.155*i,.112,.35-i*.031,25-i*5,R(203,234,255))
  end
  sliver(img,.461,.59,.022,.72,12,R(255,193,94))
 end
 img.Parent=bb
 return {at=at,img=img,bb=bb}
end
function Pluma.release(s,pt,dir,d,seed,launch)
 s.cursor=s.cursor%#s.pool+1
 local f=s.pool[s.cursor]
 f.origin=pt
 f.dir=dir
 f.d=d
 f.t=0
 f.life=1.55+.44*abs(sin(seed*8.33))
 f.lift=if launch then .97 else .37
 f.seed=seed
 f.size=(1.24+.3*cos(5.3*seed))*s.k
end
function Pluma.update(s,dt)
 for _,f in s.pool do
  if not f.origin then continue end
  f.t+=dt
  local u=f.t/f.life
  if u>=1 then
   f.bb.Enabled=false
   f.origin=nil
   continue
  end
  local wave=sin(9*u+f.seed)
  local glide=1-math.exp(-4*u)
  local drift=glide*(1.35+.52*wave)+.76*u
  local lift=f.lift*glide-3.8*u^1.38+.18*sin(14*u)*glide
  f.at.WorldPosition=f.origin+(f.dir*drift+V(0,lift,0)+V(-f.dir.Z,0,f.dir.X)*sin(5*u)*.54)*s.k
  local size=f.size*clamp(15*u+.32,0,1)*clamp((1-u)*4,0,1)
  f.bb.Size=U(size,size)
  f.img.Size=U(.6+.4*abs(cos(7*u+f.seed)),1)
  f.img.ImageTransparency=clamp((u-.6)*2.5,0,1)
  f.img.Rotation=f.d*(48+41*wave+95*u)
  f.bb.Enabled=true
 end
end
function Pluma.clear(s)
 for _,f in s.pool do f.bb.Enabled=false f.origin=nil end
end
return Pluma