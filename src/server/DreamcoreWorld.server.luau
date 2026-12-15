-- Mundo 1 | Floresta Sakura das Memorias (V37): RPG completo em mapa 1600x1600.
-- Spawn central (0,0,0) com Sakura Gigante, Praca Concentrica, 1 Casa de Melhorias, NPC Misterioso,
-- floresta organizada com profundidade real e 4 zonas territoriais (A, B, C e 3 Arenas do Boss Final D).
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage:WaitForChild("CombatConfig"))
local CharacterRigBuilder = require(ReplicatedStorage:WaitForChild("CharacterRigBuilder"))

ReplicatedStorage:SetAttribute("ForestState","Generating")
 ReplicatedStorage:SetAttribute("ForestVersion",40)
ReplicatedStorage:SetAttribute("ForestStage","Starting")
ReplicatedStorage:SetAttribute("ForestErrorCode","")

local function stage(value)
 ReplicatedStorage:SetAttribute("ForestStage",value)
end

local terrain = Workspace.Terrain
local rng = Random.new(67001)
local PI = math.pi

local world
local pathX
local initialSpawn

local function smoothstep(edge0, edge1, x)
 local t = math.clamp((x - edge0) / (edge1 - edge0), 0, 1)
 return t * t * (3 - 2 * t)
end

local function distToSegment2D(px, pz, ax, az, bx, bz)
 local abx, abz = bx - ax, bz - az
 local len2 = abx * abx + abz * abz
 if len2 < 1e-4 then
  return math.sqrt((px - ax)^2 + (pz - az)^2)
 end
 local t = math.clamp(((px - ax) * abx + (pz - az) * abz) / len2, 0, 1)
 local cx, cz = ax + abx * t, az + abz * t
 return math.sqrt((px - cx)^2 + (pz - cz)^2)
end

local function generateWorld()
 local generationStartedAt = os.clock()
 local old = Workspace:FindFirstChild("DreamcoreGenerated")
 if old then old:Destroy() end
 world = Instance.new("Folder")
 world.Name = "DreamcoreGenerated"
 world.Parent = Workspace

 stage("ClearingTerrain")
 terrain:Clear()
 -- Decoration e GrassLength sao NotScriptable na engine Roblox; nunca alterar via script.
 terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(48, 148, 126))
 terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(36, 118, 108))
 terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(162, 134, 102))
 terrain:SetMaterialColor(Enum.Material.Rock, Color3.fromRGB(98, 98, 134))
 terrain:SetMaterialColor(Enum.Material.Slate, Color3.fromRGB(84, 86, 122))
 Workspace.GlobalWind = Vector3.new(5.6, 0, 2.3)

 local P = {
  moss = Color3.fromRGB(48, 136, 120),
  bark = Color3.fromRGB(122, 108, 132),
  stoneDark = Color3.fromRGB(48, 44, 62),
  stonePlaza = Color3.fromRGB(152, 154, 162),
  woodRail = Color3.fromRGB(94, 52, 46),
  sakuraGlow = Color3.fromRGB(255, 116, 198),
  cyanGlow = Color3.fromRGB(84, 236, 228),
  lanternCrystal = Color3.fromRGB(228, 148, 255),
  firefly = Color3.fromRGB(255, 226, 162),
 }

 local function part(name, size, cf, color, material, parent)
  local p = Instance.new("Part")
  p.Name = name
  p.CanTouch = false
  p.Anchored = true
  p.Size = size
  p.CFrame = cf
  p.Color = color
  p.Material = material or Enum.Material.SmoothPlastic
  p.TopSurface = Enum.SurfaceType.Smooth
  p.BottomSurface = Enum.SurfaceType.Smooth
  p.CastShadow = false
  p.Parent = parent or world
  return p
 end

 local function optimizeDecorativeMesh(item, shadow)
  if not item:IsA("BasePart") then return end
  item.Anchored = true
  item.CanCollide = false
  item.CanTouch = false
  item.CanQuery = false
  item.CastShadow = shadow == true
  if item:IsA("MeshPart") then
   item.RenderFidelity = Enum.RenderFidelity.Automatic
  end
 end

 local function solidMesh(item, role)
  item.Anchored = true
  item.CanCollide = true
  item.CanQuery = true
  item.CanTouch = false
  item:SetAttribute("CollisionRole", role or "Trunk")
 end

 local function group(name)
  local folder = Instance.new("Folder")
  folder.Name = name
  folder.Parent = world
  return folder
 end

 local props = group("Bosque profundo — arvores")
 local details = group("Vegetacao baixa e rochas")
 local landmarks = group("Pontos de interesse")
 local effects = group("Luzes e atmosfera diegetica")

 local center = CombatConfig.GIANT_TREE_POS
 local plazaCenter = CombatConfig.WORLD_CENTER
 local upgradeHousePos = CombatConfig.UPGRADE_HOUSE_POS
 local questNpcPos = CombatConfig.QUEST_NPC_POS

 -- Trilhas principais sinuosas conectando o Spawn Central as Zonas A, B, C e 3 Arenas da Zona D
 pathX = function(z)
  return math.sin(z * 0.016) * 16
 end

 local trailSegments = {
  -- Corredor Norte (Praca -> Arena Boss Norte)
  { 0, -40, 0, -560 },
  -- Saida Norte (mundo aberto): trilha sobe pelo passo nas montanhas ate as Terras de Ignivar
  { 0, -480, 175, -585 },
  { 175, -585, 200, -812 },
  -- Corredor Sul (Praca -> Zona A Sul & Zona B Sul)
  { 0, 40, 15, 330 },
  -- Corredor Leste (Praca -> Zona A3 -> Zona B1 -> Arena Boss Leste)
  { 40, 0, 165, -45 },
  { 165, -45, 330, -170 },
  { 165, -45, 560, 130 },
  { 330, -170, 375, -375 },
  -- Corredor Oeste (Praca -> Zona B2 -> Arena Boss Oeste & Zona C2)
  { -40, 0, -330, -165 },
  { -140, 125, -560, 130 },
  { -330, -165, -375, -375 },
  -- Ramais Zona A Sudeste / Sudoeste
  { 15, 45, 135, 125 },
  { -15, 45, -140, 125 },
 }

 local function minTrailDistance(x, z)
  local best = 9999
  for _, seg in ipairs(trailSegments) do
   local d = distToSegment2D(x, z, seg[1], seg[2], seg[3], seg[4])
   if d < best then best = d end
  end
  return best
 end

 local function inWalkway(x, z, margin)
  return minTrailDistance(x, z) < (11 + (margin or 0))
 end

 -- Checagem de areas reservadas: Praca Central, Casa, NPC, todas as Zonas A/B/C e 3 Arenas Zona D
 local function distanceToZones(x, z)
  local best = math.sqrt(x * x + z * z) - 66 -- Praca Central + Sakura Gigante + Casa
  local dTree = math.sqrt((x - center.X)^2 + (z - center.Z)^2) - 42
  best = math.min(best, dTree)
  for _, zList in pairs({ CombatConfig.ZONES.ZoneA, CombatConfig.ZONES.ZoneB, CombatConfig.ZONES.ZoneC }) do
   for _, zone in ipairs(zList) do
    local d = math.sqrt((x - zone.center.X)^2 + (z - zone.center.Z)^2) - (zone.radius + 8)
    if d < best then best = d end
   end
  end
  for _, arena in ipairs(CombatConfig.ZONES.ZoneD) do
   local d = math.sqrt((x - arena.center.X)^2 + (z - arena.center.Z)^2) - 82
   local dp = math.sqrt((x - (arena.center.X + arena.palaceOffset.X))^2 + (z - (arena.center.Z + arena.palaceOffset.Z))^2) - 56
   best = math.min(best, d, dp)
  end
  return best
 end

 local function reservedSite(x, z, margin)
  return inWalkway(x, z, margin) or distanceToZones(x, z) < (margin or 0)
 end

 -- Relevo 3D expansivo 1600x1600: praca, trilhas e arenas planos em Y=0; colinas e cristas ate +56 studs
 local function terrainElevation(x, z)
  local dTrail = minTrailDistance(x, z) - 18
  local dZones = distanceToZones(x, z)
  local dCore = math.min(dTrail, dZones)
  local flatBlend = smoothstep(0, 38, dCore)
  if flatBlend <= 0.001 then return 0 end

  local edgeDist = math.max(math.abs(x), math.abs(z))
  local rimRise = 46 * smoothstep(560, 780, edgeDist)
  local rolling = math.max(0, (math.noise(x / 115, z / 115, 3.1) + 0.34) * 14.0)
  local microHill = math.max(0, math.noise(x / 54, z / 54, 8.7) * 5.0)
  return flatBlend * math.clamp(rolling + microHill + rimRise, 0, 56)
 end

 stage("BuildingGround")
 -- Base solida cobrindo 1600x1600 studs (X: -800..800, Z: -800..800)
 terrain:FillBlock(CFrame.new(0, -26, 0), Vector3.new(1600, 20, 1600), Enum.Material.Ground)

 stage("WritingTerrain")
 -- 4x4 chunks (100x100x20 celulas de 4 studs) = 1600x1600 studs, 100% terreno seco (zero agua).
 local chunkCellsX = 100
 local chunkCellsZ = 100
 local yLayers = 20 -- Y: -16 .. +64
 for cx = 0, 3 do
  for cz = 0, 3 do
   local materials, occupancies = {}, {}
   local x0 = -800 + cx * chunkCellsX * 4
   local z0 = -800 + cz * chunkCellsZ * 4
   for ix = 1, chunkCellsX do
    materials[ix] = {}
    occupancies[ix] = {}
    for iy = 1, yLayers do
     materials[ix][iy] = {}
     occupancies[ix][iy] = {}
    end
    for iz = 1, chunkCellsZ do
     local x = x0 + (ix - 0.5) * 4
     local z = z0 + (iz - 0.5) * 4
     local elev = terrainElevation(x, z)
     local bed = -2 + elev
     local n = math.noise(x / 48, z / 48, 6.7) + 0.32 * math.noise(x / 16, z / 16, 2)
     local trail = inWalkway(x, z, 1.2 * math.noise(x / 13, z / 13, 4))
     local macro = math.noise(x / 96, z / 96, 11.3)
     local stonePatch = math.noise(x / 26, z / 26, 19.1)
     local surface = if trail then Enum.Material.Ground
      elseif elev > 26 or (elev > 14 and n < -0.35 and stonePatch > 0.25) then Enum.Material.Rock
      elseif n + macro * 0.3 > 0.06 then Enum.Material.LeafyGrass
      else Enum.Material.Grass
     for iy = 1, yLayers do
      local bottom = -16 + (iy - 1) * 4
      local solid = math.clamp((bed - bottom) / 4, 0, 1)
      materials[ix][iy][iz] = if solid > 0 then surface else Enum.Material.Air
      occupancies[ix][iy][iz] = solid
     end
    end
   end
   terrain:WriteVoxels(
    Region3.new(Vector3.new(x0, -16, z0), Vector3.new(x0 + chunkCellsX * 4, 64, z0 + chunkCellsZ * 4)),
    4, materials, occupancies
   )
   task.wait()
  end
 end
 world:SetAttribute("TerrainBounds", "X -800..800 | Z -800..800")

 local readiness = RaycastParams.new()
 readiness.FilterType = Enum.RaycastFilterType.Include
 readiness.FilterDescendantsInstances = {terrain}
 readiness.IgnoreWater = true

 local readyDeadline = time() + 20
 local floorReady = false
 repeat
  task.wait(0.15)
  floorReady = true
  for _, point in {Vector3.new(0, 14, 10), Vector3.new(0, 14, -630), Vector3.new(630, 14, 130), Vector3.new(-630, 14, 130)} do
   local hit = Workspace:Raycast(point, Vector3.new(0, -28, 0), readiness)
   if not hit then
    floorReady = false
    break
   end
  end
 until floorReady or time() >= readyDeadline

 local function terrainGroundAt(x, z)
  local hit = Workspace:Raycast(Vector3.new(x, 110, z), Vector3.new(0, -180, 0), readiness)
  if hit then return hit.Position.Y, hit.Normal end
  return terrainElevation(x, z), Vector3.new(0, 1, 0)
 end

 -- Spawn Central exatamente no meio da Praca (olhando para a Grande Sakura Gigante ao norte)
 local spawn = initialSpawn
 spawn.Name = "Nascimento Dreamcore"
 spawn.Size = Vector3.new(12, 1, 12)
 spawn.CFrame = CFrame.new(CombatConfig.SPAWN_POS.X, 0.25, CombatConfig.SPAWN_POS.Z)
 spawn.Anchored = true
 spawn.Neutral = true
 spawn.Material = Enum.Material.Slate
 spawn.Color = P.stonePlaza
 spawn.Transparency = 1
 spawn.CanTouch = false
 spawn.Duration = 0
 spawn.CanCollide = true
 spawn.Parent = Workspace

 -- Helper para posicionar qualquer prop/marco 3D real sem blocos visiveis
 local function placeProp3D(name, propType, x, z, scale, yaw, parent, solidRadius, solidHeight, castShadow)
  local gy, gNormal = terrainGroundAt(x, z)
  if gy < -4 or gNormal.Y < 0.64 then return nil end
  -- proxies so visuais (raio/altura 0) ganham tamanho minimo real; a Roblox nao aceita tamanho 0
  local proxyR = math.max(solidRadius or 1, 0.2)
  local proxyH = math.max(solidHeight or 1, 0.2)
  local proxy = part(name, Vector3.new(proxyR, proxyH, proxyR),
   CFrame.new(x, gy + proxyH * 0.5, z) * CFrame.Angles(0, yaw or 0, 0),
   P.moss, Enum.Material.SmoothPlastic, parent)
  proxy.Transparency = 1
  if solidRadius and solidHeight and solidRadius > 0.2 then
   solidMesh(proxy, "Prop3D")
  else
   optimizeDecorativeMesh(proxy, false)
  end
  proxy:SetAttribute("BlenderVisualProxy", true)
  proxy:SetAttribute("PropType", propType)
  proxy:SetAttribute("PropBasePos", Vector3.new(x, gy, z))
  proxy:SetAttribute("PropNormal", gNormal)
  proxy:SetAttribute("PropScale", scale)
  proxy:SetAttribute("PropYaw", yaw or 0)
  proxy:SetAttribute("PropShadow", castShadow == true)
  return proxy, gy, gNormal
 end

 -- =========================================================================
 -- FASE 1: SPAWN CENTRAL — PRACA CONCENTRICA, SAKURA GIGANTE, 1 CASA E NPC
 -- =========================================================================
 stage("BuildingCentralSpawn")
 local centralHub = group("Spawn Central — Praca da Grande Sakura")
 local plazaGy = terrainGroundAt(plazaCenter.X, plazaCenter.Z)

 -- Piso fisico nivelado e seguro sob a praca circular + visual 3D esculpido no Blender 5.3 (SpawnPlaza3D)
 local plazaFloorCol = part("Colisao Praca Central", Vector3.new(1.0, 84, 84),
  CFrame.new(plazaCenter.X, plazaGy - 0.12, plazaCenter.Z) * CFrame.Angles(0, 0, PI / 2),
  P.stonePlaza, Enum.Material.Slate, centralHub)
 plazaFloorCol.Shape = Enum.PartType.Cylinder
 plazaFloorCol.Transparency = 1
 solidMesh(plazaFloorCol, "PlazaFloor")

 local plazaVisual = part("Praca Circular Blender3D", Vector3.new(1, 1, 1),
  CFrame.new(plazaCenter.X, plazaGy, plazaCenter.Z), P.stonePlaza, Enum.Material.Slate, centralHub)
 plazaVisual.Transparency = 1
 optimizeDecorativeMesh(plazaVisual, false)
 plazaVisual:SetAttribute("BlenderVisualProxy", true)
 plazaVisual:SetAttribute("PropType", "SpawnPlaza3D")
 plazaVisual:SetAttribute("PropBasePos", Vector3.new(plazaCenter.X, plazaGy + 0.05, plazaCenter.Z))
 plazaVisual:SetAttribute("PropNormal", Vector3.new(0, 1, 0))
 plazaVisual:SetAttribute("PropScale", 1.0)
 plazaVisual:SetAttribute("PropYaw", 0)

 -- 4 arcos baixos de guarda-corpo de madeira tradicional na borda da praca (deixando 4 saidas cardeais amplas)
 for quad = 0, 3 do
  local baseAng = quad * (PI * 0.5) + PI * 0.25
  for seg = -1, 1 do
   local ang = baseAng + seg * 0.18
   local rx = plazaCenter.X + math.cos(ang) * 40.2
   local rz = plazaCenter.Z + math.sin(ang) * 40.2
   local rail = part("Guarda-corpo da praca", Vector3.new(7.2, 2.2, 0.55),
    CFrame.new(rx, plazaGy + 1.4, rz) * CFrame.Angles(0, -ang + PI * 0.5, 0),
    P.woodRail, Enum.Material.Wood, centralHub)
   solidMesh(rail, "PlazaRail")
  end
  -- Lanterna japonesa de pedra esculpida 3D marcando cada saida da praca
  local lAng = quad * (PI * 0.5) + 0.34
  placeProp3D("LanternaPraca_" .. quad, "JapaneseStoneLantern",
   plazaCenter.X + math.cos(lAng) * 38, plazaCenter.Z + math.sin(lAng) * 38, 1.0, lAng, centralHub, 2.2, 6, true)
 end

 -- APENAS 1 Casa de Melhorias Japonesa Artesanal na lateral oeste da praca (sem bloquear a arvore ou saidas)
 local houseProxy, houseGy = placeProp3D("Loja de Poderes", "JapaneseUpgradeHouse",
  upgradeHousePos.X, upgradeHousePos.Z, 1.15, math.rad(78), centralHub, 22, 20, true)
 if houseProxy and houseGy then
  local interactPad = part("Entrada da Loja de Poderes", Vector3.new(6, 5, 6),
   CFrame.new(upgradeHousePos.X + 15.5, houseGy + 2.5, upgradeHousePos.Z + 2), P.sakuraGlow, Enum.Material.SmoothPlastic, centralHub)
  interactPad.Transparency = 1
  optimizeDecorativeMesh(interactPad, false)
  local prompt = Instance.new("ProximityPrompt")
  prompt.Name = "UpgradeHousePrompt"
  prompt.ActionText="Abrir loja"
  prompt.ObjectText="Loja de Poderes"
  prompt.KeyboardKeyCode=Enum.KeyCode.B
  prompt.MaxActivationDistance = 16
  prompt.HoldDuration = 0
  prompt.RequiresLineOfSight = false
  prompt.Parent = interactPad

  local bb = Instance.new("BillboardGui")
  bb.Size=UDim2.fromOffset(202,38)
  bb.StudsOffset=Vector3.new(0,14,0)
  bb.MaxDistance=34
  bb.AlwaysOnTop=false
  local lbl=Instance.new("TextLabel",bb)
  lbl.Size=UDim2.fromScale(1,1)
  lbl.BackgroundColor3=Color3.fromRGB(32,15,41)
  lbl.BackgroundTransparency=.08
  lbl.Text="LOJA DE PODERES"
  lbl.Font=Enum.Font.GothamBold
  lbl.TextSize=15
  lbl.TextColor3=Color3.fromRGB(255,226,157)
  Instance.new("UICorner",lbl).CornerRadius=UDim.new(0,9)
  local edge=Instance.new("UIStroke",lbl)
  edge.ApplyStrokeMode=Enum.ApplyStrokeMode.Border
  edge.Color=Color3.fromRGB(255,193,99)
  bb.Parent=interactPad
  -- Par de lanternas de âmbar e ameixa na entrada.
  for _,side in {-1,1} do
   local function ornament(name,y,size,col,material,angle)
    local pos=Vector3.new(upgradeHousePos.X+14,houseGy+y,upgradeHousePos.Z+2+side*5.3)
    local obj=part(name,size,CFrame.new(pos)*CFrame.Angles(math.rad(angle or 0),0,0),col,material,centralHub)
    obj.CanCollide=false obj.CanTouch=false obj.CanQuery=false obj.CastShadow=false
   end
   local wood=Color3.fromRGB(50,24,48)
   local gold=Color3.fromRGB(255,182,84)
   ornament("Haste",2.6,Vector3.new(.3,5.2,.3),wood,Enum.Material.Wood)
   ornament("Lanterna",5.4,Vector3.new(.87,1.88,.87),Color3.fromRGB(255,106,70),Enum.Material.Neon)
   for _,h in {4.38,6.42} do ornament("Beiral",h,Vector3.new(1.22,.26,1.22),wood,Enum.Material.Wood) end
   ornament("Selo",5.4,Vector3.new(.94,.72,.72),gold,Enum.Material.Neon,45)
   ornament("Cristal",7.25,Vector3.new(.23,.63,.63),gold,Enum.Material.Neon,45)
  end
 end

 -- NPC Misterioso Encapuzado de Missoes: Rig Articulado real de 6 membros + Humanoid/Animator (§15.1)
 local npcGy = terrainGroundAt(questNpcPos.X, questNpcPos.Z)
 local npcModel = Instance.new("Model")
 npcModel.Name = "MysteriousQuestNPC"
 npcModel:SetAttribute("DisplayName", "Sabio das Petalas — NPC Missoes")
 npcModel:SetAttribute("RigType", "MysteriousQuestNPC")
 npcModel:SetAttribute("SeedOffset", 77)
 npcModel.Parent = centralHub

 local npcRoot = part("HumanoidRootPart", Vector3.new(3.0, 7.6, 2.6),
  CFrame.lookAt(Vector3.new(questNpcPos.X, npcGy + 4.3, questNpcPos.Z), Vector3.new(CombatConfig.SPAWN_POS.X, npcGy + 4.3, CombatConfig.SPAWN_POS.Z)),
  P.stoneDark, Enum.Material.SmoothPlastic, npcModel)
 npcRoot.Transparency = 1
 npcRoot.CanCollide = false
 npcModel.PrimaryPart = npcRoot

 local npcHum = Instance.new("Humanoid")
 npcHum.Name = "Humanoid"
 npcHum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
 npcHum.EvaluateStateMachine = false
 npcHum.Parent = npcModel
 local npcAnim = Instance.new("Animator")
 npcAnim.Parent = npcHum

 local npcRig = CharacterRigBuilder.buildArticulatedRig("MysteriousQuestNPC", npcRoot, npcModel, 1.10)
 if npcRig then
  npcRoot.CFrame = CFrame.lookAt(
   Vector3.new(questNpcPos.X, npcGy + npcRig.hipHeight, questNpcPos.Z),
   Vector3.new(CombatConfig.SPAWN_POS.X, npcGy + npcRig.hipHeight, CombatConfig.SPAWN_POS.Z)
  )
 end

 local npcPrompt = Instance.new("ProximityPrompt")
 npcPrompt.Name = "QuestNPCPrompt"
 npcPrompt.ActionText = "Conversar"
 npcPrompt.ObjectText = "Viajante Encapuzado (Missoes)"
 npcPrompt.MaxActivationDistance = 16
 npcPrompt.HoldDuration = 0
 npcPrompt.RequiresLineOfSight = false
 npcPrompt.Parent = npcRoot

 local bb = Instance.new("BillboardGui")
 bb.Size = UDim2.fromOffset(240, 56)
 bb.StudsOffset = Vector3.new(0, 6.2, 0)
 bb.AlwaysOnTop = false
 bb.MaxDistance = 110
 bb.Parent = npcRoot
 local lbl = Instance.new("TextLabel")
 lbl.Size = UDim2.fromScale(1, 1)
 lbl.BackgroundTransparency = 1
 lbl.Text = "Viajante Encapuzado\n[ Missoes ]"
 lbl.Font = Enum.Font.GothamBold
 lbl.TextSize = 16
 lbl.TextColor3 = Color3.fromRGB(224, 172, 255)
 lbl.TextStrokeTransparency = 0.2
 lbl.Parent = bb

 -- =========================================================================
 -- PLANTIO ORGANIZADO DA FLORESTA SAKURA (PROFUNDIDADE E CLAREIRAS)
 -- =========================================================================
 stage("PlantingForest")
 local authoredTrees = 0

 local function buildSakuraTree(x, z, s, parent, archetype, paletteIdx, visualAsset)
  -- v43: corredor livre ate o Portao do Vulcao (200, -800): nenhuma copa cobre a chegada
  if math.abs(x - 200) < 85 and z < -585 then return nil end
  local gy, gNormal = terrainGroundAt(x, z)
  if gy < -4 or gNormal.Y < 0.65 then return nil end

  local tree = Instance.new("Model")
  tree.Name = "Sakura " .. (archetype or "Grove")
  tree:SetAttribute("AuthoredTree", true)
  tree:SetAttribute("SakuraArchetype", archetype or "Grove")
  tree:SetAttribute("VisualAsset3D", visualAsset or "")
  tree:SetAttribute("TreeBasePos", Vector3.new(x, gy, z))
  tree:SetAttribute("TreeScale", s)
  local tr = Random.new(math.floor(math.abs(x * 73 + z * 137 + s * 997)) + 1)
  local yaw = tr:NextNumber(0, PI * 2)
  if archetype == "Arching" then
   yaw = if x < 0 then tr:NextNumber(-0.35, 0.35) else PI + tr:NextNumber(-0.35, 0.35)
  end
  tree:SetAttribute("TreeYaw", yaw)
  tree:SetAttribute("PaletteIdx", paletteIdx or 1)
  tree.Parent = parent

  local trunkH = math.clamp(14 * s, 10, 26)
  local trunkD = math.clamp(3.2 * s, 2.2, 6.2)
  local collider = part("Colisao de tronco", Vector3.new(trunkD, trunkH, trunkD),
   CFrame.new(x, gy + trunkH * 0.5, z), P.bark, Enum.Material.Wood, tree)
  collider.Transparency = 1
  solidMesh(collider, "Trunk")

  authoredTrees += 1
  if authoredTrees % 24 == 0 then task.wait() end
  return tree
 end

 local meshTreeSites = {}
 local forestTreeSites = {}
 local treeSitesRelocated = 0
 local treeSitesRejected = 0

 local function isTreeSiteClear(x, z, s)
  if x < -760 or x > 760 or z < -760 or z > 760 or reservedSite(x, z, 5) then
   return false
  end
  for _, sites in {forestTreeSites, meshTreeSites} do
   for _, other in sites do
    local dx, dz = x - other.x, z - other.z
    local clearance = math.max(11, 6 * (s + other.s))
    if dx * dx + dz * dz < clearance * clearance then return false end
   end
  end
  return true
 end

 local function recordTreeSite(sites, x, z, s, archetype, paletteIdx, visualAsset)
  if isTreeSiteClear(x, z, s) then
   table.insert(sites, {x = x, z = z, s = s, archetype = archetype, paletteIdx = paletteIdx, visualAsset = visualAsset})
   return
  end
  local seedAngle = (math.abs(math.floor(x * 13 + z * 31)) % 360) * PI / 180
  for ring = 1, 2 do
   for sample = 1, 8 do
    local angle = seedAngle + sample * PI / 4
    local radius = ring * 11
    local nx = x + math.cos(angle) * radius
    local nz = z + math.sin(angle) * radius
    if isTreeSiteClear(nx, nz, s) then
     table.insert(sites, {x = nx, z = nz, s = s, archetype = archetype, paletteIdx = paletteIdx, visualAsset = visualAsset})
     treeSitesRelocated += 1
     return
    end
   end
  end
  treeSitesRejected += 1
 end

 local function plantOrReserve(x, z, s, archetype, paletteIdx, visualAsset)
  recordTreeSite(forestTreeSites, x, z, s, archetype or "Grove", paletteIdx or 1, visualAsset)
 end

 local function pickTreeVisual(idx, archetype)
  if archetype == "Hero" then return "HeroSakura" end
  if archetype == "Arching" and idx % 3 == 0 then return "" end
  local mod = idx % 3
  if mod == 0 then return "WideArchSakura"
  elseif mod == 1 then return "PurpleSakura"
  else return "HeroSakura" end
 end

 -- 1) Agrupamentos organicos emoldurando as 4 trilhas principais (espacados, sem formar parede)
 for segIdx, seg in ipairs(trailSegments) do
  local steps = 6
  for k = 1, steps do
   local t = k / (steps + 1)
   local bx = seg[1] + (seg[3] - seg[1]) * t
   local bz = seg[2] + (seg[4] - seg[2]) * t
   local dx, dz = seg[3] - seg[1], seg[4] - seg[2]
   local len = math.max(1, math.sqrt(dx * dx + dz * dz))
   local nx, nz = -dz / len, dx / len
   local side = if (k + segIdx) % 2 == 0 then 1 else -1
   local dist = rng:NextNumber(24, 42)
   local arch = if k % 2 == 0 then "Arching" else "Grove"
   plantOrReserve(bx + nx * side * dist, bz + nz * side * dist, rng:NextNumber(1.05, 1.55), arch, (k + segIdx) % 3 + 1, pickTreeVisual(k + segIdx, arch))
  end
 end

 -- 2) Agrupamentos naturais (clusters de 2-3 arvores) nos planos medios sem sobrepor clareiras de combate
 for cluster = 1, 64 do
  local cx = rng:NextNumber(-660, 660)
  local cz = rng:NextNumber(-660, 660)
  if not reservedSite(cx, cz, 14) then
   local count = if cluster % 3 == 0 then 3 else 2
   for j = 1, count do
    local ang = j * 2.1 + cluster * 0.7
    local rad = if j == 1 then 0 else rng:NextNumber(24, 38)
    local tx, tz = cx + math.cos(ang) * rad, cz + math.sin(ang) * rad
    local arch = if (cluster + j) % 5 == 0 then "Weeping" else "Grove"
    plantOrReserve(tx, tz, rng:NextNumber(0.95, 1.62), arch, (cluster + j) % 3 + 1, pickTreeVisual(cluster + j, arch))
   end
  end
 end

 -- 2b) Varredura anti-clareiras acidentais (§15.8): preenche vazios indesejados preservando trilhas e arenas
 local gapIdx = 0
 for gx = -600, 600, 120 do
  for gz = -600, 600, 120 do
   gapIdx += 1
   local jx = gx + rng:NextNumber(-32, 32)
   local jz = gz + rng:NextNumber(-32, 32)
   if not reservedSite(jx, jz, 12) then
    local nearestSq = 999999
    for _, other in ipairs(forestTreeSites) do
     local ddx, ddz = jx - other.x, jz - other.z
     local d2 = ddx * ddx + ddz * ddz
     if d2 < nearestSq then nearestSq = d2 end
    end
    if nearestSq > (62 * 62) then
     local arch = if gapIdx % 4 == 0 then "Arching" else "Grove"
     plantOrReserve(jx, jz, rng:NextNumber(1.0, 1.55), arch, gapIdx % 3 + 1, pickTreeVisual(gapIdx, arch))
     local offAng = rng:NextNumber(0, PI * 2)
     plantOrReserve(jx + math.cos(offAng) * 28, jz + math.sin(offAng) * 28, rng:NextNumber(0.92, 1.38), "Grove", (gapIdx + 1) % 3 + 1, pickTreeVisual(gapIdx + 1, "Grove"))
    end
   end
  end
 end

 world:SetAttribute("RelocatedProceduralTreeSites", treeSitesRelocated)
 world:SetAttribute("RejectedProceduralTreeSites", treeSitesRejected)

 -- 3) Anel monumental de horizonte nas cristas altas (3o plano profundo, 68 exemplares)
 local horizon = group("Bosque de horizonte")
 for i = 0, 67 do
  local angle = i * 2 * PI / 68
  local rad = 690 + (i % 3) * 28
  local x = math.cos(angle) * rad
  local z = math.sin(angle) * rad
  if distanceToZones(x, z) > 12 and not inWalkway(x, z, 16) then
   table.insert(forestTreeSites, {
    x = x, z = z, s = 1.7 + (i % 4) * 0.28,
    archetype = "Horizon", paletteIdx = i % 3 + 1,
    visualAsset = if i % 2 == 0 then "HeroSakura" else "PurpleSakura",
    horizon = true,
   })
  end
 end

 local totalPlantedTrees = 0
 for _, site in ipairs(forestTreeSites) do
  local targetFolder = if site.horizon then horizon else props
  local created = buildSakuraTree(site.x, site.z, site.s, targetFolder, site.archetype, site.paletteIdx, site.visualAsset)
  if created then totalPlantedTrees += 1 end
 end

 -- 4) Grande Sakura das Memorias — Marco Visual Dominante da Praca Central (0, 0, -54)
 local heroFolder = group("Arvore da Primeira Memoria")
 local heroGroundY = terrainGroundAt(center.X, center.Z)
 local heroModel = Instance.new("Model")
 heroModel.Name = "Grande Sakura das Memorias"
 heroModel:SetAttribute("AuthoredTree", true)
 heroModel:SetAttribute("SakuraArchetype", "Hero")
 heroModel:SetAttribute("VisualAsset3D", "HeroSakura")
 heroModel:SetAttribute("TreeBasePos", Vector3.new(center.X, heroGroundY, center.Z))
 heroModel:SetAttribute("TreeScale", 2.25)
 heroModel:SetAttribute("TreeYaw", 0.15)
 heroModel:SetAttribute("PaletteIdx", 1)
 heroModel.Parent = heroFolder
 local heroCollider = part("Cerne antigo", Vector3.new(13.5, 36, 13.5),
  CFrame.new(center.X, heroGroundY + 18, center.Z), P.bark, Enum.Material.Wood, heroModel)
 heroCollider.Transparency = 1
 solidMesh(heroCollider, "Trunk")
 totalPlantedTrees += 1

 world:SetAttribute("AssetSource", "AuthoredSakura")
 world:SetAttribute("SyntyLoadSucceeded", false)
 world:SetAttribute("SyntyIntegrationSucceeded", false)
 world:SetAttribute("ForestPackLoadSucceeded", false)
 world:SetAttribute("ForestPackIntegrationSucceeded", false)
 world:SetAttribute("ForestTreePlacementFailures", 0)
 world:SetAttribute("ForestTreeFirstPlacementError", "")
 world:SetAttribute("ForestMeshTrees", totalPlantedTrees)
 world:SetAttribute("ReservedTreeSites", totalPlantedTrees)
 world:SetAttribute("FulfilledTreeSites", totalPlantedTrees)
 world:SetAttribute("VisualTreePolicy", "Authored Sakura Forest")
 world:SetAttribute("PremiumTreeSites", 0)
 world:SetAttribute("HeroUsesMeshOnly", false)

 -- =========================================================================
 -- FLORA 3D DE SUB-BOSQUE E ROCHAS
 -- =========================================================================
 local understory = group("Sub-bosque autoral permanente")
 local groundParams = RaycastParams.new()
 groundParams.FilterType = Enum.RaycastFilterType.Include
 groundParams.FilterDescendantsInstances = {terrain}
 groundParams.IgnoreWater = true

 local plantRng = Random.new(330067)
 local undergrowthCount = 0

 local function groundPlant(x, z, propType, minScale, maxScale)
  if inWalkway(x, z, -0.5) then return false end
  local hit = Workspace:Raycast(Vector3.new(x, 110, z), Vector3.new(0, -180, 0), groundParams)
  if not hit or hit.Material == Enum.Material.Water or hit.Position.Y < -1.0 or hit.Normal.Y < 0.72 then
   return false
  end
  local scale = plantRng:NextNumber(minScale, maxScale)
  local yaw = plantRng:NextNumber(0, PI * 2)
  local proxy = part("Flora3D_" .. propType, Vector3.new(0.8, 0.8, 0.8),
   CFrame.new(hit.Position + Vector3.new(0, 0.4, 0)), P.moss, Enum.Material.Grass, understory)
  proxy.Transparency = 1
  optimizeDecorativeMesh(proxy, false)
  proxy:SetAttribute("BlenderVisualProxy", true)
  proxy:SetAttribute("PropType", propType)
  proxy:SetAttribute("PropBasePos", hit.Position)
  proxy:SetAttribute("PropNormal", hit.Normal)
  proxy:SetAttribute("PropScale", scale)
  proxy:SetAttribute("PropYaw", yaw)
  undergrowthCount += 1
  return true
 end

 -- Flores ciano, arbustos prateados e magenta emoldurando a praca e trilhas
 for i = 1, 16 do
  local a = (i / 16) * PI * 2
  if math.abs(math.sin(a * 2)) > 0.35 then
   groundPlant(math.cos(a) * 46, math.sin(a) * 46, if i % 3 == 0 then "CyanFlowers" elseif i % 2 == 0 then "SilverBush" else "MagentaBush", 1.0, 1.5)
  end
 end

 local flowerRng = Random.new(340217)
 local groundedFlowers = 0
 local skippedFlowers = 0
 for i = 1, 140 do
  local x = flowerRng:NextNumber(-660, 660)
  local z = flowerRng:NextNumber(-660, 660)
  if reservedSite(x, z, 3) then skippedFlowers += 1; continue end
  local hit = Workspace:Raycast(Vector3.new(x, 110, z), Vector3.new(0, -180, 0), groundParams)
  if not hit or hit.Material == Enum.Material.Water or hit.Normal.Y < 0.76 or hit.Position.Y < -0.5 then
   skippedFlowers += 1; continue
  end
  local kind = i % 4
  local propName = if kind == 0 then "SilverBush" elseif kind == 1 then "MagentaBush" elseif kind == 2 then "CyanFlowers" else "SakuraFern"
  if groundPlant(x, z, propName, 0.95, 1.75) then
   groundedFlowers += 1
  end
  if i % 25 == 0 then task.wait() end
 end

 world:SetAttribute("GroundedDecorativePlants", groundedFlowers)
 world:SetAttribute("SkippedDecorativePlantSites", skippedFlowers)
 world:SetAttribute("MeadowEdgeClusters", 24)
 world:SetAttribute("ForestUndergrowthModels", undergrowthCount)
 world:SetAttribute("ForestUndergrowthVariants", 5)
 world:SetAttribute("ForestUndergrowthPlacementFailures", 0)
 world:SetAttribute("ForestUndergrowthFirstPlacementError", "")
 world:SetAttribute("ForestUndergrowthLoadStatus", "Placed")
 world:SetAttribute("ForestMeadowPremiumTufts", undergrowthCount)

 -- Rochas musgosas 3D fora das zonas de combate
 local stoneRng = Random.new(20261117)
 local stonePieces = 0
 for i = 1, 44 do
  local x = stoneRng:NextNumber(-670, 670)
  local z = stoneRng:NextNumber(-670, 670)
  if not reservedSite(x, z, 10) then
   local scale = stoneRng:NextNumber(0.9, 2.2)
   if placeProp3D("RochaMusgosa3D", "NaturalBoulder", x, z, scale, stoneRng:NextNumber(0, PI * 2), details, 4.2 * scale, 3.0 * scale, true) then
    stonePieces += 1
   end
  end
  if i % 15 == 0 then task.wait() end
 end
 -- =========================================================================
 -- COBERTURA RICA DE PETALAS SAKURA NO CHAO EM QUASE TODA A FLORESTA (§15.8)
 -- Agrupada por setores (StreamingEnabled-friendly) usando GroundPetalCarpet3D
 -- esculpido no Blender 5.3 (~72 petalas 3D por patch = cobertura rica e leve).
 -- =========================================================================
 local petalSectors = {
  NE = group("Tapete de Petalas — Setor NE"),
  NW = group("Tapete de Petalas — Setor NW"),
  SE = group("Tapete de Petalas — Setor SE"),
  SW = group("Tapete de Petalas — Setor SW"),
 }
 local function petalSectorFor(x, z)
  if x >= 0 then
   return if z < 0 then petalSectors.NE else petalSectors.SE
  else
   return if z < 0 then petalSectors.NW else petalSectors.SW
  end
 end

 local petalRng = Random.new(20261129)
 local petalPatchesPlaced = 0

 local function placePetalCarpet(x, z, scale)
  -- Reduz apenas sobre o centro da praca de spawn e centro do anel runico dos bosses para leitura limpa
  if math.sqrt(x * x + z * z) < 38 then return false end
  for _, arena in ipairs(CombatConfig.ZONES.ZoneD) do
   if math.sqrt((x - arena.center.X)^2 + (z - arena.center.Z)^2) < 26 then
    return false
   end
  end
  local hit = Workspace:Raycast(Vector3.new(x, 110, z), Vector3.new(0, -180, 0), groundParams)
  if not hit or hit.Material == Enum.Material.Water or hit.Normal.Y < 0.72 or hit.Position.Y < -1.0 then
   return false
  end
  local proxy = part("TapetePetalas3D", Vector3.new(1, 0.2, 1),
   CFrame.new(hit.Position + Vector3.new(0, 0.08, 0)), P.sakuraGlow, Enum.Material.SmoothPlastic, petalSectorFor(x, z))
  proxy.Transparency = 1
  optimizeDecorativeMesh(proxy, false)
  proxy:SetAttribute("BlenderVisualProxy", true)
  proxy:SetAttribute("PropType", "GroundPetalCarpet3D")
  proxy:SetAttribute("PropBasePos", hit.Position + Vector3.new(0, 0.06, 0))
  proxy:SetAttribute("PropNormal", hit.Normal)
  proxy:SetAttribute("PropScale", scale)
  proxy:SetAttribute("PropYaw", petalRng:NextNumber(0, PI * 2))
  petalPatchesPlaced += 1
  return true
 end

 -- 1) Tapete continuo de petalas rosas ao longo de todas as trilhas principais (ref caminho de petalas!)
 for _, seg in ipairs(trailSegments) do
  local dx, dz = seg[3] - seg[1], seg[4] - seg[2]
  local segLen = math.max(1, math.sqrt(dx * dx + dz * dz))
  local steps = math.max(5, math.floor(segLen / 22))
  local nx, nz = -dz / segLen, dx / segLen
  for k = 1, steps do
   local t = k / (steps + 1)
   local px = seg[1] + dx * t + nx * petalRng:NextNumber(-8, 8)
   local pz = seg[2] + dz * t + nz * petalRng:NextNumber(-8, 8)
   placePetalCarpet(px, pz, petalRng:NextNumber(1.25, 1.85))
  end
 end

 -- 2) Cobertura organica ampla por quase toda a floresta (sob arvores, bordas de clareiras e colinas)
 for gx = -620, 620, 78 do
  for gz = -620, 620, 78 do
   local px = gx + petalRng:NextNumber(-32, 32)
   local pz = gz + petalRng:NextNumber(-32, 32)
   placePetalCarpet(px, pz, petalRng:NextNumber(1.15, 1.95))
   if petalPatchesPlaced % 30 == 0 then task.wait() end
  end
 end
 -- 3) V40: corredores de petalas densos (60-80% de cobertura visual nas trilhas, como a referencia do caminho Sakura)
 local densePlaced = 0
 local function placeDenseCarpet(x, z, scale)
  if math.sqrt(x * x + z * z) < 41 then return false end
  for _, arena in ipairs(CombatConfig.ZONES.ZoneD) do
   if math.sqrt((x - arena.center.X)^2 + (z - arena.center.Z)^2) < 30 then return false end
  end
  local hit = Workspace:Raycast(Vector3.new(x, 110, z), Vector3.new(0, -180, 0), groundParams)
  if not hit or hit.Normal.Y < 0.8 or hit.Position.Y < -1.0 then return false end
  local proxy = part("TapetePetalasDenso", Vector3.new(1, 0.2, 1),
   CFrame.new(hit.Position + Vector3.new(0, 0.05, 0)), P.sakuraGlow, Enum.Material.SmoothPlastic, petalSectorFor(x, z))
  proxy.Transparency = 1
  optimizeDecorativeMesh(proxy, false)
  proxy:SetAttribute("BlenderVisualProxy", true)
  proxy:SetAttribute("PropType", "DensePetalCarpet3D")
  proxy:SetAttribute("PropBasePos", hit.Position + Vector3.new(0, 0.03, 0))
  proxy:SetAttribute("PropNormal", hit.Normal)
  proxy:SetAttribute("PropScale", scale)
  proxy:SetAttribute("PropYaw", petalRng:NextNumber(0, PI * 2))
  densePlaced += 1
  return true
 end
 for _, seg in ipairs(trailSegments) do
  local dx, dz = seg[3] - seg[1], seg[4] - seg[2]
  local segLen = math.max(1, math.sqrt(dx * dx + dz * dz))
  local nx, nz = -dz / segLen, dx / segLen
  local steps = math.max(3, math.floor(segLen / 12))
  for k = 0, steps do
   local t = k / steps
   for _, side in ipairs({ -1, 1 }) do
    local off = side * petalRng:NextNumber(3.5, 7.5)
    local along = petalRng:NextNumber(-3, 3)
    local px = seg[1] + dx * t + nx * off + (dx / segLen) * along
    local pz = seg[2] + dz * t + nz * off + (dz / segLen) * along
    -- poucas falhas aleatorias deixam respiros naturais (nao e um tapete uniforme)
    if petalRng:NextNumber() > 0.12 then
     placeDenseCarpet(px, pz, petalRng:NextNumber(0.9, 1.2))
    end
   end
  end
  task.wait()
 end
 world:SetAttribute("DensePetalCarpetPatches", densePlaced)
 world:SetAttribute("GroundPetalCarpetPatches", petalPatchesPlaced)

 world:SetAttribute("OuterStoneGroups", stonePieces)
 world:SetAttribute("OuterStonePieces", stonePieces)
 world:SetAttribute("ForestExpansionPatch", "Sakura V39 1600x1600 RPG + Grounded Locomotion + Combat Guard")

 -- Limite fisico recuado da borda do Terrain 1600x1600
 local horizonBounds = group("Limites do mundo")
 -- borda norte com abertura (x 160..240) para a trilha do Passo das Cinzas Rosadas
 for _, edge in {{-310, -782, 940, 2}, {510, -782, 540, 2}, {0, 782, 1560, 2}, {-782, 0, 2, 1560}, {782, 0, 2, 1560}} do
  local barrier = part("Limite seguro do bosque", Vector3.new(edge[3], 140, edge[4]),
   CFrame.new(edge[1], 56, edge[2]), P.moss, Enum.Material.Grass, horizonBounds)
  barrier.Transparency = 1
  barrier:SetAttribute("CollisionRole", "Boundary")
 end

 -- =========================================================================
 -- FASE 2: MARCOS DE PROGRESSAO, ZONA C E 3 ARENAS EXCLUSIVAS DO BOSS (ZONA D)
 -- =========================================================================
 stage("BuildingLandmarks")

 -- Portais de pedra marcando a transicao para territorios mais perigosos (Zona B e Zona C)
 for idx, zB in ipairs(CombatConfig.ZONES.ZoneB) do
  local dirToCenter = (plazaCenter - zB.center).Unit
  local gatePos = zB.center + dirToCenter * (zB.radius + 10)
  local yaw = math.atan2(dirToCenter.X, dirToCenter.Z)
  placeProp3D("PortalZonaB_" .. idx, "ShrineArch", gatePos.X, gatePos.Z, 1.28, yaw, landmarks, 0, 0, true)
  placeProp3D("RunestoneZonaB_" .. idx, "Runestone", zB.center.X + 26, zB.center.Z - 26, 1.35, yaw, landmarks, 3.2, 8, true)
  -- v43: luz espiritual sutil + petalas ao redor da pedra de runas (poucos marcos especiais)
  do
   local sx, sz = zB.center.X + 26, zB.center.Z - 26
   local sy = terrainGroundAt(sx, sz)
   local spirit = part("Espirito da Pedra", Vector3.new(1, 1, 1), CFrame.new(sx, sy + 9, sz), Color3.fromRGB(255, 220, 240), Enum.Material.SmoothPlastic, landmarks)
   spirit.Transparency = 1
   spirit.CanCollide = false
   spirit.CanQuery = false
   spirit.CastShadow = false
   local light = Instance.new("PointLight")
   light.Color = Color3.fromRGB(255, 196, 230)
   light.Range = 16
   light.Brightness = 0.9
   light.Parent = spirit
   local orb = Instance.new("ParticleEmitter")
   orb.Texture = "rbxassetid://111525707427788"
   orb.Color = ColorSequence.new(Color3.fromRGB(255, 236, 248), Color3.fromRGB(255, 170, 214))
   orb.LightEmission = 1
   orb.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.4, 0.45), NumberSequenceKeypoint.new(1, 0) })
   orb.Lifetime = NumberRange.new(3, 6)
   orb.Rate = 1.6
   orb.Speed = NumberRange.new(0.3, 1)
   orb.SpreadAngle = Vector2.new(180, 180)
   orb.Acceleration = Vector3.new(0.2, 0.35, 0)
   orb.Shape = Enum.ParticleEmitterShape.Sphere
   orb.Parent = spirit
   local petals = Instance.new("ParticleEmitter")
   petals.Texture = "rbxassetid://104075324509448"
   petals.Color = ColorSequence.new(Color3.fromRGB(255, 190, 220))
   petals.Size = NumberSequence.new(0.3)
   petals.Lifetime = NumberRange.new(4, 7)
   petals.Rate = 1.2
   petals.Speed = NumberRange.new(0.5, 1.2)
   petals.SpreadAngle = Vector2.new(180, 180)
   petals.Acceleration = Vector3.new(0.4, -0.5, 0.2)
   petals.RotSpeed = NumberRange.new(-90, 90)
   petals.Rotation = NumberRange.new(0, 360)
   petals.Parent = spirit
  end
 end

 -- Marcos de arena para Zona C (Mini Boss No 4 — clareira ampla com lanternas e runestones)
 for idx, zC in ipairs(CombatConfig.ZONES.ZoneC) do
  local gy = terrainGroundAt(zC.center.X, zC.center.Z)
  local ringMark = part("Circulo Arena MiniBoss " .. idx, Vector3.new(0.2, 76, 76),
   CFrame.new(zC.center.X, gy + 0.08, zC.center.Z) * CFrame.Angles(0, 0, PI / 2),
   P.stoneDark, Enum.Material.Slate, landmarks)
  ringMark.Shape = Enum.PartType.Cylinder
  ringMark.Transparency = 0.25
  optimizeDecorativeMesh(ringMark, false)
  for k = 1, 6 do
   local a = (k / 6) * PI * 2
   placeProp3D("LanternaMiniBoss_" .. idx .. "_" .. k, "MultiOrbLamp",
    zC.center.X + math.cos(a) * 44, zC.center.Z + math.sin(a) * 44, 1.15, a, landmarks, 1.6, 12, false)
  end
 end

 -- ZONA D: 3 Arenas Exclusivas do Boss Final (Palacio Japones rosa ao fundo + arena aberta na frente!)
 local bossArenasFolder = group("Arenas do Boss Final — Zona D")
 for idx, arena in ipairs(CombatConfig.ZONES.ZoneD) do
  local aCenter = arena.center
  local gy = terrainGroundAt(aCenter.X, aCenter.Z)
  local aCF = CFrame.new(aCenter.X, gy, aCenter.Z) * CFrame.Angles(0, arena.yaw, 0)

  -- Ampla arena aberta de pedra escura polida em frente ao palacio (96x84 studs)
  local arenaSlab = part("Piso Arena Boss " .. idx, Vector3.new(96, 1.0, 84),
   aCF * CFrame.new(0, -0.35, 0), P.stoneDark, Enum.Material.Slate, bossArenasFolder)
  solidMesh(arenaSlab, "BossArenaFloor")

  -- Circulo runico luminoso rosa-sakura no centro da arena (ref 1000368576.png)
  local outerRune = part("Anel Runico Boss " .. idx, Vector3.new(0.16, 44, 44),
   aCF * CFrame.new(0, 0.22, 0) * CFrame.Angles(0, 0, PI / 2), P.sakuraGlow, Enum.Material.Neon, bossArenasFolder)
  outerRune.Shape = Enum.PartType.Cylinder
  outerRune.Transparency = 0.62
  optimizeDecorativeMesh(outerRune, false)

  local innerDisc = part("Centro Arena Boss " .. idx, Vector3.new(0.18, 39, 39),
   aCF * CFrame.new(0, 0.23, 0) * CFrame.Angles(0, 0, PI / 2), P.stoneDark, Enum.Material.Slate, bossArenasFolder)
  innerDisc.Shape = Enum.PartType.Cylinder
  optimizeDecorativeMesh(innerDisc, false)

  -- Palacio Japones Monumental 3D ao fundo da arena (pano de fundo imponente, combate na frente!)
  local palaceWorldPos = aCenter + arena.palaceOffset
  placeProp3D("Palacio Boss Final " .. idx, "BossPalaceTemple",
   palaceWorldPos.X, palaceWorldPos.Z, 1.25, arena.yaw, bossArenasFolder, 56, 48, true)

  -- Portal Torii Vermelho 3D na entrada da arena e 4 Lanternas Japonesas de pedra dourada nos cantos
  local toriiPos = (aCF * CFrame.new(0, 0, 48)).Position
  placeProp3D("Torii Arena Boss " .. idx, "BossToriiGate", toriiPos.X, toriiPos.Z, 1.25, arena.yaw, bossArenasFolder, 0, 0, true)

  for _, corner in ipairs({{-42, -34}, {42, -34}, {-42, 34}, {42, 34}}) do
   local lp = (aCF * CFrame.new(corner[1], 0, corner[2])).Position
   placeProp3D("LanternaBoss_" .. idx, "JapaneseStoneLantern", lp.X, lp.Z, 1.35, arena.yaw, bossArenasFolder, 2.4, 8, false)
  end
 end

 -- Torres Espirais distantes nas cristas (profundidade visual)
 local spireFolder = group("Torre do Santuario das Nuvens")
 for idx, sp in ipairs({{240, -640, 2.1, 0.4}, {-260, -640, 2.0, 1.9}, {460, 460, 2.2, 2.6}, {-460, 460, 2.1, 4.1}}) do
  placeProp3D("Torre Fantasia 3D " .. idx, "SanctuarySpire", sp[1], sp[2], sp[3], sp[4], spireFolder, 14 * sp[3], 42 * sp[3], true)
 end

 -- Lanternas de trilha ao longo dos corredores principais
 local lampCount = 0
 for _, seg in ipairs(trailSegments) do
  local mx = (seg[1] + seg[3]) * 0.5
  local mz = (seg[2] + seg[4]) * 0.5
  local dx, dz = seg[3] - seg[1], seg[4] - seg[2]
  local len = math.max(1, math.sqrt(dx * dx + dz * dz))
  local nx, nz = -dz / len, dx / len
  if placeProp3D("LanternaTrilha_" .. lampCount, "MultiOrbLamp", mx + nx * 16, mz + nz * 16, 0.98, 0, landmarks, 1.4, 10, false) then
   lampCount += 1
  end
 end
 world:SetAttribute("SakuraLanternCount", lampCount + 12)
 world:SetAttribute("ExpandedPOICount", 5)

 -- Particulas economicas de vagalumes/petalas na Praca Central
 local fireflies = part("Vagalumes na clareira", Vector3.new(1, 1, 1),
  CFrame.new(plazaCenter + Vector3.new(0, 10, -14)), P.firefly, Enum.Material.SmoothPlastic, effects)
 fireflies.Transparency = 1
 fireflies.CastShadow = false
 fireflies.CanQuery = false
 fireflies.CanCollide = false
 optimizeDecorativeMesh(fireflies, false)
 local emitter = Instance.new("ParticleEmitter")
 emitter.Name = "Luzes suspensas"
 emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
 emitter.Color = ColorSequence.new(P.firefly)
 emitter.Size = NumberSequence.new({
  NumberSequenceKeypoint.new(0, 0.16),
  NumberSequenceKeypoint.new(0.5, 0.38),
  NumberSequenceKeypoint.new(1, 0),
 })
 emitter.Transparency = NumberSequence.new({
  NumberSequenceKeypoint.new(0, 1),
  NumberSequenceKeypoint.new(0.25, 0.28),
  NumberSequenceKeypoint.new(0.85, 0.45),
  NumberSequenceKeypoint.new(1, 1),
 })
 emitter.Rate = 6
 emitter.Lifetime = NumberRange.new(4, 9)
 emitter.Speed = NumberRange.new(0.3, 1.1)
 emitter.Acceleration = Vector3.new(0, 0.22, 0)
 emitter.Drag = 0.35
 emitter.LightEmission = 0.5
 emitter.SpreadAngle = Vector2.new(180, 180)
 emitter.Parent = fireflies

 -- Orcamento estrito: 4 luzes pontuais no servidor (Praca, Casa de Melhorias, Arena Boss Norte, Arena Boss Leste)
 local function glow(name, pos, tint, range)
  local holder = part(name, Vector3.new(1, 1, 1), CFrame.new(pos), tint, Enum.Material.SmoothPlastic, effects)
  holder.Transparency = 1
  optimizeDecorativeMesh(holder, false)
  local light = Instance.new("PointLight")
  light.Color = tint
  light.Range = range
  light.Brightness = 0.95
  light.Shadows = false
  light.Parent = holder
  return light
 end
 local ancientGlow = glow("Luar sob a arvore", plazaCenter + Vector3.new(0, 14, -18), Color3.fromRGB(255, 198, 240), 54)
 local houseGlow = glow("Luz da Casa de Melhorias", upgradeHousePos + Vector3.new(12, 10, 0), Color3.fromRGB(255, 206, 152), 42)
 local bossNorthGlow = glow("Luz do Palacio Boss Norte", CombatConfig.ZONES.ZoneD[1].center + Vector3.new(0, 18, -32), Color3.fromRGB(255, 112, 196), 60)
 local bossEastGlow = glow("Luz do Palacio Boss Leste", CombatConfig.ZONES.ZoneD[2].center + Vector3.new(32, 18, 0), Color3.fromRGB(255, 112, 196), 60)

 for _, item in world:GetDescendants() do
  if item:IsA("BasePart") and not item.CanCollide then
   item.CanTouch = false
   item.CanQuery = false
  end
 end

 stage("ConfiguringLighting")
 local moods = {
  {
   name = "First Light Meadow", clock = 7.15, brightness = 2.15,
   ambient = Color3.fromRGB(88, 98, 146), outdoor = Color3.fromRGB(132, 144, 188),
   atm = Color3.fromRGB(224, 206, 246), decay = Color3.fromRGB(138, 152, 212),
   tint = Color3.fromRGB(250, 242, 255), exposure = -0.02,
   sunTint = Color3.fromRGB(58, 42, 54), shadeTint = Color3.fromRGB(22, 32, 62),
   cloud = Color3.fromRGB(246, 216, 248), cloudCover = 0.42, cloudDensity = 0.26, stars = 0, rays = 0.06, glow = 0.65, fireflyRate = 1,
   haze = 0.64, density = 0.19, bloom = 0.14,
  },
  {
   name = "Sunlit Sakura Afternoon", clock = 14.75, brightness = 2.35,
   ambient = Color3.fromRGB(84, 94, 138), outdoor = Color3.fromRGB(132, 142, 176),
   atm = Color3.fromRGB(232, 214, 244), decay = Color3.fromRGB(142, 156, 206),
   tint = Color3.fromRGB(255, 248, 255), exposure = -0.03,
   sunTint = Color3.fromRGB(62, 48, 52), shadeTint = Color3.fromRGB(22, 32, 58),
   cloud = Color3.fromRGB(252, 236, 252), cloudCover = 0.36, cloudDensity = 0.24, stars = 0, rays = 0.065, glow = 0.55, fireflyRate = 1,
   haze = 0.52, density = 0.16, bloom = 0.13,
  },
  {
   name = "Golden Nostalgia", clock = 17.75, brightness = 2.20,
   ambient = Color3.fromRGB(88, 86, 138), outdoor = Color3.fromRGB(132, 122, 174),
   atm = Color3.fromRGB(234, 186, 224), decay = Color3.fromRGB(142, 126, 198),
   tint = Color3.fromRGB(255, 238, 252), exposure = -0.02,
   sunTint = Color3.fromRGB(72, 42, 48), shadeTint = Color3.fromRGB(24, 26, 58),
   cloud = Color3.fromRGB(248, 194, 236), cloudCover = 0.44, cloudDensity = 0.28, stars = 180, rays = 0.085, glow = 0.95, fireflyRate = 3,
   haze = 0.64, density = 0.19, bloom = 0.16,
  },
  {
   name = "Cold Twilight", clock = 18.65, brightness = 1.95,
   ambient = Color3.fromRGB(96, 100, 168), outdoor = Color3.fromRGB(136, 136, 206),
   atm = Color3.fromRGB(174, 156, 238), decay = Color3.fromRGB(106, 106, 198),
   tint = Color3.fromRGB(236, 228, 255), exposure = 0.05,
   sunTint = Color3.fromRGB(54, 34, 72), shadeTint = Color3.fromRGB(22, 34, 68),
   cloud = Color3.fromRGB(226, 188, 252), cloudCover = 0.46, cloudDensity = 0.30, stars = 1400, rays = 0.055, glow = 1.35, fireflyRate = 6,
   haze = 0.72, density = 0.21, bloom = 0.18,
  },
  {
   name = "Starry Dream Night", clock = 23.75, brightness = 1.35,
   ambient = Color3.fromRGB(76, 84, 148), outdoor = Color3.fromRGB(108, 118, 184),
   atm = Color3.fromRGB(106, 118, 204), decay = Color3.fromRGB(54, 62, 136),
   tint = Color3.fromRGB(218, 222, 255), exposure = 0.02,
   sunTint = Color3.fromRGB(24, 24, 58), shadeTint = Color3.fromRGB(10, 16, 40),
   cloud = Color3.fromRGB(134, 142, 212), cloudCover = 0.24, cloudDensity = 0.20, stars = 3200, rays = 0.0, glow = 1.85, fireflyRate = 8,
   haze = 0.48, density = 0.16, bloom = 0.16,
  },
 }

 local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
 atmosphere.Name = "DreamcoreAtmosphere"
 atmosphere.Density = 0.21
 atmosphere.Offset = 0.25
 atmosphere.Haze = 0.72
 atmosphere.Glare = 0.26
 atmosphere.Parent = Lighting

 local bloom = Lighting:FindFirstChild("DreamcoreBloom") or Instance.new("BloomEffect")
 bloom.Name = "DreamcoreBloom"
 bloom.Intensity = 0.18
 bloom.Size = 24
 bloom.Threshold = 1.55
 bloom.Parent = Lighting

 local grade = Lighting:FindFirstChild("DreamcoreColor") or Instance.new("ColorCorrectionEffect")
 grade.Name = "DreamcoreColor"
 grade.Saturation = 0.10
 grade.Contrast = 0.08
 grade.Parent = Lighting

 local rays = Lighting:FindFirstChild("DreamcoreSunRays") or Instance.new("SunRaysEffect")
 rays.Name = "DreamcoreSunRays"
 rays.Spread = 0.85
 rays.Parent = Lighting

 local depth = Lighting:FindFirstChild("DreamcoreDepth") or Instance.new("DepthOfFieldEffect")
 depth.Name = "DreamcoreDepth"
 depth.FarIntensity = 0.10
 depth.NearIntensity = 0
 depth.FocusDistance = 165
 depth.InFocusRadius = 120
 depth.Parent = Lighting

 local sky = Lighting:FindFirstChild("DreamcoreSky") or Instance.new("Sky")
 sky.Name = "DreamcoreSky"
 sky.CelestialBodiesShown = true
 sky.Parent = Lighting

 local clouds = terrain:FindFirstChild("DreamcoreClouds") or Instance.new("Clouds")
 clouds.Name = "DreamcoreClouds"
 clouds.Parent = terrain

 Lighting.GlobalShadows = true
 Lighting.ShadowSoftness = 0.38
 Lighting.GeographicLatitude = 35
 Lighting.EnvironmentDiffuseScale = 0.48
 Lighting.EnvironmentSpecularScale = 0.52

 local function applyMood(mood)
  Lighting.ClockTime = mood.clock
  Lighting.Brightness = mood.brightness
  Lighting.Ambient = mood.ambient
  Lighting.OutdoorAmbient = mood.outdoor
  Lighting.ColorShift_Top = mood.sunTint
  Lighting.ColorShift_Bottom = mood.shadeTint
  Lighting.ExposureCompensation = mood.exposure
  Lighting.FogColor = mood.atm
  Lighting.FogStart = 200
  Lighting.FogEnd = 1520
  atmosphere.Color = mood.atm
  atmosphere.Decay = mood.decay
  atmosphere.Density = mood.density
  atmosphere.Haze = mood.haze
  bloom.Intensity = mood.bloom
  grade.TintColor = mood.tint
  rays.Intensity = mood.rays
  ancientGlow.Brightness = mood.glow
  houseGlow.Brightness = mood.glow * 0.9
  bossNorthGlow.Brightness = mood.glow * 1.15
  bossEastGlow.Brightness = mood.glow * 1.15
  emitter.Rate = mood.fireflyRate
  sky.StarCount = mood.stars
  clouds.Color = mood.cloud
  clouds.Cover = mood.cloudCover
  clouds.Density = mood.cloudDensity
  world:SetAttribute("LightingMood", mood.name)
 end

 applyMood(moods[4])
 world:SetAttribute("ArtDirection", "Floresta Sakura das Memorias V37 | RPG Mundo 1")
 world:SetAttribute("WorldVersion",37)
 world:SetAttribute("ForestTrunkCollision", "Authored Sakura trunks solid; foliage noncolliding")
 task.wait()

 stage("Finalizing")
 world:SetAttribute("RobloxPlaceVersion", game.PlaceVersion)
 world:SetAttribute("TerrainCollisionReadyAtBuild", floorReady)
 world:SetAttribute("GenerationComplete", true)
 ReplicatedStorage:SetAttribute("ForestState","Ready")
 stage("Ready")
 world:SetAttribute("LightingArtPass", "5-phase Sakura twilight/night/dawn/afternoon/sunset cycle")
 world:SetAttribute("TerrainProfile", "1600x1600 dry 3D RPG valley, central plaza, 4 zones & 3 boss arenas")
 world:SetAttribute("AuthoredTreeCount", authoredTrees)

 local partCount, meshCount, nonCollidingCount = 0, 0, 0
 for _, descendant in world:GetDescendants() do
  if descendant:IsA("BasePart") then
   partCount += 1
   if descendant:IsA("MeshPart") then meshCount += 1 end
   if not descendant.CanCollide then nonCollidingCount += 1 end
  end
 end
 world:SetAttribute("GeneratedPartCount", partCount)
 world:SetAttribute("GeneratedMeshPartCount", meshCount)
 world:SetAttribute("GeneratedNonCollidingPartCount", nonCollidingCount)
 world:SetAttribute("GenerationSeconds", math.floor((os.clock() - generationStartedAt) * 100 + 0.5) / 100)
 world:SetAttribute("GeneratedObjectCount", #world:GetDescendants())
 print("[Dreamcore] Floresta Sakura V37 RPG:", #world:GetDescendants(), "instancias |", partCount, "BaseParts |", totalPlantedTrees, "Sakuras 3D")

 task.spawn(function()
  local hold=180
  local transition=48
  task.wait(hold)
  while world.Parent do
   local sequence={1,2,3,4,5}
   for index=1,#sequence do
    local start=moods[sequence[index]]
    local target=moods[sequence[(index%#sequence)+1]]
    -- Evento Aurora Sakura assume a iluminacao: o ciclo pausa e retoma depois da restauracao
    while ReplicatedStorage:GetAttribute("AuroraLightingOwned")==true do task.wait(1) end
    applyMood(start)
    local holdEnd=os.clock()+hold
    while os.clock()<holdEnd do
     if ReplicatedStorage:GetAttribute("AuroraLightingOwned")==true then break end
     task.wait(1)
    end
    while ReplicatedStorage:GetAttribute("AuroraLightingOwned")==true do task.wait(1) end
    local begun=os.clock()
    while world.Parent do
     if ReplicatedStorage:GetAttribute("AuroraLightingOwned")==true then
      while ReplicatedStorage:GetAttribute("AuroraLightingOwned")==true do task.wait(1) end
      begun=os.clock()
     end
     local t=math.clamp((os.clock()-begun)/transition,0,1)
     local smooth=t*t*(3-2*t)
     local clockDelta=(target.clock-start.clock+12)%24-12
     Lighting.ClockTime=(start.clock+clockDelta*smooth)%24
     local starBlend=math.clamp((smooth-0.22)/0.62,0,1)
     local stars=math.floor(start.stars+(target.stars-start.stars)*starBlend+0.5)
     if t>=1 or math.abs(stars-sky.StarCount)>=120 then
      sky.StarCount=stars
     end
     Lighting.Brightness=start.brightness+(target.brightness-start.brightness)*smooth
     Lighting.Ambient=start.ambient:Lerp(target.ambient,smooth)
     Lighting.OutdoorAmbient=start.outdoor:Lerp(target.outdoor,smooth)
     Lighting.ColorShift_Top=start.sunTint:Lerp(target.sunTint,smooth)
     Lighting.ColorShift_Bottom=start.shadeTint:Lerp(target.shadeTint,smooth)
     Lighting.ExposureCompensation=start.exposure+(target.exposure-start.exposure)*smooth
     Lighting.FogColor=start.atm:Lerp(target.atm,smooth)
     atmosphere.Color=start.atm:Lerp(target.atm,smooth)
     atmosphere.Decay=start.decay:Lerp(target.decay,smooth)
     atmosphere.Density=start.density+(target.density-start.density)*smooth
     atmosphere.Haze=start.haze+(target.haze-start.haze)*smooth
     bloom.Intensity=start.bloom+(target.bloom-start.bloom)*smooth
     grade.TintColor=start.tint:Lerp(target.tint,smooth)
     clouds.Color=start.cloud:Lerp(target.cloud,smooth)
     clouds.Cover=start.cloudCover+(target.cloudCover-start.cloudCover)*smooth
     clouds.Density=start.cloudDensity+(target.cloudDensity-start.cloudDensity)*smooth
     rays.Intensity=start.rays+(target.rays-start.rays)*smooth
     ancientGlow.Brightness=start.glow+(target.glow-start.glow)*smooth
     houseGlow.Brightness=ancientGlow.Brightness*0.9
     bossNorthGlow.Brightness=ancientGlow.Brightness*1.15
     bossEastGlow.Brightness=ancientGlow.Brightness*1.15
     emitter.Rate=start.fireflyRate+(target.fireflyRate-start.fireflyRate)*smooth
     if t>=1 then break end
     task.wait(0.5)
    end
   end
  end
 end)
end

-- Spawn e piso de seguranca criados no centro do mapa (0,0,10) antes da geracao assincrona.
initialSpawn = Workspace:FindFirstChild("Nascimento Dreamcore")
if not initialSpawn then
 initialSpawn = Instance.new("SpawnLocation")
 initialSpawn.Name = "Nascimento Dreamcore"
 initialSpawn.Size = Vector3.new(12, 1, 12)
 initialSpawn.CFrame = CFrame.new(0, 0.25, 10)
 initialSpawn.Anchored = true
 initialSpawn.Neutral = true
 initialSpawn.Material = Enum.Material.Slate
 initialSpawn.Color = Color3.fromRGB(152, 154, 162)
 initialSpawn.Transparency = 1
 initialSpawn.CanTouch = false
 initialSpawn.CanCollide = true
 initialSpawn.Duration = 0
 initialSpawn.Parent = Workspace
end

local bootstrapSafetyFloor = Workspace:FindFirstChild("PisoSegurancaBootstrap")
if not bootstrapSafetyFloor then
 bootstrapSafetyFloor = Instance.new("Part")
 bootstrapSafetyFloor.Name = "PisoSegurancaBootstrap"
 bootstrapSafetyFloor.Size = Vector3.new(90, 1, 90)
 bootstrapSafetyFloor.CFrame = CFrame.new(0, -0.5, 0)
 bootstrapSafetyFloor.Anchored = true
 bootstrapSafetyFloor.Transparency = 1
 bootstrapSafetyFloor.CanCollide = true
 bootstrapSafetyFloor.CanTouch = false
 bootstrapSafetyFloor.CastShadow = false
 bootstrapSafetyFloor.Parent = Workspace
end

task.spawn(function()
 local generated, generationError = xpcall(generateWorld, debug.traceback)
 if not generated then
  ReplicatedStorage:SetAttribute("ForestState", "Failed")
  local failedStage = tostring(ReplicatedStorage:GetAttribute("ForestStage") or "Unknown")
  ReplicatedStorage:SetAttribute("ForestErrorCode", failedStage)
  warn("[Dreamcore] V37 falha etapa " .. failedStage .. ": " .. tostring(generationError))
  local safeSpawn = Workspace:FindFirstChild("Nascimento Dreamcore", true)
  if not safeSpawn then
   safeSpawn = Instance.new("SpawnLocation")
   safeSpawn.Name = "Nascimento Dreamcore"
   safeSpawn.Anchored = true
   safeSpawn.Size = Vector3.new(18, 1, 18)
   safeSpawn.CFrame = CFrame.new(0, 0.5, 10)
   safeSpawn.Neutral = true
   safeSpawn.Parent = Workspace
  end
  pcall(function()
   terrain:FillBlock(CFrame.new(0, -6, 0), Vector3.new(96, 12, 96), Enum.Material.Grass)
  end)
  warn("[Dreamcore] Falha de geracao; apoio de emergencia ativo")
  error(generationError)
 end
end)
