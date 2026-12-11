-- VFXKit V41: efeitos de combate de alta qualidade (texturas proprias geradas em assets/vfx/gen*.py).
-- Camadas no estilo de ARPGs modernos: meia-lua de corte com nucleo branco quente + halo colorido,
-- rastro real da arma, flash/estrela de impacto, linhas de impacto, faiscas alinhadas a velocidade,
-- estilhacos, anel de choque, rachadura incandescente no chao, hit-stop, tremor de camera e numeros de dano.
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")

local VFXKit = {}

VFXKit.TEX = {
	Crescent = "rbxassetid://81562612187549",
	Trail = "rbxassetid://97093057228611",
	Glow = "rbxassetid://111525707427788",
	Flare = "rbxassetid://97557827023738",
	Spark = "rbxassetid://86303642909731",
	Ring = "rbxassetid://127199507766236",
	Burst = "rbxassetid://97931978403784",
	Crack = "rbxassetid://94072284350527",
	Petal = "rbxassetid://104075324509448",
	Smoke = "rbxassetid://130829529699860",
	Flame = "rbxassetid://77428925536590",
	SpeedLines = "rbxassetid://116079471495575",
	Shard = "rbxassetid://92994220869781",
	Line = "rbxassetid://109050871358768",
	-- flipbooks 4x4 autorais (Blender, chama fluida em loop): auras de furia/aurora
	AuraFlame = "rbxassetid://76209386335632",
	AuraWisp = "rbxassetid://122886822363630",
	-- portal cosmico autoral (assets/vfx/cosmic_portal, gerado por vortex.py): bracos espirais, estrias+estrelas, vazio
	CosmicVortexA = "rbxassetid://82279049365770",
	CosmicVortexB = "rbxassetid://127165189065609",
	CosmicVoid = "rbxassetid://101342566041938",
}
local TEX = VFXKit.TEX

local folder
local function getFolder()
	if folder and folder.Parent then
		return folder
	end
	folder = Workspace:FindFirstChild("VFXKit_Live")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "VFXKit_Live"
		folder.Parent = Workspace
	end
	return folder
end

local active = 0
local MAX_ACTIVE = 90
local function budgetOk(pos)
	if active >= MAX_ACTIVE then
		return false
	end
	local cam = Workspace.CurrentCamera
	return not cam or (cam.CFrame.Position - pos).Magnitude < 260
end

local function anchoredPart(name, size, cf)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = size
	p.CFrame = cf
	return p
end

-- Anima uma funcao f(alpha) por 'dur' segundos e destroi 'inst' no fim
local function animate(inst, dur, f)
	dur *= (tonumber(Workspace:GetAttribute("VFXTimeScale")) or 1) -- QA: camera lenta dos efeitos
	active += 1
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local a = (os.clock() - t0) / dur
		if a >= 1 or not inst.Parent then
			conn:Disconnect()
			active = math.max(0, active - 1)
			if inst.Parent then
				inst:Destroy()
			end
			return
		end
		f(a)
	end)
end

local function easeOut(a, p)
	return 1 - (1 - a) ^ (p or 3)
end

-- Plano com textura dos dois lados (SurfaceGui HDR com brilho > 1 para "bloom")
local function texturedPlane(name, cf, size2, texture, color, brightness)
	local p = anchoredPart(name, Vector3.new(size2.X, 0.05, size2.Y), cf)
	local labels = {}
	for _, face in ipairs({ Enum.NormalId.Top, Enum.NormalId.Bottom }) do
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.LightInfluence = 0
		sg.Brightness = brightness or 2
		sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sg.CanvasSize = Vector2.new(512, 512)
		sg.AlwaysOnTop = false
		sg.ZOffset = 1
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromScale(1, 1)
		img.Image = texture
		img.ImageColor3 = color
		img.Parent = sg
		sg.Parent = p
		table.insert(labels, img)
	end
	return p, labels
end

local function billboard(name, pos, size, texture, color, brightness)
	local p = anchoredPart(name, Vector3.new(0.2, 0.2, 0.2), CFrame.new(pos))
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(size, size)
	bb.LightInfluence = 0
	bb.Brightness = brightness or 3
	bb.AlwaysOnTop = false
	bb.Parent = p
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.AnchorPoint = Vector2.new(0.5, 0.5)
	img.Position = UDim2.fromScale(0.5, 0.5)
	img.Size = UDim2.fromScale(1, 1)
	img.Image = texture
	img.ImageColor3 = color
	img.Parent = bb
	return p, bb, img
end

---------------------------------------------------------------------------
-- MEIA-LUA DE CORTE
-- cf: posicao = centro do arco; UpVector = normal do plano do corte; LookVector = frente do arco.
-- sweep = 1 (direita->esquerda) | -1 (esquerda->direita, espelhado)
---------------------------------------------------------------------------
function VFXKit.crescent(cf, radius, color, opts)
	opts = opts or {}
	if not budgetOk(cf.Position) then
		return
	end
	local sweep = opts.sweep or 1
	local dur = opts.duration or 0.32
	-- a imagem e desenhada com o "alto" apontando para tras no SurfaceGui do topo: gira 180 para o arco nascer a frente
	local base = cf * CFrame.Angles(0, math.pi, 0)
	if sweep < 0 then
		base = cf * CFrame.Angles(0, 0, math.pi) -- vira o plano: espelha o arco
	end
	local layers = {
		{ tex = TEX.Crescent, col = color, scale = 1.14, bright = (opts.brightness or 2.4) * 1.6, delay = 0 },
		{ tex = TEX.Crescent, col = color, scale = 1.05, bright = (opts.brightness or 2.4) * 1.3, delay = 0.01 },
		{ tex = TEX.Crescent, col = Color3.new(1, 1, 1):Lerp(color, 0.12), scale = 0.96, bright = 5.5, delay = 0 },
		{ tex = TEX.Crescent, col = color, scale = 0.8, bright = 2.6, delay = 0.03 },
	}
	for _, L in ipairs(layers) do
		local size = radius * 2 * L.scale
		-- imagem: +X = direita do plano, "cima" da imagem = LookVector (o arco nasce a frente)
		local plane, labels = texturedPlane("Crescent", base, Vector2.new(size, size), L.tex, L.col, L.bright)
		for _, img in ipairs(labels) do
			img.ImageTransparency = 1
		end
		plane.Parent = getFolder()
		local spin0 = math.rad(opts.spinFrom or -55)
		local grow = opts.grow or 1.16
		animate(plane, dur + L.delay, function(a)
			local aa = math.clamp((a * (dur + L.delay) - L.delay) / dur, 0, 1)
			local reveal = math.clamp(aa / 0.22, 0, 1)
			local spin = spin0 * (1 - easeOut(math.min(1, aa / 0.35), 3))
			local s = size * (0.88 + (grow - 0.88) * easeOut(aa, 2))
			plane.Size = Vector3.new(s, 0.05, s)
			plane.CFrame = base * CFrame.Angles(0, spin * sweep, 0) * CFrame.new(0, 0, 0)
			local tr = 1 - reveal * (1 - aa ^ 2.2)
			for _, img in ipairs(labels) do
				img.ImageTransparency = math.clamp(tr, 0, 1)
			end
		end)
	end
	if opts.line then
		VFXKit.streakLine(cf.Position + cf.LookVector * radius * 0.4, cf.RightVector * -sweep, radius * 3.2, Color3.new(1, 1, 1):Lerp(color, 0.3), 0.18)
	end
end

-- Linha de corte fina atravessando a tela (golpes pesados)
function VFXKit.streakLine(pos, dir, length, color, dur)
	if not budgetOk(pos) then
		return
	end
	local look = if dir.Magnitude > 0.01 then dir.Unit else Vector3.new(1, 0, 0)
	local cam = Workspace.CurrentCamera
	local up = if cam then (cam.CFrame.Position - pos).Unit else Vector3.new(0, 1, 0)
	local right = look
	local normal = up - right * up:Dot(right)
	if normal.Magnitude < 0.05 then
		normal = Vector3.new(0, 1, 0)
	end
	normal = normal.Unit
	local back = right:Cross(normal)
	local cf = CFrame.fromMatrix(pos, right, normal, back)
	local plane, labels = texturedPlane("SlashLine", cf, Vector2.new(length, length * 0.08), TEX.Line, color, 4)
	plane.Parent = getFolder()
	animate(plane, dur or 0.2, function(a)
		local w = length * (0.4 + 0.6 * easeOut(math.min(1, a / 0.3), 3))
		plane.Size = Vector3.new(w, 0.05, length * 0.08 * (1 - a * 0.7))
		for _, img in ipairs(labels) do
			img.ImageTransparency = a ^ 1.5
		end
	end)
end

---------------------------------------------------------------------------
-- PARTICULAS (emissores reutilizados, disparo por :Emit)
---------------------------------------------------------------------------
local emitterHost
local emitters = {}
local function getEmitterHost()
	if emitterHost and emitterHost.Parent then
		return emitterHost
	end
	emitterHost = anchoredPart("VFXKit_Emitters", Vector3.new(0.2, 0.2, 0.2), CFrame.new(0, -500, 0))
	emitterHost.Parent = getFolder()
	emitters = {}
	return emitterHost
end

local function makeEmitter(key, props)
	local host = getEmitterHost()
	local att = Instance.new("Attachment")
	att.Name = key
	att.Parent = host
	local pe = Instance.new("ParticleEmitter")
	pe.Enabled = false
	pe.LightInfluence = 0
	for k, v in pairs(props) do
		pe[k] = v
	end
	pe.Parent = att
	emitters[key] = { att = att, pe = pe }
	return emitters[key]
end

local function getEmitter(key)
	getEmitterHost()
	local e = emitters[key]
	if e and e.pe.Parent then
		return e
	end
	if key == "Sparks" then
		return makeEmitter(key, {
			Texture = TEX.Spark, Orientation = Enum.ParticleOrientation.VelocityParallel,
			LightEmission = 1, Brightness = 3, Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0.1) }),
			Lifetime = NumberRange.new(0.22, 0.42), Speed = NumberRange.new(34, 72), SpreadAngle = Vector2.new(180, 180),
			Drag = 6, Acceleration = Vector3.new(0, -30, 0),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.2), NumberSequenceKeypoint.new(1, 1) }),
		})
	elseif key == "Shards" then
		return makeEmitter(key, {
			Texture = TEX.Shard, LightEmission = 0.6, Brightness = 2,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0.2) }),
			Lifetime = NumberRange.new(0.4, 0.75), Speed = NumberRange.new(18, 40), SpreadAngle = Vector2.new(180, 180),
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-500, 500), Drag = 3, Acceleration = Vector3.new(0, -60, 0),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.8, 0.1), NumberSequenceKeypoint.new(1, 1) }),
		})
	elseif key == "Petals" then
		return makeEmitter(key, {
			Texture = TEX.Petal, LightEmission = 0.25, Brightness = 1.6,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 0.35) }),
			Lifetime = NumberRange.new(0.8, 1.4), Speed = NumberRange.new(12, 28), SpreadAngle = Vector2.new(180, 180),
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-260, 260), Drag = 4, Acceleration = Vector3.new(0, -5, 0),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.75, 0.15), NumberSequenceKeypoint.new(1, 1) }),
		})
	elseif key == "Smoke" then
		return makeEmitter(key, {
			Texture = TEX.Smoke, LightEmission = 0.05, Brightness = 1,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2), NumberSequenceKeypoint.new(1, 6.5) }),
			Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(6, 16), SpreadAngle = Vector2.new(180, 20),
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40), Drag = 5,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) }),
		})
	elseif key == "Embers" then
		return makeEmitter(key, {
			Texture = TEX.Glow, LightEmission = 1, Brightness = 4,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) }),
			Lifetime = NumberRange.new(0.5, 1.1), Speed = NumberRange.new(8, 22), SpreadAngle = Vector2.new(70, 70),
			Drag = 2, Acceleration = Vector3.new(0, 10, 0),
		})
	end
	return nil
end

function VFXKit.emit(key, pos, count, color, dir)
	if not budgetOk(pos) then
		return
	end
	local e = getEmitter(key)
	if not e then
		return
	end
	e.att.WorldCFrame = if typeof(dir) == "Vector3" and dir.Magnitude > 0.01 then CFrame.lookAt(pos, pos + dir) else CFrame.new(pos)
	if color then
		e.pe.Color = ColorSequence.new(Color3.new(1, 1, 1):Lerp(color, 0.35), color)
	end
	e.pe.EmissionDirection = if typeof(dir) == "Vector3" then Enum.NormalId.Front else Enum.NormalId.Top
	e.pe:Emit(count)
end

---------------------------------------------------------------------------
-- IMPACTO (flash + estrela + linhas radiais + faiscas + estilhacos)
---------------------------------------------------------------------------
function VFXKit.impact(pos, color, power, dir)
	power = power or 1
	if not budgetOk(pos) then
		return
	end
	local p1, _, flare = billboard("ImpactFlare", pos, 7 * power, TEX.Flare, Color3.new(1, 1, 1):Lerp(color, 0.25), 4)
	flare.Rotation = math.random(0, 90)
	p1.Parent = getFolder()
	animate(p1, 0.22, function(a)
		local s = 0.5 + 0.8 * easeOut(a, 4)
		flare.Size = UDim2.fromScale(s, s)
		flare.ImageTransparency = a ^ 1.4
	end)
	local p2, _, burst = billboard("ImpactBurst", pos, 10 * power, TEX.Burst, color, 3)
	burst.Rotation = math.random(0, 360)
	p2.Parent = getFolder()
	animate(p2, 0.26, function(a)
		local s = 0.4 + 0.75 * easeOut(a, 3)
		burst.Size = UDim2.fromScale(s, s)
		burst.ImageTransparency = math.clamp(a * 1.3, 0, 1)
	end)
	local p3, _, glow = billboard("ImpactGlow", pos, 9 * power, TEX.Glow, color, 2)
	p3.Parent = getFolder()
	animate(p3, 0.35, function(a)
		glow.ImageTransparency = 0.25 + 0.75 * a
	end)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 14 * power
	light.Brightness = 4
	light.Parent = p3
	VFXKit.emit("Sparks", pos, math.floor(10 * power + 4), color, dir)
	if power >= 1.2 then
		VFXKit.emit("Shards", pos, math.floor(5 * power), color)
	end
end

---------------------------------------------------------------------------
-- ANEL DE CHOQUE E RACHADURA NO CHAO
---------------------------------------------------------------------------
function VFXKit.shockRing(pos, radius, color, dur, tilt)
	if not budgetOk(pos) then
		return
	end
	local cf = CFrame.new(pos) * (tilt or CFrame.identity)
	local plane, labels = texturedPlane("ShockRing", cf, Vector2.new(radius * 0.3, radius * 0.3), TEX.Ring, color, 2.6)
	plane.Parent = getFolder()
	dur = dur or 0.45
	animate(plane, dur, function(a)
		local s = radius * 2 * (0.15 + 0.85 * easeOut(a, 3))
		plane.Size = Vector3.new(s, 0.05, s)
		for _, img in ipairs(labels) do
			img.ImageTransparency = a ^ 1.6
		end
	end)
end

function VFXKit.groundCrack(pos, radius, color, dur)
	if not budgetOk(pos) then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { getFolder(), Workspace:FindFirstChild("DreamcoreRPGEnemies") or getFolder() }
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl.Character then
			table.insert(params.FilterDescendantsInstances, pl.Character)
		end
	end
	local hit = Workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -14, 0), params)
	local gp = if hit then hit.Position + hit.Normal * 0.32 else pos
	local up = if hit then hit.Normal else Vector3.new(0, 1, 0)
	local right = up:Cross(Vector3.new(0, 0, 1))
	right = if right.Magnitude < 0.01 then Vector3.new(1, 0, 0) else right.Unit
	local cf = CFrame.fromMatrix(gp, right, up) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
	local plane, labels = texturedPlane("GroundCrack", cf, Vector2.new(radius * 2, radius * 2), TEX.Crack, color, 2.2)
	labels[2].Parent.Enabled = false
	plane.Parent = getFolder()
	dur = dur or 1.6
	animate(plane, dur, function(a)
		local pop = easeOut(math.min(1, a / 0.08), 2)
		local s = radius * 2 * (0.7 + 0.3 * pop)
		plane.Size = Vector3.new(s, 0.05, s)
		local fade = math.clamp((a - 0.35) / 0.65, 0, 1)
		labels[1].ImageTransparency = fade ^ 1.2
		labels[1].ImageColor3 = color:Lerp(Color3.fromRGB(90, 40, 30), fade * 0.8)
	end)
	VFXKit.emit("Embers", gp, 14, color)
	VFXKit.emit("Smoke", gp, 4, Color3.fromRGB(210, 190, 200))
end

---------------------------------------------------------------------------
-- RASTRO DA ARMA (Trail entre BladeBase e BladeTip)
---------------------------------------------------------------------------
function VFXKit.attachWeaponTrail(weapon, colorA, colorB, width)
	if not weapon then
		return nil
	end
	local a0 = weapon:FindFirstChild("BladeBase")
	local a1 = weapon:FindFirstChild("BladeTip")
	if not a0 or not a1 then
		return nil
	end
	local old = weapon:FindFirstChild("VFXKitTrail")
	if old then
		old:Destroy()
	end
	local tr = Instance.new("Trail")
	tr.Name = "VFXKitTrail"
	tr.Attachment0 = a0
	tr.Attachment1 = a1
	tr.Texture = TEX.Trail
	tr.TextureMode = Enum.TextureMode.Stretch
	tr.LightEmission = 1
	tr.LightInfluence = 0
	tr.Brightness = 3
	tr.FaceCamera = false
	tr.Lifetime = 0.16
	tr.MinLength = 0.02
	tr.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(0.25, colorA), ColorSequenceKeypoint.new(1, colorB) })
	tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.6, 0.45), NumberSequenceKeypoint.new(1, 1) })
	tr.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, width or 0.35) })
	tr.Enabled = false
	tr.Parent = weapon
	return tr
end

---------------------------------------------------------------------------
-- CAMERA: tremor, hit-stop, flash e linhas de velocidade
---------------------------------------------------------------------------
local shakeAmp, shakeDecay = 0, 6
local shakeBound = false
local function ensureShake()
	if shakeBound then
		return
	end
	shakeBound = true
	RunService:BindToRenderStep("VFXKitShake", Enum.RenderPriority.Camera.Value + 2, function(dt)
		if shakeAmp > 0.005 then
			local cam = Workspace.CurrentCamera
			if cam then
				local t = os.clock() * 55
				local ox = math.noise(t, 0.3) * shakeAmp
				local oy = math.noise(0.7, t) * shakeAmp
				local rz = math.noise(t, 9.1) * shakeAmp * 0.02
				cam.CFrame = cam.CFrame * CFrame.new(ox, oy, 0) * CFrame.Angles(0, 0, rz)
			end
			shakeAmp = math.max(0, shakeAmp - shakeAmp * shakeDecay * dt - dt * 0.05)
		end
	end)
end

function VFXKit.shake(amp, decay)
	ensureShake()
	shakeAmp = math.max(shakeAmp, amp)
	shakeDecay = decay or 7
end

-- Hit-stop: congela por instantes as animacoes locais (lido pelo animador e pelo controle do jogador)
function VFXKit.hitStop(duration)
	local lp = Players.LocalPlayer
	if lp then
		local untilT = os.clock() + (duration or 0.06)
		local cur = tonumber(lp:GetAttribute("HitStopUntil")) or 0
		if untilT > cur then
			lp:SetAttribute("HitStopUntil", untilT)
		end
	end
end

local overlayGui
local function getOverlay()
	if overlayGui and overlayGui.Parent then
		return overlayGui
	end
	local lp = Players.LocalPlayer
	local pg = lp and lp:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return nil
	end
	overlayGui = Instance.new("ScreenGui")
	overlayGui.Name = "VFXKitOverlay"
	overlayGui.IgnoreGuiInset = true
	overlayGui.DisplayOrder = 2
	overlayGui.ResetOnSpawn = false
	overlayGui.Parent = pg
	return overlayGui
end

function VFXKit.screenFlash(color, strength, dur)
	local g = getOverlay()
	if not g then
		return
	end
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = 1 - (strength or 0.35)
	f.Parent = g
	local tw = TweenService:Create(f, TweenInfo.new(dur or 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 })
	tw:Play()
	tw.Completed:Connect(function()
		f:Destroy()
	end)
end

function VFXKit.speedLines(color, dur, strength)
	local g = getOverlay()
	if not g then
		return
	end
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.AnchorPoint = Vector2.new(0.5, 0.5)
	img.Position = UDim2.fromScale(0.5, 0.5)
	img.Size = UDim2.fromScale(1.5, 1.5)
	img.SizeConstraint = Enum.SizeConstraint.RelativeXX
	img.Image = TEX.SpeedLines
	img.ImageColor3 = color or Color3.new(1, 1, 1)
	img.ImageTransparency = 1 - (strength or 0.55)
	img.Parent = g
	local tw = TweenService:Create(img, TweenInfo.new(dur or 0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { ImageTransparency = 1, Size = UDim2.fromScale(1.8, 1.8), Rotation = math.random(-8, 8) })
	tw:Play()
	tw.Completed:Connect(function()
		img:Destroy()
	end)
end

---------------------------------------------------------------------------
-- NUMEROS DE DANO (pop elastico, critico grande com estrela)
---------------------------------------------------------------------------
function VFXKit.damageNumber(pos, amount, color, isCrit)
	if not budgetOk(pos) then
		return
	end
	local p = anchoredPart("DamageNum", Vector3.new(0.2, 0.2, 0.2), CFrame.new(pos + Vector3.new((math.random() - 0.5) * 2.4, 1.2, (math.random() - 0.5) * 2.4)))
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(220, 80)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Parent = p
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.AnchorPoint = Vector2.new(0.5, 0.5)
	lbl.Position = UDim2.fromScale(0.5, 0.5)
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.Font = Enum.Font.FredokaOne
	lbl.Text = tostring(amount)
	lbl.TextScaled = false
	lbl.TextSize = if isCrit then 46 else 30
	lbl.TextColor3 = if isCrit then Color3.fromRGB(255, 236, 160) else Color3.new(1, 1, 1)
	lbl.TextStrokeTransparency = 1
	lbl.Rotation = if isCrit then math.random(-8, 8) else 0
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = if isCrit then 3.2 else 2.2
	stroke.Color = if isCrit then Color3.fromRGB(196, 60, 30) else (color or Color3.fromRGB(120, 60, 120)):Lerp(Color3.new(0, 0, 0), 0.45)
	stroke.Parent = lbl
	if isCrit then
		local grad = Instance.new("UIGradient")
		grad.Color = ColorSequence.new(Color3.fromRGB(255, 250, 220), Color3.fromRGB(255, 170, 70))
		grad.Rotation = 90
		grad.Parent = lbl
	end
	lbl.Parent = bb
	p.Parent = getFolder()
	local start = p.CFrame
	local drift = Vector3.new((math.random() - 0.5) * 2, 0, (math.random() - 0.5) * 2)
	animate(p, if isCrit then 0.95 else 0.75, function(a)
		local pop = if a < 0.12 then 0.4 + 1.1 * (a / 0.12) elseif a < 0.24 then 1.5 - 0.5 * ((a - 0.12) / 0.12) else 1
		lbl.Size = UDim2.fromScale(pop, pop)
		p.CFrame = start + Vector3.new(0, 3.2 * easeOut(a, 2), 0) + drift * a
		local fade = math.clamp((a - 0.6) / 0.4, 0, 1)
		lbl.TextTransparency = fade
		stroke.Transparency = fade
	end)
end

---------------------------------------------------------------------------
-- AURAS POR PERSONAGEM (presas ao tronco; nivel cresce com a hierarquia)
---------------------------------------------------------------------------
function VFXKit.attachAura(torso, cfg)
	if not torso or torso:FindFirstChild("VFXKitAura") then
		return torso and torso:FindFirstChild("VFXKitAura")
	end
	local att = Instance.new("Attachment")
	att.Name = "VFXKitAura"
	att.Position = Vector3.new(0, -(cfg.drop or 0.6), 0)
	att.Parent = torso
	local flame = Instance.new("ParticleEmitter")
	flame.Name = "AuraFlame"
	flame.Texture = TEX.Flame
	flame.LightEmission = cfg.emission or 0.9
	flame.LightInfluence = 0
	flame.Brightness = cfg.brightness or 2.2
	flame.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, cfg.colorA), ColorSequenceKeypoint.new(1, cfg.colorB) })
	flame.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, cfg.size * 0.7), NumberSequenceKeypoint.new(0.4, cfg.size), NumberSequenceKeypoint.new(1, cfg.size * 0.4) })
	flame.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, cfg.alpha or 0.55), NumberSequenceKeypoint.new(1, 1) })
	flame.Lifetime = NumberRange.new(0.5, 0.9)
	flame.Rate = cfg.rate or 10
	flame.Speed = NumberRange.new(2, 5)
	flame.SpreadAngle = Vector2.new(18, 18)
	flame.Acceleration = Vector3.new(0, cfg.rise or 6, 0)
	flame.Shape = Enum.ParticleEmitterShape.Cylinder
	flame.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	flame.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	flame.EmissionDirection = Enum.NormalId.Top
	flame.LockedToPart = false
	flame.ZOffset = -0.5
	flame.Parent = att
	local motes = Instance.new("ParticleEmitter")
	motes.Name = "AuraMotes"
	motes.Texture = TEX.Glow
	motes.LightEmission = 1
	motes.LightInfluence = 0
	motes.Brightness = 3
	motes.Color = ColorSequence.new(cfg.colorB, cfg.colorA)
	motes.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.28 * (cfg.moteSize or 1)), NumberSequenceKeypoint.new(1, 0) })
	motes.Lifetime = NumberRange.new(0.8, 1.6)
	motes.Rate = cfg.moteRate or 6
	motes.Speed = NumberRange.new(1, 3)
	motes.SpreadAngle = Vector2.new(180, 180)
	motes.Acceleration = Vector3.new(0, 3, 0)
	motes.Parent = att
	if cfg.light then
		local pl = Instance.new("PointLight")
		pl.Name = "AuraLight"
		pl.Color = cfg.colorA
		pl.Range = cfg.light
		pl.Brightness = 0.8
		pl.Parent = att
	end
	return att
end

function VFXKit.setAuraIntensity(att, k)
	if not att then
		return
	end
	local flame = att:FindFirstChild("AuraFlame")
	local motes = att:FindFirstChild("AuraMotes")
	local base = att:GetAttribute("BaseRate")
	if not base and flame then
		base = flame.Rate
		att:SetAttribute("BaseRate", base)
		att:SetAttribute("BaseMote", motes and motes.Rate or 0)
	end
	if flame then
		flame.Rate = (base or 8) * k
		flame.Enabled = k > 0.02
	end
	if motes then
		motes.Rate = (att:GetAttribute("BaseMote") or 4) * math.max(0.4, k)
		motes.Enabled = k > 0
	end
	local pl = att:FindFirstChild("AuraLight")
	if pl then
		pl.Brightness = 0.4 + 1.2 * k
		pl.Enabled = k > 0
	end
end


---------------------------------------------------------------------------
-- 09/12: primitivas expostas para as habilidades das evolucoes (EvoAbilitiesFX)
---------------------------------------------------------------------------
VFXKit.animate = animate
VFXKit.easeOut = easeOut
VFXKit.folder = getFolder
VFXKit.budgetOk = budgetOk
VFXKit.part = anchoredPart
function VFXKit.plane(name, cf, size2, texture, color, brightness)
	local p, labels = texturedPlane(name, cf, size2, texture, color, brightness)
	p.Parent = getFolder()
	return p, labels
end
function VFXKit.billboard(name, pos, size, texture, color, brightness)
	local p, bb, img = billboard(name, pos, size, texture, color, brightness)
	p.Parent = getFolder()
	return p, bb, img
end

-- Meia-lua VIAJANTE (mesmas camadas do corte do Tung Tung: halo colorido + nucleo branco quente + rastro).
-- getCF(a, dt) devolve o CFrame no instante a (0..1): LookVector = direcao do voo, o plano do arco fica no XZ local.
function VFXKit.travelCrescent(opts)
	local cf0 = opts.getCF(0, 0)
	if not budgetOk(cf0.Position) then
		if opts.onDone then
			task.spawn(opts.onDone, cf0)
		end
		return
	end
	local color = opts.color
	local radius = opts.radius or 4
	local dur = opts.duration or 0.6
	local layers = {
		{ col = color, scale = 1.18, bright = 4.2 },
		{ col = Color3.new(1, 1, 1):Lerp(color, 0.1), scale = 0.98, bright = 7 },
		{ col = opts.accent or color, scale = 0.8, bright = 3.2 },
	}
	local planes = {}
	for _, L in ipairs(layers) do
		local s = radius * 2 * L.scale
		local p, labels = texturedPlane("TravelCrescent", cf0, Vector2.new(s, s), TEX.Crescent, L.col, L.bright)
		for _, img in ipairs(labels) do
			img.ImageTransparency = 1
		end
		p.Parent = getFolder()
		table.insert(planes, { p = p, labels = labels, s = s })
	end
	local host = planes[1].p
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(-radius * 0.95, 0, radius * 0.15)
	a0.Parent = host
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(radius * 0.95, 0, radius * 0.15)
	a1.Parent = host
	local tr = Instance.new("Trail")
	tr.Attachment0 = a0
	tr.Attachment1 = a1
	tr.Texture = TEX.Trail
	tr.TextureMode = Enum.TextureMode.Stretch
	tr.LightEmission = 1
	tr.LightInfluence = 0
	tr.Brightness = 3
	tr.Lifetime = opts.trailLife or 0.22
	tr.MinLength = 0.05
	tr.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(0.3, color), ColorSequenceKeypoint.new(1, opts.accent or color) })
	tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(0.6, 0.55), NumberSequenceKeypoint.new(1, 1) })
	tr.Parent = host
	local spin = opts.spin or 0
	local petalAcc = 0
	local t0 = os.clock()
	local lastA = 0
	animate(host, dur, function(a)
		local dt = (a - lastA) * dur
		lastA = a
		local cf = opts.getCF(a, dt)
		local reveal = math.clamp(a / 0.12, 0, 1)
		local fade = math.clamp((a - 0.82) / 0.18, 0, 1)
		local grow = 0.75 + 0.35 * easeOut(math.min(1, a / 0.3), 2)
		for i, P in ipairs(planes) do
			local s = P.s * grow
			P.p.Size = Vector3.new(s, 0.05, s)
			P.p.CFrame = cf * CFrame.Angles(0, math.pi + spin * a, 0)
			local tr2 = 1 - reveal * (1 - fade)
			if i == 2 then
				tr2 = math.min(1, tr2 + 0.08)
			end
			for _, img in ipairs(P.labels) do
				img.ImageTransparency = tr2
			end
		end
		petalAcc += dt
		if opts.emitKey and petalAcc > 0.05 then
			petalAcc = 0
			VFXKit.emit(opts.emitKey, cf.Position, opts.emitCount or 2, opts.accent or color)
		end
	end)
	for i = 2, #planes do
		animate(planes[i].p, dur + 0.02, function() end)
	end
	if opts.onDone then
		task.delay(dur * (tonumber(Workspace:GetAttribute("VFXTimeScale")) or 1), function()
			opts.onDone(opts.getCF(1, 0))
		end)
	end
	return os.clock() - t0
end

return VFXKit
