-- Habilidades das evolucoes (09/12) — AUTORIDADE DO SERVIDOR.
-- O servidor decide ativacao, recarga, energia, alvo, distancia, dano, estado do conjurador e controle do inimigo.
-- O cliente so desenha (EvoAbilitiesFX) e executa o deslocamento planejado do proprio personagem (EvoAbMove),
-- que o servidor ja conhece; o dano usa sempre as posicoes planejadas aqui, nunca o que o cliente relata.
-- Cada habilidade roda numa linha do tempo com etapas (preparo, ativacao, formacao, execucao, impacto,
-- secundarios, recuperacao, fim) e e cancelada com seguranca em morte, saida, troca de personagem ou alvo perdido.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local EvoAbilities = require(ReplicatedStorage:WaitForChild("EvoAbilities"))
local AdminAllowlist = require(script.Parent:WaitForChild("AdminAllowlist"))

local S = {}
local api = nil
local busy = {} -- [player] = ctx
local cds = {} -- [player] = { [abilityId] = os.clock pronto }
local controlled = {} -- [enemy] = { fn = function(t) -> CFrame, hidden, t0, ctx }
local tokenSeq = 0

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end
local function unitFlat(v: Vector3, fallback: Vector3): Vector3
	local f = flat(v)
	return if f.Magnitude > 0.05 then f.Unit else fallback
end

---------------------------------------------------------------------------
-- controle de inimigos (posicao guiada pelo servidor, sem fisica)
---------------------------------------------------------------------------
local function setHidden(e, hidden)
	if e.ctrlHidden == hidden then
		return
	end
	e.ctrlHidden = hidden
	e.model:SetAttribute("ActionState", if hidden then "Hidden" else "Idle")
	e.model:SetAttribute("AbilityHeld", hidden or nil)
end

local function release(e, groundPos: Vector3?)
	local c = controlled[e]
	if not c then
		return
	end
	controlled[e] = nil
	e.ctrl = nil
	if e.alive and e.root and e.root.Parent then
		local p = groundPos or e.root.Position
		local gy = api.groundYAt(p.X, p.Z)
		e.pos = Vector3.new(p.X, gy, p.Z)
		e.lastPos = e.pos
		e.airHeight = 0
		e.airVelY = 0
		e.root.CFrame = CFrame.new(p.X, gy + (e.hipOffset or 0), p.Z) * CFrame.Angles(0, e.yaw or 0, 0)
		setHidden(e, false)
		e.model:SetAttribute("ActionState", "Idle")
		e.state = "Recover"
		e.stateTimer = 0.4
	end
	e.ctrlHidden = nil
	e.model:SetAttribute("AbilityHeld", nil)
end

local function control(ctx, e, fn, hidden)
	if not e or not e.alive then
		return
	end
	local c = controlled[e]
	if c and c.ctx ~= ctx then
		return -- outro jogador ja controla este inimigo
	end
	controlled[e] = { fn = fn, t0 = os.clock(), ctx = ctx }
	e.ctrl = true
	e.state = "Controlled"
	setHidden(e, hidden == true)
	ctx.controlled[e] = true
end

RunService.Heartbeat:Connect(function()
	for e, c in pairs(controlled) do
		if not e.alive or not e.root or not e.root.Parent then
			controlled[e] = nil
			e.ctrl = nil
			e.ctrlHidden = nil
			continue
		end
		local ok, cf = pcall(c.fn, os.clock() - c.t0)
		if ok and typeof(cf) == "CFrame" then
			e.root.CFrame = cf
			local gy = api.groundYAt(cf.X, cf.Z)
			e.pos = Vector3.new(cf.X, gy, cf.Z)
			e.lastPos = e.pos
		end
	end
end)

---------------------------------------------------------------------------
-- contexto de uma conjuracao
---------------------------------------------------------------------------
local Ctx = {}
Ctx.__index = Ctx

function Ctx:valid()
	if self.done or self.cancelled then
		return false
	end
	local p = self.player
	if not p.Parent or p.Character ~= self.char or not self.root.Parent then
		return false
	end
	if self.hum.Health <= 0 then
		return false
	end
	return busy[p] == self
end

-- espera ate t segundos desde o inicio; false = cancelada
function Ctx:at(t: number): boolean
	while true do
		if not self:valid() then
			return false
		end
		local left = t - (os.clock() - self.t0)
		if left <= 0 then
			return true
		end
		task.wait(math.min(left, 0.1))
	end
end

function Ctx:fx(stage: string, data)
	data = data or {}
	data.caster = self.player
	data.char = self.char
	data.ab = self.ab.id
	data.token = self.token
	data.st0 = self.st0
	data.target = data.target or (self.target and self.target.model) or nil
	api.vfx:FireAllClients("EvoAb", self.root.Position, self.ab.color, self.ab.id .. ":" .. stage, data)
end

function Ctx:act(name: string, speed: number?)
	local t = Workspace:GetServerTimeNow()
	self.char:SetAttribute("Act", name)
	self.char:SetAttribute("ActS", speed or 1)
	self.char:SetAttribute("ActT", t)
	api.vfx:FireClient(self.player, "EvoAbAct", self.root.Position, self.ab.color, name, { speed = speed or 1, t = t })
end

-- deslocamento planejado do proprio personagem (o cliente executa; o servidor usa 'to' como verdade)
function Ctx:move(desc)
	desc.t = Workspace:GetServerTimeNow()
	desc.token = self.token
	self.plannedPos = desc.to
	api.vfx:FireClient(self.player, "EvoAbMove", self.root.Position, self.ab.color, self.ab.id, desc)
end

function Ctx:pos(): Vector3
	return self.plannedPos or self.root.Position
end

-- posicao atual do alvo (ou do ponto mirado)
function Ctx:targetPos(): Vector3
	local e = self.target
	if e and e.alive and e.root.Parent then
		return e.root.Position
	end
	return self.aimPoint
end

function Ctx:targetAlive(): boolean
	local e = self.target
	return e ~= nil and e.alive and e.root.Parent ~= nil
end

function Ctx:dmg(mult: number): number
	return math.max(1, math.floor(self.baseDmg * mult + 0.5))
end

-- um acerto por (chave, inimigo): nunca dano duplicado na mesma instancia
function Ctx:hit(e, mult: number, key: string, heavy: boolean?, push: Vector3?): number
	if not e or not e.alive then
		return 0
	end
	self.hits[key] = self.hits[key] or {}
	if self.hits[key][e] then
		return 0
	end
	self.hits[key][e] = true
	local crit = math.random() < 0.12
	local d = self:dmg(mult * (if crit then 1.5 else 1))
	return api.applyHit(self.player, e, d, crit, heavy == true, push)
end

-- dano em area: limite por inimigo opcional (counterKey + max) para efeitos repetidos (meteoros, espinhos)
function Ctx:hitRadius(pos: Vector3, r: number, mult: number, key: string, opts)
	opts = opts or {}
	local n = 0
	for _, e in ipairs(api.enemies) do
		if e.alive and e ~= opts.exclude and (opts.only == nil or opts.only == e) then
			local d = e.root.Position - pos
			local reach = r + e.root.Size.X * 0.5
			if flat(d).Magnitude <= reach and math.abs(d.Y) <= reach + e.root.Size.Y * 0.5 + 6 then
				local okCap = true
				if opts.counter then
					self.counts[opts.counter] = self.counts[opts.counter] or {}
					local c = self.counts[opts.counter][e] or 0
					okCap = c < (opts.max or 99)
					if okCap then
						self.counts[opts.counter][e] = c + 1
					end
				end
				if okCap and self:hit(e, mult, key, opts.heavy, if opts.push then flat(d) else nil) > 0 then
					n += 1
				end
			end
		end
	end
	return n
end

function Ctx:control(e, fn, hidden)
	control(self, e, fn, hidden)
end
function Ctx:hide(e, hidden)
	if controlled[e] and controlled[e].ctx == self then
		setHidden(e, hidden)
	end
end
function Ctx:release(e, groundPos)
	if controlled[e] and controlled[e].ctx == self then
		release(e, groundPos)
		self.controlled[e] = nil
	end
end

function Ctx:iframes(dur: number)
	api.iframes[self.player] = math.max(api.iframes[self.player] or 0, os.clock() + dur)
end

function Ctx:spawnLinger(fn)
	-- efeitos que continuam depois do lock (poças, meteoros): param se o jogador sair
	task.spawn(function()
		local ok, err = pcall(fn)
		if not ok then
			warn("[EvoAbility] persistente", self.ab.id, err)
		end
	end)
end

function Ctx:finish(reason: string?)
	if self.done then
		return
	end
	self.done = true
	for e in pairs(self.controlled) do
		release(e, self.restore and self.restore[e] or nil)
	end
	table.clear(self.controlled)
	if self.char.Parent then
		self.char:SetAttribute("AbilityLock", nil)
		self.char:SetAttribute("AbilityFlying", nil)
		if self.ab and self.ab.id == "CelestialSpear" then
			self.char:SetAttribute("WeaponScale", nil)
			self.char:SetAttribute("WeaponHidden", nil) -- a lanca sempre volta (morte/cancelamento)
		end
		self.char:SetAttribute("AbHidden", nil)
		if self.char:GetAttribute("Act") and tostring(self.char:GetAttribute("Act")):sub(1, 3) == "AB_" then
			self.char:SetAttribute("Act", "")
		end
	end
	if self.player.Parent then
		api.vfx:FireClient(self.player, "EvoAbMove", self.root.Position, self.ab.color, self.ab.id,
			{ kind = "release", token = self.token, restore = self.restoreCF, t = Workspace:GetServerTimeNow() })
	end
	api.vfx:FireAllClients("EvoAb", self.root.Position, self.ab.color, self.ab.id .. ":end",
		{ caster = self.player, char = self.char, ab = self.ab.id, token = self.token, reason = reason or "ok" })
	if busy[self.player] == self then
		busy[self.player] = nil
	end
end

---------------------------------------------------------------------------
-- selecao de alvo (validada no servidor)
---------------------------------------------------------------------------
local function pickTarget(origin: Vector3, aim: Vector3, range: number, hint)
	if typeof(hint) == "Instance" then
		for _, e in ipairs(api.enemies) do
			if e.alive and e.model == hint and (e.root.Position - origin).Magnitude <= range + 8 then
				return e
			end
		end
	end
	local best, bestS = nil, math.huge
	for _, e in ipairs(api.enemies) do
		if e.alive and not e.dormant then
			local d = e.root.Position - origin
			local dist = d.Magnitude
			if dist <= range then
				local dot = unitFlat(d, aim):Dot(aim)
				if dot > 0.25 or dist < 14 then
					local s = dist * (1.7 - dot)
					if s < bestS then
						best, bestS = e, s
					end
				end
			end
		end
	end
	return best
end

local function isAirborne(e)
	if not e or not e.alive then
		return false
	end
	local gy = api.groundYAt(e.root.Position.X, e.root.Position.Z)
	return e.root.Position.Y - gy - (e.hipOffset or 0) > 6 or e.model:GetAttribute("Flying") == true
end

local function groundAt(p: Vector3): Vector3
	return Vector3.new(p.X, api.groundYAt(p.X, p.Z), p.Z)
end

-- altura do root do jogador sobre o chao (para pousos planejados)
local function rootLift(ctx)
	return ctx.hum.HipHeight + ctx.root.Size.Y * 0.5
end

-- 12/12: combate aereo. Um ponto esta "no alto" quando passa de 8 studs sobre o chao.
local function isHigh(p: Vector3): boolean
	return p.Y - api.groundYAt(p.X, p.Z) > 8
end
-- onde o golpe deve acontecer: no proprio alvo se ele estiver voando; senao no chao sob ele
-- (sem alvo e mirando no ar, fica na altura da mira)
local function strikeAt(ctx): Vector3
	local p = ctx:targetPos()
	local e = ctx.target
	if e and e.alive then
		return if isAirborne(e) then p else groundAt(p)
	end
	return if isHigh(p) then p else groundAt(p)
end
-- onde o personagem termina depois de uma habilidade aerea: se comecou voando, volta para a altura em que estava
local function restAfter(ctx, from: Vector3, top: Vector3): Vector3
	if isHigh(from) then
		return from
	end
	return groundAt(top) + Vector3.new(0, rootLift(ctx), 0)
end
-- posicao de reposicionamento/soltura de um inimigo (voador fica no ar)
local function holdPos(e, p: Vector3): Vector3
	return if e and isAirborne(e) then p else groundAt(p)
end

---------------------------------------------------------------------------
-- HABILIDADES
---------------------------------------------------------------------------
local RUN = {}

-- 1) SAKURA — Energia das Petalas: 3 s de carga com a espada erguida; no golpe descendente a flor de energia e
-- lancada ate o alvo. Voo deterministico (o cliente recebe o mesmo tempo): acerto direto + explosao separados.
RUN.SakuraBladeCharge = function(ctx)
	local ab = ctx.ab
	ctx:act("AB_PetalCharge", 1)
	ctx:fx("charge", { dur = ab.charge })
	if not ctx:at(ab.releaseT) then
		return
	end
	local from = ctx.root.Position
	local goal = ctx:targetPos()
	local dir = unitFlat(goal - from, ctx.aim)
	ctx:move({ kind = "face", dir = dir })
	ctx:act("AB_PetalRelease", 1)
	local orb0 = from + Vector3.new(0, 7.5, 0)
	local flight = math.clamp((goal - orb0).Magnitude / ab.orbSpeed, ab.flightMin, ab.flightMax)
	ctx:fx("release", { from = from, dir = dir, goal = goal, launch = ab.launchT - ab.releaseT, flight = flight })
	if not ctx:at(ab.launchT + flight) then
		return
	end
	local hitPos = if ctx:targetAlive() then ctx:targetPos() else goal
	if ctx:targetAlive() and (ctx:targetPos() - from).Magnitude <= ab.range + 12 then
		ctx:hit(ctx.target, ab.dmgStrike, "strike", true, dir)
	end
	ctx:hitRadius(hitPos, ab.burstR, ab.dmgBurst, "burst", { heavy = true })
	ctx:fx("impact", { pos = hitPos, dir = dir })
	ctx:at(ab.lock)
end

-- 2a) SAKURA (Evo2) — Evolucao da Energia das Petalas: carga longa com orbita de petalas de 5 m e espada colossal;
-- o corte vertical lanca uma onda larga pelo chao (cada inimigo no corredor leva dano quando a frente passa) e,
-- ao chegar no alvo, uma florada explosiva em area. Dois eventos de dano separados, ambos decididos aqui.
RUN.SakuraPetalEvolution = function(ctx)
	local ab = ctx.ab
	ctx:act("AB_PetalGiantRaise", 1)
	ctx:fx("charge", { dur = ab.releaseT, r = ab.orbitR })
	if not ctx:at(ab.bladeT) then
		return
	end
	ctx:fx("blade", { len = ab.bladeLen, formT = 2.0 })
	if not ctx:at(ab.releaseT) then
		return
	end
	local o = ctx.root.Position
	local goal = ctx:targetPos()
	local dir = unitFlat(goal - o, ctx.aim)
	ctx:move({ kind = "face", dir = dir })
	ctx:act("AB_PetalGiantSlash", 1)
	local start = groundAt(o + dir * 5)
	local len = math.clamp(flat(goal - o).Magnitude, ab.waveMin, ab.range) + 4
	local endPos = groundAt(o + dir * len)
	-- 12/12: no ar (personagem voando ou alvo voando) a onda corre em linha reta pelo ar ate o alvo
	local aerial = isHigh(o) or (ctx.target ~= nil and isAirborne(ctx.target))
	local d3 = dir
	if aerial then
		local v = goal - o
		d3 = if v.Magnitude > 1 then v.Unit else dir
		len = math.clamp(v.Magnitude, ab.waveMin, ab.range) + 4
		start = o + d3 * 5
		endPos = o + d3 * len
	end
	local flight = len / ab.waveSpeed
	ctx:fx("release", { dir = dir, start = start, endPos = endPos, slam = ab.slamT - ab.releaseT, flight = flight, len = len, air = aerial })
	if not ctx:at(ab.slamT) then
		return
	end
	-- onda: agenda o acerto de cada inimigo no corredor no instante em que a frente da onda o alcanca
	for _, e in ipairs(api.enemies) do
		if e.alive and e.root then
			local d = e.root.Position - start
			local along = if aerial then d:Dot(d3) else flat(d):Dot(dir)
			local lateral = if aerial then (d - d3 * along).Magnitude else (flat(d) - dir * along).Magnitude
			if along >= -3 and along <= len + 2 and lateral <= ab.laneW + e.root.Size.X * 0.5 and (aerial or math.abs(d.Y) < 24) then
				task.delay(math.max(0, along) / ab.waveSpeed, function()
					if ctx.player.Parent and e.alive then
						ctx:hit(e, ab.dmgWave, "wave", true, dir)
					end
				end)
			end
		end
	end
	if not ctx:at(ab.slamT + flight) then
		return
	end
	local burstPos = if ctx:targetAlive() and flat(ctx:targetPos() - endPos).Magnitude < ab.burstR then strikeAt(ctx) else endPos
	ctx:hitRadius(burstPos, ab.burstR, ab.dmgBurst, "burst", { heavy = true })
	ctx:fx("impact", { pos = burstPos, dir = dir, r = ab.burstR })
	ctx:at(ab.lock)
end

-- 2b) SAKURA (Evo2) — Espadas de Sakura: petalas sobem do chao, se organizam e constroem seis espadas (uma a uma,
-- visivel); as espadas apontam e sao lancadas automaticamente no alvo. Cada espada e um acerto proprio decidido
-- aqui, e onde ela crava nasce uma flor gigante ou uma arvorezinha de sakura (~2 s).
RUN.SakuraSwords = function(ctx)
	local ab = ctx.ab
	ctx:act("AB_SakuraConduct", 1)
	local base = ctx.root.Position
	local look = ctx.aim
	ctx:fx("rise", { base = base, dur = ab.formT + 0.4 })
	if not ctx:at(ab.formT) then
		return
	end
	ctx:fx("form", { count = ab.swords, base = base, look = look, each = ab.formEach, formDur = ab.formDur, aimAt = ab.launchT - ab.formT - 0.35,
		target = if ctx.target then ctx.target.model else nil })
	if not ctx:at(ab.launchT - 0.2) then
		return
	end
	ctx:act("AB_SakuraCommand", 1)
	for i = 1, ab.swords do
		if not ctx:at(ab.launchT + (i - 1) * ab.launchGap) then
			return
		end
		local alive = ctx:targetAlive()
		local center = if alive then ctx:targetPos() else ctx.aimPoint
		local ang = (i / ab.swords) * math.pi * 2 + 0.6
		local spread = if i == 1 then 0 elseif alive then 2.6 else 6
		local goal = center + Vector3.new(math.cos(ang), 0, math.sin(ang)) * spread
		if not alive then
			goal = groundAt(goal) + Vector3.new(0, 0.5, 0)
		end
		local start = base + Vector3.new(0, ab.slotH, 0)
		local travel = math.clamp((goal - start).Magnitude / ab.swordSpeed, 0.2, 0.75)
		ctx:fx("launch", { i = i, goal = goal, travel = travel })
		local myI = i
		task.delay(travel, function()
			if ctx.player.Parent then
				ctx:hitRadius(goal, ab.swordR, ab.dmgSword, "sword" .. myI, {})
				local g = groundAt(goal)
				api.vfx:FireAllClients("EvoAb", g, ab.color, ab.id .. ":bloom",
					{ caster = ctx.player, pos = g, hit = goal, life = ab.bloomLife, tree = (myI == 1 or myI == 4), i = myI, token = ctx.token })
			end
		end)
	end
	ctx:at(ab.lock)
end

-- 3) VULCAO — Salto Vulcanico: salta com carga no ar, rastro de brasas e impacto de magma
RUN.VolcanicLeap = function(ctx)
	local ab = ctx.ab
	ctx:act("AB_Crouch", 1)
	ctx:fx("crouch", {})
	if not ctx:at(ab.crouchT) then
		return
	end
	local from = ctx.root.Position
	local goal = ctx:targetPos()
	local dir = unitFlat(goal - from, ctx.aim)
	local dist = math.clamp(flat(goal - from).Magnitude - 4, 6, ab.range)
	local land = groundAt(from + dir * dist)
	local to = land + Vector3.new(0, rootLift(ctx), 0)
	ctx:move({ kind = "arc", from = from, to = to, dur = ab.airT, apex = ab.apex, face = dir })
	ctx:act("AB_LeapSlam", 1.45 / (ab.airT + 0.6))
	ctx:fx("leap", { from = from, to = to, dur = ab.airT, apex = ab.apex })
	if not ctx:at(ab.crouchT + ab.airT) then
		return
	end
	local n = ctx:hitRadius(land, ab.impactR, ab.dmgImpact, "impact", { heavy = true, push = true })
	ctx:fx("impact", { pos = land, hits = n, r = ab.impactR })
	-- erupcao: os geiseres saem em anel logo depois (dano separado, inclusive para quem estava na borda)
	if not ctx:at(ab.crouchT + ab.airT + ab.eruptT) then
		return
	end
	ctx:hitRadius(land, ab.edgeR, ab.dmgEdge, "erupt", {})
	ctx:at(ab.lock)
end

-- 4) VULCAO — Esfera de Lava: forma girando na palma, arremesso, explosao, fragmentos e pocas com queimadura limitada
RUN.LavaOrb = function(ctx)
	local ab = ctx.ab
	ctx:act("AB_PalmForm", 1)
	ctx:fx("form", { dur = ab.formT })
	if not ctx:at(ab.formT) then
		return
	end
	ctx:act("AB_Throw", 1)
	local from = ctx.root.Position + Vector3.new(0, 1.5, 0)
	local goal = strikeAt(ctx)
	local travel = math.clamp((goal - from).Magnitude / ab.speed, 0.15, 0.9)
	ctx:fx("throw", { from = from, goal = goal, travel = travel })
	local player = ctx.player
	local burnCount = {}
	ctx:spawnLinger(function()
		task.wait(travel)
		if not player.Parent then
			return
		end
		ctx:hitRadius(goal, ab.blastR, ab.dmgBlast, "blast", { heavy = true, push = true })
		local puddles = {}
		for i = 1, ab.puddles do
			local a = i / ab.puddles * math.pi * 2 + math.random() * 0.6
			table.insert(puddles, groundAt(goal + Vector3.new(math.cos(a), 0, math.sin(a)) * (4 + math.random() * 4)))
		end
		api.vfx:FireAllClients("EvoAb", goal, ab.color, ab.id .. ":blast",
			{ caster = player, pos = goal, puddles = puddles, life = ab.puddleLife, r = ab.puddleR, token = ctx.token })
		-- queimadura: quem pisa na lava fica em chamas por burnDur (renova enquanto estiver dentro); dano por tique com teto
		local burnUntil = {}
		local t = 0
		while t < ab.puddleLife + ab.burnDur and player.Parent do
			task.wait(ab.burnTick)
			t += ab.burnTick
			local now = os.clock()
			for _, e in ipairs(api.enemies) do
				if e.alive then
					if t <= ab.puddleLife then
						for _, p in ipairs(puddles) do
							local d = e.root.Position - p
							if flat(d).Magnitude <= ab.puddleR + e.root.Size.X * 0.4 and d.Y < e.root.Size.Y + 6 then
								if (burnUntil[e] or 0) < now then
									api.vfx:FireAllClients("EvoAb", e.root.Position, ab.color, ab.id .. ":burn",
										{ caster = player, target = e.model, dur = ab.burnDur, token = ctx.token })
								end
								burnUntil[e] = now + ab.burnDur
								break
							end
						end
					end
					if (burnUntil[e] or 0) > now and (burnCount[e] or 0) < ab.burnMaxTicks then
						burnCount[e] = (burnCount[e] or 0) + 1
						api.applyHit(player, e, ctx:dmg(ab.dmgBurn), false, false, nil)
					end
				end
			end
		end
	end)
	ctx:at(ab.lock)
end

-- 5) VULCAO — Chuva de Meteoros: esfera entre as garras, lancada ao ceu, fragmenta em pedacos de magma
RUN.MeteorShower = function(ctx)
	local ab = ctx.ab
	ctx:act("AB_ClawOrbFeed", 1)
	ctx:fx("form1", { feedT = ab.feedT, throwT = ab.throwT })
	if not ctx:at(ab.throwT) then
		return
	end
	ctx:act("AB_ThrowUp", 1)
	local center = strikeAt(ctx)
	local aerial = isHigh(center)
	local apex = center + Vector3.new(0, ab.burstH, 0)
	ctx:fx("throw", { apex = apex, dur = ab.burstT - ab.throwT })
	local player = ctx.player
	-- coreografia: o primeiro cai no alvo; os demais em espiral para fora, com intervalos levemente irregulares
	local spots, gaps = {}, {}
	for i = 1, ab.chunks do
		local a = i * 2.39996 + math.random() * 0.5
		local r = if i == 1 then 0 else ab.spread * math.sqrt((i - 1) / (ab.chunks - 1)) * (0.8 + math.random() * 0.3)
		local sp = center + Vector3.new(math.cos(a), 0, math.sin(a)) * r
		table.insert(spots, if aerial then sp else groundAt(sp))
		gaps[i] = ab.fallGap * (0.7 + math.random() * 0.6)
	end
	ctx:spawnLinger(function()
		task.wait(ab.burstT - ab.throwT)
		if not player.Parent then
			return
		end
		api.vfx:FireAllClients("EvoAb", apex, ab.color, ab.id .. ":burst", { caster = player, pos = apex, spots = spots, gap = ab.fallGap, r = ab.chunkR, token = ctx.token })
		task.wait(ab.fallStart - ab.burstT)
		for i, p in ipairs(spots) do
			if not player.Parent then
				return
			end
			api.vfx:FireAllClients("EvoAb", p, ab.color, ab.id .. ":chunk", { caster = player, from = apex, pos = p, dur = ab.fallDur, i = i, r = ab.chunkR, token = ctx.token })
			task.delay(ab.fallDur, function()
				if player.Parent then
					ctx:hitRadius(p, ab.chunkR, ab.dmgChunk, "chunk" .. i, { counter = "meteor", max = ab.maxChunkHits })
				end
			end)
			task.wait(gaps[i])
		end
	end)
	ctx:at(ab.lock)
end

-- 6) VULCAO — Espada Colossal de Magma: voa 20 m com as asas, invoca a espada e a lanca (carrega alvo aereo ao chao)
RUN.MagmaColossalSword = function(ctx)
	local ab = ctx.ab
	local from = ctx.root.Position
	local top = from + Vector3.new(0, ab.height, 0)
	ctx.restoreCF = nil
	ctx:iframes(ab.lock)
	ctx.char:SetAttribute("AbilityFlying", true) -- as asas batem (pose de voo) enquanto estiver no ar
	ctx:act("AB_FlyRise", 1)
	ctx:move({ kind = "path", from = from, to = top, dur = ab.riseDur, ease = "out", face = ctx.aim, hold = true })
	ctx:fx("rise", { from = from, to = top, dur = ab.riseDur })
	if not ctx:at(ab.summonT) then
		return
	end
	ctx:act("AB_SummonPoint", 1)
	local tp0 = ctx:targetPos()
	local hover = Vector3.new(tp0.X, math.max(groundAt(tp0).Y + ab.swordH, top.Y + 10), tp0.Z)
	local sources = {}
	for i = 1, ab.sources do
		local a = (i / ab.sources) * math.pi * 2 + math.random() * 0.5
		table.insert(sources, groundAt(tp0 + Vector3.new(math.cos(a), 0, math.sin(a)) * (16 + math.random() * 12)))
	end
	ctx:fx("summon", { pos = hover, goal = tp0, target = if ctx.target then ctx.target.model else nil, formDur = ab.formDur, sources = sources })
	if not ctx:at(ab.launchT) then
		return
	end
	local tgt = ctx.target
	local airborne = isAirborne(tgt)
	local goal = ctx:targetPos()
	ctx:fx("launch", { goal = goal, travel = ab.travel, airborne = airborne })
	if not ctx:at(ab.launchT + ab.travel) then
		return
	end
	local ground = groundAt(goal)
	local blastR = ab.blastR
	if airborne and ctx:targetAlive() then
		-- o alvo aereo e cravado pela espada e levado ao chao; no solo, explosao de ~20 m
		local start = tgt.root.Position
		local endCF = ground + Vector3.new(0, tgt.hipOffset or 3, 0)
		ctx:hit(tgt, ab.dmgDirect, "direct", true, nil)
		ctx:control(tgt, function(t)
			local a = math.clamp(t / ab.carryDur, 0, 1)
			a = a * a
			return CFrame.new(start:Lerp(endCF, a)) * CFrame.Angles(0, tgt.yaw or 0, 0)
		end, false)
		ctx:fx("carry", { from = start, to = ground, dur = ab.carryDur })
		if not ctx:at(ab.launchT + ab.travel + ab.carryDur) then
			return
		end
		ctx:release(tgt, ground)
		blastR = ab.blastRAir
	elseif ctx:targetAlive() and (ctx:targetPos() - goal).Magnitude < 14 then
		ctx:hit(tgt, ab.dmgDirect, "direct", true, nil)
	end
	-- explosao (uma vez por inimigo, chave separada do acerto direto)
	ctx:hitRadius(ground, blastR, ab.dmgBlast, "blast", { heavy = true, push = true })
	ctx:fx("impact", { pos = ground, r = blastR })
	if not ctx:at(ab.descendT) then
		return
	end
	local down = restAfter(ctx, from, top)
	ctx:act("AB_Land", 0.8)
	ctx:move({ kind = "path", from = top, to = down, dur = 0.75, ease = "in", face = ctx.aim })
	if not ctx:at(ab.descendT + 0.75) then
		return
	end
	ctx.char:SetAttribute("AbilityFlying", nil)
	ctx:at(ab.lock)
end

-- 7) INFERNO — Espinhos Sombrios da Cauda: a cauda chicoteia e dispara 4-6 espinhos negros a partir da propria cauda
RUN.ShadowTailSpikes = function(ctx)
	local ab = ctx.ab
	ctx:act("AB_TailSpikes", 1)
	ctx:fx("whip", { n = ab.spikes, coil = ab.whipT })
	if not ctx:at(ab.whipT) then
		return
	end
	local o = ctx.root.Position
	local look = ctx.root.CFrame.LookVector
	local tail = o - flat(look).Unit * 3 + Vector3.new(0, 1.5, 0) -- referencia do servidor; o cliente usa o osso da cauda
	local tp = ctx:targetPos()
	local right = unitFlat(tp - o, ctx.aim):Cross(Vector3.yAxis)
	local goals = {}
	for i = 1, ab.spikes do
		local off = (i - (ab.spikes + 1) / 2) * 2.6
		table.insert(goals, tp + right * off + Vector3.new(0, (i % 2) * 1.2, 0))
	end
	local travel = math.clamp((tp - tail).Magnitude / ab.speed, 0.12, 0.7)
	ctx:fx("spikes", { goals = goals, travel = travel })
	local player = ctx.player
	ctx:spawnLinger(function()
		for i, g in ipairs(goals) do
			task.delay(travel + i * 0.03, function()
				if player.Parent then
					ctx:hitRadius(g, ab.spikeR, ab.dmgSpike, "spike" .. i, { counter = "spikes", max = ab.maxSpikeHits })
				end
			end)
		end
	end)
	ctx:at(ab.lock)
end

-- 8) INFERNO — Fortalecimento Demoniaco: o MACHADO cresce 3x e ataca 30% mais rapido (velocidade de movimento intacta)
RUN.DemonWeaponEmpower = function(ctx)
	local ab = ctx.ab
	ctx:act("AB_Empower", 1)
	local untilT = Workspace:GetServerTimeNow() + ab.infuseT + ab.duration
	ctx:fx("empower", { dur = ab.infuseT + ab.duration, untilT = untilT, infuse = ab.infuseT })
	-- o machado suga a fumaca negra e so entao cresce 3x (o bonus de ataque vale a partir da infusao)
	if not ctx:at(ab.infuseT) then
		return
	end
	ctx.player:SetAttribute("AxeEmpowerUntil", untilT)
	ctx.char:SetAttribute("WeaponScale", ab.weaponScale)
	local char, player = ctx.char, ctx.player
	task.delay(ab.duration, function()
		if player.Parent and (tonumber(player:GetAttribute("AxeEmpowerUntil")) or 0) <= Workspace:GetServerTimeNow() + 0.05 then
			player:SetAttribute("AxeEmpowerUntil", nil)
		end
		if char.Parent then
			char:SetAttribute("WeaponScale", nil)
		end
	end)
	ctx:at(ab.lock)
end

-- 9) INFERNO — Abismo Dimensional: fenda rasgada, maos abrem o portal cosmico, puxam o inimigo e o soltam 8 m acima
RUN.DimensionalAbyss = function(ctx)
	local ab = ctx.ab
	ctx:act("AB_RiftTear", 1)
	local o = ctx.root.Position
	local tgt = ctx.target
	local tp = ctx:targetPos()
	local dir = unitFlat(tp - o, ctx.aim)
	-- a fenda nasce entre o personagem e o alvo, no ar, de frente para o personagem
	local dist = flat(tp - o).Magnitude
	local riftBase = o + dir * math.clamp(dist * 0.45, 8, 22)
	local riftPos = groundAt(riftBase) + Vector3.new(0, ab.riftH, 0)
	if isHigh(o) or (tgt and isAirborne(tgt)) then
		riftPos = Vector3.new(riftBase.X, math.max(riftPos.Y, (o.Y + tp.Y) * 0.5 + 6), riftBase.Z)
	end
	-- 1) rasgo inicial: o personagem forca a realidade (rachaduras crescem no ar)
	ctx:fx("tear", { pos = riftPos, dir = dir, dur = ab.openT })
	if not ctx:at(ab.openT) then
		return
	end
	-- 2) pequena abertura com o cosmos visivel
	ctx:fx("open", { pos = riftPos, dir = dir, t0 = Workspace:GetServerTimeNow(), handsT = ab.handsT - ab.openT, pullT = ab.pullT - ab.openT,
		grabT = ab.grabT - ab.openT, closeT = ab.closeT - ab.openT, target = if tgt then tgt.model else nil })
	if not ctx:at(ab.grabT) then
		return
	end
	-- 3) uma das maos alcanca o alvo, fecha o punho e o arrasta para dentro da fenda
	local origin = if tgt and tgt.alive then tgt.root.Position else nil
	if origin then
		ctx.restore = { [tgt] = groundAt(origin) }
		local reach = ab.reachDur
		local pull = ab.pullInDur
		ctx:control(tgt, function(t)
			if t < reach then
				-- preso pela mao que se fecha: ergue um pouco
				local a = math.clamp(t / reach, 0, 1)
				return CFrame.new(origin + Vector3.new(0, 2.5 * a * a, 0)) * CFrame.Angles(0, tgt.yaw or 0, 0)
			end
			local a = math.clamp((t - reach) / pull, 0, 1)
			a = a * a * (3 - 2 * a)
			local from = origin + Vector3.new(0, 2.5, 0)
			return CFrame.new(from:Lerp(riftPos, a)) * CFrame.Angles(a * 1.2, (tgt.yaw or 0) + a * 3, 0)
		end, false)
	end
	if not ctx:at(ab.grabT + ab.reachDur + ab.pullInDur) then
		return
	end
	if origin then
		ctx:hide(tgt, true)
	end
	-- 4) a fenda se fecha (as maos recolhem)
	if not ctx:at(ab.closeT + ab.closeDur) then
		return
	end
	-- 5) abertura no ceu ~8 m acima do chao, sobre o ponto de origem do alvo
	local landing = groundAt(origin or riftPos)
	local top = landing + Vector3.new(0, ab.dropH, 0)
	ctx:fx("sky", { pos = top, dur = ab.skyOpen, holdT = ab.fallT - ab.reopenT })
	if not ctx:at(ab.reopenT + ab.skyOpen * 0.6) then
		return
	end
	if origin and tgt.alive then
		ctx:control(tgt, function()
			return CFrame.new(top + Vector3.new(0, 1.5, 0)) * CFrame.Angles(math.pi, tgt.yaw or 0, 0)
		end, true)
	end
	if not ctx:at(ab.fallT) then
		return
	end
	-- 6) queda e impacto
	if origin and tgt.alive then
		local endP = landing + Vector3.new(0, tgt.hipOffset or 3, 0)
		local startP = top + Vector3.new(0, 1.5, 0)
		ctx:control(tgt, function(t)
			local a = math.clamp(t / ab.fallDur, 0, 1)
			return CFrame.new(startP:Lerp(endP, a * a)) * CFrame.Angles(math.pi * (1 - a), tgt.yaw or 0, 0)
		end, false)
		ctx:hide(tgt, false)
	end
	ctx:fx("fall", { from = top, to = landing, dur = ab.fallDur })
	if not ctx:at(ab.fallT + ab.fallDur) then
		return
	end
	if origin then
		ctx:release(tgt, landing)
		ctx:hit(tgt, ab.dmgImpact, "impact", true, nil)
	end
	ctx:hitRadius(landing, ab.impactR, ab.dmgSplash, "splash", { exclude = tgt, heavy = true, push = true })
	ctx:fx("impact", { pos = landing })
	ctx:at(ab.fallT + ab.fallDur + 0.6)
end

-- 10) INFERNO — Cem Cortes Fantasmas: postura iaido, desaparece, surge 5 m atras e desfere centenas de cortes
RUN.PhantomHundredCuts = function(ctx)
	local ab = ctx.ab
	local tgt = ctx.target
	ctx:iframes(ab.lock + 0.3)
	ctx:act("AB_Iaido", 1)
	ctx:fx("stance", {})
	local tPos = tgt.root.Position
	ctx.restore = { [tgt] = holdPos(tgt, tPos) }
	local tAir = isAirborne(tgt)
	ctx:control(tgt, function()
		return CFrame.new(tPos) * CFrame.Angles(0, tgt.yaw or 0, 0)
	end, false)
	if not ctx:at(ab.vanishT) then
		return
	end
	ctx.char:SetAttribute("AbHidden", true)
	ctx:fx("vanish", { pos = ctx.root.Position })
	if not ctx:at(ab.appearT) then
		return
	end
	local o = ctx.root.Position
	local away = unitFlat(tPos - o, ctx.aim)
	local behind = if tAir or isHigh(o) then tPos + away * ab.behind else groundAt(tPos + away * ab.behind) + Vector3.new(0, rootLift(ctx), 0)
	ctx:move({ kind = "path", from = behind, to = behind, dur = 0.01, face = -away, hold = true })
	ctx.char:SetAttribute("AbHidden", nil)
	ctx:fx("appear", { pos = behind, dir = -away })
	if not ctx:at(ab.cutsT) then
		return
	end
	ctx:act("AB_PhantomCuts", 1)
	ctx:fx("cuts", { pos = tPos, dur = ab.cutsEnd - ab.cutsT, seed = math.random(1, 1e6), target = tgt.model })
	local i = 0
	local t = ab.cutsT
	while t < ab.cutsEnd do
		if not ctx:at(t) then
			return
		end
		i += 1
		if ctx:targetAlive() then
			ctx:hit(tgt, ab.dmgCut, "cut" .. i, false, nil)
		end
		t += ab.cutTick
	end
	if not ctx:at(ab.finalT) then
		return
	end
	ctx:act("AB_Sheathe", 1)
	ctx:fx("final", { pos = tPos })
	if ctx:targetAlive() then
		ctx:hit(tgt, ab.dmgFinal, "final", true, nil)
	end
	ctx:release(tgt, if tAir then tPos else groundAt(tPos))
	ctx:at(ab.lock)
end

-- 11) CEU — Lanca Celestial: salto para tras com as asas, lanca cresce 3x em luz branca e e arremessada
RUN.CelestialSpear = function(ctx)
	local ab = ctx.ab
	local from = ctx.root.Position
	local tp0 = ctx:targetPos()
	local dir = unitFlat(tp0 - from, ctx.aim)
	-- 1) salto de ~15 m para tras e para cima com as asas
	local perch = from - dir * ab.back + Vector3.new(0, ab.up, 0)
	ctx.char:SetAttribute("AbilityFlying", true)
	ctx:act("AB_SpearBackLeap", 0.7)
	ctx:move({ kind = "arc", from = from, to = perch, dur = ab.leapDur, apex = 8, face = dir, ease = "out", hold = true })
	ctx:fx("leap", { from = from, to = perch, dur = ab.leapDur })
	if not ctx:at(ab.growT) then
		return
	end
	-- 2) transformacao no alto: a lanca real cresce em luz
	ctx:act("AB_SpearCharge", 1)
	ctx.char:SetAttribute("WeaponScale", ab.grow)
	ctx:fx("grow", { scale = ab.grow, dur = ab.throwT - ab.growT })
	if not ctx:at(ab.throwT) then
		return
	end
	-- 3) arremesso: a propria lanca sai da mao (o personagem fica desarmado ate ela voltar)
	ctx.char:SetAttribute("WeaponScale", nil)
	ctx.char:SetAttribute("WeaponHidden", true)
	ctx:act("AB_SpearThrow", 1)
	local goal = ctx:targetPos()
	local start = perch + Vector3.new(0, 3, 0)
	local travel = math.clamp((goal - start).Magnitude / ab.speed, 0.2, 0.9)
	ctx:fx("throw", { from = start, goal = goal, travel = travel })
	local tgt = ctx.target
	if not ctx:at(ab.throwT + travel) then
		return
	end
	-- 4) impacto: acerto direto + explosao celestial (eventos separados)
	local hitPos = if isHigh(goal) then goal else groundAt(goal)
	if tgt and tgt.alive and (tgt.root.Position - goal).Magnitude < 16 then
		hitPos = tgt.root.Position
		ctx:hit(tgt, ab.dmgDirect, "direct", true, nil)
	end
	ctx:fx("impact", { pos = hitPos, r = ab.blastR })
	if not ctx:at(ab.throwT + travel + ab.blastDelay) then
		return
	end
	ctx:hitRadius(hitPos, ab.blastR, ab.dmgBlast, "blast", { heavy = true, push = true })
	-- 5) a lanca volta girando para a mao
	if not ctx:at(ab.throwT + travel + ab.returnT) then
		return
	end
	ctx:fx("return", { from = hitPos + Vector3.new(0, 4, 0), dur = ab.returnDur })
	if not ctx:at(ab.throwT + travel + ab.returnT + ab.returnDur) then
		return
	end
	ctx.char:SetAttribute("WeaponHidden", nil)
	-- 6) desce
	local down = if isHigh(from) then from else groundAt(perch) + Vector3.new(0, rootLift(ctx), 0)
	ctx:act("AB_Land", 0.8)
	ctx:move({ kind = "path", from = perch, to = down, dur = 0.6, ease = "in", face = dir })
	if not ctx:at(ab.throwT + travel + ab.returnT + ab.returnDur + 0.6) then
		return
	end
	ctx.char:SetAttribute("AbilityFlying", nil)
end

-- 12) CEU — Explosao da Aurora: carga (redemoinho), lamina de 30 m erguida, golpe em arco e explosao em leque.
-- Acerto direto no alvo e dano em area da explosao sao eventos separados.
RUN.DivineRelease = function(ctx)
	local ab = ctx.ab
	ctx:act("AB_AuroraRaise", 1)
	ctx:fx("raise", { dur = ab.glowEnd })
	if not ctx:at(ab.pillarT) then
		return
	end
	ctx:fx("pillar", { h = ab.pillarH })
	if not ctx:at(ab.beamT) then
		return
	end
	local goal = strikeAt(ctx)
	ctx:act("AB_AuroraStrike", 1)
	ctx:fx("beam", { goal = goal, travel = ab.impactT - ab.beamT })
	if not ctx:at(ab.impactT) then
		return
	end
	-- acerto direto so se o alvo estiver no ponto do golpe; senao ele entra no dano da explosao como os demais
	local direct = ctx:targetAlive() and (ctx:targetPos() - goal).Magnitude < 20
	if direct then
		ctx:hit(ctx.target, ab.dmgImpact, "impact", true, nil)
	end
	ctx:hitRadius(goal, ab.impactR, ab.dmgSplash, "splash", { exclude = if direct then ctx.target else nil, heavy = true, push = true })
	ctx:fx("impact", { pos = goal, r = ab.impactR, from = ctx.root.Position })
	if not ctx:at(ab.glowEnd) then
		return
	end
	ctx:fx("fade", {})
	ctx:at(ab.lock)
end

-- 13) FORMA SUPREMA — ULTIMATE O Buraco Branco (~49 s). O espaco e um palco proprio, LONGE da arena (40 mil studs
-- acima): la ficam a Terra (planeta), a Lua, o Sol e os planetas do sistema solar, criados so no cliente de quem
-- lancou. Nada do mapa muda. Fases: 1) foco nitido nos dois, teletransporte atras do alvo e golpe colossal: o alvo
-- dispara para o ceu e, no espaco, sai da atmosfera da Terra em velocidade absurda ate colidir com a Lua (metade dela
-- se parte); 2) de volta a arena: carga e salto que destroi a area; visto de longe, o personagem sai da atmosfera
-- como uma estrela brilhante; 3) chegada e o sistema solar inteiro; 4) a Lua explode, a explosao e absorvida, 1,5 s
-- de silencio e tudo e liberado: nasce o buraco branco; 5) ele gira; 6) ele absorve tudo e explode numa hipernova;
-- 7) transicao dimensional e retorno com tudo restaurado.
RUN.WhiteHoleMoon = function(ctx)
	local ab = ctx.ab
	local tgt = ctx.target
	ctx:iframes(ab.lock + 0.5)
	local homeCF = ctx.root.CFrame
	ctx.restoreCF = homeCF
	local T0 = tgt.root.Position
	local tHome = holdPos(tgt, T0)
	ctx.restore = { [tgt] = tHome }
	local away = unitFlat(T0 - homeCF.Position, ctx.aim)
	local side = away:Cross(Vector3.yAxis).Unit
	-- palco espacial: Terra (planeta) com a Lua a frente
	local E = homeCF.Position + Vector3.new(0, ab.spaceUp, 0)
	local RE = ab.earthR
	local R = ab.moonR
	local M = E + away * ab.moonDist + Vector3.new(0, ab.moonUp, 0)
	local toMoon = (M - E).Unit
	local MI = M - toMoon * R * 0.92
	local exitT = E + (toMoon + Vector3.new(0, 0.25, 0)).Unit * (RE + 30)
	local exitP = E + (toMoon + side * 0.35 + Vector3.new(0, 0.3, 0)).Unit * (RE + 30)
	-- de lado para a Lua: de onde o personagem flutua, a silhueta mostra a metade que foi arrancada
	local hover = M + (side * 0.82 - toMoon * 0.57).Unit * (R + ab.hoverGap) + Vector3.new(0, 40, 0)
	local TF = MI - toMoon * 80 - side * 50 + Vector3.new(0, 30, 0)
	-- o alvo viaja ate o espaco (muito longe de quem lancou): fica sempre replicado para esse jogador (streaming)
	local tm = tgt.model
	local prevMode
	if Workspace.StreamingEnabled and tm and tm:IsA("Model") then
		pcall(function()
			prevMode = tm.ModelStreamingMode
			tm.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
			tm:AddPersistentPlayer(ctx.player)
		end)
		local function unpin()
			pcall(function()
				if tm.Parent then
					tm:RemovePersistentPlayer(ctx.player)
					tm.ModelStreamingMode = prevMode
				end
			end)
		end
		task.delay(ab.lock + 1, unpin)
	end
	ctx:fx("start", { E = E, earthR = RE, moon = M, r = R, away = away, home = homeCF.Position, tHome = tHome, target = tgt.model, lock = ab.lock,
		appearT = ab.appearT, strikeT = ab.strikeT })
	local deferred = {}
	local function cineHit(mult, key)
		if not tgt.alive then
			return
		end
		if (tgt.health or 0) > ctx:dmg(mult) * 1.6 then
			ctx:hit(tgt, mult, key, true, nil)
		else
			table.insert(deferred, { mult = mult, key = key })
		end
	end
	-- FASE 1 — teletransporte atras do alvo e golpe
	-- foco nos dois; o personagem some num lampejo e reaparece atras do alvo
	if not ctx:at(ab.appearT - 0.12) then
		return
	end
	ctx.char:SetAttribute("AbHidden", true)
	ctx:fx("vanish", {})
	if not ctx:at(ab.appearT) then
		return
	end
	local behind = holdPos(tgt, T0 + away * 9) + (if isAirborne(tgt) then Vector3.zero else Vector3.new(0, rootLift(ctx), 0))
	ctx:move({ kind = "path", from = behind, to = behind, dur = 0.01, face = -away, hold = true })
	ctx.char:SetAttribute("AbHidden", nil)
	ctx:fx("appear", { pos = behind, target = tgt.model, dur = ab.strikeT - ab.appearT })
	if not ctx:at(ab.strikeT - 0.3) then
		return
	end
	ctx:act("AB_UltStrike", 1)
	if not ctx:at(ab.strikeT) then
		return
	end
	cineHit(ab.dmgStrike, "strike")
	local up1 = T0 + Vector3.new(0, ab.riseH, 0) + away * 30
	ctx:control(tgt, function(t)
		if t < ab.riseDur then
			local a = (t / ab.riseDur) ^ 1.6
			return CFrame.new(T0:Lerp(up1, a)) * CFrame.Angles(a * 8, a * 5, 0)
		end
		local a = math.clamp((t - ab.riseDur) / ab.flyDur, 0, 1)
		local e = a ^ 1.25
		local mid = exitT:Lerp(MI, 0.5) + Vector3.new(0, 120, 0)
		local p = exitT:Lerp(mid, e):Lerp(mid:Lerp(MI, e), e)
		return CFrame.new(p) * CFrame.Angles(t * 14, t * 9, 0)
	end, false)
	ctx:fx("launch", { from = T0, up = up1, rise = ab.riseDur, exit = exitT, to = MI, dur = ab.flyDur, target = tgt.model })
	if not ctx:at(ab.strikeT + ab.riseDur + ab.flyDur) then
		return
	end
	ctx:control(tgt, function()
		return CFrame.new(MI) * CFrame.Angles(0.4, 0, 0.2)
	end, false)
	cineHit(ab.dmgMoon, "moon")
	ctx:fx("moonHit", { pos = MI, moon = M })
	-- FASE 2 — arena: carga e salto que destroi a area; no espaco, sai da atmosfera como uma estrela
	if not ctx:at(ab.camBackT) then
		return
	end
	ctx:act("AB_Crouch", 1)
	ctx:fx("camBack", { pos = behind, dur = ab.leapT - ab.camBackT })
	if not ctx:at(ab.leapT) then
		return
	end
	ctx.char:SetAttribute("AbilityFlying", true)
	ctx:act("AB_FlyRise", 1)
	local up2 = behind + Vector3.new(0, ab.riseH, 0)
	ctx:move({ kind = "path", from = behind, to = up2, dur = ab.leapRise, ease = "in", face = away, hold = true })
	ctx:fx("leap", { from = behind, up = up2, dur = ab.leapRise })
	if not ctx:at(ab.leapT + ab.leapRise) then
		return
	end
	ctx:move({ kind = "path", from = exitP, to = hover, dur = ab.starDur, ease = "out", face = toMoon, hold = true })
	ctx:fx("star", { from = exitP, to = hover, dur = ab.starDur })
	-- FASE 3 — chegada e o sistema solar
	if not ctx:at(ab.leapT + ab.leapRise + ab.starDur) then
		return
	end
	ctx:control(tgt, function(t)
		local a = math.clamp(t / 1.2, 0, 1)
		a = 1 - (1 - a) ^ 3
		return CFrame.new(MI:Lerp(TF, a) + Vector3.new(0, math.sin(t * 1.1) * 2, 0)) * CFrame.Angles(0.3 * (1 - a), t * 0.2, 0)
	end, false)
	ctx:fx("arrive", { hover = hover, tf = TF })
	if not ctx:at(ab.solarT) then
		return
	end
	ctx:fx("solar", { dur = ab.handT - ab.solarT })
	-- FASE 4 — mao erguida; a Lua escurece e explode; a explosao e absorvida; silencio; liberacao: nasce o buraco branco
	if not ctx:at(ab.handT) then
		return
	end
	ctx:act("AB_HandPush", 1)
	ctx:fx("hand", {})
	if not ctx:at(ab.darkT) then
		return
	end
	ctx:fx("dark", { dur = ab.moonBlastT - ab.darkT })
	if not ctx:at(ab.moonBlastT) then
		return
	end
	ctx:fx("moonBlast", {})
	if not ctx:at(ab.absorbT) then
		return
	end
	ctx:hide(tgt, true)
	ctx:fx("absorb", { dur = ab.silenceT - ab.absorbT })
	if not ctx:at(ab.silenceT) then
		return
	end
	ctx:fx("silence", { dur = ab.holeT - ab.silenceT })
	if not ctx:at(ab.holeT) then
		return
	end
	ctx:fx("hole", { pos = M, grow = ab.spinT - ab.holeT })
	if not ctx:at(ab.spinT) then
		return
	end
	ctx:fx("spin", { dur = ab.closeT - ab.spinT })
	-- FASE 6 — a mao se fecha: o buraco branco absorve tudo e explode (hipernova)
	if not ctx:at(ab.closeT) then
		return
	end
	ctx:act("AB_HandClose", 1)
	ctx:fx("collapse", { dur = ab.blastT - ab.closeT })
	if not ctx:at(ab.blastT) then
		return
	end
	for _, h in ipairs(deferred) do
		if tgt.alive then
			ctx:hit(tgt, h.mult, h.key, true, nil)
		end
	end
	if tgt.alive then
		ctx:hit(tgt, ab.dmgBlast, "blast", true, nil)
	end
	ctx:fx("blast", { pos = M })
	-- FASE 7 — transicao dimensional e retorno
	if not ctx:at(ab.fadeT) then
		return
	end
	ctx:fx("fade", { dur = ab.backT - ab.fadeT })
	if not ctx:at(ab.backT) then
		return
	end
	ctx:hide(tgt, false)
	ctx:release(tgt, tHome)
	ctx.char:SetAttribute("AbilityFlying", nil)
	ctx:act("AB_Land", 0.6)
	ctx:move({ kind = "path", from = homeCF.Position, to = homeCF.Position, dur = 0.01, face = homeCF.LookVector, hold = true })
	ctx:fx("return", { home = homeCF.Position, tHome = tHome })
	if not ctx:at(ab.restoreT) then
		return
	end
	ctx:fx("restore", {})
	ctx:at(ab.lock)
end

-- 14) FINAL — Espada Celestial Colossal: sobe 8 m e invoca uma espada reta de mais de 12 m sobre o alvo
RUN.ColossalCelestialSword = function(ctx)
	local ab = ctx.ab
	local from = ctx.root.Position
	local top = from + Vector3.new(0, ab.height, 0)
	ctx.char:SetAttribute("AbilityFlying", true)
	ctx:act("AB_FlyRise", 1)
	ctx:move({ kind = "path", from = from, to = top, dur = ab.riseDur, ease = "out", face = ctx.aim, hold = true })
	ctx:fx("rise", { from = from, to = top, dur = ab.riseDur })
	if not ctx:at(ab.summonT) then
		return
	end
	ctx:act("AB_SummonPoint", 1)
	local tp = strikeAt(ctx)
	ctx:fx("summon", { pos = tp + Vector3.new(0, ab.swordH + ab.portalUp, 0), ground = tp, len = ab.swordH, form = ab.formDur })
	if not ctx:at(ab.dropT) then
		return
	end
	-- alvo no ar: a espada e teleguiada ate ele (o cliente segue o modelo durante a queda); no chao: crava no chao
	local tgt = ctx.target
	local homing = tgt ~= nil and isAirborne(tgt)
	local goal = if homing then tgt.root.Position else strikeAt(ctx)
	homing = homing or isHigh(goal)
	ctx:fx("drop", { goal = goal, travel = ab.impactT - ab.dropT, homing = homing, target = if homing and tgt then tgt.model else nil })
	if not ctx:at(ab.impactT) then
		return
	end
	if homing and tgt and tgt.alive and isAirborne(tgt) then
		goal = tgt.root.Position
	end
	local direct = ctx:targetAlive() and (if homing then (ctx:targetPos() - goal).Magnitude < 14 else flat(ctx:targetPos() - goal).Magnitude < 12)
	if direct then
		ctx:hit(ctx.target, ab.dmgDirect, "direct", true, nil)
	end
	-- 1a explosao (normal) -> tudo e sugado de volta -> explosao colossal
	ctx:hitRadius(goal, ab.blastR, ab.dmgBlast1, "blast1", { heavy = true, push = true })
	ctx:fx("impact1", { pos = goal, r = ab.blastR, air = homing })
	if not ctx:at(ab.absorbT) then
		return
	end
	ctx:fx("absorb", { pos = goal, r = ab.blastR, dur = ab.blast2T - ab.absorbT })
	if not ctx:at(ab.blast2T) then
		return
	end
	ctx:hitRadius(goal, ab.blast2R, ab.dmgBlast2, "blast2", { heavy = true, push = true })
	ctx:fx("impact2", { pos = goal, r = ab.blast2R, air = homing })
	if not ctx:at(ab.descendT) then
		return
	end
	local down = restAfter(ctx, from, top)
	ctx:act("AB_Land", 0.8)
	ctx:move({ kind = "path", from = top, to = down, dur = 0.7, ease = "in", face = ctx.aim })
	if not ctx:at(ab.descendT + 0.75) then
		return
	end
	ctx.char:SetAttribute("AbilityFlying", nil)
	ctx:at(ab.lock)
end

-- 15) FINAL — Espelhos Celestiais: mais de 10 espelhos com ativacao propria; espadas nascem na superficie a cada 2 s
RUN.CelestialMirrors = function(ctx)
	local ab = ctx.ab
	ctx:act("AB_HandRaise", 1)
	local center = strikeAt(ctx)
	local aerial = isHigh(center)
	local seed = math.random(1, 1e6)
	ctx:fx("mirrors", { center = center, count = ab.mirrors, r = ab.ringR, seed = seed, gap = ab.appearGap, life = ab.endT, air = aerial })
	local player = ctx.player
	ctx:spawnLinger(function()
		for k, vt in ipairs(ab.volleyT) do
			task.wait(vt - (if k == 1 then 0 else ab.volleyT[k - 1]))
			if not player.Parent then
				return
			end
			local goal = ctx:targetPos()
			if ctx.target and not ctx:targetAlive() then
				goal = center + Vector3.new(0, 3, 0)
			end
			local travel = math.clamp(ab.ringR / ab.swordSpeed + 0.12, 0.15, 0.6)
			api.vfx:FireAllClients("EvoAb", goal, ab.color, ab.id .. ":volley",
				{ caster = player, center = center, goal = goal, k = k, count = ab.mirrors, r = ab.ringR, seed = seed, travel = travel, token = ctx.token,
					gap = ab.swordGap, emerge = ab.emergeT, target = if ctx.target and ctx.target.alive then ctx.target.model else nil })
			-- 12/12: as espadas saem uma apos a outra; cada uma acerta quando chega (o servidor decide cada acerto)
			for m = 1, ab.mirrors do
				task.delay((m - 1) * ab.swordGap + ab.emergeT + travel, function()
					if not player.Parent then
						return
					end
					local tgt = ctx.target
					if tgt and tgt.alive and (tgt.root.Position - goal).Magnitude < 24 then
						ctx:hit(tgt, ab.dmgSword, "v" .. k .. "_" .. m, m == ab.mirrors, nil)
					end
					if m == ab.mirrors then
						local at = if tgt and tgt.alive then tgt.root.Position else goal
						ctx:hitRadius(at, 9, ab.dmgSword * 3, "vs" .. k, { exclude = tgt })
					end
				end)
			end
		end
	end)
	ctx:at(ab.lock)
end

-- habilidades que so fazem sentido com um alvo valido (sem alvo: nao gasta recarga nem energia)
local NEEDS_TARGET = { PhantomHundredCuts = true, WhiteHoleMoon = true }

---------------------------------------------------------------------------
-- pedido do cliente
---------------------------------------------------------------------------
function S.request(player: Player, slot: number, hint)
	if not api then
		return
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		return
	end
	if busy[player] or char:GetAttribute("GrabbedByEnemy") then
		return
	end
	local evo = api.Progression.evoOf(player)
	local ab = evo and EvoAbilities.get(evo.index, math.floor(slot))
	if not ab then
		return
	end
	local now = os.clock()
	cds[player] = cds[player] or {}
	if now < (cds[player][ab.id] or 0) - 0.05 then
		return
	end
	local look = root.CFrame.LookVector
	local aim = unitFlat(look, Vector3.new(0, 0, -1))
	local target = pickTarget(root.Position, aim, ab.range, hint)
	if NEEDS_TARGET[ab.id] and not target then
		return
	end
	if ab.energy > 0 and not api.Progression.spendEnergy(player, ab.energy) then
		return
	end
	-- admin: "skills sem intervalo" zera a recarga (permissao conferida aqui, nao so no atributo)
	local noCd = player:GetAttribute("AdminNoCooldown") == true and AdminAllowlist.isAdmin(player)
	local cdNow = if noCd then 0 else ab.cd
	cds[player][ab.id] = now + cdNow
	player:SetAttribute("AbReady" .. ab.slot, Workspace:GetServerTimeNow() + cdNow)
	tokenSeq += 1
	local ctx = setmetatable({
		player = player, char = char, root = root, hum = hum, ab = ab, token = tokenSeq,
		t0 = now, st0 = Workspace:GetServerTimeNow(), target = target, aim = if target then unitFlat(target.root.Position - root.Position, aim) else aim,
		baseDmg = api.baseDamage(player), hits = {}, counts = {}, controlled = {},
	}, Ctx)
	ctx.aimPoint = if isHigh(root.Position) then root.Position + ctx.aim * math.min(ab.range, 30)
		else groundAt(root.Position + ctx.aim * math.min(ab.range, 30)) + Vector3.new(0, 3, 0)
	busy[player] = ctx
	char:SetAttribute("AbilityLock", Workspace:GetServerTimeNow() + ab.lock)
	-- 10/12: cargas longas deixam andar (as pernas seguem a locomocao; golpes/dash continuam travados)
	char:SetAttribute("AbilityMove", if ab.moveT then Workspace:GetServerTimeNow() + ab.moveT else nil)
	-- vira para o alvo no inicio (o cliente tambem gira; o servidor usa ctx.aim)
	api.vfx:FireClient(player, "EvoAbMove", root.Position, ab.color, ab.id,
		{ kind = "face", dir = ctx.aim, token = ctx.token, t = Workspace:GetServerTimeNow() })
	local diedConn
	diedConn = hum.Died:Connect(function()
		ctx.cancelled = true
		ctx:finish("death")
	end)
	task.spawn(function()
		local ok, err = pcall(RUN[ab.id], ctx)
		if not ok then
			warn("[EvoAbility]", ab.id, err)
		end
		if diedConn then
			diedConn:Disconnect()
		end
		ctx:finish(if ok then (if ctx.cancelled then "cancel" else "ok") else "error")
	end)
end

function S.isEmpowered(player: Player): boolean
	return (tonumber(player:GetAttribute("AxeEmpowerUntil")) or 0) > Workspace:GetServerTimeNow()
end

-- trocar de evolucao (ou renascer) encerra o machado demoniaco: o efeito pertence so a forma que o conjurou
local function clearEmpower(player: Player)
	if player:GetAttribute("AxeEmpowerUntil") ~= nil then
		player:SetAttribute("AxeEmpowerUntil", nil)
	end
	local ch = player.Character
	if ch and ch:GetAttribute("WeaponScale") ~= nil then
		ch:SetAttribute("WeaponScale", nil)
	end
end
local function watchPlayer(player: Player)
	player:GetAttributeChangedSignal("Evo"):Connect(function()
		clearEmpower(player)
	end)
	player.CharacterAdded:Connect(function()
		player:SetAttribute("AxeEmpowerUntil", nil)
	end)
end

function S.init(a)
	api = a
	for _, p in ipairs(Players:GetPlayers()) do
		watchPlayer(p)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(function(p)
		local ctx = busy[p]
		if ctx then
			ctx.cancelled = true
			ctx:finish("leave")
		end
		cds[p] = nil
		for e, c in pairs(controlled) do
			if c.ctx.player == p then
				release(e, nil)
			end
		end
	end)
end

S.EMPOWER = EvoAbilities.BY_ID.DemonWeaponEmpower
return S
