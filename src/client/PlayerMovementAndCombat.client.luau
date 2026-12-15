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
-- 15/12: arremesso contra arvore (camera em voo + "wall splat": prega no tronco, escorrega e cai)
local throwFx = nil -- { t0, untilT, blur }
local splat = nil -- { t0, dur, pin, n, floorY, slideFrom }
local fovKick = 0
local airFx = nil -- Execucao Aerea do Rei Sakura (subida e queda)
local vortex = { t = 0, ang = 0, scanAt = 0, list = {} } -- Tornado de Petalas: puxao e giro dentro do funil
local splatRay = RaycastParams.new()
splatRay.FilterType = Enum.RaycastFilterType.Exclude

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

-- Impulso exclusivo da esquiva. No fim, orienta a saída sem acumular velocidade lateral.
local function dashMove(root,hum,dir)
 local duration=CombatConfig.PLAYER.DashDuration
 local speed=CombatConfig.PLAYER.DashSpeed
 local flat=Vector3.new(dir.X,0,dir.Z)
 if flat.Magnitude<.05 then return end
 local forward=flat.Unit
 local side=Vector3.new(-forward.Z,0,forward.X)
 local att=root:FindFirstChild("CombatMoveAttach") or Instance.new("Attachment")
 att.Name="CombatMoveAttach"
 att.Parent=root
 local lv=Instance.new("LinearVelocity")
 lv.Name="DashMotion"
 lv.Attachment0=att
 lv.MaxForce=68000
 lv.RelativeTo=Enum.ActuatorRelativeTo.World
 lv.VelocityConstraintMode=Enum.VelocityConstraintMode.Plane
 lv.PrimaryTangentAxis=Vector3.xAxis
 lv.SecondaryTangentAxis=Vector3.zAxis
 lv.PlaneVelocity=Vector2.new(forward.X,forward.Z)*speed
 lv.Parent=root
 local elapsed=0
 local link
 local function finish()
  link:Disconnect()
  lv:Destroy()
  if root.Parent and hum.Parent and hum.Health>0 then
   local v=root.AssemblyLinearVelocity
   local h=Vector3.new(v.X,0,v.Z)
   local cap=CombatConfig.PLAYER.RunSpeed
   if h.Magnitude>cap then root.AssemblyLinearVelocity=h.Unit*cap+Vector3.yAxis*v.Y end
  end
 end
 link=RunService.PreSimulation:Connect(function(dt)
  if not root.Parent or not lv.Parent or not hum.Parent or hum.Health<=0 or elapsed>=duration-1e-5 then finish() return end
  if dt<=0 then return end
  local slice=math.min(dt,duration-elapsed)
  local u=math.clamp((elapsed+slice*.5-duration+.06)/.06,0,1)
  local angle=math.rad(32)*hum.MoveDirection:Dot(side)*u*u*(3-2*u)
  local steer=forward*math.cos(angle)+side*math.sin(angle)
  lv.PlaneVelocity=Vector2.new(steer.X,steer.Z)*(speed*slice/dt)
  elapsed+=slice
 end)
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
	dashMove(root,hum,dashDir)
	-- dash de tinta local (sem esperar a rede); o servidor replica para os outros jogadores
	char:SetAttribute("InkLocalAt", os.clock())
	InkDash.forCharacter(char, math.max(.09, CombatConfig.PLAYER.DashDuration - .056))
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
	s.ApplyStrokeMode=Enum.ApplyStrokeMode.Border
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

statusCard.Visible=false
questLbl.Name="Objetivo"

-- Painel de Missoes do NPC Encapuzado
local questModal = roundedFrame("QuestModal", UDim2.fromOffset(380, 225), UDim2.new(0.5, -190, 0.5, -112), Color3.fromRGB(22, 16, 36), 0.08, gui)
questModal.Visible = false
gui.Parent:GetAttributeChangedSignal("Janela"):Connect(function()
 if gui.Parent:GetAttribute("Janela") then questModal.Visible=false end
end)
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
		gui.Parent:SetAttribute("Janela","Poderes")
	elseif prompt.Name == "QuestNPCPrompt" then
  gui.Parent:SetAttribute("Janela",nil)
		questModal.Visible = true
		refreshUI()
	end
end)

-- Entradas PC (Shift correr, Q/Ctrl Dash, F/Click Golpe, E Especial, Tab/MiddleClick Foco, Space Salto Duplo)
UserInputService.InputBegan:Connect(function(input, processed)
	if processed or gui.Parent:GetAttribute("MenuAberto") then return end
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

-- prega no obstaculo: costas contra a casca, segura, escorrega ate o chao e desaba
local function startSplat(char, root, hum, dirV, dur, fromPos)
	local dir = if typeof(dirV) == "Vector3" and Vector3.new(dirV.X, 0, dirV.Z).Magnitude > 0.01 then Vector3.new(dirV.X, 0, dirV.Z).Unit else root.CFrame.LookVector
	local from = fromPos or root.Position
	local ex = { char }
	local ef = Workspace:FindFirstChild("DreamcoreRPGEnemies")
	if ef then
		table.insert(ex, ef)
	end
	local fxf = Workspace:FindFirstChild("EnemyAbilityFX")
	if fxf then
		table.insert(ex, fxf)
	end
	splatRay.FilterDescendantsInstances = ex
	local hit = Workspace:Raycast(from - dir * 2, dir * 12, splatRay)
	local n = if hit then Vector3.new(hit.Normal.X, 0, hit.Normal.Z) else -dir
	n = if n.Magnitude > 0.05 then n.Unit else -dir
	local surf = if hit then hit.Position else from + dir * 1
	local pin = Vector3.new(surf.X, from.Y, surf.Z) + n * 1.15
	local down = Workspace:Raycast(pin + n * 0.6, Vector3.new(0, -40, 0), splatRay)
	local hip = hum.HipHeight + root.Size.Y * 0.5
	local floorY = if down then down.Position.Y + hip * 0.55 else pin.Y - 3
	splat = { t0 = os.clock(), dur = dur or 1.15, pin = pin, n = n, floorY = math.min(floorY, pin.Y) }
	thrownUntil = os.clock() + splat.dur + 0.05
	hum.PlatformStand = true
	root.AssemblyAngularVelocity = Vector3.zero
	root.AssemblyLinearVelocity = Vector3.zero
	if throwFx then
		throwFx.untilT = os.clock() + 0.05
	end
	-- o golpe e sentido no instante da batida (o servidor confirma o dano logo depois)
	VFXKit.hitStop(0.14)
	VFXKit.shake(2.6, 5)
	-- camera de "wall splat": com as costas na casca a camera normal ficaria dentro do tronco; enquadra o corpo de
	-- frente, um pouco de lado e de cima (o tronco inteiro aparece atras), e solta suave quando ele levanta
	local cam = Workspace.CurrentCamera
	if cam then
		RunService:UnbindFromRenderStep("SplatCam")
		local side = Vector3.new(0, 1, 0):Cross(n).Unit
		local fromCF = cam.CFrame
		local t0 = os.clock()
		local my = splat
		RunService:BindToRenderStep("SplatCam", Enum.RenderPriority.Camera.Value + 1, function()
			local t = os.clock() - t0
			local alive = splat == my
			local focus = root.Position + Vector3.new(0, 1.0, 0)
			local push = math.exp(-t * 7) * 2.5 -- recua com o golpe e assenta
			local want = CFrame.lookAt(focus + n * (10.5 + push) + side * 3 + Vector3.new(0, 3.2, 0), focus + Vector3.new(0, 1.2, 0))
			local k = math.clamp(t / 0.12, 0, 1)
			if not alive then
				-- soltando: devolve a camera aos poucos ao controle normal
				local q = math.clamp((t - (my.dur or 1)) / 0.35, 0, 1)
				if q >= 1 then
					RunService:UnbindFromRenderStep("SplatCam")
					return
				end
				cam.CFrame = want:Lerp(cam.CFrame, q)
				return
			end
			cam.CFrame = fromCF:Lerp(want, 1 - (1 - k) ^ 3)
		end)
	end
end

CombatVFXEvent.OnClientEvent:Connect(function(kind, pos, color, arg1, arg2, arg3)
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
		local flightT = tonumber(arg3) or 0.45
		thrownUntil = os.clock() + math.max(0.75, flightT + 0.55)
		char:SetAttribute("ClientThrown", true)
		root.AssemblyLinearVelocity = dir * speed + Vector3.new(0, v.Y, 0)
		-- corpo gira no ar (tombo) e a camera sente a velocidade: FOV abre, linhas de vento, desfoque leve
		local side = dir:Cross(Vector3.new(0, 1, 0))
		root.AssemblyAngularVelocity = side * 9
		if throwFx and throwFx.blur then
			throwFx.blur:Destroy()
		end
		local blur = Instance.new("BlurEffect")
		blur.Name = "ThrowBlur"
		blur.Size = 0
		blur.Parent = Workspace.CurrentCamera
		throwFx = { t0 = os.clock(), untilT = os.clock() + flightT + 0.3, flightT = flightT, blur = blur, nextLines = 0 }
		VFXKit.shake(0.8, 8)
	elseif kind == "AirLaunch" then
		-- Execucao Aerea: sobe reto com o golpe; perto do topo o corpo "flutua" um instante (tempo para o Rei aparecer)
		hum.PlatformStand = true
		thrownUntil = os.clock() + 1.6
		char:SetAttribute("ClientThrown", true)
		local up = tonumber(arg1) or 74
		root.AssemblyLinearVelocity = Vector3.new(0, up, 0)
		root.AssemblyAngularVelocity = root.CFrame.RightVector * 6
		airFx = { mode = "launch", t0 = os.clock() }
		VFXKit.speedLines(Color3.fromRGB(255, 236, 246), 0.3, 0.55)
		VFXKit.shake(1.2, 7)
	elseif kind == "AirSlam" then
		-- cravado no chao: desce em linha reta ate o ponto do golpe e fica no chao ate levantar
		local target = if typeof(pos) == "Vector3" then pos else root.Position - Vector3.new(0, 12, 0)
		local sp = tonumber(arg1) or 150
		local d = target + Vector3.new(0, 2.5, 0) - root.Position
		hum.PlatformStand = true
		thrownUntil = os.clock() + 2.2
		char:SetAttribute("ClientThrown", true)
		root.AssemblyAngularVelocity = Vector3.zero
		root.AssemblyLinearVelocity = if d.Magnitude > 0.1 then d.Unit * sp else Vector3.new(0, -sp, 0)
		airFx = { mode = "slam", t0 = os.clock(), target = target, sp = sp }
		fovKick = 14
		VFXKit.speedLines(Color3.fromRGB(255, 220, 236), 0.25, 0.6)
	elseif kind == "WallSplat" then
		-- confirmacao do servidor: se o cliente ja previu a batida, so ajusta a duracao (arvore que cai solta antes)
		local dur = tonumber(arg1) or 1.1
		if splat and os.clock() - splat.t0 < 0.7 then
			splat.dur = math.max(os.clock() - splat.t0 + 0.2, math.min(splat.dur, dur))
			thrownUntil = splat.t0 + splat.dur + 0.05
		else
			startSplat(char, root, hum, arg2, dur, nil)
		end
	elseif kind == "GrabRelease" then
		grabHoldUntil = 0
		grabEnemyModel = nil
		hum.PlatformStand = false
	end
end)

local function bindCharacter(character)
	grabHoldUntil = 0
	thrownUntil = 0
	splat = nil
	fovKick = 0
	airFx = nil
	vortex.t = 0
	pcall(function()
		RunService:UnbindFromRenderStep("SplatCam")
	end)
	if throwFx and throwFx.blur then
		throwFx.blur:Destroy()
	end
	throwFx = nil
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
			local signal = ReplicatedStorage:FindFirstChild("LocalVFXSignal")
			if signal and signal:IsA("BindableEvent") then
				signal:Fire("PlayerJump", character:GetPivot().Position)
			end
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
	-- camera do arremesso
	if throwFx then
		local t = now - throwFx.t0
		local live = now < throwFx.untilT
		-- batida prevista no proprio cliente: freada brusca ou ricochete durante o voo = prega na hora do contato
		if live and not splat and t > 0.06 then
			local vel = Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z)
			local lv = throwFx.lastV
			local braked = lv and lv.Magnitude > 30 and (vel.Magnitude < lv.Magnitude * 0.45 or vel:Dot(lv) < 0)
			local wallHit = nil
			if braked then
				splatRay.FilterDescendantsInstances = { char, Workspace:FindFirstChild("DreamcoreRPGEnemies") or char }
				wallHit = Workspace:Raycast(throwFx.lastP - lv.Unit, lv.Unit * 8, splatRay)
			end
			if wallHit and math.abs(wallHit.Normal.Y) < 0.65 then
				startSplat(char, root, hum, lv, 1.15, throwFx.lastP)
				live = false
			else
				throwFx.lastV = vel
				throwFx.lastP = root.Position
			end
		end
		if live and now > throwFx.nextLines then
			throwFx.nextLines = now + 0.12
			VFXKit.speedLines(Color3.fromRGB(255, 236, 246), 0.22, 0.5)
		end
		fovKick = if live then 26 * math.clamp(t / 0.12, 0, 1) else 0
		-- voo quase reto ate a arvore: anula a gravidade durante o tempo previsto de voo
		if live and throwFx.flightT and t < throwFx.flightT + 0.12 then
			root.AssemblyLinearVelocity += Vector3.new(0, Workspace.Gravity * stepDt * 0.92, 0)
		end
		if throwFx.blur then
			throwFx.blur.Size = if live then 7 * math.clamp(t / 0.1, 0, 1) else math.max(0, throwFx.blur.Size - stepDt * 60)
			if not live and throwFx.blur.Size <= 0 then
				throwFx.blur:Destroy()
				throwFx = nil
			end
		elseif not live then
			throwFx = nil
		end
	end
	-- wall splat: hit-stop cravado no tronco, segura, escorrega pela casca e desaba no pe da arvore
	if splat then
		local t = now - splat.t0
		local n = splat.n
		local P
		local lean = 0
		if t < 0.14 then
			-- afundado na casca e voltando (o tronco cede e devolve)
			P = splat.pin - n * 0.35 * (1 - t / 0.14)
			fovKick = -12 * (1 - t / 0.14)
		elseif t < 0.5 then
			P = splat.pin - Vector3.new(0, (t - 0.14) * 0.9, 0)
			fovKick = 0
		else
			local q = math.clamp((t - 0.5) / math.max(0.1, splat.dur - 0.5), 0, 1)
			local y0 = splat.pin.Y - 0.32
			local y = y0 + (splat.floorY - y0) * (q * q)
			P = Vector3.new(splat.pin.X, math.max(y, splat.floorY), splat.pin.Z) + n * 0.4 * q
			lean = q
		end
		-- costas no tronco, olhando para fora; desaba inclinando para frente
		root.CFrame = CFrame.lookAt(P, P + n) * CFrame.Angles(-math.rad(25) * lean, 0, 0)
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		hum.PlatformStand = true
		if t >= splat.dur then
			splat = nil
			thrownUntil = 0
		end
	end
	-- Execucao Aerea: pausa no topo da subida; queda cravada ate o chao e corpo largado no impacto
	if airFx then
		local t = now - airFx.t0
		if airFx.mode == "launch" then
			local vy = root.AssemblyLinearVelocity.Y
			if vy < 10 and t < 0.9 then
				-- flutua no topo (gravidade quase anulada): o golpe de cima chega com o corpo ainda no ar
				root.AssemblyLinearVelocity += Vector3.new(0, Workspace.Gravity * stepDt * 0.85, 0)
			end
			if t > 1.2 then
				airFx = nil
			end
		elseif airFx.mode == "slam" then
			local tg = airFx.target
			local d = tg + Vector3.new(0, 2.5, 0) - root.Position
			if not airFx.landed and (d.Y > -0.5 or t > 0.6) then
				-- chegou: corpo largado de bruços no fundo da cratera
				airFx.landed = now
				root.AssemblyLinearVelocity = Vector3.zero
				thrownUntil = now + 0.85
			elseif not airFx.landed then
				root.AssemblyLinearVelocity = if d.Magnitude > 0.1 then d.Unit * airFx.sp else Vector3.zero
			end
			if airFx.landed then
				local lt = now - airFx.landed
				local lay = CFrame.new(root.Position.X, tg.Y + 1.1, root.Position.Z) * CFrame.Angles(0, select(2, root.CFrame:ToOrientation()), 0) * CFrame.Angles(-math.rad(85), 0, 0)
				if lt < 0.7 then
					root.CFrame = lay
					root.AssemblyLinearVelocity = Vector3.zero
					root.AssemblyAngularVelocity = Vector3.zero
				end
				fovKick = 0
				if lt > 0.9 then
					airFx = nil
				end
			end
		end
	end
	-- Tornado de Petalas: puxao em espiral (correr/dash escapa); quem foi capturado gira dentro do funil
	if now > vortex.scanAt then
		vortex.scanAt = now + 0.2
		table.clear(vortex.list)
		local ef = Workspace:FindFirstChild("DreamcoreRPGEnemies")
		local sNow = Workspace:GetServerTimeNow()
		if ef then
			for _, m in ipairs(ef:GetChildren()) do
				if (tonumber(m:GetAttribute("VortexUntil")) or 0) > sNow and typeof(m:GetAttribute("VortexPos")) == "Vector3" then
					table.insert(vortex.list, m)
				end
			end
		end
	end
	local carryBy = char:GetAttribute("VortexCarry")
	if carryBy and #vortex.list > 0 then
		local best, bd = nil, math.huge
		for _, m in ipairs(vortex.list) do
			local c = m:GetAttribute("VortexPos")
			if typeof(c) == "Vector3" and m.Name == carryBy and (c - root.Position).Magnitude < bd then
				best, bd = m, (c - root.Position).Magnitude
			end
		end
		if best then
			local c = best:GetAttribute("VortexPos")
			local lift = tonumber(best:GetAttribute("VortexLift")) or 10
			vortex.t += stepDt
			local vt = vortex.t
			vortex.ang += stepDt * (4.2 + 2.2 * math.min(1, vt))
			local h = lift * (1 - (1 - math.min(1, vt / 0.9)) ^ 2) + 1.2 * math.sin(vt * 3.1)
			local rr = 2.6 + 0.7 * math.sin(vt * 2.3)
			local a = vortex.ang
			local P = c + Vector3.new(math.cos(a) * rr, 3 + h, math.sin(a) * rr)
			root.CFrame = CFrame.new(P) * CFrame.Angles(0, -a * 1.6, 0) * CFrame.Angles(math.rad(22) * math.sin(vt * 5), 0, math.rad(38))
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
			hum.PlatformStand = true
			thrownUntil = math.max(thrownUntil, now + 0.35)
			fovKick = 9
			if math.floor(vt * 8) ~= math.floor((vt - stepDt) * 8) then
				VFXKit.shake(0.35, 10)
			end
		end
	else
		vortex.t = 0
		if not splat and not airFx and now >= grabHoldUntil then
			for _, m in ipairs(vortex.list) do
				local c = m:GetAttribute("VortexPos")
				local pr = tonumber(m:GetAttribute("VortexPullR")) or 30
				local ps = tonumber(m:GetAttribute("VortexPull")) or 13
				if typeof(c) == "Vector3" then
					local to = Vector3.new(c.X - root.Position.X, 0, c.Z - root.Position.Z)
					local dd = to.Magnitude
					if dd < pr and dd > 0.5 then
						local k = (1 - dd / pr) ^ 0.45
						local inward = to.Unit
						local tang = Vector3.new(-inward.Z, 0, inward.X)
						root.CFrame += (inward * ps * k + tang * ps * 0.55 * k) * stepDt
					end
				end
			end
		end
	end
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
		local baseFov = if isSprinting and moving then 76 elseif lockedEnemyModel then 73 else 70
		local exit = math.clamp((dashActiveUntil-now)/.065,0,1)
		if localPlayer:GetAttribute("Flying") then baseFov+=8*math.clamp(((localPlayer:GetAttribute("AirBoostUntil") or 0)-Workspace:GetServerTimeNow())/.4,0,1) end
		local targetFov = baseFov+(81-baseFov)*exit*exit*(3-2*exit) + fovKick
		local rate = if exit>0 then 19 elseif now<dashActiveUntil+.24 then 14 elseif fovKick ~= 0 then 22 else 7
		cam.FieldOfView += (targetFov-cam.FieldOfView)*(1-math.exp(-rate*dt))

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
