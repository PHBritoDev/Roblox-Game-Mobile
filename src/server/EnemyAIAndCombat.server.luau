-- Sistema de Combate Autoritativo + IA de Inimigos por Tier (No 2, No 3, Mini Boss No 4, Boss Final No 5).
-- Gerencia territorios separados (Zonas A, B, C e 3 Arenas da Zona D), combate aereo do Boss Final,
-- cauda funcional do Mini Boss, asas funcionais do Boss Final, dano/criticos e estado musical dinamico.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CombatConfig = require(ReplicatedStorage:WaitForChild("CombatConfig"))
local StudioAssets = require(ReplicatedStorage:WaitForChild("SakuraMeshes"):WaitForChild("StudioAssets"))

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

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include

local function groundYAt(x, z)
	rayParams.FilterDescendantsInstances = { Workspace.Terrain }
	local hit = Workspace:Raycast(Vector3.new(x, 120, z), Vector3.new(0, -220, 0), rayParams)
	return if hit then hit.Position.Y else 0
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

local function createEnemyModel(specKey, homePos, zoneName, arenaIdx)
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
	model:SetAttribute("MaxHealth", spec.maxHealth)
	model:SetAttribute("Health", spec.maxHealth)

	local gy = groundYAt(homePos.X, homePos.Z)
	local spawnCF = CFrame.new(homePos.X, gy + 4.5, homePos.Z)

	-- Root fisico invisivel para movimentacao e colisao limpas
	local rootSize = if spec.tier == 5 then Vector3.new(6.5, 13, 5.5)
		elseif spec.tier == 4 then Vector3.new(5.5, 9.5, 4.5)
		elseif spec.tier == 3 then Vector3.new(4.2, 7.2, 3.4)
		else Vector3.new(3.0, 5.2, 2.4)

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = rootSize
	root.CFrame = spawnCF
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.Transparency = 1
	root.Parent = model
	model.PrimaryPart = root

	-- Malha 3D real texturizada do inimigo
	local bodyTmpl = StudioAssets.createTemplate(spec.assetKey)
	local bodyMesh
	if bodyTmpl and bodyTmpl.template then
		bodyMesh = bodyTmpl.template:Clone()
		bodyMesh.Size = bodyTmpl.size
	else
		bodyMesh = Instance.new("Part")
		bodyMesh.Size = rootSize
		bodyMesh.Color = spec.vfxColor
	end
	bodyMesh.Name = "EnemyBody3D"
	bodyMesh.Anchored = true
	bodyMesh.CanCollide = false
	bodyMesh.CanTouch = false
	bodyMesh.CanQuery = true
	bodyMesh.CastShadow = true
	bodyMesh.CFrame = root.CFrame * CFrame.Angles(0, math.pi, 0)
	bodyMesh.Parent = model

	-- Arma 3D separada (ou par de foices para Mini Boss No 4!)
	local weaponTmpl = StudioAssets.createTemplate(spec.weaponKey)
	local weapons = {}
	local sides = if spec.dualWeapon then { 1, -1 } else { 1 }
	for _, side in ipairs(sides) do
		local wMesh
		if weaponTmpl and weaponTmpl.template then
			wMesh = weaponTmpl.template:Clone()
			wMesh.Size = weaponTmpl.size * spec.weaponScale
		else
			wMesh = Instance.new("Part")
			wMesh.Size = Vector3.new(0.8, 6 * spec.weaponScale, 0.8)
			wMesh.Color = spec.vfxColor
		end
		wMesh.Name = if side == 1 then "WeaponRight3D" else "WeaponLeft3D"
		wMesh.Anchored = true
		wMesh.CanCollide = false
		wMesh.CanTouch = false
		wMesh.CanQuery = false
		wMesh.CastShadow = false
		wMesh.Parent = model
		table.insert(weapons, { mesh = wMesh, side = side })
	end

	-- Barra de vida discreta acima de inimigos comuns (Mini Boss e Boss Final usam Boss Bar no topo da UI)
	if spec.tier <= 3 then
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(150, 34)
		bb.StudsOffset = Vector3.new(0, rootSize.Y * 0.68, 0)
		bb.MaxDistance = 90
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

	local entry = {
		model = model,
		root = root,
		bodyMesh = bodyMesh,
		weapons = weapons,
		specKey = specKey,
		spec = spec,
		homePos = Vector3.new(homePos.X, gy, homePos.Z),
		pos = Vector3.new(homePos.X, gy, homePos.Z),
		yaw = math.random() * math.pi * 2,
		airHeight = 0,
		targetAirHeight = 0,
		health = spec.maxHealth,
		alive = true,
		respawnAt = 0,
		state = "Idle",
		stateTimer = 0,
		nextAttackAt = 0,
		nextDashAt = 0,
		phase = 1,
		attackPattern = 0,
		swingAlpha = 0,
		patrolAngle = math.random() * math.pi * 2,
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
		-- Esquiva perfeita durante i-frames do dash!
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
	CombatVFXEvent:FireAllClients("DamageNumber", root.Position + Vector3.new(0, 3.5, 0), Color3.fromRGB(255, 86, 108), amount, false)
	if heavy and knockDir then
		root.AssemblyLinearVelocity = knockDir * 36 + Vector3.new(0, 22, 0)
	end
end

local function updateEnemyVisualPose(e, dt, clock)
	if not e.alive then
		return
	end
	local gy = groundYAt(e.pos.X, e.pos.Z)
	e.airHeight += (e.targetAirHeight - e.airHeight) * math.clamp(dt * 6, 0, 1)
	local halfH = e.bodyMesh.Size.Y * 0.5
	local bob = if e.airHeight > 1.5 then math.sin(clock * 3.8) * 1.1 elseif e.state == "Chase" then math.abs(math.sin(clock * 8.5)) * 0.45 else math.sin(clock * 2.2 + e.patrolAngle) * 0.12
	local baseCF = CFrame.new(e.pos.X, gy + halfH + e.airHeight + bob, e.pos.Z) * CFrame.Angles(0, e.yaw, 0)
	e.root.CFrame = baseCF
	local tilt = if e.state == "Windup" then math.rad(-14) elseif e.state == "Strike" then math.rad(18) else 0
	e.bodyMesh.CFrame = baseCF * CFrame.Angles(tilt, math.pi, 0)

	-- Atualiza pose das armas separadas com balanco de antecipacao -> golpe -> recuperacao
	e.swingAlpha = math.max(0, e.swingAlpha - dt * 3.2)
	local swingRot = if e.state == "Windup" then math.rad(-58) elseif e.swingAlpha > 0 then math.rad(72 * math.sin(e.swingAlpha * math.pi)) else math.sin(clock * 3) * 0.08
	local handX = e.bodyMesh.Size.X * 0.56
	local handY = e.bodyMesh.Size.Y * 0.06
	for _, w in ipairs(e.weapons) do
		local wCF = baseCF
			* CFrame.new(w.side * handX, handY, -1.6)
			* CFrame.Angles(math.rad(22) + swingRot, w.side * math.rad(18), w.side * math.rad(-16))
		w.mesh.CFrame = wCF
	end
end

-- =========================================================================
-- AUTORIDADE DE COMBATE DO JOGADOR (COMBO 4 GOLPES, ESPECIAL E DASH)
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

	if actionType == "Dash" then
		local dashCD = math.max(0.65, CombatConfig.PLAYER.DashCooldown - dashLvl * CombatConfig.UPGRADES.Dash.bonusPerLevel)
		if now < cd.dash then
			return
		end
		cd.dash = now + dashCD
		playerIFrames[player] = now + CombatConfig.PLAYER.DashIFrameDuration
		CombatVFXEvent:FireAllClients("PlayerDash", root.Position, Color3.fromRGB(255, 206, 236), 1.0, root.CFrame.LookVector)
		return
	end

	local isSpecial = (actionType == "Special")
	if isSpecial then
		if now < cd.special then
			return
		end
		cd.special = now + CombatConfig.PLAYER.SpecialCooldown
		CombatVFXEvent:FireAllClients("PlayerSpecial", root.Position, Color3.fromRGB(255, 138, 214), 1.4, root.CFrame.LookVector)
	elseif actionType == "Attack" then
		if now < cd.attack then
			return
		end
		cd.attack = now + CombatConfig.PLAYER.ComboCooldown
		if now - cd.lastHit > 1.25 then
			cd.combo = 1
		else
			cd.combo = (cd.combo % 4) + 1
		end
		cd.lastHit = now
		player:SetAttribute("ComboStep", cd.combo)
		CombatVFXEvent:FireAllClients("PlayerSlash", root.Position, Color3.fromRGB(255, 206, 146), cd.combo, root.CFrame.LookVector)
	else
		return
	end

	local range = if isSpecial then CombatConfig.PLAYER.SpecialRange else CombatConfig.PLAYER.AttackRange
	local mult = if isSpecial then CombatConfig.PLAYER.SpecialDamageMultiplier else (CombatConfig.PLAYER.ComboMultipliers[cd.combo] or 1.0)
	local look = root.CFrame.LookVector

	for _, e in ipairs(activeEnemies) do
		if not e.alive then
			continue
		end
		local toEnemy = e.root.Position - root.Position
		local flatDist = Vector3.new(toEnemy.X, 0, toEnemy.Z).Magnitude
		local vertDist = math.abs(toEnemy.Y)
		-- Permite acertar Boss Final em combate aereo quando o jogador usa salto duplo + dash!
		if flatDist <= range + e.root.Size.X * 0.5 and vertDist <= 14 then
			local dot = if flatDist > 0.5 then Vector3.new(toEnemy.X, 0, toEnemy.Z).Unit:Dot(Vector3.new(look.X, 0, look.Z).Unit) else 1
			if isSpecial or dot > -0.15 or flatDist < 7 then
				local isCrit = math.random() < CombatConfig.PLAYER.CritChance or (cd.combo == 4)
				local dmg = math.floor(baseDmg * mult * (if isCrit then CombatConfig.PLAYER.CritMultiplier else 1) + 0.5)
				e.health = math.max(0, e.health - dmg)
				e.lastAttacker = player
				e.model:SetAttribute("Health", e.health)

				-- Atualiza barra de vida de inimigos comuns
				local bb = e.root:FindFirstChildOfClass("BillboardGui")
				if bb then
					local fill = bb:FindFirstChild("Fill", true)
					if fill then
						fill.Size = UDim2.fromScale(math.clamp(e.health / e.spec.maxHealth, 0, 1), 1)
					end
				end

				CombatVFXEvent:FireAllClients("HitImpact", e.root.Position, e.spec.vfxColor, dmg, isCrit)
				CombatVFXEvent:FireAllClients("DamageNumber", e.root.Position + Vector3.new(0, e.root.Size.Y * 0.55, 0),
					if isCrit then Color3.fromRGB(255, 224, 102) else Color3.fromRGB(255, 255, 255), dmg, isCrit)

				-- Transicao para Fase 2 do Boss Final abaixo de 50% HP!
				if e.spec.tier == 5 and e.phase == 1 and e.health > 0 and e.health <= e.spec.maxHealth * 0.5 then
					e.phase = 2
					e.model:SetAttribute("BossPhase", 2)
					e.targetAirHeight = 14
					CombatVFXEvent:FireAllClients("BossPhase2", e.root.Position, Color3.fromRGB(255, 92, 206), 2.2)
				end

				-- Knockback leve (4o golpe ou Especial)
				if (isSpecial or cd.combo == 4) and e.spec.tier <= 3 and flatDist > 0.1 then
					local push = Vector3.new(toEnemy.X, 0, toEnemy.Z).Unit * 6.5
					e.pos = Vector3.new(e.pos.X + push.X, e.pos.Y, e.pos.Z + push.Z)
				end

				if e.health <= 0 then
					e.alive = false
					e.respawnAt = now + e.spec.respawnTime
					e.model:SetAttribute("ActionState", "Defeated")
					e.bodyMesh.Transparency = 1
					for _, w in ipairs(e.weapons) do
						w.mesh.Transparency = 1
					end
					if bb then
						bb.Enabled = false
					end
					CombatVFXEvent:FireAllClients("EnemyDefeat", e.root.Position, e.spec.vfxColor, e.spec.tier)
					creditKill(player, e.spec)
				end
			end
		end
	end
end)

-- =========================================================================
-- LOOP DA IA DOS INIMIGOS (15 Hz LEVE E RESPONSIVO PARA MOBILE/SERVIDOR)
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

local function stepEnemy(e, dt, now, clock)
	if not e.alive then
		if now >= e.respawnAt then
			e.alive = true
			e.health = e.spec.maxHealth
			e.phase = 1
			e.airHeight = 0
			e.targetAirHeight = 0
			e.pos = e.homePos
			e.state = "Idle"
			e.model:SetAttribute("Health", e.health)
			e.model:SetAttribute("BossPhase", 1)
			e.model:SetAttribute("ActionState", "Idle")
			e.bodyMesh.Transparency = 0
			for _, w in ipairs(e.weapons) do
				w.mesh.Transparency = 0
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

	local spec = e.spec
	local distFromHome = (Vector3.new(e.pos.X, 0, e.pos.Z) - Vector3.new(e.homePos.X, 0, e.homePos.Z)).Magnitude
	local targetPlayer, targetRoot, targetDist = findNearestPlayer(e.pos, spec.aggroRange)

	-- Respeito estrito ao territorio (leash): nunca invade spawn nem outras zonas!
	if distFromHome > spec.leashRange or (targetRoot and (Vector3.new(targetRoot.Position.X, 0, targetRoot.Position.Z) - Vector3.new(e.homePos.X, 0, e.homePos.Z)).Magnitude > spec.leashRange + 14) then
		targetPlayer = nil
		targetRoot = nil
		e.state = "Return"
		e.targetAirHeight = 0
	end

	if e.state == "Windup" then
		e.stateTimer -= dt
		if e.stateTimer <= 0 then
			e.state = "Strike"
			e.stateTimer = 0.35
			e.swingAlpha = 1.0
			e.model:SetAttribute("ActionState", "Strike")

			-- Executa golpe conforme o padrao do Tier
			local hitRadius = spec.attackRange + (if e.attackPattern == 2 then 5 else 2)
			local isHeavy = (spec.tier >= 4 or e.attackPattern == 2)
			local atkColor = spec.vfxColor
			local vfxName = if spec.tier == 5 and e.phase == 2 then "BossAirStrike"
				elseif spec.tier == 5 then "BossTriBladeSlash"
				elseif spec.tier == 4 and e.attackPattern == 2 then "MiniBossTailWhip"
				elseif spec.tier == 4 then "MiniBossDualScythe"
				else "EnemySlash"
			CombatVFXEvent:FireAllClients(vfxName, e.root.Position, atkColor, spec.tier, e.root.CFrame.LookVector)

			if targetPlayer and targetRoot then
				local dNow = (Vector3.new(targetRoot.Position.X, 0, targetRoot.Position.Z) - Vector3.new(e.pos.X, 0, e.pos.Z)).Magnitude
				if dNow <= hitRadius then
					local dir = (targetRoot.Position - e.root.Position)
					local flatDir = if dir.Magnitude > 0.1 then Vector3.new(dir.X, 0, dir.Z).Unit else Vector3.new(0, 0, 1)
					damagePlayer(targetPlayer, spec.damage * (if e.phase == 2 then 1.2 else 1.0), flatDir, isHeavy)
				end
			end
			-- Pousa apos mergulho aereo da Fase 2 com janela de recuperacao justa
			if spec.tier == 5 and e.phase == 2 and e.attackPattern == 3 then
				e.targetAirHeight = 0
			end
		end
	elseif e.state == "Strike" then
		e.stateTimer -= dt
		if e.stateTimer <= 0 then
			e.state = "Recover"
			e.stateTimer = if spec.tier >= 4 then 0.55 else 0.35
			e.model:SetAttribute("ActionState", "Recover")
		end
	elseif e.state == "Recover" then
		e.stateTimer -= dt
		if e.stateTimer <= 0 then
			e.state = "Chase"
			e.model:SetAttribute("ActionState", "Chase")
		end
	elseif e.state == "Return" then
		local toHome = e.homePos - e.pos
		local dist = Vector3.new(toHome.X, 0, toHome.Z).Magnitude
		if dist < 4 then
			e.state = "Idle"
			e.health = math.min(spec.maxHealth, e.health + spec.maxHealth * 0.15)
			e.model:SetAttribute("Health", e.health)
		else
			local dir = Vector3.new(toHome.X, 0, toHome.Z).Unit
			e.pos += dir * spec.walkSpeed * 1.3 * dt
			e.yaw = math.atan2(-dir.X, -dir.Z)
		end
	elseif targetRoot then
		e.state = "Chase"
		e.model:SetAttribute("ActionState", "Chase")
		local toT = targetRoot.Position - e.pos
		local flatDir = if targetDist > 0.1 then Vector3.new(toT.X, 0, toT.Z).Unit else Vector3.new(0, 0, 1)
		e.yaw = math.atan2(-flatDir.X, -flatDir.Z)

		-- Boss Final Fase 2 alterna elevacao aerea com asas abertas!
		if spec.tier == 5 and e.phase == 2 then
			e.targetAirHeight = if (math.floor(clock * 0.25) % 2 == 0) then 14 else 2
		end

		-- Dash tatico diferenciado por Tier
		if now >= e.nextDashAt and targetDist > spec.attackRange * 0.9 and targetDist < spec.aggroRange * 0.85 then
			e.nextDashAt = now + spec.dashCooldown
			local dashDist = if spec.tier == 2 then 11 elseif spec.tier == 3 then 16 else 22
			local strafe = if spec.tier >= 3 and math.random() < 0.4 then Vector3.new(-flatDir.Z, 0, flatDir.X) * (if math.random() < 0.5 then 1 else -1) else flatDir
			local nextP = e.pos + strafe * dashDist
			if (Vector3.new(nextP.X, 0, nextP.Z) - Vector3.new(e.homePos.X, 0, e.homePos.Z)).Magnitude < spec.leashRange then
				e.pos = nextP
				if spec.jumpEnabled and math.random() < 0.5 then
					e.airHeight = math.max(e.airHeight, 6.5)
				end
				CombatVFXEvent:FireAllClients("EnemyDash", e.root.Position, spec.vfxColor, spec.tier, strafe)
			end
		elseif targetDist <= spec.attackRange and now >= e.nextAttackAt then
			e.attackPattern = (e.attackPattern % 3) + 1
			e.state = "Windup"
			e.stateTimer = spec.attackWindup
			e.nextAttackAt = now + spec.attackCooldown + spec.attackWindup
			e.model:SetAttribute("ActionState", "Windup")
			CombatVFXEvent:FireAllClients("EnemyTelegraph", Vector3.new(e.pos.X, groundYAt(e.pos.X, e.pos.Z) + 0.3, e.pos.Z), spec.vfxColor, spec.attackRange)
		elseif targetDist > spec.attackRange * 0.78 then
			e.pos += flatDir * spec.chaseSpeed * dt
		end
	else
		-- Patrulha serena dentro da propria clareira
		e.state = "Idle"
		e.targetAirHeight = 0
		e.model:SetAttribute("ActionState", "Idle")
		e.patrolAngle += dt * 0.35
		local patrolR = if spec.tier >= 4 then 12 else 16
		local goal = e.homePos + Vector3.new(math.cos(e.patrolAngle) * patrolR, 0, math.sin(e.patrolAngle) * patrolR)
		local toG = goal - e.pos
		if Vector3.new(toG.X, 0, toG.Z).Magnitude > 1.5 then
			local d = Vector3.new(toG.X, 0, toG.Z).Unit
			e.pos += d * (spec.walkSpeed * 0.45) * dt
			e.yaw = math.atan2(-d.X, -d.Z)
		end
	end

	updateEnemyVisualPose(e, dt, clock)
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
			if e.spec.tier == 5 and d < 110 then
				bestState = if e.phase == 2 then "FinalBossPhase2" else "FinalBoss"
				nearestBoss = e
				break
			elseif e.spec.tier == 4 and d < 88 then
				bestState = "MiniBoss"
				nearestBoss = e
			elseif d < 52 and bestState == "Exploration" then
				bestState = if e.state == "Chase" or e.state == "Windup" or e.state == "Strike" then "Combat" else "Alert"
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

	-- Zona A: Inimigos No 2 (3 grupos separados)
	for _, zA in ipairs(CombatConfig.ZONES.ZoneA) do
		for i = 1, zA.count do
			local ang = (i / zA.count) * math.pi * 2
			createEnemyModel("EnemyWeak_N2", zA.center + Vector3.new(math.cos(ang) * 14, 0, math.sin(ang) * 14), zA.name, 0)
		end
	end
	-- Zona B: Inimigos No 3 (3 territorios profundos)
	for _, zB in ipairs(CombatConfig.ZONES.ZoneB) do
		for i = 1, zB.count do
			local ang = (i / zB.count) * math.pi * 2
			createEnemyModel("EnemyStrong_N3", zB.center + Vector3.new(math.cos(ang) * 18, 0, math.sin(ang) * 18), zB.name, 0)
		end
	end
	-- Zona C: Mini Boss No 4 (2 arenas proprias)
	for idx, zC in ipairs(CombatConfig.ZONES.ZoneC) do
		createEnemyModel("MiniBoss_N4", zC.center, zC.name, idx)
	end
	-- Zona D: Boss Final No 5 (3 arenas exclusivas e distantes)
	for idx, zD in ipairs(CombatConfig.ZONES.ZoneD) do
		createEnemyModel("FinalBoss_N5", zD.center, zD.name, idx)
	end

	ReplicatedStorage:SetAttribute("ActiveRPGEnemyCount", #activeEnemies)
	print("[Dreamcore RPG] Spawnei", #activeEnemies, "inimigos/bosses em Zonas A, B, C e 3 Arenas Zona D.")

	local acc = 0
	local audioAcc = 0
	local clock = 0
	RunService.Heartbeat:Connect(function(dt)
		local stepDt = math.min(dt, 0.08)
		acc += stepDt
		audioAcc += stepDt
		if acc >= 0.066 then -- ~15 Hz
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
