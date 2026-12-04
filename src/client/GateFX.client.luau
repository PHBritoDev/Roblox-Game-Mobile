-- v43: animacao cinematica dos portoes colossais (o estado vem do servidor).
-- Closed -> Opening: folhas giram/sobem com easing pesado, luz interna acende, poeira na soleira,
-- som de pedra + ronco grave, leve tremor de camera para quem esta perto. Open: estado final.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")

local player = Players.LocalPlayer
local animating = {}

local function ease(t)
	-- arranque lento (peso), aceleracao no meio, assentamento suave
	t = math.clamp(t, 0, 1)
	return t * t * t * (t * (t * 6 - 15) + 10)
end

local function hingesOf(gate)
	local list = {}
	for _, d in ipairs(gate:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "Dobradica" and d:GetAttribute("ClosedCF") then
			table.insert(list, d)
		end
	end
	return list
end

local shake = 0
RunService:BindToRenderStep("GateShake", Enum.RenderPriority.Camera.Value + 1, function()
	if shake > 0.01 then
		local cam = Workspace.CurrentCamera
		if cam then
			local t = os.clock() * 30
			cam.CFrame = cam.CFrame * CFrame.new(math.noise(t, 1) * shake, math.noise(t, 2) * shake, 0)
		end
		shake *= 0.97
	end
end)

local function play(gate)
	if animating[gate] then
		return
	end
	animating[gate] = true
	local start = gate:GetAttribute("OpenStart") or Workspace:GetServerTimeNow()
	local dur = gate:GetAttribute("OpenTime") or 6.5
	local hinges = hingesOf(gate)
	local core = gate:FindFirstChild("LuzInterna")
	local sill = gate:FindFirstChild("Soleira")
	local dust = sill and sill:FindFirstChildWhichIsA("Attachment") and sill:FindFirstChildWhichIsA("Attachment"):FindFirstChild("Poeira")
	local light = core and core:FindFirstChildOfClass("SurfaceLight")
	local glow = core and core:FindFirstChild("Brilho")
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local near = root and core and (root.Position - core.Position).Magnitude < 160
	if core then
		local s1, s2 = core:FindFirstChild("SomAbertura"), core:FindFirstChild("SomRonco")
		if s1 then s1:Play() end
		if s2 then
			s2.TimePosition = 3
			s2:Play()
			task.delay(dur + 1.5, function() s2:Stop() end)
		end
	end
	if dust then
		dust:Emit(40)
	end
	local conn
	conn = RunService.RenderStepped:Connect(function()
		if not gate.Parent then
			conn:Disconnect()
			animating[gate] = nil
			return
		end
		local t = (Workspace:GetServerTimeNow() - start) / dur
		local k = ease(t)
		for _, h in ipairs(hinges) do
			local c, o = h:GetAttribute("ClosedCF"), h:GetAttribute("OpenCF")
			if c and o then
				h.CFrame = c:Lerp(o, k)
			end
		end
		local lightK = math.sin(math.clamp(t, 0, 1) * math.pi) * 0.7 + math.clamp(t, 0, 1) * 0.3
		if light then light.Brightness = 6 * lightK end
		if glow then glow.Brightness = 3 * lightK end
		if core then core.Transparency = 1 - 0.55 * lightK end
		if near and t < 0.85 then
			shake = math.max(shake, 0.18 * (1 - t))
		end
		if dust and t < 0.7 then
			dust.Rate = 25
		elseif dust then
			dust.Rate = 0
		end
		if t >= 1 then
			conn:Disconnect()
			animating[gate] = nil
			if core then
				core.Transparency = 0.8
			end
		end
	end)
end

local function watch(gate)
	local function check()
		local st = gate:GetAttribute("State")
		if st == "Opening" then
			play(gate)
		end
	end
	gate:GetAttributeChangedSignal("State"):Connect(check)
	check()
end

for _, g in ipairs(CollectionService:GetTagged("ColossalGate")) do
	watch(g)
end
CollectionService:GetInstanceAddedSignal("ColossalGate"):Connect(watch)

-- olhos do cranio do Inferno e aureola do Ceu pulsam devagar (so os proximos)
RunService.Heartbeat:Connect(function()
	local t = os.clock()
	for _, g in ipairs(CollectionService:GetTagged("ColossalGate")) do
		for _, d in ipairs(g:GetChildren()) do
			if d:IsA("BasePart") then
				if d:GetAttribute("Pulse") then
					d.Transparency = 0.1 + 0.25 * (0.5 + 0.5 * math.sin(t * 2.2))
				elseif d:GetAttribute("Halo") then
					d.Transparency = 0.2 + 0.15 * (0.5 + 0.5 * math.sin(t * 1.1))
				end
			end
		end
	end
end)

-- runas/fissuras das estatuas vivas: pulso lento (so as proximas da camera, custo minimo)
local pulseList, lastPulseScan = {}, 0
RunService.Heartbeat:Connect(function()
	local t = os.clock()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	if t - lastPulseScan > 2 then
		lastPulseScan = t
		table.clear(pulseList)
		local cp = cam.CFrame.Position
		for _, p in ipairs(CollectionService:GetTagged("PulseFX")) do
			if p:IsA("BasePart") and (p.Position - cp).Magnitude < 500 then
				table.insert(pulseList, p)
			end
		end
	end
	for _, p in ipairs(pulseList) do
		local sp = p:GetAttribute("Pulse")
		if type(sp) == "number" then
			p.Transparency = 0.05 + 0.65 * (0.5 + 0.5 * math.sin(t * sp))
		end
	end
end)
