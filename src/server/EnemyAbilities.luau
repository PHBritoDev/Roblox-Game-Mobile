--!nolint
-- Habilidades especiais dos inimigos (14/12). Arquitetura compartilhada para inimigos classicos e rigados:
--   * cada habilidade e uma linha do tempo no servidor (ctx:at) + um passo por quadro opcional (ctx.onTick)
--   * o servidor decide dano, acerto, estados e posicao; os clientes so recebem eventos "EnemyAb" e desenham
--   * projeteis, zonas de perigo e efeitos de estado (acido, queimadura...) sao simulados aqui, com limpeza garantida
--   * cancelamento por morte, atordoamento, coleira ou ausencia de alvo: nada fica preso ou acumulado
-- Diagnostico: cada habilidade registra uso, acertos, erros, cancelamentos e duracao (Workspace atributo QA opcional).
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local EA = {}
local api
local DEFS = {}
EA.DEFS = DEFS

local active = {} -- [e] = ctx
local projectiles = {}
local hazards = {}
local status = {} -- [player] = { [kind] = { untilT, dps, nextTick, tick, src } }
local tokenN = 0
local stats = {} -- diagnostico por habilidade

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

function EA.init(a)
	api = a
end

local function stat(id, k, n)
	local s = stats[id]
	if not s then
		s = { used = 0, hits = 0, misses = 0, cancelled = 0, worldHits = 0 }
		stats[id] = s
	end
	s[k] = (s[k] or 0) + (n or 1)
end
EA.stats = stats

-- =====================================================================================
-- ESTADOS NO JOGADOR (acido, queimadura, maldicao...). Atributo no personagem = fim em tempo do servidor,
-- para o cliente desenhar o efeito e o HUD sem evento extra.
-- =====================================================================================
local STATUS_TICK = 0.5
function EA.applyStatus(player, kind, dur, dps, color)
	local char = player and player.Character
	if not char then
		return
	end
	local list = status[player] or {}
	status[player] = list
	local now = os.clock()
	local s = list[kind]
	if s and s.untilT > now then
		s.untilT = math.max(s.untilT, now + dur)
		s.dps = math.max(s.dps, dps)
	else
		list[kind] = { untilT = now + dur, dps = dps, nextTick = now + STATUS_TICK }
	end
	if color then
		list[kind].color = color
	end
	char:SetAttribute("St_" .. kind, Workspace:GetServerTimeNow() + (list[kind].untilT - now))
	if color then
		char:SetAttribute("St_" .. kind .. "_C", color)
	end
end

function EA.clearStatus(player)
	local list = status[player]
	status[player] = nil
	local char = player.Character
	if char and list then
		for kind in pairs(list) do
			char:SetAttribute("St_" .. kind, nil)
		end
	end
end

local function stepStatus(now)
	for player, list in pairs(status) do
		local char = player.Parent and player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then
			EA.clearStatus(player)
			continue
		end
		for kind, s in pairs(list) do
			if now >= s.untilT then
				list[kind] = nil
				char:SetAttribute("St_" .. kind, nil)
			elseif now >= s.nextTick then
				s.nextTick += STATUS_TICK
				-- dano continuo: sem empurrao, sem reacao pesada, atravessa i-frames de esquiva (ja esta no corpo)
				local amount = math.max(1, math.floor(s.dps * STATUS_TICK + 0.5))
				if player:GetAttribute("AdminInfiniteRegen") == true then
					amount = math.min(amount, math.max(0, hum.Health - 1))
				end
				hum:TakeDamage(amount)
				local root = char:FindFirstChild("HumanoidRootPart")
				if root then
					api.vfx("DamageNumber", root.Position + Vector3.new(0, 3.2, 0), s.color or Color3.fromRGB(190, 255, 90), amount, false)
				end
			end
		end
	end
end
Players.PlayerRemoving:Connect(function(p)
	status[p] = nil
end)

-- =====================================================================================
-- CONSULTAS DE MUNDO
-- =====================================================================================
local worldParams = RaycastParams.new()
worldParams.FilterType = Enum.RaycastFilterType.Exclude
local function refreshWorldFilter()
	local ex = {}
	local ef = Workspace:FindFirstChild("DreamcoreRPGEnemies")
	if ef then
		table.insert(ex, ef)
	end
	for _, name in ipairs({ "VFXKit_Live", "EnemyAbilityFX", "EvoAbilityFX" }) do
		local f = Workspace:FindFirstChild(name)
		if f then
			table.insert(ex, f)
		end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(ex, p.Character)
		end
	end
	worldParams.FilterDescendantsInstances = ex
end
EA.worldParams = worldParams

-- raio contra o mundo (arvores, rochas, terreno); ignora inimigos, jogadores e efeitos
function EA.raycast(from, delta)
	refreshWorldFilter()
	local hit = Workspace:Raycast(from, delta, worldParams)
	-- partes sem colisao (folhagem, efeitos do mapa) nao param projeteis
	local guard = 0
	while hit and hit.Instance:IsA("BasePart") and not hit.Instance.CanCollide and guard < 4 do
		guard += 1
		local from2 = hit.Position + delta.Unit * 0.05
		local left = delta - (from2 - from)
		if left:Dot(delta) <= 0 then
			return nil
		end
		hit = Workspace:Raycast(from2, left, worldParams)
		from = from2
		delta = left
	end
	return hit
end

-- chao real sob um ponto (terreno OU pisos de pecas: pracas, pontes, altares). groundYAt do combate so ve o
-- terreno e pisos marcados; a flor nascia embaixo do piso de pedra da clareira (visto no teste do Studio 14/12).
function EA.groundAt(pos, fallbackY, noLift)
	local hit = EA.raycast(pos + Vector3.new(0, if noLift then 0 else 10, 0), Vector3.new(0, -80, 0))
	if hit then
		return Vector3.new(pos.X, hit.Position.Y, pos.Z)
	end
	return Vector3.new(pos.X, fallbackY or pos.Y, pos.Z)
end

-- jogadores vivos dentro de uma esfera (com raio extra do corpo)
function EA.playersInSphere(center, r)
	local out = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local c = p.Character
		local root = c and c:FindFirstChild("HumanoidRootPart")
		local hum = c and c:FindFirstChildOfClass("Humanoid")
		if root and hum and hum.Health > 0 then
			-- corpo do jogador ~ capsula vertical de 5 studs: distancia ao segmento
			local p0 = root.Position - Vector3.new(0, 2, 0)
			local p1 = root.Position + Vector3.new(0, 1.5, 0)
			local y = math.clamp(center.Y, p0.Y, p1.Y)
			local d = (Vector3.new(root.Position.X, y, root.Position.Z) - center).Magnitude
			if d <= r + 1.2 then
				table.insert(out, { player = p, root = root, dist = d })
			end
		end
	end
	return out
end

-- =====================================================================================
-- PROJETEIS (servidor): colisao real com o mundo e com jogadores
-- =====================================================================================
-- def: pos, vel, radius, life, gravity?, homing? {target=root, rate}, onPlayer(info, pos), onWorld(hit), onExpire(pos)
function EA.spawnProjectile(def)
	def.t = 0
	table.insert(projectiles, def)
	return def
end

local function stepProjectiles(dt)
	for i = #projectiles, 1, -1 do
		local p = projectiles[i]
		p.t += dt
		local done = false
		if p.homing and p.homing.target and p.homing.target.Parent then
			local want = (p.homing.target.Position - p.pos)
			if want.Magnitude > 0.5 then
				local sp = p.vel.Magnitude
				local nv = p.vel.Unit:Lerp(want.Unit, math.clamp(dt * (p.homing.rate or 2), 0, 1))
				p.vel = nv.Unit * sp
			end
		end
		if p.gravity then
			p.vel += Vector3.new(0, -p.gravity * dt, 0)
		end
		local step = p.vel * dt
		-- jogadores primeiro (a esfera pode passar raspando no corpo)
		local mid = p.pos + step * 0.5
		local near = EA.playersInSphere(mid, p.radius + step.Magnitude * 0.5)
		if #near > 0 then
			table.sort(near, function(a, b)
				return a.dist < b.dist
			end)
			done = true
			if p.onPlayer then
				task.spawn(p.onPlayer, near[1], mid)
			end
		else
			local hit = EA.raycast(p.pos, step + step.Unit * p.radius * 0.6)
			if hit then
				done = true
				if p.onWorld then
					task.spawn(p.onWorld, hit)
				end
			end
		end
		if not done then
			p.pos += step
			if p.t >= p.life then
				done = true
				if p.onExpire then
					task.spawn(p.onExpire, p.pos)
				end
			end
		end
		if done then
			p.dead = true
			table.remove(projectiles, i)
		end
	end
end

-- =====================================================================================
-- ZONAS DE PERIGO (acido fervendo, fogo no chao...): dano por tique + estado opcional
-- =====================================================================================
-- def: pos, r, h (altura), dur, dps, status = {kind, dur, dps, color}
function EA.addHazard(def)
	def.untilT = os.clock() + def.dur
	def.nextTick = os.clock() + 0.15
	table.insert(hazards, def)
	return def
end

local function stepHazards(now)
	for i = #hazards, 1, -1 do
		local z = hazards[i]
		if now >= z.untilT then
			table.remove(hazards, i)
		elseif now >= z.nextTick then
			z.nextTick = now + (z.tick or 0.5)
			for _, p in ipairs(Players:GetPlayers()) do
				local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				if root then
					local d = flat(root.Position - z.pos).Magnitude
					local dy = root.Position.Y - z.pos.Y
					if d <= z.r and dy > -2 and dy < (z.h or 6) then
						if z.dps and z.dps > 0 then
							api.damagePlayer(p, z.dps * (z.tick or 0.5), nil, false)
						end
						if z.status then
							EA.applyStatus(p, z.status.kind, z.status.dur, z.status.dps, z.status.color)
						end
					end
				end
			end
		end
	end
end

-- =====================================================================================
-- CONTEXTO DE UMA HABILIDADE
-- =====================================================================================
local Ctx = {}
Ctx.__index = Ctx

function Ctx:valid()
	local e = self.e
	return not self.done and e.alive and active[e] == self
end

function Ctx:at(t)
	while true do
		if not self:valid() then
			return false
		end
		local left = t - (os.clock() - self.t0)
		if left <= 0 then
			return true
		end
		task.wait(math.min(left, 0.05))
	end
end

function Ctx:elapsed()
	return os.clock() - self.t0
end

-- evento visual para todos: "Id:etapa"
function Ctx:fx(stage, data)
	data = data or {}
	data.token = self.token
	data.enemy = self.e.model
	data.t = Workspace:GetServerTimeNow()
	api.vfx("EnemyAb", self.e.root.Position, self.e.spec.vfxColor, self.def.id .. ":" .. stage, data)
end

-- estado de animacao do rig (classico usa ActionState; rigado usa Act)
function Ctx:pose(state, dur)
	local e = self.e
	e.state = state
	e.stateTimer = dur or 0
	e.model:SetAttribute("ActionState", state)
	if dur then
		e.model:SetAttribute("WindupDur", dur)
	end
end

-- posicao atual do alvo (sempre a real, nunca a do inicio da habilidade)
function Ctx:targetPos()
	local r = self.targetRoot
	if r and r.Parent then
		return r.Position
	end
	return self.lastTargetPos
end

function Ctx:targetAlive()
	local r = self.targetRoot
	local c = r and r.Parent
	local h = c and c:FindFirstChildOfClass("Humanoid")
	return h ~= nil and h.Health > 0
end

-- um acerto por (chave, jogador)
function Ctx:hitPlayer(player, dmgMult, key, knockDir, heavy)
	self.hits[key] = self.hits[key] or {}
	if self.hits[key][player] then
		return false
	end
	self.hits[key][player] = true
	local dmg = self.e.spec.damage * dmgMult * api.enemyDamageMult(self.e)
	local ok = api.damagePlayer(player, dmg, knockDir, heavy)
	stat(self.def.id, if ok then "hits" else "misses")
	return ok
end

function Ctx:hitSphere(center, r, dmgMult, key, opts)
	opts = opts or {}
	local n = 0
	for _, info in ipairs(EA.playersInSphere(center, r)) do
		local kd = flat(info.root.Position - center)
		kd = if kd.Magnitude > 0.1 then kd.Unit else nil
		if self:hitPlayer(info.player, dmgMult, key, if opts.push then kd else nil, opts.heavy) then
			n += 1
			if opts.status then
				EA.applyStatus(info.player, opts.status.kind, opts.status.dur, opts.status.dps, opts.status.color)
			end
		end
	end
	return n
end

function Ctx:finish(reason)
	if self.done then
		return
	end
	self.done = true
	local e = self.e
	if active[e] == self then
		active[e] = nil
	end
	e.abil = nil
	if reason ~= "ok" then
		stat(self.def.id, "cancelled")
	end
	if self.onEnd then
		pcall(self.onEnd, reason)
	end
	api.vfx("EnemyAb", e.root.Position, e.spec.vfxColor, self.def.id .. ":end", { token = self.token, enemy = e.model, reason = reason or "ok" })
	if e.alive and e.state ~= "Stunned" then
		e.state = "Recover"
		e.stateTimer = self.recover or 0.3
		e.model:SetAttribute("ActionState", "Recover")
	end
	stat(self.def.id, "time", os.clock() - self.t0)
end

-- =====================================================================================
-- API PUBLICA
-- =====================================================================================
function EA.register(def)
	assert(def.id and def.run, "habilidade sem id/run")
	DEFS[def.id] = def
end

function EA.isBusy(e)
	return active[e] ~= nil
end

function EA.cancel(e, reason)
	local ctx = active[e]
	if ctx then
		ctx:finish(reason or "cancel")
	end
end

-- chamado pela IA: tenta iniciar uma habilidade do inimigo. info = {player, root, dist, now, targetAir}
function EA.start(e, id, info)
	local def = DEFS[id]
	if not def or active[e] then
		return false
	end
	tokenN += 1
	local ctx = setmetatable({
		e = e, def = def, token = "EA" .. tokenN, t0 = os.clock(), hits = {}, data = {},
		player = info.player, targetRoot = info.root, lastTargetPos = info.root and info.root.Position or e.pos,
	}, Ctx)
	active[e] = ctx
	e.abil = ctx
	e.abilReady = e.abilReady or {}
	e.abilReady[id] = os.clock() + (def.cooldown or 8) * (api.enemyCooldownMult(e))
	e.lastAbility = id
	stat(id, "used")
	task.spawn(function()
		local ok, err = pcall(def.run, ctx)
		if not ok then
			warn("[EnemyAbilities]", id, err)
			ctx:finish("error")
		elseif not ctx.done then
			ctx:finish("ok")
		end
	end)
	return true
end

function EA.ready(e, id)
	return (e.abilReady and e.abilReady[id] or 0) <= os.clock()
end

-- passo por quadro do inimigo ocupado (movimento guiado pela habilidade)
function EA.tickEnemy(e, dt)
	local ctx = active[e]
	if not ctx then
		return false
	end
	if not e.alive then
		ctx:finish("dead")
		return false
	end
	if ctx.targetRoot and ctx.targetRoot.Parent then
		ctx.lastTargetPos = ctx.targetRoot.Position
	end
	if ctx.onTick then
		local ok, err = pcall(ctx.onTick, dt, os.clock() - ctx.t0)
		if not ok then
			warn("[EnemyAbilities] tick", ctx.def.id, err)
			ctx:finish("error")
		end
	end
	return true
end

local pubAt = 0
local HttpService = game:GetService("HttpService")
function EA.step(dt)
	local now = os.clock()
	-- diagnostico legivel pelo QA (Studio/console): usos, acertos, erros, cancelamentos por habilidade
	if now >= pubAt then
		pubAt = now + 2
		local ok, js = pcall(HttpService.JSONEncode, HttpService, { stats = stats, projectiles = #projectiles, hazards = #hazards })
		if ok then
			Workspace:SetAttribute("EnemyAbilityDiag", js)
		end
	end
	stepProjectiles(dt)
	stepHazards(now)
	stepStatus(now)
end

-- diagnostico: habilidades presas (sem progresso por muito tempo)
function EA.audit()
	local now = os.clock()
	for e, ctx in pairs(active) do
		if now - ctx.t0 > (ctx.def.maxTime or 20) then
			warn("[EnemyAbilities] presa:", ctx.def.id, e.model and e.model.Name)
			ctx:finish("timeout")
		end
	end
	return { active = 0, projectiles = #projectiles, hazards = #hazards }
end

-- utilitarios de movimento/orientacao para as habilidades
function EA.faceTo(e, pos, maxStep)
	local d = flat(pos - e.pos)
	if d.Magnitude < 0.05 then
		return
	end
	local want = math.atan2(-d.X, -d.Z)
	if maxStep then
		local diff = (want - e.targetYaw + math.pi) % (math.pi * 2) - math.pi
		e.targetYaw += math.clamp(diff, -maxStep, maxStep)
	else
		e.targetYaw = want
	end
end

EA.flat = flat
return EA
