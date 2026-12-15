--!nolint
-- Habilidades dos inimigos do Vulcao (Area 2, rigados E01..E04). Servidor: tempo, posicao e dano.
-- Visual: EnemyAbilitiesFX/FXLava. A animacao vem do repertorio do proprio rig (playAnim, sem dano do golpe).
local Workspace = game:GetService("Workspace")
local EA = require(script.Parent:WaitForChild("EnemyAbilities"))

-- cratera real no terreno (impactos colossais): cava, guarda os voxels e restaura depois (o mapa nao fica marcado)
local Terrain = Workspace.Terrain
local function carveCrater(pos, r, restoreAfter)
	local ok, err = pcall(function()
		local reg = Region3.new(pos - Vector3.new(r + 4, r + 4, r + 4), pos + Vector3.new(r + 4, r * 0.6, r + 4)):ExpandToGrid(4)
		local mats, occ = Terrain:ReadVoxels(reg, 4)
		Terrain:FillBall(pos + Vector3.new(0, r * 0.35, 0), r, Enum.Material.Air)
		-- piso da cratera em basalto queimado (a borda continua sendo o terreno original)
		Terrain:FillBall(pos - Vector3.new(0, r * 0.62, 0), r * 0.55, Enum.Material.Basalt)
		task.delay(restoreAfter, function()
			pcall(function()
				Terrain:WriteVoxels(reg, 4, mats, occ)
			end)
		end)
	end)
	if not ok then
		warn("[Lava] cratera", err)
	end
end

return function(api)
	local flat = EA.flat
	local Progression = require(script.Parent:WaitForChild("Progression"))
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
	-- 15/12 (criador: "meteoro muito pequeno, impacto nenhum"): rocha de ~34 studs, explosao de 46, cratera real grande
	local MT = { call = 1.0, height = 170, speed = 135, homing = 1.3, radius = 14, blast = 46, dmg = 2, fireR = 26, fireLife = 6, size = 34 }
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
				-- onda de choque atrasada (o ar chega depois do clarao): empurra quem esta longe do centro
				task.delay(0.22, function()
					for _, info in ipairs(EA.playersInSphere(pos, MT.blast * 2.3)) do
						if info.dist > MT.blast * 0.8 then
							local kd = unitFlat(info.root.Position - pos, away)
							ctx:hitPlayer(info.player, 0.25, "wave", kd, true)
						end
					end
				end)
				if not air then
					local g = EA.groundAt(pos + V3(0, 2, 0), api.groundYAt(pos.X, pos.Z))
					carveCrater(g, MT.blast * 0.5, 14)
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
					-- corta o voo (senao o controle de voo segura o corpo no ar) e joga direto para baixo:
					-- a queda e vertical, entao o jogador cai dentro do territorio do chefe
					pcall(Progression.setFlying, info.player, false, "Executado")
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
				carveCrater(g, AX.craterR * 0.4, 12)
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

	-- =================================================================================
	-- E03 — FENIX DE FOGO (texto do criador: espada some, arco de fogo invocado, postura de arqueiro; ao disparar
	-- surge uma fenix GRANDE e viva, com voo e rastros de fogo, que segue o jogador no chao ou no ar por EXATAMENTE
	-- 6 s. Alcancou: explosao colossal, fogo no chao e queimadura. Nao alcancou: esfera de fogo girando na boca,
	-- lancada no jogador; acertou = explosao + queimadura; errou = 10 flechas sobem ~20 studs e caem espalhadas ao
	-- redor do jogador, cada uma com impacto pequeno, rastro de fogo no chao e queimadura se acertar).
	-- =================================================================================
	local PX = { draw = 1.05, life = 6, speed = 50, turn = 2.3, catchR = 8, boomR = 22, dmg = 1.9, orbForm = 0.9, orbSpeed = 95, orbR = 14,
		arrows = 10, arrowUp = 20, arrowSpread = 16, arrowR = 4.5 }
	local function burnOf(e, dur)
		return { kind = "Burn", dur = dur or 4, dps = e.spec.damage * 0.12 * api.enemyDamageMult(e), color = BURN }
	end
	local function groundFire(e, pos, r, life)
		local g = EA.groundAt(pos + V3(0, 3, 0), api.groundYAt(pos.X, pos.Z))
		EA.addHazard({ pos = g, r = r, h = 5, dur = life, tick = 0.5, dps = 0, status = burnOf(e, 2.5) })
		return g
	end
	local fxFolder = Workspace:FindFirstChild("EnemyAbilityFX") or Instance.new("Folder")
	fxFolder.Name = "EnemyAbilityFX"
	fxFolder.Parent = Workspace

	local function phoenixFlight(ctx, e, start, target)
		local fx = function(stage, data)
			ctx:fx(stage, data)
		end
		-- ancora replicada: o cliente le o CFrame dela a cada quadro (a fenix e desenhada em volta)
		local anchor = Instance.new("Part")
		anchor.Name = "PhoenixAnchor"
		anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = true, false, false, false
		anchor.Transparency = 1
		anchor.Size = V3(1, 1, 1)
		anchor.CFrame = CFrame.lookAt(start, start + e.root.CFrame.LookVector)
		anchor.Parent = fxFolder
		fx("phoenix", { anchor = anchor, life = PX.life })
		local pos = start
		local vel = e.root.CFrame.LookVector * PX.speed + V3(0, 14, 0)
		local t0 = os.clock()
		local caught = nil
		while os.clock() - t0 < PX.life do
			task.wait(0.05)
			local dt = 0.05
			local r = target and target.Parent and target
			if not r then
				break
			end
			-- persegue com curva limitada (da para despistar com dash/mudanca brusca) e vai ganhando velocidade
			local want = (r.Position + V3(0, 1.5, 0) - pos)
			local sp = PX.speed * (1 + 0.35 * (os.clock() - t0) / PX.life)
			if want.Magnitude > 0.1 then
				local cur = vel.Unit
				local ang = math.acos(math.clamp(cur:Dot(want.Unit), -1, 1))
				local k = if ang > 1e-3 then math.min(1, PX.turn * dt / ang) else 1
				vel = cur:Lerp(want.Unit, k).Unit * sp
			end
			pos += vel * dt
			local gy = api.groundYAt(pos.X, pos.Z)
			if pos.Y < gy + 3 then
				pos = V3(pos.X, gy + 3, pos.Z)
			end
			anchor.CFrame = CFrame.lookAt(pos, pos + vel)
			if (r.Position - pos).Magnitude < PX.catchR then
				caught = r
				break
			end
		end
		if caught then
			fx("pboom", { pos = pos, r = PX.boomR })
			for _, info in ipairs(EA.playersInSphere(pos, PX.boomR)) do
				local kd = unitFlat(info.root.Position - pos)
				if ctx:hitPlayer(info.player, PX.dmg, "phoenix", kd, true) then
					local st = burnOf(e, 5)
					EA.applyStatus(info.player, st.kind, st.dur, st.dps, st.color)
				end
			end
			-- rastros de fogo no chao (sob o impacto e espalhados)
			for i = 0, 4 do
				local a = i / 5 * math.pi * 2
				groundFire(e, pos + (if i == 0 then V3() else V3(math.cos(a), 0, math.sin(a)) * 9), if i == 0 then 9 else 5, 5)
			end
			anchor:Destroy()
			return
		end
		-- 6 s sem alcancar: para, forma a esfera giratoria na boca e cospe
		fx("orb", { anchor = anchor, dur = PX.orbForm })
		local t1 = os.clock()
		while os.clock() - t1 < PX.orbForm do
			task.wait(0.05)
			if target and target.Parent then
				anchor.CFrame = CFrame.lookAt(pos, target.Position)
			end
		end
		local mouth = (anchor.CFrame * CFrame.new(0, 1, -5)).Position
		anchor:Destroy()
		if not (target and target.Parent) then
			fx("pfade", {})
			return
		end
		local tv = target.AssemblyLinearVelocity
		local aim = target.Position + tv * math.min((target.Position - mouth).Magnitude / PX.orbSpeed, 0.8)
		local v = (aim - mouth).Unit * PX.orbSpeed
		fx("orbshot", { from = mouth, vel = v })
		EA.spawnProjectile({
			pos = mouth, vel = v, radius = 2.6, life = 2.5,
			onPlayer = function(info, p)
				fx("orbboom", { pos = p, r = PX.orbR, hit = true })
				for _, inf in ipairs(EA.playersInSphere(p, PX.orbR)) do
					if ctx:hitPlayer(inf.player, 1.5, "orb", unitFlat(inf.root.Position - p), true) then
						local st = burnOf(e, 4)
						EA.applyStatus(inf.player, st.kind, st.dur, st.dps, st.color)
					end
				end
			end,
			onWorld = function(hit)
				local p = hit.Position
				fx("orbboom", { pos = p, r = PX.orbR * 0.7 })
				groundFire(e, p, 6, 4)
				-- 10 flechas: sobem do ponto do estouro e caem em volta de onde o jogador esta
				local center = if target.Parent then target.Position else p
				local arrows = {}
				for i = 1, PX.arrows do
					local a = (i / PX.arrows) * math.pi * 2 + math.random() * 0.5
					local rr = 4 + math.random() * (PX.arrowSpread - 4)
					local spot = V3(center.X + math.cos(a) * rr, center.Y, center.Z + math.sin(a) * rr)
					spot = EA.groundAt(spot + V3(0, 6, 0), api.groundYAt(spot.X, spot.Z))
					table.insert(arrows, { to = spot, delay = 0.55 + i * 0.07 })
				end
				fx("arrows", { from = p, up = PX.arrowUp, list = arrows })
				for i, ar in ipairs(arrows) do
					task.delay(ar.delay + 0.42, function()
						fx("arrowhit", { pos = ar.to, i = i })
						groundFire(e, ar.to, 3.5, 3)
						for _, inf in ipairs(EA.playersInSphere(ar.to + V3(0, 1.5, 0), PX.arrowR)) do
							if ctx:hitPlayer(inf.player, 0.5, "arrow" .. i, nil, false) then
								local st = burnOf(e, 3)
								EA.applyStatus(inf.player, st.kind, st.dur, st.dps, st.color)
							end
						end
					end)
				end
			end,
			onExpire = function(p)
				fx("orbboom", { pos = p, r = PX.orbR * 0.6 })
			end,
		})
	end

	EA.register({
		id = "FirePhoenix",
		cooldown = 0,
		maxTime = 3,
		canStart = function(e, root)
			return root ~= nil
		end,
		run = function(ctx)
			local e = ctx.e
			EA.faceTo(e, ctx:targetPos())
			api.playAnim(e, "E03_BowDraw", 1, true)
			ctx:fx("bow", { dur = PX.draw })
			ctx.onTick = function(dt)
				EA.faceTo(e, ctx:targetPos(), dt * 5)
			end
			if not ctx:at(PX.draw) then
				return
			end
			ctx.onTick = nil
			local look = e.root.CFrame.LookVector
			local start = e.root.Position + look * 6 + V3(0, e.H * 0.25, 0)
			ctx:fx("release", { pos = start, dir = look })
			local target = ctx.targetRoot
			task.spawn(phoenixFlight, ctx, e, start, target)
			ctx:at(PX.draw + 0.5)
			ctx.recover = 0.3
		end,
	})

	-- =================================================================================
	-- E04 Ignivar (boss) — SOL CRUEL. Texto do criador: investida voando em alta velocidade ate altitude
	-- consideravel; no alto invoca um Sol Cruel (esfera de energia extremamente intensa, brilho, calor, distorcao,
	-- presenca imponente) e o lanca contra o jogador. No ar: explosao colossal com ondas de choque, expansao de
	-- energia, distorcao e vento. No chao: a mesma explosao + solo bem quebrado + grande regiao em chamas.
	-- Referencias: superficie solar (granulacao, escurecimento da borda, proeminencias em arco, coroa, erupcoes).
	-- =================================================================================
	local SUN = { rise = 0.9, alt = 70, charge = 2.1, radius = 14, speed = 58, homing = 0.9, life = 5, blast = 56, dmg = 2.4, fireR = 42, fireLife = 8 }
	local function hover(ctx, e, goalH, dur, toward)
		local sk = e.sk
		local h0 = sk.jumpH or 0
		local t0 = ctx:elapsed()
		ctx.onTick = function(dt, t)
			local f = math.clamp((t - t0) / dur, 0, 1)
			local k = 1 - (1 - f) ^ 3
			sk.jumpH = h0 + (goalH - h0) * k
			if toward then
				local d = flat(toward() - e.pos)
				if d.Magnitude > 6 then
					e.pos += d.Unit * math.min(d.Magnitude - 6, 90 * dt)
				end
			end
			EA.faceTo(e, ctx:targetPos(), dt * 6)
		end
	end
	local function descend(ctx, e, dur)
		hover(ctx, e, 0, dur, nil)
	end
	-- poder comecado em pleno voo: a altura do voo vira altura controlada pela habilidade (sem tranco)
	local function takeOverFlight(e)
		local sk = e.sk
		if sk.flying or (sk.flyH or 0) > 0 then
			sk.jumpH = (sk.jumpH or 0) + (sk.flyH or 0)
			sk.flyH = 0
			sk.flying = false
			sk.flyTarget = 0
			e.model:SetAttribute("Flying", false)
		end
	end

	EA.register({
		id = "CruelSun",
		cooldown = 0,
		maxTime = 12,
		canStart = function(e, root)
			return root ~= nil
		end,
		run = function(ctx)
			local e = ctx.e
			local sk = e.sk
			ctx.onEnd = function()
				sk.jumpH = nil
			end
			takeOverFlight(e)
			-- investida para o alto (posicao a ~35 studs do jogador, para o sol ter trajetoria legivel)
			api.playAnim(e, "TakeOff", 1.2, true)
			ctx:fx("rise", { dur = SUN.rise })
			hover(ctx, e, SUN.alt, SUN.rise, function()
				local tp = ctx:targetPos()
				return tp + unitFlat(e.pos - tp, V3(1, 0, 0)) * 35
			end)
			if not ctx:at(SUN.rise) then
				return
			end
			hover(ctx, e, SUN.alt, 0.01, nil)
			api.playAnim(e, "Roar", 1.3 / (SUN.charge + 0.2), true)
			local sunPos = e.root.Position + V3(0, e.H * 0.9 + SUN.radius, 0)
			ctx:fx("charge", { pos = sunPos, dur = SUN.charge, r = SUN.radius })
			if not ctx:at(SUN.rise + SUN.charge) then
				return
			end
			-- lanca: lento, imponente, corrige pouco a rota (da para fugir lateralmente)
			local tp = ctx:targetPos()
			local v = (tp - sunPos).Unit * SUN.speed
			ctx:fx("launch", { from = sunPos, vel = v, homing = SUN.homing, target = if ctx.targetRoot then ctx.targetRoot.Parent else nil, r = SUN.radius })
			local done = false
			local function boom(pos, air)
				done = true
				ctx:fx("boom", { pos = pos, air = air, r = SUN.blast })
				for _, info in ipairs(EA.playersInSphere(pos, SUN.blast)) do
					local kd = unitFlat(info.root.Position - pos)
					if ctx:hitPlayer(info.player, SUN.dmg, "sun", kd, true) then
						EA.applyStatus(info.player, "Burn", 5, e.spec.damage * 0.12 * api.enemyDamageMult(e), BURN)
					end
				end
				task.delay(0.25, function()
					for _, info in ipairs(EA.playersInSphere(pos, SUN.blast * 2.2)) do
						if info.dist > SUN.blast * 0.8 then
							ctx:hitPlayer(info.player, 0.3, "sunwave", unitFlat(info.root.Position - pos), true)
						end
					end
				end)
				if not air then
					local g = EA.groundAt(pos + V3(0, 3, 0), api.groundYAt(pos.X, pos.Z))
					carveCrater(g, SUN.blast * 0.45, 16)
					-- grande regiao em chamas
					EA.addHazard({ pos = g, r = SUN.fireR, h = 6, dur = SUN.fireLife, tick = 0.5, dps = 0,
						status = { kind = "Burn", dur = 2.5, dps = e.spec.damage * 0.12 * api.enemyDamageMult(e), color = BURN } })
				end
			end
			EA.spawnProjectile({
				pos = sunPos, vel = v, radius = SUN.radius, life = SUN.life,
				homing = { target = ctx.targetRoot, rate = SUN.homing },
				onPlayer = function(info, pos)
					local gy = api.groundYAt(pos.X, pos.Z)
					boom(pos, pos.Y - gy > 10)
				end,
				onWorld = function(hit)
					boom(hit.Position, false)
				end,
				onExpire = function(pos)
					boom(pos, pos.Y - api.groundYAt(pos.X, pos.Z) > 10)
				end,
			})
			-- desce enquanto o sol voa
			descend(ctx, e, 1.4)
			ctx:at(SUN.rise + SUN.charge + 1.5)
			ctx.onTick = nil
			sk.jumpH = nil
			ctx.recover = 0.4
		end,
	})

	-- =================================================================================
	-- E04 — DRAGAO SERPENTINO DE FOGO. Agarra o jogador pela cauda e o arremessa para o alto; enquanto ele sobe,
	-- 50%: (A) dragao predador serpentino (chifres, dentes) voa de boca aberta deixando rastro e ENGOLE o jogador
	-- => explosao colossal; (B) o boss abre a boca, forma uma esfera de fogo extremamente brilhante e giratoria,
	-- avanca voando ate perto e lanca => explosao colossal. Apresentacoes visuais diferentes.
	-- =================================================================================
	local DR = { dash = 0.45, grabR = 13, fling = 150, dSpeed = 105, dTurn = 4.2, dLife = 3, catchR = 10, blast = 34, dmg = 2.1,
		orbForm = 1.3, orbSpeed = 120, orbBlast = 32 }
	EA.register({
		id = "SerpentDragon",
		cooldown = 0,
		maxTime = 9,
		canStart = function(e, root)
			return root ~= nil and flat(root.Position - e.pos).Magnitude < 60
		end,
		run = function(ctx)
			local e = ctx.e
			local sk = e.sk
			ctx.onEnd = function()
				sk.jumpH = nil
			end
			takeOverFlight(e)
			-- avanco rapido ate o jogador e chicote da cauda que o prende
			EA.faceTo(e, ctx:targetPos())
			api.playAnim(e, "DashF", 1, true)
			ctx.onTick = function(dt)
				local tp = ctx:targetPos()
				local d = flat(tp - e.pos)
				if d.Magnitude > 7 then
					api.moveWithObstacleAvoidance(e, d.Unit, 85, dt)
				end
				EA.faceTo(e, tp)
			end
			if not ctx:at(DR.dash) then
				return
			end
			ctx.onTick = nil
			api.playAnim(e, "TailLash", 1.4, true)
			ctx:fx("tail", {})
			if not ctx:at(DR.dash + 0.32) then
				return
			end
			local victim
			for _, info in ipairs(EA.playersInSphere(e.root.Position, DR.grabR)) do
				victim = info
				break
			end
			if not victim then
				ctx:fx("miss", {})
				ctx.recover = 0.4
				return
			end
			ctx:hitPlayer(victim.player, 0.6, "grab", nil, false)
			pcall(Progression.setFlying, victim.player, false, "Agarrado")
			victim.root.AssemblyLinearVelocity = V3(0, DR.fling, 0)
			ctx:fx("fling", { victim = victim.player.Character, speed = DR.fling })
			local target = victim.root
			if math.random() < 0.5 then
				-- (A) dragao predador
				local anchor = Instance.new("Part")
				anchor.Name = "DragonAnchor"
				anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = true, false, false, false
				anchor.Transparency = 1
				anchor.Size = V3(1, 1, 1)
				local pos = e.root.Position + V3(0, e.H * 0.6, 0) - unitFlat(e.root.CFrame.LookVector) * 8
				anchor.CFrame = CFrame.lookAt(pos, target.Position)
				anchor.Parent = fxFolder
				ctx:fx("dragon", { anchor = anchor, life = DR.dLife })
				local vel = (target.Position - pos).Unit * DR.dSpeed + V3(0, 30, 0)
				local t0 = os.clock()
				local caught = false
				while os.clock() - t0 < DR.dLife do
					if not ctx:at(ctx:elapsed() + 0.04) then
						anchor:Destroy()
						return
					end
					local dt = 0.04
					if not target.Parent then
						break
					end
					local want = target.Position - pos
					local cur = vel.Unit
					local ang = math.acos(math.clamp(cur:Dot(want.Unit), -1, 1))
					local k = if ang > 1e-3 then math.min(1, DR.dTurn * dt / ang) else 1
					vel = cur:Lerp(want.Unit, k).Unit * DR.dSpeed
					pos += vel * dt
					anchor.CFrame = CFrame.lookAt(pos, pos + vel)
					if (target.Position - pos).Magnitude < DR.catchR then
						caught = true
						break
					end
				end
				if caught then
					ctx:fx("swallow", { pos = pos, victim = victim.player.Character })
					if not ctx:at(ctx:elapsed() + 0.45) then
						anchor:Destroy()
						return
					end
					local p = target.Parent and target.Position or pos
					ctx:fx("dboom", { pos = p, r = DR.blast, air = p.Y - api.groundYAt(p.X, p.Z) > 10 })
					for _, info in ipairs(EA.playersInSphere(p, DR.blast)) do
						if ctx:hitPlayer(info.player, DR.dmg, "dragon", unitFlat(info.root.Position - p), true) then
							EA.applyStatus(info.player, "Burn", 5, e.spec.damage * 0.12 * api.enemyDamageMult(e), BURN)
						end
					end
				else
					ctx:fx("dfade", {})
				end
				anchor:Destroy()
				ctx.recover = 0.4
				return
			end
			-- (B) esfera de fogo da boca, avancando em voo
			api.playAnim(e, "Roar", 0.9, true)
			ctx:fx("mouthorb", { dur = DR.orbForm })
			local tB = ctx:elapsed()
			ctx.onTick = function(dt, t)
				local tp = target.Parent and target.Position or ctx:targetPos()
				local gy = api.groundYAt(e.pos.X, e.pos.Z)
				local goal = math.clamp(tp.Y - gy - e.H * 0.4, 0, 70)
				sk.jumpH = (sk.jumpH or 0) + (goal - (sk.jumpH or 0)) * math.clamp(dt * 3, 0, 1)
				local d = flat(tp - e.pos)
				if d.Magnitude > 26 then
					e.pos += d.Unit * math.min(d.Magnitude - 26, 70 * dt)
				end
				EA.faceTo(e, tp)
			end
			if not ctx:at(tB + DR.orbForm) then
				return
			end
			local mouth = e.root.Position + e.root.CFrame.LookVector * (e.H * 0.35) + V3(0, e.H * 0.35, 0)
			local tp = target.Parent and target.Position or ctx:targetPos()
			local v = (tp - mouth).Unit * DR.orbSpeed
			ctx:fx("orbshot", { from = mouth, vel = v })
			EA.spawnProjectile({
				pos = mouth, vel = v, radius = 4, life = 2.5, homing = { target = target, rate = 1.5 },
				onPlayer = function(info, p)
					ctx:fx("oboom", { pos = p, r = DR.orbBlast, air = p.Y - api.groundYAt(p.X, p.Z) > 10 })
					for _, inf in ipairs(EA.playersInSphere(p, DR.orbBlast)) do
						if ctx:hitPlayer(inf.player, DR.dmg, "orb", unitFlat(inf.root.Position - p), true) then
							EA.applyStatus(inf.player, "Burn", 5, e.spec.damage * 0.12 * api.enemyDamageMult(e), BURN)
						end
					end
				end,
				onWorld = function(hit)
					ctx:fx("oboom", { pos = hit.Position, r = DR.orbBlast, air = false })
					carveCrater(hit.Position, DR.orbBlast * 0.35, 12)
					for _, inf in ipairs(EA.playersInSphere(hit.Position, DR.orbBlast)) do
						ctx:hitPlayer(inf.player, DR.dmg * 0.8, "orb", unitFlat(inf.root.Position - hit.Position), true)
					end
				end,
				onExpire = function(p)
					ctx:fx("oboom", { pos = p, r = DR.orbBlast * 0.7, air = true })
				end,
			})
			descend(ctx, e, 1.2)
			ctx:at(ctx:elapsed() + 1.3)
			ctx.onTick = nil
			sk.jumpH = nil
			ctx.recover = 0.4
		end,
	})

	-- FURIA do Colosso (<50%): cabeca e espada em chamas; golpes errados deixam fogo onde bateram; acertos queimam
	local function onFury(e)
		if e.style and e.style.furyFire then
			e.model:SetAttribute("InfernoFury", true)
		end
	end
	local function onEnemyMiss(e, mv)
		if not (e.sk and e.sk.fury and e.style.furyFire) then
			return
		end
		local look = unitFlat(e.root.CFrame.LookVector)
		local reach = (mv.reach or 1) * e.H * 0.7 + 3
		local p = e.pos + look * reach
		local g = groundFire(e, p, 5, 4)
		api.vfxAll("EnemyAb", g, BURN, "FirePhoenix:furyscar", { token = "FS" .. tostring(os.clock()), pos = g, t = Workspace:GetServerTimeNow() })
	end

	-- =================================================================================
	-- E01 (Ticao Rachado) — POCA DE LAVA (pedido do criador 15/12, substitui os Espinhos): uma poca de lava se
	-- forma DEBAIXO do jogador e explode num geiser. A poca persegue o jogador mais rapido que a corrida; so um dash
	-- no momento certo escapa (nos ultimos 0.25 s ela para e trava). Referencia: ondulacoes da superficie que
	-- avisam a erupcao (tutorial de vulcao da Roblox), jato de rocha fina expulsa por pressao.
	-- =================================================================================
	local LG = { warn = 1.05, lock = 0.28, follow = 26, r = 8, height = 34, dmg = 1.5, poolLife = 3.5 }
	EA.register({
		id = "LavaGeyser",
		cooldown = 0,
		maxTime = 4,
		canStart = function(e, root)
			return root ~= nil and flat(root.Position - e.pos).Magnitude < 70
		end,
		run = function(ctx)
			local e = ctx.e
			EA.faceTo(e, ctx:targetPos())
			api.playAnim(e, "M_E01_Marreta", 1.05, true)
			local c = ground(ctx:targetPos())
			ctx:fx("pool", { pos = c, warn = LG.warn, r = LG.r, t0 = Workspace:GetServerTimeNow() })
			local t0 = ctx:elapsed()
			local last = c
			while ctx:elapsed() - t0 < LG.warn do
				if not ctx:at(ctx:elapsed() + 0.05) then
					return
				end
				local lt = ctx:elapsed() - t0
				if lt < LG.warn - LG.lock then
					local tp = ctx:targetPos()
					local d = flat(tp - c)
					if d.Magnitude > 0.2 then
						c += d.Unit * math.min(d.Magnitude, LG.follow * 0.05)
						c = ground(c)
					end
					if (c - last).Magnitude > 0.3 then
						last = c
						ctx:fx("move", { pos = c })
					end
				end
				EA.faceTo(e, c)
			end
			ctx:fx("erupt", { pos = c, r = LG.r, h = LG.height })
			for _, info in ipairs(EA.playersInSphere(c + V3(0, 3, 0), LG.r)) do
				if info.root.Position.Y - c.Y < LG.height then
					if ctx:hitPlayer(info.player, LG.dmg, "geyser", nil, true) then
						info.root.AssemblyLinearVelocity = V3(0, 95, 0)
						EA.applyStatus(info.player, "Burn", 3.5, e.spec.damage * 0.12 * api.enemyDamageMult(e), BURN)
					end
				end
			end
			EA.addHazard({ pos = c, r = LG.r * 0.85, h = 5, dur = LG.poolLife, tick = 0.5, dps = e.spec.damage * 0.12 * api.enemyDamageMult(e),
				status = { kind = "Burn", dur = 2, dps = e.spec.damage * 0.1 * api.enemyDamageMult(e), color = BURN } })
			ctx:at(ctx:elapsed() + 0.4)
			ctx.recover = 0.35
		end,
	})

	-- =================================================================================
	-- E02 (Brutamontes) — SOPRO IGNEO DA LAMINA (pedido do criador 15/12, substitui a Parede de Fogo): ergue a
	-- espada ao alto e ela EXALA uma energia de fogo propria que se acumula numa massa acima da lamina; ele a arremessa
	-- em linha reta. A massa tem ~10 m de largura e ~10 m de altura, percorre ~10 m e PARA, ficando em chamas no chao
	-- sem perder volume (massa inteira) por alguns segundos. Referencias: faiscas convergindo e a arma absorvendo
	-- energia na antecipacao; ondas de chama feitas de muitos planos empilhados com erosao.
	-- =================================================================================
	local M10 = 10 * 3.57 -- 10 m em studs (escala do projeto)
	local SX = { raise = 1.3, travel = 0.75, dist = M10, width = M10, height = M10, depth = 18, stay = 5, dmg = 1.6 }
	EA.register({
		id = "BladeExhale",
		cooldown = 0,
		maxTime = 4,
		canStart = function(e, root)
			return root ~= nil and flat(root.Position - e.pos).Magnitude < SX.dist + 12
		end,
		run = function(ctx)
			local e = ctx.e
			local blue = (e.blueUntil or 0) > os.clock()
			EA.faceTo(e, ctx:targetPos())
			api.playAnim(e, "E02_Drag", 0.55, true)
			ctx:fx("raise", { dur = SX.raise, blue = blue })
			ctx.onTick = function(dt, t)
				if t < SX.raise - 0.2 then
					EA.faceTo(e, ctx:targetPos(), dt * 3)
				end
			end
			if not ctx:at(SX.raise) then
				return
			end
			ctx.onTick = nil
			api.playAnim(e, "M_E02_Machadada", 1.6, true)
			local dir = unitFlat(e.root.CFrame.LookVector)
			local side = V3(-dir.Z, 0, dir.X)
			local start = ground(e.pos + dir * 5)
			local stop = ground(start + dir * SX.dist)
			ctx:fx("throw", { from = start, to = stop, dir = dir, travel = SX.travel, w = SX.width, h = SX.height, d = SX.depth, stay = SX.stay, blue = blue })
			local function burn(p)
				if blue then
					local st = blueStatus(e)
					EA.applyStatus(p, st.kind, st.dur, st.dps, st.color)
				else
					EA.applyStatus(p, "Burn", 3.5, e.spec.damage * 0.13 * api.enemyDamageMult(e), BURN)
				end
			end
			local function sweep(center, key, dmg)
				for k = -2, 2 do
					local cpos = center + side * (k * SX.width / 5) + V3(0, SX.height * 0.3, 0)
					for _, info in ipairs(EA.playersInSphere(cpos, SX.width / 9 + SX.depth * 0.3)) do
						if info.root.Position.Y - center.Y < SX.height then
							if ctx:hitPlayer(info.player, dmg, key, dir, true) then
								burn(info.player)
							end
						end
					end
				end
			end
			local t0 = ctx:elapsed()
			while ctx:elapsed() - t0 < SX.travel do
				if not ctx:at(ctx:elapsed() + 0.05) then
					return
				end
				local k = math.clamp((ctx:elapsed() - t0) / SX.travel, 0, 1)
				sweep(start:Lerp(stop, k), "mass", SX.dmg)
			end
			-- parada: a massa inteira fica em chamas no lugar (perigo continuo com o mesmo tamanho)
			for k = -1, 1 do
				EA.addHazard({ pos = stop + side * (k * SX.width / 3), r = SX.width / 6 + 2, h = SX.height, dur = SX.stay, tick = 0.5,
					dps = e.spec.damage * 0.2 * api.enemyDamageMult(e),
					status = if blue then blueStatus(e, 2) else { kind = "Burn", dur = 2, dps = e.spec.damage * 0.12 * api.enemyDamageMult(e), color = BURN } })
			end
			ctx:at(ctx:elapsed() + 0.35)
			ctx.recover = 0.35
		end,
	})

	-- golpe comum do rig acertou: com a combustao ativa, acende o jogador
	return {
		onEnemyHit = function(e, player)
			if (e.blueUntil or 0) > os.clock() then
				local st = blueStatus(e)
				EA.applyStatus(player, st.kind, st.dur, st.dps, st.color)
			end
			if e.sk and e.sk.fury and e.style.furyFire then
				local st = burnOf(e, 3.5)
				EA.applyStatus(player, st.kind, st.dur, st.dps, st.color)
			end
		end,
		onEnemyMiss = onEnemyMiss,
		onFury = onFury,
	}
end
