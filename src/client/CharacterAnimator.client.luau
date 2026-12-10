-- Controlador client-side de animacoes articuladas de corpo inteiro (60 FPS) para:
-- Jogador (Tung Tung Sahur), NPC Encapuzado, Inimigos No 2-3, Mini Boss No 4 (caudas duplas articuladas)
-- e Boss Final No 5 (asas articuladas + halo runico).
-- CORRECAO ESTRUTURAL CRITICA: aplica poses via `Motor6D.C0 = BaseC0 * curTransform` com `Transform = identity`,
-- garantindo que o Animator interno do Roblox NUNCA sobrescreva nem congele os rigs articulados!
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local AnimationProfiles = require(ReplicatedStorage:WaitForChild("AnimationProfiles"))
local SakuraMeshes = require(ReplicatedStorage:WaitForChild("SakuraMeshes"))
local CombatClips = require(ReplicatedStorage:WaitForChild("CombatClips"))
local WAVES_DUR = require(ReplicatedStorage:WaitForChild("CombatConfig")).PLAYER_ABILITY.Duration or 1.55

-- Marcadores de animacao (VFX/sons sincronizados ao quadro do golpe)
local clipMarkerEvent = ReplicatedStorage:FindFirstChild("ClipMarker") or Instance.new("BindableEvent")
clipMarkerEvent.Name = "ClipMarker"
clipMarkerEvent.Parent = ReplicatedStorage

-- Segura a arma de pe (hastes/cajados) ou inclinada a frente (bastao) nos estados procedurais
local WRIST_HOLD = {
	PlayerTungTung = CFrame.Angles(math.rad(26), math.rad(-6), 0),
	EnemyWeak_N2 = CFrame.Angles(math.rad(72), 0, 0),
	EnemyStrong_N3 = CFrame.Angles(math.rad(74), 0, 0),
	MiniBoss_N4 = CFrame.Angles(math.rad(58), 0, math.rad(16)),
	FinalBoss_N5 = CFrame.Angles(math.rad(76), 0, 0),
	MysteriousQuestNPC = CFrame.identity,
}
local CLIP_STATES = { Strike = true, Special = true, Windup = true }

local animStates = {}

local tailATmpl = SakuraMeshes.createTemplate("MiniBossTailSegA", Enum.Material.SmoothPlastic, true)
local tailBTmpl = SakuraMeshes.createTemplate("MiniBossTailSegB", Enum.Material.SmoothPlastic, true)
local wingTmpl = SakuraMeshes.createTemplate("FinalBossWing", Enum.Material.Neon, true)
local haloTmpl = SakuraMeshes.createTemplate("BossRuneHalo3D", Enum.Material.Neon, true)
local npcStaffTmpl = SakuraMeshes.createTemplate("QuestNPCStaff3D", Enum.Material.SmoothPlastic, false)

local attachFolder = Workspace:FindFirstChild("DreamcoreArticulatedAttachments")
if attachFolder then
	attachFolder:Destroy()
end
attachFolder = Instance.new("Folder")
attachFolder.Name = "DreamcoreArticulatedAttachments"
attachFolder.Parent = Workspace

local function getBaseC0(motor)
	local attr = motor:GetAttribute("BaseC0")
	if typeof(attr) == "CFrame" then
		return attr
	end
	motor:SetAttribute("BaseC0", motor.C0)
	return motor.C0
end

local function getRigMotors(container)
	local root = container:FindFirstChild("HumanoidRootPart")
	local shell = container:FindFirstChild("TungTungShell") or container
	local torso = shell:FindFirstChild("Rig_Torso")
	if not root or not torso then
		return nil
	end
	local rArm = shell:FindFirstChild("Rig_RightArm")
	local lArm = shell:FindFirstChild("Rig_LeftArm")
	local pelvis = shell:FindFirstChild("Rig_Pelvis")
	local rHand = shell:FindFirstChild("Rig_RightHand")
	local lHand = shell:FindFirstChild("Rig_LeftHand")
	local hipParent = pelvis or torso
	return {
		rootPart = root,
		torso = torso,
		RootJoint = root:FindFirstChild("RigRootJoint"),
		Waist = pelvis and pelvis:FindFirstChild("RigWaist") or nil,
		Neck = torso:FindFirstChild("RigNeck"),
		LeftShoulder = torso:FindFirstChild("RigLeftShoulder"),
		RightShoulder = torso:FindFirstChild("RigRightShoulder"),
		LeftWrist = lArm and lArm:FindFirstChild("RigLeftWrist") or nil,
		RightWrist = rArm and rArm:FindFirstChild("RigRightWrist") or nil,
		LeftHip = hipParent:FindFirstChild("RigLeftHip"),
		RightHip = hipParent:FindFirstChild("RigRightHip"),
		WeaponRight = (rHand and rHand:FindFirstChild("RigWeaponMotor_Right")) or (rArm and rArm:FindFirstChild("RigWeaponMotor_Right")) or nil,
		WeaponLeft = (lHand and lHand:FindFirstChild("RigWeaponMotor_Left")) or (lArm and lArm:FindFirstChild("RigWeaponMotor_Left")) or nil,
	}
end

local function ensureEntry(model, rigKey)
	local rec = animStates[model]
	if rec then
		return rec
	end
	rec = {
		model = model,
		rigKey = rigKey,
		seed = (math.abs(model:GetAttribute("SeedOffset") or 0) * 1.73) + math.random() * 4.0,
		cur = {
			RootJoint = CFrame.identity,
			Waist = CFrame.identity,
			LeftWrist = CFrame.identity,
			RightWrist = CFrame.identity,
			Neck = CFrame.identity,
			LeftShoulder = CFrame.identity,
			RightShoulder = CFrame.identity,
			LeftHip = CFrame.identity,
			RightHip = CFrame.identity,
			WeaponRight = CFrame.identity,
			WeaponLeft = CFrame.identity,
		},
		prevState = "Idle",
		stateElapsed = 0,
		prevYaw = 0,
		smoothedTurnRate = 0,
		landTimer = 0,
		dashRecoverTimer = 0,
		wasDashing = false,
		wasAirborne = false,
		lastHitNonce = tonumber(model:GetAttribute("HitReactNonce")) or 0,
		hitReactTimer = 0,
		hitReactHeavy = false,
		combatReadyUntil = 0,
		attachments = {},
	}

	if rigKey == "MiniBoss_N4" and tailATmpl and tailBTmpl then
		for _, side in ipairs({ -1, 1 }) do
			local segA = tailATmpl.template:Clone()
			segA.Name = if side == -1 then "LeftTailSegA" else "RightTailSegA"
			segA.Size = tailATmpl.size * 1.25
			segA.Parent = attachFolder
			local segB = tailBTmpl.template:Clone()
			segB.Name = if side == -1 then "LeftTailSegB" else "RightTailSegB"
			segB.Size = tailBTmpl.size * 1.25
			segB.Parent = attachFolder
			table.insert(rec.attachments, { kind = "TailPair", side = side, segA = segA, segB = segB })
		end
	elseif rigKey == "FinalBoss_N5" then
		-- asas so na Divindade Suprema (celeste); o Rei Sakura nao tem mais as asas genericas
		local celestial = model:GetAttribute("VariantKey") == "SkyBoss" or model:GetAttribute("Biome") == "Sky"
		if celestial and wingTmpl and wingTmpl.template then
			local function wing(name)
				local w = wingTmpl.template:Clone()
				w.Name = name
				w.Size = wingTmpl.size * 1.7
				w.Color = Color3.fromRGB(255, 244, 222)
				w.Parent = attachFolder
				-- plumas de luz ao longo da asa (ligadas forte na furia)
				local pe = Instance.new("ParticleEmitter")
				pe.Name = "CelestialPlumes"
				pe.Texture = "rbxassetid://122886822363630"
				pe.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
				pe.FlipbookMode = Enum.ParticleFlipbookMode.Loop
				pe.FlipbookFramerate = NumberRange.new(18, 26)
				pe.FlipbookStartRandom = true
				pe.LightEmission = 1
				pe.LightInfluence = 0
				pe.Brightness = 4
				pe.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 214, 140))
				pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(0.5, 2.4), NumberSequenceKeypoint.new(1, 0) })
				pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.6, 0.5), NumberSequenceKeypoint.new(1, 1) })
				pe.Lifetime = NumberRange.new(0.4, 0.75)
				pe.Rate = 6
				pe.Speed = NumberRange.new(0.5, 2)
				pe.Acceleration = Vector3.new(0, 4, 0)
				pe.VelocityInheritance = 0.3
				pe.Shape = Enum.ParticleEmitterShape.Box
				pe.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
				pe.Parent = w
				return w, pe
			end
			local rw, rpe = wing("FinalBossRightWing3D")
			local lw, lpe = wing("FinalBossLeftWing3D")
			table.insert(rec.attachments, { kind = "Wings", rightWing = rw, leftWing = lw, plumes = { rpe, lpe }, celestial = true })
		end
		if haloTmpl and haloTmpl.template then
			local halo = haloTmpl.template:Clone()
			halo.Name = "FinalBossHalo3D"
			halo.Size = haloTmpl.size * 1.12
			halo.Color = Color3.fromRGB(255, 128, 218)
			halo.Parent = attachFolder
			table.insert(rec.attachments, { kind = "Halo", mesh = halo })
		end
	elseif rigKey == "MysteriousQuestNPC" and npcStaffTmpl and npcStaffTmpl.template then
		local staff = npcStaffTmpl.template:Clone()
		staff.Name = "QuestNPCStaff3D"
		staff.Size = npcStaffTmpl.size * 1.05
		staff.Parent = attachFolder
		table.insert(rec.attachments, { kind = "NPCStaff", mesh = staff })
	end

	animStates[model] = rec
	return rec
end

local function cleanupDeadAttachments()
	for model, rec in pairs(animStates) do
		if not model or not model.Parent then
			for _, att in ipairs(rec.attachments) do
				if att.segA then att.segA:Destroy() end
				if att.segB then att.segB:Destroy() end
				if att.rightWing then att.rightWing:Destroy() end
				if att.leftWing then att.leftWing:Destroy() end
				if att.mesh then att.mesh:Destroy() end
			end
			animStates[model] = nil
		end
	end
end

local function extractYaw(cf)
	local lv = cf.LookVector
	return math.atan2(-lv.X, -lv.Z)
end

local function shortestAngle(a, b)
	return (b - a + math.pi) % (math.pi * 2) - math.pi
end

local function applyMotors(motors, rec, dt, state, clock, speedNorm, comboStep, actionAlpha, lookYaw, lookPitch)
	-- Calcula velocidade angular real do giro do personagem para inclinacao natural em curvas (§3, §7)
	local curYaw = extractYaw(motors.rootPart.CFrame)
	local dYaw = shortestAngle(rec.prevYaw, curYaw) / math.max(dt, 0.008)
	rec.prevYaw = curYaw
	rec.smoothedTurnRate += (math.clamp(dYaw, -6, 6) - rec.smoothedTurnRate) * math.clamp(dt * 10, 0, 1)

	local hitStop = (tonumber(localPlayer:GetAttribute("HitStopUntil")) or 0) > os.clock()
	if hitStop then
		return
	end
	local clip = if CLIP_STATES[state] then CombatClips.find(rec.rigKey, state, comboStep) else nil
	if not clip and state == "CombatIdle" and rec.rigKey == "PlayerTungTung" then
		clip = CombatClips.GUARD_CLIP
	end
	if clip then
		local clipTime = if clip == CombatClips.GUARD_CLIP then 0 else actionAlpha * clip.duration
		local pose = CombatClips.evaluate(clip, clipTime)
		-- respiracao/olhar sobre a pose do clip
		local breathe = math.sin(clock * 3.1 + rec.seed) * 0.03
		pose.Waist = pose.Waist * CFrame.Angles(breathe, 0, 0)
		pose.Neck = pose.Neck * CFrame.Angles(math.clamp(lookPitch or 0, -0.4, 0.5) * 0.6, math.clamp(lookYaw or 0, -0.6, 0.6) * 0.5, 0)
		-- marcadores
		local clipId = tostring(clip) .. ":" .. tostring(comboStep)
		if rec.clipId ~= clipId or clipTime < (rec.clipTime or 0) - 0.01 then
			rec.clipId = clipId
			rec.clipTime = -1
			rec.firedMarkers = {}
		end
		if clip.markers then
			for idx, mk in ipairs(clip.markers) do
				if not rec.firedMarkers[idx] and clipTime >= mk.t and (rec.clipTime or -1) < mk.t + 0.25 then
					rec.firedMarkers[idx] = true
					clipMarkerEvent:Fire(rec.model, mk, rec.rigKey, state, comboStep)
				end
			end
		end
		rec.clipTime = clipTime
		local blendRate = if clip == CombatClips.GUARD_CLIP then 12 else 34
		local a = math.clamp(dt * blendRate, 0, 1)
		for k, targetCF in pairs(pose) do
			local m = motors[k]
			if m and m:IsA("Motor6D") then
				local baseC0 = getBaseC0(m)
				rec.cur[k] = rec.cur[k]:Lerp(targetCF, a)
				m.C0 = baseC0 * rec.cur[k]
				m.Transform = CFrame.identity
			end
		end
		-- finalizador do combo: giro completo (eixo Y do proprio root)
		local rj = motors.RootJoint
		if state == "Strike" and rj and rec.model and rec.model:GetAttribute("ComboFinisher") == true then
			local k = 1 - (1 - math.clamp(actionAlpha * 1.15, 0, 1)) ^ 3
			rj.C0 = CFrame.Angles(0, -2 * math.pi * k, 0) * rj.C0
		end
		return
	end
	rec.clipId = nil

	local rT, nT, lAT, rAT, lLT, rLT, wRT, wLT, blend = AnimationProfiles.evaluatePose(
		rec.rigKey,
		state,
		clock,
		rec.seed,
		speedNorm,
		comboStep,
		actionAlpha,
		lookYaw,
		lookPitch,
		rec.smoothedTurnRate
	)

	-- Transicoes rapidas em golpes/reacoes e suaves em locomocao/idle
	local fastStates = { Strike = 1.75, Special = 1.75, HitReactLight = 1.75, HitReactHeavy = 1.75, Spin = 2.6, Flourish = 3.2, Waves = 2.2, TailStrike = 2.0, Thrown = 2.4, Stunned = 1.6 }
	local effectiveBlend = blend * (fastStates[state] or 1)
	local alpha = math.clamp(dt * effectiveBlend, 0, 1)
	local targets = {
		RootJoint = rT,
		Neck = nT,
		LeftShoulder = lAT,
		RightShoulder = rAT,
		LeftHip = lLT,
		RightHip = rLT,
		WeaponRight = wRT,
		WeaponLeft = wLT,
		Waist = CFrame.identity,
		RightWrist = WRIST_HOLD[rec.rigKey] or CFrame.identity,
		LeftWrist = WRIST_HOLD[rec.rigKey] or CFrame.identity,
	}

	for k, targetCF in pairs(targets) do
		local m = motors[k]
		if m and m:IsA("Motor6D") then
			local baseC0 = getBaseC0(m)
			rec.cur[k] = rec.cur[k]:Lerp(targetCF, alpha)
			m.C0 = baseC0 * rec.cur[k]
			m.Transform = CFrame.identity
		end
	end
end

-- Anexos articulados especiais montados estritamente nas COSTAS (+Z) agora que frente = -Z!
local function updateSpecialAttachments(model, motors, rec, state, clock, isVisible)
	local torso = motors.torso
	if not torso then
		return
	end
	local phase = tonumber(model:GetAttribute("BossPhase")) or 1
	local airH = tonumber(model:GetAttribute("AirHeight")) or 0

	for _, att in ipairs(rec.attachments) do
		if att.kind == "TailPair" then
			if not isVisible then
				att.segA.Transparency = 1
				att.segB.Transparency = 1
			else
				att.segA.Transparency = 0
				att.segB.Transparency = 0
				local s = att.side
				-- Cada cauda tem fase, frequencia e amplitude proprias (nao sao copias espelhadas)
				local freq = if s == -1 then 2.6 else 3.4
				local sway = math.sin(clock * freq + s * 1.3 + rec.seed) * (if s == -1 then 0.42 else 0.30)
				local activeSide = tonumber(model:GetAttribute("TailSide")) or 1
				local isActive = (activeSide == s) and (state == "TailWindup" or state == "TailStrike" or state == "Grabbing" or state == "Stunned")
				local coil, reach, lift = 0, 0, 0
				if isActive then
					local a = math.clamp(rec.stateElapsed / (if state == "TailWindup" then 0.9 elseif state == "Stunned" then 1.4 else 0.42), 0, 1)
					if state == "TailWindup" then
						local ease = math.sin(a * math.pi * 0.5)
						coil = 0.95 * ease
						lift = 0.75 * ease + math.sin(clock * 30) * 0.05 * ease
					elseif state == "TailStrike" then
						local whip = math.sin(math.clamp(a / 0.5, 0, 1) * math.pi * 0.5)
						local back = math.clamp((a - 0.5) / 0.5, 0, 1)
						reach = 1.6 * whip * (1 - back * 0.7)
						coil = -0.9 * whip + 0.4 * back
					elseif state == "Grabbing" then
						reach = 1.2
						lift = 0.6 + math.sin(clock * 6) * 0.08
					elseif state == "Stunned" then
						coil = -0.2
						lift = -0.5 * (1 - a)
					end
				end
				local whipYaw = sway * (if isActive then 0.25 else 1) + reach * 1.15
				local baseCF = torso.CFrame
					* CFrame.new(s * 1.15, -1.65, 1.15)
					* CFrame.Angles(math.rad(14) + coil * 0.45 - lift * 0.6, (if s == -1 then math.pi else 0) + s * (math.rad(-26) + whipYaw), s * (0.18 + sway * 0.4))
				att.segA.CFrame = baseCF * CFrame.new(2.5, 0.2 + lift * 1.2, 1.3)
				local tipCurl = math.sin(clock * (freq + 1.1) + s * 1.4) * 0.42 * (if isActive then 0.3 else 1) + coil * 0.8 - reach * 0.5
				att.segB.CFrame = baseCF
					* CFrame.new(5.2, 1.3 + lift * 2.0, 2.4)
					* CFrame.Angles(tipCurl * 0.4, s * (0.45 + tipCurl), -s * 0.35)
					* CFrame.new(0.4, 1.8, 0.5)
				att.segA.Color = if isActive and state == "TailWindup" then Color3.fromRGB(255, 170, 220) else Color3.new(1, 1, 1)
			end
		elseif att.kind == "Wings" then
			if not isVisible then
				att.rightWing.Transparency = 1
				att.leftWing.Transparency = 1
				for _, pe in ipairs(att.plumes or {}) do
					pe.Rate = 0
				end
			else
				att.rightWing.Transparency = 0.05
				att.leftWing.Transparency = 0.05
				local fury = model:GetAttribute("BossFury") == true
				-- celeste: branco perolado; na furia, branco ofuscante pulsando com plumas de luz densas
				local pulse = 0.5 + 0.5 * math.sin(clock * 3.1)
				local wingColor = if fury then Color3.fromRGB(255, 255, 255):Lerp(Color3.fromRGB(255, 226, 160), pulse * 0.35)
					else Color3.fromRGB(255, 244, 222)
				att.rightWing.Color = wingColor
				att.leftWing.Color = wingColor
				if att.plumes then
					for _, pe in ipairs(att.plumes) do
						pe.Rate = if fury then 42 else 6
						pe.Brightness = if fury then 7 else 3
					end
				end
				local flapSpeed = if state == "FuryTransform" then 11 elseif phase >= 2 or airH > 2 then 6.5 elseif state == "Strike" then 8.4 elseif state == "Windup" then 4.6 else 2.2
				local flapAmp = if phase == 2 or airH > 2 then 0.58 elseif state == "Strike" then 0.70 else 0.25
				local spread = if state == "FuryTransform" or phase == 3 then 1.34 elseif phase == 2 then 1.24 elseif state == "Windup" then 1.15 else 1.0
				local flap = math.sin(clock * flapSpeed + rec.seed) * flapAmp

				-- Asas fixadas nas COSTAS (+Z) apontando para fora (+X / -X) e ligeiramente para tras (+Z)
				att.rightWing.CFrame = torso.CFrame
					* CFrame.new(1.8, 2.6, 1.85)
					* CFrame.Angles(math.rad(-10), math.rad(-22) - flap, math.rad(12) + flap * 0.45)
					* CFrame.new(7.4 * spread, 1.8, 0)

				att.leftWing.CFrame = torso.CFrame
					* CFrame.new(-1.8, 2.6, 1.85)
					* CFrame.Angles(math.rad(-10), math.pi + math.rad(22) + flap, math.rad(-12) - flap * 0.45)
					* CFrame.new(7.4 * spread, 1.8, 0)
			end
		elseif att.kind == "Halo" then
			if not isVisible then
				att.mesh.Transparency = 1
			else
				att.mesh.Transparency = if phase == 2 then 0.04 else 0.14
				local spin = clock * (if phase == 2 then 1.45 else 0.55)
				att.mesh.CFrame = torso.CFrame
					* CFrame.new(0, 6.2, 1.55)
					* CFrame.Angles(math.rad(90), 0, spin)
			end
		elseif att.kind == "NPCStaff" then
			local lArm = model:FindFirstChild("Rig_LeftArm")
			if lArm and lArm:IsA("BasePart") then
				att.mesh.Transparency = 0
				att.mesh.CFrame = lArm.CFrame * CFrame.new(-0.22, -0.45, -0.35) * CFrame.Angles(math.rad(-8), 0, math.rad(-5))
			end
		end
	end
end

local clock = 0
local cleanAcc = 0

RunService.RenderStepped:Connect(function(dt)
	local stepDt = math.min(dt, 0.05)
	clock += stepDt
	cleanAcc += stepDt
	if cleanAcc >= 2.0 then
		cleanAcc = 0
		cleanupDeadAttachments()
	end

	local camPos = if Workspace.CurrentCamera then Workspace.CurrentCamera.CFrame.Position else Vector3.zero
	local myChar = localPlayer.Character
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")

	-- 1) JOGADOR (Tung Tung Sahur): conjunto completo de locomocao + combate + reacao + derrota!
	for _, player in ipairs(Players:GetPlayers()) do
		local char = player.Character
		if not char then
			continue
		end
		-- Desativa o script padrao Animate do avatar invisivel para eliminar conflitos
		local defAnimate = char:FindFirstChild("Animate")
		if defAnimate and defAnimate:IsA("LocalScript") and not defAnimate.Disabled then
			defAnimate.Disabled = true
		end

		local motors = getRigMotors(char)
		local hum = char:FindFirstChildOfClass("Humanoid")
		if not motors or not hum then
			continue
		end
		local rec = ensureEntry(char, "PlayerTungTung")
		local vel = motors.rootPart.AssemblyLinearVelocity
		local flatSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
		local speedNorm = math.clamp(flatSpeed / 28, 0, 1)

		local humState = hum:GetState()
		local isAir = (humState == Enum.HumanoidStateType.Jumping or humState == Enum.HumanoidStateType.Freefall)
		if rec.wasAirborne and not isAir then
			rec.landTimer = 0.24
			local vfxBind = ReplicatedStorage:FindFirstChild("LocalVFXSignal")
			if vfxBind and vfxBind:IsA("BindableEvent") and player == localPlayer then
				vfxBind:Fire("PlayerLand", motors.rootPart.Position - Vector3.new(0, 2.8, 0))
			end
		end
		rec.wasAirborne = isAir
		if rec.landTimer > 0 then
			rec.landTimer = math.max(0, rec.landTimer - stepDt)
		end

		-- Detecta impacto recebido pelo jogador (HitReactNonce replicado do servidor)
		local hitNonce = tonumber(char:GetAttribute("HitReactNonce")) or 0
		if hitNonce ~= rec.lastHitNonce then
			rec.lastHitNonce = hitNonce
			rec.hitReactHeavy = (char:GetAttribute("HitReactHeavy") == true)
			rec.hitReactTimer = if rec.hitReactHeavy then 0.38 else 0.24
		end
		if rec.hitReactTimer > 0 then
			rec.hitReactTimer = math.max(0, rec.hitReactTimer - stepDt)
		end

		local actionAttr = tostring(char:GetAttribute("ClientAnimState") or "")
		local comboStep = tonumber(char:GetAttribute("ClientComboStep")) or tonumber(player:GetAttribute("ComboStep")) or 1
		local actionAlpha = tonumber(char:GetAttribute("ClientAnimAlpha")) or 0
		-- 10/12: outros jogadores veem as Ondas pelo horario de inicio replicado pelo servidor (WavesT0)
		if actionAttr == "" then
			local w0 = tonumber(char:GetAttribute("WavesT0"))
			if w0 then
				local el = workspace:GetServerTimeNow() - w0
				if el >= 0 and el < WAVES_DUR then
					actionAttr = "Waves"
					actionAlpha = el / WAVES_DUR
				end
			end
		end
		local isSprintingAttr = (char:GetAttribute("ClientIsSprinting") == true)

		if rec.wasDashing and actionAttr ~= "Dash" then
			rec.dashRecoverTimer = 0.22
		end
		rec.wasDashing = (actionAttr == "Dash")
		if rec.dashRecoverTimer > 0 then
			rec.dashRecoverTimer = math.max(0, rec.dashRecoverTimer - stepDt)
		end
		if actionAttr == "Strike" or actionAttr == "Special" then
			rec.combatReadyUntil = clock + 2.6
		end

		local state = "Idle"
		local grabbed = char:GetAttribute("GrabbedByEnemy") ~= nil
		local thrown = char:GetAttribute("ClientThrown") == true
		if hum.Health <= 0 then
			state = "Defeated"
			actionAlpha = math.clamp(rec.stateElapsed / 0.85, 0, 1)
		elseif grabbed then
			state = "Grabbed"
		elseif thrown then
			state = "Thrown"
		elseif actionAttr == "Flourish" then
			state = "Flourish"
		elseif actionAttr == "Waves" then
			state = "Waves"
		elseif actionAttr == "Dash" then
			state = "Dash"
		elseif actionAttr == "Special" then
			state = "Special"
		elseif actionAttr == "Strike" then
			state = "Strike"
		elseif actionAttr == "Recover" then
			state = "Recover"
		elseif rec.hitReactTimer > 0 then
			local dur = if rec.hitReactHeavy then 0.38 else 0.24
			state = if rec.hitReactHeavy then "HitReactHeavy" else "HitReactLight"
			actionAlpha = 1 - (rec.hitReactTimer / dur)
		elseif isAir then
			state = if vel.Y > 2 then "Jump" else "Fall"
		elseif rec.landTimer > 0 and flatSpeed < 12 then
			state = "Land"
			actionAlpha = 1 - (rec.landTimer / 0.24)
		elseif rec.dashRecoverTimer > 0 and flatSpeed < 18 then
			state = "DashRecover"
			actionAlpha = 1 - (rec.dashRecoverTimer / 0.22)
		elseif flatSpeed > 23 or (isSprintingAttr and flatSpeed > 16) then
			state = "Sprint"
		elseif flatSpeed > 13.5 then
			state = "Run"
		elseif flatSpeed > 1.0 then
			state = "Walk"
		elseif clock < rec.combatReadyUntil then
			state = "CombatIdle"
		end

		-- Ferramenta de QA (somente Studio): congela uma pose "Estado:passo:alpha"
		local qa = char:GetAttribute("QAPose")
		if type(qa) == "string" and RunService:IsStudio() then
			local qs, qn, qal = string.match(qa, "^(%a+):(%d+):([%d%.]+)$")
			if qs then
				state = qs
				comboStep = tonumber(qn) or 1
				actionAlpha = tonumber(qal) or 0
			end
		end

		if rec.prevState ~= state then
			rec.prevState = state
			rec.stateElapsed = 0
		else
			rec.stateElapsed += stepDt
		end

		local lookYaw, lookPitch = 0, 0
		local targetPos = char:GetAttribute("FocusTargetPos")
		if typeof(targetPos) == "Vector3" then
			local rel = motors.rootPart.CFrame:PointToObjectSpace(targetPos)
			lookYaw = math.atan2(-rel.X, -rel.Z) * 0.45
			lookPitch = math.atan2(rel.Y, math.max(4, Vector2.new(rel.X, rel.Z).Magnitude)) * 0.55
		end

		applyMotors(motors, rec, stepDt, state, clock, speedNorm, comboStep, actionAlpha, lookYaw, lookPitch)
	end

	-- 2) TODOS OS INIMIGOS, MINI BOSSES E BOSSES FINAIS!
	local enemiesFolder = Workspace:FindFirstChild("DreamcoreRPGEnemies")
	if enemiesFolder then
		for _, model in ipairs(enemiesFolder:GetChildren()) do
			if not model:IsA("Model") then
				continue
			end
			local motors = getRigMotors(model)
			if not motors then
				continue
			end
			if (motors.rootPart.Position - camPos).Magnitude > 360 then
				continue
			end
			local rigKey = tostring(model:GetAttribute("EnemyKey") or "EnemyWeak_N2")
			local rec = ensureEntry(model, rigKey)
			local hp = tonumber(model:GetAttribute("Health")) or 0
			local rawState = tostring(model:GetAttribute("ActionState") or "Idle")
			local isVisible = (hp > 0) or (rawState == "Defeated")

			-- Reacao real a impactos recebidos pelo inimigo
			local hitNonce = tonumber(model:GetAttribute("HitReactNonce")) or 0
			if hitNonce ~= rec.lastHitNonce then
				rec.lastHitNonce = hitNonce
				rec.hitReactHeavy = (model:GetAttribute("HitReactHeavy") == true)
				rec.hitReactTimer = if rec.hitReactHeavy then 0.36 else 0.22
			end
			if rec.hitReactTimer > 0 then
				rec.hitReactTimer = math.max(0, rec.hitReactTimer - stepDt)
			end

			local moveNorm = tonumber(model:GetAttribute("MoveSpeedNorm")) or 0
			local comboStep = tonumber(model:GetAttribute("AttackPattern")) or 1
			local airH = tonumber(model:GetAttribute("AirHeight")) or 0
			local lookPitch = tonumber(model:GetAttribute("LookPitch")) or 0

			local animState = "Idle"
			local passthrough = { SpinWindup = true, Spin = true, Dizzy = true, Cast = true, TailWindup = true, TailStrike = true, Grabbing = true, Stunned = true, FuryTransform = true }
			if rawState == "Defeated" then
				animState = "Defeated"
			elseif passthrough[rawState] then
				animState = rawState
			elseif rawState == "Windup" then
				animState = "Windup"
			elseif rawState == "Strike" then
				animState = "Strike"
			elseif rawState == "Recover" then
				animState = "Recover"
			elseif rawState == "Dash" then
				animState = "Dash"
			elseif rec.hitReactTimer > 0 then
				animState = if rec.hitReactHeavy then "HitReactHeavy" else "HitReactLight"
			elseif rawState == "Jump" or airH > 2.2 then
				animState = if airH > 4 then "Jump" else "Fall"
			elseif rawState == "Observe" then
				animState = "Observe"
			elseif rawState == "Flank" then
				animState = "Flank"
			elseif rawState == "Chase" then
				animState = if moveNorm > 0.72 then "Run" else "Walk"
			elseif rawState == "Patrol" or rawState == "Return" then
				animState = "Walk"
			end

			if rec.prevState ~= animState then
				rec.prevState = animState
				rec.stateElapsed = 0
			else
				rec.stateElapsed += stepDt
			end

			local dur = if animState == "Defeated" then 1.05
				elseif animState == "SpinWindup" then 0.75
				elseif animState == "Cast" then 0.7
				elseif animState == "TailWindup" then (if rigKey == "FinalBoss_N5" then 1.0 else 0.9)
				elseif animState == "FuryTransform" then 1.6
				elseif animState == "Stunned" then 1.4
				elseif animState == "Strike" then 0.36
				elseif animState == "Windup" then (tonumber(model:GetAttribute("WindupDur")) or 0.52)
				elseif animState == "Recover" then 0.45
				elseif animState == "HitReactHeavy" then 0.36
				elseif animState == "HitReactLight" then 0.22
				else 0.40
			local eClip = if CLIP_STATES[animState] then CombatClips.find(rigKey, animState, comboStep) else nil
			if eClip then
				dur = if animState == "Windup" then (tonumber(model:GetAttribute("WindupDur")) or 0.52) else eClip.duration
			end
			local actionAlpha = math.clamp(rec.stateElapsed / dur, 0, 1)

			if animState == "TailWindup" or animState == "TailStrike" or animState == "Grabbing" then
				comboStep = tonumber(model:GetAttribute("TailSide")) or 1
			end
			applyMotors(motors, rec, stepDt, animState, clock, moveNorm, comboStep, actionAlpha, 0, lookPitch)
			updateSpecialAttachments(model, motors, rec, animState, clock, isVisible)
		end
	end

	-- 3) NPC ENCAPUZADO DE MISSOES na Praca Central
	local worldFolder = Workspace:FindFirstChild("DreamcoreGenerated")
	local npcModel = worldFolder and worldFolder:FindFirstChild("MysteriousQuestNPC", true)
	if npcModel and npcModel:IsA("Model") then
		local motors = getRigMotors(npcModel)
		if motors then
			local rec = ensureEntry(npcModel, "MysteriousQuestNPC")
			local lookYaw, lookPitch = 0, 0
			if myRoot then
				local d = (myRoot.Position - motors.rootPart.Position).Magnitude
				if d < 36 then
					local rel = motors.rootPart.CFrame:PointToObjectSpace(myRoot.Position)
					lookYaw = math.atan2(-rel.X, -rel.Z) * 0.55
					lookPitch = math.atan2(rel.Y, math.max(3, Vector2.new(rel.X, rel.Z).Magnitude)) * 0.4
				end
			end
			applyMotors(motors, rec, stepDt, "Idle", clock, 0, 1, 0, lookYaw, lookPitch)
			updateSpecialAttachments(npcModel, motors, rec, "Idle", clock, true)
		end
	end
end)
