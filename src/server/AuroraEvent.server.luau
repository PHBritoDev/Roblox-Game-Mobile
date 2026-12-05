-- Evento global "Aurora Sakura" (V40): relogio unico controlado pelo servidor.
-- Ciclo: Idle -> Warning (avisos hierarquicos) -> Rising (noite chega) -> Active -> Fading (dia volta) -> Idle.
-- Durante Rising/Active/Fading o servidor e dono da iluminacao; o ciclo de humor do DreamcoreWorld pausa
-- (atributo AuroraLightingOwned) e tudo e restaurado a partir de um snapshot exato ao final.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CombatConfig = require(ReplicatedStorage:WaitForChild("CombatConfig"))
local CFG = CombatConfig.AURORA_EVENT

local remotes = ReplicatedStorage:WaitForChild("RPGRemotes", 30)
local announce = remotes:FindFirstChild("AuroraAnnounce")
if not announce then
	announce = Instance.new("RemoteEvent")
	announce.Name = "AuroraAnnounce"
	announce.Parent = remotes
end

-- Controle manual (somente servidor): o botao de admin chega aqui via GameServices apos validar a allowlist.
local control = script:FindFirstChild("AuroraControl") or Instance.new("BindableEvent")
control.Name = "AuroraControl"
control.Parent = script
local stopRequested = false
local running = false

local function setState(state, startsAt, endsAt)
	ReplicatedStorage:SetAttribute("AuroraEventState", state)
	if startsAt then ReplicatedStorage:SetAttribute("AuroraEventStartsAt", startsAt) end
	if endsAt then ReplicatedStorage:SetAttribute("AuroraEventEndsAt", endsAt) end
end

setState("Idle", 0, 0)
ReplicatedStorage:SetAttribute("AuroraEventActive", false)
ReplicatedStorage:SetAttribute("AuroraLightingOwned", false)
ReplicatedStorage:SetAttribute("AuroraEventIntensity", 0)
ReplicatedStorage:SetAttribute("AuroraRewardMult", CFG.RewardMult)

local function serverNow()
	return Workspace:GetServerTimeNow()
end

-- Snapshot completo do que o evento altera (restauracao exata, sem estado temporario preso)
local function snapshotLighting()
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	local bloom = Lighting:FindFirstChild("DreamcoreBloom")
	local grade = Lighting:FindFirstChild("DreamcoreColor")
	local sky = Lighting:FindFirstChild("DreamcoreSky")
	local clouds = Workspace.Terrain:FindFirstChild("DreamcoreClouds")
	return {
		ClockTime = Lighting.ClockTime,
		Brightness = Lighting.Brightness,
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		ColorShift_Top = Lighting.ColorShift_Top,
		ColorShift_Bottom = Lighting.ColorShift_Bottom,
		ExposureCompensation = Lighting.ExposureCompensation,
		FogColor = Lighting.FogColor,
		atmColor = atm and atm.Color, atmDecay = atm and atm.Decay, atmDensity = atm and atm.Density, atmHaze = atm and atm.Haze,
		bloom = bloom and bloom.Intensity,
		tint = grade and grade.TintColor, sat = grade and grade.Saturation,
		stars = sky and sky.StarCount,
		cloudColor = clouds and clouds.Color, cloudCover = clouds and clouds.Cover,
		refs = { atm = atm, bloom = bloom, grade = grade, sky = sky, clouds = clouds },
	}
end

local PALETTE = CFG.Palette
local function paletteAt(phase)
	local n = #PALETTE
	local t = phase % n
	local i = math.floor(t)
	return PALETTE[i + 1]:Lerp(PALETTE[(i + 1) % n + 1], t - i)
end

local function nightTarget(colorPhase)
	local tint = paletteAt(colorPhase)
	return {
		ClockTime = 0.4,
		Brightness = 1.7,
		-- v45: noite de aurora LEGIVEL e nostalgica: luar lavanda + a cor viva da aurora banhando o mapa
		-- (o ambiente acompanha o ciclo de cores; nada de breu)
		Ambient = Color3.fromRGB(64, 62, 104):Lerp(tint, 0.34),
		OutdoorAmbient = Color3.fromRGB(96, 94, 150):Lerp(tint, 0.5),
		ColorShift_Top = tint,
		ColorShift_Bottom = Color3.fromRGB(40, 34, 72):Lerp(tint, 0.25),
		ExposureCompensation = 0.32,
		FogColor = Color3.fromRGB(70, 74, 128):Lerp(tint, 0.3),
		atmColor = Color3.fromRGB(70, 70, 132):Lerp(tint, 0.42), atmDecay = Color3.fromRGB(52, 46, 104):Lerp(tint, 0.2), atmDensity = 0.24, atmHaze = 1.4,
		bloom = 0.42,
		tint = Color3.fromRGB(246, 246, 255), sat = 0.12,
		stars = 6000,
		cloudColor = Color3.fromRGB(40, 44, 92):Lerp(tint, 0.25), cloudCover = 0.22,
	}
end

local function lerpNum(a, b, t)
	if a == nil or b == nil then return b or a end
	return a + (b - a) * t
end
local function lerpCol(a, b, t)
	if a == nil or b == nil then return b or a end
	return a:Lerp(b, t)
end

local function applyBlend(from, to, t, refs)
	local clockDelta = ((to.ClockTime - from.ClockTime + 12) % 24) - 12
	Lighting.ClockTime = (from.ClockTime + clockDelta * t) % 24
	Lighting.Brightness = lerpNum(from.Brightness, to.Brightness, t)
	Lighting.Ambient = lerpCol(from.Ambient, to.Ambient, t)
	Lighting.OutdoorAmbient = lerpCol(from.OutdoorAmbient, to.OutdoorAmbient, t)
	Lighting.ColorShift_Top = lerpCol(from.ColorShift_Top, to.ColorShift_Top, t)
	Lighting.ColorShift_Bottom = lerpCol(from.ColorShift_Bottom, to.ColorShift_Bottom, t)
	Lighting.ExposureCompensation = lerpNum(from.ExposureCompensation, to.ExposureCompensation, t)
	Lighting.FogColor = lerpCol(from.FogColor, to.FogColor, t)
	if refs.atm then
		refs.atm.Color = lerpCol(from.atmColor, to.atmColor, t)
		refs.atm.Decay = lerpCol(from.atmDecay, to.atmDecay, t)
		refs.atm.Density = lerpNum(from.atmDensity, to.atmDensity, t)
		refs.atm.Haze = lerpNum(from.atmHaze, to.atmHaze, t)
	end
	if refs.bloom then refs.bloom.Intensity = lerpNum(from.bloom, to.bloom, t) end
	if refs.grade then
		refs.grade.TintColor = lerpCol(from.tint, to.tint, t)
		refs.grade.Saturation = lerpNum(from.sat, to.sat, t)
	end
	if refs.sky then refs.sky.StarCount = math.floor(lerpNum(from.stars, to.stars, t) + 0.5) end
	if refs.clouds then
		refs.clouds.Color = lerpCol(from.cloudColor, to.cloudColor, t)
		refs.clouds.Cover = lerpNum(from.cloudCover, to.cloudCover, t)
	end
end

local function colorPhase()
	return serverNow() / CFG.ColorPeriod
end

-- espera interrompivel (o admin pode encerrar o evento a qualquer momento)
local function waitUntil(clockTarget)
	while os.clock() < clockTarget do
		if stopRequested then
			return false
		end
		task.wait(0.25)
	end
	return true
end

local function transition(from, toFn, seconds, intensityFrom, intensityTo, refs, interruptible)
	local t0 = os.clock()
	while true do
		local t = math.clamp((os.clock() - t0) / seconds, 0, 1)
		local smooth = t * t * (3 - 2 * t)
		applyBlend(from, toFn(), smooth, refs)
		ReplicatedStorage:SetAttribute("AuroraEventIntensity", intensityFrom + (intensityTo - intensityFrom) * smooth)
		if t >= 1 then break end
		if interruptible and stopRequested then return false end
		task.wait(0.2)
	end
	return true
end

local function runEvent(warnLead)
	running = true
	-- 1) Avisos antecipados (no maximo 4, cada um com peso visual diferente no cliente)
	local startAt = serverNow() + warnLead
	setState("Warning", startAt, startAt + CFG.Duration)
	local marks = {}
	for _, m in ipairs(CFG.WarnMarks) do
		if m <= warnLead + 0.5 then table.insert(marks, m) end
	end
	table.sort(marks, function(a, b) return a > b end)
	for _, mark in ipairs(marks) do
		if not waitUntil(os.clock() + math.max(0, (startAt - mark) - serverNow())) then
			setState("Idle", 0, 0)
			running = false
			return
		end
		announce:FireAllClients("Warning", mark)
	end
	if not waitUntil(os.clock() + math.max(0, startAt - serverNow())) then
		setState("Idle", 0, 0)
		running = false
		return
	end

	-- 2) Noite chega suavemente; servidor assume a iluminacao da Floresta (regioes: controlador local do cliente)
	ReplicatedStorage:SetAttribute("AuroraLightingOwned", true)
	task.wait(0.6) -- deixa o loop de humor terminar o passo atual
	local snap = snapshotLighting()
	local refs = snap.refs
	setState("Rising", startAt, startAt + CFG.Duration)
	ReplicatedStorage:SetAttribute("AuroraEventStartedAt", serverNow())
	announce:FireAllClients("Begin", CFG.Duration)
	ReplicatedStorage:SetAttribute("AuroraEventActive", true) -- buffs/recompensas comecam junto com a mudanca visual
	local survived = transition(snap, function() return nightTarget(colorPhase()) end, CFG.Transition, 0, 1, refs, true)

	-- 3) Evento ativo: a cor da aurora gira lentamente (mesmo relogio do servidor que os clientes usam)
	if survived then
		setState("Active", startAt, startAt + CFG.Duration)
		local activeEnd = os.clock() + math.max(30, CFG.Duration - CFG.Transition * 2)
		local lastCue = 0
		while os.clock() < activeEnd and not stopRequested do
			applyBlend(snap, nightTarget(colorPhase()), 1, refs)
			if activeEnd - os.clock() <= 60 and lastCue == 0 then
				lastCue = 1
				announce:FireAllClients("EndingSoon", 60)
			end
			task.wait(0.25)
		end
	end

	-- 4) Encerramento: atributos e multiplicadores voltam primeiro; luz volta ao snapshot exato
	ReplicatedStorage:SetAttribute("AuroraEventActive", false)
	setState("Fading", startAt, startAt + CFG.Duration)
	announce:FireAllClients("End", 0)
	local fromNight = nightTarget(colorPhase())
	local fromIntensity = tonumber(ReplicatedStorage:GetAttribute("AuroraEventIntensity")) or 1
	stopRequested = false
	transition(fromNight, function() return snap end, CFG.FadeOut, fromIntensity, 0, refs, false)
	applyBlend(snap, snap, 1, refs)
	ReplicatedStorage:SetAttribute("AuroraEventIntensity", 0)
	ReplicatedStorage:SetAttribute("AuroraLightingOwned", false)
	setState("Idle", 0, 0)
	running = false
end

-- Agenda configuravel; ForceStartIn (atributo deste script) permite testar sem esperar
script:SetAttribute("ForceStartIn", script:GetAttribute("ForceStartIn") or -1)
control.Event:Connect(function(action)
	if action == "Start" then
		if not running then
			stopRequested = false
			script:SetAttribute("ForceStartIn", 3)
		end
	elseif action == "Stop" then
		if running then
			stopRequested = true
		end
	end
end)
task.spawn(function()
	while ReplicatedStorage:GetAttribute("ForestState") ~= "Ready" do
		task.wait(1)
	end
	local nextStart = serverNow() + CFG.FirstEventDelay
	ReplicatedStorage:SetAttribute("AuroraNextEventAt", nextStart)
	while true do
		local forced = tonumber(script:GetAttribute("ForceStartIn")) or -1
		if forced >= 0 then
			script:SetAttribute("ForceStartIn", -1)
			nextStart = serverNow() + forced
		end
		local untilWarn = (nextStart - CFG.WarnLead) - serverNow()
		if untilWarn <= 0 then
			local lead = math.max(0, nextStart - serverNow())
			local ok, err = pcall(runEvent, lead)
			if not ok then
				warn("[AuroraSakura] evento interrompido, restaurando:", err)
				ReplicatedStorage:SetAttribute("AuroraEventActive", false)
				ReplicatedStorage:SetAttribute("AuroraEventIntensity", 0)
				ReplicatedStorage:SetAttribute("AuroraLightingOwned", false)
				setState("Idle", 0, 0)
				running = false
			end
			stopRequested = false
			nextStart = serverNow() + CFG.Interval - CFG.Duration
			ReplicatedStorage:SetAttribute("AuroraNextEventAt", nextStart)
		end
		task.wait(0.5)
	end
end)
