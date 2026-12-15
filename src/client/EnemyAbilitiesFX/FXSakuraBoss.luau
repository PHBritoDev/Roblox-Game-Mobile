--!nolint
-- Boss final da Sakura (Rei Sakura): Tornado de Petalas e Execucao Aerea (15/12).
-- Linguagem do Rei: petala REAL (corpo grosso, nao confete) em fluxo organizado, magenta profundo + branco-rosa,
-- e a TERRA da clareira (placas, torroes, poeira) quando ele bate. Nada de anel generico nem esfera colorida.
return function(E)
	local FX, R, VFXKit, TEX, SFX = E.FX, E.R, E.VFXKit, E.TEX, E.SFX
	local sfx, shake, rootOf, groundY = E.sfx, E.shake, E.rootOf, E.groundY
	local own, castOf, cleanup, every = R.own, R.castOf, R.cleanup, R.every
	local part, ellipsoid, emitter, ns, light = R.part, R.ellipsoid, R.emitter, R.ns, R.light
	local smooth = R.smooth
	local V3, CF = Vector3.new, CFrame.new
	local sin, cos, rad, clamp, rand = math.sin, math.cos, math.rad, math.clamp, math.random
	local TAU = math.pi * 2
	local Workspace = game:GetService("Workspace")

	local PETALS = { Color3.fromRGB(255, 196, 222), Color3.fromRGB(255, 160, 204), Color3.fromRGB(255, 226, 238), Color3.fromRGB(236, 104, 172) }
	local DEEP = Color3.fromRGB(176, 30, 112)
	local PINK = Color3.fromRGB(255, 120, 196)
	local PINK_W = Color3.fromRGB(255, 236, 246)
	local DUST = Color3.fromRGB(186, 160, 150)

	local function flat(v)
		return V3(v.X, 0, v.Z)
	end
	local function unit(v, fb)
		return if v.Magnitude > 1e-3 then v.Unit else fb
	end
	local function isMe(model)
		return model ~= nil and model == (E.lp and E.lp.Character)
	end
	local function bulkMove(parts, cfs)
		if #parts > 0 then
			Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end

	-- quadro de impacto (so para quem levou): contraste estourado e dessaturado por 2-3 quadros
	local function impactFrame(strength, tint)
		local Lighting = game:GetService("Lighting")
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Parent = Lighting
		local bl = Instance.new("BlurEffect")
		bl.Size = 0
		bl.Parent = Lighting
		local t0 = os.clock()
		local conn
		conn = game:GetService("RunService").PreRender:Connect(function()
			local t = os.clock() - t0
			if t < 0.06 then
				cc.Saturation, cc.Contrast, cc.Brightness = -1, 0.9 * strength, 0.1
				cc.TintColor = tint or Color3.fromRGB(255, 236, 244)
			else
				local e = 1 - clamp((t - 0.06) / 0.45, 0, 1)
				cc.Saturation, cc.Contrast, cc.Brightness = -0.5 * e * e, 0.3 * e * strength, -0.05 * e
				cc.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(255, 214, 230), 0.6 * e)
				bl.Size = 9 * e * e
			end
			if t > 0.52 then
				conn:Disconnect()
				cc:Destroy()
				bl:Destroy()
			end
		end)
	end

	-- cor do chao onde o golpe cai (terreno ou peca): as placas e torroes sao da propria clareira
	local function groundHit(pos)
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		local ex = { R.folder, VFXKit.folder() }
		local ef = Workspace:FindFirstChild("DreamcoreRPGEnemies")
		if ef then
			table.insert(ex, ef)
		end
		local pl = E.lp and E.lp.Character
		if pl then
			table.insert(ex, pl)
		end
		rp.FilterDescendantsInstances = ex
		local hit = Workspace:Raycast(pos + V3(0, 8, 0), V3(0, -30, 0), rp)
		if not hit then
			return pos, Color3.fromRGB(90, 110, 70), Enum.Material.Ground
		end
		local col
		if hit.Instance:IsA("Terrain") then
			local ok, c = pcall(function()
				return Workspace.Terrain:GetMaterialColor(hit.Material)
			end)
			col = if ok then c else Color3.fromRGB(90, 110, 70)
		else
			col = hit.Instance.Color
		end
		return hit.Position, col, hit.Material
	end

	-- =================================================================================
	-- TORNADO DE PETALAS
	-- Volume = 3 camadas que giram em velocidades diferentes: (1) petalas grossas em ciclo de vida (entram pelo chao em
	-- espiral, sobem pelo funil, saem pelo topo e voltam); (2) fitas de vento (Trails em pontos orbitando rapido); (3)
	-- coluna interna de petalas e nevoa subindo. Base: poeira e petalas do chao sendo arrastadas.
	-- =================================================================================
	local H = 30
	local function funnelR(u)
		return 2.4 + 10.5 * u ^ 1.3
	end
	-- faixa de vento: anel feito de 2 Beams curvos (Bezier ~ semicirculo) com textura correndo; empilhadas formam o funil
	local function windBand(host, color, emission, width)
		local B = {}
		for side = 1, 2 do
			local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
			a0.Parent, a1.Parent = host, host
			local bm = Instance.new("Beam")
			bm.Attachment0, bm.Attachment1 = a0, a1
			bm.Texture = TEX.Trail
			bm.TextureMode = Enum.TextureMode.Stretch
			bm.TextureSpeed = 1.2
			bm.TextureLength = 1
			bm.Color = ColorSequence.new(color)
			bm.LightEmission = emission
			bm.LightInfluence = 0.3
			bm.Brightness = 1.6
			bm.FaceCamera = true
			bm.Segments = 18
			bm.Width0, bm.Width1 = width, width
			bm.Parent = host
			B[side] = { a0 = a0, a1 = a1, bm = bm }
		end
		return B
	end
	local function placeBand(B, center, r, ang, tilt, transp)
		local k = r * 4 / 3
		for side = 1, 2 do
			local h = B[side]
			local base = ang + (side - 1) * math.pi
			local dirA = V3(cos(base), 0, sin(base))
			local dirB = -dirA
			local tang = V3(-sin(base), 0, cos(base))
			local up = V3(0, tilt, 0)
			local pA = center + dirA * r + up * dirA.X
			local pB = center + dirB * r + up * dirB.X
			h.a0.WorldCFrame = CFrame.fromMatrix(pA, tang, V3(0, 1, 0))
			h.a1.WorldCFrame = CFrame.fromMatrix(pB, -tang, V3(0, 1, 0))
			h.bm.CurveSize0, h.bm.CurveSize1 = k, k
			h.bm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, math.min(1, transp + 0.25)), NumberSequenceKeypoint.new(0.5, transp), NumberSequenceKeypoint.new(1, math.min(1, transp + 0.25)) })
		end
	end

	-- aviso: o chao gira onde o tornado vai nascer (espiral de petalas se fechando + poeira)
	FX["PetalTornado:windup"] = function(d, token)
		local c0 = d.pos
		if typeof(c0) ~= "Vector3" then
			return
		end
		local c = castOf(token)
		c.maxLife = 14
		local dur = tonumber(d.dur) or 0.9
		local k = R.detail(c0, false)
		local n = math.floor(14 + 14 * k)
		local cards, items = {}, {}
		for i = 1, n do
			local p = ellipsoid({ Size = V3(0.9, 0.12, 1.5), Color = PETALS[rand(1, #PETALS)] })
			own(token, p)
			table.insert(cards, p)
			table.insert(items, { a = i / n * TAU, r = 7 + rand() * 7, s = 0.7 + rand() * 0.6 })
		end
		local cfs = table.create(n)
		every(token, dur + 0.05, function(a, dt)
			local q = smooth(a)
			for i, it in ipairs(items) do
				it.a += dt * (2 + 5 * q)
				local rr = it.r * (1 - 0.65 * q)
				local p = c0 + V3(cos(it.a) * rr, 0.25 + q * 1.5 * it.s, sin(it.a) * rr)
				cfs[i] = CFrame.lookAt(p, p + V3(-sin(it.a), 0.3, cos(it.a))) * CFrame.Angles(0, 0, it.a * 2)
			end
			bulkMove(cards, cfs)
		end, function()
			for _, p in ipairs(cards) do
				p:Destroy()
			end
		end)
		for i = 1, 3 do
			task.delay((i - 1) * dur / 3, function()
				if R.casts[token] then
					for j = 1, 6 do
						local ang = j / 6 * TAU
						local od = V3(-sin(ang), 0.05, cos(ang))
						VFXKit.emit("Smoke", c0 + V3(cos(ang), 0, sin(ang)) * 8 + V3(0, 0.5, 0), 1, DUST, od)
					end
				end
			end)
		end
		local r = rootOf(d.enemy)
		if r then
			sfx(SFX.Swing, r.Position, 0.7, 0.42)
		end
		sfx(SFX.Dash, c0, 0.5, 0.35)
	end

	FX["PetalTornado:spawn"] = function(d, token)
		local c0 = d.pos
		local boss = d.enemy
		if typeof(c0) ~= "Vector3" then
			return
		end
		local c = castOf(token)
		c.keep = true
		c.maxLife = 16
		local dur = tonumber(d.dur) or 3.4
		task.delay(dur + 3, function()
			cleanup(token)
		end)
		local k = R.detail(c0, false)
		local T = { pos = c0, dead = false }
		c.data.tornado = T
		local function center()
			local m = boss
			local v = m and m.Parent and m:GetAttribute("VortexPos")
			if typeof(v) == "Vector3" then
				T.pos = T.pos:Lerp(v, 0.25)
			end
			return T.pos
		end
		-- (1) petalas grossas em ciclo de vida
		local n = math.floor(50 + 80 * k)
		local cards, items = {}, {}
		for i = 1, n do
			local s = 0.9 + rand() * 1.1
			local p = ellipsoid({ Size = V3(1.0 * s, 0.14, 1.7 * s), Color = PETALS[rand(1, #PETALS)],
				Material = if rand() < 0.05 then Enum.Material.Neon else Enum.Material.SmoothPlastic })
			own(token, p)
			table.insert(cards, p)
			-- fase: 0..0.25 entrando pelo chao, 0.25..1 subindo pelo funil
			table.insert(items, { ph = rand(), a = rand() * TAU, spd = 0.22 + rand() * 0.14, rj = 0.75 + rand() * 0.45, roll = rand() * TAU, s = s })
		end
		T.cards, T.items = cards, items
		-- (2) fitas de vento
		local host = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(c0) }))
		local winds = {}
		for i = 1, math.floor(3 + 3 * k) do
			local tr, a0, a1 = R.trail(host, 0.7, { Texture = TEX.Trail, LightEmission = 0.6, Brightness = 2, Lifetime = 0.32, FaceCamera = true,
				Color = ColorSequence.new(PINK_W, PINK), Transparency = NumberSequence.new(0.35, 1), MinLength = 0.05 })
			table.insert(winds, { a0 = a0, a1 = a1, u = (i - 0.5) / (3 + 3 * k), a = rand() * TAU, w = 7 + rand() * 3 })
		end
		-- (2b) faixas de vento empilhadas: casca externa clara e funil interno escuro (profundidade)
		local bands = {}
		local nb = if k > 0.6 then 8 else 5
		for i = 1, nb do
			local u = (i - 0.5) / nb
			table.insert(bands, { B = windBand(host, PINK_W:Lerp(PINK, u * 0.5), 0.7, 1.2 + 2.2 * u), u = u, ang = rand() * TAU, w = 5.5 - 2.5 * u, tr = 0.36 + 0.2 * u, rk = 1.05 })
			if i % 2 == 0 then
				table.insert(bands, { B = windBand(host, DEEP, 0.1, 1.6 + 2 * u), u = u, ang = rand() * TAU, w = -(4 - 2 * u), tr = 0.35, rk = 0.62 })
			end
		end
		-- (3) coluna interna: petalas e nevoa subindo
		local core = own(token, part({ Transparency = 1, Size = V3(3, 1, 3), CFrame = CF(c0) }))
		local rise = emitter(core, { Texture = TEX.Petal, Color = ColorSequence.new(PINK, PINK_W), LightEmission = 0.25, LightInfluence = 0.6,
			Size = ns(0.6, 0.35), Lifetime = NumberRange.new(0.9, 1.3), Speed = NumberRange.new(16, 26), SpreadAngle = Vector2.new(9, 9),
			Rate = math.floor(25 + 35 * k), RotSpeed = NumberRange.new(-400, 400), Rotation = NumberRange.new(0, 360), Shape = Enum.ParticleEmitterShape.Box })
		local haze = emitter(core, { Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(255, 190, 226), DEEP), LightEmission = 0.15,
			LightInfluence = 0.6, Size = ns(3, 7), Transparency = ns(0.72, 1), Lifetime = NumberRange.new(1, 1.5), Speed = NumberRange.new(10, 16),
			SpreadAngle = Vector2.new(14, 14), Rate = math.floor(6 + 8 * k), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-90, 90) })
		-- base: poeira arrastada em volta
		local skirt = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(c0) }))
		local dust = emitter(skirt, { Texture = TEX.Smoke, Color = ColorSequence.new(DUST), LightEmission = 0, LightInfluence = 0.9, Size = ns(2.5, 6),
			Transparency = ns(0.6, 1), Lifetime = NumberRange.new(0.7, 1.1), Speed = NumberRange.new(8, 14), Rate = math.floor(10 + 12 * k),
			SpreadAngle = Vector2.new(180, 6), EmissionDirection = Enum.NormalId.Top, Shape = Enum.ParticleEmitterShape.Disc,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
			Rotation = NumberRange.new(0, 360) })
		skirt.Size = V3(18, 0.2, 18)
		local lt = light(core, PINK, 26, 2.5)
		local cfs = table.create(n)
		local soundAcc = 0
		every(token, dur, function(a, dt, t)
			if T.dead then
				return
			end
			local cp = center()
			local grow = smooth(clamp(t / 0.45, 0, 1))
			local fade = clamp((a - 0.95) / 0.05, 0, 1)
			for i, it in ipairs(items) do
				it.ph = (it.ph + dt * it.spd) % 1
				local ph = it.ph
				local pos, tang
				if ph < 0.25 then
					-- entrando: espiral no chao do raio externo ao pe do funil
					local q = ph / 0.25
					local rr = (14 - 11.5 * q) * it.rj
					it.a += dt * (2.5 + 4 * q)
					pos = cp + V3(cos(it.a) * rr, 0.3 + q * 0.6, sin(it.a) * rr)
				else
					local u = (ph - 0.25) / 0.75
					local rr = funnelR(u) * it.rj * grow
					it.a += dt * (6.5 - 3.5 * u)
					pos = cp + V3(cos(it.a) * rr, 0.8 + u * H * grow, sin(it.a) * rr)
				end
				tang = V3(-sin(it.a), 0.35, cos(it.a))
				it.roll += dt * 7
				cfs[i] = CFrame.lookAt(pos, pos + tang) * CFrame.Angles(0, 0, it.roll)
			end
			bulkMove(cards, cfs)
			for _, Bd in ipairs(bands) do
				Bd.ang += dt * Bd.w
				local y = 0.8 + Bd.u * H * grow
				placeBand(Bd.B, cp + V3(0, y, 0), funnelR(Bd.u) * Bd.rk * grow + 0.3, Bd.ang, 0.9 * sin(t * 2 + Bd.u * 6), clamp(Bd.tr + fade, 0, 1))
			end
			for _, W in ipairs(winds) do
				W.a += dt * W.w
				local u = (W.u + t * 0.25) % 1
				local rr = funnelR(u) * 1.15 * grow
				local p = cp + V3(cos(W.a) * rr, 1 + u * H * grow, sin(W.a) * rr)
				W.a0.WorldPosition = p + V3(0, 0.35, 0)
				W.a1.WorldPosition = p - V3(0, 0.35, 0)
			end
			core.CFrame = CF(cp + V3(0, 1, 0))
			skirt.CFrame = CF(cp + V3(0, 0.3, 0))
			lt.Brightness = 2.5 * grow * (1 - fade)
			soundAcc += dt
			if soundAcc > 0.45 then
				soundAcc = 0
				sfx(SFX.Dash, cp + V3(0, 6, 0), 0.45, 0.32 + rand() * 0.06)
			end
		end)
		T.bands = bands
		T.stop = function()
			for _, Bd in ipairs(bands) do
				for _, h in ipairs(Bd.B) do
					h.bm.Enabled = false
				end
			end
			rise.Enabled = false
			haze.Enabled = false
			dust.Enabled = false
			for _, W in ipairs(winds) do
				W.a0.Parent = nil
			end
		end
		sfx(SFX.HeavyImpact, c0, 0.6, 0.55)
		shake(c0, 0.7)
	end

	-- alguem foi erguido para dentro do funil: petalas estouram em volta do corpo
	FX["PetalTornado:catch"] = function(d, token)
		local tr = rootOf(d.target)
		if not tr then
			return
		end
		VFXKit.emit("Petals", tr.Position, 14, PINK, V3(0, 1, 0))
		sfx(SFX.Swing, tr.Position, 0.8, 0.55)
		if isMe(d.target) then
			VFXKit.shake(1.1, 6)
			VFXKit.screenFlash(PINK_W, 0.25, 0.2)
		end
	end

	-- explosao: cada petala sai pela tangente + para fora (o giro continua na explosao), poeira em anel pelo chao
	FX["PetalTornado:burst"] = function(d, token)
		local c = castOf(token)
		local T = c.data.tornado
		local pos = if T then T.pos else d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local k = R.detail(pos, false)
		if T and not T.dead then
			T.dead = true
			if T.stop then
				T.stop()
			end
			local cards, items = T.cards, T.items
			local vel, spin = {}, {}
			for i, p in ipairs(cards) do
				local it = items[i]
				local rel = p.Position - pos
				local out = unit(flat(rel), V3(1, 0, 0))
				local tang = V3(-sin(it.a), 0, cos(it.a))
				vel[i] = (out * (18 + rand() * 20) + tang * (14 + rand() * 10) + V3(0, 4 + rand() * 10, 0)) * (if rel.Y > 12 then 0.8 else 1)
				spin[i] = V3(rand() - 0.5, rand() - 0.5, rand() - 0.5) * 18
			end
			local cfs = table.create(#cards)
			every(token, 1.2, function(a, dt)
				for i, p in ipairs(cards) do
					vel[i] = vel[i] * (1 - 2.2 * dt) + V3(0, -9 * dt, 0)
					local cf = p.CFrame
					cfs[i] = (cf + vel[i] * dt) * CFrame.Angles(spin[i].X * dt, spin[i].Y * dt, spin[i].Z * dt)
					p.Transparency = clamp((a - 0.55) / 0.45, 0, 1)
				end
				bulkMove(cards, cfs)
			end, function()
				for _, p in ipairs(cards) do
					p:Destroy()
				end
			end)
		end
		-- frente de petalas correndo pelo chao (onda organica, nao anel)
		local gy = groundY(pos)
		local nW = math.floor(16 + 16 * k)
		for i = 1, nW do
			local ang = i / nW * TAU + rand() * 0.2
			local od = V3(cos(ang), 0, sin(ang))
			local p = ellipsoid({ Size = V3(1.1, 0.12, 1.9), Color = PETALS[rand(1, #PETALS)] })
			own(token, p)
			local dist = 12 + rand() * 6
			every(token, 0.7, function(a)
				local q = 1 - (1 - a) ^ 3
				local pp = V3(pos.X, gy + 0.4 + sin(a * math.pi) * 1.2, pos.Z) + od * (2 + dist * q)
				p.CFrame = CFrame.lookAt(pp, pp + od) * CFrame.Angles(0, 0, a * 8)
				p.Transparency = clamp((a - 0.5) / 0.5, 0, 1)
			end, function()
				p:Destroy()
			end)
			if i % 3 == 0 then
				VFXKit.emit("Smoke", V3(pos.X, gy + 0.6, pos.Z) + od * 3, 1, DUST, od)
			end
		end
		VFXKit.emit("Petals", pos + V3(0, 6, 0), math.floor(24 + 24 * k), PINK, V3(0, 1, 0))
		local fP, fBB, fImg = VFXKit.billboard("VortexBurst", pos + V3(0, 6, 0), 10, TEX.Flare, PINK_W, 4)
		own(token, fP)
		every(token, 0.25, function(a)
			fBB.Size = UDim2.fromScale(5 + 16 * a, 5 + 16 * a)
			fImg.ImageTransparency = a
		end, function()
			fP:Destroy()
		end)
		shake(pos, 1.6)
		sfx(SFX.HeavyImpact, pos, 1, 0.5)
		sfx(SFX.Hit, pos, 0.8, 0.6)
	end

	-- =================================================================================
	-- EXECUCAO AEREA
	-- =================================================================================
	-- o corpo do Rei se desfaz em petalas (nuvem com o formato do corpo) e o rastro de petalas liga os dois pontos
	FX["AerialExecution:vanish"] = function(d, token)
		local from = d.from
		if typeof(from) ~= "Vector3" then
			return
		end
		local c = castOf(token)
		c.maxLife = 12
		c.data.lastPos = from
		local k = R.detail(from, false)
		local host = own(token, part({ Transparency = 1, Size = V3(4, 8, 3), CFrame = CF(from) }))
		local pe = emitter(host, { Texture = TEX.Petal, Color = ColorSequence.new(PINK, DEEP), LightEmission = 0.3, LightInfluence = 0.6,
			Size = ns(0.8, 0.3), Lifetime = NumberRange.new(0.45, 0.8), Speed = NumberRange.new(4, 12), SpreadAngle = Vector2.new(180, 180),
			Drag = 3, RotSpeed = NumberRange.new(-400, 400), Rotation = NumberRange.new(0, 360), Shape = Enum.ParticleEmitterShape.Box,
			Acceleration = V3(0, 6, 0) })
		pe:Emit(math.floor(30 + 30 * k))
		task.delay(1, function()
			host:Destroy()
		end)
		sfx(SFX.Dash, from, 0.8, 1.25)
	end

	FX["AerialExecution:appear"] = function(d, token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local c = castOf(token)
		c.maxLife = 12
		local k = R.detail(pos, false)
		local from = c.data.lastPos or pos
		c.data.lastPos = pos
		-- rastro: fita de petalas do ponto antigo ao novo (curva), some rapido
		local h0 = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(from) }))
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Parent, a1.Parent = h0, h0
		a0.WorldPosition, a1.WorldPosition = from, pos
		local bm = Instance.new("Beam")
		bm.Attachment0, bm.Attachment1 = a0, a1
		bm.Texture = TEX.Trail
		bm.TextureMode = Enum.TextureMode.Stretch
		bm.TextureSpeed = 3
		bm.Color = ColorSequence.new(DEEP, PINK_W)
		bm.LightEmission = 0.8
		bm.LightInfluence = 0
		bm.FaceCamera = true
		bm.Segments = 14
		bm.Width0, bm.Width1 = 0.4, 2.2
		bm.CurveSize0, bm.CurveSize1 = 4, -4
		bm.Parent = h0
		every(token, 0.3, function(a)
			bm.Transparency = NumberSequence.new(clamp(0.1 + a, 0, 1))
			bm.Width1 = 2.2 * (1 - a)
		end, function()
			h0:Destroy()
		end)
		-- o corpo se recompoe: petalas convergem
		local host = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(pos) }))
		local conv = emitter(host, { Texture = TEX.Petal, Color = ColorSequence.new(PINK_W, PINK), LightEmission = 0.4, LightInfluence = 0.5,
			Size = ns(0.7, 0.2), Lifetime = NumberRange.new(0.18, 0.26), Speed = NumberRange.new(-34, -26), Shape = Enum.ParticleEmitterShape.Sphere,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, RotSpeed = NumberRange.new(-400, 400) })
		host.Size = V3(9, 9, 9)
		conv:Emit(math.floor(24 + 24 * k))
		task.delay(0.6, function()
			host:Destroy()
		end)
		-- clarao nos olhos (aviso de golpe: curto e claro)
		local r = rootOf(d.enemy)
		local eye = if r then r.Position + V3(0, 3.2, 0) + (if typeof(d.look) == "Vector3" then flat(d.look) * 1.2 else V3()) else pos
		local fP, fBB, fImg = VFXKit.billboard("KingGlint", eye, 4, TEX.Flare, PINK_W, 6)
		own(token, fP)
		every(token, 0.22, function(a)
			local s = 1 + 4 * sin(a * math.pi)
			fBB.Size = UDim2.fromScale(s, s)
			fImg.Rotation = 45 + a * 90
			fImg.ImageTransparency = a ^ 2
		end, function()
			fP:Destroy()
		end)
		if d.kind == "above" then
			-- sombra do golpe no chao: mancha escura que cresce onde o corpo vai cair (leitura para todos)
			local tr = rootOf(d.target)
			local at = if tr then tr.Position else pos
			local gp = groundHit(at)
			local sh = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.06, 1, 1), Color = Color3.fromRGB(30, 8, 20),
				Material = Enum.Material.SmoothPlastic, Transparency = 0.3, CFrame = CF(gp + V3(0, 0.08, 0)) * CFrame.Angles(0, 0, math.pi / 2) }))
			every(token, 0.5, function(a)
				local s = 2 + 9 * smooth(clamp(a / 0.4, 0, 1))
				sh.Size = V3(0.06, s, s)
				sh.Transparency = 0.3 + 0.7 * clamp((a - 0.6) / 0.4, 0, 1)
			end, function()
				sh:Destroy()
			end)
			if isMe(d.target) then
				VFXKit.shake(0.6, 8)
			end
		end
		sfx(SFX.Swing, pos, 0.9, if d.kind == "above" then 0.6 else 1.35)
	end

	-- ascendente: coluna de petalas sobe do chao junto com o corpo (e uma linha vertical rasga o ar)
	FX["AerialExecution:uppercut"] = function(d, token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local k = R.detail(pos, false)
		local gp = groundHit(pos)
		local host = own(token, part({ Transparency = 1, Size = V3(2.5, 0.4, 2.5), CFrame = CF(gp + V3(0, 0.3, 0)) }))
		local col = emitter(host, { Texture = TEX.Petal, Color = ColorSequence.new(PINK_W, PINK), LightEmission = 0.3, LightInfluence = 0.5,
			Size = ns(0.8, 0.3), Lifetime = NumberRange.new(0.35, 0.6), Speed = NumberRange.new(34, 52), SpreadAngle = Vector2.new(10, 10),
			RotSpeed = NumberRange.new(-500, 500), Rotation = NumberRange.new(0, 360), Shape = Enum.ParticleEmitterShape.Box, Drag = 1.5 })
		col:Emit(math.floor(26 + 26 * k))
		task.delay(1, function()
			host:Destroy()
		end)
		VFXKit.streakLine(gp + V3(0, 9, 0), V3(0, 1, 0), 22, PINK_W, 0.22)
		for j = 1, 8 do
			local ang = j / 8 * TAU
			VFXKit.emit("Smoke", gp + V3(cos(ang), 0.4, sin(ang)) * 1.5, 1, DUST, V3(cos(ang), 0.2, sin(ang)))
		end
		if d.hit and isMe(d.target) then
			VFXKit.hitStop(0.08)
			VFXKit.shake(1.4, 7)
			VFXKit.screenFlash(PINK_W, 0.3, 0.15)
		elseif d.hit then
			shake(pos, 0.6)
		end
		sfx(if d.hit then SFX.Hit else SFX.Swing, pos, 0.9, if d.hit then 0.7 else 1.1)
	end

	-- descida: rastro grosso do Rei ate o chao
	FX["AerialExecution:slamStart"] = function(d, token)
		local from, to = d.from, d.to
		if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" then
			return
		end
		local r = rootOf(d.enemy)
		if r then
			local tr = R.trail(r, 3, { Texture = TEX.Trail, LightEmission = 0.8, Brightness = 2.5, Lifetime = 0.25, FaceCamera = true,
				Color = ColorSequence.new(PINK_W, DEEP), Transparency = NumberSequence.new(0.2, 1) })
			own(token, tr)
			own(token, tr.Attachment0)
			own(token, tr.Attachment1)
			task.delay(0.6, function()
				tr.Enabled = false
			end)
		end
		VFXKit.streakLine((from + to) * 0.5, to - from, (to - from).Magnitude + 6, PINK_W, 0.2)
		sfx(SFX.Dash, from, 1, 0.55)
	end

	-- placas do chao: levantam inclinadas para fora formando a borda da cratera, tremem e afundam depois
	local function slabRing(token, center, col, mat, r0, n, delayPer, lift)
		for i = 1, n do
			local ang = i / n * TAU + rand() * 0.25
			local od = V3(cos(ang), 0, sin(ang))
			local w = 2.2 + rand() * 1.8
			local L = 2.6 + rand() * 2.2
			local sl = part({ Size = V3(w, 0.9 + rand() * 0.6, L), Color = col:Lerp(Color3.fromRGB(60, 44, 36), 0.25 + rand() * 0.25),
				Material = if mat == Enum.Material.Grass or mat == Enum.Material.LeafyGrass then Enum.Material.Ground else Enum.Material.Slate })
			own(token, sl)
			local top = part({ Size = V3(w, 0.2, L), Color = col, Material = Enum.Material.Grass })
			own(token, top)
			local base = center + od * (r0 + L * 0.5)
			local tilt = rad(28 + rand() * 30) * lift
			local dl = (i % 3) * 0.02 + delayPer * (i / n)
			every(token, 3.4, function(a, _, t)
				local q = clamp((t - dl) / 0.12, 0, 1)
				local up = R.backOut(q)
				local sink = clamp((a - 0.75) / 0.25, 0, 1)
				local cf = CFrame.lookAt(base, base + od) * CF(0, -0.4 + 0.9 * up * (1 - sink) - 1.4 * sink, 0)
					* CFrame.Angles(-tilt * up, 0, (rand() - 0.5) * 0.02)
				sl.CFrame = cf
				top.CFrame = cf * CF(0, sl.Size.Y * 0.5 + 0.08, 0)
				local tr = if q <= 0 then 1 else 0
				sl.Transparency = math.max(tr, sink)
				top.Transparency = math.max(tr, sink)
			end, function()
				sl:Destroy()
				top:Destroy()
			end)
		end
	end
	-- torroes e pedras: voam, giram, quicam uma vez
	local function clods(token, center, col, n, power)
		for i = 1, n do
			local sz = V3(0.5 + rand() * 0.9, 0.4 + rand() * 0.6, 0.5 + rand() * 0.9)
			local p = part({ Size = sz, Color = col:Lerp(Color3.fromRGB(120, 96, 78), 0.2 + rand() * 0.35), Material = Enum.Material.Ground })
			own(token, p)
			local ang = rand() * TAU
			local v = V3(cos(ang), 1.2 + rand() * 1.4, sin(ang)).Unit * (20 + rand() * 22) * power
			local spin = V3(rand() - 0.5, rand() - 0.5, rand() - 0.5) * 20
			local x = center + V3(cos(ang), 0.5, sin(ang)) * 1.5
			local rot = CFrame.Angles(rand() * 6, rand() * 6, rand() * 6)
			local gy = center.Y
			local bounced, rest = false, false
			every(token, 2.6, function(a, dt)
				if not rest then
					v += V3(0, -85, 0) * dt
					x += v * dt
					rot = rot * CFrame.Angles(spin.X * dt, spin.Y * dt, spin.Z * dt)
					if x.Y < gy + sz.Y * 0.5 and v.Y < 0 then
						x = V3(x.X, gy + sz.Y * 0.5, x.Z)
						if not bounced and v.Y < -8 then
							bounced = true
							v = V3(v.X * 0.4, -v.Y * 0.28, v.Z * 0.4)
							spin *= 0.4
						else
							rest = true
						end
					end
				end
				p.CFrame = CF(x) * rot
				p.Transparency = clamp((a - 0.75) / 0.25, 0, 1)
			end, function()
				p:Destroy()
			end)
		end
	end

	FX["AerialExecution:slam"] = function(d, token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local c = castOf(token)
		c.keep = true
		c.maxLife = 12
		task.delay(4.5, function()
			cleanup(token)
		end)
		local k = R.detail(pos, false)
		local gp, col, mat = groundHit(pos)
		-- 1) contato: clarao curto e coluna de poeira
		local fP, fBB, fImg = VFXKit.billboard("KingSlam", gp + V3(0, 2, 0), 10, TEX.Burst, PINK_W, 4)
		own(token, fP)
		every(token, 0.2, function(a)
			fBB.Size = UDim2.fromScale(6 + 14 * a, 6 + 14 * a)
			fImg.ImageTransparency = a
		end, function()
			fP:Destroy()
		end)
		-- 2) o chao quebra: cratera escura, placas levantam em volta, rachaduras
		local crater = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.3, 1, 1), Color = col:Lerp(Color3.fromRGB(30, 22, 18), 0.6),
			Material = Enum.Material.Ground, CFrame = CF(gp + V3(0, 0.02, 0)) * CFrame.Angles(0, 0, math.pi / 2) }))
		every(token, 3.6, function(a)
			local s = 7.5 * R.backOut(clamp(a * 18, 0, 1))
			crater.Size = V3(0.3, s, s)
			crater.Transparency = clamp((a - 0.8) / 0.2, 0, 1)
		end)
		local cr, labels = VFXKit.plane("KingCrack", CF(gp + V3(0, 0.12, 0)) * CFrame.Angles(0, rand() * TAU, 0), Vector2.new(22, 22), TEX.Crack,
			Color3.fromRGB(40, 14, 26), 1)
		own(token, cr)
		for _, img in ipairs(labels) do
			img.Parent.LightInfluence = 1
		end
		every(token, 3.6, function(a)
			for _, img in ipairs(labels) do
				img.ImageTransparency = clamp((a - 0.75) / 0.25, 0, 1)
			end
		end)
		slabRing(token, gp, col, mat, 3.2, math.floor(8 + 6 * k), 0.08, 1)
		clods(token, gp, col, math.floor(6 + 10 * k), 1)
		-- 3) poeira e petalas correndo pelo chao em todas as direcoes
		for j = 1, math.floor(10 + 8 * k) do
			local ang = j / (10 + 8 * k) * TAU
			local od = V3(cos(ang), 0.15, sin(ang))
			VFXKit.emit("Smoke", gp + V3(cos(ang), 0.8, sin(ang)) * 3, 1, DUST, od)
		end
		VFXKit.emit("Petals", gp + V3(0, 1, 0), math.floor(20 + 20 * k), PINK, V3(0, 1, 0))
		VFXKit.emit("Shards", gp + V3(0, 1, 0), math.floor(8 + 8 * k), col, V3(0, 1, 0))
		-- 4) camera e som
		if isMe(d.target) then
			VFXKit.hitStop(0.16)
			VFXKit.shake(3, 4.5)
			VFXKit.screenFlash(Color3.new(1, 1, 1), 0.5, 0.12)
			impactFrame(1.1)
		else
			shake(gp, 2.2)
		end
		sfx(SFX.HeavyImpact, gp, 1, 0.42)
		sfx(SFX.WoodLand, gp, 1, 0.4)
		sfx(SFX.Hit, gp, 0.9, 0.5)
	end

	-- furia: segunda onda — um anel de placas mais largo se levanta em sequencia ao redor da cratera
	FX["AerialExecution:aftershock"] = function(d, token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local k = R.detail(pos, false)
		local gp, col, mat = groundHit(pos)
		slabRing(token, gp, col, mat, (tonumber(d.r) or 20) * 0.55, math.floor(12 + 8 * k), 0.35, 0.8)
		clods(token, gp, col, math.floor(4 + 6 * k), 0.7)
		shake(gp, 1.4)
		sfx(SFX.HeavyImpact, gp, 0.8, 0.55)
	end
end
