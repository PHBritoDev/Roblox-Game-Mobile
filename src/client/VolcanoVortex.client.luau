-- v43: redemoinho colossal de nuvens sobre o Vulcao (local, leve).
-- Camadas giram em velocidades diferentes (miolo mais rapido), relampagos ocasionais acendem as
-- nuvens por instantes. Qualidade baixa mantem a silhueta (2 camadas, so o clarao, sem raio).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
local VORTEX_A = "rbxassetid://126611262929324"
local VORTEX_B = "rbxassetid://93009150790641"

-- espera o centro da cratera publicado pelo servidor
local center = nil
task.spawn(function()
	while not center do
		local regions = Workspace:FindFirstChild("DreamcoreRegions")
		if regions then
			for _, f in ipairs(regions:GetChildren()) do
				local c = f:GetAttribute("CraterCenter")
				if typeof(c) == "Vector3" then
					center = c
				end
			end
		end
		task.wait(2)
	end
end)
while not center do
	task.wait(1)
end

local folder = Instance.new("Folder")
folder.Name = "VorticeDoVulcao"
folder.Parent = Workspace

-- y relativo ao lago da cratera; d = diametro; spin rad/s; tint; minGfx = qualidade minima
local LAYERS = {
	{ y = 300, d = 760, spin = 0.075, tex = VORTEX_B, tint = Color3.fromRGB(255, 150, 90), bright = 1.6, alpha = 0.12, minGfx = 2, light = 0.2 },
	{ y = 340, d = 1250, spin = 0.042, tex = VORTEX_A, tint = Color3.fromRGB(150, 116, 104), bright = 1, alpha = 0.05, minGfx = 1, light = 0.55 },
	{ y = 395, d = 1800, spin = 0.026, tex = VORTEX_B, tint = Color3.fromRGB(110, 96, 98), bright = 1, alpha = 0.12, minGfx = 2, light = 0.65 },
	{ y = 450, d = 2500, spin = 0.015, tex = VORTEX_A, tint = Color3.fromRGB(84, 76, 84), bright = 1, alpha = 0.18, minGfx = 1, light = 0.7 },
}

local layers = {}
for i, L in ipairs(LAYERS) do
	local p = Instance.new("Part")
	p.Name = "Camada" .. i
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.new(L.d, 0.2, L.d)
	p.CFrame = CFrame.new(center + Vector3.new(0, L.y, 0))
	local guis = {}
	for _, face in ipairs({ Enum.NormalId.Bottom, Enum.NormalId.Top }) do
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sg.CanvasSize = Vector2.new(512, 512)
		sg.LightInfluence = L.light
		sg.Brightness = L.bright
		sg.MaxDistance = 0
		sg.Parent = p
		local img = Instance.new("ImageLabel")
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.Image = L.tex
		img.ImageColor3 = L.tint
		img.ImageTransparency = L.alpha
		img.Parent = sg
		table.insert(guis, sg)
	end
	p.Parent = folder
	layers[i] = { part = p, cfg = L, guis = guis, angle = i * 1.3 }
end

-- raio: zigue-zague de Beams entre pontos dentro das nuvens
local boltParts = {}
local function makeBolt(from, to)
	for _, b in ipairs(boltParts) do
		b:Destroy()
	end
	table.clear(boltParts)
	local pts = { from }
	local n = 7
	for k = 1, n - 1 do
		local t = k / n
		local p = from:Lerp(to, t) + Vector3.new(math.random(-28, 28), math.random(-10, 10), math.random(-28, 28))
		table.insert(pts, p)
	end
	table.insert(pts, to)
	local holder = Instance.new("Part")
	holder.Name = "Raio"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.CFrame = CFrame.new(from)
	local prev = nil
	for _, pt in ipairs(pts) do
		local a = Instance.new("Attachment")
		a.WorldPosition = pt
		a.Parent = holder
		if prev then
			local beam = Instance.new("Beam")
			beam.Attachment0, beam.Attachment1 = prev, a
			beam.Width0, beam.Width1 = 5, 3
			beam.LightEmission = 1
			beam.LightInfluence = 0
			beam.FaceCamera = true
			beam.Color = ColorSequence.new(Color3.fromRGB(255, 236, 210))
			beam.Transparency = NumberSequence.new(0)
			beam.Parent = holder
		end
		prev = a
	end
	holder.Parent = folder
	table.insert(boltParts, holder)
	return holder
end

local thunder = Instance.new("Sound")
thunder.Name = "TrovaoDoVortice"
thunder.SoundId = "rbxassetid://9120018411"
thunder.Volume = 0
thunder.Parent = SoundService
task.defer(function()
	local amb = SoundService:FindFirstChild("Mix_Ambiente", true)
	if amb then
		thunder.SoundGroup = amb
	end
end)

local flash = 0
local nextBolt = os.clock() + 8
local function gfx()
	return player:GetAttribute("GfxLevel") or 3
end

RunService.RenderStepped:Connect(function(dt)
	local g = gfx()
	local cam = Workspace.CurrentCamera
	local camPos = cam and cam.CFrame.Position or center
	local near = (Vector3.new(camPos.X, 0, camPos.Z) - Vector3.new(center.X, 0, center.Z)).Magnitude < 4200
	for _, L in ipairs(layers) do
		local show = g >= L.cfg.minGfx
		if L.part.Parent ~= (if show then folder else nil) then
			L.part.Parent = if show then folder else nil
		end
		if show then
			L.angle += L.cfg.spin * dt
			L.part.CFrame = CFrame.new(center + Vector3.new(0, L.cfg.y, 0)) * CFrame.Angles(0, L.angle, 0)
			for _, sg in ipairs(L.guis) do
				sg.Brightness = L.cfg.bright + flash * (if L.cfg.y < 360 then 4 else 2.5)
			end
		end
	end
	-- relampagos: so quando o jogador esta na regiao do vulcao (evita custo e ruido no resto do mundo)
	if near and os.clock() >= nextBolt then
		nextBolt = os.clock() + math.random(7, 16)
		flash = 1
		if g >= 2 then
			local a = math.random() * math.pi * 2
			local r = math.random(120, 520)
			local from = center + Vector3.new(math.cos(a) * r, 360 + math.random(-20, 40), math.sin(a) * r)
			local to = from + Vector3.new(math.random(-90, 90), -math.random(70, 160), math.random(-90, 90))
			local bolt = makeBolt(from, to)
			task.delay(0.12, function()
				if bolt.Parent then
					bolt:Destroy()
				end
			end)
			task.delay(0.22, function()
				flash = 0.8
			end)
		end
		local dist = (camPos - center).Magnitude
		task.delay(math.clamp(dist / 1100, 0.6, 3.5), function()
			thunder.TimePosition = math.random(0, 50)
			thunder.Volume = math.clamp(0.55 - dist / 9000, 0.12, 0.5)
			thunder.PlaybackSpeed = 0.85 + math.random() * 0.2
			thunder:Play()
			task.delay(6, function()
				thunder:Stop()
			end)
		end)
	end
	flash = math.max(0, flash - dt * 4)
end)
