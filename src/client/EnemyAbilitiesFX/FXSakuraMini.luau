--!nolint
-- Mini boss da Sakura (Espirito das Raizes): agarrao com a cauda + arremesso contra arvore e Corte Duplo em X.
-- Linguagem: raiz (vinho escuro, casca, filamentos) + petala (magenta/rosa). Nada de anel generico.
return function(E)
	local FX, R, VFXKit, TEX, SFX = E.FX, E.R, E.VFXKit, E.TEX, E.SFX
	local sfx, shake, rootOf, groundY = E.sfx, E.shake, E.rootOf, E.groundY
	local own, castOf, cleanup, every = R.own, R.castOf, R.cleanup, R.every
	local part, ellipsoid, emitter, ns, light = R.part, R.ellipsoid, R.emitter, R.ns, R.light
	local smooth, seg = R.smooth, R.seg
	local V3, CF = Vector3.new, CFrame.new
	local sin, cos, rad, clamp, rand = math.sin, math.cos, math.rad, math.clamp, math.random
	local TAU = math.pi * 2
	local Workspace = game:GetService("Workspace")

	local ROOT = Color3.fromRGB(96, 22, 52)
	local ROOT_L = Color3.fromRGB(150, 40, 86)
	local PINK = Color3.fromRGB(255, 120, 196)
	local PINK_W = Color3.fromRGB(255, 232, 244)
	local BARK = Color3.fromRGB(92, 60, 48)

	local function flat(v)
		return V3(v.X, 0, v.Z)
	end
	local function unit(v, fb)
		return if v.Magnitude > 1e-3 then v.Unit else fb
	end

	-- ============== AGARRAO COM A CAUDA ==============
	FX["TailTreeThrow:windup"] = function(d, token)
		local c = castOf(token)
		c.maxLife = 12
		local r = rootOf(d.enemy)
		if not r then
			return
		end
		local dur = tonumber(d.dur) or 0.9
		local k = R.detail(r.Position, false)
		-- filamentos de raiz rastejando no chao a frente: mostram a direcao do bote (aviso legivel)
		local n = math.floor(3 + 3 * k)
		for i = 1, n do
			local seg0 = own(token, part({ Size = V3(0.25, 0.18, 0.1), Color = ROOT, Material = Enum.Material.SmoothPlastic }))
			local spread = (i - (n + 1) / 2) * 0.12
			every(token, dur, function(a)
				local rr = rootOf(d.enemy)
				if not rr then
					return
				end
				local look = unit(flat(rr.CFrame.LookVector), V3(0, 0, -1))
				local dir = (CFrame.Angles(0, spread, 0) * CF(look)).Position.Unit
				local o = rr.Position - V3(0, 3, 0)
				local gy = groundY(o)
				local a0 = V3(o.X, gy + 0.1, o.Z)
				local len = 22 * smooth(a)
				local tip = a0 + dir * len
				seg0.Size = V3(0.3 - i * 0.02, 0.18, math.max(0.1, len))
				seg0.CFrame = CFrame.lookAt((a0 + tip) * 0.5, tip)
				seg0.Transparency = 0.1 + 0.6 * a
			end)
		end
		sfx(SFX.Swing, r.Position, 0.45, 0.45)
	end

	FX["TailTreeThrow:miss"] = function(d, token)
		local r = rootOf(d.enemy)
		if r then
			local p = r.Position + r.CFrame.LookVector * 14
			VFXKit.emit("Smoke", V3(p.X, groundY(p) + 0.5, p.Z), 6, Color3.fromRGB(160, 130, 110))
			sfx(SFX.WoodLand, p, 0.5, 0.9)
		end
	end

	-- a cauda enrola o corpo: espiral de gomos que aperta, folhas/petalas espremidas, tremor do esforco
	FX["TailTreeThrow:hold"] = function(d, token)
		local target = d.target
		local dur = tonumber(d.dur) or 1
		local tr = rootOf(target)
		if not tr then
			return
		end
		local k = R.detail(tr.Position, false)
		local N = math.floor(10 + 8 * k)
		local segs = {}
		for i = 1, N do
			local p = ellipsoid({ Size = V3(1.1, 0.9, 1.4), Color = ROOT:Lerp(ROOT_L, (i % 3) / 3) })
			own(token, p)
			segs[i] = p
		end
		local thorns = {}
		for i = 1, math.floor(N / 2) do
			local th = ellipsoid({ Size = V3(0.18, 0.18, 0.7), Color = PINK_W })
			own(token, th)
			thorns[i] = th
		end
		every(token, dur + 0.15, function(a, _, t)
			local rr = rootOf(target)
			if not rr then
				return
			end
			local squeeze = 1 - 0.35 * smooth(a / 0.4) + 0.05 * sin(t * 30)
			local c0 = rr.Position
			for i, p in ipairs(segs) do
				local q = (i - 1) / (N - 1)
				local ang = q * TAU * 2.2 + t * 2
				local rad0 = 2.3 * squeeze * (0.8 + 0.2 * sin(q * 7))
				local y = -2.2 + q * 4.2
				local pos = c0 + V3(cos(ang) * rad0, y, sin(ang) * rad0)
				local tang = V3(-sin(ang), 0.25, cos(ang))
				local grow = smooth(clamp(a * 3 - q, 0, 1))
				p.CFrame = CFrame.lookAt(pos, pos + tang)
				p.Size = V3(1.1, 0.9, 1.5) * (0.6 + 0.4 * (1 - q)) * grow + V3(0.05, 0.05, 0.05)
				p.Transparency = 1 - grow
				local th = thorns[math.floor(i / 2)]
				if th and i % 2 == 0 then
					local out = (pos - V3(c0.X, pos.Y, c0.Z)).Unit
					th.CFrame = CFrame.lookAt(pos + out * 0.5, pos + out * 2)
					th.Transparency = 1 - grow
				end
			end
		end, function()
			-- a cauda solta o corpo no arremesso: os gomos somem (nao ficam parados no ar)
			for _, p in ipairs(segs) do
				p:Destroy()
			end
			for _, th in ipairs(thorns) do
				th:Destroy()
			end
		end)
		VFXKit.emit("Petals", tr.Position, math.floor(6 + 6 * k), PINK, V3(0, 1, 0))
		shake(tr.Position, 0.6)
		sfx(SFX.WoodLand, tr.Position, 0.7, 0.7)
	end

	FX["TailTreeThrow:throw"] = function(d, token)
		local tr = rootOf(d.target)
		if not tr then
			return
		end
		local c = castOf(token)
		c.keep = true
		task.delay(3, function()
			cleanup(token)
		end)
		-- rastro de petalas e linhas de velocidade atras do corpo arremessado
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position, a1.Position = V3(0, 1.4, 0), V3(0, -1.4, 0)
		a0.Parent, a1.Parent = tr, tr
		own(token, a0)
		own(token, a1)
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = a0, a1
		trail.Texture = TEX.Trail
		trail.Lifetime = 0.35
		trail.FaceCamera = true
		trail.LightEmission = 0.6
		trail.Color = ColorSequence.new(PINK_W, ROOT_L)
		trail.Transparency = NumberSequence.new(0.3, 1)
		trail.Parent = tr
		own(token, trail)
		local pe = emitter(a0, { Texture = TEX.Petal, Color = ColorSequence.new(PINK), LightEmission = 0.2, LightInfluence = 0.6,
			Size = ns(0.5, 0.3), Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(1, 3), Rate = 30,
			RotSpeed = NumberRange.new(-200, 200), Rotation = NumberRange.new(0, 360) })
		own(token, pe)
		task.delay(0.9, function()
			pe.Enabled = false
			trail.Enabled = false
		end)
		sfx(SFX.Dash, tr.Position, 0.8, 0.7)
	end

	-- partes da arvore desenhadas no cliente (renderizador da floresta) perto da base
	local function treeParts(base, scale)
		local out = {}
		local rf = Workspace:FindFirstChild("DreamcoreLocalBlenderForest")
		if not rf or typeof(base) ~= "Vector3" then
			return out
		end
		local rad0 = 7 * (scale or 1) + 4
		for _, p in ipairs(rf:GetDescendants()) do
			if p:IsA("BasePart") then
				local dd = V3(p.Position.X - base.X, 0, p.Position.Z - base.Z).Magnitude
				if dd < rad0 and p.Position.Y > base.Y - 3 and p.Position.Y < base.Y + 120 then
					table.insert(out, p)
				end
			end
		end
		return out
	end

	FX["TailTreeThrow:impact"] = function(d, token)
		local pos, dir, force = d.pos, d.dir, tonumber(d.force) or 0.5
		if typeof(pos) ~= "Vector3" then
			return
		end
		dir = if typeof(dir) == "Vector3" then dir else V3(0, 0, -1)
		local k = R.detail(pos, false)
		-- lascas de casca, poeira, rachadura no tronco e chuva de petalas da copa
		VFXKit.emit("Shards", pos, math.floor(6 + 10 * force), BARK, -dir)
		VFXKit.emit("Smoke", pos, math.floor(3 + 5 * force), Color3.fromRGB(170, 140, 120))
		local base = d.base
		if typeof(base) == "Vector3" then
			local top = base + V3(0, 18, 0)
			for i = 1, math.floor(2 + 4 * k) do
				task.delay(i * 0.08, function()
					VFXKit.emit("Petals", top + V3(rand() * 10 - 5, rand() * 6, rand() * 10 - 5), 6, PINK, V3(0, -1, 0))
				end)
			end
			-- tronco treme (so visual, rapido)
			local parts = treeParts(base, d.tree and d.tree:GetAttribute("TreeScale"))
			local orig = {}
			for _, p in ipairs(parts) do
				orig[p] = p.CFrame
			end
			local axis = V3(dir.Z, 0, -dir.X)
			every(token, 0.6, function(a)
				local ang = sin(a * 30) * 0.025 * force * (1 - a)
				for p, cf in pairs(orig) do
					if p.Parent then
						local rel = cf.Position - base
						p.CFrame = CF(base) * CFrame.fromAxisAngle(axis, ang) * CF(rel) * (cf - cf.Position)
					end
				end
			end, function()
				for p, cf in pairs(orig) do
					if p.Parent and not p:GetAttribute("Fallen") then
						p.CFrame = cf
					end
				end
			end)
		end
		local fP, fBB, fImg = VFXKit.billboard("TreeHit", pos, 5, TEX.Burst, PINK_W, 3)
		own(token, fP)
		every(token, 0.2, function(a)
			fBB.Size = UDim2.fromScale(3 + 6 * a, 3 + 6 * a)
			fImg.ImageTransparency = a
		end, function()
			fP:Destroy()
		end)
		shake(pos, 1 + force)
		if typeof(VFXKit.hitStop) == "function" and d.target == nil then
			-- hit-stop so para quem foi arremessado (o cliente dele recebe o impacto pelo dano)
		end
		sfx(SFX.HeavyImpact, pos, 0.9, 0.8)
		sfx(SFX.WoodLand, pos, 1, 0.6)
	end

	-- arvore derrubada: tomba na direcao do arremesso, quica, solta petalas e lascas; volta depois (renasce)
	FX["TailTreeThrow:fell"] = function(d, token)
		local base, dir = d.base, d.dir
		if typeof(base) ~= "Vector3" or typeof(dir) ~= "Vector3" then
			return
		end
		local back = tonumber(d.back) or 13
		local parts = treeParts(base, d.scale)
		if #parts == 0 then
			return
		end
		local orig = {}
		for _, p in ipairs(parts) do
			orig[p] = { cf = p.CFrame, cc = p.CanCollide }
			p:SetAttribute("Fallen", true)
			p.CanCollide = false
		end
		local axis = V3(dir.Z, 0, -dir.X)
		local fallT = 1.5
		local function pose(ang)
			for p, o in pairs(orig) do
				if p.Parent then
					local rel = o.cf.Position - base
					p.CFrame = CF(base) * CFrame.fromAxisAngle(axis, ang) * CF(rel) * (o.cf - o.cf.Position)
				end
			end
		end
		-- estalo da base
		VFXKit.emit("Shards", base + V3(0, 2, 0), 14, BARK, dir)
		VFXKit.emit("Smoke", base + V3(0, 1, 0), 8, Color3.fromRGB(150, 128, 110))
		sfx(SFX.WoodLand, base, 1, 0.45)
		local landed = false
		task.spawn(function()
			local t0 = os.clock()
			while os.clock() - t0 < back do
				local t = os.clock() - t0
				local ang
				if t < fallT then
					local q = t / fallT
					ang = -rad(84) * q * q -- queda acelerando (gravidade)
				else
					if not landed then
						landed = true
						local top = base + dir * 22 * (d.scale or 1)
						VFXKit.emit("Smoke", top, 14, Color3.fromRGB(170, 150, 130))
						VFXKit.emit("Petals", top + V3(0, 3, 0), 20, PINK, V3(0, 1, 0))
						shake(top, 2)
						sfx(SFX.HeavyImpact, top, 1, 0.5)
					end
					local b = t - fallT
					ang = -rad(84) + rad(6) * math.exp(-b * 6) * math.abs(sin(b * 14))
				end
				-- renasce: nos ultimos 1.2 s volta a ficar de pe com petalas
				if t > back - 1.2 then
					local q = smooth((t - (back - 1.2)) / 1.2)
					ang = -rad(84) * (1 - q)
				end
				pose(ang)
				task.wait()
			end
			pose(0)
			for p, o in pairs(orig) do
				if p.Parent then
					p.CFrame = o.cf
					p.CanCollide = o.cc
					p:SetAttribute("Fallen", nil)
				end
			end
			VFXKit.emit("Petals", base + V3(0, 10, 0), 16, PINK, V3(0, 1, 0))
		end)
	end

	-- ============== CORTE DUPLO EM X ==============
	-- cada lamina = 2 metades (ponta -> centro) com Beam curvo: corpo colorido + nucleo claro; afina nas pontas
	local function blade(token, host, color, core)
		local B = { atts = {} }
		for side = 1, 2 do
			local aTip, aMid = Instance.new("Attachment"), Instance.new("Attachment")
			aTip.Parent, aMid.Parent = host, host
			local body = Instance.new("Beam")
			body.Attachment0, body.Attachment1 = aTip, aMid
			body.Texture = TEX.Glow
			body.Color = ColorSequence.new(color)
			body.LightEmission = 0.8
			body.Brightness = 2
			body.Segments = 14
			body.FaceCamera = true
			body.Width0, body.Width1 = 0.05, 2.4
			body.Transparency = NumberSequence.new(0.15)
			body.Parent = host
			local hot = body:Clone()
			hot.Color = ColorSequence.new(core)
			hot.Width1 = 0.7
			hot.Brightness = 4
			hot.ZOffset = 0.1
			hot.Parent = host
			B.atts[side] = { tip = aTip, mid = aMid, beams = { body, hot } }
		end
		return B
	end
	local function placeBlade(B, cf, axis, R0, fade)
		-- cf: centro olhando para frente; axis: direcao das pontas (no plano do X); a lamina curva para tras
		local fwd = cf.LookVector
		local c = cf.Position
		for side = 1, 2 do
			local sgn = if side == 1 then 1 else -1
			local A = B.atts[side]
			local tip = c + axis * sgn * R0 - fwd * R0 * 0.45
			local mid = c + fwd * R0 * 0.18
			A.tip.WorldCFrame = CFrame.fromMatrix(tip, fwd, axis:Cross(fwd))
			A.mid.WorldCFrame = CFrame.fromMatrix(mid, axis * sgn, fwd:Cross(axis * sgn))
			for _, bm in ipairs(A.beams) do
				bm.CurveSize0 = R0 * 0.38
				bm.CurveSize1 = R0 * 0.32
				bm.Transparency = NumberSequence.new(clamp(fade, 0, 1))
			end
		end
	end

	FX["PetalCrossCut:windup"] = function(d, token)
		local r = rootOf(d.enemy)
		if not r then
			return
		end
		local c = castOf(token)
		c.maxLife = 10
		-- petalas e fios de raiz convergem para as duas foices (carga visivel)
		local host = own(token, part({ Transparency = 1, Size = V3(10, 6, 10), CFrame = r.CFrame }))
		local suck = emitter(host, { Texture = TEX.Petal, Color = ColorSequence.new(PINK, ROOT_L), LightEmission = 0.3, LightInfluence = 0.5,
			Size = ns(0.6, 0.2), Lifetime = NumberRange.new(0.3, 0.45), Speed = NumberRange.new(-22, -16), Rate = 40,
			Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, RotSpeed = NumberRange.new(-300, 300) })
		every(token, tonumber(d.dur) or 0.6, function()
			local rr = rootOf(d.enemy)
			if rr then
				host.CFrame = rr.CFrame
			end
		end, function()
			suck.Enabled = false
		end)
		sfx(SFX.Swing, r.Position, 0.5, 0.6)
	end

	FX["PetalCrossCut:launch"] = function(d, token)
		local from, dir = d.from, d.dir
		if typeof(from) ~= "Vector3" or typeof(dir) ~= "Vector3" then
			return
		end
		local c = castOf(token)
		c.keep = true
		c.maxLife = 8
		task.delay((tonumber(d.life) or 1.4) + 2.5, function()
			cleanup(token)
		end)
		local k = R.detail(from, false)
		local speed = tonumber(d.speed) or 52
		local life = tonumber(d.life) or 1.4
		local homing = tonumber(d.homing) or 0.9
		local rot = tonumber(d.rot) or 0
		local host = own(token, part({ Transparency = 1, Size = V3(0.3, 0.3, 0.3), CFrame = CF(from) }))
		local b1 = blade(token, host, PINK, PINK_W)
		local b2 = blade(token, host, ROOT_L, Color3.fromRGB(255, 190, 220))
		-- botao de flor girando no cruzamento
		local knot = {}
		for i = 1, 5 do
			local p = ellipsoid({ Size = V3(0.6, 0.12, 1.0), Color = PINK, Material = Enum.Material.Neon, Transparency = 0.25 })
			own(token, p)
			knot[i] = p
		end
		light(host, PINK, 14, 2)
		local shed = emitter(host, { Texture = TEX.Petal, Color = ColorSequence.new(PINK, PINK_W), LightEmission = 0.2, LightInfluence = 0.6,
			Size = ns(0.55, 0.3), Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(1, 4), Drag = 3, Rate = math.floor(25 + 25 * k),
			Acceleration = V3(0, -4, 0), RotSpeed = NumberRange.new(-250, 250), Rotation = NumberRange.new(0, 360), SpreadAngle = Vector2.new(180, 180),
			Shape = Enum.ParticleEmitterShape.Box })
		local roots = emitter(host, { Texture = TEX.Line or TEX.Spark, Color = ColorSequence.new(ROOT), LightEmission = 0, LightInfluence = 0.4,
			Size = ns(0.5, 0.1), Lifetime = NumberRange.new(0.25, 0.4), Speed = NumberRange.new(2, 5), Rate = math.floor(12 + 12 * k),
			Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = ns(2), SpreadAngle = Vector2.new(180, 180) })
		local O = { host = host, dead = false, knot = knot }
		c.data.x = c.data.x or {}
		c.data.x[d.i] = O
		local v = dir * speed
		local pos = from
		local target = d.target
		every(token, life, function(a, dt, t)
			if O.dead then
				return
			end
			local tr = rootOf(target)
			if tr then
				local want = tr.Position - pos
				if want.Magnitude > 0.5 then
					v = v.Unit:Lerp(want.Unit, clamp(dt * homing, 0, 1)).Unit * speed
				end
			end
			pos += v * dt
			O.pos = pos
			local open = smooth(t / 0.18)
			local cf = CFrame.lookAt(pos, pos + v)
			host.CFrame = cf
			local up = cf.UpVector
			local right = cf.RightVector
			local R0 = 6.5 * open
			local q1 = (up * cos(rad(45) + rot) + right * sin(rad(45) + rot)).Unit
			local q2 = (up * cos(rad(-45) + rot) + right * sin(rad(-45) + rot)).Unit
			placeBlade(b1, cf, q1, R0, 0.1 + 0.9 * clamp((a - 0.85) / 0.15, 0, 1))
			placeBlade(b2, cf * CF(0, 0, 0.2), q2, R0 * 0.95, 0.15 + 0.85 * clamp((a - 0.85) / 0.15, 0, 1))
			for i, p in ipairs(knot) do
				local ang = i / 5 * TAU + t * 10
				local pd = (up * cos(ang) + right * sin(ang))
				local pc = pos + pd * 0.7 * open
				p.CFrame = CFrame.lookAt(pc, pc + pd, cf.LookVector)
			end
		end)
		sfx(SFX.Swing, from, 0.8, 0.75)
		sfx(SFX.Dash, from, 0.6, 1.05)
	end

	FX["PetalCrossCut:burst"] = function(d, token)
		local c = castOf(token)
		local O = c.data.x and c.data.x[d.i]
		local pos = if O and O.pos then O.pos else d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		if O then
			O.dead = true
			O.host:Destroy()
			for _, p in ipairs(O.knot) do
				p:Destroy()
			end
		end
		local k = R.detail(pos, false)
		-- o X se abre em flor: 4 petalas grandes saem pelas pontas e o miolo estoura em petalas e lascas de raiz
		for i = 1, 4 do
			local ang = rad(45) + (i - 1) * rad(90)
			local p = ellipsoid({ Size = V3(1.6, 0.2, 3.2), Color = if i % 2 == 0 then ROOT_L else PINK, Material = Enum.Material.Neon, Transparency = 0.15 })
			own(token, p)
			local dirP = V3(cos(ang), sin(ang) * 0.7, sin(ang))
			every(token, 0.45, function(a)
				local pc = pos + dirP * (1 + 6 * (1 - (1 - a) ^ 2))
				p.CFrame = CFrame.lookAt(pc, pc + dirP)
				p.Size = V3(1.6, 0.2, 3.2) * (1 - a * 0.6)
				p.Transparency = 0.15 + 0.85 * a
			end, function()
				p:Destroy()
			end)
		end
		VFXKit.emit("Petals", pos, math.floor(14 + 14 * k), PINK, V3(0, 1, 0))
		VFXKit.emit("Shards", pos, math.floor(4 + 5 * k), ROOT)
		local fP, fBB, fImg = VFXKit.billboard("XBloom", pos, 5, TEX.Flare, PINK_W, 3)
		own(token, fP)
		every(token, 0.22, function(a)
			fBB.Size = UDim2.fromScale(4 + 8 * a, 4 + 8 * a)
			fImg.ImageTransparency = a
		end, function()
			fP:Destroy()
		end)
		shake(pos, if d.kind == "player" then 1.1 else 0.6)
		sfx(SFX.Hit, pos, 0.7, 0.9)
	end
end
