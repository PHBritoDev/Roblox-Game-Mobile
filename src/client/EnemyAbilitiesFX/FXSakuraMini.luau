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

	-- ============== AGARRAO (v2, 15/12) ==============
	-- Ritmo: enrola (0..0.3) -> tres apertos (cada um espreme petalas e lascas, a camera da vitima sente) -> solta.
	-- Arremesso: corpo gira no ar com rastro de petalas e fios de vento. Impacto: o tronco CEDE e devolve (marca na
	-- casca, veios de energia de raiz correm pela madeira, pedacos de casca voam e quicam, a copa despeja petalas),
	-- a vitima fica pregada no tronco (hit-stop + quadro de impacto) e escorrega ate o chao.
	local DARKW = Color3.fromRGB(40, 8, 22)
	local function isMe(model)
		return model ~= nil and model == (E.lp and E.lp.Character)
	end

	-- quadro de impacto na tela da vitima: dessatura e estoura o contraste por 2-3 quadros, depois volta
	local function impactFrame(strength)
		local Lighting = game:GetService("Lighting")
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "TreeImpactFrame"
		cc.Parent = Lighting
		local bl = Instance.new("BlurEffect")
		bl.Name = "TreeImpactBlur"
		bl.Size = 0
		bl.Parent = Lighting
		local t0 = os.clock()
		local conn
		conn = game:GetService("RunService").PreRender:Connect(function()
			local t = os.clock() - t0
			if t < 0.07 then
				cc.Saturation = -1
				cc.Contrast = 0.9 * strength
				cc.Brightness = 0.12
				cc.TintColor = Color3.fromRGB(255, 236, 244)
				bl.Size = 0
			else
				local q = clamp((t - 0.07) / 0.45, 0, 1)
				local e = 1 - q
				cc.Saturation = -0.6 * e * e
				cc.Contrast = 0.3 * e * strength
				cc.Brightness = -0.06 * e
				cc.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(255, 210, 226), e * 0.6)
				bl.Size = 10 * e * e
			end
			if t > 0.55 then
				conn:Disconnect()
				cc:Destroy()
				bl:Destroy()
			end
		end)
	end

	-- a cauda enrola o corpo: espiral de gomos de casca com veio magenta, espinhos que pressionam e tres apertos
	FX["TailTreeThrow:hold"] = function(d, token)
		local target = d.target
		local dur = tonumber(d.dur) or 1
		local tr = rootOf(target)
		if not tr then
			return
		end
		local k = R.detail(tr.Position, false)
		local me = isMe(target)
		local N = math.floor(12 + 8 * k)
		local segs = {}
		for i = 1, N do
			local p = ellipsoid({ Size = V3(1.2, 1.0, 1.5), Color = ROOT:Lerp(BARK, (i % 4) / 6), Material = Enum.Material.Wood })
			own(token, p)
			local vein = part({ Size = V3(0.12, 0.08, 1.2), Color = PINK, Material = Enum.Material.Neon, Transparency = 1 })
			own(token, vein)
			segs[i] = { p = p, vein = vein }
		end
		local thorns = {}
		for i = 1, math.floor(N / 2) do
			local th = ellipsoid({ Size = V3(0.22, 0.22, 0.9), Color = PINK_W })
			own(token, th)
			thorns[i] = th
		end
		local PULSES = { 0.3, 0.55, 0.8 }
		local fired = {}
		every(token, dur + 0.15, function(a, _, t)
			local rr = rootOf(target)
			if not rr then
				return
			end
			-- aperto: cada pulso fecha 20% e volta devagar (mola)
			local sq = 0
			for i, pt in ipairs(PULSES) do
				local tt = t - pt * dur
				if tt >= 0 then
					sq = math.max(sq, math.exp(-tt * 9) * (0.2 + 0.05 * i))
					if not fired[i] then
						fired[i] = true
						VFXKit.emit("Petals", rr.Position + V3(0, 0.5, 0), math.floor(5 + 6 * k), PINK, V3(0, 1, 0))
						VFXKit.emit("Shards", rr.Position, math.floor(2 + 3 * k), BARK)
						sfx(SFX.WoodLand, rr.Position, 0.55 + 0.1 * i, 0.5 + 0.05 * i)
						if me then
							VFXKit.shake(0.45 + 0.15 * i, 10)
							VFXKit.screenFlash(DARKW, 0.25 + 0.08 * i, 0.22)
						else
							shake(rr.Position, 0.25)
						end
					end
				end
			end
			local squeeze = 1 - 0.3 * smooth(a / 0.3) - sq
			local c0 = rr.Position
			for i, S in ipairs(segs) do
				local p = S.p
				local q = (i - 1) / (N - 1)
				local ang = q * TAU * 2.3 + t * 1.6
				local rad0 = 2.3 * squeeze * (0.82 + 0.18 * sin(q * 7))
				local y = -2.3 + q * 4.4
				local pos = c0 + V3(cos(ang) * rad0, y, sin(ang) * rad0)
				local tang = V3(-sin(ang), 0.25, cos(ang))
				local grow = smooth(clamp(a * 3.3 - q, 0, 1))
				local cf = CFrame.lookAt(pos, pos + tang)
				p.CFrame = cf
				local bulge = 1 + sq * 1.4
				p.Size = V3(1.2 * bulge, 1.0, 1.6) * (0.6 + 0.4 * (1 - q)) * grow + V3(0.05, 0.05, 0.05)
				p.Transparency = 1 - grow
				-- veio: acende em cada aperto
				local out = (pos - V3(c0.X, pos.Y, c0.Z))
				out = if out.Magnitude > 0.01 then out.Unit else V3(1, 0, 0)
				S.vein.CFrame = cf * CF(0, 0, 0) + out * 0.55 * (0.6 + 0.4 * (1 - q))
				S.vein.Transparency = 1 - grow * (0.25 + 0.75 * clamp(sq * 4, 0, 1))
				local th = thorns[math.floor(i / 2)]
				if th and i % 2 == 0 then
					local press = 2 - sq * 3
					th.CFrame = CFrame.lookAt(pos + out * 0.5, pos + out * press)
					th.Transparency = 1 - grow
				end
			end
		end, function()
			for _, S in ipairs(segs) do
				S.p:Destroy()
				S.vein:Destroy()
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
		task.delay(8, function()
			cleanup(token)
		end)
		local k = R.detail(tr.Position, false)
		-- rastro principal (petala) + dois fios de vento finos nas laterais
		local function bodyTrail(p0, p1, life, col0, col1, t0)
			local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
			a0.Position, a1.Position = p0, p1
			a0.Parent, a1.Parent = tr, tr
			own(token, a0)
			own(token, a1)
			local trail = Instance.new("Trail")
			trail.Attachment0, trail.Attachment1 = a0, a1
			trail.Texture = TEX.Trail
			trail.Lifetime = life
			trail.FaceCamera = true
			trail.LightEmission = 0.7
			trail.LightInfluence = 0
			trail.Color = ColorSequence.new(col0, col1)
			trail.Transparency = NumberSequence.new(t0, 1)
			trail.Parent = tr
			own(token, trail)
			return trail, a0
		end
		local main, a0 = bodyTrail(V3(0, 1.6, 0), V3(0, -1.6, 0), 0.4, PINK_W, ROOT_L, 0.25)
		local w1 = bodyTrail(V3(1.4, 0.6, 0), V3(1.5, 0.45, 0), 0.25, Color3.new(1, 1, 1), PINK_W, 0.35)
		local w2 = bodyTrail(V3(-1.4, -0.4, 0), V3(-1.5, -0.55, 0), 0.25, Color3.new(1, 1, 1), PINK_W, 0.35)
		local pe = emitter(a0, { Texture = TEX.Petal, Color = ColorSequence.new(PINK), LightEmission = 0.2, LightInfluence = 0.6,
			Size = ns(0.55, 0.3), Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(1, 3), Rate = math.floor(25 + 25 * k),
			RotSpeed = NumberRange.new(-200, 200), Rotation = NumberRange.new(0, 360) })
		own(token, pe)
		task.delay(0.95, function()
			pe.Enabled = false
			main.Enabled = false
			w1.Enabled = false
			w2.Enabled = false
		end)
		sfx(SFX.Dash, tr.Position, 0.9, 0.6)
		sfx(SFX.Swing, tr.Position, 0.6, 0.5)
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

	-- pedacos de casca com peso: voam, giram, quicam uma vez no chao e afundam
	local function barkDebris(token, pos, outDir, n, force)
		for i = 1, n do
			local sz = V3(0.35 + rand() * 0.6, 0.18 + rand() * 0.2, 0.6 + rand() * 0.9)
			local p = part({ Size = sz, Color = BARK:Lerp(ROOT, rand() * 0.5), Material = Enum.Material.Wood })
			own(token, p)
			local spread = V3(rand() - 0.5, rand() * 0.9 + 0.2, rand() - 0.5) * 1.3
			local v = (outDir + spread).Unit * (18 + rand() * 18) * (0.6 + 0.6 * force)
			local spin = V3(rand() - 0.5, rand() - 0.5, rand() - 0.5) * 25
			local x = pos + outDir * 0.5
			local rot = CFrame.Angles(rand() * 6, rand() * 6, rand() * 6)
			local gy = groundY(x)
			local bounced, rest = false, false
			every(token, 2.4, function(a, dt)
				if not rest then
					v += V3(0, -80, 0) * dt
					v *= (1 - 1.2 * dt)
					x += v * dt
					rot = rot * CFrame.Angles(spin.X * dt, spin.Y * dt, spin.Z * dt)
					if x.Y < gy + sz.Y * 0.5 then
						x = V3(x.X, gy + sz.Y * 0.5, x.Z)
						if not bounced and v.Y < -6 then
							bounced = true
							v = V3(v.X * 0.45, -v.Y * 0.3, v.Z * 0.45)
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

	FX["TailTreeThrow:impact"] = function(d, token)
		local pos, dir, force = d.pos, d.dir, tonumber(d.force) or 0.5
		if typeof(pos) ~= "Vector3" then
			return
		end
		dir = if typeof(dir) == "Vector3" then unit(flat(dir), V3(0, 0, -1)) else V3(0, 0, -1)
		local c = castOf(token)
		c.keep = true
		c.maxLife = 16
		local k = R.detail(pos, false)
		local n = -dir -- face da casca que recebeu o corpo
		if typeof(d.normal) == "Vector3" then
			n = unit(flat(d.normal), n)
		end
		local me = isMe(d.target)
		local base = d.base
		local trunkR = tonumber(d.trunkR) or 1.5
		-- ponto na superficie do tronco (o servidor manda um ponto entre o centro e o corpo)
		local surf = pos
		if typeof(base) == "Vector3" then
			local cx = V3(base.X, pos.Y, base.Z)
			local off = flat(pos - cx)
			local outD = if off.Magnitude > 0.1 then off.Unit else n
			surf = cx + outD * math.max(trunkR, 1)
			n = outD
			-- o tronco desenhado e bem mais grosso que o colisor do servidor: acha a casca de verdade (raio do cliente)
			local rf = Workspace:FindFirstChild("DreamcoreLocalBlenderForest")
			if rf then
				local rp = RaycastParams.new()
				rp.FilterType = Enum.RaycastFilterType.Include
				rp.FilterDescendantsInstances = { rf }
				local from = cx + outD * 16
				local hit = Workspace:Raycast(from, cx - from, rp)
				if hit then
					surf = hit.Position
					n = unit(flat(hit.Normal), outD)
				end
			end
		end
		-- 1) contato: clarao curto, estalo de casca, lascas para tras (de onde o corpo veio)
		local fP, fBB, fImg = VFXKit.billboard("TreeHit", surf + n * 0.6, 6, TEX.Burst, PINK_W, 4)
		own(token, fP)
		every(token, 0.16, function(a)
			fBB.Size = UDim2.fromScale(3 + 8 * a, 3 + 8 * a)
			fImg.ImageTransparency = a
		end, function()
			fP:Destroy()
		end)
		VFXKit.emit("Shards", surf + n * 0.5, math.floor(8 + 12 * force), BARK, n)
		barkDebris(token, surf + n * 0.4, n, math.floor(4 + 6 * k * (0.5 + force)), force)
		-- 2) marca na casca: rachadura escura com veios de energia de raiz correndo pela madeira
		local up = V3(0, 1, 0)
		local right = up:Cross(n).Unit
		local mark, labels = VFXKit.plane("TrunkDent", CFrame.fromMatrix(surf + n * 0.08, right, n), Vector2.new(4.5, 5.5), TEX.Crack, DARKW, 1)
		own(token, mark)
		for _, img in ipairs(labels) do
			img.Parent.LightInfluence = 0.8
		end
		every(token, 6, function(a)
			local pop = 1 - (1 - clamp(a * 60, 0, 1)) ^ 3
			mark.Size = V3(4.5 * (0.6 + 0.4 * pop), 0.05, 5.5 * (0.6 + 0.4 * pop))
			for _, img in ipairs(labels) do
				img.ImageTransparency = clamp((a - 0.7) / 0.3, 0, 1)
			end
		end, function()
			mark:Destroy()
		end)
		-- veios: rachaduras quebradas (3 segmentos com desvio) que correm pela casca a partir do ponto do golpe;
		-- acendem em sequencia (a energia viaja), esfriam de branco para magenta e apagam como brasa de raiz
		for i = 1, math.floor(5 + 3 * k) do
			local ang = (i / 8) * TAU + rand() * 0.4
			local vdir = (right * cos(ang) + up * sin(ang) * 1.4).Unit
			local len = 2.5 + rand() * 4 * (0.5 + force)
			local pts = { surf + n * 0.1 }
			for j = 1, 3 do
				local bend = (rand() - 0.5) * 0.9
				local dj = (vdir + right * bend * 0.6 + up * bend * 0.4).Unit
				dj = (dj - n * dj:Dot(n)).Unit
				pts[j + 1] = pts[j] + dj * len / 3 * (1.15 - 0.15 * j)
			end
			for j = 1, 3 do
				local a0, a1 = pts[j], pts[j + 1]
				local seg = part({ Size = V3(0.12, 0.12, 0.1), Color = PINK_W, Material = Enum.Material.Neon })
				own(token, seg)
				local w0 = 0.22 - 0.05 * j
				every(token, 0.75, function(a)
					local grow = clamp((a - (j - 1) * 0.06) / 0.08, 0, 1)
					local p1 = a0:Lerp(a1, grow)
					local mid = (a0 + p1) * 0.5
					local L = (p1 - a0).Magnitude
					seg.CFrame = CFrame.lookAt(mid, mid + (a1 - a0))
					seg.Size = V3(w0 * (1 - a * 0.5), w0 * (1 - a * 0.5), math.max(0.05, L))
					seg.Color = PINK_W:Lerp(PINK, clamp(a * 3, 0, 1)):Lerp(ROOT_L, clamp(a * 2 - 1, 0, 1))
					seg.Transparency = if grow <= 0 then 1 else clamp((a - 0.4) / 0.6, 0, 1)
				end, function()
					seg:Destroy()
				end)
			end
		end
		-- 3) a arvore inteira sente: inclina para tras com o golpe e volta em mola (se nao cair)
		if typeof(base) == "Vector3" and not d.fells then
			local parts = treeParts(base, d.tree and d.tree:GetAttribute("TreeScale"))
			local orig = {}
			for _, p in ipairs(parts) do
				orig[p] = p.CFrame
			end
			local axis = V3(dir.Z, 0, -dir.X)
			every(token, 1.6, function(a, _, t)
				local amp = rad(3.5 + 4 * force)
				local ang = -amp * math.exp(-t * 3.2) * cos(t * 13)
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
		-- 4) a copa despeja petalas (avalanche que diminui) e poeira corre no pe da arvore
		if typeof(base) == "Vector3" then
			local sc = (d.tree and d.tree:GetAttribute("TreeScale")) or 1
			local crown = own(token, part({ Transparency = 1, Size = V3(16 * sc, 5, 16 * sc), CFrame = CF(base + V3(0, 17 * sc, 0)) }))
			local rain = emitter(crown, { Texture = TEX.Petal, Color = ColorSequence.new(PINK, Color3.fromRGB(255, 200, 226)), LightEmission = 0.15,
				LightInfluence = 0.7, Size = ns(0.6, 0.45), Lifetime = NumberRange.new(2.2, 3.4), Speed = NumberRange.new(1, 4), Drag = 1.2,
				Acceleration = V3(dir.X * 2, -5, dir.Z * 2), RotSpeed = NumberRange.new(-160, 160), Rotation = NumberRange.new(0, 360),
				SpreadAngle = Vector2.new(60, 60), EmissionDirection = Enum.NormalId.Bottom, Shape = Enum.ParticleEmitterShape.Box,
				Rate = math.floor(60 + 90 * k * force) })
			every(token, 2.6, function(a)
				rain.Rate = math.floor((60 + 90 * k * force) * (1 - a) ^ 2)
			end, function()
				rain.Enabled = false
			end)
			local gy = groundY(base + V3(0, 3, 0))
			for i = 1, math.floor(6 + 4 * k) do
				local ang = i / (6 + 4 * k) * TAU
				local od = V3(cos(ang), 0.12, sin(ang))
				VFXKit.emit("Smoke", V3(base.X, gy + 0.6, base.Z) + od * (trunkR + 1), 1, Color3.fromRGB(176, 150, 130), od)
			end
		end
		-- 5) camera e som
		if me then
			VFXKit.hitStop(0.14)
			VFXKit.shake(2.4 + force, 5)
			VFXKit.screenFlash(Color3.new(1, 1, 1), 0.45, 0.12)
			impactFrame(0.8 + 0.4 * force)
		else
			shake(pos, 1 + force)
		end
		sfx(SFX.HeavyImpact, pos, 1, 0.6)
		sfx(SFX.WoodLand, pos, 1, 0.5)
		sfx(SFX.Hit, pos, 0.8, 0.55)
		task.delay(0.35, function()
			sfx(SFX.WoodLand, pos, 0.6, 0.32) -- rangido do tronco depois do golpe
		end)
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

	-- ============== CORTE DUPLO EM X (v2, 15/12) ==============
	-- Fantasia: "as duas foices RISCAM um X no ar e o proprio corte e arremessado".
	-- Forma dominante: X grande (envergadura ~22 studs), cada traco e uma meia-lua afiada: silhueta escura de raiz por
	-- fora, corpo magenta com fluxo, gume branco quente e um fio fino que passa das pontas (leitura de lamina).
	-- Interacao: os bracos de baixo rasgam o chao (dois sulcos paralelos com terra e petalas). Contato: a tesoura fecha
	-- no alvo, duas linhas cruzam o mundo e, um instante depois, o espaco cortado se abre (corte atrasado).
	local XR = 11 -- meia envergadura visual
	local DARK = Color3.fromRGB(46, 8, 26)
	local function mkBeam(host, a0, a1, props)
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = a0, a1
		b.FaceCamera = true
		b.Segments = 16
		b.LightInfluence = 0
		for k2, v in pairs(props) do
			b[k2] = v
		end
		b.Parent = host
		return b
	end
	-- um traco = 2 metades (ponta -> centro); cada metade com 4 camadas
	local LAYER_T = { 0.3, 0.05, 0.25, 0.02, 0.05 }
	local LAYER_W = { 4.1, 3.3, 2.6, 0.75 }
	local function stroke(host, tint, accent, core)
		core = core or PINK_W
		local S = { halves = {} }
		for side = 1, 2 do
			local aTip, aMid, aWh = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Attachment")
			aTip.Parent, aMid.Parent, aWh.Parent = host, host, host
			-- camadas solidas (sem textura): forma nitida de lamina; a textura so corre por cima como fluxo
			local L = {
				-- contorno escuro de raiz (fino: separa o brilho do fundo sem engolir a lamina)
				mkBeam(host, aTip, aMid, { Color = ColorSequence.new(DARK, ROOT), LightEmission = 0, Brightness = 1, Width0 = 0.08,
					Width1 = 4.1, Transparency = NumberSequence.new(0.3), ZOffset = -0.3 }),
				-- corpo: cor cheia, mais clara na ponta
				mkBeam(host, aTip, aMid, { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, accent), ColorSequenceKeypoint.new(0.55, tint), ColorSequenceKeypoint.new(1, tint) }),
					LightEmission = 0.55, Brightness = 2.2, Width0 = 0.05, Width1 = 3.3, Transparency = NumberSequence.new(0.05), ZOffset = -0.1 }),
				-- fluxo: textura correndo da ponta para o centro
				mkBeam(host, aTip, aMid, { Texture = TEX.Trail, TextureMode = Enum.TextureMode.Stretch, TextureSpeed = -2.2, TextureLength = 1,
					Color = ColorSequence.new(core, accent), LightEmission = 1, Brightness = 3, Width0 = 0.04, Width1 = 2.6,
					Transparency = NumberSequence.new(0.25), ZOffset = 0 }),
				-- gume quente
				mkBeam(host, aTip, aMid, { Color = ColorSequence.new(core), LightEmission = 1, Brightness = 5, Width0 = 0.02, Width1 = 0.75,
					Transparency = NumberSequence.new(0.02), ZOffset = 0.2 }),
			}
			-- fio que passa da ponta (afiado)
			local wh = mkBeam(host, aTip, aWh, { Color = ColorSequence.new(PINK_W, PINK), LightEmission = 1, Brightness = 5,
				Width0 = 0.2, Width1 = 0, Segments = 2, Transparency = NumberSequence.new(0.05, 0.85), ZOffset = 0.3 })
			table.insert(L, wh)
			S.halves[side] = { tip = aTip, mid = aMid, wh = aWh, beams = L }
		end
		return S
	end
	-- coloca o traco: centro c, frente fwd, eixo das pontas 'axis', meia envergadura R0, comprimento revelado 'rev' (0..1)
	local function placeStroke(S, c, fwd, axis, R0, fade, rev)
		rev = rev or 1
		for side = 1, 2 do
			local sgn = if side == 1 then 1 else -1
			local H = S.halves[side]
			-- revelar: a metade 1 nasce na ponta e corre ate o centro; a metade 2 do centro ate a outra ponta
			local tipF = if side == 1 then 1 else clamp(rev * 2 - 1, 0, 1)
			local midOn = if side == 1 then clamp(rev * 2, 0, 1) else (if rev > 0.5 then 1 else 0)
			local tip = c + axis * sgn * R0 * tipF - fwd * R0 * 0.42 * tipF
			local mid = c + fwd * R0 * 0.16
			H.tip.WorldCFrame = CFrame.fromMatrix(tip, fwd, axis:Cross(fwd))
			H.mid.WorldCFrame = CFrame.fromMatrix(mid, axis * sgn, fwd:Cross(axis * sgn))
			H.wh.WorldCFrame = CFrame.new(tip + (axis * sgn * 0.9 - fwd * 0.45).Unit * R0 * 0.45 * tipF)
			local vis = if side == 1 then midOn > 0 else tipF > 0
			for j, bm in ipairs(H.beams) do
				bm.Enabled = vis
				if j < 5 then
					bm.CurveSize0 = R0 * 0.36 * tipF
					bm.CurveSize1 = R0 * 0.3 * tipF
				end
				local base = LAYER_T[j]
				bm.Transparency = if j == 5 then NumberSequence.new(clamp(base + fade, 0, 1), 1) else NumberSequence.new(clamp(base + fade, 0, 1))
			end
		end
	end
	local function setWidth(S, k)
		for _, H in ipairs(S.halves) do
			for j = 1, 4 do
				H.beams[j].Width1 = LAYER_W[j] * k
			end
		end
	end
	local function axesOf(cf, rot)
		local up, right = cf.UpVector, cf.RightVector
		local q1 = (up * cos(rad(45) + rot) + right * sin(rad(45) + rot)).Unit
		local q2 = (up * cos(rad(-45) + rot) + right * sin(rad(-45) + rot)).Unit
		return q1, q2
	end

	FX["PetalCrossCut:windup"] = function(d, token)
		local r = rootOf(d.enemy)
		if not r then
			return
		end
		local c = castOf(token)
		c.maxLife = 10
		local dur = tonumber(d.dur) or 0.6
		local k = R.detail(r.Position, false)
		-- petalas e fios de raiz convergem para as foices (carga visivel)
		local host = own(token, part({ Transparency = 1, Size = V3(14, 8, 14), CFrame = r.CFrame }))
		local suck = emitter(host, { Texture = TEX.Petal, Color = ColorSequence.new(PINK, ROOT_L), LightEmission = 0.3, LightInfluence = 0.5,
			Size = ns(0.7, 0.2), Lifetime = NumberRange.new(0.3, 0.45), Speed = NumberRange.new(-30, -22), Rate = math.floor(30 + 30 * k),
			Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, RotSpeed = NumberRange.new(-300, 300) })
		-- aviso: o X "fantasma" ja se desenha na frente dele, fino e transparente, no tamanho real
		local ghost = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = r.CFrame }))
		local g1 = stroke(ghost, ROOT_L, PINK)
		local g2 = stroke(ghost, ROOT_L, PINK)
		local gl = light(ghost, PINK, 16, 0)
		every(token, dur, function(a)
			local rr = rootOf(d.enemy)
			if not rr then
				return
			end
			host.CFrame = rr.CFrame
			local fwd = unit(flat(rr.CFrame.LookVector), V3(0, 0, -1))
			local cf = CFrame.lookAt(rr.Position + V3(0, 1, 0) + fwd * 4, rr.Position + V3(0, 1, 0) + fwd * 10)
			local q1, q2 = axesOf(cf, 0)
			local ga = smooth(a)
			setWidth(g1, 0.18 + 0.1 * ga)
			setWidth(g2, 0.18 + 0.1 * ga)
			placeStroke(g1, cf.Position, cf.LookVector, q1, XR * (0.55 + 0.45 * ga), 0.82 - 0.4 * ga, clamp(a * 1.8, 0, 1))
			placeStroke(g2, cf.Position, cf.LookVector, q2, XR * (0.55 + 0.45 * ga), 0.82 - 0.4 * ga, clamp(a * 1.8 - 0.5, 0, 1))
			gl.Brightness = 2.5 * ga
		end, function()
			suck.Enabled = false
			ghost:Destroy()
		end)
		sfx(SFX.Swing, r.Position, 0.5, 0.5)
	end

	-- as foices riscam o X em dois tempos (traco de petala, traco de raiz) diante do mini boss
	FX["PetalCrossCut:carve"] = function(d, token)
		local from, dir = d.from, d.dir
		if typeof(from) ~= "Vector3" or typeof(dir) ~= "Vector3" then
			return
		end
		local c = castOf(token)
		c.data.carve = c.data.carve or {}
		local rot = tonumber(d.rot) or 0
		local host = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(from) }))
		local s1 = stroke(host, PINK, PINK_W)
		local s2 = stroke(host, ROOT, ROOT_L, PINK)
		local cf = CFrame.lookAt(from, from + dir)
		local q1, q2 = axesOf(cf, rot)
		local lt = light(host, PINK, 22, 0)
		c.data.carve[d.i] = host
		every(token, 0.3, function(a, _, t)
			if not host.Parent then
				return
			end
			local r1 = clamp(t / 0.07, 0, 1)
			local r2 = clamp((t - 0.06) / 0.07, 0, 1)
			local pop = 1 + 0.12 * math.exp(-math.max(0, t - 0.13) * 20) * (if t > 0.13 then 1 else 0)
			setWidth(s1, 1.1 * pop)
			setWidth(s2, 1.1 * pop)
			placeStroke(s1, from, dir, q1, XR * 0.92, 0, r1)
			placeStroke(s2, from + dir * 0.2, dir, q2, XR * 0.88, 0, r2)
			lt.Brightness = 4 * r1
		end)
		-- estalo no cruzamento quando o segundo traco completa
		task.delay(0.13, function()
			if R.casts[token] then
				local fP, fBB, fImg = VFXKit.billboard("XCarve", from, 6, TEX.Flare, PINK_W, 5)
				own(token, fP)
				fImg.Rotation = 45
				every(token, 0.14, function(a)
					fBB.Size = UDim2.fromScale(2 + 9 * a, 2 + 9 * a)
					fImg.ImageTransparency = a
				end, function()
					fP:Destroy()
				end)
				sfx(SFX.Hit, from, 0.45, 1.25)
			end
		end)
		sfx(SFX.Swing, from, 0.9, 0.8)
		task.delay(0.06, function()
			sfx(SFX.Swing, from, 0.9, 0.62)
		end)
	end

	FX["PetalCrossCut:launch"] = function(d, token)
		local from, dir = d.from, d.dir
		if typeof(from) ~= "Vector3" or typeof(dir) ~= "Vector3" then
			return
		end
		local c = castOf(token)
		c.keep = true
		c.maxLife = 9
		local life = tonumber(d.life) or 1.4
		task.delay(life + 3.2, function()
			cleanup(token)
		end)
		-- o X riscado vira o projetil (some o desenho parado)
		local carved = c.data.carve and c.data.carve[d.i]
		if carved then
			carved:Destroy()
			c.data.carve[d.i] = nil
		end
		local k = R.detail(from, false)
		local speed = tonumber(d.speed) or 46
		local homing = tonumber(d.homing) or 0.9
		local rot0 = tonumber(d.rot) or 0
		local host = own(token, part({ Transparency = 1, Size = V3(0.3, 0.3, 0.3), CFrame = CF(from) }))
		local s1 = stroke(host, PINK, PINK_W)
		local s2 = stroke(host, ROOT, ROOT_L, PINK)
		-- botao de flor girando no cruzamento (5 petalas grossas)
		local knot = {}
		for i = 1, 5 do
			local p = ellipsoid({ Size = V3(1.1, 0.2, 2.0), Color = if i % 2 == 0 then PINK else PINK_W, Material = Enum.Material.Neon, Transparency = 0.1 })
			own(token, p)
			knot[i] = p
		end
		light(host, PINK, 24, 3)
		-- rastros nas 4 pontas: o movimento dos bracos fica desenhado no ar
		local tipTr = {}
		for i = 1, 4 do
			local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
			a0.Parent, a1.Parent = host, host
			local tr = Instance.new("Trail")
			tr.Attachment0, tr.Attachment1 = a0, a1
			tr.Texture = TEX.Trail
			tr.TextureMode = Enum.TextureMode.Stretch
			tr.LightEmission = 0.8
			tr.LightInfluence = 0
			tr.Brightness = 2
			tr.Lifetime = 0.22
			tr.MinLength = 0.05
			tr.FaceCamera = true
			tr.Color = ColorSequence.new(if i <= 2 then PINK_W else PINK, ROOT)
			tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
			tr.WidthScale = NumberSequence.new(1, 0.2)
			tr.Parent = host
			tipTr[i] = { a0 = a0, a1 = a1 }
		end
		-- petalas arrancadas do gume (esticadas pela velocidade)
		local shed = emitter(host, { Texture = TEX.Petal, Color = ColorSequence.new(PINK, PINK_W), LightEmission = 0.2, LightInfluence = 0.6,
			Size = ns(0.75, 0.35), Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(3, 8), Drag = 3, Rate = math.floor(30 + 40 * k),
			Acceleration = V3(0, -6, 0), RotSpeed = NumberRange.new(-300, 300), Rotation = NumberRange.new(0, 360), SpreadAngle = Vector2.new(180, 180),
			Shape = Enum.ParticleEmitterShape.Box })
		local fibers = emitter(host, { Texture = TEX.Line or TEX.Spark, Color = ColorSequence.new(ROOT_L, ROOT), LightEmission = 0.1, LightInfluence = 0.4,
			Size = ns(0.9, 0.1), Lifetime = NumberRange.new(0.2, 0.35), Speed = NumberRange.new(4, 9), Rate = math.floor(14 + 16 * k),
			Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = ns(2.5), SpreadAngle = Vector2.new(180, 180), Shape = Enum.ParticleEmitterShape.Box })
		local O = { host = host, dead = false, knot = knot, s1 = s1, s2 = s2 }
		c.data.x = c.data.x or {}
		c.data.x[d.i] = O
		local v = dir * speed
		local pos = from
		local target = d.target
		local furrowAcc, gyAcc, gy = 0, 1, nil
		local furrows = 0
		local lastG = {}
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
			-- abre num estalo (o X sai do tamanho do risco e ganha corpo), gira devagar
			local open = 0.92 + 0.08 * R.backOut(clamp(t / 0.16, 0, 1))
			local rot = rot0 + t * 0.6
			local cf = CFrame.lookAt(pos, pos + v)
			O.cf, O.rot = cf, rot
			host.CFrame = cf
			local q1, q2 = axesOf(cf, rot)
			local fade = clamp((a - 0.85) / 0.15, 0, 1)
			local R0 = XR * open
			O.R0, O.q1, O.q2 = R0, q1, q2
			placeStroke(s1, pos, cf.LookVector, q1, R0, fade)
			placeStroke(s2, pos + cf.LookVector * 0.2, cf.LookVector, q2, R0 * 0.96, fade)
			shed.Shape = Enum.ParticleEmitterShape.Box
			host.Size = V3(R0 * 1.2, R0 * 1.2, 0.3)
			-- rastros: entre a ponta e 70% do braco
			local qs = { q1, -q1, q2, -q2 }
			for i, T in ipairs(tipTr) do
				local ax = qs[i]
				local tipP = pos + ax * R0 - cf.LookVector * R0 * 0.42
				T.a0.WorldPosition = tipP
				T.a1.WorldPosition = pos + ax * R0 * 0.6 - cf.LookVector * R0 * 0.25
			end
			for i, p in ipairs(knot) do
				local ang = i / 5 * TAU + t * 12
				local pd = (cf.UpVector * cos(ang) + cf.RightVector * sin(ang))
				local pc = pos + pd * 1.1
				p.CFrame = CFrame.lookAt(pc, pc + pd, cf.LookVector)
			end
			-- sulcos: onde os bracos de baixo atravessam o chao (trilha continua: cada trecho liga ao anterior do mesmo braco)
			gyAcc += dt
			if gyAcc > 0.15 or not gy then
				gyAcc = 0
				gy = groundY(pos)
			end
			furrowAcc += dt
			if furrowAcc > 0.045 and furrows < math.floor(20 + 28 * k) and pos.Y - gy < R0 * 0.75 then
				furrowAcc = 0
				for ai, ax in ipairs(qs) do
					local s = if ax.Y < -0.2 then (gy - pos.Y) / ax.Y else -1
					if s > 0 and s < R0 then
						local gp = pos + ax * s
						gp = V3(gp.X, gy + 0.04, gp.Z)
						local lp0 = lastG[ai]
						lastG[ai] = gp
						if lp0 and (gp - lp0).Magnitude > 0.3 and (gp - lp0).Magnitude < 8 then
							furrows += 1
							local mid = (gp + lp0) * 0.5
							local L = (gp - lp0).Magnitude + 0.35
							local cfR = CFrame.lookAt(mid, mid + flat(gp - lp0))
							local rut = part({ Size = V3(0.8, 0.22, L), Color = Color3.fromRGB(52, 34, 28), Material = Enum.Material.Ground, CFrame = cfR })
							own(token, rut)
							local edge = part({ Size = V3(0.12, 0.24, L), Color = PINK_W, Material = Enum.Material.Neon, CFrame = cfR })
							own(token, edge)
							every(token, 2.4, function(qq)
								edge.Color = PINK_W:Lerp(PINK, clamp(qq * 4, 0, 1))
								edge.Transparency = clamp(qq * 2, 0, 1)
								rut.Transparency = clamp((qq - 0.6) / 0.4, 0, 1)
							end, function()
								rut:Destroy()
								edge:Destroy()
							end)
							if furrows % 2 == 0 then
								local fwd = unit(flat(v), V3(0, 0, -1))
								VFXKit.emit("Smoke", gp + V3(0, 0.5, 0), 1, Color3.fromRGB(150, 120, 100), V3(0, 1, 0))
								VFXKit.emit("Petals", gp + V3(0, 0.4, 0), 2, PINK, V3(0, 1, 0) + fwd * 0.5)
							end
						end
					else
						lastG[ai] = nil
					end
				end
			end
		end)
		sfx(SFX.Dash, from, 0.8, 0.7)
		sfx(SFX.HeavyImpact, from, 0.35, 1.3)
	end

	-- linhas de corte na tela de quem foi atingido (duas diagonais que abrem)
	local function screenCut()
		local pg = E.lp and E.lp:FindFirstChildOfClass("PlayerGui")
		if not pg then
			return
		end
		local g = Instance.new("ScreenGui")
		g.Name = "XCutScreen"
		g.IgnoreGuiInset = true
		g.DisplayOrder = 5
		g.ResetOnSpawn = false
		g.Parent = pg
		local lines = {}
		for i, ang in ipairs({ 38, -38 }) do
			local f = Instance.new("Frame")
			f.BorderSizePixel = 0
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Position = UDim2.fromScale(0.5, 0.5)
			f.Size = UDim2.new(1.8, 0, 0, 3)
			f.Rotation = ang
			f.BackgroundColor3 = Color3.new(1, 1, 1)
			local gr = Instance.new("UIGradient")
			gr.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, PINK), ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(1, PINK) })
			gr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.2), NumberSequenceKeypoint.new(0.7, 0.2), NumberSequenceKeypoint.new(1, 1) })
			gr.Parent = f
			f.Parent = g
			lines[i] = { f = f, ang = ang, d = (i - 1) * 0.05 }
		end
		local t0 = os.clock()
		local conn
		conn = game:GetService("RunService").PreRender:Connect(function()
			local t = os.clock() - t0
			for _, L in ipairs(lines) do
				local q = math.max(0, t - L.d)
				local draw = clamp(q / 0.06, 0, 1)
				local th = 3 + 22 * math.exp(-q * 10) * draw
				L.f.Size = UDim2.new(1.8 * draw, 0, 0, th)
				L.f.BackgroundTransparency = clamp((q - 0.12) / 0.3, 0, 1)
			end
			if t > 0.6 then
				conn:Disconnect()
				g:Destroy()
			end
		end)
	end

	FX["PetalCrossCut:burst"] = function(d, token)
		local c = castOf(token)
		local O = c.data.x and c.data.x[d.i]
		local pos = if O and O.pos then O.pos else d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local k = R.detail(pos, false)
		local kind = d.kind
		if O then
			O.dead = true
			for _, p in ipairs(O.knot) do
				p:Destroy()
			end
			local cf = O.cf or CFrame.lookAt(pos, pos + V3(0, 0, -1))
			local R0 = O.R0 or XR
			local q1, q2 = O.q1 or cf.UpVector, O.q2 or cf.RightVector
			local hostO = O.host
			if kind == "player" then
				-- a tesoura fecha: os dois tracos giram um contra o outro e encolhem atravessando o alvo
				every(token, 0.12, function(a)
					local close = smooth(a)
					local m1 = (q1:Lerp(cf.RightVector, close * 0.85)).Unit
					local m2 = (q2:Lerp(cf.RightVector, close * 0.85)).Unit
					placeStroke(O.s1, pos, cf.LookVector, m1, R0 * (1 - 0.25 * close), close * 0.5)
					placeStroke(O.s2, pos, cf.LookVector, m2, R0 * (1 - 0.25 * close), close * 0.5)
				end, function()
					hostO:Destroy()
				end)
			elseif kind == "world" then
				-- crava: o X para, afunda um pouco na superficie e apaga devagar
				every(token, 1.4, function(a)
					local sink = smooth(clamp(a / 0.15, 0, 1))
					local p2 = pos + cf.LookVector * 1.2 * sink
					setWidth(O.s1, 1 - 0.4 * a)
					setWidth(O.s2, 1 - 0.4 * a)
					placeStroke(O.s1, p2, cf.LookVector, q1, R0 * (1 - 0.1 * sink), clamp((a - 0.3) / 0.7, 0, 1))
					placeStroke(O.s2, p2, cf.LookVector, q2, R0 * (1 - 0.1 * sink), clamp((a - 0.3) / 0.7, 0, 1))
				end, function()
					hostO:Destroy()
				end)
			else
				-- perdeu a forca no ar: os bracos se abrem, perdem o gume e viram petalas
				every(token, 0.35, function(a)
					placeStroke(O.s1, pos, cf.LookVector, q1, R0 * (1 + 0.3 * a), a)
					placeStroke(O.s2, pos, cf.LookVector, q2, R0 * (1 + 0.3 * a), a)
					setWidth(O.s1, 1 - 0.7 * a)
					setWidth(O.s2, 1 - 0.7 * a)
				end, function()
					hostO:Destroy()
				end)
				for _, ax in ipairs({ q1, -q1, q2, -q2 }) do
					VFXKit.emit("Petals", pos + ax * R0 * 0.6, math.floor(4 + 4 * k), PINK, ax)
				end
				sfx(SFX.Swing, pos, 0.4, 1.2)
				return
			end
		end
		local cf0 = if O and O.cf then O.cf else CF(pos)
		if kind == "player" then
			local tr = rootOf(d.target) or nil
			local at = if tr then tr.Position else pos
			-- duas linhas cruzam o mundo no ponto do corte
			local qa, qb = if O and O.q1 then O.q1 else cf0.UpVector, if O and O.q2 then O.q2 else cf0.RightVector
			VFXKit.streakLine(at, qa, 30, PINK_W, 0.24)
			VFXKit.streakLine(at, qb, 30, PINK, 0.26)
			-- corte atrasado: o espaco cortado abre em X um instante depois (fendas que se separam)
			task.delay(0.16, function()
				if not R.casts[token] then
					return
				end
				local at2 = if tr and tr.Parent then tr.Position else at
				for _, ax in ipairs({ qa, qb }) do
					local nrm = ax:Cross(cf0.LookVector).Unit
					for side = -1, 1, 2 do
						local sl = part({ Size = V3(0.12, 0.12, 9), Color = PINK_W, Material = Enum.Material.Neon })
						own(token, sl)
						every(token, 0.35, function(a)
							local open2 = 1 - (1 - a) ^ 3
							local p2 = at2 + nrm * side * 0.6 * open2
							sl.CFrame = CFrame.lookAt(p2, p2 + ax)
							sl.Size = V3(0.18 * (1 - a), 0.18 * (1 - a), 9 + 4 * open2)
							sl.Color = PINK_W:Lerp(PINK, a)
							sl.Transparency = a ^ 1.5
						end, function()
							sl:Destroy()
						end)
					end
				end
				-- a flor de corte: 4 petalas-lamina saem pelas diagonais + estilhacos de raiz
				for i = 1, 4 do
					local ax = ({ qa, -qa, qb, -qb })[i]
					local p = ellipsoid({ Size = V3(1.8, 0.22, 3.6), Color = if i % 2 == 0 then ROOT_L else PINK, Material = Enum.Material.Neon, Transparency = 0.1 })
					own(token, p)
					every(token, 0.4, function(a)
						local pc = at2 + ax * (0.8 + 7 * (1 - (1 - a) ^ 2))
						p.CFrame = CFrame.lookAt(pc, pc + ax)
						p.Size = V3(1.8, 0.22, 3.6) * (1 - a * 0.6)
						p.Transparency = 0.1 + 0.9 * a
					end, function()
						p:Destroy()
					end)
				end
				VFXKit.emit("Petals", at2, math.floor(16 + 16 * k), PINK, V3(0, 1, 0))
				VFXKit.emit("Shards", at2, math.floor(5 + 6 * k), ROOT)
				sfx(SFX.Hit, at2, 0.85, 0.75)
			end)
			local fP, fBB, fImg = VFXKit.billboard("XHit", at, 6, TEX.Flare, PINK_W, 5)
			own(token, fP)
			fImg.Rotation = 45
			every(token, 0.16, function(a)
				fBB.Size = UDim2.fromScale(3 + 10 * a, 3 + 10 * a)
				fImg.ImageTransparency = a
			end, function()
				fP:Destroy()
			end)
			if d.target and d.target == (E.lp and E.lp.Character) then
				VFXKit.hitStop(0.1)
				VFXKit.shake(1.6, 6)
				VFXKit.screenFlash(PINK_W, 0.35, 0.2)
				screenCut()
			else
				shake(pos, 0.8)
			end
			sfx(SFX.HeavyImpact, at, 0.8, 1.1)
		else
			-- cravou em arvore/rocha/chao: cicatriz em X na superficie, lascas e petalas caindo
			local n = if typeof(d.normal) == "Vector3" then d.normal else -cf0.LookVector
			local up = if math.abs(n.Y) > 0.9 then V3(1, 0, 0) else V3(0, 1, 0)
			local t1 = n:Cross(up).Unit
			local t2 = t1:Cross(n).Unit
			for i, ang in ipairs({ 45, -45 }) do
				local ax = (t1 * cos(rad(ang)) + t2 * sin(rad(ang))).Unit
				local sc = part({ Size = V3(0.5, 0.12, 0.2), Color = DARK, Material = Enum.Material.SmoothPlastic })
				local hot = part({ Size = V3(0.18, 0.14, 0.2), Color = PINK, Material = Enum.Material.Neon })
				own(token, sc)
				own(token, hot)
				local p0 = pos + n * 0.05
				every(token, 2.8, function(a)
					local grow = 1 - (1 - clamp(a / 0.04, 0, 1)) ^ 3
					local len = 11 * grow
					local cfS = CFrame.fromMatrix(p0, ax:Cross(n), n, -ax)
					sc.CFrame = cfS
					sc.Size = V3(0.6, 0.12, len)
					hot.CFrame = cfS * CF(0, 0.02, 0)
					hot.Size = V3(0.2, 0.14, len * 0.95)
					hot.Color = PINK_W:Lerp(PINK, clamp(a * 4, 0, 1)):Lerp(ROOT_L, clamp(a * 2 - 0.5, 0, 1))
					hot.Transparency = clamp((a - 0.2) / 0.5, 0, 1)
					sc.Transparency = clamp((a - 0.6) / 0.4, 0, 1)
				end, function()
					sc:Destroy()
					hot:Destroy()
				end)
			end
			VFXKit.emit("Shards", pos, math.floor(8 + 8 * k), BARK, n)
			VFXKit.emit("Smoke", pos, math.floor(3 + 3 * k), Color3.fromRGB(170, 140, 120), n)
			for i = 1, 3 do
				task.delay(0.15 * i, function()
					VFXKit.emit("Petals", pos + n * 1.5 + V3(0, 2, 0), math.floor(4 + 4 * k), PINK, V3(0, -1, 0))
				end)
			end
			local fP, fBB, fImg = VFXKit.billboard("XBite", pos, 6, TEX.Flare, PINK_W, 4)
			own(token, fP)
			fImg.Rotation = 45
			every(token, 0.18, function(a)
				fBB.Size = UDim2.fromScale(3 + 7 * a, 3 + 7 * a)
				fImg.ImageTransparency = a
			end, function()
				fP:Destroy()
			end)
			shake(pos, 0.7)
			sfx(SFX.HeavyImpact, pos, 0.7, 0.8)
			sfx(SFX.WoodLand, pos, 0.8, 0.7)
		end
	end
end
