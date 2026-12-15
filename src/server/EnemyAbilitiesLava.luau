--!nolint
-- Habilidades dos inimigos do Vulcao (Area 2, rigados E01..E04). Servidor: tempo, posicao e dano.
-- Visual: EnemyAbilitiesFX/FXLava. A animacao vem do repertorio do proprio rig (playAnim, sem dano do golpe).
local Workspace = game:GetService("Workspace")
local EA = require(script.Parent:WaitForChild("EnemyAbilities"))

return function(api)
	local flat = EA.flat
	local V3 = Vector3.new

	local function unitFlat(v, fallback)
		local f = flat(v)
		return if f.Magnitude > 0.05 then f.Unit else (fallback or V3(0, 0, -1))
	end
	local function ground(p)
		return EA.groundAt(V3(p.X, p.Y + 4, p.Z), api.groundYAt(p.X, p.Z))
	end

	-- =================================================================================
	-- E01 (Ticao Rachado) — ESPINHOS DE MAGMA
	-- Ergue a clava (antecipacao), crava no chao: o magma corre por baixo da terra em linha ate o jogador; cada ponto
	-- racha e brilha ANTES de o espinho de basalto romper (aviso justo). Depois o chao sob o jogador (onde ele
	-- estiver naquele instante) racha em estrela e um feixe de espinhos maiores rompe. A clava fica presa: janela
	-- de punicao. Nunca usado contra alvo no ar.
	-- =================================================================================
	local SP = { gap = 3.4, warn = 0.5, step = 0.085, markAt = 1.05, markWarn = 0.72, lineDmg = 0.75, coreDmg = 1.25, r = 2.3 }

	EA.register({
		id = "MagmaSpikes",
		cooldown = 0,
		maxTime = 6,
		canStart = function(e, root)
			if not root then
				return false
			end
			local gy = EA.groundAt(root.Position, api.groundYAt(root.Position.X, root.Position.Z), true).Y
			return root.Position.Y - gy < 5.5
		end,
		run = function(ctx)
			local e = ctx.e
			local tp = ctx:targetPos()
			EA.faceTo(e, tp)
			api.playAnim(e, "Overhead", 0.85, true)
			ctx:fx("raise", { dur = 0.62 })
			if not ctx:at(0.66) then
				return
			end
			local dir = unitFlat(ctx:targetPos() - e.pos, e.root.CFrame.LookVector)
			local slamP = ground(e.pos + dir * 4.2)
			ctx:fx("slam", { pos = slamP, dir = dir })
			for _, info in ipairs(EA.playersInSphere(slamP + V3(0, 1.2, 0), 3.2)) do
				ctx:hitPlayer(info.player, 0.55, "slam", dir, false)
			end
			-- linha: do impacto ate onde o jogador esta agora (maximo 8 espinhos)
			local tgt = ctx:targetPos()
			local d = flat(tgt - slamP).Magnitude
			local n = math.clamp(math.floor(d / SP.gap + 0.5), 2, 8)
			local line = {}
			local rel0 = ctx:elapsed()
			for i = 1, n do
				local p = ground(slamP + dir * (i * SP.gap))
				local w = rel0 + 0.05 + SP.step * (i - 1)
				table.insert(line, { pos = p, h = 3.6 + i * 0.32, warn = w, erupt = w + SP.warn })
			end
			ctx:fx("line", { from = slamP, dir = dir, spikes = line, t0 = Workspace:GetServerTimeNow() - ctx:elapsed() })
			local events = {}
			for _, s in ipairs(line) do
				table.insert(events, { t = s.erupt, s = s, key = "line", dmg = SP.lineDmg })
			end
			-- marca sob o jogador (posicao real no instante da marca)
			local marked = false
			local core = nil
			local function eruptAt(ev)
				local s = ev.s
				for _, info in ipairs(EA.playersInSphere(s.pos + V3(0, s.h * 0.45, 0), SP.r * (s.rk or 1))) do
					local kd = unitFlat(info.root.Position - s.pos, dir)
					ctx:hitPlayer(info.player, ev.dmg, ev.key, kd, ev.key == "core")
				end
			end
			local i = 1
			while i <= #events or not marked do
				local nextT = if i <= #events then events[i].t else math.huge
				if not marked and SP.markAt <= nextT then
					if not ctx:at(SP.markAt) then
						return
					end
					marked = true
					local tp2 = ctx:targetPos()
					local gp = ground(tp2)
					-- so marca se o alvo ainda esta perto do chao e ao alcance (nao persegue no ar)
					if tp2.Y - gp.Y < 6 and flat(gp - e.pos).Magnitude < 34 then
						core = { pos = gp, h = 7.5, rk = 1.45, erupt = SP.markAt + SP.markWarn }
						ctx:fx("mark", { pos = gp, warn = SP.markWarn, at = core.erupt, dir = dir, h = core.h, t0 = Workspace:GetServerTimeNow() - ctx:elapsed() })
						table.insert(events, { t = core.erupt, s = core, key = "core", dmg = SP.coreDmg })
						table.sort(events, function(a, b)
							return a.t < b.t
						end)
					end
				else
					local ev = events[i]
					i += 1
					if not ctx:at(ev.t) then
						return
					end
					eruptAt(ev)
				end
			end
			-- clava presa no chao: o inimigo fica exposto um instante
			ctx:at(ctx:elapsed() + 0.45)
			ctx.recover = 0.5
		end,
	})

	-- =================================================================================
	-- E02 (Brutamontes de Magma) — COMBUSTAO AZUL
	-- Ruge e o magma do corpo esquenta ate ficar AZUL (mais quente que o laranja do Vulcao): onda de calor curta
	-- ao acender; por 9 s o corpo e o machado ardem em chama azul. Golpes acendem o jogador (Queimadura Azul),
	-- ficar colado nele transmite o fogo e as pegadas deixam rastro de chama azul que queima quem pisar.
	-- =================================================================================
	local BLUE = Color3.fromRGB(80, 160, 255)
	local BC = { dur = 9, blastR = 7, near = 5.2, nearTime = 0.5, burnDur = 3.5, trailStep = 3.2, trailLife = 3.5 }

	local function blueStatus(e, dur)
		return { kind = "BlueBurn", dur = dur or BC.burnDur, dps = e.spec.damage * 0.16 * api.enemyDamageMult(e), color = BLUE }
	end

	local trailN = 0
	local function blueLoop(e, untilT)
		local lastTrail = e.pos
		local contact = {}
		while e.alive and e.model.Parent and os.clock() < untilT and e.blueUntil == untilT do
			task.wait(0.2)
			local root = e.root
			-- transmissao por proximidade
			local seen = {}
			for _, info in ipairs(EA.playersInSphere(root.Position, BC.near)) do
				seen[info.player] = true
				contact[info.player] = (contact[info.player] or 0) + 0.2
				if contact[info.player] >= BC.nearTime then
					contact[info.player] = 0
					local st = blueStatus(e, 2.5)
					EA.applyStatus(info.player, st.kind, st.dur, st.dps, st.color)
				end
			end
			for p in pairs(contact) do
				if not seen[p] then
					contact[p] = nil
				end
			end
			-- rastro de chama nas pegadas (so no chao)
			if (e.airHeight or 0) < 0.5 and flat(e.pos - lastTrail).Magnitude >= BC.trailStep then
				lastTrail = e.pos
				local gp = ground(e.pos)
				trailN += 1
				EA.addHazard({ pos = gp, r = 2.2, h = 4, dur = BC.trailLife, tick = 0.5, dps = 0, status = blueStatus(e, 2) })
				api.vfxAll("EnemyAb", gp, BLUE, "BlueCombustion:trail", {
					token = "BCT" .. trailN, pos = gp, life = BC.trailLife, t = Workspace:GetServerTimeNow(),
				})
			end
		end
		if e.blueUntil == untilT then
			e.blueUntil = nil
			if e.model.Parent then
				e.model:SetAttribute("BlueFire", nil)
			end
		end
	end

	EA.register({
		id = "BlueCombustion",
		cooldown = 0,
		maxTime = 4,
		canStart = function(e)
			return (e.blueUntil or 0) < os.clock()
		end,
		run = function(ctx)
			local e = ctx.e
			EA.faceTo(e, ctx:targetPos())
			api.playAnim(e, "Roar", 0.9, true)
			ctx:fx("charge", { dur = 0.62 })
			if not ctx:at(0.62) then
				return
			end
			local untilT = os.clock() + BC.dur
			e.blueUntil = untilT
			e.model:SetAttribute("BlueFire", Workspace:GetServerTimeNow() + BC.dur)
			ctx:fx("ignite", { r = BC.blastR })
			ctx:hitSphere(e.root.Position, BC.blastR, 0.45, "blast", { push = true, status = blueStatus(e) })
			task.spawn(blueLoop, e, untilT)
			ctx:at(1.35)
			ctx.recover = 0.2
		end,
	})

	-- golpe comum do rig acertou: com a combustao ativa, acende o jogador
	return {
		onEnemyHit = function(e, player)
			if (e.blueUntil or 0) > os.clock() then
				local st = blueStatus(e)
				EA.applyStatus(player, st.kind, st.dur, st.dps, st.color)
			end
		end,
	}
end
