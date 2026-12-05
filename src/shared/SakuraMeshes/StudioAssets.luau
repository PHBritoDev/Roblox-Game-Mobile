-- Catalogo completo de malhas 3D reais texturizadas (Floresta Sakura V38 + Rigs Articulados RPG Mundo 1).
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

	-- Fallback single-mesh legacy keys (preservados para compatibilidade)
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
		-- Empunhadura: cabo (pomo) no +Z, cabeca do bastao para -Z
		grip = { point = Vector3.new(0, 0, 0.36), bladeAxis = "-Z", roll = 0 },
		meshId = "rbxassetid://76296589290952",
		textureId = "rbxassetid://114520858633144",
		size = Vector3.new(0.65, 0.65, 4.6),
		material = Enum.Material.SmoothPlastic,
		doubleSided = false,
		sinkRatio = 0.0,
	},
	WeaponSakuraStaff_N7 = {
		grip = { point = Vector3.new(0, -0.22, 0), bladeAxis = "+Y", roll = 0 },
		meshId = "rbxassetid://119790347168975",
		textureId = "rbxassetid://136999283749007",
		size = Vector3.new(2.0, 6.8, 2.0),
		material = Enum.Material.SmoothPlastic,
		doubleSided = false,
		sinkRatio = 0.0,
	},
	WeaponSakuraScythe = {
		grip = { point = Vector3.new(0, -0.30, 0), bladeAxis = "+Y", roll = 90 },
		meshId = "rbxassetid://136417735194036",
		textureId = "rbxassetid://93555303736109",
		size = Vector3.new(4.4, 8.2, 0.9),
		material = Enum.Material.SmoothPlastic,
		doubleSided = true,
		sinkRatio = 0.0,
	},
	WeaponTriBladeHalberd_N8 = {
		grip = { point = Vector3.new(0, -0.20, 0), bladeAxis = "+Y", roll = 90 },
		meshId = "rbxassetid://84463315261048",
		textureId = "rbxassetid://127239101202193",
		size = Vector3.new(5.8, 13.0, 1.2),
		material = Enum.Material.SmoothPlastic,
		doubleSided = true,
		sinkRatio = 0.0,
	},
}

-- =========================================================================
-- CATALOGO DE RIGS ARTICULADOS DE 6 MEMBROS REAIS (Motor6D + Humanoid/Animator)
-- Cada personagem possui Head, Torso, LeftArm, RightArm, LeftLeg, RightLeg
-- segmentados com malhas 3D PBR reais geradas segundo as referencias oficiais.
-- =========================================================================
StudioAssets.RIG_CATALOG = {
	-- No 1: Jogador Tung Tung Sahur (rosto neutro natural, pernas mais longas, maos maiores)
	PlayerTungTung = {
		scale = 1.04,
		facingYaw = 0,
		hipHeight = 3.05,
		parts = {
			Head = {
				meshId = "rbxassetid://85721259876150",
				textureId = "rbxassetid://120039048167477",
				size = Vector3.new(1.72, 1.99, 2.00),
				relPos = Vector3.new(0.0, 2.08, 0.0),
			},
			Torso = {
				meshId = "rbxassetid://97738907684766",
				textureId = "rbxassetid://94174835709416",
				size = Vector3.new(1.73, 2.55, 1.75),
				relPos = Vector3.new(0.0, -0.10, 0.12),
			},
			LeftArm = {
				meshId = "rbxassetid://75682034660457",
				textureId = "rbxassetid://77614279036996",
				size = Vector3.new(0.68, 2.40, 1.08), -- maos/bracos ligeiramente maiores conforme §15.5
				relPos = Vector3.new(-1.02, -0.64, 0.01),
			},
			RightArm = {
				meshId = "rbxassetid://88925836189103",
				textureId = "rbxassetid://73322915913713",
				size = Vector3.new(0.68, 2.40, 1.08),
				relPos = Vector3.new(1.02, -0.64, 0.01),
			},
			LeftLeg = {
				meshId = "rbxassetid://117042736266494",
				textureId = "rbxassetid://79038959429532",
				size = Vector3.new(0.64, 2.16, 1.04), -- pernas mais alongadas conforme §15.5
				relPos = Vector3.new(-0.44, -2.18, -0.04),
			},
			RightLeg = {
				meshId = "rbxassetid://106017685747016",
				textureId = "rbxassetid://140720068547026",
				size = Vector3.new(0.64, 2.16, 1.04),
				relPos = Vector3.new(0.44, -2.18, -0.04),
			},
		},
	},

	-- No 2: Inimigo Comum Fraco (orelhas pontudas com olhos amarelos + coroa de galhos Sakura)
	EnemyWeak_N2 = {
		scale = 1.08,
		facingYaw = 0,
		hipHeight = 2.85,
		parts = {
			Head = {
				meshId = "rbxassetid://115637589749931",
				textureId = "rbxassetid://72488150356612",
				size = Vector3.new(3.60, 2.90, 1.69),
				relPos = Vector3.new(0.0, 1.22, 0.0),
			},
			Torso = {
				meshId = "rbxassetid://70755556501124",
				textureId = "rbxassetid://107070525573891",
				size = Vector3.new(1.44, 1.73, 1.47),
				relPos = Vector3.new(0.0, -1.04, 0.0),
			},
			LeftArm = {
				meshId = "rbxassetid://119174734077037",
				textureId = "rbxassetid://90413096936073",
				size = Vector3.new(0.98, 1.30, 0.63),
				relPos = Vector3.new(-0.93, -0.93, 0.0),
			},
			RightArm = {
				meshId = "rbxassetid://116806295861743",
				textureId = "rbxassetid://97843145634186",
				size = Vector3.new(0.98, 1.30, 0.63),
				relPos = Vector3.new(0.93, -0.93, 0.0),
			},
			LeftLeg = {
				meshId = "rbxassetid://96683877301385",
				textureId = "rbxassetid://128260376208454",
				size = Vector3.new(0.56, 1.22, 0.95),
				relPos = Vector3.new(-0.48, -2.06, -0.05),
			},
			RightLeg = {
				meshId = "rbxassetid://91083654027505",
				textureId = "rbxassetid://129905094393957",
				size = Vector3.new(0.56, 1.22, 0.95),
				relPos = Vector3.new(0.48, -2.06, -0.05),
			},
		},
	},

	-- No 3: Inimigo Comum Forte (Treant musculoso com nucleo espiral rosa no peito e galhos Sakura)
	EnemyStrong_N3 = {
		scale = 1.05,
		facingYaw = 0,
		hipHeight = 3.75,
		parts = {
			Head = {
				meshId = "rbxassetid://120988390421641",
				textureId = "rbxassetid://132534856104824",
				size = Vector3.new(1.23, 1.74, 1.89),
				relPos = Vector3.new(0.0, 2.59, -0.12),
			},
			Torso = {
				meshId = "rbxassetid://125974587729375",
				textureId = "rbxassetid://103443465995283",
				size = Vector3.new(3.00, 3.61, 2.35),
				relPos = Vector3.new(0.0, 0.58, 0.0),
			},
			LeftArm = {
				meshId = "rbxassetid://97029326809227",
				textureId = "rbxassetid://113820938978825",
				size = Vector3.new(1.91, 5.35, 1.57),
				relPos = Vector3.new(-1.75, 0.88, 0.13),
			},
			RightArm = {
				meshId = "rbxassetid://77162549972718",
				textureId = "rbxassetid://107477705670606",
				size = Vector3.new(1.91, 5.35, 1.57),
				relPos = Vector3.new(1.75, 0.88, 0.13),
			},
			LeftLeg = {
				meshId = "rbxassetid://120919760959879",
				textureId = "rbxassetid://70950260483031",
				size = Vector3.new(1.79, 3.40, 1.76),
				relPos = Vector3.new(-0.97, -1.86, -0.09),
			},
			RightLeg = {
				meshId = "rbxassetid://117595560037332",
				textureId = "rbxassetid://118289333838332",
				size = Vector3.new(1.79, 3.40, 1.76),
				relPos = Vector3.new(0.97, -1.86, -0.09),
			},
		},
	},

	-- No 4: Mini Boss (3 olhos magenta brilhantes, coroa gigante de Sakura, caudas-raiz duplas articuladas)
	MiniBoss_N4 = {
		scale = 1.15,
		facingYaw = 0,
		hipHeight = 5.05,
		parts = {
			Head = {
				meshId = "rbxassetid://132049940103398",
				textureId = "rbxassetid://77863806800127",
				size = Vector3.new(5.49, 3.50, 3.80),
				relPos = Vector3.new(0.0, 2.58, 0.0),
			},
			Torso = {
				meshId = "rbxassetid://130559003815486",
				textureId = "rbxassetid://72077119373766",
				size = Vector3.new(4.47, 4.79, 2.85),
				relPos = Vector3.new(0.0, -0.74, 0.39),
			},
			LeftArm = {
				meshId = "rbxassetid://119304221873206",
				textureId = "rbxassetid://129981370524457",
				size = Vector3.new(2.77, 3.64, 2.04),
				relPos = Vector3.new(-1.83, -0.68, 0.56),
			},
			RightArm = {
				meshId = "rbxassetid://130715730207744",
				textureId = "rbxassetid://127009567464508",
				size = Vector3.new(2.77, 3.64, 2.04),
				relPos = Vector3.new(1.83, -0.68, 0.56),
			},
			LeftLeg = {
				meshId = "rbxassetid://118075266267221",
				textureId = "rbxassetid://76933440180236",
				size = Vector3.new(2.81, 3.22, 2.07),
				relPos = Vector3.new(-1.20, -2.71, 0.13),
			},
			RightLeg = {
				meshId = "rbxassetid://120237499633997",
				textureId = "rbxassetid://106985474920328",
				size = Vector3.new(2.81, 3.22, 2.07),
				relPos = Vector3.new(1.20, -2.71, 0.13),
			},
		},
	},

	-- No 5: Boss Final (chifres crescentes dourados com Sakura, gema na testa, asas articuladas + halo runico)
	FinalBoss_N5 = {
		scale = 1.06,
		facingYaw = 0,
		hipHeight = 7.20,
		parts = {
			Head = {
				meshId = "rbxassetid://137235670215281",
				textureId = "rbxassetid://82145642593839",
				size = Vector3.new(4.03, 3.79, 2.69),
				relPos = Vector3.new(0.0, 4.87, -0.49),
			},
			Torso = {
				meshId = "rbxassetid://77338284376975",
				textureId = "rbxassetid://90158103573220",
				size = Vector3.new(5.83, 11.73, 4.20),
				relPos = Vector3.new(0.0, -0.68, 0.0),
			},
			LeftArm = {
				meshId = "rbxassetid://111274219517816",
				textureId = "rbxassetid://83504393096856",
				size = Vector3.new(2.44, 5.34, 1.95),
				relPos = Vector3.new(-1.82, 0.48, -0.22),
			},
			RightArm = {
				meshId = "rbxassetid://97360008436720",
				textureId = "rbxassetid://75815782086313",
				size = Vector3.new(2.44, 5.34, 1.95),
				relPos = Vector3.new(1.82, 0.48, -0.22),
			},
			LeftLeg = {
				meshId = "rbxassetid://82488924422892",
				textureId = "rbxassetid://103013500807119",
				size = Vector3.new(2.45, 6.39, 2.39),
				relPos = Vector3.new(-0.99, -3.57, -0.33),
			},
			RightLeg = {
				meshId = "rbxassetid://105271198985662",
				textureId = "rbxassetid://79246419142334",
				size = Vector3.new(2.45, 6.39, 2.39),
				relPos = Vector3.new(0.99, -3.57, -0.33),
			},
		},
	},

	-- NPC Encapuzado de Missoes (manto escuro carvao, robe carmesim, mascara de madeira com olhos roxos)
	MysteriousQuestNPC = {
		scale = 1.05,
		facingYaw = 0,
		hipHeight = 4.15,
		parts = {
			Head = {
				meshId = "rbxassetid://136245467555171",
				textureId = "rbxassetid://138441440648242",
				size = Vector3.new(2.01, 1.97, 1.77),
				relPos = Vector3.new(0.0, 2.92, 0.02),
			},
			Torso = {
				meshId = "rbxassetid://120595785987303",
				textureId = "rbxassetid://96770113964886",
				size = Vector3.new(2.81, 5.60, 2.54),
				relPos = Vector3.new(0.0, -0.43, 0.0),
			},
			LeftArm = {
				meshId = "rbxassetid://95516062680330",
				textureId = "rbxassetid://103585046142072",
				size = Vector3.new(1.56, 3.67, 1.29),
				relPos = Vector3.new(-1.19, 0.37, 0.04),
			},
			RightArm = {
				meshId = "rbxassetid://104820807014996",
				textureId = "rbxassetid://134595124027997",
				size = Vector3.new(1.56, 3.67, 1.29),
				relPos = Vector3.new(1.19, 0.37, 0.04),
			},
			LeftLeg = {
				meshId = "rbxassetid://122072428033094",
				textureId = "rbxassetid://114364788050370",
				size = Vector3.new(0.84, 1.16, 1.25),
				relPos = Vector3.new(-0.79, -3.32, -0.16),
			},
			RightLeg = {
				meshId = "rbxassetid://89046061420846",
				textureId = "rbxassetid://119127134329072",
				size = Vector3.new(0.84, 1.16, 1.25),
				relPos = Vector3.new(0.79, -3.32, -0.16),
			},
		},
	},
}

local templateCache = {}
local rigPartCache = {}
-- Estruturas e rochas: colisao precisa (o jogador nao atravessa nem pela metade)
local SOLID = {
	ShrineArch = true, SanctuarySpire = true, MultiOrbLamp = true, CrystalLamp = true,
	NaturalBoulder = true, Runestone = true, JapaneseUpgradeHouse = true, BossPalaceTemple = true,
	BossToriiGate = true, JapaneseStoneLantern = true,
}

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
		if SOLID[key] then
			return AssetService:CreateMeshPartAsync(Content.fromUri(spec.meshId), { CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition })
		end
		return AssetService:CreateMeshPartAsync(Content.fromUri(spec.meshId))
	end)
	if not ok or not meshPart then
		templateCache[key] = false
		return nil
	end
	meshPart.Name = key
	meshPart.Anchored = true
	meshPart.CanCollide = SOLID[key] == true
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

function StudioAssets.createRigPartTemplate(rigKey, partName)
	local cacheKey = rigKey .. ":" .. partName
	if rigPartCache[cacheKey] ~= nil then
		return rigPartCache[cacheKey] or nil
	end
	local rigSpec = StudioAssets.RIG_CATALOG[rigKey]
	local pSpec = rigSpec and rigSpec.parts and rigSpec.parts[partName]
	if not pSpec then
		rigPartCache[cacheKey] = false
		return nil
	end
	local ok, meshPart = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromUri(pSpec.meshId))
	end)
	if not ok or not meshPart then
		rigPartCache[cacheKey] = false
		return nil
	end
	meshPart.Name = partName
	meshPart.Anchored = false
	meshPart.CanCollide = false
	meshPart.CanTouch = false
	meshPart.CanQuery = false
	meshPart.Massless = true
	meshPart.CastShadow = true
	meshPart.Material = Enum.Material.SmoothPlastic
	meshPart.Color = Color3.new(1, 1, 1)
	if pSpec.textureId then
		pcall(function()
			meshPart.TextureContent = Content.fromUri(pSpec.textureId)
		end)
	end
	rigPartCache[cacheKey] = meshPart
	return meshPart
end

return StudioAssets
