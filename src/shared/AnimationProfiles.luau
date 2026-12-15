-- Biblioteca completa de animacoes de corpo inteiro e personalidades de movimento (Sistema V39).
-- Convencao canonica de eixos Roblox (facingYaw = 0, frente = -Z, direita = +X, cima = +Y):
--  * Tronco (+Y): inclinar para frente (-Z) = -rx | inclinar para tras (+Z) = +rx
--  * Bracos/Pernas (-Y): balancar para frente (-Z) = +rx | para tras (+Z) = -rx | levantar acima da cabeca = +2.7 rad
--  * Abertura lateral: RightArm abre com +rz | LeftArm abre com -rz
--  * Cabeca (+Y): olhar cima = +rx | olhar baixo = -rx | olhar esquerda = +ry | olhar direita = -ry
local AnimationProfiles = {}

AnimationProfiles.STATES = {
	Idle = "Idle",
	CombatIdle = "CombatIdle",
	Walk = "Walk",
	Run = "Run",
	Sprint = "Sprint",
	Jump = "Jump",
	Fall = "Fall",
	Land = "Land",
	Dash = "Dash",
	DashRecover = "DashRecover",
	Observe = "Observe",
	Flank = "Flank",
	Windup = "Windup",
	Strike = "Strike",
	Special = "Special",
	Recover = "Recover",
	HitReactLight = "HitReactLight",
	HitReactHeavy = "HitReactHeavy",
	Defeated = "Defeated",
}

AnimationProfiles.PROFILES = {
	PlayerTungTung = {
		idleSpeed = 2.0,
		idleBob = 0.08,
		idleHeadScan = 0.16,
		walkFreq = 7.4,
		runFreq = 10.6,
		sprintFreq = 13.4,
		legSwingWalk = 0.42,
		legSwingRun = 0.62,
		legSwingSprint = 0.78,
		armSwingWalk = 0.38,
		armSwingRun = 0.56,
		armSwingSprint = 0.68,
		runLean = 0.16,
		sprintLean = 0.26,
		turnBank = 0.09,
		jumpTuck = 0.62,
		dashLean = 0.50,
		blendRate = 16,
		combatWeaponHold = CFrame.Angles(math.rad(34), math.rad(14), math.rad(12)),
	},
	EnemyWeak_N2 = {
		idleSpeed = 3.2,
		idleBob = 0.11,
		idleHeadScan = 0.34,
		walkFreq = 9.4,
		runFreq = 13.2,
		sprintFreq = 14.4,
		legSwingWalk = 0.72,
		legSwingRun = 1.04,
		legSwingSprint = 1.15,
		armSwingWalk = 0.68,
		armSwingRun = 0.96,
		armSwingSprint = 1.08,
		runLean = 0.24,
		sprintLean = 0.30,
		turnBank = 0.28,
		jumpTuck = 0.70,
		dashLean = 0.44,
		blendRate = 15,
		combatWeaponHold = CFrame.Angles(math.rad(28), 0, math.rad(14)),
	},
	EnemyStrong_N3 = {
		idleSpeed = 1.55,
		idleBob = 0.10,
		idleHeadScan = 0.16,
		walkFreq = 5.4,
		runFreq = 8.2,
		sprintFreq = 9.6,
		legSwingWalk = 0.52,
		legSwingRun = 0.78,
		legSwingSprint = 0.92,
		armSwingWalk = 0.42,
		armSwingRun = 0.68,
		armSwingSprint = 0.80,
		runLean = 0.18,
		sprintLean = 0.26,
		turnBank = 0.16,
		jumpTuck = 0.48,
		dashLean = 0.36,
		blendRate = 12,
		combatWeaponHold = CFrame.Angles(math.rad(22), math.rad(-10), math.rad(10)),
	},
	MiniBoss_N4 = {
		idleSpeed = 2.35,
		idleBob = 0.14,
		idleHeadScan = 0.22,
		walkFreq = 6.6,
		runFreq = 10.2,
		sprintFreq = 12.0,
		legSwingWalk = 0.60,
		legSwingRun = 0.96,
		legSwingSprint = 1.12,
		armSwingWalk = 0.50,
		armSwingRun = 0.82,
		armSwingSprint = 0.96,
		runLean = 0.30,
		sprintLean = 0.40,
		turnBank = 0.28,
		jumpTuck = 0.68,
		dashLean = 0.52,
		blendRate = 14,
		combatWeaponHold = CFrame.Angles(math.rad(32), math.rad(16), math.rad(18)),
	},
	FinalBoss_N5 = {
		idleSpeed = 1.40,
		idleBob = 0.18,
		idleHeadScan = 0.12,
		walkFreq = 4.6,
		runFreq = 7.4,
		sprintFreq = 8.8,
		legSwingWalk = 0.44,
		legSwingRun = 0.68,
		legSwingSprint = 0.82,
		armSwingWalk = 0.34,
		armSwingRun = 0.56,
		armSwingSprint = 0.68,
		runLean = 0.16,
		sprintLean = 0.24,
		turnBank = 0.18,
		jumpTuck = 0.38,
		dashLean = 0.38,
		blendRate = 11,
		combatWeaponHold = CFrame.Angles(math.rad(26), math.rad(12), math.rad(16)),
	},
	MysteriousQuestNPC = {
		idleSpeed = 1.30,
		idleBob = 0.06,
		idleHeadScan = 0.18,
		walkFreq = 5.0,
		runFreq = 7.0,
		sprintFreq = 8.0,
		legSwingWalk = 0.30,
		legSwingRun = 0.45,
		legSwingSprint = 0.55,
		armSwingWalk = 0.20,
		armSwingRun = 0.32,
		armSwingSprint = 0.40,
		runLean = 0.06,
		sprintLean = 0.10,
		turnBank = 0.08,
		jumpTuck = 0.22,
		dashLean = 0.16,
		blendRate = 9,
		combatWeaponHold = CFrame.identity,
	},
}

-- Avalia a pose completa de corpo inteiro (Root, Neck, LeftArm, RightArm, LeftLeg, RightLeg, WeaponR, WeaponL)
-- respeitando estritamente o eixo frontal -Z para que TODOS avancem, girem e ataquem para a frente!
-- 10/12: quadros-chave da Ressonancia Tung (a = fracao de 1.55s). Batidas em a=0.194, 0.40, 0.658 (CombatConfig.Beats).
-- { a, rootY, rootZ, rootP, rootYaw, neckP, neckY, rAx, rAy, rAz, lAx, lAy, lAz, lLeg, rLeg, wpn, curva(1=golpe 2=acompanha) }
local WAVES_KEYS = {
	{ 0.000, 0.00, 0.00, 0, 0, 0, 0, 20, 0, 15, 0, 0, -15, 0.00, 0.00, 0, 0 },
	{ 0.120, -0.12, 0.12, 4, -38, 4, 16, 138, -55, 34, 22, 0, -26, 0.18, -0.22, 8, 0 },
	{ 0.194, -0.20, -0.30, -12, 8, 8, -4, 58, 8, 30, -18, 0, -30, 0.42, -0.36, 42, 1 },
	{ 0.250, -0.15, -0.26, -10, 38, 6, -16, 14, 52, 30, -28, 0, -30, 0.36, -0.30, 30, 2 },
	{ 0.330, -0.12, -0.16, -4, 46, 4, -20, 66, 68, 40, 12, 0, -22, 0.10, 0.05, 18, 0 },
	{ 0.400, -0.20, -0.32, -14, -10, 8, 8, 56, -14, 26, -24, 0, -30, -0.34, 0.40, 42, 1 },
	{ 0.460, -0.14, -0.24, -10, -36, 6, 16, 24, -48, 30, -20, 0, -28, -0.28, 0.34, 26, 2 },
	{ 0.565, 0.42, 0.10, 12, -6, -10, 0, 168, -4, 10, 158, 4, -10, 0.30, 0.22, -12, 0 },
	{ 0.658, -0.52, -0.50, -30, 0, 20, 0, -28, 0, 10, -24, 0, -10, 0.58, -0.46, 46, 1 },
	{ 0.760, -0.44, -0.42, -24, 0, 16, 0, -20, 0, 12, -16, 0, -12, 0.50, -0.40, 40, 2 },
	{ 1.000, 0.00, 0.00, 0, 0, 0, 0, 20, 0, 15, 0, 0, -15, 0.00, 0.00, 0, 0 },
}

function AnimationProfiles.evaluatePose(profileKey, state, clock, phaseSeed, moveSpeedNorm, comboStep, actionAlpha, lookYaw, lookPitch, turnRate)
	local p = AnimationProfiles.PROFILES[profileKey] or AnimationProfiles.PROFILES.PlayerTungTung
	local t = clock + (phaseSeed or 0)
	local sNorm = math.clamp(moveSpeedNorm or 0, 0, 1)
	local a = math.clamp(actionAlpha or 0, 0, 1)
	-- Inclinacao em curva sutil (antes chegava a 16 graus e parecia o personagem andando torto)
	local bank = math.clamp(-(turnRate or 0) * p.turnBank, -0.11, 0.11)

	local rootT = CFrame.identity
	local neckT = CFrame.identity
	local lArmT = CFrame.identity
	local rArmT = CFrame.identity
	local lLegT = CFrame.identity
	local rLegT = CFrame.identity
	local wpnRT = CFrame.identity
	local wpnLT = CFrame.identity

	local headY = math.clamp(lookYaw or 0, -0.70, 0.70)
	local headP = math.clamp(lookPitch or 0, -0.45, 0.55)

	if state == "Walk" or state == "Run" or state == "Sprint" or state == "Flank" then
		local isSprint = (state == "Sprint")
		local isRun = (state == "Run")
		local isFlank = (state == "Flank")
		local freq = if isSprint then p.sprintFreq elseif isRun then p.runFreq else p.walkFreq
		local legAmp = if isSprint then p.legSwingSprint elseif isRun then p.legSwingRun else p.legSwingWalk
		local armAmp = if isSprint then p.armSwingSprint elseif isRun then p.armSwingRun else p.armSwingWalk
		local leanAmp = if isSprint then p.sprintLean elseif isRun then p.runLean else p.runLean * 0.45
		local stride = math.sin(t * freq)
		local lift = math.abs(math.cos(t * freq))
		local forwardLean = -leanAmp * math.max(0.45, sNorm) -- NEGATIVO = inclina tronco para frente (-Z)!
		-- Keep the pelvis close to its planted height; large vertical bob made both feet visibly skate above slopes.
		local bobY = lift * (if isSprint then 0.10 elseif isRun then 0.07 else 0.035) * math.max(0.35, sNorm)
		local flankRoll = if isFlank then math.sin(t * freq * 0.5) * 0.14 else 0

		rootT = CFrame.new(0, bobY, 0) * CFrame.Angles(forwardLean, stride * 0.06, bank + flankRoll)
		neckT = CFrame.Angles(-forwardLean * 0.65 + headP, headY - stride * 0.08, -bank * 0.45)

		-- Pernas em passo alternado real (+rx = perna vai para frente -Z, -rx = perna vai para tras +Z)
		lLegT = CFrame.Angles(stride * legAmp, 0, math.rad(-3))
		rLegT = CFrame.Angles(-stride * legAmp, 0, math.rad(3))

		-- Bracos em contra-balanco natural (braco direito empunha arma pronto para agir)
		local armForwardBias = if isSprint then 0.28 elseif isRun then 0.18 else 0.08
		lArmT = CFrame.Angles(-stride * armAmp + armForwardBias, 0, math.rad(-10))
		-- Keep the weapon arm in a compact guard while the free arm counter-swings.
		rArmT = CFrame.Angles(0.30 + (isSprint and 0.08 or 0), math.rad(-4), math.rad(10))
		wpnRT = CFrame.identity
		wpnLT = CFrame.Angles(math.rad(-10 - stride * 12), 0, 0)

	elseif state == "Jump" then
		-- Decolagem energetica: tronco levemente erguido, uma perna erguida a frente, bracos subindo
		rootT = CFrame.new(0, 0.26, 0) * CFrame.Angles(0.10, 0, bank * 0.6)
		neckT = CFrame.Angles(0.12 + headP, headY, 0)
		lLegT = CFrame.Angles(p.jumpTuck, 0, math.rad(-6))       -- joelho/perna esquerda sobe a frente (-Z)
		rLegT = CFrame.Angles(-p.jumpTuck * 0.55, 0, math.rad(6)) -- perna direita estendida atras (+Z)
		lArmT = CFrame.Angles(math.rad(115), 0, math.rad(-24))    -- bracos sobem a frente/cima
		rArmT = CFrame.Angles(math.rad(92), 0, math.rad(22))
		wpnRT = CFrame.Angles(math.rad(-8), 0, math.rad(-4))

	elseif state == "Fall" then
		local flutter = math.sin(t * 9.5) * 0.10
		rootT = CFrame.new(0, 0.05, 0) * CFrame.Angles(-0.14, 0, bank * 0.5)
		neckT = CFrame.Angles(-0.16 + headP, headY, 0)
		lLegT = CFrame.Angles(-0.28 + flutter, 0, math.rad(-10))
		rLegT = CFrame.Angles(0.36 - flutter, 0, math.rad(10))
		lArmT = CFrame.Angles(math.rad(138) + flutter, 0, math.rad(-34))
		rArmT = CFrame.Angles(math.rad(124) - flutter, 0, math.rad(34))

	elseif state == "Land" then
		-- Absorcao de impacto na aterrissagem com recuperacao elastica
		local squash = math.sin(a * math.pi)
		rootT = CFrame.new(0, -0.52 * squash, 0) * CFrame.Angles(-0.30 * squash, 0, 0)
		neckT = CFrame.Angles(0.22 * squash + headP, headY, 0)
		lLegT = CFrame.Angles(0.52 * squash, 0, math.rad(-10 * squash))
		rLegT = CFrame.Angles(-0.36 * squash, 0, math.rad(10 * squash))
		lArmT = CFrame.Angles(-0.42 * squash, 0, math.rad(-28 * squash))
		rArmT = CFrame.Angles(0.35 * squash, 0, math.rad(28 * squash))

	elseif state == "Dash" then
		-- Avanco aerodinamico intenso para frente (-Z): tronco bem inclinado, pernas em passada larga
		rootT = CFrame.new(0, -0.22, -0.38) * CFrame.Angles(-p.dashLean, 0, bank)
		neckT = CFrame.Angles(p.dashLean * 0.72 + headP, headY, 0)
		lLegT = CFrame.Angles(0.86, 0, math.rad(-8))
		rLegT = CFrame.Angles(-0.92, 0, math.rad(8))
		lArmT = CFrame.Angles(-0.95, 0, math.rad(-22))
		rArmT = CFrame.Angles(-0.68, 0, math.rad(24))
		wpnRT = CFrame.Angles(math.rad(-16), 0, math.rad(12))

	elseif state == "DashRecover" then
		-- Desaceleracao/frenagem apos dash antes de voltar ao movimento
		local rec = 1 - a
		rootT = CFrame.new(0, -0.18 * rec, 0.14 * rec) * CFrame.Angles(0.18 * rec, 0, 0)
		neckT = CFrame.Angles(-0.10 * rec + headP, headY, 0)
		lLegT = CFrame.Angles(0.45 * rec, 0, math.rad(-6))
		rLegT = CFrame.Angles(-0.32 * rec, 0, math.rad(6))
		lArmT = CFrame.Angles(0.32 * rec, 0, math.rad(-18 * rec))
		rArmT = CFrame.Angles(0.48 * rec, 0, math.rad(16 * rec))

	elseif state == "Windup" then
		-- Antecipacao clara de ataque: tronco gira para tras, arma sobe/recua telegrafando o golpe!
		local coil = math.sin(math.clamp(a, 0, 1) * math.pi * 0.5)
		if profileKey == "MiniBoss_N4" then
			-- Mini Boss abre ambas as foices bem largas para o corte em X!
			rootT = CFrame.new(0, -0.35 * coil, 0.35 * coil) * CFrame.Angles(0.24 * coil, 0, 0)
			neckT = CFrame.Angles(-0.18 * coil + headP, headY, 0)
			lArmT = CFrame.Angles(math.rad(72 * coil), 0, math.rad(-76 * coil))
			rArmT = CFrame.Angles(math.rad(72 * coil), 0, math.rad(76 * coil))
			lLegT = CFrame.Angles(0.42 * coil, 0, math.rad(-12))
			rLegT = CFrame.Angles(-0.42 * coil, 0, math.rad(12))
		elseif profileKey == "FinalBoss_N5" then
			-- Boss Final ergue a Alabarda majestosamente alto antes do corte celeste
			rootT = CFrame.new(0, 0.45 * coil, 0.28 * coil) * CFrame.Angles(0.22 * coil, math.rad(-36 * coil), 0)
			neckT = CFrame.Angles(-0.12 * coil + headP, math.rad(30 * coil) + headY, 0)
			rArmT = CFrame.Angles(math.rad(158 * coil), math.rad(18 * coil), math.rad(28 * coil))
			lArmT = CFrame.Angles(math.rad(65 * coil), 0, math.rad(-42 * coil))
			lLegT = CFrame.Angles(0.25 * coil, 0, math.rad(-8))
			rLegT = CFrame.Angles(-0.30 * coil, 0, math.rad(8))
		else
			rootT = CFrame.new(0, -0.20 * coil, 0.26 * coil) * CFrame.Angles(0.20 * coil, math.rad(-38 * coil), 0)
			neckT = CFrame.Angles(-0.12 * coil + headP, math.rad(32 * coil) + headY, 0)
			rArmT = CFrame.Angles(math.rad(142 * coil), math.rad(22 * coil), math.rad(28 * coil))
			lArmT = CFrame.Angles(math.rad(48 * coil), 0, math.rad(-26 * coil))
			lLegT = CFrame.Angles(0.36 * coil, 0, math.rad(-8))
			rLegT = CFrame.Angles(-0.40 * coil, 0, math.rad(8))
		end

	elseif state == "Strike" or state == "Special" then
		-- CORPO INTEIRO participa do golpe, SEMPRE atacando para FRENTE (-Z) na direcao da mira!
		local arc = math.sin(a * math.pi)
		local sweep = math.clamp(a * 1.15, 0, 1)
		local step = if state == "Special" then 5 else (comboStep or 1)

		if profileKey == "MiniBoss_N4" and step == 2 then
			-- Mini Boss Padrao 2: Giro completo 360 graus com foices + chicote das caudas!
			local spin = a * math.pi * 2
			rootT = CFrame.new(0, 0.25 * arc, -0.55 * arc) * CFrame.Angles(-0.22 * arc, spin, 0)
			lArmT = CFrame.Angles(math.rad(78), 0, math.rad(-74))
			rArmT = CFrame.Angles(math.rad(78), 0, math.rad(74))
			lLegT = CFrame.Angles(0.40 * arc, 0, math.rad(-14))
			rLegT = CFrame.Angles(-0.40 * arc, 0, math.rad(14))
		elseif profileKey == "MiniBoss_N4" then
			-- Mini Boss Foices Gemeas em X cruzado a frente (-Z)!
			rootT = CFrame.new(0, -0.18 * arc, -0.75 * arc) * CFrame.Angles(-0.34 * arc, 0, 0)
			neckT = CFrame.Angles(0.24 * arc + headP, headY, 0)
			rArmT = CFrame.Angles(math.rad(128 - 145 * sweep), math.rad(-68 * sweep), math.rad(48 * (1 - sweep)))
			lArmT = CFrame.Angles(math.rad(128 - 145 * sweep), math.rad(68 * sweep), math.rad(-48 * (1 - sweep)))
			lLegT = CFrame.Angles(-0.55 * arc, 0, math.rad(-10))
			rLegT = CFrame.Angles(0.62 * arc, 0, math.rad(10))
			wpnRT = CFrame.Angles(math.rad(38 * arc), 0, 0)
			wpnLT = CFrame.Angles(math.rad(38 * arc), 0, 0)
		elseif step == 1 then
			-- GOLPE 1: Corte diagonal direita -> esquerda com passo firme a frente (-Z) e torcao completa do tronco
			local torsoYaw = math.rad(-42 + 96 * sweep) -- gira da direita para esquerda (+Y)
			rootT = CFrame.new(0, -0.14 * arc, -0.55 * arc) * CFrame.Angles(-0.24 * arc, torsoYaw, -0.10 * arc)
			neckT = CFrame.Angles(0.16 * arc + headP, -torsoYaw * 0.65 + headY, 0)
			rArmT = CFrame.Angles(math.rad(122 - 128 * sweep), math.rad(-54 + 115 * sweep), math.rad(44 - 58 * sweep))
			lArmT = CFrame.Angles(math.rad(-42 * arc), 0, math.rad(-32 * arc))
			rLegT = CFrame.Angles(0.58 * arc, 0, math.rad(6))
			lLegT = CFrame.Angles(-0.52 * arc, 0, math.rad(-6))
			wpnRT = CFrame.Angles(math.rad(42 * arc), math.rad(18 * arc), 0)
		elseif step == 2 then
			-- GOLPE 2: Corte ascendente cruzado esquerda -> direita (continuidade direta do Golpe 1!)
			local torsoYaw = math.rad(48 - 102 * sweep)
			rootT = CFrame.new(0, 0.16 * arc, -0.62 * arc) * CFrame.Angles(0.12 * arc, torsoYaw, 0.12 * arc)
			neckT = CFrame.Angles(-0.08 * arc + headP, -torsoYaw * 0.65 + headY, 0)
			rArmT = CFrame.Angles(math.rad(18 + 135 * sweep), math.rad(58 - 118 * sweep), math.rad(-22 + 64 * sweep))
			lArmT = CFrame.Angles(math.rad(64 * arc), 0, math.rad(-34 * arc))
			lLegT = CFrame.Angles(0.62 * arc, 0, math.rad(-6))
			rLegT = CFrame.Angles(-0.50 * arc, 0, math.rad(6))
			wpnRT = CFrame.Angles(math.rad(36 * arc), math.rad(-22 * arc), 0)
		elseif step == 3 then
			-- GOLPE 3: Ciclone giratorio 360 graus com corpo inteiro e estocada a frente!
			local spin = sweep * math.pi * 2
			rootT = CFrame.new(0, 0.28 * arc, -0.68 * arc) * CFrame.Angles(-0.20 * arc, spin, 0)
			neckT = CFrame.Angles(0.12 * arc + headP, headY, 0)
			rArmT = CFrame.Angles(math.rad(88), math.rad(-20), math.rad(68))
			lArmT = CFrame.Angles(math.rad(72), math.rad(20), math.rad(-62))
			lLegT = CFrame.Angles(0.45 * arc, 0, math.rad(-14))
			rLegT = CFrame.Angles(-0.45 * arc, 0, math.rad(14))
			wpnRT = CFrame.Angles(math.rad(55 * arc), 0, 0)
		elseif step == 5 then
			-- ESPECIAL (Florada): Investida veloz com corte duplo cruzado e salto final
			local slam = math.clamp((a - 0.30) / 0.70, 0, 1)
			local hop = math.sin(math.clamp(a / 0.55, 0, 1) * math.pi) * 1.15
			local spin = math.clamp(a / 0.55, 0, 1) * math.pi * 2
			rootT = CFrame.new(0, hop - 0.32 * slam, -0.82 * slam) * CFrame.Angles(-0.36 * slam, spin, 0)
			neckT = CFrame.Angles(0.24 * slam + headP, headY, 0)
			rArmT = CFrame.Angles(math.rad(165 - 195 * slam), math.rad(-20), math.rad(42 * (1 - slam)))
			lArmT = CFrame.Angles(math.rad(152 - 175 * slam), math.rad(20), math.rad(-42 * (1 - slam)))
			lLegT = CFrame.Angles(0.55 * (1 - slam) - 0.42 * slam, 0, math.rad(-12))
			rLegT = CFrame.Angles(-0.48 * (1 - slam) + 0.58 * slam, 0, math.rad(12))
			wpnRT = CFrame.Angles(math.rad(52 * slam), 0, 0)
		else
			-- GOLPE 4: Salto curto + Golpe descendente pesado com as duas maos a frente (-Z)!
			local slam = math.clamp((a - 0.32) / 0.68, 0, 1)
			local liftY = math.sin(math.clamp(a / 0.42, 0, 1) * math.pi) * 0.95
			rootT = CFrame.new(0, liftY - 0.38 * slam, -0.72 * slam) * CFrame.Angles(0.26 * (1 - slam) - 0.52 * slam, 0, 0)
			neckT = CFrame.Angles(-0.18 * (1 - slam) + 0.36 * slam + headP, headY, 0)
			rArmT = CFrame.Angles(math.rad(166 - 205 * slam), math.rad(-12 * slam), math.rad(18 * (1 - slam)))
			lArmT = CFrame.Angles(math.rad(158 - 192 * slam), math.rad(12 * slam), math.rad(-18 * (1 - slam)))
			lLegT = CFrame.Angles(0.48 * (1 - slam) - 0.38 * slam, 0, math.rad(-10))
			rLegT = CFrame.Angles(-0.40 * (1 - slam) + 0.54 * slam, 0, math.rad(10))
			wpnRT = CFrame.Angles(math.rad(48 * slam), 0, 0)
		end

	elseif state == "Recover" then
		-- Recuperacao suave apos golpe antes de voltar a postura de combate/movimento
		local rec = 1 - a
		rootT = CFrame.new(0, -0.16 * rec, -0.12 * rec) * CFrame.Angles(-0.18 * rec, math.rad(16 * rec), 0)
		neckT = CFrame.Angles(0.10 * rec + headP, headY, 0)
		rArmT = CFrame.Angles(math.rad(28 * rec), 0, math.rad(14 * rec))
		lArmT = CFrame.Angles(math.rad(-18 * rec), 0, math.rad(-14 * rec))
		lLegT = CFrame.Angles(-0.20 * rec, 0, 0)
		rLegT = CFrame.Angles(0.22 * rec, 0, 0)

	elseif state == "HitReactLight" then
		-- Reacao leve a impacto: cabeca e tronco recuam para tras (+Z) e estabilizam rapido
		local snap = math.sin(a * math.pi)
		rootT = CFrame.new(0, -0.10 * snap, 0.38 * snap) * CFrame.Angles(0.32 * snap, math.rad(-18 * snap), 0.14 * snap)
		neckT = CFrame.Angles(0.38 * snap + headP, math.rad(18 * snap) + headY, 0)
		lArmT = CFrame.Angles(math.rad(35 * snap), 0, math.rad(-32 * snap))
		rArmT = CFrame.Angles(math.rad(25 * snap), 0, math.rad(32 * snap))
		lLegT = CFrame.Angles(0.24 * snap, 0, 0)
		rLegT = CFrame.Angles(-0.20 * snap, 0, 0)

	elseif state == "HitReactHeavy" then
		-- Reacao pesada a Critico / Especial / Golpe 4: forte recuo de corpo inteiro!
		local snap = math.sin(a * math.pi)
		rootT = CFrame.new(0, -0.28 * snap, 0.85 * snap) * CFrame.Angles(0.58 * snap, math.rad(26 * snap), -0.22 * snap)
		neckT = CFrame.Angles(0.55 * snap + headP, math.rad(-22 * snap) + headY, 0)
		lArmT = CFrame.Angles(math.rad(78 * snap), 0, math.rad(-54 * snap))
		rArmT = CFrame.Angles(math.rad(72 * snap), 0, math.rad(54 * snap))
		lLegT = CFrame.Angles(0.48 * snap, 0, math.rad(-12 * snap))
		rLegT = CFrame.Angles(-0.42 * snap, 0, math.rad(12 * snap))

	elseif state == "Defeated" then
		-- Animacao completa de derrota/morte: corpo desaba para tras no chao
		local fall = math.clamp(a * 1.4, 0, 1)
		local ease = 1 - (1 - fall) * (1 - fall)
		rootT = CFrame.new(0, -2.4 * ease, 1.8 * ease) * CFrame.Angles(math.rad(84 * ease), math.rad(14 * ease), math.rad(-12 * ease))
		neckT = CFrame.Angles(math.rad(24 * ease), math.rad(22 * ease), 0)
		lArmT = CFrame.Angles(math.rad(45 * ease), 0, math.rad(-58 * ease))
		rArmT = CFrame.Angles(math.rad(38 * ease), 0, math.rad(62 * ease))
		lLegT = CFrame.Angles(math.rad(18 * ease), 0, math.rad(-18 * ease))
		rLegT = CFrame.Angles(math.rad(12 * ease), 0, math.rad(22 * ease))

	elseif state == "SpinWindup" then
		-- N.2 Ciclone: agacha, recolhe o bastao florido atras do corpo e gira o tronco no sentido oposto (antecipacao)
		local coil = math.sin(math.clamp(a, 0, 1) * math.pi * 0.5)
		local tremble = math.sin(t * 38) * 0.03 * coil
		rootT = CFrame.new(0, -0.45 * coil, 0.10 * coil) * CFrame.Angles(0.16 * coil, math.rad(-70 * coil) + tremble, 0)
		neckT = CFrame.Angles(-0.10 * coil + headP, math.rad(58 * coil), 0)
		rArmT = CFrame.Angles(math.rad(70 * coil), math.rad(-40 * coil), math.rad(86 * coil))
		lArmT = CFrame.Angles(math.rad(40 * coil), 0, math.rad(-70 * coil))
		lLegT = CFrame.Angles(0.45 * coil, 0, math.rad(-16 * coil))
		rLegT = CFrame.Angles(-0.30 * coil, 0, math.rad(16 * coil))
		wpnRT = CFrame.Angles(math.rad(-30 * coil), 0, math.rad(-20 * coil))

	elseif state == "Spin" then
		-- Giro continuo com bracos abertos, cabeca atrasada (forca centrifuga) e passinhos para manter equilibrio
		local spin = t * 15.5
		local hop = math.abs(math.sin(t * 15.5)) * 0.16
		local wobble = math.sin(t * 7.75) * 0.10
		rootT = CFrame.new(0, -0.15 + hop, 0) * CFrame.Angles(-0.10 + wobble * 0.4, spin, wobble)
		neckT = CFrame.Angles(0.10 + headP, math.rad(-38), -wobble * 1.4)
		rArmT = CFrame.Angles(math.rad(10), math.rad(-8), math.rad(96 + math.sin(t * 31) * 6))
		lArmT = CFrame.Angles(math.rad(10), math.rad(8), math.rad(-92 - math.sin(t * 31) * 6))
		lLegT = CFrame.Angles(math.sin(t * 31) * 0.35, 0, math.rad(-14))
		rLegT = CFrame.Angles(-math.sin(t * 31) * 0.35, 0, math.rad(14))
		wpnRT = CFrame.Angles(math.rad(-80), 0, 0)

	elseif state == "Dizzy" then
		-- Recuperacao tonta apos o ciclone: cabeca em circulos, bracos soltos (janela de punicao legivel)
		local sway = math.sin(t * 5.2)
		local sway2 = math.cos(t * 5.2)
		rootT = CFrame.new(sway * 0.12, -0.18, 0) * CFrame.Angles(0.12 + sway2 * 0.06, sway * 0.18, sway * 0.16)
		neckT = CFrame.Angles(-0.2 + sway2 * 0.22, sway * 0.4, sway * 0.3)
		rArmT = CFrame.Angles(math.rad(-6), 0, math.rad(22 + sway * 10))
		lArmT = CFrame.Angles(math.rad(-6), 0, math.rad(-22 + sway * 10))
		lLegT = CFrame.Angles(0.12 + sway * 0.1, 0, math.rad(-8))
		rLegT = CFrame.Angles(-0.12 - sway * 0.1, 0, math.rad(8))

	elseif state == "Cast" then
		-- N.3 Esfera de Petalas: reune energia acima da cabeca e arremessa com o corpo inteiro
		local gather = math.clamp(a / 0.72, 0, 1)
		local throw = math.clamp((a - 0.72) / 0.28, 0, 1)
		rootT = CFrame.new(0, 0.10 * gather - 0.25 * throw, 0.25 * gather - 0.55 * throw) * CFrame.Angles(0.22 * gather - 0.42 * throw, math.rad(-18 * gather + 14 * throw), 0)
		neckT = CFrame.Angles(0.28 * gather - 0.2 * throw + headP, headY, 0)
		rArmT = CFrame.Angles(math.rad(165 * gather - 120 * throw), math.rad(-10), math.rad(20 - 14 * throw))
		lArmT = CFrame.Angles(math.rad(150 * gather - 110 * throw), math.rad(10), math.rad(-20 + 14 * throw))
		lLegT = CFrame.Angles(-0.25 * gather + 0.5 * throw, 0, math.rad(-8))
		rLegT = CFrame.Angles(0.30 * gather - 0.45 * throw, 0, math.rad(8))
		wpnRT = CFrame.Angles(math.rad(-20 * gather), 0, 0)

	elseif state == "Summon" then
		-- 14/12 N.3 Flor Predatoria: ergue o bastao com as duas maos e o crava no chao num agachamento pesado; segura
		-- cravado (a flor brota pela forca das raizes)
		local lift = math.sin(math.clamp(a / 0.55, 0, 1) * math.pi * 0.5)
		local drive = math.clamp((a - 0.55) / 0.18, 0, 1)
		drive = 1 - (1 - drive) ^ 3
		local hold = math.clamp((a - 0.73) / 0.27, 0, 1)
		local pulse = math.sin(t * 22) * 0.02 * hold
		rootT = CFrame.new(0, 0.12 * lift - 0.75 * drive, 0.1 * lift - 0.15 * drive) * CFrame.Angles(-0.12 * lift + 0.5 * drive + pulse, 0, 0)
		neckT = CFrame.Angles(0.25 * lift - 0.35 * drive + headP, headY, 0)
		rArmT = CFrame.Angles(math.rad(170 * lift - 120 * drive), math.rad(-14), math.rad(12))
		lArmT = CFrame.Angles(math.rad(165 * lift - 115 * drive), math.rad(14), math.rad(-12))
		lLegT = CFrame.Angles(-0.1 * lift + 0.85 * drive, 0, math.rad(-10 - 6 * drive))
		rLegT = CFrame.Angles(0.05 * lift - 0.55 * drive, 0, math.rad(10 + 6 * drive))
		wpnRT = CFrame.Angles(math.rad(-90 * drive), 0, 0)

	elseif state == "TailWindup" or state == "TailStrike" or state == "Grabbing" then
		-- Corpo acompanha a cauda: abaixa o centro de gravidade e gira o quadril para o lado da cauda ativa
		local coil = if state == "TailWindup" then math.sin(math.clamp(a, 0, 1) * math.pi * 0.5) else 1 - a * 0.6
		local side = comboStep or 1
		rootT = CFrame.new(0, -0.38 * coil, 0.2 * coil) * CFrame.Angles(0.18 * coil, math.rad(-24 * side * coil), math.rad(6 * side * coil))
		neckT = CFrame.Angles(0.12 * coil + headP, math.rad(18 * side * coil) + headY, 0)
		if profileKey == "FinalBoss_N5" then
			-- Agarrao do chefe: braco livre estende a garra para frente
			lArmT = CFrame.Angles(math.rad(95 * coil), math.rad(18 * coil), math.rad(-14 * coil))
			rArmT = CFrame.Angles(math.rad(40 * coil), 0, math.rad(30 * coil))
		else
			lArmT = CFrame.Angles(math.rad(55 * coil), 0, math.rad(-60 * coil))
			rArmT = CFrame.Angles(math.rad(55 * coil), 0, math.rad(60 * coil))
		end
		lLegT = CFrame.Angles(0.40 * coil, 0, math.rad(-14))
		rLegT = CFrame.Angles(-0.35 * coil, 0, math.rad(14))

	elseif state == "Stunned" then
		-- Interrompido: recua desequilibrado, cabeca baixa
		local snap = math.sin(math.clamp(a * 2, 0, 1) * math.pi * 0.5)
		local shake = math.sin(t * 24) * 0.04
		rootT = CFrame.new(0, -0.4 * snap, 0.5 * snap) * CFrame.Angles(0.35 * snap + shake, 0, shake)
		neckT = CFrame.Angles(-0.35 * snap, shake * 3, 0)
		lArmT = CFrame.Angles(math.rad(-10), 0, math.rad(-30 * snap))
		rArmT = CFrame.Angles(math.rad(-10), 0, math.rad(30 * snap))
		lLegT = CFrame.Angles(0.3 * snap, 0, math.rad(-10))
		rLegT = CFrame.Angles(-0.2 * snap, 0, math.rad(10))

	elseif state == "FuryTransform" then
		-- Transformacao da Furia: curva-se (antecipacao), depois arqueia para tras com bracos abertos (apice)
		local crouch = math.clamp(a / 0.45, 0, 1)
		local roar = math.clamp((a - 0.45) / 0.35, 0, 1)
		local tremor = math.sin(t * 46) * 0.035 * roar
		rootT = CFrame.new(0, -0.6 * crouch + 0.7 * roar, 0) * CFrame.Angles(-0.45 * crouch + 0.85 * roar + tremor, tremor, tremor)
		neckT = CFrame.Angles(-0.3 * crouch + 0.55 * roar, 0, 0)
		lArmT = CFrame.Angles(math.rad(-20 * crouch + 60 * roar), 0, math.rad(-20 - 80 * roar))
		rArmT = CFrame.Angles(math.rad(-20 * crouch + 60 * roar), 0, math.rad(20 + 80 * roar))
		lLegT = CFrame.Angles(0.35 * crouch - 0.2 * roar, 0, math.rad(-12 - 6 * roar))
		rLegT = CFrame.Angles(-0.25 * crouch + 0.2 * roar, 0, math.rad(12 + 6 * roar))

	elseif state == "Waves" then
		-- 10/12: Ressonancia Tung refeita (1.55s): antecipacao -> batida 1 (corte diagonal da direita) -> batida 2 (revés
		-- encadeado no embalo) -> salto curto com o bastao acima da cabeca -> batida 3 (golpe no chao) -> recuperacao.
		-- Quadros-chave com aceleracao para dentro de cada batida e desaceleracao no acompanhamento (sem "travadas").
		-- Canais: rootY rootZ rootP rootYaw neckP neckY rAx rAy rAz lAx lAy lAz lLeg rLeg wpn
		local K = WAVES_KEYS
		local i = 1
		while i < #K - 1 and a >= K[i + 1][1] do
			i += 1
		end
		local k0, k1 = K[i], K[i + 1]
		local u = math.clamp((a - k0[1]) / math.max(1e-3, k1[1] - k0[1]), 0, 1)
		if k1[17] == 1 then
			u = u * u * u -- golpe: acelera ate a batida
		elseif k1[17] == 2 then
			u = 1 - (1 - u) ^ 3 -- acompanhamento: sai rapido e assenta
		else
			u = u * u * (3 - 2 * u)
		end
		local function ch(c)
			return k0[c] + (k1[c] - k0[c]) * u
		end
		local R = math.rad
		rootT = CFrame.new(0, ch(2), ch(3)) * CFrame.Angles(R(ch(4)), R(ch(5)), 0)
		neckT = CFrame.Angles(R(ch(6)) + headP, R(ch(7)) + headY, 0)
		rArmT = CFrame.Angles(R(ch(8)), R(ch(9)), R(ch(10)))
		lArmT = CFrame.Angles(R(ch(11)), R(ch(12)), R(ch(13)))
		lLegT = CFrame.Angles(ch(14), 0, R(-8))
		rLegT = CFrame.Angles(ch(15), 0, R(8))
		wpnRT = CFrame.Angles(R(ch(16)), 0, 0)

	elseif state == "Flourish" then
		-- Finalizacao acrobatica: impulso, mortal para tras em espiral e pouso com batida no chao
		local launch = math.clamp(a / 0.18, 0, 1)
		local flip = math.clamp((a - 0.12) / 0.55, 0, 1)
		local land = math.clamp((a - 0.67) / 0.33, 0, 1)
		local ease = flip * flip * (3 - 2 * flip)
		local liftY = math.sin(flip * math.pi) * 2.6
		rootT = CFrame.new(0, liftY - 0.5 * math.sin(land * math.pi), 0) * CFrame.Angles(-ease * math.pi * 2 + (-0.25 * launch) * (1 - flip), ease * math.pi * 0.5, 0)
		neckT = CFrame.Angles(0.2 * flip * (1 - flip) * 4 + headP, 0, 0)
		local tuck = math.sin(flip * math.pi)
		lLegT = CFrame.Angles(1.3 * tuck, 0, math.rad(-10))
		rLegT = CFrame.Angles(1.1 * tuck - 0.3 * land, 0, math.rad(10))
		lArmT = CFrame.Angles(math.rad(60 * tuck - 30 * land), 0, math.rad(-40 * tuck))
		rArmT = CFrame.Angles(math.rad(150 * (1 - land) * tuck + 160 * land - 200 * land * land), 0, math.rad(30 * tuck))
		wpnRT = CFrame.Angles(math.rad(50 * land), 0, 0)

	elseif state == "Grabbed" then
		-- Preso pela cauda/garra: pernas balancando, bracos tentando se soltar
		local kick = math.sin(t * 12)
		rootT = CFrame.new(0, 0, 0) * CFrame.Angles(0.15, kick * 0.08, kick * 0.06)
		neckT = CFrame.Angles(-0.25, kick * 0.2, 0)
		lLegT = CFrame.Angles(kick * 0.6, 0, math.rad(-12))
		rLegT = CFrame.Angles(-kick * 0.6, 0, math.rad(12))
		lArmT = CFrame.Angles(math.rad(140 + kick * 20), 0, math.rad(-20))
		rArmT = CFrame.Angles(math.rad(140 - kick * 20), 0, math.rad(20))

	elseif state == "Thrown" then
		-- Arremessado: rodopio corporal (o personagem continua controlavel apos a recuperacao)
		local tumble = t * 9
		rootT = CFrame.Angles(tumble, 0, math.sin(tumble) * 0.3)
		neckT = CFrame.Angles(-0.3, 0, 0)
		lLegT = CFrame.Angles(0.6, 0, math.rad(-25))
		rLegT = CFrame.Angles(-0.4, 0, math.rad(25))
		lArmT = CFrame.Angles(math.rad(100), 0, math.rad(-60))
		rArmT = CFrame.Angles(math.rad(100), 0, math.rad(60))

	elseif state == "CombatIdle" or state == "Observe" then
		-- Postura alerta de combate/observacao: respiracao mais ativa, arma pronta, peso na frente
		local breathe = math.sin(t * p.idleSpeed * 1.35)
		local shift = math.sin(t * p.idleSpeed * 0.65)
		rootT = CFrame.new(shift * 0.08, -0.10 + breathe * p.idleBob * 1.2, 0)
			* CFrame.Angles(-0.08 + breathe * 0.03, math.rad(7) + shift * 0.04, shift * 0.02)
		neckT = CFrame.Angles(0.06 + headP + breathe * 0.04, math.rad(-6) + headY, 0)
		lLegT = CFrame.Angles(0.22, 0, math.rad(-6))
		rLegT = CFrame.Angles(-0.22, 0, math.rad(6))
		lArmT = CFrame.Angles(math.rad(34) + breathe * 0.08, 0, math.rad(-18))
		rArmT = CFrame.Angles(math.rad(44) - breathe * 0.08, math.rad(-14), math.rad(18))
		wpnRT = p.combatWeaponHold

	else
		-- Idle natural com respiracao perceptivel + variacoes periodicas sutis de postura e olhar
		local breathe = math.sin(t * p.idleSpeed)
		local shift = math.sin(t * p.idleSpeed * 0.42)
		local headScan = math.sin(t * p.idleSpeed * 0.34) * p.idleHeadScan
		local headNod = math.sin(t * p.idleSpeed * 0.21) * 0.06
		-- Variacao sutil de ajuste de postura a cada ~8s (sem exageros)
		local postureWave = math.max(0, math.sin(t * 0.40)) ^ 4
		rootT = CFrame.new(shift * 0.07, breathe * p.idleBob, 0)
			* CFrame.Angles(-breathe * 0.035, shift * 0.055 + postureWave * 0.08, shift * 0.03)
		neckT = CFrame.Angles(breathe * 0.05 + headNod + headP, headScan + headY - postureWave * 0.10, shift * 0.04)
		lArmT = CFrame.Angles(breathe * 0.08 + 0.05, 0, math.rad(-8) - breathe * 0.04)
		rArmT = CFrame.Angles(math.rad(24) - breathe * 0.08 + postureWave * 0.08, math.rad(-6), math.rad(12) + breathe * 0.04)
		lLegT = CFrame.Angles(shift * 0.04, 0, math.rad(-2))
		rLegT = CFrame.Angles(-shift * 0.04, 0, math.rad(2))
		wpnRT = CFrame.Angles(breathe * 0.05 + postureWave * 0.12, 0, 0)
	end

	return rootT, neckT, lArmT, rArmT, lLegT, rLegT, wpnRT, wpnLT, p.blendRate
end

return AnimationProfiles
