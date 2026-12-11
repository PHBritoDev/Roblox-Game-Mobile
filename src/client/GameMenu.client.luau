-- v43: menu do jogo (Teleporte, Configuracoes, botao de admin das auroras) + gerente de qualidade
-- grafica e mixer de audio. Tudo que muda o mundo passa por RemoteFunctions validadas no servidor:
-- o cliente so envia o NOME do destino / a acao; nunca posicoes nem estado global.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("GameRemotes", 60)
local teleportFn = remotes and remotes:WaitForChild("Teleport", 60)
local settingsFn = remotes and remotes:WaitForChild("Settings", 60)
local adminFn = remotes and remotes:WaitForChild("AdminAurora", 60)

---------------------------------------------------------------------------
-- Estado das configuracoes
---------------------------------------------------------------------------
local settings = { quality = "Auto", vol = { Geral = 1, Musica = 0.8, Efeitos = 1, Ambiente = 0.9, Interface = 0.9 } }
local QUALITY_LEVEL = { Max = 3, Med = 2, Low = 1 }
local QUALITY_LABEL = { Auto = "Auto", Max = "Maximo", Med = "Medio", Low = "Baixo" }
local LEVEL_LABEL = { [3] = "Maximo", [2] = "Medio", [1] = "Baixo" }

---------------------------------------------------------------------------
-- Mixer: Geral > Musica / Efeitos / Ambiente / Interface (SoundGroups aninhados)
---------------------------------------------------------------------------
local function ensureGroup(name, parent)
	local g = parent:FindFirstChild(name)
	if not g then
		g = Instance.new("SoundGroup")
		g.Name = name
		g.Parent = parent
	end
	return g
end
local mixGeral = ensureGroup("Mix_Geral", SoundService)
local mix = {
	Musica = ensureGroup("Mix_Musica", mixGeral),
	Efeitos = ensureGroup("Mix_Efeitos", mixGeral),
	Ambiente = ensureGroup("Mix_Ambiente", mixGeral),
	Interface = ensureGroup("Mix_Interface", mixGeral),
}
local GROUP_ROUTE = {
	SakuraMusicGroup = "Musica",
	RegionMusicGroup = "Musica",
	SakuraCombatSFXGroup = "Efeitos",
	SakuraAmbientGroup = "Ambiente",
	RegionAmbientGroup = "Ambiente",
}
local function routeGroup(g)
	if g:IsA("SoundGroup") and GROUP_ROUTE[g.Name] then
		local target = mix[GROUP_ROUTE[g.Name]]
		if g.Parent ~= target then
			task.defer(function()
				g.Parent = target
			end)
		end
	end
end
for _, g in ipairs(SoundService:GetChildren()) do
	routeGroup(g)
end
SoundService.ChildAdded:Connect(routeGroup)

-- sons soltos (sem grupo) viram Efeitos; os da interface (PlayerGui) viram Interface
local function routeSound(s, fallback)
	if s:IsA("Sound") and not s.SoundGroup then
		s.SoundGroup = mix[fallback]
	end
end
Workspace.DescendantAdded:Connect(function(d)
	if d.ClassName == "Sound" then
		task.defer(routeSound, d, "Efeitos")
	end
end)
SoundService.DescendantAdded:Connect(function(d)
	if d.ClassName == "Sound" then
		task.defer(routeSound, d, "Efeitos")
	end
end)
local playerGui = player:WaitForChild("PlayerGui")
playerGui.DescendantAdded:Connect(function(d)
	if d.ClassName == "Sound" then
		task.defer(routeSound, d, "Interface")
	end
end)
for _, d in ipairs(Workspace:GetDescendants()) do
	if d.ClassName == "Sound" then
		routeSound(d, "Efeitos")
	end
end

local function applyAudio()
	mixGeral.Volume = settings.vol.Geral
	for k, g in pairs(mix) do
		g.Volume = settings.vol[k] or 1
	end
end

---------------------------------------------------------------------------
-- Qualidade grafica: controla SO os extras do jogo (particulas, camadas de VFX, pos-processo,
-- luzes decorativas). Nunca altera a qualidade de renderizacao do proprio Roblox.
---------------------------------------------------------------------------
local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local autoLevel = if isTouch then 2 else 3
pcall(function()
	local q = UserSettings().GameSettings.SavedQualityLevel.Value
	if q > 0 and q <= 3 then
		autoLevel = 1
	end
end)
local autoCap = autoLevel
local currentLevel = nil

local PARTICLE_MULT = { [3] = 1, [2] = 0.6, [1] = 0.3 }
local postBase = {}

local function scaleEmitter(e, level)
	local base = e:GetAttribute("BaseRate")
	if base == nil then
		base = e.Rate
		e:SetAttribute("BaseRate", base)
	end
	e.Rate = base * PARTICLE_MULT[level]
end

local function scaleLight(l, level)
	if l:GetAttribute("DecorLight") then
		-- luzes decorativas: metade some no Baixo (deterministico pela posicao, sem piscar)
		local p = l.Parent
		local pos = p and p:IsA("BasePart") and p.Position or Vector3.zero
		local keep = level >= 2 or (math.floor(pos.X / 7 + pos.Z / 11) % 2 == 0)
		l.Enabled = keep
	end
end

local regionsFolder = nil
local function applyQuality(level)
	if currentLevel == level then
		return
	end
	currentLevel = level
	player:SetAttribute("GfxLevel", level)
	-- pos-processamento
	for _, fx in ipairs(Lighting:GetChildren()) do
		if fx:IsA("SunRaysEffect") or fx:IsA("DepthOfFieldEffect") or fx:IsA("BloomEffect") then
			if postBase[fx] == nil then
				postBase[fx] = fx.Enabled
			end
			local on = postBase[fx]
			if fx:IsA("DepthOfFieldEffect") then
				on = on and level >= 3
			elseif fx:IsA("SunRaysEffect") then
				on = on and level >= 2
			end
			fx.Enabled = on
		end
	end
	regionsFolder = regionsFolder or Workspace:FindFirstChild("DreamcoreRegions")
	if regionsFolder then
		local n = 0
		for _, d in ipairs(regionsFolder:GetDescendants()) do
			if d:IsA("ParticleEmitter") then
				scaleEmitter(d, level)
			elseif d:IsA("PointLight") then
				scaleLight(d, level)
			end
			n += 1
			if n % 3000 == 0 then
				task.wait()
			end
		end
	end
end

task.spawn(function()
	local f = Workspace:WaitForChild("DreamcoreRegions", 120)
	if not f then
		return
	end
	regionsFolder = f
	f.DescendantAdded:Connect(function(d)
		if not currentLevel then
			return
		end
		if d:IsA("ParticleEmitter") then
			scaleEmitter(d, currentLevel)
		elseif d:IsA("PointLight") then
			scaleLight(d, currentLevel)
		end
	end)
end)

-- aviso pequeno no canto
local gui = Instance.new("ScreenGui")
gui.Name = "GameMenu"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 25
gui.Parent = playerGui

local toast = Instance.new("TextLabel")
toast.AnchorPoint = Vector2.new(1, 1)
toast.Position = UDim2.new(1, -16, 1, -210)
toast.Size = UDim2.fromOffset(300, 28)
toast.BackgroundColor3 = Color3.fromRGB(24, 16, 36)
toast.BackgroundTransparency = 1
toast.TextTransparency = 1
toast.Font = Enum.Font.GothamMedium
toast.TextSize = 13
toast.TextColor3 = Color3.fromRGB(246, 230, 255)
toast.Parent = gui
Instance.new("UICorner", toast).CornerRadius = UDim.new(0, 8)
local function showToast(text)
	toast.Text = text
	toast.BackgroundTransparency = 0.25
	toast.TextTransparency = 0
	task.delay(3.2, function()
		if toast.Text == text then
			TweenService:Create(toast, TweenInfo.new(0.8), { BackgroundTransparency = 1, TextTransparency = 1 }):Play()
		end
	end)
end

local function resolveLevel()
	if settings.quality == "Auto" then
		return autoLevel
	end
	return QUALITY_LEVEL[settings.quality] or 3
end

-- Auto adaptativo: so desce com queda sustentada e so sobe com folga longa (histerese)
task.spawn(function()
	local frames, total = 0, 0
	local badWindows, goodWindows = 0, 0
	local lastChange = os.clock()
	RunService.RenderStepped:Connect(function(dt)
		frames += 1
		total += dt
	end)
	while true do
		task.wait(4)
		if frames > 0 and settings.quality == "Auto" and not player:GetAttribute("Travelling") then
			local fps = frames / total
			if fps < 26 then
				badWindows += 1
				goodWindows = 0
			elseif fps > 52 then
				goodWindows += 1
				badWindows = 0
			else
				badWindows, goodWindows = 0, 0
			end
			if badWindows >= 2 and autoLevel > 1 and os.clock() - lastChange > 10 then
				autoLevel -= 1
				badWindows = 0
				lastChange = os.clock()
				applyQuality(autoLevel)
				showToast("Qualidade ajustada automaticamente: " .. LEVEL_LABEL[autoLevel])
			elseif goodWindows >= 8 and autoLevel < autoCap and os.clock() - lastChange > 60 then
				autoLevel += 1
				goodWindows = 0
				lastChange = os.clock()
				applyQuality(autoLevel)
				showToast("Qualidade ajustada automaticamente: " .. LEVEL_LABEL[autoLevel])
			end
		end
		frames, total = 0, 0
	end
end)

---------------------------------------------------------------------------
-- Interface
---------------------------------------------------------------------------
local THEME = {
	bg = Color3.fromRGB(28, 18, 42),
	panel = Color3.fromRGB(22, 14, 34),
	stroke = Color3.fromRGB(242, 166, 224),
	text = Color3.fromRGB(246, 224, 255),
	accent = Color3.fromRGB(255, 170, 220),
	on = Color3.fromRGB(120, 210, 170),
}

local clickSound = Instance.new("Sound")
clickSound.SoundId = "rbxassetid://9120703601"
clickSound.Volume = 0.25
clickSound.PlaybackSpeed = 1.6
clickSound.Parent = gui
clickSound.SoundGroup = mix.Interface

local function corner(o, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 10)
	c.Parent = o
end
local function stroke(o)
	local s = Instance.new("UIStroke")
	s.Color = THEME.stroke
	s.Transparency = 0.45
	s.Thickness = 1.3
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = o
end
local function button(parent, text, size, pos)
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = pos or UDim2.new()
	b.BackgroundColor3 = THEME.bg
	b.BackgroundTransparency = 0.2
	b.Font = Enum.Font.GothamBold
	b.TextSize = 13
	b.TextColor3 = THEME.text
	b.Text = text
	b.AutoButtonColor = true
	b.Selectable = true
	b.Parent = parent
	corner(b)
	stroke(b)
	b.Activated:Connect(function()
		clickSound:Play()
	end)
	return b
end

-- coluna de botoes no canto superior direito (abaixo do botao de audio existente)
local column = Instance.new("Frame")
column.Name = "MenuColumn"
column.AnchorPoint = Vector2.new(1, 0)
column.Position = UDim2.new(1, -16, 0, 94)
column.Size = UDim2.fromOffset(104, 130)
column.BackgroundTransparency = 1
column.Parent = gui
local list = Instance.new("UIListLayout")
list.Padding = UDim.new(0, 6)
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Parent = column

local tpBtn = button(column, "Teleporte", UDim2.fromOffset(104, 34))
tpBtn.LayoutOrder = 1
local cfgBtn = button(column, "Config", UDim2.fromOffset(104, 34))
cfgBtn.LayoutOrder = 2
local adminBtn = button(column, "Auroras", UDim2.fromOffset(104, 34))
adminBtn.LayoutOrder = 3
adminBtn.Visible = false
adminBtn.TextSize = 11
local regenBtn = button(column, "Regen ∞: OFF", UDim2.fromOffset(104, 34))
regenBtn.LayoutOrder = 4
regenBtn.Visible = false
regenBtn.TextSize = 11
local nocdBtn = button(column, "Skill s/ intervalo: OFF", UDim2.fromOffset(104, 34))
nocdBtn.LayoutOrder = 5
nocdBtn.Visible = false
nocdBtn.TextSize = 9

local function panel(title, w, h)
	local p = Instance.new("Frame")
	p.AnchorPoint = Vector2.new(0.5, 0.5)
	p.Position = UDim2.fromScale(0.5, 0.5)
	p.Size = UDim2.fromOffset(w, h)
	p.BackgroundColor3 = THEME.panel
	p.BackgroundTransparency = 0.08
	p.Visible = false
	p.Parent = gui
	corner(p, 14)
	stroke(p)
	local sc = Instance.new("UISizeConstraint")
	sc.MaxSize = Vector2.new(w, h)
	sc.Parent = p
	local scale = Instance.new("UIScale")
	scale.Parent = p
	local function fit()
		local cam = Workspace.CurrentCamera
		local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
		scale.Scale = math.min(1, (vp.X - 24) / w, (vp.Y - 24) / h)
	end
	fit()
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	local t = Instance.new("TextLabel")
	t.Size = UDim2.new(1, -60, 0, 36)
	t.Position = UDim2.fromOffset(16, 8)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.Fondamento
	t.TextSize = 24
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextColor3 = THEME.accent
	t.Text = title
	t.Parent = p
	local close = button(p, "X", UDim2.fromOffset(34, 34), UDim2.new(1, -44, 0, 10))
	close.Activated:Connect(function()
		p.Visible = false
	end)
	return p
end

---------------------------------------------------------------------------
-- Teleporte
---------------------------------------------------------------------------
local tpPanel = panel("Teleporte", 340, 300)
local DESTS = {
	{ id = "Sakura", label = "Floresta Sakura", color = Color3.fromRGB(255, 170, 210) },
	{ id = "Lava", label = "Vulcao", color = Color3.fromRGB(255, 140, 70) },
	{ id = "Inferno", label = "Inferno", color = Color3.fromRGB(230, 60, 60) },
	{ id = "Sky", label = "Reino do Ceu", color = Color3.fromRGB(240, 226, 170) },
}
local tpMsg = Instance.new("TextLabel")
tpMsg.Size = UDim2.new(1, -32, 0, 22)
tpMsg.Position = UDim2.new(0, 16, 1, -32)
tpMsg.BackgroundTransparency = 1
tpMsg.Font = Enum.Font.GothamMedium
tpMsg.TextSize = 13
tpMsg.TextColor3 = THEME.text
tpMsg.Text = ""
tpMsg.Parent = tpPanel
local busyTp = false
for i, d in ipairs(DESTS) do
	local b = button(tpPanel, d.label, UDim2.new(1, -32, 0, 44), UDim2.fromOffset(16, 52 + (i - 1) * 52))
	b.TextSize = 16
	b.TextColor3 = d.color
	b.Activated:Connect(function()
		if busyTp or not teleportFn then
			return
		end
		busyTp = true
		tpMsg.Text = "Viajando..."
		local ok, res, err = pcall(function()
			return teleportFn:InvokeServer(d.id)
		end)
		if ok and res then
			tpMsg.Text = ""
			tpPanel.Visible = false
		else
			tpMsg.Text = "Nao foi possivel: " .. tostring(if ok then err else "erro de conexao")
		end
		task.wait(1)
		busyTp = false
	end)
end

---------------------------------------------------------------------------
-- Configuracoes
---------------------------------------------------------------------------
local cfgPanel = panel("Configuracoes", 420, 430)
local saveQueued = false
local function queueSave()
	if saveQueued or not settingsFn then
		return
	end
	saveQueued = true
	task.delay(1.5, function()
		saveQueued = false
		pcall(function()
			settingsFn:InvokeServer("Save", settings)
		end)
	end)
end

local qLabel = Instance.new("TextLabel")
qLabel.Size = UDim2.new(1, -32, 0, 20)
qLabel.Position = UDim2.fromOffset(16, 50)
qLabel.BackgroundTransparency = 1
qLabel.Font = Enum.Font.GothamBold
qLabel.TextSize = 14
qLabel.TextXAlignment = Enum.TextXAlignment.Left
qLabel.TextColor3 = THEME.text
qLabel.Text = "Graficos"
qLabel.Parent = cfgPanel
local qButtons = {}
local function refreshQuality()
	for key, b in pairs(qButtons) do
		local sel = settings.quality == key
		b.BackgroundColor3 = if sel then Color3.fromRGB(90, 50, 110) else THEME.bg
	end
	local lvl = resolveLevel()
	qLabel.Text = "Graficos  (atual: " .. LEVEL_LABEL[lvl] .. ")"
end
for i, key in ipairs({ "Auto", "Max", "Med", "Low" }) do
	local b = button(cfgPanel, QUALITY_LABEL[key], UDim2.fromOffset(88, 34), UDim2.fromOffset(16 + (i - 1) * 98, 76))
	qButtons[key] = b
	b.Activated:Connect(function()
		settings.quality = key
		applyQuality(resolveLevel())
		refreshQuality()
		queueSave()
	end)
end

local SLIDERS = { { "Geral", "Geral" }, { "Musica", "Musica" }, { "Efeitos", "Efeitos" }, { "Ambiente", "Ambiente" }, { "Interface", "Interface" } }
local sliderSetters = {}
for i, s in ipairs(SLIDERS) do
	local key = s[1]
	local y = 126 + (i - 1) * 56
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromOffset(120, 22)
	lbl.Position = UDim2.fromOffset(16, y)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamMedium
	lbl.TextSize = 13
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextColor3 = THEME.text
	lbl.Parent = cfgPanel
	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, -150, 0, 10)
	track.Position = UDim2.fromOffset(60, y + 30)
	track.BackgroundColor3 = Color3.fromRGB(60, 40, 76)
	track.Parent = cfgPanel
	corner(track, 5)
	local fillBar = Instance.new("Frame")
	fillBar.Size = UDim2.fromScale(0.5, 1)
	fillBar.BackgroundColor3 = THEME.accent
	fillBar.Parent = track
	corner(fillBar, 5)
	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Size = UDim2.fromOffset(22, 22)
	knob.Position = UDim2.fromScale(0.5, 0.5)
	knob.BackgroundColor3 = Color3.fromRGB(255, 236, 248)
	knob.Parent = track
	corner(knob, 11)
	local function set(v, save)
		v = math.clamp(math.floor(v * 20 + 0.5) / 20, 0, 1)
		settings.vol[key] = v
		fillBar.Size = UDim2.fromScale(v, 1)
		knob.Position = UDim2.fromScale(v, 0.5)
		lbl.Text = s[2] .. "  " .. math.floor(v * 100 + 0.5) .. "%"
		applyAudio()
		if save then
			queueSave()
		end
	end
	sliderSetters[key] = set
	-- botoes -/+ (gamepad/teclado e toque preciso)
	local minus = button(cfgPanel, "-", UDim2.fromOffset(34, 30), UDim2.fromOffset(16, y + 20))
	local plus = button(cfgPanel, "+", UDim2.new(0, 34, 0, 30), UDim2.new(1, -82, 0, y + 20))
	minus.Activated:Connect(function()
		set(settings.vol[key] - 0.1, true)
	end)
	plus.Activated:Connect(function()
		set(settings.vol[key] + 0.1, true)
	end)
	-- arrastar (mouse e toque)
	local dragging = false
	local function fromInput(input)
		local x = (input.Position.X - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X)
		set(x, false)
	end
	local hit = Instance.new("TextButton")
	hit.Text = ""
	hit.BackgroundTransparency = 1
	hit.Size = UDim2.new(1, 0, 0, 34)
	hit.Position = UDim2.new(0, 0, 0.5, -17)
	hit.Selectable = false
	hit.Parent = track
	hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			fromInput(input)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			fromInput(input)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			queueSave()
		end
	end)
end

local function refreshAll()
	for k, set in pairs(sliderSetters) do
		set(settings.vol[k] or 1, false)
	end
	refreshQuality()
end

---------------------------------------------------------------------------
-- Admin: auroras (so aparece para quem o servidor marcou; a permissao e checada de novo no servidor)
---------------------------------------------------------------------------
local function refreshAdmin()
	adminBtn.Visible = player:GetAttribute("IsAdmin") == true and adminFn ~= nil
	regenBtn.Visible = adminBtn.Visible
	nocdBtn.Visible = adminBtn.Visible
	local nc = player:GetAttribute("AdminNoCooldown") == true
	nocdBtn.Text = if nc then "Skill s/ intervalo: ON" else "Skill s/ intervalo: OFF"
	nocdBtn.TextColor3 = if nc then THEME.on else THEME.text
	local rg = player:GetAttribute("AdminInfiniteRegen") == true
	regenBtn.Text = if rg then "Regen ∞: ON" else "Regen ∞: OFF"
	regenBtn.TextColor3 = if rg then THEME.on else THEME.text
	local st = ReplicatedStorage:GetAttribute("AuroraEventState") or "Idle"
	local on = st ~= "Idle" and st ~= "Fading"
	adminBtn.Text = if on then "Auroras: ON" else "Auroras: OFF"
	adminBtn.TextColor3 = if on then THEME.on else THEME.text
end
player:GetAttributeChangedSignal("IsAdmin"):Connect(refreshAdmin)
player:GetAttributeChangedSignal("AdminInfiniteRegen"):Connect(refreshAdmin)
player:GetAttributeChangedSignal("AdminNoCooldown"):Connect(refreshAdmin)
ReplicatedStorage:GetAttributeChangedSignal("AuroraEventState"):Connect(refreshAdmin)
refreshAdmin()
local adminBusy = false
adminBtn.Activated:Connect(function()
	if adminBusy or not adminFn then
		return
	end
	adminBusy = true
	adminBtn.Text = "..."
	local ok, res = pcall(function()
		return adminFn:InvokeServer("Toggle")
	end)
	if not ok or type(res) ~= "table" or not res.ok then
		showToast("Auroras: " .. tostring(ok and type(res) == "table" and res.err or "falhou"))
	else
		showToast(if res.on then "Evento de auroras: ATIVADO" else "Evento de auroras: encerrando")
	end
	refreshAdmin()
	task.wait(1.2)
	adminBusy = false
end)

-- Admin: regeneracao infinita (vida volta ao maximo mesmo tomando dano; validado no servidor)
local regenBusy = false
regenBtn.Activated:Connect(function()
	if regenBusy or not adminFn then
		return
	end
	regenBusy = true
	local ok, res = pcall(function()
		return adminFn:InvokeServer("ToggleRegen")
	end)
	if not ok or type(res) ~= "table" or not res.ok then
		showToast("Regeneração: " .. tostring(ok and type(res) == "table" and res.err or "falhou"))
	else
		showToast(if res.regen then "Regeneração infinita: ATIVADA" else "Regeneração infinita: desativada")
	end
	refreshAdmin()
	task.wait(0.6)
	regenBusy = false
end)

-- Admin: habilidades sem tempo de recarga (liga/desliga; validado no servidor)
local nocdBusy = false
nocdBtn.Activated:Connect(function()
	if nocdBusy or not adminFn then
		return
	end
	nocdBusy = true
	local ok, res = pcall(function()
		return adminFn:InvokeServer("ToggleNoCooldown")
	end)
	if not ok or type(res) ~= "table" or not res.ok then
		showToast("Skills: " .. tostring(ok and type(res) == "table" and res.err or "falhou"))
	else
		showToast(if res.nocd then "Skills sem intervalo: ATIVADO" else "Skills sem intervalo: desativado")
	end
	refreshAdmin()
	task.wait(0.6)
	nocdBusy = false
end)

tpBtn.Activated:Connect(function()
	cfgPanel.Visible = false
	tpPanel.Visible = not tpPanel.Visible
end)
cfgBtn.Activated:Connect(function()
	tpPanel.Visible = false
	cfgPanel.Visible = not cfgPanel.Visible
	refreshAll()
end)

---------------------------------------------------------------------------
-- Inicio: aplica padrao imediatamente, depois o que estiver salvo
---------------------------------------------------------------------------
applyAudio()
applyQuality(resolveLevel())
refreshAll()
task.spawn(function()
	if not settingsFn then
		return
	end
	local ok, data = pcall(function()
		return settingsFn:InvokeServer("Load")
	end)
	if ok and type(data) == "table" then
		if type(data.quality) == "string" and (data.quality == "Auto" or QUALITY_LEVEL[data.quality]) then
			settings.quality = data.quality
		end
		if type(data.vol) == "table" then
			for k in pairs(settings.vol) do
				if type(data.vol[k]) == "number" then
					settings.vol[k] = math.clamp(data.vol[k], 0, 1)
				end
			end
		end
		applyAudio()
		currentLevel = nil
		applyQuality(resolveLevel())
		refreshAll()
	end
end)
