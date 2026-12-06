-- IA de esgrima dos inimigos rigados (E01..E15). Sem poderes/habilidades: so combate corpo a corpo inteligente.
-- Comportamentos: patrulha, rugido de engajamento, circular em guarda (strafe), combos encadeados que se adaptam
-- a distancia, finta, punir o jogador que errou o golpe, esquiva (dash para tras/lados com i-frames curtos),
-- dash de aproximacao, ataque em investida (gap closer), recuo com dash apos o combo, postura (poise) e atordoamento.
-- O dano usa as janelas de EnemyMoves (mesma fonte da animacao do cliente).
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EnemyMoves = require(ReplicatedStorage:WaitForChild("EnemyMoves"))
local Moves = EnemyMoves.Moves

local AI = {}

-- api: funcoes do servidor de combate injetadas (evita duplicar logica)
local api

function AI.init(a)
	api = a
end

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

function AI.newState()
	return {
		move = nil, moveName = "", t = 0, ts = 1, hitDone = {}, chain = {}, lastChain = 0,
		nextThink = 0, attackReadyAt = os.clock() + 0.8, evadeReadyAt = 0, gapReadyAt = 0, dashReadyAt = 0,
		strafeFlipAt = 0, roaredAt = -999, engaged = false, poise = 0, poiseAt = 0, patrolGoal = nil, pauseUntil = 0,
		lungeDir = Vector3.new(0, 0, -1),
	}
end

local function setAct(e, name, ts)
	e.model:SetAttribute("Act", name)
	e.model:SetAttribute("ActT", Workspace:GetServerTimeNow())
	e.model:SetAttribute("ActS", ts)
end

local function play(e, name, ts)
	local mv = Moves[name]
	if not mv then
		return false
	end
	local sk = e.sk
	sk.move = mv
	sk.moveName = name
	sk.t = 0
	sk.ts = ts or 1
	table.clear(sk.hitDone)
	local look = e.root.CFrame.LookVector
	sk.lungeDir = flat(look).Unit
	setAct(e, name, sk.ts)
	return true
end

local function stopMove(e)
	local sk = e.sk
	sk.move = nil
	sk.moveName = ""
	sk.jumpH = nil
	e.model:SetAttribute("Act", "")
end

local function faceTo(e, pos, rate)
	local d = flat(pos - e.pos)
	if d.Magnitude > 0.05 then
		local want = math.atan2(-d.X, -d.Z)
		if rate then
			local diff = (want - e.targetYaw + math.pi) % (math.pi * 2) - math.pi
			e.targetYaw += math.clamp(diff, -rate, rate)
		else
			e.targetYaw = want
		end
	end
end

-- deslocamento direto (investidas/dashes) com parada em obstaculos e sem atravessar o jogador
local function slide(e, dir, dist)
	if dist <= 0 or dir.Magnitude < 0.05 then
		return
	end
	dir = flat(dir).Unit
	local hit = api.checkObstacleAhead(e.pos, dir, dist + e.root.Size.X * 0.5)
	if hit then
		return
	end
	local np = e.pos + dir * dist
	local gy = api.groundYAt(np.X, np.Z)
	local cy = api.groundYAt(e.pos.X, e.pos.Z)
	if gy - cy > e.H * 0.35 then
		return -- parede/degrau alto: nao sobe
	end
	e.pos = Vector3.new(np.X, gy, np.Z)
end

local function pickChain(e)
	local combos = e.style.combos
	local n = #combos
	local i = math.random(1, n)
	if i == e.sk.lastChain and n > 1 then
		i = (i % n) + 1
	end
	e.sk.lastChain = i
	local c = table.clone(combos[i])
	if c[1] ~= "Feint" and math.random() < (e.style.ai.feint or 0) * 0.5 then
		table.insert(c, 1, "Feint")
	end
	return c
end

-- aplica dano das janelas do golpe atual
local function strikeCheck(e, mv, t0, t1, target)
	if not mv.hits then
		return
	end
	local ai = e.style.ai
	local range = ai.reach * (mv.reach or 1) + 1.5
	local half = math.rad((mv.arc or 90) * 0.5)
	local look = flat(e.root.CFrame.LookVector).Unit
	for i, h in ipairs(mv.hits) do
		if t1 >= h[1] and t0 <= h[2] then
			for _, pr in ipairs(api.playersNear(e.pos, range + 3, e.H * 0.9 + e.airHeight)) do
				local key = i .. ":" .. pr.player.UserId
				if not e.sk.hitDone[key] then
					local to = flat(pr.root.Position - e.pos)
					local ok = to.Magnitude < 2.5
					if not ok and to.Magnitude <= range then
						local ang = math.acos(math.clamp(to.Unit:Dot(look), -1, 1))
						ok = ang <= half
					end
					if ok then
						e.sk.hitDone[key] = true
						local dmg = e.spec.damage * (mv.dmg or 1) * api.enemyDamageMult(e)
						local kd = if to.Magnitude > 0.1 then to.Unit else look
						local landed = api.damagePlayer(pr.player, dmg, kd, mv.heavy == true)
						if landed and mv.launch then
							pr.root.AssemblyLinearVelocity = kd * 18 + Vector3.new(0, 46, 0)
						end
						if landed then
							api.vfx("HitImpact", pr.root.Position, e.style.fx.a, math.floor(dmg + 0.5), false)
						end
					end
				end
			end
		end
	end
end

local function dashDistance(e)
	return math.min(22, 7 + e.H * 0.55)
end

-- executa o golpe/acao em andamento; retorna true enquanto ocupado
local function runMove(e, dt, target, targetRoot)
	local sk = e.sk
	local mv = sk.move
	if not mv then
		return false
	end
	local t0 = sk.t
	sk.t += dt * sk.ts
	local t1 = sk.t
	local name = sk.moveName
	-- rastreia o alvo durante a preparacao; trava ao comecar o golpe
	local firstHit = mv.hits and mv.hits[1][1] or mv.dur
	if targetRoot and t1 < firstHit - 0.05 then
		faceTo(e, targetRoot.Position, dt * (if e.style.ai.armor >= 2 then 3.2 else 5.5))
		sk.lungeDir = flat(targetRoot.Position - e.pos)
		if sk.lungeDir.Magnitude < 0.05 then
			sk.lungeDir = flat(e.root.CFrame.LookVector)
		end
		sk.lungeDir = sk.lungeDir.Unit
	end
	-- investida
	if mv.lunge then
		local a, b, d = mv.lunge[1], mv.lunge[2], mv.lunge[3]
		local seg = math.max(0, math.min(t1, b) - math.max(t0, a))
		if seg > 0 then
			local stopDist = e.style.ai.reach * 0.35
			local far = not targetRoot or flat(targetRoot.Position - e.pos).Magnitude > stopDist
			if far then
				slide(e, sk.lungeDir, d * e.H * seg / (b - a))
			end
		end
	end
	-- dashes de movimento
	if name:sub(1, 4) == "Dash" and name ~= "DashStrike" then
		local dir = sk.dashDir or sk.lungeDir
		local seg = math.max(0, math.min(t1, mv.dur * 0.75) - t0)
		slide(e, dir, dashDistance(e) * seg / (mv.dur * 0.75))
	end
	-- salto
	if mv.jump then
		local a, b, h = mv.jump[1], mv.jump[2], mv.jump[3]
		if t1 > a and t1 < b then
			local f = (t1 - a) / (b - a)
			sk.jumpH = 4 * h * e.H * f * (1 - f)
		else
			sk.jumpH = nil
		end
	end
	strikeCheck(e, mv, t0, t1, target)
	if t1 >= mv.dur then
		stopMove(e)
		return false
	end
	return true
end

-- reacao a dano (chamado por applyHitToEnemy)
function AI.onHit(e, dmg, heavy)
	local sk = e.sk
	if not sk then
		return
	end
	local now = os.clock()
	if now - sk.poiseAt > 3 then
		sk.poise = 0
	end
	sk.poiseAt = now
	sk.poise += dmg
	local armor = e.style.ai.armor or 0
	local maxH = api.enemyMaxHealth(e)
	local breakPoise = sk.poise > maxH * (0.06 + armor * 0.05)
	local mv = sk.move
	local attacking = mv and mv.hits ~= nil
	local inWindup = attacking and sk.t < mv.hits[1][1]
	local interrupt = false
	if breakPoise then
		interrupt = true
	elseif heavy and armor == 0 then
		interrupt = not attacking or inWindup
	elseif heavy and armor == 1 then
		interrupt = inWindup and math.random() < 0.5
	end
	if interrupt and sk.moveName ~= "Stagger" and sk.moveName ~= "Death" then
		sk.poise = 0
		table.clear(sk.chain)
		play(e, "Stagger", 1)
		sk.attackReadyAt = os.clock() + 0.6
	end
end

function AI.step(e, dt, now)
	local sk = e.sk
	local spec, style, ai = e.spec, e.style, e.style.ai
	local spd = api.enemySpeedMult(e) * (ai.speed or 1)
	e.moveSpeedNorm = 0
	local strafe = 0

	local target, targetRoot, dist = api.findNearestPlayer(e.pos, spec.aggroRange * (if e.eventBuffed then 1.15 else 1))
	if target and api.getPlayerCombat(target).thrownUntil > now then
		target, targetRoot = nil, nil
	end
	local homeD = flat(e.pos - e.homePos).Magnitude
	if targetRoot and flat(targetRoot.Position - e.homePos).Magnitude > spec.leashRange + 14 then
		target, targetRoot = nil, nil
	end
	if homeD > spec.leashRange + 6 then
		sk.returning = true
	end

	local busy = runMove(e, dt, target, targetRoot)

	if not busy then
		if sk.returning then
			target, targetRoot = nil, nil
			table.clear(sk.chain)
			local toH = flat(e.homePos - e.pos)
			if toH.Magnitude < 4 then
				sk.returning = false
			else
				api.moveWithObstacleAvoidance(e, toH.Unit, spec.chaseSpeed * spd, dt)
			end
			-- recupera vida ao voltar (sem exploit de puxar e fugir)
			local maxH = api.enemyMaxHealth(e)
			if e.health < maxH then
				e.health = math.min(maxH, e.health + maxH * 0.25 * dt)
				e.humanoid.Health = math.min(e.humanoid.MaxHealth, e.health)
				e.model:SetAttribute("Health", e.health)
				api.refreshEnemyBar(e)
			end
			sk.engaged = false
		elseif targetRoot then
			local pc = api.getPlayerCombat(target)
			local tpos = targetRoot.Position
			local to = flat(tpos - e.pos)
			dist = to.Magnitude
			local dir = if dist > 0.05 then to.Unit else flat(e.root.CFrame.LookVector).Unit
			local reach = ai.reach
			if not sk.engaged then
				sk.engaged = true
				sk.nextThink = now + 0.25
				if ai.roar and now - sk.roaredAt > 25 then
					sk.roaredAt = now
					faceTo(e, tpos)
					play(e, "Roar", 1)
				end
			end
			faceTo(e, tpos, dt * 7)
			-- recuo apos terminar a corrente (antes de decidir: garante a pausa entre combos)
			if not sk.move and #sk.chain == 0 and sk.wasAttacking then
				sk.wasAttacking = false
				sk.attackReadyAt = now + spec.attackCooldown * api.enemyCooldownMult(e) * (1.25 - ai.aggr * 0.6) * (0.8 + math.random() * 0.4)
				if math.random() < ai.dashOut and dist < reach * 1.2 then
					sk.dashDir = -dir
					e.iframeUntil = now + 0.2
					play(e, "DashB", 1)
				end
			end
			if not sk.move and now >= sk.nextThink then
				sk.nextThink = now + ai.think * (0.75 + math.random() * 0.5)
				local sinceAtk = now - pc.lastAttackAt
				local r = math.random()
				-- 1) continua a corrente de combo
				if #sk.chain > 0 then
					if dist <= reach * 1.3 then
						local nm = table.remove(sk.chain, 1)
						play(e, nm, 1)
					elseif dist <= reach * 2.4 and math.random() < ai.dashIn + 0.2 then
						sk.dashDir = dir
						play(e, "DashF", 1)
					else
						table.clear(sk.chain)
						sk.attackReadyAt = now + 0.4
					end
					sk.nextThink = now + (ai.comboGap or 0.1)
				-- 2) esquiva lendo o golpe do jogador
				elseif sinceAtk < 0.22 and dist < reach * 1.15 and now >= sk.evadeReadyAt and r < ai.evade then
					sk.evadeReadyAt = now + 3.2 / math.max(0.3, ai.aggr)
					local side = Vector3.new(-dir.Z, 0, dir.X) * (if math.random() < 0.5 then 1 else -1)
					local nm
					if math.random() < 0.55 then
						sk.dashDir = -dir
						nm = "DashB"
					else
						sk.dashDir = side
						nm = if side:Dot(flat(e.root.CFrame.RightVector)) > 0 then "DashR" else "DashL"
					end
					e.iframeUntil = now + 0.32
					play(e, nm, 1)
					-- contra-ataque logo apos esquivar
					if math.random() < ai.punish then
						sk.chain = { style.combos[math.random(1, #style.combos)][1] }
						sk.attackReadyAt = now
					end
				-- 3) pune o jogador que acabou de errar/terminar o combo
				elseif sinceAtk > 0.3 and sinceAtk < 0.85 and dist <= reach * 1.05 and now >= sk.attackReadyAt - 0.4 and r < ai.punish then
					sk.chain = pickChain(e)
					if sk.chain[1] == "Feint" then
						table.remove(sk.chain, 1)
					end
					play(e, table.remove(sk.chain, 1), 1.08)
				-- 4) combo normal quando em alcance
				elseif dist <= reach * 1.0 and now >= sk.attackReadyAt then
					sk.chain = pickChain(e)
					play(e, table.remove(sk.chain, 1), 1)
				-- 5) ataque em investida para encurtar distancia
				elseif dist > reach * 1.5 and dist < reach * 3.6 and now >= sk.gapReadyAt and now >= sk.attackReadyAt and r < ai.gap then
					sk.gapReadyAt = now + 5.5 - ai.aggr * 2
					faceTo(e, tpos)
					play(e, ai.gapCloser or "DashStrike", 1)
				-- 6) dash para frente quando longe
				elseif dist > reach * 2.2 and now >= sk.dashReadyAt and r < ai.dashIn * 0.6 then
					sk.dashReadyAt = now + 2.5
					sk.dashDir = dir
					play(e, "DashF", 1)
				end
			end
			if not sk.move then
				-- movimento continuo entre decisoes
				if dist > reach * 1.15 then
					local run = dist > reach * 2 and 1 or 0.65
					local weave = Vector3.new(-dir.Z, 0, dir.X) * math.sin(now * 1.3 + e.seedIdx) * 0.25
					api.moveWithObstacleAvoidance(e, (dir + weave).Unit, spec.chaseSpeed * spd * run, dt)
					faceTo(e, tpos, dt * 9)
				else
					-- circula em guarda mantendo a distancia preferida
					if now >= sk.strafeFlipAt then
						sk.strafeFlipAt = now + 1.6 + math.random() * 2.4
						if math.random() < 0.45 then
							e.strafeSign = -e.strafeSign
						end
					end
					local tang = Vector3.new(-dir.Z, 0, dir.X) * e.strafeSign
					local radial = dir * math.clamp((dist - ai.pref) / math.max(1, ai.pref), -1, 1)
					local mdir = tang * 0.8 + radial
					if mdir.Magnitude > 0.05 then
						local yawKeep = e.targetYaw
						api.moveWithObstacleAvoidance(e, mdir.Unit, spec.walkSpeed * spd * 0.5, dt)
						e.targetYaw = yawKeep
						faceTo(e, tpos, dt * 9)
						e.moveSpeedNorm = 0.35
						strafe = e.strafeSign
					end
				end
			end
			if sk.move and sk.move.hits then
				sk.wasAttacking = true
			end
		else
			-- patrulha calma pelo territorio
			sk.engaged = false
			table.clear(sk.chain)
			if now < sk.pauseUntil then
				-- observa
			else
				if not sk.patrolGoal or flat(sk.patrolGoal - e.pos).Magnitude < 2.5 then
					if sk.patrolGoal then
						sk.patrolGoal = nil
						sk.pauseUntil = now + 1.5 + math.random() * 2.5
					else
						local a = math.random() * math.pi * 2
						local r = 6 + math.random() * 12
						sk.patrolGoal = e.homePos + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
					end
				else
					local d = flat(sk.patrolGoal - e.pos)
					api.moveWithObstacleAvoidance(e, d.Unit, spec.walkSpeed * 0.45, dt)
				end
			end
		end
	end

	-- salto de obstaculo pedido pelo desvio
	if e.airVelY > 0 and not sk.move then
		e.airVelY = 0
		play(e, "Jump", 1)
	end
	e.airVelY = 0

	e.state = if sk.engaged then "Chase" else "Patrol"
	e.model:SetAttribute("Engaged", sk.engaged)
	e.model:SetAttribute("Strafe", strafe)
	e.model:SetAttribute("ActionState", if sk.engaged then "Chase" else "Patrol")
	if sk.move and sk.moveName:sub(1, 4) == "Dash" then
		e.moveSpeedNorm = 1
	end

	-- transformacao da raiz
	local gy = api.groundYAt(e.pos.X, e.pos.Z)
	e.airHeight = sk.jumpH or 0
	e.yaw += ((e.targetYaw - e.yaw + math.pi) % (math.pi * 2) - math.pi) * math.clamp(dt * 9, 0, 1)
	e.root.CFrame = CFrame.new(e.pos.X, gy + e.hipOffset + e.airHeight, e.pos.Z) * CFrame.Angles(0, e.yaw, 0)
	e.model:SetAttribute("MoveSpeedNorm", e.moveSpeedNorm)
end

function AI.reset(e)
	e.sk = AI.newState()
	e.iframeUntil = 0
	e.model:SetAttribute("Act", "")
	e.model:SetAttribute("Engaged", false)
end

return AI
