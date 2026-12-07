-- Voo das evolucoes aladas (Evo4 em diante): G / botao VOAR liga e desliga; Espaco/▲ sobe, C/▼ desce.
-- O servidor decide quem pode voar (energia, tempo, altitude, regiao liberada); aqui so aplicamos o movimento.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local Evolutions = require(ReplicatedStorage:WaitForChild("Evolutions"))
local remotes = ReplicatedStorage:WaitForChild("EvoRemotes", 60)
local FlyRequest = remotes and remotes:WaitForChild("FlyRequest", 30)
if not FlyRequest then
	return
end

local FLY_SPEED = 36
local VERT_SPEED = 22
local vertical = 0 -- -1 desce, 0 paira, 1 sobe
local holdUp, holdDown = false, false
local lv, att = nil, nil

local function currentEvo()
	return Evolutions.LIST[player:GetAttribute("Evo") or 0]
end

local function canFly()
	local ev = currentEvo()
	return ev ~= nil and ev.fly ~= nil
end

local lastReq = 0
local function request(want)
	local now = os.clock()
	if now - lastReq < 0.2 then
		return
	end
	lastReq = now
	FlyRequest:FireServer(want)
end

local function toggle()
	if player:GetAttribute("Flying") == true then
		request(false)
	elseif canFly() then
		request(true)
	end
end

---------------------------------------------------------------------------
-- botoes mobile (acima dos botoes de combate)
---------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "EvoFlightGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 4
gui.Parent = player:WaitForChild("PlayerGui")

local holder = Instance.new("Frame")
holder.Name = "FlyControls"
holder.Size = UDim2.fromOffset(200, 60)
holder.Position = UDim2.new(1, -214, 1, -262)
holder.BackgroundTransparency = 1
holder.Visible = false
holder.Parent = gui

local function btn(name, text, x, w, col)
	local b = Instance.new("TextButton")
	b.Name = name
	b.Size = UDim2.fromOffset(w, 52)
	b.Position = UDim2.fromOffset(x, 4)
	b.BackgroundColor3 = col
	b.BackgroundTransparency = 0.2
	b.Text = text
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	b.TextColor3 = Color3.fromRGB(255, 248, 236)
	b.AutoButtonColor = true
	b.Parent = holder
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = b
	local s = Instance.new("UIStroke")
	s.Color = Color3.fromRGB(255, 226, 170)
	s.Thickness = 1.4
	s.Parent = b
	return b
end
local flyBtn = btn("FlyBtn", "VOAR\n[G]", 0, 72, Color3.fromRGB(70, 104, 168))
local upBtn = btn("UpBtn", "▲", 80, 52, Color3.fromRGB(60, 120, 120))
local downBtn = btn("DownBtn", "▼", 138, 52, Color3.fromRGB(60, 80, 120))
flyBtn.Activated:Connect(toggle)
for _, pair in ipairs({ { upBtn, true }, { downBtn, false } }) do
	local b, isUp = pair[1], pair[2]
	b.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			if isUp then
				holdUp = true
			else
				holdDown = true
			end
		end
	end)
	b.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			if isUp then
				holdUp = false
			else
				holdDown = false
			end
		end
	end)
end

local reasonLbl = Instance.new("TextLabel")
reasonLbl.Size = UDim2.fromOffset(200, 18)
reasonLbl.Position = UDim2.fromOffset(0, -16)
reasonLbl.BackgroundTransparency = 1
reasonLbl.Font = Enum.Font.GothamBold
reasonLbl.TextSize = 12
reasonLbl.TextColor3 = Color3.fromRGB(255, 220, 190)
reasonLbl.TextStrokeTransparency = 0.4
reasonLbl.Text = ""
reasonLbl.Parent = holder

local REASONS = { energia = "Sem energia", tempo = "Tempo de voo esgotado", limite = "Regiao ainda nao liberada", morte = "", forma = "", manual = "" }

local function refreshButtons()
	local fl = player:GetAttribute("Flying") == true
	holder.Visible = canFly() or fl
	flyBtn.Text = if fl then "POUSAR\n[G]" else "VOAR\n[G]"
	upBtn.Visible = fl
	downBtn.Visible = fl
end

---------------------------------------------------------------------------
-- teclado
---------------------------------------------------------------------------
UserInputService.InputBegan:Connect(function(input, gp)
	if gp then
		return
	end
	if input.KeyCode == Enum.KeyCode.G then
		toggle()
	elseif input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
		holdUp = true
	elseif input.KeyCode == Enum.KeyCode.C or input.KeyCode == Enum.KeyCode.ButtonB then
		holdDown = true
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
		holdUp = false
	elseif input.KeyCode == Enum.KeyCode.C or input.KeyCode == Enum.KeyCode.ButtonB then
		holdDown = false
	end
end)

---------------------------------------------------------------------------
-- movimento enquanto voa
---------------------------------------------------------------------------
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function stopForce()
	if lv then
		lv:Destroy()
		lv = nil
	end
	if att then
		att:Destroy()
		att = nil
	end
end

RunService.Heartbeat:Connect(function(dt)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local flying = player:GetAttribute("Flying") == true and root ~= nil and hum ~= nil and hum.Health > 0
	if not flying then
		stopForce()
		return
	end
	if not lv or lv.Parent ~= root then
		stopForce()
		att = Instance.new("Attachment")
		att.Name = "EvoFlyAtt"
		att.Parent = root
		lv = Instance.new("LinearVelocity")
		lv.Name = "EvoFly"
		lv.Attachment0 = att
		lv.RelativeTo = Enum.ActuatorRelativeTo.World
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
		lv.MaxForce = root.AssemblyMass * 900
		lv.Parent = root
	end
	vertical = (if holdUp then 1 else 0) - (if holdDown then 1 else 0)
	local move = hum.MoveDirection
	local vy = vertical * VERT_SPEED
	-- teto local (o servidor tambem corrige): acima do limite, desce suave
	local ev = currentEvo()
	if ev and ev.fly then
		rayParams.FilterDescendantsInstances = { char }
		local hit = Workspace:Raycast(root.Position, Vector3.new(0, -(ev.fly.maxAlt + 60), 0), rayParams)
		local alt = if hit then root.Position.Y - hit.Position.Y else ev.fly.maxAlt + 60
		if alt > ev.fly.maxAlt then
			vy = math.min(vy, -(alt - ev.fly.maxAlt) * 2 - 2)
		elseif alt > ev.fly.maxAlt - 3 and vy > 0 then
			vy = vy * 0.3
		end
	end
	-- leve flutuacao quando parado
	if vertical == 0 and move.Magnitude < 0.1 then
		vy += math.sin(os.clock() * 2) * 0.8
	end
	lv.VectorVelocity = Vector3.new(move.X * FLY_SPEED, vy, move.Z * FLY_SPEED)
end)

player:GetAttributeChangedSignal("Flying"):Connect(function()
	refreshButtons()
	if player:GetAttribute("Flying") ~= true then
		holdUp, holdDown = false, false
		local r = REASONS[player:GetAttribute("FlyStopReason") or ""] or ""
		reasonLbl.Text = r
		if r ~= "" then
			task.delay(2.5, function()
				if reasonLbl.Text == r then
					reasonLbl.Text = ""
				end
			end)
		end
	else
		reasonLbl.Text = ""
	end
end)
player:GetAttributeChangedSignal("FlyStopReason"):Connect(function()
	local r = REASONS[player:GetAttribute("FlyStopReason") or ""]
	if r and r ~= "" and player:GetAttribute("Flying") ~= true then
		reasonLbl.Text = r
	end
end)
player:GetAttributeChangedSignal("Evo"):Connect(refreshButtons)
player.CharacterAdded:Connect(function()
	stopForce()
	holdUp, holdDown = false, false
	refreshButtons()
end)
refreshButtons()
