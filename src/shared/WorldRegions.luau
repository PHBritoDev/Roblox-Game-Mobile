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
