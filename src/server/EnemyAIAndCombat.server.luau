-- Sistema de Combate Autoritativo + Rigs Articulados + IA de Navegacao Inteligente por Tier (§15.1, §15.7, §15.11).
-- Cria Humanoid + Animator no servidor para cada inimigo/chefe, rigs articulados de 6 membros com armas nas maos,
-- deteccao de obstaculos e relevo, leitura de altura do jogador, variacao deterministica por NPC e respeito estrito a zonas.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")

local CombatConfig = require(ReplicatedStorage:WaitForChild("CombatConfig"))
local AdminAllowlistW = require(script.Parent:WaitForChild("AdminAllowlist"))
local CharacterRigBuilder = require(ReplicatedStorage:WaitForChild("CharacterRigBuilder"))
local EnemyStyles = require(ReplicatedStorage:WaitForChild("EnemyStyles"))
local SkinnedAI = require(script.Parent:WaitForChild("SkinnedEnemyAI"))
local Progression = require(script.Parent:WaitForChild("Progression"))
local Evolutions = require(ReplicatedStorage:WaitForChild("Evolutions"))
local EnemyMoves = require(ReplicatedStorage:WaitForChild("EnemyMoves"))
local EvoAbilityServer = require(script.Parent:WaitForChild("EvoAbilityServer"))
local EnemyAbilities = require(script.Parent:WaitForChild("EnemyAbilities"))

local remotes = ReplicatedStorage:WaitForChild("RPGRemotes", 20)
local CombatAction = remotes:WaitForChild("CombatAction")
local CombatVFXEvent = remotes:WaitForChild("CombatVFXEvent")
local AudioStateEvent = remotes:WaitForChild("AudioStateEvent")

-- teste no Studio: forca uma habilidade pelo atributo Workspace.DebugForceAbility (nunca roda no jogo publicado)
local IS_STUDIO = game:GetService("RunService"):IsStudio()
local DEBUG_ABILITY_KEY = { PetalWhirl = "petalWhirl", PredatorBloom = "predatorBloom", TailTreeThrow = "tailThrow", PetalCrossCut = "crossCut",
	PetalTornado = "petalTornado", AerialExecution = "aerialExec" }
local enemiesFolder = Workspace:FindFirstChild("DreamcoreRPGEnemies")
if enemiesFolder then
	enemiesFolder:Destroy()
end
enemiesFolder = Instance.new("Folder")
enemiesFolder.Name = "DreamcoreRPGEnemies"
enemiesFolder.Parent = Workspace

local playerIFrames = {}
local playerCooldowns = {}
local playerAudioState = {}
local activeEnemies = {}
local playerCombat = {} -- estado observavel por jogador (ultimo ataque, cadeia de combo, arremesso em curso)
local zoneSpinUntil = {} -- um Broto girando por vez em cada clareira

local EVT = CombatConfig.AURORA_EVENT
local function auroraActive()
	return ReplicatedStorage:GetAttribute("AuroraEventActive") == true
end
local function enemyMaxHealth(e)
	return math.floor(e.spec.maxHealth * (if e.eventBuffed then EVT.HealthMult else 1) + 0.5)
end
local function enemyDamageMult(e)
	local m = if e.eventBuffed then EVT.DamageMult else 1
	if e.fury then m *= e.spec.fury.damageMult end
	if e.phase == 2 then m *= 1.15 end
	return m
end
local function enemyCooldownMult(e)
	local m = if e.eventBuffed then EVT.CooldownMult else 1
	if e.fury then m *= e.spec.fury.cooldownMult end
	return m
end
local function enemySpeedMult(e)
	local m = if e.eventBuffed then EVT.SpeedMult else 1
	if e.fury then m *= e.spec.fury.speedMult end
	return m
end
local function getPlayerCombat(player)
	local pc = playerCombat[player]
	if not pc then
		pc = { lastAttackAt = 0, chain = 0, lastLandedAt = 0, finisherReadyAt = 0, wavesReadyAt = 0, thrownUntil = 0,
			lastDashAt = 0, atkLog = {}, dashLog = {} } -- logs: a IA estuda o ritmo do jogador
		playerCombat[player] = pc
	end
	return pc
end
Players.PlayerRemoving:Connect(function(p)
	playerCombat[p] = nil
	playerIFrames[p] = nil
	playerCooldowns[p] = nil
	playerAudioState[p] = nil
end)

local terrainRayParams = RaycastParams.new()
terrainRayParams.FilterType = Enum.RaycastFilterType.Include

local obstacleRayParams = RaycastParams.new()
obstacleRayParams.FilterType = Enum.RaycastFilterType.Include

-- 08/12: pisos feitos de Parts onde inimigos pisam (ex.: altar da Cidadela do Inferno). Sem isso o chefe ficava
-- posicionado pela altura do terreno e afundava ~9 studs dentro do altar. Marcar com a tag "EnemyFloor".
local floorRayParams = RaycastParams.new()
floorRayParams.FilterType = Enum.RaycastFilterType.Include
local floorCount = 0
local function refreshEnemyFloors()
	local list = CollectionService:GetTagged("EnemyFloor")
	floorCount = #list
	floorRayParams.FilterDescendantsInstances = list
end
CollectionService:GetInstanceAddedSignal("EnemyFloor"):Connect(refreshEnemyFloors)
CollectionService:GetInstanceRemovedSignal("EnemyFloor"):Connect(refreshEnemyFloors)
refreshEnemyFloors()

local function groundYAt(x, z)
	terrainRayParams.FilterDescendantsInstances = { Workspace.Terrain }
	local far = math.max(math.abs(x), math.abs(z)) > 800 -- fora da Floresta Sakura (regioes do mundo aberto)
	local hit = Workspace:Raycast(Vector3.new(x, if far then 1200 else 120, z), Vector3.new(0, if far then -1400 else -220, 0), terrainRayParams)
	local gy = if hit then hit.Position.Y else 0
	if floorCount > 0 then
		local fh = Workspace:Raycast(Vector3.new(x, gy + 40, z), Vector3.new(0, -44, 0), floorRayParams)
		if fh and fh.Position.Y > gy then
			gy = fh.Position.Y
		end
	end
	return gy
end

-- Verifica obstaculos (arvores, rochas, construcoes) a frente do NPC para desvio/salto inteligente (§15.7)
local function checkObstacleAhead(pos, dir, dist)
	local worldFolder = Workspace:FindFirstChild("DreamcoreGenerated")
	if not worldFolder or dir.Magnitude < 0.05 then
		return nil
	end
	obstacleRayParams.FilterDescendantsInstances = { worldFolder }
	local origin = Vector3.new(pos.X, groundYAt(pos.X, pos.Z) + 2.6, pos.Z)
	return Workspace:Raycast(origin, dir.Unit * dist, obstacleRayParams)
end

local function attachWeaponTrail(part, colA, colB)
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, part.Size.Y * 0.45, 0)
	a0.Parent = part
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -part.Size.Y * 0.25, 0)
	a1.Parent = part
	local tr = Instance.new("Trail")
	tr.Name = "EnemyWeaponTrail"
	tr.Attachment0 = a0
	tr.Attachment1 = a1
	tr.Lifetime = 0.22
	tr.LightEmission = 0.85
	tr.FaceCamera = true
	tr.Color = ColorSequence.new(colA, colB)
	tr.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	tr.Parent = part
end

local function setModelVisible(model, visible)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
			d.Transparency = if visible then 0 else 1
		elseif d:IsA("Trail") then
			d.Enabled = visible
		end
	end
end

local function creditKill(player, enemySpec)
	if not player or not player.Parent then
		return
	end
	local essence = tonumber(player:GetAttribute("Essence")) or 0
	-- Multiplicador temporario do evento Aurora: calculado no servidor no momento do abate (nao acumula nem persiste)
	local reward = enemySpec.essenceReward
	if auroraActive() then
		reward = math.floor(reward * EVT.RewardMult + 0.5)
	end
	player:SetAttribute("Essence", essence + reward)
	Progression.addXP(player, enemySpec.essenceReward * Evolutions.XP_PER_ESSENCE)

	local activeId = tonumber(player:GetAttribute("ActiveQuestId")) or 0
	if activeId > 0 then
		local q = CombatConfig.QUESTS[activeId]
		if q and q.targetTier == enemySpec.tier then
			local prog = tonumber(player:GetAttribute("QuestProgress")) or 0
			if prog < q.required then
				player:SetAttribute("QuestProgress", prog + 1)
			end
		end
	end
	if enemySpec.tier >= 4 then
		AudioStateEvent:FireClient(player, "Victory")
	end
end

local npcCounter = 0

-- marcadores de nome dos chefes no alto do ceu: acompanham o boss (devagar) e somem com ele
local bossBeacons = {}
task.spawn(function()
	while true do
		task.wait(0.5)
		for m, marker in pairs(bossBeacons) do
			local r = m.Parent and m:FindFirstChild("HumanoidRootPart")
			if not r or not marker.Parent then
				bossBeacons[m] = nil
				if marker.Parent then
					marker:Destroy()
				end
			else
				-- visibilidade decidida no cliente (so o mapa atual do jogador); aqui so publica se esta vivo
				local alive = m:GetAttribute("ActionState") ~= "Defeated" and m:GetAttribute("ActionState") ~= "Hidden"
				if marker:GetAttribute("Alive") ~= alive then
					marker:SetAttribute("Alive", alive)
				end
				marker.CFrame = CFrame.new(r.Position + Vector3.new(0, m:GetAttribute("BeaconLift") or 60, 0))
			end
		end
	end
end)

local function createEnemyModel(specKey, homePos, zoneName, arenaIdx)
	npcCounter += 1
	local seedIdx = npcCounter
	local spec = CombatConfig.ENEMIES[specKey]
	-- Inimigos rigados (MeshPart + Bones) substituem o rig antigo quando a skin existe em ReplicatedStorage.EnemySkins
	local skin = EnemyStyles.VARIANT_SKIN[specKey]
	if skin and not EnemyStyles.available(skin) then
		skin = nil
	end
	local style = skin and EnemyStyles[skin]
	local model = Instance.new("Model")
	local styleName = style and ((EnemyStyles.NAME_BY_VARIANT or {})[specKey] or style.name)
	model.Name = if style then styleName else spec.displayName
	model:SetAttribute("EnemyKey", spec.assetKey or specKey)
	model:SetAttribute("VariantKey", specKey)
	if spec.biome then
		model:SetAttribute("Biome", spec.biome)
		model:SetAttribute("AuraTint", spec.vfxColor)
	end
	model:SetAttribute("EnemyTier", spec.tier)
	model:SetAttribute("ZoneName", zoneName)
	model:SetAttribute("ArenaIndex", arenaIdx or 0)
	model:SetAttribute("HasTail", spec.hasTail)
	model:SetAttribute("HasWings", spec.hasWings)
	model:SetAttribute("BossPhase", 1)
	model:SetAttribute("ActionState", "Idle")
	model:SetAttribute("MoveSpeedNorm", 0)
	model:SetAttribute("AttackPattern", 1)
	model:SetAttribute("AirHeight", 0)
	model:SetAttribute("LookPitch", 0)
	model:SetAttribute("SeedOffset", seedIdx)
	model:SetAttribute("MaxHealth", spec.maxHealth)
	model:SetAttribute("Health", spec.maxHealth)

	local gy = groundYAt(homePos.X, homePos.Z)

	-- Root fisico invisivel (ancorado e movido suavemente no Heartbeat, com membros articulados via Motor6D!)
	local rootSize = if style then Vector3.new(math.max(2.6, style.height * 0.34), style.height, math.max(2.4, style.height * 0.3))
		elseif spec.tier == 5 then Vector3.new(6.2, 13.5, 5.2)
		elseif spec.tier == 4 then Vector3.new(5.2, 9.6, 4.4)
		elseif spec.tier == 3 then Vector3.new(4.0, 7.2, 3.2)
		else Vector3.new(2.8, 5.2, 2.4)

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = rootSize
	root.CFrame = CFrame.new(homePos.X, gy + rootSize.Y * 0.5, homePos.Z)
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = true
	root.Transparency = 1
	root.Parent = model
	model.PrimaryPart = root

	-- Humanoid + Animator criados no servidor desde o inicio (§15.1)
	local hum = Instance.new("Humanoid")
	hum.Name = "Humanoid"
	hum.MaxHealth = spec.maxHealth
	hum.Health = spec.maxHealth
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.EvaluateStateMachine = false -- evita briga fisica com controle de terreno deterministico
	hum.Parent = model

	local animator = Instance.new("Animator")
	animator.Parent = hum

	-- Constroi o Rig Articulado real de 6 membros (Head, Torso, Left/Right Arm, Left/Right Leg) com Motor6D!
	local rigData = if style then nil else CharacterRigBuilder.buildArticulatedRig(spec.assetKey, root, model, 1.0)
	local hipOffset = if rigData then rigData.hipHeight else (rootSize.Y * 0.5)
	if style then
		model:SetAttribute("Skin", skin)
		model:SetAttribute("SkinH", style.height)
		model:SetAttribute("Act", "")
	end

	-- V42: variantes regionais — corpo tingido (casca queimada/basalto) + brasas que sobem do torso
	if spec.bodyTint and not style then
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") and d ~= root then
				d.Color = spec.bodyTint
			end
		end
		local torso = model:FindFirstChild("Rig_Torso", true)
		if torso then
			local a = Instance.new("Attachment")
			a.Name = "BrasasDoCorpo"
			a.Parent = torso
			local em = Instance.new("ParticleEmitter")
			em.Texture = "rbxassetid://86303642909731"
			em.Color = ColorSequence.new(Color3.fromRGB(255, 210, 130), spec.vfxColor)
			em.LightEmission = 1
			em.LightInfluence = 0
			em.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22 * spec.tier * 0.5), NumberSequenceKeypoint.new(1, 0) })
			em.Lifetime = NumberRange.new(0.9, 1.6)
			em.Rate = 3 + spec.tier * 2
			em.Speed = NumberRange.new(2, 4)
			em.SpreadAngle = Vector2.new(35, 35)
			em.Acceleration = Vector3.new(0, 3, 0)
			em.Shape = Enum.ParticleEmitterShape.Box
			em.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
			em.Parent = a
		end
	end

	-- Anexa arma(s) 3D diretamente na(s) mao(s) articulada(s) via Motor6D!
	if rigData then
		local sides = if spec.dualWeapon then { "Right", "Left" } else { "Right" }
		for _, side in ipairs(sides) do
			local gripOff = if spec.tier == 5 then Vector3.new(0.2, -0.4, -0.8)
				elseif spec.tier == 4 then Vector3.new(if side == "Right" then 0.3 else -0.3, -0.35, -0.6)
				else Vector3.new(0.15, -0.25, -0.45)
			local gripRot = if spec.tier == 4 then CFrame.Angles(math.rad(-35), if side == "Right" then math.rad(15) else math.rad(-15), 0)
				else CFrame.Angles(math.rad(-22), 0, 0)
			local wMesh = CharacterRigBuilder.attachWeaponToArm(rigData, side, spec.weaponKey, spec.weaponScale, nil, nil)
			local _ = gripOff, gripRot
			if wMesh then
				attachWeaponTrail(wMesh, Color3.fromRGB(255, 240, 250), spec.vfxColor)
			end
		end
	end

	-- Placa alta "BOSS / MINI BOSS + nome" visivel de longe (tamanho em studs: legivel a distancia sem cobrir a tela)
	if spec.tier >= 4 then
		local isBoss = spec.tier >= 5
		local topY = (if rigData then rigData.highestY else rootSize.Y * 0.5)
		-- marcador no ALTO do ceu, num modelo Persistent: aparece para o jogador de muito longe, mesmo antes do
		-- boss ser carregado pelo streaming; tamanho fixo em pixels (legivel a qualquer distancia)
		local beacons = Workspace:FindFirstChild("BossBeacons")
		if not beacons then
			beacons = Instance.new("Model")
			beacons.Name = "BossBeacons"
			beacons.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
			beacons.Parent = Workspace
		end
		local lift = topY + (if isBoss then 85 else 60)
		local marker = Instance.new("Part")
		marker.Name = "BossBeacon_" .. tostring(model.Name)
		marker.Anchored = true
		marker.CanCollide = false
		marker.CanQuery = false
		marker.CanTouch = false
		marker.Transparency = 1
		marker.Size = Vector3.new(1, 1, 1)
		marker.CFrame = CFrame.new(root.Position + Vector3.new(0, lift, 0))
		do
			local okR, WR = pcall(function()
				return require(ReplicatedStorage:WaitForChild("WorldRegions", 10))
			end)
			local reg = okR and WR and WR.regionAt(root.Position)
			marker:SetAttribute("Region", if reg then reg.id else "Sakura")
			marker:SetAttribute("Alive", true)
		end
		marker.Parent = beacons
		model:SetAttribute("BeaconLift", lift)
		bossBeacons[model] = marker
		local tag = Instance.new("BillboardGui")
		tag.Name = "BossNameTag"
		tag.Size = if isBoss then UDim2.new(0, 300, 0, 84) else UDim2.new(0, 220, 0, 60)
		tag.MaxDistance = 8000
		tag.AlwaysOnTop = true -- visivel de longe mesmo atras do relevo (arenas em fossos/plataformas)
		tag.LightInfluence = 0
		tag.Brightness = 1.6
		tag.Adornee = marker
		tag.Enabled = false -- o cliente liga somente para chefes do mapa onde o jogador esta
		tag.Parent = marker
		local accent = if spec.vfxColor then spec.vfxColor else Color3.fromRGB(255, 120, 180)
		local t1 = Instance.new("TextLabel")
		t1.BackgroundTransparency = 1
		t1.Size = UDim2.fromScale(1, 0.46)
		t1.Font = Enum.Font.GothamBlack
		t1.TextScaled = true
		t1.Text = if isBoss then "BOSS" else "MINI BOSS"
		t1.TextColor3 = if isBoss then Color3.fromRGB(255, 70, 70) else Color3.fromRGB(255, 190, 90)
		t1.TextStrokeTransparency = 0.1
		t1.TextStrokeColor3 = Color3.fromRGB(20, 0, 0)
		t1.Parent = tag
		local t2 = Instance.new("TextLabel")
		t2.BackgroundTransparency = 1
		t2.Position = UDim2.fromScale(0, 0.48)
		t2.Size = UDim2.fromScale(1, 0.4)
		t2.Font = Enum.Font.GothamBold
		t2.TextScaled = true
		t2.Text = if style then styleName else spec.displayName
		t2.TextColor3 = Color3.fromRGB(255, 244, 232)
		t2.TextStrokeTransparency = 0.15
		t2.TextStrokeColor3 = accent:Lerp(Color3.new(0, 0, 0), 0.6)
		t2.Parent = tag
		local grad = Instance.new("UIGradient")
		grad.Color = ColorSequence.new(Color3.new(1, 1, 1), accent:Lerp(Color3.new(1, 1, 1), 0.45))
		grad.Rotation = 90
		grad.Parent = t2
	end
	-- 14/12 Placa de identificacao dos inimigos comuns: nivel + nome + vida com rastro de dano (rastro animado no
	-- cliente). Pequena, sem fundo pesado, some de longe (Mini Boss e Boss usam a barra do topo da tela).
	if spec.tier <= 3 then
		local accent = spec.vfxColor or Color3.fromRGB(255, 160, 210)
		local bb = Instance.new("BillboardGui")
		bb.Name = "EnemyPlate"
		bb.Size = UDim2.fromOffset(176, 40)
		bb.StudsOffset = Vector3.new(0, (if rigData then rigData.highestY else rootSize.Y * 0.5) + 1.9, 0)
		bb.MaxDistance = 90
		bb.LightInfluence = 0
		bb.Parent = root
		local badge = Instance.new("Frame")
		badge.Name = "Level"
		badge.Size = UDim2.fromOffset(22, 22)
		badge.Position = UDim2.fromOffset(4, 1)
		badge.BackgroundColor3 = Color3.fromRGB(22, 14, 24)
		badge.BackgroundTransparency = 0.1
		badge.Parent = bb
		Instance.new("UICorner", badge).CornerRadius = UDim.new(1, 0)
		local bst = Instance.new("UIStroke")
		bst.Color = accent
		bst.Thickness = 1.5
		bst.Parent = badge
		local lv = Instance.new("TextLabel")
		lv.BackgroundTransparency = 1
		lv.Size = UDim2.fromScale(1, 1)
		lv.Font = Enum.Font.GothamBlack
		lv.TextSize = 11
		lv.Text = tostring(spec.level or 1)
		lv.TextColor3 = Color3.fromRGB(255, 246, 236)
		lv.Parent = badge
		local title = Instance.new("TextLabel")
		title.Name = "Name"
		title.BackgroundTransparency = 1
		title.Position = UDim2.fromOffset(31, 0)
		title.Size = UDim2.new(1, -34, 0, 24)
		title.Text = if style then (styleName or style.name) else spec.displayName
		title.Font = Enum.Font.GothamBold
		title.TextSize = 13
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.TextColor3 = Color3.fromRGB(255, 244, 248)
		title.TextStrokeTransparency = 0.35
		title.TextStrokeColor3 = accent:Lerp(Color3.new(0, 0, 0), 0.75)
		title.Parent = bb
		local barBg = Instance.new("Frame")
		barBg.Name = "Bar"
		barBg.Position = UDim2.fromOffset(31, 27)
		barBg.Size = UDim2.new(1, -38, 0, 6)
		barBg.BackgroundColor3 = Color3.fromRGB(28, 18, 30)
		barBg.BackgroundTransparency = 0.15
		barBg.BorderSizePixel = 0
		barBg.ClipsDescendants = true
		barBg.Parent = bb
		Instance.new("UICorner", barBg).CornerRadius = UDim.new(1, 0)
		local lag = Instance.new("Frame")
		lag.Name = "Lag"
		lag.Size = UDim2.fromScale(1, 1)
		lag.BackgroundColor3 = Color3.fromRGB(255, 250, 240)
		lag.BackgroundTransparency = 0.2
		lag.BorderSizePixel = 0
		lag.Parent = barBg
		Instance.new("UICorner", lag).CornerRadius = UDim.new(1, 0)
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.Size = UDim2.fromScale(1, 1)
		fill.BackgroundColor3 = Color3.new(1, 1, 1)
		fill.BorderSizePixel = 0
		fill.ZIndex = 2
		fill.Parent = barBg
		Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)
		local grad = Instance.new("UIGradient")
		grad.Color = ColorSequence.new(accent:Lerp(Color3.new(1, 1, 1), 0.35), accent)
		grad.Parent = fill
	end

	model.Parent = enemiesFolder

	-- Variacao deterministica por NPC para evitar decisoes roboticas identicas (§15.7)
	local detPhase = (seedIdx * 2.137) % (math.pi * 2)
	local detStrafeSign = if (seedIdx % 2 == 0) then 1 else -1

	local entry = {
		model = model,
		root = root,
		humanoid = hum,
		hipOffset = hipOffset,
		specKey = specKey,
		spec = spec,
		seedIdx = seedIdx,
		homePos = Vector3.new(homePos.X, gy, homePos.Z),
		pos = Vector3.new(homePos.X, gy, homePos.Z),
		lastPos = Vector3.new(homePos.X, gy, homePos.Z),
		yaw = detPhase,
		targetYaw = detPhase,
		airHeight = 0,
		airVelY = 0,
		targetAirHeight = 0,
		health = spec.maxHealth,
		alive = true,
		respawnAt = 0,
		state = "Patrol",
		stateTimer = 1.5 + (seedIdx % 4) * 0.45,
		nextAttackAt = 0,
		nextDashAt = 0,
		nextFlankAt = 0,
		phase = 1,
		attackPattern = 1,
		patrolAngle = detPhase,
		strafeSign = detStrafeSign,
		stuckAcc = 0,
		avoidTimer = 0,
		avoidDir = Vector3.new(1, 0, 0),
		moveSpeedNorm = 0,
		lookPitch = 0,
		lastAttacker = nil,
		zoneName = zoneName,
		nextAbilityAt = os.clock() + 3 + (seedIdx % 5),
		nextGrabAt = os.clock() + 8 + (seedIdx % 4),
		nextSidestepAt = 0,
		nextHopAt = os.clock() + 4,
		spinTickAt = 0,
		tailSide = 1,
		tailAction = "",
		grabbedPlayer = nil,
		fury = false,
		furyDone = false,
		eventBuffed = false,
		hitThisAction = {},
		skin = skin,
		style = style,
		H = if style then style.height else rootSize.Y,
	}
	if style then
		entry.sk = SkinnedAI.newState()
		entry.iframeUntil = 0
	end
	table.insert(activeEnemies, entry)
	return entry
end

local function damagePlayer(player, amount, knockDir, heavy)
	if not player or not player.Character then
		return false
	end
	if (playerIFrames[player] or 0) > os.clock() then
		local root = player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			CombatVFXEvent:FireAllClients("PerfectDodge", root.Position, Color3.fromRGB(122, 246, 242), 1.0)
		end
		return false
	end
	local hum = player.Character:FindFirstChildOfClass("Humanoid")
	local root = player.Character:FindFirstChild("HumanoidRootPart")
	if not hum or not root or hum.Health <= 0 then
		return false
	end
	amount = math.floor(amount + 0.5)
	if player:GetAttribute("AdminInfiniteRegen") == true then
		-- admin com regeneracao infinita: o numero de dano aparece, mas nunca mata (GameServices cura na hora)
		hum:TakeDamage(math.min(amount, math.max(0, hum.Health - 1)))
	else
		hum:TakeDamage(amount)
	end
	-- Dispara animacao real de reacao a impacto no jogador (leve ou pesada)
	local prevNonce = tonumber(player.Character:GetAttribute("HitReactNonce")) or 0
	player.Character:SetAttribute("HitReactHeavy", heavy == true)
	player.Character:SetAttribute("HitReactNonce", prevNonce + 1)
	CombatVFXEvent:FireAllClients("DamageNumber", root.Position + Vector3.new(0, 3.6, 0), Color3.fromRGB(255, 86, 108), amount, false)
	if heavy and knockDir then
		root.AssemblyLinearVelocity = knockDir * 34 + Vector3.new(0, 22, 0)
	end
	return true
end

local function shortestAngleDiff(a, b)
	local d = (b - a + math.pi) % (math.pi * 2) - math.pi
	return d
end

local function updateEnemyTransform(e, dt)
	if not e.alive then
		return
	end
	local gy = groundYAt(e.pos.X, e.pos.Z)
	-- Fisica vertical limpa: voo do Boss Final Fase 2 ou salto de terreno/ataque
	if e.targetAirHeight > 0.2 then
		e.airHeight += (e.targetAirHeight - e.airHeight) * math.clamp(dt * 5.2, 0, 1)
		e.airVelY = 0
	elseif e.airHeight > 0.01 or e.airVelY > 0 then
		e.airVelY -= 58 * dt
		e.airHeight += e.airVelY * dt
		if e.airHeight <= 0 then
			e.airHeight = 0
			e.airVelY = 0
		end
	end

	-- Giro suave sem inversoes bruscas
	e.yaw += shortestAngleDiff(e.yaw, e.targetYaw) * math.clamp(dt * 9.5, 0, 1)
	e.root.CFrame = CFrame.new(e.pos.X, gy + e.hipOffset + e.airHeight, e.pos.Z) * CFrame.Angles(0, e.yaw, 0)
	e.model:SetAttribute("MoveSpeedNorm", e.moveSpeedNorm)
	e.model:SetAttribute("AirHeight", e.airHeight)
	e.model:SetAttribute("LookPitch", e.lookPitch)
end

-- =========================================================================
-- AUTORIDADE DE COMBATE DO JOGADOR (COMBO, FINALIZACAO, ESPECIAL, DASH, RESSONANCIA TUNG)
-- =========================================================================
local function refreshEnemyBar(e)
	local bb = e.root:FindFirstChildOfClass("BillboardGui")
	if bb then
		local fill = bb:FindFirstChild("Fill", true)
		if fill then
			fill.Size = UDim2.fromScale(math.clamp(e.health / math.max(1, enemyMaxHealth(e)), 0, 1), 1)
		end
	end
	return bb
end

local function releaseGrab(e)
	if e.grabbedPlayer then
		local p = e.grabbedPlayer
		e.grabbedPlayer = nil
		if p.Parent and p.Character then
			p.Character:SetAttribute("GrabbedByEnemy", nil)
			CombatVFXEvent:FireClient(p, "GrabRelease", Vector3.zero, Color3.new(1, 1, 1), 0, Vector3.zero)
		end
	end
end

local function setEnemyState(e, state, timer)
	e.state = state
	e.stateTimer = timer or 0
	e.model:SetAttribute("ActionState", state)
end

-- Aplica dano validado no servidor a um inimigo; retorna o dano efetivo
local function applyHitToEnemy(player, e, rawDmg, isCrit, heavyHit, pushDir, periodic)
	if not e.alive then
		return 0
	end
	if e.skin and (e.iframeUntil or 0) > os.clock() then
		-- esquivou com o dash (i-frames curtos e legiveis)
		CombatVFXEvent:FireAllClients("PerfectDodge", e.root.Position, e.style.fx.a, 0.8)
		return 0
	end
	-- choque de armas: o golpe do jogador encontrou a lamina do inimigo no meio do golpe dele
	if not periodic and e.skin and e.sk then
		local proot = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if proot and SkinnedAI.tryClash(e, player, proot) then
			return 0
		end
	end
	local dmg = rawDmg
	-- golpe no preparo de uma habilidade interrompivel (agarrao da cauda): cancela e atordoa
	if e.abil and e.abil.interruptible and not e.skin and not periodic then
		local st = (e.spec.tailThrow and e.spec.tailThrow.interruptStun) or 1.2
		EnemyAbilities.cancel(e, "interrupt")
		e.model:SetAttribute("TailAction", "")
		setEnemyState(e, "Stunned", st)
		CombatVFXEvent:FireAllClients("TailInterrupt", e.root.Position, e.spec.vfxColor, e.tailSide, e.root.CFrame.LookVector)
	end
	-- Interromper a cauda em preparacao: dano reduzido + atordoamento curto (contra-ataque legivel)
	if e.state == "TailWindup" and e.spec.tails then
		dmg = math.floor(rawDmg * e.spec.tails.interruptDamageMult + 0.5)
		releaseGrab(e)
		setEnemyState(e, "Stunned", e.spec.tails.interruptStun)
		e.model:SetAttribute("TailAction", "")
		CombatVFXEvent:FireAllClients("TailInterrupt", e.root.Position, e.spec.vfxColor, e.tailSide, e.root.CFrame.LookVector)
	elseif e.state == "FuryTransform" then
		dmg = math.floor(rawDmg * 0.5 + 0.5)
	end
	e.health = math.max(0, e.health - dmg)
	e.lastAttacker = player
	e.humanoid.Health = math.min(e.humanoid.MaxHealth, e.health)
	e.model:SetAttribute("Health", e.health)

	if not periodic then
	local prevHitN = tonumber(e.model:GetAttribute("HitReactNonce")) or 0
	e.model:SetAttribute("HitReactHeavy", heavyHit)
	e.model:SetAttribute("HitReactNonce", prevHitN + 1)
	end
	if heavyHit and e.spec.tier <= 3 and (e.state == "Chase" or e.state == "Observe" or e.state == "Flank" or e.state == "Patrol") then
		setEnemyState(e, "Recover", 0.34)
	end
	local bb = refreshEnemyBar(e)

	if not periodic then CombatVFXEvent:FireAllClients("HitImpact", e.root.Position, e.spec.vfxColor, dmg, isCrit) end
	CombatVFXEvent:FireAllClients("DamageNumber", e.root.Position + Vector3.new(0, e.root.Size.Y * 0.52, 0),
		if periodic then Color3.fromRGB(255,112,31) elseif isCrit then Color3.fromRGB(255, 224, 102) else Color3.fromRGB(255, 255, 255), dmg, isCrit)

	local maxH = enemyMaxHealth(e)
	if e.skin then
		SkinnedAI.onHit(e, dmg, heavyHit)
	end
	if e.spec.tier == 5 and not e.skin and e.phase == 1 and e.health > 0 and e.health <= maxH * 0.5 then
		e.phase = 2
		e.model:SetAttribute("BossPhase", 2)
		e.targetAirHeight = 14
		CombatVFXEvent:FireAllClients("BossPhase2", e.root.Position, Color3.fromRGB(255, 92, 206), 2.3)
	end
	-- Fase de Furia: ativa uma unica vez por vida do chefe
	if e.spec.fury and not e.skin and not e.furyDone and e.health > 0 and e.health <= maxH * e.spec.fury.threshold then
		e.furyDone = true
		releaseGrab(e)
		e.targetAirHeight = 0
		setEnemyState(e, "FuryTransform", e.spec.fury.transformTime)
		e.model:SetAttribute("BossFury", true)
		e.model:SetAttribute("BossPhase", 3)
		CombatVFXEvent:FireAllClients("BossFury", e.root.Position, Color3.fromRGB(200, 20, 60), e.spec.fury.transformTime)
	end

	-- Chefes rigados: modo furia na metade da vida (aura propria no cliente, mais agressivo e mais combos)
	if e.skin and e.spec.tier >= 5 and e.spec.fury and not e.furyDone and e.health > 0 and e.health <= maxH * 0.5 then
		e.furyDone = true
		e.fury = true
		e.model:SetAttribute("BossFury", true)
		CombatVFXEvent:FireAllClients("BossFury", e.root.Position, e.style.fx.a, 1.2)
		SkinnedAI.enterFury(e)
	end

	if pushDir and e.spec.tier <= 3 and not e.skin and pushDir.Magnitude > 0.1 then
		local push = pushDir.Unit * 6.0
		e.pos = Vector3.new(e.pos.X + push.X, e.pos.Y, e.pos.Z + push.Z)
		e.airVelY = math.max(e.airVelY, 16)
	end

	if e.health <= 0 then
		e.alive = false
		releaseGrab(e)
		EnemyAbilities.cancel(e, "dead")
		e.respawnAt = os.clock() + e.spec.respawnTime
		e.model:SetAttribute("ActionState", "Defeated")
		e.model:SetAttribute("TailAction", "")
		if bb then
			bb.Enabled = false
		end
		CombatVFXEvent:FireAllClients("EnemyDefeat", e.root.Position, e.spec.vfxColor, e.spec.tier)
		creditKill(player, e.spec)
		local deadEntry = e
		task.delay(1.35, function()
			if not deadEntry.alive and deadEntry.model and deadEntry.model.Parent then
				deadEntry.model:SetAttribute("ActionState", "Hidden")
				setModelVisible(deadEntry.model, false)
			end
		end)
	end
	return dmg
end

local function enemiesInArc(origin, aimLook, range, minDot)
	local list = {}
	for _, e in ipairs(activeEnemies) do
		if e.alive then
			local toEnemy = e.root.Position - origin
			local flat = Vector3.new(toEnemy.X, 0, toEnemy.Z)
			local flatDist = flat.Magnitude
			if flatDist <= range + e.root.Size.X * 0.55 and math.abs(toEnemy.Y) <= 16 + e.root.Size.Y * 0.5 then
				local dot = if flatDist > 0.5 then flat.Unit:Dot(aimLook) else 1
				if dot > minDot or flatDist < 8 then
					table.insert(list, { e = e, flat = flat, dist = flatDist })
				end
			end
		end
	end
	return list
end

EvoAbilityServer.init({
	enemies = activeEnemies,
	applyHit = applyHitToEnemy,
	groundYAt = groundYAt,
	vfx = CombatVFXEvent,
	iframes = playerIFrames,
	Progression = Progression,
	baseDamage = function(player)
		local dmgLvl = tonumber(player:GetAttribute("Upgrade_Damage")) or 0
		return (CombatConfig.PLAYER.BaseDamage + dmgLvl * CombatConfig.UPGRADES.Damage.bonusPerLevel) * Progression.dmgMult(player)
	end,
})

CombatAction.OnServerEvent:Connect(function(player, actionType, payload, variant)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		return
	end
	if type(actionType) ~= "string" then
		return
	end
	local now = os.clock()
	local cd = playerCooldowns[player]
	if not cd then
		cd = { attack = 0, special = 0, dash = 0, combo = 0, lastHit = 0 }
		playerCooldowns[player] = cd
	end
	local pc = getPlayerCombat(player)

	local dmgLvl = tonumber(player:GetAttribute("Upgrade_Damage")) or 0
	local dashLvl = tonumber(player:GetAttribute("Upgrade_Dash")) or 0
	local baseDmg = (CombatConfig.PLAYER.BaseDamage + dmgLvl * CombatConfig.UPGRADES.Damage.bonusPerLevel) * Progression.dmgMult(player)
	local evo = Progression.evoOf(player)
	local atkSpeed = Progression.attackSpeedMult(player)
	-- Fortalecimento Demoniaco (TT5): machado 3x maior, +30% de velocidade de ataque, alcance proporcional
	local empowered = EvoAbilityServer.isEmpowered(player)
	local AR = CombatConfig.PLAYER.AttackRange
	if empowered then
		local em = EvoAbilityServer.EMPOWER
		atkSpeed *= em.attackSpeed
		baseDmg *= em.dmgMult
		AR *= em.reachMult
	end

	local aimLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	aimLook = if aimLook.Magnitude > 0.05 then aimLook.Unit else Vector3.new(0, 0, -1)
	if typeof(payload) == "Vector3" and payload.Magnitude > 0.05 then
		local flat = Vector3.new(payload.X, 0, payload.Z)
		if flat.Magnitude > 0.05 then
			aimLook = flat.Unit
		end
	end

	if actionType == "Dash" then
		local dashCD = math.max(CombatConfig.PLAYER.DashCooldownFloor, CombatConfig.PLAYER.DashCooldown - dashLvl * CombatConfig.UPGRADES.Dash.bonusPerLevel)
		if now < cd.dash - 0.08 then
			return
		end
		-- o dash nao consome energia (pedido do criador); so o cooldown limita
		cd.dash = now + dashCD
		local pcD = getPlayerCombat(player)
		pcD.lastDashAt = now
		table.insert(pcD.dashLog, now)
		if #pcD.dashLog > 8 then table.remove(pcD.dashLog, 1) end
		playerIFrames[player] = now + CombatConfig.PLAYER.DashIFrameDuration
		-- Escapa de agarroes se o dash acontecer durante a preparacao
		CombatVFXEvent:FireAllClients("PlayerDash", root.Position, Color3.fromRGB(255, 214, 160), 1.0, aimLook)
		return
	end

	if actionType == "TungWaves" then
		-- 09/12: Ondas [R] e o UNICO poder e pertence so ao Tung Tung Sahur original (sem evolucao)
		if evo then
			return
		end
		local ab = CombatConfig.PLAYER_ABILITY
		if now < pc.wavesReadyAt - 0.1 then
			return
		end
		local cdW = ab.Cooldown
		if player:GetAttribute("AdminNoCooldown") == true and AdminAllowlistW.isAdmin(player) then
			cdW = ab.Duration or 1.55 -- admin sem intervalo: so espera a propria animacao terminar
		end
		pc.wavesReadyAt = now + cdW
		player:SetAttribute("TungWavesReadyAt", workspace:GetServerTimeNow() + cdW)
		local origin = root.Position
		-- alvo: o inimigo focado (se valido) ou o mais proximo no cone da mira; as ondas curvam ate ele
		local target = nil
		if typeof(variant) == "Instance" then
			for _, e in ipairs(activeEnemies) do
				if e.alive and e.model == variant and (e.root.Position - origin).Magnitude <= ab.WaveRange + 6 then
					target = e
					break
				end
			end
		end
		if not target then
			local best = math.huge
			for _, info in ipairs(enemiesInArc(origin, aimLook, ab.WaveRange, 0.35)) do
				local score = info.dist * (1.6 - info.flat.Unit:Dot(aimLook))
				if score < best then
					best, target = score, info.e
				end
			end
		end
		local goal = if target then target.root.Position else origin + aimLook * ab.WaveRange * 0.8
		local flatGoal = Vector3.new(goal.X - origin.X, 0, goal.Z - origin.Z)
		local travel = math.max(8, flatGoal.Magnitude)
		local dirGoal = if flatGoal.Magnitude > 0.5 then flatGoal.Unit else aimLook
		-- 10/12: cada onda nasce numa batida da animacao (ab.Beats) e voa um tempo deterministico; o cliente recebe os
		-- mesmos tempos, entao o impacto visual e o dano acontecem juntos (sem dano antes/depois do efeito)
		local flight = math.clamp(travel / ab.WaveSpeed, 0.28, 0.85)
		local t0 = workspace:GetServerTimeNow()
		local ch = player.Character
		if ch then
			ch:SetAttribute("WavesT0", t0)
		end
		local beats = ab.Beats or { 0.3, 0.62, 1.02 }
		local mult = { 0.85, 0.85, 1.5 }
		-- morte/respawn durante a animacao cancela as ondas que ainda nao foram lancadas
		local castHum = ch and ch:FindFirstChildOfClass("Humanoid")
		local launched = {}
		local function alive()
			return castHum ~= nil and castHum.Health > 0 and player.Character == ch
		end
		CombatVFXEvent:FireAllClients("PlayerWaves", origin, ab.Color, #beats, { dir = dirGoal, goal = goal, target = if target then target.model else nil, t0 = t0, flight = flight, caster = player })
		for w = 1, #beats do
			local launchDelay = beats[w]
			local isLast = w == #beats
			local hitSet = {}
			task.delay(math.max(0, launchDelay - 0.03), function()
				launched[w] = alive()
			end)
			-- o alvo sempre e atingido (a onda o persegue); inimigos no caminho tambem sofrem o corte
			if target then
				local e = target
				hitSet[e] = true
				task.delay(launchDelay + flight, function()
					if e.alive and player.Parent and launched[w] then
						local isCrit = math.random() < CombatConfig.PLAYER.CritChance * 0.5
						local dmg = math.floor(baseDmg * ab.DamageMultiplier * mult[w] * (if isCrit then CombatConfig.PLAYER.CritMultiplier else 1) + 0.5)
						applyHitToEnemy(player, e, dmg, isCrit, isLast, nil)
					end
				end)
			end
			for _, info in ipairs(enemiesInArc(origin, dirGoal, travel + 4, 0.2)) do
				local e = info.e
				if not hitSet[e] then
					local along = info.flat:Dot(dirGoal)
					local lateral = (info.flat - dirGoal * along).Magnitude
					if along > -2 and lateral <= ab.WaveHalfWidth + e.root.Size.X * 0.5 then
						hitSet[e] = true
						task.delay(launchDelay + flight * math.clamp(along / travel, 0, 1), function()
							if e.alive and player.Parent and launched[w] then
								local dmg = math.floor(baseDmg * ab.DamageMultiplier * mult[w] * 0.8 + 0.5)
								applyHitToEnemy(player, e, dmg, false, false, nil)
							end
						end)
					end
				end
			end
		end
		return
	end

	-- 09/12: os poderes antigos (Florada [E]) foram removidos; as evolucoes usam habilidades proprias (EvoAbilities)
	if actionType == "Ability" then
		EvoAbilityServer.request(player, tonumber(payload) or 0, variant)
		return
	end

	local isSpecial = false
	if isSpecial then
		if now < cd.special then
			return
		end
		cd.special = now + CombatConfig.PLAYER.SpecialCooldown
		CombatVFXEvent:FireAllClients("PlayerSpecial", root.Position, Color3.fromRGB(255, 180, 96), 1.5, aimLook)
	elseif actionType == "Attack" then
		if now < cd.attack then
			return
		end
		cd.attack = now + CombatConfig.PLAYER.ComboCooldown / atkSpeed
		if now - cd.lastHit > CombatConfig.PLAYER.ComboHitWindow then
			cd.combo = 1
		else
			cd.combo = (cd.combo % 5) + 1
		end
		cd.lastHit = now
		player:SetAttribute("ComboStep", cd.combo)
		CombatVFXEvent:FireAllClients("PlayerSlash", root.Position, Color3.fromRGB(255, 214, 148), cd.combo, aimLook)
	else
		return
	end
	pc.lastAttackAt = now
	table.insert(pc.atkLog, now)
	if #pc.atkLog > 12 then table.remove(pc.atkLog, 1) end
	pc.lastAttackPos = root.Position

	-- V41: o dano acontece no QUADRO de impacto da animacao (sincronizado com os marcadores do clip)
	local comboAtSwing = cd.combo
	-- Variantes de golpe: mergulho aereo (Plunge) e corte em investida (DashSlash)
	local variantKind = if (not isSpecial) and (variant == "Plunge" or variant == "DashSlash" or variant == "AirSlash" or variant == "FlyAttack") then variant else nil
-- mergulho aereo: recarga de 3 s (antes dava para repetir sem limite); em recarga vira golpe normal
if variantKind == "Plunge" then
	if now < (pc.plungeReadyAt or 0) then
		variantKind = nil
	else
		pc.plungeReadyAt = now + 3
	end
end
-- combate em voo: so para evolucoes aladas que estao voando de fato
if variantKind == "FlyAttack" and not (evo and evo.flyMoves and player:GetAttribute("Flying") == true) then
	variantKind = "AirSlash"
end
	local impactDelay = if isSpecial then (CombatConfig.PLAYER.SpecialImpactDelay or 0.16)
		elseif variantKind == "Plunge" then 0.30
		elseif variantKind == "DashSlash" then 0.11
		elseif variantKind == "AirSlash" or variantKind == "FlyAttack" then 0.17 -- chega na investida aerea antes do corte
		else ((CombatConfig.PLAYER.ComboImpactDelay or {})[comboAtSwing] or 0.08)
	impactDelay /= atkSpeed
	-- Evolucoes: cada forma tem seus proprios golpes (EnemyMoves). O servidor publica o golpe no personagem
	-- (Act/ActT/ActS) para os outros jogadores verem, e o dano cai no quadro de impacto do proprio golpe.
	if evo then
		local mvName = if isSpecial then evo.moves[5]
			elseif variantKind == "Plunge" then evo.plunge
			elseif variantKind == "DashSlash" then evo.dash
			elseif variantKind == "AirSlash" then evo.air
			elseif variantKind == "FlyAttack" then evo.flyMoves[((comboAtSwing - 1) % #evo.flyMoves) + 1]
			else evo.moves[comboAtSwing]
		local mv = mvName and EnemyMoves.Moves[mvName]
		if mv then
			local spd = evo.tempo * atkSpeed
			char:SetAttribute("Act", mvName)
			char:SetAttribute("ActS", spd)
			char:SetAttribute("ActT", Workspace:GetServerTimeNow())
			if mv.hits and not isSpecial then
				impactDelay = mv.hits[1][1] / spd
				-- golpes com varias janelas (giros, rajadas, garras): cada janela acerta de novo com dano menor
				for hi = 2, #mv.hits do
					task.delay(mv.hits[hi][1] / spd, function()
						local r2 = char.Parent and char:FindFirstChild("HumanoidRootPart")
						local h2 = char:FindFirstChildOfClass("Humanoid")
						if not r2 or not h2 or h2.Health <= 0 then
							return
						end
						local arcDot = if (mv.arc or 120) >= 300 then -2 else math.cos(math.rad((mv.arc or 120) * 0.5))
						local look = Vector3.new(r2.CFrame.LookVector.X, 0, r2.CFrame.LookVector.Z)
						look = if look.Magnitude > 0.05 then look.Unit else aimLook
						local hitAny = false
						for _, info in ipairs(enemiesInArc(r2.Position, look, AR * (mv.reach or 1), arcDot)) do
							local dmgX = math.floor(baseDmg * (mv.dmg or 0.7) * 0.9 + 0.5)
							if applyHitToEnemy(player, info.e, dmgX, false, mv.heavy == true, nil) > 0 then
								EvoAbilityServer.bladeHit(player,char,info.e)
								hitAny = true
							end
						end
						if hitAny then
							Progression.gainEnergy(player, Evolutions.ENERGY.HitRegen * 0.5)
						end
					end)
				end
			end
		end
	end
	task.delay(impactDelay, function()
	if not player.Parent or not root.Parent then
		return
	end
	local hum2 = char:FindFirstChildOfClass("Humanoid")
	if not hum2 or hum2.Health <= 0 then
		return
	end
	local range = if isSpecial then CombatConfig.PLAYER.SpecialRange
		elseif variantKind == "Plunge" then AR + 3
		elseif variantKind == "DashSlash" then AR + 2
		elseif variantKind == "AirSlash" then AR + 3
		elseif variantKind == "FlyAttack" then AR + 4
		else AR
	local mult = if isSpecial then CombatConfig.PLAYER.SpecialDamageMultiplier
		elseif variantKind == "Plunge" then 1.7
		elseif variantKind == "DashSlash" then 1.4
		else (CombatConfig.PLAYER.ComboMultipliers[comboAtSwing] or 1.0)
	local landed = false
	local firstTarget = nil
	for _, info in ipairs(enemiesInArc(root.Position, aimLook, range, if isSpecial or comboAtSwing == 4 or variantKind == "Plunge" then -2 elseif variantKind == "AirSlash" or variantKind == "FlyAttack" then -0.5 else -0.2)) do
		local e = info.e
		local isCrit = math.random() < CombatConfig.PLAYER.CritChance or (comboAtSwing == 5 and not isSpecial)
		local dmg = math.floor(baseDmg * mult * (if isCrit then CombatConfig.PLAYER.CritMultiplier else 1) + 0.5)
		local heavyHit = isCrit or isSpecial or (comboAtSwing >= 4)
		local pushDir = if (isSpecial or comboAtSwing == 5) and info.dist > 0.1 then info.flat else nil
		if applyHitToEnemy(player, e, dmg, isCrit, heavyHit, pushDir) > 0 then
			if not isSpecial then EvoAbilityServer.bladeHit(player,char,e) end
			landed = true
			firstTarget = firstTarget or e
		end
	end

	if landed then
		Progression.gainEnergy(player, Evolutions.ENERGY.HitRegen)
	end
	-- Cadeia de combo: conta apenas golpes que realmente acertaram dentro da janela
	if not isSpecial then
		if landed then
			if now - pc.lastLandedAt <= CombatConfig.PLAYER.ComboHitWindow then
				pc.chain += 1
			else
				pc.chain = 1
			end
			pc.lastLandedAt = now
		elseif now - pc.lastLandedAt > CombatConfig.PLAYER.ComboHitWindow then
			pc.chain = 0
		end
		player:SetAttribute("ComboChain", pc.chain)
		if evo and pc.chain >= CombatConfig.PLAYER.ComboFinisherHits and comboAtSwing == 5 and now >= pc.finisherReadyAt and firstTarget and firstTarget.alive then
	-- evolucoes: o 5o golpe ja e o finalizador proprio da forma (sem a acrobacia/VFX do Tung Tung classico);
	-- a cadeia de 3 acertos adiciona uma explosao com a assinatura da evolucao
	pc.chain = 0
	pc.finisherReadyAt = now + CombatConfig.PLAYER.ComboFinisherCooldown
	player:SetAttribute("ComboChain", 0)
	-- 08/12: a explosao nasce onde a arma do jogador bate de verdade (ultima janela do 5o golpe, na frente do
	-- personagem depois da investida/salto), e nao na posicao do inimigo no instante do 1o acerto. Antes a Brasa
	-- Viva (TT3) dava o mini salto e o VFX ja tinha estourado em outro lugar.
	local fmv = EnemyMoves.Moves[evo.moves[5]]
	local fspd = evo.tempo * atkSpeed
	local fwait = 0
	if fmv and fmv.hits and #fmv.hits > 1 then
		fwait = math.max(0, (fmv.hits[#fmv.hits][1] - fmv.hits[1][1]) / fspd)
	end
	task.delay(fwait, function()
		local r2 = char.Parent and char:FindFirstChild("HumanoidRootPart")
		local h2 = char:FindFirstChildOfClass("Humanoid")
		if not r2 or not h2 or h2.Health <= 0 then
			return
		end
		local look = Vector3.new(r2.CFrame.LookVector.X, 0, r2.CFrame.LookVector.Z)
		look = if look.Magnitude > 0.05 then look.Unit else aimLook
		local fpos = r2.Position + look * (AR * 0.6)
		local gy = groundYAt(fpos.X, fpos.Z)
		if r2.Position.Y - gy < 14 then
			fpos = Vector3.new(fpos.X, gy + 2.2, fpos.Z) -- o cliente desenha o chao rachado 2.2 abaixo do ponto
		end
		CombatVFXEvent:FireAllClients("EvoFinisher", fpos, evo.fx.a, evo.index, look)
		for _, info in ipairs(enemiesInArc(r2.Position, look, CombatConfig.PLAYER.ComboFinisherRange, -0.2)) do
			local dmg = math.floor(baseDmg * CombatConfig.PLAYER.ComboFinisherMultiplier * 0.8 + 0.5)
			applyHitToEnemy(player, info.e, dmg, true, true, if info.dist > 0.1 then info.flat else nil)
		end
	end)
elseif pc.chain >= CombatConfig.PLAYER.ComboFinisherHits and comboAtSwing == 5 and now >= pc.finisherReadyAt and firstTarget and firstTarget.alive then
			pc.chain = 0
			pc.finisherReadyAt = now + CombatConfig.PLAYER.ComboFinisherCooldown
			player:SetAttribute("ComboChain", 0)
			cd.combo = 0
			local targetPos = firstTarget.root.Position
			char:SetAttribute("FinisherNonce", (tonumber(char:GetAttribute("FinisherNonce")) or 0) + 1)
			CombatVFXEvent:FireAllClients("ComboFinisher", root.Position, CombatConfig.PLAYER_ABILITY.Color, 1, (targetPos - root.Position))
			-- Impacto da finalizacao sincronizado com o pouso da acrobacia (~0.42s)
			task.delay(0.42, function()
				if not player.Parent then return end
				local cRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if not cRoot then return end
				CombatVFXEvent:FireAllClients("ComboFinisherImpact", cRoot.Position, CombatConfig.PLAYER_ABILITY.Color, CombatConfig.PLAYER.ComboFinisherRange, Vector3.zero)
				for _, info in ipairs(enemiesInArc(cRoot.Position, aimLook, CombatConfig.PLAYER.ComboFinisherRange, -2)) do
					local dmg = math.floor(baseDmg * CombatConfig.PLAYER.ComboFinisherMultiplier + 0.5)
					applyHitToEnemy(player, info.e, dmg, true, true, if info.dist > 0.1 then info.flat else nil)
				end
			end)
		end
	end
	end)
end)

-- =========================================================================
-- MAQUINA DE ESTADOS DA IA COM NAVEGACAO DE RELEVO E DESVIO DE OBSTACULOS (§15.7)
-- =========================================================================
local function findNearestPlayer(origin, maxRange)
	local bestPlayer, bestRoot, bestDist = nil, nil, maxRange
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if root and hum and hum.Health > 0 then
			local d = (Vector3.new(root.Position.X, 0, root.Position.Z) - Vector3.new(origin.X, 0, origin.Z)).Magnitude
			if d < bestDist then
				bestDist = d
				bestPlayer = p
				bestRoot = root
			end
		end
	end
	return bestPlayer, bestRoot, bestDist
end

local function moveWithObstacleAvoidance(e, desiredDir, speed, dt)
	local moveDir = desiredDir
	if e.avoidTimer > 0 then
		e.avoidTimer -= dt
		moveDir = e.avoidDir
	else
		local hit = checkObstacleAhead(e.pos, desiredDir, 7.5 + e.root.Size.X * 0.4)
		if hit then
			-- Desvia lateralmente contornando o obstaculo + salta se for degrau baixo
			local sideVec = Vector3.new(-desiredDir.Z, 0, desiredDir.X) * e.strafeSign
			e.avoidDir = (sideVec * 0.85 + desiredDir * 0.35).Unit
			e.avoidTimer = 0.65
			moveDir = e.avoidDir
			if e.spec.jumpEnabled and e.airHeight <= 0.1 then
				e.airVelY = 24
			end
		end
	end

	local nextP = e.pos + moveDir * speed * dt
	local nextGY = groundYAt(nextP.X, nextP.Z)
	local curGY = groundYAt(e.pos.X, e.pos.Z)
	-- Responde a mudanca de altura do terreno saltando suavemente quando ha degrau
	if nextGY - curGY > 1.8 and e.airHeight <= 0.1 then
		e.airVelY = 22
	end
	e.pos = Vector3.new(nextP.X, nextGY, nextP.Z)
	e.targetYaw = math.atan2(-moveDir.X, -moveDir.Z)
	e.moveSpeedNorm = math.clamp(speed / math.max(1, e.spec.chaseSpeed), 0, 1)

	-- Deteccao de travamento (stuck check): se deslocamento real for baixo, alterna lado de desvio
	local moved = (Vector3.new(e.pos.X, 0, e.pos.Z) - Vector3.new(e.lastPos.X, 0, e.lastPos.Z)).Magnitude
	if moved < speed * dt * 0.22 then
		e.stuckAcc += dt
		if e.stuckAcc > 0.75 then
			e.stuckAcc = 0
			e.strafeSign = -e.strafeSign
			e.avoidDir = Vector3.new(-desiredDir.Z, 0, desiredDir.X) * e.strafeSign
			e.avoidTimer = 0.8
		end
	else
		e.stuckAcc = 0
	end
	e.lastPos = e.pos
end

-- =========================================================================
-- HABILIDADES ESPECIAIS (servidor autoritativo; clientes so recebem eventos visuais)
-- =========================================================================
local function playersNear(pos, radius, maxDy)
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local c = p.Character
		local r = c and c:FindFirstChild("HumanoidRootPart")
		local h = c and c:FindFirstChildOfClass("Humanoid")
		if r and h and h.Health > 0 then
			local d = Vector3.new(r.Position.X - pos.X, 0, r.Position.Z - pos.Z).Magnitude
			if d <= radius and math.abs(r.Position.Y - pos.Y) <= (maxDy or 10) then
				table.insert(list, { player = p, root = r, dist = d })
			end
		end
	end
	return list
end

-- Arremesso validado pelo servidor: confere desaceleracao brusca junto a tronco/obstaculo solido real
local function watchThrowImpact(player, throwDir, bonus, color)
	task.spawn(function()
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not root then return end
		local pc = getPlayerCombat(player)
		pc.thrownUntil = os.clock() + 1.4
		local lastSpeed = 0
		local t0 = os.clock()
		task.wait(0.12)
		while os.clock() - t0 < 1.3 and root.Parent do
			local v = root.AssemblyLinearVelocity
			local flatSpeed = Vector3.new(v.X, 0, v.Z).Magnitude
			if lastSpeed > 40 and flatSpeed < lastSpeed * 0.35 then
				local worldFolder = Workspace:FindFirstChild("DreamcoreGenerated")
				if worldFolder then
					local params = RaycastParams.new()
					params.FilterType = Enum.RaycastFilterType.Include
					params.FilterDescendantsInstances = { worldFolder }
					local hit = Workspace:Raycast(root.Position, throwDir * 7, params)
					local role = hit and hit.Instance:GetAttribute("CollisionRole")
					if hit and role and role ~= "Boundary" then
						damagePlayer(player, bonus, -throwDir, false)
						CombatVFXEvent:FireAllClients("ThrowImpact", hit.Position, color, 1, -throwDir)
					end
				end
				break
			end
			lastSpeed = flatSpeed
			task.wait(0.05)
		end
		pc.thrownUntil = 0
	end)
end

local function beginGrab(e, targetPlayer, targetRoot, cfg, holdKind)
	if (playerIFrames[targetPlayer] or 0) > os.clock() then
		CombatVFXEvent:FireAllClients("PerfectDodge", targetRoot.Position, Color3.fromRGB(122, 246, 242), 1.0)
		return false
	end
	e.grabbedPlayer = targetPlayer
	targetPlayer.Character:SetAttribute("GrabbedByEnemy", e.model.Name)
	damagePlayer(targetPlayer, cfg.grabDamage or cfg.damage, nil, false)
	CombatVFXEvent:FireClient(targetPlayer, "GrabHold", e.root.Position, e.spec.vfxColor, cfg.grabHold or cfg.hold, e.model)
	-- Comunica a todos onde a vitima fica presa (cauda/mao) para a apresentacao local
	CombatVFXEvent:FireAllClients("GrabStart", e.root.Position, e.spec.vfxColor, if holdKind == "Tail" then e.tailSide else 0, e.root.CFrame.LookVector)
	return true
end

local function performThrow(e, cfg)
	local p = e.grabbedPlayer
	e.grabbedPlayer = nil
	if not p or not p.Parent or not p.Character then return end
	p.Character:SetAttribute("GrabbedByEnemy", nil)
	local look = e.root.CFrame.LookVector
	local throwDir = Vector3.new(look.X, 0, look.Z)
	throwDir = if throwDir.Magnitude > 0.05 then throwDir.Unit else Vector3.new(0, 0, -1)
	-- O cliente dono do personagem executa o arremesso (fisica local fluida); dano extra so com validacao do servidor
	CombatVFXEvent:FireClient(p, "GrabThrow", e.root.Position, e.spec.vfxColor, cfg.throwSpeed, throwDir * cfg.throwUp + Vector3.new(0, cfg.throwUp, 0))
	CombatVFXEvent:FireAllClients("ThrowLaunch", e.root.Position, e.spec.vfxColor, 1, throwDir)
	watchThrowImpact(p, throwDir, cfg.impactBonusDamage, e.spec.vfxColor)
end

local function stepEnemy(e, dt, now, clock)
	if not e.alive then
		if now >= e.respawnAt then
			e.alive = true
			e.phase = 1
			e.fury = false
			e.furyDone = false
			e.health = enemyMaxHealth(e)
			e.humanoid.MaxHealth = e.health
			e.humanoid.Health = e.health
			e.airHeight = 0
			e.airVelY = 0
			e.targetAirHeight = 0
			e.pos = e.homePos
			e.lastPos = e.homePos
			e.state = "Patrol"
			e.model:SetAttribute("MaxHealth", e.health)
			e.model:SetAttribute("Health", e.health)
			e.model:SetAttribute("BossPhase", 1)
			e.model:SetAttribute("BossFury", false)
			e.model:SetAttribute("ActionState", "Idle")
			setModelVisible(e.model, true)
			if e.skin then
				SkinnedAI.reset(e)
			end
			local bb = e.root:FindFirstChildOfClass("BillboardGui")
			if bb then
				bb.Enabled = true
				local fill = bb:FindFirstChild("Fill", true)
				if fill then fill.Size = UDim2.fromScale(1, 1) end
			end
		end
		return
	end
	-- V42: inimigos sem jogador a menos de ~520 studs ficam dormentes (mundo aberto grande, custo zero)
	e.dormantCheckAt = e.dormantCheckAt or 0
	if now >= e.dormantCheckAt then
		e.dormantCheckAt = now + 1 + (e.seedIdx % 5) * 0.1
		local near = false
		for _, pl in ipairs(Players:GetPlayers()) do
			local ch = pl.Character
			local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
			if hrp and (hrp.Position - e.pos).Magnitude < 520 then
				near = true
				break
			end
		end
		e.dormant = not near
	end
	if e.dormant then
		return
	end
	if e.ctrl or e.qaFrozen then
		return -- posicao guiada por uma habilidade (EvoAbilityServer) ou congelada pelo QA do Studio
	end
	if e.skin then
		SkinnedAI.step(e, dt, now)
		return
	end
	-- habilidade especial em andamento: ela guia posicao/orientacao; a IA comum espera
	if e.abil then
		EnemyAbilities.tickEnemy(e, dt)
		updateEnemyTransform(e, dt)
		return
	end

	local spec = e.spec
	local cdm = enemyCooldownMult(e)
	local spd = enemySpeedMult(e)
	local distFromHome = (Vector3.new(e.pos.X, 0, e.pos.Z) - Vector3.new(e.homePos.X, 0, e.homePos.Z)).Magnitude
	local targetPlayer, targetRoot, targetDist = findNearestPlayer(e.pos, spec.aggroRange * (if e.eventBuffed then 1.15 else 1))
	-- Jogadores sendo arremessados nao sao perseguidos (sem combos injustos)
	if targetPlayer and getPlayerCombat(targetPlayer).thrownUntil > now and e.grabbedPlayer ~= targetPlayer then
		targetPlayer, targetRoot = nil, nil
	end

	if targetRoot then
		local dy = targetRoot.Position.Y - e.root.Position.Y
		e.lookPitch = math.clamp(math.atan2(dy, math.max(5, targetDist)), -0.45, 0.55)
	else
		e.lookPitch *= math.clamp(1 - dt * 5, 0, 1)
	end

	local busy = (e.state == "Windup" or e.state == "Strike" or e.state == "SpinWindup" or e.state == "Spin" or e.state == "Cast"
		or e.state == "TailWindup" or e.state == "TailStrike" or e.state == "Grabbing" or e.state == "FuryTransform")
	if not busy and (distFromHome > spec.leashRange or (targetRoot and (Vector3.new(targetRoot.Position.X, 0, targetRoot.Position.Z) - Vector3.new(e.homePos.X, 0, e.homePos.Z)).Magnitude > spec.leashRange + 14)) then
		targetPlayer = nil
		targetRoot = nil
		if e.state ~= "Return" then
			releaseGrab(e)
			setEnemyState(e, "Return", 0)
		end
		e.targetAirHeight = 0
	end

	e.moveSpeedNorm = 0
	local flatDir = Vector3.new(0, 0, 1)
	if targetRoot then
		local toT = targetRoot.Position - e.pos
		if Vector3.new(toT.X, 0, toT.Z).Magnitude > 0.1 then
			flatDir = Vector3.new(toT.X, 0, toT.Z).Unit
		end
	end
	local function faceTarget()
		if targetRoot then
			e.targetYaw = math.atan2(-flatDir.X, -flatDir.Z)
		end
	end

	-- ===== Estados de habilidade =====
	if e.state == "FuryTransform" then
		e.stateTimer -= dt
		faceTarget()
		if e.stateTimer <= 0 then
			e.fury = true
			setEnemyState(e, "Chase", 0)
			e.nextAttackAt = now + 0.4
		end

	elseif e.state == "Stunned" then
		e.stateTimer -= dt
		if e.stateTimer <= 0 then
			setEnemyState(e, "Chase", 0)
		end

	elseif e.state == "TailWindup" then
		e.stateTimer -= dt
		faceTarget()
		if e.stateTimer <= 0 then
			local cfg = spec.tails or spec.grab
			local isGrab = (e.tailAction == "Grab" or e.tailAction == "BossGrab")
			local grabRange = cfg.grabRange or cfg.range
			if isGrab then
				if targetPlayer and targetRoot and targetDist <= grabRange + 2 and beginGrab(e, targetPlayer, targetRoot, cfg, if e.tailAction == "Grab" then "Tail" else "Hand") then
					setEnemyState(e, "Grabbing", cfg.grabHold or cfg.hold)
				else
					setEnemyState(e, "Recover", 0.7) -- errou: janela de punicao para o jogador
				end
				e.nextGrabAt = now + (cfg.grabCooldown or cfg.cooldown) * cdm
			elseif spec.tails then
				setEnemyState(e, "TailStrike", 0.42)
				CombatVFXEvent:FireAllClients("TailLash", e.root.Position, spec.vfxColor, e.tailSide, e.root.CFrame.LookVector)
				for _, info in ipairs(playersNear(e.root.Position, cfg.lashRange, 9)) do
					local to = Vector3.new(info.root.Position.X - e.pos.X, 0, info.root.Position.Z - e.pos.Z)
					local look = e.root.CFrame.LookVector
					if to.Magnitude < 4 or to.Unit:Dot(Vector3.new(look.X, 0, look.Z).Unit) > 0.25 then
						damagePlayer(info.player, cfg.lashDamage * enemyDamageMult(e), if to.Magnitude > 0.1 then to.Unit else nil, true)
					end
				end
			end
			e.model:SetAttribute("TailAction", "")
			if spec.tails then
				e.nextAbilityAt = now + cfg.cooldown * cdm
			end
		end

	elseif e.state == "TailStrike" then
		e.stateTimer -= dt
		if e.stateTimer <= 0 then
			setEnemyState(e, "Recover", 0.45)
		end

	elseif e.state == "Grabbing" then
		e.stateTimer -= dt
		faceTarget()
		local victim = e.grabbedPlayer
		if not victim or not victim.Parent or not victim.Character then
			releaseGrab(e)
			setEnemyState(e, "Recover", 0.5)
		elseif e.stateTimer <= 0 then
			performThrow(e, spec.tails or spec.grab)
			setEnemyState(e, "Recover", 0.7)
		end

	elseif e.state == "Windup" then
		e.stateTimer -= dt
		faceTarget()
		if e.stateTimer <= 0 then
			setEnemyState(e, "Strike", 0.36)
			e.model:SetAttribute("AttackPattern", e.attackPattern)
			local hitRadius = spec.attackRange + (if e.attackPattern == 2 then 5.5 else 2.2)
			local isHeavy = (spec.tier >= 4 or e.attackPattern == 2)
			local vfxName = if spec.tier == 5 and e.phase >= 2 then "BossAirStrike"
				elseif spec.tier == 5 then "BossTriBladeSlash"
				elseif spec.tier == 4 then "MiniBossDualScythe"
				elseif spec.tier == 3 then "EnemyStrongSlash"
				else "EnemyWeakSlash"
			CombatVFXEvent:FireAllClients(vfxName, e.root.Position, if e.fury then Color3.fromRGB(220, 30, 70) else spec.vfxColor, spec.tier, e.root.CFrame.LookVector)
			if targetPlayer and targetRoot then
				local dNow = (Vector3.new(targetRoot.Position.X, 0, targetRoot.Position.Z) - Vector3.new(e.pos.X, 0, e.pos.Z)).Magnitude
				local dyNow = math.abs(targetRoot.Position.Y - e.root.Position.Y)
				if dNow <= hitRadius and dyNow <= 13 then
					damagePlayer(targetPlayer, spec.damage * enemyDamageMult(e), flatDir, isHeavy)
				end
			end
			if spec.tier == 5 and e.phase >= 2 and e.attackPattern == 3 then
				e.targetAirHeight = 0
			end
		end

	elseif e.state == "Strike" then
		e.stateTimer -= dt
		if e.stateTimer <= 0 then
			-- combo encadeado: emenda o proximo golpe sem voltar a perseguir (nunca um golpe so)
			local inReach = targetRoot and targetDist <= spec.attackRange * 1.35
			if (e.comboLeft or 0) > 0 and inReach then
				e.comboLeft -= 1
				e.attackPattern = (e.attackPattern % 3) + 1
				local finisher = e.comboLeft == 0 and spec.tier >= 3
				e.model:SetAttribute("ComboFinisher", finisher)
				if finisher and e.airHeight <= 0.1 then
					e.airVelY = 22 -- finalizador com salto + giro
				end
				faceTarget()
				local cw = if e.fury or auroraActive() then 0.16 else 0.22
				e.model:SetAttribute("WindupDur", cw)
				setEnemyState(e, "Windup", cw)
				e.model:SetAttribute("AttackPattern", e.attackPattern)
			else
				e.comboLeft = 0
				e.model:SetAttribute("ComboFinisher", false)
				e.nextAttackAt = math.max(e.nextAttackAt, now + spec.attackCooldown * 0.8 * cdm)
				-- recuo com dash (e salto nos niveis altos) apos o combo: quanto maior a hierarquia, mais frequente
				if targetRoot and math.random() < 0.25 + spec.tier * 0.1 then
					local side = Vector3.new(-flatDir.Z, 0, flatDir.X) * e.strafeSign
					e.avoidDir = (-flatDir * 0.85 + side * 0.45).Unit
					e.strafeSign = -e.strafeSign
					e.dashStrike = false
					if spec.tier >= 3 and e.airHeight <= 0.1 and math.random() < 0.5 then
						e.airVelY = 24
					end
					setEnemyState(e, "Dash", 0.26)
					CombatVFXEvent:FireAllClients("EnemyDash", e.root.Position, spec.vfxColor, spec.tier, e.avoidDir)
				else
					setEnemyState(e, "Recover", if spec.tier >= 4 then 0.56 else 0.38)
				end
			end
		end

	elseif e.state == "Recover" then
		e.stateTimer -= dt
		if e.stateTimer <= 0 then
			setEnemyState(e, "Chase", 0)
		end

	elseif e.state == "Dash" then
		e.stateTimer -= dt
		moveWithObstacleAvoidance(e, e.avoidDir, spec.chaseSpeed * 2.35 * spd, dt)
		e.model:SetAttribute("ActionState", "Dash")
		if e.dashStrike and targetRoot and targetDist <= spec.attackRange * 1.25 then
			e.stateTimer = 0 -- chegou: corta direto do dash
		end
		if e.stateTimer <= 0 then
			if e.dashStrike and targetRoot and targetDist <= spec.attackRange * 1.4 then
				-- investida + corte (dash strike): golpe rapido sem voltar a perseguir
				e.dashStrike = false
				e.attackPattern = (e.attackPattern % 3) + 1
				e.comboLeft = (if spec.tier >= 4 then 2 elseif spec.tier == 3 then 1 else 0) + (if e.fury or auroraActive() then 1 else 0)
				e.model:SetAttribute("ComboFinisher", false)
				local w = if spec.tier >= 4 then 0.14 else 0.18
				e.model:SetAttribute("WindupDur", w)
				faceTarget()
				setEnemyState(e, "Windup", w)
				e.model:SetAttribute("AttackPattern", e.attackPattern)
				e.nextAttackAt = now + (spec.attackCooldown + w) * cdm
			else
				e.dashStrike = false
				setEnemyState(e, "Chase", 0)
			end
		end

	elseif e.state == "Return" then
		local toHome = e.homePos - e.pos
		local dist = Vector3.new(toHome.X, 0, toHome.Z).Magnitude
		if dist < 4.5 then
			setEnemyState(e, "Patrol", 2.0)
			e.health = math.min(enemyMaxHealth(e), e.health + enemyMaxHealth(e) * 0.18)
			e.humanoid.Health = math.min(e.humanoid.MaxHealth, e.health)
			e.model:SetAttribute("Health", e.health)
			e.model:SetAttribute("ActionState", "Idle")
			refreshEnemyBar(e)
		else
			moveWithObstacleAvoidance(e, Vector3.new(toHome.X, 0, toHome.Z).Unit, spec.walkSpeed * 1.28, dt)
			e.model:SetAttribute("ActionState", "Return")
		end

	elseif targetRoot then
		local playerHeight = targetRoot.Position.Y - groundYAt(targetRoot.Position.X, targetRoot.Position.Z)
		local playerElevated = (targetRoot.Position.Y - e.root.Position.Y) > 5.0

		-- Boss final: acompanha o jogador no ar com limites (sem perseguicao impossivel)
		if spec.tier == 5 then
			if spec.aerial and playerHeight > spec.aerial.followThreshold then
				e.targetAirHeight = math.clamp(playerHeight - 2, 0, spec.aerial.maxAir)
			elseif e.phase >= 2 and not e.fury then
				e.targetAirHeight = if (math.floor((clock + e.seedIdx) * 0.25) % 2 == 0) then 12 else 2
			else
				e.targetAirHeight = 0
			end
		end

		local abilityReady = now >= e.nextAbilityAt
		local acted = false
		local tinfo = { player = targetPlayer, root = targetRoot, dist = targetDist, now = now }
		local hpFrac = e.health / math.max(1, enemyMaxHealth(e))
		-- N.2: Giro de Petalas quando o jogador esta perto (um Broto girando por vez em cada clareira)
		-- Studio (teste): Workspace.DebugForceAbility = "Id" forca a proxima habilidade de um inimigo que a tenha
		local forced = false
		if IS_STUDIO then
			local fid = Workspace:GetAttribute("DebugForceAbility")
			local key = fid and DEBUG_ABILITY_KEY[fid]
			if key and spec[key] and not EnemyAbilities.isBusy(e) then
				Workspace:SetAttribute("DebugForceAbility", nil)
				forced = EnemyAbilities.start(e, fid, tinfo)
			end
		end
		if forced then
			acted = true
		elseif spec.petalWhirl and abilityReady and EnemyAbilities.ready(e, "PetalWhirl") and targetDist <= spec.petalWhirl.triggerRange
			and (zoneSpinUntil[e.zoneName] or 0) < now and (targetDist > spec.attackRange * 0.6 or math.random() < 0.5) then
			local w = spec.petalWhirl
			zoneSpinUntil[e.zoneName] = now + w.windup + w.duration + w.recover + 1.5
			e.nextAbilityAt = now + w.cooldown * cdm
			acted = EnemyAbilities.start(e, "PetalWhirl", tinfo)
		-- N.3: Flor Predatoria a meia distancia (ou para cobrir a retirada quando esta ferido)
		elseif spec.predatorBloom and abilityReady and EnemyAbilities.ready(e, "PredatorBloom")
			and targetDist >= spec.predatorBloom.minRange * (if hpFrac < 0.35 then 0.6 else 1) and targetDist <= spec.predatorBloom.maxRange then
			e.nextAbilityAt = now + spec.predatorBloom.cooldown * cdm
			acted = EnemyAbilities.start(e, "PredatorBloom", tinfo)
		-- N.4 (15/12): agarrao com a cauda (perto) ou corte em X (meia distancia); evita repetir a mesma habilidade
		elseif spec.tailThrow and abilityReady and EnemyAbilities.ready(e, "TailTreeThrow") and targetDist <= spec.tailThrow.range - 2
			and (e.lastAbility ~= "TailTreeThrow" or not EnemyAbilities.ready(e, "PetalCrossCut")) then
			e.nextAbilityAt = now + 1.6 * cdm
			acted = EnemyAbilities.start(e, "TailTreeThrow", tinfo)
		elseif spec.crossCut and abilityReady and EnemyAbilities.ready(e, "PetalCrossCut") and targetDist >= spec.crossCut.minRange
			and targetDist <= spec.crossCut.maxRange then
			e.nextAbilityAt = now + (if hpFrac < 0.5 then 1.2 else 2) * cdm
			acted = EnemyAbilities.start(e, "PetalCrossCut", tinfo)
		elseif false and spec.tails and abilityReady and targetDist <= spec.tails.grabRange then
			e.tailSide = -e.tailSide
			e.tailAction = if now >= e.nextGrabAt and targetDist <= spec.tails.grabRange and targetDist > 8 then "Grab" else "Lash"
			if e.tailAction == "Grab" then
				e.nextGrabAt = now + spec.tails.grabCooldown * cdm -- alterna chicote/agarrao mesmo se o agarrao for interrompido
			end
			e.model:SetAttribute("TailSide", e.tailSide)
			e.model:SetAttribute("TailAction", e.tailAction)
			setEnemyState(e, "TailWindup", spec.tails.windup)
			CombatVFXEvent:FireAllClients("TailTelegraph", e.root.Position, spec.vfxColor, e.tailSide, Vector3.new(spec.tails.windup, if e.tailAction == "Grab" then 1 else 0, 0))
			acted = true
		-- N.5 (15/12): Rei Sakura le a posicao do jogador. No ar/voando: Execucao Aerea (derruba quem foge pelo ceu).
		-- Mantendo distancia: Tornado de Petalas (fecha o espaco e puxa). Perto e no chao: Execucao. Nunca repete a mesma
		-- habilidade em seguida e intercala com combos normais (pausa curta entre habilidades).
		elseif spec.aerialExec and abilityReady and EnemyAbilities.ready(e, "AerialExecution") and e.lastAbility ~= "AerialExecution"
			and targetDist <= spec.aerialExec.range and (playerHeight > spec.aerialExec.airSkip or targetDist <= spec.attackRange * 1.2 or hpFrac < 0.5) then
			e.nextAbilityAt = now + 2.4 * cdm
			acted = EnemyAbilities.start(e, "AerialExecution", tinfo)
		elseif spec.petalTornado and abilityReady and EnemyAbilities.ready(e, "PetalTornado") and e.lastAbility ~= "PetalTornado"
			and targetDist >= spec.petalTornado.minRange and targetDist <= spec.petalTornado.maxRange then
			e.nextAbilityAt = now + 2.8 * cdm
			acted = EnemyAbilities.start(e, "PetalTornado", tinfo)
		-- N.5: agarrao com aviso claro
		elseif spec.grab and now >= e.nextGrabAt and targetDist <= spec.grab.range and targetDist > 6 and e.airHeight < 4 then
			e.nextGrabAt = now + spec.grab.cooldown * cdm
			e.tailAction = "BossGrab"
			setEnemyState(e, "TailWindup", spec.grab.windup) -- reutiliza a janela de reacao (dash escapa)
			e.model:SetAttribute("TailAction", "BossGrab")
			CombatVFXEvent:FireAllClients("BossGrabTelegraph", e.root.Position, spec.vfxColor, spec.grab.windup, flatDir)
			acted = true
		end

		if not acted then
			if spec.sidestep and now >= e.nextSidestepAt and targetPlayer then
				local pc = getPlayerCombat(targetPlayer)
				if now - pc.lastAttackAt < 0.25 and targetDist < 13 then
					e.nextSidestepAt = now + spec.sidestep.cooldown * cdm
					if math.random() < spec.sidestep.chance then
						e.avoidDir = (Vector3.new(-flatDir.Z, 0, flatDir.X) * e.strafeSign * 0.9 - flatDir * 0.4).Unit
						e.strafeSign = -e.strafeSign
						setEnemyState(e, "Dash", spec.sidestep.duration)
						CombatVFXEvent:FireAllClients("EnemyDash", e.root.Position, spec.vfxColor, spec.tier, e.avoidDir)
						acted = true
					end
				end
			end
		end

		-- ferido (comuns): recua com dash para ganhar espaco; o Guardiao usa a distancia para invocar a flor
		if not acted and spec.tier <= 3 and hpFrac < 0.3 and targetDist < spec.attackRange * 1.3 and now >= e.nextDashAt and math.random() < 0.55 then
			e.nextDashAt = now + spec.dashCooldown * cdm
			e.avoidDir = (-flatDir * 0.9 + Vector3.new(-flatDir.Z, 0, flatDir.X) * e.strafeSign * 0.4).Unit
			e.strafeSign = -e.strafeSign
			e.dashStrike = false
			setEnemyState(e, "Dash", 0.28)
			CombatVFXEvent:FireAllClients("EnemyDash", e.root.Position, spec.vfxColor, spec.tier, e.avoidDir)
			if spec.predatorBloom then
				e.nextAbilityAt = math.min(e.nextAbilityAt, now + 0.6)
			end
			acted = true
		end

		if not acted then
			if spec.jumpHop and now >= e.nextHopAt and targetDist > spec.attackRange and targetDist < 26 and e.airHeight <= 0.1 then
				e.nextHopAt = now + spec.jumpHop.cooldown * cdm
				e.airVelY = 26
			end
			if now >= e.nextDashAt and targetDist > spec.attackRange * 0.95 and targetDist < spec.aggroRange * 0.88 then
				e.nextDashAt = now + (spec.dashCooldown + (e.seedIdx % 3) * 0.45) * cdm
				local isFlank = (spec.tier >= 3 and ((math.floor(clock) + e.seedIdx) % 3 == 0))
				local dashDir = if isFlank then (Vector3.new(-flatDir.Z, 0, flatDir.X) * e.strafeSign * 0.8 + flatDir * 0.5).Unit else flatDir
				e.avoidDir = dashDir
				-- perto o bastante: o dash termina num corte (investida); longe: so encurta a distancia
				e.dashStrike = targetDist < spec.attackRange * 4 and now >= e.nextAttackAt - 0.6
				setEnemyState(e, "Dash", if spec.tier == 2 then 0.26 elseif spec.tier == 3 then 0.34 else 0.42)
				if (spec.jumpEnabled or spec.tier >= 3) and (playerElevated or math.random() < 0.2 + spec.tier * 0.08) and e.airHeight <= 0.1 then
					e.airVelY = 28
				end
				CombatVFXEvent:FireAllClients("EnemyDash", e.root.Position, spec.vfxColor, spec.tier, dashDir)
			elseif targetDist <= spec.attackRange and now >= e.nextAttackAt then
				e.attackPattern = (e.attackPattern % 3) + 1
				-- tamanho do combo por nivel (furia/aurora: +1 golpe)
				e.comboLeft = (if spec.tier >= 5 then 3 elseif spec.tier == 4 then 3 elseif spec.tier == 3 then 2 else 1)
					+ (if e.fury or auroraActive() then 1 else 0)
				e.model:SetAttribute("ComboFinisher", false)
				local windup = spec.attackWindup * (if e.fury then 0.85 else 1)
				e.model:SetAttribute("WindupDur", windup)
				setEnemyState(e, "Windup", windup)
				e.nextAttackAt = now + (spec.attackCooldown + windup) * cdm
				faceTarget()
				e.model:SetAttribute("AttackPattern", e.attackPattern)
				CombatVFXEvent:FireAllClients("EnemyTelegraph", Vector3.new(e.pos.X, groundYAt(e.pos.X, e.pos.Z) + 0.35, e.pos.Z), if e.fury then Color3.fromRGB(220, 30, 70) else spec.vfxColor, spec.attackRange)
			elseif targetDist <= spec.attackRange * 0.72 and now < e.nextAttackAt and spec.tier >= 3 then
				local flankDir = Vector3.new(-flatDir.Z, 0, flatDir.X) * e.strafeSign
				moveWithObstacleAvoidance(e, flankDir, spec.walkSpeed * 0.85 * spd, dt)
				faceTarget()
				e.model:SetAttribute("ActionState", "Flank")
			elseif targetDist > spec.attackRange * 0.78 then
				moveWithObstacleAvoidance(e, flatDir, spec.chaseSpeed * spd, dt)
				e.model:SetAttribute("ActionState", "Chase")
			else
				faceTarget()
				e.model:SetAttribute("ActionState", "Observe")
			end
		end

	else
		e.targetAirHeight = 0
		e.stateTimer -= dt
		if e.state == "Observe" then
			e.model:SetAttribute("ActionState", "Observe")
			if e.stateTimer <= 0 then
				e.state = "Patrol"
				e.stateTimer = 3.2 + (e.seedIdx % 4) * 0.9
				e.patrolAngle += 1.15 * e.strafeSign
			end
		else
			if e.state ~= "Patrol" then
				e.state = "Patrol"
				e.stateTimer = 3.0
			end
			local patrolR = if spec.tier >= 4 then 13 else 17
			local goal = e.homePos + Vector3.new(math.cos(e.patrolAngle) * patrolR, 0, math.sin(e.patrolAngle) * patrolR)
			local toG = goal - e.pos
			local distG = Vector3.new(toG.X, 0, toG.Z).Magnitude
			if distG > 2.2 and e.stateTimer > 0 then
				moveWithObstacleAvoidance(e, Vector3.new(toG.X, 0, toG.Z).Unit, spec.walkSpeed * 0.55, dt)
				e.model:SetAttribute("ActionState", "Patrol")
			else
				e.state = "Observe"
				e.stateTimer = 1.6 + (e.seedIdx % 3) * 0.75
				e.model:SetAttribute("ActionState", "Observe")
			end
		end
	end

	updateEnemyTransform(e, dt)
end

EnemyAbilities.init({
	damagePlayer = damagePlayer,
	groundYAt = groundYAt,
	enemyDamageMult = enemyDamageMult,
	enemyCooldownMult = enemyCooldownMult,
	enemySpeedMult = enemySpeedMult,
	moveWithObstacleAvoidance = moveWithObstacleAvoidance,
	getPlayerCombat = getPlayerCombat,
	vfx = function(...)
		CombatVFXEvent:FireAllClients(...)
	end,
})
require(script.Parent:WaitForChild("EnemyAbilitiesSakura"))({
	isIFrame = function(p)
		return (playerIFrames[p] or 0) > os.clock()
	end,
	vfxTo = function(p, ...)
		CombatVFXEvent:FireClient(p, ...)
	end,
	releaseGrab = function(e)
		releaseGrab(e)
	end,
	getPlayerCombat = getPlayerCombat,
	groundYAt = groundYAt,
	moveWithObstacleAvoidance = moveWithObstacleAvoidance,
	enemySpeedMult = enemySpeedMult,
	enemyDamageMult = enemyDamageMult,
})

local LavaAbilities = require(script.Parent:WaitForChild("EnemyAbilitiesLava"))({
	groundYAt = groundYAt,
	moveWithObstacleAvoidance = moveWithObstacleAvoidance,
	enemySpeedMult = enemySpeedMult,
	enemyDamageMult = enemyDamageMult,
	playAnim = function(e, name, ts, noHit)
		return SkinnedAI.playExternal(e, name, ts, noHit)
	end,
	vfxAll = function(...)
		CombatVFXEvent:FireAllClients(...)
	end,
})

require(script.Parent:WaitForChild("EnemyAbilitiesInferno"))({
	groundYAt = groundYAt,
	moveWithObstacleAvoidance = moveWithObstacleAvoidance,
	enemySpeedMult = enemySpeedMult,
	enemyDamageMult = enemyDamageMult,
	playAnim = function(e, name, ts, noHit)
		return SkinnedAI.playExternal(e, name, ts, noHit)
	end,
	vfxAll = function(...)
		CombatVFXEvent:FireAllClients(...)
	end,
})

SkinnedAI.init({
	-- poderes dos rigados (EnemyAbilities): o passo da habilidade guia o inimigo; o golpe comum pode aplicar estado
	tickAbility = EnemyAbilities.tickEnemy,
	startPower = function(e, id, player, root, dist)
		local def = EnemyAbilities.DEFS[id]
		if not def or EnemyAbilities.isBusy(e) or (def.canStart and not def.canStart(e, root, dist)) then
			return false
		end
		return EnemyAbilities.start(e, id, { player = player, root = root, dist = dist })
	end,
	onEnemyHit = LavaAbilities.onEnemyHit,
	onEnemyMiss = LavaAbilities.onEnemyMiss,
	onFury = LavaAbilities.onFury,
	checkObstacleAhead = checkObstacleAhead,
	groundYAt = groundYAt,
	playersNear = playersNear,
	damagePlayer = damagePlayer,
	enemyDamageMult = enemyDamageMult,
	enemySpeedMult = enemySpeedMult,
	enemyCooldownMult = enemyCooldownMult,
	enemyMaxHealth = enemyMaxHealth,
	findNearestPlayer = findNearestPlayer,
	getPlayerCombat = getPlayerCombat,
	moveWithObstacleAvoidance = moveWithObstacleAvoidance,
	refreshEnemyBar = refreshEnemyBar,
	vfx = function(...)
		CombatVFXEvent:FireAllClients(...)
	end,
	clashPlayer = function(player, dir)
		local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if r then
			CombatVFXEvent:FireClient(player, "ClashKnock", r.Position, Color3.new(1, 1, 1), 0, dir)
		end
	end,
})

-- Aplica/remove o reforco do evento Aurora preservando a proporcao de vida atual (sem estados presos)
local function syncEventBuffs()
	local active = auroraActive()
	for _, e in ipairs(activeEnemies) do
		if e.eventBuffed ~= active then
			local ratio = e.health / math.max(1, enemyMaxHealth(e))
			e.eventBuffed = active
			local newMax = enemyMaxHealth(e)
			e.health = math.max(if e.alive then 1 else 0, math.floor(newMax * ratio + 0.5))
			e.humanoid.MaxHealth = newMax
			e.humanoid.Health = math.min(newMax, e.health)
			e.model:SetAttribute("MaxHealth", newMax)
			e.model:SetAttribute("Health", e.health)
			e.model:SetAttribute("AuroraAura", active)
			refreshEnemyBar(e)
		end
	end
end
ReplicatedStorage:GetAttributeChangedSignal("AuroraEventActive"):Connect(syncEventBuffs)

-- Gancho de QA apenas no Studio (nao existe em servidores publicados): permite testar fases de chefe sem grind
if RunService:IsStudio() then
	local qa = Instance.new("BindableFunction")
	qa.Name = "SakuraQA_Damage"
	qa.OnInvoke = function(model, amount, player)
		for _, e in ipairs(activeEnemies) do
			if e.model == model then
				return applyHitToEnemy(player, e, amount, false, false, nil)
			end
		end
		return 0
	end
	qa.Parent = game:GetService("ServerStorage")
	-- QA (so Studio): congela a IA de um inimigo para testes de habilidades com alvo parado
	local qf = Instance.new("BindableFunction")
	qf.Name = "SakuraQA_Freeze"
	qf.OnInvoke = function(model, on)
		for _, e in ipairs(activeEnemies) do
			if e.model == model then
				e.qaFrozen = on == true
				return true
			end
		end
		return false
	end
	qf.Parent = game:GetService("ServerStorage")
	-- QA (so Studio): Workspace.QARespawnAt (Vector3) faz o personagem renascer ao lado do inimigo em teste
	-- (sem isso, morrer no teste devolvia o criador ao inicio do mapa)
	local function qaPlace(char)
		local at = Workspace:GetAttribute("QARespawnAt")
		if typeof(at) ~= "Vector3" then
			return
		end
		local hrp = char:WaitForChild("HumanoidRootPart", 10)
		if not hrp then
			return
		end
		for _ = 1, 30 do
			if not char.Parent then
				return
			end
			if (hrp.Position - at).Magnitude > 25 then
				char:PivotTo(CFrame.new(at))
			end
			task.wait(0.1)
		end
	end
	local function qaHook(p)
		p.CharacterAdded:Connect(function(char)
			task.delay(1, qaPlace, char)
		end)
	end
	Players.PlayerAdded:Connect(qaHook)
	for _, p in ipairs(Players:GetPlayers()) do
		qaHook(p)
	end
end

-- Atualiza estado musical dinamico por proximidade de combate / Mini Boss / Boss Final
local function updateDynamicAudioStates()
	for _, player in ipairs(Players:GetPlayers()) do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not root then
			continue
		end
		local bestState = "Exploration"
		local nearestBoss = nil
		for _, e in ipairs(activeEnemies) do
			if not e.alive then
				continue
			end
			local d = (root.Position - e.root.Position).Magnitude
			if e.spec.tier == 5 and d < 115 then
				bestState = if e.phase >= 2 then "FinalBossPhase2" else "FinalBoss"
				nearestBoss = e
				break
			elseif e.spec.tier == 4 and d < 92 then
				bestState = "MiniBoss"
				nearestBoss = e
			elseif d < 54 and bestState == "Exploration" then
				bestState = if e.state == "Chase" or e.state == "Windup" or e.state == "Strike" or e.state == "Dash" then "Combat" else "Alert"
			end
		end
		if playerAudioState[player] ~= bestState then
			playerAudioState[player] = bestState
			AudioStateEvent:FireClient(player, bestState)
		end
		if nearestBoss then
			player:SetAttribute("ActiveBossName", if nearestBoss.style then nearestBoss.style.name else nearestBoss.spec.displayName)
			player:SetAttribute("ActiveBossHealth", nearestBoss.health)
			player:SetAttribute("ActiveBossMaxHealth", enemyMaxHealth(nearestBoss))
			player:SetAttribute("ActiveBossPhase", nearestBoss.phase)
		else
			player:SetAttribute("ActiveBossName", "")
		end
	end
end

-- Spawna todos os territorios apos o mundo ficar Ready
task.spawn(function()
	local deadline = time() + 60
	while ReplicatedStorage:GetAttribute("ForestState") ~= "Ready" and time() < deadline do
		task.wait(0.25)
	end
	if ReplicatedStorage:GetAttribute("ForestState") ~= "Ready" then
		return
	end

	-- Floresta Sakura: mais inimigos e bem separados (fracos perto do spawn nas clareiras A, fortes na mata B)
	local sakuraPlaced = {}
	local function scatter(key, z, count, minSep, spread)
		local rng = Random.new(#z.name * 104729 + math.floor(z.center.X))
		for i = 1, count do
			local best
			for _try = 1, 60 do
				local a = rng:NextNumber() * math.pi * 2
				local r = spread * math.sqrt(rng:NextNumber())
				local p = z.center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
				local ok = true
				for _, q in ipairs(sakuraPlaced) do
					if (Vector3.new(q.X - p.X, 0, q.Z - p.Z)).Magnitude < minSep then
						ok = false
						break
					end
				end
				if ok then
					best = p
					break
				end
			end
			if not best then
				local ang = (i / count) * math.pi * 2
				best = z.center + Vector3.new(math.cos(ang) * spread * 0.7, 0, math.sin(ang) * spread * 0.7)
			end
			table.insert(sakuraPlaced, best)
			createEnemyModel(key, best, z.name, 0)
		end
	end
	for _, zA in ipairs(CombatConfig.ZONES.ZoneA) do
		scatter("EnemyWeak_N2", zA, zA.count + 2, 46, zA.radius * 1.9)
	end
	for _, zB in ipairs(CombatConfig.ZONES.ZoneB) do
		scatter("EnemyStrong_N3", zB, zB.count + 1, 56, zB.radius * 1.9)
	end
	for idx, zC in ipairs(CombatConfig.ZONES.ZoneC) do
		createEnemyModel("MiniBoss_N4", zC.center, zC.name, idx)
	end
	for idx, zD in ipairs(CombatConfig.ZONES.ZoneD) do
		createEnemyModel("FinalBoss_N5", zD.center, zD.name, idx)
	end

	-- V42: inimigos e chefes das novas regioes (spawnam quando a regiao termina de gerar)
	task.spawn(function()
		local okWR, WorldRegions = pcall(function()
			return require(ReplicatedStorage:WaitForChild("WorldRegions", 10))
		end)
		if not okWR or not WorldRegions then
			return
		end
		for _, region in ipairs(WorldRegions.LIST) do
			local attr = "RegionState_" .. region.id
			local waitUntil = os.clock() + 600
			while ReplicatedStorage:GetAttribute(attr) ~= "Ready" and os.clock() < waitUntil do
				if ReplicatedStorage:GetAttribute(attr) == "Failed" then
					break
				end
				task.wait(1)
			end
			if ReplicatedStorage:GetAttribute(attr) == "Ready" then
				-- Espalha cada grupo pelo territorio (nada grudado): amostragem com distancia minima por nivel,
				-- fora da lava e de degraus fortes; mesma especie por grupo, grupos separados.
				local lavaParams = OverlapParams.new()
				lavaParams.FilterType = Enum.RaycastFilterType.Include
				lavaParams.FilterDescendantsInstances = CollectionService:GetTagged("Lava")
				local function goodSpot(p)
					local gy = groundYAt(p.X, p.Z)
					for _, o in ipairs({ Vector3.new(5, 0, 0), Vector3.new(-5, 0, 0), Vector3.new(0, 0, 5), Vector3.new(0, 0, -5) }) do
						if math.abs(groundYAt(p.X + o.X, p.Z + o.Z) - gy) > 4 then
							return false
						end
					end
					local hits = Workspace:GetPartBoundsInBox(CFrame.new(p.X, gy + 1, p.Z), Vector3.new(12, 6, 12), lavaParams)
					return #hits == 0
				end
				local placed = {} -- todos os inimigos da regiao: separacao vale tambem entre territorios vizinhos
				for _, z in ipairs(region.enemyZones) do
					local spec = CombatConfig.ENEMIES[z.key]
					if spec then
						local rng = Random.new(#z.name * 7919 + math.floor(z.at.X))
						-- servidores de ate 10 jogadores: o dobro de inimigos comuns, cada um no seu espaco (luta 1x1
						-- sem outro inimigo entrando): separacao bem maior que o raio de aggro, territorio mais amplo
						local minSep = if spec.tier >= 3 then 78 else 62
						local spread = math.min(z.radius * 4.4, 150)
						local count = if spec.tier >= 3 then z.count + 2 else z.count * 2
						for _ = 1, count do
							local best = nil
							for _try = 1, 60 do
								local a = rng:NextNumber() * math.pi * 2
								local r = spread * math.sqrt(rng:NextNumber())
								local p = region.origin + z.at + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
								local ok = true
								for _, q in ipairs(placed) do
									if (Vector3.new(q.X - p.X, 0, q.Z - p.Z)).Magnitude < minSep then
										ok = false
										break
									end
								end
								-- arenas de mini boss/boss ficam livres (territorio deles)
								for _, d in ipairs(region.domains) do
									local dp = region.origin + d.at
									if ok and (Vector3.new(dp.X - p.X, 0, dp.Z - p.Z)).Magnitude < 130 then
										ok = false
									end
								end
								if ok and goodSpot(p) then
									best = p
									break
								end
							end
							if best then
								table.insert(placed, best)
								createEnemyModel(z.key, best, region.displayName .. " — " .. z.name, 0)
							end
						end
					end
				end
				for idx, d in ipairs(region.domains) do
					if CombatConfig.ENEMIES[d.key] then
						createEnemyModel(d.key, region.origin + d.at, d.name, 10 + idx)
					end
				end
				ReplicatedStorage:SetAttribute("ActiveRPGEnemyCount", #activeEnemies)
				print("[Dreamcore RPG] Regiao", region.id, "povoada. Total:", #activeEnemies)
			end
		end
	end)

	syncEventBuffs()
	ReplicatedStorage:SetAttribute("ActiveRPGEnemyCount", #activeEnemies)
	print("[Dreamcore RPG] Spawnei", #activeEnemies, "inimigos/bosses articulados em Zonas A, B, C e 3 Arenas Zona D.")

	local acc = 0
	local audioAcc = 0
	local clock = 0
	RunService.Heartbeat:Connect(function(dt)
		local stepDt = math.min(dt, 0.08)
		acc += stepDt
		audioAcc += stepDt
		if acc >= 0.05 then -- 20 Hz fluido e leve para mobile
			local tickDt = acc
			acc = 0
			clock += tickDt
			local now = os.clock()
			-- posicoes dos jogadores uma vez por tick (no maximo 10 por servidor)
			local pPos = {}
			for _, pl in ipairs(Players:GetPlayers()) do
				local r = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
				if r then
					table.insert(pPos, r.Position)
				end
			end
			for _, e in ipairs(activeEnemies) do
				-- dormencia: sem jogador a 420 studs e em repouso/patrulha, a IA nao roda (mapa cheio sem custo)
				e.dormCheck = (e.dormCheck or 0) - tickDt
				if e.dormCheck <= 0 then
					e.dormCheck = 0.8 + math.random() * 0.4
					local nearest = math.huge
					local ep = e.root and e.root.Position
					if ep then
						for _, p in ipairs(pPos) do
							nearest = math.min(nearest, (p - ep).Magnitude)
						end
					end
					local calm = e.state == "Patrol" or e.state == "Idle" or e.state == "Observe"
					e.dormant = calm and nearest > 420
				end
				if e.dormant then
					if not e.dormSet then
						e.dormSet = true
						e.model:SetAttribute("ActionState", "Idle")
						e.model:SetAttribute("MoveSpeedNorm", 0)
					end
					continue
				end
				e.dormSet = false
				local ok, err = pcall(stepEnemy, e, tickDt, now, clock)
				if not ok then
					warn("[Dreamcore RPG] IA falhou em", e.model.Name, err)
					e.state = "Recover"
					e.stateTimer = 0.5
				end
			end
			EnemyAbilities.step(tickDt)
		end
		if audioAcc >= 0.6 then
			audioAcc = 0
			updateDynamicAudioStates()
		end
	end)
end)
