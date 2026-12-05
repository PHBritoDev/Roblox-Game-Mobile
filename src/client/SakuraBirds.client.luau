-- v44: Grous-da-manchuria sobre a Floresta Sakura (substitui o passarinho generico).
-- Modelo autoral do Blender (tools/blender/build_crane.py): corpo + braco e mao de cada asa,
-- articulados aqui no cliente:
--  * batida pesada e lenta (descida rapida, recuperacao longa), ponta da asa com atraso,
--    asa recolhe para tras na subida; corpo sobe/desce oposto as asas
--  * alterna batidas e planeio longo com as asas em leve diedro
--  * voam em bando em "V" por rotas largas sobre a floresta e o lago, inclinando nas curvas
-- So de dia (de noite e durante a aurora ficam fora do ceu).
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SakuraMeshes = require(ReplicatedStorage:WaitForChild("SakuraMeshes"))
local player = Players.LocalPlayer

for _, legacy in ipairs({ "DreamcoreLocalWildlife", "DreamcoreLocalButterflies", "DreamcoreLocalBirds" }) do
	local old = Workspace:FindFirstChild(legacy)
	if old then
		old:Destroy()
	end
end
local folder = Instance.new("Folder")
folder.Name = "DreamcoreLocalBirds"
folder.Parent = Workspace

local SCALE = 1.5
local UPDATE_HZ = 30
local VIEW = 1100
local FREQ = 0.62 -- batidas por segundo (ave grande, majestosa)

-- juntas no espaco do modelo (Blender -> Roblox: x, z, -y)
local SHOULDER = { L = Vector3.new(0.55, 0.35, -0.65), R = Vector3.new(-0.55, 0.35, -0.65) }
local WRIST = { L = Vector3.new(3.1, 0, 0.25), R = Vector3.new(-3.1, 0, 0.25) }

local T = {}
local function loadTemplates()
	for _, n in ipairs({ "CraneBody", "CraneArmL", "CraneHandL", "CraneArmR", "CraneHandR" }) do
		T[n] = SakuraMeshes.createTemplate(n, Enum.Material.SmoothPlastic, n ~= "CraneBody")
		if not T[n] then
			return false
		end
	end
	return true
end

local function clonePart(name)
	local t = T[name]
	local p = t.template:Clone()
	p.Size = t.size * SCALE
	p.CastShadow = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Anchored = true
	p.Parent = folder
	return p
end

local function makeCrane()
	return {
		body = clonePart("CraneBody"),
		armL = clonePart("CraneArmL"),
		handL = clonePart("CraneHandL"),
		armR = clonePart("CraneArmR"),
		handR = clonePart("CraneHandR"),
		phase = math.random(),
		mode = "Flap",
		modeLeft = math.random(3, 6),
		glideK = 0,
		roll = 0,
		pitch = 0,
	}
end

local function ease(t)
	return t * t * (3 - 2 * t)
end

-- angulo do braco (graus) ao longo do ciclo: descida 0..0.42 rapida, subida longa
local function armAngle(p)
	p %= 1
	if p < 0.42 then
		return 40 + (-30 - 40) * ease(p / 0.42)
	end
	return -30 + (40 + 30) * ease((p - 0.42) / 0.58)
end

local function poseCrane(c, cf, flapP, glide)
	local s = SCALE
	local bodyBob = -0.45 * math.sin(flapP * math.pi * 2) * (1 - glide)
	cf = cf * CFrame.new(0, bodyBob, 0)
	c.body.CFrame = cf * CFrame.new(T.CraneBody.center * s)
	-- batida
	local a = armAngle(flapP)
	local lagA = armAngle(flapP - 0.09)
	local up = math.clamp((flapP % 1 - 0.42) / 0.58, 0, 1)
	local fold = math.sin(up * math.pi) * (1 - glide)
	local armA = math.rad(a * (1 - glide) + 5 * glide)
	local handA = math.rad(((lagA - a) * 0.9 + 6 * math.sin(flapP * math.pi * 2)) * (1 - glide) - 3 * glide)
	local sweepS = math.rad(10 * fold)
	local sweepW = math.rad(30 * fold)
	local twist = math.rad(-8 * math.cos(flapP * math.pi * 2) * (1 - glide))
	for _, side in ipairs({ "L", "R" }) do
		local sg = if side == "L" then 1 else -1
		local shoulder = cf * CFrame.new(SHOULDER[side] * s) * CFrame.Angles(0, 0, sg * armA) * CFrame.Angles(0, -sg * sweepS, 0) * CFrame.Angles(twist, 0, 0)
		c["arm" .. side].CFrame = shoulder * CFrame.new(T["CraneArm" .. side].center * s)
		local wrist = shoulder * CFrame.new(WRIST[side] * s) * CFrame.Angles(0, 0, sg * handA) * CFrame.Angles(0, -sg * sweepW, 0)
		c["hand" .. side].CFrame = wrist * CFrame.new(T["CraneHand" .. side].center * s)
	end
end

-- Rotas: laços largos sobre a floresta (coordenadas do mundo; a floresta ocupa |x|,|z| < 800)
local ROUTES = {
	{ cx = -40, cz = 60, rx = 560, rz = 430, y = 112, speed = 0.014, size = 3, phase = 0 },
	{ cx = 180, cz = -120, rx = 380, rz = 520, y = 138, speed = -0.012, size = 2, phase = 2.1 },
}
local V_OFFSETS = { Vector3.new(0, 0, 0), Vector3.new(15, 2, 17), Vector3.new(-15, 1.5, 17), Vector3.new(30, 3, 34) }

local function routePoint(r, t)
	local a = t * r.speed * math.pi * 2 + r.phase
	-- laço com variacao (nao e um circulo perfeito)
	local x = r.cx + math.cos(a) * r.rx + math.sin(a * 2) * 90
	local z = r.cz + math.sin(a) * r.rz + math.cos(a * 3) * 60
	local y = r.y + math.sin(a * 1.7) * 18
	return Vector3.new(x, y, z)
end

local flocks = {}
local function birdsAllowed()
	local h = Lighting.ClockTime
	return h >= 6.2 and h < 18.8 and ReplicatedStorage:GetAttribute("AuroraEventActive") ~= true
		and (ReplicatedStorage:GetAttribute("AuroraEventState") or "Idle") == "Idle"
end

task.spawn(function()
	while not loadTemplates() do
		task.wait(3)
	end
	for i, r in ipairs(ROUTES) do
		local f = { route = r, birds = {} }
		for k = 1, r.size do
			local c = makeCrane()
			c.offset = V_OFFSETS[k]
			c.phase = (k - 1) * 0.17 + i * 0.4
			table.insert(f.birds, c)
		end
		table.insert(flocks, f)
	end

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 1 / UPDATE_HZ then
			return
		end
		local step = acc
		acc = 0
		local allowed = birdsAllowed() and player:GetAttribute("ClientRegion") == nil
		local cam = Workspace.CurrentCamera
		local camPos = cam and cam.CFrame.Position or Vector3.zero
		local gfx = player:GetAttribute("GfxLevel") or 3
		local now = Workspace:GetServerTimeNow()
		for fi, f in ipairs(flocks) do
			local show = allowed and (fi == 1 or gfx >= 2)
			local p0 = routePoint(f.route, now)
			local p1 = routePoint(f.route, now + 0.5)
			local p2 = routePoint(f.route, now + 1)
			if show and (p0 - camPos).Magnitude > VIEW then
				show = false
			end
			local fwd = (p1 - p0)
			local fwd2 = (p2 - p1)
			local turn = 0
			if fwd.Magnitude > 1e-3 and fwd2.Magnitude > 1e-3 then
				local a1 = math.atan2(fwd.X, fwd.Z)
				local a2 = math.atan2(fwd2.X, fwd2.Z)
				turn = ((a2 - a1 + math.pi) % (math.pi * 2)) - math.pi
			end
			for _, c in ipairs(f.birds) do
				for _, k in ipairs({ "body", "armL", "handL", "armR", "handR" }) do
					c[k].Transparency = if show then 0 else 1
				end
				if show then
					-- alterna batidas e planeio (cada ave com seu ritmo)
					c.modeLeft -= step * (if c.mode == "Flap" then FREQ else 1)
					if c.modeLeft <= 0 then
						if c.mode == "Flap" then
							c.mode, c.modeLeft = "Glide", math.random(30, 60) / 10
						else
							c.mode, c.modeLeft = "Flap", math.random(4, 7)
						end
					end
					local gTarget = if c.mode == "Glide" then 1 else 0
					c.glideK += (gTarget - c.glideK) * math.min(1, step * 1.6)
					if c.glideK < 0.95 or c.mode == "Flap" then
						c.phase += step * FREQ * (1 - 0.7 * c.glideK)
					end
					-- inclinacao nas curvas, nariz segue a subida/descida
					local rollT = math.clamp(-turn * 9, -0.6, 0.6)
					c.roll += (rollT - c.roll) * math.min(1, step * 2)
					local look = CFrame.lookAt(p0, p0 + fwd.Unit)
					local pitchT = math.clamp(fwd.Unit.Y * 1.2, -0.3, 0.3)
					c.pitch += (pitchT - c.pitch) * math.min(1, step * 2)
					local base = look * CFrame.new(c.offset) * CFrame.Angles(c.pitch, 0, c.roll)
					poseCrane(c, base, c.phase, c.glideK)
				end
			end
		end
	end)
end)
