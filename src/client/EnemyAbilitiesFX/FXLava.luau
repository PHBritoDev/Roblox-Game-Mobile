--!nolint
-- Vulcao (Area 2): Espinhos de Magma (E01) e Combustao Azul (E02). 15/12.
-- Espinhos: a forma e de BASALTO (pecas solidas, ponta quebrada, veios de magma que esfriam), nunca particula.
--   Aviso = a terra racha e brilha onde o espinho vai romper (fissura que corre do impacto ate o jogador).
-- Combustao Azul: chama azul-branca (mais quente que o laranja do mundo) com nucleo branco e borda indigo,
--   lambendo os ossos do corpo e o machado; pegadas deixam chama baixa e chao chamuscado.
return function(E)
	local FX, R, TEX, SFX = E.FX, E.R, E.TEX, E.SFX
	local sfx, shake, rootOf = E.sfx, E.shake, E.rootOf
	local own, castOf, cleanup, every = R.own, R.castOf, R.cleanup, R.every
	local part, ellipsoid, emitter, ns, light = R.part, R.ellipsoid, R.emitter, R.ns, R.light
	local smooth, backOut = R.smooth, R.backOut
	local V3, CF = Vector3.new, CFrame.new
	local rad, clamp, rand = math.rad, math.clamp, math.random
	local TAU = math.pi * 2
	local Workspace = game:GetService("Workspace")
	local RunService = game:GetService("RunService")

	local BASALT = Color3.fromRGB(38, 30, 28)
	local BASALT2 = Color3.fromRGB(58, 44, 38)
	local MAGMA_W = Color3.fromRGB(255, 236, 170)
	local MAGMA = Color3.fromRGB(255, 120, 24)
	local MAGMA_D = Color3.fromRGB(120, 22, 6)
	local ASH = Color3.fromRGB(70, 60, 56)

	local B_CORE = Color3.fromRGB(235, 250, 255)
	local B_MID = Color3.fromRGB(90, 170, 255)
	local B_EDGE = Color3.fromRGB(46, 40, 190)

	local function flat(v)
		return V3(v.X, 0, v.Z)
	end
	local function unit(v, fb)
		return if v.Magnitude > 1e-3 then v.Unit else fb
	end
	local function now()
		return Workspace:GetServerTimeNow()
	end
	local function after(t, fn)
		task.delay(math.max(0, t), fn)
	end
	local function cs(...)
		local a = { ... }
		if #a == 1 then
			return ColorSequence.new(a[1])
		end
		local k = {}
		for i, c in ipairs(a) do
			table.insert(k, ColorSequenceKeypoint.new((i - 1) / (#a - 1), c))
		end
		return ColorSequence.new(k)
	end
	local function anchor(token, pos)
		return own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(pos) }))
	end

	-- detritos balisticos simples (pedras/gotas): uma tarefa para todos
	local function debris(token, origin, n, opts)
		local items = {}
		for i = 1, n do
			local s = (opts.size or 0.6) * (0.6 + rand() * 0.8)
			local props = {
				Size = V3(s, s * (0.6 + rand() * 0.6), s * (0.7 + rand() * 0.5)), Color = opts.color or BASALT,
				Material = opts.material or Enum.Material.Basalt, CFrame = CF(origin),
				-- pedras quebradas (cunhas e blocos), nunca cubos iguais
				Shape = if opts.drop then nil else ({ Enum.PartType.Block, Enum.PartType.Wedge, Enum.PartType.CornerWedge })[rand(1, 3)],
			}
			-- gotas de lava sao arredondadas e esticadas; pedras sao blocos quebrados
			local p = own(token, if opts.drop then (ellipsoid(props)) else part(props))
			local a = rand() * TAU
			local sp = (opts.speed or 18) * (0.6 + rand() * 0.6)
			local up = (opts.up or 22) * (0.7 + rand() * 0.6)
			local dir = opts.dir
			local h = V3(math.cos(a), 0, math.sin(a))
			if dir then
				h = (h * 0.6 + dir * 0.8).Unit
			end
			table.insert(items, { p = p, v = h * sp + V3(0, up, 0), spin = V3(rand() * 9, rand() * 9, rand() * 9), r = CFrame.Angles(rand() * 6, rand() * 6, 0) })
		end
		local life = opts.life or 0.9
		every(token, life, function(a, dt)
			for _, it in ipairs(items) do
				it.v += V3(0, -70 * dt, 0)
				local pos = it.p.Position + it.v * dt
				it.r *= CFrame.Angles(it.spin.X * dt, it.spin.Y * dt, it.spin.Z * dt)
				it.p.CFrame = CF(pos) * it.r
				if a > 0.65 then
					it.p.Transparency = (a - 0.65) / 0.35
				end
			end
		end, function()
			for _, it in ipairs(items) do
				it.p:Destroy()
			end
		end)
	end

	-- =====================================================================================
	-- ESPINHO DE BASALTO: tres gomos torcidos + ponta em cunha quebrada, veios de magma nas juntas,
	-- placas de chao levantadas na base e fenda incandescente embaixo. Rompe com sobressalto, esfria e desmorona.
	-- =====================================================================================
	local function spike(token, base, h, w, lean, life, big)
		local detail = R.detail(base)
		local up = (V3(0, 1, 0) + lean).Unit
		local yaw = rand() * TAU
		local axis = CFrame.lookAt(base, base + up) * CFrame.Angles(-math.pi / 2, 0, 0) * CFrame.Angles(0, yaw, 0) -- Y local = eixo
		local pieces = {} -- { p, rel }
		local veins = {}
		-- piramide de 4 cunhas de canto (apice no eixo): ponta afiada de verdade, faces irregulares
		local function pyramid(rel0, ph, a, col)
			for q = 0, 3 do
				local aa = a * (0.85 + rand() * 0.3)
				local p = own(token, part({ Size = V3(aa, ph, aa), Color = if q % 2 == 0 then col else BASALT2, Material = Enum.Material.Basalt,
					Shape = Enum.PartType.CornerWedge }))
				table.insert(pieces, { p = p, rel = rel0 * CF(0, ph * 0.5, 0) * CFrame.Angles(0, q * math.pi / 2, 0) * CF(-aa * 0.5, 0, aa * 0.5) })
			end
			-- veios de magma subindo por duas arestas (finos; o brilho fica no Neon)
			for q = 0, (if detail > 0.5 then 1 else 0) do
				local ang = q * math.pi + math.pi / 4
				local base0 = V3(math.cos(ang), 0, math.sin(ang)) * a * 1.47
				local tip = V3(0, ph * (0.55 + rand() * 0.25), 0)
				local mid = base0:Lerp(tip, 0.5)
				local len = (tip - base0).Magnitude
				local vt = math.max(0.16, a * 0.14)
				local v = own(token, part({ Size = V3(vt, vt, len), Color = MAGMA, Material = Enum.Material.Neon }))
				table.insert(pieces, { p = v, rel = rel0 * CFrame.lookAt(mid, tip) })
				table.insert(veins, v)
			end
		end
		pyramid(CF(), h, w * 0.5, BASALT)
		-- lascas secundarias inclinadas para fora: silhueta de aglomerado, nao um cone isolado
		local nSide = if big then 3 else (if detail > 0.5 then 2 else 1)
		for i = 1, nSide do
			local ang = (i / nSide) * TAU + rand() * 0.8
			local off = V3(math.cos(ang), 0, math.sin(ang)) * w * 0.45
			pyramid(CF(off) * CFrame.fromAxisAngle(V3(math.sin(ang), 0, -math.cos(ang)), rad(22 + rand() * 18)), h * (0.4 + rand() * 0.22), w * 0.28, BASALT)
		end
		-- placas de chao levantadas (o espinho rompeu a crosta)
		local slabs = {}
		local ns_ = if big then 6 else (if detail > 0.5 then 4 else 3)
		for i = 1, ns_ do
			local a = (i / ns_) * TAU + rand() * 0.5
			local s = w * (0.7 + rand() * 0.5)
			local p = own(token, part({ Size = V3(s, 0.35, s * 0.7), Color = ASH, Material = Enum.Material.Slate }))
			local d = w * 0.75 + s * 0.3
			local cfg = CF(base + V3(math.cos(a) * d, 0.05, math.sin(a) * d)) * CFrame.Angles(0, -a, 0) * CFrame.Angles(0, 0, rad(-(18 + rand() * 22)))
			p.CFrame = cfg - V3(0, 0.5, 0)
			table.insert(slabs, { p = p, cf = cfg })
		end
		local glow = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.08, w * 1.7, w * 1.7), Color = MAGMA, Material = Enum.Material.Neon,
			Transparency = 1, CFrame = CF(base + V3(0, 0.04, 0)) * CFrame.Angles(0, 0, math.pi / 2) }))
		local at = anchor(token, base + V3(0, 0.6, 0))
		local lt = light(at, MAGMA, if big then 22 else 14, 0)
		-- estouro: faiscas, fumaca escura, respingos de lava
		local sparks = emitter(at, {
			Texture = TEX.Spark, Color = cs(MAGMA_W, MAGMA), Size = ns(0.5, 0), Lifetime = NumberRange.new(0.3, 0.6),
			Speed = NumberRange.new(18, 34), SpreadAngle = Vector2.new(28, 28), Acceleration = V3(0, -40, 0), Drag = 2, Brightness = 3,
			EmissionDirection = Enum.NormalId.Top,
		})
		local smoke = emitter(at, {
			Texture = TEX.Smoke, Color = cs(Color3.fromRGB(60, 46, 40), Color3.fromRGB(26, 22, 22)), LightEmission = 0, Size = ns(w * 1.2, w * 3),
			Transparency = ns(0.35, 1), Lifetime = NumberRange.new(0.8, 1.3), Speed = NumberRange.new(4, 9), SpreadAngle = Vector2.new(50, 50),
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40), Drag = 3, EmissionDirection = Enum.NormalId.Top,
		})
		sparks:Emit(math.floor((if big then 26 else 14) * detail))
		smoke:Emit(if big then 6 else 3)
		if detail > 0.4 then
			debris(token, base + V3(0, 0.5, 0), if big then 6 else 3, { color = MAGMA, material = Enum.Material.Neon, size = 0.35, speed = 12, up = 26, life = 0.8, drop = true })
		end
		sfx(SFX.HeavyImpact, base, if big then 0.75 else 0.4, if big then 0.62 else 0.85 + rand() * 0.1)
		-- animacao: rompe (0.11 s com sobressalto), esfria, desmorona afundando
		local riseT, crumbleT = 0.11, 0.4
		local parts, cfs = {}, {}
		every(token, life, function(a, dt, t)
			local k
			if t < riseT then
				k = backOut(t / riseT)
			elseif t > life - crumbleT then
				k = 1 - smooth((t - (life - crumbleT)) / crumbleT)
			else
				k = 1
			end
			local sink = (1 - k) * h
			local origin = axis * CF(0, -sink, 0)
			table.clear(parts)
			table.clear(cfs)
			for _, pc in ipairs(pieces) do
				table.insert(parts, pc.p)
				table.insert(cfs, origin * pc.rel)
			end
			for _, s in ipairs(slabs) do
				table.insert(parts, s.p)
				table.insert(cfs, s.cf * CF(0, -0.5 * (1 - math.min(1, t / riseT)), 0))
			end
			Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			-- esfriamento: branco-amarelo -> laranja -> vermelho escuro
			local cool = clamp((t - riseT) / (life * 0.8), 0, 1)
			local vc = if cool < 0.4 then MAGMA_W:Lerp(MAGMA, cool / 0.4) else MAGMA:Lerp(MAGMA_D, (cool - 0.4) / 0.6)
			for _, v in ipairs(veins) do
				v.Color = vc
			end
			glow.Transparency = 1
			glow.Color = vc
			lt.Brightness = (if t < 0.12 then 6 else 3) * (1 - cool)
			if t > life - crumbleT then
				local c = (t - (life - crumbleT)) / crumbleT
				for _, s in ipairs(slabs) do
					s.p.Transparency = c
				end
			end
		end, function()
			for _, pc in ipairs(pieces) do
				pc.p:Destroy()
			end
			for _, s in ipairs(slabs) do
				s.p:Destroy()
			end
			glow:Destroy()
			at:Destroy()
		end)
		after(life - crumbleT, function()
			if R.casts[token] then
				debris(token, base + V3(0, h * 0.4, 0), if big then 5 else 2, { size = w * 0.35, speed = 8, up = 8, life = 0.6 })
			end
		end)
	end

	-- fissura incandescente entre dois pontos do chao (o magma correndo por baixo da terra)
	local function fissure(token, a, b, width, grow, hold)
		-- 15/12: criador proibiu cores no chao nos impactos (fendas neon desligadas em todos os inimigos)
		if true then
			return
		end
		local mid = (a + b) * 0.5
		local len = flat(b - a).Magnitude
		if len < 0.2 then
			return
		end
		local cfr = CFrame.lookAt(mid, mid + flat(b - a)) * CFrame.Angles(0, 0, rad(rand(-4, 4)))
		local core = own(token, part({ Size = V3(width, 0.1, 0.01), Color = MAGMA_W, Material = Enum.Material.Neon, CFrame = cfr + V3(0, 0.06, 0) }))
		local edge = own(token, part({ Size = V3(width * 3.2, 0.06, 0.01), Color = MAGMA, Material = Enum.Material.Neon, Transparency = 0.45,
			CFrame = cfr + V3(0, 0.04, 0) }))
		every(token, grow + hold, function(_, _, t)
			local g = smooth(t / grow)
			local l = math.max(0.01, len * g)
			local c = a + flat(b - a) * (g * 0.5) + V3(0, mid.Y - a.Y, 0) * g
			local cf = CFrame.lookAt(c, c + flat(b - a))
			core.Size = V3(width * (0.8 + 0.4 * math.sin(t * 30)), 0.1, l)
			edge.Size = V3(width * 3.2, 0.06, l)
			core.CFrame = cf + V3(0, 0.06, 0)
			edge.CFrame = cf + V3(0, 0.04, 0)
			if t > grow + hold - 0.3 then
				local f = (t - (grow + hold - 0.3)) / 0.3
				core.Transparency = f
				edge.Transparency = 0.45 + 0.55 * f
			end
		end, function()
			core:Destroy()
			edge:Destroy()
		end)
	end

	-- aviso no ponto: crosta estufa, brasas espirram, brilho que pulsa cada vez mais rapido
	local function warnSpot(token, pos, r, dur)
		local glow = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.06, r * 2, r * 2), Color = MAGMA, Material = Enum.Material.Neon,
			Transparency = 1, CFrame = CF(pos + V3(0, 0.05, 0)) * CFrame.Angles(0, 0, math.pi / 2) }))
		-- rachadura incandescente (textura de fenda que brilha, sem luz da cena) girada ao acaso
		local plate = own(token, part({ Transparency = 1, Size = V3(r * 2.6, 0.05, r * 2.6), CFrame = CF(pos + V3(0, 0.08, 0)) * CFrame.Angles(0, rand() * TAU, 0) }))
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Top
		sg.LightInfluence = 0
		sg.Brightness = 3
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 40
		sg.Parent = plate
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromScale(1, 1)
		img.Image = TEX.Crack
		img.ImageColor3 = MAGMA
		img.ImageTransparency = 1
		img.Parent = sg
		local at = anchor(token, pos + V3(0, 0.2, 0))
		local spurt = emitter(at, {
			Texture = TEX.Spark, Color = cs(MAGMA_W, MAGMA), Size = ns(0.3, 0), Lifetime = NumberRange.new(0.25, 0.45),
			Speed = NumberRange.new(6, 14), SpreadAngle = Vector2.new(20, 20), Acceleration = V3(0, -30, 0), Brightness = 2,
			EmissionDirection = Enum.NormalId.Top, Rate = 12,
		})
		local haze = emitter(at, {
			Texture = TEX.Smoke, Color = cs(Color3.fromRGB(90, 60, 50)), LightEmission = 0, Size = ns(r * 0.8, r * 1.8), Transparency = ns(0.6, 1),
			Lifetime = NumberRange.new(0.6, 0.9), Speed = NumberRange.new(2, 4), EmissionDirection = Enum.NormalId.Top, Rate = 6,
			Rotation = NumberRange.new(0, 360),
		})
		every(token, dur, function(a, _, t)
			local pulse = 0.5 + 0.5 * math.sin(t * (10 + 30 * a))
			glow.Transparency = 1
			img.ImageTransparency = 1
			img.ImageColor3 = MAGMA:Lerp(MAGMA_W, a * pulse)
			glow.Size = V3(0.06, r * 2 * (0.6 + 0.4 * a), r * 2 * (0.6 + 0.4 * a))
			spurt.Rate = 12 + 50 * a
		end, function()
			glow:Destroy()
			plate:Destroy()
			spurt.Enabled = false
			haze.Enabled = false
			task.delay(0.5, function()
				at:Destroy()
			end)
		end)
	end

	local function weaponOf(model)
		local vis = typeof(model) == "Instance" and model:FindFirstChild("SkinVisual")
		if not vis then
			return nil
		end
		for _, d in ipairs(vis:GetChildren()) do
			if d:IsA("BasePart") and d:FindFirstChild("BladeTip") then
				return d
			end
		end
		return nil
	end

	FX["MagmaSpikes:raise"] = function(d, token)
		local w = weaponOf(d.enemy)
		if not w then
			return
		end
		local tip = w:FindFirstChild("BladeTip")
		local em = own(token, emitter(tip, {
			Texture = TEX.Spark, Color = cs(MAGMA_W, MAGMA), Size = ns(0.35, 0), Lifetime = NumberRange.new(0.2, 0.4), Speed = NumberRange.new(2, 6),
			SpreadAngle = Vector2.new(180, 180), Acceleration = V3(0, 10, 0), Rate = 40, Brightness = 2,
		}))
		local lt = own(token, light(tip, MAGMA, 10, 0))
		every(token, d.dur or 0.6, function(a)
			lt.Brightness = 3 * a
		end, function()
			em.Enabled = false
			lt:Destroy()
		end)
	end

	FX["MagmaSpikes:slam"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		c.maxLife = 6
		local pos, dir = d.pos, d.dir or V3(0, 0, -1)
		shake(pos, 0.55)
		sfx(SFX.HeavyImpact, pos, 0.8, 0.7)
		local at = anchor(token, pos + V3(0, 0.4, 0))
		local dust = emitter(at, {
			Texture = TEX.Smoke, Color = cs(Color3.fromRGB(110, 90, 80), Color3.fromRGB(50, 40, 36)), LightEmission = 0, Size = ns(2, 5),
			Transparency = ns(0.3, 1), Lifetime = NumberRange.new(0.7, 1.1), Speed = NumberRange.new(10, 18), SpreadAngle = Vector2.new(85, 85),
			Drag = 5, Rotation = NumberRange.new(0, 360), EmissionDirection = Enum.NormalId.Top,
		})
		dust:Emit(math.floor(10 * R.detail(pos)))
		debris(token, pos + V3(0, 0.6, 0), 5, { size = 0.8, speed = 14, up = 20, life = 0.85 })
		-- estrela de rachaduras no ponto de impacto
		for i = 1, 5 do
			local a = (i / 5) * TAU + rand() * 0.6
			fissure(token, pos, pos + V3(math.cos(a), 0, math.sin(a)) * (2 + rand() * 1.6), 0.22, 0.08, 1.2)
		end
		every(token, 2.4, function() end, function()
			at:Destroy()
		end)
	end

	FX["MagmaSpikes:line"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		c.maxLife = 8
		local t0 = d.t0 or now()
		local prev = d.from
		for i, s in ipairs(d.spikes or {}) do
			local a, b = prev, s.pos
			prev = s.pos
			local w = s.w or (1.35 + i * 0.06)
			local k = w / 1.4
			after(t0 + s.warn - now(), function()
				if not R.casts[token] then
					return
				end
				fissure(token, a, b, 0.32 * k, 0.12, s.erupt - s.warn + 1.6)
				warnSpot(token, b, 1.9 * k, s.erupt - s.warn)
			end)
			after(t0 + s.erupt - now(), function()
				if not R.casts[token] then
					return
				end
				local lean = (d.dir or V3()) * 0.18 + V3(rand() - 0.5, 0, rand() - 0.5) * 0.25
				spike(token, s.pos, s.h, w, lean, 2.1, k > 1.8)
				shake(s.pos, 0.22 * math.min(k, 2.5))
			end)
		end
		after(6, function()
			cleanup(token)
		end)
	end

	FX["MagmaSpikes:mark"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		c.maxLife = 8
		local pos = d.pos
		local t0 = d.t0 or now()
		local warnT = d.warn or 0.7
		local k = d.k or 1
		-- estrela de fissuras sob o jogador, crescendo durante o aviso
		for i = 1, 6 do
			local a = (i / 6) * TAU + rand() * 0.4
			fissure(token, pos, pos + V3(math.cos(a), 0, math.sin(a)) * (3.2 + rand() * 1.2) * k, 0.3 * k, warnT * 0.6, warnT * 0.4 + 1.4)
		end
		warnSpot(token, pos, 3.4 * k, warnT)
		after(t0 + d.at - now(), function()
			if not R.casts[token] then
				return
			end
			local h = d.h or 7.5
			spike(token, pos, h, 2.7 * k, V3(), 2.4, true)
			for i = 1, 4 do
				local a = (i / 4) * TAU + rand() * 0.5
				local off = V3(math.cos(a), 0, math.sin(a))
				spike(token, pos + off * 2.4 * k, h * (0.5 + rand() * 0.15), 1.4 * k, off * 0.45, 2.2, false)
			end
			shake(pos, 0.9)
		end)
		after(6, function()
			cleanup(token)
		end)
	end

	-- =====================================================================================
	-- COMBUSTAO AZUL
	-- =====================================================================================
	local function bonesOf(model)
		local vis = typeof(model) == "Instance" and model:FindFirstChild("SkinVisual")
		if not vis then
			return nil
		end
		local out = {}
		for _, n in ipairs({ "Head", "UpperTorso", "RightUpperArm", "LeftUpperArm", "RightLowerArm", "LeftLowerArm", "RightHand", "LeftHand", "RightUpperLeg", "LeftUpperLeg" }) do
			local b = vis:FindFirstChild(n, true)
			if b and b:IsA("Attachment") then -- Bone herda de Attachment
				out[n] = b
			end
		end
		return out
	end

	local function blueFlame(parent, size, rate, extra)
		local props = {
			-- nucleo branco so no nascimento; o corpo da chama e azul saturado e a ponta indigo (LightEmission menor:
			-- somar luz sobre o ceu laranja estourava para branco no teste do Studio)
			Texture = TEX.AuraFlame or TEX.Flame,
			Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, B_CORE), ColorSequenceKeypoint.new(0.18, B_MID), ColorSequenceKeypoint.new(0.65, Color3.fromRGB(40, 70, 235)), ColorSequenceKeypoint.new(1, B_EDGE) }),
			Size = ns(size * 0.7, size * 1.25, size * 0.2), Transparency = ns(0.05, 0.25, 1),
			Lifetime = NumberRange.new(0.3, 0.55), Speed = NumberRange.new(1, 3), Acceleration = V3(0, 10, 0), Rate = rate, Brightness = 1.8,
			Rotation = NumberRange.new(-20, 20), LightEmission = 0.45, ZOffset = 0.3,
		}
		for k, v in pairs(extra or {}) do
			props[k] = v
		end
		local pe = emitter(parent, props)
		if TEX.AuraFlame then
			pe.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
			pe.FlipbookMode = Enum.ParticleFlipbookMode.Loop
			pe.FlipbookFramerate = NumberRange.new(22, 30)
			pe.FlipbookStartRandom = true
		end
		return pe
	end

	FX["BlueCombustion:charge"] = function(d, token)
		local root = rootOf(d.enemy)
		if not root then
			return
		end
		local bones = bonesOf(d.enemy) or {}
		local chest = bones.UpperTorso
		local center = if chest then chest.WorldPosition else root.Position + V3(0, 2, 0)
		local dur = d.dur or 0.6
		-- faiscas sugadas para o peito (o calor se concentra antes de virar azul)
		local streaks = {}
		local n = math.floor(12 * R.detail(center))
		for i = 1, n do
			local a = rand() * TAU
			local from = center + V3(math.cos(a) * 7, rand() * 5 - 2.5, math.sin(a) * 7)
			local p = own(token, part({ Size = V3(0.12, 0.12, 1.6), Color = if i % 3 == 0 then B_CORE else MAGMA, Material = Enum.Material.Neon }))
			table.insert(streaks, { p = p, from = from, delay = rand() * 0.25 })
		end
		local core = own(token, (ellipsoid({ Size = V3(0.5, 0.5, 0.5), Color = MAGMA_W, Material = Enum.Material.Neon, Transparency = 0.2, CFrame = CF(center) })))
		local lt = own(token, light(core, MAGMA, 16, 0))
		every(token, dur, function(a)
			local c = if chest and chest.Parent then chest.WorldPosition else center
			for _, s in ipairs(streaks) do
				local k = clamp((a - s.delay) / (1 - s.delay), 0, 1)
				k = k * k
				local p = s.from:Lerp(c, k)
				s.p.CFrame = CFrame.lookAt(p, c)
				s.p.Transparency = if k >= 0.98 then 1 else 0.1
			end
			local col = MAGMA:Lerp(B_MID, smooth(a))
			core.CFrame = CF(c)
			core.Size = V3(1, 1, 1) * (0.5 + 1.2 * a)
			core.Color = MAGMA_W:Lerp(B_CORE, a)
			lt.Color = col
			lt.Brightness = 4 * a
		end, function()
			for _, s in ipairs(streaks) do
				s.p:Destroy()
			end
			core:Destroy()
		end)
	end

	FX["BlueCombustion:ignite"] = function(d, token)
		local root = rootOf(d.enemy)
		if not root then
			return
		end
		local c = castOf(token)
		c.keep = true
		local bones = bonesOf(d.enemy) or {}
		local center = if bones.UpperTorso then bones.UpperTorso.WorldPosition else root.Position + V3(0, 2, 0)
		local gpos = V3(root.Position.X, E.groundY(root.Position), root.Position.Z)
		local r = d.r or 7
		shake(center, 0.6)
		sfx(SFX.HeavyImpact, center, 0.8, 1.25)
		-- clarao de contato (2-3 quadros) e onda de chama rasteira correndo para fora
		local flash = own(token, (ellipsoid({ Size = V3(1, 1, 1), Color = B_CORE, Material = Enum.Material.Neon, CFrame = CF(center) })))
		local tongues = {}
		local n = if R.detail(center) > 0.5 then 14 else 8
		for i = 1, n do
			local a = (i / n) * TAU
			local p = own(token, part({ Transparency = 1, Size = V3(1.2, 0.4, 1.2), CFrame = CF(gpos) }))
			local pe = blueFlame(p, 2.2, 0, { Shape = Enum.ParticleEmitterShape.Box, Lifetime = NumberRange.new(0.25, 0.4), Acceleration = V3(0, 14, 0) })
			pe:Emit(3)
			pe.Rate = 26
			table.insert(tongues, { p = p, pe = pe, d = V3(math.cos(a), 0, math.sin(a)) })
		end
		local scorch = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.05, 1, 1), Color = Color3.fromRGB(20, 18, 26), Transparency = 1,
			Material = Enum.Material.Slate, CFrame = CF(gpos + V3(0, 0.03, 0)) * CFrame.Angles(0, 0, math.pi / 2) }))
		every(token, 1.6, function(_, _, t)
			local fa = clamp(t / 0.14, 0, 1)
			flash.Size = V3(1, 1, 1) * (1 + 7 * fa)
			flash.Transparency = fa
			local k = R.backOut(clamp(t / 0.32, 0, 1))
			for _, tg in ipairs(tongues) do
				tg.p.CFrame = CF(gpos + tg.d * (1 + (r - 1) * math.min(k, 1.05)))
				if t > 0.32 then
					tg.pe.Rate = 0
				end
			end
			local sr = r * 2 * clamp(t / 0.32, 0, 1)
			scorch.Size = V3(0.05, sr, sr)
			scorch.Transparency = 1
		end, function()
			flash:Destroy()
			scorch:Destroy()
			for _, tg in ipairs(tongues) do
				tg.p:Destroy()
			end
			cleanup(token)
		end)
		if d.enemy and E.lp.Character and (E.lp.Character:GetPivot().Position - center).Magnitude < r + 2 then
			local cc = Instance.new("ColorCorrectionEffect")
			cc.TintColor = Color3.fromRGB(200, 225, 255)
			cc.Brightness = 0.15
			cc.Contrast = 0.4
			cc.Parent = game:GetService("Lighting")
			every(nil, 0.35, function(a)
				cc.Brightness, cc.Contrast = 0.15 * (1 - a), 0.4 * (1 - a)
			end, function()
				cc:Destroy()
			end)
		end
	end

	-- rastro: uma faixa baixa de chama azul corre de pegada a pegada (Beam com textura de chama rolando, virada
	-- para a camera = parede baixa de fogo vista de qualquer lado), chao rachado brilhando azul por baixo,
	-- linguas de fogo isoladas e brasas subindo. Apaga de tras para frente: a faixa encolhe e a fenda esfria.
	FX["BlueCombustion:trail"] = function(d, token)
		local pos = d.pos
		if not R.near(pos, 170) then
			return
		end
		local life = d.life or 3.5
		local prev = d.prev
		if prev and (prev - pos).Magnitude > 9 then
			prev = nil
		end
		local hi = R.detail(pos) > 0.5
		local objs = {}
		local a1 = anchor(token, pos + V3(0, 0.9, 0))
		local beam
		if prev then
			local a0p = anchor(token, prev + V3(0, 0.9, 0))
			local at0, at1 = Instance.new("Attachment"), Instance.new("Attachment")
			at0.Parent, at1.Parent = a0p, a1
			beam = Instance.new("Beam")
			beam.Attachment0, beam.Attachment1 = at0, at1
			beam.Texture = TEX.Flame
			beam.TextureMode = Enum.TextureMode.Wrap
			beam.TextureLength = 1.6
			beam.TextureSpeed = 1.6
			beam.FaceCamera = true
			beam.LightEmission = 0.3
			beam.LightInfluence = 0
			beam.Brightness = 1.4
			beam.Width0, beam.Width1 = 1.4, 2.2
			beam.Segments = 6
			beam.Color = cs(Color3.fromRGB(40, 90, 255), B_MID)
			beam.Transparency = ns(0.15, 0.05)
			beam.Parent = a1
		end
		-- fenda azul no chao (mesma linguagem das rachaduras do Vulcao, outra temperatura)
		local plate = own(token, part({ Transparency = 1, Size = V3(3.4, 0.05, 3.4), CFrame = CF(pos + V3(0, 0.07, 0)) * CFrame.Angles(0, rand() * TAU, 0) }))
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Top
		sg.LightInfluence = 0
		sg.Brightness = 2.5
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 40
		sg.Parent = plate
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromScale(1, 1)
		img.Image = TEX.Crack
		img.ImageColor3 = B_MID
		img.Parent = sg
		-- linguas de fogo espalhadas na pegada (alturas diferentes) e brasas
		local host = own(token, part({ Transparency = 1, Size = V3(2.2, 0.2, 2.2), CFrame = CF(pos + V3(0, 0.3, 0)) }))
		local fl = blueFlame(host, 1.7, if hi then 16 else 9, { Shape = Enum.ParticleEmitterShape.Box, Lifetime = NumberRange.new(0.35, 0.65),
			Acceleration = V3(0, 8, 0), EmissionDirection = Enum.NormalId.Top })
		local em = emitter(host, {
			Texture = TEX.Spark, Color = cs(B_CORE, B_MID), Size = ns(0.18, 0), Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(2, 5),
			SpreadAngle = Vector2.new(30, 30), Acceleration = V3(0, 6, 0), Rate = if hi then 6 else 3, Brightness = 2, EmissionDirection = Enum.NormalId.Top,
			Shape = Enum.ParticleEmitterShape.Box,
		})
		every(token, life, function(a)
			local fade = smooth(clamp((a - 0.55) / 0.45, 0, 1))
			fl.Rate = (if hi then 16 else 9) * (1 - fade)
			em.Rate = (if hi then 6 else 3) * (1 - fade)
			if beam then
				beam.Width0 = 1.4 * (1 - fade)
				beam.Width1 = 2.2 * (1 - fade * 0.8)
				beam.Transparency = ns(0.15 + 0.85 * fade, 0.05 + 0.6 * fade)
			end
			img.ImageTransparency = 1
			img.ImageColor3 = B_MID:Lerp(Color3.fromRGB(30, 30, 60), fade)
		end, function()
			cleanup(token)
		end)
	end

	-- =====================================================================================
	-- RASPAO DE BRASAS (E01): carvao em brasa arrancado do chao, voa baixo e estoura em fagulhas
	-- =====================================================================================
	local function orangeFlame(parent, size, rate, extra, blue)
		local props = {
			Texture = TEX.AuraFlame or TEX.Flame,
			Color = if blue then cs(B_CORE, B_MID, Color3.fromRGB(40, 70, 235), B_EDGE)
				else cs(Color3.fromRGB(255, 226, 150), Color3.fromRGB(255, 120, 30), Color3.fromRGB(200, 46, 10), Color3.fromRGB(70, 16, 8)),
			Size = ns(size * 0.7, size * 1.2, size * 0.25), Transparency = ns(0.05, 0.2, 1), Lifetime = NumberRange.new(0.35, 0.6),
			Speed = NumberRange.new(2, 5), Acceleration = V3(0, 14, 0), Rate = rate, Brightness = 1.3, LightEmission = 0.3,
			Rotation = NumberRange.new(-25, 25), ZOffset = 0.2,
		}
		for k, v in pairs(extra or {}) do
			props[k] = v
		end
		local pe = emitter(parent, props)
		if TEX.AuraFlame then
			pe.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
			pe.FlipbookMode = Enum.ParticleFlipbookMode.Loop
			pe.FlipbookFramerate = NumberRange.new(20, 28)
			pe.FlipbookStartRandom = true
		end
		return pe
	end

	FX["EmberScrape:scrape"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		c.maxLife = 6
		c.data.shots = c.data.shots or {}
		local pos, dir = d.pos, d.dir or V3(0, 0, -1)
		local side = V3(-dir.Z, 0, dir.X)
		local hi = R.detail(pos) > 0.5
		sfx(SFX.Swing, pos, 0.5, 0.7 + rand() * 0.1)
		-- sulco incandescente do raspao e leque de fagulhas rente ao chao
		fissure(token, pos - side * 1.8, pos + side * 1.8, 0.28, 0.06, 0.9)
		local at = anchor(token, pos + V3(0, 0.3, 0))
		at.CFrame = CFrame.lookAt(at.Position, at.Position + dir + V3(0, 0.35, 0))
		local sp = emitter(at, {
			Texture = TEX.Spark, Color = cs(MAGMA_W, MAGMA), Size = ns(0.4, 0), Lifetime = NumberRange.new(0.25, 0.5), Speed = NumberRange.new(20, 40),
			SpreadAngle = Vector2.new(35, 12), Acceleration = V3(0, -30, 0), Drag = 2, Brightness = 3, EmissionDirection = Enum.NormalId.Front,
		})
		sp:Emit(if hi then 22 else 10)
		local dust = emitter(at, {
			Texture = TEX.Smoke, Color = cs(Color3.fromRGB(90, 70, 60), Color3.fromRGB(40, 32, 30)), LightEmission = 0, Size = ns(1.2, 3),
			Transparency = ns(0.4, 1), Lifetime = NumberRange.new(0.5, 0.8), Speed = NumberRange.new(6, 10), SpreadAngle = Vector2.new(40, 20),
			Drag = 4, EmissionDirection = Enum.NormalId.Front, Rotation = NumberRange.new(0, 360),
		})
		dust:Emit(3)
		task.delay(1, function()
			at:Destroy()
		end)
		-- brasas: carvao anguloso com nucleo vivo e rastro curto (mesma balistica do servidor)
		local g = d.grav or 26
		local items = {}
		for _, s in ipairs(d.shots or {}) do
			local sz = 0.45 + rand() * 0.25
			local p = own(token, part({ Size = V3(sz, sz * 0.8, sz * 1.1), Color = Color3.fromRGB(40, 24, 18), Material = Enum.Material.Basalt,
				CFrame = CF(s.pos) }))
			local core = own(token, part({ Size = V3(sz * 0.7, sz * 0.9, sz * 0.6), Color = MAGMA, Material = Enum.Material.Neon, CFrame = CF(s.pos) }))
			local tr = R.trail(p, sz * 0.8, { Color = cs(MAGMA_W, MAGMA, MAGMA_D), Transparency = ns(0.1, 1), Lifetime = 0.16, LightEmission = 1,
				FaceCamera = true, WidthScale = ns(1, 0.2) })
			local it = { p = p, core = core, pos = s.pos, vel = s.vel, spin = CFrame.Angles(rand() * 6, rand() * 6, 0), tr = tr }
			c.data.shots[s.id] = it
			table.insert(items, it)
		end
		every(token, 1.0, function(_, dt)
			local parts, cfs = {}, {}
			for _, it in ipairs(items) do
				if not it.dead then
					it.vel += V3(0, -g * dt, 0)
					it.pos += it.vel * dt
					it.spin *= CFrame.Angles(dt * 9, dt * 7, 0)
					local cf = CF(it.pos) * it.spin
					table.insert(parts, it.p)
					table.insert(cfs, cf)
					table.insert(parts, it.core)
					table.insert(cfs, cf * CFrame.Angles(0.6, 0.4, 0))
				end
			end
			if #parts > 0 then
				Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			end
		end, function()
			for _, it in ipairs(items) do
				it.p:Destroy()
				it.core:Destroy()
			end
		end)
		if d.i == 3 then
			after(2.5, function()
				cleanup(token)
			end)
		end
	end

	FX["EmberScrape:pop"] = function(d, token)
		local c = R.casts[token]
		local it = c and c.data.shots and c.data.shots[d.id]
		if it and not it.dead then
			it.dead = true
			it.p.Transparency = 1
			it.core.Transparency = 1
			it.tr.Enabled = false
		end
		if not R.near(d.pos, 150) then
			return
		end
		local tk = "ESP" .. tostring(token) .. "_" .. tostring(d.id)
		local at = anchor(tk, d.pos)
		if d.n then
			at.CFrame = CFrame.lookAt(d.pos, d.pos + d.n)
		end
		local sp = emitter(at, {
			Texture = TEX.Spark, Color = cs(MAGMA_W, MAGMA), Size = ns(0.3, 0), Lifetime = NumberRange.new(0.2, 0.45), Speed = NumberRange.new(8, 20),
			SpreadAngle = Vector2.new(70, 70), Acceleration = V3(0, -30, 0), Brightness = 3, EmissionDirection = Enum.NormalId.Front,
		})
		sp:Emit(if d.fizzle then 4 else (if d.player then 14 else 9))
		if not d.fizzle then
			local fl = own(tk, (ellipsoid({ Size = V3(0.6, 0.6, 0.6), Color = MAGMA_W, Material = Enum.Material.Neon, CFrame = CF(d.pos) })))
			every(tk, 0.18, function(a)
				fl.Size = V3(1, 1, 1) * (0.6 + 2.2 * a)
				fl.Transparency = a
				fl.Color = MAGMA_W:Lerp(MAGMA, a)
			end)
			if d.player then
				shake(d.pos, 0.15)
			end
		end
		every(tk, 0.8, function() end, function()
			cleanup(tk)
		end)
	end

	-- =====================================================================================
	-- PAREDE DE FOGO (E02): fogo acumula no machado; a onda e um paredao de colunas de chama com crista rolando
	-- =====================================================================================
	FX["FireWall:charge"] = function(d, token)
		local w = weaponOf(d.enemy)
		local root = rootOf(d.enemy)
		if not root then
			return
		end
		local dur = d.dur or 0.9
		local blue = d.blue
		local col = if blue then B_MID else MAGMA
		local gpos = V3(root.Position.X, E.groundY(root.Position), root.Position.Z)
		local fl = w and own(token, orangeFlame(w, 1.2, 0, { Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume }, blue))
		local lt = w and own(token, light(w, col, 18, 0))
		-- o calor sobe do chao para a lamina (correntes de fagulha convergindo)
		local at = anchor(token, gpos + V3(0, 0.3, 0))
		local suck = emitter(at, {
			Texture = TEX.Spark, Color = cs(if blue then B_CORE else MAGMA_W, col), Size = ns(0.25, 0), Lifetime = NumberRange.new(0.5, 0.8),
			Speed = NumberRange.new(4, 8), SpreadAngle = Vector2.new(60, 60), Acceleration = V3(0, 16, 0), Rate = 0, Brightness = 2,
			EmissionDirection = Enum.NormalId.Top, Shape = Enum.ParticleEmitterShape.Disc,
		})
		local glow = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.06, 9, 9), Color = col, Material = Enum.Material.Neon, Transparency = 1,
			CFrame = CF(gpos + V3(0, 0.05, 0)) * CFrame.Angles(0, 0, math.pi / 2) }))
		every(token, dur, function(a)
			if fl then
				fl.Rate = 60 * a
				fl.Size = ns(1.2 + 1.6 * a, 2 + 2 * a, 0.3)
			end
			if lt then
				lt.Brightness = 5 * a
			end
			suck.Rate = 40 * a
			glow.Transparency = 1 - 0.35 * a * a
		end, function()
			if fl then
				fl.Rate = 0
			end
			suck.Enabled = false
			glow:Destroy()
			task.delay(0.8, function()
				at:Destroy()
			end)
		end)
	end

	FX["FireWall:wave"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		c.maxLife = 6
		local blue = d.blue
		local dir, start = d.dir, d.pos
		local side = V3(-dir.Z, 0, dir.X)
		local W, H, speed, life = d.w or 15, d.h or 11, d.speed or 38, d.life or 1.35
		local hi = R.detail(start) > 0.5
		shake(start, 0.6)
		sfx(SFX.HeavyImpact, start, 0.9, 0.55)
		local n = if hi then 11 else 6
		local cols = {}
		for i = 1, n do
			local off = ((i - 1) / (n - 1) - 0.5) * W
			-- colunas mais altas no centro (silhueta de onda), cada uma com altura propria
			local hk = 0.65 + 0.35 * math.cos(((i - 1) / (n - 1) - 0.5) * math.pi) + (rand() - 0.5) * 0.15
			local p = own(token, part({ Transparency = 1, Size = V3(W / n, H * 0.6 * hk, 1.6), CFrame = CF(start) }))
			local fe = orangeFlame(p, 5.2 * hk, if hi then 34 else 18, { Shape = Enum.ParticleEmitterShape.Box,
				ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, Lifetime = NumberRange.new(0.5, 0.75), Acceleration = V3(0, 18, 0),
				Speed = NumberRange.new(6, 10), EmissionDirection = Enum.NormalId.Top }, blue)
			table.insert(cols, { p = p, off = off, hk = hk, fe = fe })
		end
		-- crista que rola no topo (faixa de chama com textura correndo) e base incandescente
		local aL = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(start) }))
		local aR = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(start) }))
		local at0, at1 = Instance.new("Attachment"), Instance.new("Attachment")
		at0.Parent, at1.Parent = aL, aR
		local crest = Instance.new("Beam")
		crest.Attachment0, crest.Attachment1 = at0, at1
		crest.Texture = TEX.Flame
		crest.TextureMode = Enum.TextureMode.Wrap
		crest.TextureLength = 3
		crest.TextureSpeed = 2.5
		crest.FaceCamera = true
		crest.Width0, crest.Width1 = H * 0.55, H * 0.55
		crest.CurveSize0, crest.CurveSize1 = H * 0.25, -H * 0.25
		crest.Segments = 12
		crest.LightEmission = 0.6
		crest.LightInfluence = 0
		crest.Brightness = 2
		crest.Color = if blue then cs(B_CORE, B_MID) else cs(Color3.fromRGB(255, 236, 170), Color3.fromRGB(255, 120, 30))
		crest.Transparency = ns(0.35, 0.1, 0.35)
		crest.Parent = aL
		local base = own(token, part({ Size = V3(W * 0.9, 0.06, 1.4), Color = if blue then B_EDGE else MAGMA_D, Material = Enum.Material.Neon, Transparency = 0.55 }))
		local lt = light(base, if blue then B_MID else MAGMA, 28, 4)
		local front = anchor(token, start)
		local embers = emitter(front, {
			Texture = TEX.Spark, Color = cs(if blue then B_CORE else MAGMA_W, if blue then B_MID else MAGMA), Size = ns(0.35, 0),
			Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(6, 14), SpreadAngle = Vector2.new(50, 50), Acceleration = V3(0, 10, 0),
			Rate = if hi then 50 else 20, Brightness = 2, EmissionDirection = Enum.NormalId.Top,
		})
		-- rastro: o chao por onde a onda passou fica queimando (faixa baixa de chama que apaga devagar)
		local tail0 = anchor(token, start + V3(0, 0.8, 0))
		local tailA = Instance.new("Attachment")
		tailA.Parent = tail0
		local tb = Instance.new("Attachment")
		tb.Parent = front
		local tail = Instance.new("Beam")
		tail.Attachment0, tail.Attachment1 = tailA, tb
		tail.Texture = TEX.Flame
		tail.TextureMode = Enum.TextureMode.Wrap
		tail.TextureLength = 2
		tail.TextureSpeed = 1.5
		tail.FaceCamera = true
		tail.Width0, tail.Width1 = 1.2, 2.6
		tail.LightEmission = 0.5
		tail.LightInfluence = 0
		tail.Color = if blue then cs(B_MID) else cs(Color3.fromRGB(255, 150, 50))
		tail.Transparency = ns(0.6, 0.15)
		tail.Parent = front
		c.data.stop = false
		local dist = 0
		local tEnd = life
		every(token, life + 1.6, function(_, dt, t)
			if not c.data.stop and t < life then
				dist = speed * t
			elseif t < life and c.data.stop then
				tEnd = math.min(tEnd, t)
			end
			local fadeT = clamp((t - tEnd) / 0.6, 0, 1)
			local center = start + dir * dist
			local gy = E.groundY(center + V3(0, 4, 0))
			center = V3(center.X, gy, center.Z)
			local parts, cfs = {}, {}
			local look = CFrame.lookAt(center, center + dir)
			for _, cl in ipairs(cols) do
				table.insert(parts, cl.p)
				table.insert(cfs, look * CF(cl.off, H * 0.3 * cl.hk, 0))
				cl.fe.Rate = (if fadeT > 0 then 0 else (if hi then 34 else 18))
			end
			table.insert(parts, aL)
			table.insert(cfs, look * CF(-W * 0.5, H * 0.75, 0.6))
			table.insert(parts, aR)
			table.insert(cfs, look * CF(W * 0.5, H * 0.75, 0.6))
			table.insert(parts, base)
			table.insert(cfs, look * CF(0, 0.08, 0))
			table.insert(parts, front)
			table.insert(cfs, look * CF(0, 1, -0.8))
			Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			crest.Transparency = ns(0.35 + 0.65 * fadeT, 0.1 + 0.9 * fadeT, 0.35 + 0.65 * fadeT)
			base.Transparency = 0.55 + 0.45 * fadeT
			lt.Brightness = 4 * (1 - fadeT)
			embers.Rate = if fadeT > 0 then 0 else (if hi then 50 else 20)
			local tf = clamp((t - tEnd) / 1.4, 0, 1)
			tail.Transparency = ns(0.6 + 0.4 * tf, 0.15 + 0.85 * tf)
		end, function()
			cleanup(token)
		end)
	end

	FX["FireWall:crash"] = function(d, token)
		local c = R.casts[token]
		if c then
			c.data.stop = true
		end
		local pos = d.pos
		local blue = d.blue
		shake(pos, 0.7)
		sfx(SFX.HeavyImpact, pos, 0.8, 0.7)
		local at = anchor(token, pos)
		at.CFrame = CFrame.lookAt(pos, pos - (d.dir or V3(0, 0, -1)))
		local fl = orangeFlame(at, 4, 0, { SpreadAngle = Vector2.new(60, 60), Speed = NumberRange.new(10, 20), EmissionDirection = Enum.NormalId.Front,
			Lifetime = NumberRange.new(0.4, 0.7) }, blue)
		fl:Emit(18)
		local sm = emitter(at, {
			Texture = TEX.Smoke, Color = cs(Color3.fromRGB(60, 46, 40), Color3.fromRGB(26, 22, 22)), LightEmission = 0, Size = ns(3, 7),
			Transparency = ns(0.4, 1), Lifetime = NumberRange.new(1, 1.5), Speed = NumberRange.new(4, 9), SpreadAngle = Vector2.new(70, 70),
			Rotation = NumberRange.new(0, 360), Drag = 2, EmissionDirection = Enum.NormalId.Front,
		})
		sm:Emit(6)
	end

	FX["FireWall:fade"] = function(d, token)
		local c = R.casts[token]
		if c then
			c.data.stop = true
		end
	end

	-- =====================================================================================
	-- IMPACTO COLOSSAL (meteoro e execucao do Colosso). Camadas das referencias de impacto de meteoro/slam:
	-- 1 quadro de impacto (so quem esta perto) | 2 clarao + bola de fogo que sobe em cogumelo | 3 onda de choque
	-- rasteira (anel de poeira rolando + anel incandescente fino) | 4 fragmentos grandes e gotas de lava |
	-- 5 destruicao do chao: placas da borda levantadas, fendas radiais, espinhos, piso chamuscado | 6 calor que fica:
	-- fogo baixo, brasas, coluna de fumaca. Nada disso e particula solta: forma, peso e tempo de cada camada.
	-- =====================================================================================
	local function impactFrame(strength)
		local Lighting = game:GetService("Lighting")
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Parent = Lighting
		local bl = Instance.new("BlurEffect")
		bl.Size = 0
		bl.Parent = Lighting
		every(nil, 0.55, function(_, _, t)
			if t < 0.07 then
				cc.Saturation, cc.Contrast, cc.Brightness = -1, 0.9 * strength, 0.25
				cc.TintColor = Color3.fromRGB(255, 226, 190)
			else
				local e = 1 - clamp((t - 0.07) / 0.45, 0, 1)
				cc.Saturation, cc.Contrast, cc.Brightness = 0.2 * e, 0.35 * e * strength, 0.08 * e
				cc.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(255, 190, 140), e)
				bl.Size = 10 * e * e
			end
		end, function()
			cc:Destroy()
			bl:Destroy()
		end)
	end

	local RT = R
	-- clarao que cega (branco total por 2-3 quadros) e soco de FOV: o contato do impacto (referencias: clarao de
	-- Chelyabinsk antes da onda; hit-stop de 60-120 ms e pulso de FOV dos guias de game feel)
	local function whiteout(strength)
		local pg = E.lp and E.lp:FindFirstChildOfClass("PlayerGui")
		if not pg then
			return
		end
		local sg = Instance.new("ScreenGui")
		sg.IgnoreGuiInset = true
		sg.DisplayOrder = 50
		local f = Instance.new("Frame")
		f.Size = UDim2.fromScale(1, 1)
		f.BackgroundColor3 = Color3.fromRGB(255, 246, 228)
		f.BorderSizePixel = 0
		f.Parent = sg
		sg.Parent = pg
		local cam = Workspace.CurrentCamera
		local fov0 = cam and cam.FieldOfView or 70
		every(nil, 0.7, function(_, _, t)
			f.BackgroundTransparency = if t < 0.08 then 1 - strength else 1 - strength * math.max(0, 1 - (t - 0.08) / 0.4)
			if cam then
				local k = if t < 0.1 then t / 0.1 else math.max(0, 1 - (t - 0.1) / 0.55)
				cam.FieldOfView = fov0 + 14 * strength * k
			end
		end, function()
			sg:Destroy()
			if cam then
				cam.FieldOfView = fov0
			end
		end)
	end

	local function bigImpact(token, pos, R, opts)
		opts = opts or {}
		local air = opts.air
		local hi = RT.detail(pos) > 0.5
		local cam = Workspace.CurrentCamera
		local camD = if cam then (cam.CFrame.Position - pos).Magnitude else 999
		if camD < R * 5 then
			local s = clamp(1.5 - camD / (R * 5), 0.35, 1)
			whiteout(s)
			impactFrame(s)
		end
		-- cortina de ejecao: cone de rocha e poeira subindo a ~50 graus para fora (fase de escavacao da cratera)
		if not air then
			local ej = own(token, part({ Transparency = 1, Size = V3(1, 1, 1), CFrame = CF(pos + V3(0, 1, 0)) }))
			local curtain = emitter(ej, {
				Texture = TEX.Smoke, Color = cs(Color3.fromRGB(150, 110, 90), Color3.fromRGB(70, 54, 46)), LightEmission = 0, Size = ns(R * 0.25, R * 0.7),
				Transparency = ns(0.2, 1), Lifetime = NumberRange.new(1.2, 1.8), Speed = NumberRange.new(R * 2.2, R * 3.2), SpreadAngle = Vector2.new(50, 50),
				Acceleration = V3(0, -R * 1.6, 0), Drag = 1.2, Rotation = NumberRange.new(0, 360), EmissionDirection = Enum.NormalId.Top,
				Shape = Enum.ParticleEmitterShape.Disc, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
			})
			curtain:Emit(if hi then 40 else 20)
			debris(token, pos + V3(0, 2, 0), if hi then 18 else 9, { size = R * 0.1, speed = R * 1.6, up = R * 3.2, life = 2.2, color = gCol, material = gMat })
		end
		-- onda de ar atrasada: anel de linhas de vento que passa pelo jogador
		task.delay(0.2, function()
			local wv = own(token, part({ Transparency = 1, Size = V3(R * 0.7, 2, R * 0.7), CFrame = CF(pos + V3(0, 3, 0)) }))
			local wl = emitter(wv, {
				Texture = TEX.SpeedLines, Color = cs(Color3.fromRGB(255, 236, 210)), LightEmission = 0.6, Size = ns(R * 0.5, R * 0.2),
				Transparency = ns(0.3, 1), Lifetime = NumberRange.new(0.35, 0.5), Speed = NumberRange.new(R * 5, R * 6), SpreadAngle = Vector2.new(0, 6),
				Orientation = Enum.ParticleOrientation.VelocityParallel, EmissionDirection = Enum.NormalId.Top,
				-- cilindro com emissao para fora = anel radial horizontal
				Shape = Enum.ParticleEmitterShape.Cylinder, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward,
			})
			wl:Emit(if hi then 60 else 30)
			shake(pos, 1)
		end)
		-- tremor que dura e decai (nao um solavanco so) + hit-stop de ~90 ms nos efeitos (referencia: guias de game feel)
		for k = 0, 7 do
			task.delay(k * 0.12, function()
				shake(pos, 1.8 * (1 - k / 8))
			end)
		end
		if camD < R * 5 then
			Workspace:SetAttribute("VFXTimeScale", 8)
			task.delay(0.09, function()
				Workspace:SetAttribute("VFXTimeScale", nil)
			end)
		end
		sfx(SFX.HeavyImpact, pos, 1, 0.42)
		sfx(SFX.Hit, pos, 0.8, 0.6)
		pcall(E.VFXKit.impact, pos, MAGMA, R / 6)
		-- cor e material REAIS do chao atingido (as placas arrancadas sao do proprio terreno, nao cores inventadas)
		local gMat, gCol = Enum.Material.Basalt, BASALT2
		do
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			rp.FilterDescendantsInstances = { RT.folder }
			local hit = Workspace:Raycast(pos + V3(0, 6, 0), V3(0, -20, 0), rp)
			if hit then
				gMat = hit.Material
				if hit.Instance:IsA("Terrain") then
					local ok, col = pcall(function()
						return Workspace.Terrain:GetMaterialColor(hit.Material)
					end)
					gCol = if ok then col else gCol
				else
					gCol = hit.Instance.Color
				end
			end
		end
		local at = anchor(token, pos + V3(0, 1, 0))
		local lt = light(at, MAGMA, 80, 12)
		-- 2) clarao e bola de fogo (duas ondas: estouro radial e cogumelo que sobe)
		local flash = own(token, (ellipsoid({ Size = V3(4, 4, 4), Color = MAGMA_W, Material = Enum.Material.Neon, CFrame = CF(pos) })))
		local fb1 = orangeFlame(at, R * 1.0, 0, { SpreadAngle = Vector2.new(180, if air then 180 else 75), Speed = NumberRange.new(R * 1.4, R * 2.6),
			Drag = 3.5, Lifetime = NumberRange.new(0.8, 1.3), Acceleration = V3(0, 10, 0), EmissionDirection = Enum.NormalId.Top })
		fb1.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		fb1:Emit(if hi then 34 else 18)
		local mush = orangeFlame(at, R * 1.1, 0, { SpreadAngle = Vector2.new(20, 20), Speed = NumberRange.new(R * 1.2, R * 1.8), Drag = 2,
			Lifetime = NumberRange.new(1.1, 1.6), Acceleration = V3(0, 6, 0), EmissionDirection = Enum.NormalId.Top })
		task.delay(0.12, function()
			if mush.Parent then
				mush:Emit(if hi then 22 else 12)
			end
		end)
		local smoke = emitter(at, {
			Texture = TEX.Smoke, Color = cs(Color3.fromRGB(90, 56, 44), Color3.fromRGB(24, 20, 20)), LightEmission = 0, Size = ns(R * 0.8, R * 2),
			Transparency = ns(0.25, 1), Lifetime = NumberRange.new(2, 3), Speed = NumberRange.new(R * 0.6, R * 1.2), SpreadAngle = Vector2.new(25, 25),
			Drag = 1.5, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-25, 25), Acceleration = V3(0, 5, 0), EmissionDirection = Enum.NormalId.Top,
		})
		smoke:Emit(if hi then 14 else 7)
		-- 4) fragmentos e lava
		debris(token, pos + V3(0, 1, 0), if hi then 16 else 8, { size = R * 0.16, speed = R * 2, up = R * 2, life = 1.6, color = gCol, material = gMat })
		debris(token, pos + V3(0, 1, 0), if hi then 14 else 6, { color = MAGMA, material = Enum.Material.Neon, size = R * 0.05, speed = R * 2.2, up = R * 2.6, life = 1.3, drop = true })
		-- 3) onda de choque: anel incandescente fino + parede de poeira rolando para fora
		local ring = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.12, 1, 1), Color = MAGMA_W, Material = Enum.Material.Neon, Transparency = 0.55,
			CFrame = CF(pos + V3(0, 0.4, 0)) * CFrame.Angles(0, 0, math.pi / 2) }))
		local puffs = {}
		local np = if hi then 16 else 9
		for i = 1, np do
			local a = (i / np) * TAU
			local p = own(token, part({ Transparency = 1, Size = V3(2, 2, 2), CFrame = CF(pos) }))
			local pe = emitter(p, {
				Texture = TEX.Smoke, Color = cs(Color3.fromRGB(130, 100, 84), Color3.fromRGB(60, 48, 42)), LightEmission = 0, Size = ns(R * 0.35, R * 0.8),
				Transparency = ns(0.3, 1), Lifetime = NumberRange.new(0.8, 1.3), Speed = NumberRange.new(1, 3), Rate = 22, Rotation = NumberRange.new(0, 360),
				RotSpeed = NumberRange.new(-60, 60), Acceleration = V3(0, 3, 0),
			})
			table.insert(puffs, { p = p, pe = pe, d = V3(math.cos(a), 0, math.sin(a)) })
		end
		-- 5) destruicao do chao (so quando bate no chao)
		if not air then
			-- (sem disco escuro: a cratera e cavada de verdade no terreno pelo servidor)
			local floor = own(token, part({ Transparency = 1, Size = V3(0.1, 0.1, 0.1), CFrame = CF(pos) }))
			for i = 1, (if hi then 12 else 7) do
				local a = (i / (if hi then 12 else 7)) * TAU + rand() * 0.4
				fissure(token, pos, pos + V3(math.cos(a), 0, math.sin(a)) * R * (0.9 + rand() * 0.6), R * 0.05, 0.14, 5)
			end
			-- placas da borda arrancadas e inclinadas para fora
			local slabs = {}
			local ns_ = if hi then 14 else 8
			for i = 1, ns_ do
				local a = (i / ns_) * TAU + rand() * 0.3
				local s = R * (0.22 + rand() * 0.12)
				local p = own(token, part({ Size = V3(s, s * 0.28, s * 0.8), Color = gCol:Lerp(Color3.new(0, 0, 0), rand() * 0.25), Material = gMat }))
				local d = R * (0.55 + rand() * 0.12)
				local cf = CF(pos + V3(math.cos(a) * d, s * 0.12, math.sin(a) * d)) * CFrame.Angles(0, -a, 0) * CFrame.Angles(0, 0, rad(-(25 + rand() * 30)))
				p.CFrame = cf - V3(0, s, 0)
				table.insert(slabs, { p = p, cf = cf })
			end
			for i = 1, (if hi then 6 else 3) do
				local a = (i / 6) * TAU + rand() * 0.7
				local off = V3(math.cos(a), 0, math.sin(a))
				spike(token, pos + off * R * 0.38, R * (0.35 + rand() * 0.2), R * 0.16, off * 0.6, 4.5, true)
			end
			every(token, 6, function(_, _, t)
				local k = RT.backOut(clamp(t / 0.18, 0, 1))
				for _, s in ipairs(slabs) do
					s.p.CFrame = s.cf * CF(0, -(1 - k) * s.p.Size.X, 0)
					if t > 5.3 then
						s.p.Transparency = (t - 5.3) / 0.7
					end
				end

			end)
			-- 6) calor que fica
			local host = own(token, part({ Transparency = 1, Size = V3(R, 0.4, R), CFrame = CF(pos + V3(0, 0.3, 0)) }))
			local gf = orangeFlame(host, R * 0.22, if hi then 40 else 20, { Shape = Enum.ParticleEmitterShape.Box, EmissionDirection = Enum.NormalId.Top })
			local col = emitter(host, {
				Texture = TEX.Smoke, Color = cs(Color3.fromRGB(70, 50, 44), Color3.fromRGB(30, 26, 26)), LightEmission = 0, Size = ns(R * 0.4, R * 1.2),
				Transparency = ns(0.45, 1), Lifetime = NumberRange.new(2.5, 3.5), Speed = NumberRange.new(5, 9), Rate = 6, Rotation = NumberRange.new(0, 360),
				EmissionDirection = Enum.NormalId.Top, Shape = Enum.ParticleEmitterShape.Box,
			})
			task.delay(4.5, function()
				gf.Enabled = false
				col.Enabled = false
			end)
		end
		every(token, 6.5, function(_, _, t)
			local f = clamp(t / 0.22, 0, 1)
			flash.Size = V3(1, 1, 1) * (4 + R * 2.4 * f)
			flash.Transparency = f
			local s = clamp(t / 0.45, 0, 1)
			local rr = R * 3.2 * (1 - (1 - s) ^ 3)
			ring.Size = V3(0.12, rr, rr)
			ring.Transparency = 1
			for _, pf in ipairs(puffs) do
				local k = 1 - (1 - clamp(t / 0.9, 0, 1)) ^ 2
				local g = pos + pf.d * (R * 0.4 + R * 2.4 * k)
				pf.p.CFrame = CF(V3(g.X, (if air then pos.Y else E.groundY(g + V3(0, 6, 0))) + 1.2, g.Z))
				if t > 0.9 then
					pf.pe.Rate = 0
				end
			end
			lt.Brightness = 12 * math.max(0, 1 - t / 1.4)
		end, function()
			cleanup(token)
		end)
	end

	-- =====================================================================================
	-- METEORO INTERCEPTADOR (E03): rocha de crosta rachada sobre nucleo de magma, cauda de fogo e fumaca grossa
	-- =====================================================================================
	local function rockCluster(token, size)
		local pieces = {}
		for i = 1, 7 do
			local s = size * (0.42 + rand() * 0.3)
			local p = own(token, part({ Size = V3(s, s * (0.7 + rand() * 0.4), s * (0.8 + rand() * 0.3)), Color = if i % 2 == 0 then BASALT2 else BASALT,
				Material = Enum.Material.Basalt }))
			local dirp = V3(rand() - 0.5, rand() - 0.5, rand() - 0.5).Unit
			table.insert(pieces, { p = p, rel = CF(dirp * size * 0.32) * CFrame.Angles(rand() * 6, rand() * 6, rand() * 6) })
		end
		local core = own(token, (ellipsoid({ Size = V3(size * 0.92, size * 0.85, size * 0.9), Color = MAGMA, Material = Enum.Material.Neon })))
		table.insert(pieces, { p = core, rel = CFrame.Angles(0.5, 0.7, 0) })
		return pieces, core
	end

	FX["MeteorIntercept:call"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		c.maxLife = 10
		local sky = d.sky
		local at = anchor(token, sky)
		local glow = own(token, (ellipsoid({ Size = V3(1, 1, 1), Color = MAGMA_W, Material = Enum.Material.Neon, CFrame = CF(sky) })))
		local lt = light(at, MAGMA, 80, 0)
		-- o ceu abre: nuvem escura girando com borda incandescente
		local swirl = emitter(at, {
			Texture = TEX.Smoke, Color = cs(Color3.fromRGB(190, 70, 24), Color3.fromRGB(40, 20, 18)), LightEmission = 0.25, Size = ns(14, 34),
			Transparency = ns(0.35, 1), Lifetime = NumberRange.new(1, 1.5), Speed = NumberRange.new(10, 18), SpreadAngle = Vector2.new(180, 15),
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-90, 90), Rate = 26, Drag = 2,
		})
		every(token, d.dur or 0.85, function(a)
			glow.Size = V3(1, 1, 1) * (2 + 12 * a)
			glow.Transparency = 0.1 + 0.2 * math.sin(a * 30)
			lt.Brightness = 8 * a
		end, function()
			swirl.Enabled = false
			glow:Destroy()
		end)
		sfx(SFX.HeavyImpact, sky, 0.5, 0.45)
	end

	FX["MeteorIntercept:fall"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		local size = d.size or 16
		local pieces = rockCluster(token, size)
		local host = own(token, part({ Transparency = 1, Size = V3(1, 1, 1), CFrame = CF(d.from) }))
		orangeFlame(host, size * 1.3, 70, { Lifetime = NumberRange.new(0.3, 0.5), Speed = NumberRange.new(0, 2), Acceleration = V3() })
		emitter(host, {
			Texture = TEX.Smoke, Color = cs(Color3.fromRGB(70, 40, 30), Color3.fromRGB(20, 16, 16)), LightEmission = 0, Size = ns(size * 0.8, size * 2),
			Transparency = ns(0.3, 1), Lifetime = NumberRange.new(1.4, 2.2), Speed = NumberRange.new(0, 2), Rate = 34,
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40),
		})
		emitter(host, {
			Texture = TEX.Spark, Color = cs(MAGMA_W, MAGMA), Size = ns(0.6, 0), Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(10, 20),
			SpreadAngle = Vector2.new(180, 180), Rate = 50, Brightness = 3,
		})
		R.trail(host, size * 1.5, { Color = cs(MAGMA_W, MAGMA, MAGMA_D), Transparency = ns(0.05, 1), Lifetime = 0.45, LightEmission = 1,
			FaceCamera = true, WidthScale = ns(1, 0.1) })
		light(host, MAGMA, 70, 7)
		local pos, vel = d.from, d.vel
		local tgt = d.target
		local spin = CFrame.identity
		c.data.meteor = { host = host, pieces = pieces }
		every(token, 3, function(_, dt)
			if c.data.exploded then
				return
			end
			local r = tgt and typeof(tgt) == "Instance" and tgt:FindFirstChild("HumanoidRootPart")
			if r then
				local want = r.Position - pos
				if want.Magnitude > 0.5 then
					local sp = vel.Magnitude
					vel = vel.Unit:Lerp(want.Unit, clamp(dt * (d.homing or 1.3), 0, 1)).Unit * sp
				end
			end
			pos += vel * dt
			spin *= CFrame.Angles(dt * 2.4, dt * 1.6, 0)
			local base = CF(pos) * spin
			local parts, cfs = { host }, { CFrame.lookAt(pos, pos + vel) }
			for _, pc in ipairs(pieces) do
				table.insert(parts, pc.p)
				table.insert(cfs, base * pc.rel)
			end
			Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end)
	end

	FX["MeteorIntercept:boom"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		c.data.exploded = true
		local m = c.data.meteor
		if m then
			for _, pc in ipairs(m.pieces) do
				pc.p.Transparency = 1
			end
			for _, ch in ipairs(m.host:GetDescendants()) do
				if ch:IsA("ParticleEmitter") or ch:IsA("Trail") or ch:IsA("PointLight") then
					ch.Enabled = false
				end
			end
		end
		bigImpact(token, d.pos, d.r or 26, { air = d.air })
	end

	-- =====================================================================================
	-- EXECUCAO DO COLOSSO (E03): some numa implosao de fogo, reaparece acima do jogador num estouro de chamas,
	-- corte vertical colossal; o jogador desce como cometa e o chao onde ele bate e destruido.
	-- =====================================================================================
	FX["MagmaExecution:gather"] = function(d, token)
		local root = rootOf(d.enemy)
		if not root then
			return
		end
		local dur = d.dur or 0.45
		local host = own(token, part({ Transparency = 1, Size = V3(10, 14, 10), CFrame = root.CFrame }))
		local fl = orangeFlame(host, 5, 0, { Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume })
		local at = anchor(token, root.Position)
		local suck = emitter(at, {
			Texture = TEX.Spark, Color = cs(MAGMA_W, MAGMA), Size = ns(0.5, 0), Lifetime = NumberRange.new(0.3, 0.5), Speed = NumberRange.new(-30, -18),
			SpreadAngle = Vector2.new(180, 180), Rate = 0, Brightness = 3, Shape = Enum.ParticleEmitterShape.Sphere,
		})
		every(token, dur, function(a)
			fl.Rate = 70 * a
			suck.Rate = 120 * a
			host.CFrame = root.CFrame
		end, function()
			fl.Enabled = false
			suck.Enabled = false
		end)
	end

	FX["MagmaExecution:vanish"] = function(d, token)
		local pos = d.pos
		local tk = token .. "v"
		local at = anchor(tk, pos)
		local b = orangeFlame(at, 9, 0, { SpreadAngle = Vector2.new(180, 180), Speed = NumberRange.new(18, 34), Drag = 4, Lifetime = NumberRange.new(0.4, 0.7) })
		b:Emit(24)
		local sm = emitter(at, {
			Texture = TEX.Smoke, Color = cs(Color3.fromRGB(60, 40, 34), Color3.fromRGB(20, 18, 18)), LightEmission = 0, Size = ns(6, 14),
			Transparency = ns(0.3, 1), Lifetime = NumberRange.new(1, 1.5), Speed = NumberRange.new(6, 14), SpreadAngle = Vector2.new(180, 180), Drag = 3,
			Rotation = NumberRange.new(0, 360),
		})
		sm:Emit(10)
		shake(pos, 0.5)
		sfx(SFX.Dash, pos, 0.9, 0.6)
		every(tk, 2, function() end, function()
			cleanup(tk)
		end)
	end

	FX["MagmaExecution:appear"] = function(d, token)
		local pos = d.pos
		local tk = token .. "a"
		local at = anchor(tk, pos)
		-- estouro radial de chamas no ar (o chefe "rasga" o ceu acima do jogador)
		local b = orangeFlame(at, 10, 0, { SpreadAngle = Vector2.new(180, 10), Speed = NumberRange.new(30, 50), Drag = 5, Lifetime = NumberRange.new(0.35, 0.6),
			EmissionDirection = Enum.NormalId.Right })
		at.CFrame = CF(pos) * CFrame.Angles(0, 0, math.pi / 2)
		b:Emit(30)
		pcall(E.VFXKit.impact, pos, MAGMA, 3)
		local flash = own(tk, (ellipsoid({ Size = V3(3, 3, 3), Color = MAGMA_W, Material = Enum.Material.Neon, CFrame = CF(pos) })))
		every(tk, 1.5, function(_, _, t)
			local f = clamp(t / 0.18, 0, 1)
			flash.Size = V3(1, 1, 1) * (3 + 22 * f)
			flash.Transparency = f
		end, function()
			cleanup(tk)
		end)
		sfx(SFX.HeavyImpact, pos, 0.6, 1.1)
	end

	FX["MagmaExecution:cut"] = function(d, token)
		local pos, dir = d.pos, d.dir or V3(0, 0, -1)
		local tk = token .. "c"
		shake(pos, 0.9)
		sfx(SFX.Swing, pos, 1, 0.5)
		-- lamina de fogo vertical colossal: arco solido em camadas (nucleo branco, corpo laranja, borda escura)
		local arc = {}
		for layer = 1, 3 do
			local w = ({ 0.8, 2, 3.4 })[layer]
			local col = ({ MAGMA_W, MAGMA, MAGMA_D })[layer]
			for i = 0, 9 do
				local a = math.rad(-80 + i * 17)
				local p = pos + V3(0, math.sin(-a) * 22, 0) + dir * (math.cos(a) * 12)
				local seg = own(tk, part({ Size = V3(w, w * 0.5, 9), Color = col, Material = Enum.Material.Neon, Transparency = (layer - 1) * 0.3,
					CFrame = CFrame.lookAt(p, p + V3(0, -math.cos(a), 0) + dir * math.sin(a)) }))
				table.insert(arc, { p = seg, w = w, t0 = (layer - 1) * 0.3 })
			end
		end
		every(tk, 0.5, function(a)
			for _, s in ipairs(arc) do
				s.p.Transparency = s.t0 + (1 - s.t0) * a
				s.p.Size = V3(s.w * (1 - a * 0.8), s.w * 0.5 * (1 - a * 0.8), 9)
			end
		end, function()
			cleanup(tk)
		end)
	end

	FX["MagmaExecution:smash"] = function(d, token)
		local ch = d.victim
		local r = typeof(ch) == "Instance" and ch:FindFirstChild("HumanoidRootPart")
		if not r then
			return
		end
		local me = ch == (E.lp and E.lp.Character)
		if me then
			-- o servidor decidiu o acerto (e ja cortou o voo); o cliente dono do corpo empurra para baixo a cada quadro
			-- ate tocar o chao, porque o controle de voo/pulo sobrescreveria uma velocidade aplicada uma vez so
			impactFrame(1)
			local sp = d.speed or 230
			local hum = ch:FindFirstChildOfClass("Humanoid")
			every(nil, 1.6, function(_, _, t)
				if not r.Parent then
					return
				end
				local gy = E.groundY(r.Position)
				if r.Position.Y - gy > 3.5 then
					local v = r.AssemblyLinearVelocity
					r.AssemblyLinearVelocity = V3(v.X * 0.2, -sp, v.Z * 0.2)
					if hum and t < 0.05 then
						hum:ChangeState(Enum.HumanoidStateType.Freefall)
					end
				end
			end)
		end
		local att = Instance.new("Attachment")
		att.Parent = r
		local fl = orangeFlame(att, 7, 90, { Lifetime = NumberRange.new(0.2, 0.35), Speed = NumberRange.new(0, 1), Acceleration = V3(0, 60, 0) })
		local tr = R.trail(r, 5, { Color = cs(MAGMA_W, MAGMA, MAGMA_D), Transparency = ns(0, 1), Lifetime = 0.4, LightEmission = 1, FaceCamera = true })
		task.delay(1.4, function()
			fl.Enabled = false
			tr.Enabled = false
			task.delay(0.6, function()
				att:Destroy()
				tr:Destroy()
			end)
		end)
	end

	FX["MagmaExecution:crater"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		c.maxLife = 10
		bigImpact(token .. "k", d.pos, d.r or 24, {})
	end

	FX["MagmaExecution:land"] = function(d, token)
		local tk = token .. "l"
		local pos = d.pos
		shake(pos, 0.6)
		sfx(SFX.HeavyImpact, pos, 0.7, 0.7)
		for i = 1, 6 do
			local a = (i / 6) * TAU + rand() * 0.4
			fissure(tk, pos, pos + V3(math.cos(a), 0, math.sin(a)) * 9, 0.6, 0.1, 1.4)
		end
		local at = anchor(tk, pos + V3(0, 0.5, 0))
		local dust = emitter(at, {
			Texture = TEX.Smoke, Color = cs(Color3.fromRGB(110, 86, 74), Color3.fromRGB(46, 38, 34)), LightEmission = 0, Size = ns(4, 9),
			Transparency = ns(0.35, 1), Lifetime = NumberRange.new(0.9, 1.3), Speed = NumberRange.new(20, 30), SpreadAngle = Vector2.new(85, 85),
			Drag = 5, Rotation = NumberRange.new(0, 360), EmissionDirection = Enum.NormalId.Top,
		})
		dust:Emit(10)
		every(tk, 2, function() end, function()
			cleanup(tk)
		end)
	end

	-- =====================================================================================
	-- FENIX DE FOGO (E03). Referencias: asas de fogo que se abrem, penas individuais que acompanham o bater das asas,
	-- rastros que se apagam sozinhos. Corpo e asas sao FORMAS (pecas neon em camadas), o fogo veste as formas.
	-- =====================================================================================
	local PH_W = Color3.fromRGB(255, 246, 210)
	local PH_G = Color3.fromRGB(255, 196, 80)
	local PH_O = Color3.fromRGB(255, 120, 30)
	local PH_R = Color3.fromRGB(200, 40, 12)

	local function hideWeapon(model, on)
		local w = weaponOf(model)
		if not w then
			return
		end
		for _, d in ipairs(w:GetDescendants()) do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = if on then 1 else 0
			elseif d:IsA("ParticleEmitter") or d:IsA("Trail") then
				d.Enabled = not on
			end
		end
		w.LocalTransparencyModifier = if on then 1 else 0
	end

	FX["FirePhoenix:bow"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		c.maxLife = 14
		local model = d.enemy
		local vis = typeof(model) == "Instance" and model:FindFirstChild("SkinVisual")
		local hand = vis and vis:FindFirstChild("LeftHand", true)
		local root = rootOf(model)
		if not hand or not root then
			return
		end
		hideWeapon(model, true)
		c.onEnd = function()
			if model.Parent then
				hideWeapon(model, false)
			end
		end
		-- arco: dois bracos curvos de chama solida (segmentos neon) + corda de luz; nasce do centro para as pontas
		local segs = {}
		local n = 9
		for i = 1, n do
			local col = if i == 5 then PH_W elseif i % 2 == 0 then PH_G else PH_O
			local p = own(token, part({ Size = V3(0.35, 0.35, 1.5), Color = col, Material = Enum.Material.Neon }))
			table.insert(segs, p)
		end
		local tipA = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2) }))
		local tipB = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2) }))
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Parent, a1.Parent = tipA, tipB
		local str = Instance.new("Beam")
		str.Attachment0, str.Attachment1 = a0, a1
		str.Width0, str.Width1 = 0.15, 0.15
		str.Color = cs(PH_W)
		str.LightEmission = 1
		str.FaceCamera = true
		str.Parent = tipA
		local fl = orangeFlame(segs[5], 1.4, 30, { Shape = Enum.ParticleEmitterShape.Box })
		local fl2 = orangeFlame(segs[1], 1, 16, {})
		local fl3 = orangeFlame(segs[n], 1, 16, {})
		local lt = light(segs[5], PH_O, 22, 4)
		local R0 = 5.2
		every(token, d.dur + 0.6, function(_, _, t)
			if not hand.Parent or not root.Parent then
				return
			end
			local grow = smooth(clamp(t / 0.35, 0, 1))
			local fwd = root.CFrame.LookVector
			local right = root.CFrame.RightVector
			local hp = hand.TransformedWorldCFrame.Position
			-- arco na vertical, plano formado por cima e pela frente; curva para tras do jogador alvo
			local parts, cfs = {}, {}
			for i = 1, n do
				local u = ((i - 1) / (n - 1) - 0.5) * 2 -- -1..1
				local ang = u * math.rad(70) * grow
				local p = hp + V3(0, math.sin(ang) * R0, 0) - fwd * ((1 - math.cos(ang)) * R0 * 0.55) + right * 0.2
				local tang = V3(0, math.cos(ang), 0) + fwd * math.sin(ang) * 0.55
				table.insert(parts, segs[i])
				table.insert(cfs, CFrame.lookAt(p, p + tang))
				if i == 1 then
					table.insert(parts, tipA)
					table.insert(cfs, CF(p))
				elseif i == n then
					table.insert(parts, tipB)
					table.insert(cfs, CF(p))
				end
			end
			Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end, function()
			for _, s in ipairs(segs) do
				s:Destroy()
			end
			tipA:Destroy()
			tipB:Destroy()
			if model.Parent then
				hideWeapon(model, false)
			end
		end)
		sfx(SFX.Swing, root.Position, 0.7, 0.5)
	end

	FX["FirePhoenix:release"] = function(d, token)
		local pos = d.pos
		local tk = token .. "r"
		shake(pos, 0.7)
		sfx(SFX.HeavyImpact, pos, 0.8, 1.1)
		pcall(E.VFXKit.impact, pos, PH_O, 3)
		local at = anchor(tk, pos)
		at.CFrame = CFrame.lookAt(pos, pos + (d.dir or V3(0, 0, -1)))
		local b = orangeFlame(at, 7, 0, { SpreadAngle = Vector2.new(35, 35), Speed = NumberRange.new(30, 50), Drag = 4, EmissionDirection = Enum.NormalId.Front,
			Lifetime = NumberRange.new(0.3, 0.5) })
		b:Emit(26)
		every(tk, 1.2, function() end, function()
			cleanup(tk)
		end)
	end

	FX["FirePhoenix:phoenix"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		c.maxLife = 14
		local anc = d.anchor
		if typeof(anc) ~= "Instance" then
			return
		end
		local K = 1.25
		local P = {} -- { p, rel(t) }
		local function add(props, relFn)
			local p = own(token, part(props))
			table.insert(P, { p = p, rel = relFn })
			return p
		end
		local function addE(props, relFn)
			local p = own(token, (ellipsoid(props)))
			table.insert(P, { p = p, rel = relFn })
			return p
		end
		-- corpo, peito, pescoco, cabeca, bico, crista
		local body = addE({ Size = V3(2.2, 2.2, 6.5) * K, Color = PH_O, Material = Enum.Material.Neon }, function() return CF() end)
		addE({ Size = V3(1.5, 1.5, 3.6) * K, Color = PH_W, Material = Enum.Material.Neon, Transparency = 0.2 }, function() return CF(0, 0.2 * K, -1 * K) end)
		addE({ Size = V3(1.1, 1.1, 2.6) * K, Color = PH_G, Material = Enum.Material.Neon }, function(t)
			return CF(0, 1 * K, -3.6 * K) * CFrame.Angles(math.rad(-25 + 6 * math.sin(t * 6)), 0, 0)
		end)
		local head = addE({ Size = V3(1.3, 1.2, 1.9) * K, Color = PH_W, Material = Enum.Material.Neon }, function(t)
			return CF(0, 1.9 * K, -4.9 * K) * CFrame.Angles(math.rad(4 * math.sin(t * 6)), 0, 0)
		end)
		add({ Size = V3(0.5, 0.4, 1.4) * K, Color = PH_G, Material = Enum.Material.Neon, Shape = Enum.PartType.Wedge }, function(t)
			return CF(0, 1.75 * K, -6.1 * K) * CFrame.Angles(math.rad(180), 0, 0)
		end)
		for i = -1, 1 do
			add({ Size = V3(0.18, 0.18, 2.4) * K, Color = PH_G, Material = Enum.Material.Neon }, function(t)
				return CF(i * 0.35 * K, 2.6 * K, -4.4 * K) * CFrame.Angles(math.rad(35 + 8 * math.sin(t * 9 + i)), math.rad(i * 14), 0) * CF(0, 0, 1.1 * K)
			end)
		end
		-- asas: 3 gomos por lado + penas primarias penduradas; bater com atraso entre gomos (onda ao longo da asa)
		local tips = {}
		for _, sgn in ipairs({ -1, 1 }) do
			local chain = {}
			local lens = { 6, 5.5, 4.5 }
			for s = 1, 3 do
				local L = lens[s] * K
				-- osso da asa fino e translucido: a forma da asa e lida pelas penas e pelo fogo, nao por um bloco
				local seg = add({ Size = V3(L, 0.22 * K, (1.6 - s * 0.3) * K), Color = if s == 3 then PH_O else (if s == 2 then PH_G else PH_W),
					Material = Enum.Material.Neon, Transparency = 0.35 }, function() return CF() end)
				chain[s] = { p = seg, L = L }
				orangeFlame(seg, 3.8 * K, if RT.detail(anc.Position) > 0.5 then 30 else 12, { Shape = Enum.ParticleEmitterShape.Box,
					Acceleration = V3(0, 2, 0), Speed = NumberRange.new(1, 3), Lifetime = NumberRange.new(0.3, 0.5) })
				for f = 1, 3 do
					-- pena: lamina afilada (cunha) que vai do amarelo-branco na raiz ao vermelho na ponta
					local fe = add({ Size = V3(0.12, 0.6, (3.6 - s * 0.4) * K) * V3(1, K, 1), Color = if s == 3 then PH_R elseif f == 2 then PH_G else PH_O,
						Material = Enum.Material.Neon, Shape = Enum.PartType.Wedge, Transparency = 0.15 }, function() return CF() end)
					chain[s]["f" .. f] = fe
				end
			end
			-- relativos calculados em conjunto (cadeia)
			for s = 1, 3 do
				local idx = s
				local function segCF(t)
					local cf = CF(sgn * 1.1 * K, 0.5 * K, -0.4 * K)
					for j = 1, idx do
						local ph = t * 6.3 - (j - 1) * 0.65
						local flap = math.rad((if j == 1 then 34 else (if j == 2 then 20 else 16)) * math.sin(ph) + (if j == 1 then 8 else 0))
						cf = cf * CFrame.Angles(0, 0, sgn * flap) * CFrame.Angles(0, sgn * math.rad(if j == 1 then -10 else -6), 0)
						if j < idx then
							cf = cf * CF(sgn * chain[j].L, 0, 0)
						end
					end
					return cf * CF(sgn * chain[idx].L * 0.5, 0, 0)
				end
				P[#P + 1] = nil
				for _, rec in ipairs(P) do
					if rec.p == chain[s].p then
						rec.rel = segCF
					end
					for f = 1, 3 do
						if rec.p == chain[s]["f" .. f] then
							local ff = f
							rec.rel = function(t)
								return segCF(t) * CF(sgn * (ff - 2) * chain[s].L * 0.3, -0.1, 1.3 * K) * CFrame.Angles(math.rad(-8 + 6 * math.sin(t * 6.3 - s - ff)), 0, 0)
							end
						end
					end
				end
				if s == 3 then
					local tip = add({ Transparency = 1, Size = V3(0.2, 0.2, 0.2) }, function(t) return segCF(t) * CF(sgn * chain[3].L * 0.5, 0, 0) end)
					table.insert(tips, tip)
				end
			end
		end
		for _, tp in ipairs(tips) do
			R.trail(tp, 2.2 * K, { Color = cs(PH_W, PH_O, PH_R), Transparency = ns(0.1, 1), Lifetime = 0.7, LightEmission = 1, FaceCamera = true, WidthScale = ns(1, 0.1) })
		end
		-- cauda: tres fitas longas de fogo que se apagam sozinhas
		for i = -1, 1 do
			local tb = add({ Transparency = 1, Size = V3(0.2, 0.2, 0.2) }, function(t)
				return CF(i * 0.9 * K, 0.1 * K + 0.4 * math.sin(t * 5 + i), 3.6 * K)
			end)
			R.trail(tb, (if i == 0 then 3 else 2.2) * K, { Color = cs(PH_W, PH_G, PH_O, PH_R), Transparency = ns(0.05, 0.4, 1), Lifetime = 1.3,
				LightEmission = 1, FaceCamera = true, WidthScale = ns(1, 0.6, 0) })
		end
		orangeFlame(body, 7 * K, 50, { Shape = Enum.ParticleEmitterShape.Box, Acceleration = V3(0, 3, 0), Speed = NumberRange.new(1, 4) })
		emitter(body, {
			Texture = TEX.Spark, Color = cs(PH_W, PH_O), Size = ns(0.5, 0), Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(3, 8),
			SpreadAngle = Vector2.new(180, 180), Rate = 30, Brightness = 3, Shape = Enum.ParticleEmitterShape.Box,
		})
		light(body, PH_O, 45, 5)
		c.data.phx = P
		c.data.anc = anc
		local cur = anc.CFrame
		local lastYaw = select(2, cur:ToOrientation())
		local roll = 0
		sfx(SFX.Dash, anc.Position, 1, 0.5)
		every(token, (d.life or 6) + 2.5, function(_, dt, t)
			if c.data.dead then
				return
			end
			if anc.Parent then
				cur = cur:Lerp(anc.CFrame, clamp(dt * 10, 0, 1))
			end
			local yaw = select(2, cur:ToOrientation())
			local dyaw = ((yaw - lastYaw + math.pi) % (math.pi * 2)) - math.pi
			lastYaw = yaw
			roll += (clamp(-dyaw / math.max(dt, 1e-3) * 0.35, -0.9, 0.9) - roll) * clamp(dt * 4, 0, 1)
			local base = cur * CFrame.Angles(0, 0, roll)
			local parts, cfs = {}, {}
			for _, rec in ipairs(P) do
				table.insert(parts, rec.p)
				table.insert(cfs, base * rec.rel(t))
			end
			Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			c.data.headPos = head.Position
		end)
	end

	local function phoenixDie(c, token)
		c.data.dead = true
		for _, rec in ipairs(c.data.phx or {}) do
			for _, d in ipairs(rec.p:GetDescendants()) do
				if d:IsA("ParticleEmitter") or d:IsA("Trail") then
					d.Enabled = false
				end
			end
			rec.p.Transparency = 1
		end
	end

	FX["FirePhoenix:pboom"] = function(d, token)
		local c = castOf(token)
		phoenixDie(c, token)
		local pos = d.pos
		local air = pos.Y - E.groundY(pos) > 6
		bigImpact(token .. "pb", pos, d.r or 22, { air = air })
		-- penas de fogo espalhadas pela explosao
		local at = anchor(token, pos)
		local fe = emitter(at, {
			Texture = TEX.AuraFlame or TEX.Flame, Color = cs(PH_W, PH_O, PH_R), Size = ns(2.5, 1.2, 0), Transparency = ns(0, 0.3, 1),
			Lifetime = NumberRange.new(1.2, 2), Speed = NumberRange.new(30, 60), SpreadAngle = Vector2.new(180, 180), Drag = 2,
			Acceleration = V3(0, -6, 0), RotSpeed = NumberRange.new(-200, 200), Rotation = NumberRange.new(0, 360), LightEmission = 0.6, Brightness = 2,
		})
		fe:Emit(40)
		task.delay(6, function()
			cleanup(token)
		end)
	end

	FX["FirePhoenix:pfade"] = function(d, token)
		local c = castOf(token)
		phoenixDie(c, token)
		task.delay(1.5, function()
			cleanup(token)
		end)
	end

	-- esfera de fogo GIRANDO na boca: tres aneis de chama em eixos diferentes + nucleo turbulento
	local function orbBuild(token, size)
		local rings = {}
		for r = 1, 3 do
			local ring = {}
			for i = 1, 12 do
				local p = own(token, part({ Size = V3(0.3, 0.3, 0.9) * size, Color = if i % 3 == 0 then PH_W else PH_O, Material = Enum.Material.Neon }))
				table.insert(ring, p)
			end
			rings[r] = ring
		end
		local core = own(token, (ellipsoid({ Size = V3(2.4, 2.4, 2.4) * size, Color = PH_W, Material = Enum.Material.Neon })))
		local fl = orangeFlame(core, 2.6 * size, 50, { Shape = Enum.ParticleEmitterShape.Sphere, Acceleration = V3(), Speed = NumberRange.new(1, 3) })
		local lt = light(core, PH_O, 35, 5)
		local axes = { CFrame.Angles(0, 0, 0), CFrame.Angles(math.rad(70), 0, 0), CFrame.Angles(0, 0, math.rad(70)) }
		local function place(center, t, scale)
			local parts, cfs = { core }, { CF(center) }
			core.Size = V3(2.4, 2.4, 2.4) * size * scale
			for r = 1, 3 do
				local spin = CFrame.Angles(0, t * (6 + r * 2) * (if r == 2 then -1 else 1), 0)
				for i, p in ipairs(rings[r]) do
					local a = (i / 12) * TAU
					local rad0 = 2.2 * size * scale
					local local_ = axes[r] * spin * CF(math.cos(a) * rad0, 0, math.sin(a) * rad0) * CFrame.Angles(0, -a, 0)
					table.insert(parts, p)
					table.insert(cfs, CF(center) * local_)
				end
			end
			Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
		local all = { core }
		for r = 1, 3 do
			for _, p in ipairs(rings[r]) do
				table.insert(all, p)
			end
		end
		return place, all
	end

	FX["FirePhoenix:orb"] = function(d, token)
		local c = castOf(token)
		local place, all = orbBuild(token, 1)
		c.data.orbPlace = place
		c.data.orbParts = all
		every(token, (d.dur or 0.9) + 0.1, function(a, _, t)
			local hp = c.data.headPos
			if hp then
				local anc = c.data.anc
				local fwd = if anc and anc.Parent then anc.CFrame.LookVector else V3(0, 0, -1)
				place(hp + fwd * 2.5, t, 0.3 + 0.7 * a)
			end
		end)
		sfx(SFX.Swing, c.data.headPos or V3(), 0.6, 0.6)
	end

	FX["FirePhoenix:orbshot"] = function(d, token)
		local c = castOf(token)
		phoenixDie(c, token)
		local place = c.data.orbPlace
		if not place then
			place, c.data.orbParts = orbBuild(token, 1)
		end
		local pos, vel = d.from, d.vel
		local host = own(token, part({ Transparency = 1, Size = V3(0.5, 0.5, 0.5), CFrame = CF(pos) }))
		R.trail(host, 3, { Color = cs(PH_W, PH_O, PH_R), Transparency = ns(0.05, 1), Lifetime = 0.5, LightEmission = 1, FaceCamera = true })
		every(token, 2.6, function(_, dt, t)
			if c.data.orbDone then
				return
			end
			pos += vel * dt
			host.CFrame = CF(pos)
			place(pos, t + 1, 1)
		end)
	end

	FX["FirePhoenix:orbboom"] = function(d, token)
		local c = castOf(token)
		c.data.orbDone = true
		for _, p in ipairs(c.data.orbParts or {}) do
			p:Destroy()
		end
		c.data.orbParts = nil
		local pos = d.pos
		bigImpact(token .. "ob", pos, d.r or 14, { air = pos.Y - E.groundY(pos) > 6 })
		task.delay(8, function()
			cleanup(token)
		end)
	end

	FX["FirePhoenix:arrows"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		c.maxLife = 14
		local from, up = d.from, d.up or 20
		for i, ar in ipairs(d.list or {}) do
			local tk = token .. "a" .. i
			local shaft = own(tk, part({ Size = V3(0.3, 0.3, 3.6), Color = PH_G, Material = Enum.Material.Neon }))
			local headp = own(tk, part({ Size = V3(0.6, 0.6, 1), Color = PH_W, Material = Enum.Material.Neon, Shape = Enum.PartType.Wedge }))
			R.trail(shaft, 1.2, { Color = cs(PH_W, PH_O, PH_R), Transparency = ns(0.05, 1), Lifetime = 0.35, LightEmission = 1, FaceCamera = true })
			orangeFlame(shaft, 1.6, 26, { Acceleration = V3(), Speed = NumberRange.new(0, 1), Lifetime = NumberRange.new(0.2, 0.35) })
			local apex = from + V3((rand() - 0.5) * 6, up, (rand() - 0.5) * 6)
			local rise, hold, fall = 0.4, ar.delay - 0.4, 0.42
			local warned = false
			every(tk, ar.delay + fall + 0.05, function(_, _, t)
				local p, dir
				if t < rise then
					local k = 1 - (1 - t / rise) ^ 2
					p = from:Lerp(apex, k)
					dir = (apex - from).Unit
				elseif t < rise + hold then
					p = apex + V3(0, math.sin(t * 8) * 0.3, 0)
					dir = (ar.to - apex).Unit
				else
					local k = clamp((t - rise - hold) / fall, 0, 1)
					p = apex:Lerp(ar.to, k * k)
					dir = (ar.to - apex).Unit
					if not warned then
						warned = true
						warnSpot(tk, ar.to, 3, fall)
					end
				end
				local cf = CFrame.lookAt(p, p + dir)
				Workspace:BulkMoveTo({ shaft, headp }, { cf, cf * CF(0, 0, -2.2) * CFrame.Angles(math.rad(-90), 0, 0) }, Enum.BulkMoveMode.FireCFrameChanged)
			end, function()
				shaft:Destroy()
				headp:Destroy()
				task.delay(0.6, function()
					cleanup(tk)
				end)
			end)
		end
	end

	FX["FirePhoenix:arrowhit"] = function(d, token)
		local tk = token .. "h" .. tostring(d.i)
		local pos = d.pos
		shake(pos, 0.25)
		sfx(SFX.Hit, pos, 0.5, 0.9 + rand() * 0.2)
		pcall(E.VFXKit.impact, pos, PH_O, 1.3)
		for k = 1, 4 do
			local a = (k / 4) * TAU + rand()
			fissure(tk, pos, pos + V3(math.cos(a), 0, math.sin(a)) * 3, 0.3, 0.06, 2.4)
		end
		debris(tk, pos + V3(0, 0.5, 0), 3, { size = 0.6, speed = 10, up = 16, life = 0.8 })
		local host = own(tk, part({ Transparency = 1, Size = V3(4, 0.3, 4), CFrame = CF(pos + V3(0, 0.3, 0)) }))
		local gf = orangeFlame(host, 1.8, 18, { Shape = Enum.ParticleEmitterShape.Box, EmissionDirection = Enum.NormalId.Top })
		every(tk, 3.4, function(a)
			gf.Rate = 18 * (1 - a)
		end, function()
			cleanup(tk)
		end)
	end

	FX["FirePhoenix:furyscar"] = function(d, token)
		local pos = d.pos
		if not R.near(pos, 160) then
			return
		end
		for k = 1, 5 do
			local a = (k / 5) * TAU + rand()
			fissure(token, pos, pos + V3(math.cos(a), 0, math.sin(a)) * 5, 0.4, 0.08, 3.4)
		end
		local host = own(token, part({ Transparency = 1, Size = V3(8, 0.3, 8), CFrame = CF(pos + V3(0, 0.3, 0)) }))
		local gf = orangeFlame(host, 2.6, 26, { Shape = Enum.ParticleEmitterShape.Box, EmissionDirection = Enum.NormalId.Top })
		every(token, 4, function(a)
			gf.Rate = 26 * (1 - a * a)
		end, function()
			cleanup(token)
		end)
	end

	-- FURIA do Colosso: cabeca e espada em chamas enquanto o atributo InfernoFury existir
	local furyOn = {}
	local function furyStart(m)
		local vis = m:FindFirstChild("SkinVisual")
		local head = vis and vis:FindFirstChild("Head", true)
		local w = weaponOf(m)
		if not head and not w then
			return false
		end
		local em = {}
		if head then
			table.insert(em, orangeFlame(head, 5, 40, { Lifetime = NumberRange.new(0.4, 0.7), Speed = NumberRange.new(3, 6), Acceleration = V3(0, 16, 0) }))
			table.insert(em, emitter(head, {
				Texture = TEX.Spark, Color = cs(MAGMA_W, MAGMA), Size = ns(0.4, 0), Lifetime = NumberRange.new(0.6, 1), Speed = NumberRange.new(4, 9),
				SpreadAngle = Vector2.new(40, 40), Acceleration = V3(0, 10, 0), Rate = 16, Brightness = 3, EmissionDirection = Enum.NormalId.Top,
			}))
		end
		if w then
			table.insert(em, orangeFlame(w, 3.2, 60, { Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume }))
		end
		local lt = head and light(head, MAGMA, 26, 3)
		furyOn[m] = { em = em, lt = lt }
		return true
	end
	local fAcc = 0
	RunService.Heartbeat:Connect(function(dt)
		fAcc += dt
		if fAcc < 0.3 then
			return
		end
		fAcc = 0
		local folder = Workspace:FindFirstChild("DreamcoreRPGEnemies")
		if folder then
			for _, m in ipairs(folder:GetChildren()) do
				local on = m:GetAttribute("InfernoFury") == true and (m:GetAttribute("Health") or 1) > 0
				if on and not furyOn[m] then
					furyStart(m)
				elseif not on and furyOn[m] then
					for _, e in ipairs(furyOn[m].em) do
						e:Destroy()
					end
					if furyOn[m].lt then
						furyOn[m].lt:Destroy()
					end
					furyOn[m] = nil
				end
			end
		end
		for m, st in pairs(furyOn) do
			if not m.Parent then
				furyOn[m] = nil
			end
		end
	end)

	-- =====================================================================================
	-- SOL CRUEL (E04). Camadas tiradas de referencias solares: nucleo branco com borda mais escura e laranja
	-- (escurecimento do limbo), superficie fervendo (granulacao), proeminencias em arco presas a superficie, coroa e
	-- raios, erupcoes periodicas; casca de vidro em volta para a distorcao de calor (o material Glass refrata).
	-- =====================================================================================
	local SUN_W = Color3.fromRGB(255, 252, 235)
	local SUN_Y = Color3.fromRGB(255, 214, 90)
	local SUN_O = Color3.fromRGB(255, 130, 30)
	local SUN_R = Color3.fromRGB(220, 60, 20)

	local function buildSun(token, R0)
		local S = {}
		S.core = own(token, (ellipsoid({ Size = V3(1, 1, 1), Color = SUN_W, Material = Enum.Material.Neon })))
		S.limb = own(token, (ellipsoid({ Size = V3(1, 1, 1), Color = SUN_Y, Material = Enum.Material.Neon, Transparency = 0.55 })))
		S.glass = own(token, (ellipsoid({ Size = V3(1, 1, 1), Color = Color3.fromRGB(255, 200, 150), Material = Enum.Material.Glass, Transparency = 1 }))) -- vidro virava um anel vermelho opaco no ceu do Vulcao (visto no Studio)
		S.host = own(token, part({ Transparency = 1, Size = V3(1, 1, 1) }))
		S.gran = emitter(S.host, {
			Texture = TEX.AuraFlame or TEX.Flame, Color = cs(SUN_Y, SUN_O, SUN_R), Size = ns(2, 3.4, 0.5), Transparency = ns(0.1, 0.3, 1),
			Lifetime = NumberRange.new(0.3, 0.55), Speed = NumberRange.new(1, 3), Rate = 70, LightEmission = 0.3, Brightness = 1.3,
			Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, Rotation = NumberRange.new(0, 360),
		})
		if TEX.AuraFlame then
			S.gran.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
			S.gran.FlipbookMode = Enum.ParticleFlipbookMode.Loop
			S.gran.FlipbookFramerate = NumberRange.new(20, 28)
		end
		S.corona = emitter(S.host, {
			Texture = TEX.Glow, Color = cs(SUN_Y, SUN_O), Size = ns(R0 * 2.6, R0 * 3.2), Transparency = ns(0.75, 1), Lifetime = NumberRange.new(0.5, 0.8),
			Speed = NumberRange.new(0), Rate = 8, LightEmission = 1, Brightness = 3,
		})
		S.rays = emitter(S.host, {
			Texture = TEX.Flare, Color = cs(SUN_W, SUN_Y), Size = ns(R0 * 2.6, R0 * 3.6), Transparency = ns(0.65, 1), Lifetime = NumberRange.new(0.6, 1),
			Speed = NumberRange.new(0), Rate = 4, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-20, 20), LightEmission = 1, Brightness = 3,
		})
		S.cme = emitter(S.host, {
			Texture = TEX.Spark, Color = cs(SUN_W, SUN_O), Size = ns(0.8, 0), Lifetime = NumberRange.new(0.4, 0.7), Speed = NumberRange.new(R0 * 1, R0 * 2),
			SpreadAngle = Vector2.new(180, 180), Rate = 0, Brightness = 4, Shape = Enum.ParticleEmitterShape.Sphere,
		})
		S.light = light(S.host, SUN_Y, 60, 10)
		-- 15/12 (sugestao do criador): o Sol do sistema solar do ultimate (texturas autorais de superficie de plasma e
		-- coroa, FXUltimate) reaproveitado em escala de habilidade: superficie em dois quadros que giram em sentidos
		-- opostos (ferve), coroa em duas camadas e brilho quente. As esferas neon ficam so como nucleo interno.
		local SUNTX = { A = "rbxassetid://89723838637636", B = "rbxassetid://119455809979201", C = "rbxassetid://71455619122374" }
		S.bbs = {}
		local function sbb(tex, k, col, bright, tr, rot)
			local p, g, img = E.VFXKit.billboard("CruelSunLayer", V3(), 1, tex, col, bright)
			own(token, p)
			g.MaxDistance = 2000
			img.ImageTransparency = tr
			table.insert(S.bbs, { p = p, g = g, img = img, k = k, rot = rot, tr = tr })
		end
		sbb(TEX.Glow, 3.4, Color3.fromRGB(255, 120, 40), 1.4, 0.45, 0)
		S.rays.Rate = 0
		sbb(SUNTX.C, 2 / 0.42, Color3.new(1, 1, 1), 2.4, 0, 2.2)
		sbb(SUNTX.C, 2 / 0.42 * 1.06, Color3.fromRGB(255, 200, 140), 1.8, 0.45, -1.6)
		-- tom laranja profundo da referencia enviada pelo criador (superficie granulada, borda brilhante)
		sbb(SUNTX.A, 2 / 0.92, Color3.fromRGB(255, 160, 90), 1.6, 0, 1.2)
		sbb(SUNTX.B, 2 / 0.92, Color3.fromRGB(255, 130, 60), 1.6, 0.5, -0.9)
		S.core.Transparency = 1
		S.limb.Transparency = 1
		-- superficie viva: placas de granulacao (claras e quentes) e manchas solares escuras coladas na esfera,
		-- girando devagar e piscando; e o que separa um SOL de uma bola de luz
		S.gr = {}
		-- 15/12: placas quadradas removidas (criador: "feio e generico"); o Sol Cruel agora e uma estrela que QUEIMA:
		-- coroa de chamas saindo da superficie, nucleo branco, raios de lente e fitas de plasma
		local ng = 0
		S.flames = emitter(S.host, {
			Texture = TEX.AuraFlame or TEX.Flame, Color = cs(SUN_W, SUN_Y, SUN_O, SUN_R), Size = ns(R0 * 0.9, R0 * 1.5, R0 * 0.4),
			Transparency = ns(0.05, 0.2, 1), Lifetime = NumberRange.new(0.45, 0.75), Speed = NumberRange.new(R0 * 0.5, R0 * 1.1), Drag = 1.5,
			Rate = 26, LightEmission = 0.35, Brightness = 1.4, Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
			ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40),
		})
		if TEX.AuraFlame then
			S.flames.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
			S.flames.FlipbookMode = Enum.ParticleFlipbookMode.Loop
			S.flames.FlipbookFramerate = NumberRange.new(18, 26)
			S.flames.FlipbookStartRandom = true
		end
		local ga = math.pi * (3 - math.sqrt(5))
		for i = 1, ng do
			local y = 1 - (i - 0.5) / ng * 2
			local rr = math.sqrt(1 - y * y)
			local th = ga * i
			local n = V3(math.cos(th) * rr, y, math.sin(th) * rr)
			local spot = i % 17 == 0
			local p = own(token, part({ Size = V3(1, 0.1, 1), Color = if spot then Color3.fromRGB(46, 14, 4) else ({ SUN_W, SUN_Y, SUN_Y, SUN_O })[rand(1, 4)],
				Material = if spot then Enum.Material.SmoothPlastic else Enum.Material.Neon, Transparency = if spot then 0.1 else 0.25 }))
			table.insert(S.gr, { p = p, n = n, spot = spot, ph = rand() * 6, s = 0.55 + rand() * 0.5 })
		end
		-- calor no chao: disco incandescente e fumaca subindo sob o sol (segue a sombra do sol)
		S.heat = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.06, 1, 1), Color = SUN_O, Material = Enum.Material.Neon, Transparency = 0.7 }))
		S.smoke = emitter(S.heat, {
			Texture = TEX.Smoke, Color = cs(Color3.fromRGB(120, 80, 60), Color3.fromRGB(60, 46, 40)), LightEmission = 0, Size = ns(4, 10),
			Transparency = ns(0.55, 1), Lifetime = NumberRange.new(1.2, 1.8), Speed = NumberRange.new(4, 8), Rate = 14, Rotation = NumberRange.new(0, 360),
			EmissionDirection = Enum.NormalId.Right, Shape = Enum.ParticleEmitterShape.Cylinder,
		})
		S.lastShake = 0
		-- proeminencias: arcos de plasma presos a superficie (Beams curvos com textura de chama)
		S.arcs = {}
		for i = 1, 5 do
			local a0p = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2) }))
			local a1p = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2) }))
			local A0, A1 = Instance.new("Attachment"), Instance.new("Attachment")
			A0.Parent, A1.Parent = a0p, a1p
			local b = Instance.new("Beam")
			b.Attachment0, b.Attachment1 = A0, A1
			b.Texture = TEX.Flame
			b.TextureMode = Enum.TextureMode.Wrap
			b.TextureLength = 4
			b.TextureSpeed = 1.5
			b.Width0, b.Width1 = 1.6, 1.6
			b.Segments = 14
			b.FaceCamera = true
			b.LightEmission = 1
			b.LightInfluence = 0
			b.Color = cs(SUN_Y, SUN_R)
			b.Transparency = ns(0.15)
			b.Parent = a0p
			table.insert(S.arcs, { p0 = a0p, p1 = a1p, A0 = A0, A1 = A1, b = b, ax = V3(rand() - 0.5, rand() - 0.5, rand() - 0.5).Unit, ph = rand() * 6 })
		end
		function S.place(center, R, t)
			local cfC = CF(center)
			local parts, cfs = { S.core, S.limb, S.glass, S.host }, { cfC, cfC, cfC, cfC }
			for i, b in ipairs(S.bbs) do
				table.insert(parts, b.p)
				table.insert(cfs, cfC)
				b.g.Size = UDim2.fromScale(R * b.k, R * b.k)
				b.img.Rotation = t * b.rot * 6
				if i == 5 then
					b.img.ImageTransparency = 0.5 + 0.45 * math.sin(t * 1.4)
				end
			end
			local spin = CFrame.Angles(0, t * 0.35, t * 0.12)
			for _, g in ipairs(S.gr) do
				local n = (spin * CF(g.n)).Position
				local sz = R * 0.42 * g.s
				g.p.Size = V3(sz, R * 0.05, sz)
				if not g.spot then
					g.p.Transparency = 0.15 + 0.35 * (0.5 + 0.5 * math.sin(t * 9 + g.ph))
				end
				local pp = center + n * R * (if g.spot then 0.99 else 1.0)
				table.insert(parts, g.p)
				table.insert(cfs, CFrame.lookAt(pp, pp + n) * CFrame.Angles(math.pi / 2, 0, g.ph))
			end
			local gy = E.groundY(V3(center.X, center.Y - R, center.Z))
			local hr = R * 2.6
			S.heat.Size = V3(0.06, hr, hr)
			table.insert(parts, S.heat)
			table.insert(cfs, CF(center.X, gy + 0.1, center.Z) * CFrame.Angles(0, 0, math.pi / 2))
			S.heat.Transparency = clamp(0.75 + (center.Y - gy) / 200, 0.75, 0.97)
			if t - S.lastShake > 0.3 then
				S.lastShake = t
				shake(center, 0.12 * R / 10)
			end
			S.core.Size = V3(1, 1, 1) * R * 1.35
			S.limb.Size = V3(1, 1, 1) * R * 1.75
			S.glass.Size = V3(1, 1, 1) * R * 3.2
			S.flames.Size = ns(R * 0.9, R * 1.5, R * 0.4)
			S.flames.Speed = NumberRange.new(R * 0.5, R * 1.1)
			S.host.Size = V3(1, 1, 1) * R * 2
			for _, a in ipairs(S.arcs) do
				local rot = CFrame.fromAxisAngle(a.ax, t * 0.4 + a.ph)
				local n0 = (rot * CF(R * 0.85, 0, -R * 0.35)).Position.Unit
				local n1 = (rot * CF(R * 0.85, 0, R * 0.35)).Position.Unit
				local p0, p1 = center + n0 * R * 0.95, center + n1 * R * 0.95
				table.insert(parts, a.p0)
				table.insert(cfs, CFrame.lookAt(p0, p0 + n0))
				table.insert(parts, a.p1)
				table.insert(cfs, CFrame.lookAt(p1, p1 + n1))
				local h = R * (0.9 + 0.3 * math.sin(t * 2 + a.ph))
				a.b.CurveSize0, a.b.CurveSize1 = h, -h
				a.A0.Axis, a.A1.Axis = V3(0, 0, -1), V3(0, 0, -1)
				a.b.Width0, a.b.Width1 = R * 0.16, R * 0.16
			end
			Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
		return S
	end

	FX["CruelSun:rise"] = function(d, token)
		local root = rootOf(d.enemy)
		if not root then
			return
		end
		local tk = token .. "r"
		-- investida para o alto: coluna de fogo e vento sob ele, rastro de chama no corpo
		local at = anchor(tk, root.Position)
		local b = orangeFlame(at, 8, 0, { SpreadAngle = Vector2.new(60, 60), Speed = NumberRange.new(10, 26), EmissionDirection = Enum.NormalId.Bottom,
			Lifetime = NumberRange.new(0.4, 0.7) })
		b:Emit(26)
		local att = Instance.new("Attachment")
		att.Parent = root
		local tr = orangeFlame(att, 6, 70, { Lifetime = NumberRange.new(0.3, 0.5), Speed = NumberRange.new(0, 1), Acceleration = V3() })
		shake(root.Position, 0.6)
		sfx(SFX.Dash, root.Position, 1, 0.5)
		every(tk, (d.dur or 0.9) + 0.5, function() end, function()
			tr.Enabled = false
			task.delay(0.6, function()
				att:Destroy()
			end)
			cleanup(tk)
		end)
	end

	FX["CruelSun:charge"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		c.maxLife = 16
		local R0 = d.r or 10
		local S = buildSun(token, R0)
		c.data.sun = S
		c.data.sunPos = d.pos
		local at = anchor(token, d.pos)
		-- ar sugado para o sol (o calor puxa tudo) e chao aquecendo embaixo
		local suck = emitter(at, {
			Texture = TEX.SpeedLines, Color = cs(SUN_Y), Size = ns(R0 * 0.6, R0 * 0.2), Transparency = ns(0.3, 1), Lifetime = NumberRange.new(0.4, 0.6),
			Speed = NumberRange.new(-R0 * 9, -R0 * 7), SpreadAngle = Vector2.new(180, 180), Rate = 40, Orientation = Enum.ParticleOrientation.VelocityParallel,
			Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, LightEmission = 0.8,
		})
		at.Size = V3(1, 1, 1) * R0 * 6
		local dur = d.dur or 1.6
		local cam = Workspace.CurrentCamera
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Parent = game:GetService("Lighting")
		own(token, cc)
		local lastCme = 0
		-- como o Sol Cruel do Escanor: nasce acima da mao erguida do chefe e cresce ali
		local vis = typeof(d.enemy) == "Instance" and d.enemy:FindFirstChild("SkinVisual")
		local hand = vis and vis:FindFirstChild("RightHand", true)
		every(token, dur, function(a, _, t)
			local R = R0 * (0.15 + 0.85 * smooth(a))
			local cpos = if hand and hand.Parent then hand.TransformedWorldCFrame.Position + V3(0, R + 3, 0) else d.pos
			at.CFrame = CF(cpos)
			S.place(cpos, R, t)
			S.light.Brightness = 4 + 8 * a
			-- a luz do sol domina a cena de quem esta por perto (calor e brilho na tela)
			local camD = if cam then (cam.CFrame.Position - d.pos).Magnitude else 999
			local k = clamp(1 - camD / 220, 0, 1) * a
			cc.Brightness, cc.Contrast, cc.Saturation = 0.12 * k, 0.15 * k, 0.15 * k
			cc.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(255, 220, 170), k)
			if t - lastCme > 0.35 then
				lastCme = t
				S.cme:Emit(math.floor(6 + 10 * a))
			end
		end, function()
			suck.Enabled = false
		end)
		sfx(SFX.HeavyImpact, d.pos, 0.6, 0.35)
	end

	FX["CruelSun:launch"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		local S = c.data.sun or buildSun(token, d.r or 10)
		local R = d.r or 10
		local pos, vel = d.from, d.vel
		local tgt = d.target
		local cc
		for _, o in ipairs(c.objs) do
			if o:IsA("ColorCorrectionEffect") then
				cc = o
			end
		end
		local cam = Workspace.CurrentCamera
		every(token, 5, function(_, dt, t)
			if c.data.exploded then
				return
			end
			local r = tgt and typeof(tgt) == "Instance" and tgt:FindFirstChild("HumanoidRootPart")
			if r then
				local want = r.Position - pos
				if want.Magnitude > 0.5 then
					vel = vel.Unit:Lerp(want.Unit, clamp(dt * (d.homing or 0.9), 0, 1)).Unit * vel.Magnitude
				end
			end
			pos += vel * dt
			S.place(pos, R, t + 2)
			if cc and cam then
				local k = clamp(1 - (cam.CFrame.Position - pos).Magnitude / 220, 0, 1)
				cc.Brightness, cc.Contrast, cc.Saturation = 0.16 * k, 0.2 * k, 0.2 * k
				cc.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(255, 214, 160), k)
			end
		end)
		sfx(SFX.Dash, pos, 1, 0.4)
	end

	-- explosao estelar: clarao total, esfera de energia que se expande, tres cascas de onda de choque em sequencia,
	-- vento radial, chuva de faiscas; no chao, a destruicao colossal de bigImpact e o campo em chamas
	FX["CruelSun:boom"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		c.data.exploded = true
		local S = c.data.sun
		if S then
			for _, o in ipairs({ S.core, S.limb, S.glass }) do
				o.Transparency = 1
			end
			for _, e in ipairs({ S.gran, S.corona, S.rays, S.cme, S.flames }) do
				e.Enabled = false
			end
			for _, a in ipairs(S.arcs) do
				a.b.Enabled = false
			end
			for _, g in ipairs(S.gr) do
				g.p.Transparency = 1
			end
			for _, b in ipairs(S.bbs) do
				b.img.ImageTransparency = 1
			end
			S.heat.Transparency = 1
			S.smoke.Enabled = false
			S.light.Enabled = false
		end
		local pos, R = d.pos, d.r or 42
		bigImpact(token .. "b", pos, R, { air = d.air })
		local tk = token .. "s"
		local shells = {}
		for i = 1, 3 do
			local sh = own(tk, (ellipsoid({ Size = V3(1, 1, 1), Color = if i == 1 then SUN_W else SUN_Y, Material = Enum.Material.Neon,
				Transparency = 0.3, CFrame = CF(pos) })))
			table.insert(shells, { p = sh, t0 = (i - 1) * 0.16 })
		end
		local glassShell = own(tk, (ellipsoid({ Size = V3(1, 1, 1), Material = Enum.Material.Glass, Transparency = 0.7, Color = Color3.fromRGB(255, 230, 200),
			CFrame = CF(pos) })))
		local at = anchor(tk, pos)
		local spray = emitter(at, {
			Texture = TEX.Spark, Color = cs(SUN_W, SUN_O), Size = ns(1.2, 0), Lifetime = NumberRange.new(0.8, 1.4), Speed = NumberRange.new(R * 2, R * 4),
			SpreadAngle = Vector2.new(180, 180), Drag = 1.5, Brightness = 4,
		})
		spray:Emit(80)
		local lt = light(at, SUN_Y, 120, 14)
		sfx(SFX.HeavyImpact, pos, 1, 0.3)
		task.delay(0.3, function()
			sfx(SFX.HeavyImpact, pos, 1, 0.5)
			shake(pos, 1.6)
		end)
		every(tk, 3, function(_, _, t)
			for i, s in ipairs(shells) do
				local k = clamp((t - s.t0) / (0.5 + i * 0.15), 0, 1)
				local sz = R * (1.2 + i * 0.6) * (1 - (1 - k) ^ 3) * 2
				s.p.Size = V3(sz, sz, sz)
				s.p.Transparency = 0.3 + 0.7 * k
			end
			local g = clamp(t / 0.6, 0, 1)
			local gz = R * 3.4 * (1 - (1 - g) ^ 2)
			glassShell.Size = V3(gz, gz, gz)
			glassShell.Transparency = 1
			lt.Brightness = 14 * math.max(0, 1 - t / 1.6)
		end, function()
			cleanup(tk)
		end)
		if not d.air then
			-- grande regiao em chamas (mesmo raio do perigo do servidor)
			local fireTk = token .. "f"
			for i = 1, 7 do
				local a = (i / 7) * TAU
				local p = pos + (if i == 7 then V3() else V3(math.cos(a), 0, math.sin(a)) * R * 0.5)
				local host = own(fireTk, part({ Transparency = 1, Size = V3(R * 0.5, 0.4, R * 0.5), CFrame = CF(p + V3(0, 0.4, 0)) }))
				orangeFlame(host, 4, 26, { Shape = Enum.ParticleEmitterShape.Box, EmissionDirection = Enum.NormalId.Top })
			end
			every(fireTk, 7, function() end, function()
				cleanup(fireTk)
			end)
		end
		task.delay(8, function()
			cleanup(token)
		end)
	end

	-- =====================================================================================
	-- DRAGAO SERPENTINO DE FOGO (E04)
	-- =====================================================================================
	FX["SerpentDragon:tail"] = function(d, token)
		local vis = typeof(d.enemy) == "Instance" and d.enemy:FindFirstChild("SkinVisual")
		local tip = vis and (vis:FindFirstChild("Tail5", true) or vis:FindFirstChild("Tail4", true))
		if tip then
			local fl = own(token, orangeFlame(tip, 3.4, 60, { Lifetime = NumberRange.new(0.2, 0.35), Speed = NumberRange.new(0, 1), Acceleration = V3() }))
			task.delay(0.8, function()
				fl.Enabled = false
			end)
		end
		sfx(SFX.Swing, rootOf(d.enemy) and rootOf(d.enemy).Position or V3(), 1, 0.55)
	end
	FX["SerpentDragon:miss"] = function() end

	FX["SerpentDragon:fling"] = function(d, token)
		local ch = d.victim
		local r = typeof(ch) == "Instance" and ch:FindFirstChild("HumanoidRootPart")
		if not r then
			return
		end
		-- a cauda prende (anel de chama em volta do corpo) e joga para cima
		local tk = token .. "fl"
		local ring = {}
		for i = 1, 10 do
			table.insert(ring, own(tk, part({ Size = V3(0.5, 0.5, 1.8), Color = if i % 2 == 0 then MAGMA_W else MAGMA, Material = Enum.Material.Neon })))
		end
		every(tk, 0.45, function(a, _, t)
			if not r.Parent then
				return
			end
			local parts, cfs = {}, {}
			for i, p in ipairs(ring) do
				local ang = (i / #ring) * TAU + t * 8
				table.insert(parts, p)
				table.insert(cfs, CF(r.Position + V3(math.cos(ang) * 2.4, (i % 3 - 1) * 1.2, math.sin(ang) * 2.4)) * CFrame.Angles(0, -ang, 0))
				p.Transparency = a
			end
			Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end, function()
			cleanup(tk)
		end)
		local att = Instance.new("Attachment")
		att.Parent = r
		local tr = orangeFlame(att, 3, 50, { Lifetime = NumberRange.new(0.2, 0.35), Speed = NumberRange.new(0, 1), Acceleration = V3() })
		task.delay(1.2, function()
			tr.Enabled = false
			task.delay(0.5, function()
				att:Destroy()
			end)
		end)
		if ch == (E.lp and E.lp.Character) then
			impactFrame(0.7)
			local sp = d.speed or 150
			every(nil, 0.35, function()
				if r.Parent then
					local v = r.AssemblyLinearVelocity
					r.AssemblyLinearVelocity = V3(v.X * 0.3, sp, v.Z * 0.3)
				end
			end)
		end
	end

	-- dragao: cabeca com chifres, mandibula aberta com dentes, corpo serpentino de gomos que seguem o caminho da
	-- cabeca (historico de posicoes), escamas de chama e rastro no ar
	FX["SerpentDragon:dragon"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		c.maxLife = 12
		local anc = d.anchor
		if typeof(anc) ~= "Instance" then
			return
		end
		local K = 1.6
		local head = {}
		local function hp(props, rel)
			local p = own(token, part(props))
			table.insert(head, { p = p, rel = rel })
			return p
		end
		local function he(props, rel)
			local p = own(token, (ellipsoid(props)))
			table.insert(head, { p = p, rel = rel })
			return p
		end
		he({ Size = V3(2.6, 2, 4) * K, Color = SUN_O, Material = Enum.Material.Neon }, function() return CF() end)
		he({ Size = V3(1.6, 1, 2.4) * K, Color = SUN_W, Material = Enum.Material.Neon }, function() return CF(0, 0.6 * K, -1 * K) end)
		-- mandibulas (abrem quando chega perto)
		c.data.jaw = 0.6
		hp({ Size = V3(2.2, 0.5, 3.2) * K, Color = SUN_Y, Material = Enum.Material.Neon }, function()
			return CF(0, 0.3 * K, -2.2 * K) * CFrame.Angles(math.rad(-28 * c.data.jaw), 0, 0) * CF(0, 0, -1.3 * K)
		end)
		hp({ Size = V3(2, 0.5, 3) * K, Color = SUN_R, Material = Enum.Material.Neon }, function()
			return CF(0, -0.6 * K, -2.2 * K) * CFrame.Angles(math.rad(30 * c.data.jaw), 0, 0) * CF(0, 0, -1.3 * K)
		end)
		for i = 1, 5 do
			for _, sgn in ipairs({ -1, 1 }) do
				local x = sgn * (0.35 + i * 0.14) * K
				local z = (-0.6 - i * 0.5) * K
				hp({ Size = V3(0.25, 0.7, 0.25) * K, Color = SUN_W, Material = Enum.Material.Neon, Shape = Enum.PartType.Wedge }, function()
					return CF(0, 0.3 * K, -2.2 * K) * CFrame.Angles(math.rad(-28 * c.data.jaw), 0, 0) * CF(x, -0.5 * K, z) * CFrame.Angles(math.rad(180), 0, 0)
				end)
				hp({ Size = V3(0.25, 0.7, 0.25) * K, Color = SUN_W, Material = Enum.Material.Neon, Shape = Enum.PartType.Wedge }, function()
					return CF(0, -0.6 * K, -2.2 * K) * CFrame.Angles(math.rad(30 * c.data.jaw), 0, 0) * CF(x, 0.45 * K, z)
				end)
			end
		end
		-- chifres longos para tras, barbas de chama
		for _, sgn in ipairs({ -1, 1 }) do
			hp({ Size = V3(0.4, 0.4, 5) * K, Color = SUN_Y, Material = Enum.Material.Neon }, function()
				return CF(sgn * 0.9 * K, 1.2 * K, 1 * K) * CFrame.Angles(math.rad(28), math.rad(sgn * 22), 0) * CF(0, 0, 2.2 * K)
			end)
			hp({ Size = V3(0.3, 0.3, 2.4) * K, Color = SUN_W, Material = Enum.Material.Neon }, function()
				return CF(sgn * 0.9 * K, 1.2 * K, 3.4 * K) * CFrame.Angles(math.rad(70), math.rad(sgn * 30), 0) * CF(0, 0, 1 * K)
			end)
		end
		local headCore = head[1].p
		orangeFlame(headCore, 4 * K, 40, { Shape = Enum.ParticleEmitterShape.Box, Acceleration = V3(0, 2, 0) })
		light(headCore, SUN_O, 50, 6)
		-- corpo: gomos seguindo o historico da cabeca
		local N = if RT.detail(anc.Position) > 0.5 then 18 else 11
		local segs = {}
		for i = 1, N do
			local s = (1 - i / (N + 4)) * K
			local p = own(token, (ellipsoid({ Size = V3(2.4, 2.4, 3.2) * s, Color = if i % 2 == 0 then SUN_O else SUN_R, Material = Enum.Material.Neon })))
			if i % 3 == 0 then
				orangeFlame(p, 3 * s, 14, { Shape = Enum.ParticleEmitterShape.Box, Acceleration = V3() })
			end
			if i % 4 == 2 then
				-- crista/espinhos dorsais
				local sp = own(token, part({ Size = V3(0.2, 1.4, 0.8) * s, Color = SUN_Y, Material = Enum.Material.Neon, Shape = Enum.PartType.Wedge }))
				table.insert(segs, { p = p, s = s, spine = sp })
			else
				table.insert(segs, { p = p, s = s })
			end
		end
		local tailT = segs[N].p
		R.trail(tailT, 2.4 * K, { Color = cs(SUN_W, SUN_O, SUN_R), Transparency = ns(0.1, 1), Lifetime = 0.9, LightEmission = 1, FaceCamera = true })
		R.trail(headCore, 3 * K, { Color = cs(SUN_Y, SUN_R), Transparency = ns(0.3, 1), Lifetime = 0.6, LightEmission = 1, FaceCamera = true })
		local hist = {}
		local cur = anc.CFrame
		every(token, (d.life or 3) + 2, function(_, dt, t)
			if c.data.dead then
				return
			end
			if anc.Parent then
				cur = cur:Lerp(anc.CFrame, clamp(dt * 14, 0, 1))
			end
			-- ondulacao serpentina lateral
			local wig = cur * CF(math.sin(t * 7) * 0.6 * K, math.cos(t * 5) * 0.4 * K, 0)
			table.insert(hist, 1, wig)
			if #hist > N * 4 + 4 then
				table.remove(hist)
			end
			local parts, cfs = {}, {}
			for _, h in ipairs(head) do
				table.insert(parts, h.p)
				table.insert(cfs, wig * h.rel())
			end
			for i, sg in ipairs(segs) do
				local hc = hist[math.min(#hist, i * 3 + 2)]
				local cf = hc * CF(0, 0, 3.2 * K)
				table.insert(parts, sg.p)
				table.insert(cfs, cf)
				if sg.spine then
					table.insert(parts, sg.spine)
					table.insert(cfs, cf * CF(0, 1.3 * sg.s, 0))
				end
			end
			Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			c.data.jaw = math.min(1.6, c.data.jaw + dt * 0.6)
		end)
		sfx(SFX.HeavyImpact, anc.Position, 0.7, 0.6)
	end

	FX["SerpentDragon:swallow"] = function(d, token)
		local c = castOf(token)
		c.data.jaw = 0
		-- o jogador some dentro da boca (so visual, por um instante) e o dragao se enrola em volta
		local ch = d.victim
		if typeof(ch) == "Instance" then
			for _, p in ipairs(ch:GetDescendants()) do
				if p:IsA("BasePart") then
					p.LocalTransparencyModifier = 1
				end
			end
			task.delay(0.5, function()
				for _, p in ipairs(ch:GetDescendants()) do
					if p:IsA("BasePart") then
						p.LocalTransparencyModifier = 0
					end
				end
			end)
			if ch == (E.lp and E.lp.Character) then
				whiteout(0.5)
			end
		end
		shake(d.pos, 0.8)
	end

	FX["SerpentDragon:dboom"] = function(d, token)
		local c = castOf(token)
		c.data.dead = true
		for _, o in ipairs(c.objs) do
			if o:IsA("BasePart") then
				o.Transparency = 1
				for _, e in ipairs(o:GetDescendants()) do
					if e:IsA("ParticleEmitter") or e:IsA("Trail") or e:IsA("PointLight") then
						e.Enabled = false
					end
				end
			end
		end
		bigImpact(token .. "b", d.pos, d.r or 34, { air = d.air })
		-- escamas de fogo do dragao espalhadas
		local at = anchor(token .. "b", d.pos)
		local sc = orangeFlame(at, 3, 0, { SpreadAngle = Vector2.new(180, 180), Speed = NumberRange.new(40, 70), Drag = 2, Lifetime = NumberRange.new(1, 1.6),
			Acceleration = V3(0, -10, 0) })
		sc:Emit(50)
		task.delay(4, function()
			cleanup(token)
		end)
	end

	FX["SerpentDragon:dfade"] = function(d, token)
		local c = castOf(token)
		c.data.dead = true
		task.delay(0.1, function()
			cleanup(token, true)
		end)
	end

	-- (B) esfera da boca: branca-dourada, extremamente brilhante, com espinhos de luz pulsando (diferente da fenix)
	FX["SerpentDragon:mouthorb"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		c.maxLife = 10
		local vis = typeof(d.enemy) == "Instance" and d.enemy:FindFirstChild("SkinVisual")
		local jaw = vis and (vis:FindFirstChild("Jaw", true) or vis:FindFirstChild("Head", true))
		local place, all = orbBuild(token, 1.6)
		c.data.orbPlace, c.data.orbParts = place, all
		for _, p in ipairs(all) do
			if p.Color == PH_O then
				p.Color = SUN_Y
			end
		end
		local spikes = {}
		for i = 1, 8 do
			table.insert(spikes, own(token, part({ Size = V3(0.3, 0.3, 6), Color = SUN_W, Material = Enum.Material.Neon })))
		end
		c.data.spikes = spikes
		local lt = light(all[1], SUN_W, 50, 8)
		every(token, (d.dur or 1.3) + 0.1, function(a, _, t)
			local root = rootOf(d.enemy)
			local center = if jaw and jaw.Parent then jaw.WorldPosition + (root and root.CFrame.LookVector * 4 or V3()) else (root and root.Position or V3())
			place(center, t * 1.6, 0.3 + 0.9 * a)
			local parts, cfs = {}, {}
			for i, sp in ipairs(spikes) do
				local dir = CFrame.Angles(t * 2 + i, t * 3 + i * 0.7, 0).LookVector
				table.insert(parts, sp)
				table.insert(cfs, CFrame.lookAt(center + dir * (2 + 2 * math.sin(t * 20 + i)), center + dir * 10))
				sp.Transparency = 0.2 + 0.6 * math.abs(math.sin(t * 15 + i))
			end
			Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			lt.Brightness = 4 + 8 * a
		end)
		sfx(SFX.HeavyImpact, (rootOf(d.enemy) or { Position = V3() }).Position, 0.5, 1.3)
	end

	FX["SerpentDragon:orbshot"] = function(d, token)
		local c = castOf(token)
		local place = c.data.orbPlace
		if not place then
			place, c.data.orbParts = orbBuild(token, 1.6)
		end
		local pos, vel = d.from, d.vel
		local host = own(token, part({ Transparency = 1, Size = V3(0.5, 0.5, 0.5), CFrame = CF(pos) }))
		R.trail(host, 5, { Color = cs(SUN_W, SUN_Y, SUN_R), Transparency = ns(0, 1), Lifetime = 0.5, LightEmission = 1, FaceCamera = true })
		every(token, 2.6, function(_, dt, t)
			if c.data.orbDone then
				return
			end
			pos += vel * dt
			host.CFrame = CF(pos)
			place(pos, t * 2, 1.2)
		end)
	end

	FX["SerpentDragon:oboom"] = function(d, token)
		local c = castOf(token)
		c.data.orbDone = true
		for _, p in ipairs(c.data.orbParts or {}) do
			p:Destroy()
		end
		for _, p in ipairs(c.data.spikes or {}) do
			p:Destroy()
		end
		c.data.orbParts, c.data.spikes = nil, nil
		bigImpact(token .. "b", d.pos, d.r or 32, { air = d.air })
		task.delay(6, function()
			cleanup(token)
		end)
	end

	-- =====================================================================================
	-- POCA DE LAVA (E01): a superficie do chao vira lava sob o jogador (crosta preta flutuando, bolhas que estouram,
	-- borda rachada incandescente, calor subindo) e o aviso acelera; erupcao = coluna de lava densa, jatos e gotas
	-- caindo, anel de respingos, poca que esfria. Referencia: ondulacoes da superficie como aviso da erupcao.
	-- =====================================================================================
	FX["LavaGeyser:pool"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		c.maxLife = 8
		local Rr = d.r or 8
		local pos = d.pos
		local P = {}
		P.lava = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.12, 1, 1), Color = MAGMA, Material = Enum.Material.Neon, Transparency = 0.1 }))
		P.rim = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.08, 1, 1), Color = MAGMA_D, Material = Enum.Material.Neon, Transparency = 0.4 }))
		P.crust = {}
		for i = 1, 9 do
			local s = Rr * (0.18 + rand() * 0.14)
			local p = own(token, part({ Size = V3(s, 0.25, s * (0.7 + rand() * 0.5)), Color = Color3.fromRGB(30, 22, 20), Material = Enum.Material.Basalt }))
			table.insert(P.crust, { p = p, a = rand() * TAU, r = rand() * 0.7, sp = (rand() - 0.5) * 0.6, rot = rand() * TAU })
		end
		P.bub = {}
		for i = 1, 7 do
			local b = own(token, (ellipsoid({ Size = V3(1, 1, 1), Color = MAGMA_W, Material = Enum.Material.Neon })))
			table.insert(P.bub, { p = b, a = rand() * TAU, r = rand() * 0.8, ph = rand() })
		end
		P.host = own(token, part({ Transparency = 1, Size = V3(Rr * 1.6, 0.3, Rr * 1.6) }))
		P.heat = emitter(P.host, {
			Texture = TEX.Smoke, Color = cs(Color3.fromRGB(110, 60, 40), Color3.fromRGB(40, 30, 28)), LightEmission = 0, Size = ns(Rr * 0.4, Rr * 1),
			Transparency = ns(0.55, 1), Lifetime = NumberRange.new(0.8, 1.3), Speed = NumberRange.new(3, 7), Rate = 10, Rotation = NumberRange.new(0, 360),
			EmissionDirection = Enum.NormalId.Top, Shape = Enum.ParticleEmitterShape.Box,
		})
		P.sp = emitter(P.host, {
			Texture = TEX.Spark, Color = cs(MAGMA_W, MAGMA), Size = ns(0.35, 0), Lifetime = NumberRange.new(0.3, 0.6), Speed = NumberRange.new(6, 14),
			SpreadAngle = Vector2.new(25, 25), Acceleration = V3(0, -30, 0), Rate = 8, Brightness = 3, EmissionDirection = Enum.NormalId.Top,
			Shape = Enum.ParticleEmitterShape.Box,
		})
		P.lt = light(P.host, MAGMA, Rr * 3, 0)
		P.crack = {}
		c.data.pool = P
		c.data.pos = pos
		local warn = d.warn or 1
		every(token, warn + 4, function(_, dt, t)
			local cp = c.data.pos
			local k = clamp(t / warn, 0, 1)
			local erupted = c.data.erupted
			local cool = if erupted then clamp((t - c.data.eruptT) / 3.5, 0, 1) else 0
			local rr = Rr * 2 * (0.35 + 0.65 * smooth(k))
			local parts, cfs = {}, {}
			local flatCF = CF(cp + V3(0, 0.06, 0)) * CFrame.Angles(0, 0, math.pi / 2)
			P.lava.Size = V3(0.12, rr, rr)
			P.rim.Size = V3(0.08, rr * 1.18, rr * 1.18)
			table.insert(parts, P.lava)
			table.insert(cfs, flatCF)
			table.insert(parts, P.rim)
			table.insert(cfs, flatCF - V3(0, 0.02, 0))
			P.lava.Color = MAGMA:Lerp(MAGMA_W, if erupted then 0 else k * (0.5 + 0.5 * math.sin(t * (10 + 25 * k)))):Lerp(MAGMA_D, cool)
			P.lava.Transparency = 0.1 + 0.9 * clamp((cool - 0.6) / 0.4, 0, 1)
			P.rim.Transparency = 0.4 + 0.6 * cool
			for _, cr in ipairs(P.crust) do
				cr.a += cr.sp * dt
				local pp = cp + V3(math.cos(cr.a) * cr.r * rr * 0.45, 0.14 + math.sin(t * 3 + cr.rot) * 0.05, math.sin(cr.a) * cr.r * rr * 0.45)
				table.insert(parts, cr.p)
				table.insert(cfs, CF(pp) * CFrame.Angles(0, cr.rot + t * cr.sp, 0))
				cr.p.Transparency = if erupted then cool else 0
			end
			for _, b in ipairs(P.bub) do
				-- bolhas incham e estouram cada vez mais rapido
				local ph = (t * (1.2 + 3 * k) + b.ph) % 1
				local s = (if erupted then 0 else 1) * rr * 0.08 * math.sin(ph * math.pi)
				b.p.Size = V3(s, s * 0.6, s)
				table.insert(parts, b.p)
				table.insert(cfs, CF(cp + V3(math.cos(b.a) * b.r * rr * 0.4, 0.1, math.sin(b.a) * b.r * rr * 0.4)))
				if ph > 0.97 and k > 0.2 and not erupted then
					P.sp:Emit(2)
				end
			end
			table.insert(parts, P.host)
			table.insert(cfs, CF(cp + V3(0, 0.3, 0)))
			Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			P.heat.Rate = (if erupted then 6 else 10 + 20 * k)
			P.lt.Brightness = (if erupted then 4 * (1 - cool) else 1 + 4 * k)
		end, function()
			cleanup(token)
		end)
		sfx(SFX.HeavyImpact, pos, 0.5, 0.5)
	end

	FX["LavaGeyser:move"] = function(d, token)
		local c = R.casts[token]
		if c then
			c.data.pos = d.pos
		end
	end

	FX["LavaGeyser:erupt"] = function(d, token)
		-- 15/12 (criador: "efeito de cone, generico"): a erupcao agora e LIQUIDA. Nada de cilindro: um chafariz de
		-- gotas de lava (cada uma esticada na direcao do movimento, com rastro curto, esfriando do branco ao vermelho
		-- escuro), coroa de respingo na base (petalas de lava que sobem e tombam), respingos que grudam no chao e
		-- esfriam, chama e fumaca so como calor em volta. Referencias: coroa de respingo (crown splash), jato de rocha
		-- fina expulsa por pressao (tutorial de vulcao da Roblox).
		local c = castOf(token)
		c.data.erupted = true
		c.data.eruptT = os.clock() - c.t0
		local pos, Rr, H = d.pos, d.r or 8, d.h or 34
		c.data.pos = pos
		local tk = token .. "e"
		shake(pos, 1.1)
		sfx(SFX.HeavyImpact, pos, 1, 0.55)
		pcall(E.VFXKit.impact, pos, MAGMA, 2.2)
		local cam = Workspace.CurrentCamera
		if cam and (cam.CFrame.Position - pos).Magnitude < 60 then
			impactFrame(0.7)
		end
		local hi = RT.detail(pos) > 0.5
		local g = 72
		local vUp = math.sqrt(2 * g * H) -- altura do jato = H
		local drops = {}
		local splats = {}
		local function spawnDrop(t, power, core)
			local a = rand() * TAU
			-- core = coluna continua (gotas grandes sobrepostas quase sem abertura); demais = respingos do chafariz
			local spread = if core then 0.025 * rand() else (0.08 + rand() * 0.22) * (if power then 1.6 else 1)
			local v = V3(math.cos(a) * spread, 1, math.sin(a) * spread).Unit * vUp * (if core then 0.85 + rand() * 0.2 else (0.55 + rand() * 0.5) * (if power then 1.05 else 1))
			local s = if core then Rr * (0.24 + rand() * 0.08) else Rr * (0.06 + rand() * 0.07)
			local p = own(tk, (ellipsoid({ Size = V3(s, s, s), Color = MAGMA_W, Material = Enum.Material.Neon, CFrame = CF(pos) })))
			local tr = hi and R.trail(p, s * 0.8, { Color = cs(MAGMA_W, MAGMA, MAGMA_D), Transparency = ns(0.15, 1), Lifetime = 0.12, LightEmission = 1,
				FaceCamera = true, WidthScale = ns(1, 0.2) })
			table.insert(drops, { p = p, v = v, pos = pos + V3((rand() - 0.5) * Rr * 0.5, 0.5, (rand() - 0.5) * Rr * 0.5), s = s, t0 = t, tr = tr })
		end
		-- coroa de respingo na base: petalas de lava que abrem e tombam
		local petals = {}
		local np = if hi then 14 else 8
		for i = 1, np do
			local a = (i / np) * TAU
			local p = own(tk, (ellipsoid({ Size = V3(1, 1, 1), Color = MAGMA, Material = Enum.Material.Neon })))
			table.insert(petals, { p = p, a = a, h = 0.7 + rand() * 0.6 })
		end
		local fh = own(tk, part({ Transparency = 1, Size = V3(Rr * 1.2, H * 0.5, Rr * 1.2), CFrame = CF(pos + V3(0, H * 0.25, 0)) }))
		local heat = orangeFlame(fh, Rr * 0.6, 30, { Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
			Speed = NumberRange.new(6, 14), Lifetime = NumberRange.new(0.35, 0.6), EmissionDirection = Enum.NormalId.Top })
		local at = anchor(tk, pos + V3(0, 1, 0))
		local steam = emitter(at, {
			Texture = TEX.Smoke, Color = cs(Color3.fromRGB(120, 80, 64), Color3.fromRGB(40, 32, 30)), LightEmission = 0, Size = ns(Rr * 0.6, Rr * 1.8),
			Transparency = ns(0.35, 1), Lifetime = NumberRange.new(1.2, 1.8), Speed = NumberRange.new(14, 26), SpreadAngle = Vector2.new(25, 25),
			Rotation = NumberRange.new(0, 360), EmissionDirection = Enum.NormalId.Top, Drag = 1.5,
		})
		steam:Emit(8)
		local lt = light(at, MAGMA, 60, 10)
		for i = 1, 8 do
			local a = (i / 8) * TAU + rand() * 0.4
			fissure(tk, pos, pos + V3(math.cos(a), 0, math.sin(a)) * Rr * (1.3 + rand() * 0.5), 0.45, 0.08, 3)
		end
		-- rajada inicial forte + jato sustentado
		for _ = 1, (if hi then 26 else 14) do
			spawnDrop(0, true)
		end
		local acc = 0
		local rate = if hi then 70 else 36
		every(tk, 3.4, function(_, dt, t)
			if t < 0.9 then
				acc += dt * rate
				while acc >= 1 do
					acc -= 1
					spawnDrop(t, false, rand() < 0.45)
				end
			end
			heat.Rate = if t < 1 then 30 else 0
			lt.Brightness = 10 * math.max(0, 1 - t / 1.8)
			local parts, cfs = {}, {}
			for i = #drops, 1, -1 do
				local dr = drops[i]
				dr.v += V3(0, -g * dt, 0)
				local np2 = dr.pos + dr.v * dt
				local gy = pos.Y
				if np2.Y <= gy + 0.2 and dr.v.Y < 0 then
					-- caiu: respingo achatado que gruda e esfria
					local sp = own(tk, (ellipsoid({ Size = V3(dr.s * 2.2, dr.s * 0.25, dr.s * 2.2), Color = MAGMA, Material = Enum.Material.Neon,
						CFrame = CF(np2.X, gy + 0.08, np2.Z) })))
					table.insert(splats, { p = sp, t0 = t })
					dr.p:Destroy()
					table.remove(drops, i)
				else
					dr.pos = np2
					-- gota esticada na direcao do movimento (le como liquido) e esfriando
					local sp = dr.v.Magnitude
					local stretch = 1 + math.min(2.2, sp / 30)
					dr.p.Size = V3(dr.s, dr.s, dr.s * stretch)
					local age = t - dr.t0
					dr.p.Color = Color3.fromRGB(255, 200, 110):Lerp(MAGMA, clamp(age / 0.35, 0, 1)):Lerp(MAGMA_D, clamp((age - 0.5) / 0.8, 0, 1))
					table.insert(parts, dr.p)
					table.insert(cfs, CFrame.lookAt(np2, np2 + dr.v))
				end
			end
			for _, pt in ipairs(petals) do
				-- abre rapido, sobe, tomba para fora e afunda
				local k = clamp(t / 0.55, 0, 1)
				local rr = Rr * (0.3 + 0.9 * smooth(k))
				local hh = Rr * 0.9 * pt.h * math.sin(math.pi * k)
				local tilt = rad(10 + 70 * k)
				local p = pos + V3(math.cos(pt.a) * rr, hh * 0.5, math.sin(pt.a) * rr)
				pt.p.Size = V3(Rr * 0.22, math.max(0.1, hh), Rr * 0.12)
				pt.p.Transparency = if t > 0.55 then 1 else 0.1
				pt.p.Color = MAGMA_W:Lerp(MAGMA, k)
				table.insert(parts, pt.p)
				table.insert(cfs, CF(p) * CFrame.Angles(0, -pt.a, 0) * CFrame.Angles(0, 0, -tilt))
			end
			if #parts > 0 then
				Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			end
			for _, s in ipairs(splats) do
				local age = t - s.t0
				s.p.Color = MAGMA:Lerp(Color3.fromRGB(40, 20, 14), clamp(age / 1.6, 0, 1))
				s.p.Material = if age > 1.6 then Enum.Material.Basalt else Enum.Material.Neon
				s.p.Transparency = clamp((age - 1.8) / 0.6, 0, 1)
			end
		end, function()
			cleanup(tk)
		end)
	end

	-- =====================================================================================
	-- SOPRO IGNEO DA LAMINA (E02): a espada erguida EXALA fogo (fios de chama saindo da lamina para cima, girando e
	-- se juntando numa massa acima dela); o golpe arremessa a massa inteira (10 m x 10 m) em linha reta; ela para e
	-- continua ardendo com o MESMO volume. Massa = muitas camadas de chama em volume + nucleo incandescente + crista.
	-- =====================================================================================
	FX["BladeExhale:raise"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		c.maxLife = 12
		local w = weaponOf(d.enemy)
		local root = rootOf(d.enemy)
		if not root then
			return
		end
		local blue = d.blue
		local dur = d.dur or 1.3
		local core = own(token, (ellipsoid({ Size = V3(1, 1, 1), Color = if blue then B_CORE else MAGMA_W, Material = Enum.Material.Neon })))
		local mass = own(token, part({ Transparency = 1, Size = V3(1, 1, 1) }))
		local mf = orangeFlame(mass, 3, 0, { Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, Speed = NumberRange.new(1, 4),
			Acceleration = V3(0, 4, 0), Lifetime = NumberRange.new(0.35, 0.6) }, blue)
		local exh = w and orangeFlame(w, 1.6, 0, { Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
			Speed = NumberRange.new(10, 18), Acceleration = V3(0, 10, 0), Lifetime = NumberRange.new(0.3, 0.5), EmissionDirection = Enum.NormalId.Top }, blue)
		if exh then
			own(token, exh)
		end
		-- fios de chama espiralando da lamina ate a massa
		local strands = {}
		for i = 1, 5 do
			local p = own(token, part({ Size = V3(0.5, 0.5, 0.5), Transparency = 1 }))
			R.trail(p, 1.2, { Color = if blue then cs(B_CORE, B_MID) else cs(MAGMA_W, MAGMA, MAGMA_D), Transparency = ns(0.1, 1), Lifetime = 0.35,
				LightEmission = 1, FaceCamera = true })
			table.insert(strands, { p = p, ph = i / 5 * TAU })
		end
		local lt = light(core, if blue then B_MID else MAGMA, 30, 0)
		c.data.massParts = { core = core, mass = mass, mf = mf, lt = lt }
		every(token, dur, function(a, _, t)
			local tip = if w then (w.CFrame * CF(0, w.Size.Y * 0.5, 0)).Position else root.Position + V3(0, 10, 0)
			local mp = tip + V3(0, 4 + 6 * a, 0)
			local s = 2 + 9 * smooth(a)
			core.Size = V3(s, s, s) * 0.55
			core.CFrame = CF(mp)
			mass.Size = V3(s, s, s)
			mass.CFrame = CF(mp)
			mf.Rate = 70 * a
			mf.Size = ns(s * 0.5, s * 0.8, s * 0.2)
			if exh then
				exh.Rate = 60
			end
			lt.Brightness = 6 * a
			local parts, cfs = {}, {}
			for _, st in ipairs(strands) do
				local f = (t * 1.6 + st.ph / TAU) % 1
				local ang = st.ph + t * 6
				local p = tip:Lerp(mp, f) + V3(math.cos(ang), 0, math.sin(ang)) * (1 - f) * 3
				table.insert(parts, st.p)
				table.insert(cfs, CF(p))
			end
			Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			c.data.massPos = mp
		end, function()
			if exh then
				exh.Rate = 0
			end
		end)
		sfx(SFX.Swing, root.Position, 0.8, 0.45)
	end

	FX["BladeExhale:throw"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		local blue = d.blue
		local from, to, dir = d.from, d.to, d.dir
		local W, H, D = d.w or 36, d.h or 36, d.d or 12
		local mp = c.data.massParts
		local m0 = c.data.massPos or from + V3(0, H * 0.5, 0)
		shake(from, 1)
		sfx(SFX.HeavyImpact, from, 1, 0.5)
		pcall(E.VFXKit.impact, m0, if blue then B_MID else MAGMA, 3)
		-- a massa arremessada: grade de volumes de chama (5 colunas x 2 camadas) + nucleo largo + crista rolando
		local hi = RT.detail(from) > 0.5
		local cells = {}
		local nx, ny = if hi then 5 else 3, 2
		for ix = 1, nx do
			for iy = 1, ny do
				local p = own(token, part({ Transparency = 1, Size = V3(W / nx, H / ny, D) }))
				local fe = orangeFlame(p, math.min(W / nx, H / ny) * 0.75, if hi then 26 else 16, { Shape = Enum.ParticleEmitterShape.Box,
					ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, Speed = NumberRange.new(2, 6), Acceleration = V3(0, 6, 0),
					Lifetime = NumberRange.new(0.5, 0.8) }, blue)
				table.insert(cells, { p = p, fe = fe, x = ((ix - 0.5) / nx - 0.5) * W, y = ((iy - 0.5) / ny) * H })
			end
		end
		-- brilho interno arredondado (nada de bloco): a forma e lida pelas chamas
		local core = own(token, (ellipsoid({ Size = V3(W * 0.8, H * 0.55, D * 0.6), Color = if blue then B_MID else MAGMA, Material = Enum.Material.Neon, Transparency = 0.72 })))
		local heart = own(token, (ellipsoid({ Size = V3(W * 0.45, H * 0.3, D * 0.35), Color = if blue then B_CORE else MAGMA_W, Material = Enum.Material.Neon, Transparency = 0.55 })))
		local smokeH = own(token, part({ Transparency = 1, Size = V3(W, 2, D) }))
		local sm = emitter(smokeH, {
			Texture = TEX.Smoke, Color = cs(Color3.fromRGB(70, 46, 40), Color3.fromRGB(24, 20, 20)), LightEmission = 0, Size = ns(W * 0.2, W * 0.45),
			Transparency = ns(0.4, 1), Lifetime = NumberRange.new(1.4, 2.2), Speed = NumberRange.new(6, 12), Rate = 10, Rotation = NumberRange.new(0, 360),
			EmissionDirection = Enum.NormalId.Top, Shape = Enum.ParticleEmitterShape.Box,
		})
		local lt = light(core, if blue then B_MID else MAGMA, 70, 7)
		if mp then
			for _, o in ipairs({ mp.core }) do
				o.Transparency = 1
			end
			mp.mf.Rate = 0
		end
		local travel, stay = d.travel or 0.75, d.stay or 5
		local look = CFrame.lookAt(from, from + dir)
		every(token, travel + stay + 1, function(_, _, t)
			local k = clamp(t / travel, 0, 1)
			local base = from:Lerp(to, 1 - (1 - k) ^ 2)
			local gy = E.groundY(base + V3(0, 6, 0))
			base = V3(base.X, gy, base.Z)
			local cf = look.Rotation + base
			-- ao viajar a massa vem do alto (onde estava na lamina) e assenta no chao
			local lift = (1 - smooth(clamp(t / (travel * 0.6), 0, 1))) * math.max(0, m0.Y - gy - H * 0.5)
			local fade = clamp((t - travel - stay) / 1, 0, 1)
			local parts, cfs = {}, {}
			for _, ce in ipairs(cells) do
				table.insert(parts, ce.p)
				table.insert(cfs, cf * CF(ce.x, ce.y + lift, 0))
				ce.fe.Rate = (if fade > 0 then 0 else (if hi then 26 else 16))
			end
			local pulse = 1 + 0.05 * math.sin(t * 9)
			table.insert(parts, core)
			table.insert(cfs, cf * CF(0, H * 0.32 + lift, 0))
			table.insert(parts, heart)
			table.insert(cfs, cf * CF(0, H * 0.25 + lift, 0))
			table.insert(parts, smokeH)
			table.insert(cfs, cf * CF(0, H + lift, 0))
			Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			core.Size = V3(W * 0.8, H * 0.55, D * 0.6) * pulse
			core.Transparency = 0.72 + 0.28 * fade
			heart.Transparency = 0.55 + 0.45 * fade
			lt.Brightness = 7 * (1 - fade)
			sm.Rate = if fade > 0 then 0 else 10
		end, function()
			cleanup(token)
		end)
	end

	-- corpo e machado em chama azul enquanto o atributo BlueFire (tempo do servidor) estiver valendo
	local burning = {} -- [model] = { objs }
	local function stopBurn(model)
		local st = burning[model]
		burning[model] = nil
		if not st then
			return
		end
		for _, pe in ipairs(st.em) do
			pe.Enabled = false
		end
		if st.light then
			st.light:Destroy()
		end
		task.delay(0.6, function()
			for _, pe in ipairs(st.em) do
				pe:Destroy()
			end
		end)
	end
	local function startBurn(model)
		local bones = bonesOf(model)
		if not bones then
			return
		end
		local em = {}
		local root = model:FindFirstChild("HumanoidRootPart")
		for name, b in pairs(bones) do
			local big = name == "UpperTorso" or name == "Head"
			table.insert(em, blueFlame(b, if big then 2.6 else 1.5, if big then 26 else 14))
		end
		if bones.UpperTorso then
			table.insert(em, emitter(bones.UpperTorso, {
				Texture = TEX.Spark, Color = cs(B_CORE, B_MID), Size = ns(0.25, 0), Lifetime = NumberRange.new(0.6, 1), Speed = NumberRange.new(2, 5),
				SpreadAngle = Vector2.new(60, 60), Acceleration = V3(0, 8, 0), Rate = 10, Brightness = 2, EmissionDirection = Enum.NormalId.Top,
			}))
		end
		local w = weaponOf(model)
		if w then
			table.insert(em, blueFlame(w, 1.0, 22, { Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume }))
		end
		local lt = root and light(root, B_MID, 20, 3.2)
		burning[model] = { em = em, light = lt }
	end
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.2 then
			return
		end
		acc = 0
		local folder = Workspace:FindFirstChild("DreamcoreRPGEnemies")
		local t = now()
		if folder then
			for _, m in ipairs(folder:GetChildren()) do
				local untilT = m:GetAttribute("BlueFire")
				local on = untilT ~= nil and untilT > t and (m:GetAttribute("Health") or 1) > 0
				if on and not burning[m] then
					startBurn(m)
				elseif not on and burning[m] then
					stopBurn(m)
				end
			end
		end
		for m in pairs(burning) do
			if not m.Parent then
				stopBurn(m)
			end
		end
	end)
	-- utilidades compartilhadas com os outros mundos (FXInfernoEnemy...)
	E.bigImpact, E.whiteout, E.impactFrame, E.fissure, E.warnSpot, E.debris, E.spike = bigImpact, whiteout, impactFrame, fissure, warnSpot, debris, spike
	E.orangeFlame, E.weaponOf, E.anchorPart, E.hideWeapon = orangeFlame, weaponOf, anchor, hideWeapon
end
