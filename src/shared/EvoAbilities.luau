--!strict
-- Habilidades das evolucoes (09/12). Fonte unica de balanceamento lida pelo servidor (autoridade: ativacao, recarga,
-- energia, alvo, distancia, dano e estado) e pelo cliente (HUD e efeitos visuais; nunca decide dano).
-- Unidades: tempo em segundos, distancias em studs (1 m = 3.57 studs), dano = multiplicador do golpe base do jogador.
local M = 3.57
local A = {}

export type Ability = {
	id: string,
	name: string,
	short: string,
	evo: number,
	slot: number,
	cd: number,
	energy: number,
	range: number,
	lock: number, -- tempo total em que o personagem fica preso na habilidade
	color: Color3,
	color2: Color3,
	[string]: any,
}

A.M = M

A.LIST = {
	-- ===================== SAKURA (Evo1: Tung Tung Florescer) =====================
	{
		-- 10/12: Energia das Petalas — espada erguida, uma flor de energia desabrocha acima da lamina por 3 s com petalas
		-- orbitando; no golpe descendente a flor e lancada como cometa ate o alvo (acerto direto + explosao de petalas)
		id = "SakuraBladeCharge", name = "Energia das Petalas", short = "ENERGIA DAS\nPETALAS", evo = 1, slot = 1,
		cd = 10, energy = 30, range = 60, lock = 4.3, moveT = 3.0,
		charge = 3.0, releaseT = 3.0, launchT = 3.24, orbSpeed = 92, flightMin = 0.28, flightMax = 0.6,
		dmgStrike = 3.2, dmgBurst = 1.4, burstR = 12,
		color = Color3.fromRGB(255, 150, 205), color2 = Color3.fromRGB(255, 240, 248),
	},
	-- ===================== SAKURA (Evo2: Tung Tung Coroa de Petalas) =====================
	{
		-- 10/12: Evolucao da Energia das Petalas — espada erguida com as duas maos; petalas orbitam o corpo inteiro num
		-- circulo de 5 m, corpo e espada brilham e uma espada colossal de energia se forma envolvendo a arma (>= 5 s).
		-- O corte lanca uma onda larga pelo chao (dano por passagem) e uma florada explosiva no alvo (dano separado).
		id = "SakuraPetalEvolution", name = "Evolucao da Energia das Petalas", short = "EVOLUCAO\nDAS PETALAS", evo = 2, slot = 1,
		cd = 14, energy = 40, range = 70, lock = 6.2, moveT = 4.4,
		orbitR = 5 * M, bladeT = 1.2, releaseT = 4.4, slamT = 4.78, bladeLen = 24,
		waveSpeed = 78, laneW = 7, waveMin = 14, dmgWave = 2.4, burstR = 16, dmgBurst = 2.2,
		color = Color3.fromRGB(255, 120, 196), color2 = Color3.fromRGB(255, 236, 246),
	},
	{
		-- 10/12: Espadas de Sakura — petalas sobem do chao e constroem seis espadas de energia, uma a uma; elas apontam e
		-- sao lancadas no alvo. Onde cada espada crava nasce uma flor gigante ou uma arvorezinha de sakura (~2 s).
		id = "SakuraSwords", name = "Espadas de Sakura", short = "ESPADAS\nDE SAKURA", evo = 2, slot = 2,
		cd = 16, energy = 45, range = 70, lock = 5.4, moveT = 5.4,
		formT = 0.75, formEach = 0.24, formDur = 1.1, launchT = 3.35, launchGap = 0.15, slotH = 8,
		swords = 6, swordSpeed = 105, dmgSword = 0.75, swordR = 6, bloomLife = 2.0,
		color = Color3.fromRGB(255, 140, 200), color2 = Color3.fromRGB(255, 236, 246),
	},
	-- ===================== VULCAO (Evo3: Brasa Viva) =====================
	{
		-- 10/12: Investida Vulcanica — agacha (o chao racha), salta alto ate o alvo carregando a arma em magma no ar e
		-- explode no pouso: impacto direto + erupcao (geiseres) em anel como dano separado
		id = "VolcanicLeap", name = "Investida Vulcanica", short = "INVESTIDA\nVULCANICA", evo = 3, slot = 1,
		cd = 11, energy = 30, range = 50, lock = 2.15,
		crouchT = 0.38, airT = 1.05, apex = 28, dmgImpact = 2.8, impactR = 15, dmgEdge = 1.2, edgeR = 24, eruptT = 0.3,
		color = Color3.fromRGB(255, 110, 30), color2 = Color3.fromRGB(255, 214, 120),
	},
	{
		-- 10/12: Esfera de Lava — nucleo de magma com crosta girando, formado na mao livre apontada ao alvo; explode em
		-- cratera, respingos e pocas vivas. Pisar na lava incendeia o inimigo por alguns segundos (queimadura com teto).
		id = "LavaOrb", name = "Esfera de Lava", short = "ESFERA\nDE LAVA", evo = 3, slot = 2,
		cd = 13, energy = 35, range = 70, lock = 2.0,
		formT = 1.5, speed = 85, dmgBlast = 2.4, blastR = 13, puddles = 3, puddleR = 5.5, puddleLife = 4.5,
		burnTick = 0.5, burnDur = 2.0, dmgBurn = 0.22, burnMaxTicks = 8,
		color = Color3.fromRGB(255, 90, 20), color2 = Color3.fromRGB(255, 200, 90),
	},
	-- ===================== VULCAO (Evo4: Garra de Ignivar) =====================
	{
		-- 10/12: Chuva de Magma — esfera entre as garras, alimentada em pulsos pela outra mao, lancada ao alto; fragmenta
		-- em pedacos que caem em espiral do alvo para fora, cada um com area marcada no chao e impacto proprio (5 m)
		id = "MeteorShower", name = "Chuva de Magma", short = "CHUVA DE\nMAGMA", evo = 4, slot = 1,
		cd = 15, energy = 45, range = 70, lock = 2.75,
		feedT = 1.0, throwT = 2.1, burstT = 2.75, burstH = 46, fallStart = 3.05, fallGap = 0.18, fallDur = 0.45,
		chunks = 10, chunkR = 5 * M, spread = 26, dmgChunk = 0.85, maxChunkHits = 3,
		color = Color3.fromRGB(255, 96, 24), color2 = Color3.fromRGB(255, 220, 140),
	},
	{
		id = "MagmaColossalSword", name = "Espada Colossal de Magma", short = "ESPADA\nDE MAGMA", evo = 4, slot = 2,
		-- 10/12: voa 20 m batendo as asas; a espada e construida SOBRE o oponente por fluxos de magma que irrompem do chao
		-- em volta dele, centralizada e com a ponta apontada; recua e desce. Alvo no ar: cravado e levado ao chao, explosao
		-- de ~20 m. Alvo no chao: acerto direto + explosao (dois danos separados).
		cd = 22, energy = 65, range = 80, lock = 6.0,
		riseT = 0.0, riseDur = 1.3, height = 20 * M, summonT = 1.35, formDur = 1.5, swordH = 50, launchT = 3.2, travel = 0.34, carryDur = 0.55,
		descendT = 4.6, dmgDirect = 3.2, dmgBlast = 1.8, blastR = 8 * M, blastRAir = 20 * M, sources = 6,
		color = Color3.fromRGB(255, 80, 10), color2 = Color3.fromRGB(255, 226, 150),
	},
	-- ===================== INFERNO (Evo5: Lenho Profano) =====================
	{
		-- 10/12: Espinhos Negros — cauda ergue-se como escorpiao com aura negra, 5 espinhos de obsidiana cristalizam em
		-- leque acima dela e a chicotada os dispara em sequencia; no impacto o chao irrompe em espinhos menores
		id = "ShadowTailSpikes", name = "Espinhos Negros", short = "ESPINHOS\nNEGROS", evo = 5, slot = 1,
		cd = 9, energy = 25, range = 55, lock = 1.35,
		whipT = 0.78, spikes = 5, speed = 110, spikeR = 5, dmgSpike = 0.75, maxSpikeHits = 3,
		color = Color3.fromRGB(40, 10, 30), color2 = Color3.fromRGB(220, 40, 70),
	},
	{
		-- 10/12: Amplificacao Sombria — o machado suga um vortice de fumaca negra e cresce 3x; aura de chamas negro-carmesim,
		-- fumaca, fitas sombrias e rastro escuro; +30% so na velocidade dos ataques (movimento intacto)
		id = "DemonWeaponEmpower", name = "Amplificacao Sombria", short = "AMPLIFICACAO\nSOMBRIA", evo = 5, slot = 2,
		cd = 24, energy = 40, range = 0, lock = 1.15, infuseT = 0.55,
		duration = 10, weaponScale = 3, attackSpeed = 1.3, reachMult = 1.7, dmgMult = 1.15,
		color = Color3.fromRGB(20, 6, 18), color2 = Color3.fromRGB(200, 30, 60),
	},
	-- ===================== INFERNO (Evo6: Olho do Abismo) =====================
	{
		-- 10/12: Fenda do Abismo (reconstruida, ~9 s): o espaco se deforma, abre-se uma ruptura com profundidade e por ela
		-- atravessa o braco colossal de uma entidade (silhueta negra com contorno branco, malha propria riggada); a mao abre
		-- os dedos um a um, manipula o espaco em volta do alvo (erguido numa bolha de refracao), fecha devagar comprimindo-o
		-- (dois pulsos de dano direto) e no punho fechado o espaco se solta (impacto no alvo + explosao em area, eventos
		-- separados). A mao recua e a ruptura costura de volta. O personagem fica livre logo apos o gesto de invocacao.
		id = "DimensionalAbyss", name = "Fenda do Abismo", short = "FENDA DO\nABISMO", evo = 6, slot = 1,
		cd = 22, energy = 55, range = 56, lock = 2.3,
		liftH = 4, palmGap = 7.5, palmFwd = 5.4, reach = 15,
		openT = 1.0, emergeT = 2.0, emergeDur = 1.6, fingersT = 2.9, manipT = 3.6, compressT = 5.0, impactT = 6.2,
		retractT = 7.3, closeT = 8.3, endT = 9.1, dmgCrush = 0.45, dmgImpact = 2.8, impactR = 14, dmgSplash = 1.3,
		color = Color3.fromRGB(120, 60, 255), color2 = Color3.fromRGB(10, 4, 20),
	},
	{
		id = "PhantomHundredCuts", name = "Corte Dimensional", short = "CORTE\nDIMENSIONAL", evo = 6, slot = 2,
		cd = 24, energy = 60, range = 46, lock = 3.95,
		stanceT = 0.0, vanishT = 0.75, appearT = 0.95, behind = 5 * M + 2, cutsT = 1.1, cutsEnd = 3.1, cutTick = 0.1,
		dmgCut = 0.16, finalT = 3.35, dmgFinal = 1.6,
		color = Color3.fromRGB(150, 90, 255), color2 = Color3.fromRGB(8, 2, 14),
	},
	-- ===================== CEU (Evo7: Arauto da Aurora) =====================
	{
		id = "CelestialSpear", name = "Lanca Celestial", short = "LANCA\nCELESTIAL", evo = 7, slot = 1,
		-- 10/12: transformacao propria (halos sobem pela haste, penas de luz espiralam, selo dourado, a lanca real cresce 3x)
		-- salto de ~15 m, arremesso da PROPRIA lanca (fica desarmado), explosao celestial e a lanca volta para a mao
		cd = 14, energy = 40, range = 95, lock = 5.9,
		leapDur = 0.85, back = 18, up = 15 * M, growT = 0.85, throwT = 2.05, speed = 130, grow = 4,
		blastDelay = 0.18, returnT = 1.7, returnDur = 0.6,
		dmgDirect = 2.6, dmgBlast = 1.2, blastR = 10 * M,
		color = Color3.fromRGB(255, 244, 210), color2 = Color3.fromRGB(160, 220, 255),
	},
	{
		-- carga com redemoinho de aurora, lamina de luz de 30 m erguida, golpe em arco sobre o alvo e explosao em leque
		id = "DivineRelease", name = "Explosao da Aurora", short = "EXPLOSAO\nDA AURORA", evo = 7, slot = 2,
		cd = 20, energy = 60, range = 85, lock = 4.5,
		raiseT = 0.0, pillarT = 1.45, pillarH = 30 * M, beamT = 2.55, impactT = 2.9, glowEnd = 3.7,
		dmgImpact = 3.2, impactR = 11 * M, dmgSplash = 1.3,
		color = Color3.fromRGB(255, 250, 230), color2 = Color3.fromRGB(255, 220, 130),
	},
	-- ===================== FORMA FINAL (Evo8: Juiz Celestial) =====================
	{
		-- a habilidade mais forte do jogo: sequencia cinematografica de ~43 s em 7 fases (ver EvoAbilityServer)
		id = "WhiteHoleMoon", name = "ULTIMATE: O Buraco Branco", short = "ULTIMATE\nBURACO BRANCO", evo = 8, slot = 1,
		cd = 90, energy = 100, range = 60, lock = 51.4,
		appearT = 1.5, strikeT = 2.6, riseH = 700, riseDur = 2.0, flyDur = 3.6, camBackT = 10.6, leapT = 13.0, leapRise = 2.0,
		starDur = 5.0, solarT = 21.2, handT = 30.2, darkT = 30.8, moonBlastT = 34.0, absorbT = 34.7, silenceT = 35.5,
		holeT = 37.0, spinT = 39.0, closeT = 43.0, blastT = 44.6, fadeT = 49.2, backT = 49.7, restoreT = 50.7,
		spaceUp = 40000, earthR = 1000, moonDist = 3000, moonUp = 400, moonR = 260, hoverGap = 300,
		dmgStrike = 1.5, dmgMoon = 1.5, dmgBlast = 6.0,
		color = Color3.fromRGB(255, 255, 255), color2 = Color3.fromRGB(170, 210, 255),
	},
	{
		-- voa ~8 m, abre um selo-portal no ceu, a espada (>12 m) nasce de ponta e solidifica, cai, crava e explode (8 m);
		-- depois se estilhaca em luz (segunda explosao). Acerto direto e explosoes sao eventos separados.
		id = "ColossalCelestialSword", name = "Espada Celestial", short = "ESPADA\nCELESTIAL", evo = 8, slot = 2,
		cd = 20, energy = 60, range = 90, lock = 6.4,
		riseT = 0.0, riseDur = 1.0, height = 20 * M, summonT = 1.1, formDur = 1.5, portalUp = 30, swordH = 12 * M + 10, dropT = 3.2, impactT = 3.55,
		absorbT = 4.05, blast2T = 5.0, descendT = 5.45, dmgDirect = 2.8, dmgBlast1 = 1.0, dmgBlast2 = 1.8, blastR = 8 * M, blast2R = 13 * M,
		color = Color3.fromRGB(255, 246, 220), color2 = Color3.fromRGB(150, 210, 255),
	},
	{
		-- 12 portais cosmicos ao redor do alvo; a cada 2 s cada portal dispara uma espada cosmica teleguiada (3 rajadas)
		id = "CelestialMirrors", name = "Portais Cosmicos", short = "PORTAIS\nCOSMICOS", evo = 8, slot = 3,
		cd = 24, energy = 60, range = 70, lock = 1.3,
		mirrors = 12, ringR = 24, appearGap = 0.07, volleyT = { 1.3, 3.4, 5.5 }, endT = 7.8, swordSpeed = 120, swordGap = 0.12, emergeT = 0.28,
		dmgSword = 0.32, maxVolleyHits = 12,
		color = Color3.fromRGB(220, 240, 255), color2 = Color3.fromRGB(255, 226, 160),
	},
}

A.BY_ID = {} :: { [string]: Ability }
A.BY_EVO = {} :: { [number]: { [number]: Ability } }
for _, ab in ipairs(A.LIST) do
	A.BY_ID[ab.id] = ab
	A.BY_EVO[ab.evo] = A.BY_EVO[ab.evo] or {}
	A.BY_EVO[ab.evo][ab.slot] = ab
end

function A.get(evo: number, slot: number): Ability?
	local t = A.BY_EVO[evo]
	return t and t[slot]
end

return A
