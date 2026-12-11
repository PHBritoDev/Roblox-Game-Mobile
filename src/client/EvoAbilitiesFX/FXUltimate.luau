--!nolint
-- ULTIMATE do Tung Tung (Forma Suprema): O Buraco Branco. Modulo separado (limite de 200k por script).
-- Palco espacial temporario acima da arena (so no cliente; nada do mapa muda). Para quem lancou: camera
-- cinematografica dirigida, ceu estrelado autoral, Terra, Sol e galaxias. Para os outros jogadores: o golpe, o
-- lancamento subindo, o salto e, no ceu, a Lua, o buraco branco e a explosao. Tudo e limpo no fim/cancelamento.
return function(E)
	local FX = E.FX
	local V3, CF, rad, sin, cos, clamp, rand = E.V3, E.CF, E.rad, E.sin, E.cos, E.clamp, E.rand
	local own, ownConn, castOf, casts, cleanup = E.own, E.ownConn, E.castOf, E.casts, E.cleanup
	local part, every, emitter, ns, light = E.part, E.every, E.emitter, E.ns, E.light
	local rootOf, isMe, near, shake, sfx, fovKick = E.rootOf, E.isMe, E.near, E.shake, E.sfx, E.fovKick
	local SWING, LUNGE, BOOM, HIT, WHOOSH = E.SWING, E.LUNGE, E.BOOM, E.HIT, E.WHOOSH
	local VFXKit, TEX, RunService, TweenService, Workspace = E.VFXKit, E.TEX, E.RunService, E.TweenService, E.Workspace
	local rig = E.rig
	local Lighting = game:GetService("Lighting")
	local Players = game:GetService("Players")
	local lp = Players.LocalPlayer

	local W = Color3.new(1, 1, 1)
	local GOLD = Color3.fromRGB(255, 214, 120)
	local CYAN = Color3.fromRGB(150, 220, 255)
	local VIOL = Color3.fromRGB(150, 110, 255)
	local BLOOD = Color3.fromRGB(200, 20, 36)
	local VOID = Color3.fromRGB(14, 6, 10)
	local SKY = {
		Bk = "rbxassetid://136944772663464", Dn = "rbxassetid://85724034068782", Ft = "rbxassetid://125172917869064",
		Lf = "rbxassetid://87018016796905", Rt = "rbxassetid://75687812375882", Up = "rbxassetid://127203025425710",
	}
	local EARTH = "rbxassetid://138313010364813"

	local function lowQ()
		local ok, q = pcall(function()
			return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
		end)
		return ok and q > 0 and q <= 3
	end
	local function ease3(a)
		return 1 - (1 - a) ^ 3
	end
	local function smooth(a)
		a = clamp(a, 0, 1)
		return a * a * (3 - 2 * a)
	end
	local function modelPos(m)
		local r = typeof(m) == "Instance" and m:FindFirstChild("HumanoidRootPart")
		return if r then r.Position else nil
	end

	-------------------------------------------------------------------------
	-- camera dirigida (so para quem lancou) e ambiente espacial
	-------------------------------------------------------------------------
	local function camStart(c)
		local cam = Workspace.CurrentCamera
		if not cam or c.data.camSaved then
			return
		end
		c.data.camSaved = { type = cam.CameraType, subject = cam.CameraSubject, fov = cam.FieldOfView }
		cam.CameraType = Enum.CameraType.Scriptable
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
				cam.FieldOfView = cam.FieldOfView + ((c.data.fov or 70) - cam.FieldOfView) * clamp(dt * 5, 0, 1)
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

	-- ceu do espaco: troca o Sky e neutraliza atmosfera/nuvens/neblina (reaplicado a cada quadro enquanto ativo,
	-- porque o ciclo de dia e noite do jogo escreve na Lighting) e restaura tudo depois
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
		for _, k in ipairs({ "Ambient", "OutdoorAmbient", "Brightness", "FogEnd", "FogStart", "ExposureCompensation", "EnvironmentDiffuseScale", "EnvironmentSpecularScale",
			"ClockTime", "ColorShift_Top", "ColorShift_Bottom", "GeographicLatitude" }) do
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
		st.apply = function()
			Lighting.Ambient = Color3.fromRGB(26, 26, 40)
			Lighting.OutdoorAmbient = Color3.fromRGB(46, 46, 66)
			Lighting.FogEnd = 1e6
			Lighting.FogStart = 1e6
			Lighting.ExposureCompensation = 0
			-- luz do Sol no espaco: branca e alta (sem o tom de por do sol da arena)
			Lighting.ClockTime = 13.2
			Lighting.ColorShift_Top = Color3.fromRGB(255, 250, 240)
			Lighting.ColorShift_Bottom = Color3.fromRGB(0, 0, 0)
			Lighting.Brightness = 2.4
			if st.atm then
				st.atm.Density = 0
				st.atm.Haze = 0
				st.atm.Glare = 0
			end
			if st.clouds then
				st.clouds.Enabled = false
			end
			if st.oldSky and st.oldSky.Parent then
				st.oldSky.Parent = nil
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
	end

	-- tela branca/cosmica para cortes e transicoes (so quem lancou)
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
		v.Image = TEX.CosmicVortexA or TEX.Glow
		v.ImageColor3 = Color3.fromRGB(235, 245, 255)
		v.ImageTransparency = 1
		v.Parent = g
		-- barras de cinema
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
		local t0 = os.clock()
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
	-- cenario espacial (so quem lancou): Terra, Sol, galaxias distantes
	-------------------------------------------------------------------------
	local function buildSpace(c)
		if c.data.spaceObjs then
			return
		end
		local S, away = c.data.S, c.data.away
		local side = away:Cross(V3(0, 1, 0)).Unit
		local objs = {}
		-- Terra abaixo e atras do palco (disco autoral; billboard sempre de frente)
		local eP, eBB, eImg = VFXKit.billboard("UltEarth", S - V3(0, 1400, 0) - away * 500, 2200, EARTH, W, 1)
		eBB.LightInfluence = 0
		eBB.Brightness = 1
		eBB.MaxDistance = 1e5
		own(c.token, eP)
		objs.earth = eImg
		-- Sol (clarao quente) e brilho
		local sunPos = S + (side * 0.8 + V3(0, 0.35, 0) + away * 0.6).Unit * 2600
		local sP, sBB, sImg = VFXKit.billboard("UltSun", sunPos, 320, TEX.Flare or TEX.Glow, Color3.fromRGB(255, 245, 225), 6)
		sBB.MaxDistance = 1e5
		own(c.token, sP)
		local s2P, s2BB = VFXKit.billboard("UltSunGlow", sunPos, 1100, TEX.Glow, Color3.fromRGB(255, 220, 170), 2)
		s2BB.MaxDistance = 1e5
		own(c.token, s2P)
		c.data.sunPos = sunPos
		-- galaxias espirais (mesma assinatura cosmica do Tung Tung, em tons frios e distantes)
		local gal = {
			{ d = (-side + V3(0, 0.5, 0) + away * 0.3).Unit, s = 520, col = Color3.fromRGB(190, 200, 255), rot = 20 },
			{ d = (side * 0.3 + V3(0, 0.9, 0) - away * 0.2).Unit, s = 380, col = Color3.fromRGB(255, 190, 230), rot = 120 },
			{ d = (away + side * 0.6 + V3(0, 0.15, 0)).Unit, s = 300, col = Color3.fromRGB(200, 240, 255), rot = 260 },
		}
		for _, G in ipairs(gal) do
			local gP, gBB, gImg = VFXKit.billboard("UltGalaxy", S + G.d * 2700, G.s, TEX.CosmicVortexA or TEX.Glow, G.col, 1.1)
			gBB.MaxDistance = 1e5
			gImg.Rotation = G.rot
			gImg.ImageTransparency = 0.25
			own(c.token, gP)
		end
		c.data.spaceObjs = objs
	end

	-------------------------------------------------------------------------
	-- Lua de malha propria (EditableMesh): esfera com crateras esculpidas, mares escuros e bordas claras (cores por
	-- vertice). A face -Z (virada para o palco) e onde o alvo colide: no impacto os vertices dessa metade afundam em
	-- tempo real formando uma escavacao gigante e irregular (a Lua perde ~metade do volume visivel) com interior
	-- incandescente. Sem EditableMesh (dispositivo/limite): Lua de rochas como alternativa.
	-------------------------------------------------------------------------
	local AssetService = game:GetService("AssetService")
	local function hash1(x)
		local s = sin(x * 127.1) * 43758.5453
		return s - math.floor(s)
	end
	local function moonMesh(R)
		local em = AssetService:CreateEditableMesh({ FixedSize = true })
		local LAT, LON = 30, 52
		-- crateras: centro (unitario), raio angular, profundidade
		local craters = {}
		local rng = Random.new(91)
		for i = 1, 46 do
			local z = rng:NextNumber(-1, 1)
			local th = rng:NextNumber(0, math.pi * 2)
			local rr = math.sqrt(1 - z * z)
			local big = i <= 6
			craters[i] = { c = V3(cos(th) * rr, z, sin(th) * rr), r = if big then rng:NextNumber(0.28, 0.42) else rng:NextNumber(0.06, 0.18),
				d = if big then rng:NextNumber(0.025, 0.04) else rng:NextNumber(0.01, 0.03) }
		end
		local maria = {}
		for i = 1, 5 do
			local z = rng:NextNumber(-0.6, 0.9)
			local th = rng:NextNumber(0, math.pi * 2)
			local rr = math.sqrt(1 - z * z)
			maria[i] = { c = V3(cos(th) * rr, z, sin(th) * rr), r = rng:NextNumber(0.35, 0.6) }
		end
		local LIGHT = Color3.fromRGB(214, 212, 220)
		local DARK = Color3.fromRGB(104, 102, 112)
		local verts = {}
		local function shape(n)
			local h = 0
			local shade = 0
			for _, C in ipairs(craters) do
				local d = math.acos(clamp(n:Dot(C.c), -1, 1)) / C.r
				if d < 1.35 then
					if d < 1 then
						h -= C.d * (1 - d * d)
						shade -= 0.12 * (1 - d)
					else
						local rim = 1 - math.abs(d - 1.12) / 0.23
						if rim > 0 then
							h += C.d * 0.45 * rim
							shade += 0.18 * rim
						end
					end
				end
			end
			local mare = 0
			for _, Mr in ipairs(maria) do
				local d = math.acos(clamp(n:Dot(Mr.c), -1, 1)) / Mr.r
				if d < 1 then
					mare = math.max(mare, (1 - d * d))
				end
			end
			h += (hash1(n.X * 13 + n.Y * 7 + n.Z * 3) - 0.5) * 0.004
			local col = LIGHT:Lerp(DARK, clamp(mare * 0.75 - shade, 0, 1))
			return 1 + h, col
		end
		local idx = {}
		for i = 0, LAT do
			local v = i / LAT
			local phi = v * math.pi
			idx[i] = {}
			for j = 0, LON - 1 do
				local th = j / LON * math.pi * 2
				local n = V3(math.sin(phi) * cos(th), math.cos(phi), math.sin(phi) * sin(th))
				local s, col = shape(n)
				local id = em:AddVertex(n * R * s)
				local cid = em:AddColor(col, 1)
				local V = { id = id, n = n, s = s, cid = cid, col = col }
				verts[#verts + 1] = V
				idx[i][j] = V
			end
		end
		for i = 0, LAT - 1 do
			for j = 0, LON - 1 do
				local jn = (j + 1) % LON
				local a, b, c2, d2 = idx[i][j], idx[i + 1][j], idx[i + 1][jn], idx[i][jn]
				local f1 = em:AddTriangle(a.id, d2.id, c2.id)
				em:SetFaceColors(f1, { a.cid, d2.cid, c2.cid })
				local f2 = em:AddTriangle(a.id, c2.id, b.id)
				em:SetFaceColors(f2, { a.cid, c2.cid, b.cid })
			end
		end
		local mp = AssetService:CreateMeshPartAsync(Content.fromObject(em))
		mp.Anchored = true
		mp.CanCollide = false
		mp.CanQuery = false
		mp.CanTouch = false
		mp.CastShadow = false
		mp.Material = Enum.Material.Slate
		mp.Color = W
		return { em = em, part = mp, verts = verts }
	end

	local function rockDebris(c, n, M, R, col)
		local list = {}
		for i = 1, n do
			local s = R * (0.04 + rand() * 0.1)
			local p = Instance.new("Part")
			p.Size = V3(s, s * (0.6 + rand() * 0.5), s * (0.7 + rand() * 0.5))
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CastShadow = false
			p.Material = Enum.Material.Slate
			p.Color = col or Color3.fromRGB(170, 168, 176)
			p.CFrame = CF(M)
			p.Transparency = 1
			p.Parent = c.data.moon.model
			list[i] = { p = p }
		end
		return list
	end

	local function buildMoon(c)
		local M, R = c.data.M, c.data.R
		local away = c.data.away
		local model = Instance.new("Model")
		model.Name = "UltimateMoon"
		model.Parent = VFXKit.folder()
		own(c.token, model)
		local moon = { model = model, M = M, R = R, debris = {} }
		-- orientacao: -Z local aponta para o palco (face do impacto)
		moon.cf = CFrame.lookAt(M, M + away)
		local hl = Instance.new("Highlight")
		hl.FillColor = VOID
		hl.FillTransparency = 1
		hl.OutlineColor = BLOOD
		hl.OutlineTransparency = 1
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Parent = model
		moon.hl = hl
		local core = Instance.new("Part")
		core.Shape = Enum.PartType.Ball
		core.Size = V3(R * 0.7, R * 0.7, R * 0.7)
		core.Anchored = true
		core.CanCollide = false
		core.CanQuery = false
		core.CastShadow = false
		core.Material = Enum.Material.Neon
		core.Color = Color3.fromRGB(255, 170, 90)
		core.CFrame = CF(M)
		core.Transparency = 1
		core.Parent = model
		moon.core = core
		local gP, gBB, gImg = VFXKit.billboard("MoonHalo", M, R * 3, TEX.Glow, Color3.fromRGB(220, 230, 255), 1)
		gBB.MaxDistance = 1e5
		gImg.ImageTransparency = 0.7
		own(c.token, gP)
		moon.halo = gImg
		c.data.moon = moon
		task.spawn(function()
			local ok, mesh = pcall(moonMesh, R)
			if ok and mesh and model.Parent then
				mesh.part.CFrame = moon.cf
				mesh.part.Parent = model
				moon.mesh = mesh
			else
				warn("[FXUltimate] Lua de malha indisponivel, usando rochas:", mesh)
				-- alternativa: esfera lisa + manchas
				local b = Instance.new("Part")
				b.Shape = Enum.PartType.Ball
				b.Size = V3(R * 2, R * 2, R * 2)
				b.Anchored = true
				b.CanCollide = false
				b.CastShadow = false
				b.Material = Enum.Material.Slate
				b.Color = Color3.fromRGB(190, 188, 196)
				b.CFrame = moon.cf
				b.Parent = model
				moon.ball = b
			end
		end)
		return moon
	end

	-------------------------------------------------------------------------
	-- FASE 0/1: inicio, golpe, lancamento
	-------------------------------------------------------------------------
	FX["WhiteHoleMoon:start"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		c.token = token
		c.data.S, c.data.M, c.data.R = d.S, d.moon, tonumber(d.r) or 150
		c.data.away = if typeof(d.away) == "Vector3" then d.away else V3(0, 0, -1)
		c.data.target = d.target
		c.data.home = d.home
		c.data.me = isMe(d)
		c.data.char = d.char
		if typeof(c.data.S) ~= "Vector3" or typeof(c.data.M) ~= "Vector3" then
			return
		end
		task.delay((tonumber(d.lock) or 19) + 2, function()
			cleanup(token)
		end)
		-- seguranca: qualquer fim/cancelamento devolve camera, ceu e luz
		c.onEnd = function()
			spaceOff(c)
			camEnd(c)
		end
		buildMoon(c)
		if c.data.me then
			camStart(c)
			local O = overlay(c)
			-- barras de cinema entram
			every(token, 0.5, function(a)
				for _, b in ipairs(O.bars) do
					b.Size = UDim2.fromScale(1, 0.085 * ease3(a))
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
				local side = dir:Cross(V3(0, 1, 0))
				return CFrame.lookAt(mid - side * 22 - dir * 4 + V3(0, 6, 0), mid + V3(0, 3, 0))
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
				local side = dir:Cross(V3(0, 1, 0))
				return CFrame.lookAt(rp.Position - dir * 9 + side * 4 + V3(0, 3, 0), tp + V3(0, 1, 0))
			end, 9, true)
			c.data.fov = 58
		end
	end

	-- lancamento: o alvo atravessa a atmosfera (calor, nuvens, estrondo sonico), sai para o espaco e colide com a Lua
	FX["WhiteHoleMoon:launch"] = function(d, token)
		local c = castOf(token)
		local from, p1, to = d.from, d.p1, d.to
		local dur = tonumber(d.dur) or 2.8
		if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" then
			return
		end
		local low = lowQ()
		local me = c.data.me
		-- golpe: clarao, onda, chao rachando
		VFXKit.impact(from, W, 3)
		VFXKit.shockRing(from, 26, W, 0.5)
		VFXKit.shockRing(from + V3(0, 1, 0), 18, GOLD, 0.4, CFrame.Angles(rad(80), 0, 0))
		if near(from, 220) then
			VFXKit.screenFlash(W, if me then 0.6 else 0.3, 0.3)
		end
		shake(from, 2.4)
		sfx(BOOM, from, 1, 0.7)
		sfx(HIT, from, 1, 0.6)
		if me then
			VFXKit.hitStop(0.16)
		end
		local function at(a)
			local e = a ^ 1.55
			local q0 = from:Lerp(p1, e)
			local q1 = p1:Lerp(to, e)
			return q0:Lerp(q1, e)
		end
		-- rastro do alvo: fita branca + plasma de reentrada (laranja) que aparece ao cruzar a atmosfera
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
		tr.Lifetime = 0.6
		tr.FaceCamera = true
		tr.Color = ColorSequence.new(W, CYAN)
		tr.Transparency = ns(0.1, 1)
		tr.Parent = host
		local plasma = emitter(host, {
			Texture = TEX.AuraFlame or TEX.Glow, Color = ColorSequence.new(Color3.fromRGB(255, 240, 200), Color3.fromRGB(255, 120, 40)),
			Size = ns(9, 4, 0), Transparency = ns(0.1, 1), Lifetime = NumberRange.new(0.2, 0.35), Speed = NumberRange.new(2, 6), Rate = 0,
			LightEmission = 1, Rotation = NumberRange.new(0, 360),
		})
		if TEX.AuraFlame then
			plasma.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
			plasma.FlipbookMode = Enum.ParticleFlipbookMode.Loop
			plasma.FlipbookFramerate = NumberRange.new(24, 30)
		end
		local L = light(host, Color3.fromRGB(255, 200, 140), 40, 0)
		local crossed = false
		local cloudDone = false
		every(token, dur, function(a)
			local p = at(a)
			host.CFrame = CF(p)
			local alt = p.Y - from.Y
			local heat = clamp((alt - 250) / 300, 0, 1) * (1 - clamp((alt - 1000) / 300, 0, 1))
			plasma.Rate = (if low then 30 else 70) * heat
			L.Brightness = 6 * heat
			if not cloudDone and alt > 350 then
				cloudDone = true
				-- passa pelas nuvens: anel de vapor e estrondo
				VFXKit.shockRing(p, 60, W, 0.6)
				local ch = own(token, part({ Transparency = 1, Size = V3(120, 20, 120), CFrame = CF(p) }))
				local cl = emitter(ch, {
					Texture = TEX.Smoke, Color = ColorSequence.new(W, Color3.fromRGB(220, 225, 235)), Size = ns(30, 70), Transparency = ns(0.35, 1),
					Lifetime = NumberRange.new(1.2, 1.8), Speed = NumberRange.new(30, 60), SpreadAngle = Vector2.new(180, 20), Drag = 1.5,
					LightEmission = 0.1, LightInfluence = 0.8, Rotation = NumberRange.new(0, 360), Shape = Enum.ParticleEmitterShape.Box,
				})
				cl:Emit(if low then 10 else 24)
				sfx(BOOM, p, 0.8, 0.5)
			end
			if me and not crossed and (alt > 900 or a > 0.62) then
				crossed = true
				flashTo(c, W, 0.85, 0.08, 0.06, 0.4)
				task.delay(0.1, function()
					spaceOn(c)
					buildSpace(c)
				end)
			end
		end)
		if me then
			-- camera persegue o alvo; no fim mostra a Lua crescendo atras dele
			camShot(c, function()
				local tp = modelPos(c.data.target)
				if not tp then
					return nil
				end
				local M = c.data.M
				local toM = (M - tp)
				local k = clamp(1 - toM.Magnitude / 1400, 0, 1)
				local back = (tp - from)
				back = if back.Magnitude > 1 then back.Unit else V3(0, 1, 0)
				local side = back:Cross(V3(0, 1, 0))
				side = if side.Magnitude > 0.05 then side.Unit else V3(1, 0, 0)
				local camP = tp - back * (30 + 30 * k) + side * 10 + V3(0, 8, 0)
				local look = tp:Lerp(M, 0.35 * k)
				return CFrame.lookAt(camP, look)
			end, 8)
			c.data.fov = 78
			VFXKit.speedLines(W, dur, 0.9)
		end
	end

	-- colisao com a Lua: a metade virada para o palco afunda numa escavacao gigante (malha deformada em tempo real),
	-- interior incandescente, rochas arrancadas flutuando, ondas de choque e poeira lunar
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
			local MOLT = Color3.fromRGB(255, 130, 50)
			local ROCK = Color3.fromRGB(70, 60, 64)
			local plan = {}
			for _, V in ipairs(mesh.verts) do
				local sd = V.n:Dot(dl)
				local cut = -0.04 + (hash1(V.n.X * 31 + V.n.Z * 17) - 0.5) * 0.22
				if sd > cut then
					local f = smooth((sd - cut) / 0.5)
					local depth = 0.3 + 0.2 * hash1(V.n.Y * 23 + V.n.X * 5) + 0.12 * sin(V.n.X * 9) * sin(V.n.Z * 7)
					plan[#plan + 1] = { V = V, to = V.s + (depth - V.s) * f, f = f }
				end
			end
			local em = mesh.em
			every(token, 0.75, function(a)
				local e = ease3(a)
				for _, P in ipairs(plan) do
					local s = P.V.s + (P.to - P.V.s) * e
					em:SetPosition(P.V.id, P.V.n * R * s)
				end
			end, function()
				for _, P in ipairs(plan) do
					P.V.s = P.to
					em:SetColor(P.V.cid, ROCK:Lerp(MOLT, clamp((P.f - 0.45) / 0.55, 0, 1)))
				end
			end)
		end
		-- nucleo incandescente aparece no fundo da escavacao
		moon.core.Transparency = 0.1
		moon.core.Size = V3(R * 0.55, R * 0.55, R * 0.55)
		every(token, 1.8, function(a)
			moon.core.Color = Color3.fromRGB(255, 250, 230):Lerp(Color3.fromRGB(255, 110, 40), a)
		end)
		-- rochas arrancadas que ficam flutuando (gravidade baixa, sem queda)
		local deb = rockDebris(c, if low then 14 else 34, M, R)
		for _, D in ipairs(deb) do
			local dir = (dI + V3(rand() - 0.5, rand() - 0.5, rand() - 0.5) * 1.3).Unit
			local p0 = M + dir * R * (0.8 + rand() * 0.2)
			local v = (dir + dI * 0.6).Unit * R * (0.4 + rand() * 0.9)
			local spin = V3(rand() - 0.5, rand() - 0.5, rand() - 0.5) * 1.4
			D.p.Transparency = 0
			D.drift = true
			every(token, 30, function(_, _, t)
				if D.override then
					return
				end
				local e = 1 - math.exp(-t * 1.1)
				D.p.CFrame = CF(p0 + v * e * 2) * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
			end)
			moon.debris[#moon.debris + 1] = D
		end
		-- explosao do impacto
		VFXKit.impact(pos, W, 4)
		local fP, fBB, fImg = VFXKit.billboard("MoonImpact", pos, 10, TEX.Flare or TEX.Glow, W, 6)
		fBB.MaxDistance = 1e5
		VFXKit.animate(fP, 1.2, function(k)
			local s = R * 2.6 * ease3(math.min(1, k / 0.3))
			fBB.Size = UDim2.fromScale(s, s)
			fImg.ImageTransparency = k ^ 1.4
		end)
		for i = 1, 3 do
			task.delay((i - 1) * 0.08, function()
				local ring = VFXKit.part("MoonShock", V3(1, 1, 1), CF(pos))
				ring.Shape = Enum.PartType.Ball
				ring.Material = Enum.Material.ForceField
				ring.Color = if i == 2 then GOLD else W
				ring.Parent = VFXKit.folder()
				VFXKit.animate(ring, 1.2, function(k)
					local dd2 = R * (1 + i * 0.7) * ease3(k)
					ring.Size = V3(dd2, dd2, dd2)
					ring.Transparency = 0.2 + 0.8 * k
				end)
			end)
		end
		local dh = own(token, part({ Transparency = 1, Size = V3(R * 0.5, R * 0.5, R * 0.5), CFrame = CFrame.lookAt(pos, pos + dI) }))
		local dust = emitter(dh, {
			Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(230, 226, 220), Color3.fromRGB(140, 136, 140)), Size = ns(20, 60),
			Transparency = ns(0.3, 1), Lifetime = NumberRange.new(2.5, 3.5), Speed = NumberRange.new(R * 0.4, R * 0.9), Drag = 0.8,
			SpreadAngle = Vector2.new(70, 70), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-20, 20),
			LightEmission = 0.2, LightInfluence = 0.5, EmissionDirection = Enum.NormalId.Front,
		})
		dust:Emit(if low then 12 else 30)
		local sp = emitter(dh, {
			Texture = TEX.Spark or TEX.Glow, Color = ColorSequence.new(W, Color3.fromRGB(255, 170, 90)), Size = ns(3, 0.4), LightEmission = 1,
			Brightness = 4, Lifetime = NumberRange.new(1, 2), Speed = NumberRange.new(R * 0.8, R * 1.8), SpreadAngle = Vector2.new(80, 80),
			EmissionDirection = Enum.NormalId.Front,
		})
		sp:Emit(if low then 30 else 80)
		sfx(BOOM, pos, 1, 0.35)
		sfx(BOOM, pos, 1, 0.5)
		if me then
			-- garante o ceu do espaco mesmo se o alvo nao chegou a cruzar a atmosfera
			spaceOn(c)
			buildSpace(c)
			local away = c.data.away
			local side = away:Cross(V3(0, 1, 0)).Unit
			local camP = M - away * (R * 3.6) - side * (R * 1.6) + V3(0, R * 0.5, 0)
			camShot(c, function()
				return CFrame.lookAt(camP, M:Lerp(pos, 0.4))
			end, 3, true)
			c.data.fov = 60
			flashTo(c, W, 0.9, 0.04, 0.05, 0.5)
			camKick(c, 6)
		end
	end

	-------------------------------------------------------------------------
	-- FASE 2: de volta a Terra, preparacao e salto
	-------------------------------------------------------------------------
	FX["WhiteHoleMoon:camBack"] = function(d, token)
		local c = castOf(token)
		local pos = d.pos
		if c.data.me then
			flashTo(c, Color3.new(0, 0, 0), 1, 0.12, 0.08, 0.3)
			task.delay(0.15, function()
				spaceOff(c)
				local ch = c.data.char
				camShot(c, function()
					local rp = rootOf(ch)
					if not rp then
						return nil
					end
					local away = c.data.away
					local side = away:Cross(V3(0, 1, 0))
					return CFrame.lookAt(rp.Position + away * 9 - side * 7 + V3(0, -0.5, 0), rp.Position + V3(0, 2.5, 0))
				end, 10, true)
				c.data.fov = 55
			end)
		end
		-- energia comprimindo no chao (preparacao)
		local rp = rootOf(c.data.char)
		if rp then
			local g = rp.Position - V3(0, 2.8, 0)
			local h = own(token, part({ Transparency = 1, Size = V3(16, 1, 16), CFrame = CF(g) }))
			local inn = emitter(h, {
				Texture = TEX.Glow, Color = ColorSequence.new(W, GOLD), Size = ns(0.6, 0.1), LightEmission = 1, Brightness = 4, Rate = 60,
				Lifetime = NumberRange.new(0.3, 0.45), Speed = NumberRange.new(-30, -20), Shape = Enum.ParticleEmitterShape.Disc,
				ShapeInOut = Enum.ParticleEmitterShapeInOut.InAndOut,
			})
			task.delay(0.6, function()
				inn.Rate = 0
			end)
			VFXKit.shockRing(g + V3(0, 0.3, 0), 8, GOLD, 0.5)
			sfx(WHOOSH, g, 0.7, 0.4)
		end
	end

	FX["WhiteHoleMoon:leap"] = function(d, token)
		local c = castOf(token)
		local from, to = d.from, d.to
		local dur = tonumber(d.dur) or 2.3
		if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" then
			return
		end
		local low = lowQ()
		local me = c.data.me
		-- reacao no ponto de partida: cratera de pressao, rochas temporarias, onda, poeira e clarao
		local g = from - V3(0, 2.8, 0)
		VFXKit.impact(g + V3(0, 2, 0), W, 3.2)
		VFXKit.shockRing(g + V3(0, 0.4, 0), 40, W, 0.6)
		VFXKit.shockRing(g + V3(0, 0.6, 0), 26, GOLD, 0.5)
		VFXKit.groundCrack(g + V3(0, 0.5, 0), 18, Color3.fromRGB(255, 230, 180), 2.5)
		local h = own(token, part({ Transparency = 1, Size = V3(6, 1, 6), CFrame = CF(g + V3(0, 1, 0)) }))
		local du = emitter(h, {
			Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(235, 225, 210), Color3.fromRGB(150, 140, 130)), Size = ns(6, 16),
			Transparency = ns(0.3, 1), Lifetime = NumberRange.new(1.2, 1.8), Speed = NumberRange.new(30, 50), Drag = 2,
			SpreadAngle = Vector2.new(10, 180), EmissionDirection = Enum.NormalId.Right, Rotation = NumberRange.new(0, 360),
			LightEmission = 0.1, LightInfluence = 0.6,
		})
		du:Emit(if low then 10 else 26)
		for _ = 1, (if low then 6 else 14) do
			local s = 0.8 + rand() * 1.6
			local rock = own(token, part({ Size = V3(s, s * 0.8, s), Color = Color3.fromRGB(110, 100, 92), Material = Enum.Material.Slate }))
			rock.Material = Enum.Material.Slate
			local v = V3(rand() - 0.5, 1.4 + rand(), rand() - 0.5).Unit * (30 + rand() * 30)
			local spin = V3(rand() * 6, rand() * 6, rand() * 6)
			every(token, 1.8, function(a, _, t)
				rock.CFrame = CF(g + V3(0, 1, 0) + v * t + V3(0, -30 * t * t, 0)) * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
				rock.Transparency = clamp((a - 0.8) / 0.2, 0, 1)
			end)
		end
		if near(g, 220) then
			VFXKit.screenFlash(W, if me then 0.5 else 0.25, 0.3)
		end
		shake(g, 2.6)
		sfx(BOOM, g, 1, 0.55)
		-- rastro do personagem
		local ch = c.data.char
		local rp = rootOf(ch)
		local tr
		if rp then
			local a0 = Instance.new("Attachment")
			a0.Position = V3(0, 2.5, 0)
			a0.Parent = rp
			local a1 = Instance.new("Attachment")
			a1.Position = V3(0, -2.5, 0)
			a1.Parent = rp
			tr = Instance.new("Trail")
			tr.Attachment0, tr.Attachment1 = a0, a1
			tr.Texture = TEX.Trail
			tr.LightEmission = 1
			tr.Brightness = 3
			tr.Lifetime = 0.5
			tr.FaceCamera = true
			tr.Color = ColorSequence.new(W, GOLD)
			tr.Transparency = ns(0.1, 1)
			tr.Parent = rp
			own(token, a0)
			own(token, a1)
			own(token, tr)
		end
		local crossed = false
		every(token, dur, function(a)
			local rpp = rootOf(ch)
			if not rpp then
				return
			end
			local alt = rpp.Position.Y - from.Y
			if not crossed and alt > 600 then
				crossed = true
				VFXKit.shockRing(rpp.Position, 50, W, 0.5)
				sfx(BOOM, rpp.Position, 0.7, 0.6)
				if me then
					flashTo(c, W, 0.85, 0.06, 0.05, 0.45)
					task.delay(0.08, function()
						spaceOn(c)
						buildSpace(c)
					end)
				end
			end
		end)
		if me then
			-- 1) olhando de baixo o salto; 2) persegue o personagem subindo
			local t0 = os.clock()
			camShot(c, function()
				local rpp = rootOf(ch)
				if not rpp then
					return nil
				end
				local t = os.clock() - t0
				local away = c.data.away
				local side = away:Cross(V3(0, 1, 0))
				if t < 0.45 then
					return CFrame.lookAt(g + away * 14 - side * 10 + V3(0, 2, 0), rpp.Position + V3(0, 4, 0))
				end
				local vel = (to - rpp.Position)
				local dirv = if vel.Magnitude > 1 then vel.Unit else away
				return CFrame.lookAt(rpp.Position - dirv * 26 + side * 8 + V3(0, 4, 0), rpp.Position + dirv * 40)
			end, 7, true)
			c.data.fov = 80
			VFXKit.speedLines(W, dur, 0.9)
		end
	end

	-------------------------------------------------------------------------
	-- FASE 3: encontro diante da Lua partida; mao erguida com energia escura
	-------------------------------------------------------------------------
	FX["WhiteHoleMoon:arrive"] = function(d, token)
		local c = castOf(token)
		if c.data.me then
			spaceOn(c)
			buildSpace(c)
			local ch = c.data.char
			local M, R = c.data.M, c.data.R
			camShot(c, function()
				local rpp = rootOf(ch)
				if not rpp then
					return nil
				end
				local away = c.data.away
				local side = away:Cross(V3(0, 1, 0))
				-- composicao: personagem em primeiro plano (direita), alvo no meio, Lua partida ao fundo
				return CFrame.lookAt(rpp.Position - away * 34 + side * 18 + V3(0, 6, 0), rpp.Position:Lerp(M, 0.35))
			end, 4, true)
			c.data.fov = 66
		end
		local rp = rootOf(c.data.char)
		if rp then
			VFXKit.shockRing(rp.Position, 30, W, 0.5)
			VFXKit.impact(rp.Position, W, 1.5)
			sfx(WHOOSH, rp.Position, 0.8, 0.8)
		end
	end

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
		-- energia escura concentrando na mao livre: nucleo negro, chamas preto-avermelhadas e fitas que vao para a Lua
		local hp = handPos(c) or V3()
		local h = own(token, part({ Transparency = 1, Size = V3(1, 1, 1), CFrame = CF(hp) }))
		local blk = emitter(h, {
			Texture = TEX.AuraFlame or TEX.Smoke, Color = ColorSequence.new(VOID, Color3.fromRGB(60, 6, 14)), Size = ns(2.2, 3.2, 0.5),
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
		local orbP, orbBB, orbImg = VFXKit.billboard("DarkCore", hp, 3, TEX.CosmicVoid or TEX.Glow, W, 1)
		own(token, orbP)
		local L = light(h, BLOOD, 18, 2)
		c.data.darkHand = { h = h, blk = blk, red = red, orb = orbP, orbBB = orbBB, L = L }
		every(token, 9, function(_, _, t)
			local p = handPos(c)
			if p then
				h.CFrame = CF(p)
				orbP.CFrame = CF(p)
			end
			local pulse = 1 + 0.15 * sin(t * 9)
			orbBB.Size = UDim2.fromScale(2.6 * pulse * (c.data.handScale or 1), 2.6 * pulse * (c.data.handScale or 1))
		end)
		if c.data.me then
			-- close na mao
			local ch = c.data.char
			camShot(c, function()
				local p = handPos(c)
				local rpp = rootOf(ch)
				if not p or not rpp then
					return nil
				end
				local away = c.data.away
				local side = away:Cross(V3(0, 1, 0))
				return CFrame.lookAt(p - away * 9 + side * 6 + V3(0, 1, 0), p:Lerp(c.data.M, 0.04))
			end, 5)
			c.data.fov = 50
		end
		sfx(WHOOSH, hp, 0.6, 0.4)
	end

	-------------------------------------------------------------------------
	-- FASE 4: a Lua escurece (preto e vermelho), explode e a explosao e absorvida
	-------------------------------------------------------------------------
	FX["WhiteHoleMoon:dark"] = function(d, token)
		local c = castOf(token)
		local moon = c.data.moon
		local dur = tonumber(d.dur) or 2.3
		if not moon then
			return
		end
		local low = lowQ()
		local M, R = moon.M, moon.R
		-- fitas escuras saindo da mao e indo ate a Lua
		local tend = {}
		for i = 1, (if low then 3 else 6) do
			local p = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2) }))
			local a0 = Instance.new("Attachment")
			a0.Position = V3(0, 1.4, 0)
			a0.Parent = p
			local a1 = Instance.new("Attachment")
			a1.Position = V3(0, -1.4, 0)
			a1.Parent = p
			local tr = Instance.new("Trail")
			tr.Attachment0, tr.Attachment1 = a0, a1
			tr.Texture = TEX.Trail
			tr.LightEmission = if i % 2 == 0 then 0.8 else 0
			tr.Brightness = 2
			tr.Lifetime = 0.5
			tr.FaceCamera = true
			tr.Color = if i % 2 == 0 then ColorSequence.new(Color3.fromRGB(255, 60, 70), BLOOD) else ColorSequence.new(VOID, Color3.fromRGB(50, 0, 10))
			tr.Transparency = ns(0.15, 1)
			tr.WidthScale = ns(1, 0.2)
			tr.Parent = p
			tend[i] = { p = p, ph = rand() * 6, sp = 0.6 + rand() * 0.4, off = V3(rand() - 0.5, rand() - 0.5, rand() - 0.5) * R * 0.6 }
		end
		every(token, dur, function(a, _, t)
			local hp = handPos(c) or M
			for _, T in ipairs(tend) do
				local k = (T.ph + t * T.sp) % 1
				local tgt = M + T.off
				local mid = hp:Lerp(tgt, 0.5) + V3(sin(t * 3 + T.ph) * 30, cos(t * 2 + T.ph) * 30, 0)
				local q0 = hp:Lerp(mid, k)
				local q1 = mid:Lerp(tgt, k)
				T.p.CFrame = CF(q0:Lerp(q1, k))
			end
			-- a Lua escurece de forma gradual: cor das rochas, nucleo vermelho, contorno de sangue
			local e = smooth(a)
			local body = (moon.mesh and moon.mesh.part) or moon.ball
			if body then
				body.Color = W:Lerp(Color3.fromRGB(56, 18, 24), e)
			end
			for _, D in ipairs(moon.debris) do
				D.p.Color = Color3.fromRGB(170, 168, 176):Lerp(Color3.fromRGB(30, 10, 14), e)
			end
			moon.core.Color = Color3.fromRGB(255, 120, 40):Lerp(BLOOD, e)
			moon.hl.FillTransparency = 1 - 0.55 * e
			moon.hl.OutlineTransparency = 1 - 0.9 * e
			moon.halo.ImageColor3 = Color3.fromRGB(220, 230, 255):Lerp(Color3.fromRGB(180, 10, 30), e)
			moon.halo.ImageTransparency = 0.6 - 0.25 * e
		end)
		-- chamas negras/vermelhas brotando da superficie
		local fh = own(token, part({ Transparency = 1, Size = V3(R * 2, R * 2, R * 2), CFrame = CF(M) }))
		local fl = emitter(fh, {
			Texture = TEX.AuraFlame or TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(255, 50, 60), Color3.fromRGB(40, 0, 8)),
			Size = ns(R * 0.25, R * 0.4, 0), Transparency = ns(0.2, 0.5, 1), Lifetime = NumberRange.new(0.8, 1.3), Speed = NumberRange.new(10, 30),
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
			local t0 = os.clock()
			camShot(c, function()
				local rpp = rootOf(ch)
				if not rpp then
					return nil
				end
				local t = os.clock() - t0
				local away = c.data.away
				local side = away:Cross(V3(0, 1, 0))
				-- recua devagar do ombro do personagem ate enquadrar a Lua inteira escurecendo
				local k = smooth(t / dur)
				local p = rpp.Position - away * (14 + 60 * k) + side * (8 + 30 * k) + V3(0, 4 + 20 * k, 0)
				return CFrame.lookAt(p, rpp.Position:Lerp(M, 0.5 + 0.3 * k))
			end, 4)
			c.data.fov = 64
		end
		sfx(WHOOSH, M, 1, 0.3)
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
		-- a Lua inteira se despedaca: a malha some sob o clarao e centenas de rochas incandescentes voam
		local body = (moon.mesh and moon.mesh.part) or moon.ball
		if body then
			every(token, 0.15, function(a)
				body.Transparency = a
			end)
		end
		local more = rockDebris(c, if low then 20 else 46, M, R, Color3.fromRGB(40, 14, 18))
		for _, D in ipairs(more) do
			local dir = V3(rand() - 0.5, rand() - 0.5, rand() - 0.5).Unit
			D.p.CFrame = CF(M + dir * R * (0.3 + rand() * 0.6))
			D.p.Transparency = 0
			moon.debris[#moon.debris + 1] = D
		end
		for _, D in ipairs(moon.debris) do
			D.override = true
			local p0 = D.p.CFrame
			local v = ((D.p.Position - M).Unit + V3(rand() - 0.5, rand() - 0.5, rand() - 0.5) * 0.4).Unit * R * (1.2 + rand())
			every(token, 0.6, function(a, _, t)
				if D.absorb then
					return
				end
				D.p.CFrame = (p0 + v * ease3(a)) * CFrame.Angles(t * 3, t * 2, 0)
				D.p.Material = Enum.Material.Neon
				D.p.Color = Color3.fromRGB(40, 12, 16):Lerp(Color3.fromRGB(255, 70, 70), a * 0.7)
			end)
		end
		moon.core.Color = W
		local fP, fBB, fImg = VFXKit.billboard("MoonBlast", M, 10, TEX.Glow, Color3.fromRGB(255, 90, 90), 5)
		fBB.MaxDistance = 1e5
		VFXKit.animate(fP, 0.7, function(k)
			local s = R * 6 * ease3(k)
			fBB.Size = UDim2.fromScale(s, s)
			fImg.ImageTransparency = 0.1 + 0.6 * k
		end)
		local ring = VFXKit.part("MoonBlastShell", V3(1, 1, 1), CF(M))
		ring.Shape = Enum.PartType.Ball
		ring.Material = Enum.Material.ForceField
		ring.Color = BLOOD
		ring.Parent = VFXKit.folder()
		VFXKit.animate(ring, 0.6, function(k)
			local dd = R * 5 * ease3(k)
			ring.Size = V3(dd, dd, dd)
			ring.Transparency = 0.1 + 0.7 * k
		end)
		if c.data.me then
			flashTo(c, Color3.fromRGB(255, 220, 220), 0.7, 0.03, 0.05, 0.35)
			camKick(c, 8)
			local away = c.data.away
			local side = away:Cross(V3(0, 1, 0))
			local camP = M - away * (R * 5.2) - side * (R * 1.2) + V3(0, R * 0.8, 0)
			camShot(c, function()
				return CFrame.lookAt(camP, M)
			end, 2.5)
			c.data.fov = 70
		end
		sfx(BOOM, M, 1, 0.3)
		sfx(BOOM, M, 1, 0.45)
	end

	FX["WhiteHoleMoon:absorb"] = function(d, token)
		local c = castOf(token)
		local moon = c.data.moon
		if not moon then
			return
		end
		local dur = tonumber(d.dur) or 0.6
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
			local s = R * 0.7 * (1 - a * a) + 2
			moon.core.Size = V3(s, s, s)
		end)
		local sh = own(token, part({ Transparency = 1, Size = V3(R * 6, R * 6, R * 6), CFrame = CF(M) }))
		local streak = emitter(sh, {
			Texture = TEX.Line or TEX.Spark, Color = ColorSequence.new(W, Color3.fromRGB(255, 120, 130)), Size = ns(3, 1),
			Lifetime = NumberRange.new(0.3, 0.4), Speed = NumberRange.new(-R * 9, -R * 7), LightEmission = 1, Brightness = 4,
			Shape = Enum.ParticleEmitterShape.Sphere, ShapeInOut = Enum.ParticleEmitterShapeInOut.InAndOut,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, Orientation = Enum.ParticleOrientation.VelocityParallel,
			Squash = NumberSequence.new(-4), Rate = if low then 60 else 160,
		})
		task.delay(dur, function()
			streak.Rate = 0
		end)
		if c.data.me then
			flashTo(c, Color3.new(0, 0, 0), 0.55, dur * 0.8, 0.05, 0.2)
			c.data.fov = 60
		end
		moon.hl.FillTransparency = 1
		moon.hl.OutlineTransparency = 1
		moon.halo.ImageTransparency = 1
		sfx(WHOOSH, M, 1, 0.25)
	end

	-------------------------------------------------------------------------
	-- FASE 5: o buraco branco (nucleo, aneis de fotons, disco de ejecao girando, jatos, campo de rotacao, lente)
	-------------------------------------------------------------------------
	FX["WhiteHoleMoon:hole"] = function(d, token)
		local c = castOf(token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local grow = tonumber(d.grow) or 1
		local low = lowQ()
		local R = c.data.R or 150
		local away = c.data.away
		local side = away:Cross(V3(0, 1, 0)).Unit
		local WH = { pos = pos, scale = 0, collapse = 0 }
		c.data.wh = WH
		-- nucleo e camadas de lente
		local core = own(token, part({ Shape = Enum.PartType.Ball, Size = V3(1, 1, 1), CFrame = CF(pos), Color = W }))
		core.Material = Enum.Material.Neon
		local lens = {}
		for i = 1, 3 do
			local l = own(token, part({ Shape = Enum.PartType.Ball, Size = V3(1, 1, 1), CFrame = CF(pos), Color = if i == 2 then CYAN else W }))
			l.Material = Enum.Material.ForceField
			lens[i] = l
		end
		local glows = {}
		for i, G in ipairs({ { c = W, s = 1.5, b = 4 }, { c = Color3.fromRGB(200, 230, 255), s = 2.6, b = 1.8 }, { c = GOLD, s = 4, b = 0.8 } }) do
			local gP, gBB, gImg = VFXKit.billboard("WhiteHoleGlow", pos, 4, TEX.Glow, G.c, G.b)
			gBB.MaxDistance = 1e5
			own(token, gP)
			glows[i] = { bb = gBB, img = gImg, s = G.s }
		end
		-- discos de ejecao (espiral invertida: o buraco branco EXPULSA luz) em dois planos inclinados
		local disks = {}
		local diskSpec = {
			{ tex = TEX.CosmicVortexA, col = Color3.fromRGB(235, 245, 255), d = R * 4.2, sp = 24, tilt = CFrame.Angles(rad(72), 0, rad(8)), off = 0 },
			{ tex = TEX.CosmicVortexB, col = Color3.fromRGB(255, 240, 210), d = R * 4.8, sp = -40, tilt = CFrame.Angles(rad(72), 0, rad(8)), off = 0.4 },
			{ tex = TEX.CosmicVortexA, col = Color3.fromRGB(190, 220, 255), d = R * 3.2, sp = 55, tilt = CFrame.Angles(rad(20), rad(35), 0), off = 0 },
		}
		for i, DS in ipairs(diskSpec) do
			if low and i == 3 then
				break
			end
			local p, labels = VFXKit.plane("WhiteHoleDisk", CF(pos), Vector2.new(1, 1), DS.tex or TEX.Ring, DS.col, 1.7)
			own(token, p)
			disks[i] = { p = p, l = labels, DS = DS }
		end
		-- aneis de fotons (finos, brilhantes) e campo de rotacao (aneis largos e fracos)
		local rings = {}
		for i = 1, (if low then 3 else 5) do
			local p, labels = VFXKit.plane("WhiteHoleRing", CF(pos), Vector2.new(1, 1), TEX.Ring, if i % 2 == 0 then GOLD else W, 3)
			own(token, p)
			rings[i] = { p = p, l = labels, r = R * (0.55 + i * 0.35), tilt = CFrame.Angles(rad(60 + i * 12), rad(i * 37), 0), sp = (if i % 2 == 0 then -1 else 1) * (0.6 + i * 0.2) }
		end
		-- jatos polares
		local host = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CFrame.identity }))
		local jets = {}
		for i, sgn in ipairs({ 1, -1 }) do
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
			bm.Color = ColorSequence.new(W, CYAN)
			bm.Transparency = ns(0.05)
			bm.Parent = host
			jets[i] = { b = bm, a0 = a0, a1 = a1, s = sgn }
		end
		-- luz expulsa em fluxo (particulas saindo) e estrelas sendo arrastadas pela rotacao
		local oh = own(token, part({ Transparency = 1, Size = V3(R * 0.4, R * 0.4, R * 0.4), CFrame = CF(pos) }))
		local out = emitter(oh, {
			Texture = TEX.Glow, Color = ColorSequence.new(W, CYAN, GOLD), Size = ns(5, 1), LightEmission = 1, Brightness = 4,
			Lifetime = NumberRange.new(1.2, 2), Speed = NumberRange.new(R * 0.8, R * 1.6), SpreadAngle = Vector2.new(180, 180),
			Rate = 0, Shape = Enum.ParticleEmitterShape.Sphere,
		})
		local axis = (V3(0, 1, 0) + side * 0.15).Unit
		every(token, 6.5, function(a, dt, t)
			local g = ease3(clamp(t / grow, 0, 1))
			local col = WH.collapse
			local sc = g * (1 - col)
			WH.scale = sc
			local pulse = 1 + 0.06 * sin(t * 7) + 0.03 * sin(t * 19)
			local cs = R * 0.5 * sc * pulse + 0.1
			core.Size = V3(cs, cs, cs)
			for i, l in ipairs(lens) do
				local ls = cs * (1.25 + i * 0.35)
				l.Size = V3(ls, ls, ls)
				l.CFrame = CF(pos) * CFrame.Angles(t * 0.3 * i, t * 0.5, 0)
				l.Transparency = 0.45 + i * 0.12
			end
			for _, G in ipairs(glows) do
				local s = R * G.s * sc * pulse + 0.1
				G.bb.Size = UDim2.fromScale(s, s)
			end
			for _, D in ipairs(disks) do
				local dd = D.DS.d * sc
				D.p.Size = V3(dd, 0.05, dd)
				D.p.CFrame = CF(pos) * D.DS.tilt * CFrame.Angles(0, t * rad(D.DS.sp) * (1 + 2 * col), 0)
				for _, im in ipairs(D.l) do
					im.ImageTransparency = 0.05 + 0.3 * D.DS.off
				end
			end
			for _, RG in ipairs(rings) do
				local rr = RG.r * 2 * sc
				RG.p.Size = V3(rr, 0.05, rr)
				RG.p.CFrame = CF(pos) * RG.tilt * CFrame.Angles(0, t * RG.sp * (1 + 3 * col), 0)
			end
			for _, J in ipairs(jets) do
				J.a0.Position = pos
				J.a1.Position = pos + axis * J.s * R * 5.5 * sc
				J.b.Width0 = R * 0.45 * sc * pulse + 0.05
				J.b.Width1 = R * 0.08 * sc + 0.05
			end
			out.Rate = (if low then 25 else 70) * sc
		end)
		if c.data.me then
			flashTo(c, W, 1, 0.05, 0.1, 0.8)
			camKick(c, 5)
			local t0 = os.clock()
			camShot(c, function()
				-- plano colossal: o buraco branco inteiro, girando a camera devagar em volta
				local t = os.clock() - t0
				local ang = 0.25 + t * 0.08
				local camP = pos - (away * cos(ang) + side * sin(ang)) * R * 6.2 + V3(0, R * 1.1, 0)
				return CFrame.lookAt(camP, pos)
			end, 2.2, true)
			c.data.fov = 72
		end
		sfx(BOOM, pos, 1, 0.25)
		sfx(WHOOSH, pos, 1, 0.3)
	end

	-- FASE 5b: o alvo e puxado e fica preso na rotacao (a camera mostra o alvo orbitando)
	FX["WhiteHoleMoon:pull"] = function(d, token)
		local c = castOf(token)
		local WH = c.data.wh
		if not WH then
			return
		end
		local low = lowQ()
		-- rastro de luz no alvo enquanto orbita
		local tp = modelPos(c.data.target)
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
		tr.Lifetime = 0.8
		tr.FaceCamera = true
		tr.Color = ColorSequence.new(W, CYAN)
		tr.Transparency = ns(0.1, 1)
		tr.Parent = trH
		every(token, 3.0, function()
			local p = modelPos(c.data.target)
			if p then
				trH.CFrame = CF(p)
			end
		end)
		if c.data.me then
			local ch = c.data.char
			local away = c.data.away
			local side = away:Cross(V3(0, 1, 0)).Unit
			local R = c.data.R
			camShot(c, function()
				local p = modelPos(c.data.target) or WH.pos
				-- personagem em silhueta no primeiro plano, alvo girando preso, buraco branco atras
				local rpp = rootOf(ch)
				local base = if rpp then rpp.Position else WH.pos - away * R * 2
				local camP = base - away * 30 + side * 14 + V3(0, 8, 0)
				return CFrame.lookAt(camP, p:Lerp(WH.pos, 0.35))
			end, 3.5, true)
			c.data.fov = 68
		end
		sfx(WHOOSH, WH.pos, 1, 0.4)
	end

	-------------------------------------------------------------------------
	-- FASE 6: a mao se fecha -> colapso -> explosao colossal (preparacao, apice, dissipacao)
	-------------------------------------------------------------------------
	FX["WhiteHoleMoon:collapse"] = function(d, token)
		local c = castOf(token)
		local WH = c.data.wh
		local dur = tonumber(d.dur) or 0.4
		if not WH then
			return
		end
		every(token, dur, function(a)
			WH.collapse = a * a
			c.data.handScale = 1 + 2 * a
		end)
		local DH = c.data.darkHand
		if DH then
			-- a mao esmaga a energia escura
			VFXKit.impact(DH.h.Position, BLOOD, 1.2)
			DH.blk.Rate = 0
			DH.red.Rate = 0
		end
		if c.data.me then
			local ch = c.data.char
			camShot(c, function()
				local p = handPos(c)
				if not p then
					return nil
				end
				local away = c.data.away
				local side = away:Cross(V3(0, 1, 0))
				return CFrame.lookAt(p - away * 6 + side * 4, p:Lerp(WH.pos, 0.02))
			end, 12, true)
			c.data.fov = 45
			flashTo(c, Color3.new(0, 0, 0), 0.6, dur * 0.9, 0.05, 0.1)
		end
		sfx(SWING, WH.pos, 1, 0.5)
	end

	FX["WhiteHoleMoon:blast"] = function(d, token)
		local c = castOf(token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local low = lowQ()
		local R = c.data.R or 150
		local me = c.data.me
		local WH = c.data.wh
		if WH then
			WH.collapse = 1
		end
		if c.data.darkHand then
			c.data.darkHand.orb:Destroy()
		end
		-- apice: clarao total, esfera de choque gigantesca, aneis em varios planos, raios, distorcao
		local core = VFXKit.part("WHBlastCore", V3(1, 1, 1), CF(pos))
		core.Shape = Enum.PartType.Ball
		core.Material = Enum.Material.Neon
		core.Color = W
		core.Parent = VFXKit.folder()
		VFXKit.animate(core, 2.2, function(k)
			local s = R * 3 * ease3(math.min(1, k / 0.15)) * (1 - k) ^ 0.6 + 1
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
			task.delay((i - 1) * 0.12, function()
				VFXKit.animate(sh, 2.4, function(k)
					local dd = math.min(2000, R * (6 + i * 2.5) * ease3(k))
					sh.Size = V3(dd, dd, dd)
					sh.Transparency = 0.1 + 0.9 * k
				end)
			end)
		end
		for i, G in ipairs({ { c = W, s = 8, t = 1.4, b = 6 }, { c = CYAN, s = 12, t = 2.2, b = 3 }, { c = GOLD, s = 16, t = 3, b = 1.6 }, { c = VIOL, s = 20, t = 3.6, b = 1 } }) do
			if low and i == 4 then
				break
			end
			local gP, gBB, gImg = VFXKit.billboard("WHBlastGlow", pos, 4, TEX.Glow, G.c, G.b)
			gBB.MaxDistance = 1e5
			VFXKit.animate(gP, G.t, function(k)
				local s = R * G.s * ease3(math.min(1, k / 0.18))
				gBB.Size = UDim2.fromScale(s, s)
				gImg.ImageTransparency = 0.05 + 0.95 * clamp((k - 0.2) / 0.8, 0, 1)
			end)
		end
		for i = 1, (if low then 3 else 6) do
			local tilt = CFrame.Angles(rad(rand() * 180), rad(rand() * 180), 0)
			task.delay(i * 0.05, function()
				VFXKit.shockRing(pos, math.min(1000, R * (2 + i * 0.8)), if i % 2 == 0 then CYAN else W, 1.2 + i * 0.15, tilt)
			end)
		end
		-- raios divinos em todas as direcoes
		local host = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CFrame.identity }))
		local rays = {}
		for i = 1, (if low then 10 else 22) do
			local y = 1 - (i - 0.5) / (if low then 10 else 22) * 2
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
			rays[i] = { b = bm, a0 = a0, a1 = a1, dir = dir, len = R * (6 + rand() * 5) }
		end
		every(token, 2.6, function(a)
			local g = ease3(math.min(1, a / 0.2))
			for _, Rr in ipairs(rays) do
				Rr.a0.Position = pos
				Rr.a1.Position = pos + Rr.dir * Rr.len * g
				Rr.b.Width0 = R * 0.5 * (1 - a) + 0.05
				Rr.b.Width1 = R * 0.05 * (1 - a) + 0.05
			end
		end)
		-- dissipacao: purpurina de luz flutuando e se apagando devagar
		local sh2 = own(token, part({ Transparency = 1, Size = V3(R, R, R), CFrame = CF(pos) }))
		local glit = emitter(sh2, {
			Texture = TEX.Glow, Color = ColorSequence.new(W, CYAN, GOLD), Size = ns(6, 1), LightEmission = 1, Brightness = 4,
			Lifetime = NumberRange.new(2, 3.2), Speed = NumberRange.new(R * 1.2, R * 3), Drag = 1.2, SpreadAngle = Vector2.new(180, 180),
			Shape = Enum.ParticleEmitterShape.Sphere,
		})
		glit:Emit(if low then 60 else 160)
		local cl = emitter(sh2, {
			Texture = TEX.Smoke, Color = ColorSequence.new(W, Color3.fromRGB(190, 210, 255), VIOL), Size = ns(R * 0.4, R * 1.4),
			Transparency = ns(0.3, 1), Lifetime = NumberRange.new(2.4, 3.4), Speed = NumberRange.new(R * 0.8, R * 1.6), Drag = 1.4,
			SpreadAngle = Vector2.new(180, 180), LightEmission = 0.6, Rotation = NumberRange.new(0, 360), Shape = Enum.ParticleEmitterShape.Sphere,
		})
		cl:Emit(if low then 10 else 24)
		sfx(BOOM, pos, 1, 0.2)
		sfx(BOOM, pos, 1, 0.3)
		sfx(HIT, pos, 1, 0.4)
		if me then
			VFXKit.hitStop(0.2)
			flashTo(c, W, 1, 0.04, 0.25, 1.2)
			camKick(c, 14)
			local away = c.data.away
			local side = away:Cross(V3(0, 1, 0)).Unit
			local t0 = os.clock()
			camShot(c, function()
				-- plano muito aberto, recuando: escala do evento
				local t = os.clock() - t0
				local dist = R * (7 + 2.5 * t)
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
		local dur = tonumber(d.dur) or 0.45
		if not c.data.me then
			return
		end
		local O = overlay(c)
		if not O then
			return
		end
		-- portal de luz: o vortice cresce no centro da tela e engole a cena em branco
		O.frame.BackgroundColor3 = W
		every(token, dur + 0.1, function(a, _, t)
			local e = ease3(a)
			O.vortex.Size = UDim2.fromScale(0.2 + 3.2 * e, 0.2 + 3.2 * e)
			O.vortex.ImageTransparency = 0.1
			O.vortex.Rotation = -t * 220
			O.frame.BackgroundTransparency = 1 - clamp((a - 0.35) / 0.65, 0, 1)
		end)
		sfx(WHOOSH, Workspace.CurrentCamera.CFrame.Position, 1, 0.6)
	end

	FX["WhiteHoleMoon:return"] = function(d, token)
		local c = castOf(token)
		local home, tHome = d.home, d.tHome
		-- remove o palco espacial (a Lua e o buraco branco somem) e volta o ceu da Terra
		if c.data.moon then
			c.data.moon.model:Destroy()
			c.data.moon = nil
		end
		if typeof(home) == "Vector3" then
			local low = lowQ()
			-- chegada: luz descendo e particulas de luz caindo sobre os dois
			for _, p in ipairs({ home, if typeof(tHome) == "Vector3" then tHome else home }) do
				VFXKit.impact(p, W, 1.6)
				VFXKit.shockRing(p - V3(0, 2.5, 0), 16, W, 0.6)
				local h = own(token, part({ Transparency = 1, Size = V3(14, 1, 14), CFrame = CF(p + V3(0, 14, 0)) }))
				local fall = emitter(h, {
					Texture = TEX.Glow, Color = ColorSequence.new(W, GOLD), Size = ns(0.6, 0.1), LightEmission = 1, Brightness = 4,
					Lifetime = NumberRange.new(1.4, 2), Speed = NumberRange.new(2, 5), Acceleration = V3(0, -6, 0), Shape = Enum.ParticleEmitterShape.Box,
				})
				fall:Emit(if low then 20 else 50)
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
				local side = dir:Cross(V3(0, 1, 0))
				local mid = (rpp.Position + tp) / 2
				return CFrame.lookAt(mid - side * 26 - dir * 6 + V3(0, 12, 0), mid)
			end, 6, true)
			c.data.fov = 66
			if O then
				every(token, 0.9, function(a, _, t)
					local e = ease3(a)
					O.frame.BackgroundTransparency = e
					O.vortex.ImageTransparency = 0.1 + 0.9 * e
					O.vortex.Size = UDim2.fromScale(3.4 + 2 * e, 3.4 + 2 * e)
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
						b.Size = UDim2.fromScale(1, 0.085 * (1 - a))
					end
				end)
			end
			task.delay(0.45, function()
				spaceOff(c)
				camEnd(c)
				cleanup(token)
			end)
		else
			cleanup(token)
		end
	end
end
