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
		-- 15/12: sem cores no chao (pedido do criador)
		if true then
			return Instance.new("ImageLabel")
		end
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

	-- =====================================================================================
	-- 4.2 COMBO DE EXECUCAO AEREA e COMPRESSAO GRAVITACIONAL
	-- Referencias: "Thousand Cuts" (dezenas de cortes, quadro congelado, clarao e estilhaco), quadros de impacto
	-- monocromaticos de anime, colapso gravitacional (chao afunda, poeira empurrada rente ao chao, distorcao).
	-- =====================================================================================
	local function isMe(ch)
		return typeof(ch) == "Instance" and ch == (E.lp and E.lp.Character)
	end
	-- o cliente dono do corpo segura a velocidade decidida pelo servidor por alguns quadros
	local function enforce(ch, vel, dur)
		local r = ch and ch:FindFirstChild("HumanoidRootPart")
		if not r then
			return
		end
		every(nil, dur, function()
			if r.Parent then
				r.AssemblyLinearVelocity = vel
			end
		end)
	end

	FX["AerialExecutionCombo:vanish"] = FX["ThrownBlade:vanish"]
	FX["AerialExecutionCombo:appear"] = FX["ThrownBlade:appear"]

	FX["AerialExecutionCombo:launch"] = function(d, token)
		local tk = token .. "l" .. tostring(os.clock())
		local pos = d.pos
		if pos then
			local at = anchor(tk, pos)
			local sl = emitter(at, {
				Texture = TEX.SpeedLines, Color = cs(PALE), Size = ns(4, 1), Transparency = ns(0.2, 1), Lifetime = NumberRange.new(0.25, 0.4),
				Speed = NumberRange.new(60, 90), SpreadAngle = Vector2.new(8, 8), Orientation = Enum.ParticleOrientation.VelocityParallel,
				EmissionDirection = Enum.NormalId.Top, LightEmission = 0.6,
			})
			sl:Emit(24)
			bolt(tk, pos, pos + V3(0, 14, 0), 0.3, 0.12)
			every(tk, 0.8, function() end, function()
				cleanup(tk)
			end)
		end
		shake(pos or V3(), 0.6)
		sfx(SFX.Hit, pos or V3(), 0.9, 0.7)
		if isMe(d.victim) then
			invertFrame(0.6)
			enforce(d.victim, V3(0, d.speed or 120, 0), d.dur or 0.3)
		end
	end

	FX["AerialExecutionCombo:slam"] = function(d, token)
		local ch = d.victim
		local r = typeof(ch) == "Instance" and ch:FindFirstChild("HumanoidRootPart")
		shake(d.pos or V3(), 0.9)
		sfx(SFX.HeavyImpact, d.pos or V3(), 0.9, 0.8)
		if r then
			local att = Instance.new("Attachment")
			att.Parent = r
			local fl = darkFlame(att, 4, 70, { Lifetime = NumberRange.new(0.2, 0.3), Speed = NumberRange.new(0, 1), Acceleration = V3(0, 50, 0) })
			task.delay(0.9, function()
				fl.Enabled = false
				task.delay(0.4, function()
					att:Destroy()
				end)
			end)
		end
		if isMe(ch) and r then
			invertFrame(1)
			local sp = d.speed or 230
			every(nil, 1.4, function()
				if r.Parent and r.Position.Y - E.groundY(r.Position) > 3.5 then
					local v = r.AssemblyLinearVelocity
					r.AssemblyLinearVelocity = V3(v.X * 0.2, -sp, v.Z * 0.2)
				end
			end)
		end
	end

	FX["AerialExecutionCombo:crater"] = function(d, token)
		local tk = token .. "c"
		darkBlast(tk, d.pos, d.r or 14, {})
		if E.debris then
			E.debris(tk, d.pos + V3(0, 1, 0), 10, { size = 1.8, speed = 22, up = 34, life = 1.6 })
		end
		task.delay(6, function()
			cleanup(tk)
		end)
	end

	FX["AerialExecutionCombo:bounce"] = function(d)
		if isMe(d.victim) then
			enforce(d.victim, V3(0, d.speed or 85, 0), d.dur or 0.22)
		end
	end

	-- espada envolta em fogo negro abissal (atributo AbyssBlade)
	FX["AerialExecutionCombo:ignite"] = function(d, token)
		local ws = weaponsOf(d.enemy)
		local root = rootOf(d.enemy)
		for _, w in ipairs(ws) do
			local fl = own(token, darkFlame(w.p, 2.6, 80, { Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume }))
			local edge = own(token, emitter(w.p, {
				Texture = TEX.Spark, Color = cs(PALE, VIOLET), Size = ns(0.3, 0), Lifetime = NumberRange.new(0.3, 0.6), Speed = NumberRange.new(2, 6),
				Rate = 40, Brightness = 3, Shape = Enum.ParticleEmitterShape.Box, SpreadAngle = Vector2.new(180, 180),
			}))
			own(token, light(w.p, VIOLET, 20, 4))
		end
		if root then
			sfx(SFX.Swing, root.Position, 1, 0.4)
		end
	end

	-- DEZ CORTES: no mundo, dez laminas de luz negra atravessando o jogador em angulos diferentes, uma a cada
	-- 50 ms; para a vitima, os mesmos cortes riscam a TELA e no fim estilhacam junto do clarao
	FX["AerialExecutionCombo:cuts"] = function(d, token)
		local tk = token .. "k"
		local ch = d.victim
		local r = typeof(ch) == "Instance" and ch:FindFirstChild("HumanoidRootPart")
		local center = if r then r.Position else d.pos
		local n = d.n or 10
		local blades = {}
		for i = 1, n do
			local ax = CFrame.Angles(rand() * math.pi, rand() * math.pi, rand() * math.pi)
			local cf = CF(center) * ax
			local core = own(tk, part({ Size = V3(0.18, 0.18, 0.1), Color = BLACK, Material = Enum.Material.SmoothPlastic, CFrame = cf, Transparency = 1 }))
			local glow = own(tk, part({ Size = V3(0.5, 0.5, 0.1), Color = if i % 2 == 0 then VIOLET else CRIMSON, Material = Enum.Material.Neon, CFrame = cf, Transparency = 1 }))
			table.insert(blades, { core = core, glow = glow, cf = cf, t0 = (i - 1) * 0.05 })
		end
		every(tk, n * 0.05 + 0.6, function(_, _, t)
			local c2 = if r and r.Parent then r.Position else center
			for _, b in ipairs(blades) do
				local g = clamp((t - b.t0) / 0.04, 0, 1)
				local fade = clamp((t - (n * 0.05 + 0.15)) / 0.3, 0, 1)
				local L = 16 * g
				local cf = b.cf.Rotation + c2
				b.core.CFrame, b.glow.CFrame = cf, cf
				b.core.Size = V3(0.18, 0.18, math.max(0.1, L))
				b.glow.Size = V3(0.55, 0.55, math.max(0.1, L * 1.05))
				local vis = if g > 0 then fade else 1
				b.core.Transparency = vis
				b.glow.Transparency = if g > 0 then 0.3 + 0.7 * fade else 1
			end
		end, function()
			cleanup(tk)
		end)
		for i = 1, n do
			task.delay((i - 1) * 0.05, function()
				sfx(SFX.Swing, center, 0.45, 1.2 + rand() * 0.4)
				if i % 3 == 0 then
					shake(center, 0.25)
				end
			end)
		end
		if isMe(ch) then
			-- o tempo para: o corpo fica suspenso enquanto os cortes acontecem
			enforce(ch, V3(0, 0, 0), n * 0.05 + 0.2)
			local pg = E.lp:FindFirstChildOfClass("PlayerGui")
			if pg then
				local sg = Instance.new("ScreenGui")
				sg.IgnoreGuiInset = true
				sg.DisplayOrder = 60
				sg.Parent = pg
				local lines = {}
				for i = 1, n do
					local f = Instance.new("Frame")
					f.AnchorPoint = Vector2.new(0.5, 0.5)
					f.Position = UDim2.fromScale(0.3 + rand() * 0.4, 0.3 + rand() * 0.4)
					f.Size = UDim2.new(0, 0, 0, 5)
					f.Rotation = rand(-80, 80)
					f.BorderSizePixel = 0
					f.BackgroundColor3 = Color3.new(1, 1, 1)
					local st = Instance.new("UIStroke")
					st.Color = if i % 2 == 0 then VIOLET else CRIMSON
					st.Thickness = 3
					st.Parent = f
					f.Parent = sg
					table.insert(lines, { f = f, t0 = (i - 1) * 0.05 })
				end
				local flash = Instance.new("Frame")
				flash.Size = UDim2.fromScale(1, 1)
				flash.BackgroundColor3 = Color3.new(1, 1, 1)
				flash.BackgroundTransparency = 1
				flash.BorderSizePixel = 0
				flash.Parent = sg
				local tEnd = n * 0.05 + 0.1
				every(nil, tEnd + 0.45, function(_, _, t)
					for _, l in ipairs(lines) do
						local g = clamp((t - l.t0) / 0.05, 0, 1)
						local sh = clamp((t - tEnd) / 0.35, 0, 1)
						l.f.Size = UDim2.new(1.6 * g, 0, 0, 5 * (1 + 3 * sh))
						l.f.BackgroundTransparency = sh
						l.f.UIStroke.Transparency = sh
						l.f.Position = l.f.Position + UDim2.fromScale((rand() - 0.5) * 0.004 * sh, (rand() - 0.5) * 0.004 * sh)
					end
					flash.BackgroundTransparency = if t > tEnd and t < tEnd + 0.07 then 0.1 else 1
				end, function()
					sg:Destroy()
				end)
				task.delay(tEnd, function()
					invertFrame(1)
				end)
			end
		end
	end

	FX["AerialExecutionCombo:finale"] = function(d, token)
		local tk = token .. "f"
		darkBlast(tk, d.pos, d.r or 11, { air = d.pos.Y - E.groundY(d.pos) > 6 })
		task.delay(4, function()
			cleanup(tk)
			cleanup(token)
		end)
	end

	-- COMPRESSAO GRAVITACIONAL
	FX["GravityCompression:tell"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		c.maxLife = 8
		local vis = typeof(d.enemy) == "Instance" and d.enemy:FindFirstChild("SkinVisual")
		local hand = vis and vis:FindFirstChild("LeftHand", true)
		local r = typeof(d.victim) == "Instance" and d.victim:FindFirstChild("HumanoidRootPart")
		local Rr = d.r or 9
		-- mao: esfera roxa que distorce (vidro) e aneis orbitando a palma
		local orb = own(token, (ellipsoid({ Size = V3(1.6, 1.6, 1.6), Color = VIOLET, Material = Enum.Material.Neon })))
		local lens = own(token, (ellipsoid({ Size = V3(4, 4, 4), Color = Color3.fromRGB(200, 170, 255), Material = Enum.Material.Glass, Transparency = 0.6 })))
		local hr = {}
		for i = 1, 2 do
			table.insert(hr, own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.08, 3.4, 3.4), Color = PALE, Material = Enum.Material.Neon, Transparency = 0.3 })))
		end
		-- aviso no alvo: aneis descendo sobre ele
		local rings = {}
		for i = 1, 3 do
			table.insert(rings, own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.15, Rr * 2, Rr * 2), Color = VIOLET, Material = Enum.Material.Neon, Transparency = 1 })))
		end
		c.data.orb, c.data.lens, c.data.hr = orb, lens, hr
		every(token, d.dur or 0.7, function(a, _, t)
			local hp = if hand and hand.Parent then hand.TransformedWorldCFrame.Position else (rootOf(d.enemy) and rootOf(d.enemy).Position or V3())
			orb.CFrame, lens.CFrame = CF(hp), CF(hp)
			for i, h in ipairs(hr) do
				h.CFrame = CF(hp) * CFrame.Angles(t * 6 * i, t * 4, math.pi / 2 * i)
			end
			if r and r.Parent then
				for i, ring in ipairs(rings) do
					local k = ((t * 1.6 + i / 3) % 1)
					local y = r.Position.Y + 18 * (1 - k)
					ring.CFrame = CF(r.Position.X, y, r.Position.Z) * CFrame.Angles(0, 0, math.pi / 2)
					ring.Transparency = 0.3 + 0.7 * k
				end
			end
		end)
		sfx(SFX.Swing, (r and r.Position) or V3(), 0.6, 0.5)
	end

	FX["GravityCompression:crush"] = function(d, token)
		local c = castOf(token)
		local ch = d.victim
		local r = typeof(ch) == "Instance" and ch:FindFirstChild("HumanoidRootPart")
		if not r then
			return
		end
		local Rr = d.r or 9
		local dur = d.dur or 1.8
		-- coluna de pressao: aneis batendo de cima para baixo sem parar, campo de vidro achatando, poeira rente ao chao
		local rings = {}
		for i = 1, 5 do
			table.insert(rings, own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.25, Rr * 2, Rr * 2), Color = if i % 2 == 0 then PALE else VIOLET,
				Material = Enum.Material.Neon, Transparency = 1 })))
		end
		local field = own(token, (ellipsoid({ Size = V3(Rr * 1.6, 14, Rr * 1.6), Color = Color3.fromRGB(190, 150, 255), Material = Enum.Material.Glass, Transparency = 0.55 })))
		local core = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(26, Rr * 0.9, Rr * 0.9), Color = VIOLET, Material = Enum.Material.Neon, Transparency = 0.85 }))
		local gy = E.groundY(r.Position)
		local dustHost = own(token, part({ Transparency = 1, Size = V3(Rr, 1, Rr), CFrame = CF(r.Position.X, gy + 0.5, r.Position.Z) }))
		local dust = emitter(dustHost, {
			Texture = TEX.Smoke, Color = cs(Color3.fromRGB(80, 60, 90), Color3.fromRGB(30, 22, 36)), LightEmission = 0, Size = ns(3, 7), Transparency = ns(0.3, 1),
			Lifetime = NumberRange.new(0.6, 1), Speed = NumberRange.new(26, 40), Rate = 40, Drag = 3, Rotation = NumberRange.new(0, 360),
			Shape = Enum.ParticleEmitterShape.Cylinder, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward,
			EmissionDirection = Enum.NormalId.Top,
		})
		local crack = crackGlow(token, V3(r.Position.X, gy, r.Position.Z), Rr * 3, dur + 0.6, VIOLET)
		local lt = light(core, VIOLET, 30, 5)
		local me = isMe(ch)
		local hum = ch:FindFirstChildOfClass("Humanoid")
		local ws0 = hum and hum.WalkSpeed
		local cam = Workspace.CurrentCamera
		local fov0 = cam and cam.FieldOfView
		local vg
		if me then
			if hum then
				hum.WalkSpeed = ws0 * 0.2
			end
			local pg = E.lp:FindFirstChildOfClass("PlayerGui")
			vg = Instance.new("ScreenGui")
			vg.IgnoreGuiInset = true
			vg.DisplayOrder = 40
			for _, sd in ipairs({ { 0, 0, 1, 0.18, 90 }, { 0, 0.82, 1, 0.18, -90 }, { 0, 0, 0.16, 1, 0 }, { 0.84, 0, 0.16, 1, 180 } }) do
				local f = Instance.new("Frame")
				f.Position = UDim2.fromScale(sd[1], sd[2])
				f.Size = UDim2.fromScale(sd[3], sd[4])
				f.BackgroundColor3 = Color3.fromRGB(70, 0, 120)
				f.BorderSizePixel = 0
				local gr = Instance.new("UIGradient")
				gr.Rotation = sd[5]
				gr.Transparency = NumberSequence.new(0.15, 1)
				gr.Parent = f
				f.Parent = vg
			end
			vg.Parent = pg
		end
		local lastShake = 0
		every(token, dur, function(a, _, t)
			if not r.Parent then
				return
			end
			local p = r.Position
			local g = E.groundY(p)
			for i, ring in ipairs(rings) do
				local k = ((t * 3.2 + i / #rings) % 1)
				local kk = k * k
				ring.CFrame = CF(p.X, g + 0.3 + 22 * (1 - kk), p.Z) * CFrame.Angles(0, 0, math.pi / 2)
				ring.Size = V3(0.25, Rr * 2 * (1.2 - 0.4 * kk), Rr * 2 * (1.2 - 0.4 * kk))
				ring.Transparency = 0.2 + 0.8 * (1 - math.sin(k * math.pi))
			end
			-- o campo achata (compressao visivel em volta do corpo)
			local sq = 1 - 0.55 * smooth(clamp(a * 2, 0, 1))
			field.Size = V3(Rr * 1.6 * (1 + 0.3 * (1 - sq)), 14 * sq, Rr * 1.6 * (1 + 0.3 * (1 - sq)))
			field.CFrame = CF(p.X, g + 7 * sq, p.Z)
			core.CFrame = CF(p.X, g + 13, p.Z) * CFrame.Angles(0, 0, math.pi / 2)
			dustHost.CFrame = CF(p.X, g + 0.5, p.Z)
			if me then
				r.AssemblyLinearVelocity = V3(r.AssemblyLinearVelocity.X * 0.3, -120, r.AssemblyLinearVelocity.Z * 0.3)
				if cam then
					cam.FieldOfView = fov0 - 12 * smooth(clamp(a * 3, 0, 1))
				end
			end
			if t - lastShake > 0.3 then
				lastShake = t
				shake(p, 0.35)
				sfx(SFX.Hit, p, 0.35, 0.5)
			end
		end, function()
			dust.Enabled = false
			if me then
				if hum and ws0 then
					hum.WalkSpeed = ws0
				end
				if cam and fov0 then
					cam.FieldOfView = fov0
				end
				if vg then
					vg:Destroy()
				end
			end
		end)
	end

	FX["GravityCompression:release"] = function(d, token)
		local c = castOf(token)
		for _, o in ipairs({ c.data.orb, c.data.lens }) do
			if o then
				o:Destroy()
			end
		end
		for _, h in ipairs(c.data.hr or {}) do
			h:Destroy()
		end
		darkBlast(token .. "r", d.pos, (d.r or 9) * 1.2, {})
		task.delay(5, function()
			cleanup(token .. "r")
			cleanup(token)
		end)
	end

	-- espada em fogo negro abissal enquanto AbyssBlade existir
	local abyssOn = {}
	local acc2 = 0
	RunService.Heartbeat:Connect(function(dt)
		acc2 += dt
		if acc2 < 0.15 then
			return
		end
		acc2 = 0
		local folder = Workspace:FindFirstChild("DreamcoreRPGEnemies")
		if not folder then
			return
		end
		for _, m in ipairs(folder:GetChildren()) do
			local on = m:GetAttribute("AbyssBlade") == true
			if on and not abyssOn[m] then
				local em = {}
				for _, w in ipairs(weaponsOf(m)) do
					table.insert(em, darkFlame(w.p, 2.4, 70, { Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume }))
				end
				abyssOn[m] = em
			elseif not on and abyssOn[m] then
				for _, e in ipairs(abyssOn[m]) do
					e.Enabled = false
					task.delay(0.6, function()
						e:Destroy()
					end)
				end
				abyssOn[m] = nil
			end
		end
	end)
end
