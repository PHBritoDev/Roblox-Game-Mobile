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
end
