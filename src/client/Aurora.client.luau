-- Cortinas de aurora originais para noites da Floresta Sakura das Memorias.
-- Beam leve, sem texturas/sons de terceiros, sem fisica ou replicacao por frame.
-- Inclui resposta sutil de reflexo na agua e luz ambiente modulada pela abertura da copa.
-- A aparencia final precisa de captura REAL em cliente Roblox; proxy Blender nao cobre Beams.
local Players=game:GetService("Players")
local RunService=game:GetService("RunService")
local Lighting=game:GetService("Lighting")
local Workspace=game:GetService("Workspace")
local ReplicatedStorage=game:GetService("ReplicatedStorage")

local localPlayer=Players.LocalPlayer
local existing=Workspace:FindFirstChild("DreamcoreLocalAurora")
if existing then existing:Destroy() end
local folder=Instance.new("Folder")
folder.Name="DreamcoreLocalAurora"
folder.Parent=Workspace

local UPDATE_INTERVAL=0.12 -- ~8 Hz, suave e leve no Android
local MAX_BANDS=6
local elapsed=0
local clock=0
local anchorCenter=nil

local palette={
 Color3.fromRGB(145,84,218),  -- roxo profundo
 Color3.fromRGB(186,98,232),  -- violeta luminoso
 Color3.fromRGB(224,104,196), -- magenta suave
 Color3.fromRGB(108,136,226), -- azul crepuscular
 Color3.fromRGB(92,188,186),  -- toque turquesa sutil
 Color3.fromRGB(168,108,224), -- lavanda atmosferica
}

local function anchor(name)
 local p=Instance.new("Part")
 p.Name=name
 p.Anchored=true
 p.Transparency=1
 p.Size=Vector3.new(0.5,0.5,0.5)
 p.CanCollide=false
 p.CanTouch=false
 p.CanQuery=false
 p.CastShadow=false
 p.Parent=folder
 local attachment=Instance.new("Attachment")
 attachment.Parent=p
 return p,attachment
end

local function createBand(index)
 local left,leftAttach=anchor("Aurora esquerda "..index)
 local right,rightAttach=anchor("Aurora direita "..index)
 local beam=Instance.new("Beam")
 beam.Name="Cortina boreal "..index
 beam.Attachment0=leftAttach
 beam.Attachment1=rightAttach
 beam.FaceCamera=true
 beam.Segments=28
 beam.Width0=30+index*6
 beam.Width1=26+index*5
 beam.LightEmission=0.62
 beam.LightInfluence=0
 beam.CurveSize0=54
 beam.CurveSize1=-50
 beam.Enabled=false
 local color=palette[index]
 local blend=palette[(index%#palette)+1]
 beam.Color=ColorSequence.new({
  ColorSequenceKeypoint.new(0,color),
  ColorSequenceKeypoint.new(0.5,blend),
  ColorSequenceKeypoint.new(1,color)
 })
 beam.Parent=left
 return {left=left,right=right,beam=beam,index=index,phase=index*1.47}
end

local bands={}
for index=1,MAX_BANDS do
 bands[index]=createBand(index)
end

-- Reflexos lentos na superficie do Lago do Reflexo e da travessia do rio.
local function createWaterShimmer(name,centerPos,span)
 local left,leftAttach=anchor(name.." A")
 local right,rightAttach=anchor(name.." B")
 left.CFrame=CFrame.new(centerPos+Vector3.new(-span,0,-span*0.35))
 right.CFrame=CFrame.new(centerPos+Vector3.new(span,0,span*0.35))
 local beam=Instance.new("Beam")
 beam.Name=name
 beam.Attachment0=leftAttach
 beam.Attachment1=rightAttach
 beam.FaceCamera=false
 beam.Segments=10
 beam.Width0=10
 beam.Width1=10
 beam.LightEmission=0.45
 beam.LightInfluence=0
 beam.CurveSize0=8
 beam.CurveSize1=-8
 beam.Enabled=false
 beam.Color=ColorSequence.new({
  ColorSequenceKeypoint.new(0,palette[1]),
  ColorSequenceKeypoint.new(0.5,palette[3]),
  ColorSequenceKeypoint.new(1,palette[4]),
 })
 beam.Parent=left
 return beam
end

local lakeShimmer=createWaterShimmer("Reflexo Aurora Lago",Vector3.new(-84,-1.88,-151),13)
local riverShimmer=createWaterShimmer("Reflexo Aurora Rio",Vector3.new(132,-1.88,-89),12)

-- Luz difusa sutil local modulada pela abertura de copa (sem criar dezenas de luzes).
local skyFillAnchor=anchor("AuroraSkyFill")
local skyFillLight=Instance.new("PointLight")
skyFillLight.Name="LuzBorealAmbiente"
skyFillLight.Color=Color3.fromRGB(168,116,228)
skyFillLight.Range=46
skyFillLight.Brightness=0
skyFillLight.Shadows=false
skyFillLight.Enabled=false
skyFillLight.Parent=skyFillAnchor

local skyCheckParams=RaycastParams.new()
skyCheckParams.FilterType=Enum.RaycastFilterType.Include

local lastSkySample=-10
local openSkyFactor=1.0
local wasAuroraActive=false

local function sampleOpenSky(origin)
 local generated=Workspace:FindFirstChild("DreamcoreGenerated")
 if not generated then return 1.0 end
 skyCheckParams.FilterDescendantsInstances={generated}
 local hit=Workspace:Raycast(origin+Vector3.new(0,2.5,0),Vector3.new(0,85,0),skyCheckParams)
 return if hit then 0.35 else 1.0
end

local function nightVisibility()
 local hour=Lighting.ClockTime
 if hour>=20.5 then return math.clamp((hour-20.5)/2.1,0,1) end
 if hour<5.4 then return math.clamp((5.4-hour)/1.3,0,1) end
 return 0
end

local function updateAurora(dt)
 clock+=dt
 local character=localPlayer.Character
 local root=character and character:FindFirstChild("HumanoidRootPart")
 local factor=nightVisibility()
 if ReplicatedStorage:GetAttribute("ForestState")~="Ready" or not root or factor<0.02 then
  for _,band in bands do band.beam.Enabled=false end
  lakeShimmer.Enabled=false
  riverShimmer.Enabled=false
  skyFillLight.Enabled=false
  if wasAuroraActive then
   wasAuroraActive=false
   localPlayer:SetAttribute("AuroraOpenSkyFactor",0)
  end
  return
 end
 wasAuroraActive=true
 if clock-lastSkySample>=0.75 then
  lastSkySample=clock
  openSkyFactor=openSkyFactor+(sampleOpenSky(root.Position)-openSkyFactor)*0.45
  localPlayer:SetAttribute("AuroraOpenSkyFactor",math.floor(openSkyFactor*100+0.5)/100)
 end
 if not anchorCenter or (anchorCenter-root.Position).Magnitude>190 then
  anchorCenter=root.Position
 end
 local activeColorIndex=math.floor(clock*0.07)%#palette+1
 local cMain=palette[activeColorIndex]
 local cNext=palette[(activeColorIndex%#palette)+1]
 local cBlend=cMain:Lerp(cNext,(clock*0.07)%1)

 for _,band in bands do
  local i=band.index
  local drift=math.sin(clock*0.085+band.phase)*22
  local wave=math.sin(clock*0.125+band.phase)*13
  local z=-180-i*28
  local height=210+i*18
  band.left.CFrame=CFrame.new(anchorCenter+Vector3.new(-330+drift,height+wave,z))
  band.right.CFrame=CFrame.new(anchorCenter+Vector3.new(330+drift,height-wave,z))
  band.beam.CurveSize0=42+math.sin(clock*0.075+band.phase)*26
  band.beam.CurveSize1=-44+math.cos(clock*0.085+band.phase)*22
  local c0=palette[i]:Lerp(cBlend,0.35)
  local c1=palette[(i%#palette)+1]:Lerp(cNext,0.35)
  band.beam.Color=ColorSequence.new({
   ColorSequenceKeypoint.new(0,c0),
   ColorSequenceKeypoint.new(0.5,c1),
   ColorSequenceKeypoint.new(1,c0),
  })
  local strength=(0.17+math.sin(clock*0.105+band.phase)*0.03)*factor
  local middle=1-strength
  band.beam.Transparency=NumberSequence.new({
   NumberSequenceKeypoint.new(0,1),
   NumberSequenceKeypoint.new(0.13,1-strength*0.54),
   NumberSequenceKeypoint.new(0.38,middle),
   NumberSequenceKeypoint.new(0.65,1-strength*0.83),
   NumberSequenceKeypoint.new(0.86,1-strength*0.42),
   NumberSequenceKeypoint.new(1,1)
  })
  band.beam.Width0=28+i*6+math.sin(clock*0.15+band.phase)*5
  band.beam.Width1=24+i*5+math.cos(clock*0.14+band.phase)*5
  band.beam.Enabled=true
 end

 -- Reflexos suaves na agua sincronizados com a aurora
 local waterPulse=0.11+math.sin(clock*0.28)*0.025
 local waterAlpha=1-(waterPulse*factor)
 local shimmerSeq=NumberSequence.new({
  NumberSequenceKeypoint.new(0,1),
  NumberSequenceKeypoint.new(0.25,waterAlpha),
  NumberSequenceKeypoint.new(0.5,math.clamp(waterAlpha-0.04,0.72,1)),
  NumberSequenceKeypoint.new(0.75,waterAlpha),
  NumberSequenceKeypoint.new(1,1),
 })
 local shimmerColor=ColorSequence.new({
  ColorSequenceKeypoint.new(0,cMain),
  ColorSequenceKeypoint.new(0.5,cBlend),
  ColorSequenceKeypoint.new(1,cNext),
 })
 for _,shimmer in {lakeShimmer,riverShimmer} do
  shimmer.Color=shimmerColor
  shimmer.Transparency=shimmerSeq
  shimmer.Enabled=true
 end

 -- Contribuicao sutil de luz violeta/magenta em areas abertas sob o ceu
 skyFillAnchor.CFrame=CFrame.new(root.Position+Vector3.new(0,15,0))
 skyFillLight.Color=cBlend:Lerp(Color3.fromRGB(168,116,228),0.4)
 skyFillLight.Brightness=0.28*factor*openSkyFactor
 skyFillLight.Enabled=skyFillLight.Brightness>0.02
end

local connection=RunService.Heartbeat:Connect(function(dt)
 elapsed+=math.min(dt,0.1)
 if elapsed<UPDATE_INTERVAL then return end
 local interval=elapsed
 elapsed=0
 updateAurora(interval)
end)

script.Destroying:Connect(function()
 connection:Disconnect()
 folder:Destroy()
end)
