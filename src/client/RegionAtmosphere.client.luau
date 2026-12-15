-- V42: atmosfera local por regiao (luz, ceu, particulas no ar, mixagem de som, titulo de chegada,
-- fade de viagem e lava animada). Tudo no cliente; a Floresta Sakura continua com o ciclo do servidor.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")

local WorldRegions = require(ReplicatedStorage:WaitForChild("WorldRegions"))
local player = Players.LocalPlayer
local rng = Random.new()

---------------------------------------------------------------------------
-- Iluminacao: mistura suave do estado do servidor para o perfil da regiao
---------------------------------------------------------------------------
local PROPS = {
	{ Lighting, "ClockTime", "clock" },
	{ Lighting, "Brightness", "brightness" },
	{ Lighting, "Ambient", "ambient" },
	{ Lighting, "OutdoorAmbient", "outdoor" },
	{ Lighting, "ColorShift_Top", "sunTint" },
	{ Lighting, "ColorShift_Bottom", "shadeTint" },
	{ Lighting, "ExposureCompensation", "exposure" },
	{ Lighting, "GeographicLatitude", "geoLatitude" },
	{ Lighting, "EnvironmentDiffuseScale", "envDiffuse" },
	{ Lighting, "EnvironmentSpecularScale", "envSpecular" },
}

local function effects()
	return {
		atm = Lighting:FindFirstChildOfClass("Atmosphere"),
		bloom = Lighting:FindFirstChildOfClass("BloomEffect"),
		grade = Lighting:FindFirstChild("DreamcoreColor") or Lighting:FindFirstChildOfClass("ColorCorrectionEffect"),
		rays = Lighting:FindFirstChildOfClass("SunRaysEffect"),
		sky = Lighting:FindFirstChildOfClass("Sky"),
		clouds = Workspace.Terrain:FindFirstChildOfClass("Clouds"),
	}
end

local FACES = { "Bk", "Dn", "Ft", "Lf", "Rt", "Up" }
local savedSky = nil
local function setRegionSky(region)
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if not sky then
		return
	end
	if region and region.skybox then
		if not savedSky then
			savedSky = { stars = sky.CelestialBodiesShown }
			for _, f in ipairs(FACES) do
				savedSky[f] = sky["Skybox" .. f]
			end
		end
		for _, f in ipairs(FACES) do
			sky["Skybox" .. f] = "rbxassetid://" .. tostring(region.skybox[f])
		end
	elseif savedSky then
		for _, f in ipairs(FACES) do
			sky["Skybox" .. f] = savedSky[f]
		end
		savedSky = nil
	end
end

local function snapshot()
	local e = effects()
	local s = {}
	for _, p in ipairs(PROPS) do
		s[p[3]] = p[1][p[2]]
	end
	if e.atm then
		s.atmColor, s.atmDecay, s.atmDensity, s.atmHaze, s.atmGlare, s.atmOffset = e.atm.Color, e.atm.Decay, e.atm.Density, e.atm.Haze, e.atm.Glare, e.atm.Offset
	end
	if e.bloom then
		s.bloom, s.bloomThreshold = e.bloom.Intensity, e.bloom.Threshold
	end
	if e.grade then
		s.tint, s.saturation, s.contrast = e.grade.TintColor, e.grade.Saturation, e.grade.Contrast
	end
	if e.rays then
		s.rays = e.rays.Intensity
	end
	if e.sky then
		s.stars = e.sky.StarCount
	end
	if e.clouds then
		s.cloudCover, s.cloudDensity, s.cloudColor = e.clouds.Cover, e.clouds.Density, e.clouds.Color
	end
	return s
end

local function mix(a, b, t)
	if a == nil then
		return b
	end
	if b == nil then
		return a
	end
	if typeof(a) == "Color3" then
		return a:Lerp(b, t)
	end
	return a + (b - a) * t
end

local function apply(from, to, t)
	local e = effects()
	for _, p in ipairs(PROPS) do
		local key = p[3]
		local v
		if key == "clock" and from.clock and to.clock then
			local d = (to.clock - from.clock + 12) % 24 - 12
			v = (from.clock + d * t) % 24
		else
			v = mix(from[key], to[key], t)
		end
		if v ~= nil then
			p[1][p[2]] = v
		end
	end
	if e.atm then
		e.atm.Color = mix(from.atmColor, to.atmColor, t)
		e.atm.Decay = mix(from.atmDecay, to.atmDecay, t)
		e.atm.Density = mix(from.atmDensity, to.atmDensity, t)
		e.atm.Haze = mix(from.atmHaze, to.atmHaze, t)
		e.atm.Glare = mix(from.atmGlare, to.atmGlare, t)
		e.atm.Offset = mix(from.atmOffset, to.atmOffset, t)
	end
	if e.bloom then
		e.bloom.Intensity = mix(from.bloom, to.bloom, t)
		e.bloom.Threshold = mix(from.bloomThreshold, to.bloomThreshold, t)
	end
	if e.grade then
		e.grade.TintColor = mix(from.tint, to.tint, t)
		e.grade.Saturation = mix(from.saturation, to.saturation, t)
		e.grade.Contrast = mix(from.contrast, to.contrast, t)
	end
	if e.rays then
		e.rays.Intensity = mix(from.rays, to.rays, t)
	end
	if e.sky and from.stars and to.stars then
		e.sky.StarCount = math.floor(mix(from.stars, to.stars, t) + 0.5)
	end
	if e.clouds then
		e.clouds.Cover = mix(from.cloudCover, to.cloudCover, t)
		e.clouds.Density = mix(from.cloudDensity, to.cloudDensity, t)
		e.clouds.Color = mix(from.cloudColor, to.cloudColor, t)
	end
end

---------------------------------------------------------------------------
-- UI: fade de viagem + titulo de chegada + aviso de queimadura
---------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "RegionHUD"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 40
gui.Parent = player:WaitForChild("PlayerGui")

local fade = Instance.new("Frame")
fade.Size = UDim2.fromScale(1, 1)
fade.BackgroundColor3 = Color3.new(0, 0, 0)
fade.BackgroundTransparency = 1
fade.BorderSizePixel = 0
fade.ZIndex = 10
fade.Parent = gui

local burn = Instance.new("ImageLabel")
burn.Size = UDim2.fromScale(1, 1)
burn.BackgroundTransparency = 1
burn.Image = "rbxassetid://111525707427788"
burn.ImageColor3 = Color3.fromRGB(255, 70, 20)
burn.ImageTransparency = 1
burn.ScaleType = Enum.ScaleType.Stretch
burn.ZIndex = 5
burn.Parent = gui

local titleHolder = Instance.new("Frame")
titleHolder.AnchorPoint = Vector2.new(0.5, 0)
titleHolder.Position = UDim2.fromScale(0.5, 0.16)
titleHolder.Size = UDim2.fromScale(0.8, 0.16)
titleHolder.BackgroundTransparency = 1
titleHolder.ZIndex = 8
titleHolder.Parent = gui

local title = Instance.new("TextLabel")
title.Size = UDim2.fromScale(1, 0.62)
title.BackgroundTransparency = 1
title.Font = Enum.Font.Fondamento
title.TextScaled = true
title.TextColor3 = Color3.fromRGB(255, 236, 214)
title.TextStrokeColor3 = Color3.fromRGB(40, 10, 4)
title.TextStrokeTransparency = 0.4
title.TextTransparency = 1
title.ZIndex = 8
title.Parent = titleHolder
title:GetPropertyChangedSignal("TextTransparency"):Connect(function()
 local g=gui.Parent and gui.Parent:FindFirstChild("AuroraEventHUD")
 if g and not gui.Parent:GetAttribute("MenuAberto") and not gui.Parent:FindFirstChild("ForestArrival") then g.Enabled=title.TextTransparency>.94 end
end)

local subtitle = Instance.new("TextLabel")
subtitle.Position = UDim2.fromScale(0, 0.64)
subtitle.Size = UDim2.fromScale(1, 0.3)
subtitle.BackgroundTransparency = 1
subtitle.Font = Enum.Font.Fondamento
subtitle.TextScaled = true
subtitle.TextColor3 = Color3.fromRGB(255, 180, 120)
subtitle.TextTransparency = 1
subtitle.TextStrokeTransparency = 1
subtitle.ZIndex = 8
subtitle.Parent = titleHolder

local line = Instance.new("Frame")
line.AnchorPoint = Vector2.new(0.5, 0)
line.Position = UDim2.fromScale(0.5, 0.62)
line.Size = UDim2.new(0, 0, 0, 2)
line.BorderSizePixel = 0
line.BackgroundColor3 = Color3.fromRGB(255, 160, 90)
line.ZIndex = 8
line.Parent = titleHolder

local function showTitle(region)
	title.Text = region.displayName
	subtitle.Text = region.subtitle or ""
	local inInfo = TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	TweenService:Create(title, inInfo, { TextTransparency = 0, TextStrokeTransparency = 0.5 }):Play()
	TweenService:Create(subtitle, inInfo, { TextTransparency = 0.1 }):Play()
	TweenService:Create(line, TweenInfo.new(2.2, Enum.EasingStyle.Quint), { Size = UDim2.new(0.42, 0, 0, 2) }):Play()
	task.delay(5.5, function()
		local outInfo = TweenInfo.new(2, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
		TweenService:Create(title, outInfo, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		TweenService:Create(subtitle, outInfo, { TextTransparency = 1 }):Play()
		TweenService:Create(line, outInfo, { Size = UDim2.new(0, 0, 0, 2) }):Play()
	end)
end

player:GetAttributeChangedSignal("Travelling"):Connect(function()
	local on = player:GetAttribute("Travelling") == true
	TweenService:Create(fade, TweenInfo.new(if on then 0.5 else 1.1, Enum.EasingStyle.Sine), { BackgroundTransparency = if on then 0 else 1 }):Play()
end)

-- aviso discreto de ponto de renascimento (acampamentos do mundo aberto)
local toast = Instance.new("TextLabel")
toast.AnchorPoint = Vector2.new(0.5, 1)
toast.Position = UDim2.fromScale(0.5, 0.86)
toast.Size = UDim2.fromScale(0.5, 0.045)
toast.BackgroundTransparency = 1
toast.Font = Enum.Font.Fondamento
toast.TextScaled = true
toast.TextColor3 = Color3.fromRGB(255, 240, 220)
toast.TextStrokeColor3 = Color3.fromRGB(30, 14, 10)
toast.TextStrokeTransparency = 1
toast.TextTransparency = 1
toast.ZIndex = 8
toast.Parent = gui
player:GetAttributeChangedSignal("CheckpointAt"):Connect(function()
	local name = player:GetAttribute("CheckpointName")
	if not name then
		return
	end
	toast.Text = "Ponto de renascimento: " .. name
	TweenService:Create(toast, TweenInfo.new(0.8), { TextTransparency = 0.05, TextStrokeTransparency = 0.5 }):Play()
	task.delay(3.5, function()
		TweenService:Create(toast, TweenInfo.new(1.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end)
end)

player:GetAttributeChangedSignal("LavaBurnAt"):Connect(function()
	burn.ImageTransparency = 0.35
	TweenService:Create(burn, TweenInfo.new(0.7, Enum.EasingStyle.Quad), { ImageTransparency = 1 }):Play()
end)

---------------------------------------------------------------------------
-- Particulas no ar ao redor da camera (brasas subindo + cinza caindo)
---------------------------------------------------------------------------
local airFolder = Instance.new("Folder")
airFolder.Name = "RegionAirFX"
airFolder.Parent = Workspace

local airAnchor = Instance.new("Part")
airAnchor.Name = "AnchorAr"
airAnchor.Anchored = true
airAnchor.CanCollide = false
airAnchor.CanQuery = false
airAnchor.CanTouch = false
airAnchor.Transparency = 1
airAnchor.Size = Vector3.new(120, 40, 120)
airAnchor.Parent = airFolder

local function emitter(name, props)
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	for k, v in pairs(props) do
		e[k] = v
	end
	e.Enabled = false
	e.Parent = airAnchor
	return e
end

local embersAir = emitter("BrasasNoAr", {
	Texture = "rbxassetid://86303642909731",
	Color = ColorSequence.new(Color3.fromRGB(255, 214, 150), Color3.fromRGB(255, 90, 30)),
	LightEmission = 1,
	LightInfluence = 0,
	Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.28), NumberSequenceKeypoint.new(0.7, 0.2), NumberSequenceKeypoint.new(1, 0) }),
	Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.1), NumberSequenceKeypoint.new(1, 1) }),
	Lifetime = NumberRange.new(4, 7),
	Rate = 16,
	Speed = NumberRange.new(1.5, 4),
	SpreadAngle = Vector2.new(60, 60),
	Acceleration = Vector3.new(1.4, 1.6, 0.5),
	Drag = 0.25,
	RotSpeed = NumberRange.new(-60, 60),
	Shape = Enum.ParticleEmitterShape.Box,
	ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	EmissionDirection = Enum.NormalId.Top,
})

local ashAir = emitter("CinzaNoAr", {
	Texture = "rbxassetid://104075324509448",
	Color = ColorSequence.new(Color3.fromRGB(110, 100, 100), Color3.fromRGB(60, 56, 58)),
	LightEmission = 0,
	LightInfluence = 1,
	Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(1, 0.16) }),
	Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.35), NumberSequenceKeypoint.new(0.85, 0.4), NumberSequenceKeypoint.new(1, 1) }),
	Lifetime = NumberRange.new(7, 11),
	Rate = 22,
	Speed = NumberRange.new(0.5, 1.2),
	SpreadAngle = Vector2.new(180, 180),
	Acceleration = Vector3.new(1.2, -0.9, 0.6),
	RotSpeed = NumberRange.new(-90, 90),
	Rotation = NumberRange.new(0, 360),
	Shape = Enum.ParticleEmitterShape.Box,
	ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
})

local skyMotes = emitter("LuzesCelestes", {
	Texture = "rbxassetid://111525707427788",
	Color = ColorSequence.new(Color3.fromRGB(255, 236, 200), Color3.fromRGB(200, 170, 255)),
	LightEmission = 1,
	LightInfluence = 0,
	Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.35), NumberSequenceKeypoint.new(1, 0) }),
	Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.2), NumberSequenceKeypoint.new(1, 1) }),
	Lifetime = NumberRange.new(6, 10),
	Rate = 10,
	Speed = NumberRange.new(0.4, 1.2),
	SpreadAngle = Vector2.new(180, 180),
	Acceleration = Vector3.new(0.8, 0.3, 0.4),
	Shape = Enum.ParticleEmitterShape.Box,
	ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
})

local spinners = {}

local function lowQuality()
	-- nivel do menu de Configuracoes (Auto/Max/Med/Low) publicado pelo GameMenu
	return (player:GetAttribute("GfxLevel") or 3) <= 1
end

---------------------------------------------------------------------------
-- Audio regional: cama grave + eventos aleatorios espacados + musica com silencio
---------------------------------------------------------------------------
local group = SoundService:FindFirstChild("RegionAmbientGroup") or Instance.new("SoundGroup")
group.Name = "RegionAmbientGroup"
group.Volume = 0.7
group.Parent = SoundService
local regionMusicGroup = SoundService:FindFirstChild("RegionMusicGroup", true) or Instance.new("SoundGroup")
regionMusicGroup.Name = "RegionMusicGroup"
regionMusicGroup.Volume = 1
if not regionMusicGroup.Parent then
	regionMusicGroup.Parent = SoundService
end

local audioFolder = Instance.new("Folder")
audioFolder.Name = "RegionAudio"
audioFolder.Parent = SoundService

local function newSound(id, vol, looped)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = vol or 0.5
	s.Looped = looped == true
	s.SoundGroup = group
	s.Parent = audioFolder
	return s
end

local audio = { region = nil, bed = nil, music = {}, oneShotAt = {}, nextMusicAt = 0, musicIdx = 0, playing = nil }

local function fadeTo(s, vol, dur)
	if not s then
		return
	end
	TweenService:Create(s, TweenInfo.new(dur or 3, Enum.EasingStyle.Sine), { Volume = vol }):Play()
end

local function startRegionAudio(region)
	local cfg = region.audio
	if not cfg then
		return
	end
	audio.region = region
	if cfg.bed then
		audio.bed = audio.bed or newSound(cfg.bed.id, 0, true)
		audio.bed.SoundId = cfg.bed.id
		audio.bed.PlaybackSpeed = cfg.bed.pitch or 1
		audio.bed:Play()
		fadeTo(audio.bed, cfg.bed.volume, 4)
	end
	table.clear(audio.oneShotAt)
	for i, o in ipairs(cfg.oneShots or {}) do
		audio.oneShotAt[i] = os.clock() + rng:NextNumber(8, o.gapMin)
	end
	-- primeira musica entra depois de alguns segundos de silencio (respira com a chegada)
	audio.nextMusicAt = os.clock() + 9
end

local function stopRegionAudio()
	if audio.bed then
		fadeTo(audio.bed, 0, 3)
	end
	if audio.playing then
		fadeTo(audio.playing, 0, 3)
		local s = audio.playing
		task.delay(3.2, function()
			if s ~= audio.playing then
				s:Stop()
			end
		end)
		audio.playing = nil
	end
	audio.region = nil
end

local function stepAudio(root)
	local region = audio.region
	if not region then
		return
	end
	local cfg = region.audio
	local now = os.clock()
	-- eventos: roncos distantes com altura/posicao aleatorias (nunca o mesmo som duas vezes igual)
	for i, o in ipairs(cfg.oneShots or {}) do
		if now >= (audio.oneShotAt[i] or 0) then
			audio.oneShotAt[i] = now + rng:NextNumber(o.gapMin, o.gapMax)
			local s = newSound(o.id, o.volume * rng:NextNumber(0.75, 1.1), false)
			s.PlaybackSpeed = rng:NextNumber(o.pitchMin or 0.9, o.pitchMax or 1.1)
			s:Play()
			s.Ended:Connect(function()
				s:Destroy()
			end)
			task.delay(40, function()
				if s.Parent then
					s:Destroy()
				end
			end)
		end
	end
	-- musica: toca uma faixa inteira, descansa (silencio), toca a proxima
	local inCombat = (player:GetAttribute("DynamicMusicState") or "Exploration") ~= "Exploration" and player:GetAttribute("DynamicMusicState") ~= "Alert"
	if audio.playing then
		if inCombat then
			fadeTo(audio.playing, 0, 1.5)
		elseif audio.playing.Volume < 0.01 and audio.playing.IsPlaying then
			fadeTo(audio.playing, cfg.musicVolume or 0.2, 3)
		end
		if not audio.playing.IsPlaying then
			audio.playing = nil
			audio.nextMusicAt = now + rng:NextNumber(cfg.silenceMin or 60, cfg.silenceMax or 120)
		end
	elseif now >= audio.nextMusicAt and not inCombat and cfg.music and #cfg.music > 0 then
		audio.musicIdx = audio.musicIdx % #cfg.music + 1
		local id = cfg.music[audio.musicIdx]
		local s = audio.music[id] or newSound(id, 0, false)
		s.SoundGroup = regionMusicGroup
		audio.music[id] = s
		s.TimePosition = 0
		s:Play()
		fadeTo(s, cfg.musicVolume or 0.2, 5)
		audio.playing = s
	end
end

-- Crepitar de fogo 3D nos braseiros mais proximos (pool pequeno, sem custo global)
local firePool = {}
for i = 1, 4 do
	local s = Instance.new("Sound")
	s.Name = "Crepitar" .. i
	s.Looped = true
	s.Volume = 0
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 6
	s.RollOffMaxDistance = 70
	s.SoundGroup = group
	firePool[i] = { sound = s, host = nil }
end
local fireHosts = {}
local lastFireScan = 0

local function stepFires(root, region)
	local now = os.clock()
	if now - lastFireScan > 3 then
		lastFireScan = now
		table.clear(fireHosts)
		if region then
			for _, d in ipairs(CollectionService:GetTagged("AmbientFire")) do
				if d:IsA("BasePart") and (d.Position - root.Position).Magnitude < 90 then
					table.insert(fireHosts, d)
				end
			end
			table.sort(fireHosts, function(a, b)
				return (a.Position - root.Position).Magnitude < (b.Position - root.Position).Magnitude
			end)
		end
		local cfg = region and region.audio and region.audio.fire
		for i, slot in ipairs(firePool) do
			local host = fireHosts[i]
			if host and cfg then
				if slot.host ~= host then
					slot.sound.SoundId = cfg.id
					slot.sound.Parent = host
					slot.sound.PlaybackSpeed = 0.9 + i * 0.05
					slot.sound.TimePosition = rng:NextNumber(0, 20)
					slot.sound.Volume = 0
					slot.sound:Play()
					fadeTo(slot.sound, cfg.volume, 1.5)
					slot.host = host
				end
			elseif slot.host then
				fadeTo(slot.sound, 0, 1)
				slot.host = nil
			end
		end
	end
end

---------------------------------------------------------------------------
-- Lava viva: crosta escorre ao longo do fluxo (so texturas proximas)
---------------------------------------------------------------------------
local lavaTex = {}
local lastLavaScan = 0
local function stepLava(dt, root)
	local now = os.clock()
	if now - lastLavaScan > 2.5 then
		lastLavaScan = now
		table.clear(lavaTex)
		for tagName, range in pairs({ Lava = 700, FlowTex = 3200 }) do
			for _, p in ipairs(CollectionService:GetTagged(tagName)) do
				for _, d in ipairs(if p:IsA("BasePart") and (p.Position - root.Position).Magnitude < range then p:GetChildren() else {}) do
					if d:IsA("Texture") and d.Name == "CrostaLava" then
						local base = p:GetAttribute("LavaFlow") or 3
						local layer = p:GetAttribute("CloudLayer")
						if layer then
							-- camada alta some no grafico Baixo (a silhueta do mar continua)
							local hide = layer >= 3 and lowQuality()
							d.Transparency = if hide then 1 else (d:GetAttribute("BaseTransparency") or d.Transparency)
						end
						table.insert(lavaTex, { tex = d, speed = base * (d:GetAttribute("FlowMult") or 1), drift = d:GetAttribute("Drift") or 0, phase = if layer then 0 else (p.Position.X + p.Position.Z) * 0.01, steady = layer ~= nil })
					end
				end
			end
		end
	end
	local t = os.clock()
	for _, l in ipairs(lavaTex) do
		-- pulsacao lenta da velocidade: o fluxo acelera e desacelera como magma viscoso
		local pulse = if l.steady then 1 else 1 + 0.35 * math.sin(t * 0.6 + l.phase)
		l.tex.OffsetStudsV = (l.tex.OffsetStudsV + l.speed * pulse * dt) % l.tex.StudsPerTileV
		if l.drift ~= 0 then
			l.tex.OffsetStudsU = (l.tex.OffsetStudsU + l.drift * (if l.steady then 1 else math.sin(t * 0.23 + l.phase)) * dt) % l.tex.StudsPerTileU
		end
	end
end

---------------------------------------------------------------------------
-- Aurora: preset de luz por bioma (o servidor so publica estado/intensidade; este e o unico
-- controlador de luz do cliente nas regioes). Sem filtro roxo global: a cor entra no ceu aberto
-- (OutdoorAmbient/ColorShift_Top) e em pouca dose no ambiente.
---------------------------------------------------------------------------
local AURORA_CFG = require(ReplicatedStorage:WaitForChild("CombatConfig")).AURORA_EVENT
local function auroraTint()
	local pal = AURORA_CFG.Palette
	local n = #pal
	local ph = (Workspace:GetServerTimeNow() / AURORA_CFG.ColorPeriod) % n
	local i = math.floor(ph)
	return pal[i + 1]:Lerp(pal[(i + 1) % n + 1], ph - i)
end
-- v44: durante a aurora TODAS as regioes viram noite de verdade (antes Vulcao/Inferno ficavam de dia).
-- Alvo absoluto de noite + reflexo colorido da aurora no topo das superficies (ColorShift) e no
-- ambiente externo; cada regiao guarda so um toque do seu calor proprio (lava/inferno).
local function auroraLerp(a, b, k)
	return a + (b - a) * k
end
local AURORA_PRESETS = {
	Lava = { warm = Color3.fromRGB(70, 30, 24), warmK = 0.35, stars = 4200 },
	Inferno = { warm = Color3.fromRGB(80, 18, 22), warmK = 0.45, stars = 3200 },
	Sky = { warm = Color3.fromRGB(40, 44, 96), warmK = 0, stars = 7000 },
}
-- v45: noite de aurora mais clara (luar lavanda) e banhada pela cor animada da aurora
local NIGHT_AMB = Color3.fromRGB(64, 62, 104)
local NIGHT_OUT = Color3.fromRGB(96, 94, 150)
local NIGHT_ATM = Color3.fromRGB(70, 70, 132)
local function auroraBlend(base, id, k)
	local P = AURORA_PRESETS[id]
	if not P then
		return base
	end
	local tint = auroraTint()
	local out = table.clone(base)
	if base.clock then
		local d = (0.4 - base.clock + 12) % 24 - 12
		out.clock = (base.clock + d * k) % 24
	end
	if base.brightness then out.brightness = auroraLerp(base.brightness, 1.7, k) end
	if base.ambient then out.ambient = base.ambient:Lerp(NIGHT_AMB:Lerp(P.warm, P.warmK):Lerp(tint, 0.34), k) end
	if base.outdoor then out.outdoor = base.outdoor:Lerp(NIGHT_OUT:Lerp(tint, 0.5), k) end
	if base.sunTint then out.sunTint = base.sunTint:Lerp(tint, k) end
	if base.shadeTint then out.shadeTint = base.shadeTint:Lerp(Color3.fromRGB(40, 34, 72):Lerp(tint, 0.25), k) end
	if base.exposure then out.exposure = auroraLerp(base.exposure, 0.32, k) end
	if base.atmColor then out.atmColor = base.atmColor:Lerp(NIGHT_ATM:Lerp(tint, 0.42), k) end
	if base.atmDecay then out.atmDecay = base.atmDecay:Lerp(Color3.fromRGB(26, 26, 70), k) end
	if base.atmGlare then out.atmGlare = auroraLerp(base.atmGlare, 0, k) end
	if base.rays then out.rays = auroraLerp(base.rays, 0, k) end
	if base.tint then out.tint = base.tint:Lerp(Color3.fromRGB(245, 245, 255), k) end
	if base.stars then out.stars = base.stars + (P.stars - base.stars) * k end
	if base.cloudColor then out.cloudColor = base.cloudColor:Lerp(Color3.fromRGB(36, 40, 86):Lerp(tint, 0.25), k) end
	if base.envDiffuse then out.envDiffuse = auroraLerp(base.envDiffuse, 0.45, k) end
	return out
end

---------------------------------------------------------------------------
-- Loop principal
---------------------------------------------------------------------------
local current = nil
local blend = 0
local fromState, regionState = nil, nil
local sakuraState = nil
local SAKURA_TITLE = { displayName = "Floresta Sakura", subtitle = "Mundo I — O Bosque das Memorias" }
local leaving = false
local checkAcc = 0

RunService.RenderStepped:Connect(function(dt)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	if Lighting:GetAttribute("UltimateSpace") then
		-- ULTIMATE no espaco: luz, ceu e titulo das regioes ficam pausados (o FXUltimate controla a cena)
		return
	end
	checkAcc += dt
	if checkAcc > 0.4 then
		checkAcc = 0
		local r = WorldRegions.regionAt(root.Position)
		if r ~= current then
			if r then
				if not current then
					-- saindo da floresta: guarda o estado da Floresta Sakura para a volta
					if not sakuraState or not leaving then
						sakuraState = snapshot()
					end
					fromState = if leaving then snapshot() else sakuraState
				else
					-- regiao -> regiao vizinha (mundo continuo): parte da luz atual, sem voltar a floresta
					stopRegionAudio()
					fromState = snapshot()
				end
				regionState = r.lighting
				current = r
				leaving = false
				blend = 0
				player:SetAttribute("ClientRegion", r.id)
				showTitle(r)
				setRegionSky(r)
				startRegionAudio(r)
			else
				-- de volta a Floresta Sakura: mistura da luz atual para o estado da floresta
				leaving = true
				current = nil
				regionState = snapshot()
				fromState = sakuraState or fromState
				blend = 1
				player:SetAttribute("ClientRegion", nil)
				setRegionSky(nil)
				stopRegionAudio()
				showTitle(SAKURA_TITLE)
			end
		end
	end

	if current or leaving then
		if current then
			blend = math.min(1, blend + dt / 2.5)
		else
			blend = math.max(0, blend - dt / 2.5)
		end
		if fromState and regionState then
			local t = blend * blend * (3 - 2 * blend)
			local target = regionState
			local qa = Lighting:GetAttribute("QA_Overrides")
			if qa then
				-- ajuste fino ao vivo no Studio (atributos QA_<chave> no Lighting)
				target = table.clone(regionState)
				for k, v in pairs(Lighting:GetAttributes()) do
					if k:sub(1, 3) == "QA_" then
						target[k:sub(4)] = v
					end
				end
			end
			local ai = tonumber(ReplicatedStorage:GetAttribute("AuroraEventIntensity")) or 0
			if current and ai > 0.001 then
				target = auroraBlend(target, current.id, ai)
			end
			apply(fromState, target, t)
		end
		if leaving and blend <= 0 then
			leaving = false
			fromState = nil
		end
	end

	local fxKind = current and (current.airFx or current.id)
	skyMotes.Enabled = fxKind == "Sky"
	if fxKind == "Sky" then
		local cam = Workspace.CurrentCamera
		airAnchor.CFrame = CFrame.new((if cam then cam.CFrame.Position:Lerp(root.Position, 0.5) else root.Position) + Vector3.new(0, 6, 0))
		skyMotes.Rate = if lowQuality() then 4 else 10
		if os.clock() - (spinners.scan or 0) > 3 then
			spinners.scan = os.clock()
			spinners.list = {}
			for _, d in ipairs(CollectionService:GetTagged("Spin")) do
				if d:IsA("BasePart") then
					table.insert(spinners.list, d)
				end
			end
		end
		for _, p in ipairs(spinners.list or {}) do
			p.CFrame = CFrame.new(p.Position) * CFrame.Angles(0, p:GetAttribute("Spin") * dt, 0) * (p.CFrame - p.Position)
		end
		stepLava(dt, root)
	end
	local inLava = fxKind == "Lava" or fxKind == "Inferno"
	embersAir.Enabled = inLava
	ashAir.Enabled = inLava
	if inLava and embersAir:GetAttribute("Kind") ~= fxKind then
		embersAir:SetAttribute("Kind", fxKind)
		embersAir.Color = if fxKind == "Inferno"
			then ColorSequence.new(Color3.fromRGB(255, 120, 120), Color3.fromRGB(170, 50, 255))
			else ColorSequence.new(Color3.fromRGB(255, 214, 150), Color3.fromRGB(255, 90, 30))
	end
	if inLava then
		local low = lowQuality()
		embersAir.Rate = if low then 7 else 16
		ashAir.Rate = if low then 8 else 22
		local cam = Workspace.CurrentCamera
		local focus = if cam then cam.CFrame.Position:Lerp(root.Position, 0.5) else root.Position
		airAnchor.CFrame = CFrame.new(focus + Vector3.new(0, 6, 0))
		stepLava(dt, root)
	end
	stepAudio(root)
	stepFires(root, current)
end)
