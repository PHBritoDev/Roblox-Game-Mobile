-- Sistema de Audio & Musica Dinamica (7 estados musicais, SoundGroups separados, crossfade suave e controle de volume).
-- Utiliza exclusivamente audios gratuitos verificados da Roblox Creator Store (APMOfficial, DistrokidOfficial, ProSoundEffects).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local localPlayer = Players.LocalPlayer
local CombatConfig = require(ReplicatedStorage:WaitForChild("CombatConfig"))
local remotes = ReplicatedStorage:WaitForChild("RPGRemotes", 20)
local AudioStateEvent = remotes:WaitForChild("AudioStateEvent")
local CombatVFXEvent = remotes:WaitForChild("CombatVFXEvent")

-- Organizacao em SoundGroups separados (Musica, SFX de Combate, Ambiencia, UI)
local function ensureGroup(name, vol)
	local g = SoundService:FindFirstChild(name)
	if not g then
		g = Instance.new("SoundGroup")
		g.Name = name
		g.Parent = SoundService
	end
	g.Volume = vol
	return g
end

local musicGroup = ensureGroup("SakuraMusicGroup", 0.45)
local sfxGroup = ensureGroup("SakuraCombatSFXGroup", 0.65)
local ambientGroup = ensureGroup("SakuraAmbientGroup", 0.30)

local audioFolder = SoundService:FindFirstChild("SakuraDynamicAudio")
if audioFolder then
	audioFolder:Destroy()
end
audioFolder = Instance.new("Folder")
audioFolder.Name = "SakuraDynamicAudio"
audioFolder.Parent = SoundService

-- Faixas musicais para os 7 estados (crossfade musical sem cortes bruscos)
local musicTracks = {}
for stateName, assetId in pairs(CombatConfig.AUDIO.Music) do
	local s = Instance.new("Sound")
	s.Name = "Music_" .. stateName
	s.SoundId = assetId
	s.Looped = (stateName ~= "Victory")
	s.Volume = 0
	s.SoundGroup = musicGroup
	s.Parent = audioFolder
	musicTracks[stateName] = s
end

-- Ambiencia continua da floresta
local birdsAmbient = Instance.new("Sound")
birdsAmbient.Name = "AmbientForestBirds"
birdsAmbient.SoundId = CombatConfig.AUDIO.Ambient.ForestBirds
birdsAmbient.Looped = true
birdsAmbient.Volume = 0.28
birdsAmbient.SoundGroup = ambientGroup
birdsAmbient.Parent = audioFolder

-- Pool reutilizavel de SFX de combate com variacao de pitch para nunca soar repetitivo
local sfxCache = {}
for key, assetId in pairs(CombatConfig.AUDIO.SFX) do
	local s = Instance.new("Sound")
	s.Name = "SFX_" .. key
	s.SoundId = assetId
	s.Volume = 0.55
	s.SoundGroup = sfxGroup
	s.Parent = audioFolder
	sfxCache[key] = s
end

local function playSFX(key, vol, pitchMin, pitchMax)
	local tmpl = sfxCache[key]
	if not tmpl then
		return
	end
	local clone = tmpl:Clone()
	clone.Volume = vol or 0.55
	clone.PlaybackSpeed = (pitchMin or 0.92) + math.random() * ((pitchMax or 1.08) - (pitchMin or 0.92))
	clone.Parent = audioFolder
	pcall(function()
		clone:Play()
	end)
	clone.Ended:Connect(function()
		if clone and clone.Parent then clone:Destroy() end
	end)
	task.delay(3.5, function()
		if clone and clone.Parent then clone:Destroy() end
	end)
end

local currentState = ""
local function transitionMusic(targetState)
	if not musicTracks[targetState] or currentState == targetState then
		return
	end
	currentState = targetState
	localPlayer:SetAttribute("DynamicMusicState", targetState)

	for stateName, track in pairs(musicTracks) do
		if stateName == targetState then
			if not track.IsPlaying then
				pcall(function() track:Play() end)
			end
			local regionQuiet = localPlayer:GetAttribute("ClientRegion") ~= nil and (targetState == "Exploration" or targetState == "Alert")
			TweenService:Create(track, TweenInfo.new(1.8, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Volume = if regionQuiet then 0 else 0.65 }):Play()
		else
			if track.Volume > 0.01 then
				local tw = TweenService:Create(track, TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.In), { Volume = 0 })
				tw:Play()
				tw.Completed:Connect(function()
					if currentState ~= stateName and track.IsPlaying then
						track:Stop()
					end
				end)
			end
		end
	end
	-- Reduz suavemente a ambiencia durante combates de Boss para priorizar clareza da mixagem
	local ambTarget = if targetState == "Exploration" then 0.30 elseif targetState == "Alert" then 0.22 else 0.10
	if localPlayer:GetAttribute("ClientRegion") then
		ambTarget = 0
	end
	TweenService:Create(birdsAmbient, TweenInfo.new(1.5), { Volume = ambTarget }):Play()
end

AudioStateEvent.OnClientEvent:Connect(function(newState)
	transitionMusic(newState)
end)

-- Sincronizacao de SFX de impacto, dash, corte, aterrissagem e boss com o ritmo do combate
CombatVFXEvent.OnClientEvent:Connect(function(kind, _, _, arg1, arg2)
	if kind == "PlayerDash" or kind == "PerfectDodge" then
		playSFX("Dash", 0.54, 1.05, 1.25)
	elseif kind == "PlayerSlash" then
		local combo = tonumber(arg1) or 1
		local pitchBoost = (combo - 1) * 0.08
		playSFX("Swing", if combo == 4 then 0.60 else 0.46, 0.94 + pitchBoost, 1.08 + pitchBoost)
	elseif kind == "PlayerSpecial" or kind == "BossPhase2" or kind == "BossTriBladeSlash" or kind == "BossAirStrike" then
		playSFX("HeavyImpact", 0.72, 0.85, 1.02)
	elseif kind == "HitImpact" then
		local isCrit = arg2 == true
		playSFX(if isCrit then "HeavyImpact" else "Hit", if isCrit then 0.65 else 0.48, 0.92, 1.12)
	elseif kind == "MiniBossDualScythe" or kind == "MiniBossTailWhip" or kind == "EnemySlash" or kind == "EnemyWeakSlash" or kind == "EnemyStrongSlash" then
		playSFX("Swing", 0.50, 0.75, 0.98)
	end
end)

local localVfxBind = ReplicatedStorage:FindFirstChild("LocalVFXSignal")
if not localVfxBind then
	localVfxBind = Instance.new("BindableEvent")
	localVfxBind.Name = "LocalVFXSignal"
	localVfxBind.Parent = ReplicatedStorage
end
if localVfxBind:IsA("BindableEvent") then
	localVfxBind.Event:Connect(function(kind)
		if kind == "PlayerLand" then
			playSFX("WoodLand", 0.36, 0.92, 1.10)
		elseif kind == "DoubleJump" then
			playSFX("Dash", 0.38, 1.15, 1.32)
		end
	end)
end

-- Botao discreto de controle de volume/mudo no topo direito (acessivel no celular e PC)
local muted = false
task.spawn(function()
	local pg = localPlayer:WaitForChild("PlayerGui", 15)
	local hud = pg and pg:WaitForChild("SakuraRPGHud", 15)
	if not hud then
		return
	end
	local volBtn = Instance.new("TextButton")
	volBtn.Name = "AudioToggleBtn"
	volBtn.Size = UDim2.fromOffset(104, 34)
	volBtn.Position = UDim2.new(1, -120, 0, 52)
	volBtn.BackgroundColor3 = Color3.fromRGB(28, 18, 42)
	volBtn.BackgroundTransparency = 0.2
	volBtn.Font = Enum.Font.GothamBold
	volBtn.TextSize = 12
	volBtn.TextColor3 = Color3.fromRGB(246, 224, 255)
	volBtn.Text = "Audio: ON"
	volBtn.Parent = hud
volBtn.Visible=false
	Instance.new("UICorner", volBtn).CornerRadius = UDim.new(0, 10)
	local function switchAudio()
		muted = not muted
		musicGroup.Volume = if muted then 0 else 0.45
		sfxGroup.Volume = if muted then 0 else 0.65
		ambientGroup.Volume = if muted then 0 else 0.30
 volBtn.Text=if muted then "Audio: OFF" else "Audio: ON"
 hud.Parent:SetAttribute("SemAudio",muted)
end
hud.Parent:GetAttributeChangedSignal("TrocarAudio"):Connect(switchAudio)
end)

-- Inicia exploracao calma assim que a floresta fica Ready
task.spawn(function()
	local deadline = time() + 60
	while ReplicatedStorage:GetAttribute("ForestState") ~= "Ready" and time() < deadline do
		task.wait(0.25)
	end
	pcall(function() birdsAmbient:Play() end)
	transitionMusic("Exploration")
end)

-- V42: ao entrar/sair de outra regiao, a trilha e a ambiencia da Sakura cedem lugar a mixagem regional
localPlayer:GetAttributeChangedSignal("ClientRegion"):Connect(function()
	local st = currentState
	if st then
		currentState = nil
		transitionMusic(st)
	end
end)
