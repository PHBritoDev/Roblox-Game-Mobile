--!nolint
-- FENDA DO ABISMO (Forma 6, Olho do Abismo) — reconstruida.
-- Uma entidade de outra dimensao manipula a estrutura do espaco: o ar se deforma, uma ruptura se abre (tunel com
-- profundidade real: paredes internas com o cosmos correndo para o fundo, borda serrilhada de energia branca/violeta),
-- e por ela atravessa um braco colossal no estilo "Anti-Spiral" (silhueta negra pura com contorno branco irregular;
-- malha propria feita no Blender com 21 ossos, animada aqui de forma procedural: cada dedo e cada articulacao tem
-- curva, atraso e tremor proprios). A mao abre os dedos um a um, manipula o espaco em volta do alvo (bolha de
-- refracao, linhas que se curvam), fecha devagar comprimindo o espaco e, no punho fechado, o espaco comprimido se
-- solta num impacto. Depois o espaco volta ao normal, a mao recua e a ruptura costura de volta.
-- A camera do jogador nao e tomada (so chacoalhos e FOV), para nao atrapalhar o controle.
return function(E)
	local FX = E.FX
	local V3, CF, rad, sin, cos, clamp, rand = E.V3, E.CF, E.rad, E.sin, E.cos, E.clamp, E.rand
	local own, castOf, cleanup = E.own, E.castOf, E.cleanup
	local part, every, emitter, ns, light = E.part, E.every, E.emitter, E.ns, E.light
	local rootOf, isMe, near, shake, sfx, fovKick = E.rootOf, E.isMe, E.near, E.shake, E.sfx, E.fovKick
	local SWING, BOOM, HIT, WHOOSH = E.SWING, E.BOOM, E.HIT, E.WHOOSH
	local VFXKit, TEX, Workspace = E.VFXKit, E.TEX, E.Workspace
	local AssetService = game:GetService("AssetService")
	local Lighting = game:GetService("Lighting")
	local RS = game:GetService("ReplicatedStorage")

	local W = Color3.new(1, 1, 1)
	local BLACK = Color3.new(0, 0, 0)
	local EDGE = Color3.fromRGB(245, 238, 255)
	local VIO = Color3.fromRGB(160, 100, 255)
	local VIO_D = Color3.fromRGB(80, 34, 170)
	local TUNNEL_TEX = "rbxassetid://102754125409764"
	local VEIL_TEX = "rbxassetid://89205182786838"
	local HAND_SCALE = 12

	local function lowQ()
		local ok, q = pcall(function()
			return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
		end)
		return ok and q > 0 and q <= 3
	end
	local function smooth(x)
		x = clamp(x, 0, 1)
		return x * x * (3 - 2 * x)
	end
	local function seg(t, a, b)
		return clamp((t - a) / (b - a), 0, 1)
	end
	local function backOut(x)
		x = clamp(x, 0, 1)
		local c1 = 1.4
		return 1 + (c1 + 1) * (x - 1) ^ 3 + c1 * (x - 1) ^ 2
	end
	local function hash(i)
		local x = math.sin(i * 127.1 + 311.7) * 43758.5453
		return x - math.floor(x)
	end

	-------------------------------------------------------------------------
	-- MAO (malha riggada propria) e pose procedural
	-------------------------------------------------------------------------
	local FINGERS = { "Index", "Middle", "Ring", "Pinky" }
	local JOINT = { 0.85, 1.0, 0.72 }
	local MAXA = { rad(78), rad(96), rad(72) }
	local SPREAD = { 1, 0.35, -0.4, -1 }

	local function makeHand(token)
		local lib = RS:FindFirstChild("FXModels")
		local tpl = lib and lib:FindFirstChild("AbyssHand")
		if not tpl then
			return nil
		end
		local m = tpl:Clone()
		local rp = m:FindFirstChild("RootPart")
		local body, hull = m:FindFirstChild("AbyssHand"), m:FindFirstChild("AbyssHandHull")
		if not rp or not body or not hull then
			m:Destroy()
			return nil
		end
		for _, mp in ipairs({ body, hull }) do
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = rp, mp
			w.Parent = mp
			mp.Anchored = false
			mp.CanCollide = false
			mp.CanQuery = false
			mp.CanTouch = false
			mp.CastShadow = false
		end
		-- silhueta negra pura (neon preto nao recebe luz) e casco invertido branco = contorno irregular
		body.Material = Enum.Material.Neon
		body.Color = BLACK
		hull.Material = Enum.Material.Neon
		hull.Color = EDGE
		m.PrimaryPart = rp
		m:PivotTo(CF(0, -4000, 0))
		m.Parent = VFXKit.folder()
		own(token, m)
		m:ScaleTo(HAND_SCALE)
		local H = { model = m, rp = rp, body = body, hull = hull, bones = {}, axis = {}, nrm = {} }
		local palmN = -rp.CFrame.UpVector
		for _, b in ipairs(m:GetDescendants()) do
			if b:IsA("Bone") then
				H.bones[b.Name] = b
				local wcf = b.WorldCFrame
				local f = wcf.UpVector
				local ax = f:Cross(palmN)
				H.axis[b.Name] = if ax.Magnitude > 1e-3 then wcf:VectorToObjectSpace(ax.Unit) else V3(1, 0, 0)
				H.nrm[b.Name] = wcf:VectorToObjectSpace(palmN)
			end
		end
		return H
	end

	-- P = { curl = { Index, Middle, Ring, Pinky, Thumb }, spread, thumbIn, flex, dev, roll, jit = fn(finger, joint) }
	local function poseHand(H, P)
		local B = H.bones
		for fi, f in ipairs(FINGERS) do
			local c = P.curl[f] or 0
			local sp = (P.spread or 0) * SPREAD[fi] * rad(10)
			for j = 1, 3 do
				local b = B[f .. j]
				if b then
					local ang = c * MAXA[j] * JOINT[j] + (if P.jit then P.jit(fi, j) else 0)
					local cf = CFrame.fromAxisAngle(H.axis[b.Name], ang)
					if j == 1 and sp ~= 0 then
						cf = CFrame.fromAxisAngle(H.nrm[b.Name], sp) * cf
					end
					b.Transform = cf
				end
			end
		end
		local tc = P.curl.Thumb or 0
		for j = 1, 3 do
			local b = B["Thumb" .. j]
			if b then
				local ang = tc * ({ rad(26), rad(48), rad(58) })[j] + (if P.jit then P.jit(5, j) else 0)
				local cf = CFrame.fromAxisAngle(H.axis[b.Name], ang)
				if j == 1 then
					cf = CFrame.fromAxisAngle(H.nrm[b.Name], (P.thumbIn or 0) * rad(28)) * cf
				end
				b.Transform = cf
			end
		end
		local wb = B.Wrist
		if wb then
			wb.Transform = CFrame.fromAxisAngle(H.axis.Wrist, P.flex or 0) * CFrame.fromAxisAngle(H.nrm.Wrist, P.dev or 0) * CFrame.Angles(0, P.roll or 0, 0)
		end
	end

	-- raiz da mao: origem ~ no pulso, dedos ao longo de F, palma voltada para Pn
	local function handFrame(wrist, F, Pn)
		local Y = -Pn
		local X = Y:Cross(F).Unit
		Y = F:Cross(X).Unit
		return CFrame.fromMatrix(wrist, X, Y, F)
	end

	-------------------------------------------------------------------------
	-- RUPTURA: tunel com profundidade (uma EditableMesh: paredes internas texturizadas com o cosmos correndo para o
	-- fundo + casca externa negra que esconde o braco por fora + tampa), borda serrilhada de energia
	-------------------------------------------------------------------------
	-- tunel raso (bacia) com tampa: a profundidade aparece pela abertura; o que fica atras e coberto pelo veu escuro
	local SIDES, RINGS, DEPTH = 30, 5, 9
	local function makeRift(token, O, F, U, HH, HW, low)
		local Sx = F:Cross(U).Unit
		U = Sx:Cross(F).Unit
		local R = { O = O, F = F, U = U, S = Sx, HH = HH, HW = HW, hA = 0, wA = 0, jitter = 0, scroll = 0, bulge = 0 }
		local jag = {}
		for i = 0, SIDES do
			local k = i % SIDES
			-- serrilhado irregular (mais agudo nas pontas de cima e de baixo, como um rasgo)
			jag[i] = 1 + (hash(k * 3.1) - 0.5) * 0.34 + (if k % 2 == 0 then 0.06 else -0.06)
		end
		R.jag = jag
		local ok = pcall(function()
			local em = AssetService:CreateEditableMesh({ FixedSize = true })
			R.em = em
			local vid, uvIn, uvOut = {}, {}, {}
			for k = 0, RINGS do
				vid[k], uvIn[k] = {}, {}
				for i = 0, SIDES do
					vid[k][i] = em:AddVertex(V3())
					uvIn[k][i] = em:AddUV(Vector2.new(i / SIDES * 2, k / RINGS * 1.5))
				end
			end
			local uvDark = em:AddUV(Vector2.new(0.02, 0.02))
			local cW = em:AddColor(W, 1)
			local cB = em:AddColor(BLACK, 1)
			local nIn = em:AddNormal(V3(0, 1, 0))
			R.vid, R.uvIn = vid, uvIn
			for k = 0, RINGS - 1 do
				for i = 0, SIDES - 1 do
					local a, b, c, d = vid[k][i], vid[k][i + 1], vid[k + 1][i + 1], vid[k + 1][i]
					local ua, ub, uc, ud = uvIn[k][i], uvIn[k][i + 1], uvIn[k + 1][i + 1], uvIn[k + 1][i]
					-- paredes internas (vistas de dentro)
					for _, tri in ipairs({ { a, b, c, ua, ub, uc }, { a, c, d, ua, uc, ud } }) do
						local f = em:AddTriangle(tri[1], tri[2], tri[3])
						em:SetFaceUVs(f, { tri[4], tri[5], tri[6] })
						em:SetFaceColors(f, { cW, cW, cW })
					end
					-- casca externa (vista de fora): preta
					for _, tri in ipairs({ { a, c, b }, { a, d, c } }) do
						local f = em:AddTriangle(tri[1], tri[2], tri[3])
						em:SetFaceUVs(f, { uvDark, uvDark, uvDark })
						em:SetFaceColors(f, { cB, cB, cB })
					end
				end
			end
			-- tampa do fundo (dos dois lados)
			local cap = em:AddVertex(V3())
			R.cap = cap
			for i = 0, SIDES - 1 do
				local a, b = vid[RINGS][i], vid[RINGS][i + 1]
				local f1 = em:AddTriangle(a, cap, b)
				em:SetFaceUVs(f1, { uvIn[RINGS][i], uvIn[RINGS][i], uvIn[RINGS][i + 1] })
				em:SetFaceColors(f1, { cW, cW, cW })
				local f2 = em:AddTriangle(a, b, cap)
				em:SetFaceUVs(f2, { uvDark, uvDark, uvDark })
				em:SetFaceColors(f2, { cB, cB, cB })
			end
			local mp = AssetService:CreateMeshPartAsync(Content.fromObject(em), { CollisionFidelity = Enum.CollisionFidelity.Box })
			mp.Anchored = true
			mp.CanCollide = false
			mp.CanQuery = false
			mp.CanTouch = false
			mp.CastShadow = false
			mp.Material = Enum.Material.Neon
			mp.Color = W
			mp.TextureContent = Content.fromUri(TUNNEL_TEX)
			mp.Parent = VFXKit.folder()
			own(token, mp)
			R.mesh = mp
		end)
		if not ok then
			-- reserva: placa negra com o vazio cosmico (sem profundidade)
			R.em = nil
			local p, labels = VFXKit.plane("AbyssRiftFallback", CFrame.fromMatrix(O, Sx, F), Vector2.new(1, 1), TEX.CosmicVoid or TEX.Glow, W, 1.4)
			own(token, p)
			R.fallback = { p = p, labels = labels }
		end
		-- borda: dois cordoes de energia (nucleo branco fino + brilho violeta largo) ligando os pontos do contorno
		local host = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CFrame.identity }))
		R.host = host
		R.att = {}
		for i = 0, SIDES - 1 do
			local a = Instance.new("Attachment")
			a.Parent = host
			R.att[i] = a
		end
		R.beams = {}
		local step = 1
		for i = 0, SIDES - 1, step do
			local a0, a1 = R.att[i], R.att[(i + step) % SIDES]
			for layer = 1, 2 do
				local bm = Instance.new("Beam")
				bm.Attachment0, bm.Attachment1 = a0, a1
				bm.Texture = if layer == 1 then TEX.Line or TEX.Glow else TEX.Glow
				bm.TextureMode = Enum.TextureMode.Stretch
				bm.LightEmission = 1
				bm.Brightness = if layer == 1 then 4 else 2.5
				bm.FaceCamera = true
				bm.Color = if layer == 1 then ColorSequence.new(W, EDGE) else ColorSequence.new(VIO, VIO_D)
				bm.Width0, bm.Width1 = 0, 0
				bm.Segments = 1
				bm.Parent = host
				table.insert(R.beams, { b = bm, layer = layer, i = i })
			end
		end
		-- profundidade: nebulosa e nucleo no fundo do tunel (so aparecem pela abertura)
		R.nebP, R.nebBB, R.nebImg = VFXKit.billboard("AbyssDeepNebula", O - F * DEPTH * 0.55, 1, TEX.Glow, VIO_D, 1.2)
		own(token, R.nebP)
		R.coreP, R.coreBB, R.coreImg = VFXKit.billboard("AbyssDeepCore", O - F * (DEPTH - 1.5), 1, TEX.Glow, Color3.fromRGB(190, 150, 255), 1.4)
		own(token, R.coreP)
		-- veu: nebulosa escura que vaza em volta da ruptura, atras dela (de lado esconde o braco que ainda esta "do outro lado")
		R.veilP, R.veilBB, R.veilImg = VFXKit.billboard("AbyssVeil", O - F * 14, 1, VEIL_TEX, W, 1)
		own(token, R.veilP)
		R.veilBB.LightInfluence = 0
		R.light = light(own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(O + F * 2) })), VIO, 40, 0)
		return R
	end

	-- atualiza forma (abertura hA/wA, tremor, inchaco quando o braco passa) e o fluxo do cosmos para o fundo
	local function updateRift(R, t, dt)
		local O, F, U, Sx = R.O, R.F, R.U, R.S
		R.scroll += dt * (0.18 + R.bulge * 0.5)
		local hA, wA = R.hA, R.wA
		local rimPts = {}
		for k = 0, RINGS do
			local kk = k / RINGS
			local d = DEPTH * kk ^ 1.15
			local sc = 1 - 0.62 * kk ^ 0.7
			for i = 0, SIDES do
				local th = i / SIDES * math.pi * 2
				local j = R.jag[i]
				local tremble = 1 + R.jitter * 0.07 * sin(t * 31 + i * 1.7 + k) + R.bulge * 0.12 * (1 - kk)
				local hv = cos(th) * R.HH * hA
				local wv = sin(th) * R.HW * wA
				local p = O - F * d + (U * hv + Sx * wv) * j * sc * tremble
				if k == 0 and i < SIDES then
					rimPts[i] = p
				end
				if R.em then
					R.em:SetPosition(R.vid[k][i], p)
					R.em:SetUV(R.uvIn[k][i], Vector2.new(i / SIDES * 2, kk * 1.5 - R.scroll))
				end
			end
		end
		if R.em then
			R.em:SetPosition(R.cap, O - F * (DEPTH + 2))
		end
		local open = math.min(hA, wA * 3)
		for i = 0, SIDES - 1 do
			R.att[i].WorldPosition = rimPts[i] + F * 0.15
		end
		for _, B in ipairs(R.beams) do
			local w = if B.layer == 1 then 0.6 + 0.4 * R.jitter else 4 + 2.5 * R.bulge
			local fl = 0.88 + 0.12 * sin(t * 17 + B.i * 2.3)
			B.b.Width0 = w * open * fl
			B.b.Width1 = w * open * fl
		end
		local deep = math.max(open, 0.001)
		local vs = (R.HH * 4.6) * math.min(1, math.max(hA, 0.05)) * (1 + 0.04 * sin(t * 1.3))
		R.veilBB.Size = UDim2.fromScale(vs, vs)
		R.veilImg.Rotation = t * 4
		R.veilImg.ImageTransparency = 1 - math.min(1, hA * 1.4)
		R.nebBB.Size = UDim2.fromScale(R.HW * 1.6 * deep, R.HH * 1.4 * deep)
		R.nebImg.ImageTransparency = 0.55
		R.coreBB.Size = UDim2.fromScale(R.HW * 0.45 * deep, R.HW * 0.45 * deep)
		R.coreImg.ImageTransparency = 0.35 + 0.15 * sin(t * 3)
		R.light.Brightness = 3 * open
		if R.fallback then
			local s = R.HH * 2 * hA
			R.fallback.p.Size = V3(math.max(0.1, R.HW * 2 * wA), 0.05, math.max(0.1, s))
		end
	end

	-------------------------------------------------------------------------
	-- DEFORMACAO DO ESPACO
	-------------------------------------------------------------------------
	-- onda de refracao: esfera de vidro (a engine refrata o que esta atras) + casca de campo de forca
	local function ripple(token, pos, r0, r1, dur, alpha)
		local g = own(token, part({ Shape = Enum.PartType.Ball, Size = V3(r0, r0, r0), CFrame = CF(pos), Material = Enum.Material.Glass,
			Color = Color3.fromRGB(200, 180, 255), Transparency = 0.6 }))
		local f = own(token, part({ Shape = Enum.PartType.Ball, Size = V3(r0, r0, r0), CFrame = CF(pos), Material = Enum.Material.ForceField,
			Color = VIO, Transparency = 0.55 }))
		every(token, dur, function(a)
			local s = r0 + (r1 - r0) * (1 - (1 - a) ^ 2.2)
			g.Size = V3(s, s, s)
			f.Size = V3(s * 1.01, s * 1.01, s * 1.01)
			g.Transparency = 1 - (1 - 0.55) * (alpha or 1) * (1 - a)
			f.Transparency = 0.55 + 0.45 * a
		end, function()
			g:Destroy()
			f:Destroy()
		end)
	end

	-- linhas do espaco: raios de luz finos em volta de um ponto que se curvam para ele (a geometria do mundo "dobra")
	local function bendLines(token, pos, F, n, radius, dur, inward)
		local host = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CFrame.identity }))
		local up = if math.abs(F.Y) > 0.9 then V3(1, 0, 0) else V3(0, 1, 0)
		local A = F:Cross(up).Unit
		local B2 = F:Cross(A).Unit
		local L = {}
		for i = 1, n do
			local th = i / n * math.pi * 2 + rand() * 0.3
			local dirv = A * cos(th) + B2 * sin(th)
			local a0 = Instance.new("Attachment")
			a0.Parent = host
			local a1 = Instance.new("Attachment")
			a1.Parent = host
			local bm = Instance.new("Beam")
			bm.Attachment0, bm.Attachment1 = a0, a1
			bm.Texture = TEX.Line or TEX.Glow
			bm.TextureMode = Enum.TextureMode.Stretch
			bm.LightEmission = 1
			bm.Brightness = 2.5
			bm.FaceCamera = true
			bm.Segments = 16
			bm.Color = ColorSequence.new(EDGE, VIO)
			bm.Parent = host
			L[i] = { b = bm, a0 = a0, a1 = a1, d = dirv, th = th, ph = rand() * 6 }
		end
		every(token, dur, function(a, _, t)
			local env = smooth(a / 0.2) * (1 - smooth((a - 0.75) / 0.25))
			for _, l in ipairs(L) do
				local r = radius * (if inward then 1 - 0.55 * a else 0.6 + 0.4 * a)
				local p0 = pos + l.d * r * 1.6
				local p1 = pos + l.d * r * 0.35
				l.a0.WorldPosition = p0
				l.a1.WorldPosition = p1
				-- curva lateral oscilante: a linha "entorta" como se o espaco fosse um tecido
				l.b.CurveSize0 = r * 0.5 * sin(t * 2.2 + l.ph)
				l.b.CurveSize1 = -r * 0.35 * cos(t * 1.7 + l.ph)
				local w = 0.12 * env
				l.b.Width0 = w
				l.b.Width1 = w * 0.3
				l.b.Transparency = NumberSequence.new(1 - env * 0.85, 1)
			end
		end, function()
			host:Destroy()
		end)
	end

	-- rachaduras no ar: linhas serrilhadas que crescem a partir do ponto, no plano da futura abertura
	local function airCracks(token, O, U, Sx, n, len, dur)
		local host = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CFrame.identity }))
		local C = {}
		for i = 1, n do
			local th = (i / n) * math.pi * 2 + (rand() - 0.5) * 0.5
			local dirv = (U * cos(th) * 1.7 + Sx * sin(th)).Unit
			local pts = { O }
			local p = O
			local segs = 4
			for s = 1, segs do
				local side = (U * -sin(th) + Sx * cos(th)) * (rand() - 0.5) * len * 0.25
				p = p + dirv * len / segs + side
				pts[#pts + 1] = p
			end
			local beams = {}
			for s = 1, segs do
				local a0 = Instance.new("Attachment")
				a0.WorldPosition = pts[s]
				a0.Parent = host
				local a1 = Instance.new("Attachment")
				a1.WorldPosition = pts[s]
				a1.Parent = host
				local bm = Instance.new("Beam")
				bm.Attachment0, bm.Attachment1 = a0, a1
				bm.Texture = TEX.Line or TEX.Glow
				bm.LightEmission = 1
				bm.Brightness = 4
				bm.FaceCamera = true
				bm.Width0, bm.Width1 = 0.25, 0.18
				bm.Color = ColorSequence.new(W, EDGE)
				bm.Parent = host
				beams[s] = { a1 = a1, from = pts[s], to = pts[s + 1], b = bm }
			end
			C[i] = { beams = beams, delay = rand() * 0.35 }
		end
		every(token, dur, function(a, _, t)
			for _, c in ipairs(C) do
				local g = clamp((t - c.delay) / (dur * 0.6), 0, 1) * #c.beams
				for s, B in ipairs(c.beams) do
					local k = clamp(g - (s - 1), 0, 1)
					B.a1.WorldPosition = B.from:Lerp(B.to, k)
					B.b.Width0 = 0.3 * (1 - a * 0.6)
					B.b.Width1 = 0.2 * (1 - a * 0.6)
				end
			end
		end, function()
			host:Destroy()
		end)
	end

	-- fragmentos da realidade: placas de vidro arrancadas em volta e sugadas para dentro da fenda
	local function shards(token, O, F, radius, n, dur, outward)
		for i = 1, n do
			local s = 0.8 + rand() * 2.2
			local p = own(token, part({ Size = V3(s, s * (0.5 + rand()), 0.08), Material = if i % 3 == 0 then Enum.Material.Neon else Enum.Material.Glass,
				Color = if i % 3 == 0 then EDGE else Color3.fromRGB(190, 170, 255), Transparency = if i % 3 == 0 then 0.1 else 0.35 }))
			local dirv = V3(rand() - 0.5, rand() - 0.5, rand() - 0.5).Unit
			local p0 = if outward then O else O + dirv * radius * (0.6 + rand() * 0.4)
			local p1 = if outward then O + dirv * radius * (0.8 + rand() * 0.6) else O - F * 6
			local spin = V3(rand() * 8, rand() * 8, rand() * 8)
			local dl = rand() * dur * 0.3
			every(token, dur, function(_, _, t)
				local k = clamp((t - dl) / (dur * 0.7), 0, 1)
				local e = if outward then 1 - (1 - k) ^ 3 else k * k
				p.CFrame = CF(p0:Lerp(p1, e)) * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
				local sc = if outward then 1 - k * 0.6 else 1 - k * 0.9
				p.Size = V3(s * sc, s * sc * 0.8, 0.08)
				p.Transparency = if k >= 1 then 1 else p.Transparency
			end, function()
				p:Destroy()
			end)
		end
	end

	-------------------------------------------------------------------------
	-- SEQUENCIA (um evento com toda a linha do tempo; o dano e o impacto vem do servidor)
	-------------------------------------------------------------------------
	FX["DimensionalAbyss:start"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		local O, F, Pn, wristF, hold = d.rift, d.F, d.P, d.wrist, d.hold
		if typeof(O) ~= "Vector3" or typeof(F) ~= "Vector3" or typeof(Pn) ~= "Vector3" then
			return
		end
		local T = d.T or {}
		local tOpen, tEmerge, emergeDur = T.open or 1, T.emerge or 2, T.emergeDur or 1.5
		local tFingers, tManip, tComp, tImpact = T.fingers or 2.9, T.manip or 3.6, T.compress or 5, T.impact or 6.2
		local tRetract, tClose, tEnd = T.retract or 7.3, T.close or 8.3, T.endT or 9.1
		task.delay(tEnd + 1.5, function()
			cleanup(token)
		end)
		local low = lowQ()
		local me = isMe(d)
		c.data.hold = hold
		c.data.target = d.target
		-- eixo longo do rasgo: perpendicular ao braco, o mais "em pe" possivel
		local U = (V3(0, 1, 0) - F * F.Y)
		U = if U.Magnitude > 0.05 then U.Unit else Pn
		local Sx = F:Cross(U).Unit

		-- 1) o espaco comeca a se deformar
		for i = 0, 2 do
			task.delay(i * 0.32, function()
				ripple(token, O, 3, 50 + i * 8, 1.1, 0.9)
			end)
		end
		bendLines(token, O, F, if low then 6 else 12, 26, tOpen + 0.6, true)
		airCracks(token, O, U, Sx, if low then 5 else 9, 20, tOpen)
		local sh = own(token, part({ Transparency = 1, Size = V3(30, 30, 30), CFrame = CF(O) }))
		local pull = emitter(sh, {
			Texture = TEX.Line or TEX.Spark, Color = ColorSequence.new(EDGE, VIO), Size = ns(0.5, 0.1), Lifetime = NumberRange.new(0.5, 0.8),
			Speed = NumberRange.new(-40, -26), LightEmission = 1, Brightness = 3, Shape = Enum.ParticleEmitterShape.Sphere,
			ShapeInOut = Enum.ParticleEmitterShapeInOut.InAndOut, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
			Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = NumberSequence.new(-3), Rate = if low then 18 else 50,
		})
		sfx(BOOM, O, 0.5, 0.28)
		sfx(WHOOSH, O, 0.7, 0.35)
		if me then
			fovKick(-4, 0.8, 0.3, 0.6)
		end

		-- 2) a ruptura se forma (do risco para o rasgo aberto)
		local R = makeRift(token, O, F, U, 17, 11, low)
		c.data.rift = R
		R.hA, R.wA = 0, 0
		local H = makeHand(token)
		c.data.hand = H
		task.delay(tOpen, function()
			shards(token, O, F, 28, if low then 8 else 20, 1.1, false)
			sfx(WHOOSH, O, 1, 0.45)
			sfx(SWING, O, 0.8, 0.4)
			shake(O, 1.2)
			if me then
				VFXKit.screenFlash(EDGE, 0.15, 0.2)
			end
		end)

		-- 3-11) linha do tempo da mao
		local Fz = F
		local wristIn = O - Fz * 30 -- a mao ainda do outro lado (as pontas dos dedos rente a abertura)
		local wristOut = wristF
		local wristRest = wristF - Fz * 2.5 + Pn * -2.0
		local fingersOrder = { "Pinky", "Ring", "Middle", "Index", "Thumb" }
		local ph = {}
		for i = 1, 5 do
			ph[i] = rand() * 6
		end
		local emerged = false
		every(token, tEnd, function(_, dt, t)
			-- abertura / fechamento da fenda
			if t < tOpen then
				R.hA, R.wA = 0.04 * seg(t, tOpen * 0.5, tOpen), 0.01
			elseif t < tClose then
				local k = seg(t, tOpen, tOpen + 1.0)
				R.hA = smooth(k / 0.6)
				R.wA = backOut(seg(k, 0.25, 1))
				R.jitter = 0.5 + 0.5 * seg(t, tEmerge, tEmerge + 0.4) * (1 - seg(t, tManip, tManip + 0.6))
			else
				local k = seg(t, tClose, tClose + 0.6)
				R.wA = 1 - smooth(k / 0.7)
				R.hA = 1 - smooth((k - 0.35) / 0.65)
				R.jitter = 0.3
			end
			-- o braco empurra as bordas ao atravessar
			R.bulge = math.max(0, 1 - math.abs(t - (tEmerge + emergeDur * 0.45)) / (emergeDur * 0.6)) + 0.6 * math.max(0, 1 - math.abs(t - (tRetract + 0.5)) / 0.6)
			updateRift(R, t, dt)
			pull.Rate = (if low then 18 else 50) * (if t < tOpen + 1.2 then 1 else 0.25) * (if t > tClose then 0 else 1)
			if not H then
				return
			end
			-- posicao/pose da mao
			local wrist, curl, spread, thumbIn, flex, dev, roll = wristIn, {}, 0, 0, 0, 0, 0
			local jit = nil
			if t < tEmerge then
				wrist = wristIn
				for _, f in ipairs(fingersOrder) do
					curl[f] = 0.75
				end
				flex = rad(-25)
			elseif t < tManip then
				-- manifestacao: atravessa a ruptura (ponta dos dedos primeiro), dedos abrem um a um
				local k = seg(t, tEmerge, tEmerge + emergeDur)
				local e = 1 - (1 - k) ^ 3
				wrist = wristIn:Lerp(wristOut, e)
				flex = rad(-25) * (1 - e) + rad(10) * e
				for i, f in ipairs(fingersOrder) do
					local o = seg(t, tFingers + (i - 1) * 0.11, tFingers + (i - 1) * 0.11 + 0.42)
					curl[f] = 0.75 - 0.72 * backOut(o)
				end
				spread = backOut(seg(t, tFingers + 0.2, tFingers + 0.8))
				thumbIn = -0.3 * spread
				if not emerged and k > 0.15 then
					emerged = true
					shake(O, 2)
					sfx(BOOM, O, 0.8, 0.42)
					sfx(WHOOSH, O, 0.9, 0.55)
					for i = 0, 1 do
						task.delay(i * 0.18, function()
							ripple(token, O + Fz * 3, 10, 48, 0.9, 0.8)
						end)
					end
					if me then
						fovKick(6, 0.25, 0.4, 0.8)
					end
				end
			elseif t < tComp then
				-- manipulacao: gestos delicados; indicador e polegar se aproximam (pinca), medio/anelar ondulam,
				-- o pulso gira como quem ajusta um mostrador
				local k = t - tManip
				wrist = wristOut + Pn * (1.2 * sin(k * 1.6)) + Fz * (1.0 * sin(k * 1.1))
				flex = rad(10) + rad(6) * sin(k * 1.9)
				roll = rad(14) * sin(k * 1.3)
				dev = rad(5) * sin(k * 0.9 + 1)
				local pinch = 0.5 + 0.5 * sin(k * 2.4 - 1.2)
				curl.Index = 0.12 + 0.32 * pinch
				curl.Thumb = 0.15 + 0.45 * pinch
				thumbIn = 0.4 * pinch
				curl.Middle = 0.14 + 0.16 * (0.5 + 0.5 * sin(k * 3.1 + 0.6))
				curl.Ring = 0.18 + 0.18 * (0.5 + 0.5 * sin(k * 2.7 + 1.7))
				curl.Pinky = 0.2 + 0.2 * (0.5 + 0.5 * sin(k * 2.3 + 2.6))
				spread = 0.7 + 0.3 * sin(k * 1.4)
			elseif t < tImpact + 0.15 then
				-- compressao: fecha progressivamente (mindinho primeiro), articulacoes em cascata, tensao crescente
				local k = seg(t, tComp, tImpact)
				wrist = wristOut + Fz * (-1.6 * smooth(k)) + Pn * (2.4 * smooth(k))
				flex = rad(10) + rad(14) * smooth(k)
				for i, f in ipairs(fingersOrder) do
					local o = smooth(seg(k, (i - 1) * 0.1, 0.62 + (i - 1) * 0.09))
					curl[f] = 0.2 + 0.85 * o
				end
				curl.Thumb = 0.3 + 0.7 * smooth(seg(k, 0.45, 1))
				thumbIn = 0.9 * smooth(seg(k, 0.3, 1))
				spread = 0.7 * (1 - smooth(k))
				local tension = k * k
				jit = function(fi, j)
					return tension * rad(2.5) * sin(t * 47 + fi * 1.9 + j * 0.7)
				end
			elseif t < tRetract then
				-- depois do impacto: recuo seco e repouso (dedos relaxam, movimentos independentes e sutis)
				local k = seg(t, tImpact + 0.15, tImpact + 1.0)
				local kick = math.exp(-(t - tImpact - 0.15) * 6)
				wrist = (wristOut + Fz * -1.6 + Pn * 2.4):Lerp(wristRest, smooth(k)) - Fz * 4.5 * kick
				flex = rad(24) * (1 - smooth(k)) + rad(4)
				for i, f in ipairs(fingersOrder) do
					curl[f] = 1.05 * (1 - smooth(k)) + (0.28 + 0.06 * sin(t * (1.3 + i * 0.17) + ph[i])) * smooth(k)
				end
				spread = 0.35 * smooth(k)
				roll = rad(4) * sin(t * 0.8)
			else
				-- recua para dentro da ruptura
				local k = seg(t, tRetract, tRetract + 1.0)
				local e = k * k * (3 - 2 * k)
				wrist = wristRest:Lerp(wristIn - Fz * 8, e)
				flex = rad(4) - rad(20) * e
				for i, f in ipairs(fingersOrder) do
					curl[f] = 0.3 + 0.35 * e + 0.05 * sin(t * 1.5 + ph[i])
				end
				spread = 0.35 * (1 - e)
			end
			curl.Thumb = curl.Thumb or curl.Index or 0.3
			H.rp.CFrame = handFrame(wrist, Fz, Pn)
			poseHand(H, { curl = curl, spread = spread, thumbIn = thumbIn, flex = flex, dev = dev, roll = roll, jit = jit })
		end, function()
			if H then
				H.model:Destroy()
			end
		end)

		-- 6-7) manipulacao do espaco em volta do alvo
		if typeof(hold) == "Vector3" then
			task.delay(tManip, function()
				local bubble = own(token, part({ Shape = Enum.PartType.Ball, Size = V3(1, 1, 1), CFrame = CF(hold), Material = Enum.Material.Glass,
					Color = Color3.fromRGB(210, 195, 255), Transparency = 0.8 }))
				local skin = own(token, part({ Shape = Enum.PartType.Ball, Size = V3(1, 1, 1), CFrame = CF(hold), Material = Enum.Material.ForceField,
					Color = VIO, Transparency = 0.2 }))
				c.data.bubble, c.data.skin = bubble, skin
				bendLines(token, hold, (hold - O).Unit, if low then 6 else 10, 9, tImpact - tManip, true)
				local hl
				local tm = c.data.target
				if typeof(tm) == "Instance" and tm.Parent then
					hl = own(token, Instance.new("Highlight"))
					hl.FillColor = BLACK
					hl.OutlineColor = EDGE
					hl.FillTransparency = 1
					hl.OutlineTransparency = 1
					hl.DepthMode = Enum.HighlightDepthMode.Occluded
					hl.Adornee = tm
					hl.Parent = VFXKit.folder()
				end
				local dh = own(token, part({ Transparency = 1, Size = V3(14, 2, 14), CFrame = CF(hold - V3(0, 4, 0)) }))
				local dust = emitter(dh, {
					Texture = TEX.Shard or TEX.Glow, Color = ColorSequence.new(Color3.fromRGB(210, 200, 230), VIO), Size = ns(0.6, 0.2),
					Lifetime = NumberRange.new(1.2, 1.8), Speed = NumberRange.new(2, 5), Acceleration = V3(0, 4, 0), Rotation = NumberRange.new(0, 360),
					RotSpeed = NumberRange.new(-120, 120), Rate = if low then 6 else 16, LightEmission = 0.4, Shape = Enum.ParticleEmitterShape.Box,
				})
				sfx(WHOOSH, hold, 0.6, 0.5)
				every(token, tImpact - tManip + 0.05, function(_, _, t)
					local kIn = smooth(t / 0.7)
					local kC = smooth(seg(t, tComp - tManip, tImpact - tManip))
					local s = (14 * kIn) * (1 - 0.75 * kC) + 0.5 + 0.6 * sin(t * 9) * kIn
					bubble.Size = V3(s, s, s)
					skin.Size = V3(s * 1.02, s * 1.02, s * 1.02)
					bubble.Transparency = 0.78 + 0.06 * sin(t * 5)
					skin.Transparency = 0.45 + 0.4 * (1 - kIn) + 0.1 * sin(t * 13)
					if hl then
						hl.FillTransparency = 1 - 0.75 * kC
						hl.OutlineTransparency = 1 - kIn
					end
					dust.Rate = (if low then 6 else 16) * (1 - kC)
				end)
				-- som da compressao
				task.delay(tComp - tManip, function()
					sfx(SWING, hold, 0.9, 0.35)
					sfx(WHOOSH, hold, 0.8, 0.3)
					if me then
						fovKick(-6, tImpact - tComp, 0.05, 0.3)
					end
				end)
			end)
		end

		-- 10-11) o espaco volta ao normal e a ruptura costura de volta
		task.delay(tRetract, function()
			sfx(WHOOSH, O, 0.8, 0.4)
		end)
		task.delay(tClose, function()
			airCracks(token, O, U, Sx, if low then 4 else 7, 6, 0.6)
			sfx(SWING, O, 0.7, 0.55)
		end)
		task.delay(tClose + 0.6, function()
			local fP, fBB, fImg = VFXKit.billboard("AbyssSeal", O, 1, TEX.Glow, EDGE, 4)
			own(token, fP)
			VFXKit.animate(fP, 0.5, function(k)
				local s = 18 * (1 - k) * smooth(k / 0.15)
				fBB.Size = UDim2.fromScale(s * 0.25, s)
				fImg.ImageTransparency = k
			end)
			ripple(token, O, 4, 22, 0.8, 0.6)
			sfx(BOOM, O, 0.5, 0.6)
		end)
	end

	-- impacto: o punho fecha e o espaco comprimido se solta
	FX["DimensionalAbyss:impact"] = function(d, token)
		local c = castOf(token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local low = lowQ()
		local me = isMe(d)
		if c.data.bubble then
			c.data.bubble:Destroy()
			c.data.bubble = nil
		end
		if c.data.skin then
			c.data.skin:Destroy()
			c.data.skin = nil
		end
		-- implosao (1 quadro) -> explosao branca/violeta
		local fP, fBB, fImg = VFXKit.billboard("AbyssImpactFlash", pos, 1, TEX.Glow, W, 6)
		own(token, fP)
		VFXKit.animate(fP, 0.7, function(k)
			local s = if k < 0.08 then 4 * (1 - k / 0.08) + 1 else 40 * (1 - (1 - (k - 0.08) / 0.92) ^ 3)
			fBB.Size = UDim2.fromScale(s, s)
			fImg.ImageTransparency = k ^ 1.5
		end)
		local core = own(token, part({ Shape = Enum.PartType.Ball, Size = V3(2, 2, 2), CFrame = CF(pos), Color = W }))
		every(token, 0.6, function(a)
			local s = 2 + 22 * (1 - (1 - a) ^ 3)
			core.Size = V3(s, s, s)
			core.Color = W:Lerp(VIO, a)
			core.Transparency = a ^ 0.7
		end, function()
			core:Destroy()
		end)
		for i = 1, 3 do
			task.delay((i - 1) * 0.07, function()
				local tilt = CFrame.Angles(rad(rand() * 70 - 35), rand() * 6, rad(rand() * 70 - 35))
				VFXKit.shockRing(pos, 26 + i * 10, if i == 2 then VIO else EDGE, 0.7, tilt)
			end)
		end
		ripple(token, pos, 4, 48, 1.3, 1)
		task.delay(0.25, function()
			ripple(token, pos, 4, 64, 1.8, 0.7)
		end)
		shards(token, pos, V3(0, 1, 0), 22, if low then 10 else 26, 1.2, true)
		-- linhas brancas radiais (a "trama" do espaco estalando)
		local host = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CFrame.identity }))
		local lines = {}
		for i = 1, (if low then 8 else 16) do
			local dirv = V3(rand() - 0.5, (rand() - 0.3) * 0.8, rand() - 0.5).Unit
			local a0 = Instance.new("Attachment")
			a0.WorldPosition = pos
			a0.Parent = host
			local a1 = Instance.new("Attachment")
			a1.Parent = host
			local bm = Instance.new("Beam")
			bm.Attachment0, bm.Attachment1 = a0, a1
			bm.Texture = TEX.Line or TEX.Glow
			bm.LightEmission = 1
			bm.Brightness = 5
			bm.FaceCamera = true
			bm.Color = ColorSequence.new(W, VIO)
			bm.Parent = host
			lines[i] = { a1 = a1, d = dirv, L = 14 + rand() * 16, b = bm }
		end
		every(token, 0.7, function(a)
			for _, l in ipairs(lines) do
				l.a1.WorldPosition = pos + l.d * l.L * (1 - (1 - a) ^ 3)
				l.b.Width0 = 0.6 * (1 - a)
				l.b.Width1 = 0.05
			end
		end, function()
			host:Destroy()
		end)
		local g = pos - V3(0, 4, 0)
		pcall(function()
			VFXKit.groundCrack(g, 12, EDGE, 2)
		end)
		-- o mundo perde a cor por um instante (o espaco "estala" e volta)
		if near(pos, 120) then
			local cc = Instance.new("ColorCorrectionEffect")
			cc.Name = "AbyssSnap"
			cc.Parent = Lighting
			own(token, cc)
			every(token, 0.9, function(a)
				local k = math.exp(-a * 5)
				cc.Saturation = -1 * k
				cc.Contrast = 0.5 * k
				cc.Brightness = 0.15 * k
			end, function()
				cc:Destroy()
			end)
		end
		shake(pos, 3)
		sfx(BOOM, pos, 1, 0.5)
		sfx(HIT, pos, 1, 0.55)
		sfx(BOOM, pos, 0.7, 0.32)
		if me then
			VFXKit.hitStop(0.12)
			VFXKit.screenFlash(W, 0.35, 0.25)
			fovKick(10, 0.08, 0.15, 0.7)
		end
	end
end
