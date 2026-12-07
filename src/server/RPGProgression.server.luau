-- Progressao RPG, Rig Articulado obrigatorio do Tung Tung Sahur (No 1), Casa de Melhorias e NPC de Missoes.
-- Remove 100% dos acessorios/roupas/partes herdadas do avatar padrao (§15.5) e cria Animator no servidor (§15.1).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage:WaitForChild("CombatConfig"))
local CharacterRigBuilder = require(ReplicatedStorage:WaitForChild("CharacterRigBuilder"))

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

local function applyPlayerStats(player, character)
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	local hpLvl = tonumber(player:GetAttribute("Upgrade_Health")) or 0
	local spdLvl = tonumber(player:GetAttribute("Upgrade_Speed")) or 0
	-- evolucao ativa multiplica a vida maxima (Evolutions.LIST[i].hp, publicado pelo servidor em EvoHP)
	local newMax = math.floor((CombatConfig.PLAYER.BaseMaxHealth + hpLvl * CombatConfig.UPGRADES.Health.bonusPerLevel) * (tonumber(player:GetAttribute("EvoHP")) or 1) + 0.5)
	local ratio = if hum.MaxHealth > 0 then math.clamp(hum.Health / hum.MaxHealth, 0.2, 1) else 1
	hum.MaxHealth = newMax
	hum.Health = math.max(hum.Health, math.floor(newMax * ratio))
	hum.WalkSpeed = CombatConfig.PLAYER.WalkSpeed + spdLvl * CombatConfig.UPGRADES.Speed.bonusPerLevel
	hum.JumpPower = CombatConfig.PLAYER.JumpPower
	hum.UseJumpPower = true
end

local function attachWeaponTrail(weaponPart, colA, colB)
	local a0 = Instance.new("Attachment")
	a0.Name = "TrailTip"
	a0.Position = Vector3.new(0, 0, -weaponPart.Size.Z * 0.45)
	a0.Parent = weaponPart
	local a1 = Instance.new("Attachment")
	a1.Name = "TrailBase"
	a1.Position = Vector3.new(0, 0, weaponPart.Size.Z * 0.32)
	a1.Parent = weaponPart

	local trail = Instance.new("Trail")
	trail.Name = "WeaponMotionTrail"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.24
	trail.MinLength = 0.08
	trail.LightEmission = 0.85
	trail.FaceCamera = true
	trail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, colA),
		ColorSequenceKeypoint.new(1, colB),
	})
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.6, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.0),
		NumberSequenceKeypoint.new(1, 0.12),
	})
	trail.Enabled = false
	trail.Parent = weaponPart
end

local function equipTungTungAppearance(player, character)
	local root = character:WaitForChild("HumanoidRootPart", 8)
	local hum = character:WaitForChild("Humanoid", 8)
	if not root or not hum then
		return
	end

	-- Garante Animator criado no servidor desde o inicio (§15.1)
	if not hum:FindFirstChildOfClass("Animator") then
		local animator = Instance.new("Animator")
		animator.Parent = hum
	end

	local oldShell = character:FindFirstChild("TungTungShell")
	if oldShell then
		oldShell:Destroy()
	end
	local shell = Instance.new("Folder")
	shell.Name = "TungTungShell"
	shell.Parent = character

	-- Limpeza completa do avatar padrao (remove acessorios, roupas e oculta partes originais)
	local function sanitizeAvatarDescendant(desc)
		if desc == shell or desc:IsDescendantOf(shell) then
			return
		end
		if desc:IsA("Accessory") or desc:IsA("Clothing") or desc:IsA("ShirtGraphic") or desc:IsA("CharacterMesh") or desc:IsA("BodyColors") then
			pcall(function()
				desc:Destroy()
			end)
			return
		end
		if desc:IsA("BasePart") and desc ~= root then
			desc.Transparency = 1
			desc.CastShadow = false
			desc.CanCollide = false
		elseif desc:IsA("Decal") or desc:IsA("Texture") then
			desc.Transparency = 1
		end
	end

	for _, desc in ipairs(character:GetDescendants()) do
		sanitizeAvatarDescendant(desc)
	end
	character.DescendantAdded:Connect(function(desc)
		task.defer(function()
			if character.Parent and desc.Parent then
				sanitizeAvatarDescendant(desc)
			end
		end)
	end)

	-- Constroi o rig articulado real de 6 membros do Tung Tung Sahur (Head, Torso, Left/Right Arm, Left/Right Leg)
	local rigData = CharacterRigBuilder.buildArticulatedRig("PlayerTungTung", root, shell, 1.0)
	if rigData then
		hum.HipHeight = math.max(1.8, rigData.hipHeight - root.Size.Y * 0.5)
		-- Anexa o bastao de madeira 3D diretamente na mao direita articulada!
		local clubMesh = CharacterRigBuilder.attachWeaponToArm(
			rigData,
			"Right",
			"PlayerWoodClub",
			1.02,
			nil,
			nil
		)
		if clubMesh then
			clubMesh.Name = "TungTungWeapon3D"
			attachWeaponTrail(clubMesh, Color3.fromRGB(255, 224, 152), Color3.fromRGB(255, 134, 206))
		end
	end

	-- Posiciona exatamente na praca central olhando para a Sakura Gigante
	local spawnPos = CombatConfig.SPAWN_POS
	task.defer(function()
		if character.Parent and root.Parent then
			character:PivotTo(CFrame.lookAt(spawnPos, CombatConfig.GIANT_TREE_POS + Vector3.new(0, 4, 0)))
		end
	end)

	player:SetAttribute("PlayerCharacterIdentity", "TungTungSahur_N1_Articulated")
	character:SetAttribute("RigType", "PlayerTungTung")
	applyPlayerStats(player, character)
end

-- Camera/controle: Shift e reservado para Correr (o Shift-Lock padrao fazia o personagem andar de lado).
-- Zoom limitado conforme a escala real do mapa (arvores 34-50 studs, chefe ~15 studs):
-- longe o bastante para ler a luta com o chefe, perto o bastante para nao revelar o mapa inteiro.
local CAMERA_MIN_ZOOM = 8
local CAMERA_MAX_ZOOM = 40
game:GetService("StarterPlayer").EnableMouseLockOption = false
game:GetService("StarterPlayer").CameraMinZoomDistance = CAMERA_MIN_ZOOM
game:GetService("StarterPlayer").CameraMaxZoomDistance = CAMERA_MAX_ZOOM

local function initPlayerData(player)
	player.DevEnableMouseLock = false
	player.CameraMinZoomDistance = CAMERA_MIN_ZOOM
	player.CameraMaxZoomDistance = CAMERA_MAX_ZOOM
	if player:GetAttribute("Essence") == nil then
		player:SetAttribute("Essence", 60) -- o progresso salvo (Progression) pode sobrescrever ao carregar
	end
	player:SetAttribute("Upgrade_Damage", 0)
	player:SetAttribute("Upgrade_Health", 0)
	player:SetAttribute("Upgrade_Speed", 0)
	player:SetAttribute("Upgrade_Dash", 0)
	player:SetAttribute("ActiveQuestId", 0)
	player:SetAttribute("QuestProgress", 0)
	player:SetAttribute("CompletedQuests", 0)
	player:SetAttribute("ComboStep", 0)

	player:GetAttributeChangedSignal("EvoHP"):Connect(function()
		if player.Character then
			applyPlayerStats(player, player.Character)
		end
	end)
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
				player:SetAttribute("ActiveQuestId", #CombatConfig.QUESTS)
				player:SetAttribute("QuestProgress", 0)
			end
		end
	end
end)

_G.SakuraRPGRemotes = {
	CombatAction = CombatAction,
	CombatVFXEvent = CombatVFXEvent,
	QuestAction = QuestAction,
	UpgradeAction = UpgradeAction,
	AudioStateEvent = AudioStateEvent,
}
