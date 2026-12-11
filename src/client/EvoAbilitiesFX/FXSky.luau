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
		every(token, dur + 0.25, function(a0, dt, t)
			if c.data.thrown then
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
		local L = 16
		local shaft = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(L, 0.6, 0.6), Color = HOLY_W }))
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

	-- explosao celestial (~10 m): clarao, coluna de luz que sobe, aneis dourados geometricos, estilhacos de luz e penas
	FX["CelestialSpear:impact"] = function(d, token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local R = tonumber(d.r) or 35
		local low = lowQ()
		local me = isMe(d)
		local g = V3(pos.X, gY(pos), pos.Z)
		VFXKit.impact(pos, HOLY_W, 3)
		VFXKit.screenFlash(HOLY_W, if me then 0.45 else 0.15, 0.25)
		-- selo no chao abrindo
		local s1, l1 = halo(CF(g + V3(0, 0.15, 0)), 1, HOLY_G, 0.9)
		local s2, l2 = halo(CF(g + V3(0, 0.2, 0)), 1, HOLY_W, 0.9, TEX.Burst or TEX.Ring)
		VFXKit.animate(s1, 1.4, function(k)
			local e = 1 - (1 - math.min(1, k / 0.3)) ^ 3
			s1.Size = V3(R * 1.4 * e, 0.05, R * 1.4 * e)
			s1.CFrame = CF(g + V3(0, 0.15, 0)) * CFrame.Angles(0, k * 1.2, 0)
			for _, im in ipairs(l1) do
				im.ImageTransparency = 0.1 + 0.9 * clamp((k - 0.5) / 0.5, 0, 1)
			end
		end)
		VFXKit.animate(s2, 1.2, function(k)
			local e = 1 - (1 - math.min(1, k / 0.25)) ^ 3
			s2.Size = V3(R * 0.9 * e, 0.05, R * 0.9 * e)
			s2.CFrame = CF(g + V3(0, 0.2, 0)) * CFrame.Angles(0, -k * 2, 0)
			for _, im in ipairs(l2) do
				im.ImageTransparency = 0.1 + 0.9 * clamp((k - 0.45) / 0.55, 0, 1)
			end
		end)
		-- coluna de luz subindo
		local col = VFXKit.part("HolyColumn", V3(1, 1, 1), CF(g))
		col.Shape = Enum.PartType.Cylinder
		col.Material = Enum.Material.Neon
		col.Color = HOLY_W
		col.Parent = VFXKit.folder()
		VFXKit.animate(col, 0.8, function(k)
			local hgt = 70 * (1 - (1 - math.min(1, k / 0.2)) ^ 2)
			local w = 6 * (1 - k) ^ 1.3 + 0.2
			col.Size = V3(hgt, w, w)
			col.CFrame = CF(g + V3(0, hgt / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
			col.Transparency = k ^ 1.4
		end)
		VFXKit.shockRing(g + V3(0, 0.4, 0), R, HOLY_W, 0.5)
		task.delay(0.1, function()
			VFXKit.shockRing(g + V3(0, 0.6, 0), R * 1.3, HOLY_G, 0.6)
		end)
		-- estilhacos de luz e penas
		for _ = 1, (if low then 6 else 14) do
			local dv = V3(rand() * 2 - 1, 0.3 + rand(), rand() * 2 - 1).Unit
			VFXKit.streakLine(pos, dv, 8 + rand() * 10, if rand() < 0.5 then HOLY_W else HOLY_G, 0.3)
		end
		featherBurst(pos + V3(0, 1, 0), if low then 10 else 24, 26, 1.8)
		VFXKit.emit("Sparks", pos, if low then 10 else 24, HOLY_G)
		local fl = VFXKit.part("HolyLight", V3(0.2, 0.2, 0.2), CF(g + V3(0, 5, 0)))
		fl.Parent = VFXKit.folder()
		local Lg = light(fl, HOLY_W, R * 1.5, 6)
		VFXKit.animate(fl, 0.9, function(k)
			Lg.Brightness = 6 * (1 - k) ^ 2
		end)
		shake(g, 1.4)
		if me then
			VFXKit.hitStop(0.08)
		end
		sfx(BOOM, g, 0.9, 1.1)
		sfx(HIT, g, 0.8, 1.2)
	end
end
