-- Catalogo completo de malhas 3D reais texturizadas (Floresta Sakura V37 + RPG Mundo 1).
-- Carrega via AssetService:CreateMeshPartAsync(Content.fromUri(...)).
local AssetService = game:GetService("AssetService")

local StudioAssets = {}

StudioAssets.CATALOG = {
	-- Arvores Sakura e Flora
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

	-- Construcoes Japonesas e Marcos do Spawn / Arena do Boss Final
	JapaneseUpgradeHouse = {
		meshId = "rbxassetid://92463307827081",
		textureId = "rbxassetid://79719719294311",
		size = Vector3.new(25.5, 26.4, 19.7),
		material = Enum.Material.SmoothPlastic,
		doubleSided = false,
		sinkRatio = 0.03,
	},
	BossPalaceTemple = {
		meshId = "rbxassetid://87702318838449",
		textureId = "rbxassetid://132280384430662",
		size = Vector3.new(74.0, 60.0, 54.6),
		material = Enum.Material.SmoothPlastic,
		doubleSided = false,
		sinkRatio = 0.04,
	},
	BossToriiGate = {
		meshId = "rbxassetid://79964945218528",
		textureId = "rbxassetid://77115417538598",
		size = Vector3.new(28.0, 29.0, 5.0),
		material = Enum.Material.SmoothPlastic,
		doubleSided = false,
		sinkRatio = 0.03,
	},
	JapaneseStoneLantern = {
		meshId = "rbxassetid://89331098518336",
		textureId = "rbxassetid://132715442712902",
		size = Vector3.new(3.9, 8.0, 3.9),
		material = Enum.Material.SmoothPlastic,
		doubleSided = false,
		sinkRatio = 0.03,
	},

	-- Personagens 3D (No 1 Jogador, NPC Misterioso, Inimigos No 2-3, Mini Boss No 4, Boss Final No 5)
	PlayerTungTung = {
		meshId = "rbxassetid://71143406681503",
		textureId = "rbxassetid://98761505651431",
		size = Vector3.new(4.2, 6.2, 2.3),
		material = Enum.Material.SmoothPlastic,
		doubleSided = false,
		sinkRatio = 0.0,
	},
	MysteriousQuestNPC = {
		meshId = "rbxassetid://108586960950692",
		textureId = "rbxassetid://119290438401069",
		size = Vector3.new(4.8, 7.8, 3.2),
		material = Enum.Material.SmoothPlastic,
		doubleSided = false,
		sinkRatio = 0.02,
	},
	EnemyWeak_N2 = {
		meshId = "rbxassetid://140187338184117",
		textureId = "rbxassetid://70420788599952",
		size = Vector3.new(3.8, 5.8, 2.0),
		material = Enum.Material.SmoothPlastic,
		doubleSided = false,
		sinkRatio = 0.0,
	},
	EnemyStrong_N3 = {
		meshId = "rbxassetid://77324957366015",
		textureId = "rbxassetid://120010424063648",
		size = Vector3.new(5.8, 7.6, 2.8),
		material = Enum.Material.SmoothPlastic,
		doubleSided = false,
		sinkRatio = 0.0,
	},
	MiniBoss_N4 = {
		meshId = "rbxassetid://81195524892121",
		textureId = "rbxassetid://127455148257929",
		size = Vector3.new(8.2, 10.6, 4.2),
		material = Enum.Material.SmoothPlastic,
		doubleSided = false,
		sinkRatio = 0.0,
	},
	FinalBoss_N5 = {
		meshId = "rbxassetid://85604570738097",
		textureId = "rbxassetid://123798658380245",
		size = Vector3.new(9.6, 15.2, 4.8),
		material = Enum.Material.SmoothPlastic,
		doubleSided = false,
		sinkRatio = 0.0,
	},

	-- Armas 3D Separadas (No 7 Bastao, Foices Sakura, No 8 Alabarda 3 Laminas, Bastao do Jogador)
	PlayerWoodClub = {
		meshId = "rbxassetid://76296589290952",
		textureId = "rbxassetid://114520858633144",
		size = Vector3.new(0.65, 0.65, 4.6),
		material = Enum.Material.SmoothPlastic,
		doubleSided = false,
		sinkRatio = 0.0,
	},
	WeaponSakuraStaff_N7 = {
		meshId = "rbxassetid://119790347168975",
		textureId = "rbxassetid://136999283749007",
		size = Vector3.new(2.0, 6.8, 2.0),
		material = Enum.Material.SmoothPlastic,
		doubleSided = false,
		sinkRatio = 0.0,
	},
	WeaponSakuraScythe = {
		meshId = "rbxassetid://136417735194036",
		textureId = "rbxassetid://93555303736109",
		size = Vector3.new(4.4, 8.2, 0.9),
		material = Enum.Material.SmoothPlastic,
		doubleSided = true,
		sinkRatio = 0.0,
	},
	WeaponTriBladeHalberd_N8 = {
		meshId = "rbxassetid://84463315261048",
		textureId = "rbxassetid://127239101202193",
		size = Vector3.new(5.8, 13.0, 1.2),
		material = Enum.Material.SmoothPlastic,
		doubleSided = true,
		sinkRatio = 0.0,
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
