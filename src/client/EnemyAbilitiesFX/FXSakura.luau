--!nolint
-- Floresta Sakura: Giro de Petalas (Broto Rodopiante) e Flor Predatoria (Guardiao de Casca).
-- Linguagem da area: materia natural (petala com entalhe, caule, seiva), cortes organicos, nada de aneis genericos.
return function(E)
	local FX, R, VFXKit, TEX, SFX = E.FX, E.R, E.VFXKit, E.TEX, E.SFX
	local sfx, shake, rootOf, groundY = E.sfx, E.shake, E.rootOf, E.groundY
	local own, castOf, cleanup, every = R.own, R.castOf, R.cleanup, R.every
	local part, ellipsoid, emitter, ns, light = R.part, R.ellipsoid, R.emitter, R.ns, R.light
	local smooth, seg, backOut = R.smooth, R.seg, R.backOut
	local V3, CF = Vector3.new, CFrame.new
	local sin, cos, rad, clamp, rand = math.sin, math.cos, math.rad, math.clamp, math.random
	local TAU = math.pi * 2

	local PETAL = { Color3.fromRGB(255, 196, 222), Color3.fromRGB(255, 168, 208), Color3.fromRGB(255, 226, 238), Color3.fromRGB(246, 128, 184) }
	local PINK_D = Color3.fromRGB(214, 58, 140)
	local PINK_W = Color3.fromRGB(255, 240, 247)

	local function petalCard(token, len, width, color, bright)
		local p, labels = VFXKit.plane("SakuraBladePetal", CF(0, -500, 0), Vector2.new(len * width, len), TEX.Petal, color or PETAL[rand(1, #PETAL)], bright or 1.6)
		for _, img in ipairs(labels) do
			img.Parent.LightInfluence = 0.3
			img.Parent.MaxDistance = 0
		end
		if token then
			own(token, p)
		end
		return p, labels
	end
	-- plano com normal 'n' e ponta (+Z do plano) apontando para 'tip'
	local function cardCF(pos, n, tip)
		local z = tip - n * tip:Dot(n)
		if z.Magnitude < 0.01 then
			z = n:Cross(V3(1, 0, 0))
		end
		z = z.Unit
		return CFrame.fromMatrix(pos, n:Cross(z), n, z)
	end
	local function setAlpha(labels, a)
		for _, img in ipairs(labels) do
			img.ImageTransparency = a
		end
	end
	local function rootPos(model, fallback)
		local r = rootOf(model)
		return if r then r.Position else fallback
	end

	-- =================================================================================
	-- GIRO DE PETALAS
	-- Antecipacao: as petalas do chao sao puxadas em espiral ate os pes; o anel no chao mostra o alcance real.
	-- Giro: tres faixas de petalas-lamina (baixa e rapida, media em sentido oposto, externa ondulando), com rastros nas
	-- laminas externas; poeira e petalas arrancadas do chao. Corte: duas linhas cruzadas + estilhacos de petala.
	-- Fim: cada petala sai pela tangente, perde velocidade e plana ate sumir (nada desaparece de uma vez).
	-- =================================================================================
	FX["PetalWhirl:windup"] = function(d, token)
		local c = castOf(token)
		c.maxLife = 12
		local model = d.enemy
		local dur = tonumber(d.dur) or 0.6
		local r = tonumber(d.r) or 7.5
		local p0 = rootPos(model, Vector3.zero)
		local k = R.detail(p0, false)
		local gy = groundY(p0)
		-- anel de alcance: cartao circular no chao que se fecha ate o raio real
		local ring, ringL = VFXKit.plane("WhirlReach", CF(p0.X, gy + 0.12, p0.Z), Vector2.new(r * 2, r * 2), TEX.Ring, PINK_D, 0.9)
		own(token, ring)
		c.data.ring, c.data.ringL = ring, ringL
		every(token, dur, function(a)
			local s = r * 2 * (1.35 - 0.35 * smooth(a))
			ring.Size = V3(s, 0.05, s)
			local rp = rootPos(model, p0)
			ring.CFrame = CF(rp.X, groundY(rp) + 0.12, rp.Z)
			setAlpha(ringL, 1 - 0.55 * smooth(a))
		end)
		-- petalas puxadas do chao em espiral
		local n = math.floor(6 + 8 * k)
		for i = 1, n do
			local P, L = petalCard(token, 0.9 + rand() * 0.4, 0.62)
			local a0 = rand() * TAU
			local r0 = r * (1.05 + rand() * 0.35)
			local spin = V3(rand() * 8 - 4, rand() * 8 - 4, rand() * 8 - 4)
			local delay = rand() * 0.2
			every(token, dur, function(a, _, t)
				local q = smooth(seg(a, delay, 1))
				local rp = rootPos(model, p0)
				local ang = a0 + q * 3.2
				local rr = r0 * (1 - q) + 1.2 * q
				local pos = V3(rp.X + cos(ang) * rr, groundY(rp) + 0.3 + q * 1.6 + sin(t * 9 + i) * 0.15, rp.Z + sin(ang) * rr)
				P.CFrame = CF(pos) * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
				setAlpha(L, 1 - clamp(q * 4, 0, 1) + clamp((q - 0.85) / 0.15, 0, 1))
			end, function()
				P:Destroy()
			end)
		end
		local r0 = rootOf(model)
		if r0 then
			local l = own(token, light(r0, PETAL[2], 10, 0))
			every(token, dur, function(a)
				l.Brightness = 1.6 * smooth(a)
			end)
			c.data.light = l
		end
		sfx(SFX.Swing, p0, 0.45, 0.55)
	end

	FX["PetalWhirl:spin"] = function(d, token)
		local c = castOf(token)
		local model = d.enemy
		local dur = tonumber(d.dur) or 2.6
		local r = tonumber(d.r) or 7.5
		local p0 = rootPos(model, Vector3.zero)
		local k = R.detail(p0, false)
		-- tres faixas com velocidade, altura, inclinacao e sentido proprios
		-- 14/12 (teste no Studio): petalas pequenas demais para o raio de 7.5 studs; agora laminas grandes e mais
		-- numerosas, com rastro nas faixas media e externa para ler velocidade
		local bands = {
			{ n = 6, r = 0.42, h = 0.5, w = 15, tilt = 0.25, len = 1.8, wob = 0.1 },
			{ n = 9, r = 0.72, h = 2.3, w = -11.5, tilt = -0.35, len = 2.4, wob = 0.25, trail = true },
			{ n = 9, r = 0.97, h = 1.2, w = 9, tilt = 0.15, len = 3.1, wob = 0.7, trail = true },
		}
		local petals = {}
		for bi, B in ipairs(bands) do
			local n = math.max(3, math.floor(B.n * (0.55 + 0.45 * k)))
			for i = 1, n do
				local P, L = petalCard(token, B.len * (0.85 + rand() * 0.3), 0.46, PETAL[rand(1, #PETAL)], 1.9)
				local tr = nil
				if B.trail and (i % 2 == 1 or k > 0.7) then
					tr = R.trail(P, 0.8, {
						Texture = TEX.Trail, LightEmission = 0.7, Brightness = 1.6, Lifetime = 0.24, FaceCamera = true,
						Color = ColorSequence.new(PINK_W, PETAL[4]),
						Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }),
						WidthScale = NumberSequence.new(1, 0.2),
					})
				end
				table.insert(petals, { P = P, L = L, B = B, ph = (i - 1) / n * TAU + rand() * 0.3, jit = rand() * TAU, tr = tr, bi = bi })
			end
		end
		c.data.petals = petals
		-- materia arrancada do chao em volta dos pes
		local host = own(token, part({ Transparency = 1, Size = V3(r * 1.6, 0.4, r * 1.6), CFrame = CF(p0) }))
		local kick = emitter(host, {
			Texture = TEX.Petal, Color = ColorSequence.new(PETAL[1], PETAL[4]), LightEmission = 0.15, LightInfluence = 0.6,
			Size = ns(0.5, 0.35), Transparency = ns(0, 0.2, 1), Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(5, 11),
			SpreadAngle = Vector2.new(70, 70), Acceleration = V3(0, -7, 0), Drag = 1.5, Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-300, 300), EmissionDirection = Enum.NormalId.Top, Shape = Enum.ParticleEmitterShape.Disc,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, Rate = 0,
		})
		local dust = emitter(host, {
			Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(196, 178, 160)), LightEmission = 0, LightInfluence = 1,
			Size = ns(1.2, 3.2), Transparency = ns(0.7, 1), Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(3, 6),
			SpreadAngle = Vector2.new(80, 10), EmissionDirection = Enum.NormalId.Top, Shape = Enum.ParticleEmitterShape.Disc,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, Rotation = NumberRange.new(0, 360), Rate = 0,
		})
		local ang = 0
		local center = p0
		local lastRate = -1
		every(token, dur, function(a, dt, t)
			local rp = rootPos(model, center)
			center = center:Lerp(rp, clamp(dt * 20, 0, 1))
			local gy = groundY(center)
			-- forca: arranca em 0.3 s, sustenta, cede no ultimo meio segundo
			local f = smooth(t / 0.3) * (1 - 0.6 * smooth((t - dur + 0.5) / 0.5))
			ang += dt * f
			for _, S in ipairs(petals) do
				local B = S.B
				local th = S.ph + ang * B.w
				local rr = r * B.r * (0.75 + 0.25 * f) + sin(t * 6 + S.jit) * B.wob * 0.5
				local y = center.Y - 1.6 + B.h + sin(th * 2 + S.jit) * B.wob
				y = math.max(y, gy + 0.25)
				local pos = V3(center.X + cos(th) * rr, y, center.Z + sin(th) * rr)
				local out = V3(cos(th), 0, sin(th))
				local tang = V3(-sin(th), 0, cos(th)) * (if B.w > 0 then 1 else -1)
				-- ponta da lamina segue a tangente; o plano inclina para dentro como uma helice
				local n = (V3(0, 1, 0) + out * B.tilt).Unit
				S.P.CFrame = cardCF(pos, n, tang)
			end
			if c.data.ring then
				c.data.ring.CFrame = CF(center.X, gy + 0.12, center.Z)
				setAlpha(c.data.ringL, 0.45 + 0.4 * smooth(t / 0.4))
			end
			host.CFrame = CF(center.X, gy + 0.2, center.Z)
			local rate = math.floor((10 + 18 * k) * f)
			if rate ~= lastRate then
				lastRate = rate
				kick.Rate = rate
				dust.Rate = math.floor(rate * 0.3)
			end
		end)
		sfx(SFX.Dash, p0, 0.55, 0.8)
		task.delay(0.9, function()
			if R.casts[token] then
				sfx(SFX.Dash, rootPos(model, p0), 0.45, 0.95)
			end
		end)
	end

	FX["PetalWhirl:hop"] = function(d, token)
		local p = rootPos(d.enemy, nil)
		if not p then
			return
		end
		VFXKit.emit("Petals", p - V3(0, 2, 0), 10, PETAL[2], V3(0, -1, 0))
		sfx(SFX.Swing, p, 0.4, 1.1)
	end

	FX["PetalWhirl:cut"] = function(d)
		local pos, dir = d.pos, d.dir
		if typeof(pos) ~= "Vector3" then
			return
		end
		dir = if typeof(dir) == "Vector3" and dir.Magnitude > 0.1 then dir.Unit else V3(1, 0, 0)
		-- dois talhos organicos cruzados (petala cortando), nao um X geometrico: angulos e tamanhos diferentes
		local up = V3(0, 1, 0)
		VFXKit.streakLine(pos + up * 0.6, (dir + up * 0.55).Unit, 5.2, PETAL[4], 0.16)
		task.delay(0.04, function()
			VFXKit.streakLine(pos + up * 0.2, (dir - up * 0.35).Unit, 4.0, PINK_W, 0.13)
		end)
		VFXKit.emit("Petals", pos, 6, PETAL[1], dir)
		sfx(SFX.Hit, pos, 0.4, 1.35)
	end

	FX["PetalWhirl:release"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		local model = d.enemy
		local petals = c.data.petals or {}
		c.data.petals = nil
		local center = rootPos(model, Vector3.zero)
		task.delay(2.2, function()
			cleanup(token)
		end)
		if c.data.ring then
			local ring, L = c.data.ring, c.data.ringL
			every(token, 0.35, function(a)
				local s = ring.Size.X * (1 + 0.02)
				ring.Size = V3(s, 0.05, s)
				setAlpha(L, 0.45 + 0.55 * a)
			end)
		end
		if c.data.light then
			local l = c.data.light
			every(token, 0.4, function(a)
				l.Brightness = 1.6 * (1 - a)
			end)
		end
		-- cada petala sai pela tangente e plana (arrasto forte, queda lenta, giro proprio)
		for _, S in ipairs(petals) do
			local P, L = S.P, S.L
			local pos = P.Position
			local out = (pos - center) * V3(1, 0, 1)
			out = if out.Magnitude > 0.05 then out.Unit else V3(1, 0, 0)
			local tang = V3(-out.Z, 0, out.X) * (if S.B.w > 0 then 1 else -1)
			local v = tang * (14 + rand() * 8) + out * (5 + rand() * 4) + V3(0, 3 + rand() * 4, 0)
			local spin = V3(rand() * 6 - 3, rand() * 6 - 3, rand() * 6 - 3)
			local life = 1.2 + rand() * 0.7
			local base = P.CFrame - P.Position
			if S.tr then
				S.tr.Enabled = false
			end
			every(token, life, function(a, dt, t)
				v = v * (1 - math.min(1, 3.2 * dt)) + V3(sin(t * 3 + S.jit) * 1.5, -5, cos(t * 2.4) * 1.5) * dt
				pos += v * dt
				P.CFrame = CF(pos) * base * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
				setAlpha(L, clamp((a - 0.55) / 0.45, 0, 1))
			end, function()
				P:Destroy()
			end)
		end
		sfx(SFX.Swing, center, 0.5, 0.7)
	end

	-- =================================================================================
	-- FLOR PREDATORIA
	-- Criatura floral: caule segmentado que balanca e se curva para o alvo, folhas na base, cabeca de 5 petalas grossas
	-- com presas no aro, garganta de nectar acido brilhando. Antes de cada cuspida a cabeca recua e fecha; depois
	-- estala aberta e da o bote. Murcha no fim (cor perde vida, petalas caem, caule afunda).
	-- Esfera: nucleo de nectar + membrana rosa girando + petalas orbitando + gotas pingando + rastro.
	-- Acido: respingo direcional, fumaca de corrosao, gotas que escorrem da arvore ate a poca fervente.
	-- =================================================================================
	local ACID = Color3.fromRGB(196, 255, 60)
	local ACID_D = Color3.fromRGB(96, 150, 20)
	local STEM = Color3.fromRGB(64, 112, 52)
	local STEM_D = Color3.fromRGB(40, 70, 36)
	local WILT = Color3.fromRGB(120, 92, 70)
	local PET_OUT = Color3.fromRGB(176, 28, 96)
	local PET_IN = Color3.fromRGB(255, 150, 196)

	FX["PredatorBloom:cast"] = function(d, token)
		local base = d.base
		if typeof(base) ~= "Vector3" then
			return
		end
		local dur = tonumber(d.dur) or 0.7
		local from = rootPos(d.enemy, base)
		-- raizes rasgando o chao do bastao ate o ponto onde a flor vai nascer (aviso de onde ela surge)
		local n = 3
		for i = 1, n do
			local seg0 = own(token, part({ Size = V3(0.35, 0.25, 0.1), Color = STEM_D, Material = Enum.Material.Wood }))
			local off = V3(rand() - 0.5, 0, rand() - 0.5) * 2
			local a0 = V3(from.X, groundY(from) + 0.1, from.Z)
			local b0 = base + off + V3(0, 0.1, 0)
			every(token, dur, function(a)
				local q = smooth(seg(a, 0.45 + i * 0.05, 1))
				local tip = a0:Lerp(b0, q)
				local len = (tip - a0).Magnitude
				if len > 0.05 then
					seg0.Size = V3(0.35 - i * 0.05, 0.25, len)
					seg0.CFrame = CFrame.lookAt((a0 + tip) * 0.5, tip) * CFrame.Angles(0, 0, sin(i) * 0.5)
				end
			end)
		end
		local crack = VFXKit.plane("BloomCrack", CF(base + V3(0, 0.1, 0)) * CFrame.Angles(0, rand() * TAU, 0), Vector2.new(6, 6), TEX.Crack, Color3.fromRGB(60, 40, 30), 0.8)
		own(token, crack)
		crack.Transparency = 1
		every(token, dur, function(a)
			for _, g in ipairs(crack:GetChildren()) do
				local img = g:IsA("SurfaceGui") and g:FindFirstChildOfClass("ImageLabel")
				if img then
					img.ImageTransparency = 1 - 0.8 * smooth(seg(a, 0.5, 1))
				end
			end
		end)
		task.delay(dur * 0.72, function()
			shake(base, 0.4)
			sfx(SFX.WoodLand, base, 0.6, 0.8)
			VFXKit.emit("Smoke", base, 4, Color3.fromRGB(150, 128, 104))
		end)
	end

	FX["PredatorBloom:bloom"] = function(d, token)
		local base = d.base
		if typeof(base) ~= "Vector3" then
			return
		end
		local c = castOf(token)
		c.keep = true
		local H = tonumber(d.h) or 6.5
		local emergeT = tonumber(d.emerge) or 0.95
		local shots = tonumber(d.shots) or 3
		local gap = tonumber(d.gap) or 0.55
		local life = tonumber(d.life) or 5
		c.maxLife = life + 10
		local k = R.detail(base, false)
		local F = { base = base, H = H, open = 0, recoil = 0, wilt = 0, look = V3(0, 0, -1) }
		c.data.flower = F
		-- caule
		local NS = 7
		F.stem = {}
		for i = 1, NS do
			local th = 1.6 - (i - 1) * 0.1
			local p = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(1, th, th), Color = STEM:Lerp(STEM_D, (i - 1) / NS * 0.4), Material = Enum.Material.SmoothPlastic }))
			-- espinho por segmento, alternando o lado (caule de planta predadora, nao de margarida)
			local thorn = ellipsoid({ Size = V3(0.22, 0.22, 0.9), Color = Color3.fromRGB(70, 30, 40) })
			own(token, thorn)
			F.stem[i] = { p = p, th = th, thorn = thorn, side = (i * 2.4) % TAU }
		end
		-- folhas na base
		F.leaves = {}
		for i = 1, 4 do
			local lf = ellipsoid({ Size = V3(2.4, 0.2, 5), Color = STEM:Lerp(Color3.fromRGB(110, 170, 70), 0.2) })
			own(token, lf)
			F.leaves[i] = { p = lf, a = (i - 1) / 4 * TAU + rand() * 0.4 }
		end
		-- cabeca (14/12, refeita apos o teste: parecia uma margarida): 5 petalas em duas falanges que se curvam
		-- para dentro como mandibulas, face interna clara com veios, presas brancas na borda, garganta escura com
		-- nectar acido aceso so no fundo
		F.petals = {}
		for i = 1, 5 do
			local pe = ellipsoid({ Size = V3(2, 0.42, 2.6), Color = PET_OUT })
			own(token, pe)
			local tip = ellipsoid({ Size = V3(1.4, 0.36, 2.2), Color = PET_OUT })
			own(token, tip)
			local inner = ellipsoid({ Size = V3(1.6, 0.2, 2.2), Color = PET_IN })
			own(token, inner)
			local fangs = {}
			for j = 1, 4 do
				local fg = ellipsoid({ Size = V3(0.24, 0.24, 0.95), Color = Color3.fromRGB(255, 240, 230) })
				own(token, fg)
				fangs[j] = fg
			end
			F.petals[i] = { p = pe, tip = tip, inner = inner, fangs = fangs, a = (i - 1) / 5 * TAU }
		end
		F.throat = own(token, part({ Shape = Enum.PartType.Ball, Size = V3(2, 2, 2), Color = Color3.fromRGB(46, 8, 26) }))
		F.maw = own(token, part({ Shape = Enum.PartType.Ball, Size = V3(1.3, 1.3, 1.3), Color = ACID, Material = Enum.Material.Neon }))
		F.light = light(F.maw, ACID, 12, 0)
		F.drip = emitter(F.maw, {
			Texture = TEX.Glow, Color = ColorSequence.new(ACID, ACID_D), Size = ns(0.28, 0.12), LightEmission = 0.6,
			Lifetime = NumberRange.new(0.5, 0.8), Speed = NumberRange.new(0, 1), Acceleration = V3(0, -30, 0), Rate = 0,
		})
		-- terra explodindo onde a flor brota
		VFXKit.emit("Smoke", base + V3(0, 0.5, 0), math.floor(4 + 6 * k), Color3.fromRGB(140, 116, 92))
		VFXKit.emit("Shards", base + V3(0, 0.5, 0), math.floor(3 + 5 * k), Color3.fromRGB(110, 86, 64))
		sfx(SFX.WoodLand, base, 0.8, 0.6)
		shake(base, 0.6)
		local shotT = {}
		for i = 1, shots do
			shotT[i] = emergeT + 0.6 + (i - 1) * gap
		end
		F.shotT = shotT
		local lp = E.lp
		every(token, life + 4, function(a, dt, t)
			-- alvo de olhar: jogador mais proximo (cosmetico; o servidor decide a mira de verdade)
			local best, bd = nil, 70
			for _, pl in ipairs(game:GetService("Players"):GetPlayers()) do
				local rr = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
				if rr then
					local dd = (rr.Position - base).Magnitude
					if dd < bd then
						best, bd = rr, dd
					end
				end
			end
			local _ = lp
			-- crescimento
			local grow = backOut(seg(t, 0, emergeT))
			local growLin = seg(t, 0, emergeT)
			-- recuo antes de cada cuspida e bote depois
			local recoil, snap = 0, 0
			for _, st in ipairs(shotT) do
				recoil = math.max(recoil, smooth(seg(t, st - 0.32, st)) * (1 - seg(t, st, st + 0.05)))
				snap = math.max(snap, (1 - seg(t, st, st + 0.35)) * seg(t, st, st + 0.04))
			end
			local wiltK = F.wilt
			local headTarget = if best then best.Position + V3(0, 1, 0) else base + F.look * 10 + V3(0, H, 0)
			local wantLook = (headTarget - (base + V3(0, H, 0)))
			wantLook = if wantLook.Magnitude > 0.1 then wantLook.Unit else F.look
			F.look = F.look:Lerp(wantLook, clamp(dt * 4, 0, 1)).Unit
			local horiz = V3(F.look.X, 0, F.look.Z)
			horiz = if horiz.Magnitude > 0.05 then horiz.Unit else V3(0, 0, -1)
			-- curva do caule: inclina para o alvo, recua no preparo, avanca no bote, balanca com o vento e murcha
			local sway = V3(sin(t * 1.7) * 0.25, 0, cos(t * 1.3) * 0.2)
			local lean = horiz * (0.9 - recoil * 1.6 + snap * 1.4) + sway - horiz * wiltK * 0.4
			local sink = wiltK * H * 0.85
			local prev = base - V3(0, (1 - growLin) * H * 0.8 + sink, 0)
			local h = H * grow * (1 - 0.25 * wiltK)
			local segL = h / NS
			local dirS = V3(0, 1, 0)
			for i, S in ipairs(F.stem) do
				local q = i / NS
				local bend = (V3(0, 1, 0) + lean * q * q * 1.2 + V3(0, -1, 0) * wiltK * q * 0.9)
				dirS = bend.Unit
				local nxt = prev + dirS * segL
				local mid = (prev + nxt) * 0.5
				S.p.Size = V3(math.max(0.05, segL * 1.08), S.th * (1 - 0.3 * wiltK), S.th * (1 - 0.3 * wiltK))
				S.p.CFrame = CFrame.lookAt(mid, nxt) * CFrame.Angles(0, math.pi / 2, 0)
				S.p.Color = (STEM:Lerp(STEM_D, q * 0.4)):Lerp(WILT, wiltK)
				local tout = (CFrame.lookAt(mid, nxt) * CFrame.Angles(0, 0, S.side)).RightVector
				local thornP = mid + tout * S.th * 0.5
				S.thorn.CFrame = CFrame.lookAt(thornP + tout * 0.35, thornP + tout * 2 + dirS * 0.6)
				S.thorn.Size = V3(0.22, 0.22, 0.9 * grow)
				S.thorn.Transparency = wiltK
				prev = nxt
			end
			local head = prev
			F.head = head
			-- folhas abrem rente ao chao
			for i, Lf in ipairs(F.leaves) do
				local ang = Lf.a + sin(t * 1.1 + i) * 0.06
				local out = V3(cos(ang), 0, sin(ang))
				local open = smooth(seg(t, 0.2, emergeT + 0.3)) * (1 - 0.5 * wiltK)
				local tilt = rad(75 - 60 * open + 25 * wiltK)
				local cf = CFrame.lookAt(base, base + out) * CFrame.Angles(-tilt, 0, 0) * CF(0, 0.1, -1.5 * open)
				Lf.p.CFrame = cf
				Lf.p.Size = V3(2.4 * open + 0.1, 0.2, 5 * open + 0.1)
				Lf.p.Color = Lf.p.Color:Lerp(WILT, wiltK * dt * 2)
			end
			-- cabeca: abertura (botao -> aberta), fecha no recuo, estala no bote, murcha caindo
			local axis = (dirS * 0.35 + F.look * 0.65).Unit
			if wiltK > 0 then
				axis = axis:Lerp(V3(0, -1, 0), wiltK * 0.7).Unit
			end
			local openTarget = smooth(seg(t, emergeT * 0.7, emergeT + 0.45)) * 0.85
			openTarget = openTarget * (1 - recoil * 0.8) + snap * 0.6
			F.open += (openTarget - F.open) * clamp(dt * 14, 0, 1)
			local o = F.open
			local right = axis:Cross(V3(0, 1, 0))
			right = if right.Magnitude > 0.05 then right.Unit else V3(1, 0, 0)
			local upv = right:Cross(axis).Unit
			local hs = 0.3 + 0.7 * grow
			hs *= 1.35
			for i, Pt in ipairs(F.petals) do
				local ang = Pt.a + sin(t * 0.7 + i) * 0.06
				local radial = (right * cos(ang) + upv * sin(ang))
				-- falange da base abre; a ponta curva para dentro (mandibula). No bote a ponta se estica.
				local theta = rad(16 + 40 * o + 55 * wiltK)
				local bend = rad(58 - 38 * clamp(o, 0, 1.4) - 30 * wiltK)
				local pdir = (axis * cos(theta) + radial * sin(theta)).Unit
				local tdir = (axis * cos(theta - bend) + radial * sin(theta - bend)).Unit
				local L1, L2 = 2.6 * hs, 2.2 * hs
				local root0 = head + axis * 0.2 * hs
				local mid = root0 + pdir * L1
				local c0 = root0 + pdir * L1 * 0.5
				local cf = CFrame.lookAt(c0, c0 + pdir, radial)
				Pt.p.CFrame = cf
				Pt.p.Size = V3(2 * hs, 0.42 * hs, L1)
				Pt.p.Color = PET_OUT:Lerp(WILT, wiltK)
				local c1 = mid + tdir * L2 * 0.45
				local cf2 = CFrame.lookAt(c1, c1 + tdir, radial)
				Pt.tip.CFrame = cf2
				Pt.tip.Size = V3(1.4 * hs, 0.36 * hs, L2)
				Pt.tip.Color = PET_OUT:Lerp(PINK_D, 0.4):Lerp(WILT, wiltK)
				Pt.inner.CFrame = cf * CF(0, -0.16 * hs, 0)
				Pt.inner.Size = V3(1.6 * hs, 0.2 * hs, L1 * 0.85)
				Pt.inner.Color = PET_IN:Lerp(WILT, wiltK)
				-- presas na borda interna da ponta, apontando para o centro da boca
				for j, fg in ipairs(Pt.fangs) do
					local q = (j - 0.5) / #Pt.fangs
					local side = (j % 2 == 0) and 1 or -1
					local lat = radial:Cross(tdir).Unit * side * 0.35 * hs
					local fp = mid + tdir * L2 * (0.15 + 0.7 * q) + lat - radial * 0.12 * hs
					local fd = (-radial * 0.85 + axis * 0.3).Unit
					fg.CFrame = CFrame.lookAt(fp + fd * 0.35 * hs, fp + fd)
					fg.Size = V3(0.24 * hs, 0.24 * hs, 0.95 * hs * (1 - wiltK))
					fg.Transparency = wiltK
				end
			end
			F.throat.Size = V3(2, 2, 2) * hs * (1 - wiltK * 0.6)
			F.throat.CFrame = CF(head + axis * 0.15 * hs)
			F.throat.Color = Color3.fromRGB(46, 8, 26):Lerp(WILT, wiltK)
			local mawS = (0.55 + 0.35 * o + snap * 0.5) * hs * (1 - wiltK * 0.7)
			F.maw.Size = V3(mawS, mawS, mawS)
			F.maw.CFrame = CF(head + axis * 0.75 * hs)
			F.maw.Color = ACID:Lerp(PINK_W, recoil * 0.5):Lerp(WILT, wiltK)
			F.light.Brightness = (1 + recoil * 2.5) * grow * (1 - wiltK)
			local dr = math.floor((2 + 6 * o) * (1 - wiltK))
			if F.drip.Rate ~= dr then
				F.drip.Rate = dr
			end
		end)
		-- poças da ultima esfera vivem ~5 s depois do impacto: a conjuracao espera por elas
		task.delay(life + 7, function()
			cleanup(token)
		end)
	end

	-- =================================================================================
	-- ACIDO (refeito 15/12 apos avaliacao: esfera/poca/corpo genericos). Referencias de efeitos de acido estilizado:
	-- liquido viscoso com bolhas internas, chiado de corrosao (faiscas e vapor), contaminacao que se espalha em
	-- dedos, coroa de respingo no impacto e mancha queimada que fica depois que o acido seca.
	-- Identidade: nectar da flor carnivora = gota viscosa amarelo-esverdeada com uma SEMENTE escura de sakura dentro
	-- e retalhos de petala sendo dissolvidos na superficie.
	-- =================================================================================
	local GOO = Color3.fromRGB(214, 255, 72)
	local GOO_D = Color3.fromRGB(110, 160, 24)
	local SCORCH = Color3.fromRGB(38, 30, 22)
	local function fizzEmitter(parent, rate)
		-- chiado: faiscas brancas-esverdeadas curtissimas saltando da superficie (corrosao ativa)
		return emitter(parent, {
			Texture = TEX.Spark, Color = ColorSequence.new(Color3.fromRGB(250, 255, 220), GOO), LightEmission = 0.8, Size = ns(0.28, 0.05),
			Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = ns(1.4), Lifetime = NumberRange.new(0.12, 0.25),
			Speed = NumberRange.new(4, 9), SpreadAngle = Vector2.new(60, 60), Acceleration = V3(0, -20, 0), Rate = rate or 0,
			EmissionDirection = Enum.NormalId.Top,
		})
	end
	local function vaporEmitter(parent, rate, size)
		return emitter(parent, {
			Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(226, 240, 150), Color3.fromRGB(140, 150, 110)), LightEmission = 0.1,
			LightInfluence = 0.7, Size = ns(size or 1, (size or 1) * 2.6), Transparency = ns(0.72, 1), Lifetime = NumberRange.new(0.7, 1.2),
			Speed = NumberRange.new(1.5, 3.5), SpreadAngle = Vector2.new(18, 18), Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-40, 40), Rate = rate or 0, EmissionDirection = Enum.NormalId.Top,
		})
	end

	-- gota viscosa: estica na direcao do voo e balanca como gelatina; semente escura girando dentro; bolhas internas
	FX["PredatorBloom:spit"] = function(d, token)
		local c = castOf(token)
		local from, vel, g = d.from, d.vel, tonumber(d.g) or 26
		if typeof(from) ~= "Vector3" or typeof(vel) ~= "Vector3" then
			return
		end
		local k = R.detail(from, false)
		c.data.orbs = c.data.orbs or {}
		local O = {}
		c.data.orbs[d.i] = O
		O.skin = ellipsoid({ Size = V3(2.2, 2.2, 2.2), Color = GOO, Material = Enum.Material.Glass, Transparency = 0.3 })
		own(token, O.skin)
		O.film = ellipsoid({ Size = V3(2.4, 2.4, 2.4), Color = GOO_D, Material = Enum.Material.ForceField, Transparency = 0.25 })
		own(token, O.film)
		O.seed = ellipsoid({ Size = V3(0.7, 1.1, 0.7), Color = Color3.fromRGB(70, 10, 40) })
		own(token, O.seed)
		O.glow = own(token, part({ Shape = Enum.PartType.Ball, Size = V3(0.9, 0.9, 0.9), Color = GOO, Material = Enum.Material.Neon, Transparency = 0.35 }))
		light(O.glow, GOO, 9, 1.2)
		-- rastro: gotas que pingam do corpo da gota + vapor fino (nao uma fita)
		O.drip = emitter(O.glow, {
			Texture = TEX.Glow, Color = ColorSequence.new(GOO, GOO_D), LightEmission = 0.4, Size = ns(0.38, 0.14),
			Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = ns(0.8, 1.6), Lifetime = NumberRange.new(0.35, 0.6),
			Speed = NumberRange.new(0, 1.5), Acceleration = V3(0, -45, 0), Rate = math.floor(14 + 14 * k),
		})
		O.vapor = vaporEmitter(O.glow, math.floor(6 + 6 * k), 0.8)
		O.bubbles = {}
		for j = 1, (if k > 0.5 then 4 else 2) do
			local b = own(token, part({ Shape = Enum.PartType.Ball, Size = V3(0.3, 0.3, 0.3), Color = Color3.fromRGB(245, 255, 210), Material = Enum.Material.Glass, Transparency = 0.2 }))
			O.bubbles[j] = { p = b, ph = rand() * TAU, sp = 1.5 + rand() }
		end
		-- retalhos de petala grudados, dissolvendo durante o voo
		O.cards = {}
		for j = 1, 2 do
			local P, L = petalCard(token, 1.0, 0.6, PETAL[j + 1], 1.3)
			O.cards[j] = { P = P, L = L, ph = j * 2.6 }
		end
		-- fio de saliva entre a boca e a gota que estica e arrebenta
		local a0 = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(from) }))
		local at0, at1 = Instance.new("Attachment"), Instance.new("Attachment")
		at0.Parent = a0
		at1.Parent = O.glow
		local strand = Instance.new("Beam")
		strand.Attachment0, strand.Attachment1 = at0, at1
		strand.FaceCamera = true
		strand.Texture = TEX.Glow
		strand.Color = ColorSequence.new(GOO)
		strand.LightEmission = 0.3
		strand.Width0, strand.Width1 = 0.5, 0.3
		strand.Segments = 6
		strand.Parent = a0
		VFXKit.emit("Sparks", from, math.floor(4 + 6 * k), GOO, vel.Unit)
		sfx(SFX.Swing, from, 0.5, 0.55)
		every(token, 3, function(_, dt, t)
			if O.dead then
				return
			end
			local v = vel + V3(0, -g * t, 0)
			local p = from + vel * t + V3(0, -0.5 * g * t * t, 0)
			O.pos = p
			local dir = if v.Magnitude > 0.1 then v.Unit else V3(0, -1, 0)
			-- gelatina: estica com a velocidade e oscila (squash-and-stretch amortecido)
			local wob = sin(t * 26) * 0.12 * math.exp(-t * 1.5)
			local stretch = 1.25 + wob
			local cf = CFrame.lookAt(p, p + dir)
			O.skin.CFrame = cf
			O.skin.Size = V3(2.2 / math.sqrt(stretch), 2.2 / math.sqrt(stretch), 2.2 * stretch)
			O.film.CFrame = cf * CFrame.Angles(0, 0, t * 4)
			O.film.Size = O.skin.Size * 1.08
			O.seed.CFrame = cf * CFrame.Angles(t * 5, t * 3, 0)
			O.glow.CFrame = cf * CF(0, 0, 0.35)
			for _, B in ipairs(O.bubbles) do
				local a = B.ph + t * B.sp * 3
				B.p.CFrame = cf * CF(cos(a) * 0.55, sin(a * 1.3) * 0.55, ((t * B.sp + B.ph) % 1.4) - 0.7)
			end
			for _, Cd in ipairs(O.cards) do
				local q = clamp(t / 0.9, 0, 1)
				Cd.P.CFrame = cf * CFrame.Angles(0, 0, Cd.ph + t) * CF(0, 1.05, 0) * CFrame.Angles(math.pi / 2, 0, 0)
				Cd.P.Size = V3(0.6 * (1 - q * 0.7), 0.05, 1.0 * (1 - q * 0.7))
				setAlpha(Cd.L, q * 0.9)
			end
			if t < 0.3 then
				strand.Width1 = 0.3 * (1 - t / 0.3)
				strand.Transparency = NumberSequence.new(t / 0.3)
			elseif strand.Parent then
				strand:Destroy()
				VFXKit.emit("Sparks", from:Lerp(p, 0.5), 3, GOO, V3(0, -1, 0))
			end
		end)
	end

	-- mancha de contaminacao no chao: lobos irregulares + dedos que se espalham + queimado por baixo
	local function puddle(token, pos, r, life, k)
		local folder = {}
		local scorch = ellipsoid({ Size = V3(0.1, 0.08, 0.1), Color = SCORCH, Transparency = 0.15 })
		own(token, scorch)
		local blobs = {}
		local nb = math.floor(5 + 3 * k)
		for i = 1, nb do
			local ang = (i / nb) * TAU + rand() * 0.5
			local off = if i == 1 then Vector3.zero else V3(cos(ang), 0, sin(ang)) * r * (0.25 + rand() * 0.35)
			local sc = if i == 1 then 1 else 0.4 + rand() * 0.35
			local b = ellipsoid({ Size = V3(0.1, 0.1, 0.1), Color = GOO:Lerp(GOO_D, rand() * 0.6), Material = Enum.Material.Glass, Transparency = 0.12 })
			own(token, b)
			blobs[i] = { p = b, off = off, sc = sc, ph = rand() * TAU, yaw = rand() * TAU }
		end
		-- dedos: o acido rasteja para fora
		local fingers = {}
		for i = 1, math.floor(4 + 4 * k) do
			local f = ellipsoid({ Size = V3(0.1, 0.06, 0.1), Color = GOO_D, Material = Enum.Material.Glass, Transparency = 0.2 })
			own(token, f)
			fingers[i] = { p = f, a = rand() * TAU, len = r * (0.5 + rand() * 0.6), w = 0.5 + rand() * 0.6, d = rand() * 0.4 }
		end
		local glowHost = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.05, 0.1, 0.1), Color = GOO, Material = Enum.Material.Neon, Transparency = 0.7 }))
		local host = own(token, part({ Transparency = 1, Size = V3(r * 1.3, 0.2, r * 1.3), CFrame = CF(pos + V3(0, 0.3, 0)) }))
		local vapor = vaporEmitter(host, math.floor(4 + 5 * k), 1.2)
		vapor.Shape = Enum.ParticleEmitterShape.Box
		local fizz = fizzEmitter(host, math.floor(10 + 16 * k))
		fizz.Shape = Enum.ParticleEmitterShape.Box
		local L = light(host, GOO, r * 2.4, 0)
		local bubAcc = 0
		local up = pos + V3(0, 0.24, 0)
		every(token, life + 1.6, function(a, dt, t)
			local grow = 1 - (1 - clamp(t / 0.45, 0, 1)) ^ 3
			local spread = clamp(t / life, 0, 1)
			local dry = clamp((t - life * 0.8) / (life * 0.2), 0, 1)
			local gone = clamp((t - life) / 1.6, 0, 1)
			-- queimado: cresce com o acido e fica depois que ele seca (some por ultimo)
			local ss = r * 2.5 * grow * (1 + 0.15 * spread)
			scorch.CFrame = CF(pos + V3(0, 0.16, 0))
			scorch.Size = V3(ss, 0.08, ss)
			scorch.Transparency = 0.15 + 0.85 * gone
			for i, B in ipairs(blobs) do
				local s = r * 2 * B.sc * grow * (1 + 0.12 * spread) * (1 - dry * 0.45)
				local wob = 1 + 0.05 * sin(t * 3 + B.ph)
				B.p.CFrame = CF(up + B.off * (grow + spread * 0.25) + V3(0, i * 0.01, 0)) * CFrame.Angles(0, B.yaw, 0)
				B.p.Size = V3(s * wob, 0.22 * (1 - dry * 0.6), s * (1.15 - 0.1 * wob))
				B.p.Color = (GOO:Lerp(GOO_D, 0.3 + 0.3 * sin(t * 2 + B.ph))):Lerp(Color3.fromRGB(150, 140, 60), dry)
				B.p.Transparency = 0.12 + 0.88 * gone
			end
			for _, Fg in ipairs(fingers) do
				local q = smooth(clamp((t - Fg.d) / (life * 0.6), 0, 1))
				local len = Fg.len * q
				local dirF = V3(cos(Fg.a), 0, sin(Fg.a))
				Fg.p.CFrame = CFrame.lookAt(up + dirF * (r * 0.6 + len * 0.5), up + dirF * (r + len)) + V3(0, 0.005, 0)
				Fg.p.Size = V3(Fg.w * (1 - dry * 0.5), 0.16, math.max(0.1, len))
				Fg.p.Transparency = 0.2 + 0.8 * math.max(gone, 1 - grow)
			end
			local gl = r * 1.6 * grow
			glowHost.Size = V3(0.05, gl, gl)
			glowHost.CFrame = CF(up + V3(0, 0.12, 0)) * CFrame.Angles(0, 0, math.pi / 2)
			glowHost.Transparency = 0.62 + 0.12 * sin(t * 6) + 0.38 * dry
			L.Brightness = 1.2 * grow * (1 - dry)
			if dry > 0.2 then
				fizz.Enabled = false
				vapor.Rate = 2
			end
			bubAcc += dt
			if dry < 0.5 and bubAcc > (0.2 - 0.1 * k) then
				bubAcc = 0
				local ang = rand() * TAU
				local bp = up + V3(cos(ang), 0, sin(ang)) * (rand() * r * 0.8) + V3(0, 0.1, 0)
				local b = part({ Shape = Enum.PartType.Ball, Size = V3(0.2, 0.2, 0.2), Color = GOO:Lerp(Color3.new(1, 1, 1), 0.3), Material = Enum.Material.Glass, Transparency = 0.15 })
				own(token, b)
				local bs = 0.45 + rand() * 0.8
				every(token, 0.5 + rand() * 0.3, function(q)
					local z = bs * math.sin(q * math.pi * 0.88)
					b.Size = V3(z, z * 0.75, z)
					b.CFrame = CF(bp + V3(0, z * 0.25, 0))
				end, function()
					b:Destroy()
					VFXKit.emit("Sparks", bp + V3(0, 0.25, 0), 3, GOO, V3(0, 1, 0))
				end)
			end
		end)
	end

	-- coroa de respingo: anel de espinhos de liquido que sobe e desaba + borrifo direcional + vapor de corrosao
	local function splash(token, pos, n, k, scale)
		scale = scale or 1
		local nn = math.floor(7 + 5 * k)
		for i = 1, nn do
			local a = i / nn * TAU + rand() * 0.3
			local out = V3(cos(a), 0, sin(a))
			local sp = ellipsoid({ Size = V3(0.3, 0.3, 0.3), Color = GOO:Lerp(GOO_D, rand() * 0.4), Material = Enum.Material.Glass, Transparency = 0.15 })
			own(token, sp)
			local h = (1.2 + rand() * 1.6) * scale
			every(token, 0.55, function(q)
				local up2 = math.sin(q * math.pi) * h
				local p = pos + out * (0.6 + q * 1.8) * scale + n * up2
				sp.CFrame = CFrame.lookAt(p, p + (out * 0.4 + n).Unit)
				sp.Size = V3(0.32, 0.32, 0.4 + up2 * 0.7) * scale * (1 - q * 0.5)
				sp.Transparency = 0.15 + 0.85 * q ^ 2
			end, function()
				sp:Destroy()
			end)
		end
		local host = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CFrame.lookAt(pos, pos + n) }))
		local spl = emitter(host, {
			Texture = TEX.Glow, Color = ColorSequence.new(GOO, GOO_D), LightEmission = 0.4, Size = ns(0.5, 0.18),
			Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = ns(1.4, 0.4), Lifetime = NumberRange.new(0.4, 0.75),
			Speed = NumberRange.new(12, 26), SpreadAngle = Vector2.new(70, 70), Acceleration = V3(0, -55, 0), Drag = 1.2,
			EmissionDirection = Enum.NormalId.Front,
		})
		spl:Emit(math.floor(12 + 14 * k))
		local fz = fizzEmitter(host, 0)
		fz.EmissionDirection = Enum.NormalId.Front
		fz:Emit(math.floor(8 + 10 * k))
		local vp = vaporEmitter(host, 0, 1.6)
		vp.EmissionDirection = Enum.NormalId.Front
		vp:Emit(math.floor(3 + 4 * k))
		task.delay(1.3, function()
			host:Destroy()
		end)
	end

	-- ACERTO NO JOGADOR: o nectar ENVOLVE o corpo (gotas grossas voam do ponto de contato e se achatam em volta do
	-- tronco), atravessa e respinga do outro lado; quem foi atingido leva o nectar na "lente" da camera.
	local function screenSplat(dirSide)
		local pg = E.lp and E.lp:FindFirstChildOfClass("PlayerGui")
		if not pg then
			return
		end
		local g = Instance.new("ScreenGui")
		g.Name = "AcidSplat"
		g.IgnoreGuiInset = true
		g.DisplayOrder = 4
		g.ResetOnSpawn = false
		g.Parent = pg
		local blots = {}
		local n = 5
		for i = 1, n do
			-- concentrados na borda do lado de onde veio a gota (o centro da tela continua legivel)
			local side = if rand() < 0.75 then dirSide else -dirSide
			if side == 0 then
				side = 1
			end
			local x = clamp(0.5 + side * (0.3 + rand() * 0.18), 0.06, 0.94)
			local y = 0.12 + rand() * 0.62
			local sz = 45 + rand() * 95
			local f = Instance.new("Frame")
			f.BorderSizePixel = 0
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Position = UDim2.fromScale(x, y)
			f.Size = UDim2.fromOffset(sz * 0.3, sz * 0.3)
			f.BackgroundColor3 = GOO:Lerp(GOO_D, rand() * 0.5)
			f.BackgroundTransparency = 0.5
			-- satelites: deixam a borda irregular (nao e um circulo de interface)
			for j = 1, 3 do
				local sat = Instance.new("Frame")
				sat.BorderSizePixel = 0
				sat.AnchorPoint = Vector2.new(0.5, 0.5)
				local a2 = rand() * TAU
				sat.Position = UDim2.fromScale(0.5 + cos(a2) * 0.42, 0.5 + sin(a2) * 0.42)
				local ss = 0.25 + rand() * 0.3
				sat.Size = UDim2.fromScale(ss, ss)
				sat.BackgroundColor3 = f.BackgroundColor3
				sat.BackgroundTransparency = 0.5
				Instance.new("UICorner", sat).CornerRadius = UDim.new(1, 0)
				sat.Parent = f
			end
			local grad = Instance.new("UIGradient")
			grad.Rotation = 65
			grad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 0.55) })
			grad.Parent = f
			Instance.new("UICorner", f).CornerRadius = UDim.new(1, 0)
			local st = Instance.new("UIStroke")
			st.Color = GOO_D
			st.Thickness = 2
			st.Transparency = 0.4
			st.Parent = f
			-- brilho especular (parece liquido na lente)
			local hi = Instance.new("Frame")
			hi.BorderSizePixel = 0
			hi.AnchorPoint = Vector2.new(0.5, 0.5)
			hi.Position = UDim2.fromScale(0.32, 0.3)
			hi.Size = UDim2.fromScale(0.22, 0.16)
			hi.BackgroundColor3 = Color3.fromRGB(250, 255, 230)
			hi.BackgroundTransparency = 0.35
			Instance.new("UICorner", hi).CornerRadius = UDim.new(1, 0)
			hi.Parent = f
			-- rastro que escorre
			local run = Instance.new("Frame")
			run.BorderSizePixel = 0
			run.AnchorPoint = Vector2.new(0.5, 0)
			run.Position = UDim2.fromScale(0.5, 0.5)
			run.Size = UDim2.fromScale(0.32, 0)
			run.BackgroundColor3 = f.BackgroundColor3
			run.BackgroundTransparency = 0.45
			run.ZIndex = 0
			Instance.new("UICorner", run).CornerRadius = UDim.new(1, 0)
			run.Parent = f
			f.Parent = g
			table.insert(blots, { f = f, hi = hi, run = run, st = st, sz = sz, y = y, sp = 0.03 + rand() * 0.08, d = (i - 1) * 0.015 })
		end
		local t0 = os.clock()
		local conn
		conn = game:GetService("RunService").PreRender:Connect(function()
			local t = os.clock() - t0
			for _, B in ipairs(blots) do
				local q = math.max(0, t - B.d)
				local hit = 1 - (1 - math.min(1, q / 0.08)) ^ 3 -- estala na lente
				local s = B.sz * (0.3 + 0.75 * hit) * (1 + 0.05 * math.sin(q * 18) * math.exp(-q * 6))
				local fall = math.max(0, q - 0.25) ^ 1.4 * B.sp
				B.f.Size = UDim2.fromOffset(s, s * (1 + fall * 2.5))
				B.f.Position = UDim2.fromScale(B.f.Position.X.Scale, B.y + fall * 0.5)
				B.run.Size = UDim2.fromScale(0.32, 0.5 + fall * 9)
				local fade = clamp((q - 0.8) / 0.6, 0, 1)
				B.f.BackgroundTransparency = 0.5 + 0.5 * fade
				for _, ch in ipairs(B.f:GetChildren()) do
					if ch:IsA("Frame") and ch ~= B.hi and ch ~= B.run then
						ch.BackgroundTransparency = 0.5 + 0.5 * fade
					end
				end
				B.run.BackgroundTransparency = 0.45 + 0.55 * fade
				B.hi.BackgroundTransparency = 0.35 + 0.65 * fade
				B.st.Transparency = 0.4 + 0.6 * fade
			end
			if t > 1.6 then
				conn:Disconnect()
				g:Destroy()
			end
		end)
	end

	local function engulf(token, pos, target, k)
		local tr = rootOf(target)
		if not tr then
			return
		end
		local into = tr.Position - pos
		into = if into.Magnitude > 0.1 then into.Unit else V3(0, 0, 1)
		-- gotas que envolvem: saem do ponto de contato e grudam NA SUPERFICIE das partes do corpo
		local bodyParts = {}
		for _, bp in ipairs(target:GetDescendants()) do
			if bp:IsA("BasePart") and bp.Name ~= "HumanoidRootPart" and bp.Transparency < 0.9 and bp.Size.Magnitude > 0.9 and bp.Size.Magnitude < 6
				and not bp:FindFirstAncestorWhichIsA("Accessory") then
				table.insert(bodyParts, bp)
			end
		end
		if #bodyParts == 0 then
			return
		end
		local nG = math.floor(6 + 5 * k)
		for i = 1, nG do
			local hostP = bodyParts[rand(1, #bodyParts)]
			-- face voltada para o lado de onde veio a gota (o nectar bate e espalha daquele lado)
			local faces = { V3(1, 0, 0), V3(-1, 0, 0), V3(0, 0, 1), V3(0, 0, -1), V3(0, 1, 0) }
			local best, bd = faces[1], -2
			for _, fn in ipairs(faces) do
				local w = hostP.CFrame:VectorToWorldSpace(fn):Dot(-into) + rand() * 0.9
				if w > bd then
					best, bd = fn, w
				end
			end
			local hs = hostP.Size * 0.5
			local tang = V3(rand() - 0.5, rand() - 0.5, rand() - 0.5) * 1.2
			local offL = best * hs + (tang - best * tang:Dot(best)) * hs
			local g = ellipsoid({ Size = V3(0.9, 0.9, 0.9), Color = GOO:Lerp(GOO_D, rand() * 0.4), Material = Enum.Material.Glass, Transparency = 0.1 })
			own(token, g)
			local delay = rand() * 0.06
			every(token, 0.75, function(a, _, t)
				local r2 = rootOf(target)
				if not r2 then
					return
				end
				local q = clamp((t - delay) / 0.16, 0, 1)
				if not hostP.Parent then
					return
				end
				local dest = CF(hostP.CFrame:PointToWorldSpace(offL))
				local p0 = pos
				local arc = sin(q * math.pi) * 1.2
				local p = p0:Lerp(dest.Position, q * q) + V3(0, arc, 0)
				local nrm = hostP.CFrame:VectorToWorldSpace(best)
				if q < 1 then
					-- em voo: gota esticada na direcao do movimento
					g.CFrame = CFrame.lookAt(p, dest.Position)
					g.Size = V3(0.55, 0.55, 1.2 - 0.4 * q)
				else
					-- grudou: achata contra o corpo, escorre um pouco e cede lugar as manchas do estado
					local after = t - delay - 0.16
					local splat = 1 - math.exp(-after * 18)
					g.CFrame = CFrame.lookAt(dest.Position - V3(0, after * 0.8, 0), dest.Position - V3(0, after * 0.8, 0) + nrm)
					g.Size = V3(0.8 + 0.4 * splat, 0.95 + 0.5 * splat, 0.5 - 0.25 * splat)
				end
				g.Transparency = 0.1 + 0.9 * clamp((a - 0.6) / 0.4, 0, 1)
			end, function()
				g:Destroy()
			end)
		end
		-- respingo que atravessa e sai pelas costas
		local host = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CFrame.lookAt(tr.Position, tr.Position + into) }))
		local exit = emitter(host, {
			Texture = TEX.Glow, Color = ColorSequence.new(GOO, GOO_D), LightEmission = 0.35, Size = ns(0.55, 0.15),
			Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = ns(2, 0.6), Lifetime = NumberRange.new(0.35, 0.6),
			Speed = NumberRange.new(18, 34), SpreadAngle = Vector2.new(28, 28), Acceleration = V3(0, -60, 0), Drag = 1.5,
			EmissionDirection = Enum.NormalId.Front,
		})
		exit:Emit(math.floor(10 + 12 * k))
		task.delay(1, function()
			host:Destroy()
		end)
		if target == (E.lp and E.lp.Character) then
			local cam = workspace.CurrentCamera
			local side = 0
			if cam then
				side = if cam.CFrame.RightVector:Dot(-into) > 0 then 1 else -1
			end
			screenSplat(side)
			VFXKit.hitStop(0.07)
			VFXKit.screenFlash(GOO, 0.22, 0.25)
			VFXKit.shake(0.7, 7)
		end
	end

	FX["PredatorBloom:pop"] = function(d, token)
		local c = castOf(token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local O = c.data.orbs and c.data.orbs[d.i]
		if O then
			O.dead = true
			for _, p in ipairs({ O.skin, O.film, O.seed, O.glow }) do
				if p.Parent then
					p:Destroy()
				end
			end
			for _, B in ipairs(O.bubbles) do
				B.p:Destroy()
			end
			for _, Cd in ipairs(O.cards) do
				Cd.P:Destroy()
			end
		end
		local k = R.detail(pos, false)
		local n = if typeof(d.normal) == "Vector3" then d.normal else V3(0, 1, 0)
		if d.kind == "player" then
			engulf(token, pos, d.target, k)
		end
		splash(token, pos, n, k, 1)
		-- semente escura arrebenta em lascas
		VFXKit.emit("Shards", pos, math.floor(3 + 4 * k), Color3.fromRGB(80, 14, 44))
		shake(pos, 0.35)
		sfx(SFX.Hit, pos, 0.55, 0.6 + rand() * 0.1)
		local g = d.ground
		if typeof(g) == "Vector3" then
			local life = tonumber(d.life) or 5
			local r = tonumber(d.r) or 4.8
			local drop = pos.Y - g.Y
			local delay = 0.35
			if drop > 1.5 then
				-- escorre pela superficie atingida ate o chao (fio de gotas + respingo onde cai)
				local dh = part({ Transparency = 1, Size = V3(0.6, 0.2, 0.6), CFrame = CF(pos + n * 0.3) })
				own(token, dh)
				emitter(dh, {
					Texture = TEX.Glow, Color = ColorSequence.new(GOO, GOO_D), LightEmission = 0.5, Size = ns(0.4, 0.2),
					Lifetime = NumberRange.new(drop / 30, drop / 24), Speed = NumberRange.new(0, 1.5), Acceleration = V3(0, -60, 0),
					Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = ns(1.8), Rate = math.floor(30 + 25 * k),
				})
				task.delay(0.7, function()
					dh:Destroy()
				end)
			end
			task.delay(delay, function()
				if R.casts[token] then
					puddle(token, g, r, life, k)
					splash(token, g + V3(0, 0.3, 0), V3(0, 1, 0), k * 0.6, 0.7)
				end
			end)
		end
	end

	FX["PredatorBloom:wilt"] = function(d, token)
		local c = castOf(token)
		local F = c.data.flower
		if not F then
			return
		end
		every(token, 1.4, function(a)
			F.wilt = smooth(a)
		end, function()
			-- o que sobrou afunda de vez: some em 0.4 s (sem toco parado no chao)
			local parts = { F.maw, F.throat }
			for _, Pt in ipairs(F.petals) do
				table.insert(parts, Pt.p)
				table.insert(parts, Pt.tip)
				table.insert(parts, Pt.inner)
				for _, fg in ipairs(Pt.fangs) do
					table.insert(parts, fg)
				end
			end
			for _, S in ipairs(F.stem) do
				table.insert(parts, S.p)
				table.insert(parts, S.thorn)
			end
			for _, Lf in ipairs(F.leaves) do
				table.insert(parts, Lf.p)
			end
			F.light.Brightness = 0
			F.drip.Enabled = false
			every(token, 0.4, function(q)
				for _, p in ipairs(parts) do
					p.Transparency = math.max(p.Transparency, q)
				end
			end)
		end)
		-- petalas se desprendem da cabeca murcha
		task.delay(0.45, function()
			if F.head and R.casts[token] then
				VFXKit.emit("Petals", F.head, 8, WILT:Lerp(PETAL[1], 0.5), V3(0, -1, 0))
			end
		end)
		sfx(SFX.WoodLand, F.base, 0.45, 0.55)
	end
end
