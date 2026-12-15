-- Evolucoes do Tung Tung Sahur (jogador), niveis, energia, voo e "Ecos Ancestrais" (VFX de arma).
-- FONTE UNICA de numeros: servidor e cliente leem daqui. Nada de valores espalhados por scripts.
--
-- Mapa 1 Sakura: Evo1, Evo2 | Mapa 2 Vulcao: Evo3, Evo4 | Mapa 3 Inferno: Evo5, Evo6 | Mapa 4 Ceu: Evo7, Evo8
--
-- ATENCAO: niveis de desbloqueio, tempos de voo marcados "PROVISORIO" e altitudes "A DEFINIR" ainda serao
-- decididos pelo criador. Os valores abaixo existem so para o jogo funcionar e ser testado.
local E = {}

E.STUDS_PER_METER = 3.57
local function m(meters)
	return meters * E.STUDS_PER_METER
end

---------------------------------------------------------------------------
-- Nivel / experiencia
---------------------------------------------------------------------------
E.MAX_LEVEL = 40
-- XP necessaria para passar do nivel L para L+1
function E.xpToNext(level: number): number
	return math.floor(80 * level ^ 1.55 + 0.5)
end
-- XP por abate = recompensa de essencia do inimigo (ja escala por regiao e hierarquia) * fator
E.XP_PER_ESSENCE = 1.0

---------------------------------------------------------------------------
-- Energia (barra unica: dash + voo). Valores por evolucao em LIST[i].energy
---------------------------------------------------------------------------
E.ENERGY = {
	BaseMax = 100, -- forma base (sem evolucao)
	DashCost = 0, -- pedido do criador: o dash nao consome energia (so o cooldown limita)
	GroundRegen = 14, -- por segundo, sem voar
	AirRegen = 14, -- tambem recupera pulando, no dash e caindo (so o voo consome e pausa a recarga)
	RegenDelay = 0.6, -- segundos apos gastar antes de voltar a recuperar
	HitRegen = 1.6, -- por golpe que acerta um inimigo
	FlyMinToStart = 12, -- energia minima para decolar
}

---------------------------------------------------------------------------
-- Evolucoes
--   skin: modelo em ReplicatedStorage.PlayerSkins (MeshPart com Bones)
--   weapon: { R = nome da arma, L = nome (segunda arma), len = comprimento em studs } (nil = garras)
--   hands: "R" (arma na direita), "B" (duas armas), "C" (garras)
--   moves: combo de 5 golpes (EnemyMoves), air/dash/plunge = variantes
--   tempo: velocidade de reproducao dos golpes (1 = velocidade original do clipe)
--   fly: { maxAlt (studs acima do chao), maxTime (s continuos), drain (energia/s), speed (x velocidade base de corrida) }
---------------------------------------------------------------------------
E.LIST = {
	{
		id = "Evo1",
		name = "Tung Tung Florescer",
		region = "Sakura",
		unlockLevel = 3, -- PROVISORIO
		skin = "TT1",
		height = 8.2,
		weapon = { R = "W_Sahur1", len = 5.6 },
		hands = "R",
		dmg = 1.2,
		hp = 1.15,
		energy = 110,
		tempo = 1.75,
		gait = { weight = 0.85, bounce = 0.9, swing = 0.9 },
		stance = { crouch = 8, lean = 4, guard = 0.8 },
		moves = { "SakuraDraw", "T1_RisingPetal", "T1_TwinFlow", "T1_TurnCut", "T1_Finale" },
		air = "T1_AirArc",
		dash = "T1_DashDraw",
		plunge = "T1_FallCut", -- corte diagonal descendente com rotacao do tronco (nada do mergulho classico)
		fx = { core = Color3.fromRGB(255, 245, 250), a = Color3.fromRGB(255, 150, 200), a2 = Color3.fromRGB(255, 205, 230), b = Color3.fromRGB(200, 80, 140) },
		aura = "sakuraBreeze",
		desc = "Leve e controlado: cortes rapidos de bainha, como galho ao vento.",
	},
	{
		id = "Evo2",
		name = "Tung Tung Coroa de Petalas",
		region = "Sakura",
		unlockLevel = 6, -- PROVISORIO
		skin = "TT2",
		height = 8.8,
		weapon = { R = "W_Sahur2", len = 6.2 },
		hands = "R",
		dmg = 1.45,
		hp = 1.3,
		energy = 120,
		tempo = 1.7,
		gait = { weight = 0.9, bounce = 0.8, swing = 1.0 },
		stance = { crouch = 9, lean = 5, guard = 0.9 },
		moves = { "T2_Lunge", "T2_Riposte", "T2_PetalCross", "T2_Pirouette", "T2_Crown" },
		air = "T2_AirPirouette",
		dash = "T2_Fleche",
		plunge = "T2_PetalDive",
		fx = { core = Color3.fromRGB(255, 240, 255), a = Color3.fromRGB(255, 90, 190), a2 = Color3.fromRGB(255, 180, 230), b = Color3.fromRGB(170, 40, 130) },
		aura = "petalStorm",
		desc = "Giros amplos. Ramos de cerejeira se abrem a cada avanço.",
	},
	{
		id = "Evo3",
		name = "Tung Tung Brasa Viva",
		region = "Lava",
		unlockLevel = 9, -- PROVISORIO
		skin = "TT3",
		height = 9.2,
		weapon = { R = "W_Magma", len = 7.4 },
		hands = "R",
		dmg = 2.1,
		hp = 1.8,
		energy = 140,
		tempo = 1.55,
		gait = { weight = 1.2, bounce = 0.6, swing = 0.85 },
		stance = { crouch = 12, lean = 7, guard = 1.0 },
		moves = { "T3_Heave", "T3_Uppercut", "T3_Quake", "T3_Wheel", "T3_Eruption" },
		air = "T3_AirCrush",
		dash = "T3_Charge",
		plunge = "T3_MeteorDrop",
		fx = { core = Color3.fromRGB(255, 240, 200), a = Color3.fromRGB(255, 120, 30), a2 = Color3.fromRGB(255, 200, 80), b = Color3.fromRGB(180, 30, 10) },
		aura = "magmaDrip",
		desc = "Pesado: golpes que racham o chao e espalham magma.",
	},
	{
		id = "Evo4",
		name = "Tung Tung Garra de Ignivar",
		region = "Lava",
		unlockLevel = 13, -- PROVISORIO
		skin = "TT4",
		height = 9.8,
		weapon = nil, -- as proprias garras
		hands = "C",
		dmg = 2.6,
		hp = 2.1,
		energy = 155,
		tempo = 1.6,
		gait = { weight = 1.1, bounce = 0.7, swing = 0.8, hover = 0.0 },
		stance = { crouch = 14, lean = 10, guard = 1.0 },
		moves = { "ClawR", "ClawL", "T4_Rend", "T4_Frenzy", "ClawStorm" },
		air = "Pounce",
		dash = "ClawRake",
		plunge = "T4_TalonDive",
		flyMoves = { "F4_Rake", "F4_Frenzy", "F4_Barrel", "F4_Dive" },
		fly = { maxAlt = m(20), maxTime = 45, drain = 155 / 45, speed = 1.15, style = "ember" }, -- 45 s com a barra cheia
		fx = { core = Color3.fromRGB(255, 250, 220), a = Color3.fromRGB(255, 90, 20), a2 = Color3.fromRGB(255, 180, 60), b = Color3.fromRGB(160, 20, 10) },
		aura = "magmaWings",
		desc = "Intenso: garras incandescentes, investidas e voo curto.",
	},
	{
		id = "Evo5",
		name = "Tung Tung Lenho Profano",
		region = "Inferno",
		unlockLevel = 17, -- PROVISORIO
		skin = "TT5",
		height = 9.8,
		weapon = { R = "W_DemonAxe", len = 7.8 },
		hands = "R",
		dmg = 3.6,
		hp = 2.7,
		energy = 175,
		tempo = 1.55,
		gait = { weight = 1.05, bounce = 0.6, swing = 0.9 },
		stance = { crouch = 12, lean = 9, guard = 0.9 },
		moves = { "T5_Chop", "T5_Hook", "TailWhip", "T5_Cleaver", "T5_Executioner" },
		air = "T5_AirChop",
		dash = "T5_Charge",
		plunge = "T5_Guillotine",
		fx = { core = Color3.fromRGB(255, 200, 220), a = Color3.fromRGB(150, 20, 50), a2 = Color3.fromRGB(200, 60, 90), b = Color3.fromRGB(20, 0, 10) },
		aura = "shadowFlow",
		desc = "Sombrio: machado em arcos largos e a cauda como chicote.",
	},
	{
		id = "Evo6",
		name = "Tung Tung Olho do Abismo",
		region = "Inferno",
		unlockLevel = 21, -- PROVISORIO
		skin = "TT6",
		height = 10.4,
		weapon = { R = "W_VoidBlade", L = "W_VoidBlade", len = 6.2 },
		hands = "B",
		dmg = 4.4,
		hp = 3.1,
		energy = 190,
		tempo = 1.6,
		gait = { weight = 1.0, bounce = 0.6, swing = 0.9 },
		stance = { crouch = 13, lean = 10, guard = 1.0 },
		moves = { "DualCross", "T6_Scissor", "Flurry", "SpinB", "T6_Abyss" },
		air = "T6_AirX",
		dash = "T6_Phantom",
		plunge = "T6_FallX",
		flyMoves = { "F6_Cross", "F6_Scissor", "F6_Drill", "F6_Dive" },
		fly = { maxAlt = m(30), maxTime = 60, drain = 190 / 60, speed = 1.30, style = "abyss" }, -- 60 s
		fx = { core = Color3.fromRGB(255, 220, 220), a = Color3.fromRGB(220, 20, 40), a2 = Color3.fromRGB(140, 0, 60), b = Color3.fromRGB(10, 0, 5) },
		aura = "abyssFlow",
		desc = "Ameacador: laminas duplas, asas e o olho que tudo ve.",
	},
	{
		id = "Evo7",
		name = "Tung Tung Arauto da Aurora",
		region = "Sky",
		unlockLevel = 26, -- PROVISORIO
		skin = "TT7",
		bodyFrac = 0.878, -- asas acima da cabeca: o corpo mede height
		height = 10.2,
		weapon = { R = "W_DawnLance", len = 10.5 },
		hands = "R",
		dmg = 6.0,
		hp = 4.0,
		energy = 210,
		tempo = 1.6,
		gait = { weight = 0.8, bounce = 0.7, swing = 0.85, hover = 0.0 },
		stance = { crouch = 8, lean = 5, guard = 0.85 },
		moves = { "Thrust", "SpearSweep", "T7_TripleThrust", "T7_Twirl", "SpearVault" },
		air = "T7_AirSweep",
		dash = "Fencer",
		plunge = "T7_Skewer",
		flyMoves = { "F7_Sweep", "F7_Pierce", "F7_Wheel", "F7_Lance" },
		fly = { maxAlt = m(35), maxTime = 90, drain = 210 / 90, speed = 1.45, style = "dawn" }, -- 90 s
		fx = { core = Color3.fromRGB(255, 255, 240), a = Color3.fromRGB(255, 214, 110), a2 = Color3.fromRGB(255, 245, 200), b = Color3.fromRGB(200, 150, 40) },
		aura = "celestial",
		desc = "Elegante: estocadas longas de lanca e penas de luz.",
	},
	{
		id = "Evo8",
		name = "Tung Tung Juiz Celestial",
		region = "Sky",
		unlockLevel = 32, -- PROVISORIO
		skin = "TT8",
		bodyFrac = 0.985,
		height = 10.8,
		weapon = { R = "W_Judgment", len = 8.6 },
		hands = "R",
		dmg = 7.2,
		hp = 4.6,
		energy = 230,
		tempo = 1.55,
		gait = { weight = 0.9, bounce = 0.5, swing = 0.8, hover = 0.0 },
		stance = { crouch = 9, lean = 5, guard = 0.95 },
		moves = { "T8_Verdict", "T8_Sentence", "T8_Ascension", "T8_HaloSpin", "T8_Judgment" },
		air = "T8_AirVerdict",
		dash = "T8_Charge",
		plunge = "T8_Descent",
		flyMoves = { "F8_Verdict", "F8_Sentence", "F8_Halo", "F8_Descent" },
		fly = { maxAlt = m(40), maxTime = 120, drain = 230 / 120, speed = 1.60, style = "judge" }, -- 120 s
		fx = { core = Color3.fromRGB(255, 255, 255), a = Color3.fromRGB(255, 230, 140), a2 = Color3.fromRGB(150, 210, 255), b = Color3.fromRGB(200, 140, 40) },
		aura = "radiant",
		desc = "Majestoso: a lamina do julgamento e asas cheias de olhos.",
	},
}

E.BY_ID = {}
for i, ev in ipairs(E.LIST) do
	ev.index = i
	E.BY_ID[ev.id] = ev
end

-- Evolucoes que o jogador pode usar com este nivel (admin: todas)
function E.unlockedCount(level: number): number
	local n = 0
	for i, ev in ipairs(E.LIST) do
		if level >= ev.unlockLevel then
			n = i
		end
	end
	return n
end

---------------------------------------------------------------------------
-- Ecos Ancestrais: efeitos visuais de arma por evolucao (compra com Essencia)
-- So pode comprar o Eco de uma evolucao ja desbloqueada. Bonus pequenos e justos.
---------------------------------------------------------------------------
E.ECHOES = {
	{ id = "Eco_Evo1", evo = 1, name = "Eco do Galho Florido", price = 400, bonus = { attackSpeed = 0.03 }, desc = "Rastro de petalas finas; +3% velocidade de ataque" },
	{ id = "Eco_Evo2", evo = 2, name = "Eco da Coroa de Petalas", price = 900, bonus = { attackSpeed = 0.04 }, desc = "Redemoinho de petalas no corte; +4% velocidade de ataque" },
	{ id = "Eco_Evo3", evo = 3, name = "Eco da Brasa Viva", price = 1800, bonus = { attackSpeed = 0.04, energyRegen = 0.05 }, desc = "Lamina de magma com fagulhas; +4% ataque, +5% recarga" },
	{ id = "Eco_Evo4", evo = 4, name = "Eco das Garras de Ignivar", price = 2800, bonus = { attackSpeed = 0.05 }, desc = "Garras deixam riscos incandescentes; +5% velocidade de ataque" },
	{ id = "Eco_Evo5", evo = 5, name = "Eco do Lenho Profano", price = 4200, bonus = { attackSpeed = 0.05, energyRegen = 0.05 }, desc = "Sombras carmesins seguem o machado; +5% ataque, +5% recarga" },
	{ id = "Eco_Evo6", evo = 6, name = "Eco do Olho do Abismo", price = 6000, bonus = { attackSpeed = 0.06 }, desc = "Cortes duplos com fendas do vazio; +6% velocidade de ataque" },
	{ id = "Eco_Evo7", evo = 7, name = "Eco do Arauto da Aurora", price = 8500, bonus = { attackSpeed = 0.06, energyRegen = 0.06 }, desc = "Feixes dourados e penas de luz; +6% ataque, +6% recarga" },
	{ id = "Eco_Evo8", evo = 8, name = "Eco do Juiz Celestial", price = 12000, bonus = { attackSpeed = 0.07, energyRegen = 0.06 }, desc = "Aurora e estrelas no fio da lamina; +7% ataque, +6% recarga" },
}
E.ECHO_BY_ID = {}
for _, ec in ipairs(E.ECHOES) do
	E.ECHO_BY_ID[ec.id] = ec
end

---------------------------------------------------------------------------
-- Nome personalizado
---------------------------------------------------------------------------
E.NAME = { min = 3, max = 20, cooldown = 60 }

E.AIR_BOOST = { speed=1.6, duration=2, cost=20, cooldown=8 }
return E
