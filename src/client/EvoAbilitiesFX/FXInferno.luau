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

	-- ========== 9) INFERNO — Fenda do Abismo: reconstruida no modulo FXAbyss ==========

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
