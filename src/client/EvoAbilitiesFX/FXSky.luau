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
	-- a PROPRIA lanca gigante e arremessada: clone do modelo real da arma no tamanho ampliado (o servidor esconde a
	-- original com WeaponHidden), voa de ponta, com asas de penas, halos e rastro; crava no chao e fica la ate voltar
	local function cloneSpear(char)
		local w = weaponOf(char)
		if not w then
			return nil
		end
		local arch = w.Archivable
		w.Archivable = true
		local ok, cl = pcall(function()
			return w:Clone()
		end)
		w.Archivable = arch
		if not ok or not cl then
			return nil
		end
		for _, dsc in ipairs(cl:GetDescendants()) do
			if dsc:IsA("Script") or dsc:IsA("LocalScript") or dsc:IsA("ModuleScript") or dsc:IsA("JointInstance") or dsc:IsA("Constraint") then
				dsc:Destroy()
			elseif dsc:IsA("ParticleEmitter") or dsc:IsA("Trail") or dsc:IsA("Beam") then
				dsc.Enabled = true
			elseif dsc:IsA("BasePart") then
				dsc.LocalTransparencyModifier = 0
				dsc.Anchored = true
				dsc.CanCollide = false
				dsc.CanQuery = false
				dsc.CanTouch = false
			end
		end
		cl.Name = "ThrownCelestialSpear"
		cl.Anchored = true
		cl.CanCollide = false
		cl.CanQuery = false
		cl.CanTouch = false
		cl.LocalTransparencyModifier = 0
		cl.Transparency = w.Transparency
		local tipA = w:FindFirstChild("BladeTip")
		local baseA = w:FindFirstChild("BladeBase")
		local tipL = if tipA then tipA.Position else V3(0, w.Size.Y * 0.5, 0)
		-- os Attachments nao escalam com a arma ampliada: corrige pela razao entre meia-altura atual e a ponta autoral
		local extent = math.max(math.abs((tipA and tipA.Position.Y) or 0), math.abs((baseA and baseA.Position.Y) or 0))
		local r = if extent > 0.05 then math.max(1, (w.Size.Y * 0.5) / extent) else 1
		tipL *= r
		local baseL = (if baseA then baseA.Position else V3(0, -w.Size.Y * 0.5, 0)) * r
		local axis = tipL - baseL
		axis = if axis.Magnitude > 0.01 then axis.Unit else V3(0, 1, 0)
		-- rotacao que leva o eixo local da lanca para -Z (assim CFrame.lookAt(dir) aponta a ponta para dir)
		local fix = CFrame.fromRotationBetweenVectors(axis, V3(0, 0, -1))
		return { part = cl, tipL = tipL, axis = axis, fix = fix, size = cl.Size, src = w }
	end
	-- posiciona a lanca com a ponta em tipP apontando para dir (com rolagem opcional em torno do eixo)
	local function placeSpear(S, tipP, dir, roll, scaleK)
		local k = scaleK or 1
		local rot = CFrame.lookAt(Vector3.zero, dir) * S.fix * CFrame.fromAxisAngle(S.axis, roll or 0)
		local center = tipP - rot:VectorToWorldSpace(S.tipL * k)
		S.part.Size = S.size * k
		S.part.CFrame = rot + center
	end

	FX["CelestialSpear:throw"] = function(d, token)
		local from, goal, travel = d.from, d.goal, tonumber(d.travel) or 0.4
		if typeof(goal) ~= "Vector3" then
			return
		end
		-- a ponta crava no chao sob o alvo (atravessa o alvo no caminho)
		goal = V3(goal.X, gY(goal, d.char) - 1.6, goal.Z)
		local c = castOf(token)
		c.data.thrown = true
		c.keep = true
		task.delay(travel + 7, function()
			cleanup(token) -- seguranca se o impacto nunca chegar (o impacto agenda a limpeza normal)
		end)
		local low = lowQ()
		local char = d.char
		local _, tip0 = bladeEnds(char)
		from = if typeof(tip0) == "Vector3" then tip0 else from
		local S = cloneSpear(char)
		if S then
			own(token, S.part)
			S.part.Parent = VFXKit.folder()
			-- contorno sagrado no modelo real (sem virar "feixe")
			local hl = Instance.new("Highlight")
			hl.FillColor = HOLY_G
			hl.OutlineColor = HOLY_W
			hl.FillTransparency = 0.82
			hl.OutlineTransparency = 0.15
			hl.DepthMode = Enum.HighlightDepthMode.Occluded
			hl.Parent = S.part
			c.data.spear = S
		end
		local Lsp = if S then S.size.Y else 22
		local wings = {}
		for i = 1, (if low then 2 else 4) do
			local F = feather(3 + i * 0.4, if i % 2 == 0 then HOLY_G else HOLY_W)
			own(token, F.holder)
			wings[i] = F
		end
		local rings = {}
		for i = 1, (if low then 2 else 3) do
			local p, l = halo(CFrame.identity, 2, if i == 2 then HOLY_G else HOLY_W, 0.8)
			own(token, p)
			rings[i] = { p = p, l = l, k = i / 4 }
		end
		-- rastro preso na lanca (a cauda de luz fica atras; o objeto continua sendo a lanca)
		local trHost = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2) }))
		local a0 = Instance.new("Attachment")
		a0.Position = V3(0, 1.1, 0)
		a0.Parent = trHost
		local a1 = Instance.new("Attachment")
		a1.Position = V3(0, -1.1, 0)
		a1.Parent = trHost
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Texture = TEX.Trail
		tr.LightEmission = 1
		tr.Brightness = 2
		tr.Lifetime = 0.3
		tr.FaceCamera = true
		tr.Color = ColorSequence.new(HOLY_W, HOLY_G)
		tr.Transparency = ns(0.35, 1)
		tr.Parent = trHost
		local Lt = light(trHost, HOLY_W, 22, 3)
		sfx(LUNGE, from, 0.9, 1.1)
		sfx(WHOOSH, from, 0.8, 0.9)
		if isMe(d) then
			VFXKit.speedLines(HOLY_W, travel + 0.15, 0.6)
		end
		local dir = (goal - from)
		dir = if dir.Magnitude > 0.1 then dir.Unit else V3(0, -1, 0)
		local shed = 0
		every(token, travel, function(a, dt, t)
			local e = a * a * (3 - 2 * a)
			local tipP = from:Lerp(goal, e)
			if S then
				placeSpear(S, tipP, dir, t * 3)
			end
			local s = dir:Cross(V3(0, 1, 0))
			s = if s.Magnitude > 0.05 then s.Unit else V3(1, 0, 0)
			local nn = s:Cross(dir)
			trHost.CFrame = CFrame.lookAt(tipP - dir * Lsp * 0.75, tipP - dir * Lsp * 0.75 + dir, nn)
			local gp = tipP - dir * (Lsp * 0.62)
			for i, F in ipairs(wings) do
				local sd = if i % 2 == 0 then 1 else -1
				local ang = sd * (0.7 + (i - 1) * 0.08)
				local out = (s * math.sin(ang) * sd - dir * math.cos(ang) * 0.6 + nn * 0.2 * ((i % 3) - 1)).Unit
				F.set(CFrame.lookAt(gp + out * F.len * 0.5, gp + out * F.len), 1)
			end
			for _, R in ipairs(rings) do
				local kp = (R.k + t * 2) % 1
				local pos = tipP - dir * (Lsp * 0.15 + kp * Lsp * 0.7)
				local rs = 4.2 * (1 - kp * 0.5)
				R.p.Size = V3(rs, 0.05, rs)
				R.p.CFrame = CFrame.lookAt(pos, pos + dir) * CFrame.Angles(math.pi / 2, 0, 0) * CFrame.Angles(0, t * 8, 0)
				for _, im in ipairs(R.l) do
					im.ImageTransparency = 0.25 + 0.75 * kp
				end
			end
			shed += dt
			if shed > (if low then 0.08 else 0.035) then
				shed = 0
				featherBurst(tipP - dir * (Lsp * (0.3 + rand() * 0.5)), 1, 6, 0.9)
			end
		end, function()
			-- crava no chao: ponta enterrada, haste inclinada, tremendo com o impacto
			if S then
				local stuck = goal
				c.data.stuck = { tip = stuck, dir = dir }
				every(token, 1.2, function(_, _, t)
					if c.data.returning then
						return
					end
					local wob = math.exp(-t * 5) * sin(t * 45) * 0.06
					local dd = (dir + V3(wob, 0, wob)).Unit
					placeSpear(S, stuck, dd, 0)
				end)
			end
			tr.Enabled = false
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

	-- poeira radial rente ao chao (base surge): anel de emissores apontando para fora
	local function radialDust(token, g, n, speed, colorSeq, size, life, perHost, lightE)
		local hosts = {}
		for i = 1, n do
			local ang = (i + rand() * 0.5) / n * math.pi * 2
			local out = V3(cos(ang), 0.06, sin(ang)).Unit
			local h = own(token, part({ Transparency = 1, Size = V3(2, 2, 2), CFrame = CFrame.lookAt(g + V3(0, 1.2, 0) + out * 2, g + V3(0, 1.2, 0) + out * 3) }))
			local pe = emitter(h, {
				Texture = TEX.Smoke, Color = colorSeq, Size = size, Transparency = ns(0.25, 0.55, 1),
				Lifetime = life, Speed = speed, Drag = 1.6, SpreadAngle = Vector2.new(14, 6),
				Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-50, 50), LightEmission = lightE or 0.15, LightInfluence = 0.6,
				EmissionDirection = Enum.NormalId.Front, Acceleration = V3(0, 1.5, 0),
			})
			pe:Emit(perHost)
			hosts[i] = h
		end
		return hosts
	end
	-- vento no espectador: quando a onda de choque passa pela camera, poeira e riscos atravessam a tela
	local function cameraWind(token, g, dur, strength)
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		local h = own(token, part({ Transparency = 1, Size = V3(8, 5, 1) }))
		local dust = emitter(h, {
			Texture = TEX.Smoke, Color = cs(Color3.fromRGB(255, 236, 200), Color3.fromRGB(170, 150, 130)), Size = ns(1.5, 5),
			Transparency = ns(0.45, 1), Lifetime = NumberRange.new(0.25, 0.45), Speed = NumberRange.new(70, 110),
			SpreadAngle = Vector2.new(12, 12), LightEmission = 0.2, LightInfluence = 0.5, Rate = 0,
			Shape = Enum.ParticleEmitterShape.Box, EmissionDirection = Enum.NormalId.Front,
		})
		local streak = emitter(h, {
			Texture = TEX.Line or TEX.Spark, Color = cs(HOLY_W, HOLY_G), Size = ns(0.15, 0.05), Transparency = ns(0.2, 1),
			Lifetime = NumberRange.new(0.12, 0.2), Speed = NumberRange.new(140, 200), LightEmission = 1, Rate = 0,
			Shape = Enum.ParticleEmitterShape.Box, EmissionDirection = Enum.NormalId.Front, Orientation = Enum.ParticleOrientation.VelocityParallel,
			Squash = NumberSequence.new(-3),
		})
		every(token, dur, function(a)
			local cp = cam.CFrame.Position
			local away = (cp - g) * V3(1, 0, 1)
			away = if away.Magnitude > 0.1 then away.Unit else cam.CFrame.LookVector
			local k = (1 - a) * strength
			-- comeca um pouco "contra" o vento, na frente da camera, e sopra passando por ela
			local src = cp - away * 10 + cam.CFrame.LookVector * 6
			h.CFrame = CFrame.lookAt(src, src + away + V3(0, 0.05, 0))
			dust.Rate = 90 * k
			streak.Rate = 120 * k
		end, function()
			dust.Rate = 0
			streak.Rate = 0
		end)
	end

	-- explosao celestial em escala de "bomba": implosao -> clarao (duplo) -> bola de fogo de luz dourada -> onda de choque
	-- esferica muito rapida (domo de condensacao) -> poeira de base rolando para fora (base surge) e riscos de vento no
	-- chao -> cratera e rochas arremessadas -> a bola sobe puxando o tronco de poeira e abre o chapeu (cogumelo) que rola
	-- sobre si -> anel de Wilson no meio do tronco -> a onda chega ao espectador com atraso (vento, tremor, estrondo).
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
		task.delay(7, function()
			cleanup(token)
		end)
		local gy, gmat, gcol = groundInfo(pos)
		local air = pos.Y - gy > 8 -- 12/12: explosao no ar quando o alvo voa (sem cratera/poeira de chao)
		local g = if air then pos else V3(pos.X, gy, pos.Z)
		local dustSeq = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 238, 200)),
			ColorSequenceKeypoint.new(0.35, gcol:Lerp(Color3.fromRGB(230, 190, 140), 0.5)),
			ColorSequenceKeypoint.new(1, gcol:Lerp(Color3.fromRGB(120, 110, 105), 0.5)),
		})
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
			local t0 = os.clock()
			-- 2) clarao duplo: o mundo estoura de luz, escurece quando a frente de choque cobre a bola e volta a clarear
			if near(g, 320) then
				VFXKit.screenFlash(HOLY_W, if me then 0.85 else 0.45, 0.5)
				local cc = Instance.new("ColorCorrectionEffect")
				cc.Name = "CelestialNukeCC"
				cc.Parent = game:GetService("Lighting")
				own(token, cc)
				every(token, 2.2, function(a, _, t)
					local f = math.exp(-t * 2.2)
					local dip = 1 - 0.55 * math.exp(-((t - 0.28) / 0.08) ^ 2)
					cc.Brightness = 0.42 * f * dip
					cc.Contrast = 0.12 * f
					cc.Saturation = -0.15 * f
					cc.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(255, 232, 196), f)
				end)
			end
			if me then
				VFXKit.hitStop(0.13)
				fovKick(14, 0.08, 0.25, 1.2)
			end
			-- 3) bola de fogo de luz: branca -> dourada -> ambar, cresce rapido e depois sobe como balao
			local H = R * 1.7
			local fb = own(token, part({ Shape = Enum.PartType.Ball, Size = V3(2, 2, 2), CFrame = CF(g), Color = HOLY_W }))
			local fbShell = own(token, part({ Shape = Enum.PartType.Ball, Size = V3(2, 2, 2), CFrame = CF(g), Color = HOLY_G, Transparency = 0.4 }))
			fbShell.Material = Enum.Material.ForceField
			local gP, gBB, gImg = VFXKit.billboard("NukeGlow", g, 10, TEX.Glow, HOLY_W, 3)
			own(token, gP)
			local fbL = light(fb, HOLY_W, 60, 10)
			c.data.fb = fb
			local fbFl = emitter(fb, {
				Texture = TEX.AuraFlame or TEX.Smoke, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, HOLY_W),
					ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 214, 140)), ColorSequenceKeypoint.new(1, Color3.fromRGB(230, 140, 80)) }),
				Size = ns(R * 0.22, R * 0.32, R * 0.1), Transparency = ns(0.2, 0.4, 1), Lifetime = NumberRange.new(0.5, 0.8),
				Speed = NumberRange.new(4, 10), LightEmission = 0.8, Rate = if low then 18 else 45, Shape = Enum.ParticleEmitterShape.Sphere,
				ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60),
			})
			if TEX.AuraFlame then
				fbFl.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
				fbFl.FlipbookMode = Enum.ParticleFlipbookMode.Loop
				fbFl.FlipbookFramerate = NumberRange.new(20, 28)
				fbFl.FlipbookStartRandom = true
			end
			task.delay(2.2, function()
				fbFl.Rate = 0
			end)
			local function fbColor(k)
				if k < 0.15 then
					return HOLY_W:Lerp(Color3.fromRGB(255, 240, 190), k / 0.15)
				elseif k < 0.45 then
					return Color3.fromRGB(255, 240, 190):Lerp(Color3.fromRGB(255, 196, 110), (k - 0.15) / 0.3)
				end
				return Color3.fromRGB(255, 196, 110):Lerp(Color3.fromRGB(205, 140, 90), (k - 0.45) / 0.55)
			end
			local fbC = g
			every(token, 4.2, function(a, _, t)
				local grow = 1 - (1 - math.min(1, t / 0.35)) ^ 3
				local rise = 1 - math.exp(-math.max(0, t - 0.25) * 0.75)
				local d0 = R * 0.85 * grow * (1 + 0.25 * rise)
				fbC = g + V3(0, d0 * 0.45 + H * rise, 0)
				local col = fbColor(a)
				fb.Size = V3(d0, d0 * 0.92, d0)
				fb.CFrame = CF(fbC)
				fb.Color = col
				fb.Transparency = 0.12 + 0.88 * clamp((a - 0.18) / 0.5, 0, 1) ^ 1.2
				fbShell.Size = fb.Size * 1.12
				fbShell.CFrame = fb.CFrame * CFrame.Angles(0, t * 0.6, 0)
				fbShell.Color = col
				fbShell.Transparency = 0.4 + 0.6 * clamp(a / 0.8, 0, 1)
				gP.CFrame = CF(fbC)
				local gs = R * (1.2 + 2.2 * grow) * (1 - 0.6 * a)
				gBB.Size = UDim2.fromScale(gs, gs)
				gImg.ImageColor3 = col
				gImg.ImageTransparency = 0.2 + 0.8 * clamp(a / 0.45, 0, 1)
				fbL.Color = col
				fbL.Brightness = 10 * (1 - a) ^ 1.5
				fbL.Range = 60
			end)
			c.data.fbCenter = function()
				return fbC
			end
			-- 4) onda de choque esferica (domo de condensacao) muito mais rapida que tudo
			local shockR = R * 3.4
			local shockT = 0.75
			local dome = VFXKit.part("NukeShock", V3(1, 1, 1), CF(g))
			dome.Shape = Enum.PartType.Ball
			dome.Material = Enum.Material.ForceField
			dome.Color = Color3.fromRGB(255, 246, 225)
			dome.Parent = VFXKit.folder()
			VFXKit.animate(dome, shockT, function(k)
				local e = 1 - (1 - k) ^ 2.2
				local dd = 4 + shockR * 2 * e
				dome.Size = V3(dd, dd * 0.8, dd)
				dome.CFrame = CF(g)
				dome.Transparency = 0.15 + 0.85 * k
			end)
			VFXKit.shockRing(g + V3(0, 0.4, 0), shockR, HOLY_W, shockT)
			task.delay(0.05, function()
				VFXKit.shockRing(g + V3(0, 0.6, 0), shockR * 0.75, HOLY_G, shockT * 1.2)
			end)
			-- 5) base surge: poeira do chao rolando para fora + riscos de vento rentes ao chao
			if not air then
				radialDust(token, g, if low then 8 else 16, NumberRange.new(R * 2.0, R * 3.0), dustSeq, ns(6, 16, 24),
					NumberRange.new(2.2, 3.2), if low then 2 else 4, 0.2)
			end
			for i = 1, (if low then 12 else 30) do
				local ang = i / (if low then 12 else 30) * math.pi * 2 + rand() * 0.15
				local dv = V3(cos(ang), 0.03 + rand() * 0.06, sin(ang)).Unit
				task.delay(rand() * 0.25, function()
					VFXKit.streakLine(g + V3(0, 0.8 + rand() * 2.5, 0) + dv * R * (0.3 + rand() * 0.3), dv, R * (0.9 + rand() * 0.8),
						if i % 3 == 0 then HOLY_G else HOLY_W, 0.35)
				end)
			end
			local wd = own(token, part({ Transparency = 1, Size = V3(R, 1, R), CFrame = CF(g + V3(0, 1, 0)) }))
			local windDust = emitter(wd, {
				Texture = TEX.Spark or TEX.Glow, Color = cs(Color3.fromRGB(255, 230, 190), Color3.fromRGB(200, 170, 140)), Size = ns(0.35, 0.1),
				Transparency = ns(0.1, 1), Lifetime = NumberRange.new(0.6, 1.0), Speed = NumberRange.new(R * 3, R * 4.5), Drag = 1.2,
				SpreadAngle = Vector2.new(4, 180), EmissionDirection = Enum.NormalId.Right, Orientation = Enum.ParticleOrientation.VelocityParallel,
				Squash = NumberSequence.new(-2.5), LightEmission = 0.8,
			})
			windDust:Emit(if low then 40 else 110)
			-- 6) cratera (placas do chao erguidas) + rochas arremessadas longe com rastro de poeira
			if not air then
				holyCrater(token, g, R * 0.5, low)
			end
			for _ = 1, (if air then 0 elseif low then 5 else 12) do
				local s = 1.2 + rand() * 2.4
				local rock = own(token, part({ Size = V3(s, s * 0.8, s * 0.9), Color = gcol, Material = gmat }))
				rock.Material = gmat
				local ang = rand() * math.pi * 2
				local v = V3(cos(ang) * (R * 0.9 + rand() * R), 30 + rand() * 35, sin(ang) * (R * 0.9 + rand() * R))
				local spin = V3(rand() * 8, rand() * 8, rand() * 8)
				local ra = Instance.new("Attachment")
				ra.Parent = rock
				local rpe = emitter(rock, {
					Texture = TEX.Smoke, Color = dustSeq, Size = ns(1.5, 4), Transparency = ns(0.4, 1), Lifetime = NumberRange.new(0.5, 0.8),
					Rate = if low then 10 else 22, Speed = NumberRange.new(0, 1), LightEmission = 0.1, LightInfluence = 0.6,
				})
				every(token, 2.2, function(a, _, t)
					local p = g + V3(0, 2, 0) + v * t + V3(0, -55 * t * t, 0)
					if p.Y < gy - 2 then
						rpe.Rate = 0
						return
					end
					rock.CFrame = CF(p) * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
				end)
			end
			-- 7) tronco e chapeu do cogumelo (sobem puxando a poeira; o chapeu rola sobre si mesmo)
			local stem = own(token, part({ Transparency = 1, Size = V3(R * 0.35, 1, R * 0.35), CFrame = CF(g + V3(0, 1, 0)) }))
			local stemPe = emitter(stem, {
				Texture = TEX.Smoke, Color = dustSeq, Size = ns(7, 13, 16), Transparency = ns(0.3, 0.5, 1),
				Lifetime = NumberRange.new(2.0, 2.8), Speed = NumberRange.new(H * 0.55, H * 0.75), Drag = 0.6,
				SpreadAngle = Vector2.new(5, 5), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30),
				LightEmission = 0.12, LightInfluence = 0.7, Rate = if low then 10 else 26, EmissionDirection = Enum.NormalId.Top,
				Shape = Enum.ParticleEmitterShape.Disc,
			})
			task.delay(2.6, function()
				stemPe.Rate = 0
			end)
			local nCap = if low then 6 else 12
			local caps = {}
			local capSeq = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 232, 190)),
				ColorSequenceKeypoint.new(0.3, Color3.fromRGB(226, 168, 118)),
				ColorSequenceKeypoint.new(0.7, Color3.fromRGB(150, 118, 104)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(110, 96, 94)),
			})
			for i = 1, nCap do
				local h = own(token, part({ Transparency = 1, Size = V3(3, 3, 3), CFrame = CF(g) }))
				local pe = emitter(h, {
					Texture = TEX.Smoke, Color = capSeq, Size = ns(9, 18, 24), Transparency = ns(0.2, 0.45, 1),
					Lifetime = NumberRange.new(1.6, 2.4), Speed = NumberRange.new(1, 3), Rotation = NumberRange.new(0, 360),
					RotSpeed = NumberRange.new(-25, 25), LightEmission = 0.12, LightInfluence = 0.7, Rate = 0,
					Shape = Enum.ParticleEmitterShape.Sphere,
				})
				caps[i] = { h = h, pe = pe, th = i / nCap * math.pi * 2, ph = rand() * 6 }
			end
			every(token, 3.6, function(a, _, t)
				local cpos = fbC
				local rc = R * (0.25 + 0.65 * (1 - math.exp(-t * 1.1)))
				local rr = R * 0.22 * (0.6 + 0.4 * a)
				local on = t > 0.25 and a < 0.8
				for _, C in ipairs(caps) do
					-- toro: anel horizontal + rolamento poloidal (de dentro para fora por cima)
					local phi = C.ph + t * 2.4
					local radial = V3(cos(C.th + t * 0.25), 0, sin(C.th + t * 0.25))
					C.h.CFrame = CF(cpos + radial * (rc + rr * cos(phi)) + V3(0, rr * sin(phi) + R * 0.1, 0))
					C.pe.Rate = if on then (if low then 4 else 8) else 0
				end
			end)
			-- 8) anel de Wilson (condensacao) no meio do tronco
			task.delay(0.55, function()
				local wh = own(token, part({ Transparency = 1, Size = V3(1, 1, 1), CFrame = CF(g) }))
				local wpe = emitter(wh, {
					Texture = TEX.Smoke, Color = cs(Color3.fromRGB(255, 255, 255), Color3.fromRGB(235, 235, 245)), Size = ns(6, 12),
					Transparency = ns(0.45, 0.6, 1), Lifetime = NumberRange.new(1.4, 1.9), Speed = NumberRange.new(6, 9),
					LightEmission = 0.25, LightInfluence = 0.6, EmissionDirection = Enum.NormalId.Right, SpreadAngle = Vector2.new(2, 180),
					Shape = Enum.ParticleEmitterShape.Disc, Rotation = NumberRange.new(0, 360),
				})
				local ringY = g.Y + H * 0.55
				local n = if low then 10 else 22
				for i = 1, n do
					local ang = i / n * math.pi * 2
					wh.CFrame = CFrame.lookAt(V3(g.X + cos(ang) * R * 0.9, ringY, g.Z + sin(ang) * R * 0.9),
						V3(g.X + cos(ang) * R * 2, ringY, g.Z + sin(ang) * R * 2))
					wpe:Emit(1)
				end
			end)
			-- 9) brasas douradas caindo do chapeu e penas
			local eh = own(token, part({ Transparency = 1, Size = V3(R * 1.4, 1, R * 1.4), CFrame = CF(g + V3(0, H, 0)) }))
			local embers = emitter(eh, {
				Texture = TEX.Glow, Color = ColorSequence.new(HOLY_W, HOLY_G), Size = ns(0.5, 0.1), LightEmission = 1, Brightness = 3,
				Lifetime = NumberRange.new(2, 3), Speed = NumberRange.new(0, 2), Acceleration = V3(0, -7, 0), Shape = Enum.ParticleEmitterShape.Box,
			})
			task.delay(0.6, function()
				embers:Emit(if low then 25 else 70)
			end)
			featherBurst(g + V3(0, 4, 0), if low then 6 else 14, 26, 1.8)
			-- 10) selo sagrado no chao queimando sob a explosao
			local s1, l1 = halo(CF(g + V3(0, 0.15, 0)), 1, HOLY_G, 0.9)
			VFXKit.animate(s1, 3.2, function(k)
				local e = 1 - (1 - math.min(1, k / 0.12)) ^ 3
				s1.Size = V3(R * 2.4 * e, 0.05, R * 2.4 * e)
				s1.CFrame = CF(g + V3(0, 0.15, 0)) * CFrame.Angles(0, k * 1.2, 0)
				for _, img in ipairs(l1) do
					img.ImageTransparency = 0.2 + 0.8 * clamp((k - 0.45) / 0.55, 0, 1)
				end
			end)
			shake(g, 2.2)
			sfx(BOOM, g, 1, 0.45)
			sfx(BOOM, g, 0.9, 0.75)
			sfx(HIT, g, 0.9, 0.7)
			-- 11) a frente de choque chega ao espectador com atraso: vento, tremor forte e o estrondo
			local cam = Workspace.CurrentCamera
			if cam then
				local dc = (cam.CFrame.Position - g).Magnitude
				if dc < shockR * 2.2 then
					local delay = clamp(dc / (shockR / shockT), 0.05, 1.2)
					task.delay(delay, function()
						cameraWind(token, g, 1.1, clamp(1.4 - dc / (shockR * 2.2), 0.35, 1))
						shake(cam.CFrame.Position, 2.4)
						VFXKit.speedLines(HOLY_W, 0.5, 0.8)
						sfx(BOOM, cam.CFrame.Position, 0.8, 0.4)
						if me then
							fovKick(8, 0.05, 0.15, 0.6)
						end
					end)
				end
			end
		end)
	end

	-- a lanca cravada se solta do chao e volta voando para a mao, encolhendo do tamanho gigante ao normal
	FX["CelestialSpear:return"] = function(d, token)
		local dur = tonumber(d.dur) or 0.55
		local char = d.char
		local c = castOf(token)
		local S = c.data.spear
		local st = c.data.stuck
		if not S or not S.part.Parent or not st then
			return
		end
		c.data.returning = true
		local from = st.tip
		local dir0 = st.dir
		-- arranca do chao: poeira e estalo
		VFXKit.impact(from + V3(0, 1, 0), HOLY_G, 1.1)
		featherBurst(from + V3(0, 2, 0), 5, 10, 1)
		sfx(WHOOSH, from, 0.8, 1.2)
		local trHost = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2) }))
		local a0 = Instance.new("Attachment")
		a0.Position = V3(0, 0.8, 0)
		a0.Parent = trHost
		local a1 = Instance.new("Attachment")
		a1.Position = V3(0, -0.8, 0)
		a1.Parent = trHost
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Texture = TEX.Trail
		tr.LightEmission = 1
		tr.Brightness = 2
		tr.Lifetime = 0.22
		tr.FaceCamera = true
		tr.Color = ColorSequence.new(HOLY_W, HOLY_G)
		tr.Transparency = ns(0.3, 1)
		tr.Parent = trHost
		every(token, dur, function(a, _, t)
			local r = rootOf(char)
			local hand = if r then r.Position + V3(0, 2.5, 0) else from
			local e = a * a * (3 - 2 * a)
			local p = from:Lerp(hand, e) + V3(0, sin(a * math.pi) * 12, 0)
			-- vira a ponta para cima enquanto volta (chega na pose de empunhar)
			local dd = dir0:Lerp(V3(0, 1, 0), e)
			dd = if dd.Magnitude > 0.05 then dd.Unit else V3(0, 1, 0)
			local k = 1 - 0.75 * e -- 4x -> 1x
			placeSpear(S, p, dd, t * 6, k)
			trHost.CFrame = CF(p)
		end, function()
			S.part:Destroy()
			c.data.spear = nil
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

	-- lamina de luz de 30 m (sem cilindro/cone): camadas de Beams com textura de brilho macio esticada (bordas e pontas
	-- se dissolvem), fluxo de energia correndo para a ponta, chamas de aurora (flipbook autoral) subindo pela lamina,
	-- fitas de aurora espiralando em volta (como a aura) e uma estrela na ponta. Nucleo branco, corpo em gradiente de
	-- aurora da base (verde-agua) a ponta (rosa).
	local function softBeam(host, width0, width1, color, transp, bright, tex, mode)
		local a0, a1 = att(host), att(host)
		local bm = Instance.new("Beam")
		bm.Attachment0, bm.Attachment1 = a0, a1
		bm.Texture = tex or TEX.Glow
		bm.TextureMode = mode or Enum.TextureMode.Stretch
		bm.TextureLength = 1
		bm.LightEmission = 1
		bm.LightInfluence = 0
		bm.Brightness = bright or 2
		bm.FaceCamera = true
		bm.Segments = 1
		bm.Width0, bm.Width1 = width0, width1
		bm.Color = color
		bm.Transparency = transp
		bm.Parent = host
		return { b = bm, a0 = a0, a1 = a1, w0 = width0, w1 = width1 }
	end

	FX["DivineRelease:pillar"] = function(d, token)
		local char = d.char
		local h = tonumber(d.h) or 107
		local low = lowQ()
		local c = castOf(token)
		local host = anchorHost(token)
		local _, tip0 = bladeEnds(char)
		local bodySeq = ColorSequence.new({
			ColorSequenceKeypoint.new(0, HOLY_W),
			ColorSequenceKeypoint.new(0.12, AUR_T),
			ColorSequenceKeypoint.new(0.45, AUR_C),
			ColorSequenceKeypoint.new(0.75, AUR_V),
			ColorSequenceKeypoint.new(1, AUR_P),
		})
		local layers = {
			-- halo externo largo e fraco (da volume)
			softBeam(host, 22, 30, ColorSequence.new(AUR_T, AUR_V), ns(0.72), 1.6),
			-- corpo colorido
			softBeam(host, 9, 11, bodySeq, ns(0.05), 4),
			-- nucleo branco quente
			softBeam(host, 1.7, 1.3, ColorSequence.new(HOLY_W, Color3.fromRGB(235, 250, 255)), ns(0.05), 5),
		}
		-- fluxo: riscos de energia correndo da base para a ponta (textura repetida e rolando)
		local flow = softBeam(host, 5, 6, ColorSequence.new(HOLY_W, AUR_C), ns(0.45), 3, TEX.Trail, Enum.TextureMode.Wrap)
		flow.b.TextureLength = 14
		flow.b.TextureSpeed = 2.4
		layers[#layers + 1] = flow
		-- chamas de aurora subindo ao longo da lamina
		local fh = own(token, part({ Transparency = 1, Size = V3(1.6, 4, 1.6) }))
		local flames = emitter(fh, {
			Texture = TEX.AuraWisp or TEX.Glow, Color = AUR_SEQ, Size = ns(3.2, 2.2, 0.4), Transparency = ns(0.2, 0.4, 1),
			Lifetime = NumberRange.new(0.5, 0.8), Speed = NumberRange.new(22, 34), Rate = 0, LightEmission = 1,
			Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, EmissionDirection = Enum.NormalId.Top,
			Rotation = NumberRange.new(-20, 20), SpreadAngle = Vector2.new(6, 6),
		})
		if TEX.AuraWisp then
			flames.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
			flames.FlipbookMode = Enum.ParticleFlipbookMode.Loop
			flames.FlipbookFramerate = NumberRange.new(20, 28)
			flames.FlipbookStartRandom = true
		end
		local motes = emitter(fh, {
			Texture = TEX.Glow, Color = AUR_SEQ, Size = ns(0.45, 0.05), LightEmission = 1, Brightness = 4, Rate = 0,
			Lifetime = NumberRange.new(0.6, 1), Speed = NumberRange.new(4, 9), SpreadAngle = Vector2.new(180, 180),
			Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		})
		-- fitas de aurora espiralando pela lamina (a mesma linguagem da aura de carga)
		local rib = {}
		for i = 1, (if low then 2 else 4) do
			local p, tr = ribbon(token, nil, 1.6, ColorSequence.new(aurAt(i / 4), aurAt(i / 4 + 0.35)), 0.35)
			rib[i] = { p = p, tr = tr, ph = i / 4 }
		end
		-- estrela na ponta e brilho nas maos
		local tipP, tipBB, tipImg = VFXKit.billboard("AuroraTip", tip0, 8, TEX.Flare or TEX.Glow, HOLY_W, 5)
		own(token, tipP)
		local baseP, baseBB, baseImg = VFXKit.billboard("AuroraHands", tip0, 6, TEX.Glow, AUR_C, 3)
		own(token, baseP)
		local Lp = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(tip0) }))
		local L = light(Lp, AUR_C, 26, 2.5)
		c.data.pillar = { h = h }
		local P = c.data.pillar
		P.dir = V3(0, 1, 0)
		P.len = 0
		every(token, 3.2, function(a, dt, t)
			local _, tip = bladeEnds(char)
			local grow = 1 - (1 - clamp(t / 0.45, 0, 1)) ^ 3
			if not P.swing then
				P.len = h * grow
				P.base = tip
			end
			local base, dir, len = P.base, P.dir, P.len
			local fade = P.fade or 0
			local vis = 1 - fade
			local top = base + dir * math.max(len, 0.5)
			local pulse = 1 + 0.06 * sin(t * 24) + 0.04 * sin(t * 61)
			for _, Ly in ipairs(layers) do
				Ly.a0.Position = base - dir * 1.5
				Ly.a1.Position = top
				Ly.b.Width0 = Ly.w0 * pulse * vis + 0.05
				Ly.b.Width1 = Ly.w1 * pulse * vis + 0.05
				Ly.b.Enabled = vis > 0.02
			end
			-- emissores ao longo da lamina (eixo Y da peca = direcao da lamina)
			local mid = base + dir * len * 0.5
			local side = dir:Cross(V3(1, 0, 0))
			side = if side.Magnitude > 0.05 then side.Unit else V3(0, 0, 1)
			fh.Size = V3(1.6, math.max(1, len * 0.95), 1.6)
			fh.CFrame = CFrame.fromMatrix(mid, dir:Cross(side).Unit, dir, side)
			flames.Rate = (if low then 30 else 80) * vis * grow
			motes.Rate = (if low then 15 else 40) * vis * grow
			for _, R in ipairs(rib) do
				local k = (R.ph + t * 0.9) % 1
				local ang = R.ph * math.pi * 2 + t * 9
				local s2 = dir:Cross(side)
				local p = base + dir * (len * k) + (side * cos(ang) + s2 * sin(ang)) * (4.5 - 2 * k)
				R.p.CFrame = CF(p)
				R.tr.Enabled = vis > 0.3 and len > 4
			end
			tipP.CFrame = CF(top)
			local ts = (8 + 6 * grow) * pulse * vis
			tipBB.Size = UDim2.fromScale(ts, ts)
			tipImg.ImageColor3 = aurAt(t * 0.5):Lerp(HOLY_W, 0.6)
			tipImg.Rotation = t * 70
			tipImg.ImageTransparency = 1 - vis
			baseP.CFrame = CF(base)
			baseBB.Size = UDim2.fromScale(7 * vis + 0.1, 7 * vis + 0.1)
			baseImg.ImageColor3 = aurAt(t * 0.4 + 0.2)
			Lp.CFrame = CF(base + dir * math.min(len, 18))
			L.Color = aurAt(t * 0.4)
			L.Brightness = 2.5 * vis
		end)
		local rp = rootOf(char)
		if rp then
			local g = V3(rp.Position.X, gY(rp.Position, char) + 0.3, rp.Position.Z)
			VFXKit.shockRing(g, 22, AUR_T, 0.7)
			VFXKit.shockRing(g + V3(0, 0.2, 0), 30, AUR_V, 0.9)
			radialDust(token, g, if low then 6 else 10, NumberRange.new(30, 45), ColorSequence.new(Color3.fromRGB(220, 235, 255), AUR_V),
				ns(2, 6), NumberRange.new(0.8, 1.2), 2, 0.5)
		end
		if near(tip0, 200) then
			VFXKit.screenFlash(HOLY_W, if isMe(d) then 0.35 else 0.2, 0.3)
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

	-- explosao da aurora com volume e profundidade (sem pontas): clarao -> nucleo de luz em camadas suaves (branco,
	-- ciano, violeta) -> domo vivo -> nuvem-nebulosa colorida que se expande e desacelera, com um miolo de "noite"
	-- escuro para dar profundidade -> a propria aura explode: fitas de aurora abrindo em flor para todos os lados ->
	-- onda de poeira de luz rente ao chao -> cratera -> cortinas de aurora subindo -> purpurina de luz caindo.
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
		task.delay(6, function()
			cleanup(token)
		end)
		local gy = groundInfo(pos)
		local air = pos.Y - gy > 8
		local g = if air then pos else V3(pos.X, gy, pos.Z)
		local P = c.data.pillar
		if P then
			local t0 = os.clock()
			task.spawn(function()
				while os.clock() - t0 < 0.5 do
					P.fade = clamp((os.clock() - t0) / 0.5, 0, 1)
					task.wait()
				end
				P.fade = 1
			end)
		end
		-- 1) clarao: o mundo de "noite" estoura em luz e volta
		local cc = c.data.cc
		if cc and cc.Parent then
			every(token, 1.2, function(a, _, t)
				if c.data.fadeT then
					return
				end
				local f = math.exp(-t * 3)
				cc.Brightness = -0.14 + 0.5 * f
				cc.Saturation = -0.25 + 0.55 * f
			end)
		end
		if near(g, 260) then
			VFXKit.screenFlash(HOLY_W, if me then 0.7 else 0.35, 0.45)
		end
		if me then
			VFXKit.hitStop(0.14)
			fovKick(16, 0.1, 0.2, 0.9)
		end
		local cy = g + V3(0, R * 0.3, 0)
		-- 2) nucleo de luz em camadas suaves (billboards de brilho com tempos diferentes = volume)
		local glowL = {
			{ c = HOLY_W, s = R * 1.3, t = 0.7, b = 6 },
			{ c = AUR_C, s = R * 2.2, t = 1.1, b = 3.5 },
			{ c = AUR_V, s = R * 3.2, t = 1.6, b = 2.2 },
			{ c = AUR_P, s = R * 3.8, t = 2.0, b = 1.4 },
		}
		for i, Gl in ipairs(glowL) do
			if low and i == 4 then
				break
			end
			local gp, gbb, gimg = VFXKit.billboard("AuroraCoreGlow", cy, 4, TEX.Glow, Gl.c, Gl.b)
			VFXKit.animate(gp, Gl.t, function(k)
				local e = 1 - (1 - math.min(1, k / 0.25)) ^ 3
				local s = Gl.s * e * (1 + 0.15 * k)
				gbb.Size = UDim2.fromScale(s, s)
				gimg.ImageTransparency = clamp((k - 0.2) / 0.8, 0, 1) ^ 1.2 * 0.95 + 0.05
			end)
		end
		local core = VFXKit.part("AuroraCore", V3(1, 1, 1), CF(cy))
		core.Shape = Enum.PartType.Ball
		core.Material = Enum.Material.Neon
		core.Color = HOLY_W
		core.Parent = VFXKit.folder()
		VFXKit.animate(core, 0.9, function(k)
			local s = R * 0.8 * (1 - (1 - math.min(1, k / 0.15)) ^ 3) * (1 - k) ^ 0.8 + 0.5
			core.Size = V3(s, s, s)
			core.Color = HOLY_W:Lerp(AUR_C, k)
			core.Transparency = 0.05 + 0.9 * k
		end)
		-- 3) domo vivo (ForceField) passando pelas cores da aurora
		local dome = VFXKit.part("AuroraDome", V3(1, 1, 1), CF(g))
		dome.Shape = Enum.PartType.Ball
		dome.Material = Enum.Material.ForceField
		dome.Color = AUR_C
		dome.Parent = VFXKit.folder()
		VFXKit.animate(dome, 1.3, function(k)
			local e = 1 - (1 - k) ^ 4
			local dd = R * 2.3 * e + 2
			dome.Size = V3(dd, dd * 0.85, dd)
			dome.Color = aurAt(0.1 + k * 0.8)
			dome.Transparency = k ^ 1.4
		end)
		-- 4) nuvem-nebulosa: fumaca luminosa colorida expandindo e desacelerando + miolo escuro de noite
		local nh = own(token, part({ Transparency = 1, Size = V3(R * 0.3, R * 0.3, R * 0.3), CFrame = CF(cy) }))
		local neb = emitter(nh, {
			Texture = TEX.Smoke, Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, HOLY_W), ColorSequenceKeypoint.new(0.12, AUR_T), ColorSequenceKeypoint.new(0.4, AUR_C),
				ColorSequenceKeypoint.new(0.75, AUR_V), ColorSequenceKeypoint.new(1, Color3.fromRGB(90, 50, 140)),
			}),
			Size = ns(10, 26, 34), Transparency = ns(0.15, 0.45, 1), Lifetime = NumberRange.new(2.4, 3.4),
			Speed = NumberRange.new(R * 0.9, R * 1.5), Drag = 2.4, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-35, 35),
			LightEmission = 0.6, LightInfluence = 0, Shape = Enum.ParticleEmitterShape.Sphere, SpreadAngle = Vector2.new(180, 180),
		})
		neb:Emit(if low then 12 else 30)
		local nebP = emitter(nh, {
			Texture = TEX.Smoke, Color = ColorSequence.new(AUR_P, AUR_V), Size = ns(8, 20, 26), Transparency = ns(0.35, 0.6, 1),
			Lifetime = NumberRange.new(2.0, 2.8), Speed = NumberRange.new(R * 1.2, R * 1.8), Drag = 2.6, Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-30, 30), LightEmission = 0.7, LightInfluence = 0, Shape = Enum.ParticleEmitterShape.Sphere,
			SpreadAngle = Vector2.new(180, 180),
		})
		nebP:Emit(if low then 5 else 14)
		local night = emitter(nh, {
			Texture = TEX.Smoke, Color = ColorSequence.new(NIGHT, Color3.fromRGB(60, 30, 100)), Size = ns(8, 18, 22), Transparency = ns(0.25, 0.5, 1),
			Lifetime = NumberRange.new(1.8, 2.4), Speed = NumberRange.new(R * 0.4, R * 0.8), Drag = 2.2, Rotation = NumberRange.new(0, 360),
			LightEmission = 0, LightInfluence = 0.2, Shape = Enum.ParticleEmitterShape.Sphere, SpreadAngle = Vector2.new(180, 180),
		})
		task.delay(0.08, function()
			night:Emit(if low then 5 else 12)
		end)
		-- chamas de aurora (flipbook) brotando do nucleo
		local wisp = emitter(nh, {
			Texture = TEX.AuraWisp or TEX.Glow, Color = AUR_SEQ, Size = ns(6, 9, 2), Transparency = ns(0.1, 0.3, 1),
			Lifetime = NumberRange.new(0.7, 1.1), Speed = NumberRange.new(R * 0.8, R * 1.3), Drag = 2, LightEmission = 1,
			Shape = Enum.ParticleEmitterShape.Sphere, SpreadAngle = Vector2.new(180, 180), Rotation = NumberRange.new(0, 360),
		})
		if TEX.AuraWisp then
			wisp.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
			wisp.FlipbookMode = Enum.ParticleFlipbookMode.Loop
			wisp.FlipbookFramerate = NumberRange.new(20, 28)
			wisp.FlipbookStartRandom = true
		end
		wisp:Emit(if low then 16 else 40)
		-- 5) a aura explode: fitas de aurora abrindo em flor (arcos para fora e para cima, cada uma num tom)
		local nRib = if low then 7 else 16
		for i = 1, nRib do
			local hue = i / nRib
			local p, tr = ribbon(token, nil, 2.4 + rand() * 1.4, ColorSequence.new(aurAt(hue), aurAt(hue + 0.25)), 0.55)
			tr.Brightness = 1.1
			local ang = hue * math.pi * 2 + rand() * 0.2
			local out = V3(cos(ang), 0, sin(ang))
			local up = 0.3 + rand() * 0.9
			local dist = R * (0.9 + rand() * 0.7)
			local c1 = cy + out * dist * 0.35 + V3(0, dist * (0.4 + up * 0.5), 0)
			local e1 = cy + out * dist + V3(0, dist * up * 0.35 - R * 0.15, 0)
			local tw2 = (rand() - 0.5) * 2
			every(token, 0.85, function(a)
				local e = 1 - (1 - a) ^ 2.4
				local q1 = cy:Lerp(c1, e)
				local q2 = c1:Lerp(e1, e)
				local sw = out:Cross(V3(0, 1, 0)) * sin(a * math.pi) * tw2 * 6
				p.CFrame = CF(q1:Lerp(q2, e) + sw)
				if a > 0.7 then
					tr.Enabled = false
				end
			end)
		end
		-- 5b) redemoinho de arco-iris da aura em volta da explosao: as fitas da carga renascem girando ao redor da nuvem,
		-- sobem em espiral fechando o funil e, no fim, se abrem para fora (mesma linguagem da aura de carga)
		local nV = if low then 4 else 10
		local vort = {}
		for i = 1, nV do
			local hue = i / nV
			local col = if i % 5 == 0 then ColorSequence.new(HOLY_W, HOLY_G) else ColorSequence.new(aurAt(hue), aurAt(hue + 0.3))
			local p, tr = ribbon(token, nil, 2 + rand() * 1.6, col, 0.5)
			tr.Brightness = 1.1
			vort[i] = { p = p, tr = tr, ph = hue, sp = 3.2 + rand() * 1.4, h0 = rand() * 0.4 }
		end
		every(token, 2.2, function(a, _, t)
			local burst = clamp((a - 0.72) / 0.28, 0, 1)
			for _, V in ipairs(vort) do
				local k = (V.h0 + t * 0.45) % 1
				local ang = V.ph * math.pi * 2 + t * V.sp
				local rr = R * (0.95 - 0.55 * k) * (1 + burst * 1.6)
				local p = g + V3(cos(ang) * rr, 1 + k * R * 1.3 + burst * 10, sin(ang) * rr)
				V.p.CFrame = CF(p)
				V.tr.Enabled = a < 0.97
			end
		end)
		-- 6) onda de poeira de luz rente ao chao + aneis
		if not air then
			radialDust(token, g, if low then 8 else 14, NumberRange.new(R * 1.6, R * 2.4),
				ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(235, 245, 255)), ColorSequenceKeypoint.new(0.4, AUR_C),
					ColorSequenceKeypoint.new(1, AUR_V) }), ns(5, 14, 20), NumberRange.new(1.6, 2.4), if low then 2 else 3, 0.45)
		end
		VFXKit.shockRing(g + V3(0, 0.4, 0), R * 1.4, HOLY_W, 0.5)
		task.delay(0.07, function()
			VFXKit.shockRing(g + V3(0, 0.6, 0), R * 2.0, AUR_T, 0.75)
		end)
		task.delay(0.14, function()
			VFXKit.shockRing(g + V3(0, 0.8, 0), R * 2.5, AUR_V, 0.95)
		end)
		-- 7) cratera (placas do chao e rochas suspensas) - so no chao
		if not air then
			holyCrater(token, g, R * 0.45, low)
		end
		-- 8) raios de aurora caindo em volta (poucos, finos)
		for _ = 1, (if low then 2 else 5) do
			task.delay(0.1 + rand() * 0.7, function()
				local ang = rand() * math.pi * 2
				local p = g + V3(cos(ang), 0, sin(ang)) * R * (0.5 + rand() * 0.6)
				p = V3(p.X, groundInfo(p), p.Z)
				bolt(p + V3(rand() * 10 - 5, 50 + rand() * 20, rand() * 10 - 5), p, if rand() < 0.5 then HOLY_W else aurAt(rand()), 0.3, 0.08)
				VFXKit.shockRing(p + V3(0, 0.3, 0), 6, AUR_C, 0.3)
			end)
		end
		-- 9) cortinas de aurora subindo do chao em volta da cratera (assinatura da habilidade)
		local host = anchorHost(token)
		local cur = {}
		for i = 1, (if air then 0 elseif low then 4 else 9) do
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
		every(token, 3.0, function(a, _, t)
			local rise = 1 - (1 - math.min(1, math.max(0, t - 0.25) / 0.6)) ^ 2
			local out = clamp((a - 0.55) / 0.45, 0, 1)
			for _, C in ipairs(cur) do
				C.a1.Position = C.p0 + V3(sin(t * 1.5 + C.ph) * 3, C.h * rise + 0.1, cos(t * 1.3 + C.ph) * 3)
				C.b.Width0 = 5 * (1 - out) * rise
				C.b.Width1 = 9 * (1 - out) * rise
				C.b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.85), NumberSequenceKeypoint.new(0.2, 0.3 + 0.7 * out),
					NumberSequenceKeypoint.new(0.8, 0.45 + 0.55 * out), NumberSequenceKeypoint.new(1, 1) })
			end
		end)
		-- 10) purpurina de luz caindo devagar sobre a area
		local sp = own(token, part({ Transparency = 1, Size = V3(R * 1.8, 1, R * 1.8), CFrame = CF(g + V3(0, 28, 0)) }))
		local glitter = emitter(sp, {
			Texture = TEX.Glow, Color = AUR_SEQ, Size = ns(0.5, 0.15), LightEmission = 1, Brightness = 4,
			Lifetime = NumberRange.new(2.4, 3.4), Speed = NumberRange.new(0, 2), Acceleration = V3(0, -5, 0), Shape = Enum.ParticleEmitterShape.Box,
		})
		task.delay(0.4, function()
			glitter:Emit(if low then 30 else 90)
		end)
		local sk = own(token, part({ Transparency = 1, Size = V3(2, 2, 2), CFrame = CF(cy) }))
		local sparks = emitter(sk, {
			Texture = TEX.Spark or TEX.Glow, Color = AUR_SEQ, Size = ns(1.1, 0.1), LightEmission = 1, Brightness = 5,
			Lifetime = NumberRange.new(0.7, 1.4), Speed = NumberRange.new(40, 80), Drag = 2.2, Acceleration = V3(0, -10, 0),
			SpreadAngle = Vector2.new(180, 180),
		})
		sparks:Emit(if low then 25 else 70)
		local fl = VFXKit.part("AuroraLight", V3(0.2, 0.2, 0.2), CF(cy))
		fl.Parent = VFXKit.folder()
		local Lg = light(fl, AUR_C, 60, 9)
		VFXKit.animate(fl, 2.4, function(k)
			Lg.Color = aurAt(0.1 + k * 1.2)
			Lg.Brightness = 9 * (1 - k) ^ 2
		end)
		shake(g, 2.8)
		sfx(BOOM, g, 1, 0.5)
		sfx(BOOM, g, 0.9, 0.85)
		sfx(HIT, g, 0.9, 0.7)
		-- a onda chega ao espectador: vento colorido e tremor
		local cam = Workspace.CurrentCamera
		if cam then
			local dc = (cam.CFrame.Position - g).Magnitude
			if dc < R * 4 then
				task.delay(clamp(dc / (R * 3.5), 0.05, 0.9), function()
					cameraWind(token, g, 0.8, clamp(1.3 - dc / (R * 4), 0.3, 0.9))
					shake(cam.CFrame.Position, 1.6)
				end)
			end
		end
	end

	FX["DivineRelease:fade"] = function(d, token)
		local c = castOf(token)
		c.data.fadeT = os.clock() - c.t0
		local cc = c.data.cc
		if cc and cc.Parent then
			TweenService:Create(cc, TweenInfo.new(0.9, Enum.EasingStyle.Sine), { Brightness = 0, Saturation = 0, Contrast = 0, TintColor = Color3.new(1, 1, 1) }):Play()
		end
	end

	-- ========== 14) FORMA SUPREMA — Espada Celestial ==========
	-- Referencias estudadas: espadas sagradas invocadas do ceu (selo/portal acima do alvo, lamina que desce de ponta e
	-- fica cravada). Identidade propria: o Tung Tung abre um SELO-PORTAL dourado no ceu; a espada nasce de dentro dele,
	-- de ponta, primeiro como silhueta de luz e se SOLIDIFICA em marmore perolado com filete de ouro, gumes de luz,
	-- runas acendendo em sequencia, guarda com asas de penas (as mesmas asas do personagem) e halo no pomo. Cai, crava,
	-- explode (rachaduras de luz, cratera, onda de poeira) e depois se estilhaca em luz (segunda explosao).
	local PEARL = Color3.fromRGB(246, 244, 238)
	local GOLDM = Color3.fromRGB(226, 184, 104)
	local function buildCelestialSword(token, L)
		local Lb = L * 0.74 -- lamina inteira (com a ponta)
		local Lt = Lb * 0.17 -- ponta
		local Lbody = Lb - Lt
		local W = L * 0.11
		local T = W * 0.24
		local S = { parts = {}, L = L, Lb = Lb, W = W }
		-- modelo proprio: o contorno (Highlight) mantem a espada "celestial" mesmo sob a luz vermelha do vulcao
		local model = Instance.new("Model")
		model.Name = "CelestialSword"
		model.Parent = VFXKit.folder()
		own(token, model)
		local hl = Instance.new("Highlight")
		hl.FillColor = Color3.fromRGB(255, 250, 236)
		hl.FillTransparency = 1
		hl.OutlineColor = HOLY_G
		hl.OutlineTransparency = 1
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Parent = model
		S.hl = hl
		local function add(p, rel, phase, solid)
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Parent = model
			local entry = { p = p, rel = rel, phase = phase * 0.85, mat = solid.mat, col = solid.col, tr = solid.tr or 0, solid = false }
			S.parts[#S.parts + 1] = entry
			return entry
		end
		local function wedge(size)
			local w = Instance.new("WedgePart")
			w.Size = size
			return w
		end
		local function block(size, shape)
			local b = Instance.new("Part")
			b.Size = size
			if shape then
				b.Shape = shape
			end
			return b
		end
		local function ph(y)
			-- fase de formacao: a ponta (y = -Lb) solidifica primeiro, o pomo por ultimo
			return clamp((-y) / (L * 0.95), 0, 1)
		end
		-- corpo da lamina: 4 cunhas formam a secao em losango (aresta central + dois gumes)
		for _, s in ipairs({ 1, -1 }) do
			for _, f in ipairs({ 1, -1 }) do
				local Y = V3(0, 0, f)
				local Z = V3(-s, 0, 0)
				local rel = CFrame.fromMatrix(V3(s * W / 4, -Lbody / 2, f * T / 4), Y:Cross(Z), Y, Z)
				add(wedge(V3(Lbody, T / 2, W / 2)), rel, 1 - ph(-Lbody / 2), { mat = Enum.Material.Marble, col = PEARL })
			end
			-- ponta (triangulo de cada lado)
			local Yt = V3(0, -1, 0)
			local Zt = V3(-s, 0, 0)
			local relT = CFrame.fromMatrix(V3(s * W / 4, -Lbody - Lt / 2, 0), Yt:Cross(Zt), Yt, Zt)
			add(wedge(V3(T * 0.75, Lt, W / 2)), relT, 1 - ph(-Lb), { mat = Enum.Material.Marble, col = PEARL })
			-- gumes de luz
			add(block(V3(0.22, Lbody, 0.22)), CF(s * W / 2, -Lbody / 2, 0), 1 - ph(-Lbody / 2), { mat = Enum.Material.Neon, col = Color3.fromRGB(235, 248, 255) })
			local e0 = V3(s * W / 2, -Lbody, 0)
			local e1 = V3(0, -Lb, 0)
			local el = (e1 - e0).Magnitude
			add(block(V3(0.22, el, 0.22)), CFrame.lookAt((e0 + e1) / 2, e1) * CFrame.Angles(math.pi / 2, 0, 0), 1 - ph(-Lb),
				{ mat = Enum.Material.Neon, col = Color3.fromRGB(235, 248, 255) })
		end
		-- filete de ouro (fuller) e runas acendendo
		for _, f in ipairs({ 1, -1 }) do
			add(block(V3(W * 0.07, Lbody * 0.86, 0.1)), CF(0, -Lbody * 0.47, f * (T / 2 + 0.03)), 1 - ph(-Lbody * 0.47), { mat = Enum.Material.Neon, col = HOLY_G })
			for r = 1, 6 do
				local y = -Lbody * (0.12 + r * 0.12)
				local e = add(block(V3(W * 0.16, W * 0.16, 0.12)), CF(0, y, f * (T / 2 + 0.08)) * CFrame.Angles(0, 0, math.pi / 4), 1 - ph(y),
					{ mat = Enum.Material.Neon, col = Color3.fromRGB(255, 236, 170) })
				e.rune = r
			end
		end
		-- guarda: barra de ouro com aro de luz + asas de penas abrindo para cima
		add(block(V3(W * 1.5, W * 0.42, T * 1.7)), CF(0, W * 0.21, 0), 1 - ph(0), { mat = Enum.Material.Metal, col = GOLDM })
		add(block(V3(W * 1.56, W * 0.08, T * 1.8)), CF(0, W * 0.44, 0), 1 - ph(0), { mat = Enum.Material.Neon, col = HOLY_W })
		local gem = add(block(V3(W * 0.36, W * 0.36, W * 0.36), Enum.PartType.Ball), CF(0, W * 0.21, 0), 1 - ph(0),
			{ mat = Enum.Material.Neon, col = Color3.fromRGB(170, 220, 255) })
		S.gem = gem
		S.wings = {}
		for _, s in ipairs({ 1, -1 }) do
			for i = 1, 4 do
				local F = feather(W * (1.1 + i * 0.28), if i % 2 == 0 then HOLY_G else HOLY_W)
				own(token, F.holder)
				S.wings[#S.wings + 1] = { F = F, s = s, i = i }
			end
		end
		-- empunhadura e pomo
		local gl = L * 0.13
		add(block(V3(gl, W * 0.32, W * 0.32), Enum.PartType.Cylinder), CF(0, W * 0.42 + gl / 2, 0) * CFrame.Angles(0, 0, math.pi / 2), 1 - ph(0),
			{ mat = Enum.Material.Fabric, col = Color3.fromRGB(240, 234, 220) })
		for k = 1, 3 do
			add(block(V3(W * 0.36, W * 0.05, W * 0.36), Enum.PartType.Cylinder), CF(0, W * 0.42 + gl * (k / 4), 0), 1 - ph(0),
				{ mat = Enum.Material.Metal, col = GOLDM })
		end
		local py = W * 0.42 + gl + W * 0.22
		add(block(V3(W * 0.5, W * 0.5, W * 0.5), Enum.PartType.Ball), CF(0, py, 0), 1 - ph(0), { mat = Enum.Material.Metal, col = GOLDM })
		S.pommel = add(block(V3(W * 0.26, W * 0.26, W * 0.26), Enum.PartType.Ball), CF(0, py + W * 0.18, 0), 1 - ph(0),
			{ mat = Enum.Material.Neon, col = HOLY_W })
		S.pommelY = py
		local hp, hl = halo(CFrame.identity, W * 0.9, HOLY_G, 0)
		own(token, hp)
		S.halo = { p = hp, l = hl }
		-- particulas de luz escorrendo pela lamina
		local mh = own(token, part({ Transparency = 1, Size = V3(W, Lbody, T) }))
		S.motes = emitter(mh, {
			Texture = TEX.Glow, Color = ColorSequence.new(HOLY_W, HOLY_G), Size = ns(0.9, 0.05), LightEmission = 1, Brightness = 4, Rate = 0,
			Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(1, 3), Shape = Enum.ParticleEmitterShape.Box,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, Acceleration = V3(0, -4, 0),
		})
		S.moteHost = mh
		S.lightP = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2) }))
		S.light = light(S.lightP, HOLY_W, 50, 0)
		-- k: formacao 0..1 (de ponta para o pomo); vis: visibilidade; cutY: plano do portal (partes acima ficam ocultas)
		function S.place(cf, k, vis, cutY, t)
			t = t or 0
			for _, e in ipairs(S.parts) do
				local wcf = cf * e.rel
				e.p.CFrame = wcf
				local hidden = cutY and wcf.Position.Y > cutY
				local lk = clamp((k - e.phase) / 0.12, 0, 1) -- 0 = silhueta de luz, 1 = solido
				if lk >= 1 and not e.solid then
					e.solid = true
					e.p.Material = e.mat
					e.p.Color = e.col
				elseif lk < 1 then
					e.solid = false
					e.p.Material = Enum.Material.Neon
					e.p.Color = HOLY_W:Lerp(HOLY_G, 0.25 * (1 - lk))
				end
				local base = if e.solid then e.tr else 0.55 - 0.4 * lk
				if e.rune then
					-- runas acendem em sequencia e pulsam
					base = if e.solid then 0.1 + 0.5 * (0.5 + 0.5 * sin(t * 6 - e.rune)) else base
				end
				e.p.Transparency = if hidden or k <= e.phase - 0.02 then 1 else 1 - (1 - base) * vis
			end
			-- asas da guarda abrem quando a guarda se forma
			local wk = clamp((k - 0.8) / 0.18, 0, 1)
			local gpos = cf * V3(0, W * 0.3, 0)
			for _, Wg in ipairs(S.wings) do
				local open = rad(-10 + (Wg.i - 1) * 20) * wk
				local dirL = (cf:VectorToWorldSpace(V3(Wg.s * math.cos(open), math.sin(open) + 0.15, 0))).Unit
				local p0 = gpos + cf:VectorToWorldSpace(V3(Wg.s * W * 0.6, 0, 0))
				local hidden = cutY and p0.Y > cutY
				Wg.F.set(CFrame.lookAt(p0 + dirL * Wg.F.len * 0.5, p0 + dirL * Wg.F.len), if hidden then 0 else wk * vis)
			end
			local hk = clamp((k - 0.92) / 0.08, 0, 1)
			local hpos = cf * V3(0, S.pommelY, 0)
			S.halo.p.Size = V3(W * 1.8, 0.05, W * 1.8)
			S.halo.p.CFrame = CFrame.lookAt(hpos, hpos + cf.LookVector) * CFrame.Angles(math.pi / 2, 0, 0) * CFrame.Angles(0, t * 1.5, 0)
			for _, im in ipairs(S.halo.l) do
				im.ImageTransparency = 1 - 0.85 * hk * vis
			end
			S.moteHost.CFrame = cf * CF(0, -Lbody / 2, 0)
			S.motes.Rate = 45 * k * vis
			S.lightP.CFrame = cf * CF(0, -Lb * 0.4, 0)
			S.light.Brightness = 5 * k * vis
			S.hl.FillTransparency = 1 - 0.16 * k * vis
			S.hl.OutlineTransparency = 1 - 0.85 * k * vis
		end
		return S
	end

	FX["ColossalCelestialSword:rise"] = function(d, token)
		local root = rootOf(d.char)
		if not root then
			return
		end
		local low = lowQ()
		local g = V3(root.Position.X, gY(root.Position, d.char), root.Position.Z)
		VFXKit.shockRing(g + V3(0, 0.3, 0), 16, HOLY_W, 0.5)
		VFXKit.shockRing(g + V3(0, 0.5, 0), 10, HOLY_G, 0.4)
		featherBurst(root.Position, if low then 6 else 14, 16, 1.4)
		radialDust(token, g, if low then 5 else 8, NumberRange.new(22, 32), ColorSequence.new(Color3.fromRGB(255, 246, 225), Color3.fromRGB(190, 170, 150)),
			ns(2, 5), NumberRange.new(0.7, 1.1), 2, 0.3)
		sfx(WHOOSH, root.Position, 0.8, 0.8)
	end

	-- selo-portal no ceu + espada nascendo de dentro dele (de ponta) e solidificando
	FX["ColossalCelestialSword:summon"] = function(d, token)
		local portal, ground = d.pos, d.ground
		local L = tonumber(d.len) or 53
		local form = tonumber(d.form) or 1.5
		if typeof(portal) ~= "Vector3" or typeof(ground) ~= "Vector3" then
			return
		end
		local low = lowQ()
		local c = castOf(token)
		c.keep = true
		task.delay(12, function()
			cleanup(token)
		end)
		-- selo no ceu: tres aneis girando em sentidos opostos + raios de luz descendo + clarao
		local rings = {}
		local spec = { { r = L * 0.55, col = HOLY_G, sp = 0.5, tex = TEX.Ring }, { r = L * 0.42, col = HOLY_W, sp = -0.8, tex = TEX.Burst or TEX.Ring },
			{ r = L * 0.3, col = HOLY_G, sp = 1.3, tex = TEX.Ring } }
		for i, sp in ipairs(spec) do
			local p, l = halo(CF(portal), sp.r, sp.col, 0, sp.tex)
			own(token, p)
			rings[i] = { p = p, l = l, r = sp.r, sp = sp.sp }
		end
		local glowP, glowBB, glowImg = VFXKit.billboard("SwordPortalGlow", portal, 4, TEX.Glow, HOLY_W, 3)
		own(token, glowP)
		local host = anchorHost(token)
		local shafts = {}
		for i = 1, (if low then 3 else 6) do
			local ang = i / (if low then 3 else 6) * math.pi * 2
			local off = V3(cos(ang), 0, sin(ang)) * L * 0.32
			local a0, a1 = att(host, portal + off), att(host, ground + off * 0.6)
			local bm = Instance.new("Beam")
			bm.Attachment0, bm.Attachment1 = a0, a1
			bm.Texture = TEX.Glow
			bm.TextureMode = Enum.TextureMode.Stretch
			bm.LightEmission = 1
			bm.Brightness = 1.5
			bm.FaceCamera = true
			bm.Width0, bm.Width1 = 3, 6
			bm.Color = ColorSequence.new(HOLY_W, HOLY_G)
			bm.Transparency = ns(1)
			bm.Parent = host
			shafts[i] = bm
		end
		-- marca no chao (aviso legivel do alvo)
		local gp, gl = halo(CF(ground + V3(0, 0.3, 0)), 14, HOLY_G, 0)
		own(token, gp)
		c.data.sigil = { rings = rings, glow = glowImg, glowBB = glowBB, shafts = shafts, ground = { p = gp, l = gl } }
		local S = buildCelestialSword(token, L)
		c.data.sword = S
		c.data.portal = portal
		-- espada final pairando: guarda logo abaixo do portal
		local restO = portal - V3(0, 4, 0)
		local startO = restO + V3(0, L * 0.95, 0)
		local swordCF = CF(startO)
		c.data.swordCF = swordCF
		local flashed = {}
		every(token, 8, function(a, dt, t)
			if c.data.dropping then
				return
			end
			-- selo
			local open = 1 - (1 - clamp(t / 0.5, 0, 1)) ^ 3
			local spin = if t > form + 0.2 then 2.2 else 1
			for i, R in ipairs(rings) do
				local s = R.r * 2 * open
				R.p.Size = V3(s, 0.05, s)
				R.p.CFrame = CF(portal) * CFrame.Angles(0, t * R.sp * spin, 0)
				for _, im in ipairs(R.l) do
					im.ImageTransparency = 1 - 0.9 * open
				end
			end
			glowP.CFrame = CF(portal)
			local gs = L * (0.6 + 0.6 * open) * (1 + 0.08 * sin(t * 9))
			glowBB.Size = UDim2.fromScale(gs, gs)
			glowImg.ImageTransparency = 0.35
			for _, bm in ipairs(shafts) do
				bm.Transparency = ns(1 - 0.6 * open * clamp((t - 0.2) / 0.4, 0, 1), 1)
			end
			local gk = clamp(t / 0.6, 0, 1)
			gp.Size = V3(28 * gk, 0.05, 28 * gk)
			gp.CFrame = CF(ground + V3(0, 0.3, 0)) * CFrame.Angles(0, -t * 0.8, 0)
			for _, im in ipairs(gl) do
				im.ImageTransparency = 1 - 0.75 * gk
			end
			-- espada: emerge de ponta e solidifica
			local k = clamp((t - 0.25) / form, 0, 1)
			local e = 1 - (1 - k) ^ 2
			local o = startO:Lerp(restO, e) + V3(0, sin(t * 2) * 0.4 * k, 0)
			swordCF = CF(o) * CFrame.Angles(0, t * 0.15, 0)
			c.data.swordCF = swordCF
			S.place(swordCF, k, 1, portal.Y + 0.5, t)
			-- clarao nos pontos que acabam de solidificar (ponta, meio, guarda)
			for _, mark in ipairs({ 0.1, 0.5, 0.92 }) do
				if k >= mark and not flashed[mark] then
					flashed[mark] = true
					local y = -S.Lb * (1 - mark)
					local pp = swordCF * V3(0, y, 0)
					VFXKit.impact(pp, HOLY_W, if mark > 0.9 then 2 else 1.2)
					sfx(HIT, pp, 0.4, 1.6 + mark * 0.4)
				end
			end
		end)
		-- luz convergindo para a espada durante a formacao
		local inh = own(token, part({ Transparency = 1, Size = V3(L * 0.8, 2, L * 0.8), CFrame = CF(portal - V3(0, L * 0.45, 0)) }))
		local inflow = emitter(inh, {
			Texture = TEX.Glow, Color = ColorSequence.new(HOLY_W, HOLY_G), Size = ns(0.7, 0.1), LightEmission = 1, Brightness = 4,
			Lifetime = NumberRange.new(0.35, 0.5), Speed = NumberRange.new(-L * 1.6, -L * 1.2), Rate = if low then 25 else 70,
			Shape = Enum.ParticleEmitterShape.Sphere, ShapeInOut = Enum.ParticleEmitterShapeInOut.InAndOut,
		})
		task.delay(form + 0.3, function()
			inflow.Rate = 0
		end)
		VFXKit.impact(portal, HOLY_W, 3)
		if near(portal, 240) then
			VFXKit.screenFlash(HOLY_W, if isMe(d) then 0.35 else 0.2, 0.3)
		end
		sfx(BOOM, portal, 0.6, 1.3)
		sfx(WHOOSH, portal, 0.8, 0.5)
	end

	-- queda: a espada desaba de ponta; se o alvo estiver no ar, e teleguiada ate ele (segue o modelo); o selo se fecha
	FX["ColossalCelestialSword:drop"] = function(d, token)
		local c = castOf(token)
		local S = c.data.sword
		local goal, travel = d.goal, tonumber(d.travel) or 0.35
		if not S or typeof(goal) ~= "Vector3" then
			return
		end
		c.data.dropping = true
		local homing = d.homing == true
		local tModel = d.target
		local fromCF = c.data.swordCF or CF(goal + V3(0, 80, 0))
		local fromTip = fromCF * V3(0, -S.Lb, 0)
		local endTip = if homing then goal else V3(goal.X, gY(goal) - S.Lb * 0.28, goal.Z)
		local last = 0
		local function swordAt(tip, up)
			local o = tip + up * S.Lb
			local x = up:Cross(V3(0, 0, 1))
			x = if x.Magnitude > 0.05 then x.Unit else V3(1, 0, 0)
			return CFrame.fromMatrix(o, x, up)
		end
		local up0 = V3(0, 1, 0)
		every(token, travel, function(a, _, t)
			local tgtNow = endTip
			if homing and typeof(tModel) == "Instance" then
				local hrp = tModel:FindFirstChild("HumanoidRootPart")
				if hrp then
					tgtNow = hrp.Position
				end
			end
			local e = a * a
			local tip = fromTip:Lerp(tgtNow, e)
			local dir = tgtNow - tip
			local up = if dir.Magnitude > 0.5 then (-dir).Unit else up0
			up = up0:Lerp(up, clamp(a * 3, 0, 1)).Unit -- vira a ponta para o alvo no inicio da queda
			up0 = up
			c.data.lastTip = tgtNow
			S.place(swordAt(tip, up), 1, 1, nil, t + 3)
			if t - last > 0.05 then
				last = t
				VFXKit.shockRing(tip - up * 2, S.W * 1.4, HOLY_W, 0.25)
			end
		end, function()
			local tip = c.data.lastTip or endTip
			c.data.swordCF = swordAt(tip, up0)
			S.place(c.data.swordCF, 1, 1, nil, 4)
		end)
		local G = c.data.sigil
		if G then
			every(token, 0.6, function(a)
				for _, R in ipairs(G.rings) do
					local s = R.r * 2 * (1 - a) ^ 0.5
					R.p.Size = V3(s, 0.05, s)
					for _, im in ipairs(R.l) do
						im.ImageTransparency = 0.1 + 0.9 * a
					end
				end
				G.glow.ImageTransparency = 0.35 + 0.65 * a
				for _, bm in ipairs(G.shafts) do
					bm.Transparency = ns(0.4 + 0.6 * a, 1)
				end
			end)
		end
		if isMe(d) then
			VFXKit.speedLines(HOLY_W, travel + 0.1, 0.5)
		end
		sfx(WHOOSH, goal, 1, 0.5)
		sfx(LUNGE, goal, 0.8, 0.7)
	end

	-- chao destruido de verdade (sem luzes coloridas): fossa escura, dois aneis de placas do proprio chao erguidas,
	-- fendas escuras irradiando e rochas arremessadas
	local function groundShatter(token, g, R, low, life)
		life = life or 5
		local _, mat, col = groundInfo(g)
		local dark = col:Lerp(Color3.new(0, 0, 0), 0.72)
		-- fossa central (profundidade)
		local pit = own(token, part({ Shape = Enum.PartType.Cylinder, Size = V3(0.3, 1, 1), Color = dark, Material = mat }))
		pit.Material = mat
		every(token, life, function(a, _, t)
			local k = 1 - (1 - math.min(1, t / 0.15)) ^ 3
			local dd = R * 0.75 * k
			pit.Size = V3(0.3, dd, dd)
			pit.CFrame = CF(g + V3(0, 0.06 - 0.3 * clamp((a - 0.85) / 0.15, 0, 1), 0)) * CFrame.Angles(0, 0, math.pi / 2)
		end)
		-- placas: anel interno bem inclinado + anel externo mais baixo
		local rings = { { n = if low then 8 else 14, r = 0.42, tilt = 52, sz = 0.26 }, { n = if low then 12 else 22, r = 0.85, tilt = 24, sz = 0.2 } }
		for ri, RG in ipairs(rings) do
			for i = 1, RG.n do
				local ang = (i + rand() * 0.6) / RG.n * math.pi * 2
				local rr = R * RG.r * (0.85 + rand() * 0.3)
				local p = g + V3(cos(ang), 0, sin(ang)) * rr
				local gy = groundInfo(p)
				local sz = R * RG.sz * (0.7 + rand() * 0.6)
				local slab = own(token, part({ Size = V3(sz * 1.3, sz * 0.4, sz), Color = col:Lerp(dark, rand() * 0.3), Material = mat }))
				slab.Material = mat
				local base = CFrame.lookAt(V3(p.X, gy, p.Z), V3(g.X, gy, g.Z)) * CFrame.Angles(rad(RG.tilt + rand() * 18), rad(rand() * 30 - 15), rad(rand() * 16 - 8))
				local delay = ri * 0.03 + rand() * 0.04
				every(token, life, function(a, _, t)
					local k = clamp((t - delay) / 0.12, 0, 1)
					local back = 1 + 2.3 * (k - 1) ^ 3 + 1.3 * (k - 1) ^ 2
					local sink = clamp((a - 0.85) / 0.15, 0, 1)
					slab.CFrame = base * CF(0, -sz * 0.45 * (1 - back) - sink * sz, 0)
				end, function()
					slab:Destroy()
				end)
			end
		end
		-- fendas escuras irradiando (com ramificacoes)
		local nF = if low then 7 else 13
		for i = 1, nF do
			local ang = i / nF * math.pi * 2 + rand() * 0.3
			local p0 = g + V3(cos(ang), 0, sin(ang)) * R * 0.3
			local len = R * (0.9 + rand() * 0.8)
			local nseg = 5
			for k = 1, nseg do
				ang += (rand() - 0.5) * 0.55
				local p1 = p0 + V3(cos(ang), 0, sin(ang)) * len / nseg
				p1 = V3(p1.X, gY(p1) + 0.05, p1.Z)
				local w = 1.6 * (1.15 - k / nseg)
				local sg = own(token, part({ Size = V3(w, 0.16, (p1 - p0).Magnitude + 0.3), CFrame = CFrame.lookAt((p0 + p1) / 2, p1), Color = dark, Material = mat }))
				sg.Material = mat
				sg.Transparency = 1
				local dk = k * 0.03
				every(token, life, function(a, _, t)
					sg.Transparency = if t < dk then 1 else clamp((a - 0.85) / 0.15, 0, 1)
				end)
				if k == 2 and rand() < 0.6 then
					local ba = ang + (if rand() < 0.5 then 0.8 else -0.8)
					local b1 = p1 + V3(cos(ba), 0, sin(ba)) * len * 0.25
					b1 = V3(b1.X, gY(b1) + 0.05, b1.Z)
					local br = own(token, part({ Size = V3(w * 0.6, 0.14, (b1 - p1).Magnitude), CFrame = CFrame.lookAt((p1 + b1) / 2, b1), Color = dark, Material = mat }))
					br.Material = mat
					every(token, life, function(a)
						br.Transparency = clamp((a - 0.85) / 0.15, 0, 1)
					end)
				end
				p0 = p1
			end
		end
		-- rochas arremessadas com rastro de poeira
		for _ = 1, (if low then 6 else 16) do
			local s = 1 + rand() * 2.6
			local rock = own(token, part({ Size = V3(s, s * 0.8, s * 0.9), Color = col, Material = mat }))
			rock.Material = mat
			local ang = rand() * math.pi * 2
			local v = V3(cos(ang) * (R * 0.6 + rand() * R), 26 + rand() * 34, sin(ang) * (R * 0.6 + rand() * R))
			local spin = V3(rand() * 8, rand() * 8, rand() * 8)
			local gy0 = g.Y
			every(token, 2.4, function(_, _, t)
				local p = g + V3(0, 2, 0) + v * t + V3(0, -55 * t * t, 0)
				if p.Y < gy0 - 3 then
					rock.Transparency = 1
					return
				end
				rock.CFrame = CF(p) * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
			end, function()
				rock:Destroy()
			end)
		end
	end

	-- 1a explosao: normal (ainda contida)
	FX["ColossalCelestialSword:impact1"] = function(d, token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local R = tonumber(d.r) or 28
		local low = lowQ()
		local me = isMe(d)
		local air = d.air == true
		local c = castOf(token)
		local gy, _, gcol = groundInfo(pos)
		local g = if air then pos else V3(pos.X, gy, pos.Z)
		c.data.blastPos = g
		local G0 = c.data.sigil
		if G0 and G0.ground then
			for _, im in ipairs(G0.ground.l) do
				im.ImageTransparency = 1
			end
		end
		if near(g, 260) then
			VFXKit.screenFlash(HOLY_W, if me then 0.55 else 0.3, 0.35)
		end
		if me then
			VFXKit.hitStop(0.1)
			fovKick(10, 0.08, 0.2, 0.7)
		end
		VFXKit.impact(g + V3(0, 3, 0), HOLY_W, 2.6)
		local dome = VFXKit.part("SwordDome", V3(1, 1, 1), CF(g))
		dome.Shape = Enum.PartType.Ball
		dome.Material = Enum.Material.ForceField
		dome.Color = HOLY_G
		dome.Parent = VFXKit.folder()
		VFXKit.animate(dome, 0.7, function(k)
			local dd = R * 2 * (1 - (1 - k) ^ 3) + 2
			dome.Size = V3(dd, if air then dd else dd * 0.7, dd)
			dome.Transparency = 0.1 + 0.9 * k
		end)
		VFXKit.shockRing(g + V3(0, 0.4, 0), R * 1.3, HOLY_W, 0.5)
		local dustSeq = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 244, 220)),
			ColorSequenceKeypoint.new(0.4, gcol:Lerp(Color3.fromRGB(230, 205, 160), 0.45)), ColorSequenceKeypoint.new(1, gcol:Lerp(Color3.fromRGB(110, 100, 96), 0.5)) })
		c.data.dustSeq = dustSeq
		if not air then
			groundShatter(token, g, R * 1.15, low, 6)
			radialDust(token, g, if low then 8 else 14, NumberRange.new(R * 1.6, R * 2.2), dustSeq, ns(5, 12, 16), NumberRange.new(1.2, 1.8), if low then 2 else 3, 0.15)
		end
		local sk = own(token, part({ Transparency = 1, Size = V3(2, 2, 2), CFrame = CF(g + V3(0, 3, 0)) }))
		local sparks = emitter(sk, {
			Texture = TEX.Spark or TEX.Glow, Color = ColorSequence.new(HOLY_W, HOLY_G), Size = ns(1, 0.1), LightEmission = 1, Brightness = 5,
			Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(40, 70), Drag = 2, Acceleration = V3(0, -14, 0), SpreadAngle = Vector2.new(180, 180),
		})
		sparks:Emit(if low then 20 else 45)
		featherBurst(g + V3(0, 6, 0), if low then 6 else 12, 22, 1.4)
		-- a lamina cravada vibra
		local S = c.data.sword
		local cf0 = c.data.swordCF
		if S and cf0 then
			every(token, 0.5, function(a, _, t)
				if c.data.absorbing then
					return
				end
				local wob = math.exp(-t * 7) * sin(t * 50) * 0.03
				S.place(cf0 * CFrame.Angles(wob, 0, wob * 0.6), 1, 1, nil, t + 4)
			end)
		end
		shake(g, 1.8)
		sfx(BOOM, g, 0.9, 0.7)
		sfx(HIT, g, 0.8, 0.8)
	end

	-- absorcao: o mundo escurece, poeira, rochas e luz sao sugadas de volta; a espada se desfaz em luz para dentro do
	-- nucleo, que encolhe e fica cada vez mais intenso (anel de choque ao contrario)
	FX["ColossalCelestialSword:absorb"] = function(d, token)
		local c = castOf(token)
		local g = c.data.blastPos or d.pos
		if typeof(g) ~= "Vector3" then
			return
		end
		local R = tonumber(d.r) or 28
		local dur = tonumber(d.dur) or 0.95
		local low = lowQ()
		local me = isMe(d)
		c.data.absorbing = true
		local core = g + V3(0, R * 0.35, 0)
		c.data.core = core
		-- escurecer o mundo (silencio antes do estouro)
		if near(g, 300) then
			local cc = Instance.new("ColorCorrectionEffect")
			cc.Name = "SwordAbsorbCC"
			cc.Parent = game:GetService("Lighting")
			own(token, cc)
			c.data.cc = cc
			TweenService:Create(cc, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Brightness = -0.28, Saturation = -0.55, Contrast = 0.25, TintColor = Color3.fromRGB(205, 210, 255),
			}):Play()
		end
		if me then
			fovKick(-10, dur * 0.9, 0.05, 0.2)
		end
		-- poeira e luz sendo sugadas de uma esfera grande para o nucleo
		local sh = own(token, part({ Transparency = 1, Size = V3(R * 4, R * 4, R * 4), CFrame = CF(core) }))
		local suckDust = emitter(sh, {
			Texture = TEX.Smoke, Color = c.data.dustSeq or ColorSequence.new(Color3.fromRGB(230, 220, 200)), Size = ns(10, 4), Transparency = ns(0.6, 0.2),
			Lifetime = NumberRange.new(0.45, 0.6), Speed = NumberRange.new(-R * 4.2, -R * 3.4), LightEmission = 0.2, LightInfluence = 0.5,
			Shape = Enum.ParticleEmitterShape.Sphere, ShapeInOut = Enum.ParticleEmitterShapeInOut.InAndOut, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
			Rate = if low then 30 else 80, Rotation = NumberRange.new(0, 360),
		})
		local suckLight = emitter(sh, {
			Texture = TEX.Line or TEX.Spark, Color = ColorSequence.new(HOLY_W, Color3.fromRGB(140, 180, 255)), Size = ns(0.5, 0.2),
			Lifetime = NumberRange.new(0.3, 0.45), Speed = NumberRange.new(-R * 6, -R * 5), LightEmission = 1, Brightness = 4,
			Shape = Enum.ParticleEmitterShape.Sphere, ShapeInOut = Enum.ParticleEmitterShapeInOut.InAndOut, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
			Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = NumberSequence.new(-3), Rate = if low then 40 else 120,
		})
		task.delay(dur, function()
			suckDust.Rate = 0
			suckLight.Rate = 0
		end)
		-- anel de choque ao contrario (fecha para o centro) e estrela nucleo encolhendo
		for i = 1, 3 do
			local ring = VFXKit.part("AbsorbRing", V3(1, 1, 1), CF(core))
			ring.Shape = Enum.PartType.Ball
			ring.Material = Enum.Material.ForceField
			ring.Color = if i == 2 then Color3.fromRGB(120, 160, 255) else HOLY_W
			ring.Parent = VFXKit.folder()
			local d0 = R * (3.6 - i * 0.6)
			VFXKit.animate(ring, dur * (0.75 + i * 0.08), function(k)
				local e = k * k
				local dd = d0 * (1 - e) + 1
				ring.Size = V3(dd, dd, dd)
				ring.Transparency = 0.85 - 0.6 * k
			end)
		end
		local sP, sBB, sImg = VFXKit.billboard("AbsorbStar", core, 8, TEX.Flare or TEX.Glow, HOLY_W, 6)
		own(token, sP)
		c.data.star = { p = sP, bb = sBB, img = sImg }
		every(token, dur + 0.1, function(a, _, t)
			local s = R * 2.2 * (1 - a) ^ 1.5 + 3 + 2 * sin(t * 40)
			sBB.Size = UDim2.fromScale(s, s)
			sImg.Rotation = t * 300
			sImg.ImageColor3 = HOLY_W:Lerp(Color3.fromRGB(190, 210, 255), a)
		end)
		-- a espada se desfaz em luz e e puxada para o nucleo
		local S = c.data.sword
		if S then
			S.motes.Rate = 0
			S.light.Brightness = 0
			for _, e in ipairs(S.parts) do
				local p = e.p
				local p0 = p.CFrame
				local s0 = p.Size
				local delay = rand() * 0.25
				every(token, dur, function(a, _, t)
					local k = clamp((t - delay) / (dur - delay), 0, 1)
					local e2 = k * k * k
					p.Material = Enum.Material.Neon
					p.Color = HOLY_W:Lerp(Color3.fromRGB(170, 200, 255), k)
					p.Size = s0 * (1 - 0.85 * e2)
					p.CFrame = p0.Rotation + p0.Position:Lerp(core, e2)
					p.Transparency = 0.1 + 0.9 * clamp((k - 0.7) / 0.3, 0, 1)
				end)
			end
			for _, Wg in ipairs(S.wings) do
				Wg.F.set(CF(0, -1e4, 0), 0)
			end
			for _, im in ipairs(S.halo.l) do
				im.ImageTransparency = 1
			end
			S.hl.FillTransparency = 1
			S.hl.OutlineTransparency = 1
		end
		-- pedras do chao arrancadas e puxadas para o nucleo
		local _, mat, col = groundInfo(g)
		for _ = 1, (if low then 6 else 16) do
			local s = 0.8 + rand() * 1.8
			local rock = own(token, part({ Size = V3(s, s * 0.8, s * 0.9), Color = col, Material = mat }))
			rock.Material = mat
			local ang = rand() * math.pi * 2
			local p0 = g + V3(cos(ang), 0, sin(ang)) * R * (1 + rand())
			p0 = V3(p0.X, gY(p0) + 0.5, p0.Z)
			local delay = rand() * 0.35
			local spin = V3(rand() * 9, rand() * 9, rand() * 9)
			every(token, dur, function(a, _, t)
				local k = clamp((t - delay) / (dur - delay), 0, 1)
				local e2 = k ^ 2.2
				rock.CFrame = CF(p0:Lerp(core, e2) + V3(0, sin(k * math.pi) * 6, 0)) * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
				rock.Transparency = if k > 0.92 then 1 else 0
			end)
		end
		sfx(WHOOSH, core, 1, 0.35)
		sfx(WHOOSH, core, 0.8, 0.55)
		shake(core, 0.8)
	end

	-- explosao colossal: o nucleo libera tudo de uma vez. Cores com sentido: nucleo branco-dourado (luz da espada),
	-- frente de choque azul-celeste e um veu indigo de "ceu noturno" nas bordas para contraste e profundidade
	local CEL_B = Color3.fromRGB(120, 170, 255)
	local CEL_I = Color3.fromRGB(64, 46, 150)
	FX["ColossalCelestialSword:impact2"] = function(d, token)
		local c = castOf(token)
		local pos = c.data.blastPos or d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local R = tonumber(d.r) or 46
		local low = lowQ()
		local me = isMe(d)
		local air = d.air == true
		local core = c.data.core or (pos + V3(0, R * 0.2, 0))
		local g = pos
		c.data.shattered = true
		local St = c.data.star
		if St then
			St.img.ImageTransparency = 1
		end
		-- clarao + mundo estourando de luz (sai do escuro da absorcao)
		local cc = c.data.cc
		if cc and cc.Parent then
			every(token, 2.4, function(a, _, t)
				local f = math.exp(-t * 2.4)
				cc.Brightness = -0.28 * (1 - math.min(1, t / 0.05)) + 0.55 * f * math.min(1, t / 0.05)
				cc.Saturation = -0.55 * (1 - math.min(1, t / 0.05)) + 0.2 * f
				cc.Contrast = 0.25 * f
				cc.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(255, 240, 210), f)
			end)
		end
		if near(g, 400) then
			VFXKit.screenFlash(HOLY_W, if me then 0.95 else 0.5, 0.6)
		end
		if me then
			VFXKit.hitStop(0.18)
			fovKick(22, 0.06, 0.3, 1.3)
		end
		-- camadas de brilho do nucleo (branco -> dourado -> azul -> indigo), cada uma num tempo
		for i, Gl in ipairs({ { c = HOLY_W, s = 1.6, t = 0.8, b = 7 }, { c = HOLY_G, s = 2.6, t = 1.3, b = 4 }, { c = CEL_B, s = 3.8, t = 1.8, b = 2.6 },
			{ c = CEL_I, s = 4.8, t = 2.4, b = 1.6 } }) do
			if low and i == 4 then
				break
			end
			local gp, gbb, gimg = VFXKit.billboard("ColossalGlow", core, 4, TEX.Glow, Gl.c, Gl.b)
			VFXKit.animate(gp, Gl.t, function(k)
				local s = R * Gl.s * (1 - (1 - math.min(1, k / 0.2)) ^ 3)
				gbb.Size = UDim2.fromScale(s, s)
				gimg.ImageTransparency = 0.05 + 0.95 * clamp((k - 0.15) / 0.85, 0, 1) ^ 1.2
			end)
		end
		-- esfera de luz principal (branca) + frente de choque azul gigante
		local ball = VFXKit.part("ColossalCore", V3(1, 1, 1), CF(core))
		ball.Shape = Enum.PartType.Ball
		ball.Material = Enum.Material.Neon
		ball.Color = HOLY_W
		ball.Parent = VFXKit.folder()
		VFXKit.animate(ball, 1.2, function(k)
			local s = R * 1.1 * (1 - (1 - math.min(1, k / 0.18)) ^ 3) * (1 - k) ^ 0.7 + 0.5
			ball.Size = V3(s, s, s)
			ball.Color = HOLY_W:Lerp(HOLY_G, k)
			ball.Transparency = 0.05 + 0.9 * k ^ 1.3
		end)
		local front = VFXKit.part("ColossalFront", V3(1, 1, 1), CF(core))
		front.Shape = Enum.PartType.Ball
		front.Material = Enum.Material.ForceField
		front.Color = CEL_B
		front.Parent = VFXKit.folder()
		VFXKit.animate(front, 1.0, function(k)
			local e = 1 - (1 - k) ^ 2.4
			local dd = R * 4.4 * e + 2
			front.Size = V3(dd, if air then dd else dd * 0.75, dd)
			front.Color = CEL_B:Lerp(CEL_I, k)
			front.Transparency = 0.1 + 0.9 * k
		end)
		for i = 1, 4 do
			task.delay((i - 1) * 0.07, function()
				VFXKit.shockRing(g + V3(0, 0.5 + i * 0.4, 0), R * (1.4 + i * 0.5), if i % 2 == 0 then CEL_B else HOLY_W, 0.7 + i * 0.12)
			end)
		end
		for i = 1, (if low then 2 else 4) do
			local tilt = CFrame.Angles(rad(rand() * 70 - 35), rand() * 6, rad(rand() * 70 - 35))
			task.delay(i * 0.04, function()
				VFXKit.shockRing(core, R * (1 + i * 0.2), if i % 2 == 0 then HOLY_G else CEL_B, 0.6, tilt)
			end)
		end
		-- raios divinos: feixes macios saindo do nucleo em todas as direcoes (luz rasgando o ar)
		local host = anchorHost(token)
		local rays = {}
		local nR = if low then 8 else 16
		for i = 1, nR do
			local y = 1 - (i - 0.5) / nR * 1.3
			local rr = math.sqrt(math.max(0, 1 - y * y))
			local th = i * 2.39996
			local dir = V3(cos(th) * rr, math.max(y, -0.15), sin(th) * rr).Unit
			local Ly = softBeam(host, 6, 0.5, ColorSequence.new(HOLY_W, if i % 3 == 0 then CEL_B else HOLY_G), ns(0.2), 3)
			rays[i] = { L = Ly, dir = dir, len = R * (2.4 + rand() * 1.6) }
		end
		every(token, 1.1, function(a)
			local grow = 1 - (1 - math.min(1, a / 0.25)) ^ 3
			for _, Rr in ipairs(rays) do
				Rr.L.a0.Position = core
				Rr.L.a1.Position = core + Rr.dir * Rr.len * grow
				Rr.L.b.Width0 = 9 * (1 - a) + 0.05
				Rr.L.b.Width1 = 1.5 * (1 - a) + 0.05
			end
		end)
		-- coluna colossal subindo ao ceu
		local col = softBeam(host, 30, 12, ColorSequence.new(HOLY_W, CEL_B), ns(0.1), 3)
		every(token, 1.8, function(a)
			local hh = 260 * (1 - (1 - math.min(1, a / 0.2)) ^ 3)
			col.a0.Position = g
			col.a1.Position = g + V3(0, hh, 0)
			col.b.Width0 = 34 * (1 - a) ^ 1.3 + 0.05
			col.b.Width1 = 14 * (1 - a) ^ 1.3 + 0.05
		end)
		-- nuvem: miolo branco-dourado luminoso + borda azul/indigo (profundidade)
		local nh = own(token, part({ Transparency = 1, Size = V3(R * 0.3, R * 0.3, R * 0.3), CFrame = CF(core) }))
		local cloudIn = emitter(nh, {
			Texture = TEX.Smoke, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, HOLY_W), ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 220, 150)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(170, 150, 150)) }),
			Size = ns(12, 30, 38), Transparency = ns(0.15, 0.4, 1), Lifetime = NumberRange.new(2.2, 3.2), Speed = NumberRange.new(R * 1.0, R * 1.6),
			Drag = 2.2, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30), LightEmission = 0.4, LightInfluence = 0.3,
			Shape = Enum.ParticleEmitterShape.Sphere, SpreadAngle = Vector2.new(180, 180),
		})
		cloudIn:Emit(if low then 12 else 30)
		local cloudOut = emitter(nh, {
			Texture = TEX.Smoke, Color = ColorSequence.new(CEL_B, CEL_I), Size = ns(10, 26, 34), Transparency = ns(0.35, 0.55, 1),
			Lifetime = NumberRange.new(2.0, 2.8), Speed = NumberRange.new(R * 1.6, R * 2.3), Drag = 2.4, Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-25, 25), LightEmission = 0.5, LightInfluence = 0, Shape = Enum.ParticleEmitterShape.Sphere,
			SpreadAngle = Vector2.new(180, 180),
		})
		cloudOut:Emit(if low then 8 else 20)
		-- chao: destruicao muito maior + poeira colossal + rochas
		if not air then
			groundShatter(token, g, R * 1.1, low, 6)
			radialDust(token, g, if low then 10 else 18, NumberRange.new(R * 2.2, R * 3.2), c.data.dustSeq or ColorSequence.new(Color3.fromRGB(230, 220, 200)),
				ns(7, 18, 26), NumberRange.new(2.2, 3.2), if low then 2 else 4, 0.15)
			for i = 1, (if low then 12 else 28) do
				local ang = i / (if low then 12 else 28) * math.pi * 2
				local dv = V3(cos(ang), 0.04, sin(ang)).Unit
				task.delay(rand() * 0.2, function()
					VFXKit.streakLine(g + V3(0, 1 + rand() * 3, 0) + dv * R * 0.4, dv, R * (1 + rand() * 0.8), HOLY_W, 0.35)
				end)
			end
		end
		local sk = own(token, part({ Transparency = 1, Size = V3(2, 2, 2), CFrame = CF(core) }))
		local sparks = emitter(sk, {
			Texture = TEX.Spark or TEX.Glow, Color = ColorSequence.new(HOLY_W, CEL_B), Size = ns(1.4, 0.1), LightEmission = 1, Brightness = 5,
			Lifetime = NumberRange.new(0.8, 1.6), Speed = NumberRange.new(60, 120), Drag = 1.8, Acceleration = V3(0, -12, 0), SpreadAngle = Vector2.new(180, 180),
		})
		sparks:Emit(if low then 30 else 90)
		featherBurst(core, if low then 10 else 24, 40, 2)
		local fl = VFXKit.part("ColossalLight", V3(0.2, 0.2, 0.2), CF(core))
		fl.Parent = VFXKit.folder()
		local Lg = light(fl, HOLY_W, 60, 12)
		VFXKit.animate(fl, 2.2, function(k)
			Lg.Color = HOLY_W:Lerp(CEL_B, k)
			Lg.Brightness = 12 * (1 - k) ^ 2
		end)
		local G = c.data.sigil
		if G and G.ground then
			for _, im in ipairs(G.ground.l) do
				im.ImageTransparency = 1
			end
		end
		shake(g, 3.4)
		sfx(BOOM, g, 1, 0.4)
		sfx(BOOM, g, 1, 0.65)
		sfx(HIT, g, 1, 0.6)
		local cam = Workspace.CurrentCamera
		if cam then
			local dc = (cam.CFrame.Position - g).Magnitude
			if dc < R * 5 then
				task.delay(clamp(dc / (R * 4.4 / 1.0), 0.05, 1.0), function()
					cameraWind(token, g, 1.2, clamp(1.4 - dc / (R * 5), 0.4, 1))
					shake(cam.CFrame.Position, 2.6)
					VFXKit.speedLines(HOLY_W, 0.5, 0.9)
					sfx(BOOM, cam.CFrame.Position, 0.8, 0.35)
				end)
			end
		end
	end

	-- ========== 15) FORMA SUPREMA — Portais Cosmicos ==========
	-- Referencia do criador: vortice cosmico roxo/rosa com centro negro e estrelas. Textura autoral (vortex.py):
	-- bracos espirais + estrias/estrelas (camadas girando em sentidos opostos) + disco de vazio. Das profundezas de cada
	-- portal nasce uma ESPADA COSMICA (cristal escuro com nebulosa estrelada correndo pela lamina, gumes rosa-luz, guarda
	-- dourada do Tung Tung) que voa deixando rastros (fita violeta, fio dourado de contraste e poeira de estrelas).
	-- Impacto: as espadas rasgam o espaco no alvo (mini vortice que colapsa e explode em estrelas).
	local COS_V = Color3.fromRGB(150, 80, 255)
	local COS_P = Color3.fromRGB(255, 110, 220)
	local COS_D = Color3.fromRGB(26, 10, 56)
	local function portalLayout(center, n, r, seed, air)
		local rng = Random.new(seed)
		local list = {}
		for i = 1, n do
			local a = (i - 1) / n * math.pi * 2 + rng:NextNumber(-0.12, 0.12)
			-- no ar os portais cercam o alvo em todas as alturas (esfera), no chao ficam acima dele
			local h = if air then rng:NextNumber(-9, 12) else 8 + rng:NextNumber(0, 15)
			local rr = r * rng:NextNumber(0.85, 1.12)
			local p = center + V3(cos(a) * rr, h, sin(a) * rr)
			list[i] = { pos = p, look = center + (if air then Vector3.zero else V3(0, 4, 0)), d = rng:NextNumber(7, 9.5), delay = (i - 1) * 0.07 + rng:NextNumber(0, 0.05), spin = rng:NextNumber(0.8, 1.3) }
		end
		return list
	end
	local function planeCF(pos, look, off)
		return CFrame.lookAt(pos, look) * CF(0, 0, -(off or 0)) * CFrame.Angles(math.pi / 2, 0, 0)
	end

	FX["CelestialMirrors:mirrors"] = function(d, token)
		local center = d.center
		if typeof(center) ~= "Vector3" then
			return
		end
		local n = tonumber(d.count) or 12
		local life = tonumber(d.life) or 7
		local low = lowQ()
		local L = portalLayout(center, n, tonumber(d.r) or 24, tonumber(d.seed) or 1, d.air == true)
		local c = castOf(token)
		c.keep = true
		task.delay(life + 1.2, function()
			cleanup(token)
		end)
		c.data.portals = {}
		for i, M in ipairs(L) do
			local void, lv = VFXKit.plane("CosmicVoid", planeCF(M.pos, M.look, -0.15), Vector2.new(0.1, 0.1), TEX.CosmicVoid or TEX.Glow, Color3.new(1, 1, 1), 1)
			local armsA, la = VFXKit.plane("CosmicVortexA", planeCF(M.pos, M.look, 0), Vector2.new(0.1, 0.1), TEX.CosmicVortexA or TEX.Ring, Color3.new(1, 1, 1), 2.2)
			local armsB, lb = VFXKit.plane("CosmicVortexB", planeCF(M.pos, M.look, 0.12), Vector2.new(0.1, 0.1), TEX.CosmicVortexB or TEX.Ring, Color3.new(1, 1, 1), 2.6)
			for _, x in ipairs({ void, armsA, armsB }) do
				own(token, x)
			end
			local gP, gBB, gImg = VFXKit.billboard("PortalGlow", M.pos, 2, TEX.Glow, COS_P, 1.6)
			own(token, gP)
			gImg.ImageTransparency = 1
			local dust = own(token, part({ Transparency = 1, Size = V3(M.d * 1.6, M.d * 1.6, 1), CFrame = CFrame.lookAt(M.pos, M.look) }))
			local suck = emitter(dust, {
				Texture = TEX.Glow, Color = ColorSequence.new(COS_P, COS_V), Size = ns(0.5, 0.1), LightEmission = 1, Brightness = 3, Rate = 0,
				Lifetime = NumberRange.new(0.5, 0.7), Speed = NumberRange.new(-M.d * 1.6, -M.d * 1.2), Shape = Enum.ParticleEmitterShape.Sphere,
				ShapeInOut = Enum.ParticleEmitterShapeInOut.InAndOut,
			})
			local pm = { M = M, void = void, lv = lv, a = armsA, la = la, b = armsB, lb = lb, gP = gP, gBB = gBB, gImg = gImg, suck = suck, k = 0, pulse = 0 }
			c.data.portals[i] = pm
			task.delay(M.delay, function()
				if not void.Parent then
					return
				end
				-- abertura: ponto de luz rasga o ar -> espiral se abre girando -> o vazio aparece
				VFXKit.impact(M.pos, COS_P, 0.6)
				local t0 = os.clock()
				pm.open = t0
			end)
		end
		local t0 = os.clock()
		every(token, life + 1, function(_, _, t)
			for i, pm in ipairs(c.data.portals) do
				local M = pm.M
				local k = 0
				if pm.open then
					k = clamp((os.clock() - pm.open) / 0.55, 0, 1)
				end
				local closing = clamp((t - life + 0.1) / 0.45, 0, 1)
				local e = (1 - (1 - k) ^ 3) * (1 - closing ^ 2)
				pm.pulse = math.max(0, pm.pulse - 1 / 60 * 3)
				local dd = M.d * e * (1 + 0.04 * sin(t * 3 + i) + 0.18 * pm.pulse) + 0.05
				local bob = V3(0, sin(t * 1.4 + i) * 0.3, 0)
				pm.void.Size = V3(dd * 0.62, 0.05, dd * 0.62)
				pm.void.CFrame = planeCF(M.pos + bob, M.look + bob, -0.15)
				pm.a.Size = V3(dd, 0.05, dd)
				pm.a.CFrame = planeCF(M.pos + bob, M.look + bob, 0)
				pm.b.Size = V3(dd * 1.08, 0.05, dd * 1.08)
				pm.b.CFrame = planeCF(M.pos + bob, M.look + bob, 0.12)
				local spinBoost = 1 + (1 - k) * 6 + closing * 8
				for _, im in ipairs(pm.la) do
					im.Rotation = -t * 55 * M.spin * spinBoost
				end
				for _, im in ipairs(pm.lb) do
					im.Rotation = t * 110 * M.spin * spinBoost
					im.ImageTransparency = 0.15
				end
				for _, im in ipairs(pm.lv) do
					im.ImageTransparency = 0
				end
				pm.gP.CFrame = CF(M.pos + bob - (M.look - M.pos).Unit * 0.4)
				local gs = dd * (1.7 + 0.5 * pm.pulse)
				pm.gBB.Size = UDim2.fromScale(gs, gs)
				pm.gImg.ImageTransparency = if e > 0.05 then 0.45 - 0.3 * pm.pulse else 1
				pm.suck.Rate = if e > 0.5 then (if low then 6 else 16) else 0
				if closing >= 1 and not pm.closed then
					pm.closed = true
					VFXKit.impact(M.pos, COS_P, 0.8)
				end
			end
		end)
		sfx(WHOOSH, center, 0.7, 0.6)
		sfx(WHOOSH, center, 0.5, 1.3)
	end

	-- espada cosmica: cristal escuro, nebulosa estrelada correndo pela lamina (Beam com a textura do portal),
	-- gumes de luz rosa, guarda dourada; rastros: fita violeta, fio dourado e poeira de estrelas
	local function cosmicSword(token, len)
		local W = len * 0.13
		local Lt = len * 0.22
		local Lbody = len - Lt
		local S = { len = len }
		local model = Instance.new("Model")
		model.Name = "CosmicSword"
		model.Parent = VFXKit.folder()
		own(token, model)
		S.model = model
		local items = {}
		local function add(p, rel)
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Parent = model
			items[#items + 1] = { p = p, rel = rel }
			return p
		end
		local body = Instance.new("Part")
		body.Size = V3(W, Lbody, W * 0.22)
		body.Material = Enum.Material.Neon
		body.Color = Color3.fromRGB(96, 40, 190)
		body.Transparency = 0.1
		add(body, CF(0, -Lbody / 2, 0))
		for _, s in ipairs({ 1, -1 }) do
			local w = Instance.new("WedgePart")
			w.Size = V3(W * 0.22, Lt, W / 2)
			w.Material = Enum.Material.Neon
			w.Color = Color3.fromRGB(96, 40, 190)
			w.Transparency = 0.1
			local Yt = V3(0, -1, 0)
			local Zt = V3(-s, 0, 0)
			add(w, CFrame.fromMatrix(V3(s * W / 4, -Lbody - Lt / 2, 0), Yt:Cross(Zt), Yt, Zt))
			local edge = Instance.new("Part")
			edge.Size = V3(0.12, Lbody, 0.12)
			edge.Material = Enum.Material.Neon
			edge.Color = Color3.fromRGB(255, 120, 230)
			edge.Size = V3(0.16, Lbody, 0.16)
			add(edge, CF(s * W / 2, -Lbody / 2, 0))
			local e0 = V3(s * W / 2, -Lbody, 0)
			local e1 = V3(0, -len, 0)
			local te = Instance.new("Part")
			te.Size = V3(0.12, (e1 - e0).Magnitude, 0.12)
			te.Material = Enum.Material.Neon
			te.Color = Color3.fromRGB(255, 120, 230)
			add(te, CFrame.lookAt((e0 + e1) / 2, e1) * CFrame.Angles(math.pi / 2, 0, 0))
		end
		local guard = Instance.new("Part")
		guard.Size = V3(W * 1.7, W * 0.24, W * 0.36)
		guard.Material = Enum.Material.Metal
		guard.Color = Color3.fromRGB(200, 150, 70)
		add(guard, CF(0, W * 0.16, 0))
		local gem = Instance.new("Part")
		gem.Shape = Enum.PartType.Ball
		gem.Size = V3(W * 0.42, W * 0.42, W * 0.42)
		gem.Material = Enum.Material.Neon
		gem.Color = COS_P
		add(gem, CF(0, W * 0.16, 0))
		local grip = Instance.new("Part")
		grip.Size = V3(W * 0.3, len * 0.2, W * 0.3)
		grip.Material = Enum.Material.Glass
		grip.Color = COS_D
		add(grip, CF(0, W * 0.32 + len * 0.1, 0))
		-- nebulosa estrelada correndo ao longo da lamina
		local a0 = Instance.new("Attachment")
		a0.Parent = body
		a0.Position = V3(0, Lbody / 2, 0)
		local a1 = Instance.new("Attachment")
		a1.Parent = body
		a1.Position = V3(0, -Lbody / 2 - Lt * 0.8, 0)
		local neb = Instance.new("Beam")
		neb.Attachment0, neb.Attachment1 = a0, a1
		neb.Texture = TEX.CosmicVortexB or TEX.Trail
		neb.TextureMode = Enum.TextureMode.Wrap
		neb.TextureLength = W * 2
		neb.TextureSpeed = 1.6
		neb.LightEmission = 1
		neb.Brightness = 1.6
		neb.FaceCamera = true
		neb.Width0, neb.Width1 = W * 0.7, W * 0.25
		neb.Transparency = ns(0.25)
		neb.Color = ColorSequence.new(Color3.fromRGB(200, 120, 255), COS_V)
		neb.Parent = body
		-- rastros
		local tA0 = Instance.new("Attachment")
		tA0.Parent = body
		tA0.Position = V3(W * 1.6, -Lbody * 0.1, 0)
		local tA1 = Instance.new("Attachment")
		tA1.Parent = body
		tA1.Position = V3(-W * 1.6, -Lbody * 0.1, 0)
		local trV = Instance.new("Trail")
		trV.Attachment0, trV.Attachment1 = tA0, tA1
		trV.Texture = TEX.Trail
		trV.LightEmission = 1
		trV.Brightness = 2
		trV.Lifetime = 0.42
		trV.Color = ColorSequence.new(COS_P, COS_V)
		trV.Transparency = ns(0.25, 1)
		trV.WidthScale = ns(1, 0.3)
		trV.FaceCamera = true
		trV.Parent = body
		local gA = Instance.new("Attachment")
		gA.Parent = body
		gA.Position = V3(W * 0.25, -Lbody / 2 - Lt * 0.6, 0)
		local gB = Instance.new("Attachment")
		gB.Parent = body
		gB.Position = V3(-W * 0.25, -Lbody / 2 - Lt * 0.6, 0)
		local trG = Instance.new("Trail")
		trG.Attachment0, trG.Attachment1 = gA, gB
		trG.LightEmission = 1
		trG.Brightness = 3
		trG.Lifetime = 0.22
		trG.MinLength = 0
		trG.Color = ColorSequence.new(HOLY_W, HOLY_G)
		trG.Transparency = ns(0, 1)
		trG.WidthScale = ns(1, 0)
		trG.FaceCamera = true
		trG.Parent = body
		local stars = emitter(body, {
			Texture = TEX.Glow, Color = ColorSequence.new(HOLY_W, COS_P), Size = ns(0.35, 0.05), LightEmission = 1, Brightness = 4, Rate = 0,
			Lifetime = NumberRange.new(0.4, 0.7), Speed = NumberRange.new(0.5, 2), SpreadAngle = Vector2.new(180, 180),
			Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		})
		S.trails = { trV, trG }
		S.stars = stars
		S.body = body
		for _, tr in ipairs(S.trails) do
			tr.Enabled = false
		end
		function S.place(cf)
			for _, it in ipairs(items) do
				it.p.CFrame = cf * it.rel
			end
		end
		function S.hide()
			for _, it in ipairs(items) do
				it.p.Transparency = 1
			end
			neb.Enabled = false
		end
		function S.fly(on)
			for _, tr in ipairs(S.trails) do
				tr.Enabled = on
			end
			stars.Rate = if on then 45 else 0
		end
		return S
	end
	-- orientacao: eixo Y da espada = -direcao (a ponta, em -Y, aponta para dir)
	local function swordCF(tip, dir, len)
		local up = -dir.Unit
		local x = up:Cross(V3(0, 1, 0))
		x = if x.Magnitude > 0.05 then x.Unit else V3(1, 0, 0)
		return CFrame.fromMatrix(tip + up * len, x, up)
	end

	-- rasgo cosmico no alvo: mini vortice (mesma textura do portal, de frente para a camera) que gira, colapsa e explode
	local function cosmicRupture(token, pos, scale, final)
		local rP, rBB, rImg = VFXKit.billboard("CosmicRupture", pos, 2, TEX.CosmicVortexA or TEX.Ring, Color3.new(1, 1, 1), 2.4)
		local vP, vBB, vImg = VFXKit.billboard("CosmicRuptureVoid", pos, 2, TEX.CosmicVoid or TEX.Glow, Color3.new(1, 1, 1), 1)
		local dur = if final then 0.75 else 0.45
		VFXKit.animate(rP, dur, function(k)
			local grow = if k < 0.55 then 1 - (1 - k / 0.55) ^ 3 else 1 - ((k - 0.55) / 0.45) ^ 2
			local s = scale * 2.4 * grow + 0.05
			rBB.Size = UDim2.fromScale(s, s)
			rImg.Rotation = -k * 720
			vBB.Size = UDim2.fromScale(s * 0.6, s * 0.6)
		end)
		task.delay(dur, function()
			vP:Destroy()
			VFXKit.impact(pos, COS_P, if final then 2.4 else 1.2)
			local sP, sBB, sImg = VFXKit.billboard("CosmicFlash", pos, 2, TEX.Flare or TEX.Glow, HOLY_W, 4)
			VFXKit.animate(sP, 0.5, function(k)
				local s = scale * (if final then 4 else 2.4) * (1 - (1 - k) ^ 3)
				sBB.Size = UDim2.fromScale(s, s)
				sImg.ImageTransparency = k
				sImg.Rotation = k * 90
			end)
			VFXKit.shockRing(pos, scale * (if final then 3 else 1.8), COS_P, 0.45)
			task.delay(0.05, function()
				VFXKit.shockRing(pos, scale * (if final then 4.2 else 2.4), COS_V, 0.6)
			end)
			if final then
				VFXKit.shockRing(pos, scale * 2.6, HOLY_G, 0.5, CFrame.Angles(rad(70), 0, 0))
			end
			local h = own(token, part({ Transparency = 1, Size = V3(1, 1, 1), CFrame = CF(pos) }))
			local st = emitter(h, {
				Texture = TEX.Glow, Color = ColorSequence.new(HOLY_W, COS_P), Size = ns(0.6, 0.05), LightEmission = 1, Brightness = 5,
				Lifetime = NumberRange.new(0.5, 1.1), Speed = NumberRange.new(scale * 3, scale * 7), Drag = 2.5, SpreadAngle = Vector2.new(180, 180),
			})
			st:Emit(if final then 70 else 30)
			local cl = emitter(h, {
				Texture = TEX.Smoke, Color = ColorSequence.new(COS_P, COS_V, COS_D), Size = ns(scale * 0.6, scale * 1.6), Transparency = ns(0.3, 1),
				Lifetime = NumberRange.new(0.8, 1.2), Speed = NumberRange.new(scale * 1.2, scale * 2.4), Drag = 2.5, SpreadAngle = Vector2.new(180, 180),
				LightEmission = 0.6, Rotation = NumberRange.new(0, 360),
			})
			cl:Emit(if final then 14 else 6)
			shake(pos, if final then 1.6 else 0.7)
			sfx(BOOM, pos, if final then 0.9 else 0.5, if final then 0.8 else 1.3)
		end)
	end

	FX["CelestialMirrors:volley"] = function(d, token)
		local c = casts[token]
		local goal, travel = d.goal, tonumber(d.travel) or 0.3
		if not c or not c.data.portals or typeof(goal) ~= "Vector3" then
			return
		end
		local final = tonumber(d.k) == 3
		local low = lowQ()
		local tModel = d.target
		local function aimPos()
			local hrp = typeof(tModel) == "Instance" and tModel:FindFirstChild("HumanoidRootPart")
			return if hrp then hrp.Position else goal
		end
		local hitN = 0
		local gap = tonumber(d.gap) or 0.12
		local emerge = tonumber(d.emerge) or 0.28
		local nP = #c.data.portals
		for i, pm in ipairs(c.data.portals) do
			local M = pm.M
			-- uma espada apos a outra, alternando lados do anel (passo 5: cruza o campo de batalha)
			local order = ((i - 1) * 5) % math.max(1, nP)
			task.delay(order * gap, function()
				if not pm.a.Parent or (low and i % 2 == 0) then
					return
				end
				pm.pulse = 1
				local len = 10
				local S = cosmicSword(token, len)
				local nrm = (M.look - M.pos).Unit
				local inside = M.pos - nrm * (len + 0.5)
				-- nasce de dentro do vazio: desliza para fora pela abertura, de ponta
				every(token, emerge, function(a)
					local e = 1 - (1 - a) ^ 2
					local tip = inside:Lerp(M.pos + nrm * 1.2, e)
					local dir = (aimPos() - tip)
					S.place(swordCF(tip, nrm:Lerp(dir.Unit, e * 0.5), len))
				end, function()
					S.fly(true)
					local start = M.pos + nrm * 1.2
					local side = nrm:Cross(V3(0, 1, 0))
					side = if side.Magnitude > 0.05 then side.Unit else V3(1, 0, 0)
					local curve = side * (rand() - 0.5) * 10 + V3(0, rand() * 6, 0)
					local prev = start
					every(token, travel, function(a2)
						local g2 = aimPos()
						local e2 = a2 * a2 * (3 - 2 * a2)
						local p = start:Lerp(g2, e2) + curve * sin(a2 * math.pi)
						local dir = p - prev
						if dir.Magnitude > 0.05 then
							S.place(swordCF(p, dir, len))
						end
						prev = p
					end, function()
						S.fly(false)
						hitN += 1
						VFXKit.impact(prev, COS_P, 0.8)
						VFXKit.shockRing(prev, 3.5, if hitN % 2 == 0 then COS_P else COS_V, 0.3, CFrame.Angles(rand() * 3, rand() * 3, 0))
						S.hide()
						task.delay(0.45, function()
							if S.model.Parent then
								S.model:Destroy()
							end
						end)
					end)
				end)
			end)
		end
		task.delay((nP - 1) * gap + emerge + travel + 0.05, function()
			cosmicRupture(token, aimPos(), if final then 11 else 7, final)
		end)
		sfx(LUNGE, goal, 0.6, 1.4)
		sfx(WHOOSH, goal, 0.7, 1.1)
	end
end
