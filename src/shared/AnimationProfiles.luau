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
		legSwingWalk = 0.62,
		legSwingRun = 0.94,
		legSwingSprint = 1.18,
		armSwingWalk = 0.52,
		armSwingRun = 0.84,
		armSwingSprint = 1.06,
		runLean = 0.22,
		sprintLean = 0.34,
		turnBank = 0.26,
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
function AnimationProfiles.evaluatePose(profileKey, state, clock, phaseSeed, moveSpeedNorm, comboStep, actionAlpha, lookYaw, lookPitch, turnRate)
	local p = AnimationProfiles.PROFILES[profileKey] or AnimationProfiles.PROFILES.PlayerTungTung
	local t = clock + (phaseSeed or 0)
	local sNorm = math.clamp(moveSpeedNorm or 0, 0, 1)
	local a = math.clamp(actionAlpha or 0, 0, 1)
	local bank = math.clamp(-(turnRate or 0) * p.turnBank, -0.28, 0.28)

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
		local bobY = lift * (if isSprint then 0.34 elseif isRun then 0.26 else 0.14) * math.max(0.45, sNorm)
		local flankRoll = if isFlank then math.sin(t * freq * 0.5) * 0.14 else 0

		rootT = CFrame.new(0, bobY, 0) * CFrame.Angles(forwardLean, stride * 0.14, bank + flankRoll)
		neckT = CFrame.Angles(-forwardLean * 0.65 + headP, headY - stride * 0.08, -bank * 0.45)

		-- Pernas em passo alternado real (+rx = perna vai para frente -Z, -rx = perna vai para tras +Z)
		lLegT = CFrame.Angles(stride * legAmp, 0, math.rad(-3))
		rLegT = CFrame.Angles(-stride * legAmp, 0, math.rad(3))

		-- Bracos em contra-balanco natural (braco direito empunha arma pronto para agir)
		local armForwardBias = if isSprint then 0.28 elseif isRun then 0.18 else 0.08
		lArmT = CFrame.Angles(-stride * armAmp + armForwardBias, 0, math.rad(-10))
		rArmT = CFrame.Angles(stride * armAmp * 0.65 + armForwardBias + 0.18, 0, math.rad(12))
		wpnRT = CFrame.Angles(math.rad(-12 + stride * 12), 0, 0)
		wpnLT = CFrame.Angles(math.rad(-10 - stride * 12), 0, 0)

	elseif state == "Jump" then
		-- Decolagem energetica: tronco levemente erguido, uma perna erguida a frente, bracos subindo
		rootT = CFrame.new(0, 0.26, 0) * CFrame.Angles(0.10, 0, bank * 0.6)
		neckT = CFrame.Angles(0.12 + headP, headY, 0)
		lLegT = CFrame.Angles(p.jumpTuck, 0, math.rad(-6))       -- joelho/perna esquerda sobe a frente (-Z)
		rLegT = CFrame.Angles(-p.jumpTuck * 0.55, 0, math.rad(6)) -- perna direita estendida atras (+Z)
		lArmT = CFrame.Angles(math.rad(115), 0, math.rad(-24))    -- bracos sobem a frente/cima
		rArmT = CFrame.Angles(math.rad(92), 0, math.rad(22))
		wpnRT = CFrame.Angles(math.rad(-25), 0, 0)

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
		wpnRT = CFrame.Angles(math.rad(-42), 0, math.rad(18))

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

	elseif state == "CombatIdle" or state == "Observe" then
		-- Postura alerta de combate/observacao: respiracao mais ativa, arma pronta, peso na frente
		local breathe = math.sin(t * p.idleSpeed * 1.35)
		local shift = math.sin(t * p.idleSpeed * 0.65)
		rootT = CFrame.new(shift * 0.08, -0.10 + breathe * p.idleBob * 1.2, 0)
			* CFrame.Angles(-0.08 + breathe * 0.03, math.rad(16) + shift * 0.05, shift * 0.03)
		neckT = CFrame.Angles(0.06 + headP + breathe * 0.04, math.rad(-14) + headY, 0)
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
		rArmT = CFrame.Angles(-breathe * 0.08 + 0.10 + postureWave * 0.14, 0, math.rad(9) + breathe * 0.04)
		lLegT = CFrame.Angles(shift * 0.04, 0, math.rad(-2))
		rLegT = CFrame.Angles(-shift * 0.04, 0, math.rad(2))
		wpnRT = CFrame.Angles(breathe * 0.05 + postureWave * 0.12, 0, 0)
	end

	return rootT, neckT, lArmT, rArmT, lLegT, rLegT, wpnRT, wpnLT, p.blendRate
end

return AnimationProfiles
