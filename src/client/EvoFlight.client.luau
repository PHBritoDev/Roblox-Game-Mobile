-- Voo das evolucoes aladas (Evo4 em diante): G / botao VOAR liga e desliga; W segue a direcao da camera em 3D
-- (olhar para cima e subir, para baixo e descer); Espaco/▲ sobe, C/▼ desce.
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

local CombatConfig = require(ReplicatedStorage:WaitForChild("CombatConfig"))
local VERT_SPEED = 26
local refGroundY = nil -- ultimo chao visto abaixo (sobre o vazio o teto continua medido a partir dele)
local velS = Vector3.zero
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
local boost=Evolutions.AIR_BOOST
local boostEvent=ReplicatedStorage:WaitForChild("EvoAirBoost")
local boostBtn=btn("Impulso","IMPULSO  [X]",0,120,Color3.fromRGB(35,110,143))
boostBtn.Size=UDim2.fromOffset(120,36)
boostBtn.Position=UDim2.fromOffset(70,-40)
local ctx=Instance.new("InputContext")
ctx.Name="VooAlado"
ctx.Parent=gui
local action=Instance.new("InputAction")
action.Name="ImpulsoAereo"
action.Type=Enum.InputActionType.Bool
action.Parent=ctx
for _,key in {Enum.KeyCode.X,Enum.KeyCode.ButtonL3} do
 local binding=Instance.new("InputBinding")
 binding.KeyCode=key
 binding.Parent=action
end
local function impulse()
 if not UserInputService:GetFocusedTextBox() and player:GetAttribute("Flying") and Workspace:GetServerTimeNow()>=(player:GetAttribute("AirBoostReady") or 0) then boostEvent:FireServer() end
end
action.Pressed:Connect(impulse)
boostBtn.Activated:Connect(impulse)
local wasBoost=false
local brakeTime=0
local liftTime=0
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
	boostBtn.Visible=fl
	ctx.Enabled=fl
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
		if lv and root and hum and hum.Health>0 and lv.Parent==root and player:GetAttribute("FlyStopReason")=="manual" and hum.FloorMaterial==Enum.Material.Air and brakeTime<.38 then
			brakeTime+=dt
			local h=Workspace:Raycast(root.Position,Vector3.new(0,-15,0),rayParams)
			local y=if h then -math.clamp((h.Distance-hum.HipHeight)*1.8,3,13) else -17
			velS=velS:Lerp(Vector3.new(velS.X*.45,y,velS.Z*.45),1-math.exp(-dt*12))
			lv.VectorVelocity=velS
			return
		end
		wasBoost=false
		stopForce()
		velS = Vector3.zero
		return
	end
	brakeTime=0
	if not lv then
		liftTime=.34
		velS = root.AssemblyLinearVelocity
		refGroundY = nil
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
		lv.MaxForce = root.AssemblyMass * 6000 -- domina o controle de chao do Humanoid (sem isso o voo travava em ~28)
		lv.Parent = root
	end
	vertical = (if holdUp then 1 else 0) - (if holdDown then 1 else 0)
	local ev = currentEvo()
	-- velocidade: base de corrida do jogador x multiplicador da forma (TT4 +15%, TT6 +30%, TT7 +45%, TT8 +60%; nao acumula)
	local base = CombatConfig.PLAYER.RunSpeed + (tonumber(player:GetAttribute("Upgrade_Speed")) or 0) * CombatConfig.UPGRADES.Speed.bonusPerLevel
	local speed = base * (if ev and ev.fly and ev.fly.speed then ev.fly.speed else 1)
	-- direcao 3D pela camera: W vai para onde a camera olha (inclusive para cima/baixo); A/D e o analogico giram/deslocam
	local cam = Workspace.CurrentCamera
	local move = hum.MoveDirection
	local dir = Vector3.zero
	if cam and move.Magnitude > 0.05 then
		local look = cam.CFrame.LookVector
		local flatLook = Vector3.new(look.X, 0, look.Z)
		flatLook = if flatLook.Magnitude > 1e-3 then flatLook.Unit else Vector3.new(0, 0, -1)
		local right = Vector3.new(-flatLook.Z, 0, flatLook.X)
		local f = move:Dot(flatLook)
		local r = move:Dot(right)
		dir = look * f + right * r
		if dir.Magnitude > 1e-3 then
			dir = dir.Unit * math.min(1, move.Magnitude)
		end
	end
	local now=Workspace:GetServerTimeNow()
	local remain=(player:GetAttribute("AirBoostUntil") or 0)-now
	local cd=math.max(0,(player:GetAttribute("AirBoostReady") or 0)-now)
	local label=if remain>0 then "IMPULSO  »" elseif cd>0 then ("RECARGA  "..math.ceil(cd).."s") else "IMPULSO  [X]"
	if boostBtn.Text~=label then boostBtn.Text=label end
	local active=remain>0
	if active and dir.Magnitude<.05 then
		local look=cam and cam.CFrame.LookVector or root.CFrame.LookVector
		local h=Vector3.new(look.X,0,look.Z)
		dir=if h.Magnitude>.01 then h.Unit else root.CFrame.LookVector
	end
	local scale=1+(boost.speed-1)*math.clamp(remain/.32,0,1)
	local vel = dir * speed*scale + Vector3.new(0, vertical * VERT_SPEED, 0)
	if liftTime>0 and vertical==0 then vel+=Vector3.yAxis*19*(liftTime/.34) end
	liftTime=math.max(0,liftTime-dt)
	if active and vel.Magnitude>1 then
		rayParams.FilterDescendantsInstances={char}
		rayParams.RespectCanCollide=true
		local wall=Workspace:Spherecast(root.Position,1.3,vel*.16,rayParams)
		if wall then vel=Vector3.zero velS=Vector3.zero end
	end
	-- teto (o servidor tambem corrige), medido do ultimo chao visto: sobre o vazio nao despenca mais
	if ev and ev.fly then
		rayParams.FilterDescendantsInstances = { char }
		local hit = Workspace:Raycast(root.Position, Vector3.new(0, -(ev.fly.maxAlt + 60), 0), rayParams)
		if hit then
			refGroundY = hit.Position.Y
		end
		local alt = if refGroundY then root.Position.Y - refGroundY else 0
		if alt > ev.fly.maxAlt then
			vel = Vector3.new(vel.X, math.min(vel.Y, -(alt - ev.fly.maxAlt) * 2 - 2), vel.Z)
		elseif alt > ev.fly.maxAlt - 3 and vel.Y > 0 then
			vel = Vector3.new(vel.X, vel.Y * 0.3, vel.Z)
		end
	end
	-- pairando: leve flutuacao no ritmo das asas
	if vertical == 0 and move.Magnitude < 0.1 then
		vel += Vector3.new(0, math.sin(os.clock() * 2.4) * 1.2, 0)
	end
	-- investida curta dos golpes em voo (PlayerMovementAndCombat publica FlyLungeT/FlyLungeV)
	local lt = tonumber(player:GetAttribute("FlyLungeT"))
	local lvv = player:GetAttribute("FlyLungeV")
	if lt and typeof(lvv) == "Vector3" and os.clock() - lt < 0.2 then
		vel = lvv
	end
	-- aceleracao suave (sem tranco ao mudar de direcao)
	if wasBoost and not active and velS.Magnitude>speed*1.08 then velS=Vector3.zero end
	wasBoost=active
	velS = velS:Lerp(vel,1-math.exp(-dt*(if active then 13 else 6)))
	lv.VectorVelocity = velS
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
		task.delay(2.5, function()
			if reasonLbl.Text == r then
				reasonLbl.Text = ""
			end
		end)
	end
end)
player:GetAttributeChangedSignal("Evo"):Connect(refreshButtons)
player.CharacterAdded:Connect(function()
	stopForce()
	holdUp, holdDown = false, false
	refreshButtons()
end)
refreshButtons()
