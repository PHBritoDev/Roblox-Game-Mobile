--!nolint
-- Habilidades dos inimigos do Inferno (Area 3, rigados E05..E10). Servidor: tempo, posicao e dano.
-- Visual: EnemyAbilitiesFX/FXInfernoEnemy. Identidade do Inferno: energia NEGRA (nucleo preto, borda carmim-violeta,
-- relampagos negros), nunca o laranja do Vulcao.
local Workspace = game:GetService("Workspace")
local EA = require(script.Parent:WaitForChild("EnemyAbilities"))

local Terrain = Workspace.Terrain
local function carveCrater(pos, r, restoreAfter)
	pcall(function()
		local reg = Region3.new(pos - Vector3.new(r + 4, r + 4, r + 4), pos + Vector3.new(r + 4, r * 0.6, r + 4)):ExpandToGrid(4)
		local mats, occ = Terrain:ReadVoxels(reg, 4)
		Terrain:FillBall(pos + Vector3.new(0, r * 0.35, 0), r, Enum.Material.Air)
		Terrain:FillBall(pos - Vector3.new(0, r * 0.62, 0), r * 0.55, Enum.Material.Basalt)
		task.delay(restoreAfter, function()
			pcall(function()
				Terrain:WriteVoxels(reg, 4, mats, occ)
			end)
		end)
	end)
end

return function(api)
	local flat = EA.flat
	local V3 = Vector3.new
	local VOID = Color3.fromRGB(150, 40, 255)
	local function unitFlat(v, fallback)
		local f = flat(v)
		return if f.Magnitude > 0.05 then f.Unit else (fallback or V3(0, 0, -1))
	end
	local function ground(p)
		return EA.groundAt(V3(p.X, p.Y + 4, p.Z), api.groundYAt(p.X, p.Z))
	end
	local function blackFire(e, dur)
		return { kind = "BlackFire", dur = dur or 3, dps = e.spec.damage * 0.16 * api.enemyDamageMult(e), color = VOID }
	end

	-- =================================================================================
	-- 4.1 HABILIDADE 1 — ESPADA LANCADA E CORTE SOMBRIO (texto do criador): lanca uma das espadas no jogador; se
	-- acertar, teleporta IMEDIATAMENTE para tras dele ja com as duas espadas e desfere um enorme ataque sombrio em
	-- X; o golpe provoca uma explosao em formato de X. Energia negra com identidade propria.
	-- =================================================================================
	local TB = { wind = 0.32, speed = 115, life = 1.1, radius = 1.8, homing = 1.1, xLen = 22, xDmg = 1.7, xR = 11 }
	EA.register({
		id = "ThrownBlade",
		cooldown = 0,
		maxTime = 4.5,
		canStart = function(e, root)
			return root ~= nil
		end,
		run = function(ctx)
			local e = ctx.e
			local sk = e.sk
			ctx.onEnd = function()
				if e.model.Parent and e.model:GetAttribute("ActionState") == "Hidden" then
					e.model:SetAttribute("ActionState", "Chase")
				end
				e.model:SetAttribute("BladeOut", nil)
			end
			EA.faceTo(e, ctx:targetPos())
			api.playAnim(e, "Thrust", 1.2, true)
			ctx:fx("wind", { dur = TB.wind })
			if not ctx:at(TB.wind) then
				return
			end
			local from = e.root.Position + e.root.CFrame.LookVector * 2 + V3(0, e.H * 0.15, 0)
			local tp = ctx:targetPos()
			local v = (tp - from).Unit * TB.speed
			e.model:SetAttribute("BladeOut", "R")
			ctx:fx("throw", { from = from, vel = v, target = ctx.targetRoot and ctx.targetRoot.Parent or nil })
			local hitInfo = nil
			local done = false
			EA.spawnProjectile({
				pos = from, vel = v, radius = TB.radius, life = TB.life, homing = { target = ctx.targetRoot, rate = TB.homing },
				onPlayer = function(info, p)
					hitInfo = info
					done = true
					ctx:hitPlayer(info.player, 0.45, "blade", nil, false)
					ctx:fx("stab", { pos = p })
				end,
				onWorld = function(hit)
					done = true
					ctx:fx("stuck", { pos = hit.Position, n = hit.Normal })
				end,
				onExpire = function(p)
					done = true
					ctx:fx("stuck", { pos = p })
				end,
			})
			local t = ctx:elapsed()
			while not done do
				if not ctx:at(ctx:elapsed() + 0.03) then
					return
				end
				if ctx:elapsed() - t > TB.life + 0.2 then
					break
				end
			end
			if not hitInfo then
				-- errou: a lamina volta para a mao
				ctx:fx("recall", {})
				ctx:at(ctx:elapsed() + 0.45)
				e.model:SetAttribute("BladeOut", nil)
				ctx.recover = 0.35
				return
			end
			-- acertou: some e aparece atras do jogador com as duas espadas
			local r = hitInfo.root
			ctx:fx("vanish", { pos = e.root.Position })
			ctx:pose("Hidden")
			if not ctx:at(ctx:elapsed() + 0.12) then
				return
			end
			local look = unitFlat(r.CFrame.LookVector)
			local behind = r.Position - look * 6
			local g = api.groundYAt(behind.X, behind.Z)
			e.pos = V3(behind.X, g, behind.Z)
			local airH = math.max(0, r.Position.Y - g - e.H * 0.4)
			sk.jumpH = if airH > 2 then airH else nil
			EA.faceTo(e, r.Position)
			e.model:SetAttribute("BladeOut", nil)
			ctx:pose("Chase")
			ctx:fx("appear", { pos = e.root.Position })
			api.playAnim(e, "DualCross", 1.5, true)
			ctx.onEnd = function()
				sk.jumpH = nil
				if e.model.Parent and e.model:GetAttribute("ActionState") == "Hidden" then
					e.model:SetAttribute("ActionState", "Chase")
				end
				e.model:SetAttribute("BladeOut", nil)
			end
			if not ctx:at(ctx:elapsed() + 0.28) then
				return
			end
			local c = r.Position
			local dir = unitFlat(c - e.pos, look)
			ctx:fx("xslash", { pos = c, dir = dir, len = TB.xLen })
			for _, info in ipairs(EA.playersInSphere(c, TB.xR)) do
				if ctx:hitPlayer(info.player, TB.xDmg, "x", dir, true) then
					local st = blackFire(e, 3)
					EA.applyStatus(info.player, st.kind, st.dur, st.dps, st.color)
				end
			end
			if not ctx:at(ctx:elapsed() + 0.3) then
				return
			end
			ctx:fx("xboom", { pos = c, dir = dir, len = TB.xLen })
			for _, info in ipairs(EA.playersInSphere(c, TB.xR * 1.4)) do
				ctx:hitPlayer(info.player, 0.6, "xboom", unitFlat(info.root.Position - c, dir), true)
			end
			sk.jumpH = nil
			ctx:at(ctx:elapsed() + 0.35)
			ctx.recover = 0.4
		end,
	})

	-- =================================================================================
	-- 4.1 HABILIDADE 2 — ESPADA ABISSAL GIGANTE (texto do criador): 50% lanca UMA espada para o alto, ela cresce
	-- ~5x com a ponta brilhando em cor sombria e raios negros em volta, e e lancada no jogador; 50% o mesmo com AS
	-- DUAS. No chao: quebra do terreno, explosao media, fogo negro persistente, dano de impacto e dano extra no fogo.
	-- =================================================================================
	local GB = { toss = 0.45, grow = 0.75, aim = 0.45, speed = 150, scale = 5, impactR = 12, dmg = 1.7, fireR = 10, fireLife = 5.5 }
	EA.register({
		id = "AbyssGiantBlade",
		cooldown = 0,
		maxTime = 6,
		canStart = function(e, root)
			return root ~= nil
		end,
		run = function(ctx)
			local e = ctx.e
			local two = math.random() < 0.5
			ctx.onEnd = function()
				e.model:SetAttribute("BladeOut", nil)
			end
			EA.faceTo(e, ctx:targetPos())
			api.playAnim(e, "Rising", 1.1, true)
			if not ctx:at(0.25) then
				return
			end
			e.model:SetAttribute("BladeOut", if two then "B" else "R")
			local sides = if two then { "R", "L" } else { "R" }
			local tops = {}
			for i, s in ipairs(sides) do
				local side = e.root.CFrame.RightVector * (if s == "R" then 1 else -1) * (if two then 7 else 0)
				tops[i] = e.root.Position + V3(0, e.H + 26, 0) + side
			end
			ctx:fx("toss", { sides = sides, tops = tops, dur = GB.toss, grow = GB.grow, scale = GB.scale })
			if not ctx:at(0.25 + GB.toss + GB.grow) then
				return
			end
			-- mira (posicao real no instante), marca o chao e lanca; a segunda vem logo depois, onde o jogador for
			for i, s in ipairs(sides) do
				local tp = ctx:targetPos()
				local root = ctx.targetRoot
				local vel = if root and root.Parent then root.AssemblyLinearVelocity else Vector3.zero
				local spot = ground(tp + V3(vel.X, 0, vel.Z) * 0.35)
				ctx:fx("aim", { i = i, spot = spot, dur = GB.aim })
				if not ctx:at(ctx:elapsed() + GB.aim) then
					return
				end
				local T = (spot - tops[i]).Magnitude / GB.speed
				ctx:fx("launch", { i = i, from = tops[i], to = spot, dur = T })
				task.delay(T, function()
					if not e.alive then
						return
					end
					ctx:fx("impact", { i = i, pos = spot, r = GB.impactR })
					carveCrater(spot, GB.impactR * 0.4, 10)
					for _, info in ipairs(EA.playersInSphere(spot + V3(0, 2, 0), GB.impactR)) do
						ctx:hitPlayer(info.player, GB.dmg, "gb" .. i, unitFlat(info.root.Position - spot), true)
					end
					EA.addHazard({ pos = spot, r = GB.fireR, h = 6, dur = GB.fireLife, tick = 0.5, dps = e.spec.damage * 0.22 * api.enemyDamageMult(e),
						status = blackFire(e, 2.5) })
				end)
				if i < #sides then
					ctx:at(ctx:elapsed() + 0.3)
				end
			end
			ctx:at(ctx:elapsed() + 0.6)
			e.model:SetAttribute("BladeOut", nil)
			ctx.recover = 0.35
		end,
	})

	-- =================================================================================
	-- 4.2 HABILIDADE 1 — COMBO DE EXECUCAO AEREA (texto do criador): aparece atras do jogador e o lanca ao ceu;
	-- teleporta acima dele e golpeia, jogando-o contra o chao; o impacto quebra o terreno e o faz QUICAR de volta;
	-- nesse momento a espada e envolvida por fogo negro abissal; aparece atras e executa DEZ CORTES simultaneos na
	-- tela; termina com explosao mediana de fogo negro. Sequencia cinematografica fluida, nao golpes desconectados.
	-- =================================================================================
	local Progression = require(script.Parent:WaitForChild("Progression"))
	local AE = { launch = 120, slam = 230, bounce = 85, cuts = 10, cutDmg = 0.2, finDmg = 1.1, finR = 11, craterR = 14 }
	local function blink(ctx, e, at, faceTo, airH)
		local sk = e.sk
		local g = api.groundYAt(at.X, at.Z)
		e.pos = V3(at.X, g, at.Z)
		sk.jumpH = if airH and airH > 1 then airH else nil
		EA.faceTo(e, faceTo)
	end
	EA.register({
		id = "AerialExecutionCombo",
		cooldown = 0,
		maxTime = 9,
		canStart = function(e, root)
			return root ~= nil and flat(root.Position - e.pos).Magnitude < 45
		end,
		run = function(ctx)
			local e = ctx.e
			local sk = e.sk
			ctx.onEnd = function()
				sk.jumpH = nil
				if e.model.Parent and e.model:GetAttribute("ActionState") == "Hidden" then
					e.model:SetAttribute("ActionState", "Chase")
				end
				e.model:SetAttribute("AbyssBlade", nil)
			end
			local root = ctx.targetRoot
			local victimChar = root and root.Parent
			local player = ctx.player
			if not (root and victimChar) then
				return
			end
			local function hgt(p)
				return p.Y - api.groundYAt(p.X, p.Z) - e.H * 0.45
			end
			-- 1) some e surge ATRAS do jogador: corte ascendente que o lanca ao ceu
			ctx:fx("vanish", { pos = e.root.Position })
			ctx:pose("Hidden")
			if not ctx:at(0.18) then
				return
			end
			local look = unitFlat(root.CFrame.LookVector)
			blink(ctx, e, root.Position - look * 4.5, root.Position, hgt(root.Position))
			ctx:pose("Chase")
			ctx:fx("appear", { pos = e.root.Position })
			api.playAnim(e, "Rising", 1.6, true)
			if not ctx:at(0.38) then
				return
			end
			ctx:hitPlayer(player, 0.35, "up", nil, false)
			pcall(Progression.setFlying, player, false, "Combo")
			root.AssemblyLinearVelocity = V3(0, AE.launch, 0)
			ctx:fx("launch", { victim = victimChar, speed = AE.launch, dur = 0.3, pos = root.Position })
			-- 2) teleporta ACIMA dele e golpeia para baixo
			if not ctx:at(0.78) then
				return
			end
			ctx:fx("vanish", { pos = e.root.Position })
			local above = root.Position + V3(0, 6, 0) - look * 2
			blink(ctx, e, above, root.Position, hgt(above))
			ctx:fx("appear", { pos = e.root.Position })
			api.playAnim(e, "Overhead", 1.8, true)
			if not ctx:at(1.1) then
				return
			end
			ctx:hitPlayer(player, 0.6, "slam", nil, true)
			root.AssemblyLinearVelocity = V3(0, -AE.slam, 0)
			ctx:fx("slam", { victim = victimChar, speed = AE.slam, pos = root.Position })
			-- ele desce junto, rapido
			local fall0, tf = sk.jumpH or 0, ctx:elapsed()
			ctx.onTick = function(dt, t)
				local f = math.clamp((t - tf) / 0.5, 0, 1)
				sk.jumpH = fall0 * (1 - f * f)
			end
			-- 3) chao: cratera e QUIQUE de volta para o alto
			local deadline = ctx:elapsed() + 1.4
			while ctx:elapsed() < deadline do
				if not ctx:at(ctx:elapsed() + 0.04) then
					return
				end
				if not root.Parent then
					return
				end
				local gy = EA.groundAt(root.Position, api.groundYAt(root.Position.X, root.Position.Z), true).Y
				if root.Position.Y - gy < 4.2 then
					break
				end
			end
			local gp = EA.groundAt(root.Position + V3(0, 2, 0), api.groundYAt(root.Position.X, root.Position.Z))
			ctx:fx("crater", { pos = gp, r = AE.craterR })
			carveCrater(gp, AE.craterR * 0.4, 10)
			ctx:hitPlayer(player, 0.5, "ground", nil, false)
			root.AssemblyLinearVelocity = V3(0, AE.bounce, 0)
			ctx:fx("bounce", { victim = victimChar, speed = AE.bounce, dur = 0.22 })
			-- 4) espada envolta em fogo negro abissal
			ctx.onTick = nil
			sk.jumpH = nil
			e.model:SetAttribute("AbyssBlade", true)
			ctx:fx("ignite", {})
			if not ctx:at(ctx:elapsed() + 0.42) then
				return
			end
			-- 5) surge atras dele no alto do quique: DEZ CORTES (o tempo para por um instante)
			if not root.Parent then
				return
			end
			ctx:fx("vanish", { pos = e.root.Position })
			local lk = unitFlat(root.CFrame.LookVector, look)
			local behind = root.Position - lk * 5
			blink(ctx, e, behind, root.Position, hgt(behind))
			ctx:fx("appear", { pos = e.root.Position })
			api.playAnim(e, "Flurry", 1.6, true)
			ctx:fx("cuts", { victim = victimChar, pos = root.Position, n = AE.cuts, dir = lk })
			for i = 1, AE.cuts do
				if not ctx:at(ctx:elapsed() + 0.05) then
					return
				end
				if root.Parent then
					ctx:hitPlayer(player, AE.cutDmg, "cut" .. i, nil, false)
				end
			end
			if not ctx:at(ctx:elapsed() + 0.18) then
				return
			end
			-- 6) explosao mediana de fogo negro
			local p = if root.Parent then root.Position else e.root.Position
			ctx:fx("finale", { pos = p, r = AE.finR })
			for _, info in ipairs(EA.playersInSphere(p, AE.finR)) do
				if ctx:hitPlayer(info.player, AE.finDmg, "fin", unitFlat(info.root.Position - p), true) then
					local st = blackFire(e, 3.5)
					EA.applyStatus(info.player, st.kind, st.dur, st.dps, st.color)
				end
			end
			e.model:SetAttribute("AbyssBlade", nil)
			local f0, t1 = sk.jumpH or 0, ctx:elapsed()
			ctx.onTick = function(dt, t)
				local f = math.clamp((t - t1) / 0.4, 0, 1)
				sk.jumpH = f0 * (1 - f * f)
			end
			ctx:at(t1 + 0.5)
			ctx.onTick = nil
			sk.jumpH = nil
			ctx.recover = 0.35
		end,
	})

	-- =================================================================================
	-- 4.2 HABILIDADE 2 — COMPRESSAO GRAVITACIONAL (texto do criador): poder gravitacional pressiona o jogador contra
	-- o chao; voando, e derrubado. A mao do inimigo mostra a manipulacao, energia ROXA, o jogador reage comprimido,
	-- o chao quebra sob a pressao e a intensidade da gravidade e perceptivel. Nunca cair "sem explicacao".
	-- =================================================================================
	local GC = { tell = 0.7, crush = 1.8, tick = 0.3, tickDmg = 0.22, finDmg = 0.9, r = 9, range = 70 }
	EA.register({
		id = "GravityCompression",
		cooldown = 0,
		maxTime = 4.5,
		canStart = function(e, root)
			return root ~= nil and (root.Position - e.root.Position).Magnitude < GC.range
		end,
		run = function(ctx)
			local e = ctx.e
			local root = ctx.targetRoot
			local victimChar = root and root.Parent
			EA.faceTo(e, ctx:targetPos())
			api.playAnim(e, "Roar", 1.3 / (GC.tell + GC.crush), true)
			ctx:fx("tell", { victim = victimChar, dur = GC.tell, r = GC.r })
			ctx.onTick = function(dt)
				EA.faceTo(e, ctx:targetPos(), dt * 5)
			end
			if not ctx:at(GC.tell) then
				return
			end
			if not (root and root.Parent) then
				return
			end
			-- acertou quem ainda estiver no campo (o campo segue o alvo; sair dele exige dash no aviso)
			local inside = (flat(root.Position - ctx.lastTargetPos).Magnitude < GC.r * 2)
			pcall(Progression.setFlying, ctx.player, false, "Gravidade")
			root.AssemblyLinearVelocity = V3(0, -160, 0)
			ctx:fx("crush", { victim = victimChar, dur = GC.crush, r = GC.r })
			local n = math.floor(GC.crush / GC.tick)
			for i = 1, n do
				if not ctx:at(GC.tell + i * GC.tick) then
					return
				end
				if root.Parent then
					ctx:hitPlayer(ctx.player, GC.tickDmg, "g" .. i, nil, false)
				end
			end
			local gp = if root.Parent then EA.groundAt(root.Position + V3(0, 2, 0), api.groundYAt(root.Position.X, root.Position.Z)) else ctx.lastTargetPos
			ctx:fx("release", { pos = gp, r = GC.r })
			carveCrater(gp, GC.r * 0.45, 10)
			for _, info in ipairs(EA.playersInSphere(gp + V3(0, 2, 0), GC.r)) do
				ctx:hitPlayer(info.player, GC.finDmg, "gfin", nil, true)
			end
			ctx.onTick = nil
			ctx:at(GC.tell + GC.crush + 0.35)
			ctx.recover = 0.4
		end,
	})

	return {}

end
