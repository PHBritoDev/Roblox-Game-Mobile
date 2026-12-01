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

local function nightTarget(colorPhase)
	local a, b, c = CFG.AuroraColorA, CFG.AuroraColorB, CFG.AuroraColorC
	local t = colorPhase % 3
	local tint = if t < 1 then a:Lerp(b, t) elseif t < 2 then b:Lerp(c, t - 1) else c:Lerp(a, t - 2)
	return {
		ClockTime = 0.4,
		Brightness = 1.25,
		Ambient = Color3.fromRGB(78, 64, 132):Lerp(tint, 0.18),
		OutdoorAmbient = Color3.fromRGB(104, 84, 170):Lerp(tint, 0.3),
		ColorShift_Top = tint:Lerp(Color3.new(0, 0, 0), 0.45),
		ColorShift_Bottom = Color3.fromRGB(20, 14, 52),
		ExposureCompensation = 0.12,
		FogColor = Color3.fromRGB(70, 46, 120):Lerp(tint, 0.2),
		atmColor = Color3.fromRGB(118, 82, 196):Lerp(tint, 0.25), atmDecay = Color3.fromRGB(70, 44, 150), atmDensity = 0.2, atmHaze = 0.6,
		bloom = 0.24,
		tint = Color3.fromRGB(236, 222, 255), sat = 0.16,
		stars = 4200,
		cloudColor = Color3.fromRGB(122, 96, 190), cloudCover = 0.3,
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

local function transition(from, toFn, seconds, intensityFrom, intensityTo, refs)
	local t0 = os.clock()
	while true do
		local t = math.clamp((os.clock() - t0) / seconds, 0, 1)
		local smooth = t * t * (3 - 2 * t)
		applyBlend(from, toFn(), smooth, refs)
		ReplicatedStorage:SetAttribute("AuroraEventIntensity", intensityFrom + (intensityTo - intensityFrom) * smooth)
		if t >= 1 then break end
		task.wait(0.25)
	end
end

local function runEvent(warnLead)
	-- 1) Avisos antecipados (no maximo 4, cada um com peso visual diferente no cliente)
	local startAt = serverNow() + warnLead
	setState("Warning", startAt, startAt + CFG.Duration)
	local marks = {}
	for _, m in ipairs(CFG.WarnMarks) do
		if m <= warnLead + 0.5 then table.insert(marks, m) end
	end
	table.sort(marks, function(a, b) return a > b end)
	for _, mark in ipairs(marks) do
		local waitFor = (startAt - mark) - serverNow()
		if waitFor > 0 then task.wait(waitFor) end
		announce:FireAllClients("Warning", mark)
	end
	local remaining = startAt - serverNow()
	if remaining > 0 then task.wait(remaining) end

	-- 2) Noite chega suavemente; servidor assume a iluminacao
	ReplicatedStorage:SetAttribute("AuroraLightingOwned", true)
	task.wait(0.6) -- deixa o loop de humor terminar o passo atual
	local snap = snapshotLighting()
	local refs = snap.refs
	setState("Rising", startAt, startAt + CFG.Duration)
	announce:FireAllClients("Begin", CFG.Duration)
	ReplicatedStorage:SetAttribute("AuroraEventActive", true) -- buffs/recompensas comecam junto com a mudanca visual
	local phase = 0
	transition(snap, function() return nightTarget(phase) end, CFG.Transition, 0, 1, refs)

	-- 3) Evento ativo: a cor da aurora gira lentamente e tinge ambiente/sombras do cenario
	setState("Active", startAt, startAt + CFG.Duration)
	local activeEnd = os.clock() + math.max(30, CFG.Duration - CFG.Transition * 2)
	local lastCue = 0
	while os.clock() < activeEnd do
		phase += 0.25 / 40
		applyBlend(snap, nightTarget(phase), 1, refs)
		if activeEnd - os.clock() <= 60 and lastCue == 0 then
			lastCue = 1
			announce:FireAllClients("EndingSoon", 60)
		end
		task.wait(0.25)
	end

	-- 4) Encerramento: atributos e multiplicadores voltam primeiro; luz volta ao snapshot exato
	ReplicatedStorage:SetAttribute("AuroraEventActive", false)
	setState("Fading", startAt, startAt + CFG.Duration)
	announce:FireAllClients("End", 0)
	local fromNight = nightTarget(phase)
	transition(fromNight, function() return snap end, CFG.Transition, 1, 0, refs)
	applyBlend(snap, snap, 1, refs)
	ReplicatedStorage:SetAttribute("AuroraEventIntensity", 0)
	ReplicatedStorage:SetAttribute("AuroraLightingOwned", false)
	setState("Idle", 0, 0)
end

-- Agenda configuravel; ForceStartIn (atributo deste script) permite testar sem esperar
script:SetAttribute("ForceStartIn", script:GetAttribute("ForceStartIn") or -1)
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
			end
			nextStart = serverNow() + CFG.Interval - CFG.Duration
			ReplicatedStorage:SetAttribute("AuroraNextEventAt", nextStart)
		end
		task.wait(1)
	end
end)
