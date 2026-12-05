-- v43: tres portoes colossais (entrada do Vulcao, do Inferno e do Reino do Ceu).
-- Servidor: monta a arquitetura (pecas + malhas geradas), barreiras invisiveis integradas ao terreno,
-- ProximityPrompt nos dois lados e o estado sincronizado (Closed -> Opening -> Open).
-- Cliente (GateFX.client): anima as folhas, luz interna, poeira/fagulhas, som e tremor de camera.
-- A barreira da passagem so some quando o portao ja abriu o suficiente.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")

local Kit = require(script.Parent:WaitForChild("RegionKit"))

local M = {}

M.OPEN_TIME = 6.5 -- duracao da animacao cinematica
M.BARRIER_AT = 0.55 -- fracao da abertura em que a passagem e liberada

-- Gancho para requisitos futuros (ex.: nivel minimo). Hoje todos podem abrir.
function M.canOpen(player, gate)
	return true, nil
end

local function weldTo(hinge, part)
	part.Anchored = false
	local w = Instance.new("WeldConstraint")
	w.Part0 = hinge
	w.Part1 = part
	w.Parent = part
end

local function invisible(parent, name, size, cf)
	local p = Kit.part(parent, name, size, cf, Color3.new(), Enum.Material.SmoothPlastic, { Transparency = 1, CastShadow = false, CanQuery = false })
	p:SetAttribute("CollisionRole", "Boundary")
	return p
end

-- Folha de porta: hinge ancorado na dobradica; demais pecas soldadas (animar so o hinge move tudo)
local function leaf(gate, name, hingeCF, openCF, build)
	local m = Instance.new("Model")
	m.Name = name
	local hinge = Kit.part(m, "Dobradica", Vector3.new(1, 1, 1), hingeCF, Color3.new(), Enum.Material.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false })
	build(m, hingeCF)
	for _, p in ipairs(m:GetChildren()) do
		if p:IsA("BasePart") and p ~= hinge then
			weldTo(hinge, p)
		end
	end
	m.PrimaryPart = hinge
	hinge:SetAttribute("ClosedCF", hingeCF)
	hinge:SetAttribute("OpenCF", openCF)
	CollectionService:AddTag(hinge, "GateHinge")
	m.Parent = gate
	return m
end

local function prompt(gate, cf, label)
	local p = Kit.part(gate, "SeloDeAbertura", Vector3.new(6, 0.4, 6), cf, gate:GetAttribute("AccentColor"), Enum.Material.Neon, { CanCollide = false, CastShadow = false, Transparency = 0.35 })
	local pp = Instance.new("ProximityPrompt")
	pp.Name = "AbrirPortao"
	pp.ActionText = "Abrir portao"
	pp.ObjectText = label
	pp.HoldDuration = 1
	pp.MaxActivationDistance = 16
	pp.RequiresLineOfSight = false
	pp.KeyboardKeyCode = Enum.KeyCode.E
	pp.GamepadKeyCode = Enum.KeyCode.ButtonX
	pp.Style = Enum.ProximityPromptStyle.Default
	pp.Parent = p
	return pp
end

---------------------------------------------------------------------------
-- Estilos
---------------------------------------------------------------------------
local STYLE = {}

-- Vulcao: basalto rachado, veios de magma, emblema de cranio com chifres; folhas de pedra giram para dentro
function STYLE.Volcano(g, cf, W, H)
	local STONE, DARK, MAGMA = Color3.fromRGB(48, 42, 46), Color3.fromRGB(30, 26, 30), Color3.fromRGB(255, 110, 30)
	local PW, D = 26, 24
	for s = -1, 1, 2 do
		local px = s * (W * 0.5 + PW * 0.5)
		local pil = Kit.part(g, "Pilar", Vector3.new(PW, H + 34, D), cf * CFrame.new(px, (H + 34) * 0.5 - 2, 0), STONE, Enum.Material.Basalt)
		pil:SetAttribute("CollisionRole", "Solid")
		-- degraus da base, capitel e chifre de obsidiana no topo
		Kit.part(g, "Base", Vector3.new(PW + 8, 8, D + 8), cf * CFrame.new(px, 2, 0), DARK, Enum.Material.Basalt)
		Kit.part(g, "Capitel", Vector3.new(PW + 6, 6, D + 6), cf * CFrame.new(px, H + 33, 0), DARK, Enum.Material.Basalt)
		Kit.part(g, "Chifre", Vector3.new(7, 26, 7), cf * CFrame.new(px + s * 4, H + 48, 0) * CFrame.Angles(0, 0, math.rad(-s * 22)), DARK, Enum.Material.Basalt, { CanCollide = false })
		Kit.part(g, "PontaChifre", Vector3.new(4, 14, 4), cf * CFrame.new(px + s * 12, H + 64, 0) * CFrame.Angles(0, 0, math.rad(-s * 48)), Color3.fromRGB(20, 16, 20), Enum.Material.Basalt, { CanCollide = false })
		-- veios de magma subindo pelo pilar (frente e verso)
		for face = -1, 1, 2 do
			for k = 0, 5 do
				local y = 8 + k * (H / 5.5)
				local vx = px + math.noise(k * 1.7, s * 3.1) * PW * 0.3
				Kit.part(g, "VeioDeMagma", Vector3.new(0.8, H / 5.5 + 2, 0.4), cf * CFrame.new(vx, y, face * (D * 0.5 + 0.1)) * CFrame.Angles(0, 0, math.noise(k, s, face) * 0.6), MAGMA, Enum.Material.Neon, { CanCollide = false, CastShadow = false })
			end
		end
	end
	local lintel = Kit.part(g, "Verga", Vector3.new(W + PW * 2 + 10, 16, D + 4), cf * CFrame.new(0, H + 8, 0), STONE, Enum.Material.Basalt)
	lintel:SetAttribute("CollisionRole", "Solid")
	for face = -1, 1, 2 do
		Kit.part(g, "FrisoDeMagma", Vector3.new(W + PW * 2, 0.8, 0.4), cf * CFrame.new(0, H + 1.5, face * (D * 0.5 + 2.1)), MAGMA, Enum.Material.Neon, { CanCollide = false, CastShadow = false })
		local emb = Kit.place("GateHornSkull", 0, 0, { y = 0, scale = 2.7 }, g)
		if emb then
			emb.CFrame = cf * CFrame.new(0, H + 16 + emb.Size.Y * 0.42, face * (D * 0.5 + emb.Size.Z * 0.35)) * CFrame.Angles(0, if face > 0 then 0 else math.pi, 0)
			emb.CanCollide = false
		end
	end
	-- folhas: lajes de basalto com nervuras e rachaduras incandescentes
	for s = -1, 1, 2 do
		local hingeCF = cf * CFrame.new(s * W * 0.5, H * 0.5, 0)
		local openCF = hingeCF * CFrame.Angles(0, s * math.rad(-92), 0)
		leaf(g, if s < 0 then "FolhaEsquerda" else "FolhaDireita", hingeCF, openCF, function(m, h)
			local cx = -s * W * 0.25
			local slab = Kit.part(m, "Laje", Vector3.new(W * 0.5 - 0.6, H - 1, 4), h * CFrame.new(cx, 0, 0), STONE, Enum.Material.Basalt)
			slab:SetAttribute("CollisionRole", "Solid")
			for k = -2, 2 do
				Kit.part(m, "Nervura", Vector3.new(W * 0.5 - 4, 2.4, 5), h * CFrame.new(cx, k * H * 0.19, 0), DARK, Enum.Material.Basalt)
			end
			for face = -1, 1, 2 do
				for k = 1, 4 do
					local a = math.noise(k * 2.3, s) * 0.9
					Kit.part(m, "Rachadura", Vector3.new(0.6, H * 0.22, 0.3), h * CFrame.new(cx + math.noise(k, s * 2) * W * 0.18, (k - 2.5) * H * 0.2, face * 2.6) * CFrame.Angles(0, 0, a), MAGMA, Enum.Material.Neon, { CanCollide = false, CastShadow = false })
				end
			end
		end)
	end
end

-- Inferno: cranio colossal com olhos vermelhos; a "mandibula" e uma grade de dentes que sobe
function STYLE.Inferno(g, cf, W, H)
	local BONE, DARK, RED = Color3.fromRGB(70, 46, 48), Color3.fromRGB(34, 20, 24), Color3.fromRGB(255, 30, 24)
	local PW, D = 24, 26
	for s = -1, 1, 2 do
		local px = s * (W * 0.5 + PW * 0.5)
		local pil = Kit.part(g, "Mandibula", Vector3.new(PW, H + 20, D), cf * CFrame.new(px, (H + 20) * 0.5 - 2, 0), DARK, Enum.Material.Basalt)
		pil:SetAttribute("CollisionRole", "Solid")
		-- costelas/presas laterais curvas
		for k = 0, 3 do
			Kit.part(g, "Presa", Vector3.new(5, 22 - k * 3, 5), cf * CFrame.new(px + s * (PW * 0.5 + 3), 14 + k * 16, D * 0.3) * CFrame.Angles(math.rad(-20), 0, math.rad(s * (30 + k * 8))), BONE, Enum.Material.Limestone, { CanCollide = false })
		end
		Kit.part(g, "Runa", Vector3.new(1, H * 0.7, 0.5), cf * CFrame.new(px, H * 0.45, -(D * 0.5 + 0.2)), RED, Enum.Material.Neon, { CanCollide = false, CastShadow = false })
		Kit.part(g, "Runa", Vector3.new(1, H * 0.7, 0.5), cf * CFrame.new(px, H * 0.45, (D * 0.5 + 0.2)), RED, Enum.Material.Neon, { CanCollide = false, CastShadow = false })
	end
	local brow = Kit.part(g, "Arcada", Vector3.new(W + PW * 2 + 6, 14, D + 2), cf * CFrame.new(0, H + 6, 0), DARK, Enum.Material.Basalt)
	brow:SetAttribute("CollisionRole", "Solid")
	-- cranio no alto, olhando para os dois lados (rosto principal para quem chega do Vulcao)
	local skull = Kit.place("GateSkullCrown", 0, 0, { y = 0, scale = 3.1 }, g)
	if skull then
		skull.CFrame = cf * CFrame.new(0, H + 13 + skull.Size.Y * 0.5, 4) * CFrame.Angles(0, math.pi, 0)
		skull:SetAttribute("CollisionRole", "Solid")
	end
	for s = -1, 1, 2 do
		-- olhos: nucleo vermelho com halo (o cliente pulsa esses olhos)
		local eyeCF = if skull then skull.CFrame * CFrame.new(s * skull.Size.X * 0.122, -skull.Size.Y * 0.068, -skull.Size.Z * 0.285) else cf * CFrame.new(s * 15, H + 44, 17)
		local eye = Kit.part(g, "OlhoVermelho", Vector3.one * (if skull then skull.Size.X * 0.095 else 6), eyeCF, RED, Enum.Material.Neon, { Shape = Enum.PartType.Ball, CanCollide = false, CastShadow = false })
		eye:SetAttribute("Pulse", true)
		Kit.glowBillboard(eye, Vector3.zero, 12, Color3.fromRGB(255, 40, 30), 0.45, 4000)
		Kit.pointLight(eye, RED, 40, 2.5, false)
	end
	-- dentes superiores fixos
	for k = 0, 8 do
		local x = -W * 0.5 + (k + 0.5) * W / 9
		Kit.part(g, "DenteSuperior", Vector3.new(4.5, 12, 4.5), cf * CFrame.new(x, H - 6, 0) * CFrame.Angles(0, 0, math.rad(180)), BONE, Enum.Material.Limestone, { CanCollide = false })
	end
	-- grade de dentes (sobe para dentro da arcada)
	local hingeCF = cf * CFrame.new(0, H * 0.5, 0)
	leaf(g, "GradeDeDentes", hingeCF, hingeCF + Vector3.new(0, H - 6, 0), function(m, h)
		local bar = Kit.part(m, "Travessa", Vector3.new(W, 3, 3), h * CFrame.new(0, -H * 0.5 + 10, 0), DARK, Enum.Material.Metal)
		bar:SetAttribute("CollisionRole", "Solid")
		Kit.part(m, "TravessaAlta", Vector3.new(W, 3, 3), h * CFrame.new(0, H * 0.3, 0), DARK, Enum.Material.Metal)
		for k = 0, 10 do
			local x = -W * 0.5 + (k + 0.5) * W / 11
			local tooth = Kit.part(m, "Dente", Vector3.new(4, H - 4, 4), h * CFrame.new(x, 1, 0), BONE, Enum.Material.Limestone)
			tooth:SetAttribute("CollisionRole", "Solid")
			Kit.part(m, "PontaDoDente", Vector3.new(3, 6, 3), h * CFrame.new(x, -H * 0.5 + 1, 0) * CFrame.Angles(0, math.rad(45), 0), Color3.fromRGB(200, 180, 160), Enum.Material.Limestone, { CanCollide = false })
		end
	end)
end

-- Reino do Ceu: marmore branco, ouro e prata, arco com aureola, guardioes alados; folhas se abrem para fora
function STYLE.Paradise(g, cf, W, H, opts)
	local MARBLE, GOLD, SILVER = Color3.fromRGB(240, 236, 232), Color3.fromRGB(232, 190, 92), Color3.fromRGB(200, 206, 220)
	local PW, D = 14, 14
	for s = -1, 1, 2 do
		local px = s * (W * 0.5 + PW * 0.5)
		local col = Kit.part(g, "Coluna", Vector3.new(H + 10, PW, PW), cf * CFrame.new(px, (H + 10) * 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), MARBLE, Enum.Material.Marble, { Shape = Enum.PartType.Cylinder })
		col:SetAttribute("CollisionRole", "Solid")
		Kit.part(g, "Pedestal", Vector3.new(PW + 6, 6, PW + 6), cf * CFrame.new(px, 3, 0), MARBLE, Enum.Material.Marble)
		for k = 1, 3 do
			Kit.part(g, "AnelDeOuro", Vector3.new(1.4, PW + 1.4, PW + 1.4), cf * CFrame.new(px, k * (H / 3.2), 0) * CFrame.Angles(0, 0, math.rad(90)), GOLD, Enum.Material.Metal, { Shape = Enum.PartType.Cylinder, CanCollide = false })
		end
		-- guardiao alado de cada lado, de frente para quem chega
		local angel = Kit.place("GateAngel", 0, 0, { y = 0, scale = 2.3 }, g)
		if angel then
			local base = cf * CFrame.new(s * (W * 0.5 + PW + 26), 0, 12)
			local gy = Kit.groundAt(base.Position.X, base.Position.Z, base.Position.Y + 80) or base.Position.Y
			base = base + Vector3.new(0, gy - base.Position.Y, 0)
			Kit.part(g, "PedestalDoGuardiao", Vector3.new(30, 10, 20), base * CFrame.new(0, 1, 0), MARBLE, Enum.Material.Marble)
			Kit.part(g, "FrisoDoPedestal", Vector3.new(31, 1.2, 21), base * CFrame.new(0, 6.2, 0), GOLD, Enum.Material.Metal, { CanCollide = false })
			angel.CFrame = base * CFrame.new(0, 6 + angel.Size.Y * 0.5, 0) * CFrame.Angles(0, math.pi + s * math.rad(-14), 0)
			angel:SetAttribute("CollisionRole", "Solid")
		end
	end
	-- arco: segmentos em semicirculo com friso de ouro + aureola no topo
	local R = W * 0.5 + PW * 0.5
	local N = 13
	for k = 0, N - 1 do
		local a0 = math.pi * k / N
		local a1 = math.pi * (k + 1) / N
		local am = (a0 + a1) * 0.5
		local seg = 2 * R * math.sin((a1 - a0) * 0.5) + 1
		local pos = Vector3.new(math.cos(am) * R, H + 8 + math.sin(am) * R, 0)
		Kit.part(g, "Arco", Vector3.new(seg, PW, PW), cf * CFrame.new(pos) * CFrame.Angles(0, 0, am + math.pi * 0.5), MARBLE, Enum.Material.Marble, { CanCollide = false })
		Kit.part(g, "FrisoDourado", Vector3.new(seg, 1.4, PW + 0.8), cf * CFrame.new(pos * ((R - PW * 0.5) / R) + Vector3.new(0, (H + 8) * (1 - (R - PW * 0.5) / R), 0)) * CFrame.Angles(0, 0, am + math.pi * 0.5), GOLD, Enum.Material.Metal, { CanCollide = false })
	end
	Kit.part(g, "Travessa", Vector3.new(W + PW * 2, 10, D), cf * CFrame.new(0, H + 5, 0), MARBLE, Enum.Material.Marble):SetAttribute("CollisionRole", "Solid")
	local halo = Kit.part(g, "Aureola", Vector3.new(1, 30, 30), cf * CFrame.new(0, H + 8 + R + 18, 0) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(0, 0, math.rad(90)), GOLD, Enum.Material.Neon, { Shape = Enum.PartType.Cylinder, CanCollide = false, CastShadow = false, Transparency = 0.2 })
	halo:SetAttribute("Halo", true)
	Kit.glowBillboard(halo, Vector3.zero, 70, Color3.fromRGB(255, 236, 180), 0.45, 6000)
	-- asas estilizadas de prata nas laterais do arco
	for s = -1, 1, 2 do
		for k = 1, 5 do
			Kit.part(g, "Pena", Vector3.new(3, 26 - k * 3, 1), cf * CFrame.new(s * (R + 8 + k * 4), H + 22 + k * 5, 0) * CFrame.Angles(0, 0, math.rad(s * (-30 - k * 9))), SILVER, Enum.Material.Metal, { CanCollide = false })
		end
	end
	if opts and opts.noDoors then
		return
	end
	for s = -1, 1, 2 do
		local hingeCF = cf * CFrame.new(s * W * 0.5, H * 0.5, 0)
		local openCF = hingeCF * CFrame.Angles(0, s * math.rad(95), 0)
		leaf(g, if s < 0 then "FolhaEsquerda" else "FolhaDireita", hingeCF, openCF, function(m, h)
			local cx = -s * W * 0.25
			local slab = Kit.part(m, "Folha", Vector3.new(W * 0.5 - 0.6, H - 1, 3), h * CFrame.new(cx, 0, 0), MARBLE, Enum.Material.Marble)
			slab:SetAttribute("CollisionRole", "Solid")
			for face = -1, 1, 2 do
				Kit.part(m, "Moldura", Vector3.new(W * 0.5 - 4, H - 6, 0.4), h * CFrame.new(cx, 0, face * 1.7), GOLD, Enum.Material.Metal, { CanCollide = false, Transparency = 0 })
				Kit.part(m, "Painel", Vector3.new(W * 0.5 - 7, H - 10, 0.5), h * CFrame.new(cx, 0, face * 1.8), MARBLE, Enum.Material.Marble, { CanCollide = false })
				Kit.part(m, "Asa", Vector3.new(W * 0.3, 2, 0.5), h * CFrame.new(cx, H * 0.18, face * 2.1) * CFrame.Angles(0, 0, math.rad(-s * 25)), GOLD, Enum.Material.Metal, { CanCollide = false })
				Kit.part(m, "Asa", Vector3.new(W * 0.24, 2, 0.5), h * CFrame.new(cx, H * 0.1, face * 2.1) * CFrame.Angles(0, 0, math.rad(-s * 12)), SILVER, Enum.Material.Metal, { CanCollide = false })
			end
		end)
	end
end

-- Arco cerimonial sem portas (mesma linguagem do portao): usado na chegada ao Reino do Ceu
function M.decorArch(spec, parent)
	local gy = Kit.groundAt(spec.center.X, spec.center.Z, spec.rayFrom) or spec.center.Y
	local pos = Vector3.new(spec.center.X, gy - 1, spec.center.Z)
	local cf = CFrame.lookAt(pos, pos + Vector3.new(spec.facing.X, 0, spec.facing.Z))
	local g = Instance.new("Model")
	g.Name = spec.name or "ArcoCerimonial"
	g.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	STYLE[spec.style](g, cf, spec.width, spec.height, { noDoors = true })
	g.Parent = parent
	CollectionService:AddTag(g, "ColossalGate")
	return g
end

---------------------------------------------------------------------------
-- Montagem + logica (servidor)
---------------------------------------------------------------------------
-- spec: { id, label, style, center = Vector3 (x,z), facing = Vector3 (direcao para o destino),
--         width, height, accent, border = { {cf, size}, ... } barreiras extras permanentes }
function M.build(spec, parent)
	local gy = Kit.groundAt(spec.center.X, spec.center.Z) or spec.center.Y
	local pos = Vector3.new(spec.center.X, gy - 1, spec.center.Z)
	local cf = CFrame.lookAt(pos, pos + Vector3.new(spec.facing.X, 0, spec.facing.Z))
	local W, H = spec.width, spec.height
	local g = Instance.new("Model")
	g.Name = "Portao_" .. spec.id
	g.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	g:SetAttribute("GateId", spec.id)
	g:SetAttribute("GateLabel", spec.label)
	g:SetAttribute("GateStyle", spec.style)
	g:SetAttribute("AccentColor", spec.accent)
	g:SetAttribute("State", "Closed")
	g:SetAttribute("OpenStart", 0)
	g:SetAttribute("OpenTime", M.OPEN_TIME)
	STYLE[spec.style](g, cf, W, H)

	-- luz interna (o cliente acende durante a abertura)
	local core = Kit.part(g, "LuzInterna", Vector3.new(W * 0.8, H * 0.8, 1), cf * CFrame.new(0, H * 0.5, -6), spec.accent, Enum.Material.Neon, { CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 1 })
	local sl = Instance.new("SurfaceLight")
	sl.Face = Enum.NormalId.Back
	sl.Angle = 90
	sl.Range = 60
	sl.Brightness = 0
	sl.Color = spec.accent
	sl.Parent = core
	local pl = Kit.pointLight(core, spec.accent, 50, 0, false)
	pl.Name = "Brilho"
	-- poeira na soleira
	local sill = Kit.part(g, "Soleira", Vector3.new(W, 1.2, 10), cf * CFrame.new(0, 0.6, 0), Color3.fromRGB(40, 36, 38), Enum.Material.Slate)
	local att = Instance.new("Attachment")
	att.Parent = sill
	local dust = Instance.new("ParticleEmitter")
	dust.Name = "Poeira"
	dust.Texture = "rbxassetid://104075324509448"
	dust.Color = ColorSequence.new(spec.dust or Color3.fromRGB(150, 140, 136))
	dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 7) })
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) })
	dust.Lifetime = NumberRange.new(1.5, 3)
	dust.Speed = NumberRange.new(3, 9)
	dust.SpreadAngle = Vector2.new(70, 20)
	dust.Shape = Enum.ParticleEmitterShape.Box
	dust.Rate = 0
	dust.Enabled = true
	dust.Parent = att
	-- sons (tocados no cliente quando o estado muda)
	local s1 = Instance.new("Sound")
	s1.Name = "SomAbertura"
	s1.SoundId = "rbxassetid://9118582680"
	s1.Volume = 1
	s1.PlaybackSpeed = 0.55
	s1.RollOffMaxDistance = 700
	s1.RollOffMinDistance = 40
	s1.Parent = core
	local s2 = Instance.new("Sound")
	s2.Name = "SomRonco"
	s2.SoundId = "rbxassetid://9120018411"
	s2.Volume = 0.8
	s2.PlaybackSpeed = 0.6
	s2.RollOffMaxDistance = 900
	s2.RollOffMinDistance = 60
	s2.Parent = core

	-- barreiras: passagem (removida ao abrir) + coroa acima do portao (permanente)
	local passage = invisible(g, "BarreiraDaPassagem", Vector3.new(W + 2, H + 2, 6), cf * CFrame.new(0, H * 0.5, 0))
	invisible(g, "BarreiraCoroa", Vector3.new(W + 120, 700, 8), cf * CFrame.new(0, H + 20 + 350, 0))
	for _, b in ipairs(spec.border or {}) do
		invisible(g, "BarreiraDaFronteira", b.size, b.cf)
	end

	-- selos com prompt dos dois lados
	local prompts = {
		prompt(g, cf * CFrame.new(0, 0.3, 16), spec.label),
		prompt(g, cf * CFrame.new(0, 0.3, -16), spec.label),
	}
	g.Parent = parent

	local function open(player)
		if g:GetAttribute("State") ~= "Closed" then
			return
		end
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hrp or not hum or hum.Health <= 0 then
			return
		end
		local near = false
		for _, pp in ipairs(prompts) do
			if (pp.Parent.Position - hrp.Position).Magnitude < 30 then
				near = true
			end
		end
		if not near then
			return
		end
		local ok = M.canOpen(player, g)
		if not ok then
			return
		end
		g:SetAttribute("State", "Opening")
		g:SetAttribute("OpenStart", Workspace:GetServerTimeNow())
		g:SetAttribute("OpenedBy", player.Name)
		for _, pp in ipairs(prompts) do
			pp.Enabled = false
		end
		task.delay(M.OPEN_TIME * M.BARRIER_AT, function()
			passage:Destroy()
		end)
		task.delay(M.OPEN_TIME + 0.2, function()
			-- estado final autoritativo (quem entrar depois ja ve aberto)
			for _, h in ipairs(g:GetDescendants()) do
				if h:IsA("BasePart") and h.Name == "Dobradica" then
					local o = h:GetAttribute("OpenCF")
					if o then
						h.CFrame = o
					end
				end
			end
			g:SetAttribute("State", "Open")
			for _, pp in ipairs(prompts) do
				pp.Parent.Transparency = 0.85
			end
		end)
	end
	for _, pp in ipairs(prompts) do
		pp.Triggered:Connect(open)
	end
	CollectionService:AddTag(g, "ColossalGate")
	return g
end

return M
