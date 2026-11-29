-- Movimentacao fluida (Corrida, Salto Duplo, Dash), animacao procedural do Tung Tung Sahur,
-- controles PC + Mobile limpos, Boss Bar, Casa de Melhorias e Painel de Missoes do NPC.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local CombatConfig = require(ReplicatedStorage:WaitForChild("CombatConfig"))
local remotes = ReplicatedStorage:WaitForChild("RPGRemotes", 20)
local CombatAction = remotes:WaitForChild("CombatAction")
local QuestAction = remotes:WaitForChild("QuestAction")
local UpgradeAction = remotes:WaitForChild("UpgradeAction")

-- Estado local de movimentacao e animacao
local isSprinting = false
local canDoubleJump = false
local jumpCount = 0
local lastDashAt = 0
local lastAttackAt = 0
local lastSpecialAt = 0
local swingAnimTimer = 0
local swingComboIdx = 1
local dashActiveUntil = 0

local function getDashCooldown()
	local lvl = tonumber(localPlayer:GetAttribute("Upgrade_Dash")) or 0
	return math.max(0.65, CombatConfig.PLAYER.DashCooldown - lvl * CombatConfig.UPGRADES.Dash.bonusPerLevel)
end

local function getBaseSpeed()
	local lvl = tonumber(localPlayer:GetAttribute("Upgrade_Speed")) or 0
	local bonus = lvl * CombatConfig.UPGRADES.Speed.bonusPerLevel
	return CombatConfig.PLAYER.WalkSpeed + bonus, CombatConfig.PLAYER.RunSpeed + bonus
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
	CombatAction:FireServer("Dash")

	local moveDir = hum.MoveDirection
	local dashDir = if moveDir.Magnitude > 0.1 then moveDir.Unit else Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
	local att = root:FindFirstChild("DashAttach") or Instance.new("Attachment")
	att.Name = "DashAttach"
	att.Parent = root

	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.MaxForce = 65000
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
	lv.LineDirection = dashDir
	lv.LineVelocity = CombatConfig.PLAYER.DashSpeed
	lv.Parent = root
	task.delay(CombatConfig.PLAYER.DashDuration, function()
		if lv and lv.Parent then
			lv:Destroy()
		end
	end)
end

local function triggerAttack()
	local now = os.clock()
	if now - lastAttackAt < CombatConfig.PLAYER.ComboCooldown then
		return
	end
	lastAttackAt = now
	swingAnimTimer = 0.28
	swingComboIdx = (swingComboIdx % 4) + 1
	CombatAction:FireServer("Attack")
end

local function triggerSpecial()
	local now = os.clock()
	if now - lastSpecialAt < CombatConfig.PLAYER.SpecialCooldown then
		return
	end
	lastSpecialAt = now
	swingAnimTimer = 0.42
	swingComboIdx = 4
	CombatAction:FireServer("Special")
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

-- Painel superior esquerdo: Essencia Sakura + Missao Ativa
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

-- Barra de Vida do Mini Boss / Boss Final (topo central)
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

-- Botoes de combate Mobile/PC no canto inferior direito (sem cobrir o centro ou camera)
local controlsHolder = Instance.new("Frame")
controlsHolder.Name = "CombatControls"
controlsHolder.Size = UDim2.fromOffset(220, 165)
controlsHolder.Position = UDim2.new(1, -234, 1, -182)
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
	b.TextSize = 13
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

actionBtn("AttackBtn", "GOLPE\n[F/Click]", UDim2.fromOffset(78, 78), UDim2.fromOffset(132, 74), Color3.fromRGB(196, 62, 134), triggerAttack)
actionBtn("DashBtn", "DASH\n[Q]", UDim2.fromOffset(62, 62), UDim2.fromOffset(60, 92), Color3.fromRGB(98, 78, 178), triggerDash)
actionBtn("SpecialBtn", "FLORADA\n[E]", UDim2.fromOffset(64, 64), UDim2.fromOffset(138, 4), Color3.fromRGB(224, 96, 172), triggerSpecial)
local runBtn = actionBtn("RunBtn", "CORRER\n[Shift]", UDim2.fromOffset(58, 58), UDim2.fromOffset(64, 18), Color3.fromRGB(64, 118, 132), function()
	isSprinting = not isSprinting
end)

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
local orderKeys = { "Damage", "Health", "Speed", "Dash" }
for idx, key in ipairs(orderKeys) do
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

-- Entradas PC (Shift correr, Q/Ctrl Dash, F/Click Golpe, E Especial, Space Salto Duplo)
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

-- Loop suave de movimentacao, FOV, animacao procedural do Tung Tung Sahur e HUD
local uiAcc = 0
local clock = 0
RunService.RenderStepped:Connect(function(dt)
	clock += dt
	uiAcc += dt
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

	local walkSpd, runSpd = getBaseSpeed()
	local moving = hum.MoveDirection.Magnitude > 0.1
	local targetSpd = if isSprinting and moving then runSpd else walkSpd
	hum.WalkSpeed += (targetSpd - hum.WalkSpeed) * math.clamp(dt * 8, 0, 1)
	runBtn.BackgroundColor3 = if isSprinting then Color3.fromRGB(118, 214, 210) else Color3.fromRGB(64, 118, 132)

	local cam = Workspace.CurrentCamera
	if cam then
		local targetFov = if os.clock() < dashActiveUntil then 84 elseif isSprinting and moving then 76 else 70
		cam.FieldOfView += (targetFov - cam.FieldOfView) * math.clamp(dt * 7, 0, 1)
	end

	-- Animacao fluida do corpo e do bastao do Tung Tung Sahur
	local bodyMotor = root:FindFirstChild("TungTungRootMotor")
	local weaponMotor = root:FindFirstChild("WeaponSwingMotor")
	local speedNorm = math.clamp(Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z).Magnitude / 26, 0, 1)

	if bodyMotor and bodyMotor:IsA("Motor6D") then
		local strideBob = if moving then math.abs(math.sin(clock * (if isSprinting then 13 else 9))) * 0.35 * speedNorm else math.sin(clock * 2.5) * 0.06
		local lean = if os.clock() < dashActiveUntil then math.rad(24) elseif moving then math.rad(12 * speedNorm) else 0
		local sway = if moving then math.sin(clock * 10) * 0.08 * speedNorm else 0
		bodyMotor.C0 = CFrame.new(0, 0.25 + strideBob, 0) * CFrame.Angles(-lean, math.pi, sway)
	end

	if weaponMotor and weaponMotor:IsA("Motor6D") then
		if swingAnimTimer > 0 then
			swingAnimTimer = math.max(0, swingAnimTimer - dt)
			local p = 1 - (swingAnimTimer / 0.28)
			local arc = math.sin(math.clamp(p, 0, 1) * math.pi)
			local dir = if swingComboIdx % 2 == 0 then 1 else -1
			weaponMotor.C0 = CFrame.new(1.8 - arc * 1.4, 0.2 + arc * 0.5, -1.6 - arc * 1.4)
				* CFrame.Angles(math.rad(68 - arc * 110), math.rad(dir * (18 + arc * 95)), math.rad(-14 + arc * 55 * dir))
		else
			local idleWave = math.sin(clock * 3.2) * 0.08
			weaponMotor.C0 = CFrame.new(2.0, 0.1 + idleWave, -0.8) * CFrame.Angles(math.rad(68), math.rad(12), math.rad(-14 + idleWave * 6))
		end
	end
end)
