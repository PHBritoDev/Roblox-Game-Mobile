-- VFX em camadas (nucleo + arco/onda 3D esculpida no Blender 5.3 + petalas + dissipacao)
-- e anexos funcionais animados: Cauda do Mini Boss (No 4) e Asas do Boss Final (No 5).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local SakuraMeshes = require(ReplicatedStorage:WaitForChild("SakuraMeshes"))
local remotes = ReplicatedStorage:WaitForChild("RPGRemotes", 20)
local CombatVFXEvent = remotes:WaitForChild("CombatVFXEvent")

-- Bindable local para VFX instantaneos de salto duplo
local localSignal = ReplicatedStorage:FindFirstChild("LocalVFXSignal") or Instance.new("BindableEvent")
localSignal.Name = "LocalVFXSignal"
localSignal.Parent = ReplicatedStorage

local vfxFolder = Workspace:FindFirstChild("DreamcoreLocalCombatVFX")
if vfxFolder then
	vfxFolder:Destroy()
end
vfxFolder = Instance.new("Folder")
vfxFolder.Name = "DreamcoreLocalCombatVFX"
vfxFolder.Parent = Workspace

-- Templates 3D esculpidos no Blender 5.3 (FixedSize = true)
local slashTmpl = SakuraMeshes.createTemplate("SlashArc3D", Enum.Material.Neon, true)
local ringTmpl = SakuraMeshes.createTemplate("ShockwaveRing3D", Enum.Material.Neon, true)
local tailTmpl = SakuraMeshes.createTemplate("MiniBossTail", Enum.Material.SmoothPlastic, true)
local wingTmpl = SakuraMeshes.createTemplate("FinalBossWing", Enum.Material.Neon, true)
local petalTmpl = SakuraMeshes.createTemplate("SakuraPetal3D", Enum.Material.Neon, true)

local function withinVFXDistance(pos)
	local cam = Workspace.CurrentCamera
	if not cam then
		return true
	end
	return (cam.CFrame.Position - pos).Magnitude <= 230
end

local function spawnSlashArc(pos, dir, color, scale, rollRad, duration)
	if not slashTmpl or not slashTmpl.template or not withinVFXDistance(pos) then
		return
	end
	local look = if typeof(dir) == "Vector3" and dir.Magnitude > 0.1 then dir.Unit else Vector3.new(0, 0, -1)
	local baseCF = CFrame.lookAt(pos, pos + look) * CFrame.Angles(0, 0, rollRad or 0)

	local arc = slashTmpl.template:Clone()
	arc.Color = color
	arc.Material = Enum.Material.Neon
	arc.Transparency = 0.08
	arc.Size = slashTmpl.size * (scale * 0.72)
	arc.CFrame = baseCF * CFrame.new(0, 0, -2.5) * CFrame.Angles(0, math.rad(-35), 0)
	arc.Parent = vfxFolder

	local goalCF = baseCF * CFrame.new(0, 0, -4.5 * scale) * CFrame.Angles(0, math.rad(45), 0)
	local tw = TweenService:Create(arc, TweenInfo.new(duration or 0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = goalCF,
		Size = slashTmpl.size * (scale * 1.25),
		Transparency = 1,
	})
	tw:Play()
	tw.Completed:Connect(function()
		if arc and arc.Parent then arc:Destroy() end
	end)
end

local function spawnShockwave(pos, color, scale, duration)
	if not ringTmpl or not ringTmpl.template or not withinVFXDistance(pos) then
		return
	end
	local ring = ringTmpl.template:Clone()
	ring.Color = color
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.12
	ring.Size = ringTmpl.size * (scale * 0.45)
	ring.CFrame = CFrame.new(pos)
	ring.Parent = vfxFolder

	local tw = TweenService:Create(ring, TweenInfo.new(duration or 0.42, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
		Size = ringTmpl.size * (scale * 1.65),
		CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(55), 0),
		Transparency = 1,
	})
	tw:Play()
	tw.Completed:Connect(function()
		if ring and ring.Parent then ring:Destroy() end
	end)
end

local function spawnPetalBurst(pos, color, count, radius)
	if not petalTmpl or not petalTmpl.template or not withinVFXDistance(pos) then
		return
	end
	local n = math.min(count, 10)
	for i = 1, n do
		local p = petalTmpl.template:Clone()
		p.Color = color
		p.Material = Enum.Material.Neon
		p.Transparency = 0.1
		p.Size = petalTmpl.size * (1.2 + (i % 3) * 0.35)
		local ang = (i / n) * math.pi * 2 + math.random() * 0.4
		local target = pos + Vector3.new(math.cos(ang) * radius, 1.5 + math.random() * 4.5, math.sin(ang) * radius)
		p.CFrame = CFrame.new(pos) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		p.Parent = vfxFolder
		local tw = TweenService:Create(p, TweenInfo.new(0.45 + math.random() * 0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(target) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6),
			Transparency = 1,
		})
		tw:Play()
		tw.Completed:Connect(function()
			if p and p.Parent then p:Destroy() end
		end)
	end
end

local function spawnDamageNumber(pos, color, amount, isCrit)
	if not withinVFXDistance(pos) then
		return
	end
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.CFrame = CFrame.new(pos + Vector3.new(math.random(-12, 12) * 0.1, 0, math.random(-12, 12) * 0.1))
	anchor.Parent = vfxFolder

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(if isCrit then 140 else 96, if isCrit then 48 else 34)
	bb.AlwaysOnTop = true
	bb.Parent = anchor

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = if isCrit then ("★ " .. tostring(amount) .. "!") else tostring(amount)
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextSize = if isCrit then 24 else 18
	lbl.TextColor3 = color
	lbl.TextStrokeTransparency = 0.1
	lbl.Parent = bb

	local tw = TweenService:Create(anchor, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = anchor.CFrame + Vector3.new(0, 4.8, 0),
	})
	TweenService:Create(lbl, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
	tw:Play()
	tw.Completed:Connect(function()
		if anchor and anchor.Parent then anchor:Destroy() end
	end)
end

local function spawnCoreFlash(pos, color, sizeStart, sizeEnd, duration)
	if not withinVFXDistance(pos) then
		return
	end
	local core = Instance.new("Part")
	core.Shape = Enum.PartType.Ball
	core.Anchored = true
	core.CanCollide = false
	core.CanQuery = false
	core.CanTouch = false
	core.CastShadow = false
	core.Material = Enum.Material.Neon
	core.Color = color
	core.Size = Vector3.new(sizeStart, sizeStart, sizeStart)
	core.CFrame = CFrame.new(pos)
	core.Transparency = 0.12
	core.Parent = vfxFolder
	local tw = TweenService:Create(core, TweenInfo.new(duration or 0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(sizeEnd, sizeEnd, sizeEnd),
		Transparency = 1,
	})
	tw:Play()
	tw.Completed:Connect(function()
		if core and core.Parent then core:Destroy() end
	end)
end

-- Disparo dos efeitos por identidade de personagem (nucleo + arco/onda + petalas)
CombatVFXEvent.OnClientEvent:Connect(function(kind, pos, color, arg1, arg2)
	if kind == "DamageNumber" then
		spawnDamageNumber(pos, color, arg1, arg2 == true)
	elseif kind == "PlayerSlash" then
		local combo = tonumber(arg1) or 1
		local roll = ({ math.rad(-18), math.rad(22), math.rad(-32), 0 })[combo] or 0
		spawnSlashArc(pos + Vector3.new(0, 0.5, 0), arg2, color, 1.0 + combo * 0.14, roll, 0.24)
		if combo == 4 then
			spawnShockwave(pos - Vector3.new(0, 2.2, 0), Color3.fromRGB(255, 226, 152), 1.4, 0.36)
			spawnPetalBurst(pos, Color3.fromRGB(255, 198, 226), 7, 8)
		end
	elseif kind == "PlayerSpecial" then
		spawnCoreFlash(pos, Color3.fromRGB(255, 240, 250), 2.5, 9.5, 0.3)
		spawnShockwave(pos - Vector3.new(0, 2.2, 0), color, 2.3, 0.52)
		spawnSlashArc(pos, arg2, color, 1.8, math.rad(15), 0.34)
		spawnSlashArc(pos, arg2, Color3.fromRGB(255, 242, 252), 1.6, math.rad(-25), 0.34)
		spawnPetalBurst(pos, color, 10, 14)
	elseif kind == "PlayerDash" or kind == "PerfectDodge" then
		spawnShockwave(pos - Vector3.new(0, 2.0, 0), color, 0.9, 0.28)
		spawnPetalBurst(pos, color, 5, 6)
	elseif kind == "HitImpact" then
		local isCrit = arg2 == true
		spawnCoreFlash(pos, if isCrit then Color3.fromRGB(255, 238, 152) else Color3.fromRGB(255, 246, 252), 1.2, if isCrit then 6.2 else 3.8, 0.22)
		spawnPetalBurst(pos, color, if isCrit then 8 else 4, if isCrit then 9 else 5)
	elseif kind == "EnemyTelegraph" then
		local radius = tonumber(arg1) or 10
		spawnShockwave(pos, color, radius / 6.5, 0.52)
	elseif kind == "EnemySlash" then
		spawnSlashArc(pos, arg2, color, 1.25, math.rad(14), 0.28)
	elseif kind == "MiniBossDualScythe" then
		spawnSlashArc(pos, arg2, color, 1.85, math.rad(36), 0.32)
		spawnSlashArc(pos, arg2, Color3.fromRGB(255, 206, 244), 1.85, math.rad(-36), 0.32)
		spawnPetalBurst(pos, color, 8, 11)
	elseif kind == "MiniBossTailWhip" then
		spawnShockwave(pos - Vector3.new(0, 3.0, 0), color, 2.4, 0.48)
		spawnPetalBurst(pos, color, 10, 14)
	elseif kind == "BossTriBladeSlash" or kind == "BossAirStrike" then
		spawnCoreFlash(pos, Color3.fromRGB(255, 232, 248), 3.0, 12.0, 0.36)
		spawnShockwave(pos - Vector3.new(0, 4.0, 0), color, 3.1, 0.58)
		for k = -1, 1 do
			spawnSlashArc(pos, arg2, color, 2.3, k * math.rad(42), 0.36)
		end
		spawnPetalBurst(pos, color, 10, 18)
	elseif kind == "BossPhase2" then
		spawnCoreFlash(pos, Color3.fromRGB(255, 138, 224), 4.0, 22.0, 0.65)
		spawnShockwave(pos - Vector3.new(0, 4.0, 0), Color3.fromRGB(255, 112, 206), 4.2, 0.8)
		spawnPetalBurst(pos, Color3.fromRGB(255, 168, 234), 10, 22)
	elseif kind == "EnemyDefeat" or kind == "UpgradePulse" then
		spawnShockwave(pos, color, 1.9, 0.5)
		spawnPetalBurst(pos, color, 9, 12)
	end
end)

localSignal.Event:Connect(function(kind, pos)
	if kind == "DoubleJump" then
		spawnShockwave(pos, Color3.fromRGB(255, 212, 238), 1.0, 0.3)
		spawnPetalBurst(pos, Color3.fromRGB(255, 192, 228), 5, 5.5)
	end
end)

-- =========================================================================
-- ANEXOS FUNCIONAIS ANIMADOS: CAUDA DO MINI BOSS (N.4) E ASAS DO BOSS FINAL (N.5)
-- =========================================================================
local attachmentsByModel = {}

local function ensureBossAttachments(model)
	if attachmentsByModel[model] then
		return
	end
	local hasTail = model:GetAttribute("HasTail") == true
	local hasWings = model:GetAttribute("HasWings") == true
	if not hasTail and not hasWings then
		return
	end
	local record = { model = model, tail = nil, leftWing = nil, rightWing = nil }
	if hasTail and tailTmpl and tailTmpl.template then
		local tail = tailTmpl.template:Clone()
		tail.Name = "MiniBossTail3D"
		tail.Size = tailTmpl.size * 1.15
		tail.Parent = vfxFolder
		record.tail = tail
	end
	if hasWings and wingTmpl and wingTmpl.template then
		local rw = wingTmpl.template:Clone()
		rw.Name = "FinalBossRightWing3D"
		rw.Size = wingTmpl.size * 1.35
		rw.Color = Color3.fromRGB(255, 168, 226)
		rw.Parent = vfxFolder

		local lw = wingTmpl.template:Clone()
		lw.Name = "FinalBossLeftWing3D"
		lw.Size = wingTmpl.size * 1.35
		lw.Color = Color3.fromRGB(255, 168, 226)
		lw.Parent = vfxFolder

		record.rightWing = rw
		record.leftWing = lw
	end
	attachmentsByModel[model] = record
end

local clock = 0
RunService.RenderStepped:Connect(function(dt)
	clock += dt
	local enemiesFolder = Workspace:FindFirstChild("DreamcoreRPGEnemies")
	if enemiesFolder then
		for _, m in ipairs(enemiesFolder:GetChildren()) do
			if m:IsA("Model") then
				ensureBossAttachments(m)
			end
		end
	end

	for model, rec in pairs(attachmentsByModel) do
		local root = model.Parent and model:FindFirstChild("HumanoidRootPart")
		local hp = tonumber(model:GetAttribute("Health")) or 0
		if not root or hp <= 0 then
			if rec.tail then rec.tail.Transparency = 1 end
			if rec.rightWing then rec.rightWing.Transparency = 1 end
			if rec.leftWing then rec.leftWing.Transparency = 1 end
			continue
		end

		local actionState = tostring(model:GetAttribute("ActionState") or "Idle")
		local phase = tonumber(model:GetAttribute("BossPhase")) or 1

		-- Cauda articulada do Mini Boss (balanco vivo + chicote 360 graus no Strike!)
		if rec.tail then
			rec.tail.Transparency = 0
			local whipYaw = if actionState == "Strike" then (clock * 14) elseif actionState == "Windup" then math.rad(65) else math.sin(clock * 3.4) * 0.55
			local tailPitch = math.sin(clock * 2.2) * 0.16
			rec.tail.CFrame = root.CFrame * CFrame.new(0, -1.6, 2.2) * CFrame.Angles(tailPitch, whipYaw, 0) * CFrame.new(0, 0, 5.2)
		end

		-- Asas luminosas do Boss Final (batida majestosa + abertura total e impulso aereo na Fase 2!)
		if rec.rightWing and rec.leftWing then
			rec.rightWing.Transparency = 0.06
			rec.leftWing.Transparency = 0.06
			local flapSpeed = if phase == 2 then 6.2 elseif actionState == "Strike" then 8.5 else 2.8
			local flapAmp = if phase == 2 then 0.52 else 0.28
			local spread = if phase == 2 then 1.18 else 1.0
			local flap = math.sin(clock * flapSpeed) * flapAmp

			rec.rightWing.CFrame = root.CFrame
				* CFrame.new(1.8, 2.4, 2.0)
				* CFrame.Angles(math.rad(-10), math.rad(-22) - flap, math.rad(10) + flap * 0.45)
				* CFrame.new(6.8 * spread, 1.5, 0)

			rec.leftWing.CFrame = root.CFrame
				* CFrame.new(-1.8, 2.4, 2.0)
				* CFrame.Angles(math.rad(-10), math.pi + math.rad(22) + flap, math.rad(-10) - flap * 0.45)
				* CFrame.new(6.8 * spread, 1.5, 0)
		end
	end
end)
