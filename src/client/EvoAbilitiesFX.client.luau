-- Habilidades das evolucoes (09/12) — CLIENTE: entrada/HUD, animacao local, deslocamento planejado do proprio
-- personagem e os efeitos visuais de cada etapa. Nada aqui decide dano: o servidor (EvoAbilityServer) e a autoridade.
-- Identidade por mundo: Sakura (petalas reais, rosa/branco), Vulcao (magma, basalto, brasas), Inferno (sombra, fendas,
-- cosmos), Ceu (luz branca/dourada, penas, espelhos). Cada efeito e registrado por conjuracao e limpo no fim/cancelamento.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local Debris = game:GetService("Debris")

local lp = Players.LocalPlayer
local CombatConfig = require(ReplicatedStorage:WaitForChild("CombatConfig"))
local VFXKit = require(ReplicatedStorage:WaitForChild("VFXKit"))
local EvoAbilities = require(ReplicatedStorage:WaitForChild("EvoAbilities"))
local remotes = ReplicatedStorage:WaitForChild("RPGRemotes", 30)
if not remotes then
	return
end
local CombatAction = remotes:WaitForChild("CombatAction")
local CombatVFXEvent = remotes:WaitForChild("CombatVFXEvent")
local TEX = VFXKit.TEX
local SFX = (CombatConfig.AUDIO and CombatConfig.AUDIO.SFX) or {}

local V3, CF = Vector3.new, CFrame.new
local rad, sin, cos, clamp, rand = math.rad, math.sin, math.cos, math.clamp, math.random

local folder = Instance.new("Folder")
folder.Name = "EvoAbilityFX"
folder.Parent = Workspace

---------------------------------------------------------------------------
-- registro por conjuracao (tudo que nasce e limpo no fim, no cancelamento ou na morte)
---------------------------------------------------------------------------
local casts = {} -- [token] = { objs = {}, conns = {}, data = {} }
local function castOf(token)
	local c = casts[token]
	if not c then
		c = { objs = {}, conns = {}, data = {}, t0 = os.clock() }
		casts[token] = c
	end
	return c
end
local function own(token, inst)
	if token and inst then
		table.insert(castOf(token).objs, inst)
	end
	return inst
end
local function ownConn(token, conn)
	if token then
		table.insert(castOf(token).conns, conn)
	end
	return conn
end
local function cleanup(token, fade)
	local c = casts[token]
	if not c then
		return
	end
	casts[token] = nil
	for _, conn in ipairs(c.conns) do
		conn:Disconnect()
	end
	for _, o in ipairs(c.objs) do
		if o.Parent then
			if fade and o:IsA("BasePart") then
				TweenService:Create(o, TweenInfo.new(0.35), { Transparency = 1 }):Play()
				Debris:AddItem(o, 0.4)
			else
				o:Destroy()
			end
		end
	end
	if c.onEnd then
		pcall(c.onEnd)
	end
end

---------------------------------------------------------------------------
-- utilidades
---------------------------------------------------------------------------
local function part(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = folder
	return p
end
local function tw(inst, t, props, style, dir)
	local x = TweenService:Create(inst, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	x:Play()
	return x
end
local function kill(inst, t)
	Debris:AddItem(inst, t)
end
-- laco por quadro durante 'dur' segundos: fn(a, dt, t)
local function every(token, dur, fn, onDone)
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function(dt)
		local t = os.clock() - t0
		local a = if dur > 0 then clamp(t / dur, 0, 1) else 1
		local ok, err = pcall(fn, a, dt, t)
		if not ok then
			warn("[EvoAbilitiesFX]", err)
			conn:Disconnect()
			return
		end
		if a >= 1 then
			conn:Disconnect()
			if onDone then
				pcall(onDone)
			end
		end
	end)
	ownConn(token, conn)
	return conn
end
local function emitter(parent, props)
	local pe = Instance.new("ParticleEmitter")
	pe.LightEmission = 1
	pe.LightInfluence = 0
	pe.Rate = 0
	for k, v in pairs(props) do
		pe[k] = v
	end
	pe.Parent = parent
	return pe
end
local function ns(...)
	local a = { ... }
	if #a == 1 then
		return NumberSequence.new(a[1])
	end
	local kp = {}
	for i, v in ipairs(a) do
		table.insert(kp, NumberSequenceKeypoint.new((i - 1) / (#a - 1), v))
	end
	return NumberSequence.new(kp)
end
local function cs(a, b)
	return ColorSequence.new(a, b or a)
end
local function light(parent, color, range, bright)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range or 16
	l.Brightness = bright or 2
	l.Shadows = false
	l.Parent = parent
	return l
end
local function rootOf(char)
	return char and char:FindFirstChild("HumanoidRootPart")
end
local rigQuery = nil
local function rig(char)
	rigQuery = rigQuery or ReplicatedStorage:FindFirstChild("SkinRigQuery")
	if not rigQuery or not char then
		return nil
	end
	local ok, r = pcall(function()
		return rigQuery:Invoke(char)
	end)
	return if ok then r else nil
end
local function boneCF(char, name)
	local r = rig(char)
	local b = r and r.bones and r.bones[name]
	if b and b.Parent then
		return b.TransformedWorldCFrame
	end
	return nil
end
local function weaponOf(char, i)
	local r = rig(char)
	local w = r and r.weapons and r.weapons[i or 1]
	return if w and w.Parent then w else nil
end
local function charH(char)
	local r = rig(char)
	return (r and r.H) or 9
end
-- ponta e base da lamina (mundo)
local function bladeEnds(char)
	local w = weaponOf(char, 1)
	if not w then
		local r = rootOf(char)
		local p = if r then r.Position else Vector3.zero
		return p, p + V3(0, 4, 0), nil
	end
	local tip = w:FindFirstChild("BladeTip")
	local base = w:FindFirstChild("BladeBase")
	return if base then base.WorldPosition else w.Position, if tip then tip.WorldPosition else w.Position + w.CFrame.UpVector * w.Size.Y * 0.5, w
end
local function handPos(char, side)
	local b = boneCF(char, side .. "Hand")
	if b then
		return b.Position
	end
	local r = rootOf(char)
	return if r then (r.CFrame * CF(if side == "Left" then -2 else 2, 1, -2)).Position else Vector3.zero
end
local function camPos()
	local c = Workspace.CurrentCamera
	return if c then c.CFrame.Position else Vector3.zero
end
local function near(pos, d)
	return (camPos() - pos).Magnitude < (d or 220)
end
local function shake(pos, amp)
	local d = (camPos() - pos).Magnitude
	if d < 160 then
		VFXKit.shake(amp * clamp(1 - d / 160, 0.15, 1))
	end
end
local function sfx(id, pos, vol, pitch)
	if not id or not near(pos, 160) then
		return
	end
	local p = part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(pos) })
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = vol or 0.6
	s.PlaybackSpeed = pitch or 1
	s.RollOffMaxDistance = 160
	s.Parent = p
	s:Play()
	kill(p, 3)
end
local SWING = "rbxasset://sounds/swordslash.wav"
local LUNGE = "rbxasset://sounds/swordlunge.wav"
local BOOM = SFX.HeavyImpact
local HIT = SFX.Hit
local WHOOSH = SFX.Dash

local function isMe(data)
	return data and data.caster == lp
end
-- FOV do conjurador (sempre volta ao valor original)
local baseFov = nil
local function fovKick(delta, tIn, hold, tOut)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	baseFov = baseFov or cam.FieldOfView
	tw(cam, tIn or 0.15, { FieldOfView = baseFov + delta })
	task.delay((tIn or 0.15) + (hold or 0.1), function()
		tw(cam, tOut or 0.5, { FieldOfView = baseFov })
	end)
end

-- pétala real (peca fina) com cor variada
local PINKS = { Color3.fromRGB(255, 182, 214), Color3.fromRGB(255, 150, 200), Color3.fromRGB(255, 214, 232), Color3.fromRGB(250, 120, 180) }
local function petal(token, size)
	local s = size or 1
	local p = part({ Size = V3(0.55 * s, 0.06, 0.4 * s), Color = PINKS[rand(1, #PINKS)], Material = Enum.Material.SmoothPlastic, Transparency = 0.05 })
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = p
	return own(token, p)
end

-- brasas/rochas
local function rock(token, size, hot)
	local p = part({
		Size = V3(size, size * (0.7 + rand() * 0.5), size * (0.8 + rand() * 0.4)),
		Color = if hot then Color3.fromRGB(60, 22, 14) else Color3.fromRGB(70, 60, 58),
		Material = if hot then Enum.Material.CrackedLava else Enum.Material.Basalt,
	})
	return own(token, p)
end

-- arremesso balistico de um objeto (detritos)
local function toss(token, p, vel, life, spin)
	local p0 = p.Position
	local rot = CFrame.Angles(rand() * 6, rand() * 6, rand() * 6)
	local sp = spin or V3(rand() * 8 - 4, rand() * 8 - 4, rand() * 8 - 4)
	every(token, life, function(a, _, t)
		local pos = p0 + vel * t + V3(0, -55 * t * t, 0)
		p.CFrame = CF(pos) * rot * CFrame.Angles(sp.X * t, sp.Y * t, sp.Z * t)
		if a > 0.7 then
			p.Transparency = (a - 0.7) / 0.3
		end
	end, function()
		p:Destroy()
	end)
end

local function debris(token, pos, n, speed, size, hot)
	for _ = 1, n do
		local r = rock(token, (size or 1) * (0.5 + rand()), hot)
		r.CFrame = CF(pos + V3(rand() * 2 - 1, 0.5, rand() * 2 - 1))
		local dir = V3(rand() * 2 - 1, 0.6 + rand() * 1.2, rand() * 2 - 1).Unit
		toss(token, r, dir * (speed or 40) * (0.5 + rand() * 0.7), 0.8 + rand() * 0.5)
	end
end

-- esfera de luz que expande (explosoes)
local function dome(token, pos, r, color, dur, mat)
	local shell = mat == nil
	local t0 = if shell then 0 else 0.15
	local s = own(token, part({ Shape = Enum.PartType.Ball, Size = V3(1, 1, 1), CFrame = CF(pos), Color = color, Transparency = t0, Material = mat or Enum.Material.ForceField }))
	every(token, dur, function(a)
		local e = 1 - (1 - a) ^ 3
		local d = r * 2 * (0.1 + 0.9 * e)
		s.Size = V3(d, d, d)
		s.Transparency = t0 + (1 - t0) * a ^ 1.2
	end, function()
		s:Destroy()
	end)
	return s
end

-- coluna vertical (pilares de luz/fogo)
local function pillar(token, pos, h, w, color, dur)
	local p = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(h, w, w), CFrame = CF(pos + V3(0, h * 0.5, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = color, Transparency = 0.2 }))
	every(token, dur, function(a)
		local ww = w * (1 + a * 0.6) * (1 - a * 0.7)
		p.Size = V3(h * (0.3 + 0.7 * (1 - (1 - a) ^ 4)), ww, ww)
		p.CFrame = CF(pos + V3(0, p.Size.X * 0.5, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		p.Transparency = 0.2 + 0.8 * a ^ 1.6
	end, function()
		p:Destroy()
	end)
end

-- explosao padrao com camadas (cada mundo passa a paleta)
local function blast(token, pos, r, c1, c2, opts)
	opts = opts or {}
	VFXKit.impact(pos, c1, math.clamp(r / 7, 1, 3.2))
	dome(token, pos, r * 0.75, c2, 0.45)
	dome(token, pos, r * 0.28, Color3.new(1, 1, 1):Lerp(c1, 0.25), 0.16, Enum.Material.Neon)
	VFXKit.shockRing(pos - V3(0, 1.5, 0), r * 1.1, c1, 0.5)
	task.delay(0.08, function()
		VFXKit.shockRing(pos - V3(0, 1.2, 0), r * 0.8, c2, 0.45)
	end)
	if opts.crack ~= false then
		VFXKit.groundCrack(pos, r * 0.7, c1, opts.crackDur or 2.2)
	end
	local fl = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(pos + V3(0, 3, 0)) }))
	local l = light(fl, c1, r * 2.2, 6)
	tw(l, 0.7, { Brightness = 0 })
	kill(fl, 0.8)
end

-- lamina reta feita de partes (espadas de energia/magma/luz)
local function buildBlade(token, len, width, core, edge, mat)
	local m = Instance.new("Model")
	m.Name = "AbilityBlade"
	local blade = part({ Size = V3(width, len, width * 0.22), Color = edge, Material = mat or Enum.Material.Neon, Transparency = 0.1 })
	local coreP = part({ Size = V3(width * 0.4, len * 0.96, width * 0.3), Color = core, Transparency = 0.05 })
	local tip = part({ Size = V3(width * 0.22, width * 0.7, width * 0.7), Color = edge, Material = mat or Enum.Material.Neon })
	local tipMesh = Instance.new("SpecialMesh")
	tipMesh.MeshType = Enum.MeshType.Wedge
	tipMesh.Parent = tip
	local guard = part({ Size = V3(width * 2.6, width * 0.35, width * 0.5), Color = edge:Lerp(Color3.new(0, 0, 0), 0.25), Material = Enum.Material.Metal })
	local grip = part({ Size = V3(width * 0.35, len * 0.16, width * 0.35), Color = Color3.fromRGB(40, 30, 30), Material = Enum.Material.Metal })
	for _, p in ipairs({ blade, coreP, tip, guard, grip }) do
		p.Parent = m
		own(token, p)
	end
	m.Parent = folder
	own(token, m)
	-- pivo no fim do cabo; Y = direcao da lamina
	local function place(cf, k)
		k = k or 1
		local L, W = len * k, width * k
		blade.Size = V3(W, L, W * 0.22)
		coreP.Size = V3(W * 0.4, L * 0.96, W * 0.3)
		tip.Size = V3(W * 0.22, W * 0.9, W * 0.7)
		guard.Size = V3(W * 2.6, W * 0.35, W * 0.5)
		grip.Size = V3(W * 0.35, L * 0.16, W * 0.35)
		grip.CFrame = cf * CF(0, L * 0.08, 0)
		guard.CFrame = cf * CF(0, L * 0.16, 0)
		blade.CFrame = cf * CF(0, L * 0.16 + L * 0.5, 0)
		coreP.CFrame = blade.CFrame
		tip.CFrame = cf * CF(0, L * 0.16 + L + W * 0.45, 0) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(math.pi / 2, 0, 0)
	end
	local function setT(t)
		blade.Transparency = 0.1 + 0.9 * t
		coreP.Transparency = 0.05 + 0.95 * t
		tip.Transparency = t
		guard.Transparency = t
		grip.Transparency = t
	end
	return { model = m, place = place, setT = setT, blade = blade, parts = { blade, coreP, tip, guard, grip } }
end

local function addTrail(token, p, c1, c2, life, w)
	local a0 = Instance.new("Attachment")
	a0.Position = V3(0, -(w or 1), 0)
	a0.Parent = p
	local a1 = Instance.new("Attachment")
	a1.Position = V3(0, w or 1, 0)
	a1.Parent = p
	local tr = Instance.new("Trail")
	tr.Attachment0 = a0
	tr.Attachment1 = a1
	tr.Texture = TEX.Trail
	tr.LightEmission = 1
	tr.LightInfluence = 0
	tr.Lifetime = life or 0.3
	tr.Color = ColorSequence.new(c1, c2)
	tr.Transparency = ns(0.1, 1)
	tr.FaceCamera = true
	tr.Parent = p
	return tr
end

-- voo de um objeto entre dois pontos (com arco opcional), orientado pelo deslocamento
local function fly(token, p, from, to, dur, arcH, onDone, orient)
	local prev = from
	every(token, dur, function(a)
		local pos = from:Lerp(to, a) + V3(0, (arcH or 0) * 4 * a * (1 - a), 0)
		local d = pos - prev
		prev = pos
		if orient and d.Magnitude > 1e-3 then
			p.CFrame = CFrame.lookAt(pos, pos + d) * orient
		else
			p.CFrame = CF(pos) * (p.CFrame - p.CFrame.Position)
		end
	end, onDone)
end

---------------------------------------------------------------------------
-- animacao local do conjurador (o proprio jogador ve o clipe sem atraso de rede)
---------------------------------------------------------------------------
local function setLocalAct(name, speed, t)
	local char = lp.Character
	if not char then
		return
	end
	char:SetAttribute("LAct", name)
	char:SetAttribute("LActS", speed or 1)
	char:SetAttribute("LActT", t or Workspace:GetServerTimeNow())
end

---------------------------------------------------------------------------
-- deslocamento planejado do proprio personagem (sem fisica: o servidor usa o mesmo destino)
---------------------------------------------------------------------------
local mover = nil
local moveToken = nil
local function easeF(e, a)
	if e == "out" then
		return 1 - (1 - a) ^ 3
	elseif e == "in" then
		return a * a
	end
	return a * a * (3 - 2 * a)
end
local stepSignal = RunService.PreSimulation or RunService.Stepped
stepSignal:Connect(function()
	local m = mover
	if not m then
		return
	end
	local char = lp.Character
	local root = rootOf(char)
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		mover = nil
		return
	end
	local a = if m.dur > 0 then clamp((os.clock() - m.c0) / m.dur, 0, 1) else 1
	local e = easeF(m.ease, a)
	local pos = m.from:Lerp(m.to, e)
	if m.kind == "arc" then
		pos += V3(0, (m.apex or 0) * 4 * a * (1 - a), 0)
	end
	local face = m.face or root.CFrame.LookVector
	face = V3(face.X, 0, face.Z)
	if face.Magnitude < 0.05 then
		face = root.CFrame.LookVector
	end
	root.CFrame = CFrame.lookAt(pos, pos + face.Unit)
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	hum.AutoRotate = false
	if a >= 1 and not m.hold then
		mover = nil
		hum.AutoRotate = true
	end
end)

local function onMove(abId, d)
	if typeof(d) ~= "table" then
		return
	end
	local char = lp.Character
	local root = rootOf(char)
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum then
		return
	end
	if d.kind == "face" then
		moveToken = d.token
		if typeof(d.dir) == "Vector3" and d.dir.Magnitude > 0.05 then
			root.CFrame = CFrame.lookAt(root.Position, root.Position + V3(d.dir.X, 0, d.dir.Z))
		end
	elseif d.kind == "release" then
		if moveToken == d.token or moveToken == nil then
			mover = nil
			hum.AutoRotate = true
			if typeof(d.restore) == "CFrame" then
				root.CFrame = d.restore
				root.AssemblyLinearVelocity = Vector3.zero
			end
		end
	elseif typeof(d.to) == "Vector3" then
		moveToken = d.token
		mover = {
			kind = d.kind, from = if typeof(d.from) == "Vector3" then d.from else root.Position, to = d.to,
			dur = tonumber(d.dur) or 0.2, apex = tonumber(d.apex) or 0, ease = d.ease, face = d.face, hold = d.hold == true,
			c0 = os.clock(),
		}
	end
end

---------------------------------------------------------------------------
-- EFEITOS POR HABILIDADE / ETAPA
---------------------------------------------------------------------------
local FX = {}
local SAKURA, SAKURA_W = Color3.fromRGB(255, 140, 200), Color3.fromRGB(255, 238, 248)
local MAGMA, MAGMA_Y, MAGMA_D = Color3.fromRGB(255, 96, 20), Color3.fromRGB(255, 210, 110), Color3.fromRGB(90, 24, 10)
local VOID, VOID_D, BLOOD = Color3.fromRGB(150, 80, 255), Color3.fromRGB(12, 4, 20), Color3.fromRGB(220, 40, 70)
local HOLY, GOLD, SKYB = Color3.fromRGB(255, 252, 238), Color3.fromRGB(255, 214, 120), Color3.fromRGB(160, 214, 255)

-- ========== 1) SAKURA — Energia das Petalas ==========
-- Identidade: uma flor de cerejeira de energia DESABROCHA acima da lamina erguida. Petalas reais (textura com o
-- entalhe da ponta) orbitam a espada e sobem do chao em espiral para alimentar a flor; a carga cresce em 3 pulsos.
-- No golpe descendente a flor se fecha num cometa que deixa um vortice de petalas e, no alvo, abre uma flor gigante
-- no chao (marca de sakura) com explosao, aneis, rachadura rosa e uma chuva lenta de petalas.
local PETAL_TONES = { Color3.fromRGB(255, 196, 222), Color3.fromRGB(255, 168, 208), Color3.fromRGB(255, 224, 238), Color3.fromRGB(252, 142, 192) }
local SAKURA_CORE = Color3.fromRGB(255, 246, 250)
local SAKURA_DEEP = Color3.fromRGB(236, 84, 160)

-- cartao de petala com silhueta real; imagem "cima" (ponta entalhada) = +Z local do plano
local function petalCard(token, len, color, bright)
	local p, labels = VFXKit.plane("SakuraPetalCard", CF(0, -500, 0), Vector2.new(len * 0.74, len), TEX.Petal, color or PETAL_TONES[rand(1, #PETAL_TONES)], bright or 1.6)
	for _, img in ipairs(labels) do
		img.Parent.LightInfluence = 0.25
	end
	if token then
		own(token, p)
	end
	return p, labels
end
-- orienta o cartao: normal 'n', ponta apontando para 'tipDir'
local function petalCF(pos, n, tipDir)
	local z = tipDir - n * tipDir:Dot(n)
	if z.Magnitude < 0.01 then
		z = n:Cross(V3(1, 0, 0))
	end
	z = z.Unit
	local x = n:Cross(z)
	return CFrame.fromMatrix(pos, x, n, z)
end
local function setAlpha(labels, a)
	for _, img in ipairs(labels) do
		img.ImageTransparency = a
	end
end
-- petala solta que flutua (vento leve, queda lenta, giro) e some; nao pertence a conjuracao (termina sozinha)
local function flutter(pos, vel, life, len, color)
	if not VFXKit.budgetOk(pos) then
		return
	end
	local p, labels = petalCard(nil, len or 0.9, color, 1.5)
	local spin = V3(rand() * 6 - 3, rand() * 6 - 3, rand() * 6 - 3)
	local v = vel
	local x = pos
	local t0 = os.clock()
	VFXKit.animate(p, life, function(a)
		local t = os.clock() - t0
		local dt = 1 / 60
		v = v * (1 - 2.6 * dt) + V3(sin(t * 3.1 + len) * 0.6, -6, cos(t * 2.3) * 0.6) * dt
		x += v * dt
		p.CFrame = CF(x) * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
		setAlpha(labels, clamp((a - 0.6) / 0.4, 0, 1))
	end)
end

-- flor de energia em camadas: 5 petalas externas + 5 internas (contra-giro, tom mais profundo) + estames
-- (pontos de luz) + nucleo + halo + raios finos; sempre de frente para a camera para a silhueta ler bem
local function makeBlossom(token, pos, low)
	local B = { petals = {}, inner = {}, stamens = {}, rays = {}, open = 0, scale = 1, spin = 0, pos = pos, bright = 1 }
	for i = 1, 5 do
		local p, labels = petalCard(token, 1.7, if i % 2 == 0 then PETAL_TONES[1] else PETAL_TONES[3], 2.2)
		B.petals[i] = { p = p, labels = labels }
		local q, ql = petalCard(token, 1.1, if i % 2 == 0 then PETAL_TONES[4] else PETAL_TONES[2], 2.6)
		B.inner[i] = { p = q, labels = ql }
	end
	for i = 1, (if low then 0 else 8) do
		local sp, sbb, simg = VFXKit.billboard("SakuraStamen", pos, 0.35, TEX.Glow, SAKURA_CORE, 4)
		own(token, sp)
		B.stamens[i] = { bb = sbb, img = simg, p = sp }
	end
	for i = 1, (if low then 0 else 4) do
		local rp, rl = VFXKit.plane("SakuraRay", CF(pos), Vector2.new(0.5, 6), TEX.Line, SAKURA_W, 2.4)
		own(token, rp)
		B.rays[i] = { p = rp, labels = rl }
	end
	local coreP, coreBB, coreImg = VFXKit.billboard("SakuraCore", pos, 2.4, TEX.Glow, SAKURA_CORE, 5)
	local haloP, haloBB, haloImg = VFXKit.billboard("SakuraHalo", pos, 6, TEX.Glow, SAKURA, 2.2)
	local flareP, flareBB, flareImg = VFXKit.billboard("SakuraFlare", pos, 6, TEX.Flare, SAKURA_W, 3)
	own(token, coreP)
	own(token, haloP)
	own(token, flareP)
	B.core, B.coreBB, B.coreImg = coreP, coreBB, coreImg
	B.halo, B.haloBB, B.haloImg = haloP, haloBB, haloImg
	B.flare, B.flareBB, B.flareImg = flareP, flareBB, flareImg
	B.light = light(coreP, SAKURA, 8, 0)
	function B.update(t)
		local cam = Workspace.CurrentCamera
		local n = if cam then (cam.CFrame.Position - B.pos) else V3(0, 0, 1)
		n = if n.Magnitude > 0.01 then n.Unit else V3(0, 0, 1)
		local u = cam and cam.CFrame.UpVector or V3(0, 1, 0)
		local r = n:Cross(u)
		r = if r.Magnitude > 0.01 then r.Unit else V3(1, 0, 0)
		u = r:Cross(n)
		local o = B.open
		local s = B.scale * (0.35 + 0.65 * o)
		for i, P in ipairs(B.petals) do
			local ang = B.spin + (i - 1) * (math.pi * 2 / 5)
			local dir = r * cos(ang) + u * sin(ang)
			local len = 1.7 * s
			P.p.Size = V3(len * 0.74, 0.05, len)
			P.p.CFrame = petalCF(B.pos + dir * len * (0.18 + 0.32 * o) + n * 0.05 * i, n, dir)
			setAlpha(P.labels, clamp(1 - o * 1.4, 0, 1) * 0.9)
			local Q = B.inner[i]
			local ang2 = -B.spin * 1.4 + (i - 0.5) * (math.pi * 2 / 5)
			local dir2 = r * cos(ang2) + u * sin(ang2)
			local len2 = 1.1 * s * (0.6 + 0.4 * o)
			Q.p.Size = V3(len2 * 0.74, 0.05, len2)
			Q.p.CFrame = petalCF(B.pos + dir2 * len2 * 0.4 + n * (0.35 + 0.03 * i), n, dir2)
			setAlpha(Q.labels, clamp(1 - (o - 0.15) * 1.6, 0, 1))
		end
		for i, St in ipairs(B.stamens) do
			local ang = B.spin * 2.2 + (i - 1) * (math.pi * 2 / #B.stamens)
			local rr = (0.55 + 0.25 * sin(t * 6 + i)) * s
			St.p.CFrame = CF(B.pos + (r * cos(ang) + u * sin(ang)) * rr + n * 0.55)
			local z = (0.25 + 0.35 * o) * B.scale
			St.bb.Size = UDim2.fromScale(z, z)
			St.img.ImageTransparency = clamp(1 - o * 1.2, 0, 1)
		end
		for i, R in ipairs(B.rays) do
			local ang = -B.spin * 0.5 + (i - 1) * (math.pi / 2) + rad(45)
			local dir = r * cos(ang) + u * sin(ang)
			local L = (2 + 7 * o) * B.scale * (0.8 + 0.2 * sin(t * 7 + i * 2))
			R.p.Size = V3(L, 0.05, 0.35 * B.scale)
			R.p.CFrame = CFrame.fromMatrix(B.pos + n * 0.2, dir, n, dir:Cross(n))
			setAlpha(R.labels, clamp(1 - o * 0.75 * B.bright, 0.2, 1))
		end
		B.core.CFrame = CF(B.pos + n * 0.4)
		B.halo.CFrame = CF(B.pos)
		B.flare.CFrame = CF(B.pos + n * 0.3)
		local pulse = 1 + 0.06 * sin(t * 9)
		local cs0 = (0.6 + 2.2 * o) * B.scale * pulse * B.bright
		B.coreBB.Size = UDim2.fromScale(cs0, cs0)
		B.coreImg.ImageTransparency = clamp(0.55 - 0.5 * o, 0, 1)
		local hs = (2 + 5.5 * o) * B.scale * pulse
		B.haloBB.Size = UDim2.fromScale(hs, hs)
		B.haloImg.ImageTransparency = clamp(0.85 - 0.45 * o, 0, 1)
		local fs = (1 + 5 * o) * B.scale * B.bright
		B.flareBB.Size = UDim2.fromScale(fs, fs)
		B.flareImg.Rotation = B.spin * 30
		B.flareImg.ImageTransparency = clamp(0.95 - 0.6 * o * B.bright, 0, 1)
		B.light.Brightness = (0.5 + 3.5 * o) * B.bright
		B.light.Range = 8 + 12 * o
	end
	function B.destroy()
		for _, list in ipairs({ B.petals, B.inner, B.rays }) do
			for _, P in ipairs(list) do
				P.p:Destroy()
			end
		end
		for _, St in ipairs(B.stamens) do
			St.p:Destroy()
		end
		B.core:Destroy()
		B.halo:Destroy()
		B.flare:Destroy()
	end
	return B
end

-- anel de luz que se expande de frente para a camera (pulso de carga)
local function ripplePulse(pos, r0, r1, color)
	if not VFXKit.budgetOk(pos) then
		return
	end
	local cam = Workspace.CurrentCamera
	local n = if cam then (cam.CFrame.Position - pos).Unit else V3(0, 0, 1)
	local p, labels = VFXKit.plane("SakuraPulse", petalCF(pos, n, V3(0, 1, 0)), Vector2.new(r0 * 2, r0 * 2), TEX.Ring, color, 2.6)
	VFXKit.animate(p, 0.42, function(a)
		local e = 1 - (1 - a) ^ 3
		local r = r0 + (r1 - r0) * e
		p.Size = V3(r * 2, 0.05, r * 2)
		setAlpha(labels, a ^ 1.4)
	end)
end

FX["SakuraBladeCharge:charge"] = function(d, token)
	local char = d.char
	local dur = tonumber(d.dur) or 3
	local c = castOf(token)
	local low = (function()
		local ok, q = pcall(function()
			return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
		end)
		return ok and q > 0 and q <= 3
	end)()
	local function orbPos()
		local base, tip = bladeEnds(char)
		local ax = tip - base
		local up = if ax.Magnitude > 0.1 then ax.Unit else V3(0, 1, 0)
		return tip + up * 1.6 + V3(0, 0.6, 0)
	end
	local B = makeBlossom(token, orbPos(), low)
	c.data.blossom = B
	c.data.orbPos = orbPos
	-- petalas orbitando a lamina (aparecem uma a uma)
	local orbit = {}
	local nOrbit = if low then 7 else 12
	for i = 1, nOrbit do
		local p, labels = petalCard(token, 0.95 + rand() * 0.3, nil, 1.7)
		setAlpha(labels, 1)
		orbit[i] = { p = p, labels = labels, off = (i - 1) / nOrbit * math.pi * 2, ring = i % 2, born = 0.12 * i, tilt = rand() * 6 }
	end
	c.data.orbit = orbit
	-- selo no chao
	local r0 = rootOf(char)
	local sigil, sigL = VFXKit.plane("SakuraSigil", CF(r0 and r0.Position - V3(0, 3, 0) or V3()), Vector2.new(12, 12), TEX.Ring, SAKURA, 2)
	own(token, sigil)
	setAlpha(sigL, 1)
	local sigil2, sigL2 = VFXKit.plane("SakuraSigil2", CF(r0 and r0.Position - V3(0, 3, 0) or V3()), Vector2.new(7, 7), TEX.Ring, SAKURA_W, 2.4)
	own(token, sigil2)
	setAlpha(sigL2, 1)
	-- brilho subindo da lamina
	local _, _, w = bladeEnds(char)
	local glowE
	if w then
		glowE = own(token, emitter(w, {
			Texture = TEX.Glow, Color = cs(SAKURA_W, SAKURA), Size = ns(0.5, 0), Lifetime = NumberRange.new(0.4, 0.8), Rate = 4,
			Speed = NumberRange.new(1, 3), Acceleration = V3(0, 8, 0), Shape = Enum.ParticleEmitterShape.Box, Brightness = 3,
		}))
	end
	-- feixes de energia: tres correntes curvas sobem do selo ate a flor e giram com ele
	local beams = {}
	local coreAtt = Instance.new("Attachment")
	coreAtt.Parent = B.core
	for i = 1, (if low then 2 else 3) do
		local ga = Instance.new("Attachment")
		ga.Parent = sigil
		local bm = Instance.new("Beam")
		bm.Attachment0, bm.Attachment1 = ga, coreAtt
		bm.Texture = TEX.Trail
		bm.TextureMode = Enum.TextureMode.Wrap
		bm.TextureLength = 4
		bm.TextureSpeed = 2.2
		bm.LightEmission = 1
		bm.LightInfluence = 0
		bm.Brightness = 2
		bm.FaceCamera = true
		bm.Segments = 16
		bm.Color = ColorSequence.new(SAKURA_DEEP, SAKURA)
		bm.Transparency = NumberSequence.new(1)
		bm.Width0, bm.Width1 = 0.2, 0.2
		bm.Parent = sigil
		beams[i] = { a = ga, b = bm, off = (i - 1) * math.pi * 2 / 3 }
	end
	-- vortice: anel de petalas em helice girando em volta do corpo (aparece na metade da carga)
	local vortex = {}
	for i = 1, (if low then 4 else 9) do
		local p, labels = petalCard(token, 1.05, nil, 1.8)
		setAlpha(labels, 1)
		vortex[i] = { p = p, labels = labels, off = (i - 1) / (if low then 4 else 9) * math.pi * 2, h = (i % 3) / 3 }
	end
	c.data.vortex = vortex
	local me = isMe(d)
	local rp0 = r0 and r0.Position or Vector3.zero
	-- som: a energia sobe em tres ondas (sopro grave subindo de tom) e cintila no pico
	sfx(WHOOSH, rp0, 0.32, 0.45)
	task.delay(1.0, function()
		if casts[token] then
			sfx(WHOOSH, rp0, 0.36, 0.55)
		end
	end)
	task.delay(2.0, function()
		if casts[token] then
			sfx(WHOOSH, rp0, 0.42, 0.68)
		end
	end)
	task.delay(2.6, function()
		if casts[token] then
			sfx(SWING, rp0, 0.3, 1.6)
		end
	end)
	if me then
		fovKick(-5, dur * 0.9, 0.3, 0.4) -- aproxima devagar durante a carga
	end
	local spawnAcc, pulseIdx = 0, 0
	every(token, dur + 1.2, function(_, dt, t)
		if c.data.released then
			return
		end
		local a = clamp(t / dur, 0, 1)
		local ease = a * a * (3 - 2 * a)
		local base, tip = bladeEnds(char)
		local axis = tip - base
		local up = if axis.Magnitude > 0.1 then axis.Unit else V3(0, 1, 0)
		local side = up:Cross(V3(0, 0, 1))
		side = if side.Magnitude > 0.05 then side.Unit else V3(1, 0, 0)
		local side2 = up:Cross(side).Unit
		-- flor: botao -> desabrocha (com pulsos nos segundos 1 e 2) -> pico tremulante
		B.pos = orbPos()
		B.open = clamp(0.08 + 0.92 * ease, 0, 1)
		B.spin += dt * (0.8 + 3.2 * a)
		B.scale = 1 + 0.35 * a
		B.bright = if a >= 0.86 then 1.15 + 0.25 * sin(t * 40) else 1
		B.update(t)
		local pi = math.floor(t)
		if pi > pulseIdx and pi <= 2 then
			pulseIdx = pi
			ripplePulse(B.pos, 1.2, 5 + pi * 2, SAKURA_W)
			if me then
				VFXKit.shake(0.12 + 0.08 * pi)
			end
		end
		-- orbita: raio fecha e velocidade cresce; cada petala acompanha a tangente e tremula
		local rr = 2.4 - 1.1 * ease
		local speed = 2 + 8 * ease
		for i, P in ipairs(orbit) do
			local vis = clamp((t - P.born) / 0.3, 0, 1)
			local ang = P.off + t * speed * (if P.ring == 0 then 1 else -1)
			local h = if P.ring == 0 then 0.35 + 0.25 * sin(t * 1.7 + i) else 0.75 + 0.2 * sin(t * 2.1 + i)
			local radial = side * cos(ang) + side2 * sin(ang)
			local tang = (side * -sin(ang) + side2 * cos(ang)) * (if P.ring == 0 then 1 else -1)
			local pos = base + axis * h + radial * rr * (0.8 + 0.2 * sin(t * 4 + i))
			P.p.CFrame = petalCF(pos, (radial * 0.7 + up * 0.5 + V3(sin(t * 5 + P.tilt), 0, cos(t * 4 + P.tilt)) * 0.3).Unit, tang)
			local s = 0.95 * (0.4 + 0.6 * vis)
			P.p.Size = V3(s * 0.74, 0.05, s)
			setAlpha(P.labels, 1 - vis * 0.95)
		end
		-- correntes de petalas subindo do chao em espiral ate a flor (alimentam a energia)
		spawnAcc += dt
		local rp = rootOf(char)
		if rp and t < dur - 0.25 and spawnAcc >= (if low then 0.32 else 0.19) then
			spawnAcc = 0
			local a0 = rand() * math.pi * 2
			local start = rp.Position + V3(cos(a0) * 7, -2.6, sin(a0) * 7)
			local p, labels = petalCard(token, 0.8, nil, 1.6)
			every(token, 0.85, function(k)
				local goal = B.pos
				local e = k * k
				local swirl = a0 + k * 5
				local rad0 = 7 * (1 - e)
				local pos = start:Lerp(goal, e) + V3(cos(swirl) * rad0 * 0.35, sin(k * math.pi) * 2, sin(swirl) * rad0 * 0.35)
				p.CFrame = CF(pos) * CFrame.Angles(k * 9, k * 7 + a0, k * 5)
				setAlpha(labels, if k < 0.15 then 1 - k / 0.15 else 0)
			end, function()
				p:Destroy()
			end)
		end
		if rp then
			local s1 = 9 + 7 * ease
			sigil.Size = V3(s1, 0.05, s1)
			sigil.CFrame = CF(rp.Position - V3(0, 2.9, 0)) * CFrame.Angles(0, t * 0.9, 0)
			setAlpha(sigL, 0.85 - 0.6 * ease)
			local s2 = 5 + 4 * ease
			sigil2.Size = V3(s2, 0.05, s2)
			sigil2.CFrame = CF(rp.Position - V3(0, 2.85, 0)) * CFrame.Angles(0, -t * 1.6, 0)
			setAlpha(sigL2, 0.9 - 0.55 * ease)
			if not low and rand() < dt * (3 + 10 * a) then
				VFXKit.emit("Petals", rp.Position + V3(rand() * 10 - 5, -2.4, rand() * 10 - 5), 1, SAKURA)
			end
		end
		if glowE then
			glowE.Rate = 4 + 40 * a
		end
		-- feixes: nascem aos 0.5 s, engrossam e espiralam
		for i, Bm in ipairs(beams) do
			local ang = Bm.off + t * (1.2 + 2.5 * a)
			local rad1 = 4 + 3 * ease
			Bm.a.WorldPosition = (rp and rp.Position or B.pos) + V3(cos(ang) * rad1, -2.7, sin(ang) * rad1)
			local vis = clamp((t - 0.5) / 0.6, 0, 1)
			Bm.b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 1 - 0.5 * vis), NumberSequenceKeypoint.new(1, 1 - 0.7 * vis) })
			Bm.b.Width0 = 0.1 + 0.25 * ease
			Bm.b.Width1 = 0.2 + 0.45 * ease
			Bm.b.CurveSize0 = 3 * sin(ang + i)
			Bm.b.CurveSize1 = -2.5 * cos(ang)
		end
		-- vortice de petalas no corpo
		if rp then
			local va = clamp((t - 1.0) / 0.5, 0, 1)
			for i, Vt in ipairs(vortex) do
				local ang = Vt.off + t * (3 + 5 * a)
				local hh = -2 + ((Vt.h + t * 0.45) % 1) * 7
				local rr2 = 4.2 - 1.2 * ease + 0.4 * sin(t * 3 + i)
				local radial = V3(cos(ang), 0, sin(ang))
				local tang = V3(-sin(ang), 0.35, cos(ang)).Unit
				Vt.p.CFrame = petalCF(rp.Position + radial * rr2 + V3(0, hh, 0), (radial + V3(0, 0.6, 0)).Unit, tang)
				setAlpha(Vt.labels, 1 - va * 0.9)
			end
		end
		-- crepitar: faiscas e raios curtos saindo da flor no ultimo terco
		if not low and a > 0.62 and rand() < dt * (6 + 18 * a) then
			local dd = V3(rand() * 2 - 1, rand() * 1.4 - 0.4, rand() * 2 - 1).Unit
			VFXKit.streakLine(B.pos + dd * 1.2, dd, 2 + rand() * 2.5, SAKURA_W, 0.16)
		end
		if a > 0.75 and rand() < dt * 10 then
			VFXKit.emit("Sparks", B.pos, 2, SAKURA_W)
		end
		-- pico: estalo de energia antes do golpe
		if t >= dur - 0.12 and not c.data.peaked then
			c.data.peaked = true
			ripplePulse(B.pos, 1.5, 11, SAKURA_W)
			ripplePulse(B.pos, 1, 7, SAKURA)
			if me then
				VFXKit.screenFlash(SAKURA_W, 0.12, 0.18)
			end
		end
	end)
end

FX["SakuraBladeCharge:release"] = function(d, token)
	local c = castOf(token)
	local char = d.char
	local dir = if typeof(d.dir) == "Vector3" then d.dir else V3(0, 0, -1)
	local launch = tonumber(d.launch) or 0.24
	local flight = tonumber(d.flight) or 0.4
	local tModel = if typeof(d.target) == "Instance" then d.target else nil
	local goal0 = if typeof(d.goal) == "Vector3" then d.goal else (d.from or V3()) + dir * 30
	local B = c.data.blossom
	local orbit = c.data.orbit or {}
	local me = isMe(d)
	local function goalNow()
		local r = tModel and tModel.Parent and tModel:FindFirstChild("HumanoidRootPart")
		if r and r:IsA("BasePart") then
			return r.Position + V3(0, math.min(2.5, r.Size.Y * 0.25), 0)
		end
		return goal0 + V3(0, 1.5, 0)
	end
	-- o corte descendente: meia-lua vertical no caminho da espada
	task.delay(launch * 0.55, function()
		if not casts[token] then
			return
		end
		local r = rootOf(char)
		if r then
			local p = r.Position + dir * 3 + V3(0, 1.5, 0)
			VFXKit.crescent(CFrame.lookAt(p, p + dir) * CFrame.Angles(0, 0, rad(90)), 6.5, SAKURA, { duration = 0.3, line = true })
		end
		sfx(LUNGE, r and r.Position or goal0, 0.7, 1.05)
	end)
	if me then
		fovKick(8, launch + 0.05, 0.12, 0.45)
	end
	task.delay(launch, function()
		if not casts[token] or not B then
			return
		end
		c.data.released = true
		local start = B.pos
		ripplePulse(start, 1.5, 10, SAKURA_W)
		for k = 1, 6 do
			local dd = (dir * 1.4 + V3(rand() * 2 - 1, rand() * 1.2 - 0.3, rand() * 2 - 1)).Unit
			VFXKit.streakLine(start + dd, dd, 4 + rand() * 3, if k % 2 == 0 then SAKURA else SAKURA_W, 0.22)
		end
		VFXKit.emit("Sparks", start, 10, SAKURA_W)
		for _, Vt in ipairs(c.data.vortex or {}) do
			if Vt.p.Parent then
				flutter(Vt.p.Position, (Vt.p.Position - start).Unit * 10 + dir * 14 + V3(0, 4, 0), 1.1, 1.0)
				Vt.p:Destroy()
			end
		end
		if me then
			VFXKit.speedLines(SAKURA_W, 0.35, 0.5)
		end
		local ctrl = start:Lerp(goalNow(), 0.45) + V3(0, 4, 0)
		-- rastro do cometa
		local a0 = Instance.new("Attachment")
		a0.Position = V3(0, 0.9, 0)
		a0.Parent = B.core
		local a1 = Instance.new("Attachment")
		a1.Position = V3(0, -0.9, 0)
		a1.Parent = B.core
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Texture = TEX.Trail
		tr.LightEmission = 1
		tr.Brightness = 3
		tr.Lifetime = 0.32
		tr.Color = ColorSequence.new(SAKURA_CORE, SAKURA)
		tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
		tr.WidthScale = NumberSequence.new(1, 0.2)
		tr.FaceCamera = true
		tr.Parent = B.core
		local w0 = Instance.new("Attachment")
		w0.Position = V3(0, 2.2, 0)
		w0.Parent = B.core
		local w1 = Instance.new("Attachment")
		w1.Position = V3(0, -2.2, 0)
		w1.Parent = B.core
		local tr2 = tr:Clone()
		tr2.Attachment0, tr2.Attachment1 = w0, w1
		tr2.Lifetime = 0.5
		tr2.Brightness = 1.6
		tr2.Color = ColorSequence.new(SAKURA, SAKURA_DEEP)
		tr2.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
		tr2.Parent = B.core
		sfx(WHOOSH, start, 0.6, 1.1)
		local shed = 0
		local prev = start
		every(token, flight, function(a, dt, t)
			local g = goalNow()
			local u = a
			local pos = start:Lerp(ctrl, u):Lerp(ctrl:Lerp(g, u), u)
			B.pos = pos
			B.open = 1 - 0.45 * a -- a flor se fecha em cometa
			B.scale = 1.35 - 0.25 * a
			B.spin += dt * 14
			B.bright = 1.2
			B.update(t + 3)
			local vel = pos - prev
			prev = pos
			-- vortice de petalas em volta do cometa
			local fwd = if vel.Magnitude > 0.01 then vel.Unit else dir
			local s1 = fwd:Cross(V3(0, 1, 0))
			s1 = if s1.Magnitude > 0.05 then s1.Unit else V3(1, 0, 0)
			local s2 = fwd:Cross(s1).Unit
			for i, P in ipairs(orbit) do
				local ang = P.off + t * 16
				local back = (i % 4) * 0.9
				local pp = pos - fwd * back + (s1 * cos(ang) + s2 * sin(ang)) * (1.3 + 0.3 * (i % 3))
				P.p.CFrame = petalCF(pp, (s1 * cos(ang) + s2 * sin(ang)), fwd)
			end
			shed += dt
			if shed > 0.035 then
				shed = 0
				flutter(pos - fwd * 0.6, -fwd * (8 + rand() * 6) + V3(rand() * 6 - 3, rand() * 4, rand() * 6 - 3), 0.9, 0.7 + rand() * 0.4)
			end
		end)
	end)
end

FX["SakuraBladeCharge:impact"] = function(d, token)
	local pos = d.pos
	if typeof(pos) ~= "Vector3" then
		return
	end
	local c = castOf(token)
	-- a flor-cometa e as petalas da orbita se desfazem na explosao
	if c.data.blossom then
		c.data.blossom.destroy()
		c.data.blossom = nil
	end
	for _, P in ipairs(c.data.orbit or {}) do
		if P.p.Parent then
			flutter(P.p.Position, (P.p.Position - pos).Unit * 22 + V3(0, 10, 0), 1.6, 1.0)
			P.p:Destroy()
		end
	end
	local dir = if typeof(d.dir) == "Vector3" then d.dir else V3(0, 0, -1)
	local gy = pos.Y - 2.6
	do
		local hit = Workspace:Raycast(pos + V3(0, 3, 0), V3(0, -14, 0), (function()
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			rp.FilterDescendantsInstances = { folder, VFXKit.folder(), Workspace:FindFirstChild("DreamcoreRPGEnemies") or folder }
			return rp
		end)())
		if hit then
			gy = hit.Position.Y + 0.15
		end
	end
	local gpos = V3(pos.X, gy, pos.Z)
	-- 1) flash + estrela de impacto + faiscas
	VFXKit.impact(pos, SAKURA, 1.9, dir)
	VFXKit.screenFlash(SAKURA_W, if isMe(d) then 0.25 else 0.08, 0.2)
	-- 2) flor de frente para a camera abrindo num estalo
	do
		local cam = Workspace.CurrentCamera
		local n = if cam then (cam.CFrame.Position - pos).Unit else V3(0, 0, 1)
		local r = n:Cross(V3(0, 1, 0))
		r = if r.Magnitude > 0.01 then r.Unit else V3(1, 0, 0)
		local u = r:Cross(n)
		for i = 1, 5 do
			local ang = (i - 1) * math.pi * 2 / 5 + rad(18)
			local dd = r * cos(ang) + u * sin(ang)
			local p, labels = petalCard(nil, 1, SAKURA_W, 3)
			VFXKit.animate(p, 0.42, function(a)
				local e = 1 - (1 - a) ^ 3
				local len = 1 + 6.5 * e
				p.Size = V3(len * 0.74, 0.05, len)
				p.CFrame = petalCF(pos + dd * len * 0.55, n, dd)
				setAlpha(labels, a ^ 1.6)
			end)
		end
	end
	-- 3) flor gigante deitada no chao (marca de sakura) que abre e desvanece
	for i = 1, 5 do
		local ang = (i - 1) * math.pi * 2 / 5 + rand() * 0.2
		local dd = V3(cos(ang), 0, sin(ang))
		local p, labels = petalCard(nil, 1, if i % 2 == 0 then PETAL_TONES[2] else PETAL_TONES[4], 2.2)
		VFXKit.animate(p, 1.4, function(a)
			local e = 1 - (1 - math.min(1, a / 0.25)) ^ 3
			local len = 2 + 7 * e
			p.Size = V3(len * 0.74, 0.05, len)
			p.CFrame = petalCF(gpos + dd * len * 0.5 + V3(0, 0.05 * i, 0), V3(0, 1, 0), dd) * CFrame.Angles(0, a * 0.4, 0)
			setAlpha(labels, clamp((a - 0.45) / 0.55, 0, 1) ^ 1.2 * 0.9 + 0.1)
		end)
	end
	-- 4) aneis no chao + rachadura rosa
	VFXKit.shockRing(gpos + V3(0, 0.3, 0), 14, SAKURA, 0.55)
	VFXKit.shockRing(gpos + V3(0, 0.35, 0), 8, SAKURA_W, 0.4)
	VFXKit.groundCrack(gpos + V3(0, 1, 0), 5.5, SAKURA_DEEP, 1.4)
	-- 5) chuva de petalas: sobem e caem devagar, girando
	for _ = 1, 22 do
		local dv = V3(rand() * 2 - 1, 0.6 + rand() * 1.1, rand() * 2 - 1)
		flutter(pos + V3(0, 0.5, 0), dv.Unit * (18 + rand() * 18), 1.6 + rand() * 0.8, 0.8 + rand() * 0.6)
	end
	VFXKit.emit("Petals", pos, 24, SAKURA)
	VFXKit.emit("Smoke", gpos + V3(0, 0.5, 0), 4, Color3.fromRGB(255, 214, 232))
	-- 6) tornado de petalas subindo em espiral + coluna de luz fina
	do
		local nT = 14
		for i = 1, nT do
			local a0 = i / nT * math.pi * 2
			local p, labels = petalCard(nil, 1.1, nil, 2)
			local delay = (i % 4) * 0.05
			VFXKit.animate(p, 1.3 + delay, function(a)
				local k = clamp((a * (1.3 + delay) - delay) / 1.3, 0, 1)
				local e = 1 - (1 - k) ^ 2
				local ang = a0 + e * 9
				local rr = 6 * (1 - e) + 1.2
				local hh = e * 15
				local pp = gpos + V3(cos(ang) * rr, hh, sin(ang) * rr)
				p.CFrame = petalCF(pp, V3(cos(ang), 0.5, sin(ang)).Unit, V3(-sin(ang), 0.6, cos(ang)).Unit)
				setAlpha(labels, if k <= 0 then 1 else clamp((k - 0.65) / 0.35, 0, 1))
			end)
		end
		local col = VFXKit.part("SakuraColumn", V3(1, 16, 1), CF(gpos + V3(0, 8, 0)))
		col.Shape = Enum.PartType.Cylinder
		col.CFrame = CF(gpos + V3(0, 8, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		col.Size = V3(16, 1.3, 1.3)
		col.Material = Enum.Material.Neon
		col.Color = SAKURA
		col.Transparency = 0.5
		col.Parent = VFXKit.folder()
		VFXKit.animate(col, 0.55, function(a)
			local w = 1.3 * (1 - a) ^ 1.5 + 0.05
			col.Size = V3(16 + 8 * a, w, w)
			col.CFrame = CF(gpos + V3(0, (16 + 8 * a) / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
			col.Transparency = 0.5 + 0.5 * a
		end)
	end
	-- 7) segundo florescer (ressonancia): anel largo e nova rajada de petalas
	task.delay(0.32, function()
		VFXKit.shockRing(gpos + V3(0, 0.4, 0), 20, SAKURA_W, 0.6)
		VFXKit.emit("Petals", gpos + V3(0, 1, 0), 18, SAKURA)
		for _ = 1, 10 do
			local dv = V3(rand() * 2 - 1, 0.3 + rand() * 0.6, rand() * 2 - 1)
			flutter(gpos + V3(0, 1, 0), dv.Unit * (24 + rand() * 12), 1.8, 0.9 + rand() * 0.5)
		end
		shake(gpos, 0.45)
		sfx(SWING, gpos, 0.35, 0.8)
	end)
	if isMe(d) then
		VFXKit.speedLines(SAKURA_W, 0.3, 0.7)
	end
	-- 8) luz do impacto
	local lp0 = VFXKit.part("SakuraImpactLight", V3(0.2, 0.2, 0.2), CF(pos))
	lp0.Parent = VFXKit.folder()
	local L = light(lp0, SAKURA, 26, 6)
	VFXKit.animate(lp0, 0.7, function(a)
		L.Brightness = 6 * (1 - a) ^ 2
	end)
	shake(pos, 1.1)
	if isMe(d) then
		VFXKit.hitStop(0.08)
	end
	sfx(BOOM, pos, 0.75, 1.1)
	sfx(HIT, pos, 0.65, 0.95)
	sfx(SWING, pos, 0.35, 1.7)
end

-- ========== 2a) SAKURA (Evo2) — Evolucao da Energia das Petalas ==========
-- Evolucao visivel da habilidade 1: em vez de orbitar a lamina, as petalas orbitam o CORPO num circulo de 5 m
-- (tres aneis em alturas diferentes), o selo no chao vira uma flor gigante, correntes de energia espiralam do
-- circulo ate a espada, o corpo ganha contorno de energia e uma espada colossal de energia se FORMA em volta da
-- arma (petalas convergem e a lamina cresce do cabo ate a ponta). O corte desce a espada colossal, abre o chao e
-- lanca uma onda de petalas larga; no alvo, uma florada gigante.
do
	local function lowQ()
		local ok, q = pcall(function()
			return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
		end)
		return ok and q > 0 and q <= 3
	end
	local function groundY(pos, ignore)
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = { folder, VFXKit.folder(), Workspace:FindFirstChild("DreamcoreRPGEnemies") or folder, ignore or folder }
		local hit = Workspace:Raycast(pos + V3(0, 6, 0), V3(0, -30, 0), rp)
		return if hit then hit.Position.Y + 0.12 else pos.Y - 2.8
	end
	-- petala deitada no chao (marca), orientada para 'dir'
	local function groundPetal(pos, dir, len, color, bright, life, grow)
		local p, labels = petalCard(nil, len, color, bright or 2)
		local d0 = V3(dir.X, 0, dir.Z)
		d0 = if d0.Magnitude > 0.01 then d0.Unit else V3(0, 0, 1)
		VFXKit.animate(p, life, function(a)
			local e = if grow then 1 - (1 - math.min(1, a / grow)) ^ 3 else 1
			local L = len * (0.2 + 0.8 * e)
			p.Size = V3(L * 0.74, 0.05, L)
			p.CFrame = petalCF(pos + d0 * L * 0.5, V3(0, 1, 0), d0)
			setAlpha(labels, clamp((a - 0.55) / 0.45, 0, 1))
		end)
	end

	-- raio de energia: polilinha quebrada (nucleo branco + halo rosa) que pisca e some; cada chamada e um relampago
	local ZAP_CORE = Color3.fromRGB(255, 244, 252)
	local function zap(a, b, opts)
		opts = opts or {}
		if not VFXKit.budgetOk(a) then
			return
		end
		local segs = opts.segs or 6
		local jit = opts.jitter or (a - b).Magnitude * 0.12
		local w = opts.width or 0.22
		local life = opts.life or 0.14
		local holder = Instance.new("Folder")
		holder.Name = "SakuraZap"
		holder.Parent = VFXKit.folder()
		local ax = b - a
		local n = ax:Cross(V3(0, 1, 0))
		n = if n.Magnitude > 0.01 then n.Unit else V3(1, 0, 0)
		local m = ax:Cross(n)
		m = if m.Magnitude > 0.01 then m.Unit else V3(0, 0, 1)
		local pts = { a }
		for i = 1, segs - 1 do
			local k = i / segs
			local off = (n * (rand() * 2 - 1) + m * (rand() * 2 - 1)) * jit * sin(k * math.pi)
			pts[i + 1] = a:Lerp(b, k) + off
		end
		pts[segs + 1] = b
		local parts = {}
		for i = 1, segs do
			local p1, p2 = pts[i], pts[i + 1]
			local len = (p2 - p1).Magnitude
			local cf = CFrame.lookAt((p1 + p2) / 2, p2)
			local core = VFXKit.part("ZapCore", V3(w, w, len + w), cf)
			core.Material = Enum.Material.Neon
			core.Color = opts.core or ZAP_CORE
			core.Parent = holder
			local halo = VFXKit.part("ZapHalo", V3(w * 3.2, w * 3.2, len + w), cf)
			halo.Material = Enum.Material.Neon
			halo.Color = opts.color or SAKURA
			halo.Transparency = 0.7
			halo.Parent = holder
			parts[#parts + 1] = { core, halo }
			-- galho lateral curto
			if opts.branch and rand() < 0.3 and i < segs then
				local bd = (n * (rand() * 2 - 1) + m * (rand() * 2 - 1) + ax.Unit * 0.5).Unit
				local p3 = p2 + bd * len * 0.7
				local bc = VFXKit.part("ZapBranch", V3(w * 0.6, w * 0.6, len * 0.7), CFrame.lookAt((p2 + p3) / 2, p3))
				bc.Material = Enum.Material.Neon
				bc.Color = opts.color or SAKURA
				bc.Parent = holder
				parts[#parts + 1] = { bc }
			end
		end
		VFXKit.animate(holder, life, function(t)
			local f = if t < 0.35 then 0 else (t - 0.35) / 0.65
			for _, pr in ipairs(parts) do
				pr[1].Transparency = f
				if pr[2] then
					pr[2].Transparency = 0.7 + 0.3 * f
				end
			end
		end)
	end

	-- KATANA DE SAKURA (10/12, referencia: lamina que se desfaz em "mil petalas-lamina" que pegam a luz; faixa de luz que
	-- percorre a arma; brilho em camadas): lamina CURVA (sori) feita de Beams com Bezier — halo, corpo afinando ate a
	-- ponta, corrente de petalas fluindo por DENTRO da lamina, fio branco no gume e faixa de luz varrendo do cabo a
	-- ponta; escamas de petala nos dois fios piscando como laminas que refletem; guarda em flor de 5 petalas; fita
	-- (sageo) que balanca atras do cabo; motes e petalas se desprendendo.
	local function katana(token, L, W, opts)
		opts = opts or {}
		local low = opts.low
		local K = { L = L, W = W, k = 0, a = 0 }
		local host = own(token, part({ Size = V3(W, 0.2, L), Transparency = 1 }))
		K.host = host
		local function att()
			local a = Instance.new("Attachment")
			a.Parent = host
			return a
		end
		local function beam(a0, a1, props)
			local b = Instance.new("Beam")
			b.Attachment0, b.Attachment1 = a0, a1
			b.FaceCamera = true
			b.LightInfluence = 0
			b.Segments = 14
			for k2, v in pairs(props) do
				b[k2] = v
			end
			b.Parent = host
			return b
		end
		local A0, A1 = att(), att()
		local E0, E1 = att(), att()
		local B0, B1 = att(), att()
		local T0, T1 = att(), att()
		K.glow = beam(A0, A1, { Texture = TEX.Glow, TextureMode = Enum.TextureMode.Stretch, Color = ColorSequence.new(SAKURA, SAKURA_W), LightEmission = 1, Brightness = 1.6 })
		K.body = beam(A0, A1, { Color = ColorSequence.new(SAKURA_DEEP, SAKURA), LightEmission = 0.7, Brightness = 2 })
		K.flow = beam(A0, A1, {
			Texture = TEX.Petal, TextureMode = Enum.TextureMode.Static, TextureLength = W * 1.1, TextureSpeed = 1.3,
			Color = ColorSequence.new(SAKURA_W, PETAL_TONES[1]), LightEmission = 1, Brightness = 2.2,
		})
		K.edge = beam(E0, E1, { Color = ColorSequence.new(SAKURA_CORE), LightEmission = 1, Brightness = 4 })
		K.band = beam(B0, B1, { Texture = TEX.Glow, TextureMode = Enum.TextureMode.Stretch, Color = ColorSequence.new(SAKURA_CORE), LightEmission = 1, Brightness = 3, Segments = 4 })
		K.tassel = beam(T0, T1, { Texture = TEX.Trail, TextureMode = Enum.TextureMode.Stretch, Color = ColorSequence.new(SAKURA_DEEP, SAKURA), LightEmission = 0.6, Brightness = 1.5, Segments = 8 })
		K.atts = { A0 = A0, A1 = A1, E0 = E0, E1 = E1, B0 = B0, B1 = B1, T0 = T0, T1 = T1 }
		K.light = light(host, SAKURA, 12, 0)
		K.motes = emitter(host, {
			Texture = TEX.Petal, Color = ColorSequence.new(PETAL_TONES[1], PETAL_TONES[4]), Size = ns(W * 0.28, W * 0.1), Lifetime = NumberRange.new(0.7, 1.3),
			Rate = 0, Speed = NumberRange.new(1, 3), Acceleration = V3(0, -2, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-200, 200),
			Shape = Enum.ParticleEmitterShape.Box, SpreadAngle = Vector2.new(180, 180), Brightness = 1.6, LightEmission = 0.5,
		})
		own(token, K.motes)
		-- escamas (petalas-lamina) nos fios e guarda em flor
		K.scales = {}
		local nS = opts.scales or (if low then 3 else 6)
		for sd = -1, 1, 2 do
			for i = 1, nS do
				local p, labels = petalCard(token, W * 0.55, if i % 2 == 0 then PETAL_TONES[1] else PETAL_TONES[3], 2.4)
				setAlpha(labels, 1)
				table.insert(K.scales, { p = p, labels = labels, s = sd, q = (i - 0.4) / nS * 0.92, ph = rand() * 9, rate = 2 + rand() * 3 })
			end
		end
		K.tsuba = {}
		for i = 1, (if low then 3 else 5) do
			local p, labels = petalCard(token, W * 0.75, if i % 2 == 0 then PETAL_TONES[2] else PETAL_TONES[4], 2.4)
			setAlpha(labels, 1)
			K.tsuba[i] = { p = p, labels = labels }
		end
		K.tasselTip = nil
		local function seqAlpha(b, a0, a1, a)
			b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1 - (1 - a0) * a), NumberSequenceKeypoint.new(1, 1 - (1 - a1) * a) })
		end
		local function setAxisCF(at0, pos, axis, side)
			-- o eixo X do Attachment define a direcao da curva de Bezier
			local up2 = side:Cross(axis)
			up2 = if up2.Magnitude > 0.01 then up2.Unit else V3(0, 1, 0)
			at0.WorldCFrame = CFrame.fromMatrix(pos, axis, up2)
		end
		-- coloca a katana: cabo em 'hilt', lamina na direcao 'u'; k = quanto da lamina existe (0..1); a = opacidade
		function K.set(hilt, u, k, a, t, dt)
			t = t or 0
			local cam = Workspace.CurrentCamera
			local toCam = if cam then (cam.CFrame.Position - hilt).Unit else V3(0, 0, 1)
			local side = u:Cross(toCam)
			side = if side.Magnitude > 0.05 then side.Unit else u:Cross(V3(1, 0, 0)).Unit
			local nrm = side:Cross(u)
			K.hilt, K.u, K.side, K.nrm = hilt, u, side, nrm
			local len = math.max(0.3, L * k)
			local w = W * (0.45 + 0.55 * k)
			local back = -side -- costas da lamina (o gume fica do lado +side)
			local sori = 0.22
			local tip = hilt + u * len + back * (len * 0.06)
			K.tip = tip
			local c0 = (u + back * sori).Unit
			local c1 = (u - back * sori).Unit
			local cs0 = len * 0.36
			setAxisCF(K.atts.A0, hilt, c0, side)
			setAxisCF(K.atts.A1, tip, c1, side)
			for _, b in ipairs({ K.glow, K.body, K.flow }) do
				b.CurveSize0 = cs0
				b.CurveSize1 = cs0
			end
			K.glow.Width0, K.glow.Width1 = w * 2.6, w * 0.7
			K.body.Width0, K.body.Width1 = w, 0.06
			K.flow.Width0, K.flow.Width1 = w * 0.78, w * 0.12
			-- gume: linha fina deslocada para o lado do corte, encontra a ponta
			setAxisCF(K.atts.E0, hilt + side * (w * 0.42), c0, side)
			setAxisCF(K.atts.E1, tip, c1, side)
			K.edge.CurveSize0, K.edge.CurveSize1 = cs0, cs0
			K.edge.Width0, K.edge.Width1 = math.max(0.06, w * 0.09), 0.02
			-- faixa de luz que varre do cabo a ponta (a cada ~1.3 s)
			local ph = (t * 0.75) % 1
			local q0, q1 = math.max(0, ph - 0.07), math.min(1, ph + 0.07)
			local function onBlade(q)
				-- aproximacao da curva: ponto na corda + arqueamento parabolico para as costas
				return hilt + u * (len * q) + back * (len * 0.06 * q) + back * (len * sori * 0.75 * q * (1 - q))
			end
			K.onBlade = onBlade
			setAxisCF(K.atts.B0, onBlade(q0), u, side)
			setAxisCF(K.atts.B1, onBlade(q1), u, side)
			K.band.Width0 = w * 1.5 * (1 - q0 * 0.7)
			K.band.Width1 = w * 1.5 * (1 - q1 * 0.7)
			-- fita: presa embaixo do cabo, a ponta solta segue com atraso (mola)
			local tA = hilt - u * (L * 0.16)
			local rest = tA - u * (L * 0.18) + V3(0, -L * 0.12, 0)
			K.tasselTip = if K.tasselTip then K.tasselTip:Lerp(rest, clamp((dt or 0.016) * 6, 0, 1)) else rest
			setAxisCF(K.atts.T0, tA, (-u + V3(0, -0.3, 0)).Unit, side)
			setAxisCF(K.atts.T1, K.tasselTip, (-u + V3(0, -0.6, 0)).Unit, side)
			K.tassel.Width0, K.tassel.Width1 = W * 0.22, W * 0.08
			K.tassel.CurveSize0, K.tassel.CurveSize1 = L * 0.08, L * 0.05
			-- opacidades
			local pz = 0.08 * sin(t * 9)
			seqAlpha(K.glow, 0.5 - pz, 0.75, a)
			seqAlpha(K.body, 0.22, 0.12, a)
			seqAlpha(K.flow, 0.05, 0.25, a)
			seqAlpha(K.edge, 0, 0, a)
			seqAlpha(K.band, 0.15, 0.15, a * (if k >= 1 then 1 else 0))
			seqAlpha(K.tassel, 0.1, 0.6, a)
			-- host acompanha a lamina (luz e particulas)
			host.Size = V3(w, 0.2, len)
			host.CFrame = CFrame.fromMatrix(onBlade(0.5), side, nrm, -u)
			K.light.Brightness = 3.5 * a
			K.light.Range = 10 + L * 0.6
			K.motes.Rate = (if low then 3 else 10) * a
			-- escamas brilhando
			for _, S in ipairs(K.scales) do
				local q = S.q
				local wq = w * (1 - q * 0.85)
				local pos = onBlade(q * k) + side * S.s * (wq * 0.5)
				local out = (side * S.s * 0.8 + u * 0.6).Unit
				local vis = clamp((k - q) / 0.15, 0, 1) * a
				local glint = 0.5 + 0.5 * sin(t * S.rate + S.ph)
				local ln = W * (0.5 + 0.12 * glint) * (1 - q * 0.45)
				S.p.Size = V3(ln * 0.74, 0.05, ln)
				S.p.CFrame = petalCF(pos + out * ln * 0.35, nrm, out)
				setAlpha(S.labels, 1 - vis * (0.55 + 0.43 * glint))
			end
			-- guarda em flor perpendicular a lamina
			for i, G in ipairs(K.tsuba) do
				local ang = (i - 1) * math.pi * 2 / #K.tsuba + t * 0.8
				local dd = (side * cos(ang) + nrm * sin(ang))
				local ln = W * 0.8 * a
				G.p.Size = V3(math.max(0.05, ln * 0.74), 0.05, math.max(0.05, ln))
				G.p.CFrame = petalCF(hilt + dd * ln * 0.42, u, dd)
				setAlpha(G.labels, 1 - a * 0.92)
			end
		end
		function K.dissolve(vel)
			for _, S in ipairs(K.scales) do
				if S.p.Parent then
					flutter(S.p.Position, (vel or Vector3.zero) * 0.3 + V3(rand() * 10 - 5, 5 + rand() * 6, rand() * 10 - 5), 1.2, 0.9)
					S.p:Destroy()
				end
			end
			for _, G in ipairs(K.tsuba) do
				G.p:Destroy()
			end
			-- a lamina vira uma nuvem de petalas no formato dela
			if K.onBlade then
				for q = 0.1, 0.95, (if low then 0.3 else 0.15) do
					flutter(K.onBlade(q), (vel or Vector3.zero) * 0.25 + V3(rand() * 8 - 4, 4 + rand() * 5, rand() * 8 - 4), 1.1, W * 0.5)
				end
			end
			local t0 = os.clock()
			local conn
			conn = RunService.RenderStepped:Connect(function()
				local a = 1 - (os.clock() - t0) / 0.25
				if a <= 0 or not host.Parent then
					conn:Disconnect()
					if host.Parent then
						host:Destroy()
					end
					return
				end
				seqAlpha(K.glow, 0.5, 0.75, a)
				seqAlpha(K.body, 0.22, 0.12, a)
				seqAlpha(K.flow, 0.05, 0.25, a)
				seqAlpha(K.edge, 0, 0, a)
				seqAlpha(K.band, 0.15, 0.15, 0)
				seqAlpha(K.tassel, 0.1, 0.6, a)
			end)
			K.motes.Rate = 0
		end
		return K
	end

	FX["SakuraPetalEvolution:charge"] = function(d, token)
		local char = d.char
		local dur = tonumber(d.dur) or 4.4
		local R = tonumber(d.r) or 17.8
		local c = castOf(token)
		local low = lowQ()
		local me = isMe(d)
		local r0 = rootOf(char)
		if not r0 then
			return
		end
		local gy = groundY(r0.Position, char)
		-- 1) selo: dois aneis + flor gigante deitada (5 petalas) que cresce ate o raio da orbita
		local sig1, sL1 = VFXKit.plane("SakuraEvoSigil", CF(r0.Position), Vector2.new(4, 4), TEX.Ring, SAKURA, 2.2)
		local sig2, sL2 = VFXKit.plane("SakuraEvoSigil2", CF(r0.Position), Vector2.new(4, 4), TEX.Ring, SAKURA_W, 2.4)
		own(token, sig1)
		own(token, sig2)
		local floor = {}
		for i = 1, 5 do
			local p, labels = petalCard(token, 2, if i % 2 == 0 then PETAL_TONES[2] else PETAL_TONES[4], 1.8)
			floor[i] = { p = p, labels = labels }
		end
		-- 2) tres aneis de petalas em volta do corpo inteiro (raio ~5 m, ~4 m e ~3 m; alturas baixa/media/alta)
		local rings = {
			{ n = if low then 6 else 11, r = R, h = 0.6, sp = 1 },
			{ n = if low then 5 else 9, r = R * 0.78, h = 3.2, sp = -1.25 },
			{ n = if low then 0 else 7, r = R * 0.55, h = 6.5, sp = 1.6 },
		}
		local orb = {}
		for ri, rg in ipairs(rings) do
			for i = 1, rg.n do
				local p, labels = petalCard(token, 1.9 + rand() * 0.5, nil, 1.9)
				setAlpha(labels, 1)
				table.insert(orb, { p = p, labels = labels, ring = rg, off = (i - 1) / rg.n * math.pi * 2 + ri, born = 0.25 + ri * 0.35 + i * 0.04, wob = rand() * 6 })
			end
		end
		c.data.orb = orb
		-- 3) correntes espirais do circulo ate a ponta da espada
		local tipAtt = Instance.new("Attachment")
		local tipHost = own(token, VFXKit.part("SakuraEvoTip", V3(0.2, 0.2, 0.2), CF(r0.Position)))
		tipHost.Parent = VFXKit.folder()
		tipAtt.Parent = tipHost
		local beams = {}
		for i = 1, (if low then 2 else 4) do
			local ga = Instance.new("Attachment")
			ga.Parent = sig1
			local bm = Instance.new("Beam")
			bm.Attachment0, bm.Attachment1 = ga, tipAtt
			bm.Texture = TEX.Trail
			bm.TextureMode = Enum.TextureMode.Wrap
			bm.TextureLength = 5
			bm.TextureSpeed = 2.6
			bm.LightEmission = 1
			bm.LightInfluence = 0
			bm.Brightness = 2
			bm.FaceCamera = true
			bm.Segments = 20
			bm.Color = ColorSequence.new(SAKURA_DEEP, SAKURA_W)
			bm.Transparency = NumberSequence.new(1)
			bm.Parent = sig1
			beams[i] = { a = ga, b = bm, off = (i - 1) * math.pi * 2 / (if low then 2 else 4) }
		end
		-- 4) corpo emitindo energia: contorno + brilho subindo do tronco + luz
		local hl = Instance.new("Highlight")
		hl.Adornee = char
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.FillColor = SAKURA
		hl.OutlineColor = SAKURA_W
		hl.FillTransparency = 1
		hl.OutlineTransparency = 1
		hl.Parent = char
		own(token, hl)
		local bodyE = own(token, emitter(r0, {
			Texture = TEX.Glow, Color = cs(SAKURA_W, SAKURA), Size = ns(1.1, 0), Lifetime = NumberRange.new(0.5, 0.9), Rate = 0,
			Speed = NumberRange.new(2, 5), Acceleration = V3(0, 10, 0), Shape = Enum.ParticleEmitterShape.Box, Brightness = 2.4,
			SpreadAngle = Vector2.new(25, 25),
		}))
		local bodyL = own(token, light(r0, SAKURA, 14, 0))
		local _, _, w = bladeEnds(char)
		local swE
		if w then
			swE = own(token, emitter(w, {
				Texture = TEX.Glow, Color = cs(SAKURA_W, SAKURA), Size = ns(0.6, 0), Lifetime = NumberRange.new(0.3, 0.6), Rate = 0,
				Speed = NumberRange.new(1, 2), Shape = Enum.ParticleEmitterShape.Box, Brightness = 3,
			}))
		end
		-- som em camadas: tres ondas de energia + cintilar perto do fim
		local p0 = r0.Position
		sfx(WHOOSH, p0, 0.38, 0.4)
		for k, tk in ipairs({ 1.3, 2.5, 3.6 }) do
			task.delay(tk, function()
				if casts[token] then
					sfx(WHOOSH, p0, 0.38 + 0.06 * k, 0.45 + 0.12 * k)
				end
			end)
		end
		task.delay(dur - 0.5, function()
			if casts[token] then
				sfx(SWING, p0, 0.32, 1.7)
			end
		end)
		if me then
			fovKick(7, 1.6, dur - 1.9, 0.5) -- abre o quadro para mostrar a orbita de 5 m
		end
		local streamAcc, pulse = 0, 0
		every(token, dur + 1.5, function(_, dt, t)
			if c.data.released then
				return
			end
			local a = clamp(t / dur, 0, 1)
			local ease = a * a * (3 - 2 * a)
			local rp = rootOf(char)
			if not rp then
				return
			end
			local center = V3(rp.Position.X, gy, rp.Position.Z)
			local _, tip = bladeEnds(char)
			tipHost.CFrame = CF(tip)
			c.data.tip = tip
			-- selo crescendo
			local grow = 1 - (1 - clamp(t / 0.9, 0, 1)) ^ 3
			local s1 = R * 2.1 * grow
			sig1.Size = V3(s1, 0.05, s1)
			sig1.CFrame = CF(center + V3(0, 0.08, 0)) * CFrame.Angles(0, t * 0.5, 0)
			setAlpha(sL1, 0.85 - 0.5 * ease)
			local s2 = R * 1.3 * grow
			sig2.Size = V3(s2, 0.05, s2)
			sig2.CFrame = CF(center + V3(0, 0.1, 0)) * CFrame.Angles(0, -t * 0.9, 0)
			setAlpha(sL2, 0.9 - 0.5 * ease)
			for i, F in ipairs(floor) do
				local ang = (i - 1) * math.pi * 2 / 5 + t * 0.35
				local dd = V3(cos(ang), 0, sin(ang))
				local L = R * 0.95 * grow
				F.p.Size = V3(L * 0.74, 0.05, L)
				F.p.CFrame = petalCF(center + dd * L * 0.5 + V3(0, 0.12 + i * 0.01, 0), V3(0, 1, 0), dd)
				setAlpha(F.labels, 0.92 - 0.5 * ease)
			end
			-- orbita das petalas em volta do corpo
			local spd = 0.8 + 2.4 * ease
			for i, P in ipairs(orb) do
				local vis = clamp((t - P.born) / 0.4, 0, 1)
				local rg = P.ring
				local ang = P.off + t * spd * rg.sp
				local radial = V3(cos(ang), 0, sin(ang))
				local tang = V3(-sin(ang), 0, cos(ang)) * (if rg.sp > 0 then 1 else -1)
				local h = rg.h + sin(t * 2 + P.wob) * 0.8 + ease * 1.5
				local rr = rg.r * (1 - 0.12 * ease) * (0.92 + 0.08 * sin(t * 3 + i))
				P.p.CFrame = petalCF(center + radial * rr + V3(0, h, 0), (V3(0, 1, 0) + radial * 0.5 + V3(sin(t * 4 + P.wob), 0, 0) * 0.3).Unit, tang)
				setAlpha(P.labels, 1 - vis * 0.95)
			end
			-- correntes espirais
			for i, Bm in ipairs(beams) do
				local ang = Bm.off + t * (0.9 + 2 * ease)
				Bm.a.WorldPosition = center + V3(cos(ang) * R * 0.95, 0.3, sin(ang) * R * 0.95)
				local vis = clamp((t - 0.8) / 0.8, 0, 1)
				Bm.b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 1 - 0.55 * vis), NumberSequenceKeypoint.new(1, 1 - 0.8 * vis) })
				Bm.b.Width0 = 0.15 + 0.4 * ease
				Bm.b.Width1 = 0.3 + 0.8 * ease
				Bm.b.CurveSize0 = 8 * sin(ang + i)
				Bm.b.CurveSize1 = -6 * cos(ang)
			end
			-- petalas subindo em espiral do circulo ate a espada
			streamAcc += dt
			if t > 0.6 and t < dur - 0.2 and streamAcc >= (if low then 0.3 else 0.14) then
				streamAcc = 0
				local a0 = rand() * math.pi * 2
				local from = center + V3(cos(a0) * R, 0.5, sin(a0) * R)
				local p, labels = petalCard(token, 1, nil, 1.8)
				every(token, 1.0, function(k)
					local tp = c.data.tip or from
					local e = k * k
					local sw = a0 + k * 4
					local rad0 = R * (1 - e)
					local pos = V3(center.X + cos(sw) * rad0, from.Y + (tp.Y - from.Y) * e, center.Z + sin(sw) * rad0)
					pos = pos:Lerp(tp, e * e)
					p.CFrame = petalCF(pos, V3(cos(sw), 0.6, sin(sw)).Unit, V3(-sin(sw), 0.5, cos(sw)).Unit)
					setAlpha(labels, if k < 0.12 then 1 - k / 0.12 else (if k > 0.9 then (k - 0.9) / 0.1 else 0))
				end, function()
					p:Destroy()
				end)
			end
			-- corpo e espada acendendo, pulsos de energia
			local pz = 0.5 + 0.5 * sin(t * 6)
			hl.FillTransparency = 1 - (0.12 + 0.18 * pz) * ease
			hl.OutlineTransparency = 1 - 0.85 * ease
			bodyE.Rate = 30 * ease
			bodyL.Brightness = 3 * ease
			bodyL.Range = 12 + 8 * ease
			if swE then
				swE.Rate = 10 + 50 * ease
			end
			local pi = math.floor(t / 1.2)
			if pi > pulse and pi <= 3 then
				pulse = pi
				VFXKit.shockRing(center + V3(0, 0.3, 0), R * (0.8 + 0.1 * pi), SAKURA, 0.5)
				VFXKit.emit("Petals", center + V3(0, 0.5, 0), 6 + pi * 3, SAKURA)
				if me then
					VFXKit.shake(0.12 + 0.06 * pi)
				end
			end
			if not low and a > 0.7 and rand() < dt * 16 then
				local dd = V3(rand() * 2 - 1, rand() * 2 - 0.6, rand() * 2 - 1).Unit
				VFXKit.streakLine(tip + dd * 1.5, dd, 3 + rand() * 4, SAKURA_W, 0.16)
			end
			if a > 0.45 and rand() < dt * (if low then 1.5 else 4 + 5 * a) then
				local ang = rand() * math.pi * 2
				zap(center + V3(cos(ang) * R * 0.95, 0.3, sin(ang) * R * 0.95), rp.Position + V3(0, 2 + rand() * 3, 0), { segs = 7, jitter = 2.2, width = 0.16, life = 0.12, branch = true })
			end
		end)
	end

	-- espada colossal = katana de sakura gigante; petalas convergem e a lamina cresce do cabo a ponta, raios no gume
	FX["SakuraPetalEvolution:blade"] = function(d, token)
		local char = d.char
		local c = castOf(token)
		local L = tonumber(d.len) or 24
		local formT = tonumber(d.formT) or 2
		local low = lowQ()
		local me = isMe(d)
		local K = katana(token, L, 3.6, { low = low, scales = if low then 4 else 9 })
		-- petalas que constroem a lamina (vem de fora e se encaixam ao longo dela)
		local spiral = {}
		for i = 1, (if low then 6 else 12) do
			local p, labels = petalCard(token, 1.3, nil, 2.2)
			setAlpha(labels, 1)
			spiral[i] = { p = p, labels = labels, off = i / (if low then 6 else 12) }
		end
		c.data.giant = K
		sfx(SWING, (rootOf(char) or K.host).Position, 0.45, 0.6)
		local t0 = os.clock()
		local zapAcc = 0
		local conn
		conn = RunService.RenderStepped:Connect(function(dt)
			if not K.host.Parent or c.data.giant ~= K then
				conn:Disconnect()
				return
			end
			local t = os.clock() - t0
			local f = clamp(t / formT, 0, 1)
			local e = 1 - (1 - f) ^ 3
			local base, tip = bladeEnds(char)
			local ax = tip - base
			local up = if ax.Magnitude > 0.1 then ax.Unit else V3(0, 1, 0)
			local hilt = base + up * 0.4
			K.set(hilt, up, math.max(0.02, e), clamp(0.25 + e, 0, 1), t, dt)
			local side, nrm = K.side, K.nrm
			-- construcao: petalas vem de fora, depois espiralam ao longo da lamina
			for i, S in ipairs(spiral) do
				local k = (S.off + t * 0.5) % 1
				local ang = t * 6 + i * 1.9
				local target = K.onBlade(k * e) + (side * cos(ang) + nrm * sin(ang)) * (3.6 * 0.9)
				if f < 1 then
					S.from = S.from or (hilt + (side * cos(ang) + nrm * sin(ang)) * 16 + up * rand() * 6)
					local q = clamp(f * 1.6 - i * 0.04, 0, 1)
					target = S.from:Lerp(target, q * q)
				end
				S.p.CFrame = petalCF(target, (side * cos(ang) + nrm * sin(ang)), up)
				setAlpha(S.labels, 0.08)
			end
			-- raios: correm pelo gume e saltam da lamina para o ar
			zapAcc += dt
			if f > 0.3 and zapAcc >= (if low then 0.18 else 0.08) then
				zapAcc = 0
				local q0 = rand() * 0.75
				local q1 = math.min(1, q0 + 0.12 + rand() * 0.2)
				local sd = if rand() < 0.6 then 1 else -1
				zap(K.onBlade(q0 * e) + side * sd * 1.6, K.onBlade(q1 * e) + side * sd * 1.2, { segs = 5, jitter = 0.9, width = 0.12, life = 0.1 })
				if rand() < 0.4 then
					local from = K.onBlade((0.2 + rand() * 0.75) * e) + side * sd * 1.6
					local out = (side * sd + up * (rand() * 0.8) + nrm * (rand() * 0.6 - 0.3)).Unit
					zap(from, from + out * (3 + rand() * 4), { segs = 4, jitter = 0.8, width = 0.1, life = 0.1, branch = true })
				end
			end
		end)
		ownConn(token, conn)
		-- espada pronta: raio desce do ceu ate a ponta, estalo de luz percorre a lamina
		task.delay(formT, function()
			if not casts[token] or not K.tip then
				return
			end
			zap(K.tip + V3(rand() * 4 - 2, 30, rand() * 4 - 2), K.tip, { segs = 9, jitter = 3, width = 0.35, life = 0.22, branch = true })
			ripplePulse(K.onBlade(0.5), 2, 12, SAKURA_W)
			VFXKit.emit("Sparks", K.tip, 12, SAKURA_W)
			sfx(BOOM, K.tip, 0.35, 1.6)
			sfx(SWING, K.tip, 0.4, 1.4)
			if me then
				VFXKit.screenFlash(SAKURA_W, 0.14, 0.18)
				VFXKit.shake(0.3)
			end
		end)
	end

	FX["SakuraPetalEvolution:release"] = function(d, token)
		local c = castOf(token)
		local char = d.char
		local dir = if typeof(d.dir) == "Vector3" then d.dir else V3(0, 0, -1)
		local start = if typeof(d.start) == "Vector3" then d.start else V3()
		local endPos = if typeof(d.endPos) == "Vector3" then d.endPos else start + dir * 30
		local slam = tonumber(d.slam) or 0.38
		local flight = tonumber(d.flight) or 0.5
		local len = tonumber(d.len) or (endPos - start).Magnitude
		local me = isMe(d)
		local low = lowQ()
		sfx(WHOOSH, start, 0.6, 0.7)
		task.delay(slam * 0.6, function()
			if casts[token] then
				sfx(LUNGE, start, 0.8, 0.8)
			end
		end)
		-- petalas da orbita sao sugadas para a espada no instante do golpe
		c.data.released = true
		for _, P in ipairs(c.data.orb or {}) do
			if P.p.Parent then
				local from = P.p.Position
				local tipNow = c.data.tip or from
				local p, labels = P.p, P.labels
				every(token, slam, function(k)
					local tp = c.data.tip or tipNow
					p.CFrame = CF(from:Lerp(tp, k * k)) * CFrame.Angles(k * 8, k * 6, 0)
					setAlpha(labels, k ^ 2)
				end, function()
					p:Destroy()
				end)
			end
		end
		if me then
			fovKick(-4, slam * 0.8, 0.05, 0.2)
		end
		task.delay(slam, function()
			if not casts[token] then
				return
			end
			local gy = groundY(start, char)
			local s0 = V3(start.X, gy, start.Z)
			-- impacto da espada no chao
			VFXKit.impact(s0 + V3(0, 1, 0), SAKURA, 2.2, dir)
			VFXKit.groundCrack(s0 + V3(0, 1, 0), 7, SAKURA_DEEP, 1.6)
			VFXKit.shockRing(s0 + V3(0, 0.3, 0), 14, SAKURA_W, 0.45)
			VFXKit.emit("Smoke", s0 + V3(0, 0.5, 0), 5, Color3.fromRGB(255, 214, 232))
			shake(s0, 1.2)
			sfx(BOOM, s0, 0.85, 0.85)
			if me then
				VFXKit.hitStop(0.07)
				VFXKit.speedLines(SAKURA_W, 0.45, 0.8)
				fovKick(9, 0.08, 0.25, 0.5)
			end
			-- a espada colossal se desfaz em petalas que seguem a onda
			local G = c.data.giant
			if G then
				c.data.giant = nil
				G.dissolve(dir * 22)
			end
			local GF = c.data.giantFx
			if GF then
				for _, F in ipairs(GF.feathers) do
					if F.p.Parent then
						flutter(F.p.Position, dir * 20 + V3(rand() * 10 - 5, 8 + rand() * 8, rand() * 10 - 5), 1.1, 1.2)
						F.p:Destroy()
					end
				end
				for _, FL in ipairs(GF.inlays) do
					for _, P in ipairs(FL.petals) do
						P.p:Destroy()
					end
				end
				for _, E in ipairs(GF.edges) do
					E.p:Destroy()
				end
				c.data.giantFx = nil
			end
			for _ = 1, (if low then 2 else 4) do
				local ang = rand() * math.pi * 2
				zap(s0 + V3(0, 0.5, 0), s0 + V3(cos(ang) * 9, 0.3, sin(ang) * 9), { segs = 6, jitter = 1.6, width = 0.2, life = 0.18, branch = true })
			end
			-- onda: meia-lua vertical larga correndo rente ao chao + parede de petalas + cicatriz florida
			VFXKit.travelCrescent({
				color = SAKURA, accent = SAKURA_W, radius = 7.5, duration = flight, emitKey = "Petals", emitCount = 2,
				getCF = function(a)
					local p = s0:Lerp(V3(endPos.X, gy, endPos.Z), a) + V3(0, 3.2, 0)
					return CFrame.lookAt(p, p + dir) * CFrame.Angles(0, 0, rad(90))
				end,
			})
			local side = dir:Cross(V3(0, 1, 0)).Unit
			local marks = math.floor(len / 4.5)
			for i = 0, marks do
				local k = i / math.max(1, marks)
				task.delay(flight * k, function()
					local p = s0:Lerp(endPos, k)
					local y = groundY(p, char)
					local gp = V3(p.X, y, p.Z)
					groundPetal(gp + side * (rand() * 4 - 2), dir:Lerp(side * (if i % 2 == 0 then 1 else -1), 0.35), 3 + rand() * 1.6,
						PETAL_TONES[rand(1, #PETAL_TONES)], 2, 1.5, 0.15)
					if not low or i % 2 == 0 then
						for s = -1, 1, 2 do
							flutter(gp + side * s * 6 + V3(0, 0.5, 0), V3(0, 18 + rand() * 8, 0) + side * s * 6 + dir * 6, 1.0, 1.0 + rand() * 0.4)
						end
					end
					if not low or i % 2 == 0 then
						local q = s0:Lerp(endPos, math.max(0, k - 0.08))
						zap(V3(q.X, y + 0.6, q.Z) + side * (rand() * 6 - 3), gp + V3(0, 0.6, 0) + side * (rand() * 6 - 3), { segs = 5, jitter = 1.4, width = 0.17, life = 0.12, branch = true })
					end
					if i % 2 == 0 then
						VFXKit.emit("Petals", gp + V3(0, 0.6, 0), 4, SAKURA)
						VFXKit.emit("Smoke", gp + V3(0, 0.4, 0), 1, Color3.fromRGB(255, 214, 232))
					end
				end)
			end
			sfx(WHOOSH, s0, 0.7, 0.85)
		end)
	end

	FX["SakuraPetalEvolution:impact"] = function(d, token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local R = tonumber(d.r) or 16
		local dir = if typeof(d.dir) == "Vector3" then d.dir else V3(0, 0, -1)
		local low = lowQ()
		local gy = groundY(pos)
		local g = V3(pos.X, gy, pos.Z)
		local me = isMe(d)
		VFXKit.impact(g + V3(0, 2, 0), SAKURA, 3, dir)
		VFXKit.screenFlash(SAKURA_W, if me then 0.3 else 0.1, 0.25)
		zap(g + V3(rand() * 6 - 3, 40, rand() * 6 - 3), g + V3(0, 0.5, 0), { segs = 10, jitter = 3.5, width = 0.45, life = 0.25, branch = true })
		for i = 1, (if low then 3 else 6) do
			local ang = (i / (if low then 3 else 6)) * math.pi * 2 + rand() * 0.4
			zap(g + V3(0, 1, 0), g + V3(cos(ang) * R, 0.4, sin(ang) * R), { segs = 7, jitter = 2, width = 0.22, life = 0.2, branch = true })
		end
		task.delay(0.12, function()
			for i = 1, (if low then 2 else 4) do
				local ang = rand() * math.pi * 2
				zap(g + V3(0, 1, 0), g + V3(cos(ang) * R * 0.8, 4 + rand() * 6, sin(ang) * R * 0.8), { segs = 6, jitter = 1.8, width = 0.18, life = 0.15, branch = true })
			end
		end)
		-- florada gigante no chao: 5 petalas externas + 5 internas abrindo
		for i = 1, 5 do
			local ang = (i - 1) * math.pi * 2 / 5
			groundPetal(g + V3(0, 0.05 * i, 0), V3(cos(ang), 0, sin(ang)), R * 1.05, if i % 2 == 0 then PETAL_TONES[2] else PETAL_TONES[4], 2.2, 2.0, 0.22)
			local ang2 = ang + math.pi / 5
			groundPetal(g + V3(0, 0.3 + 0.05 * i, 0), V3(cos(ang2), 0, sin(ang2)), R * 0.6, PETAL_TONES[3], 2.6, 1.8, 0.3)
		end
		VFXKit.shockRing(g + V3(0, 0.3, 0), R * 1.3, SAKURA, 0.6)
		VFXKit.shockRing(g + V3(0, 0.4, 0), R * 0.8, SAKURA_W, 0.45)
		VFXKit.groundCrack(g + V3(0, 1, 0), R * 0.55, SAKURA_DEEP, 1.8)
		-- domo de energia em petalas (meia flor de pe, de frente para a camera)
		do
			local cam = Workspace.CurrentCamera
			local n = if cam then (cam.CFrame.Position - g).Unit else V3(0, 0, 1)
			local r = n:Cross(V3(0, 1, 0))
			r = if r.Magnitude > 0.01 then r.Unit else V3(1, 0, 0)
			local u = r:Cross(n)
			for i = 1, 5 do
				local ang = (i - 1) * math.pi * 2 / 5 + rad(18)
				local dd = r * cos(ang) + u * sin(ang)
				local p, labels = petalCard(nil, 1, SAKURA_W, 3)
				VFXKit.animate(p, 0.5, function(a)
					local e = 1 - (1 - a) ^ 3
					local L2 = 2 + R * 0.75 * e
					p.Size = V3(L2 * 0.74, 0.05, L2)
					p.CFrame = petalCF(g + V3(0, 4, 0) + dd * L2 * 0.55, n, dd)
					setAlpha(labels, a ^ 1.5)
				end)
			end
		end
		-- tornado de petalas e coluna de luz
		local nT = if low then 10 else 20
		for i = 1, nT do
			local a0 = i / nT * math.pi * 2
			local p, labels = petalCard(nil, 1.3, nil, 2)
			local delay = (i % 5) * 0.05
			VFXKit.animate(p, 1.6 + delay, function(a)
				local k = clamp((a * (1.6 + delay) - delay) / 1.6, 0, 1)
				local e = 1 - (1 - k) ^ 2
				local ang = a0 + e * 10
				local rr = R * 0.6 * (1 - e) + 1.5
				local pp = g + V3(cos(ang) * rr, e * 22, sin(ang) * rr)
				p.CFrame = petalCF(pp, V3(cos(ang), 0.5, sin(ang)).Unit, V3(-sin(ang), 0.6, cos(ang)).Unit)
				setAlpha(labels, if k <= 0 then 1 else clamp((k - 0.65) / 0.35, 0, 1))
			end)
		end
		local col = VFXKit.part("SakuraEvoColumn", V3(24, 2, 2), CF(g + V3(0, 12, 0)) * CFrame.Angles(0, 0, math.pi / 2))
		col.Shape = Enum.PartType.Cylinder
		col.Material = Enum.Material.Neon
		col.Color = SAKURA
		col.Transparency = 0.45
		col.Parent = VFXKit.folder()
		VFXKit.animate(col, 0.6, function(a)
			local w = 2 * (1 - a) ^ 1.5 + 0.05
			col.Size = V3(24 + 10 * a, w, w)
			col.CFrame = CF(g + V3(0, (24 + 10 * a) / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
			col.Transparency = 0.45 + 0.55 * a
		end)
		-- chuva de petalas
		for _ = 1, (if low then 14 else 30) do
			local dv = V3(rand() * 2 - 1, 0.6 + rand() * 1.2, rand() * 2 - 1)
			flutter(g + V3(0, 1.5, 0), dv.Unit * (22 + rand() * 22), 1.8 + rand() * 0.9, 0.9 + rand() * 0.7)
		end
		VFXKit.emit("Petals", g + V3(0, 1, 0), 30, SAKURA)
		VFXKit.emit("Smoke", g + V3(0, 0.5, 0), 6, Color3.fromRGB(255, 214, 232))
		-- ressonancia
		task.delay(0.35, function()
			VFXKit.shockRing(g + V3(0, 0.4, 0), R * 1.8, SAKURA_W, 0.7)
			VFXKit.emit("Petals", g + V3(0, 1, 0), 16, SAKURA)
			shake(g, 0.5)
			sfx(SWING, g, 0.4, 0.7)
		end)
		local lp0 = VFXKit.part("SakuraEvoLight", V3(0.2, 0.2, 0.2), CF(g + V3(0, 3, 0)))
		lp0.Parent = VFXKit.folder()
		local Lg = light(lp0, SAKURA, 36, 7)
		VFXKit.animate(lp0, 0.9, function(a)
			Lg.Brightness = 7 * (1 - a) ^ 2
		end)
		shake(g, 1.5)
		if me then
			VFXKit.hitStop(0.1)
		end
		sfx(BOOM, g, 0.9, 0.95)
		sfx(HIT, g, 0.7, 0.85)
	end
	-- ========== 2b) SAKURA (Evo2) — Espadas de Sakura ==========
	-- Petalas de verdade sobem do chao em espiral e formam uma nuvem girando acima do personagem; a nuvem se divide
	-- e cada grupo de petalas CONSTROI uma espada (as petalas viram o fio da lamina, a lamina cresce do cabo ate a
	-- ponta e acende com um estalo). As seis ficam num leque acima da cabeca, apontam para o alvo e sao lancadas em
	-- sequencia; onde cravam nasce uma arvorezinha de sakura (malha autoral do mapa) ou uma flor gigante.

	-- arvore autoral do mapa (mesma malha da floresta; cache compartilhado com o renderizador)
	local treeTpl = nil
	task.spawn(function()
		task.wait(12)
		local ok, SakuraMeshes = pcall(function()
			return require(ReplicatedStorage:WaitForChild("SakuraMeshes", 10))
		end)
		if not ok or not SakuraMeshes then
			return
		end
		local wood = SakuraMeshes.getSpec("SakuraV40_A_Wood") and SakuraMeshes.createTemplate("SakuraV40_A_Wood", Enum.Material.Wood, false, nil, true)
		local canopy = SakuraMeshes.getSpec("SakuraV40_A_Canopy") and SakuraMeshes.createTemplate("SakuraV40_A_Canopy", Enum.Material.SmoothPlastic, true, nil)
		if wood and canopy then
			local minY = math.min(wood.center.Y - wood.size.Y * 0.5, canopy.center.Y - canopy.size.Y * 0.5)
			local top = math.max(wood.center.Y + wood.size.Y * 0.5, canopy.center.Y + canopy.size.Y * 0.5)
			treeTpl = { wood = wood, canopy = canopy, minY = minY, h = top - minY }
		end
	end)

	-- espada de sakura pequena = katana de sakura (mesma linguagem da espada colossal, em escala menor)
	local function makeSword(token, L, W, low)
		local K = katana(token, L, W, { low = low, scales = if low then 2 else 4 })
		local S = { L = L, W = W, feathers = {}, K = K, s1 = K.host }
		function S.set(hilt, u, k, a, t)
			K.set(hilt, u, k, a, t, 1 / 60)
			S.hilt, S.u, S.side, S.nrm, S.tip = K.hilt, K.u, K.side, K.nrm, K.tip
			-- petalas da formacao se fundem na lamina quando ela acende
			for _, F in ipairs(S.feathers) do
				if F.locked then
					setAlpha(F.labels, clamp(0.06 + a * 1.2, 0, 1))
				end
			end
		end
		function S.edgePoint(q, sd)
			local side, u, hilt = S.side or V3(1, 0, 0), S.u or V3(0, 1, 0), S.hilt or Vector3.zero
			return hilt + u * (L * q) + side * sd * (W * 0.5 * (1 - q * 0.8))
		end
		function S.dissolve(vel)
			for _, F in ipairs(S.feathers) do
				if F.p.Parent then
					F.p:Destroy()
				end
			end
			K.dissolve(vel)
		end
		return S
	end

	FX["SakuraSwords:rise"] = function(d, token)
		local base = d.base
		if typeof(base) ~= "Vector3" then
			return
		end
		local c = castOf(token)
		local low = lowQ()
		local gy = groundY(base, d.char)
		local g = V3(base.X, gy, base.Z)
		-- selo e brilho no chao de onde as petalas nascem
		local sig, sL = VFXKit.plane("SakuraSwordSigil", CF(g + V3(0, 0.1, 0)), Vector2.new(4, 4), TEX.Ring, SAKURA, 2)
		own(token, sig)
		c.data.sigil = { p = sig, labels = sL, g = g }
		local cloud = {}
		local n = if low then 18 else 32
		for i = 1, n do
			local p, labels = petalCard(token, 1.0 + rand() * 0.35, nil, 1.9)
			setAlpha(labels, 1)
			local a0 = rand() * math.pi * 2
			local r0 = 3 + rand() * 8
			cloud[i] = { p = p, labels = labels, a0 = a0, r0 = r0, born = rand() * 0.7, h = 6 + rand() * 5, r1 = 5 + rand() * 4, spd = 1.3 + rand() * 1.2, ph = rand() * 6 }
		end
		c.data.cloud = cloud
		sfx(WHOOSH, g, 0.42, 0.55)
		task.delay(0.45, function()
			if casts[token] then
				sfx(WHOOSH, g, 0.4, 0.75)
			end
		end)
		local acc = 0
		every(token, 4.5, function(_, dt, t)
			local rp = rootOf(d.char)
			local center = if rp then V3(rp.Position.X, gy, rp.Position.Z) else g
			local grow = 1 - (1 - clamp(t / 0.6, 0, 1)) ^ 3
			local s = 22 * grow
			sig.Size = V3(s, 0.05, s)
			sig.CFrame = CF(center + V3(0, 0.1, 0)) * CFrame.Angles(0, t * 0.7, 0)
			setAlpha(sL, if t < 3.4 then 0.6 else clamp(0.6 + (t - 3.4), 0.6, 1))
			for _, P in ipairs(cloud) do
				if not P.claimed then
					local k = clamp((t - P.born) / 0.9, 0, 1)
					local e = 1 - (1 - k) ^ 2
					local ang = P.a0 + t * P.spd
					local rr = P.r0 + (P.r1 - P.r0) * e
					local hh = 0.3 + (P.h - 0.3) * e + sin(t * 2.3 + P.ph) * 0.5
					local pos = center + V3(cos(ang) * rr, hh, sin(ang) * rr)
					P.p.CFrame = petalCF(pos, V3(sin(t * 3 + P.ph) * 0.5, 1, cos(t * 2 + P.ph) * 0.5).Unit, V3(-sin(ang), 0.3, cos(ang)).Unit)
					setAlpha(P.labels, if k <= 0 then 1 else 0.06)
					P.pos = pos
				end
			end
			acc += dt
			if not low and t < 1.2 and acc > 0.08 then
				acc = 0
				VFXKit.emit("Petals", center + V3(rand() * 14 - 7, 0.3, rand() * 14 - 7), 1, SAKURA)
			end
		end)
	end

	FX["SakuraSwords:form"] = function(d, token)
		local base, look = d.base, d.look
		if typeof(base) ~= "Vector3" then
			return
		end
		look = if typeof(look) == "Vector3" then V3(look.X, 0, look.Z).Unit else V3(0, 0, -1)
		local c = castOf(token)
		local low = lowQ()
		local n = tonumber(d.count) or 6
		local each = tonumber(d.each) or 0.24
		local formDur = tonumber(d.formDur) or 1.1
		local aimAt = tonumber(d.aimAt) or 2.2
		local tModel = if typeof(d.target) == "Instance" then d.target else nil
		local up = V3(0, 1, 0)
		local side0 = look:Cross(up).Unit
		local L, W = 9, 1.5
		c.data.swords = {}
		c.data.aimGoal = function()
			local r = tModel and tModel.Parent and tModel:FindFirstChild("HumanoidRootPart")
			if r and r:IsA("BasePart") then
				return r.Position
			end
			return base + look * 30
		end
		local t0 = os.clock()
		for i = 1, n do
			local th = rad(-62 + 124 * (i - 1) / math.max(1, n - 1))
			local radial = (side0 * math.sin(th) + up * math.cos(th)).Unit
			local S = makeSword(token, L, W, low)
			S.i = i
			S.radial = radial
			S.slotOff = up * 6.2 + side0 * math.sin(th) * 6.5 + up * math.cos(th) * 1.8 - look * 2.2
			S.start = (i - 1) * each
			c.data.swords[i] = S
			S.set(base + S.slotOff, radial, 0.01, 0, 0)
			-- petalas que constroem esta espada: parte vem da nuvem, parte sobe direto do chao
			local nF = if low then 4 else 8
			local cloud = c.data.cloud or {}
			for f = 1, nF do
				local src = nil
				for _, P in ipairs(cloud) do
					if not P.claimed and P.pos then
						P.claimed = true
						src = P
						break
					end
				end
				local p, labels
				local from
				if src then
					p, labels, from = src.p, src.labels, src.pos
				else
					p, labels = petalCard(token, 1.0, nil, 1.9)
					local a0 = rand() * math.pi * 2
					from = V3(base.X, groundY(base, d.char), base.Z) + V3(cos(a0) * 6, 0.3, sin(a0) * 6)
				end
				local q = ((f - 1) % (nF / 2)) / (nF / 2) * 0.85 + 0.1
				table.insert(S.feathers, { p = p, labels = labels, from = from, s = if f <= nF / 2 then 1 else -1, q = q, len = 1.05, locked = false, ph = rand() * 6 })
			end
		end
		-- laco unico: formacao, flutuacao no leque e mira; o lancamento assume a espada depois
		every(token, aimAt + 1.5, function(_, dt, t)
			local rp = rootOf(d.char)
			local anchor = if rp then rp.Position else base
			local goal = c.data.aimGoal()
			for _, S in ipairs(c.data.swords) do
				if not S.launched then
					local lt = t - S.start
					local hilt = anchor + S.slotOff + V3(0, sin(t * 2.4 + S.i) * 0.3, 0)
					-- direcao: radial no leque -> aponta para o alvo
					local aimK = clamp((t - aimAt - (S.i - 1) * 0.05) / 0.35, 0, 1)
					aimK = aimK * aimK * (3 - 2 * aimK)
					local toGoal = (goal - hilt)
					toGoal = if toGoal.Magnitude > 0.1 then toGoal.Unit else look
					local u = S.radial:Lerp(toGoal, aimK)
					u = if u.Magnitude > 0.05 then u.Unit else toGoal
					if aimK > 0 then
						hilt -= u * (2 * aimK) -- recua um pouco ao mirar (antecipacao)
					end
					-- fases: 0..0.65 petalas viajam girando ate o contorno; 0.55..1 a lamina cresce e acende
					local fk = clamp(lt / formDur, 0, 1)
					local grow = clamp((fk - 0.55) / 0.45, 0, 1)
					grow = 1 - (1 - grow) ^ 3
					S.set(hilt, u, math.max(0.01, grow), grow, t)
					for _, F in ipairs(S.feathers) do
						if not F.locked then
							local pk = clamp(lt / (formDur * 0.65), 0, 1)
							if lt < 0 then
								pk = 0
							end
							local e = pk * pk * (3 - 2 * pk)
							local dest = S.edgePoint(F.q, F.s)
							-- espiral em volta do eixo da espada enquanto se aproxima
							local sw = F.ph + e * 7
							local rad0 = (1 - e) * 3.5
							local pos = F.from:Lerp(dest, e) + (S.side * cos(sw) + S.nrm * sin(sw)) * rad0 + V3(0, sin(e * math.pi) * 2.5, 0)
							F.p.CFrame = petalCF(pos, V3(cos(sw), 0.7, sin(sw)).Unit, (dest - pos).Magnitude > 0.1 and (dest - pos).Unit or u)
							setAlpha(F.labels, 0.06)
							if pk >= 1 then
								F.locked = true
							end
						end
					end
					if grow >= 1 and not S.lit then
						S.lit = true
						ripplePulse(hilt + u * (L * 0.5), 0.8, 4.5, SAKURA_W)
						VFXKit.emit("Sparks", S.tip or hilt, 5, SAKURA_W)
						zap(hilt + u * L, hilt + u * L + (u + V3(0, 0.6, 0)).Unit * 3, { segs = 4, jitter = 0.7, width = 0.1, life = 0.1 })
						sfx(SWING, hilt, 0.3, 1.5 + S.i * 0.08)
					end
					if S.lit and not low and rand() < dt * 2.5 then
						local q0 = rand() * 0.7
						zap(hilt + u * (L * q0) + S.side * (W * 0.5), hilt + u * (L * (q0 + 0.25)) + S.side * (W * 0.4), { segs = 4, jitter = 0.5, width = 0.08, life = 0.08 })
					end
				end
			end
		end)
		if isMe(d) then
			fovKick(5, 1.2, 1.4, 0.4)
		end
	end

	FX["SakuraSwords:launch"] = function(d, token)
		local c = casts[token]
		local i = tonumber(d.i) or 1
		local goal = d.goal
		local travel = tonumber(d.travel) or 0.35
		if typeof(goal) ~= "Vector3" then
			return
		end
		local S = c and c.data.swords and c.data.swords[i]
		local low = lowQ()
		if not S then
			S = makeSword(token, 8.5, 1.5, low)
			local h0 = goal + V3(0, 14, 0)
			S.set(h0, (goal - h0).Unit, 1, 1, 0)
			S.lit = true
		end
		S.launched = true
		local L = S.L
		local hilt0 = S.hilt or goal + V3(0, 14, 0)
		local tip0 = hilt0 + (S.u or V3(0, -1, 0)) * L
		local dir = (goal - tip0)
		dir = if dir.Magnitude > 0.1 then dir.Unit else V3(0, -1, 0)
		-- rastro
		local a0 = Instance.new("Attachment")
		a0.Position = V3(S.W * 0.5, 0, 0)
		a0.Parent = S.s1
		local a1 = Instance.new("Attachment")
		a1.Position = V3(-S.W * 0.5, 0, 0)
		a1.Parent = S.s1
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Texture = TEX.Trail
		tr.LightEmission = 1
		tr.Brightness = 2.5
		tr.Lifetime = 0.25
		tr.Color = ColorSequence.new(SAKURA_W, SAKURA)
		tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		tr.FaceCamera = true
		tr.Parent = S.s1
		sfx(SWING, hilt0, 0.5, 1.2 + i * 0.06)
		local shed = 0
		every(token, travel, function(a, dt, t)
			local e = a * a
			local tip = tip0:Lerp(goal, e)
			S.set(tip - dir * L, dir, 1, 1, t + 4)
			shed += dt
			if shed > 0.05 then
				shed = 0
				flutter(tip - dir * (L * 0.6), -dir * 6 + V3(rand() * 4 - 2, rand() * 3, rand() * 4 - 2), 0.7, 0.7)
			end
		end, function()
			-- cravou: a espada fica presa um instante e se desfaz em petalas
			VFXKit.impact(goal, SAKURA, 1.1, dir)
			VFXKit.shockRing(V3(goal.X, groundY(goal), goal.Z) + V3(0, 0.25, 0), 7, SAKURA_W, 0.35)
			VFXKit.emit("Petals", goal, 10, SAKURA)
			for _ = 1, (if low then 1 else 2) do
				local ang = rand() * math.pi * 2
				zap(goal, goal + V3(cos(ang) * 5, rand() * 2, sin(ang) * 5), { segs = 5, jitter = 1, width = 0.12, life = 0.12, branch = true })
			end
			shake(goal, 0.32)
			sfx(HIT, goal, 0.55, 1.05 + i * 0.04)
			task.delay(0.3, function()
				S.dissolve(dir * 10)
			end)
		end)
	end

	-- manifestacao: arvorezinha de sakura (malha autoral) ou flor gigante; ~2 s e se desfaz em petalas
	FX["SakuraSwords:bloom"] = function(d)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local life = tonumber(d.life) or 2
		local low = lowQ()
		local gy = groundY(pos + V3(0, 2, 0))
		local g = V3(pos.X, gy, pos.Z)
		local holder = Instance.new("Folder")
		holder.Name = "SakuraBloom"
		holder.Parent = VFXKit.folder()
		local yaw = rand() * math.pi * 2
		local T = d.tree and treeTpl
		if T then
			local H = 10 + rand() * 2
			local sc = H / T.h
			local wood = T.wood.template:Clone()
			wood.CanCollide = false
			wood.CanQuery = false
			wood.CastShadow = false
			wood.Color = Color3.fromRGB(255, 240, 245)
			wood.Parent = holder
			local canopy = T.canopy.template:Clone()
			canopy.CanCollide = false
			canopy.CanQuery = false
			canopy.CastShadow = false
			canopy.Color = Color3.fromRGB(255, 190, 222)
			canopy.Parent = holder
			local lgt = light(wood, SAKURA, 16, 0)
			local function place(k, sway)
				local s = math.max(0.02, sc * k)
				local baseCF = CF(g - V3(0, T.minY * s, 0)) * CFrame.Angles(sway, yaw, sway * 0.5)
				wood.Size = T.wood.size * s
				wood.CFrame = baseCF * CF(T.wood.center * s)
				canopy.Size = T.canopy.size * s
				canopy.CFrame = baseCF * CF(T.canopy.center * s)
			end
			place(0.02, 0)
			VFXKit.animate(holder, life, function(a)
				local tt = a * life
				-- cresce com sobra (ease-out-back) e balanca; no fim a copa se desfaz em petalas
				local k = clamp(tt / 0.45, 0, 1)
				local back = 1 + 2.2 * (k - 1) ^ 3 + 1.2 * (k - 1) ^ 2
				local fade = clamp((tt - (life - 0.5)) / 0.5, 0, 1)
				place(back * (1 - fade * 0.15), sin(tt * 3.2) * 0.03 * (1 - fade))
				canopy.Transparency = fade
				wood.Transparency = fade ^ 0.6
				lgt.Brightness = 2.2 * k * (1 - fade)
				if rand() < (if low then 0.15 else 0.4) then
					local top = g + V3(rand() * 6 - 3, H * (0.6 + rand() * 0.3), rand() * 6 - 3)
					flutter(top, V3(rand() * 4 - 2, -2, rand() * 4 - 2), 1.4, 0.8)
				end
			end)
			task.delay(life - 0.5, function()
				for _ = 1, (if low then 6 else 14) do
					flutter(g + V3(rand() * 8 - 4, H * (0.5 + rand() * 0.4), rand() * 8 - 4), V3(rand() * 10 - 5, 4 + rand() * 6, rand() * 10 - 5), 1.4, 1.0)
				end
			end)
		else
			-- flor gigante: taca de 5 petalas grandes que abre + 5 internas + estames de luz + petalas no chao
			local outer, inner, stam = {}, {}, {}
			for i = 1, 5 do
				local p, labels = petalCard(nil, 5, if i % 2 == 0 then PETAL_TONES[2] else PETAL_TONES[1], 2.2)
				p.Parent = holder
				outer[i] = { p = p, labels = labels }
				local q, ql = petalCard(nil, 3, PETAL_TONES[3], 2.6)
				q.Parent = holder
				inner[i] = { p = q, labels = ql }
			end
			for i = 1, (if low then 3 else 6) do
				local sp, sbb, simg = VFXKit.billboard("SakuraStamen", g, 0.6, TEX.Glow, Color3.fromRGB(255, 226, 150), 4)
				sp.Parent = holder
				stam[i] = { p = sp, bb = sbb, img = simg }
			end
			local lp0 = VFXKit.part("SakuraBloomLight", V3(0.2, 0.2, 0.2), CF(g + V3(0, 2, 0)))
			lp0.Parent = holder
			local lgt = light(lp0, SAKURA, 16, 0)
			for i = 1, 5 do
				local ang = yaw + (i - 1) * math.pi * 2 / 5 + math.pi / 5
				groundPetal(g + V3(0, 0.08, 0), V3(cos(ang), 0, sin(ang)), 4.5, PETAL_TONES[4], 1.8, life, 0.2)
			end
			VFXKit.animate(holder, life, function(a)
				local tt = a * life
				local k = clamp(tt / 0.4, 0, 1)
				local open = 1 + 2.0 * (k - 1) ^ 3 + 1.0 * (k - 1) ^ 2
				local fade = clamp((tt - (life - 0.45)) / 0.45, 0, 1)
				local sway = sin(tt * 3) * 0.05
				for i, P in ipairs(outer) do
					local ang = yaw + (i - 1) * math.pi * 2 / 5
					local rd = V3(cos(ang), 0, sin(ang))
					local tilt = rad(8 + 52 * open) -- de botao fechado a taca aberta
					local dirP = (V3(0, 1, 0) * math.cos(tilt) + rd * math.sin(tilt)).Unit
					local nrm = (rd * math.cos(tilt) - V3(0, 1, 0) * math.sin(tilt)).Unit
					local ln = 5 * (0.3 + 0.7 * k)
					P.p.Size = V3(ln * 0.74, 0.05, ln)
					P.p.CFrame = petalCF(g + V3(0, 0.6, 0) + dirP * ln * 0.45 + V3(sway, 0, 0), nrm, dirP)
					setAlpha(P.labels, fade * 0.95 + 0.04)
					local Q = inner[i]
					local ang2 = ang + math.pi / 5
					local rd2 = V3(cos(ang2), 0, sin(ang2))
					local tilt2 = rad(6 + 30 * open)
					local dir2 = (V3(0, 1, 0) * math.cos(tilt2) + rd2 * math.sin(tilt2)).Unit
					local nrm2 = (rd2 * math.cos(tilt2) - V3(0, 1, 0) * math.sin(tilt2)).Unit
					local ln2 = 3 * (0.3 + 0.7 * k)
					Q.p.Size = V3(ln2 * 0.74, 0.05, ln2)
					Q.p.CFrame = petalCF(g + V3(0, 0.7, 0) + dir2 * ln2 * 0.45, nrm2, dir2)
					setAlpha(Q.labels, fade * 0.95 + 0.04)
				end
				for i, St in ipairs(stam) do
					local ang = yaw + i * 1.1 + tt
					St.p.CFrame = CF(g + V3(cos(ang) * 0.6, 1.6 + 0.9 * k + 0.2 * sin(tt * 4 + i), sin(ang) * 0.6))
					St.bb.Size = UDim2.fromScale(0.7 * k, 0.7 * k)
					St.img.ImageTransparency = 0.1 + 0.9 * fade
				end
				lgt.Brightness = 2.5 * k * (1 - fade)
			end)
			task.delay(life - 0.45, function()
				for _ = 1, (if low then 5 else 10) do
					flutter(g + V3(rand() * 4 - 2, 2 + rand() * 2, rand() * 4 - 2), V3(rand() * 10 - 5, 6 + rand() * 6, rand() * 10 - 5), 1.3, 1.1)
				end
			end)
		end
		VFXKit.emit("Petals", g + V3(0, 1.5, 0), 10, SAKURA)
		VFXKit.shockRing(g + V3(0, 0.2, 0), 6, SAKURA_W, 0.35)
		sfx(SWING, g, 0.25, 0.9)
	end
end

-- ========== 3) VULCAO — Investida Vulcanica ==========
-- Peso: agachamento que racha o chao e acende fendas; salto alto em direcao ao alvo com a arma se tornando magma
-- durante o voo (gotas derretidas caindo, fitas de fogo espiralando, aneis de calor convergindo) e marca de pouso no
-- chao. Pouso: fissura em estrela com lava pulsando, rochas erguidas em anel, geiseres de lava em sequencia para
-- fora, onda de pressao de calor, coluna de fumaca e cinzas. Chao fica queimado por alguns segundos.
do
	local ROCK = Color3.fromRGB(30, 24, 24)
	local LAVA_HOT = Color3.fromRGB(255, 132, 34)
	local function lowQv()
		local ok, q = pcall(function()
			return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
		end)
		return ok and q > 0 and q <= 3
	end
	local function gY(pos, ignore)
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = { folder, VFXKit.folder(), Workspace:FindFirstChild("DreamcoreRPGEnemies") or folder, ignore or folder }
		local hit = Workspace:Raycast(pos + V3(0, 8, 0), V3(0, -40, 0), rp)
		return if hit then hit.Position.Y + 0.1 else pos.Y - 2.8
	end
	-- geiser de lava: coluna de fogo em flipbook + jato de gotas incandescentes + anel no chao
	local function geyser(token, pos, h, low)
		if not VFXKit.budgetOk(pos) then
			return
		end
		local host = own(token, part({ Transparency = 1, Size = V3(2.5, 0.5, 2.5), CFrame = CF(pos) }))
		local col = emitter(host, {
			Texture = TEX.AuraFlame, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
			Color = cs(MAGMA_Y, MAGMA), Size = ns(3.2, 4.5, 1.5), Transparency = ns(0, 0.3, 1), Lifetime = NumberRange.new(0.45, 0.7),
			Speed = NumberRange.new(h * 1.4, h * 1.9), Acceleration = V3(0, -h * 1.2, 0), SpreadAngle = Vector2.new(8, 8), Brightness = 4,
			Shape = Enum.ParticleEmitterShape.Disc, EmissionDirection = Enum.NormalId.Top,
		})
		col:Emit(if low then 6 else 12)
		for _ = 1, (if low then 3 else 6) do
			local dr = own(token, part({ Size = V3(0.55, 0.55, 0.55), Color = MAGMA_Y, CFrame = CF(pos + V3(0, 0.5, 0)) }))
			local sm = Instance.new("SpecialMesh")
			sm.MeshType = Enum.MeshType.Sphere
			sm.Scale = V3(1, 1.6, 1)
			sm.Parent = dr
			toss(token, dr, V3(rand() * 2 - 1, 2.2 + rand(), rand() * 2 - 1) * (h * 0.9), 0.95)
		end
		VFXKit.shockRing(pos + V3(0, 0.2, 0), 4.5, MAGMA, 0.35)
		VFXKit.emit("Embers", pos + V3(0, 1, 0), 10, MAGMA)
		local l = light(host, MAGMA, 12, 2.5)
		tw(l, 0.6, { Brightness = 0 })
		kill(host, 0.9)
	end
	-- CRATERA REAL (tecnica "battlegrounds crater"/Rock Module do DevForum): raycast le o MATERIAL e a COR do chao
	-- atingido; o chao se parte em placas (crosta do proprio chao + corpo de terra/rocha por baixo) que saltam em anel
	-- inclinadas para fora, ficam alguns segundos e afundam de volta; detritos do mesmo solo voam em arco, quicam e
	-- assentam; poeira na cor da terra. Identidade vulcanica: brilho de magma so nas frestas na base das placas.
	local function groundInfo(pos, ignore)
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = { folder, VFXKit.folder(), Workspace:FindFirstChild("DreamcoreRPGEnemies") or folder, ignore or folder }
		local hit = Workspace:Raycast(pos + V3(0, 8, 0), V3(0, -40, 0), rp)
		if not hit then
			return pos.Y - 2.8, Enum.Material.Ground, Color3.fromRGB(86, 70, 58)
		end
		local mat = hit.Material
		local col
		if hit.Instance:IsA("Terrain") then
			local ok, c = pcall(function()
				return Workspace.Terrain:GetMaterialColor(mat)
			end)
			col = if ok then c else Color3.fromRGB(86, 70, 58)
		else
			col = hit.Instance.Color
		end
		return hit.Position.Y, mat, col
	end
	local EARTH = Color3.fromRGB(64, 48, 40)
	local function earthOf(col)
		-- corpo da placa: terra escura puxando levemente o tom do chao
		return EARTH:Lerp(col, 0.18)
	end
	local function crater(token, center, R, opts)
		opts = opts or {}
		local low = opts.low
		local life = opts.life or 3
		local hot = opts.hot ~= false
		local _, mat, col = groundInfo(center, opts.ignore)
		local earth = earthOf(col)
		local dustCol = col:Lerp(Color3.fromRGB(150, 130, 112), 0.55)
		local rings = opts.rings or { { r = R * 0.5, n = if low then 5 else 8, s = 0.75 }, { r = R, n = if low then 7 else 12, s = 1 } }
		local plates = {}
		for ri, rg in ipairs(rings) do
			for i = 1, rg.n do
				local ang = (i + rand() * 0.5) / rg.n * math.pi * 2 + ri * 0.4
				local dirv = V3(cos(ang), 0, sin(ang))
				local p = center + dirv * (rg.r * (0.88 + rand() * 0.24))
				local gy2 = groundInfo(p, opts.ignore)
				local sz = R * 0.34 * rg.s * (0.75 + rand() * 0.5)
				local wv = sz * (0.8 + rand() * 0.5)
				local lv = sz * (0.6 + rand() * 0.4)
				local th = sz * (0.35 + rand() * 0.15)
				local body = own(token, part({ Size = V3(wv, th, lv), Color = earth, Material = Enum.Material.Slate }))
				local skin = own(token, part({ Size = V3(wv * 1.02, th * 0.28, lv * 1.02), Color = col, Material = mat }))
				body.Material = Enum.Material.Slate
				skin.Material = mat
				local glow = nil
				if hot and not low then
					glow = own(token, part({ Size = V3(wv * 0.9, 0.12, 0.35), Color = MAGMA, Transparency = 0.15 }))
				end
				-- inclinada para fora: a borda voltada ao centro sobe (o chao foi empurrado de dentro para fora)
				local tilt = rad(22 + rand() * 26) * (if ri == 1 then 1.25 else 1)
				local yaw = rad(rand() * 24 - 12)
				local base = CFrame.lookAt(V3(p.X, gy2, p.Z), V3(center.X, gy2, center.Z)) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(tilt, 0, rad(rand() * 14 - 7))
				table.insert(plates, { body = body, skin = skin, glow = glow, base = base, th = th, lv = lv, delay = (ri - 1) * 0.05 + rand() * 0.04 })
			end
		end
		local t0 = os.clock()
		local conn
		conn = RunService.Heartbeat:Connect(function()
			local t = os.clock() - t0
			if t > life + 0.1 then
				conn:Disconnect()
				for _, P in ipairs(plates) do
					P.body:Destroy()
					P.skin:Destroy()
					if P.glow then
						P.glow:Destroy()
					end
				end
				return
			end
			for _, P in ipairs(plates) do
				local lt = t - P.delay
				local k = clamp(lt / 0.11, 0, 1)
				-- sobe com sobra (ease-out-back) e treme ao assentar
				local back = 1 + 2.4 * (k - 1) ^ 3 + 1.4 * (k - 1) ^ 2
				local settle = if lt > 0.11 and lt < 0.4 then sin((lt - 0.11) * 60) * 0.04 * (1 - (lt - 0.11) / 0.29) else 0
				local sink = clamp((t - (life - 0.7)) / 0.7, 0, 1)
				local y = -P.th * 1.6 * (1 - back) - sink * (P.th + P.lv * 0.6) + settle
				local cf = P.base * CF(0, y + P.th * 0.2, 0)
				P.body.CFrame = cf
				P.skin.CFrame = cf * CF(0, P.th * 0.5, 0)
				if P.glow then
					-- fresta de magma na base da placa (lado voltado ao centro), esfria com o tempo
					P.glow.CFrame = P.base * CF(0, -P.th * 0.1 + y * 0.3, -P.lv * 0.5)
					local cool = clamp(t / life, 0, 1)
					P.glow.Color = Color3.fromRGB(255, 150, 50):Lerp(MAGMA_D, cool)
					P.glow.Transparency = if lt < 0 then 1 else 0.15 + 0.85 * cool ^ 1.5
				end
			end
		end)
		ownConn(token, conn)
		-- centro: depressao escura (solo compactado) + poeira na cor da terra
		local pit = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.2, R * 0.9, R * 0.9), Color = earth:Lerp(Color3.new(0, 0, 0), 0.35), Material = Enum.Material.Slate,
			CFrame = CF(V3(center.X, center.Y + 0.04, center.Z)) * CFrame.Angles(0, 0, math.pi / 2) }))
		pit.Material = Enum.Material.Slate
		task.delay(life - 0.5, function()
			if pit.Parent then
				tw(pit, 0.5, { Transparency = 1 })
			end
		end)
		VFXKit.emit("Smoke", center + V3(0, 1, 0), if low then 6 else 12, dustCol)
		for i = 1, (if low then 3 else 6) do
			local ang = i / 6 * math.pi * 2
			VFXKit.emit("Smoke", center + V3(cos(ang) * R * 0.8, 0.8, sin(ang) * R * 0.8), 2, dustCol)
		end
		-- detritos do mesmo solo: arco balistico, quicam uma vez e assentam
		for _ = 1, (opts.debris or (if low then 5 else 10)) do
			local s = R * 0.07 * (0.6 + rand() * 0.9)
			local chunk = own(token, part({ Size = V3(s, s * (0.6 + rand() * 0.5), s * (0.7 + rand() * 0.6)), Color = if rand() < 0.5 then col else earth, Material = Enum.Material.Slate }))
			chunk.Material = if rand() < 0.5 then mat else Enum.Material.Slate
			local p0 = center + V3(rand() * 2 - 1, 0.6, rand() * 2 - 1)
			local v = V3(rand() * 2 - 1, 0, rand() * 2 - 1)
			v = (if v.Magnitude > 0.01 then v.Unit else V3(1, 0, 0)) * (R * (0.9 + rand() * 1.2)) + V3(0, R * (1.2 + rand() * 0.8), 0)
			local spin = V3(rand() * 12 - 6, rand() * 12 - 6, rand() * 12 - 6)
			local pos, vel, landed, rest = p0, v, false, nil
			local c0 = os.clock()
			local cc
			cc = RunService.Heartbeat:Connect(function(dt)
				local t = os.clock() - c0
				if t > life or not chunk.Parent then
					cc:Disconnect()
					if chunk.Parent then
						chunk:Destroy()
					end
					return
				end
				if not landed then
					vel += V3(0, -70 * dt, 0)
					pos += vel * dt
					local gy3 = groundInfo(pos, opts.ignore)
					if pos.Y <= gy3 + s * 0.4 and vel.Y < 0 then
						if math.abs(vel.Y) > 14 then
							vel = V3(vel.X * 0.45, -vel.Y * 0.32, vel.Z * 0.45) -- quica
							VFXKit.emit("Smoke", pos, 1, dustCol)
						else
							landed = true
							rest = CF(V3(pos.X, gy3 + s * 0.25, pos.Z)) * CFrame.Angles(rand() * 0.6, rand() * 6, rand() * 0.6)
						end
						pos = V3(pos.X, gy3 + s * 0.4, pos.Z)
					end
					chunk.CFrame = CF(pos) * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
				else
					local sink = clamp((t - (life - 0.6)) / 0.6, 0, 1)
					chunk.CFrame = rest * CF(0, -sink * s, 0)
				end
			end)
			ownConn(token, cc)
		end
	end

	FX["VolcanicLeap:crouch"] = function(d, token)
		local root = rootOf(d.char)
		if not root then
			return
		end
		local y = gY(root.Position, d.char)
		local g = V3(root.Position.X, y, root.Position.Z)
		-- o chao cede: fendas curtas sob os pes e anel de calor
		crater(token, g, 3.4, { low = lowQv(), life = 1.8, debris = 3, ignore = d.char, rings = { { r = 3.4, n = if lowQv() then 4 else 6, s = 1 } } })
		VFXKit.emit("Embers", g + V3(0, 0.5, 0), 14, MAGMA)
		VFXKit.emit("Smoke", g + V3(0, 0.5, 0), 3, Color3.fromRGB(80, 64, 58))
		local _, _, w = bladeEnds(d.char)
		if w then
			local wl = own(token, light(w, MAGMA, 10, 0))
			tw(wl, 0.35, { Brightness = 3 })
		end
		sfx(BOOM, g, 0.35, 0.5)
		sfx(WHOOSH, g, 0.45, 0.6)
		if isMe(d) then
			VFXKit.shake(0.18)
		end
	end

	FX["VolcanicLeap:leap"] = function(d, token)
		local char = d.char
		local dur = tonumber(d.dur) or 1
		local root = rootOf(char)
		if not root then
			return
		end
		local low = lowQv()
		local to = if typeof(d.to) == "Vector3" then d.to else root.Position
		local ly = gY(to, char)
		local landG = V3(to.X, ly, to.Z)
		local c = castOf(token)
		c.data.landG = landG
		-- decolagem: chao estoura
		local g0 = V3(root.Position.X, gY(root.Position, char), root.Position.Z)
		VFXKit.shockRing(g0 + V3(0, 0.3, 0), 12, MAGMA, 0.45)
		VFXKit.emit("Smoke", g0 + V3(0, 0.6, 0), 8, Color3.fromRGB(80, 64, 58))
		crater(token, g0, 5, { low = low, life = 2.2, debris = if low then 3 else 6, ignore = char, rings = { { r = 5, n = if low then 5 else 8, s = 1 } } })
		sfx(BOOM, g0, 0.55, 0.7)
		-- marca de pouso: circulo de calor que se fecha ate o impacto (leitura clara do golpe)
		local mark, mL = VFXKit.plane("VolcLandMark", CF(landG + V3(0, 0.15, 0)), Vector2.new(30, 30), TEX.Ring, MAGMA, 2.2)
		own(token, mark)
		local mark2, mL2 = VFXKit.plane("VolcLandMark2", CF(landG + V3(0, 0.18, 0)), Vector2.new(10, 10), TEX.Crack, MAGMA_Y, 1.6)
		own(token, mark2)
		-- corpo em chamas + rastro
		local host = own(token, part({ Transparency = 1, Size = V3(2, 4, 2), CFrame = root.CFrame }))
		local fire = emitter(host, {
			Texture = TEX.AuraFlame, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.Loop,
			FlipbookFramerate = NumberRange.new(24, 30), Color = cs(MAGMA_Y, MAGMA), Size = ns(2.2, 3, 0), Transparency = ns(0.1, 0.4, 1),
			Lifetime = NumberRange.new(0.25, 0.45), Rate = 30, Speed = NumberRange.new(1, 4), Shape = Enum.ParticleEmitterShape.Box,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, Brightness = 3,
		})
		addTrail(token, host, MAGMA_Y, MAGMA, 0.45, 1.6)
		local l = light(host, MAGMA, 20, 2)
		-- fitas de fogo espiralando em volta do corpo
		local ribbons = {}
		for i = 1, (if low then 1 else 2) do
			local rh = own(token, part({ Transparency = 1, Size = V3(0.3, 0.3, 0.3), CFrame = root.CFrame }))
			local a0 = Instance.new("Attachment")
			a0.Position = V3(0, 0.6, 0)
			a0.Parent = rh
			local a1 = Instance.new("Attachment")
			a1.Position = V3(0, -0.6, 0)
			a1.Parent = rh
			local tr = Instance.new("Trail")
			tr.Attachment0, tr.Attachment1 = a0, a1
			tr.Texture = TEX.Trail
			tr.LightEmission = 1
			tr.Brightness = 3
			tr.Lifetime = 0.35
			tr.Color = ColorSequence.new(MAGMA_Y, MAGMA)
			tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
			tr.FaceCamera = true
			tr.Parent = rh
			ribbons[i] = { p = rh, off = i * math.pi }
		end
		-- arma virando magma: chamas no gume e gotas derretidas caindo
		local _, _, w = bladeEnds(char)
		local wFire, wl
		if w then
			wFire = own(token, emitter(w, {
				Texture = TEX.AuraFlame, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.Loop,
				FlipbookFramerate = NumberRange.new(24, 30), Color = cs(MAGMA_Y, MAGMA), Size = ns(1.2, 1.8, 0), Transparency = ns(0.1, 0.4, 1),
				Lifetime = NumberRange.new(0.2, 0.35), Rate = 0, Speed = NumberRange.new(0.5, 2), Shape = Enum.ParticleEmitterShape.Box, Brightness = 3.5,
			}))
			wl = own(token, light(w, MAGMA_Y, 14, 0))
		end
		local dropAcc, ringIdx = 0, 0
		every(token, dur, function(a, dt, t)
			local rp = rootOf(char)
			if rp then
				host.CFrame = rp.CFrame
				for _, R in ipairs(ribbons) do
					local ang = R.off + t * 14
					R.p.CFrame = CF(rp.Position + V3(cos(ang) * 3, sin(t * 9 + R.off) * 1.6, sin(ang) * 3))
				end
			end
			fire.Rate = 30 + 60 * a
			l.Brightness = 2 + 4 * a
			if wFire then
				wFire.Rate = 20 + 70 * a
			end
			if wl then
				wl.Brightness = 1 + 6 * a
			end
			-- aneis de calor convergindo na arma (a carga e visivel no ar)
			local ri = math.floor(a * 3)
			if ri > ringIdx and ri <= 2 and w then
				ringIdx = ri
				local b0, tip = bladeEnds(char)
				local cam = Workspace.CurrentCamera
				local n = if cam then (cam.CFrame.Position - tip).Unit else V3(0, 0, 1)
				local rp2, rl2 = VFXKit.plane("VolcChargeRing", CFrame.fromMatrix(tip, n:Cross(V3(0, 1, 0)).Unit, n), Vector2.new(14, 14), TEX.Ring, MAGMA_Y, 3)
				VFXKit.animate(rp2, 0.35, function(k)
					local s = 14 * (1 - k) + 1
					rp2.Size = V3(s, 0.05, s)
					local _, tp2 = bladeEnds(char)
					rp2.CFrame = CFrame.fromMatrix(tp2, n:Cross(V3(0, 1, 0)).Unit, n)
					for _, img in ipairs(rl2) do
						img.ImageTransparency = 0.2 + 0.8 * (1 - k)
					end
				end)
				sfx(WHOOSH, tip, 0.35, 0.8 + 0.2 * ri)
			end
			-- gotas de magma pingando da lamina
			dropAcc += dt
			if w and dropAcc > (if low then 0.12 else 0.05) then
				dropAcc = 0
				local b0, tip = bladeEnds(char)
				local dp = own(token, part({ Size = V3(0.4, 0.4, 0.4), Color = MAGMA_Y, CFrame = CF(b0:Lerp(tip, rand())) }))
				local sm = Instance.new("SpecialMesh")
				sm.MeshType = Enum.MeshType.Sphere
				sm.Scale = V3(0.8, 1.5, 0.8)
				sm.Parent = dp
				toss(token, dp, V3(rand() * 4 - 2, -4, rand() * 4 - 2), 0.6)
			end
			-- marca de pouso fechando
			local s = 30 - 16 * a
			mark.Size = V3(s, 0.05, s)
			mark.CFrame = CF(landG + V3(0, 0.15, 0)) * CFrame.Angles(0, t * 2, 0)
			for _, img in ipairs(mL) do
				img.ImageTransparency = 0.75 - 0.5 * a
			end
			mark2.Size = V3(6 + 8 * a, 0.05, 6 + 8 * a)
			for _, img in ipairs(mL2) do
				img.ImageTransparency = 0.85 - 0.5 * a
			end
		end, function()
			fire.Enabled = false
			kill(host, 0.6)
			for _, R in ipairs(ribbons) do
				kill(R.p, 0.4)
			end
			mark:Destroy()
			mark2:Destroy()
		end)
		sfx(WHOOSH, root.Position, 0.7, 0.75)
		if isMe(d) then
			fovKick(8, 0.3, dur - 0.4, 0.4)
		end
	end

	FX["VolcanicLeap:impact"] = function(d, token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local low = lowQv()
		local me = isMe(d)
		-- fendas e rochas duram mais que a trava: a conjuracao fica viva e limpa sozinha depois
		castOf(token).keep = true
		task.delay(3.6, function()
			cleanup(token)
		end)
		local y = gY(pos, d.char)
		local g = V3(pos.X, y, pos.Z)
		local R = tonumber(d.r) or 15
		-- 1) clarão, faiscas e fumaça
		VFXKit.impact(g + V3(0, 2, 0), MAGMA, 3)
		VFXKit.screenFlash(MAGMA_Y, if me then 0.3 else 0.08, 0.22)
		VFXKit.emit("Embers", g + V3(0, 1, 0), if low then 20 else 45, MAGMA)
		VFXKit.emit("Smoke", g + V3(0, 1, 0), if low then 8 else 16, Color3.fromRGB(70, 56, 50))
		-- 2) o chao se parte: cratera com placas do proprio chao em dois aneis, magma nas frestas, detritos e poeira
		crater(token, g, R * 0.95, { low = low, life = 3.2, ignore = d.char })
		-- 3) onda de pressao de calor rente ao chao
		VFXKit.shockRing(g + V3(0, 0.4, 0), R * 1.5, MAGMA, 0.5)
		task.delay(0.1, function()
			VFXKit.shockRing(g + V3(0, 0.6, 0), R * 2.1, MAGMA_D, 0.65)
		end)
		-- 4) geiseres em sequencia, de dentro para fora (coreografia)
		local nG = if low then 3 else 6
		for i = 1, nG do
			local ang = rand() * math.pi * 2
			local dist = R * (0.35 + 0.5 * (i / nG))
			local p = g + V3(cos(ang), 0, sin(ang)) * dist
			task.delay(0.12 + i * 0.08, function()
				geyser(token, V3(p.X, gY(p, d.char), p.Z), 12 + rand() * 6, low)
				shake(p, 0.25)
			end)
		end
		-- 5) coluna de fumaça/cinza
		local sh = own(token, part({ Transparency = 1, Size = V3(4, 1, 4), CFrame = CF(g + V3(0, 1, 0)) }))
		local ash = emitter(sh, {
			Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(110, 70, 50), Color3.fromRGB(40, 32, 30)), Size = ns(4, 9), Transparency = ns(0.35, 1),
			Lifetime = NumberRange.new(1.4, 2.2), Speed = NumberRange.new(10, 16), SpreadAngle = Vector2.new(18, 18), Acceleration = V3(0, 3, 0),
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40), LightEmission = 0.15, Shape = Enum.ParticleEmitterShape.Disc,
			EmissionDirection = Enum.NormalId.Top,
		})
		ash.LightEmission = 0.1
		ash:Emit(if low then 6 else 12)
		kill(sh, 2.5)
		-- 6) luz do impacto
		local fl = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(g + V3(0, 4, 0)) }))
		local L = light(fl, MAGMA, R * 1.6, 3.2)
		tw(L, 1.1, { Brightness = 0 })
		kill(fl, 1.2)
		shake(g, 1.9)
		if me then
			VFXKit.hitStop(0.09)
			VFXKit.speedLines(MAGMA_Y, 0.3, 0.5)
		end
		sfx(BOOM, g, 1, 0.7)
		sfx(SFX.WoodLand, g, 0.8, 0.55)
		task.delay(0.18, function()
			sfx(BOOM, g, 0.6, 0.95)
		end)
	end
	-- ========== 4) VULCAO — Esfera de Lava ==========
	-- Referencias: projeteis estilizados (carga -> viagem -> impacto), nucleo muito brilhante chamando o olhar, paleta
	-- de magma limitada (amarelo branco no nucleo -> laranja -> vermelho -> crosta quase preta). A esfera NAO e uma bola
	-- laranja: e um nucleo incandescente coberto por placas de crosta basaltica que giram em camadas e "respiram"
	-- (abrem frestas de luz), com chamas, gotas que pingam e luz tremeluzente. Forma-se na mao livre apontada ao alvo,
	-- alimentada por correntes de magma que sobem do chao.
	local CRUST = Color3.fromRGB(34, 20, 16)
	local CORE_HOT = Color3.fromRGB(255, 176, 70)
	local CORE_MID = Color3.fromRGB(255, 92, 18)
	local function fib(i, n)
		local y = 1 - (i - 0.5) / n * 2
		local r = math.sqrt(1 - y * y)
		local th = i * 2.39996
		return V3(cos(th) * r, y, sin(th) * r)
	end
	local function moltenOrb(token, R, low)
		local O = { R = R, k = 0, plates = {} }
		O.core = own(token, part({ Shape = Enum.PartType.Ball, Size = V3(R, R, R), Color = CORE_MID }))
		O.inner = own(token, part({ Shape = Enum.PartType.Ball, Size = V3(R, R, R), Color = CORE_HOT, Transparency = 0.2 }))
		O.glowP, O.glowBB, O.glowImg = VFXKit.billboard("MagmaOrbGlow", Vector3.zero, R * 4, TEX.Glow, MAGMA, 2.2)
		own(token, O.glowP)
		local n = if low then 12 else 26
		for i = 1, n do
			local cracked = i % 3 ~= 0
			local mat = if cracked then Enum.Material.CrackedLava else Enum.Material.Basalt
			local p = own(token, part({ Size = V3(1, 1, 1), Color = if cracked then Color3.fromRGB(120, 44, 26) else CRUST, Material = mat }))
			p.Material = mat
			O.plates[i] = { p = p, dir = fib(i, n), layer = i % 2, ph = rand() * 6, roll = rand() * 6, sz = V3(0.3 + rand() * 0.14, 0.16 + rand() * 0.06, 0.28 + rand() * 0.12) }
		end
		O.light = light(O.core, MAGMA, 14, 0)
		O.fire = emitter(O.core, {
			Texture = TEX.AuraFlame, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.Loop,
			FlipbookFramerate = NumberRange.new(24, 30), Color = cs(CORE_HOT, MAGMA), Size = ns(R * 0.7, R, 0), Transparency = ns(0.2, 0.5, 1),
			Lifetime = NumberRange.new(0.2, 0.35), Rate = 0, Speed = NumberRange.new(1, 3), Acceleration = V3(0, 6, 0), Brightness = 3,
		})
		own(token, O.fire)
		-- coloca a esfera: centro 'pos', escala k (0..1), tempo t
		function O.set(pos, k, t)
			O.pos, O.k = pos, k
			local r = R * math.max(0.05, k)
			local pulse = 1 + 0.05 * sin(t * 11)
			O.core.Size = V3(r, r, r) * 0.92 * pulse
			O.core.CFrame = CF(pos)
			O.inner.Size = V3(r, r, r) * 0.5
			O.inner.CFrame = CF(pos)
			O.glowP.CFrame = CF(pos)
			O.glowBB.Size = UDim2.fromScale(r * 3.2 * pulse, r * 3.2 * pulse)
			O.glowImg.ImageTransparency = clamp(0.75 - 0.35 * k, 0, 1)
			O.light.Brightness = 3.5 * k * (0.85 + 0.15 * sin(t * 23))
			O.light.Range = 8 + r * 4
			O.fire.Size = ns(r * 0.55, r * 0.8, 0)
			O.fire.Rate = (if low then 8 else 22) * k
			-- crosta em duas camadas girando em eixos diferentes; cada placa "respira" e abre frestas de luz
			local rotA = CFrame.Angles(t * 1.3, t * 2.1, 0)
			local rotB = CFrame.Angles(0, -t * 1.7, t * 1.1)
			local nP = #O.plates
			for i, P in ipairs(O.plates) do
				local vis = clamp(k * nP - (i - 1), 0, 1) -- as placas se fixam uma a uma durante a formacao
				local dir = ((if P.layer == 0 then rotA else rotB) * CF(P.dir)).Position
				local breathe = 0.5 + 0.09 * sin(t * 4.2 + P.ph)
				local pp = pos + dir * r * breathe * (0.6 + 0.4 * vis) + dir * (1 - vis) * r * 1.8
				P.p.Size = P.sz * r * (0.3 + 0.7 * vis)
				P.p.CFrame = CFrame.lookAt(pp, pp + dir) * CFrame.Angles(-math.pi / 2, 0, P.roll + t * 0.4)
				P.p.Transparency = 1 - vis
			end
		end
		function O.shatter(vel)
			-- a crosta vira fragmentos incandescentes por baixo
			for _, P in ipairs(O.plates) do
				if P.p.Parent then
					local dir = (P.p.Position - (O.pos or P.p.Position))
					dir = if dir.Magnitude > 0.01 then dir.Unit else V3(0, 1, 0)
					P.p.Color = CRUST:Lerp(MAGMA, 0.25)
					toss(token, P.p, dir * (26 + rand() * 18) + V3(0, 14, 0) + (vel or Vector3.zero) * 0.15, 0.95)
				end
			end
			O.plates = {}
			for _, p in ipairs({ O.core, O.inner, O.glowP }) do
				if p.Parent then
					p:Destroy()
				end
			end
		end
		return O
	end
	-- gota de lava em arco que, ao tocar o chao, deixa um respingo incandescente que esfria
	local function lavaSplash(token, from, vel, ignore)
		local dp = own(token, part({ Size = V3(0.6, 0.6, 0.6), Color = CORE_MID, CFrame = CF(from) }))
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = dp
		local pos, v = from, vel
		local c0 = os.clock()
		local cc
		cc = RunService.Heartbeat:Connect(function(dt)
			if os.clock() - c0 > 1.6 or not dp.Parent then
				cc:Disconnect()
				if dp.Parent then
					dp:Destroy()
				end
				return
			end
			v += V3(0, -70 * dt, 0)
			pos += v * dt
			local sp = v.Magnitude
			sm.Scale = V3(0.8, 0.8 + math.min(1.4, sp / 40), 0.8)
			dp.CFrame = CFrame.lookAt(pos, pos + v) * CFrame.Angles(math.pi / 2, 0, 0)
			local gy3 = groundInfo(pos, ignore)
			if pos.Y <= gy3 + 0.2 and v.Y < 0 then
				cc:Disconnect()
				dp:Destroy()
				local s = 1.2 + rand() * 1.4
				local sp2 = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.1, s, s), Color = MAGMA,
					CFrame = CF(V3(pos.X, gy3 + 0.05, pos.Z)) * CFrame.Angles(0, 0, math.pi / 2) }))
				every(token, 2.2, function(a)
					local e = clamp(a / 0.08, 0, 1)
					sp2.Size = V3(0.1, s * (0.4 + 0.6 * e), s * (0.4 + 0.6 * e))
					sp2.Color = MAGMA:Lerp(MAGMA_D, a):Lerp(CRUST, a * a)
					sp2.Transparency = clamp((a - 0.6) / 0.4, 0, 1)
				end, function()
					sp2:Destroy()
				end)
				VFXKit.emit("Embers", pos, 2, MAGMA)
			end
		end)
		ownConn(token, cc)
	end

	FX["LavaOrb:form"] = function(d, token)
		local char = d.char
		local dur = tonumber(d.dur) or 1.5
		local low = lowQv()
		local c = castOf(token)
		local O = moltenOrb(token, 3.2, low)
		c.data.orb = O
		local root = rootOf(char)
		local function orbPos()
			local rp = rootOf(char)
			local fwd = if rp then rp.CFrame.LookVector else V3(0, 0, -1)
			return handPos(char, "Left") + fwd * 2.6 + V3(0, 0.5, 0)
		end
		-- correntes de magma subindo do chao em espiral ate a palma
		local streams = {}
		local g0 = root and V3(root.Position.X, gY(root.Position, char), root.Position.Z) or Vector3.zero
		local tipHost = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(orbPos()) }))
		local tipAtt = Instance.new("Attachment")
		tipAtt.Parent = tipHost
		for i = 1, (if low then 2 else 3) do
			local gh = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(g0) }))
			local ga = Instance.new("Attachment")
			ga.Parent = gh
			local bm = Instance.new("Beam")
			bm.Attachment0, bm.Attachment1 = ga, tipAtt
			bm.Texture = TEX.Trail
			bm.TextureMode = Enum.TextureMode.Wrap
			bm.TextureLength = 3
			bm.TextureSpeed = 2.6
			bm.LightEmission = 1
			bm.LightInfluence = 0
			bm.Brightness = 2.5
			bm.FaceCamera = true
			bm.Segments = 16
			bm.Color = ColorSequence.new(MAGMA_D, CORE_HOT)
			bm.Transparency = NumberSequence.new(1)
			bm.Parent = gh
			streams[i] = { host = gh, b = bm, off = i * math.pi * 2 / 3 }
			-- buraco de onde o magma sai: pequena cratera quente
			local ang = streams[i].off
			crater(token, g0 + V3(cos(ang) * 6, 0, sin(ang) * 6), 1.8, { low = low, life = dur + 1.2, debris = 1, ignore = char,
				rings = { { r = 1.8, n = if low then 3 else 5, s = 1 } } })
		end
		sfx(WHOOSH, g0, 0.4, 0.45)
		task.delay(dur * 0.5, function()
			if casts[token] then
				sfx(WHOOSH, g0, 0.45, 0.65)
			end
		end)
		local dripAcc = 0
		every(token, dur + 0.5, function(_, dt, t)
			if c.data.thrown then
				return
			end
			local a = clamp(t / dur, 0, 1)
			local e = 1 - (1 - a) ^ 2
			local p = orbPos()
			tipHost.CFrame = CF(p)
			O.set(p, math.max(0.08, e), t)
			for _, S in ipairs(streams) do
				local ang = S.off + t * 2.2
				S.host.CFrame = CF(g0 + V3(cos(ang) * 6, 0.3, sin(ang) * 6))
				local vis = if t < dur then clamp(t / 0.3, 0, 1) else clamp(1 - (t - dur) / 0.2, 0, 1)
				S.b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1 - 0.6 * vis), NumberSequenceKeypoint.new(1, 1 - 0.95 * vis) })
				S.b.Width0, S.b.Width1 = 0.5 + 0.4 * e, 0.25
				S.b.CurveSize0 = 7 * sin(ang)
				S.b.CurveSize1 = -4 * cos(ang)
			end
			-- gotas pingando da esfera (peso do magma)
			dripAcc += dt
			if e > 0.4 and dripAcc > (if low then 0.25 else 0.1) then
				dripAcc = 0
				local dp = own(token, part({ Size = V3(0.35, 0.35, 0.35), Color = CORE_MID, CFrame = CF(p - V3(0, O.R * e * 0.45, 0)) }))
				local sm = Instance.new("SpecialMesh")
				sm.MeshType = Enum.MeshType.Sphere
				sm.Scale = V3(0.8, 1.6, 0.8)
				sm.Parent = dp
				toss(token, dp, V3(rand() * 2 - 1, -3, rand() * 2 - 1), 0.5)
			end
		end)
		if isMe(d) then
			fovKick(-4, dur * 0.8, 0.2, 0.3)
		end
	end

	FX["LavaOrb:throw"] = function(d, token)
		local c = castOf(token)
		local goal = d.goal
		local travel = tonumber(d.travel) or 0.4
		if typeof(goal) ~= "Vector3" then
			return
		end
		local low = lowQv()
		local O = c.data.orb or moltenOrb(token, 3.2, low)
		c.data.orb = O
		c.data.thrown = true
		local from = O.pos or (if typeof(d.from) == "Vector3" then d.from else goal + V3(0, 10, 0))
		local ctrl = from:Lerp(goal, 0.5) + V3(0, 5 + (goal - from).Magnitude * 0.08, 0)
		-- rastro de magma e fumaca
		local a0 = Instance.new("Attachment")
		a0.Position = V3(0, 1.2, 0)
		a0.Parent = O.core
		local a1 = Instance.new("Attachment")
		a1.Position = V3(0, -1.2, 0)
		a1.Parent = O.core
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Texture = TEX.Trail
		tr.LightEmission = 1
		tr.Brightness = 2.5
		tr.Lifetime = 0.3
		tr.FaceCamera = true
		tr.Color = ColorSequence.new(CORE_HOT, MAGMA_D)
		tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
		tr.Parent = O.core
		local smoke = emitter(O.core, {
			Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(60, 44, 38)), Size = ns(1.6, 3.4), Transparency = ns(0.4, 1),
			Lifetime = NumberRange.new(0.5, 0.8), Rate = if low then 10 else 26, Speed = NumberRange.new(0, 1), LightEmission = 0, Rotation = NumberRange.new(0, 360),
		})
		own(token, smoke)
		sfx(LUNGE, from, 0.7, 0.75)
		sfx(WHOOSH, from, 0.6, 0.6)
		every(token, travel, function(a, _, t)
			local p = from:Lerp(ctrl, a):Lerp(ctrl:Lerp(goal, a), a)
			O.set(p, 1, t * 3 + 5)
			if rand() < 0.5 then
				VFXKit.emit("Embers", p, 1, MAGMA)
			end
		end)
	end

	FX["LavaOrb:blast"] = function(d, token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local c = castOf(token)
		c.keep = true
		local life = tonumber(d.life) or 4.5
		local r = tonumber(d.r) or 6
		task.delay(life + 1, function()
			cleanup(token)
		end)
		local low = lowQv()
		local me = isMe(d)
		local gy0 = groundInfo(pos, d.char)
		local g = V3(pos.X, gy0, pos.Z)
		-- 1) a crosta estoura em fragmentos, clarão e bola de fogo
		if c.data.orb then
			c.data.orb.shatter(V3(0, 10, 0))
			c.data.orb = nil
		end
		VFXKit.impact(g + V3(0, 2, 0), MAGMA, 2.8)
		VFXKit.screenFlash(CORE_HOT, if me then 0.28 else 0.08, 0.2)
		local fb = own(token, part({ Transparency = 1, Size = V3(3, 1, 3), CFrame = CF(g + V3(0, 1, 0)) }))
		local fire = emitter(fb, {
			Texture = TEX.AuraFlame, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
			Color = cs(CORE_HOT, MAGMA), Size = ns(5, 9, 3), Transparency = ns(0, 0.35, 1), Lifetime = NumberRange.new(0.45, 0.75),
			Speed = NumberRange.new(10, 22), SpreadAngle = Vector2.new(70, 70), Acceleration = V3(0, 10, 0), Brightness = 4,
			Shape = Enum.ParticleEmitterShape.Disc, EmissionDirection = Enum.NormalId.Top,
		})
		fire:Emit(if low then 8 else 16)
		local ash = emitter(fb, {
			Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(90, 60, 46), Color3.fromRGB(36, 30, 28)), Size = ns(4, 10), Transparency = ns(0.3, 1),
			Lifetime = NumberRange.new(1.3, 2), Speed = NumberRange.new(9, 15), SpreadAngle = Vector2.new(25, 25), Acceleration = V3(0, 3, 0),
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40), LightEmission = 0.1, Shape = Enum.ParticleEmitterShape.Disc,
			EmissionDirection = Enum.NormalId.Top,
		})
		ash:Emit(if low then 5 else 10)
		kill(fb, 2.4)
		-- 2) chao parte em cratera quente
		crater(token, g, 7.5, { low = low, life = 2.6, ignore = d.char })
		VFXKit.shockRing(g + V3(0, 0.4, 0), 18, MAGMA, 0.45)
		-- 3) respingos de lava em arco que deixam marcas incandescentes no chao
		for _ = 1, (if low then 7 else 14) do
			local dv = V3(rand() * 2 - 1, 0, rand() * 2 - 1)
			dv = (if dv.Magnitude > 0.01 then dv.Unit else V3(1, 0, 0)) * (12 + rand() * 18) + V3(0, 16 + rand() * 14, 0)
			lavaSplash(token, g + V3(0, 1.5, 0), dv, d.char)
		end
		-- 4) pocas de lava vivas (formato irregular: 3 lobos sobrepostos). Camadas: borda de rocha escura, magma vermelho-
		-- alaranjado por baixo, crosta CrackedLava por cima (rachaduras acesas) que gira devagar, bolhas que estouram e calor.
		local POOL_GLOW = Color3.fromRGB(255, 84, 18)
		local POOL_CRUST = Color3.fromRGB(255, 110, 50)
		for pi, p in ipairs(d.puddles or {}) do
			local py = groundInfo(p, d.char)
			local pc = V3(p.X, py + 0.06, p.Z)
			local lobes = {}
			for li = 1, 3 do
				local ang = rand() * math.pi * 2
				local off = if li == 1 then Vector3.zero else V3(cos(ang), 0, sin(ang)) * r * (0.35 + rand() * 0.25)
				local sc = if li == 1 then 1 else 0.55 + rand() * 0.2
				local rim = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.14, 0.1, 0.1), Color = CRUST, Material = Enum.Material.Basalt }))
				rim.Material = Enum.Material.Basalt
				local glow = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.18, 0.1, 0.1), Color = POOL_GLOW }))
				local crust = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.22, 0.1, 0.1), Color = POOL_CRUST, Material = Enum.Material.CrackedLava }))
				crust.Material = Enum.Material.CrackedLava
				lobes[li] = { rim = rim, glow = glow, crust = crust, off = off, sc = sc, spin = (rand() - 0.5) * 0.5 }
			end
			local heat = emitter(lobes[1].glow, {
				Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(110, 60, 44)), Size = ns(1.5, 3.5), Transparency = ns(0.78, 1),
				Lifetime = NumberRange.new(1, 1.6), Rate = if low then 1.5 else 4, Speed = NumberRange.new(2, 4), LightEmission = 0.15,
				Shape = Enum.ParticleEmitterShape.Cylinder, Rotation = NumberRange.new(0, 360),
			})
			local L = light(lobes[1].glow, MAGMA, r * 2, 0)
			local bubAcc = 0
			local delay = 0.12 + pi * 0.08
			every(token, life + delay, function(_, dt, t)
				local lt = t - delay
				if lt < 0 then
					return
				end
				local a = clamp(lt / life, 0, 1)
				local grow = 1 - (1 - clamp(lt / 0.4, 0, 1)) ^ 3 -- a lava escorre e se espalha
				local cool = clamp((a - 0.7) / 0.3, 0, 1)
				for li, Lb in ipairs(lobes) do
					local s = r * 2 * Lb.sc * grow * (1 - cool * 0.2)
					local c0 = pc + Lb.off * grow + V3(0, 0.01 * li, 0)
					local rot = CFrame.Angles(0, 0, math.pi / 2)
					Lb.rim.Size = V3(0.14, s * 1.12, s * 1.12)
					Lb.rim.CFrame = CF(c0) * rot
					Lb.glow.Size = V3(0.18, s, s)
					Lb.glow.CFrame = CF(c0 + V3(0, 0.02, 0)) * rot
					Lb.glow.Color = POOL_GLOW:Lerp(Color3.fromRGB(255, 140, 40), 0.3 + 0.3 * sin(lt * 3 + li)):Lerp(MAGMA_D, cool)
					Lb.glow.Transparency = cool * 0.9
					Lb.crust.Size = V3(0.22, s * 0.9, s * 0.9)
					Lb.crust.CFrame = CF(c0 + V3(0, 0.04, 0)) * CFrame.Angles(0, lt * Lb.spin, 0) * rot
					-- a crosta fica mais escura e fechada conforme esfria
					Lb.crust.Color = POOL_CRUST:Lerp(Color3.fromRGB(60, 30, 24), cool)
					Lb.crust.Transparency = clamp((a - 0.9) / 0.1, 0, 1)
					Lb.rim.Transparency = clamp((a - 0.88) / 0.12, 0, 1)
				end
				L.Brightness = 1.8 * grow * (1 - cool) * (0.85 + 0.15 * sin(lt * 9))
				heat.Rate = (if low then 1.5 else 4) * (1 - cool)
				bubAcc += dt
				if cool < 0.6 and bubAcc > (if low then 0.5 else 0.25) then
					bubAcc = 0
					local ang = rand() * math.pi * 2
					local bp = pc + V3(cos(ang), 0, sin(ang)) * (rand() * r * 0.7) + V3(0, 0.1, 0)
					local b = own(token, part({ Shape = Enum.PartType.Ball, Size = V3(0.2, 0.2, 0.2), Color = POOL_GLOW, CFrame = CF(bp) }))
					local bs = 0.5 + rand() * 0.7
					every(token, 0.5, function(k)
						local z = bs * math.sin(k * math.pi * 0.85)
						b.Size = V3(z, z * 0.6, z)
						b.CFrame = CF(bp + V3(0, z * 0.15, 0))
					end, function()
						b:Destroy()
						VFXKit.emit("Embers", bp + V3(0, 0.3, 0), 2, MAGMA)
					end)
				end
			end, function()
				for _, Lb in ipairs(lobes) do
					Lb.rim:Destroy()
					Lb.glow:Destroy()
					Lb.crust:Destroy()
				end
			end)
		end
		local fl = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(g + V3(0, 4, 0)) }))
		local Lb = light(fl, MAGMA, 26, 3.5)
		tw(Lb, 0.8, { Brightness = 0 })
		kill(fl, 0.9)
		shake(g, 1.3)
		if me then
			VFXKit.hitStop(0.07)
		end
		sfx(BOOM, g, 0.95, 0.8)
		sfx(SFX.WoodLand, g, 0.6, 0.6)
	end

	-- queimadura: o inimigo que pisa na lava pega fogo por alguns segundos (visual; o dano e do servidor)
	FX["LavaOrb:burn"] = function(d)
		local m = d.target
		local dur = tonumber(d.dur) or 2
		local r = typeof(m) == "Instance" and m:FindFirstChild("HumanoidRootPart")
		if not r then
			return
		end
		local old = r:FindFirstChild("LavaBurnFX")
		if old then
			old:SetAttribute("Until", os.clock() + dur)
			return
		end
		local att = Instance.new("Attachment")
		att.Name = "LavaBurnFX"
		att:SetAttribute("Until", os.clock() + dur)
		att.Parent = r
		local fe = emitter(att, {
			Texture = TEX.AuraFlame, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.Loop,
			FlipbookFramerate = NumberRange.new(24, 30), Color = cs(CORE_HOT, MAGMA), Size = ns(1.6, 2.4, 0), Transparency = ns(0.15, 0.4, 1),
			Lifetime = NumberRange.new(0.3, 0.5), Rate = 22, Speed = NumberRange.new(2, 5), Acceleration = V3(0, 8, 0), Brightness = 3,
			SpreadAngle = Vector2.new(30, 30),
		})
		local sm = emitter(att, {
			Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(50, 40, 36)), Size = ns(1, 2.5), Transparency = ns(0.5, 1),
			Lifetime = NumberRange.new(0.6, 1), Rate = 6, Speed = NumberRange.new(3, 5), LightEmission = 0,
		})
		task.spawn(function()
			while att.Parent and os.clock() < (att:GetAttribute("Until") or 0) do
				task.wait(0.2)
			end
			fe.Enabled = false
			sm.Enabled = false
			Debris:AddItem(att, 0.8)
		end)
	end
	-- ========== 5) VULCAO — Chuva de Magma ==========
	-- Referencias de design (chuvas de meteoros em ARPGs): atraso legivel entre conjurar e cair, cada pedaco com sua
	-- propria area marcada no chao (marca de baixa intensidade para nao esconder os personagens) e impactos em
	-- sequencia (nunca todos juntos). A esfera nasce centralizada entre as garras, a outra mao a alimenta em pulsos
	-- (ela cresce muito), e e arremessada ao alto; la em cima a crosta racha e se parte em pedacos de magma que caem
	-- em espiral do alvo para fora, cada um com cratera, bola de fogo e onda de calor proprias.
	local function clawPos(char, side)
		return handPos(char, side)
	end
	local function streamBeam(token, a0, a1, w)
		local bm = Instance.new("Beam")
		bm.Attachment0, bm.Attachment1 = a0, a1
		bm.Texture = TEX.Trail
		bm.TextureMode = Enum.TextureMode.Wrap
		bm.TextureLength = 2.5
		bm.TextureSpeed = 3
		bm.LightEmission = 1
		bm.LightInfluence = 0
		bm.Brightness = 2.6
		bm.FaceCamera = true
		bm.Segments = 12
		bm.Width0, bm.Width1 = w, w * 0.5
		bm.Color = ColorSequence.new(CORE_HOT, MAGMA)
		bm.Transparency = NumberSequence.new(1)
		bm.Parent = a0.Parent
		return own(token, bm)
	end
	local function attAt(token)
		local h = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2) }))
		local a = Instance.new("Attachment")
		a.Parent = h
		return h, a
	end

	FX["MeteorShower:form1"] = function(d, token)
		local char = d.char
		local c = castOf(token)
		local low = lowQv()
		local O = moltenOrb(token, 2.6, low)
		c.data.orb = O
		c.data.size = 0.35
		local feedT = tonumber(d.feedT) or 1.0
		local throwT = tonumber(d.throwT) or 2.1
		-- correntes das duas garras ate a esfera
		local hR, aR = attAt(token)
		local hL, aL = attAt(token)
		local hO, aO = attAt(token)
		local bR = streamBeam(token, aR, aO, 0.35)
		local bL = streamBeam(token, aL, aO, 0.35)
		local root = rootOf(char)
		local g0 = root and V3(root.Position.X, gY(root.Position, char), root.Position.Z) or Vector3.zero
		local heat, hL2 = VFXKit.plane("ClawOrbHeat", CF(g0 + V3(0, 0.12, 0)), Vector2.new(10, 10), TEX.Ring, MAGMA, 1.8)
		own(token, heat)
		sfx(WHOOSH, g0, 0.4, 0.5)
		local pulses = { 1.15, 1.45, 1.75 } -- empurroes da mao que alimenta
		local pIdx = 1
		every(token, throwT + 0.2, function(_, dt, t)
			if c.data.thrown then
				return
			end
			local cR, cL = clawPos(char, "Right"), clawPos(char, "Left")
			local rp = rootOf(char)
			local fwd = if rp then rp.CFrame.LookVector else V3(0, 0, -1)
			-- fase 1: entre as garras; fase 2: a mao direita segura, a esquerda bombeia energia
			local center = if t < feedT then (cR + cL) / 2 + fwd * 1.2 + V3(0, 0.3, 0) else cR + fwd * 2.2 + V3(0, 1.6 + c.data.size * 1.2, 0)
			c.data.center = center
			local grow
			if t < feedT then
				grow = 0.35 + 0.35 * (t / feedT)
			else
				local k = clamp((t - feedT) / (throwT - feedT - 0.15), 0, 1)
				grow = 0.7 + 1.5 * (1 - (1 - k) ^ 2)
			end
			c.data.size = grow
			O.set(center, grow, t)
			hR.CFrame = CF(cR)
			hL.CFrame = CF(cL)
			hO.CFrame = CF(center)
			local v1 = clamp(t / 0.3, 0, 1)
			bR.Transparency = NumberSequence.new(if t < feedT then 1 - 0.7 * v1 else 0.8)
			-- pulso de alimentacao: a corrente da mao esquerda engrossa e a esfera incha
			local pulse = 0
			for _, pt in ipairs(pulses) do
				local dtp = t - pt
				if dtp > -0.05 and dtp < 0.3 then
					pulse = math.max(pulse, 1 - math.abs(dtp - 0.08) / 0.25)
				end
			end
			bL.Transparency = NumberSequence.new(1 - (if t < feedT then 0.7 * v1 else 0.25 + 0.7 * pulse))
			bL.Width0 = 0.35 + 1.2 * pulse
			bL.Width1 = 0.2 + 0.8 * pulse
			if pIdx <= #pulses and t >= pulses[pIdx] then
				pIdx += 1
				ripplePulse(center, O.R * grow * 0.6, O.R * grow * 1.6, MAGMA_Y)
				VFXKit.emit("Embers", cL, 6, MAGMA)
				sfx(WHOOSH, center, 0.45, 0.6 + pIdx * 0.08)
				if isMe(d) then
					VFXKit.shake(0.15 + 0.05 * pIdx)
				end
			end
			-- chao esquentando sob o personagem
			local s = 8 + 10 * clamp(t / throwT, 0, 1)
			heat.Size = V3(s, 0.05, s)
			heat.CFrame = CF((rp and V3(rp.Position.X, g0.Y, rp.Position.Z) or g0) + V3(0, 0.12, 0)) * CFrame.Angles(0, t, 0)
			for _, img in ipairs(hL2) do
				img.ImageTransparency = 0.85 - 0.4 * clamp(t / throwT, 0, 1)
			end
		end)
		if isMe(d) then
			fovKick(6, throwT * 0.8, 0.3, 0.5)
		end
	end
	FX["MeteorShower:form2"] = function() end -- a alimentacao ja e animada no form1 (fase 2)

	FX["MeteorShower:throw"] = function(d, token)
		local c = castOf(token)
		local apex = d.apex
		local dur = tonumber(d.dur) or 0.65
		if typeof(apex) ~= "Vector3" then
			return
		end
		c.data.thrown = true
		local low = lowQv()
		local O = c.data.orb or moltenOrb(token, 2.6, low)
		c.data.orb = O
		local from = c.data.center or (if typeof(d.from) == "Vector3" then d.from else apex - V3(0, 40, 0))
		local size = c.data.size or 2.2
		local a0 = Instance.new("Attachment")
		a0.Position = V3(1.5, 0, 0)
		a0.Parent = O.core
		local a1 = Instance.new("Attachment")
		a1.Position = V3(-1.5, 0, 0)
		a1.Parent = O.core
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Texture = TEX.Trail
		tr.LightEmission = 1
		tr.Brightness = 2.5
		tr.Lifetime = 0.35
		tr.FaceCamera = true
		tr.Color = ColorSequence.new(CORE_HOT, MAGMA_D)
		tr.Parent = O.core
		sfx(LUNGE, from, 0.7, 0.6)
		sfx(WHOOSH, from, 0.7, 0.5)
		every(token, dur, function(a, _, t)
			local e = 1 - (1 - a) ^ 2
			local ctrl = from:Lerp(apex, 0.5) + V3(0, 6, 0)
			local p = from:Lerp(ctrl, e):Lerp(ctrl:Lerp(apex, e), e)
			O.set(p, size * (1 + 0.15 * a), t * 2 + 3)
		end)
	end

	-- no alto: a crosta racha (luz vazando), a esfera estoura e os pedacos partem para os seus pontos
	FX["MeteorShower:burst"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		local spots = d.spots or {}
		local gap = tonumber(d.gap) or 0.17
		task.delay(1.2 + #spots * gap + 3, function()
			cleanup(token)
		end)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local O = c.data.orb
		if O then
			O.shatter(Vector3.zero)
			c.data.orb = nil
		end
		VFXKit.impact(pos, MAGMA, 2.6)
		ripplePulse(pos, 3, 22, MAGMA_Y)
		local fl = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(pos) }))
		local L = light(fl, MAGMA, 60, 6)
		tw(L, 0.8, { Brightness = 0 })
		local fb = emitter(fl, {
			Texture = TEX.AuraFlame, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
			Color = cs(CORE_HOT, MAGMA), Size = ns(5, 9, 2), Transparency = ns(0, 0.35, 1), Lifetime = NumberRange.new(0.4, 0.6),
			Speed = NumberRange.new(10, 20), SpreadAngle = Vector2.new(180, 180), Brightness = 4,
		})
		fb:Emit(12)
		sfx(BOOM, pos, 0.8, 0.7)
		-- marcas de queda no chao, de baixa intensidade, aparecendo na ordem das quedas
		c.data.marks = {}
		for i, s in ipairs(spots) do
			if typeof(s) == "Vector3" then
				local mk, ml = VFXKit.plane("MeteorMark", CF(s + V3(0, 0.15, 0)), Vector2.new(4, 4), TEX.Ring, MAGMA, 1.4)
				own(token, mk)
				for _, img in ipairs(ml) do
					img.ImageTransparency = 1
				end
				c.data.marks[i] = { p = mk, labels = ml, t0 = os.clock() + (i - 1) * gap * 0.5 }
			end
		end
		local R = tonumber(d.r) or 17.8
		every(token, 1.2 + #spots * gap + 0.6, function()
			local now = os.clock()
			for _, M in pairs(c.data.marks) do
				if M.p.Parent then
					local k = clamp((now - M.t0) / 0.6, 0, 1)
					local s = R * 2 * (0.4 + 0.6 * k)
					M.p.Size = V3(s, 0.05, s)
					M.p.CFrame = CF(M.p.Position) * CFrame.Angles(0, now * 0.8, 0)
					for _, img in ipairs(M.labels) do
						img.ImageTransparency = 1 - 0.32 * k
					end
				end
			end
		end)
	end

	-- cada pedaco: rocha de crosta incandescente caindo com fogo e fumaca, impacto com cratera e bola de fogo
	FX["MeteorShower:chunk"] = function(d, token)
		local c = castOf(token)
		local p, from = d.pos, d.from
		local dur = tonumber(d.dur) or 0.45
		local i = tonumber(d.i) or 1
		if typeof(p) ~= "Vector3" or typeof(from) ~= "Vector3" then
			return
		end
		local low = lowQv()
		local R = tonumber(d.r) or 17.8
		local size = 2.2 + rand() * 1.2
		local rock = own(token, part({ Size = V3(size, size * 0.85, size * 0.95), Color = Color3.fromRGB(120, 44, 26), Material = Enum.Material.CrackedLava }))
		rock.Material = Enum.Material.CrackedLava
		local core = own(token, part({ Shape = Enum.PartType.Ball, Size = V3(size * 0.95, size * 0.95, size * 0.95), Color = CORE_MID, Transparency = 0.2 }))
		local fire = emitter(core, {
			Texture = TEX.AuraFlame, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.Loop,
			FlipbookFramerate = NumberRange.new(24, 30), Color = cs(CORE_HOT, MAGMA), Size = ns(size * 1.1, size * 1.6, 0), Transparency = ns(0.1, 0.4, 1),
			Lifetime = NumberRange.new(0.2, 0.3), Rate = if low then 20 else 40, Speed = NumberRange.new(0, 2), Brightness = 3,
		})
		local smoke = emitter(core, {
			Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(60, 44, 38)), Size = ns(size, size * 2.5), Transparency = ns(0.45, 1),
			Lifetime = NumberRange.new(0.5, 0.8), Rate = if low then 10 else 22, Speed = NumberRange.new(0, 1), LightEmission = 0, Rotation = NumberRange.new(0, 360),
		})
		local a0 = Instance.new("Attachment")
		a0.Position = V3(size * 0.5, 0, 0)
		a0.Parent = core
		local a1 = Instance.new("Attachment")
		a1.Position = V3(-size * 0.5, 0, 0)
		a1.Parent = core
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Texture = TEX.Trail
		tr.LightEmission = 1
		tr.Brightness = 2
		tr.Lifetime = 0.25
		tr.FaceCamera = true
		tr.Color = ColorSequence.new(CORE_HOT, MAGMA_D)
		tr.Parent = core
		local spin = V3(rand() * 8 - 4, rand() * 8 - 4, rand() * 8 - 4)
		local side = V3(rand() * 2 - 1, 0, rand() * 2 - 1) * 8
		local hitP = p + V3(0, size * 0.3, 0)
		every(token, dur, function(a, _, t)
			local e = a * a
			local ctrl = from:Lerp(hitP, 0.4) + side + V3(0, 6, 0)
			local pos = from:Lerp(ctrl, e):Lerp(ctrl:Lerp(hitP, e), e)
			core.CFrame = CF(pos)
			rock.CFrame = CF(pos) * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
		end, function()
			fire.Enabled = false
			smoke.Enabled = false
			rock:Destroy()
			kill(core, 0.3)
			core.Transparency = 1
			local mk = c.data.marks and c.data.marks[i]
			if mk and mk.p.Parent then
				mk.p:Destroy()
			end
			-- impacto proprio deste pedaco: cratera do chao, bola de fogo, onda de calor, luz e som com variacao
			local gy0 = groundInfo(p, d.char)
			local g = V3(p.X, gy0, p.Z)
			crater(token, g, R * 0.42, { low = low, life = 2.2, debris = if low then 2 else 4, ignore = d.char,
				rings = { { r = R * 0.42, n = if low then 4 else 6, s = 1 } } })
			local fb = own(token, part({ Transparency = 1, Size = V3(2, 1, 2), CFrame = CF(g + V3(0, 1, 0)) }))
			local burst = emitter(fb, {
				Texture = TEX.AuraFlame, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
				Color = cs(CORE_HOT, MAGMA), Size = ns(4, 7, 2), Transparency = ns(0, 0.35, 1), Lifetime = NumberRange.new(0.4, 0.6),
				Speed = NumberRange.new(8, 16), SpreadAngle = Vector2.new(60, 60), Acceleration = V3(0, 8, 0), Brightness = 4,
				Shape = Enum.ParticleEmitterShape.Disc, EmissionDirection = Enum.NormalId.Top,
			})
			burst:Emit(if low then 5 else 10)
			local L = light(fb, MAGMA, R * 1.4, 3)
			tw(L, 0.6, { Brightness = 0 })
			kill(fb, 1)
			VFXKit.shockRing(g + V3(0, 0.4, 0), R, MAGMA, 0.45)
			VFXKit.emit("Smoke", g + V3(0, 1, 0), if low then 3 else 6, Color3.fromRGB(80, 60, 50))
			VFXKit.emit("Embers", g + V3(0, 1, 0), if low then 8 else 16, MAGMA)
			shake(g, 0.6)
			if isMe(d) and i % 3 == 1 then
				VFXKit.hitStop(0.03)
			end
			sfx(BOOM, g, 0.7, 0.75 + (i % 4) * 0.08)
		end)
		sfx(WHOOSH, from, 0.35, 0.8 + (i % 3) * 0.1)
	end
end

-- ========== 6) VULCAO — Espada Colossal de Magma ==========
FX["MagmaColossalSword:rise"] = function(d, token)
	local root = rootOf(d.char)
	if not root then
		return
	end
	VFXKit.shockRing(root.Position - V3(0, 2.5, 0), 16, MAGMA, 0.5)
	VFXKit.emit("Embers", root.Position, 40, MAGMA)
	VFXKit.emit("Smoke", root.Position - V3(0, 2, 0), 10, Color3.fromRGB(90, 70, 60))
	local host = own(token, part({ Transparency = 1, Size = V3(2, 3, 2), CFrame = root.CFrame }))
	addTrail(token, host, MAGMA_Y, MAGMA, 0.5, 1.4)
	every(token, tonumber(d.dur) or 1.1, function()
		local rp = rootOf(d.char)
		if rp then
			host.CFrame = rp.CFrame
		end
	end)
	sfx(WHOOSH, root.Position, 0.8, 0.65)
	if isMe(d) then
		fovKick(10, 0.5, 0.6, 0.6)
	end
end
FX["MagmaColossalSword:summon"] = function(d, token)
	local pos, goal = d.pos, d.goal
	if typeof(pos) ~= "Vector3" then
		return
	end
	local B = buildBlade(token, 44, 6.5, MAGMA_Y, MAGMA_D, Enum.Material.CrackedLava)
	B.blade.Transparency = 0
	local c = castOf(token)
	c.data.sword = B
	c.data.swordPos = pos
	local fe = emitter(B.blade, { Texture = TEX.AuraFlame, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.Loop,
		FlipbookFramerate = NumberRange.new(22, 30), Color = cs(MAGMA_Y, MAGMA), Size = ns(3, 4.5, 0), Transparency = ns(0.2, 0.5, 1),
		Lifetime = NumberRange.new(0.25, 0.45), Rate = 70, Speed = NumberRange.new(1, 4), Shape = Enum.ParticleEmitterShape.Box,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, Brightness = 3 })
	light(B.blade, MAGMA, 60, 5)
	c.data.swordFire = fe
	local target = if typeof(goal) == "Vector3" then goal else pos + V3(0, -10, -20)
	every(token, 1.25, function(a, _, t)
		local k = 1 - (1 - clamp(a / 0.8, 0, 1)) ^ 3
		local tp = target
		if typeof(d.target) == "Instance" then
			local r = d.target:FindFirstChild("HumanoidRootPart")
			if r then
				tp = r.Position
			end
		end
		local aimCF = CFrame.lookAt(pos, tp) * CFrame.Angles(-math.pi / 2, 0, 0)
		B.place(aimCF * CF(0, -26 * k, 0), 0.1 + 0.9 * k)
		B.setT(0)
		if rand() < 0.5 then
			VFXKit.emit("Embers", pos + V3(rand() * 20 - 10, -rand() * 10, rand() * 20 - 10), 2, MAGMA)
		end
	end)
	VFXKit.impact(pos, MAGMA_Y, 2.5)
	sfx(BOOM, pos, 0.7, 0.55)
	shake(pos, 0.6)
end
FX["MagmaColossalSword:launch"] = function(d, token)
	local c = castOf(token)
	local B = c.data.sword
	local from, goal, travel = d.from, d.goal, tonumber(d.travel) or 0.42
	if not B or typeof(goal) ~= "Vector3" then
		return
	end
	addTrail(token, B.blade, MAGMA_Y, MAGMA_D, 0.5, 3)
	local dirv = goal - from
	sfx(WHOOSH, from, 1, 0.5)
	every(token, travel, function(a)
		local p = from:Lerp(goal, a * a)
		B.place(CFrame.lookAt(p, p + dirv) * CFrame.Angles(-math.pi / 2, 0, 0) * CF(0, -48, 0), 1)
	end)
end
FX["MagmaColossalSword:carry"] = function(d, token)
	local c = castOf(token)
	local B = c.data.sword
	local from, to, dur = d.from, d.to, tonumber(d.dur) or 0.55
	if not B or typeof(to) ~= "Vector3" then
		return
	end
	every(token, dur, function(a)
		local p = from:Lerp(to, a * a)
		B.place(CF(p) * CFrame.Angles(math.pi, 0, 0) * CF(0, -48, 0), 1)
	end)
	VFXKit.emit("Embers", from, 20, MAGMA)
end
FX["MagmaColossalSword:impact"] = function(d, token)
	local pos = d.pos
	if typeof(pos) ~= "Vector3" then
		return
	end
	local c = castOf(token)
	blast(token, pos + V3(0, 1, 0), 22, MAGMA, MAGMA_Y, { crackDur = 3.5 })
	task.delay(0.1, function()
		VFXKit.shockRing(pos + V3(0, 0.6, 0), 34, MAGMA_D, 0.7)
		VFXKit.groundCrack(pos, 20, MAGMA, 3.5)
	end)
	pillar(token, pos, 60, 14, MAGMA_Y, 0.6)
	debris(token, pos, 22, 60, 2, true)
	VFXKit.emit("Embers", pos, 60, MAGMA)
	VFXKit.emit("Smoke", pos, 20, Color3.fromRGB(80, 60, 52))
	local B = c.data.sword
	if B then
		B.place(CF(pos + V3(0, -6, 0)) * CFrame.Angles(math.pi, 0, 0) * CF(0, -48, 0) * CFrame.Angles(0, 0, rad(6)), 1)
		task.delay(1.0, function()
			if c.data.swordFire then
				c.data.swordFire.Enabled = false
			end
			for _, p in ipairs(B.parts) do
				tw(p, 0.6, { Transparency = 1 })
			end
			debris(token, pos + V3(0, 10, 0), 10, 20, 2.2, true)
		end)
	end
	shake(pos, 2.4)
	sfx(BOOM, pos, 1, 0.55)
	sfx(SFX.WoodLand, pos, 0.9, 0.5)
	if near(pos, 120) then
		VFXKit.screenFlash(MAGMA_Y, 0.35, 0.3)
	end
end

-- ========== 7) INFERNO — Espinhos Sombrios da Cauda ==========
local function tailPoint(char, k)
	local names = { "Tail5", "Tail4", "Tail3" }
	local b = boneCF(char, names[((k - 1) % 3) + 1]) or boneCF(char, "Tail3") or boneCF(char, "Tail2")
	local root = rootOf(char)
	if not root then
		return Vector3.zero
	end
	local p = if b then b.Position else (root.CFrame * CF(0, 0, 3.5)).Position
	-- nunca dentro do corpo: empurra a origem para fora, atras do tronco
	local back = -root.CFrame.LookVector
	local rel = p - root.Position
	if rel:Dot(back) < 2.5 then
		p += back * (2.5 - rel:Dot(back))
	end
	return p + V3(0, 0.6, 0)
end
FX["ShadowTailSpikes:whip"] = function(d, token)
	local char = d.char
	every(token, 0.45, function(a)
		local p = tailPoint(char, 1)
		if rand() < 0.6 then
			VFXKit.emit("Smoke", p, 1, Color3.fromRGB(20, 6, 20))
		end
	end)
	sfx(SWING, (rootOf(char) or { Position = Vector3.zero }).Position, 0.6, 0.6)
end
FX["ShadowTailSpikes:spikes"] = function(d, token)
	local char = d.char
	local travel = tonumber(d.travel) or 0.35
	for i, g in ipairs(d.goals or {}) do
		local origin = tailPoint(char, i)
		local spike = own(token, part({ Size = V3(0.6, 0.6, 5.5), Color = Color3.fromRGB(8, 2, 10), Material = Enum.Material.SmoothPlastic }))
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.FileMesh
		sm.MeshId = "rbxasset://fonts/sword.mesh"
		sm.Scale = V3(0.5, 0.5, 1.6)
		sm.Parent = spike
		local edge = own(token, part({ Size = V3(0.18, 0.18, 4.8), Color = BLOOD, Transparency = 0.2 }))
		addTrail(token, spike, Color3.fromRGB(30, 0, 20), BLOOD, 0.25, 0.4)
		local smoke = emitter(spike, { Texture = TEX.Smoke, Color = cs(Color3.fromRGB(14, 4, 16)), LightEmission = 0, Size = ns(0.8, 2.2), Transparency = ns(0.3, 1),
			Lifetime = NumberRange.new(0.3, 0.5), Rate = 40, Speed = NumberRange.new(0, 1) })
		local side = V3(rand() * 2 - 1, rand() * 1.4, rand() * 2 - 1) * 3
		local dly = (i - 1) * 0.03
		task.delay(dly, function()
			local prev = origin
			every(token, travel, function(a)
				local p = origin:Lerp(g, a) + side * sin(a * math.pi) * (1 - a)
				local dv = p - prev
				prev = p
				if dv.Magnitude > 1e-3 then
					spike.CFrame = CFrame.lookAt(p, p + dv)
					edge.CFrame = spike.CFrame
				end
			end, function()
				smoke.Enabled = false
				VFXKit.impact(g, BLOOD, 0.9)
				VFXKit.emit("Smoke", g, 4, Color3.fromRGB(20, 4, 18))
				task.delay(0.5, function()
					tw(spike, 0.25, { Transparency = 1 })
					tw(edge, 0.25, { Transparency = 1 })
					kill(spike, 0.3)
					kill(edge, 0.3)
				end)
			end)
		end)
	end
	sfx(WHOOSH, tailPoint(char, 1), 0.7, 1.2)
end

-- ========== 8) INFERNO — Fortalecimento Demoniaco (machado 3x) ==========
FX["DemonWeaponEmpower:empower"] = function(d, token)
	local char = d.char
	local dur = tonumber(d.dur) or 10
	local root = rootOf(char)
	if not root then
		return
	end
	VFXKit.shockRing(root.Position - V3(0, 2.6, 0), 18, Color3.fromRGB(30, 4, 14), 0.55)
	VFXKit.shockRing(root.Position, 14, BLOOD, 0.45, CFrame.Angles(math.pi / 2, 0, 0))
	VFXKit.emit("Smoke", root.Position, 16, Color3.fromRGB(14, 2, 10))
	shake(root.Position, 0.9)
	sfx(BOOM, root.Position, 0.7, 0.45)
	-- aura negra, fumaca e distorcao presas a arma real (que o cliente amplia 3x pelo atributo WeaponScale)
	local host = own(token, part({ Transparency = 1, Size = V3(1, 1, 1), CFrame = root.CFrame }))
	local smoke = emitter(host, { Texture = TEX.Smoke, Color = cs(Color3.fromRGB(10, 2, 8), Color3.fromRGB(40, 4, 16)), LightEmission = 0, Size = ns(1.5, 3.5),
		Transparency = ns(0.35, 1), Lifetime = NumberRange.new(0.5, 0.9), Rate = 40, Speed = NumberRange.new(0.5, 2), Acceleration = V3(0, 3, 0),
		Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, RotSpeed = NumberRange.new(-60, 60), Rotation = NumberRange.new(0, 360) })
	local flames = emitter(host, { Texture = TEX.AuraFlame, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.Loop,
		FlipbookFramerate = NumberRange.new(22, 30), Color = cs(BLOOD, Color3.fromRGB(40, 0, 20)), Size = ns(1.2, 1.8, 0), Transparency = ns(0.3, 0.6, 1),
		Lifetime = NumberRange.new(0.25, 0.4), Rate = 30, Speed = NumberRange.new(1, 3), Acceleration = V3(0, 6, 0), Shape = Enum.ParticleEmitterShape.Box,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, Brightness = 2 })
	local haze = own(token, part({ Material = Enum.Material.ForceField, Color = BLOOD, Transparency = 0.2, Size = V3(1, 1, 1) }))
	local bodyHost = own(token, part({ Transparency = 1, Size = V3(4, 7, 4), CFrame = root.CFrame }))
	local bodySmoke = emitter(bodyHost, { Texture = TEX.Smoke, Color = cs(Color3.fromRGB(8, 2, 8)), LightEmission = 0, Size = ns(2, 4), Transparency = ns(0.55, 1),
		Lifetime = NumberRange.new(0.6, 1.0), Rate = 14, Speed = NumberRange.new(0.5, 1.5), Acceleration = V3(0, 4, 0), Shape = Enum.ParticleEmitterShape.Box,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume })
	local hl
	local r = rig(char)
	every(token, dur, function(a, _, t)
		if t > 1 and char:GetAttribute("WeaponScale") == nil then
			cleanup(token, true)
			return
		end
		local w = weaponOf(char, 1)
		local rp = rootOf(char)
		if w then
			host.CFrame = w.CFrame
			host.Size = w.Size
			haze.CFrame = w.CFrame * CFrame.Angles(0, t * 0.6, 0)
			haze.Size = w.Size * V3(1.25, 1.06, 2.2)
			haze.Transparency = 0.25 + 0.15 * sin(t * 9)
			if not hl then
				hl = own(token, Instance.new("Highlight"))
				hl.FillColor = Color3.fromRGB(20, 0, 10)
				hl.OutlineColor = BLOOD
				hl.FillTransparency = 0.55
				hl.OutlineTransparency = 0.1
				hl.DepthMode = Enum.HighlightDepthMode.Occluded
				hl.Adornee = w
				hl.Parent = folder
			end
		end
		if rp then
			bodyHost.CFrame = rp.CFrame
		end
		if a > 0.92 then
			smoke.Rate = 40 * (1 - (a - 0.92) / 0.08)
			flames.Rate = smoke.Rate * 0.75
		end
	end, function()
		smoke.Enabled = false
		flames.Enabled = false
		bodySmoke.Enabled = false
		tw(haze, 0.3, { Transparency = 1 })
		if hl then
			hl:Destroy()
		end
		task.delay(0.8, function()
			cleanup(token)
		end)
	end)
	-- o efeito dura alem do lock da habilidade: nao some no ':end'
	castOf(token).keep = true
end

-- ========== 9) INFERNO — Abismo Dimensional ==========
local function cosmicPortal(token, cf, w, h)
	local m = { parts = {} }
	local back = own(token, part({ Size = V3(w, h, 0.2), Color = Color3.fromRGB(6, 2, 18), Material = Enum.Material.Neon, CFrame = cf }))
	local sm = Instance.new("SpecialMesh")
	sm.MeshType = Enum.MeshType.Sphere
	sm.Parent = back
	back.Color = Color3.fromRGB(10, 6, 34)
	local rim = own(token, part({ Size = V3(w * 1.08, h * 1.04, 0.15), Color = VOID, Transparency = 0.1, CFrame = cf * CF(0, 0, 0.12) }))
	local sm2 = Instance.new("SpecialMesh")
	sm2.MeshType = Enum.MeshType.Sphere
	sm2.Parent = rim
	-- interior: estrelas, galaxias e nebulosa (billboards dentro do plano do portal)
	local stars = {}
	for i = 1, 16 do
		local p, bb, img = VFXKit.billboard("Star", cf.Position, 0.6 + rand() * 0.8, if i % 5 == 0 then TEX.Flare else TEX.Glow,
			if i % 3 == 0 then Color3.fromRGB(180, 200, 255) else Color3.new(1, 1, 1), 4)
		own(token, p)
		stars[i] = { p = p, bb = bb, img = img, u = rand() * 2 - 1, v = rand() * 2 - 1 }
	end
	local nebs = {}
	for i = 1, 4 do
		local p, bb, img = VFXKit.billboard("Nebula", cf.Position, 6 + rand() * 4, TEX.Smoke,
			({ Color3.fromRGB(120, 60, 255), Color3.fromRGB(255, 80, 200), Color3.fromRGB(60, 140, 255), Color3.fromRGB(200, 120, 255) })[i], 2.5)
		own(token, p)
		nebs[i] = { p = p, bb = bb, img = img, u = rand() * 1.2 - 0.6, v = rand() * 1.2 - 0.6, rot = rand() * 40 - 20 }
	end
	local l = light(back, VOID, 30, 3)
	function m.set(cf2, kw, kh, t)
		local ww, hh = math.max(0.05, w * kw), math.max(0.05, h * kh)
		back.Size = V3(ww, hh, 0.2)
		back.CFrame = cf2
		rim.Size = V3(ww * 1.08 + 0.3, hh * 1.04 + 0.3, 0.15)
		rim.CFrame = cf2 * CF(0, 0, 0.12)
		local vis = kw > 0.1
		for _, S in ipairs(stars) do
			S.p.CFrame = cf2 * CF(S.u * ww * 0.38, S.v * hh * 0.4, -0.2)
			S.img.ImageTransparency = if vis then 0.1 + 0.4 * (0.5 + 0.5 * sin(t * 4 + S.u * 9)) else 1
		end
		for _, N in ipairs(nebs) do
			N.p.CFrame = cf2 * CF(N.u * ww * 0.3, N.v * hh * 0.3, -0.3)
			N.img.Rotation = t * N.rot
			N.img.ImageTransparency = if vis then 0.45 else 1
			N.bb.Size = UDim2.fromScale(ww * 0.55, ww * 0.55)
		end
		l.Brightness = 3 * kw
	end
	m.back, m.rim = back, rim
	return m
end
local function demonHand(token, scale)
	local m = {}
	local palm = own(token, part({ Size = V3(2.2, 2.6, 0.8) * scale, Color = Color3.fromRGB(10, 4, 14), Material = Enum.Material.SmoothPlastic }))
	local fingers = {}
	for i = 1, 4 do
		fingers[i] = own(token, part({ Size = V3(0.42, 2.4, 0.42) * scale, Color = Color3.fromRGB(14, 4, 20), Material = Enum.Material.SmoothPlastic }))
	end
	local thumb = own(token, part({ Size = V3(0.45, 1.6, 0.45) * scale, Color = Color3.fromRGB(14, 4, 20), Material = Enum.Material.SmoothPlastic }))
	local glow = own(token, part({ Size = V3(2.3, 2.7, 0.3) * scale, Color = VOID, Transparency = 0.5 }))
	function m.set(cf, curl)
		curl = curl or 0
		palm.CFrame = cf
		glow.CFrame = cf * CF(0, 0, 0.3 * scale)
		for i, f in ipairs(fingers) do
			local x = (i - 2.5) * 0.55 * scale
			f.CFrame = cf * CF(x, 1.3 * scale, 0) * CFrame.Angles(-curl * 1.4, 0, 0) * CF(0, 1.1 * scale, 0)
		end
		thumb.CFrame = cf * CF(1.25 * scale, 0.2, 0) * CFrame.Angles(0, 0, rad(-50)) * CFrame.Angles(-curl, 0, 0) * CF(0, 0.7 * scale, 0)
	end
	function m.setT(t)
		palm.Transparency = t
		thumb.Transparency = t
		glow.Transparency = 0.5 + 0.5 * t
		for _, f in ipairs(fingers) do
			f.Transparency = t
		end
	end
	return m
end
FX["DimensionalAbyss:slash"] = function(d, token)
	local root = rootOf(d.char)
	if not root then
		return
	end
	local look = root.CFrame.LookVector
	local p = root.Position + look * 4
	VFXKit.crescent(CFrame.lookAt(p, p + look) * CFrame.Angles(0, 0, rad(90)), 7, VOID, { duration = 0.35, line = true })
	VFXKit.crescent(CFrame.lookAt(p, p + look) * CFrame.Angles(0, 0, rad(90)), 6, Color3.fromRGB(30, 10, 60), { duration = 0.3, sweep = -1 })
	sfx(SWING, p, 0.8, 0.7)
end
FX["DimensionalAbyss:rift"] = function(d, token)
	local pos, dir = d.pos, d.dir or V3(0, 0, -1)
	if typeof(pos) ~= "Vector3" then
		return
	end
	local cf = CFrame.lookAt(pos, pos - dir)
	local P = cosmicPortal(token, cf, 11, 15)
	local c = castOf(token)
	c.data.portal = P
	c.data.portalCF = cf
	c.data.kw, c.data.kh = 0.02, 0.05
	every(token, 0.25, function(a, _, t)
		c.data.kh = 0.05 + 0.95 * a
		P.set(cf, c.data.kw, c.data.kh, t)
	end)
	VFXKit.streakLine(pos, V3(0, 1, 0), 16, VOID, 0.3)
	VFXKit.impact(pos, VOID, 1.2)
	sfx(LUNGE, pos, 0.7, 0.55)
end
FX["DimensionalAbyss:open"] = function(d, token)
	local c = castOf(token)
	local P, cf = c.data.portal, c.data.portalCF
	if not P then
		return
	end
	local L = demonHand(token, 1.6)
	local R = demonHand(token, 1.6)
	c.data.hands = { L, R }
	every(token, 0.75, function(a, _, t)
		local e = 1 - (1 - a) ^ 3
		c.data.kw = 0.02 + 0.98 * e
		P.set(cf, c.data.kw, 1, t)
		local hw = 11 * c.data.kw * 0.5
		L.set(cf * CF(-hw - 0.4, 0, 0.4) * CFrame.Angles(0, 0, rad(90)), 0.8)
		R.set(cf * CF(hw + 0.4, 0, 0.4) * CFrame.Angles(0, 0, rad(-90)), 0.8)
	end)
	-- portal vivo ate fechar
	every(token, 1.6, function(_, _, t)
		if c.data.closing then
			return
		end
		P.set(cf, c.data.kw, 1, t + 1)
	end)
	shake(cf.Position, 0.6)
	sfx(BOOM, cf.Position, 0.6, 0.4)
end
FX["DimensionalAbyss:grab"] = function(d, token)
	local c = castOf(token)
	local cf = c.data.portalCF
	local from = d.from
	if not cf or typeof(from) ~= "Vector3" then
		return
	end
	local H = demonHand(token, 2.2)
	local tModel = d.target
	every(token, 0.95, function(a)
		local tr = typeof(tModel) == "Instance" and tModel:FindFirstChild("HumanoidRootPart")
		local tp = if tr then tr.Position else from
		local p
		local curl
		if a < 0.35 then
			local e = a / 0.35
			p = cf.Position:Lerp(tp, 1 - (1 - e) ^ 2)
			curl = 0.2
		else
			p = tp
			curl = 1
		end
		H.set(CFrame.lookAt(p, cf.Position) * CFrame.Angles(math.pi / 2, 0, 0), curl)
	end, function()
		H.setT(1)
	end)
	sfx(WHOOSH, cf.Position, 0.6, 0.5)
end
FX["DimensionalAbyss:close"] = function(d, token)
	local c = castOf(token)
	local P, cf = c.data.portal, c.data.portalCF
	if not P then
		return
	end
	c.data.closing = true
	local hands = c.data.hands or {}
	every(token, 0.35, function(a, _, t)
		local k = (1 - a) ^ 2
		P.set(cf, c.data.kw * k, 1 - a * 0.4, t)
		for _, H in ipairs(hands) do
			H.setT(a)
		end
	end, function()
		P.back.Transparency = 1
		P.rim.Transparency = 1
		VFXKit.impact(cf.Position, VOID, 1.6)
	end)
	sfx(LUNGE, cf.Position, 0.6, 0.45)
end
FX["DimensionalAbyss:reopen"] = function(d, token)
	local pos = d.pos
	if typeof(pos) ~= "Vector3" then
		return
	end
	local cf = CF(pos) * CFrame.Angles(math.pi / 2, 0, 0)
	local P = cosmicPortal(token, cf, 12, 12)
	local c = castOf(token)
	c.data.portal2 = P
	every(token, 0.4, function(a, _, t)
		P.set(cf, a, a, t)
	end)
	every(token, 1.6, function(_, _, t)
		if not c.data.closing2 then
			P.set(cf, 1, 1, t + 0.4)
		end
	end)
	VFXKit.impact(pos, VOID, 1.4)
	sfx(BOOM, pos, 0.5, 0.5)
end
FX["DimensionalAbyss:fall"] = function(d, token)
	local tModel = d.target
	local tr = typeof(tModel) == "Instance" and tModel:FindFirstChild("HumanoidRootPart")
	if tr then
		local host = own(token, part({ Transparency = 1, Size = V3(3, 3, 3), CFrame = tr.CFrame }))
		local pe = emitter(host, { Texture = TEX.Smoke, Color = cs(Color3.fromRGB(20, 6, 40), VOID), LightEmission = 0.3, Size = ns(2, 4), Transparency = ns(0.3, 1),
			Lifetime = NumberRange.new(0.3, 0.5), Rate = 60, Speed = NumberRange.new(0, 2) })
		every(token, tonumber(d.dur) or 0.42, function()
			if tr.Parent then
				host.CFrame = tr.CFrame
			end
		end, function()
			pe.Enabled = false
		end)
	end
end
FX["DimensionalAbyss:impact"] = function(d, token)
	local pos = d.pos
	if typeof(pos) ~= "Vector3" then
		return
	end
	local c = castOf(token)
	blast(token, pos + V3(0, 1, 0), 13, VOID, Color3.fromRGB(70, 30, 140), {})
	for i = 1, 3 do
		task.delay(i * 0.07, function()
			VFXKit.shockRing(pos + V3(0, 0.5 + i, 0), 10 + i * 6, if i % 2 == 0 then VOID else Color3.fromRGB(255, 255, 255), 0.45)
		end)
	end
	for _ = 1, 12 do
		local p, _, img = VFXKit.billboard("StarShard", pos, 1 + rand(), TEX.Flare, Color3.new(1, 1, 1), 4)
		own(token, p)
		local v = V3(rand() * 2 - 1, rand() * 1.4, rand() * 2 - 1) * 26
		every(token, 0.7, function(a, _, t)
			p.CFrame = CF(pos + v * t + V3(0, -20 * t * t, 0))
			img.ImageTransparency = a
		end, function()
			p:Destroy()
		end)
	end
	VFXKit.emit("Smoke", pos, 14, Color3.fromRGB(16, 4, 26))
	local P2 = c.data.portal2
	if P2 then
		c.data.closing2 = true
		local cf = P2.back.CFrame
		every(token, 0.3, function(a, _, t)
			P2.set(cf, 1 - a, 1 - a, t)
		end)
	end
	shake(pos, 1.6)
	sfx(BOOM, pos, 1, 0.6)
	if isMe(d) then
		VFXKit.screenFlash(VOID, 0.3, 0.25)
	end
end

-- ========== 10) INFERNO — Cem Cortes Fantasmas ==========
FX["PhantomHundredCuts:stance"] = function(d, token)
	local root = rootOf(d.char)
	if not root then
		return
	end
	local p, labels = VFXKit.plane("IaidoSigil", CF(root.Position - V3(0, 3, 0)), Vector2.new(14, 14), TEX.Ring, VOID, 2.5)
	own(token, p)
	every(token, 0.8, function(a, _, t)
		p.CFrame = CF(root.Position - V3(0, 3, 0)) * CFrame.Angles(0, -t * 3, 0)
		for _, img in ipairs(labels) do
			img.ImageTransparency = 0.7 - 0.5 * a
		end
		if rand() < 0.5 then
			VFXKit.emit("Smoke", root.Position + V3(rand() * 6 - 3, -2, rand() * 6 - 3), 1, Color3.fromRGB(20, 6, 30))
		end
	end)
	if isMe(d) then
		VFXKit.screenFlash(Color3.fromRGB(20, 0, 40), 0.25, 0.6)
		fovKick(-8, 0.6, 0.1, 0.2)
	end
	sfx(SWING, root.Position, 0.4, 0.5)
end
FX["PhantomHundredCuts:vanish"] = function(d, token)
	local pos = d.pos
	if typeof(pos) ~= "Vector3" then
		return
	end
	VFXKit.emit("Smoke", pos, 20, Color3.fromRGB(10, 2, 16))
	VFXKit.impact(pos, VOID, 1)
	VFXKit.streakLine(pos, V3(1, 0, 0), 18, VOID, 0.2)
	sfx(WHOOSH, pos, 0.8, 1.4)
end
FX["PhantomHundredCuts:appear"] = function(d, token)
	local pos = d.pos
	if typeof(pos) ~= "Vector3" then
		return
	end
	VFXKit.impact(pos, VOID, 1.3)
	VFXKit.emit("Smoke", pos, 12, Color3.fromRGB(10, 2, 16))
	VFXKit.shockRing(pos - V3(0, 2.5, 0), 9, VOID, 0.35)
	if isMe(d) then
		fovKick(12, 0.08, 0.1, 0.4)
	end
end
FX["PhantomHundredCuts:cuts"] = function(d, token)
	local pos, dur = d.pos, tonumber(d.dur) or 2
	if typeof(pos) ~= "Vector3" then
		return
	end
	local rng = Random.new(tonumber(d.seed) or 1)
	local acc, sAcc, fAcc = 0, 0, 0
	local me = isMe(d)
	every(token, dur, function(a, dt)
		acc += dt
		sAcc += dt
		fAcc += dt
		local tModel = d.target
		local tr = typeof(tModel) == "Instance" and tModel:FindFirstChild("HumanoidRootPart")
		local c = if tr then tr.Position else pos
		while acc > 0.03 do
			acc -= 0.03
			local dir = V3(rng:NextNumber(-1, 1), rng:NextNumber(-0.8, 0.8), rng:NextNumber(-1, 1))
			if dir.Magnitude > 0.05 then
				local off = V3(rng:NextNumber(-3, 3), rng:NextNumber(-2, 4), rng:NextNumber(-3, 3))
				VFXKit.streakLine(c + off, dir.Unit, rng:NextNumber(10, 20), if rng:NextNumber() < 0.5 then Color3.fromRGB(8, 0, 12) else VOID, 0.14)
			end
		end
		if fAcc > 0.1 then
			fAcc = 0
			VFXKit.impact(c + V3(rng:NextNumber(-2, 2), rng:NextNumber(0, 3), rng:NextNumber(-2, 2)), if rng:NextNumber() < 0.5 then VOID else Color3.new(1, 1, 1), 0.6)
			if me and rng:NextNumber() < 0.35 then
				VFXKit.screenFlash(Color3.new(1, 1, 1), 0.08, 0.06)
			end
		end
		if sAcc > 0.1 then
			sAcc = 0
			sfx(SWING, c, 0.35, 1.2 + rng:NextNumber() * 0.5)
		end
		if me then
			VFXKit.shake(0.25)
		end
	end)
end
FX["PhantomHundredCuts:final"] = function(d, token)
	local pos = d.pos
	if typeof(pos) ~= "Vector3" then
		return
	end
	local tr = typeof(d.target) == "Instance" and d.target:FindFirstChild("HumanoidRootPart")
	local c = if tr then tr.Position else pos
	VFXKit.streakLine(c, V3(1, 0.6, 0).Unit, 34, Color3.new(1, 1, 1), 0.35)
	VFXKit.streakLine(c, V3(-1, 0.6, 0).Unit, 34, VOID, 0.35)
	blast(token, c, 10, VOID, Color3.fromRGB(10, 0, 18), { crack = false })
	VFXKit.emit("Smoke", c, 16, Color3.fromRGB(10, 2, 16))
	shake(c, 1.4)
	sfx(BOOM, c, 0.9, 0.7)
	sfx(LUNGE, c, 0.7, 0.8)
	if isMe(d) then
		VFXKit.screenFlash(Color3.new(1, 1, 1), 0.35, 0.25)
	end
end

-- ========== 11) CEU — Lanca Celestial ==========
FX["CelestialSpear:leap"] = function(d, token)
	local root = rootOf(d.char)
	if not root then
		return
	end
	VFXKit.shockRing(root.Position - V3(0, 2.6, 0), 12, HOLY, 0.4)
	VFXKit.emit("Petals", root.Position, 12, HOLY) -- penas de luz
	sfx(WHOOSH, root.Position, 0.7, 0.9)
end
FX["CelestialSpear:grow"] = function(d, token)
	local char = d.char
	local scale = tonumber(d.scale) or 3
	local dur = tonumber(d.dur) or 0.95
	local w = weaponOf(char, 1)
	if not w then
		return
	end
	local copy = own(token, w:Clone())
	for _, ch in ipairs(copy:GetChildren()) do
		if ch:IsA("Trail") or ch:IsA("ParticleEmitter") or ch:IsA("Light") then
			ch:Destroy()
		end
	end
	copy.Anchored = true
	copy.CanCollide = false
	copy.CanQuery = false
	copy.CanTouch = false
	copy.Parent = folder
	local size0 = w.Size
	local hl = own(token, Instance.new("Highlight"))
	hl.FillColor = HOLY
	hl.OutlineColor = GOLD
	hl.FillTransparency = 0.35
	hl.OutlineTransparency = 0
	hl.Adornee = copy
	hl.Parent = folder
	local l = light(copy, HOLY, 30, 5)
	local motes = emitter(copy, { Texture = TEX.Glow, Color = cs(HOLY, SKYB), Size = ns(0.9, 0), Lifetime = NumberRange.new(0.4, 0.7), Rate = 40,
		Speed = NumberRange.new(1, 3), Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, Brightness = 4 })
	w.LocalTransparencyModifier = 1
	local c = castOf(token)
	c.data.spear = copy
	c.data.spearW = w
	c.data.spearSize0 = size0
	c.onEnd = function()
		if w.Parent then
			w.LocalTransparencyModifier = 0
		end
	end
	every(token, dur + 0.05, function(a)
		if c.data.thrown then
			return
		end
		local k = 1 + (scale - 1) * (1 - (1 - a) ^ 2)
		copy.Size = size0 * k
		local grip = w.CFrame * CF(0, -size0.Y * 0.38, 0)
		copy.CFrame = grip * CF(0, size0.Y * 0.38 * k, 0)
	end)
	sfx(WHOOSH, w.Position, 0.5, 1.6)
	VFXKit.impact(w.Position, HOLY, 1.2)
end
FX["CelestialSpear:throw"] = function(d, token)
	local c = castOf(token)
	local copy = c.data.spear
	local from, goal, travel = d.from, d.goal, tonumber(d.travel) or 0.3
	if not copy or typeof(goal) ~= "Vector3" then
		return
	end
	c.data.thrown = true
	local start = copy.Position
	addTrail(token, copy, HOLY, SKYB, 0.35, 1.4)
	local dirv = goal - start
	sfx(LUNGE, start, 0.8, 1.2)
	if isMe(d) then
		fovKick(8, 0.08, travel, 0.3)
	end
	every(token, travel, function(a)
		local p = start:Lerp(goal, a)
		copy.CFrame = CFrame.lookAt(p, p + dirv) * CFrame.Angles(-math.pi / 2, 0, 0)
	end, function()
		copy.Transparency = 1
	end)
	-- a lanca real volta a mao com um brilho
	task.delay(0.25, function()
		local w = c.data.spearW
		if w and w.Parent then
			w.LocalTransparencyModifier = 0
			VFXKit.impact(w.Position, HOLY, 0.8)
		end
	end)
end
FX["CelestialSpear:impact"] = function(d, token)
	local pos = d.pos
	if typeof(pos) ~= "Vector3" then
		return
	end
	local r = tonumber(d.r) or 35
	blast(token, pos, r * 0.55, HOLY, GOLD, { crackDur = 2.6 })
	dome(token, pos, r, SKYB, 0.7)
	task.delay(0.1, function()
		VFXKit.shockRing(pos - V3(0, 1, 0), r * 1.2, GOLD, 0.6)
	end)
	pillar(token, pos, 50, 9, HOLY, 0.55)
	VFXKit.emit("Petals", pos, 30, HOLY)
	VFXKit.emit("Sparks", pos, 30, GOLD)
	shake(pos, 1.8)
	sfx(BOOM, pos, 1, 1.1)
	if near(pos, 140) then
		VFXKit.screenFlash(HOLY, 0.35, 0.3)
	end
end

-- ========== 12) CEU — Libertacao Divina ==========
FX["DivineRelease:raise"] = function(d, token)
	local char = d.char
	local dur = tonumber(d.dur) or 3.2
	local r = rig(char)
	local hl
	if r and r.visual then
		hl = own(token, Instance.new("Highlight"))
		hl.FillColor = HOLY
		hl.OutlineColor = GOLD
		hl.FillTransparency = 1
		hl.OutlineTransparency = 1
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Parent = r.visual
	end
	local root = rootOf(char)
	local host = own(token, part({ Transparency = 1, Size = V3(5, 8, 5), CFrame = root and root.CFrame or CF() }))
	local motes = emitter(host, { Texture = TEX.Glow, Color = cs(HOLY, GOLD), Size = ns(0.8, 0), Lifetime = NumberRange.new(0.8, 1.3), Rate = 35,
		Speed = NumberRange.new(2, 5), Acceleration = V3(0, 14, 0), Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, Brightness = 4 })
	local l = light(host, HOLY, 40, 0)
	local c = castOf(token)
	c.data.glow = { hl = hl, motes = motes, light = l, host = host }
	every(token, dur + 0.8, function(a, _, t)
		local rp = rootOf(char)
		if rp then
			host.CFrame = rp.CFrame
		end
		local g = clamp(t / 0.6, 0, 1)
		if c.data.fading then
			g = math.max(0, 1 - (t - c.data.fadeT) / 0.6)
		end
		if hl then
			hl.FillTransparency = 1 - 0.55 * g
			hl.OutlineTransparency = 1 - 0.9 * g
		end
		l.Brightness = 5 * g
		motes.Rate = 35 * g
	end)
	sfx(WHOOSH, root and root.Position or Vector3.zero, 0.5, 1.4)
end
FX["DivineRelease:pillar"] = function(d, token)
	local char = d.char
	local h = tonumber(d.h) or 107
	local _, tip = bladeEnds(char)
	local base = tip
	local col = own(token, part({ Shape = Enum.PartType.Cylinder, Color = HOLY, Transparency = 0.25, Size = V3(1, 4, 4) }))
	local col2 = own(token, part({ Shape = Enum.PartType.Cylinder, Color = GOLD, Transparency = 0.6, Size = V3(1, 8, 8) }))
	local c = castOf(token)
	c.data.pillar = { col, col2 }
	every(token, 1.2, function(a, _, t)
		local _, tp = bladeEnds(char)
		base = tp
		local hh = h * (1 - (1 - clamp(a / 0.6, 0, 1)) ^ 3)
		col.Size = V3(hh, 3.6 + sin(t * 20) * 0.3, 3.6 + sin(t * 20) * 0.3)
		col.CFrame = CF(base + V3(0, hh * 0.5, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		col2.Size = V3(hh, 8, 8)
		col2.CFrame = col.CFrame
		if rand() < 0.4 then
			VFXKit.shockRing(base + V3(0, rand() * hh, 0), 6, GOLD, 0.35)
		end
	end)
	local rp = rootOf(char)
	if rp then
		VFXKit.shockRing(rp.Position - V3(0, 2.6, 0), 18, GOLD, 0.6)
	end
	sfx(BOOM, base, 0.5, 1.5)
	if isMe(d) then
		fovKick(10, 0.6, 0.6, 0.6)
	end
end
FX["DivineRelease:beam"] = function(d, token)
	local c = castOf(token)
	local goal, h = d.goal, tonumber(d.h) or 107
	local travel = tonumber(d.travel) or 0.25
	if typeof(goal) ~= "Vector3" then
		return
	end
	local _, tip = bladeEnds(d.char)
	local top = tip + V3(0, h, 0)
	local head = own(token, part({ Shape = Enum.PartType.Ball, Size = V3(6, 6, 6), Color = HOLY }))
	light(head, HOLY, 40, 6)
	local beam = own(token, part({ Color = HOLY, Transparency = 0.15, Size = V3(3, 3, 1) }))
	every(token, travel, function(a)
		local p = top:Lerp(goal, a * a)
		head.CFrame = CF(p)
		local len = (p - top).Magnitude
		beam.Size = V3(3.2, 3.2, math.max(0.5, len))
		beam.CFrame = CFrame.lookAt((top + p) / 2, p)
	end, function()
		head:Destroy()
		tw(beam, 0.4, { Transparency = 1, Size = V3(0.4, 0.4, beam.Size.Z) })
		kill(beam, 0.45)
	end)
	for _, p in ipairs(c.data.pillar or {}) do
		tw(p, 0.5, { Transparency = 1 })
	end
	sfx(LUNGE, goal, 0.8, 1.4)
end
FX["DivineRelease:impact"] = function(d, token)
	local pos = d.pos
	if typeof(pos) ~= "Vector3" then
		return
	end
	local r = tonumber(d.r) or 16
	blast(token, pos, r, HOLY, GOLD, { crackDur = 2.6 })
	pillar(token, pos, 70, 12, HOLY, 0.6)
	for i = 1, 3 do
		task.delay(i * 0.08, function()
			VFXKit.shockRing(pos + V3(0, i * 2, 0), r * (0.8 + i * 0.4), if i == 2 then SKYB else GOLD, 0.5)
		end)
	end
	VFXKit.emit("Petals", pos, 30, HOLY)
	shake(pos, 1.7)
	sfx(BOOM, pos, 1, 1.2)
	if near(pos, 140) then
		VFXKit.screenFlash(HOLY, 0.3, 0.3)
	end
end
FX["DivineRelease:fade"] = function(d, token)
	local c = castOf(token)
	c.data.fading = true
	c.data.fadeT = os.clock() - c.t0
end

-- ========== 13) FINAL — ULTIMATE Buraco Branco Lunar ==========
-- Lua cinematografica temporaria (so desta conjuracao): casca de blocos de rocha + nucleo luminoso.
local function buildMoon(token, center)
	local m = { chunks = {}, center = center }
	local R = 80
	m.core = own(token, part({ Shape = Enum.PartType.Ball, Size = V3(R * 1.7, R * 1.7, R * 1.7), CFrame = CF(center), Color = Color3.fromRGB(210, 226, 255), Material = Enum.Material.Neon, Transparency = 0.1 }))
	local gold = 2.39996
	local n = 46
	for i = 1, n do
		local y = 1 - (i - 0.5) / n * 2
		local rr = math.sqrt(1 - y * y)
		local th = gold * i
		local dir = V3(cos(th) * rr, y, sin(th) * rr)
		local s = 38 + rand() * 10
		local ch = own(token, part({ Shape = Enum.PartType.Ball, Size = V3(s, s, s), CFrame = CF(center + dir * (R - s * 0.32)),
			Color = Color3.fromRGB(196, 196, 204):Lerp(Color3.fromRGB(150, 150, 162), rand()), Material = Enum.Material.Slate }))
		m.chunks[i] = { p = ch, dir = dir, s = s }
	end
	local glowP, _, glowImg = VFXKit.billboard("MoonHalo", center, R * 4.6, TEX.Glow, Color3.fromRGB(210, 226, 255), 1.5)
	own(token, glowP)
	glowImg.ImageTransparency = 0.45
	m.halo = glowImg
	m.R = R
	return m
end
local savedCam = nil
local camFn = nil
local camConn = nil
local function camTake(fn)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	if not savedCam then
		savedCam = { type = cam.CameraType, subject = cam.CameraSubject, fov = cam.FieldOfView }
	end
	cam.CameraType = Enum.CameraType.Scriptable
	camFn = fn
	if not camConn then
		camConn = RunService.RenderStepped:Connect(function(dt)
			if camFn then
				local ok, cf = pcall(camFn, dt)
				if ok and typeof(cf) == "CFrame" then
					local cur = cam.CFrame
					cam.CFrame = cur:Lerp(cf, clamp(dt * 7, 0, 1))
				end
			end
		end)
	end
end
local function camRestore()
	camFn = nil
	if camConn then
		camConn:Disconnect()
		camConn = nil
	end
	local cam = Workspace.CurrentCamera
	if cam and savedCam then
		-- volta para tras do personagem antes de devolver o controle (a camera padrao herda a orientacao atual)
		local rp = rootOf(lp.Character)
		if rp then
			local look = rp.CFrame.LookVector
			cam.CFrame = CFrame.lookAt(rp.Position - look * 16 + V3(0, 6, 0), rp.Position + V3(0, 1.5, 0))
		end
		cam.CameraType = savedCam.type == Enum.CameraType.Scriptable and Enum.CameraType.Custom or savedCam.type
		local hum = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
		cam.CameraSubject = hum or savedCam.subject
		cam.FieldOfView = savedCam.fov
	end
	savedCam = nil
end
local ultCC = nil
local function ultTint(on)
	if on then
		if not ultCC then
			ultCC = Instance.new("ColorCorrectionEffect")
			ultCC.Name = "UltimateTint"
			ultCC.Parent = Lighting
		end
		tw(ultCC, 0.8, { Brightness = -0.12, Contrast = 0.15, Saturation = -0.3, TintColor = Color3.fromRGB(200, 196, 255) })
	elseif ultCC then
		local cc = ultCC
		ultCC = nil
		tw(cc, 0.6, { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) })
		kill(cc, 0.7)
	end
end
FX["WhiteHoleMoon:start"] = function(d, token)
	local moon = d.moon
	if typeof(moon) ~= "Vector3" then
		return
	end
	local c = castOf(token)
	c.data.moon = buildMoon(token, moon)
	c.data.home = d.home
	if isMe(d) then
		c.onEnd = function()
			camRestore()
			ultTint(false)
		end
	end
	local root = rootOf(d.char)
	if root then
		VFXKit.emit("Smoke", root.Position, 12, Color3.fromRGB(230, 236, 255))
		VFXKit.impact(root.Position, HOLY, 1.2)
	end
end
FX["WhiteHoleMoon:appear"] = function(d, token)
	local pos = d.pos
	if typeof(pos) ~= "Vector3" then
		return
	end
	VFXKit.impact(pos, HOLY, 1.6)
	VFXKit.shockRing(pos - V3(0, 2.5, 0), 10, SKYB, 0.35)
	sfx(LUNGE, pos, 0.8, 1.3)
end
FX["WhiteHoleMoon:launch"] = function(d, token)
	local c = castOf(token)
	local tModel = d.target
	local tr = typeof(tModel) == "Instance" and tModel:FindFirstChild("HumanoidRootPart")
	local dur = tonumber(d.dur) or 1.5
	local from = if typeof(d.from) == "Vector3" then d.from elseif tr then tr.Position else Vector3.zero
	VFXKit.impact(from, HOLY, 2.4)
	VFXKit.shockRing(from, 18, HOLY, 0.4, CFrame.Angles(math.pi / 2, 0, 0))
	shake(from, 1.5)
	sfx(BOOM, from, 1, 1.0)
	if tr then
		local host = own(token, part({ Transparency = 1, Size = V3(2, 2, 2), CFrame = tr.CFrame }))
		addTrail(token, host, HOLY, SKYB, 0.6, 2.4)
		every(token, dur, function()
			if tr.Parent then
				host.CFrame = tr.CFrame
			end
		end)
	end
	if isMe(d) and tr then
		local moon = c.data.moon and c.data.moon.center or d.moon
		camTake(function()
			if not tr.Parent then
				return nil
			end
			local p = tr.Position
			local toMoon = (moon - p)
			local dir = if toMoon.Magnitude > 1 then toMoon.Unit else V3(0, 1, 0)
			return CFrame.lookAt(p - dir * 36 + V3(0, 10, 0), p + dir * 30)
		end)
	end
end
FX["WhiteHoleMoon:moonHit"] = function(d, token)
	local c = castOf(token)
	local M = c.data.moon
	local pos = d.pos
	if not M or typeof(pos) ~= "Vector3" then
		return
	end
	local hitDir = (pos - M.center).Unit
	blast(token, pos, 60, HOLY, Color3.fromRGB(200, 200, 215), { crack = false })
	-- metade da lua destruida: os blocos do lado atingido explodem para fora e revelam o nucleo
	for _, C in ipairs(M.chunks) do
		if C.dir:Dot(hitDir) > -0.05 then
			C.gone = true
			local v = (C.dir + hitDir * 0.6).Unit * (120 + rand() * 90)
			local p0 = C.p.Position
			local sp = V3(rand() * 2, rand() * 2, rand() * 2)
			every(token, 2.6, function(a, _, t)
				C.p.CFrame = CF(p0 + v * t) * CFrame.Angles(sp.X * t, sp.Y * t, sp.Z * t)
				C.p.Transparency = clamp((a - 0.6) / 0.4, 0, 1)
			end)
		end
	end
	tw(M.core, 0.4, { Color = Color3.fromRGB(255, 255, 255) })
	if isMe(d) then
		VFXKit.screenFlash(HOLY, 0.5, 0.5)
		VFXKit.shake(1.5)
	end
	sfx(BOOM, pos, 1, 0.6)
end
FX["WhiteHoleMoon:camBack"] = function(d, token)
	if not isMe(d) then
		return
	end
	local char = d.char
	camTake(function()
		local rp = rootOf(char)
		if not rp then
			return nil
		end
		return CFrame.lookAt(rp.Position - rp.CFrame.LookVector * 22 + V3(0, 9, 0), rp.Position + rp.CFrame.LookVector * 20 + V3(0, 6, 0))
	end)
end
FX["WhiteHoleMoon:leap"] = function(d, token)
	local char = d.char
	local root = rootOf(char)
	local c = castOf(token)
	if root then
		VFXKit.shockRing(root.Position - V3(0, 2.5, 0), 20, HOLY, 0.5)
		VFXKit.emit("Petals", root.Position, 20, HOLY)
		local host = own(token, part({ Transparency = 1, Size = V3(2, 4, 2), CFrame = root.CFrame }))
		addTrail(token, host, HOLY, GOLD, 0.6, 2)
		every(token, tonumber(d.dur) or 1.3, function()
			local rp = rootOf(char)
			if rp then
				host.CFrame = rp.CFrame
			end
		end)
	end
	if isMe(d) then
		local moon = c.data.moon and c.data.moon.center or d.moon
		camTake(function()
			local rp = rootOf(char)
			if not rp then
				return nil
			end
			local dir = (moon - rp.Position).Unit
			return CFrame.lookAt(rp.Position - dir * 30 + V3(0, 12, 0), moon)
		end)
	end
	sfx(WHOOSH, root and root.Position or Vector3.zero, 0.9, 0.7)
end
FX["WhiteHoleMoon:dark"] = function(d, token)
	local c = castOf(token)
	local M = c.data.moon
	if M then
		for _, C in ipairs(M.chunks) do
			if not C.gone then
				tw(C.p, 0.8, { Color = Color3.fromRGB(40, 38, 56) })
			end
		end
		tw(M.core, 0.8, { Color = Color3.fromRGB(70, 50, 120), Transparency = 0.2 })
		tw(M.halo, 0.8, { ImageColor3 = Color3.fromRGB(90, 70, 160), ImageTransparency = 0.6 })
	end
	if isMe(d) then
		ultTint(true)
		local char = d.char
		local moon = M and M.center
		camTake(function()
			local rp = rootOf(char)
			if not rp or not moon then
				return nil
			end
			local dir = (moon - rp.Position).Unit
			local side = dir:Cross(V3(0, 1, 0)).Unit
			return CFrame.lookAt(rp.Position - dir * 26 + side * 14 + V3(0, 4, 0), (rp.Position + moon) / 2)
		end)
	end
end
FX["WhiteHoleMoon:hole"] = function(d, token)
	local pos = d.pos
	if typeof(pos) ~= "Vector3" then
		return
	end
	local c = castOf(token)
	local core = own(token, part({ Shape = Enum.PartType.Ball, Size = V3(1, 1, 1), CFrame = CF(pos), Color = Color3.new(1, 1, 1) }))
	light(core, HOLY, 60, 8)
	local discs = {}
	for i = 1, 3 do
		local p, labels = VFXKit.plane("WhiteHoleDisc", CF(pos), Vector2.new(10, 10), TEX.Ring, if i == 2 then SKYB else HOLY, 3)
		own(token, p)
		discs[i] = { p = p, labels = labels, tilt = CFrame.Angles(rad(70 + i * 8), rad(i * 30), 0) }
	end
	local suck = emitter(core, { Texture = TEX.Glow, Color = cs(HOLY, SKYB), Size = ns(1.6, 0.2), Lifetime = NumberRange.new(0.6, 0.9), Rate = 80,
		Speed = NumberRange.new(30, 45), Shape = Enum.ParticleEmitterShape.Sphere, ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward, Brightness = 5 })
	c.data.hole = { core = core, discs = discs, suck = suck }
	every(token, 2.2, function(a, _, t)
		if c.data.collapsing then
			return
		end
		local g = 1 - (1 - clamp(t / 0.6, 0, 1)) ^ 3
		local s = 26 * g * (1 + 0.04 * sin(t * 12))
		core.Size = V3(s, s, s)
		core.Parent = folder
		for i, D in ipairs(discs) do
			local ds = s * (2.6 + i * 0.5)
			D.p.Size = V3(ds, 0.05, ds)
			D.p.CFrame = CF(pos) * D.tilt * CFrame.Angles(0, t * (2 + i), 0)
			for _, img in ipairs(D.labels) do
				img.ImageTransparency = 0.2 + 0.1 * i
			end
		end
		suck.Size = ns(1.6 * g + 0.2, 0.2)
	end)
	sfx(BOOM, pos, 0.7, 1.5)
	if isMe(d) then
		VFXKit.screenFlash(HOLY, 0.35, 0.4)
	end
end
FX["WhiteHoleMoon:pull"] = function(d, token)
	local tModel = d.target
	local tr = typeof(tModel) == "Instance" and tModel:FindFirstChild("HumanoidRootPart")
	if tr then
		local host = own(token, part({ Transparency = 1, Size = V3(2, 2, 2), CFrame = tr.CFrame }))
		addTrail(token, host, HOLY, SKYB, 0.4, 2)
		every(token, tonumber(d.dur) or 1.3, function()
			if tr.Parent then
				host.CFrame = tr.CFrame
			end
		end)
	end
end
FX["WhiteHoleMoon:collapse"] = function(d, token)
	local c = castOf(token)
	local H = c.data.hole
	if not H then
		return
	end
	c.data.collapsing = true
	local s0 = H.core.Size.X
	every(token, 0.3, function(a)
		local s = s0 * (1 - a) ^ 2 + 0.5
		H.core.Size = V3(s, s, s)
		for _, D in ipairs(H.discs) do
			D.p.Size = V3(s * 3, 0.05, s * 3)
		end
	end, function()
		H.suck.Enabled = false
	end)
	sfx(LUNGE, H.core.Position, 0.9, 0.5)
end
FX["WhiteHoleMoon:blast"] = function(d, token)
	local pos = d.pos
	local c = castOf(token)
	if typeof(pos) ~= "Vector3" then
		return
	end
	local H = c.data.hole
	if H then
		H.core.Transparency = 1
		for _, D in ipairs(H.discs) do
			D.p:Destroy()
		end
	end
	dome(token, pos, 240, HOLY, 1.4)
	dome(token, pos, 140, SKYB, 1.0)
	for i = 1, 4 do
		task.delay(i * 0.1, function()
			VFXKit.shockRing(pos, 120 + i * 60, if i % 2 == 0 then SKYB else HOLY, 0.9, CFrame.Angles(rad(rand() * 40), 0, rad(rand() * 40)))
		end)
	end
	local M = c.data.moon
	if M then
		for _, C in ipairs(M.chunks) do
			if not C.gone then
				C.gone = true
				local v = C.dir * (150 + rand() * 100)
				local p0 = C.p.Position
				every(token, 2.2, function(a, _, t)
					C.p.CFrame = CF(p0 + v * t)
					C.p.Transparency = a
				end)
			end
		end
		tw(M.core, 1.2, { Transparency = 1, Size = M.core.Size * 1.6 })
		tw(M.halo, 1.2, { ImageTransparency = 1 })
	end
	if isMe(d) then
		VFXKit.screenFlash(Color3.new(1, 1, 1), 0.85, 1.1)
		VFXKit.shake(2.5)
	end
	sfx(BOOM, pos, 1, 0.4)
end
FX["WhiteHoleMoon:return"] = function(d, token)
	local home = d.home
	if typeof(home) == "Vector3" then
		VFXKit.impact(home, HOLY, 1.6)
		VFXKit.shockRing(home - V3(0, 2.5, 0), 14, HOLY, 0.5)
	end
	if typeof(d.tHome) == "Vector3" then
		VFXKit.impact(d.tHome + V3(0, 3, 0), HOLY, 1.4)
	end
	if isMe(d) then
		ultTint(false)
		local char = d.char
		camTake(function()
			local rp = rootOf(char)
			if not rp then
				return nil
			end
			return CFrame.lookAt(rp.Position - rp.CFrame.LookVector * 18 + V3(0, 7, 0), rp.Position + V3(0, 2, 0))
		end)
	end
end
FX["WhiteHoleMoon:restore"] = function(d, token)
	if isMe(d) then
		camRestore()
		ultTint(false)
	end
end

-- ========== 14) FINAL — Espada Celestial Colossal ==========
FX["ColossalCelestialSword:rise"] = function(d, token)
	local root = rootOf(d.char)
	if not root then
		return
	end
	VFXKit.shockRing(root.Position - V3(0, 2.6, 0), 14, HOLY, 0.45)
	VFXKit.emit("Petals", root.Position, 16, HOLY)
	sfx(WHOOSH, root.Position, 0.7, 1.1)
end
FX["ColossalCelestialSword:summon"] = function(d, token)
	local pos, ground = d.pos, d.ground
	local len = tonumber(d.len) or 53
	if typeof(pos) ~= "Vector3" then
		return
	end
	local B = buildBlade(token, len, len * 0.12, HOLY, GOLD)
	local c = castOf(token)
	c.data.sword = B
	c.data.top = pos
	B.setT(1)
	light(B.blade, HOLY, 70, 6)
	local motes = emitter(B.blade, { Texture = TEX.Glow, Color = cs(HOLY, GOLD), Size = ns(1.6, 0), Lifetime = NumberRange.new(0.5, 0.9), Rate = 50,
		Speed = NumberRange.new(1, 3), Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, Brightness = 4 })
	c.data.motes = motes
	-- marca no chao (aviso legivel do alvo)
	if typeof(ground) == "Vector3" then
		local p, labels = VFXKit.plane("JudgmentSigil", CF(ground + V3(0, 0.3, 0)), Vector2.new(30, 30), TEX.Ring, GOLD, 3)
		own(token, p)
		every(token, 1.8, function(a, _, t)
			p.CFrame = CF(ground + V3(0, 0.3, 0)) * CFrame.Angles(0, t, 0)
			local s = 18 + 40 * a
			p.Size = V3(s, 0.05, s)
			for _, img in ipairs(labels) do
				img.ImageTransparency = 0.5 - 0.3 * a
			end
		end, function()
			p:Destroy()
		end)
	end
	every(token, 1.4, function(a, _, t)
		local k = 1 - (1 - clamp(a / 0.7, 0, 1)) ^ 3
		local cf = CF(pos) * CFrame.Angles(math.pi, 0, 0) * CF(0, -len * 0.6, 0)
		B.place(cf * CF(0, 0, 0) * CFrame.Angles(0, t * 0.4, 0), 0.2 + 0.8 * k)
		B.setT(1 - k)
	end)
	VFXKit.impact(pos, HOLY, 3)
	sfx(BOOM, pos, 0.6, 1.4)
end
FX["ColossalCelestialSword:drop"] = function(d, token)
	local c = castOf(token)
	local B = c.data.sword
	local goal, travel = d.goal, tonumber(d.travel) or 0.32
	if not B or typeof(goal) ~= "Vector3" then
		return
	end
	local top = c.data.top or goal + V3(0, 50, 0)
	addTrail(token, B.blade, HOLY, GOLD, 0.3, 3)
	local len = B.blade.Size.Y / 1
	every(token, travel, function(a)
		local tipY = top:Lerp(goal, a * a)
		B.place(CF(tipY) * CFrame.Angles(math.pi, 0, 0) * CF(0, -len * 1.2, 0), 1)
	end)
	sfx(WHOOSH, goal, 1, 0.6)
end
FX["ColossalCelestialSword:impact1"] = function(d, token)
	local pos = d.pos
	if typeof(pos) ~= "Vector3" then
		return
	end
	local r = tonumber(d.r) or 28
	blast(token, pos, r, HOLY, GOLD, { crackDur = 3 })
	pillar(token, pos, 90, 14, HOLY, 0.6)
	VFXKit.emit("Sparks", pos, 30, GOLD)
	shake(pos, 2)
	sfx(BOOM, pos, 1, 1)
	if near(pos, 130) then
		VFXKit.screenFlash(HOLY, 0.35, 0.3)
	end
end
FX["ColossalCelestialSword:impact2"] = function(d, token)
	local pos = d.pos
	if typeof(pos) ~= "Vector3" then
		return
	end
	local r = tonumber(d.r) or 28
	dome(token, pos, r * 1.05, SKYB, 0.6)
	for i = 1, 3 do
		task.delay(i * 0.06, function()
			VFXKit.shockRing(pos + V3(0, i * 1.5, 0), r * (0.9 + i * 0.25), if i == 2 then GOLD else SKYB, 0.5)
		end)
	end
	local c = castOf(token)
	local B = c.data.sword
	if B then
		if c.data.motes then
			c.data.motes.Enabled = false
		end
		for _, p in ipairs(B.parts) do
			tw(p, 0.35, { Transparency = 1 })
		end
		for _ = 1, 16 do
			local s = own(token, part({ Size = V3(0.6, 2.4, 0.2), Color = HOLY, CFrame = CF(pos + V3(0, 8 + rand() * 30, 0)) }))
			toss(token, s, V3(rand() * 2 - 1, rand() * 1.2, rand() * 2 - 1) * 40, 0.9)
		end
	end
	shake(pos, 1.6)
	sfx(BOOM, pos, 0.9, 1.3)
end

-- ========== 15) FINAL — Espelhos Celestiais ==========
local function mirrorLayout(center, n, r, seed)
	local rng = Random.new(seed)
	local list = {}
	for i = 1, n do
		local a = (i - 1) / n * math.pi * 2 + rng:NextNumber(-0.12, 0.12)
		local h = 7 + rng:NextNumber(0, 14)
		local rr = r * rng:NextNumber(0.85, 1.12)
		local p = center + V3(cos(a) * rr, h, sin(a) * rr)
		list[i] = { pos = p, cf = CFrame.lookAt(p, center + V3(0, 4, 0)), w = rng:NextNumber(4.2, 5.6), h = rng:NextNumber(6.5, 8.5), delay = (i - 1) * 0.07 + rng:NextNumber(0, 0.05) }
	end
	return list
end
FX["CelestialMirrors:mirrors"] = function(d, token)
	local center = d.center
	if typeof(center) ~= "Vector3" then
		return
	end
	local n = tonumber(d.count) or 12
	local life = tonumber(d.life) or 7
	local L = mirrorLayout(center, n, tonumber(d.r) or 24, tonumber(d.seed) or 1)
	local c = castOf(token)
	c.keep = true
	c.data.mirrors = {}
	for i, M in ipairs(L) do
		local glass = part({ Size = V3(0.1, 0.1, 0.12), Material = Enum.Material.Glass, Color = Color3.fromRGB(200, 226, 255), Transparency = 0.25, Reflectance = 0.45 })
		local frame = part({ Size = V3(0.1, 0.1, 0.3), Color = GOLD, Material = Enum.Material.Metal })
		local shine = part({ Size = V3(0.1, 0.1, 0.05), Color = HOLY, Transparency = 0.6 })
		local mm = { glass = glass, frame = frame, shine = shine, M = M, k = 0 }
		c.data.mirrors[i] = mm
		task.delay(M.delay, function()
			if not glass.Parent then
				return
			end
			-- ativacao propria: linha de luz -> desdobra girando -> clarao na moldura
			VFXKit.streakLine(M.pos, V3(0, 1, 0), M.h, HOLY, 0.25)
			every(nil, 0.45, function(a)
				local e = 1 - (1 - a) ^ 3
				mm.k = e
				local spin = (1 - e) * math.pi * 1.5
				local cf = M.cf * CFrame.Angles(0, spin, 0)
				glass.Size = V3(M.w * e + 0.05, M.h, 0.12)
				frame.Size = V3(M.w * e + 0.6, M.h + 0.6, 0.28)
				shine.Size = V3(M.w * e * 0.9 + 0.05, M.h * 0.9, 0.05)
				glass.CFrame = cf
				frame.CFrame = cf * CF(0, 0, 0.12)
				shine.CFrame = cf * CF(0, 0, -0.1)
			end, function()
				VFXKit.impact(M.pos, GOLD, 0.7)
			end)
		end)
	end
	-- flutuacao suave enquanto durarem + estilhacamento no fim
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		if t > life or casts[token] ~= c then
			conn:Disconnect()
			for _, mm in ipairs(c.data.mirrors) do
				local p = mm.glass.Position
				VFXKit.emit("Shards", p, 6, SKYB)
				for _, x in ipairs({ mm.glass, mm.frame, mm.shine }) do
					tw(x, 0.3, { Transparency = 1 })
					kill(x, 0.35)
				end
			end
			if casts[token] == c then
				cleanup(token)
			end
			return
		end
		for i, mm in ipairs(c.data.mirrors) do
			if mm.k >= 1 then
				local cf = mm.M.cf * CF(0, sin(t * 1.6 + i) * 0.4, 0) * CFrame.Angles(0, sin(t * 0.8 + i) * 0.08, 0)
				mm.glass.CFrame = cf
				mm.frame.CFrame = cf * CF(0, 0, 0.12)
				mm.shine.CFrame = cf * CF(0, 0, -0.1)
				mm.shine.Transparency = 0.55 + 0.3 * sin(t * 3 + i)
			end
		end
	end)
	sfx(WHOOSH, center, 0.6, 1.5)
end
FX["CelestialMirrors:volley"] = function(d, token)
	local c = casts[token]
	local goal, travel = d.goal, tonumber(d.travel) or 0.3
	if not c or not c.data.mirrors or typeof(goal) ~= "Vector3" then
		return
	end
	for i, mm in ipairs(c.data.mirrors) do
		local M = mm.M
		task.delay((i - 1) * 0.02, function()
			if not mm.glass.Parent then
				return
			end
			-- a espada materializa NA superficie do espelho e sai dela em direcao ao alvo
			local B = buildBlade(token, 4.2, 0.5, HOLY, SKYB)
			local face = mm.glass.CFrame
			local tr = typeof(d.target) == "Instance" and d.target:FindFirstChild("HumanoidRootPart")
			local tgt = if tr then tr.Position else goal
			local start = face.Position
			local dirv = tgt - start
			VFXKit.impact(start, SKYB, 0.5)
			every(token, 0.22, function(a)
				local aim = CFrame.lookAt(start, start + dirv) * CFrame.Angles(-math.pi / 2, 0, 0)
				B.place(aim * CF(0, -5 + 4 * a, 0), 0.3 + 0.7 * a)
				B.setT(1 - a)
			end, function()
				addTrail(token, B.blade, HOLY, SKYB, 0.2, 0.4)
				local s2 = B.blade.Position
				every(token, travel, function(a)
					local tr2 = typeof(d.target) == "Instance" and d.target:FindFirstChild("HumanoidRootPart")
					local g = if tr2 then tr2.Position else goal
					local p = s2:Lerp(g, a * a)
					B.place(CFrame.lookAt(p, g) * CFrame.Angles(-math.pi / 2, 0, 0) * CF(0, -4, 0), 1)
				end, function()
					VFXKit.impact(B.blade.Position, HOLY, 0.7)
					B.model:Destroy()
				end)
			end)
		end)
	end
	task.delay(travel + 0.3, function()
		shake(goal, 0.7)
		VFXKit.shockRing(goal, 10, GOLD, 0.4)
		sfx(BOOM, goal, 0.6, 1.4)
	end)
	sfx(LUNGE, goal, 0.6, 1.5)
end

---------------------------------------------------------------------------
-- roteamento dos eventos do servidor
---------------------------------------------------------------------------
CombatVFXEvent.OnClientEvent:Connect(function(kind, pos, color, arg1, arg2)
	if kind == "EvoAb" then
		if type(arg1) ~= "string" or typeof(arg2) ~= "table" then
			return
		end
		local id, stage = arg1:match("^(%w+):(%w+)$")
		local token = arg2.token
		if stage == "end" then
			local c = casts[token]
			if c and c.keep and arg2.reason == "ok" then
				return
			end
			cleanup(token, true)
			if arg2.caster == lp then
				camRestore()
				ultTint(false)
			end
			return
		end
		local fn = FX[arg1]
		if fn then
			local ok, err = pcall(fn, arg2, token)
			if not ok then
				warn("[EvoAbilitiesFX]", arg1, err)
			end
		end
	elseif kind == "EvoAbAct" then
		if typeof(arg2) == "table" then
			setLocalAct(arg1, arg2.speed, arg2.t)
		end
	elseif kind == "EvoAbMove" then
		onMove(arg1, arg2)
	end
end)

-- limpeza de seguranca: conjuracao sem fim recebido em 20 s (ex.: pacote perdido)
task.spawn(function()
	while true do
		task.wait(5)
		local now = os.clock()
		for token, c in pairs(casts) do
			if now - c.t0 > (if c.keep then 40 else 20) then
				cleanup(token)
			end
		end
	end
end)

lp.CharacterAdded:Connect(function()
	mover = nil
	camRestore()
	ultTint(false)
end)

---------------------------------------------------------------------------
-- ENTRADA + HUD (E = habilidade 1, R = habilidade 2, T = habilidade 3; botoes no mobile)
---------------------------------------------------------------------------
local function myEvo()
	return lp:GetAttribute("Evo") or 0
end
local function locked()
	local ch = lp.Character
	local t = ch and tonumber(ch:GetAttribute("AbilityLock"))
	return t ~= nil and Workspace:GetServerTimeNow() < t
end
local function cast(slot)
	local ab = EvoAbilities.get(myEvo(), slot)
	if not ab or locked() then
		return
	end
	local ready = tonumber(lp:GetAttribute("AbReady" .. slot)) or 0
	if Workspace:GetServerTimeNow() < ready - 0.05 then
		return
	end
	local ch = lp.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return
	end
	local ref = lp:FindFirstChild("LockTargetRef")
	local hint = ref and ref.Value or nil
	CombatAction:FireServer("Ability", slot, hint)
end

local buttons = {}
local SLOT_POS = {
	[1] = { UDim2.fromOffset(154, 10), 64 },
	[2] = { UDim2.fromOffset(10, 32), 60 },
	[3] = { UDim2.fromOffset(157, -68), 58 },
}
local function ensureButtons()
	local pg = lp:FindFirstChildOfClass("PlayerGui")
	local holder = pg and pg:FindFirstChild("CombatControls", true)
	if not holder then
		return false
	end
	for slot = 1, 3 do
		local b = buttons[slot]
		if not b or not b.Parent then
			b = Instance.new("TextButton")
			b.Name = "EvoAbility" .. slot
			b.Size = UDim2.fromOffset(SLOT_POS[slot][2], SLOT_POS[slot][2])
			b.Position = SLOT_POS[slot][1]
			b.BackgroundTransparency = 0.2
			b.Font = Enum.Font.GothamBold
			b.TextSize = 10
			b.TextWrapped = true
			b.TextColor3 = Color3.fromRGB(255, 248, 252)
			b.AutoButtonColor = true
			b.Visible = false
			local cr = Instance.new("UICorner")
			cr.CornerRadius = UDim.new(1, 0)
			cr.Parent = b
			local st = Instance.new("UIStroke")
			st.Thickness = 1.8
			st.Parent = b
			local cd = Instance.new("TextLabel")
			cd.Name = "Cooldown"
			cd.Size = UDim2.fromScale(1, 1)
			cd.BackgroundTransparency = 1
			cd.Font = Enum.Font.GothamBold
			cd.TextSize = 22
			cd.TextColor3 = Color3.fromRGB(255, 255, 255)
			cd.TextStrokeTransparency = 0.3
			cd.Text = ""
			cd.Parent = b
			local key = ({ "E", "R", "T" })[slot]
			local s = slot
			b.Activated:Connect(function()
				cast(s)
			end)
			b:SetAttribute("Key", key)
			b.Parent = holder
			buttons[slot] = b
		end
	end
	return true
end

local hudAcc = 0
RunService.RenderStepped:Connect(function(dt)
	hudAcc += dt
	if hudAcc < 0.12 then
		return
	end
	hudAcc = 0
	if not ensureButtons() then
		return
	end
	local evo = myEvo()
	local now = Workspace:GetServerTimeNow()
	local energy = tonumber(lp:GetAttribute("Energy")) or 0
	for slot = 1, 3 do
		local b = buttons[slot]
		local ab = EvoAbilities.get(evo, slot)
		if b then
			b.Visible = ab ~= nil
			if ab then
				b.Text = ab.short .. "\n[" .. (b:GetAttribute("Key") or "") .. "]"
				local left = (tonumber(lp:GetAttribute("AbReady" .. slot)) or 0) - now
				local cdl = b:FindFirstChild("Cooldown")
				if cdl then
					cdl.Text = if left > 0 then tostring(math.ceil(left)) else ""
				end
				local ok = left <= 0 and energy >= ab.energy
				b.BackgroundColor3 = if ok then ab.color:Lerp(Color3.fromRGB(40, 20, 40), 0.35) else Color3.fromRGB(60, 50, 60)
				b.TextTransparency = if left > 0 then 0.6 else 0
				local st = b:FindFirstChildOfClass("UIStroke")
				if st then
					st.Color = if ok then ab.color2 else Color3.fromRGB(120, 110, 120)
				end
			end
		end
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if myEvo() == 0 then
		return
	end
	if input.KeyCode == Enum.KeyCode.E then
		cast(1)
	elseif input.KeyCode == Enum.KeyCode.R then
		cast(2)
	elseif input.KeyCode == Enum.KeyCode.T then
		cast(3)
	end
end)
