-- VFX em camadas por identidade de personagem (§15.12):
-- Nucleo luminoso + arcos 3D esculpidos no Blender 5.3 + ondas de choque + cones de dash + petalas.
-- Sem fumaca generica; cada personagem (Jogador, No 2, No 3, Mini Boss No 4, Boss Final No 5) tem assinatura propria.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local SakuraMeshes = require(ReplicatedStorage:WaitForChild("SakuraMeshes"))
local remotes = ReplicatedStorage:WaitForChild("RPGRemotes", 20)
local CombatVFXEvent = remotes:WaitForChild("CombatVFXEvent")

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
local streakTmpl = SakuraMeshes.createTemplate("DashStreak3D", Enum.Material.Neon, true)
local petalTmpl = SakuraMeshes.createTemplate("SakuraPetal3D", Enum.Material.Neon, true)

local activeVfxCount = 0
local MAX_ACTIVE_VFX = 75

local function canSpawnVfx(pos)
	if activeVfxCount >= MAX_ACTIVE_VFX then
		return false
	end
	local cam = Workspace.CurrentCamera
	if not cam then
		return true
	end
	return (cam.CFrame.Position - pos).Magnitude <= 235
end

local function trackDestroy(inst, delayOrTween)
	activeVfxCount += 1
	local cleaned = false
	local function done()
		if cleaned then return end
		cleaned = true
		activeVfxCount = math.max(0, activeVfxCount - 1)
		if inst and inst.Parent then
			inst:Destroy()
		end
	end
	if typeof(delayOrTween) == "Instance" and delayOrTween:IsA("Tween") then
		delayOrTween.Completed:Connect(done)
		task.delay(2.5, done)
	else
		task.delay(tonumber(delayOrTween) or 0.5, done)
	end
end

local function spawnSlashArc(pos, dir, color, scale, rollRad, duration, sweepSign)
	if not slashTmpl or not slashTmpl.template or not canSpawnVfx(pos) then
		return
	end
	local look = if typeof(dir) == "Vector3" and dir.Magnitude > 0.1 then dir.Unit else Vector3.new(0, 0, -1)
	local baseCF = CFrame.lookAt(pos, pos + look) * CFrame.Angles(0, 0, rollRad or 0)
	local sgn = sweepSign or 1

	local arc = slashTmpl.template:Clone()
	arc.Color = color
	arc.Material = Enum.Material.Neon
	arc.Transparency = 0.06
	arc.Size = slashTmpl.size * (scale * 0.78)
	arc.CFrame = baseCF * CFrame.new(0, 0, -2.4) * CFrame.Angles(0, math.rad(-48 * sgn), 0)
	arc.Parent = vfxFolder

	local goalCF = baseCF * CFrame.new(0, 0, -5.2 * scale) * CFrame.Angles(0, math.rad(54 * sgn), 0)
	local tw = TweenService:Create(arc, TweenInfo.new(duration or 0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = goalCF,
		Size = slashTmpl.size * (scale * 1.32),
		Transparency = 1,
	})
	tw:Play()
	trackDestroy(arc, tw)
end

local function spawnShockwave(pos, color, scale, duration, spinDeg)
	if not ringTmpl or not ringTmpl.template or not canSpawnVfx(pos) then
		return
	end
	local ring = ringTmpl.template:Clone()
	ring.Color = color
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.10
	ring.Size = ringTmpl.size * (scale * 0.42)
	ring.CFrame = CFrame.new(pos)
	ring.Parent = vfxFolder

	local tw = TweenService:Create(ring, TweenInfo.new(duration or 0.40, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
		Size = ringTmpl.size * (scale * 1.72),
		CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(spinDeg or 65), 0),
		Transparency = 1,
	})
	tw:Play()
	trackDestroy(ring, tw)
end

local function spawnDashStreak(pos, dir, color, scale)
	if not streakTmpl or not streakTmpl.template or not canSpawnVfx(pos) then
		return
	end
	local look = if typeof(dir) == "Vector3" and dir.Magnitude > 0.1 then dir.Unit else Vector3.new(0, 0, -1)
	local cf = CFrame.lookAt(pos, pos + look)
	local cone = streakTmpl.template:Clone()
	cone.Color = color
	cone.Material = Enum.Material.Neon
	cone.Transparency = 0.14
	cone.Size = streakTmpl.size * (scale * 0.85)
	cone.CFrame = cf * CFrame.new(0, 0, -1.5)
	cone.Parent = vfxFolder

	local tw = TweenService:Create(cone, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = cf * CFrame.new(0, 0, -7.5 * scale),
		Size = streakTmpl.size * Vector3.new(scale * 0.55, scale * 0.55, scale * 1.55),
		Transparency = 1,
	})
	tw:Play()
	trackDestroy(cone, tw)
end

local function spawnPetalBurst(pos, color, count, radius)
	if not petalTmpl or not petalTmpl.template or not canSpawnVfx(pos) then
		return
	end
	local n = math.min(count, 10)
	for i = 1, n do
		local p = petalTmpl.template:Clone()
		p.Color = color
		p.Material = Enum.Material.Neon
		p.Transparency = 0.08
		p.Size = petalTmpl.size * (1.2 + (i % 3) * 0.4)
		local ang = (i / n) * math.pi * 2 + math.random() * 0.4
		local target = pos + Vector3.new(math.cos(ang) * radius, 1.4 + math.random() * 4.8, math.sin(ang) * radius)
		p.CFrame = CFrame.new(pos) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		p.Parent = vfxFolder
		local tw = TweenService:Create(p, TweenInfo.new(0.46 + math.random() * 0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(target) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6),
			Transparency = 1,
		})
		tw:Play()
		trackDestroy(p, tw)
	end
end

local function spawnCoreFlash(pos, color, sizeStart, sizeEnd, duration, withLight)
	if not canSpawnVfx(pos) then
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
	core.Transparency = 0.08
	core.Parent = vfxFolder

	if withLight then
		local pl = Instance.new("PointLight")
		pl.Color = color
		pl.Brightness = 2.6
		pl.Range = sizeEnd * 2.2
		pl.Parent = core
	end

	local tw = TweenService:Create(core, TweenInfo.new(duration or 0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(sizeEnd, sizeEnd, sizeEnd),
		Transparency = 1,
	})
	tw:Play()
	trackDestroy(core, tw)
end

local function spawnDamageNumber(pos, color, amount, isCrit)
	if not canSpawnVfx(pos) then
		return
	end
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.CFrame = CFrame.new(pos + Vector3.new(math.random(-12, 12) * 0.12, 0, math.random(-12, 12) * 0.12))
	anchor.Parent = vfxFolder

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(if isCrit then 165 else 104, if isCrit then 56 else 36)
	bb.AlwaysOnTop = true
	bb.Parent = anchor

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = if isCrit then ("★ " .. tostring(amount) .. "!") else tostring(amount)
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextSize = if isCrit then 28 else 19
	lbl.TextColor3 = color
	lbl.TextStrokeColor3 = Color3.fromRGB(32, 12, 36)
	lbl.TextStrokeTransparency = 0.08
	lbl.Parent = bb

	local tw = TweenService:Create(anchor, TweenInfo.new(0.72, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = anchor.CFrame + Vector3.new(0, 5.2, 0),
	})
	TweenService:Create(lbl, TweenInfo.new(0.72, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
	tw:Play()
	trackDestroy(anchor, tw)
end

-- =========================================================================
-- ASSINATURAS VISUAIS UNICAS POR PERSONAGEM (§15.12)
-- =========================================================================
CombatVFXEvent.OnClientEvent:Connect(function(kind, pos, color, arg1, arg2)
	if kind == "DamageNumber" then
		spawnDamageNumber(pos, color, arg1, arg2 == true)

	-- 1) JOGADOR (Tung Tung Sahur): madeira dourada + lamina de vento branca + petalas Sakura
	elseif kind == "PlayerSlash" then
		local combo = tonumber(arg1) or 1
		local roll = ({ math.rad(-22), math.rad(26), math.rad(-8), 0 })[combo] or 0
		local sgn = if combo % 2 == 0 then -1 else 1
		spawnSlashArc(pos + Vector3.new(0, 0.5, 0), arg2, color, 1.05 + combo * 0.14, roll, 0.22, sgn)
		spawnSlashArc(pos + Vector3.new(0, 0.5, 0), arg2, Color3.fromRGB(255, 248, 252), 0.86 + combo * 0.10, roll, 0.18, sgn)
		if combo == 3 then
			spawnShockwave(pos - Vector3.new(0, 1.6, 0), Color3.fromRGB(255, 224, 168), 1.15, 0.30, 90)
		elseif combo == 4 then
			spawnCoreFlash(pos + Vector3.new(0, 0.4, 0), Color3.fromRGB(255, 232, 168), 1.8, 7.6, 0.24, true)
			spawnShockwave(pos - Vector3.new(0, 2.2, 0), Color3.fromRGB(255, 226, 152), 1.65, 0.38, 110)
			spawnShockwave(pos - Vector3.new(0, 2.1, 0), Color3.fromRGB(255, 152, 214), 1.25, 0.32, -80)
			spawnPetalBurst(pos, Color3.fromRGB(255, 198, 226), 8, 9)
		end

	elseif kind == "PlayerSpecial" then
		spawnCoreFlash(pos, Color3.fromRGB(255, 240, 250), 2.6, 11.5, 0.34, true)
		spawnShockwave(pos - Vector3.new(0, 2.2, 0), color, 2.5, 0.52, 120)
		spawnShockwave(pos - Vector3.new(0, 2.0, 0), Color3.fromRGB(255, 236, 178), 1.8, 0.42, -90)
		spawnSlashArc(pos, arg2, color, 1.95, math.rad(18), 0.34, 1)
		spawnSlashArc(pos, arg2, Color3.fromRGB(255, 246, 252), 1.75, math.rad(-26), 0.32, -1)
		spawnPetalBurst(pos, color, 10, 15)

	elseif kind == "PlayerDash" or kind == "PerfectDodge" then
		spawnDashStreak(pos, arg2, color, if kind == "PerfectDodge" then 1.3 else 1.0)
		spawnShockwave(pos - Vector3.new(0, 2.0, 0), color, 0.95, 0.28, 45)
		spawnPetalBurst(pos, color, 6, 7)

	elseif kind == "HitImpact" then
		local isCrit = arg2 == true
		spawnCoreFlash(pos, if isCrit then Color3.fromRGB(255, 238, 146) else Color3.fromRGB(255, 248, 252), 1.2, if isCrit then 7.2 else 4.2, 0.22, isCrit)
		if isCrit then
			spawnShockwave(pos, Color3.fromRGB(255, 224, 122), 1.15, 0.28, 80)
		end
		spawnPetalBurst(pos, color, if isCrit then 9 else 4, if isCrit then 10 else 5.5)

	-- 2) INIMIGO FRACO (No 2): rajada leve de petalas pastel e corte agil pequeno
	elseif kind == "EnemyWeakSlash" then
		spawnSlashArc(pos, arg2, Color3.fromRGB(255, 198, 228), 0.95, math.rad(16), 0.24, 1)
		spawnPetalBurst(pos, Color3.fromRGB(255, 186, 222), 5, 6)

	-- 3) INIMIGO FORTE (No 3): impacto pesado carmesim-madeira + onda no solo
	elseif kind == "EnemyStrongSlash" or kind == "EnemySlash" then
		spawnSlashArc(pos, arg2, Color3.fromRGB(255, 110, 168), 1.45, math.rad(-18), 0.30, 1)
		spawnShockwave(pos - Vector3.new(0, 2.8, 0), Color3.fromRGB(255, 96, 154), 1.35, 0.38, 55)
		spawnCoreFlash(pos, Color3.fromRGB(255, 142, 196), 1.4, 5.2, 0.24, false)

	-- 4) MINI BOSS (No 4): foices duplas magenta eletrico em X + chicote espiral de caudas duplas!
	elseif kind == "MiniBossDualScythe" then
		spawnSlashArc(pos, arg2, Color3.fromRGB(246, 72, 224), 2.05, math.rad(38), 0.34, 1)
		spawnSlashArc(pos, arg2, Color3.fromRGB(255, 214, 248), 2.05, math.rad(-38), 0.34, -1)
		spawnCoreFlash(pos, Color3.fromRGB(255, 118, 242), 2.0, 8.2, 0.28, true)
		spawnPetalBurst(pos, color, 8, 12)

	elseif kind == "MiniBossTailWhip" then
		spawnShockwave(pos - Vector3.new(0, 3.2, 0), Color3.fromRGB(246, 68, 218), 2.7, 0.50, 180)
		spawnShockwave(pos - Vector3.new(0, 2.8, 0), Color3.fromRGB(255, 206, 246), 1.9, 0.42, -140)
		spawnPetalBurst(pos, color, 10, 15)

	-- 5) BOSS FINAL (No 5): leque celeste triplo da alabarda + tempestade luminosa de asas/petalas!
	elseif kind == "BossTriBladeSlash" or kind == "BossAirStrike" then
		spawnCoreFlash(pos, Color3.fromRGB(255, 232, 248), 3.2, 13.5, 0.38, true)
		spawnShockwave(pos - Vector3.new(0, 4.2, 0), color, 3.3, 0.60, 140)
		spawnShockwave(pos - Vector3.new(0, 3.9, 0), Color3.fromRGB(255, 244, 252), 2.4, 0.48, -110)
		for k = -1, 1 do
			spawnSlashArc(pos, arg2, if k == 0 then Color3.fromRGB(255, 244, 252) else color, 2.45, k * math.rad(40), 0.38, if k < 0 then -1 else 1)
		end
		spawnPetalBurst(pos, color, 10, 20)

	elseif kind == "BossPhase2" then
		spawnCoreFlash(pos, Color3.fromRGB(255, 138, 224), 4.2, 24.0, 0.68, true)
		spawnShockwave(pos - Vector3.new(0, 4.0, 0), Color3.fromRGB(255, 108, 206), 4.5, 0.85, 180)
		spawnShockwave(pos - Vector3.new(0, 3.5, 0), Color3.fromRGB(255, 236, 252), 3.2, 0.68, -150)
		spawnPetalBurst(pos, Color3.fromRGB(255, 168, 234), 10, 24)

	elseif kind == "EnemyDash" then
		spawnDashStreak(pos, arg2, color, 0.9 + (tonumber(arg1) or 2) * 0.16)

	elseif kind == "EnemyTelegraph" then
		local radius = tonumber(arg1) or 10
		spawnShockwave(pos, color, radius / 6.2, 0.54, 40)

	elseif kind == "EnemyDefeat" or kind == "UpgradePulse" then
		spawnCoreFlash(pos, Color3.fromRGB(255, 236, 248), 1.8, 9.0, 0.36, true)
		spawnShockwave(pos, color, 2.1, 0.52, 95)
		spawnPetalBurst(pos, color, 10, 13)
	end
end)

localSignal.Event:Connect(function(kind, pos)
	if kind == "DoubleJump" then
		spawnShockwave(pos, Color3.fromRGB(255, 212, 238), 1.05, 0.32, 60)
		spawnPetalBurst(pos, Color3.fromRGB(255, 192, 228), 6, 6.0)
	elseif kind == "PlayerLand" then
		spawnShockwave(pos, Color3.fromRGB(255, 228, 240), 0.72, 0.24, 30)
		spawnPetalBurst(pos, Color3.fromRGB(255, 204, 232), 4, 4.5)
	end
end)
