-- V42: correntes de vento do mundo aberto (Mirante Celeste -> degraus flutuantes -> Arquipelago de Aurelion).
-- Basta pisar no disco: o vento carrega o personagem numa curva suave ate o destino (funciona igual no
-- celular e no PC, sem botao). O cliente controla o proprio personagem (dono da fisica).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
local WHOOSH = "rbxassetid://9120704057" -- Whoosh Combo 4 (ProSoundEffects), ja usado no dash

local flight = nil
local cooldownUntil = 0

local function bezier(p0, p1, p2, t)
	local u = 1 - t
	return p0 * (u * u) + p1 * (2 * u * t) + p2 * (t * t)
end

local function bezierVel(p0, p1, p2, t)
	return (p1 - p0) * (2 * (1 - t)) + (p2 - p1) * (2 * t)
end

local function startFlight(root, hum, pad)
	local from = root.Position
	local to = pad:GetAttribute("To") + Vector3.new(0, 3.2, 0)
	local down = pad:GetAttribute("Down") == true
	local ctrl
	if down then
		-- descida planada: pequeno impulso e arco longo e suave
		ctrl = from:Lerp(to, 0.35) + Vector3.new(0, 40, 0)
	else
		-- sobe primeiro quase na vertical e chega ao destino por cima (nunca raspa a borda da ilha)
		ctrl = Vector3.new(from.X, math.max(from.Y, to.Y) + 90, from.Z)
	end
	local len = (to - from).Magnitude
	flight = {
		p0 = from,
		p1 = ctrl,
		p2 = to,
		t = 0,
		dur = if down then math.clamp(len / 105, 3, 6) else math.clamp(len / 80, 2.2, 4.6),
		hum = hum,
	}
	hum:ChangeState(Enum.HumanoidStateType.Freefall)
	-- listras de vento presas ao personagem durante o voo
	local att = Instance.new("Attachment")
	att.Name = "VentoVoo"
	att.Parent = root
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Color = ColorSequence.new(Color3.fromRGB(220, 240, 255))
	pe.LightEmission = 0.7
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) })
	pe.Size = NumberSequence.new(0.25, 0.05)
	pe.Lifetime = NumberRange.new(0.4, 0.7)
	pe.Rate = 30
	pe.Speed = NumberRange.new(2, 6)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Parent = att
	flight.fx = att
	local s = Instance.new("Sound")
	s.SoundId = WHOOSH
	s.Volume = 0.45
	s.PlaybackSpeed = if down then 0.55 else 0.7
	s.Parent = SoundService
	s:Play()
	task.delay(3, function()
		s:Destroy()
	end)
end

local function endFlight(root)
	if flight and flight.fx then
		flight.fx:Destroy()
	end
	if root then
		root.AssemblyLinearVelocity = Vector3.new(0, -12, 0)
	end
	flight = nil
	cooldownUntil = os.clock() + 1.6
end

player.CharacterAdded:Connect(function()
	flight = nil
end)

local pads = {}
local scanAt = 0

RunService.Heartbeat:Connect(function(dt)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		if flight then
			endFlight(nil)
		end
		return
	end
	if flight then
		flight.t = math.min(1, flight.t + dt / flight.dur)
		local t = flight.t
		local target = bezier(flight.p0, flight.p1, flight.p2, t)
		local vel = bezierVel(flight.p0, flight.p1, flight.p2, t) / flight.dur
		local flat = Vector3.new(vel.X, 0, vel.Z)
		if flat.Magnitude > 4 then
			root.CFrame = CFrame.lookAt(root.Position, root.Position + flat)
		end
		-- feed-forward da curva + correcao de posicao: chega sempre no destino
		root.AssemblyLinearVelocity = vel + (target - root.Position) * 6
		if t >= 1 or player:GetAttribute("Travelling") then
			endFlight(root)
		end
		return
	end
	if os.clock() < cooldownUntil then
		return
	end
	if os.clock() > scanAt then
		scanAt = os.clock() + 1
		pads = CollectionService:GetTagged("WindCurrent")
	end
	local pos = root.Position
	for _, pad in ipairs(pads) do
		local from = pad:GetAttribute("From")
		if from and pad.Parent then
			local d = pos - from
			if math.abs(d.Y - 3) < 7 and d.X * d.X + d.Z * d.Z < 42 then
				startFlight(root, hum, pad)
				break
			end
		end
	end
end)
