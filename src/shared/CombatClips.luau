-- CombatClips V41: animacoes de combate por KEYFRAMES (Catmull-Rom) para o rig articulado completo:
-- Raiz(pelve) | Cintura | Pescoco | Ombros | Pulsos | Quadris | Arma.
-- Bracos/pernas sao descritos por DIRECAO (yaw, pitch) + torcao, o que gera arcos de golpe limpos:
--   yaw 0 = frente (-Z) | yaw +90 = para fora (lado do proprio membro) | yaw negativo = cruzando o corpo
--   pitch -90 = pendurado | 0 = horizontal | +90 = para cima
-- Marcadores (markers) disparam VFX/sons exatamente no quadro do golpe.
local CombatClips = {}

local rad = math.rad

-- Rotacao que leva o membro em repouso (-Y) para a direcao (yaw, pitch) + torcao ao redor do proprio eixo
local DOWN = Vector3.new(0, -1, 0)
local function limbCF(yawDeg, pitchDeg, twistDeg, mirror)
	local yaw = rad(yawDeg) * (if mirror then -1 else 1)
	local pitch = rad(pitchDeg)
	local d = Vector3.new(math.sin(yaw) * math.cos(pitch), math.sin(pitch), -math.cos(yaw) * math.cos(pitch))
	local axis = DOWN:Cross(d)
	local rot
	if axis.Magnitude < 1e-4 then
		rot = if DOWN:Dot(d) > 0 then CFrame.identity else CFrame.Angles(math.pi, 0, 0)
	else
		local ang = math.acos(math.clamp(DOWN:Dot(d), -1, 1))
		rot = CFrame.fromAxisAngle(axis.Unit, ang)
	end
	return rot * CFrame.Angles(0, rad(twistDeg or 0) * (if mirror then -1 else 1), 0)
end
CombatClips.limbCF = limbCF

local function eulerCF(v, mirrorX)
	if not v then
		return CFrame.identity
	end
	local s = if mirrorX then -1 else 1
	return CFrame.new((v.x or 0) * s, v.y or 0, v.z or 0) * CFrame.Angles(rad(v.rx or 0), rad(v.ry or 0) * s, rad(v.rz or 0) * s)
end

-- Catmull-Rom escalar
local function cr(p0, p1, p2, p3, t)
	local t2, t3 = t * t, t * t * t
	return 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)
end

local LIMB_FIELDS = { "yaw", "pitch", "twist" }
local EULER_FIELDS = { "x", "y", "z", "rx", "ry", "rz" }
local LIMBS = { RS = true, LS = true, RH = true, LH = true }
local JOINTS = { "R", "W", "N", "RS", "LS", "RW", "LW", "RH", "LH", "WR", "WL" }
local DEFAULT_LIMB = {
	RS = { yaw = 10, pitch = -80, twist = 0 },
	LS = { yaw = 10, pitch = -80, twist = 0 },
	RH = { yaw = 4, pitch = -90, twist = 0 },
	LH = { yaw = 4, pitch = -90, twist = 0 },
}

local function field(key, joint, f)
	local j = key[joint]
	if j and j[f] ~= nil then
		return j[f]
	end
	if LIMBS[joint] then
		return DEFAULT_LIMB[joint][f]
	end
	return 0
end

local function easeWarp(t, kind)
	if kind == "out" then
		return 1 - (1 - t) ^ 2.2
	elseif kind == "in" then
		return t ^ 2.2
	elseif kind == "snap" then
		return 1 - (1 - t) ^ 4
	elseif kind == "hold" then
		return 0
	end
	return t
end

-- Avalia o clip no tempo 'time' (segundos). Retorna tabela de CFrames por junta do animador.
function CombatClips.evaluate(clip, time)
	local keys = clip.keys
	local n = #keys
	time = math.clamp(time, 0, clip.duration)
	local i = 1
	while i < n - 1 and keys[i + 1].t <= time do
		i += 1
	end
	local k1, k2 = keys[i], keys[math.min(i + 1, n)]
	local k0, k3 = keys[math.max(i - 1, 1)], keys[math.min(i + 2, n)]
	local span = math.max(1e-4, k2.t - k1.t)
	local u = math.clamp((time - k1.t) / span, 0, 1)
	u = easeWarp(u, k2.ease)
	local out = {}
	for _, j in ipairs(JOINTS) do
		if LIMBS[j] then
			local v = {}
			for _, f in ipairs(LIMB_FIELDS) do
				v[f] = cr(field(k0, j, f), field(k1, j, f), field(k2, j, f), field(k3, j, f), u)
			end
			out[j] = v
		else
			local v = {}
			for _, f in ipairs(EULER_FIELDS) do
				v[f] = cr(field(k0, j, f), field(k1, j, f), field(k2, j, f), field(k3, j, f), u)
			end
			out[j] = v
		end
	end
	return {
		RootJoint = eulerCF(out.R),
		Waist = eulerCF(out.W),
		Neck = eulerCF(out.N),
		RightShoulder = limbCF(out.RS.yaw, out.RS.pitch, out.RS.twist, false),
		LeftShoulder = limbCF(out.LS.yaw, out.LS.pitch, out.LS.twist, true),
		RightWrist = eulerCF(out.RW),
		LeftWrist = eulerCF(out.LW, true),
		RightHip = limbCF(out.RH.yaw, out.RH.pitch, out.RH.twist, false),
		LeftHip = limbCF(out.LH.yaw, out.LH.pitch, out.LH.twist, true),
		WeaponRight = eulerCF(out.WR),
		WeaponLeft = eulerCF(out.WL, true),
	}
end

local function merge(base, over)
	local r = {}
	for k, v in pairs(base) do
		local c = {}
		for kk, vv in pairs(v) do
			c[kk] = vv
		end
		r[k] = c
	end
	for k, v in pairs(over) do
		if type(v) == "table" then
			r[k] = r[k] or {}
			for kk, vv in pairs(v) do
				r[k][kk] = vv
			end
		else
			r[k] = v
		end
	end
	return r
end
CombatClips.merge = merge

---------------------------------------------------------------------------
-- POSTURAS BASE
---------------------------------------------------------------------------
-- Tung Tung: guarda com o bastao inclinado a frente, pernas abertas, peso no pe da frente
local TUNG_GUARD = {
	R = { y = -0.22, rx = -6, ry = 14 },
	W = { ry = -10, rx = -2 },
	N = { ry = -4 },
	RS = { yaw = 34, pitch = -42, twist = -20 },
	RW = { rx = 28, ry = -8 },
	LS = { yaw = 18, pitch = -58, twist = 10 },
	LW = { rx = 10 },
	RH = { yaw = 14, pitch = -104, twist = 0 },
	LH = { yaw = 6, pitch = -72, twist = 0 },
}
CombatClips.TUNG_GUARD = TUNG_GUARD

local function key(t, pose, ease)
	local k = merge(TUNG_GUARD, pose or {})
	k.t = t
	k.ease = ease
	return k
end

local function keyFrom(base, t, pose, ease)
	local k = merge(base, pose or {})
	k.t = t
	k.ease = ease
	return k
end

---------------------------------------------------------------------------
-- JOGADOR — COMBO DE 5 GOLPES + ESPECIAL
---------------------------------------------------------------------------
local C = {}

-- Golpe 1: corte horizontal direita -> esquerda (passo a frente, torcao completa)
C.Player_Strike_1 = {
	duration = 0.42,
	keys = {
		key(0.00),
		key(0.07, {
			R = { y = -0.38, z = 0.1, rx = -4, ry = -22 }, W = { ry = -42, rx = 3 }, N = { ry = 36 },
			RS = { yaw = 118, pitch = -6, twist = -70 }, RW = { rx = -55, ry = 10 },
			LS = { yaw = -20, pitch = -30, twist = 20 }, RH = { yaw = 10, pitch = -100 }, LH = { yaw = 4, pitch = -74 },
		}, "out"),
		key(0.13, {
			R = { y = -0.32, z = -0.55, rx = -10, ry = 6 }, W = { ry = 18, rx = -4 }, N = { ry = -6 },
			RS = { yaw = 30, pitch = -2, twist = -80 }, RW = { rx = -78, ry = 0 },
			LS = { yaw = 40, pitch = -48, twist = 0 }, RH = { yaw = 8, pitch = -110 }, LH = { yaw = 2, pitch = -62 },
		}, "snap"),
		key(0.21, {
			R = { y = -0.30, z = -0.75, rx = -8, ry = 18 }, W = { ry = 46, rx = -6, rz = 4 }, N = { ry = -24 },
			RS = { yaw = -52, pitch = -10, twist = -88 }, RW = { rx = -70, ry = -10 },
			LS = { yaw = 62, pitch = -40, twist = -10 }, RH = { yaw = 8, pitch = -112 }, LH = { yaw = 0, pitch = -60 },
		}, "out"),
		key(0.42, { W = { ry = 12 } }),
	},
	markers = { { t = 0.085, name = "Slash", height = 0.4, roll = 0, sweep = 1, radius = 7.5, forward = 1.2 } },
}

-- Golpe 2: contra-corte diagonal ascendente esquerda -> direita (continua o giro do golpe 1)
C.Player_Strike_2 = {
	duration = 0.42,
	keys = {
		key(0.00, { R = { ry = 18 }, W = { ry = 30 }, RS = { yaw = -40, pitch = -30, twist = -80 } }),
		key(0.07, {
			R = { y = -0.46, z = 0.05, rx = -12, ry = 24 }, W = { ry = 48, rx = -10, rz = 6 }, N = { ry = -30 },
			RS = { yaw = -58, pitch = -58, twist = -100 }, RW = { rx = -60, ry = -10 },
			LS = { yaw = 50, pitch = -40 }, RH = { yaw = 12, pitch = -86 }, LH = { yaw = 2, pitch = -80 },
		}, "out"),
		key(0.14, {
			R = { y = -0.10, z = -0.6, rx = 4, ry = -2 }, W = { ry = -8, rx = 6, rz = -6 }, N = { ry = 4 },
			RS = { yaw = 40, pitch = 18, twist = -60 }, RW = { rx = -78, ry = 0 },
			LS = { yaw = -10, pitch = -50 }, RH = { yaw = 6, pitch = -66 }, LH = { yaw = 6, pitch = -108 },
		}, "snap"),
		key(0.22, {
			R = { y = 0.05, z = -0.8, rx = 8, ry = -18 }, W = { ry = -38, rx = 8, rz = -8 }, N = { ry = 26 },
			RS = { yaw = 110, pitch = 46, twist = -40 }, RW = { rx = -55, ry = 10 },
			LS = { yaw = -30, pitch = -40 }, RH = { yaw = 4, pitch = -62 }, LH = { yaw = 8, pitch = -112 },
		}, "out"),
		key(0.42, { R = { ry = -6 }, W = { ry = -14 } }),
	},
	markers = { { t = 0.09, name = "Slash", height = 1.0, roll = 32, sweep = -1, radius = 7.8, forward = 1.0 } },
}

-- Golpe 3: salto curto e golpe VERTICAL descendente (de cima para baixo) com impacto no chao
C.Player_Strike_3 = {
	duration = 0.48,
	keys = {
		key(0.00, { R = { ry = -6 }, W = { ry = -14 } }),
		key(0.10, {
			R = { y = 0.55, z = 0.1, rx = 14, ry = 0 }, W = { rx = 16, ry = 0 }, N = { rx = 10 },
			RS = { yaw = 14, pitch = 84, twist = 0 }, RW = { rx = -30 },
			LS = { yaw = 30, pitch = 60 }, RH = { yaw = 4, pitch = -64 }, LH = { yaw = 4, pitch = -118 },
		}, "out"),
		key(0.18, {
			R = { y = -0.55, z = -0.7, rx = -22 }, W = { rx = -24 }, N = { rx = -6 },
			RS = { yaw = 6, pitch = -30, twist = 0 }, RW = { rx = -72 },
			LS = { yaw = 30, pitch = -70 }, RH = { yaw = 10, pitch = -128 }, LH = { yaw = 2, pitch = -56 },
		}, "snap"),
		key(0.30, {
			R = { y = -0.62, z = -0.8, rx = -26 }, W = { rx = -20 }, N = { rx = 4 },
			RS = { yaw = 6, pitch = -40, twist = 0 }, RW = { rx = -76 },
			LS = { yaw = 34, pitch = -74 }, RH = { yaw = 10, pitch = -128 }, LH = { yaw = 2, pitch = -54 },
		}, "hold"),
		key(0.48),
	},
	markers = {
		{ t = 0.11, name = "Slash", height = 1.2, roll = 90, sweep = 1, radius = 7.2, forward = 0.6 },
		{ t = 0.18, name = "GroundSlam", forward = 5.5, radius = 7, power = 1.1 },
	},
}

-- Golpe 4: giro duplo 720 graus com o bastao estendido (duas meias-luas)
C.Player_Strike_4 = {
	duration = 0.56,
	keys = {
		key(0.00),
		key(0.08, {
			R = { y = -0.5, ry = -40, rx = -8 }, W = { ry = -40 }, N = { ry = 40 },
			RS = { yaw = 120, pitch = 0, twist = -80 }, RW = { rx = -80, ry = 0 },
			LS = { yaw = 100, pitch = -10 }, RH = { yaw = 20, pitch = -96 }, LH = { yaw = 20, pitch = -84 },
		}, "out"),
		key(0.22, {
			R = { y = -0.2, z = -0.6, ry = 220 }, W = { ry = 10 }, N = { ry = -10 },
			RS = { yaw = 96, pitch = 6, twist = -86 }, RW = { rx = -84, ry = 0 },
			LS = { yaw = 96, pitch = 0 }, RH = { yaw = 24, pitch = -84 }, LH = { yaw = 24, pitch = -100 },
		}),
		key(0.38, {
			R = { y = -0.3, z = -1.0, ry = 380 }, W = { ry = 20 }, N = { ry = -20 },
			RS = { yaw = 90, pitch = 2, twist = -86 }, RW = { rx = -84, ry = 0 },
			LS = { yaw = 90, pitch = -4 }, RH = { yaw = 22, pitch = -100 }, LH = { yaw = 22, pitch = -82 },
		}),
		key(0.46, {
			R = { y = -0.4, z = -1.1, ry = 360 + 30 }, W = { ry = 40 }, N = { ry = -20 },
			RS = { yaw = -40, pitch = -14, twist = -88 }, RW = { rx = -70, ry = 0 },
			LS = { yaw = 50, pitch = -40 }, RH = { yaw = 10, pitch = -110 }, LH = { yaw = 4, pitch = -66 },
		}, "out"),
		key(0.56, { R = { ry = 360 + 14 } }),
	},
	markers = {
		{ t = 0.14, name = "Slash", height = 0.3, roll = -8, sweep = 1, radius = 8.5, forward = 0, spinBody = true },
		{ t = 0.32, name = "Slash", height = 0.6, roll = 8, sweep = 1, radius = 9.5, forward = 0, spinBody = true },
		{ t = 0.36, name = "Ring", radius = 12 },
	},
	rootYawWrap = true,
}

-- Golpe 5 (finalizador): salto alto + esmagamento com as duas maos (cratera incandescente)
C.Player_Strike_5 = {
	duration = 0.72,
	keys = {
		key(0.00),
		key(0.10, {
			R = { y = -0.7, z = 0.2, rx = -16 }, W = { rx = -10 }, N = { rx = 12 },
			RS = { yaw = 30, pitch = -70, twist = 0 }, RW = { rx = 20 },
			LS = { yaw = 30, pitch = -70 }, RH = { yaw = 12, pitch = -60 }, LH = { yaw = 12, pitch = -60 },
		}, "out"),
		key(0.26, {
			R = { y = 2.6, z = -0.6, rx = 22 }, W = { rx = 22 }, N = { rx = 14 },
			RS = { yaw = -6, pitch = 80, twist = 0 }, RW = { rx = -30 },
			LS = { yaw = -6, pitch = 80 }, LW = { rx = -30 }, RH = { yaw = 4, pitch = -50 }, LH = { yaw = 4, pitch = -40 },
		}, "out"),
		key(0.36, {
			R = { y = -0.75, z = -1.2, rx = -30 }, W = { rx = -26 }, N = { rx = -4 },
			RS = { yaw = -4, pitch = -36, twist = 0 }, RW = { rx = -74 },
			LS = { yaw = -4, pitch = -36 }, LW = { rx = -74 }, RH = { yaw = 14, pitch = -128 }, LH = { yaw = 6, pitch = -50 },
		}, "snap"),
		key(0.56, {
			R = { y = -0.8, z = -1.2, rx = -30 }, W = { rx = -24 }, N = { rx = 6 },
			RS = { yaw = -4, pitch = -44, twist = 0 }, RW = { rx = -78 },
			LS = { yaw = -4, pitch = -44 }, LW = { rx = -78 }, RH = { yaw = 14, pitch = -128 }, LH = { yaw = 6, pitch = -50 },
		}, "hold"),
		key(0.72),
	},
	markers = {
		{ t = 0.27, name = "Slash", height = 2.6, roll = 90, sweep = 1, radius = 9, forward = 0.4 },
		{ t = 0.36, name = "GroundSlam", forward = 6, radius = 13, power = 1.8, finisher = true },
	},
}

-- Especial Florada: investida giratoria com corte em X e explosao de petalas
C.Player_Special_5 = {
	duration = 0.62,
	keys = {
		key(0.00),
		key(0.08, {
			R = { y = -0.6, z = 0.2, rx = -20, ry = -30 }, W = { ry = -40, rx = -6 }, N = { ry = 30 },
			RS = { yaw = 130, pitch = 10, twist = -70 }, RW = { rx = -60, ry = 10 },
			LS = { yaw = -30, pitch = 0 }, RH = { yaw = 12, pitch = -120 }, LH = { yaw = 4, pitch = -60 },
		}, "out"),
		key(0.18, {
			R = { y = -0.4, z = -1.4, rx = -26, ry = 20 }, W = { ry = 40 }, N = { ry = -20 },
			RS = { yaw = -50, pitch = -6, twist = -90 }, RW = { rx = -80, ry = 0 },
			LS = { yaw = 70, pitch = -20 }, RH = { yaw = 8, pitch = -130 }, LH = { yaw = 0, pitch = -50 },
		}, "snap"),
		key(0.32, {
			R = { y = 0.6, z = -1.6, rx = 6, ry = 200 }, W = { ry = 0, rx = 10 },
			RS = { yaw = 70, pitch = 50, twist = -60 }, RW = { rx = 40 },
			LS = { yaw = 70, pitch = 40 }, RH = { yaw = 6, pitch = -70 }, LH = { yaw = 6, pitch = -110 },
		}),
		key(0.44, {
			R = { y = -0.5, z = -1.8, rx = -20, ry = 360 }, W = { rx = -20 },
			RS = { yaw = 10, pitch = -30, twist = -20 }, RW = { rx = -74 },
			LS = { yaw = 40, pitch = -60 }, RH = { yaw = 12, pitch = -124 }, LH = { yaw = 4, pitch = -56 },
		}, "snap"),
		key(0.62, { R = { ry = 360 } }),
	},
	markers = {
		{ t = 0.10, name = "Slash", height = 0.6, roll = -24, sweep = 1, radius = 9.5, forward = 1.5, heavy = true },
		{ t = 0.26, name = "Slash", height = 1.2, roll = 28, sweep = -1, radius = 10, forward = 1.5, heavy = true },
		{ t = 0.44, name = "GroundSlam", forward = 4, radius = 12, power = 1.6, petals = true },
	},
	rootYawWrap = true,
}

-- Golpe aereo (atacar no ar): ergue o bastao e mergulha cravando no chao
C.Player_Strike_6 = {
	duration = 0.6,
	keys = {
		key(0.00, { R = { y = 0.4, rx = 10 }, RS = { yaw = 20, pitch = 40 }, RW = { rx = -20 }, RH = { pitch = -70 }, LH = { pitch = -110 } }),
		key(0.12, {
			R = { y = 0.8, rx = 26 }, W = { rx = 18 }, N = { rx = 16 },
			RS = { yaw = 4, pitch = 86 }, RW = { rx = -30 }, LS = { yaw = 4, pitch = 84 }, LW = { rx = -30 },
			RH = { yaw = 6, pitch = -50 }, LH = { yaw = 6, pitch = -60 },
		}, "out"),
		key(0.30, {
			R = { y = -0.8, z = -0.8, rx = -34 }, W = { rx = -24 },
			RS = { yaw = 0, pitch = -36 }, RW = { rx = -76 }, LS = { yaw = 0, pitch = -38 }, LW = { rx = -76 },
			RH = { yaw = 16, pitch = -128 }, LH = { yaw = 6, pitch = -52 },
		}, "snap"),
		key(0.46, {
			R = { y = -0.85, z = -0.8, rx = -32 }, W = { rx = -22 },
			RS = { yaw = 0, pitch = -42 }, RW = { rx = -78 }, LS = { yaw = 0, pitch = -44 }, LW = { rx = -78 },
			RH = { yaw = 16, pitch = -128 }, LH = { yaw = 6, pitch = -52 },
		}, "hold"),
		key(0.60),
	},
	markers = {
		{ t = 0.20, name = "Slash", height = 2.2, roll = 90, sweep = 1, radius = 8, forward = 0.2, heavy = true },
		{ t = 0.30, name = "GroundSlam", forward = 4, radius = 12, power = 1.5 },
	},
}

-- Corte em investida (atacar durante o dash): passa rasgando baixo com linha de corte cruzando a tela
C.Player_Strike_7 = {
	duration = 0.44,
	keys = {
		key(0.00, { R = { y = -0.6, rx = -24 }, RS = { yaw = 120, pitch = -20, twist = -70 }, RW = { rx = -60 } }),
		key(0.10, {
			R = { y = -0.9, z = -1.2, rx = -30, ry = 20 }, W = { ry = 40, rx = -8 }, N = { ry = -20 },
			RS = { yaw = -60, pitch = -14, twist = -90 }, RW = { rx = -80 },
			LS = { yaw = 70, pitch = -10 }, RH = { yaw = 14, pitch = -140 }, LH = { yaw = 4, pitch = -40 },
		}, "snap"),
		key(0.26, {
			R = { y = -0.8, z = -1.2, rx = -24, ry = 28 }, W = { ry = 46 },
			RS = { yaw = -80, pitch = -20, twist = -90 }, RW = { rx = -74 },
			LS = { yaw = 74, pitch = -16 }, RH = { yaw = 14, pitch = -136 }, LH = { yaw = 4, pitch = -44 },
		}, "hold"),
		key(0.44),
	},
	markers = {
		{ t = 0.05, name = "Slash", height = -0.2, roll = -6, sweep = 1, radius = 9, forward = 2.5, heavy = true, line = true },
	},
}

---------------------------------------------------------------------------
-- INIMIGOS (Windup + Strike por personagem / padrao)
---------------------------------------------------------------------------
-- N.2 Broto: cajado florido leve, estocadas rapidas e corte giratorio
local N2_GUARD = {
	R = { y = -0.2, rx = -8 },
	W = { ry = -6 },
	RS = { yaw = 26, pitch = -40, twist = -10 },
	RW = { rx = 70 },
	LS = { yaw = 20, pitch = -60 },
	RH = { yaw = 10, pitch = -100 },
	LH = { yaw = 6, pitch = -76 },
}
C.EnemyWeak_N2_Windup_1 = {
	duration = 0.52,
	keys = {
		keyFrom(N2_GUARD, 0),
		keyFrom(N2_GUARD, 0.36, {
			R = { y = -0.4, z = 0.35, rx = 6, ry = -20 }, W = { ry = -30 }, N = { ry = 20 },
			RS = { yaw = 70, pitch = -20, twist = -30 }, RW = { rx = 20, ry = 20 },
			LS = { yaw = -10, pitch = -20 },
		}, "out"),
		keyFrom(N2_GUARD, 0.52, {
			R = { y = -0.42, z = 0.38, rx = 7, ry = -22 }, W = { ry = -32 }, N = { ry = 22 },
			RS = { yaw = 72, pitch = -18, twist = -30 }, RW = { rx = 20, ry = 22 },
			LS = { yaw = -10, pitch = -20 },
		}),
	},
}
C.EnemyWeak_N2_Strike_1 = {
	duration = 0.36,
	keys = {
		keyFrom(N2_GUARD, 0, {
			R = { y = -0.42, z = 0.38, rx = 7, ry = -22 }, W = { ry = -32 }, N = { ry = 22 },
			RS = { yaw = 72, pitch = -18, twist = -30 }, RW = { rx = 20, ry = 22 },
		}),
		keyFrom(N2_GUARD, 0.09, {
			R = { y = -0.3, z = -0.8, rx = -14, ry = 10 }, W = { ry = 26 },
			RS = { yaw = -30, pitch = -6, twist = -60 }, RW = { rx = -70, ry = 0 },
			LS = { yaw = 60, pitch = -40 }, RH = { yaw = 8, pitch = -118 }, LH = { yaw = 2, pitch = -58 },
		}, "snap"),
		keyFrom(N2_GUARD, 0.36, { W = { ry = 10 } }),
	},
	markers = { { t = 0.04, name = "Slash", height = 0.2, roll = 6, sweep = 1, radius = 5.5, forward = 1 } },
}
C.EnemyWeak_N2_Windup_2 = C.EnemyWeak_N2_Windup_1
C.EnemyWeak_N2_Strike_2 = {
	duration = 0.36,
	keys = {
		keyFrom(N2_GUARD, 0, { R = { y = -0.4, z = 0.3 }, RS = { yaw = 30, pitch = -10 }, RW = { rx = 0 } }),
		keyFrom(N2_GUARD, 0.08, {
			R = { y = -0.3, z = -1.0, rx = -18 }, W = { rx = -10 },
			RS = { yaw = 2, pitch = 4, twist = 0 }, RW = { rx = -88 },
			LS = { yaw = 2, pitch = -6 }, RH = { yaw = 10, pitch = -124 }, LH = { yaw = 4, pitch = -54 },
		}, "snap"),
		keyFrom(N2_GUARD, 0.36),
	},
	markers = { { t = 0.05, name = "Thrust", height = 0.4, forward = 3, length = 9 } },
}

-- N.3 Guardiao de Casca: golpe pesado acima da cabeca com as duas maos
local N3_GUARD = {
	R = { y = -0.3, rx = -6 },
	RS = { yaw = 20, pitch = -36, twist = -10 },
	RW = { rx = 72 },
	LS = { yaw = -6, pitch = -40, twist = 10 },
	LW = { rx = 40 },
	RH = { yaw = 14, pitch = -100 },
	LH = { yaw = 10, pitch = -78 },
}
C.EnemyStrong_N3_Windup_1 = {
	duration = 0.52,
	keys = {
		keyFrom(N3_GUARD, 0),
		keyFrom(N3_GUARD, 0.40, {
			R = { y = 0.1, z = 0.4, rx = 14, ry = -10 }, W = { rx = 18, ry = -10 }, N = { rx = 14 },
			RS = { yaw = 10, pitch = 88, twist = 0 }, RW = { rx = -30 },
			LS = { yaw = 10, pitch = 84 }, LW = { rx = -30 }, RH = { yaw = 14, pitch = -86 }, LH = { yaw = 8, pitch = -96 },
		}, "out"),
		keyFrom(N3_GUARD, 0.52, {
			R = { y = 0.14, z = 0.45, rx = 16, ry = -10 }, W = { rx = 20, ry = -10 }, N = { rx = 14 },
			RS = { yaw = 10, pitch = 92, twist = 0 }, RW = { rx = -34 },
			LS = { yaw = 10, pitch = 88 }, LW = { rx = -34 }, RH = { yaw = 14, pitch = -86 }, LH = { yaw = 8, pitch = -96 },
		}),
	},
}
C.EnemyStrong_N3_Strike_1 = {
	duration = 0.40,
	keys = {
		keyFrom(N3_GUARD, 0, {
			R = { y = 0.14, z = 0.45, rx = 16, ry = -10 }, W = { rx = 20, ry = -10 },
			RS = { yaw = 10, pitch = 92 }, RW = { rx = -34 }, LS = { yaw = 10, pitch = 88 }, LW = { rx = -34 },
		}),
		keyFrom(N3_GUARD, 0.10, {
			R = { y = -0.8, z = -1.0, rx = -32 }, W = { rx = -24 }, N = { rx = -8 },
			RS = { yaw = 4, pitch = -34 }, RW = { rx = -62 }, LS = { yaw = 4, pitch = -36 }, LW = { rx = -62 },
			RH = { yaw = 16, pitch = -130 }, LH = { yaw = 8, pitch = -50 },
		}, "snap"),
		keyFrom(N3_GUARD, 0.28, {
			R = { y = -0.8, z = -1.0, rx = -30 }, W = { rx = -22 },
			RS = { yaw = 4, pitch = -40 }, RW = { rx = -66 }, LS = { yaw = 4, pitch = -42 }, LW = { rx = -66 },
			RH = { yaw = 16, pitch = -130 }, LH = { yaw = 8, pitch = -50 },
		}, "hold"),
		keyFrom(N3_GUARD, 0.40),
	},
	markers = {
		{ t = 0.05, name = "Slash", height = 1.6, roll = 90, sweep = 1, radius = 7.5, forward = 0.5 },
		{ t = 0.10, name = "GroundSlam", forward = 6.5, radius = 9, power = 1.3 },
	},
}
-- golpe 2: varredura horizontal com as duas maos (da direita para a esquerda)
C.EnemyStrong_N3_Windup_2 = {
	duration = 0.52,
	keys = {
		keyFrom(N3_GUARD, 0),
		keyFrom(N3_GUARD, 0.40, {
			R = { y = -0.4, z = 0.3, ry = -35 }, W = { ry = -40 }, N = { ry = 30 },
			RS = { yaw = 110, pitch = 10, twist = -30 }, RW = { rx = 20 },
			LS = { yaw = 90, pitch = 6 }, LW = { rx = 20 }, RH = { yaw = 16, pitch = -84 }, LH = { yaw = 6, pitch = -100 },
		}, "out"),
		keyFrom(N3_GUARD, 0.52, {
			R = { y = -0.42, z = 0.32, ry = -38 }, W = { ry = -42 }, N = { ry = 30 },
			RS = { yaw = 114, pitch = 12, twist = -30 }, RW = { rx = 20 }, LS = { yaw = 94, pitch = 8 }, LW = { rx = 20 },
		}),
	},
}
C.EnemyStrong_N3_Strike_2 = {
	duration = 0.40,
	keys = {
		keyFrom(N3_GUARD, 0, {
			R = { y = -0.42, z = 0.32, ry = -38 }, W = { ry = -42 },
			RS = { yaw = 114, pitch = 12, twist = -30 }, RW = { rx = 20 }, LS = { yaw = 94, pitch = 8 }, LW = { rx = 20 },
		}),
		keyFrom(N3_GUARD, 0.10, {
			R = { y = -0.5, z = -0.9, ry = 35 }, W = { ry = 45 }, N = { ry = -20 },
			RS = { yaw = -70, pitch = -4, twist = -70 }, RW = { rx = -40 },
			LS = { yaw = -60, pitch = -8, twist = -70 }, LW = { rx = -40 },
			RH = { yaw = 10, pitch = -120 }, LH = { yaw = 4, pitch = -60 },
		}, "snap"),
		keyFrom(N3_GUARD, 0.26, {
			R = { y = -0.5, z = -0.9, ry = 38 }, W = { ry = 46 },
			RS = { yaw = -74, pitch = -8, twist = -70 }, RW = { rx = -42 }, LS = { yaw = -64, pitch = -10, twist = -70 }, LW = { rx = -42 },
		}, "hold"),
		keyFrom(N3_GUARD, 0.40),
	},
	markers = { { t = 0.05, name = "Slash", height = 0.9, roll = 4, sweep = 1, radius = 9, forward = 1, heavy = true } },
}
-- golpe 3: agacha e sobe girando (uppercut em espiral) — finalizador
C.EnemyStrong_N3_Windup_3 = {
	duration = 0.52,
	keys = {
		keyFrom(N3_GUARD, 0),
		keyFrom(N3_GUARD, 0.40, {
			R = { y = -0.9, z = 0.3, rx = 18 }, W = { rx = 24 },
			RS = { yaw = 30, pitch = -70, twist = -20 }, RW = { rx = 40 }, LS = { yaw = 20, pitch = -70 }, LW = { rx = 40 },
			RH = { yaw = 20, pitch = -60 }, LH = { yaw = 10, pitch = -120 },
		}, "out"),
		keyFrom(N3_GUARD, 0.52, {
			R = { y = -0.95, z = 0.32, rx = 20 }, W = { rx = 26 },
			RS = { yaw = 32, pitch = -72, twist = -20 }, RW = { rx = 40 }, LS = { yaw = 22, pitch = -72 }, LW = { rx = 40 },
			RH = { yaw = 20, pitch = -58 }, LH = { yaw = 10, pitch = -122 },
		}),
	},
}
C.EnemyStrong_N3_Strike_3 = {
	duration = 0.42,
	keys = {
		keyFrom(N3_GUARD, 0, {
			R = { y = -0.95, z = 0.32, rx = 20 }, W = { rx = 26 },
			RS = { yaw = 32, pitch = -72, twist = -20 }, RW = { rx = 40 }, LS = { yaw = 22, pitch = -72 }, LW = { rx = 40 },
		}),
		keyFrom(N3_GUARD, 0.12, {
			R = { y = 0.4, z = -0.8, rx = -20, ry = 180 }, W = { rx = -12 },
			RS = { yaw = 10, pitch = 95 }, RW = { rx = -20 }, LS = { yaw = 10, pitch = 90 }, LW = { rx = -20 },
			RH = { yaw = 10, pitch = -120 }, LH = { yaw = 4, pitch = -70 },
		}, "snap"),
		keyFrom(N3_GUARD, 0.26, { R = { y = 0.2, ry = 360 }, RS = { yaw = 20, pitch = 60 }, LS = { yaw = 20, pitch = 56 } }),
		keyFrom(N3_GUARD, 0.42, { R = { ry = 360 } }),
	},
	markers = {
		{ t = 0.05, name = "Slash", height = 1.2, roll = 80, sweep = -1, radius = 8, forward = 1, heavy = true },
		{ t = 0.18, name = "Ring", radius = 10 },
	},
	rootYawWrap = true,
}
-- N.2: terceiro golpe — corte giratorio
C.EnemyWeak_N2_Windup_3 = C.EnemyWeak_N2_Windup_1
C.EnemyWeak_N2_Strike_3 = {
	duration = 0.38,
	keys = {
		keyFrom(N2_GUARD, 0, { RS = { yaw = 72, pitch = -18, twist = -30 }, RW = { rx = 20, ry = 22 } }),
		keyFrom(N2_GUARD, 0.18, { R = { y = -0.3, ry = 180 }, RS = { yaw = 90, pitch = 0, twist = -80 }, RW = { rx = -60 }, LS = { yaw = 60, pitch = -20 } }, "snap"),
		keyFrom(N2_GUARD, 0.38, { R = { ry = 360 } }),
	},
	markers = {
		{ t = 0.06, name = "Slash", height = 0.3, roll = 0, sweep = 1, radius = 6.5, forward = 0 },
		{ t = 0.2, name = "Slash", height = 0.5, roll = 8, sweep = 1, radius = 6.5, forward = 0 },
	},
	rootYawWrap = true,
}

-- N.4 Mini Boss: foices gemeas — corte em X e giro duplo
local N4_GUARD = {
	R = { y = -0.35, rx = -10 },
	RS = { yaw = 40, pitch = -40, twist = -20 },
	RW = { rx = 60, rz = 20 },
	LS = { yaw = 40, pitch = -40, twist = -20 },
	LW = { rx = 60, rz = 20 },
	RH = { yaw = 18, pitch = -98 },
	LH = { yaw = 18, pitch = -80 },
}
C.MiniBoss_N4_Windup_1 = {
	duration = 0.52,
	keys = {
		keyFrom(N4_GUARD, 0),
		keyFrom(N4_GUARD, 0.40, {
			R = { y = -0.6, z = 0.4, rx = 10 }, W = { rx = 10 }, N = { rx = -6 },
			RS = { yaw = 120, pitch = 50, twist = -40 }, RW = { rx = 40 },
			LS = { yaw = 120, pitch = 50, twist = -40 }, LW = { rx = 40 },
		}, "out"),
		keyFrom(N4_GUARD, 0.52, {
			R = { y = -0.62, z = 0.42, rx = 11 }, W = { rx = 11 },
			RS = { yaw = 124, pitch = 54, twist = -40 }, RW = { rx = 40 },
			LS = { yaw = 124, pitch = 54, twist = -40 }, LW = { rx = 40 },
		}),
	},
}
C.MiniBoss_N4_Strike_1 = {
	duration = 0.40,
	keys = {
		keyFrom(N4_GUARD, 0, {
			R = { y = -0.62, z = 0.42, rx = 11 }, W = { rx = 11 },
			RS = { yaw = 124, pitch = 54, twist = -40 }, RW = { rx = 40 }, LS = { yaw = 124, pitch = 54, twist = -40 }, LW = { rx = 40 },
		}),
		keyFrom(N4_GUARD, 0.10, {
			R = { y = -0.4, z = -1.4, rx = -24 }, W = { rx = -16 },
			RS = { yaw = -50, pitch = -40, twist = -60 }, RW = { rx = -50 },
			LS = { yaw = -50, pitch = -40, twist = -60 }, LW = { rx = -50 },
			RH = { yaw = 14, pitch = -126 }, LH = { yaw = 6, pitch = -56 },
		}, "snap"),
		keyFrom(N4_GUARD, 0.40),
	},
	markers = {
		{ t = 0.05, name = "Slash", height = 0.8, roll = 45, sweep = 1, radius = 10, forward = 1.5, heavy = true },
		{ t = 0.05, name = "Slash", height = 0.8, roll = -45, sweep = -1, radius = 10, forward = 1.5, heavy = true },
	},
}
C.MiniBoss_N4_Windup_2 = C.MiniBoss_N4_Windup_1
C.MiniBoss_N4_Strike_2 = {
	duration = 0.40,
	keys = {
		keyFrom(N4_GUARD, 0, { RS = { yaw = 100, pitch = 0 }, LS = { yaw = 100, pitch = 0 } }),
		keyFrom(N4_GUARD, 0.20, { R = { y = -0.1, ry = 360 }, RS = { yaw = 96, pitch = 4, twist = -80 }, LS = { yaw = 96, pitch = 4, twist = -80 }, RW = { rx = -70 }, LW = { rx = -70 } }),
		keyFrom(N4_GUARD, 0.40, { R = { ry = 720 }, RS = { yaw = 90, pitch = 0 }, LS = { yaw = 90, pitch = 0 }, RW = { rx = -60 }, LW = { rx = -60 } }),
	},
	markers = {
		{ t = 0.06, name = "Slash", height = 0.4, roll = 0, sweep = 1, radius = 12, forward = 0, heavy = true },
		{ t = 0.24, name = "Slash", height = 0.4, roll = 0, sweep = 1, radius = 12, forward = 0, heavy = true },
		{ t = 0.20, name = "Ring", radius = 16 },
	},
	rootYawWrap = true,
}

-- N.5 Boss: alabarda celeste — varredura ampla e golpe descendente
local N5_GUARD = {
	R = { y = -0.2, rx = -6 },
	RS = { yaw = 30, pitch = -30, twist = -20 },
	RW = { rx = 76 },
	LS = { yaw = -10, pitch = -30 },
	LW = { rx = 40 },
	RH = { yaw = 12, pitch = -98 },
	LH = { yaw = 10, pitch = -80 },
}
C.FinalBoss_N5_Windup_1 = {
	duration = 0.52,
	keys = {
		keyFrom(N5_GUARD, 0),
		keyFrom(N5_GUARD, 0.40, {
			R = { y = 0.3, z = 0.3, rx = 10, ry = -40 }, W = { ry = -36, rx = 6 }, N = { ry = 34 },
			RS = { yaw = 150, pitch = 40, twist = -40 }, RW = { rx = 30, ry = 30 },
			LS = { yaw = 40, pitch = 10 }, RH = { yaw = 12, pitch = -90 }, LH = { yaw = 8, pitch = -90 },
		}, "out"),
		keyFrom(N5_GUARD, 0.52, {
			R = { y = 0.32, z = 0.32, rx = 11, ry = -42 }, W = { ry = -38, rx = 6 }, N = { ry = 34 },
			RS = { yaw = 154, pitch = 42, twist = -40 }, RW = { rx = 30, ry = 30 }, LS = { yaw = 40, pitch = 10 },
		}),
	},
}
C.FinalBoss_N5_Strike_1 = {
	duration = 0.42,
	keys = {
		keyFrom(N5_GUARD, 0, {
			R = { y = 0.32, z = 0.32, rx = 11, ry = -42 }, W = { ry = -38, rx = 6 },
			RS = { yaw = 154, pitch = 42, twist = -40 }, RW = { rx = 30, ry = 30 }, LS = { yaw = 40, pitch = 10 },
		}),
		keyFrom(N5_GUARD, 0.12, {
			R = { y = -0.5, z = -1.4, rx = -18, ry = 26 }, W = { ry = 40, rx = -10 }, N = { ry = -20 },
			RS = { yaw = -60, pitch = -14, twist = -80 }, RW = { rx = -66, ry = 0 },
			LS = { yaw = 70, pitch = -30 }, RH = { yaw = 10, pitch = -124 }, LH = { yaw = 4, pitch = -58 },
		}, "snap"),
		keyFrom(N5_GUARD, 0.42, { W = { ry = 16 } }),
	},
	markers = {
		{ t = 0.06, name = "Slash", height = 1.4, roll = -16, sweep = 1, radius = 15, forward = 2, heavy = true, line = true },
		{ t = 0.10, name = "Slash", height = 2.4, roll = 10, sweep = 1, radius = 12, forward = 2 },
	},
}
C.FinalBoss_N5_Windup_2 = C.FinalBoss_N5_Windup_1
-- golpe 2 do boss: varredura giratoria da alabarda (360 graus)
C.FinalBoss_N5_Strike_2 = {
	duration = 0.44,
	keys = {
		keyFrom(N5_GUARD, 0, { RS = { yaw = 154, pitch = 20, twist = -40 }, LS = { yaw = 60, pitch = 0 } }),
		keyFrom(N5_GUARD, 0.20, { R = { y = -0.2, ry = 200 }, RS = { yaw = 96, pitch = 2, twist = -80 }, RW = { rx = -70 }, LS = { yaw = 80, pitch = -10 } }, "snap"),
		keyFrom(N5_GUARD, 0.44, { R = { ry = 360 }, RS = { yaw = 60, pitch = -10 } }),
	},
	markers = {
		{ t = 0.06, name = "Slash", height = 1.0, roll = 0, sweep = 1, radius = 16, forward = 0, heavy = true },
		{ t = 0.22, name = "Slash", height = 1.4, roll = 6, sweep = 1, radius = 16, forward = 0, heavy = true },
		{ t = 0.20, name = "Ring", radius = 20 },
	},
	rootYawWrap = true,
}
C.MiniBoss_N4_Windup_3 = C.EnemyStrong_N3_Windup_1
C.MiniBoss_N4_Strike_3 = {
	duration = 0.42,
	keys = C.EnemyStrong_N3_Strike_1.keys,
	markers = {
		{ t = 0.05, name = "Slash", height = 1.6, roll = 80, sweep = 1, radius = 11, forward = 1, heavy = true },
		{ t = 0.05, name = "Slash", height = 1.6, roll = 100, sweep = -1, radius = 11, forward = 1, heavy = true },
		{ t = 0.10, name = "GroundSlam", forward = 7, radius = 12, power = 1.6 },
	},
}
C.FinalBoss_N5_Windup_3 = C.EnemyStrong_N3_Windup_1
C.FinalBoss_N5_Strike_3 = {
	duration = 0.46,
	keys = C.EnemyStrong_N3_Strike_1.keys,
	markers = {
		{ t = 0.05, name = "Slash", height = 3, roll = 90, sweep = 1, radius = 14, forward = 1, heavy = true, line = true },
		{ t = 0.10, name = "GroundSlam", forward = 9, radius = 16, power = 2.2 },
	},
}

CombatClips.CLIPS = C

-- Busca o clip para (rig, estado, passo). Ex.: Player_Strike_3, MiniBoss_N4_Windup_2
function CombatClips.find(rigKey, state, step)
	local prefix = if rigKey == "PlayerTungTung" then "Player" else rigKey
	local c = C[prefix .. "_" .. state .. "_" .. tostring(step or 1)]
	if c then
		return c
	end
	return C[prefix .. "_" .. state .. "_1"]
end

-- Postura de guarda (CombatIdle) para o jogador: avaliada como clip de 1 chave
CombatClips.GUARD_CLIP = { duration = 1, keys = { key(0), key(1) } }

return CombatClips
