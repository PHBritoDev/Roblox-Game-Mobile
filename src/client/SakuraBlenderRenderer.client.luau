-- Renderizador local de malhas 3D esculpidas no Blender 5.3 para a Floresta Sakura V35.
-- Mantem fisica/colisoes de troncos no servidor intactas, substituindo apenas a camada visual
-- por MeshParts autorais via EditableMesh (zero downloads externos, suporta StreamingEnabled).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local SakuraMeshes = require(ReplicatedStorage:WaitForChild("SakuraMeshes"))

local oldFolder = Workspace:FindFirstChild("DreamcoreLocalBlenderForest")
if oldFolder then
	oldFolder:Destroy()
end

local renderFolder = Instance.new("Folder")
renderFolder.Name = "DreamcoreLocalBlenderForest"
renderFolder.Parent = Workspace

local PALETTE_TINTS = {
	Color3.fromRGB(255, 248, 252),
	Color3.fromRGB(238, 224, 255),
	Color3.fromRGB(255, 226, 242),
}

local templatesReady = false
local treeTemplates = {}
local propTemplates = {}
local templatesLoaded = 0

local function countValidTemplates()
	local total = 0
	for _, bundle in pairs(treeTemplates) do
		if bundle.trunk and bundle.canopy then
			total += 2
		end
	end
	for _, spec in pairs(propTemplates) do
		if spec then
			total += 1
		end
	end
	return total
end

local function ensureTemplates()
	if templatesReady then
		return
	end
	for _, archetype in ipairs({ "Hero", "Arching", "Weeping", "Grove" }) do
		local trunk = SakuraMeshes.createTemplate(archetype .. "Trunk", Enum.Material.SmoothPlastic, false, "SakuraBark")
		local canopy = SakuraMeshes.createTemplate(archetype .. "Canopy", Enum.Material.SmoothPlastic, true, "SakuraBlossom")
		if trunk and canopy then
			treeTemplates[archetype] = { trunk = trunk, canopy = canopy }
		end
	end
	local horizonTrunk = SakuraMeshes.createTemplate("HorizonTrunk", Enum.Material.SmoothPlastic, false, "SakuraBark")
	local horizonCanopy = SakuraMeshes.createTemplate("HorizonCanopy", Enum.Material.SmoothPlastic, true, "SakuraBlossom")
	if horizonTrunk and horizonCanopy then
		treeTemplates.Horizon = { trunk = horizonTrunk, canopy = horizonCanopy }
	elseif treeTemplates.Grove then
		treeTemplates.Horizon = treeTemplates.Grove
	end

	propTemplates.GlowBloom = SakuraMeshes.createTemplate("GlowBloom", Enum.Material.Neon, true, nil)
	propTemplates.SakuraFern = SakuraMeshes.createTemplate("SakuraFern", Enum.Material.Grass, true, nil)
	propTemplates.MossyBoulder = SakuraMeshes.createTemplate("MossyBoulder", Enum.Material.Rock, false, "MossyRock")
	propTemplates.FallenMossyLog = SakuraMeshes.createTemplate("FallenMossyLog", Enum.Material.SmoothPlastic, false, "SakuraBark")
	propTemplates.SakuraWildflower = SakuraMeshes.createTemplate("SakuraWildflower", Enum.Material.SmoothPlastic, true, "SakuraBlossom") or propTemplates.GlowBloom

	templatesLoaded = countValidTemplates()
	localPlayer:SetAttribute("BlenderTemplatesLoaded", templatesLoaded)
	templatesReady = true
end

local mounted = setmetatable({}, { __mode = "k" })
local treesMounted = 0
local propsMounted = 0
local meshPartsCreated = 0

local function hideProxyPart(partObj)
	if partObj:IsA("BasePart") and partObj:GetAttribute("BlenderVisualProxy") == true then
		partObj.Transparency = 1
		partObj.CastShadow = false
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
	local bundle = archetype and treeTemplates[archetype]
	if not bundle or not bundle.trunk or not bundle.canopy or typeof(basePos) ~= "Vector3" or type(scale) ~= "number" then
		return
	end
	mounted[treeModel] = true

	for _, desc in ipairs(treeModel:GetDescendants()) do
		hideProxyPart(desc)
	end

	local baseCF = CFrame.new(basePos) * CFrame.Angles(0, yaw or 0, 0)
	local castShadow = (archetype == "Hero" or archetype == "Arching")

	local tSpec = bundle.trunk
	local trunkMesh = tSpec.template:Clone()
	trunkMesh.Name = "BlenderTronco_" .. archetype
	trunkMesh.Size = tSpec.size * scale
	trunkMesh.CFrame = baseCF * CFrame.new(tSpec.center * scale)
	trunkMesh.CastShadow = castShadow
	trunkMesh.Color = Color3.fromRGB(255, 250, 255)
	trunkMesh.Parent = renderFolder
	meshPartsCreated += 1

	local cSpec = bundle.canopy
	local canopyMesh = cSpec.template:Clone()
	canopyMesh.Name = "BlenderCopa_" .. archetype
	canopyMesh.Size = cSpec.size * scale
	canopyMesh.CFrame = baseCF * CFrame.new(cSpec.center * scale)
	canopyMesh.CastShadow = castShadow
	canopyMesh.Color = PALETTE_TINTS[((paletteIdx - 1) % #PALETTE_TINTS) + 1]
	canopyMesh.Parent = renderFolder
	meshPartsCreated += 1

	treesMounted += 1
	localPlayer:SetAttribute("BlenderTreesRendered", treesMounted)
	localPlayer:SetAttribute("BlenderMeshPartCount", meshPartsCreated)
end

local function mountProp(proxyPart)
	if mounted[proxyPart] then
		return
	end
	local propType = proxyPart:GetAttribute("PropType")
	local spec = propType and propTemplates[propType]
	local basePos = proxyPart:GetAttribute("PropBasePos")
	local scale = proxyPart:GetAttribute("PropScale")
	if not spec or not spec.template or typeof(basePos) ~= "Vector3" or type(scale) ~= "number" then
		return
	end
	mounted[proxyPart] = true
	hideProxyPart(proxyPart)

	local normal = proxyPart:GetAttribute("PropNormal")
	if typeof(normal) ~= "Vector3" or normal.Magnitude < 0.1 then
		normal = Vector3.new(0, 1, 0)
	else
		normal = normal.Unit
	end
	local yaw = tonumber(proxyPart:GetAttribute("PropYaw")) or 0
	local right = Vector3.new(0, 0, 1):Cross(normal)
	if right.Magnitude < 0.01 then
		right = Vector3.new(1, 0, 0)
	else
		right = right.Unit
	end
	local back = right:Cross(normal).Unit
	local baseCF = CFrame.fromMatrix(basePos, right, normal, back) * CFrame.Angles(0, yaw, 0)

	local propMesh = spec.template:Clone()
	propMesh.Name = "BlenderProp_" .. propType
	propMesh.Size = spec.size * scale
	propMesh.CFrame = baseCF * CFrame.new(spec.center * scale)
	propMesh.CastShadow = false
	propMesh.Parent = renderFolder
	meshPartsCreated += 1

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
	local deadline = time() + 60
	while ReplicatedStorage:GetAttribute("ForestState") ~= "Ready" and time() < deadline do
		task.wait(0.15)
	end
	if ReplicatedStorage:GetAttribute("ForestState") ~= "Ready" then
		return
	end

	local generated = Workspace:FindFirstChild("DreamcoreGenerated")
	if not generated then
		return
	end

	ensureTemplates()

	local batchCount = 0
	for _, desc in ipairs(generated:GetDescendants()) do
		if processInstance(desc) then
			batchCount += 1
			if batchCount % 16 == 0 then
				task.wait()
			end
		end
	end

	descendantConn = generated.DescendantAdded:Connect(function(desc)
		processInstance(desc)
	end)
end

task.spawn(startRenderer)

script.Destroying:Connect(function()
	if descendantConn then
		descendantConn:Disconnect()
	end
	renderFolder:Destroy()
end)
