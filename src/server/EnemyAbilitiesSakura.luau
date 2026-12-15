--!nolint
-- Habilidades dos inimigos da Floresta Sakura (Area 1). Servidor: tempo, posicao e dano. Visual: EnemyAbilitiesFX.
local EA = require(script.Parent:WaitForChild("EnemyAbilities"))

return function(api)
	local flat = EA.flat
	local V3 = Vector3.new

	local function unitFlat(v, fallback)
		local f = flat(v)
		return if f.Magnitude > 0.05 then f.Unit else (fallback or V3(0, 0, -1))
	end

	-- =================================================================================
	-- N.2 — GIRO DE PETALAS
	-- Antecipacao: agacha e as petalas se juntam aos pes (anel no chao mostra o alcance). Giro: corpo gira e avanca
	-- perseguindo o jogador com curva limitada (da para contornar); petalas-lamina orbitam em tres faixas e cortam
	-- quem estiver no anel. Fim: as petalas se soltam e planam; o inimigo fica tonto (janela de punicao).
	-- =================================================================================
	EA.register({
		id = "PetalWhirl",
		cooldown = 9,
		maxTime = 8,
		run = function(ctx)
			local e = ctx.e
			local cfg = e.spec.petalWhirl
			local windup, dur = cfg.windup, cfg.duration
			ctx:pose("SpinWindup", windup)
			EA.faceTo(e, ctx:targetPos())
			ctx:fx("windup", { dur = windup, r = cfg.radius })
			if not ctx:at(windup) then
				return
			end
			ctx:pose("Spin", dur)
			local heading = unitFlat(ctx:targetPos() - e.pos, e.root.CFrame.LookVector)
			local hopped = false
			ctx:fx("spin", { dur = dur, r = cfg.radius })
			local tickN = 0
			local nextTick = 0
			ctx.onTick = function(dt, t)
				local lt = t - windup
				-- velocidade: arranca, sustenta e perde forca no fim
				local k = math.clamp(lt / 0.35, 0, 1) * (1 - math.clamp((lt - dur + 0.5) / 0.5, 0, 1) * 0.7)
				local want = unitFlat(ctx:targetPos() - e.pos, heading)
				-- curva limitada: o jogador consegue sair do caminho
				local ang = math.atan2(heading:Cross(want).Y, heading:Dot(want))
				local turn = math.clamp(ang, -cfg.turnRate * dt, cfg.turnRate * dt)
				heading = (CFrame.Angles(0, turn, 0) * CFrame.new(heading)).Position.Unit
				local tp = ctx:targetPos()
				local d = flat(tp - e.pos).Magnitude
				if d > 2.5 then
					api.moveWithObstacleAvoidance(e, heading, cfg.moveSpeed * api.enemySpeedMult(e) * (0.4 + 0.6 * k), dt)
				end
				e.moveSpeedNorm = 0.6
				-- jogador acima (salto/voo baixo): pula girando uma vez para alcanca-lo
				local up = tp.Y - e.root.Position.Y
				if not hopped and up > 3.5 and up < 11 and d < cfg.radius * 1.4 and e.airHeight <= 0.1 then
					hopped = true
					e.airVelY = 22
					ctx:fx("hop", {})
				end
				-- cortes: tiques curtos dentro do anel das petalas (altura do corpo + salto)
				if lt >= nextTick and lt <= dur then
					nextTick = lt + cfg.tick
					tickN += 1
					local center = e.root.Position
					for _, info in ipairs(EA.playersInSphere(center, cfg.radius)) do
						local dy = math.abs(info.root.Position.Y - center.Y)
						if dy < 6 then
							local kd = unitFlat(info.root.Position - center)
							-- empurra pela tangente: as petalas "arrastam" o corpo para fora do giro
							local tang = V3(-kd.Z, 0, kd.X)
							if ctx:hitPlayer(info.player, cfg.dmgTick, "t" .. tickN, nil, false) then
								info.root.AssemblyLinearVelocity = (kd * 0.6 + tang * 0.8).Unit * 26 + V3(0, 8, 0)
								ctx:fx("cut", { pos = info.root.Position, dir = tang })
							end
						end
					end
				end
			end
			if not ctx:at(windup + dur) then
				return
			end
			ctx.onTick = nil
			ctx:fx("release", { r = cfg.radius })
			ctx:pose("Dizzy", cfg.recover)
			ctx:at(windup + dur + cfg.recover)
			ctx.recover = 0.15
		end,
	})

	-- =================================================================================
	-- N.3 — FLOR PREDATORIA
	-- O guardiao crava o bastao; o chao racha e uma flor carnivora brota ao lado dele. Ela acompanha o jogador com
	-- a cabeca, recua (antecipacao) e cospe tres esferas de nectar acido em arco. Acertou o jogador: explosao + dano
	-- + acido no corpo (dano continuo). Errou: explode onde bater (arvore, rocha, chao) e o acido escorre ate o chao,
	-- formando uma poca fervente que fere quem pisar. A flor murcha e afunda depois do terceiro disparo.
	-- =================================================================================
	local ACID = Color3.fromRGB(196, 255, 60)

	local function puddleAt(ctx, cfg, pos, delay, idx, normal)
		-- desce a partir de um ponto afastado da superficie atingida (tronco/copa): o acido escorre ate o chao
		local from = pos + (if normal then normal * 1.5 else Vector3.zero) + V3(0, 0.5, 0)
		local gpos = EA.groundAt(from, api.groundYAt(pos.X, pos.Z), true)
		task.delay(delay, function()
			EA.addHazard({ pos = gpos, r = cfg.puddleR, h = 5, dur = cfg.puddleLife, tick = 0.5, dps = cfg.puddleDps * api.enemyDamageMult(ctx.e),
				status = { kind = "Acid", dur = 2.2, dps = cfg.acidDps * api.enemyDamageMult(ctx.e), color = ACID } })
		end)
		return gpos
	end

	EA.register({
		id = "PredatorBloom",
		cooldown = 11,
		maxTime = 12,
		run = function(ctx)
			local e = ctx.e
			local cfg = e.spec.predatorBloom
			local tp = ctx:targetPos()
			local dir = unitFlat(tp - e.pos, e.root.CFrame.LookVector)
			local side = V3(-dir.Z, 0, dir.X) * (if math.random() < 0.5 then 1 else -1)
			-- a flor brota ao lado e um pouco a frente (nao bloqueia o corpo do guardiao nem nasce colada no jogador)
			local base = e.pos + dir * 4.5 + side * 5
			base = EA.groundAt(V3(base.X, e.root.Position.Y + 1, base.Z), api.groundYAt(base.X, base.Z), true)
			local mouthH = cfg.height
			EA.faceTo(e, tp)
			ctx:pose("Summon", cfg.castT)
			ctx:fx("cast", { base = base, dur = cfg.castT })
			if not ctx:at(cfg.castT) then
				return
			end
			-- daqui em diante a flor e independente: o guardiao volta a lutar
			local fx = function(stage, data)
				ctx:fx(stage, data)
			end
			local shots = cfg.shots
			local t0 = os.clock()
			fx("bloom", { base = base, h = mouthH, emerge = cfg.emergeT, shots = shots, gap = cfg.shotGap, life = cfg.emergeT + 0.6 + shots * cfg.shotGap + 1.6 })
			ctx.recover = 0.25
			ctx:finish("ok")
			task.spawn(function()
				-- boca: topo do caule, inclinado para o alvo (o caule se curva na direcao dele no cliente)
				local function mouthNow()
					local r = ctx.targetRoot
					local d = if r and r.Parent then unitFlat(r.Position - base) else dir
					return base + V3(0, mouthH * 0.92, 0) + d * 2.4
				end
				for i = 1, shots do
					local at = cfg.emergeT + 0.6 + (i - 1) * cfg.shotGap
					while os.clock() - t0 < at do
						task.wait(0.03)
					end
					local root = ctx.targetRoot
					if not root or not root.Parent then
						break
					end
					-- mira com antecipacao parcial (justa: andar para o lado ainda esquiva) e leve dispersao
					local mouth = mouthNow()
					local tpos = root.Position
					local v = root.AssemblyLinearVelocity
					local dist = (tpos - mouth).Magnitude
					local T = math.clamp(dist / cfg.orbSpeed, 0.35, 1.6)
					local aim = tpos + V3(v.X, math.clamp(v.Y, -10, 10) * 0.5, v.Z) * T * 0.55
						+ V3(math.random() - 0.5, 0, math.random() - 0.5) * (1.5 + i)
					local g = cfg.gravity
					local vel = (aim - mouth) / T + V3(0, 0.5 * g * T, 0)
					local id = i
					fx("spit", { i = id, from = mouth, vel = vel, g = g, base = base })
					local popped = false
					local function pop(pos, kind, extra)
						if popped then
							return
						end
						popped = true
						local data = { i = id, pos = pos, kind = kind }
						for k2, v2 in pairs(extra or {}) do
							data[k2] = v2
						end
						fx("pop", data)
					end
					EA.spawnProjectile({
						pos = mouth, vel = vel, gravity = g, radius = cfg.orbR, life = 3,
						onPlayer = function(info, p)
							local kd = unitFlat(info.root.Position - p)
							local ok = ctx:hitPlayer(info.player, cfg.impactDmg, "orb" .. id, kd, false)
							if ok then
								EA.applyStatus(info.player, "Acid", cfg.acidDur, cfg.acidDps * api.enemyDamageMult(e), ACID)
							end
							-- respingo em volta tambem fere quem estiver junto (sem dano duplo no mesmo jogador)
							ctx:hitSphere(p, cfg.splashR, cfg.impactDmg * 0.5, "orb" .. id)
							pop(p, "player", { target = info.player.Character })
						end,
						onWorld = function(hit)
							local p = hit.Position
							local gpos = puddleAt(ctx, cfg, p, 0.35, id, hit.Normal)
							ctx:hitSphere(p, cfg.splashR, cfg.impactDmg * 0.6, "orb" .. id)
							EA.stats.PredatorBloom.worldHits = (EA.stats.PredatorBloom.worldHits or 0) + 1
							pop(p, "world", { normal = hit.Normal, ground = gpos, life = cfg.puddleLife, r = cfg.puddleR })
						end,
						onExpire = function(p)
							local gpos = puddleAt(ctx, cfg, p, 0.5, id)
							pop(p, "air", { ground = gpos, life = cfg.puddleLife, r = cfg.puddleR })
						end,
					})
				end
				local wiltAt = cfg.emergeT + 0.6 + shots * cfg.shotGap + 0.3
				while os.clock() - t0 < wiltAt do
					task.wait(0.05)
				end
				fx("wilt", { base = base })
			end)
		end,
	})

	-- =================================================================================
	-- MINI BOSS N.4 — AGARRAO COM A CAUDA E ARREMESSO CONTRA ARVORE
	-- A cauda enrola no jogador (preparo interrompivel), segura, e o arremessa em direcao a arvore mais proxima.
	-- O impacto e validado aqui (o corpo chega perto do tronco com velocidade): dano proporcional a forca; forca alta
	-- derruba a arvore (some colisao e visual por um tempo; os clientes animam a queda e ela volta depois).
	-- =================================================================================
	local Workspace = game:GetService("Workspace")
	local trunks = nil
	local function trunkList()
		if trunks then
			return trunks
		end
		trunks = {}
		local gen = Workspace:FindFirstChild("DreamcoreGenerated")
		if gen then
			for _, d in ipairs(gen:GetDescendants()) do
				if d:IsA("BasePart") and d:GetAttribute("CollisionRole") == "Trunk" then
					local m = d:FindFirstAncestorWhichIsA("Model")
					if m and m:GetAttribute("TreeBasePos") then
						table.insert(trunks, { part = d, model = m })
					end
				end
			end
		end
		return trunks
	end
	local fallen = {} -- [model] = true enquanto caida
	local function nearestTree(from, maxD, minD)
		local best, bd = nil, maxD
		for _, t in ipairs(trunkList()) do
			if t.part.Parent and not fallen[t.model] then
				local d = flat(t.part.Position - from).Magnitude
				if d >= (minD or 0) and d < bd then
					best, bd = t, d
				end
			end
		end
		return best, bd
	end

	local function fellTree(t, dir, ctx)
		local m = t.model
		if fallen[m] then
			return
		end
		fallen[m] = true
		local saved = {}
		for _, p in ipairs(m:GetDescendants()) do
			if p:IsA("BasePart") then
				saved[p] = p.CanCollide
				p.CanCollide = false
			end
		end
		ctx:fx("fell", { tree = m, base = m:GetAttribute("TreeBasePos"), scale = m:GetAttribute("TreeScale"), dir = dir, back = 13 })
		task.delay(13, function()
			for p, cc in pairs(saved) do
				if p.Parent then
					p.CanCollide = cc
				end
			end
			fallen[m] = nil
		end)
	end

	EA.register({
		id = "TailTreeThrow",
		cooldown = 14,
		maxTime = 9,
		run = function(ctx)
			local e = ctx.e
			local cfg = e.spec.tailThrow
			e.tailSide = -(e.tailSide or 1)
			e.model:SetAttribute("TailSide", e.tailSide)
			e.model:SetAttribute("TailAction", "Grab")
			EA.faceTo(e, ctx:targetPos())
			ctx.interruptible = true
			ctx:pose("TailWindup", cfg.windup)
			ctx:fx("windup", { dur = cfg.windup, side = e.tailSide })
			ctx.onTick = function(dt)
				EA.faceTo(e, ctx:targetPos(), dt * 2.5)
			end
			if not ctx:at(cfg.windup) then
				e.model:SetAttribute("TailAction", "")
				return
			end
			ctx.interruptible = false
			ctx.onTick = nil
			local p, root = ctx.player, ctx.targetRoot
			local ok = false
			if p and root and root.Parent then
				local to = root.Position - e.root.Position
				local d = flat(to).Magnitude
				local inFront = d < 6 or flat(to).Unit:Dot(flat(e.root.CFrame.LookVector).Unit) > 0.2
				ok = d <= cfg.range and math.abs(to.Y) < 14 and inFront and not (api.isIFrame and api.isIFrame(p))
			end
			if not ok then
				ctx:fx("miss", {})
				e.model:SetAttribute("TailAction", "")
				ctx:pose("Recover", 0.8)
				ctx:at(cfg.windup + 0.8)
				return
			end
			-- preso: a cauda enrola o corpo (o cliente do jogador fica preso ao ponto da cauda)
			ctx:hitPlayer(p, cfg.grabDmg, "grab", nil, false)
			e.grabbedPlayer = p
			p.Character:SetAttribute("GrabbedByEnemy", e.model.Name)
			ctx:pose("Grabbing", cfg.hold)
			api.vfxTo(p, "GrabHold", e.root.Position, e.spec.vfxColor, cfg.hold, e.model)
			ctx:fx("hold", { target = p.Character, dur = cfg.hold, side = e.tailSide })
			-- escolhe a arvore: a mais proxima do inimigo em 12..55 studs, preferindo a que fica a frente
			-- arvores da arena do mini boss ficam a ~60 studs: busca ate 75 (o arremesso nunca passa disso)
			local tree = nearestTree(e.pos, 75, 12)
			local dir
			if tree then
				dir = unitFlat(tree.part.Position - e.pos)
				EA.faceTo(e, tree.part.Position)
			else
				dir = unitFlat(e.root.CFrame.LookVector)
			end
			ctx.onTick = function(dt)
				if tree then
					EA.faceTo(e, tree.part.Position, dt * 5)
				end
			end
			if not ctx:at(cfg.windup + cfg.hold) then
				api.releaseGrab(e)
				return
			end
			ctx.onTick = nil
			e.grabbedPlayer = nil
			if p.Character then
				p.Character:SetAttribute("GrabbedByEnemy", nil)
			end
			-- forca: o suficiente para chegar na arvore (com limite: nunca atravessa o mapa). A mira sai do CORPO preso
			-- (ele fica ao lado do mini boss, na ponta da cauda), nao do centro do mini boss: senao o arremesso passa
			-- raspando o tronco. O cliente anula a gravidade durante o voo previsto (linha quase reta ate a casca).
			if tree then
				dir = unitFlat(tree.part.Position - root.Position, dir)
			end
			local dist = if tree then math.max(0, flat(tree.part.Position - root.Position).Magnitude - tree.part.Size.X * 0.5) else 30
			local speed = if tree then math.clamp(dist * 2.1 + 18, 55, cfg.maxSpeed) else 65
			local flightT = math.clamp(dist / speed, 0.15, 0.75)
			api.vfxTo(p, "GrabThrow", e.root.Position, e.spec.vfxColor, speed, dir * cfg.up + Vector3.new(0, 4, 0), flightT)
			ctx:pose("TailStrike", 0.5)
			ctx:fx("throw", { target = p.Character, dir = dir, speed = speed })
			e.model:SetAttribute("TailAction", "")
			-- impacto validado (15/12 v2): o corpo bate e PARA ou RICOCHETEIA (o tronco desenhado no cliente e mais largo
			-- que o colisor do servidor, entao a batida pode acontecer a alguns studs do colisor). Vale:
			--   a) perto do tronco ainda em velocidade; b) freada brusca ou inversao de direcao perto de um tronco;
			--   c) freada/inversao contra qualquer obstaculo (rocha, muro): impacto sem derrubar.
			local t0 = os.clock()
			local last = root.Position
			local lastV = Vector3.zero
			local lastSpeed = 0
			local pc = api.getPlayerCombat(p)
			local impacted = nil
			pc.thrownUntil = os.clock() + 1.6
			while os.clock() - t0 < 1.5 and root.Parent do
				task.wait(0.05)
				local v = flat(root.Position - last) / 0.05
				last = root.Position
				local sp = v.Magnitude
				local hitT, hd = nearestTree(root.Position, 16, 0)
				local flying = os.clock() - t0 < flightT + 0.35
				local brake = flying and lastSpeed > 30 and (sp < lastSpeed * 0.45 or v:Dot(lastV) < 0)
				local prevV = lastV
				lastSpeed, lastV = sp, v
				local nearTrunk = hitT and hd < hitT.part.Size.X * 0.5 + 3.2 and sp > 12
				local braceTrunk = hitT and brake and hd < hitT.part.Size.X * 0.5 + 6
				local wall = nil
				if brake and not braceTrunk and not nearTrunk then
					local fwd = if prevV.Magnitude > 1 then prevV.Unit else dir
					wall = EA.raycast(root.Position - fwd * 1.5, fwd * 7)
					if wall and math.abs(wall.Normal.Y) > 0.6 then
						wall = nil -- chao/rampa nao e parede
					end
				end
				if nearTrunk or braceTrunk or wall then
					local force = math.clamp(speed / cfg.maxSpeed, 0.3, 1)
					-- sem empurrao de volta: o corpo fica pregado (o cliente faz o "wall splat")
					ctx:hitPlayer(p, cfg.impactDmg * (0.5 + 0.7 * force), "tree", nil, true)
					local hitDir = if prevV.Magnitude > 1 then prevV.Unit else dir
					local fells = (not wall) and force >= cfg.fellForce
					local splatDur = if fells then 0.55 else 1.15
					impacted = os.clock() + splatDur
					api.vfxTo(p, "WallSplat", root.Position, e.spec.vfxColor, splatDur, hitDir)
					if wall then
						ctx:fx("impact", { pos = wall.Position, dir = hitDir, force = force * 0.8, target = p.Character, fells = false, normal = wall.Normal })
					else
						local hitPos = hitT.part.Position + (root.Position - hitT.part.Position) * Vector3.new(1, 0, 1) * 0.6
						hitPos = Vector3.new(hitPos.X, root.Position.Y, hitPos.Z)
						ctx:fx("impact", { pos = hitPos, dir = hitDir, force = force, tree = hitT.model, base = hitT.model:GetAttribute("TreeBasePos"),
							target = p.Character, fells = fells, trunkR = hitT.part.Size.X * 0.5 })
						if fells then
							-- a arvore cede depois do hit-stop: o jogador cai junto com o estalo
							task.delay(0.14, function()
								fellTree(hitT, hitDir, ctx)
							end)
						end
					end
					EA.stats.TailTreeThrow = EA.stats.TailTreeThrow or {}
					EA.stats.TailTreeThrow.worldHits = (EA.stats.TailTreeThrow.worldHits or 0) + 1
					break
				end
			end
			pc.thrownUntil = if impacted then impacted else 0
			ctx:at(cfg.windup + cfg.hold + 0.6)
		end,
	})

	-- =================================================================================
	-- MINI BOSS N.4 — CORTE DUPLO EM X (raiz e petala)
	-- As duas foices riscam em cruz: uma meia-lua magenta (petala) e uma vinho-escura (raiz) se cruzam e viajam juntas;
	-- no cruzamento gira um botao de flor. Persegue com curva limitada. Abaixo de 50% de vida ele le para onde o jogador
	-- costuma fugir e manda um segundo X atrasado mirando esse lado.
	-- =================================================================================
	local function launchX(ctx, cfg, from, dir, idx, rot)
		local e = ctx.e
		local id = "x" .. idx
		local root = ctx.targetRoot
		ctx:fx("launch", { i = idx, from = from, dir = dir, speed = cfg.speed, life = cfg.life, rot = rot, target = root and root.Parent, homing = cfg.homing })
		local done = false
		local function finish(kind, pos, extra)
			if done then
				return
			end
			done = true
			local data = { i = idx, pos = pos, kind = kind }
			for k2, v2 in pairs(extra or {}) do
				data[k2] = v2
			end
			ctx:fx("burst", data)
		end
		EA.spawnProjectile({
			pos = from, vel = dir * cfg.speed, radius = cfg.radius, life = cfg.life,
			homing = if root then { target = root, rate = cfg.homing } else nil,
			onPlayer = function(info, p)
				local kd = unitFlat(info.root.Position - p)
				ctx:hitPlayer(info.player, cfg.dmg, id, kd, true)
				finish("player", p)
			end,
			onWorld = function(hit)
				finish("world", hit.Position, { normal = hit.Normal })
			end,
			onExpire = function(p)
				finish("air", p)
			end,
		})
	end

	EA.register({
		id = "PetalCrossCut",
		cooldown = 9,
		maxTime = 6,
		run = function(ctx)
			local e = ctx.e
			local cfg = e.spec.crossCut
			local hpFrac = e.health / math.max(1, e.spec.maxHealth)
			EA.faceTo(e, ctx:targetPos())
			e.model:SetAttribute("AttackPattern", 2)
			ctx:pose("Windup", cfg.windup)
			ctx:fx("windup", { dur = cfg.windup })
			ctx.onTick = function(dt)
				EA.faceTo(e, ctx:targetPos(), dt * 4)
			end
			if not ctx:at(cfg.windup) then
				return
			end
			ctx.onTick = nil
			-- as foices riscam o X no ar (dois tracos) e so entao o corte e lancado
			local CARVE = 0.18
			ctx:pose("Strike", 0.36)
			local from = e.root.Position + Vector3.new(0, 1, 0) + unitFlat(e.root.CFrame.LookVector) * 4
			local tp = ctx:targetPos()
			local dir = (tp - from)
			dir = if dir.Magnitude > 0.1 then dir.Unit else unitFlat(e.root.CFrame.LookVector)
			ctx:fx("carve", { i = 1, from = from, dir = dir, rot = 0 })
			if not ctx:at(cfg.windup + CARVE) then
				return
			end
			launchX(ctx, cfg, from, dir, 1, 0)
			-- leitura do jogador (abaixo de 50%): o segundo X mira o lado para onde ele esta fugindo
			if hpFrac < 0.5 and ctx.targetRoot then
				if not ctx:at(cfg.windup + CARVE + 0.4) then
					return
				end
				local root = ctx.targetRoot
				if root.Parent then
					local v = flat(root.AssemblyLinearVelocity)
					local lead = root.Position + v * 0.55
					local f2 = e.root.Position + Vector3.new(0, 1, 0) + unitFlat(e.root.CFrame.LookVector) * 4
					local d2 = lead - f2
					d2 = if d2.Magnitude > 0.1 then d2.Unit else dir
					ctx:pose("Strike", 0.36)
					ctx:fx("carve", { i = 2, from = f2, dir = d2, rot = math.rad(25) })
					if not ctx:at(cfg.windup + CARVE * 2 + 0.4) then
						return
					end
					launchX(ctx, cfg, f2, d2, 2, math.rad(25))
				end
			end
			ctx:at(cfg.windup + CARVE + 0.5 + (if hpFrac < 0.5 then CARVE + 0.4 else 0))
		end,
	})

	-- =================================================================================
	-- BOSS N.5 (REI SAKURA) — utilitarios de territorio
	-- =================================================================================
	local function territory(e, pos, margin)
		-- mantem qualquer ponto (do chefe ou do jogador) dentro do territorio do chefe
		local home = e.homePos
		local maxR = (e.spec.leashRange or 90) - (margin or 10)
		local d = flat(pos - home)
		if d.Magnitude > maxR then
			d = d.Unit * maxR
		end
		return V3(home.X + d.X, pos.Y, home.Z + d.Z)
	end
	local function setBossAt(e, pos, airH)
		local p = territory(e, pos, 6)
		local gy = api.groundYAt(p.X, p.Z)
		e.pos = V3(p.X, gy, p.Z)
		e.airHeight = airH or 0
		e.targetAirHeight = airH or 0
		e.airVelY = 0
		-- aplica ja (o efeito de reaparecer usa a posicao nova neste mesmo quadro)
		e.root.CFrame = CFrame.new(p.X, gy + (e.hipOffset or 3) + e.airHeight, p.Z) * CFrame.Angles(0, e.yaw or 0, 0)
	end

	-- =================================================================================
	-- BOSS N.5 — TORNADO DE PETALAS ("Vortice do Rei")
	-- O Rei crava a alabarda e gira: o chao em volta do jogador comeca a girar (aviso), o tornado nasce ali e anda
	-- devagar atras dele, puxando em espiral (correr ou dar dash escapa). Quem entra no nucleo e erguido e girado
	-- dentro do funil, levando cortes; no fim o tornado EXPLODE em petalas e arremessa para fora. Furia (<50%):
	-- o tornado anda mais rapido, dura mais e o Rei avanca junto com ele.
	-- =================================================================================
	EA.register({
		id = "PetalTornado",
		cooldown = 13,
		maxTime = 9,
		run = function(ctx)
			local e = ctx.e
			local cfg = e.spec.petalTornado
			local fury = e.fury == true
			local dur = cfg.duration + (if fury then 0.8 else 0)
			local move = cfg.moveSpeed * (if fury then 1.45 else 1)
			-- nasce entre o Rei e o jogador, mais perto do jogador (nunca colado nele: da tempo de reagir)
			local tp = ctx:targetPos()
			local toP = flat(tp - e.pos)
			local c = e.pos + (if toP.Magnitude > 0.1 then toP.Unit else unitFlat(e.root.CFrame.LookVector)) * math.max(4, toP.Magnitude - cfg.spawnGap)
			c = territory(e, c, 12)
			c = V3(c.X, api.groundYAt(c.X, c.Z), c.Z)
			EA.faceTo(e, tp)
			ctx:pose("Cast", cfg.windup)
			ctx:fx("windup", { pos = c, dur = cfg.windup, r = cfg.coreR, pullR = cfg.pullR })
			if not ctx:at(cfg.windup) then
				return
			end
			-- o tornado existe no mundo: posicao publicada no modelo (os clientes puxam e desenham a partir dela)
			local untilT = Workspace:GetServerTimeNow() + dur
			e.model:SetAttribute("VortexPos", c)
			e.model:SetAttribute("VortexUntil", untilT)
			e.model:SetAttribute("VortexPullR", cfg.pullR)
			e.model:SetAttribute("VortexPull", cfg.pullSpeed)
			e.model:SetAttribute("VortexCoreR", cfg.coreR)
			e.model:SetAttribute("VortexLift", cfg.liftH)
			ctx:fx("spawn", { pos = c, dur = dur, r = cfg.coreR, h = cfg.height })
			ctx:pose("Spin", dur)
			local carried = {}
			local function clearVortex()
				e.model:SetAttribute("VortexUntil", 0)
				e.model:SetAttribute("VortexPos", nil)
				for pl in pairs(carried) do
					if pl.Character then
						pl.Character:SetAttribute("VortexCarry", nil)
					end
				end
			end
			ctx.onEnd = function()
				clearVortex()
			end
			local tickAt, tickN = 0, 0
			local pubAcc = 0
			ctx.onTick = function(dt, t)
				local lt = t - cfg.windup
				-- anda atras do alvo (curva limitada) e nunca sai do territorio
				local want = flat(ctx:targetPos() - c)
				if want.Magnitude > 1 then
					c += want.Unit * math.min(want.Magnitude, move * dt)
				end
				c = territory(e, c, 12)
				c = V3(c.X, api.groundYAt(c.X, c.Z), c.Z)
				pubAcc += dt
				if pubAcc > 0.06 then
					pubAcc = 0
					e.model:SetAttribute("VortexPos", c)
				end
				-- o Rei acompanha de longe girando (na furia, avanca junto)
				EA.faceTo(e, c, dt * 6)
				if fury then
					local tb = flat(c - e.pos)
					if tb.Magnitude > 12 then
						api.moveWithObstacleAvoidance(e, tb.Unit, e.spec.walkSpeed * 0.9, dt)
					end
				end
				-- captura: quem chega ao nucleo e erguido (o cliente faz o giro; o servidor confere a distancia)
				for _, info in ipairs(EA.playersInSphere(c + V3(0, 3, 0), cfg.coreR)) do
					local pl = info.player
					if not carried[pl] and pl.Character and not (api.isIFrame and api.isIFrame(pl)) then
						carried[pl] = true
						pl.Character:SetAttribute("VortexCarry", e.model.Name)
						local pc = api.getPlayerCombat(pl)
						pc.thrownUntil = os.clock() + dur + 1
						ctx:fx("catch", { target = pl.Character })
					end
				end
				-- cortes das petalas: em quem esta sendo carregado e em quem raspa a borda
				if lt >= tickAt then
					tickAt = lt + cfg.tick
					tickN += 1
					for pl in pairs(carried) do
						ctx:hitPlayer(pl, cfg.tickDmg, "tk" .. tickN, nil, false)
					end
					for _, info in ipairs(EA.playersInSphere(c + V3(0, 3, 0), cfg.coreR + 3)) do
						if not carried[info.player] then
							ctx:hitPlayer(info.player, cfg.tickDmg * 0.5, "tk" .. tickN, nil, false)
						end
					end
				end
			end
			if not ctx:at(cfg.windup + dur) then
				return
			end
			ctx.onTick = nil
			-- explosao: as petalas estouram para fora e arremessam quem estava dentro
			ctx:fx("burst", { pos = c, r = cfg.burstR, fury = fury })
			for pl in pairs(carried) do
				local r = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
				if r then
					pl.Character:SetAttribute("VortexCarry", nil)
					ctx:hitPlayer(pl, cfg.burstDmg, "burst", nil, true)
					local out = unitFlat(r.Position - c, unitFlat(r.Position - e.pos))
					-- o arremesso nunca leva para fora do territorio: encurta se a borda estiver perto
					local room = (e.spec.leashRange or 90) - 8 - flat(r.Position - e.homePos).Magnitude
					local sp = math.clamp(room * 2.2, 20, cfg.flingSpeed)
					api.vfxTo(pl, "GrabThrow", c, e.spec.vfxColor, sp, out * 10 + V3(0, cfg.flingUp, 0), 0.12)
				end
			end
			ctx:hitSphere(c + V3(0, 2, 0), cfg.burstR, cfg.burstDmg * 0.6, "burst", { push = true, heavy = true })
			clearVortex()
			ctx:pose("Recover", 0.7)
			ctx:at(cfg.windup + dur + 0.7)
			ctx.recover = 0.3
		end,
	})

	-- =================================================================================
	-- BOSS N.5 — EXECUCAO AEREA ("Queda do Rei")
	-- 1) o Rei se desfaz em petalas e reaparece ATRAS do jogador (janela curta: dash escapa);
	-- 2) golpe ascendente: o jogador sobe ~14 studs; 3) no alto, o Rei reaparece ACIMA dele e o crava no chao;
	-- 4) o chao quebra (cratera, placas que se levantam, lascas), arvores proximas podem cair. Nunca sai do
	-- territorio. Jogador ja voando alto: pula direto para a queda. Errou o ascendente: o Rei fica exposto.
	-- Furia: a cratera solta uma segunda onda de lascas em anel.
	-- =================================================================================
	EA.register({
		id = "AerialExecution",
		cooldown = 15,
		maxTime = 7,
		run = function(ctx)
			local e = ctx.e
			local cfg = e.spec.aerialExec
			local p, root = ctx.player, ctx.targetRoot
			if not (p and root and root.Parent) then
				return
			end
			local gyP = api.groundYAt(root.Position.X, root.Position.Z)
			local inAir = root.Position.Y - gyP > cfg.airSkip
			-- some em petalas
			ctx:pose("Dash", cfg.vanish)
			ctx:fx("vanish", { from = e.root.Position, dur = cfg.vanish })
			if not ctx:at(cfg.vanish) then
				return
			end
			local t = cfg.vanish
			if not inAir then
				-- reaparece nas costas do jogador
				local back = unitFlat(-root.CFrame.LookVector, unitFlat(root.Position - e.pos))
				local behind = root.Position + back * cfg.behindDist
				setBossAt(e, behind, 0)
				EA.faceTo(e, root.Position)
				e.yaw = e.targetYaw
				ctx:fx("appear", { pos = e.root.Position, look = -back, kind = "behind" })
				ctx:pose("Windup", cfg.reaction)
				if not ctx:at(t + cfg.reaction) then
					return
				end
				t += cfg.reaction
				-- golpe ascendente
				ctx:pose("Strike", 0.36)
				root = ctx.targetRoot
				local ok = false
				if root and root.Parent then
					local d = root.Position - e.root.Position
					ok = flat(d).Magnitude <= cfg.uppercutRange and math.abs(d.Y) < 6 and not (api.isIFrame and api.isIFrame(p))
				end
				ctx:fx("uppercut", { pos = e.root.Position + unitFlat(e.root.CFrame.LookVector) * 3, hit = ok, target = if ok then p.Character else nil })
				if not ok then
					-- errou: fica exposto (janela de punicao)
					ctx:pose("Recover", cfg.missRecover)
					ctx:at(t + cfg.missRecover)
					return
				end
				ctx:hitPlayer(p, cfg.launchDmg, "launch", nil, false)
				local pc = api.getPlayerCombat(p)
				pc.thrownUntil = os.clock() + 2.5
				api.vfxTo(p, "AirLaunch", root.Position, e.spec.vfxColor, cfg.launchUp, nil)
				-- o Rei sobe um pouco junto (pulo) e some de novo antes do topo
				e.airVelY = 30
				if not ctx:at(t + cfg.riseT) then
					return
				end
				t += cfg.riseT
			end
			-- reaparece ACIMA do jogador e crava no chao
			root = ctx.targetRoot
			if not (root and root.Parent) then
				return
			end
			local above = root.Position
			local gyA = api.groundYAt(above.X, above.Z)
			setBossAt(e, above + unitFlat(-root.CFrame.LookVector) * 1.5, math.max(2, above.Y - gyA + cfg.aboveH))
			ctx:fx("appear", { pos = e.root.Position, look = V3(0, -1, 0), kind = "above", target = p.Character })
			ctx:pose("Windup", cfg.slamWind)
			if not ctx:at(t + cfg.slamWind) then
				return
			end
			t += cfg.slamWind
			ctx:pose("Strike", 0.4)
			root = ctx.targetRoot
			local caught = false
			if root and root.Parent then
				local d = root.Position - e.root.Position
				caught = d.Magnitude < cfg.slamCatch and not (api.isIFrame and api.isIFrame(p))
			end
			local slamAt = if root and root.Parent then root.Position else e.root.Position
			slamAt = territory(e, slamAt, 8)
			local gyS = api.groundYAt(slamAt.X, slamAt.Z)
			if caught then
				api.vfxTo(p, "AirSlam", V3(slamAt.X, gyS, slamAt.Z), e.spec.vfxColor, cfg.slamSpeed, nil)
				local pc = api.getPlayerCombat(p)
				pc.thrownUntil = os.clock() + 1.6
			end
			ctx:fx("slamStart", { from = e.root.Position, to = V3(slamAt.X, gyS, slamAt.Z), caught = caught })
			-- o Rei desce junto com o golpe
			e.targetAirHeight = 0
			e.airVelY = -cfg.slamSpeed * 0.6
			e.pos = V3(slamAt.X, gyS, slamAt.Z) + unitFlat(e.root.CFrame.LookVector, V3(0, 0, 1)) * -3
			-- espera o corpo chegar ao chao (ou um limite curto)
			local t0 = os.clock()
			while os.clock() - t0 < 0.45 do
				if not ctx:valid() then
					return
				end
				local r = ctx.targetRoot
				if not caught or not (r and r.Parent) or r.Position.Y - api.groundYAt(r.Position.X, r.Position.Z) < 4.5 then
					break
				end
				task.wait(0.03)
			end
			local impactPos = V3(slamAt.X, gyS, slamAt.Z)
			if caught then
				ctx:hitPlayer(p, cfg.slamDmg, "slam", nil, true)
			end
			ctx:hitSphere(impactPos + V3(0, 2, 0), cfg.quakeR, cfg.quakeDmg, "quake", { push = true })
			-- arvores perto da cratera tombam para fora
			local felled = 0
			for _, tr in ipairs(trunkList()) do
				if felled < 2 and tr.part.Parent and not fallen[tr.model] then
					local dd = flat(tr.part.Position - impactPos).Magnitude
					if dd < cfg.fellR then
						felled += 1
						fellTree(tr, unitFlat(tr.part.Position - impactPos), ctx)
					end
				end
			end
			ctx:fx("slam", { pos = impactPos, r = cfg.quakeR, caught = caught, target = if caught then p.Character else nil, fury = e.fury == true })
			if e.fury then
				-- furia: segunda onda de lascas em anel
				task.delay(0.45, function()
					if ctx.e.alive then
						ctx:fx("aftershock", { pos = impactPos, r = cfg.quakeR * 1.6 })
						ctx:hitSphere(impactPos + V3(0, 1.5, 0), cfg.quakeR * 1.6, cfg.quakeDmg * 0.8, "quake2", { push = true })
					end
				end)
			end
			ctx:pose("Recover", cfg.recover)
			ctx:at(t + 0.45 + cfg.recover)
			ctx.recover = 0.25
		end,
	})
end
