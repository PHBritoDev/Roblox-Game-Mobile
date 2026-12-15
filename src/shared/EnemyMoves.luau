--!strict
-- Biblioteca de animacoes reutilizavel para QUALQUER rig com os nomes canonicos de osso
-- (Hips, Spine, Chest, Neck, Head, Jaw, Left/Right UpperArm/LowerArm/Hand/UpperLeg/LowerLeg/Foot,
--  <Lado>Wing1-3 / WingB1-3 / WingC1-3, Tail1-5, Cape1-3).
--
-- As rotacoes sao "canonicas": graus em eixos do MODELO no repouso (X = direita do personagem,
-- Y = cima, Z = costas; frente = -Z). O cliente converte para Bone.Transform com
--   T = Rrest^-1 * L * Rrest
-- entao o mesmo clipe funciona em rigs com roll/orientacao de osso diferentes.
-- L = Ry * Rx * Rz (abre/fecha no Z, levanta para frente no X, gira horizontalmente no Y).
--   Braco para frente: +X | braco direito para fora: +Z | esquerdo para fora: -Z
--   Cotovelo/joelho: antebraco para frente +X, canela para tras -X | tronco inclina p/ frente: -X
--   Girar para a esquerda: +Y | mandibula abre: -X
--
-- Cada golpe tem metadados lidos pelo SERVIDOR (janela de acerto, alcance, arco, dano, investida)
-- e quadros-chave lidos pelo CLIENTE. Uma unica fonte => animacao e dano nunca dessincronizam.

export type Vec = { number }
export type Key = { t: number, e: string?, p: { [string]: Vec }, root: Vec? }
export type Move = {
	dur: number,
	keys: { Key },
	hits: { { number } }?, -- janelas {t0, t1} (s) em que o golpe causa dano
	reach: number?, -- alcance em multiplos da altura do inimigo (somado ao raio base)
	arc: number?, -- graus (360 = em volta)
	dmg: number?, -- multiplicador de dano por acerto
	heavy: boolean?, -- derruba/empurra
	lunge: { number }?, -- {t0, t1, distancia em alturas} investida para frente durante o golpe
	launch: boolean?,
	trail: { number }?, -- {t0, t1} rastro da arma visivel
	weapon: string?, -- "R" | "L" | "B" (ambas) | "C" (garras)
	jump: { number }?, -- {t0, t1, alturaEmAlturas} arco vertical do corpo (o servidor tambem sobe o root)
	loop: boolean?,
	fx: string?, -- forma do VFX (rise/spin/thrust/cross/slam/fall/finisher)
	fly: boolean?, -- golpe de voo (nao pousa)
	upper: boolean?, -- so tronco/bracos: se o jogador anda, as pernas seguem a locomocao
}

local M = {}

local SH = {
	H = "Hips", S = "Spine", C = "Chest", N = "Neck", Hd = "Head", J = "Jaw",
	rUA = "RightUpperArm", rLA = "RightLowerArm", rH = "RightHand",
	lUA = "LeftUpperArm", lLA = "LeftLowerArm", lH = "LeftHand",
	rUL = "RightUpperLeg", rLL = "RightLowerLeg", rF = "RightFoot",
	lUL = "LeftUpperLeg", lLL = "LeftLowerLeg", lF = "LeftFoot",
}

-- expande abreviacoes
local function P(t: { [string]: Vec }): { [string]: Vec }
	local o = {}
	for k, v in pairs(t) do
		o[SH[k] or k] = v
	end
	return o
end

local function K(t: number, p: { [string]: Vec }, root: Vec?, e: string?): Key
	return { t = t, p = P(p), root = root, e = e }
end

-- espelha esquerda <-> direita (para golpes com a mao esquerda / variantes)
local function mirrorName(n: string): string
	if n:sub(1, 4) == "Left" then
		return "Right" .. n:sub(5)
	elseif n:sub(1, 5) == "Right" then
		return "Left" .. n:sub(6)
	end
	return n
end
function M.mirror(mv: Move): Move
	local keys = {}
	for _, k in ipairs(mv.keys) do
		local p = {}
		for n, v in pairs(k.p) do
			p[mirrorName(n)] = { v[1], -v[2], -v[3] }
		end
		local r = k.root
		table.insert(keys, { t = k.t, e = k.e, p = p, root = if r then { -r[1], r[2], r[3], -(r[4] or 0) } else nil })
	end
	local c = table.clone(mv)
	c.keys = keys
	if mv.weapon == "R" then
		c.weapon = "L"
	elseif mv.weapon == "L" then
		c.weapon = "R"
	end
	return c
end

-- root = {x, y, z (fracao da altura), yaw graus}
local Z = { 0, 0, 0 }

-- ===================== GOLPES DE ARMA (mao direita) =====================
M.Moves = {} :: { [string]: Move }
local Mv = M.Moves

-- Corte horizontal da direita para a esquerda, com torcao do tronco e passo de apoio
Mv.Cleave = {
	dur = 0.95, hits = { { 0.4, 0.52 } }, reach = 1.0, arc = 150, dmg = 1.0, weapon = "R", trail = { 0.34, 0.56 },
	lunge = { 0.36, 0.5, 0.18 },
	keys = {
		K(0, {}),
		K(0.36, { C = { -6, -38, 0 }, S = { -4, -14, 0 }, rUA = { 10, -55, 82 }, rLA = { 40, 0, 0 }, rH = { 0, 0, -20 },
			lUA = { 25, 0, -30 }, lLA = { 50, 0, 0 }, rUL = { 22, 0, 6 }, rLL = { -24, 0, 0 }, lUL = { -14, 0, -8 }, J = { -6, 0, 0 } },
			{ 0, -0.04, 0, -10 }, "io"),
		K(0.5, { C = { -10, 32, 0 }, S = { -6, 14, 0 }, rUA = { 15, 92, 80 }, rLA = { 8, 0, 0 }, rH = { 0, 0, 10 },
			lUA = { -10, 0, -40 }, lLA = { 30, 0, 0 }, rUL = { 34, 0, 6 }, rLL = { -30, 0, 0 }, lUL = { -22, 0, -8 }, lLL = { -10, 0, 0 }, J = { -14, 0, 0 } },
			{ 0, -0.06, -0.02, 14 }, "out"),
		K(0.95, {}, nil, "io"),
	},
}

-- Revide de costas (esquerda -> direita), encaixa depois do Cleave
Mv.Backhand = {
	dur = 0.82, hits = { { 0.3, 0.42 } }, reach = 0.95, arc = 140, dmg = 1.05, weapon = "R", trail = { 0.26, 0.46 },
	lunge = { 0.28, 0.4, 0.14 },
	keys = {
		K(0, { C = { -10, 30, 0 }, rUA = { 42, 98, 78 }, rLA = { 15, 0, 0 } }),
		K(0.26, { C = { -8, 46, 0 }, S = { -4, 14, 0 }, rUA = { 35, 105, 72 }, rLA = { 35, 0, 0 }, rH = { 0, 0, 25 },
			lUA = { 20, 0, -25 }, lLA = { 40, 0, 0 }, lUL = { 20, 0, -6 }, lLL = { -20, 0, 0 } }, { 0, -0.03, 0, 18 }, "io"),
		K(0.42, { C = { -6, -40, 0 }, S = { -2, -16, 0 }, rUA = { 5, 70, 85 }, rLA = { 6, 0, 0 }, rH = { 0, 0, -15 },
			lUA = { 10, 0, -45 }, rUL = { -16, 0, 8 }, lUL = { 28, 0, -6 }, lLL = { -26, 0, 0 } }, { 0, -0.05, -0.02, -16 }, "out"),
		K(0.82, {}, nil, "io"),
	},
}

-- Golpe vertical de cima para baixo com as duas maos (pesado)
Mv.Overhead = {
	dur = 1.2, hits = { { 0.6, 0.7 } }, reach = 1.1, arc = 70, dmg = 1.4, heavy = true, weapon = "R", trail = { 0.54, 0.74 },
	lunge = { 0.55, 0.66, 0.3 },
	keys = {
		K(0, {}),
		K(0.52, { S = { 12, 0, 0 }, C = { 14, -8, 0 }, N = { -8, 0, 0 }, rUA = { 152, 0, 18 }, rLA = { 70, 0, 0 },
			lUA = { 150, 0, -10 }, lLA = { 75, 0, 0 }, rUL = { 8, 0, 6 }, lUL = { 24, 0, -6 }, lLL = { -30, 0, 0 }, J = { -18, 0, 0 } },
			{ 0, 0.02, 0.03, 0 }, "io"),
		K(0.66, { S = { -26, 0, 0 }, C = { -24, 6, 0 }, N = { 14, 0, 0 }, rUA = { 62, 10, 10 }, rLA = { 4, 0, 0 },
			lUA = { 58, -8, 18 }, lLA = { 10, 0, 0 }, rUL = { -10, 0, 6 }, lUL = { 52, 0, -6 }, lLL = { -60, 0, 0 }, lF = { 10, 0, 0 },
			rLL = { -20, 0, 0 }, J = { -22, 0, 0 } }, { 0, -0.12, -0.08, 0 }, "out"),
		K(0.9, { S = { -18, 0, 0 }, C = { -14, 0, 0 }, rUA = { 50, 0, 10 }, lUA = { 46, 0, 14 }, lUL = { 46, 0, -6 }, lLL = { -54, 0, 0 },
			rLL = { -16, 0, 0 } }, { 0, -0.1, -0.08, 0 }),
		K(1.2, {}, nil, "io"),
	},
}

-- Estocada com investida
Mv.Thrust = {
	dur = 0.85, hits = { { 0.34, 0.46 } }, reach = 1.35, arc = 40, dmg = 1.15, weapon = "R", trail = { 0.3, 0.48 },
	lunge = { 0.3, 0.44, 0.45 },
	keys = {
		K(0, {}),
		K(0.28, { C = { 0, -30, 0 }, S = { 4, -10, 0 }, rUA = { -30, -10, 28 }, rLA = { 105, 0, 0 }, rH = { -20, 0, 0 },
			lUA = { 60, 0, -30 }, lLA = { 20, 0, 0 }, rUL = { -10, 0, 8 }, lUL = { 30, 0, -6 }, lLL = { -40, 0, 0 } },
			{ 0, -0.05, 0.04, -20 }, "io"),
		K(0.42, { C = { -16, 18, 0 }, S = { -10, 6, 0 }, rUA = { 92, 8, 6 }, rLA = { 0, 0, 0 }, rH = { -48, 0, 0 },
			lUA = { -30, 0, -40 }, lLA = { 30, 0, 0 }, rUL = { 50, 0, 6 }, rLL = { -48, 0, 0 }, lUL = { -30, 0, -6 }, lLL = { -12, 0, 0 } },
			{ 0, -0.1, -0.06, 12 }, "out"),
		K(0.85, {}, nil, "io"),
	},
}

-- Corte ascendente que levanta o alvo
Mv.Rising = {
	dur = 0.9, hits = { { 0.32, 0.44 } }, reach = 1.0, arc = 90, dmg = 1.1, launch = true, weapon = "R", trail = { 0.28, 0.5 },
	keys = {
		K(0, {}),
		K(0.28, { S = { -18, 20, 0 }, C = { -14, 24, 0 }, rUA = { -20, 40, -20 }, rLA = { 30, 0, 0 }, rH = { 0, 0, 20 },
			lUA = { 20, 0, -20 }, rUL = { 30, 0, 6 }, rLL = { -50, 0, 0 }, lUL = { 30, 0, -6 }, lLL = { -50, 0, 0 } },
			{ 0, -0.12, 0, 16 }, "io"),
		K(0.44, { S = { 10, -14, 0 }, C = { 12, -24, 0 }, N = { -10, 0, 0 }, rUA = { 125, -20, 30 }, rLA = { 10, 0, 0 },
			lUA = { 0, 0, -45 }, lLA = { 20, 0, 0 }, rUL = { 0, 0, 6 }, lUL = { -6, 0, -6 } }, { 0, 0.06, 0, -12 }, "out"),
		K(0.9, {}, nil, "io"),
	},
}

-- Giro completo de 360 graus com a arma estendida
Mv.Spin = {
	dur = 1.15, hits = { { 0.42, 0.62 }, { 0.62, 0.8 } }, reach = 1.05, arc = 360, dmg = 0.75, weapon = "R", trail = { 0.36, 0.84 },
	keys = {
		K(0, {}),
		K(0.36, { C = { -6, -40, 0 }, S = { 0, -20, 0 }, rUA = { 0, -40, 84 }, rLA = { 10, 0, 0 }, lUA = { 0, 0, -60 },
			rUL = { 20, 0, 10 }, rLL = { -30, 0, 0 }, lUL = { 20, 0, -10 }, lLL = { -30, 0, 0 } }, { 0, -0.08, 0, 30 }, "io"),
		K(0.6, { C = { -8, 10, 0 }, rUA = { 0, 0, 88 }, rLA = { 0, 0, 0 }, lUA = { 0, 0, -70 }, rUL = { 10, 0, 14 }, lUL = { 10, 0, -14 },
			rLL = { -20, 0, 0 }, lLL = { -20, 0, 0 } }, { 0, -0.06, 0, -170 }, "lin"),
		K(0.84, { C = { -8, 30, 0 }, rUA = { 0, 30, 86 }, lUA = { 0, 0, -60 }, rUL = { 20, 0, 10 }, lUL = { 20, 0, -10 },
			rLL = { -30, 0, 0 }, lLL = { -30, 0, 0 } }, { 0, -0.08, 0, -330 }, "out"),
		K(1.15, {}, { 0, 0, 0, -360 }, "io"),
	},
}

-- Salto + golpe de impacto no chao (area)
Mv.LeapSlam = {
	dur = 1.5, hits = { { 0.98, 1.1 } }, reach = 1.25, arc = 360, dmg = 1.6, heavy = true, weapon = "R", trail = { 0.8, 1.06 },
	lunge = { 0.35, 0.98, 0.9 }, jump = { 0.35, 0.98, 0.55 },
	keys = {
		K(0, {}),
		K(0.32, { S = { -20, 0, 0 }, C = { -16, 0, 0 }, rUA = { -40, 0, 20 }, lUA = { -40, 0, -20 }, rUL = { 50, 0, 6 }, rLL = { -90, 0, 0 },
			lUL = { 50, 0, -6 }, lLL = { -90, 0, 0 }, rF = { 30, 0, 0 }, lF = { 30, 0, 0 }, J = { -10, 0, 0 } }, { 0, -0.2, 0, 0 }, "io"),
		K(0.7, { S = { 16, 0, 0 }, C = { 14, 0, 0 }, N = { -14, 0, 0 }, rUA = { 155, 0, 14 }, rLA = { 60, 0, 0 }, lUA = { 150, 0, -14 }, lLA = { 60, 0, 0 },
			rUL = { 40, 0, 6 }, rLL = { -70, 0, 0 }, lUL = { 10, 0, -6 }, lLL = { -30, 0, 0 }, J = { -26, 0, 0 } }, nil, "out"),
		K(1.0, { S = { -30, 0, 0 }, C = { -26, 0, 0 }, N = { 18, 0, 0 }, rUA = { 55, 0, 10 }, rLA = { 0, 0, 0 }, lUA = { 50, 0, -10 },
			rUL = { 60, 0, 10 }, rLL = { -100, 0, 0 }, lUL = { -10, 0, -10 }, lLL = { -60, 0, 0 }, J = { -30, 0, 0 } }, { 0, -0.24, -0.06, 0 }, "in"),
		K(1.2, { S = { -24, 0, 0 }, C = { -20, 0, 0 }, rUA = { 45, 0, 10 }, lUA = { 40, 0, -10 }, rUL = { 55, 0, 10 }, rLL = { -95, 0, 0 },
			lUL = { -6, 0, -10 }, lLL = { -55, 0, 0 } }, { 0, -0.22, -0.06, 0 }),
		K(1.5, {}, nil, "io"),
	},
}

-- Ceifada larga (foice): puxa da direita-atras, varre baixo e recolhe
Mv.Reap = {
	dur = 1.25, hits = { { 0.5, 0.7 } }, reach = 1.3, arc = 200, dmg = 1.25, heavy = true, weapon = "R", trail = { 0.44, 0.76 },
	lunge = { 0.48, 0.66, 0.22 },
	keys = {
		K(0, {}),
		K(0.44, { S = { -8, -40, 0 }, C = { -6, -36, 0 }, rUA = { 120, -70, 60 }, rLA = { 50, 0, 0 }, lUA = { 100, -40, -18 }, lLA = { 60, 0, 0 },
			rUL = { -14, 0, 10 }, lUL = { 30, 0, -10 }, lLL = { -40, 0, 0 }, J = { -12, 0, 0 } }, { 0, -0.06, 0.02, -24 }, "io"),
		K(0.68, { S = { -22, 34, 0 }, C = { -18, 40, 0 }, rUA = { 40, 65, 70 }, rLA = { 10, 0, 0 }, lUA = { 55, 40, -10 }, lLA = { 30, 0, 0 },
			rUL = { 46, 0, 10 }, rLL = { -60, 0, 0 }, lUL = { -20, 0, -12 }, lLL = { -20, 0, 0 }, J = { -24, 0, 0 } }, { 0, -0.16, -0.04, 26 }, "out"),
		K(0.92, { S = { -10, 20, 0 }, C = { -8, 24, 0 }, rUA = { 60, 90, 50 }, rLA = { 40, 0, 0 }, lUA = { 60, 80, 20 }, rUL = { 30, 0, 10 },
			rLL = { -40, 0, 0 } }, { 0, -0.1, -0.03, 16 }),
		K(1.25, {}, nil, "io"),
	},
}

-- Cruz dupla: as duas laminas sobem cruzadas e abrem em X (duas armas)
Mv.DualCross = {
	dur = 0.95, hits = { { 0.4, 0.52 } }, reach = 1.0, arc = 130, dmg = 1.3, weapon = "B", trail = { 0.34, 0.56 },
	lunge = { 0.36, 0.5, 0.25 },
	keys = {
		K(0, {}),
		K(0.34, { S = { -6, 0, 0 }, C = { -10, 0, 0 }, rUA = { 150, 40, -10 }, rLA = { 60, 0, 0 }, lUA = { 150, -40, 10 }, lLA = { 60, 0, 0 },
			rUL = { 24, 0, 8 }, rLL = { -40, 0, 0 }, lUL = { 24, 0, -8 }, lLL = { -40, 0, 0 }, J = { -10, 0, 0 } }, { 0, -0.08, 0, 0 }, "io"),
		K(0.5, { S = { -20, 0, 0 }, C = { -18, 0, 0 }, rUA = { 65, 0, -25 }, rLA = { 8, 0, 0 }, lUA = { 65, 0, 25 }, lLA = { 0, 0, 0 },
			rUL = { 40, 0, 10 }, rLL = { -50, 0, 0 }, lUL = { -10, 0, -10 }, J = { -22, 0, 0 } }, { 0, -0.12, -0.05, 0 }, "out"),
		K(0.95, {}, nil, "io"),
	},
}

-- Rajada: estocadas alternadas rapidas com duas armas
Mv.Flurry = {
	dur = 1.25, hits = { { 0.18, 0.26 }, { 0.4, 0.48 }, { 0.62, 0.7 }, { 0.84, 0.94 } }, reach = 1.1, arc = 60, dmg = 0.45, weapon = "B",
	trail = { 0.12, 0.98 }, lunge = { 0.1, 0.95, 0.5 },
	keys = {
		K(0, {}),
		K(0.12, { C = { -6, 20, 0 }, rUA = { -20, 0, 20 }, rLA = { 100, 0, 0 }, lUA = { 70, 0, -10 }, lLA = { 10, 0, 0 }, rUL = { 20, 0, 6 }, rLL = { -30, 0, 0 } }, { 0, -0.06, 0, 10 }),
		K(0.22, { C = { -8, -20, 0 }, rUA = { 85, 0, 6 }, rLA = { 0, 0, 0 }, rH = { -45, 0, 0 }, lUA = { -20, 0, -20 }, lLA = { 100, 0, 0 }, lUL = { 20, 0, -6 }, lLL = { -30, 0, 0 } }, { 0, -0.07, 0, -10 }, "out"),
		K(0.44, { C = { -8, 20, 0 }, lUA = { 85, 0, -6 }, lLA = { 0, 0, 0 }, lH = { -45, 0, 0 }, rUA = { -20, 0, 20 }, rLA = { 100, 0, 0 }, rUL = { 20, 0, 6 }, rLL = { -30, 0, 0 } }, { 0, -0.07, 0, 10 }, "out"),
		K(0.66, { C = { -8, -20, 0 }, rUA = { 85, 0, 6 }, rLA = { 0, 0, 0 }, rH = { -45, 0, 0 }, lUA = { -20, 0, -20 }, lLA = { 100, 0, 0 }, lUL = { 20, 0, -6 }, lLL = { -30, 0, 0 } }, { 0, -0.07, 0, -10 }, "out"),
		K(0.9, { C = { -14, 0, 0 }, S = { -8, 0, 0 }, rUA = { 88, -10, 6 }, lUA = { 88, 10, -6 }, rLA = { 0, 0, 0 }, lLA = { 0, 0, 0 }, rUL = { 40, 0, 6 }, rLL = { -44, 0, 0 } }, { 0, -0.1, -0.04, 0 }, "out"),
		K(1.25, {}, nil, "io"),
	},
}

-- Garras: golpe diagonal de cima para baixo (direita); a esquerda e espelhada
Mv.ClawR = {
	dur = 0.62, hits = { { 0.24, 0.34 } }, reach = 0.85, arc = 120, dmg = 0.8, weapon = "C", trail = { 0.2, 0.38 },
	lunge = { 0.2, 0.32, 0.18 },
	keys = {
		K(0, {}),
		K(0.2, { C = { 6, -30, 0 }, S = { 4, -10, 0 }, rUA = { 160, -10, 50 }, rLA = { 40, 0, 0 }, rH = { 30, 0, 0 }, lUA = { 30, 0, -30 },
			lUL = { 20, 0, -6 }, lLL = { -30, 0, 0 }, J = { -20, 0, 0 } }, { 0, -0.03, 0, -14 }, "io"),
		K(0.34, { C = { -20, 30, 0 }, S = { -10, 12, 0 }, rUA = { 55, 45, 42 }, rLA = { 10, 0, 0 }, rH = { -20, 0, 0 }, lUA = { -10, 0, -40 },
			rUL = { 30, 0, 6 }, rLL = { -30, 0, 0 }, J = { -30, 0, 0 } }, { 0, -0.08, -0.03, 16 }, "out"),
		K(0.62, {}, nil, "io"),
	},
}

-- Bote: salta para frente com as duas garras
Mv.Pounce = {
	dur = 1.05, hits = { { 0.55, 0.7 } }, reach = 0.95, arc = 100, dmg = 1.35, heavy = true, weapon = "C", trail = { 0.4, 0.72 },
	lunge = { 0.25, 0.62, 1.1 }, jump = { 0.25, 0.62, 0.3 },
	keys = {
		K(0, {}),
		K(0.22, { S = { -30, 0, 0 }, C = { -20, 0, 0 }, N = { 20, 0, 0 }, rUA = { -30, 0, 30 }, lUA = { -30, 0, -30 }, rUL = { 60, 0, 10 },
			rLL = { -100, 0, 0 }, lUL = { 60, 0, -10 }, lLL = { -100, 0, 0 }, J = { -16, 0, 0 } }, { 0, -0.22, 0, 0 }, "io"),
		K(0.45, { S = { -10, 0, 0 }, C = { 6, 0, 0 }, rUA = { 170, 0, 30 }, rLA = { 30, 0, 0 }, lUA = { 170, 0, -30 }, lLA = { 30, 0, 0 },
			rUL = { -20, 0, 6 }, rLL = { -40, 0, 0 }, lUL = { 30, 0, -6 }, lLL = { -60, 0, 0 }, J = { -36, 0, 0 } }, nil, "out"),
		K(0.66, { S = { -30, 0, 0 }, C = { -26, 0, 0 }, rUA = { 50, 30, 20 }, lUA = { 50, -30, -20 }, rUL = { 50, 0, 10 }, rLL = { -80, 0, 0 },
			lUL = { 50, 0, -10 }, lLL = { -80, 0, 0 }, J = { -30, 0, 0 } }, { 0, -0.2, -0.04, 0 }, "in"),
		K(1.05, {}, nil, "io"),
	},
}

-- Investida de ombro (curta, empurra)
Mv.Bash = {
	dur = 0.75, hits = { { 0.26, 0.38 } }, reach = 0.7, arc = 80, dmg = 0.85, heavy = true, weapon = "R",
	lunge = { 0.2, 0.36, 0.55 },
	keys = {
		K(0, {}),
		K(0.2, { S = { -10, 30, 0 }, C = { -8, 34, 0 }, lUA = { 20, 0, -50 }, lLA = { 90, 0, 0 }, rUA = { -10, 0, 30 }, rUL = { 20, 0, 6 },
			rLL = { -30, 0, 0 } }, { 0, -0.08, 0, 30 }, "io"),
		K(0.34, { S = { -24, 40, 0 }, C = { -20, 40, 0 }, lUA = { 40, 0, -40 }, lLA = { 100, 0, 0 }, rUA = { -30, 0, 40 }, lUL = { 46, 0, -6 },
			lLL = { -50, 0, 0 }, rUL = { -20, 0, 6 }, J = { -18, 0, 0 } }, { 0, -0.12, -0.04, 40 }, "out"),
		K(0.75, {}, nil, "io"),
	},
}

-- Estocada de esgrimista: base baixa e lunge longo
Mv.Fencer = {
	dur = 0.8, hits = { { 0.3, 0.4 } }, reach = 1.5, arc = 30, dmg = 1.0, weapon = "R", trail = { 0.26, 0.42 },
	lunge = { 0.24, 0.38, 0.75 },
	keys = {
		K(0, {}),
		K(0.22, { C = { 0, -60, 0 }, S = { 0, -30, 0 }, rUA = { 40, -10, 30 }, rLA = { 80, 0, 0 }, lUA = { 60, 0, -60 }, lLA = { 70, 0, 0 },
			rUL = { 30, 0, 6 }, rLL = { -50, 0, 0 }, lUL = { -10, 0, -14 }, lLL = { -40, 0, 0 } }, { 0, -0.1, 0, -40 }, "io"),
		K(0.36, { C = { -10, -70, 0 }, S = { -6, -30, 0 }, rUA = { 95, -5, 4 }, rLA = { 0, 0, 0 }, rH = { -50, 0, 0 }, lUA = { -30, 0, -70 }, lLA = { 10, 0, 0 },
			rUL = { 70, 0, 4 }, rLL = { -60, 0, 0 }, rF = { 10, 0, 0 }, lUL = { -40, 0, -10 }, lLL = { -6, 0, 0 } }, { 0, -0.16, -0.05, -45 }, "out"),
		K(0.8, {}, nil, "io"),
	},
}

-- Finta: arma ameaca o golpe pesado e cancela (le o esquivar do jogador)
Mv.Feint = {
	dur = 0.6, weapon = "R",
	keys = {
		K(0, {}),
		K(0.3, { S = { 10, 0, 0 }, C = { 12, -8, 0 }, rUA = { 142, 0, 18 }, rLA = { 60, 0, 0 }, lUA = { 128, 0, -10 }, lLA = { 60, 0, 0 },
			lUL = { 20, 0, -6 }, lLL = { -26, 0, 0 }, J = { -14, 0, 0 } }, { 0, 0.01, 0.02, 0 }, "io"),
		K(0.6, {}, nil, "io"),
	},
}

-- ===================== MOVIMENTO / REACOES =====================
local function lean(fx: number, side: number, crouch: number): Key
	return K(0, { S = { -fx, 0, side * 0.5 }, C = { -fx * 0.6, 0, side * 0.4 },
		rUA = { -fx * 1.6, 0, 20 + side * 0.5 }, lUA = { -fx * 1.6, 0, -20 + side * 0.5 }, rLA = { 30, 0, 0 }, lLA = { 30, 0, 0 },
		rUL = { fx * 0.8 + crouch, 0, 8 }, lUL = { -fx * 0.4 + crouch, 0, -8 }, rLL = { -crouch * 1.6, 0, 0 }, lLL = { -crouch * 1.6 - 20, 0, 0 } },
		{ 0, -crouch / 400, 0, 0 })
end
local function hold(k: Key, dur: number): { Key }
	local a = table.clone(k)
	a.t = 0
	local b = table.clone(k)
	b.t = dur * 0.7
	return { K(0, {}), (function()
		local m = table.clone(k)
		m.t = dur * 0.18
		m.e = "out"
		return m
	end)(), b, K(dur, {}, nil, "io") }
end
Mv.DashF = { dur = 0.38, keys = hold(lean(22, 0, 14), 0.38) }
Mv.DashB = { dur = 0.38, keys = hold(lean(-18, 0, 18), 0.38) }
Mv.DashL = { dur = 0.38, keys = hold(lean(6, -18, 14), 0.38) }
Mv.DashR = { dur = 0.38, keys = hold(lean(6, 18, 14), 0.38) }

-- Ataque em investida: dash longo terminando em corte (usa o Thrust como impacto)
Mv.DashStrike = {
	dur = 0.9, hits = { { 0.42, 0.54 } }, reach = 1.2, arc = 70, dmg = 1.25, weapon = "R", trail = { 0.3, 0.58 },
	lunge = { 0.05, 0.5, 1.6 },
	keys = {
		K(0, {}),
		K(0.15, { S = { -26, 0, 0 }, C = { -14, -20, 0 }, rUA = { -40, -20, 40 }, rLA = { 60, 0, 0 }, lUA = { -40, 0, -30 },
			rUL = { 40, 0, 6 }, rLL = { -50, 0, 0 }, lUL = { -20, 0, -6 }, lLL = { -40, 0, 0 } }, { 0, -0.1, 0, -16 }, "out"),
		K(0.4, { S = { -26, 0, 0 }, C = { -14, -30, 0 }, rUA = { 10, -60, 80 }, rLA = { 30, 0, 0 }, lUA = { -40, 0, -30 },
			rUL = { 10, 0, 6 }, rLL = { -30, 0, 0 }, lUL = { 20, 0, -6 }, lLL = { -60, 0, 0 } }, { 0, -0.1, 0, -20 }),
		K(0.52, { S = { -18, 30, 0 }, C = { -12, 40, 0 }, rUA = { 15, 70, 80 }, rLA = { 0, 0, 0 }, lUA = { 0, 0, -50 },
			rUL = { 50, 0, 6 }, rLL = { -50, 0, 0 }, lUL = { -30, 0, -6 } }, { 0, -0.12, -0.04, 20 }, "out"),
		K(0.9, {}, nil, "io"),
	},
}

Mv.Hurt = {
	dur = 0.36,
	keys = { K(0, {}), K(0.08, { S = { 14, 0, 0 }, C = { 12, 8, 0 }, N = { 14, 0, 0 }, rUA = { -10, 0, 30 }, lUA = { -10, 0, -30 }, J = { -16, 0, 0 } },
		{ 0, -0.02, 0.03, 0 }, "out"), K(0.36, {}, nil, "io") },
}
Mv.Stagger = {
	dur = 0.85,
	keys = { K(0, {}), K(0.12, { S = { 24, 0, 6 }, C = { 20, 12, 0 }, N = { 20, 0, 0 }, rUA = { -30, 0, 50 }, lUA = { -30, 0, -50 },
		rUL = { -20, 0, 8 }, lUL = { 30, 0, -8 }, lLL = { -40, 0, 0 }, J = { -24, 0, 0 } }, { 0, -0.04, 0.08, 0 }, "out"),
		K(0.5, { S = { 10, 0, 0 }, C = { 8, 0, 0 }, rUA = { -10, 0, 30 }, lUA = { -10, 0, -30 }, rUL = { 20, 0, 8 }, rLL = { -30, 0, 0 } }, { 0, -0.06, 0.06, 0 }),
		K(0.85, {}, nil, "io") },
}
Mv.Death = {
	dur = 1.4,
	keys = { K(0, {}), K(0.3, { S = { 20, 0, 0 }, C = { 20, 0, 0 }, N = { 30, 0, 0 }, rUA = { -20, 0, 40 }, lUA = { -20, 0, -40 },
		rUL = { 30, 0, 8 }, rLL = { -60, 0, 0 }, lUL = { 30, 0, -8 }, lLL = { -60, 0, 0 }, J = { -30, 0, 0 } }, { 0, -0.12, 0.04, 0 }, "out"),
		K(0.9, { S = { -40, 0, 0 }, C = { -30, 0, 0 }, N = { -20, 0, 0 }, rUA = { 30, 0, 50 }, lUA = { 20, 0, -50 },
			rUL = { 90, 0, 10 }, rLL = { -130, 0, 0 }, lUL = { 90, 0, -10 }, lLL = { -130, 0, 0 }, J = { -36, 0, 0 } }, { 0, -0.34, -0.05, 0 }, "in"),
		K(1.4, { S = { -46, 0, 0 }, C = { -36, 0, 0 }, N = { -26, 0, 0 }, rUA = { 40, 0, 60 }, lUA = { 30, 0, -60 },
			rUL = { 95, 0, 10 }, rLL = { -135, 0, 0 }, lUL = { 95, 0, -10 }, lLL = { -135, 0, 0 }, J = { -36, 0, 0 } }, { 0, -0.38, -0.05, 0 }, "io") },
}
Mv.Roar = {
	dur = 1.3,
	keys = { K(0, {}), K(0.3, { S = { -16, 0, 0 }, C = { -14, 0, 0 }, N = { 10, 0, 0 }, rUA = { 20, 0, 30 }, lUA = { 20, 0, -30 }, rLA = { 80, 0, 0 },
		lLA = { 80, 0, 0 }, rUL = { 20, 0, 8 }, lUL = { 20, 0, -8 }, rLL = { -30, 0, 0 }, lLL = { -30, 0, 0 } }, { 0, -0.06, 0, 0 }, "io"),
		K(0.55, { S = { 14, 0, 0 }, C = { 18, 0, 0 }, N = { -24, 0, 0 }, Hd = { -10, 0, 0 }, rUA = { 30, 0, 70 }, lUA = { 30, 0, -70 }, rLA = { 30, 0, 0 },
			lLA = { 30, 0, 0 }, rUL = { 10, 0, 14 }, lUL = { 10, 0, -14 }, J = { -40, 0, 0 } }, { 0, 0, 0, 0 }, "out"),
		K(1.0, { S = { 12, 0, 0 }, C = { 16, 0, 0 }, N = { -20, 0, 0 }, Hd = { -8, 6, 0 }, rUA = { 30, 0, 72 }, lUA = { 30, 0, -72 },
			rUL = { 10, 0, 14 }, lUL = { 10, 0, -14 }, J = { -38, 0, 0 } }),
		K(1.3, {}, nil, "io") },
}
Mv.Jump = {
	dur = 0.9, jump = { 0.22, 0.78, 0.45 },
	keys = { K(0, {}), K(0.2, { S = { -16, 0, 0 }, rUL = { 40, 0, 8 }, rLL = { -70, 0, 0 }, lUL = { 40, 0, -8 }, lLL = { -70, 0, 0 }, rUA = { -20, 0, 20 }, lUA = { -20, 0, -20 } }, { 0, -0.12, 0, 0 }, "io"),
		K(0.4, { S = { 6, 0, 0 }, rUL = { 50, 0, 8 }, rLL = { -80, 0, 0 }, lUL = { 10, 0, -8 }, lLL = { -40, 0, 0 }, rUA = { 40, 0, 50 }, lUA = { 40, 0, -50 } }, nil, "out"),
		K(0.78, { S = { -6, 0, 0 }, rUL = { 30, 0, 8 }, rLL = { -40, 0, 0 }, lUL = { 30, 0, -8 }, lLL = { -40, 0, 0 }, rUA = { 10, 0, 30 }, lUA = { 10, 0, -30 } }),
		K(0.9, { S = { -14, 0, 0 }, rUL = { 40, 0, 8 }, rLL = { -70, 0, 0 }, lUL = { 40, 0, -8 }, lLL = { -70, 0, 0 } }, { 0, -0.1, 0, 0 }, "in") },
}

-- ===================== MOVIMENTO AEREO / ATAQUES COM SALTO =====================
-- Salto com corte horizontal no ponto mais alto (pega o jogador que pulou; tambem abre combos)
Mv.JumpSlash = {
	dur = 1.15, hits = { { 0.55, 0.68 } }, reach = 1.1, arc = 180, dmg = 1.3, weapon = "R", trail = { 0.48, 0.72 },
	lunge = { 0.2, 0.62, 0.7 }, jump = { 0.18, 0.95, 0.7 },
	keys = {
		K(0, {}),
		K(0.16, { S = { -20, 0, 0 }, C = { -14, 0, 0 }, rUA = { -30, 0, 30 }, lUA = { -30, 0, -30 }, rUL = { 50, 0, 6 }, rLL = { -90, 0, 0 },
			lUL = { 50, 0, -6 }, lLL = { -90, 0, 0 }, rF = { 25, 0, 0 }, lF = { 25, 0, 0 } }, { 0, -0.18, 0, 0 }, "io"),
		K(0.45, { C = { -6, -40, 0 }, S = { -4, -14, 0 }, rUA = { 10, -55, 82 }, rLA = { 40, 0, 0 }, rH = { 0, 0, -20 }, lUA = { 25, 0, -30 },
			lLA = { 50, 0, 0 }, rUL = { 60, 0, 6 }, rLL = { -100, 0, 0 }, lUL = { 40, 0, -6 }, lLL = { -80, 0, 0 }, J = { -8, 0, 0 } }, { 0, 0, 0, -12 }, "out"),
		K(0.62, { C = { -10, 34, 0 }, S = { -6, 15, 0 }, rUA = { 15, 92, 80 }, rLA = { 8, 0, 0 }, rH = { 0, 0, 10 }, lUA = { -10, 0, -40 },
			lLA = { 30, 0, 0 }, rUL = { 40, 0, 6 }, rLL = { -70, 0, 0 }, lUL = { 20, 0, -6 }, lLL = { -50, 0, 0 }, J = { -16, 0, 0 } }, { 0, 0, -0.02, 16 }, "out"),
		K(0.95, { S = { -16, 10, 0 }, C = { -10, 12, 0 }, rUA = { 30, 40, 50 }, lUA = { 10, 0, -30 }, rUL = { 45, 0, 8 }, rLL = { -70, 0, 0 },
			lUL = { 45, 0, -8 }, lLL = { -70, 0, 0 } }, { 0, -0.14, 0, 10 }, "in"),
		K(1.15, {}, nil, "io"),
	},
}

-- Ceifada reversa (foice/lamina com gancho): da esquerda para a direita, baixa e larga, ponta na frente
Mv.ReapBack = {
	dur = 1.05, hits = { { 0.4, 0.56 } }, reach = 1.3, arc = 200, dmg = 1.2, weapon = "R", trail = { 0.34, 0.6 },
	lunge = { 0.38, 0.54, 0.2 },
	keys = {
		K(0, { C = { -10, 30, 0 }, rUA = { 42, 98, 78 }, rLA = { 15, 0, 0 } }),
		K(0.34, { C = { -8, 46, 0 }, S = { -6, 16, 0 }, rUA = { 35, 105, 72 }, rLA = { 35, 0, 0 }, rH = { 0, 0, 25 }, lUA = { 60, 40, -10 },
			lLA = { 40, 0, 0 }, lUL = { 30, 0, -10 }, lLL = { -40, 0, 0 }, rUL = { 10, 0, 8 }, J = { -10, 0, 0 } }, { 0, -0.07, 0, 22 }, "io"),
		K(0.54, { C = { -16, -40, 0 }, S = { -14, -18, 0 }, rUA = { 5, 70, 85 }, rLA = { 6, 0, 0 }, rH = { 0, 0, -15 }, lUA = { 70, -40, 10 },
			lLA = { 20, 0, 0 }, rUL = { 40, 0, 10 }, rLL = { -55, 0, 0 }, lUL = { -14, 0, -10 }, lLL = { -16, 0, 0 }, J = { -22, 0, 0 } },
			{ 0, -0.15, -0.03, -24 }, "out"),
		K(0.8, { C = { -10, -30, 0 }, S = { -8, -12, 0 }, rUA = { 10, 60, 82 }, lUA = { 60, -30, 10 }, rUL = { 26, 0, 10 }, rLL = { -36, 0, 0 } },
			{ 0, -0.09, -0.02, -14 }),
		K(1.05, {}, nil, "io"),
	},
}

-- Mergulho em voo: o corpo inclina, a arma desce com tudo e o inimigo pousa no impacto
Mv.DiveStrike = {
	dur = 1.0, hits = { { 0.5, 0.64 } }, reach = 1.2, arc = 120, dmg = 1.5, heavy = true, weapon = "R", trail = { 0.42, 0.7 },
	lunge = { 0.08, 0.6, 1.6 },
	keys = {
		K(0, {}),
		K(0.3, { S = { -30, 0, 0 }, C = { -20, 0, 0 }, N = { 22, 0, 0 }, rUA = { 152, 0, 18 }, rLA = { 60, 0, 0 }, lUA = { 140, 0, -10 },
			lLA = { 60, 0, 0 }, rUL = { -30, 0, 6 }, lUL = { -20, 0, -6 }, rLL = { -40, 0, 0 }, lLL = { -30, 0, 0 }, J = { -20, 0, 0 } }, nil, "io"),
		K(0.56, { S = { -26, 0, 0 }, C = { -24, 6, 0 }, N = { 14, 0, 0 }, rUA = { 62, 10, 10 }, rLA = { 4, 0, 0 }, lUA = { 58, -8, 18 },
			lLA = { 10, 0, 0 }, rUL = { -10, 0, 6 }, lUL = { 52, 0, -6 }, lLL = { -60, 0, 0 }, rLL = { -20, 0, 0 }, J = { -24, 0, 0 } },
			{ 0, -0.12, -0.08, 0 }, "out"),
		K(0.8, { S = { -18, 0, 0 }, C = { -14, 0, 0 }, rUA = { 50, 0, 10 }, lUA = { 46, 0, 14 }, lUL = { 46, 0, -6 }, lLL = { -54, 0, 0 },
			rLL = { -16, 0, 0 } }, { 0, -0.1, -0.08, 0 }),
		K(1.0, {}, nil, "io"),
	},
}

-- Decolagem (agacha e impulsiona com as asas) e pouso (amortece)
Mv.TakeOff = {
	dur = 0.6,
	keys = {
		K(0, {}),
		K(0.22, { S = { -22, 0, 0 }, C = { -14, 0, 0 }, rUA = { -20, 0, 40 }, lUA = { -20, 0, -40 }, rUL = { 55, 0, 6 }, rLL = { -95, 0, 0 },
			lUL = { 55, 0, -6 }, lLL = { -95, 0, 0 }, rF = { 30, 0, 0 }, lF = { 30, 0, 0 } }, { 0, -0.16, 0, 0 }, "io"),
		K(0.42, { S = { 8, 0, 0 }, C = { 10, 0, 0 }, N = { -10, 0, 0 }, rUA = { 20, 0, 60 }, lUA = { 20, 0, -60 }, rUL = { -6, 0, 4 },
			lUL = { -10, 0, -4 }, rF = { -30, 0, 0 }, lF = { -30, 0, 0 } }, { 0, 0.04, 0, 0 }, "out"),
		K(0.6, {}, nil, "io"),
	},
}
Mv.Land = {
	dur = 0.45,
	keys = {
		K(0, { rUL = { 20, 0, 6 }, lUL = { 20, 0, -6 }, rF = { -20, 0, 0 }, lF = { -20, 0, 0 } }),
		K(0.12, { S = { -18, 0, 0 }, C = { -10, 0, 0 }, rUA = { 10, 0, 40 }, lUA = { 10, 0, -40 }, rUL = { 50, 0, 8 }, rLL = { -85, 0, 0 },
			lUL = { 50, 0, -8 }, lLL = { -85, 0, 0 }, rF = { 30, 0, 0 }, lF = { 30, 0, 0 } }, { 0, -0.14, 0, 0 }, "out"),
		K(0.45, {}, nil, "io"),
	},
}

-- Salto evasivo para tras (mini boss / boss): sai do alcance e cai em guarda
Mv.DashJumpB = {
	dur = 0.62, jump = { 0.06, 0.56, 0.42 },
	keys = {
		K(0, {}),
		K(0.14, { S = { 14, 0, 0 }, C = { 12, 0, 0 }, N = { -8, 0, 0 }, rUA = { 30, 0, 40 }, lUA = { 30, 0, -40 }, rUL = { 60, 0, 8 },
			rLL = { -100, 0, 0 }, lUL = { 60, 0, -8 }, lLL = { -100, 0, 0 } }, { 0, 0, 0.02, 0 }, "out"),
		K(0.46, { S = { -6, 0, 0 }, rUA = { 20, 0, 30 }, lUA = { 20, 0, -30 }, rUL = { 40, 0, 8 }, rLL = { -60, 0, 0 }, lUL = { 30, 0, -8 },
			lLL = { -50, 0, 0 } }),
		K(0.62, { S = { -14, 0, 0 }, rUL = { 40, 0, 8 }, rLL = { -66, 0, 0 }, lUL = { 40, 0, -8 }, lLL = { -66, 0, 0 } }, { 0, -0.1, 0, 0 }, "in"),
	},
}

-- Giro no sentido oposto (foice: a ponta da lamina lidera o giro, nunca as costas da lamina)
do
	local keys = {}
	for _, k in ipairs(Mv.Spin.keys) do
		local p = {}
		for n, v in pairs(k.p) do
			p[n] = { v[1], -v[2], v[3] }
		end
		local r = k.root
		table.insert(keys, { t = k.t, e = k.e, p = p, root = if r then { r[1], r[2], r[3], -(r[4] or 0) } else nil })
	end
	local c = table.clone(Mv.Spin)
	c.keys = keys
	Mv.SpinRev = c
end

-- ===================== GOLPES DAS EVOLUCOES DO JOGADOR =====================
-- Sakura 1: saque de bainha — a lamina sai baixa do quadril esquerdo e corta na horizontal num so tempo
Mv.SakuraDraw = {
	dur = 0.72, hits = { { 0.22, 0.32 } }, reach = 1.05, arc = 150, dmg = 1.0, weapon = "R", trail = { 0.18, 0.36 },
	lunge = { 0.16, 0.3, 0.35 },
	keys = {
		K(0, {}),
		K(0.16, { C = { -4, 40, 0 }, S = { -6, 18, 0 }, rUA = { 30, 70, 20 }, rLA = { 70, 0, 0 }, rH = { 0, 0, 30 }, lUA = { 30, 30, -20 },
			lLA = { 70, 0, 0 }, rUL = { 30, 0, 8 }, rLL = { -50, 0, 0 }, lUL = { -10, 0, -8 }, lLL = { -30, 0, 0 } }, { 0, -0.08, 0, 22 }, "io"),
		K(0.3, { C = { -8, -46, 0 }, S = { -6, -20, 0 }, rUA = { 12, -70, 86 }, rLA = { 4, 0, 0 }, rH = { 0, 0, -18 }, lUA = { -20, 0, -50 },
			lLA = { 20, 0, 0 }, rUL = { 48, 0, 8 }, rLL = { -56, 0, 0 }, lUL = { -26, 0, -8 }, lLL = { -12, 0, 0 } }, { 0, -0.1, -0.03, -26 }, "out"),
		K(0.5, { C = { -6, -40, 0 }, S = { -4, -16, 0 }, rUA = { 20, -60, 80 }, lUA = { -16, 0, -44 }, rUL = { 40, 0, 8 }, rLL = { -48, 0, 0 } },
			{ 0, -0.08, -0.03, -22 }),
		K(0.72, {}, nil, "io"),
	},
}

-- Sakura 2: valsa de petalas — dois giros encadeados com a lamina aberta, finalizando em corte ascendente
Mv.PetalWaltz = {
	dur = 1.2, hits = { { 0.3, 0.44 }, { 0.62, 0.78 } }, reach = 1.1, arc = 360, dmg = 0.85, weapon = "R", trail = { 0.24, 0.86 },
	lunge = { 0.2, 0.8, 0.4 },
	keys = {
		K(0, {}),
		K(0.22, { C = { -6, -40, 0 }, S = { 0, -20, 0 }, rUA = { 0, -40, 84 }, rLA = { 10, 0, 0 }, lUA = { 0, 0, -70 },
			rUL = { 20, 0, 10 }, rLL = { -30, 0, 0 }, lUL = { 20, 0, -10 }, lLL = { -30, 0, 0 } }, { 0, -0.06, 0, 30 }, "io"),
		K(0.44, { C = { -8, 10, 0 }, rUA = { 0, 0, 88 }, lUA = { 0, 0, -72 }, rUL = { 10, 0, 14 }, lUL = { 10, 0, -14 } }, { 0, 0.02, 0, -150 }, "lin"),
		K(0.62, { C = { -6, -30, 0 }, rUA = { 10, -30, 86 }, lUA = { 0, 0, -70 }, rUL = { 30, 0, 10 }, rLL = { -40, 0, 0 } }, { 0, -0.04, 0, -330 }, "lin"),
		K(0.82, { S = { 8, -10, 0 }, C = { 10, -20, 0 }, N = { -10, 0, 0 }, rUA = { 130, -20, 30 }, rLA = { 10, 0, 0 }, lUA = { 0, 0, -50 },
			rUL = { 0, 0, 6 }, lUL = { -6, 0, -6 } }, { 0, 0.06, 0, -360 }, "out"),
		K(1.2, {}, { 0, 0, 0, -360 }, "io"),
	},
}

-- Garras: rasgo duplo (as duas garras cruzam de cima para baixo em X)
Mv.ClawRake = {
	dur = 0.78, hits = { { 0.28, 0.4 } }, reach = 0.95, arc = 140, dmg = 1.1, weapon = "C", trail = { 0.22, 0.44 },
	lunge = { 0.18, 0.36, 0.5 },
	keys = {
		K(0, {}),
		K(0.22, { S = { 8, 0, 0 }, C = { 10, 0, 0 }, rUA = { 165, 30, 30 }, rLA = { 40, 0, 0 }, lUA = { 165, -30, -30 }, lLA = { 40, 0, 0 },
			rUL = { 20, 0, 8 }, rLL = { -40, 0, 0 }, J = { -24, 0, 0 } }, { 0, 0.02, 0, 0 }, "io"),
		K(0.38, { S = { -22, 0, 0 }, C = { -20, 0, 0 }, N = { 14, 0, 0 }, rUA = { 45, -40, 20 }, rLA = { 6, 0, 0 }, lUA = { 45, 40, -20 },
			lLA = { 6, 0, 0 }, rUL = { 46, 0, 8 }, rLL = { -60, 0, 0 }, lUL = { -16, 0, -8 }, J = { -34, 0, 0 } }, { 0, -0.12, -0.05, 0 }, "out"),
		K(0.78, {}, nil, "io"),
	},
}

-- Garras: tempestade — tres rasgos alternados girando o tronco (finalizador)
Mv.ClawStorm = {
	dur = 1.15, hits = { { 0.2, 0.3 }, { 0.46, 0.56 }, { 0.74, 0.86 } }, reach = 1.0, arc = 200, dmg = 0.7, weapon = "C", trail = { 0.14, 0.9 },
	lunge = { 0.1, 0.86, 0.6 },
	keys = {
		K(0, {}),
		K(0.16, { C = { 6, -34, 0 }, rUA = { 160, -10, 50 }, rLA = { 40, 0, 0 }, lUA = { 30, 0, -40 }, lUL = { 20, 0, -6 }, lLL = { -30, 0, 0 } }, { 0, -0.03, 0, -16 }, "io"),
		K(0.3, { C = { -20, 32, 0 }, rUA = { 55, 45, 42 }, rLA = { 10, 0, 0 }, lUA = { 150, 10, -50 }, lLA = { 40, 0, 0 }, rUL = { 30, 0, 6 }, rLL = { -30, 0, 0 } }, { 0, -0.08, 0, 18 }, "out"),
		K(0.56, { C = { -20, -32, 0 }, lUA = { 55, -45, -42 }, lLA = { 10, 0, 0 }, rUA = { 160, -10, 50 }, rLA = { 40, 0, 0 }, lUL = { 30, 0, -6 }, lLL = { -30, 0, 0 } }, { 0, -0.08, 0, -18 }, "out"),
		K(0.7, { S = { 8, 0, 0 }, C = { 10, 0, 0 }, rUA = { 165, 30, 30 }, lUA = { 165, -30, -30 }, rLA = { 40, 0, 0 }, lLA = { 40, 0, 0 }, J = { -26, 0, 0 } }, { 0, 0.02, 0, 0 }, "io"),
		K(0.86, { S = { -24, 0, 0 }, C = { -22, 0, 0 }, rUA = { 45, -40, 20 }, lUA = { 45, 40, -20 }, rUL = { 50, 0, 8 }, rLL = { -66, 0, 0 }, J = { -36, 0, 0 } }, { 0, -0.14, -0.06, 0 }, "out"),
		K(1.15, {}, nil, "io"),
	},
}

-- Inferno 1: chicote da cauda — gira o corpo de costas e a cauda varre em volta
Mv.TailWhip = {
	dur = 1.0, hits = { { 0.38, 0.56 } }, reach = 1.25, arc = 300, dmg = 1.15, heavy = true, weapon = "R",
	keys = {
		K(0, {}),
		K(0.26, { C = { -6, 40, 0 }, S = { -4, 20, 0 }, rUA = { 20, 20, 50 }, lUA = { 20, 0, -50 }, rUL = { 26, 0, 10 }, rLL = { -40, 0, 0 },
			lUL = { 10, 0, -10 }, Tail1 = { 10, 40, 0 }, Tail2 = { 6, 30, 0 }, Tail3 = { 4, 24, 0 } }, { 0, -0.06, 0, 40 }, "io"),
		K(0.48, { C = { -10, -20, 0 }, S = { -6, -10, 0 }, rUA = { 10, -20, 70 }, lUA = { 10, 0, -70 }, rUL = { 20, 0, 14 }, lUL = { 20, 0, -14 },
			Tail1 = { 4, -50, 0 }, Tail2 = { 0, -40, 0 }, Tail3 = { 0, -36, 0 }, Tail4 = { 0, -30, 0 } }, { 0, -0.08, 0, -150 }, "lin"),
		K(0.7, { C = { -6, -30, 0 }, rUA = { 30, -10, 50 }, lUA = { 20, 0, -40 }, Tail1 = { 0, -20, 0 }, Tail2 = { 0, -30, 0 }, Tail3 = { 0, -40, 0 } }, { 0, -0.04, 0, -300 }, "out"),
		K(1.0, {}, { 0, 0, 0, -360 }, "io"),
	},
}

-- Inferno 2: giro com as duas laminas abertas
Mv.SpinB = {
	dur = 1.1, hits = { { 0.36, 0.56 }, { 0.56, 0.78 } }, reach = 1.05, arc = 360, dmg = 0.8, weapon = "B", trail = { 0.3, 0.82 },
	keys = {
		K(0, {}),
		K(0.3, { C = { -6, -30, 0 }, rUA = { 0, -30, 84 }, lUA = { 0, 30, -84 }, rUL = { 20, 0, 10 }, rLL = { -30, 0, 0 }, lUL = { 20, 0, -10 }, lLL = { -30, 0, 0 } }, { 0, -0.08, 0, 30 }, "io"),
		K(0.56, { C = { -8, 10, 0 }, rUA = { 0, 0, 88 }, lUA = { 0, 0, -88 }, rUL = { 10, 0, 14 }, lUL = { 10, 0, -14 } }, { 0, -0.04, 0, -170 }, "lin"),
		K(0.8, { C = { -8, 30, 0 }, rUA = { 0, 30, 86 }, lUA = { 0, -30, -86 }, rUL = { 20, 0, 10 }, lUL = { 20, 0, -10 } }, { 0, -0.08, 0, -330 }, "out"),
		K(1.1, {}, { 0, 0, 0, -360 }, "io"),
	},
}

-- Ceu 1: varredura de lanca — a haste gira na horizontal, ponta liderando, em arco largo e baixo
Mv.SpearSweep = {
	dur = 0.95, hits = { { 0.36, 0.5 } }, reach = 1.5, arc = 200, dmg = 1.05, weapon = "R", trail = { 0.3, 0.56 },
	lunge = { 0.3, 0.46, 0.2 },
	keys = {
		K(0, {}),
		K(0.3, { C = { -4, 50, 0 }, S = { -8, 22, 0 }, rUA = { 60, 90, 40 }, rLA = { 20, 0, 0 }, lUA = { 60, 60, -10 }, lLA = { 40, 0, 0 },
			rUL = { 30, 0, 10 }, rLL = { -50, 0, 0 }, lUL = { -10, 0, -10 } }, { 0, -0.1, 0, 30 }, "io"),
		K(0.48, { C = { -10, -50, 0 }, S = { -12, -24, 0 }, rUA = { 50, -40, 70 }, rLA = { 0, 0, 0 }, lUA = { 70, -70, 10 }, lLA = { 20, 0, 0 },
			rUL = { 50, 0, 10 }, rLL = { -70, 0, 0 }, lUL = { -20, 0, -10 }, lLL = { -16, 0, 0 } }, { 0, -0.16, -0.03, -34 }, "out"),
		K(0.95, {}, nil, "io"),
	},
}

-- Ceu 1: salto de vara — finca a lanca, salta e mergulha com estocada
Mv.SpearVault = {
	dur = 1.15, hits = { { 0.66, 0.8 } }, reach = 1.4, arc = 60, dmg = 1.5, heavy = true, weapon = "R", trail = { 0.56, 0.84 },
	lunge = { 0.2, 0.72, 1.0 }, jump = { 0.2, 0.78, 0.55 },
	keys = {
		K(0, {}),
		K(0.2, { S = { -20, 0, 0 }, C = { -10, 0, 0 }, rUA = { 40, 0, 20 }, rLA = { 60, 0, 0 }, lUA = { 40, 0, -20 }, lLA = { 60, 0, 0 },
			rUL = { 50, 0, 6 }, rLL = { -90, 0, 0 }, lUL = { 50, 0, -6 }, lLL = { -90, 0, 0 } }, { 0, -0.18, 0, 0 }, "io"),
		K(0.46, { S = { 16, 0, 0 }, C = { 14, 0, 0 }, N = { -14, 0, 0 }, rUA = { 170, 0, 10 }, rLA = { 20, 0, 0 }, lUA = { 160, 0, -10 },
			rUL = { 60, 0, 6 }, rLL = { -100, 0, 0 }, lUL = { 30, 0, -6 }, lLL = { -60, 0, 0 } }, nil, "out"),
		K(0.72, { S = { -30, 0, 0 }, C = { -20, 0, 0 }, N = { 20, 0, 0 }, rUA = { 95, 0, 6 }, rLA = { 0, 0, 0 }, rH = { -50, 0, 0 }, lUA = { 80, 0, -6 },
			rUL = { 40, 0, 8 }, rLL = { -60, 0, 0 }, lUL = { -10, 0, -8 } }, { 0, -0.08, -0.06, 0 }, "in"),
		K(0.9, { S = { -24, 0, 0 }, C = { -16, 0, 0 }, rUA = { 85, 0, 6 }, lUA = { 70, 0, -6 }, rUL = { 50, 0, 8 }, rLL = { -80, 0, 0 } }, { 0, -0.16, -0.06, 0 }),
		K(1.15, {}, nil, "io"),
	},
}

-- Ceu 2: arco do julgamento — eleva a espada com as duas maos, gira no ar e desce num corte que abre o chao
Mv.JudgmentArc = {
	dur = 1.4, hits = { { 0.86, 1.02 } }, reach = 1.35, arc = 140, dmg = 1.9, heavy = true, weapon = "R", trail = { 0.7, 1.06 },
	lunge = { 0.3, 0.88, 0.6 }, jump = { 0.3, 0.9, 0.5 },
	keys = {
		K(0, {}),
		K(0.28, { S = { -16, 0, 0 }, C = { -10, 0, 0 }, rUA = { 30, 0, 30 }, lUA = { 30, 0, -30 }, rUL = { 46, 0, 6 }, rLL = { -86, 0, 0 },
			lUL = { 46, 0, -6 }, lLL = { -86, 0, 0 } }, { 0, -0.16, 0, 0 }, "io"),
		K(0.58, { S = { 18, 0, 0 }, C = { 16, -10, 0 }, N = { -16, 0, 0 }, rUA = { 170, 0, 16 }, rLA = { 40, 0, 0 }, lUA = { 165, 0, -12 },
			lLA = { 40, 0, 0 }, rUL = { 40, 0, 6 }, rLL = { -70, 0, 0 }, lUL = { 10, 0, -6 }, lLL = { -30, 0, 0 } }, { 0, 0, 0, -180 }, "out"),
		K(0.8, { S = { 20, 0, 0 }, C = { 18, -6, 0 }, rUA = { 175, 0, 14 }, rLA = { 50, 0, 0 }, lUA = { 170, 0, -10 }, lLA = { 50, 0, 0 } }, { 0, 0, 0, -360 }, "lin"),
		K(0.98, { S = { -30, 0, 0 }, C = { -26, 6, 0 }, N = { 18, 0, 0 }, rUA = { 58, 10, 10 }, rLA = { 2, 0, 0 }, lUA = { 54, -8, 18 },
			rUL = { 60, 0, 10 }, rLL = { -100, 0, 0 }, lUL = { -10, 0, -10 }, lLL = { -60, 0, 0 } }, { 0, -0.24, -0.08, -360 }, "in"),
		K(1.15, { S = { -24, 0, 0 }, C = { -20, 0, 0 }, rUA = { 48, 0, 10 }, lUA = { 44, 0, 14 }, rUL = { 55, 0, 10 }, rLL = { -95, 0, 0 } }, { 0, -0.22, -0.08, -360 }),
		K(1.4, {}, { 0, 0, 0, -360 }, "io"),
	},
}

-- ===================== EVOLUCOES v2: ESGRIMA PROPRIA DE CADA FORMA =====================
-- Corpo inteiro em todos os golpes (pernas pisam, quadril/tronco torcem, o braco livre equilibra);
-- nenhum golpe da forma classica; giros com a lamina inclinada e cotovelo dobrado (nada de pose em T).
local function mix(...: { [string]: Vec }): { [string]: Vec }
	local o = {}
	for _, t in ipairs({ ... }) do
		for k, v in pairs(t) do
			o[k] = v
		end
	end
	return o
end
local TUCK = { rUL = { 60, 0, 6 }, rLL = { -95, 0, 0 }, lUL = { 45, 0, -6 }, lLL = { -80, 0, 0 }, rF = { 10, 0, 0 }, lF = { 10, 0, 0 } }
local FENCE_L = { lUA = { 110, -20, -70 }, lLA = { 80, 0, 0 } } -- braco livre do esgrimista: erguido atras, elegante

---------------------------------------------------------------- TT1 Florescer (espada de madeira, leve e fluida)
Mv.T1_RisingPetal = {
	dur = 0.8, hits = { { 0.3, 0.42 } }, reach = 1.05, arc = 120, dmg = 1.05, weapon = "R", trail = { 0.24, 0.46 },
	lunge = { 0.22, 0.38, 0.3 }, fx = "rise",
	keys = {
		K(0, {}),
		K(0.22, { C = { 4, -30, 0 }, S = { 2, -12, 0 }, rUA = { -25, -20, 30 }, rLA = { 25, 0, 0 }, rH = { 0, 0, 20 }, lUA = { 30, 20, -20 }, lLA = { 60, 0, 0 },
			rUL = { 12, 0, 5 }, rLL = { -34, 0, 0 }, lUL = { 30, 0, -5 }, lLL = { -40, 0, 0 } }, { 0, -0.07, 0, -18 }, "io"),
		K(0.4, { C = { 14, 30, 0 }, S = { 8, 14, 0 }, N = { -8, 0, 0 }, rUA = { 135, -25, 35 }, rLA = { 12, 0, 0 }, rH = { 0, 0, -15 }, lUA = { -15, 0, -50 },
			lLA = { 25, 0, 0 }, rUL = { 36, 0, 4 }, rLL = { -28, 0, 0 }, lUL = { -18, 0, -4 }, lLL = { -10, 0, 0 }, lF = { 16, 0, 0 } }, { 0, 0.02, -0.04, 16 }, "out"),
		K(0.58, { C = { 10, 36, 0 }, S = { 6, 12, 0 }, rUA = { 140, -30, 40 }, rLA = { 20, 0, 0 }, lUA = { -10, 0, -45 }, lLA = { 25, 0, 0 },
			rUL = { 30, 0, 4 }, rLL = { -24, 0, 0 }, lUL = { -14, 0, -4 } }, { 0, 0, -0.04, 18 }),
		K(0.8, {}, nil, "io"),
	},
}
Mv.T1_TwinFlow = {
	dur = 1.0, hits = { { 0.24, 0.34 }, { 0.52, 0.62 } }, reach = 1.0, arc = 140, dmg = 0.7, weapon = "R", trail = { 0.18, 0.66 },
	lunge = { 0.18, 0.6, 0.35 },
	keys = {
		K(0, {}),
		K(0.16, { C = { -4, -34, 0 }, S = { -2, -12, 0 }, rUA = { 150, -30, 50 }, rLA = { 70, 0, 0 }, lUA = { 35, 30, -10 }, lLA = { 95, 0, 0 },
			rUL = { 14, 0, 5 }, rLL = { -22, 0, 0 }, lUL = { -8, 0, -5 } }, { 0, -0.03, 0, -14 }, "io"),
		K(0.32, { C = { -14, 28, 0 }, S = { -8, 12, 0 }, rUA = { 45, 60, 40 }, rLA = { 12, 0, 0 }, rH = { 0, 0, 20 }, lUA = { -10, 0, -45 }, lLA = { 20, 0, 0 },
			rUL = { 34, 0, 4 }, rLL = { -32, 0, 0 }, lUL = { -20, 0, -4 }, lLL = { -12, 0, 0 } }, { 0, -0.06, -0.03, 14 }, "out"),
		K(0.44, { C = { -8, 44, 0 }, S = { -4, 16, 0 }, rUA = { 35, 105, 72 }, rLA = { 35, 0, 0 }, rH = { 0, 0, 25 }, lUA = { 20, 0, -30 }, lLA = { 40, 0, 0 },
			rUL = { 24, 0, 4 }, rLL = { -26, 0, 0 }, lUL = { -10, 0, -4 } }, { 0, -0.05, -0.03, 20 }, "io"),
		K(0.6, { C = { -8, -40, 0 }, S = { -4, -16, 0 }, rUA = { 5, 70, 85 }, rLA = { 6, 0, 0 }, rH = { 0, 0, -15 }, lUA = { 10, 0, -45 }, lLA = { 20, 0, 0 },
			rUL = { -10, 0, 8 }, lUL = { 32, 0, -6 }, lLL = { -30, 0, 0 } }, { 0, -0.06, -0.05, -18 }, "out"),
		K(0.78, { C = { -6, -44, 0 }, S = { -4, -16, 0 }, rUA = { 10, 60, 82 }, rLA = { 10, 0, 0 }, lUA = { 10, 0, -40 }, lUL = { 28, 0, -6 }, lLL = { -26, 0, 0 } },
			{ 0, -0.05, -0.05, -20 }),
		K(1.0, {}, nil, "io"),
	},
}
Mv.T1_TurnCut = {
	dur = 1.05, hits = { { 0.42, 0.62 } }, reach = 1.05, arc = 360, dmg = 0.95, weapon = "R", trail = { 0.34, 0.7 }, fx = "spin",
	keys = {
		K(0, {}),
		K(0.28, { C = { -8, -50, 0 }, S = { -4, -20, 0 }, rUA = { 20, -40, 60 }, rLA = { 50, 0, 0 }, rH = { 0, 0, -10 }, lUA = { 40, 10, -20 }, lLA = { 90, 0, 0 },
			rUL = { 24, 0, 8 }, rLL = { -40, 0, 0 }, lUL = { 10, 0, -8 }, lLL = { -30, 0, 0 } }, { 0, -0.08, 0, 40 }, "io"),
		K(0.5, { C = { -12, 10, 0 }, S = { -8, 0, 6 }, rUA = { 30, 10, 66 }, rLA = { 22, 0, 0 }, lUA = { 30, 20, -30 }, lLA = { 85, 0, 0 },
			rUL = { 30, 0, 10 }, rLL = { -40, 0, 0 }, lUL = { -10, 0, -10 }, lLL = { -20, 0, 0 } }, { 0, -0.1, 0, -150 }, "lin"),
		K(0.68, { C = { -10, 40, 0 }, S = { -6, 16, 0 }, rUA = { 20, 80, 68 }, rLA = { 10, 0, 0 }, lUA = { -10, 0, -50 }, lLA = { 30, 0, 0 },
			rUL = { 36, 0, 4 }, rLL = { -36, 0, 0 }, lUL = { -18, 0, -4 } }, { 0, -0.08, -0.03, -340 }, "out"),
		K(1.05, {}, { 0, 0, 0, -360 }, "io"),
	},
}
Mv.T1_Finale = {
	dur = 1.25, hits = { { 0.34, 0.44 }, { 0.7, 0.84 } }, reach = 1.3, arc = 70, dmg = 1.15, heavy = true, weapon = "R", trail = { 0.28, 0.9 },
	lunge = { 0.26, 0.42, 0.6 }, fx = "finisher",
	keys = {
		K(0, {}),
		K(0.24, { C = { 0, -34, 0 }, S = { 4, -12, 0 }, rUA = { -30, -10, 28 }, rLA = { 105, 0, 0 }, rH = { -20, 0, 0 }, lUA = { 60, 0, -30 }, lLA = { 20, 0, 0 },
			rUL = { -10, 0, 8 }, lUL = { 30, 0, -6 }, lLL = { -40, 0, 0 } }, { 0, -0.06, 0.04, -22 }, "io"),
		K(0.4, { C = { -16, 18, 0 }, S = { -10, 6, 0 }, rUA = { 92, 8, 6 }, rLA = { 0, 0, 0 }, rH = { -48, 0, 0 }, lUA = { -30, 0, -40 }, lLA = { 30, 0, 0 },
			rUL = { 52, 0, 6 }, rLL = { -50, 0, 0 }, lUL = { -30, 0, -6 }, lLL = { -12, 0, 0 } }, { 0, -0.12, -0.07, 12 }, "out"),
		K(0.6, { C = { -20, 10, 0 }, S = { -14, 4, 0 }, rUA = { 20, 20, 20 }, rLA = { 30, 0, 0 }, rH = { 0, 0, 20 }, lUA = { -20, 0, -50 }, lLA = { 20, 0, 0 },
			rUL = { 58, 0, 6 }, rLL = { -60, 0, 0 }, lUL = { -26, 0, -6 }, lLL = { -20, 0, 0 } }, { 0, -0.16, -0.07, 8 }, "io"),
		K(0.8, { S = { 10, -10, 0 }, C = { 14, -20, 0 }, N = { -10, 0, 0 }, rUA = { 150, -10, 25 }, rLA = { 10, 0, 0 }, lUA = { 0, 0, -60 }, lLA = { 20, 0, 0 },
			rUL = { 20, 0, 6 }, rLL = { -20, 0, 0 }, lUL = { -6, 0, -6 }, lF = { 20, 0, 0 } }, { 0, 0.04, -0.06, -10 }, "out"),
		K(1.0, { S = { 6, -8, 0 }, C = { 8, -14, 0 }, rUA = { 140, -10, 25 }, lUA = { 0, 0, -55 } }, { 0, 0.02, -0.06, -8 }),
		K(1.25, {}, nil, "io"),
	},
}
Mv.T1_AirArc = {
	dur = 0.9, hits = { { 0.36, 0.48 } }, reach = 1.1, arc = 180, dmg = 1.15, weapon = "R", trail = { 0.3, 0.52 },
	keys = {
		K(0, {}),
		K(0.26, mix(TUCK, { C = { -6, -40, 0 }, rUA = { 10, -55, 82 }, rLA = { 40, 0, 0 }, lUA = { 25, 0, -30 }, lLA = { 60, 0, 0 } }), { 0, 0, 0, -14 }, "io"),
		K(0.44, { C = { -10, 36, 0 }, S = { -6, 14, 0 }, rUA = { 15, 92, 80 }, rLA = { 8, 0, 0 }, lUA = { -10, 0, -50 }, lLA = { 20, 0, 0 },
			rUL = { 50, 0, 6 }, rLL = { -50, 0, 0 }, lUL = { 20, 0, -6 }, lLL = { -60, 0, 0 } }, { 0, 0, -0.02, 18 }, "out"),
		K(0.9, {}, nil, "io"),
	},
}
-- golpe aereo proprio: corte diagonal descendente com rotacao do tronco (substitui o mergulho classico)
Mv.T1_FallCut = {
	dur = 1.0, hits = { { 0.42, 0.56 } }, reach = 1.2, arc = 150, dmg = 1.4, heavy = true, weapon = "R", trail = { 0.32, 0.6 },
	lunge = { 0.1, 0.5, 0.6 }, fx = "fall",
	keys = {
		K(0, {}),
		K(0.26, { S = { 10, -20, 0 }, C = { 12, -40, 0 }, N = { -10, 0, 0 }, rUA = { 160, -30, 45 }, rLA = { 60, 0, 0 }, rH = { 0, 0, -15 }, lUA = { 60, 20, -30 },
			lLA = { 80, 0, 0 }, rUL = { 60, 0, 6 }, rLL = { -100, 0, 0 }, lUL = { 40, 0, -6 }, lLL = { -70, 0, 0 }, rF = { 20, 0, 0 }, lF = { 20, 0, 0 } },
			{ 0, 0.03, 0, -30 }, "io"),
		K(0.48, { S = { -28, 20, 0 }, C = { -24, 40, 0 }, N = { 16, 0, 0 }, rUA = { 40, 70, 40 }, rLA = { 8, 0, 0 }, rH = { 0, 0, 25 }, lUA = { -20, 0, -60 },
			lLA = { 20, 0, 0 }, rUL = { 55, 0, 10 }, rLL = { -90, 0, 0 }, lUL = { -10, 0, -10 }, lLL = { -50, 0, 0 } }, { 0, -0.16, -0.06, 30 }, "out"),
		K(0.7, { S = { -22, 16, 0 }, C = { -18, 30, 0 }, rUA = { 35, 60, 40 }, lUA = { -15, 0, -55 }, rUL = { 60, 0, 10 }, rLL = { -95, 0, 0 },
			lUL = { -6, 0, -10 }, lLL = { -55, 0, 0 } }, { 0, -0.2, -0.06, 26 }),
		K(1.0, {}, nil, "io"),
	},
}
Mv.T1_DashDraw = (function()
	local c = table.clone(Mv.SakuraDraw)
	c.lunge = { 0.04, 0.3, 1.4 }
	c.dmg = 1.2
	return c
end)()

---------------------------------------------------------------- TT2 Coroa de Petalas (esgrima elegante)
Mv.T2_Lunge = {
	dur = 0.85, hits = { { 0.32, 0.42 } }, reach = 1.45, arc = 35, dmg = 1.0, weapon = "R", trail = { 0.26, 0.44 },
	lunge = { 0.24, 0.4, 0.7 }, fx = "thrust",
	keys = {
		K(0, {}),
		K(0.2, mix(FENCE_L, { C = { 0, -55, 0 }, S = { 0, -25, 0 }, rUA = { 50, -10, 25 }, rLA = { 60, 0, 0 }, rH = { -10, 0, 0 },
			rUL = { 26, 0, 6 }, rLL = { -40, 0, 0 }, lUL = { -6, 0, -12 }, lLL = { -34, 0, 0 } }), { 0, -0.08, 0, -40 }, "io"),
		K(0.36, { C = { -8, -62, 0 }, S = { -6, -28, 0 }, rUA = { 94, -4, 4 }, rLA = { 0, 0, 0 }, rH = { -50, 0, 0 }, lUA = { -40, 0, -60 }, lLA = { 10, 0, 0 },
			rUL = { 72, 0, 4 }, rLL = { -62, 0, 0 }, rF = { 10, 0, 0 }, lUL = { -42, 0, -10 }, lLL = { -4, 0, 0 }, lF = { 30, 0, 0 } }, { 0, -0.16, -0.06, -46 }, "out"),
		K(0.6, { C = { -4, -55, 0 }, rUA = { 80, -6, 8 }, rLA = { 10, 0, 0 }, lUA = { 90, -20, -80 }, lLA = { 70, 0, 0 }, rUL = { 50, 0, 4 }, rLL = { -50, 0, 0 },
			lUL = { -20, 0, -10 } }, { 0, -0.1, -0.04, -42 }),
		K(0.85, {}, nil, "io"),
	},
}
Mv.T2_Riposte = {
	dur = 0.9, hits = { { 0.44, 0.54 } }, reach = 1.1, arc = 130, dmg = 1.05, weapon = "R", trail = { 0.36, 0.58 },
	keys = {
		K(0, {}),
		K(0.18, mix(FENCE_L, { C = { 0, 20, 0 }, rUA = { 100, 40, 20 }, rLA = { 60, 0, 0 }, rH = { 0, 0, 30 }, rUL = { 10, 0, 4 }, lUL = { 16, 0, -8 }, lLL = { -24, 0, 0 } }),
			{ 0, -0.04, 0.02, 10 }, "out"),
		K(0.36, mix(FENCE_L, { C = { -4, -36, 0 }, S = { -2, -14, 0 }, rUA = { 140, -40, 60 }, rLA = { 50, 0, 0 }, rUL = { 14, 0, 4 } }), { 0, -0.05, 0, -16 }, "io"),
		K(0.52, { C = { -14, 30, 0 }, S = { -8, 12, 0 }, rUA = { 45, 60, 40 }, rLA = { 10, 0, 0 }, rH = { 0, 0, 20 }, lUA = { 60, -30, -90 }, lLA = { 70, 0, 0 },
			rUL = { 40, 0, 4 }, rLL = { -36, 0, 0 }, lUL = { -22, 0, -4 }, lLL = { -10, 0, 0 } }, { 0, -0.08, -0.04, 16 }, "out"),
		K(0.9, {}, nil, "io"),
	},
}
Mv.T2_PetalCross = {
	dur = 0.95, hits = { { 0.3, 0.4 }, { 0.56, 0.66 } }, reach = 1.05, arc = 120, dmg = 0.75, weapon = "R", trail = { 0.24, 0.7 }, fx = "cross",
	keys = {
		K(0, {}),
		K(0.2, mix(FENCE_L, { C = { -4, -30, 0 }, rUA = { 155, -30, 50 }, rLA = { 60, 0, 0 }, rUL = { 14, 0, 4 }, lUL = { -6, 0, -4 } }), { 0, -0.02, 0, -12 }, "io"),
		K(0.36, { C = { -14, 26, 0 }, S = { -6, 10, 0 }, rUA = { 45, 60, 40 }, rLA = { 10, 0, 0 }, rH = { 0, 0, 20 }, lUA = { 70, -20, -80 }, lLA = { 70, 0, 0 },
			rUL = { 34, 0, 4 }, rLL = { -32, 0, 0 }, lUL = { -18, 0, -4 } }, { 0, -0.07, -0.03, 12 }, "out"),
		K(0.46, { C = { -6, 30, 0 }, rUA = { 150, 40, -10 }, rLA = { 60, 0, 0 }, rH = { 0, 0, 30 }, lUA = { 70, -20, -80 }, lLA = { 70, 0, 0 }, rUL = { 26, 0, 4 },
			rLL = { -26, 0, 0 } }, { 0, -0.04, -0.03, 14 }, "io"),
		K(0.62, { C = { -14, -28, 0 }, S = { -6, -10, 0 }, rUA = { 40, -50, 70 }, rLA = { 10, 0, 0 }, rH = { 0, 0, -20 }, lUA = { 70, -20, -80 }, lLA = { 70, 0, 0 },
			rUL = { -6, 0, 4 }, lUL = { 36, 0, -4 }, lLL = { -34, 0, 0 } }, { 0, -0.07, -0.05, -14 }, "out"),
		K(0.95, {}, nil, "io"),
	},
}
Mv.T2_Pirouette = {
	dur = 1.15, hits = { { 0.34, 0.5 }, { 0.62, 0.78 } }, reach = 1.05, arc = 360, dmg = 0.7, weapon = "R", trail = { 0.28, 0.84 },
	lunge = { 0.2, 0.8, 0.3 }, fx = "spin",
	keys = {
		K(0, {}),
		K(0.24, { C = { -6, -40, 0 }, S = { -2, -16, 0 }, rUA = { 40, -40, 55 }, rLA = { 30, 0, 0 }, rH = { 0, 0, -15 }, lUA = { 110, -20, -70 }, lLA = { 90, 0, 0 },
			rUL = { 20, 0, 4 }, rLL = { -30, 0, 0 }, lUL = { 40, 0, -6 }, lLL = { -70, 0, 0 } }, { 0, -0.06, 0, 30 }, "io"),
		K(0.46, { C = { -4, 0, 0 }, S = { 4, 0, 0 }, rUA = { 45, 0, 62 }, rLA = { 18, 0, 0 }, rH = { 0, 0, -25 }, lUA = { 130, 0, -40 }, lLA = { 70, 0, 0 },
			rUL = { 0, 0, 4 }, lUL = { 50, 0, -30 }, lLL = { -90, 0, 0 }, lF = { -20, 0, 0 } }, { 0, 0.02, 0, -160 }, "lin"),
		K(0.66, { C = { -4, 10, 0 }, rUA = { 45, 10, 62 }, rLA = { 18, 0, 0 }, lUA = { 130, 0, -40 }, lLA = { 70, 0, 0 }, lUL = { 50, 0, -30 }, lLL = { -90, 0, 0 } },
			{ 0, 0.02, 0, -330 }, "lin"),
		K(0.82, mix(FENCE_L, { C = { -14, 30, 0 }, S = { -8, 10, 0 }, rUA = { 35, 80, 55 }, rLA = { 8, 0, 0 }, rUL = { 36, 0, 4 }, rLL = { -40, 0, 0 }, lUL = { -14, 0, -4 } }),
			{ 0, -0.06, -0.03, -360 }, "out"),
		K(1.15, {}, { 0, 0, 0, -360 }, "io"),
	},
}
Mv.T2_Crown = {
	dur = 1.4, hits = { { 0.92, 1.06 } }, reach = 1.25, arc = 300, dmg = 1.6, heavy = true, weapon = "R", trail = { 0.6, 1.1 },
	lunge = { 0.3, 0.9, 0.6 }, jump = { 0.28, 0.92, 0.5 }, fx = "finisher",
	keys = {
		K(0, {}),
		K(0.26, { S = { -14, 0, 0 }, C = { -10, -20, 0 }, rUA = { 30, -20, 40 }, rLA = { 50, 0, 0 }, lUA = { 60, 0, -40 }, lLA = { 60, 0, 0 },
			rUL = { 46, 0, 6 }, rLL = { -80, 0, 0 }, lUL = { 46, 0, -6 }, lLL = { -80, 0, 0 } }, { 0, -0.15, 0, -20 }, "io"),
		K(0.5, { S = { 8, 0, 0 }, C = { 8, 0, 0 }, rUA = { 150, 0, 30 }, rLA = { 40, 0, 0 }, lUA = { 140, 0, -30 }, lLA = { 60, 0, 0 }, rUL = { 10, 0, 4 },
			rLL = { -20, 0, 0 }, lUL = { 40, 0, -10 }, lLL = { -70, 0, 0 }, lF = { -20, 0, 0 }, rF = { -20, 0, 0 } }, { 0, 0, 0, -180 }, "lin"),
		K(0.78, { S = { 14, 0, 0 }, C = { 14, 0, 0 }, N = { -12, 0, 0 }, rUA = { 170, 0, 15 }, rLA = { 40, 0, 0 }, lUA = { 165, 0, -10 }, lLA = { 50, 0, 0 },
			rUL = { 50, 0, 6 }, rLL = { -80, 0, 0 }, lUL = { 30, 0, -6 }, lLL = { -60, 0, 0 } }, { 0, 0, 0, -360 }, "out"),
		K(1.0, { S = { -30, 0, 0 }, C = { -26, 6, 0 }, N = { 18, 0, 0 }, rUA = { 58, 10, 10 }, rLA = { 2, 0, 0 }, lUA = { 54, -8, 18 },
			rUL = { 60, 0, 10 }, rLL = { -100, 0, 0 }, lUL = { -10, 0, -10 }, lLL = { -60, 0, 0 } }, { 0, -0.24, -0.08, -360 }, "in"),
		K(1.2, { S = { -24, 0, 0 }, C = { -20, 0, 0 }, rUA = { 48, 0, 10 }, lUA = { 44, 0, 14 }, rUL = { 55, 0, 10 }, rLL = { -95, 0, 0 } }, { 0, -0.22, -0.08, -360 }),
		K(1.4, {}, { 0, 0, 0, -360 }, "io"),
	},
}
Mv.T2_AirPirouette = {
	dur = 0.95, hits = { { 0.34, 0.6 } }, reach = 1.1, arc = 360, dmg = 1.1, weapon = "R", trail = { 0.26, 0.66 }, fx = "spin",
	keys = {
		K(0, {}),
		K(0.22, mix(TUCK, FENCE_L, { C = { -6, -30, 0 }, rUA = { 40, -40, 55 }, rLA = { 30, 0, 0 } }), { 0, 0, 0, 20 }, "io"),
		K(0.46, { C = { -4, 0, 0 }, rUA = { 45, 0, 62 }, rLA = { 18, 0, 0 }, rH = { 0, 0, -25 }, lUA = { 130, 0, -40 }, lLA = { 70, 0, 0 },
			rUL = { 50, 0, 6 }, rLL = { -80, 0, 0 }, lUL = { 30, 0, -6 }, lLL = { -60, 0, 0 } }, { 0, 0, 0, -170 }, "lin"),
		K(0.66, mix(TUCK, FENCE_L, { C = { -10, 30, 0 }, rUA = { 35, 80, 55 }, rLA = { 8, 0, 0 } }), { 0, 0, -0.02, -360 }, "out"),
		K(0.95, {}, { 0, 0, 0, -360 }, "io"),
	},
}
Mv.T2_PetalDive = {
	dur = 1.0, hits = { { 0.44, 0.58 } }, reach = 1.25, arc = 80, dmg = 1.4, heavy = true, weapon = "R", trail = { 0.3, 0.6 },
	lunge = { 0.08, 0.5, 0.8 }, fx = "fall",
	keys = {
		K(0, {}),
		K(0.24, mix(TUCK, FENCE_L, { S = { 12, 0, 0 }, C = { 10, -20, 0 }, rUA = { -30, -10, 28 }, rLA = { 105, 0, 0 }, rH = { -20, 0, 0 } }), { 0, 0.03, 0, -40 }, "io"),
		K(0.46, { S = { -34, 0, 0 }, C = { -26, 10, 0 }, N = { 22, 0, 0 }, rUA = { 70, 0, 6 }, rLA = { 0, 0, 0 }, rH = { -50, 0, 0 }, lUA = { -30, 0, -60 },
			lLA = { 10, 0, 0 }, rUL = { -10, 0, 6 }, rLL = { -30, 0, 0 }, lUL = { -20, 0, -6 }, lLL = { -20, 0, 0 }, rF = { -30, 0, 0 }, lF = { -30, 0, 0 } },
			{ 0, -0.12, -0.06, -200 }, "out"),
		K(0.7, { S = { -22, 0, 0 }, C = { -18, 0, 0 }, rUA = { 50, 0, 10 }, lUA = { -10, 0, -50 }, rUL = { 58, 0, 10 }, rLL = { -92, 0, 0 },
			lUL = { -8, 0, -6 }, lLL = { -55, 0, 0 } }, { 0, -0.2, -0.06, -360 }),
		K(1.0, {}, { 0, 0, 0, -360 }, "io"),
	},
}
Mv.T2_Fleche = {
	dur = 0.85, hits = { { 0.36, 0.46 } }, reach = 1.4, arc = 40, dmg = 1.2, weapon = "R", trail = { 0.3, 0.5 },
	lunge = { 0.04, 0.44, 1.6 }, fx = "thrust",
	keys = {
		K(0, {}),
		K(0.14, { S = { -26, 0, 0 }, C = { -14, -30, 0 }, rUA = { 60, -10, 20 }, rLA = { 40, 0, 0 }, lUA = { -40, 0, -40 }, rUL = { 50, 0, 6 },
			rLL = { -60, 0, 0 }, lUL = { -30, 0, -6 }, lLL = { -40, 0, 0 } }, { 0, -0.08, 0, -24 }, "out"),
		K(0.4, { S = { -20, 0, 0 }, C = { -14, -40, 0 }, rUA = { 94, -4, 4 }, rLA = { 0, 0, 0 }, rH = { -50, 0, 0 }, lUA = { -40, 0, -60 },
			rUL = { -20, 0, 6 }, rLL = { -50, 0, 0 }, lUL = { 60, 0, -6 }, lLL = { -60, 0, 0 } }, { 0, -0.1, -0.04, -34 }, "out"),
		K(0.85, {}, nil, "io"),
	},
}

---------------------------------------------------------------- TT3 Brasa Viva (lamina de magma, pesada)
Mv.T3_Heave = {
	dur = 1.15, hits = { { 0.52, 0.64 } }, reach = 1.15, arc = 140, dmg = 1.2, heavy = true, weapon = "R", trail = { 0.44, 0.68 },
	lunge = { 0.48, 0.62, 0.25 },
	keys = {
		K(0, {}),
		K(0.46, { S = { 8, -20, 0 }, C = { 10, -44, 0 }, N = { -6, 0, 0 }, rUA = { 160, -40, 50 }, rLA = { 80, 0, 0 }, lUA = { 150, -30, 10 }, lLA = { 90, 0, 0 },
			rUL = { 10, 0, 8 }, rLL = { -14, 0, 0 }, lUL = { -10, 0, -6 }, lF = { 10, 0, 0 } }, { 0, 0.01, 0.02, -22 }, "io"),
		K(0.62, { S = { -24, 24, 0 }, C = { -22, 40, 0 }, N = { 12, 0, 0 }, rUA = { 45, 60, 30 }, rLA = { 10, 0, 0 }, lUA = { 55, 50, -10 }, lLA = { 30, 0, 0 },
			rUL = { 48, 0, 10 }, rLL = { -54, 0, 0 }, lUL = { -22, 0, -10 }, lLL = { -16, 0, 0 } }, { 0, -0.12, -0.05, 22 }, "out"),
		K(0.86, { S = { -20, 20, 0 }, C = { -18, 34, 0 }, rUA = { 40, 55, 30 }, lUA = { 50, 45, -10 }, rUL = { 44, 0, 10 }, rLL = { -50, 0, 0 } }, { 0, -0.11, -0.05, 20 }),
		K(1.15, {}, nil, "io"),
	},
}
Mv.T3_Uppercut = {
	dur = 1.05, hits = { { 0.42, 0.54 } }, reach = 1.05, arc = 90, dmg = 1.15, launch = true, weapon = "R", trail = { 0.36, 0.58 }, fx = "rise",
	keys = {
		K(0, {}),
		K(0.34, { S = { -20, 30, 0 }, C = { -16, 30, 0 }, rUA = { -25, -20, 30 }, rLA = { 30, 0, 0 }, lUA = { 0, -30, 10 }, lLA = { 70, 0, 0 },
			rUL = { 40, 0, 8 }, rLL = { -70, 0, 0 }, lUL = { 36, 0, -8 }, lLL = { -64, 0, 0 } }, { 0, -0.16, 0, 20 }, "io"),
		K(0.52, { S = { 14, -16, 0 }, C = { 16, -24, 0 }, N = { -12, 0, 0 }, rUA = { 150, -20, 30 }, rLA = { 20, 0, 0 }, lUA = { 140, -10, -10 }, lLA = { 40, 0, 0 },
			rUL = { 6, 0, 4 }, rLL = { -8, 0, 0 }, lUL = { -6, 0, -4 }, lF = { 24, 0, 0 }, rF = { 24, 0, 0 } }, { 0, 0.08, -0.02, -14 }, "out"),
		K(0.78, { S = { 10, -12, 0 }, C = { 12, -18, 0 }, rUA = { 140, -20, 30 }, lUA = { 130, -10, -10 } }, { 0, 0.04, -0.02, -12 }),
		K(1.05, {}, nil, "io"),
	},
}
Mv.T3_Wheel = {
	dur = 1.3, hits = { { 0.5, 0.72 }, { 0.72, 0.92 } }, reach = 1.15, arc = 360, dmg = 0.8, heavy = true, weapon = "R", trail = { 0.42, 0.96 }, fx = "spin",
	keys = {
		K(0, {}),
		K(0.38, { S = { -6, -24, 0 }, C = { -8, -50, 0 }, rUA = { 30, -50, 60 }, rLA = { 40, 0, 0 }, lUA = { 40, -40, 10 }, lLA = { 70, 0, 0 },
			rUL = { 30, 0, 12 }, rLL = { -50, 0, 0 }, lUL = { 14, 0, -12 }, lLL = { -40, 0, 0 } }, { 0, -0.1, 0, 40 }, "io"),
		K(0.62, { S = { -10, 0, 0 }, C = { -10, 10, 0 }, rUA = { 40, 20, 60 }, rLA = { 20, 0, 0 }, lUA = { 50, 30, -5 }, lLA = { 50, 0, 0 },
			rUL = { 30, 0, 12 }, rLL = { -46, 0, 0 }, lUL = { 30, 0, -12 }, lLL = { -46, 0, 0 } }, { 0, -0.12, 0, -160 }, "lin"),
		K(0.86, { S = { -10, 0, 0 }, C = { -10, 20, 0 }, rUA = { 40, 30, 60 }, lUA = { 50, 40, -5 }, rUL = { 30, 0, 12 }, lUL = { 30, 0, -12 } }, { 0, -0.12, 0, -330 }, "lin"),
		K(1.02, { S = { -14, 10, 0 }, C = { -14, 30, 0 }, rUA = { 40, 60, 40 }, lUA = { 50, 50, -10 }, rUL = { 40, 0, 8 }, rLL = { -50, 0, 0 }, lUL = { -14, 0, -8 } },
			{ 0, -0.1, -0.02, -360 }, "out"),
		K(1.3, {}, { 0, 0, 0, -360 }, "io"),
	},
}
Mv.T3_Quake = {
	dur = 1.35, hits = { { 0.7, 0.82 } }, reach = 1.15, arc = 70, dmg = 1.5, heavy = true, weapon = "R", trail = { 0.6, 0.86 },
	lunge = { 0.62, 0.76, 0.3 }, fx = "slam",
	keys = {
		K(0, {}),
		K(0.6, { S = { 16, 0, 0 }, C = { 16, -6, 0 }, N = { -12, 0, 0 }, rUA = { 168, 0, 18 }, rLA = { 80, 0, 0 }, lUA = { 165, 0, -10 }, lLA = { 85, 0, 0 },
			rUL = { 6, 0, 6 }, lUL = { 22, 0, -6 }, lLL = { -28, 0, 0 }, rF = { 10, 0, 0 } }, { 0, 0.04, 0.04, 0 }, "io"),
		K(0.76, { S = { -32, 0, 0 }, C = { -30, 4, 0 }, N = { 18, 0, 0 }, rUA = { 55, 8, 10 }, rLA = { 0, 0, 0 }, lUA = { 52, -6, 16 }, lLA = { 6, 0, 0 },
			rUL = { -10, 0, 8 }, rLL = { -24, 0, 0 }, lUL = { 58, 0, -6 }, lLL = { -70, 0, 0 }, lF = { 14, 0, 0 } }, { 0, -0.16, -0.09, 0 }, "out"),
		K(1.05, { S = { -26, 0, 0 }, C = { -22, 0, 0 }, rUA = { 48, 0, 10 }, lUA = { 46, 0, 14 }, lUL = { 54, 0, -6 }, lLL = { -66, 0, 0 } }, { 0, -0.14, -0.09, 0 }),
		K(1.35, {}, nil, "io"),
	},
}
Mv.T3_Eruption = {
	dur = 1.6, hits = { { 1.0, 1.12 }, { 1.24, 1.34 } }, reach = 1.3, arc = 360, dmg = 1.2, heavy = true, weapon = "R", trail = { 0.8, 1.3 },
	lunge = { 0.35, 1.0, 0.7 }, jump = { 0.35, 1.0, 0.5 }, fx = "finisher",
	keys = {
		K(0, {}),
		K(0.32, { S = { -22, 0, 0 }, C = { -16, 0, 0 }, rUA = { -40, 0, 20 }, lUA = { -40, 0, -20 }, rLA = { 30, 0, 0 }, lLA = { 30, 0, 0 }, rUL = { 52, 0, 6 },
			rLL = { -92, 0, 0 }, lUL = { 52, 0, -6 }, lLL = { -92, 0, 0 }, rF = { 30, 0, 0 }, lF = { 30, 0, 0 } }, { 0, -0.2, 0, 0 }, "io"),
		K(0.7, { S = { 18, 0, 0 }, C = { 14, 0, 0 }, N = { -14, 0, 0 }, rUA = { 165, 0, 14 }, rLA = { 70, 0, 0 }, lUA = { 160, 0, -14 }, lLA = { 70, 0, 0 },
			rUL = { 40, 0, 6 }, rLL = { -70, 0, 0 }, lUL = { 14, 0, -6 }, lLL = { -36, 0, 0 } }, nil, "out"),
		K(1.02, { S = { -32, 0, 0 }, C = { -28, 0, 0 }, N = { 18, 0, 0 }, rUA = { 52, 0, 10 }, rLA = { 0, 0, 0 }, lUA = { 48, 0, -10 }, rUL = { 62, 0, 10 },
			rLL = { -100, 0, 0 }, lUL = { -10, 0, -10 }, lLL = { -60, 0, 0 } }, { 0, -0.24, -0.06, 0 }, "in"),
		K(1.16, { S = { -6, 0, 0 }, C = { -4, -10, 0 }, rUA = { 140, -10, 20 }, rLA = { 60, 0, 0 }, lUA = { 135, 0, -10 }, lLA = { 60, 0, 0 }, rUL = { 50, 0, 8 },
			rLL = { -80, 0, 0 } }, { 0, -0.18, -0.06, 0 }, "out"),
		K(1.28, { S = { -34, 0, 0 }, C = { -30, 0, 0 }, rUA = { 50, 0, 10 }, lUA = { 46, 0, -10 }, rUL = { 62, 0, 10 }, rLL = { -100, 0, 0 }, lUL = { -10, 0, -10 },
			lLL = { -60, 0, 0 } }, { 0, -0.25, -0.07, 0 }, "in"),
		K(1.6, {}, nil, "io"),
	},
}
Mv.T3_AirCrush = {
	dur = 1.0, hits = { { 0.46, 0.58 } }, reach = 1.15, arc = 100, dmg = 1.35, heavy = true, weapon = "R", trail = { 0.38, 0.62 },
	keys = {
		K(0, {}),
		K(0.3, mix(TUCK, { S = { 14, 0, 0 }, C = { 12, 0, 0 }, rUA = { 165, 0, 15 }, rLA = { 70, 0, 0 }, lUA = { 160, 0, -10 }, lLA = { 75, 0, 0 } }), { 0, 0.02, 0, 0 }, "io"),
		K(0.52, { S = { -30, 0, 0 }, C = { -26, 0, 0 }, rUA = { 55, 8, 10 }, lUA = { 50, -6, 16 }, rUL = { 40, 0, 6 }, rLL = { -60, 0, 0 }, lUL = { 20, 0, -6 },
			lLL = { -50, 0, 0 } }, { 0, -0.06, -0.04, 0 }, "out"),
		K(1.0, {}, nil, "io"),
	},
}
Mv.T3_MeteorDrop = {
	dur = 1.05, hits = { { 0.5, 0.64 } }, reach = 1.3, arc = 360, dmg = 1.7, heavy = true, weapon = "R", trail = { 0.4, 0.66 },
	lunge = { 0.08, 0.5, 0.5 }, fx = "slam",
	keys = {
		K(0, {}),
		K(0.3, { S = { 18, 0, 0 }, C = { 16, 0, 0 }, N = { -14, 0, 0 }, rUA = { 170, 0, 14 }, rLA = { 60, 0, 0 }, lUA = { 165, 0, -12 }, lLA = { 60, 0, 0 },
			rUL = { 60, 0, 8 }, rLL = { -110, 0, 0 }, lUL = { 60, 0, -8 }, lLL = { -110, 0, 0 } }, { 0, 0.03, 0, 0 }, "io"),
		K(0.54, { S = { -36, 0, 0 }, C = { -30, 0, 0 }, N = { 20, 0, 0 }, rUA = { 45, 0, 10 }, lUA = { 42, 0, -10 }, rUL = { 65, 0, 12 }, rLL = { -105, 0, 0 },
			lUL = { -8, 0, -12 }, lLL = { -60, 0, 0 } }, { 0, -0.24, -0.07, 0 }, "in"),
		K(0.78, { S = { -30, 0, 0 }, C = { -26, 0, 0 }, rUA = { 45, 0, 10 }, lUA = { 42, 0, -10 }, rUL = { 62, 0, 12 }, rLL = { -102, 0, 0 } }, { 0, -0.22, -0.07, 0 }),
		K(1.05, {}, nil, "io"),
	},
}
Mv.T3_Charge = {
	dur = 0.9, hits = { { 0.3, 0.42 } }, reach = 0.95, arc = 100, dmg = 1.2, heavy = true, weapon = "R", trail = { 0.26, 0.46 },
	lunge = { 0.04, 0.4, 1.4 },
	keys = {
		K(0, {}),
		K(0.16, { S = { -24, 30, 0 }, C = { -20, 36, 0 }, lUA = { 30, 0, -50 }, lLA = { 90, 0, 0 }, rUA = { 40, -30, 40 }, rLA = { 70, 0, 0 },
			rUL = { 40, 0, 6 }, rLL = { -50, 0, 0 }, lUL = { -20, 0, -6 }, lLL = { -30, 0, 0 } }, { 0, -0.1, 0, 30 }, "out"),
		K(0.36, { S = { -26, 10, 0 }, C = { -24, -20, 0 }, rUA = { 30, 60, 60 }, rLA = { 20, 0, 0 }, lUA = { 40, 0, -40 }, rUL = { -10, 0, 6 },
			rLL = { -30, 0, 0 }, lUL = { 50, 0, -6 }, lLL = { -60, 0, 0 } }, { 0, -0.12, -0.05, -10 }, "out"),
		K(0.9, {}, nil, "io"),
	},
}

---------------------------------------------------------------- TT4 Garra de Ignivar (garras, agressivo)
-- TT4 3o golpe (08/12): Rasgo em X — antes so erguia as duas maos sem acertar nada. Agora as duas garras sobem
-- abertas atras da cabeca, cruzam em X para baixo com investida (1o acerto) e rasgam para fora (2o acerto, pesado).
Mv.T4_Rend = {
	dur = 0.95, hits = { { 0.3, 0.42 }, { 0.5, 0.62 } }, reach = 1.05, arc = 150, dmg = 0.85, heavy = true, weapon = "C", trail = { 0.24, 0.66 },
	lunge = { 0.18, 0.48, 0.65 }, fx = "cross",
	keys = {
		K(0, {}),
		K(0.2, { S = { 14, 0, 0 }, C = { 18, 0, 0 }, N = { -10, 0, 0 }, rUA = { 168, -24, 62 }, rLA = { 56, 0, 0 }, lUA = { 168, 24, -62 }, lLA = { 56, 0, 0 },
			rUL = { 40, 0, 8 }, rLL = { -70, 0, 0 }, lUL = { 30, 0, -8 }, lLL = { -60, 0, 0 }, J = { -30, 0, 0 } }, { 0, -0.12, 0, 0 }, "out"),
		K(0.38, { S = { -22, 0, 0 }, C = { -26, 0, 0 }, N = { 16, 0, 0 }, rUA = { 44, 52, 26 }, rLA = { 14, 0, 0 }, lUA = { 44, -52, -26 }, lLA = { 14, 0, 0 },
			rUL = { 56, 0, 8 }, rLL = { -70, 0, 0 }, lUL = { -18, 0, -8 }, lLL = { -30, 0, 0 }, J = { -40, 0, 0 } }, { 0, -0.14, -0.04, 0 }, "in"),
		K(0.58, { S = { -16, 0, 0 }, C = { -14, 0, 0 }, rUA = { 66, -36, 86 }, rLA = { 8, 0, 0 }, lUA = { 66, 36, -86 }, lLA = { 8, 0, 0 },
			rUL = { 50, 0, 10 }, rLL = { -66, 0, 0 }, lUL = { -14, 0, -10 }, lLL = { -34, 0, 0 }, J = { -44, 0, 0 } }, { 0, -0.12, -0.06, 0 }, "out"),
		K(0.95, {}, nil, "io"),
	},
}
Mv.T4_Frenzy = {
	dur = 1.2, hits = { { 0.16, 0.24 }, { 0.38, 0.46 }, { 0.6, 0.68 }, { 0.82, 0.92 } }, reach = 0.95, arc = 140, dmg = 0.45, weapon = "C",
	trail = { 0.1, 0.96 }, lunge = { 0.08, 0.9, 0.7 },
	keys = {
		K(0, {}),
		K(0.12, { C = { 6, -30, 0 }, S = { 4, -10, 0 }, rUA = { 160, -10, 50 }, rLA = { 40, 0, 0 }, lUA = { 30, 0, -40 }, lUL = { 20, 0, -6 }, lLL = { -30, 0, 0 } },
			{ 0, -0.04, 0, -14 }),
		K(0.22, { C = { -20, 30, 0 }, S = { -10, 12, 0 }, rUA = { 55, 45, 42 }, rLA = { 10, 0, 0 }, lUA = { 150, 10, -50 }, lLA = { 40, 0, 0 }, rUL = { 30, 0, 6 },
			rLL = { -30, 0, 0 }, J = { -26, 0, 0 } }, { 0, -0.08, -0.02, 16 }, "out"),
		K(0.44, { C = { -20, -30, 0 }, S = { -10, -12, 0 }, lUA = { 55, -45, -42 }, lLA = { 10, 0, 0 }, rUA = { 160, -10, 50 }, rLA = { 40, 0, 0 }, lUL = { 30, 0, -6 },
			lLL = { -30, 0, 0 }, rUL = { -6, 0, 6 }, J = { -26, 0, 0 } }, { 0, -0.08, -0.03, -16 }, "out"),
		K(0.66, { C = { -20, 30, 0 }, S = { -10, 12, 0 }, rUA = { 55, 45, 42 }, rLA = { 10, 0, 0 }, lUA = { 160, 10, -50 }, lLA = { 40, 0, 0 }, rUL = { 30, 0, 6 },
			rLL = { -30, 0, 0 }, lUL = { -6, 0, -6 }, J = { -26, 0, 0 } }, { 0, -0.08, -0.04, 16 }, "out"),
		K(0.88, { S = { -24, 0, 0 }, C = { -22, 0, 0 }, rUA = { 45, -40, 20 }, lUA = { 45, 40, -20 }, rLA = { 6, 0, 0 }, lLA = { 6, 0, 0 }, rUL = { 50, 0, 8 },
			rLL = { -66, 0, 0 }, lUL = { -14, 0, -8 }, J = { -36, 0, 0 } }, { 0, -0.14, -0.06, 0 }, "out"),
		K(1.2, {}, nil, "io"),
	},
}
Mv.T4_TalonDive = {
	dur = 0.95, hits = { { 0.42, 0.56 } }, reach = 1.0, arc = 120, dmg = 1.4, heavy = true, weapon = "C", trail = { 0.3, 0.6 },
	lunge = { 0.08, 0.5, 0.7 }, fx = "fall",
	keys = {
		K(0, {}),
		K(0.26, mix(TUCK, { S = { 10, 0, 0 }, C = { 12, 0, 0 }, rUA = { 170, 0, 30 }, lUA = { 170, 0, -30 }, rLA = { 30, 0, 0 }, lLA = { 30, 0, 0 } }), { 0, 0.03, 0, 0 }, "io"),
		K(0.48, { S = { -34, 0, 0 }, C = { -28, 0, 0 }, N = { 20, 0, 0 }, rUA = { 40, 30, 20 }, lUA = { 40, -30, -20 }, rLA = { 10, 0, 0 }, lLA = { 10, 0, 0 },
			rUL = { 55, 0, 10 }, rLL = { -90, 0, 0 }, lUL = { -6, 0, -10 }, lLL = { -50, 0, 0 }, J = { -30, 0, 0 } }, { 0, -0.2, -0.06, 0 }, "in"),
		K(0.95, {}, nil, "io"),
	},
}

---------------------------------------------------------------- TT5 Lenho Profano (machado demoniaco, peso real)
Mv.T5_Chop = {
	dur = 1.15, hits = { { 0.54, 0.66 } }, reach = 1.1, arc = 110, dmg = 1.2, heavy = true, weapon = "R", trail = { 0.46, 0.7 },
	lunge = { 0.5, 0.64, 0.25 },
	keys = {
		K(0, {}),
		K(0.48, { S = { 10, -24, 0 }, C = { 12, -40, 0 }, rUA = { 165, -30, 40 }, rLA = { 95, 0, 0 }, rH = { -20, 0, 0 }, lUA = { 90, -20, -10 }, lLA = { 70, 0, 0 },
			rUL = { 6, 0, 6 }, lUL = { -8, 0, -6 }, lLL = { -10, 0, 0 } }, { 0, 0.02, 0.02, -20 }, "io"),
		K(0.64, { S = { -30, 20, 0 }, C = { -26, 30, 0 }, N = { 14, 0, 0 }, rUA = { 50, 40, 20 }, rLA = { 4, 0, 0 }, rH = { 10, 0, 0 }, lUA = { 40, 40, -10 },
			lLA = { 40, 0, 0 }, rUL = { 50, 0, 10 }, rLL = { -56, 0, 0 }, lUL = { -20, 0, -10 }, lLL = { -14, 0, 0 } }, { 0, -0.14, -0.06, 18 }, "out"),
		K(0.9, { S = { -28, 18, 0 }, C = { -24, 26, 0 }, rUA = { 46, 36, 20 }, lUA = { 38, 36, -10 }, rUL = { 48, 0, 10 }, rLL = { -54, 0, 0 } }, { 0, -0.13, -0.06, 16 }),
		K(1.15, {}, nil, "io"),
	},
}
Mv.T5_Hook = {
	dur = 1.0, hits = { { 0.44, 0.58 } }, reach = 1.1, arc = 160, dmg = 1.1, weapon = "R", trail = { 0.36, 0.62 },
	keys = {
		K(0, {}),
		K(0.36, { C = { -8, 46, 0 }, S = { -6, 18, 0 }, rUA = { 40, 100, 70 }, rLA = { 40, 0, 0 }, rH = { 0, 0, 25 }, lUA = { 20, 30, -40 }, lLA = { 60, 0, 0 },
			lUL = { 24, 0, -6 }, lLL = { -30, 0, 0 }, rUL = { -6, 0, 6 } }, { 0, -0.06, 0, 22 }, "io"),
		K(0.56, { C = { -14, -44, 0 }, S = { -10, -18, 0 }, rUA = { 10, -40, 75 }, rLA = { 30, 0, 0 }, rH = { 0, 0, -20 }, lUA = { -10, 0, -50 }, lLA = { 20, 0, 0 },
			rUL = { 40, 0, 8 }, rLL = { -50, 0, 0 }, lUL = { -16, 0, -6 }, lLL = { -14, 0, 0 } }, { 0, -0.12, 0.02, -24 }, "out"),
		K(0.8, { C = { -10, -40, 0 }, rUA = { 0, -50, 70 }, rLA = { 50, 0, 0 }, lUA = { -10, 0, -45 } }, { 0, -0.1, 0.02, -22 }),
		K(1.0, {}, nil, "io"),
	},
}
Mv.T5_Cleaver = {
	dur = 1.4, hits = { { 0.74, 0.86 } }, reach = 1.15, arc = 60, dmg = 1.55, heavy = true, weapon = "R", trail = { 0.62, 0.9 },
	lunge = { 0.66, 0.8, 0.35 }, fx = "slam",
	keys = {
		K(0, {}),
		K(0.62, { S = { 20, 0, 0 }, C = { 18, -10, 0 }, N = { -14, 0, 0 }, rUA = { 175, -10, 10 }, rLA = { 100, 0, 0 }, lUA = { 172, 10, -8 }, lLA = { 100, 0, 0 },
			rUL = { -6, 0, 6 }, lUL = { 30, 0, -6 }, lLL = { -40, 0, 0 }, lF = { 10, 0, 0 } }, { 0, 0.03, 0.05, -6 }, "io"),
		K(0.8, { S = { -36, 0, 0 }, C = { -32, 6, 0 }, N = { 20, 0, 0 }, rUA = { 50, 6, 10 }, rLA = { 0, 0, 0 }, lUA = { 48, -6, 14 }, lLA = { 4, 0, 0 },
			rUL = { 62, 0, 8 }, rLL = { -70, 0, 0 }, lUL = { -14, 0, -6 }, lLL = { -20, 0, 0 }, rF = { 10, 0, 0 } }, { 0, -0.18, -0.1, 6 }, "out"),
		K(1.1, { S = { -30, 0, 0 }, C = { -26, 0, 0 }, rUA = { 44, 0, 10 }, lUA = { 42, 0, 12 }, rUL = { 58, 0, 8 }, rLL = { -66, 0, 0 } }, { 0, -0.16, -0.1, 6 }),
		K(1.4, {}, nil, "io"),
	},
}
Mv.T5_Executioner = {
	dur = 1.7, hits = { { 0.56, 0.76 }, { 1.22, 1.34 } }, reach = 1.2, arc = 360, dmg = 1.0, heavy = true, weapon = "R", trail = { 0.46, 1.38 }, fx = "finisher",
	keys = {
		K(0, {}),
		K(0.36, { C = { -10, -50, 0 }, S = { -6, -22, 0 }, rUA = { 30, -50, 60 }, rLA = { 40, 0, 0 }, lUA = { 40, -40, 10 }, lLA = { 70, 0, 0 },
			rUL = { 30, 0, 12 }, rLL = { -50, 0, 0 }, lUL = { 14, 0, -12 }, lLL = { -40, 0, 0 } }, { 0, -0.1, 0, 40 }, "io"),
		K(0.6, { C = { -10, 10, 0 }, rUA = { 40, 20, 60 }, rLA = { 20, 0, 0 }, lUA = { 50, 30, -5 }, lLA = { 50, 0, 0 }, rUL = { 30, 0, 12 }, rLL = { -46, 0, 0 },
			lUL = { 30, 0, -12 }, lLL = { -46, 0, 0 } }, { 0, -0.12, 0, -160 }, "lin"),
		K(0.84, { C = { -8, 20, 0 }, rUA = { 40, 30, 60 }, lUA = { 50, 40, -5 }, rUL = { 30, 0, 12 }, lUL = { 30, 0, -12 } }, { 0, -0.12, 0, -340 }, "lin"),
		K(1.08, { S = { 20, 0, 0 }, C = { 18, -6, 0 }, N = { -14, 0, 0 }, rUA = { 175, -10, 10 }, rLA = { 100, 0, 0 }, lUA = { 172, 10, -8 }, lLA = { 100, 0, 0 },
			rUL = { -6, 0, 6 }, lUL = { 30, 0, -6 }, lLL = { -40, 0, 0 } }, { 0, 0.03, 0.04, -360 }, "io"),
		K(1.28, { S = { -38, 0, 0 }, C = { -34, 0, 0 }, N = { 20, 0, 0 }, rUA = { 48, 6, 10 }, rLA = { 0, 0, 0 }, lUA = { 46, -6, 14 }, lLA = { 4, 0, 0 },
			rUL = { 64, 0, 8 }, rLL = { -74, 0, 0 }, lUL = { -14, 0, -6 }, lLL = { -20, 0, 0 } }, { 0, -0.2, -0.1, -354 }, "out"),
		K(1.7, {}, { 0, 0, 0, -360 }, "io"),
	},
}
Mv.T5_AirChop = {
	dur = 0.95, hits = { { 0.44, 0.56 } }, reach = 1.1, arc = 100, dmg = 1.3, heavy = true, weapon = "R", trail = { 0.36, 0.6 },
	keys = {
		K(0, {}),
		K(0.3, mix(TUCK, { S = { 14, -14, 0 }, C = { 12, -30, 0 }, rUA = { 170, -20, 30 }, rLA = { 95, 0, 0 }, lUA = { 90, -20, -10 }, lLA = { 70, 0, 0 } }),
			{ 0, 0.02, 0, -14 }, "io"),
		K(0.5, { S = { -30, 16, 0 }, C = { -26, 24, 0 }, rUA = { 50, 40, 20 }, rLA = { 4, 0, 0 }, lUA = { 40, 40, -10 }, rUL = { 50, 0, 6 }, rLL = { -70, 0, 0 },
			lUL = { 20, 0, -6 }, lLL = { -60, 0, 0 } }, { 0, -0.06, -0.04, 14 }, "out"),
		K(0.95, {}, nil, "io"),
	},
}
Mv.T5_Guillotine = {
	dur = 1.05, hits = { { 0.5, 0.64 } }, reach = 1.2, arc = 90, dmg = 1.7, heavy = true, weapon = "R", trail = { 0.4, 0.66 },
	lunge = { 0.08, 0.5, 0.5 }, fx = "slam",
	keys = {
		K(0, {}),
		K(0.3, mix(TUCK, { S = { 20, 0, 0 }, C = { 18, 0, 0 }, N = { -14, 0, 0 }, rUA = { 178, 0, 10 }, rLA = { 100, 0, 0 }, lUA = { 175, 0, -8 }, lLA = { 100, 0, 0 } }),
			{ 0, 0.03, 0, 0 }, "io"),
		K(0.54, { S = { -38, 0, 0 }, C = { -34, 0, 0 }, N = { 20, 0, 0 }, rUA = { 48, 6, 10 }, lUA = { 46, -6, 14 }, rUL = { 64, 0, 10 }, rLL = { -100, 0, 0 },
			lUL = { -8, 0, -10 }, lLL = { -58, 0, 0 } }, { 0, -0.24, -0.08, 0 }, "in"),
		K(0.8, { S = { -32, 0, 0 }, C = { -28, 0, 0 }, rUA = { 46, 6, 10 }, lUA = { 44, -6, 14 }, rUL = { 60, 0, 10 }, rLL = { -96, 0, 0 } }, { 0, -0.22, -0.08, 0 }),
		K(1.05, {}, nil, "io"),
	},
}
Mv.T5_Charge = {
	dur = 0.9, hits = { { 0.36, 0.48 } }, reach = 1.1, arc = 150, dmg = 1.25, heavy = true, weapon = "R", trail = { 0.3, 0.52 },
	lunge = { 0.04, 0.46, 1.5 },
	keys = {
		K(0, {}),
		K(0.16, { S = { -26, 0, 0 }, C = { -14, -40, 0 }, rUA = { 20, -50, 70 }, rLA = { 50, 0, 0 }, lUA = { -30, 0, -40 }, rUL = { 50, 0, 6 }, rLL = { -60, 0, 0 },
			lUL = { -30, 0, -6 }, lLL = { -40, 0, 0 } }, { 0, -0.1, 0, -24 }, "out"),
		K(0.44, { S = { -22, 20, 0 }, C = { -18, 40, 0 }, rUA = { 20, 90, 70 }, rLA = { 10, 0, 0 }, lUA = { -20, 0, -50 }, rUL = { -20, 0, 6 }, rLL = { -40, 0, 0 },
			lUL = { 56, 0, -6 }, lLL = { -60, 0, 0 } }, { 0, -0.1, -0.04, 20 }, "out"),
		K(0.9, {}, nil, "io"),
	},
}

---------------------------------------------------------------- TT6 Olho do Abismo (laminas duplas coordenadas)
Mv.T6_Scissor = {
	dur = 0.9, hits = { { 0.3, 0.4 }, { 0.52, 0.62 } }, reach = 1.0, arc = 150, dmg = 0.7, weapon = "B", trail = { 0.24, 0.66 },
	lunge = { 0.2, 0.6, 0.35 }, fx = "cross",
	keys = {
		K(0, {}),
		K(0.22, { C = { 4, 0, 0 }, rUA = { 20, -60, 75 }, rLA = { 30, 0, 0 }, lUA = { 20, 60, -75 }, lLA = { 30, 0, 0 }, rUL = { 20, 0, 6 }, rLL = { -30, 0, 0 },
			lUL = { 10, 0, -6 }, lLL = { -24, 0, 0 } }, { 0, -0.05, 0, 0 }, "io"),
		K(0.36, { C = { -14, 0, 0 }, S = { -6, 0, 0 }, rUA = { 40, 70, 70 }, rLA = { 10, 0, 0 }, lUA = { 40, -70, -70 }, lLA = { 10, 0, 0 }, rUL = { 36, 0, 4 },
			rLL = { -34, 0, 0 }, lUL = { -18, 0, -4 } }, { 0, -0.08, -0.03, 0 }, "out"),
		K(0.46, { C = { -8, 0, 0 }, rUA = { 70, 80, 40 }, rLA = { 50, 0, 0 }, lUA = { 70, -80, -40 }, lLA = { 50, 0, 0 }, rUL = { 30, 0, 4 }, rLL = { -30, 0, 0 } },
			{ 0, -0.06, -0.03, 0 }, "io"),
		K(0.58, { C = { -16, 0, 0 }, S = { -8, 0, 0 }, rUA = { 20, -50, 80 }, rLA = { 8, 0, 0 }, lUA = { 20, 50, -80 }, lLA = { 8, 0, 0 }, lUL = { 36, 0, -4 },
			lLL = { -34, 0, 0 }, rUL = { -14, 0, 4 } }, { 0, -0.09, -0.05, 0 }, "out"),
		K(0.9, {}, nil, "io"),
	},
}
Mv.T6_Abyss = {
	dur = 1.4, hits = { { 0.86, 1.0 }, { 1.06, 1.16 } }, reach = 1.2, arc = 200, dmg = 1.0, heavy = true, weapon = "B", trail = { 0.7, 1.2 },
	lunge = { 0.3, 0.86, 0.8 }, jump = { 0.28, 0.88, 0.5 }, fx = "finisher",
	keys = {
		K(0, {}),
		K(0.26, { S = { -20, 0, 0 }, C = { -14, 0, 0 }, rUA = { -30, 0, 40 }, lUA = { -30, 0, -40 }, rLA = { 40, 0, 0 }, lLA = { 40, 0, 0 }, rUL = { 50, 0, 6 },
			rLL = { -88, 0, 0 }, lUL = { 50, 0, -6 }, lLL = { -88, 0, 0 } }, { 0, -0.18, 0, 0 }, "io"),
		K(0.64, { S = { 14, 0, 0 }, C = { 14, 0, 0 }, N = { -14, 0, 0 }, rUA = { 165, 40, -10 }, rLA = { 60, 0, 0 }, lUA = { 165, -40, 10 }, lLA = { 60, 0, 0 },
			rUL = { 50, 0, 6 }, rLL = { -80, 0, 0 }, lUL = { 30, 0, -6 }, lLL = { -60, 0, 0 } }, nil, "out"),
		K(0.94, { S = { -30, 0, 0 }, C = { -26, 0, 0 }, N = { 18, 0, 0 }, rUA = { 60, 0, -25 }, rLA = { 8, 0, 0 }, lUA = { 60, 0, 25 }, lLA = { 8, 0, 0 },
			rUL = { 60, 0, 10 }, rLL = { -100, 0, 0 }, lUL = { -10, 0, -10 }, lLL = { -60, 0, 0 } }, { 0, -0.22, -0.07, 0 }, "in"),
		K(1.1, { S = { -24, 0, 0 }, C = { -20, 0, 0 }, rUA = { 30, -50, 80 }, rLA = { 8, 0, 0 }, lUA = { 30, 50, -80 }, lLA = { 8, 0, 0 }, rUL = { 58, 0, 10 },
			rLL = { -96, 0, 0 } }, { 0, -0.2, -0.07, 0 }, "out"),
		K(1.4, {}, nil, "io"),
	},
}
Mv.T6_AirX = {
	dur = 0.85, hits = { { 0.36, 0.48 } }, reach = 1.05, arc = 140, dmg = 1.15, weapon = "B", trail = { 0.28, 0.52 }, fx = "cross",
	keys = {
		K(0, {}),
		K(0.26, mix(TUCK, { S = { 8, 0, 0 }, C = { 10, 0, 0 }, rUA = { 150, 40, -10 }, rLA = { 60, 0, 0 }, lUA = { 150, -40, 10 }, lLA = { 60, 0, 0 } }), { 0, 0.02, 0, 0 }, "io"),
		K(0.44, { S = { -22, 0, 0 }, C = { -20, 0, 0 }, rUA = { 65, 0, -25 }, rLA = { 8, 0, 0 }, lUA = { 65, 0, 25 }, lLA = { 0, 0, 0 }, rUL = { 50, 0, 6 },
			rLL = { -60, 0, 0 }, lUL = { 20, 0, -6 }, lLL = { -60, 0, 0 } }, { 0, -0.05, -0.03, 0 }, "out"),
		K(0.85, {}, nil, "io"),
	},
}
Mv.T6_FallX = {
	dur = 1.0, hits = { { 0.46, 0.6 } }, reach = 1.2, arc = 160, dmg = 1.5, heavy = true, weapon = "B", trail = { 0.34, 0.62 },
	lunge = { 0.08, 0.5, 0.6 }, fx = "fall",
	keys = {
		K(0, {}),
		K(0.28, mix(TUCK, { S = { 12, 0, 0 }, C = { 12, 0, 0 }, rUA = { 165, 40, -10 }, rLA = { 60, 0, 0 }, lUA = { 165, -40, 10 }, lLA = { 60, 0, 0 } }), { 0, 0.03, 0, 0 }, "io"),
		K(0.5, { S = { -34, 0, 0 }, C = { -28, 0, 0 }, N = { 20, 0, 0 }, rUA = { 55, 0, -30 }, rLA = { 6, 0, 0 }, lUA = { 55, 0, 30 }, lLA = { 6, 0, 0 },
			rUL = { 58, 0, 10 }, rLL = { -96, 0, 0 }, lUL = { -8, 0, -10 }, lLL = { -56, 0, 0 } }, { 0, -0.22, -0.07, 0 }, "in"),
		K(1.0, {}, nil, "io"),
	},
}
Mv.T6_Phantom = {
	dur = 0.85, hits = { { 0.32, 0.44 } }, reach = 1.1, arc = 120, dmg = 1.25, weapon = "B", trail = { 0.24, 0.5 },
	lunge = { 0.04, 0.42, 1.6 },
	keys = {
		K(0, {}),
		K(0.14, { S = { -28, 0, 0 }, C = { -16, 0, 0 }, rUA = { -30, 0, 50 }, lUA = { -30, 0, -50 }, rLA = { 20, 0, 0 }, lLA = { 20, 0, 0 }, rUL = { 50, 0, 6 },
			rLL = { -60, 0, 0 }, lUL = { -30, 0, -6 }, lLL = { -40, 0, 0 } }, { 0, -0.1, 0, 0 }, "out"),
		K(0.38, { S = { -22, 0, 0 }, C = { -16, -10, 0 }, rUA = { 30, -40, 80 }, rLA = { 6, 0, 0 }, lUA = { 30, 40, -80 }, lLA = { 6, 0, 0 }, rUL = { -20, 0, 6 },
			rLL = { -40, 0, 0 }, lUL = { 56, 0, -6 }, lLL = { -60, 0, 0 } }, { 0, -0.1, -0.04, -8 }, "out"),
		K(0.85, {}, nil, "io"),
	},
}

---------------------------------------------------------------- TT7 Arauto da Aurora (lanca celestial)
Mv.T7_Twirl = {
	dur = 1.2, hits = { { 0.4, 0.56 }, { 0.7, 0.86 } }, reach = 1.45, arc = 360, dmg = 0.75, weapon = "R", trail = { 0.3, 0.9 }, fx = "spin",
	keys = {
		K(0, {}),
		K(0.28, { S = { 6, 0, 0 }, C = { 6, -30, 0 }, rUA = { 150, -30, 40 }, rLA = { 50, 0, 0 }, lUA = { 120, 30, -20 }, lLA = { 60, 0, 0 }, rUL = { 10, 0, 6 },
			lUL = { 20, 0, -6 }, lLL = { -24, 0, 0 } }, { 0, 0, 0, 20 }, "io"),
		K(0.5, { C = { 4, 0, 0 }, rUA = { 165, 0, 25 }, rLA = { 40, 0, 0 }, lUA = { 150, 0, -25 }, lLA = { 50, 0, 0 }, rUL = { 10, 0, 8 }, lUL = { 10, 0, -8 } },
			{ 0, 0, 0, -160 }, "lin"),
		K(0.72, { C = { 4, 10, 0 }, rUA = { 165, 20, 25 }, lUA = { 150, 20, -25 }, rUL = { 10, 0, 8 }, lUL = { 10, 0, -8 } }, { 0, 0, 0, -330 }, "lin"),
		K(0.9, { S = { -14, 0, 0 }, C = { -12, 30, 0 }, rUA = { 50, 60, 50 }, rLA = { 10, 0, 0 }, lUA = { 40, 40, -10 }, lLA = { 40, 0, 0 }, rUL = { 40, 0, 6 },
			rLL = { -50, 0, 0 }, lUL = { -16, 0, -6 } }, { 0, -0.1, -0.03, -360 }, "out"),
		K(1.2, {}, { 0, 0, 0, -360 }, "io"),
	},
}
Mv.T7_TripleThrust = (function()
	local CH = { C = { 0, -40, 0 }, S = { 2, -16, 0 }, rUA = { -20, -10, 28 }, rLA = { 100, 0, 0 }, rH = { -20, 0, 0 }, lUA = { 50, -20, -20 }, lLA = { 50, 0, 0 },
		rUL = { -6, 0, 6 }, lUL = { 30, 0, -6 }, lLL = { -40, 0, 0 } }
	return {
		dur = 1.1, hits = { { 0.22, 0.3 }, { 0.46, 0.54 }, { 0.7, 0.8 } }, reach = 1.55, arc = 30, dmg = 0.5, weapon = "R", trail = { 0.16, 0.84 },
		lunge = { 0.14, 0.8, 0.6 }, fx = "thrust",
		keys = {
			K(0, {}),
			K(0.14, CH, { 0, -0.06, 0.03, -28 }, "io"),
			K(0.26, { C = { -12, -30, 0 }, rUA = { 92, 6, 6 }, rLA = { 0, 0, 0 }, rH = { -48, 0, 0 }, lUA = { 60, -30, -10 }, lLA = { 30, 0, 0 }, rUL = { 40, 0, 6 },
				rLL = { -40, 0, 0 }, lUL = { -20, 0, -6 } }, { 0, -0.1, -0.04, -20 }, "out"),
			K(0.38, CH, { 0, -0.08, 0, -26 }, "io"),
			K(0.5, { C = { -6, -30, 0 }, rUA = { 110, 6, 6 }, rLA = { 0, 0, 0 }, rH = { -40, 0, 0 }, lUA = { 60, -30, -10 }, rUL = { 44, 0, 6 }, rLL = { -44, 0, 0 },
				lUL = { -22, 0, -6 } }, { 0, -0.08, -0.05, -20 }, "out"),
			K(0.62, CH, { 0, -0.08, -0.02, -26 }, "io"),
			K(0.76, { C = { -16, -40, 0 }, S = { -10, -16, 0 }, rUA = { 90, -4, 4 }, rLA = { 0, 0, 0 }, rH = { -50, 0, 0 }, lUA = { -40, 0, -60 }, rUL = { 72, 0, 4 },
				rLL = { -62, 0, 0 }, lUL = { -42, 0, -10 }, lLL = { -4, 0, 0 }, lF = { 30, 0, 0 } }, { 0, -0.16, -0.08, -30 }, "out"),
			K(1.1, {}, nil, "io"),
		},
	}
end)()
Mv.T7_AirSweep = {
	dur = 0.95, hits = { { 0.38, 0.52 } }, reach = 1.5, arc = 220, dmg = 1.15, weapon = "R", trail = { 0.3, 0.56 },
	keys = {
		K(0, {}),
		K(0.28, mix(TUCK, { C = { -4, 50, 0 }, rUA = { 60, 90, 40 }, rLA = { 20, 0, 0 }, lUA = { 60, 60, -10 }, lLA = { 40, 0, 0 } }), { 0, 0, 0, 24 }, "io"),
		K(0.48, { C = { -10, -50, 0 }, rUA = { 50, -40, 70 }, rLA = { 0, 0, 0 }, lUA = { 70, -70, 10 }, lLA = { 20, 0, 0 }, rUL = { 50, 0, 6 }, rLL = { -60, 0, 0 },
			lUL = { 20, 0, -6 }, lLL = { -60, 0, 0 } }, { 0, -0.02, -0.02, -30 }, "out"),
		K(0.95, {}, nil, "io"),
	},
}
Mv.T7_Skewer = {
	dur = 1.0, hits = { { 0.46, 0.6 } }, reach = 1.4, arc = 60, dmg = 1.55, heavy = true, weapon = "R", trail = { 0.34, 0.62 },
	lunge = { 0.08, 0.52, 0.9 }, fx = "fall",
	keys = {
		K(0, {}),
		K(0.28, mix(TUCK, { S = { 14, 0, 0 }, C = { 12, 0, 0 }, rUA = { 170, 0, 10 }, rLA = { 20, 0, 0 }, lUA = { 160, 0, -10 }, lLA = { 20, 0, 0 } }), { 0, 0.03, 0, 0 }, "io"),
		K(0.5, { S = { -40, 0, 0 }, C = { -30, 0, 0 }, N = { 24, 0, 0 }, rUA = { 70, 0, 6 }, rLA = { 0, 0, 0 }, rH = { -60, 0, 0 }, lUA = { 60, 0, -6 }, lLA = { 10, 0, 0 },
			rUL = { -10, 0, 6 }, rLL = { -20, 0, 0 }, lUL = { -10, 0, -6 }, lLL = { -20, 0, 0 }, rF = { -30, 0, 0 }, lF = { -30, 0, 0 } }, { 0, -0.16, -0.08, 0 }, "in"),
		K(0.74, { S = { -24, 0, 0 }, C = { -16, 0, 0 }, rUA = { 85, 0, 6 }, lUA = { 70, 0, -6 }, rUL = { 50, 0, 8 }, rLL = { -80, 0, 0 }, lUL = { -8, 0, -6 },
			lLL = { -50, 0, 0 } }, { 0, -0.18, -0.06, 0 }),
		K(1.0, {}, nil, "io"),
	},
}

---------------------------------------------------------------- TT8 Juiz Celestial (espada gigante: peso e autoridade)
Mv.T8_Verdict = {
	dur = 1.3, hits = { { 0.6, 0.74 } }, reach = 1.25, arc = 130, dmg = 1.3, heavy = true, weapon = "R", trail = { 0.5, 0.78 },
	lunge = { 0.56, 0.7, 0.3 },
	keys = {
		K(0, {}),
		K(0.52, { S = { 12, -22, 0 }, C = { 14, -46, 0 }, N = { -8, 0, 0 }, rUA = { 165, -40, 45 }, rLA = { 85, 0, 0 }, lUA = { 150, -30, 10 }, lLA = { 95, 0, 0 },
			rUL = { 8, 0, 8 }, rLL = { -12, 0, 0 }, lUL = { -12, 0, -6 }, lF = { 12, 0, 0 } }, { 0, 0.02, 0.03, -24 }, "io"),
		K(0.72, { S = { -26, 26, 0 }, C = { -24, 42, 0 }, N = { 14, 0, 0 }, rUA = { 42, 62, 28 }, rLA = { 8, 0, 0 }, lUA = { 52, 52, -10 }, lLA = { 28, 0, 0 },
			rUL = { 52, 0, 10 }, rLL = { -56, 0, 0 }, lUL = { -24, 0, -10 }, lLL = { -16, 0, 0 } }, { 0, -0.14, -0.06, 24 }, "out"),
		K(1.0, { S = { -22, 22, 0 }, C = { -20, 36, 0 }, rUA = { 38, 56, 28 }, lUA = { 48, 46, -10 }, rUL = { 48, 0, 10 }, rLL = { -52, 0, 0 } }, { 0, -0.13, -0.06, 22 }),
		K(1.3, {}, nil, "io"),
	},
}
Mv.T8_Sentence = {
	dur = 1.2, hits = { { 0.54, 0.68 } }, reach = 1.25, arc = 170, dmg = 1.25, heavy = true, weapon = "R", trail = { 0.44, 0.72 },
	keys = {
		K(0, {}),
		K(0.46, { C = { -8, 50, 0 }, S = { -6, 20, 0 }, rUA = { 50, 100, 60 }, rLA = { 50, 0, 0 }, lUA = { 60, 70, -10 }, lLA = { 60, 0, 0 }, lUL = { 26, 0, -6 },
			lLL = { -34, 0, 0 }, rUL = { -6, 0, 6 } }, { 0, -0.06, 0, 26 }, "io"),
		K(0.66, { C = { -16, -46, 0 }, S = { -12, -20, 0 }, rUA = { 20, -40, 72 }, rLA = { 20, 0, 0 }, lUA = { 40, -60, 30 }, lLA = { 30, 0, 0 }, rUL = { 44, 0, 8 },
			rLL = { -52, 0, 0 }, lUL = { -18, 0, -6 }, lLL = { -14, 0, 0 } }, { 0, -0.14, -0.03, -26 }, "out"),
		K(0.92, { C = { -12, -42, 0 }, rUA = { 15, -46, 70 }, lUA = { 35, -60, 30 } }, { 0, -0.12, -0.03, -24 }),
		K(1.2, {}, nil, "io"),
	},
}
Mv.T8_Ascension = {
	dur = 1.15, hits = { { 0.48, 0.62 } }, reach = 1.15, arc = 100, dmg = 1.25, launch = true, weapon = "R", trail = { 0.4, 0.66 },
	jump = { 0.44, 0.9, 0.25 }, fx = "rise",
	keys = {
		K(0, {}),
		K(0.4, { S = { -22, 30, 0 }, C = { -18, 30, 0 }, rUA = { -25, -20, 35 }, rLA = { 30, 0, 0 }, lUA = { 0, -30, 10 }, lLA = { 70, 0, 0 }, rUL = { 42, 0, 8 },
			rLL = { -74, 0, 0 }, lUL = { 38, 0, -8 }, lLL = { -68, 0, 0 } }, { 0, -0.18, 0, 20 }, "io"),
		K(0.6, { S = { 16, -16, 0 }, C = { 18, -24, 0 }, N = { -14, 0, 0 }, rUA = { 165, -20, 25 }, rLA = { 20, 0, 0 }, lUA = { 155, -10, -10 }, lLA = { 40, 0, 0 },
			rUL = { 30, 0, 6 }, rLL = { -50, 0, 0 }, lUL = { 10, 0, -6 }, lLL = { -30, 0, 0 }, rF = { -20, 0, 0 }, lF = { -20, 0, 0 } }, { 0, 0.06, -0.03, -14 }, "out"),
		K(0.86, { S = { 12, -12, 0 }, C = { 14, -18, 0 }, rUA = { 160, -20, 25 }, lUA = { 150, -10, -10 }, rUL = { 40, 0, 6 }, rLL = { -70, 0, 0 }, lUL = { 30, 0, -6 },
			lLL = { -60, 0, 0 } }, { 0, 0.02, -0.03, -12 }),
		K(1.15, {}, nil, "io"),
	},
}
Mv.T8_Judgment = {
	dur = 1.7, hits = { { 1.08, 1.22 } }, reach = 1.4, arc = 120, dmg = 2.0, heavy = true, weapon = "R", trail = { 0.9, 1.26 },
	lunge = { 0.9, 1.1, 0.4 }, jump = { 0.3, 1.06, 0.35 }, fx = "finisher",
	keys = {
		K(0, {}),
		K(0.3, { S = { -16, 0, 0 }, C = { -10, 0, 0 }, rUA = { 30, 0, 30 }, lUA = { 30, 0, -30 }, rUL = { 46, 0, 6 }, rLL = { -86, 0, 0 }, lUL = { 46, 0, -6 },
			lLL = { -86, 0, 0 } }, { 0, -0.16, 0, 0 }, "io"),
		K(0.7, { S = { 20, 0, 0 }, C = { 20, 0, 0 }, N = { -20, 0, 0 }, rUA = { 178, 0, 10 }, rLA = { 10, 0, 0 }, lUA = { 175, 0, -10 }, lLA = { 10, 0, 0 },
			rUL = { 20, 0, 6 }, rLL = { -50, 0, 0 }, lUL = { 10, 0, -6 }, lLL = { -40, 0, 0 }, rF = { -20, 0, 0 }, lF = { -20, 0, 0 } }, { 0, 0, 0, 0 }, "out"),
		K(0.96, { S = { 24, 0, 0 }, C = { 22, 0, 0 }, rUA = { 178, 0, 10 }, rLA = { 90, 0, 0 }, lUA = { 176, 0, -10 }, lLA = { 95, 0, 0 }, rUL = { 30, 0, 6 },
			rLL = { -60, 0, 0 }, lUL = { 20, 0, -6 }, lLL = { -50, 0, 0 } }, { 0, 0, 0.03, 0 }),
		K(1.18, { S = { -40, 0, 0 }, C = { -34, 0, 0 }, N = { 22, 0, 0 }, rUA = { 48, 6, 10 }, rLA = { 0, 0, 0 }, lUA = { 46, -6, 14 }, lLA = { 4, 0, 0 },
			rUL = { 64, 0, 10 }, rLL = { -104, 0, 0 }, lUL = { -10, 0, -10 }, lLL = { -60, 0, 0 } }, { 0, -0.26, -0.1, 0 }, "in"),
		K(1.42, { S = { -34, 0, 0 }, C = { -28, 0, 0 }, rUA = { 44, 0, 10 }, lUA = { 42, 0, 12 }, rUL = { 60, 0, 10 }, rLL = { -100, 0, 0 } }, { 0, -0.24, -0.1, 0 }),
		K(1.7, {}, nil, "io"),
	},
}
Mv.T8_AirVerdict = {
	dur = 1.0, hits = { { 0.46, 0.6 } }, reach = 1.25, arc = 140, dmg = 1.4, heavy = true, weapon = "R", trail = { 0.38, 0.64 },
	keys = {
		K(0, {}),
		K(0.3, mix(TUCK, { S = { 14, -16, 0 }, C = { 14, -36, 0 }, rUA = { 168, -30, 40 }, rLA = { 80, 0, 0 }, lUA = { 150, -20, 10 }, lLA = { 90, 0, 0 } }),
			{ 0, 0.02, 0, -18 }, "io"),
		K(0.52, { S = { -28, 20, 0 }, C = { -24, 36, 0 }, rUA = { 42, 60, 28 }, rLA = { 8, 0, 0 }, lUA = { 50, 50, -10 }, lLA = { 28, 0, 0 }, rUL = { 50, 0, 6 },
			rLL = { -70, 0, 0 }, lUL = { 20, 0, -6 }, lLL = { -60, 0, 0 } }, { 0, -0.06, -0.04, 20 }, "out"),
		K(1.0, {}, nil, "io"),
	},
}
Mv.T8_Descent = (function()
	local c = table.clone(Mv.T3_MeteorDrop)
	c.dur = 1.1
	c.dmg = 1.8
	c.fx = "slam"
	return c
end)()
-- TT8 (08/12): Halo do Juizo — substitui o JudgmentArc (giro decorativo cujo unico acerto vinha DEPOIS do giro).
-- Duas voltas rapidas com a espada aberta na altura do peito; cada meia volta e um acerto em 360 graus, o arco
-- de luz acompanha a lamina (VFX "spin" + assinatura judgment) e a ultima volta termina num corte descendente pesado.
Mv.T8_HaloSpin = {
	dur = 1.0, hits = { { 0.16, 0.27 }, { 0.29, 0.4 }, { 0.42, 0.53 }, { 0.6, 0.72 } }, reach = 1.3, arc = 360, dmg = 0.62, weapon = "R",
	trail = { 0.12, 0.74 }, lunge = { 0.1, 0.56, 0.55 }, fx = "spin",
	keys = {
		K(0, {}),
		K(0.1, { S = { -10, -26, 0 }, C = { -8, -40, 0 }, rUA = { 26, -50, 64 }, rLA = { 30, 0, 0 }, lUA = { 30, 30, -14 }, lLA = { 90, 0, 0 },
			rUL = { 34, 0, 10 }, rLL = { -50, 0, 0 }, lUL = { 20, 0, -10 }, lLL = { -40, 0, 0 } }, { 0, -0.1, 0, 30 }, "out"),
		K(0.22, { S = { -6, 0, 0 }, C = { -8, 10, 0 }, rUA = { 28, 0, 64 }, rLA = { 22, 0, 0 }, lUA = { 30, 30, -14 }, lLA = { 90, 0, 0 },
			rUL = { 16, 0, 14 }, rLL = { -24, 0, 0 }, lUL = { 16, 0, -14 }, lLL = { -24, 0, 0 } }, { 0, -0.06, 0, -150 }, "lin"),
		K(0.34, { S = { -6, 0, 0 }, C = { -8, 10, 0 }, rUA = { 28, 0, 64 }, rLA = { 22, 0, 0 }, lUA = { 30, 30, -14 }, lLA = { 90, 0, 0 },
			rUL = { 16, 0, 14 }, rLL = { -24, 0, 0 }, lUL = { 16, 0, -14 }, lLL = { -24, 0, 0 } }, { 0, -0.04, 0, -330 }, "lin"),
		K(0.47, { S = { -6, 0, 0 }, C = { -8, 10, 0 }, rUA = { 34, 0, 64 }, rLA = { 22, 0, 0 }, lUA = { 30, 30, -14 }, lLA = { 90, 0, 0 },
			rUL = { 16, 0, 14 }, rLL = { -24, 0, 0 }, lUL = { 16, 0, -14 }, lLL = { -24, 0, 0 } }, { 0, -0.06, 0, -510 }, "lin"),
		K(0.56, { S = { 14, 0, 0 }, C = { 16, -6, 0 }, N = { -12, 0, 0 }, rUA = { 172, 0, 14 }, rLA = { 46, 0, 0 }, lUA = { 166, 0, -12 }, lLA = { 46, 0, 0 },
			rUL = { 30, 0, 6 }, rLL = { -50, 0, 0 }, lUL = { 10, 0, -6 }, lLL = { -30, 0, 0 } }, { 0, 0.04, 0, -640 }, "out"),
		K(0.68, { S = { -30, 0, 0 }, C = { -26, 6, 0 }, N = { 18, 0, 0 }, rUA = { 58, 10, 10 }, rLA = { 2, 0, 0 }, lUA = { 54, -8, 18 },
			rUL = { 60, 0, 10 }, rLL = { -100, 0, 0 }, lUL = { -10, 0, -10 }, lLL = { -60, 0, 0 } }, { 0, -0.22, -0.06, -720 }, "in"),
		K(1.0, {}, { 0, 0, 0, -720 }, "io"),
	},
}

Mv.T8_Charge = {
	dur = 0.95, hits = { { 0.4, 0.52 } }, reach = 1.25, arc = 140, dmg = 1.35, heavy = true, weapon = "R", trail = { 0.34, 0.56 },
	lunge = { 0.04, 0.48, 1.5 },
	keys = {
		K(0, {}),
		K(0.18, { S = { -28, 0, 0 }, C = { -14, -36, 0 }, rUA = { 20, -50, 70 }, rLA = { 50, 0, 0 }, lUA = { 30, -40, 10 }, lLA = { 70, 0, 0 }, rUL = { 50, 0, 6 },
			rLL = { -60, 0, 0 }, lUL = { -30, 0, -6 }, lLL = { -40, 0, 0 } }, { 0, -0.1, 0, -24 }, "out"),
		K(0.48, { S = { -22, 20, 0 }, C = { -18, 40, 0 }, rUA = { 30, 80, 50 }, rLA = { 10, 0, 0 }, lUA = { 40, 60, -10 }, lLA = { 30, 0, 0 }, rUL = { -20, 0, 6 },
			rLL = { -40, 0, 0 }, lUL = { 56, 0, -6 }, lLL = { -60, 0, 0 } }, { 0, -0.1, -0.04, 22 }, "out"),
		K(0.95, {}, nil, "io"),
	},
}

-- giros antigos sem pose em T: cotovelo dobrado e lamina inclinada (vale para inimigos e evolucoes)
for _, n in ipairs({ "Spin", "SpinRev", "SpinB", "PetalWaltz" }) do
	for _, k in ipairs(Mv[n].keys) do
		local r, l = k.p.RightUpperArm, k.p.LeftUpperArm
		if r and r[3] > 70 then
			k.p.RightUpperArm = { r[1] + 28, r[2], 64 }
			k.p.RightLowerArm = { 26, 0, 0 }
		end
		if l and l[3] < -60 then
			if n == "SpinB" then
				k.p.LeftUpperArm = { l[1] + 28, l[2], -64 }
				k.p.LeftLowerArm = { 26, 0, 0 }
			else
				-- braco livre recolhido junto ao peito (equilibrio), nao esticado
				k.p.LeftUpperArm = { 30, 30, -14 }
				k.p.LeftLowerArm = { 90, 0, 0 }
			end
		end
	end
end

-- Voo: golpes aereos proprios a partir da esgrima de cada forma, com as pernas em planeio (sem pisar),
-- sem salto e sem agachar a raiz (o personagem continua voando enquanto ataca)
local FLY_LEGS = { RightUpperLeg = { -8, 0, 2 }, RightLowerLeg = { -16, 0, 0 }, LeftUpperLeg = { -2, 0, -2 }, LeftLowerLeg = { -24, 0, 0 },
	RightFoot = { -25, 0, 0 }, LeftFoot = { -25, 0, 0 } }
local function flyify(src: string, name: string, extraYaw: number?)
	local mv = Mv[src]
	local c = table.clone(mv)
	c.jump = nil
	c.keys = {}
	for i, k in ipairs(mv.keys) do
		local p = {}
		for n, v in pairs(k.p) do
			if not n:find("Leg") and not n:find("Foot") then
				p[n] = v
			end
		end
		if i > 1 and i < #mv.keys then
			for n, v in pairs(FLY_LEGS) do
				p[n] = v
			end
		end
		local r = k.root
		local yaw = (if r then r[4] or 0 else 0)
		if extraYaw and i > 1 then
			yaw += extraYaw * (i - 1) / (#mv.keys - 1)
		end
		table.insert(c.keys, { t = k.t, e = k.e, p = p, root = { 0, 0, if r then r[3] else 0, yaw } })
	end
	c.fly = true
	Mv[name] = c
end
-- TT4: garras em voo (rasgos, parafuso e mergulho)
flyify("ClawRake", "F4_Rake")
flyify("T4_Frenzy", "F4_Frenzy")
flyify("ClawStorm", "F4_Barrel")
flyify("T4_TalonDive", "F4_Dive")
-- TT6: laminas duplas em voo
flyify("T6_AirX", "F6_Cross")
flyify("T6_Scissor", "F6_Scissor")
flyify("Flurry", "F6_Drill")
flyify("T6_FallX", "F6_Dive")
-- TT7: lanca em voo
flyify("T7_AirSweep", "F7_Sweep")
flyify("T7_TripleThrust", "F7_Pierce")
flyify("T7_Twirl", "F7_Wheel")
flyify("T7_Skewer", "F7_Lance")
-- TT8: espada do juizo em voo
flyify("T8_AirVerdict", "F8_Verdict")
flyify("T8_Sentence", "F8_Sentence")
flyify("T8_HaloSpin", "F8_Halo")
flyify("T8_Descent", "F8_Descent")


-- ===================== INIMIGOS: GOLPES PROPRIOS =====================
-- Cauda (E04 Ignivar, E10 Emperathor): o chicote passa a usar a ponta (Tail5); golpe vertical de cauda como martelo:
-- o corpo vira de costas, a cauda ergue (X negativo) e desaba (X positivo) na frente do alvo.
Mv.TailWhip.keys[3].p.Tail5 = { 0, -26, 0 }
Mv.TailSlam = {
	dur = 1.15, hits = { { 0.6, 0.74 } }, reach = 1.3, arc = 120, dmg = 1.4, heavy = true, weapon = "R", fx = "slam",
	keys = {
		K(0, {}),
		K(0.3, { C = { 10, 0, 0 }, S = { 8, 0, 0 }, rUA = { 20, 0, 40 }, lUA = { 20, 0, -40 }, rUL = { 30, 0, 8 }, rLL = { -50, 0, 0 },
			lUL = { 30, 0, -8 }, lLL = { -50, 0, 0 }, Tail1 = { -40, 0, 0 }, Tail2 = { -30, 0, 0 }, Tail3 = { -24, 0, 0 }, Tail4 = { -20, 0, 0 },
			Tail5 = { -16, 0, 0 } }, { 0, -0.05, 0, 180 }, "io"),
		K(0.62, { C = { -24, 0, 0 }, S = { -16, 0, 0 }, rUA = { 30, 0, 50 }, lUA = { 30, 0, -50 }, rUL = { 40, 0, 8 }, rLL = { -60, 0, 0 },
			lUL = { 20, 0, -8 }, lLL = { -30, 0, 0 }, Tail1 = { 34, 0, 0 }, Tail2 = { 28, 0, 0 }, Tail3 = { 22, 0, 0 }, Tail4 = { 18, 0, 0 },
			Tail5 = { 14, 0, 0 } }, { 0, -0.1, 0, 180 }, "in"),
		K(0.85, { C = { -16, 0, 0 }, rUA = { 20, 0, 40 }, lUA = { 20, 0, -40 }, Tail1 = { 22, 0, 0 }, Tail2 = { 12, 0, 0 } }, { 0, -0.08, 0, 180 }, "out"),
		K(1.15, {}, { 0, 0, 0, 360 }, "io"),
	},
}
-- Anti-aereo (E09 Garra do Abismo, E03 Colosso): salto alto que rasga o voador no ar e desce esmagando o chao
do
	local c = table.clone(Mv.LeapSlam)
	c.dur = 1.55
	c.jump = { 0.3, 1.02, 1.35 }
	c.lunge = { 0.3, 0.95, 0.5 }
	c.hits = { { 0.58, 0.72 }, { 1.0, 1.14 } }
	c.arc = 360
	c.fx = "slam"
	c.launch = nil
	Mv.AntiAirSlam = c
end
-- versoes aereas (sem pernas de apoio, sem salto) dos golpes de cada alado
flyify("Reap", "FA_Reap")
flyify("SpinRev", "FA_SpinRev", 0)
flyify("Rising", "FA_Rising")
flyify("TailWhip", "FA_TailWhip")
flyify("Cleave", "FA_Cleave")
flyify("Backhand", "FA_Backhand")
flyify("Spin", "FA_Spin")
flyify("Thrust", "FA_Thrust")
flyify("Overhead", "FA_Overhead")
flyify("DualCross", "FA_DualCross")
flyify("Fencer", "FA_Fencer")
flyify("T2_Lunge", "FA_Lunge")
flyify("T2_Riposte", "FA_Riposte")
flyify("T6_Scissor", "FA_Scissor")
for _, n in ipairs({ "FA_Reap", "FA_SpinRev", "FA_Rising", "FA_Cleave", "FA_Backhand", "FA_Spin", "FA_Thrust", "FA_Overhead",
	"FA_DualCross", "FA_Fencer", "FA_Lunge", "FA_Riposte", "FA_Scissor", "FA_TailWhip" }) do
	Mv[n].fx = Mv[n].fx or (if n:find("Thrust") or n:find("Fencer") or n:find("Lunge") then "thrust" elseif n:find("Spin") then "spin" else nil)
end

-- Golpes da mao esquerda (espelhos automaticos)
for _, n in ipairs({ "Cleave", "Backhand", "Thrust", "Rising", "ClawR", "Fencer" }) do
	local mv = M.mirror(Mv[n])
	Mv[(if n == "ClawR" then "ClawL" else n .. "_L")] = mv
end

-- ===================== GOLPES EXCLUSIVOS DOS INIMIGOS (biblioteca Meshy convertida) =====================
-- Rodada 08/12: cada inimigo ganhou golpes proprios vindos de clipes reais da biblioteca do Meshy (MeshyMoves),
-- nenhum compartilhado com as evolucoes do jogador nem entre inimigos.
do
	local ok, G = pcall(function()
		return require(script.Parent:WaitForChild("MeshyMoves", 10))
	end)
	if ok and type(G) == "table" then
		for name, mv in pairs(G) do
			Mv[name] = mv
		end
	end
end
-- cauda dos chefes (E04/E10): chicote proprio girando no sentido oposto ao TailWhip (que e golpe da evolucao TT5)
Mv.TailLash = M.mirror(Mv.TailWhip)
Mv.TailLash.weapon = "R"
flyify("TailLash", "FA_TailLash")
-- versoes aereas dos golpes exclusivos (pernas em planeio, sem pisar)
for src, dst in pairs({
	M_E04_GiroFoice = "FA_E04_Giro", M_E08_RitualDeAlmas = "FA_E08_Ritual", M_E10_TurbilhaoDuplo = "FA_E10_Turbilhao",
	M_E10_SentencaDupla = "FA_E10_Sentenca", M_E11_CorteLeve = "FA_E11_Corte", M_E12_TrindadeSerafica = "FA_E12_Trindade",
	M_E13_RajadaGemea = "FA_E13_Rajada", M_E14_EsgrimaDoGuardiao = "FA_E14_Esgrima", M_E15_JulgamentoSolar = "FA_E15_Julgamento",
}) do
	if Mv[src] then
		flyify(src, dst)
	end
end

-- ===================== HABILIDADES DAS EVOLUCOES (09/12) =====================
-- Poses-chave das habilidades (EvoAbilities). Sem janelas de acerto: o dano e decidido pelo servidor no quadro
-- de impacto de cada habilidade; estes clipes so dao a leitura corporal (preparo, ativacao, execucao, recuperacao).
do
	local HOLD_SWORD_BACK = { C = { -8, -40, 0 }, S = { -6, -16, 0 }, N = { 6, 30, 0 }, rUA = { -30, -20, 40 }, rLA = { 30, 0, 0 }, rH = { -30, 0, 0 },
		lUA = { 60, 30, -20 }, lLA = { 40, 0, 0 }, rUL = { 40, 0, 8 }, rLL = { -60, 0, 0 }, rF = { 20, 0, 0 }, lUL = { -18, 0, -8 }, lLL = { -24, 0, 0 }, lF = { 22, 0, 0 } }
	Mv.AB_ChargeHold = {
		dur = 3.1, weapon = "R", trail = { 0, 0 },
		keys = {
			K(0, {}),
			K(0.35, HOLD_SWORD_BACK, { 0, -0.08, 0.02, -24 }, "out"),
			K(1.6, mix(HOLD_SWORD_BACK, { C = { -10, -44, 0 }, rUA = { -36, -22, 44 } }), { 0, -0.09, 0.02, -26 }),
			K(3.1, mix(HOLD_SWORD_BACK, { C = { -12, -48, 0 }, rUA = { -42, -24, 46 }, Hd = { 4, 0, 0 } }), { 0, -0.1, 0.03, -28 }),
		},
	}
	Mv.AB_LungeStrike = {
		dur = 0.75, weapon = "R", trail = { 0.04, 0.4 },
		keys = {
			K(0, HOLD_SWORD_BACK, { 0, -0.1, 0.03, -28 }),
			K(0.18, { C = { -16, 38, 0 }, S = { -10, 14, 0 }, rUA = { 40, 96, 78 }, rLA = { 6, 0, 0 }, rH = { 0, 0, 14 }, lUA = { -20, 0, -50 }, lLA = { 20, 0, 0 },
				rUL = { 62, 0, 6 }, rLL = { -58, 0, 0 }, rF = { -4, 0, 0 }, lUL = { -36, 0, -6 }, lLL = { -16, 0, 0 } }, { 0, -0.14, -0.08, 22 }, "out"),
			K(0.42, { C = { -12, 30, 0 }, S = { -8, 10, 0 }, rUA = { 30, 90, 70 }, rLA = { 10, 0, 0 }, lUA = { -16, 0, -46 }, rUL = { 50, 0, 6 }, rLL = { -50, 0, 0 },
				lUL = { -26, 0, -6 } }, { 0, -0.12, -0.06, 16 }),
			K(0.75, {}, nil, "io"),
		},
	}
	-- 10/12: Energia das Petalas (TT1) — espada erguida ao ceu com o braco livre aberto em equilibrio; o corpo se arqueia
	-- e treme levemente conforme a energia cresce; a liberacao desce a espada num corte vertical apontando o alvo
	local PETAL_UP = { S = { 8, 0, 0 }, C = { 10, -6, 0 }, N = { -8, 0, 0 }, Hd = { -16, 0, 0 }, rUA = { 172, -8, 10 }, rLA = { 8, 0, 0 }, rH = { -82, 0, 0 },
		lUA = { 36, 24, -42 }, lLA = { 34, 0, 0 }, lH = { 0, 0, -10 }, rUL = { 12, 0, 10 }, rLL = { -14, 0, 0 }, rF = { 4, 0, 0 }, lUL = { -8, 0, -10 }, lLL = { -10, 0, 0 } }
	Mv.AB_PetalCharge = {
		upper = true, dur = 3.1, weapon = "R",
		keys = {
			K(0, {}),
			K(0.5, PETAL_UP, { 0, -0.03, 0, -8 }, "out"),
			K(1.6, mix(PETAL_UP, { C = { 13, -6, 0 }, Hd = { -20, 0, 0 }, lUA = { 44, 26, -48 } }), { 0, -0.04, 0, -8 }),
			K(2.6, mix(PETAL_UP, { S = { 11, 0, 0 }, C = { 16, -6, 0 }, Hd = { -24, 0, 0 }, rUA = { 176, -6, 8 }, rH = { -86, 0, 0 }, lUA = { 52, 28, -54 }, rUL = { 16, 0, 12 }, rLL = { -20, 0, 0 } }),
				{ 0, -0.06, 0.01, -8 }),
			K(3.1, mix(PETAL_UP, { S = { 14, 0, 0 }, C = { 20, -4, 0 }, Hd = { -26, 0, 0 }, rUA = { 182, -4, 6 }, rH = { -92, 0, 0 }, lUA = { 58, 30, -58 }, rUL = { 18, 0, 12 }, rLL = { -24, 0, 0 } }),
				{ 0, -0.07, 0.02, -6 }),
		},
	}
	Mv.AB_PetalRelease = {
		dur = 0.95, weapon = "R", trail = { 0.06, 0.42 },
		keys = {
			K(0, mix(PETAL_UP, { S = { 14, 0, 0 }, C = { 20, -4, 0 }, rUA = { 182, -4, 6 }, rH = { -92, 0, 0 } }), { 0, -0.07, 0.02, -6 }),
			K(0.1, mix(PETAL_UP, { S = { 20, 0, 0 }, C = { 26, -2, 0 }, rUA = { 192, -2, 6 }, rLA = { 4, 0, 0 }, rH = { -98, 0, 0 }, Hd = { -20, 0, 0 } }), { 0, -0.02, 0.04, -4 }, "out"),
			K(0.24, { S = { -22, 0, 0 }, C = { -24, 4, 0 }, N = { 12, 0, 0 }, rUA = { 74, -4, 12 }, rLA = { 6, 0, 0 }, rH = { -22, 0, 0 }, lUA = { -14, 0, -46 }, lLA = { 22, 0, 0 },
				rUL = { 52, 0, 8 }, rLL = { -60, 0, 0 }, rF = { 8, 0, 0 }, lUL = { -32, 0, -8 }, lLL = { -16, 0, 0 } }, { 0, -0.14, -0.07, 4 }, "out"),
			K(0.55, { S = { -18, 0, 0 }, C = { -18, 4, 0 }, rUA = { 62, -4, 14 }, rH = { -16, 0, 0 }, lUA = { -10, 0, -42 }, rUL = { 44, 0, 8 }, rLL = { -52, 0, 0 },
				lUL = { -26, 0, -8 } }, { 0, -0.12, -0.06, 4 }),
			K(0.95, {}, nil, "io"),
		},
	}
	-- 10/12: Evolucao da Energia das Petalas (TT2) — espada erguida com as DUAS maos acima da cabeca (laminas para o
	-- ceu), base firme e aberta; o corpo se arqueia cada vez mais enquanto a espada gigante se forma; no golpe o
	-- personagem sobe na ponta dos pes, arqueia para tras e desce a espada colossal num corte vertical ao chao
	local GRIP_UP = { S = { 4, 0, 0 }, C = { 6, 0, 0 }, N = { -10, 0, 0 }, Hd = { -14, 0, 0 }, rUA = { 158, -6, -28 }, rLA = { 14, 0, 28 }, rH = { -78, 0, 0 },
		lUA = { 158, 6, 34 }, lLA = { 14, 0, 0 }, lH = { -84, 0, 0 }, rUL = { 14, 0, 14 }, lUL = { -6, 0, -14 }, rLL = { -14, 0, 0 }, lLL = { -12, 0, 0 },
		rF = { 0, 0, -6 }, lF = { 0, 0, 6 } }
	Mv.AB_PetalGiantRaise = {
		upper = true, dur = 4.5, weapon = "R",
		keys = {
			K(0, {}),
			K(0.6, GRIP_UP, { 0, -0.04, 0, 0 }, "out"),
			K(2.0, mix(GRIP_UP, { S = { 5, 0, 0 }, C = { 8, 0, 0 }, Hd = { -18, 0, 0 }, rH = { -75, 0, 0 } }), { 0, -0.05, 0, 0 }),
			K(3.4, mix(GRIP_UP, { S = { 7, 0, 0 }, C = { 10, 0, 0 }, Hd = { -22, 0, 0 }, rH = { -72, 0, 0 }, rUL = { 20, 0, 16 }, lUL = { -10, 0, -16 }, rLL = { -22, 0, 0 }, lLL = { -18, 0, 0 } }),
				{ 0, -0.08, 0.01, 0 }),
			K(4.5, mix(GRIP_UP, { S = { 8, 0, 0 }, C = { 12, 0, 0 }, Hd = { -24, 0, 0 }, rH = { -70, 0, 0 }, rUL = { 22, 0, 16 }, lUL = { -12, 0, -16 }, rLL = { -26, 0, 0 },
				lLL = { -22, 0, 0 } }), { 0, -0.09, 0.02, 0 }),
		},
	}
	Mv.AB_PetalGiantSlash = {
		dur = 1.3, weapon = "R", trail = { 0.2, 0.5 },
		keys = {
			K(0, mix(GRIP_UP, { S = { 8, 0, 0 }, C = { 12, 0, 0 }, rH = { -70, 0, 0 } }), { 0, -0.09, 0.02, 0 }),
			K(0.24, mix(GRIP_UP, { S = { 14, 0, 0 }, C = { 18, 0, 0 }, Hd = { -18, 0, 0 }, rUA = { 170, -6, -28 }, lUA = { 170, 6, 34 }, rH = { -70, 0, 0 },
				rUL = { 4, 0, 10 }, lUL = { 4, 0, -10 }, rLL = { -4, 0, 0 }, lLL = { -4, 0, 0 } }), { 0, 0.06, 0.05, 0 }, "out"),
			K(0.38, { S = { -30, 0, 0 }, C = { -32, 0, 0 }, N = { 14, 0, 0 }, rUA = { 70, -6, -10 }, rLA = { 6, 0, 10 }, rH = { -30, 0, 0 }, lUA = { 70, 6, 30 }, lLA = { 6, 0, 0 },
				lH = { -30, 0, 0 }, rUL = { 60, 0, 10 }, rLL = { -70, 0, 0 }, rF = { 10, 0, 0 }, lUL = { -34, 0, -10 }, lLL = { -20, 0, 0 } }, { 0, -0.18, -0.08, 0 }, "in"),
			K(0.85, { S = { -26, 0, 0 }, C = { -26, 0, 0 }, N = { 10, 0, 0 }, rUA = { 62, -6, -10 }, rLA = { 6, 0, 10 }, rH = { -24, 0, 0 }, lUA = { 62, 6, 30 }, lH = { -24, 0, 0 },
				rUL = { 52, 0, 10 }, rLL = { -60, 0, 0 }, lUL = { -28, 0, -10 } }, { 0, -0.16, -0.07, 0 }),
			K(1.3, {}, nil, "io"),
		},
	}
	-- 10/12: Espadas de Sakura (TT2) — maestro: espada erguida ao ceu com a mao direita e a mao esquerda aberta para
	-- cima chamando as petalas do chao; no lancamento a espada aponta para o alvo como uma ordem
	local CONDUCT = { S = { 4, 0, 0 }, C = { 6, -8, 0 }, N = { -6, 8, 0 }, Hd = { -12, 0, 0 }, rUA = { 160, -8, 8 }, rLA = { 12, 0, 0 }, rH = { -86, 0, 0 },
		lUA = { 70, 30, -44 }, lLA = { 40, 0, 0 }, lH = { 0, 0, -30 }, rUL = { 14, 0, 12 }, lUL = { -8, 0, -12 }, rLL = { -14, 0, 0 }, lLL = { -12, 0, 0 } }
	Mv.AB_SakuraConduct = {
		upper = true, dur = 3.2, weapon = "R",
		keys = {
			K(0, {}),
			K(0.5, mix(CONDUCT, { lUA = { 30, 20, -30 }, lLA = { 30, 0, 0 } }), { 0, -0.05, 0, -6 }, "out"),
			K(1.2, CONDUCT, { 0, -0.03, 0, -6 }),
			K(2.4, mix(CONDUCT, { lUA = { 120, 30, -40 }, lLA = { 20, 0, 0 }, C = { 9, -8, 0 }, Hd = { -18, 0, 0 } }), { 0, -0.02, 0, -6 }),
			K(3.2, mix(CONDUCT, { lUA = { 140, 24, -36 }, lLA = { 14, 0, 0 }, C = { 11, -8, 0 }, Hd = { -20, 0, 0 } }), { 0, -0.02, 0, -6 }),
		},
	}
	Mv.AB_SakuraCommand = {
		dur = 1.5, weapon = "R", trail = { 0.05, 0.3 },
		keys = {
			K(0, mix(CONDUCT, { lUA = { 140, 24, -36 }, lLA = { 14, 0, 0 } }), { 0, -0.02, 0, -6 }),
			K(0.2, { S = { -10, 0, 0 }, C = { -8, 14, 0 }, N = { 6, -10, 0 }, rUA = { 88, -6, 6 }, rLA = { 4, 0, 0 }, rH = { -86, 0, 0 }, lUA = { -20, 0, -40 }, lLA = { 30, 0, 0 },
				rUL = { 44, 0, 8 }, rLL = { -50, 0, 0 }, lUL = { -26, 0, -8 }, lLL = { -14, 0, 0 } }, { 0, -0.1, -0.05, 14 }, "out"),
			K(1.0, { S = { -8, 0, 0 }, C = { -6, 12, 0 }, rUA = { 84, -6, 6 }, rLA = { 6, 0, 0 }, rH = { -84, 0, 0 }, lUA = { -16, 0, -38 }, lLA = { 30, 0, 0 },
				rUL = { 38, 0, 8 }, rLL = { -44, 0, 0 }, lUL = { -22, 0, -8 } }, { 0, -0.09, -0.04, 12 }),
			K(1.5, {}, nil, "io"),
		},
	}
	local RAISED = { S = { 10, 0, 0 }, C = { 12, 0, 0 }, N = { -10, 0, 0 }, Hd = { -12, 0, 0 }, rUA = { 168, -10, 8 }, rLA = { 12, 0, 0 }, rH = { 10, 0, 0 },
		lUA = { 160, 14, -14 }, lLA = { 24, 0, 0 }, rUL = { 6, 0, 8 }, lUL = { -4, 0, -8 }, rLL = { -6, 0, 0 }, lLL = { -6, 0, 0 } }
	Mv.AB_RaiseBoth = {
		dur = 2.5, weapon = "R",
		keys = {
			K(0, {}),
			K(0.5, RAISED, { 0, 0.02, 0, 0 }, "out"),
			K(2.5, mix(RAISED, { S = { 14, 0, 0 }, C = { 16, 0, 0 } }), { 0, 0.03, 0, 0 }),
		},
	}
	Mv.AB_ColossalSlash = {
		dur = 0.95, weapon = "R", trail = { 0.05, 0.4 },
		keys = {
			K(0, RAISED, { 0, 0.03, 0, 0 }),
			K(0.22, { S = { -24, 0, 0 }, C = { -26, 0, 0 }, N = { 10, 0, 0 }, rUA = { 60, -6, 10 }, rLA = { 6, 0, 0 }, rH = { -20, 0, 0 }, lUA = { 58, 10, -10 }, lLA = { 10, 0, 0 },
				rUL = { 56, 0, 8 }, rLL = { -66, 0, 0 }, rF = { 10, 0, 0 }, lUL = { -30, 0, -8 }, lLL = { -18, 0, 0 } }, { 0, -0.14, -0.06, 0 }, "out"),
			K(0.6, { S = { -20, 0, 0 }, C = { -20, 0, 0 }, rUA = { 50, -6, 12 }, lUA = { 46, 10, -12 }, rUL = { 48, 0, 8 }, rLL = { -56, 0, 0 }, lUL = { -24, 0, -8 } },
				{ 0, -0.12, -0.05, 0 }),
			K(0.95, {}, nil, "io"),
		},
	}
	local SUMMON = { C = { -4, 20, 0 }, lUA = { 95, 20, -10 }, lLA = { 6, 0, 0 }, lH = { -10, 0, 0 }, rUA = { 20, -20, 40 }, rLA = { 30, 0, 0 }, rUL = { 20, 0, 8 }, rLL = { -24, 0, 0 },
		lUL = { -8, 0, -8 }, N = { 4, -18, 0 } }
	Mv.AB_SummonPose = {
		dur = 2.2, weapon = "R",
		keys = { K(0, {}), K(0.35, SUMMON, { 0, -0.03, 0, 14 }, "out"), K(1.4, mix(SUMMON, { lUA = { 120, 20, -10 } }), { 0, -0.03, 0, 14 }), K(2.2, {}, nil, "io") },
	}
	Mv.AB_Crouch = {
		dur = 0.4, weapon = "R",
		keys = { K(0, {}), K(0.32, { S = { -18, 0, 0 }, C = { -12, 0, 0 }, rUA = { -30, 0, 30 }, lUA = { -30, 0, -30 }, rUL = { 60, 0, 8 }, rLL = { -95, 0, 0 },
			rF = { 30, 0, 0 }, lUL = { 60, 0, -8 }, lLL = { -95, 0, 0 }, lF = { 30, 0, 0 } }, { 0, -0.2, 0, 0 }, "out"), K(0.4, {}, { 0, -0.2, 0, 0 }) },
	}
	Mv.AB_LeapSlam = {
		dur = 1.45, weapon = "R", trail = { 0.7, 1.0 },
		keys = {
			K(0, mix(TUCK, { S = { 10, 0, 0 }, rUA = { 160, 0, 20 }, rLA = { 30, 0, 0 }, lUA = { 150, 0, -20 }, lLA = { 30, 0, 0 } }), nil, "out"),
			K(0.55, mix(TUCK, { S = { 14, 0, 0 }, C = { 10, 0, 0 }, rUA = { 175, 0, 10 }, rLA = { 20, 0, 0 }, lUA = { 165, 0, -10 }, lLA = { 20, 0, 0 } })),
			K(0.85, { S = { -30, 0, 0 }, C = { -24, 0, 0 }, rUA = { 40, 0, 14 }, rLA = { 8, 0, 0 }, lUA = { 36, 0, -14 }, rUL = { 70, 0, 10 }, rLL = { -100, 0, 0 },
				rF = { 30, 0, 0 }, lUL = { 30, 0, -10 }, lLL = { -110, 0, 0 }, lF = { 70, 0, 0 } }, { 0, -0.18, 0, 0 }, "in"),
			K(1.1, { S = { -26, 0, 0 }, C = { -20, 0, 0 }, rUA = { 36, 0, 14 }, lUA = { 34, 0, -14 }, rUL = { 64, 0, 10 }, rLL = { -94, 0, 0 }, rF = { 30, 0, 0 },
				lUL = { 26, 0, -10 }, lLL = { -100, 0, 0 }, lF = { 66, 0, 0 } }, { 0, -0.17, 0, 0 }),
			K(1.45, {}, nil, "io"),
		},
	}
	local PALM = { C = { -4, 24, 0 }, S = { -2, 8, 0 }, lUA = { 86, 18, -14 }, lLA = { 12, 0, 0 }, lH = { 0, 0, 60 }, rUA = { 10, -10, 30 }, rLA = { 30, 0, 0 },
		rUL = { 16, 0, 8 }, rLL = { -20, 0, 0 }, lUL = { -10, 0, -8 }, N = { 2, -16, 0 } }
	Mv.AB_PalmForm = {
		upper = true, dur = 1.6, weapon = "R",
		keys = { K(0, {}), K(0.3, PALM, { 0, -0.04, 0, 18 }, "out"), K(1.6, mix(PALM, { lUA = { 90, 20, -16 }, C = { -6, 30, 0 } }), { 0, -0.05, 0.02, 22 }) },
	}
	Mv.AB_Throw = {
		dur = 0.7, weapon = "R",
		keys = {
			K(0, mix(PALM, { lUA = { 40, 60, -60 }, lLA = { 70, 0, 0 }, C = { -6, 44, 0 } }), { 0, -0.05, 0.03, 30 }),
			K(0.16, { C = { -14, -30, 0 }, S = { -8, -10, 0 }, lUA = { 95, -10, -10 }, lLA = { 0, 0, 0 }, rUA = { -10, 0, 30 }, rUL = { -10, 0, 8 }, lUL = { 40, 0, -8 },
				lLL = { -36, 0, 0 } }, { 0, -0.07, -0.05, -24 }, "out"),
			K(0.7, {}, nil, "io"),
		},
	}
	local ORB1 = { C = { -4, 20, 0 }, rUA = { 70, 10, 20 }, rLA = { 50, 0, 0 }, rH = { 0, 0, -50 }, lUA = { 10, 0, -20 }, lLA = { 30, 0, 0 } }
	local ORB2 = { C = { -6, 0, 0 }, S = { -4, 0, 0 }, rUA = { 70, -30, 30 }, rLA = { 70, 0, 0 }, lUA = { 70, 30, -30 }, lLA = { 70, 0, 0 }, rUL = { 18, 0, 10 },
		rLL = { -24, 0, 0 }, lUL = { 18, 0, -10 }, lLL = { -24, 0, 0 } }
	Mv.AB_ClawOrb = {
		dur = 1.6, weapon = "C",
		keys = { K(0, {}), K(0.3, ORB1, { 0, -0.02, 0, 16 }, "out"), K(0.75, ORB1, { 0, -0.02, 0, 16 }), K(1.0, ORB2, { 0, -0.06, 0, 0 }, "io"),
			K(1.6, mix(ORB2, { rUA = { 80, -34, 34 }, lUA = { 80, 34, -34 } }), { 0, -0.08, 0, 0 }) },
	}
	-- 10/12: Chuva de Magma — garras em concha com a esfera no centro; depois a mao esquerda recua e empurra energia em
	-- tres pulsos (a direita sustenta a esfera no alto)
	local CUP = ORB2
	local HOLD_R = mix(ORB2, { rUA = { 120, -20, 20 }, rLA = { 40, 0, 0 }, rH = { 0, 0, -40 } })
	local PULL_L = { lUA = { 30, 40, -50 }, lLA = { 100, 0, 0 }, C = { -4, 18, 0 } }
	local PUSH_L = { lUA = { 100, -6, -10 }, lLA = { 6, 0, 0 }, C = { -8, -10, 0 } }
	Mv.AB_ClawOrbFeed = {
		upper = true, dur = 2.2, weapon = "C",
		keys = {
			K(0, {}),
			K(0.3, CUP, { 0, -0.06, 0, 0 }, "out"),
			K(1.0, mix(CUP, { rUA = { 84, -34, 34 }, lUA = { 84, 34, -34 } }), { 0, -0.08, 0, 0 }),
			K(1.12, mix(HOLD_R, PULL_L), { 0, -0.07, 0, 8 }, "out"),
			K(1.3, mix(HOLD_R, PUSH_L), { 0, -0.08, -0.03, -6 }, "out"),
			K(1.42, mix(HOLD_R, PULL_L), { 0, -0.07, 0, 8 }, "out"),
			K(1.6, mix(HOLD_R, PUSH_L), { 0, -0.08, -0.03, -6 }, "out"),
			K(1.72, mix(HOLD_R, PULL_L), { 0, -0.07, 0, 8 }, "out"),
			K(1.9, mix(HOLD_R, PUSH_L), { 0, -0.09, -0.04, -6 }, "out"),
			K(2.2, mix(HOLD_R, PUSH_L, { S = { 6, 0, 0 } }), { 0, -0.1, -0.02, 0 }),
		},
	}
	Mv.AB_ThrowUp = {
		dur = 0.75, weapon = "C",
		keys = {
			K(0, ORB2, { 0, -0.1, 0, 0 }),
			K(0.18, { S = { 16, 0, 0 }, C = { 18, 0, 0 }, N = { -16, 0, 0 }, Hd = { -14, 0, 0 }, rUA = { 175, -10, 12 }, rLA = { 4, 0, 0 }, lUA = { 175, 10, -12 }, lLA = { 4, 0, 0 },
				rUL = { -6, 0, 8 }, lUL = { -6, 0, -8 }, rF = { -20, 0, 0 }, lF = { -20, 0, 0 } }, { 0, 0.04, 0, 0 }, "out"),
			K(0.75, {}, nil, "io"),
		},
	}
	local RISE = { S = { 6, 0, 0 }, C = { 10, 0, 0 }, rUA = { -24, 0, 34 }, rLA = { 20, 0, 0 }, lUA = { -24, 0, -34 }, lLA = { 20, 0, 0 }, rUL = { -6, 0, 3 },
		lUL = { -6, 0, -3 }, rLL = { -10, 0, 0 }, lLL = { -14, 0, 0 }, rF = { -30, 0, 0 }, lF = { -30, 0, 0 } }
	Mv.AB_FlyRise = { dur = 1.3, weapon = "R", keys = { K(0, {}), K(0.3, RISE, nil, "out"), K(1.3, RISE) } }
	local POINT_UP = { S = { 8, 0, 0 }, C = { 8, 10, 0 }, N = { -14, 0, 0 }, Hd = { -12, 0, 0 }, rUA = { 172, 0, 10 }, rLA = { 4, 0, 0 }, lUA = { 20, 0, -30 }, lLA = { 30, 0, 0 },
		rUL = { 4, 0, 3 }, lUL = { -8, 0, -3 }, rLL = { -14, 0, 0 }, lLL = { -18, 0, 0 } }
	Mv.AB_SummonPoint = {
		dur = 1.55, weapon = "R",
		keys = { K(0, RISE), K(0.35, POINT_UP, nil, "out"), K(1.0, POINT_UP), K(1.25, mix(POINT_UP, { rUA = { 100, 0, 8 }, S = { -6, 0, 0 }, C = { -8, 0, 0 } }), nil, "out"),
			K(1.55, mix(POINT_UP, { rUA = { 96, 0, 8 }, S = { -6, 0, 0 }, C = { -8, 0, 0 } })) },
	}
	Mv.AB_TailWhip = {
		dur = 0.95, weapon = "R",
		keys = {
			K(0, {}),
			K(0.3, { C = { -4, 40, 0 }, S = { -4, 20, 0 }, H = { 0, 14, 0 }, rUA = { 20, 20, 40 }, rLA = { 40, 0, 0 }, lUA = { 30, 0, -40 }, rUL = { 20, 0, 8 },
				Tail1 = { 10, 30, 0 }, Tail2 = { 6, 34, 0 }, Tail3 = { 4, 30, 0 }, Tail4 = { 0, 26, 0 }, Tail5 = { 0, 20, 0 } }, { 0, -0.04, 0, 30 }, "out"),
			K(0.48, { C = { -6, -36, 0 }, S = { -4, -18, 0 }, H = { 0, -14, 0 }, rUA = { 30, -20, 40 }, lUA = { 20, 0, -50 }, lUL = { 24, 0, -8 }, lLL = { -26, 0, 0 },
				Tail1 = { -16, -44, 0 }, Tail2 = { -12, -40, 0 }, Tail3 = { -10, -30, 0 }, Tail4 = { -8, -20, 0 }, Tail5 = { -6, -10, 0 } }, { 0, -0.05, -0.02, -34 }, "out"),
			K(0.95, {}, nil, "io"),
		},
	}
	-- 10/12: Espinhos Negros — a cauda sobe e se curva sobre as costas (escorpiao) enquanto os espinhos se formam; o
	-- corpo gira e a cauda chicoteia por cima, disparando-os
	local COIL = { C = { 6, 0, 0 }, S = { 4, 0, 0 }, N = { -4, -10, 0 }, rUA = { 26, 10, 36 }, rLA = { 40, 0, 0 }, lUA = { 40, -10, -50 }, lLA = { 50, 0, 0 },
		rUL = { 22, 0, 10 }, rLL = { -26, 0, 0 }, lUL = { -10, 0, -10 }, lLL = { -16, 0, 0 },
		Tail1 = { -62, 0, 0 }, Tail2 = { -52, 0, 0 }, Tail3 = { -46, 0, 0 }, Tail4 = { -40, 0, 0 } }
	Mv.AB_TailSpikes = {
		dur = 1.35, weapon = "R",
		keys = {
			K(0, {}),
			K(0.45, COIL, { 0, -0.05, 0, 0 }, "out"),
			K(0.72, mix(COIL, { Tail1 = { -70, 0, 0 }, Tail2 = { -58, 0, 0 }, Tail3 = { -50, 0, 0 }, Tail4 = { -44, 0, 0 }, C = { 8, 6, 0 } }),
				{ 0, -0.06, 0, 4 }),
			K(0.86, { C = { -8, -30, 0 }, S = { -6, -14, 0 }, N = { 6, 10, 0 }, rUA = { 30, -20, 40 }, lUA = { 20, 0, -50 }, lUL = { 24, 0, -8 }, lLL = { -26, 0, 0 },
				Tail1 = { -10, -40, 0 }, Tail2 = { 6, -36, 0 }, Tail3 = { 10, -28, 0 }, Tail4 = { 10, -20, 0 }, Tail5 = { 8, -12, 0 } }, { 0, -0.05, -0.03, -28 }, "out"),
			K(1.35, {}, nil, "io"),
		},
	}
	-- 10/12: Fenda do Abismo — as duas laminas cortam em X no ar, as maos afastam como quem rasga um tecido, o corpo
	-- sustenta a fenda (bracos abertos), empurra quando as maos colossais puxam, estende o braco quando a mao captura
	-- o alvo e fecha o punho trazendo-o para dentro
	local TEAR_UP = { S = { 8, 0, 0 }, C = { 12, 0, 0 }, N = { -8, 0, 0 }, rUA = { 160, -20, 20 }, rLA = { 30, 0, 0 }, lUA = { 160, 20, -20 }, lLA = { 30, 0, 0 },
		rUL = { 16, 0, 10 }, lUL = { -8, 0, -10 }, rLL = { -18, 0, 0 }, lLL = { -12, 0, 0 } }
	local TEAR_X = { S = { -14, 0, 0 }, C = { -16, 0, 0 }, N = { 8, 0, 0 }, rUA = { 60, 30, -30 }, rLA = { 10, 0, 0 }, lUA = { 60, -30, 30 }, lLA = { 10, 0, 0 },
		rUL = { 40, 0, 10 }, rLL = { -50, 0, 0 }, lUL = { -20, 0, -10 }, lLL = { -16, 0, 0 } }
	local TEAR_OPEN = { S = { 4, 0, 0 }, C = { 6, 0, 0 }, N = { -6, 0, 0 }, rUA = { 90, -10, 70 }, rLA = { 20, 0, 0 }, lUA = { 90, 10, -70 }, lLA = { 20, 0, 0 },
		rUL = { 24, 0, 14 }, lUL = { -10, 0, -14 }, rLL = { -26, 0, 0 }, lLL = { -18, 0, 0 } }
	local REACH = { S = { -10, 0, 0 }, C = { -8, 20, 0 }, N = { 4, -10, 0 }, rUA = { 95, -10, 10 }, rLA = { 4, 0, 0 }, lUA = { 60, 10, -60 }, lLA = { 30, 0, 0 },
		rUL = { 36, 0, 10 }, rLL = { -40, 0, 0 }, lUL = { -18, 0, -10 } }
	local CLENCH = { S = { 6, 0, 0 }, C = { 8, -10, 0 }, rUA = { 50, -20, 30 }, rLA = { 100, 0, 0 }, lUA = { 70, 10, -60 }, lLA = { 30, 0, 0 },
		rUL = { 20, 0, 10 }, lUL = { -8, 0, -10 }, rLL = { -22, 0, 0 } }
	Mv.AB_RiftTear = {
		upper = false, dur = 5.0, weapon = "B", trail = { 0.3, 0.7 },
		keys = {
			K(0, {}),
			-- preparo de costas (gira o tronco para tras, laminas recolhidas, agachado) como na referencia
			K(0.4, { S = { -10, -40, 0 }, C = { -8, -55, 0 }, N = { 6, 50, 0 }, Hd = { 0, 25, 0 }, rUA = { -20, -40, 70 }, rLA = { 70, 0, 0 }, lUA = { 30, 40, -80 },
				lLA = { 60, 0, 0 }, rUL = { 50, 0, 14 }, rLL = { -60, 0, 0 }, lUL = { -10, 0, -14 }, lLL = { -30, 0, 0 } }, { 0, -0.14, 0.02, -40 }, "out"),
			-- corte horizontal explosivo: o corpo desenrola e as laminas varrem a frente
			K(0.52, { S = { -6, 40, 0 }, C = { -4, 55, 0 }, N = { 4, -30, 0 }, rUA = { 90, 70, 10 }, rLA = { 6, 0, 0 }, lUA = { 70, -50, 20 }, lLA = { 20, 0, 0 },
				rUL = { 40, 0, 10 }, rLL = { -46, 0, 0 }, lUL = { -24, 0, -10 }, lLL = { -18, 0, 0 } }, { 0, -0.1, -0.06, 40 }, "in"),
			K(0.85, mix(TEAR_OPEN, { C = { 4, 20, 0 } }), { 0, -0.06, 0, 10 }, "out"),
			K(1.7, mix(TEAR_OPEN, { rUA = { 100, -10, 76 }, lUA = { 100, 10, -76 }, C = { 10, 0, 0 } }), { 0, -0.07, 0, 0 }),
			K(2.7, mix(TEAR_OPEN, { rUA = { 80, -10, 90 }, lUA = { 80, 10, -90 }, rLA = { 10, 0, 0 }, lLA = { 10, 0, 0 }, C = { 14, 0, 0 } }), { 0, -0.09, 0, 0 }, "out"),
			K(3.6, mix(TEAR_OPEN, { rUA = { 84, -10, 92 }, lUA = { 84, 10, -92 } }), { 0, -0.09, 0, 0 }),
			K(3.9, REACH, { 0, -0.1, -0.06, 20 }, "out"),
			K(4.4, REACH, { 0, -0.1, -0.06, 20 }),
			K(4.6, CLENCH, { 0, -0.06, 0.03, 8 }, "out"),
			K(5.0, {}, nil, "io"),
		},
	}
	Mv.AB_Empower = {
		dur = 1.15, weapon = "R", trail = { 0.2, 0.5 },
		keys = {
			K(0, {}),
			K(0.28, { S = { 10, 0, 0 }, C = { 18, 0, 0 }, N = { -12, 0, 0 }, Hd = { -24, 0, 0 }, J = { -30, 0, 0 }, rUA = { 160, -20, 30 }, rLA = { 20, 0, 0 },
				lUA = { 30, 0, -70 }, lLA = { 60, 0, 0 }, rUL = { 20, 0, 12 }, lUL = { 10, 0, -12 }, rLL = { -24, 0, 0 }, lLL = { -18, 0, 0 } }, { 0, -0.04, 0, 0 }, "out"),
			K(0.65, { S = { 8, 0, 0 }, C = { 14, 0, 0 }, Hd = { -20, 0, 0 }, J = { -26, 0, 0 }, rUA = { 155, -20, 30 }, lUA = { 30, 0, -70 }, lLA = { 60, 0, 0 } },
				{ 0, -0.04, 0, 0 }),
			K(0.9, {}, nil, "io"),
		},
	}
	Mv.AB_RiftSlash = {
		dur = 0.85, weapon = "B", trail = { 0.12, 0.42 },
		keys = {
			K(0, {}),
			K(0.16, { S = { 12, 0, 0 }, C = { 14, 0, 0 }, rUA = { 170, -10, 20 }, rLA = { 10, 0, 0 }, lUA = { 170, 10, -20 }, lLA = { 10, 0, 0 } }, { 0, 0.02, 0.02, 0 }, "out"),
			K(0.36, { S = { -24, 0, 0 }, C = { -24, 0, 0 }, rUA = { 40, -10, 20 }, lUA = { 40, 10, -20 }, rUL = { 50, 0, 8 }, rLL = { -60, 0, 0 }, lUL = { -26, 0, -8 } },
				{ 0, -0.12, -0.05, 0 }, "out"),
			K(0.85, {}, nil, "io"),
		},
	}
	local IAIDO = { S = { -14, -24, 0 }, C = { -10, -20, 0 }, N = { 10, 30, 0 }, rUA = { 20, 60, 40 }, rLA = { 80, 0, 0 }, rH = { 0, 0, -30 }, lUA = { 10, 40, -20 },
		lLA = { 70, 0, 0 }, rUL = { 54, 0, 10 }, rLL = { -70, 0, 0 }, rF = { 16, 0, 0 }, lUL = { -20, 0, -12 }, lLL = { -40, 0, 0 }, lF = { 40, 0, 0 } }
	Mv.AB_Iaido = { dur = 1.0, weapon = "B", keys = { K(0, {}), K(0.35, IAIDO, { 0, -0.12, 0.02, -30 }, "out"), K(1.0, IAIDO, { 0, -0.13, 0.02, -32 }) } }
	do
		local keys = { K(0, IAIDO, { 0, -0.12, 0, -30 }) }
		local t = 0.08
		local flip = 1
		while t < 2.2 do
			table.insert(keys, K(t, { S = { -10, 30 * flip, 0 }, C = { -12, 40 * flip, 0 }, rUA = { 40 + 30 * flip, 90 * flip, 70 }, rLA = { 10, 0, 0 },
				lUA = { 40 - 30 * flip, 80 * flip, -70 }, lLA = { 10, 0, 0 }, rUL = { 40, 0, 10 }, rLL = { -50, 0, 0 }, lUL = { -20, 0, -10 }, lLL = { -30, 0, 0 } },
				{ 0, -0.1, -0.02, 30 * flip }, "out"))
			flip = -flip
			t += 0.11
		end
		table.insert(keys, K(2.3, IAIDO, { 0, -0.12, 0, -30 }))
		Mv.AB_PhantomCuts = { dur = 2.3, weapon = "B", trail = { 0, 2.3 }, keys = keys }
	end
	Mv.AB_Sheathe = {
		dur = 0.8, weapon = "B", trail = { 0.04, 0.24 },
		keys = {
			K(0, IAIDO, { 0, -0.12, 0, -30 }),
			K(0.2, { S = { -6, 40, 0 }, C = { -6, 50, 0 }, rUA = { 30, 100, 80 }, lUA = { 30, -100, -80 }, rUL = { 36, 0, 10 }, rLL = { -40, 0, 0 } }, { 0, -0.08, 0, 40 }, "out"),
			K(0.55, { S = { 4, 0, 0 }, rUA = { 0, 0, 20 }, rLA = { 40, 0, 0 }, lUA = { 0, 0, -20 }, lLA = { 40, 0, 0 }, N = { -6, 0, 0 } }, nil, "io"),
			K(0.8, {}, nil, "io"),
		},
	}
	local SPEAR_BACK = { S = { 14, 10, 0 }, C = { 16, 24, 0 }, N = { -6, -20, 0 }, rUA = { 140, -40, 60 }, rLA = { 40, 0, 0 }, rH = { -20, 0, 0 }, lUA = { 60, 0, -30 },
		lLA = { 20, 0, 0 }, rUL = { 20, 0, 8 }, rLL = { -40, 0, 0 }, lUL = { 40, 0, -8 }, lLL = { -70, 0, 0 }, rF = { -20, 0, 0 } }
	Mv.AB_SpearBackLeap = {
		dur = 1.25, weapon = "R",
		keys = { K(0, {}), K(0.25, mix(TUCK, SPEAR_BACK), { 0, 0, 0.02, 20 }, "out"), K(0.7, SPEAR_BACK, { 0, 0, 0, 24 }, "io"),
			K(1.25, mix(SPEAR_BACK, { rUA = { 150, -50, 70 }, C = { 18, 34, 0 } }), { 0, 0, 0, 30 }) },
	}
	Mv.AB_SpearThrow = {
		dur = 0.75, weapon = "R",
		keys = {
			K(0, mix(SPEAR_BACK, { rUA = { 150, -50, 70 }, C = { 18, 34, 0 } }), { 0, 0, 0, 30 }),
			K(0.16, { S = { -18, -20, 0 }, C = { -20, -30, 0 }, N = { 10, 20, 0 }, rUA = { 110, 20, 10 }, rLA = { 0, 0, 0 }, rH = { 20, 0, 0 }, lUA = { -10, 0, -50 },
				rUL = { -20, 0, 8 }, lUL = { 50, 0, -8 }, lLL = { -40, 0, 0 } }, { 0, -0.06, -0.06, -26 }, "out"),
			K(0.75, {}, nil, "io"),
		},
	}
	local SPEAR_UP = { S = { 12, 0, 0 }, C = { 14, 0, 0 }, N = { -14, 0, 0 }, Hd = { -16, 0, 0 }, rUA = { 170, -6, 14 }, rLA = { 8, 0, 0 }, rH = { 0, 0, 90 }, lUA = { 170, 6, -14 },
		lLA = { 8, 0, 0 }, rUL = { 6, 0, 10 }, lUL = { 6, 0, -10 }, rLL = { -8, 0, 0 }, lLL = { -8, 0, 0 } }
	-- 10/12: Lanca Celestial — lanca erguida acima da cabeca enquanto cresce em luz (o corpo arqueia levemente)
	Mv.AB_SpearCharge = {
		dur = 1.2, weapon = "R",
		keys = { K(0, {}), K(0.3, SPEAR_UP, { 0, 0.02, 0, 0 }, "out"), K(1.2, mix(SPEAR_UP, { S = { 14, 0, 0 }, C = { 16, 0, 0 } }), { 0, 0.03, 0, 0 }) },
	}
	Mv.AB_SpearRaise = {
		dur = 3.3, weapon = "R",
		keys = { K(0, {}), K(0.45, SPEAR_UP, { 0, 0.02, 0, 0 }, "out"), K(2.0, mix(SPEAR_UP, { S = { 16, 0, 0 }, C = { 18, 0, 0 } }), { 0, 0.03, 0, 0 }),
			K(2.3, mix(SPEAR_UP, { rUA = { 110, -6, 14 }, lUA = { 110, 6, -14 }, S = { -6, 0, 0 } }), { 0, -0.02, -0.02, 0 }, "out"),
			K(3.3, {}, nil, "io") },
	}
	-- Explosao da Aurora: ergue a lanca com as duas maos (carga com leve agachamento de forca) e golpeia em arco
	Mv.AB_AuroraRaise = {
		dur = 2.6, weapon = "R",
		keys = { K(0, {}), K(0.5, mix(SPEAR_UP, { rUL = { 18, 0, 10 }, lUL = { 18, 0, -10 }, rLL = { -26, 0, 0 }, lLL = { -26, 0, 0 } }), { 0, -0.06, 0, 0 }, "out"),
			K(1.4, mix(SPEAR_UP, { S = { 18, 0, 0 }, C = { 20, 0, 0 }, Hd = { -24, 0, 0 } }), { 0, 0.02, 0, 0 }, "io"),
			K(2.6, mix(SPEAR_UP, { S = { 22, 0, 0 }, C = { 22, 0, 0 }, Hd = { -26, 0, 0 } }), { 0, 0.03, 0, 0 }) },
	}
	Mv.AB_AuroraStrike = {
		dur = 1.5, weapon = "R", trail = { 0.0, 0.4 },
		keys = { K(0, mix(SPEAR_UP, { S = { 22, 0, 0 }, C = { 22, 0, 0 } }), { 0, 0.03, 0, 0 }),
			K(0.3, mix(SPEAR_UP, { S = { -24, 0, 0 }, C = { -18, 0, 0 }, N = { 6, 0, 0 }, Hd = { 8, 0, 0 }, rUA = { 70, -6, 14 }, lUA = { 70, 6, -14 },
				rUL = { 46, 0, 8 }, rLL = { -56, 0, 0 }, lUL = { -22, 0, -8 }, lLL = { -12, 0, 0 } }), { 0, -0.1, -0.04, 0 }, "in"),
			K(0.9, mix(SPEAR_UP, { S = { -20, 0, 0 }, C = { -16, 0, 0 }, rUA = { 64, -6, 14 }, lUA = { 64, 6, -14 },
				rUL = { 44, 0, 8 }, rLL = { -54, 0, 0 }, lUL = { -20, 0, -8 }, lLL = { -12, 0, 0 } }), { 0, -0.1, -0.04, 0 }),
			K(1.5, {}, nil, "io") },
	}
	Mv.AB_UltStrike = {
		dur = 0.8, weapon = "R", trail = { 0.08, 0.4 },
		keys = {
			K(0, { S = { -16, 0, 0 }, C = { -14, -20, 0 }, rUA = { -20, 30, 40 }, rLA = { 40, 0, 0 }, rUL = { 50, 0, 8 }, rLL = { -70, 0, 0 } }, { 0, -0.1, 0, -20 }),
			K(0.24, { S = { 16, 0, 0 }, C = { 18, 20, 0 }, N = { -14, 0, 0 }, rUA = { 170, -20, 20 }, rLA = { 6, 0, 0 }, lUA = { 30, 0, -50 }, rUL = { -10, 0, 8 },
				lUL = { 30, 0, -8 }, lLL = { -30, 0, 0 } }, { 0, 0.04, -0.06, 16 }, "out"),
			K(0.8, {}, nil, "io"),
		},
	}
	local HAND_UP = { S = { 8, 0, 0 }, C = { 10, -10, 0 }, N = { -16, 0, 0 }, Hd = { -14, 0, 0 }, lUA = { 165, 10, -20 }, lLA = { 6, 0, 0 }, lH = { 0, 0, 0 },
		rUA = { 10, -10, 30 }, rLA = { 30, 0, 0 }, rUL = { 4, 0, 4 }, lUL = { -4, 0, -4 }, rLL = { -12, 0, 0 }, lLL = { -16, 0, 0 } }
	Mv.AB_HandRaise = { dur = 2.0, weapon = "R", keys = { K(0, {}), K(0.45, HAND_UP, nil, "out"), K(2.0, mix(HAND_UP, { lUA = { 170, 10, -16 } })) } }
	-- mao estendida para a frente, apontando para a Lua (a energia sai da palma); no fim um empurrao seco que a explode
	local HAND_PUSH = { S = { 12, 0, 0 }, C = { 16, -18, 0 }, N = { -8, 10, 0 }, Hd = { -6, 8, 0 }, lUA = { 92, 6, -8 }, lLA = { 6, 0, 0 },
		lH = { 0, 0, 0 }, rUA = { 6, -10, 32 }, rLA = { 36, 0, 0 }, rUL = { -8, 0, 4 }, lUL = { 22, 0, -4 }, rLL = { -6, 0, 0 }, lLL = { -26, 0, 0 } }
	local HAND_THRUST = mix(HAND_PUSH, { S = { 20, 0, 0 }, C = { 24, -22, 0 }, lUA = { 96, 4, -4 }, lLA = { 0, 0, 0 }, N = { -14, 12, 0 } })
	Mv.AB_HandPush = { dur = 4.4, weapon = "R", keys = { K(0, {}), K(0.5, HAND_PUSH, nil, "out"), K(2.4, mix(HAND_PUSH, { lUA = { 90, 8, -10 } })),
		K(3.2, mix(HAND_PUSH, { lUA = { 88, 6, -8 }, lLA = { 14, 0, 0 }, S = { 8, 0, 0 } }), nil, "io"), K(3.42, HAND_THRUST, nil, "out"), K(4.4, HAND_THRUST) } }
	-- Fenda do Abismo: o personagem rasga o ar com as laminas e estende a mao, como quem chama a entidade do outro lado
	Mv.AB_AbyssCall = { dur = 2.3, weapon = "B", keys = { K(0, {}),
		K(0.35, { S = { -8, 24, 0 }, C = { -10, 34, 0 }, N = { 4, -20, 0 }, lUA = { 30, 30, -60 }, lLA = { 70, 0, 0 }, rUA = { 40, -20, 60 }, rLA = { 50, 0, 0 },
			rUL = { 30, 0, 8 }, rLL = { -40, 0, 0 }, lUL = { -10, 0, -8 }, lLL = { -20, 0, 0 } }, nil, "out"),
		K(0.8, HAND_PUSH, nil, "out"), K(1.8, mix(HAND_PUSH, { lUA = { 96, 6, -6 }, lLA = { 0, 0, 0 } })), K(2.3, {}, nil, "io") } }
	Mv.AB_HandClose = {
		dur = 0.8, weapon = "R",
		keys = { K(0, HAND_UP), K(0.2, mix(HAND_UP, { lUA = { 120, 10, -24 }, lLA = { 50, 0, 0 }, S = { -6, 0, 0 }, C = { -8, -10, 0 } }), nil, "out"),
			K(0.8, mix(HAND_UP, { lUA = { 90, 10, -24 }, lLA = { 60, 0, 0 }, S = { -8, 0, 0 } })) },
	}
	Mv.AB_Land = {
		dur = 0.55, weapon = "R",
		keys = { K(0, { S = { -16, 0, 0 }, rUL = { 50, 0, 10 }, rLL = { -80, 0, 0 }, rF = { 30, 0, 0 }, lUL = { 40, 0, -10 }, lLL = { -70, 0, 0 }, lF = { 30, 0, 0 } }, { 0, -0.14, 0, 0 }),
			K(0.55, {}, nil, "io") },
	}
end

-- ===================== AMOSTRAGEM =====================
local function ease(e: string?, a: number): number
	if e == "lin" then
		return a
	elseif e == "out" then
		return 1 - (1 - a) * (1 - a) * (1 - a)
	elseif e == "in" then
		return a * a * a
	end
	return a * a * (3 - 2 * a)
end

-- Retorna (pose: {bone -> {x,y,z}}, root: {x,y,z,yaw}) no tempo t
function M.sample(mv: Move, t: number, out: { [string]: Vec }): Vec
	local keys = mv.keys
	t = math.clamp(t, 0, mv.dur)
	local i = 1
	while i < #keys and keys[i + 1].t < t do
		i += 1
	end
	local a, b = keys[i], keys[math.min(i + 1, #keys)]
	local span = b.t - a.t
	local f = if span > 1e-4 then ease(b.e, math.clamp((t - a.t) / span, 0, 1)) else 1
	for n, v in pairs(a.p) do
		local w = b.p[n] or Z
		out[n] = { v[1] + (w[1] - v[1]) * f, v[2] + (w[2] - v[2]) * f, v[3] + (w[3] - v[3]) * f }
	end
	for n, w in pairs(b.p) do
		if not a.p[n] then
			out[n] = { w[1] * f, w[2] * f, w[3] * f }
		end
	end
	local ra, rb = a.root or { 0, 0, 0, 0 }, b.root or { 0, 0, 0, 0 }
	return {
		ra[1] + (rb[1] - ra[1]) * f, ra[2] + (rb[2] - ra[2]) * f, ra[3] + (rb[3] - ra[3]) * f,
		(ra[4] or 0) + ((rb[4] or 0) - (ra[4] or 0)) * f,
	}
end

-- Janela de acerto ativa?
function M.hitIndexAt(mv: Move, t0: number, t1: number): number?
	if not mv.hits then
		return nil
	end
	for i, h in ipairs(mv.hits) do
		if t1 >= h[1] and t0 <= h[2] then
			return i
		end
	end
	return nil
end

-- ===================== ESGRIMA PROPRIA DO VULCAO (15/12, pedido do criador) =====================
-- E01 Ticao Rachado: brigao de brasa, baixo e nervoso. Golpes curtos que saem da guarda sem preparacao longa
-- (cutucada, rasteira no tornozelo, gancho girando, tranco para cima), encadeados sem pausa.
Mv.E01_Jab = {
	dur = 0.5, hits = { { 0.16, 0.26 } }, reach = 1.15, arc = 50, dmg = 0.7, weapon = "R", trail = { 0.12, 0.28 }, fx = "thrust",
	lunge = { 0.12, 0.24, 0.32 },
	keys = {
		K(0, { C = { -6, -10, 0 }, rUA = { 30, -20, 30 }, rLA = { 70, 0, 0 } }),
		K(0.12, { C = { -4, -26, 0 }, S = { 2, -8, 0 }, rUA = { 10, -30, 34 }, rLA = { 110, 0, 0 }, lUA = { 40, 0, -20 }, lLA = { 70, 0, 0 },
			rUL = { 26, 0, 6 }, rLL = { -40, 0, 0 } }, { 0, -0.06, 0.02, -14 }, "io"),
		K(0.22, { C = { -18, 16, 0 }, S = { -8, 6, 0 }, rUA = { 88, 4, 10 }, rLA = { 4, 0, 0 }, rH = { -30, 0, 0 }, lUA = { -20, 0, -40 },
			lLA = { 40, 0, 0 }, rUL = { 44, 0, 6 }, rLL = { -44, 0, 0 }, lUL = { -24, 0, -6 } }, { 0, -0.1, -0.05, 10 }, "out"),
		K(0.5, { C = { -6, -10, 0 }, rUA = { 30, -20, 30 }, rLA = { 70, 0, 0 } }, nil, "io"),
	},
}
Mv.E01_Sweep = {
	dur = 0.62, hits = { { 0.22, 0.34 } }, reach = 1.05, arc = 170, dmg = 0.85, weapon = "R", trail = { 0.18, 0.38 },
	lunge = { 0.18, 0.32, 0.16 },
	keys = {
		K(0, {}),
		K(0.16, { S = { -20, -40, 0 }, C = { -16, -36, 0 }, rUA = { -10, -60, 70 }, rLA = { 30, 0, 0 }, rH = { 0, 0, -30 }, lUA = { 30, 0, -30 },
			lLA = { 60, 0, 0 }, rUL = { 50, 0, 18 }, rLL = { -80, 0, 0 }, lUL = { 40, 0, -18 }, lLL = { -70, 0, 0 } }, { 0, -0.2, 0, -22 }, "io"),
		K(0.3, { S = { -28, 40, 0 }, C = { -22, 40, 0 }, rUA = { 20, 80, 70 }, rLA = { 6, 0, 0 }, rH = { 0, 0, 20 }, lUA = { -20, 0, -50 },
			rUL = { 60, 0, 18 }, rLL = { -90, 0, 0 }, lUL = { 30, 0, -24 }, lLL = { -60, 0, 0 } }, { 0, -0.26, -0.02, 26 }, "out"),
		K(0.62, {}, nil, "io"),
	},
}
Mv.E01_Hook = {
	dur = 0.6, hits = { { 0.24, 0.34 } }, reach = 0.95, arc = 150, dmg = 0.95, weapon = "R", trail = { 0.2, 0.38 }, fx = "spin",
	lunge = { 0.2, 0.32, 0.2 },
	keys = {
		K(0, { C = { -10, 30, 0 }, rUA = { 40, 90, 70 }, rLA = { 20, 0, 0 } }),
		K(0.18, { C = { -6, 60, 0 }, S = { -4, 24, 0 }, rUA = { 30, 110, 70 }, rLA = { 40, 0, 0 }, rH = { 0, 0, 30 }, lUA = { 30, 0, -30 },
			lLA = { 50, 0, 0 }, lUL = { 24, 0, -6 }, lLL = { -30, 0, 0 } }, { 0, -0.04, 0, 40 }, "io"),
		K(0.32, { C = { -8, -50, 0 }, S = { -4, -20, 0 }, rUA = { 8, 60, 88 }, rLA = { 4, 0, 0 }, rH = { 0, 0, -20 }, lUA = { 0, 0, -50 },
			rUL = { -14, 0, 8 }, lUL = { 30, 0, -6 }, lLL = { -30, 0, 0 } }, { 0, -0.05, -0.03, -60 }, "out"),
		K(0.6, {}, { 0, 0, 0, 0 }, "io"),
	},
}
Mv.E01_Popper = {
	dur = 0.68, hits = { { 0.24, 0.34 } }, reach = 1.0, arc = 90, dmg = 1.1, launch = true, weapon = "R", trail = { 0.18, 0.4 }, fx = "rise",
	keys = {
		K(0, {}),
		K(0.18, { S = { -26, 10, 0 }, C = { -20, 16, 0 }, rUA = { -30, 20, 20 }, rLA = { 40, 0, 0 }, rH = { 0, 0, 10 }, lUA = { 30, 0, -20 },
			rUL = { 50, 0, 8 }, rLL = { -80, 0, 0 }, lUL = { 50, 0, -8 }, lLL = { -80, 0, 0 } }, { 0, -0.2, 0, 12 }, "io"),
		K(0.32, { S = { 14, -10, 0 }, C = { 16, -18, 0 }, N = { -14, 0, 0 }, rUA = { 150, -10, 24 }, rLA = { 6, 0, 0 }, lUA = { -10, 0, -50 },
			rUL = { -6, 0, 6 }, lUL = { 10, 0, -6 }, rF = { 30, 0, 0 } }, { 0, 0.08, 0, -10 }, "out"),
		K(0.68, {}, nil, "io"),
	},
}

-- E02 Brutamontes: PESO E IMPULSO. O machado nunca para: cada golpe termina onde o proximo comeca (o arrasto
-- sobe, a ombrada carrega o machado atras do corpo, a roda gira com o embalo e o golpe final desce com tudo).
Mv.E02_Drag = {
	dur = 0.85, hits = { { 0.36, 0.48 } }, reach = 1.0, arc = 120, dmg = 1.1, heavy = true, weapon = "R", trail = { 0.3, 0.52 }, fx = "rise",
	lunge = { 0.3, 0.46, 0.25 },
	keys = {
		K(0, {}),
		K(0.3, { S = { -24, -30, 0 }, C = { -20, -34, 0 }, rUA = { -40, -30, 40 }, rLA = { 20, 0, 0 }, rH = { 0, 0, -20 }, lUA = { 20, 0, -30 },
			lLA = { 50, 0, 0 }, rUL = { 40, 0, 10 }, rLL = { -60, 0, 0 }, lUL = { 10, 0, -10 }, lLL = { -30, 0, 0 } }, { 0, -0.14, 0.03, -24 }, "io"),
		K(0.46, { S = { 6, 24, 0 }, C = { 10, 30, 0 }, N = { -8, 0, 0 }, rUA = { 140, 50, 40 }, rLA = { 10, 0, 0 }, rH = { 0, 0, 20 },
			lUA = { 10, 0, -50 }, rUL = { 0, 0, 8 }, lUL = { 30, 0, -8 }, lLL = { -30, 0, 0 } }, { 0, 0.02, -0.04, 20 }, "out"),
		K(0.85, { C = { 4, 24, 0 }, rUA = { 120, 40, 40 }, rLA = { 20, 0, 0 } }, nil, "io"),
	},
}
Mv.E02_Shoulder = {
	dur = 0.72, hits = { { 0.24, 0.36 } }, reach = 0.75, arc = 90, dmg = 0.9, heavy = true, weapon = "R", fx = "thrust",
	lunge = { 0.16, 0.36, 0.8 },
	keys = {
		K(0, { C = { 4, 24, 0 }, rUA = { 120, 40, 40 }, rLA = { 20, 0, 0 } }),
		K(0.16, { S = { -16, 40, 0 }, C = { -14, 44, 0 }, lUA = { 30, 0, -10 }, lLA = { 100, 0, 0 }, rUA = { -40, -10, 30 }, rLA = { 40, 0, 0 },
			rUL = { 30, 0, 6 }, rLL = { -40, 0, 0 } }, { 0, -0.1, 0.02, 40 }, "io"),
		K(0.32, { S = { -26, 50, 0 }, C = { -22, 50, 0 }, N = { 10, 0, 0 }, lUA = { 50, 0, -30 }, lLA = { 110, 0, 0 }, rUA = { -50, -10, 40 },
			rLA = { 30, 0, 0 }, lUL = { 50, 0, -6 }, lLL = { -60, 0, 0 }, rUL = { -26, 0, 6 } }, { 0, -0.14, -0.06, 50 }, "out"),
		K(0.72, { rUA = { -20, -20, 40 }, rLA = { 40, 0, 0 } }, nil, "io"),
	},
}
Mv.E02_Wheel = {
	dur = 1.3, hits = { { 0.42, 0.62 }, { 0.7, 0.92 } }, reach = 1.1, arc = 360, dmg = 0.8, heavy = true, weapon = "R", trail = { 0.36, 0.96 }, fx = "spin",
	lunge = { 0.4, 0.92, 0.3 },
	keys = {
		K(0, { rUA = { -20, -20, 40 }, rLA = { 40, 0, 0 } }),
		K(0.36, { S = { -10, -50, 0 }, C = { -10, -50, 0 }, rUA = { -10, -60, 80 }, rLA = { 20, 0, 0 }, lUA = { 40, -30, -40 }, lLA = { 60, 0, 0 },
			rUL = { 30, 0, 14 }, rLL = { -50, 0, 0 }, lUL = { 30, 0, -14 }, lLL = { -50, 0, 0 } }, { 0, -0.12, 0, 40 }, "io"),
		K(0.62, { C = { -16, 10, 0 }, rUA = { 6, 0, 84 }, rLA = { 0, 0, 0 }, lUA = { 50, 30, -30 }, lLA = { 40, 0, 0 }, rUL = { 14, 0, 16 },
			lUL = { 14, 0, -16 }, rLL = { -30, 0, 0 }, lLL = { -30, 0, 0 } }, { 0, -0.1, 0, -150 }, "lin"),
		K(0.92, { C = { -16, 20, 0 }, rUA = { 6, 10, 84 }, lUA = { 50, 30, -30 }, rUL = { 20, 0, 16 }, lUL = { 20, 0, -16 },
			rLL = { -40, 0, 0 }, lLL = { -40, 0, 0 } }, { 0, -0.12, 0, -300 }, "out"),
		K(1.3, {}, { 0, 0, 0, -360 }, "io"),
	},
}

-- E03 Colosso: postura de arqueiro (arco na mao esquerda, mao direita puxa a corda ate o rosto e solta)
Mv.E03_BowDraw = {
	dur = 1.5, weapon = "R",
	keys = {
		K(0, {}),
		K(0.35, { C = { 0, 55, 0 }, S = { 0, 20, 0 }, N = { 0, -50, 0 }, lUA = { 88, 0, -8 }, lLA = { 4, 0, 0 }, rUA = { 85, 60, 20 }, rLA = { 110, 0, 0 },
			rUL = { 10, 0, 16 }, lUL = { -10, 0, -16 }, rLL = { -14, 0, 0 } }, { 0, -0.05, 0, 40 }, "io"),
		K(1.0, { C = { -4, 62, 0 }, S = { 0, 24, 0 }, N = { 0, -58, 0 }, lUA = { 90, 0, -6 }, lLA = { 0, 0, 0 }, rUA = { 82, 78, 28 }, rLA = { 140, 0, 0 },
			rUL = { 12, 0, 16 }, lUL = { -12, 0, -16 }, rLL = { -16, 0, 0 } }, { 0, -0.07, 0, 44 }, "io"),
		K(1.1, { C = { -2, 55, 0 }, N = { 0, -55, 0 }, lUA = { 90, 0, -6 }, rUA = { 60, 100, 60 }, rLA = { 30, 0, 0 } }, { 0, -0.05, 0.02, 40 }, "out"),
		K(1.5, {}, nil, "io"),
	},
}

return M
