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
				local v = own(token, part({ Size = V3(0.16, 0.16, len), Color = MAGMA, Material = Enum.Material.Neon }))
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
			Transparency = 0.45, CFrame = CF(base + V3(0, 0.04, 0)) * CFrame.Angles(0, 0, math.pi / 2) }))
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
			glow.Transparency = 0.45 + 0.55 * cool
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
			glow.Transparency = 0.93 - 0.3 * a - 0.08 * pulse
			img.ImageTransparency = 1 - smooth(a * 2) * (0.75 + 0.25 * pulse)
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
			local w = 1.35 + i * 0.06
			after(t0 + s.warn - now(), function()
				if not R.casts[token] then
					return
				end
				fissure(token, a, b, 0.32, 0.12, s.erupt - s.warn + 1.2)
				warnSpot(token, b, 1.9, s.erupt - s.warn)
			end)
			after(t0 + s.erupt - now(), function()
				if not R.casts[token] then
					return
				end
				local lean = (d.dir or V3()) * 0.18 + V3(rand() - 0.5, 0, rand() - 0.5) * 0.25
				spike(token, s.pos, s.h, w, lean, 1.5, false)
				shake(s.pos, 0.18)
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
		-- estrela de fissuras sob o jogador, crescendo durante o aviso
		for i = 1, 6 do
			local a = (i / 6) * TAU + rand() * 0.4
			fissure(token, pos, pos + V3(math.cos(a), 0, math.sin(a)) * (3.2 + rand() * 1.2), 0.3, warnT * 0.6, warnT * 0.4 + 0.9)
		end
		warnSpot(token, pos, 3.4, warnT)
		after(t0 + d.at - now(), function()
			if not R.casts[token] then
				return
			end
			local h = d.h or 7.5
			spike(token, pos, h, 2.7, V3(), 1.9, true)
			for i = 1, 4 do
				local a = (i / 4) * TAU + rand() * 0.5
				local off = V3(math.cos(a), 0, math.sin(a))
				spike(token, pos + off * 2.4, h * (0.5 + rand() * 0.15), 1.4, off * 0.45, 1.7, false)
			end
			shake(pos, 0.7)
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
		local scorch = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.05, 1, 1), Color = Color3.fromRGB(20, 18, 26), Transparency = 0.3,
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
			scorch.Transparency = 0.3 + 0.7 * clamp((t - 0.6) / 1, 0, 1)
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

	FX["BlueCombustion:trail"] = function(d, token)
		local pos = d.pos
		if not R.near(pos, 160) then
			return
		end
		local life = d.life or 3.5
		local host = own(token, part({ Transparency = 1, Size = V3(2.6, 0.3, 2.6), CFrame = CF(pos + V3(0, 0.2, 0)) }))
		local fl = blueFlame(host, 1.1, 14, { Shape = Enum.ParticleEmitterShape.Box, Lifetime = NumberRange.new(0.3, 0.55), Acceleration = V3(0, 6, 0) })
		local scorch = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.04, 3.4, 2.6), Color = Color3.fromRGB(18, 16, 24), Transparency = 0.35,
			Material = Enum.Material.Slate, CFrame = CF(pos + V3(0, 0.03, 0)) * CFrame.Angles(0, rand() * TAU, math.pi / 2) }))
		local ember = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.05, 1.8, 1.4), Color = B_MID, Material = Enum.Material.Neon, Transparency = 0.4,
			CFrame = scorch.CFrame + V3(0, 0.01, 0) }))
		every(token, life, function(a)
			fl.Rate = 14 * (1 - a)
			ember.Transparency = 0.4 + 0.6 * a
			scorch.Transparency = 0.35 + 0.65 * clamp((a - 0.6) / 0.4, 0, 1)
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
end
