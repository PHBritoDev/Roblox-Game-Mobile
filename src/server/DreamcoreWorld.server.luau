-- Mundo 1 | Floresta Sakura das Memorias (V35): reconstrucao autoral completa.
-- Direcao de arte: fantasia Sakura, escala multi-plano, relevo 3D, marcos narrativos,
-- ciclo de 5 periodos de luz e otimizacao mobile sem dependencias externas em runtime.
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

ReplicatedStorage:SetAttribute("ForestState","Generating")
ReplicatedStorage:SetAttribute("ForestVersion",35)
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
 terrain.WaterColor = Color3.fromRGB(48, 114, 128)
 terrain.WaterTransparency = 0.28
 terrain.WaterReflectance = 0.42
 terrain.WaterWaveSize = 0.14
 terrain.WaterWaveSpeed = 6
 terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(72, 138, 122))
 terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(54, 110, 102))
 terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(122, 102, 86))
 terrain:SetMaterialColor(Enum.Material.Rock, Color3.fromRGB(98, 106, 128))
 terrain:SetMaterialColor(Enum.Material.Slate, Color3.fromRGB(84, 92, 116))
 Workspace.GlobalWind = Vector3.new(5.2, 0, 2.2)

 -- Paleta Sakura de fantasia inspirada na referencia principal
 local P = {
  earth = Color3.fromRGB(116, 98, 84),
  moss = Color3.fromRGB(58, 116, 104),
  mossLight = Color3.fromRGB(82, 152, 132),
  cyanGlow = Color3.fromRGB(84, 224, 214),
  cyanDeep = Color3.fromRGB(54, 174, 178),
  bark = Color3.fromRGB(74, 58, 84),
  barkLight = Color3.fromRGB(98, 78, 108),
  barkDark = Color3.fromRGB(56, 44, 68),
  sakuraDeep = Color3.fromRGB(194, 72, 162),
  sakuraMid = Color3.fromRGB(236, 114, 190),
  sakuraBright = Color3.fromRGB(252, 174, 218),
  sakuraPale = Color3.fromRGB(255, 216, 238),
  sakuraLavender = Color3.fromRGB(204, 138, 224),
  stone = Color3.fromRGB(116, 122, 144),
  stoneDark = Color3.fromRGB(78, 82, 104),
  toriiRed = Color3.fromRGB(164, 66, 96),
  toriiTrim = Color3.fromRGB(64, 54, 78),
  lanternBody = Color3.fromRGB(66, 62, 86),
  lanternCrystal = Color3.fromRGB(228, 148, 248),
  rune = Color3.fromRGB(246, 212, 168),
  waterSheet = Color3.fromRGB(124, 198, 226),
  foam = Color3.fromRGB(224, 240, 250),
  flower = Color3.fromRGB(248, 184, 216),
  blue = Color3.fromRGB(114, 218, 228),
  firefly = Color3.fromRGB(255, 226, 152),
  woodBridge = Color3.fromRGB(108, 82, 74),
  woodDark = Color3.fromRGB(76, 58, 58),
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
  p.CastShadow = true
  p.Parent = parent or world
  return p
 end

 local function wedge(name, size, cf, color, material, parent)
  local w = Instance.new("WedgePart")
  w.Name = name
  w.CanTouch = false
  w.Anchored = true
  w.Size = size
  w.CFrame = cf
  w.Color = color
  w.Material = material or Enum.Material.SmoothPlastic
  w.CastShadow = false
  w.Parent = parent or world
  return w
 end

 local function orb(name, pos, scale, color, material, parent)
  local p = part(name, Vector3.new(scale, scale, scale), CFrame.new(pos), color, material, parent)
  p.Shape = Enum.PartType.Ball
  return p
 end

 local function between(name, a, b, width, color, material, parent)
  local midpoint = (a + b) * 0.5
  return part(name, Vector3.new(width, (b - a).Magnitude, width),
   CFrame.lookAt(midpoint, b) * CFrame.Angles(PI / 2, 0, 0), color, material, parent)
 end

 local function optimizeDecorativeMesh(item, shadow)
  if not item:IsA("BasePart") then return end
  item.Anchored = true
  item.CanCollide = false
  item.CanTouch = false
  item.CanQuery = false
  item.CastShadow = shadow
  if item:IsA("MeshPart") then
   item.RenderFidelity = Enum.RenderFidelity.Automatic
  end
 end

 -- Assets curados nao devem reter scripts legados nem VFX caros no Android.
 local function stripImportedEffects(root)
  for _, descendant in root:GetDescendants() do
   if descendant:IsA("LuaSourceContainer") or descendant:IsA("ParticleEmitter")
    or descendant:IsA("Trail") or descendant:IsA("Beam")
    or descendant:IsA("Fire") or descendant:IsA("Smoke")
    or descendant:IsA("Sparkles") or descendant:IsA("Light") then
    descendant:Destroy()
   end
  end
 end

 local function solidMesh(item, role)
  item.Anchored = true
  item.CanCollide = true
  item.CanQuery = true
  item.CanTouch = false
  item:SetAttribute("CollisionRole", role or "Trunk")
 end

 local function trunkProxy(x, z, height, diameter, parent, groundY)
  local proxy = part("Colisao de tronco", Vector3.new(diameter, height, diameter),
   CFrame.new(x, (groundY or 0) + height * 0.5, z), P.bark, Enum.Material.Wood, parent)
  proxy.Transparency = 1
  proxy.CastShadow = false
  proxy:SetAttribute("CollisionRole", "Trunk")
  return proxy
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

 -- Curvas de trilha e rio preservadas para consistencia espacial e QA
 pathX = function(z)
  return math.sin((z + 5) * 0.027) * 10 + math.sin(z * 0.059) * 2.5
 end

 local function riverX(z)
  return 125 + math.sin((115 - z) / 23 * 0.32) * 24
 end

 local function inWalkway(x, z, margin)
  return (z >= -260 and z <= 36 and math.abs(x - pathX(z)) < 11 + margin)
   or (x >= pathX(-89) - 2 and x <= 215 and math.abs(z + 89) < 9 + margin)
   or (x >= -68 and x <= pathX(-151) + 2 and math.abs(z + 151) < 7 + margin)
 end

 local function reservedSite(x, z, margin)
  return (math.abs(z + 151) < 28 and x > -95 and x < 6)
   or (math.abs(z + 89) < 24 and x > 4 and x < 215)
   or inWalkway(x, z, margin)
   or (z > -325 and math.abs(x - riverX(z)) < 25 + margin)
   or ((x + 84)^2 + (z + 151)^2) < (24 + margin)^2
   or ((x - pathX(-245))^2 + (z + 281)^2) < (20 + margin)^2
 end

 local waterfallPos = Vector3.new(riverX(-312), 0, -312)
 local eastCenter = Vector3.new(234, 0, -172)
 local outlookCenter = Vector3.new(-188, 0, -312)
 local hollowCenter = Vector3.new(-205, 0, -24)
 local center = Vector3.new(pathX(-245), 0, -281)

 -- Perfil de relevo 3D deterministico: mantem trilhas/ponte/lago planos (Y=0) e ergue colinas,
 -- mirante noroeste, penhasco da cascata e anfiteatro norte ao redor do vale.
 local function terrainElevation(x, z)
  local zc = math.clamp(z, -270, 44)
  local dMain = math.sqrt((x - pathX(zc))^2 + (z - zc)^2) - 19
  local xcBridge = math.clamp(x, -2, 224)
  local dBridge = math.sqrt((x - xcBridge)^2 + (z + 89)^2) - 16
  local xcLake = math.clamp(x, -112, 8)
  local dLake = math.sqrt((x - xcLake)^2 + (z + 151)^2) - 25
  local dSanctuary = math.sqrt((x - center.X)^2 + (z - center.Z)^2) - 52
  local dEast = math.sqrt((x - eastCenter.X)^2 + (z - eastCenter.Z)^2) - 36
  local dHollow = math.sqrt((x - hollowCenter.X)^2 + (z - hollowCenter.Z)^2) - 26
  local dRiver = if z > -304 then (math.abs(x - riverX(z)) - 22) else 999
  local dPlunge = math.sqrt((x - waterfallPos.X)^2 + (z - waterfallPos.Z)^2) - 18
  local dCore = math.min(dMain, dBridge, dLake, dSanctuary, dEast, dHollow, dRiver, dPlunge)
  local flatBlend = smoothstep(0, 26, dCore)
  if flatBlend <= 0.001 then return 0 end

  -- Rampas e patamares especificos para profundidade multi-plano (1o, 2o e 3o planos)
  local dOverlook = math.sqrt((x - outlookCenter.X)^2 + (z - outlookCenter.Z)^2)
  local overlookElev = 16 * (1 - smoothstep(22, 68, dOverlook))
  local dFallCliff = math.sqrt((x - waterfallPos.X)^2 + (z - (waterfallPos.Z - 44))^2)
  local fallCliffElev = 32 * (1 - smoothstep(22, 68, dFallCliff))

  local northRise = 40 * smoothstep(-318, -515, z)
  local westRise = 34 * smoothstep(-195, -455, x)
  local eastRise = 32 * smoothstep(262, 465, x)
  local southRise = 22 * smoothstep(58, 305, z)

  local rolling = math.max(0, (math.noise(x / 84, z / 84, 3.1) + 0.36) * 11.5)
  local ridge = math.max(northRise, fallCliffElev, westRise, eastRise, southRise, overlookElev)
  return flatBlend * math.clamp(rolling + ridge, 0, 46)
 end

 stage("BuildingGround")
 -- Base solida cobrindo 1024x1088 studs (X: -512..512, Z: -640..448)
 terrain:FillBlock(CFrame.new(0, -26, -96), Vector3.new(1024, 20, 1088), Enum.Material.Ground)

 stage("WritingTerrain")
 -- Escrita em 4x4 chunks (64x68x16 celulas de 4 studs) para manter memoria leve e zero timeout.
 local chunkCellsX = 64
 local chunkCellsZ = 68
 local yLayers = 16 -- Y: -16 .. +48
 for cx = 0, 3 do
  for cz = 0, 3 do
   local materials, occupancies = {}, {}
   local x0 = -512 + cx * chunkCellsX * 4
   local z0 = -640 + cz * chunkCellsZ * 4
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
     local riverDist = if z >= -312 then (math.abs(x - riverX(z)) - 13) else 999
     local lakeDist = math.sqrt((x + 84)^2 + (z + 151)^2) - 11
     local plungeDist = math.sqrt((x - waterfallPos.X)^2 + (z - waterfallPos.Z)^2) - 14
     local waterDistance = math.min(riverDist, lakeDist, plungeDist)
     local bed = -2 + elev - 9 * (1 - math.clamp(waterDistance / 9, 0, 1))
     local noise = math.noise(x / 39, z / 39, 6.7) + 0.32 * math.noise(x / 13, z / 13, 2)
     local trail = inWalkway(x, z, 0.8 * math.noise(x / 11, z / 11, 4))
     local macro = math.noise(x / 87, z / 87, 11.3)
     local stonePatch = math.noise(x / 22, z / 22, 19.1)
     local surface = if trail then Enum.Material.Ground
      elseif waterDistance < 13 and elev < 2 then Enum.Material.Ground
      elseif elev > 18 or (waterDistance > 28 and noise < -0.44 and stonePatch > 0.32) then Enum.Material.Rock
      elseif noise + macro * 0.28 > 0.08 then Enum.Material.LeafyGrass
      else Enum.Material.Grass
     for iy = 1, yLayers do
      local bottom = -16 + (iy - 1) * 4
      local solid = math.clamp((bed - bottom) / 4, 0, 1)
      local water = if elev < 1.5 then math.clamp((-4 - bottom) / 4, 0, 1) else 0
      materials[ix][iy][iz] = if solid > 0 then surface elseif water > 0 then Enum.Material.Water else Enum.Material.Air
      occupancies[ix][iy][iz] = if solid > 0 then solid else water
     end
    end
   end
   terrain:WriteVoxels(
    Region3.new(Vector3.new(x0, -16, z0), Vector3.new(x0 + chunkCellsX * 4, 48, z0 + chunkCellsZ * 4)),
    4, materials, occupancies
   )
   task.wait()
  end
 end
 world:SetAttribute("TerrainBounds", "X -512..512 | Z -640..448")

 local readiness = RaycastParams.new()
 readiness.FilterType = Enum.RaycastFilterType.Include
 readiness.FilterDescendantsInstances = {terrain}
 readiness.IgnoreWater = true

 local readyDeadline = time() + 20
 local floorReady = false
 repeat
  task.wait(0.15)
  floorReady = true
  for _, point in {Vector3.new(0, 12, 24), Vector3.new(0, 12, -254), Vector3.new(90, 12, -89), Vector3.new(-54, 12, -151)} do
   local hit = Workspace:Raycast(point, Vector3.new(0, -24, 0), readiness)
   if not hit or math.abs(hit.Position.Y) > 0.45 then
    floorReady = false
    break
   end
  end
 until floorReady or time() >= readyDeadline
 if not floorReady then
  warn("[Dreamcore] Colisao do terreno ainda pendente; continuando a gerar floresta e spawn.")
 end

 local function terrainGroundAt(x, z)
  local hit = Workspace:Raycast(Vector3.new(x, 96, z), Vector3.new(0, -150, 0), readiness)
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
 spawn.Parent = world

 stage("PlantingForest")
 -- Construtores autorais Sakura: zero PartType.Ball nas arvores, troncos solidos enraizados,
 -- copas suaves em almofadas e leques de tecido floral com degrade roxo-magenta ate rosa claro.
 local function woodSegment(name, a, b, radius, parent, solid, barkColor)
  local len = math.max(0.4, (b - a).Magnitude)
  local beam = part(name, Vector3.new(len, radius * 2, radius * 2),
   CFrame.lookAt((a + b) * 0.5, b) * CFrame.Angles(0, PI / 2, 0),
   barkColor or P.bark, Enum.Material.Wood, parent)
  beam.Shape = Enum.PartType.Cylinder
  if solid then
   solidMesh(beam, "Trunk")
  else
   optimizeDecorativeMesh(beam, false)
  end
  return beam
 end

 local function sakuraBlade(name, cf, size, color, parent, shadow)
  local w = wedge(name, size, cf, color, Enum.Material.SmoothPlastic, parent)
  w.CastShadow = shadow
  optimizeDecorativeMesh(w, shadow)
  return w
 end

 local function sakuraCushion(name, cf, width, thickness, length, color, parent, shadow)
  local c = part(name, Vector3.new(thickness, width, length),
   cf * CFrame.Angles(0, 0, PI / 2), color, Enum.Material.Fabric, parent)
  c.Shape = Enum.PartType.Cylinder
  optimizeDecorativeMesh(c, shadow)
  return c
 end

 -- Copa organica em cupula de cunhas suaves cruzadas (silhueta leve e luminosa sem paredes retas)
 local function sakuraCanopyFan(cf, width, thickness, length, color, parent, shadow)
  for _, side in {-1, 1} do
   sakuraBlade("Copa Sakura em camadas",
    cf * CFrame.new(0, 0, side * length * 0.24) * CFrame.Angles(0, if side == 1 then 0 else PI, 0),
    Vector3.new(width, thickness * 0.92, length * 0.52), color, parent, shadow)
  end
  sakuraBlade("Pluma floral Sakura",
   cf * CFrame.new(0, thickness * 0.22, 0) * CFrame.Angles(math.rad(6), PI * 0.42, 0),
   Vector3.new(width * 0.78, thickness * 0.68, length * 0.72), color, parent, false)
 end

 local function sakuraBlossomDrape(topPos, length, spread, color, parent)
  local w = wedge("Ramo pendente Sakura",
   Vector3.new(spread * 0.42, length, spread * 0.28),
   CFrame.new(topPos - Vector3.new(0, length * 0.5, 0)) * CFrame.Angles(PI + 0.08, rng:NextNumber(0, PI * 2), 0),
   color, Enum.Material.SmoothPlastic, parent)
  optimizeDecorativeMesh(w, false)
  return w
 end

 local authoredTrees = 0

 local function buildSakuraTree(x, z, s, family, archetype, paletteIdx)
  local gy, gNormal = terrainGroundAt(x, z)
  if gy < -0.5 then return nil end
  local tr = Random.new(math.floor(math.abs(x * 71 + z * 133 + s * 997)) % 2147483647 + 17)
  local tree = Instance.new("Model")
  tree.Name = "Sakura " .. archetype
  tree:SetAttribute("AuthoredTree", true)
  tree:SetAttribute("SakuraArchetype", archetype)
  tree:SetAttribute("TreeBasePos", Vector3.new(x, gy, z))
  tree:SetAttribute("TreeScale", s)
  tree:SetAttribute("PaletteIdx", paletteIdx or 1)
  local treeYaw = tr:NextNumber(0, PI * 2)
  if archetype == "Arching" then
   treeYaw = (if x <= pathX(z) then 0 else PI) + tr:NextNumber(-0.22, 0.22)
  end
  tree:SetAttribute("TreeYaw", treeYaw)
  tree.Parent = family

  local base = Vector3.new(x, gy - 0.45, z)
  local barkTone = if paletteIdx % 2 == 0 then P.bark else P.barkLight

  local cDeep = if paletteIdx == 1 then P.sakuraDeep elseif paletteIdx == 2 then P.sakuraLavender else P.sakuraDeep
  local cMid = if paletteIdx == 1 then P.sakuraMid elseif paletteIdx == 2 then P.sakuraBright else P.sakuraMid
  local cTop = if paletteIdx == 1 then P.sakuraPale elseif paletteIdx == 2 then P.sakuraPale else P.sakuraBright

  if archetype == "Horizon" then
   local h = 24 * s
   local top = base + Vector3.new(tr:NextNumber(-2.5, 2.5) * s, h, tr:NextNumber(-2.5, 2.5) * s)
   woodSegment("Tronco horizonte Sakura", base, top, 1.15 * s, tree, true, P.barkDark)
   for j = 1, 3 do
    local a = j * PI * 2 / 3 + tr:NextNumber(-0.35, 0.35)
    local rad = Vector3.new(math.cos(a), 0, math.sin(a))
    local cf = CFrame.new(top + rad * 4.5 * s + Vector3.new(0, -2.2 * s, 0))
     * CFrame.Angles(tr:NextNumber(-0.14, 0.14), a, tr:NextNumber(-0.14, 0.14))
    sakuraBlade("Silhueta Sakura distante", cf, Vector3.new(10.5 * s, 2.6 * s, 11.5 * s),
     if j == 1 then cMid else cDeep, tree, false)
   end
   sakuraBlade("Cume Sakura distante", CFrame.new(top + Vector3.new(0, 1.6 * s, 0))
    * CFrame.Angles(0, tr:NextNumber(0, PI), 0),
    Vector3.new(9.5 * s, 2.3 * s, 10.5 * s), cTop, tree, false)
  elseif archetype == "Arching" then
   -- Arvore enquadradora inclinada suavemente com braco curvo em direcao a trilha sem obstruir a passagem
   local toCenter = Vector3.new(pathX(z) - x, 0, 0)
   local leanDir = if toCenter.Magnitude > 0.1 then toCenter.Unit else Vector3.new(1, 0, 0)
   local h = 21.5 * s
   local fork = base + Vector3.new(0, h * 0.54, 0) + leanDir * (3.6 * s)
   local crown = fork + Vector3.new(0, h * 0.48, 0) + leanDir * (6.2 * s)
   woodSegment("Tronco inclinado Sakura", base, fork + Vector3.new(0, 0.35 * s, 0), 1.22 * s, tree, true, barkTone)
   woodSegment("Tronco arqueado Sakura", fork - Vector3.new(0, 0.35 * s, 0), crown, 0.78 * s, tree, true, barkTone)
   for rIdx = 1, 2 do
    local ang = rIdx * PI + tr:NextNumber(-0.5, 0.5)
    local rad = Vector3.new(math.cos(ang), 0, math.sin(ang))
    woodSegment("Raiz exposta Sakura", base + rad * 3.5 * s, base + Vector3.new(0, 2.8 * s, 0), 0.42 * s, tree, false, P.barkDark)
   end
   for bIdx = 1, 3 do
    local ang = (bIdx - 2) * 0.82 + math.atan2(leanDir.Z, leanDir.X)
    local rad = Vector3.new(math.cos(ang), 0, math.sin(ang))
    local elbow = fork + rad * (4.4 * s) + Vector3.new(0, h * 0.24 + bIdx * 0.45 * s, 0)
    local tip = elbow + rad * (4.8 * s) + Vector3.new(0, h * 0.22 + bIdx * 0.65 * s, 0)
    woodSegment("Galho arqueado Sakura", fork - Vector3.new(0, 0.2 * s, 0), elbow, 0.50 * s, tree, false, barkTone)
    woodSegment("Ponta arqueada Sakura", elbow - rad * (0.2 * s), tip, 0.32 * s, tree, false, barkTone)
    local cf = CFrame.new(tip + Vector3.new(0, 1.3 * s, 0)) * CFrame.Angles(tr:NextNumber(-0.12, 0.12), ang, tr:NextNumber(-0.12, 0.12))
    sakuraCanopyFan(cf, 9.6 * s, 2.8 * s, 10.2 * s, if bIdx == 2 then cMid else cDeep, tree, true)
    sakuraBlossomDrape(tip - Vector3.new(0, 0.4 * s, 0), 4.6 * s, 2.2 * s, cMid, tree)
   end
   sakuraCanopyFan(CFrame.new(crown + Vector3.new(0, 1.5 * s, 0)) * CFrame.Angles(0, tr:NextNumber(0, PI), 0),
    11.4 * s, 3.2 * s, 11.8 * s, cTop, tree, true)
   sakuraCanopyFan(CFrame.new(crown + leanDir * (4.4 * s) + Vector3.new(0, 0.3 * s, 0)) * CFrame.Angles(0.10, tr:NextNumber(0, PI), 0),
    8.8 * s, 2.5 * s, 9.2 * s, cMid, tree, false)
  elseif archetype == "Weeping" then
   local h = 19.5 * s
   local bend = Vector3.new(tr:NextNumber(-2.2, 2.2) * s, 0, tr:NextNumber(-2.2, 2.2) * s)
   local fork = base + Vector3.new(0, h * 0.56, 0) + bend
   local top = fork + Vector3.new(0, h * 0.44, 0) + bend * 0.45
   woodSegment("Tronco chorao Sakura", base, fork + Vector3.new(0, 0.3 * s, 0), 1.15 * s, tree, true, barkTone)
   woodSegment("Copa tronco chorao", fork - Vector3.new(0, 0.3 * s, 0), top, 0.72 * s, tree, true, barkTone)
   for rIdx = 1, 2 do
    local ang = rIdx * PI + tr:NextNumber(-0.4, 0.4)
    local rad = Vector3.new(math.cos(ang), 0, math.sin(ang))
    woodSegment("Raiz ribeirinha Sakura", base + rad * 3.1 * s, base + Vector3.new(0, 2.4 * s, 0), 0.38 * s, tree, false, P.barkDark)
   end
   for bIdx = 1, 3 do
    local ang = bIdx * PI * 2 / 3 + tr:NextNumber(-0.25, 0.25)
    local rad = Vector3.new(math.cos(ang), 0, math.sin(ang))
    local tip = fork + rad * (7.2 * s) + Vector3.new(0, h * 0.34, 0)
    woodSegment("Galho chorao Sakura", fork, tip, 0.40 * s, tree, false, barkTone)
    local cf = CFrame.new(tip + Vector3.new(0, 0.9 * s, 0)) * CFrame.Angles(0.10, ang, 0)
    sakuraCanopyFan(cf, 9.0 * s, 2.6 * s, 9.4 * s, cMid, tree, false)
    sakuraBlossomDrape(tip, 6.4 * s, 2.4 * s, cDeep, tree)
    sakuraBlossomDrape(tip + rad * (2.6 * s) - Vector3.new(0, 0.7 * s, 0), 5.6 * s, 2.0 * s, cTop, tree)
   end
   sakuraCanopyFan(CFrame.new(top + Vector3.new(0, 1.3 * s, 0)) * CFrame.Angles(0, tr:NextNumber(0, PI), 0),
    9.6 * s, 2.8 * s, 10.0 * s, cTop, tree, false)
  else
   -- Grove (padrao de floresta com variedade de porte e galhos)
   local h = 21 * s
   local bend = Vector3.new(tr:NextNumber(-2.4, 2.4) * s, 0, tr:NextNumber(-2.4, 2.4) * s)
   local fork = base + Vector3.new(0, h * 0.54, 0) + bend
   local top = fork + Vector3.new(0, h * 0.46, 0) + bend * 0.55
   woodSegment("Tronco Sakura", base, fork + Vector3.new(0, 0.3 * s, 0), 1.15 * s, tree, true, barkTone)
   woodSegment("Tronco superior Sakura", fork - Vector3.new(0, 0.3 * s, 0), top, 0.72 * s, tree, true, barkTone)
   for bIdx = 1, 3 do
    local ang = bIdx * PI * 2 / 3 + tr:NextNumber(-0.35, 0.35)
    local rad = Vector3.new(math.cos(ang), 0, math.sin(ang))
    local tip = fork + rad * (6.8 * s) + Vector3.new(0, h * (0.28 + bIdx * 0.06), 0)
    if bIdx <= 2 then
     woodSegment("Galho Sakura", fork, tip, 0.40 * s, tree, false, barkTone)
    end
    local cf = CFrame.new(tip + Vector3.new(0, 1.0 * s, 0))
     * CFrame.Angles(tr:NextNumber(-0.10, 0.10), ang, tr:NextNumber(-0.10, 0.10))
    sakuraCanopyFan(cf, 9.2 * s, 2.6 * s, 9.6 * s, if bIdx == 1 then cDeep else cMid, tree, false)
   end
   sakuraCanopyFan(CFrame.new(top + Vector3.new(0, 1.3 * s, 0)) * CFrame.Angles(0, tr:NextNumber(0, PI), 0),
    10.0 * s, 2.9 * s, 10.4 * s, cTop, tree, true)
  end

  if gNormal.Y < 0.96 then
   -- Pequeno reforco de raiz no lado mais baixo em encostas
   woodSegment("Ancoragem natural de raiz", base - Vector3.new(0, 0.8, 0), base + Vector3.new(0, 2.2 * s, 0), 0.75 * s, tree, false, P.barkDark)
  end

  authoredTrees += 1
  for _, partObj in ipairs(tree:GetDescendants()) do
   if partObj:IsA("BasePart") then
    partObj:SetAttribute("BlenderVisualProxy", true)
   end
  end
  if authoredTrees % 10 == 0 then task.wait() end
  return tree
 end

 -- Posicionamento deterministico com prevencao de sobreposicao de troncos (contrato QA preservado)
 local meshTreeSites = {}
 local forestTreeSites = {}
 local treeSitesRelocated = 0
 local treeSitesRejected = 0

 local function isTreeSiteClear(x, z, s)
  if x < -485 or x > 485 or z < -605 or z > 410 or reservedSite(x, z, 5) then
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

 local function recordTreeSite(sites, x, z, s, archetype, paletteIdx)
  if isTreeSiteClear(x, z, s) then
   table.insert(sites, {x = x, z = z, s = s, archetype = archetype, paletteIdx = paletteIdx})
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
     table.insert(sites, {x = nx, z = nz, s = s, archetype = archetype, paletteIdx = paletteIdx})
     treeSitesRelocated += 1
     return
    end
   end
  end
  treeSitesRejected += 1
 end

 local function plantOrReserve(x, z, s, archetype, paletteIdx)
  if reservedSite(x, z, 5) then return end
  local path = pathX(z)
  local offset = x - path
  if z > -246 and z < 34 and math.abs(offset) < 26 then
   x = path + (if offset >= 0 then 1 else -1) * (26 + rng:NextNumber(0, 8))
  end
  recordTreeSite(forestTreeSites, x, z, s, archetype or "Grove", paletteIdx or 1)
 end

 -- 1) Corredor principal e clareira de chegada com Sakuras arqueadas (24 exemplares)
 for row = 0, 14 do
  local z = 30 - row * 18.5
  for _, side in ipairs({-1, 1}) do
   local width = rng:NextNumber(21, 33)
   local x = pathX(z) + side * width
   local treeZ = z + rng:NextNumber(-5, 5)
   local scale = rng:NextNumber(1.15, 1.65)
   local arch = if (row + (if side == 1 then 1 else 0)) % 3 ~= 0 then "Arching" else "Grove"
   plantOrReserve(x, treeZ, scale, arch, (row + (if side == 1 then 1 else 2)) % 3 + 1)
  end
 end

 -- 2) Bosques densos nas colinas laterais, Clareira Leste e Vale Secreto Sudoeste (~56 exemplares)
 for i = 1, 78 do
  local x = rng:NextNumber(-430, 430)
  local z = rng:NextNumber(-440, 320)
  local nearPath = math.abs(x - pathX(z)) < 21 and z > -300 and z < 40
  local nearRiver = z > -325 and math.abs(x - riverX(z)) < 25
  local nearLake = ((x + 84)^2 + (z + 151)^2) < 34^2
  local nearOverlook = ((x - outlookCenter.X)^2 + (z - outlookCenter.Z)^2) < 26^2
  local nearEast = ((x - eastCenter.X)^2 + (z - eastCenter.Z)^2) < 24^2
  local nearHollow = ((x - hollowCenter.X)^2 + (z - hollowCenter.Z)^2) < 18^2
  if not nearPath and not nearRiver and not nearLake and not nearOverlook and not nearEast and not nearHollow
   and (x * x + (z + 110) * (z + 110)) > 900 then
   plantOrReserve(x, z, rng:NextNumber(0.88, 1.55), "Grove", i % 3 + 1)
  end
 end

 world:SetAttribute("RelocatedProceduralTreeSites", treeSitesRelocated)
 world:SetAttribute("RejectedProceduralTreeSites", treeSitesRejected)

 -- 3) Paisagem ribeirinha, Lago do Reflexo e Vale Secreto com Sakuras choronas (~18 exemplares)
 local weepingSpots = {
  {78, 62, 1.32}, {92, 16, 1.15}, {76, -28, 1.38}, {86, -142, 1.34},
  {102, -206, 1.24}, {154, -264, 1.36}, {166, -122, 1.28}, {172, -46, 1.22},
  {-112, -138, 1.35}, {-114, -172, 1.25}, {-74, -184, 1.30}, {-54, -176, 1.18},
  {waterfallPos.X - 32, waterfallPos.Z + 12, 1.4}, {waterfallPos.X + 34, waterfallPos.Z + 8, 1.35},
  {hollowCenter.X - 24, hollowCenter.Z - 14, 1.28}, {hollowCenter.X + 22, hollowCenter.Z + 18, 1.22},
 }
 for idx, entry in ipairs(weepingSpots) do
  recordTreeSite(forestTreeSites, entry[1], entry[2], entry[3], "Weeping", idx % 3 + 1)
 end

 -- 3b) Enquadramento monumental de chegada (1o plano perto do spawn) e bosquetes de encosta (2o plano)
 for _, fg in ipairs({
  {pathX(16) - 20.5, 16, 1.48, "Arching", 1},
  {pathX(16) + 20.5, 16, 1.54, "Arching", 2},
  {pathX(-210) - 42, -210, 1.52, "Grove", 1},
  {pathX(-210) + 42, -210, 1.46, "Grove", 3},
  {center.X - 66, center.Z - 26, 1.58, "Grove", 2},
  {center.X + 68, center.Z - 22, 1.52, "Grove", 1},
  {-155, -245, 1.42, "Grove", 2},
  {185, -240, 1.44, "Grove", 3},
  {-260, -140, 1.50, "Grove", 1},
  {280, -110, 1.48, "Grove", 2},
 }) do
  recordTreeSite(forestTreeSites, fg[1], fg[2], fg[3], fg[4], fg[5])
 end

 -- 4) Bosque de horizonte nas cristas altas (3o plano profundo, ~48 exemplares)
 local horizon = group("Bosque de horizonte")
 for i = 0, 47 do
  local angle = i * 2 * PI / 48
  local x = math.cos(angle) * 435
  local z = -100 + math.sin(angle) * 480
  if z < -325 or math.abs(x - riverX(z)) > 36 then
   table.insert(forestTreeSites, {x = x, z = z, s = 1.72 + (i % 4) * 0.25, archetype = "Horizon", paletteIdx = i % 3 + 1, horizon = true})
  end
 end

 -- Plantar todas as arvores autorais Sakura nos sitios validados
 local totalPlantedTrees = 0
 for _, site in ipairs(forestTreeSites) do
  local targetFolder = if site.horizon then horizon else props
  local created = buildSakuraTree(site.x, site.z, site.s, targetFolder, site.archetype, site.paletteIdx)
  if created then totalPlantedTrees += 1 end
 end

 -- 5) Grande Sakura das Memorias (Arvore Ancestral Heroica em Z = -281)
 local heroFolder = group("Arvore da Primeira Memoria")
 local heroGroundY = terrainGroundAt(center.X, center.Z)
 local heroBase = Vector3.new(center.X, heroGroundY - 0.6, center.Z)
 local heroModel = Instance.new("Model")
 heroModel.Name = "Grande Sakura das Memorias"
 heroModel:SetAttribute("AuthoredTree", true)
 heroModel:SetAttribute("SakuraArchetype", "Hero")
 heroModel:SetAttribute("TreeBasePos", Vector3.new(center.X, heroGroundY, center.Z))
 heroModel:SetAttribute("TreeScale", 1.0)
 heroModel:SetAttribute("TreeYaw", 0.22)
 heroModel:SetAttribute("PaletteIdx", 1)
 heroModel.Parent = heroFolder

 -- Nucleo solido em duas camadas + nervuras sulcadas + raizes monumentais + almofadas de petalas
 local heroCore = woodSegment("Cerne antigo", heroBase, heroBase + Vector3.new(0, 22, 0), 4.8, heroModel, true, P.barkDark)
 heroCore.CastShadow = true
 local heroUpperCore = woodSegment("Cerne antigo superior", heroBase + Vector3.new(0, 20.5, 0), heroBase + Vector3.new(0, 38, 0), 3.3, heroModel, true, P.bark)
 heroUpperCore.CastShadow = true
 for rib = 1, 6 do
  local a = rib * PI / 3
  local offset = Vector3.new(math.cos(a) * 3.2, 0, math.sin(a) * 3.2)
  woodSegment("Nervura ancestral", heroBase + offset, heroBase + offset * 0.55 + Vector3.new(0, 33, 0), 1.65, heroModel, false, P.bark)
  -- Raizes expostas estendidas ate o chao
  local rootMid = heroBase + Vector3.new(math.cos(a) * 9.5, 4.4, math.sin(a) * 9.5)
  local rootEnd = heroBase + Vector3.new(math.cos(a) * 17.0, 0.2, math.sin(a) * 17.0)
  woodSegment("Raiz monumental", heroBase + Vector3.new(0, 8.8, 0), rootMid, 1.48, heroModel, true, P.barkDark)
  woodSegment("Ponta de raiz", rootMid - Vector3.new(math.cos(a) * 0.4, 0.1, math.sin(a) * 0.4), rootEnd, 0.82, heroModel, false, P.bark)
  local petalPos = heroBase + Vector3.new(math.cos(a + 0.26) * 8.4, 0.82, math.sin(a + 0.26) * 8.4)
  sakuraCushion("Tapete floral de raiz", CFrame.new(petalPos) * CFrame.Angles(0, a, 0), 5.6, 0.28, 4.4,
   if rib % 2 == 0 then P.sakuraMid else P.sakuraBright, heroModel, false)
 end

 -- 7 grandes bracos ancestrais em 3 segmentos curvos ascendentes + sub-galhos + pingentes luminosos
 for bIdx = 1, 7 do
  local a = (bIdx - 1) * 2 * PI / 7 + 0.18
  local rad = Vector3.new(math.cos(a), 0, math.sin(a))
  local startPt = heroBase + Vector3.new(0, 27 + (bIdx % 3) * 2.5, 0)
  local midPt = heroBase + rad * (14 + (bIdx % 2) * 2.5) + Vector3.new(0, 39 + (bIdx % 3) * 2, 0)
  local elbowPt = heroBase + rad * (23 + (bIdx % 2) * 3) + Vector3.new(0, 45 + (bIdx % 3) * 2.5, 0)
  local tipPt = heroBase + rad * (29 + (bIdx % 2) * 3.5) + Vector3.new(0, 52 + (bIdx % 3) * 2.5, 0)
  woodSegment("Braco ancestral", startPt, midPt, 1.78, heroModel, false, P.bark)
  woodSegment("Braco ancestral", midPt - rad * 0.4, elbowPt, 1.24, heroModel, false, P.barkLight)
  woodSegment("Braco ancestral", elbowPt - rad * 0.3, tipPt, 0.84, heroModel, false, P.barkLight)

  for sub = -1, 1, 2 do
   local subAng = a + sub * 0.46
   local subRad = Vector3.new(math.cos(subAng), 0, math.sin(subAng))
   local subTip = midPt + subRad * 13.5 + Vector3.new(0, 10.5, 0)
   woodSegment("Ramo secundario ancestral", midPt, subTip, 0.65, heroModel, false, P.barkLight)
   sakuraCanopyFan(CFrame.new(subTip + Vector3.new(0, 2.2, 0)) * CFrame.Angles(0.08, subAng, 0),
    15.5, 3.8, 17.5, if sub == 1 then P.sakuraMid else P.sakuraDeep, heroModel, true)
  end

  sakuraCanopyFan(CFrame.new(tipPt + Vector3.new(0, 2.6, 0)) * CFrame.Angles(0.06, a, 0),
   18.5, 4.4, 20.5, P.sakuraBright, heroModel, true)
  sakuraCanopyFan(CFrame.new(tipPt + Vector3.new(0, 5.4, 0)) * CFrame.Angles(-0.06, a + 0.5, 0),
   14.5, 3.6, 16.0, P.sakuraPale, heroModel, false)
  sakuraBlossomDrape(tipPt - Vector3.new(0, 1.0, 0), 10.2, 4.2, P.sakuraMid, heroModel)
  sakuraBlossomDrape(elbowPt + rad * 2.2, 8.6, 3.6, P.sakuraDeep, heroModel)
  local charm = part("Amuleto cristalino ancestral", Vector3.new(0.45, 1.7, 0.45),
   CFrame.new(elbowPt - Vector3.new(0, 5.2, 0)) * CFrame.Angles(0, a, 0),
   P.lanternCrystal, Enum.Material.Neon, heroModel)
  charm.Transparency = 0.12
  optimizeDecorativeMesh(charm, false)
 end

 -- Cume luminoso da Grande Sakura (~64 studs de altura)
 sakuraCanopyFan(CFrame.new(heroBase + Vector3.new(0, 56, 0)) * CFrame.Angles(0, 0.4, 0), 26.5, 5.4, 27.5, P.sakuraBright, heroModel, true)
 sakuraCanopyFan(CFrame.new(heroBase + Vector3.new(0, 61.2, 0)) * CFrame.Angles(0, 1.5, 0), 20.5, 4.4, 21.5, P.sakuraPale, heroModel, false)
 for _, partObj in ipairs(heroModel:GetDescendants()) do
  if partObj:IsA("BasePart") and partObj.Name ~= "Amuleto cristalino ancestral" and partObj.Name ~= "Tapete floral de raiz" then
   partObj:SetAttribute("BlenderVisualProxy", true)
  end
 end
 totalPlantedTrees += 1

 world:SetAttribute("AssetSource", "AuthoredSakura")
 world:SetAttribute("SyntyLoadSucceeded", false)
 world:SetAttribute("SyntyIntegrationSucceeded", false)
 world:SetAttribute("ForestPackLoadSucceeded", false)
 world:SetAttribute("ForestPackIntegrationSucceeded", false)
 world:SetAttribute("ForestTreePlacementFailures", 0)
 world:SetAttribute("ForestTreeFirstPlacementError", "")
 world:SetAttribute("ForestMeshTrees", 0)
 world:SetAttribute("ReservedTreeSites", totalPlantedTrees)
 world:SetAttribute("FulfilledTreeSites", totalPlantedTrees)
 world:SetAttribute("VisualTreePolicy", "Authored Sakura Forest")
 world:SetAttribute("PremiumTreeSites", 0)
 world:SetAttribute("HeroUsesMeshOnly", false)

 -- Estrato autoral permanente: samambaias esmeralda/turquesa, capins e tapetes de petalas
 local understory = group("Sub-bosque autoral permanente")
 local groundParams = RaycastParams.new()
 groundParams.FilterType = Enum.RaycastFilterType.Include
 groundParams.FilterDescendantsInstances = {terrain}
 groundParams.IgnoreWater = true

 local plantRng = Random.new(330067)
 local undergrowthCount = 0

 local function groundPlant(x, z, kind)
  if inWalkway(x, z, -1) then return false end
  local hit = Workspace:Raycast(Vector3.new(x, 90, z), Vector3.new(0, -150, 0), groundParams)
  if not hit or hit.Material == Enum.Material.Water or hit.Position.Y < -0.5 or hit.Normal.Y < 0.76 then
   return false
  end
  local normal = hit.Normal
  local right = Vector3.new(0, 0, 1):Cross(normal).Unit
  local back = right:Cross(normal).Unit
  local base = CFrame.fromMatrix(hit.Position + normal * 0.06, right, normal, back)
  local scale = plantRng:NextNumber(0.85, 1.45)
  local isGlow = (kind == "glowFern")
  local bladeCount = if kind == "fern" or isGlow then 4 else 3
  local propYaw = plantRng:NextNumber(0, PI * 2)
  for j = 1, bladeCount do
   local a = j * (PI * 2 / bladeCount) + plantRng:NextNumber(0, 0.45)
   local pose = base * CFrame.Angles(0, a, 0) * CFrame.new(0, 0.48 * scale, 0.72 * scale) * CFrame.Angles(-0.58, 0, 0)
   local tint = if isGlow then (if j % 2 == 0 then P.cyanGlow else P.cyanDeep)
    elseif j % 2 == 0 then P.mossLight
    else P.moss
   local mat = if isGlow then Enum.Material.Neon else Enum.Material.Grass
   local leaf = wedge("Folhagem de sub-bosque", Vector3.new(0.52 * scale, 1.48 * scale, 0.88 * scale), pose, tint, mat, understory)
   optimizeDecorativeMesh(leaf, false)
   leaf:SetAttribute("BlenderVisualProxy", true)
   if j == 1 then
    leaf:SetAttribute("PropType", if isGlow then "GlowBloom" else "SakuraFern")
    leaf:SetAttribute("PropBasePos", hit.Position)
    leaf:SetAttribute("PropNormal", normal)
    leaf:SetAttribute("PropScale", if isGlow then scale * 1.3 else scale)
    leaf:SetAttribute("PropYaw", propYaw)
   end
  end
  undergrowthCount += 1
  return true
 end

 -- Tapetes organicos de petalas caidas em aglomerados suaves ao longo da trilha e raizes
 for i = 1, 78 do
  local z = 32 - i * 4.1
  local side = if i % 2 == 0 then 1 else -1
  local x = pathX(z) + side * rng:NextNumber(8.0, 23)
  if not inWalkway(x, z, -2) then
   local hit = Workspace:Raycast(Vector3.new(x, 60, z), Vector3.new(0, -100, 0), groundParams)
   if hit and hit.Material ~= Enum.Material.Water and hit.Normal.Y > 0.78 then
    for sub = 1, 2 do
     local ox = x + (sub - 1.5) * rng:NextNumber(1.1, 2.2)
     local oz = z + (sub - 1.5) * rng:NextNumber(-1.6, 1.6)
     local pColor = if (i + sub) % 5 == 0 then P.sakuraPale elseif (i + sub) % 3 == 0 then P.sakuraMid else P.sakuraBright
     local diam = rng:NextNumber(1.6, 3.2)
     local petal = part("Tapete de petalas Sakura",
      Vector3.new(0.08, diam, diam * rng:NextNumber(0.85, 1.15)),
      CFrame.new(hit.Position + Vector3.new(ox - x, 0.05, oz - z)) * CFrame.Angles(0, rng:NextNumber(0, 2 * PI), PI / 2),
      pColor, Enum.Material.Fabric, details)
     petal.Shape = Enum.PartType.Cylinder
     optimizeDecorativeMesh(petal, false)
    end
   end
  end
 end

 -- Margens da trilha e bosques
 for i = 1, 86 do
  local z = 24 - i * 3.1
  local side = if i % 2 == 0 then 1 else -1
  local x = pathX(z) + side * plantRng:NextNumber(11.5, 25)
  groundPlant(x, z, if i % 3 == 0 then "fern" else "grass")
  if i % 2 == 0 then groundPlant(x + side * 2.8, z + 1.8, "grass") end
 end

 -- Clareiras externas e vale secreto bioluminescente
 for i = 1, 38 do
  local x = plantRng:NextNumber(-400, 400)
  local z = plantRng:NextNumber(-440, 310)
  if not reservedSite(x, z, 6) and (z < -325 or math.abs(x - riverX(z)) > 30) then
   groundPlant(x, z, if i % 4 == 0 then "fern" else "grass")
  end
  if i % 10 == 0 then task.wait() end
 end

 -- Samambaias bioluminescentes ciano/turquesa no Vale Secreto, chegada e perimetro do Santuario
 for i = 1, 14 do
  local ang = i * 2 * PI / 14
  local rad = plantRng:NextNumber(4.5, 18)
  groundPlant(hollowCenter.X + math.cos(ang) * rad, hollowCenter.Z + math.sin(ang) * rad, "glowFern")
 end
 for _, gSpot in ipairs({
  {pathX(12) - 14.5, 12}, {pathX(10) + 14.5, 10}, {pathX(4) - 18.5, 6}, {pathX(-12) + 19.5, -14},
  {pathX(-26) - 15.5, -26}, {pathX(-52) - 19, -52}, {pathX(-92) + 20, -92}, {pathX(-132) - 16, -132},
  {-108, -146}, {-109, -162}, {-92, -130}, {center.X - 31, center.Z + 18}, {center.X + 32, center.Z + 18},
  {center.X - 34, center.Z - 14}, {center.X + 34, center.Z - 12}, {center.X - 18, center.Z + 32},
  {center.X + 18, center.Z + 32},
 }) do
  if not inWalkway(gSpot[1], gSpot[2], 2) then
   groundPlant(gSpot[1], gSpot[2], "glowFern")
  end
 end

 local meadowRng = Random.new(20261116)
 local meadowClusters = 0
 for i = 1, 20 do
  local x = meadowRng:NextNumber(-410, 410)
  local z = meadowRng:NextNumber(-450, 310)
  if not reservedSite(x, z, 12) and (z < -325 or math.abs(x - riverX(z)) > 38) then
   local spread = meadowRng:NextNumber(2.8, 5.2)
   local offsets = {
    {x, z, "fern"},
    {x + spread, z + spread * 0.35, "grass"},
   }
   local planted = 0
   for _, site in ipairs(offsets) do
    local px, pz = site[1], site[2]
    if not reservedSite(px, pz, 7) and not inWalkway(px, pz, 5)
     and (pz < -325 or math.abs(px - riverX(pz)) > 38) then
     if groundPlant(px, pz, site[3]) then planted += 1 end
    end
   end
   if planted > 0 then meadowClusters += 1 end
  end
 end
 world:SetAttribute("MeadowEdgeClusters", meadowClusters)
 world:SetAttribute("ForestUndergrowthModels", undergrowthCount)
 world:SetAttribute("ForestUndergrowthVariants", 4)
 world:SetAttribute("ForestUndergrowthPlacementFailures", 0)
 world:SetAttribute("ForestUndergrowthFirstPlacementError", "")
 world:SetAttribute("ForestUndergrowthLoadStatus", "Placed")
 world:SetAttribute("ForestMeadowPremiumTufts", undergrowthCount)

 -- Rochas cinza-azuladas com musgo nas encostas e clareiras
 local stoneRng = Random.new(20261117)
 local stoneGroups = 0
 local stonePieces = 0
 local stoneCast = RaycastParams.new()
 stoneCast.FilterType = Enum.RaycastFilterType.Include
 stoneCast.FilterDescendantsInstances = {terrain}
 stoneCast.IgnoreWater = true

 for i = 1, 38 do
  local x = stoneRng:NextNumber(-420, 420)
  local z = stoneRng:NextNumber(-480, 320)
  if not reservedSite(x, z, 13) and (z < -325 or math.abs(x - riverX(z)) > 36) then
   local hit = Workspace:Raycast(Vector3.new(x, 85, z), Vector3.new(0, -140, 0), stoneCast)
   if hit and hit.Material ~= Enum.Material.Water and hit.Normal.Y > 0.78 then
    stoneGroups += 1
    local stones = Instance.new("Folder")
    stones.Name = "Afloramento musgoso " .. stoneGroups
    stones.Parent = world
    for j = 1, 3 do
     local angle = stoneRng:NextNumber(0, PI * 2)
     local radius = stoneRng:NextNumber(0.5, 2.4)
     local sx = x + math.cos(angle) * radius
     local sz = z + math.sin(angle) * radius
     local ground = Workspace:Raycast(Vector3.new(sx, 85, sz), Vector3.new(0, -140, 0), stoneCast)
     if ground and ground.Material ~= Enum.Material.Water and ground.Normal.Y > 0.76
      and not reservedSite(sx, sz, 6) and not inWalkway(sx, sz, 5)
      and (sz < -325 or math.abs(sx - riverX(sz)) > 34) then
      local width = stoneRng:NextNumber(1.1, 2.9)
      local height = stoneRng:NextNumber(0.55, 1.45)
      local rock = part("Pedra de xisto", Vector3.new(width, height, width * stoneRng:NextNumber(0.75, 1.35)),
       CFrame.new(sx, ground.Position.Y + height * 0.28, sz) * CFrame.Angles(0, angle, stoneRng:NextNumber(-0.15, 0.15)),
       Color3.fromRGB(88 + ((i + j) % 4) * 7, 94 + ((i + j) % 3) * 7, 118 + ((i + j) % 5) * 6),
       Enum.Material.Slate, stones)
      if width >= 2.1 then
       solidMesh(rock, "Boulder")
      else
       optimizeDecorativeMesh(rock, false)
      end
      rock:SetAttribute("BlenderVisualProxy", true)
      rock:SetAttribute("PropType", "MossyBoulder")
      rock:SetAttribute("PropBasePos", ground.Position)
      rock:SetAttribute("PropNormal", ground.Normal)
      rock:SetAttribute("PropScale", width * 0.45)
      rock:SetAttribute("PropYaw", angle)
      stonePieces += 1
     end
    end
    if #stones:GetChildren() == 0 then
     stones:Destroy()
     stoneGroups -= 1
    end
   end
  end
  if i % 10 == 0 then task.wait() end
 end
 world:SetAttribute("OuterStoneGroups", stoneGroups)
 world:SetAttribute("OuterStonePieces", stonePieces)
 world:SetAttribute("ForestExpansionPatch", "Sakura 3D terrain + authored multi-sector forest")

 -- Aves distantes no ceu (21 pecas leves)
 local skyBirds = group("Aves do horizonte — silhuetas")
 local birdRng = Random.new(804271)
 for i = 1, 7 do
  local z = -310 + i * 74
  local x = (if i % 2 == 0 then -1 else 1) * birdRng:NextNumber(120, 240)
  local y = birdRng:NextNumber(72, 104)
  local facing = CFrame.new(Vector3.new(x, y, z)) * CFrame.Angles(0, birdRng:NextNumber(-PI, PI), 0)
  local wingspan = birdRng:NextNumber(5.5, 8.2)
  local shade = Color3.fromRGB(68, 72, 96)
  local body = part("Ave distante — corpo", Vector3.new(0.45, 0.35, 1.65), facing, shade, Enum.Material.SmoothPlastic, skyBirds)
  optimizeDecorativeMesh(body, false)
  for _, side in {-1, 1} do
   local wing = part("Ave distante — asa", Vector3.new(wingspan * 0.48, 0.16, 0.85),
    facing * CFrame.new(side * wingspan * 0.24, 0.08, 0) * CFrame.Angles(0, side * 0.15, side * 0.13),
    shade, Enum.Material.SmoothPlastic, skyBirds)
   optimizeDecorativeMesh(wing, false)
  end
 end
 world:SetAttribute("SkyBirdCount", 7)

 -- Margens do rio com seixos e capim
 local riverbankStoneCount = 0
 for i = 1, 44 do
  local z = 110 - i * 8
  local side = if i % 2 == 0 then 1 else -1
  local x = riverX(z) + side * 24
  if math.abs(z + 89) > 16 and not reservedSite(x, z, 7)
   and not inWalkway(x, z, 5) and math.abs(x - riverX(z)) > 21 then
   groundPlant(x, z, "grass")
   if i % 3 == 0 then
    local hit = Workspace:Raycast(Vector3.new(x, 40, z), Vector3.new(0, -80, 0), groundParams)
    if hit and hit.Material ~= Enum.Material.Water and hit.Position.Y >= -0.5 and hit.Normal.Y > 0.80 and hit.Position.Y < 4 then
     local rock = orb("Seixo de margem", hit.Position + Vector3.new(0, 0.4, 0), 2.7, P.stone, Enum.Material.Slate, details)
     rock.Size = Vector3.new(3.4, 1.3, 2.3)
     rock.CFrame = rock.CFrame * CFrame.Angles(0, plantRng:NextNumber(-PI, PI), 0)
     optimizeDecorativeMesh(rock, false)
     riverbankStoneCount += 1
    end
   end
  end
 end
 world:SetAttribute("RiverbankGroundedStones", riverbankStoneCount)

 -- Limite fisico recuado da borda do Terrain 1024x1088, oculto atras das cristas e bosque de horizonte
 local horizonBounds = group("Limites do mundo")
 for _, edge in {{0, -618, 980, 2}, {0, 426, 980, 2}, {-492, -96, 2, 1044}, {492, -96, 2, 1044}} do
  local barrier = part("Limite seguro do bosque", Vector3.new(edge[3], 90, edge[4]),
   CFrame.new(edge[1], 36, edge[2]), P.moss, Enum.Material.Grass, horizonBounds)
  barrier.Transparency = 1
  barrier.CastShadow = false
  barrier:SetAttribute("CollisionRole", "Boundary")
 end

 stage("BuildingLandmarks")

 -- Helper para lanternas esculpidas de trilha Sakura (sem PointLight individual)
 local function buildSakuraLantern(pos, yaw, parent)
  local gy = terrainGroundAt(pos.X, pos.Z)
  local basePos = Vector3.new(pos.X, gy, pos.Z)
  local cf = CFrame.new(basePos) * CFrame.Angles(0, yaw, 0)
  local plinth = part("Base da lanterna", Vector3.new(1.7, 0.75, 1.7), cf * CFrame.new(0, 0.38, 0), P.stoneDark, Enum.Material.Slate, parent)
  solidMesh(plinth, "Lantern")
  local plinthStep = part("Degrau da lanterna", Vector3.new(1.15, 0.45, 1.15), cf * CFrame.new(0, 0.95, 0), P.stone, Enum.Material.Slate, parent)
  optimizeDecorativeMesh(plinthStep, false)
  local post = part("Poste da lanterna", Vector3.new(0.52, 7.2, 0.52), cf * CFrame.new(0, 4.4, 0), P.lanternBody, Enum.Material.Metal, parent)
  solidMesh(post, "Lantern")
  local crownRing = part("Coroa da lanterna", Vector3.new(2.2, 0.34, 0.52), cf * CFrame.new(0, 7.9, 0), P.toriiTrim, Enum.Material.Metal, parent)
  optimizeDecorativeMesh(crownRing, false)
  local finialSpire = wedge("Pinaculo da lanterna", Vector3.new(0.45, 1.1, 0.45), cf * CFrame.new(0, 8.6, 0), P.toriiTrim, Enum.Material.Slate, parent)
  optimizeDecorativeMesh(finialSpire, false)
  local arm = part("Braco da lanterna", Vector3.new(0.32, 0.32, 2.3), cf * CFrame.new(0, 7.65, -0.95) * CFrame.Angles(math.rad(-10), 0, 0), P.lanternBody, Enum.Material.Metal, parent)
  optimizeDecorativeMesh(arm, false)
  local cap = part("Capitel da lanterna", Vector3.new(1.35, 0.45, 1.35), cf * CFrame.new(0, 6.85, -1.85), P.toriiTrim, Enum.Material.Slate, parent)
  optimizeDecorativeMesh(cap, false)
  local crystal = orb("Cristal da lanterna Sakura", (cf * CFrame.new(0, 5.95, -1.85)).Position, 0.95, P.lanternCrystal, Enum.Material.Neon, parent)
  crystal.Size = Vector3.new(0.88, 1.28, 0.88)
  crystal.Transparency = 0.14
  optimizeDecorativeMesh(crystal, false)
  for _, side in {-1, 1} do
   local charm = orb("Orbe pendente da lanterna", (cf * CFrame.new(side * 1.0, 7.2, 0)).Position, 0.44, P.sakuraMid, Enum.Material.Neon, parent)
   charm.Transparency = 0.2
   optimizeDecorativeMesh(charm, false)
  end
 end

 -- Portal Torii Sakura de chegada (Z = -8, pilares afastados +/-16.5 studs fora do corredor)
 local toriiX = pathX(-8)
 local toriiCF = CFrame.new(toriiX, 0, -8) * CFrame.Angles(0, math.rad(-4), 0)
 for _, side in {-1, 1} do
  local pPos = toriiCF * CFrame.new(side * 16.5, 0, 0)
  local pGround = terrainGroundAt(pPos.X, pPos.Z)
  local basePedestal = part("Pedestal Torii", Vector3.new(4.4, 2.2, 4.4),
   CFrame.new(pPos.X, pGround + 1.0, pPos.Z), P.stoneDark, Enum.Material.Slate, landmarks)
  solidMesh(basePedestal, "Landmark")
  local collar = part("Anel base Torii", Vector3.new(3.2, 0.85, 3.2),
   CFrame.new(pPos.X, pGround + 2.35, pPos.Z), P.toriiTrim, Enum.Material.Slate, landmarks)
  optimizeDecorativeMesh(collar, false)
  -- Cylinder usa Size.X como comprimento quando rotacionado (0, 0, PI/2)
  local pillar = part("Pilar Torii Sakura", Vector3.new(18.5, 2.3, 2.3),
   CFrame.new(pPos.X, pGround + 10.6, pPos.Z), P.toriiRed, Enum.Material.Wood, landmarks)
  pillar.Shape = Enum.PartType.Cylinder
  pillar.CFrame = CFrame.new(pPos.X, pGround + 10.6, pPos.Z) * CFrame.Angles(0, 0, PI / 2)
  solidMesh(pillar, "Landmark")
  local guardStone = part("Marco lateral Torii", Vector3.new(2.2, 1.4, 2.2),
   (toriiCF * CFrame.new(side * 20.5, pGround + 0.65, 0)), P.stone, Enum.Material.Rock, landmarks)
  solidMesh(guardStone, "Monument")
 end
 local kasagiMain = part("Travessa superior Torii", Vector3.new(42, 1.65, 2.8),
  toriiCF * CFrame.new(0, 19.2, 0), P.toriiTrim, Enum.Material.Wood, landmarks)
 optimizeDecorativeMesh(kasagiMain, true)
 local kasagiTop = part("Cumeeira Torii", Vector3.new(45, 0.95, 3.3),
  toriiCF * CFrame.new(0, 20.3, 0), P.toriiRed, Enum.Material.Slate, landmarks)
 optimizeDecorativeMesh(kasagiTop, false)
 local nukiBeam = part("Travessa inferior Torii", Vector3.new(36, 1.15, 1.5),
  toriiCF * CFrame.new(0, 15.6, 0), P.toriiRed, Enum.Material.Wood, landmarks)
 optimizeDecorativeMesh(nukiBeam, false)
 for _, side in {-1, 1} do
  local wingTip = wedge("Ponta curva Torii", Vector3.new(3.4, 1.8, 4.6),
   toriiCF * CFrame.new(side * 22.4, 20.9, 0) * CFrame.Angles(0, if side == 1 then PI / 2 else -PI / 2, 0),
   P.toriiTrim, Enum.Material.Slate, landmarks)
  optimizeDecorativeMesh(wingTip, false)
  local strut = part("Esteio do Torii", Vector3.new(0.85, 3.0, 0.95),
   toriiCF * CFrame.new(side * 8.5, 17.4, 0), P.toriiRed, Enum.Material.Wood, landmarks)
  optimizeDecorativeMesh(strut, false)
 end
 local plaque = part("Placa do Santuario Torii", Vector3.new(2.8, 3.4, 0.8),
  toriiCF * CFrame.new(0, 17.4, 0), P.stoneDark, Enum.Material.Slate, landmarks)
 optimizeDecorativeMesh(plaque, false)
 local plaqueGlyph = part("Runa Torii", Vector3.new(1.5, 2.2, 0.9),
  toriiCF * CFrame.new(0, 17.4, 0), P.lanternCrystal, Enum.Material.Neon, landmarks)
 optimizeDecorativeMesh(plaqueGlyph, false)

 -- 14 Lanternas Sakura ao longo da trilha principal, ponte e santuario (fora dos corredores)
 local lanternSpecs = {
  {pathX(4) - 15.5, 4, -PI * 0.5},
  {pathX(-32) + 15.5, -32, PI * 0.5},
  {pathX(-68) - 15.5, -68, -PI * 0.5},
  {pathX(-110) + 15.5, -110, PI * 0.5},
  {pathX(-148) + 15.5, -148, PI * 0.5},
  {pathX(-186) - 15.5, -186, -PI * 0.5},
  {pathX(-224) + 15.5, -224, PI * 0.5},
  {97, -96.5, 0},
  {97, -81.5, PI},
  {167, -96.5, 0},
  {167, -81.5, PI},
  {center.X - 24, center.Z + 38, -PI * 0.35},
  {center.X + 24, center.Z + 38, PI * 0.35},
  {eastCenter.X - 16, eastCenter.Z + 12, -PI * 0.25},
 }
 for _, lSpec in ipairs(lanternSpecs) do
  buildSakuraLantern(Vector3.new(lSpec[1], 0, lSpec[2]), lSpec[3], landmarks)
 end
 world:SetAttribute("SakuraLanternCount", #lanternSpecs)

 -- Circulo de pedras cerimoniais ao redor da Grande Sakura
 for i = 1, 12 do
  local a = (i / 12) * 2 * PI
  local r = 39
  local pos = center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
  if inWalkway(pos.X, pos.Z, 4) then continue end
  local gy = terrainGroundAt(pos.X, pos.Z)
  local stone = part("Pedra do circulo antigo", Vector3.new(4, 7.5, 5),
   CFrame.new(pos.X, gy + 3.4, pos.Z) * CFrame.Angles(0, a, rng:NextNumber(-0.08, 0.08)),
   P.stone, Enum.Material.Rock, landmarks)
  solidMesh(stone, "Monument")
  if i % 3 == 0 then
   local rune = part("Gravura iluminada", Vector3.new(0.4, 3.2, 3.0),
    stone.CFrame * CFrame.new(2.2, 0, 0), P.rune, Enum.Material.Neon, landmarks)
   optimizeDecorativeMesh(rune, false)
  end
 end

 -- Pedras musgosas na clareira lateral
 for i = 1, 8 do
  local x = pathX(-105) + (if i % 2 == 0 then 1 else -1) * rng:NextNumber(16, 24)
  local z = -100 + rng:NextNumber(-18, 18)
  if inWalkway(x, z, 4) then continue end
  local gy = terrainGroundAt(x, z)
  local rock = orb("Pedra coberta de musgo", Vector3.new(x, gy + 0.8, z),
   rng:NextNumber(3, 6.5), P.stone, Enum.Material.Slate, details)
  rock.Size = Vector3.new(rock.Size.X, 2.2, rock.Size.Z)
  optimizeDecorativeMesh(rock, false)
 end

 -- Ponte de madeira antiga perpendicular ao rio (tabuleiro continuo Y = +0.25)
 local bridge = part("Ponte de madeira antiga", Vector3.new(12, 1.2, 64),
  CFrame.new(132, -0.35, -89) * CFrame.Angles(0, PI / 2, 0), P.woodBridge, Enum.Material.WoodPlanks, landmarks)
 bridge:SetAttribute("CollisionRole", "Bridge")
 for _, side in ipairs({-1, 1}) do
  local rail = part("Corrimao da ponte", Vector3.new(64, 0.65, 0.65),
   CFrame.new(132, 3, -89 + side * 5.8), P.woodDark, Enum.Material.Wood, landmarks)
  solidMesh(rail, "BridgeRail")
  for i = 0, 8 do
   local post = part("Pilar da ponte", Vector3.new(0.8, 6, 0.8),
    CFrame.new(100 + i * 8, 0, -89 + side * 5.8), P.woodDark, Enum.Material.Wood, landmarks)
   solidMesh(post, "BridgePost")
  end
 end
 for i = 0, 14 do
  local x = 103 + i * 4.15
  local board = part("Tabua envelhecida da ponte", Vector3.new(3.86, 0.16, 11.4),
   CFrame.new(x, 0.34, -89), if i % 4 == 0 then P.woodDark else P.woodBridge,
   Enum.Material.WoodPlanks, landmarks)
  optimizeDecorativeMesh(board, false)
 end
 for _, side in ipairs({-1, 1}) do
  for i = 0, 7 do
   local x = 100 + i * 8
   local z = -89 + side * 5.8
   local brace = between("Escora diagonal da ponte",
    Vector3.new(x, 0.4, z), Vector3.new(x + 4, 2.65, z), 0.34, P.woodDark, Enum.Material.Wood, landmarks)
   optimizeDecorativeMesh(brace, false)
  end
 end
 world:SetAttribute("BridgeArtPass", "15 deck boards + 16 diagonal braces; collision unchanged")

 -- Somente alguns detalhes de brilho autorais: flores e cogumelos bioluminescentes ancorados ao solo.
 local flowerRng = Random.new(340217)
 local groundedFlowers = 0
 local skippedFlowers = 0
 for i = 1, 36 do
  local z = flowerRng:NextNumber(-292, 40)
  local side = if i % 2 == 0 then 1 else -1
  local x = pathX(z) + side * flowerRng:NextNumber(17, 58)
  if reservedSite(x, z, 3) then skippedFlowers += 1; continue end
  local hit = Workspace:Raycast(Vector3.new(x, 75, z), Vector3.new(0, -130, 0), groundParams)
  if not hit or hit.Material == Enum.Material.Water or hit.Normal.Y < 0.80
   or hit.Position.Y < -0.45 or hit.Position.Y > 6 then
   skippedFlowers += 1; continue
  end
  local soil = hit.Position.Y
  local kind = i % 7
  if kind == 0 then
   local size = flowerRng:NextNumber(0.85, 1.15)
   local stem = part("Haste de flor", Vector3.new(0.18, 1.7, 0.18),
    CFrame.new(x, soil + 0.85, z), P.mossLight, Enum.Material.Grass, details)
   optimizeDecorativeMesh(stem, false)
   for petalIndex = 1, 5 do
    local angle = (petalIndex - 1) * 2 * PI / 5
    local petal = part("Petala da memoria", Vector3.new(0.65 * size, 0.12, 1.15 * size),
     CFrame.new(x + math.sin(angle) * 0.45 * size, soil + 1.72, z + math.cos(angle) * 0.45 * size)
      * CFrame.Angles(0, angle, math.rad(16)),
     if petalIndex % 2 == 0 then P.flower else P.sakuraPale, Enum.Material.SmoothPlastic, details)
    optimizeDecorativeMesh(petal, false)
   end
   local heart = orb("Miolo da memoria", Vector3.new(x, soil + 1.78, z), 0.38 * size, P.firefly,
    Enum.Material.SmoothPlastic, details)
   optimizeDecorativeMesh(heart, false)
  elseif kind == 1 then
   local stem = part("Pe do cogumelo", Vector3.new(0.32, 0.75, 0.32),
    CFrame.new(x, soil + 0.38, z), P.stone, Enum.Material.SmoothPlastic, details)
   optimizeDecorativeMesh(stem, false)
   local cap = orb("Chapeu do cogumelo", Vector3.new(x, soil + 0.82, z), 1.35, P.blue,
    Enum.Material.SmoothPlastic, details)
   cap.Size = Vector3.new(1.35, 0.34, 1.35)
   optimizeDecorativeMesh(cap, false)
   local glow = orb("Nucleo bioluminescente", Vector3.new(x, soil + 0.77, z), 0.26, P.cyanGlow,
    Enum.Material.Neon, details)
   optimizeDecorativeMesh(glow, false)
  else
   local tint = if i % 3 == 0 then P.flower else P.cyanGlow
   for petalIndex = 1, 3 do
    local angle = (petalIndex - 1) * 2 * PI / 3
    local petal = part("Flor silvestre discreta", Vector3.new(0.27, 0.09, 0.55),
     CFrame.new(x + math.sin(angle) * 0.16, soil + 0.22, z + math.cos(angle) * 0.16)
      * CFrame.Angles(0, angle, math.rad(9)), tint, Enum.Material.SmoothPlastic, details)
    optimizeDecorativeMesh(petal, false)
   end
  end
  groundedFlowers += 1
 end
 world:SetAttribute("GroundedDecorativePlants", groundedFlowers)
 world:SetAttribute("SkippedDecorativePlantSites", skippedFlowers)

 -- Capitulo visual: ruinas antigas cobertas por musgo
 local relics = group("Ruinas da antiga floresta")
 local function stoneColumn(name, x, z, height, tilt)
  local gy = terrainGroundAt(x, z)
  local col = part(name, Vector3.new(4.4, height, 4.4),
   CFrame.new(x, gy + height * 0.5 + 0.4, z) * CFrame.Angles(tilt, 0, tilt * 0.44),
   P.stone, Enum.Material.Rock, relics)
  solidMesh(col, "Ruin")
  local crest = part("Capitel esculpido", Vector3.new(6.5, 1.25, 6.5),
   col.CFrame * CFrame.new(0, height * 0.5 + 0.4, 0), P.stoneDark, Enum.Material.Slate, relics)
  optimizeDecorativeMesh(crest, false)
 end

 stoneColumn("Sentinela esquecida", pathX(-38) - 16.5, -39, 9, math.rad(-5))
 stoneColumn("Sentinela esquecida", pathX(-63) + 18, -61, 11, math.rad(6))
 stoneColumn("Sentinela quebrada", pathX(-168) - 17, -166, 6, math.rad(-13))
 stoneColumn("Pilar do santuario", center.X - 27, center.Z + 25, 20, math.rad(2))
 stoneColumn("Pilar do santuario", center.X + 28, center.Z + 25, 16, math.rad(-4))
 local fallen = between("Travessa tombada",
  Vector3.new(center.X - 38, 1.0, center.Z + 18), Vector3.new(center.X - 22, 0.9, center.Z + 8),
  2.6, P.stoneDark, Enum.Material.Slate, relics)
 optimizeDecorativeMesh(fallen, false)

 local ruinRng = Random.new(67173)
 local ruinMoss = group("Musgo e fragmentos das ruinas")
 local ruinGround = RaycastParams.new()
 ruinGround.FilterType = Enum.RaycastFilterType.Include
 ruinGround.FilterDescendantsInstances = {terrain}
 ruinGround.IgnoreWater = true

 local ruinCenters = {
  Vector2.new(pathX(-38) - 16.5, -39),
  Vector2.new(pathX(-63) + 18, -61),
  Vector2.new(pathX(-168) - 17, -166),
  Vector2.new(center.X - 27, center.Z + 25),
  Vector2.new(center.X + 28, center.Z + 25),
 }
 local ruinFragments = 0
 local ruinMossPatches = 0
 for _, site in ipairs(ruinCenters) do
  for j = 1, 9 do
   local angle = (j / 9) * PI * 2 + ruinRng:NextNumber(-0.16, 0.16)
   local radius = ruinRng:NextNumber(5.8, 12.5)
   local x = site.X + math.cos(angle) * radius
   local z = site.Y + math.sin(angle) * radius
   if not inWalkway(x, z, 5) and math.abs(x - riverX(z)) > 29 and ((x + 84)^2 + (z + 151)^2) > 27^2 then
    local hit = Workspace:Raycast(Vector3.new(x, 24, z), Vector3.new(0, -48, 0), ruinGround)
    if hit and hit.Normal.Y > 0.8 and math.abs(hit.Position.Y) < 3 then
     local ground = hit.Position.Y
     if j % 3 == 0 then
      local slab = part("Fragmento de capitel coberto",
       Vector3.new(ruinRng:NextNumber(2.4, 4.2), 0.65, ruinRng:NextNumber(1.8, 3.4)),
       CFrame.new(x, ground + 0.24, z) * CFrame.Angles(0, angle, ruinRng:NextNumber(-0.12, 0.12)),
       P.stone, Enum.Material.Slate, ruinMoss)
      optimizeDecorativeMesh(slab, false)
      ruinFragments += 1
     else
      local patch = part("Musgo rasteiro das ruinas",
       Vector3.new(ruinRng:NextNumber(1.8, 3.8), 0.12, ruinRng:NextNumber(2.2, 4.8)),
       CFrame.new(x, ground + 0.08, z) * CFrame.Angles(0, angle, 0),
       if j % 2 == 0 then P.mossLight else P.moss, Enum.Material.Grass, ruinMoss)
      optimizeDecorativeMesh(patch, false)
      ruinMossPatches += 1
     end
    end
   end
  end
 end
 world:SetAttribute("RuinMossPatches", ruinMossPatches)
 world:SetAttribute("RuinStoneFragments", ruinFragments)

 -- Raizes fossilizadas junto as margens da trilha
 for i = 1, 12 do
  local z = -18 - i * 21
  local dir = if i % 2 == 0 then 1 else -1
  local x = pathX(z) + dir * (17 + rng:NextNumber(0, 8))
  local gy = terrainGroundAt(x, z)
  local a = Vector3.new(x, gy + 0.8, z - 3)
  local b = Vector3.new(x + dir * 7, gy + 1.5, z + 3)
  local root = between("Raiz fossilizada", a, b, 1.7, P.barkDark, Enum.Material.Wood, details)
  optimizeDecorativeMesh(root, false)
 end

 -- Lago do Reflexo: pedras, obelisco, nenufares, juncos e barco artesanal
 local reflection = group("Lago do Reflexo — recanto nostalgico")
 local poolCenter = Vector3.new(-84, 0, -151)
 for i = 1, 13 do
  local angle = i * 2 * PI / 13
  local r = 20 + rng:NextNumber(-2.6, 2.6)
  local x = poolCenter.X + math.cos(angle) * r
  local z = poolCenter.Z + math.sin(angle) * r
  if inWalkway(x, z, 3) then continue end
  local boulder = orb("Pedra de margem antiga", Vector3.new(x, 0.8, z),
   rng:NextNumber(3, 6), P.stone, Enum.Material.Rock, reflection)
  boulder.Size = Vector3.new(boulder.Size.X, 2.4, boulder.Size.Z)
  optimizeDecorativeMesh(boulder, false)
 end
 local obelisk = part("Marco das aguas esquecidas", Vector3.new(4.8, 16, 4.5),
  CFrame.new(-101, 8, -164) * CFrame.Angles(0, 0.35, math.rad(-5)), P.stoneDark, Enum.Material.Slate, reflection)
 solidMesh(obelisk, "Monument")
 local sigil = part("Runa de agua silenciosa", Vector3.new(0.25, 9.3, 2.6),
  obelisk.CFrame * CFrame.new(2.5, 0, 0), P.cyanGlow, Enum.Material.Neon, reflection)
 sigil.Transparency = 0.34
 optimizeDecorativeMesh(sigil, false)

 local waterSurfaceY = -4.0
 for i = 1, 7 do
  local ang = (i / 7) * PI * 2
  local radius = 6 + (i % 3) * 3
  local leaf = orb("Nenufar de memoria",
   Vector3.new(poolCenter.X + math.cos(ang) * radius, waterSurfaceY + 0.08, poolCenter.Z + math.sin(ang) * radius),
   3.7, P.mossLight, Enum.Material.Grass, reflection)
  leaf.Size = Vector3.new(leaf.Size.X, 0.2, leaf.Size.Z)
  optimizeDecorativeMesh(leaf, false)
  if i % 2 == 1 then
   local blossom = Vector3.new(leaf.Position.X, waterSurfaceY + 0.34, leaf.Position.Z)
   for petalIndex = 1, 4 do
    local angle = petalIndex * 2 * PI / 4 + i * 0.37
    local petal = part("Petala de nenufar", Vector3.new(0.62, 0.14, 1.12),
     CFrame.new(blossom + Vector3.new(math.cos(angle) * 0.38, 0, math.sin(angle) * 0.38))
      * CFrame.Angles(0, -angle + PI / 2, math.rad(9)),
     if i % 4 == 1 then P.sakuraBright else Color3.fromRGB(246, 226, 232), Enum.Material.SmoothPlastic, reflection)
    optimizeDecorativeMesh(petal, false)
   end
   local heart = orb("Miolo dourado do nenufar", blossom + Vector3.new(0, 0.08, 0),
    0.34, P.rune, Enum.Material.SmoothPlastic, reflection)
   optimizeDecorativeMesh(heart, false)
  end
 end
 reflection:SetAttribute("AuthoredWaterLilyBlooms", 4)
 reflection:SetAttribute("WaterLilyDecorativeParts", 20)

 local lakeReedCount = 0
 for cluster = 1, 12 do
  local angle = (cluster / 12) * PI * 2 + 0.11
  local shoreRadius = 19.2 + (cluster % 3) * 0.85
  local bx = poolCenter.X + math.cos(angle) * shoreRadius
  local bz = poolCenter.Z + math.sin(angle) * shoreRadius
  if not inWalkway(bx, bz, 3.5) then
   for bladeIdx = 1, 3 do
    local offset = (bladeIdx - 2) * 0.75
    local height = 2.8 + ((cluster + bladeIdx) % 4) * 0.58
    local reed = part("Junco do Lago do Reflexo", Vector3.new(0.18, height, 0.26),
     CFrame.new(bx + offset, 0.35 + height * 0.5, bz + offset * 0.45)
      * CFrame.Angles(math.rad((bladeIdx - 2) * 9), 0, math.rad((cluster % 2 == 0 and 1 or -1) * 7)),
     if bladeIdx == 2 then P.mossLight else P.moss, Enum.Material.Grass, reflection)
    optimizeDecorativeMesh(reed, false)
    lakeReedCount += 1
   end
  end
 end
 world:SetAttribute("LakeReedBlades", lakeReedCount)

 local boatModel = Instance.new("Model")
 boatModel.Name = "Barco de Madeira nas Margens"
 boatModel.Parent = reflection
 local boatCF = CFrame.new(-76.5, waterSurfaceY + 0.22, -144.5) * CFrame.Angles(math.rad(1.5), math.rad(38), math.rad(-2))
 local hullBottom = part("Casco do barco", Vector3.new(3.6, 0.32, 9.4), boatCF, P.woodDark, Enum.Material.WoodPlanks, boatModel)
 optimizeDecorativeMesh(hullBottom, false)
 for _, side in ipairs({-1, 1}) do
  local gunwale = part("Borda lateral do barco", Vector3.new(0.28, 0.85, 9.2),
   boatCF * CFrame.new(side * 1.75, 0.42, 0) * CFrame.Angles(0, 0, side * math.rad(-14)),
   P.woodBridge, Enum.Material.WoodPlanks, boatModel)
  optimizeDecorativeMesh(gunwale, false)
  local prow = wedge("Proa esculpida", Vector3.new(0.32, 0.82, 2.4),
   boatCF * CFrame.new(side * 0.85, 0.40, -5.4) * CFrame.Angles(0, side * math.rad(19), 0),
   P.woodBridge, Enum.Material.WoodPlanks, boatModel)
  optimizeDecorativeMesh(prow, false)
 end
 for benchIndex = -1, 1 do
  local bench = part("Banco de remo", Vector3.new(3.3, 0.18, 0.85),
   boatCF * CFrame.new(0, 0.48, benchIndex * 2.4), P.woodDark, Enum.Material.Wood, boatModel)
  optimizeDecorativeMesh(bench, false)
 end
 local oar = part("Remo repousado", Vector3.new(0.22, 0.14, 6.8),
  boatCF * CFrame.new(0.65, 0.64, 0.4) * CFrame.Angles(math.rad(4), math.rad(14), 0),
  P.woodBridge, Enum.Material.Wood, boatModel)
 optimizeDecorativeMesh(oar, false)
 world:SetAttribute("RowboatLandmarkPresent", true)

 -- Mirante das Estrelas (elevado no platô noroeste, Y ~ +14)
 local outlook = group("Mirante das Estrelas — Santuario Noroeste")
 local outlookGroundY = terrainGroundAt(outlookCenter.X, outlookCenter.Z)
 -- Cylinder usa Size.X como espessura quando rotacionado (0, 0, PI/2)
 local outlookDais = part("Plataforma do mirante", Vector3.new(1.2, 22, 22),
  CFrame.new(outlookCenter.X, outlookGroundY + 0.35, outlookCenter.Z), P.stoneDark, Enum.Material.Slate, outlook)
 outlookDais.Shape = Enum.PartType.Cylinder
 outlookDais.CFrame = CFrame.new(outlookCenter.X, outlookGroundY + 0.35, outlookCenter.Z) * CFrame.Angles(0, 0, PI / 2)
 solidMesh(outlookDais, "Landmark")
 local outlookSeal = part("Selo astral do mirante", Vector3.new(0.14, 11.5, 11.5),
  CFrame.new(outlookCenter.X, outlookGroundY + 0.96, outlookCenter.Z) * CFrame.Angles(0, 0, PI / 2),
  P.lanternCrystal, Enum.Material.Neon, outlook)
 outlookSeal.Shape = Enum.PartType.Cylinder
 outlookSeal.Transparency = 0.58
 optimizeDecorativeMesh(outlookSeal, false)
 for stepIdx = 1, 8 do
  local sx = outlookCenter.X + 12.5 + stepIdx * 4.4
  local sz = outlookCenter.Z + 12.5 + stepIdx * 4.4
  local sy = terrainGroundAt(sx, sz)
  local stepPart = part("Degrau do mirante", Vector3.new(5.4, 0.9, 4.2),
   CFrame.new(sx, sy + 0.28, sz) * CFrame.Angles(0, -PI * 0.25, 0), P.stone, Enum.Material.Slate, outlook)
  solidMesh(stepPart, "Landmark")
 end
 for idx = 1, 6 do
  local ang = (idx / 6) * PI * 2
  local pillarPos = Vector3.new(outlookCenter.X + math.cos(ang) * 14, 0, outlookCenter.Z + math.sin(ang) * 14)
  local py = terrainGroundAt(pillarPos.X, pillarPos.Z)
  local h = 6.2 + (idx % 3) * 2.4
  local pCol = part("Coluna astral do mirante", Vector3.new(2.2, h, 2.2),
   CFrame.new(pillarPos.X, py + h * 0.5, pillarPos.Z) * CFrame.Angles(math.rad((idx % 2 == 0 and 1 or -1) * 4), ang, 0),
   P.stone, Enum.Material.Slate, outlook)
  solidMesh(pCol, "Monument")
  if idx % 2 == 0 then
   local orbCrystal = orb("Cristal de memoria estelar", Vector3.new(pillarPos.X, py + h + 0.8, pillarPos.Z),
    0.95, P.lanternCrystal, Enum.Material.Neon, outlook)
   optimizeDecorativeMesh(orbCrystal, false)
  end
 end

 -- Helper para telhado de pagode em 4 aguas
 local function buildPagodaRoof(namePrefix, centerPos, width, height, color, parent, castShadow)
  local halfSpan = width * 0.25
  local specs = {
   {Vector3.new(0, 0, -halfSpan), 0},
   {Vector3.new(0, 0, halfSpan), PI},
   {Vector3.new(-halfSpan, 0, 0), PI * 0.5},
   {Vector3.new(halfSpan, 0, 0), -PI * 0.5},
  }
  for _, s in ipairs(specs) do
   local slope = wedge(namePrefix, Vector3.new(width, height, width * 0.5),
    CFrame.new(centerPos + s[1]) * CFrame.Angles(0, s[2], 0), color, Enum.Material.Slate, parent)
   slope.CastShadow = castShadow
   optimizeDecorativeMesh(slope, castShadow)
  end
 end

 -- Clareira do Orvalho Dourado e Pavilhao do Santuario Leste (alem da ponte)
 local easternClearing = group("Clareira do Orvalho Dourado — Bosque Leste")
 local eastGroundY = terrainGroundAt(eastCenter.X, eastCenter.Z)
 local shrineFloor = part("Base do pavilhao leste", Vector3.new(18, 1.0, 18),
  CFrame.new(eastCenter.X, eastGroundY + 0.45, eastCenter.Z), P.stoneDark, Enum.Material.Slate, easternClearing)
 solidMesh(shrineFloor, "Landmark")
 local shrineStep = part("Degrau do pavilhao leste", Vector3.new(2.6, 0.55, 8.2),
  CFrame.new(eastCenter.X - 10.2, eastGroundY + 0.24, eastCenter.Z), P.stone, Enum.Material.Slate, easternClearing)
 solidMesh(shrineStep, "Landmark")
 for _, sx in {-6.5, 6.5} do
  for _, sz in {-6.5, 6.5} do
   local post = part("Coluna do pavilhao", Vector3.new(1.1, 10.5, 1.1),
    CFrame.new(eastCenter.X + sx, eastGroundY + 5.8, eastCenter.Z + sz), P.toriiRed, Enum.Material.Wood, easternClearing)
   solidMesh(post, "Landmark")
  end
 end
 local roofLower = part("Telhado inferior pavilhao", Vector3.new(21, 0.9, 21),
  CFrame.new(eastCenter.X, eastGroundY + 11.1, eastCenter.Z), P.toriiTrim, Enum.Material.Slate, easternClearing)
 optimizeDecorativeMesh(roofLower, true)
 buildPagodaRoof("Agua inferior pavilhao", Vector3.new(eastCenter.X, eastGroundY + 12.6, eastCenter.Z), 20.5, 2.2, P.toriiRed, easternClearing, false)
 local roofUpper = part("Telhado superior pavilhao", Vector3.new(14, 0.9, 14),
  CFrame.new(eastCenter.X, eastGroundY + 13.8, eastCenter.Z), P.toriiTrim, Enum.Material.Slate, easternClearing)
 optimizeDecorativeMesh(roofUpper, false)
 buildPagodaRoof("Agua superior pavilhao", Vector3.new(eastCenter.X, eastGroundY + 15.3, eastCenter.Z), 13.5, 2.4, P.toriiRed, easternClearing, false)
 local pavilionFinial = part("Pinaculo do pavilhao", Vector3.new(0.85, 2.4, 0.85),
  CFrame.new(eastCenter.X, eastGroundY + 17.5, eastCenter.Z), P.lanternCrystal, Enum.Material.Neon, easternClearing)
 optimizeDecorativeMesh(pavilionFinial, false)
 local shrineOrb = orb("Orbe do orvalho leste", Vector3.new(eastCenter.X, eastGroundY + 3.2, eastCenter.Z),
  1.6, P.cyanGlow, Enum.Material.Neon, easternClearing)
 shrineOrb.Transparency = 0.15
 optimizeDecorativeMesh(shrineOrb, false)
 for logIdx = 1, 4 do
  local ang = logIdx * 1.57 + 0.3
  local logPos = Vector3.new(eastCenter.X + math.cos(ang) * 16, 0, eastCenter.Z + math.sin(ang) * 16)
  local ly = terrainGroundAt(logPos.X, logPos.Z)
  local fallenLog = part("Tronco musgoso caido", Vector3.new(7.5, 1.45, 1.45),
   CFrame.new(logPos.X, ly + 0.55, logPos.Z) * CFrame.Angles(0, ang, 0),
   P.bark, Enum.Material.Wood, easternClearing)
  fallenLog.Shape = Enum.PartType.Cylinder
  optimizeDecorativeMesh(fallenLog, false)
  fallenLog:SetAttribute("BlenderVisualProxy", true)
  fallenLog:SetAttribute("PropType", "FallenMossyLog")
  fallenLog:SetAttribute("PropBasePos", Vector3.new(logPos.X, ly, logPos.Z))
  fallenLog:SetAttribute("PropNormal", Vector3.new(0, 1, 0))
  fallenLog:SetAttribute("PropScale", 1.0)
  fallenLog:SetAttribute("PropYaw", ang)
  local mossTop = part("Cobertura de musgo antigo", Vector3.new(6.8, 0.22, 1.15),
   CFrame.new(logPos.X, ly + 1.25, logPos.Z) * CFrame.Angles(0, ang, 0),
   P.mossLight, Enum.Material.Grass, easternClearing)
  optimizeDecorativeMesh(mossTop, false)
  mossTop:SetAttribute("BlenderVisualProxy", true)
 end

 -- Cascata das Petalas na nascente norte do rio
 local cascade = group("Cascata das Petalas — Nascente Norte")
 local fallTopY = 25
 for ledge = 1, 3 do
  local ledgeY = 3.5 + ledge * 5.8
  local ledgeRock = part("Degrau rochoso da cascata", Vector3.new(23, 2.8, 5.5),
   CFrame.new(waterfallPos.X, ledgeY, waterfallPos.Z - 19.5 - ledge * 1.1), P.stoneDark, Enum.Material.Rock, cascade)
  optimizeDecorativeMesh(ledgeRock, false)
 end
 for idx = -2, 2 do
  local xOff = idx * 4.2
  local sheet = part("Queda dagua da cascata", Vector3.new(5.2, 30, 1.4),
   CFrame.new(waterfallPos.X + xOff, 10.5, waterfallPos.Z - 14) * CFrame.Angles(math.rad(14), 0, 0),
   P.waterSheet, Enum.Material.Glass, cascade)
  sheet.Transparency = 0.34
  optimizeDecorativeMesh(sheet, false)
  if idx % 2 == 0 then
   local foamStreak = part("Veio de espuma da cascata", Vector3.new(1.8, 29, 0.6),
    CFrame.new(waterfallPos.X + xOff, 10.6, waterfallPos.Z - 13.1) * CFrame.Angles(math.rad(14), 0, 0),
    P.foam, Enum.Material.SmoothPlastic, cascade)
   foamStreak.Transparency = 0.42
   optimizeDecorativeMesh(foamStreak, false)
  end
 end
 for idx = 1, 5 do
  local ang = idx * PI * 2 / 5
  local foam = orb("Espuma da cascata", Vector3.new(waterfallPos.X + math.cos(ang) * 6.5, waterSurfaceY + 0.16, waterfallPos.Z - 4 + math.sin(ang) * 4.5),
   3.8, P.foam, Enum.Material.SmoothPlastic, cascade)
  foam.Size = Vector3.new(4.4, 0.55, 3.6)
  foam.Transparency = 0.28
  optimizeDecorativeMesh(foam, false)
 end
 for _, side in {-1, 1} do
  local cliffRock = part("Paredao da cascata", Vector3.new(13, fallTopY + 6, 15),
   CFrame.new(waterfallPos.X + side * 14.5, (fallTopY - 4) * 0.5, waterfallPos.Z - 16) * CFrame.Angles(math.rad(6), side * 0.28, side * -0.06),
   P.stoneDark, Enum.Material.Rock, cascade)
  solidMesh(cliffRock, "Boulder")
  local shoulderRock = part("Contraforte da cascata", Vector3.new(10, 14, 12),
   CFrame.new(waterfallPos.X + side * 20, 5.5, waterfallPos.Z - 12) * CFrame.Angles(0, side * 0.45, side * -0.1),
   P.stone, Enum.Material.Rock, cascade)
  solidMesh(shoulderRock, "Boulder")
 end

 -- Torre do Santuario das Nuvens na crista norte (silhueta ao fundo da Grande Sakura)
 local spire = group("Torre do Santuario das Nuvens")
 local spireX, spireZ = center.X + 26, -398
 local spireY = terrainGroundAt(spireX, spireZ)
 local spireBase = part("Embasamento da torre", Vector3.new(26, 16, 26),
  CFrame.new(spireX, spireY - 1, spireZ), P.stoneDark, Enum.Material.Slate, spire)
 solidMesh(spireBase, "Monument")
 local tierWidths = {18, 14, 10, 6.5}
 local curY = spireY + 7
 for tIdx, tw in ipairs(tierWidths) do
  local body = part("Pavimento da torre " .. tIdx, Vector3.new(tw, 8.5, tw),
   CFrame.new(spireX, curY + 4.25, spireZ), P.stone, Enum.Material.Slate, spire)
  optimizeDecorativeMesh(body, false)
  local windowGlow = part("Janela iluminada da torre " .. tIdx, Vector3.new(tw * 0.28, 3.4, tw + 0.4),
   CFrame.new(spireX, curY + 4.2, spireZ), P.lanternCrystal, Enum.Material.Neon, spire)
  windowGlow.Transparency = 0.24
  optimizeDecorativeMesh(windowGlow, false)
  local eaves = part("Beiral da torre " .. tIdx, Vector3.new(tw + 6.5, 1.0, tw + 6.5),
   CFrame.new(spireX, curY + 8.6, spireZ), P.toriiTrim, Enum.Material.Slate, spire)
  optimizeDecorativeMesh(eaves, false)
  buildPagodaRoof("Telhado da torre " .. tIdx, Vector3.new(spireX, curY + 10.2, spireZ), tw + 5.8, 2.2, P.toriiRed, spire, false)
  curY += 10.2
 end
 local finial = part("Pinaculo da torre", Vector3.new(1.6, 8.5, 1.6),
  CFrame.new(spireX, curY + 4, spireZ), P.lanternCrystal, Enum.Material.Neon, spire)
 optimizeDecorativeMesh(finial, false)

 -- Vale Secreto Bioluminescente (sudoeste): arco de tronco oco musgoso e cristais ciano
 local hollow = group("Vale Secreto Bioluminescente")
 local hollowGround = terrainGroundAt(hollowCenter.X, hollowCenter.Z)
 local archLeft = part("Arco tronco secreto A", Vector3.new(3.2, 11, 3.2),
  CFrame.new(hollowCenter.X - 6, hollowGround + 4.8, hollowCenter.Z) * CFrame.Angles(0, 0, math.rad(-24)),
  P.barkDark, Enum.Material.Wood, hollow)
 solidMesh(archLeft, "Trunk")
 local archRight = part("Arco tronco secreto B", Vector3.new(3.2, 11, 3.2),
  CFrame.new(hollowCenter.X + 6, hollowGround + 4.8, hollowCenter.Z) * CFrame.Angles(0, 0, math.rad(24)),
  P.barkDark, Enum.Material.Wood, hollow)
 solidMesh(archRight, "Trunk")
 for cIdx = 1, 5 do
  local ang = cIdx * 2 * PI / 5
  local cPos = Vector3.new(hollowCenter.X + math.cos(ang) * 9, hollowGround + 1.2, hollowCenter.Z + math.sin(ang) * 9)
  local crystal = part("Cristal ciano secreto", Vector3.new(1.1, 3.4 + (cIdx % 2), 1.1),
   CFrame.new(cPos) * CFrame.Angles(math.rad(12), ang, math.rad(-10)),
   P.cyanGlow, Enum.Material.Neon, hollow)
  crystal.Transparency = 0.16
  optimizeDecorativeMesh(crystal, false)
 end

 world:SetAttribute("ExpandedPOICount", 5)

 -- Lajes naturais ao longo da trilha principal
 local steppingStones = 0
 for stepIdx = 1, 28 do
  local sz = 18 - stepIdx * 9.6
  local sx = pathX(sz) + ((stepIdx % 2 == 0) and 1.1 or -1.1)
  local hit = Workspace:Raycast(Vector3.new(sx, 20, sz), Vector3.new(0, -40, 0), groundParams)
  if hit and hit.Material ~= Enum.Material.Water and hit.Normal.Y > 0.85 then
   local slab = part("Laje antiga da trilha", Vector3.new(2.4 + (stepIdx % 3) * 0.4, 0.12, 1.7 + (stepIdx % 2) * 0.4),
    CFrame.new(sx, hit.Position.Y + 0.03, sz) * CFrame.Angles(0, stepIdx * 0.7, 0),
    P.stone, Enum.Material.Slate, details)
   optimizeDecorativeMesh(slab, false)
   steppingStones += 1
  end
 end
 world:SetAttribute("TrailSteppingStones", steppingStones)

 -- Particulas leves confinadas a clareira ancestral
 local fireflies = part("Vagalumes na clareira", Vector3.new(1, 1, 1),
  CFrame.new(center + Vector3.new(0, 7, 34)), P.firefly, Enum.Material.SmoothPlastic, effects)
 fireflies.Transparency = 1
 fireflies.CanCollide = false
 fireflies.CanQuery = false
 fireflies.CastShadow = false
 local emitter = Instance.new("ParticleEmitter")
 emitter.Name = "Luzes suspensas"
 emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
 emitter.Color = ColorSequence.new(P.firefly)
 emitter.Size = NumberSequence.new({
  NumberSequenceKeypoint.new(0, 0.15),
  NumberSequenceKeypoint.new(0.5, 0.36),
  NumberSequenceKeypoint.new(1, 0),
 })
 emitter.Transparency = NumberSequence.new({
  NumberSequenceKeypoint.new(0, 1),
  NumberSequenceKeypoint.new(0.25, 0.3),
  NumberSequenceKeypoint.new(0.85, 0.45),
  NumberSequenceKeypoint.new(1, 1),
 })
 emitter.Rate = 8
 emitter.Lifetime = NumberRange.new(4, 9)
 emitter.Speed = NumberRange.new(0.3, 1.1)
 emitter.Acceleration = Vector3.new(0, 0.22, 0)
 emitter.Drag = 0.35
 emitter.LightEmission = 0.5
 emitter.SpreadAngle = Vector2.new(180, 180)
 emitter.Parent = fireflies

 -- Orcamento estrito: no maximo 4 luzes pontuais no servidor para manter FPS estavel no Android
 local function glow(name, pos, tint, range)
  local holder = part(name, Vector3.new(1, 1, 1), CFrame.new(pos), tint, Enum.Material.SmoothPlastic, effects)
  holder.Transparency = 1
  holder.CanCollide = false
  holder.CastShadow = false
  local light = Instance.new("PointLight")
  light.Color = tint
  light.Range = range
  light.Brightness = 0.7
  light.Shadows = false
  light.Parent = holder
  return light
 end
 local ancientGlow = glow("Luar sob a arvore", center + Vector3.new(0, 8, 12), Color3.fromRGB(255, 198, 224), 34)
 local lakeGlow = glow("Luz da runa no lago", Vector3.new(-101, 7, -164), Color3.fromRGB(118, 214, 232), 26)
 local toriiGlow = glow("Luz do Portal Torii", Vector3.new(toriiX, 11, -8), Color3.fromRGB(238, 158, 236), 28)
 local hollowGlow = glow("Luz do Vale Secreto", Vector3.new(hollowCenter.X, hollowGround + 5, hollowCenter.Z), Color3.fromRGB(92, 226, 224), 26)

 for _, item in world:GetDescendants() do
  if item:IsA("BasePart") and not item.CanCollide then
   item.CanTouch = false
   item.CanQuery = false
  end
 end

 stage("ConfiguringLighting")
 -- Ciclo temporal de 5 fases: Manha fresca, Tarde viva, Por do sol cinematografico, Crepusculo e Noite estrelada
 local moods = {
  {
   name = "First Light Meadow", clock = 7.15, brightness = 2.05,
   ambient = Color3.fromRGB(78, 92, 124), outdoor = Color3.fromRGB(122, 140, 166),
   atm = Color3.fromRGB(232, 214, 232), decay = Color3.fromRGB(142, 166, 188),
   tint = Color3.fromRGB(255, 245, 248), exposure = -0.06,
   sunTint = Color3.fromRGB(54, 42, 34), shadeTint = Color3.fromRGB(14, 28, 46),
   cloud = Color3.fromRGB(252, 224, 234), cloudCover = 0.34, cloudDensity = 0.22, stars = 0, rays = 0.055, glow = 0.52, fireflyRate = 1,
   haze = 0.56, density = 0.16, bloom = 0.13,
  },
  {
   name = "Sunlit Sakura Afternoon", clock = 14.75, brightness = 2.45,
   ambient = Color3.fromRGB(76, 86, 114), outdoor = Color3.fromRGB(126, 134, 152),
   atm = Color3.fromRGB(242, 222, 216), decay = Color3.fromRGB(152, 166, 178),
   tint = Color3.fromRGB(255, 250, 244), exposure = -0.04,
   sunTint = Color3.fromRGB(64, 52, 38), shadeTint = Color3.fromRGB(16, 28, 42),
   cloud = Color3.fromRGB(255, 242, 238), cloudCover = 0.28, cloudDensity = 0.20, stars = 0, rays = 0.06, glow = 0.45, fireflyRate = 1,
   haze = 0.36, density = 0.12, bloom = 0.12,
  },
  {
   name = "Golden Nostalgia", clock = 17.75, brightness = 2.25,
   ambient = Color3.fromRGB(72, 74, 108), outdoor = Color3.fromRGB(116, 112, 136),
   atm = Color3.fromRGB(244, 194, 188), decay = Color3.fromRGB(156, 128, 166),
   tint = Color3.fromRGB(255, 240, 236), exposure = -0.05,
   sunTint = Color3.fromRGB(72, 42, 28), shadeTint = Color3.fromRGB(18, 22, 44),
   cloud = Color3.fromRGB(255, 198, 192), cloudCover = 0.36, cloudDensity = 0.25, stars = 120, rays = 0.085, glow = 0.85, fireflyRate = 3,
   haze = 0.48, density = 0.15, bloom = 0.16,
  },
  {
   name = "Cold Twilight", clock = 19.25, brightness = 1.50,
   ambient = Color3.fromRGB(68, 74, 126), outdoor = Color3.fromRGB(98, 100, 156),
   atm = Color3.fromRGB(162, 148, 216), decay = Color3.fromRGB(94, 102, 174),
   tint = Color3.fromRGB(218, 214, 255), exposure = -0.09,
   sunTint = Color3.fromRGB(32, 18, 44), shadeTint = Color3.fromRGB(10, 16, 36),
   cloud = Color3.fromRGB(182, 162, 224), cloudCover = 0.24, cloudDensity = 0.19, stars = 1600, rays = 0.04, glow = 1.25, fireflyRate = 6,
   haze = 0.58, density = 0.18, bloom = 0.17,
  },
  {
   name = "Starry Dream Night", clock = 23.75, brightness = 1.15,
   ambient = Color3.fromRGB(64, 72, 128), outdoor = Color3.fromRGB(94, 108, 162),
   atm = Color3.fromRGB(92, 108, 182), decay = Color3.fromRGB(46, 52, 114),
   tint = Color3.fromRGB(204, 212, 255), exposure = -0.04,
   sunTint = Color3.fromRGB(18, 20, 46), shadeTint = Color3.fromRGB(6, 10, 28),
   cloud = Color3.fromRGB(112, 126, 188), cloudCover = 0.14, cloudDensity = 0.14, stars = 3200, rays = 0.0, glow = 1.85, fireflyRate = 8,
   haze = 0.34, density = 0.12, bloom = 0.14,
  },
 }

 local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
 atmosphere.Name = "DreamcoreAtmosphere"
 atmosphere.Density = 0.16
 atmosphere.Offset = 0.22
 atmosphere.Haze = 0.56
 atmosphere.Glare = 0.22
 atmosphere.Parent = Lighting

 local bloom = Lighting:FindFirstChild("DreamcoreBloom") or Instance.new("BloomEffect")
 bloom.Name = "DreamcoreBloom"
 bloom.Intensity = 0.14
 bloom.Size = 22
 bloom.Threshold = 1.75
 bloom.Parent = Lighting

 local grade = Lighting:FindFirstChild("DreamcoreColor") or Instance.new("ColorCorrectionEffect")
 grade.Name = "DreamcoreColor"
 grade.Saturation = 0.05
 grade.Contrast = 0.075
 grade.Parent = Lighting

 local rays = Lighting:FindFirstChild("DreamcoreSunRays") or Instance.new("SunRaysEffect")
 rays.Name = "DreamcoreSunRays"
 rays.Spread = 0.82
 rays.Parent = Lighting

 local depth = Lighting:FindFirstChild("DreamcoreDepth") or Instance.new("DepthOfFieldEffect")
 depth.Name = "DreamcoreDepth"
 depth.FarIntensity = 0.08
 depth.NearIntensity = 0
 depth.FocusDistance = 135
 depth.InFocusRadius = 110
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
 Lighting.EnvironmentDiffuseScale = 0.38
 Lighting.EnvironmentSpecularScale = 0.48

 local function applyMood(mood)
  Lighting.ClockTime = mood.clock
  Lighting.Brightness = mood.brightness
  Lighting.Ambient = mood.ambient
  Lighting.OutdoorAmbient = mood.outdoor
  Lighting.ColorShift_Top = mood.sunTint
  Lighting.ColorShift_Bottom = mood.shadeTint
  Lighting.ExposureCompensation = mood.exposure
  Lighting.FogColor = mood.atm
  Lighting.FogStart = 260
  Lighting.FogEnd = 1280
  atmosphere.Color = mood.atm
  atmosphere.Decay = mood.decay
  atmosphere.Density = mood.density
  atmosphere.Haze = mood.haze
  bloom.Intensity = mood.bloom
  grade.TintColor = mood.tint
  rays.Intensity = mood.rays
  ancientGlow.Brightness = mood.glow
  lakeGlow.Brightness = mood.glow * 0.72
  toriiGlow.Brightness = mood.glow * 0.68
  hollowGlow.Brightness = mood.glow * 0.82
  emitter.Rate = mood.fireflyRate
  sky.StarCount = mood.stars
  clouds.Color = mood.cloud
  clouds.Cover = mood.cloudCover
  clouds.Density = mood.cloudDensity
  world:SetAttribute("LightingMood", mood.name)
 end

 -- Comecar com a manha fresca Sakura e transicionar suavemente pelos 5 perfis
 applyMood(moods[1])
 world:SetAttribute("ArtDirection", "Floresta Sakura das Memorias | Original Anime Fantasy")
 world:SetAttribute("WorldVersion",35)
 world:SetAttribute("ForestTrunkCollision", "Authored Sakura trunks solid; foliage noncolliding")
 task.wait()

 stage("Finalizing")
 world:SetAttribute("RobloxPlaceVersion", game.PlaceVersion)
 local finalTerrainReady = true
 for _, point in {Vector3.new(0, 12, 24), Vector3.new(0, 12, -254), Vector3.new(90, 12, -89), Vector3.new(-54, 12, -151)} do
  local hit = Workspace:Raycast(point, Vector3.new(0, -24, 0), readiness)
  if not hit or math.abs(hit.Position.Y) > 0.45 then
   finalTerrainReady = false
   break
  end
 end
 world:SetAttribute("TerrainCollisionReadyAtBuild", finalTerrainReady)
 if not finalTerrainReady then
  warn("[Dreamcore] Terrain sem colisao completa na finalizacao; spawn de apoio mantido")
 end
 world:SetAttribute("GenerationComplete", true)
 ReplicatedStorage:SetAttribute("ForestState","Ready")
 stage("Ready")
 world:SetAttribute("LightingArtPass", "5-phase Sakura dawn/afternoon/sunset/twilight/night cycle")
 world:SetAttribute("TerrainProfile", "1024x1088 3D valley, hills, overlook, waterfall cliff & lake")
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
 print("[Dreamcore] Floresta Sakura V35:", #world:GetDescendants(), "instancias |", partCount, "BaseParts |", totalPlantedTrees, "Sakuras")

 -- Ciclo automatico suave de 5 perfis (marcador preservado para snapshot headless)
 task.spawn(function()
 local hold=145
 local transition=48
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
     lakeGlow.Brightness=ancientGlow.Brightness*0.72
     toriiGlow.Brightness=ancientGlow.Brightness*0.68
     hollowGlow.Brightness=ancientGlow.Brightness*0.82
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
 initialSpawn.Color = Color3.fromRGB(58, 116, 104)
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
 warn("[Dreamcore] V35 falha etapa " .. failedStage .. ": " .. tostring(generationError))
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
