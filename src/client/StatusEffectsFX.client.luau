--!nolint
-- Estados aplicados pelos inimigos (14/12): o servidor grava "St_<tipo>" = fim (tempo do servidor) no personagem.
-- Aqui: aparencia no corpo de todos os jogadores proximos + indicador discreto no HUD do jogador local.
-- Tambem anima o rastro da barra de vida dos inimigos comuns (dano sai de branco e escorre).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local VFXKit = require(ReplicatedStorage:WaitForChild("VFXKit"))
local TEX = VFXKit.TEX
local lp = Players.LocalPlayer

local KINDS = {
	Acid = { label = "ÁCIDO", color = Color3.fromRGB(196, 255, 60), dark = Color3.fromRGB(70, 110, 20) },
	Burn = { label = "QUEIMANDO", color = Color3.fromRGB(255, 140, 40), dark = Color3.fromRGB(120, 30, 0) },
	BlackFire = { label = "FOGO NEGRO", color = Color3.fromRGB(150, 40, 255), dark = Color3.fromRGB(8, 0, 14), core = Color3.fromRGB(30, 6, 40), le = 0.15 },
	BlueBurn = { label = "CHAMA AZUL", color = Color3.fromRGB(90, 170, 255), dark = Color3.fromRGB(40, 36, 170) },
	Curse = { label = "MALDIÇÃO", color = Color3.fromRGB(170, 70, 255), dark = Color3.fromRGB(30, 0, 50) },
}

local function emitter(parent, props)
	local pe = Instance.new("ParticleEmitter")
	pe.LightInfluence = 0
	for k, v in pairs(props) do
		pe[k] = v
	end
	pe.Parent = parent
	return pe
end
local function ns(a, b)
	return NumberSequence.new(a, b or a)
end

-- aparencia no corpo: cada tipo tem materia propria (acido escorre e corroi; nao e uma aura colorida)
local builders = {}

-- =====================================================================================
-- ACIDO (refeito 15/12, v2): "o corpo esta sendo digerido pelo nectar da flor carnivora".
-- Camadas (nada de aura nem contorno colorido):
--  1. Objeto: manchas de nectar grudadas NA SUPERFICIE real de cada parte do corpo (face do bloco + normal), em
--     cachos de 2-3 gotas achatadas; escorrem devagar e engrossam embaixo.
--  2. Assinatura: a cada tique de dano o acido ABRE UMA CAVIDADE: furo escuro com borda incandescente que avanca
--     para dentro e depois esfria (amarelo -> ambar -> marrom). As cavidades ficam ate o fim do estado.
--  3. Fervura: bolhas de verdade incham na mancha e estouram (anel + respingos).
--  4. Gotejamento: a gota pendura, estica o pescoco, cai com gravidade e chia no chao (poca pequena com vapor).
--  5. Fios de baba entre bracos/tronco e entre as pernas: esticam com o movimento e arrebentam no fim.
--  6. Jogador atingido: bordas da tela sujas de nectar, tinta doentia leve, pulso e tremor a cada tique.
-- =====================================================================================
local ACID_PIT = Color3.fromRGB(34, 30, 10)
local ACID_HOT = Color3.fromRGB(240, 255, 150)
local ACID_COOL = Color3.fromRGB(150, 84, 24)

local function fxPart(folder, shape, color, material, transp)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material = material or Enum.Material.Glass
	p.Color = color
	p.Transparency = transp or 0
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size = Vector3.new(0.05, 0.05, 0.05)
	if shape == "ball" then
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
	elseif shape == "disc" then
		p.Shape = Enum.PartType.Cylinder -- eixo X = espessura
	end
	p.CFrame = CFrame.new(0, -500, 0)
	p.Parent = folder
	return p
end

-- referencial com X = normal (para discos/cilindros) a partir de uma normal qualquer
local function normalCF(pos, n)
	local up = if math.abs(n.Y) > 0.9 then Vector3.new(1, 0, 0) else Vector3.new(0, 1, 0)
	local z = n:Cross(up).Unit
	return CFrame.fromMatrix(pos, n, z:Cross(n), z)
end

-- ponto na superficie do bloco: escolhe uma face (frente/tras/lados mais que topo; nunca embaixo)
local FACES = { Vector3.new(0, 0, -1), Vector3.new(0, 0, 1), Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, -1), Vector3.new(0, 1, 0) }
local function surfacePoint(part)
	local s = part.Size
	local n = FACES[math.random(1, #FACES)]
	local t1 = if math.abs(n.X) > 0.5 then Vector3.new(0, 0, 1) else Vector3.new(1, 0, 0)
	local t2 = Vector3.new(0, 1, 0)
	if math.abs(n.Y) > 0.5 then
		t2 = Vector3.new(0, 0, 1)
	end
	local half = s * 0.5
	local off = n * half + t1 * (math.random() - 0.5) * 2 * math.abs(t1:Dot(half)) * 0.6
		+ t2 * (math.random() * 0.9 - 0.2) * math.abs(t2:Dot(half)) * 0.8
	return off, n
end

local acidRay = RaycastParams.new()
acidRay.FilterType = Enum.RaycastFilterType.Exclude

builders.Acid = function(char, root, def)
	local isMe = char == (lp and lp.Character)
	local folder = Instance.new("Folder")
	folder.Name = "St_AcidFX"
	folder.Parent = workspace
	local cam = Workspace.CurrentCamera
	local far = cam and (cam.CFrame.Position - root.Position).Magnitude > 90
	local Q = if isMe then 1 elseif far then 0.45 else 0.75 -- detalhe: proprio jogador > perto > longe

	local parts = {}
	for _, p in ipairs(char:GetDescendants()) do
		if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" and p.Transparency < 0.9 and p.Size.Magnitude > 0.9
			and not p:FindFirstAncestorWhichIsA("Accessory") and not p:FindFirstAncestorWhichIsA("Tool") then
			table.insert(parts, p)
		end
	end
	table.sort(parts, function(a, b)
		return a.Size.Magnitude > b.Size.Magnitude
	end)
	if #parts == 0 then
		folder:Destroy()
		return nil
	end
	local byName = {}
	for _, p in ipairs(parts) do
		byName[p.Name] = p
	end

	-- 1) camada de nectar: casca translucida com a FORMA de cada parte do corpo (clone da malha, um pouco maior),
	-- como se o corpo estivesse banhado em seiva; cada parte com espessura e tom proprios (manchado, nao uniforme).
	local shells = {}
	-- so membros do corpo (nada de asas, capas, armas ou pecas decorativas das evolucoes: viravam uma copia verde
	-- inteira do personagem); a camada e fina e translucida, um brilho molhado por cima da pele
	local LIMBS = { Head = true, UpperTorso = true, LowerTorso = true, Torso = true, LeftUpperArm = true, LeftLowerArm = true,
		RightUpperArm = true, RightLowerArm = true, LeftUpperLeg = true, LeftLowerLeg = true, RightUpperLeg = true, RightLowerLeg = true,
		["Left Arm"] = true, ["Right Arm"] = true, ["Left Leg"] = true, ["Right Leg"] = true }
	local limbParts = {}
	for _, p in ipairs(parts) do
		if LIMBS[p.Name] and p.Parent == char and p.Transparency < 0.5 and p.Size.Magnitude < 6 then
			table.insert(limbParts, p)
		end
	end
	for i, host in ipairs(limbParts) do
		if i > (if Q > 0.6 then 7 else 4) then
			break
		end
		local ok, sh = pcall(function()
			local c = host:Clone()
			c:ClearAllChildren()
			return c
		end)
		if ok and sh then
			sh.Name = "AcidShell"
			sh.Anchored, sh.CanCollide, sh.CanQuery, sh.CanTouch, sh.CastShadow = true, false, false, false, false
			sh.Massless = true
			sh.Material = Enum.Material.Glass
			sh.Color = def.color:Lerp(def.dark, 0.1 + math.random() * 0.4)
			sh.Transparency = 1
			if sh:IsA("MeshPart") then
				pcall(function()
					sh.TextureID = ""
				end)
			end
			sh.Parent = folder
			table.insert(shells, { p = sh, host = host, size = host.Size, k = 1.03 + math.random() * 0.03, tr = 0.68 + math.random() * 0.14, delay = (i - 1) * 0.04, ph = math.random() * 6 })
		end
	end
	-- pontos de superficie (onde nascem bolhas, gotas e cavidades) + gotas grossas pousadas na camada
	local patches = {}
	local nPatch = math.floor(5 + 4 * Q)
	for i = 1, nPatch do
		local src = if #limbParts > 0 then limbParts else parts
		local host = src[((i - 1) % math.min(#src, 7)) + 1]
		local off, n = surfacePoint(host)
		local blobs = {}
		local b = fxPart(folder, "ball", def.color:Lerp(def.dark, 0.2 + math.random() * 0.3), Enum.Material.Glass, 0.2)
		table.insert(blobs, { p = b, o = Vector2.new(0, 0), s = 0.5 + math.random() * 0.4 })
		table.insert(patches, { host = host, off = off, n = n, slide = 0, delay = (i - 1) * 0.05, size = 0.55 + math.random() * 0.35, blobs = blobs })
	end
	local function patchCF(P, extraDown)
		local hostCF = P.host.CFrame
		local pos = hostCF:PointToWorldSpace(P.off) - Vector3.new(0, P.slide + (extraDown or 0), 0)
		local nW = hostCF:VectorToWorldSpace(P.n)
		return pos, nW
	end

	-- emissores compartilhados (um host que se move ate o ponto e dispara com :Emit)
	local puffHost = fxPart(folder, nil, def.color, Enum.Material.SmoothPlastic, 1)
	local fizz = emitter(puffHost, {
		Texture = TEX.Spark, Color = ColorSequence.new(Color3.fromRGB(252, 255, 230), def.color), LightEmission = 0.9, Size = ns(0.22, 0.04),
		Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = NumberSequence.new(1.4), Lifetime = NumberRange.new(0.1, 0.24),
		Speed = NumberRange.new(4, 9), SpreadAngle = Vector2.new(55, 55), Rate = 0, EmissionDirection = Enum.NormalId.Right,
		Acceleration = Vector3.new(0, -20, 0),
	})
	local steam = emitter(puffHost, {
		Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(236, 246, 196), Color3.fromRGB(150, 160, 120)), LightEmission = 0.05,
		LightInfluence = 0.8, Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1.6) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.6, 1.0), Speed = NumberRange.new(1.5, 3.5), Rate = 0, Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-60, 60), SpreadAngle = Vector2.new(20, 20), Acceleration = Vector3.new(0, 3, 0),
		EmissionDirection = Enum.NormalId.Top,
	})
	local function puff(pos, n, nFizz, nSteam)
		puffHost.CFrame = normalCF(pos, n)
		if nFizz > 0 then
			fizz:Emit(nFizz)
		end
		if nSteam > 0 then
			steam:Emit(nSteam)
		end
	end

	-- 2) cavidades de corrosao
	local pits = {}
	local function openPit(big)
		local P = patches[math.random(1, #patches)]
		if not P.host.Parent then
			return
		end
		if #pits >= math.floor(4 + 5 * Q) then
			local old = table.remove(pits, 1)
			old.rim:Destroy()
			old.hole:Destroy()
		end
		local tang = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 0.5
		tang -= P.n * tang:Dot(P.n)
		local rim = fxPart(folder, "disc", ACID_HOT, Enum.Material.Neon, 0)
		local hole = fxPart(folder, "disc", ACID_PIT, Enum.Material.SmoothPlastic, 0)
		local D = (if big then 0.62 else 0.42) + math.random() * 0.2
		table.insert(pits, { host = P.host, off = P.off + tang, n = P.n, t = 0, D = D, rim = rim, hole = hole })
		local pos, nW = patchCF(P)
		puff(pos, nW, math.floor(6 + 6 * Q), if big then 3 else 2)
	end

	-- 3) bolhas
	local bubbles = {}
	local function spawnBubble()
		if #bubbles >= math.floor(3 + 6 * Q) then
			return
		end
		local P = patches[math.random(1, #patches)]
		local b = fxPart(folder, "ball", def.color:Lerp(Color3.new(1, 1, 1), 0.25), Enum.Material.Glass, 0.25)
		local life = 0.35 + math.random() * 0.4
		table.insert(bubbles, { P = P, p = b, t = 0, life = life, s = 0.22 + math.random() * 0.28, o = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 0.4 })
	end
	local popRings = {}
	local function popBubble(B, pos, nW)
		local ring = fxPart(folder, "disc", ACID_HOT, Enum.Material.Neon, 0.2)
		table.insert(popRings, { p = ring, t = 0, pos = pos, n = nW, s = B.s })
		puff(pos, nW, 3, 0)
	end

	-- 4) gotas que caem e pocas no chao
	local drops, puddles = {}, {}
	local function spawnDrop()
		if #drops >= math.floor(2 + 4 * Q) then
			return
		end
		local P = patches[math.random(1, #patches)]
		local d = fxPart(folder, "ball", def.color:Lerp(def.dark, 0.3), Enum.Material.Glass, 0.1)
		table.insert(drops, { P = P, p = d, t = 0, hang = 0.35 + math.random() * 0.3, vy = 0, falling = false, s = 0.28 + math.random() * 0.14 })
	end
	local function addPuddle(pos)
		if #puddles >= math.floor(4 + 6 * Q) then
			local old = table.remove(puddles, 1)
			old.p:Destroy()
		end
		local pd = fxPart(folder, "disc", def.dark:Lerp(def.color, 0.35), Enum.Material.Glass, 0.2)
		table.insert(puddles, { p = pd, t = 0, pos = pos, s = 0.6 + math.random() * 0.5 })
		puff(pos + Vector3.new(0, 0.1, 0), Vector3.new(0, 1, 0), 4, 1)
	end

	-- 5) fios de baba (Beam entre duas partes; caem no meio pelo CurveSize)
	local strands = {}
	local PAIRS = {
		{ "LeftLowerArm", "UpperTorso" }, { "RightLowerArm", "UpperTorso" }, { "LeftLowerLeg", "RightLowerLeg" },
		{ "Left Arm", "Torso" }, { "Right Arm", "Torso" }, { "Left Leg", "Right Leg" },
	}
	for _, pr in ipairs(PAIRS) do
		local a, b = byName[pr[1]], byName[pr[2]]
		if a and b and #strands < (if Q > 0.6 then 3 else 1) then
			local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
			a0.Name, a1.Name = "St_AcidStrand", "St_AcidStrand"
			a0.Parent, a1.Parent = a, b
			local bm = Instance.new("Beam")
			bm.Attachment0, bm.Attachment1 = a0, a1
			bm.Color = ColorSequence.new(def.color:Lerp(def.dark, 0.2), def.color)
			bm.LightEmission = 0.35
			bm.LightInfluence = 0.6
			bm.Segments = 10
			bm.FaceCamera = true
			bm.Width0, bm.Width1 = 0, 0
			bm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(1, 0.1) })
			bm.Parent = folder
			table.insert(strands, { a = a, b = b, a0 = a0, a1 = a1, bm = bm, w = 0.12 + math.random() * 0.06, ph = math.random() * 6 })
		end
	end

	-- 6) tela do jogador atingido
	local screen, cc
	if isMe then
		local pg = lp:FindFirstChildOfClass("PlayerGui")
		if pg then
			screen = Instance.new("ScreenGui")
			screen.Name = "St_AcidScreen"
			screen.IgnoreGuiInset = true
			screen.DisplayOrder = 3
			screen.ResetOnSpawn = false
			screen.Parent = pg
			local function edge(anchor, pos, size, rot)
				local f = Instance.new("Frame")
				f.BorderSizePixel = 0
				f.AnchorPoint = anchor
				f.Position = pos
				f.Size = size
				f.BackgroundColor3 = def.dark:Lerp(def.color, 0.5)
				f.BackgroundTransparency = 0
				local g = Instance.new("UIGradient")
				g.Rotation = rot
				g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.62), NumberSequenceKeypoint.new(0.4, 0.9), NumberSequenceKeypoint.new(1, 1) })
				g.Parent = f
				f.Parent = screen
				return f, g
			end
			local edges = {
				{ edge(Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0), UDim2.fromScale(1, 0.2), 90) },
				{ edge(Vector2.new(0.5, 1), UDim2.fromScale(0.5, 1), UDim2.fromScale(1, 0.16), -90) },
				{ edge(Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5), UDim2.fromScale(0.14, 1), 0) },
				{ edge(Vector2.new(1, 0.5), UDim2.fromScale(1, 0.5), UDim2.fromScale(0.14, 1), 180) },
			}
			local runs = {}
			cc = Instance.new("ColorCorrectionEffect")
			cc.Name = "St_AcidCC"
			cc.TintColor = Color3.new(1, 1, 1)
			cc.Parent = game:GetService("Lighting")
			screen = { gui = screen, edges = edges, runs = runs }
		end
	end

	local t0 = os.clock()
	local hum = char:FindFirstChildOfClass("Humanoid")
	local lastHp = hum and hum.Health
	local pulse = 0
	local nextPit, nextBubble, nextDrop = 0.15, 0.1, 0.25
	local stopping, stopT = false, 0
	local fx = { folder = folder }
	acidRay.FilterDescendantsInstances = { char, folder }

	function fx.update(dt)
		local t = os.clock() - t0
		local fade = if stopping then math.clamp((os.clock() - stopT) / 0.9, 0, 1) else 0
		-- tique de corrosao (dano real recebido)
		if hum and lastHp and hum.Health < lastHp - 0.5 and not stopping then
			pulse = 1
			openPit(true)
			if isMe then
				VFXKit.shake(0.18, 9)
			end
		end
		lastHp = hum and hum.Health
		pulse = math.max(0, pulse - dt * 3)
		if not stopping then
			if t > nextPit then
				nextPit = t + 0.55 / Q + math.random() * 0.3
				openPit(false)
			end
			if t > nextBubble then
				nextBubble = t + (0.12 + math.random() * 0.12) / Q
				spawnBubble()
			end
			if t > nextDrop then
				nextDrop = t + (0.35 + math.random() * 0.3) / Q
				spawnDrop()
			end
		end

		-- manchas: crescem em cascata, escorrem devagar (mais rapido no fim), engrossam embaixo
		for _, P in ipairs(patches) do
			if P.host.Parent then
				P.slide = math.min(P.slide + dt * (if stopping then 1.6 else 0.12), P.host.Size.Y * 0.9)
				local grow = math.clamp((t - P.delay) / 0.3, 0, 1)
				grow = 1 - (1 - grow) ^ 3
				local pos, nW = patchCF(P)
				local base = normalCF(pos, nW)
				local wob = 1 + 0.06 * math.sin(t * 7 + P.size * 9) + 0.12 * pulse
				for _, B in ipairs(P.blobs) do
					-- gota grossa (meia esfera saindo da camada), esticada para baixo pelo peso
					local s = P.size * B.s * grow * wob * (1 - 0.5 * fade)
					B.p.CFrame = base * CFrame.new(0.04, -s * 0.25, 0)
					B.p.Size = Vector3.new(s * 0.7, s * 1.35, s)
					B.p.Transparency = 0.2 + 0.8 * fade
				end
			end
		end
		-- camada: aparece de cima para baixo em cascata, ondula de leve e pulsa a cada tique
		for _, S in ipairs(shells) do
			if S.host.Parent then
				local grow = math.clamp((t - S.delay) / 0.35, 0, 1)
				grow = 1 - (1 - grow) ^ 2
				local wob = 1 + 0.015 * math.sin(t * 6 + S.ph) + 0.03 * pulse
				local k = 1 + (S.k - 1) * grow * wob
				S.p.Size = S.size * k
				S.p.CFrame = S.host.CFrame - Vector3.new(0, (stopT > 0 and (os.clock() - stopT) or 0) * 0.8, 0)
				S.p.Transparency = math.clamp(1 - (1 - S.tr) * grow + fade * (1 - S.tr), 0, 1)
			end
		end
		-- cavidades: borda quente avanca para dentro, furo escuro cresce, depois esfria
		for _, Pt in ipairs(pits) do
			Pt.t += dt
			if Pt.host.Parent then
				local hostCF = Pt.host.CFrame
				local pos = hostCF:PointToWorldSpace(Pt.off)
				local nW = hostCF:VectorToWorldSpace(Pt.n)
				local open = 1 - (1 - math.clamp(Pt.t / 0.45, 0, 1)) ^ 2
				local cool = math.clamp((Pt.t - 0.3) / 1.4, 0, 1)
				local cf = normalCF(pos + nW * 0.03, nW)
				local Dr = Pt.D * (0.35 + 0.65 * open)
				Pt.rim.CFrame = cf
				Pt.rim.Size = Vector3.new(0.04, Dr, Dr)
				Pt.rim.Color = ACID_HOT:Lerp(def.color, math.min(1, cool * 2)):Lerp(ACID_COOL, math.max(0, cool * 2 - 1))
				Pt.rim.Material = if cool > 0.75 then Enum.Material.SmoothPlastic else Enum.Material.Neon
				Pt.hole.CFrame = cf * CFrame.new(0.012, 0, 0)
				local Dh = Dr * (0.55 + 0.25 * open)
				Pt.hole.Size = Vector3.new(0.045, Dh, Dh)
				Pt.rim.Transparency = fade
				Pt.hole.Transparency = fade
			end
		end
		-- bolhas: incham com tremor e estouram
		for i = #bubbles, 1, -1 do
			local B = bubbles[i]
			B.t += dt
			local P = B.P
			if not P.host.Parent then
				B.p:Destroy()
				table.remove(bubbles, i)
			else
				local pos, nW = patchCF(P)
				local q = B.t / B.life
				local s = B.s * (q ^ 0.6) * (1 + 0.08 * math.sin(B.t * 40))
				local bp = pos + nW * (0.08 + s * 0.45) + (B.o - nW * B.o:Dot(nW))
				B.p.CFrame = CFrame.new(bp)
				B.p.Size = Vector3.new(s, s * 0.9, s)
				if q >= 1 or stopping then
					if not stopping then
						popBubble(B, bp, nW)
					end
					B.p:Destroy()
					table.remove(bubbles, i)
				end
			end
		end
		for i = #popRings, 1, -1 do
			local R0 = popRings[i]
			R0.t += dt
			local q = R0.t / 0.14
			local s = R0.s * (0.8 + 1.6 * q)
			R0.p.CFrame = normalCF(R0.pos, R0.n)
			R0.p.Size = Vector3.new(0.03, s, s)
			R0.p.Transparency = 0.2 + 0.8 * q
			if q >= 1 then
				R0.p:Destroy()
				table.remove(popRings, i)
			end
		end
		-- gotas: penduram esticando o pescoco, soltam, caem e viram poca
		for i = #drops, 1, -1 do
			local D = drops[i]
			D.t += dt
			if not D.falling then
				if not D.P.host.Parent then
					D.p:Destroy()
					table.remove(drops, i)
					continue
				end
				local pos, nW = patchCF(D.P)
				local q = math.clamp(D.t / D.hang, 0, 1)
				local neck = 0.15 + 0.55 * q * q
				local p = pos + nW * 0.12 - Vector3.new(0, neck, 0)
				D.p.CFrame = CFrame.new(p)
				D.p.Size = Vector3.new(D.s * (1 - 0.25 * q), D.s + neck * 0.9, D.s * (1 - 0.25 * q))
				D.pos = p
				if q >= 1 then
					D.falling = true
					D.vy = -2
				end
			else
				D.vy -= 70 * dt
				local np = D.pos + Vector3.new(0, D.vy * dt, 0)
				local hit = Workspace:Raycast(D.pos, np - D.pos - Vector3.new(0, 0.1, 0), acidRay)
				if hit or D.t > 2.5 then
					if hit then
						addPuddle(hit.Position)
					end
					D.p:Destroy()
					table.remove(drops, i)
				else
					D.pos = np
					local st = math.clamp(-D.vy / 30, 0, 1)
					D.p.CFrame = CFrame.new(np)
					D.p.Size = Vector3.new(D.s * (0.8 - 0.2 * st), D.s * (1 + 1.4 * st), D.s * (0.8 - 0.2 * st))
				end
			end
		end
		for i = #puddles, 1, -1 do
			local Pd = puddles[i]
			Pd.t += dt
			local spread = 1 - (1 - math.clamp(Pd.t / 0.25, 0, 1)) ^ 3
			local q = math.clamp((Pd.t - 0.9) / 0.7, 0, 1)
			local s = Pd.s * (0.4 + 0.6 * spread)
			Pd.p.CFrame = normalCF(Pd.pos + Vector3.new(0, 0.03, 0), Vector3.new(0, 1, 0))
			Pd.p.Size = Vector3.new(0.03, s, s * 0.85)
			Pd.p.Transparency = 0.2 + 0.8 * q
			if q >= 1 then
				Pd.p:Destroy()
				table.remove(puddles, i)
			end
		end
		-- fios: ondulam e cedem com o peso
		for _, S in ipairs(strands) do
			if S.a.Parent and S.b.Parent then
				local grow = math.clamp((t - 0.2) / 0.4, 0, 1)
				local w = S.w * grow * (1 - fade) * (1 + 0.15 * math.sin(t * 5 + S.ph))
				S.bm.Width0, S.bm.Width1 = w, w
				local p0, p1 = S.a.Position, S.b.Position
				local dist = (p1 - p0).Magnitude
				local sag = (0.35 + 0.25 * math.sin(t * 3 + S.ph)) * math.clamp(dist / 2, 0.4, 1.6) * (1 + fade * 2)
				S.a0.WorldCFrame = CFrame.fromMatrix(p0, Vector3.new(0, -1, 0), Vector3.new(1, 0, 0))
				S.a1.WorldCFrame = CFrame.fromMatrix(p1, Vector3.new(0, 1, 0), Vector3.new(1, 0, 0))
				S.bm.CurveSize0, S.bm.CurveSize1 = sag, sag
			end
		end
		-- tela
		if screen then
			local tick = pulse
			for _, E in ipairs(screen.edges) do
				local f = E[1]
				f.BackgroundTransparency = math.clamp(0.25 - 0.25 * tick + fade, 0, 1)
			end
			for _, Rn in ipairs(screen.runs) do
				Rn.t += dt
				local q = math.max(0, Rn.t)
				local L = math.min(Rn.len + q * Rn.sp, 0.45)
				Rn.f.Size = UDim2.new(Rn.f.Size.X.Scale, Rn.f.Size.X.Offset, L, 0)
				Rn.f.BackgroundTransparency = math.clamp(0.45 + 0.55 * fade, 0, 1)
				Rn.tip.BackgroundTransparency = math.clamp(0.35 + 0.65 * fade, 0, 1)
			end
			if cc then
				local k = (1 - fade) * math.clamp(t / 0.3, 0, 1)
				cc.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(226, 255, 196), 0.55 * k + 0.25 * tick)
				cc.Saturation = -0.12 * k
				cc.Contrast = 0.06 * k + 0.12 * tick
			end
		end
	end

	function fx.stop()
		-- o acido escorre e cai do corpo; as cavidades esfriam e somem; os fios arrebentam
		if stopping then
			return
		end
		stopping = true
		stopT = os.clock()
		for _ = 1, math.floor(2 + 3 * Q) do
			spawnDrop()
		end
		for _, D in ipairs(drops) do
			D.hang = math.min(D.hang, D.t + 0.1)
		end
		task.delay(1.0, function()
			fx.dead = true
			folder:Destroy()
			for _, S in ipairs(strands) do
				S.a0:Destroy()
				S.a1:Destroy()
			end
			if screen then
				screen.gui:Destroy()
			end
			if cc then
				cc:Destroy()
			end
		end)
	end
	-- limpeza imediata (personagem removido)
	function fx.destroy()
		fx.dead = true
		folder:Destroy()
		for _, S in ipairs(strands) do
			S.a0:Destroy()
			S.a1:Destroy()
		end
		if screen then
			screen.gui:Destroy()
		end
		if cc then
			cc:Destroy()
		end
	end
	return fx
end
builders.Burn = function(char, root, def)
	local att = Instance.new("Attachment")
	att.Name = "St_BurnFX"
	att.Parent = root
	emitter(att, {
		Texture = TEX.Flame, Color = ColorSequence.new(Color3.fromRGB(255, 220, 140), def.color), LightEmission = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0.2) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.3, 0.5), Speed = NumberRange.new(3, 6), Rate = 24, SpreadAngle = Vector2.new(25, 25),
		Acceleration = Vector3.new(0, 6, 0),
	})
	return { att = att }
end
-- Chama Azul (Combustao Azul do Vulcao): fogo azul-branco lambendo varias partes do corpo, nao so o tronco
builders.BlueBurn = function(char, root, def)
	local atts = {}
	-- 15/12: o criador mal via o fogo no proprio corpo: chamas maiores, mais partes, azul saturado e luz forte
	for _, n in ipairs({ "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "Head" }) do
		local p = char:FindFirstChild(n)
		if p and p:IsA("BasePart") then
			local att = Instance.new("Attachment")
			att.Name = "St_BlueBurnFX"
			att.Parent = p
			local big = n == "UpperTorso"
			local pe = emitter(att, {
				Texture = TEX.AuraFlame or TEX.Flame, LightEmission = def.le or 0.45, Brightness = 1.8, ZOffset = 0.4,
				Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, def.core or Color3.fromRGB(225, 245, 255)), ColorSequenceKeypoint.new(0.18, def.color), ColorSequenceKeypoint.new(0.65, Color3.fromRGB(40, 70, 235)), ColorSequenceKeypoint.new(1, def.dark) }),
				Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, if big then 1.6 else 1.0), NumberSequenceKeypoint.new(0.4, if big then 2.4 else 1.5), NumberSequenceKeypoint.new(1, 0.2) }),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.6, 0.25), NumberSequenceKeypoint.new(1, 1) }),
				Lifetime = NumberRange.new(0.3, 0.55), Speed = NumberRange.new(1, 3), Rate = if big then 26 else 12, SpreadAngle = Vector2.new(20, 20),
				Acceleration = Vector3.new(0, 9, 0), Rotation = NumberRange.new(-20, 20),
			})
			if TEX.AuraFlame then
				pe.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
				pe.FlipbookMode = Enum.ParticleFlipbookMode.Loop
				pe.FlipbookFramerate = NumberRange.new(22, 30)
				pe.FlipbookStartRandom = true
			end
			table.insert(atts, att)
		end
	end
	local lt = Instance.new("PointLight")
	lt.Color = def.color
	lt.Range = 16
	lt.Brightness = 3
	lt.Parent = root
	local fx = {}
	fx.destroy = function()
		for _, a in ipairs(atts) do
			a:Destroy()
		end
		lt:Destroy()
	end
	fx.stop = function()
		fx.dead = true
		lt:Destroy()
		for _, a in ipairs(atts) do
			for _, e in ipairs(a:GetChildren()) do
				e.Enabled = false
			end
		end
		task.delay(0.6, function()
			for _, a in ipairs(atts) do
				a:Destroy()
			end
		end)
	end
	return fx
end
builders.BlackFire = function(char, root, def)
	return builders.BlueBurn(char, root, def)
end
builders.Curse = function(char, root, def)
	local att = Instance.new("Attachment")
	att.Name = "St_CurseFX"
	att.Parent = root
	emitter(att, {
		Texture = TEX.Smoke, Color = ColorSequence.new(def.color, def.dark), LightEmission = 0, Size = ns(1.2, 2.6),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.6, 1), Speed = NumberRange.new(1, 3), Rate = 10, Rotation = NumberRange.new(0, 360),
	})
	return { att = att }
end

local live = {} -- [char][kind] = fx
local function serverNow()
	return Workspace:GetServerTimeNow()
end

-- HUD: chips pequenos acima da barra de vida (canto inferior esquerdo), so enquanto houver estado ativo
local gui = Instance.new("ScreenGui")
gui.Name = "StatusChips"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = 6
gui.Parent = lp:WaitForChild("PlayerGui")
local list = Instance.new("Frame")
list.BackgroundTransparency = 1
list.AnchorPoint = Vector2.new(0, 1)
list.Position = UDim2.new(0, 14, 1, -132)
list.Size = UDim2.fromOffset(240, 30)
list.Parent = gui
local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Horizontal
layout.Padding = UDim.new(0, 6)
layout.Parent = list
local chips = {}
local function chip(kind)
	local def = KINDS[kind]
	local f = Instance.new("Frame")
	f.Size = UDim2.fromOffset(104, 26)
	f.BackgroundColor3 = Color3.fromRGB(18, 14, 22)
	f.BackgroundTransparency = 0.25
	Instance.new("UICorner", f).CornerRadius = UDim.new(1, 0)
	local st = Instance.new("UIStroke")
	st.Color = def.color
	st.Thickness = 1.4
	st.Parent = f
	local dot = Instance.new("Frame")
	dot.Size = UDim2.fromOffset(10, 10)
	dot.Position = UDim2.new(0, 9, 0.5, -5)
	dot.BackgroundColor3 = def.color
	Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
	dot.Parent = f
	local tx = Instance.new("TextLabel")
	tx.BackgroundTransparency = 1
	tx.Position = UDim2.new(0, 24, 0, 0)
	tx.Size = UDim2.new(1, -30, 1, 0)
	tx.Font = Enum.Font.GothamBold
	tx.TextSize = 12
	tx.TextXAlignment = Enum.TextXAlignment.Left
	tx.TextColor3 = Color3.fromRGB(245, 245, 235)
	tx.Parent = f
	f.Parent = list
	return { f = f, tx = tx, dot = dot }
end

local acc = 0
local dying = {} -- efeitos em dissipacao (continuam animando ate o fim)
RunService.PreRender:Connect(function(dt)
	acc += dt
	local now = serverNow()
	for _, kinds in pairs(live) do
		for _, fx in pairs(kinds) do
			if fx.update then
				local ok, err = pcall(fx.update, dt)
				if not ok then
					warn("[StatusFX]", err)
					fx.update = nil
				end
			end
		end
	end
	for i = #dying, 1, -1 do
		local fx = dying[i]
		if fx.dead or not fx.update then
			table.remove(dying, i)
		else
			local ok = pcall(fx.update, dt)
			if not ok then
				table.remove(dying, i)
			end
		end
	end
	if acc < 0.15 then
		return
	end
	acc = 0
	local cam = Workspace.CurrentCamera
	local seen = {}
	for _, pl in ipairs(Players:GetPlayers()) do
		local char = pl.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root then
			seen[char] = true
			local close = cam == nil or (cam.CFrame.Position - root.Position).Magnitude < 220
			for kind, def in pairs(KINDS) do
				local untilT = tonumber(char:GetAttribute("St_" .. kind)) or 0
				local on = untilT > now and close
				live[char] = live[char] or {}
				local fx = live[char][kind]
				if on and not fx then
					local ok, res = pcall(builders[kind], char, root, def)
					if ok then
						live[char][kind] = res
					end
				elseif not on and fx and fx.stop then
					live[char][kind] = nil
					fx.stop()
					table.insert(dying, fx)
				elseif not on and fx then
					live[char][kind] = nil
					for _, e in ipairs(fx.att:GetChildren()) do
						if e:IsA("ParticleEmitter") then
							e.Enabled = false
						end
					end
					if fx.hl then
						fx.hl:Destroy()
					end
					task.delay(1, function()
						fx.att:Destroy()
					end)
				end
				if pl == lp then
					local left = untilT - now
					local c = chips[kind]
					if left > 0 then
						c = c or chip(kind)
						chips[kind] = c
						c.tx.Text = string.format("%s  %.1fs", def.label, left)
						c.dot.BackgroundTransparency = 0.2 + 0.3 * math.abs(math.sin(os.clock() * 5))
					elseif c then
						c.f:Destroy()
						chips[kind] = nil
					end
				end
			end
		end
	end
	for char, kinds in pairs(live) do
		if not seen[char] or not char.Parent then
			for _, fx in pairs(kinds) do
				if fx.destroy then
					fx.destroy()
				else
					if fx.att and fx.att.Parent then
						fx.att:Destroy()
					end
					if fx.folder then
						fx.folder:Destroy()
					end
				end
			end
			live[char] = nil
		end
	end
end)

-- barra de vida dos inimigos comuns: rastro branco que escorre ate o valor real (leitura clara de cada golpe)
local enemiesFolder = Workspace:WaitForChild("DreamcoreRPGEnemies", 30)
local lagState = {}
RunService.Heartbeat:Connect(function(dt)
	if not enemiesFolder then
		return
	end
	for _, m in ipairs(enemiesFolder:GetChildren()) do
		local root = m:FindFirstChild("HumanoidRootPart")
		local plate = root and root:FindFirstChild("EnemyPlate")
		local fill = plate and plate:FindFirstChild("Fill", true)
		local lag = plate and plate:FindFirstChild("Lag", true)
		if fill and lag then
			local target = fill.Size.X.Scale
			local st = lagState[m]
			if not st then
				st = { v = target, hold = 0 }
				lagState[m] = st
			end
			if target > st.v then
				st.v = target
			elseif target < st.v - 0.001 then
				st.hold += dt
				if st.hold > 0.35 then
					st.v = math.max(target, st.v - dt * 0.6)
				end
			else
				st.hold = 0
			end
			lag.Size = UDim2.fromScale(st.v, 1)
		end
	end
	for m in pairs(lagState) do
		if not m.Parent then
			lagState[m] = nil
		end
	end
end)
