-- Duas esteiras de vorticidade. Os pontos descrevem hélices em sentidos opostos.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local kit=require(game.ReplicatedStorage:WaitForChild("VFXKit"))
local active={}
local palette={TT4=Color3.fromRGB(255,133,42),TT6=Color3.fromRGB(217,58,118),TT7=Color3.fromRGB(119,242,255),TT8=Color3.fromRGB(255,206,100)}
local function ribbon(root,tint,j)
 local a=Instance.new("Attachment",root)
 local b=Instance.new("Attachment",root)
 a.Name="VorticeAlado" b.Name="VorticeAlado"
 local tr=Instance.new("Trail")
 tr.Attachment0=a tr.Attachment1=b
 tr.Texture=kit.TEX.Trail tr.FaceCamera=true tr.LightEmission=.72
 tr.Color=ColorSequence.new(tint:Lerp(Color3.fromRGB(255,250,223),.42),tint)
 tr.Lifetime=if j==1 then .32 else .21
 tr.MinLength=.12 tr.WidthScale=NumberSequence.new(1,0)
 tr.Transparency=NumberSequence.new(.18,1)
 tr.Parent=a
 local tail=Instance.new("Attachment",root)
 tail.Name="EsteiraAlada"
 local bm=Instance.new("Beam")
 bm.Attachment0=b bm.Attachment1=tail bm.FaceCamera=true bm.Segments=12
 bm.Color=ColorSequence.new(tint,tint:Lerp(Color3.fromRGB(196,241,255),.67))
 bm.Texture=kit.TEX.Trail bm.TextureSpeed=1.3
 bm.LightEmission=.55 bm.Brightness=1.58
 bm.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,.95),NumberSequenceKeypoint.new(.2,.16),NumberSequenceKeypoint.new(.64,.43),NumberSequenceKeypoint.new(1,1)})
 bm.Parent=a
 return {a,b,tr,tail,bm}
end
local function start(p)
 if active[p] then return end
 active[p]=true
 task.spawn(function()
  local c=p.Character
  local r=c and c:FindFirstChild("HumanoidRootPart")
  if not r then active[p]=nil return end
  local h=math.clamp(c:GetAttribute("SkinH") or 10,6,16)
  local t=palette[c:GetAttribute("Skin")] or Color3.fromRGB(145,223,255)
  local ribbons={}
  for i=1,4 do ribbons[i]=ribbon(r,t,if i<=2 then 1 else 2) end
  while r.Parent and p.Character==c and p:GetAttribute("Flying") do
   local remaining=(p:GetAttribute("AirBoostUntil") or 0)-workspace:GetServerTimeNow()
   if remaining<=0 then break end
   local v=r.AssemblyLinearVelocity
   local cf=if v.Magnitude>6 and math.abs(v.Unit.Y)<.97 then CFrame.lookAt(r.Position,r.Position+v) else r.CFrame
   for i,ab in ribbons do
    local d=if i%2==1 then 1 else -1
    local phi=remaining*14+(if i>2 then 2.5 else 0)
    local rad=h*(if i<=2 then .102 else .073)
    local axis=cf.RightVector*d*math.cos(phi)+cf.UpVector*math.sin(phi)
    local pt=r.Position+cf.RightVector*d*h*.5+cf.UpVector*h*.16+axis*rad-cf.LookVector*1.4
    local w=(if i<=2 then .52 else .21)*math.min(1,remaining*4)
    ab[1].WorldPosition=pt+axis*w ab[2].WorldPosition=pt-axis*w
    ab[3].Enabled=v.Magnitude>9
    local tail,bm=ab[4],ab[5]
    local back=-cf.LookVector
    local tang=cf.UpVector*math.cos(phi)-cf.RightVector*d*math.sin(phi)
    local len=math.clamp(v.Magnitude*.28,3,24)*(if i<=2 then 1 else .72)
    tail.WorldPosition=pt+back*len-axis*(rad*1.7)+tang*rad
    ab[2].WorldAxis=(back+tang*.88).Unit
    tail.WorldAxis=(back-tang*.83).Unit
    bm.Enabled=v.Magnitude>9
    bm.CurveSize0=len*.48 bm.CurveSize1=len*.37
    bm.Width0=w*1.9 bm.Width1=.025
   end
   Run.RenderStepped:Wait()
  end
  for _,ab in ribbons do ab[3].Enabled=false ab[5].Enabled=false ab[4]:Destroy() game.Debris:AddItem(ab[1],.4) game.Debris:AddItem(ab[2],.4) end
  active[p]=nil
 end)
end
local function watch(p)
 local function refresh() if (p:GetAttribute("AirBoostUntil") or 0)>workspace:GetServerTimeNow() then start(p) end end
 p:GetAttributeChangedSignal("AirBoostUntil"):Connect(refresh)
 refresh()
end
Players.PlayerAdded:Connect(watch)
for _,p in Players:GetPlayers() do watch(p) end