-- Progressao RPG, Skin obrigatoria Tung Tung Sahur (No 1), Casa de Melhorias e NPC de Missoes.
-- 100% autoritativo no servidor; cria RPGRemotes para comunicacao limpa com cliente PC/Mobile.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CombatConfig = require(ReplicatedStorage:WaitForChild("CombatConfig"))
local StudioAssets = require(ReplicatedStorage:WaitForChild("SakuraMeshes"):WaitForChild("StudioAssets"))

-- Criar pasta central de RemoteEvents
local remotes = ReplicatedStorage:FindFirstChild("RPGRemotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "RPGRemotes"
	remotes.Parent = ReplicatedStorage
end

local function ensureRemote(name)
	local r = remotes:FindFirstChild(name)
	if not r then
		r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = remotes
	end
	return r
end

local CombatAction = ensureRemote("CombatAction")
local CombatVFXEvent = ensureRemote("CombatVFXEvent")
local QuestAction = ensureRemote("QuestAction")
local UpgradeAction = ensureRemote("UpgradeAction")
local AudioStateEvent = ensureRemote("AudioStateEvent")

-- Templates pre-carregados no servidor para o visual do jogador (Tung Tung Sahur + Bastao)
local tungTemplate = StudioAssets.createTemplate("PlayerTungTung")
local clubTemplate = StudioAssets.createTemplate("PlayerWoodClub")

local function applyPlayerStats(player, character)
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	local hpLvl = tonumber(player:GetAttribute("Upgrade_Health")) or 0
	local spdLvl = tonumber(player:GetAttribute("Upgrade_Speed")) or 0
	local newMax = CombatConfig.PLAYER.BaseMaxHealth + hpLvl * CombatConfig.UPGRADES.Health.bonusPerLevel
	local ratio = if hum.MaxHealth > 0 then math.clamp(hum.Health / hum.MaxHealth, 0.2, 1) else 1
	hum.MaxHealth = newMax
	hum.Health = math.max(hum.Health, math.floor(newMax * ratio))
	hum.WalkSpeed = CombatConfig.PLAYER.WalkSpeed + spdLvl * CombatConfig.UPGRADES.Speed.bonusPerLevel
	hum.JumpPower = CombatConfig.PLAYER.JumpPower
	hum.UseJumpPower = true
end

local function equipTungTungAppearance(player, character)
	local root = character:WaitForChild("HumanoidRootPart", 8)
	local hum = character:WaitForChild("Humanoid", 8)
	if not root or not hum then
		return
	end

	-- Esconde o avatar padrao e quaisquer acessorios carregados depois para preservar o Tung Tung Sahur limpo
	local function hideAvatarPart(desc)
		if desc:IsDescendantOf(character:FindFirstChild("TungTungShell") or character) and character:FindFirstChild("TungTungShell") and desc:IsDescendantOf(character.TungTungShell) then
			return
		end
		if desc:IsA("BasePart") and desc ~= root then
			desc.Transparency = 1
			desc.CastShadow = false
		elseif desc:IsA("Decal") or desc:IsA("Texture") then
			desc.Transparency = 1
		elseif desc:IsA("Accessory") then
			for _, p in ipairs(desc:GetDescendants()) do
				if p:IsA("BasePart") then
					p.Transparency = 1
					p.CastShadow = false
				end
			end
		end
	end
	for _, desc in ipairs(character:GetDescendants()) do
		hideAvatarPart(desc)
	end
	character.DescendantAdded:Connect(function(desc)
		task.defer(function()
			if character.Parent then
				hideAvatarPart(desc)
			end
		end)
	end)

	local oldShell = character:FindFirstChild("TungTungShell")
	if oldShell then
		oldShell:Destroy()
	end
	local shell = Instance.new("Folder")
	shell.Name = "TungTungShell"
	shell.Parent = character

	-- Corpo 3D real do Tung Tung Sahur soldado ao HumanoidRootPart com orientacao frontal correta
	local bodyMesh
	if tungTemplate and tungTemplate.template then
		bodyMesh = tungTemplate.template:Clone()
	else
		bodyMesh = Instance.new("Part")
		bodyMesh.Size = Vector3.new(2.2, 5.8, 2.2)
		bodyMesh.Color = Color3.fromRGB(198, 146, 94)
		bodyMesh.Material = Enum.Material.Wood
	end
	bodyMesh.Name = "TungTungBody3D"
	bodyMesh.Anchored = false
	bodyMesh.CanCollide = false
	bodyMesh.CanTouch = false
	bodyMesh.CanQuery = false
	bodyMesh.Massless = true
	bodyMesh.CastShadow = true
	bodyMesh.Size = Vector3.new(3.8, 6.2, 2.2)
	bodyMesh.CFrame = root.CFrame * CFrame.new(0, 0.25, 0) * CFrame.Angles(0, math.pi, 0)
	bodyMesh.Parent = shell

	local bodyMotor = Instance.new("Motor6D")
	bodyMotor.Name = "TungTungRootMotor"
	bodyMotor.Part0 = root
	bodyMotor.Part1 = bodyMesh
	bodyMotor.C0 = CFrame.new(0, 0.25, 0) * CFrame.Angles(0, math.pi, 0)
	bodyMotor.Parent = root

	-- Bastao de madeira polida 3D separado com Motor6D para animacao fluida de combo
	local clubMesh
	if clubTemplate and clubTemplate.template then
		clubMesh = clubTemplate.template:Clone()
	else
		clubMesh = Instance.new("Part")
		clubMesh.Size = Vector3.new(0.55, 4.4, 0.55)
		clubMesh.Color = Color3.fromRGB(142, 92, 56)
		clubMesh.Material = Enum.Material.Wood
	end
	clubMesh.Name = "TungTungWeapon3D"
	clubMesh.Anchored = false
	clubMesh.CanCollide = false
	clubMesh.CanTouch = false
	clubMesh.CanQuery = false
	clubMesh.Massless = true
	clubMesh.CastShadow = true
	clubMesh.Size = Vector3.new(0.65, 0.65, 4.6)
	clubMesh.CFrame = root.CFrame * CFrame.new(2.0, 0.2, -1.2) * CFrame.Angles(math.rad(-25), 0, 0)
	clubMesh.Parent = shell

	local weaponMotor = Instance.new("Motor6D")
	weaponMotor.Name = "WeaponSwingMotor"
	weaponMotor.Part0 = root
	weaponMotor.Part1 = clubMesh
	weaponMotor.C0 = CFrame.new(2.0, 0.1, -0.8) * CFrame.Angles(math.rad(68), math.rad(12), math.rad(-14))
	weaponMotor.Parent = root

	-- Posiciona exatamente na praca central se o mundo ja estiver pronto
	local spawnPos = CombatConfig.SPAWN_POS
	task.defer(function()
		if character.Parent and root.Parent then
			character:PivotTo(CFrame.lookAt(spawnPos, CombatConfig.GIANT_TREE_POS + Vector3.new(0, 4, 0)))
		end
	end)

	player:SetAttribute("PlayerCharacterIdentity", "TungTungSahur_N1")
	applyPlayerStats(player, character)
end

local function initPlayerData(player)
	player:SetAttribute("Essence", 60) -- Essencia inicial modesta para experimentar progressao
	player:SetAttribute("Upgrade_Damage", 0)
	player:SetAttribute("Upgrade_Health", 0)
	player:SetAttribute("Upgrade_Speed", 0)
	player:SetAttribute("Upgrade_Dash", 0)
	player:SetAttribute("ActiveQuestId", 0)
	player:SetAttribute("QuestProgress", 0)
	player:SetAttribute("CompletedQuests", 0)
	player:SetAttribute("ComboStep", 0)

	player.CharacterAdded:Connect(function(character)
		task.spawn(function()
			equipTungTungAppearance(player, character)
		end)
	end)
	if player.Character then
		task.spawn(function()
			equipTungTungAppearance(player, player.Character)
		end)
	end
end

Players.PlayerAdded:Connect(initPlayerData)
for _, p in ipairs(Players:GetPlayers()) do
	initPlayerData(p)
end

-- Casa de Melhorias: validacao autoritativa no servidor
UpgradeAction.OnServerEvent:Connect(function(player, upgradeKey)
	if type(upgradeKey) ~= "string" then
		return
	end
	local spec = CombatConfig.UPGRADES[upgradeKey]
	if not spec then
		return
	end
	local attrName = "Upgrade_" .. upgradeKey
	local curLvl = tonumber(player:GetAttribute(attrName)) or 0
	if curLvl >= spec.maxLevel then
		return
	end
	local cost = spec.baseCost + curLvl * spec.costStep
	local essence = tonumber(player:GetAttribute("Essence")) or 0
	if essence < cost then
		return
	end
	player:SetAttribute("Essence", essence - cost)
	player:SetAttribute(attrName, curLvl + 1)
	if player.Character then
		applyPlayerStats(player, player.Character)
		local root = player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			CombatVFXEvent:FireAllClients("UpgradePulse", root.Position, Color3.fromRGB(255, 224, 152), 1.0)
		end
	end
end)

-- NPC Encapuzado de Missoes: aceitar / entregar missao
QuestAction.OnServerEvent:Connect(function(player, action)
	local activeId = tonumber(player:GetAttribute("ActiveQuestId")) or 0
	local completed = tonumber(player:GetAttribute("CompletedQuests")) or 0
	local progress = tonumber(player:GetAttribute("QuestProgress")) or 0

	if action == "AcceptOrTurnIn" then
		if activeId > 0 then
			local q = CombatConfig.QUESTS[activeId]
			if q and progress >= q.required then
				local essence = tonumber(player:GetAttribute("Essence")) or 0
				player:SetAttribute("Essence", essence + q.rewardEssence)
				player:SetAttribute("CompletedQuests", math.max(completed, activeId))
				local nextId = activeId + 1
				if CombatConfig.QUESTS[nextId] then
					player:SetAttribute("ActiveQuestId", nextId)
					player:SetAttribute("QuestProgress", 0)
				else
					player:SetAttribute("ActiveQuestId", 0)
					player:SetAttribute("QuestProgress", 0)
				end
				AudioStateEvent:FireClient(player, "Victory")
				return
			end
		else
			local nextId = completed + 1
			if CombatConfig.QUESTS[nextId] then
				player:SetAttribute("ActiveQuestId", nextId)
				player:SetAttribute("QuestProgress", 0)
			else
				-- Repetivel: desafio do Boss Final
				player:SetAttribute("ActiveQuestId", #CombatConfig.QUESTS)
				player:SetAttribute("QuestProgress", 0)
			end
		end
	end
end)

-- Mantem referencia publica para CombatAction/AudioStateEvent sem warnings
_G.SakuraRPGRemotes = {
	CombatAction = CombatAction,
	CombatVFXEvent = CombatVFXEvent,
	QuestAction = QuestAction,
	UpgradeAction = UpgradeAction,
	AudioStateEvent = AudioStateEvent,
}
