-- Passaros mejiro-sakura (V40), somente no cliente: substitui a fauna antiga feita de blocos (coelhos/passaros/borboletas).
-- Modelo autoral do Blender (corpo + duas asas articuladas). Comportamento discreto: pousam nas copas e no chao,
-- saltitam, levantam voo quando o jogador se aproxima e planam em curvas suaves. Nenhum rato/roedor.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SakuraMeshes = require(ReplicatedStorage:WaitForChild("SakuraMeshes"))
local player = Players.LocalPlayer

for _, legacy in ipairs({ "DreamcoreLocalWildlife", "DreamcoreLocalButterflies", "DreamcoreLocalBirds" }) do
	local old = Workspace:FindFirstChild(legacy)
	if old then old:Destroy() end
end
local folder = Instance.new("Folder")
folder.Name = "DreamcoreLocalBirds"
folder.Parent = Workspace

local MAX_BIRDS = 8
local VIEW_RADIUS = 150
local FLEE_RADIUS = 13
local UPDATE_HZ = 30
local BIRD_SCALE = 1.15

local okQ, quality = pcall(function() return UserSettings().GameSettings.SavedQualityLevel.Value end)
quality = if okQ then quality else 0
if quality > 0 and quality <= 3 then
	MAX_BIRDS = 4
end

local bodyTmpl, wingTmpl
local function loadTemplates()
	bodyTmpl = SakuraMeshes.createTemplate("AmbientBirdBody", Enum.Material.SmoothPlastic, false)
	wingTmpl = SakuraMeshes.createTemplate("AmbientBirdWing", Enum.Material.SmoothPlastic, true)
	return bodyTmpl ~= nil and wingTmpl ~= nil
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = { Workspace.Terrain }

local function groundAt(x, z)
	local hit = Workspace:Raycast(Vector3.new(x, 200, z), Vector3.new(0, -400, 0), groundParams)
	return hit and hit.Position or nil
end

-- Pontos de pouso: copas das Sakuras autorais (altura derivada do proprio gerador) e clareiras no chao
local perches = {}
local function collectPerches()
	table.clear(perches)
	local world = Workspace:FindFirstChild("DreamcoreGenerated")
	if not world then return end
	for _, m in ipairs(world:GetDescendants()) do
		if m:IsA("Model") and m:GetAttribute("AuthoredTree") then
			local base = m:GetAttribute("TreeBasePos")
			local s = tonumber(m:GetAttribute("TreeScale")) or 1
			if typeof(base) == "Vector3" and m:GetAttribute("SakuraArchetype") ~= "Horizon" then
				local trunkH = math.clamp(14 * s, 10, 26)
				for k = 1, 2 do
					local a = (k * 2.4) + base.X * 0.01
					local r = 3.5 * s
					table.insert(perches, { pos = base + Vector3.new(math.cos(a) * r, trunkH + 3.5 * s, math.sin(a) * r), kind = "Canopy" })
				end
			end
		end
	end
end

local birds = {}
local rng = Random.new()

local function makeBird()
	local body = bodyTmpl.template:Clone()
	body.Size = bodyTmpl.size * BIRD_SCALE
	body.CastShadow = false
	body.Parent = folder
	local wl = wingTmpl.template:Clone()
	wl.Size = wingTmpl.size * BIRD_SCALE
	wl.CastShadow = false
	wl.Parent = folder
	local wr = wl:Clone()
	wr.Parent = folder
	return {
		body = body, wl = wl, wr = wr,
		pos = Vector3.zero, vel = Vector3.zero, yaw = rng:NextNumber(0, math.pi * 2),
		state = "Perched", timer = rng:NextNumber(1, 4), phase = rng:NextNumber(0, 10),
		from = nil, to = nil, ctrl = nil, t = 0, dur = 1,
		hop = 0,
	}
end

local function pickPerchNear(center, minR, maxR)
	local candidates = {}
	for _, p in ipairs(perches) do
		local d = (Vector3.new(p.pos.X, 0, p.pos.Z) - Vector3.new(center.X, 0, center.Z)).Magnitude
		if d >= minR and d <= maxR then
			table.insert(candidates, p)
		end
	end
	if #candidates > 0 and rng:NextNumber() < 0.7 then
		return candidates[rng:NextInteger(1, #candidates)].pos
	end
	-- pouso no chao em clareira proxima
	for _ = 1, 6 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(minR, maxR)
		local g = groundAt(center.X + math.cos(a) * r, center.Z + math.sin(a) * r)
		if g and g.Y > -2 then
			return g + Vector3.new(0, 0.45, 0)
		end
	end
	return nil
end

local function startFlight(b, target, scared)
	b.from = b.pos
	b.to = target
	local mid = (b.pos + target) * 0.5
	local lift = math.clamp((target - b.pos).Magnitude * 0.35, 6, 26)
	b.ctrl = mid + Vector3.new(rng:NextNumber(-8, 8), lift, rng:NextNumber(-8, 8))
	b.t = 0
	local speed = if scared then 30 else 20
	b.dur = math.max(1.2, (target - b.pos).Magnitude / speed)
	b.state = "Flying"
end

local function bezier(a, c, d, t)
	local u = 1 - t
	return a * (u * u) + c * (2 * u * t) + d * (t * t)
end

local function placeBird(b, flapAngle, pitch, roll)
	local cf = CFrame.new(b.pos) * CFrame.Angles(0, b.yaw, 0) * CFrame.Angles(pitch, 0, roll)
	b.body.CFrame = cf
	local shoulderY = 0.14 * BIRD_SCALE
	local sz = b.wl.Size
	-- asa: raiz no ombro, envergadura para fora (+X na malha)
	b.wr.CFrame = cf * CFrame.new(0.14 * BIRD_SCALE, shoulderY, -0.02) * CFrame.Angles(0, 0, flapAngle) * CFrame.new(sz.X * 0.5, 0, 0)
	b.wl.CFrame = cf * CFrame.new(-0.14 * BIRD_SCALE, shoulderY, -0.02) * CFrame.Angles(0, math.pi, -flapAngle) * CFrame.new(sz.X * 0.5, 0, 0)
end

local function birdsAllowed()
	local h = Lighting.ClockTime
	return h >= 6.0 and h < 19.0 and ReplicatedStorage:GetAttribute("AuroraEventActive") ~= true
end

local ready = false
task.spawn(function()
	while ReplicatedStorage:GetAttribute("ForestState") ~= "Ready" do
		task.wait(1)
	end
	if not loadTemplates() then
		warn("[SakuraBirds] malha do passaro indisponivel; fauna desativada sem afetar o jogo")
		return
	end
	collectPerches()
	ready = true
end)

local acc = 0
local clock = 0
RunService.Heartbeat:Connect(function(dt)
	if not ready then return end
	acc += dt
	if acc < 1 / UPDATE_HZ then return end
	local step = math.min(acc, 0.1)
	acc = 0
	clock += step
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local allowed = birdsAllowed()

	-- populacao: nasce fora da vista imediata, some quando longe ou a noite
	if allowed and #birds < MAX_BIRDS and rng:NextNumber() < 0.08 then
		local spot = pickPerchNear(root.Position, 35, 110)
		if spot then
			local b = makeBird()
			b.pos = spot
			table.insert(birds, b)
		end
	end

	for i = #birds, 1, -1 do
		local b = birds[i]
		local toPlayer = b.pos - root.Position
		local dist = toPlayer.Magnitude
		if dist > VIEW_RADIUS * 1.3 or (not allowed and b.state == "Leaving" and b.t >= 1) then
			b.body:Destroy(); b.wl:Destroy(); b.wr:Destroy()
			table.remove(birds, i)
			continue
		end
		if not allowed and b.state ~= "Leaving" then
			startFlight(b, b.pos + Vector3.new(rng:NextNumber(-80, 80), 60, rng:NextNumber(-80, 80)), false)
			b.state = "Leaving"
		end

		if b.state == "Perched" then
			b.timer -= step
			-- pequenos saltos e bicadas quando no chao
			b.hop = math.max(0, b.hop - step * 4)
			if b.timer <= 0 then
				local r = rng:NextNumber()
				if r < 0.45 then
					b.yaw += rng:NextNumber(-1.4, 1.4)
					b.hop = 1
					b.timer = rng:NextNumber(0.6, 2.2)
				else
					local spot = pickPerchNear(b.pos, 18, 70)
					if spot then startFlight(b, spot, false) else b.timer = 2 end
				end
			end
			if dist < FLEE_RADIUS then
				local away = Vector3.new(toPlayer.X, 0, toPlayer.Z)
				away = if away.Magnitude > 0.1 then away.Unit else Vector3.new(1, 0, 0)
				local spot = pickPerchNear(b.pos + away * 40, 0, 35)
				startFlight(b, spot or (b.pos + away * 40 + Vector3.new(0, 18, 0)), true)
			end
			local hopY = math.sin(b.hop * math.pi) * 0.5
			local peck = if b.hop <= 0 then math.max(0, math.sin(clock * 3 + b.phase)) ^ 8 * 0.5 else 0
			b.body.Transparency = 0
			local basePos = b.pos
			b.pos = basePos + Vector3.new(0, hopY, 0)
			placeBird(b, math.rad(-62), peck, 0) -- asas recolhidas junto ao corpo
			b.pos = basePos
		else
			b.t = math.min(1, b.t + step / b.dur)
			local prev = b.pos
			local e = b.t * b.t * (3 - 2 * b.t)
			b.pos = bezier(b.from, b.ctrl, b.to, e)
			local v = (b.pos - prev) / math.max(step, 1e-3)
			local flat = Vector3.new(v.X, 0, v.Z)
			local turn = 0
			if flat.Magnitude > 0.5 then
				local targetYaw = math.atan2(-flat.X, -flat.Z)
				local d = (targetYaw - b.yaw + math.pi) % (math.pi * 2) - math.pi
				turn = d
				b.yaw += d * math.clamp(step * 8, 0, 1)
			end
			local climbing = v.Y > 1
			-- ciclo: batidas rapidas na subida, planeio com batidas ocasionais na descida
			local flapping = climbing or b.t < 0.2 or (math.sin(clock * 1.7 + b.phase) > 0.2)
			local flap = if flapping then math.sin(clock * 26 + b.phase) * 0.95 else math.rad(8) + math.sin(clock * 3) * 0.05
			local pitch = math.clamp(-v.Y * 0.03, -0.5, 0.5)
			local roll = math.clamp(turn * 0.8, -0.5, 0.5) -- inclina nas curvas como um passaro real
			placeBird(b, flap, pitch, roll)
			if b.t >= 1 and b.state ~= "Leaving" then
				b.state = "Perched"
				b.timer = rng:NextNumber(2, 6)
			end
		end
	end
end)
