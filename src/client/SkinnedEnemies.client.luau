-- Inimigos rigados (MeshPart com Bones) — visual 100% no cliente.
-- O servidor so move um HumanoidRootPart invisivel e publica atributos (Act/ActT/ActS, ActionState, MoveSpeedNorm,
-- Strafe, Engaged, HitReactNonce). Aqui: clone da skin, locomocao procedural, golpes de EnemyMoves, asas/cauda/capa/
-- mandibula procedurais, arma presa ao osso da mao, aura e VFX de assinatura de cada inimigo (EnemyStyles).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local EnemyMoves = require(ReplicatedStorage:WaitForChild("EnemyMoves"))
local EnemyStyles = require(ReplicatedStorage:WaitForChild("EnemyStyles"))
local VFXKit = require(ReplicatedStorage:WaitForChild("VFXKit"))
local TEX = VFXKit.TEX

local Moves = EnemyMoves.Moves
local rad = math.rad
local sin, cos, abs, clamp = math.sin, math.cos, math.abs, math.clamp

local enemiesFolder = Workspace:WaitForChild("DreamcoreRPGEnemies", 120)
local skinsFolder = ReplicatedStorage:WaitForChild("EnemySkins", 120)
if not enemiesFolder or not skinsFolder then
	return
end

local function serverNow()
	return Workspace:GetServerTimeNow()
end

local live = {} -- [model] = state

---------------------------------------------------------------------------
-- utilidades
---------------------------------------------------------------------------
local function arcRotation(a: Vector3, b: Vector3): CFrame
	-- menor rotacao que leva a direcao a em b
	local d = a:Dot(b)
	if d > 0.9999 then
		return CFrame.identity
	end
	local axis = a:Cross(b)
	if axis.Magnitude < 1e-5 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(clamp(d, -1, 1)))
end

local function eul(v): CFrame
	return CFrame.fromEulerAnglesYXZ(rad(v[1]), rad(v[2]), rad(v[3]))
end

local function setPose(pose, name, x, y, z)
	local p = pose[name]
	if p then
		p[1] += x
		p[2] += y
		p[3] += z
	else
		pose[name] = { x, y, z }
	end
end

---------------------------------------------------------------------------
-- aura e assinatura visual por inimigo
---------------------------------------------------------------------------
local function emitter(parent, props)
	local pe = Instance.new("ParticleEmitter")
	pe.LightInfluence = 0
	for k, v in pairs(props) do
		pe[k] = v
	end
	pe.Parent = parent
	return pe
end
local function ns(a, b, c)
	if c then
		return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(0.5, b), NumberSequenceKeypoint.new(1, c) })
	end
	return NumberSequence.new(a, b)
end

local function buildAura(st)
	local fx = st.style.fx
	local H = st.H
	local chest = st.bones.Chest or st.bones.Spine or st.bones.Hips
	local head = st.bones.Head
	local list = {}
	if not chest then
		return list
	end
	-- nucleo: brilho concentrado no peito (nunca so fumaca)
	local core = emitter(chest, {
		Name = "AuraCore", Texture = TEX.Glow, LightEmission = 1, Brightness = 4,
		Color = ColorSequence.new(fx.core, fx.a), Size = ns(H * 0.16, H * 0.22, 0),
		Transparency = ns(0.35, 0.55, 1), Lifetime = NumberRange.new(0.35, 0.6), Rate = 9, Speed = NumberRange.new(0, 0.3),
		LockedToPart = true, ZOffset = 0.4,
	})
	table.insert(list, core)
	local light = Instance.new("PointLight")
	light.Color = fx.a
	light.Range = H * 1.3
	light.Brightness = 1.1
	light.Shadows = false
	light.Parent = chest
	st.light = light
	local kind = fx.aura
	if kind == "ember" or kind == "magma" or kind == "eruption" or kind == "inferno_lord" then
		table.insert(list, emitter(chest, {
			Name = "Embers", Texture = TEX.Spark, Orientation = Enum.ParticleOrientation.VelocityParallel,
			LightEmission = 1, Brightness = 3, Color = ColorSequence.new(fx.core, fx.a),
			Size = ns(H * 0.035, 0), Lifetime = NumberRange.new(0.8, 1.6), Rate = if kind == "ember" then 5 else 9,
			Speed = NumberRange.new(H * 0.2, H * 0.5), SpreadAngle = Vector2.new(60, 60), Acceleration = Vector3.new(0, H * 0.4, 0),
			Drag = 1.2, Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		}))
		if kind == "magma" then
			for _, hn in ipairs({ "RightHand", "LeftHand" }) do
				local b = st.bones[hn]
				if b then
					table.insert(list, emitter(b, {
						Name = "MagmaDrip", Texture = TEX.Glow, LightEmission = 1, Brightness = 3, Color = ColorSequence.new(fx.core, fx.a),
						Size = ns(H * 0.05, 0), Lifetime = NumberRange.new(0.5, 0.9), Rate = 3, Speed = NumberRange.new(0, 1),
						Acceleration = Vector3.new(0, -H * 2.5, 0),
					}))
				end
			end
		end
		if (kind == "eruption" or kind == "inferno_lord") and head then
			-- cabelo/coroa de fogo vivo: chama com nucleo branco-dourado
			table.insert(list, emitter(head, {
				Name = "CrownFlame", Texture = TEX.Flame, LightEmission = 1, Brightness = 3.2,
				Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, fx.core), ColorSequenceKeypoint.new(0.4, fx.a), ColorSequenceKeypoint.new(1, fx.b) }),
				Size = ns(H * 0.07, H * 0.11, 0), Transparency = ns(0.1, 0.3, 1), Lifetime = NumberRange.new(0.35, 0.6),
				Rate = 22, Speed = NumberRange.new(H * 0.1, H * 0.25), SpreadAngle = Vector2.new(20, 20),
				Acceleration = Vector3.new(0, H * 0.5, 0), EmissionDirection = Enum.NormalId.Top,
			}))
		end
		if kind == "inferno_lord" then
			table.insert(list, emitter(chest, {
				Name = "LordFlame", Texture = TEX.Flame, LightEmission = 0.9, Brightness = 2.4,
				Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, fx.core), ColorSequenceKeypoint.new(0.3, fx.a), ColorSequenceKeypoint.new(1, fx.b) }),
				Size = ns(H * 0.12, H * 0.2, 0), Transparency = ns(0.45, 0.6, 1), Lifetime = NumberRange.new(0.5, 0.9), Rate = 8,
				Speed = NumberRange.new(H * 0.05, H * 0.12), Acceleration = Vector3.new(0, H * 0.3, 0), Shape = Enum.ParticleEmitterShape.Sphere,
				ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, ZOffset = -0.4,
			}))
		end
	elseif kind == "blood" or kind == "hellfire" or kind == "abyss" or kind == "void" then
		local colA, colB = fx.a, fx.a2 or fx.b
		table.insert(list, emitter(chest, {
			Name = "DarkFlame", Texture = TEX.Flame, LightEmission = 0.9, Brightness = 2.4,
			Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, fx.core), ColorSequenceKeypoint.new(0.35, colA), ColorSequenceKeypoint.new(1, colB) }),
			Size = ns(H * 0.08, H * 0.14, 0), Transparency = ns(0.4, 0.55, 1), Lifetime = NumberRange.new(0.5, 0.9),
			Rate = if kind == "void" then 14 else 8, Speed = NumberRange.new(H * 0.05, H * 0.15), SpreadAngle = Vector2.new(40, 40),
			Acceleration = Vector3.new(0, H * 0.35, 0), Shape = Enum.ParticleEmitterShape.Sphere,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, ZOffset = -0.3,
		}))
		if kind == "abyss" then
			for _, hn in ipairs({ "RightHand", "LeftHand" }) do
				local b = st.bones[hn]
				if b then
					table.insert(list, emitter(b, {
						Name = "ClawFlame", Texture = TEX.Flame, LightEmission = 1, Brightness = 3, Color = ColorSequence.new(fx.core, fx.a),
						Size = ns(H * 0.05, H * 0.07, 0), Transparency = ns(0.2, 0.4, 1), Lifetime = NumberRange.new(0.25, 0.45), Rate = 16,
						Speed = NumberRange.new(0.5, 2), Acceleration = Vector3.new(0, H * 0.4, 0),
					}))
				end
			end
		end
		if kind == "void" then
			table.insert(list, emitter(chest, {
				Name = "VoidSparks", Texture = TEX.Spark, Orientation = Enum.ParticleOrientation.VelocityParallel,
				LightEmission = 1, Brightness = 4, Color = ColorSequence.new(fx.core, fx.a2 or fx.a),
				Size = ns(H * 0.03, 0), Lifetime = NumberRange.new(0.4, 0.8), Rate = 7, Speed = NumberRange.new(H * 0.4, H * 0.8),
				SpreadAngle = Vector2.new(180, 180), Drag = 3,
			}))
		end
	elseif kind == "soul" then
		table.insert(list, emitter(chest, {
			Name = "SoulWisps", Texture = TEX.Glow, LightEmission = 1, Brightness = 3, Color = ColorSequence.new(fx.core, fx.a),
			Size = ns(H * 0.03, H * 0.05, 0), Lifetime = NumberRange.new(1.4, 2.4), Rate = 6, Speed = NumberRange.new(H * 0.05, H * 0.15),
			SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, H * 0.12, 0), Shape = Enum.ParticleEmitterShape.Sphere,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, RotSpeed = NumberRange.new(-90, 90),
		}))
	elseif kind == "holy" or kind == "judgment" or kind == "radiant" then
		table.insert(list, emitter(chest, {
			Name = "HolyMotes", Texture = TEX.Glow, LightEmission = 1, Brightness = 3, Color = ColorSequence.new(fx.core, fx.a),
			Size = ns(H * 0.025, H * 0.035, 0), Lifetime = NumberRange.new(1.5, 2.6), Rate = 7, Speed = NumberRange.new(0.3, 1.2),
			SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, H * 0.08, 0), Shape = Enum.ParticleEmitterShape.Sphere,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		}))
		if head then
			-- halo de luz atras da cabeca (gira devagar)
			local bb = Instance.new("BillboardGui")
			bb.Name = "HaloFlare"
			bb.Size = UDim2.fromScale(H * (if kind == "judgment" then 0.55 else 0.4), H * (if kind == "judgment" then 0.55 else 0.4))
			bb.LightInfluence = 0
			bb.Brightness = 2
			bb.StudsOffsetWorldSpace = Vector3.new(0, H * 0.04, 0)
			bb.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
			local img = Instance.new("ImageLabel")
			img.BackgroundTransparency = 1
			img.Size = UDim2.fromScale(1, 1)
			img.Image = TEX.Flare
			img.ImageColor3 = fx.a
			img.ImageTransparency = 0.45
			img.Parent = bb
			bb.Adornee = nil
			bb.Parent = head
			st.halo = img
		end
		if kind == "radiant" and fx.a2 then
			table.insert(list, emitter(chest, {
				Name = "Feathers", Texture = TEX.Petal, LightEmission = 0.6, Brightness = 2.2, Color = ColorSequence.new(fx.core, fx.a2),
				Size = ns(H * 0.04, H * 0.03), Lifetime = NumberRange.new(1.5, 2.5), Rate = 3, Speed = NumberRange.new(1, 3),
				SpreadAngle = Vector2.new(180, 180), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-120, 120),
				Acceleration = Vector3.new(0, -H * 0.05, 0), Drag = 1,
			}))
		end
	end
	return list
end

-- VFX no inicio de cada janela de golpe (assinatura propria por inimigo)
local function swingFX(st, moveName, hitIdx)
	local fx = st.style.fx
	local sig = fx.sig
	local cf = st.visualCF
	if not cf then
		return
	end
	local H = st.H
	local reach = st.style.ai.reach
	local mv = Moves[moveName]
	local F, R, U = cf.LookVector, cf.RightVector, Vector3.new(0, 1, 0)
	local center = cf.Position + U * H * 0.55 + F * reach * 0.35
	local colA = fx.a
	local colB = fx.a2 or fx.a
	local mirrored = moveName:sub(-2) == "_L" or moveName == "ClawL"
	local sweep = if mirrored then -1 else 1
	local function flatCF(pos, tiltDeg)
		return CFrame.fromMatrix(pos, R, U) * CFrame.Angles(0, 0, rad(tiltDeg or 0))
	end
	local function vertCF(pos, tiltDeg)
		return CFrame.fromMatrix(pos, -U, R) * CFrame.Angles(0, 0, rad(tiltDeg or 0))
	end
	local radius = reach * 0.62
	local base = moveName:gsub("_L$", "")
	if base == "Cleave" or base == "Backhand" or base == "DashStrike" then
		local s = if base == "Backhand" then -sweep else sweep
		VFXKit.crescent(flatCF(center, -14 * s), radius, colA, { sweep = s, brightness = 2.6, line = sig == "fang" })
		if sig == "twin_seraph" or sig == "dual_abyss" then
			VFXKit.crescent(flatCF(center + U * 0.6, 10 * s), radius * 0.85, colB, { sweep = s, duration = 0.28 })
		end
	elseif base == "Overhead" or base == "Feint" then
		VFXKit.crescent(vertCF(center, 0), radius, colA, { sweep = 1, brightness = 3, line = true })
	elseif base == "Rising" then
		VFXKit.crescent(vertCF(center, 25 * sweep), radius, colA, { sweep = -1, brightness = 2.8 })
	elseif base == "Reap" then
		VFXKit.crescent(flatCF(cf.Position + U * H * 0.3 + F * reach * 0.3, -6), reach * 0.85, colA, { sweep = 1, brightness = 3, duration = 0.42 })
		VFXKit.crescent(flatCF(cf.Position + U * H * 0.34 + F * reach * 0.3, -2), reach * 0.7, fx.core, { sweep = 1, brightness = 4, duration = 0.32 })
	elseif base == "Spin" then
		VFXKit.crescent(flatCF(cf.Position + U * H * 0.5, 0), reach * 0.75, colA, { sweep = -1, brightness = 2.6, duration = 0.4 })
		VFXKit.shockRing(cf.Position + U * 0.4, reach * 1.1, colA, 0.45)
	elseif base == "DualCross" then
		VFXKit.crescent(vertCF(center, 40), radius, colA, { sweep = 1, brightness = 3 })
		VFXKit.crescent(vertCF(center, -40), radius, colB, { sweep = -1, brightness = 3 })
	elseif base == "Thrust" or base == "Fencer" or base == "Flurry" then
		local side = if base == "Flurry" then (if hitIdx % 2 == 0 then -1 else 1) else sweep
		local p = cf.Position + U * H * 0.55 + R * side * H * 0.08
		VFXKit.streakLine(p + F * reach * 0.45, F, reach * 1.1, if side < 0 then colB else colA, 0.16)
		VFXKit.emit("Sparks", p + F * reach * 0.9, 6, colA, F)
	elseif base == "ClawR" or base == "ClawL" or base == "Pounce" then
		-- tres rasgos paralelos (garras) com nucleo claro
		local s = if base == "ClawL" then -1 else 1
		for i = -1, 1 do
			local p = center + R * i * H * 0.06 + U * i * H * 0.02
			VFXKit.streakLine(p, (-U + R * -s * 0.7).Unit, reach * 0.9, if i == 0 then fx.core else colA, 0.2)
		end
		VFXKit.emit("Sparks", center, 8, colA, F)
	elseif base == "Bash" then
		VFXKit.impact(center, colA, 1.1, F)
	elseif base == "LeapSlam" then
		-- o impacto e emitido na janela de acerto
	end
	if mv and mv.heavy and (base == "Overhead" or base == "LeapSlam" or base == "Pounce" or base == "Reap") then
		local gp = cf.Position + F * reach * (if base == "LeapSlam" then 0.15 else 0.55)
		task.delay(if base == "LeapSlam" then 0.02 else 0.06, function()
			VFXKit.groundCrack(gp, reach * 0.55, colA, 1.6)
			VFXKit.shockRing(gp + U * 0.3, reach * (if base == "LeapSlam" then 1.3 else 0.8), colA, 0.5)
			local cam = Workspace.CurrentCamera
			if cam and (cam.CFrame.Position - gp).Magnitude < 70 then
				VFXKit.shake(if st.style.height >= 13 then 0.6 else 0.35, 7)
			end
			if sig == "eruption" or sig == "scythe" or sig == "magma" then
				VFXKit.emit("Embers", gp, 26, fx.a)
			elseif sig == "judgment" then
				-- pilar de luz do juizo: feixe vertical com nucleo branco
				local beam = Instance.new("Part")
				beam.Anchored = true
				beam.CanCollide = false
				beam.CanQuery = false
				beam.CanTouch = false
				beam.CastShadow = false
				beam.Material = Enum.Material.Neon
				beam.Color = fx.core
				beam.Shape = Enum.PartType.Cylinder
				beam.Size = Vector3.new(60, 2.2, 2.2)
				beam.CFrame = CFrame.new(gp + Vector3.new(0, 30, 0)) * CFrame.Angles(0, 0, math.pi / 2)
				beam.Parent = Workspace:FindFirstChild("VFXKit_Live") or Workspace
				local pl = Instance.new("PointLight")
				pl.Color = fx.a
				pl.Range = 30
				pl.Brightness = 4
				pl.Parent = beam
				local t0 = os.clock()
				local conn
				conn = RunService.RenderStepped:Connect(function()
					local a = (os.clock() - t0) / 0.6
					if a >= 1 then
						conn:Disconnect()
						beam:Destroy()
						return
					end
					local w = 2.2 * (1 - a) + 0.2
					beam.Size = Vector3.new(60, w, w)
					beam.Transparency = a ^ 1.5
				end)
			elseif sig == "dual_abyss" or sig == "claw" then
				VFXKit.emit("Shards", gp, 8, fx.a)
			end
		end)
	end
end

---------------------------------------------------------------------------
-- montagem
---------------------------------------------------------------------------
local function findBones(model)
	local bones = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Bone") then
			bones[d.Name] = d
		end
	end
	return bones
end

local function attachWeapon(st, side, wname, len)
	local wf = skinsFolder:FindFirstChild("Weapons")
	local tpl = wf and wf:FindFirstChild(wname)
	local hand = st.bones[if side == "R" then "RightHand" else "LeftHand"]
	local lower = st.bones[if side == "R" then "RightLowerArm" else "LeftLowerArm"]
	if not tpl or not hand or not lower then
		return nil
	end
	local w = tpl:Clone()
	local s = len / math.max(0.05, w.Size.Y)
	w.Size *= s
	w.Anchored = true
	w.CanCollide = false
	w.CanQuery = false
	w.CanTouch = false
	w.Massless = true
	w.CastShadow = st.H >= 12
	local gripY = (tonumber(w:GetAttribute("GripFrac")) or -0.38) * w.Size.Y
	-- repouso: lamina como extensao do antebraco inclinada 50 graus para a frente (empunhadura de combate:
	-- no golpe horizontal/vertical a lamina continua o braco; parado, a ponta fica a frente sem tocar o chao)
	local hp = st.restModel[hand.Name].Position
	local lp = st.restModel[lower.Name].Position
	local down = (hp - lp)
	down = if down.Magnitude > 1e-3 then down.Unit else Vector3.new(0, -1, 0)
	local fwd = Vector3.new(0, 0, -1)
	fwd = (fwd - down * fwd:Dot(down))
	fwd = if fwd.Magnitude > 1e-3 then fwd.Unit else Vector3.new(0, 0, -1)
	local blade = (down * cos(rad(50)) + fwd * sin(rad(50))).Unit
	local side3 = blade:Cross(down).Unit
	local palm = hp + down * st.H * 0.035
	local grip = CFrame.fromMatrix(palm, side3, blade) -- Y local = lamina
	local partRest = grip * CFrame.new(0, -gripY, 0)
	st.weaponRel = st.weaponRel or {}
	local rel = st.restModel[hand.Name]:Inverse() * partRest
	-- pontos do rastro
	local a0 = Instance.new("Attachment")
	a0.Name = "BladeBase"
	a0.Position = Vector3.new(0, gripY + w.Size.Y * 0.18, 0)
	a0.Parent = w
	local a1 = Instance.new("Attachment")
	a1.Name = "BladeTip"
	a1.Position = Vector3.new(0, w.Size.Y * 0.5, 0)
	a1.Parent = w
	local fx = st.style.fx
	local trail = VFXKit.attachWeaponTrail(w, if side == "L" and fx.a2 then fx.a2 else fx.a, fx.b, 0.25)
	if trail then
		trail.Lifetime = 0.2
	end
	-- brilho do gume (nucleo da arma)
	local pe = emitter(a1, {
		Name = "EdgeGlow", Texture = TEX.Glow, LightEmission = 1, Brightness = 3, Color = ColorSequence.new(fx.core, fx.a),
		Size = ns(len * 0.06, 0), Lifetime = NumberRange.new(0.3, 0.5), Rate = 4, Speed = NumberRange.new(0, 0.5),
	})
	w.Parent = st.visual
	table.insert(st.weapons, { part = w, hand = hand, rel = rel, trail = trail, glow = pe })
	return w
end

local function setup(model)
	if live[model] then
		return
	end
	local skin = model:GetAttribute("Skin")
	local style = skin and EnemyStyles[skin]
	local tpl = skin and skinsFolder:FindFirstChild(skin)
	local root = model:FindFirstChild("HumanoidRootPart")
	if not style or not tpl or not root then
		return
	end
	local visual = tpl:Clone()
	visual.Name = "SkinVisual"
	local parts = {}
	for _, d in ipairs(visual:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			d.CastShadow = style.height >= 12
			table.insert(parts, d)
		end
	end
	if #parts == 0 then
		visual:Destroy()
		return
	end
	local bones = findBones(visual)
	local main = parts[1]
	for _, p in ipairs(parts) do
		if p:IsA("MeshPart") and p.Size.Magnitude > main.Size.Magnitude then
			main = p
		end
	end
	-- frame do modelo a partir do esqueleto: Y cima, X = direita do personagem, -Z frente
	local F0 = main.CFrame
	local function rest(n)
		local b = bones[n]
		return b and b.WorldCFrame
	end
	local hips = rest("Hips")
	local lua, rua = rest("LeftUpperArm"), rest("RightUpperArm")
	if not hips or not lua or not rua then
		visual:Destroy()
		return
	end
	local right = rua.Position - lua.Position
	right = Vector3.new(right.X, 0, right.Z)
	right = if right.Magnitude > 1e-3 then right.Unit else Vector3.new(1, 0, 0)
	local minY = math.huge
	for _, p in ipairs(parts) do
		minY = math.min(minY, p.Position.Y - p.Size.Y * 0.5)
	end
	local M = CFrame.fromMatrix(Vector3.new(hips.Position.X, minY, hips.Position.Z), right, Vector3.new(0, 1, 0))
	local st = {
		model = model, root = root, style = style, H = tonumber(model:GetAttribute("SkinH")) or style.height,
		visual = visual, parts = {}, bones = bones, restModel = {}, restRot = {}, corr = {}, weapons = {},
		phase = (model:GetAttribute("SeedOffset") or 0) * 1.37, t = 0, act = nil, actT = 0, actName = "",
		hurtT = 99, lastHitNonce = model:GetAttribute("HitReactNonce") or 0, deadT = nil, lastHitFx = -1, fxHits = {},
		visualCF = nil, hidden = false,
	}
	-- escala real (o modelo pode ter sido importado em outra escala)
	local hModel = 0
	for _, p in ipairs(parts) do
		hModel = math.max(hModel, p.Position.Y + p.Size.Y * 0.5 - minY)
	end
	st.importH = hModel
	for _, p in ipairs(parts) do
		st.parts[p] = M:ToObjectSpace(p.CFrame)
	end
	for n, b in pairs(bones) do
		local mc = M:ToObjectSpace(b.WorldCFrame)
		st.restModel[n] = mc
		st.restRot[n] = mc.Rotation
	end
	-- correcao canonica dos bracos (A-pose/T-pose -> bracos levemente abertos)
	for _, sd in ipairs({ { "Left", -1 }, { "Right", 1 } }) do
		local ua, la = st.restModel[sd[1] .. "UpperArm"], st.restModel[sd[1] .. "LowerArm"]
		if ua and la then
			local d = (la.Position - ua.Position)
			if d.Magnitude > 1e-3 then
				local target = Vector3.new(sd[2] * 0.3, -1, -0.06).Unit
				st.corr[sd[1] .. "UpperArm"] = arcRotation(d.Unit, target)
			end
		end
	end
	visual.Parent = model
	-- armas
	local w = style.weapon
	if w then
		if w.R then
			attachWeapon(st, "R", w.R, w.len)
		end
		if w.L then
			attachWeapon(st, "L", w.L, w.len * 0.92)
		end
	end
	st.aura = buildAura(st)
	live[model] = st
	model.AncestryChanged:Connect(function(_, parent)
		if not parent then
			if st.visual then
				st.visual:Destroy()
			end
			live[model] = nil
		end
	end)
end

---------------------------------------------------------------------------
-- pose procedural (base) + golpe (camada) + extras
---------------------------------------------------------------------------
local tmpPose = {}

local function basePose(st, dt, pose)
	local m = st.model
	local style = st.style
	local g = style.gait
	local stc = style.stance
	local v = clamp(tonumber(m:GetAttribute("MoveSpeedNorm")) or 0, 0, 1)
	local strafe = clamp(tonumber(m:GetAttribute("Strafe")) or 0, -1, 1)
	local engaged = m:GetAttribute("Engaged") == true
	st.engagedK = (st.engagedK or 0) + ((if engaged then 1 else 0) - (st.engagedK or 0)) * clamp(dt * 4, 0, 1)
	st.vS = (st.vS or 0) + (v - (st.vS or 0)) * clamp(dt * 6, 0, 1)
	v = st.vS
	local ek = st.engagedK
	local freq = (0.75 + 1.25 * v) / math.max(0.6, g.weight)
	st.phase += dt * freq * math.pi * 2
	local ph = st.phase
	local t = st.t
	local amp = (6 + 34 * v) * (g.swing or 1)
	local fwdAmp = amp * (1 - abs(strafe) * 0.6)
	local s1, s2 = sin(ph), sin(ph + math.pi)
	-- pernas
	setPose(pose, "RightUpperLeg", fwdAmp * s1, 0, 4 + strafe * 10 * s1)
	setPose(pose, "LeftUpperLeg", fwdAmp * s2, 0, -4 + strafe * 10 * s2)
	setPose(pose, "RightLowerLeg", -(4 + 46 * v) * (0.5 + 0.5 * sin(ph - 1.2)), 0, 0)
	setPose(pose, "LeftLowerLeg", -(4 + 46 * v) * (0.5 + 0.5 * sin(ph + math.pi - 1.2)), 0, 0)
	setPose(pose, "RightFoot", 8 * v * sin(ph - 0.6), 0, 0)
	setPose(pose, "LeftFoot", 8 * v * sin(ph + math.pi - 0.6), 0, 0)
	-- bracos em contraponto + respiracao
	local breath = sin(t * 1.7)
	setPose(pose, "RightUpperArm", -amp * 0.55 * s1 + 2 * breath, 0, 3 + breath)
	setPose(pose, "LeftUpperArm", -amp * 0.55 * s2 + 2 * breath, 0, -3 - breath)
	setPose(pose, "RightLowerArm", 14 + 12 * v, 0, 0)
	setPose(pose, "LeftLowerArm", 14 + 12 * v, 0, 0)
	setPose(pose, "Spine", -(2 + 10 * v) - stc.lean * ek * 0.6, 5 * v * s1, 0)
	setPose(pose, "Chest", 1.5 * breath - stc.lean * ek * 0.4, -4 * v * s1, 0)
	setPose(pose, "Neck", (2 + 8 * v) * 0.5 + stc.lean * ek * 0.5, 0, 0)
	setPose(pose, "Head", stc.lean * ek * 0.4 + 2 * sin(t * 0.7), 6 * sin(t * 0.43) * (1 - ek), 0)
	setPose(pose, "Jaw", -1.5 * (0.5 + 0.5 * breath), 0, 0)
	-- guarda de combate
	local c = stc.crouch * ek
	setPose(pose, "RightUpperLeg", c, 0, 3 * ek)
	setPose(pose, "LeftUpperLeg", c * 0.6, 0, -3 * ek)
	setPose(pose, "RightLowerLeg", -c * 1.8, 0, 0)
	setPose(pose, "LeftLowerLeg", -c * 1.5, 0, 0)
	setPose(pose, "RightFoot", c * 0.8, 0, 0)
	setPose(pose, "LeftFoot", c * 0.7, 0, 0)
	local gd = stc.guard * ek
	if style.hands == "C" then
		setPose(pose, "RightUpperArm", 30 * gd, 0, 18 * gd)
		setPose(pose, "LeftUpperArm", 30 * gd, 0, -18 * gd)
		setPose(pose, "RightLowerArm", 30 * gd, 0, 0)
		setPose(pose, "LeftLowerArm", 30 * gd, 0, 0)
	else
		setPose(pose, "RightUpperArm", 28 * gd, -10 * gd, 6 * gd)
		setPose(pose, "RightLowerArm", 40 * gd, 0, 0)
		if style.hands == "B" then
			setPose(pose, "LeftUpperArm", 24 * gd, 10 * gd, -6 * gd)
			setPose(pose, "LeftLowerArm", 40 * gd, 0, 0)
		else
			setPose(pose, "LeftUpperArm", 10 * gd, 0, -10 * gd)
			setPose(pose, "LeftLowerArm", 30 * gd, 0, 0)
		end
	end
	local H = st.H
	local bob = (0.5 - 0.5 * cos(ph * 2)) * 0.022 * (g.bounce or 1) * v
	local hover = (g.hover or 0) * (0.05 + 0.02 * sin(t * 1.3))
	return { 0, (-bob - c / 520 + hover), 0, 0 }
end

local function extras(st, pose, actK)
	local t = st.t
	local v = st.vS or 0
	local actName = st.actName
	local dashing = actName:sub(1, 4) == "Dash" and actK > 0.3
	-- asas (ate 3 pares): bater lento parado, mais amplo andando/atacando, recolhidas no dash
	local wingAmp = 7 + 10 * v + 14 * actK
	local wingF = 1.3 + 1.4 * v + 1.2 * actK
	for pi, pre in ipairs({ "Wing", "WingB", "WingC" }) do
		for _, sd in ipairs({ { "Right", 1 }, { "Left", -1 } }) do
			local base = sd[1] .. pre
			if st.bones[base .. "1"] then
				local f = sin(t * wingF * 2 * math.pi * 0.5 + pi * 0.6)
				local sweepBack = if dashing then -28 else -4 * v
				for k = 1, 3 do
					local lag = sin(t * wingF * math.pi + pi * 0.6 - k * 0.55)
					local a = wingAmp * (if k == 1 then 1 else (if k == 2 then 0.55 else 0.35)) * (if k == 1 then f else lag)
					setPose(pose, base .. k, 0, sd[2] * (sweepBack * (if k == 1 then 1 else 0.3)), sd[2] * a)
				end
			end
		end
	end
	-- cauda: onda com atraso por segmento
	for i = 1, 5 do
		local n = "Tail" .. i
		if st.bones[n] then
			setPose(pose, n, -2 - 3 * v + 3 * sin(t * 1.1 - i * 0.5), (5 + i * 2.5) * sin(t * (1.6 + v) - i * 0.65), 0)
		end
	end
	-- capa: escoa para tras com a velocidade + tremula
	for i = 1, 3 do
		local n = "Cape" .. i
		if st.bones[n] then
			setPose(pose, n, -(3 + 26 * v) * (0.6 + i * 0.25) + 4 * sin(t * (2.4 + 3 * v) - i * 0.8), 3 * sin(t * 1.3 - i), 0)
		end
	end
end

local function applyPose(st, pose)
	for name, b in pairs(st.bones) do
		local R = st.restRot[name]
		if R then
			local p = pose[name]
			local L = if p then eul(p) else CFrame.identity
			local c = st.corr[name]
			if c then
				L = L * c
			end
			b.Transform = R:Inverse() * L * R
		end
	end
end

local function updateEnemy(st, dt, camPos)
	local m = st.model
	local root = st.root
	if not root.Parent then
		return
	end
	local state = m:GetAttribute("ActionState")
	-- morto / escondido
	if state == "Hidden" then
		if not st.hidden then
			st.hidden = true
			for p in pairs(st.parts) do
				p.Transparency = 1
			end
			for _, w in ipairs(st.weapons) do
				w.part.Transparency = 1
				if w.trail then
					w.trail.Enabled = false
				end
			end
			for _, e in ipairs(st.aura) do
				if typeof(e) == "Instance" and e:IsA("ParticleEmitter") then
					e.Enabled = false
				end
			end
			if st.light then
				st.light.Enabled = false
			end
		end
		return
	elseif st.hidden then
		st.hidden = false
		st.deadT = nil
		for p in pairs(st.parts) do
			p.Transparency = 0
		end
		for _, w in ipairs(st.weapons) do
			w.part.Transparency = 0
		end
		for _, e in ipairs(st.aura) do
			if typeof(e) == "Instance" and e:IsA("ParticleEmitter") then
				e.Enabled = true
			end
		end
		if st.light then
			st.light.Enabled = true
		end
		VFXKit.impact(root.Position, st.style.fx.a, 1.2)
	end
	st.t += dt
	-- raiz suavizada (o servidor publica a 20 Hz)
	local H = st.H
	local target = root.CFrame * CFrame.new(0, -root.Size.Y * 0.5, 0)
	if not st.smoothCF or (st.smoothCF.Position - target.Position).Magnitude > 30 then
		st.smoothCF = target
	else
		st.smoothCF = st.smoothCF:Lerp(target, clamp(dt * 14, 0, 1))
	end
	local pose = tmpPose
	table.clear(pose)
	local rootOff = basePose(st, dt, pose)
	-- golpe/acao atual
	local actK = 0
	local act = m:GetAttribute("Act")
	local actT = tonumber(m:GetAttribute("ActT")) or 0
	local actS = tonumber(m:GetAttribute("ActS")) or 1
	if state == "Defeated" then
		act = "Death"
		if not st.deadT then
			st.deadT = st.t
		end
	end
	local mv = act and Moves[act]
	if mv then
		local tt = if act == "Death" then (st.t - st.deadT) else (serverNow() - actT) * actS
		if act ~= st.actName or actT ~= st.actT then
			st.actName = act
			st.actT = actT
			table.clear(st.fxHits)
			if mv.trail then
				for _, w in ipairs(st.weapons) do
					if w.glow then
						w.glow.Rate = 18
					end
				end
			end
		end
		if tt >= 0 and (tt <= mv.dur or act == "Death") then
			local clip = {}
			local cr = EnemyMoves.sample(mv, tt, clip)
			-- entra em 0.07 s, sai nos ultimos 0.12 s
			actK = clamp(tt / 0.07, 0, 1) * (if act == "Death" then 1 else clamp((mv.dur - tt) / 0.12, 0, 1))
			for n, v in pairs(clip) do
				local b = pose[n]
				if b then
					pose[n] = { b[1] + (v[1] - b[1]) * actK, b[2] + (v[2] - b[2]) * actK, b[3] + (v[3] - b[3]) * actK }
				else
					pose[n] = { v[1] * actK, v[2] * actK, v[3] * actK }
				end
			end
			-- partes do corpo que o clipe nao cita voltam ao neutro sob o golpe (exceto asas/cauda/capa)
			for n, b in pairs(pose) do
				if not clip[n] and not n:find("Wing") and not n:find("Tail") and not n:find("Cape") then
					local k = 1 - actK * 0.85
					pose[n] = { b[1] * k, b[2] * k, b[3] * k }
				end
			end
			rootOff = {
				rootOff[1] + cr[1] * actK, rootOff[2] + cr[2] * actK, rootOff[3] + cr[3] * actK, rootOff[4] + cr[4] * actK,
			}
			-- rastro da arma
			local trailOn = mv.trail and tt >= mv.trail[1] and tt <= mv.trail[2]
			for _, w in ipairs(st.weapons) do
				if w.trail then
					local useIt = trailOn and (mv.weapon == "B" or (mv.weapon == "L" and w.hand.Name:sub(1, 4) == "Left")
						or (mv.weapon ~= "L" and w.hand.Name:sub(1, 5) == "Right"))
					w.trail.Enabled = useIt == true
				end
			end
			-- VFX de assinatura no inicio de cada janela de acerto
			if mv.hits then
				for i, h in ipairs(mv.hits) do
					if tt >= h[1] - 0.04 and not st.fxHits[i] then
						st.fxHits[i] = true
						if tt <= h[2] + 0.1 then
							local ok, err = pcall(swingFX, st, act, i)
							if not ok then
								warn("[SkinnedEnemies] fx", err)
							end
							if act == "LeapSlam" then
								-- (impacto pesado tratado em swingFX)
							end
						end
					end
				end
			end
		else
			for _, w in ipairs(st.weapons) do
				if w.trail then
					w.trail.Enabled = false
				end
				if w.glow then
					w.glow.Rate = 4
				end
			end
		end
	elseif st.actName ~= "" then
		-- acao limpa (Act = ""): garante rastro desligado e brilho em repouso
		st.actName = ""
		for _, w in ipairs(st.weapons) do
			if w.trail then
				w.trail.Enabled = false
			end
			if w.glow then
				w.glow.Rate = 4
			end
		end
	end
	-- reacao a dano (camada aditiva curta)
	local nonce = m:GetAttribute("HitReactNonce") or 0
	if nonce ~= st.lastHitNonce then
		st.lastHitNonce = nonce
		st.hurtT = 0
		st.hurtHeavy = m:GetAttribute("HitReactHeavy") == true
	end
	if st.hurtT < 0.9 and state ~= "Defeated" then
		st.hurtT += dt
		local hm = if st.hurtHeavy and actK < 0.5 then Moves.Stagger else Moves.Hurt
		if st.hurtT <= hm.dur then
			local clip = {}
			EnemyMoves.sample(hm, st.hurtT, clip)
			local k = if actK > 0.5 then 0.35 else 0.8
			for n, v in pairs(clip) do
				setPose(pose, n, v[1] * k, v[2] * k, v[3] * k)
			end
		end
	end
	extras(st, pose, actK)
	-- posiciona o visual
	local scale = H
	local vcf = st.smoothCF * CFrame.new(rootOff[1] * scale, rootOff[2] * scale, rootOff[3] * scale) * CFrame.Angles(0, rad(rootOff[4]), 0)
	st.visualCF = vcf
	for p, off in pairs(st.parts) do
		p.CFrame = vcf * off
	end
	applyPose(st, pose)
	for _, w in ipairs(st.weapons) do
		w.part.CFrame = w.hand.TransformedWorldCFrame * w.rel
	end
	-- pulso da luz/halo
	if st.light then
		st.light.Brightness = 0.9 + 0.35 * sin(st.t * 2.3) + actK * 0.8
	end
	if st.halo then
		st.halo.Rotation = (st.t * 12) % 360
	end
end

---------------------------------------------------------------------------
-- loop
---------------------------------------------------------------------------
local frame = 0
RunService.RenderStepped:Connect(function(dt)
	frame += 1
	local cam = Workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	for model, st in pairs(live) do
		if not model.Parent or not st.root.Parent then
			continue
		end
		local d = (st.root.Position - camPos).Magnitude
		-- LOD: perto = todo quadro; medio = a cada 2; longe = a cada 4; muito longe = congelado
		local every = if d < 90 then 1 elseif d < 180 then 2 elseif d < 320 then 4 else 0
		if every > 0 and (frame + (st.model:GetAttribute("SeedOffset") or 0)) % every == 0 then
			local ok, err = pcall(updateEnemy, st, dt * every, camPos)
			if not ok then
				warn("[SkinnedEnemies]", model.Name, err)
			end
		end
	end
end)

local function consider(m)
	if m:IsA("Model") then
		if m:GetAttribute("Skin") then
			task.defer(setup, m)
		else
			m:GetAttributeChangedSignal("Skin"):Once(function()
				setup(m)
			end)
		end
	end
end
for _, m in ipairs(enemiesFolder:GetChildren()) do
	consider(m)
end
enemiesFolder.ChildAdded:Connect(consider)
-- streaming: o root pode chegar depois do modelo
task.spawn(function()
	while true do
		task.wait(2)
		for _, m in ipairs(enemiesFolder:GetChildren()) do
			if not live[m] and m:GetAttribute("Skin") and m:FindFirstChild("HumanoidRootPart") then
				setup(m)
			end
		end
	end
end)
