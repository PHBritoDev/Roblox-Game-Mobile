--!nolint
-- ULTIMATE do Tung Tung (Forma Suprema): O Buraco Branco (~43 s). Modulo separado (limite de 200k por script).
-- Espaco proprio muito acima do mapa, so no cliente (o mapa nao muda): a Terra como planeta, Lua realista de malha
-- propria partida ao meio no impacto, Sol, os planetas do sistema solar com texturas autorais, orbitas, galaxias ao
-- fundo, silencio do vacuo, buraco branco renderizado com lente gravitacional e a hipernova final. Camera dirigida (longa,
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
	-- planetas: UMA malha unitaria compartilhada (clonada e escalada) para nao estourar o orcamento de EditableMesh
	local sphereTpl = {}
	local function planetSphere(R, tex, lat, lon)
		local key = lat .. "x" .. lon
		local tpl = sphereTpl[key]
		if not tpl or not tpl.part then
			tpl = uvSphere(1, tex, lat, lon, false)
			if not tpl then
				return nil
			end
			sphereTpl[key] = tpl
		end
		local ok, p = pcall(function()
			local cl = tpl.part:Clone()
			cl.Size = V3(R * 2, R * 2, R * 2)
			cl.TextureContent = Content.fromUri(tex)
			return cl
		end)
		return if ok then { part = p } else nil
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
		-- o sistema de regioes do mapa (luz, ceu, titulo, audio) fica pausado enquanto estamos no espaco
		Lighting:SetAttribute("UltimateSpace", true)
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
			"EnvironmentSpecularScale", "ClockTime", "ColorShift_Top", "ColorShift_Bottom", "GeographicLatitude", "FogColor" }) do
			st.props[k] = Lighting[k]
		end
		local atm = Lighting:FindFirstChildOfClass("Atmosphere")
		if atm then
			st.atm = atm
			st.atmP = { Density = atm.Density, Haze = atm.Haze, Glare = atm.Glare, Offset = atm.Offset }
			-- sem Atmosphere a neblina classica vale: ela apaga o mapa la embaixo (muito alem dos planetas) em preto
			st.atmParent = atm.Parent
			atm.Parent = nil
		end
		local clouds = Workspace.Terrain:FindFirstChildOfClass("Clouds")
		if clouds then
			st.clouds = clouds
			st.cloudsOn = clouds.Enabled
		end
		-- pos-processamento do mapa (tinta da regiao, profundidade de campo, raios de sol) fica desligado no espaco
		st.fx = {}
		for _, e in ipairs(Lighting:GetChildren()) do
			if (e:IsA("ColorCorrectionEffect") or e:IsA("DepthOfFieldEffect") or e:IsA("SunRaysEffect") or e:IsA("BlurEffect")) and e.Enabled
				and not e.Name:find("^Ultimate") and not e.Name:find("^Hypernova") then
				st.fx[#st.fx + 1] = e
			end
		end
		-- direcao do Sol escolhida para iluminar a Lua e os planetas vistos do palco (Sol atras e ao lado da camera)
		st.clock, st.lat = c.data.sunClock or 9.3, c.data.sunLat or 23
		st.apply = function()
			-- luz do Sol real (branca, dura) e sombra profunda: espaco sem atmosfera
			Lighting.Ambient = Color3.fromRGB(10, 9, 16)
			Lighting.OutdoorAmbient = Color3.fromRGB(26, 24, 34)
			-- o mapa fica a mais de ~38 mil studs: totalmente coberto; os planetas (ate ~22 mil) ficam fora da neblina
			Lighting.FogColor = Color3.new(0, 0, 0)
			-- (valores fixos: com FogEnd muito alto a engine deixa de cobrir o mapa la embaixo)
			Lighting.FogStart = 33000
			Lighting.FogEnd = 38000
			Lighting.ExposureCompensation = 0.3
			Lighting.ClockTime = st.clock
			Lighting.GeographicLatitude = st.lat
			for _, e in ipairs(st.fx) do
				e.Enabled = false
			end
			Lighting.ColorShift_Top = Color3.fromRGB(255, 232, 196)
			Lighting.ColorShift_Bottom = Color3.new(0, 0, 0)
			Lighting.Brightness = 4.5
			Lighting.EnvironmentDiffuseScale = 0.15
			Lighting.EnvironmentSpecularScale = 0.3
			if st.atm and st.atm.Parent then
				st.atm.Parent = nil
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
		-- brilho e raios do Sol proprios do espaco
		local bloom = Instance.new("BloomEffect")
		bloom.Name = "UltimateSpaceBloom"
		bloom.Intensity = 1.1
		bloom.Size = 40
		bloom.Threshold = 0.92
		bloom.Parent = Lighting
		local rays = Instance.new("SunRaysEffect")
		rays.Name = "UltimateSpaceRays"
		rays.Intensity = 0.16
		rays.Spread = 0.85
		rays.Parent = Lighting
		st.own = { bloom, rays }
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
		Lighting:SetAttribute("UltimateSpace", nil)
		pcall(function()
			RunService:UnbindFromRenderStep("UltimateSpace")
		end)
		if st.sky then
			st.sky:Destroy()
		end
		for _, o in ipairs(st.own or {}) do
			o:Destroy()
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
			st.atm.Parent = st.atmParent or Lighting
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
	-- cenario espacial (so quem lancou), LONGE da arena: Terra como planeta (com nuvens e atmosfera), Sol forte e
	-- quente, planetas do sistema solar em orbitas ao redor do Sol, orbitas e galaxias ao fundo
	-------------------------------------------------------------------------
	local TX3 = {
		Star = "rbxassetid://71185716391228", WhiteHole = "rbxassetid://103815283018240", Nebula = "rbxassetid://74663372581011",
		SunDisk = "rbxassetid://92607529191790", Clouds = "rbxassetid://74118038840045", Uranus = "rbxassetid://125630033766278",
		Mercury = "rbxassetid://115547483569490", GalaxyA = "rbxassetid://90657982340884", GalaxyB = "rbxassetid://114308711175829",
		SunA = "rbxassetid://89723838637636", SunB = "rbxassetid://119455809979201", SunCorona = "rbxassetid://71455619122374",
	}
	-- impostores: imagens autorais de cada corpo (esfera iluminada renderizada a partir das mesmas texturas) atras da
	-- malha 3D. Com qualidade grafica baixa (celular) a engine deixa de desenhar malhas distantes; o impostor (billboard,
	-- nunca cortado) continua la. Quando a malha aparece, ela cobre o impostor por completo.
	local TXI = {
		Earth = "rbxassetid://80143431135784", Moon = "rbxassetid://108703464241288", MoonBroken = "rbxassetid://116215242016470",
		Mercury = "rbxassetid://136543535972549", Venus = "rbxassetid://102319746319838", Mars = "rbxassetid://78990391862801",
		Jupiter = "rbxassetid://109744715524381", Saturn = "rbxassetid://71119782524988", Uranus = "rbxassetid://122889811115259",
		Neptune = "rbxassetid://130562302285767",
	}
	local ContentProvider = game:GetService("ContentProvider")
	local preloaded = false
	local function preloadSpace()
		if preloaded then
			return
		end
		preloaded = true
		local list = {}
		for _, t in ipairs({ TXP, TX3, SKY, TXI }) do
			for _, id in pairs(t) do
				list[#list + 1] = id
			end
		end
		task.spawn(function()
			pcall(function()
				ContentProvider:PreloadAsync(list)
			end)
		end)
	end
	if (tonumber(lp:GetAttribute("Evo")) or 0) >= 8 then
		preloadSpace()
	end
	lp:GetAttributeChangedSignal("Evo"):Connect(function()
		if (tonumber(lp:GetAttribute("Evo")) or 0) >= 8 then
			preloadSpace()
		end
	end)
	local function buildSolar(c)
		if c.data.solar then
			return
		end
		local E, away = c.data.E, c.data.away
		local side = away:Cross(V3(0, 1, 0)).Unit
		local low = lowQ()
		local model = Instance.new("Model")
		model.Name = "UltimateSpace"
		model.Parent = VFXKit.folder()
		own(c.token, model)
		local SO = { model = model, spin = {}, orbits = {}, imp = {} }
		c.data.solar = SO
		-- direcao do Sol: atras e ao lado de quem olha da Terra para a Lua; o ClockTime/latitude da Roblox que produz essa
		-- direcao e resolvido para a luz real coincidir com o Sol visivel
		local want = (-away * 0.55 + side * 0.75 + V3(0, 0.3, 0)).Unit
		local prevC, prevL = Lighting.ClockTime, Lighting.GeographicLatitude
		local best, bc, bl = -2, 9.3, 23
		for ct = 6, 18, 0.5 do
			for la = -80, 80, 10 do
				Lighting.ClockTime = ct
				Lighting.GeographicLatitude = la
				local sd = Lighting:GetSunDirection()
				local sc = sd:Dot(want)
				if sd.Y > 0.12 and sc > best then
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
		local EARTH_ORBIT = 6000
		local S0 = E + sunDir * EARTH_ORBIT
		SO.sunPos = S0
		-- Sol (texturas autorais no estilo das fotos reais): superficie de plasma em dois quadros que se cruzam devagar
		-- (ferve), coroa de linguas de fogo e proeminencias em duas camadas girando em sentidos opostos, brilho quente
		local SR = 1000
		local sun = ballFallback(SR * 0.9, Color3.fromRGB(255, 120, 20))
		sun.Transparency = 1
		sun.CFrame = CF(S0)
		sun.Parent = model
		local function sunBB(name, size, tex, col, b, tr)
			local gp, gg, gi = bb(name, S0, size, tex, col, b)
			gp.Parent = model
			gi.ImageTransparency = tr or 0
			return gi, gg
		end
		local halo = sunBB("SunHalo", SR * 9, TEX.Glow, Color3.fromRGB(255, 130, 30), 1.1, 0.45)
		local glow = sunBB("SunGlow", SR * 3.6, TEX.Glow, Color3.fromRGB(255, 170, 60), 2, 0.2)
		local corA = sunBB("SunCoronaA", SR * 2 / 0.42, TX3.SunCorona, W, 2.4, 0)
		local corB = sunBB("SunCoronaB", SR * 2 / 0.42 * 1.06, TX3.SunCorona, Color3.fromRGB(255, 200, 140), 1.8, 0.45)
		local surfA = sunBB("SunSurfaceA", SR * 2 / 0.92, TX3.SunA, W, 1.9, 0)
		local surfB = sunBB("SunSurfaceB", SR * 2 / 0.92, TX3.SunB, W, 1.9, 0.5)
		every(c.token, 80, function(_, _, t)
			surfA.Rotation = t * 1.2
			surfB.Rotation = -t * 0.9 + 40
			surfB.ImageTransparency = 0.5 + 0.45 * sin(t * 0.7)
			corA.Rotation = t * 2.2
			corB.Rotation = -t * 1.6 + 90
			corB.ImageTransparency = 0.45 + 0.3 * sin(t * 1.3)
			glow.ImageTransparency = 0.2 + 0.06 * sin(t * 2.1)
			halo.ImageTransparency = 0.45 + 0.05 * sin(t * 0.9)
		end)
		local corona = emitter(sun, {
			Texture = TEX.AuraFlame or TEX.Glow, Color = ColorSequence.new(Color3.fromRGB(255, 200, 90), Color3.fromRGB(255, 70, 10)),
			Size = ns(260, 420, 0), Transparency = ns(0.3, 0.65, 1), Lifetime = NumberRange.new(2, 3), Speed = NumberRange.new(40, 110),
			Rate = if low then 5 else 12, LightEmission = 1, Shape = Enum.ParticleEmitterShape.Sphere,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, Rotation = NumberRange.new(0, 360),
		})
		if TEX.AuraFlame then
			corona.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
			corona.FlipbookMode = Enum.ParticleFlipbookMode.Loop
			corona.FlipbookFramerate = NumberRange.new(10, 16)
		end
		-- planetas em orbitas ao redor do Sol (plano da ecliptica horizontal); a Terra esta em E
		local eAng = math.atan2((E - S0).Z, (E - S0).X)
		local function orbitPos(r, dAng, h)
			local a = eAng + dAng
			return S0 + V3(cos(a) * r, h or 0, sin(a) * r)
		end
		local function planet(name, tex, R, pos, col, tilt)
			local mesh = planetSphere(R, tex, if low then 20 else 32, if low then 34 else 56)
			local p = if mesh then mesh.part else ballFallback(R, col)
			p.Color = col
			p.Name = name
			p.CFrame = CF(pos) * (tilt or CFrame.identity)
			p.Parent = model
			SO.spin[#SO.spin + 1] = { p = p, base = p.CFrame, sp = 0.015 + rand() * 0.025 }
			-- borda atmosferica suave (brilho do limbo)
			local gp, gg, gi = bb(name .. "Limb", pos, R * 2.25, TEX.Glow, col, 0.7)
			gp.Parent = model
			gi.ImageTransparency = 0.72
			gg.Size = UDim2.new(R * 2.25, 14, R * 2.25, 14)
			if TXI[name] then
				local span = if name == "Saturn" then 2 * R / 0.42 else 2 * R / 0.9
				local ip, ig, ii = bb(name .. "Impostor", pos, span, TXI[name], W, 1)
				ip.Parent = model
				SO.imp[name] = { p = ip, g = ig, i = ii, pos = pos }
			end
			return p
		end
		-- Terra: oceanos, continentes, nuvens em camada propria girando, atmosfera azul
		local RE = c.data.earthR
		SO.earth = planet("Earth", TXP.Earth, RE, E, Color3.fromRGB(90, 150, 255), CFrame.Angles(0, 0.7, rad(23)))
		local cloudMesh = planetSphere(RE * 1.012, TX3.Clouds, if low then 20 else 32, if low then 34 else 56)
		if cloudMesh then
			local cp = cloudMesh.part
			cp.CFrame = CF(E)
			cp.Transparency = 1
			task.spawn(function()
				local okLoad = false
				pcall(function()
					ContentProvider:PreloadAsync({ TX3.Clouds }, function(_, st)
						okLoad = st == Enum.AssetFetchStatus.Success
					end)
				end)
				if okLoad and cp.Parent then
					cp.Transparency = 0.02 -- > 0 para o alfa da textura de nuvens valer na MeshPart
				end
			end)
			cloudMesh.part.Parent = model
			SO.spin[#SO.spin + 1] = { p = cloudMesh.part, base = cloudMesh.part.CFrame, sp = 0.035 }
		end
		local atm = ballFallback(math.min(1023, RE * 1.035), Color3.fromRGB(110, 175, 255))
		atm.Material = Enum.Material.ForceField
		atm.CFrame = CF(E)
		atm.Transparency = 0.15
		atm.Parent = model
		SO.mercury = planet("Mercury", TX3.Mercury, 160, orbitPos(2000, 2.4, 60), Color3.fromRGB(170, 160, 150))
		SO.venus = planet("Venus", TXP.Venus, 380, orbitPos(3800, -2.0, -120), Color3.fromRGB(240, 210, 150))
		SO.mars = planet("Mars", TXP.Mars, 230, orbitPos(7200, 1.0, 200), Color3.fromRGB(200, 100, 60))
		SO.jupiter = planet("Jupiter", TXP.Jupiter, 1000, orbitPos(9000, -1.15, -300), Color3.fromRGB(220, 190, 150), CFrame.Angles(0, 0, rad(3)))
		local satPos = orbitPos(10600, 0.75, 500)
		local toE = ((E - satPos) * V3(1, 0, 1)).Unit
		local satN = (V3(0, 0.84, 0) + toE * 0.54).Unit
		local satTilt = CFrame.fromMatrix(Vector3.zero, toE:Cross(satN).Unit, satN)
		SO.saturn = planet("Saturn", TXP.Saturn, 560, satPos, Color3.fromRGB(230, 210, 160), satTilt)
		do
			local rp, labels = VFXKit.plane("SaturnRings", CF(satPos) * satTilt, Vector2.new(2048, 2048), TXP.Rings, W, 1)
			-- Saturno e mostrado pelo impostor renderizado (planeta + aneis, nunca cortado pela engine); a malha e o plano
			-- dos aneis ficam so como reserva invisivel
			rp.Transparency = 1
			for _, l in ipairs(labels) do
				l.Parent.Enabled = false
			end
			SO.saturn.Transparency = 1
			for _, l in ipairs(labels) do
				l.Parent.LightInfluence = 0
				l.Parent.Brightness = 1.15
				l.ImageColor3 = Color3.fromRGB(255, 236, 205)
				l.Parent.MaxDistance = 1e6 -- SurfaceGui some a 1000 studs por padrao
			end
			rp.Parent = model
		end
		SO.uranus = planet("Uranus", TX3.Uranus, 520, orbitPos(12000, -0.6, -200), Color3.fromRGB(170, 230, 240), CFrame.Angles(rad(80), 0, 0))
		SO.neptune = planet("Neptune", TXP.Neptune, 500, orbitPos(13400, 0.45, 300), Color3.fromRGB(70, 110, 220))
		SO.planets = { SO.mercury, SO.venus, SO.earth, SO.mars, SO.jupiter, SO.saturn, SO.uranus, SO.neptune }
		-- galaxias ao fundo (espirais distantes)
		for i, G in ipairs({ { d = (-sunDir + V3(0, 0.6, 0) + side * 0.3).Unit, s = 12000, tex = TX3.GalaxyA, rot = 25 },
			{ d = (side * -0.8 + V3(0, 0.45, 0) + away * 0.4).Unit, s = 10000, tex = TX3.GalaxyB, rot = -18 } }) do
			local gp, gg, gi = bb("Galaxy", E + G.d * 25000, G.s, G.tex, W, 1.6)
			gi.Rotation = G.rot
			gp.Parent = model
		end
		function SO.buildOrbits()
			if SO.orbitsBuilt then
				return
			end
			SO.orbitsBuilt = true
			for _, P in ipairs(SO.planets) do
				local rr = (P.Position - S0) * V3(1, 0, 1)
				local r = rr.Magnitude
				local n = math.max(48, math.ceil(2 * math.pi * r / 1500))
				local segs = {}
				for k = 0, n - 1 do
					local a0 = k / n * math.pi * 2
					local a1 = (k + 1) / n * math.pi * 2
					local q0 = S0 + V3(cos(a0) * r, 0, sin(a0) * r)
					local q1 = S0 + V3(cos(a1) * r, 0, sin(a1) * r)
					local seg = Instance.new("Part")
					seg.Anchored = true
					seg.CanCollide = false
					seg.CanQuery = false
					seg.CastShadow = false
					seg.Material = Enum.Material.Neon
					seg.Color = Color3.fromRGB(180, 205, 255)
					seg.Transparency = 1
					seg.Size = V3(70, 70, math.min(2048, (q1 - q0).Magnitude))
					seg.CFrame = CFrame.lookAt((q0 + q1) / 2, q1)
					seg.Parent = model
					segs[#segs + 1] = seg
				end
				SO.orbits[#SO.orbits + 1] = segs
			end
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
		every(c.token, 80, function(_, _, t)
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
		local mip, _, mii = bb("MoonImpostor", M, 2 * R / 0.9, TXI.Moon, W, 1)
		mip.Parent = model
		moon.imp = mii
		every(c.token, 80, function()
			local cam = Workspace.CurrentCamera
			if moon.cutDir and cam then
				local s0 = cam:WorldToViewportPoint(M)
				local s1 = cam:WorldToViewportPoint(M + moon.cutDir * R)
				mii.Rotation = math.deg(math.atan2(s1.Y - s0.Y, s1.X - s0.X))
			end
		end)
		c.data.moon = moon
		task.spawn(function()
			local mesh = uvSphere(R, TXP.Moon, if lowQ() then 30 else 44, if lowQ() then 52 else 80, true)
			if not model.Parent then
				if mesh then
					mesh.em:Destroy()
				end
				return
			end
			if mesh then
				model.Destroying:Connect(function()
					pcall(function()
						mesh.em:Destroy()
					end)
				end)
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

	FX["WhiteHoleMoon:start"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		c.token = token
		c.data.E, c.data.earthR = d.E, tonumber(d.earthR) or 1000
		c.data.M, c.data.R = d.moon, tonumber(d.r) or 260
		c.data.away = if typeof(d.away) == "Vector3" then d.away else V3(0, 0, -1)
		c.data.side = c.data.away:Cross(V3(0, 1, 0)).Unit
		c.data.target = d.target
		c.data.home = d.home
		c.data.me = isMe(d)
		c.data.char = d.char
		if c.data.me then
			preloadSpace()
		end
		if typeof(c.data.E) ~= "Vector3" or typeof(c.data.M) ~= "Vector3" then
			return
		end
		task.delay((tonumber(d.lock) or 44) + 2, function()
			cleanup(token)
		end)
		c.onEnd = function()
			spaceOff(c)
			vacuumOff(c)
			camEnd(c)
		end
		local rp = rootOf(d.char)
		if rp then
			VFXKit.impact(rp.Position, W, 1.2)
			sfx(WHOOSH, rp.Position, 0.8, 0.6)
		end
		if not c.data.me then
			return
		end
		buildMoon(c)
		buildSolar(c)
		camStart(c)
		local O = overlay(c)
		every(token, 0.6, function(a)
			for _, b in ipairs(O.bars) do
				b.Size = UDim2.fromScale(1, 0.09 * ease3(a))
			end
		end)
		-- foco nitido nos dois: profundidade de campo desfocando o fundo
		local dof = Instance.new("DepthOfFieldEffect")
		dof.Name = "UltimateFocus"
		dof.FarIntensity = 0
		dof.NearIntensity = 0
		dof.InFocusRadius = 18
		dof.Parent = Lighting
		own(token, dof)
		c.data.dof = dof
		local ch = d.char
		local focusDur = (tonumber(d.strikeT) or 2.6) + 0.6
		every(token, focusDur, function(a)
			local rpp = rootOf(ch)
			local tp = modelPos(c.data.target)
			local cam = Workspace.CurrentCamera
			if rpp and tp and cam then
				dof.FocusDistance = (cam.CFrame.Position - (rpp.Position + tp) / 2).Magnitude
			end
			local k = if a < 0.12 then a / 0.12 elseif a > 0.9 then (1 - a) / 0.1 else 1
			dof.FarIntensity = 0.75 * k
			dof.NearIntensity = 0.35 * k
		end, function()
			dof.Enabled = false
		end)
		-- plano de apresentacao: os dois frente a frente, a camera se aproxima devagar
		local rp0 = rootOf(ch)
		local tp0 = modelPos(c.data.target)
		c.data.startPos = rp0 and rp0.Position
		if rp0 and tp0 then
			local mid0 = (rp0.Position + tp0) / 2
			local dir0 = ((tp0 - rp0.Position) * V3(1, 0, 1))
			dir0 = if dir0.Magnitude > 0.1 then dir0.Unit else c.data.away
			local sd0 = dir0:Cross(V3(0, 1, 0))
			local t0 = os.clock()
			local span = tonumber(d.appearT) or 1.5
			camShot(c, function()
				local k = smooth(math.min(1, (os.clock() - t0) / span))
				return CFrame.lookAt(mid0 - sd0 * (24 - 8 * k) - dir0 * 2 + V3(0, 4 - 1.2 * k, 0), mid0 + V3(0, 2.4, 0))
			end, 6, true)
		end
		c.data.fov = 52
	end

	FX["WhiteHoleMoon:vanish"] = function(d, token)
		local c = castOf(token)
		local rp = rootOf(c.data.char)
		if not rp then
			return
		end
		c.data.vanishPos = rp.Position
		VFXKit.impact(rp.Position, W, 1.6)
		VFXKit.shockRing(rp.Position - V3(0, 2.5, 0), 12, GOLD, 0.4)
		local gP, gBB, gImg = bb("UltVanish", rp.Position, 4, TX3.Star, Color3.fromRGB(255, 240, 210), 5)
		own(token, gP)
		every(token, 0.5, function(a)
			local sz = 26 * (1 - a) * (0.4 + a)
			gBB.Size = UDim2.fromScale(sz + 0.1, sz + 0.1)
			gImg.ImageTransparency = a
		end)
		sfx(WHOOSH, rp.Position, 1.2, 0.8)
	end

	FX["WhiteHoleMoon:appear"] = function(d, token)
		local c = castOf(token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local dur = tonumber(d.dur) or 1.1
		VFXKit.impact(pos, W, 1.4)
		VFXKit.shockRing(pos - V3(0, 2.5, 0), 10, GOLD, 0.35)
		sfx(SWING, pos, 0.9, 0.7)
		-- risco de luz entre onde sumiu e onde reaparece (le-se o teletransporte)
		local from = c.data.vanishPos
		if typeof(from) == "Vector3" then
			local hostP = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CFrame.identity }))
			local a0 = Instance.new("Attachment")
			a0.Position = from
			a0.Parent = hostP
			local a1 = Instance.new("Attachment")
			a1.Position = pos
			a1.Parent = hostP
			local bm = Instance.new("Beam")
			bm.Attachment0, bm.Attachment1 = a0, a1
			bm.Texture = TEX.Glow
			bm.TextureMode = Enum.TextureMode.Stretch
			bm.LightEmission = 1
			bm.Brightness = 4
			bm.FaceCamera = true
			bm.Color = ColorSequence.new(W, GOLD)
			bm.Parent = hostP
			every(token, 0.45, function(a)
				bm.Width0 = 2.4 * (1 - a)
				bm.Width1 = 2.4 * (1 - a)
				bm.Transparency = NumberSequence.new(a)
			end)
		end
		if c.data.me then
			local ch = d.char
			local tgtM = c.data.target
			local away, side = c.data.away, c.data.side
			camScript(c, {
				-- de lado, aberto: o alvo e o personagem surgindo atras dele
				{ 0, function()
					local tp = modelPos(tgtM)
					if not tp then
						return nil
					end
					return CFrame.lookAt(tp - side * 17 - away * 3 + V3(0, 3.2, 0), tp + away * 4 + V3(0, 2, 0))
				end, 7, true, 56 },
				-- por cima do ombro, baixo: o golpe sendo armado
				{ dur * 0.5, function(t)
					local rp = rootOf(ch)
					local tp = modelPos(tgtM)
					if not rp or not tp then
						return nil
					end
					local dir = ((tp - rp.Position) * V3(1, 0, 1)).Unit
					local sd = dir:Cross(V3(0, 1, 0))
					return CFrame.lookAt(rp.Position - dir * (8 - t * 1.5) + sd * 3.5 + V3(0, 1.2, 0), tp + V3(0, 2.8, 0))
				end, 6, true, 50 },
			})
		end
	end

	-- golpe e lancamento: na arena o alvo dispara para o ceu (estrondo, nuvens); corte para o espaco: sai da atmosfera
	-- da Terra em velocidade absurda (plasma de reentrada, rastro) e voa ate a Lua
	FX["WhiteHoleMoon:launch"] = function(d, token)
		local c = castOf(token)
		local from, up, exitP, to = d.from, d.up, d.exit, d.to
		local rise = tonumber(d.rise) or 1.2
		local dur = tonumber(d.dur) or 3.3
		if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" then
			return
		end
		local low = lowQ()
		local me = c.data.me
		-- golpe de espada colossal: meia-lua gigante, onda, chao rachando
		VFXKit.impact(from, W, 3.4)
		VFXKit.shockRing(from, 34, W, 0.5)
		VFXKit.shockRing(from + V3(0, 1, 0), 22, GOLD, 0.4, CFrame.Angles(rad(80), 0, 0))
		VFXKit.groundCrack(from - V3(0, 2.5, 0), 16, Color3.fromRGB(255, 230, 180), 2.5)
		if VFXKit.travelCrescent then
			pcall(function()
				VFXKit.travelCrescent({
					color = W, accent = GOLD, radius = 14, duration = 0.35, emitKey = "Sparks", emitCount = 2,
					getCF = function(a)
						local p = from + V3(0, 3 + a * 20, 0)
						return CFrame.lookAt(p, p + V3(0, 1, 0)) * CFrame.Angles(0, 0, rad(90))
					end,
				})
			end)
		end
		if near(from, 220) then
			VFXKit.screenFlash(W, if me then 0.65 else 0.3, 0.3)
		end
		shake(from, 2.8)
		sfx(BOOM, from, 1, 0.6)
		sfx(HIT, from, 1, 0.5)
		if me then
			VFXKit.hitStop(0.38)
		end
		-- rastro do alvo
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
			Size = ns(16, 7, 0), Transparency = ns(0.1, 1), Lifetime = NumberRange.new(0.25, 0.4), Speed = NumberRange.new(2, 6), Rate = 0,
			LightEmission = 1, Rotation = NumberRange.new(0, 360),
		})
		if TEX.AuraFlame then
			plasma.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
			plasma.FlipbookMode = Enum.ParticleFlipbookMode.Loop
			plasma.FlipbookFramerate = NumberRange.new(24, 30)
		end
		local L = light(host, Color3.fromRGB(255, 200, 140), 60, 0)
		local cloudDone, inSpace = false, false
		every(token, rise + dur, function(_, _, t)
			local p = modelPos(c.data.target)
			if not p then
				return
			end
			host.CFrame = CF(p)
			if t < rise then
				if not cloudDone and t > rise * 0.55 then
					cloudDone = true
					VFXKit.shockRing(p, 90, W, 0.7)
					local chh = own(token, part({ Transparency = 1, Size = V3(180, 30, 180), CFrame = CF(p) }))
					local cl = emitter(chh, {
						Texture = TEX.Smoke, Color = ColorSequence.new(W, Color3.fromRGB(220, 225, 235)), Size = ns(40, 100), Transparency = ns(0.3, 1),
						Lifetime = NumberRange.new(1.4, 2), Speed = NumberRange.new(40, 80), SpreadAngle = Vector2.new(180, 20), Drag = 1.5,
						LightEmission = 0.1, LightInfluence = 0.8, Rotation = NumberRange.new(0, 360), Shape = Enum.ParticleEmitterShape.Box,
					})
					cl:Emit(if low then 12 else 30)
					sfx(BOOM, p, 0.8, 0.5)
				end
			else
				local k = (t - rise) / dur
				plasma.Rate = (if low then 30 else 90) * clamp(1 - k * 2.2, 0, 1)
				L.Brightness = 8 * clamp(1 - k * 2, 0, 1)
				if me and not inSpace then
					inSpace = true
					flashTo(c, W, 1, 0.05, 0.08, 0.5)
					spaceOn(c)
				end
			end
		end)
		if me then
			local away, side = c.data.away, c.data.side
			local E, RE, M = c.data.E, c.data.earthR, c.data.M
			local fixedLow = from + away * 26 - side * 20 + V3(0, 3, 0)
			camScript(c, {
				-- a) do chao: o alvo dispara para o ceu
				{ 0, function()
					local tp = modelPos(c.data.target) or from
					return CFrame.lookAt(fixedLow, tp)
				end, 10, true, 62 },
				-- b) perseguindo por baixo, rasgando as nuvens
				{ rise * 0.45, function()
					local tp = modelPos(c.data.target) or from
					return CFrame.lookAt(tp - V3(0, 50, 0) + side * 14 - away * 8, tp + V3(0, 80, 0))
				end, 8, true, 84 },
				-- c) espaco: a curvatura imensa da Terra e o alvo saindo da atmosfera como um risco de fogo
				{ rise, function(t)
					local tp = modelPos(c.data.target) or exitP
					local camP = E + (exitP - E).Unit * (RE + 260) - side * 420 + away * (-200 + t * 60)
					return CFrame.lookAt(camP, tp)
				end, 4, true, 64 },
				-- d) atras do alvo: a Lua crescendo a frente em alta velocidade
				{ rise + dur * 0.45, function()
					local tp = modelPos(c.data.target) or M
					local dir = (to - tp)
					dir = if dir.Magnitude > 1 then dir.Unit else away
					return CFrame.lookAt(tp - dir * 70 + side * 20 + V3(0, 16, 0), tp + dir * 300)
				end, 6, true, 80 },
			})
			VFXKit.speedLines(W, rise + dur, 0.9)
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
		moon.cutDir = dI
		if moon.imp then
			moon.imp.Image = TXI.MoonBroken
		end
		if mesh then
			local dl = moon.cf:VectorToObjectSpace(dI)
			local MOLT = Color3.fromRGB(255, 120, 45)
			local ROCK = Color3.fromRGB(90, 80, 84)
			-- metade da Lua arrancada: cada vertice do lado atingido desce ate uma superficie de corte (plano + bacia de
			-- cratera no centro + relevo suave), com normal virada para fora do corte; cor: rocha escura na borda e
			-- rocha incandescente no fundo (o nucleo derretido aparece no meio)
			local plan = {}
			for _, V in ipairs(mesh.verts) do
				local n = V.n
				local along = n:Dot(dl)
				local lat = n - dl * along
				local rl = math.min(1, lat.Magnitude)
				local bump = 0.045 * sin(n.X * 6.3 + n.Y * 2.1) * sin(n.Z * 5.7 - n.Y * 3.3) + 0.025 * sin(n.X * 17 + n.Z * 13)
				local z = -0.04 - 0.3 * (1 - rl * rl) + bump
				if along > z then
					local f = clamp((along - z) / 0.25, 0, 1)
					plan[#plan + 1] = { V = V, from = n, to = lat + dl * z, f = f, glow = clamp(1 - rl / 0.75, 0, 1) }
				end
			end
			local em = mesh.em
			every(token, 1.1, function(a)
				local e = ease3(a)
				for _, P in ipairs(plan) do
					em:SetPosition(P.V.v, P.from:Lerp(P.to, e) * R)
				end
			end, function()
				for _, P in ipairs(plan) do
					P.V.s = 1
					pcall(function()
						em:SetNormal(P.V.nn, (P.V.n * (1 - P.f) + dl * (0.4 + P.f)).Unit)
					end)
					if P.V.cid then
						em:SetColor(P.V.cid, ROCK:Lerp(MOLT, P.glow ^ 1.5))
					end
				end
			end)
		end
		moon.core.Transparency = 0.05
		moon.core.Size = V3(R * 0.5, R * 0.5, R * 0.5)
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
				-- plano de perfil: a silhueta mostra a metade que foi arrancada
				{ 0, function()
					return CFrame.lookAt(M - side * (R * 4.4) - away * (R * 0.8) + V3(0, R * 0.7, 0), M:Lerp(pos, 0.25))
				end, 3, true, 58 },
				-- camera lenta orbitando: metade da Lua destruida, rochas flutuando, a Terra ao fundo
				{ 1.4, function(t)
					local ang = 1.15 + t * 0.07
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

	-- salto: o chao inteiro da area se parte (cratera, placas erguidas, blocos arremessados, poeira, ondas)
	FX["WhiteHoleMoon:leap"] = function(d, token)
		local c = castOf(token)
		local from = d.from
		local dur = tonumber(d.dur) or 1
		if typeof(from) ~= "Vector3" then
			return
		end
		local low = lowQ()
		local me = c.data.me
		local gy, gmat, gcol = groundInfo(from)
		local g = V3(from.X, gy, from.Z)
		VFXKit.impact(g + V3(0, 2, 0), W, 3.6)
		VFXKit.shockRing(g + V3(0, 0.4, 0), 80, W, 0.9)
		VFXKit.shockRing(g + V3(0, 0.6, 0), 46, GOLD, 0.7)
		VFXKit.groundCrack(g + V3(0, 0.5, 0), 34, Color3.fromRGB(255, 230, 180), 3.5)
		local pit = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.4, 34, 34), CFrame = CF(g + V3(0, 0.05, 0)) * CFrame.Angles(0, 0, math.pi / 2),
			Color = gcol:Lerp(Color3.new(0, 0, 0), 0.72) }))
		pit.Material = gmat
		every(token, 6, function(a)
			pit.Transparency = clamp((a - 0.85) / 0.15, 0, 1)
		end)
		for ring = 1, 2 do
			local n = if low then 10 else (if ring == 1 then 18 else 28)
			for i = 1, n do
				local ang = (i + rand() * 0.5) / n * math.pi * 2
				local rr = (if ring == 1 then 13 else 24) + rand() * 5
				local p = g + V3(cos(ang), 0, sin(ang)) * rr
				local sz = (if ring == 1 then 4.5 else 3.2) + rand() * 3
				local slab = own(token, part({ Size = V3(sz * 1.3, sz * 0.4, sz), Color = gcol, Material = gmat }))
				slab.Material = gmat
				local base = CFrame.lookAt(V3(p.X, gy, p.Z), V3(g.X, gy, g.Z)) * CFrame.Angles(rad((if ring == 1 then 45 else 25) + rand() * 25), rad(rand() * 30 - 15), 0)
				every(token, 6, function(a, _, t)
					local k = clamp((t - ring * 0.04) / 0.12, 0, 1)
					local back = 1 + 2.3 * (k - 1) ^ 3 + 1.3 * (k - 1) ^ 2
					slab.CFrame = base * CF(0, -sz * 0.45 * (1 - back) - clamp((a - 0.85) / 0.15, 0, 1) * sz, 0)
				end)
			end
		end
		for _ = 1, (if low then 12 else 34) do
			local s = 1.4 + rand() * 4
			local rock = own(token, part({ Size = V3(s, s * 0.8, s), Color = gcol, Material = gmat }))
			rock.Material = gmat
			local v = V3(rand() - 0.5, 1.1 + rand(), rand() - 0.5).Unit * (45 + rand() * 60)
			local spin = V3(rand() * 6, rand() * 6, rand() * 6)
			every(token, 3.5, function(a, _, t)
				rock.CFrame = CF(g + V3(0, 1.5, 0) + v * t + V3(0, -36 * t * t, 0)) * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
				rock.Transparency = clamp((a - 0.85) / 0.15, 0, 1)
			end)
		end
		local h = own(token, part({ Transparency = 1, Size = V3(10, 1, 10), CFrame = CF(g + V3(0, 1, 0)) }))
		local du = emitter(h, {
			Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(235, 225, 210), gcol), Size = ns(10, 26),
			Transparency = ns(0.3, 1), Lifetime = NumberRange.new(1.6, 2.4), Speed = NumberRange.new(50, 85), Drag = 2,
			SpreadAngle = Vector2.new(10, 180), EmissionDirection = Enum.NormalId.Right, Rotation = NumberRange.new(0, 360),
			LightEmission = 0.1, LightInfluence = 0.6,
		})
		du:Emit(if low then 14 else 36)
		local cloudBurst = false
		every(token, dur, function()
			local rpp = rootOf(c.data.char)
			if rpp and not cloudBurst and rpp.Position.Y - g.Y > 260 then
				cloudBurst = true
				local cp = rpp.Position
				VFXKit.shockRing(cp, 110, W, 0.8)
				local chh = own(token, part({ Transparency = 1, Size = V3(200, 30, 200), CFrame = CF(cp) }))
				local cl = emitter(chh, {
					Texture = TEX.Smoke, Color = ColorSequence.new(W, Color3.fromRGB(220, 225, 235)), Size = ns(40, 110), Transparency = ns(0.3, 1),
					Lifetime = NumberRange.new(1.4, 2.2), Speed = NumberRange.new(40, 90), SpreadAngle = Vector2.new(180, 20), Drag = 1.5,
					LightEmission = 0.1, LightInfluence = 0.8, Rotation = NumberRange.new(0, 360), Shape = Enum.ParticleEmitterShape.Box,
				})
				cl:Emit(if low then 12 else 30)
				sfx(BOOM, cp, 0.8, 0.5)
			end
		end)
		if near(g, 260) then
			VFXKit.screenFlash(W, if me then 0.6 else 0.3, 0.3)
		end
		shake(g, 3.4)
		sfx(BOOM, g, 1, 0.4)
		sfx(BOOM, g, 1, 0.62)
		if me then
			local ch = c.data.char
			local away, side = c.data.away, c.data.side
			camScript(c, {
				-- a camera acompanha a subida de lado (sem ficar presa sob as copas), com a cratera abaixo
				{ 0, function()
					local rpp = rootOf(ch)
					if not rpp then
						return nil
					end
					local h = math.max(0, rpp.Position.Y - g.Y)
					local camP = g + away * (24 + h * 0.25) - side * (20 + h * 0.2) + V3(0, 4 + h * 0.8, 0)
					return CFrame.lookAt(camP, rpp.Position:Lerp(g, 0.3) + V3(0, 3, 0))
				end, 10, true, 72 },
			})
		end
	end

	-- no espaco o personagem sai da atmosfera da Terra como uma estrela brilhante (visto de longe), e voa ate a Lua
	FX["WhiteHoleMoon:star"] = function(d, token)
		local c = castOf(token)
		local from, to = d.from, d.to
		local dur = tonumber(d.dur) or 3.8
		if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" or not c.data.me then
			return
		end
		local low = lowQ()
		spaceOn(c)
		flashTo(c, W, 1, 0.04, 0.08, 0.5)
		local ch = c.data.char
		local host = own(token, part({ Transparency = 1, Size = V3(1, 1, 1), CFrame = CF(from) }))
		local g1P, g1BB, g1 = bb("PlayerStar", from, 90, TX3.Star, Color3.fromRGB(255, 246, 225), 5)
		own(token, g1P)
		local g2P, g2BB, g2 = bb("PlayerStar2", from, 60, TX3.Star, Color3.fromRGB(255, 214, 140), 3)
		own(token, g2P)
		local g3P, g3BB, g3 = bb("PlayerStarGlow", from, 140, TEX.Glow, Color3.fromRGB(255, 230, 180), 2)
		own(token, g3P)
		g3.ImageTransparency = 0.35
		local a0 = Instance.new("Attachment")
		a0.Position = V3(0, 6, 0)
		a0.Parent = host
		local a1 = Instance.new("Attachment")
		a1.Position = V3(0, -6, 0)
		a1.Parent = host
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Texture = TEX.Trail
		tr.LightEmission = 1
		tr.Brightness = 4
		tr.Lifetime = 1.6
		tr.FaceCamera = true
		tr.Color = ColorSequence.new(Color3.fromRGB(255, 250, 235), GOLD)
		tr.Transparency = ns(0.05, 1)
		tr.WidthScale = ns(1, 0.2)
		tr.Parent = host
		local sparks = emitter(host, {
			Texture = TEX.Glow, Color = ColorSequence.new(W, GOLD), Size = ns(3, 0.4), LightEmission = 1, Brightness = 5,
			Lifetime = NumberRange.new(0.8, 1.4), Speed = NumberRange.new(2, 8), Rate = if low then 20 else 60, SpreadAngle = Vector2.new(180, 180),
		})
		local L = light(host, Color3.fromRGB(255, 230, 180), 60, 6)
		every(token, dur + 0.8, function(a, _, t)
			local rpp = rootOf(ch)
			local p = if rpp then rpp.Position else from
			host.CFrame = CF(p)
			for _, P in ipairs({ g1P, g2P, g3P }) do
				P.CFrame = CF(p)
			end
			local fade = 1 - clamp((t - dur) / 0.8, 0, 1)
			local pulse = 1 + 0.12 * sin(t * 11) + 0.06 * sin(t * 27)
			g1BB.Size = UDim2.new(90 * pulse * fade + 0.1, 150 * pulse * fade, 90 * pulse * fade + 0.1, 150 * pulse * fade)
			g1.Rotation = t * 8
			g2BB.Size = UDim2.new(60 * pulse * fade + 0.1, 90 * pulse * fade, 60 * pulse * fade + 0.1, 90 * pulse * fade)
			g2.Rotation = 45 - t * 14
			g3BB.Size = UDim2.new(140 * fade + 0.1, 110 * fade, 140 * fade + 0.1, 110 * fade)
			L.Brightness = 6 * fade
			sparks.Rate = (if low then 20 else 60) * fade
			tr.Enabled = fade > 0.2
		end)
		local away, side = c.data.away, c.data.side
		local E, RE = c.data.E, c.data.earthR
		local nrm = (from - E).Unit
		local tan = nrm:Cross(side).Unit
		if tan:Dot(away) < 0 then
			tan = -tan
		end
		-- a estrela rompe a atmosfera: onda de choque em anel tangente a superficie + clarao + cone de plasma
		local breach = from + nrm * 25
		local ringCF = CFrame.fromMatrix(breach, side, nrm)
		for i, RD in ipairs({ { s = 520, col = Color3.fromRGB(170, 215, 255), d = 1.6 }, { s = 320, col = W, d = 1.1 }, { s = 760, col = Color3.fromRGB(120, 180, 255), d = 2.2 } }) do
			local rp2, labels = VFXKit.plane("AtmoBreach", ringCF, Vector2.new(1, 1), TEX.Ring, RD.col, 3)
			own(token, rp2)
			for _, l in ipairs(labels) do
				l.Parent.MaxDistance = 1e6
			end
			task.delay((i - 1) * 0.08, function()
				every(token, RD.d, function(a)
					local sz = math.min(2048, RD.s * ease3(a)) + 0.1
					rp2.Size = V3(sz, 0.05, sz)
					rp2.CFrame = ringCF
					for _, l in ipairs(labels) do
						l.ImageTransparency = 0.05 + 0.95 * a
					end
				end)
			end)
		end
		local bP, bBB, bImg = bb("AtmoFlash", breach, 4, TEX.Glow, Color3.fromRGB(200, 230, 255), 4)
		own(token, bP)
		every(token, 1.4, function(a)
			local sz = 700 * ease3(a / 0.25) * (1 - a) + 0.1
			bBB.Size = UDim2.fromScale(sz, sz)
		end)
		local camLimb = breach - tan * 520 + side * 260 + nrm * 120
		camScript(c, {
			-- rente ao horizonte da Terra: a curvatura, a atmosfera azul e a estrela rasgando para fora
			{ 0, function(t)
				local rpp = rootOf(ch)
				local p = if rpp then rpp.Position else from
				return CFrame.lookAt(camLimb + nrm * (t * 30), p:Lerp(breach, 0.35))
			end, 30, true, 62 },
			-- de longe: a Terra imensa e a estrela se afastando como uma estrela cadente ao contrario
			{ dur * 0.36, function(t)
				local rpp = rootOf(ch)
				local p = if rpp then rpp.Position else from
				local camP = E + nrm * (RE + 700) - tan * 1700 - side * 900 + V3(0, 150 + t * 40, 0)
				return CFrame.lookAt(camP, p:Lerp(E, 0.2))
			end, 4, true, 58 },
			-- perto: a estrela cruzando o espaco com a Lua partida ao fundo
			{ dur * 0.68, function()
				local rpp = rootOf(ch)
				local p = if rpp then rpp.Position else to
				local dir = (to - p)
				dir = if dir.Magnitude > 1 then dir.Unit else away
				return CFrame.lookAt(p - dir * 160 + side * 60 + V3(0, 30, 0), c.data.M)
			end, 4, true, 66 },
		})
		sfx(BOOM, from, 0.9, 0.5)
		sfx(WHOOSH, from, 1, 0.5)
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

	-- o sistema solar inteiro: a camera se afasta do personagem, passa por Saturno, vai em direcao ao Sol e termina num
	-- plano bem alto com as orbitas, os planetas e as galaxias ao fundo; depois mergulha de volta
	FX["WhiteHoleMoon:solar"] = function(d, token)
		local c = castOf(token)
		local dur = tonumber(d.dur) or 7
		local SO = c.data.solar
		if not c.data.me or not SO then
			return
		end
		SO.buildOrbits()
		local ch = c.data.char
		local E, M = c.data.E, c.data.M
		local away, side = c.data.away, c.data.side
		local S0 = SO.sunPos
		local sat = SO.saturn.Position
		local sunDir = (S0 - E).Unit
		local flat = (sunDir * V3(1, 0, 1)).Unit
		local function charPos()
			local rpp = rootOf(ch)
			return if rpp then rpp.Position else M
		end
		local wp = {
			{ t = 0, p = function()
				return charPos() - away * 40 + side * 18 + V3(0, 8, 0)
			end, l = function()
				return charPos():Lerp(M, 0.3)
			end },
			-- cada parada tem um trecho de permanencia (A -> B com deriva lenta) para dar tempo de ver
			{ t = 0.1, p = function()
				return E - away * 2600 + side * 1200 + V3(0, 2200, 0)
			end, l = function()
				return E:Lerp(M, 0.4)
			end },
			{ t = 0.2, p = function()
				return E - away * 2300 + side * 1700 + V3(0, 1900, 0)
			end, l = function()
				return E:Lerp(M, 0.45)
			end },
			{ t = 0.33, p = function()
				return sat + (E - sat).Unit * 2600 + V3(0, 600, 0)
			end, l = function()
				return sat
			end },
			{ t = 0.45, p = function()
				local o = (E - sat).Unit
				return sat + (o * cos(0.45) + o:Cross(V3(0, 1, 0)) * sin(0.45)) * 2300 + V3(0, 750, 0)
			end, l = function()
				return sat
			end },
			{ t = 0.56, p = function()
				return E + sunDir * 2400 + side * 800 + V3(0, 500, 0)
			end, l = function()
				return S0
			end },
			{ t = 0.64, p = function()
				return E + sunDir * 2900 + side * 600 + V3(0, 420, 0)
			end, l = function()
				return S0
			end },
			-- bem alto sobre a ecliptica: o Sol no centro, as orbitas e os planetas ao redor
			-- (a engine deixa de desenhar pecas muito distantes: tudo fica a menos de ~25 mil studs da camera)
			{ t = 0.76, p = function()
				return S0 - flat * 2500 + V3(0, 16500, 0)
			end, l = function()
				return S0 - flat * 600
			end },
			{ t = 0.9, p = function()
				return S0 - flat * 2800 + side * 1200 + V3(0, 17800, 0)
			end, l = function()
				return S0 - flat * 600
			end },
			{ t = 1.0, p = function()
				return charPos() - away * 40 + side * 18 + V3(0, 8, 0)
			end, l = function()
				return charPos():Lerp(M, 0.3)
			end },
		}
		local t0 = os.clock()
		camShot(c, function()
			local k = clamp((os.clock() - t0) / dur, 0, 1)
			local i = 1
			while i < #wp - 1 and k > wp[i + 1].t do
				i += 1
			end
			local A, B = wp[i], wp[i + 1]
			local f = smooth((k - A.t) / (B.t - A.t))
			local p = A.p():Lerp(B.p(), f)
			local l = A.l():Lerp(B.l(), f)
			return CFrame.lookAt(p, l)
		end, 40, true)
		c.data.fov = 70
		every(token, dur, function(a)
			local o = if a < 0.64 then 0 elseif a < 0.74 then (a - 0.64) / 0.1 elseif a < 0.92 then 1 else (1 - a) / 0.08
			SO.setOrbits(smooth(o))
		end)
		sfx(WHOOSH, E, 0.6, 0.3)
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
		do
			-- luz de recorte quente na frente do personagem (senao fica em contraluz contra o Sol)
			local rpp = rootOf(c.data.char)
			if rpp then
				local kp = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = rpp.CFrame }))
				local kl = light(kp, Color3.fromRGB(255, 225, 200), 28, 2.6)
				every(token, 4.6, function(a)
					local r2 = rootOf(c.data.char)
					if r2 then
						local f = (c.data.M - r2.Position).Unit
						kp.CFrame = CF(r2.Position + f * 9 + V3(0, 4, 0))
					end
					kl.Brightness = 2.6 * (1 - clamp((a - 0.85) / 0.15, 0, 1))
				end)
			end
		end
		if c.data.me then
			-- de frente para a palma estendida: o rosto e a mao em foco (a Lua fica atras da camera)
			local ch = c.data.char
			local M = c.data.M
			local t0 = os.clock()
			camShot(c, function()
				local rpp = rootOf(ch)
				if not rpp then
					return nil
				end
				local f = (M - rpp.Position).Unit
				local sd = f:Cross(V3(0, 1, 0)).Unit
				local hp2 = handPos(c) or rpp.Position
				local k = smooth(math.min(1, (os.clock() - t0) / 0.8))
				local camP = hp2 + f * (11 - 3 * k) + sd * 2.5 + V3(0, 0.6, 0)
				return CFrame.lookAt(camP, hp2:Lerp(rpp.Position + V3(0, 1.5, 0), 0.4))
			end, 6, true)
			c.data.fov = 52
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
		local beamHost = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CFrame.identity }))
		local ba0 = Instance.new("Attachment")
		ba0.Parent = beamHost
		local ba1 = Instance.new("Attachment")
		ba1.Parent = beamHost
		local beams = {}
		for i, B in ipairs({ { tex = TEX.Glow, col = ColorSequence.new(Color3.fromRGB(255, 70, 80), BLOOD), w = 1, l = 1, b = 3 },
			{ tex = TEX.Trail or TEX.Glow, col = ColorSequence.new(VOID, Color3.fromRGB(60, 0, 12)), w = 1.8, l = 0, b = 1 } }) do
			local bm = Instance.new("Beam")
			bm.Attachment0, bm.Attachment1 = ba0, ba1
			bm.Texture = B.tex
			bm.TextureMode = Enum.TextureMode.Wrap
			bm.TextureLength = 40
			bm.TextureSpeed = if i == 1 then 3 else -2
			bm.LightEmission = B.l
			bm.Brightness = B.b
			bm.FaceCamera = true
			bm.Color = B.col
			bm.Segments = 30
			bm.Parent = beamHost
			beams[i] = { b = bm, w = B.w }
		end
		local tgtPt = M + (c.data.side * 0.3 - c.data.away * 0.5).Unit * R * 0.2
		every(token, dur + 0.2, function(a, _, t)
			local hp = handPos(c) or M
			ba0.WorldPosition = hp
			ba1.WorldPosition = tgtPt
			local g = smooth(math.min(1, a * 2.2))
			for i, B in ipairs(beams) do
				local w = B.w * g * (1 + 0.25 * sin(t * 23 + i))
				B.b.Width0 = 0.6 * w + 0.05
				B.b.Width1 = 26 * w + 0.05
				B.b.CurveSize0 = 4 * sin(t * 3 + i)
				B.b.CurveSize1 = 30 * cos(t * 2.3 + i)
			end
		end, function()
			beamHost:Destroy()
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
			camScript(c, {
				-- atras do braco: o feixe saindo da palma e atingindo a Lua
				{ 0, function(t)
					local rpp = rootOf(ch)
					if not rpp then
						return nil
					end
					local f = (M - rpp.Position).Unit
					local sd = f:Cross(V3(0, 1, 0)).Unit
					-- atras e acima, fora das asas: o feixe saindo da palma e atingindo a Lua
					return CFrame.lookAt(rpp.Position - f * (18 + t * 3) + sd * 9 + V3(0, 7, 0), M)
				end, 5, true, 58 },
				-- a Lua de perto: a energia vermelha a tomando por dentro, rachando
				{ dur * 0.5, function(t)
					local rpp = rootOf(ch)
					local base = if rpp then rpp.Position else M - away * 600
					local f = (M - base).Unit
					local sd = f:Cross(V3(0, 1, 0)).Unit
					return CFrame.lookAt(M - f * (R * 3.2 - t * 30) + sd * R * 0.9 + V3(0, R * 0.4, 0), M)
				end, 4, true, 60 },
			})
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
		if moon.imp then
			local mi = moon.imp
			every(token, 0.15, function(a)
				mi.ImageTransparency = a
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
		-- o empurrao da palma: onda de choque saindo da mao em direcao a Lua
		local hp = handPos(c)
		if hp then
			local f = (M - hp).Unit
			local ringCF = CFrame.lookAt(hp, hp + f) * CFrame.Angles(math.pi / 2, 0, 0)
			VFXKit.shockRing(hp, 14, Color3.fromRGB(255, 90, 100), 0.35, ringCF - ringCF.Position)
			VFXKit.impact(hp, Color3.fromRGB(255, 80, 90), 1.2)
			for i = 1, 3 do
				local sh = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2) }))
				task.delay((i - 1) * 0.05, function()
					local p0 = hp + f * 4
					local L = (M - p0).Magnitude - R * 0.4
					local P, BBg, Img = bb("PushWave", p0, 4, TEX.Ring, Color3.fromRGB(255, 120, 130), 3)
					P.Parent = sh
					every(token, 0.32, function(a)
						P.CFrame = CF(p0 + f * L * a)
						local sz = 10 + 120 * a
						BBg.Size = UDim2.fromScale(sz, sz)
						Img.ImageTransparency = 0.2 + 0.8 * a
					end)
				end)
			end
		end
		if c.data.me then
			flashTo(c, Color3.fromRGB(255, 220, 220), 0.7, 0.03, 0.05, 0.4)
			camKick(c, 8)
			-- plano aberto por tras do personagem: ele pequeno, de braco estendido, e a Lua explodindo a frente
			local rpp = rootOf(c.data.char)
			local base = if rpp then rpp.Position else M - c.data.away * 600
			local f = (M - base).Unit
			local sd = f:Cross(V3(0, 1, 0)).Unit
			local camP = base - f * 70 - sd * 40 + V3(0, 22, 0)
			camShot(c, function()
				return CFrame.lookAt(camP, base:Lerp(M, 0.6))
			end, 2.5, true)
			c.data.fov = 72
		end
		sfx(BOOM, M, 1, 0.3)
		sfx(BOOM, M, 1, 0.42)
	end

	-- a explosao da Lua e absorvida e some: tudo e sugado para um ponto
	FX["WhiteHoleMoon:absorb"] = function(d, token)
		local c = castOf(token)
		local moon = c.data.moon
		if not moon then
			return
		end
		local dur = tonumber(d.dur) or 0.8
		local low = lowQ()
		local M, R = moon.M, moon.R
		for _, D in ipairs(moon.debris) do
			D.absorb = true
			local p0 = D.p.CFrame
			local s0 = D.p.Size
			every(token, dur, function(a, _, t)
				local e = a * a * a
				D.p.CFrame = CF(p0.Position:Lerp(M, e)) * p0.Rotation * CFrame.Angles(t * 6, t * 4, 0)
				D.p.Size = s0 * (1 - 0.95 * e)
				D.p.Color = Color3.fromRGB(255, 120, 120):Lerp(W, e)
			end, function()
				D.p.Transparency = 1
			end)
		end
		every(token, dur, function(a)
			local s = R * 0.62 * (1 - a * a) + 0.5
			moon.core.Size = V3(s, s, s)
		end, function()
			moon.core.Transparency = 1
		end)
		local sh = own(token, part({ Transparency = 1, Size = V3(R * 7, R * 7, R * 7), CFrame = CF(M) }))
		local streak = emitter(sh, {
			Texture = TEX.Line or TEX.Spark, Color = ColorSequence.new(W, Color3.fromRGB(255, 140, 140)), Size = ns(5, 1),
			Lifetime = NumberRange.new(0.3, 0.4), Speed = NumberRange.new(-R * 11, -R * 9), LightEmission = 1, Brightness = 4,
			Shape = Enum.ParticleEmitterShape.Sphere, ShapeInOut = Enum.ParticleEmitterShapeInOut.InAndOut,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, Orientation = Enum.ParticleOrientation.VelocityParallel,
			Squash = NumberSequence.new(-4), Rate = if low then 70 else 200,
		})
		task.delay(dur, function()
			streak.Rate = 0
		end)
		moon.hl.FillTransparency = 1
		moon.hl.OutlineTransparency = 1
		moon.halo.ImageTransparency = 1
		sfx(WHOOSH, M, 1, 0.2)
	end

	-- 1,5 s de silencio no vacuo: escuro, so um ponto de luz pulsando como um coracao
	FX["WhiteHoleMoon:silence"] = function(d, token)
		local c = castOf(token)
		local dur = tonumber(d.dur) or 1.5
		if not c.data.me then
			return
		end
		local M = c.data.M
		local pP, pBB, pImg = bb("SilencePoint", M, 4, TX3.Star, W, 6)
		own(token, pP)
		every(token, dur, function(a, _, t)
			local beat = math.exp(-((t % 0.5) / 0.08)) -- batimento
			local s = 40 + 140 * beat + 60 * a
			pBB.Size = UDim2.fromScale(s, s)
			pImg.Rotation = t * 20
		end, function()
			pP:Destroy()
		end)
		local O = overlay(c)
		if O then
			O.frame.BackgroundColor3 = Color3.new(0, 0, 0)
			every(token, dur, function(a)
				O.frame.BackgroundTransparency = 1 - 0.55 * smooth(a / 0.3)
			end)
		end
		local away, side = c.data.away, c.data.side
		local t0 = os.clock()
		camShot(c, function()
			local t = os.clock() - t0
			return CFrame.lookAt(M - away * (1100 - t * 160) + side * 260 + V3(0, 90, 0), M)
		end, 3, true)
		c.data.fov = 60
		for i = 1, 3 do
			task.delay((i - 1) * 0.5, function()
				sfx(BOOM, M, 0.35, 0.16)
			end)
		end
	end

	-- a energia absorvida e liberada com impacto colossal e nasce o buraco branco: imagem com lente gravitacional real
	-- (ray tracing) em 4 quadros cruzados suavemente (o disco gira), brilho, estrelas arrastadas
	FX["WhiteHoleMoon:hole"] = function(d, token)
		local c = castOf(token)
		local pos = d.pos
		local grow = tonumber(d.grow) or 2
		if typeof(pos) ~= "Vector3" or not c.data.me then
			return
		end
		local low = lowQ()
		local away, side = c.data.away, c.data.side
		local WH = { pos = pos, collapse = 0, size = 2300 }
		c.data.wh = WH
		local O = overlay(c)
		if O then
			O.frame.BackgroundTransparency = 1
		end
		-- liberacao: clarao, ondas, raios
		flashTo(c, W, 1, 0.03, 0.15, 0.9)
		camKick(c, 12)
		for i = 1, 4 do
			local tilt = CFrame.Angles(rad(rand() * 160), rad(rand() * 160), 0)
			task.delay(i * 0.05, function()
				VFXKit.shockRing(pos, 600 + i * 150, if i % 2 == 0 then CYAN else W, 1.4, tilt)
			end)
		end
		local shell = VFXKit.part("ReleaseShell", V3(1, 1, 1), CF(pos))
		shell.Shape = Enum.PartType.Ball
		shell.Material = Enum.Material.ForceField
		shell.Color = W
		shell.Parent = VFXKit.folder()
		VFXKit.animate(shell, 1.6, function(k)
			local dd = 2040 * ease3(k)
			shell.Size = V3(dd, dd, dd)
			shell.Transparency = 0.1 + 0.9 * k
		end)
		-- o buraco branco (billboard com a imagem renderizada); dois rotulos cruzando os quadros = rotacao suave
		local hP, hBB = bb("WhiteHoleImage", pos, 4, TX3.WhiteHole, W, 2.2)
		own(token, hP)
		local labA = hBB:FindFirstChildOfClass("ImageLabel")
		labA.ImageRectSize = Vector2.new(512, 512)
		local labB = labA:Clone()
		labB.Parent = hBB
		local function frameOff(i)
			i = i % 4
			return Vector2.new((i % 2) * 512, math.floor(i / 2) * 512)
		end
		local gP, gBB, gImg = bb("WhiteHoleGlow", pos, 4, TEX.Glow, Color3.fromRGB(240, 245, 255), 1.3)
		own(token, gP)
		gImg.ImageTransparency = 0.55
		local oh = own(token, part({ Transparency = 1, Size = V3(900, 20, 900), CFrame = CF(pos) }))
		local stars = emitter(oh, {
			Texture = TEX.Line or TEX.Spark, Color = ColorSequence.new(W, CYAN), Size = ns(8, 1), LightEmission = 1, Brightness = 3,
			Lifetime = NumberRange.new(1, 1.8), Speed = NumberRange.new(400, 800), Rate = 0, SpreadAngle = Vector2.new(4, 180),
			Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = NumberSequence.new(-5), EmissionDirection = Enum.NormalId.Right,
			Shape = Enum.ParticleEmitterShape.Disc,
		})
		local fps = 7
		every(token, 9, function(_, _, t)
			local g = ease3(t / grow)
			local sc = g * (1 - WH.collapse)
			local s = WH.size * sc + 0.1
			hBB.Size = UDim2.fromScale(s, s)
			local f = t * fps
			local i = math.floor(f)
			local fr = f - i
			labA.ImageRectOffset = frameOff(i)
			labB.ImageRectOffset = frameOff(i + 1)
			labA.ImageTransparency = 0
			labB.ImageTransparency = 1 - fr
			gBB.Size = UDim2.fromScale(s * 2.2, s * 2.2)
			oh.CFrame = CF(pos) * CFrame.Angles(0, t * 0.6, 0)
			stars.Rate = (if low then 30 else 90) * sc
		end)
		local t0 = os.clock()
		camShot(c, function()
			local t = os.clock() - t0
			local dist = 2600 - 300 * smooth(t / 2)
			return CFrame.lookAt(pos - away * dist + side * (120 * sin(t * 0.3)) + V3(0, 60, 0), pos)
		end, 2, true)
		c.data.fov = 66
		sfx(BOOM, pos, 1, 0.2)
		sfx(BOOM, pos, 1, 0.3)
		sfx(WHOOSH, pos, 1, 0.25)
	end

	-- o buraco branco gira: planos de escala (o personagem minusculo diante dele)
	FX["WhiteHoleMoon:spin"] = function(d, token)
		local c = castOf(token)
		local WH = c.data.wh
		if not WH or not c.data.me then
			return
		end
		local ch = c.data.char
		local away, side = c.data.away, c.data.side
		local pos = WH.pos
		camScript(c, {
			{ 0, function(t)
				return CFrame.lookAt(pos - away * (2300 + t * 60) - side * 500 + V3(0, 140, 0), pos)
			end, 2, true, 60 },
			{ 2.0, function()
				local rpp = rootOf(ch)
				local base = if rpp then rpp.Position else pos - away * 600
				-- atras do personagem, de longe o bastante: ele minusculo diante do buraco branco
				local fw = (pos - base).Unit
				local sd = fw:Cross(V3(0, 1, 0)).Unit
				return CFrame.lookAt(base - fw * 60 + sd * 20 + V3(0, 9, 0), base:Lerp(pos, 0.5))
			end, 3, true, 62 },
		})
		sfx(WHOOSH, pos, 0.8, 0.22)
	end

	-- a mao se fecha: o buraco branco absorve tudo (rochas, luz, estrelas) e encolhe num ponto
	FX["WhiteHoleMoon:collapse"] = function(d, token)
		local c = castOf(token)
		local WH = c.data.wh
		local dur = tonumber(d.dur) or 1.6
		if not WH or not c.data.me then
			return
		end
		local low = lowQ()
		local pos = WH.pos
		every(token, dur, function(a)
			WH.collapse = a ^ 2.2
			c.data.handScale = 1 + 2.5 * a
		end)
		local DH = c.data.darkHand
		if DH then
			VFXKit.impact(DH.h.Position, BLOOD, 1.2)
			DH.blk.Rate = 0
			DH.red.Rate = 0
		end
		local sh = own(token, part({ Transparency = 1, Size = V3(5000, 5000, 5000), CFrame = CF(pos) }))
		local suck = emitter(sh, {
			Texture = TEX.Line or TEX.Spark, Color = ColorSequence.new(W, CYAN), Size = ns(12, 2), Lifetime = NumberRange.new(0.5, 0.7),
			Speed = NumberRange.new(-7000, -5000), LightEmission = 1, Brightness = 4, Shape = Enum.ParticleEmitterShape.Sphere,
			ShapeInOut = Enum.ParticleEmitterShapeInOut.InAndOut, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
			Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = NumberSequence.new(-5), Rate = if low then 80 else 240,
		})
		task.delay(dur, function()
			suck.Rate = 0
		end)
		local O = overlay(c)
		if O then
			O.frame.BackgroundColor3 = Color3.new(0, 0, 0)
			every(token, dur, function(a)
				O.frame.BackgroundTransparency = 1 - 0.6 * a * a
			end)
		end
		local away, side = c.data.away, c.data.side
		camScript(c, {
			{ 0, function()
				local p = handPos(c)
				if not p then
					return nil
				end
				local fw = (pos - p).Unit
				local sd = fw:Cross(V3(0, 1, 0)).Unit
				return CFrame.lookAt(p + fw * 7 - sd * 2.5 + V3(0, 0.8, 0), p)
			end, 12, true, 46 },
			{ 0.5, function(t)
				return CFrame.lookAt(pos - away * (2200 - t * 500) + side * 200 + V3(0, 80, 0), pos)
			end, 4, true, 62 },
		})
		sfx(WHOOSH, pos, 1, 0.18)
		sfx(SWING, pos, 1, 0.4)
	end

	-- hipernova: explosao de magnitude imensuravel (referencias: rompimento do choque, ondas esfericas, aneis triplos
	-- como na SN 1987A, jatos bipolares, filamentos do remanescente, raios em cruz) que clareia a tela inteira
	FX["WhiteHoleMoon:blast"] = function(d, token)
		local c = castOf(token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" or not c.data.me then
			return
		end
		local low = lowQ()
		local away, side = c.data.away, c.data.side
		local WH = c.data.wh
		if WH then
			WH.collapse = 1
		end
		if c.data.darkHand then
			c.data.darkHand.orb:Destroy()
		end
		local O = overlay(c)
		if O then
			O.frame.BackgroundColor3 = W
			every(token, 2.4, function(_, _, t)
				O.frame.BackgroundTransparency = if t < 0.35 then 0 else clamp((t - 0.35) / 2, 0, 1)
			end)
		end
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "HypernovaCC"
		cc.Parent = Lighting
		own(token, cc)
		every(token, 4.5, function(a, _, t)
			local f = math.exp(-t * 0.8)
			cc.Brightness = 0.6 * f
			cc.Contrast = 0.2 * f
			cc.TintColor = W:Lerp(Color3.fromRGB(255, 240, 225), f)
		end)
		VFXKit.hitStop(0.25)
		camKick(c, 18)
		local axis = (V3(0, 1, 0) + side * 0.25).Unit
		-- nucleo e raios em cruz
		local core = VFXKit.part("HypernovaCore", V3(1, 1, 1), CF(pos))
		core.Shape = Enum.PartType.Ball
		core.Material = Enum.Material.Neon
		core.Color = W
		core.Parent = VFXKit.folder()
		VFXKit.animate(core, 4, function(k)
			local s = math.min(2040, 1800 * ease3(k / 0.12) * (1 - k) ^ 0.7 + 1)
			core.Size = V3(s, s, s)
			core.Color = W:Lerp(Color3.fromRGB(170, 210, 255), k)
			core.Transparency = 0.02 + 0.98 * k ^ 1.3
		end)
		local spP, spBB, spImg = bb("HypernovaSpikes", pos, 4, TX3.Star, W, 6)
		own(token, spP)
		local sp2P, sp2BB, sp2Img = bb("HypernovaSpikes2", pos, 4, TX3.Star, Color3.fromRGB(200, 225, 255), 4)
		own(token, sp2P)
		every(token, 5, function(a, _, t)
			local s = 26000 * ease3(t / 0.4) * (1 - a) ^ 0.5 + 1
			spBB.Size = UDim2.fromScale(s, s)
			spImg.Rotation = t * 4
			spImg.ImageTransparency = a ^ 1.2
			sp2BB.Size = UDim2.fromScale(s * 0.7, s * 0.7)
			sp2Img.Rotation = 45 - t * 6
			sp2Img.ImageTransparency = a ^ 1.1
		end)
		-- ondas esfericas
		for i = 1, 3 do
			local sh = VFXKit.part("HypernovaShell", V3(1, 1, 1), CF(pos))
			sh.Shape = Enum.PartType.Ball
			sh.Material = Enum.Material.ForceField
			sh.Color = ({ W, CYAN, Color3.fromRGB(255, 200, 150) })[i]
			sh.Parent = VFXKit.folder()
			task.delay((i - 1) * 0.2, function()
				VFXKit.animate(sh, 3.5, function(k)
					local dd = 2040 * ease3(k)
					sh.Size = V3(dd, dd, dd)
					sh.Transparency = 0.05 + 0.95 * k
				end)
			end)
		end
		-- remanescente: filamentos expandindo (laranja/vermelho por fora, azul por dentro)
		local nP, nBB, nImg = bb("HypernovaNebula", pos, 4, TX3.Nebula, W, 2.6)
		own(token, nP)
		every(token, 6, function(a, _, t)
			local s = 9000 * ease3(t / 3.5) + 1
			nBB.Size = UDim2.fromScale(s, s)
			nImg.Rotation = t * 3
			nImg.ImageTransparency = 0.05 + 0.95 * clamp((a - 0.45) / 0.55, 0, 1)
		end)
		-- aneis triplos (equatorial + dois externos ao longo do eixo)
		local ringDefs = { { off = 0, col = Color3.fromRGB(255, 220, 230), s = 1 }, { off = 700, col = Color3.fromRGB(255, 150, 170), s = 0.8 },
			{ off = -700, col = Color3.fromRGB(255, 150, 170), s = 0.8 } }
		for i, RD in ipairs(ringDefs) do
			local cf0 = CFrame.fromMatrix(pos + axis * RD.off, side, axis)
			local rp, labels = VFXKit.plane("HypernovaRing", cf0, Vector2.new(1, 1), TEX.Ring, RD.col, 3)
			for _, l in ipairs(labels) do
				l.Parent.MaxDistance = 1e6
			end
			own(token, rp)
			task.delay(0.2 + i * 0.1, function()
				every(token, 4.5, function(a, _, t)
					local s = math.min(2048, 2048 * RD.s * ease3(t / 1.6)) + 0.1
					rp.Size = V3(s, 0.05, s)
					rp.CFrame = cf0
					for _, l in ipairs(labels) do
						l.ImageTransparency = 0.1 + 0.9 * clamp((a - 0.4) / 0.6, 0, 1)
					end
				end)
			end)
		end
		-- jatos bipolares
		local host = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CFrame.identity }))
		local jets = {}
		for i, sg in ipairs({ 1, -1 }) do
			local a0 = Instance.new("Attachment")
			a0.Parent = host
			local a1 = Instance.new("Attachment")
			a1.Parent = host
			local bm = Instance.new("Beam")
			bm.Attachment0, bm.Attachment1 = a0, a1
			bm.Texture = TEX.Glow
			bm.TextureMode = Enum.TextureMode.Stretch
			bm.LightEmission = 1
			bm.Brightness = 4
			bm.FaceCamera = true
			bm.Color = ColorSequence.new(W, Color3.fromRGB(170, 200, 255))
			bm.Parent = host
			jets[i] = { b = bm, a0 = a0, a1 = a1, s = sg }
		end
		every(token, 4, function(a)
			local g = ease3(a / 0.3)
			for _, J in ipairs(jets) do
				J.a0.Position = pos
				J.a1.Position = pos + axis * J.s * 9000 * g
				J.b.Width0 = 700 * (1 - a) + 0.1
				J.b.Width1 = 120 * (1 - a) + 0.1
			end
		end)
		-- poeira estelar
		local sh2 = own(token, part({ Transparency = 1, Size = V3(400, 400, 400), CFrame = CF(pos) }))
		local glit = emitter(sh2, {
			Texture = TEX.Glow, Color = ColorSequence.new(W, CYAN, Color3.fromRGB(255, 190, 150)), Size = ns(30, 4), LightEmission = 1, Brightness = 5,
			Lifetime = NumberRange.new(2.5, 4), Speed = NumberRange.new(900, 2200), Drag = 0.8, SpreadAngle = Vector2.new(180, 180),
			Shape = Enum.ParticleEmitterShape.Sphere,
		})
		glit:Emit(if low then 80 else 220)
		sfx(BOOM, pos, 1, 0.15)
		sfx(BOOM, pos, 1, 0.22)
		sfx(HIT, pos, 1, 0.3)
		local t0 = os.clock()
		camShot(c, function()
			local t = os.clock() - t0
			local dist = 2600 + 1500 * t
			return CFrame.lookAt(pos - away * dist + side * dist * 0.3 + V3(0, dist * 0.18, 0), pos)
		end, 3, true)
		c.data.fov = 78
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
				-- enquanto a posicao do servidor ainda nao chegou (personagem la no espaco), usa a posicao de casa
				local me = rpp.Position
				if typeof(home) == "Vector3" and (me - home).Magnitude > 200 then
					me = home
				end
				local tp = if typeof(tH) == "Vector3" then tH else me + rpp.CFrame.LookVector * 10
				local dir = ((tp - me) * V3(1, 0, 1))
				dir = if dir.Magnitude > 0.1 then dir.Unit else rpp.CFrame.LookVector
				local sd = dir:Cross(V3(0, 1, 0))
				return CFrame.lookAt(me - dir * 15 + sd * 5 + V3(0, 6, 0), me:Lerp(tp, 0.6) + V3(0, 2, 0))
			end, 6, true)
			c.data.fov = 66
			if O then
				local readyT
				every(token, 2.2, function(_, _, t)
					local rpp = rootOf(ch)
					if not readyT and (t > 1.2 or (rpp and typeof(home) == "Vector3" and (rpp.Position - home).Magnitude < 80)) then
						readyT = t
					end
					local e = if readyT then ease3(clamp((t - readyT) / 0.8, 0, 1)) else 0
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
