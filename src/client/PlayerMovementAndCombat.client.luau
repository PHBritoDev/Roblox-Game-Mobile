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

local isSprinting = false
local canDoubleJump = false
local jumpCount = 0
local lastDashAt = 0
local lastAttackAt = 0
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

local function getDashCooldown()
	local lvl = tonumber(localPlayer:GetAttribute("Upgrade_Dash")) or 0
	return math.max(0.65, CombatConfig.PLAYER.DashCooldown - lvl * CombatConfig.UPGRADES.Dash.bonusPerLevel)
end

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
	local shell = char and char:FindFirstChild("TungTungShell")
	local w = shell and shell:FindFirstChild("TungTungWeapon3D")
	local tr = w and w:FindFirstChild("WeaponMotionTrail")
	if tr and tr:IsA("Trail") then
		tr.Enabled = enabled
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
	if not root or not hum or hum.Health <= 0 then
		return
	end
	lastDashAt = now
	dashActiveUntil = now + CombatConfig.PLAYER.DashDuration

	local moveDir = hum.MoveDirection
	local dashDir = if moveDir.Magnitude > 0.1 then moveDir.Unit else getCombatAimDir(root)
	root.CFrame = CFrame.lookAt(root.Position, root.Position + dashDir)
	applyDirectionalImpulse(root, dashDir, CombatConfig.PLAYER.DashSpeed, CombatConfig.PLAYER.DashDuration)
	CombatAction:FireServer("Dash", dashDir)
end

local function triggerAttack()
	local now = os.clock()
	if now - lastAttackAt < CombatConfig.PLAYER.ComboCooldown then
		return
	end
	local char = localPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		return
	end

	if now - lastAttackAt > 1.35 then
		swingComboIdx = 1
	else
		swingComboIdx = (swingComboIdx % 4) + 1
	end
	lastAttackAt = now
	swingIsSpecial = false
	swingAnimDuration = if swingComboIdx == 4 then 0.36 else 0.27
	swingAnimTimer = swingAnimDuration
	swingRecoverTimer = 0.18

	local aimDir = getCombatAimDir(root)
	root.CFrame = CFrame.lookAt(root.Position, root.Position + aimDir)
	-- Avanco direcional progressivo por golpe do combo (sem executar a sequencia parado no mesmo lugar!)
	local lungeSpd = ({ 20, 23, 28, 34 })[swingComboIdx] or 22
	applyDirectionalImpulse(root, aimDir, lungeSpd, 0.11)
	if swingComboIdx == 4 then
		cameraShakeAmp = math.max(cameraShakeAmp, 0.45)
	end

	CombatAction:FireServer("Attack", aimDir)
end

local function triggerSpecial()
	local now = os.clock()
	if now - lastSpecialAt < CombatConfig.PLAYER.SpecialCooldown then
		return
	end
	local char = localPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		return
	end
	lastSpecialAt = now
	swingIsSpecial = true
	swingComboIdx = 5
	swingAnimDuration = 0.44
	swingAnimTimer = swingAnimDuration
	swingRecoverTimer = 0.22

	local aimDir = getCombatAimDir(root)
	root.CFrame = CFrame.lookAt(root.Position, root.Position + aimDir)
	applyDirectionalImpulse(root, aimDir, 30, 0.14)
	cameraShakeAmp = math.max(cameraShakeAmp, 0.72)
	CombatAction:FireServer("Special", aimDir)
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
actionBtn("SpecialBtn", "FLORADA\n[E]", UDim2.fromOffset(64, 64), UDim2.fromOffset(154, 10), Color3.fromRGB(224, 96, 172), triggerSpecial)
local runBtn = actionBtn("RunBtn", "CORRER\n[Shift]", UDim2.fromOffset(56, 56), UDim2.fromOffset(82, 26), Color3.fromRGB(64, 118, 132), function()
	isSprinting = not isSprinting
end)
local lockBtn = actionBtn("LockBtn", "FOCO\n[Tab]", UDim2.fromOffset(56, 56), UDim2.fromOffset(10, 106), Color3.fromRGB(132, 68, 152), toggleLockOn)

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
	elseif input.KeyCode == Enum.KeyCode.E then
		triggerSpecial()
	elseif input.KeyCode == Enum.KeyCode.Tab or input.UserInputType == Enum.UserInputType.MouseButton3 then
		toggleLockOn()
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

local function bindCharacter(character)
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
	hum.WalkSpeed += (targetSpd - hum.WalkSpeed) * math.clamp(stepDt * 8, 0, 1)
	runBtn.BackgroundColor3 = if isSprinting then Color3.fromRGB(118, 214, 210) else Color3.fromRGB(64, 118, 132)

	-- Atualiza estado de animacao para o CharacterAnimator.client.luau
	char:SetAttribute("ClientIsSprinting", isSprinting)
	local trailOn = false
	if now < dashActiveUntil then
		char:SetAttribute("ClientAnimState", "Dash")
		char:SetAttribute("ClientAnimAlpha", 0.5)
		trailOn = true
	elseif swingAnimTimer > 0 then
		swingAnimTimer = math.max(0, swingAnimTimer - stepDt)
		local alpha = 1 - (swingAnimTimer / math.max(0.01, swingAnimDuration))
		char:SetAttribute("ClientAnimState", if swingIsSpecial then "Special" else "Strike")
		char:SetAttribute("ClientComboStep", swingComboIdx)
		char:SetAttribute("ClientAnimAlpha", alpha)
		trailOn = true
	elseif swingRecoverTimer > 0 then
		swingRecoverTimer = math.max(0, swingRecoverTimer - stepDt)
		char:SetAttribute("ClientAnimState", "Recover")
		char:SetAttribute("ClientAnimAlpha", 1 - (swingRecoverTimer / 0.20))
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

		-- Camera RPG suave com foco opcional (sem sequestrar controle manual e sem virar de repente!)
		if lockedEnemyModel and cam.CameraType == Enum.CameraType.Custom then
			local tRoot = lockedEnemyModel:FindFirstChild("HumanoidRootPart")
			if tRoot then
				char:SetAttribute("FocusTargetPos", tRoot.Position)
				local toTarget = tRoot.Position - root.Position
				local flat = Vector3.new(toTarget.X, 0, toTarget.Z)
				if flat.Magnitude > 2.0 then
					local flatDir = flat.Unit
					local rightVec = flatDir:Cross(Vector3.new(0, 1, 0)).Unit
					-- Enquadra jogador + alvo com leve deslocamento sobre o ombro e ajuste para combate aereo
					local midLook = root.Position:Lerp(tRoot.Position, 0.56) + Vector3.new(0, 2.2, 0)
					local desiredCamPos = root.Position - flatDir * 15.5 + rightVec * 2.8 + Vector3.new(0, 6.2 + math.clamp(toTarget.Y * 0.15, -1.5, 4.5), 0)

					-- Anti-clipping contra terreno e arvores
					local worldFolder = Workspace:FindFirstChild("DreamcoreGenerated")
					camClipParams.FilterDescendantsInstances = if worldFolder then { Workspace.Terrain, worldFolder } else { Workspace.Terrain }
					local rayOrigin = root.Position + Vector3.new(0, 3.0, 0)
					local rayHit = Workspace:Raycast(rayOrigin, desiredCamPos - rayOrigin, camClipParams)
					if rayHit then
						desiredCamPos = rayHit.Position - (desiredCamPos - rayOrigin).Unit * 1.4
					end

					local desiredCF = CFrame.lookAt(desiredCamPos, midLook)
					cam.CFrame = cam.CFrame:Lerp(desiredCF, math.clamp(stepDt * 5.8, 0, 1))
				end
			end
		else
			char:SetAttribute("FocusTargetPos", nil)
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
