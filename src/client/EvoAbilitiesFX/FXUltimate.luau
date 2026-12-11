--!nolint
-- ULTIMATE do Tung Tung (Forma Suprema): O Buraco Branco (~41 s). Modulo separado (limite de 200k por script).
-- Palco espacial temporario acima da arena, so no cliente (o mapa nao muda): Terra de verdade abaixo (esfera com
-- textura autoral; a arena fica "dentro" dela, entao quem esta na arena nao a ve), Lua realista de malha propria que
-- perde metade no impacto, Sol, planetas do sistema solar com texturas autorais, orbitas, ceu estrelado, silencio do
-- vacuo, e um buraco branco colossal no estilo de disco de acrecao com lente gravitacional. Camera dirigida (longa,
-- com planos de escala) para quem lancou. Tudo e restaurado no fim/cancelamento.
return function(E)
	local FX = E.FX
	local V3, CF, rad, sin, cos, clamp, rand = E.V3, E.CF, E.rad, E.sin, E.cos, E.clamp, E.rand
	local own, castOf, cleanup = E.own, E.castOf, E.cleanup
	local part, every, emitter, ns, light = E.part, E.every, E.emitter, E.ns, E.light
	local rootOf, isMe, near, shake, sfx = E.rootOf, E.isMe, E.near, E.shake, E.sfx
	local SWING, LUNGE, BOOM, HIT, WHOOSH = E.SWING, E.LUNGE, E.BOOM, E.HIT, E.WHOOSH
	local VFXKit, TEX, RunService, TweenService, Workspace = E.VFXKit, E.TEX, E.RunService, E.TweenService, E.Workspace
	local rig = E.rig
	local Lighting = game:GetService("Lighting")
	local SoundService = game:GetService("SoundService")
	local AssetService = game:GetService("AssetService")
	local lp = game:GetService("Players").LocalPlayer

	local W = Color3.new(1, 1, 1)
	local GOLD = Color3.fromRGB(255, 214, 120)
	local CYAN = Color3.fromRGB(170, 215, 255)
	local BLOOD = Color3.fromRGB(200, 20, 36)
	local VOID = Color3.fromRGB(14, 6, 10)
	local SKY = {
		Bk = "rbxassetid://136944772663464", Dn = "rbxassetid://85724034068782", Ft = "rbxassetid://125172917869064",
		Lf = "rbxassetid://87018016796905", Rt = "rbxassetid://75687812375882", Up = "rbxassetid://127203025425710",
	}
	local TXP = {
		Moon = "rbxassetid://122693816018764", Earth = "rbxassetid://76091163264758", Jupiter = "rbxassetid://112410691860293",
		Saturn = "rbxassetid://86555073235998", Mars = "rbxassetid://86148982004378", Venus = "rbxassetid://125640387498275",
		Neptune = "rbxassetid://71261186131881", Rings = "rbxassetid://79637575046031", Disk = "rbxassetid://99875225520387",
	}

	local function lowQ()
		local ok, q = pcall(function()
			return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
		end)
		return ok and q > 0 and q <= 3
	end
	local function ease3(a)
		a = clamp(a, 0, 1)
		return 1 - (1 - a) ^ 3
	end
	local function smooth(a)
		a = clamp(a, 0, 1)
		return a * a * (3 - 2 * a)
	end
	local function hash1(x)
		local s = sin(x * 127.1) * 43758.5453
		return s - math.floor(s)
	end
	local function modelPos(m)
		local r = typeof(m) == "Instance" and m:FindFirstChild("HumanoidRootPart")
		return if r then r.Position else nil
	end
	local function bb(name, pos, size, tex, col, bright)
		local p, g, img = VFXKit.billboard(name, pos, size, tex, col, bright)
		g.MaxDistance = 1e6
		return p, g, img
	end

	-------------------------------------------------------------------------
	-- esfera de malha com UV (planetas e Lua). raio em studs; textura equiretangular. Retorna nil se indisponivel.
	-------------------------------------------------------------------------
	local function uvSphere(R, tex, lat, lon, withColors)
		local ok, res = pcall(function()
			local em = AssetService:CreateEditableMesh({ FixedSize = true })
			local idx = {}
			local verts = {}
			for i = 0, lat do
				idx[i] = {}
				local phi = i / lat * math.pi
				for j = 0, lon do
					local th = j / lon * math.pi * 2
					local n = V3(math.sin(phi) * cos(th), math.cos(phi), math.sin(phi) * sin(th))
					local V = { v = em:AddVertex(n * R), uv = em:AddUV(Vector2.new(j / lon, i / lat)), nn = em:AddNormal(n), n = n, s = 1 }
					if withColors then
						V.cid = em:AddColor(W, 1)
					end
					idx[i][j] = V
					verts[#verts + 1] = V
				end
			end
			for i = 0, lat - 1 do
				for j = 0, lon - 1 do
					local a, b, c, d = idx[i][j], idx[i + 1][j], idx[i + 1][j + 1], idx[i][j + 1]
					local f1 = em:AddTriangle(a.v, d.v, c.v)
					em:SetFaceUVs(f1, { a.uv, d.uv, c.uv })
					em:SetFaceNormals(f1, { a.nn, d.nn, c.nn })
					local f2 = em:AddTriangle(a.v, c.v, b.v)
					em:SetFaceUVs(f2, { a.uv, c.uv, b.uv })
					em:SetFaceNormals(f2, { a.nn, c.nn, b.nn })
					if withColors then
						em:SetFaceColors(f1, { a.cid, d.cid, c.cid })
						em:SetFaceColors(f2, { a.cid, c.cid, b.cid })
					end
				end
			end
			local mp = AssetService:CreateMeshPartAsync(Content.fromObject(em))
			mp.Anchored = true
			mp.CanCollide = false
			mp.CanQuery = false
			mp.CanTouch = false
			mp.CastShadow = false
			mp.Material = Enum.Material.SmoothPlastic
			mp.Color = W
			mp.TextureContent = Content.fromUri(tex)
			return { em = em, part = mp, verts = verts }
		end)
		if ok then
			return res
		end
		warn("[FXUltimate] esfera de malha indisponivel:", res)
		return nil
	end
	local function ballFallback(R, col)
		local b = Instance.new("Part")
		b.Shape = Enum.PartType.Ball
		b.Size = V3(R * 2, R * 2, R * 2)
		b.Anchored = true
		b.CanCollide = false
		b.CanQuery = false
		b.CastShadow = false
		b.Material = Enum.Material.SmoothPlastic
		b.Color = col
		return b
	end

	-------------------------------------------------------------------------
	-- camera dirigida, ceu do espaco, silencio do vacuo, tela de transicao
	-------------------------------------------------------------------------
	local function camStart(c)
		local cam = Workspace.CurrentCamera
		if not cam or c.data.camSaved then
			return
		end
		c.data.camSaved = { type = cam.CameraType, subject = cam.CameraSubject, fov = cam.FieldOfView }
		c.data.fov = 70
		c.data.shakeAmp = 0
		local cur = cam.CFrame
		RunService:BindToRenderStep("UltimateCam", Enum.RenderPriority.Camera.Value + 2, function(dt)
			local fn = c.data.camFn
			if not fn then
				return
			end
			local ok, target = pcall(fn, dt)
			if ok and typeof(target) == "CFrame" then
				local k = clamp(dt * (c.data.camLerp or 6), 0, 1)
				if c.data.camCut then
					c.data.camCut = false
					k = 1
				end
				cur = cur:Lerp(target, k)
				local amp = c.data.shakeAmp or 0
				local sh = if amp > 0.01 then CFrame.Angles((rand() - 0.5) * amp * 0.02, (rand() - 0.5) * amp * 0.02, 0) else CFrame.identity
				c.data.shakeAmp = amp * math.exp(-dt * 4)
				cam.CameraType = Enum.CameraType.Scriptable
				cam.CFrame = cur * sh
				cam.FieldOfView = cam.FieldOfView + ((c.data.fov or 70) - cam.FieldOfView) * clamp(dt * 4, 0, 1)
			end
		end)
	end
	local function camShot(c, fn, lerp, cut)
		c.data.camFn = fn
		c.data.camLerp = lerp or 6
		if cut then
			c.data.camCut = true
		end
	end
	local function camKick(c, amp)
		c.data.shakeAmp = math.max(c.data.shakeAmp or 0, amp)
	end
	-- sequencia de planos por tempo: { {t0, fn, lerp, cut, fov}, ... }
	local function camScript(c, shots)
		local t0 = os.clock()
		local idx = 0
		camShot(c, function(dt)
			local t = os.clock() - t0
			while idx < #shots and t >= shots[idx + 1][1] do
				idx += 1
				local S = shots[idx]
				c.data.camLerp = S[3] or 5
				if S[4] then
					c.data.camCut = true
				end
				if S[5] then
					c.data.fov = S[5]
				end
			end
			local S = shots[math.max(1, idx)]
			return S[2](t - S[1])
		end, shots[1][3] or 5, shots[1][4])
	end
	local function camEnd(c)
		pcall(function()
			RunService:UnbindFromRenderStep("UltimateCam")
		end)
		local cam = Workspace.CurrentCamera
		local sv = c.data.camSaved
		c.data.camSaved = nil
		c.data.camFn = nil
		if cam and sv then
			local rp = rootOf(lp.Character)
			if rp then
				local look = rp.CFrame.LookVector
				cam.CFrame = CFrame.lookAt(rp.Position - look * 16 + V3(0, 6, 0), rp.Position + V3(0, 1.5, 0))
			end
			cam.CameraType = if sv.type == Enum.CameraType.Scriptable then Enum.CameraType.Custom else sv.type
			local hum = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
			cam.CameraSubject = hum or sv.subject
			cam.FieldOfView = sv.fov
		end
	end

	-- silencio do vacuo: abaixa todos os sons do mundo (musica, ambiente) enquanto estiver no espaco
	local function vacuumOn(c)
		if c.data.duck then
			return
		end
		local list = {}
		local vfx = VFXKit.folder()
		for _, root in ipairs({ SoundService, Workspace, lp:FindFirstChildOfClass("PlayerGui") }) do
			if root then
				for _, s in ipairs(root:GetDescendants()) do
					if s:IsA("Sound") and not s:IsDescendantOf(vfx) and s.Volume > 0 then
						list[#list + 1] = { s = s, v = s.Volume }
						s.Volume = s.Volume * 0.06
					end
				end
			end
		end
		c.data.duck = list
	end
	local function vacuumOff(c)
		local list = c.data.duck
		c.data.duck = nil
		for _, D in ipairs(list or {}) do
			if D.s.Parent then
				D.s.Volume = D.v
			end
		end
	end

	local function spaceOn(c)
		if c.data.space then
			return
		end
		local st = { props = {} }
		c.data.space = st
		local old = Lighting:FindFirstChildOfClass("Sky")
		st.oldSky = old
		if old then
			old.Parent = nil
		end
		local sky = Instance.new("Sky")
		sky.Name = "UltimateSpaceSky"
		sky.SkyboxBk, sky.SkyboxDn, sky.SkyboxFt = SKY.Bk, SKY.Dn, SKY.Ft
		sky.SkyboxLf, sky.SkyboxRt, sky.SkyboxUp = SKY.Lf, SKY.Rt, SKY.Up
		sky.StarCount = 0
		sky.CelestialBodiesShown = false
		sky.Parent = Lighting
		st.sky = sky
		for _, k in ipairs({ "Ambient", "OutdoorAmbient", "Brightness", "FogEnd", "FogStart", "ExposureCompensation", "EnvironmentDiffuseScale",
			"EnvironmentSpecularScale", "ClockTime", "ColorShift_Top", "ColorShift_Bottom", "GeographicLatitude" }) do
			st.props[k] = Lighting[k]
		end
		local atm = Lighting:FindFirstChildOfClass("Atmosphere")
		if atm then
			st.atm = atm
			st.atmP = { Density = atm.Density, Haze = atm.Haze, Glare = atm.Glare, Offset = atm.Offset }
		end
		local clouds = Workspace.Terrain:FindFirstChildOfClass("Clouds")
		if clouds then
			st.clouds = clouds
			st.cloudsOn = clouds.Enabled
		end
		-- pos-processamento do mapa (tinta da regiao, profundidade de campo, raios de sol) fica desligado no espaco
		st.fx = {}
		for _, e in ipairs(Lighting:GetChildren()) do
			if (e:IsA("ColorCorrectionEffect") or e:IsA("DepthOfFieldEffect") or e:IsA("SunRaysEffect") or e:IsA("BlurEffect")) and e.Enabled then
				st.fx[#st.fx + 1] = e
			end
		end
		-- direcao do Sol escolhida para iluminar a Lua e os planetas vistos do palco (Sol atras e ao lado da camera)
		st.clock, st.lat = c.data.sunClock or 9.3, c.data.sunLat or 23
		st.apply = function()
			-- luz do Sol real (branca, dura) e sombra profunda: espaco sem atmosfera
			Lighting.Ambient = Color3.fromRGB(8, 8, 14)
			Lighting.OutdoorAmbient = Color3.fromRGB(22, 22, 32)
			Lighting.FogEnd = 1e6
			Lighting.FogStart = 1e6
			Lighting.ExposureCompensation = 0.15
			Lighting.ClockTime = st.clock
			Lighting.GeographicLatitude = st.lat
			for _, e in ipairs(st.fx) do
				e.Enabled = false
			end
			Lighting.ColorShift_Top = Color3.fromRGB(255, 252, 245)
			Lighting.ColorShift_Bottom = Color3.new(0, 0, 0)
			Lighting.Brightness = 3
			Lighting.EnvironmentDiffuseScale = 0.15
			Lighting.EnvironmentSpecularScale = 0.3
			if st.atm then
				st.atm.Density = 0
				st.atm.Haze = 0
				st.atm.Glare = 0
			end
			if st.clouds then
				st.clouds.Enabled = false
			end
			for _, s in ipairs(Lighting:GetChildren()) do
				if s:IsA("Sky") and s ~= sky then
					s.Parent = nil
				end
			end
		end
		st.apply()
		RunService:BindToRenderStep("UltimateSpace", Enum.RenderPriority.Last.Value, function()
			st.apply()
		end)
		vacuumOn(c)
		if c.data.solar then
			c.data.solar.setVisible(true)
		end
	end
	local function spaceOff(c)
		local st = c.data.space
		if not st then
			return
		end
		c.data.space = nil
		pcall(function()
			RunService:UnbindFromRenderStep("UltimateSpace")
		end)
		if st.sky then
			st.sky:Destroy()
		end
		if st.oldSky then
			st.oldSky.Parent = Lighting
		end
		for k, v in pairs(st.props) do
			pcall(function()
				Lighting[k] = v
			end)
		end
		if st.atm and st.atmP then
			for k, v in pairs(st.atmP) do
				st.atm[k] = v
			end
		end
		if st.clouds then
			st.clouds.Enabled = st.cloudsOn
		end
		for _, e in ipairs(st.fx or {}) do
			if e.Parent then
				e.Enabled = true
			end
		end
		vacuumOff(c)
		if c.data.solar then
			c.data.solar.setVisible(false)
		end
	end

	local function overlay(c)
		if c.data.overlay then
			return c.data.overlay
		end
		local pg = lp:FindFirstChildOfClass("PlayerGui")
		if not pg then
			return nil
		end
		local g = Instance.new("ScreenGui")
		g.Name = "UltimateOverlay"
		g.IgnoreGuiInset = true
		g.ResetOnSpawn = false
		g.DisplayOrder = 60
		g.Parent = pg
		own(c.token, g)
		local f = Instance.new("Frame")
		f.Size = UDim2.fromScale(1, 1)
		f.BackgroundColor3 = W
		f.BackgroundTransparency = 1
		f.BorderSizePixel = 0
		f.Parent = g
		local v = Instance.new("ImageLabel")
		v.AnchorPoint = Vector2.new(0.5, 0.5)
		v.Position = UDim2.fromScale(0.5, 0.5)
		v.Size = UDim2.fromScale(0, 0)
		v.SizeConstraint = Enum.SizeConstraint.RelativeYY
		v.BackgroundTransparency = 1
		v.Image = TXP.Disk
		v.ImageColor3 = Color3.fromRGB(235, 245, 255)
		v.ImageTransparency = 1
		v.Parent = g
		local bars = {}
		for i = 0, 1 do
			local b = Instance.new("Frame")
			b.BackgroundColor3 = Color3.new(0, 0, 0)
			b.BorderSizePixel = 0
			b.Size = UDim2.fromScale(1, 0)
			b.AnchorPoint = Vector2.new(0, i)
			b.Position = UDim2.fromScale(0, i)
			b.Parent = g
			bars[#bars + 1] = b
		end
		c.data.overlay = { gui = g, frame = f, vortex = v, bars = bars }
		return c.data.overlay
	end
	local function flashTo(c, color, peak, inT, holdT, outT)
		local O = overlay(c)
		if not O then
			return
		end
		O.frame.BackgroundColor3 = color
		every(c.token, inT + holdT + outT, function(_, _, t)
			local a
			if t < inT then
				a = t / inT
			elseif t < inT + holdT then
				a = 1
			else
				a = 1 - (t - inT - holdT) / outT
			end
			O.frame.BackgroundTransparency = 1 - peak * clamp(a, 0, 1)
		end)
	end

	-------------------------------------------------------------------------
	-- sistema solar (so quem lancou): Terra, Sol, planetas, aneis, orbitas
	-------------------------------------------------------------------------
	local function buildSolar(c)
		if c.data.solar then
			return
		end
		local S, away = c.data.S, c.data.away
		local side = away:Cross(V3(0, 1, 0)).Unit
		local low = lowQ()
		local model = Instance.new("Model")
		model.Name = "UltimateSolar"
		model.Parent = VFXKit.folder()
		own(c.token, model)
		local SO = { model = model, spin = {}, orbits = {}, glows = {} }
		c.data.solar = SO
		-- direcao do Sol: atras e ao lado de quem olha a Lua a partir do palco; procura o ClockTime/latitude da Roblox que
		-- produz essa direcao para a luz real coincidir com o Sol visivel
		local want = (-away * 0.7 + side * 0.6 + V3(0, 0.38, 0)).Unit
		local prevC, prevL = Lighting.ClockTime, Lighting.GeographicLatitude
		local best, bc, bl = -2, 9.3, 23
		for ct = 6, 18, 0.5 do
			for la = -80, 80, 10 do
				Lighting.ClockTime = ct
				Lighting.GeographicLatitude = la
				local sd = Lighting:GetSunDirection()
				local sc = sd:Dot(want)
				if sd.Y > 0.15 and sc > best then
					best, bc, bl = sc, ct, la
				end
			end
		end
		Lighting.ClockTime = bc
		Lighting.GeographicLatitude = bl
		local sunDir = Lighting:GetSunDirection()
		Lighting.ClockTime = prevC
		Lighting.GeographicLatitude = prevL
		c.data.sunClock, c.data.sunLat = bc, bl
		if c.data.space then
			c.data.space.clock, c.data.space.lat = bc, bl
		end
		local sunPos = S + sunDir * 5200
		SO.sunPos = sunPos
		local sun = ballFallback(650, Color3.fromRGB(255, 236, 200))
		sun.Material = Enum.Material.Neon
		sun.CFrame = CF(sunPos)
		sun.Parent = model
		for _, G in ipairs({ { s = 2600, c = Color3.fromRGB(255, 240, 210), b = 3 }, { s = 6200, c = Color3.fromRGB(255, 200, 130), b = 1.3 },
			{ s = 900, c = W, b = 6, tex = TEX.Flare } }) do
			local gp, _, gi = bb("UltSunGlow", sunPos, G.s, G.tex or TEX.Glow, G.c, G.b)
			gp.Parent = model
			SO.glows[#SO.glows + 1] = gi
		end
		local corona = emitter(sun, {
			Texture = TEX.AuraFlame or TEX.Glow, Color = ColorSequence.new(Color3.fromRGB(255, 230, 160), Color3.fromRGB(255, 120, 40)),
			Size = ns(260, 420, 0), Transparency = ns(0.3, 0.6, 1), Lifetime = NumberRange.new(1.5, 2.5), Speed = NumberRange.new(20, 60),
			Rate = if low then 6 else 14, LightEmission = 1, Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
			Rotation = NumberRange.new(0, 360),
		})
		if TEX.AuraFlame then
			corona.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
			corona.FlipbookMode = Enum.ParticleFlipbookMode.Loop
			corona.FlipbookFramerate = NumberRange.new(12, 18)
		end
		local function planet(name, tex, R, pos, col, tilt, rings)
			local mesh = uvSphere(R, tex, if low then 18 else 28, if low then 30 else 48, false)
			local p = if mesh then mesh.part else ballFallback(R, col)
			p.Name = name
			p.CFrame = CF(pos) * (tilt or CFrame.identity)
			p.Parent = model
			SO.spin[#SO.spin + 1] = { p = p, base = p.CFrame, sp = 0.02 + rand() * 0.03 }
			if rings then
				local rp, labels = VFXKit.plane(name .. "Rings", CF(pos) * (tilt or CFrame.identity), Vector2.new(math.min(2048, R * 4.2), math.min(2048, R * 4.2)), TXP.Rings, W, 1)
				for _, l in ipairs(labels) do
					l.Parent.LightInfluence = 1
					l.Parent.Brightness = 1.4
				end
				rp.Parent = model
			end
			return p
		end
		-- Terra: esfera colossal abaixo do palco (a arena fica dentro dela)
		local EARTH_R = 1000
		local earthC = S - V3(0, EARTH_R + 380, 0)
		local earth = planet("Earth", TXP.Earth, EARTH_R, earthC, Color3.fromRGB(40, 80, 160), CFrame.Angles(0, 0.7, rad(12)))
		SO.earth = earth
		SO.earthC = earthC
		local atm = ballFallback(1023, Color3.fromRGB(110, 170, 255))
		atm.Material = Enum.Material.ForceField
		atm.CFrame = CF(earthC)
		atm.Transparency = 0.2
		atm.Parent = model
		SO.atm = atm
		local ring1 = (side + away * 0.3).Unit
		local ring2 = (-side + away * 0.5).Unit
		SO.jupiter = planet("Jupiter", TXP.Jupiter, 980, S + (ring1 + V3(0, 0.25, 0)).Unit * 4300, Color3.fromRGB(200, 170, 130), CFrame.Angles(0, 0, rad(3)))
		SO.saturn = planet("Saturn", TXP.Saturn, 480, S + (ring2 + V3(0, 0.35, 0)).Unit * 3300, Color3.fromRGB(220, 200, 150), CFrame.Angles(rad(22), 0, rad(-14)), true)
		SO.mars = planet("Mars", TXP.Mars, 140, S + (away - side * 0.6 + V3(0, 0.5, 0)).Unit * 1700, Color3.fromRGB(180, 90, 50))
		SO.venus = planet("Venus", TXP.Venus, 330, S + (sunDir * 0.7 + side * 0.4).Unit * 2700, Color3.fromRGB(230, 200, 130))
		SO.neptune = planet("Neptune", TXP.Neptune, 520, S + (-away + V3(0, 0.6, 0) + side * 0.2).Unit * 4800, Color3.fromRGB(60, 100, 200))
		-- orbitas (linhas finas em volta do Sol), visiveis so no plano do sistema solar
		local orbitAxis = (V3(0, 1, 0) + side * 0.12).Unit
		local ox = orbitAxis:Cross(away).Unit
		local oz = ox:Cross(orbitAxis).Unit
		for _, P in ipairs({ SO.mars, SO.venus, SO.jupiter, SO.saturn, SO.neptune, earth }) do
			local rr = (P.Position - sunPos)
			local r = math.sqrt(rr:Dot(ox) ^ 2 + rr:Dot(oz) ^ 2)
			local n = if low then 40 else 72
			local segs = {}
			for k = 0, n - 1 do
				local a0 = k / n * math.pi * 2
				local a1 = (k + 1) / n * math.pi * 2
				local q0 = sunPos + (ox * cos(a0) + oz * sin(a0)) * r
				local q1 = sunPos + (ox * cos(a1) + oz * sin(a1)) * r
				local seg = Instance.new("Part")
				seg.Anchored = true
				seg.CanCollide = false
				seg.CanQuery = false
				seg.CastShadow = false
				seg.Material = Enum.Material.Neon
				seg.Color = Color3.fromRGB(170, 200, 255)
				seg.Transparency = 1
				seg.Size = V3(6, 6, math.min(2048, (q1 - q0).Magnitude))
				seg.CFrame = CFrame.lookAt((q0 + q1) / 2, q1)
				seg.Parent = model
				segs[#segs + 1] = seg
			end
			SO.orbits[#SO.orbits + 1] = segs
		end
		function SO.setOrbits(a)
			for _, segs in ipairs(SO.orbits) do
				for _, s in ipairs(segs) do
					s.Transparency = 1 - 0.55 * a
				end
			end
		end
		function SO.setVisible(on)
			model.Parent = if on then VFXKit.folder() else nil
		end
		every(c.token, 60, function(_, _, t)
			for _, P in ipairs(SO.spin) do
				P.p.CFrame = P.base * CFrame.Angles(0, t * P.sp, 0)
			end
		end)
		SO.setVisible(c.data.space ~= nil)
	end

	-------------------------------------------------------------------------
	-- Lua realista (malha UV com textura autoral). Metade dela afunda no impacto (deformacao em tempo real),
	-- com interior incandescente (cor por vertice), rochas flutuando e nuvem de poeira
	-------------------------------------------------------------------------
	local function buildMoon(c)
		local M, R = c.data.M, c.data.R
		local away = c.data.away
		local model = Instance.new("Model")
		model.Name = "UltimateMoon"
		model.Parent = VFXKit.folder()
		own(c.token, model)
		local moon = { model = model, M = M, R = R, debris = {} }
		moon.cf = CFrame.lookAt(M, M + away)
		local hl = Instance.new("Highlight")
		hl.FillColor = VOID
		hl.FillTransparency = 1
		hl.OutlineColor = BLOOD
		hl.OutlineTransparency = 1
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Parent = model
		moon.hl = hl
		local core = ballFallback(R * 0.3, Color3.fromRGB(255, 160, 80))
		core.Material = Enum.Material.Neon
		core.CFrame = CF(M)
		core.Transparency = 1
		core.Parent = model
		moon.core = core
		local gP, _, gImg = bb("MoonHalo", M, R * 2.8, TEX.Glow, Color3.fromRGB(200, 215, 255), 0.6)
		gImg.ImageTransparency = 0.82
		gP.Parent = model
		moon.halo = gImg
		c.data.moon = moon
		task.spawn(function()
			local mesh = uvSphere(R, TXP.Moon, if lowQ() then 30 else 44, if lowQ() then 52 else 80, true)
			if not model.Parent then
				return
			end
			if mesh then
				mesh.part.Material = Enum.Material.Slate
				mesh.part.CFrame = moon.cf
				mesh.part.Parent = model
				moon.mesh = mesh
			else
				local b = ballFallback(R, Color3.fromRGB(190, 188, 196))
				b.Material = Enum.Material.Slate
				b.CFrame = moon.cf
				b.Parent = model
				moon.ball = b
			end
		end)
		return moon
	end
	local function rocks(c, n, M, R, col, mat)
		local list = {}
		for i = 1, n do
			local s = R * (0.025 + rand() * 0.07)
			local p = Instance.new("Part")
			p.Size = V3(s, s * (0.6 + rand() * 0.5), s * (0.7 + rand() * 0.5))
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CastShadow = false
			p.Material = mat or Enum.Material.Slate
			p.Color = col or Color3.fromRGB(160, 158, 166)
			p.CFrame = CF(M)
			p.Parent = c.data.moon.model
			list[i] = { p = p }
		end
		return list
	end

	-------------------------------------------------------------------------
	-- INICIO
	-------------------------------------------------------------------------
	FX["WhiteHoleMoon:start"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		c.token = token
		c.data.S, c.data.M, c.data.R = d.S, d.moon, tonumber(d.r) or 260
		c.data.away = if typeof(d.away) == "Vector3" then d.away else V3(0, 0, -1)
		c.data.side = c.data.away:Cross(V3(0, 1, 0)).Unit
		c.data.target = d.target
		c.data.home = d.home
		c.data.me = isMe(d)
		c.data.char = d.char
		if typeof(c.data.S) ~= "Vector3" or typeof(c.data.M) ~= "Vector3" then
			return
		end
		task.delay((tonumber(d.lock) or 42) + 2, function()
			cleanup(token)
		end)
		c.onEnd = function()
			spaceOff(c)
			vacuumOff(c)
			camEnd(c)
		end
		buildMoon(c)
		if c.data.me then
			buildSolar(c)
			camStart(c)
			local O = overlay(c)
			every(token, 0.6, function(a)
				for _, b in ipairs(O.bars) do
					b.Size = UDim2.fromScale(1, 0.09 * ease3(a))
				end
			end)
			local ch = d.char
			camShot(c, function()
				local rp = rootOf(ch)
				local tp = modelPos(c.data.target)
				if not rp or not tp then
					return nil
				end
				local mid = (rp.Position + tp) / 2
				local dir = ((tp - rp.Position) * V3(1, 0, 1))
				dir = if dir.Magnitude > 0.1 then dir.Unit else c.data.away
				local sd = dir:Cross(V3(0, 1, 0))
				return CFrame.lookAt(mid - sd * 24 - dir * 4 + V3(0, 6, 0), mid + V3(0, 3, 0))
			end, 5)
			c.data.fov = 62
		end
		local rp = rootOf(d.char)
		if rp then
			VFXKit.impact(rp.Position, W, 1.2)
			sfx(WHOOSH, rp.Position, 0.8, 0.6)
		end
	end

	FX["WhiteHoleMoon:appear"] = function(d, token)
		local c = castOf(token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		VFXKit.impact(pos, W, 1.4)
		VFXKit.shockRing(pos - V3(0, 2.5, 0), 10, GOLD, 0.35)
		sfx(SWING, pos, 0.9, 0.7)
		if c.data.me then
			local ch = d.char
			camShot(c, function()
				local rp = rootOf(ch)
				local tp = modelPos(c.data.target)
				if not rp or not tp then
					return nil
				end
				local dir = (tp - rp.Position).Unit
				local sd = dir:Cross(V3(0, 1, 0))
				return CFrame.lookAt(rp.Position - dir * 9 + sd * 4 + V3(0, 3, 0), tp + V3(0, 1, 0))
			end, 9, true)
			c.data.fov = 58
		end
	end

	-------------------------------------------------------------------------
	-- FASE 1: lancamento (6 s): chao, nuvens, saida da atmosfera, plano da Terra, aproximacao da Lua
	-------------------------------------------------------------------------
	FX["WhiteHoleMoon:launch"] = function(d, token)
		local c = castOf(token)
		local from, p1, to = d.from, d.p1, d.to
		local dur = tonumber(d.dur) or 6
		if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" then
			return
		end
		local low = lowQ()
		local me = c.data.me
		VFXKit.impact(from, W, 3)
		VFXKit.shockRing(from, 30, W, 0.5)
		VFXKit.shockRing(from + V3(0, 1, 0), 20, GOLD, 0.4, CFrame.Angles(rad(80), 0, 0))
		if near(from, 220) then
			VFXKit.screenFlash(W, if me then 0.6 else 0.3, 0.3)
		end
		shake(from, 2.6)
		sfx(BOOM, from, 1, 0.65)
		sfx(HIT, from, 1, 0.55)
		if me then
			VFXKit.hitStop(0.18)
		end
		local function at(a)
			local e = a ^ 1.35
			local q0 = from:Lerp(p1, e)
			local q1 = p1:Lerp(to, e)
			return q0:Lerp(q1, e)
		end
		local host = own(token, part({ Transparency = 1, Size = V3(1, 1, 1) }))
		local a0 = Instance.new("Attachment")
		a0.Position = V3(0, 3, 0)
		a0.Parent = host
		local a1 = Instance.new("Attachment")
		a1.Position = V3(0, -3, 0)
		a1.Parent = host
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Texture = TEX.Trail
		tr.LightEmission = 1
		tr.Brightness = 3
		tr.Lifetime = 1.2
		tr.FaceCamera = true
		tr.Color = ColorSequence.new(W, CYAN)
		tr.Transparency = ns(0.1, 1)
		tr.WidthScale = ns(1, 3)
		tr.Parent = host
		local plasma = emitter(host, {
			Texture = TEX.AuraFlame or TEX.Glow, Color = ColorSequence.new(Color3.fromRGB(255, 240, 200), Color3.fromRGB(255, 120, 40)),
			Size = ns(10, 5, 0), Transparency = ns(0.1, 1), Lifetime = NumberRange.new(0.25, 0.4), Speed = NumberRange.new(2, 6), Rate = 0,
			LightEmission = 1, Rotation = NumberRange.new(0, 360),
		})
		if TEX.AuraFlame then
			plasma.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
			plasma.FlipbookMode = Enum.ParticleFlipbookMode.Loop
			plasma.FlipbookFramerate = NumberRange.new(24, 30)
		end
		local L = light(host, Color3.fromRGB(255, 200, 140), 50, 0)
		local crossed, cloudDone = false, false
		every(token, dur, function(a)
			local p = at(a)
			host.CFrame = CF(p)
			local alt = p.Y - from.Y
			local heat = clamp((alt - 500) / 400, 0, 1) * (1 - clamp((alt - 1500) / 300, 0, 1))
			plasma.Rate = (if low then 30 else 80) * heat
			L.Brightness = 7 * heat
			if not cloudDone and alt > 380 then
				cloudDone = true
				VFXKit.shockRing(p, 80, W, 0.7)
				local chh = own(token, part({ Transparency = 1, Size = V3(160, 30, 160), CFrame = CF(p) }))
				local cl = emitter(chh, {
					Texture = TEX.Smoke, Color = ColorSequence.new(W, Color3.fromRGB(220, 225, 235)), Size = ns(40, 90), Transparency = ns(0.3, 1),
					Lifetime = NumberRange.new(1.4, 2), Speed = NumberRange.new(40, 80), SpreadAngle = Vector2.new(180, 20), Drag = 1.5,
					LightEmission = 0.1, LightInfluence = 0.8, Rotation = NumberRange.new(0, 360), Shape = Enum.ParticleEmitterShape.Box,
				})
				cl:Emit(if low then 12 else 28)
				sfx(BOOM, p, 0.8, 0.5)
			end
			if me and not crossed and (alt > 1550 or a > 0.48) then
				crossed = true
				flashTo(c, W, 0.85, 0.06, 0.05, 0.45)
				task.delay(0.08, function()
					spaceOn(c)
				end)
			end
		end)
		if me then
			local away, side = c.data.away, c.data.side
			local S = c.data.S
			local fixedLow = from + away * 30 - side * 22 + V3(0, 4, 0)
			camScript(c, {
				-- a) do chao, olhando o alvo disparar para o ceu
				{ 0, function()
					local tp = modelPos(c.data.target) or from
					return CFrame.lookAt(fixedLow, tp)
				end, 9, true, 60 },
				-- b) perseguicao por baixo, atravessando as nuvens e a atmosfera
				{ 1.1, function()
					local tp = modelPos(c.data.target) or from
					local up = (to - tp)
					up = if up.Magnitude > 1 then up.Unit else V3(0, 1, 0)
					return CFrame.lookAt(tp - up * 40 + side * 12, tp + up * 60)
				end, 7, true, 82 },
				-- c) plano de escala: a Terra imensa embaixo e o rastro minusculo subindo
				{ 2.9, function(t)
					local tp = modelPos(c.data.target) or S
					local camP = S - side * 700 - away * 500 + V3(0, 120 + t * 20, 0)
					return CFrame.lookAt(camP, tp:Lerp(S - V3(0, 700, 0), 0.35))
				end, 2, true, 70 },
				-- d) atras do alvo com a Lua crescendo a frente
				{ 4.5, function()
					local tp = modelPos(c.data.target) or S
					local dir = (to - tp)
					dir = if dir.Magnitude > 1 then dir.Unit else away
					return CFrame.lookAt(tp - dir * 60 + side * 18 + V3(0, 14, 0), tp + dir * 200)
				end, 5, true, 74 },
			})
			VFXKit.speedLines(W, 2.8, 0.9)
		end
	end

	-- colisao: metade da Lua afunda (malha deformada), interior incandescente, rochas flutuando, poeira lunar
	FX["WhiteHoleMoon:moonHit"] = function(d, token)
		local c = castOf(token)
		local pos = d.pos
		local moon = c.data.moon
		if typeof(pos) ~= "Vector3" or not moon then
			return
		end
		local low = lowQ()
		local me = c.data.me
		local M, R = moon.M, moon.R
		local dI = (pos - M).Unit
		local mesh = moon.mesh
		if mesh then
			local dl = moon.cf:VectorToObjectSpace(dI)
			local MOLT = Color3.fromRGB(255, 120, 45)
			local ROCK = Color3.fromRGB(90, 80, 84)
			local plan = {}
			for _, V in ipairs(mesh.verts) do
				local sd = V.n:Dot(dl)
				local cut = -0.06 + (hash1(V.n.X * 31 + V.n.Z * 17) - 0.5) * 0.26
				if sd > cut then
					local f = smooth((sd - cut) / 0.5)
					local depth = 0.28 + 0.22 * hash1(V.n.Y * 23 + V.n.X * 5) + 0.1 * sin(V.n.X * 9) * sin(V.n.Z * 7)
					plan[#plan + 1] = { V = V, to = 1 + (depth - 1) * f, f = f }
				end
			end
			local em = mesh.em
			every(token, 1.1, function(a)
				local e = ease3(a)
				for _, P in ipairs(plan) do
					em:SetPosition(P.V.v, P.V.n * R * (1 + (P.to - 1) * e))
				end
			end, function()
				for _, P in ipairs(plan) do
					P.V.s = P.to
					if P.V.cid then
						em:SetColor(P.V.cid, ROCK:Lerp(MOLT, clamp((P.f - 0.5) / 0.5, 0, 1)))
					end
				end
			end)
		end
		moon.core.Transparency = 0.05
		moon.core.Size = V3(R * 0.62, R * 0.62, R * 0.62)
		every(token, 2.5, function(a)
			moon.core.Color = Color3.fromRGB(255, 250, 230):Lerp(Color3.fromRGB(255, 110, 40), a)
		end)
		local deb = rocks(c, if low then 18 else 46, M, R)
		for _, D in ipairs(deb) do
			local dir = (dI + V3(rand() - 0.5, rand() - 0.5, rand() - 0.5) * 1.3).Unit
			local p0 = M + dir * R * (0.8 + rand() * 0.2)
			local v = (dir + dI * 0.6).Unit * R * (0.3 + rand() * 0.8)
			local spin = V3(rand() - 0.5, rand() - 0.5, rand() - 0.5) * 1.2
			every(token, 60, function(_, _, t)
				if D.override then
					return
				end
				local e = 1 - math.exp(-t * 0.8)
				D.p.CFrame = CF(p0 + v * e * 2) * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
			end)
			moon.debris[#moon.debris + 1] = D
		end
		VFXKit.impact(pos, W, 4)
		local fP, fBB, fImg = bb("MoonImpact", pos, 10, TEX.Flare or TEX.Glow, W, 6)
		VFXKit.animate(fP, 1.4, function(k)
			local s = R * 2.4 * ease3(k / 0.3)
			fBB.Size = UDim2.fromScale(s, s)
			fImg.ImageTransparency = k ^ 1.4
		end)
		for i = 1, 3 do
			task.delay((i - 1) * 0.1, function()
				local ring = VFXKit.part("MoonShock", V3(1, 1, 1), CF(pos))
				ring.Shape = Enum.PartType.Ball
				ring.Material = Enum.Material.ForceField
				ring.Color = if i == 2 then GOLD else W
				ring.Parent = VFXKit.folder()
				VFXKit.animate(ring, 1.6, function(k)
					local dd2 = R * (1.2 + i * 0.8) * ease3(k)
					ring.Size = V3(dd2, dd2, dd2)
					ring.Transparency = 0.2 + 0.8 * k
				end)
			end)
		end
		local dh = own(token, part({ Transparency = 1, Size = V3(R * 0.5, R * 0.5, R * 0.5), CFrame = CFrame.lookAt(pos, pos + dI) }))
		local dust = emitter(dh, {
			Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(220, 218, 214), Color3.fromRGB(130, 128, 132)), Size = ns(30, 90),
			Transparency = ns(0.3, 1), Lifetime = NumberRange.new(3, 4.5), Speed = NumberRange.new(R * 0.3, R * 0.7), Drag = 0.6,
			SpreadAngle = Vector2.new(70, 70), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-15, 15),
			LightEmission = 0.1, LightInfluence = 0.8, EmissionDirection = Enum.NormalId.Front,
		})
		dust:Emit(if low then 14 else 34)
		local sp = emitter(dh, {
			Texture = TEX.Spark or TEX.Glow, Color = ColorSequence.new(W, Color3.fromRGB(255, 170, 90)), Size = ns(4, 0.5), LightEmission = 1,
			Brightness = 4, Lifetime = NumberRange.new(1.2, 2.4), Speed = NumberRange.new(R * 0.6, R * 1.4), SpreadAngle = Vector2.new(80, 80),
			EmissionDirection = Enum.NormalId.Front,
		})
		sp:Emit(if low then 30 else 90)
		sfx(BOOM, pos, 1, 0.3)
		sfx(BOOM, pos, 1, 0.42)
		if me then
			spaceOn(c)
			local away, side = c.data.away, c.data.side
			camScript(c, {
				-- plano aberto da colisao (Lua inteira)
				{ 0, function()
					return CFrame.lookAt(M - away * (R * 4.2) - side * (R * 1.8) + V3(0, R * 0.6, 0), M:Lerp(pos, 0.3))
				end, 3, true, 58 },
				-- camera lenta orbitando: metade da Lua destruida, rochas flutuando, a Terra ao fundo
				{ 1.4, function(t)
					local ang = 0.6 + t * 0.12
					local camP = M + (-away * cos(ang) - side * sin(ang)) * R * 3.4 + V3(0, R * 1.1, 0)
					return CFrame.lookAt(camP, M)
				end, 2, true, 62 },
			})
			flashTo(c, W, 0.9, 0.04, 0.06, 0.6)
			camKick(c, 6)
		end
	end

	-------------------------------------------------------------------------
	-- FASE 2: preparacao na Terra e salto que quebra o chao
	-------------------------------------------------------------------------
	local function groundInfo(pos)
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = { VFXKit.folder(), Workspace:FindFirstChild("DreamcoreRPGEnemies") or VFXKit.folder(), lp.Character or VFXKit.folder() }
		local hit = Workspace:Raycast(pos + V3(0, 6, 0), V3(0, -40, 0), rp)
		if not hit then
			return pos.Y - 3, Enum.Material.Slate, Color3.fromRGB(110, 100, 92)
		end
		local col = Color3.fromRGB(110, 100, 92)
		if hit.Instance:IsA("Terrain") then
			pcall(function()
				col = Workspace.Terrain:GetMaterialColor(hit.Material)
			end)
		else
			col = hit.Instance.Color
		end
		return hit.Position.Y, hit.Material, col
	end

	FX["WhiteHoleMoon:camBack"] = function(d, token)
		local c = castOf(token)
		local dur = tonumber(d.dur) or 1.8
		if c.data.me then
			flashTo(c, Color3.new(0, 0, 0), 1, 0.15, 0.1, 0.35)
			task.delay(0.2, function()
				spaceOff(c)
				local ch = c.data.char
				local away, side = c.data.away, c.data.side
				camScript(c, {
					{ 0, function(t)
						local rp = rootOf(ch)
						if not rp then
							return nil
						end
						return CFrame.lookAt(rp.Position + away * (10 - t) - side * 7 + V3(0, -0.6, 0), rp.Position + V3(0, 2.5, 0))
					end, 10, true, 52 },
				})
			end)
		end
		local rp = rootOf(c.data.char)
		if rp then
			local gy = groundInfo(rp.Position)
			local g = V3(rp.Position.X, gy, rp.Position.Z)
			local h = own(token, part({ Transparency = 1, Size = V3(20, 1, 20), CFrame = CF(g + V3(0, 0.5, 0)) }))
			local inn = emitter(h, {
				Texture = TEX.Glow, Color = ColorSequence.new(W, GOLD), Size = ns(0.7, 0.1), LightEmission = 1, Brightness = 4, Rate = 70,
				Lifetime = NumberRange.new(0.3, 0.45), Speed = NumberRange.new(-40, -26), Shape = Enum.ParticleEmitterShape.Disc,
				ShapeInOut = Enum.ParticleEmitterShapeInOut.InAndOut,
			})
			task.delay(dur, function()
				inn.Rate = 0
			end)
			for i = 1, 3 do
				task.delay((i - 1) * dur / 3, function()
					VFXKit.groundCrack(g + V3(0, 0.3, 0), 6 + i * 4, Color3.fromRGB(255, 230, 180), 2.2)
					VFXKit.shockRing(g + V3(0, 0.3, 0), 6 + i * 3, GOLD, 0.4)
					shake(g, 0.6 + i * 0.3)
					sfx(BOOM, g, 0.4, 0.4 + i * 0.05)
				end)
			end
		end
	end

	FX["WhiteHoleMoon:leap"] = function(d, token)
		local c = castOf(token)
		local from, to = d.from, d.to
		local dur = tonumber(d.dur) or 5
		if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" then
			return
		end
		local low = lowQ()
		local me = c.data.me
		local gy, gmat, gcol = groundInfo(from)
		local g = V3(from.X, gy, from.Z)
		-- o chao se parte: cratera com placas erguidas, blocos do proprio chao arremessados, poeira, ondas
		VFXKit.impact(g + V3(0, 2, 0), W, 3.4)
		VFXKit.shockRing(g + V3(0, 0.4, 0), 60, W, 0.8)
		VFXKit.shockRing(g + V3(0, 0.6, 0), 36, GOLD, 0.6)
		VFXKit.groundCrack(g + V3(0, 0.5, 0), 26, Color3.fromRGB(255, 230, 180), 3)
		local pit = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.4, 22, 22), CFrame = CF(g + V3(0, 0.05, 0)) * CFrame.Angles(0, 0, math.pi / 2),
			Color = gcol:Lerp(Color3.new(0, 0, 0), 0.7) }))
		pit.Material = gmat
		every(token, 5, function(a)
			pit.Transparency = clamp((a - 0.85) / 0.15, 0, 1)
		end)
		for i = 1, (if low then 10 else 20) do
			local n = if low then 10 else 20
			local ang = (i + rand() * 0.5) / n * math.pi * 2
			local rr = 9 + rand() * 4
			local p = g + V3(cos(ang), 0, sin(ang)) * rr
			local sz = 3 + rand() * 3
			local slab = own(token, part({ Size = V3(sz * 1.3, sz * 0.4, sz), Color = gcol, Material = gmat }))
			slab.Material = gmat
			local base = CFrame.lookAt(V3(p.X, gy, p.Z), V3(g.X, gy, g.Z)) * CFrame.Angles(rad(35 + rand() * 30), rad(rand() * 30 - 15), 0)
			every(token, 5, function(a, _, t)
				local k = clamp(t / 0.12, 0, 1)
				local back = 1 + 2.3 * (k - 1) ^ 3 + 1.3 * (k - 1) ^ 2
				slab.CFrame = base * CF(0, -sz * 0.45 * (1 - back) - clamp((a - 0.85) / 0.15, 0, 1) * sz, 0)
			end)
		end
		for _ = 1, (if low then 10 else 26) do
			local s = 1.2 + rand() * 3.4
			local rock = own(token, part({ Size = V3(s, s * 0.8, s), Color = gcol, Material = gmat }))
			rock.Material = gmat
			local v = V3(rand() - 0.5, 1.2 + rand(), rand() - 0.5).Unit * (40 + rand() * 50)
			local spin = V3(rand() * 6, rand() * 6, rand() * 6)
			every(token, 3, function(a, _, t)
				rock.CFrame = CF(g + V3(0, 1.5, 0) + v * t + V3(0, -38 * t * t, 0)) * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
				rock.Transparency = clamp((a - 0.85) / 0.15, 0, 1)
			end)
		end
		local h = own(token, part({ Transparency = 1, Size = V3(8, 1, 8), CFrame = CF(g + V3(0, 1, 0)) }))
		local du = emitter(h, {
			Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(235, 225, 210), gcol), Size = ns(8, 22),
			Transparency = ns(0.3, 1), Lifetime = NumberRange.new(1.4, 2.2), Speed = NumberRange.new(40, 70), Drag = 2,
			SpreadAngle = Vector2.new(10, 180), EmissionDirection = Enum.NormalId.Right, Rotation = NumberRange.new(0, 360),
			LightEmission = 0.1, LightInfluence = 0.6,
		})
		du:Emit(if low then 12 else 30)
		if near(g, 240) then
			VFXKit.screenFlash(W, if me then 0.55 else 0.25, 0.3)
		end
		shake(g, 3)
		sfx(BOOM, g, 1, 0.45)
		sfx(BOOM, g, 1, 0.7)
		local ch = c.data.char
		local rp = rootOf(ch)
		if rp then
			local a0 = Instance.new("Attachment")
			a0.Position = V3(0, 2.5, 0)
			a0.Parent = rp
			local a1 = Instance.new("Attachment")
			a1.Position = V3(0, -2.5, 0)
			a1.Parent = rp
			local tr = Instance.new("Trail")
			tr.Attachment0, tr.Attachment1 = a0, a1
			tr.Texture = TEX.Trail
			tr.LightEmission = 1
			tr.Brightness = 3
			tr.Lifetime = 1
			tr.FaceCamera = true
			tr.Color = ColorSequence.new(W, GOLD)
			tr.Transparency = ns(0.1, 1)
			tr.WidthScale = ns(1, 3)
			tr.Parent = rp
			own(token, a0)
			own(token, a1)
			own(token, tr)
		end
		local crossed, clouds = false, false
		every(token, dur, function(a)
			local rpp = rootOf(ch)
			if not rpp then
				return
			end
			local alt = rpp.Position.Y - from.Y
			if not clouds and alt > 380 then
				clouds = true
				VFXKit.shockRing(rpp.Position, 70, W, 0.6)
				sfx(BOOM, rpp.Position, 0.7, 0.6)
			end
			if me and not crossed and (alt > 1500 or a > 0.4) then
				crossed = true
				flashTo(c, W, 0.85, 0.06, 0.05, 0.45)
				task.delay(0.08, function()
					spaceOn(c)
				end)
			end
		end)
		if me then
			local away, side = c.data.away, c.data.side
			local S = c.data.S
			camScript(c, {
				{ 0, function()
					local rpp = rootOf(ch)
					if not rpp then
						return nil
					end
					return CFrame.lookAt(g + away * 18 - side * 14 + V3(0, 3, 0), rpp.Position + V3(0, 4, 0))
				end, 9, true, 66 },
				{ 0.8, function()
					local rpp = rootOf(ch)
					if not rpp then
						return nil
					end
					local dirv = (to - rpp.Position)
					dirv = if dirv.Magnitude > 1 then dirv.Unit else V3(0, 1, 0)
					return CFrame.lookAt(rpp.Position - dirv * 30 + side * 8 + V3(0, 4, 0), rpp.Position + dirv * 60)
				end, 7, true, 84 },
				{ 2.3, function(t)
					local rpp = rootOf(ch)
					local pp = if rpp then rpp.Position else S
					local camP = S + side * 600 - away * 300 + V3(0, 60 + t * 25, 0)
					return CFrame.lookAt(camP, pp:Lerp(c.data.M, 0.3))
				end, 2, true, 68 },
				{ 3.7, function()
					local rpp = rootOf(ch)
					if not rpp then
						return nil
					end
					return CFrame.lookAt(rpp.Position - away * 40 + side * 14 + V3(0, 10, 0), c.data.M)
				end, 5, true, 70 },
			})
			VFXKit.speedLines(W, 2.2, 0.9)
		end
	end

	-------------------------------------------------------------------------
	-- FASE 3: chegada e plano do sistema solar
	-------------------------------------------------------------------------
	FX["WhiteHoleMoon:arrive"] = function(d, token)
		local c = castOf(token)
		local rp = rootOf(c.data.char)
		if rp then
			VFXKit.shockRing(rp.Position, 40, W, 0.6)
			VFXKit.impact(rp.Position, W, 1.6)
			sfx(WHOOSH, rp.Position, 0.8, 0.7)
		end
		if c.data.me then
			spaceOn(c)
			local ch = c.data.char
			local M = c.data.M
			local away, side = c.data.away, c.data.side
			camScript(c, {
				{ 0, function(t)
					local rpp = rootOf(ch)
					if not rpp then
						return nil
					end
					return CFrame.lookAt(rpp.Position - away * 36 + side * (22 - t * 2) + V3(0, 7, 0), rpp.Position:Lerp(M, 0.3))
				end, 4, true, 64 },
			})
		end
	end

	FX["WhiteHoleMoon:solar"] = function(d, token)
		local c = castOf(token)
		local dur = tonumber(d.dur) or 5.5
		local SO = c.data.solar
		if not c.data.me or not SO then
			return
		end
		local ch = c.data.char
		local S = c.data.S
		local away, side = c.data.away, c.data.side
		local sunPos = SO.sunPos
		-- a camera se afasta do personagem ate mostrar o Sol, os planetas e as orbitas; depois mergulha de volta
		local far = S + (sunPos - S) * 0.35 + (V3(0, 1, 0) * 0.9 - away * 0.4 + side * 0.2).Unit * 6200
		every(token, dur, function(a)
			local k = if a < 0.15 then a / 0.15 elseif a > 0.85 then (1 - a) / 0.15 else 1
			SO.setOrbits(smooth(k))
		end)
		local t0 = os.clock()
		camShot(c, function()
			local rpp = rootOf(ch)
			local pp = if rpp then rpp.Position else S
			local t = (os.clock() - t0) / dur
			local out = if t < 0.45 then smooth(t / 0.45) elseif t < 0.7 then 1 else 1 - smooth((t - 0.7) / 0.3)
			local near0 = pp - away * 30 + side * 14 + V3(0, 6, 0)
			local camP = near0:Lerp(far, out ^ 1.4)
			local look = pp:Lerp(S:Lerp(sunPos, 0.45), out)
			return CFrame.lookAt(camP, look)
		end, 3.5, false)
		c.data.fov = 72
		sfx(WHOOSH, S, 0.6, 0.3)
	end

	-------------------------------------------------------------------------
	-- FASE 4: mao erguida com energia escura; a Lua escurece, explode e e absorvida
	-------------------------------------------------------------------------
	local function handPos(c)
		local ch = c.data.char
		local r = rig and rig(ch)
		local b = r and r.bones and (r.bones.LeftHand or r.bones.lH)
		if b then
			local ok, cf = pcall(function()
				return b.TransformedWorldCFrame
			end)
			if ok and cf then
				return cf.Position
			end
		end
		local rp = rootOf(ch)
		return if rp then (rp.CFrame * CF(-2.2, 3.4, -1)).Position else nil
	end

	FX["WhiteHoleMoon:hand"] = function(d, token)
		local c = castOf(token)
		local low = lowQ()
		local hp = handPos(c) or V3()
		local h = own(token, part({ Transparency = 1, Size = V3(1, 1, 1), CFrame = CF(hp) }))
		local blk = emitter(h, {
			Texture = TEX.AuraFlame or TEX.Smoke, Color = ColorSequence.new(VOID, Color3.fromRGB(60, 6, 14)), Size = ns(2.2, 3.4, 0.5),
			Transparency = ns(0.1, 0.4, 1), Lifetime = NumberRange.new(0.4, 0.7), Speed = NumberRange.new(1, 4), Rate = if low then 20 else 50,
			LightEmission = 0, LightInfluence = 0, Rotation = NumberRange.new(0, 360), Shape = Enum.ParticleEmitterShape.Sphere,
		})
		local red = emitter(h, {
			Texture = TEX.AuraFlame or TEX.Glow, Color = ColorSequence.new(Color3.fromRGB(255, 60, 70), BLOOD), Size = ns(1.4, 2, 0),
			Transparency = ns(0.2, 1), Lifetime = NumberRange.new(0.3, 0.5), Speed = NumberRange.new(2, 6), Rate = if low then 12 else 30,
			LightEmission = 1, Rotation = NumberRange.new(0, 360), Shape = Enum.ParticleEmitterShape.Sphere,
		})
		for _, e in ipairs({ blk, red }) do
			if TEX.AuraFlame then
				e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
				e.FlipbookMode = Enum.ParticleFlipbookMode.Loop
				e.FlipbookFramerate = NumberRange.new(20, 28)
			end
		end
		local orbP, orbBB = bb("DarkCore", hp, 3, TEX.CosmicVoid or TEX.Glow, W, 1)
		own(token, orbP)
		light(h, BLOOD, 18, 2)
		c.data.darkHand = { h = h, blk = blk, red = red, orb = orbP }
		every(token, 20, function(_, _, t)
			local p = handPos(c)
			if p then
				h.CFrame = CF(p)
				orbP.CFrame = CF(p)
			end
			local pulse = 1 + 0.15 * sin(t * 9)
			local s = 2.6 * pulse * (c.data.handScale or 1)
			orbBB.Size = UDim2.fromScale(s, s)
		end)
		if c.data.me then
			local away, side = c.data.away, c.data.side
			camShot(c, function()
				local p = handPos(c)
				if not p then
					return nil
				end
				return CFrame.lookAt(p - away * 9 + side * 6 + V3(0, 1, 0), p:Lerp(c.data.M, 0.03))
			end, 5, true)
			c.data.fov = 50
		end
		sfx(WHOOSH, hp, 0.6, 0.4)
	end

	FX["WhiteHoleMoon:dark"] = function(d, token)
		local c = castOf(token)
		local moon = c.data.moon
		local dur = tonumber(d.dur) or 4
		if not moon then
			return
		end
		local low = lowQ()
		local M, R = moon.M, moon.R
		local tend = {}
		for i = 1, (if low then 3 else 7) do
			local p = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2) }))
			local a0 = Instance.new("Attachment")
			a0.Position = V3(0, 2, 0)
			a0.Parent = p
			local a1 = Instance.new("Attachment")
			a1.Position = V3(0, -2, 0)
			a1.Parent = p
			local tr = Instance.new("Trail")
			tr.Attachment0, tr.Attachment1 = a0, a1
			tr.Texture = TEX.Trail
			tr.LightEmission = if i % 2 == 0 then 0.8 else 0
			tr.Brightness = 2
			tr.Lifetime = 0.7
			tr.FaceCamera = true
			tr.Color = if i % 2 == 0 then ColorSequence.new(Color3.fromRGB(255, 60, 70), BLOOD) else ColorSequence.new(VOID, Color3.fromRGB(50, 0, 10))
			tr.Transparency = ns(0.15, 1)
			tr.WidthScale = ns(1, 4)
			tr.Parent = p
			tend[i] = { p = p, ph = rand() * 6, sp = 0.45 + rand() * 0.3, off = V3(rand() - 0.5, rand() - 0.5, rand() - 0.5) * R * 0.7 }
		end
		every(token, dur, function(a, _, t)
			local hp = handPos(c) or M
			for _, T in ipairs(tend) do
				local k = (T.ph + t * T.sp) % 1
				local tgt = M + T.off
				local mid = hp:Lerp(tgt, 0.5) + V3(sin(t * 2 + T.ph) * 60, cos(t * 1.5 + T.ph) * 60, 0)
				T.p.CFrame = CF(hp:Lerp(mid, k):Lerp(mid:Lerp(tgt, k), k))
			end
			local e = smooth(a)
			local body = (moon.mesh and moon.mesh.part) or moon.ball
			if body then
				body.Color = W:Lerp(Color3.fromRGB(70, 22, 28), e)
			end
			moon.core.Color = Color3.fromRGB(255, 110, 40):Lerp(BLOOD, e)
			moon.hl.FillTransparency = 1 - 0.5 * e
			moon.hl.OutlineTransparency = 1 - 0.9 * e
			moon.halo.ImageColor3 = Color3.fromRGB(200, 215, 255):Lerp(Color3.fromRGB(180, 10, 30), e)
			moon.halo.ImageTransparency = 0.82 - 0.4 * e
			for _, D in ipairs(moon.debris) do
				D.p.Color = Color3.fromRGB(160, 158, 166):Lerp(Color3.fromRGB(30, 10, 14), e)
			end
		end)
		local fh = own(token, part({ Transparency = 1, Size = V3(R * 2, R * 2, R * 2), CFrame = CF(M) }))
		local fl = emitter(fh, {
			Texture = TEX.AuraFlame or TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(255, 50, 60), Color3.fromRGB(40, 0, 8)),
			Size = ns(R * 0.22, R * 0.36, 0), Transparency = ns(0.2, 0.5, 1), Lifetime = NumberRange.new(1, 1.6), Speed = NumberRange.new(12, 36),
			Rate = 0, LightEmission = 0.5, Rotation = NumberRange.new(0, 360), Shape = Enum.ParticleEmitterShape.Sphere,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		})
		if TEX.AuraFlame then
			fl.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
			fl.FlipbookMode = Enum.ParticleFlipbookMode.Loop
			fl.FlipbookFramerate = NumberRange.new(20, 28)
		end
		every(token, dur, function(a)
			fl.Rate = (if low then 14 else 36) * smooth(a)
		end)
		c.data.moonFlames = fl
		if c.data.me then
			local ch = c.data.char
			local away, side = c.data.away, c.data.side
			local t0 = os.clock()
			camShot(c, function()
				local rpp = rootOf(ch)
				if not rpp then
					return nil
				end
				local k = smooth((os.clock() - t0) / dur)
				local p = rpp.Position - away * (14 + 90 * k) + side * (8 + 50 * k) + V3(0, 4 + 34 * k, 0)
				return CFrame.lookAt(p, rpp.Position:Lerp(M, 0.5 + 0.35 * k))
			end, 3)
			c.data.fov = 64
		end
		sfx(WHOOSH, M, 1, 0.28)
		sfx(BOOM, M, 0.5, 0.25)
	end

	FX["WhiteHoleMoon:moonBlast"] = function(d, token)
		local c = castOf(token)
		local moon = c.data.moon
		if not moon then
			return
		end
		local low = lowQ()
		local M, R = moon.M, moon.R
		if c.data.moonFlames then
			c.data.moonFlames.Rate = 0
		end
		local body = (moon.mesh and moon.mesh.part) or moon.ball
		if body then
			every(token, 0.15, function(a)
				body.Transparency = a
			end)
		end
		local more = rocks(c, if low then 24 else 60, M, R, Color3.fromRGB(40, 14, 18))
		for _, D in ipairs(more) do
			local dir = V3(rand() - 0.5, rand() - 0.5, rand() - 0.5).Unit
			D.p.CFrame = CF(M + dir * R * (0.3 + rand() * 0.6))
			moon.debris[#moon.debris + 1] = D
		end
		for _, D in ipairs(moon.debris) do
			D.override = true
			local p0 = D.p.CFrame
			local v = ((D.p.Position - M).Unit + V3(rand() - 0.5, rand() - 0.5, rand() - 0.5) * 0.4).Unit * R * (1.2 + rand())
			every(token, 0.8, function(a, _, t)
				if D.absorb then
					return
				end
				D.p.CFrame = (p0 + v * ease3(a)) * CFrame.Angles(t * 3, t * 2, 0)
				D.p.Material = Enum.Material.Neon
				D.p.Color = Color3.fromRGB(40, 12, 16):Lerp(Color3.fromRGB(255, 70, 70), a * 0.7)
			end)
		end
		moon.core.Color = W
		local fP, fBB, fImg = bb("MoonBlast", M, 10, TEX.Glow, Color3.fromRGB(255, 90, 90), 5)
		VFXKit.animate(fP, 0.8, function(k)
			local s = R * 6 * ease3(k)
			fBB.Size = UDim2.fromScale(s, s)
			fImg.ImageTransparency = 0.1 + 0.6 * k
		end)
		local ring = VFXKit.part("MoonBlastShell", V3(1, 1, 1), CF(M))
		ring.Shape = Enum.PartType.Ball
		ring.Material = Enum.Material.ForceField
		ring.Color = BLOOD
		ring.Parent = VFXKit.folder()
		VFXKit.animate(ring, 0.8, function(k)
			local dd = math.min(2000, R * 6 * ease3(k))
			ring.Size = V3(dd, dd, dd)
			ring.Transparency = 0.1 + 0.7 * k
		end)
		if c.data.me then
			flashTo(c, Color3.fromRGB(255, 220, 220), 0.7, 0.03, 0.05, 0.4)
			camKick(c, 8)
			local away, side = c.data.away, c.data.side
			local camP = M - away * (R * 5) - side * (R * 1.4) + V3(0, R * 0.8, 0)
			camShot(c, function()
				return CFrame.lookAt(camP, M)
			end, 2.5, true)
			c.data.fov = 70
		end
		sfx(BOOM, M, 1, 0.3)
		sfx(BOOM, M, 1, 0.42)
	end

	FX["WhiteHoleMoon:absorb"] = function(d, token)
		local c = castOf(token)
		local moon = c.data.moon
		if not moon then
			return
		end
		local dur = tonumber(d.dur) or 0.9
		local low = lowQ()
		local M, R = moon.M, moon.R
		for _, D in ipairs(moon.debris) do
			D.absorb = true
			local p0 = D.p.CFrame
			local s0 = D.p.Size
			every(token, dur, function(a, _, t)
				local e = a * a * a
				D.p.CFrame = CF(p0.Position:Lerp(M, e)) * p0.Rotation * CFrame.Angles(t * 6, t * 4, 0)
				D.p.Size = s0 * (1 - 0.9 * e)
				D.p.Color = Color3.fromRGB(255, 120, 120):Lerp(W, e)
			end, function()
				D.p.Transparency = 1
			end)
		end
		every(token, dur, function(a)
			local s = R * 0.62 * (1 - a * a) + 2
			moon.core.Size = V3(s, s, s)
		end)
		local sh = own(token, part({ Transparency = 1, Size = V3(R * 6, R * 6, R * 6), CFrame = CF(M) }))
		local streak = emitter(sh, {
			Texture = TEX.Line or TEX.Spark, Color = ColorSequence.new(W, Color3.fromRGB(255, 120, 130)), Size = ns(4, 1),
			Lifetime = NumberRange.new(0.3, 0.4), Speed = NumberRange.new(-R * 9, -R * 7), LightEmission = 1, Brightness = 4,
			Shape = Enum.ParticleEmitterShape.Sphere, ShapeInOut = Enum.ParticleEmitterShapeInOut.InAndOut,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, Orientation = Enum.ParticleOrientation.VelocityParallel,
			Squash = NumberSequence.new(-4), Rate = if low then 60 else 160,
		})
		task.delay(dur, function()
			streak.Rate = 0
		end)
		if c.data.me then
			flashTo(c, Color3.new(0, 0, 0), 0.6, dur * 0.85, 0.05, 0.2)
		end
		moon.hl.FillTransparency = 1
		moon.hl.OutlineTransparency = 1
		moon.halo.ImageTransparency = 1
		sfx(WHOOSH, M, 1, 0.22)
	end

	-------------------------------------------------------------------------
	-- FASE 5: buraco branco colossal (estilo disco de acrecao com lente): sombra central, disco branco imenso
	-- girando (passa na frente e atras da sombra), anel de lente sempre virado para a camera (o arco que contorna por
	-- cima e por baixo), anel de fotons, brilho e estrelas arrastadas pela rotacao
	-------------------------------------------------------------------------
	FX["WhiteHoleMoon:hole"] = function(d, token)
		local c = castOf(token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local grow = tonumber(d.grow) or 2.3
		local low = lowQ()
		local away, side = c.data.away, c.data.side
		local WH = { pos = pos, collapse = 0 }
		c.data.wh = WH
		local Rh = 190
		local shadow = own(token, part({ Shape = Enum.PartType.Ball, Size = V3(1, 1, 1), CFrame = CF(pos), Color = Color3.new(0, 0, 0) }))
		shadow.Material = Enum.Material.SmoothPlastic
		shadow.Transparency = 0
		local axis = (V3(0, 1, 0) + away * 0.18).Unit
		local diskTilt = CFrame.fromMatrix(pos, side, axis)
		local disk, dl = VFXKit.plane("WhiteHoleDisk", diskTilt, Vector2.new(1, 1), TXP.Disk, W, 1.25)
		own(token, disk)
		local disk2, dl2 = VFXKit.plane("WhiteHoleDisk2", diskTilt * CF(0, 0.6, 0), Vector2.new(1, 1), TXP.Disk, Color3.fromRGB(220, 235, 255), 0.8)
		own(token, disk2)
		local lensP, lensBB, lensImg = bb("WhiteHoleLens", pos, 4, TXP.Disk, W, 1.5)
		own(token, lensP)
		local ringP, ringBB, ringImg = bb("WhiteHolePhoton", pos, 4, TEX.Ring, W, 4)
		own(token, ringP)
		local glowP, glowBB, glowImg = bb("WhiteHoleGlow", pos, 4, TEX.Glow, Color3.fromRGB(235, 242, 255), 1.4)
		own(token, glowP)
		local oh = own(token, part({ Transparency = 1, Size = V3(Rh * 2, 20, Rh * 2), CFrame = diskTilt }))
		local stars = emitter(oh, {
			Texture = TEX.Line or TEX.Spark, Color = ColorSequence.new(W, CYAN), Size = ns(5, 1), LightEmission = 1, Brightness = 3,
			Lifetime = NumberRange.new(1, 1.8), Speed = NumberRange.new(Rh * 2, Rh * 4), Rate = 0, SpreadAngle = Vector2.new(4, 180),
			Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = NumberSequence.new(-5), EmissionDirection = Enum.NormalId.Right,
			Shape = Enum.ParticleEmitterShape.Disc,
		})
		every(token, 9, function(a, dt, t)
			local g = ease3(t / grow)
			local col = WH.collapse
			local sc = g * (1 - col)
			local pulse = 1 + 0.03 * sin(t * 5)
			local sh = Rh * 2 * sc + 0.1
			shadow.Size = V3(sh, sh, sh)
			local dd = math.min(2048, Rh * 11 * sc * pulse) + 0.1
			disk.Size = V3(dd, 0.05, dd)
			disk.CFrame = diskTilt
			disk2.Size = V3(dd * 0.92, 0.05, dd * 0.92)
			disk2.CFrame = diskTilt * CF(0, 0.6, 0)
			for _, im in ipairs(dl) do
				im.Rotation = -t * 22 * (1 + 3 * col)
			end
			for _, im in ipairs(dl2) do
				im.Rotation = -t * 34 * (1 + 3 * col)
				im.ImageTransparency = 0.5
			end
			for _, im in ipairs(dl) do
				im.ImageTransparency = 0.15
			end
			local ls = Rh * 4.4 * sc * pulse + 0.1
			lensBB.Size = UDim2.fromScale(ls, ls)
			lensImg.Rotation = t * 18
			local rs = Rh * 2.35 * sc + 0.1
			ringBB.Size = UDim2.fromScale(rs, rs)
			ringImg.Rotation = -t * 40
			local gs = Rh * 9 * sc + 0.1
			glowBB.Size = UDim2.fromScale(gs, gs)
			glowImg.ImageTransparency = 0.55
			oh.CFrame = diskTilt * CFrame.Angles(0, t * 0.6, 0)
			stars.Rate = (if low then 30 else 80) * sc
		end)
		if c.data.me then
			flashTo(c, W, 1, 0.05, 0.12, 1.0)
			camKick(c, 6)
			local t0 = os.clock()
			camShot(c, function()
				local t = os.clock() - t0
				local ang = 0.35 + t * 0.05
				local camP = pos - (away * cos(ang) + side * sin(ang)) * Rh * 9 + axis * Rh * 0.9
				return CFrame.lookAt(camP, pos)
			end, 2, true)
			c.data.fov = 70
		end
		sfx(BOOM, pos, 1, 0.22)
		sfx(WHOOSH, pos, 1, 0.26)
	end

	FX["WhiteHoleMoon:pull"] = function(d, token)
		local c = castOf(token)
		local WH = c.data.wh
		if not WH then
			return
		end
		local trH = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2) }))
		local a0 = Instance.new("Attachment")
		a0.Position = V3(0, 3, 0)
		a0.Parent = trH
		local a1 = Instance.new("Attachment")
		a1.Position = V3(0, -3, 0)
		a1.Parent = trH
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Texture = TEX.Trail
		tr.LightEmission = 1
		tr.Brightness = 3
		tr.Lifetime = 1.2
		tr.FaceCamera = true
		tr.Color = ColorSequence.new(W, CYAN)
		tr.Transparency = ns(0.1, 1)
		tr.WidthScale = ns(1, 3)
		tr.Parent = trH
		every(token, (tonumber(d.dur) or 4) + 0.5, function()
			local p = modelPos(c.data.target)
			if p then
				trH.CFrame = CF(p)
			end
		end)
		if c.data.me then
			local ch = c.data.char
			local away, side = c.data.away, c.data.side
			camScript(c, {
				-- plano colossal: o disco quase de lado, o alvo minusculo girando preso
				{ 0, function(t)
					local camP = WH.pos - away * 1500 + side * (420 - t * 30) + V3(0, 160, 0)
					return CFrame.lookAt(camP, WH.pos)
				end, 3, true, 60 },
				-- acompanhando o alvo na rotacao
				{ 1.6, function()
					local p = modelPos(c.data.target) or WH.pos
					local toC = (WH.pos - p)
					toC = if toC.Magnitude > 1 then toC.Unit else away
					return CFrame.lookAt(p - toC * 90 + V3(0, 30, 0), p:Lerp(WH.pos, 0.5))
				end, 4, true, 74 },
				-- personagem em silhueta no primeiro plano, buraco branco gigante atras
				{ 2.9, function()
					local rpp = rootOf(ch)
					local base = if rpp then rpp.Position else WH.pos - away * 600
					return CFrame.lookAt(base - away * 30 + side * 12 + V3(0, 5, 0), WH.pos)
				end, 3, true, 62 },
			})
		end
		sfx(WHOOSH, WH.pos, 1, 0.35)
	end

	-------------------------------------------------------------------------
	-- FASE 6: a mao se fecha -> colapso -> explosao colossal (preparacao, apice, dissipacao lenta)
	-------------------------------------------------------------------------
	FX["WhiteHoleMoon:collapse"] = function(d, token)
		local c = castOf(token)
		local WH = c.data.wh
		local dur = tonumber(d.dur) or 0.5
		if not WH then
			return
		end
		every(token, dur, function(a)
			WH.collapse = a * a
			c.data.handScale = 1 + 2.5 * a
		end)
		local DH = c.data.darkHand
		if DH then
			VFXKit.impact(DH.h.Position, BLOOD, 1.2)
			DH.blk.Rate = 0
			DH.red.Rate = 0
		end
		if c.data.me then
			local away, side = c.data.away, c.data.side
			camShot(c, function()
				local p = handPos(c)
				if not p then
					return nil
				end
				return CFrame.lookAt(p - away * 6 + side * 4, p:Lerp(WH.pos, 0.02))
			end, 12, true)
			c.data.fov = 44
			flashTo(c, Color3.new(0, 0, 0), 0.65, dur * 0.9, 0.05, 0.1)
		end
		sfx(SWING, WH.pos, 1, 0.45)
	end

	FX["WhiteHoleMoon:blast"] = function(d, token)
		local c = castOf(token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local low = lowQ()
		local R = 190
		local me = c.data.me
		local WH = c.data.wh
		if WH then
			WH.collapse = 1
		end
		if c.data.darkHand then
			c.data.darkHand.orb:Destroy()
		end
		local core = VFXKit.part("WHBlastCore", V3(1, 1, 1), CF(pos))
		core.Shape = Enum.PartType.Ball
		core.Material = Enum.Material.Neon
		core.Color = W
		core.Parent = VFXKit.folder()
		VFXKit.animate(core, 3, function(k)
			local s = math.min(2000, R * 4 * ease3(k / 0.15) * (1 - k) ^ 0.6 + 1)
			core.Size = V3(s, s, s)
			core.Color = W:Lerp(CYAN, k)
			core.Transparency = 0.02 + 0.98 * k ^ 1.2
		end)
		for i = 1, 3 do
			local sh = VFXKit.part("WHBlastShell", V3(1, 1, 1), CF(pos))
			sh.Shape = Enum.PartType.Ball
			sh.Material = Enum.Material.ForceField
			sh.Color = ({ W, CYAN, GOLD })[i]
			sh.Parent = VFXKit.folder()
			task.delay((i - 1) * 0.15, function()
				VFXKit.animate(sh, 3.2, function(k)
					local dd = math.min(2040, R * (7 + i * 3) * ease3(k))
					sh.Size = V3(dd, dd, dd)
					sh.Transparency = 0.1 + 0.9 * k
				end)
			end)
		end
		for i, G in ipairs({ { c = W, s = 9, t = 1.8, b = 6 }, { c = CYAN, s = 14, t = 2.8, b = 3 }, { c = GOLD, s = 20, t = 3.6, b = 1.6 },
			{ c = Color3.fromRGB(160, 130, 255), s = 28, t = 4.2, b = 1 } }) do
			if low and i == 4 then
				break
			end
			local gP, gBB, gImg = bb("WHBlastGlow", pos, 4, TEX.Glow, G.c, G.b)
			VFXKit.animate(gP, G.t, function(k)
				local s = R * G.s * ease3(k / 0.18)
				gBB.Size = UDim2.fromScale(s, s)
				gImg.ImageTransparency = 0.05 + 0.95 * clamp((k - 0.2) / 0.8, 0, 1)
			end)
		end
		for i = 1, (if low then 3 else 7) do
			local tilt = CFrame.Angles(rad(rand() * 180), rad(rand() * 180), 0)
			task.delay(i * 0.06, function()
				VFXKit.shockRing(pos, math.min(1000, R * (2.5 + i)), if i % 2 == 0 then CYAN else W, 1.6 + i * 0.2, tilt)
			end)
		end
		local host = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CFrame.identity }))
		local rays = {}
		local nr = if low then 10 else 24
		for i = 1, nr do
			local y = 1 - (i - 0.5) / nr * 2
			local rr = math.sqrt(math.max(0, 1 - y * y))
			local th = i * 2.39996
			local dir = V3(cos(th) * rr, y, sin(th) * rr)
			local a0 = Instance.new("Attachment")
			a0.Parent = host
			local a1 = Instance.new("Attachment")
			a1.Parent = host
			local bm = Instance.new("Beam")
			bm.Attachment0, bm.Attachment1 = a0, a1
			bm.Texture = TEX.Glow
			bm.TextureMode = Enum.TextureMode.Stretch
			bm.LightEmission = 1
			bm.Brightness = 3
			bm.FaceCamera = true
			bm.Color = ColorSequence.new(W, if i % 3 == 0 then GOLD else CYAN)
			bm.Parent = host
			rays[i] = { b = bm, a0 = a0, a1 = a1, dir = dir, len = R * (8 + rand() * 6) }
		end
		every(token, 3.2, function(a)
			local g = ease3(a / 0.2)
			for _, Rr in ipairs(rays) do
				Rr.a0.Position = pos
				Rr.a1.Position = pos + Rr.dir * Rr.len * g
				Rr.b.Width0 = R * 0.6 * (1 - a) + 0.05
				Rr.b.Width1 = R * 0.06 * (1 - a) + 0.05
			end
		end)
		local sh2 = own(token, part({ Transparency = 1, Size = V3(R, R, R), CFrame = CF(pos) }))
		local glit = emitter(sh2, {
			Texture = TEX.Glow, Color = ColorSequence.new(W, CYAN, GOLD), Size = ns(8, 1), LightEmission = 1, Brightness = 4,
			Lifetime = NumberRange.new(2.4, 3.8), Speed = NumberRange.new(R * 1.4, R * 3.4), Drag = 1, SpreadAngle = Vector2.new(180, 180),
			Shape = Enum.ParticleEmitterShape.Sphere,
		})
		glit:Emit(if low then 60 else 180)
		local cl = emitter(sh2, {
			Texture = TEX.Smoke, Color = ColorSequence.new(W, Color3.fromRGB(190, 210, 255), Color3.fromRGB(160, 130, 255)), Size = ns(R * 0.5, R * 1.8),
			Transparency = ns(0.3, 1), Lifetime = NumberRange.new(3, 4.2), Speed = NumberRange.new(R * 0.8, R * 1.6), Drag = 1.2,
			SpreadAngle = Vector2.new(180, 180), LightEmission = 0.6, Rotation = NumberRange.new(0, 360), Shape = Enum.ParticleEmitterShape.Sphere,
		})
		cl:Emit(if low then 10 else 26)
		sfx(BOOM, pos, 1, 0.18)
		sfx(BOOM, pos, 1, 0.26)
		sfx(HIT, pos, 1, 0.35)
		if me then
			VFXKit.hitStop(0.22)
			flashTo(c, W, 1, 0.04, 0.3, 1.4)
			camKick(c, 16)
			local away, side = c.data.away, c.data.side
			local t0 = os.clock()
			camShot(c, function()
				local t = os.clock() - t0
				local dist = R * (9 + 3 * t)
				return CFrame.lookAt(pos - away * dist + side * dist * 0.35 + V3(0, dist * 0.2, 0), pos)
			end, 3, true)
			c.data.fov = 80
		end
	end

	-------------------------------------------------------------------------
	-- FASE 7: transicao dimensional e retorno a arena
	-------------------------------------------------------------------------
	FX["WhiteHoleMoon:fade"] = function(d, token)
		local c = castOf(token)
		local dur = tonumber(d.dur) or 0.5
		if not c.data.me then
			return
		end
		if typeof(c.data.home) == "Vector3" then
			task.spawn(function()
				pcall(function()
					lp:RequestStreamAroundAsync(c.data.home, 2)
				end)
			end)
		end
		local O = overlay(c)
		if not O then
			return
		end
		O.frame.BackgroundColor3 = W
		every(token, dur + 0.1, function(a, _, t)
			local e = ease3(a)
			O.vortex.Size = UDim2.fromScale(0.2 + 3.4 * e, 0.2 + 3.4 * e)
			O.vortex.ImageTransparency = 0.05
			O.vortex.Rotation = -t * 240
			O.frame.BackgroundTransparency = 1 - clamp((a - 0.35) / 0.65, 0, 1)
		end)
		sfx(WHOOSH, Workspace.CurrentCamera.CFrame.Position, 1, 0.6)
	end

	FX["WhiteHoleMoon:return"] = function(d, token)
		local c = castOf(token)
		local home, tHome = d.home, d.tHome
		if c.data.moon then
			c.data.moon.model:Destroy()
			c.data.moon = nil
		end
		if c.data.solar then
			c.data.solar.model:Destroy()
			c.data.solar = nil
		end
		if typeof(home) == "Vector3" then
			local low = lowQ()
			for _, p in ipairs({ home, if typeof(tHome) == "Vector3" then tHome else home }) do
				VFXKit.impact(p, W, 1.6)
				VFXKit.shockRing(p - V3(0, 2.5, 0), 18, W, 0.6)
				local h = own(token, part({ Transparency = 1, Size = V3(16, 1, 16), CFrame = CF(p + V3(0, 16, 0)) }))
				local fall = emitter(h, {
					Texture = TEX.Glow, Color = ColorSequence.new(W, GOLD), Size = ns(0.6, 0.1), LightEmission = 1, Brightness = 4,
					Lifetime = NumberRange.new(1.4, 2.2), Speed = NumberRange.new(2, 5), Acceleration = V3(0, -6, 0), Shape = Enum.ParticleEmitterShape.Box,
				})
				fall:Emit(if low then 20 else 60)
			end
		end
		if c.data.me then
			spaceOff(c)
			local O = overlay(c)
			local ch = c.data.char
			local tH = tHome
			camShot(c, function()
				local rpp = rootOf(ch)
				if not rpp then
					return nil
				end
				local tp = if typeof(tH) == "Vector3" then tH else rpp.Position + rpp.CFrame.LookVector * 10
				local dir = ((tp - rpp.Position) * V3(1, 0, 1))
				dir = if dir.Magnitude > 0.1 then dir.Unit else rpp.CFrame.LookVector
				local sd = dir:Cross(V3(0, 1, 0))
				local mid = (rpp.Position + tp) / 2
				return CFrame.lookAt(mid - sd * 26 - dir * 6 + V3(0, 12, 0), mid)
			end, 6, true)
			c.data.fov = 66
			if O then
				every(token, 1, function(a, _, t)
					local e = ease3(a)
					O.frame.BackgroundTransparency = e
					O.vortex.ImageTransparency = 0.05 + 0.95 * e
					O.vortex.Size = UDim2.fromScale(3.6 + 2 * e, 3.6 + 2 * e)
					O.vortex.Rotation = -t * 120
				end)
			end
		end
	end

	FX["WhiteHoleMoon:restore"] = function(d, token)
		local c = castOf(token)
		if c.data.me then
			local O = c.data.overlay
			if O then
				every(token, 0.4, function(a)
					for _, b in ipairs(O.bars) do
						b.Size = UDim2.fromScale(1, 0.09 * (1 - a))
					end
				end)
			end
			task.delay(0.45, function()
				spaceOff(c)
				vacuumOff(c)
				camEnd(c)
				cleanup(token)
			end)
		else
			cleanup(token)
		end
	end
end
