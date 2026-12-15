-- Estilo de luta, arma, VFX e personalidade de IA de cada inimigo rigado (E01..E15).
-- As animacoes vem de EnemyMoves (reutilizaveis); o que muda por inimigo e a ESGRIMA:
-- correntes de combo, ritmo, distancia preferida, como avanca/recua, quando finta/esquiva e a assinatura visual.
local S = {}

-- weapon: nome no modelo EnemyWeapons (W_Exx); len = comprimento em studs; hands = "R" | "B" (duas armas) | "C" (garras)
-- gait: peso da caminhada (1 = normal, >1 pesado, <1 leve) | stance: inclinacao/abertura da guarda
-- ai: reach (studs), pref (distancia preferida), aggr (0..1), think (s entre decisoes), evade/feint/punish (chance),
--     dashIn/dashOut (chance), gapCloser (golpe para encurtar distancia), armor (resiste a interrupcao)
-- fx: cores (core = nucleo brilhante, a = cor principal, b = borda/fumaca), aura = tipo, sig = assinatura dos golpes
S.E01 = {
	name = "Ticao Rachado", height = 6.5, biome = "Lava",
	weapon = { R = "W_E01", len = 4.2 }, hands = "R",
	gait = { weight = 1.05, bounce = 0.9, swing = 1.1 }, stance = { crouch = 6, lean = 6, guard = 0.4 },
	combos = { { "Cleave", "Backhand", "Overhead" }, { "Bash", "Cleave", "Backhand" }, { "Rising", "Overhead" }, { "Cleave", "Backhand", "Cleave", "Overhead" } },
	ai = { tempo = 1.05, cancel = 0.1, reach = 7.5, pref = 6.5, aggr = 0.55, think = 0.45, evade = 0.18, feint = 0.06, punish = 0.35, dashIn = 0.25,
		dashOut = 0.35, gapCloser = "DashStrike", gap = 0.45, comboGap = 0.12, armor = 0, speed = 1.0 },
	fx = { core = Color3.fromRGB(255, 236, 170), a = Color3.fromRGB(255, 120, 30), b = Color3.fromRGB(120, 30, 10),
		aura = "ember", sig = "club" },
}
S.E02 = {
	name = "Brutamontes de Magma", height = 8.5, biome = "Lava",
	weapon = { R = "W_E02", len = 6.2 }, hands = "R",
	gait = { weight = 1.35, bounce = 1.2, swing = 0.9 }, stance = { crouch = 10, lean = 10, guard = 0.6 },
	combos = { { "Overhead", "Bash", "Overhead" }, { "Cleave", "Backhand", "Rising", "Overhead" }, { "Spin", "Overhead" }, { "Bash", "Cleave", "LeapSlam" } },
	ai = { tempo = 0.95, cancel = 0.14, reach = 9.5, pref = 8, aggr = 0.7, think = 0.5, evade = 0.08, feint = 0.12, punish = 0.45, dashIn = 0.35,
		dashOut = 0.2, gapCloser = "Bash", gap = 0.5, comboGap = 0.18, armor = 1, speed = 0.92 },
	fx = { core = Color3.fromRGB(255, 220, 140), a = Color3.fromRGB(255, 90, 20), b = Color3.fromRGB(90, 24, 8),
		aura = "magma", sig = "magma" },
}
S.E03 = {
	name = "Colosso da Erupção", title = "MINI BOSS", height = 13, biome = "Lava",
	weapon = { R = "W_E03", len = 10 }, hands = "R",
	gait = { weight = 1.6, bounce = 1.4, swing = 0.8 }, stance = { crouch = 12, lean = 8, guard = 0.7 },
	combos = { { "Cleave", "Backhand", "Spin", "LeapSlam" }, { "Overhead", "Rising", "Overhead" }, { "Thrust", "Cleave", "Backhand", "Spin" }, { "JumpSlash", "Overhead", "Spin" } },
	ai = { tempo = 1.0, cancel = 0.12, reach = 14, pref = 11, aggr = 0.75, think = 0.4, evade = 0.1, feint = 0.18, punish = 0.5, dashIn = 0.3,
		dashOut = 0.25, gapCloser = "LeapSlam", gap = 0.55, comboGap = 0.2, armor = 2, speed = 0.9, roar = true },
	fx = { core = Color3.fromRGB(255, 244, 200), a = Color3.fromRGB(255, 110, 20), b = Color3.fromRGB(110, 20, 0),
		aura = "eruption", sig = "eruption" },
}
S.E04 = {
	name = "Ignivar, o Vulcânico", title = "BOSS", height = 17, biome = "Lava",
	weapon = { R = "W_E04", len = 15, roll = -137 }, hands = "R",
	fly = true, -- alado: decola, persegue pelo ar e mergulha
	gait = { weight = 1.4, bounce = 1.0, swing = 0.7 }, stance = { crouch = 14, lean = 14, guard = 0.8 },
	-- foice: so golpes em que a ponta lidera (Reap e giro no mesmo sentido); nada de golpe de costas da lamina
	combos = { { "Reap", "SpinRev", "Reap", "Overhead" }, { "Rising", "Overhead", "Reap" }, { "SpinRev", "SpinRev", "LeapSlam" }, { "Feint", "Reap", "Rising", "Reap" }, { "JumpSlash", "Reap", "SpinRev" } },
	ai = { tempo = 1.05, cancel = 0.1, reach = 19, pref = 15, aggr = 0.8, think = 0.32, evade = 0.22, feint = 0.25, punish = 0.6, dashIn = 0.45,
		dashOut = 0.35, gapCloser = "LeapSlam", gap = 0.6, comboGap = 0.14, armor = 3, speed = 1.0, roar = true },
	fx = { core = Color3.fromRGB(255, 250, 220), a = Color3.fromRGB(255, 70, 10), b = Color3.fromRGB(70, 10, 0),
		aura = "inferno_lord", sig = "scythe" },
}
S.E06 = {
	name = "Presa Espinhenta", height = 7.5, biome = "Inferno",
	weapon = { R = "W_E06", len = 4.6 }, hands = "R",
	gait = { weight = 0.85, bounce = 0.8, swing = 1.2 }, stance = { crouch = 14, lean = 16, guard = 0.5 },
	combos = { { "Cleave", "Backhand", "Thrust" }, { "Thrust", "Cleave", "Backhand", "Cleave" }, { "Backhand", "Rising", "Overhead" }, { "DashStrike", "Cleave", "Backhand" } },
	ai = { tempo = 1.2, cancel = 0.06, reach = 8, pref = 7, aggr = 0.7, think = 0.3, evade = 0.32, feint = 0.2, punish = 0.55, dashIn = 0.5,
		dashOut = 0.5, gapCloser = "DashStrike", gap = 0.4, comboGap = 0.06, armor = 0, speed = 1.15 },
	fx = { core = Color3.fromRGB(255, 200, 210), a = Color3.fromRGB(230, 30, 60), b = Color3.fromRGB(60, 0, 12),
		aura = "blood", sig = "fang" },
}
S.E07 = {
	name = "Ceifador Encapuzado", height = 8.5, biome = "Inferno",
	weapon = { R = "W_E07", len = 6.4, roll = 25 }, hands = "R",
	gait = { weight = 1.0, bounce = 0.7, swing = 0.8 }, stance = { crouch = 8, lean = 10, guard = 0.7 },
	combos = { { "Reap", "ReapBack", "Overhead" }, { "Rising", "Overhead", "Reap" }, { "Cleave", "ReapBack", "Spin" }, { "Feint", "Reap", "ReapBack" } },
	ai = { tempo = 1.05, cancel = 0.1, reach = 10, pref = 8.5, aggr = 0.6, think = 0.35, evade = 0.25, feint = 0.3, punish = 0.5, dashIn = 0.35,
		dashOut = 0.45, gapCloser = "DashStrike", gap = 0.5, comboGap = 0.14, armor = 0, speed = 1.0 },
	fx = { core = Color3.fromRGB(255, 190, 160), a = Color3.fromRGB(210, 40, 40), b = Color3.fromRGB(40, 0, 20),
		aura = "hellfire", sig = "reaver" },
}
S.E08 = {
	name = "Arauto Alado das Almas", height = 11, biome = "Inferno",
	weapon = { R = "W_E08", len = 8.5 }, hands = "R",
	fly = true, -- alado: decola, persegue pelo ar e mergulha
	gait = { weight = 1.1, bounce = 0.6, swing = 0.7 }, stance = { crouch = 6, lean = 6, guard = 0.9 },
	combos = { { "Spin", "Overhead", "Rising" }, { "Thrust", "Cleave", "Backhand", "Overhead" }, { "Rising", "Spin", "LeapSlam" }, { "Cleave", "Backhand", "JumpSlash" } },
	ai = { tempo = 1.0, cancel = 0.1, reach = 12, pref = 10, aggr = 0.65, think = 0.33, evade = 0.28, feint = 0.25, punish = 0.5, dashIn = 0.4,
		dashOut = 0.4, gapCloser = "DashStrike", gap = 0.55, comboGap = 0.12, armor = 1, speed = 1.0 },
	fx = { core = Color3.fromRGB(230, 220, 255), a = Color3.fromRGB(150, 60, 255), b = Color3.fromRGB(30, 0, 60),
		aura = "soul", sig = "soul" },
}
S.E09 = {
	name = "Garra do Abismo", title = "MINI BOSS", height = 13, biome = "Inferno",
	hands = "C", -- garras afiadas sao a arma (sem espada)
	gait = { weight = 0.9, bounce = 0.6, swing = 1.3 }, stance = { crouch = 18, lean = 22, guard = 0.3 },
	combos = { { "ClawR", "ClawL", "ClawR" }, { "ClawL", "ClawR", "Pounce" }, { "ClawR", "ClawL", "ClawR", "ClawL", "Pounce" }, { "Spin", "ClawR", "ClawL" }, { "Pounce", "ClawR", "ClawL" } },
	ai = { tempo = 1.25, cancel = 0.04, reach = 11, pref = 9, aggr = 0.9, think = 0.22, evade = 0.35, feint = 0.1, punish = 0.7, dashIn = 0.6,
		dashOut = 0.45, gapCloser = "Pounce", gap = 0.6, comboGap = 0.03, armor = 1, speed = 1.2, roar = true },
	fx = { core = Color3.fromRGB(255, 160, 180), a = Color3.fromRGB(200, 0, 40), b = Color3.fromRGB(30, 0, 8),
		aura = "abyss", sig = "claw" },
}
S.E10 = {
	name = "Emperathor Demon King", title = "BOSS", height = 18, biome = "Inferno",
	weapon = { R = "W_E10a", L = "W_E10b", len = 13, roll = 14, rollL = -29 }, hands = "B",
	fly = true, -- alado: decola, persegue pelo ar e mergulha
	gait = { weight = 1.3, bounce = 0.8, swing = 0.6 }, stance = { crouch = 12, lean = 12, guard = 0.9 },
	combos = { { "DualCross", "Flurry", "Spin", "DualCross" }, { "Cleave", "Backhand_L", "Cleave", "Backhand_L", "DualCross" }, { "Flurry", "LeapSlam" }, { "Thrust", "Thrust_L", "Flurry", "Spin" }, { "JumpSlash", "DualCross", "Flurry" } },
	ai = { tempo = 1.1, cancel = 0.06, reach = 18, pref = 14, aggr = 0.85, think = 0.28, evade = 0.25, feint = 0.3, punish = 0.65, dashIn = 0.5,
		dashOut = 0.35, gapCloser = "LeapSlam", gap = 0.6, comboGap = 0.1, armor = 3, speed = 1.0, roar = true },
	fx = { core = Color3.fromRGB(255, 220, 230), a = Color3.fromRGB(255, 20, 50), a2 = Color3.fromRGB(160, 40, 255),
		b = Color3.fromRGB(20, 0, 10), aura = "void", sig = "dual_abyss" },
}
S.E11 = {
	name = "Querubim de Madeira", height = 7, biome = "Sky",
	weapon = { R = "W_E11", len = 4.8 }, hands = "R",
	fly = true, -- alado: decola, persegue pelo ar e mergulha
	gait = { weight = 0.7, bounce = 0.5, swing = 0.8, hover = 0.6 }, stance = { crouch = 4, lean = 4, guard = 0.6 },
	combos = { { "Cleave", "Backhand", "DashStrike" }, { "Thrust", "Rising", "Overhead" }, { "DashStrike", "Cleave", "Backhand", "Cleave" }, { "Feint", "DashStrike", "Cleave" } },
	ai = { tempo = 1.15, cancel = 0.07, reach = 8.5, pref = 7.5, aggr = 0.6, think = 0.32, evade = 0.4, feint = 0.22, punish = 0.5, dashIn = 0.4,
		dashOut = 0.55, gapCloser = "DashStrike", gap = 0.45, comboGap = 0.1, armor = 0, speed = 1.1 },
	fx = { core = Color3.fromRGB(255, 255, 240), a = Color3.fromRGB(255, 220, 130), b = Color3.fromRGB(150, 200, 255),
		aura = "holy", sig = "feather" },
}
S.E12 = {
	name = "Serafim do Juizo", height = 9, biome = "Sky",
	weapon = { R = "W_E12", len = 7, roll = 27 }, hands = "R",
	fly = true, -- alado: decola, persegue pelo ar e mergulha
	gait = { weight = 0.9, bounce = 0.5, swing = 0.6, hover = 0.4 }, stance = { crouch = 4, lean = 2, guard = 0.8 },
	combos = { { "Overhead", "Thrust", "Cleave" }, { "Cleave", "Backhand", "Overhead" }, { "Rising", "Spin", "Overhead" }, { "Feint", "Overhead", "Rising" } },
	ai = { tempo = 1.0, cancel = 0.1, reach = 10.5, pref = 9, aggr = 0.55, think = 0.38, evade = 0.25, feint = 0.35, punish = 0.6, dashIn = 0.3,
		dashOut = 0.4, gapCloser = "DashStrike", gap = 0.5, comboGap = 0.2, armor = 1, speed = 0.95 },
	fx = { core = Color3.fromRGB(255, 255, 255), a = Color3.fromRGB(255, 210, 90), b = Color3.fromRGB(255, 160, 40),
		aura = "judgment", sig = "judgment" },
}
S.E13 = {
	name = "Arcanjo das Seis Asas", height = 14, biome = "Sky",
	weapon = { R = "W_E13a", L = "W_E13b", len = 8, roll = -17, rollL = 17 }, hands = "B",
	fly = true, -- alado: decola, persegue pelo ar e mergulha
	gait = { weight = 0.9, bounce = 0.4, swing = 0.5, hover = 0.8 }, stance = { crouch = 6, lean = 4, guard = 0.9 },
	combos = { { "DualCross", "Flurry", "Spin" }, { "DashStrike", "Backhand_L", "DualCross", "Flurry" }, { "Cleave", "Backhand_L", "Cleave", "Backhand_L" }, { "JumpSlash", "DualCross" } },
	ai = { tempo = 1.15, cancel = 0.06, reach = 13, pref = 11, aggr = 0.7, think = 0.28, evade = 0.35, feint = 0.2, punish = 0.6, dashIn = 0.45,
		dashOut = 0.5, gapCloser = "DashStrike", gap = 0.5, comboGap = 0.08, armor = 1, speed = 1.05 },
	fx = { core = Color3.fromRGB(255, 255, 255), a = Color3.fromRGB(120, 210, 255), a2 = Color3.fromRGB(255, 215, 120),
		b = Color3.fromRGB(60, 120, 255), aura = "radiant", sig = "twin_seraph" },
}

S.E05 = {
	name = "Diabrete das Brasas", height = 7, biome = "Inferno",
	weapon = { R = "W_E05a", L = "W_E05b", len = 3.4 }, hands = "B",
	gait = { weight = 0.75, bounce = 1.1, swing = 1.25 }, stance = { crouch = 16, lean = 18, guard = 0.7 },
	-- adagas gemeas: estocadas rapidas e cortes cruzados, nunca golpe unico
	combos = { { "Thrust", "Thrust_L", "Cleave", "Backhand_L" }, { "DualCross", "Flurry" }, { "Cleave", "Backhand_L", "Spin" },
		{ "DashStrike", "Thrust_L", "DualCross" } },
	ai = { tempo = 1.3, cancel = 0.05, reach = 6.5, pref = 6, aggr = 0.75, think = 0.28, evade = 0.35, feint = 0.15, punish = 0.5, dashIn = 0.55,
		dashOut = 0.5, gapCloser = "DashStrike", gap = 0.45, comboGap = 0.05, armor = 0, speed = 1.2 },
	fx = { core = Color3.fromRGB(255, 230, 180), a = Color3.fromRGB(255, 110, 30), b = Color3.fromRGB(90, 10, 0),
		aura = "ember", sig = "fang" },
}
S.E14 = {
	name = "Seraphel, Guardião Celeste", title = "MINI BOSS", height = 14, biome = "Sky",
	weapon = { R = "W_E14", len = 7 }, hands = "R",
	fly = true,
	-- 09/12: tunica longa pesada nas pernas e asas inferiores presas ao manto: amplitude contida (antes o manto rasgava)
	robe = { legs = 0.22, wingC = 0.25, wingB = 0.6 },
	gait = { weight = 0.95, bounce = 0.4, swing = 0.6, hover = 0.6 }, stance = { crouch = 8, lean = 6, guard = 0.85 },
	-- esgrima celeste: estocadas em sequencia, cortes ascendentes e giro
	combos = { { "DashStrike", "Thrust", "Cleave", "Backhand" }, { "Rising", "Overhead", "Spin" }, { "Thrust", "Thrust", "DashStrike", "Cleave" },
		{ "JumpSlash", "Cleave", "Backhand" } },
	ai = { tempo = 1.18, cancel = 0.06, reach = 12, pref = 10, aggr = 0.72, think = 0.26, evade = 0.38, feint = 0.22, punish = 0.6, dashIn = 0.5,
		dashOut = 0.5, gapCloser = "DashStrike", gap = 0.5, comboGap = 0.07, armor = 1, speed = 1.05 },
	fx = { core = Color3.fromRGB(255, 255, 255), a = Color3.fromRGB(255, 226, 150), b = Color3.fromRGB(200, 150, 60),
		aura = "holy", sig = "judgment" },
}
S.E15 = {
	name = "Aurelion, a Divindade Suprema", title = "BOSS", height = 26, biome = "Sky",
	weapon = { R = "W_E14", len = 15 }, hands = "R", -- 08/12: espada proporcional ao corpo (antes 10: parecia um palito)
	fly = true, -- seis asas: decola com frequencia, recua pelo ar e mergulha
	gait = { weight = 1.0, bounce = 0.3, swing = 0.5, hover = 1.0 }, stance = { crouch = 6, lean = 6, guard = 0.9 },
	-- esgrima solar: estocadas em rajada, cortes ascendentes, giros e mergulho com salto
	combos = { { "DashStrike", "Thrust", "Cleave", "Backhand", "Spin" }, { "Rising", "Overhead", "Spin" }, { "Thrust", "Thrust", "DashStrike", "Rising" },
		{ "JumpSlash", "Cleave", "Backhand", "Overhead" }, { "Feint", "DashStrike", "Rising", "Overhead" } },
	ai = { tempo = 1.15, cancel = 0.05, reach = 17, pref = 13, aggr = 0.85, think = 0.24, evade = 0.35, feint = 0.25, punish = 0.7, dashIn = 0.55,
		dashOut = 0.45, gapCloser = "DashStrike", gap = 0.6, comboGap = 0.06, armor = 3, speed = 1.05, roar = true },
	fx = { core = Color3.fromRGB(255, 255, 255), a = Color3.fromRGB(255, 214, 110), a2 = Color3.fromRGB(150, 210, 255),
		b = Color3.fromRGB(200, 140, 40), aura = "radiant", sig = "judgment" },
}

-- Qual inimigo rigado substitui cada variante regional (as variantes mantem vida/dano/recompensa balanceados)
S.VARIANT_SKIN = {
	LavaWeak_N2 = "E01", LavaWeak_N2b = "E01", LavaStrong_N3 = "E02", LavaStrong_N3b = "E02",
	LavaMini_Chains = "E03", LavaMini_Cauldron = "E03", LavaBoss = "E04",
	InfernoWeak_N2 = "E05",
	InfernoWeak_N2b = "E06", InfernoStrong_N3 = "E07", InfernoStrong_N3b = "E08",
	InfernoMini_Skulls = "E09", InfernoMini_Pinnacle = "E09", InfernoBoss = "E10",
	SkyWeak_N2 = "E11", SkyWeak_N2b = "E12", SkyStrong_N3 = "E13", SkyStrong_N3b = "E13",
	SkyMini_Seraphel = "E14", SkyMini_Observatory = "E14", SkyBoss = "E15",
}
-- mesma especie em territorios diferentes: nome proprio por dominio
S.NAME_BY_VARIANT = {
	SkyMini_Observatory = "Oráculo Estelar",
}

-- Olhos remedidos (06/12) por raycast no Blender sobre o render frontal de cada rosto: offset a partir do osso Head
-- no quadro do modelo (X direita, Y cima, Z costas), em fracoes da altura. O brilho fica DENTRO do globo ocular.
-- style segue as referencias do criador: ring (aneis redondos), slit (fenda fina), slitflare (fenda + risco vertical
-- de luz), star (brilho em cruz), orb (globo branco intenso). cols = cor de cada olho (heterocromia quando diferentes).
local RED, ORANGE, WHITE = Color3.fromRGB(255, 40, 30), Color3.fromRGB(255, 120, 30), Color3.fromRGB(255, 255, 255)
local GOLD, ICE, AMBER = Color3.fromRGB(255, 214, 110), Color3.fromRGB(170, 230, 255), Color3.fromRGB(255, 200, 40)
S.EYES = {
	E01 = { { 0.0509, 0.1456, -0.0877 }, { -0.0591, 0.1456, -0.088 }, size = 0.05, style = "ring", cols = { ORANGE, ORANGE } },
	E02 = { { 0.0234, 0.0934, 0.0094 }, { -0.0523, 0.0934, 0.0157 }, size = 0.03, style = "slit", cols = { ORANGE, ORANGE } },
	E03 = { { 0.0302, 0.0081, -0.1171 }, { -0.0344, 0.0081, -0.1149 }, size = 0.022, style = "slitflare", cols = { RED, RED } },
	E04 = { { 0.0206, -0.0785, -0.0399 }, { -0.0261, -0.0785, -0.038 }, size = 0.017, style = "star", cols = { RED, RED } },
	E05 = { { 0.0275, 0.0645, -0.1432 }, { -0.0261, 0.0645, -0.144 }, size = 0.014, style = "ring", cols = { RED, RED } },
	E06 = { { 0.0151, -0.0166, -0.0385 }, { -0.0179, -0.0166, -0.0186 }, size = 0.017, style = "slit", cols = { RED, RED } },
	E07 = { { -0.0083, -0.007, -0.0549 }, { -0.0426, -0.007, -0.0378 }, size = 0.014, style = "ring", cols = { RED, AMBER } },
	E08 = { { 0.0179, 0.015, -0.0416 }, { -0.0151, 0.015, -0.036 }, size = 0.014, style = "slitflare", cols = { RED, RED } },
	E09 = { { 0.0165, -0.0125, -0.0463 }, { -0.0385, -0.0125, -0.0385 }, size = 0.019, style = "star", cols = { WHITE, RED } },
	E10 = { { 0.0234, -0.0469, -0.1191 }, { -0.0275, -0.0469, -0.1189 }, size = 0.022, style = "orb", cols = { WHITE, WHITE } },
	E11 = { { 0.0481, 0.0521, -0.1083 }, { -0.0385, 0.0521, -0.1109 }, size = 0.03, style = "ring", cols = { ICE, ICE } },
	E12 = { { 0.0275, 0.0384, -0.0978 }, { -0.0275, 0.0384, -0.0989 }, size = 0.025, style = "slit", cols = { GOLD, GOLD } },
	E13 = { { 0.0165, 0.0081, -0.0259 }, { -0.022, 0.0081, -0.0251 }, size = 0.019, style = "slitflare", cols = { WHITE, GOLD } },
	E14 = { { 0.0096, 0.0562, -0.0486 }, { -0.0137, 0.0562, -0.0484 }, size = 0.014, style = "star", cols = { WHITE, WHITE } },
}

-- Aura de furia dos chefes (metade da vida): Ignivar = chama carmesim; Malakar = trevas com veios vermelhos e olhos brancos
S.FURY = {
	E04 = { kind = "crimson", core = Color3.fromRGB(255, 236, 210), a = Color3.fromRGB(255, 36, 18), b = Color3.fromRGB(110, 0, 0),
		eye = Color3.fromRGB(255, 40, 30) },
	E10 = { kind = "abyss", core = Color3.fromRGB(255, 255, 255), a = Color3.fromRGB(200, 0, 24), b = Color3.fromRGB(8, 0, 4),
		eye = Color3.fromRGB(255, 255, 255) },
	E15 = { kind = "radiant", core = Color3.fromRGB(255, 255, 255), a = Color3.fromRGB(255, 230, 140), b = Color3.fromRGB(120, 180, 255),
		eye = Color3.fromRGB(255, 255, 255) },
}

-- =====================================================================================
-- ESGRIMA PROPRIA POR INIMIGO (rodada 08/12, refeita): cada inimigo usa golpes EXCLUSIVOS convertidos da biblioteca
-- de animacoes do Meshy (M_Exx_*) somados a golpes-base de inimigo. NENHUM golpe das evolucoes do jogador
-- (T1..T8, Claw*, DualCross, Flurry, Thrust, TailWhip, JudgmentArc, F4..F8) aparece aqui (verificado no Studio
-- ao sincronizar). airCombos = combos em voo; antiAir = salto que alcanca quem voa.
-- =====================================================================================
-- Lava 1 — Ticao Rachado: clava, marretada dupla do Meshy
-- 15/12: esgrima propria (EnemyMoves E01_*): cutucadas e rasteiras rapidas que abrem para o tranco ou a marretada
S.E01.combos = {
	{ "E01_Jab", "E01_Jab", "E01_Sweep", "E01_Popper" }, { "E01_Sweep", "E01_Hook", "M_E01_Marreta" },
	{ "E01_Jab", "E01_Hook", "E01_Jab", "Overhead" }, { "E01_Hook", "E01_Sweep", "E01_Popper" },
	{ "Feint", "E01_Jab", "E01_Sweep", "M_E01_Marreta" },
}
S.E01.ai.think, S.E01.ai.evade, S.E01.ai.punish, S.E01.ai.feint, S.E01.ai.comboGap = 0.2, 0.26, 0.5, 0.1, 0.03
S.E01.ai.cancel, S.E01.ai.gapCloser = 0.05, "E01_Jab"
-- Lava 2 — Brutamontes de Magma: terremoto (tres pancadas no chao) e machadada carregada
-- 15/12: peso e impulso (EnemyMoves E02_*): arrasto -> ombrada -> roda -> machadada; o machado nunca para
S.E02.combos = {
	{ "E02_Drag", "E02_Shoulder", "M_E02_Machadada" }, { "E02_Shoulder", "E02_Wheel" },
	{ "E02_Drag", "E02_Wheel", "M_E02_Terremoto" }, { "Feint", "E02_Shoulder", "M_E02_Machadada" },
	{ "E02_Wheel", "E02_Drag", "M_E02_Machadada" },
}
S.E02.ai.feint, S.E02.ai.punish = 0.2, 0.5
S.E02.ai.tempo, S.E02.ai.comboGap, S.E02.ai.think, S.E02.ai.cancel, S.E02.ai.gapCloser = 1.08, 0.06, 0.36, 0.08, "E02_Shoulder"
S.E02.fx.sig = "lava_quake"
-- poderes proprios (EnemyAbilitiesLava): recarga propria; a IA decide pela distancia
S.E01.powers = {
	-- 15/12: Espinhos de Magma trocados pela Poca de Lava (pedido do criador: os espinhos pareciam pedras lancadas)
	{ id = "LavaGeyser", cd = 8, minD = 0, maxD = 70, chance = 0.55 },
}
S.E02.powers = {
	{ id = "BlueCombustion", cd = 20, minD = 0, maxD = 18, chance = 0.55 },
	{ id = "BladeExhale", cd = 10, minD = 6, maxD = 46, chance = 0.55 }, -- substitui a Parede de Fogo (15/12)
}
-- E01: animacao estava lenta (relato do criador 14/12): golpes e passo mais vivos
S.E01.ai.tempo, S.E01.ai.speed = 1.22, 1.1
S.E01.ai.sight = 2.6 -- enxerga o jogador de longe para lancar os Espinhos (alcance 3x)
-- Lava mini boss — Colosso da Erupcao: investida e corte carregado, salto anti-voo
S.E03.combos = {
	{ "M_E03_Investida", "Cleave", "M_E03_CorteCarregado" }, { "Overhead", "Rising", "M_E03_CorteCarregado" }, { "JumpSlash", "Backhand", "Spin" },
	{ "Cleave", "Backhand", "Spin", "LeapSlam" }, { "Feint", "M_E03_CorteCarregado", "LeapSlam" }, { "M_E03_Investida", "Overhead" },
}
S.E03.antiAir = "AntiAirSlam"
-- poderes do Colosso (EnemyAbilitiesLava): ambos so contra jogador no ar
S.E03.powers = {
	{ id = "MeteorIntercept", cd = 9, minD = 0, maxD = 160, chance = 0.6 },
	{ id = "MagmaExecution", cd = 11, minD = 0, maxD = 160, chance = 0.55 }, -- alcance 4x
	{ id = "FirePhoenix", cd = 12, minD = 0, maxD = 120, chance = 0.7 },
}
S.E03.furyFire = true -- furia: cabeca e espada em chamas, erros deixam fogo, acertos queimam
S.E03.airChase = true
-- Ignivar (boss): Sol Cruel e Dragao Serpentino de Fogo (EnemyAbilitiesLava)
S.E04.powers = {
	{ id = "CruelSun", cd = 14, minD = 0, maxD = 140, chance = 0.65 },
	{ id = "SerpentDragon", cd = 11, minD = 0, maxD = 55, chance = 0.7 },
}
S.E04.airChase = true
S.E04.flyPowers = true
S.E04.ai.sight = 2.2 -- controle de arena: alvo fugindo pelo ar => poderes aereos voltam mais rapido
S.E03.ai.sight = 2.8 -- enxerga voadores longe (alcance dos poderes aereos)
-- Lava boss — Ignivar: foice (ceifa longa, giro), cauda (chicote invertido, martelo) e asas
S.E04.combos = {
	{ "Reap", "SpinRev", "M_E04_GiroFoice" }, { "M_E04_Ceifa", "TailSlam" }, { "TailLash", "SpinRev", "LeapSlam" },
	{ "Feint", "Reap", "Rising", "M_E04_GiroFoice" }, { "JumpSlash", "Reap", "TailLash" }, { "Reap", "TailSlam", "M_E04_Ceifa" },
}
S.E04.airCombos = { { "FA_Reap", "FA_SpinRev", "FA_E04_Giro" }, { "FA_Reap", "FA_TailLash", "FA_Rising" }, { "FA_E04_Giro", "FA_Reap", "DiveStrike" } }
-- Inferno 1 — Diabrete das Brasas: tesoura dupla e chute giratorio
S.E05.height *= 1.12
S.E05.combos = {
	{ "M_E05_TesouraDupla", "Cleave", "Backhand_L" }, { "DashStrike", "M_E05_ChuteGiro" }, { "Cleave", "Backhand_L", "Spin" },
	{ "DashStrike", "Backhand_L", "M_E05_TesouraDupla" }, { "Feint", "M_E05_ChuteGiro", "M_E05_TesouraDupla" },
}
S.E05.fx.sig = "horn_twin"
-- Inferno 4.1 (EnemyAbilitiesInferno): Espada Lancada + Corte Sombrio em X; Espada Abissal Gigante
S.E05.powers = {
	{ id = "ThrownBlade", cd = 9, minD = 10, maxD = 60, chance = 0.55 },
	{ id = "AbyssGiantBlade", cd = 13, minD = 8, maxD = 80, chance = 0.5 },
}
S.E05.ai.sight = 1.6
S.E05.fx.a2 = Color3.fromRGB(255, 190, 70)
-- Inferno — Presa Espinhenta: estocada dupla
S.E06.height *= 1.12
S.E06.combos = {
	{ "Cleave", "Backhand", "M_E06_Estocada" }, { "M_E06_Estocada", "Cleave", "Backhand", "Cleave" }, { "Backhand", "Rising", "Overhead" },
	{ "DashStrike", "Cleave", "Backhand" }, { "Feint", "M_E06_Estocada", "Rising" },
}
-- Inferno — Ceifador Encapuzado: ceifa ascendente e corte reverso
S.E07.combos = {
	{ "Reap", "ReapBack", "M_E07_CeifaAscendente" }, { "M_E07_CorteReverso", "Overhead", "Reap" }, { "Cleave", "ReapBack", "Spin" },
	{ "Feint", "M_E07_CorteReverso", "M_E07_CeifaAscendente" },
}
-- Inferno — Arauto Alado das Almas: ritual de almas e salto; combos aereos
S.E08.fx.a2 = Color3.fromRGB(170, 255, 120)
S.E08.combos = {
	{ "Spin", "Overhead", "M_E08_SaltoDasAlmas" }, { "M_E08_RitualDeAlmas", "Overhead" }, { "Rising", "Spin", "LeapSlam" },
	{ "Cleave", "Backhand", "JumpSlash" }, { "Feint", "M_E08_RitualDeAlmas" },
}
S.E08.airCombos = { { "FA_Cleave", "FA_Backhand", "FA_E08_Ritual" }, { "FA_Overhead", "FA_Spin", "DiveStrike" }, { "FA_E08_Ritual", "FA_Cleave", "FA_Overhead" } }
-- Inferno mini boss — Garra do Abismo: SEM os golpes da Garra de Ignivar (TT4). Dilacerar, rasgos e bote voador
-- (punhos/garras do Meshy), bote e salto anti-voo; VFX proprio (abyss_rend: rasgos escuros com estilhacos)
S.E09.combos = {
	{ "M_E09_Dilacerar", "M_E09_Rasgos" }, { "M_E09_Rasgos", "M_E09_BoteVoador" }, { "M_E09_BoteVoador", "M_E09_Dilacerar" },
	{ "Spin", "M_E09_Rasgos" }, { "M_E09_BoteVoador", "M_E09_Dilacerar", "M_E09_Rasgos" },
}
S.E09.antiAir = "AntiAirSlam"
S.E09.fx.sig = "abyss_rend"
-- Inferno boss — Emperathor: turbilhao e sentenca de duas laminas, cauda
S.E10.combos = {
	{ "M_E10_SentencaDupla", "TailLash" }, { "Cleave", "Backhand_L", "Cleave", "M_E10_TurbilhaoDuplo" }, { "TailSlam", "LeapSlam" },
	{ "JumpSlash", "M_E10_SentencaDupla" }, { "Feint", "M_E10_TurbilhaoDuplo", "TailSlam" }, { "DashStrike", "Backhand_L", "Spin", "TailLash" },
}
S.E10.airCombos = { { "FA_E10_Turbilhao", "FA_TailLash" }, { "FA_Cleave", "FA_Spin", "DiveStrike" }, { "FA_E10_Sentenca", "FA_Cleave", "FA_Spin" } }
S.E10.fx.sig = "demon_dual"
-- Ceu 1 — Querubim: corte leve rapido e chute celeste
S.E11.combos = {
	{ "Cleave", "Backhand", "M_E11_CorteLeve" }, { "M_E11_ChuteCeleste", "Overhead" }, { "DashStrike", "Cleave", "Backhand", "M_E11_CorteLeve" },
	{ "Feint", "DashStrike", "Rising" }, { "M_E11_CorteLeve", "M_E11_CorteLeve", "M_E11_ChuteCeleste" },
}
S.E11.airCombos = { { "FA_Rising", "FA_E11_Corte", "FA_Backhand" }, { "FA_Rising", "FA_Overhead", "DiveStrike" }, { "FA_E11_Corte", "FA_E11_Corte", "FA_Cleave" } }
-- Serafim do Juizo: trindade serafica (quatro cortes com avanco)
S.E12.combos = {
	{ "M_E12_TrindadeSerafica" }, { "DashStrike", "Overhead", "M_E12_TrindadeSerafica" }, { "Feint", "Rising", "Overhead" },
	{ "Cleave", "Backhand", "Rising" }, { "Overhead", "Spin", "Overhead" },
}
S.E12.airCombos = { { "FA_E12_Trindade", "FA_Overhead" }, { "FA_Rising", "FA_Rising", "DiveStrike" }, { "FA_Rising", "FA_E12_Trindade" } }
S.E12.fx.sig = "seraph"
-- Arcanjo das Seis Asas: rajada gemea
S.E13.combos = {
	{ "M_E13_RajadaGemea", "Cleave", "Backhand_L" }, { "DashStrike", "Backhand_L", "M_E13_RajadaGemea" }, { "Cleave", "Backhand_L", "Spin" },
	{ "JumpSlash", "M_E13_RajadaGemea", "Spin" }, { "Rising", "Overhead", "Backhand_L" },
}
S.E13.airCombos = { { "FA_E13_Rajada", "FA_Rising", "FA_Spin" }, { "FA_Cleave", "FA_E13_Rajada", "DiveStrike" } }
-- Ceu mini boss — Seraphel: esgrima do guardiao (cinco golpes)
S.E14.combos = {
	{ "M_E14_EsgrimaDoGuardiao" }, { "Rising", "Overhead", "Spin" }, { "DashStrike", "Cleave", "Backhand", "Rising" },
	{ "JumpSlash", "Cleave", "Backhand" }, { "Feint", "DashStrike", "M_E14_EsgrimaDoGuardiao" },
}
S.E14.airCombos = { { "FA_E14_Esgrima", "FA_Rising" }, { "FA_Rising", "FA_Rising", "DiveStrike" }, { "FA_Overhead", "FA_E14_Esgrima" } }
S.E14.fx.sig = "seraph_guard"
-- Ceu boss — Aurelion: julgamento solar (giro + salto + golpe de cima)
S.E15.combos = {
	{ "DashStrike", "Cleave", "Backhand", "M_E15_JulgamentoSolar" }, { "Rising", "Overhead", "Spin" }, { "JumpSlash", "Cleave", "Backhand", "Overhead" },
	{ "Feint", "DashStrike", "Rising", "M_E15_JulgamentoSolar" }, { "M_E15_JulgamentoSolar", "Spin" },
}
S.E15.airCombos = { { "FA_E15_Julgamento", "FA_Rising", "FA_Spin" }, { "FA_Overhead", "FA_E15_Julgamento" }, { "FA_Rising", "FA_Overhead", "DiveStrike" } }
S.E15.fx.sig = "divine"
-- golpe de aproximacao proprio (antes alguns usavam golpes das evolucoes)
S.E06.ai.gapCloser = "M_E06_Estocada"
-- Inferno 4.2: IA mais esperta (mais dash de entrada/saida, esquiva e punicao) + Combo de Execucao Aerea e
-- Compressao Gravitacional (EnemyAbilitiesInferno)
S.E06.ai.evade, S.E06.ai.dashIn, S.E06.ai.dashOut, S.E06.ai.think, S.E06.ai.punish = 0.42, 0.62, 0.6, 0.24, 0.62
S.E06.powers = {
	{ id = "AerialExecutionCombo", cd = 14, minD = 0, maxD = 45, chance = 0.5 },
	{ id = "GravityCompression", cd = 11, minD = 8, maxD = 70, chance = 0.5 },
}
S.E06.flyPowers = true
S.E06.ai.sight = 1.6
S.E09.ai.gapCloser = "M_E09_BoteVoador"
S.E11.ai.gapCloser = "DashStrike"

-- Corpos 25% maiores (igual ao jogador, CharacterRigBuilder.BODY_SCALE): altura, arma e distancias de luta
S.BODY_SCALE = 1.25
for k, st in pairs(S) do
	if type(st) == "table" and st.height and st.ai then
		st.height *= S.BODY_SCALE
		if st.weapon and st.weapon.len then
			st.weapon.len *= S.BODY_SCALE
		end
		st.ai.reach *= S.BODY_SCALE
		st.ai.pref *= S.BODY_SCALE
	end
end

-- Centro do punho medido na malha (Blender, hands2.py): deslocamento do osso da mao em fracoes de H,
-- {direita, cima, tras}. Usado para colar o cabo da arma dentro do punho (sem flutuar nem atravessar).
-- Medicoes nao confiaveis (E11) ficam de fora e usam o padrao.
S.HANDS = {
	E01 = { R = { -0.0091, 0.0694, -0.0035 }, L = { -0.0024, 0.058, -0.043 } },
	E02 = { R = { 0.0226, 0.0702, 0.0122 }, L = { -0.0214, 0.0701, 0.0129 } },
	E03 = { R = { 0.0366, 0.0024, 0.0255 }, L = { 0.0156, -0.003, 0.0055 } },
	E04 = { R = { -0.0438, 0.0626, 0.0249 }, L = { 0.0322, 0.0377, 0.023 } },
	E05 = { R = { 0.029, 0.0001, 0.0034 }, L = { -0.0297, 0.0042, 0.0043 } },
	E06 = { R = { -0.031, 0.0606, 0.0229 }, L = { -0.0119, 0.0007, 0.0019 } },
	E07 = { R = { -0.0129, -0.0086, -0.0038 }, L = { -0.0329, 0.0014, 0.008 } },
	E08 = { R = { 0.0275, 0.0743, -0.021 }, L = { 0.0529, -0.0278, 0.0335 } },
	E09 = { R = { 0.0331, 0.0605, -0.0062 }, L = { 0.0209, 0.0986, 0.0046 } },
	E10 = { R = { -0.0497, 0.0745, 0.0269 }, L = { 0.072, 0.0758, 0.0784 } },
	E12 = { R = { -0.0392, 0.0608, -0.0114 }, L = { 0.045, 0.0595, -0.0128 } },
	-- E13/E14 removidos (08/12): a medicao punha o cabo ~1.5 stud acima do osso da mao (espada flutuando ao lado
	-- do antebraco no jogo). Sem medicao o cabo fica na linha do antebraco, logo apos o pulso (dentro do punho).
}

-- Evolucoes do jogador (TT1..TT8): mesmo motor de skin/pose/VFX dos inimigos, numeros vindos de Evolutions.
-- Sem IA: o cliente do proprio jogador publica o golpe localmente (LAct) e o servidor replica (Act) para os outros.
do
	local ok, Evolutions = pcall(function()
		return require(script.Parent:WaitForChild("Evolutions", 10))
	end)
	if ok and Evolutions then
		local AURA_KIND = {
			sakuraBreeze = "sakuraBreeze", petalStorm = "petalStorm", magmaDrip = "magma", magmaWings = "magmaWings",
			shadowFlow = "shadowFlow", abyssFlow = "abyss", celestial = "celestial", radiant = "radiant",
		}
		local SIG = { "sakura", "petal_crown", "magma", "claw_magma", "profane", "dual_abyss", "dawn", "judgment" }
		for i, ev in ipairs(Evolutions.LIST) do
			local w = ev.weapon
			S[ev.skin] = {
				name = ev.name, height = ev.height / (ev.bodyFrac or 1), player = true, evo = i,
				weapon = w and { R = w.R, L = w.L, len = w.len } or nil, hands = ev.hands,
				gait = ev.gait, stance = ev.stance,
				fly = ev.fly ~= nil,
				ai = { reach = (w and w.len or 4) + 5, pref = 6 },
				fx = { core = ev.fx.core, a = ev.fx.a, a2 = ev.fx.a2, b = ev.fx.b, aura = AURA_KIND[ev.aura] or ev.aura, sig = SIG[i] },
			}
		end
	end
end
-- punho medido na malha das evolucoes (centro da palma, fracoes da altura total)
S.HANDS.TT1 = { R = { -0.0526, -0.0659, 0.0124 }, L = { 0.0577, -0.0682, 0.014 } }
S.HANDS.TT2 = { R = { -0.0464, -0.0549, 0.0126 }, L = { 0.0464, -0.0549, 0.0126 } }
S.HANDS.TT3 = { R = { -0.0472, -0.0637, 0.0241 }, L = { 0.0484, -0.0661, 0.0261 } }
S.HANDS.TT5 = { R = { 0.0069, -0.0777, 0.0201 }, L = { -0.0054, -0.0808, 0.0249 } }
S.HANDS.TT6 = { R = { 0.008, -0.0792, 0.0155 }, L = { -0.008, -0.0792, 0.0155 } }
S.HANDS.TT7 = { R = { -0.0006, -0.0522, 0.0145 }, L = { 0.0011, -0.0513, 0.0155 } }
S.HANDS.TT8 = { R = { -0.03, -0.055, 0.01 }, L = { 0.03, -0.055, 0.01 } }

-- FIST_BEGIN (gerado por fist.py: punho fechado medido na malha; G = centro do punho a partir do osso da mao,
-- a = eixo do cabo; quadro do modelo X dir, Y cima, Z tras; fracoes da altura da malha)
S.FIST = S.FIST or {}
S.FIST.E01 = { R = { G = { -0.0289, 0.0732, 0.0056 }, a = { -0.2716, 0.2433, -0.9311 } } }
-- E02 removido (15/12): eixo medido quase lateral deixava o cabo atravessado e a arma saia da mao; usa HANDS.E02
S.FIST.E03 = { R = { G = { 0.0186, -0.065, -0.0255 }, a = { 0.8454, 0.387, -0.3683 } } }
S.FIST.E04 = { R = { G = { -0.0225, -0.0767, -0.0254 }, a = { -0.3776, 0.3887, -0.8404 } } }
S.FIST.E05 = { R = { G = { 0.0109, -0.0571, 0.0093 }, a = { -0.7415, -0.243, -0.6254 } }, L = { G = { -0.0085, -0.0577, 0.0103 }, a = { -0.6791, 0.225, 0.6987 } } }
S.FIST.E06 = { R = { G = { -0.0196, -0.044, 0.0019 }, a = { -0.6727, 0.2699, -0.6889 } } }
S.FIST.E07 = { R = { G = { -0.0302, -0.0292, -0.0071 }, a = { 0.0132, 0.2243, -0.9744 } } }
S.FIST.E08 = { R = { G = { 0.0231, -0.0585, -0.0319 }, a = { -0.617, 0.1749, -0.7673 } } }
S.FIST.E10 = { R = { G = { -0.0067, -0.0556, -0.029 }, a = { 0.9512, 0.045, -0.3054 } }, L = { G = { -0.0076, 0.0268, 0.0011 }, a = { -0.6906, 0.4519, 0.5647 } } }
S.FIST.E11 = { R = { G = { 0.0107, -0.0569, -0.0403 }, a = { -0.2356, 0.345, -0.9085 }, bone = "LowerArm" } }
S.FIST.E12 = { R = { G = { -0.0152, -0.05, -0.0301 }, a = { -0.1907, 0.3345, -0.9229 }, bone = "LowerArm" } }
S.FIST.E13 = { R = { G = { -0.0075, -0.0369, -0.0386 }, a = { -0.4985, 0.0214, -0.8666 }, bone = "LowerArm" }, L = { G = { -0.0073, -0.0357, -0.0383 }, a = { -0.497, -0.0104, 0.8677 }, bone = "LowerArm" } }
S.FIST.E14 = { R = { G = { 0.0047, -0.0142, 0.0078 }, a = { 0.3528, -0.0391, -0.9349 } } }
S.FIST.E15 = { R = { G = { -0.0049, -0.1227, -0.1036 }, a = { -0.3171, 0.2736, -0.9081 }, bone = "LowerArm" } }
S.FIST.TT1 = { R = { G = { 0.0121, -0.0799, 0.0025 }, a = { -0.3185, -0.0774, -0.9447 } } }
S.FIST.TT2 = { R = { G = { 0.0302, -0.0672, 0.0108 }, a = { -0.6314, -0.3917, -0.6692 } } }
S.FIST.TT3 = { R = { G = { 0.0207, -0.0835, -0.0036 }, a = { -0.5248, -0.0933, -0.8461 } } }
S.FIST.TT5 = { R = { G = { -0.0296, -0.0598, -0.001 }, a = { -0.4918, 0.2578, -0.8317 } } }
S.FIST.TT6 = { R = { G = { -0.0319, -0.067, 0.0064 }, a = { -0.6045, 0.214, -0.7674 } }, L = { G = { 0.0218, -0.0703, 0.0044 }, a = { -0.5456, -0.1174, 0.8298 } } }
S.FIST.TT7 = { R = { G = { -0.0171, -0.0448, -0.003 }, a = { -0.4729, 0.2378, -0.8484 } } }
S.FIST.TT8 = { R = { G = { -0.0147, -0.1348, -0.0576 }, a = { -0.5466, 0.3162, -0.7754 }, bone = "LowerArm" } }
-- FIST_END

-- So ativa a skin se o modelo ja estiver em ReplicatedStorage.EnemySkins (fallback seguro para o rig antigo)
function S.available(skin)
	local rs = game:GetService("ReplicatedStorage")
	local f = rs:FindFirstChild("EnemySkins")
	return f ~= nil and f:FindFirstChild(skin) ~= nil
end

return S
