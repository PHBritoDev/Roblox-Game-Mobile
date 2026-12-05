-- v44: aurora boreal refeita a partir das referencias (verde/turquesa/violeta e rosa/magenta).
-- O servidor e o unico dono do estado do evento (atributos em ReplicatedStorage); aqui so desenhamos.
--  * fitas longas e sinuosas (spline continua de Beams verticais) que cruzam o ceu de horizonte a
--    horizonte e passam por cima do jogador, como na referencia (vistas de baixo, em perspectiva)
--  * textura propria com a cor embutida: base nitida quase branca, raios finos que sobem e se
--    dissolvem em violeta/magenta; camada de brilho difuso por tras (bloom)
--  * ficam "no infinito": acompanham a camera (sem paralaxe), dobras ondulam devagar, ondas de
--    brilho correm ao longo das fitas
--  * luz: o reflexo colorido no mapa vem da iluminacao (RegionAtmosphere / AuroraEvent); aqui so
--    um preenchimento local em ceu aberto
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local CombatConfig = require(ReplicatedStorage:WaitForChild("CombatConfig"))
local CFG = CombatConfig.AURORA_EVENT
local PALETTE = CFG.Palette
local TEX = {
	green = "rbxassetid://128328577626585",
	magenta = "rbxassetid://88318354079838",
	glow = "rbxassetid://116449291266059",
}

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

local function anchorPart(name)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Parent = folder
	return p
end

-- Fitas (coordenadas relativas a camera, em studs): centro, rumo, altitude da base, altura da
-- cortina, comprimento, amplitude/compr. de onda das dobras, textura, qualidade minima
local RIBBONS = {
	-- pares verde + violeta lado a lado (como na referencia: faixa verde com franja violeta acima)
	{ cx = -100, cz = -700, heading = 15, alt = 860, h = 900, len = 6000, a1 = 300, l1 = 950, a2 = 110, l2 = 340, tex = "green", minGfx = 1, w = 0.05 },
	{ cx = -40, cz = -470, heading = 21, alt = 1000, h = 820, len = 5600, a1 = 280, l1 = 1000, a2 = 100, l2 = 360, tex = "magenta", minGfx = 1, w = 0.045 },
	{ cx = 420, cz = 200, heading = -40, alt = 900, h = 950, len = 5400, a1 = 320, l1 = 1100, a2 = 90, l2 = 420, tex = "green", minGfx = 1, w = -0.04 },
	{ cx = 620, cz = 430, heading = -31, alt = 1060, h = 760, len = 5000, a1 = 260, l1 = 1050, a2 = 120, l2 = 380, tex = "magenta", minGfx = 2, w = -0.05 },
	{ cx = -700, cz = 900, heading = 60, alt = 820, h = 780, len = 4800, a1 = 230, l1 = 820, a2 = 120, l2 = 300, tex = "green", minGfx = 2, w = 0.06 },
	{ cx = -930, cz = 1160, heading = 66, alt = 960, h = 700, len = 4400, a1 = 220, l1 = 900, a2 = 90, l2 = 320, tex = "magenta", minGfx = 3, w = 0.055 },
	{ cx = 900, cz = -1300, heading = -8, alt = 880, h = 860, len = 4800, a1 = 240, l1 = 950, a2 = 80, l2 = 380, tex = "green", minGfx = 3, w = -0.05 },
	{ cx = -1500, cz = -300, heading = 95, alt = 840, h = 700, len = 4000, a1 = 200, l1 = 700, a2 = 100, l2 = 260, tex = "magenta", minGfx = 3, w = 0.07 },
}
local SEG = 240 -- comprimento de cada trecho de spline

local rig = anchorPart("AuroraCeu")
local ribbons = {}
for ri, r in ipairs(RIBBONS) do
	local n = math.max(4, math.floor(r.len / SEG))
	local nodes = {}
	for i = 0, n do
		local a = Instance.new("Attachment")
		a.Name = "No" .. i
		a.Parent = rig
		nodes[i] = a
	end
	local beams, glows = {}, {}
	for i = 0, n - 1 do
		local b = Instance.new("Beam")
		b.Name = "Fita" .. ri .. "_" .. i
		b.Attachment0 = nodes[i]
		b.Attachment1 = nodes[i + 1]
		b.FaceCamera = false
		b.Segments = 8
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Texture = TEX[r.tex]
		b.TextureMode = Enum.TextureMode.Wrap
		b.TextureLength = 760 + (ri % 3) * 140
		b.TextureSpeed = 0
		b.Width0 = r.h
		b.Width1 = r.h
		b.ZOffset = 1
		b.Enabled = false
		b.Parent = rig
		beams[i] = b
		local g = Instance.new("Beam")
		g.Name = "Brilho" .. ri .. "_" .. i
		g.Attachment0 = nodes[i]
		g.Attachment1 = nodes[i + 1]
		g.FaceCamera = false
		g.Segments = 6
		g.LightEmission = 1
		g.LightInfluence = 0
		g.Texture = TEX.glow
		g.TextureMode = Enum.TextureMode.Stretch
		g.Width0 = r.h * 1.45
		g.Width1 = r.h * 1.45
		g.Color = ColorSequence.new(if r.tex == "green" then Color3.fromRGB(150, 255, 210) else Color3.fromRGB(255, 150, 240))
		g.ZOffset = 0
		g.Enabled = false
		g.Parent = rig
		glows[i] = g
	end
	local hr = math.rad(r.heading)
	table.insert(ribbons, {
		r = r,
		n = n,
		nodes = nodes,
		beams = beams,
		glows = glows,
		dir = Vector3.new(math.cos(hr), 0, math.sin(hr)),
		nrm = Vector3.new(-math.sin(hr), 0, math.cos(hr)),
		phase = ri * 1.37,
	})
end

-- preenchimento colorido local (so em ceu aberto)
local fillAnchor = anchorPart("AuroraPreenchimento")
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

-- posicao do no i da fita (relativa a camera) e a tangente horizontal da curva
local function nodeAt(rb, i, t)
	local r = rb.r
	local s = -r.len * 0.5 + i * (r.len / rb.n)
	local k1, k2 = s / r.l1 + t * r.w + rb.phase, s / r.l2 - t * r.w * 1.7 + rb.phase * 2
	local fold = r.a1 * math.sin(k1) + r.a2 * math.sin(k2)
	local dfold = r.a1 / r.l1 * math.cos(k1) + r.a2 / r.l2 * math.cos(k2)
	-- a base ondula levemente em altura (a cortina "respira")
	local y = r.alt + 40 * math.sin(s / 1300 + t * 0.03 + rb.phase)
	local p = Vector3.new(r.cx, y, r.cz) + rb.dir * s + rb.nrm * fold
	local tan = (rb.dir + rb.nrm * dfold).Unit
	return p, tan
end

local vis = 0
local acc = 0
local layoutAcc = 1
local REGION_FILL = { Lava = 0.35, Inferno = 0.3, Sky = 1, Sakura = 0.9 }

RunService.RenderStepped:Connect(function(dt)
	local cam = Workspace.CurrentCamera
	if cam and vis > 0.01 then
		-- "no infinito": o conjunto acompanha a camera sem girar
		rig.CFrame = CFrame.new(cam.CFrame.Position)
	end
end)

RunService.Heartbeat:Connect(function(dt)
	acc += dt
	layoutAcc += dt
	if acc < 1 / 20 then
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
		target = 0.3 * nightVisibility()
	end
	local rate = if target > vis then step / 6.5 else step / 6
	vis = if target > vis then math.min(target, vis + rate) else math.max(target, vis - rate)

	if vis < 0.01 then
		for _, rb in ipairs(ribbons) do
			for i = 0, rb.n - 1 do
				rb.beams[i].Enabled = false
				rb.glows[i].Enabled = false
			end
		end
		fill.Enabled = false
		if pad.IsPlaying then
			pad:Stop()
		end
		return
	end

	local gfx = localPlayer:GetAttribute("GfxLevel") or 3
	local t = os.clock()
	local now = Workspace:GetServerTimeNow()
	local relayout = layoutAcc > 1 / 12
	if relayout then
		layoutAcc = 0
	end
	for _, rb in ipairs(ribbons) do
		local on = gfx >= rb.r.minGfx
		local glowOn = on and gfx >= 2
		if relayout and on then
			for i = 0, rb.n do
				local p, tan = nodeAt(rb, i, now)
				-- eixo X = tangente (controles da Bezier ao longo da curva), Y = cima (largura vertical)
				rb.nodes[i].CFrame = CFrame.fromMatrix(p, tan, Vector3.yAxis)
			end
		end
		local segLen = rb.r.len / rb.n
		for i = 0, rb.n - 1 do
			local b, g = rb.beams[i], rb.glows[i]
			b.Enabled = on
			g.Enabled = glowOn
			if on then
				b.CurveSize0 = segLen * 0.36
				b.CurveSize1 = segLen * 0.36
				g.CurveSize0 = segLen * 0.36
				g.CurveSize1 = segLen * 0.36
				-- pontas da fita somem; ondas de brilho correm ao longo dela
				local u0, u1 = i / rb.n, (i + 1) / rb.n
				local function edgeFade(u)
					return math.clamp(math.min(u, 1 - u) / 0.14, 0, 1)
				end
				local function wave(u)
					return 0.72 + 0.28 * math.sin(u * 17 - now * 0.35 + rb.phase) * math.sin(u * 5.3 + now * 0.11)
				end
				local s0 = vis * edgeFade(u0) * wave(u0)
				local s1 = vis * edgeFade(u1) * wave(u1)
				b.Transparency = NumberSequence.new(1 - s0 * 0.95, 1 - s1 * 0.95)
				b.Brightness = 2 + 2.2 * vis
				b.TextureSpeed = 0.012 * (if i % 2 == 0 then 1 else 1.15)
				if glowOn then
					g.Transparency = NumberSequence.new(1 - s0 * 0.5, 1 - s1 * 0.5)
					g.Brightness = 1.2
				end
			end
		end
	end

	-- luz seletiva: so em ceu aberto, mais forte no Ceu/Sakura, so um reflexo sutil perto da lava
	local phaseBase = now / CFG.ColorPeriod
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
		fill.Brightness = 1.1 * vis * openSky * (REGION_FILL[region or "Sakura"] or 0.8)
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
