-- v43: efeito local de camera dentro da lava + tela de queimadura.
-- Entrada/saida suaves; limpa tudo em morte, renascimento e troca de area; versao simples em
-- aparelhos fracos (sem desfoque nem particulas). Nao mexe no Lighting global: usa efeitos proprios.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer

local cc = Instance.new("ColorCorrectionEffect")
cc.Name = "LavaSubmersa_Cor"
cc.Enabled = false
cc.Parent = Lighting
local blur = Instance.new("BlurEffect")
blur.Name = "LavaSubmersa_Blur"
blur.Size = 0
blur.Enabled = false
blur.Parent = Lighting

local gui = Instance.new("ScreenGui")
gui.Name = "LavaHUD"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 30
gui.Parent = player:WaitForChild("PlayerGui")

local veil = Instance.new("Frame")
veil.Size = UDim2.fromScale(1, 1)
veil.BackgroundColor3 = Color3.fromRGB(255, 86, 14)
veil.BackgroundTransparency = 1
veil.BorderSizePixel = 0
veil.Parent = gui
local grad = Instance.new("UIGradient")
grad.Rotation = 90
grad.Color = ColorSequence.new(Color3.fromRGB(255, 170, 60), Color3.fromRGB(140, 20, 6))
grad.Parent = veil

-- moldura de queimadura (bordas avermelhadas pulsando enquanto o personagem pega fogo)
local burnEdge = Instance.new("ImageLabel")
burnEdge.Size = UDim2.fromScale(1, 1)
burnEdge.BackgroundTransparency = 1
burnEdge.Image = "rbxassetid://111525707427788"
burnEdge.ImageColor3 = Color3.fromRGB(255, 90, 20)
burnEdge.ImageTransparency = 1
burnEdge.ScaleType = Enum.ScaleType.Stretch
burnEdge.Parent = gui

-- bolhas/brasas subindo diante da camera
local bubbleAnchor = Instance.new("Part")
bubbleAnchor.Name = "LavaBolhas"
bubbleAnchor.Anchored = true
bubbleAnchor.CanCollide = false
bubbleAnchor.CanQuery = false
bubbleAnchor.CanTouch = false
bubbleAnchor.Transparency = 1
bubbleAnchor.Size = Vector3.new(6, 3, 6)
local bubbles = Instance.new("ParticleEmitter")
bubbles.Texture = "rbxassetid://86303642909731"
bubbles.Color = ColorSequence.new(Color3.fromRGB(255, 230, 160), Color3.fromRGB(255, 110, 30))
bubbles.LightEmission = 1
bubbles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.4, 0.22), NumberSequenceKeypoint.new(1, 0) })
bubbles.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
bubbles.Lifetime = NumberRange.new(0.8, 1.6)
bubbles.Speed = NumberRange.new(2, 5)
bubbles.SpreadAngle = Vector2.new(40, 40)
bubbles.Acceleration = Vector3.new(0, 4, 0)
bubbles.EmissionDirection = Enum.NormalId.Top
bubbles.Shape = Enum.ParticleEmitterShape.Box
bubbles.Rate = 0
bubbles.Parent = bubbleAnchor
bubbleAnchor.Parent = Workspace.CurrentCamera

local gurgle = Instance.new("Sound")
gurgle.Name = "LavaSubmersa"
gurgle.SoundId = "rbxassetid://9113604121"
gurgle.Looped = true
gurgle.Volume = 0
gurgle.PlaybackSpeed = 0.55
gurgle.Parent = SoundService
local fxGroup = SoundService:FindFirstChild("Mix_Efeitos")
if fxGroup then
	gurgle.SoundGroup = fxGroup
end

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
local dirty = true
CollectionService:GetInstanceAddedSignal("Lava"):Connect(function() dirty = true end)
CollectionService:GetInstanceRemovedSignal("Lava"):Connect(function() dirty = true end)

local level = 0 -- 0..1 mistura do efeito submerso
local submerged = false
local checkAcc = 0
local baseFov = nil

local function gfx()
	return player:GetAttribute("GfxLevel") or 3
end

local function reset()
	level = 0
	submerged = false
	cc.Enabled = false
	blur.Enabled = false
	blur.Size = 0
	veil.BackgroundTransparency = 1
	burnEdge.ImageTransparency = 1
	bubbles.Rate = 0
	gurgle.Volume = 0
	if gurgle.IsPlaying then
		gurgle:Stop()
	end
	local cam = Workspace.CurrentCamera
	if cam and baseFov then
		cam.FieldOfView = baseFov
	end
	baseFov = nil
end

local function hookChar(char)
	reset()
	local hum = char:WaitForChild("Humanoid", 10)
	if hum then
		hum.Died:Connect(reset)
	end
end
player.CharacterAdded:Connect(hookChar)
player.CharacterRemoving:Connect(reset)
if player.Character then
	task.spawn(hookChar, player.Character)
end
player:GetAttributeChangedSignal("Travelling"):Connect(function()
	if player:GetAttribute("Travelling") then
		reset()
	end
end)

RunService.RenderStepped:Connect(function(dt)
	local cam = Workspace.CurrentCamera
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not cam or not hum or hum.Health <= 0 then
		if level > 0 then
			reset()
		end
		return
	end
	checkAcc += dt
	if checkAcc > 0.1 then
		checkAcc = 0
		if dirty then
			dirty = false
			overlap.FilterDescendantsInstances = CollectionService:GetTagged("Lava")
		end
		local hits = Workspace:GetPartBoundsInBox(CFrame.new(cam.CFrame.Position), Vector3.new(0.4, 0.4, 0.4), overlap)
		submerged = #hits > 0
	end
	local target = if submerged then 1 else 0
	local speed = if submerged then 3.2 else 2.2
	level += (target - level) * math.clamp(dt * speed * 2, 0, 1)
	if math.abs(level - target) < 0.004 then
		level = target
	end

	local g = gfx()
	if level > 0 then
		cc.Enabled = true
		cc.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(255, 120, 60), level)
		cc.Brightness = 0.12 * level
		cc.Contrast = 0.25 * level
		cc.Saturation = 0.3 * level
		veil.BackgroundTransparency = 1 - 0.55 * level
		-- distorcao simulada: desfoque e FOV respirando (so em qualidade media/maxima)
		if g >= 2 then
			blur.Enabled = true
			blur.Size = level * (10 + 3 * math.sin(os.clock() * 5))
			baseFov = baseFov or cam.FieldOfView
			cam.FieldOfView = baseFov + level * 2.5 * math.sin(os.clock() * 3.1)
			bubbleAnchor.CFrame = cam.CFrame * CFrame.new(0, -1.5, -4)
			bubbles.Rate = if g >= 3 then 40 * level else 18 * level
		else
			blur.Enabled = false
			bubbles.Rate = 0
		end
		if not gurgle.IsPlaying then
			gurgle:Play()
		end
		gurgle.Volume = 0.5 * level
	elseif cc.Enabled then
		cc.Enabled = false
		blur.Enabled = false
		veil.BackgroundTransparency = 1
		bubbles.Rate = 0
		gurgle.Volume = 0
		gurgle:Stop()
		if baseFov then
			cam.FieldOfView = baseFov
			baseFov = nil
		end
	end

	-- queimadura: bordas pulsando enquanto o servidor diz que o personagem esta em chamas
	local burnUntil = player:GetAttribute("BurningUntil") or 0
	local left = burnUntil - Workspace:GetServerTimeNow()
	if left > 0 then
		local k = math.clamp(left / 5, 0, 1)
		burnEdge.ImageTransparency = 1 - (0.25 + 0.2 * math.sin(os.clock() * 7)) * (0.4 + 0.6 * k)
	elseif burnEdge.ImageTransparency < 1 then
		burnEdge.ImageTransparency = math.min(1, burnEdge.ImageTransparency + dt * 2)
	end
end)
