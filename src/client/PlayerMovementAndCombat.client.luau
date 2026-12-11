-- Movimentacao fluida (Corrida, Salto Duplo, Dash), combos com avanco direcional (§15.11),
-- camera RPG de terceira pessoa com foco opcional/recuperavel (Lock-On, §15.6) e HUD PC+Mobile limpa.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local CombatConfig = require(ReplicatedStorage:WaitForChild("CombatConfig"))
local remotes = ReplicatedStorage:WaitForChild("RPGRemotes", 20)
local CombatAction = remotes:WaitForChild("CombatAction")
local QuestAction = remotes:WaitForChild("QuestAction")
local UpgradeAction = remotes:WaitForChild("UpgradeAction")
local CombatVFXEvent = remotes:WaitForChild("CombatVFXEvent")
local ABILITY = CombatConfig.PLAYER_ABILITY
local CombatClips = require(ReplicatedStorage:WaitForChild("CombatClips"))
local VFXKit = require(ReplicatedStorage:WaitForChild("VFXKit"))
local Evolutions = require(ReplicatedStorage:WaitForChild("Evolutions"))
local EnemyMoves = require(ReplicatedStorage:WaitForChild("EnemyMoves"))

-- Evolucoes: o visual do proprio jogador toca o golpe localmente (sem esperar a rede), com o mesmo
-- mapeamento do servidor (moves[combo], especial = moves[5], mergulho/investida/aereo)
local function playLocalEvoMove(kind, comboIdx)
	local char = localPlayer.Character
	local ev = Evolutions.LIST[localPlayer:GetAttribute("Evo") or 0]
	if not char or not ev or not char:GetAttribute("Skin") then
		return
	end
	local mvName = if kind == "Special" then ev.moves[5]
		elseif kind == "FlyAttack" and ev.flyMoves then ev.flyMoves[(((comboIdx or 1) - 1) % #ev.flyMoves) + 1]
		elseif kind == "Plunge" then ev.plunge
		elseif kind == "DashSlash" then ev.dash
		elseif kind == "AirSlash" then ev.air
		else ev.moves[comboIdx or 1]
	if mvName and EnemyMoves.Moves[mvName] then
		char:SetAttribute("LAct", mvName)
		char:SetAttribute("LActS", (ev.tempo or 1) * (localPlayer:GetAttribute("AttackSpeedMult") or 1)
			* (if (tonumber(localPlayer:GetAttribute("AxeEmpowerUntil")) or 0) > Workspace:GetServerTimeNow() then 1.3 else 1))
		char:SetAttribute("LActT", Workspace:GetServerTimeNow())
	end
end
local COMBO_LEN = 5
local queuedAttackAt = 0
local animStepOverride = nil
local lastGroundY = nil

-- CORRECAO do "andar de lado": Shift era ao mesmo tempo Correr e o atalho padrao do Shift-Lock do Roblox.
-- Ao correr, o Shift-Lock travava o corpo na direcao da camera/mouse e o personagem andava de lado.
-- O servidor desativa DevEnableMouseLock; aqui garantimos o mouse livre.
pcall(function()
	if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
end)

local isSprinting = false
local canDoubleJump = false
local jumpCount = 0
local lastDashAt = 0
local lastAttackAt = 0
-- ritmo de ataque do jogador (-30%): os clipes tocam mais devagar e o cooldown/impacto acompanham (CombatConfig)
-- Tung Tung classico 15% mais lento (o servidor aplica o mesmo fator em AttackSpeedMult)
local function classicK()
	if (localPlayer:GetAttribute("Evo") or 0) == 0 then
		return 0.85
	end
	-- Fortalecimento Demoniaco (TT5): +30% de velocidade de ataque enquanto durar (o servidor aplica o mesmo fator)
	if (tonumber(localPlayer:GetAttribute("AxeEmpowerUntil")) or 0) > Workspace:GetServerTimeNow() then
		return 1.3
	end
	return 1
end
local function ATK_SPEED()
	return (CombatConfig.PLAYER.AttackSpeed or 1) * classicK()
end
local InkDash = require(ReplicatedStorage:WaitForChild("InkDash"))
local plungeReadyAt = 0 -- mergulho aereo: recarga de 3 s
local lastSpecialAt = 0
local swingAnimTimer = 0
local swingAnimDuration = 0.28
local swingComboIdx = 0
local swingIsSpecial = false
local swingRecoverTimer = 0
local dashActiveUntil = 0
local lockedEnemyModel = nil
local lockMarkerGui = nil
local cameraShakeAmp = 0
local wavesUntil = 0
local wavesReadyAt = 0
local flourishUntil = 0
local lastFinisherNonce = 0
local lastManualCameraInput = 0
local grabHoldUntil = 0
local grabEnemyModel = nil
local thrownUntil = 0

local function getDashCooldown()
	local lvl = tonumber(localPlayer:GetAttribute("Upgrade_Dash")) or 0
	return math.max(CombatConfig.PLAYER.DashCooldownFloor, CombatConfig.PLAYER.DashCooldown - lvl * CombatConfig.UPGRADES.Dash.bonusPerLevel)
end

-- 09/12: habilidades das evolucoes travam o personagem pelo servidor (AbilityLock = horario do servidor)
local function abilityLocked()
	local ch = localPlayer.Character
	local t = ch and tonumber(ch:GetAttribute("AbilityLock"))
	return t ~= nil and Workspace:GetServerTimeNow() < t
end
local lockRef = Instance.new("ObjectValue")
lockRef.Name = "LockTargetRef"
lockRef.Parent = localPlayer

local function getBaseSpeed()
	local lvl = tonumber(localPlayer:GetAttribute("Upgrade_Speed")) or 0
	local bonus = lvl * CombatConfig.UPGRADES.Speed.bonusPerLevel
	return CombatConfig.PLAYER.WalkSpeed + bonus, CombatConfig.PLAYER.RunSpeed + bonus
end

local function isEnemyAlive(model)
	if not model or not model.Parent then
		return false
	end
	local hp = tonumber(model:GetAttribute("Health")) or 0
	return hp > 0 and model:FindFirstChild("HumanoidRootPart") ~= nil
end

local function updateLockMarker(targetModel)
	if lockMarkerGui then
		lockMarkerGui:Destroy()
		lockMarkerGui = nil
	end
	if not targetModel or not isEnemyAlive(targetModel) then
		return
	end
	local root = targetModel:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "LockOnReticle"
	bb.Size = UDim2.fromOffset(42, 42)
	bb.AlwaysOnTop = true
	bb.Adornee = root
	bb.Parent = localPlayer:WaitForChild("PlayerGui")

	local ring = Instance.new("Frame")
	ring.Size = UDim2.fromScale(1, 1)
	ring.BackgroundTransparency = 1
	ring.Parent = bb
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = ring
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 194, 236)
	stroke.Thickness = 2.6
	stroke.Parent = ring

	local dot = Instance.new("Frame")
	dot.Size = UDim2.fromOffset(8, 8)
	dot.Position = UDim2.new(0.5, -4, 0.5, -4)
	dot.BackgroundColor3 = Color3.fromRGB(255, 234, 152)
	dot.BorderSizePixel = 0
	dot.Parent = ring
	Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
	lockMarkerGui = bb
end

local function findBestTarget(maxDist)
	local char = localPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local cam = Workspace.CurrentCamera
	local enemiesFolder = Workspace:FindFirstChild("DreamcoreRPGEnemies")
	if not root or not cam or not enemiesFolder then
		return nil
	end
	local best, bestScore = nil, math.huge
	local camLook = cam.CFrame.LookVector
	for _, m in ipairs(enemiesFolder:GetChildren()) do
		if m:IsA("Model") and isEnemyAlive(m) then
			local eRoot = m:FindFirstChild("HumanoidRootPart")
			local diff = eRoot.Position - root.Position
			local dist = diff.Magnitude
			if dist <= maxDist then
				local dot = if dist > 0.1 then diff.Unit:Dot(camLook) else 1
				local score = dist * (1.35 - math.clamp(dot, -0.5, 1) * 0.55)
				if score < bestScore then
					bestScore = score
					best = m
				end
			end
		end
	end
	return best
end

local function toggleLockOn()
	if lockedEnemyModel and isEnemyAlive(lockedEnemyModel) then
		lockedEnemyModel = nil
		updateLockMarker(nil)
		return
	end
	lockedEnemyModel = findBestTarget(90)
	updateLockMarker(lockedEnemyModel)
end

local function setWeaponTrailEnabled(char, enabled)
	if char and char:GetAttribute("Skin") then
		-- evolucao ativa: o rastro e da arma da propria forma (SkinnedEnemies); o do classico fica desligado
		enabled = false
	end
	local shell = char and char:FindFirstChild("TungTungShell")
	local w = shell and shell:FindFirstChild("TungTungWeapon3D")
	local tr = w and w:FindFirstChild("WeaponMotionTrail")
	if tr and tr:IsA("Trail") then
		tr.Enabled = false
	end
	local vt = w and (w:FindFirstChild("VFXKitTrail") or VFXKit.attachWeaponTrail(w, Color3.fromRGB(255, 196, 92), Color3.fromRGB(255, 120, 190), 0.3))
	if vt then
		vt.Enabled = enabled
	end
end

-- Impulso direcional curto para avanco fluido de combos e dashes (§15.11)
local function applyDirectionalImpulse(root, dir, speed, duration)
	local flat = Vector3.new(dir.X, 0, dir.Z)
	if flat.Magnitude < 0.05 then
		return
	end
	local unitDir = flat.Unit
	local att = root:FindFirstChild("CombatMoveAttach") or Instance.new("Attachment")
	att.Name = "CombatMoveAttach"
	att.Parent = root

	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.MaxForce = 68000
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
	lv.LineDirection = unitDir
	lv.LineVelocity = speed
	lv.Parent = root
	task.delay(duration, function()
		if lv and lv.Parent then
			lv:Destroy()
		end
		-- sem atrito no ar, dash + pulo + ataque somavam impulsos e o personagem ficava cada vez mais rapido:
		-- ao fim de cada impulso a velocidade horizontal volta ao teto de corrida
		if root.Parent then
			local v = root.AssemblyLinearVelocity
			local h = Vector3.new(v.X, 0, v.Z)
			local cap = CombatConfig.PLAYER.RunSpeed
			if h.Magnitude > cap then
				h = h.Unit * cap
				root.AssemblyLinearVelocity = Vector3.new(h.X, v.Y, h.Z)
			end
		end
	end)
end

local function getCombatAimDir(root)
	if lockedEnemyModel and isEnemyAlive(lockedEnemyModel) then
		local tRoot = lockedEnemyModel:FindFirstChild("HumanoidRootPart")
		local d = tRoot.Position - root.Position
		local flat = Vector3.new(d.X, 0, d.Z)
		if flat.Magnitude > 0.2 then
			return flat.Unit
		end
	end
	local near = findBestTarget(24)
	if near then
		-- So mira automaticamente em alvos a frente da camera (nunca vira de costas para o alvo visivel)
		local cam = Workspace.CurrentCamera
		local nRoot = near:FindFirstChild("HumanoidRootPart")
		local rel = nRoot.Position - root.Position
		local relFlat = Vector3.new(rel.X, 0, rel.Z)
		local camFlat = if cam then Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z) else Vector3.zero
		if relFlat.Magnitude > 7 and camFlat.Magnitude > 0.1 and relFlat.Unit:Dot(camFlat.Unit) < -0.15 then
			near = nil
		end
	end
	if near then
		local tRoot = near:FindFirstChild("HumanoidRootPart")
		local d = tRoot.Position - root.Position
		local flat = Vector3.new(d.X, 0, d.Z)
		if flat.Magnitude > 0.2 then
			return flat.Unit
		end
	end
	local cam = Workspace.CurrentCamera
	if cam then
		local flat = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
		if flat.Magnitude > 0.1 then
			return flat.Unit
		end
	end
	return Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
end

local function triggerDash()
	local now = os.clock()
	if now - lastDashAt < getDashCooldown() then
		return
	end
	local char = localPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 or now < grabHoldUntil or abilityLocked() then
		return
	end
	-- o dash nao consome energia: so o cooldown limita
	lastDashAt = now
	dashActiveUntil = now + CombatConfig.PLAYER.DashDuration

	local moveDir = hum.MoveDirection
	local dashDir = if moveDir.Magnitude > 0.1 then moveDir.Unit else getCombatAimDir(root)
	root.CFrame = CFrame.lookAt(root.Position, root.Position + dashDir)
	applyDirectionalImpulse(root, dashDir, CombatConfig.PLAYER.DashSpeed, CombatConfig.PLAYER.DashDuration)
	-- dash de tinta local (sem esperar a rede); o servidor replica para os outros jogadores
	char:SetAttribute("InkLocalAt", os.clock())
	InkDash.forCharacter(char, CombatConfig.PLAYER.DashDuration + 0.04)
	CombatAction:FireServer("Dash", dashDir)
end

local function triggerAttack()
	local now = os.clock()
	if abilityLocked() then
		return
	end
	-- Cancelamento: o proximo golpe so entra depois do quadro de impacto do atual (com buffer de entrada)
	local clipNow = CombatClips.find("PlayerTungTung", "Strike", animStepOverride or math.max(1, swingComboIdx))
	local elapsed = swingAnimDuration - swingAnimTimer
	local cancelAt = if swingAnimTimer > 0 and not swingIsSpecial and clipNow then clipNow.duration / ATK_SPEED() * 0.55 else 0
	if now - lastAttackAt < CombatConfig.PLAYER.ComboCooldown / classicK() or (swingAnimTimer > 0 and elapsed < cancelAt) or (swingIsSpecial and swingAnimTimer > 0) then
		queuedAttackAt = now
		return
	end
	queuedAttackAt = 0
	local char = localPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		return
	end

	-- Variantes: no ar = mergulho; durante/logo apos o dash = corte em investida
	local humState = hum:GetState()
	local airborne = (humState == Enum.HumanoidStateType.Freefall or humState == Enum.HumanoidStateType.Jumping)
	local variant = nil
	-- Combate aereo: no ar com um inimigo proximo (no ar ou abaixo), a mira trava nele e o golpe avanca em 3D
	local airTarget = nil
	if airborne then
		-- depois do pulo duplo o alcance da perseguicao aerea cresce (alcanca alados no ar); longe demais nao funciona
		local dbl = jumpCount >= 2
		local near = findBestTarget(if dbl then 30 else 22)
		local nr = near and near:FindFirstChild("HumanoidRootPart")
		if nr and math.abs(nr.Position.Y - root.Position.Y) < (if dbl then 24 else 15) then
			airTarget = nr
		end
	end
	local evNow = Evolutions.LIST[localPlayer:GetAttribute("Evo") or 0]
	local flyingNow = localPlayer:GetAttribute("Flying") == true and evNow ~= nil and evNow.flyMoves ~= nil
	if flyingNow then
		variant = "FlyAttack"
	elseif airTarget then
		variant = "AirSlash"
	elseif airborne and (root.Position.Y - (lastGroundY or root.Position.Y)) > 2.5 and now >= plungeReadyAt then
		variant = "Plunge"
		plungeReadyAt = now + 3
	elseif now < dashActiveUntil + 0.12 then
		variant = "DashSlash"
	end
	if variant == "FlyAttack" then
		-- combate em voo: combo aereo proprio da forma; continua voando (sem mergulho, sem pousar)
		animStepOverride = nil
		if now - lastAttackAt > CombatConfig.PLAYER.ComboHitWindow then
			swingComboIdx = 1
		else
			swingComboIdx = (swingComboIdx % COMBO_LEN) + 1
		end
		lastAttackAt = now
		swingIsSpecial = false
		swingAnimDuration = 0.45
		swingAnimTimer = swingAnimDuration
		swingRecoverTimer = 0.1
		local aimDir = getCombatAimDir(root)
		local tgt = findBestTarget(40)
		local tr = tgt and tgt:FindFirstChild("HumanoidRootPart")
		if tr then
			local d = tr.Position - root.Position
			local fl = Vector3.new(d.X, 0, d.Z)
			if fl.Magnitude > 0.1 then
				aimDir = fl.Unit
			end
			-- investida 3D curta ate o alvo (o voo segue ativo; o EvoFlight soma este impulso)
			local gap = math.max(0, d.Magnitude - (tr.Size.X * 0.5 + 5))
			if gap > 1 then
				localPlayer:SetAttribute("FlyLungeT", os.clock())
				localPlayer:SetAttribute("FlyLungeV", d.Unit * math.min(90, gap / 0.2))
			end
		end
		root.CFrame = CFrame.lookAt(root.Position, root.Position + aimDir)
		playLocalEvoMove("FlyAttack", swingComboIdx)
		CombatAction:FireServer("Attack", aimDir, "FlyAttack")
		return
	end
	if variant == "AirSlash" then
		-- combo aereo: segue a sequencia normal de golpes, mira direto no alvo e avanca em 3D
		animStepOverride = nil
		if now - lastAttackAt > CombatConfig.PLAYER.ComboHitWindow then
			swingComboIdx = 1
		else
			swingComboIdx = (swingComboIdx % COMBO_LEN) + 1
		end
	elseif variant then
		animStepOverride = if variant == "Plunge" then 6 else 7
	else
		animStepOverride = nil
		if now - lastAttackAt > CombatConfig.PLAYER.ComboHitWindow then
			swingComboIdx = 1
		else
			swingComboIdx = (swingComboIdx % COMBO_LEN) + 1
		end
	end
	lastAttackAt = now
	swingIsSpecial = false
	local clip = CombatClips.find("PlayerTungTung", "Strike", animStepOverride or swingComboIdx)
	swingAnimDuration = if clip then clip.duration / ATK_SPEED() else 0.4 / ATK_SPEED()
	swingAnimTimer = swingAnimDuration
	swingRecoverTimer = 0.16

	local aimDir = getCombatAimDir(root)
	if airTarget then
		local d = airTarget.Position - root.Position
		local fl = Vector3.new(d.X, 0, d.Z)
		if fl.Magnitude > 0.1 then
			aimDir = fl.Unit
		end
		root.CFrame = CFrame.lookAt(root.Position, root.Position + aimDir)
		-- investida 3D ate ~4 studs do alvo e flutua um instante para encadear o proximo golpe no ar
		local gap = math.max(0, d.Magnitude - (airTarget.Size.X * 0.5 + 3.5))
		local lt = if gap > 9 then 0.18 else 0.14
		local spd = math.min(115, gap / lt)
		root.AssemblyLinearVelocity = if d.Magnitude > 0.1 then d.Unit * spd else Vector3.zero
		local vfxBind = ReplicatedStorage:FindFirstChild("LocalVFXSignal")
		if gap > 9 and vfxBind and vfxBind:IsA("BindableEvent") then
			vfxBind:Fire("PlayerDash", root.Position, Color3.fromRGB(255, 214, 160), 1.0, d.Unit)
		end
		task.delay(lt, function()
			if root.Parent then
				local v = root.AssemblyLinearVelocity
				root.AssemblyLinearVelocity = Vector3.new(v.X * 0.15, 7, v.Z * 0.15)
			end
		end)
		playLocalEvoMove(variant, swingComboIdx)
		CombatAction:FireServer("Attack", aimDir, variant)
		return
	end
	root.CFrame = CFrame.lookAt(root.Position, root.Position + aimDir)
	-- Avanco direcional por golpe (o 3o e o 5o sao saltos curtos, o 4o e um giro deslizando)
	local lunge = if animStepOverride == 6 then { 6, 0.1 }
		elseif animStepOverride == 7 then { 32, 0.16 }
		else ({ { 20, 0.12 }, { 22, 0.12 }, { 16, 0.14 }, { 12, 0.24 }, { 20, 0.2 } })[swingComboIdx] or { 20, 0.12 }
	if animStepOverride == 6 then
		-- mergulho: pausa no ar e despenca no quadro do golpe
		root.AssemblyLinearVelocity = Vector3.new(0, 14, 0)
		task.delay(0.22, function()
			if root.Parent then
				root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, -110, root.AssemblyLinearVelocity.Z)
			end
		end)
	elseif animStepOverride == 7 then
		dashActiveUntil = now
		VFXKit.speedLines(Color3.fromRGB(255, 236, 200), 0.3, 0.55)
	end
	-- Magnetismo de alvo: nao atravessa o inimigo; avanca so ate ficar em alcance de golpe
	local near = findBestTarget(14)
	local nRoot = near and near:FindFirstChild("HumanoidRootPart")
	local lungeScale = 1
	if nRoot then
		local gap = Vector3.new(nRoot.Position.X - root.Position.X, 0, nRoot.Position.Z - root.Position.Z).Magnitude - (nRoot.Size.X * 0.5 + 3.2)
		lungeScale = math.clamp(gap / math.max(1, lunge[1] * lunge[2]), 0, 1)
	end
	if lungeScale > 0.05 then
		applyDirectionalImpulse(root, aimDir, lunge[1] * lungeScale, lunge[2])
	end

	playLocalEvoMove(variant, swingComboIdx)
	CombatAction:FireServer("Attack", aimDir, variant)
end

-- Ressonancia Tung: habilidade inicial de todos os jogadores (tres ondas de energia ambar)
local function triggerWaves()
	local now = os.clock()
	if now < wavesReadyAt or now < grabHoldUntil or abilityLocked() or (localPlayer:GetAttribute("Evo") or 0) ~= 0 then
		return
	end
	local char = localPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		return
	end
	wavesReadyAt = now + (if localPlayer:GetAttribute("AdminNoCooldown") == true then (ABILITY.Duration or 1.55) else ABILITY.Cooldown)
	wavesUntil = now + (ABILITY.Duration or 1.55)
	local aimDir = getCombatAimDir(root)
	root.CFrame = CFrame.lookAt(root.Position, root.Position + aimDir)
	localPlayer:SetAttribute("WavesLocalT0", Workspace:GetServerTimeNow())
	CombatAction:FireServer("TungWaves", aimDir, lockedEnemyModel)
end

local function triggerDoubleJump()
	local char = localPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		return
	end
	if canDoubleJump and jumpCount == 1 then
		canDoubleJump = false
		jumpCount = 2
		local vel = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(vel.X, CombatConfig.PLAYER.DoubleJumpImpulse, vel.Z)
		local vfxBind = ReplicatedStorage:FindFirstChild("LocalVFXSignal")
		if vfxBind and vfxBind:IsA("BindableEvent") then
			vfxBind:Fire("DoubleJump", root.Position - Vector3.new(0, 2.6, 0))
		end
	end
end

-- =========================================================================
-- HUD LIMPA, RESPONSIVA (MOBILE & PC) + PAINEIS DE MELHORIAS E MISSOES
-- =========================================================================
local oldGui = localPlayer:WaitForChild("PlayerGui"):FindFirstChild("SakuraRPGHud")
if oldGui then
	oldGui:Destroy()
end

local gui = Instance.new("ScreenGui")
gui.Name = "SakuraRPGHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 15
gui.Parent = localPlayer:WaitForChild("PlayerGui")

local function roundedFrame(name, size, pos, bg, alpha, parent)
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = size
	f.Position = pos
	f.BackgroundColor3 = bg
	f.BackgroundTransparency = alpha
	f.BorderSizePixel = 0
	f.Parent = parent
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 12)
	c.Parent = f
	local s = Instance.new("UIStroke")
	s.Color = Color3.fromRGB(242, 166, 224)
	s.Transparency = 0.45
	s.Thickness = 1.4
	s.Parent = f
	return f
end

local statusCard = roundedFrame("StatusCard", UDim2.fromOffset(270, 86), UDim2.new(0, 16, 0, 52), Color3.fromRGB(24, 16, 36), 0.25, gui)
local essenceLbl = Instance.new("TextLabel")
essenceLbl.Size = UDim2.new(1, -20, 0, 24)
essenceLbl.Position = UDim2.fromOffset(10, 6)
essenceLbl.BackgroundTransparency = 1
essenceLbl.TextXAlignment = Enum.TextXAlignment.Left
essenceLbl.Font = Enum.Font.GothamBold
essenceLbl.TextSize = 15
essenceLbl.TextColor3 = Color3.fromRGB(255, 212, 238)
essenceLbl.Text = "Essencia Sakura: 60"
essenceLbl.Parent = statusCard

local questLbl = Instance.new("TextLabel")
questLbl.Size = UDim2.new(1, -20, 0, 48)
questLbl.Position = UDim2.fromOffset(10, 32)
questLbl.BackgroundTransparency = 1
questLbl.TextXAlignment = Enum.TextXAlignment.Left
questLbl.TextYAlignment = Enum.TextYAlignment.Top
questLbl.TextWrapped = true
questLbl.Font = Enum.Font.Gotham
questLbl.TextSize = 12
questLbl.TextColor3 = Color3.fromRGB(224, 214, 246)
questLbl.Text = "Fale com o Viajante Encapuzado na praca."
questLbl.Parent = statusCard

local bossBarCard = roundedFrame("BossBarCard", UDim2.fromOffset(420, 52), UDim2.new(0.5, -210, 0, 18), Color3.fromRGB(26, 12, 34), 0.18, gui)
bossBarCard.Visible = false
local bossTitle = Instance.new("TextLabel")
bossTitle.Size = UDim2.new(1, -16, 0, 22)
bossTitle.Position = UDim2.fromOffset(8, 4)
bossTitle.BackgroundTransparency = 1
bossTitle.Font = Enum.Font.GothamBold
bossTitle.TextSize = 14
bossTitle.TextColor3 = Color3.fromRGB(255, 198, 232)
bossTitle.Parent = bossBarCard
local bossBg = Instance.new("Frame")
bossBg.Size = UDim2.new(1, -20, 0, 14)
bossBg.Position = UDim2.fromOffset(10, 30)
bossBg.BackgroundColor3 = Color3.fromRGB(48, 22, 56)
bossBg.BorderSizePixel = 0
bossBg.Parent = bossBarCard
local bossFill = Instance.new("Frame")
bossFill.Size = UDim2.fromScale(1, 1)
bossFill.BackgroundColor3 = Color3.fromRGB(255, 86, 186)
bossFill.BorderSizePixel = 0
bossFill.Parent = bossBg

-- Botoes de combate Mobile/PC organizados sem sobreposicao nem bloqueio da camera (§15.6)
local controlsHolder = Instance.new("Frame")
controlsHolder.Name = "CombatControls"
controlsHolder.Size = UDim2.fromOffset(238, 176)
controlsHolder.Position = UDim2.new(1, -250, 1, -190)
controlsHolder.BackgroundTransparency = 1
controlsHolder.Parent = gui

local function actionBtn(name, text, size, pos, bg, callback)
	local b = Instance.new("TextButton")
	b.Name = name
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = bg
	b.BackgroundTransparency = 0.22
	b.Text = text
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	b.TextColor3 = Color3.fromRGB(255, 245, 252)
	b.AutoButtonColor = true
	b.Parent = controlsHolder
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = b
	local s = Instance.new("UIStroke")
	s.Color = Color3.fromRGB(255, 184, 232)
	s.Thickness = 1.6
	s.Parent = b
	b.Activated:Connect(callback)
	return b
end

actionBtn("AttackBtn", "GOLPE\n[F/Click]", UDim2.fromOffset(78, 78), UDim2.fromOffset(148, 84), Color3.fromRGB(196, 62, 134), triggerAttack)
actionBtn("DashBtn", "DASH\n[Q]", UDim2.fromOffset(62, 62), UDim2.fromOffset(76, 102), Color3.fromRGB(98, 78, 178), triggerDash)
local runBtn = actionBtn("RunBtn", "CORRER\n[Shift]", UDim2.fromOffset(56, 56), UDim2.fromOffset(82, 26), Color3.fromRGB(64, 118, 132), function()
	isSprinting = not isSprinting
end)
local lockBtn = actionBtn("LockBtn", "FOCO\n[Tab]", UDim2.fromOffset(56, 56), UDim2.fromOffset(10, 106), Color3.fromRGB(132, 68, 152), toggleLockOn)
local wavesBtn = actionBtn("WavesBtn", "ONDAS\n[R]", UDim2.fromOffset(60, 60), UDim2.fromOffset(10, 32), Color3.fromRGB(196, 126, 44), triggerWaves)
local wavesCdLbl = Instance.new("TextLabel")
wavesCdLbl.Name = "Cooldown"
wavesCdLbl.Size = UDim2.fromScale(1, 1)
wavesCdLbl.BackgroundTransparency = 1
wavesCdLbl.Font = Enum.Font.GothamBold
wavesCdLbl.TextSize = 20
wavesCdLbl.TextColor3 = Color3.fromRGB(255, 240, 210)
wavesCdLbl.TextStrokeTransparency = 0.3
wavesCdLbl.Text = ""
wavesCdLbl.Parent = wavesBtn

-- Painel da Casa de Melhorias
local upgradeModal = roundedFrame("UpgradeModal", UDim2.fromOffset(360, 315), UDim2.new(0.5, -180, 0.5, -158), Color3.fromRGB(24, 16, 36), 0.08, gui)
upgradeModal.Visible = false
local upTitle = Instance.new("TextLabel")
upTitle.Size = UDim2.new(1, -50, 0, 36)
upTitle.Position = UDim2.fromOffset(14, 8)
upTitle.BackgroundTransparency = 1
upTitle.TextXAlignment = Enum.TextXAlignment.Left
upTitle.Font = Enum.Font.GothamBold
upTitle.TextSize = 18
upTitle.TextColor3 = Color3.fromRGB(255, 224, 176)
upTitle.Text = "Casa de Melhorias Sakura"
upTitle.Parent = upgradeModal

local closeUp = Instance.new("TextButton")
closeUp.Size = UDim2.fromOffset(32, 32)
closeUp.Position = UDim2.new(1, -40, 0, 8)
closeUp.Text = "X"
closeUp.Font = Enum.Font.GothamBold
closeUp.TextSize = 16
closeUp.BackgroundColor3 = Color3.fromRGB(132, 46, 78)
closeUp.TextColor3 = Color3.new(1, 1, 1)
closeUp.Parent = upgradeModal
Instance.new("UICorner", closeUp).CornerRadius = UDim.new(0, 8)
closeUp.Activated:Connect(function() upgradeModal.Visible = false end)

local upgradeRows = {}
for idx, key in ipairs({ "Damage", "Health", "Speed", "Dash" }) do
	local spec = CombatConfig.UPGRADES[key]
	local row = roundedFrame("Row_" .. key, UDim2.new(1, -24, 0, 54), UDim2.fromOffset(12, 48 + (idx - 1) * 62), Color3.fromRGB(38, 26, 56), 0.2, upgradeModal)
	local info = Instance.new("TextLabel")
	info.Size = UDim2.new(0.66, 0, 1, 0)
	info.Position = UDim2.fromOffset(10, 0)
	info.BackgroundTransparency = 1
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.TextWrapped = true
	info.Font = Enum.Font.Gotham
	info.TextSize = 12
	info.TextColor3 = Color3.fromRGB(246, 236, 255)
	info.Parent = row
	local buy = Instance.new("TextButton")
	buy.Size = UDim2.new(0.28, 0, 0, 34)
	buy.Position = UDim2.new(0.69, 0, 0.5, -17)
	buy.BackgroundColor3 = Color3.fromRGB(192, 74, 148)
	buy.Font = Enum.Font.GothamBold
	buy.TextSize = 12
	buy.TextColor3 = Color3.new(1, 1, 1)
	buy.Parent = row
	Instance.new("UICorner", buy).CornerRadius = UDim.new(0, 8)
	buy.Activated:Connect(function()
		UpgradeAction:FireServer(key)
	end)
	upgradeRows[key] = { info = info, buy = buy, spec = spec }
end

-- Painel de Missoes do NPC Encapuzado
local questModal = roundedFrame("QuestModal", UDim2.fromOffset(380, 225), UDim2.new(0.5, -190, 0.5, -112), Color3.fromRGB(22, 16, 36), 0.08, gui)
questModal.Visible = false
local qTitle = Instance.new("TextLabel")
qTitle.Size = UDim2.new(1, -50, 0, 34)
qTitle.Position = UDim2.fromOffset(14, 8)
qTitle.BackgroundTransparency = 1
qTitle.TextXAlignment = Enum.TextXAlignment.Left
qTitle.Font = Enum.Font.GothamBold
qTitle.TextSize = 17
qTitle.TextColor3 = Color3.fromRGB(226, 178, 255)
qTitle.Text = "Viajante Encapuzado"
qTitle.Parent = questModal

local closeQ = Instance.new("TextButton")
closeQ.Size = UDim2.fromOffset(32, 32)
closeQ.Position = UDim2.new(1, -40, 0, 8)
closeQ.Text = "X"
closeQ.Font = Enum.Font.GothamBold
closeQ.TextSize = 16
closeQ.BackgroundColor3 = Color3.fromRGB(132, 46, 78)
closeQ.TextColor3 = Color3.new(1, 1, 1)
closeQ.Parent = questModal
Instance.new("UICorner", closeQ).CornerRadius = UDim.new(0, 8)
closeQ.Activated:Connect(function() questModal.Visible = false end)

local qBody = Instance.new("TextLabel")
qBody.Size = UDim2.new(1, -28, 0, 106)
qBody.Position = UDim2.fromOffset(14, 48)
qBody.BackgroundTransparency = 1
qBody.TextXAlignment = Enum.TextXAlignment.Left
qBody.TextYAlignment = Enum.TextYAlignment.Top
qBody.TextWrapped = true
qBody.Font = Enum.Font.Gotham
qBody.TextSize = 13
qBody.TextColor3 = Color3.fromRGB(238, 232, 250)
qBody.Parent = questModal

local qBtn = Instance.new("TextButton")
qBtn.Size = UDim2.new(1, -28, 0, 38)
qBtn.Position = UDim2.new(0, 14, 1, -50)
qBtn.BackgroundColor3 = Color3.fromRGB(168, 72, 186)
qBtn.Font = Enum.Font.GothamBold
qBtn.TextSize = 14
qBtn.TextColor3 = Color3.new(1, 1, 1)
qBtn.Parent = questModal
Instance.new("UICorner", qBtn).CornerRadius = UDim.new(0, 10)
qBtn.Activated:Connect(function()
	QuestAction:FireServer("AcceptOrTurnIn")
end)

local function refreshUI()
	local ess = tonumber(localPlayer:GetAttribute("Essence")) or 0
	essenceLbl.Text = "Essencia Sakura: " .. tostring(ess)

	local activeId = tonumber(localPlayer:GetAttribute("ActiveQuestId")) or 0
	local prog = tonumber(localPlayer:GetAttribute("QuestProgress")) or 0
	local completed = tonumber(localPlayer:GetAttribute("CompletedQuests")) or 0

	if activeId > 0 and CombatConfig.QUESTS[activeId] then
		local q = CombatConfig.QUESTS[activeId]
		questLbl.Text = string.format("%s (%d/%d)\nRecompensa: +%d Essencia", q.title, math.min(prog, q.required), q.required, q.rewardEssence)
		qBody.Text = string.format("[%s]\n%s\n\nProgresso: %d / %d", q.title, q.dialogue, math.min(prog, q.required), q.required)
		qBtn.Text = if prog >= q.required then "Concluir Missao (+" .. q.rewardEssence .. " Essencia)" else "Missao em Andamento"
	else
		local nextQ = CombatConfig.QUESTS[completed + 1] or CombatConfig.QUESTS[#CombatConfig.QUESTS]
		questLbl.Text = "Fale com o Viajante Encapuzado na praca."
		qBody.Text = string.format("[%s]\n%s\n\nRecompensa: +%d Essencia Sakura", nextQ.title, nextQ.dialogue, nextQ.rewardEssence)
		qBtn.Text = "Aceitar Missao"
	end

	for key, row in pairs(upgradeRows) do
		local lvl = tonumber(localPlayer:GetAttribute("Upgrade_" .. key)) or 0
		local spec = row.spec
		local cost = spec.baseCost + lvl * spec.costStep
		row.info.Text = string.format("%s (Nv. %d/%d)\n%s", spec.name, lvl, spec.maxLevel, spec.desc)
		row.buy.Text = if lvl >= spec.maxLevel then "MAX" else (tostring(cost) .. " Ess.")
	end

	local bossName = tostring(localPlayer:GetAttribute("ActiveBossName") or "")
	if bossName ~= "" then
		local bh = tonumber(localPlayer:GetAttribute("ActiveBossHealth")) or 0
		local bmax = math.max(1, tonumber(localPlayer:GetAttribute("ActiveBossMaxHealth")) or 1)
		local bPhase = tonumber(localPlayer:GetAttribute("ActiveBossPhase")) or 1
		bossBarCard.Visible = true
		bossTitle.Text = bossName .. (if bPhase == 2 then "  [FASE 2 — ASAS DESPERTAS]" else "")
		bossFill.Size = UDim2.fromScale(math.clamp(bh / bmax, 0, 1), 1)
	else
		bossBarCard.Visible = false
	end
end

ProximityPromptService.PromptTriggered:Connect(function(prompt, triggerPlayer)
	if triggerPlayer ~= localPlayer then
		return
	end
	if prompt.Name == "UpgradeHousePrompt" then
		questModal.Visible = false
		upgradeModal.Visible = true
		refreshUI()
	elseif prompt.Name == "QuestNPCPrompt" then
		upgradeModal.Visible = false
		questModal.Visible = true
		refreshUI()
	end
end)

-- Entradas PC (Shift correr, Q/Ctrl Dash, F/Click Golpe, E Especial, Tab/MiddleClick Foco, Space Salto Duplo)
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.LeftShift then
		isSprinting = true
	elseif input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.LeftControl then
		triggerDash()
	elseif input.KeyCode == Enum.KeyCode.F or input.UserInputType == Enum.UserInputType.MouseButton1 then
		triggerAttack()
	elseif input.KeyCode == Enum.KeyCode.R then
		triggerWaves()
	elseif input.KeyCode == Enum.KeyCode.Tab or input.UserInputType == Enum.UserInputType.MouseButton3 then
		toggleLockOn()
	end
end)

-- Registra controle manual da camera para a assistencia de enquadramento nunca brigar com o jogador
UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
		lastManualCameraInput = os.clock()
	elseif input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseWheel or input.KeyCode == Enum.KeyCode.Thumbstick2 then
		lastManualCameraInput = os.clock()
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.LeftShift then
		isSprinting = false
	end
end)

UserInputService.JumpRequest:Connect(function()
	if jumpCount == 1 and canDoubleJump then
		triggerDoubleJump()
	end
end)

CombatVFXEvent.OnClientEvent:Connect(function(kind, pos, color, arg1, arg2)
	local char = localPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum then
		return
	end
	if kind == "GrabHold" then
		grabHoldUntil = os.clock() + (tonumber(arg1) or 0.8) + 0.6
		grabEnemyModel = if typeof(arg2) == "Instance" then arg2 else nil
		hum.PlatformStand = true
	elseif kind == "GrabThrow" then
		grabHoldUntil = 0
		grabEnemyModel = nil
		local speed = tonumber(arg1) or 80
		local v = if typeof(arg2) == "Vector3" then arg2 else Vector3.new(0, 30, 0)
		local dir = Vector3.new(v.X, 0, v.Z)
		dir = if dir.Magnitude > 0.05 then dir.Unit else Vector3.new(0, 0, -1)
		hum.PlatformStand = true
		thrownUntil = os.clock() + 0.75
		char:SetAttribute("ClientThrown", true)
		root.AssemblyLinearVelocity = dir * speed + Vector3.new(0, v.Y, 0)
	elseif kind == "GrabRelease" then
		grabHoldUntil = 0
		grabEnemyModel = nil
		hum.PlatformStand = false
	end
end)

local function bindCharacter(character)
	grabHoldUntil = 0
	thrownUntil = 0
	lastFinisherNonce = tonumber(character:GetAttribute("FinisherNonce")) or 0
	character:GetAttributeChangedSignal("FinisherNonce"):Connect(function()
		local n = tonumber(character:GetAttribute("FinisherNonce")) or 0
		if n ~= lastFinisherNonce then
			lastFinisherNonce = n
			flourishUntil = os.clock() + 0.78
			swingAnimTimer = 0
			swingComboIdx = 0
			cameraShakeAmp = math.max(cameraShakeAmp, 0.55)
		end
	end)
	local hum = character:WaitForChild("Humanoid", 8)
	if not hum then
		return
	end
	hum.StateChanged:Connect(function(_, newState)
		if newState == Enum.HumanoidStateType.Landed or newState == Enum.HumanoidStateType.Running then
			jumpCount = 0
			canDoubleJump = false
		elseif newState == Enum.HumanoidStateType.Jumping then
			jumpCount = 1
			task.delay(0.14, function()
				if jumpCount == 1 then
					canDoubleJump = true
				end
			end)
		end
	end)
end

localPlayer.CharacterAdded:Connect(bindCharacter)
if localPlayer.Character then
	bindCharacter(localPlayer.Character)
end

-- Raycast anti-clipping da camera em Lock-On (§15.6)
local camClipParams = RaycastParams.new()
camClipParams.FilterType = Enum.RaycastFilterType.Include

local uiAcc = 0
RunService.RenderStepped:Connect(function(dt)
	local stepDt = math.min(dt, 0.05)
	uiAcc += stepDt
	if uiAcc >= 0.15 then
		uiAcc = 0
		refreshUI()
	end

	local char = localPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum then
		return
	end

	local now = os.clock()
	local walkSpd, runSpd = getBaseSpeed()
	local moving = hum.MoveDirection.Magnitude > 0.1
	local targetSpd = if isSprinting and moving then runSpd else walkSpd
	if now < wavesUntil then
		targetSpd *= 0.45
	elseif now < flourishUntil then
		targetSpd *= 0.35
	end
	if abilityLocked() then
		local mt = tonumber(char:GetAttribute("AbilityMove"))
		if mt and Workspace:GetServerTimeNow() < mt then
			targetSpd = walkSpd * 0.6 -- carga de habilidade: anda devagar, sem correr
		else
			targetSpd = 0
			hum.WalkSpeed = 0
		end
	end
	hum.WalkSpeed += (targetSpd - hum.WalkSpeed) * math.clamp(stepDt * 8, 0, 1)
	runBtn.BackgroundColor3 = if isSprinting then Color3.fromRGB(118, 214, 210) else Color3.fromRGB(64, 118, 132)

	-- Atualiza estado de animacao para o CharacterAnimator.client.luau
	char:SetAttribute("ClientIsSprinting", isSprinting)
	if hum.FloorMaterial ~= Enum.Material.Air then
		lastGroundY = root.Position.Y
	end
	local trailOn = false
	-- Preso: acompanha a cauda/garra do inimigo ate o arremesso
	if now < grabHoldUntil then
		local eRoot = grabEnemyModel and grabEnemyModel:FindFirstChild("HumanoidRootPart")
		if eRoot then
			local side = tonumber(grabEnemyModel:GetAttribute("TailSide")) or 1
			local isTail = grabEnemyModel:GetAttribute("HasTail") == true
			local offset = if isTail then CFrame.new(side * 4.5, 4.0, -6.5) else CFrame.new(1.5, 3.0, -7.0)
			local holdPos = (eRoot.CFrame * offset).Position
			root.CFrame = CFrame.lookAt(holdPos, Vector3.new(eRoot.Position.X, holdPos.Y, eRoot.Position.Z))
			root.AssemblyLinearVelocity = Vector3.zero
		end
	elseif hum.PlatformStand and now >= thrownUntil and grabEnemyModel == nil then
		hum.PlatformStand = false
		hum:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
	if char:GetAttribute("ClientThrown") == true and now >= thrownUntil then
		char:SetAttribute("ClientThrown", nil)
	end
	lockRef.Value = lockedEnemyModel
	wavesBtn.Visible = (localPlayer:GetAttribute("Evo") or 0) == 0
	local wavesLeft = wavesReadyAt - now
	wavesCdLbl.Text = if wavesLeft > 0 then tostring(math.ceil(wavesLeft)) else ""
	wavesBtn.BackgroundColor3 = if wavesLeft > 0 then Color3.fromRGB(92, 70, 52) else Color3.fromRGB(196, 126, 44)
	if now < flourishUntil then
		char:SetAttribute("ClientAnimState", "Flourish")
		char:SetAttribute("ClientAnimAlpha", 1 - (flourishUntil - now) / 0.78)
		trailOn = true
	elseif now < wavesUntil then
		char:SetAttribute("ClientAnimState", "Waves")
		char:SetAttribute("ClientAnimAlpha", 1 - (wavesUntil - now) / (ABILITY.Duration or 1.55))
		trailOn = true
	elseif now < dashActiveUntil then
		char:SetAttribute("ClientAnimState", "Dash")
		char:SetAttribute("ClientAnimAlpha", 0.5)
		trailOn = true
	elseif swingAnimTimer > 0 then
		-- Hit-stop: congela o golpe por alguns quadros no impacto (peso do acerto)
		if (tonumber(localPlayer:GetAttribute("HitStopUntil")) or 0) <= now then
			swingAnimTimer = math.max(0, swingAnimTimer - stepDt)
		end
		-- Executa o golpe guardado no buffer assim que a janela de cancelamento abrir
		if queuedAttackAt > 0 and now - queuedAttackAt < 0.45 and not swingIsSpecial then
			local clipNow = CombatClips.find("PlayerTungTung", "Strike", animStepOverride or swingComboIdx)
			if clipNow and (swingAnimDuration - swingAnimTimer) >= clipNow.duration / ATK_SPEED() * 0.55 and now - lastAttackAt >= CombatConfig.PLAYER.ComboCooldown / classicK() then
				task.defer(triggerAttack)
			end
		end
		local alpha = 1 - (swingAnimTimer / math.max(0.01, swingAnimDuration))
		char:SetAttribute("ClientAnimState", if swingIsSpecial then "Special" else "Strike")
		char:SetAttribute("ClientComboStep", if swingIsSpecial then swingComboIdx else (animStepOverride or swingComboIdx))
		char:SetAttribute("ClientAnimAlpha", alpha)
		trailOn = true
	elseif swingRecoverTimer > 0 then
		swingRecoverTimer = math.max(0, swingRecoverTimer - stepDt)
		char:SetAttribute("ClientAnimState", "Recover")
		char:SetAttribute("ClientAnimAlpha", 1 - (swingRecoverTimer / 0.16))
		if queuedAttackAt > 0 and now - queuedAttackAt < 0.45 then
			task.defer(triggerAttack)
		end
	else
		char:SetAttribute("ClientAnimState", "")
		char:SetAttribute("ClientAnimAlpha", 0)
	end
	setWeaponTrailEnabled(char, trailOn)

	-- Valida alvo do Lock-On (desativa automaticamente se morreu ou afastou > 96 studs)
	if lockedEnemyModel then
		local tRoot = isEnemyAlive(lockedEnemyModel) and lockedEnemyModel:FindFirstChild("HumanoidRootPart")
		if not tRoot or (tRoot.Position - root.Position).Magnitude > 96 then
			lockedEnemyModel = nil
			updateLockMarker(nil)
		end
	end
	lockBtn.BackgroundColor3 = if lockedEnemyModel then Color3.fromRGB(255, 118, 198) else Color3.fromRGB(132, 68, 152)

	local cam = Workspace.CurrentCamera
	if cam then
		local targetFov = if now < dashActiveUntil then 84 elseif isSprinting and moving then 76 elseif lockedEnemyModel then 73 else 70
		cam.FieldOfView += (targetFov - cam.FieldOfView) * math.clamp(stepDt * 7, 0, 1)

		-- Camera cinematografica com ASSISTENCIA de enquadramento (nunca 100% travada):
		-- gira suavemente o yaw para enquadrar jogador + alvo apenas quando o jogador nao esta girando a camera.
		local assistTarget = nil
		if lockedEnemyModel and isEnemyAlive(lockedEnemyModel) then
			assistTarget = lockedEnemyModel
		else
			local bossName = tostring(localPlayer:GetAttribute("ActiveBossName") or "")
			if bossName ~= "" then
				local enemiesFolder = Workspace:FindFirstChild("DreamcoreRPGEnemies")
				local best, bestD = nil, 130
				if enemiesFolder then
					for _, m in ipairs(enemiesFolder:GetChildren()) do
						if m.Name == bossName and isEnemyAlive(m) then
							local d = (m.HumanoidRootPart.Position - root.Position).Magnitude
							if d < bestD then best, bestD = m, d end
						end
					end
				end
				assistTarget = best
			end
		end
		local tRoot = assistTarget and assistTarget:FindFirstChild("HumanoidRootPart")
		if tRoot then
			char:SetAttribute("FocusTargetPos", tRoot.Position)
		else
			char:SetAttribute("FocusTargetPos", nil)
		end
		if tRoot and cam.CameraType == Enum.CameraType.Custom and now - lastManualCameraInput > 0.75 and now >= grabHoldUntil then
			local focus = root.Position + Vector3.new(0, 2.5, 0)
			local mid = root.Position:Lerp(tRoot.Position, if assistTarget == lockedEnemyModel then 0.55 else 0.4)
			local toMid = Vector3.new(mid.X - cam.CFrame.Position.X, 0, mid.Z - cam.CFrame.Position.Z)
			local look = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
			if toMid.Magnitude > 2 and look.Magnitude > 0.1 then
				local lu, mu = look.Unit, toMid.Unit
				local yawErr = math.atan2(lu:Cross(mu).Y, lu:Dot(mu))
				local deadZone = math.rad(if assistTarget == lockedEnemyModel then 6 else 22)
				if math.abs(yawErr) > deadZone then
					local rate = if assistTarget == lockedEnemyModel then 3.0 else 1.1
					local stepYaw = math.min((math.abs(yawErr) - deadZone) * rate * stepDt, math.abs(yawErr)) * math.sign(yawErr)
					cam.CFrame = CFrame.new(focus) * CFrame.Angles(0, stepYaw, 0) * CFrame.new(-focus) * cam.CFrame
				end
			end
		end

		-- Micro-tremor limpo de impacto em golpes pesados / especiais
		if cameraShakeAmp > 0.01 then
			cameraShakeAmp = math.max(0, cameraShakeAmp - stepDt * 3.8)
			local ox = (math.random() - 0.5) * cameraShakeAmp
			local oy = (math.random() - 0.5) * cameraShakeAmp
			cam.CFrame = cam.CFrame * CFrame.new(ox, oy, 0)
		end
	end
end)
