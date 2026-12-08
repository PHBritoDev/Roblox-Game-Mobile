-- V42: regioes de mundo aberto alem da Floresta Sakura (Mundo I).
-- UM UNICO MUNDO CONTINUO (sul -> norte): Floresta Sakura -> passo nas montanhas -> Terras de Ignivar ->
-- Passo do Abismo -> Abismo de Malakar -> Mirante Celeste + correntes de vento -> Arquipelago de Aurelion.
-- Coordenadas "local" sao relativas a origin; +Z = sul (chegada), -Z = norte (dominio final).
-- Dificuldade cresce com a distancia do ponto de chegada; chefes tem dominios proprios.
local WorldRegions = {}

WorldRegions.SAKURA_PORTAL = Vector3.new(34, 0, 100)

WorldRegions.LIST = {
	{
		id = "Lava",
		order = 2,
		displayName = "Terras de Ignivar",
		subtitle = "Mundo II — O Vulcao Desperto",
		origin = Vector3.new(0, 0, -3000),
		half = 2200,
		spawnLocal = Vector3.new(0, 0, 1760),
		portalLocal = Vector3.new(-46, 0, 1830),
		recommendedLevel = 8,
		-- Zonas de inimigos: quanto mais longe da chegada, mais forte
		enemyZones = {
			-- 08/12: o mais fraco (Ticao) um pouco menos numeroso, agora com mais combos/IA; o segundo (Brutamontes) mais presente
			{ key = "LavaWeak_N2", name = "Planicie das Fendas Rubras", at = Vector3.new(-380, 0, 1380), count = 3, radius = 30 },
			{ key = "LavaWeak_N2", name = "Campos de Cinza Quente", at = Vector3.new(380, 0, 1300), count = 3, radius = 30 },
			{ key = "LavaWeak_N2", name = "Clareira dos Tocos", at = Vector3.new(-30, 0, 1080), count = 3, radius = 26 },
			-- mais inimigos de hierarquia baixa logo apos o spawn (grupos separados, sem misturar especies)
			{ key = "LavaWeak_N2", name = "Trilha das Brasas", at = Vector3.new(-220, 0, 1560), count = 3, radius = 28 },
			{ key = "LavaWeak_N2", name = "Vale das Cinzas", at = Vector3.new(250, 0, 1540), count = 3, radius = 28 },
			{ key = "LavaWeak_N2b", name = "Encosta de Escoria", at = Vector3.new(-320, 0, 780), count = 4, radius = 30 },
			{ key = "LavaWeak_N2b", name = "Leito Rachado", at = Vector3.new(320, 0, 760), count = 4, radius = 30 },
			{ key = "LavaWeak_N2b", name = "Fendas do Poente", at = Vector3.new(-660, 0, 1000), count = 4, radius = 30 },
			{ key = "LavaWeak_N2b", name = "Sulfatara do Leste", at = Vector3.new(560, 0, 980), count = 4, radius = 30 },
			{ key = "LavaStrong_N3", name = "Bosque Carbonizado", at = Vector3.new(-900, 0, 640), count = 3, radius = 34 },
			{ key = "LavaStrong_N3", name = "Campo das Laminas de Obsidiana", at = Vector3.new(-40, 0, 420), count = 3, radius = 34 },
			{ key = "LavaStrong_N3", name = "Mirante do Canion", at = Vector3.new(1080, 0, 700), count = 3, radius = 30 },
			-- trechos de 60-100 m que ficavam vazios no caminho principal (chegada -> cratera)
			{ key = "LavaStrong_N3", name = "Estrada da Cinza", at = Vector3.new(0, 0, 90), count = 2, radius = 30 },
			{ key = "LavaStrong_N3", name = "Fenda do Vapor", at = Vector3.new(640, 0, 260), count = 2, radius = 30 },
			{ key = "LavaStrong_N3", name = "Rampa das Escorias", at = Vector3.new(-620, 0, 300), count = 2, radius = 30 },
			{ key = "LavaStrong_N3b", name = "Sentinelas do Sope Oeste", at = Vector3.new(-430, 0, -250), count = 3, radius = 32 },
			{ key = "LavaStrong_N3b", name = "Sentinelas do Sope Leste", at = Vector3.new(440, 0, -280), count = 3, radius = 32 },
		},
		-- Dominios: arenas de chefes com arquitetura propria
		domains = {
			{ key = "LavaMini_Chains", name = "Fortaleza da Ponte Acorrentada", at = Vector3.new(-1150, 0, -150), kind = "mini" },
			{ key = "LavaMini_Cauldron", name = "Caldeirao Abissal", at = Vector3.new(1100, 0, -250), kind = "mini" },
			{ key = "LavaBoss", name = "Trono da Cratera de Ignivar", at = Vector3.new(0, 0, -900), kind = "boss" },
		},
		-- ceu autoral (gradiente gerado pelo projeto: tools/sky/skygen.ps1)
		skybox = { Rt = 103220382569218, Lf = 80537122566531, Up = 138203187745284, Dn = 94573742468982, Bk = 115436688177728, Ft = 98031036334227 },
		lighting = {
			clock = 16.5,
			brightness = 2.6,
			ambient = Color3.fromRGB(70, 46, 46),
			outdoor = Color3.fromRGB(132, 92, 84),
			sunTint = Color3.fromRGB(255, 170, 110),
			shadeTint = Color3.fromRGB(70, 40, 60),
			exposure = 0.1,
			atmColor = Color3.fromRGB(130, 96, 88),
			atmDecay = Color3.fromRGB(64, 34, 40),
			atmDensity = 0.1,
			atmHaze = 0.9,
			atmGlare = 0.5,
			atmOffset = 0.2,
			bloom = 0.6,
			bloomThreshold = 1.4,
			tint = Color3.fromRGB(255, 238, 228),
			saturation = 0.04,
			contrast = 0.16,
			rays = 0.06,
			stars = 0,
			cloudCover = 0.62,
			cloudDensity = 0.5,
			cloudColor = Color3.fromRGB(110, 80, 78),
			envDiffuse = 0.45,
			envSpecular = 0.5,
			geoLatitude = 18,
		},
		audio = {
			bed = { id = "rbxassetid://9112795583", volume = 0.16, pitch = 0.82 }, -- Hollow Rumble 3 (ProSoundEffects)
			oneShots = {
				{ id = "rbxassetid://9120014718", volume = 0.22, pitchMin = 0.45, pitchMax = 0.62, gapMin = 38, gapMax = 80 }, -- Thunder Airy Whomps (grave = ronco do vulcao)
			},
			music = { "rbxassetid://75393540406869", "rbxassetid://95890930306933" }, -- Hatenashi Pass / Nachi Falls (DistrokidOfficial)
			musicVolume = 0.2,
			silenceMin = 70,
			silenceMax = 140,
			fire = { id = "rbxassetid://109494611784143", volume = 0.5 }, -- Kaminfeuer (fogueira) para braseiros/acampamento
		},
	},
}

table.insert(WorldRegions.LIST, {
	id = "Inferno",
	order = 3,
	displayName = "Abismo de Emperathor",
	subtitle = "Mundo III — O Reino Infernal",
	origin = Vector3.new(0, 0, -7200),
	half = 2000,
	spawnLocal = Vector3.new(0, 0, 1650),
	portalLocal = Vector3.new(-52, 0, 1720),
	recommendedLevel = 16,
	enemyZones = {
		{ key = "InfernoWeak_N2", name = "Campos de Ossos Oeste", at = Vector3.new(-360, 0, 1240), count = 4, radius = 30 },
		{ key = "InfernoWeak_N2", name = "Campos de Ossos Leste", at = Vector3.new(360, 0, 1200), count = 4, radius = 30 },
		{ key = "InfernoWeak_N2", name = "Ossario Central", at = Vector3.new(-60, 0, 960), count = 3, radius = 26 },
		{ key = "InfernoWeak_N2b", name = "Margem Carmesim", at = Vector3.new(-420, 0, 420), count = 4, radius = 30 },
		{ key = "InfernoWeak_N2b", name = "Vigia das Brasas", at = Vector3.new(420, 0, 380), count = 4, radius = 30 },
		{ key = "InfernoStrong_N3", name = "Floresta de Agulhas", at = Vector3.new(-700, 0, 560), count = 3, radius = 34 },
		{ key = "InfernoStrong_N3", name = "Cemiterio das Laminas", at = Vector3.new(700, 0, 700), count = 3, radius = 34 },
		{ key = "InfernoStrong_N3b", name = "Passo do Lamento", at = Vector3.new(-320, 0, -40), count = 3, radius = 30 },
		{ key = "InfernoStrong_N3b", name = "Passo da Vigilia", at = Vector3.new(360, 0, -90), count = 3, radius = 30 },
		{ key = "InfernoStrong_N3b", name = "Guarda da Escadaria", at = Vector3.new(0, 0, -900), count = 4, radius = 30 },
		-- 08/12: grupos nos trechos vazios entre a chegada e a cidadela
		{ key = "InfernoWeak_N2", name = "Estrada dos Ossos", at = Vector3.new(0, 0, 1380), count = 2, radius = 26 },
		{ key = "InfernoWeak_N2b", name = "Trilha Rubra", at = Vector3.new(0, 0, 440), count = 3, radius = 30 },
		{ key = "InfernoStrong_N3b", name = "Rota do Arauto", at = Vector3.new(0, 0, -480), count = 2, radius = 30 },
	},
	domains = {
		{ key = "InfernoMini_Skulls", name = "Arena dos Cranios Gemeos", at = Vector3.new(-950, 0, -500), kind = "mini" },
		{ key = "InfernoMini_Pinnacle", name = "Pinaculo da Chama Rubra", at = Vector3.new(950, 0, -430), kind = "mini" }, -- centro da mesa (antes: dentro do cristal)
		{ key = "InfernoBoss", name = "Cidadela de Emperathor", at = Vector3.new(0, 0, -1356), kind = "boss" },
	},
	skybox = { Rt = 107498476219748, Lf = 132873130717507, Up = 83541245615262, Dn = 106182490139153, Bk = 123799285144610, Ft = 78886007439899 },
	lighting = {
		clock = 16.9,
		brightness = 2.6,
		-- v60: sombras mais legiveis (antes o chao ficava preto chapado e o boss sumia no vermelho)
		ambient = Color3.fromRGB(98, 66, 78),
		outdoor = Color3.fromRGB(138, 108, 120),
		sunTint = Color3.fromRGB(255, 186, 165),
		shadeTint = Color3.fromRGB(70, 34, 84),
		exposure = 0.3,
		atmColor = Color3.fromRGB(104, 62, 70),
		atmDecay = Color3.fromRGB(56, 20, 38),
		atmDensity = 0.12,
		atmHaze = 1.1,
		atmGlare = 0.4,
		atmOffset = 0.2,
		bloom = 0.65,
		bloomThreshold = 1.3,
		tint = Color3.fromRGB(255, 244, 244),
		saturation = -0.14,
		contrast = 0.08,
		rays = 0.05,
		stars = 0,
		cloudCover = 0.7,
		cloudDensity = 0.55,
		cloudColor = Color3.fromRGB(70, 40, 50),
		envDiffuse = 0.4,
		envSpecular = 0.5,
		geoLatitude = 22,
	},
	airFx = "Inferno",
	audio = {
		bed = { id = "rbxassetid://9112795571", volume = 0.15, pitch = 0.7 }, -- Hollow Rumble 2 (ProSoundEffects)
		oneShots = {
			{ id = "rbxassetid://9120014718", volume = 0.2, pitchMin = 0.32, pitchMax = 0.45, gapMin = 45, gapMax = 95 },
		},
		music = { "rbxassetid://9039981319" }, -- Nights (APM Music, Dark Soundscapes)
		musicVolume = 0.16,
		silenceMin = 90,
		silenceMax = 170,
		fire = { id = "rbxassetid://109494611784143", volume = 0.4 },
	},
})

table.insert(WorldRegions.LIST, {
	id = "Sky",
	order = 4,
	displayName = "Arquipelago de Aurelion",
	subtitle = "Mundo IV — O Ceu Partido",
	origin = Vector3.new(0, 700, -11400),
	half = 2200,
	spawnLocal = Vector3.new(0, 0, 1700),
	portalLocal = Vector3.new(-56, 0, 1770),
	recommendedLevel = 26,
	fallRescueY = -480,
	enemyZones = {
		{ key = "SkyWeak_N2", name = "Jardim das Glicinias", at = Vector3.new(-430, 0, 1300), count = 4, radius = 30 },
		{ key = "SkyWeak_N2", name = "Prado dos Ventos", at = Vector3.new(400, 0, 1260), count = 4, radius = 30 },
		{ key = "SkyWeak_N2", name = "Ruinas Brancas", at = Vector3.new(-30, 0, 990), count = 3, radius = 24 },
		{ key = "SkyWeak_N2b", name = "Bosque Lilas", at = Vector3.new(-720, 0, 880), count = 4, radius = 30 },
		{ key = "SkyWeak_N2b", name = "Cascata Celeste", at = Vector3.new(620, 0, 860), count = 4, radius = 30 },
		{ key = "SkyStrong_N3", name = "Santuario dos Cristais", at = Vector3.new(-300, 0, 520), count = 3, radius = 34 },
		{ key = "SkyStrong_N3", name = "Terracos de Marmore", at = Vector3.new(460, 0, 440), count = 3, radius = 34 },
		{ key = "SkyStrong_N3b", name = "Praca dos Anjos", at = Vector3.new(0, 0, 120), count = 4, radius = 36 },
	},
	domains = {
		{ key = "SkyMini_Seraphel", name = "Jardim Suspenso de Seraphel", at = Vector3.new(-900, 0, -180), kind = "mini" },
		{ key = "SkyMini_Observatory", name = "Observatorio Estelar", at = Vector3.new(920, 0, -220), kind = "mini" },
		{ key = "SkyBoss", name = "Palacio de Aurelion", at = Vector3.new(0, 0, -1150), kind = "boss" },
	},
	skybox = { Rt = 76538644987709, Lf = 75497268114321, Up = 110586661047544, Dn = 116260877980085, Bk = 125687828338304, Ft = 87720305879731 },
	lighting = {
		clock = 17.4,
		brightness = 3,
		ambient = Color3.fromRGB(118, 100, 140),
		outdoor = Color3.fromRGB(168, 150, 190),
		sunTint = Color3.fromRGB(255, 206, 176),
		shadeTint = Color3.fromRGB(120, 100, 176),
		exposure = 0.1,
		atmColor = Color3.fromRGB(222, 196, 232),
		atmDecay = Color3.fromRGB(150, 122, 192),
		atmDensity = 0.14,
		atmHaze = 0.95,
		atmGlare = 0.6,
		atmOffset = 0.28,
		bloom = 0.7,
		bloomThreshold = 1.3,
		tint = Color3.fromRGB(255, 246, 250),
		saturation = 0.08,
		contrast = 0.1,
		rays = 0.12,
		stars = 0,
		cloudCover = 0.48,
		cloudDensity = 0.42,
		cloudColor = Color3.fromRGB(255, 230, 240),
		envDiffuse = 0.8,
		envSpecular = 0.6,
		geoLatitude = 30,
	},
	airFx = "Sky",
	audio = {
		music = { "rbxassetid://97824279873255", "rbxassetid://132801504449216", "rbxassetid://84614727409655" }, -- Koya Dawn / Moon over Hiei / Fuji Sengen Mist (DistrokidOfficial)
		musicVolume = 0.22,
		silenceMin = 50,
		silenceMax = 110,
	},
})

-- Sem portais: o mundo e continuo (mantido vazio por compatibilidade)
WorldRegions.EXTRA_PORTALS = {}

-- Floresta Sakura: quadrado -800..800 (X/Z) centrado na origem
WorldRegions.SAKURA_HALF = 800
-- saida norte da floresta (trilha -> Passo das Cinzas Rosadas -> Acampamento das Cinzas)
WorldRegions.SAKURA_EXIT = Vector3.new(200, 0, -800)

-- Passos entre regioes vizinhas em coordenadas de MUNDO: as duas regioes esculpem o mesmo vale,
-- entao a emenda na fronteira fica continua. pts = { x, z, altura do piso }
WorldRegions.PASSES = {
	{
		name = "Passo do Abismo",
		hw = 40,
		wall = 230,
		pts = { { -1250, -4250, 16 }, { -1080, -4750, 28 }, { -760, -5080, 36 }, { -700, -5200, 38 }, { -700, -5320, 36 }, { -520, -5450, 20 }, { -260, -5540, 13 }, { -60, -5580, 10 } },
	},
}

-- Mirante Celeste (fim da trilha ao norte da Cidadela): de la as correntes de vento sobem ate as ilhas
WorldRegions.SKY_LOOKOUT = Vector3.new(40, 0, -9180)
-- correntes de vento: de -> para (Y resolvido pelo chao no servidor)
WorldRegions.WIND_CURRENTS = {
	{ from = Vector3.new(40, 0, -9172), to = Vector3.new(60, 0, -9312), name = "Corrente do Mirante" },
	{ from = Vector3.new(60, 0, -9346), to = Vector3.new(-45, 0, -9392), name = "Corrente dos Degraus" },
	{ from = Vector3.new(-50, 0, -9428), to = Vector3.new(0, 0, -9610), name = "Corrente de Aurelion" },
	-- volta: da Ilha do Primeiro Vento ate o Mirante (descida planada)
	{ from = Vector3.new(40, 0, -9562), to = Vector3.new(20, 0, -9150), name = "Corrente Descendente", down = true },
}

WorldRegions.BY_ID = {}
for _, r in ipairs(WorldRegions.LIST) do
	WorldRegions.BY_ID[r.id] = r
end

function WorldRegions.toWorld(region, localPos)
	return region.origin + localPos
end

function WorldRegions.inSakura(pos)
	return math.abs(pos.X) <= WorldRegions.SAKURA_HALF and math.abs(pos.Z) <= WorldRegions.SAKURA_HALF
end

-- Regiao na posicao (nil = Floresta Sakura). Fora de todas as caixas: a mais proxima (ate 600 studs).
function WorldRegions.regionAt(pos)
	if WorldRegions.inSakura(pos) then
		return nil
	end
	local best, bestD = nil, 600
	for _, r in ipairs(WorldRegions.LIST) do
		local d = pos - r.origin
		local out = math.max(math.abs(d.X) - r.half, math.abs(d.Z) - r.half, 0)
		if out <= 0 then
			return r
		end
		if out < bestD then
			best, bestD = r, out
		end
	end
	return best
end

return WorldRegions
