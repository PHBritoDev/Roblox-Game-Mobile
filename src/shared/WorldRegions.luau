-- V42: regioes de mundo aberto alem da Floresta Sakura (Mundo I).
-- Cada regiao e um "planeta" proprio, longe o bastante para nao ser visto das outras.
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
		origin = Vector3.new(0, 0, -6500),
		half = 2200,
		spawnLocal = Vector3.new(0, 0, 1760),
		portalLocal = Vector3.new(-46, 0, 1830),
		recommendedLevel = 8,
		-- Zonas de inimigos: quanto mais longe da chegada, mais forte
		enemyZones = {
			{ key = "LavaWeak_N2", name = "Planicie das Fendas Rubras", at = Vector3.new(-380, 0, 1380), count = 4, radius = 30 },
			{ key = "LavaWeak_N2", name = "Campos de Cinza Quente", at = Vector3.new(380, 0, 1300), count = 4, radius = 30 },
			{ key = "LavaWeak_N2", name = "Clareira dos Tocos", at = Vector3.new(-30, 0, 1080), count = 3, radius = 26 },
			{ key = "LavaWeak_N2b", name = "Fendas do Poente", at = Vector3.new(-660, 0, 1000), count = 4, radius = 30 },
			{ key = "LavaWeak_N2b", name = "Sulfatara do Leste", at = Vector3.new(560, 0, 980), count = 4, radius = 30 },
			{ key = "LavaStrong_N3", name = "Bosque Carbonizado", at = Vector3.new(-900, 0, 640), count = 3, radius = 34 },
			{ key = "LavaStrong_N3", name = "Campo das Laminas de Obsidiana", at = Vector3.new(-40, 0, 420), count = 3, radius = 34 },
			{ key = "LavaStrong_N3", name = "Mirante do Canion", at = Vector3.new(1080, 0, 700), count = 3, radius = 30 },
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
			atmHaze = 0.7,
			atmGlare = 0.5,
			atmOffset = 0.12,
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
	displayName = "Abismo de Malakar",
	subtitle = "Mundo III — O Reino Infernal",
	origin = Vector3.new(6500, 0, -6500),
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
	},
	domains = {
		{ key = "InfernoMini_Skulls", name = "Arena dos Cranios Gemeos", at = Vector3.new(-950, 0, -500), kind = "mini" },
		{ key = "InfernoMini_Pinnacle", name = "Pinaculo da Chama Rubra", at = Vector3.new(950, 0, -510), kind = "mini" },
		{ key = "InfernoBoss", name = "Cidadela de Malakar", at = Vector3.new(0, 0, -1356), kind = "boss" },
	},
	skybox = { Rt = 107498476219748, Lf = 132873130717507, Up = 83541245615262, Dn = 106182490139153, Bk = 123799285144610, Ft = 78886007439899 },
	lighting = {
		clock = 16.9,
		brightness = 2.6,
		ambient = Color3.fromRGB(72, 40, 50),
		outdoor = Color3.fromRGB(112, 80, 92),
		sunTint = Color3.fromRGB(255, 176, 150),
		shadeTint = Color3.fromRGB(70, 34, 84),
		exposure = 0.15,
		atmColor = Color3.fromRGB(104, 62, 70),
		atmDecay = Color3.fromRGB(56, 20, 38),
		atmDensity = 0.12,
		atmHaze = 1.0,
		atmGlare = 0.4,
		atmOffset = 0.1,
		bloom = 0.65,
		bloomThreshold = 1.3,
		tint = Color3.fromRGB(255, 242, 240),
		saturation = -0.06,
		contrast = 0.2,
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

-- Portais extras (progressao entre mundos): { region, local, target, label, color }
WorldRegions.EXTRA_PORTALS = {
	{ region = "Lava", at = Vector3.new(70, 0, 1850), target = "Inferno", label = "Viajar: Abismo de Malakar", color = Color3.fromRGB(190, 60, 255) },
}

WorldRegions.BY_ID = {}
for _, r in ipairs(WorldRegions.LIST) do
	WorldRegions.BY_ID[r.id] = r
end

function WorldRegions.toWorld(region, localPos)
	return region.origin + localPos
end

function WorldRegions.regionAt(pos)
	for _, r in ipairs(WorldRegions.LIST) do
		local d = pos - r.origin
		if math.abs(d.X) <= r.half + 400 and math.abs(d.Z) <= r.half + 400 then
			return r
		end
	end
	return nil
end

return WorldRegions
