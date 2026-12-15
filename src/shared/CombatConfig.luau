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
	WalkSpeed = 21, -- v43: mundo aberto maior, deslocamento mais agil
	RunSpeed = 33,
	JumpPower = 54,
	DoubleJumpImpulse = 58,
	DashSpeed = 74,
	DashDuration = 0.2,
	DashCooldown = 0.5, -- avaliado em teste: 0.5s mantem controle sem permitir dash continuo (minimo com melhorias: DashCooldownFloor)
	DashCooldownFloor = 0.38,
	DashIFrameDuration = 0.24,
	AttackRange = 11.5,
	BaseDamage = 24,
	ComboMultipliers = { 1.0, 1.12, 1.3, 1.5, 2.1 },
	-- Atraso ate o quadro de impacto de cada golpe do combo (s) — casado com CombatClips
	ComboImpactDelay = { 0.085, 0.09, 0.17, 0.15, 0.35 },
	SpecialImpactDelay = 0.17,
	ComboCooldown = 0.34,
	CritChance = 0.18,
	CritMultiplier = 1.65,
	SpecialDamageMultiplier = 2.8,
	SpecialRange = 17,
	SpecialCooldown = 5.5,
	-- Combo: 3 golpes validos (que acertaram) em sequencia, cada um dentro da janela, liberam a Finalizacao Acrobatica
	ComboHitWindow = 1.35,
	ComboFinisherHits = 3,
	ComboFinisherRange = 14,
	ComboFinisherMultiplier = 2.2,
	ComboFinisherCooldown = 2.5,
}

-- Escala real do mapa (documentacao Roblox: 1 stud ~ 0.28 m)
CombatConfig.STUDS_PER_METER = 3.57

-- Habilidade inicial do jogador (desbloqueada para todos ao entrar): Ressonancia Tung — tres ondas de energia
CombatConfig.PLAYER_ABILITY = {
	Key = "TungWaves",
	DisplayName = "Ressonancia Tung",
	Cooldown = 8, -- ajustavel (faixa pedida 7-9s)
	Waves = 3,
	WaveInterval = 0.2, -- legado (sem uso): as ondas nascem nas batidas abaixo
	-- 10/12: tres batidas "tung" sincronizadas com a animacao (segundos desde o inicio) e duracao total da animacao
	Beats = { 0.30, 0.62, 1.02 },
	Duration = 1.55,
	WaveSpeed = 66,
	WaveRange = 52,
	WaveHalfWidth = 5.5,
	DamageMultiplier = 1.0,
	Color = Color3.fromRGB(255, 196, 92), -- ambar/dourado de madeira ressonante (identidade propria do jogador)
	Accent = Color3.fromRGB(255, 244, 214),
}

-- Categorias de inimigos com IA, escala, arma e recompensas separadas para balanceamento
CombatConfig.ENEMIES = {
	EnemyWeak_N2 = {
		tier = 2,
		displayName = "Broto Rodopiante",
		level = 2,
		assetKey = "EnemyWeak_N2",
		weaponKey = "WeaponSakuraStaff_N7",
		weaponScale = 0.85,
		dualWeapon = false,
		maxHealth = 110,
		walkSpeed = 14,
		chaseSpeed = 22,
		aggroRange = 46,
		leashRange = 64,
		attackRange = 7.5,
		damage = 12,
		attackWindup = 0.45,
		attackCooldown = 1.65,
		dashCooldown = 3.6,
		dashSpeed = 38,
		jumpEnabled = false,
		airCombat = false,
		hasTail = false,
		hasWings = false,
		respawnTime = 16,
		essenceReward = 20,
		vfxColor = Color3.fromRGB(255, 178, 214),
		-- 14/12 Giro de Petalas (substitui o Ciclone de Galhos): antecipacao -> giro que persegue com curva limitada ->
		-- petalas se soltam e o broto fica tonto. dmgTick multiplica 'damage'.
		petalWhirl = { cooldown = 9, windup = 0.6, duration = 2.6, radius = 7.5, tick = 0.32, dmgTick = 0.42, moveSpeed = 13,
			turnRate = 2.4, recover = 0.85, triggerRange = 15 },
		sidestep = { cooldown = 4.5, chance = 0.35, speed = 40, duration = 0.24 },
		jumpHop = { cooldown = 4.0, height = 9 },
	},
	EnemyStrong_N3 = {
		tier = 3,
		displayName = "Guardiao de Casca",
		level = 5,
		assetKey = "EnemyStrong_N3",
		weaponKey = "WeaponSakuraStaff_N7",
		weaponScale = 1.28,
		dualWeapon = false,
		maxHealth = 240,
		walkSpeed = 16,
		chaseSpeed = 26,
		aggroRange = 54,
		leashRange = 74,
		attackRange = 10.5,
		damage = 22,
		attackWindup = 0.42,
		attackCooldown = 1.35,
		dashCooldown = 2.2,
		dashSpeed = 52,
		jumpEnabled = false,
		airCombat = false,
		hasTail = false,
		hasWings = false,
		respawnTime = 24,
		essenceReward = 45,
		vfxColor = Color3.fromRGB(242, 92, 178),
		-- 14/12 Flor Predatoria (substitui a Esfera de Petalas): invoca uma flor carnivora que cospe 3 esferas de nectar
		-- acido. impactDmg multiplica 'damage'; acido/poca em dano por segundo.
		predatorBloom = { cooldown = 11, castT = 0.7, emergeT = 0.95, shots = 3, shotGap = 0.55, height = 8, orbSpeed = 44,
			gravity = 26, orbR = 1.5, splashR = 4, impactDmg = 0.6, acidDur = 4, acidDps = 4, puddleR = 4.8, puddleLife = 5,
			puddleDps = 3, minRange = 11, maxRange = 58 },
		sidestep = { cooldown = 3.2, chance = 0.55, speed = 46, duration = 0.28 },
	},
	MiniBoss_N4 = {
		tier = 4,
		displayName = "Espirito das Raizes — Mini Boss (N.4)",
		level = 9,
		assetKey = "MiniBoss_N4",
		weaponKey = "WeaponSakuraScythe",
		weaponScale = 1.15,
		dualWeapon = true,
		maxHealth = 780,
		walkSpeed = 18,
		chaseSpeed = 31,
		aggroRange = 58,
		leashRange = 78,
		attackRange = 13.5,
		damage = 34,
		attackWindup = 0.52,
		attackCooldown = 1.45,
		dashCooldown = 1.4,
		dashSpeed = 62,
		jumpEnabled = true,
		airCombat = false,
		hasTail = true,
		hasWings = false,
		respawnTime = 45,
		essenceReward = 140,
		vfxColor = Color3.fromRGB(235, 58, 178),
		-- 15/12: chicote da cauda removido (pedido do criador). Agarrao com a cauda + arremesso contra arvore e Corte
		-- Duplo em X. Danos multiplicam 'damage'. fellForce = forca minima (0..1) para derrubar a arvore.
		tailThrow = { cooldown = 14, windup = 0.9, range = 22, hold = 1.0, grabDmg = 0.4, impactDmg = 0.9, up = 14, maxSpeed = 135,
			fellForce = 0.5, interruptStun = 1.3 },
		crossCut = { cooldown = 8, windup = 0.6, speed = 46, life = 1.5, radius = 6.5, homing = 0.9, dmg = 0.75, minRange = 12, maxRange = 60 },
	},
	FinalBoss_N5 = {
		tier = 5,
		displayName = "Rei Sakura",
		level = 12,
		assetKey = "FinalBoss_N5",
		weaponKey = "WeaponTriBladeHalberd_N8",
		weaponScale = 1.32,
		dualWeapon = false,
		maxHealth = 1950,
		walkSpeed = 20,
		chaseSpeed = 34,
		aggroRange = 78,
		leashRange = 94,
		attackRange = 17.5,
		damage = 46,
		attackWindup = 0.58,
		attackCooldown = 1.40,
		dashCooldown = 1.1,
		dashSpeed = 72,
		jumpEnabled = true,
		airCombat = true,
		hasTail = false,
		hasWings = true,
		respawnTime = 75,
		essenceReward = 450,
		vfxColor = Color3.fromRGB(255, 86, 198),
		grab = { cooldown = 16, range = 19, windup = 1.0, hold = 0.9, damage = 30, throwSpeed = 96, throwUp = 40, impactBonusDamage = 20 },
		aerial = { followThreshold = 10, maxAir = 34, climbRate = 4.2, cooldown = 5 },
		fury = { threshold = 0.5, damageMult = 1.3, cooldownMult = 0.75, speedMult = 1.15, transformTime = 1.6 },
		-- 15/12: habilidades proprias do Rei (Tornado de Petalas e Execucao Aerea)
		petalTornado = { cooldown = 13, windup = 0.9, duration = 3.4, moveSpeed = 9, spawnGap = 9, pullR = 30, pullSpeed = 13, coreR = 4.5,
			liftH = 10, height = 26, tick = 0.3, tickDmg = 0.12, burstDmg = 0.9, burstR = 13, flingSpeed = 70, flingUp = 42, minRange = 10, maxRange = 42 },
		aerialExec = { cooldown = 15, range = 24, vanish = 0.3, behindDist = 4.5, reaction = 0.32, uppercutRange = 8, missRecover = 1.1, launchDmg = 0.45,
			launchUp = 74, riseT = 0.36, aboveH = 4.5, slamWind = 0.16, slamCatch = 12, slamSpeed = 150, slamDmg = 1.25, quakeR = 14, quakeDmg = 0.5,
			fellR = 16, recover = 0.8, airSkip = 8 },
	},
}

-- Evento global Aurora Sakura (controlado pelo servidor; todos os valores configuraveis)
CombatConfig.AURORA_EVENT = {
	FirstEventDelay = 1500,   -- primeira aurora ~25 min apos o servidor abrir
	Interval = 2700,          -- depois, a cada ~45 min (inicio a inicio)
	WarnLead = 600,           -- aviso antecipado de 10 min
	WarnMarks = { 600, 300, 60, 10 }, -- avisos hierarquicos (sem spam)
	Duration = 300,           -- 5 min de evento
	Transition = 12,          -- dia -> noite (as cortinas surgem em 5-8 s logo depois)
	FadeOut = 10,             -- noite -> dia ao encerrar
	ColorPeriod = 14,         -- segundos por cor do ciclo (mesmo relogio do servidor em todos os clientes)
	-- ciclo de cores baseado SOMENTE nas duas referencias de aurora (verde/azul/turquesa/violeta/magenta)
	Palette = {
		Color3.fromRGB(70, 255, 150),  -- verde boreal
		Color3.fromRGB(60, 225, 215),  -- turquesa
		Color3.fromRGB(70, 130, 255),  -- azul
		Color3.fromRGB(150, 80, 255),  -- violeta
		Color3.fromRGB(240, 80, 220),  -- magenta
	},
	HealthMult = 1.6,         -- +60% de vida
	DamageMult = 1.25,
	CooldownMult = 0.8,       -- mais agressivos
	SpeedMult = 1.08,
	RewardMult = 2.0,         -- Essencia em dobro (XP ainda nao existe no projeto)
	AuroraColorA = Color3.fromRGB(176, 92, 255),
	AuroraColorB = Color3.fromRGB(255, 104, 206),
	AuroraColorC = Color3.fromRGB(96, 230, 214),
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
		dialogue = "Os tres Santuarios distantes (Zona D) aguardam. Enfrente o Rei Sakura em campo aberto e quebre o selo.",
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
	Dash = { name = "Impulso do Vento", baseCost = 70, costStep = 55, maxLevel = 4, bonusPerLevel = 0.03, desc = "-0.03s Recarga do Dash" },
}

-- Audios oficiais gratuitos verificados na Roblox Creator Store (APMOfficial, DistrokidOfficial, ProSoundEffects)
CombatConfig.AUDIO = {
	Music = {
		Exploration = "rbxassetid://119364922573470", -- Cherry Blossoms Falling on Still Water (DistrokidOfficial)
		Alert = "rbxassetid://76098332698422",        -- Zen Garden Dreams (DistrokidOfficial)
		-- V40: trilhas ORIGINAIS de guitarra (sintetizadas pelo projeto em assets/audio, escala miyako-bushi + taiko)
		Combat = "rbxassetid://133938130092579",      -- battle_guitar.ogg (original, 148 BPM)
		MiniBoss = "rbxassetid://133938130092579",    -- battle_guitar.ogg
		FinalBoss = "rbxassetid://86175067749432",    -- boss_guitar.ogg (original, 162 BPM, mais pesada)
		FinalBossPhase2 = "rbxassetid://86175067749432",
		CombatFallback = "rbxassetid://9048331099",   -- Asian Warrior (APMOfficial) caso o envio ainda esteja em moderacao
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

-- V42: variantes regionais dos inimigos (Mundo de Lava, Inferno, Ceu).
-- Mesmo rig/IA da familia base (assetKey), com atributos, nome, cor e poder proprios.
-- Definidas aqui (estaticas) para servidor e cliente enxergarem a mesma tabela.
local function deepCopy(t)
	local c = {}
	for k, v in pairs(t) do
		c[k] = if type(v) == "table" then deepCopy(v) else v
	end
	return c
end

CombatConfig.ENEMY_VARIANTS = {
	-- Mundo de Lava: o fraco daqui ja supera o Boss Final da Sakura em vida por golpe
	LavaWeak_N2 = { base = "EnemyWeak_N2", name = "Brasa Errante", hp = 2.6, dmg = 1.9, reward = 2.6, color = Color3.fromRGB(255, 120, 40), bodyTint = Color3.fromRGB(255, 170, 130), biome = "Lava" },
	LavaWeak_N2b = { base = "EnemyWeak_N2", name = "Brasa Errante Ancia", hp = 3.2, dmg = 2.2, reward = 3.1, color = Color3.fromRGB(255, 96, 28), bodyTint = Color3.fromRGB(240, 140, 110), biome = "Lava" },
	LavaStrong_N3 = { base = "EnemyStrong_N3", name = "Guardiao de Basalto", hp = 2.8, dmg = 2.0, reward = 2.8, color = Color3.fromRGB(255, 84, 24), bodyTint = Color3.fromRGB(200, 120, 100), biome = "Lava" },
	LavaStrong_N3b = { base = "EnemyStrong_N3", name = "Cinzeiro Carbonizado", hp = 3.4, dmg = 2.3, reward = 3.3, color = Color3.fromRGB(255, 60, 20), bodyTint = Color3.fromRGB(150, 96, 84), biome = "Lava" },
	LavaMini_Chains = { base = "MiniBoss_N4", name = "Carcereiro das Correntes — Mini Boss", hp = 3.6, dmg = 2.3, reward = 3.5, color = Color3.fromRGB(255, 110, 30), bodyTint = Color3.fromRGB(170, 120, 110), biome = "Lava" },
	LavaMini_Cauldron = { base = "MiniBoss_N4", name = "Matriarca do Caldeirao — Mini Boss", hp = 3.8, dmg = 2.4, reward = 3.6, color = Color3.fromRGB(255, 70, 20), bodyTint = Color3.fromRGB(190, 110, 90), biome = "Lava" },
	LavaBoss = { base = "FinalBoss_N5", name = "Ignivar, o Vulcânico", hp = 4.2, dmg = 2.6, reward = 4.5, color = Color3.fromRGB(255, 80, 10), bodyTint = Color3.fromRGB(180, 110, 90), biome = "Lava" },
	-- Abismo de Malakar
	InfernoWeak_N2 = { base = "EnemyWeak_N2", name = "Alma Penitente", hp = 4.6, dmg = 3.0, reward = 4.6, color = Color3.fromRGB(190, 70, 255), bodyTint = Color3.fromRGB(150, 90, 110), biome = "Inferno" },
	InfernoWeak_N2b = { base = "EnemyWeak_N2", name = "Alma Penitente Acorrentada", hp = 5.3, dmg = 3.3, reward = 5.2, color = Color3.fromRGB(170, 50, 255), bodyTint = Color3.fromRGB(130, 70, 96), biome = "Inferno" },
	InfernoStrong_N3 = { base = "EnemyStrong_N3", name = "Carrasco de Ossos", hp = 5.0, dmg = 3.2, reward = 5.0, color = Color3.fromRGB(255, 40, 50), bodyTint = Color3.fromRGB(170, 130, 120), biome = "Inferno" },
	InfernoStrong_N3b = { base = "EnemyStrong_N3", name = "Sentinela Carmesim", hp = 5.8, dmg = 3.6, reward = 5.8, color = Color3.fromRGB(255, 30, 40), bodyTint = Color3.fromRGB(120, 60, 66), biome = "Inferno" },
	InfernoMini_Skulls = { base = "MiniBoss_N4", name = "Guardiao dos Cranios Gemeos — Mini Boss", hp = 6.6, dmg = 3.9, reward = 6.5, color = Color3.fromRGB(180, 60, 255), bodyTint = Color3.fromRGB(150, 120, 120), biome = "Inferno" },
	InfernoMini_Pinnacle = { base = "MiniBoss_N4", name = "Arauto da Chama Rubra — Mini Boss", hp = 6.9, dmg = 4.0, reward = 6.8, color = Color3.fromRGB(255, 50, 40), bodyTint = Color3.fromRGB(140, 70, 70), biome = "Inferno" },
	InfernoBoss = { base = "FinalBoss_N5", name = "Emperathor Demon King", hp = 8.0, dmg = 4.4, reward = 8.5, color = Color3.fromRGB(255, 30, 40), bodyTint = Color3.fromRGB(110, 60, 70), biome = "Inferno" },
	-- Arquipelago de Aurelion
	SkyWeak_N2 = { base = "EnemyWeak_N2", name = "Fada do Vento", hp = 9.0, dmg = 5.0, reward = 9.0, color = Color3.fromRGB(150, 210, 255), bodyTint = Color3.fromRGB(236, 230, 255), biome = "Sky" },
	SkyWeak_N2b = { base = "EnemyWeak_N2", name = "Fada da Tempestade", hp = 10.2, dmg = 5.5, reward = 10, color = Color3.fromRGB(120, 180, 255), bodyTint = Color3.fromRGB(210, 214, 255), biome = "Sky" },
	SkyStrong_N3 = { base = "EnemyStrong_N3", name = "Sentinela Alada", hp = 9.8, dmg = 5.4, reward = 9.8, color = Color3.fromRGB(255, 220, 140), bodyTint = Color3.fromRGB(246, 236, 220), biome = "Sky" },
	SkyStrong_N3b = { base = "EnemyStrong_N3", name = "Paladino Celeste", hp = 11.2, dmg = 6.0, reward = 11, color = Color3.fromRGB(255, 200, 110), bodyTint = Color3.fromRGB(230, 220, 200), biome = "Sky" },
	SkyMini_Seraphel = { base = "MiniBoss_N4", name = "Seraphel, Jardineira dos Ventos — Mini Boss", hp = 12.5, dmg = 6.6, reward = 12.5, color = Color3.fromRGB(160, 220, 255), bodyTint = Color3.fromRGB(240, 240, 255), biome = "Sky" },
	SkyMini_Observatory = { base = "MiniBoss_N4", name = "Oraculo Estelar — Mini Boss", hp = 13, dmg = 6.8, reward = 13, color = Color3.fromRGB(200, 160, 255), bodyTint = Color3.fromRGB(226, 214, 255), biome = "Sky" },
	SkyBoss = { base = "FinalBoss_N5", name = "Aurelion, a Divindade Suprema", hp = 15, dmg = 7.4, reward = 15, color = Color3.fromRGB(255, 220, 130), bodyTint = Color3.fromRGB(250, 240, 220), biome = "Sky" },
}

for key, v in pairs(CombatConfig.ENEMY_VARIANTS) do
	local baseSpec = CombatConfig.ENEMIES[v.base]
	if baseSpec then
		local spec = deepCopy(baseSpec)
		spec.displayName = v.name
		spec.maxHealth = math.floor(baseSpec.maxHealth * v.hp + 0.5)
		spec.damage = math.floor(baseSpec.damage * v.dmg + 0.5)
		spec.essenceReward = math.floor((baseSpec.essenceReward or 10) * v.reward + 0.5)
		local function scaleDamage(t)
			for k, val in pairs(t) do
				if type(val) == "table" then
					scaleDamage(val)
				elseif type(val) == "number" and type(k) == "string" and k ~= "damage" and k:lower():find("damage$") then
					t[k] = math.floor(val * v.dmg + 0.5)
				end
			end
		end
		scaleDamage(spec)
		spec.vfxColor = v.color
		spec.bodyTint = v.bodyTint
		spec.biome = v.biome
		spec.variantOf = v.base
		-- poderes proprios do Rei Sakura nao passam para as variantes de outros mundos (cada chefe tem o seu)
		spec.petalTornado = nil
		spec.aerialExec = nil
		local baseLv = ({ Lava = 14, Inferno = 26, Sky = 40 })[v.biome] or 1
		spec.level = baseLv + ({ [2] = 0, [3] = 3, [4] = 7, [5] = 10 })[spec.tier] + (if string.sub(key, -1) == "b" then 1 else 0)
		CombatConfig.ENEMIES[key] = spec
	end
end

-- Corpos 25% maiores (CharacterRigBuilder.BODY_SCALE): alcance dos golpes acompanha o tamanho
CombatConfig.BODY_SCALE = 1.25
for _, spec in pairs(CombatConfig.ENEMIES) do
	if spec.attackRange then
		spec.attackRange *= CombatConfig.BODY_SCALE
	end
end
CombatConfig.PLAYER.WalkSpeed = math.floor(CombatConfig.PLAYER.WalkSpeed * 1.1 + 0.5) -- passada maior
CombatConfig.PLAYER.AttackRange *= CombatConfig.BODY_SCALE
-- Ritmo de ataque do jogador 30% mais lento (pedido do criador): cooldown, quadro de impacto e clipes
CombatConfig.PLAYER.AttackSpeed = 0.7
do
	local P = CombatConfig.PLAYER
	P.ComboCooldown /= P.AttackSpeed
	P.SpecialImpactDelay /= P.AttackSpeed
	for i, d in ipairs(P.ComboImpactDelay) do
		P.ComboImpactDelay[i] = d / P.AttackSpeed
	end
	P.ComboHitWindow = math.max(P.ComboHitWindow, 1.35 / P.AttackSpeed * 0.85)
end
CombatConfig.PLAYER.JumpPower = math.floor(CombatConfig.PLAYER.JumpPower * 1.08 + 0.5)

return CombatConfig
