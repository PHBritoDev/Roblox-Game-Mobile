--!nolint
-- Estados aplicados pelos inimigos (14/12): o servidor grava "St_<tipo>" = fim (tempo do servidor) no personagem.
-- Aqui: aparencia no corpo de todos os jogadores proximos + indicador discreto no HUD do jogador local.
-- Tambem anima o rastro da barra de vida dos inimigos comuns (dano sai de branco e escorre).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local VFXKit = require(ReplicatedStorage:WaitForChild("VFXKit"))
local TEX = VFXKit.TEX
local lp = Players.LocalPlayer

local KINDS = {
	Acid = { label = "ÁCIDO", color = Color3.fromRGB(196, 255, 60), dark = Color3.fromRGB(70, 110, 20) },
	Burn = { label = "QUEIMANDO", color = Color3.fromRGB(255, 140, 40), dark = Color3.fromRGB(120, 30, 0) },
	Curse = { label = "MALDIÇÃO", color = Color3.fromRGB(170, 70, 255), dark = Color3.fromRGB(30, 0, 50) },
}

local function emitter(parent, props)
	local pe = Instance.new("ParticleEmitter")
	pe.LightInfluence = 0
	for k, v in pairs(props) do
		pe[k] = v
	end
	pe.Parent = parent
	return pe
end
local function ns(a, b)
	return NumberSequence.new(a, b or a)
end

-- aparencia no corpo: cada tipo tem materia propria (acido escorre e corroi; nao e uma aura colorida)
local builders = {}
builders.Acid = function(char, root, def)
	local att = Instance.new("Attachment")
	att.Name = "St_AcidFX"
	att.Position = Vector3.new(0, 0.6, 0)
	att.Parent = root
	emitter(att, {
		Texture = TEX.Glow, Color = ColorSequence.new(def.color, def.dark), LightEmission = 0.5, Size = ns(0.32, 0.12),
		Lifetime = NumberRange.new(0.4, 0.7), Speed = NumberRange.new(0, 1.5), Acceleration = Vector3.new(0, -35, 0),
		SpreadAngle = Vector2.new(180, 180), Rate = 16, Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = NumberSequence.new(1.2),
	})
	emitter(att, {
		Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(200, 235, 120), Color3.fromRGB(110, 120, 80)),
		LightEmission = 0.15, Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 2.2) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.6, 1), Speed = NumberRange.new(1.5, 3), Rate = 7, Rotation = NumberRange.new(0, 360),
		SpreadAngle = Vector2.new(20, 20),
	})
	local hl = Instance.new("Highlight")
	hl.Name = "St_AcidHL"
	hl.FillColor = def.color
	hl.FillTransparency = 0.82
	hl.OutlineColor = def.dark
	hl.OutlineTransparency = 0.55
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Adornee = char
	hl.Parent = att
	return { att = att, hl = hl, pulse = true }
end
builders.Burn = function(char, root, def)
	local att = Instance.new("Attachment")
	att.Name = "St_BurnFX"
	att.Parent = root
	emitter(att, {
		Texture = TEX.Flame, Color = ColorSequence.new(Color3.fromRGB(255, 220, 140), def.color), LightEmission = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0.2) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.3, 0.5), Speed = NumberRange.new(3, 6), Rate = 24, SpreadAngle = Vector2.new(25, 25),
		Acceleration = Vector3.new(0, 6, 0),
	})
	return { att = att }
end
builders.Curse = function(char, root, def)
	local att = Instance.new("Attachment")
	att.Name = "St_CurseFX"
	att.Parent = root
	emitter(att, {
		Texture = TEX.Smoke, Color = ColorSequence.new(def.color, def.dark), LightEmission = 0, Size = ns(1.2, 2.6),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.6, 1), Speed = NumberRange.new(1, 3), Rate = 10, Rotation = NumberRange.new(0, 360),
	})
	return { att = att }
end

local live = {} -- [char][kind] = fx
local function serverNow()
	return Workspace:GetServerTimeNow()
end

-- HUD: chips pequenos acima da barra de vida (canto inferior esquerdo), so enquanto houver estado ativo
local gui = Instance.new("ScreenGui")
gui.Name = "StatusChips"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = 6
gui.Parent = lp:WaitForChild("PlayerGui")
local list = Instance.new("Frame")
list.BackgroundTransparency = 1
list.AnchorPoint = Vector2.new(0, 1)
list.Position = UDim2.new(0, 14, 1, -132)
list.Size = UDim2.fromOffset(240, 30)
list.Parent = gui
local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Horizontal
layout.Padding = UDim.new(0, 6)
layout.Parent = list
local chips = {}
local function chip(kind)
	local def = KINDS[kind]
	local f = Instance.new("Frame")
	f.Size = UDim2.fromOffset(104, 26)
	f.BackgroundColor3 = Color3.fromRGB(18, 14, 22)
	f.BackgroundTransparency = 0.25
	Instance.new("UICorner", f).CornerRadius = UDim.new(1, 0)
	local st = Instance.new("UIStroke")
	st.Color = def.color
	st.Thickness = 1.4
	st.Parent = f
	local dot = Instance.new("Frame")
	dot.Size = UDim2.fromOffset(10, 10)
	dot.Position = UDim2.new(0, 9, 0.5, -5)
	dot.BackgroundColor3 = def.color
	Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
	dot.Parent = f
	local tx = Instance.new("TextLabel")
	tx.BackgroundTransparency = 1
	tx.Position = UDim2.new(0, 24, 0, 0)
	tx.Size = UDim2.new(1, -30, 1, 0)
	tx.Font = Enum.Font.GothamBold
	tx.TextSize = 12
	tx.TextXAlignment = Enum.TextXAlignment.Left
	tx.TextColor3 = Color3.fromRGB(245, 245, 235)
	tx.Parent = f
	f.Parent = list
	return { f = f, tx = tx, dot = dot }
end

local acc = 0
RunService.PreRender:Connect(function(dt)
	acc += dt
	local now = serverNow()
	-- pulso suave dos destaques (corrosao)
	for _, kinds in pairs(live) do
		for _, fx in pairs(kinds) do
			if fx.hl and fx.pulse then
				fx.hl.FillTransparency = 0.8 + 0.08 * math.sin(os.clock() * 7)
			end
		end
	end
	if acc < 0.15 then
		return
	end
	acc = 0
	local cam = Workspace.CurrentCamera
	local seen = {}
	for _, pl in ipairs(Players:GetPlayers()) do
		local char = pl.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root then
			seen[char] = true
			local close = cam == nil or (cam.CFrame.Position - root.Position).Magnitude < 220
			for kind, def in pairs(KINDS) do
				local untilT = tonumber(char:GetAttribute("St_" .. kind)) or 0
				local on = untilT > now and close
				live[char] = live[char] or {}
				local fx = live[char][kind]
				if on and not fx then
					local ok, res = pcall(builders[kind], char, root, def)
					if ok then
						live[char][kind] = res
					end
				elseif not on and fx then
					live[char][kind] = nil
					for _, e in ipairs(fx.att:GetChildren()) do
						if e:IsA("ParticleEmitter") then
							e.Enabled = false
						end
					end
					if fx.hl then
						fx.hl:Destroy()
					end
					task.delay(1, function()
						fx.att:Destroy()
					end)
				end
				if pl == lp then
					local left = untilT - now
					local c = chips[kind]
					if left > 0 then
						c = c or chip(kind)
						chips[kind] = c
						c.tx.Text = string.format("%s  %.1fs", def.label, left)
						c.dot.BackgroundTransparency = 0.2 + 0.3 * math.abs(math.sin(os.clock() * 5))
					elseif c then
						c.f:Destroy()
						chips[kind] = nil
					end
				end
			end
		end
	end
	for char, kinds in pairs(live) do
		if not seen[char] or not char.Parent then
			for _, fx in pairs(kinds) do
				if fx.att.Parent then
					fx.att:Destroy()
				end
			end
			live[char] = nil
		end
	end
end)

-- barra de vida dos inimigos comuns: rastro branco que escorre ate o valor real (leitura clara de cada golpe)
local enemiesFolder = Workspace:WaitForChild("DreamcoreRPGEnemies", 30)
local lagState = {}
RunService.Heartbeat:Connect(function(dt)
	if not enemiesFolder then
		return
	end
	for _, m in ipairs(enemiesFolder:GetChildren()) do
		local root = m:FindFirstChild("HumanoidRootPart")
		local plate = root and root:FindFirstChild("EnemyPlate")
		local fill = plate and plate:FindFirstChild("Fill", true)
		local lag = plate and plate:FindFirstChild("Lag", true)
		if fill and lag then
			local target = fill.Size.X.Scale
			local st = lagState[m]
			if not st then
				st = { v = target, hold = 0 }
				lagState[m] = st
			end
			if target > st.v then
				st.v = target
			elseif target < st.v - 0.001 then
				st.hold += dt
				if st.hold > 0.35 then
					st.v = math.max(target, st.v - dt * 0.6)
				end
			else
				st.hold = 0
			end
			lag.Size = UDim2.fromScale(st.v, 1)
		end
	end
	for m in pairs(lagState) do
		if not m.Parent then
			lagState[m] = nil
		end
	end
end)
