-- IA de esgrima dos inimigos rigados (E01..E15). Sem poderes/habilidades: combate corpo a corpo inteligente.
-- Comportamentos: patrulha, rugido, guarda circulando, CORRENTES de combo com cancelamento fluido (o golpe seguinte
-- entra logo apos o quadro de impacto do anterior), finta, punicao, esquiva com dash (i-frames curtos),
-- dashes encadeados (mini boss/boss, recarga 0.5 s), salto com corte para pegar o jogador no ar, salto evasivo,
-- VOO para os alados (decolagem, perseguicao aerea, mergulho com golpe, pouso), recuo estrategico e
-- leitura do jogador (ritmo de ataques/dashes muda esquiva, punicao e pressao). Limite de atacantes simultaneos
-- por jogador para nao virar um linchamento. Aurora e furia deixam tudo mais agressivo (mais combos seguidos).
-- O dano usa as janelas de EnemyMoves (mesma fonte da animacao do cliente).
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EnemyMoves = require(ReplicatedStorage:WaitForChild("EnemyMoves"))
local Moves = EnemyMoves.Moves

local AI = {}

local api

function AI.init(a)
	api = a
end

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

-- quem esta atacando cada jogador agora (evita varios inimigos golpeando ao mesmo tempo)
local attackers = {} -- [player] = { [e] = untilClock }
local function attackerCount(player, self, now)
	local t = attackers[player]
	if not t then
		return 0
	end
	local n = 0
	for e, untilT in pairs(t) do
		if untilT < now or not e.alive then
			t[e] = nil
		elseif e ~= self then
			n += 1
		end
	end
	return n
end
local function claimAttack(player, e, now, dur)
	attackers[player] = attackers[player] or {}
	attackers[player][e] = now + dur
end

function AI.newState()
	return {
		move = nil, moveName = "", t = 0, ts = 1, hitDone = {}, chain = {}, lastChain = 0,
		nextThink = 0, attackReadyAt = os.clock() + 0.8, evadeReadyAt = 0, gapReadyAt = 0, dashReadyAt = 0,
		strafeFlipAt = 0, roaredAt = -999, engaged = false, poise = 0, poiseAt = 0, patrolGoal = nil, pauseUntil = 0,
		lungeDir = Vector3.new(0, 0, -1), airReadyAt = 0, flyReadyAt = os.clock() + 4, flying = false, flyH = 0,
		flyTarget = 0, flyUntil = 0, retreatUntil = 0, dashSeq = 0, fury = false, powerReadyAt = os.clock() + 3,
	}
end

local function tierOf(e)
	return e.spec.tier or 2
end

local function canFly(e)
	return e.style.fly == true
end

-- VOO (08/12, pedido do criador): sem limite de tempo; teto de 50 m acima do chao para todos os alados e
-- coleira de perseguicao propria no ar (o alado segue quem foge voando ate FLY_LEASH do ponto de origem).
local STUDS_PER_METER = 3.57
AI.MAX_FLY_ALT = 50 * STUDS_PER_METER -- 178.5 studs
local function flyLeash(e)
	return math.max(e.spec.leashRange * 1.8, 34 * STUDS_PER_METER) -- ~34 m (bosses: um pouco mais)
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
	-- ritmo proprio do inimigo (leves mais rapidos) + furia/aurora
	local pace = (e.style.ai.tempo or 1) * (if sk.fury then 1.12 else 1) * (if e.eventBuffed then 1.06 else 1)
	sk.ts = (ts or 1) * (if mv.hits then pace else 1)
	table.clear(sk.hitDone)
	local look = e.root.CFrame.LookVector
	sk.lungeDir = flat(look).Unit
	setAct(e, name, sk.ts)
	return true
end

local function stopMove(e)
	local sk = e.sk
	-- golpe com janela de dano que terminou sem acertar ninguem (furia do Colosso deixa fogo onde bateu)
	if sk.move and sk.move.hits and next(sk.hitDone) == nil and not sk.noHit and api.onEnemyMiss then
		pcall(api.onEnemyMiss, e, sk.move)
	end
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
	if e.sk.flying then
		-- no ar: so respeita o chao (voa por cima de obstaculos baixos)
		local np = e.pos + dir * dist
		e.pos = Vector3.new(np.X, api.groundYAt(np.X, np.Z), np.Z)
		return
	end
	local hit = api.checkObstacleAhead(e.pos, dir, dist + e.root.Size.X * 0.5)
	if hit then
		return
	end
	local np = e.pos + dir * dist
	local gy = api.groundYAt(np.X, np.Z)
	local cy = api.groundYAt(e.pos.X, e.pos.Z)
	if gy - cy > e.H * 0.35 then
		return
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
	-- mini boss/boss, furia e aurora: emendam uma segunda corrente (spam de combos), ate 6 golpes
	local extend = (tierOf(e) >= 4 and 0.35 or 0.1) + (if e.sk.fury then 0.45 else 0) + (if e.eventBuffed then 0.25 else 0)
	if n > 1 and math.random() < extend then
		local j = (i % n) + 1
		for _, nm in ipairs(combos[j]) do
			if #c >= 6 then
				break
			end
			if nm ~= "Feint" then
				table.insert(c, nm)
			end
		end
	end
	if c[1] ~= "Feint" and math.random() < (e.style.ai.feint or 0) * 0.5 then
		table.insert(c, 1, "Feint")
	end
	return c
end

-- leitura do jogador: quantos ataques/dashes nos ultimos segundos
local function playerRhythm(pc, now)
	local a, d = 0, 0
	for _, t in ipairs(pc.atkLog or {}) do
		if now - t < 4 then
			a += 1
		end
	end
	for _, t in ipairs(pc.dashLog or {}) do
		if now - t < 4 then
			d += 1
		end
	end
	return a, d
end

-- =====================================================================================
-- CHOQUE DE ARMAS: so quando os dois golpes estao ativos ao mesmo tempo e os dois se encaram dentro do alcance.
-- Sem choque falso: exige janela de acerto do inimigo ativa, golpe do jogador recem-disparado e frente-a-frente.
-- =====================================================================================
local CLASH_CD = 0.8
local function clashPossible(e, proot)
	local sk = e.sk
	local mv = sk.move
	local now = os.clock()
	if not mv or not mv.hits or now < (sk.clashReadyAt or 0) then
		return false
	end
	local active = false
	for _, h in ipairs(mv.hits) do
		if sk.t >= h[1] - 0.06 and sk.t <= h[2] + 0.04 then
			active = true
			break
		end
	end
	if not active then
		return false
	end
	local to = flat(proot.Position - e.root.Position)
	local d = to.Magnitude
	if d < 0.1 or d > e.style.ai.reach * (mv.reach or 1) * 1.15 + 2 then
		return false
	end
	if math.abs(proot.Position.Y - e.root.Position.Y) > e.H * 0.8 + 4 then
		return false
	end
	local look = flat(e.root.CFrame.LookVector)
	local plook = flat(proot.CFrame.LookVector)
	if look.Magnitude < 1e-3 or plook.Magnitude < 1e-3 then
		return false
	end
	return look.Unit:Dot(to.Unit) > 0.5 and plook.Unit:Dot(-to.Unit) > 0.45
end

local function doClash(e, player, proot)
	local sk = e.sk
	local now = os.clock()
	sk.clashReadyAt = now + CLASH_CD
	sk.clashAt = now
	local to = flat(proot.Position - e.root.Position)
	to = if to.Magnitude > 0.05 then to.Unit else flat(e.root.CFrame.LookVector).Unit
	sk.move = nil
	table.clear(sk.chain)
	sk.attackReadyAt = now + 0.65
	play(e, "Stagger", 1.3)
	slide(e, -to, math.min(5, 1.5 + e.H * 0.18))
	local mid = (e.root.Position + proot.Position) * 0.5 + Vector3.new(0, 1.2, 0)
	api.vfx("WeaponClash", mid, e.style.fx.a, 1, to)
	if api.clashPlayer then
		api.clashPlayer(player, to)
	end
end

-- chamado quando o golpe do JOGADOR chega ao quadro de impacto num inimigo rigado
function AI.tryClash(e, player, proot)
	if not e.sk or not proot then
		return false
	end
	if e.sk.clashAt and os.clock() - e.sk.clashAt < 0.35 then
		return true -- o mesmo choque anula tambem o golpe do jogador
	end
	if clashPossible(e, proot) then
		doClash(e, player, proot)
		return true
	end
	return false
end

local function strikeCheck(e, mv, t0, t1)
	if not mv.hits or e.sk.noHit then
		return
	end
	local ai = e.style.ai
	local range = ai.reach * (mv.reach or 1) + 1.5
	local half = math.rad((mv.arc or 90) * 0.5)
	local look = flat(e.root.CFrame.LookVector).Unit
	for i, h in ipairs(mv.hits) do
		if t1 >= h[1] and t0 <= h[2] then
			-- altura real do corpo (no voo o golpe acontece la em cima; antes o alado alto acertava quem estava no chao)
			local center = e.pos + Vector3.new(0, e.airHeight + e.H * 0.45, 0)
			for _, pr in ipairs(api.playersNear(center, range + 3, e.H * 0.75 + 4)) do
				local key = i .. ":" .. pr.player.UserId
				if not e.sk.hitDone[key] then
					local to = flat(pr.root.Position - e.pos)
					local ok = to.Magnitude < 2.5
					if not ok and to.Magnitude <= range then
						local ang = math.acos(math.clamp(to.Unit:Dot(look), -1, 1))
						ok = ang <= half
					end
					-- golpe do jogador disparado agora e frente-a-frente: as laminas se chocam (ninguem leva dano)
					local pcc = ok and api.getPlayerCombat(pr.player)
					if pcc and os.clock() - (pcc.lastAttackAt or 0) < 0.28 and clashPossible(e, pr.root) then
						e.sk.hitDone[key] = true
						doClash(e, pr.player, pr.root)
						return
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
							if api.onEnemyHit then
								api.onEnemyHit(e, pr.player)
							end
						end
					end
				end
			end
		end
	end
end

local function dashDistance(e)
	return math.min(24, 7 + e.H * 0.55)
end

-- fim da ultima janela de acerto do golpe (ponto em que a corrente pode cancelar para o proximo)
local function lastHitEnd(mv)
	local h = mv.hits
	return h and h[#h][2] or mv.dur
end

local function runMove(e, dt, targetRoot)
	local sk = e.sk
	local mv = sk.move
	if not mv then
		return false
	end
	local t0 = sk.t
	sk.t += dt * sk.ts
	local t1 = sk.t
	local name = sk.moveName
	local firstHit = mv.hits and mv.hits[1][1] or mv.dur
	local hitEnd = mv.hits and mv.hits[#mv.hits][2] or mv.dur
	if targetRoot and t1 < firstHit - 0.05 then
		faceTo(e, targetRoot.Position, dt * (if e.style.ai.armor >= 2 then 3.4 else 6))
		sk.lungeDir = flat(targetRoot.Position - e.pos)
		if sk.lungeDir.Magnitude < 0.05 then
			sk.lungeDir = flat(e.root.CFrame.LookVector)
		end
		sk.lungeDir = sk.lungeDir.Unit
	elseif targetRoot and mv.hits and t1 <= hitEnd then
		-- 14/12: durante os quadros ativos o golpe continua acompanhando o alvo, mas com curva limitada (da para
		-- esquivar por fora; nao e rastreio perfeito). Antes a direcao travava no primeiro acerto.
		local track = if e.style.ai.armor >= 2 then 1.6 else 2.4
		faceTo(e, targetRoot.Position, dt * track)
		local want = flat(targetRoot.Position - e.pos)
		if want.Magnitude > 0.05 then
			local cur = sk.lungeDir
			local ang = math.atan2(cur:Cross(want.Unit).Y, cur:Dot(want.Unit))
			local step = math.clamp(ang, -dt * track, dt * track)
			sk.lungeDir = (CFrame.Angles(0, step, 0) * CFrame.new(cur)).Position.Unit
		end
	end
	-- 14/12: no ar o golpe nao fica parado: o alado segue o alvo enquanto golpeia (golpes aereos e investidas)
	if sk.flying and targetRoot and (mv.hits or name:sub(1, 4) == "Dash") then
		local to = flat(targetRoot.Position - e.pos)
		local d = to.Magnitude
		local reach = e.style.ai.reach
		if d > reach * 0.75 then
			local spd = e.spec.chaseSpeed * api.enemySpeedMult(e) * (if d > reach * 1.6 then 0.95 else 0.6)
			slide(e, to.Unit, math.min(d - reach * 0.6, spd * dt))
		end
	end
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
	if name:sub(1, 4) == "Dash" and name ~= "DashStrike" then
		local dir = sk.dashDir or sk.lungeDir
		local seg = math.max(0, math.min(t1, mv.dur * 0.75) - t0)
		slide(e, dir, dashDistance(e) * seg / (mv.dur * 0.75))
	end
	if mv.jump then
		local a, b, h = mv.jump[1], mv.jump[2], mv.jump[3]
		if t1 > a and t1 < b then
			local f = (t1 - a) / (b - a)
			sk.jumpH = 4 * h * e.H * f * (1 - f)
		else
			sk.jumpH = nil
		end
	end
	-- mergulho: desce do voo ate o chao no quadro do golpe
	if name == "DiveStrike" then
		sk.flyTarget = 0
		if targetRoot and t1 < 0.6 then
			local to = flat(targetRoot.Position - e.pos)
			if to.Magnitude > e.style.ai.reach * 0.5 then
				slide(e, to.Unit, math.min(to.Magnitude - e.style.ai.reach * 0.45, e.spec.chaseSpeed * 1.4 * dt))
			end
		end
		if t1 >= 0.45 then
			sk.flyH = math.max(0, sk.flyH - dt * e.H * 4)
		end
	end
	strikeCheck(e, mv, t0, t1)
	if sk.move ~= mv then
		return true -- choque de armas trocou o golpe por recuo
	end
	-- cancelamento fluido: com corrente pendente, o proximo golpe entra logo apos o impacto deste
	if mv.hits and #sk.chain > 0 and t1 >= lastHitEnd(mv) + (e.style.ai.cancel or 0.1) then
		stopMove(e)
		sk.nextThink = 0
		return false
	end
	if t1 >= mv.dur then
		stopMove(e)
		if name == "DiveStrike" then
			sk.flying = false
			sk.flyH = 0
			e.model:SetAttribute("Flying", false)
		end
		return false
	end
	return true
end

-- 15/12: escolhe um poder pronto (recarga propria de cada um, intervalo minimo entre poderes, nunca repete
-- o ultimo se houver outro pronto). Studio: Workspace.DebugForceAbility forca pelo id.
function AI.tryPower(e, sk, style, now, dist, r, target, targetRoot)
	sk.powerCd = sk.powerCd or {}
	local forced = game:GetService("RunService"):IsStudio() and Workspace:GetAttribute("DebugForceAbility") or nil
	if not forced and now < (sk.powerReadyAt or 0) then
		return false
	end
	local list = {}
	for _, pw in ipairs(style.powers) do
		local ok = if forced then pw.id == forced else (now >= (sk.powerCd[pw.id] or 0) and r < (pw.chance or 0.5))
		if ok and dist >= (pw.minD or 0) and dist <= (pw.maxD or 30) then
			table.insert(list, pw)
		end
	end
	if #list > 1 then
		for i = #list, 1, -1 do
			if list[i].id == sk.lastPower then
				table.remove(list, i)
			end
		end
	end
	local pw = list[math.random(1, math.max(1, #list))]
	if not pw or not api.startPower(e, pw.id, target, targetRoot, dist) then
		return false
	end
	local m = api.enemyCooldownMult(e)
	-- controle de arena: alvo fugindo pelo ar e longe -> poderes aereos voltam bem mais rapido (perseguicao a distancia,
	-- sem teleporte nem parede invisivel)
	if style.airChase and targetRoot and targetRoot.Position.Y - api.groundYAt(targetRoot.Position.X, targetRoot.Position.Z) > 8
		and dist > (style.ai.reach or 10) * 2 then
		m *= 0.45
	end
	sk.powerCd[pw.id] = now + (pw.cd or 10) * m
	sk.powerReadyAt = now + 3.5 * m
	sk.lastPower = pw.id
	return true
end

-- 15/12: poderes (EnemyAbilities) tocam golpes do proprio repertorio como animacao; noHit = sem dano do golpe
function AI.playExternal(e, name, ts, noHit)
	local ok = play(e, name, ts or 1)
	e.sk.noHit = noHit == true
	return ok
end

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
	if sk.flying and interrupt then
		-- derrubado do ar
		sk.flying = false
		sk.flyTarget = 0
		e.model:SetAttribute("Flying", false)
	end
	if interrupt and sk.moveName ~= "Stagger" and sk.moveName ~= "Death" then
		sk.poise = 0
		table.clear(sk.chain)
		play(e, "Stagger", 1)
		sk.attackReadyAt = os.clock() + 0.6
	end
end

function AI.enterFury(e)
	local sk = e.sk
	if not sk then
		return
	end
	sk.fury = true
	if api.onFury then
		pcall(api.onFury, e)
	end
	table.clear(sk.chain)
	sk.flying = false
	sk.flyTarget = 0
	e.iframeUntil = os.clock() + 1.3
	play(e, "Roar", 1)
	sk.attackReadyAt = os.clock() + 1.3
end

-- decide o voo dos alados (decolar para perseguir/recuar, mergulhar quando perto)
local function flightThink(e, now, dist, dir, reach, targetAir)
	local sk = e.sk
	if not canFly(e) then
		return false
	end
	-- combo aereo em andamento: a corrente continua no ramo normal (nao mergulha no meio dele)
	if sk.flying and #sk.chain > 0 then
		return false
	end
	if not sk.flying then
		-- jogador no ar: decola sempre para persegui-lo (sem esperar); no chao decola para encurtar distancia
		if (targetAir and now >= sk.flyReadyAt - 3.5) or (now >= sk.flyReadyAt and dist > reach * 1.9 and math.random() < 0.8) then
			sk.flying = true
			sk.flyTarget = e.H * (if targetAir then 0.55 else 0.85)
			sk.flyUntil = math.huge -- sem limite de tempo de voo
			sk.flyRetreatUntil = 0
			sk.flyReadyAt = now + 2.5 + math.random() * 2
			e.model:SetAttribute("Flying", true)
			play(e, "TakeOff", 1)
			return true
		end
		return false
	end
	local tAirNow = sk.targetAirAlt or 0
	local vGap = math.abs((tAirNow - e.H * 0.35) - sk.flyH)
	-- esquiva aerea: le o golpe do jogador e da um dash lateral/para tras no ar
	if sk.lastPlayerAtk and now - sk.lastPlayerAtk < 0.25 and dist < reach * 1.3 and now >= (sk.airEvadeAt or 0)
		and math.random() < (e.style.ai.evade or 0.2) + 0.15 then
		sk.airEvadeAt = now + (if tierOf(e) >= 4 then 0.9 else 1.8)
		local side = Vector3.new(-dir.Z, 0, dir.X) * (if math.random() < 0.5 then 1 else -1)
		sk.dashDir = if math.random() < 0.6 then side else -dir
		e.iframeUntil = now + 0.28
		play(e, if sk.dashDir == -dir then "DashB" elseif side:Dot(flat(e.root.CFrame.RightVector)) > 0 then "DashR" else "DashL", 1)
		if math.random() < (e.style.ai.punish or 0.4) then
			sk.attackReadyAt = now -- volta contra-atacando
		end
		return true
	end
	-- dash aereo de aproximacao (zigue-zague) quando o alvo esta a meia distancia
	if dist > reach * 1.5 and dist < reach * 5 and now >= (sk.airDashAt or 0) and math.random() < 0.55 then
		sk.airDashAt = now + (if tierOf(e) >= 4 then 0.8 else 1.5)
		local side = Vector3.new(-dir.Z, 0, dir.X) * (if math.random() < 0.5 then 1 else -1)
		local zig = math.random() < 0.5
		sk.dashDir = if zig then (dir * 0.8 + side * 0.6).Unit else dir
		play(e, if zig then (if side:Dot(flat(e.root.CFrame.RightVector)) > 0 then "DashR" else "DashL") else "DashF", 1)
		if sk.targetAir and dist < reach * 2.4 and vGap < e.H * 0.9 + 4 and now >= sk.attackReadyAt - 0.3 then
			local ac = e.style.airCombos
			if ac and #ac > 0 then
				sk.chain = table.clone(ac[math.random(1, #ac)]) -- chega atacando no ar
			end
		end
		return true
	end
	-- em voo: combo aereo proprio quando perto e na mesma altura; mergulho so se o alvo estiver no chao
	if dist <= reach * 1.7 and now >= (sk.flyRetreatUntil or 0) then
		local ac = e.style.airCombos
		if ac and #ac > 0 and sk.targetAir and dist <= reach * 1.45 and vGap < e.H * 0.9 + 4 and now >= sk.attackReadyAt - 0.2 and math.random() < 0.85 then
			local i = math.random(1, #ac)
			if i == sk.lastAirChain and #ac > 1 then
				i = (i % #ac) + 1
			end
			sk.lastAirChain = i
			sk.chain = table.clone(ac[i])
			faceTo(e, e.pos + dir)
			play(e, table.remove(sk.chain, 1), 1)
			return true
		end
		if not sk.targetAir and now >= sk.attackReadyAt - 0.3 then
			faceTo(e, e.pos + dir)
			play(e, "DiveStrike", 1)
			sk.attackReadyAt = now + 1.2
			return true
		end
		-- alvo no chao, perto e sem golpe pronto: pousa para lutar no chao (nao fica pairando sobre ele)
		if not sk.targetAir and dist <= reach * 1.2 then
			sk.flying = false
			sk.flyTarget = 0
			e.model:SetAttribute("Flying", false)
			play(e, "Land", 1)
			return true
		end
	end
	return false
end

function AI.step(e, dt, now)
	local sk = e.sk
	local spec, style, ai = e.spec, e.style, e.style.ai
	local tier = tierOf(e)
	local spd = api.enemySpeedMult(e) * (ai.speed or 1)
	e.moveSpeedNorm = 0
	local strafe = 0
	-- agressividade efetiva: aurora (+0.15) e furia (+0.25)
	local aggr = math.min(1, ai.aggr + (if e.eventBuffed then 0.15 else 0) + (if sk.fury then 0.25 else 0))

	-- poder em andamento: ele guia posicao e golpes (animacao do repertorio sem dano proprio)
	if e.abil and api.tickAbility then
		api.tickAbility(e, dt)
		if sk.move then
			runMove(e, dt, nil)
		end
		AI.applyTransform(e, dt)
		return
	end
	sk.noHit = false
	local target, targetRoot, dist = api.findNearestPlayer(e.pos, spec.aggroRange * (if e.eventBuffed then 1.15 else 1) * (e.style.ai.sight or 1)) -- sight: conjuradores de longo alcance
	if target and api.getPlayerCombat(target).thrownUntil > now then
		target, targetRoot = nil, nil
	end
	local homeD = flat(e.pos - e.homePos).Magnitude
	local leash = if canFly(e) then flyLeash(e) else spec.leashRange
	if targetRoot and flat(targetRoot.Position - e.homePos).Magnitude > leash + 14 then
		target, targetRoot = nil, nil
	end
	if homeD > leash + 6 then
		sk.returning = true
	end

	local busy = runMove(e, dt, targetRoot)

	if not busy then
		if sk.returning then
			target, targetRoot = nil, nil
			table.clear(sk.chain)
			if sk.flying then
				sk.flying = false
				sk.flyTarget = 0
				e.model:SetAttribute("Flying", false)
			end
			local toH = flat(e.homePos - e.pos)
			if toH.Magnitude < 4 then
				sk.returning = false
			else
				api.moveWithObstacleAvoidance(e, toH.Unit, spec.chaseSpeed * spd, dt)
			end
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
			local tAlt = tpos.Y - api.groundYAt(tpos.X, tpos.Z)
			local targetAir = tAlt > 5.5
			sk.targetAir = targetAir
			sk.targetAirAlt = tAlt -- altura real (acima do teto o alado paira e nao golpeia o vazio)
			sk.lastPlayerAtk = pc.lastAttackAt
			local pAtk, pDash = playerRhythm(pc, now)
			-- estudo do jogador: agressivo demais => esquiva e pune mais; dash demais => espera e finta
			local evadeC = ai.evade + (if pAtk >= 4 then 0.18 else 0) + (if tier >= 4 then 0.1 else 0)
			local punishC = ai.punish + (if pAtk >= 4 then 0.2 else 0)
			local patient = pDash >= 3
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
			-- fim da corrente: pausa (menor na furia/aurora) e recuo estrategico
			if not sk.move and #sk.chain == 0 and sk.wasAttacking then
				sk.wasAttacking = false
				local pause = spec.attackCooldown * api.enemyCooldownMult(e) * (1.25 - aggr * 0.6) * (0.8 + math.random() * 0.4)
				sk.attackReadyAt = now + pause
				if canFly(e) and not sk.flying and now >= sk.flyReadyAt - 2 and math.random() < 0.5 then
					-- alados: decolam no meio da luta para recuar pelo ar e voltar mergulhando
					sk.flying = true
					sk.flyTarget = e.H * 0.75
					sk.flyRetreatUntil = now + 1.1 + math.random() * 0.6
					sk.flyUntil = math.huge
					sk.flyReadyAt = now + 4 + math.random() * 3
					e.model:SetAttribute("Flying", true)
					play(e, "TakeOff", 1)
				elseif math.random() < ai.dashOut + tier * 0.06 and dist < reach * 1.2 then
					sk.dashDir = -dir
					e.iframeUntil = now + 0.2
					if tier >= 4 and math.random() < 0.4 then
						play(e, "DashJumpB", 1)
					else
						play(e, "DashB", 1)
					end
					sk.dashReadyAt = now + 0.5
					sk.dashSeq = if tier >= 4 then math.random(0, 1) else 0
				end
			end
			if not sk.move and now >= sk.nextThink then
				sk.nextThink = now + ai.think * (0.75 + math.random() * 0.5) * (1.1 - aggr * 0.3)
				local sinceAtk = now - pc.lastAttackAt
				local r = math.random()
				local crowd = attackerCount(target, e, now)
				local maxCrowd = if tier >= 4 then 99 else 2
				if flightThink(e, now, dist, dir, reach, targetAir) then
					-- decolou / mergulhou / pousou
				-- 1) continua a corrente de combo
				elseif #sk.chain > 0 then
					-- 09/12: alvo no ar -> o mergulho ao chao (DiveStrike) vira golpe ascendente; e o combo aereo so
					-- continua se o alado ja estiver na altura do alvo (antes golpeava o vazio 50 studs abaixo)
					-- no ar so entram golpes aereos (corrente de chao que sobrou da decolagem e descartada)
					if sk.flying and sk.chain[1] and sk.chain[1]:sub(1, 3) ~= "FA_" and sk.chain[1] ~= "DiveStrike" then
						table.clear(sk.chain)
					end
					if sk.flying and not targetAir and sk.chain[1] and sk.chain[1]:sub(1, 3) == "FA_" then
						sk.chain = { "DiveStrike" }
					end
					if targetAir and sk.flying then
						for ci, mvn in ipairs(sk.chain) do
							if mvn == "DiveStrike" then
								sk.chain[ci] = "FA_Rising"
							end
						end
					end
					local vOk = not sk.flying or not targetAir
						or math.abs((tAlt - e.H * 0.35) - sk.flyH) < e.H * 0.9 + 4
					if #sk.chain == 0 then
						sk.nextThink = 0
					elseif dist <= reach * 1.35 and vOk then
						play(e, table.remove(sk.chain, 1), 1)
						claimAttack(target, e, now, 1.2)
					elseif dist <= reach * 2.6 and not sk.flying and (tier >= 4 or math.random() < ai.dashIn + 0.2) then
						sk.dashDir = dir
						play(e, "DashF", 1)
					else
						table.clear(sk.chain)
						sk.attackReadyAt = now + 0.4
					end
					sk.nextThink = now + (ai.comboGap or 0.1) * (if sk.fury then 0.5 else 1)
				-- 2-) alvo no ar: poderes anti-aereos do proprio inimigo tem prioridade (Meteoro, Execucao do Colosso)
				elseif targetAir and style.powers and api.startPower and (not sk.flying or style.flyPowers) and AI.tryPower(e, sk, style, now, dist, r, target, targetRoot) then
					table.clear(sk.chain)
				-- 2a) anti-voo (Garra do Abismo, Colosso): salto alto que rasga no ar e esmaga o chao ao descer
				elseif targetAir and style.antiAir and not sk.flying and dist < reach * 2.4 and now >= (sk.antiAirAt or 0) and r < 0.7 then
					sk.antiAirAt = now + (if tier >= 4 then 3.2 else 5)
					faceTo(e, tpos)
					play(e, style.antiAir, 1)
					claimAttack(target, e, now, 1.6)
				-- 2) jogador no ar e perto: salta e corta no alto (ele pode contra-atacar ou esquivar com dash)
				elseif targetAir and not sk.flying and dist < reach * 2.2 and now >= sk.airReadyAt and r < (if tier >= 4 then 0.75 else 0.35) then
					sk.airReadyAt = now + (if tier >= 4 then 2.2 else 4)
					faceTo(e, tpos)
					play(e, "JumpSlash", 1)
					claimAttack(target, e, now, 1.2)
				-- 3) esquiva lendo o golpe do jogador (mini boss/boss: varias seguidas, recarga 0.5 s)
				elseif sinceAtk < 0.25 and dist < reach * 1.2 and now >= sk.evadeReadyAt and r < evadeC then
					sk.evadeReadyAt = now + (if tier >= 4 then 0.5 else 3.2 / math.max(0.3, aggr))
					local side = Vector3.new(-dir.Z, 0, dir.X) * (if math.random() < 0.5 then 1 else -1)
					local nm
					local q = math.random()
					if tier >= 4 and q < 0.25 then
						sk.dashDir = -dir
						nm = "DashJumpB"
					elseif q < 0.55 then
						sk.dashDir = -dir
						nm = "DashB"
					else
						sk.dashDir = side
						nm = if side:Dot(flat(e.root.CFrame.RightVector)) > 0 then "DashR" else "DashL"
					end
					e.iframeUntil = now + 0.32
					play(e, nm, 1)
					sk.dashReadyAt = now + 0.5
					if math.random() < punishC then
						sk.chain = pickChain(e)
						if sk.chain[1] == "Feint" then
							table.remove(sk.chain, 1)
						end
						sk.attackReadyAt = now
					end
				-- 4) pune o jogador que acabou de errar/terminar o combo
				elseif not sk.flying and sinceAtk > 0.3 and sinceAtk < 0.9 and dist <= reach * 1.1 and now >= sk.attackReadyAt - 0.4 and r < punishC and crowd < maxCrowd then
					sk.chain = pickChain(e)
					if sk.chain[1] == "Feint" then
						table.remove(sk.chain, 1)
					end
					play(e, table.remove(sk.chain, 1), 1.08)
					claimAttack(target, e, now, 1.5)
				-- 4b) poder proprio do inimigo (Espinhos de Magma, Combustao Azul...): recarga propria, nunca no ar
				elseif style.powers and api.startPower and (not sk.flying or style.flyPowers) and AI.tryPower(e, sk, style, now, dist, r, target, targetRoot) then
					table.clear(sk.chain)
				-- 5) combo normal quando em alcance (respeita a fila de atacantes)
				elseif not sk.flying and dist <= reach * 1.0 and now >= sk.attackReadyAt and crowd < maxCrowd then
					if patient and math.random() < 0.4 then
						play(e, "Feint", 1) -- jogador que so foge no dash: finta para gastar o dash dele
					else
						sk.chain = pickChain(e)
						play(e, table.remove(sk.chain, 1), 1)
						claimAttack(target, e, now, 1.5)
					end
				-- 6) dashes de aproximacao em zigue-zague, chegando atacando (mini boss/boss: recarga 0.5 s;
				--    comuns tambem usam, com recarga e chance que crescem com a hierarquia)
				elseif dist > reach * 1.3 and dist < reach * 4.5 and now >= sk.dashReadyAt
					and r < (if tier >= 4 then 0.55 + aggr * 0.3 else 0.3 + tier * 0.08 + aggr * 0.2) then
					sk.dashReadyAt = now + (if tier >= 4 then 0.5 elseif tier == 3 then 1.1 else 1.7)
					local side = Vector3.new(-dir.Z, 0, dir.X) * (if math.random() < 0.5 then 1 else -1)
					local zig = math.random() < 0.45
					sk.dashDir = if zig then (dir * 0.8 + side * 0.6).Unit else dir
					play(e, if zig then (if side:Dot(flat(e.root.CFrame.RightVector)) > 0 then "DashR" else "DashL") else "DashF", 1)
					sk.nextThink = now + 0.08
					if dist < reach * 2.2 and now >= sk.attackReadyAt then
						sk.chain = pickChain(e) -- chega atacando
					end
				-- 7) ataque em investida / salto para encurtar distancia
				elseif not sk.flying and dist > reach * 1.5 and dist < reach * 3.6 and now >= sk.gapReadyAt and now >= sk.attackReadyAt and r < ai.gap and crowd < maxCrowd then
					sk.gapReadyAt = now + 5.5 - aggr * 2
					faceTo(e, tpos)
					play(e, if tier >= 3 and math.random() < (if tier >= 4 then 0.4 else 0.25) then "JumpSlash" else (ai.gapCloser or "DashStrike"), 1)
					claimAttack(target, e, now, 1.5)
				-- 8) dash para frente quando longe
				elseif dist > reach * 2.2 and now >= sk.dashReadyAt and r < ai.dashIn * 0.6 then
					sk.dashReadyAt = now + (if tier >= 4 then 0.5 elseif tier == 3 then 1.2 else 1.8)
					sk.dashDir = dir
					play(e, "DashF", 1)
				end
			end
			-- 09/12: a altura alvo acompanha o jogador no ar mesmo durante golpes/dashes aereos (antes so mudava
			-- com o alado parado e ele ficava varios segundos lutando no ar abaixo do jogador)
			if sk.flying and targetAir then
				sk.flyTarget = math.clamp(tAlt - e.H * 0.35, e.H * 0.4, AI.MAX_FLY_ALT)
			end
			if not sk.move then
				if sk.flying then
					-- jogador voando: o alado acompanha a altura dele (combate aereo de verdade)
					-- teto de 50 m: acompanha a altura do jogador ate o limite (acima disso fica pairando no teto)
					if targetAir then
						sk.flyTarget = math.clamp(tAlt - e.H * 0.35, e.H * 0.4, AI.MAX_FLY_ALT)
					else
						sk.flyTarget = math.clamp(sk.flyTarget, e.H * 0.5, e.H * 1.2)
					end
					-- voo: persegue ou recua pelo ar mantendo altura, inclinando nas curvas (cliente)
					local want = if now < (sk.flyRetreatUntil or 0) then (-dir + Vector3.new(-dir.Z, 0, dir.X) * e.strafeSign * 0.5).Unit
						elseif dist > reach * 1.4 then dir
						elseif dist < reach * 0.8 then -dir
						else Vector3.zero
					if want.Magnitude > 0 then
						slide(e, want, spec.chaseSpeed * spd * 1.25 * dt)
						e.moveSpeedNorm = 1
					end
					faceTo(e, tpos, dt * 6)
				elseif dist > reach * 1.15 then
					local run = dist > reach * 2 and 1 or 0.65
					local weave = Vector3.new(-dir.Z, 0, dir.X) * math.sin(now * 1.3 + e.seedIdx) * 0.25
					api.moveWithObstacleAvoidance(e, (dir + weave).Unit, spec.chaseSpeed * spd * run, dt)
					faceTo(e, tpos, dt * 9)
				else
					if now >= sk.strafeFlipAt then
						sk.strafeFlipAt = now + 1.6 + math.random() * 2.4
						if math.random() < 0.45 then
							e.strafeSign = -e.strafeSign
						end
					end
					local tang = Vector3.new(-dir.Z, 0, dir.X) * e.strafeSign
					-- espera a vez (outros ja atacando) mantendo uma distancia um pouco maior
					local pref = ai.pref * (if attackerCount(target, e, now) >= 2 and tier < 4 then 1.5 else 1)
					local radial = dir * math.clamp((dist - pref) / math.max(1, pref), -1, 1)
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
			sk.engaged = false
			table.clear(sk.chain)
			if sk.flying then
				sk.flying = false
				sk.flyTarget = 0
				e.model:SetAttribute("Flying", false)
				play(e, "Land", 1)
			end
			if now < sk.pauseUntil then
				-- observa
			else
				if not sk.patrolGoal or flat(sk.patrolGoal - e.pos).Magnitude < 2.5 then
					if sk.patrolGoal then
						sk.patrolGoal = nil
						sk.pauseUntil = now + 1.5 + math.random() * 2.5
					else
						local a = math.random() * math.pi * 2
						local rr = 6 + math.random() * 12
						sk.patrolGoal = e.homePos + Vector3.new(math.cos(a) * rr, 0, math.sin(a) * rr)
					end
				else
					local d = flat(sk.patrolGoal - e.pos)
					api.moveWithObstacleAvoidance(e, d.Unit, spec.walkSpeed * 0.45, dt)
					e.moveSpeedNorm = 0.3
				end
			end
		end
	end

	e.model:SetAttribute("Strafe", strafe)
	AI.applyTransform(e, dt)
end

-- altura de voo/salto e CFrame final (compartilhado pela IA e pelos poderes)
function AI.applyTransform(e, dt)
	local sk = e.sk
	if e.airVelY > 0 and not sk.move and not sk.flying then
		e.airVelY = 0
		play(e, "Jump", 1)
	end
	e.airVelY = 0

	if not e.abil then
		e.state = if sk.engaged then "Chase" else "Patrol"
		e.model:SetAttribute("Engaged", sk.engaged)
		e.model:SetAttribute("ActionState", if sk.engaged then "Chase" else "Patrol")
	end
	if sk.move and sk.moveName:sub(1, 4) == "Dash" then
		e.moveSpeedNorm = 1
	end

	-- altura de voo suave (sobe/desce com inercia)
	local flyGoal = if sk.flying then math.min(sk.flyTarget, AI.MAX_FLY_ALT) else 0
	local dFly = flyGoal - sk.flyH
	local stepFly = math.max(math.abs(dFly) * 2.2, e.H * 1.4) * dt -- sobe/desce com inercia, mas sem demorar em alturas grandes
	sk.flyH += math.clamp(dFly, -stepFly, stepFly)
	if sk.flyH < 0.05 then
		sk.flyH = 0
	end
	local gy = api.groundYAt(e.pos.X, e.pos.Z)
	e.airHeight = (sk.jumpH or 0) + sk.flyH
	e.model:SetAttribute("FlyH", sk.flyH / math.max(1, e.H))
	e.yaw += ((e.targetYaw - e.yaw + math.pi) % (math.pi * 2) - math.pi) * math.clamp(dt * 9, 0, 1)
	e.root.CFrame = CFrame.new(e.pos.X, gy + e.hipOffset + e.airHeight, e.pos.Z) * CFrame.Angles(0, e.yaw, 0)
	e.model:SetAttribute("MoveSpeedNorm", e.moveSpeedNorm)
end

function AI.reset(e)
	e.sk = AI.newState()
	e.iframeUntil = 0
	e.model:SetAttribute("Act", "")
	e.model:SetAttribute("Engaged", false)
	e.model:SetAttribute("Flying", false)
	e.model:SetAttribute("FlyH", 0)
end

return AI
