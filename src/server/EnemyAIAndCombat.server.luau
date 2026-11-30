-- Sistema de Combate Autoritativo + Rigs Articulados + IA de Navegacao Inteligente por Tier (§15.1, §15.7, §15.11).
-- Cria Humanoid + Animator no servidor para cada inimigo/chefe, rigs articulados de 6 membros com armas nas maos,
-- deteccao de obstaculos e relevo, leitura de altura do jogador, variacao deterministica por NPC e respeito estrito a zonas.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CombatConfig = require(ReplicatedStorage:WaitForChild("CombatConfig"))
local CharacterRigBuilder = require(ReplicatedStorage:WaitForChild("CharacterRigBuilder"))

local remotes = ReplicatedStorage:WaitForChild("RPGRemotes", 20)
local CombatAction = remotes:WaitForChild("CombatAction")
local CombatVFXEvent = remotes:WaitForChild("CombatVFXEvent")
local AudioStateEvent = remotes:WaitForChild("AudioStateEvent")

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

local terrainRayParams = RaycastParams.new()
terrainRayParams.FilterType = Enum.RaycastFilterType.Include

local obstacleRayParams = RaycastParams.new()
obstacleRayParams.FilterType = Enum.RaycastFilterType.Include

local function groundYAt(x, z)
	terrainRayParams.FilterDescendantsInstances = { Workspace.Terrain }
	local hit = Workspace:Raycast(Vector3.new(x, 120, z), Vector3.new(0, -220, 0), terrainRayParams)
	return if hit then hit.Position.Y else 0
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
	player:SetAttribute("Essence", essence + enemySpec.essenceReward)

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

local function createEnemyModel(specKey, homePos, zoneName, arenaIdx)
	npcCounter += 1
	local seedIdx = npcCounter
	local spec = CombatConfig.ENEMIES[specKey]
	local model = Instance.new("Model")
	model.Name = spec.displayName
	model:SetAttribute("EnemyKey", specKey)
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
	local rootSize = if spec.tier == 5 then Vector3.new(6.2, 13.5, 5.2)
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
	local rigData = CharacterRigBuilder.buildArticulatedRig(spec.assetKey, root, model, 1.0)
	local hipOffset = if rigData then rigData.hipHeight else (rootSize.Y * 0.5)

	-- Anexa arma(s) 3D diretamente na(s) mao(s) articulada(s) via Motor6D!
	if rigData then
		local sides = if spec.dualWeapon then { "Right", "Left" } else { "Right" }
		for _, side in ipairs(sides) do
			local gripOff = if spec.tier == 5 then Vector3.new(0.2, -0.4, -0.8)
				elseif spec.tier == 4 then Vector3.new(if side == "Right" then 0.3 else -0.3, -0.35, -0.6)
				else Vector3.new(0.15, -0.25, -0.45)
			local gripRot = if spec.tier == 4 then CFrame.Angles(math.rad(-35), if side == "Right" then math.rad(15) else math.rad(-15), 0)
				else CFrame.Angles(math.rad(-22), 0, 0)
			local wMesh = CharacterRigBuilder.attachWeaponToArm(rigData, side, spec.weaponKey, spec.weaponScale, gripOff, gripRot)
			if wMesh then
				attachWeaponTrail(wMesh, Color3.fromRGB(255, 240, 250), spec.vfxColor)
			end
		end
	end

	-- Barra de vida discreta acima de inimigos comuns (Mini Boss e Boss Final usam Boss Bar no topo da UI)
	if spec.tier <= 3 then
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(156, 36)
		bb.StudsOffset = Vector3.new(0, (if rigData then rigData.highestY else rootSize.Y * 0.5) + 1.6, 0)
		bb.MaxDistance = 95
		bb.Parent = root
		local title = Instance.new("TextLabel")
		title.Size = UDim2.fromScale(1, 0.55)
		title.BackgroundTransparency = 1
		title.Text = spec.displayName
		title.Font = Enum.Font.GothamBold
		title.TextSize = 12
		title.TextColor3 = Color3.fromRGB(255, 224, 240)
		title.TextStrokeTransparency = 0.25
		title.Parent = bb
		local barBg = Instance.new("Frame")
		barBg.Position = UDim2.fromScale(0.08, 0.62)
		barBg.Size = UDim2.fromScale(0.84, 0.26)
		barBg.BackgroundColor3 = Color3.fromRGB(34, 20, 40)
		barBg.BorderSizePixel = 0
		barBg.Parent = bb
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.Size = UDim2.fromScale(1, 1)
		fill.BackgroundColor3 = spec.vfxColor
		fill.BorderSizePixel = 0
		fill.Parent = barBg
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
	}
	table.insert(activeEnemies, entry)
	return entry
end

local function damagePlayer(player, amount, knockDir, heavy)
	if not player or not player.Character then
		return
	end
	if (playerIFrames[player] or 0) > os.clock() then
		local root = player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			CombatVFXEvent:FireAllClients("PerfectDodge", root.Position, Color3.fromRGB(122, 246, 242), 1.0)
		end
		return
	end
	local hum = player.Character:FindFirstChildOfClass("Humanoid")
	local root = player.Character:FindFirstChild("HumanoidRootPart")
	if not hum or not root or hum.Health <= 0 then
		return
	end
	hum:TakeDamage(amount)
	-- Dispara animacao real de reacao a impacto no jogador (leve ou pesada)
	local prevNonce = tonumber(player.Character:GetAttribute("HitReactNonce")) or 0
	player.Character:SetAttribute("HitReactHeavy", heavy == true)
	player.Character:SetAttribute("HitReactNonce", prevNonce + 1)
	CombatVFXEvent:FireAllClients("DamageNumber", root.Position + Vector3.new(0, 3.6, 0), Color3.fromRGB(255, 86, 108), amount, false)
	if heavy and knockDir then
		root.AssemblyLinearVelocity = knockDir * 34 + Vector3.new(0, 22, 0)
	end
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
-- AUTORIDADE DE COMBATE DO JOGADOR (COMBO 4 GOLPES, ESPECIAL, DASH E LOCK-ON)
-- =========================================================================
CombatAction.OnServerEvent:Connect(function(player, actionType, payload)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		return
	end
	local now = os.clock()
	local cd = playerCooldowns[player]
	if not cd then
		cd = { attack = 0, special = 0, dash = 0, combo = 0, lastHit = 0 }
		playerCooldowns[player] = cd
	end

	local dmgLvl = tonumber(player:GetAttribute("Upgrade_Damage")) or 0
	local dashLvl = tonumber(player:GetAttribute("Upgrade_Dash")) or 0
	local baseDmg = CombatConfig.PLAYER.BaseDamage + dmgLvl * CombatConfig.UPGRADES.Damage.bonusPerLevel

	-- Direcao de mira autorizada (aceita vetor unitario horizontal do foco/lock-on ou LookVector do root)
	local aimLook = root.CFrame.LookVector
	if typeof(payload) == "Vector3" and payload.Magnitude > 0.05 then
		local flat = Vector3.new(payload.X, 0, payload.Z)
		if flat.Magnitude > 0.05 then
			aimLook = flat.Unit
		end
	end

	if actionType == "Dash" then
		local dashCD = math.max(0.65, CombatConfig.PLAYER.DashCooldown - dashLvl * CombatConfig.UPGRADES.Dash.bonusPerLevel)
		if now < cd.dash then
			return
		end
		cd.dash = now + dashCD
		playerIFrames[player] = now + CombatConfig.PLAYER.DashIFrameDuration
		CombatVFXEvent:FireAllClients("PlayerDash", root.Position, Color3.fromRGB(255, 206, 236), 1.0, aimLook)
		return
	end

	local isSpecial = (actionType == "Special")
	if isSpecial then
		if now < cd.special then
			return
		end
		cd.special = now + CombatConfig.PLAYER.SpecialCooldown
		CombatVFXEvent:FireAllClients("PlayerSpecial", root.Position, Color3.fromRGB(255, 138, 214), 1.5, aimLook)
	elseif actionType == "Attack" then
		if now < cd.attack then
			return
		end
		cd.attack = now + CombatConfig.PLAYER.ComboCooldown
		if now - cd.lastHit > 1.35 then
			cd.combo = 1
		else
			cd.combo = (cd.combo % 4) + 1
		end
		cd.lastHit = now
		player:SetAttribute("ComboStep", cd.combo)
		CombatVFXEvent:FireAllClients("PlayerSlash", root.Position, Color3.fromRGB(255, 214, 148), cd.combo, aimLook)
	else
		return
	end

	local range = if isSpecial then CombatConfig.PLAYER.SpecialRange else CombatConfig.PLAYER.AttackRange
	local mult = if isSpecial then CombatConfig.PLAYER.SpecialDamageMultiplier else (CombatConfig.PLAYER.ComboMultipliers[cd.combo] or 1.0)

	for _, e in ipairs(activeEnemies) do
		if not e.alive then
			continue
		end
		local toEnemy = e.root.Position - root.Position
		local flatDist = Vector3.new(toEnemy.X, 0, toEnemy.Z).Magnitude
		local vertDist = math.abs(toEnemy.Y)
		if flatDist <= range + e.root.Size.X * 0.55 and vertDist <= 16 then
			local dot = if flatDist > 0.5 then Vector3.new(toEnemy.X, 0, toEnemy.Z).Unit:Dot(Vector3.new(aimLook.X, 0, aimLook.Z).Unit) else 1
			if isSpecial or dot > -0.2 or flatDist < 8 then
				local isCrit = math.random() < CombatConfig.PLAYER.CritChance or (cd.combo == 4)
				local dmg = math.floor(baseDmg * mult * (if isCrit then CombatConfig.PLAYER.CritMultiplier else 1) + 0.5)
				e.health = math.max(0, e.health - dmg)
				e.lastAttacker = player
				e.humanoid.Health = e.health
				e.model:SetAttribute("Health", e.health)

				-- Dispara animacao de reacao ao impacto no inimigo (leve ou pesada conforme intensidade!)
				local heavyHit = isCrit or isSpecial or (cd.combo == 4)
				local prevHitN = tonumber(e.model:GetAttribute("HitReactNonce")) or 0
				e.model:SetAttribute("HitReactHeavy", heavyHit)
				e.model:SetAttribute("HitReactNonce", prevHitN + 1)
				if heavyHit and e.spec.tier <= 3 and e.state ~= "Strike" then
					e.state = "Recover"
					e.stateTimer = 0.34
					e.model:SetAttribute("ActionState", "Recover")
				end

				local bb = e.root:FindFirstChildOfClass("BillboardGui")
				if bb then
					local fill = bb:FindFirstChild("Fill", true)
					if fill then
						fill.Size = UDim2.fromScale(math.clamp(e.health / e.spec.maxHealth, 0, 1), 1)
					end
				end

				CombatVFXEvent:FireAllClients("HitImpact", e.root.Position, e.spec.vfxColor, dmg, isCrit)
				CombatVFXEvent:FireAllClients("DamageNumber", e.root.Position + Vector3.new(0, e.root.Size.Y * 0.52, 0),
					if isCrit then Color3.fromRGB(255, 224, 102) else Color3.fromRGB(255, 255, 255), dmg, isCrit)

				-- Transicao para Fase 2 do Boss Final abaixo de 50% HP
				if e.spec.tier == 5 and e.phase == 1 and e.health > 0 and e.health <= e.spec.maxHealth * 0.5 then
					e.phase = 2
					e.model:SetAttribute("BossPhase", 2)
					e.targetAirHeight = 14
					CombatVFXEvent:FireAllClients("BossPhase2", e.root.Position, Color3.fromRGB(255, 92, 206), 2.3)
				end

				-- Empurrao tatico + pequeno salto de impacto no 4o golpe ou Especial em inimigos comuns
				if (isSpecial or cd.combo == 4) and e.spec.tier <= 3 and flatDist > 0.1 then
					local push = Vector3.new(toEnemy.X, 0, toEnemy.Z).Unit * 6.0
					e.pos = Vector3.new(e.pos.X + push.X, e.pos.Y, e.pos.Z + push.Z)
					e.airVelY = math.max(e.airVelY, 16)
				end

				if e.health <= 0 then
					e.alive = false
					e.respawnAt = now + e.spec.respawnTime
					e.model:SetAttribute("ActionState", "Defeated")
					if bb then
						bb.Enabled = false
					end
					CombatVFXEvent:FireAllClients("EnemyDefeat", e.root.Position, e.spec.vfxColor, e.spec.tier)
					creditKill(player, e.spec)
					-- Mantem o modelo visivel por 1.35s para executar a animacao completa de derrota/queda!
					local deadEntry = e
					task.delay(1.35, function()
						if not deadEntry.alive and deadEntry.model and deadEntry.model.Parent then
							deadEntry.model:SetAttribute("ActionState", "Hidden")
							setModelVisible(deadEntry.model, false)
						end
					end)
				end
			end
		end
	end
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

local function stepEnemy(e, dt, now, clock)
	if not e.alive then
		if now >= e.respawnAt then
			e.alive = true
			e.health = e.spec.maxHealth
			e.humanoid.Health = e.health
			e.phase = 1
			e.airHeight = 0
			e.airVelY = 0
			e.targetAirHeight = 0
			e.pos = e.homePos
			e.lastPos = e.homePos
			e.state = "Patrol"
			e.model:SetAttribute("Health", e.health)
			e.model:SetAttribute("BossPhase", 1)
			e.model:SetAttribute("ActionState", "Idle")
			setModelVisible(e.model, true)
			local bb = e.root:FindFirstChildOfClass("BillboardGui")
			if bb then
				bb.Enabled = true
				local fill = bb:FindFirstChild("Fill", true)
				if fill then fill.Size = UDim2.fromScale(1, 1) end
			end
		end
		return
	end

	local spec = e.spec
	local distFromHome = (Vector3.new(e.pos.X, 0, e.pos.Z) - Vector3.new(e.homePos.X, 0, e.homePos.Z)).Magnitude
	local targetPlayer, targetRoot, targetDist = findNearestPlayer(e.pos, spec.aggroRange)

	-- Atualiza angulo vertical de cabeca (reconhece altura/salto do jogador!)
	if targetRoot then
		local dy = targetRoot.Position.Y - e.root.Position.Y
		e.lookPitch = math.clamp(math.atan2(dy, math.max(5, targetDist)), -0.45, 0.55)
	else
		e.lookPitch *= math.clamp(1 - dt * 5, 0, 1)
	end

	-- Respeito estrito ao territorio (leash): nunca invade spawn nem outras zonas!
	if distFromHome > spec.leashRange or (targetRoot and (Vector3.new(targetRoot.Position.X, 0, targetRoot.Position.Z) - Vector3.new(e.homePos.X, 0, e.homePos.Z)).Magnitude > spec.leashRange + 14) then
		targetPlayer = nil
		targetRoot = nil
		e.state = "Return"
		e.targetAirHeight = 0
	end

	e.moveSpeedNorm = 0

	if e.state == "Windup" then
		e.stateTimer -= dt
		if targetRoot then
			local toT = targetRoot.Position - e.pos
			if Vector3.new(toT.X, 0, toT.Z).Magnitude > 0.5 then
				e.targetYaw = math.atan2(-toT.X, -toT.Z)
			end
		end
		if e.stateTimer <= 0 then
			e.state = "Strike"
			e.stateTimer = 0.36
			e.model:SetAttribute("ActionState", "Strike")
			e.model:SetAttribute("AttackPattern", e.attackPattern)

			local hitRadius = spec.attackRange + (if e.attackPattern == 2 then 5.5 else 2.2)
			local isHeavy = (spec.tier >= 4 or e.attackPattern == 2)
			local vfxName = if spec.tier == 5 and e.phase == 2 then "BossAirStrike"
				elseif spec.tier == 5 then "BossTriBladeSlash"
				elseif spec.tier == 4 and e.attackPattern == 2 then "MiniBossTailWhip"
				elseif spec.tier == 4 then "MiniBossDualScythe"
				elseif spec.tier == 3 then "EnemyStrongSlash"
				else "EnemyWeakSlash"
			CombatVFXEvent:FireAllClients(vfxName, e.root.Position, spec.vfxColor, spec.tier, e.root.CFrame.LookVector)

			if targetPlayer and targetRoot then
				local dNow = (Vector3.new(targetRoot.Position.X, 0, targetRoot.Position.Z) - Vector3.new(e.pos.X, 0, e.pos.Z)).Magnitude
				local dyNow = math.abs(targetRoot.Position.Y - e.root.Position.Y)
				if dNow <= hitRadius and dyNow <= 13 then
					local dir = targetRoot.Position - e.root.Position
					local flatDir = if dir.Magnitude > 0.1 then Vector3.new(dir.X, 0, dir.Z).Unit else Vector3.new(0, 0, 1)
					damagePlayer(targetPlayer, spec.damage * (if e.phase == 2 then 1.2 else 1.0), flatDir, isHeavy)
				end
			end
			if spec.tier == 5 and e.phase == 2 and e.attackPattern == 3 then
				e.targetAirHeight = 0
			end
		end

	elseif e.state == "Strike" then
		e.stateTimer -= dt
		if e.stateTimer <= 0 then
			e.state = "Recover"
			e.stateTimer = if spec.tier >= 4 then 0.56 else 0.38
			e.model:SetAttribute("ActionState", "Recover")
		end

	elseif e.state == "Recover" then
		e.stateTimer -= dt
		if e.stateTimer <= 0 then
			e.state = "Chase"
			e.model:SetAttribute("ActionState", "Chase")
		end

	elseif e.state == "Dash" then
		e.stateTimer -= dt
		moveWithObstacleAvoidance(e, e.avoidDir, spec.chaseSpeed * 2.35, dt)
		e.model:SetAttribute("ActionState", "Dash")
		if e.stateTimer <= 0 then
			e.state = "Chase"
			e.model:SetAttribute("ActionState", "Chase")
		end

	elseif e.state == "Return" then
		local toHome = e.homePos - e.pos
		local dist = Vector3.new(toHome.X, 0, toHome.Z).Magnitude
		if dist < 4.5 then
			e.state = "Patrol"
			e.stateTimer = 2.0
			e.health = math.min(spec.maxHealth, e.health + spec.maxHealth * 0.18)
			e.humanoid.Health = e.health
			e.model:SetAttribute("Health", e.health)
			e.model:SetAttribute("ActionState", "Idle")
		else
			local dir = Vector3.new(toHome.X, 0, toHome.Z).Unit
			moveWithObstacleAvoidance(e, dir, spec.walkSpeed * 1.28, dt)
			e.model:SetAttribute("ActionState", "Return")
		end

	elseif targetRoot then
		local toT = targetRoot.Position - e.pos
		local flatDir = if targetDist > 0.1 then Vector3.new(toT.X, 0, toT.Z).Unit else Vector3.new(0, 0, 1)
		local playerElevated = (targetRoot.Position.Y - e.root.Position.Y) > 5.0

		-- Boss Final Fase 2 alterna elevacao aerea com asas abertas e mergulhos taticos
		if spec.tier == 5 and e.phase == 2 then
			e.targetAirHeight = if (math.floor((clock + e.seedIdx) * 0.25) % 2 == 0 or playerElevated) then 14 else 2
		end

		-- Dash de deslocamento ou reposicionamento tatico (nao teletransporte!)
		if now >= e.nextDashAt and targetDist > spec.attackRange * 0.95 and targetDist < spec.aggroRange * 0.88 then
			e.nextDashAt = now + spec.dashCooldown + (e.seedIdx % 3) * 0.45
			local isFlank = (spec.tier >= 3 and ((math.floor(clock) + e.seedIdx) % 3 == 0))
			local dashDir = if isFlank then (Vector3.new(-flatDir.Z, 0, flatDir.X) * e.strafeSign * 0.8 + flatDir * 0.5).Unit else flatDir
			e.avoidDir = dashDir
			e.state = "Dash"
			e.stateTimer = if spec.tier == 2 then 0.26 elseif spec.tier == 3 then 0.34 else 0.42
			if spec.jumpEnabled and (playerElevated or (e.seedIdx % 2 == 0)) and e.airHeight <= 0.1 then
				e.airVelY = 28
			end
			e.model:SetAttribute("ActionState", "Dash")
			CombatVFXEvent:FireAllClients("EnemyDash", e.root.Position, spec.vfxColor, spec.tier, dashDir)

		elseif targetDist <= spec.attackRange and now >= e.nextAttackAt then
			e.attackPattern = (e.attackPattern % 3) + 1
			e.state = "Windup"
			e.stateTimer = spec.attackWindup
			e.nextAttackAt = now + spec.attackCooldown + spec.attackWindup
			e.targetYaw = math.atan2(-flatDir.X, -flatDir.Z)
			e.model:SetAttribute("ActionState", "Windup")
			e.model:SetAttribute("AttackPattern", e.attackPattern)
			CombatVFXEvent:FireAllClients("EnemyTelegraph", Vector3.new(e.pos.X, groundYAt(e.pos.X, e.pos.Z) + 0.35, e.pos.Z), spec.vfxColor, spec.attackRange)

		elseif targetDist <= spec.attackRange * 0.72 and now < e.nextAttackAt and spec.tier >= 3 then
			-- Reposiciona flanqueando enquanto aguarda cooldown de ataque (evita ficar colado/parado!)
			local flankDir = Vector3.new(-flatDir.Z, 0, flatDir.X) * e.strafeSign
			moveWithObstacleAvoidance(e, flankDir, spec.walkSpeed * 0.85, dt)
			e.targetYaw = math.atan2(-flatDir.X, -flatDir.Z)
			e.model:SetAttribute("ActionState", "Flank")

		elseif targetDist > spec.attackRange * 0.78 then
			moveWithObstacleAvoidance(e, flatDir, spec.chaseSpeed, dt)
			e.model:SetAttribute("ActionState", "Chase")
		else
			e.targetYaw = math.atan2(-flatDir.X, -flatDir.Z)
			e.model:SetAttribute("ActionState", "Observe")
		end

	else
		-- Ciclo organico de Patrulha + Observacao dentro do proprio territorio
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
			local patrolR = if spec.tier >= 4 then 13 else 17
			local goal = e.homePos + Vector3.new(math.cos(e.patrolAngle) * patrolR, 0, math.sin(e.patrolAngle) * patrolR)
			local toG = goal - e.pos
			local distG = Vector3.new(toG.X, 0, toG.Z).Magnitude
			if distG > 2.2 and e.stateTimer > 0 then
				local d = Vector3.new(toG.X, 0, toG.Z).Unit
				moveWithObstacleAvoidance(e, d, spec.walkSpeed * 0.55, dt)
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
				bestState = if e.phase == 2 then "FinalBossPhase2" else "FinalBoss"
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
			player:SetAttribute("ActiveBossName", nearestBoss.spec.displayName)
			player:SetAttribute("ActiveBossHealth", nearestBoss.health)
			player:SetAttribute("ActiveBossMaxHealth", nearestBoss.spec.maxHealth)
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

	for _, zA in ipairs(CombatConfig.ZONES.ZoneA) do
		for i = 1, zA.count do
			local ang = (i / zA.count) * math.pi * 2
			createEnemyModel("EnemyWeak_N2", zA.center + Vector3.new(math.cos(ang) * 14, 0, math.sin(ang) * 14), zA.name, 0)
		end
	end
	for _, zB in ipairs(CombatConfig.ZONES.ZoneB) do
		for i = 1, zB.count do
			local ang = (i / zB.count) * math.pi * 2
			createEnemyModel("EnemyStrong_N3", zB.center + Vector3.new(math.cos(ang) * 18, 0, math.sin(ang) * 18), zB.name, 0)
		end
	end
	for idx, zC in ipairs(CombatConfig.ZONES.ZoneC) do
		createEnemyModel("MiniBoss_N4", zC.center, zC.name, idx)
	end
	for idx, zD in ipairs(CombatConfig.ZONES.ZoneD) do
		createEnemyModel("FinalBoss_N5", zD.center, zD.name, idx)
	end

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
			for _, e in ipairs(activeEnemies) do
				stepEnemy(e, tickDt, now, clock)
			end
		end
		if audioAcc >= 0.6 then
			audioAcc = 0
			updateDynamicAudioStates()
		end
	end)
end)
