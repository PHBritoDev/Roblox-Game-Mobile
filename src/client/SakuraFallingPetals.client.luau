-- Animacao fluida de petalas Sakura 3D esculpidas no Blender caindo e rodopiando ao vento.
-- Opera 100% no cliente a 30 Hz com pool fixo (64 petalas), zero fisica e zero trafego de rede.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local SakuraMeshes = require(ReplicatedStorage:WaitForChild("SakuraMeshes"))

local oldFolder = Workspace:FindFirstChild("DreamcoreLocalFallingPetals")
if oldFolder then
	oldFolder:Destroy()
end

local folder = Instance.new("Folder")
folder.Name = "DreamcoreLocalFallingPetals"
folder.Parent = Workspace

local PLAYER_PETALS = 64
local HERO_PETALS = 20
local TOTAL_PETALS = PLAYER_PETALS + HERO_PETALS
local UPDATE_INTERVAL = 0.033 -- 30 Hz suave para queda e rodopio organico
local HERO_CENTER = Vector3.new(0, 32, -54)

local PETAL_COLORS = {
	Color3.fromRGB(255, 224, 240),
	Color3.fromRGB(255, 192, 224),
	Color3.fromRGB(246, 152, 204),
	Color3.fromRGB(238, 178, 236),
}

local okPetal, petalSpec = pcall(function()
	return SakuraMeshes.createTemplate("SakuraPetal3D", Enum.Material.SmoothPlastic, true)
end)
if not okPetal then
	petalSpec = nil
end
localPlayer:SetAttribute("FallingPetalsUsingBlenderMesh", petalSpec ~= nil and petalSpec.template ~= nil)
local rng = Random.new(20261128)

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = { Workspace.Terrain }
groundParams.IgnoreWater = false

local function sampleGroundY(x, z)
	local hit = Workspace:Raycast(Vector3.new(x, 75, z), Vector3.new(0, -140, 0), groundParams)
	if hit then
		return hit.Position.Y
	end
	return 0
end

local petals = table.create(TOTAL_PETALS)
for i = 1, TOTAL_PETALS do
	local mesh
	if petalSpec and petalSpec.template then
		mesh = petalSpec.template:Clone()
	else
		mesh = Instance.new("Part")
		mesh.Size = Vector3.new(0.4, 0.08, 0.55)
		mesh.Anchored = true
		mesh.CanCollide = false
		mesh.CanTouch = false
		mesh.CanQuery = false
	end
	mesh.Name = "Petala3D_" .. i
	mesh.CastShadow = false
	mesh.Color = PETAL_COLORS[(i % #PETAL_COLORS) + 1]
	mesh.Transparency = 1
	local sc = rng:NextNumber(0.85, 1.45)
	if petalSpec then
		mesh.Size = petalSpec.size * sc
	end
	mesh.Parent = folder

	petals[i] = {
		mesh = mesh,
		zone = if i <= PLAYER_PETALS then "player" else "hero",
		pos = Vector3.new(0, -500, 0),
		groundY = 0,
		fallSpeed = rng:NextNumber(2.3, 4.1),
		swayAmp = rng:NextNumber(1.6, 3.8),
		swayFreq = rng:NextNumber(1.4, 2.6),
		phase = rng:NextNumber(0, math.pi * 2),
		spin = Vector3.new(rng:NextNumber(-2.6, 2.6), rng:NextNumber(-3.2, 3.2), rng:NextNumber(-2.2, 2.2)),
		rot = Vector3.new(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28)),
		state = "spawn",
		restTimer = 0,
		age = rng:NextNumber(0, 4),
	}
end

localPlayer:SetAttribute("FallingPetalsPoolSize", TOTAL_PETALS)

local function respawnPetal(p, focusPos, initialScatter)
	local ox, oz, oy
	if p.zone == "hero" then
		local ang = rng:NextNumber(0, math.pi * 2)
		local rad = rng:NextNumber(6, 46)
		ox = HERO_CENTER.X + math.cos(ang) * rad
		oz = HERO_CENTER.Z + math.sin(ang) * rad
		oy = if initialScatter then rng:NextNumber(6, 52) else rng:NextNumber(26, 56)
	else
		local ang = rng:NextNumber(0, math.pi * 2)
		local rad = rng:NextNumber(3, 58)
		ox = focusPos.X + math.cos(ang) * rad
		oz = focusPos.Z + math.sin(ang) * rad
		oy = if initialScatter then (focusPos.Y + rng:NextNumber(2, 26)) else (focusPos.Y + rng:NextNumber(16, 30))
	end
	p.groundY = sampleGroundY(ox, oz)
	p.pos = Vector3.new(ox, math.max(p.groundY + 1.5, oy), oz)
	p.state = "fall"
	p.age = 0
	p.restTimer = 0
end

local clock = 0
local elapsed = 0
local seeded = false

local function stepPetals(dt)
	clock += dt
	if localPlayer:GetAttribute("ClientRegion") then
		if folder.Parent then folder.Parent = nil end
		return
	elseif not folder.Parent then
		folder.Parent = Workspace
	end
	if ReplicatedStorage:GetAttribute("ForestState") ~= "Ready" then
		return
	end
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local focusPos = if root then root.Position else Vector3.new(0, 3, 8)

	if not seeded then
		seeded = true
		for _, p in ipairs(petals) do
			respawnPetal(p, focusPos, true)
		end
	end

	local wind = Workspace.GlobalWind
	local windDrift = Vector3.new(wind.X * 0.42, 0, wind.Z * 0.42)

	for _, p in ipairs(petals) do
		if p.zone == "hero" and (focusPos - HERO_CENTER).Magnitude > 290 then
			p.mesh.Transparency = 1
			continue
		end

		p.age += dt
		if p.state == "fall" then
			local flutterX = math.cos(clock * p.swayFreq + p.phase) * p.swayAmp
			local flutterZ = math.sin(clock * (p.swayFreq * 0.85) + p.phase * 1.3) * (p.swayAmp * 0.75)
			local dx = (windDrift.X + flutterX) * dt
			local dz = (windDrift.Z + flutterZ) * dt
			local dy = -p.fallSpeed * dt
			p.pos = p.pos + Vector3.new(dx, dy, dz)

			local bank = math.sin(clock * p.swayFreq + p.phase) * 0.55
			p.rot = p.rot + p.spin * dt
			local cf = CFrame.new(p.pos) * CFrame.Angles(p.rot.X + bank * 0.4, p.rot.Y, p.rot.Z + bank)
			p.mesh.CFrame = cf

			local fadeIn = math.clamp(p.age / 0.55, 0, 1)
			p.mesh.Transparency = 1 - 0.92 * fadeIn

			if p.pos.Y <= p.groundY + 0.08 then
				p.pos = Vector3.new(p.pos.X, p.groundY + 0.08, p.pos.Z)
				p.state = "rest"
				p.restTimer = 0
				p.mesh.CFrame = CFrame.new(p.pos) * CFrame.Angles(0, p.rot.Y, 0.08)
			elseif (p.zone == "player" and (Vector3.new(p.pos.X, focusPos.Y, p.pos.Z) - focusPos).Magnitude > 78) then
				respawnPetal(p, focusPos, false)
			end
		else
			p.restTimer += dt
			local fadeOut = math.clamp(1 - p.restTimer / 1.1, 0, 1)
			p.mesh.Transparency = 1 - 0.92 * fadeOut
			if p.restTimer >= 1.1 then
				respawnPetal(p, focusPos, false)
			end
		end
	end
end

local conn = RunService.Heartbeat:Connect(function(dt)
	elapsed += math.min(dt, 0.08)
	if elapsed < UPDATE_INTERVAL then
		return
	end
	local stepDt = elapsed
	elapsed = 0
	stepPetals(stepDt)
end)

script.Destroying:Connect(function()
	conn:Disconnect()
	folder:Destroy()
end)
