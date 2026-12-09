-- Dash global "pincelada de tinta" (referencia do criador: o corpo some, um traco de tinta preta de
-- pincel seco atravessa o caminho e o personagem reaparece no destino com poeira leve).
-- Usado por jogadores (Tung Tung classico e evolucoes), inimigos, mini chefes e chefes; escala pela altura.
-- Somente cliente.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local InkDash = {}

InkDash.TEX_BRUSH = "rbxassetid://128430828924465" -- textura autoral (gerada no Blender pelo projeto)
local TEX_SMOKE = "rbxassetid://130829529699860"

local folder
local function fxFolder()
	if not folder or not folder.Parent then
		folder = Workspace:FindFirstChild("InkDashFX") or Instance.new("Folder")
		folder.Name = "InkDashFX"
		folder.Parent = Workspace
	end
	return folder
end

local function ns(a, b)
	return NumberSequence.new(a, b)
end

local function anchorPart(cf)
	local p = Instance.new("Part")
	p.Name = "InkAnchor"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.CFrame = cf
	p.Parent = fxFolder()
	return p
end

-- poeira clara nos pes (saida e chegada)
function InkDash.dust(pos, H, color)
	local p = anchorPart(CFrame.new(pos))
	local a = Instance.new("Attachment")
	a.Parent = p
	local e = Instance.new("ParticleEmitter")
	e.Texture = TEX_SMOKE
	e.Color = ColorSequence.new(color or Color3.fromRGB(196, 190, 186))
	e.LightInfluence = 0.6
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, H * 0.08), NumberSequenceKeypoint.new(1, H * 0.22) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.35, 0.6)
	e.Speed = NumberRange.new(H * 0.25, H * 0.6)
	e.SpreadAngle = Vector2.new(80, 8)
	e.EmissionDirection = Enum.NormalId.Top
	e.Acceleration = Vector3.new(0, -H * 0.2, 0)
	e.Drag = 5
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-60, 60)
	e.Rate = 0
	e.Parent = a
	e:Emit(7)
	task.delay(1, function()
		p:Destroy()
	end)
end

-- o.getCF(): CFrame dos pes do personagem (segue o corpo escondido)
-- o.H: altura; o.dur: duracao maxima; o.isActive(): opcional (termina antes quando falso)
-- o.tint: cor da tinta (padrao preto); o.setHidden(bool): esconde/mostra o corpo
function InkDash.run(o)
	local H = math.max(3, o.H or 6)
	local cf0 = o.getCF()
	if not cf0 then
		return
	end
	local tint = o.tint or Color3.fromRGB(8, 6, 8)
	local holder = anchorPart(cf0)
	-- 08/12 (referencia do criador): o traco do video e FINO — duas pinceladas estreitas na altura da canela e do
	-- quadril que somem em ~0.2 s. Antes era uma faixa unica da canela ao peito (0.46 H) que durava 0.42 s.
	for _, band in ipairs({ { 0.4, 0.29 }, { 0.24, 0.14 } }) do
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, H * band[1], 0)
		a0.Parent = holder
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, H * band[2], 0)
		a1.Parent = holder
		local tr = Instance.new("Trail")
		tr.Attachment0 = a0
		tr.Attachment1 = a1
		tr.Texture = InkDash.TEX_BRUSH
		tr.TextureMode = Enum.TextureMode.Stretch
		tr.Color = ColorSequence.new(tint)
		tr.LightInfluence = 0
		tr.LightEmission = 0
		tr.FaceCamera = true
		tr.Lifetime = 0.2
		tr.MinLength = 0.05
		tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.5, 0.3), NumberSequenceKeypoint.new(1, 1) })
		tr.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.35, 1), NumberSequenceKeypoint.new(1, 0.2) })
		tr.Parent = holder
	end
	-- fiapos de tinta (o pincel solta tinta no comeco e no fim do traco)
	local mid = Instance.new("Attachment")
	mid.Position = Vector3.new(0, H * 0.27, 0)
	mid.Parent = holder
	local ink = Instance.new("ParticleEmitter")
	ink.Texture = InkDash.TEX_BRUSH
	ink.Color = ColorSequence.new(tint)
	ink.LightInfluence = 0
	ink.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, H * 0.1), NumberSequenceKeypoint.new(1, H * 0.16) })
	ink.Squash = NumberSequence.new(-0.6)
	ink.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	ink.Lifetime = NumberRange.new(0.1, 0.18)
	ink.Speed = NumberRange.new(0, 1)
	ink.Rotation = NumberRange.new(-12, 12)
	ink.Orientation = Enum.ParticleOrientation.FacingCamera
	ink.Rate = 24
	ink.Parent = mid
	if o.setHidden then
		o.setHidden(true)
	end
	local t0 = os.clock()
	local dur = o.dur or 0.25
	local lastPos = cf0.Position
	local conn
	local function finish()
		if conn then
			conn:Disconnect()
			conn = nil
		end
		ink.Enabled = false
		if o.setHidden then
			o.setHidden(false)
		end
		InkDash.dust(lastPos + Vector3.new(0, H * 0.04, 0), H)
		task.delay(0.6, function()
			holder:Destroy()
		end)
	end
	InkDash.dust(cf0.Position + Vector3.new(0, H * 0.04, 0), H)
	conn = RunService.RenderStepped:Connect(function()
		local cf = o.getCF()
		if cf then
			holder.CFrame = CFrame.new(cf.Position) * cf.Rotation
			lastPos = cf.Position
		end
		local el = os.clock() - t0
		if el >= dur or (o.isActive and el > 0.08 and not o.isActive()) or not cf then
			finish()
		end
	end)
end

-- dash de um personagem de jogador: evolucoes (visual com ossos) sao escondidas pelo SkinnedEnemies
-- via atributo local; o Tung Tung classico e escondido aqui
function InkDash.forCharacter(char, dur)
	if not char then
		return
	end
	if char:GetAttribute("Skin") then
		char:SetAttribute("InkDashT", os.clock())
		char:SetAttribute("InkDashDur", dur or 0.24)
		return
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not root or not hum then
		return
	end
	InkDash.run({
		getCF = function()
			if not root.Parent then
				return nil
			end
			return root.CFrame * CFrame.new(0, -root.Size.Y * 0.5 - hum.HipHeight, 0)
		end,
		H = root.Size.Y * 0.5 + hum.HipHeight + 3.2,
		dur = dur or 0.24,
		setHidden = function(on)
			InkDash.hideClassic(char, on)
		end,
	})
end

-- esconde um personagem classico (Parts/Decals) localmente durante o dash
function InkDash.hideClassic(model, on)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then
			d.LocalTransparencyModifier = if on then 1 else 0
		elseif d:IsA("Trail") or d:IsA("ParticleEmitter") or d:IsA("Beam") then
			if on then
				if d.Enabled then
					d:SetAttribute("InkWasOn", true)
					d.Enabled = false
				end
			elseif d:GetAttribute("InkWasOn") then
				d:SetAttribute("InkWasOn", nil)
				d.Enabled = true
			end
		end
	end
end

return InkDash
