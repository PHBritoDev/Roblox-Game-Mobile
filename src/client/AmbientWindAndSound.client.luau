-- Movimentacao ambiental suave da vegetacao rasteira, petalas ao vento e estado sonoro dia/noite (Android).
-- Opera apenas no cliente, em raio curto (70 studs) e a 8 Hz, sem fisica nem rede.
local Players=game:GetService("Players")
local RunService=game:GetService("RunService")
local Lighting=game:GetService("Lighting")
local Workspace=game:GetService("Workspace")
local ReplicatedStorage=game:GetService("ReplicatedStorage")

local localPlayer=Players.LocalPlayer
local UPDATE_INTERVAL=0.125 -- 8 Hz para economizar CPU/bateria no Android
local SWAY_RADIUS=70
local MAX_SWAY_PARTS=28
local RESCAN_INTERVAL=2.5

local elapsed=0
local clock=0
local lastScan=-100
local trackedParts={}

-- Brisa suave com petalas de Sakura acompanhando o jogador em raio curto (sem custo global)
local petalFolder=Workspace:FindFirstChild("DreamcoreLocalPetals")
if petalFolder then petalFolder:Destroy() end
petalFolder=Instance.new("Folder")
petalFolder.Name="DreamcoreLocalPetals"
petalFolder.Parent=Workspace

local petalAnchor=Instance.new("Part")
petalAnchor.Name="Brisa de petalas Sakura"
petalAnchor.Anchored=true
petalAnchor.Transparency=1
petalAnchor.Size=Vector3.new(32,2,32)
petalAnchor.CanCollide=false
petalAnchor.CanTouch=false
petalAnchor.CanQuery=false
petalAnchor.CastShadow=false
petalAnchor.Parent=petalFolder

local petalEmitter=Instance.new("ParticleEmitter")
petalEmitter.Name="Petalas ao vento"
petalEmitter.Texture="rbxasset://textures/particles/sparkles_main.dds"
petalEmitter.Color=ColorSequence.new({
 ColorSequenceKeypoint.new(0,Color3.fromRGB(255,204,226)),
 ColorSequenceKeypoint.new(0.5,Color3.fromRGB(241,132,192)),
 ColorSequenceKeypoint.new(1,Color3.fromRGB(218,128,214)),
})
petalEmitter.Size=NumberSequence.new({
 NumberSequenceKeypoint.new(0,0.28),
 NumberSequenceKeypoint.new(0.5,0.42),
 NumberSequenceKeypoint.new(1,0.18),
})
petalEmitter.Transparency=NumberSequence.new({
 NumberSequenceKeypoint.new(0,1),
 NumberSequenceKeypoint.new(0.18,0.18),
 NumberSequenceKeypoint.new(0.85,0.35),
 NumberSequenceKeypoint.new(1,1),
})
petalEmitter.Rate=5
petalEmitter.Lifetime=NumberRange.new(6,10)
petalEmitter.Speed=NumberRange.new(1.1,2.4)
petalEmitter.Acceleration=Vector3.new(1.8,-0.9,0.8)
petalEmitter.RotSpeed=NumberRange.new(-45,45)
petalEmitter.Rotation=NumberRange.new(0,360)
petalEmitter.Drag=0.55
petalEmitter.LightEmission=0.12
petalEmitter.SpreadAngle=Vector2.new(35,35)
petalEmitter.Enabled=false
petalEmitter.Parent=petalAnchor

local function isNight(hour)
 return hour>=19.5 or hour<=5.6
end

local function rescanNearbyFoliage(origin)
 table.clear(trackedParts)
 local generated=Workspace:FindFirstChild("DreamcoreGenerated")
 if not generated then return end
 for _,folderName in ipairs({"Lago do Reflexo — recanto nostalgico","Sub-bosque autoral permanente"}) do
  local folder=generated:FindFirstChild(folderName)
  if folder then
   for _,item in ipairs(folder:GetChildren()) do
    if #trackedParts>=MAX_SWAY_PARTS then break end
    if item:IsA("BasePart") and not item.CanCollide then
     local dist=(item.Position-origin).Magnitude
     if dist<=SWAY_RADIUS then
      local baseCF=item:GetAttribute("BaseCFrame")
      if not baseCF then
       baseCF=item.CFrame
       item:SetAttribute("BaseCFrame",baseCF)
      end
      table.insert(trackedParts,{part=item,base=baseCF,phase=(item.Position.X*0.37+item.Position.Z*0.53)})
     end
    end
   end
  end
 end
end

local function stepAmbient(dt)
 clock+=dt
 if ReplicatedStorage:GetAttribute("ForestState")~="Ready" then
  petalEmitter.Enabled=false
  return
 end
 local character=localPlayer.Character
 local root=character and character:FindFirstChild("HumanoidRootPart")
 if not root then
  petalEmitter.Enabled=false
  return
 end

 if localPlayer:GetAttribute("ClientRegion") then
  petalEmitter.Enabled=false
  return
 end
 petalAnchor.CFrame=CFrame.new(root.Position+Vector3.new(0,14,0))
 petalEmitter.Enabled=true

 -- Atualiza estado ambiental de audio/atmosfera local conforme o horario
 local hour=Lighting.ClockTime
 local night=isNight(hour)
 localPlayer:SetAttribute("AmbientSoundProfile",if night then "NightCricketsAndBreeze" else "DaylightMeadowBreeze")
 localPlayer:SetAttribute("NightCricketsActive",night)

 if clock-lastScan>=RESCAN_INTERVAL then
  lastScan=clock
  rescanNearbyFoliage(root.Position)
 end

 for _,entry in ipairs(trackedParts) do
  local p=entry.part
  if p and p.Parent then
   local sway=math.sin(clock*1.85+entry.phase)*0.045
   local roll=math.cos(clock*1.35+entry.phase)*0.032
   p.CFrame=entry.base*CFrame.Angles(sway,0,roll)
  end
 end
end

local conn=RunService.Heartbeat:Connect(function(dt)
 elapsed+=math.min(dt,0.1)
 if elapsed<UPDATE_INTERVAL then return end
 local delta=elapsed
 elapsed=0
 stepAmbient(delta)
end)

script.Destroying:Connect(function()
 conn:Disconnect()
 table.clear(trackedParts)
 petalFolder:Destroy()
end)
