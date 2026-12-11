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

	-- ========== 7) INFERNO — Espinhos Negros ==========
	-- Referencias: espinhos procedurais com tamanho/orientacao variados que "emergem" por dissolve, e um tremor de camera
	-- por espinho com uma marca secundaria no impacto (breakdown de spikes do 80.lv); projeteis sombrios envoltos em
	-- vapor com rastro (packs de dark magic). Aqui: a cauda se ergue sobre as costas como a de um escorpiao enquanto uma
	-- aura negra envolve o corpo; 5 espinhos de obsidiana se CRISTALIZAM da fumaca em leque acima da ponta da cauda
	-- (sempre atras/acima do corpo, nunca atravessando), e a chicotada da cauda os dispara em sequencia. No impacto, o
	-- chao irrompe em espinhos negros menores.

	-- espinho de obsidiana: secao em cruz (4 cunhas = 2 laminas cruzadas afinando ate a ponta), nervura carmesim por
	-- dentro, farpas na base; 'k' cristaliza (cresce da base para a ponta)
	local function thorn(token, L, W)
		local T = { L = L, W = W, parts = {} }
		local function mk(props)
			local p = own(token, part(props))
			table.insert(T.parts, p)
			return p
		end
		T.w = {}
		for i = 1, 4 do
			local p = mk({ Size = V3(1, 1, 1), Color = OBSIDIAN, Material = Enum.Material.SmoothPlastic, Reflectance = 0.3, Transparency = 1 })
			p.Material = Enum.Material.SmoothPlastic
			local wm = Instance.new("SpecialMesh")
			wm.MeshType = Enum.MeshType.Wedge
			wm.Parent = p
			T.w[i] = p
		end
		T.vein = mk({ Size = V3(1, 1, 1), Color = CRIMSON, Transparency = 1 })
		T.barbs = {}
		for i = 1, 2 do
			local p = mk({ Size = V3(1, 1, 1), Color = OBSIDIAN, Material = Enum.Material.SmoothPlastic, Transparency = 1 })
			p.Material = Enum.Material.SmoothPlastic
			local wm = Instance.new("SpecialMesh")
			wm.MeshType = Enum.MeshType.Wedge
			wm.Parent = p
			T.barbs[i] = p
		end
		-- base = ponto de tras; dir = para onde aponta; k = cristalizacao; a = opacidade
		function T.set(base, dir, k, a)
			local u = dir.Unit
			local s = u:Cross(V3(0, 1, 0))
			s = if s.Magnitude > 0.05 then s.Unit else u:Cross(V3(1, 0, 0)).Unit
			local n = s:Cross(u)
			local len = math.max(0.1, L * k)
			local w = W * (0.35 + 0.65 * k)
			local mid = base + u * (len * 0.5)
			T.tip = base + u * len
			-- duas laminas cruzadas: plano (s,u) e plano (n,u); cada lamina = 2 cunhas lado a lado com a ponta em +u
			local planes = { { s, n }, { n, -s } }
			for pi, pl in ipairs(planes) do
				local ax, nr = pl[1], pl[2]
				local wa, wb = T.w[pi * 2 - 1], T.w[pi * 2]
				wa.Size = V3(w * 0.2, w * 0.5, len)
				wb.Size = V3(w * 0.2, w * 0.5, len)
				wa.CFrame = CFrame.fromMatrix(mid + ax * (w * 0.25), -nr, ax, -u)
				wb.CFrame = CFrame.fromMatrix(mid - ax * (w * 0.25), nr, -ax, -u)
				wa.Transparency = 1 - a
				wb.Transparency = 1 - a
			end
			T.vein.Size = V3(w * 0.12, w * 0.12, len * 0.8)
			T.vein.CFrame = CFrame.fromMatrix(base + u * (len * 0.45), s, n, -u)
			T.vein.Transparency = 1 - a * 0.85
			for i, b in ipairs(T.barbs) do
				local sd = if i == 1 then 1 else -1
				local bp = base + u * (len * 0.22) + s * sd * w * 0.45
				local bd = (-u * 0.7 + s * sd * 0.7).Unit
				b.Size = V3(w * 0.12, w * 0.3, w * 0.9) * k
				b.CFrame = CFrame.lookAt(bp, bp + bd) * CFrame.Angles(0, math.pi, 0)
				b.Transparency = 1 - a
			end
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

	local function tailTip(char)
		local b = boneCF(char, "Tail5") or boneCF(char, "Tail4") or boneCF(char, "Tail3")
		local root = rootOf(char)
		if not root then
			return Vector3.zero
		end
		local p = if b then b.Position else (root.CFrame * CF(0, 3, 3.5)).Position
		-- nunca dentro do corpo: empurra a origem para fora, atras/acima do tronco
		local back = -root.CFrame.LookVector
		local rel = p - root.Position
		if rel:Dot(back) < 2.2 then
			p += back * (2.2 - rel:Dot(back))
		end
		return p
	end

	-- espinho de chao: irrompe e afunda (marca do impacto)
	local function groundThorns(token, g, n, r, low)
		for i = 1, n do
			local ang = i / n * math.pi * 2 + rand() * 0.5
			local dir = (V3(cos(ang), 0, sin(ang)) * (0.5 + rand() * 0.4) + V3(0, 1, 0)).Unit
			local base = g + V3(cos(ang), 0, sin(ang)) * (r * (0.2 + rand() * 0.5)) - V3(0, 0.3, 0)
			local T = thorn(token, 2.2 + rand() * 2.2, 0.7 + rand() * 0.4)
			every(token, 1.3, function(a, _, t)
				local k = 1 - (1 - clamp(t / 0.08, 0, 1)) ^ 3
				local sink = clamp((a - 0.7) / 0.3, 0, 1)
				T.set(base - dir * (sink * T.L), dir, k, 1 - sink * 0.6)
			end, function()
				for _, p in ipairs(T.parts) do
					p:Destroy()
				end
			end)
		end
		local mk, ml = VFXKit.plane("ThornScar", CF(g + V3(0, 0.08, 0)) * CFrame.Angles(0, rand() * 6, 0), Vector2.new(r * 1.6, r * 1.6), TEX.Crack, CRIMSON, 1.2)
		VFXKit.animate(mk, 1.4, function(a)
			for _, img in ipairs(ml) do
				img.ImageTransparency = 0.35 + 0.65 * a
			end
		end)
	end

	FX["ShadowTailSpikes:whip"] = function(d, token)
		local char = d.char
		local c = castOf(token)
		local low = lowQ()
		local n = tonumber(d.n) or 5
		local coil = tonumber(d.coil) or 0.7
		local root = rootOf(char)
		if not root then
			return
		end
		-- aura negra: contorno escuro com borda carmesim, fumaca subindo do corpo e circulo sombrio no chao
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
		local wisps = own(token, emitter(root, {
			Texture = TEX.AuraWisp or TEX.Glow, Color = ColorSequence.new(CRIMSON, Color3.fromRGB(60, 0, 30)), Size = ns(0.6, 0), Lifetime = NumberRange.new(0.5, 0.8),
			Rate = 0, Speed = NumberRange.new(2, 5), Acceleration = V3(0, 8, 0), LightEmission = 0.8, Brightness = 2, Shape = Enum.ParticleEmitterShape.Box,
		}))
		local g = V3(root.Position.X, gY(root.Position, char), root.Position.Z)
		local circ, cl = VFXKit.plane("ShadowCircle", CF(g + V3(0, 0.1, 0)), Vector2.new(4, 4), TEX.Ring, CRIMSON, 1.4)
		own(token, circ)
		-- espinhos se cristalizam em leque acima da ponta da cauda
		local spikes = {}
		for i = 1, n do
			spikes[i] = { T = thorn(token, 6.5, 1.5), off = (i - (n + 1) / 2) }
		end
		c.data.spikes = spikes
		local function slotOf(i, t)
			local rp = rootOf(char)
			local tip = tailTip(char)
			local look = if rp then rp.CFrame.LookVector else V3(0, 0, -1)
			local side = look:Cross(V3(0, 1, 0)).Unit
			local S = spikes[i]
			local up = V3(0, 1, 0)
			-- coroa em arco acima da ponta da cauda (atras da cabeca): nunca toca o corpo
			local ang = S.off * 0.42
			local center = tip + up * 3.2
			local pos = center + (side * math.sin(ang) + up * math.cos(ang)) * 3.6 + V3(0, sin(t * 3 + i) * 0.15, 0)
			return pos, look
		end
		c.data.slotOf = slotOf
		sfx(WHOOSH, root.Position, 0.5, 0.45)
		local crystAcc = 0
		every(token, coil + 0.6, function(_, dt, t)
			local a = clamp(t / coil, 0, 1)
			hl.FillTransparency = 1 - 0.45 * a
			hl.OutlineTransparency = 1 - 0.9 * a
			aura.Rate = (if low then 8 else 20) * a
			wisps.Rate = (if low then 4 else 12) * a
			local rp = rootOf(char)
			local gg = if rp then V3(rp.Position.X, g.Y, rp.Position.Z) else g
			local s = 6 + 10 * a
			circ.Size = V3(s, 0.05, s)
			circ.CFrame = CF(gg + V3(0, 0.1, 0)) * CFrame.Angles(0, -t * 1.5, 0)
			for _, img in ipairs(cl) do
				img.ImageTransparency = 0.9 - 0.45 * a
			end
			for i, S in ipairs(spikes) do
				if not S.fired then
					local pos, look = slotOf(i, t)
					local k = clamp((t - 0.1 - (i - 1) * 0.07) / 0.35, 0, 1)
					local e = 1 - (1 - k) ^ 2
					-- aponta para frente/para baixo, na direcao do alvo
					local dir = (look + V3(0, -0.15, 0)).Unit
					S.T.set(pos - dir * (S.T.L * 0.5), dir, math.max(0.02, e), e)
					S.pos, S.dir = pos, dir
				end
			end
			-- fumaca sendo sugada para dentro de cada espinho enquanto ele se forma
			crystAcc += dt
			if t < coil and crystAcc > (if low then 0.12 else 0.05) then
				crystAcc = 0
				local S = spikes[rand(1, #spikes)]
				if S.pos then
					VFXKit.emit("Smoke", S.pos + V3(rand() * 2 - 1, rand() * 2 - 1, rand() * 2 - 1) * 1.5, 1, SHADOW)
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
		c.keep = true -- os espinhos cravados e as marcas duram alem da trava
		task.delay(travel + 2.4, function()
			cleanup(token)
		end)
		sfx(SWING, (rootOf(char) or { Position = Vector3.zero }).Position, 0.7, 0.55)
		for i, g in ipairs(d.goals or {}) do
			local S = spikes[i]
			if not S then
				S = { T = thorn(token, 6.5, 1.5) }
				local tip = tailTip(char)
				S.pos, S.dir = tip + V3(0, 2, 0), (g - tip).Unit
			end
			task.delay((i - 1) * 0.05, function()
				if not casts[token] then
					return
				end
				S.fired = true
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
				every(token, travel, function(a)
					local e = a * a * (3 - 2 * a)
					local p = from:Lerp(g, e) + side * sin(a * math.pi) * (1 - a)
					local dv = p - prev
					prev = p
					local dir = if dv.Magnitude > 1e-3 then dv.Unit else S.dir
					S.T.set(p - dir * S.T.L, dir, 1, 1)
					host.CFrame = CF(p)
				end, function()
					vapor.Enabled = false
					-- crava: fica preso um instante, o chao irrompe em espinhos menores e tudo vira fumaca
					local gg = V3(g.X, gY(g), g.Z)
					groundThorns(token, gg, if low then 3 else 5, 4, low)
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
end
