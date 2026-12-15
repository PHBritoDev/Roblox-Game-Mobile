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
	-- 15/12: tamanho triplicado a pedido do criador (espinhos ~11-17 studs, nucleo ~21)
	local SP = { gap = 7, warn = 0.55, step = 0.11, markAt = 1.15, markWarn = 0.8, lineDmg = 0.8, coreDmg = 1.35, r = 5.2, size = 3 }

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
			for _, info in ipairs(EA.playersInSphere(slamP + V3(0, 1.2, 0), 4.5)) do
				ctx:hitPlayer(info.player, 0.55, "slam", dir, false)
			end
			-- linha: do impacto ate onde o jogador esta agora (maximo 8 espinhos)
			local tgt = ctx:targetPos()
			local d = flat(tgt - slamP).Magnitude
			local n = math.clamp(math.floor(d / SP.gap + 0.5), 2, 17) -- alcance 3x (ate ~120 studs)
			local line = {}
			local rel0 = ctx:elapsed()
			for i = 1, n do
				local p = ground(slamP + dir * (i * SP.gap))
				local w = rel0 + 0.05 + SP.step * (i - 1)
				table.insert(line, { pos = p, h = (3.6 + i * 0.32) * SP.size, w = (1.35 + i * 0.06) * SP.size, warn = w, erupt = w + SP.warn })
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
					if tp2.Y - gp.Y < 6 and flat(gp - e.pos).Magnitude < 125 then
						core = { pos = gp, h = 7 * SP.size, rk = 1.3, erupt = SP.markAt + SP.markWarn }
						ctx:fx("mark", { pos = gp, warn = SP.markWarn, at = core.erupt, dir = dir, h = core.h, k = SP.size, t0 = Workspace:GetServerTimeNow() - ctx:elapsed() })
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
	local BC = { dur = 9, blastR = 14, near = 8, nearTime = 0.5, burnDur = 3.5, trailStep = 3.2, trailLife = 3.5 }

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
				local prevG = ground(lastTrail)
				lastTrail = e.pos
				local gp = ground(e.pos)
				trailN += 1
				EA.addHazard({ pos = gp, r = 2.2, h = 4, dur = BC.trailLife, tick = 0.5, dps = 0, status = blueStatus(e, 2) })
				api.vfxAll("EnemyAb", gp, BLUE, "BlueCombustion:trail", {
					token = "BCT" .. trailN, pos = gp, prev = prevG, life = BC.trailLife, t = Workspace:GetServerTimeNow(),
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

	-- =================================================================================
	-- E01 (Ticao Rachado) — RASPAO DE BRASAS
	-- Avanca raspando a clava no chao tres vezes; cada raspao arranca um leque de brasas de carvao que voam baixo
	-- em direcao ao jogador (projeteis reais: batem em arvores/rochas). Acerto = queimadura curta. Pressao a
	-- media distancia (os Espinhos cobrem a longa; o combo cobre a curta).
	-- =================================================================================
	local BURN = Color3.fromRGB(255, 140, 40)
	local RB = { scrapes = 3, gap = 0.42, first = 0.3, per = 5, cone = 38, speed = 62, grav = 26, dmg = 0.32, burn = 2.2 }
	EA.register({
		id = "EmberScrape",
		cooldown = 0,
		maxTime = 4,
		canStart = function(e, root)
			return root ~= nil
		end,
		run = function(ctx)
			local e = ctx.e
			local shotN = 0
			for s = 1, RB.scrapes do
				local tS = RB.first + (s - 1) * RB.gap
				-- o quadro de contato do E01_Sweep (0.22 s do clipe) cai no instante do raspao
				if not ctx:at(tS - 0.14) then
					return
				end
				EA.faceTo(e, ctx:targetPos())
				api.playAnim(e, "E01_Sweep", 1.3, true)
				if not ctx:at(tS) then
					return
				end
				local tp = ctx:targetPos()
				local dir = unitFlat(tp - e.pos, e.root.CFrame.LookVector)
				local side = V3(-dir.Z, 0, dir.X)
				local origin = ground(e.pos + dir * 3.2) + V3(0, 0.9, 0)
				-- mira um pouco acima do chao do jogador: as brasas voam baixas e caem
				local dy = (tp.Y - origin.Y)
				local shots = {}
				for k = 1, RB.per do
					local ang = math.rad(((k - 1) / (RB.per - 1) - 0.5) * RB.cone + (math.random() - 0.5) * 6)
					local d = (dir * math.cos(ang) + side * math.sin(ang)).Unit
					local v = d * RB.speed * (0.9 + math.random() * 0.2) + V3(0, 7 + dy * 0.6, 0)
					shotN += 1
					local id = shotN
					table.insert(shots, { id = id, pos = origin, vel = v })
					EA.spawnProjectile({
						pos = origin, vel = v, radius = 0.6, life = 0.9, gravity = RB.grav,
						onPlayer = function(info, pos)
							if ctx:hitPlayer(info.player, RB.dmg, "s" .. s, dir, false) then
								EA.applyStatus(info.player, "Burn", RB.burn, e.spec.damage * 0.12 * api.enemyDamageMult(e), BURN)
							end
							api.vfxAll("EnemyAb", pos, BURN, "EmberScrape:pop", { token = ctx.token, id = id, pos = pos, player = true })
						end,
						onWorld = function(hit)
							api.vfxAll("EnemyAb", hit.Position, BURN, "EmberScrape:pop", { token = ctx.token, id = id, pos = hit.Position, n = hit.Normal })
						end,
						onExpire = function(pos)
							api.vfxAll("EnemyAb", pos, BURN, "EmberScrape:pop", { token = ctx.token, id = id, pos = pos, fizzle = true })
						end,
					})
				end
				ctx:fx("scrape", { pos = origin - V3(0, 0.9, 0), dir = dir, shots = shots, grav = RB.grav, i = s })
				-- passo a frente entre os raspoes
				api.moveWithObstacleAvoidance(e, dir, 22, 0.12)
			end
			ctx:at(RB.first + RB.scrapes * RB.gap + 0.35)
			ctx.recover = 0.35
		end,
	})

	-- =================================================================================
	-- E02 (Brutamontes) — PAREDE DE FOGO
	-- Ergue o machado e o fogo se acumula na lamina (aviso: machado incandescente, chao brilhando sob ele);
	-- desce o golpe e solta uma onda alta de fogo que corre pelo chao ate o jogador. A onda tem volume (colunas de
	-- chama de alturas diferentes, crista que rola) e para ao bater em arvore/rocha. Pular por cima ou dash lateral
	-- evita. Com a Combustao Azul ativa, a onda sai azul.
	-- =================================================================================
	local FW = { charge = 1.25, speed = 46, life = 2.2, width = 30, height = 22, dmg = 1.4 }
	EA.register({
		id = "FireWall",
		cooldown = 0,
		maxTime = 5,
		canStart = function(e, root)
			return root ~= nil
		end,
		run = function(ctx)
			local e = ctx.e
			EA.faceTo(e, ctx:targetPos())
			api.playAnim(e, "M_E02_Machadada", 0.69, true) -- golpe do clipe (0.94 s) cai no fim da carga
			local blue = (e.blueUntil or 0) > os.clock()
			ctx:fx("charge", { dur = FW.charge, blue = blue })
			-- acompanha o alvo durante a carga (giro limitado)
			ctx.onTick = function(dt, t)
				if t < FW.charge - 0.15 then
					EA.faceTo(e, ctx:targetPos(), dt * 3)
				end
			end
			if not ctx:at(FW.charge) then
				return
			end
			ctx.onTick = nil
			local dir = unitFlat(e.root.CFrame.LookVector)
			local side = V3(-dir.Z, 0, dir.X)
			local start = ground(e.pos + dir * 4)
			ctx:fx("wave", { pos = start, dir = dir, speed = FW.speed, life = FW.life, w = FW.width, h = FW.height, blue = blue })
			local t0 = ctx:elapsed()
			local p = start
			local stopped = false
			while true do
				if not ctx:at(ctx:elapsed() + 0.05) then
					return
				end
				local lt = ctx:elapsed() - t0
				if lt >= FW.life then
					break
				end
				local np = start + dir * (FW.speed * lt)
				-- bateu em obstaculo alto: a onda arrebenta ali
				local hit = EA.raycast(p + V3(0, 3, 0), np - p + dir * 1.5)
				if hit then
					ctx:fx("crash", { pos = hit.Position, dir = dir, blue = blue })
					stopped = true
					break
				end
				p = ground(np)
				for k = -2, 2 do
					local c = p + side * (k * FW.width / 5) + V3(0, FW.height * 0.35, 0)
					for _, info in ipairs(EA.playersInSphere(c, FW.width / 10 + 1.2)) do
						if info.root.Position.Y - p.Y < FW.height * 0.85 then
							if ctx:hitPlayer(info.player, FW.dmg, "wave", dir, true) then
								if blue then
									local st = blueStatus(e)
									EA.applyStatus(info.player, st.kind, st.dur, st.dps, st.color)
								else
									EA.applyStatus(info.player, "Burn", 3, e.spec.damage * 0.14 * api.enemyDamageMult(e), BURN)
								end
							end
						end
					end
				end
			end
			if not stopped then
				ctx:fx("fade", {})
			end
			ctx.recover = 0.3
		end,
	})

	-- =================================================================================
	-- E03 (Colosso da Erupcao, mini boss) — METEORO INTERCEPTADOR
	-- So contra alvo no ar. Ergue a lamina ao ceu: um ponto incandescente rasga as nuvens acima e atras do jogador
	-- (aviso). O meteoro cai mirando ONDE o jogador vai estar (antecipa a velocidade dele) e corrige pouco a rota:
	-- da para escapar mudando de direcao. Acerto = explosao no ar; erro = cratera em chamas no chao.
	-- =================================================================================
	-- escala grande (pedido do criador: nada minusculo; referencia = poderes das evolucoes)
	local MT = { call = 0.85, height = 130, speed = 130, homing = 1.3, radius = 9, blast = 26, dmg = 1.7, fireR = 18, fireLife = 5, size = 16 }
	local function airborne(root, minH)
		if not root then
			return false
		end
		local gy = EA.groundAt(root.Position, api.groundYAt(root.Position.X, root.Position.Z), true).Y
		return root.Position.Y - gy > (minH or 7)
	end
	EA.register({
		id = "MeteorIntercept",
		cooldown = 0,
		maxTime = 6,
		canStart = function(e, root)
			return airborne(root, 7)
		end,
		run = function(ctx)
			local e = ctx.e
			EA.faceTo(e, ctx:targetPos())
			api.playAnim(e, "Rising", 0.55, true)
			local tp = ctx:targetPos()
			local away = unitFlat(tp - e.pos, e.root.CFrame.LookVector)
			local sky = tp + V3(0, MT.height, 0) - away * 30 + V3(-away.Z, 0, away.X) * (math.random() * 30 - 15)
			ctx:fx("call", { sky = sky, dur = MT.call })
			if not ctx:at(MT.call) then
				return
			end
			-- interceptacao: posicao prevista do alvo no tempo de voo (duas iteracoes)
			local root = ctx.targetRoot
			local vel = if root and root.Parent then root.AssemblyLinearVelocity else Vector3.zero
			local aim = ctx:targetPos()
			for _ = 1, 2 do
				local T = (aim - sky).Magnitude / MT.speed
				aim = ctx:targetPos() + vel * math.min(T, 1.2)
			end
			local v = (aim - sky).Unit * MT.speed
			local function boom(pos, air)
				ctx:fx("boom", { pos = pos, air = air, r = MT.blast })
				for _, info in ipairs(EA.playersInSphere(pos, MT.blast)) do
					local kd = unitFlat(info.root.Position - pos, away)
					if ctx:hitPlayer(info.player, MT.dmg, "meteor", kd, true) then
						EA.applyStatus(info.player, "Burn", 3.5, e.spec.damage * 0.1 * api.enemyDamageMult(e), BURN)
					end
				end
				if not air then
					pos = EA.groundAt(pos + V3(0, 2, 0), api.groundYAt(pos.X, pos.Z))
					EA.addHazard({ pos = pos, r = MT.fireR, h = 6, dur = MT.fireLife, tick = 0.5, dps = 0,
						status = { kind = "Burn", dur = 2, dps = e.spec.damage * 0.1 * api.enemyDamageMult(e), color = BURN } })
				end
			end
			ctx:fx("fall", { from = sky, vel = v, homing = MT.homing, size = MT.size, target = if root then root.Parent else nil })
			local done = false
			EA.spawnProjectile({
				pos = sky, vel = v, radius = MT.radius, life = 2.6, homing = { target = root, rate = MT.homing },
				onPlayer = function(info, pos)
					done = true
					boom(pos, true)
				end,
				onWorld = function(hit)
					done = true
					boom(hit.Position, false)
				end,
				onExpire = function(pos)
					done = true
					boom(EA.groundAt(pos, api.groundYAt(pos.X, pos.Z)), false)
				end,
			})
			ctx.recover = 0.3
			-- o efeito (cratera) continua depois que o Colosso volta a lutar
			local t = ctx:elapsed()
			while not done and ctx:at(t + 0.1) do
				t += 0.1
				if t > MT.call + 2.7 then
					break
				end
			end
		end,
	})

	-- =================================================================================
	-- E03 — EXECUCAO AEREA (so contra jogador voando). Texto do criador: "se teleportara acima do jogador e
	-- desferira um ataque extremamente poderoso com a espada, jogando-o contra o chao" + quebra do solo,
	-- fragmentos, impacto forte, energia; o jogador cai dentro da arena. Alcance 4x (pedido de 15/12).
	-- =================================================================================
	local AX = { gather = 0.45, hidden = 0.32, maxD = 160, maxH = 220, hitR = 17, dmg = 1.9, slam = 230, craterR = 26, craterDmg = 0.8 }
	EA.register({
		id = "MagmaExecution",
		cooldown = 0,
		maxTime = 7,
		canStart = function(e, root)
			if not airborne(root, 10) then
				return false
			end
			local gy = api.groundYAt(root.Position.X, root.Position.Z)
			return root.Position.Y - gy < AX.maxH and flat(root.Position - e.pos).Magnitude < AX.maxD
		end,
		run = function(ctx)
			local e = ctx.e
			local sk = e.sk
			ctx.onEnd = function()
				sk.jumpH = nil
				if e.model.Parent and e.model:GetAttribute("ActionState") == "Hidden" then
					e.model:SetAttribute("ActionState", "Chase")
				end
			end
			EA.faceTo(e, ctx:targetPos())
			api.playAnim(e, "Bash", 0.6, true)
			ctx:fx("gather", { dur = AX.gather })
			if not ctx:at(AX.gather) then
				return
			end
			ctx:fx("vanish", { pos = e.root.Position })
			ctx:pose("Hidden")
			if not ctx:at(AX.gather + AX.hidden) then
				return
			end
			-- reaparece acima do jogador (um pouco atras dele, de frente para ele)
			local hoverUp = e.H * 0.55
			local function place()
				local tp = ctx:targetPos()
				local back = unitFlat(e.pos - tp, V3(0, 0, 1))
				local p = tp + back * 3
				local gy = api.groundYAt(p.X, p.Z)
				e.pos = V3(p.X, gy, p.Z)
				sk.jumpH = math.max(0, tp.Y + hoverUp - gy - (e.hipOffset or 0))
				EA.faceTo(e, tp)
			end
			place()
			ctx.onTick = function()
				place()
			end
			ctx:pose("Chase")
			ctx:fx("appear", { pos = ctx:targetPos() + V3(0, hoverUp, 0) })
			api.playAnim(e, "Overhead", 1.7, true)
			local strikeT = AX.gather + AX.hidden + 0.36
			if not ctx:at(strikeT) then
				return
			end
			ctx.onTick = nil
			local look = unitFlat(e.root.CFrame.LookVector)
			local c = e.root.Position + look * 4 - V3(0, e.H * 0.35, 0)
			ctx:fx("cut", { pos = c, dir = look })
			local victim = nil
			for _, info in ipairs(EA.playersInSphere(c, AX.hitR)) do
				if ctx:hitPlayer(info.player, AX.dmg, "exec", nil, true) then
					victim = victim or info
					-- direto para baixo (nao sai do territorio): a queda e vertical
					info.root.AssemblyLinearVelocity = V3(0, -AX.slam, 0)
					ctx:fx("smash", { victim = info.player.Character, speed = AX.slam })
				end
			end
			-- ele despenca logo depois
			local fallFrom = sk.jumpH or 0
			local t0 = ctx:elapsed()
			ctx.onTick = function(dt, t)
				local f = math.clamp((t - t0 - 0.15) / 0.55, 0, 1)
				sk.jumpH = fallFrom * (1 - f * f)
			end
			-- impacto do jogador no chao: quando o corpo chegar ao solo (ou no limite de tempo)
			if victim then
				local deadline = ctx:elapsed() + 1.6
				while ctx:elapsed() < deadline do
					if not ctx:at(ctx:elapsed() + 0.05) then
						return
					end
					local r = victim.root
					if not r.Parent then
						break
					end
					local g = EA.groundAt(r.Position, api.groundYAt(r.Position.X, r.Position.Z), true)
					if r.Position.Y - g.Y < 4.5 then
						break
					end
				end
				local r = victim.root
				local g = EA.groundAt(r.Position + V3(0, 2, 0), api.groundYAt(r.Position.X, r.Position.Z))
				ctx:fx("crater", { pos = g, r = AX.craterR })
				ctx:hitSphere(g + V3(0, 2, 0), AX.craterR * 0.5, AX.craterDmg, "crater", { push = true, heavy = true })
			end
			if not ctx:at(t0 + 0.75) then
				return
			end
			ctx.onTick = nil
			sk.jumpH = nil
			local lp = ground(e.pos)
			ctx:fx("land", { pos = lp })
			ctx:at(ctx:elapsed() + 0.45)
			ctx.recover = 0.4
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
