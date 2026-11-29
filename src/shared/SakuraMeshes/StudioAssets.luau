-- Catalogo de malhas 3D reais texturizadas geradas via IA do Roblox Studio para a Floresta Sakura V36.
-- Carrega via AssetService:CreateMeshPartAsync(Content.fromUri(...)).
local AssetService = game:GetService("AssetService")

local StudioAssets = {}

StudioAssets.CATALOG = {
	HeroSakura = {
		meshId = "rbxassetid://130520773296961",
		textureId = "rbxassetid://113010988618654",
		size = Vector3.new(38.9, 50.3, 40.0),
		material = Enum.Material.SmoothPlastic,
		doubleSided = true,
		sinkRatio = 0.04,
	},
	WideArchSakura = {
		meshId = "rbxassetid://72352415660521",
		textureId = "rbxassetid://110383394785913",
		size = Vector3.new(31.4, 34.0, 31.1),
		material = Enum.Material.SmoothPlastic,
		doubleSided = true,
		sinkRatio = 0.05,
	},
	PurpleSakura = {
		meshId = "rbxassetid://111563676712808",
		textureId = "rbxassetid://98582600880236",
		size = Vector3.new(33.0, 34.0, 33.3),
		material = Enum.Material.SmoothPlastic,
		doubleSided = true,
		sinkRatio = 0.05,
	},
	ShrineArch = {
		meshId = "rbxassetid://99032092694297",
		textureId = "rbxassetid://137589773085362",
		size = Vector3.new(24.0, 20.9, 7.0),
		material = Enum.Material.SmoothPlastic,
		doubleSided = false,
		sinkRatio = 0.03,
	},
	SanctuarySpire = {
		meshId = "rbxassetid://117884415334908",
		textureId = "rbxassetid://79265148660623",
		size = Vector3.new(18.0, 40.9, 17.9),
		material = Enum.Material.SmoothPlastic,
		doubleSided = false,
		sinkRatio = 0.06,
	},
	MultiOrbLamp = {
		meshId = "rbxassetid://132824839668567",
		textureId = "rbxassetid://137968772143940",
		size = Vector3.new(6.0, 15.8, 4.0),
		material = Enum.Material.SmoothPlastic,
		doubleSided = false,
		sinkRatio = 0.03,
	},
	CrystalLamp = {
		meshId = "rbxassetid://80333630686958",
		textureId = "rbxassetid://114536064693778",
		size = Vector3.new(3.35, 12.0, 3.26),
		material = Enum.Material.SmoothPlastic,
		doubleSided = false,
		sinkRatio = 0.03,
	},
	SilverBush = {
		meshId = "rbxassetid://80100642804816",
		textureId = "rbxassetid://71604547439831",
		size = Vector3.new(5.6, 6.0, 5.6),
		material = Enum.Material.SmoothPlastic,
		doubleSided = true,
		sinkRatio = 0.08,
	},
	MagentaBush = {
		meshId = "rbxassetid://82437477038948",
		textureId = "rbxassetid://88766656278205",
		size = Vector3.new(6.7, 6.0, 6.7),
		material = Enum.Material.SmoothPlastic,
		doubleSided = true,
		sinkRatio = 0.08,
	},
	CyanFlowers = {
		meshId = "rbxassetid://92511792492530",
		textureId = "rbxassetid://98830698464020",
		size = Vector3.new(3.1, 5.0, 3.1),
		material = Enum.Material.Neon,
		doubleSided = true,
		sinkRatio = 0.06,
	},
	NaturalBoulder = {
		meshId = "rbxassetid://115909813813321",
		textureId = "rbxassetid://94893851802300",
		size = Vector3.new(8.7, 7.0, 9.2),
		material = Enum.Material.SmoothPlastic,
		doubleSided = false,
		sinkRatio = 0.14,
	},
	Runestone = {
		meshId = "rbxassetid://117112608673091",
		textureId = "rbxassetid://99697735956595",
		size = Vector3.new(5.7, 9.0, 4.7),
		material = Enum.Material.SmoothPlastic,
		doubleSided = false,
		sinkRatio = 0.06,
	},
}

local templateCache = {}

function StudioAssets.createTemplate(key)
	if templateCache[key] ~= nil then
		return templateCache[key] or nil
	end
	local spec = StudioAssets.CATALOG[key]
	if not spec then
		templateCache[key] = false
		return nil
	end
	local ok, meshPart = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromUri(spec.meshId))
	end)
	if not ok or not meshPart then
		templateCache[key] = false
		return nil
	end
	meshPart.Name = key
	meshPart.Anchored = true
	meshPart.CanCollide = false
	meshPart.CanTouch = false
	meshPart.CanQuery = false
	meshPart.DoubleSided = spec.doubleSided == true
	meshPart.Material = spec.material or Enum.Material.SmoothPlastic
	meshPart.Color = Color3.new(1, 1, 1)
	if spec.textureId then
		pcall(function()
			meshPart.TextureContent = Content.fromUri(spec.textureId)
		end)
	end
	local entry = {
		template = meshPart,
		size = spec.size,
		sinkRatio = spec.sinkRatio or 0.05,
	}
	templateCache[key] = entry
	return entry
end

return StudioAssets
