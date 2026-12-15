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
-- ACIDO no corpo (15/12): placas de nectar viscoso grudadas no corpo que escorrem, pingam e chiam; pulso de
-- corrosao a cada tique de dano; contorno discreto (sem lavar as cores). Some escorrendo.
builders.Acid = function(char, root, def)
	local folder = Instance.new("Folder")
	folder.Name = "St_AcidFX"
	folder.Parent = workspace
	local parts = {}
	for _, p in ipairs(char:GetDescendants()) do
		if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" and p.Transparency < 0.9 and p.Size.Magnitude > 1 then
			table.insert(parts, p)
		end
	end
	table.sort(parts, function(a, b)
		return a.Size.Magnitude > b.Size.Magnitude
	end)
	local patches = {}
	for i = 1, math.min(7, #parts * 2) do
		local host = parts[((i - 1) % math.min(#parts, 5)) + 1]
		if host then
			local s = host.Size
			-- ponto na superficie: lado aleatorio do bloco do corpo, metade de cima (o acido escorre para baixo)
			local dir = Vector3.new(math.random() - 0.5, math.random() * 0.6, math.random() - 0.5).Unit
			local off = dir * (s * 0.5)
			local gp = Instance.new("Part")
			gp.Anchored, gp.CanCollide, gp.CanQuery, gp.CanTouch, gp.CastShadow = true, false, false, false, false
			gp.Material = Enum.Material.Glass
			gp.Color = def.color:Lerp(def.dark, math.random() * 0.5)
			gp.Transparency = 0.18
			gp.Size = Vector3.new(0.1, 0.1, 0.1)
			local m = Instance.new("SpecialMesh")
			m.MeshType = Enum.MeshType.Sphere
			m.Parent = gp
			gp.Parent = folder
			local drip = emitter(gp, {
				Texture = TEX.Glow, Color = ColorSequence.new(def.color, def.dark), LightEmission = 0.45, Size = ns(0.26, 0.1),
				Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = NumberSequence.new(1.6), Lifetime = NumberRange.new(0.35, 0.6),
				Speed = NumberRange.new(0, 1), Acceleration = Vector3.new(0, -40, 0), Rate = 3 + math.random(0, 3),
			})
			local fz = emitter(gp, {
				Texture = TEX.Spark, Color = ColorSequence.new(Color3.fromRGB(250, 255, 225), def.color), LightEmission = 0.8, Size = ns(0.2, 0.04),
				Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = NumberSequence.new(1.3), Lifetime = NumberRange.new(0.1, 0.22),
				Speed = NumberRange.new(3, 7), SpreadAngle = Vector2.new(70, 70), Rate = 5,
			})
			table.insert(patches, { p = gp, host = host, off = off, n = dir, slide = 0, size = 0.5 + math.random() * 0.5, fz = fz, drip = drip })
		end
	end
	local vap = Instance.new("Attachment")
	vap.Name = "St_AcidVapor"
	vap.Position = Vector3.new(0, 1, 0)
	vap.Parent = root
	local vapor = emitter(vap, {
		Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(226, 240, 150), Color3.fromRGB(140, 150, 110)), LightEmission = 0.1,
		LightInfluence = 0.7, Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 2.4) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.74), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.7, 1.1), Speed = NumberRange.new(1.5, 3), Rate = 6, Rotation = NumberRange.new(0, 360),
		SpreadAngle = Vector2.new(25, 25),
	})
	local hl = Instance.new("Highlight")
	hl.Name = "St_AcidHL"
	hl.FillColor = def.color
	hl.FillTransparency = 1
	hl.OutlineColor = def.color:Lerp(def.dark, 0.4)
	hl.OutlineTransparency = 0.6
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Adornee = char
	hl.Parent = folder
	local t0 = os.clock()
	local lastHp = (char:FindFirstChildOfClass("Humanoid") or {}).Health
	local pulse = 0
	local fx = { att = vap, folder = folder, hl = hl }
	function fx.update(dt)
		local t = os.clock() - t0
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum and lastHp and hum.Health < lastHp - 0.5 then
			pulse = 1 -- tique de corrosao: chiado e brilho rapidos
			for _, P in ipairs(patches) do
				P.fz:Emit(4)
			end
		end
		lastHp = hum and hum.Health
		pulse = math.max(0, pulse - dt * 4)
		hl.FillTransparency = 0.94 - 0.2 * pulse
		hl.OutlineTransparency = 0.6 - 0.3 * pulse
		for _, P in ipairs(patches) do
			if P.host.Parent then
				P.slide = math.min(P.slide + dt * 0.25, P.host.Size.Y * 0.8)
				local grow = math.min(1, t / 0.25)
				local cf = P.host.CFrame * CFrame.new(P.off - Vector3.new(0, P.slide, 0))
				local nW = P.host.CFrame:VectorToWorldSpace(P.n)
				local s = P.size * grow * (1 - 0.3 * math.min(1, P.slide))
				P.p.CFrame = CFrame.lookAt(cf.Position, cf.Position + nW) * CFrame.Angles(0, 0, t)
				P.p.Size = Vector3.new(s * 1.6, s * 2.1, 0.22)
			end
		end
	end
	function fx.stop()
		vapor.Enabled = false
		hl:Destroy()
		for _, P in ipairs(patches) do
			P.drip.Enabled = false
			P.fz.Enabled = false
		end
		-- escorre e some
		local t1 = os.clock()
		local conn
		conn = RunService.PreRender:Connect(function(dt)
			local q = (os.clock() - t1) / 0.8
			for _, P in ipairs(patches) do
				if P.p.Parent and P.host.Parent then
					P.slide += dt * 1.2
					local cf = P.host.CFrame * CFrame.new(P.off - Vector3.new(0, P.slide, 0))
					P.p.CFrame = CFrame.new(cf.Position) * (P.p.CFrame - P.p.Position)
				end
				P.p.Transparency = 0.18 + 0.82 * math.min(1, q)
			end
			if q >= 1 then
				conn:Disconnect()
				folder:Destroy()
				vap:Destroy()
			end
		end)
	end
	return fx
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
			if fx.update then
				fx.update(dt)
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
				elseif not on and fx and fx.stop then
					live[char][kind] = nil
					fx.stop()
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
				if fx.folder then
					fx.folder:Destroy()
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
