--!nolint
-- Efeitos das habilidades do CEU (evo 7 e 8). Modulo separado do EvoAbilitiesFX (limite de 200k por script).
return function(E)
	local FX = E.FX
	local V3, CF, rad, sin, cos, clamp, rand = E.V3, E.CF, E.rad, E.sin, E.cos, E.clamp, E.rand
	local own, ownConn, castOf, casts, cleanup = E.own, E.ownConn, E.castOf, E.casts, E.cleanup
	local part, tw, kill, every, emitter, ns, cs, light = E.part, E.tw, E.kill, E.every, E.emitter, E.ns, E.cs, E.light
	local rootOf, bladeEnds, weaponOf, isMe, near, shake, sfx, fovKick = E.rootOf, E.bladeEnds, E.weaponOf, E.isMe, E.near, E.shake, E.sfx, E.fovKick
	local SWING, LUNGE, BOOM, HIT, WHOOSH = E.SWING, E.LUNGE, E.BOOM, E.HIT, E.WHOOSH
	local VFXKit, TEX, RunService, TweenService, Workspace, Debris = E.VFXKit, E.TEX, E.RunService, E.TweenService, E.Workspace, E.Debris
	local folder = E.folder
	local rig = E.rig

	local HOLY_W = Color3.fromRGB(255, 253, 244)
	local HOLY_G = Color3.fromRGB(255, 214, 120)
	local HOLY_B = Color3.fromRGB(170, 220, 255)
	local function lowQ()
		local ok, q = pcall(function()
			return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
		end)
		return ok and q > 0 and q <= 3
	end
	local function gY(pos, ignore)
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = { folder, VFXKit.folder(), Workspace:FindFirstChild("DreamcoreRPGEnemies") or folder, ignore or folder }
		local hit = Workspace:Raycast(pos + V3(0, 8, 0), V3(0, -60, 0), rp)
		return if hit then hit.Position.Y else pos.Y - 2.8
	end
	-- pena de luz: duas cunhas formando o vexilo + raque fina; flutua
	local function feather(len, color)
		local holder = Instance.new("Folder")
		holder.Parent = VFXKit.folder()
		local a = VFXKit.part("FeatherA", V3(0.06, len * 0.22, len), CFrame.identity)
		local b = VFXKit.part("FeatherB", V3(0.06, len * 0.22, len), CFrame.identity)
		for _, p in ipairs({ a, b }) do
			local wm = Instance.new("SpecialMesh")
			wm.MeshType = Enum.MeshType.Wedge
			wm.Parent = p
			p.Material = Enum.Material.Neon
			p.Color = color or HOLY_W
			p.Transparency = 0.15
			p.Parent = holder
		end
		local F = { holder = holder, a = a, b = b, len = len }
		function F.set(cf, alpha)
			a.CFrame = cf * CF(0, len * 0.11, 0)
			b.CFrame = cf * CF(0, -len * 0.11, 0) * CFrame.Angles(0, 0, math.pi)
			a.Transparency = 1 - alpha * 0.85
			b.Transparency = 1 - alpha * 0.85
		end
		return F
	end
	local function featherBurst(pos, n, speed, life)
		for _ = 1, n do
			local F = feather(0.9 + rand() * 0.8, if rand() < 0.3 then HOLY_G else HOLY_W)
			local v = V3(rand() * 2 - 1, rand() * 1.4, rand() * 2 - 1).Unit * (speed * (0.5 + rand() * 0.7))
			local sp = V3(rand() * 4 - 2, rand() * 4 - 2, rand() * 4 - 2)
			local t0 = os.clock()
			local p = pos
			VFXKit.animate(F.holder, life, function(k)
				local tt = os.clock() - t0
				v = v * (1 - 2.2 * (1 / 60)) + V3(sin(tt * 3) * 0.3, -4 * (1 / 60), cos(tt * 2.4) * 0.3)
				p += v * (1 / 60)
				F.set(CF(p) * CFrame.Angles(sp.X * tt, sp.Y * tt, sp.Z * tt), 1 - k)
			end)
		end
	end
	-- halo geometrico (anel com raios) de frente/deitado
	local function halo(cf, r, color, alpha, img)
		local p, l = VFXKit.plane("HolyHalo", cf, Vector2.new(r * 2, r * 2), img or TEX.Ring, color, 2.4)
		for _, im in ipairs(l) do
			im.ImageTransparency = 1 - alpha
		end
		return p, l
	end

	-- ========== 11) CEU — Lanca Celestial ==========
	-- Referencias: projeteis sagrados em 3 tempos (conjuracao -> voo -> impacto), lanca de luz com halos girando e penas
	-- que se soltam, energia acumulando na ponta antes do arremesso, impacto que espalha estilhacos de luz e penas.
	-- Transformacao propria: as asas recuam o personagem, a lanca e erguida e CRESCE em luz (o servidor amplia a arma
	-- real), aneis de halo se formam ao redor da haste e sobem ate a ponta, penas de luz espiralam e um selo geometrico
	-- dourado se abre atras dele; a ponta acumula uma estrela antes do arremesso.

	FX["CelestialSpear:leap"] = function(d, token)
		local char = d.char
		local root = rootOf(char)
		if not root then
			return
		end
		local low = lowQ()
		local g = V3(root.Position.X, gY(root.Position, char), root.Position.Z)
		VFXKit.shockRing(g + V3(0, 0.3, 0), 14, HOLY_W, 0.45)
		featherBurst(root.Position, if low then 6 else 14, 14, 1.4)
		sfx(WHOOSH, root.Position, 0.7, 0.75)
	end

	FX["CelestialSpear:grow"] = function(d, token)
		local char = d.char
		local dur = tonumber(d.dur) or 1.1
		local c = castOf(token)
		local low = lowQ()
		local me = isMe(d)
		local rp0 = rootOf(char)
		if not rp0 then
			return
		end
		-- selo geometrico atras do personagem
		local sigil, sl = halo(CFrame.identity, 4, HOLY_G, 0)
		own(token, sigil)
		local sigil2, sl2 = halo(CFrame.identity, 3, HOLY_W, 0, TEX.Burst or TEX.Ring)
		own(token, sigil2)
		-- aneis que nascem na base da haste e sobem ate a ponta
		local rings = {}
		for i = 1, (if low then 2 else 4) do
			local p, l = halo(CFrame.identity, 1, HOLY_W, 0)
			own(token, p)
			rings[i] = { p = p, l = l, ph = (i - 1) / (if low then 2 else 4) }
		end
		-- penas espiralando em volta do personagem ate a ponta da lanca
		local feathers = {}
		for i = 1, (if low then 5 else 10) do
			local F = feather(1.1 + rand() * 0.5)
			own(token, F.holder)
			feathers[i] = { F = F, off = i / (if low then 5 else 10) * math.pi * 2, h = rand() }
		end
		-- estrela na ponta + brilho intenso na arma real
		local starP, starBB, starImg = VFXKit.billboard("SpearStar", Vector3.zero, 2, TEX.Flare or TEX.Glow, HOLY_W, 4)
		own(token, starP)
		local _, _, w = bladeEnds(char)
		local hl
		if w then
			hl = Instance.new("Highlight")
			hl.Adornee = w
			hl.FillColor = HOLY_W
			hl.OutlineColor = HOLY_G
			hl.DepthMode = Enum.HighlightDepthMode.Occluded
			hl.FillTransparency = 1
			hl.OutlineTransparency = 1
			hl.Parent = folder
			own(token, hl)
			local ws = own(token, emitter(w, {
				Texture = TEX.Glow, Color = cs(HOLY_W, HOLY_G), Size = ns(0.6, 0), Lifetime = NumberRange.new(0.4, 0.8), Rate = 0, Speed = NumberRange.new(1, 3),
				Acceleration = V3(0, 6, 0), Shape = Enum.ParticleEmitterShape.Box, LightEmission = 1, Brightness = 4,
			}))
			c.data.ws = ws
		end
		local Lp = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2) }))
		local L = light(Lp, HOLY_W, 30, 0)
		sfx(WHOOSH, rp0.Position, 0.5, 1.1)
		task.delay(dur * 0.55, function()
			if casts[token] then
				sfx(SWING, rp0.Position, 0.5, 1.7)
			end
		end)
		local gone = false
		every(token, dur + 0.25, function(a0, dt, t)
			if c.data.thrown then
				-- a lanca saiu da mao: selo, halos, penas e estrela somem (nao ficam parados no ar)
				if not gone then
					gone = true
					for _, im in ipairs(sl) do
						im.ImageTransparency = 1
					end
					for _, im in ipairs(sl2) do
						im.ImageTransparency = 1
					end
					for _, R in ipairs(rings) do
						for _, im in ipairs(R.l) do
							im.ImageTransparency = 1
						end
					end
					for _, Fd in ipairs(feathers) do
						Fd.F.set(CF(0, -1e4, 0), 0)
					end
					starImg.ImageTransparency = 1
					L.Brightness = 0
					if hl then
						hl.FillTransparency = 1
						hl.OutlineTransparency = 1
					end
					if c.data.ws then
						c.data.ws.Rate = 0
					end
				end
				return
			end
			local a = clamp(t / dur, 0, 1)
			local e = 1 - (1 - a) ^ 2
			local rp = rootOf(char)
			if not rp then
				return
			end
			local base, tip = bladeEnds(char)
			local ax = tip - base
			local up = if ax.Magnitude > 0.1 then ax.Unit else V3(0, 1, 0)
			-- selo atras (de frente para a camera, girando)
			local back = -rp.CFrame.LookVector
			local sc = rp.Position + back * 2.5 + V3(0, 3, 0)
			local cam = Workspace.CurrentCamera
			local n = if cam then (cam.CFrame.Position - sc).Unit else back
			local sr = 3 + 6 * e
			sigil.Size = V3(sr * 2, 0.05, sr * 2)
			sigil.CFrame = CFrame.lookAt(sc, sc + n) * CFrame.Angles(math.pi / 2, 0, 0) * CFrame.Angles(0, t * 0.8, 0)
			for _, im in ipairs(sl) do
				im.ImageTransparency = 1 - 0.55 * e
			end
			sigil2.Size = V3(sr * 1.4, 0.05, sr * 1.4)
			sigil2.CFrame = CFrame.lookAt(sc, sc + n) * CFrame.Angles(math.pi / 2, 0, 0) * CFrame.Angles(0, -t * 1.4, 0)
			for _, im in ipairs(sl2) do
				im.ImageTransparency = 1 - 0.4 * e
			end
			for _, R in ipairs(rings) do
				local k = (R.ph + t * 0.9) % 1
				local pos = base:Lerp(tip, k)
				local rr = (1.8 - 1.2 * k) * (0.5 + 0.5 * e)
				R.p.Size = V3(rr * 2, 0.05, rr * 2)
				R.p.CFrame = CFrame.lookAt(pos, pos + up) * CFrame.Angles(math.pi / 2, 0, 0)
				for _, im in ipairs(R.l) do
					im.ImageTransparency = 1 - e * (1 - k) * 0.9
				end
			end
			for i, Fd in ipairs(feathers) do
				local ang = Fd.off + t * (2 + 3 * e)
				local rr = 5 * (1 - e * 0.6)
				local hh = (Fd.h + t * 0.4) % 1
				local pos = rp.Position + V3(cos(ang) * rr, -1 + hh * 7, sin(ang) * rr)
				pos = pos:Lerp(tip, clamp((a - 0.7) / 0.3, 0, 1) * 0.6)
				Fd.F.set(CFrame.lookAt(pos, pos + V3(-sin(ang), 0.4, cos(ang))) * CFrame.Angles(0, 0, sin(t * 4 + i) * 0.5), clamp(t / 0.3, 0, 1))
			end
			starP.CFrame = CF(tip + up * 0.5)
			local ss = (0.5 + 4 * e) * (1 + 0.12 * sin(t * 25))
			starBB.Size = UDim2.fromScale(ss, ss)
			starImg.ImageTransparency = 1 - e
			starImg.Rotation = t * 90
			Lp.CFrame = CF(tip)
			L.Brightness = 5 * e
			L.Range = 16 + 20 * e
			if hl then
				hl.FillTransparency = 1 - 0.7 * e
				hl.OutlineTransparency = 1 - e
			end
			if c.data.ws then
				c.data.ws.Rate = 60 * e
			end
		end)
		if me then
			fovKick(-6, dur * 0.8, 0.1, 0.3)
		end
	end

	-- lanca de luz em voo: haste branca com nucleo, ponta em folha, guarda de asas de penas, halos girando, fita de luz
	FX["CelestialSpear:throw"] = function(d, token)
		local from, goal, travel = d.from, d.goal, tonumber(d.travel) or 0.4
		if typeof(goal) ~= "Vector3" then
			return
		end
		local c = castOf(token)
		c.data.thrown = true
		c.keep = true
		task.delay(travel + 3, function()
			cleanup(token)
		end)
		local low = lowQ()
		local char = d.char
		local _, tip0 = bladeEnds(char)
		from = if typeof(tip0) == "Vector3" then tip0 else from
		local L = 22
		local shaft = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(L, 0.8, 0.8), Color = HOLY_W }))
		local glow = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(L, 1.6, 1.6), Color = HOLY_B, Transparency = 0.6 }))
		local headA = own(token, part({ Size = V3(0.3, 1.2, 3.6), Color = HOLY_W }))
		local headB = own(token, part({ Size = V3(0.3, 1.2, 3.6), Color = HOLY_W }))
		for _, p in ipairs({ headA, headB }) do
			local wm = Instance.new("SpecialMesh")
			wm.MeshType = Enum.MeshType.Wedge
			wm.Parent = p
		end
		local wings = {}
		for i = 1, (if low then 2 else 4) do
			local F = feather(2.4 + i * 0.3, if i % 2 == 0 then HOLY_G else HOLY_W)
			own(token, F.holder)
			wings[i] = F
		end
		local rings = {}
		for i = 1, (if low then 2 else 3) do
			local p, l = halo(CFrame.identity, 1.6, if i == 2 then HOLY_G else HOLY_W, 0.8)
			own(token, p)
			rings[i] = { p = p, l = l, k = i / 4 }
		end
		local a0 = Instance.new("Attachment")
		a0.Position = V3(0, 0.9, 0)
		a0.Parent = shaft
		local a1 = Instance.new("Attachment")
		a1.Position = V3(0, -0.9, 0)
		a1.Parent = shaft
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Texture = TEX.Trail
		tr.LightEmission = 1
		tr.Brightness = 3
		tr.Lifetime = 0.35
		tr.FaceCamera = true
		tr.Color = ColorSequence.new(HOLY_W, HOLY_B)
		tr.Parent = shaft
		local Lt = light(shaft, HOLY_W, 26, 4)
		sfx(LUNGE, from, 0.9, 1.3)
		sfx(WHOOSH, from, 0.8, 1.2)
		if isMe(d) then
			VFXKit.speedLines(HOLY_W, travel + 0.15, 0.7)
		end
		local shed = 0
		every(token, travel, function(a, dt, t)
			local e = a * a * (3 - 2 * a)
			local tipP = from:Lerp(goal, e)
			local dir = (goal - from)
			dir = if dir.Magnitude > 0.1 then dir.Unit else V3(0, -1, 0)
			local mid = tipP - dir * (L * 0.5 + 1.8)
			local cf = CFrame.lookAt(mid, mid + dir)
			shaft.CFrame = cf * CFrame.Angles(0, math.pi / 2, 0)
			glow.CFrame = shaft.CFrame
			glow.Size = V3(L, 1.6 + 0.3 * sin(t * 30), 1.6 + 0.3 * sin(t * 30))
			local s = dir:Cross(V3(0, 1, 0))
			s = if s.Magnitude > 0.05 then s.Unit else V3(1, 0, 0)
			local nn = s:Cross(dir)
			local hp = tipP - dir * 1.8
			headA.CFrame = CFrame.fromMatrix(hp + s * 0.3, -nn, s, -dir)
			headB.CFrame = CFrame.fromMatrix(hp - s * 0.3, nn, -s, -dir)
			local gp = tipP - dir * 4
			for i, F in ipairs(wings) do
				local sd = if i % 2 == 0 then 1 else -1
				local ang = sd * (0.7 + (i - 1) * 0.08)
				local out = (s * math.sin(ang) * sd - dir * math.cos(ang) * 0.6 + nn * 0.2 * ((i % 3) - 1)).Unit
				F.set(CFrame.lookAt(gp + out * F.len * 0.5, gp + out * F.len), 1)
			end
			for i, R in ipairs(rings) do
				local kp = (R.k + t * 2) % 1
				local pos = tipP - dir * (4 + kp * (L - 3))
				R.p.Size = V3(3.2 * (1 - kp * 0.5), 0.05, 3.2 * (1 - kp * 0.5))
				R.p.CFrame = CFrame.lookAt(pos, pos + dir) * CFrame.Angles(math.pi / 2, 0, 0) * CFrame.Angles(0, t * 8, 0)
				for _, im in ipairs(R.l) do
					im.ImageTransparency = 0.2 + 0.8 * kp
				end
			end
			shed += dt
			if shed > (if low then 0.08 else 0.035) then
				shed = 0
				featherBurst(tipP - dir * (4 + rand() * 8), 1, 6, 0.9)
			end
		end, function()
			for _, p in ipairs({ shaft, glow, headA, headB }) do
				TweenService:Create(p, TweenInfo.new(0.35), { Transparency = 1 }):Play()
				Debris:AddItem(p, 0.4)
			end
			for _, F in ipairs(wings) do
				F.holder:Destroy()
			end
			for _, R in ipairs(rings) do
				R.p:Destroy()
			end
			Lt.Brightness = 0
		end)
	end

	-- chao: le material/cor por raycast (placas do proprio chao para a cratera)
	local function groundInfo(pos)
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = { folder, VFXKit.folder(), Workspace:FindFirstChild("DreamcoreRPGEnemies") or folder }
		local hit = Workspace:Raycast(pos + V3(0, 10, 0), V3(0, -60, 0), rp)
		if not hit then
			return pos.Y - 2.8, Enum.Material.Ground, Color3.fromRGB(110, 100, 90)
		end
		local col = Color3.fromRGB(110, 100, 90)
		if hit.Instance:IsA("Terrain") then
			pcall(function()
				col = Workspace.Terrain:GetMaterialColor(hit.Material)
			end)
		else
			col = hit.Instance.Color
		end
		return hit.Position.Y, hit.Material, col
	end
	-- cratera: anel de placas do chao erguidas (borda dourada de luz nas frestas) + rochas suspensas que sobem devagar
	local function holyCrater(token, g, R, low)
		local _, mat, col = groundInfo(g)
		local n = if low then 10 else 18
		for i = 1, n do
			local ang = (i + rand() * 0.6) / n * math.pi * 2
			local rr = R * (0.85 + rand() * 0.3)
			local p = g + V3(cos(ang), 0, sin(ang)) * rr
			local gy = groundInfo(p)
			local sz = R * (0.18 + rand() * 0.12)
			local slab = own(token, part({ Size = V3(sz * 1.3, sz * 0.35, sz), Color = col, Material = mat }))
			slab.Material = mat
			local rim = own(token, part({ Size = V3(sz * 1.2, 0.12, 0.3), Color = HOLY_G, Transparency = 0.2 }))
			local base = CFrame.lookAt(V3(p.X, gy, p.Z), V3(g.X, gy, g.Z)) * CFrame.Angles(rad(30 + rand() * 25), rad(rand() * 30 - 15), 0)
			every(token, 3.4, function(a, _, t)
				local k = clamp((t - i * 0.006) / 0.12, 0, 1)
				local back = 1 + 2.3 * (k - 1) ^ 3 + 1.3 * (k - 1) ^ 2
				local sink = clamp((a - 0.8) / 0.2, 0, 1)
				local cf = base * CF(0, -sz * 0.4 * (1 - back) - sink * sz, 0)
				slab.CFrame = cf
				rim.CFrame = base * CF(0, -sz * 0.15, -sz * 0.5)
				rim.Transparency = 0.2 + 0.8 * clamp(a * 1.6, 0, 1)
			end, function()
				slab:Destroy()
				rim:Destroy()
			end)
		end
		-- rochas arrancadas do chao que flutuam e sobem (forca da explosao) e depois caem
		for _ = 1, (if low then 6 else 14) do
			local s = 0.8 + rand() * 2
			local rock = own(token, part({ Size = V3(s, s * 0.8, s * 0.9), Color = col, Material = mat }))
			rock.Material = mat
			local p0 = g + V3(rand() * 2 - 1, 0, rand() * 2 - 1) * R * 0.9
			p0 = V3(p0.X, groundInfo(p0), p0.Z)
			local upv = 8 + rand() * 18
			local spin = V3(rand() * 3, rand() * 3, rand() * 3)
			local delay = rand() * 0.25
			every(token, 3.0, function(_, _, t)
				local tt = math.max(0, t - delay)
				-- sobe rapido, pairando (camera lenta), e cai no fim
				local h = if tt < 1.8 then upv * (1 - math.exp(-tt * 3)) else upv - 30 * (tt - 1.8) ^ 2
				rock.CFrame = CF(p0 + V3(0, math.max(-2, h), 0)) * CFrame.Angles(spin.X * tt, spin.Y * tt, spin.Z * tt)
			end, function()
				rock:Destroy()
			end)
		end
	end

	-- explosao celestial em escala: implosao de luz -> detonacao (estrela, domo de aneis em varias inclinacoes, onda no
	-- chao, parede de poeira dourada) -> coluna de luz espiralada com penas -> lancas de luz radiais -> cratera e rochas
	-- suspensas -> nuvem radiante subindo (cogumelo) -> explosoes secundarias em anel -> selo sagrado e brasas caindo
	FX["CelestialSpear:impact"] = function(d, token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local R = tonumber(d.r) or 35
		local low = lowQ()
		local me = isMe(d)
		local c = castOf(token)
		c.keep = true
		task.delay(5, function()
			cleanup(token)
		end)
		local gy = groundInfo(pos)
		local g = V3(pos.X, gy, pos.Z)
		-- 1) implosao: motes de luz correm para o ponto
		local im = own(token, part({ Transparency = 1, Size = V3(R * 1.2, 4, R * 1.2), CFrame = CF(g + V3(0, 3, 0)) }))
		local suck = emitter(im, {
			Texture = TEX.Glow, Color = ColorSequence.new(HOLY_W, HOLY_G), Size = ns(0.6, 0.1), LightEmission = 1, Brightness = 4,
			Lifetime = NumberRange.new(0.15, 0.2), Speed = NumberRange.new(-R * 5, -R * 4), Shape = Enum.ParticleEmitterShape.Sphere,
			ShapeInOut = Enum.ParticleEmitterShapeInOut.InAndOut,
		})
		suck:Emit(if low then 20 else 50)
		sfx(WHOOSH, g, 0.9, 0.5)
		task.delay(0.16, function()
			-- 2) detonacao
			VFXKit.impact(g + V3(0, 3, 0), HOLY_W, 3.2)
			if near(g, 260) then
				VFXKit.screenFlash(HOLY_W, if me then 0.65 else 0.35, 0.4)
			end
			local starP, starBB, starImg = VFXKit.billboard("HolyNova", g + V3(0, 4, 0), 10, TEX.Flare or TEX.Glow, HOLY_W, 6)
			VFXKit.animate(starP, 0.9, function(k)
				local s = 8 + R * 1.6 * (1 - (1 - k) ^ 3)
				starBB.Size = UDim2.fromScale(s, s)
				starImg.ImageTransparency = k ^ 1.3
				starImg.Rotation = k * 60
			end)
			-- domo de energia (meia-esfera ForceField: superficie viva e translucida) crescendo ate o raio da explosao
			local dome = VFXKit.part("HolyDome", V3(1, 1, 1), CF(g))
			dome.Shape = Enum.PartType.Ball
			dome.Material = Enum.Material.ForceField
			dome.Color = Color3.fromRGB(255, 214, 120)
			dome.Parent = VFXKit.folder()
			local core = VFXKit.part("HolyDomeCore", V3(1, 1, 1), CF(g))
			core.Shape = Enum.PartType.Ball
			core.Material = Enum.Material.Neon
			core.Color = HOLY_W
			core.Parent = VFXKit.folder()
			VFXKit.animate(dome, 1.1, function(k)
				local e = 1 - (1 - k) ^ 4
				local d = R * 2.1 * e + 2
				dome.Size = V3(d, d, d)
				dome.Transparency = k ^ 1.6
				local cd = R * 0.9 * (1 - (1 - math.min(1, k / 0.25)) ^ 2) * (1 - k) + 1
				core.Size = V3(cd, cd, cd)
				core.Transparency = 0.15 + 0.85 * k
			end)
			task.delay(1.15, function()
				core:Destroy()
			end)
			-- domo de aneis em varias inclinacoes (le como um hemisferio de energia, sem ser uma bola)
			for i = 1, (if low then 3 else 6) do
				local tilt = CFrame.Angles(rad(rand() * 70 - 35), rand() * 6, rad(rand() * 70 - 35))
				task.delay(i * 0.03, function()
					VFXKit.shockRing(g + V3(0, 2 + i * 0.5, 0), R * (0.9 + i * 0.12), if i % 2 == 0 then HOLY_G else HOLY_W, 0.55, tilt)
				end)
			end
			VFXKit.shockRing(g + V3(0, 0.4, 0), R * 1.4, HOLY_W, 0.55)
			task.delay(0.12, function()
				VFXKit.shockRing(g + V3(0, 0.6, 0), R * 2.0, HOLY_G, 0.8)
			end)
			-- parede de poeira dourada rolando para fora
			local dw = own(token, part({ Transparency = 1, Size = V3(4, 1, 4), CFrame = CF(g + V3(0, 1.5, 0)) }))
			local dust = emitter(dw, {
				Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(255, 236, 190), Color3.fromRGB(150, 130, 110)), Size = ns(6, 14), Transparency = ns(0.3, 1),
				Lifetime = NumberRange.new(1.2, 1.8), Speed = NumberRange.new(R * 1.1, R * 1.5), SpreadAngle = Vector2.new(8, 180), Drag = 2.5,
				Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40), LightEmission = 0.35, EmissionDirection = Enum.NormalId.Right,
				Shape = Enum.ParticleEmitterShape.Disc,
			})
			dust:Emit(if low then 18 else 40)
			-- 3) coluna de luz espiralada
			local col = VFXKit.part("HolyColumn", V3(1, 1, 1), CF(g))
			col.Shape = Enum.PartType.Cylinder
			col.Material = Enum.Material.Neon
			col.Color = HOLY_W
			col.Parent = VFXKit.folder()
			VFXKit.animate(col, 1.3, function(k)
				local hgt = 140 * (1 - (1 - math.min(1, k / 0.18)) ^ 2)
				local w = 12 * (1 - k) ^ 1.2 + 0.3
				col.Size = V3(hgt, w, w)
				col.CFrame = CF(g + V3(0, hgt / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
				col.Transparency = 0.05 + 0.95 * k ^ 1.4
			end)
			local col2 = VFXKit.part("HolyColumnGlow", V3(1, 1, 1), CF(g))
			col2.Shape = Enum.PartType.Cylinder
			col2.Material = Enum.Material.Neon
			col2.Color = HOLY_G
			col2.Transparency = 0.6
			col2.Parent = VFXKit.folder()
			VFXKit.animate(col2, 1.5, function(k)
				local hgt = 120 * (1 - (1 - math.min(1, k / 0.22)) ^ 2)
				local w = 26 * (1 - k) ^ 1.5 + 0.5
				col2.Size = V3(hgt, w, w)
				col2.CFrame = CF(g + V3(0, hgt / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
				col2.Transparency = 0.6 + 0.4 * k
			end)
			-- penas subindo em espiral pela coluna
			for i = 1, (if low then 6 else 16) do
				local F = feather(1.6 + rand(), if i % 3 == 0 then HOLY_G else HOLY_W)
				local a0 = i / 16 * math.pi * 2
				VFXKit.animate(F.holder, 1.6, function(k)
					local ang = a0 + k * 8
					local rr = 4 + 3 * k
					local p = g + V3(cos(ang) * rr, k * 60, sin(ang) * rr)
					F.set(CFrame.lookAt(p, p + V3(-sin(ang), 0.8, cos(ang))), 1 - k)
				end)
			end
			-- 4) lancas de luz radiais saindo do centro (para fora e para cima)
			for i = 1, (if low then 8 else 18) do
				local ang = i / (if low then 8 else 18) * math.pi * 2 + rand() * 0.2
				local dv = (V3(cos(ang), 0.35 + rand() * 0.9, sin(ang))).Unit
				VFXKit.streakLine(g + V3(0, 2, 0) + dv * 4, dv, R * (0.8 + rand() * 0.7), if i % 2 == 0 then HOLY_W else HOLY_G, 0.4)
			end
			-- 5) cratera e rochas suspensas
			holyCrater(token, g, R * 0.55, low)
			-- 6) nuvem radiante subindo (cogumelo dourado)
			local cl = own(token, part({ Transparency = 1, Size = V3(R * 0.4, 1, R * 0.4), CFrame = CF(g + V3(0, 2, 0)) }))
			local cloud = emitter(cl, {
				Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(255, 244, 214), Color3.fromRGB(255, 200, 120), Color3.fromRGB(120, 110, 140)),
				Size = ns(10, 26), Transparency = ns(0.2, 1), Lifetime = NumberRange.new(2.0, 3.0), Speed = NumberRange.new(16, 26),
				Acceleration = V3(0, -3, 0), Drag = 0.8, SpreadAngle = Vector2.new(20, 20), Rotation = NumberRange.new(0, 360),
				RotSpeed = NumberRange.new(-30, 30), LightEmission = 0.5, Shape = Enum.ParticleEmitterShape.Disc, EmissionDirection = Enum.NormalId.Top,
			})
			cloud:Emit(if low then 8 else 18)
			-- 7) explosoes secundarias em anel
			for i = 1, (if low then 3 else 6) do
				task.delay(0.25 + i * 0.09, function()
					local ang = rand() * math.pi * 2
					local p = g + V3(cos(ang), 0, sin(ang)) * R * (0.5 + rand() * 0.5)
					VFXKit.impact(p + V3(0, 2, 0), HOLY_G, 1.6)
					VFXKit.shockRing(V3(p.X, groundInfo(p), p.Z) + V3(0, 0.3, 0), 10, HOLY_W, 0.35)
					featherBurst(p + V3(0, 2, 0), if low then 2 else 5, 12, 1.2)
					shake(p, 0.5)
					sfx(BOOM, p, 0.45, 1.3 + rand() * 0.3)
				end)
			end
			-- 8) selo sagrado no chao e brasas douradas caindo
			local s1, l1 = halo(CF(g + V3(0, 0.15, 0)), 1, HOLY_G, 0.9)
			VFXKit.animate(s1, 2.6, function(k)
				local e = 1 - (1 - math.min(1, k / 0.15)) ^ 3
				s1.Size = V3(R * 2.2 * e, 0.05, R * 2.2 * e)
				s1.CFrame = CF(g + V3(0, 0.15, 0)) * CFrame.Angles(0, k * 1.5, 0)
				for _, img in ipairs(l1) do
					img.ImageTransparency = 0.15 + 0.85 * clamp((k - 0.5) / 0.5, 0, 1)
				end
			end)
			local eh = own(token, part({ Transparency = 1, Size = V3(R * 1.5, 1, R * 1.5), CFrame = CF(g + V3(0, 30, 0)) }))
			local embers = emitter(eh, {
				Texture = TEX.Glow, Color = ColorSequence.new(HOLY_W, HOLY_G), Size = ns(0.5, 0.1), LightEmission = 1, Brightness = 3,
				Lifetime = NumberRange.new(2, 3), Speed = NumberRange.new(0, 2), Acceleration = V3(0, -6, 0), Shape = Enum.ParticleEmitterShape.Box,
			})
			embers:Emit(if low then 25 else 70)
			local fl = VFXKit.part("HolyLight", V3(0.2, 0.2, 0.2), CF(g + V3(0, 8, 0)))
			fl.Parent = VFXKit.folder()
			local Lg = light(fl, HOLY_W, math.min(R * 2, 60), 8)
			VFXKit.animate(fl, 1.6, function(k)
				Lg.Brightness = 8 * (1 - k) ^ 2
			end)
			shake(g, 2.6)
			if me then
				VFXKit.hitStop(0.12)
			end
			sfx(BOOM, g, 1, 0.6)
			sfx(BOOM, g, 0.8, 1.0)
			sfx(HIT, g, 0.9, 0.8)
		end)
	end

	-- a lanca volta girando para a mao (o servidor reexibe a arma real ao chegar)
	FX["CelestialSpear:return"] = function(d, token)
		local from = d.from
		local dur = tonumber(d.dur) or 0.55
		if typeof(from) ~= "Vector3" then
			return
		end
		local char = d.char
		local L = 11
		local shaft = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(L, 0.45, 0.45), Color = HOLY_W }))
		local head = own(token, part({ Size = V3(0.3, 1, 2.8), Color = HOLY_G }))
		local wm = Instance.new("SpecialMesh")
		wm.MeshType = Enum.MeshType.Wedge
		wm.Parent = head
		local a0 = Instance.new("Attachment")
		a0.Position = V3(0, 0.6, 0)
		a0.Parent = shaft
		local a1 = Instance.new("Attachment")
		a1.Position = V3(0, -0.6, 0)
		a1.Parent = shaft
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Texture = TEX.Trail
		tr.LightEmission = 1
		tr.Brightness = 2.5
		tr.Lifetime = 0.25
		tr.FaceCamera = true
		tr.Color = ColorSequence.new(HOLY_W, HOLY_G)
		tr.Parent = shaft
		light(shaft, HOLY_W, 16, 3)
		sfx(WHOOSH, from, 0.7, 1.4)
		every(token, dur, function(a, _, t)
			local r = rootOf(char)
			local hand = if r then r.Position + V3(0, 3, 0) else from
			local e = a * a * (3 - 2 * a)
			local p = from:Lerp(hand, e) + V3(0, sin(a * math.pi) * 10, 0)
			local cf = CF(p) * CFrame.Angles(t * 18, t * 4, 0) -- gira como um bumerangue de luz
			shaft.CFrame = cf
			head.CFrame = cf * CF(L * 0.5 + 1.2, 0, 0) * CFrame.Angles(0, math.pi / 2, 0)
		end, function()
			shaft:Destroy()
			head:Destroy()
			local r = rootOf(char)
			if r then
				-- agarra: estalo de luz na mao
				VFXKit.impact(r.Position + V3(0, 3, 0), HOLY_W, 1.3)
				featherBurst(r.Position + V3(0, 3, 0), 6, 10, 1)
				sfx(SWING, r.Position, 0.6, 1.8)
			end
		end)
	end

	-- ========== 12) CEU — Explosao da Aurora ==========
	-- Referencia de ritmo (video do criador): olhos/corpo carregando, redemoinho de energia subindo em volta do
	-- personagem com detritos flutuando, lamina de luz gigante erguida ao ceu, golpe para baixo e explosao em leque
	-- com tentaculos escuros, raios e blocos do chao arremessados. Identidade propria do Tung Tung do Ceu: tudo em
	-- cores de AURORA (verde-agua, ciano, violeta, rosa) com nucleo branco-dourado da lanca, e cortinas de aurora
	-- subindo do chao na explosao. O mundo escurece para "noite" durante a carga e volta no fim.
	local AUR_T = Color3.fromRGB(80, 255, 200)
	local AUR_C = Color3.fromRGB(120, 205, 255)
	local AUR_V = Color3.fromRGB(165, 100, 255)
	local AUR_P = Color3.fromRGB(255, 120, 210)
	local NIGHT = Color3.fromRGB(40, 16, 84)
	local AUR_SEQ = ColorSequence.new({
		ColorSequenceKeypoint.new(0, AUR_T),
		ColorSequenceKeypoint.new(0.35, AUR_C),
		ColorSequenceKeypoint.new(0.7, AUR_V),
		ColorSequenceKeypoint.new(1, AUR_P),
	})
	local AUR_LIST = { AUR_T, AUR_C, AUR_V, AUR_P }
	local function aurAt(k)
		k = k % 1
		local i = math.floor(k * 4)
		local f = k * 4 - i
		return AUR_LIST[i + 1]:Lerp(AUR_LIST[(i + 1) % 4 + 1], f)
	end
	-- ancora de mundo: Attachment.Position == posicao no mundo
	local function anchorHost(token)
		local h = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CFrame.identity }))
		return h
	end
	local function att(host, pos)
		local a = Instance.new("Attachment")
		a.Position = pos or Vector3.zero
		a.Parent = host
		return a
	end
	-- raio em zigue-zague (segmentos neon), some rapido
	local function bolt(a, b, color, width, life)
		local n = 7
		local prev = a
		local dir = b - a
		local side = dir:Cross(V3(0, 1, 0))
		if side.Magnitude < 0.01 then
			side = V3(1, 0, 0)
		end
		side = side.Unit
		local up2 = dir.Unit:Cross(side)
		local segs = {}
		for i = 1, n do
			local k = i / n
			local p = a + dir * k
			if i < n then
				p += (side * (rand() * 2 - 1) + up2 * (rand() * 2 - 1)) * dir.Magnitude * 0.07
			end
			local s = VFXKit.part("AuroraBolt", V3(width, width, (p - prev).Magnitude), CFrame.lookAt((prev + p) / 2, p))
			s.Material = Enum.Material.Neon
			s.Color = color
			s.Parent = VFXKit.folder()
			segs[#segs + 1] = s
			prev = p
		end
		task.delay(life, function()
			for _, s in ipairs(segs) do
				s:Destroy()
			end
		end)
	end
	-- fita (Trail) presa a um ponto movido por codigo
	local function ribbon(token, host, width, color, life, lightE)
		local p = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2) }))
		local a0 = Instance.new("Attachment")
		a0.Position = V3(0, width / 2, 0)
		a0.Parent = p
		local a1 = Instance.new("Attachment")
		a1.Position = V3(0, -width / 2, 0)
		a1.Parent = p
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Texture = TEX.Trail
		tr.LightEmission = lightE or 1
		tr.Brightness = 2
		tr.Lifetime = life
		tr.FaceCamera = true
		tr.Color = color
		tr.Transparency = ns(0.05, 1)
		tr.WidthScale = ns(1, 0.2)
		tr.Parent = p
		return p, tr
	end

	FX["DivineRelease:raise"] = function(d, token)
		local char = d.char
		local dur = tonumber(d.dur) or 3.6
		local root = rootOf(char)
		if not root then
			return
		end
		local low = lowQ()
		local me = isMe(d)
		local c = castOf(token)
		-- brilho no corpo e na lanca (fica ate o impacto e depois apaga)
		local hl = own(token, Instance.new("Highlight"))
		hl.FillColor = AUR_V
		hl.OutlineColor = AUR_T
		hl.FillTransparency = 1
		hl.OutlineTransparency = 1
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		local rr0 = rig and rig(char)
		hl.Parent = if rr0 and rr0.visual then rr0.visual else char
		-- mundo vira noite de aurora (so para quem esta perto)
		local cc
		if me or near(root.Position, 120) then
			cc = Instance.new("ColorCorrectionEffect")
			cc.Name = "AuroraNightCC"
			cc.Parent = game:GetService("Lighting")
			own(token, cc)
			TweenService:Create(cc, TweenInfo.new(1.0, Enum.EasingStyle.Sine), {
				Brightness = -0.14, Saturation = -0.25, Contrast = 0.18, TintColor = Color3.fromRGB(196, 186, 255),
			}):Play()
			c.data.cc = cc
		end
		local g0 = root.Position
		local gy = gY(g0, char)
		local _, gmat, gcol = groundInfo(g0)
		-- redemoinho de aurora: fitas subindo em espiral ao redor do personagem
		local rib = {}
		local nr = if low then 3 else 7
		for i = 1, nr do
			local p, tr = ribbon(token, nil, 1.4 + rand() * 1.2, ColorSequence.new(aurAt(i / nr), aurAt(i / nr + 0.3)), 0.45)
			rib[i] = { p = p, tr = tr, ph = i / nr, sp = 6 + rand() * 3, h0 = rand() }
		end
		-- fitas escuras (noite) entre as de luz: contraste do redemoinho como na referencia
		for i = 1, (if low then 1 else 3) do
			local p, tr = ribbon(token, nil, 2.2, ColorSequence.new(NIGHT), 0.5, 0)
			tr.Transparency = ns(0.25, 1)
			rib[#rib + 1] = { p = p, tr = tr, ph = i / 3 + 0.15, sp = -5 - rand() * 2, h0 = rand(), dark = true }
		end
		-- detritos do chao flutuando ao redor (giram e sobem devagar)
		local deb = {}
		for i = 1, (if low then 6 else 14) do
			local s = 0.5 + rand() * 1.3
			local b = own(token, part({ Size = V3(s, s, s), Color = gcol, Material = gmat }))
			b.Material = gmat
			local ang = rand() * math.pi * 2
			deb[i] = { p = b, ang = ang, r = 5 + rand() * 9, h = 0.5 + rand() * 7, spin = V3(rand() * 2, rand() * 2, rand() * 2), d = rand() * 0.6 }
		end
		-- particulas de luz subindo e estrelas no ar
		local host = own(token, part({ Transparency = 1, Size = V3(9, 1, 9), CFrame = CF(V3(g0.X, gy + 0.5, g0.Z)) }))
		local motes = emitter(host, {
			Texture = TEX.Glow, Color = AUR_SEQ, Size = ns(0.5, 0.05), LightEmission = 1, Brightness = 4, Rate = 0,
			Lifetime = NumberRange.new(1, 1.6), Speed = NumberRange.new(3, 7), Acceleration = V3(0, 10, 0),
			Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		})
		local Lp = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = root.CFrame }))
		local L = light(Lp, AUR_V, 16, 0)
		c.data.glow = true
		c.data.deb = deb
		local nextBolt = 0.3
		every(token, dur + 0.7, function(a0, dt, t)
			local rp = rootOf(char)
			if not rp then
				return
			end
			local fadeK = 1
			if c.data.fadeT then
				fadeK = math.max(0, 1 - (t - c.data.fadeT) / 0.6)
			end
			local g = clamp(t / 0.8, 0, 1) * fadeK
			local col = aurAt(t * 0.35)
			hl.FillColor = col
			hl.OutlineColor = aurAt(t * 0.35 + 0.4)
			hl.FillTransparency = 1 - (0.45 + 0.12 * sin(t * 9)) * g
			hl.OutlineTransparency = 1 - 0.95 * g
			Lp.CFrame = rp.CFrame
			L.Color = col
			L.Brightness = 2.5 * g
			L.Range = 12 + 6 * g
			motes.Rate = (if low then 14 else 40) * g * (if c.data.struck then 0.3 else 1)
			local center = V3(rp.Position.X, gy, rp.Position.Z)
			-- redemoinho: ativo durante a carga, recolhe para a lanca na hora do golpe
			local wind = if c.data.struck then math.max(0, 1 - (t - c.data.struck) / 0.4) else clamp(t / 0.5, 0, 1)
			for _, R in ipairs(rib) do
				local k = (R.h0 + t * 0.55) % 1
				local ang = R.ph * math.pi * 2 + t * R.sp
				local rr = (7.5 - 5 * k) * (0.4 + 0.6 * wind)
				local p = center + V3(cos(ang) * rr, 0.5 + k * 16, sin(ang) * rr)
				R.p.CFrame = CF(p)
				R.tr.Enabled = wind > 0.05 and fadeK > 0.05
			end
			-- detritos
			for _, D in ipairs(deb) do
				if not D.thrown then
					local tt = math.max(0, t - D.d)
					local lift = 1 - math.exp(-tt * 1.4)
					local ang = D.ang + tt * 0.6
					local p = center + V3(cos(ang) * D.r, D.h * lift + sin(tt * 2 + D.ang) * 0.3, sin(ang) * D.r)
					D.p.CFrame = CF(p) * CFrame.Angles(D.spin.X * tt, D.spin.Y * tt, D.spin.Z * tt)
				end
			end
			-- raios saindo da ponta da lanca durante a carga
			if not c.data.struck and t > nextBolt and fadeK > 0.5 then
				nextBolt = t + (if low then 0.35 else 0.16) + rand() * 0.12
				local _, tip = bladeEnds(char)
				local ang = rand() * math.pi * 2
				local to = center + V3(cos(ang) * (4 + rand() * 8), rand() * 2, sin(ang) * (4 + rand() * 8))
				bolt(tip, to, if rand() < 0.5 then HOLY_W else aurAt(rand()), 0.18, 0.07)
			end
		end)
		-- olhos/peito: estrela pulsando no peito durante a carga
		local starP, starBB, starImg = VFXKit.billboard("AuroraCore", root.Position, 2, TEX.Flare or TEX.Glow, HOLY_W, 5)
		own(token, starP)
		every(token, 2.4, function(a, _, t)
			local rp = rootOf(char)
			if rp then
				starP.CFrame = rp.CFrame * CF(0, 1.2, -0.8)
			end
			local s = (1.5 + 3.5 * clamp(t / 1.4, 0, 1)) * (1 + 0.15 * sin(t * 30))
			starBB.Size = UDim2.fromScale(s, s)
			starImg.ImageColor3 = aurAt(t * 0.5):Lerp(HOLY_W, 0.5)
			starImg.ImageTransparency = if c.data.struck then 1 else 0.1
			starImg.Rotation = t * 120
		end)
		VFXKit.shockRing(V3(g0.X, gy + 0.3, g0.Z), 12, AUR_T, 0.6)
		sfx(WHOOSH, root.Position, 0.6, 0.6)
		if me then
			fovKick(-6, 0.9, 0.2, 0.9)
		end
	end

	-- lamina/coluna de aurora de 30 m erguida pela ponta da lanca
	FX["DivineRelease:pillar"] = function(d, token)
		local char = d.char
		local h = tonumber(d.h) or 107
		local low = lowQ()
		local c = castOf(token)
		local host = anchorHost(token)
		local _, tip0 = bladeEnds(char)
		local core = own(token, part({ Shape = Enum.PartType.Cylinder, Color = HOLY_W, Size = V3(1, 3, 3) }))
		local mid = own(token, part({ Shape = Enum.PartType.Cylinder, Color = AUR_C, Transparency = 0.55, Size = V3(1, 6, 6) }))
		mid.Material = Enum.Material.ForceField
		-- cortinas de aurora girando em volta da lamina (Beams com textura correndo para cima)
		local beams = {}
		for i = 1, (if low then 2 else 4) do
			local a0, a1 = att(host), att(host)
			local bm = Instance.new("Beam")
			bm.Attachment0, bm.Attachment1 = a0, a1
			bm.Texture = TEX.Trail
			bm.TextureMode = Enum.TextureMode.Stretch
			bm.TextureSpeed = 1.6 + i * 0.4
			bm.LightEmission = 1
			bm.Brightness = 3
			bm.FaceCamera = true
			bm.Width0, bm.Width1 = 7, 2
			bm.Color = ColorSequence.new(aurAt(i / 4), aurAt(i / 4 + 0.5))
			bm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.8, 0.4), NumberSequenceKeypoint.new(1, 1) })
			bm.Segments = 16
			bm.Parent = host
			beams[i] = { b = bm, a0 = a0, a1 = a1, ph = i / 4 }
		end
		local Lp = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(tip0) }))
		local L = light(Lp, HOLY_W, 24, 2.5)
		c.data.pillar = { core = core, mid = mid, beams = beams, L = L, h = h }
		local P = c.data.pillar
		P.dir = V3(0, 1, 0)
		P.len = 0
		every(token, 3.0, function(a, dt, t)
			local _, tip = bladeEnds(char)
			local grow = 1 - (1 - clamp(t / 0.35, 0, 1)) ^ 3
			if not P.swing then
				P.len = h * grow
				P.base = tip
			end
			local base, dir, len = P.base, P.dir, P.len
			local fade = P.fade or 0
			local w = (3 + sin(t * 30) * 0.25) * (1 - fade)
			local cf = CFrame.lookAt(base + dir * len / 2, base + dir * len) * CFrame.Angles(0, math.pi / 2, 0)
			core.Size = V3(len, w, w)
			core.CFrame = cf
			core.Transparency = 0.02 + fade
			mid.Size = V3(len, w * 2.4, w * 2.4)
			mid.CFrame = cf
			mid.Transparency = 0.55 + 0.45 * fade
			for _, B in ipairs(beams) do
				local ang = B.ph * math.pi * 2 + t * 3
				local off = V3(cos(ang), 0, sin(ang)) * 2.5
				B.a0.Position = base + off
				B.a1.Position = base + dir * len + off * 0.3
				B.b.Width0 = 7 * (1 - fade) + 0.1
				B.b.Width1 = 2 * (1 - fade) + 0.1
			end
			Lp.CFrame = CF(base + dir * math.min(len, 20))
			L.Brightness = 2.5 * (1 - fade)
			-- aneis subindo pela lamina
			if not P.swing and rand() < (if low then 0.15 else 0.35) then
				VFXKit.shockRing(base + V3(0, rand() * len, 0), 5 + rand() * 4, aurAt(rand()), 0.4)
			end
		end)
		local rp = rootOf(char)
		if rp then
			local g = V3(rp.Position.X, gY(rp.Position, char) + 0.3, rp.Position.Z)
			VFXKit.shockRing(g, 22, AUR_T, 0.7)
			VFXKit.shockRing(g + V3(0, 0.2, 0), 30, AUR_V, 0.9)
			-- poeira da base
			VFXKit.impact(g + V3(0, 1, 0), AUR_C, 1.4)
		end
		if near(tip0, 200) then
			VFXKit.screenFlash(HOLY_W, if isMe(d) then 0.45 else 0.25, 0.3)
		end
		shake(tip0, 1.2)
		sfx(BOOM, tip0, 0.6, 1.5)
		sfx(WHOOSH, tip0, 0.9, 0.5)
		if isMe(d) then
			fovKick(12, 0.25, 0.6, 0.8)
		end
	end

	-- golpe: a lamina de 30 m tomba em arco sobre o alvo
	FX["DivineRelease:beam"] = function(d, token)
		local c = castOf(token)
		local goal = d.goal
		local travel = tonumber(d.travel) or 0.35
		if typeof(goal) ~= "Vector3" then
			return
		end
		c.data.struck = os.clock() - c.t0
		local P = c.data.pillar
		if not P then
			return
		end
		P.swing = true
		local base = P.base
		local h = P.h
		local toGoal = goal - base
		local dEnd = toGoal.Unit
		local lenEnd = toGoal.Magnitude + 4
		every(token, travel, function(a)
			local e = a * a * a
			-- interpola o angulo (arco de cima para baixo), nao a posicao
			local dir = V3(0, 1, 0):Lerp(dEnd, e)
			if dir.Magnitude < 0.01 then
				dir = dEnd
			end
			P.dir = dir.Unit
			P.len = h + (lenEnd - h) * e
		end)
		-- detritos da carga sao arremessados na direcao do golpe
		for _, D in ipairs(c.data.deb or {}) do
			D.thrown = true
			local p0 = D.p.Position
			local v = (dEnd * V3(1, 0, 1)).Unit * (30 + rand() * 30) + V3(0, 10 + rand() * 10, 0)
			local sp = D.spin
			every(token, 1.4, function(_, _, t)
				D.p.CFrame = CF(p0 + v * t + V3(0, -40 * t * t, 0)) * CFrame.Angles(sp.X * t * 4, sp.Y * t * 4, sp.Z * t * 4)
			end, function()
				D.p:Destroy()
			end)
		end
		sfx(SWING, base, 1, 0.5)
		sfx(LUNGE, goal, 0.8, 0.8)
	end

	-- explosao em leque: lamina central cravada, raios de aurora em leque, tentaculos de noite, raios, cortinas de aurora,
	-- domo, cratera com blocos do chao arremessados e nuvem violeta
	FX["DivineRelease:impact"] = function(d, token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local R = tonumber(d.r) or 40
		local low = lowQ()
		local me = isMe(d)
		local c = castOf(token)
		c.keep = true
		task.delay(5.5, function()
			cleanup(token)
		end)
		local gy = groundInfo(pos)
		local g = V3(pos.X, gy, pos.Z)
		-- plano do leque: de frente para quem lancou
		local from = if typeof(d.from) == "Vector3" then d.from else g + V3(0, 0, 30)
		local fwd = ((g - from) * V3(1, 0, 1))
		fwd = if fwd.Magnitude > 0.1 then fwd.Unit else V3(0, 0, -1)
		local right = fwd:Cross(V3(0, 1, 0)).Unit
		local P = c.data.pillar
		if P then
			local t0 = os.clock()
			task.spawn(function()
				while os.clock() - t0 < 0.6 do
					P.fade = clamp((os.clock() - t0) / 0.6, 0, 1)
					task.wait()
				end
				P.fade = 1
			end)
		end
		VFXKit.impact(g + V3(0, 3, 0), HOLY_W, 3.4)
		if near(g, 260) then
			VFXKit.screenFlash(if me then HOLY_W else AUR_V, if me then 0.75 else 0.4, 0.45)
		end
		if me then
			VFXKit.hitStop(0.14)
			fovKick(16, 0.1, 0.2, 0.9)
		end
		-- 1) lamina central de luz cravada no chao (losango alto)
		local bladeH = 70
		local bl = {}
		for s = -1, 1, 2 do
			local w = VFXKit.part("AuroraBlade", V3(0.4, bladeH, 5), CFrame.identity)
			local wm = Instance.new("SpecialMesh")
			wm.MeshType = Enum.MeshType.Wedge
			wm.Parent = w
			w.Material = Enum.Material.Neon
			w.Color = HOLY_W
			w.Parent = VFXKit.folder()
			bl[#bl + 1] = { p = w, s = s }
		end
		local bH = VFXKit.part("AuroraBladeHost", V3(0.2, 0.2, 0.2), CF(g))
		bH.Parent = VFXKit.folder()
		VFXKit.animate(bH, 1.3, function(k)
			local grow = 1 - (1 - math.min(1, k / 0.12)) ^ 3
			local thin = 1 - clamp((k - 0.3) / 0.7, 0, 1)
			local hh = bladeH * grow
			for _, B in ipairs(bl) do
				local wdt = 11 * thin + 0.1
				-- cunha: angulo reto no topo do eixo central, ponta para baixo (cravada), aba para o lado B.s
				local half = wdt / 2
				B.p.Size = V3(0.4, hh, half)
				local Y = V3(0, -1, 0)
				local Z = -right * B.s
				B.p.CFrame = CFrame.fromMatrix(g + V3(0, hh / 2, 0) + right * B.s * half / 2, Y:Cross(Z), Y, Z)
				B.p.Transparency = 0.05 + 0.95 * clamp((k - 0.5) / 0.5, 0, 1)
			end
		end)
		task.delay(1.35, function()
			for _, B in ipairs(bl) do
				B.p:Destroy()
			end
		end)
		-- 2) leque de raios de aurora (no plano de frente para quem lancou)
		local nF = if low then 8 else 18
		for i = 1, nF do
			local ang = rad(-82 + 164 * (i - 1) / (nF - 1)) + (rand() - 0.5) * 0.08
			local dir = (V3(0, cos(ang), 0) + right * sin(ang)).Unit
			local len = (60 + rand() * 40) * (1 - math.abs(ang) / 3.2)
			local colr = if i % 4 == 0 then HOLY_W else aurAt(i / nF + rand() * 0.1)
			local w = VFXKit.part("AuroraRay", V3(0.3, 1, 1), CFrame.identity)
			local wm = Instance.new("SpecialMesh")
			wm.MeshType = Enum.MeshType.Wedge
			wm.Parent = w
			w.Material = Enum.Material.Neon
			w.Color = colr
			w.Parent = VFXKit.folder()
			local delay = math.abs(ang) * 0.05
			VFXKit.animate(w, 1.1 + delay, function(k0)
				local k = clamp((k0 * (1.1 + delay) - delay) / 1.1, 0, 1)
				local grow = 1 - (1 - math.min(1, k / 0.18)) ^ 3
				local L2 = len * grow + 0.1
				local wd = (7 + (i % 3) * 1.5) * (1 - k) ^ 0.7 + 0.05
				-- cunha: base larga no centro, ponta para fora
				w.Size = V3(0.3, wd, L2)
				local Z = -dir
				local Y = fwd:Cross(dir).Unit
				w.CFrame = CFrame.fromMatrix(g + dir * L2 / 2 - fwd * 0.5, Y:Cross(Z), Y, Z)
				w.Transparency = if k <= 0 then 1 else 0.05 + 0.95 * clamp((k - 0.45) / 0.55, 0, 1)
			end)
		end
		-- 3) tentaculos de noite (fitas escuras curvas saindo do centro, como chamas negras)
		for i = 1, (if low then 4 else 10) do
			local p, tr = ribbon(token, nil, 2.6 + rand() * 1.5, ColorSequence.new(NIGHT, AUR_V), 0.6, 0)
			tr.Transparency = ns(0.15, 1)
			local side = if i % 2 == 0 then 1 else -1
			local a1 = rand() * 0.8 + 0.2
			local c1 = g + right * side * R * (0.3 + rand() * 0.2) + V3(0, 10 + rand() * 18, 0)
			local e1 = g + right * side * R * (0.6 + rand() * 0.5) + fwd * (rand() * 2 - 1) * 10 + V3(0, 4 + rand() * 25, 0)
			every(token, 0.75, function(a)
				local e = 1 - (1 - a) ^ 2
				local q1 = g:Lerp(c1, e)
				local q2 = c1:Lerp(e1, e)
				p.CFrame = CF(q1:Lerp(q2, e) + V3(0, sin(a * 9 + i) * a1, 0))
			end)
		end
		-- 4) domo e aneis
		local dome = VFXKit.part("AuroraDome", V3(1, 1, 1), CF(g))
		dome.Shape = Enum.PartType.Ball
		dome.Material = Enum.Material.ForceField
		dome.Color = AUR_V
		dome.Parent = VFXKit.folder()
		VFXKit.animate(dome, 1.2, function(k)
			local e = 1 - (1 - k) ^ 4
			local dd = R * 2 * e + 2
			dome.Size = V3(dd, dd, dd)
			dome.Color = aurAt(k * 0.8)
			dome.Transparency = k ^ 1.5
		end)
		VFXKit.shockRing(g + V3(0, 0.4, 0), R * 1.3, HOLY_W, 0.5)
		task.delay(0.08, function()
			VFXKit.shockRing(g + V3(0, 0.6, 0), R * 1.9, AUR_T, 0.8)
		end)
		task.delay(0.16, function()
			VFXKit.shockRing(g + V3(0, 0.8, 0), R * 2.4, AUR_V, 1.0)
		end)
		for i = 1, (if low then 2 else 4) do
			local tilt = CFrame.Angles(rad(rand() * 60 - 30), rand() * 6, rad(rand() * 60 - 30))
			task.delay(i * 0.04, function()
				VFXKit.shockRing(g + V3(0, 3 + i, 0), R * (0.7 + i * 0.12), aurAt(i / 4), 0.55, tilt)
			end)
		end
		-- 5) cratera com placas do chao e blocos arremessados
		holyCrater(token, g, R * 0.45, low)
		-- 6) raios caindo ao redor
		for i = 1, (if low then 3 else 7) do
			task.delay(0.05 + rand() * 0.6, function()
				local ang = rand() * math.pi * 2
				local p = g + V3(cos(ang), 0, sin(ang)) * R * (0.4 + rand() * 0.7)
				p = V3(p.X, groundInfo(p), p.Z)
				bolt(p + V3(rand() * 10 - 5, 55 + rand() * 20, rand() * 10 - 5), p, if rand() < 0.5 then HOLY_W else aurAt(rand()), 0.35, 0.09)
				VFXKit.shockRing(p + V3(0, 0.3, 0), 6, AUR_C, 0.3)
			end)
		end
		-- 7) cortinas de aurora subindo do chao em volta da cratera (assinatura da habilidade)
		local host = anchorHost(token)
		local cur = {}
		for i = 1, (if low then 4 else 9) do
			local ang = i / (if low then 4 else 9) * math.pi * 2 + rand() * 0.3
			local rr = R * (0.55 + rand() * 0.35)
			local p0 = g + V3(cos(ang) * rr, 0, sin(ang) * rr)
			p0 = V3(p0.X, groundInfo(p0), p0.Z)
			local a0, a1 = att(host, p0), att(host, p0)
			local bm = Instance.new("Beam")
			bm.Attachment0, bm.Attachment1 = a0, a1
			bm.Texture = TEX.Trail
			bm.TextureSpeed = 1.2
			bm.LightEmission = 1
			bm.Brightness = 2.5
			bm.FaceCamera = true
			bm.Segments = 12
			bm.CurveSize0, bm.CurveSize1 = 6, -6
			bm.Color = ColorSequence.new(aurAt(i / 9), aurAt(i / 9 + 0.35))
			bm.Parent = host
			cur[i] = { b = bm, a0 = a0, a1 = a1, p0 = p0, h = 30 + rand() * 25, ph = rand() * 6 }
		end
		every(token, 2.8, function(a, _, t)
			local rise = 1 - (1 - math.min(1, t / 0.5)) ^ 2
			local out = clamp((a - 0.55) / 0.45, 0, 1)
			for _, C in ipairs(cur) do
				C.a1.Position = C.p0 + V3(sin(t * 1.5 + C.ph) * 3, C.h * rise, cos(t * 1.3 + C.ph) * 3)
				C.b.Width0 = 5 * (1 - out)
				C.b.Width1 = 9 * (1 - out)
				C.b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.85), NumberSequenceKeypoint.new(0.2, 0.3 + 0.7 * out),
					NumberSequenceKeypoint.new(0.8, 0.45 + 0.55 * out), NumberSequenceKeypoint.new(1, 1) })
			end
		end)
		-- 8) nuvem violeta e particulas de aurora
		local cl = own(token, part({ Transparency = 1, Size = V3(R * 0.4, 1, R * 0.4), CFrame = CF(g + V3(0, 2, 0)) }))
		local cloud = emitter(cl, {
			Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(235, 225, 255), AUR_V, NIGHT),
			Size = ns(10, 26), Transparency = ns(0.25, 1), Lifetime = NumberRange.new(2, 3), Speed = NumberRange.new(14, 24),
			Drag = 0.9, SpreadAngle = Vector2.new(35, 35), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30),
			LightEmission = 0.4, Shape = Enum.ParticleEmitterShape.Disc, EmissionDirection = Enum.NormalId.Top,
		})
		cloud:Emit(if low then 8 else 20)
		local sp = own(token, part({ Transparency = 1, Size = V3(2, 2, 2), CFrame = CF(g + V3(0, 3, 0)) }))
		local sparks = emitter(sp, {
			Texture = TEX.Spark or TEX.Glow, Color = AUR_SEQ, Size = ns(1.2, 0.1), LightEmission = 1, Brightness = 5,
			Lifetime = NumberRange.new(0.8, 1.6), Speed = NumberRange.new(30, 70), Drag = 2, Acceleration = V3(0, -12, 0),
			SpreadAngle = Vector2.new(180, 180),
		})
		sparks:Emit(if low then 30 else 90)
		local fl = VFXKit.part("AuroraLight", V3(0.2, 0.2, 0.2), CF(g + V3(0, 8, 0)))
		fl.Parent = VFXKit.folder()
		local Lg = light(fl, AUR_V, 60, 9)
		VFXKit.animate(fl, 2.2, function(k)
			Lg.Color = aurAt(k * 1.5)
			Lg.Brightness = 9 * (1 - k) ^ 2
		end)
		-- explosoes secundarias em leque
		for i = 1, (if low then 3 else 6) do
			task.delay(0.2 + i * 0.08, function()
				local p = g + right * (rand() * 2 - 1) * R * 0.9 + fwd * (rand() * 2 - 1) * R * 0.5
				VFXKit.impact(p + V3(0, 2, 0), aurAt(rand()), 1.5)
				shake(p, 0.4)
				sfx(BOOM, p, 0.4, 1.2 + rand() * 0.4)
			end)
		end
		shake(g, 3)
		sfx(BOOM, g, 1, 0.5)
		sfx(BOOM, g, 0.9, 0.85)
		sfx(HIT, g, 0.9, 0.7)
	end

	FX["DivineRelease:fade"] = function(d, token)
		local c = castOf(token)
		c.data.fadeT = os.clock() - c.t0
		local cc = c.data.cc
		if cc and cc.Parent then
			TweenService:Create(cc, TweenInfo.new(0.9, Enum.EasingStyle.Sine), { Brightness = 0, Saturation = 0, Contrast = 0, TintColor = Color3.new(1, 1, 1) }):Play()
		end
	end
end
