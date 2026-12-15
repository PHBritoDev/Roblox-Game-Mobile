--!nolint
-- Efeitos das habilidades do VULCAO (evo 3 e 4). Separado do EvoAbilitiesFX por causa do limite de 200k caracteres
-- por script do Roblox. Recebe do script principal as utilidades compartilhadas (registro de conjuracao, limpeza,
-- particulas, sons, camera) e registra os handlers em FX.
return function(E)
	local castOf = E.castOf
	local own = E.own
	local ownConn = E.ownConn
	local cleanup = E.cleanup
	local part = E.part
	local tw = E.tw
	local kill = E.kill
	local every = E.every
	local emitter = E.emitter
	local ns = E.ns
	local cs = E.cs
	local light = E.light
	local rootOf = E.rootOf
	local bladeEnds = E.bladeEnds
	local handPos = E.handPos
	local near = E.near
	local shake = E.shake
	local sfx = E.sfx
	local isMe = E.isMe
	local fovKick = E.fovKick
	local rock = E.rock
	local toss = E.toss
	local debris = E.debris
	local blast = E.blast
	local addTrail = E.addTrail
	local ripplePulse = E.ripplePulse
	local RunService = E.RunService
	local TweenService = E.TweenService
	local Workspace = E.Workspace
	local Debris = E.Debris
	local VFXKit = E.VFXKit
	local TEX = E.TEX
	local SFX = E.SFX
	local V3 = E.V3
	local CF = E.CF
	local rad = E.rad
	local sin = E.sin
	local cos = E.cos
	local clamp = E.clamp
	local rand = E.rand
	local folder = E.folder
	local casts = E.casts
	local LUNGE = E.LUNGE
	local BOOM = E.BOOM
	local WHOOSH = E.WHOOSH
	local FX = E.FX
	local MAGMA = E.MAGMA
	local MAGMA_Y = E.MAGMA_Y
	local MAGMA_D = E.MAGMA_D

	-- ========== 3) VULCAO — Investida Vulcanica ==========
	-- Peso: agachamento que racha o chao e acende fendas; salto alto em direcao ao alvo com a arma se tornando magma
	-- durante o voo (gotas derretidas caindo, fitas de fogo espiralando, aneis de calor convergindo) e marca de pouso no
	-- chao. Pouso: fissura em estrela com lava pulsando, rochas erguidas em anel, geiseres de lava em sequencia para
	-- fora, onda de pressao de calor, coluna de fumaca e cinzas. Chao fica queimado por alguns segundos.
	local ROCK = Color3.fromRGB(30, 24, 24)
	local LAVA_HOT = Color3.fromRGB(255, 132, 34)
	local function lowQv()
		local ok, q = pcall(function()
			return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
		end)
		return ok and q > 0 and q <= 3
	end
	local function gY(pos, ignore)
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = { folder, VFXKit.folder(), Workspace:FindFirstChild("DreamcoreRPGEnemies") or folder, ignore or folder }
		local hit = Workspace:Raycast(pos + V3(0, 8, 0), V3(0, -40, 0), rp)
		return if hit then hit.Position.Y + 0.1 else pos.Y - 2.8
	end
	-- geiser de lava: coluna de fogo em flipbook + jato de gotas incandescentes + anel no chao
	local function geyser(token, pos, h, low)
		if not VFXKit.budgetOk(pos) then
			return
		end
		local host = own(token, part({ Transparency = 1, Size = V3(2.5, 0.5, 2.5), CFrame = CF(pos) }))
		local col = emitter(host, {
			Texture = TEX.AuraFlame, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
			Color = cs(MAGMA_Y, MAGMA), Size = ns(3.2, 4.5, 1.5), Transparency = ns(0, 0.3, 1), Lifetime = NumberRange.new(0.45, 0.7),
			Speed = NumberRange.new(h * 1.4, h * 1.9), Acceleration = V3(0, -h * 1.2, 0), SpreadAngle = Vector2.new(8, 8), Brightness = 4,
			Shape = Enum.ParticleEmitterShape.Disc, EmissionDirection = Enum.NormalId.Top,
		})
		col:Emit(if low then 6 else 12)
		for _ = 1, (if low then 3 else 6) do
			local dr = own(token, part({ Size = V3(0.55, 0.55, 0.55), Color = MAGMA_Y, CFrame = CF(pos + V3(0, 0.5, 0)) }))
			local sm = Instance.new("SpecialMesh")
			sm.MeshType = Enum.MeshType.Sphere
			sm.Scale = V3(1, 1.6, 1)
			sm.Parent = dr
			toss(token, dr, V3(rand() * 2 - 1, 2.2 + rand(), rand() * 2 - 1) * (h * 0.9), 0.95)
		end
		VFXKit.shockRing(pos + V3(0, 0.2, 0), 4.5, MAGMA, 0.35)
		VFXKit.emit("Embers", pos + V3(0, 1, 0), 10, MAGMA)
		local l = light(host, MAGMA, 12, 2.5)
		tw(l, 0.6, { Brightness = 0 })
		kill(host, 0.9)
	end
	-- CRATERA REAL (tecnica "battlegrounds crater"/Rock Module do DevForum): raycast le o MATERIAL e a COR do chao
	-- atingido; o chao se parte em placas (crosta do proprio chao + corpo de terra/rocha por baixo) que saltam em anel
	-- inclinadas para fora, ficam alguns segundos e afundam de volta; detritos do mesmo solo voam em arco, quicam e
	-- assentam; poeira na cor da terra. Identidade vulcanica: brilho de magma so nas frestas na base das placas.
	local function groundInfo(pos, ignore)
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = { folder, VFXKit.folder(), Workspace:FindFirstChild("DreamcoreRPGEnemies") or folder, ignore or folder }
		local hit = Workspace:Raycast(pos + V3(0, 8, 0), V3(0, -40, 0), rp)
		if not hit then
			return pos.Y - 2.8, Enum.Material.Ground, Color3.fromRGB(86, 70, 58)
		end
		local mat = hit.Material
		local col
		if hit.Instance:IsA("Terrain") then
			local ok, c = pcall(function()
				return Workspace.Terrain:GetMaterialColor(mat)
			end)
			col = if ok then c else Color3.fromRGB(86, 70, 58)
		else
			col = hit.Instance.Color
		end
		return hit.Position.Y, mat, col
	end
	local EARTH = Color3.fromRGB(64, 48, 40)
	local function earthOf(col)
		-- corpo da placa: terra escura puxando levemente o tom do chao
		return EARTH:Lerp(col, 0.18)
	end
	local function crater(token, center, R, opts)
		opts = opts or {}
		local low = opts.low
		local life = opts.life or 3
		local hot = opts.hot ~= false
		local _, mat, col = groundInfo(center, opts.ignore)
		local earth = earthOf(col)
		local dustCol = col:Lerp(Color3.fromRGB(150, 130, 112), 0.55)
		local rings = opts.rings or { { r = R * 0.5, n = if low then 5 else 8, s = 0.75 }, { r = R, n = if low then 7 else 12, s = 1 } }
		local plates = {}
		for ri, rg in ipairs(rings) do
			for i = 1, rg.n do
				local ang = (i + rand() * 0.5) / rg.n * math.pi * 2 + ri * 0.4
				local dirv = V3(cos(ang), 0, sin(ang))
				local p = center + dirv * (rg.r * (0.88 + rand() * 0.24))
				local gy2 = groundInfo(p, opts.ignore)
				local sz = R * 0.34 * rg.s * (0.75 + rand() * 0.5)
				local wv = sz * (0.8 + rand() * 0.5)
				local lv = sz * (0.6 + rand() * 0.4)
				local th = sz * (0.35 + rand() * 0.15)
				local body = own(token, part({ Size = V3(wv, th, lv), Color = earth, Material = Enum.Material.Slate }))
				local skin = own(token, part({ Size = V3(wv * 1.02, th * 0.28, lv * 1.02), Color = col, Material = mat }))
				body.Material = Enum.Material.Slate
				skin.Material = mat
				local glow = nil
				if hot and not low then
					glow = own(token, part({ Size = V3(wv * 0.9, 0.12, 0.35), Color = MAGMA, Transparency = 0.15 }))
				end
				-- inclinada para fora: a borda voltada ao centro sobe (o chao foi empurrado de dentro para fora)
				local tilt = rad(22 + rand() * 26) * (if ri == 1 then 1.25 else 1)
				local yaw = rad(rand() * 24 - 12)
				local base = CFrame.lookAt(V3(p.X, gy2, p.Z), V3(center.X, gy2, center.Z)) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(tilt, 0, rad(rand() * 14 - 7))
				table.insert(plates, { body = body, skin = skin, glow = glow, base = base, th = th, lv = lv, delay = (ri - 1) * 0.05 + rand() * 0.04 })
			end
		end
		local t0 = os.clock()
		local conn
		conn = RunService.Heartbeat:Connect(function()
			local t = os.clock() - t0
			if t > life + 0.1 then
				conn:Disconnect()
				for _, P in ipairs(plates) do
					P.body:Destroy()
					P.skin:Destroy()
					if P.glow then
						P.glow:Destroy()
					end
				end
				return
			end
			for _, P in ipairs(plates) do
				local lt = t - P.delay
				local k = clamp(lt / 0.11, 0, 1)
				-- sobe com sobra (ease-out-back) e treme ao assentar
				local back = 1 + 2.4 * (k - 1) ^ 3 + 1.4 * (k - 1) ^ 2
				local settle = if lt > 0.11 and lt < 0.4 then sin((lt - 0.11) * 60) * 0.04 * (1 - (lt - 0.11) / 0.29) else 0
				local sink = clamp((t - (life - 0.7)) / 0.7, 0, 1)
				local y = -P.th * 1.6 * (1 - back) - sink * (P.th + P.lv * 0.6) + settle
				local cf = P.base * CF(0, y + P.th * 0.2, 0)
				P.body.CFrame = cf
				P.skin.CFrame = cf * CF(0, P.th * 0.5, 0)
				if P.glow then
					-- fresta de magma na base da placa (lado voltado ao centro), esfria com o tempo
					P.glow.CFrame = P.base * CF(0, -P.th * 0.1 + y * 0.3, -P.lv * 0.5)
					local cool = clamp(t / life, 0, 1)
					P.glow.Color = Color3.fromRGB(255, 150, 50):Lerp(MAGMA_D, cool)
					P.glow.Transparency = if lt < 0 then 1 else 0.15 + 0.85 * cool ^ 1.5
				end
			end
		end)
		ownConn(token, conn)
		-- centro: depressao escura (solo compactado) + poeira na cor da terra
		local pit = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.2, R * 0.9, R * 0.9), Color = earth:Lerp(Color3.new(0, 0, 0), 0.35), Material = Enum.Material.Slate,
			CFrame = CF(V3(center.X, center.Y + 0.04, center.Z)) * CFrame.Angles(0, 0, math.pi / 2) }))
		pit.Material = Enum.Material.Slate
		task.delay(life - 0.5, function()
			if pit.Parent then
				tw(pit, 0.5, { Transparency = 1 })
			end
		end)
		VFXKit.emit("Smoke", center + V3(0, 1, 0), if low then 6 else 12, dustCol)
		for i = 1, (if low then 3 else 6) do
			local ang = i / 6 * math.pi * 2
			VFXKit.emit("Smoke", center + V3(cos(ang) * R * 0.8, 0.8, sin(ang) * R * 0.8), 2, dustCol)
		end
		-- detritos do mesmo solo: arco balistico, quicam uma vez e assentam
		for _ = 1, (opts.debris or (if low then 5 else 10)) do
			local s = R * 0.07 * (0.6 + rand() * 0.9)
			local chunk = own(token, part({ Size = V3(s, s * (0.6 + rand() * 0.5), s * (0.7 + rand() * 0.6)), Color = if rand() < 0.5 then col else earth, Material = Enum.Material.Slate }))
			chunk.Material = if rand() < 0.5 then mat else Enum.Material.Slate
			local p0 = center + V3(rand() * 2 - 1, 0.6, rand() * 2 - 1)
			local v = V3(rand() * 2 - 1, 0, rand() * 2 - 1)
			v = (if v.Magnitude > 0.01 then v.Unit else V3(1, 0, 0)) * (R * (0.9 + rand() * 1.2)) + V3(0, R * (1.2 + rand() * 0.8), 0)
			local spin = V3(rand() * 12 - 6, rand() * 12 - 6, rand() * 12 - 6)
			local pos, vel, landed, rest = p0, v, false, nil
			local gyCache, nextGroundAt = nil, 0
			local c0 = os.clock()
			local cc
			cc = RunService.Heartbeat:Connect(function(dt)
				local t = os.clock() - c0
				if t > life or not chunk.Parent then
					cc:Disconnect()
					if chunk.Parent then
						chunk:Destroy()
					end
					return
				end
				if not landed then
					vel += V3(0, -70 * dt, 0)
					pos += vel * dt
					if vel.Y < 0 and t >= (nextGroundAt or 0) then
						nextGroundAt = t + 0.06
						gyCache = groundInfo(pos, opts.ignore)
					end
					local gy3 = gyCache or -math.huge
					if pos.Y <= gy3 + s * 0.4 and vel.Y < 0 then
						if math.abs(vel.Y) > 14 then
							vel = V3(vel.X * 0.45, -vel.Y * 0.32, vel.Z * 0.45) -- quica
							VFXKit.emit("Smoke", pos, 1, dustCol)
						else
							landed = true
							rest = CF(V3(pos.X, gy3 + s * 0.25, pos.Z)) * CFrame.Angles(rand() * 0.6, rand() * 6, rand() * 0.6)
						end
						pos = V3(pos.X, gy3 + s * 0.4, pos.Z)
					end
					chunk.CFrame = CF(pos) * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
				else
					local sink = clamp((t - (life - 0.6)) / 0.6, 0, 1)
					chunk.CFrame = rest * CF(0, -sink * s, 0)
				end
			end)
			ownConn(token, cc)
		end
	end

	FX["VolcanicLeap:crouch"] = function(d, token)
		local root = rootOf(d.char)
		if not root then
			return
		end
		local y = gY(root.Position, d.char)
		local g = V3(root.Position.X, y, root.Position.Z)
		-- o chao cede: fendas curtas sob os pes e anel de calor
		crater(token, g, 3.4, { low = lowQv(), life = 1.8, debris = 3, ignore = d.char, rings = { { r = 3.4, n = if lowQv() then 4 else 6, s = 1 } } })
		VFXKit.emit("Embers", g + V3(0, 0.5, 0), 14, MAGMA)
		VFXKit.emit("Smoke", g + V3(0, 0.5, 0), 3, Color3.fromRGB(80, 64, 58))
		local _, _, w = bladeEnds(d.char)
		if w then
			local wl = own(token, light(w, MAGMA, 10, 0))
			tw(wl, 0.35, { Brightness = 3 })
		end
		sfx(BOOM, g, 0.35, 0.5)
		sfx(WHOOSH, g, 0.45, 0.6)
		if isMe(d) then
			VFXKit.shake(0.18)
		end
	end

	FX["VolcanicLeap:leap"] = function(d, token)
		local char = d.char
		local dur = tonumber(d.dur) or 1
		local root = rootOf(char)
		if not root then
			return
		end
		local low = lowQv()
		local to = if typeof(d.to) == "Vector3" then d.to else root.Position
		local ly = gY(to, char)
		local landG = V3(to.X, ly, to.Z)
		local c = castOf(token)
		c.data.landG = landG
		-- decolagem: chao estoura
		local g0 = V3(root.Position.X, gY(root.Position, char), root.Position.Z)
		VFXKit.shockRing(g0 + V3(0, 0.3, 0), 12, MAGMA, 0.45)
		VFXKit.emit("Smoke", g0 + V3(0, 0.6, 0), 8, Color3.fromRGB(80, 64, 58))
		crater(token, g0, 5, { low = low, life = 2.2, debris = if low then 3 else 6, ignore = char, rings = { { r = 5, n = if low then 5 else 8, s = 1 } } })
		sfx(BOOM, g0, 0.55, 0.7)
		-- marca de pouso: circulo de calor que se fecha ate o impacto (leitura clara do golpe)
		local mark, mL = VFXKit.plane("VolcLandMark", CF(landG + V3(0, 0.15, 0)), Vector2.new(30, 30), TEX.Ring, MAGMA, 2.2)
		own(token, mark)
		local mark2, mL2 = VFXKit.plane("VolcLandMark2", CF(landG + V3(0, 0.18, 0)), Vector2.new(10, 10), TEX.Crack, MAGMA_Y, 1.6)
		own(token, mark2)
		-- corpo em chamas + rastro
		local host = own(token, part({ Transparency = 1, Size = V3(2, 4, 2), CFrame = root.CFrame }))
		local fire = emitter(host, {
			Texture = TEX.AuraFlame, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.Loop,
			FlipbookFramerate = NumberRange.new(24, 30), Color = cs(MAGMA_Y, MAGMA), Size = ns(2.2, 3, 0), Transparency = ns(0.1, 0.4, 1),
			Lifetime = NumberRange.new(0.25, 0.45), Rate = 30, Speed = NumberRange.new(1, 4), Shape = Enum.ParticleEmitterShape.Box,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, Brightness = 3,
		})
		addTrail(token, host, MAGMA_Y, MAGMA, 0.45, 1.6)
		local l = light(host, MAGMA, 20, 2)
		-- fitas de fogo espiralando em volta do corpo
		local ribbons = {}
		for i = 1, (if low then 1 else 2) do
			local rh = own(token, part({ Transparency = 1, Size = V3(0.3, 0.3, 0.3), CFrame = root.CFrame }))
			local a0 = Instance.new("Attachment")
			a0.Position = V3(0, 0.6, 0)
			a0.Parent = rh
			local a1 = Instance.new("Attachment")
			a1.Position = V3(0, -0.6, 0)
			a1.Parent = rh
			local tr = Instance.new("Trail")
			tr.Attachment0, tr.Attachment1 = a0, a1
			tr.Texture = TEX.Trail
			tr.LightEmission = 1
			tr.Brightness = 3
			tr.Lifetime = 0.35
			tr.Color = ColorSequence.new(MAGMA_Y, MAGMA)
			tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
			tr.FaceCamera = true
			tr.Parent = rh
			ribbons[i] = { p = rh, off = i * math.pi }
		end
		-- arma virando magma: chamas no gume e gotas derretidas caindo
		local _, _, w = bladeEnds(char)
		local wFire, wl
		if w then
			wFire = own(token, emitter(w, {
				Texture = TEX.AuraFlame, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.Loop,
				FlipbookFramerate = NumberRange.new(24, 30), Color = cs(MAGMA_Y, MAGMA), Size = ns(1.2, 1.8, 0), Transparency = ns(0.1, 0.4, 1),
				Lifetime = NumberRange.new(0.2, 0.35), Rate = 0, Speed = NumberRange.new(0.5, 2), Shape = Enum.ParticleEmitterShape.Box, Brightness = 3.5,
			}))
			wl = own(token, light(w, MAGMA_Y, 14, 0))
		end
		local dropAcc, ringIdx = 0, 0
		every(token, dur, function(a, dt, t)
			local rp = rootOf(char)
			if rp then
				host.CFrame = rp.CFrame
				for _, R in ipairs(ribbons) do
					local ang = R.off + t * 14
					R.p.CFrame = CF(rp.Position + V3(cos(ang) * 3, sin(t * 9 + R.off) * 1.6, sin(ang) * 3))
				end
			end
			fire.Rate = 30 + 60 * a
			l.Brightness = 2 + 4 * a
			if wFire then
				wFire.Rate = 20 + 70 * a
			end
			if wl then
				wl.Brightness = 1 + 6 * a
			end
			-- aneis de calor convergindo na arma (a carga e visivel no ar)
			local ri = math.floor(a * 3)
			if ri > ringIdx and ri <= 2 and w then
				ringIdx = ri
				local b0, tip = bladeEnds(char)
				local cam = Workspace.CurrentCamera
				local n = if cam then (cam.CFrame.Position - tip).Unit else V3(0, 0, 1)
				local rp2, rl2 = VFXKit.plane("VolcChargeRing", CFrame.fromMatrix(tip, n:Cross(V3(0, 1, 0)).Unit, n), Vector2.new(14, 14), TEX.Ring, MAGMA_Y, 3)
				VFXKit.animate(rp2, 0.35, function(k)
					local s = 14 * (1 - k) + 1
					rp2.Size = V3(s, 0.05, s)
					local _, tp2 = bladeEnds(char)
					rp2.CFrame = CFrame.fromMatrix(tp2, n:Cross(V3(0, 1, 0)).Unit, n)
					for _, img in ipairs(rl2) do
						img.ImageTransparency = 0.2 + 0.8 * (1 - k)
					end
				end)
				sfx(WHOOSH, tip, 0.35, 0.8 + 0.2 * ri)
			end
			-- gotas de magma pingando da lamina
			dropAcc += dt
			if w and dropAcc > (if low then 0.12 else 0.05) then
				dropAcc = 0
				local b0, tip = bladeEnds(char)
				local dp = own(token, part({ Size = V3(0.4, 0.4, 0.4), Color = MAGMA_Y, CFrame = CF(b0:Lerp(tip, rand())) }))
				local sm = Instance.new("SpecialMesh")
				sm.MeshType = Enum.MeshType.Sphere
				sm.Scale = V3(0.8, 1.5, 0.8)
				sm.Parent = dp
				toss(token, dp, V3(rand() * 4 - 2, -4, rand() * 4 - 2), 0.6)
			end
			-- marca de pouso fechando
			local s = 30 - 16 * a
			mark.Size = V3(s, 0.05, s)
			mark.CFrame = CF(landG + V3(0, 0.15, 0)) * CFrame.Angles(0, t * 2, 0)
			for _, img in ipairs(mL) do
				img.ImageTransparency = 0.75 - 0.5 * a
			end
			mark2.Size = V3(6 + 8 * a, 0.05, 6 + 8 * a)
			for _, img in ipairs(mL2) do
				img.ImageTransparency = 0.85 - 0.5 * a
			end
		end, function()
			fire.Enabled = false
			kill(host, 0.6)
			for _, R in ipairs(ribbons) do
				kill(R.p, 0.4)
			end
			mark:Destroy()
			mark2:Destroy()
		end)
		sfx(WHOOSH, root.Position, 0.7, 0.75)
		if isMe(d) then
			fovKick(8, 0.3, dur - 0.4, 0.4)
		end
	end

	FX["VolcanicLeap:impact"] = function(d, token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local low = lowQv()
		local me = isMe(d)
		-- fendas e rochas duram mais que a trava: a conjuracao fica viva e limpa sozinha depois
		castOf(token).keep = true
		task.delay(3.6, function()
			cleanup(token)
		end)
		local y = gY(pos, d.char)
		local g = V3(pos.X, y, pos.Z)
		local R = tonumber(d.r) or 15
		-- 1) clarão, faiscas e fumaça
		VFXKit.impact(g + V3(0, 2, 0), MAGMA, 3)
		VFXKit.screenFlash(MAGMA_Y, if me then 0.3 else 0.08, 0.22)
		VFXKit.emit("Embers", g + V3(0, 1, 0), if low then 20 else 45, MAGMA)
		VFXKit.emit("Smoke", g + V3(0, 1, 0), if low then 8 else 16, Color3.fromRGB(70, 56, 50))
		-- 2) o chao se parte: cratera com placas do proprio chao em dois aneis, magma nas frestas, detritos e poeira
		crater(token, g, R * 0.95, { low = low, life = 3.2, ignore = d.char })
		-- 3) onda de pressao de calor rente ao chao
		VFXKit.shockRing(g + V3(0, 0.4, 0), R * 1.5, MAGMA, 0.5)
		task.delay(0.1, function()
			VFXKit.shockRing(g + V3(0, 0.6, 0), R * 2.1, MAGMA_D, 0.65)
		end)
		-- 4) geiseres em sequencia, de dentro para fora (coreografia)
		local nG = if low then 3 else 6
		for i = 1, nG do
			local ang = rand() * math.pi * 2
			local dist = R * (0.35 + 0.5 * (i / nG))
			local p = g + V3(cos(ang), 0, sin(ang)) * dist
			task.delay(0.12 + i * 0.08, function()
				geyser(token, V3(p.X, gY(p, d.char), p.Z), 12 + rand() * 6, low)
				shake(p, 0.25)
			end)
		end
		-- 5) coluna de fumaça/cinza
		local sh = own(token, part({ Transparency = 1, Size = V3(4, 1, 4), CFrame = CF(g + V3(0, 1, 0)) }))
		local ash = emitter(sh, {
			Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(110, 70, 50), Color3.fromRGB(40, 32, 30)), Size = ns(4, 9), Transparency = ns(0.35, 1),
			Lifetime = NumberRange.new(1.4, 2.2), Speed = NumberRange.new(10, 16), SpreadAngle = Vector2.new(18, 18), Acceleration = V3(0, 3, 0),
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40), LightEmission = 0.15, Shape = Enum.ParticleEmitterShape.Disc,
			EmissionDirection = Enum.NormalId.Top,
		})
		ash.LightEmission = 0.1
		ash:Emit(if low then 6 else 12)
		kill(sh, 2.5)
		-- 6) luz do impacto
		local fl = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(g + V3(0, 4, 0)) }))
		local L = light(fl, MAGMA, R * 1.6, 3.2)
		tw(L, 1.1, { Brightness = 0 })
		kill(fl, 1.2)
		shake(g, 1.9)
		if me then
			VFXKit.hitStop(0.09)
			VFXKit.speedLines(MAGMA_Y, 0.3, 0.5)
		end
		sfx(BOOM, g, 1, 0.7)
		sfx(SFX.WoodLand, g, 0.8, 0.55)
		task.delay(0.18, function()
			sfx(BOOM, g, 0.6, 0.95)
		end)
	end
	-- ========== 4) VULCAO — Esfera de Lava ==========
	-- Referencias: projeteis estilizados (carga -> viagem -> impacto), nucleo muito brilhante chamando o olhar, paleta
	-- de magma limitada (amarelo branco no nucleo -> laranja -> vermelho -> crosta quase preta). A esfera NAO e uma bola
	-- laranja: e um nucleo incandescente coberto por placas de crosta basaltica que giram em camadas e "respiram"
	-- (abrem frestas de luz), com chamas, gotas que pingam e luz tremeluzente. Forma-se na mao livre apontada ao alvo,
	-- alimentada por correntes de magma que sobem do chao.
	local CRUST = Color3.fromRGB(34, 20, 16)
	local CORE_HOT = Color3.fromRGB(255, 176, 70)
	local CORE_MID = Color3.fromRGB(255, 92, 18)
	local function fib(i, n)
		local y = 1 - (i - 0.5) / n * 2
		local r = math.sqrt(1 - y * y)
		local th = i * 2.39996
		return V3(cos(th) * r, y, sin(th) * r)
	end
	local function moltenOrb(token, R, low)
		local O = { R = R, k = 0, plates = {} }
		O.core = own(token, part({ Shape = Enum.PartType.Ball, Size = V3(R, R, R), Color = CORE_MID }))
		O.inner = own(token, part({ Shape = Enum.PartType.Ball, Size = V3(R, R, R), Color = CORE_HOT, Transparency = 0.2 }))
		O.glowP, O.glowBB, O.glowImg = VFXKit.billboard("MagmaOrbGlow", Vector3.zero, R * 4, TEX.Glow, MAGMA, 2.2)
		own(token, O.glowP)
		local n = if low then 12 else 26
		for i = 1, n do
			local cracked = i % 3 ~= 0
			local mat = if cracked then Enum.Material.CrackedLava else Enum.Material.Basalt
			local p = own(token, part({ Size = V3(1, 1, 1), Color = if cracked then Color3.fromRGB(120, 44, 26) else CRUST, Material = mat }))
			p.Material = mat
			O.plates[i] = { p = p, dir = fib(i, n), layer = i % 2, ph = rand() * 6, roll = rand() * 6, sz = V3(0.3 + rand() * 0.14, 0.16 + rand() * 0.06, 0.28 + rand() * 0.12) }
		end
		O.light = light(O.core, MAGMA, 14, 0)
		O.fire = emitter(O.core, {
			Texture = TEX.AuraFlame, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.Loop,
			FlipbookFramerate = NumberRange.new(24, 30), Color = cs(CORE_HOT, MAGMA), Size = ns(R * 0.7, R, 0), Transparency = ns(0.2, 0.5, 1),
			Lifetime = NumberRange.new(0.2, 0.35), Rate = 0, Speed = NumberRange.new(1, 3), Acceleration = V3(0, 6, 0), Brightness = 3,
		})
		own(token, O.fire)
		-- coloca a esfera: centro 'pos', escala k (0..1), tempo t
		function O.set(pos, k, t)
			O.pos, O.k = pos, k
			local r = R * math.max(0.05, k)
			local pulse = 1 + 0.05 * sin(t * 11)
			O.core.Size = V3(r, r, r) * 0.92 * pulse
			O.core.CFrame = CF(pos)
			O.inner.Size = V3(r, r, r) * 0.5
			O.inner.CFrame = CF(pos)
			O.glowP.CFrame = CF(pos)
			O.glowBB.Size = UDim2.fromScale(r * 3.2 * pulse, r * 3.2 * pulse)
			O.glowImg.ImageTransparency = clamp(0.75 - 0.35 * k, 0, 1)
			O.light.Brightness = 3.5 * k * (0.85 + 0.15 * sin(t * 23))
			O.light.Range = 8 + r * 4
			O.fire.Size = ns(r * 0.55, r * 0.8, 0)
			O.fire.Rate = (if low then 8 else 22) * k
			-- crosta em duas camadas girando em eixos diferentes; cada placa "respira" e abre frestas de luz
			local rotA = CFrame.Angles(t * 1.3, t * 2.1, 0)
			local rotB = CFrame.Angles(0, -t * 1.7, t * 1.1)
			local nP = #O.plates
			for i, P in ipairs(O.plates) do
				local vis = clamp(k * nP - (i - 1), 0, 1) -- as placas se fixam uma a uma durante a formacao
				local dir = ((if P.layer == 0 then rotA else rotB) * CF(P.dir)).Position
				local breathe = 0.5 + 0.09 * sin(t * 4.2 + P.ph)
				local pp = pos + dir * r * breathe * (0.6 + 0.4 * vis) + dir * (1 - vis) * r * 1.8
				P.p.Size = P.sz * r * (0.3 + 0.7 * vis)
				P.p.CFrame = CFrame.lookAt(pp, pp + dir) * CFrame.Angles(-math.pi / 2, 0, P.roll + t * 0.4)
				P.p.Transparency = 1 - vis
			end
		end
		function O.shatter(vel)
			-- a crosta vira fragmentos incandescentes por baixo
			for _, P in ipairs(O.plates) do
				if P.p.Parent then
					local dir = (P.p.Position - (O.pos or P.p.Position))
					dir = if dir.Magnitude > 0.01 then dir.Unit else V3(0, 1, 0)
					P.p.Color = CRUST:Lerp(MAGMA, 0.25)
					toss(token, P.p, dir * (26 + rand() * 18) + V3(0, 14, 0) + (vel or Vector3.zero) * 0.15, 0.95)
				end
			end
			O.plates = {}
			for _, p in ipairs({ O.core, O.inner, O.glowP }) do
				if p.Parent then
					p:Destroy()
				end
			end
		end
		return O
	end
	-- gota de lava em arco que, ao tocar o chao, deixa um respingo incandescente que esfria
	local function lavaSplash(token, from, vel, ignore)
		local dp = own(token, part({ Size = V3(0.6, 0.6, 0.6), Color = CORE_MID, CFrame = CF(from) }))
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = dp
		local pos, v = from, vel
		local c0 = os.clock()
		local gyCache, nextGroundAt = nil, 0
		local cc
		cc = RunService.Heartbeat:Connect(function(dt)
			if os.clock() - c0 > 1.6 or not dp.Parent then
				cc:Disconnect()
				if dp.Parent then
					dp:Destroy()
				end
				return
			end
			v += V3(0, -70 * dt, 0)
			pos += v * dt
			local sp = v.Magnitude
			sm.Scale = V3(0.8, 0.8 + math.min(1.4, sp / 40), 0.8)
			dp.CFrame = CFrame.lookAt(pos, pos + v) * CFrame.Angles(math.pi / 2, 0, 0)
			if v.Y < 0 and os.clock() >= nextGroundAt then
				nextGroundAt = os.clock() + 0.06
				gyCache = groundInfo(pos, ignore)
			end
			local gy3 = gyCache or -math.huge
			if pos.Y <= gy3 + 0.2 and v.Y < 0 then
				cc:Disconnect()
				dp:Destroy()
				local s = 1.2 + rand() * 1.4
				local sp2 = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.1, s, s), Color = MAGMA,
					CFrame = CF(V3(pos.X, gy3 + 0.05, pos.Z)) * CFrame.Angles(0, 0, math.pi / 2) }))
				every(token, 2.2, function(a)
					local e = clamp(a / 0.08, 0, 1)
					sp2.Size = V3(0.1, s * (0.4 + 0.6 * e), s * (0.4 + 0.6 * e))
					sp2.Color = MAGMA:Lerp(MAGMA_D, a):Lerp(CRUST, a * a)
					sp2.Transparency = clamp((a - 0.6) / 0.4, 0, 1)
				end, function()
					sp2:Destroy()
				end)
				VFXKit.emit("Embers", pos, 2, MAGMA)
			end
		end)
		ownConn(token, cc)
	end

	FX["LavaOrb:form"] = function(d, token)
		local char = d.char
		local dur = tonumber(d.dur) or 1.5
		local low = lowQv()
		local c = castOf(token)
		local O = moltenOrb(token, 3.2, low)
		c.data.orb = O
		local root = rootOf(char)
		local function orbPos()
			local rp = rootOf(char)
			local fwd = if rp then rp.CFrame.LookVector else V3(0, 0, -1)
			return handPos(char, "Left") + fwd * 2.6 + V3(0, 0.5, 0)
		end
		-- correntes de magma subindo do chao em espiral ate a palma
		local streams = {}
		local g0 = root and V3(root.Position.X, gY(root.Position, char), root.Position.Z) or Vector3.zero
		local tipHost = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(orbPos()) }))
		local tipAtt = Instance.new("Attachment")
		tipAtt.Parent = tipHost
		for i = 1, (if low then 2 else 3) do
			local gh = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(g0) }))
			local ga = Instance.new("Attachment")
			ga.Parent = gh
			local bm = Instance.new("Beam")
			bm.Attachment0, bm.Attachment1 = ga, tipAtt
			bm.Texture = TEX.Trail
			bm.TextureMode = Enum.TextureMode.Wrap
			bm.TextureLength = 3
			bm.TextureSpeed = 2.6
			bm.LightEmission = 1
			bm.LightInfluence = 0
			bm.Brightness = 2.5
			bm.FaceCamera = true
			bm.Segments = 16
			bm.Color = ColorSequence.new(MAGMA_D, CORE_HOT)
			bm.Transparency = NumberSequence.new(1)
			bm.Parent = gh
			streams[i] = { host = gh, b = bm, off = i * math.pi * 2 / 3 }
			-- buraco de onde o magma sai: pequena cratera quente
			local ang = streams[i].off
			crater(token, g0 + V3(cos(ang) * 6, 0, sin(ang) * 6), 1.8, { low = low, life = dur + 1.2, debris = 1, ignore = char,
				rings = { { r = 1.8, n = if low then 3 else 5, s = 1 } } })
		end
		sfx(WHOOSH, g0, 0.4, 0.45)
		task.delay(dur * 0.5, function()
			if casts[token] then
				sfx(WHOOSH, g0, 0.45, 0.65)
			end
		end)
		local dripAcc = 0
		every(token, dur + 0.5, function(_, dt, t)
			if c.data.thrown then
				return
			end
			local a = clamp(t / dur, 0, 1)
			local e = 1 - (1 - a) ^ 2
			local p = orbPos()
			tipHost.CFrame = CF(p)
			O.set(p, math.max(0.08, e), t)
			for _, S in ipairs(streams) do
				local ang = S.off + t * 2.2
				S.host.CFrame = CF(g0 + V3(cos(ang) * 6, 0.3, sin(ang) * 6))
				local vis = if t < dur then clamp(t / 0.3, 0, 1) else clamp(1 - (t - dur) / 0.2, 0, 1)
				S.b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1 - 0.6 * vis), NumberSequenceKeypoint.new(1, 1 - 0.95 * vis) })
				S.b.Width0, S.b.Width1 = 0.5 + 0.4 * e, 0.25
				S.b.CurveSize0 = 7 * sin(ang)
				S.b.CurveSize1 = -4 * cos(ang)
			end
			-- gotas pingando da esfera (peso do magma)
			dripAcc += dt
			if e > 0.4 and dripAcc > (if low then 0.25 else 0.1) then
				dripAcc = 0
				local dp = own(token, part({ Size = V3(0.35, 0.35, 0.35), Color = CORE_MID, CFrame = CF(p - V3(0, O.R * e * 0.45, 0)) }))
				local sm = Instance.new("SpecialMesh")
				sm.MeshType = Enum.MeshType.Sphere
				sm.Scale = V3(0.8, 1.6, 0.8)
				sm.Parent = dp
				toss(token, dp, V3(rand() * 2 - 1, -3, rand() * 2 - 1), 0.5)
			end
		end)
		if isMe(d) then
			fovKick(-4, dur * 0.8, 0.2, 0.3)
		end
	end

	FX["LavaOrb:throw"] = function(d, token)
		local c = castOf(token)
		local goal = d.goal
		local travel = tonumber(d.travel) or 0.4
		if typeof(goal) ~= "Vector3" then
			return
		end
		local low = lowQv()
		local O = c.data.orb or moltenOrb(token, 3.2, low)
		c.data.orb = O
		c.data.thrown = true
		-- 14/12: o voo pode terminar depois da trava (alvo a mais de ~42 studs). Sem keep, o fim da trava apagava a
		-- esfera no ar e a explosao nao tinha crosta para estilhacar. Se a explosao nao chegar, limpa sozinha.
		c.keep = true
		task.delay(travel + 1.5, function()
			if casts[token] == c and not c.data.blasted then
				cleanup(token, true)
			end
		end)
		local from = O.pos or (if typeof(d.from) == "Vector3" then d.from else goal + V3(0, 10, 0))
		local ctrl = from:Lerp(goal, 0.5) + V3(0, 5 + (goal - from).Magnitude * 0.08, 0)
		-- rastro de magma e fumaca
		local a0 = Instance.new("Attachment")
		a0.Position = V3(0, 1.2, 0)
		a0.Parent = O.core
		local a1 = Instance.new("Attachment")
		a1.Position = V3(0, -1.2, 0)
		a1.Parent = O.core
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Texture = TEX.Trail
		tr.LightEmission = 1
		tr.Brightness = 2.5
		tr.Lifetime = 0.3
		tr.FaceCamera = true
		tr.Color = ColorSequence.new(CORE_HOT, MAGMA_D)
		tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
		tr.Parent = O.core
		local smoke = emitter(O.core, {
			Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(60, 44, 38)), Size = ns(1.6, 3.4), Transparency = ns(0.4, 1),
			Lifetime = NumberRange.new(0.5, 0.8), Rate = if low then 10 else 26, Speed = NumberRange.new(0, 1), LightEmission = 0, Rotation = NumberRange.new(0, 360),
		})
		own(token, smoke)
		sfx(LUNGE, from, 0.7, 0.75)
		sfx(WHOOSH, from, 0.6, 0.6)
		every(token, travel, function(a, _, t)
			local p = from:Lerp(ctrl, a):Lerp(ctrl:Lerp(goal, a), a)
			O.set(p, 1, t * 3 + 5)
			if rand() < 0.5 then
				VFXKit.emit("Embers", p, 1, MAGMA)
			end
		end)
	end

	FX["LavaOrb:blast"] = function(d, token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local c = castOf(token)
		c.keep = true
		c.data.blasted = true
		local life = tonumber(d.life) or 4.5
		local r = tonumber(d.r) or 6
		task.delay(life + 1, function()
			cleanup(token)
		end)
		local low = lowQv()
		local me = isMe(d)
		local gy0 = groundInfo(pos, d.char)
		local air = pos.Y - gy0 > 8 -- 12/12: explodiu no ar (alvo voando): sem cratera, respingos caem no chao
		local g = if air then pos else V3(pos.X, gy0, pos.Z)
		-- 1) a crosta estoura em fragmentos, clarão e bola de fogo
		if c.data.orb then
			c.data.orb.shatter(V3(0, 10, 0))
			c.data.orb = nil
		end
		VFXKit.impact(g + V3(0, 2, 0), MAGMA, 2.8)
		VFXKit.screenFlash(CORE_HOT, if me then 0.28 else 0.08, 0.2)
		local fb = own(token, part({ Transparency = 1, Size = V3(3, 1, 3), CFrame = CF(g + V3(0, 1, 0)) }))
		local fire = emitter(fb, {
			Texture = TEX.AuraFlame, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
			Color = cs(CORE_HOT, MAGMA), Size = ns(5, 9, 3), Transparency = ns(0, 0.35, 1), Lifetime = NumberRange.new(0.45, 0.75),
			Speed = NumberRange.new(10, 22), SpreadAngle = Vector2.new(70, 70), Acceleration = V3(0, 10, 0), Brightness = 4,
			Shape = Enum.ParticleEmitterShape.Disc, EmissionDirection = Enum.NormalId.Top,
		})
		fire:Emit(if low then 8 else 16)
		local ash = emitter(fb, {
			Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(90, 60, 46), Color3.fromRGB(36, 30, 28)), Size = ns(4, 10), Transparency = ns(0.3, 1),
			Lifetime = NumberRange.new(1.3, 2), Speed = NumberRange.new(9, 15), SpreadAngle = Vector2.new(25, 25), Acceleration = V3(0, 3, 0),
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40), LightEmission = 0.1, Shape = Enum.ParticleEmitterShape.Disc,
			EmissionDirection = Enum.NormalId.Top,
		})
		ash:Emit(if low then 5 else 10)
		kill(fb, 2.4)
		-- 2) chao parte em cratera quente
		if not air then
			crater(token, g, 7.5, { low = low, life = 2.6, ignore = d.char })
		end
		VFXKit.shockRing(g + V3(0, 0.4, 0), 18, MAGMA, 0.45)
		-- 3) respingos de lava em arco que deixam marcas incandescentes no chao
		for _ = 1, (if low then 7 else 14) do
			local dv = V3(rand() * 2 - 1, 0, rand() * 2 - 1)
			dv = (if dv.Magnitude > 0.01 then dv.Unit else V3(1, 0, 0)) * (12 + rand() * 18) + V3(0, 16 + rand() * 14, 0)
			lavaSplash(token, g + V3(0, 1.5, 0), dv, d.char)
		end
		-- 4) pocas de lava vivas (formato irregular: 3 lobos sobrepostos). Camadas: borda de rocha escura, magma vermelho-
		-- alaranjado por baixo, crosta CrackedLava por cima (rachaduras acesas) que gira devagar, bolhas que estouram e calor.
		local POOL_GLOW = Color3.fromRGB(255, 84, 18)
		local POOL_CRUST = Color3.fromRGB(255, 110, 50)
		for pi, p in ipairs(d.puddles or {}) do
			local py = groundInfo(p, d.char)
			local pc = V3(p.X, py + 0.06, p.Z)
			local lobes = {}
			for li = 1, 3 do
				local ang = rand() * math.pi * 2
				local off = if li == 1 then Vector3.zero else V3(cos(ang), 0, sin(ang)) * r * (0.35 + rand() * 0.25)
				local sc = if li == 1 then 1 else 0.55 + rand() * 0.2
				local rim = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.14, 0.1, 0.1), Color = CRUST, Material = Enum.Material.Basalt }))
				rim.Material = Enum.Material.Basalt
				local glow = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.18, 0.1, 0.1), Color = POOL_GLOW }))
				local crust = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.22, 0.1, 0.1), Color = POOL_CRUST, Material = Enum.Material.CrackedLava }))
				crust.Material = Enum.Material.CrackedLava
				lobes[li] = { rim = rim, glow = glow, crust = crust, off = off, sc = sc, spin = (rand() - 0.5) * 0.5 }
			end
			local heat = emitter(lobes[1].glow, {
				Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(110, 60, 44)), Size = ns(1.5, 3.5), Transparency = ns(0.78, 1),
				Lifetime = NumberRange.new(1, 1.6), Rate = if low then 1.5 else 4, Speed = NumberRange.new(2, 4), LightEmission = 0.15,
				Shape = Enum.ParticleEmitterShape.Cylinder, Rotation = NumberRange.new(0, 360),
			})
			local L = light(lobes[1].glow, MAGMA, r * 2, 0)
			local bubAcc = 0
			local delay = 0.12 + pi * 0.08
			every(token, life + delay, function(_, dt, t)
				local lt = t - delay
				if lt < 0 then
					return
				end
				local a = clamp(lt / life, 0, 1)
				local grow = 1 - (1 - clamp(lt / 0.4, 0, 1)) ^ 3 -- a lava escorre e se espalha
				local cool = clamp((a - 0.7) / 0.3, 0, 1)
				for li, Lb in ipairs(lobes) do
					local s = r * 2 * Lb.sc * grow * (1 - cool * 0.2)
					local c0 = pc + Lb.off * grow + V3(0, 0.01 * li, 0)
					local rot = CFrame.Angles(0, 0, math.pi / 2)
					Lb.rim.Size = V3(0.14, s * 1.12, s * 1.12)
					Lb.rim.CFrame = CF(c0) * rot
					Lb.glow.Size = V3(0.18, s, s)
					Lb.glow.CFrame = CF(c0 + V3(0, 0.02, 0)) * rot
					Lb.glow.Color = POOL_GLOW:Lerp(Color3.fromRGB(255, 140, 40), 0.3 + 0.3 * sin(lt * 3 + li)):Lerp(MAGMA_D, cool)
					Lb.glow.Transparency = cool * 0.9
					Lb.crust.Size = V3(0.22, s * 0.9, s * 0.9)
					Lb.crust.CFrame = CF(c0 + V3(0, 0.04, 0)) * CFrame.Angles(0, lt * Lb.spin, 0) * rot
					-- a crosta fica mais escura e fechada conforme esfria
					Lb.crust.Color = POOL_CRUST:Lerp(Color3.fromRGB(60, 30, 24), cool)
					Lb.crust.Transparency = clamp((a - 0.9) / 0.1, 0, 1)
					Lb.rim.Transparency = clamp((a - 0.88) / 0.12, 0, 1)
				end
				L.Brightness = 1.8 * grow * (1 - cool) * (0.85 + 0.15 * sin(lt * 9))
				local hr = math.floor((if low then 1.5 else 4) * (1 - cool) * 2 + 0.5) / 2
				if heat.Rate ~= hr then
					heat.Rate = hr
				end
				bubAcc += dt
				if cool < 0.6 and bubAcc > (if low then 0.5 else 0.25) then
					bubAcc = 0
					local ang = rand() * math.pi * 2
					local bp = pc + V3(cos(ang), 0, sin(ang)) * (rand() * r * 0.7) + V3(0, 0.1, 0)
					local b = own(token, part({ Shape = Enum.PartType.Ball, Size = V3(0.2, 0.2, 0.2), Color = POOL_GLOW, CFrame = CF(bp) }))
					local bs = 0.5 + rand() * 0.7
					every(token, 0.5, function(k)
						local z = bs * math.sin(k * math.pi * 0.85)
						b.Size = V3(z, z * 0.6, z)
						b.CFrame = CF(bp + V3(0, z * 0.15, 0))
					end, function()
						b:Destroy()
						VFXKit.emit("Embers", bp + V3(0, 0.3, 0), 2, MAGMA)
					end)
				end
			end, function()
				for _, Lb in ipairs(lobes) do
					Lb.rim:Destroy()
					Lb.glow:Destroy()
					Lb.crust:Destroy()
				end
			end)
		end
		local fl = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(g + V3(0, 4, 0)) }))
		local Lb = light(fl, MAGMA, 26, 3.5)
		tw(Lb, 0.8, { Brightness = 0 })
		kill(fl, 0.9)
		shake(g, 1.3)
		if me then
			VFXKit.hitStop(0.07)
		end
		sfx(BOOM, g, 0.95, 0.8)
		sfx(SFX.WoodLand, g, 0.6, 0.6)
	end

	-- queimadura: o inimigo que pisa na lava pega fogo por alguns segundos (visual; o dano e do servidor)
	FX["LavaOrb:burn"] = function(d)
		local m = d.target
		local dur = tonumber(d.dur) or 2
		local r = typeof(m) == "Instance" and m:FindFirstChild("HumanoidRootPart")
		if not r then
			return
		end
		local old = r:FindFirstChild("LavaBurnFX")
		if old then
			old:SetAttribute("Until", os.clock() + dur)
			return
		end
		local att = Instance.new("Attachment")
		att.Name = "LavaBurnFX"
		att:SetAttribute("Until", os.clock() + dur)
		att.Parent = r
		local fe = emitter(att, {
			Texture = TEX.AuraFlame, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.Loop,
			FlipbookFramerate = NumberRange.new(24, 30), Color = cs(CORE_HOT, MAGMA), Size = ns(1.6, 2.4, 0), Transparency = ns(0.15, 0.4, 1),
			Lifetime = NumberRange.new(0.3, 0.5), Rate = 22, Speed = NumberRange.new(2, 5), Acceleration = V3(0, 8, 0), Brightness = 3,
			SpreadAngle = Vector2.new(30, 30),
		})
		local sm = emitter(att, {
			Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(50, 40, 36)), Size = ns(1, 2.5), Transparency = ns(0.5, 1),
			Lifetime = NumberRange.new(0.6, 1), Rate = 6, Speed = NumberRange.new(3, 5), LightEmission = 0,
		})
		task.spawn(function()
			while att.Parent and os.clock() < (att:GetAttribute("Until") or 0) do
				task.wait(0.2)
			end
			fe.Enabled = false
			sm.Enabled = false
			Debris:AddItem(att, 0.8)
		end)
	end
	-- ========== 5) VULCAO — Chuva de Magma ==========
	-- Referencias de design (chuvas de meteoros em ARPGs): atraso legivel entre conjurar e cair, cada pedaco com sua
	-- propria area marcada no chao (marca de baixa intensidade para nao esconder os personagens) e impactos em
	-- sequencia (nunca todos juntos). A esfera nasce centralizada entre as garras, a outra mao a alimenta em pulsos
	-- (ela cresce muito), e e arremessada ao alto; la em cima a crosta racha e se parte em pedacos de magma que caem
	-- em espiral do alvo para fora, cada um com cratera, bola de fogo e onda de calor proprias.
	local function clawPos(char, side)
		return handPos(char, side)
	end
	local function streamBeam(token, a0, a1, w)
		local bm = Instance.new("Beam")
		bm.Attachment0, bm.Attachment1 = a0, a1
		bm.Texture = TEX.Trail
		bm.TextureMode = Enum.TextureMode.Wrap
		bm.TextureLength = 2.5
		bm.TextureSpeed = 3
		bm.LightEmission = 1
		bm.LightInfluence = 0
		bm.Brightness = 2.6
		bm.FaceCamera = true
		bm.Segments = 12
		bm.Width0, bm.Width1 = w, w * 0.5
		bm.Color = ColorSequence.new(CORE_HOT, MAGMA)
		bm.Transparency = NumberSequence.new(1)
		bm.Parent = a0.Parent
		return own(token, bm)
	end
	local function attAt(token)
		local h = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2) }))
		local a = Instance.new("Attachment")
		a.Parent = h
		return h, a
	end

	FX["MeteorShower:form1"] = function(d, token)
		local char = d.char
		local c = castOf(token)
		local low = lowQv()
		local O = moltenOrb(token, 2.6, low)
		c.data.orb = O
		c.data.size = 0.35
		local feedT = tonumber(d.feedT) or 1.0
		local throwT = tonumber(d.throwT) or 2.1
		-- correntes das duas garras ate a esfera
		local hR, aR = attAt(token)
		local hL, aL = attAt(token)
		local hO, aO = attAt(token)
		local bR = streamBeam(token, aR, aO, 0.35)
		local bL = streamBeam(token, aL, aO, 0.35)
		local root = rootOf(char)
		local g0 = root and V3(root.Position.X, gY(root.Position, char), root.Position.Z) or Vector3.zero
		local heat, hL2 = VFXKit.plane("ClawOrbHeat", CF(g0 + V3(0, 0.12, 0)), Vector2.new(10, 10), TEX.Ring, MAGMA, 1.8)
		own(token, heat)
		sfx(WHOOSH, g0, 0.4, 0.5)
		local pulses = { 1.15, 1.45, 1.75 } -- empurroes da mao que alimenta
		local pIdx = 1
		every(token, throwT + 0.2, function(_, dt, t)
			if c.data.thrown then
				return
			end
			local cR, cL = clawPos(char, "Right"), clawPos(char, "Left")
			local rp = rootOf(char)
			local fwd = if rp then rp.CFrame.LookVector else V3(0, 0, -1)
			-- fase 1: entre as garras; fase 2: a mao direita segura, a esquerda bombeia energia
			local center = if t < feedT then (cR + cL) / 2 + fwd * 1.2 + V3(0, 0.3, 0) else cR + fwd * 2.2 + V3(0, 1.6 + c.data.size * 1.2, 0)
			c.data.center = center
			local grow
			if t < feedT then
				grow = 0.35 + 0.35 * (t / feedT)
			else
				local k = clamp((t - feedT) / (throwT - feedT - 0.15), 0, 1)
				grow = 0.7 + 1.5 * (1 - (1 - k) ^ 2)
			end
			c.data.size = grow
			O.set(center, grow, t)
			hR.CFrame = CF(cR)
			hL.CFrame = CF(cL)
			hO.CFrame = CF(center)
			local v1 = clamp(t / 0.3, 0, 1)
			bR.Transparency = NumberSequence.new(if t < feedT then 1 - 0.7 * v1 else 0.8)
			-- pulso de alimentacao: a corrente da mao esquerda engrossa e a esfera incha
			local pulse = 0
			for _, pt in ipairs(pulses) do
				local dtp = t - pt
				if dtp > -0.05 and dtp < 0.3 then
					pulse = math.max(pulse, 1 - math.abs(dtp - 0.08) / 0.25)
				end
			end
			bL.Transparency = NumberSequence.new(1 - (if t < feedT then 0.7 * v1 else 0.25 + 0.7 * pulse))
			bL.Width0 = 0.35 + 1.2 * pulse
			bL.Width1 = 0.2 + 0.8 * pulse
			if pIdx <= #pulses and t >= pulses[pIdx] then
				pIdx += 1
				ripplePulse(center, O.R * grow * 0.6, O.R * grow * 1.6, MAGMA_Y)
				VFXKit.emit("Embers", cL, 6, MAGMA)
				sfx(WHOOSH, center, 0.45, 0.6 + pIdx * 0.08)
				if isMe(d) then
					VFXKit.shake(0.15 + 0.05 * pIdx)
				end
			end
			-- chao esquentando sob o personagem
			local s = 8 + 10 * clamp(t / throwT, 0, 1)
			heat.Size = V3(s, 0.05, s)
			heat.CFrame = CF((rp and V3(rp.Position.X, g0.Y, rp.Position.Z) or g0) + V3(0, 0.12, 0)) * CFrame.Angles(0, t, 0)
			for _, img in ipairs(hL2) do
				img.ImageTransparency = 0.85 - 0.4 * clamp(t / throwT, 0, 1)
			end
		end)
		if isMe(d) then
			fovKick(6, throwT * 0.8, 0.3, 0.5)
		end
	end
	FX["MeteorShower:form2"] = function() end -- a alimentacao ja e animada no form1 (fase 2)

	FX["MeteorShower:throw"] = function(d, token)
		local c = castOf(token)
		local apex = d.apex
		local dur = tonumber(d.dur) or 0.65
		if typeof(apex) ~= "Vector3" then
			return
		end
		c.data.thrown = true
		-- 14/12: a ruptura chega junto com o fim da trava; sem keep a esfera podia sumir antes de estourar
		c.keep = true
		task.delay(dur + 1.5, function()
			if casts[token] == c and not c.data.burst then
				cleanup(token, true)
			end
		end)
		local low = lowQv()
		local O = c.data.orb or moltenOrb(token, 2.6, low)
		c.data.orb = O
		local from = c.data.center or (if typeof(d.from) == "Vector3" then d.from else apex - V3(0, 40, 0))
		local size = c.data.size or 2.2
		local a0 = Instance.new("Attachment")
		a0.Position = V3(1.5, 0, 0)
		a0.Parent = O.core
		local a1 = Instance.new("Attachment")
		a1.Position = V3(-1.5, 0, 0)
		a1.Parent = O.core
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Texture = TEX.Trail
		tr.LightEmission = 1
		tr.Brightness = 2.5
		tr.Lifetime = 0.35
		tr.FaceCamera = true
		tr.Color = ColorSequence.new(CORE_HOT, MAGMA_D)
		tr.Parent = O.core
		sfx(LUNGE, from, 0.7, 0.6)
		sfx(WHOOSH, from, 0.7, 0.5)
		every(token, dur, function(a, _, t)
			local e = 1 - (1 - a) ^ 2
			local ctrl = from:Lerp(apex, 0.5) + V3(0, 6, 0)
			local p = from:Lerp(ctrl, e):Lerp(ctrl:Lerp(apex, e), e)
			O.set(p, size * (1 + 0.15 * a), t * 2 + 3)
		end)
	end

	-- no alto: a crosta racha (luz vazando), a esfera estoura e os pedacos partem para os seus pontos
	FX["MeteorShower:burst"] = function(d, token)
		local c = castOf(token)
		c.keep = true
		c.data.burst = true
		local spots = d.spots or {}
		local gap = tonumber(d.gap) or 0.17
		task.delay(1.2 + #spots * gap + 3, function()
			cleanup(token)
		end)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local O = c.data.orb
		if O then
			O.shatter(Vector3.zero)
			c.data.orb = nil
		end
		VFXKit.impact(pos, MAGMA, 2.6)
		ripplePulse(pos, 3, 22, MAGMA_Y)
		local fl = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(pos) }))
		local L = light(fl, MAGMA, 60, 6)
		tw(L, 0.8, { Brightness = 0 })
		local fb = emitter(fl, {
			Texture = TEX.AuraFlame, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
			Color = cs(CORE_HOT, MAGMA), Size = ns(5, 9, 2), Transparency = ns(0, 0.35, 1), Lifetime = NumberRange.new(0.4, 0.6),
			Speed = NumberRange.new(10, 20), SpreadAngle = Vector2.new(180, 180), Brightness = 4,
		})
		fb:Emit(12)
		sfx(BOOM, pos, 0.8, 0.7)
		-- marcas de queda no chao, de baixa intensidade, aparecendo na ordem das quedas
		c.data.marks = {}
		for i, s in ipairs(spots) do
			if typeof(s) == "Vector3" then
				local mk, ml = VFXKit.plane("MeteorMark", CF(s + V3(0, 0.15, 0)), Vector2.new(4, 4), TEX.Ring, MAGMA, 1.4)
				own(token, mk)
				for _, img in ipairs(ml) do
					img.ImageTransparency = 1
				end
				c.data.marks[i] = { p = mk, labels = ml, t0 = os.clock() + (i - 1) * gap * 0.5 }
			end
		end
		local R = tonumber(d.r) or 17.8
		every(token, 1.2 + #spots * gap + 0.6, function()
			local now = os.clock()
			for _, M in pairs(c.data.marks) do
				if M.p.Parent then
					local k = clamp((now - M.t0) / 0.6, 0, 1)
					local s = R * 2 * (0.4 + 0.6 * k)
					M.p.Size = V3(s, 0.05, s)
					M.p.CFrame = CF(M.p.Position) * CFrame.Angles(0, now * 0.8, 0)
					for _, img in ipairs(M.labels) do
						img.ImageTransparency = 1 - 0.32 * k
					end
				end
			end
		end)
	end

	-- cada pedaco: rocha de crosta incandescente caindo com fogo e fumaca, impacto com cratera e bola de fogo
	FX["MeteorShower:chunk"] = function(d, token)
		local c = castOf(token)
		local p, from = d.pos, d.from
		local dur = tonumber(d.dur) or 0.45
		local i = tonumber(d.i) or 1
		if typeof(p) ~= "Vector3" or typeof(from) ~= "Vector3" then
			return
		end
		local low = lowQv()
		local R = tonumber(d.r) or 17.8
		local size = 2.2 + rand() * 1.2
		local rock = own(token, part({ Size = V3(size, size * 0.85, size * 0.95), Color = Color3.fromRGB(120, 44, 26), Material = Enum.Material.CrackedLava }))
		rock.Material = Enum.Material.CrackedLava
		local core = own(token, part({ Shape = Enum.PartType.Ball, Size = V3(size * 0.95, size * 0.95, size * 0.95), Color = CORE_MID, Transparency = 0.2 }))
		local fire = emitter(core, {
			Texture = TEX.AuraFlame, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.Loop,
			FlipbookFramerate = NumberRange.new(24, 30), Color = cs(CORE_HOT, MAGMA), Size = ns(size * 1.1, size * 1.6, 0), Transparency = ns(0.1, 0.4, 1),
			Lifetime = NumberRange.new(0.2, 0.3), Rate = if low then 20 else 40, Speed = NumberRange.new(0, 2), Brightness = 3,
		})
		local smoke = emitter(core, {
			Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(60, 44, 38)), Size = ns(size, size * 2.5), Transparency = ns(0.45, 1),
			Lifetime = NumberRange.new(0.5, 0.8), Rate = if low then 10 else 22, Speed = NumberRange.new(0, 1), LightEmission = 0, Rotation = NumberRange.new(0, 360),
		})
		local a0 = Instance.new("Attachment")
		a0.Position = V3(size * 0.5, 0, 0)
		a0.Parent = core
		local a1 = Instance.new("Attachment")
		a1.Position = V3(-size * 0.5, 0, 0)
		a1.Parent = core
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Texture = TEX.Trail
		tr.LightEmission = 1
		tr.Brightness = 2
		tr.Lifetime = 0.25
		tr.FaceCamera = true
		tr.Color = ColorSequence.new(CORE_HOT, MAGMA_D)
		tr.Parent = core
		local spin = V3(rand() * 8 - 4, rand() * 8 - 4, rand() * 8 - 4)
		local side = V3(rand() * 2 - 1, 0, rand() * 2 - 1) * 8
		local hitP = p + V3(0, size * 0.3, 0)
		every(token, dur, function(a, _, t)
			local e = a * a
			local ctrl = from:Lerp(hitP, 0.4) + side + V3(0, 6, 0)
			local pos = from:Lerp(ctrl, e):Lerp(ctrl:Lerp(hitP, e), e)
			core.CFrame = CF(pos)
			rock.CFrame = CF(pos) * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
		end, function()
			fire.Enabled = false
			smoke.Enabled = false
			rock:Destroy()
			kill(core, 0.3)
			core.Transparency = 1
			local mk = c.data.marks and c.data.marks[i]
			if mk and mk.p.Parent then
				mk.p:Destroy()
			end
			-- impacto proprio deste pedaco: cratera do chao, bola de fogo, onda de calor, luz e som com variacao
			local gy0 = groundInfo(p, d.char)
			local air = p.Y - gy0 > 8
			local g = if air then p else V3(p.X, gy0, p.Z)
			if not air then
				crater(token, g, R * 0.42, { low = low, life = 2.2, debris = if low then 2 else 4, ignore = d.char,
					rings = { { r = R * 0.42, n = if low then 4 else 6, s = 1 } } })
			end
			local fb = own(token, part({ Transparency = 1, Size = V3(2, 1, 2), CFrame = CF(g + V3(0, 1, 0)) }))
			local burst = emitter(fb, {
				Texture = TEX.AuraFlame, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
				Color = cs(CORE_HOT, MAGMA), Size = ns(4, 7, 2), Transparency = ns(0, 0.35, 1), Lifetime = NumberRange.new(0.4, 0.6),
				Speed = NumberRange.new(8, 16), SpreadAngle = Vector2.new(60, 60), Acceleration = V3(0, 8, 0), Brightness = 4,
				Shape = Enum.ParticleEmitterShape.Disc, EmissionDirection = Enum.NormalId.Top,
			})
			burst:Emit(if low then 5 else 10)
			local L = light(fb, MAGMA, R * 1.4, 3)
			tw(L, 0.6, { Brightness = 0 })
			kill(fb, 1)
			VFXKit.shockRing(g + V3(0, 0.4, 0), R, MAGMA, 0.45)
			VFXKit.emit("Smoke", g + V3(0, 1, 0), if low then 3 else 6, Color3.fromRGB(80, 60, 50))
			VFXKit.emit("Embers", g + V3(0, 1, 0), if low then 8 else 16, MAGMA)
			shake(g, 0.6)
			if isMe(d) and i % 3 == 1 then
				VFXKit.hitStop(0.03)
			end
			sfx(BOOM, g, 0.7, 0.75 + (i % 4) * 0.08)
		end)
		sfx(WHOOSH, from, 0.35, 0.8 + (i % 3) * 0.1)
	end
	-- ========== 6) VULCAO — Espada Colossal de Magma ==========
	-- Referencias: espada gigante que desce do ceu como golpe final (area marcada -> espada -> onda de impacto e fumaca),
	-- Magma Guillotine (golpe que gera pocas de magma). Aqui: voo de 20 m com as asas, a espada e CONSTRUIDA sobre o
	-- oponente por fluxos de magma que irrompem do chao em volta dele; ela fica centralizada com a ponta apontada para
	-- ele, recua (antecipacao) e desce. Lamina de crosta CrackedLava sobre nucleo derretido, gume incandescente, guarda
	-- de basalto com espinhos, fogo e calor.
	local function magmaSword(token, L, W, low)
		local S = { L = L, W = W, plates = {} }
		local function mk(props, mat)
			local p = own(token, part(props))
			if mat then
				p.Material = mat
			end
			return p
		end
		S.core = mk({ Size = V3(1, 1, 1), Color = CORE_MID })
		S.seg = {}
		for i = 1, 3 do
			S.seg[i] = mk({ Size = V3(1, 1, 1), Color = Color3.fromRGB(150, 52, 26), Transparency = 0.35 }, Enum.Material.CrackedLava)
		end
		S.edgeA = mk({ Size = V3(1, 1, 1), Color = CORE_HOT })
		S.edgeB = mk({ Size = V3(1, 1, 1), Color = CORE_HOT })
		S.tipA = mk({ Size = V3(1, 1, 1), Color = Color3.fromRGB(70, 26, 18) }, Enum.Material.CrackedLava)
		S.tipB = mk({ Size = V3(1, 1, 1), Color = Color3.fromRGB(70, 26, 18) }, Enum.Material.CrackedLava)
		for _, tp in ipairs({ S.tipA, S.tipB }) do
			local wm = Instance.new("SpecialMesh")
			wm.MeshType = Enum.MeshType.Wedge
			wm.Parent = tp
		end
		S.guard = mk({ Size = V3(1, 1, 1), Color = CRUST }, Enum.Material.Basalt)
		S.guardGlow = mk({ Size = V3(1, 1, 1), Color = MAGMA })
		S.spikes = {}
		for i = 1, 4 do
			local sp = mk({ Size = V3(1, 1, 1), Color = CRUST }, Enum.Material.Basalt)
			local wm = Instance.new("SpecialMesh")
			wm.MeshType = Enum.MeshType.Wedge
			wm.Parent = sp
			S.spikes[i] = sp
		end
		S.grip = mk({ Shape = Enum.PartType.Cylinder, Size = V3(1, 1, 1), Color = Color3.fromRGB(28, 18, 14) }, Enum.Material.Basalt)
		S.pommel = mk({ Size = V3(1, 1, 1), Color = Color3.fromRGB(70, 26, 18) }, Enum.Material.CrackedLava)
		-- lascas de crosta irregulares (cunhas e blocos de tamanhos e angulos variados), nao um padrao em grade
		local nP = if low then 10 else 22
		for i = 1, nP do
			local p = mk({ Size = V3(1, 1, 1), Color = if i % 3 == 0 then CRUST else Color3.fromRGB(110, 40, 24) }, if i % 3 == 0 then Enum.Material.Basalt else Enum.Material.CrackedLava)
			if i % 2 == 0 then
				local wm = Instance.new("SpecialMesh")
				wm.MeshType = Enum.MeshType.Wedge
				wm.Parent = p
			end
			S.plates[i] = { p = p, q = clamp((i - 0.5) / nP + (rand() - 0.5) * 0.05, 0.02, 0.98), s = if i % 2 == 0 then 1 else -1, lat = rand() * 0.7 - 0.35,
				rz = rand() * 1.4 - 0.7, sc = 0.6 + rand() * 0.8, face = if rand() < 0.5 then 1 else -1, ry = rand() * 0.4 - 0.2 }
		end
		S.fire = own(token, emitter(S.core, {
			Texture = TEX.AuraFlame, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.Loop,
			FlipbookFramerate = NumberRange.new(22, 30), Color = cs(CORE_HOT, MAGMA), Size = ns(W * 0.5, W * 0.8, 0), Transparency = ns(0.2, 0.5, 1),
			Lifetime = NumberRange.new(0.25, 0.45), Rate = 0, Speed = NumberRange.new(1, 4), Acceleration = V3(0, 10, 0),
			Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, Brightness = 3,
		}))
		S.smoke = own(token, emitter(S.core, {
			Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(70, 50, 44)), Size = ns(W * 0.6, W * 1.6), Transparency = ns(0.6, 1),
			Lifetime = NumberRange.new(0.8, 1.3), Rate = 0, Speed = NumberRange.new(2, 4), Acceleration = V3(0, 5, 0), LightEmission = 0,
			Shape = Enum.ParticleEmitterShape.Box, Rotation = NumberRange.new(0, 360),
		}))
		S.light = light(S.core, MAGMA, 50, 0)
		S.all = { S.core, S.seg[1], S.seg[2], S.seg[3], S.edgeA, S.edgeB, S.tipA, S.tipB, S.guard, S.guardGlow, S.grip, S.pommel }
		for _, sp in ipairs(S.spikes) do
			table.insert(S.all, sp)
		end
		for _, P in ipairs(S.plates) do
			table.insert(S.all, P.p)
		end
		-- hilt = centro da guarda; u = direcao da lamina (do cabo para a ponta); k = quanto ja foi construido (0..1)
		-- a lamina e construida da PONTA para o cabo (o magma chega por baixo, perto do alvo)
		function S.set(hilt, u, k, t, alpha)
			alpha = alpha or 1
			local cam = Workspace.CurrentCamera
			local toCam = if cam then (cam.CFrame.Position - hilt).Unit else V3(0, 0, 1)
			local side = u:Cross(toCam)
			side = if side.Magnitude > 0.05 then side.Unit else u:Cross(V3(1, 0, 0)).Unit
			local nrm = side:Cross(u)
			S.hilt, S.u, S.side, S.nrm = hilt, u, side, nrm
			local tipEnd = hilt + u * L
			S.tip = tipEnd + u * W * 0.9
			local q0 = 1 - k -- parte ja formada: de q0 ate 1 (ponta)
			local function at(q)
				return hilt + u * (L * q)
			end
			local function fr(a, b)
				return CFrame.fromMatrix((at(a) + at(b)) / 2, side, nrm, -u)
			end
			local SEG = { { 0, 0.45, 1 }, { 0.45, 0.8, 0.86 }, { 0.8, 1, 0.7 } }
			for i, sg in ipairs(SEG) do
				local a0, b0 = math.max(sg[1], q0), sg[2]
				local p = S.seg[i]
				if b0 > a0 + 0.001 then
					p.Size = V3(W * sg[3], W * 0.22, L * (b0 - a0))
					p.CFrame = fr(a0, b0)
					p.Transparency = 1 - alpha * 0.62
				else
					p.Transparency = 1
				end
			end
			local ca = math.max(0, q0)
			S.core.Size = V3(W * 0.8, W * 0.16, math.max(0.2, L * (1 - ca)))
			S.core.CFrame = fr(ca, 1)
			S.core.Transparency = 1 - alpha
			for e, edge in ipairs({ S.edgeA, S.edgeB }) do
				local sd = if e == 1 then 1 else -1
				local wq = W * 0.5 * (1 - 0.3 * (ca + 1) * 0.5)
				edge.Size = V3(0.35, 0.35, math.max(0.2, L * (1 - ca)))
				edge.CFrame = fr(ca, 1) * CF(sd * wq, 0, 0)
				edge.Transparency = 1 - alpha
				edge.Color = CORE_HOT:Lerp(MAGMA, 0.3 + 0.3 * sin(t * 6 + e))
			end
			local tw0 = W * 0.7
			local tipLen = W * 0.9
			local tipPos = tipEnd + u * (tipLen * 0.5)
			S.tipA.Size = V3(W * 0.22, tw0 * 0.5, tipLen)
			S.tipB.Size = V3(W * 0.22, tw0 * 0.5, tipLen)
			S.tipA.CFrame = CFrame.fromMatrix(tipPos + side * (tw0 * 0.25), -nrm, side, -u)
			S.tipB.CFrame = CFrame.fromMatrix(tipPos - side * (tw0 * 0.25), nrm, -side, -u)
			S.tipA.Transparency = if k > 0.02 then 1 - alpha else 1
			S.tipB.Transparency = S.tipA.Transparency
			-- placas de crosta grudam nas faces conforme a lamina se forma (respiram e deixam frestas de luz)
			for _, P in ipairs(S.plates) do
				local vis = clamp((P.q - q0) / 0.12, 0, 1)
				local wq = W * (if P.q < 0.45 then 1 elseif P.q < 0.8 then 0.86 else 0.7)
				local pos = at(P.q) + side * P.lat * wq + nrm * P.face * (W * 0.13 + 0.05 * sin(t * 4 + P.q * 10))
				P.p.Size = V3(wq * 0.42 * P.sc, W * 0.1, L * 0.075 * P.sc) * (0.4 + 0.6 * vis)
				P.p.CFrame = CFrame.fromMatrix(pos, side, nrm * P.face, -u * P.face) * CFrame.Angles(P.ry, P.rz, 0)
				P.p.Transparency = if vis > 0 then 1 - alpha else 1
			end
			-- guarda/cabo surgem por ultimo
			local gk = clamp((k - 0.8) / 0.2, 0, 1)
			local ga = if gk > 0 then 1 - alpha * gk else 1
			S.guard.Size = V3(W * 2.2, W * 0.5, W * 0.6) * (0.4 + 0.6 * gk)
			S.guard.CFrame = CFrame.fromMatrix(hilt, side, nrm, -u)
			S.guard.Transparency = ga
			S.guardGlow.Size = V3(W * 1.9, W * 0.12, W * 0.65) * (0.4 + 0.6 * gk)
			S.guardGlow.CFrame = S.guard.CFrame
			S.guardGlow.Transparency = ga
			for i, sp in ipairs(S.spikes) do
				local sd = if i <= 2 then 1 else -1
				local up = if i % 2 == 0 then 1 else -1
				local base = hilt + side * sd * W * 1.05
				local dirS = (side * sd * 0.6 - u * up * 0.8).Unit
				sp.Size = V3(W * 0.2, W * 0.35, W * 0.9) * (0.3 + 0.7 * gk)
				sp.CFrame = CFrame.lookAt(base + dirS * W * 0.4, base + dirS * W * 2) * CFrame.Angles(0, math.pi, 0)
				sp.Transparency = ga
			end
			S.grip.Size = V3(L * 0.2, W * 0.32, W * 0.32) * (0.4 + 0.6 * gk)
			S.grip.CFrame = CFrame.fromMatrix(hilt - u * (L * 0.11), u, nrm)
			S.grip.Transparency = ga
			S.pommel.Size = V3(W * 0.6, W * 0.6, W * 0.6) * (0.4 + 0.6 * gk)
			S.pommel.CFrame = CF(hilt - u * (L * 0.22)) * CFrame.Angles(t, t * 0.7, 0)
			S.pommel.Transparency = ga
			S.fire.Rate = (if low then 15 else 45) * k * alpha
			S.smoke.Rate = (if low then 3 else 8) * k * alpha
			S.light.Brightness = 5 * k * alpha * (0.85 + 0.15 * sin(t * 17))
		end
		function S.crumble(token2, vel)
			for _, p in ipairs(S.all) do
				if p.Parent then
					if p.Material == Enum.Material.CrackedLava or p.Material == Enum.Material.Basalt then
						local dir = V3(rand() * 2 - 1, 0.6 + rand(), rand() * 2 - 1).Unit
						toss(token2, p, dir * (14 + rand() * 18) + (vel or Vector3.zero), 1.1)
					else
						TweenService:Create(p, TweenInfo.new(0.4), { Transparency = 1 }):Play()
						Debris:AddItem(p, 0.45)
					end
				end
			end
			S.fire.Rate = 0
			S.smoke.Rate = 0
		end
		return S
	end

	FX["MagmaColossalSword:rise"] = function(d, token)
		local char = d.char
		local root = rootOf(char)
		if not root then
			return
		end
		local low = lowQv()
		local dur = tonumber(d.dur) or 1.3
		local g0 = V3(root.Position.X, gY(root.Position, char), root.Position.Z)
		-- decolagem: as asas empurram o chao (cratera quente + anel de ar quente + brasas)
		crater(token, g0, 7, { low = low, life = 2.4, debris = if low then 3 else 6, ignore = char })
		VFXKit.shockRing(g0 + V3(0, 0.4, 0), 22, MAGMA, 0.5)
		VFXKit.emit("Embers", root.Position, if low then 20 else 40, MAGMA)
		VFXKit.emit("Smoke", g0 + V3(0, 1, 0), if low then 6 else 12, Color3.fromRGB(90, 70, 60))
		local host = own(token, part({ Transparency = 1, Size = V3(3, 4, 3), CFrame = root.CFrame }))
		addTrail(token, host, MAGMA_Y, MAGMA, 0.55, 2)
		local fire = emitter(host, {
			Texture = TEX.AuraFlame, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.Loop,
			FlipbookFramerate = NumberRange.new(24, 30), Color = cs(CORE_HOT, MAGMA), Size = ns(2.4, 3.4, 0), Transparency = ns(0.15, 0.4, 1),
			Lifetime = NumberRange.new(0.3, 0.5), Rate = if low then 20 else 45, Speed = NumberRange.new(4, 9), Acceleration = V3(0, -20, 0),
			Shape = Enum.ParticleEmitterShape.Box, Brightness = 3, EmissionDirection = Enum.NormalId.Bottom,
		})
		local gustAcc = 0
		every(token, dur + 0.2, function(a, dt)
			local rp = rootOf(char)
			if rp then
				host.CFrame = rp.CFrame
			end
			-- cada batida de asa solta um anel de ar quente para baixo
			gustAcc += dt
			if rp and gustAcc > 0.32 then
				gustAcc = 0
				VFXKit.shockRing(rp.Position - V3(0, 3, 0), 10 + 6 * a, MAGMA_D, 0.35)
				VFXKit.emit("Embers", rp.Position - V3(0, 2, 0), 4, MAGMA)
			end
		end, function()
			fire.Rate = if low then 6 else 14
		end)
		sfx(WHOOSH, root.Position, 0.8, 0.6)
		sfx(BOOM, g0, 0.4, 0.6)
		if isMe(d) then
			fovKick(10, 0.6, 0.8, 0.6)
		end
	end

	FX["MagmaColossalSword:summon"] = function(d, token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local c = castOf(token)
		local low = lowQv()
		local formDur = tonumber(d.formDur) or 1.5
		local tModel = if typeof(d.target) == "Instance" then d.target else nil
		local goal0 = if typeof(d.goal) == "Vector3" then d.goal else pos - V3(0, 40, 0)
		local L, W = 44, 7
		local S = magmaSword(token, L, W, low)
		c.data.sword = S
		local function goalNow()
			local r = tModel and tModel.Parent and tModel:FindFirstChild("HumanoidRootPart")
			return if r and r:IsA("BasePart") then r.Position else goal0
		end
		c.data.goalNow = goalNow
		-- fontes de magma no cenario em volta do alvo: o chao estoura e um fluxo sobe ate a lamina
		local srcs = d.sources or {}
		local streams = {}
		local swordHost, swordAtt = attAt(token)
		for i, sp in ipairs(srcs) do
			if typeof(sp) == "Vector3" then
				task.delay((i - 1) * 0.12, function()
					if not casts[token] then
						return
					end
					local gy = gY(sp)
					local g = V3(sp.X, gy, sp.Z)
					crater(token, g, 3.2, { low = low, life = formDur + 1.6, debris = if low then 1 else 2, rings = { { r = 3.2, n = if low then 3 else 5, s = 1 } } })
					geyser(token, g, 14, low)
					local h, a0 = attAt(token)
					h.CFrame = CF(g + V3(0, 0.5, 0))
					local tgtAtt = Instance.new("Attachment")
					tgtAtt.Parent = swordHost
					local bm = streamBeam(token, a0, tgtAtt, 2.6)
					bm.TextureLength = 6
					bm.Segments = 20
					table.insert(streams, { b = bm, att = tgtAtt, q = (i - 0.5) / #srcs, born = os.clock(), host = h })
				end)
			end
		end
		sfx(BOOM, goal0, 0.6, 0.5)
		task.delay(0.4, function()
			if casts[token] then
				sfx(WHOOSH, pos, 0.8, 0.45)
			end
		end)
		local formed = false
		every(token, formDur + 2.5, function(_, _, t)
			if c.data.launched then
				return
			end
			local gp = goalNow()
			-- centralizada sobre o alvo, ponta apontada para ele; antecipacao: recua e gira um pouco antes do lancamento
			local wind = clamp((t - formDur - 0.05) / 0.3, 0, 1)
			local hover = V3(gp.X, pos.Y, gp.Z) + V3(0, wind * 8, 0) + V3(0, sin(t * 2) * 0.6, 0)
			local u = (gp - hover)
			u = if u.Magnitude > 0.1 then u.Unit else V3(0, -1, 0)
			local k = clamp(t / formDur, 0, 1)
			k = 1 - (1 - k) ^ 2
			S.set(hover, u, math.max(0.02, k), t, 1)
			swordHost.CFrame = CF(hover)
			for _, St in ipairs(streams) do
				-- o fluxo alimenta a lamina no ponto que esta se formando
				St.att.WorldPosition = hover + u * (L * math.max(1 - k, St.q))
				local vis = clamp((os.clock() - St.born) / 0.25, 0, 1) * (1 - clamp((t - formDur) / 0.3, 0, 1))
				St.b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1 - 0.85 * vis), NumberSequenceKeypoint.new(1, 1 - 0.95 * vis) })
				St.b.CurveSize0 = 18
				St.b.CurveSize1 = -6
			end
			if k >= 1 and not formed then
				formed = true
				ripplePulse(hover + u * (L * 0.5), 4, 30, MAGMA_Y)
				VFXKit.impact(hover + u * (L * 0.5), MAGMA, 2.4)
				sfx(BOOM, hover, 0.7, 0.6)
				if isMe(d) then
					VFXKit.screenFlash(CORE_HOT, 0.12, 0.2)
					VFXKit.shake(0.4)
				end
			end
		end)
	end

	FX["MagmaColossalSword:launch"] = function(d, token)
		local c = castOf(token)
		local S = c.data.sword
		local goal, travel = d.goal, tonumber(d.travel) or 0.35
		if not S or typeof(goal) ~= "Vector3" then
			return
		end
		c.data.launched = true
		local hilt0 = S.hilt
		local u0 = S.u
		local tip0 = hilt0 + u0 * S.L
		local a0 = Instance.new("Attachment")
		a0.Position = V3(S.W * 0.5, 0, 0)
		a0.Parent = S.core
		local a1 = Instance.new("Attachment")
		a1.Position = V3(-S.W * 0.5, 0, 0)
		a1.Parent = S.core
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Texture = TEX.Trail
		tr.LightEmission = 1
		tr.Brightness = 2.4
		tr.Lifetime = 0.35
		tr.FaceCamera = true
		tr.Color = ColorSequence.new(CORE_HOT, MAGMA_D)
		tr.Parent = S.core
		sfx(WHOOSH, hilt0, 1, 0.45)
		if isMe(d) then
			VFXKit.speedLines(MAGMA_Y, travel + 0.2, 0.8)
		end
		every(token, travel, function(a, _, t)
			local e = a * a
			local tip = tip0:Lerp(goal, e)
			local dirv = (goal - tip0)
			dirv = if dirv.Magnitude > 0.1 then dirv.Unit else u0
			S.set(tip - dirv * S.L, dirv, 1, t + 3, 1)
		end)
	end

	FX["MagmaColossalSword:carry"] = function(d, token)
		local c = castOf(token)
		local S = c.data.sword
		local from, to, dur = d.from, d.to, tonumber(d.dur) or 0.55
		if not S or typeof(to) ~= "Vector3" then
			return
		end
		every(token, dur, function(a, _, t)
			local p = from:Lerp(to, a * a)
			S.set(p + V3(0, S.L, 0), V3(0, -1, 0), 1, t + 4, 1)
			if rand() < 0.6 then
				VFXKit.emit("Embers", p, 2, MAGMA)
			end
		end)
		VFXKit.emit("Embers", from, 20, MAGMA)
	end

	FX["MagmaColossalSword:impact"] = function(d, token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local c = castOf(token)
		c.keep = true
		task.delay(4.2, function()
			cleanup(token)
		end)
		local low = lowQv()
		local R = tonumber(d.r) or 28
		local gy0 = groundInfo(pos, d.char)
		local g = V3(pos.X, gy0, pos.Z)
		local me = isMe(d)
		-- a espada crava: fica enterrada um instante, o chao se parte em volta, magma jorra; depois ela desmorona
		local S = c.data.sword
		if S then
			local u = V3(0, -1, 0)
			S.set(g - u * (S.L * 0.82), u, 1, 6, 1)
			task.delay(1.1, function()
				if S.core.Parent then
					S.crumble(token, V3(0, 6, 0))
				end
			end)
		end
		VFXKit.impact(g + V3(0, 3, 0), MAGMA, 3.2)
		if near(g, 200) then
			VFXKit.screenFlash(CORE_HOT, if me then 0.18 else 0.09, 0.18)
		end
		crater(token, g, math.min(R * 0.55, 34), { low = low, life = 3.6, debris = if low then 6 else 12, ignore = d.char,
			rings = { { r = math.min(R * 0.3, 18), n = if low then 6 else 9, s = 1.1 }, { r = math.min(R * 0.55, 34), n = if low then 8 else 14, s = 1.4 } } })
		-- A frente de pressão e os jatos da fenda são compostos em CalderaFX.
		local fb = own(token, part({ Transparency = 1, Size = V3(6, 1, 6), CFrame = CF(g + V3(0, 1, 0)) }))
		local burst = emitter(fb, {
			Texture = TEX.AuraFlame, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
			Color = cs(CORE_HOT, MAGMA), Size = ns(8, 14, 4), Transparency = ns(0, 0.3, 1), Lifetime = NumberRange.new(0.5, 0.8),
			Speed = NumberRange.new(16, 30), SpreadAngle = Vector2.new(70, 70), Acceleration = V3(0, 10, 0), Brightness = 4,
			Shape = Enum.ParticleEmitterShape.Disc, EmissionDirection = Enum.NormalId.Top,
		})
		burst:Emit(if low then 6 else 12)
		local ash = emitter(fb, {
			Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(100, 66, 50), Color3.fromRGB(34, 28, 26)), Size = ns(8, 18), Transparency = ns(0.3, 1),
			Lifetime = NumberRange.new(1.6, 2.6), Speed = NumberRange.new(14, 24), SpreadAngle = Vector2.new(30, 30), Acceleration = V3(0, 3, 0),
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30), LightEmission = 0.1, Shape = Enum.ParticleEmitterShape.Disc,
			EmissionDirection = Enum.NormalId.Top,
		})
		ash:Emit(if low then 4 else 7)
		kill(fb, 3)
		-- anel de geiseres saindo da fissura, em sequencia para fora
		local nG = if low then 4 else 8
		for i = 1, nG do
			local ang = i / nG * math.pi * 2 + rand() * 0.3
			local p = g + V3(cos(ang), 0, sin(ang)) * (R * (0.25 + 0.35 * (i % 2)))
			task.delay(0.1 + i * 0.06, function()
				geyser(token, V3(p.X, gY(p, d.char), p.Z), 18 + rand() * 8, low)
			end)
		end
		for _ = 1, (if low then 6 else 12) do
			local dv = V3(rand() * 2 - 1, 0, rand() * 2 - 1)
			dv = (if dv.Magnitude > 0.01 then dv.Unit else V3(1, 0, 0)) * (16 + rand() * 24) + V3(0, 22 + rand() * 16, 0)
			lavaSplash(token, g + V3(0, 3, 0), dv, d.char)
		end
		local fl = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(g + V3(0, 8, 0)) }))
		local Lg = light(fl, MAGMA, math.min(R * 1.6, 60), 5)
		tw(Lg, 1.2, { Brightness = 0 })
		kill(fl, 1.3)
		shake(g, 1.05)
		if me then
			VFXKit.hitStop(0.12)
		end
		sfx(BOOM, g, 1, 0.5)
		sfx(SFX.WoodLand, g, 0.9, 0.45)
		task.delay(0.2, function()
			sfx(BOOM, g, 0.7, 0.8)
		end)
	end
end
