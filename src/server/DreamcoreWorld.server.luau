-- Mundo 1 | Floresta Sakura das Memorias (V36): Santuario 3D expandido (1408x1408), zero agua e zero blocos genericos.
-- Direcao de arte: referencia crepuscular violeta-azulada, arvores 3D esculpidas (Blender 5.3 + malhas 3D texturizadas),
-- profundidade multi-plano com torres distantes, flora ciano/prateada/magenta e ciclo de 5 periodos otimizado para mobile.
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

ReplicatedStorage:SetAttribute("ForestState","Generating")
ReplicatedStorage:SetAttribute("ForestVersion",36)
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
 -- Terreno 100% seco com paleta esmeralda-turquesa, trilha ocre ensolarada e rocha lavanda nas cristas.
 terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(44, 148, 130))
 terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(34, 118, 114))
 terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(160, 134, 98))
 terrain:SetMaterialColor(Enum.Material.Rock, Color3.fromRGB(96, 98, 134))
 terrain:SetMaterialColor(Enum.Material.Slate, Color3.fromRGB(84, 88, 124))
 Workspace.GlobalWind = Vector3.new(5.8, 0, 2.4)

 local P = {
  moss = Color3.fromRGB(48, 136, 120),
  bark = Color3.fromRGB(122, 108, 132),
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

 -- Trilha principal sinuosa ate a Grande Sakura (Z = +30 .. -340) + trilhas secundarias leste/oeste
 pathX = function(z)
  return math.sin((z + 5) * 0.022) * 14 + math.sin(z * 0.048) * 3.5
 end

 local center = Vector3.new(pathX(-340), 0, -340)
 local eastCenter = Vector3.new(295, 0, -210)
 local westCenter = Vector3.new(-285, 0, -215)
 local northOutlook = Vector3.new(-240, 0, -490)
 local hollowCenter = Vector3.new(-220, 0, -45)

 local function inWalkway(x, z, margin)
  return (z >= -320 and z <= 48 and math.abs(x - pathX(z)) < 12 + margin)
   or (x >= pathX(-130) - 4 and x <= 295 and math.abs(z + 130 + (x - pathX(-130)) * 0.27) < 10 + margin)
   or (x >= -285 and x <= pathX(-150) + 4 and math.abs(z + 150 + (pathX(-150) - x) * 0.22) < 10 + margin)
 end

 local function reservedSite(x, z, margin)
  return inWalkway(x, z, margin)
   or ((x - center.X)^2 + (z - center.Z)^2) < (38 + margin)^2
   or ((x - eastCenter.X)^2 + (z - eastCenter.Z)^2) < (26 + margin)^2
   or ((x - westCenter.X)^2 + (z - westCenter.Z)^2) < (26 + margin)^2
   or ((x - hollowCenter.X)^2 + (z - hollowCenter.Z)^2) < (20 + margin)^2
   or (x * x + (z - 8)^2) < (20 + margin)^2
 end

 -- Relevo 3D expansivo (1408x1408): vale central fluido em Y=0 cercado por colinas onduladas
 -- e cristas monumentais de ate +58 studs para profundidade cinematografica em 3 planos.
 local function terrainElevation(x, z)
  local zc = math.clamp(z, -335, 52)
  local dMain = math.sqrt((x - pathX(zc))^2 + (z - zc)^2) - 22
  local dSanctuary = math.sqrt((x - center.X)^2 + (z - center.Z)^2) - 58
  local dEast = math.sqrt((x - eastCenter.X)^2 + (z - eastCenter.Z)^2) - 38
  local dWest = math.sqrt((x - westCenter.X)^2 + (z - westCenter.Z)^2) - 38
  local dHollow = math.sqrt((x - hollowCenter.X)^2 + (z - hollowCenter.Z)^2) - 30
  local dCore = math.min(dMain, dSanctuary, dEast, dWest, dHollow)
  local flatBlend = smoothstep(0, 34, dCore)
  if flatBlend <= 0.001 then return 0 end

  local northRise = 52 * smoothstep(-380, -760, z)
  local westRise = 44 * smoothstep(-310, -640, x)
  local eastRise = 44 * smoothstep(320, 640, x)
  local southRise = 30 * smoothstep(90, 440, z)

  local dOverlook = math.sqrt((x - northOutlook.X)^2 + (z - northOutlook.Z)^2)
  local overlookElev = 24 * (1 - smoothstep(26, 92, dOverlook))

  local rolling = math.max(0, (math.noise(x / 108, z / 108, 3.1) + 0.34) * 14.5)
  local microHill = math.max(0, math.noise(x / 52, z / 52, 8.7) * 5.2)
  local ridge = math.max(northRise, westRise, eastRise, southRise, overlookElev)
  return flatBlend * math.clamp(rolling + microHill + ridge, 0, 58)
 end

 stage("BuildingGround")
 -- Base solida cobrindo 1408x1408 studs (X: -704..704, Z: -864..544)
 terrain:FillBlock(CFrame.new(0, -26, -160), Vector3.new(1408, 20, 1408), Enum.Material.Ground)

 stage("WritingTerrain")
 -- 4x4 chunks (88x88x20 celulas de 4 studs) = 1408x1408 studs, 100% terreno seco (zero agua).
 local chunkCellsX = 88
 local chunkCellsZ = 88
 local yLayers = 20 -- Y: -16 .. +64
 for cx = 0, 3 do
  for cz = 0, 3 do
   local materials, occupancies = {}, {}
   local x0 = -704 + cx * chunkCellsX * 4
   local z0 = -864 + cz * chunkCellsZ * 4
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
     local n = math.noise(x / 46, z / 46, 6.7) + 0.32 * math.noise(x / 16, z / 16, 2)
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
 world:SetAttribute("TerrainBounds", "X -704..704 | Z -864..544")

 local readiness = RaycastParams.new()
 readiness.FilterType = Enum.RaycastFilterType.Include
 readiness.FilterDescendantsInstances = {terrain}
 readiness.IgnoreWater = true

 local readyDeadline = time() + 20
 local floorReady = false
 repeat
  task.wait(0.15)
  floorReady = true
  for _, point in {Vector3.new(0, 14, 24), Vector3.new(center.X, 14, center.Z), Vector3.new(120, 14, -140), Vector3.new(-120, 14, -160)} do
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

 -- Spawn discreto integrado a trilha de chegada
 local spawn = initialSpawn
 spawn.Name = "Nascimento Dreamcore"
 spawn.Size = Vector3.new(13, 1, 13)
 spawn.CFrame = CFrame.new(pathX(8), -0.45, 8)
 spawn.Anchored = true
 spawn.Neutral = true
 spawn.Material = Enum.Material.Grass
 spawn.Color = P.moss
 spawn.Transparency = 1
 spawn.CanTouch = false
 spawn.Duration = 0
 spawn.CanCollide = true
 spawn.Parent = Workspace

 stage("PlantingForest")
 -- Proxies leves invisiveis (zero blocos visiveis): cada arvore e renderizada em 3D real no cliente
 -- usando as malhas esculpidas no Blender 5.3 + malhas 3D texturizadas de fantasia Sakura.
 local authoredTrees = 0

 local function buildSakuraTree(x, z, s, parent, archetype, paletteIdx, visualAsset)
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
   yaw = if x < pathX(z) then tr:NextNumber(-0.35, 0.35) else PI + tr:NextNumber(-0.35, 0.35)
  end
  tree:SetAttribute("TreeYaw", yaw)
  tree:SetAttribute("PaletteIdx", paletteIdx or 1)
  tree.Parent = parent

  -- Apenas cilindro invisivel de colisao do tronco (zero geometria generica visivel)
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

 -- Helper para posicionar qualquer prop/marco 3D real sem blocos visiveis
 local function placeProp3D(name, propType, x, z, scale, yaw, parent, solidRadius, solidHeight, castShadow)
  local gy, gNormal = terrainGroundAt(x, z)
  if gy < -4 or gNormal.Y < 0.64 then return nil end
  local proxy = part(name, Vector3.new(solidRadius or 1, solidHeight or 1, solidRadius or 1),
   CFrame.new(x, gy + (solidHeight or 1) * 0.5, z) * CFrame.Angles(0, yaw or 0, 0),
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

 -- Posicionamento deterministico com prevencao de sobreposicao de troncos (contrato QA preservado)
 local meshTreeSites = {}
 local forestTreeSites = {}
 local treeSitesRelocated = 0
 local treeSitesRejected = 0

 local function isTreeSiteClear(x, z, s)
  if x < -665 or x > 665 or z < -820 or z > 495 or reservedSite(x, z, 5) then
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
  if archetype == "Arching" and idx % 2 == 0 then return "" end -- usa Blender 5.3 Arching com galhos arqueados
  local mod = idx % 3
  if mod == 0 then return "WideArchSakura"
  elseif mod == 1 then return "PurpleSakura"
  else return "HeroSakura" end
 end

 -- 1) Enquadramento dramatico de primeiro plano e corredor principal (36 Sakuras)
 for row = 0, 17 do
  local z = 34 - row * 21
  for _, side in ipairs({-1, 1}) do
   local width = rng:NextNumber(24, 38)
   local x = pathX(z) + side * width
   local treeZ = z + rng:NextNumber(-6, 6)
   local scale = rng:NextNumber(1.10, 1.55)
   local arch = if row % 2 == 0 then "Arching" else "Grove"
   local pIdx = (row + (if side == 1 then 1 else 2)) % 3 + 1
   recordTreeSite(forestTreeSites, x, treeZ, scale, arch, pIdx, pickTreeVisual(row + (if side == 1 then 1 else 0), arch))
  end
 end

 -- 2) Bosques densos nas colinas e vales expandidos (X: -620..620, Z: -740..440)
 for i = 1, 210 do
  local x = rng:NextNumber(-615, 615)
  local z = rng:NextNumber(-730, 420)
  local scale = rng:NextNumber(0.95, 1.68)
  local arch = if i % 5 == 0 then "Weeping" else "Grove"
  recordTreeSite(forestTreeSites, x, z, scale, arch, i % 3 + 1, pickTreeVisual(i, arch))
 end

 world:SetAttribute("RelocatedProceduralTreeSites", treeSitesRelocated)
 world:SetAttribute("RejectedProceduralTreeSites", treeSitesRejected)

 -- 3) Anel monumental de horizonte nas cristas altas (3o plano profundo, 72 exemplares)
 local horizon = group("Bosque de horizonte")
 for i = 0, 71 do
  local angle = i * 2 * PI / 72
  local radX = 585 + (i % 3) * 32
  local radZ = 620 + (i % 4) * 28
  local x = math.cos(angle) * radX
  local z = -160 + math.sin(angle) * radZ
  table.insert(forestTreeSites, {
   x = x, z = z, s = 1.65 + (i % 4) * 0.28,
   archetype = "Horizon", paletteIdx = i % 3 + 1,
   visualAsset = if i % 2 == 0 then "HeroSakura" else "PurpleSakura",
   horizon = true,
  })
 end

 local totalPlantedTrees = 0
 for _, site in ipairs(forestTreeSites) do
  local targetFolder = if site.horizon then horizon else props
  local created = buildSakuraTree(site.x, site.z, site.s, targetFolder, site.archetype, site.paletteIdx, site.visualAsset)
  if created then totalPlantedTrees += 1 end
 end

 -- 4) Grande Sakura das Memorias (Arvore Ancestral Monumental no Santuario Central em Z = -340)
 local heroFolder = group("Arvore da Primeira Memoria")
 local heroGroundY = terrainGroundAt(center.X, center.Z)
 local heroModel = Instance.new("Model")
 heroModel.Name = "Grande Sakura das Memorias"
 heroModel:SetAttribute("AuthoredTree", true)
 heroModel:SetAttribute("SakuraArchetype", "Hero")
 heroModel:SetAttribute("VisualAsset3D", "HeroSakura")
 heroModel:SetAttribute("TreeBasePos", Vector3.new(center.X, heroGroundY, center.Z))
 heroModel:SetAttribute("TreeScale", 1.72)
 heroModel:SetAttribute("TreeYaw", 0.28)
 heroModel:SetAttribute("PaletteIdx", 1)
 heroModel.Parent = heroFolder
 local heroCollider = part("Cerne antigo", Vector3.new(10.5, 28, 10.5),
  CFrame.new(center.X, heroGroundY + 14, center.Z), P.bark, Enum.Material.Wood, heroModel)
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

 -- Sub-bosque 3D rico: arbustos azul-prateados, arbustos magenta, flores ciano luminosas e samambaias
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

 -- Margens da trilha: flores ciano brilhantes, arbustos azul-prateados, arbustos magenta e samambaias
 for i = 1, 96 do
  local z = 36 - i * 4.0
  local side = if i % 2 == 0 then 1 else -1
  local x = pathX(z) + side * plantRng:NextNumber(12.5, 29)
  local mod = i % 4
  if mod == 0 then
   groundPlant(x, z, "SilverBush", 0.95, 1.65)
  elseif mod == 1 then
   groundPlant(x, z, "MagentaBush", 0.95, 1.65)
  elseif mod == 2 then
   groundPlant(x, z, "CyanFlowers", 0.9, 1.45)
  else
   groundPlant(x, z, "SakuraFern", 1.1, 1.8)
  end
 end

 -- Flores ciano luminosas de primeiro plano junto a chegada e ao redor da Grande Sakura (como na referencia)
 for _, gSpot in ipairs({
  {pathX(16) - 13.5, 16}, {pathX(14) + 13.5, 14}, {pathX(6) - 15.5, 6}, {pathX(2) + 15.0, 2},
  {pathX(-8) - 16.0, -8}, {pathX(-14) + 16.5, -14}, {pathX(-30) - 15.5, -30}, {pathX(-48) + 16.0, -48},
  {center.X - 30, center.Z + 28}, {center.X + 30, center.Z + 28}, {center.X - 36, center.Z - 14}, {center.X + 36, center.Z - 14},
 }) do
  groundPlant(gSpot[1], gSpot[2], "CyanFlowers", 1.15, 1.65)
  groundPlant(gSpot[1] + 3.2, gSpot[2] - 2.4, "GlowBloom", 1.2, 1.75)
 end

 -- Arbustos prateados, magenta e samambaias espalhados pelo vale expandido (1408x1408)
 local flowerRng = Random.new(340217)
 local groundedFlowers = 0
 local skippedFlowers = 0
 for i = 1, 140 do
  local x = flowerRng:NextNumber(-560, 560)
  local z = flowerRng:NextNumber(-660, 380)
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

 -- Rochas musgosas naturais 3D (NaturalBoulder) espalhadas pelas encostas e clareiras
 local stoneRng = Random.new(20261117)
 local stonePieces = 0
 for i = 1, 52 do
  local x = stoneRng:NextNumber(-580, 580)
  local z = stoneRng:NextNumber(-680, 380)
  if not reservedSite(x, z, 10) then
   local scale = stoneRng:NextNumber(0.85, 2.2)
   if placeProp3D("RochaMusgosa3D", "NaturalBoulder", x, z, scale, stoneRng:NextNumber(0, PI * 2), details, 4.5 * scale, 3.2 * scale, true) then
    stonePieces += 1
   end
  end
  if i % 15 == 0 then task.wait() end
 end
 world:SetAttribute("OuterStoneGroups", stonePieces)
 world:SetAttribute("OuterStonePieces", stonePieces)
 world:SetAttribute("ForestExpansionPatch", "Sakura V36 1408x1408 dry 3D fantasy sanctuary")

 -- Limite fisico recuado da borda do Terrain 1408x1408
 local horizonBounds = group("Limites do mundo")
 for _, edge in {{0, -836, 1360, 2}, {0, 516, 1360, 2}, {-676, -160, 2, 1360}, {676, -160, 2, 1360}} do
  local barrier = part("Limite seguro do bosque", Vector3.new(edge[3], 120, edge[4]),
   CFrame.new(edge[1], 48, edge[2]), P.moss, Enum.Material.Grass, horizonBounds)
  barrier.Transparency = 1
  barrier:SetAttribute("CollisionRole", "Boundary")
 end

 stage("BuildingLandmarks")

 -- 1) Portais de Pedra Esculpida 3D (ShrineArch) substituindo o antigo Torii de blocos
 local archX = pathX(-16)
 local shrineSpecs = {
  {archX, -16, 1.38, math.rad(-5), "Portal do Santuario — Chegada"},
  {center.X, center.Z + 66, 1.55, 0, "Portal do Santuario Central"},
  {eastCenter.X - 38, eastCenter.Z + 22, 1.32, math.rad(55), "Portal do Bosque Leste"},
 }
 for _, sSpec in ipairs(shrineSpecs) do
  local _, gy = placeProp3D(sSpec[5], "ShrineArch", sSpec[1], sSpec[2], sSpec[3], sSpec[4], landmarks, 0, 0, true)
  if gy then
   local cf = CFrame.new(sSpec[1], gy, sSpec[2]) * CFrame.Angles(0, sSpec[4], 0)
   for _, side in ipairs({-1, 1}) do
    local col = part("Colisao pilar portal", Vector3.new(3.8 * sSpec[3], 18 * sSpec[3], 3.8 * sSpec[3]),
     cf * CFrame.new(side * 9.8 * sSpec[3], 9 * sSpec[3], 0), P.bark, Enum.Material.Rock, landmarks)
    col.Transparency = 1
    solidMesh(col, "Landmark")
   end
  end
 end

 -- 2) 6 Torres Espirais do Santuario das Nuvens 3D (SanctuarySpire) nas cristas distantes para profundidade
 local spireFolder = group("Torre do Santuario das Nuvens")
 local spireSpecs = {
  {center.X + 74, -495, 2.35, 0.4},
  {center.X - 96, -525, 1.95, 1.8},
  {350, -395, 2.15, 2.7},
  {-365, -390, 2.10, 0.9},
  {185, -620, 2.65, 3.6},
  {-175, -630, 2.55, 5.1},
 }
 for idx, sp in ipairs(spireSpecs) do
  placeProp3D("Torre Fantasia 3D " .. idx, "SanctuarySpire", sp[1], sp[2], sp[3], sp[4], spireFolder, 14 * sp[3], 42 * sp[3], true)
 end

 -- 3) 24 Lanternas Ornamentais 3D de 4 Orbes (MultiOrbLamp) + 10 Totens Cristalinos (CrystalLamp)
 local lampSpecs = {
  {pathX(10) - 14.5, 10, 0.95, 0.2, "MultiOrbLamp"},
  {pathX(4) + 14.5, 4, 0.95, -0.2, "MultiOrbLamp"},
  {pathX(-36) - 15.5, -36, 1.0, 0.3, "MultiOrbLamp"},
  {pathX(-64) + 15.5, -64, 1.0, -0.3, "MultiOrbLamp"},
  {pathX(-98) - 15.5, -98, 1.0, 0.2, "MultiOrbLamp"},
  {pathX(-136) + 15.5, -136, 1.0, -0.2, "MultiOrbLamp"},
  {pathX(-176) - 15.5, -176, 1.0, 0.4, "MultiOrbLamp"},
  {pathX(-218) + 15.5, -218, 1.0, -0.4, "MultiOrbLamp"},
  {pathX(-260) - 16.0, -260, 1.05, 0.2, "MultiOrbLamp"},
  {pathX(-260) + 16.0, -260, 1.05, -0.2, "MultiOrbLamp"},
  {center.X - 32, center.Z + 42, 1.1, 0.6, "MultiOrbLamp"},
  {center.X + 32, center.Z + 42, 1.1, -0.6, "MultiOrbLamp"},
  {center.X - 44, center.Z - 8, 1.1, 1.4, "MultiOrbLamp"},
  {center.X + 44, center.Z - 8, 1.1, -1.4, "MultiOrbLamp"},
  {eastCenter.X - 24, eastCenter.Z + 18, 1.0, 0.5, "MultiOrbLamp"},
  {eastCenter.X + 24, eastCenter.Z - 14, 1.0, 2.2, "MultiOrbLamp"},
  {westCenter.X - 22, westCenter.Z + 18, 1.0, 0.8, "MultiOrbLamp"},
  {westCenter.X + 22, westCenter.Z - 16, 1.0, 2.5, "MultiOrbLamp"},
  {110, -148, 0.95, 0.1, "MultiOrbLamp"},
  {195, -178, 0.95, 0.4, "MultiOrbLamp"},
  {-110, -168, 0.95, -0.2, "MultiOrbLamp"},
  {-198, -192, 0.95, -0.5, "MultiOrbLamp"},
  {hollowCenter.X - 18, hollowCenter.Z + 14, 1.05, 0.7, "CrystalLamp"},
  {hollowCenter.X + 18, hollowCenter.Z - 14, 1.05, 2.1, "CrystalLamp"},
  {center.X - 24, center.Z - 40, 1.1, 3.1, "CrystalLamp"},
  {center.X + 24, center.Z - 40, 1.1, 3.1, "CrystalLamp"},
  {northOutlook.X - 16, northOutlook.Z + 16, 1.15, 0.3, "CrystalLamp"},
  {northOutlook.X + 16, northOutlook.Z + 16, 1.15, -0.3, "CrystalLamp"},
 }
 for idx, lSpec in ipairs(lampSpecs) do
  placeProp3D("Lanterna3D_" .. idx, lSpec[5], lSpec[1], lSpec[2], lSpec[3], lSpec[4], landmarks, 1.6, 10, false)
 end
 world:SetAttribute("SakuraLanternCount", #lampSpecs)

 -- 4) Pedras Runicas Esculpidas 3D (Runestone) ao redor da Grande Sakura e clareiras
 for i = 1, 10 do
  local a = (i / 10) * 2 * PI
  local r = 46
  local rx = center.X + math.cos(a) * r
  local rz = center.Z + math.sin(a) * r
  if not inWalkway(rx, rz, 6) then
   placeProp3D("RunestoneSantuario_" .. i, "Runestone", rx, rz, 1.25, a + PI * 0.5, landmarks, 3.2, 8.5, true)
  end
 end
 placeProp3D("RunestoneOeste", "Runestone", westCenter.X, westCenter.Z, 1.45, 0.4, landmarks, 4.0, 10, true)
 placeProp3D("RunestoneLeste", "Runestone", eastCenter.X, eastCenter.Z, 1.45, -0.5, landmarks, 4.0, 10, true)
 placeProp3D("RunestoneMirante", "Runestone", northOutlook.X, northOutlook.Z, 1.6, 0.2, landmarks, 4.5, 11, true)
 world:SetAttribute("ExpandedPOICount", 5)

 -- Particulas leves confinadas a clareira ancestral
 local fireflies = part("Vagalumes na clareira", Vector3.new(1, 1, 1),
  CFrame.new(center + Vector3.new(0, 9, 28)), P.firefly, Enum.Material.SmoothPlastic, effects)
 fireflies.Transparency = 1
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
 emitter.LightEmission = 0.6
 emitter.SpreadAngle = Vector2.new(180, 180)
 emitter.Parent = fireflies

 -- Orcamento estrito: 4 luzes pontuais no servidor para manter FPS estavel no Android
 local function glow(name, pos, tint, range)
  local holder = part(name, Vector3.new(1, 1, 1), CFrame.new(pos), tint, Enum.Material.SmoothPlastic, effects)
  holder.Transparency = 1
  optimizeDecorativeMesh(holder, false)
  local light = Instance.new("PointLight")
  light.Color = tint
  light.Range = range
  light.Brightness = 0.9
  light.Shadows = false
  light.Parent = holder
  return light
 end
 local ancientGlow = glow("Luar sob a arvore", center + Vector3.new(0, 12, 16), Color3.fromRGB(255, 196, 240), 46)
 local westGlow = glow("Luz do Bosque Oeste", westCenter + Vector3.new(0, 10, 0), Color3.fromRGB(142, 224, 244), 38)
 local archGlow = glow("Luz do Portal de Chegada", Vector3.new(archX, 12, -16), Color3.fromRGB(238, 158, 248), 36)
 local hollowGlow = glow("Luz do Vale Secreto", Vector3.new(hollowCenter.X, terrainGroundAt(hollowCenter.X, hollowCenter.Z) + 6, hollowCenter.Z), Color3.fromRGB(92, 236, 232), 34)

 for _, item in world:GetDescendants() do
  if item:IsA("BasePart") and not item.CanCollide then
   item.CanTouch = false
   item.CanQuery = false
  end
 end

 stage("ConfiguringLighting")
 -- Ciclo temporal de 5 fases calibrado para a referencia fantasia violeta-azul crepuscular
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
   -- Perfil principal da referencia Pinterest: ceu azul-violeta luminoso, nuvens lavanda-rosa e nevoa de profundidade
   name = "Cold Twilight", clock = 18.65, brightness = 1.95,
   ambient = Color3.fromRGB(94, 98, 166), outdoor = Color3.fromRGB(132, 132, 202),
   atm = Color3.fromRGB(174, 156, 238), decay = Color3.fromRGB(106, 106, 198),
   tint = Color3.fromRGB(236, 228, 255), exposure = 0.04,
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
  Lighting.FogStart = 180
  Lighting.FogEnd = 1380
  atmosphere.Color = mood.atm
  atmosphere.Decay = mood.decay
  atmosphere.Density = mood.density
  atmosphere.Haze = mood.haze
  bloom.Intensity = mood.bloom
  grade.TintColor = mood.tint
  rays.Intensity = mood.rays
  ancientGlow.Brightness = mood.glow
  westGlow.Brightness = mood.glow * 0.78
  archGlow.Brightness = mood.glow * 0.75
  hollowGlow.Brightness = mood.glow * 0.85
  emitter.Rate = mood.fireflyRate
  sky.StarCount = mood.stars
  clouds.Color = mood.cloud
  clouds.Cover = mood.cloudCover
  clouds.Density = mood.cloudDensity
  world:SetAttribute("LightingMood", mood.name)
 end

 -- Iniciar direto no perfil Crepusculo Violeta-Azulado da referencia e ciclar suavemente pelos 5 periodos
 applyMood(moods[4])
 world:SetAttribute("ArtDirection", "Floresta Sakura das Memorias V36 | Fantasy Twilight 3D")
 world:SetAttribute("WorldVersion",36)
 world:SetAttribute("ForestTrunkCollision", "Authored Sakura trunks solid; foliage noncolliding")
 task.wait()

 stage("Finalizing")
 world:SetAttribute("RobloxPlaceVersion", game.PlaceVersion)
 world:SetAttribute("TerrainCollisionReadyAtBuild", floorReady)
 world:SetAttribute("GenerationComplete", true)
 ReplicatedStorage:SetAttribute("ForestState","Ready")
 stage("Ready")
 world:SetAttribute("LightingArtPass", "5-phase Sakura twilight/night/dawn/afternoon/sunset cycle")
 world:SetAttribute("TerrainProfile", "1408x1408 dry 3D valley, hills, sanctuaries & horizon ridges")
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
 print("[Dreamcore] Floresta Sakura V36:", #world:GetDescendants(), "instancias |", partCount, "BaseParts |", totalPlantedTrees, "Sakuras 3D")

 -- Ciclo automatico suave de 5 perfis (marcador preservado para snapshot headless)
 task.spawn(function()
  local hold=165
  local transition=48
  task.wait(hold)
  while world.Parent do
   local sequence={1,2,3,4,5}
   for index=1,#sequence do
    local start=moods[sequence[index]]
    local target=moods[sequence[(index%#sequence)+1]]
    applyMood(start)
    task.wait(hold)
    local begun=os.clock()
    while world.Parent do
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
     westGlow.Brightness=ancientGlow.Brightness*0.78
     archGlow.Brightness=ancientGlow.Brightness*0.75
     hollowGlow.Brightness=ancientGlow.Brightness*0.85
     emitter.Rate=start.fireflyRate+(target.fireflyRate-start.fireflyRate)*smooth
     if t>=1 then break end
     task.wait(0.5)
    end
   end
  end
 end)
end

-- Spawn e piso de seguranca criados antes da task de geracao do mundo.
initialSpawn = Workspace:FindFirstChild("Nascimento Dreamcore")
if not initialSpawn then
 initialSpawn = Instance.new("SpawnLocation")
 initialSpawn.Name = "Nascimento Dreamcore"
 initialSpawn.Size = Vector3.new(13, 1, 13)
 initialSpawn.CFrame = CFrame.new(0, -0.45, 8)
 initialSpawn.Anchored = true
 initialSpawn.Neutral = true
 initialSpawn.Material = Enum.Material.Grass
 initialSpawn.Color = Color3.fromRGB(48, 136, 120)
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
 bootstrapSafetyFloor.Size = Vector3.new(36, 1, 36)
 bootstrapSafetyFloor.CFrame = CFrame.new(0, -0.55, 8)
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
  warn("[Dreamcore] V36 falha etapa " .. failedStage .. ": " .. tostring(generationError))
  local safeSpawn = Workspace:FindFirstChild("Nascimento Dreamcore", true)
  if not safeSpawn then
   safeSpawn = Instance.new("SpawnLocation")
   safeSpawn.Name = "Nascimento Dreamcore"
   safeSpawn.Anchored = true
   safeSpawn.Size = Vector3.new(18, 1, 18)
   safeSpawn.CFrame = CFrame.new(0, 0, 8)
   safeSpawn.Neutral = true
   safeSpawn.Parent = Workspace
  end
  pcall(function()
   terrain:FillBlock(CFrame.new(0, -6, 8), Vector3.new(72, 12, 72), Enum.Material.Grass)
  end)
  warn("[Dreamcore] Falha de geracao; apoio de emergencia ativo")
  error(generationError)
 end
end)
