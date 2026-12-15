--!nolint
-- Inferno (Area 3), inimigos rigados. Identidade: ENERGIA NEGRA. Nucleo preto de verdade (pecas escuras, chama com
-- LightEmission 0), borda carmim-violeta brilhante e relampagos negros com contorno violeta. Nada do laranja do Vulcao.
-- Referencias: cortes cruzados de anime com quadro de impacto invertido (preto/branco), relampago negro contra
-- luz (contraste), lamina gigante caindo do ceu com fendas que brilham no chao (estilo de impacto de Galio).
return function(E)
	local FX, R, TEX, SFX = E.FX, E.R, E.TEX, E.SFX
	local sfx, shake, rootOf = E.sfx, E.shake, E.rootOf
	local own, castOf, cleanup, every = R.own, R.castOf, R.cleanup, R.every
	local part, ellipsoid, emitter, ns, light = R.part, R.ellipsoid, R.emitter, R.ns, R.light
	local smooth = R.smooth
	local V3, CF = Vector3.new, CFrame.new
	local rad, clamp, rand = math.rad, math.clamp, math.random
	local TAU = math.pi * 2
	local Workspace = game:GetService("Workspace")
	local RunService = game:GetService("RunService")
	local Lighting = game:GetService("Lighting")

	local BLACK = Color3.fromRGB(10, 4, 16)
	local VIOLET = Color3.fromRGB(150, 40, 255)
	local CRIMSON = Color3.fromRGB(255, 40, 90)
	local PALE = Color3.fromRGB(236, 214, 255)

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
	local function now()
		return Workspace:GetServerTimeNow()
	end

	-- chama NEGRA: miolo preto que nao soma luz, borda violeta
	local function darkFlame(parent, size, rate, extra)
		local props = {
			Texture = TEX.AuraFlame or TEX.Flame, Color = cs(BLACK, Color3.fromRGB(40, 8, 60), VIOLET, Color3.fromRGB(20, 0, 30)),
			Size = ns(size * 0.7, size * 1.2, size * 0.2), Transparency = ns(0.05, 0.15, 1), Lifetime = NumberRange.new(0.35, 0.6),
			Speed = NumberRange.new(2, 5), Acceleration = V3(0, 12, 0), Rate = rate, LightEmission = 0, Brightness = 1,
			Rotation = NumberRange.new(-25, 25), ZOffset = 0.2,
		}
		for k, v in pairs(extra or {}) do
			props[k] = v
		end
		local pe = emitter(parent, props)
		pe.LightEmission = props.LightEmission
		if TEX.AuraFlame then
			pe.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
			pe.FlipbookMode = Enum.ParticleFlipbookMode.Loop
			pe.FlipbookFramerate = NumberRange.new(20, 28)
			pe.FlipbookStartRandom = true
		end
		return pe
	end

	-- relampago negro: zigue-zague de segmentos escuros com contorno violeta, renovado a cada poucos quadros
	local function bolt(token, a, b, w, life)
		local segs = {}
		local n = 6
		local prev = a
		local dir = b - a
		local side = dir:Cross(V3(0, 1, 0))
		side = if side.Magnitude > 0.01 then side.Unit else V3(1, 0, 0)
		local up = side:Cross(dir).Unit
		for i = 1, n do
			local f = i / n
			local p = if i == n then b else a + dir * f + (side * (rand() - 0.5) + up * (rand() - 0.5)) * dir.Magnitude * 0.22
			local mid, len = (prev + p) * 0.5, (p - prev).Magnitude
			local cf = CFrame.lookAt(mid, p)
			table.insert(segs, own(token, part({ Size = V3(w, w, len), Color = BLACK, Material = Enum.Material.SmoothPlastic, CFrame = cf })))
			table.insert(segs, own(token, part({ Size = V3(w * 2.6, w * 2.6, len), Color = if i % 2 == 0 then VIOLET else CRIMSON,
				Material = Enum.Material.Neon, Transparency = 0.55, CFrame = cf })))
			prev = p
		end
		task.delay(life or 0.1, function()
			for _, s in ipairs(segs) do
				s:Destroy()
			end
		end)
	end

	-- quadro de impacto INVERTIDO (anime): 2 quadros em preto e branco com contraste estourado, depois violeta
	local function invertFrame(strength)
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Parent = Lighting
		every(nil, 0.45, function(_, _, t)
			if t < 0.06 then
				cc.Saturation, cc.Contrast, cc.Brightness, cc.TintColor = -1, 1.6 * strength, -0.25, Color3.new(1, 1, 1)
			else
				local e = 1 - clamp((t - 0.06) / 0.38, 0, 1)
				cc.Saturation, cc.Contrast, cc.Brightness = -0.4 * e, 0.4 * e * strength, -0.08 * e
				cc.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(220, 170, 255), e)
			end
		end, function()
			cc:Destroy()
		end)
	end

	-- fenda violeta no chao (textura de rachadura que brilha)
	local function crackGlow(token, pos, size, dur, col)
		local plate = own(token, part({ Transparency = 1, Size = V3(size, 0.05, size), CFrame = CF(pos + V3(0, 0.08, 0)) * CFrame.Angles(0, rand() * TAU, 0) }))
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Top
		sg.LightInfluence = 0
		sg.Brightness = 3
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 20
		sg.Parent = plate
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromScale(1, 1)
		img.Image = TEX.Crack
		img.ImageColor3 = col or VIOLET
		img.Parent = sg
		every(token, dur, function(a)
			img.ImageTransparency = if a < 0.1 then 1 - a * 10 else clamp((a - 0.7) / 0.3, 0, 1)
		end, function()
			plate:Destroy()
		end)
		return img
	end

	-- explosao negra media: clarao violeta, esfera escura que implode e estoura, fumaca preta, raios, fendas
	local function darkBlast(token, pos, Rr, opts)
		opts = opts or {}
		local cam = Workspace.CurrentCamera
		local camD = if cam then (cam.CFrame.Position - pos).Magnitude else 999
		if camD < Rr * 4 then
			invertFrame(clamp(1.3 - camD / (Rr * 4), 0.4, 1))
		end
		shake(pos, 1.2)
		sfx(SFX.HeavyImpact, pos, 1, 0.45)
		local at = anchor(token, pos + V3(0, 1, 0))
		local sphere = own(token, (ellipsoid({ Size = V3(1, 1, 1), Color = BLACK, Material = Enum.Material.SmoothPlastic, CFrame = CF(pos) })))
		local rim = own(token, (ellipsoid({ Size = V3(1, 1, 1), Color = VIOLET, Material = Enum.Material.Neon, Transparency = 0.5, CFrame = CF(pos) })))
		local df = darkFlame(at, Rr * 0.8, 0, { SpreadAngle = Vector2.new(180, 70), Speed = NumberRange.new(Rr * 1.5, Rr * 2.6), Drag = 3,
			Lifetime = NumberRange.new(0.6, 1), EmissionDirection = Enum.NormalId.Top })
		df:Emit(30)
		local smoke = emitter(at, {
			Texture = TEX.Smoke, Color = cs(Color3.fromRGB(30, 14, 40), BLACK), LightEmission = 0, Size = ns(Rr * 0.6, Rr * 1.6),
			Transparency = ns(0.15, 1), Lifetime = NumberRange.new(1.4, 2.2), Speed = NumberRange.new(Rr * 0.8, Rr * 1.6), SpreadAngle = Vector2.new(70, 70),
			Drag = 2, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30), EmissionDirection = Enum.NormalId.Top,
		})
		smoke:Emit(12)
		local sp = emitter(at, {
			Texture = TEX.Spark, Color = cs(PALE, VIOLET), Size = ns(0.6, 0), Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(Rr * 2, Rr * 4),
			SpreadAngle = Vector2.new(180, 180), Drag = 2, Brightness = 4,
		})
		sp:Emit(40)
		pcall(E.VFXKit.impact, pos, VIOLET, Rr / 6)
		local lt = light(at, VIOLET, Rr * 4, 8)
		if not opts.air then
			crackGlow(token, pos, Rr * 2.6, 5.5)
			if E.debris then
				E.debris(token, pos + V3(0, 1, 0), 12, { size = Rr * 0.12, speed = Rr * 1.8, up = Rr * 2.4, life = 1.6 })
			end
		end
		for i = 1, 6 do
			local a = (i / 6) * TAU + rand()
			bolt(token, pos + V3(0, 1, 0), pos + V3(math.cos(a) * Rr, rand() * Rr * 0.6, math.sin(a) * Rr), 0.35, 0.14)
		end
		every(token, 1.2, function(_, _, t)
			-- implode (0.08 s) e estoura
			local s = if t < 0.08 then Rr * 0.9 * (1 - t / 0.08) + 1 else Rr * 2.2 * (1 - (1 - clamp((t - 0.08) / 0.4, 0, 1)) ^ 3)
			sphere.Size = V3(s, s, s)
			rim.Size = V3(s, s, s) * 1.08
			local f = clamp((t - 0.2) / 0.6, 0, 1)
			sphere.Transparency = f
			rim.Transparency = 0.5 + 0.5 * f
			lt.Brightness = 8 * math.max(0, 1 - t)
		end, function()
			sphere:Destroy()
			rim:Destroy()
		end)
	end

	local function weaponsOf(model)
		local vis = typeof(model) == "Instance" and model:FindFirstChild("SkinVisual")
		if not vis then
			return {}
		end
		local rh = vis:FindFirstChild("RightHand", true)
		local out = {}
		for _, d in ipairs(vis:GetChildren()) do
			if d:IsA("BasePart") and d:FindFirstChild("BladeTip") then
				local side = "R"
				if rh and #out > 0 then
					local o = out[1]
					local dThis = (d.Position - rh.TransformedWorldCFrame.Position).Magnitude
					local dO = (o.p.Position - rh.TransformedWorldCFrame.Position).Magnitude
					if dThis < dO then
						o.side = "L"
					else
						side = "L"
					end
				end
				table.insert(out, { p = d, side = side })
			end
		end
		return out
	end
	local function setHidden(w, on)
		for _, d in ipairs(w:GetDescendants()) do
			if d:IsA("ParticleEmitter") or d:IsA("Trail") then
				d.Enabled = not on
			end
		end
		w.LocalTransparencyModifier = if on then 1 else 0
	end

	-- espada fora da mao (atributo BladeOut = "R" | "B"): esconde a arma da mao enquanto a copia voa
	local bladeOut = {}
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		local folder = Workspace:FindFirstChild("DreamcoreRPGEnemies")
		if not folder then
			return
		end
		for _, m in ipairs(folder:GetChildren()) do
			local v = m:GetAttribute("BladeOut")
			if v ~= bladeOut[m] then
				for _, w in ipairs(weaponsOf(m)) do
					setHidden(w.p, v == "B" or (v ~= nil and w.side == v))
				end
				bladeOut[m] = v
			end
		end
		for m in pairs(bladeOut) do
			if not m.Parent then
				bladeOut[m] = nil
			end
		end
	end)

	local function bladeCopy(token, model, side, scale)
		local src
		for _, w in ipairs(weaponsOf(model)) do
			if w.side == side or not src then
				src = w.p
			end
		end
		if not src then
			return nil
		end
		local c = src:Clone()
		for _, d in ipairs(c:GetDescendants()) do
			if not d:IsA("Attachment") then
				d:Destroy()
			end
		end
		c.LocalTransparencyModifier = 0
		c.Anchored = true
		c.CanCollide = false
		c.CanQuery = false
		c.Size = c.Size * (scale or 1)
		c.Parent = R.folder
		own(token, c)
		return c, src.Size.Y * (scale or 1)
	end

	-- =====================================================================================
	-- ESPADA LANCADA E CORTE SOMBRIO
	-- =====================================================================================
	FX["ThrownBlade:wind"] = function(d, token)
		local ws = weaponsOf(d.enemy)
		for _, w in ipairs(ws) do
			if w.side == "R" then
				local fl = own(token, darkFlame(w.p, 1.4, 40, { Shape = Enum.ParticleEmitterShape.Box }))
				task.delay((d.dur or 0.3) + 0.2, function()
					fl.Enabled = false
				end)
			end
		end
	end

	FX["ThrownBlade:throw"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		c.maxLife = 8
		local blade, len = bladeCopy(token, d.enemy, "R", 1.3)
		if not blade then
			return
		end
		local tr0 = Instance.new("Attachment")
		tr0.Position = V3(0, -len * 0.4, 0)
		tr0.Parent = blade
		local tr1 = Instance.new("Attachment")
		tr1.Position = V3(0, len * 0.5, 0)
		tr1.Parent = blade
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = tr0, tr1
		trail.Color = cs(PALE, VIOLET, BLACK)
		trail.Transparency = ns(0.1, 1)
		trail.Lifetime = 0.22
		trail.LightEmission = 0.5
		trail.Parent = blade
		darkFlame(blade, 1.6, 50, { Shape = Enum.ParticleEmitterShape.Box, Acceleration = V3(), Speed = NumberRange.new(0, 1) })
		local pos, vel = d.from, d.vel
		local tgt = d.target
		c.data.blade = blade
		local nextBolt = 0
		sfx(SFX.Swing, pos, 0.9, 0.7)
		every(token, 1.4, function(_, dt, t)
			if c.data.stopBlade then
				return
			end
			local r = tgt and typeof(tgt) == "Instance" and tgt:FindFirstChild("HumanoidRootPart")
			if r then
				local want = r.Position - pos
				if want.Magnitude > 0.5 then
					vel = vel.Unit:Lerp(want.Unit, clamp(dt * 1.1, 0, 1)).Unit * vel.Magnitude
				end
			end
			pos += vel * dt
			-- gira como lamina arremessada (no plano do voo)
			blade.CFrame = CFrame.lookAt(pos, pos + vel) * CFrame.Angles(t * 28, 0, 0)
			if t > nextBolt then
				nextBolt = t + 0.07
				bolt(token, pos, pos + V3(rand() - 0.5, rand() - 0.5, rand() - 0.5) * 6, 0.12, 0.07)
			end
			c.data.bladePos = pos
		end)
	end

	FX["ThrownBlade:stab"] = function(d, token)
		local c = castOf(token)
		c.data.stopBlade = true
		if c.data.blade then
			c.data.blade.Transparency = 1
		end
		local tk = token .. "s"
		local at = anchor(tk, d.pos)
		local sp = emitter(at, {
			Texture = TEX.Spark, Color = cs(PALE, VIOLET), Size = ns(0.5, 0), Lifetime = NumberRange.new(0.2, 0.4), Speed = NumberRange.new(14, 28),
			SpreadAngle = Vector2.new(180, 180), Brightness = 4,
		})
		sp:Emit(20)
		shake(d.pos, 0.4)
		sfx(SFX.Hit, d.pos, 0.8, 0.8)
		every(tk, 0.8, function() end, function()
			cleanup(tk)
		end)
	end

	FX["ThrownBlade:stuck"] = function(d, token)
		local c = castOf(token)
		c.data.stopBlade = true
		local b = c.data.blade
		if b and d.n then
			b.CFrame = CFrame.lookAt(d.pos, d.pos - d.n) * CFrame.Angles(rad(-90), 0, 0)
		end
	end

	FX["ThrownBlade:recall"] = function(d, token)
		local c = castOf(token)
		local b = c.data.blade
		local root = rootOf(d.enemy)
		if not b or not root then
			return
		end
		local p0 = b.Position
		every(token, 0.42, function(a)
			local p = p0:Lerp(root.Position + V3(0, 2, 0), smooth(a))
			b.CFrame = CF(p) * CFrame.Angles(a * 20, 0, 0)
		end, function()
			b.Transparency = 1
			cleanup(token)
		end)
	end

	FX["ThrownBlade:vanish"] = function(d, token)
		local tk = token .. "v"
		local at = anchor(tk, d.pos)
		local df = darkFlame(at, 5, 0, { SpreadAngle = Vector2.new(180, 180), Speed = NumberRange.new(10, 20), Drag = 4, Lifetime = NumberRange.new(0.3, 0.5) })
		df:Emit(18)
		sfx(SFX.Dash, d.pos, 0.9, 0.6)
		every(tk, 1, function() end, function()
			cleanup(tk)
		end)
	end

	FX["ThrownBlade:appear"] = function(d, token)
		local tk = token .. "a"
		local at = anchor(tk, d.pos)
		local df = darkFlame(at, 6, 0, { SpreadAngle = Vector2.new(180, 180), Speed = NumberRange.new(-16, -8), Lifetime = NumberRange.new(0.25, 0.4),
			Shape = Enum.ParticleEmitterShape.Sphere })
		at.Size = V3(8, 8, 8)
		df:Emit(22)
		for i = 1, 4 do
			local a = rand() * TAU
			bolt(tk, d.pos + V3(math.cos(a) * 6, rand() * 6 - 1, math.sin(a) * 6), d.pos, 0.2, 0.1)
		end
		every(tk, 1, function() end, function()
			cleanup(tk)
		end)
	end

	-- o X: duas laminas negras gigantes com gume carmim que se abrem do centro em ~4 quadros, ficam,
	-- e entao o X inteiro explode em chama negra ao longo das duas diagonais
	FX["ThrownBlade:xslash"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		local pos, dir, L = d.pos, d.dir or V3(0, 0, -1), d.len or 22
		local side = V3(-dir.Z, 0, dir.X)
		local diag = { (side + V3(0, 1, 0)).Unit, (side - V3(0, 1, 0)).Unit }
		local tk = token .. "x"
		local blades = {}
		for i, u in ipairs(diag) do
			local cfBase = CFrame.lookAt(pos, pos + u, dir)
			local core = own(tk, part({ Size = V3(0.6, 2.2, 0.1), Color = BLACK, Material = Enum.Material.SmoothPlastic, CFrame = cfBase }))
			local e1 = own(tk, part({ Size = V3(0.2, 0.5, 0.1), Color = CRIMSON, Material = Enum.Material.Neon, CFrame = cfBase }))
			local e2 = own(tk, part({ Size = V3(0.2, 0.5, 0.1), Color = PALE, Material = Enum.Material.Neon, CFrame = cfBase }))
			table.insert(blades, { core = core, e1 = e1, e2 = e2, cf = cfBase, t0 = (i - 1) * 0.07 })
		end
		local me = E.lp and E.lp.Character
		local cam = Workspace.CurrentCamera
		if cam and (cam.CFrame.Position - pos).Magnitude < 60 then
			invertFrame(1)
		end
		shake(pos, 1)
		sfx(SFX.Swing, pos, 1, 0.45)
		sfx(SFX.Hit, pos, 1, 0.5)
		every(tk, 0.7, function(_, _, t)
			for _, b in ipairs(blades) do
				local g = clamp((t - b.t0) / 0.07, 0, 1)
				local len = L * g
				local fade = clamp((t - 0.45) / 0.25, 0, 1)
				b.core.Size = V3(0.6 + 0.6 * fade, 2.2 * (1 - fade) + 0.1, math.max(0.1, len))
				b.e1.Size = V3(0.25, 0.4, math.max(0.1, len * 1.02))
				b.e2.Size = V3(0.12, 0.25, math.max(0.1, len * 0.9))
				b.core.CFrame = b.cf
				b.e1.CFrame = b.cf * CF(0, 1.15 * (1 - fade), 0)
				b.e2.CFrame = b.cf * CF(0, -1.15 * (1 - fade), 0)
				b.core.Transparency, b.e1.Transparency, b.e2.Transparency = fade, fade, fade
			end
		end, function()
			cleanup(tk)
		end)
	end

	FX["ThrownBlade:xboom"] = function(d, token)
		local pos, dir, L = d.pos, d.dir or V3(0, 0, -1), d.len or 22
		local side = V3(-dir.Z, 0, dir.X)
		local tk = token .. "b"
		darkBlast(tk, pos, 9, { air = pos.Y - E.groundY(pos) > 6 })
		-- explosao em X: rajadas de chama negra e raios ao longo das duas diagonais
		for _, u in ipairs({ (side + V3(0, 1, 0)).Unit, (side - V3(0, 1, 0)).Unit }) do
			for k = -3, 3 do
				local p = pos + u * (k / 3) * L * 0.5
				local at = anchor(tk, p)
				local df = darkFlame(at, 4, 0, { SpreadAngle = Vector2.new(180, 180), Speed = NumberRange.new(4, 10), Lifetime = NumberRange.new(0.5, 0.8),
					Acceleration = V3(0, 4, 0) })
				task.delay(math.abs(k) * 0.035, function()
					if df.Parent then
						df:Emit(5)
					end
				end)
				if k ~= 0 then
					bolt(tk, p, p + u * L * 0.18 + V3(rand() - 0.5, rand() - 0.5, rand() - 0.5) * 3, 0.18, 0.12)
				end
			end
		end
		every(tk, 3, function() end, function()
			cleanup(tk)
			cleanup(token)
		end)
	end

	-- =====================================================================================
	-- ESPADA ABISSAL GIGANTE
	-- =====================================================================================
	FX["AbyssGiantBlade:toss"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		c.maxLife = 12
		c.data.gb = {}
		local root = rootOf(d.enemy)
		if not root then
			return
		end
		local scale = d.scale or 5
		for i, side in ipairs(d.sides or { "R" }) do
			local blade, len0 = bladeCopy(token, d.enemy, side, 1)
			if blade then
				local size0 = blade.Size
				local tipGlow = own(token, (ellipsoid({ Size = V3(1, 1, 1), Color = VIOLET, Material = Enum.Material.Neon, Transparency = 0.2 })))
				local tipCore = own(token, (ellipsoid({ Size = V3(1, 1, 1), Color = PALE, Material = Enum.Material.Neon })))
				local aura = darkFlame(blade, 3, 0, { Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
					Acceleration = V3(0, 4, 0) })
				local lt = light(tipCore, VIOLET, 30, 0)
				local G = { blade = blade, size0 = size0, len0 = len0, tipGlow = tipGlow, tipCore = tipCore, aura = aura, lt = lt, k = 1 }
				c.data.gb[i] = G
				local from = root.Position + V3(0, 3, 0)
				local top = d.tops[i]
				local nextBolt = 0
				G.cf = CF(from)
				every(token, (d.dur or 0.45) + (d.grow or 0.75), function(_, _, t)
					local up = clamp(t / (d.dur or 0.45), 0, 1)
					local gr = clamp((t - (d.dur or 0.45)) / (d.grow or 0.75), 0, 1)
					local k = 1 + (scale - 1) * R.backOut(gr)
					G.k = k
					local p = from:Lerp(top, 1 - (1 - up) ^ 2)
					local spin = if up < 1 then CFrame.Angles(t * 18, 0, 0) else CFrame.Angles(math.pi, 0, 0) -- ponta para baixo no alto
					G.cf = CF(p) * spin
					blade.Size = size0 * k
					blade.CFrame = G.cf
					local tip = (G.cf * CF(0, blade.Size.Y * 0.5, 0)).Position
					local gs = 1 + 4 * gr * (0.8 + 0.2 * math.sin(t * 20))
					tipGlow.Size = V3(gs, gs, gs) * 1.6
					tipCore.Size = V3(gs, gs, gs) * 0.7
					tipGlow.CFrame, tipCore.CFrame = CF(tip), CF(tip)
					aura.Rate = 40 * gr
					aura.Size = ns(1.5 * k, 2.5 * k, 0.3)
					lt.Brightness = 6 * gr
					G.tip = tip
					if gr > 0 and t > nextBolt then
						nextBolt = t + 0.06
						local L = blade.Size.Y
						local s = (G.cf * CF(0, (rand() - 0.5) * L, 0)).Position
						bolt(token, s, s + V3(rand() - 0.5, rand() - 0.5, rand() - 0.5) * L * 0.5, 0.25, 0.07)
					end
				end)
				if i == 1 then
					sfx(SFX.Swing, root.Position, 0.9, 0.5)
				end
			end
		end
	end

	FX["AbyssGiantBlade:aim"] = function(d, token)
		local c = castOf(token)
		local G = c.data.gb and c.data.gb[d.i]
		local spot = d.spot
		-- aviso no chao: fenda violeta abrindo e anel de raios
		crackGlow(token, spot, 18, (d.dur or 0.45) + 0.5, CRIMSON)
		if not G then
			return
		end
		local p = G.cf.Position
		local nextBolt = 0
		every(token, d.dur or 0.45, function(a, _, t)
			-- a lamina gira e aponta a ponta para o alvo
			local dirv = (spot - p).Unit
			local cf = CFrame.lookAt(p, p + dirv) * CFrame.Angles(rad(-90), 0, 0)
			G.cf = G.cf:Lerp(cf, clamp(a * 3, 0, 1))
			G.blade.CFrame = G.cf
			local tip = (G.cf * CF(0, G.blade.Size.Y * 0.5, 0)).Position
			G.tipGlow.CFrame, G.tipCore.CFrame = CF(tip), CF(tip)
			if t > nextBolt then
				nextBolt = t + 0.08
				bolt(token, tip, spot + V3((rand() - 0.5) * 6, 0.5, (rand() - 0.5) * 6), 0.2, 0.06)
			end
		end)
	end

	FX["AbyssGiantBlade:launch"] = function(d, token)
		local c = castOf(token)
		local G = c.data.gb and c.data.gb[d.i]
		if not G then
			return
		end
		local from, to, T = G.cf.Position, d.to, math.max(0.08, d.dur or 0.2)
		local dirv = (to - from).Unit
		local cf0 = CFrame.lookAt(from, to) * CFrame.Angles(rad(-90), 0, 0)
		local a0 = Instance.new("Attachment")
		a0.Position = V3(-G.blade.Size.X * 0.4, 0, 0)
		a0.Parent = G.blade
		local a1 = Instance.new("Attachment")
		a1.Position = V3(G.blade.Size.X * 0.4, 0, 0)
		a1.Parent = G.blade
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Color = cs(VIOLET, BLACK)
		tr.Transparency = ns(0.2, 1)
		tr.Lifetime = 0.25
		tr.Parent = G.blade
		sfx(SFX.Dash, from, 1, 0.45)
		every(token, T, function(a)
			local k = a * a
			-- a ponta chega no ponto marcado (a lamina fica cravada com metade para fora)
			local tipTo = to - dirv * (G.blade.Size.Y * 0.35)
			local p = from:Lerp(tipTo - dirv * G.blade.Size.Y * 0.5, k)
			G.cf = cf0.Rotation + p
			G.blade.CFrame = G.cf
			local tip = (G.cf * CF(0, G.blade.Size.Y * 0.5, 0)).Position
			G.tipGlow.CFrame, G.tipCore.CFrame = CF(tip), CF(tip)
		end)
	end

	FX["AbyssGiantBlade:impact"] = function(d, token)
		local c = castOf(token)
		local G = c.data.gb and c.data.gb[d.i]
		local pos, Rr = d.pos, d.r or 12
		darkBlast(token .. "i" .. d.i, pos, Rr * 0.9, {})
		-- fogo negro persistente (mesmo raio do perigo do servidor)
		local host = own(token, part({ Transparency = 1, Size = V3(Rr * 1.6, 0.4, Rr * 1.6), CFrame = CF(pos + V3(0, 0.3, 0)) }))
		local bf = darkFlame(host, 3.6, 40, { Shape = Enum.ParticleEmitterShape.Box, EmissionDirection = Enum.NormalId.Top })
		local sparks = emitter(host, {
			Texture = TEX.Spark, Color = cs(PALE, VIOLET), Size = ns(0.3, 0), Lifetime = NumberRange.new(0.6, 1), Speed = NumberRange.new(3, 7),
			SpreadAngle = Vector2.new(40, 40), Rate = 12, Brightness = 3, EmissionDirection = Enum.NormalId.Top, Shape = Enum.ParticleEmitterShape.Box,
		})
		local nextBolt = 0
		every(token, 5.5, function(a, _, t)
			bf.Rate = 40 * (1 - a * a)
			sparks.Rate = 12 * (1 - a)
			if G and t > nextBolt and a < 0.8 then
				nextBolt = t + 0.25
				local p = pos + V3(0, rand() * 8, 0)
				bolt(token, p, p + V3(rand() - 0.5, 0, rand() - 0.5) * 10, 0.18, 0.08)
			end
			if G and a > 0.8 then
				local f = (a - 0.8) / 0.2
				G.blade.Transparency = f
				G.tipGlow.Transparency = 0.2 + 0.8 * f
				G.tipCore.Transparency = f
			end
		end, function()
			if d.i == #(c.data.gb or {}) or not c.data.gb then
				cleanup(token)
			end
		end)
	end
end
