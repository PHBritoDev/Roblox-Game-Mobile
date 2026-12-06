-- HUD do evento global Aurora Sakura: avisos com hierarquia (sem spam) + selo discreto com contagem.
-- Estado lido de atributos replicados, entao quem entra no meio do evento ve o estado correto.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("RPGRemotes", 30)
local announce = remotes and remotes:WaitForChild("AuroraAnnounce", 30)

local gui = Instance.new("ScreenGui")
gui.Name = "AuroraEventHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 20
gui.Parent = player:WaitForChild("PlayerGui")

local AURORA = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 84, 255)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 112, 206)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(96, 230, 214)),
})

-- Selo persistente (topo central, pequeno)
local pill = Instance.new("Frame")
pill.Name = "AuroraPill"
-- base central inferior: nao disputa espaco com o cartao de status, barra do chefe nem botoes de combate
pill.AnchorPoint = Vector2.new(0.5, 1)
pill.Position = UDim2.new(0.5, 0, 1, -14)
pill.Size = UDim2.fromOffset(330, 40)
pill.BackgroundColor3 = Color3.fromRGB(20, 12, 36)
pill.BackgroundTransparency = 0.22
pill.Visible = false
pill.Parent = gui
Instance.new("UICorner", pill).CornerRadius = UDim.new(1, 0)
local pillStroke = Instance.new("UIStroke")
pillStroke.Thickness = 1.6
pillStroke.Color = Color3.new(1, 1, 1)
pillStroke.Parent = pill
local pillGrad = Instance.new("UIGradient")
pillGrad.Color = AURORA
pillGrad.Parent = pillStroke
local pillText = Instance.new("TextLabel")
pillText.BackgroundTransparency = 1
pillText.Size = UDim2.fromScale(1, 1)
pillText.Font = Enum.Font.GothamBold
pillText.TextSize = 12
pillText.TextWrapped = true
pillText.LineHeight = 0.95
pillText.TextColor3 = Color3.fromRGB(246, 232, 255)
pillText.Parent = pill

-- Faixa de anuncio (aparece e some)
local banner = Instance.new("Frame")
banner.Name = "AuroraBanner"
banner.AnchorPoint = Vector2.new(0.5, 0.5)
banner.Position = UDim2.fromScale(0.5, 0.3)
banner.Size = UDim2.new(0.62, 0, 0, 92)
banner.BackgroundColor3 = Color3.fromRGB(14, 8, 28)
banner.BackgroundTransparency = 1
banner.Visible = false
banner.Parent = gui
local bannerSize = Instance.new("UISizeConstraint")
bannerSize.MaxSize = Vector2.new(620, 120)
bannerSize.MinSize = Vector2.new(300, 70)
bannerSize.Parent = banner
Instance.new("UICorner", banner).CornerRadius = UDim.new(0, 18)
local bannerGlow = Instance.new("UIStroke")
bannerGlow.Thickness = 2.2
bannerGlow.Color = Color3.new(1, 1, 1)
bannerGlow.Transparency = 1
bannerGlow.Parent = banner
local glowGrad = Instance.new("UIGradient")
glowGrad.Color = AURORA
glowGrad.Parent = bannerGlow
local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Position = UDim2.fromScale(0, 0.08)
title.Size = UDim2.fromScale(1, 0.5)
title.Font = Enum.Font.GothamBlack
title.TextScaled = true
title.TextColor3 = Color3.new(1, 1, 1)
title.TextTransparency = 1
title.Text = "AURORA SAKURA"
title.Parent = banner
local titleGrad = Instance.new("UIGradient")
titleGrad.Color = AURORA
titleGrad.Parent = title
local sub = Instance.new("TextLabel")
sub.BackgroundTransparency = 1
sub.Position = UDim2.fromScale(0.05, 0.58)
sub.Size = UDim2.fromScale(0.9, 0.34)
sub.Font = Enum.Font.GothamMedium
sub.TextScaled = true
sub.TextColor3 = Color3.fromRGB(236, 222, 255)
sub.TextTransparency = 1
sub.Parent = banner

local showing = 0
local function showBanner(subtitle, weight)
	showing += 1
	local token = showing
	banner.Visible = true
	sub.Text = subtitle
	local hold = 2.2 + weight * 1.2
	banner.Size = UDim2.new(0.5 + weight * 0.08, 0, 0, 70 + weight * 14)
	local tin = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(banner, tin, { BackgroundTransparency = 0.18 }):Play()
	TweenService:Create(bannerGlow, tin, { Transparency = 0 }):Play()
	TweenService:Create(title, tin, { TextTransparency = 0 }):Play()
	TweenService:Create(sub, tin, { TextTransparency = 0 }):Play()
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < hold + 0.9 and token == showing do
			glowGrad.Rotation = (os.clock() * 40) % 360
			titleGrad.Offset = Vector2.new(math.sin(os.clock() * 0.8) * 0.3, 0)
			task.wait()
		end
	end)
	task.delay(hold, function()
		if token ~= showing then return end
		local tout = TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(banner, tout, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(bannerGlow, tout, { Transparency = 1 }):Play()
		TweenService:Create(title, tout, { TextTransparency = 1 }):Play()
		TweenService:Create(sub, tout, { TextTransparency = 1 }):Play()
		task.delay(0.85, function()
			if token == showing then banner.Visible = false end
		end)
	end)
end

-- reforco real dos inimigos durante a aurora (lido do mesmo CombatConfig do servidor)
local EVT = require(ReplicatedStorage:WaitForChild("CombatConfig")).AURORA_EVENT
local function buffText()
	return string.format("(+%d%% vida, +%d%% dano, +%d%% velocidade)", math.floor((EVT.HealthMult - 1) * 100 + 0.5),
		math.floor((EVT.DamageMult - 1) * 100 + 0.5), math.floor((EVT.SpeedMult - 1) * 100 + 0.5))
end

local function fmt(sec)
	sec = math.max(0, math.floor(sec))
	return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
end

if announce then
	announce.OnClientEvent:Connect(function(kind, value)
		local mult = tonumber(ReplicatedStorage:GetAttribute("AuroraRewardMult")) or 2
		if kind == "Warning" then
			local secs = tonumber(value) or 0
			if secs >= 300 then
				showBanner(string.format("O ceu da floresta comeca a mudar... a aurora chega em %d minutos.", math.floor(secs / 60)), if secs >= 600 then 1 else 0)
			elseif secs >= 60 then
				showBanner("Falta 1 minuto. As petalas ja brilham no escuro.", 0)
			else
				showBanner(string.format("A aurora desperta em %d segundos!", secs), 1)
			end
		elseif kind == "Begin" then
			showBanner(string.format("A noite caiu! Inimigos mais fortes %s · Experiência %sx por 5 min.", buffText(), tostring(mult)), 2)
		elseif kind == "EndingSoon" then
			showBanner("A aurora esta se dissipando (1 min).", 0)
		elseif kind == "End" then
			showBanner("O amanhecer retorna a floresta.", 0)
		end
	end)
end

task.spawn(function()
	while true do
		local state = ReplicatedStorage:GetAttribute("AuroraEventState")
		local now = Workspace:GetServerTimeNow()
		local mult = tonumber(ReplicatedStorage:GetAttribute("AuroraRewardMult")) or 2
		if state == "Warning" then
			pill.Visible = true
			pillText.Text = string.format("Experiência %sx neste servidor em %s", tostring(mult),
				fmt((tonumber(ReplicatedStorage:GetAttribute("AuroraEventStartsAt")) or now) - now))
		elseif state == "Rising" or state == "Active" then
			pill.Visible = true
			pillText.Text = string.format("AURORA · Experiência %sx · %s\nInimigos mais fortes %s", tostring(mult),
				fmt((tonumber(ReplicatedStorage:GetAttribute("AuroraEventEndsAt")) or now) - now), buffText())
		else
			-- contagem permanente ate o proximo modo 2x deste servidor
			local nextAt = tonumber(ReplicatedStorage:GetAttribute("AuroraNextEventAt"))
			pill.Visible = nextAt ~= nil
			if nextAt then
				pillText.Text = string.format("Próxima Experiência %sx em %s", tostring(mult), fmt(nextAt - now))
			end
		end
		pillGrad.Rotation = (os.clock() * 30) % 360
		task.wait(0.5)
	end
end)
