-- Renderizador local 3D hibrido da Floresta Sakura V36 (Blender 5.3 + malhas 3D reais texturizadas).
-- Mantem colisoes leves no servidor e renderiza 100% da floresta, flora e marcos em 3D real (zero blocos genericos).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local SakuraMeshesFolder = ReplicatedStorage:WaitForChild("SakuraMeshes")
local SakuraMeshes = require(SakuraMeshesFolder)
local StudioAssets = require(SakuraMeshesFolder:WaitForChild("StudioAssets"))

local oldFolder = Workspace:FindFirstChild("DreamcoreLocalBlenderForest")
if oldFolder then
	oldFolder:Destroy()
end

local renderFolder = Instance.new("Folder")
renderFolder.Name = "DreamcoreLocalBlenderForest"
renderFolder.Parent = Workspace

local PALETTE_TINTS = {
	Color3.fromRGB(255, 250, 255),
	Color3.fromRGB(246, 224, 255),
	Color3.fromRGB(255, 228, 246),
}

local templatesReady = false
local studioTemplates = {}
local blenderTreeTemplates = {}
local blenderPropTemplates = {}
local v40TreeTemplates = {}

local function ensureTemplates()
	if templatesReady then
		return
	end
	local loaded = 0
	-- V40: sakuras autorais (3 variantes + colossal do lobby) modeladas no Blender, tronco e copa separados
	for _, key in ipairs({ "Colossal", "A", "B" }) do
		local wood = SakuraMeshes.getSpec("SakuraV40_" .. key .. "_Wood") and SakuraMeshes.createTemplate("SakuraV40_" .. key .. "_Wood", Enum.Material.Wood, false, nil, true)
		local canopy = SakuraMeshes.getSpec("SakuraV40_" .. key .. "_Canopy") and SakuraMeshes.createTemplate("SakuraV40_" .. key .. "_Canopy", Enum.Material.SmoothPlastic, true, nil)
		if wood and canopy then
			local top = math.max(canopy.center.Y + canopy.size.Y * 0.5, wood.center.Y + wood.size.Y * 0.5)
			v40TreeTemplates[key] = { wood = wood, canopy = canopy, top = top }
			loaded += 2
		end
	end
	-- em paralelo: as malhas com colisao precisa levam varios segundos cada; em serie a floresta
	-- ficava mais de um minuto sem aparecer
	local pending = 0
	for key in pairs(StudioAssets.CATALOG) do
		pending += 1
		task.spawn(function()
			local ok, entry = pcall(StudioAssets.createTemplate, key)
			if ok and entry then
				studioTemplates[key] = entry
				loaded += 1
			end
			pending -= 1
		end)
	end
	local waitUntil = os.clock() + 25
	while pending > 0 and os.clock() < waitUntil do
		task.wait(0.1)
	end

	blenderPropTemplates.SakuraFern = SakuraMeshes.createTemplate("SakuraFern", Enum.Material.Grass, true, nil)
	blenderPropTemplates.GlowBloom = SakuraMeshes.createTemplate("GlowBloom", Enum.Material.Neon, true, nil)
	blenderPropTemplates.SpawnPlaza3D = SakuraMeshes.createTemplate("SpawnPlaza3D", Enum.Material.Cobblestone, false, nil)
	blenderPropTemplates.GroundPetalCarpet3D = SakuraMeshes.createTemplate("GroundPetalCarpet3D", Enum.Material.SmoothPlastic, true, nil)
	if blenderPropTemplates.SakuraFern then loaded += 1 end
	if blenderPropTemplates.GlowBloom then loaded += 1 end
	if blenderPropTemplates.SpawnPlaza3D then loaded += 1 end
	if blenderPropTemplates.GroundPetalCarpet3D then loaded += 1 end
	-- V40: tapete denso de petalas (duas variantes para nao repetir) gerado com o algoritmo validado no Blender
	local okPC, PetalCarpet = pcall(function() return require(ReplicatedStorage:WaitForChild("PetalCarpet")) end)
	if okPC and PetalCarpet then
		local okQ, q = pcall(function() return UserSettings().GameSettings.SavedQualityLevel.Value end)
		local lowQ = okQ and q > 0 and q <= 4
		blenderPropTemplates.DensePetalCarpet3D = PetalCarpet.createTemplate(4021, if lowQ then 360 else 560)
		blenderPropTemplates.DensePetalCarpet3D_B = PetalCarpet.createTemplate(7717, if lowQ then 360 else 560)
		if blenderPropTemplates.DensePetalCarpet3D then loaded += 1 end
	end

	localPlayer:SetAttribute("BlenderTemplatesLoaded", loaded)
	templatesReady = true
end

local mounted = setmetatable({}, { __mode = "k" })
-- Tapetes densos de petalas so ficam ativos perto da camera (orcamento de triangulos para Android)
local petalCarpetMeshes = {}
local PETAL_CARPET_VIEW = 190
task.spawn(function()
	while true do
		task.wait(0.6)
		local cam = Workspace.CurrentCamera
		if cam then
			local cp = cam.CFrame.Position
			for i = #petalCarpetMeshes, 1, -1 do
				local m = petalCarpetMeshes[i]
				if m.Parent == nil and m:GetAttribute("CulledCarpet") ~= true then
					table.remove(petalCarpetMeshes, i)
				else
					local far = (m.Position - cp).Magnitude > PETAL_CARPET_VIEW
					if far and m.Parent then
						m:SetAttribute("CulledCarpet", true)
						m.Parent = nil
					elseif not far and m.Parent == nil then
						m:SetAttribute("CulledCarpet", nil)
						m.Parent = renderFolder
					end
				end
			end
		end
	end
end)
local treesMounted = 0
local propsMounted = 0
local meshPartsCreated = 0

local function hideProxyPart(partObj)
	if partObj:IsA("BasePart") and partObj:GetAttribute("BlenderVisualProxy") == true then
		partObj.Transparency = 1
		partObj.CastShadow = false
	end
end

local function placeStudioMesh(assetKey, basePos, scale, yaw, normal, tintColor, castShadow, namePrefix)
	local spec = studioTemplates[assetKey]
	if not spec or not spec.template then
		return false
	end
	local up = if typeof(normal) == "Vector3" and normal.Magnitude >= 0.1 then normal.Unit else Vector3.new(0, 1, 0)
	local right = Vector3.new(0, 0, 1):Cross(up)
	if right.Magnitude < 0.01 then
		right = Vector3.new(1, 0, 0)
	else
		right = right.Unit
	end
	local back = right:Cross(up).Unit
	local scaledSize = spec.size * scale
	local yLift = scaledSize.Y * (0.5 - (spec.sinkRatio or 0.05))
	local baseCF = CFrame.fromMatrix(basePos, right, up, back) * CFrame.Angles(0, yaw or 0, 0)

	local mp = spec.template:Clone()
	mp.Name = (namePrefix or "Asset3D_") .. assetKey
	mp.Size = scaledSize
	mp.CFrame = baseCF * CFrame.new(0, yLift, 0)
	mp.CastShadow = castShadow == true
	if tintColor then
		mp.Color = tintColor
	end
	mp.Parent = renderFolder
	meshPartsCreated += 1
	return true
end

-- Hitboxes simples de tronco (cilindros invisiveis, so colisao) que seguem o tronco visual;
-- a copa continua sem colisao. Locais ao cliente: a fisica do personagem e simulada aqui.
local trunkColliderFolder = nil
local function addTrunkColliders(baseCF, spec, k)
	local profile = spec and spec.trunkProfile
	if not profile or #profile == 0 then return end
	if not trunkColliderFolder then
		trunkColliderFolder = Instance.new("Folder")
		trunkColliderFolder.Name = "HitboxesTronco"
		trunkColliderFolder.Parent = renderFolder
	end
	local baseY = profile[1].y0
	for _, sl in ipairs(profile) do
		if (sl.y0 - baseY) * k > 20 then break end
		local h = (sl.y1 - sl.y0) * k + 0.6
		local d = math.max(1.2, sl.r * 2 * k * 0.92)
		local p = Instance.new("Part")
		p.Name = "TroncoHitbox"
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(h, d, d)
		p.CFrame = baseCF * CFrame.new(sl.c.X * k, (sl.y0 + sl.y1) * 0.5 * k, sl.c.Y * k) * CFrame.Angles(0, 0, math.pi * 0.5)
		p.Anchored = true
		p.CanCollide = true
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Transparency = 1
		p.Parent = trunkColliderFolder
	end
end

local function mountTree(treeModel)
	if mounted[treeModel] then
		return
	end
	local archetype = treeModel:GetAttribute("SakuraArchetype")
	local basePos = treeModel:GetAttribute("TreeBasePos")
	local scale = treeModel:GetAttribute("TreeScale")
	local yaw = treeModel:GetAttribute("TreeYaw")
	local paletteIdx = tonumber(treeModel:GetAttribute("PaletteIdx")) or 1
	local visualKind = treeModel:GetAttribute("VisualAsset3D")
	if typeof(basePos) ~= "Vector3" or type(scale) ~= "number" then
		return
	end

	local tint = PALETTE_TINTS[((paletteIdx - 1) % #PALETTE_TINTS) + 1]
	local castShadow = (archetype == "Hero" or archetype == "Arching" or archetype == "Grove")
	local success = false

	local v40Key = nil
	if archetype == "Hero" then
		if v40TreeTemplates.Colossal then v40Key = "Colossal" end
	elseif v40TreeTemplates.A then
		local h = math.abs(math.floor(basePos.X * 0.731 + basePos.Z * 0.377))
		v40Key = if h % 2 == 0 then "A" else "B"
	end
	if v40Key and v40TreeTemplates[v40Key] then
		local bundle = v40TreeTemplates[v40Key]
		local targetH = if v40Key == "Colossal" then 165 else 46 * scale
		local k = targetH / math.max(1, bundle.top)
		local baseCF = CFrame.new(basePos - Vector3.new(0, 0.4 * k, 0)) * CFrame.Angles(0, yaw or 0, 0)
		for _, part in ipairs({ { bundle.wood, "BlenderTronco_V40" }, { bundle.canopy, "BlenderCopa_V40" } }) do
			local mp = part[1].template:Clone()
			mp.Name = part[2] .. "_" .. v40Key
			mp.Size = part[1].size * k
			mp.CFrame = baseCF * CFrame.new(part[1].center * k)
			mp.CastShadow = true
			mp.Parent = renderFolder
		end
		meshPartsCreated += 2
		addTrunkColliders(baseCF, bundle.wood, k)
		success = true
	-- Usa as malhas 3D texturizadas reais (HeroSakura, WideArchSakura, PurpleSakura) e mescla
	-- com a Sakura arqueada do Blender 5.3 para moldura dramatica de primeiro plano.
	elseif visualKind and studioTemplates[visualKind] then
		success = placeStudioMesh(visualKind, basePos, scale, yaw, Vector3.new(0, 1, 0), tint, castShadow, "Sakura3D_")
	elseif archetype == "Arching" and blenderTreeTemplates.Arching then
		local bundle = blenderTreeTemplates.Arching
		local baseCF = CFrame.new(basePos) * CFrame.Angles(0, yaw or 0, 0)
		local trunkMesh = bundle.trunk.template:Clone()
		trunkMesh.Name = "BlenderTronco_Arching"
		trunkMesh.Size = bundle.trunk.size * scale
		trunkMesh.CFrame = baseCF * CFrame.new(bundle.trunk.center * scale)
		trunkMesh.CastShadow = true
		trunkMesh.Color = Color3.fromRGB(255, 250, 255)
		trunkMesh.Parent = renderFolder
		addTrunkColliders(baseCF, bundle.trunk, scale)

		local canopyMesh = bundle.canopy.template:Clone()
		canopyMesh.Name = "BlenderCopa_Arching"
		canopyMesh.Size = bundle.canopy.size * scale
		canopyMesh.CFrame = baseCF * CFrame.new(bundle.canopy.center * scale)
		canopyMesh.CastShadow = true
		canopyMesh.Color = tint
		canopyMesh.Parent = renderFolder
		meshPartsCreated += 2
		success = true
	else
		local fallbackKey = if archetype == "Hero" then "HeroSakura"
			elseif paletteIdx == 2 then "PurpleSakura"
			elseif paletteIdx == 3 then "WideArchSakura"
			else "HeroSakura"
		success = placeStudioMesh(fallbackKey, basePos, scale, yaw, Vector3.new(0, 1, 0), tint, castShadow, "Sakura3D_")
	end

	if not success then
		return
	end
	mounted[treeModel] = true
	for _, desc in ipairs(treeModel:GetDescendants()) do
		hideProxyPart(desc)
	end

	treesMounted += 1
	localPlayer:SetAttribute("BlenderTreesRendered", treesMounted)
	localPlayer:SetAttribute("BlenderMeshPartCount", meshPartsCreated)
end

local function mountProp(proxyPart)
	if mounted[proxyPart] then
		return
	end
	local propType = proxyPart:GetAttribute("PropType")
	local basePos = proxyPart:GetAttribute("PropBasePos")
	local scale = proxyPart:GetAttribute("PropScale")
	if not propType or typeof(basePos) ~= "Vector3" or type(scale) ~= "number" then
		return
	end
	local normal = proxyPart:GetAttribute("PropNormal")
	local yaw = tonumber(proxyPart:GetAttribute("PropYaw")) or 0
	local castShadow = proxyPart:GetAttribute("PropShadow") == true

	local success = false
	if studioTemplates[propType] then
		local upright = (
			propType == "ShrineArch"
			or propType == "SanctuarySpire"
			or propType == "MultiOrbLamp"
			or propType == "CrystalLamp"
			or propType == "Runestone"
			or propType == "JapaneseUpgradeHouse"
			or propType == "BossPalaceTemple"
			or propType == "BossToriiGate"
			or propType == "JapaneseStoneLantern"
			or propType == "MysteriousQuestNPC"
		)
		local useNormal = if upright then Vector3.new(0, 1, 0) else normal
		success = placeStudioMesh(propType, basePos, scale, yaw, useNormal, Color3.new(1, 1, 1), castShadow, "Prop3D_")
	elseif blenderPropTemplates[propType] then
		local spec = blenderPropTemplates[propType]
		if propType == "DensePetalCarpet3D" and blenderPropTemplates.DensePetalCarpet3D_B and (math.floor(basePos.X * 0.37 + basePos.Z * 0.61) % 2 == 0) then
			spec = blenderPropTemplates.DensePetalCarpet3D_B
		end
		local up = if typeof(normal) == "Vector3" and normal.Magnitude >= 0.1 then normal.Unit else Vector3.new(0, 1, 0)
		local right = Vector3.new(0, 0, 1):Cross(up)
		if right.Magnitude < 0.01 then right = Vector3.new(1, 0, 0) else right = right.Unit end
		local back = right:Cross(up).Unit
		local baseCF = CFrame.fromMatrix(basePos, right, up, back) * CFrame.Angles(0, yaw, 0)

		local propMesh = spec.template:Clone()
		propMesh.Name = "BlenderProp_" .. propType
		propMesh.Size = spec.size * scale
		propMesh.CFrame = baseCF * CFrame.new(spec.center * scale)
		propMesh.CastShadow = false
		propMesh.Parent = renderFolder
		if propType == "DensePetalCarpet3D" then
			table.insert(petalCarpetMeshes, propMesh)
		end
		meshPartsCreated += 1
		success = true
	end

	if not success then
		return
	end
	mounted[proxyPart] = true
	hideProxyPart(proxyPart)
	propsMounted += 1
	localPlayer:SetAttribute("BlenderPropsRendered", propsMounted)
	localPlayer:SetAttribute("BlenderMeshPartCount", meshPartsCreated)
end

local function processInstance(inst)
	if inst:IsA("Model") and inst:GetAttribute("AuthoredTree") == true then
		mountTree(inst)
		return true
	elseif inst:IsA("BasePart") and inst:GetAttribute("BlenderVisualProxy") == true and inst:GetAttribute("PropType") then
		mountProp(inst)
		return true
	end
	return false
end

local descendantConn
local function startRenderer()
	-- sem prazo: em servidores lentos a floresta pode levar mais de um minuto para ficar pronta
	while ReplicatedStorage:GetAttribute("ForestState") ~= "Ready" do
		task.wait(0.25)
	end
	local generated = Workspace:WaitForChild("DreamcoreGenerated")

	ensureTemplates()

	local batchCount = 0
	for _, desc in ipairs(generated:GetDescendants()) do
		if processInstance(desc) then
			batchCount += 1
			if batchCount % 20 == 0 then
				task.wait()
			end
		end
	end

	descendantConn = generated.DescendantAdded:Connect(function(desc)
		processInstance(desc)
	end)
end

task.spawn(startRenderer)

-- Culling por celulas: a floresta inteira (~2.8k MeshParts) ficava renderizada mesmo do outro lado do mapa
-- ou dentro de outros mundos. Celulas de 128 studs entram/saem conforme a distancia da camera (com histerese);
-- sombras so perto do jogador. Nada e destruido: as partes so trocam de pai.
do
	local CELL = 128
	local SHOW_R, HIDE_R = 950, 1080
	local SHADOW_R = 320
	local holder = Instance.new("Folder")
	holder.Name = "ForestCulled"
	local cells = {} -- key -> {parts = {}, shown = true, cx, cz, shadow = true}
	local shadowOrig = setmetatable({}, { __mode = "k" })
	local known = setmetatable({}, { __mode = "k" })
	local function register(p)
		if known[p] or not p:IsA("BasePart") then
			return
		end
		local pos = p.Position
		local cx, cz = math.floor(pos.X / CELL), math.floor(pos.Z / CELL)
		local key = cx * 100000 + cz
		local c = cells[key]
		if not c then
			c = { parts = {}, shown = true, shadow = true, x = (cx + 0.5) * CELL, z = (cz + 0.5) * CELL }
			cells[key] = c
		end
		known[p] = true
		shadowOrig[p] = p.CastShadow
		table.insert(c.parts, p)
		if not c.shown then
			p.Parent = holder
		end
	end
	renderFolder.ChildAdded:Connect(function(ch)
		task.defer(register, ch)
	end)
	for _, ch in ipairs(renderFolder:GetChildren()) do
		register(ch)
	end
	task.spawn(function()
		while renderFolder.Parent do
			task.wait(0.4)
			local cam = Workspace.CurrentCamera
			if cam then
				local cp = cam.CFrame.Position
				local budget = 0
				for _, c in pairs(cells) do
					local d = math.sqrt((c.x - cp.X) ^ 2 + (c.z - cp.Z) ^ 2)
					local want = if c.shown then d < HIDE_R else d < SHOW_R
					if want ~= c.shown then
						c.shown = want
						local dest = if want then renderFolder else holder
						for _, p in ipairs(c.parts) do
							if p.Parent == renderFolder or p.Parent == holder then
								p.Parent = dest
							end
						end
						budget += #c.parts
					end
					local sh = d < SHADOW_R
					if c.shown and sh ~= c.shadow then
						c.shadow = sh
						for _, p in ipairs(c.parts) do
							p.CastShadow = sh and shadowOrig[p] == true
						end
					end
					if budget > 400 then
						budget = 0
						task.wait()
					end
				end
			end
		end
	end)
end

script.Destroying:Connect(function()
	if descendantConn then
		descendantConn:Disconnect()
	end
	renderFolder:Destroy()
end)
