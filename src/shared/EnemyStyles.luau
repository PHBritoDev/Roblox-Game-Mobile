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
	combos = { { "Cleave", "Backhand" }, { "Cleave", "Overhead" }, { "Thrust", "Cleave" }, { "Bash", "Overhead" } },
	ai = { reach = 7.5, pref = 6.5, aggr = 0.55, think = 0.45, evade = 0.18, feint = 0.06, punish = 0.35, dashIn = 0.25,
		dashOut = 0.35, gapCloser = "DashStrike", gap = 0.45, comboGap = 0.12, armor = 0, speed = 1.0 },
	fx = { core = Color3.fromRGB(255, 236, 170), a = Color3.fromRGB(255, 120, 30), b = Color3.fromRGB(120, 30, 10),
		aura = "ember", sig = "club" },
}
S.E02 = {
	name = "Brutamontes de Magma", height = 8.5, biome = "Lava",
	weapon = { R = "W_E02", len = 6.2 }, hands = "R",
	gait = { weight = 1.35, bounce = 1.2, swing = 0.9 }, stance = { crouch = 10, lean = 10, guard = 0.6 },
	combos = { { "Overhead", "Bash" }, { "Cleave", "Backhand", "Overhead" }, { "Bash", "Rising" }, { "Reap" } },
	ai = { reach = 9.5, pref = 8, aggr = 0.7, think = 0.5, evade = 0.08, feint = 0.12, punish = 0.45, dashIn = 0.35,
		dashOut = 0.2, gapCloser = "Bash", gap = 0.5, comboGap = 0.18, armor = 1, speed = 0.92 },
	fx = { core = Color3.fromRGB(255, 220, 140), a = Color3.fromRGB(255, 90, 20), b = Color3.fromRGB(90, 24, 8),
		aura = "magma", sig = "magma" },
}
S.E03 = {
	name = "Colosso da Erupcao — Mini Boss", height = 13, biome = "Lava",
	weapon = { R = "W_E03", len = 10 }, hands = "R",
	gait = { weight = 1.6, bounce = 1.4, swing = 0.8 }, stance = { crouch = 12, lean = 8, guard = 0.7 },
	combos = { { "Cleave", "Backhand", "LeapSlam" }, { "Overhead", "Spin" }, { "Rising", "Overhead" }, { "Spin", "Bash", "Overhead" } },
	ai = { reach = 14, pref = 11, aggr = 0.75, think = 0.4, evade = 0.1, feint = 0.18, punish = 0.5, dashIn = 0.3,
		dashOut = 0.25, gapCloser = "LeapSlam", gap = 0.55, comboGap = 0.2, armor = 2, speed = 0.9, roar = true },
	fx = { core = Color3.fromRGB(255, 244, 200), a = Color3.fromRGB(255, 110, 20), b = Color3.fromRGB(110, 20, 0),
		aura = "eruption", sig = "eruption" },
}
S.E04 = {
	name = "Ignivar, Demonio Alado do Vulcao — Boss Final", height = 17, biome = "Lava",
	weapon = { R = "W_E04", len = 15 }, hands = "R",
	gait = { weight = 1.4, bounce = 1.0, swing = 0.7 }, stance = { crouch = 14, lean = 14, guard = 0.8 },
	combos = { { "Reap", "Spin", "LeapSlam" }, { "Cleave", "Reap", "Rising" }, { "Thrust", "Reap" }, { "Feint", "Reap", "Overhead" },
		{ "Spin", "Rising", "LeapSlam" } },
	ai = { reach = 19, pref = 15, aggr = 0.8, think = 0.32, evade = 0.22, feint = 0.25, punish = 0.6, dashIn = 0.45,
		dashOut = 0.35, gapCloser = "LeapSlam", gap = 0.6, comboGap = 0.14, armor = 3, speed = 1.0, roar = true },
	fx = { core = Color3.fromRGB(255, 250, 220), a = Color3.fromRGB(255, 70, 10), b = Color3.fromRGB(70, 10, 0),
		aura = "inferno_lord", sig = "scythe" },
}
S.E06 = {
	name = "Presa Espinhenta", height = 7.5, biome = "Inferno",
	weapon = { R = "W_E06", len = 4.6 }, hands = "R",
	gait = { weight = 0.85, bounce = 0.8, swing = 1.2 }, stance = { crouch = 14, lean = 16, guard = 0.5 },
	combos = { { "Cleave", "Backhand", "Thrust" }, { "Thrust", "Thrust" }, { "Backhand", "Rising" }, { "Feint", "Thrust" } },
	ai = { reach = 8, pref = 7, aggr = 0.7, think = 0.3, evade = 0.32, feint = 0.2, punish = 0.55, dashIn = 0.5,
		dashOut = 0.5, gapCloser = "DashStrike", gap = 0.4, comboGap = 0.06, armor = 0, speed = 1.15 },
	fx = { core = Color3.fromRGB(255, 200, 210), a = Color3.fromRGB(230, 30, 60), b = Color3.fromRGB(60, 0, 12),
		aura = "blood", sig = "fang" },
}
S.E07 = {
	name = "Ceifador Encapuzado", height = 8.5, biome = "Inferno",
	weapon = { R = "W_E07", len = 6.4 }, hands = "R",
	gait = { weight = 1.0, bounce = 0.7, swing = 0.8 }, stance = { crouch = 8, lean = 10, guard = 0.7 },
	combos = { { "Rising", "Overhead" }, { "Reap", "Backhand" }, { "Cleave", "Rising", "Overhead" }, { "Feint", "Reap" } },
	ai = { reach = 10, pref = 8.5, aggr = 0.6, think = 0.35, evade = 0.25, feint = 0.3, punish = 0.5, dashIn = 0.35,
		dashOut = 0.45, gapCloser = "DashStrike", gap = 0.5, comboGap = 0.14, armor = 0, speed = 1.0 },
	fx = { core = Color3.fromRGB(255, 190, 160), a = Color3.fromRGB(210, 40, 40), b = Color3.fromRGB(40, 0, 20),
		aura = "hellfire", sig = "reaver" },
}
S.E08 = {
	name = "Arauto Alado das Almas", height = 11, biome = "Inferno",
	weapon = { R = "W_E08", len = 8.5 }, hands = "R",
	gait = { weight = 1.1, bounce = 0.6, swing = 0.7 }, stance = { crouch = 6, lean = 6, guard = 0.9 },
	combos = { { "Spin", "Overhead" }, { "Thrust", "Cleave", "Backhand" }, { "Rising", "Spin" }, { "Feint", "Overhead" } },
	ai = { reach = 12, pref = 10, aggr = 0.65, think = 0.33, evade = 0.28, feint = 0.25, punish = 0.5, dashIn = 0.4,
		dashOut = 0.4, gapCloser = "DashStrike", gap = 0.55, comboGap = 0.12, armor = 1, speed = 1.0 },
	fx = { core = Color3.fromRGB(230, 220, 255), a = Color3.fromRGB(150, 60, 255), b = Color3.fromRGB(30, 0, 60),
		aura = "soul", sig = "soul" },
}
S.E09 = {
	name = "Garra do Abismo — Mini Boss", height = 13, biome = "Inferno",
	hands = "C", -- garras afiadas sao a arma (sem espada)
	gait = { weight = 0.9, bounce = 0.6, swing = 1.3 }, stance = { crouch = 18, lean = 22, guard = 0.3 },
	combos = { { "ClawR", "ClawL", "ClawR" }, { "ClawL", "ClawR", "Pounce" }, { "Pounce", "ClawR" }, { "ClawR", "ClawL", "ClawR", "ClawL" } },
	ai = { reach = 11, pref = 9, aggr = 0.9, think = 0.22, evade = 0.35, feint = 0.1, punish = 0.7, dashIn = 0.6,
		dashOut = 0.45, gapCloser = "Pounce", gap = 0.6, comboGap = 0.03, armor = 1, speed = 1.2, roar = true },
	fx = { core = Color3.fromRGB(255, 160, 180), a = Color3.fromRGB(200, 0, 40), b = Color3.fromRGB(30, 0, 8),
		aura = "abyss", sig = "claw" },
}
S.E10 = {
	name = "Malakar, Soberano do Abismo — Boss Final", height = 18, biome = "Inferno",
	weapon = { R = "W_E10a", L = "W_E10b", len = 13 }, hands = "B",
	gait = { weight = 1.3, bounce = 0.8, swing = 0.6 }, stance = { crouch = 12, lean = 12, guard = 0.9 },
	combos = { { "DualCross", "Flurry", "Spin" }, { "Cleave", "Backhand_L", "DualCross" }, { "Flurry", "LeapSlam" },
		{ "Feint", "DualCross", "Spin" }, { "Thrust", "Thrust_L", "DualCross" } },
	ai = { reach = 18, pref = 14, aggr = 0.85, think = 0.28, evade = 0.25, feint = 0.3, punish = 0.65, dashIn = 0.5,
		dashOut = 0.35, gapCloser = "LeapSlam", gap = 0.6, comboGap = 0.1, armor = 3, speed = 1.0, roar = true },
	fx = { core = Color3.fromRGB(255, 220, 230), a = Color3.fromRGB(255, 20, 50), a2 = Color3.fromRGB(160, 40, 255),
		b = Color3.fromRGB(20, 0, 10), aura = "void", sig = "dual_abyss" },
}
S.E11 = {
	name = "Querubim de Madeira", height = 7, biome = "Sky",
	weapon = { R = "W_E11", len = 4.8 }, hands = "R",
	gait = { weight = 0.7, bounce = 0.5, swing = 0.8, hover = 0.6 }, stance = { crouch = 4, lean = 4, guard = 0.6 },
	combos = { { "Fencer", "Cleave" }, { "Thrust", "Rising" }, { "Cleave", "Backhand", "Fencer" }, { "Feint", "Fencer" } },
	ai = { reach = 8.5, pref = 7.5, aggr = 0.6, think = 0.32, evade = 0.4, feint = 0.22, punish = 0.5, dashIn = 0.4,
		dashOut = 0.55, gapCloser = "Fencer", gap = 0.45, comboGap = 0.1, armor = 0, speed = 1.1 },
	fx = { core = Color3.fromRGB(255, 255, 240), a = Color3.fromRGB(255, 220, 130), b = Color3.fromRGB(150, 200, 255),
		aura = "holy", sig = "feather" },
}
S.E12 = {
	name = "Serafim do Juizo", height = 9, biome = "Sky",
	weapon = { R = "W_E12", len = 7 }, hands = "R",
	gait = { weight = 0.9, bounce = 0.5, swing = 0.6, hover = 0.4 }, stance = { crouch = 4, lean = 2, guard = 0.8 },
	combos = { { "Overhead", "Thrust" }, { "Cleave", "Overhead" }, { "Rising", "Overhead" }, { "Feint", "Overhead" }, { "Spin" } },
	ai = { reach = 10.5, pref = 9, aggr = 0.55, think = 0.38, evade = 0.25, feint = 0.35, punish = 0.6, dashIn = 0.3,
		dashOut = 0.4, gapCloser = "DashStrike", gap = 0.5, comboGap = 0.2, armor = 1, speed = 0.95 },
	fx = { core = Color3.fromRGB(255, 255, 255), a = Color3.fromRGB(255, 210, 90), b = Color3.fromRGB(255, 160, 40),
		aura = "judgment", sig = "judgment" },
}
S.E13 = {
	name = "Arcanjo das Seis Asas", height = 14, biome = "Sky",
	weapon = { R = "W_E13a", L = "W_E13b", len = 8 }, hands = "B",
	gait = { weight = 0.9, bounce = 0.4, swing = 0.5, hover = 0.8 }, stance = { crouch = 6, lean = 4, guard = 0.9 },
	combos = { { "DualCross", "Flurry" }, { "Fencer", "Fencer_L", "DualCross" }, { "Spin", "DualCross" }, { "Flurry", "Rising" } },
	ai = { reach = 13, pref = 11, aggr = 0.7, think = 0.28, evade = 0.35, feint = 0.2, punish = 0.6, dashIn = 0.45,
		dashOut = 0.5, gapCloser = "Fencer", gap = 0.5, comboGap = 0.08, armor = 1, speed = 1.05 },
	fx = { core = Color3.fromRGB(255, 255, 255), a = Color3.fromRGB(120, 210, 255), a2 = Color3.fromRGB(255, 215, 120),
		b = Color3.fromRGB(60, 120, 255), aura = "radiant", sig = "twin_seraph" },
}

-- Qual inimigo rigado substitui cada variante regional (as variantes mantem vida/dano/recompensa balanceados)
S.VARIANT_SKIN = {
	LavaWeak_N2 = "E01", LavaWeak_N2b = "E01", LavaStrong_N3 = "E02", LavaStrong_N3b = "E02",
	LavaMini_Chains = "E03", LavaMini_Cauldron = "E03", LavaBoss = "E04",
	-- InfernoWeak_N2 = "E05" (modelo 5 pendente de creditos Tripo: mantem o rig antigo ate la)
	InfernoWeak_N2b = "E06", InfernoStrong_N3 = "E07", InfernoStrong_N3b = "E08",
	InfernoMini_Skulls = "E09", InfernoMini_Pinnacle = "E09", InfernoBoss = "E10",
	SkyWeak_N2 = "E11", SkyWeak_N2b = "E12", SkyStrong_N3 = "E13", SkyStrong_N3b = "E13",
	-- SkyMini_* = "E14", SkyBoss = "E15" (modelos 14 e 15 pendentes de creditos Tripo)
}

-- So ativa a skin se o modelo ja estiver em ReplicatedStorage.EnemySkins (fallback seguro para o rig antigo)
function S.available(skin)
	local rs = game:GetService("ReplicatedStorage")
	local f = rs:FindFirstChild("EnemySkins")
	return f ~= nil and f:FindFirstChild(skin) ~= nil
end

return S
