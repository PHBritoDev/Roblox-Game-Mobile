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

local skinsFolder = ReplicatedStorage:WaitForChild("EnemySkins", 120)
if not skinsFolder then
	return
end
local enemiesFolder = Workspace:FindFirstChild("DreamcoreRPGEnemies")
local localPlayer = Players.LocalPlayer
-- visuais das evolucoes dos jogadores ficam fora do personagem (nunca entram na fisica/colisao do Humanoid)
local playerVisuals = Instance.new("Folder")
playerVisuals.Name = "PlayerSkinVisuals"
playerVisuals.Parent = Workspace

local function serverNow()
	return Workspace:GetServerTimeNow()
end

local live = {} -- [model] = state

-- inimigos: atributos publicados pelo servidor; jogadores: valores calculados a cada quadro (st.pv)
local function A(st, name)
	local pv = st.pv
	if pv then
		return pv[name]
	end
	return st.model:GetAttribute(name)
end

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
		Name = "AuraCore", Texture = TEX.Glow, LightEmission = 1, Brightness = 2.4,
		Color = ColorSequence.new(fx.a, fx.core), Size = ns(H * 0.09, H * 0.13, 0),
		Transparency = ns(0.55, 0.7, 1), Lifetime = NumberRange.new(0.35, 0.6), Rate = 9, Speed = NumberRange.new(0, 0.3),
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
	if kind == "ember" or kind == "magma" or kind == "magmaWings" or kind == "eruption" or kind == "inferno_lord" then
		table.insert(list, emitter(chest, {
			Name = "Embers", Texture = TEX.Spark, Orientation = Enum.ParticleOrientation.VelocityParallel,
			LightEmission = 1, Brightness = 3, Color = ColorSequence.new(fx.core, fx.a),
			Size = ns(H * 0.035, 0), Lifetime = NumberRange.new(0.8, 1.6), Rate = if kind == "ember" then 5 else 9,
			Speed = NumberRange.new(H * 0.2, H * 0.5), SpreadAngle = Vector2.new(60, 60), Acceleration = Vector3.new(0, H * 0.4, 0),
			Drag = 1.2, Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		}))
		if kind == "magma" or kind == "magmaWings" then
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
	elseif kind == "holy" or kind == "judgment" or kind == "radiant" or kind == "celestial" then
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
		if (kind == "radiant" or kind == "celestial") and fx.a2 then
			table.insert(list, emitter(chest, {
				Name = "Feathers", Texture = TEX.Petal, LightEmission = 0.6, Brightness = 2.2, Color = ColorSequence.new(fx.core, fx.a2),
				Size = ns(H * 0.04, H * 0.03), Lifetime = NumberRange.new(1.5, 2.5), Rate = 3, Speed = NumberRange.new(1, 3),
				SpreadAngle = Vector2.new(180, 180), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-120, 120),
				Acceleration = Vector3.new(0, -H * 0.05, 0), Drag = 1,
			}))
		end
	elseif kind == "sakuraBreeze" or kind == "petalStorm" then
		-- aura rosa fluida (veu lento ao redor do corpo) + petalas na brisa
		table.insert(list, emitter(chest, {
			Name = "PinkFlow", Texture = TEX.AuraWisp, LightEmission = 0.7, Brightness = 1.8,
			Color = ColorSequence.new(fx.a, fx.a2 or fx.a), Size = ns(H * 0.16, H * 0.26, H * 0.1),
			Transparency = ns(0.82, 0.78, 1), Lifetime = NumberRange.new(0.9, 1.5), Rate = if kind == "petalStorm" then 7 else 5,
			Speed = NumberRange.new(H * 0.02, H * 0.08), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40),
			Acceleration = Vector3.new(0, H * 0.12, 0), Shape = Enum.ParticleEmitterShape.Sphere,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, ZOffset = -0.5,
		}))
		if kind == "sakuraBreeze" then
			table.insert(list, emitter(chest, {
				Name = "BreezePetals", Texture = TEX.Petal, LightEmission = 0.3, Brightness = 1.6, Color = ColorSequence.new(fx.a2 or fx.a, fx.a),
				Size = ns(H * 0.022, H * 0.016), Lifetime = NumberRange.new(1.8, 2.8), Rate = 2.5, Speed = NumberRange.new(H * 0.05, H * 0.12),
				SpreadAngle = Vector2.new(180, 180), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-140, 140),
				Acceleration = Vector3.new(H * 0.08, -H * 0.05, H * 0.03), Drag = 0.6,
			}))
		else
			-- tempestade de petalas: sobem da cabeca e caem ao redor do corpo
			table.insert(list, emitter(head or chest, {
				Name = "PetalStorm", Texture = TEX.Petal, LightEmission = 0.35, Brightness = 1.8, Color = ColorSequence.new(fx.a2 or fx.a, fx.a),
				Size = ns(H * 0.03, H * 0.022), Lifetime = NumberRange.new(1.8, 2.6), Rate = 9, Speed = NumberRange.new(H * 0.15, H * 0.3),
				SpreadAngle = Vector2.new(70, 70), EmissionDirection = Enum.NormalId.Top, Rotation = NumberRange.new(0, 360),
				RotSpeed = NumberRange.new(-200, 200), Acceleration = Vector3.new(H * 0.04, -H * 0.3, 0), Drag = 0.9,
			}))
		end
	elseif kind == "shadowFlow" then
		table.insert(list, emitter(chest, {
			Name = "ShadowSmoke", Texture = TEX.Smoke, LightEmission = 0, Brightness = 1, Color = ColorSequence.new(fx.b, fx.a),
			Size = ns(H * 0.14, H * 0.24, H * 0.1), Transparency = ns(0.55, 0.65, 1), Lifetime = NumberRange.new(0.8, 1.3), Rate = 9,
			Speed = NumberRange.new(H * 0.04, H * 0.1), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60),
			Acceleration = Vector3.new(0, H * 0.2, 0), Shape = Enum.ParticleEmitterShape.Sphere,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, ZOffset = -0.4,
		}))
		table.insert(list, emitter(chest, {
			Name = "ShadowEmbers", Texture = TEX.Glow, LightEmission = 1, Brightness = 2.4, Color = ColorSequence.new(fx.core, fx.a),
			Size = ns(H * 0.018, 0), Lifetime = NumberRange.new(0.8, 1.4), Rate = 4, Speed = NumberRange.new(H * 0.1, H * 0.25),
			SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, H * 0.15, 0),
		}))
	end
	-- jogador com aura do abismo: fumaca negra extra (aura preta da evolucao 6)
	if kind == "abyss" and st.pv then
		table.insert(list, emitter(chest, {
			Name = "BlackAura", Texture = TEX.Smoke, LightEmission = 0, Brightness = 1, Color = ColorSequence.new(Color3.new(0.02, 0, 0.02), fx.b),
			Size = ns(H * 0.16, H * 0.26, H * 0.1), Transparency = ns(0.5, 0.62, 1), Lifetime = NumberRange.new(0.8, 1.2), Rate = 8,
			Speed = NumberRange.new(H * 0.04, H * 0.1), Rotation = NumberRange.new(0, 360), Acceleration = Vector3.new(0, H * 0.22, 0),
			Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, ZOffset = -0.4,
		}))
	end
	-- asas de magma: fagulhas nas pontas das asas
	if kind == "magmaWings" then
		for _, bn in ipairs({ "LeftWing3", "RightWing3" }) do
			local b = st.bones[bn]
			if b then
				table.insert(list, emitter(b, {
					Name = "WingEmbers", Texture = TEX.Flame, LightEmission = 1, Brightness = 2.6, Color = ColorSequence.new(fx.core, fx.a),
					Size = ns(H * 0.04, 0), Transparency = ns(0.2, 1), Lifetime = NumberRange.new(0.3, 0.6), Rate = 10,
					Speed = NumberRange.new(0.3, 1.5), Acceleration = Vector3.new(0, H * 0.3, 0),
				}))
			end
		end
	end
	-- rastro de voo (penas nas evolucoes celestes; brasas/sombra nas outras); ligado so enquanto voa
	if st.style.fly then
		local feathers = kind == "celestial" or kind == "radiant"
		local ff = emitter(chest, {
			Name = "FlyTrail", Texture = if feathers then TEX.Petal else TEX.Spark, LightEmission = if feathers then 0.5 else 1,
			Brightness = 2.2, Color = ColorSequence.new(fx.core, fx.a2 or fx.a), Size = ns(H * 0.035, H * 0.025),
			Lifetime = NumberRange.new(1.2, 2), Rate = 10, Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(180, 180),
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-160, 160), Acceleration = Vector3.new(0, -H * 0.06, 0), Drag = 1,
		})
		ff.Enabled = false
		st.flyFx = ff
		table.insert(list, ff)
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
	local radius = reach * 0.82
	local base = moveName:gsub("_L$", "")
	-- inimigos grandes: segunda lamina de nucleo claro por dentro do arco (corte mais legivel e vistoso)
	if H >= 10 and (base == "Cleave" or base == "Backhand" or base == "Overhead" or base == "Rising") and fx.core then
		local s = if base == "Backhand" then -sweep else sweep
		local ccf = if base == "Overhead" or base == "Rising" then vertCF(center, 0) else flatCF(center - U * 0.3, -8 * s)
		VFXKit.crescent(ccf, radius * 0.72, fx.core, { sweep = if base == "Rising" then -1 else s, brightness = 4, duration = 0.24 })
	end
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
	elseif base == "Spin" or base == "SpinRev" then
		VFXKit.crescent(flatCF(cf.Position + U * H * 0.5, 0), reach * 0.75, colA, { sweep = if base == "SpinRev" then 1 else -1, brightness = 2.6, duration = 0.4 })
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
	-- cabo no centro do punho medido na malha; sem medicao, um pouco abaixo do osso da mao
	local hm = EnemyStyles.HANDS and EnemyStyles.HANDS[st.model:GetAttribute("Skin")]
	local off = hm and hm[side]
	local palm = if off then hp + Vector3.new(off[1], off[2], off[3]) * st.H else hp + down * st.H * 0.035
	-- X local (largura da lamina) = direcao do gume: nos golpes horizontais e verticais o gume lidera, nunca a face chata
	local edge = side3:Cross(blade).Unit
	local wcfg = st.style.weapon or {}
	local roll = (if side == "L" then (wcfg.rollL or wcfg.roll) else wcfg.roll) or 0
	local grip = CFrame.fromMatrix(palm, edge, blade) * CFrame.Angles(0, rad(roll), 0) -- Y local = lamina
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

---------------------------------------------------------------------------
-- olhos brilhantes (dentro do globo ocular), aura de furia e escurecimento da aurora
---------------------------------------------------------------------------
local fxHost = Instance.new("Part") -- ancora invisivel para os attachments que seguem ossos animados
fxHost.Name = "SkinnedFXHost"
fxHost.Anchored = true
fxHost.CanCollide = false
fxHost.CanQuery = false
fxHost.CanTouch = false
fxHost.Transparency = 1
fxHost.Size = Vector3.new(0.2, 0.2, 0.2)
fxHost.CFrame = CFrame.new(0, -500, 0)
fxHost.Parent = Workspace

local function makeEyes(st)
	local e = EnemyStyles.EYES and EnemyStyles.EYES[st.model:GetAttribute("Skin")]
	local head = st.bones.Head
	local hRest = st.restModel.Head
	if not e or not head or not hRest then
		return
	end
	local H = st.H
	local isBoss = (st.style.tier or 0) >= 5 or st.style.title == "BOSS"
	local style = e.style or "ring"
	-- formato do globo por estilo (fenda = elipse achatada; anel/estrela/orbe = esfera)
	local MESH_SCALE = { slit = Vector3.new(1.5, 0.32, 0.7), slitflare = Vector3.new(1.4, 0.42, 0.7) }
	st.eyes = {}
	for i = 1, 2 do
		local o = e[i]
		-- a medida fica logo abaixo da superficie; o centro avanca meio raio para o brilho aflorar no globo ocular
		local pM = hRest.Position + Vector3.new(o[1], o[2], o[3] - (e.size or 0.02) * 0.3) * H
		local rel = hRest:Inverse() * CFrame.new(pM)
		local p = Instance.new("Part")
		p.Name = "EyeGlow"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		local d = (e.size or 0.02) * H
		p.Size = Vector3.new(d, d, d)
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Scale = MESH_SCALE[style] or Vector3.one
		sm.Parent = p
		p.Transparency = 1
		p.Parent = if st.pv then playerVisuals else st.model -- fora do visual: o Highlight escurece o corpo, nunca o olho
		local a = Instance.new("Attachment")
		a.Parent = p
		local col = (e.cols and e.cols[i]) or st.style.fx.core or Color3.new(1, 1, 1)
		-- brilho principal: textura de cada estilo das referencias
		local tex = if style == "ring" then TEX.Ring elseif style == "star" then TEX.Flare else TEX.Glow
		local gs = if style == "ring" then 2.2 elseif style == "star" then 4.2 elseif style == "orb" then 3.4 else 2.4
		local glow = emitter(a, {
			Name = "EyeBloom", Texture = tex, LightEmission = 1, Brightness = 5, LockedToPart = true,
			Size = ns(d * gs * 0.85, d * gs, d * gs * 0.6), Transparency = ns(0.1, 0.35, 1), Lifetime = NumberRange.new(0.12, 0.22),
			Rate = 0, Speed = NumberRange.new(0), ZOffset = 0.2,
			Rotation = NumberRange.new(if style == "star" then 45 else 0), RotSpeed = NumberRange.new(if style == "star" then 40 else 0),
		})
		-- segundo traco: risco vertical (slitflare), fenda horizontal (slit), cruz girando (star), halo (ring/orb)
		local sTex = if style == "slitflare" or style == "slit" then TEX.Line elseif style == "star" then TEX.Flare else TEX.Glow
		local sSize = if style == "slitflare" then d * 7 elseif style == "slit" then d * 3.2 elseif style == "star" then d * 6 else d * 1.6
		local streak = emitter(a, {
			Name = "EyeStreak", Texture = sTex, LightEmission = 1, Brightness = 4, LockedToPart = true,
			Size = ns(sSize * 0.7, sSize, sSize * 0.5), Transparency = ns(0.15, 0.45, 1), Lifetime = NumberRange.new(0.14, 0.26),
			Rate = 0, Speed = NumberRange.new(0), ZOffset = 0.1,
			Rotation = NumberRange.new(if style == "slitflare" then 90 else 0),
			RotSpeed = NumberRange.new(if style == "star" then -25 else 0),
		})
		table.insert(st.eyes, { part = p, rel = rel, glow = glow, streak = streak, d = d, col = col, style = style })
	end
	st.eyeBoss = isBoss
end

local FURY = EnemyStyles.FURY or {}
local FURY_BONES = {
	"Head", "Chest", "Spine", "Hips", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm",
	"LeftHand", "RightUpperLeg", "RightLowerLeg", "LeftUpperLeg", "LeftLowerLeg",
}

local function buildFury(st)
	local cfg = FURY[st.model:GetAttribute("Skin")]
	if not cfg or st.fury then
		return
	end
	local H = st.H
	local f = { cfg = cfg, atts = {}, emitters = {} }
	local flameTex = TEX.AuraFlame or TEX.Flame
	local wispTex = TEX.AuraWisp or TEX.Flame
	local dark = cfg.kind == "abyss"
	for _, bn in ipairs(FURY_BONES) do
		local b = st.bones[bn]
		if b then
			local att = Instance.new("Attachment")
			att.Name = "Fury_" .. bn
			att.Parent = fxHost
			local big = bn == "Chest" or bn == "Spine" or bn == "Hips" or bn == "Head"
			local sz = H * (if big then 0.13 else 0.085)
			-- chama principal: flipbook de lingua de fogo que sobe e escorre para tras com o movimento (fluida, nunca fumaca)
			table.insert(f.emitters, emitter(att, {
				Name = "FuryFlame", Texture = if dark then wispTex else flameTex,
				FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.Loop,
				FlipbookFramerate = NumberRange.new(20, 28), FlipbookStartRandom = true,
				LightEmission = if dark then 0 else 1, Brightness = if dark then 1 else 3.2,
				Color = if dark then ColorSequence.new(cfg.b, Color3.fromRGB(30, 0, 8)) else ColorSequence.new({
					ColorSequenceKeypoint.new(0, cfg.core), ColorSequenceKeypoint.new(0.25, cfg.a), ColorSequenceKeypoint.new(1, cfg.b) }),
				Size = ns(sz * 0.8, sz * 1.15, sz * 0.3), Transparency = ns(if dark then 0.15 else 0.25, if dark then 0.35 else 0.45, 1),
				Lifetime = NumberRange.new(0.32, 0.55), Rate = if big then 16 else 11, Speed = NumberRange.new(H * 0.04, H * 0.1),
				SpreadAngle = Vector2.new(25, 25), Acceleration = Vector3.new(0, H * 0.9, 0), VelocityInheritance = 0.35,
				Rotation = NumberRange.new(-12, 12), RotSpeed = NumberRange.new(-25, 25), EmissionDirection = Enum.NormalId.Top,
				ZOffset = if dark then -0.2 else 0.3, Enabled = false,
			}))
			if dark then
				-- borda vermelha luminosa por dentro das trevas
				table.insert(f.emitters, emitter(att, {
					Name = "FuryRim", Texture = flameTex,
					FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.Loop,
					FlipbookFramerate = NumberRange.new(22, 30), FlipbookStartRandom = true, LightEmission = 1, Brightness = 2.6,
					Color = ColorSequence.new(Color3.fromRGB(255, 120, 110), cfg.a),
					Size = ns(sz * 0.45, sz * 0.65, 0), Transparency = ns(0.35, 0.55, 1), Lifetime = NumberRange.new(0.25, 0.4),
					Rate = if big then 9 else 6, Speed = NumberRange.new(H * 0.03, H * 0.07), SpreadAngle = Vector2.new(30, 30),
					Acceleration = Vector3.new(0, H * 0.8, 0), VelocityInheritance = 0.3, ZOffset = 0.4, Enabled = false,
				}))
			end
			table.insert(f.atts, { att = att, bone = b })
		end
	end
	-- arma em chamas ao longo de toda a lamina
	for _, w in ipairs(st.weapons) do
		local pe = emitter(w.part, {
			Name = "FuryBlade", Texture = flameTex,
			FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.Loop,
			FlipbookFramerate = NumberRange.new(22, 30), FlipbookStartRandom = true, LightEmission = 1, Brightness = 3.4,
			Color = if dark then ColorSequence.new(Color3.fromRGB(255, 90, 80), cfg.a) else ColorSequence.new({
				ColorSequenceKeypoint.new(0, cfg.core), ColorSequenceKeypoint.new(0.3, cfg.a), ColorSequenceKeypoint.new(1, cfg.b) }),
			Size = ns(H * 0.05, H * 0.075, 0), Transparency = ns(0.2, 0.45, 1), Lifetime = NumberRange.new(0.22, 0.38), Rate = 34,
			Speed = NumberRange.new(H * 0.02, H * 0.05), Acceleration = Vector3.new(0, H * 0.7, 0), VelocityInheritance = 0.25,
			Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, ZOffset = 0.3, Enabled = false,
		})
		table.insert(f.emitters, pe)
	end
	local hl = Instance.new("Highlight")
	hl.Name = "FuryRimLight"
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.FillColor = if dark then Color3.fromRGB(6, 0, 4) else Color3.fromRGB(60, 0, 0)
	hl.FillTransparency = if dark then 0.55 else 0.75
	hl.OutlineColor = cfg.a
	hl.OutlineTransparency = 0.25
	hl.Enabled = false
	hl.Adornee = st.visual
	hl.Parent = st.visual
	f.hl = hl
	f.on = false
	st.fury = f
end

local auroraHL = 0 -- quantos Highlights de aurora estao ligados (limite do motor ~31)

local function setFury(st, on)
	local f = st.fury
	if not f or f.on == on then
		return
	end
	f.on = on
	for _, pe in ipairs(f.emitters) do
		pe.Enabled = on
	end
	f.hl.Enabled = on
end

local function updateEyesAndFury(st, dt, dist)
	local aurora = ReplicatedStorage:GetAttribute("AuroraEventActive") == true
	local furyOn = st.model:GetAttribute("BossFury") == true and not st.hidden and A(st, "ActionState") ~= "Defeated"
	if furyOn and not st.fury then
		buildFury(st)
	end
	if st.fury then
		setFury(st, furyOn and dist < 400)
		if st.fury.on then
			for _, a in ipairs(st.fury.atts) do
				a.att.WorldCFrame = a.bone.TransformedWorldCFrame
			end
		end
	end
	-- escurecimento do corpo na aurora (rosto mais sombrio, so os olhos acendem)
	local wantDark = aurora and dist < 150 and not st.hidden and not (st.fury and st.fury.on)
	if wantDark and not st.darkHL and auroraHL < 14 then
		local hl = Instance.new("Highlight")
		hl.Name = "AuroraShade"
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.FillColor = Color3.fromRGB(8, 4, 18)
		hl.FillTransparency = 0.62
		hl.OutlineColor = st.style.fx.a
		hl.OutlineTransparency = 0.82
		hl.Adornee = st.visual
		hl.Parent = st.visual
		st.darkHL = hl
		auroraHL += 1
	elseif not wantDark and st.darkHL then
		st.darkHL:Destroy()
		st.darkHL = nil
		auroraHL -= 1
	end
	if not st.eyes then
		return
	end
	local cfg = FURY[st.model:GetAttribute("Skin")]
	local lit = (aurora or furyOn or st.eyesAlways) and not st.hidden and A(st, "ActionState") ~= "Defeated" and dist < 260
	local head = st.bones.Head
	local tint = if furyOn and cfg then cfg.a else st.style.fx.a
	local boss = st.eyeBoss or furyOn
	local pulse = 0.85 + 0.15 * sin(st.t * 7.3)
	for _, eye in ipairs(st.eyes) do
		local p = eye.part
		if lit then
			p.CFrame = head.TransformedWorldCFrame * eye.rel
			local col = if furyOn and cfg then cfg.eye else eye.col
			if p.Transparency ~= 0 or eye.lastFury ~= furyOn then
				eye.lastFury = furyOn
				p.Transparency = 0
				p.Color = col
				-- nucleo quase branco puxando para a cor do olho: le-se como luz saindo de dentro do globo
				local hot = col:Lerp(Color3.new(1, 1, 1), 0.55)
				eye.glow.Color = ColorSequence.new(hot, col)
				eye.streak.Color = ColorSequence.new(col, tint)
				eye.glow.Rate = if boss then 70 else 34
				eye.glow.Brightness = if boss then 9 else 5
				eye.streak.Rate = if boss then 46 else 22
			end
			-- o bloom mora no proprio olho (LockedToPart); o rastro escorre com o giro da cabeca
			local s = eye.d * (if boss then 1.0 else 0.85) * pulse
			p.Size = Vector3.new(s, s, s)
		elseif p.Transparency ~= 1 then
			p.Transparency = 1
			eye.glow.Rate = 0
			eye.streak.Rate = 0
		end
	end
end

---------------------------------------------------------------------------
-- olhos das evolucoes: "living" piscam e acompanham o alvo; "glow" brilham sempre
-- pontos medidos no Blender sobre a malha (coords M / altura do modelo; n = normal da superficie)
---------------------------------------------------------------------------
local V3 = Vector3.new
local LIVING = {
	TT2 = { { "Head", V3(0.0266, 0.832, -0.0634), V3(0.3, -0.1, -1), 0.011, "glow" }, { "Head", V3(-0.0172, 0.832, -0.0759), V3(-0.3, 0.1, -1), 0.011, "glow" } },
	TT6 = { { "Spine", V3(0, 0.611, -0.0646), V3(0.025, 0.713, -0.701), 0.05, "living" } },
	TT7 = { { "Head", V3(0.032, 0.7906, -0.0714), V3(0.4, 0, -1), 0.012, "glow" }, { "Head", V3(-0.0305, 0.7906, -0.0717), V3(-0.3, -0.1, -1), 0.012, "glow" } },
	TT8 = {
		{ "Head", V3(-0.0109, 0.8336, -0.1041), V3(0.335, 0.421, -0.843), 0.008, "glow" }, { "Head", V3(-0.0172, 0.7953, -0.1149), V3(-0.103, 0.304, -0.947), 0.008, "glow" },
		{ "Head", V3(0.0125, 0.775, -0.1021), V3(0.123, 0.037, -0.992), 0.008, "glow" }, { "Head", V3(-0.0438, 0.775, -0.0937), V3(-0.415, -0.028, -0.909), 0.008, "glow" },
		{ "LeftWing1", V3(-0.171, 0.7017, 0.1067), V3(0.499, 0.313, 0.808), 0.026, "living" }, { "LeftWing2", V3(-0.2809, 0.7904, 0.131), V3(0, 0, 1), 0.026, "living" },
		{ "LeftWing3", V3(-0.3594, 0.8538, 0.1494), V3(0.244, -0.118, 0.963), 0.024, "living" }, { "RightWing1", V3(0.1976, 0.7087, 0.0506), V3(-0.291, 0.296, 0.91), 0.026, "living" },
		{ "RightWing2", V3(0.3073, 0.8014, 0.0479), V3(0.005, -0.088, 0.996), 0.026, "living" }, { "RightWing3", V3(0.3856, 0.8677, 0.0352), V3(0.019, -0.091, 0.996), 0.024, "living" },
	},
}

local function eyePart(name, size, color, mat, scale, parent)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.Size = Vector3.one * math.max(0.02, size)
	p.Color = color
	p.Material = mat
	local sm = Instance.new("SpecialMesh")
	sm.MeshType = Enum.MeshType.Sphere
	sm.Scale = scale
	sm.Parent = p
	p.Parent = parent
	return p, sm
end

local function makeLivingEyes(st)
	local spots = LIVING[st.skin]
	if not spots then
		return
	end
	local h = st.importH
	local fx = st.style.fx
	local parent = if st.pv then playerVisuals else st.model
	st.living = {}
	for _, s in ipairs(spots) do
		local bn, rm = st.bones[s[1]], st.restModel[s[1]]
		if bn and rm then
			local size = s[4] * h
			local n = s[3].Unit
			local pM = s[2] * h + n * size * (if s[5] == "glow" then 0.25 else 0.1)
			local e = { bone = bn, rel = rm:Inverse() * CFrame.lookAt(pM, pM + n), size = size, kind = s[5], blinkT = 1 + math.random() * 4, blink = 0, parts = {} }
			if s[5] == "glow" then
				local p = eyePart("EvoEyeGlow", size, fx.core:Lerp(fx.a2 or fx.a, 0.3), Enum.Material.Neon, V3(1, 0.6, 0.45), parent)
				local bb = Instance.new("BillboardGui")
				bb.Size = UDim2.fromScale(size * 5, size * 5)
				bb.LightInfluence = 0
				bb.Brightness = 2
				local img = Instance.new("ImageLabel")
				img.BackgroundTransparency = 1
				img.Size = UDim2.fromScale(1, 1)
				img.Image = TEX.Flare
				img.ImageColor3 = fx.a2 or fx.a
				img.ImageTransparency = 0.35
				img.Parent = bb
				bb.Parent = p
				e.main, e.bb = p, bb
				table.insert(e.parts, p)
			else
				local fxCol = fx.a2 or fx.a
				e.white, e.whiteMesh = eyePart("EvoEyeWhite", size, Color3.fromRGB(246, 240, 228), Enum.Material.SmoothPlastic, V3(1, 1, 0.55), parent)
				e.iris = eyePart("EvoEyeIris", size * 0.56, fxCol, Enum.Material.Neon, V3(1, 1, 0.4), parent)
				e.pupil = eyePart("EvoEyePupil", size * 0.24, Color3.fromRGB(8, 4, 10), Enum.Material.SmoothPlastic, V3(1, 1, 0.4), parent)
				table.insert(e.parts, e.white)
				table.insert(e.parts, e.iris)
				table.insert(e.parts, e.pupil)
			end
			table.insert(st.living, e)
		end
	end
end

local function updateLivingEyes(st, dt)
	local L = st.living
	if not L then
		return
	end
	local hide = st.hidden or A(st, "ActionState") == "Defeated"
	-- alvo: inimigo visivel mais proximo (reavaliado a cada 0.3 s) ou a camera
	st.eyeTgtT = (st.eyeTgtT or 0) - dt
	if st.eyeTgtT <= 0 then
		st.eyeTgtT = 0.3
		local best, bd = nil, 70
		local myPos = st.root.Position
		for _, s2 in pairs(live) do
			if s2 ~= st and not s2.pv and not s2.hidden and s2.root.Parent then
				local d = (s2.root.Position - myPos).Magnitude
				if d < bd then
					bd = d
					best = s2
				end
			end
		end
		st.eyeTgt = best
	end
	local cam = Workspace.CurrentCamera
	local tgt = nil
	if st.eyeTgt and st.eyeTgt.root.Parent then
		tgt = st.eyeTgt.root.Position + V3(0, st.eyeTgt.H * 0.3, 0)
	elseif cam then
		tgt = cam.CFrame.Position
	end
	for _, e in ipairs(L) do
		local cf = e.bone.TransformedWorldCFrame * e.rel
		if e.kind == "glow" then
			e.main.CFrame = cf
			e.main.Transparency = if hide then 1 else 0
			e.bb.Enabled = not hide
		else
			e.blinkT -= dt
			if e.blinkT <= 0 then
				e.blink = 0.15
				e.blinkT = 2 + math.random() * 4.5
			end
			local open = true
			if e.blink > 0 then
				e.blink -= dt
				open = false
			end
			e.whiteMesh.Scale = V3(1, if open then 1 else 0.08, 0.55)
			local lx, ly = 0, 0
			if tgt then
				local dir = cf:VectorToObjectSpace(tgt - cf.Position)
				if dir.Magnitude > 1e-3 then
					dir = dir.Unit
					lx = clamp(dir.X, -0.7, 0.7)
					ly = clamp(dir.Y, -0.6, 0.6)
				end
			end
			local r = e.size * 0.2
			e.white.CFrame = cf
			e.iris.CFrame = cf * CFrame.new(lx * r, ly * r, -e.size * 0.2)
			e.pupil.CFrame = cf * CFrame.new(lx * r * 1.1, ly * r * 1.1, -e.size * 0.3)
			e.white.Transparency = if hide then 1 else 0
			local ip = if hide or not open then 1 else 0
			e.iris.Transparency = ip
			e.pupil.Transparency = ip
		end
	end
end

local function updatePlayerValues(st)
	local pv, m, hum, root = st.pv, st.model, st.hum, st.root
	local vel = root.AssemblyLinearVelocity
	local flat = V3(vel.X, 0, vel.Z)
	local sp = flat.Magnitude
	pv.MoveSpeedNorm = clamp(sp / 26, 0, 1)
	pv.Strafe = if sp > 1 then clamp(flat:Dot(root.CFrame.RightVector) / math.max(10, sp), -1, 1) else 0
	pv.FlyH = if m:GetAttribute("Flying") == true then 1 else 0
	pv.ActionState = if hum.Health <= 0 then "Defeated" else nil
	-- o proprio jogador usa a copia local do golpe (sem atraso de rede); os outros usam a replicada pelo servidor
	local pre = if st.isLocal then "L" else ""
	pv.Act = m:GetAttribute(pre .. "Act")
	pv.ActT = m:GetAttribute(pre .. "ActT")
	pv.ActS = m:GetAttribute(pre .. "ActS")
	pv.Engaged = (serverNow() - (tonumber(pv.ActT) or -99)) < 4
	st.hipH = hum.HipHeight
	if st.hideParts then
		for p in pairs(st.hideParts) do
			p.LocalTransparencyModifier = 1
		end
	end
end

local function teardown(model)
	local st = live[model]
	if not st then
		return
	end
	live[model] = nil
	if st.conns then
		for _, c in ipairs(st.conns) do
			c:Disconnect()
		end
	end
	if st.darkHL then
		st.darkHL = nil
		auroraHL -= 1
	end
	if st.fury then
		for _, a in ipairs(st.fury.atts) do
			a.att:Destroy()
		end
	end
	if st.eyes then
		for _, eye in ipairs(st.eyes) do
			eye.part:Destroy()
		end
	end
	if st.living then
		for _, e in ipairs(st.living) do
			for _, p in ipairs(e.parts) do
				p:Destroy()
			end
		end
	end
	if st.visual then
		st.visual:Destroy()
	end
	if st.hideParts then
		for p in pairs(st.hideParts) do
			if p.Parent then
				p.LocalTransparencyModifier = 0
			end
		end
	end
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
	-- personagem de jogador com evolucao ativa (Skin TT1..TT8)
	local plr = Players:GetPlayerFromCharacter(model)
	local hum = plr and model:FindFirstChildOfClass("Humanoid")
	if plr and not hum then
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
	-- escala o visual para a altura de jogo (corpos 25% maiores sem reexportar as skins)
	do
		local H = tonumber(model:GetAttribute("SkinH")) or style.height
		local lo, hi = math.huge, -math.huge
		for _, p in ipairs(parts) do
			lo = math.min(lo, p.Position.Y - p.Size.Y * 0.5)
			hi = math.max(hi, p.Position.Y + p.Size.Y * 0.5)
		end
		local h0 = hi - lo
		if h0 > 0.5 and math.abs(H / h0 - 1) > 0.03 and visual:IsA("Model") then
			pcall(function()
				visual:ScaleTo(visual:GetScale() * H / h0)
			end)
		end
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
		visualCF = nil, hidden = false, skin = skin,
		pv = if plr then {} else nil, isLocal = plr == localPlayer, hum = hum, eyesAlways = plr ~= nil,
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
	visual.Parent = if st.pv then playerVisuals else model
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
	-- Eco Ancestral equipado: efeito extra na arma (cores da evolucao do Eco)
	if plr and #st.weapons > 0 then
		local ecId = plr:GetAttribute("EchoEquipped")
		local okE, Evolutions = pcall(require, ReplicatedStorage:FindFirstChild("Evolutions"))
		local ec = okE and Evolutions and ecId and Evolutions.ECHO_BY_ID[ecId]
		local eev = ec and Evolutions.LIST[ec.evo]
		if eev then
			local efx = eev.fx
			local tex = if ec.evo <= 2 then TEX.Petal elseif ec.evo <= 4 then TEX.Flame elseif ec.evo <= 6 then TEX.Smoke else TEX.Glow
			for _, w in ipairs(st.weapons) do
				local len = w.part.Size.Y
				emitter(w.part, {
					Name = "EchoFX", Texture = tex, LightEmission = if ec.evo == 5 or ec.evo == 6 then 0.2 else 0.9, Brightness = 2.2,
					Color = ColorSequence.new(efx.core, efx.a2 or efx.a), Size = ns(len * 0.07, len * 0.03),
					Transparency = ns(0.25, 1), Lifetime = NumberRange.new(0.5, 0.9), Rate = 9, Speed = NumberRange.new(0.2, 1),
					Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-90, 90), Shape = Enum.ParticleEmitterShape.Box,
					ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, Acceleration = Vector3.new(0, if ec.evo <= 2 then -1 else 1.5, 0),
				})
				if w.trail then
					w.trail.Color = ColorSequence.new(efx.core, efx.a2 or efx.a)
				end
			end
		end
	end
	makeEyes(st)
	makeLivingEyes(st)
	live[model] = st
	st.conns = {}
	table.insert(st.conns, model.AncestryChanged:Connect(function(_, parent)
		if not parent then
			teardown(model)
		end
	end))
	if st.pv then
		-- o visual da evolucao substitui o corpo padrao do Tung Tung (so localmente; a fisica nao muda)
		st.hideParts = {}
		local function hidePart(d)
			if d:IsA("BasePart") then
				st.hideParts[d] = true
			end
		end
		for _, d in ipairs(model:GetDescendants()) do
			hidePart(d)
		end
		table.insert(st.conns, model.DescendantAdded:Connect(hidePart))
		table.insert(st.conns, model.DescendantRemoving:Connect(function(d)
			st.hideParts[d] = nil
		end))
		updatePlayerValues(st)
	end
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
	local v = clamp(tonumber(A(st, "MoveSpeedNorm")) or 0, 0, 1)
	local strafe = clamp(tonumber(A(st, "Strafe")) or 0, -1, 1)
	local engaged = A(st, "Engaged") == true
	st.engagedK = (st.engagedK or 0) + ((if engaged then 1 else 0) - (st.engagedK or 0)) * clamp(dt * 4, 0, 1)
	st.vS = (st.vS or 0) + (v - (st.vS or 0)) * clamp(dt * 6, 0, 1)
	v = st.vS
	local ek = st.engagedK
	local freq = (0.75 + 1.25 * v) / math.max(0.6, g.weight)
	st.phase += dt * freq * math.pi * 2
	local ph = st.phase
	local t = st.t
	-- passada: coxa avanca, joelho dobra so na fase de balanco (pe saindo do chao), pe compensa para pisar plano
	local amp = (5 + 30 * v) * (g.swing or 1)
	local fwdAmp = amp * (1 - abs(strafe) * 0.6)
	local s1, s2 = sin(ph), sin(ph + math.pi)
	local c1, c2 = cos(ph), cos(ph + math.pi)
	local kneeR = (6 + 58 * v) * math.max(0, sin(ph - 0.9)) ^ 1.4 + 4 + 6 * v
	local kneeL = (6 + 58 * v) * math.max(0, sin(ph + math.pi - 0.9)) ^ 1.4 + 4 + 6 * v
	setPose(pose, "RightUpperLeg", fwdAmp * s1 + 3 * v, 0, 3 + strafe * 10 * s1)
	setPose(pose, "LeftUpperLeg", fwdAmp * s2 + 3 * v, 0, -3 + strafe * 10 * s2)
	setPose(pose, "RightLowerLeg", -kneeR, 0, 0)
	setPose(pose, "LeftLowerLeg", -kneeL, 0, 0)
	setPose(pose, "RightFoot", (-fwdAmp * s1 + kneeR) * 0.45 * v, 0, 0)
	setPose(pose, "LeftFoot", (-fwdAmp * s2 + kneeL) * 0.45 * v, 0, 0)
	-- quadril gira/inclina com o passo e o tronco contra-gira (marcha natural, sem robo)
	local breath = sin(t * 1.7)
	local sway = sin(t * 0.9) * (1 - v)
	setPose(pose, "Hips", 0, 7 * v * s1, 3 * v * c1 + 1.6 * sway)
	setPose(pose, "Spine", -(3 + 9 * v) - stc.lean * ek * 0.6, -9 * v * s1, -2.2 * v * c1 - 1.2 * sway)
	setPose(pose, "Chest", 1.8 * breath - stc.lean * ek * 0.4, -3 * v * s1, 0)
	setPose(pose, "Neck", (2 + 8 * v) * 0.5 + stc.lean * ek * 0.5, 2 * v * s1, 0)
	-- cabeca estabilizada: compensa quadril/tronco e so olha ao redor quando parado e fora de combate
	setPose(pose, "Head", stc.lean * ek * 0.4 + 1.5 * sin(t * 0.7), 3 * sin(t * 0.37) * (1 - ek) * (1 - v), 0)
	setPose(pose, "Jaw", -1.5 * (0.5 + 0.5 * breath), 0, 0)
	-- bracos: o braco da arma balanca pouco e mantem a lamina pronta; o livre faz o contraponto
	local armedR = style.hands ~= "C"
	local armedL = style.hands == "B"
	local kR = if armedR then 0.22 else 0.6
	local kL = if armedL then 0.22 else 0.6
	setPose(pose, "RightUpperArm", -amp * kR * s1 + 1.5 * breath + (if armedR then 10 else 0), 0, 4 + breath)
	setPose(pose, "LeftUpperArm", -amp * kL * s2 + 1.5 * breath + (if armedL then 10 else 0), 0, -4 - breath)
	setPose(pose, "RightLowerArm", (if armedR then 26 else 14) + 10 * v, 0, 0)
	setPose(pose, "LeftLowerArm", (if armedL then 26 else 14) + 10 * v, 0, 0)
	-- voo: pernas recolhidas para tras, tronco inclinado para a frente
	local flyTarget = clamp((tonumber(A(st, "FlyH")) or 0) * 3, 0, 1)
	st.flyK = (st.flyK or 0) + (flyTarget - (st.flyK or 0)) * clamp(dt * 3, 0, 1)
	local fk = st.flyK
	if fk > 0.01 then
		local glide = sin(t * 2.1)
		for n, val in pairs({ RightUpperLeg = -22 - 4 * glide, LeftUpperLeg = -14 + 4 * glide, RightLowerLeg = -38, LeftLowerLeg = -30,
			RightFoot = 25, LeftFoot = 22, Spine = -14, Chest = -6, Neck = 14, Head = 6 }) do
			local p = pose[n]
			if p then
				p[1] += (val - p[1]) * fk
				p[2] *= 1 - fk
			end
		end
	end
	-- guarda de combate
	local c = stc.crouch * ek * (1 - fk)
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
	return { 0.004 * sway, (-bob - c / 520 + hover), 0, 0 }
end

local function extras(st, pose, actK)
	local t = st.t
	local v = st.vS or 0
	local actName = st.actName
	local dashing = actName:sub(1, 4) == "Dash" and actK > 0.3
	-- asas (ate 3 pares): bater lento parado, mais amplo andando/atacando, recolhidas no dash
	-- no voo: batida forte e assimetrica (desce rapido, sobe devagar) e a asa externa sobe na curva
	local fk = st.flyK or 0
	local wingAmp = (7 + 10 * v + 14 * actK) * (1 - fk) + 40 * fk
	local wingF = (1.3 + 1.4 * v + 1.2 * actK) * (1 - fk) + 2.3 * fk
	st.wingPh = (st.wingPh or 0) + (st.lastDt or 0) * wingF * math.pi
	local bankDeg = math.deg(st.bank or 0)
	for pi, pre in ipairs({ "Wing", "WingB", "WingC" }) do
		for _, sd in ipairs({ { "Right", 1 }, { "Left", -1 } }) do
			local base = sd[1] .. pre
			if st.bones[base .. "1"] then
				local ph0 = st.wingPh + pi * 0.6
				local f = sin(ph0 + 0.45 * sin(ph0) * fk)
				local sweepBack = if dashing then -28 else -4 * v - 10 * fk
				local lift = 8 * fk + sd[2] * bankDeg * 0.5
				for k = 1, 3 do
					local lag = sin(ph0 - k * 0.55 + 0.45 * sin(ph0 - k * 0.55) * fk)
					local a = wingAmp * (if k == 1 then 1 else (if k == 2 then 0.55 else 0.35)) * (if k == 1 then f else lag)
					setPose(pose, base .. k, 0, sd[2] * (sweepBack * (if k == 1 then 1 else 0.3)), sd[2] * (a + (if k == 1 then lift else 0)))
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
	if st.pv then
		updatePlayerValues(st)
	end
	local state = A(st, "ActionState")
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
		updateEyesAndFury(st, dt, 1e9)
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
	st.lastDt = dt
	local d = (root.Position - camPos).Magnitude
	-- raiz suavizada (o servidor publica a 20 Hz)
	local H = st.H
	local target = root.CFrame * CFrame.new(0, -root.Size.Y * 0.5 - (st.hipH or 0), 0)
	if st.pv then
		-- jogador: fisica local/replicada ja e suave; segue a raiz sem atraso
		st.smoothCF = target
	elseif not st.smoothCF or (st.smoothCF.Position - target.Position).Magnitude > 30 then
		st.smoothCF = target
	else
		st.smoothCF = st.smoothCF:Lerp(target, clamp(dt * 14, 0, 1))
	end
	local pose = tmpPose
	table.clear(pose)
	local rootOff = basePose(st, dt, pose)
	-- golpe/acao atual
	local actK = 0
	local act = A(st, "Act")
	local actT = tonumber(A(st, "ActT")) or 0
	local actS = tonumber(A(st, "ActS")) or 1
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
			-- encadeamento de golpes: mistura a pose anterior por 0.12 s (sem estalo entre golpes do combo)
			if st.lastPose and st.actName ~= "" and act ~= "Death" then
				st.blendFrom = st.blendFrom or {}
				table.clear(st.blendFrom)
				for n, p in pairs(st.lastPose) do
					st.blendFrom[n] = { p[1], p[2], p[3] }
				end
				st.blendT = 0
			end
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
	local nonce = A(st, "HitReactNonce") or 0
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
	-- inclinacao lateral nas curvas durante o voo (a partir da taxa de giro)
	local look = st.smoothCF.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local dYaw = (yaw - (st.lastYaw or yaw) + math.pi) % (2 * math.pi) - math.pi
	st.lastYaw = yaw
	local fk = st.flyK or 0
	local bankT = clamp(dYaw / math.max(dt, 1 / 240) * 0.22, -0.55, 0.55) * fk
	st.bank = (st.bank or 0) + (bankT - (st.bank or 0)) * clamp(dt * 5, 0, 1)
	extras(st, pose, actK)
	-- mistura de transicao entre golpes encadeados
	if st.blendT and st.blendFrom then
		st.blendT += dt
		local k = clamp(st.blendT / 0.12, 0, 1)
		k = k * k * (3 - 2 * k)
		if k >= 1 then
			st.blendT = nil
		else
			for n, a in pairs(st.blendFrom) do
				local b = pose[n] or { 0, 0, 0 }
				pose[n] = { a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k }
			end
		end
	end
	if d < 120 then
		st.lastPose = st.lastPose or {}
		table.clear(st.lastPose)
		for n, p in pairs(pose) do
			st.lastPose[n] = p
		end
	else
		st.lastPose = nil
	end
	-- posiciona o visual
	local scale = H
	local vcf = st.smoothCF * CFrame.new(rootOff[1] * scale, rootOff[2] * scale, rootOff[3] * scale) * CFrame.Angles(0, rad(rootOff[4]), 0)
	if fk > 0.01 then
		local pitch = -0.28 * fk * clamp(st.vS or 0, 0.3, 1)
		vcf = vcf * CFrame.new(0, H * 0.5, 0) * CFrame.Angles(pitch, 0, st.bank) * CFrame.new(0, -H * 0.5, 0)
	end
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
	if st.flyFx then
		st.flyFx.Enabled = (st.flyK or 0) > 0.3 and not st.hidden
	end
	updateEyesAndFury(st, dt, d)
	updateLivingEyes(st, dt)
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
		-- longe = a cada 24 quadros (nunca congelar: o visual nasce na origem e ficaria empilhado la)
		local every = if d < 90 then 1 elseif d < 180 then 2 elseif d < 320 then 4 else 24
		if not st.smoothCF or (frame + (st.model:GetAttribute("SeedOffset") or 0)) % every == 0 then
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
-- personagens dos jogadores: visual da evolucao quando o servidor define Skin (e refaz ao trocar de evolucao)
local function watchCharacter(char)
	if not char then
		return
	end
	local pending = false
	local function refresh()
		pending = false
		teardown(char)
		if char.Parent and char:GetAttribute("Skin") then
			local ok, err = pcall(setup, char)
			if not ok then
				warn("[SkinnedEnemies] player setup", char.Name, err)
			end
		end
	end
	local function schedule()
		if not pending then
			pending = true
			task.delay(0.1, refresh)
		end
	end
	char:GetAttributeChangedSignal("Skin"):Connect(schedule)
	char:GetAttributeChangedSignal("SkinH"):Connect(schedule)
	local plr = Players:GetPlayerFromCharacter(char)
	if plr then
		local c
		c = plr:GetAttributeChangedSignal("EchoEquipped"):Connect(function()
			if plr.Character ~= char then
				c:Disconnect()
				return
			end
			schedule()
		end)
	end
	task.spawn(function()
		char:WaitForChild("HumanoidRootPart", 15)
		char:WaitForChild("Humanoid", 15)
		schedule()
	end)
end
local function watchPlayer(p)
	p.CharacterAdded:Connect(watchCharacter)
	if p.Character then
		watchCharacter(p.Character)
	end
end
for _, p in ipairs(Players:GetPlayers()) do
	watchPlayer(p)
end
Players.PlayerAdded:Connect(watchPlayer)

if not enemiesFolder then
	enemiesFolder = Workspace:WaitForChild("DreamcoreRPGEnemies", 600)
	if not enemiesFolder then
		return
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
		for m, st in pairs(live) do
			if st.pv then
				local r = m:FindFirstChild("HumanoidRootPart")
				if r and st.root ~= r then
					st.root = r
					st.smoothCF = nil
				end
			end
		end
		for _, m in ipairs(enemiesFolder:GetChildren()) do
			local r = m:FindFirstChild("HumanoidRootPart")
			local st = live[m]
			if st then
				-- o root saiu do streaming e voltou como outra instancia: religa (senao o visual congela)
				if r and st.root ~= r then
					st.root = r
					st.smoothCF = nil
				end
			elseif m:GetAttribute("Skin") and r then
				local ok, err = pcall(setup, m)
				if not ok then
					warn("[SkinnedEnemies] setup", m.Name, err)
				end
			end
		end
	end
end)
