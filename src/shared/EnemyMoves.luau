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

-- Golpes da mao esquerda (espelhos automaticos)
for _, n in ipairs({ "Cleave", "Backhand", "Thrust", "Rising", "ClawR", "Fencer" }) do
	local mv = M.mirror(Mv[n])
	Mv[(if n == "ClawR" then "ClawL" else n .. "_L")] = mv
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

return M
