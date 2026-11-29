-- Configuracao centralizada e balanceavel do Mundo 1: Floresta Sakura (RPG).
-- Separa parametros de jogador, inimigos (No 2, No 3, No 4, No 5), territorios, missoes, melhorias e audio.
local CombatConfig = {}

CombatConfig.WORLD_CENTER = Vector3.new(0, 0, 0)
CombatConfig.SPAWN_POS = Vector3.new(0, 2.5, 10)
CombatConfig.GIANT_TREE_POS = Vector3.new(0, 0, -54)
CombatConfig.UPGRADE_HOUSE_POS = Vector3.new(-46, 0, -8)
CombatConfig.QUEST_NPC_POS = Vector3.new(26, 0, -14)

-- Zonas territoriais estritamente separadas (mapa 1600x1600: X -800..800, Z -800..800)
CombatConfig.ZONES = {
	-- Zona A: proxima ao spawn (130-190 studs), apenas Inimigos No 2
	ZoneA = {
		{ name = "Clareira Sudeste A1", center = Vector3.new(135, 0, 125), radius = 44, count = 3 },
		{ name = "Clareira Sudoeste A2", center = Vector3.new(-140, 0, 125), radius = 44, count = 3 },
		{ name = "Bosque Leste Proximo A3", center = Vector3.new(165, 0, -45), radius = 42, count = 3 },
	},
	-- Zona B: mais profunda na floresta (290-370 studs), apenas Inimigos No 3
	ZoneB = {
		{ name = "Mata Profunda Leste B1", center = Vector3.new(330, 0, -170), radius = 52, count = 3 },
		{ name = "Mata Profunda Oeste B2", center = Vector3.new(-330, 0, -165), radius = 52, count = 3 },
		{ name = "Mata Profunda Sul B3", center = Vector3.new(15, 0, 330), radius = 54, count = 3 },
	},
	-- Zona C: territorios proprios de Mini Boss (450-510 studs), apenas Mini Boss No 4
	ZoneC = {
		{ name = "Territorio das Raizes Nordeste C1", center = Vector3.new(375, 0, -375), radius = 56, count = 1 },
		{ name = "Territorio das Raizes Noroeste C2", center = Vector3.new(-375, 0, -375), radius = 56, count = 1 },
	},
	-- Zona D: 3 arenas exclusivas e muito distantes (>620 studs) do Boss Final No 5
	ZoneD = {
		{ name = "Santuario da Lua Rosa — Norte", center = Vector3.new(0, 0, -630), palaceOffset = Vector3.new(0, 0, -64), yaw = 0 },
		{ name = "Santuario do Crepusculo — Leste", center = Vector3.new(630, 0, 130), palaceOffset = Vector3.new(64, 0, 0), yaw = -math.pi * 0.5 },
		{ name = "Santuario das Petalas Antigas — Oeste", center = Vector3.new(-630, 0, 130), palaceOffset = Vector3.new(-64, 0, 0), yaw = math.pi * 0.5 },
	},
}

-- Parametros do Jogador (No 1 — Tung Tung Sahur)
CombatConfig.PLAYER = {
	BaseMaxHealth = 180,
	WalkSpeed = 17,
	RunSpeed = 27,
	JumpPower = 54,
	DoubleJumpImpulse = 58,
	DashSpeed = 72,
	DashDuration = 0.22,
	DashCooldown = 1.65,
	DashIFrameDuration = 0.28,
	AttackRange = 11.5,
	BaseDamage = 24,
	ComboMultipliers = { 1.0, 1.15, 1.35, 1.85 },
	ComboCooldown = 0.34,
	CritChance = 0.18,
	CritMultiplier = 1.65,
	SpecialDamageMultiplier = 2.8,
	SpecialRange = 17,
	SpecialCooldown = 5.5,
}

-- Categorias de inimigos com IA, escala, arma e recompensas separadas para balanceamento
CombatConfig.ENEMIES = {
	EnemyWeak_N2 = {
		tier = 2,
		displayName = "Broto Sakura (N.2)",
		assetKey = "EnemyWeak_N2",
		weaponKey = "WeaponSakuraStaff_N7",
		weaponScale = 0.85,
		dualWeapon = false,
		maxHealth = 110,
		walkSpeed = 14,
		chaseSpeed = 19,
		aggroRange = 46,
		leashRange = 64,
		attackRange = 7.5,
		damage = 12,
		attackWindup = 0.45,
		attackCooldown = 1.65,
		dashCooldown = 7.2,
		dashSpeed = 38,
		jumpEnabled = false,
		airCombat = false,
		hasTail = false,
		hasWings = false,
		respawnTime = 16,
		essenceReward = 20,
		vfxColor = Color3.fromRGB(255, 178, 214),
	},
	EnemyStrong_N3 = {
		tier = 3,
		displayName = "Guardiao de Casca (N.3)",
		assetKey = "EnemyStrong_N3",
		weaponKey = "WeaponSakuraStaff_N7",
		weaponScale = 1.28,
		dualWeapon = false,
		maxHealth = 240,
		walkSpeed = 16,
		chaseSpeed = 23,
		aggroRange = 54,
		leashRange = 74,
		attackRange = 10.5,
		damage = 22,
		attackWindup = 0.42,
		attackCooldown = 1.35,
		dashCooldown = 3.8,
		dashSpeed = 52,
		jumpEnabled = false,
		airCombat = false,
		hasTail = false,
		hasWings = false,
		respawnTime = 24,
		essenceReward = 45,
		vfxColor = Color3.fromRGB(242, 92, 178),
	},
	MiniBoss_N4 = {
		tier = 4,
		displayName = "Espirito das Raizes — Mini Boss (N.4)",
		assetKey = "MiniBoss_N4",
		weaponKey = "WeaponSakuraScythe",
		weaponScale = 1.15,
		dualWeapon = true,
		maxHealth = 780,
		walkSpeed = 18,
		chaseSpeed = 27,
		aggroRange = 58,
		leashRange = 78,
		attackRange = 13.5,
		damage = 34,
		attackWindup = 0.52,
		attackCooldown = 1.45,
		dashCooldown = 2.8,
		dashSpeed = 62,
		jumpEnabled = true,
		airCombat = false,
		hasTail = true,
		hasWings = false,
		respawnTime = 45,
		essenceReward = 140,
		vfxColor = Color3.fromRGB(235, 58, 178),
	},
	FinalBoss_N5 = {
		tier = 5,
		displayName = "Soberano da Sakura Eterna — Boss Final (N.5)",
		assetKey = "FinalBoss_N5",
		weaponKey = "WeaponTriBladeHalberd_N8",
		weaponScale = 1.32,
		dualWeapon = false,
		maxHealth = 1950,
		walkSpeed = 20,
		chaseSpeed = 30,
		aggroRange = 78,
		leashRange = 94,
		attackRange = 17.5,
		damage = 46,
		attackWindup = 0.58,
		attackCooldown = 1.40,
		dashCooldown = 2.5,
		dashSpeed = 72,
		jumpEnabled = true,
		airCombat = true,
		hasTail = false,
		hasWings = true,
		respawnTime = 75,
		essenceReward = 450,
		vfxColor = Color3.fromRGB(255, 86, 198),
	},
}

-- Progressao de Missoes do NPC Encapuzado
CombatConfig.QUESTS = {
	{
		id = 1,
		title = "Sussurros na Clareira",
		dialogue = "Os Brotos Sakura corrompidos se aproximam da praca. Purifique 4 deles nas clareiras proximas (Zona A).",
		targetTier = 2,
		required = 4,
		rewardEssence = 80,
	},
	{
		id = 2,
		title = "Raizes da Floresta Profunda",
		dialogue = "Voce sobreviveu aos primeiros. Mais fundo na mata (Zona B), os Guardioes de Casca vigiam as trilhas. Derrote 3 deles.",
		targetTier = 3,
		required = 3,
		rewardEssence = 160,
	},
	{
		id = 3,
		title = "O Ceifador de Três Olhos",
		dialogue = "Nos territorios ao norte (Zona C), o Espirito das Raizes empunha foices gemeas e golpeia com sua cauda. Vença 1 Mini Boss.",
		targetTier = 4,
		required = 1,
		rewardEssence = 320,
	},
	{
		id = 4,
		title = "O Soberano da Lua Rosa",
		dialogue = "Os tres Santuarios distantes (Zona D) aguardam. Enfrente o Soberano da Sakura Eterna em campo aberto e quebre o selo.",
		targetTier = 5,
		required = 1,
		rewardEssence = 750,
	},
}

-- Melhorias disponiveis na Casa de Melhorias Japonesa (usando Essencia Sakura)
CombatConfig.UPGRADES = {
	Damage = { name = "Forca da Madeira", baseCost = 50, costStep = 45, maxLevel = 6, bonusPerLevel = 8, desc = "+8 Dano base por nivel" },
	Health = { name = "Casca Ancestral", baseCost = 50, costStep = 40, maxLevel = 6, bonusPerLevel = 35, desc = "+35 Vida maxima por nivel" },
	Speed = { name = "Passo das Petalas", baseCost = 60, costStep = 50, maxLevel = 5, bonusPerLevel = 2.2, desc = "+2.2 Velocidade de corrida" },
	Dash = { name = "Impulso do Vento", baseCost = 70, costStep = 55, maxLevel = 4, bonusPerLevel = 0.22, desc = "-0.22s Recarga do Dash" },
}

-- Audios oficiais gratuitos verificados na Roblox Creator Store (APMOfficial, DistrokidOfficial, ProSoundEffects)
CombatConfig.AUDIO = {
	Music = {
		Exploration = "rbxassetid://119364922573470", -- Cherry Blossoms Falling on Still Water (DistrokidOfficial)
		Alert = "rbxassetid://76098332698422",        -- Zen Garden Dreams (DistrokidOfficial)
		Combat = "rbxassetid://9048331099",           -- Asian Warrior (APMOfficial)
		MiniBoss = "rbxassetid://74553068502659",     -- Taiko Battle March (DistrokidOfficial)
		FinalBoss = "rbxassetid://9046412301",        -- Gekido (APMOfficial)
		FinalBossPhase2 = "rbxassetid://9038214562",  -- Gekido Taikoso (APMOfficial)
		Victory = "rbxassetid://85306343352603",      -- The Last Sunset in Japan (DistrokidOfficial)
	},
	Ambient = {
		ForestBirds = "rbxassetid://9119383479",      -- Sonoma Morning Birds & Leaves (ProSoundEffects)
	},
	SFX = {
		Dash = "rbxassetid://9120704057",             -- Whoosh Combo 4 (ProSoundEffects)
		Swing = "rbxassetid://9120703601",            -- Whoosh Combo 6 (ProSoundEffects)
		Hit = "rbxassetid://9113077334",              -- Air Whoosh Heavy Impact 1 (ProSoundEffects)
		HeavyImpact = "rbxassetid://9120769331",      -- Wind Whoosh Sonic Boom Impact 1 (ProSoundEffects)
		WoodLand = "rbxassetid://9114106631",         -- Dirt/Wood Hits (ProSoundEffects)
	},
}

return CombatConfig
