-- VFX em camadas por identidade de personagem (§15.12):
-- Nucleo luminoso + arcos 3D esculpidos no Blender 5.3 + ondas de choque + cones de dash + petalas.
-- Sem fumaca generica; cada personagem (Jogador, No 2, No 3, Mini Boss No 4, Boss Final No 5) tem assinatura propria.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local SakuraMeshes = require(ReplicatedStorage:WaitForChild("SakuraMeshes"))
local remotes = ReplicatedStorage:WaitForChild("RPGRemotes", 20)
local CombatVFXEvent = remotes:WaitForChild("CombatVFXEvent")

local InkDash = require(ReplicatedStorage:WaitForChild("InkDash"))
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
	-- V40: arcos menores e translucidos (antes eram placas neon opacas que cobriam a tela)
	arc.Transparency = 0.38
	arc.Size = slashTmpl.size * (scale * 0.5)
	arc.CFrame = baseCF * CFrame.new(0, 0, -1.8) * CFrame.Angles(0, math.rad(-48 * sgn), 0)
	arc.Parent = vfxFolder

	local goalCF = baseCF * CFrame.new(0, 0, -3.4 * scale) * CFrame.Angles(0, math.rad(54 * sgn), 0)
	local tw = TweenService:Create(arc, TweenInfo.new(duration or 0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = goalCF,
		Size = slashTmpl.size * (scale * 0.82),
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
	ring.Transparency = 0.32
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
	cone.Transparency = 0.5
	cone.Size = streakTmpl.size * (scale * 0.5)
	cone.CFrame = cf * CFrame.new(0, 0, -1.5)
	cone.Parent = vfxFolder

	local tw = TweenService:Create(cone, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = cf * CFrame.new(0, 0, -5 * scale),
		Size = streakTmpl.size * Vector3.new(scale * 0.3, scale * 0.3, scale * 0.95),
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
-- V41: estes eventos agora sao desenhados pelo CombatVFXV41 (marcadores de animacao + VFXKit)
local V41_HANDLED = {
	DamageNumber = true, PlayerSlash = true, PlayerSpecial = true, HitImpact = true, PlayerDash = true, PerfectDodge = true,
	EnemyWeakSlash = true, EnemyStrongSlash = true, EnemySlash = true, MiniBossDualScythe = true,
	BossTriBladeSlash = true, BossAirStrike = true, EnemyDefeat = true,
}
CombatVFXEvent.OnClientEvent:Connect(function(kind, pos, color, arg1, arg2)
	if V41_HANDLED[kind] then
		return
	end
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
		-- inimigos com esqueleto: o dash de tinta e tocado pelo SkinnedEnemies (segue o corpo suavizado);
		-- os demais (rig classico) usam o mesmo dash de tinta aqui
		local m, md = nil, 8
		local ef = Workspace:FindFirstChild("DreamcoreRPGEnemies")
		for _, c in ipairs(if ef then ef:GetChildren() else {}) do
			local cr = c:FindFirstChild("HumanoidRootPart")
			if cr and (cr.Position - pos).Magnitude < md then
				m, md = c, (cr.Position - pos).Magnitude
			end
		end
		if m and not m:GetAttribute("Skin") then
			local r = m:FindFirstChild("HumanoidRootPart")
			if r then
				InkDash.run({ getCF = function() return if r.Parent then r.CFrame * CFrame.new(0, -r.Size.Y * 0.5, 0) else nil end,
					H = r.Size.Y * 1.6, dur = 0.3, setHidden = function(on) InkDash.hideClassic(m, on) end })
			end
		end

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

-- =========================================================================
-- V40: VFX das novas habilidades (cada personagem com linguagem visual propria)
-- Jogador: ambar/dourado ressonante | N.2: verde-rosa de broto | N.3: petalas magenta | N.4: raizes vinho | N.5: rosa celeste / furia carmesim
-- =========================================================================
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local function basePart(shape, color, material, transparency)
	local p = Instance.new("Part")
	p.Shape = shape or Enum.PartType.Block
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = material or Enum.Material.Neon
	p.Color = color
	p.Transparency = transparency or 0
	return p
end

-- Marcador de area no chao: borda nitida + preenchimento que cresce ate o fim da antecipacao
local function spawnGroundTelegraph(pos, color, radius, duration)
	if not canSpawnVfx(pos) then return end
	local edge = basePart(Enum.PartType.Cylinder, color, Enum.Material.Neon, 0.35)
	edge.Size = Vector3.new(0.12, radius * 2, radius * 2)
	edge.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2)
	edge.Parent = vfxFolder
	local fill = basePart(Enum.PartType.Cylinder, color, Enum.Material.Neon, 0.55)
	fill.Size = Vector3.new(0.14, 0.5, 0.5)
	fill.CFrame = edge.CFrame
	fill.Parent = vfxFolder
	local tw = TweenService:Create(fill, TweenInfo.new(duration, Enum.EasingStyle.Linear), { Size = Vector3.new(0.14, radius * 2, radius * 2), Transparency = 0.4 })
	tw:Play()
	trackDestroy(fill, duration + 0.05)
	trackDestroy(edge, duration + 0.05)
end

-- Onda crescente de energia que viaja para frente (Ressonancia Tung)
local function spawnTravelingWave(origin, dir, color, accent, speed, range, scale, sideRoll)
	if not slashTmpl or not slashTmpl.template or not canSpawnVfx(origin) then return end
	local look = Vector3.new(dir.X, 0, dir.Z)
	look = if look.Magnitude > 0.05 then look.Unit else Vector3.new(0, 0, -1)
	local startCF = CFrame.lookAt(origin, origin + look) * CFrame.Angles(0, 0, sideRoll or 0)
	local duration = range / speed
	local arc = slashTmpl.template:Clone()
	arc.Color = color
	arc.Material = Enum.Material.Neon
	arc.Transparency = 0.05
	arc.Size = slashTmpl.size * Vector3.new(scale * 1.15, scale * 2.2, scale * 0.75)
	arc.CFrame = startCF * CFrame.new(0, 0, -2)
	arc.Parent = vfxFolder
	local inner = slashTmpl.template:Clone()
	inner.Color = accent
	inner.Material = Enum.Material.Neon
	inner.Transparency = 0.15
	inner.Size = arc.Size * 0.62
	inner.CFrame = arc.CFrame * CFrame.new(0, 0, 0.6)
	inner.Parent = vfxFolder
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 14
	light.Brightness = 1.6
	light.Parent = arc
	local goal = startCF * CFrame.new(0, 0, -range)
	local tw = TweenService:Create(arc, TweenInfo.new(duration, Enum.EasingStyle.Linear), { CFrame = goal, Size = arc.Size * 1.35, Transparency = 0.85 })
	local tw2 = TweenService:Create(inner, TweenInfo.new(duration, Enum.EasingStyle.Linear), { CFrame = goal * CFrame.new(0, 0, 0.6), Size = inner.Size * 1.2, Transparency = 1 })
	tw:Play()
	tw2:Play()
	trackDestroy(arc, tw)
	trackDestroy(inner, tw2)
	-- rastro de lascas ambar no chao (curto, sem trilha permanente)
	task.spawn(function()
		for i = 1, 4 do
			task.wait(duration / 5)
			local p = startCF * CFrame.new(0, -1.6, -range * i / 5)
			spawnCoreFlash(p.Position, accent, 0.8, 3.2, 0.25, false)
		end
	end)
end

-- Esferas de petalas em voo (visual local; colisao e dano sao do servidor)
local function spawnPetalOrb(origin, color, speed, travelVec)
	if not canSpawnVfx(origin) then return end
	local orb = basePart(Enum.PartType.Ball, color, Enum.Material.Neon, 0.15)
	orb.Size = Vector3.new(2.2, 2.2, 2.2)
	orb.CFrame = CFrame.new(origin)
	orb.Parent = vfxFolder
	local shell = basePart(Enum.PartType.Ball, Color3.fromRGB(255, 220, 240), Enum.Material.ForceField, 0.2)
	shell.Size = Vector3.new(3.4, 3.4, 3.4)
	shell.CFrame = orb.CFrame
	shell.Parent = vfxFolder
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 12
	light.Brightness = 2
	light.Parent = orb
	local dur = travelVec.Magnitude / math.max(1, speed)
	local t0 = os.clock()
	activeVfxCount += 1
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		if t >= dur or not orb.Parent then
			conn:Disconnect()
			activeVfxCount = math.max(0, activeVfxCount - 1)
			orb:Destroy()
			shell:Destroy()
			return
		end
		local p = origin + travelVec * (t / dur)
		orb.CFrame = CFrame.new(p) * CFrame.Angles(t * 6, t * 9, 0)
		shell.CFrame = CFrame.new(p) * CFrame.Angles(-t * 4, 0, t * 7)
	end)
	-- servidor explode antes de 'dur' quando acerta algo; o visual some no evento de explosao
	orb:SetAttribute("PetalOrb", true)
end

local activeZones = {}
local function clearOrbsNear(pos)
	for _, c in ipairs(vfxFolder:GetChildren()) do
		if c:GetAttribute("PetalOrb") and (c.Position - pos).Magnitude < 9 then
			c.Transparency = 1
			local s = c:FindFirstChildOfClass("PointLight")
			if s then s.Enabled = false end
		end
	end
end

-- Zona persistente de chuva de petalas: limite claro + duracao visivel (anel que se fecha) + petalas caindo
local function spawnPetalZone(center, color, radius, duration)
	clearOrbsNear(center)
	spawnShockwave(center + Vector3.new(0, 0.4, 0), color, radius / 5, 0.45, 90)
	spawnPetalBurst(center + Vector3.new(0, 1, 0), color, 10, radius)
	spawnCoreFlash(center + Vector3.new(0, 1.2, 0), Color3.fromRGB(255, 236, 246), 2, radius * 1.1, 0.3, true)
	local edge = basePart(Enum.PartType.Cylinder, color, Enum.Material.Neon, 0.25)
	edge.Size = Vector3.new(0.1, radius * 2, radius * 2)
	edge.CFrame = CFrame.new(center + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	edge.Parent = vfxFolder
	local floor = basePart(Enum.PartType.Cylinder, Color3.fromRGB(120, 30, 80), Enum.Material.SmoothPlastic, 0.6)
	floor.Size = Vector3.new(0.08, radius * 1.96, radius * 1.96)
	floor.CFrame = edge.CFrame * CFrame.new(0.02, 0, 0)
	floor.Parent = vfxFolder
	local timer = basePart(Enum.PartType.Cylinder, Color3.fromRGB(255, 240, 248), Enum.Material.Neon, 0.3)
	timer.Size = Vector3.new(0.13, radius * 2, radius * 2)
	timer.CFrame = edge.CFrame
	timer.Parent = vfxFolder
	TweenService:Create(timer, TweenInfo.new(duration, Enum.EasingStyle.Linear), { Size = Vector3.new(0.13, 0.4, 0.4) }):Play()
	trackDestroy(edge, duration + 0.1)
	trackDestroy(floor, duration + 0.1)
	trackDestroy(timer, duration + 0.1)
	local zone = { untilT = os.clock() + duration }
	table.insert(activeZones, zone)
	task.spawn(function()
		while os.clock() < zone.untilT do
			if petalTmpl and petalTmpl.template and activeVfxCount < MAX_ACTIVE_VFX - 10 then
				local ang = math.random() * math.pi * 2
				local r = math.sqrt(math.random()) * radius
				local top = center + Vector3.new(math.cos(ang) * r, 9 + math.random() * 3, math.sin(ang) * r)
				local p = petalTmpl.template:Clone()
				p.Color = color
				p.Material = Enum.Material.Neon
				p.Transparency = 0.1
				p.Size = petalTmpl.size * (1.4 + math.random())
				p.CFrame = CFrame.new(top) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
				p.Parent = vfxFolder
				local tw = TweenService:Create(p, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.In), {
					CFrame = CFrame.new(Vector3.new(top.X + math.random(-2, 2), center.Y + 0.3, top.Z + math.random(-2, 2))) * CFrame.Angles(math.random() * 6, math.random() * 6, 0),
					Transparency = 0.6,
				})
				tw:Play()
				trackDestroy(p, tw)
			end
			task.wait(0.12)
		end
	end)
end

-- Ciclone do N.2: anel fino de vento verde-rosa + galhos/petalas orbitando (leitura clara do raio sem cobrir a tela)
local function spawnSpinCyclone(model, color, radius, duration)
	local root = model and model:FindFirstChild("HumanoidRootPart")
	if not root or not ringTmpl or not ringTmpl.template then return end
	local function ringPart(diam, c, alpha)
		local r = ringTmpl.template:Clone()
		r.Color = c
		r.Material = Enum.Material.Neon
		r.Transparency = 1
		r.Size = Vector3.new(diam, ringTmpl.size.Y * 0.35, diam)
		r.Parent = vfxFolder
		return r, alpha
	end
	local ringA, aA = ringPart(radius * 2, Color3.fromRGB(176, 255, 196):Lerp(color, 0.5), 0.55)
	local ringB, aB = ringPart(radius * 1.3, color, 0.68)
	local orbiters = {}
	if petalTmpl and petalTmpl.template then
		for i = 1, 8 do
			local p = petalTmpl.template:Clone()
			p.Color = if i % 3 == 0 then Color3.fromRGB(120, 86, 60) else color
			p.Material = if i % 3 == 0 then Enum.Material.Wood else Enum.Material.Neon
			p.Size = petalTmpl.size * (if i % 3 == 0 then 3.2 else 2.4)
			p.Parent = vfxFolder
			orbiters[i] = p
		end
	end
	local t0 = os.clock()
	activeVfxCount += 2 + #orbiters
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		if t >= duration or not root.Parent then
			conn:Disconnect()
			activeVfxCount = math.max(0, activeVfxCount - 2 - #orbiters)
			for _, x in ipairs({ ringA, ringB }) do
				TweenService:Create(x, TweenInfo.new(0.25), { Transparency = 1 }):Play()
			end
			task.delay(0.3, function()
				ringA:Destroy(); ringB:Destroy()
				for _, o in ipairs(orbiters) do o:Destroy() end
			end)
			return
		end
		local fade = math.clamp(t / 0.25, 0, 1) * math.clamp((duration - t) / 0.3, 0, 1)
		local base = root.Position - Vector3.new(0, root.Size.Y * 0.4, 0)
		ringA.CFrame = CFrame.new(base + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, t * 12, 0)
		ringB.CFrame = CFrame.new(base + Vector3.new(0, 1.8, 0)) * CFrame.Angles(0.1, -t * 16, 0)
		ringA.Transparency = 1 - (1 - aA) * fade
		ringB.Transparency = 1 - (1 - aB) * fade
		for i, o in ipairs(orbiters) do
			local ang = t * 11 + i * (math.pi * 2 / #orbiters)
			local r = radius * (0.55 + 0.35 * ((i % 2) * 0.5 + 0.5))
			o.CFrame = CFrame.new(base + Vector3.new(math.cos(ang) * r, 1 + (i % 3) * 0.9 + math.sin(t * 6 + i) * 0.4, math.sin(ang) * r)) * CFrame.Angles(t * 7, ang, 0)
			o.Transparency = 1 - fade * 0.9
		end
	end)
end

-- Garra/cauda prendendo + linha de tensao, e impacto ao bater em arvore
local function spawnGrabCue(pos, color, dir)
	spawnCoreFlash(pos + Vector3.new(0, 4, 0), color, 1.5, 7, 0.35, true)
	spawnDashStreak(pos + Vector3.new(0, 3, 0), dir, color, 1.3)
end

-- Auras do evento Aurora (intensidade por hierarquia) e da Furia do chefe
local AURA_TEX = "rbxasset://textures/particles/sparkles_main.dds"
local auraState = {}
local function ensureAura(model, kind, tier)
	local torso = model:FindFirstChild("Rig_Torso", true)
	if not torso then return end
	auraState[model] = auraState[model] or {}
	local st = auraState[model]
	if st[kind] then return end
	local holder = Instance.new("Attachment")
	holder.Name = "Aura_" .. kind
	holder.Parent = torso
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = AURA_TEX
	pe.LightEmission = if kind == "Fury" then 0.15 else 0.75
	pe.LightInfluence = 0
	pe.Speed = NumberRange.new(1.2, 3.2)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Acceleration = Vector3.new(0, if kind == "Fury" then 4.5 else 2.2, 0)
	pe.Lifetime = NumberRange.new(0.6, 1.3)
	pe.Drag = 1.5
	local okQ, quality = pcall(function() return UserSettings().GameSettings.SavedQualityLevel.Value end)
	quality = if okQ then quality else 0
	local lowQ = quality > 0 and quality <= 4
	if kind == "Aurora" then
		local cA, cB = Color3.fromRGB(176, 92, 255), Color3.fromRGB(96, 230, 214)
		pe.Color = ColorSequence.new(cA, cB)
		pe.Rate = (({ [2] = 4, [3] = 7, [4] = 12, [5] = 18 })[tier] or 5) * (if lowQ then 0.5 else 1)
		local sz = ({ [2] = 0.5, [3] = 0.7, [4] = 1.0, [5] = 1.3 })[tier] or 0.6
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, sz), NumberSequenceKeypoint.new(1, 0) })
		pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
		if tier >= 4 then
			local pl = Instance.new("PointLight")
			pl.Color = cA
			pl.Range = 10 + tier * 2
			pl.Brightness = 0.8
			pl.Parent = holder
		end
	else
		-- Furia HD: chamas em flipbook envolvendo todo o corpo (bracos, pernas, cabeca e arma), fluidas e sem fumaca.
		-- Divindade Suprema: luz celeste branco-dourada; Rei Sakura: chama rosa-carmesim.
		local sky = model:GetAttribute("Biome") == "Sky"
		local cCore = if sky then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(255, 220, 236)
		local cA = if sky then Color3.fromRGB(255, 236, 190) else Color3.fromRGB(255, 50, 120)
		local cB = if sky then Color3.fromRGB(255, 196, 110) else Color3.fromRGB(120, 0, 40)
		for _, part in ipairs(model:GetDescendants()) do
			if part:IsA("BasePart") and part.Name:sub(1, 4) == "Rig_" and part.Transparency < 0.9 then
				local big = part.Name == "Rig_Torso" or part.Name == "Rig_Head"
				local fl = Instance.new("ParticleEmitter")
				fl.Name = "FuryFlameHD"
				fl.Texture = if sky then "rbxassetid://122886822363630" else "rbxassetid://76209386335632"
				fl.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
				fl.FlipbookMode = Enum.ParticleFlipbookMode.Loop
				fl.FlipbookFramerate = NumberRange.new(20, 28)
				fl.FlipbookStartRandom = true
				fl.LightEmission = 1
				fl.LightInfluence = 0
				fl.Brightness = if sky then 5 else 3
				fl.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, cCore), ColorSequenceKeypoint.new(0.3, cA), ColorSequenceKeypoint.new(1, cB) })
				local s = math.clamp(part.Size.Magnitude * (if big then 0.45 else 0.55), 1.2, 4.5)
				fl.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, s * 0.7), NumberSequenceKeypoint.new(0.5, s), NumberSequenceKeypoint.new(1, s * 0.25) })
				fl.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.6, 0.5), NumberSequenceKeypoint.new(1, 1) })
				fl.Lifetime = NumberRange.new(0.3, 0.55)
				fl.Rate = (if big then 18 else 10) * (if lowQ then 0.5 else 1)
				fl.Speed = NumberRange.new(0.5, 1.5)
				fl.Acceleration = Vector3.new(0, 9, 0)
				fl.VelocityInheritance = 0.35
				fl.Rotation = NumberRange.new(-12, 12)
				fl.RotSpeed = NumberRange.new(-25, 25)
				fl.Shape = Enum.ParticleEmitterShape.Box
				fl.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
				fl.Parent = part
			end
		end
		pe.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, cA), ColorSequenceKeypoint.new(1, cB) })
		pe.LightEmission = 1
		pe.Rate = if lowQ then 8 else 14
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
		pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
		local pl = Instance.new("PointLight")
		pl.Color = cA
		pl.Range = 22
		pl.Brightness = 1.8
		pl.Parent = holder
		-- olhos mais brilhantes
		local head = model:FindFirstChild("Rig_Head", true)
		if head then
			for _, sx in ipairs({ -0.32, 0.32 }) do
				local eye = basePart(Enum.PartType.Ball, if sky then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(255, 60, 90), Enum.Material.Neon, 0)
				eye.Name = "FuryEye"
				eye.Size = Vector3.new(0.38, 0.22, 0.2)
				eye.Massless = true
				eye.CFrame = head.CFrame * CFrame.new(sx * head.Size.X, head.Size.Y * 0.08, -head.Size.Z * 0.44) -- embutido no rosto, nao flutuando
				local w = Instance.new("WeldConstraint")
				w.Part0 = head
				w.Part1 = eye
				w.Parent = eye
				eye.Anchored = false
				eye.Parent = head
			end
		end
	end
	pe.Parent = holder
	st[kind] = holder
end
local function removeAura(model, kind)
	local st = auraState[model]
	if st and st[kind] then
		st[kind]:Destroy()
		st[kind] = nil
		if kind == "Fury" then
			for _, d in ipairs(model:GetDescendants()) do
				if d.Name == "FuryEye" or d.Name == "FuryFlameHD" then d:Destroy() end
			end
		end
	end
end

task.spawn(function()
	while true do
		local enemies = Workspace:FindFirstChild("DreamcoreRPGEnemies")
		local cam = Workspace.CurrentCamera
		if enemies and cam then
			for _, m in ipairs(enemies:GetChildren()) do
				local root = m:FindFirstChild("HumanoidRootPart")
				local alive = (tonumber(m:GetAttribute("Health")) or 0) > 0
				local near = root and (root.Position - cam.CFrame.Position).Magnitude < 220
				local tier = tonumber(m:GetAttribute("EnemyTier")) or 2
				if alive and near and m:GetAttribute("AuroraAura") == true then
					ensureAura(m, "Aurora", tier)
				else
					removeAura(m, "Aurora")
				end
				if alive and near and m:GetAttribute("BossFury") == true then
					ensureAura(m, "Fury", tier)
				else
					removeAura(m, "Fury")
				end
			end
		end
		for m in pairs(auraState) do
			if not m.Parent then auraState[m] = nil end
		end
		task.wait(0.5)
	end
end)

local function enemyModelNear(pos)
	local enemies = Workspace:FindFirstChild("DreamcoreRPGEnemies")
	if not enemies then return nil end
	local best, bd = nil, 6
	for _, m in ipairs(enemies:GetChildren()) do
		local r = m:FindFirstChild("HumanoidRootPart")
		if r then
			local d = (Vector3.new(r.Position.X, 0, r.Position.Z) - Vector3.new(pos.X, 0, pos.Z)).Magnitude
			if d < bd then best, bd = m, d end
		end
	end
	return best
end

CombatVFXEvent.OnClientEvent:Connect(function(kind, pos, color, arg1, arg2)
	if typeof(pos) ~= "Vector3" then return end
	if kind == "PlayerWaves" then
		-- 09/12: Ondas [R] refeitas no estilo dos cortes do Tung Tung (meia-lua com nucleo branco quente + halo + rastro):
		-- tres cortes que nascem da arma, abrem em leque (direita, esquerda, centro) e CURVAM ate o alvo, seguindo-o
		local ab = require(ReplicatedStorage:WaitForChild("CombatConfig")).PLAYER_ABILITY
		local VK = require(ReplicatedStorage:WaitForChild("VFXKit"))
		local info = if typeof(arg2) == "table" then arg2 else { dir = arg2 }
		local dir = if typeof(info.dir) == "Vector3" then info.dir else Vector3.new(0, 0, -1)
		local goal0 = if typeof(info.goal) == "Vector3" then info.goal else pos + dir * ab.WaveRange * 0.8
		local tModel = if typeof(info.target) == "Instance" then info.target else nil
		local warm = Color3.fromRGB(255, 214, 148)
		local pink = Color3.fromRGB(255, 160, 214)
		spawnShockwave(pos - Vector3.new(0, 2.4, 0), ab.Color, 1.1, 0.4, 60)
		VK.emit("Petals", pos + dir * 2, 10, pink)
		for w = 1, (tonumber(arg1) or 3) do
			task.delay((w - 1) * ab.WaveInterval + 0.16, function()
				local side = if w == 1 then 1 elseif w == 2 then -1 else 0
				local roll = if w == 1 then math.rad(38) elseif w == 2 then math.rad(-38) else math.rad(90)
				local start = pos + Vector3.new(0, 1.2, 0) + dir * 2.5
				local function goalNow()
					local r = tModel and tModel.Parent and tModel:FindFirstChild("HumanoidRootPart")
					if r and r:IsA("BasePart") then
						return r.Position + Vector3.new(0, math.min(3, r.Size.Y * 0.2), 0)
					end
					return goal0 + Vector3.new(0, 1.2, 0)
				end
				local dist = (goalNow() - start).Magnitude
				local dur = math.clamp(dist / ab.WaveSpeed, 0.22, 0.9)
				local right = dir:Cross(Vector3.yAxis)
				right = if right.Magnitude > 0.01 then right.Unit else Vector3.xAxis
				local ctrl = start + dir * dist * 0.45 + right * side * dist * 0.38 + Vector3.new(0, 1.5 + (if side == 0 then 2 else 0), 0)
				local prevP = start
				local col = if w == 2 then pink else warm
				spawnCoreFlash(start, ab.Accent, 1, 4.5, 0.18, w == 3)
				VK.travelCrescent({
					color = col, accent = if w == 2 then warm else pink, radius = if w == 3 then 4.4 else 3.6, duration = dur,
					emitKey = "Petals", emitCount = 1, trailLife = 0.26,
					getCF = function(a)
						local g = goalNow()
						local u = 1 - (1 - a) ^ 1.35
						local p = start:Lerp(ctrl, u):Lerp(ctrl:Lerp(g, u), u)
						local tan = p - prevP
						prevP = p
						if tan.Magnitude < 0.01 then
							tan = (g - start)
						end
						return CFrame.lookAt(p, p + tan.Unit) * CFrame.Angles(0, 0, roll)
					end,
					onDone = function(cf)
						local hp = cf.Position
						VK.impact(hp, col, if w == 3 then 1.5 else 1.1, dir)
						VK.crescent(CFrame.lookAt(hp, hp + dir) * CFrame.Angles(0, 0, roll), if w == 3 then 5.5 else 4.2, col, { duration = 0.26, line = w == 3 })
						if w == 3 then
							VK.shockRing(hp - Vector3.new(0, 1.5, 0), 9, col, 0.4)
							VK.emit("Petals", hp, 14, pink)
						end
					end,
				})
			end)
		end
	elseif kind == "ComboFinisher" then
		spawnShockwave(pos - Vector3.new(0, 2.6, 0), color, 0.9, 0.3, 120)
		spawnCoreFlash(pos + Vector3.new(0, 3, 0), Color3.fromRGB(255, 244, 214), 1, 5, 0.25, false)
	elseif kind == "ComboFinisherImpact" then
		local r = tonumber(arg1) or 14
		spawnShockwave(pos - Vector3.new(0, 2.6, 0), color, r / 4.5, 0.5, 160)
		spawnShockwave(pos - Vector3.new(0, 2.4, 0), Color3.fromRGB(255, 244, 214), r / 7, 0.35, -90)
		spawnCoreFlash(pos, color, 2, r * 0.9, 0.3, true)
	elseif kind == "EnemySpinTelegraph" then
		spawnGroundTelegraph(pos, color, tonumber(arg1) or 8, if typeof(arg2) == "Vector3" then arg2.X else 0.75)
	elseif kind == "EnemySpin" then
		spawnSpinCyclone(enemyModelNear(pos), color, tonumber(arg1) or 8, if typeof(arg2) == "Vector3" then arg2.X else 4)
	elseif kind == "PetalOrbCharge" then
		spawnCoreFlash(pos + Vector3.new(0, 1.5, 0), color, 0.5, 3.2, tonumber(arg1) or 0.7, true)
		spawnPetalBurst(pos + Vector3.new(0, 2, 0), color, 6, 2.5)
	elseif kind == "PetalOrbLaunch" then
		spawnPetalOrb(pos, color, tonumber(arg1) or 44, if typeof(arg2) == "Vector3" then arg2 else Vector3.new(0, 0, -40))
	elseif kind == "PetalOrbExplode" then
		spawnPetalZone(pos, color, tonumber(arg1) or 9, if typeof(arg2) == "Vector3" then arg2.X else 4)
	elseif kind == "TailTelegraph" then
		local isGrab = typeof(arg2) == "Vector3" and arg2.Y > 0.5
		local m = enemyModelNear(pos)
		local root = m and m:FindFirstChild("HumanoidRootPart")
		if root then
			local side = tonumber(arg1) or 1
			local p = (root.CFrame * CFrame.new(side * 4, 3, 2)).Position
			spawnCoreFlash(p, if isGrab then Color3.fromRGB(255, 236, 120) else color, 0.6, 3.8, typeof(arg2) == "Vector3" and arg2.X or 0.9, true)
		end
	elseif kind == "TailLash" then
		local m = enemyModelNear(pos)
		local root = m and m:FindFirstChild("HumanoidRootPart")
		local look = if typeof(arg2) == "Vector3" then arg2 else Vector3.new(0, 0, -1)
		local side = tonumber(arg1) or 1
		spawnSlashArc(pos + Vector3.new(0, 1.5, 0), look, Color3.fromRGB(140, 40, 70):Lerp(color, 0.5), 2.2, math.rad(side * 70), 0.3, side)
		if root then
			spawnPetalBurst(root.Position + look * 10, color, 8, 6)
		end
	elseif kind == "TailInterrupt" then
		spawnCoreFlash(pos + Vector3.new(0, 3, 0), Color3.fromRGB(255, 255, 255), 1, 9, 0.3, true)
		spawnShockwave(pos, Color3.fromRGB(255, 236, 160), 1.6, 0.4, 200)
		spawnPetalBurst(pos + Vector3.new(0, 3, 0), Color3.fromRGB(110, 60, 40), 10, 7)
	elseif kind == "GrabStart" or kind == "BossGrabTelegraph" then
		spawnGrabCue(pos, if kind == "BossGrabTelegraph" then Color3.fromRGB(255, 236, 120) else color, if typeof(arg2) == "Vector3" then arg2 else Vector3.new(0, 0, -1))
	elseif kind == "ThrowLaunch" then
		spawnDashStreak(pos + Vector3.new(0, 4, 0), arg2, color, 1.8)
	elseif kind == "ThrowImpact" then
		spawnCoreFlash(pos, Color3.fromRGB(255, 240, 220), 1, 8, 0.3, true)
		spawnPetalBurst(pos, Color3.fromRGB(255, 190, 220), 10, 6)
	elseif kind == "BossFury" then
		local dur = tonumber(arg1) or 1.6
		spawnCoreFlash(pos, Color3.fromRGB(30, 0, 12), 3, 22, dur * 0.6, false)
		task.delay(dur * 0.55, function()
			spawnShockwave(pos - Vector3.new(0, 5, 0), Color3.fromRGB(220, 20, 60), 4.0, 0.7, 240)
			spawnCoreFlash(pos, Color3.fromRGB(255, 50, 80), 4, 30, 0.45, true)
			local lp = Players.LocalPlayer
			local root = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
			if root and (root.Position - pos).Magnitude < 120 then
				local cc = Instance.new("ColorCorrectionEffect")
				cc.TintColor = Color3.fromRGB(255, 170, 180)
				cc.Contrast = 0.2
				cc.Saturation = -0.15
				cc.Parent = game:GetService("Lighting")
				TweenService:Create(cc, TweenInfo.new(1.4), { TintColor = Color3.new(1, 1, 1), Contrast = 0, Saturation = 0 }):Play()
				task.delay(1.5, function() cc:Destroy() end)
			end
		end)
	end
end)
