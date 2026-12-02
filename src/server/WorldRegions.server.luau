-- V42: constroi as regioes de mundo aberto (Mundo II+) depois que a Floresta Sakura fica pronta,
-- cria os portais de viagem e cuida de dano de lava e ponto de renascimento por regiao.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local WorldRegions = require(ReplicatedStorage:WaitForChild("WorldRegions"))
local regionsFolder = script.Parent:WaitForChild("Regions")
local Kit = require(regionsFolder:WaitForChild("RegionKit"))
local LavaRegion = require(regionsFolder:WaitForChild("LavaRegion"))
local InfernoRegion = require(regionsFolder:WaitForChild("InfernoRegion"))
local SkyRegion = require(regionsFolder:WaitForChild("SkyRegion"))

local BUILDERS = {
	Lava = LavaRegion,
	Inferno = InfernoRegion,
	Sky = SkyRegion,
}

local function setStage(s)
	ReplicatedStorage:SetAttribute("RegionBuildStage", s)
end

-- Espera a floresta (o jogador ja entra e joga enquanto as regioes sao geradas em segundo plano)
local deadline = os.clock() + 120
while ReplicatedStorage:GetAttribute("ForestState") ~= "Ready" and os.clock() < deadline do
	task.wait(0.5)
end

local old = Workspace:FindFirstChild("DreamcoreRegions")
if old then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "DreamcoreRegions"
folder.Parent = Workspace

---------------------------------------------------------------------------
-- Viagem entre mundos
---------------------------------------------------------------------------
local busy = {}

local function travel(player, target)
	if busy[player] then
		return
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum or hum.Health <= 0 then
		return
	end
	local dest, spawnPart
	if target == "Sakura" then
		local sp = Workspace:FindFirstChild("Nascimento Dreamcore", true)
		dest = (sp and sp.Position or Vector3.new(0, 2, 10)) + Vector3.new(0, 4, 0)
		player.RespawnLocation = nil
		player:SetAttribute("CurrentRegion", "Sakura")
	else
		local region = WorldRegions.BY_ID[target]
		if not region or ReplicatedStorage:GetAttribute("RegionState_" .. target) ~= "Ready" then
			return
		end
		spawnPart = region.spawnPart
		dest = spawnPart.Position + Vector3.new(0, 4, 0)
		player.RespawnLocation = spawnPart
		player:SetAttribute("CurrentRegion", target)
	end
	busy[player] = true
	player:SetAttribute("Travelling", true)
	task.wait(0.55) -- tempo do fade no cliente
	pcall(function()
		player:RequestStreamAroundAsync(dest, 8)
	end)
	if char.Parent then
		char:PivotTo(CFrame.new(dest) * CFrame.Angles(0, if target == "Sakura" then 0 else math.pi, 0))
		hrp.AssemblyLinearVelocity = Vector3.zero
	end
	task.wait(0.6)
	player:SetAttribute("Travelling", false)
	busy[player] = nil
end

local function attachPrompt(part, target, text)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = text
	prompt.ObjectText = "Portal dos Mundos"
	prompt.HoldDuration = 0.6
	prompt.MaxActivationDistance = 16
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	prompt.Triggered:Connect(function(player)
		travel(player, target)
	end)
	return prompt
end

---------------------------------------------------------------------------
-- Dano de lava (servidor autoritativo, leve: 4 Hz por jogador)
---------------------------------------------------------------------------
local lavaParams = RaycastParams.new()
lavaParams.FilterType = Enum.RaycastFilterType.Include
lavaParams.FilterDescendantsInstances = { folder }

task.spawn(function()
	while true do
		task.wait(0.25)
		for _, player in ipairs(Players:GetPlayers()) do
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hrp and hum and hum.Health > 0 and math.abs(hrp.Position.X) + math.abs(hrp.Position.Z) > 2500 then
				local hit = Workspace:Raycast(hrp.Position, Vector3.new(0, -7, 0), lavaParams)
				local dmg = hit and hit.Instance:GetAttribute("LavaDamage")
				if dmg then
					hum:TakeDamage(dmg * 0.25)
					player:SetAttribute("LavaBurnAt", os.clock())
					-- empurrao para cima e para fora: da tempo de reagir, nao prende o jogador
					local v = hrp.AssemblyLinearVelocity
					hrp.AssemblyLinearVelocity = Vector3.new(v.X, math.max(v.Y, 38), v.Z)
				end
			end
		end
	end
end)

-- Queda no mar de nuvens: devolve o jogador a chegada da regiao (sem morte injusta por queda longa)
task.spawn(function()
	while true do
		task.wait(0.3)
		for _, player in ipairs(Players:GetPlayers()) do
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if hrp and not busy[player] then
				local r = WorldRegions.regionAt(hrp.Position)
				if r and r.fallRescueY and r.spawnPart and hrp.Position.Y < r.origin.Y + r.fallRescueY then
					busy[player] = true
					player:SetAttribute("Travelling", true)
					task.wait(0.5)
					char:PivotTo(CFrame.new(r.spawnPart.Position + Vector3.new(0, 4, 0)))
					hrp.AssemblyLinearVelocity = Vector3.zero
					task.wait(0.5)
					player:SetAttribute("Travelling", false)
					busy[player] = nil
				end
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(p)
	busy[p] = nil
end)

---------------------------------------------------------------------------
-- Construcao das regioes (sequencial, em segundo plano)
---------------------------------------------------------------------------
-- Portal da Floresta Sakura (sempre visivel; ativa quando a regiao termina de gerar)
local sakuraPortalFolder = Kit.folder(folder, "Portal da Floresta")
local sp = WorldRegions.SAKURA_PORTAL
local spY = Kit.groundAt(sp.X, sp.Z, 200) or 0
local _, sakuraVeil = LavaRegion.portalRing(CFrame.new(sp.X, spY, sp.Z) * CFrame.Angles(0, math.rad(-35), 0), sakuraPortalFolder, Color3.fromRGB(255, 120, 40), "Portal para Terras de Ignivar")
local sakuraPrompt = attachPrompt(sakuraVeil, "Lava", "Viajar: Terras de Ignivar")
sakuraPrompt.Enabled = false

for _, region in ipairs(WorldRegions.LIST) do
	local builder = BUILDERS[region.id]
	if builder then
		ReplicatedStorage:SetAttribute("RegionState_" .. region.id, "Building")
		local t0 = os.clock()
		local ok, err = pcall(builder.build, region, folder, setStage)
		if ok then
			if region.returnPortal then
				attachPrompt(region.returnPortal, "Sakura", "Voltar: Floresta Sakura")
			end
			ReplicatedStorage:SetAttribute("RegionState_" .. region.id, "Ready")
			print(string.format("[Regioes] %s pronta em %.1fs", region.displayName, os.clock() - t0))
			if region.id == "Lava" then
				sakuraPrompt.Enabled = true
			end
			for _, ep in ipairs(WorldRegions.EXTRA_PORTALS or {}) do
				local host = WorldRegions.BY_ID[ep.region]
				local targetRegion = WorldRegions.BY_ID[ep.target]
				-- o portal nasce na regiao de origem assim que o destino termina de gerar
				if host and targetRegion and ep.target == region.id and ReplicatedStorage:GetAttribute("RegionState_" .. ep.region) == "Ready" then
					local p = host.origin + ep.at
					local py = Kit.groundAt(p.X, p.Z) or 0
					local _, veil = LavaRegion.portalRing(CFrame.new(p.X, py, p.Z) * CFrame.Angles(0, math.rad(-30), 0), folder, ep.color, "Portal para " .. targetRegion.displayName)
					attachPrompt(veil, ep.target, ep.label)
				end
			end
		else
			ReplicatedStorage:SetAttribute("RegionState_" .. region.id, "Failed")
			warn("[Regioes] falha ao gerar", region.id, err)
		end
	end
end
setStage("Ready")
ReplicatedStorage:SetAttribute("RegionsReady", true)
