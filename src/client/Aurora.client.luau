-- v43: cortinas de aurora visiveis em TODAS as areas (Sakura, Vulcao, Inferno, Reino do Ceu).
-- O servidor e o unico dono do estado do evento (atributos em ReplicatedStorage); aqui so desenhamos.
--  * cortinas gigantes em camadas (base esverdeada + topo violeta/magenta), textura de raios original
--  * cada camada ondula e desliza em velocidade propria; cores giram no relogio do servidor
--  * surgem em ~6.5 s depois que a noite chega e somem suavemente no fim
--  * luz seletiva: um preenchimento colorido suave so ao redor do jogador em ceu aberto
--  * camada de audio sutil durante o evento
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local CombatConfig = require(ReplicatedStorage:WaitForChild("CombatConfig"))
local CFG = CombatConfig.AURORA_EVENT
local PALETTE = CFG.Palette
local CURTAIN_TEX = "rbxassetid://128782339988840"

local localPlayer = Players.LocalPlayer
local existing = Workspace:FindFirstChild("DreamcoreLocalAurora")
if existing then
	existing:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "DreamcoreLocalAurora"
folder.Parent = Workspace

local function paletteAt(phase)
	local n = #PALETTE
	local t = phase % n
	local i = math.floor(t)
	return PALETTE[i + 1]:Lerp(PALETTE[(i + 1) % n + 1], t - i)
end

local function anchor(name)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Transparency = 1
	p.Size = Vector3.new(0.5, 0.5, 0.5)
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Parent = folder
	local a = Instance.new("Attachment")
	a.Parent = p
	return p, a
end

-- Cortinas: angulo/distancia/altura em torno da camera, comprimento, largura, velocidade da textura
local CURTAINS = {
	{ ang = -0.35, dist = 760, h = 380, len = 980, w = 300, speed = 9, wave = 0.11, minGfx = 1 },
	{ ang = 0.55, dist = 980, h = 470, len = 1200, w = 360, speed = 6, wave = 0.08, minGfx = 1 },
	{ ang = 1.9, dist = 880, h = 430, len = 900, w = 280, speed = 11, wave = 0.13, minGfx = 2 },
	{ ang = 3.3, dist = 1100, h = 520, len = 1300, w = 380, speed = 5, wave = 0.07, minGfx = 2 },
	{ ang = 4.4, dist = 700, h = 360, len = 860, w = 260, speed = 12, wave = 0.14, minGfx = 3 },
	{ ang = 0.1, dist = 420, h = 560, len = 900, w = 240, speed = 7.5, wave = 0.1, minGfx = 3 }, -- quase a pino
}

local bands = {}
for i, c in ipairs(CURTAINS) do
	for layer = 1, 2 do
		local left, la = anchor("Aurora_" .. i .. "_" .. layer .. "_A")
		local right, ra = anchor("Aurora_" .. i .. "_" .. layer .. "_B")
		local beam = Instance.new("Beam")
		beam.Name = if layer == 1 then "CortinaBase" else "CortinaTopo"
		beam.Attachment0 = la
		beam.Attachment1 = ra
		beam.FaceCamera = true
		beam.Segments = 40
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Texture = CURTAIN_TEX
		beam.TextureMode = Enum.TextureMode.Wrap
		beam.TextureLength = if layer == 1 then 340 else 460
		beam.TextureSpeed = 0
		beam.ZOffset = layer
		beam.Enabled = false
		beam.Parent = left
		table.insert(bands, {
			c = c,
			layer = layer,
			left = left,
			right = right,
			beam = beam,
			phase = i * 1.71 + layer * 0.6,
			colorOffset = (i * 0.9) + (if layer == 1 then 0 else 2.2),
		})
	end
end

-- preenchimento colorido local (influencia seletiva, sem filtro global)
local fillAnchor = anchor("AuroraPreenchimento")
local fill = Instance.new("PointLight")
fill.Name = "LuzDaAurora"
fill.Range = 60
fill.Brightness = 0
fill.Shadows = false
fill.Enabled = false
fill.Parent = fillAnchor

local pad = Instance.new("Sound")
pad.Name = "AuroraAmbiente"
pad.SoundId = "rbxassetid://9039651194"
pad.Looped = true
pad.Volume = 0
pad.Parent = SoundService
task.defer(function()
	local amb = SoundService:FindFirstChild("Mix_Ambiente", true)
	if amb then
		pad.SoundGroup = amb
	end
end)

local skyParams = RaycastParams.new()
skyParams.FilterType = Enum.RaycastFilterType.Exclude
local openSky = 1
local lastSky = 0

local function nightVisibility()
	local hour = Lighting.ClockTime
	if hour >= 20.5 then
		return math.clamp((hour - 20.5) / 2.1, 0, 1)
	end
	if hour < 5.4 then
		return math.clamp((5.4 - hour) / 1.3, 0, 1)
	end
	return 0
end

local vis = 0
local acc = 0
local REGION_FILL = { Lava = 0.35, Inferno = 0.3, Sky = 1, Sakura = 0.9 }

RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 1 / 30 then
		return
	end
	local step = acc
	acc = 0
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local state = ReplicatedStorage:GetAttribute("AuroraEventState") or "Idle"
	local intensity = tonumber(ReplicatedStorage:GetAttribute("AuroraEventIntensity")) or 0
	local region = localPlayer:GetAttribute("ClientRegion")
	-- alvo: evento global (qualquer area) ou, fora dele, um veu leve nas noites da Floresta Sakura
	local target = 0
	if (state == "Rising" or state == "Active") and intensity >= 0.55 then
		target = 1
	elseif state == "Fading" then
		target = 0
	elseif not region and ReplicatedStorage:GetAttribute("ForestState") == "Ready" then
		target = 0.32 * nightVisibility()
	end
	local rate = if target > vis then step / 6.5 else step / 6
	vis = if target > vis then math.min(target, vis + rate) else math.max(target, vis - rate)

	if vis < 0.01 then
		for _, b in ipairs(bands) do
			b.beam.Enabled = false
		end
		fill.Enabled = false
		if pad.IsPlaying then
			pad:Stop()
		end
		return
	end

	local gfx = localPlayer:GetAttribute("GfxLevel") or 3
	local now = Workspace:GetServerTimeNow()
	local phaseBase = now / CFG.ColorPeriod
	local camPos = cam.CFrame.Position
	local t = os.clock()
	for _, b in ipairs(bands) do
		local c = b.c
		local on = gfx >= c.minGfx
		b.beam.Enabled = on
		if on then
			local ang = c.ang + math.sin(t * 0.021 + b.phase) * 0.12
			local radial = Vector3.new(math.cos(ang), 0, math.sin(ang))
			local tangent = Vector3.new(-radial.Z, 0, radial.X)
			local drift = math.sin(t * c.wave * 0.6 + b.phase) * 60
			local lift = if b.layer == 1 then 0 else c.w * 0.55
			local mid = Vector3.new(camPos.X, 0, camPos.Z) + radial * c.dist + tangent * drift + Vector3.new(0, math.max(camPos.Y, 0) + c.h + lift, 0)
			local half = tangent * (c.len * 0.5)
			local sway = math.sin(t * c.wave + b.phase) * 22
			local pa, pb = mid - half + Vector3.new(0, sway, 0), mid + half - Vector3.new(0, sway, 0)
			-- eixo X do attachment aponta para fora (radial): as curvas serpenteiam como cortina real
			b.left.CFrame = CFrame.lookAt(pa, pa + tangent)
			b.right.CFrame = CFrame.lookAt(pb, pb + tangent)
			-- ondulacao da cortina (curvas nas duas pontas em fases diferentes)
			b.beam.CurveSize0 = 160 * math.sin(t * c.wave + b.phase)
			b.beam.CurveSize1 = -150 * math.cos(t * c.wave * 1.3 + b.phase)
			b.beam.Width0 = c.w * (if b.layer == 1 then 1 else 1.35) * (0.9 + 0.1 * math.sin(t * 0.3 + b.phase))
			b.beam.Width1 = c.w * (if b.layer == 1 then 0.85 else 1.2) * (0.9 + 0.1 * math.cos(t * 0.27 + b.phase))
			b.beam.TextureSpeed = c.speed / b.beam.TextureLength * (if b.layer == 1 then 1 else -0.6)
			local p = phaseBase + b.colorOffset
			local c0, c1, c2 = paletteAt(p), paletteAt(p + 0.7), paletteAt(p + 1.4)
			b.beam.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, c0),
				ColorSequenceKeypoint.new(0.5, c1),
				ColorSequenceKeypoint.new(1, c2),
			})
			local s = vis * (if b.layer == 1 then 0.95 else 0.6) * (0.85 + 0.15 * math.sin(t * 0.4 + b.phase * 2))
			b.beam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.12, 1 - s * 0.55),
				NumberSequenceKeypoint.new(0.4, 1 - s),
				NumberSequenceKeypoint.new(0.62, 1 - s * 0.7),
				NumberSequenceKeypoint.new(0.85, 1 - s * 0.9),
				NumberSequenceKeypoint.new(1, 1),
			})
		end
	end

	-- luz seletiva: so em ceu aberto, mais forte no Ceu/Sakura, so um reflexo sutil perto da lava
	local char = localPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root then
		if t - lastSky > 0.8 then
			lastSky = t
			skyParams.FilterDescendantsInstances = { char, folder }
			local hit = Workspace:Raycast(root.Position + Vector3.new(0, 3, 0), Vector3.new(0, 120, 0), skyParams)
			openSky += ((if hit then 0.3 else 1) - openSky) * 0.5
		end
		fillAnchor.CFrame = CFrame.new(root.Position + Vector3.new(0, 18, 0))
		fill.Color = paletteAt(phaseBase + 0.5)
		fill.Brightness = 0.9 * vis * openSky * (REGION_FILL[region or "Sakura"] or 0.8)
		fill.Enabled = fill.Brightness > 0.02
	end
	local eventVis = if target >= 1 or state == "Fading" then vis else 0
	if eventVis > 0.01 then
		if not pad.IsPlaying then
			pad:Play()
		end
		pad.Volume = 0.16 * eventVis
	elseif pad.IsPlaying then
		pad:Stop()
	end
end)
