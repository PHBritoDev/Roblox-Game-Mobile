--!nolint
-- Efeitos das habilidades do INFERNO (evo 5 e 6). Modulo separado do EvoAbilitiesFX (limite de 200k por script).
return function(E)
	local FX = E.FX
	local V3, CF, rad, sin, cos, clamp, rand = E.V3, E.CF, E.rad, E.sin, E.cos, E.clamp, E.rand
	local own, ownConn, castOf, casts, cleanup = E.own, E.ownConn, E.castOf, E.casts, E.cleanup
	local part, tw, kill, every, emitter, ns, cs, light = E.part, E.tw, E.kill, E.every, E.emitter, E.ns, E.cs, E.light
	local rootOf, boneCF, bladeEnds, isMe, near, shake, sfx, fovKick = E.rootOf, E.boneCF, E.bladeEnds, E.isMe, E.near, E.shake, E.sfx, E.fovKick
	local SWING, LUNGE, BOOM, HIT, WHOOSH = E.SWING, E.LUNGE, E.BOOM, E.HIT, E.WHOOSH
	local VFXKit, TEX, RunService, TweenService, Workspace, Debris = E.VFXKit, E.TEX, E.RunService, E.TweenService, E.Workspace, E.Debris
	local VOID, VOID_D, BLOOD = E.VOID, E.VOID_D, E.BLOOD
	local folder = E.folder
	local weaponOf = E.weaponOf

	local OBSIDIAN = Color3.fromRGB(16, 8, 16)
	local CRIMSON = Color3.fromRGB(200, 24, 54)
	local SHADOW = Color3.fromRGB(14, 4, 16)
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
		local hit = Workspace:Raycast(pos + V3(0, 8, 0), V3(0, -40, 0), rp)
		return if hit then hit.Position.Y else pos.Y - 2.8
	end

	-- ========== 7) INFERNO — Espinhos Negros (v2) ==========
	-- Referencias: vinhas/espinhos que CRESCEM da raiz ate a ponta atras de uma ponta incandescente e murcham de volta
	-- (packs de nature magic), raizes/veias sombrias se espalhando pelo chao (sketch "Root" inspirado em Berserk),
	-- projetil que gira em voo deixando fumaca e IMAGENS RESIDUAIS de sombra que se dissolvem (packs de afterimage).
	-- Aqui: da ponta da cauda brotam gavinhas negras que se enroscam no ar e endurecem em 5 espinhos CURVOS (como
	-- espinhos de roseira), com nervura e ponta carmesim; a chicotada os dispara girando, deixando tinta e silhuetas de
	-- sombra; no impacto uma moita de espinhos curvos irrompe do chao e raizes negras rastejam a partir do ponto.
	local function wedgeMesh(p)
		local wm = Instance.new("SpecialMesh")
		wm.MeshType = Enum.MeshType.Wedge
		wm.Parent = p
		return p
	end
	-- espinho curvo: segmentos que afinam e dobram progressivamente (gancho), cada um com lamina dupla (2 cunhas) e
	-- miolo; ponta incandescente que lidera o crescimento; 'k' cresce da raiz para a ponta
	-- malha procedural de espinho (EditableMesh): espinha curva em gancho, secao redonda afinando continuamente ate a
	-- ponta; cores por vertice (obsidiana com nervura carmesim no dorso e ponta incandescente). Gerada uma vez.
	local AssetService = game:GetService("AssetService")
	local thornTpl = nil
	task.spawn(function()
		local ok, res = pcall(function()
			local em = AssetService:CreateEditableMesh()
			local RINGS, SIDES, BEND = 12, 10, 0.28
			local X = V3(1, 0, 0)
			local OBS = Color3.fromRGB(20, 8, 18)
			local VEIN = Color3.fromRGB(205, 26, 58)
			local HOT = Color3.fromRGB(255, 70, 95)
			local cache = {}
			local function col(c)
				local k = c:ToHex()
				if not cache[k] then
					cache[k] = em:AddColor(c, 1)
				end
				return cache[k]
			end
			local rings = {}
			local minY, maxY = 0, 0
			for ri = 0, RINGS do
				local t = ri / RINGS
				local P = V3(0, BEND * t * t, -t)
				local T = V3(0, 2 * BEND * t, -1).Unit
				local B = T:Cross(X).Unit
				local r = 0.11 * (1 - t) ^ 1.25 + 0.002
				local ring = {}
				for si = 0, SIDES - 1 do
					local th = si / SIDES * math.pi * 2
					local radial = X * math.cos(th) + B * math.sin(th)
					local pos = P + radial * r
					minY = math.min(minY, pos.Y)
					maxY = math.max(maxY, pos.Y)
					local vein = math.max(0, math.sin(th)) ^ 6 -- faixa no dorso (lado de fora da curva)
					local c = OBS:Lerp(VEIN, vein * 0.9):Lerp(HOT, clamp((t - 0.82) / 0.18, 0, 1) * 0.85)
					ring[si] = { v = em:AddVertex(pos), n = em:AddNormal(radial), c = col(c) }
				end
				rings[ri] = ring
			end
			for ri = 0, RINGS - 1 do
				local A, Bn = rings[ri], rings[ri + 1]
				for si = 0, SIDES - 1 do
					local sj = (si + 1) % SIDES
					local f1 = em:AddTriangle(A[si].v, Bn[si].v, Bn[sj].v)
					em:SetFaceNormals(f1, { A[si].n, Bn[si].n, Bn[sj].n })
					em:SetFaceColors(f1, { A[si].c, Bn[si].c, Bn[sj].c })
					local f2 = em:AddTriangle(A[si].v, Bn[sj].v, A[sj].v)
					em:SetFaceNormals(f2, { A[si].n, Bn[sj].n, A[sj].n })
					em:SetFaceColors(f2, { A[si].c, Bn[sj].c, A[sj].c })
				end
			end
			-- tampa da base
			local cv = em:AddVertex(V3(0, 0, 0))
			local cn = em:AddNormal(V3(0, 0, 1))
			local cc = col(OBS)
			for si = 0, SIDES - 1 do
				local sj = (si + 1) % SIDES
				local f = em:AddTriangle(cv, rings[0][sj].v, rings[0][si].v)
				em:SetFaceNormals(f, { cn, cn, cn })
				em:SetFaceColors(f, { cc, cc, cc })
			end
			local meshObj = em
			local okF, fixed = pcall(function()
				return AssetService:CreateEditableMeshAsync(Content.fromObject(em), { FixedSize = true })
			end)
			if okF and fixed then
				em:Destroy()
				meshObj = fixed
			end
			local mp = AssetService:CreateMeshPartAsync(Content.fromObject(meshObj))
			mp.Anchored = true
			mp.CanCollide = false
			mp.CanQuery = false
			mp.CanTouch = false
			mp.CastShadow = false
			mp.Color = Color3.new(1, 1, 1)
			mp.Material = Enum.Material.SmoothPlastic
			mp.Reflectance = 0.15
			mp.DoubleSided = false
			-- caixa da malha: x [-0.5,0.5], y [minY,maxY], z [-1,0]; centro relativo a raiz
			return { part = mp, size = V3(0.22, maxY - minY, 1), center = V3(0, (minY + maxY) / 2, -0.5), bend = BEND, meshObj = meshObj }
		end)
		if ok and res then
			thornTpl = res
		else
			warn("[FXInferno] malha de espinho indisponivel:", res)
		end
	end)
	-- espinho de malha: mesma API do espinho por segmentos (set(base, dir, k, a, roll), fade, parts, tip)
	local function meshThorn(token, L, W, curl, low)
		local tpl = thornTpl
		local T = { L = L, W = W, parts = {} }
		local mp = own(token, tpl.part:Clone())
		mp.Transparency = 1
		mp.Parent = folder
		table.insert(T.parts, mp)
		local gP, gBB, gImg = VFXKit.billboard("ThornTipGlow", Vector3.zero, W * 1.2, TEX.Glow, CRIMSON, 3)
		own(token, gP)
		table.insert(T.parts, gP)
		local bendK = 0.7 + (curl or 0.5) * 0.6 -- curvatura extra escala o eixo Y da malha
		function T.set(base, dir, k, a, roll)
			local u = dir.Unit
			local s0 = u:Cross(V3(0, 1, 0))
			s0 = if s0.Magnitude > 0.05 then s0.Unit else u:Cross(V3(1, 0, 0)).Unit
			local up0 = s0:Cross(u)
			local len = math.max(0.05, L * k)
			local w = W * (0.4 + 0.6 * k)
			-- escala: X pela largura, Y e Z pelo comprimento (a curva acompanha o tamanho do espinho)
			local sx, sy, sz = w / 0.22, len * bendK, len
			local cf = CFrame.fromMatrix(base, s0, up0, -u) * CFrame.Angles(0, 0, roll or 0)
			mp.Size = V3(0.22 * sx, tpl.size.Y * sy, sz)
			mp.CFrame = cf * CF(0, tpl.center.Y * sy, tpl.center.Z * sz)
			mp.Transparency = 1 - a
			T.tip = (cf * CF(0, tpl.bend * sy, -sz)).Position
			gP.CFrame = CF(T.tip)
			local gl = 1 - clamp((k - 0.8) / 0.2, 0, 1) * 0.75
			gBB.Size = UDim2.fromScale(W * 1.3 * gl, W * 1.3 * gl)
			gImg.ImageTransparency = 1 - a * 0.85 * gl
		end
		function T.fade(dur)
			for _, p in ipairs(T.parts) do
				if p.Parent and p:IsA("BasePart") then
					TweenService:Create(p, TweenInfo.new(dur), { Transparency = 1 }):Play()
				end
				Debris:AddItem(p, dur + 0.05)
			end
			gImg.ImageTransparency = 1
		end
		return T
	end

	local function segThorn(token, L, W, curl, low)
		local T = { L = L, W = W, parts = {}, segs = {} }
		local nS = if low then 4 else 6
		local function mk(props)
			local p = own(token, part(props))
			table.insert(T.parts, p)
			return p
		end
		for i = 1, nS do
			local S = {}
			-- segmentos redondos (cilindros que afinam) e ponta afiada de cunhas: silhueta organica de espinho de roseira
			S.a = mk({ Size = V3(1, 1, 1), Color = OBSIDIAN, Material = Enum.Material.SmoothPlastic, Reflectance = 0.3, Transparency = 1,
				Shape = if i == nS then Enum.PartType.Block else Enum.PartType.Cylinder })
			S.b = mk({ Size = V3(1, 1, 1), Color = OBSIDIAN, Material = Enum.Material.SmoothPlastic, Reflectance = 0.3, Transparency = 1 })
			if i == nS then
				wedgeMesh(S.a)
				wedgeMesh(S.b)
			end
			S.a.Material = Enum.Material.SmoothPlastic
			S.b.Material = Enum.Material.SmoothPlastic
			S.core = mk({ Size = V3(1, 1, 1), Color = Color3.fromRGB(26, 8, 20), Material = Enum.Material.SmoothPlastic, Transparency = 1 })
			S.core.Material = Enum.Material.SmoothPlastic
			S.vein = mk({ Size = V3(1, 1, 1), Color = CRIMSON, Transparency = 1 })
			T.segs[i] = S
		end
		T.glow = mk({ Shape = Enum.PartType.Ball, Size = V3(1, 1, 1), Color = Color3.fromRGB(255, 60, 90), Transparency = 1 })
		T.curl = curl or 0.5
		-- base = raiz; dir = direcao inicial; side = eixo da curvatura; k = crescimento; a = opacidade; roll = giro em voo
		function T.set(base, dir, k, a, roll)
			local u = dir.Unit
			local s0 = u:Cross(V3(0, 1, 0))
			s0 = if s0.Magnitude > 0.05 then s0.Unit else u:Cross(V3(1, 0, 0)).Unit
			local n0 = s0:Cross(u)
			-- giro em torno do proprio eixo
			local rr = roll or 0
			local bend = s0 * math.cos(rr) + n0 * math.sin(rr) -- direcao para onde o gancho dobra
			local p = base
			local cur = u
			local segL = L / nS
			local grow = k * nS
			T.tip = base
			for i, S in ipairs(T.segs) do
				local gk = clamp(grow - (i - 1), 0, 1)
				local w = W * (1 - (i - 1) / nS * 0.85)
				local len = segL * gk
				if gk <= 0 then
					S.a.Transparency, S.b.Transparency, S.core.Transparency, S.vein.Transparency = 1, 1, 1, 1
				else
					local mid = p + cur * (len * 0.5)
					local side = cur:Cross(bend)
					side = if side.Magnitude > 0.05 then side.Unit else s0
					local nr = side:Cross(cur)
					if i == nS then
						-- ultimo segmento: ponta afiada (cunhas com bico)
						S.a.Size = V3(w * 0.2, w * 0.5, len)
						S.b.Size = V3(w * 0.2, w * 0.5, len)
						S.a.CFrame = CFrame.fromMatrix(mid + side * (w * 0.25), -nr, side, -cur)
						S.b.CFrame = CFrame.fromMatrix(mid - side * (w * 0.25), nr, -side, -cur)
					else
						-- cilindro: eixo X ao longo do segmento (um pouco mais longo para emendar sem frestas)
						S.a.Size = V3(len + w * 0.3, w, w)
						S.a.CFrame = CFrame.fromMatrix(mid, cur, nr)
						-- espinho lateral pequeno (farpa) em alguns segmentos
						S.b.Size = if i % 2 == 0 then V3(w * 0.35, w * 0.35, w * 0.9) else V3(0.05, 0.05, 0.05)
						S.b.CFrame = CFrame.lookAt(mid + nr * w * 0.45, mid + nr * w * 1.3 - cur * w * 0.4)
					end
					S.core.Size = V3(w * 0.3, w * 0.3, len * 0.9)
					S.core.CFrame = CFrame.fromMatrix(mid, side, nr, -cur)
					S.vein.Size = V3(w * 0.1, w * 0.1, len * 0.85)
					S.vein.CFrame = CFrame.fromMatrix(mid + nr * (w * 0.48), side, nr, -cur)
					S.a.Transparency = 1 - a
					S.b.Transparency = 1 - a
					S.core.Transparency = 1 - a
					S.vein.Transparency = 1 - a * 0.85
					p = p + cur * len
					T.tip = p
					-- dobra o proximo segmento em direcao ao gancho
					cur = (cur + bend * T.curl * 0.45).Unit
				end
			end
			-- ponta incandescente lidera o crescimento e apaga quando o espinho termina de crescer
			local gl = 1 - clamp((k - 0.85) / 0.15, 0, 1) * 0.7
			T.glow.Size = V3(W, W, W) * 0.45
			T.glow.CFrame = CF(T.tip)
			T.glow.Transparency = 1 - a * gl
		end
		function T.fade(dur)
			for _, p in ipairs(T.parts) do
				if p.Parent then
					TweenService:Create(p, TweenInfo.new(dur), { Transparency = 1 }):Play()
					Debris:AddItem(p, dur + 0.05)
				end
			end
		end
		return T
	end

	local function thorn(token, L, W, curl, low)
		if thornTpl then
			return meshThorn(token, L, W, curl, low)
		end
		return segThorn(token, L, W, curl, low)
	end

	local function tailTip(char)
		local b = boneCF(char, "Tail5") or boneCF(char, "Tail4") or boneCF(char, "Tail3")
		local root = rootOf(char)
		if not root then
			return Vector3.zero
		end
		local p = if b then b.Position else (root.CFrame * CF(0, 3, 3.5)).Position
		local back = -root.CFrame.LookVector
		local rel = p - root.Position
		if rel:Dot(back) < 2.2 then
			p += back * (2.2 - rel:Dot(back))
		end
		return p
	end

	-- gavinha/raiz: Beam escuro e curvo com textura correndo; usado na formacao e nas raizes do impacto
	local function tendril(token, a0, a1, w)
		local bm = Instance.new("Beam")
		bm.Attachment0, bm.Attachment1 = a0, a1
		bm.Texture = TEX.Trail
		bm.TextureMode = Enum.TextureMode.Wrap
		bm.TextureLength = 2
		bm.TextureSpeed = -1.6
		bm.LightEmission = 0.25
		bm.LightInfluence = 0.2
		bm.Brightness = 1.2
		bm.FaceCamera = true
		bm.Segments = 14
		bm.Width0, bm.Width1 = w, w * 0.25
		bm.Color = ColorSequence.new(Color3.fromRGB(10, 2, 10), CRIMSON)
		bm.Transparency = NumberSequence.new(1)
		bm.Parent = a0.Parent
		return own(token, bm)
	end
	local function attAt(token, pos)
		local h = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(pos or Vector3.zero) }))
		local a = Instance.new("Attachment")
		a.Parent = h
		return h, a
	end

	-- impacto: moita de espinhos curvos irrompendo + raizes negras rastejando pelo chao + marca carmesim
	local function bramble(token, g, n, r, low)
		for i = 1, n do
			local ang = i / n * math.pi * 2 + rand() * 0.5
			local out = V3(cos(ang), 0, sin(ang))
			local dir = (out * (0.55 + rand() * 0.35) + V3(0, 1, 0)).Unit
			local base = g + out * (r * (0.15 + rand() * 0.35)) - V3(0, 0.2, 0)
			local T = thorn(token, 2.6 + rand() * 2.4, 0.8 + rand() * 0.35, 0.5 + rand() * 0.5, low)
			local roll = rand() * 6
			every(token, 1.5, function(a, _, t)
				local k = 1 - (1 - clamp((t - i * 0.03) / 0.16, 0, 1)) ^ 3
				local wither = clamp((a - 0.65) / 0.35, 0, 1) -- murcha da ponta para a raiz
				T.set(base, dir, math.max(0.02, k * (1 - wither)), if k <= 0 then 0 else 1, roll)
			end, function()
				for _, p in ipairs(T.parts) do
					p:Destroy()
				end
			end)
		end
		-- raizes negras rastejando a partir do impacto
		local nR = if low then 3 else 6
		for i = 1, nR do
			local ang = i / nR * math.pi * 2 + rand() * 0.4
			local h0, a0 = attAt(token, g + V3(0, 0.15, 0))
			local h1, a1 = attAt(token, g + V3(0, 0.15, 0))
			a0.WorldCFrame = CFrame.fromMatrix(g + V3(0, 0.15, 0), V3(cos(ang + 0.6), 0, sin(ang + 0.6)), V3(0, 1, 0))
			local bm = tendril(token, a0, a1, 0.7)
			bm.FaceCamera = false
			local reach = r * (1.6 + rand() * 0.8)
			every(token, 1.6, function(a, _, t)
				local k = 1 - (1 - clamp(t / 0.35, 0, 1)) ^ 2
				local endP = g + V3(cos(ang), 0, sin(ang)) * reach * k
				local gy2 = gY(endP)
				a1.WorldCFrame = CFrame.fromMatrix(V3(endP.X, gy2 + 0.12, endP.Z), V3(cos(ang - 0.6), 0, sin(ang - 0.6)), V3(0, 1, 0))
				bm.CurveSize0 = reach * 0.35
				bm.CurveSize1 = reach * 0.3
				local fade = clamp((a - 0.6) / 0.4, 0, 1)
				bm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1 + 0.9 * fade), NumberSequenceKeypoint.new(1, 0.4 + 0.6 * fade) })
			end, function()
				h0:Destroy()
				h1:Destroy()
			end)
		end
		local mk, ml = VFXKit.plane("ThornScar", CF(g + V3(0, 0.08, 0)) * CFrame.Angles(0, rand() * 6, 0), Vector2.new(r * 1.8, r * 1.8), TEX.Crack, CRIMSON, 1.1)
		VFXKit.animate(mk, 1.6, function(a)
			for _, img in ipairs(ml) do
				img.ImageTransparency = 0.45 + 0.55 * a
			end
		end)
	end

	FX["ShadowTailSpikes:whip"] = function(d, token)
		local char = d.char
		local c = castOf(token)
		local low = lowQ()
		local n = tonumber(d.n) or 5
		local coil = tonumber(d.coil) or 0.78
		local root = rootOf(char)
		if not root then
			return
		end
		-- aura negra: contorno escuro com borda carmesim, fumaca subindo, gotas de tinta "caindo para cima" e um poco de
		-- sombra no chao com gavinhas rastejando em direcao ao personagem
		local hl = Instance.new("Highlight")
		hl.Adornee = char
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.FillColor = SHADOW
		hl.OutlineColor = CRIMSON
		hl.FillTransparency = 1
		hl.OutlineTransparency = 1
		hl.Parent = char
		own(token, hl)
		local aura = own(token, emitter(root, {
			Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(24, 6, 22), Color3.fromRGB(4, 0, 6)), Size = ns(2.2, 4.5), Transparency = ns(0.35, 1),
			Lifetime = NumberRange.new(0.6, 1.0), Rate = 0, Speed = NumberRange.new(1, 3), Acceleration = V3(0, 6, 0), LightEmission = 0,
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60), Shape = Enum.ParticleEmitterShape.Box,
		}))
		local ink = own(token, emitter(root, {
			Texture = TEX.Glow, Color = ColorSequence.new(Color3.fromRGB(30, 4, 18)), Size = ns(0.45, 0.1), Transparency = ns(0.1, 1), LightEmission = 0,
			Lifetime = NumberRange.new(0.7, 1.1), Rate = 0, Speed = NumberRange.new(0.5, 1.5), Acceleration = V3(0, 7, 0), Shape = Enum.ParticleEmitterShape.Box,
		}))
		local g = V3(root.Position.X, gY(root.Position, char), root.Position.Z)
		local pool, pl = VFXKit.plane("ShadowPool", CF(g + V3(0, 0.1, 0)), Vector2.new(4, 4), TEX.Glow, Color3.fromRGB(10, 0, 8), 0.6)
		own(token, pool)
		local circ, cl = VFXKit.plane("ShadowCircle", CF(g + V3(0, 0.12, 0)), Vector2.new(4, 4), TEX.Ring, CRIMSON, 1.4)
		own(token, circ)
		-- gavinhas que brotam da ponta da cauda e viram os espinhos
		local spikes = {}
		local tipH, tipA = attAt(token, tailTip(char))
		for i = 1, n do
			local sh, sa = attAt(token, tailTip(char))
			local bm = tendril(token, tipA, sa, 0.55)
			spikes[i] = { T = thorn(token, 5.2, 1.1, 0.9, low), off = (i - (n + 1) / 2), h = sh, att = sa, bm = bm, roll = rand() * 6 }
		end
		c.data.spikes = spikes
		local function slotOf(i, t)
			local rp = rootOf(char)
			local tip = tailTip(char)
			local look = if rp then rp.CFrame.LookVector else V3(0, 0, -1)
			local side = look:Cross(V3(0, 1, 0)).Unit
			local S = spikes[i]
			local up = V3(0, 1, 0)
			local ang = S.off * 0.42
			local center = tip + up * 3.2
			local pos = center + (side * math.sin(ang) + up * math.cos(ang)) * 3.6 + V3(0, sin(t * 3 + i) * 0.15, 0)
			return pos, look, tip
		end
		sfx(WHOOSH, root.Position, 0.5, 0.4)
		task.delay(coil * 0.45, function()
			if casts[token] then
				sfx(WHOOSH, root.Position, 0.45, 0.55)
			end
		end)
		every(token, coil + 0.6, function(_, _, t)
			local a = clamp(t / coil, 0, 1)
			hl.FillTransparency = 1 - 0.45 * a
			hl.OutlineTransparency = 1 - 0.9 * a
			aura.Rate = (if low then 8 else 20) * a
			ink.Rate = (if low then 6 else 16) * a
			local rp = rootOf(char)
			local gg = if rp then V3(rp.Position.X, g.Y, rp.Position.Z) else g
			local s = 5 + 13 * a
			pool.Size = V3(s * 1.3, 0.05, s * 1.3)
			pool.CFrame = CF(gg + V3(0, 0.1, 0))
			for _, img in ipairs(pl) do
				img.ImageTransparency = 0.6 - 0.3 * a
			end
			circ.Size = V3(s, 0.05, s)
			circ.CFrame = CF(gg + V3(0, 0.12, 0)) * CFrame.Angles(0, -t * 1.5, 0)
			for _, img in ipairs(cl) do
				img.ImageTransparency = 0.9 - 0.45 * a
			end
			local tip0 = tailTip(char)
			tipA.WorldPosition = tip0
			for i, S in ipairs(spikes) do
				if not S.fired then
					local pos, look = slotOf(i, t)
					-- a gavinha chega primeiro; o espinho cresce da raiz para a ponta atras dela
					local reach = clamp((t - (i - 1) * 0.06) / 0.25, 0, 1)
					local k = clamp((t - 0.22 - (i - 1) * 0.07) / 0.35, 0, 1)
					local e = 1 - (1 - k) ^ 2
					S.att.WorldPosition = tip0:Lerp(pos, reach)
					S.bm.CurveSize0 = 3 * sin(t * 5 + i)
					S.bm.CurveSize1 = -2.5 * cos(t * 4 + i)
					local tv = if reach <= 0 then 1 else clamp(0.15 + 0.85 * (k - 0.6) / 0.4, 0.15, 1)
					S.bm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, tv), NumberSequenceKeypoint.new(1, math.min(1, tv + 0.2)) })
					local dir = (look + V3(0, -0.15, 0)).Unit
					S.T.set(pos - dir * (S.T.L * 0.5), dir, math.max(0.02, e), if k <= 0 then 0 else 1, S.roll)
					S.pos, S.dir = pos, dir
				end
			end
		end)
		if isMe(d) then
			fovKick(-4, coil * 0.8, 0.1, 0.3)
		end
	end

	FX["ShadowTailSpikes:spikes"] = function(d, token)
		local c = castOf(token)
		local char = d.char
		local travel = tonumber(d.travel) or 0.35
		local low = lowQ()
		local spikes = c.data.spikes or {}
		c.keep = true -- espinhos cravados, moitas e raizes duram alem da trava
		task.delay(travel + 2.6, function()
			cleanup(token)
		end)
		sfx(SWING, (rootOf(char) or { Position = Vector3.zero }).Position, 0.7, 0.55)
		for i, g in ipairs(d.goals or {}) do
			local S = spikes[i]
			if not S then
				S = { T = thorn(token, 6.5, 1.45, 0.45, low), roll = 0 }
				local tip = tailTip(char)
				S.pos, S.dir = tip + V3(0, 2, 0), (g - tip).Unit
			end
			task.delay((i - 1) * 0.05, function()
				if not casts[token] then
					return
				end
				S.fired = true
				if S.bm then
					S.bm.Transparency = NumberSequence.new(1)
				end
				local from = S.pos
				local side = V3(rand() * 2 - 1, rand() * 0.8, rand() * 2 - 1) * 4
				local host = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(from) }))
				local a0 = Instance.new("Attachment")
				a0.Position = V3(0, 0.5, 0)
				a0.Parent = host
				local a1 = Instance.new("Attachment")
				a1.Position = V3(0, -0.5, 0)
				a1.Parent = host
				local tr = Instance.new("Trail")
				tr.Attachment0, tr.Attachment1 = a0, a1
				tr.Texture = TEX.Trail
				tr.LightEmission = 0.4
				tr.Brightness = 1.5
				tr.Lifetime = 0.22
				tr.FaceCamera = true
				tr.Color = ColorSequence.new(CRIMSON, SHADOW)
				tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
				tr.Parent = host
				local vapor = emitter(host, {
					Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(22, 6, 20)), Size = ns(1, 2.6), Transparency = ns(0.3, 1),
					Lifetime = NumberRange.new(0.3, 0.5), Rate = if low then 15 else 35, Speed = NumberRange.new(0, 1), LightEmission = 0,
					Rotation = NumberRange.new(0, 360),
				})
				local prev = from
				local ghostAcc = 0
				every(token, travel, function(a, dt, t)
					local e = a * a * (3 - 2 * a)
					local p = from:Lerp(g, e) + side * sin(a * math.pi) * (1 - a)
					local dv = p - prev
					prev = p
					local dir = if dv.Magnitude > 1e-3 then dv.Unit else S.dir
					local roll = S.roll + t * 22 -- gira em torno do proprio eixo
					S.T.set(p - dir * S.T.L, dir, 1, 1, roll)
					host.CFrame = CF(p)
					-- silhuetas de sombra deixadas para tras (imagens residuais que se dissolvem)
					ghostAcc += dt
					if not low and ghostAcc > 0.045 then
						ghostAcc = 0
						local gp = VFXKit.part("ThornGhost", V3(S.T.W * 0.5, S.T.W * 0.18, S.T.L * 0.9), CFrame.lookAt(p - dir * (S.T.L * 0.5), p) * CFrame.Angles(0, 0, roll))
						gp.Material = Enum.Material.Neon
						gp.Color = Color3.fromRGB(70, 6, 30)
						gp.Transparency = 0.45
						gp.Parent = VFXKit.folder()
						VFXKit.animate(gp, 0.22, function(k)
							gp.Transparency = 0.45 + 0.55 * k
							gp.Size = V3(S.T.W * 0.5 * (1 - k * 0.6), S.T.W * 0.18, S.T.L * 0.9)
						end)
					end
				end, function()
					vapor.Enabled = false
					local gg = V3(g.X, gY(g), g.Z)
					bramble(token, gg, if low then 3 else 6, 4, low)
					VFXKit.impact(g, CRIMSON, 0.9)
					VFXKit.emit("Smoke", g, if low then 2 else 5, SHADOW)
					VFXKit.shockRing(gg + V3(0, 0.3, 0), 6, CRIMSON, 0.3)
					shake(g, 0.25)
					sfx(HIT, g, 0.5, 0.7 + i * 0.05)
					task.delay(0.55, function()
						S.T.fade(0.3)
						VFXKit.emit("Smoke", g, 3, SHADOW)
					end)
				end)
			end)
		end
		sfx(WHOOSH, tailTip(char), 0.7, 1.1)
	end

	-- ========== 8) INFERNO — Amplificacao Sombria (machado 3x) ==========
	-- Referencias: auras de arma em camadas (efeito "sustentado" + rastro de golpe mais forte quando a arma se move rapido
	-- + efeito no acerto), rastros estilizados com fumaca + cor base + cor extra + cabeca + particulas; leitura limpa
	-- (aura discreta no corpo para nao poluir as animacoes). Aqui: o machado erguido SUGA um vortice de fumaca negra,
	-- explode em tamanho (3x, a partir do punho) com uma onda escura, e passa a carregar chamas negro-carmesim, fumaca
	-- densa escorrendo da lamina, fitas sombrias orbitando a cabeca do machado, faiscas carmesim e rastro escuro nos golpes.
	local function darkZap(a, b, w, life)
		if not VFXKit.budgetOk(a) then
			return
		end
		local holder = Instance.new("Folder")
		holder.Parent = VFXKit.folder()
		local segs = 4
		local ax = b - a
		local n = ax:Cross(V3(0, 1, 0))
		n = if n.Magnitude > 0.01 then n.Unit else V3(1, 0, 0)
		local m = ax:Cross(n).Unit
		local prev = a
		local parts = {}
		for i = 1, segs do
			local k = i / segs
			local p = if i == segs then b else a:Lerp(b, k) + (n * (rand() * 2 - 1) + m * (rand() * 2 - 1)) * ax.Magnitude * 0.18
			local seg = VFXKit.part("DarkZap", V3(w, w, (p - prev).Magnitude + w), CFrame.lookAt((prev + p) / 2, p))
			seg.Material = Enum.Material.Neon
			seg.Color = CRIMSON
			seg.Parent = holder
			table.insert(parts, seg)
			prev = p
		end
		VFXKit.animate(holder, life, function(t)
			for _, s in ipairs(parts) do
				s.Transparency = t
			end
		end)
	end

	FX["DemonWeaponEmpower:empower"] = function(d, token)
		local char = d.char
		local dur = tonumber(d.dur) or 10
		local infuse = tonumber(d.infuse) or 0.55
		local root = rootOf(char)
		if not root then
			return
		end
		local low = lowQ()
		local c = castOf(token)
		c.keep = true -- o efeito dura alem da trava da habilidade
		local g = V3(root.Position.X, gY(root.Position, char), root.Position.Z)
		-- 1) chamado: circulo sombrio no chao e fumaca negra sendo sugada em espiral ate a cabeca do machado
		local circ, cl = VFXKit.plane("EmpowerCircle", CF(g + V3(0, 0.1, 0)), Vector2.new(4, 4), TEX.Ring, CRIMSON, 1.5)
		own(token, circ)
		local swirl = {}
		for i = 1, (if low then 6 else 12) do
			swirl[i] = { a0 = i / (if low then 6 else 12) * math.pi * 2, r0 = 7 + rand() * 4, h0 = rand() * 2 }
		end
		sfx(WHOOSH, root.Position, 0.6, 0.4)
		local sAcc = 0
		every(token, infuse + 0.4, function(_, dt, t)
			local a = clamp(t / infuse, 0, 1)
			local _, tip = bladeEnds(char)
			local s = 6 + 12 * a
			circ.Size = V3(s, 0.05, s)
			circ.CFrame = CF(g + V3(0, 0.1, 0)) * CFrame.Angles(0, -t * 2, 0)
			for _, img in ipairs(cl) do
				img.ImageTransparency = if t < infuse then 0.9 - 0.5 * a else 0.4 + (t - infuse) * 1.5
			end
			sAcc += dt
			if t < infuse and sAcc > 0.04 then
				sAcc = 0
				local S = swirl[rand(1, #swirl)]
				local ang = S.a0 + t * 6
				local r = S.r0 * (1 - a)
				VFXKit.emit("Smoke", tip:Lerp(g + V3(cos(ang) * r, S.h0, sin(ang) * r), 1 - a * 0.8), 1, SHADOW)
			end
		end)
		-- 2) infusao: o machado cresce (o servidor publica WeaponScale agora) com uma onda de energia escura
		task.delay(infuse, function()
			if not casts[token] then
				return
			end
			local rp = rootOf(char)
			local p = rp and rp.Position or root.Position
			local _, tip = bladeEnds(char)
			VFXKit.impact(tip, CRIMSON, 1.6)
			VFXKit.shockRing(g + V3(0, 0.3, 0), 18, SHADOW, 0.55)
			VFXKit.shockRing(p, 12, CRIMSON, 0.4, CFrame.Angles(math.pi / 2, 0, 0))
			VFXKit.emit("Smoke", p, if low then 8 else 16, SHADOW)
			for _ = 1, (if low then 2 else 4) do
				darkZap(tip, tip + V3(rand() * 2 - 1, rand() * 1.5, rand() * 2 - 1).Unit * (4 + rand() * 4), 0.18, 0.14)
			end
			shake(p, 0.9)
			sfx(BOOM, p, 0.7, 0.45)
			if isMe(d) then
				VFXKit.screenFlash(CRIMSON, 0.15, 0.2)
			end
		end)
		-- 3) aura sustentada na arma real (segue o machado ampliado)
		local host = own(token, part({ Transparency = 1, Size = V3(1, 1, 1), CFrame = root.CFrame }))
		local smoke = emitter(host, {
			Texture = TEX.Smoke, Color = cs(Color3.fromRGB(12, 2, 10), Color3.fromRGB(36, 4, 18)), LightEmission = 0, Size = ns(1.5, 4), Transparency = ns(0.3, 1),
			Lifetime = NumberRange.new(0.6, 1.0), Rate = 0, Speed = NumberRange.new(0.5, 2), Acceleration = V3(0, 4, 0), Shape = Enum.ParticleEmitterShape.Box,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, RotSpeed = NumberRange.new(-60, 60), Rotation = NumberRange.new(0, 360),
		})
		local flames = emitter(host, {
			Texture = TEX.AuraFlame, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.Loop,
			FlipbookFramerate = NumberRange.new(22, 30), Color = cs(CRIMSON, Color3.fromRGB(30, 0, 14)), Size = ns(1.4, 2.2, 0), Transparency = ns(0.25, 0.55, 1),
			Lifetime = NumberRange.new(0.25, 0.45), Rate = 0, Speed = NumberRange.new(1, 3), Acceleration = V3(0, 7, 0), Shape = Enum.ParticleEmitterShape.Box,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, Brightness = 2,
		})
		local drip = emitter(host, {
			Texture = TEX.Smoke, Color = cs(Color3.fromRGB(6, 0, 6)), LightEmission = 0, Size = ns(0.8, 2), Transparency = ns(0.35, 1),
			Lifetime = NumberRange.new(0.8, 1.2), Rate = 0, Speed = NumberRange.new(0, 0.5), Acceleration = V3(0, -6, 0), Shape = Enum.ParticleEmitterShape.Box,
		})
		local embers = emitter(host, {
			Texture = TEX.Spark or TEX.Glow, Color = cs(Color3.fromRGB(255, 70, 90), CRIMSON), Size = ns(0.35, 0), Lifetime = NumberRange.new(0.4, 0.8),
			Rate = 0, Speed = NumberRange.new(3, 7), SpreadAngle = Vector2.new(180, 180), Brightness = 3, Shape = Enum.ParticleEmitterShape.Box,
		})
		-- fitas sombrias orbitando a cabeca do machado
		local ribbons = {}
		for i = 1, (if low then 1 else 2) do
			local rh = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = root.CFrame }))
			local a0 = Instance.new("Attachment")
			a0.Position = V3(0, 0.35, 0)
			a0.Parent = rh
			local a1 = Instance.new("Attachment")
			a1.Position = V3(0, -0.35, 0)
			a1.Parent = rh
			local tr = Instance.new("Trail")
			tr.Attachment0, tr.Attachment1 = a0, a1
			tr.Texture = TEX.Trail
			tr.LightEmission = 0.5
			tr.Brightness = 1.6
			tr.Lifetime = 0.4
			tr.FaceCamera = true
			tr.Color = ColorSequence.new(CRIMSON, SHADOW)
			tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
			tr.Parent = rh
			ribbons[i] = { p = rh, off = i * math.pi }
		end
		local hl, swingTr
		local zapAcc = 0
		every(token, dur, function(a, dt, t)
			if t > 1.2 and char:GetAttribute("WeaponScale") == nil then
				cleanup(token, true)
				return
			end
			local on = clamp((t - infuse) / 0.4, 0, 1) * (1 - clamp((a - 0.93) / 0.07, 0, 1))
			local w = weaponOf(char, 1)
			if w then
				host.CFrame = w.CFrame
				host.Size = w.Size
				local base, tip = bladeEnds(char)
				if not hl and on > 0 then
					hl = own(token, Instance.new("Highlight"))
					hl.FillColor = Color3.fromRGB(20, 0, 10)
					hl.OutlineColor = CRIMSON
					hl.DepthMode = Enum.HighlightDepthMode.Occluded
					hl.Adornee = w
					hl.Parent = folder
					-- rastro escuro nos golpes: so aparece quando a arma se move rapido (Trail)
					local b0 = w:FindFirstChild("BladeBase")
					local b1 = w:FindFirstChild("BladeTip")
					if b0 and b1 then
						swingTr = Instance.new("Trail")
						swingTr.Attachment0, swingTr.Attachment1 = b0, b1
						swingTr.Texture = TEX.Trail
						swingTr.LightEmission = 0.3
						swingTr.Brightness = 1.5
						swingTr.Lifetime = 0.28
						swingTr.MinLength = 0.4
						swingTr.Color = ColorSequence.new(CRIMSON, SHADOW)
						swingTr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
						swingTr.Parent = w
						own(token, swingTr)
					end
				end
				if hl then
					hl.FillTransparency = 1 - 0.45 * on
					hl.OutlineTransparency = 1 - 0.9 * on * (0.8 + 0.2 * sin(t * 8))
				end
				for _, R in ipairs(ribbons) do
					local ang = R.off + t * 7
					local hd = tip - (tip - base) * 0.15
					local axis = (tip - base).Unit
					local s1 = axis:Cross(V3(0, 1, 0))
					s1 = if s1.Magnitude > 0.05 then s1.Unit else V3(1, 0, 0)
					local s2 = axis:Cross(s1).Unit
					R.p.CFrame = CF(hd + (s1 * cos(ang) + s2 * sin(ang)) * (2.2 + 0.5 * sin(t * 3 + R.off)) * on + axis * sin(t * 2 + R.off) * 1.5)
				end
				zapAcc += dt
				if on > 0.5 and not low and zapAcc > 0.35 + rand() * 0.4 then
					zapAcc = 0
					local q = base:Lerp(tip, 0.4 + rand() * 0.6)
					darkZap(q, q + V3(rand() * 2 - 1, rand() * 2 - 0.5, rand() * 2 - 1).Unit * (2 + rand() * 2.5), 0.1, 0.1)
				end
			end
			smoke.Rate = (if low then 14 else 34) * on
			flames.Rate = (if low then 10 else 26) * on
			drip.Rate = (if low then 3 else 8) * on
			embers.Rate = (if low then 3 else 7) * on
		end, function()
			smoke.Enabled = false
			flames.Enabled = false
			drip.Enabled = false
			embers.Enabled = false
			if hl then
				hl:Destroy()
			end
			local rp = rootOf(char)
			if rp then
				VFXKit.emit("Smoke", rp.Position + V3(0, 2, 0), if low then 4 else 8, SHADOW)
			end
			task.delay(0.8, function()
				cleanup(token)
			end)
		end)
	end

	-- ========== 9) INFERNO — Fenda do Abismo ==========
	-- Referencias: rifts com estados rasgar/abrir/instavel/fechar (packs de portal e rift), rachaduras de borda com
	-- distorcao, o rasgo como uma EROSAO que se espalha (breakdown de The Irregulars), a ideia de "vislumbrar outro mundo"
	-- pela fenda; maos colossais com a escala/presenca do Anti-Spiral, mas com identidade propria: maos esqueleticas de
	-- vazio violeta, com linhas geometricas ciano, contorno brilhante e estrelas dentro delas.
	local VOIDC = Color3.fromRGB(10, 4, 24)
	local RIFT_EDGE = Color3.fromRGB(235, 215, 255)
	local RIFT_GLOW = Color3.fromRGB(150, 80, 255)
	local LINE_C = Color3.fromRGB(90, 225, 255)

	-- fenda: plano XY do 'cf' (LookVector = normal voltada ao conjurador); w = meia largura, h = meia altura
	local function makeRift(token, low)
		local R = { w = 0, h = 0, a = 0, cf = CFrame.identity, t = 0 }
		local nStrip = if low then 12 else 24
		R.strips = {}
		for i = 1, nStrip do
			R.strips[i] = own(token, part({ Size = V3(1, 1, 0.1), Color = VOIDC, Transparency = 1 }))
		end
		-- galaxia (disco espiral girando), nebulosa e estrelas
		R.galaxy, R.galL = VFXKit.plane("RiftGalaxy", CFrame.identity, Vector2.new(2, 2), TEX.Ring, Color3.fromRGB(170, 110, 255), 1.6)
		own(token, R.galaxy)
		R.nebP, R.nebBB, R.nebImg = VFXKit.billboard("RiftNebula", Vector3.zero, 3, TEX.Glow, Color3.fromRGB(80, 40, 200), 1.6)
		own(token, R.nebP)
		R.coreP, R.coreBB, R.coreImg = VFXKit.billboard("RiftCore", Vector3.zero, 1, TEX.Glow, Color3.fromRGB(200, 240, 255), 2.4)
		own(token, R.coreP)
		R.starHost = own(token, part({ Size = V3(1, 1, 0.1), Transparency = 1 }))
		R.stars = own(token, emitter(R.starHost, {
			Texture = TEX.Glow, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 220, 255)), Size = ns(0.22, 0.05),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(1, 2), Rate = 0, Speed = NumberRange.new(0, 0.3), LightEmission = 1, Brightness = 3,
			Shape = Enum.ParticleEmitterShape.Box,
		}))
		-- bordas rachadas: polilinha serrilhada nos dois lados (nucleo claro + brilho violeta)
		R.edges = {}
		local nE = if low then 5 else 8
		for sd = -1, 1, 2 do
			for i = 1, nE do
				table.insert(R.edges, {
					sd = sd, i = i, n = nE, jit = (rand() - 0.5) * 0.35,
					core = own(token, part({ Size = V3(0.16, 0.16, 1), Color = RIFT_EDGE, Transparency = 1 })),
					glow = own(token, part({ Size = V3(0.6, 0.6, 1), Color = RIFT_GLOW, Transparency = 1 })),
				})
			end
		end
		R.light = light(R.starHost, RIFT_GLOW, 20, 0)
		-- ponto da borda: y em [-1,1]
		function R.edgePoint(sd, y)
			local x = math.sqrt(math.max(0, 1 - y * y))
			return (R.cf * CF(sd * R.w * x, R.h * y, 0)).Position
		end
		function R.update(t, dt)
			R.t = t
			local cf, w, h, a = R.cf, R.w, R.h, R.a
			for i, s in ipairs(R.strips) do
				local x = (i - 0.5) / nStrip * 2 - 1
				local sh = h * math.sqrt(math.max(0, 1 - x * x)) * (0.92 + 0.08 * sin(t * 9 + i))
				s.Size = V3(math.max(0.05, 2 * w / nStrip + 0.05), math.max(0.05, 2 * sh), 0.1)
				s.CFrame = cf * CF(x * w, 0, -0.05)
				s.Transparency = if w < 0.02 then 1 else 1 - a * 0.97
			end
			local gs = math.min(w * 1.5, h * 1.2)
			R.galaxy.Size = V3(math.max(0.05, gs), 0.05, math.max(0.05, gs))
			R.galaxy.CFrame = cf * CF(0, 0, -0.12) * CFrame.Angles(math.pi / 2, 0, 0) * CFrame.Angles(0, t * 0.6, 0)
			for _, img in ipairs(R.galL) do
				img.ImageTransparency = 1 - a * 0.8
			end
			R.nebP.CFrame = cf * CF(0, 0, -0.18)
			R.nebBB.Size = UDim2.fromScale(math.max(0.05, w * 1.6), math.max(0.05, h * 1.2))
			R.nebImg.ImageTransparency = 1 - a * 0.75
			R.coreP.CFrame = cf * CF(0, 0, -0.22)
			R.coreBB.Size = UDim2.fromScale(math.max(0.05, w * 0.5), math.max(0.05, w * 0.5))
			R.coreImg.ImageTransparency = 1 - a * 0.7
			R.starHost.Size = V3(math.max(0.1, w * 1.1), math.max(0.1, h * 1.3), 0.1)
			R.starHost.CFrame = cf * CF(0, 0, -0.3)
			R.stars.Rate = (if low then 18 else 45) * a * math.min(1, w / 2)
			R.light.Brightness = 3 * a
			R.light.Range = 12 + h * 2
			for _, E in ipairs(R.edges) do
				local y0 = (E.i - 1) / E.n * 2 - 1
				local y1 = E.i / E.n * 2 - 1
				local p0 = R.edgePoint(E.sd, y0) + cf.RightVector * E.sd * E.jit * math.min(1, w)
				local p1 = R.edgePoint(E.sd, y1) + cf.RightVector * E.sd * (E.jit * -0.6) * math.min(1, w)
				local len = (p1 - p0).Magnitude + 0.1
				local mcf = CFrame.lookAt((p0 + p1) / 2, p1)
				E.core.Size = V3(0.16, 0.16, len)
				E.core.CFrame = mcf
				E.glow.Size = V3(0.6, 0.6, len)
				E.glow.CFrame = mcf
				local fl = 0.85 + 0.15 * sin(t * 23 + E.i * 2)
				E.core.Transparency = if h < 0.05 then 1 else 1 - a * fl
				E.glow.Transparency = if h < 0.05 then 1 else 1 - a * 0.45 * fl
			end
		end
		-- lascas de realidade se soltando da borda (vidro escuro que cai girando)
		function R.shard(sd)
			local y = rand() * 1.6 - 0.8
			local p = R.edgePoint(sd, y)
			local sp = VFXKit.part("RealityShard", V3(0.15, 0.6 + rand() * 0.8, 0.5 + rand() * 0.6), CF(p))
			sp.Material = Enum.Material.Glass
			sp.Color = Color3.fromRGB(60, 40, 120)
			sp.Transparency = 0.2
			sp.Parent = VFXKit.folder()
			local wm = Instance.new("SpecialMesh")
			wm.MeshType = Enum.MeshType.Wedge
			wm.Parent = sp
			local v = R.cf.LookVector * (3 + rand() * 4) + R.cf.RightVector * sd * (3 + rand() * 3) + V3(0, 2, 0)
			local spin = V3(rand() * 8, rand() * 8, rand() * 8)
			local t0 = os.clock()
			VFXKit.animate(sp, 1.0, function(k)
				local tt = os.clock() - t0
				sp.CFrame = CF(p + v * tt + V3(0, -20 * tt * tt, 0)) * CFrame.Angles(spin.X * tt, spin.Y * tt, spin.Z * tt)
				sp.Transparency = 0.2 + 0.8 * k
			end)
		end
		return R
	end

	local FINGERS = {
		{ x = 1.35, len = { 2.2, 1.6, 1.25 }, spread = 0.14 },
		{ x = 0.45, len = { 2.5, 1.8, 1.4 }, spread = 0.04 },
		{ x = -0.45, len = { 2.35, 1.7, 1.3 }, spread = -0.05 },
		{ x = -1.3, len = { 1.9, 1.35, 1.05 }, spread = -0.16 },
	}
	local HAND_VOID = Color3.fromRGB(6, 8, 26)
	-- MAO V3: malha UNICA deformada a cada quadro (EditableMesh). Dedos longos e afilados (silhueta das maos do Anti-Spiral:
	-- esguias, lisas, elegantes), que dobram de forma CONTINUA ao longo do comprimento (sem falanges rigidas) e ondulam
	-- como algo vivo. Palma em "loft" de elipses. Criadas sob demanda (uma por lado) e reaproveitadas entre usos.
	local HM_RINGS, HM_SIDES = 12, 8
	local handMeshes = {} -- [sd] = { part, em, tubes, ... , busy }
	local function buildHandMesh(sd, s)
		local em
		local okE = pcall(function()
			em = AssetService:CreateEditableMesh({ FixedSize = true })
		end)
		if not okE or not em then
			em = AssetService:CreateEditableMesh()
		end
		local M = { em = em, tubes = {}, s = s, sd = sd, off = V3(0, 0, 5.4 * s) }
		-- tubos: 4 dedos + polegar; base e direcao no espaco da mao (punho na origem, dedos para -Z, dorso +Y)
		local Lp = 4.0 * s
		local defs = {
			{ x = 1.25, len = 6.0, r = 0.36, yaw = 0.10 },
			{ x = 0.42, len = 6.8, r = 0.38, yaw = 0.03 },
			{ x = -0.42, len = 6.4, r = 0.37, yaw = -0.04 },
			{ x = -1.22, len = 5.1, r = 0.32, yaw = -0.12 },
		}
		for i, D in ipairs(defs) do
			M.tubes[i] = { base = V3(D.x * s * sd, 0, -Lp), yaw = D.yaw * sd, len = D.len * s, r = D.r * s, thumb = false, rings = {}, tip = nil }
		end
		M.tubes[5] = { base = V3(1.55 * s * sd, -0.15 * s, -1.2 * s), yaw = 0.75 * sd, len = 4.2 * s, r = 0.42 * s, thumb = true, rings = {}, tip = nil }
		for _, T in ipairs(M.tubes) do
			for ri = 0, HM_RINGS do
				local ring = {}
				for si = 0, HM_SIDES - 1 do
					ring[si] = em:AddVertex(Vector3.zero)
				end
				T.rings[ri] = ring
			end
			T.tip = em:AddVertex(Vector3.zero)
			for ri = 0, HM_RINGS - 1 do
				for si = 0, HM_SIDES - 1 do
					local sj = (si + 1) % HM_SIDES
					em:AddTriangle(T.rings[ri][si], T.rings[ri + 1][si], T.rings[ri + 1][sj])
					em:AddTriangle(T.rings[ri][si], T.rings[ri + 1][sj], T.rings[ri][sj])
				end
			end
			for si = 0, HM_SIDES - 1 do
				local sj = (si + 1) % HM_SIDES
				em:AddTriangle(T.rings[HM_RINGS][si], T.tip, T.rings[HM_RINGS][sj])
			end
		end
		-- palma: loft de elipses do punho ate os nos dos dedos (estatica)
		local PS, PSides = 6, 12
		local palm = {}
		for zi = 0, PS do
			local k = zi / PS
			local z = -Lp * k
			local w = (1.15 + 0.85 * math.sin(k * math.pi * 0.6)) * s
			local th = (0.55 - 0.12 * k) * s
			local ring = {}
			for si = 0, PSides - 1 do
				local a = si / PSides * math.pi * 2
				ring[si] = em:AddVertex(V3(math.cos(a) * w, math.sin(a) * th, z) + M.off)
			end
			palm[zi] = ring
		end
		for zi = 0, PS - 1 do
			for si = 0, PSides - 1 do
				local sj = (si + 1) % PSides
				em:AddTriangle(palm[zi][si], palm[zi + 1][si], palm[zi + 1][sj])
				em:AddTriangle(palm[zi][si], palm[zi + 1][sj], palm[zi][sj])
			end
		end
		M.palm = palm
		M.palmSides = PSides
		return M
	end
	-- recalcula os dedos: curl (0 aberto .. 1 fechado), tempo t (ondulacao), spread
	local function poseHandMesh(M, curl, t, spread)
		local em, s = M.em, M.s
		for ti, T in ipairs(M.tubes) do
			local cfm = CFrame.new(T.base) * CFrame.Angles(0, -(T.yaw * (1 + (spread or 0))), 0)
			if T.thumb then
				cfm = cfm * CFrame.Angles(0, 0, -0.5 * M.sd)
			end
			local segL = T.len / HM_RINGS
			local prevA = 0
			for ri = 0, HM_RINGS do
				local u = ri / HM_RINGS
				-- dobra continua: concentrada perto da base e no meio, com onda viva percorrendo o dedo
				local c = clamp(curl + 0.12 * math.sin(t * 2.6 + ti * 1.3 - u * 3.2), 0, 1)
				local total = c * (if T.thumb then 1.6 else 2.7)
				local a = total * (u * 0.65 + 0.35 * u * u) + 0.08 * math.sin(t * 3.1 + ti - u * 5)
				if ri > 0 then
					cfm = cfm * CFrame.new(0, 0, -segL) * CFrame.Angles(-(a - prevA), 0, 0)
				end
				prevA = a
				local r = T.r * (1 - 0.72 * u) * (1 + 0.07 * math.exp(-((u - 0.33) / 0.06) ^ 2) + 0.06 * math.exp(-((u - 0.62) / 0.06) ^ 2))
				local ring = T.rings[ri]
				for si = 0, HM_SIDES - 1 do
					local ang = si / HM_SIDES * math.pi * 2
					em:SetPosition(ring[si], (cfm * CFrame.new(math.cos(ang) * r, math.sin(ang) * r * 0.85, 0)).Position + M.off)
				end
			end
			em:SetPosition(T.tip, (cfm * CFrame.new(0, -0.05 * s, -T.r * 1.6)).Position + M.off)
		end
	end
	-- obtem (ou cria) a malha de um lado; nil se ainda nao estiver pronta (usa a mao por segmentos)
	local function acquireHandMesh(sd, s)
		local M = handMeshes[sd]
		if M == "building" then
			return nil
		end
		if M and not M.busy and M.s == s then
			M.busy = true
			return M
		end
		if M then
			return nil
		end
		handMeshes[sd] = "building"
		task.spawn(function()
			local ok, res = pcall(function()
				local mm = buildHandMesh(sd, s)
				poseHandMesh(mm, 0, 0, 0)
				local mp = AssetService:CreateMeshPartAsync(Content.fromObject(mm.em))
				mp.Anchored = true
				mp.CanCollide = false
				mp.CanQuery = false
				mp.CanTouch = false
				mp.CastShadow = false
				mp.Material = Enum.Material.SmoothPlastic
				mp.Color = HAND_VOID
				mp.DoubleSided = true
				mm.part = mp
				mm.size0 = mp.Size
				return mm
			end)
			handMeshes[sd] = if ok then res else nil
			if not ok then
				warn("[FXInferno] malha da mao indisponivel:", res)
			end
		end)
		return nil
	end
	-- pre-aquece as duas malhas ao carregar (para a primeira fenda ja usar a mao nova)
	task.delay(6, function()
		acquireHandMesh(1, 1.9)
		acquireHandMesh(-1, 1.9)
	end)

	local makeHandSeg -- definida abaixo (mao por segmentos, plano B)
	local function makeHand(token, sd, s, low)
		local M = acquireHandMesh(sd, s)
		if not M then
			return makeHandSeg(token, sd, s, low)
		end
		local H = { sd = sd, s = s, wcur = nil }
		local model = Instance.new("Model")
		model.Name = "AbyssHandMesh"
		model.Parent = VFXKit.folder()
		own(token, model)
		M.part.Parent = model
		M.part.Transparency = 1
		local arm = part({ Shape = Enum.PartType.Cylinder, Size = V3(1, 2.2 * s, 2.2 * s), Color = HAND_VOID, Material = Enum.Material.SmoothPlastic, Transparency = 1 })
		arm.Material = Enum.Material.SmoothPlastic
		arm.Parent = model
		local wristBall = part({ Shape = Enum.PartType.Ball, Size = V3(2.3 * s, 2.3 * s, 2.3 * s), Color = HAND_VOID, Material = Enum.Material.SmoothPlastic, Transparency = 1 })
		wristBall.Material = Enum.Material.SmoothPlastic
		wristBall.Parent = model
		local hl = Instance.new("Highlight")
		hl.Adornee = model
		hl.FillColor = Color3.fromRGB(12, 16, 48)
		hl.OutlineColor = Color3.fromRGB(205, 235, 255)
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.FillTransparency = 1
		hl.OutlineTransparency = 1
		hl.Parent = model
		local starTex = {
			Texture = TEX.Glow, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 210, 255)), Size = ns(0.24, 0.04), LightEmission = 1,
			Brightness = 3, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(0.8, 1.4), Rate = 0, Speed = NumberRange.new(0, 0.3), Shape = Enum.ParticleEmitterShape.Box,
		}
		local stars = emitter(M.part, starTex)
		local armStars = emitter(arm, starTex)
		local smoke = emitter(arm, {
			Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(20, 16, 50), Color3.fromRGB(4, 2, 12)), Size = ns(1.5 * s, 3.5 * s), Transparency = ns(0.5, 1),
			Lifetime = NumberRange.new(0.6, 1.0), Rate = 0, Speed = NumberRange.new(0.5, 1.5), LightEmission = 0, Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-40, 40), Shape = Enum.ParticleEmitterShape.Box,
		})
		-- devolve a malha ao fim da conjuracao
		local c = castOf(token)
		local prevEnd = c.onEnd
		c.onEnd = function()
			if prevEnd then
				pcall(prevEnd)
			end
			stars:Destroy()
			M.part.Transparency = 1
			M.part.Parent = nil
			M.busy = false
		end
		local center0 = nil
		function H.set(wrist, curl, alpha, armEnd, t, dt)
			t = t or 0
			dt = dt or 1 / 60
			local sway = CFrame.Angles(0.07 * sin(t * 1.7 + sd), 0.06 * sin(t * 1.3), 0.09 * sin(t * 2.1 + sd))
			local target = wrist * sway
			H.wcur = if H.wcur then H.wcur:Lerp(target, clamp(dt * 9, 0, 1)) else target
			local wcf = H.wcur
			poseHandMesh(M, curl, t, 0.6 * (1 - curl))
			-- a MeshPart fica centrada no centro da caixa de repouso; o punho e a origem da malha
			if not center0 then
				center0 = V3(0, 0, -(M.size0.Z * 0.5))
			end
			M.part.Size = M.size0
			M.part.CFrame = wcf * CF(-M.off.X, -M.off.Y, -M.off.Z)
			M.part.Transparency = 1 - alpha
			local wp = wcf.Position
			local ae = armEnd or (wcf * CF(0, 0, 6 * s)).Position
			local len = math.max(0.05, (ae - wp).Magnitude)
			arm.Size = V3(len + 1, 2.2 * s, 2.2 * s)
			arm.CFrame = CFrame.lookAt((wp + ae) / 2, ae) * CFrame.Angles(0, math.pi / 2, 0)
			arm.Transparency = 1 - alpha
			wristBall.CFrame = wcf
			wristBall.Transparency = 1 - alpha
			hl.FillTransparency = 1 - alpha * 0.3
			hl.OutlineTransparency = 1 - alpha * 0.95
			stars.Rate = (if low then 10 else 26) * alpha
			armStars.Rate = (if low then 10 else 30) * alpha
			smoke.Rate = (if low then 3 else 8) * alpha
			H.palmPos = (wcf * CF(0, 0, -2 * s)).Position
		end
		return H
	end

	-- mao colossal v2 (organica, viva): palma elipsoide, falanges que afinam com juntas arredondadas, GARRAS curvas na
	-- ponta (mesma malha do espinho), dedos ondulando com fases proprias, punho que balanca e segue o alvo com inercia
	-- (nada de pose travada), corpo de vazio com estrelas, contorno claro e fumaca de vazio escorrendo.
	makeHandSeg = function(token, sd, s, low)
		local H = { sd = sd, s = s, segs = {}, wcur = nil }
		local model = Instance.new("Model")
		model.Name = "AbyssHand"
		model.Parent = VFXKit.folder()
		own(token, model)
		local function mk(props, shape)
			local p = part(props)
			if shape then
				p.Shape = shape
			end
			p.Material = Enum.Material.SmoothPlastic
			p.Parent = model
			return p
		end
		H.palm = mk({ Size = V3(3.4 * s, 0.7 * s, 4.2 * s), Color = HAND_VOID, Transparency = 1 })
		local pm = Instance.new("SpecialMesh")
		pm.MeshType = Enum.MeshType.Sphere
		pm.Parent = H.palm
		H.knuckles = mk({ Size = V3(3.1 * s, 0.6 * s, 0.9 * s), Color = HAND_VOID, Transparency = 1 })
		local km = Instance.new("SpecialMesh")
		km.MeshType = Enum.MeshType.Sphere
		km.Parent = H.knuckles
		H.arm = mk({ Size = V3(1, 2.4 * s, 2.4 * s), Color = HAND_VOID, Transparency = 1 }, Enum.PartType.Cylinder)
		H.wristBall = mk({ Size = V3(2.2 * s, 2.2 * s, 2.2 * s), Color = HAND_VOID, Transparency = 1 }, Enum.PartType.Ball)
		for fi, F in ipairs(FINGERS) do
			H.segs[fi] = {}
			for k = 1, 3 do
				local w = (0.66 - k * 0.12) * s
				local seg = { w = w }
				seg.joint = mk({ Size = V3(w * 1.08, w * 1.08, w * 1.08), Color = HAND_VOID, Transparency = 1 }, Enum.PartType.Ball)
				if k < 3 then
					seg.p = mk({ Size = V3(1, w, w), Color = HAND_VOID, Transparency = 1 }, Enum.PartType.Cylinder)
				elseif thornTpl then
					seg.claw = thornTpl.part:Clone()
					seg.claw.Transparency = 1
					seg.claw.Parent = model
				else
					seg.p = mk({ Size = V3(1, w, w), Color = HAND_VOID, Transparency = 1 }, Enum.PartType.Cylinder)
				end
				H.segs[fi][k] = seg
			end
		end
		H.thumb = {}
		for k = 1, 2 do
			local w = (0.78 - k * 0.14) * s
			local seg = { w = w, joint = mk({ Size = V3(w * 1.08, w * 1.08, w * 1.08), Color = HAND_VOID, Transparency = 1 }, Enum.PartType.Ball) }
			if k == 2 and thornTpl then
				seg.claw = thornTpl.part:Clone()
				seg.claw.Transparency = 1
				seg.claw.Parent = model
			else
				seg.p = mk({ Size = V3(1, w, w), Color = HAND_VOID, Transparency = 1 }, Enum.PartType.Cylinder)
			end
			H.thumb[k] = seg
		end
		local hl = Instance.new("Highlight")
		hl.Adornee = model
		hl.FillColor = Color3.fromRGB(14, 18, 52)
		hl.OutlineColor = Color3.fromRGB(205, 235, 255)
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.FillTransparency = 1
		hl.OutlineTransparency = 1
		hl.Parent = model
		H.hl = hl
		local starTex = {
			Texture = TEX.Glow, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 210, 255)), Size = ns(0.22, 0.04), LightEmission = 1,
			Brightness = 3, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(0.8, 1.4), Rate = 0, Speed = NumberRange.new(0, 0.3), Shape = Enum.ParticleEmitterShape.Box,
		}
		H.stars = emitter(H.palm, starTex)
		H.armStars = emitter(H.arm, starTex)
		H.smoke = emitter(H.arm, {
			Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(20, 16, 50), Color3.fromRGB(4, 2, 12)), Size = ns(1.5 * s, 3.5 * s), Transparency = ns(0.5, 1),
			Lifetime = NumberRange.new(0.6, 1.0), Rate = 0, Speed = NumberRange.new(0.5, 1.5), LightEmission = 0, Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-40, 40), Shape = Enum.ParticleEmitterShape.Box,
		})
		local function cyl(p, a, b, w)
			local len = math.max(0.05, (b - a).Magnitude)
			p.Size = V3(len + w * 0.15, w, w)
			p.CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0)
		end
		local function claw(mp, a, dir, len, w)
			-- garra curva: malha do espinho (raiz em 'a', curva para o dorso)
			local tpl = thornTpl
			local sx, sy, sz = w / 0.22, len * 0.9, len
			local cf = CFrame.lookAt(a, a + dir)
			mp.Size = V3(0.22 * sx, tpl.size.Y * sy, sz)
			mp.CFrame = cf * CFrame.Angles(0, 0, math.pi) * CF(0, tpl.center.Y * sy, tpl.center.Z * sz)
		end
		-- wrist: punho alvo (-Z = dedos, +Y = dorso); curl 0..1; armEnd = ponto no plano da fenda
		function H.set(wrist, curl, alpha, armEnd, t, dt)
			t = t or 0
			dt = dt or 1 / 60
			-- inercia: o punho persegue o alvo (sem estalos), com balanco organico
			local sway = CFrame.Angles(0.07 * sin(t * 1.7 + sd), 0.06 * sin(t * 1.3), 0.09 * sin(t * 2.1 + sd))
			local target = wrist * sway
			H.wcur = if H.wcur then H.wcur:Lerp(target, clamp(dt * 9, 0, 1)) else target
			local wcf = H.wcur
			local tr = 1 - alpha
			local palmCF = wcf * CF(0, 0, -2.2 * s)
			H.palm.CFrame = palmCF
			H.palm.Transparency = tr
			H.knuckles.CFrame = palmCF * CF(0, 0.15 * s, -2.0 * s)
			H.knuckles.Transparency = tr
			H.wristBall.CFrame = wcf
			H.wristBall.Transparency = tr
			local wp = wcf.Position
			local ae = armEnd or (wcf * CF(0, 0, 6 * s)).Position
			cyl(H.arm, wp, ae, 2.4 * s)
			H.arm.Transparency = tr
			for fi, F in ipairs(FINGERS) do
				local base = palmCF * CF(F.x * s * sd, 0, -2.25 * s)
				local spr = F.spread * sd * (1.6 - curl) * (1 + 0.25 * sin(t * 1.9 + fi))
				local cur = base * CFrame.Angles(0, -spr, 0)
				for k, S in ipairs(H.segs[fi]) do
					-- onda que percorre o dedo (cada falange com atraso): nunca parado
					local c = clamp(curl + 0.13 * sin(t * 3.2 + fi * 0.9 - k * 0.7), 0, 1)
					local ang = c * (if k == 1 then 0.85 else 1.2) - (if curl < 0.3 then 0.12 else 0)
					cur = cur * CFrame.Angles(-ang, 0, 0)
					local len = F.len[k] * s
					local a0 = cur.Position
					S.joint.CFrame = CF(a0)
					S.joint.Transparency = tr
					if S.claw then
						claw(S.claw, a0, cur.LookVector, len * 1.15, S.w * 1.1)
						S.claw.Transparency = tr
					else
						cyl(S.p, a0, (cur * CF(0, 0, -len)).Position, S.w)
						S.p.Transparency = tr
					end
					cur = cur * CF(0, 0, -len)
				end
			end
			local tb = palmCF * CF(1.85 * s * sd, -0.15 * s, 0.4 * s) * CFrame.Angles(0, sd * (0.95 - curl * 0.6), 0)
			local cur = tb
			for k, S in ipairs(H.thumb) do
				cur = cur * CFrame.Angles(-(curl * 0.8 + 0.08 * sin(t * 2.6 + k)), 0, 0)
				local len = (if k == 1 then 1.7 else 1.4) * s
				S.joint.CFrame = CF(cur.Position)
				S.joint.Transparency = tr
				if S.claw then
					claw(S.claw, cur.Position, cur.LookVector, len, S.w)
					S.claw.Transparency = tr
				else
					cyl(S.p, cur.Position, (cur * CF(0, 0, -len)).Position, S.w)
					S.p.Transparency = tr
				end
				cur = cur * CF(0, 0, -len)
			end
			H.hl.FillTransparency = 1 - alpha * 0.3
			H.hl.OutlineTransparency = 1 - alpha * 0.95
			H.stars.Rate = (if low then 8 else 22) * alpha
			H.armStars.Rate = (if low then 10 else 30) * alpha
			H.smoke.Rate = (if low then 3 else 8) * alpha
			H.palmPos = palmCF.Position
		end
		return H
	end

	-- 1) rasgo inicial (v2, referencia enviada pelo criador): o personagem gira e arma o golpe de costas, solta um corte
	-- horizontal enorme que varre a tela, e o espaco SE PARTE na linha do corte: uma fenda vertical incandescente se abre
	-- com raios de luz, riscos vermelhos cruzando, faiscas azuis e o mundo escurecendo por um instante
	FX["DimensionalAbyss:tear"] = function(d, token)
		local pos, dir = d.pos, d.dir
		if typeof(pos) ~= "Vector3" then
			return
		end
		local c = castOf(token)
		c.keep = true
		local low = lowQ()
		local dur = tonumber(d.dur) or 1
		local char = d.char
		local flat = V3(dir.X, 0, dir.Z)
		flat = if flat.Magnitude > 0.05 then flat.Unit else V3(0, 0, -1)
		local cf = CFrame.lookAt(pos, pos - flat) -- normal voltada para o conjurador
		c.data.riftCF = cf
		local R = makeRift(token, low)
		R.cf = cf
		c.data.rift = R
		local me = isMe(d)
		-- escurecimento do mundo (so para quem esta perto) durante o rasgo
		local cc
		if near(pos, 140) then
			cc = Instance.new("ColorCorrectionEffect")
			cc.Name = "AbyssTearCC"
			cc.Parent = game:GetService("Lighting")
			own(token, cc)
			TweenService:Create(cc, TweenInfo.new(0.45), { Brightness = -0.12, Contrast = 0.15, Saturation = -0.15, TintColor = Color3.fromRGB(210, 195, 255) }):Play()
			task.delay(dur + 0.9, function()
				if cc.Parent then
					TweenService:Create(cc, TweenInfo.new(0.6), { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) }):Play()
					Debris:AddItem(cc, 0.65)
				end
			end)
		end
		-- preparo: energia violeta sendo puxada para as laminas
		local rp = rootOf(char)
		local p0 = rp and rp.Position or pos
		sfx(WHOOSH, p0, 0.6, 0.45)
		local slashAt, splitAt = 0.48, 0.58
		task.delay(slashAt, function()
			if not casts[token] then
				return
			end
			local r2 = rootOf(char)
			local o = (r2 and r2.Position or p0) + V3(0, 1.5, 0)
			-- corte horizontal gigante (varredura em camadas) na direcao da fenda
			local base = CFrame.lookAt(o, o + flat) * CFrame.Angles(0, 0, math.pi / 2)
			VFXKit.crescent(base, 16, RIFT_GLOW, { duration = 0.32, line = true })
			VFXKit.crescent(base * CFrame.Angles(0, 0, rad(4)), 14, RIFT_EDGE, { duration = 0.26 })
			VFXKit.crescent(base * CFrame.Angles(0, 0, rad(-6)), 18, Color3.fromRGB(110, 60, 230), { duration = 0.36 })
			VFXKit.streakLine(o + flat * 6, flat, 26, RIFT_EDGE, 0.25)
			sfx(SWING, o, 0.9, 0.55)
			sfx(LUNGE, o, 0.6, 0.7)
			if me then
				VFXKit.speedLines(RIFT_EDGE, 0.3, 0.7)
				VFXKit.shake(0.45)
			end
		end)
		local split = false
		local lasers = {}
		every(token, dur + 0.05, function(a, dt, t)
			-- antes do corte: so uma linha fina tremendo no ar; depois: a fenda se parte de cima a baixo
			if t < splitAt then
				R.h = 0.6 + 1.2 * (t / splitAt)
				R.w = 0.02
				R.a = 0.5 + 0.5 * (t / splitAt)
			else
				local k = clamp((t - splitAt) / (dur - splitAt), 0, 1)
				local e = 1 - (1 - k) ^ 3
				R.h = 2.5 + 4.5 * e
				R.w = 0.05 + 1.55 * e
				R.a = 1
			end
			R.update(t, dt)
			if t >= splitAt and not split then
				split = true
				-- coluna de luz vertical na fenda + raios + riscos vermelhos cruzando
				local col = VFXKit.part("TearColumn", V3(0.8, 1, 0.8), cf)
				col.Material = Enum.Material.Neon
				col.Color = RIFT_EDGE
				col.Parent = VFXKit.folder()
				local glow = VFXKit.part("TearGlow", V3(3, 1, 0.5), cf)
				glow.Material = Enum.Material.Neon
				glow.Color = RIFT_GLOW
				glow.Transparency = 0.55
				glow.Parent = VFXKit.folder()
				VFXKit.animate(col, 0.7, function(k2)
					local hh = 60 * (1 - (1 - math.min(1, k2 / 0.25)) ^ 3)
					col.Size = V3(0.8 * (1 - k2 * 0.6), hh, 0.8)
					col.Transparency = k2 ^ 1.5
					glow.Size = V3(3.4 * (1 - k2 * 0.5), hh * 1.05, 0.5)
					glow.Transparency = 0.55 + 0.45 * k2
				end)
				Debris:AddItem(glow, 0.75)
				for i = 1, (if low then 3 else 6) do
					local yy = (rand() * 2 - 1) * 9
					local ang = rad((rand() * 2 - 1) * 14)
					local las = VFXKit.part("TearLaser", V3(0.18, 0.18, 1), cf * CF(0, yy, -0.5))
					las.Material = Enum.Material.Neon
					las.Color = Color3.fromRGB(255, 40, 80)
					las.Parent = VFXKit.folder()
					local delay = i * 0.04
					local L = 26 + rand() * 18
					VFXKit.animate(las, 0.55 + delay, function(k3)
						local kk = clamp((k3 * (0.55 + delay) - delay) / 0.55, 0, 1)
						local grow = 1 - (1 - math.min(1, kk / 0.3)) ^ 2
						las.Size = V3(0.16 * (1 - kk * 0.5), 0.16 * (1 - kk * 0.5), math.max(0.05, L * grow))
						las.CFrame = cf * CF(0, yy, -0.6) * CFrame.Angles(0, math.pi / 2, ang) * CF(0, 0, -L * grow * 0.5 + L * 0.25)
						las.Transparency = if kk <= 0 then 1 else kk ^ 2
					end)
					table.insert(lasers, las)
				end
				-- raios de luz saindo da fenda (planos largos e translucidos)
				for i = 1, (if low then 2 else 4) do
					local ray, rl = VFXKit.plane("TearRay", cf, Vector2.new(4, 30), TEX.Line, RIFT_GLOW, 1.6)
					local ang = rad(-60 + i * 30 + rand() * 10)
					VFXKit.animate(ray, 0.8, function(k4)
						ray.Size = V3(30 * (0.4 + 0.6 * k4), 0.05, 3 * (1 - k4 * 0.5))
						ray.CFrame = cf * CF(0, 0, -0.4) * CFrame.Angles(0, 0, ang) * CFrame.Angles(math.pi / 2, 0, 0)
						for _, img in ipairs(rl) do
							img.ImageTransparency = 0.4 + 0.6 * k4
						end
					end)
				end
				local sp = own(token, part({ Transparency = 1, Size = V3(8, 16, 1), CFrame = cf }))
				local sparks = emitter(sp, {
					Texture = TEX.Glow, Color = ColorSequence.new(Color3.fromRGB(140, 200, 255), RIFT_GLOW), Size = ns(0.5, 0.05), LightEmission = 1, Brightness = 3,
					Lifetime = NumberRange.new(0.6, 1.2), Speed = NumberRange.new(4, 12), SpreadAngle = Vector2.new(180, 180), Shape = Enum.ParticleEmitterShape.Box,
				})
				sparks:Emit(if low then 15 else 40)
				VFXKit.impact(cf.Position, RIFT_EDGE, 2.2)
				VFXKit.shockRing(cf.Position, 14, RIFT_GLOW, 0.4, cf.Rotation * CFrame.Angles(math.pi / 2, 0, 0))
				shake(cf.Position, 0.9)
				sfx(BOOM, cf.Position, 0.7, 0.45)
				if me then
					VFXKit.screenFlash(RIFT_EDGE, 0.25, 0.2)
				end
			end
			if t >= splitAt and rand() < dt * 18 then
				VFXKit.emit("Sparks", R.edgePoint(if rand() < 0.5 then 1 else -1, rand() * 2 - 1), 2, RIFT_EDGE)
			end
		end)
		if me then
			fovKick(-5, slashAt, 0.15, 0.4)
		end
	end

	-- 2..5) abertura, maos, ampliacao, captura e fechamento (um unico relogio sincronizado com o servidor)
	FX["DimensionalAbyss:open"] = function(d, token)
		local c = castOf(token)
		local low = lowQ()
		local R = c.data.rift
		if not R then
			R = makeRift(token, low)
			local pos, dir = d.pos, d.dir
			local flat = V3(dir.X, 0, dir.Z).Unit
			R.cf = CFrame.lookAt(pos, pos - flat)
			c.data.rift = R
		end
		local handsT, pullT, grabT, closeT = tonumber(d.handsT) or 0.7, tonumber(d.pullT) or 1.7, tonumber(d.grabT) or 2.8, tonumber(d.closeT) or 4.2
		local reach, pullIn = 0.6, 0.7
		local tModel = if typeof(d.target) == "Instance" then d.target else nil
		local S = 1.9
		local L = makeHand(token, -1, S, low)
		local Rh = makeHand(token, 1, S, low)
		local cf = R.cf
		local n, r, u = cf.LookVector, cf.RightVector, cf.UpVector
		local grabFrom = nil
		local closedFx = false
		local pulled = false
		sfx(BOOM, cf.Position, 0.5, 0.35)
		-- quadro da mao agarrando a borda 'sd' na altura y: dedos apontando para fora (para a borda), dorso para o conjurador
		local function gripCF(sd, y, depth)
			local ep = R.edgePoint(sd, y)
			local fingersDir = r * sd
			local wristPos = ep - fingersDir * (7.2 * S) + n * (depth or 1.4)
			return CFrame.fromMatrix(wristPos, n:Cross(-fingersDir), n, -fingersDir)
		end
		local function onPlane(p)
			-- ponto do plano da fenda mais proximo, puxado para o centro (o braco "sai" de dentro)
			local rel = p - cf.Position
			local x = rel:Dot(r) * 0.35
			local y = rel:Dot(u) * 0.35
			return cf.Position + r * x + u * y - n * 0.3
		end
		local function tgtPos()
			local rp = tModel and tModel.Parent and tModel:FindFirstChild("HumanoidRootPart")
			return if rp and rp:IsA("BasePart") then rp.Position else nil
		end
		local shardAcc = 0
		every(token, closeT + 1.0, function(_, dt, t)
			-- abertura da fenda ao longo do tempo
			if t < pullT then
				R.w = 1.6 + 0.1 * clamp(t / handsT, 0, 1) + 0.08 * sin(t * 11)
				R.h = 7 * (0.95 + 0.05 * clamp(t / handsT, 0, 1))
			elseif t < closeT then
				local k = clamp((t - pullT) / (grabT - pullT), 0, 1)
				local e = 1 - (1 - k) ^ 3
				R.w = 1.6 + 8.4 * e + 0.12 * sin(t * 13) * (1 - k)
				R.h = 7 + 17 * e
			else
				local k = clamp((t - closeT) / 0.7, 0, 1)
				local e = k * k
				R.w = 10 * (1 - e)
				R.h = 24 * (1 - e * 0.85)
			end
			R.a = 1
			R.update(t + 1, dt)
			-- lascas se soltam enquanto as maos rasgam
			shardAcc += dt
			if t > pullT and t < grabT and shardAcc > (if low then 0.2 else 0.08) then
				shardAcc = 0
				R.shard(if rand() < 0.5 then 1 else -1)
			end
			-- maos
			if t < handsT then
				L.set(gripCF(-1, 0, -2), 0.2, 0, onPlane(cf.Position), t, dt)
				Rh.set(gripCF(1, 0, -2), 0.2, 0, onPlane(cf.Position), t, dt)
			elseif t < closeT then
				-- surgem de dentro (profundidade -3 -> +1.4) e agarram as bordas
				local ek = clamp((t - handsT) / (pullT - handsT), 0, 1)
				local e = 1 - (1 - ek) ^ 3
				local depth = -3 + 4.4 * e
				local curl = if ek < 0.6 then 0.15 else 0.15 + 0.6 * ((ek - 0.6) / 0.4)
				local pullJ = if t > pullT and t < grabT then sin(t * 18) * 0.35 else 0
				local lcf = gripCF(-1, -0.15, depth) * CF(pullJ, 0, 0)
				L.set(lcf, curl, clamp(ek * 2, 0, 1), onPlane(lcf.Position), t, dt)
				-- mao direita: segura a borda ate a captura; depois alcanca o alvo e o arrasta
				local rcf = gripCF(1, 0.1, depth) * CF(-pullJ, 0, 0)
				local rCurl = curl
				if t >= grabT then
					local tp = tgtPos()
					local kk = clamp((t - grabT) / reach, 0, 1)
					if not grabFrom then
						grabFrom = rcf
					end
					if tp then
						-- alcanca: punho vai ate o alvo com dedos abertos e fecha no fim
						local toT = (tp - grabFrom.Position)
						local dirT = if toT.Magnitude > 0.1 then toT.Unit else -n
						local aim = CFrame.lookAt(tp - dirT * (6.6 * S), tp, V3(0, 1, 0))
						if kk < 1 then
							local ee = kk * kk * (3 - 2 * kk)
							rcf = grabFrom:Lerp(aim, ee)
							rCurl = if kk < 0.75 then 0.05 else 0.05 + 0.9 * ((kk - 0.75) / 0.25)
						else
							-- arrasta para dentro: o servidor leva o alvo ao centro da fenda no mesmo tempo
							rcf = CFrame.lookAt(tp - dirT * (6.6 * S), tp, V3(0, 1, 0))
							rCurl = 0.95
							if not pulled and t > grabT + reach + pullIn * 0.95 then
								pulled = true
								VFXKit.impact(cf.Position, RIFT_GLOW, 1.6)
								sfx(BOOM, cf.Position, 0.5, 0.5)
							end
						end
						if kk >= 1 and not c.data.gripFx then
							c.data.gripFx = true
							VFXKit.shockRing(tp, 6, RIFT_GLOW, 0.35)
							sfx(HIT, tp, 0.7, 0.6)
							shake(tp, 0.6)
						end
					end
				end
				Rh.set(rcf, rCurl, clamp(ek * 2, 0, 1), onPlane(rcf.Position), t, dt)
			else
				-- fechamento: as maos soltam e recolhem para dentro da dimensao
				local k = clamp((t - closeT) / 0.5, 0, 1)
				local lcf = gripCF(-1, 0, 1.4 - 5 * k)
				local rcf = gripCF(1, 0, 1.4 - 5 * k)
				L.set(lcf, 0.2, 1 - k, onPlane(lcf.Position), t, dt)
				Rh.set(rcf, 0.9, 1 - k, onPlane(rcf.Position), t, dt)
				if k >= 1 and not closedFx then
					closedFx = true
					VFXKit.impact(cf.Position, RIFT_EDGE, 1.4)
					sfx(BOOM, cf.Position, 0.6, 0.6)
				end
			end
			if t > pullT and t < grabT and rand() < dt * 3 and isMe(d) then
				VFXKit.shake(0.18)
			end
		end, function()
			R.a = 0
			R.w, R.h = 0, 0
			R.update(0, 0)
		end)
		task.delay(pullT, function()
			if casts[token] then
				sfx(WHOOSH, cf.Position, 0.8, 0.35)
				sfx(BOOM, cf.Position, 0.4, 0.4)
			end
		end)
	end

	-- 5) abertura no ceu: fenda horizontal virada para baixo; o alvo cai dela
	FX["DimensionalAbyss:sky"] = function(d, token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local c = castOf(token)
		local low = lowQ()
		local dur = tonumber(d.dur) or 0.6
		local hold = tonumber(d.holdT) or 0.75
		local R = makeRift(token, low)
		local cam = Workspace.CurrentCamera
		local look = if cam then V3(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z) else V3(0, 0, -1)
		look = if look.Magnitude > 0.05 then look.Unit else V3(0, 0, -1)
		-- plano horizontal (normal para baixo), alongado na direcao da camera para ler bem
		R.cf = CFrame.fromMatrix(pos, look:Cross(V3(0, 1, 0)).Unit, look, V3(0, 1, 0))
		c.data.sky = R
		sfx(SWING, pos, 0.7, 0.45)
		sfx(BOOM, pos, 0.4, 0.5)
		every(token, hold + 1.0, function(_, dt, t)
			local open = clamp(t / dur, 0, 1)
			local close = clamp((t - hold - 0.15) / 0.5, 0, 1)
			local e = (1 - (1 - open) ^ 3) * (1 - close * close)
			R.w = 3.5 * e
			R.h = 6 * e + 0.4
			R.a = if close >= 1 then 0 else 1
			R.update(t, dt)
			if open < 1 and rand() < dt * 10 then
				R.shard(if rand() < 0.5 then 1 else -1)
			end
		end)
	end

	FX["DimensionalAbyss:fall"] = function(d, token)
		local from, to, dur = d.from, d.to, tonumber(d.dur) or 0.45
		if typeof(from) ~= "Vector3" then
			return
		end
		-- rastro de vazio acompanhando a queda
		local host = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(from) }))
		local a0 = Instance.new("Attachment")
		a0.Position = V3(1.2, 0, 0)
		a0.Parent = host
		local a1 = Instance.new("Attachment")
		a1.Position = V3(-1.2, 0, 0)
		a1.Parent = host
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Texture = TEX.Trail
		tr.LightEmission = 1
		tr.Brightness = 2
		tr.Lifetime = 0.3
		tr.FaceCamera = true
		tr.Color = ColorSequence.new(RIFT_EDGE, RIFT_GLOW)
		tr.Parent = host
		every(token, dur, function(a)
			host.CFrame = CF(from:Lerp(to, a * a))
		end)
		sfx(WHOOSH, from, 0.8, 0.6)
	end

	FX["DimensionalAbyss:impact"] = function(d, token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local low = lowQ()
		local g = V3(pos.X, gY(pos), pos.Z)
		local me = isMe(d)
		VFXKit.impact(g + V3(0, 2, 0), RIFT_GLOW, 2.6)
		VFXKit.shockRing(g + V3(0, 0.3, 0), 16, RIFT_GLOW, 0.5)
		task.delay(0.1, function()
			VFXKit.shockRing(g + V3(0, 0.5, 0), 24, VOIDC, 0.7)
		end)
		local mk, ml = VFXKit.plane("AbyssScar", CF(g + V3(0, 0.08, 0)) * CFrame.Angles(0, rand() * 6, 0), Vector2.new(18, 18), TEX.Crack, RIFT_GLOW, 1.4)
		VFXKit.animate(mk, 2.2, function(a)
			for _, img in ipairs(ml) do
				img.ImageTransparency = 0.3 + 0.7 * a
			end
		end)
		-- estrelas "vazando" da outra dimensao e subindo (dissipacao)
		local sh = own(token, part({ Transparency = 1, Size = V3(10, 1, 10), CFrame = CF(g + V3(0, 0.5, 0)) }))
		local st = emitter(sh, {
			Texture = TEX.Glow, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), LINE_C), Size = ns(0.35, 0.05), LightEmission = 1, Brightness = 3,
			Lifetime = NumberRange.new(1, 1.8), Speed = NumberRange.new(2, 6), Acceleration = V3(0, 3, 0), Shape = Enum.ParticleEmitterShape.Box,
		})
		st:Emit(if low then 20 else 50)
		VFXKit.emit("Smoke", g + V3(0, 1, 0), if low then 5 else 10, Color3.fromRGB(30, 16, 50))
		local fl = own(token, part({ Transparency = 1, Size = V3(0.2, 0.2, 0.2), CFrame = CF(g + V3(0, 4, 0)) }))
		local Lg = light(fl, RIFT_GLOW, 34, 4)
		tw(Lg, 0.9, { Brightness = 0 })
		shake(g, 1.6)
		if me then
			VFXKit.hitStop(0.08)
			VFXKit.screenFlash(RIFT_EDGE, 0.2, 0.2)
		end
		sfx(BOOM, g, 1, 0.55)
		sfx(HIT, g, 0.7, 0.7)
		local c = castOf(token)
		c.keep = true
		task.delay(2.4, function()
			cleanup(token)
		end)
	end

	-- ========== 10) INFERNO — Corte Dimensional ==========
	-- Referencia: "corte do julgamento" de iaido — postura de saque, o mundo perde a cor (tempo parado), o espadachim
	-- some e reaparece atras do alvo, a TELA se enche de cortes negros em camadas (2D na frente da camera + meias-luas 3D
	-- em profundidade em volta do alvo + linhas que atravessam o espaco), e no clique de embainhar tudo se estilhaca.
	-- Camera cinematografica para quem conjura durante a sequencia (orbita lenta em volta do alvo) e restaurada no fim.
	local Players = game:GetService("Players")
	local lp = Players.LocalPlayer
	local CUT_BLACK = Color3.fromRGB(6, 2, 10)
	local CUT_EDGE = Color3.fromRGB(190, 150, 255)

	local function worldGrade(token, sat, bright, dur)
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "DimCutCC"
		cc.Parent = game:GetService("Lighting")
		own(token, cc)
		TweenService:Create(cc, TweenInfo.new(dur), { Saturation = sat, Brightness = bright, Contrast = 0.2, TintColor = Color3.fromRGB(225, 215, 255) }):Play()
		return cc
	end

	-- camada 2D: cortes negros riscando a tela (com fio claro), acumulando e se desfazendo
	local function screenCuts(token, dur, focus, low)
		local pg = lp:FindFirstChildOfClass("PlayerGui")
		if not pg then
			return nil
		end
		local gui = Instance.new("ScreenGui")
		gui.Name = "DimensionalCuts"
		gui.IgnoreGuiInset = true
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 50
		gui.Parent = pg
		own(token, gui)
		local lines = {}
		local t0 = os.clock()
		local acc = 0
		local conn
		conn = RunService.RenderStepped:Connect(function(dt)
			local t = os.clock() - t0
			if not gui.Parent then
				conn:Disconnect()
				return
			end
			acc += dt
			local rate = if low then 0.05 else 0.022
			while t < dur and acc > rate do
				acc -= rate
				local cam = Workspace.CurrentCamera
				local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
				local center = vp / 2
				local fp = focus and focus() or nil
				if fp and cam then
					local sp, on = cam:WorldToViewportPoint(fp)
					if on then
						center = Vector2.new(sp.X, sp.Y)
					end
				end
				local fr = Instance.new("Frame")
				fr.AnchorPoint = Vector2.new(0.5, 0.5)
				fr.BorderSizePixel = 0
				fr.BackgroundColor3 = CUT_BLACK
				local len = vp.X * (0.35 + rand() * 0.7)
				local th = 2 + rand() * 6
				fr.Size = UDim2.fromOffset(0, th)
				fr.Position = UDim2.fromOffset(center.X + (rand() - 0.5) * vp.X * 0.45, center.Y + (rand() - 0.5) * vp.Y * 0.45)
				fr.Rotation = rand() * 180
				local grad = Instance.new("UIGradient")
				grad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0), NumberSequenceKeypoint.new(0.85, 0), NumberSequenceKeypoint.new(1, 1) })
				grad.Parent = fr
				local edge = Instance.new("Frame")
				edge.AnchorPoint = Vector2.new(0.5, 0.5)
				edge.BorderSizePixel = 0
				edge.BackgroundColor3 = if rand() < 0.3 then Color3.new(1, 1, 1) else CUT_EDGE
				edge.Size = UDim2.new(1, 0, 0, 1)
				edge.Position = UDim2.fromScale(0.5, 0.5)
				local g2 = grad:Clone()
				g2.Parent = edge
				edge.Parent = fr
				fr.Parent = gui
				table.insert(lines, { f = fr, len = len, th = th, born = t })
			end
			for i = #lines, 1, -1 do
				local L = lines[i]
				local age = t - L.born
				local grow = clamp(age / 0.06, 0, 1)
				L.f.Size = UDim2.fromOffset(L.len * grow, L.th)
				-- os riscos ficam congelados (tempo parado) ate o fim; os mais antigos vao esmaecendo
				local fade = if t < dur then clamp((age - 0.5) / 0.6, 0, 0.75) else clamp((t - dur) / 0.25, 0, 1)
				L.f.BackgroundTransparency = fade
				if fade >= 1 then
					L.f:Destroy()
					table.remove(lines, i)
				end
			end
			if t > dur + 0.3 then
				conn:Disconnect()
				gui:Destroy()
			end
		end)
		ownConn(token, conn)
		return gui
	end

	-- estilhaco da tela (no embainhar): um corte final branco atravessa a tela e ela se parte em cacos que caem girando
	local function screenShatter(token, low)
		local pg = lp:FindFirstChildOfClass("PlayerGui")
		if not pg then
			return
		end
		local gui = Instance.new("ScreenGui")
		gui.Name = "DimensionalShatter"
		gui.IgnoreGuiInset = true
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 51
		gui.Parent = pg
		local cam = Workspace.CurrentCamera
		local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
		-- corte final
		local cut = Instance.new("Frame")
		cut.AnchorPoint = Vector2.new(0.5, 0.5)
		cut.Position = UDim2.fromScale(0.5, 0.5)
		cut.Size = UDim2.new(0, 0, 0, 6)
		cut.Rotation = -12
		cut.BorderSizePixel = 0
		cut.BackgroundColor3 = Color3.new(1, 1, 1)
		cut.Parent = gui
		TweenService:Create(cut, TweenInfo.new(0.08), { Size = UDim2.new(1.6, 0, 0, 3) }):Play()
		task.delay(0.16, function()
			TweenService:Create(cut, TweenInfo.new(0.25), { BackgroundTransparency = 1, Size = UDim2.new(1.6, 0, 0, 1) }):Play()
		end)
		-- cacos: quadrilateros escuros translucidos com borda clara, partindo do centro
		local n = if low then 10 else 22
		for i = 1, n do
			local f = Instance.new("Frame")
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			local sz = 40 + rand() * 140
			f.Size = UDim2.fromOffset(sz, sz * (0.4 + rand() * 0.8))
			local p0 = Vector2.new(vp.X * (0.15 + rand() * 0.7), vp.Y * (0.15 + rand() * 0.7))
			f.Position = UDim2.fromOffset(p0.X, p0.Y)
			f.Rotation = rand() * 360
			f.BackgroundColor3 = Color3.fromRGB(20, 12, 36)
			f.BackgroundTransparency = 0.55
			f.BorderSizePixel = 0
			local st = Instance.new("UIStroke")
			st.Color = Color3.fromRGB(235, 225, 255)
			st.Thickness = 1.5
			st.Transparency = 0.1
			st.Parent = f
			f.Parent = gui
			local dirv = (p0 - vp / 2)
			dirv = if dirv.Magnitude > 1 then dirv.Unit else Vector2.new(1, 0)
			local vel = dirv * (300 + rand() * 500) + Vector2.new(0, -150 - rand() * 200)
			local spin = (rand() - 0.5) * 540
			local t0 = os.clock()
			local conn
			conn = RunService.RenderStepped:Connect(function()
				local t = os.clock() - t0
				if t > 0.9 or not f.Parent then
					conn:Disconnect()
					f:Destroy()
					return
				end
				local p = p0 + vel * t + Vector2.new(0, 900 * t * t)
				f.Position = UDim2.fromOffset(p.X, p.Y)
				f.Rotation += spin * (1 / 60)
				f.BackgroundTransparency = 0.55 + 0.45 * (t / 0.9)
				st.Transparency = 0.1 + 0.9 * (t / 0.9)
			end)
		end
		task.delay(1, function()
			gui:Destroy()
		end)
	end

	local function setCam(token, c, on)
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		if on then
			c.data.camPrev = cam.CameraType
			cam.CameraType = Enum.CameraType.Scriptable
			c.onEnd = function()
				local cm = Workspace.CurrentCamera
				if cm then
					cm.CameraType = Enum.CameraType.Custom
				end
			end
		else
			cam.CameraType = Enum.CameraType.Custom
		end
	end

	FX["PhantomHundredCuts:stance"] = function(d, token)
		local char = d.char
		local root = rootOf(char)
		if not root then
			return
		end
		local c = castOf(token)
		c.keep = true
		local low = lowQ()
		local me = isMe(d)
		-- o mundo comeca a perder a cor (tempo parando) para quem esta perto
		if near(root.Position, 140) then
			c.data.cc = worldGrade(token, -0.55, -0.05, 0.7)
		end
		-- energia escura concentrada no ponto de saque (bainha / lamina recolhida)
		local _, _, w = bladeEnds(char)
		local host = w or root
		local glow = own(token, emitter(host, {
			Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(30, 10, 50), CUT_BLACK), Size = ns(1, 2.6), Transparency = ns(0.3, 1),
			Lifetime = NumberRange.new(0.4, 0.7), Rate = if low then 10 else 26, Speed = NumberRange.new(0.5, 2), LightEmission = 0, Rotation = NumberRange.new(0, 360),
		}))
		local sparks = own(token, emitter(host, {
			Texture = TEX.Glow, Color = ColorSequence.new(CUT_EDGE), Size = ns(0.3, 0), Lifetime = NumberRange.new(0.2, 0.4), Rate = if low then 6 else 14,
			Speed = NumberRange.new(4, 8), SpreadAngle = Vector2.new(180, 180), LightEmission = 1, Brightness = 3,
		}))
		task.delay(0.8, function()
			glow.Enabled = false
			sparks.Enabled = false
		end)
		VFXKit.shockRing(root.Position - V3(0, 2.6, 0), 10, CUT_EDGE, 0.5)
		sfx(SWING, root.Position, 0.4, 0.4)
		if me then
			fovKick(-8, 0.7, 0.1, 0.3)
		end
	end

	FX["PhantomHundredCuts:vanish"] = function(d, token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		-- some num estalo: fumaca negra, anel e um risco de luz do "passo instantaneo"
		VFXKit.emit("Smoke", pos, 10, CUT_BLACK)
		VFXKit.shockRing(pos - V3(0, 2.5, 0), 8, CUT_EDGE, 0.3)
		VFXKit.impact(pos, CUT_EDGE, 1)
		sfx(WHOOSH, pos, 0.8, 1.4)
	end

	FX["PhantomHundredCuts:appear"] = function(d, token)
		local pos, dir = d.pos, d.dir
		if typeof(pos) ~= "Vector3" then
			return
		end
		local c = castOf(token)
		c.data.behind = pos
		VFXKit.emit("Smoke", pos, 8, CUT_BLACK)
		VFXKit.shockRing(pos - V3(0, 2.5, 0), 9, CUT_EDGE, 0.35)
		-- risco do teleporte (de onde sumiu ate as costas do alvo)
		if typeof(dir) == "Vector3" then
			VFXKit.streakLine(pos - V3(dir.X, 0, dir.Z).Unit * 12, V3(dir.X, 0, dir.Z).Unit, 24, CUT_EDGE, 0.25)
		end
		sfx(SWING, pos, 0.6, 1.6)
	end

	FX["PhantomHundredCuts:cuts"] = function(d, token)
		local pos = d.pos
		local dur = tonumber(d.dur) or 2
		if typeof(pos) ~= "Vector3" then
			return
		end
		local c = castOf(token)
		local low = lowQ()
		local me = isMe(d)
		local tModel = if typeof(d.target) == "Instance" then d.target else nil
		local function focus()
			local r = tModel and tModel.Parent and tModel:FindFirstChild("HumanoidRootPart")
			return if r and r:IsA("BasePart") then r.Position else pos
		end
		if c.data.cc then
			TweenService:Create(c.data.cc, TweenInfo.new(0.3), { Saturation = -0.85, Brightness = -0.08, Contrast = 0.35 }):Play()
		elseif near(pos, 140) then
			c.data.cc = worldGrade(token, -0.85, -0.08, 0.3)
		end
		-- camera cinematografica para quem conjura: orbita lenta e baixa em volta do alvo
		if me then
			setCam(token, c, true)
			local behind = c.data.behind or (pos + V3(10, 0, 0))
			local a0 = math.atan2((behind - pos).Z, (behind - pos).X) + 0.9
			every(token, dur, function(a, _, t)
				local cam = Workspace.CurrentCamera
				if not cam or cam.CameraType ~= Enum.CameraType.Scriptable then
					return
				end
				local fp = focus()
				local ang = a0 + t * 0.55
				local rr = 22 - 6 * a
				local cp = fp + V3(cos(ang) * rr, 5 + 3 * sin(t * 1.3), sin(ang) * rr)
				local shakeV = V3(rand() - 0.5, rand() - 0.5, rand() - 0.5) * 0.25
				cam.CFrame = CFrame.lookAt(cp + shakeV, fp + V3(0, 1.5, 0))
			end)
		end
		-- camada 2D (tela) para quem ve a cena
		if near(pos, 160) then
			screenCuts(token, dur, focus, low)
		end
		-- camadas 3D: meias-luas negras de raios variados em volta do alvo (profundidade) + linhas que cortam o espaco
		local acc, n = 0, 0
		every(token, dur, function(a, dt, t)
			acc += dt
			local rate = if low then 0.08 else 0.035
			while acc > rate do
				acc -= rate
				n += 1
				local fp = focus()
				local rcf = CF(fp + V3(rand() - 0.5, rand() - 0.5, rand() - 0.5) * 3) * CFrame.Angles(rand() * 6.28, rand() * 6.28, rand() * 6.28)
				local radius = 4 + rand() * 9
				VFXKit.crescent(rcf, radius, if n % 3 == 0 then CUT_EDGE else Color3.fromRGB(20, 6, 30), { duration = 0.16 + rand() * 0.1, line = n % 2 == 0 })
				if n % 3 == 0 then
					local dv = V3(rand() - 0.5, (rand() - 0.5) * 0.6, rand() - 0.5).Unit
					VFXKit.streakLine(fp - dv * 14, dv, 28, if n % 2 == 0 then CUT_BLACK else CUT_EDGE, 0.18)
				end
				if n % 6 == 0 then
					VFXKit.emit("Sparks", fp, 3, CUT_EDGE)
					sfx(SWING, fp, 0.35, 1.2 + rand() * 0.8)
				end
				if me and n % 9 == 0 then
					VFXKit.hitStop(0.02)
				end
			end
			if rand() < dt * 8 then
				shake(focus(), 0.2)
			end
		end)
	end

	FX["PhantomHundredCuts:final"] = function(d, token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local c = castOf(token)
		local low = lowQ()
		local me = isMe(d)
		-- clique de embainhar: o tempo volta, os cortes estilhacam a tela e explodem no alvo
		if me then
			setCam(token, c, false)
		end
		if c.data.cc then
			local cc = c.data.cc
			cc.Saturation = 0.3
			cc.Brightness = 0.25
			TweenService:Create(cc, TweenInfo.new(0.6), { Saturation = 0, Brightness = 0, Contrast = 0, TintColor = Color3.new(1, 1, 1) }):Play()
		end
		VFXKit.screenFlash(Color3.new(1, 1, 1), if me then 0.4 else 0.15, 0.18)
		if near(pos, 160) then
			screenShatter(token, low)
		end
		-- cacos 3D do espaco cortado em volta do alvo
		for _ = 1, (if low then 6 else 14) do
			local sp = VFXKit.part("SpaceShard", V3(0.12, 0.8 + rand() * 1.6, 0.6 + rand() * 1.2), CF(pos + V3(rand() - 0.5, rand() - 0.5, rand() - 0.5) * 6))
			sp.Material = Enum.Material.Glass
			sp.Color = Color3.fromRGB(60, 40, 110)
			sp.Transparency = 0.25
			sp.Parent = VFXKit.folder()
			local v = (sp.Position - pos).Unit * (10 + rand() * 14) + V3(0, 6, 0)
			local p0 = sp.Position
			local sv = V3(rand() * 9, rand() * 9, rand() * 9)
			local t0 = os.clock()
			VFXKit.animate(sp, 1.0, function(k)
				local tt = os.clock() - t0
				sp.CFrame = CF(p0 + v * tt + V3(0, -30 * tt * tt, 0)) * CFrame.Angles(sv.X * tt, sv.Y * tt, sv.Z * tt)
				sp.Transparency = 0.25 + 0.75 * k
			end)
		end
		VFXKit.impact(pos, CUT_EDGE, 2.8)
		VFXKit.shockRing(pos - V3(0, 2, 0), 18, CUT_EDGE, 0.5)
		VFXKit.shockRing(pos, 12, CUT_BLACK, 0.45, CFrame.Angles(math.pi / 2, 0, 0))
		for i = 1, (if low then 6 else 12) do
			local dv = V3(rand() - 0.5, (rand() - 0.5) * 0.8, rand() - 0.5).Unit
			VFXKit.streakLine(pos, dv, 10 + rand() * 12, if i % 2 == 0 then CUT_EDGE else CUT_BLACK, 0.3)
		end
		VFXKit.emit("Smoke", pos, if low then 6 else 14, CUT_BLACK)
		shake(pos, 1.6)
		if me then
			VFXKit.hitStop(0.1)
		end
		sfx(BOOM, pos, 0.9, 0.7)
		sfx(HIT, pos, 0.8, 0.6)
		task.delay(1.2, function()
			cleanup(token)
		end)
	end
end
