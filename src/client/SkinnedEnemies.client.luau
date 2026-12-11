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
local InkDash = require(ReplicatedStorage:WaitForChild("InkDash"))
local WalkClip = (function()
	local ok, m = pcall(function()
		return require(ReplicatedStorage:WaitForChild("WalkClip", 10))
	end)
	return if ok then m else nil
end)()
local setInkHidden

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

-- =====================================================================================
-- VFX DOS GOLPES SINCRONIZADO A ARMA
-- Em cada janela de acerto a ponta real da lamina (ou a mao, nas garras) e registrada quadro a quadro.
-- No meio da janela o plano do golpe e ajustado ao trajeto (soma dos produtos vetoriais em torno do peito):
-- o arco nasce no plano, raio e sentido do corte de verdade; estocadas viram rasgo reto e garras viram
-- tres rasgos paralelos. Cada assinatura (evolucao/inimigo) tem camadas proprias.
-- =====================================================================================
local SIG_STYLE = {
	-- evolucoes do jogador
	sakura = { core = true, petals = 9 },
	petal_crown = { core = true, line = true, petals = 5, sparks = 4, thin = true },
	magma = { thick = true, embers = 16, core = true },
	-- TT4 Garra de Ignivar (08/12): garras grandes de magma — quatro rasgos largos, crescente incandescente,
	-- brasas e fumaca escura; bem maior que antes (big)
	claw_magma = { rake = true, embers = 22, big = 1.8, magma = true, smoke = 3, core = true },
	profane = { thick = true, dark = true, smoke = 5, sparks = 5 },
	dual_abyss = { dark = true, shards = 5, core = true },
	dawn = { line = true, sparks = 8, core = true, thin = true },
	judgment = { core = true, thick = true, sparks = 10, line = true },
	-- inimigos
	fang = { line = true, sparks = 6 },
	claw = { rake = true, sparks = 6 },
	abyss_rend = { rake = true, dark = true, shards = 5, smoke = 3, big = 1.35 }, -- E09: rasgos do abismo (escuros)
	lava_quake = { thick = true, embers = 12, smoke = 3 }, -- E02: lava pesada (nao reusa "magma" da TT3)
	club = { thick = true, smoke = 4 },
	eruption = { thick = true, embers = 18, core = true },
	feather = { line = true, sparks = 6, celestial = true },
	horn_twin = { core = true, embers = 8, sparks = 4, line = true },
	demon_dual = { dark = true, thick = true, shards = 6, smoke = 4, core = true },
	seraph = { core = true, line = true, sparks = 8, celestial = true, thin = true },
	seraph_guard = { core = true, thick = true, sparks = 8, celestial = true },
	divine = { core = true, thick = true, line = true, sparks = 12, celestial = true },
	reaver = { dark = true, shards = 4, core = true },
	scythe = { thick = true, embers = 10, dark = true },
	soul = { dark = true, smoke = 4, core = true },
	twin_seraph = { line = true, sparks = 8, core = true, celestial = true },
}
local THRUST_NAMES = { Thrust = true, Fencer = true, Flurry = true, T2_Lunge = true, T2_Fleche = true, T7_TripleThrust = true, F7_Pierce = true, F7_Lance = true, SpearVault = false }
local CLAW_NAMES = { ClawR = true, ClawL = true, Pounce = true, ClawRake = true, ClawStorm = true }

local function chestPos(st)
	local b = st.bones.UpperTorso or st.bones.Chest or st.bones.Spine or st.bones.Hips
	if b then
		return b.TransformedWorldCFrame.Position
	end
	return (st.visualCF or CFrame.new()).Position + Vector3.new(0, st.H * 0.55, 0)
end

-- fontes rastreadas: pontas das armas da mao certa; sem arma (garras), as maos
local function swingSources(st, mv)
	local list = {}
	local wsel = mv and mv.weapon or "R"
	for _, w in ipairs(st.weapons) do
		local isL = w.hand.Name:sub(1, 4) == "Left"
		if wsel == "B" or (wsel == "L" and isL) or (wsel ~= "L" and not isL) then
			local tip = w.part:FindFirstChild("BladeTip")
			table.insert(list, { tip = tip, part = w.part, left = isL })
		end
	end
	if #list == 0 then
		for _, hn in ipairs(if wsel == "B" or wsel == "C" then { "RightHand", "LeftHand" } elseif wsel == "L" then { "LeftHand" } else { "RightHand" }) do
			local b = st.bones[hn]
			if b then
				table.insert(list, { bone = b, left = hn == "LeftHand" })
			end
		end
	end
	return list
end

local function sourcePos(s)
	if s.tip then
		return s.tip.WorldPosition
	elseif s.part then
		return s.part.Position
	elseif s.bone then
		return s.bone.TransformedWorldCFrame.Position
	end
	return nil
end

-- impacto pesado no chao (golpes heavy de esmagar, quedas e finalizadores)
local function heavyGroundFX(st, moveName, gp)
	local fx = st.style.fx
	local sig = fx.sig
	local reach = st.style.ai.reach
	local mv = Moves[moveName]
	local base = moveName:gsub("_L$", "")
	VFXKit.groundCrack(gp, reach * 0.55, fx.a, 1.6)
	VFXKit.shockRing(gp + Vector3.new(0, 0.3, 0), reach * (if base == "LeapSlam" or (mv and mv.fx == "fall") then 1.3 else 0.8), fx.a, 0.5)
	local cam = Workspace.CurrentCamera
	if cam and (cam.CFrame.Position - gp).Magnitude < 70 then
		VFXKit.shake(if st.style.height >= 13 then 0.6 else 0.35, 7)
	end
	if sig == "eruption" or sig == "scythe" or sig == "magma" or sig == "claw_magma" or sig == "lava_quake" then
		VFXKit.emit("Embers", gp, 26, fx.a)
	elseif sig == "sakura" or sig == "petal_crown" then
		VFXKit.emit("Petals", gp + Vector3.new(0, 1.5, 0), 18, fx.a2 or fx.a)
	elseif sig == "profane" or sig == "soul" then
		VFXKit.emit("Smoke", gp, 8, fx.b)
	elseif sig == "judgment" or sig == "dawn" or sig == "seraph" or sig == "seraph_guard" or sig == "divine" then
		-- pilar de luz curto: feixe vertical com nucleo branco (some em 0.6 s)
		local beam = Instance.new("Part")
		beam.Anchored = true
		beam.CanCollide = false
		beam.CanQuery = false
		beam.CanTouch = false
		beam.CastShadow = false
		beam.Material = Enum.Material.Neon
		beam.Color = fx.core
		beam.Shape = Enum.PartType.Cylinder
		local hgt = if sig == "dawn" or sig == "seraph" then 22 elseif sig == "divine" then 55 else 40
		beam.Size = Vector3.new(hgt, 2, 2)
		beam.CFrame = CFrame.new(gp + Vector3.new(0, hgt * 0.5, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		beam.Parent = Workspace:FindFirstChild("VFXKit_Live") or Workspace
		local pl = Instance.new("PointLight")
		pl.Color = fx.a
		pl.Range = 26
		pl.Brightness = 3.5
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
			local w = 2 * (1 - a) + 0.2
			beam.Size = Vector3.new(hgt, w, w)
			beam.Transparency = a ^ 1.5
		end)
	elseif sig == "dual_abyss" or sig == "claw" or sig == "abyss_rend" or sig == "reaver" or sig == "demon_dual" or sig == "horn_twin" then
		VFXKit.emit("Shards", gp, 8, fx.a)
	end
end

-- dispara o desenho do golpe a partir do trajeto registrado
local function fireSwing(st, tr)
	local pts = tr.pts
	if #pts < 2 then
		return
	end
	local fx = st.style.fx
	local style = SIG_STYLE[fx.sig] or { core = true }
	local H = st.H
	local reach = st.style.ai.reach
	local mv = tr.mv
	local base = tr.act:gsub("_L$", "")
	local O = chestPos(st)
	local p0, pc = pts[1], pts[#pts]
	local col = if tr.left and fx.a2 then fx.a2 else fx.a
	local isFin = mv.fx == "finisher"
	local scale = if isFin then 1.2 else 1
	-- normal do plano do golpe: soma dos produtos vetoriais consecutivos (robusto em giros > 180 graus)
	local n = Vector3.zero
	local swept = 0
	for i = 1, #pts - 1 do
		local a, b = pts[i] - O, pts[i + 1] - O
		n += a:Cross(b)
		if a.Magnitude > 1e-3 and b.Magnitude > 1e-3 then
			swept += math.acos(clamp(a.Unit:Dot(b.Unit), -1, 1))
		end
	end
	local disp = pc - p0
	local thrust = mv.fx == "thrust" or THRUST_NAMES[base] or (swept < rad(22) and disp.Magnitude > H * 0.12)
	local rake = style.rake or CLAW_NAMES[base]
	if thrust then
		local dir = if disp.Magnitude > H * 0.05 then disp.Unit else (st.visualCF or CFrame.new()).LookVector
		local len = reach * 1.15 * scale
		VFXKit.streakLine(pc - dir * len * 0.25, dir, len, col, 0.17)
		VFXKit.streakLine(pc - dir * len * 0.1, dir, len * 0.7, fx.core or Color3.new(1, 1, 1), 0.12)
		VFXKit.emit("Sparks", pc + dir * reach * 0.4, (style.sparks or 4) + 2, col, dir)
		if style.petals then
			VFXKit.emit("Petals", pc, style.petals, fx.a2 or col, dir)
		end
		if style.embers then
			VFXKit.emit("Embers", pc, math.floor(style.embers * 0.5), col, dir)
		end
		return
	end
	if n.Magnitude < 1e-4 then
		return
	end
	n = n.Unit
	local m = pc - O
	m -= n * m:Dot(n)
	if m.Magnitude < 1e-3 then
		return
	end
	m = m.Unit
	local radius = ((p0 - O).Magnitude + (pc - O).Magnitude) * 0.5 * 0.98 * scale
	local tangent = n:Cross(m) -- sentido do movimento da lamina
	if rake then
		-- garras: rasgos paralelos no sentido do golpe, nucleo claro no do meio (big = garras maiores)
		local big = style.big or 1
		local nStreak = if big > 1.5 then 2 else 1
		for i = -nStreak, nStreak do
			local off = n * i * H * 0.05 * big / nStreak * (if nStreak > 1 then 1.4 else 1)
			VFXKit.streakLine(pc + off - tangent * radius * 0.5 * big, tangent, radius * 1.6 * big, if i == 0 then fx.core else col, 0.2 * big)
		end
		local ccf = CFrame.fromMatrix(O, n:Cross(-m), n)
		VFXKit.crescent(ccf, radius * 0.9 * big, col, { sweep = 1, brightness = 2.4, duration = 0.26 })
		if style.magma then
			-- crescente incandescente (nucleo) + borda escura de rocha: le como garra de magma, nao corte de espada
			VFXKit.crescent(ccf, radius * 0.7 * big, fx.core or col, { sweep = 1, brightness = 4, duration = 0.2 })
			VFXKit.crescent(ccf * CFrame.new(0, 0.05, 0), radius * 1.08 * big, fx.b or col, { sweep = 1, brightness = 1.6, duration = 0.4 })
		end
		if style.dark and fx.b then
			VFXKit.crescent(ccf * CFrame.new(0, -0.05, 0), radius * 1.04 * big, fx.b, { sweep = 1, brightness = 1.2, duration = 0.36 })
		end
		VFXKit.emit("Sparks", pc, style.sparks or 6, col, tangent)
		if style.embers then
			VFXKit.emit("Embers", pc, style.embers, col, tangent)
		end
		if style.shards then
			VFXKit.emit("Shards", pc, style.shards, fx.b or col, tangent)
		end
		if style.smoke then
			VFXKit.emit("Smoke", pc, style.smoke, fx.b or col)
		end
		return
	end
	local cf = CFrame.fromMatrix(O, n:Cross(-m), n)
	VFXKit.crescent(cf, radius, col, { sweep = 1, brightness = if style.thin then 2.2 else 2.8, duration = if style.thick then 0.38 else 0.3 })
	if style.core and fx.core then
		VFXKit.crescent(cf, radius * 0.74, fx.core, { sweep = 1, brightness = 4, duration = 0.22 })
	end
	if style.thick then
		VFXKit.crescent(cf * CFrame.new(0, 0.05, 0), radius * 1.13, fx.b or col, { sweep = 1, brightness = 1.8, duration = 0.42 })
	end
	if style.dark and fx.b then
		VFXKit.crescent(cf * CFrame.new(0, -0.05, 0), radius * 1.04, fx.b, { sweep = 1, brightness = 1.2, duration = 0.36 })
	end
	if style.line or isFin then
		VFXKit.streakLine(pc, tangent, radius * 2.4, Color3.new(1, 1, 1):Lerp(col, 0.3), 0.17)
	end
	if style.petals then
		VFXKit.emit("Petals", pc, style.petals, fx.a2 or col, tangent)
	end
	if style.embers then
		VFXKit.emit("Embers", pc, style.embers, col, tangent)
	end
	if style.sparks then
		VFXKit.emit("Sparks", pc, style.sparks, col, tangent)
	end
	if style.shards then
		VFXKit.emit("Shards", pc, style.shards, fx.b or col, tangent)
	end
	if style.smoke then
		VFXKit.emit("Smoke", pc, style.smoke, fx.b or col)
	end
	if style.celestial then
		-- ceu: halo fino no plano do golpe e centelhas brancas subindo
		VFXKit.shockRing(O + m * radius * 0.55, radius * 0.6, Color3.new(1, 1, 1):Lerp(col, 0.25), 0.35, CFrame.fromMatrix(Vector3.zero, n:Cross(-m), n))
		VFXKit.emit("Sparks", pc, 6, Color3.new(1, 1, 1), Vector3.new(0, 1, 0))
	end
	if mv.fx == "spin" or base == "Spin" or base == "SpinRev" or base == "SpinB" then
		VFXKit.shockRing((st.visualCF or CFrame.new(O)).Position + Vector3.new(0, 0.4, 0), reach * 1.1, col, 0.45)
	end
	if isFin and st.isLocal then
		VFXKit.screenFlash(fx.core or col, 0.25, 0.18)
	end
end

-- inicio de uma janela de acerto: abre o rastreio de cada fonte
local function swingFX(st, moveName, hitIdx, h, actS)
	if st.hidden or not st.visualCF then
		return
	end
	local mv = Moves[moveName]
	if not mv then
		return
	end
	st.swingTracks = st.swingTracks or {}
	local win = math.max(0.06, ((h and (h[2] - h[1]) or 0.15) + 0.04) / math.max(0.2, actS or 1))
	for _, s in ipairs(swingSources(st, mv)) do
		local p = sourcePos(s)
		if p then
			table.insert(st.swingTracks, {
				src = s, left = s.left, pts = { p }, t0 = os.clock(), win = win, act = moveName, mv = mv, idx = hitIdx,
			})
		end
	end
	local base = moveName:gsub("_L$", "")
	local lastHit = not mv.hits or hitIdx >= #mv.hits
	if mv.heavy and lastHit and (base == "Overhead" or base == "LeapSlam" or base == "Pounce" or base == "Reap" or mv.fx == "slam" or mv.fx == "fall") then
		local cf = st.smoothCF or st.visualCF -- sem o giro do golpe (TailSlam vira o corpo de costas)
		local gp = Vector3.new(cf.Position.X, st.visualCF.Position.Y, cf.Position.Z) + cf.LookVector * st.style.ai.reach * (if base == "LeapSlam" or mv.fx == "fall" then 0.15 else 0.55)
		task.delay(if base == "LeapSlam" then 0.02 else 0.06, function()
			heavyGroundFX(st, moveName, gp)
		end)
	end
end

-- chamado todo quadro depois de posicionar as armas
local function updateSwingTracks(st)
	local list = st.swingTracks
	if not list or #list == 0 then
		return
	end
	local now = os.clock()
	for i = #list, 1, -1 do
		local tr = list[i]
		local p = sourcePos(tr.src)
		if p and (p - tr.pts[#tr.pts]).Magnitude > 0.02 then
			table.insert(tr.pts, p)
		end
		local el = now - tr.t0
		-- dispara no meio da janela (o arco cresce junto com a lamina) ou no fim se a janela for curta
		if (el >= tr.win * 0.5 and #tr.pts >= 3) or el >= tr.win then
			table.remove(list, i)
			if not st.hidden then
				local ok, err = pcall(fireSwing, st, tr)
				if not ok then
					warn("[SkinnedEnemies] swing", err)
				end
			end
		end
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
	-- 08/12: PUNHO FECHADO. As malhas foram refeitas com os dedos dobrados (fist.py, Blender) e o centro do punho
	-- (G) e o eixo do cabo (a, atravessa o punho do mindinho ao polegar) foram medidos na propria malha. O cabo passa
	-- exatamente por dentro do punho e uma correcao constante do pulso (Q) gira o punho para que a lamina continue
	-- na direcao de repouso antiga (todos os golpes mantem o mesmo angulo de lamina).
	local fistTbl = EnemyStyles.FIST and EnemyStyles.FIST[st.model:GetAttribute("Skin")]
	local fs = fistTbl and fistTbl[side]
	local Qp = nil
	local gb = hand -- osso que carrega a arma
	if fs and fs.bone == "LowerArm" then
		-- malha cuja mao anatomica esta pesada no antebraco (o osso da mao fica numa fita de pano): a arma segue o
		-- antebraco e o cabo atravessa o punho medido, na direcao do proprio punho (sem correcao do pulso)
		local ax = Vector3.new(fs.a[1], fs.a[2], fs.a[3])
		if ax.Magnitude > 1e-3 then
			ax = ax.Unit
			if ax:Dot(blade) < 0 then
				ax = -ax
			end
			blade = ax
			local s3 = blade:Cross(down)
			if s3.Magnitude < 1e-3 then
				s3 = blade:Cross(Vector3.new(0, 0, -1))
			end
			edge = s3.Unit:Cross(blade).Unit
			palm = lp + Vector3.new(fs.G[1], fs.G[2], fs.G[3]) * (st.importH or st.H)
			gb = lower
		end
		fs = nil
	end
	if fs then
		local ax = Vector3.new(fs.a[1], fs.a[2], fs.a[3])
		if ax.Magnitude > 1e-3 then
			ax = ax.Unit
			if ax:Dot(blade) < 0 then
				ax = -ax -- lamina sai pelo lado do polegar
			end
			local Q = arcRotation(ax, blade)
			st.corr[hand.Name] = Q
			local g = Vector3.new(fs.G[1], fs.G[2], fs.G[3]) * (st.importH or st.H)
			palm = hp + Q * g
			Qp = CFrame.new(hp) * Q * CFrame.new(-hp)
		end
	end
	local grip = CFrame.fromMatrix(palm, edge, blade) * CFrame.Angles(0, rad(roll), 0) -- Y local = lamina
	local partRest = grip * CFrame.new(0, -gripY, 0)
	if Qp then
		partRest = Qp:Inverse() * partRest -- no repouso o pulso ja tem Q; a arma acompanha o osso da mao
	end
	st.weaponRel = st.weaponRel or {}
	local rel = st.restModel[gb.Name]:Inverse() * partRest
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
	table.insert(st.weapons, { part = w, hand = gb, rel = rel, trail = trail, glow = pe, size0 = w.Size, gripY = gripY })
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
	pv.FlyH = if m:GetAttribute("Flying") == true or m:GetAttribute("AbilityFlying") == true then 1 else 0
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
	-- pernas do A-pose (Meshy) abertas demais: a coxa vai para quase vertical (pes sob o quadril) e o pe
	-- recebe a rotacao inversa para continuar plano no chao
	for _, sd in ipairs({ { "Left", -1 }, { "Right", 1 } }) do
		local ul, ll = st.restModel[sd[1] .. "UpperLeg"], st.restModel[sd[1] .. "LowerLeg"]
		if ul and ll then
			local dd = ll.Position - ul.Position
			if dd.Magnitude > 1e-3 then
				dd = dd.Unit
				local target = Vector3.new(sd[2] * 0.045, -1, dd.Z * 0.3).Unit
				if dd:Dot(target) < 0.9995 then
					st.corr[sd[1] .. "UpperLeg"] = arcRotation(dd, target)
					if st.restModel[sd[1] .. "Foot"] then
						st.corr[sd[1] .. "Foot"] = arcRotation(target, dd)
					end
				end
			end
		end
	end
	do
		local ul, ft = st.restModel.RightUpperLeg or st.restModel.LeftUpperLeg, st.restModel.RightFoot or st.restModel.LeftFoot
		st.legLen = if ul and ft and ul.Position.Y - ft.Position.Y > 0.3 then (ul.Position.Y - ft.Position.Y) * 1.08 else nil
		-- comprimentos REAIS de coxa e canela (o IK precisa deles para o pe de apoio nao deslizar)
		local rm = st.restModel
		for _, sd in ipairs({ "Right", "Left" }) do
			local a, b, c = rm[sd .. "UpperLeg"], rm[sd .. "LowerLeg"], rm[sd .. "Foot"]
			if a and b and c and not st.legL1 then
				local l1, l2 = (b.Position - a.Position).Magnitude, (c.Position - b.Position).Magnitude
				if l1 > 0.2 and l2 > 0.2 then
					st.legL1, st.legL2 = l1, l2
				end
			end
		end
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

---------------------------------------------------------------------------
-- 09/12: LOCOMOCAO DAS EVOLUCOES DO JOGADOR (refeita do zero)
-- Maquina de estados Idle / Andar / Correr / Pulo / Queda / Pouso. Pes plantados por IK de duas juntas: durante o
-- apoio o pe recua exatamente na velocidade do chao (sem deslizar); no balanco ele volta por uma curva suave.
-- A cadencia sai da velocidade horizontal REAL e da passada (proporcional ao comprimento da perna de cada rig).
-- Personalidade por mundo: Sakura elegante, Vulcao pesado, Inferno ameacador, Ceu imponente.
---------------------------------------------------------------------------
local PERSONA = {
	-- lean (graus p/ frente), chest (peito aberto), arm (balanco), elbow, out (bracos abertos), stride, cadence,
	-- bob (sobe-desce), head (cabeca), sway (quadril), land (amortecimento), width (afastamento dos pes, graus)
	sakura = { lean = 2, chest = 2, arm = 0.85, elbow = 0.9, out = 3, stride = 1.0, cadence = 1.0, bob = 0.85, head = 0, sway = 1.0, land = 0.9, width = 0 },
	volcano = { lean = 6, chest = -1, arm = 1.05, elbow = 1.1, out = 9, stride = 0.92, cadence = 0.92, bob = 1.35, head = 3, sway = 1.4, land = 1.35, width = 0.8 },
	inferno = { lean = 9, chest = -3, arm = 0.75, elbow = 1.25, out = 7, stride = 1.0, cadence = 0.96, bob = 0.9, head = 7, sway = 0.8, land = 1.1, width = 0.4 },
	sky = { lean = 1, chest = 4, arm = 0.7, elbow = 0.8, out = 4, stride = 1.08, cadence = 0.95, bob = 0.75, head = -2, sway = 0.7, land = 0.85, width = 0.3 },
}
local function personaOf(st)
	if st.persona then
		return st.persona
	end
	local skin = tostring(st.skin or "")
	local n = tonumber(skin:match("^TT(%d)")) or 1
	st.persona = if n <= 2 then PERSONA.sakura elseif n <= 4 then PERSONA.volcano elseif n <= 6 then PERSONA.inferno else PERSONA.sky
	return st.persona
end

local function smooth01(x)
	x = clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- IK planar (sagital) de duas juntas: devolve coxa (+ = para frente) e joelho (graus, sempre >= 0)
local function legIK(x, y, l1, l2)
	local d = math.sqrt(x * x + y * y)
	d = clamp(d, 0.05, (l1 + l2) * 0.9995)
	local cosK = clamp((l1 * l1 + l2 * l2 - d * d) / (2 * l1 * l2), -1, 1)
	local knee = math.pi - math.acos(cosK)
	local cosA = clamp((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d), -1, 1)
	local thigh = math.atan2(x, y) + math.acos(cosA)
	return math.deg(thigh), math.deg(knee)
end

local WALK_REF = 23 -- velocidade de caminhada do jogador (CombatConfig.PLAYER.WalkSpeed)
local RUN_REF = 36

-- quadros-chave do ciclo (u, graus). Referencia: fases classicas de marcha/corrida (contato, apoio, impulso, passagem)
local WALK_THIGH = { { 0, 22 }, { 0.15, 16 }, { 0.32, 2 }, { 0.6, -17 }, { 0.72, -8 }, { 0.86, 14 }, { 1, 22 } }
local WALK_KNEE = { { 0, 4 }, { 0.12, 16 }, { 0.3, 8 }, { 0.5, 6 }, { 0.62, 30 }, { 0.74, 58 }, { 0.88, 22 }, { 1, 4 } }
local RUN_THIGH = { { 0, 24 }, { 0.12, 12 }, { 0.35, -22 }, { 0.5, -10 }, { 0.68, 20 }, { 0.84, 32 }, { 1, 24 } }
local RUN_KNEE = { { 0, 16 }, { 0.12, 34 }, { 0.35, 16 }, { 0.52, 66 }, { 0.66, 84 }, { 0.84, 48 }, { 1, 16 } }
-- spline ciclica (Hermite/Catmull-Rom nao uniforme): velocidade continua entre os quadros, sem trancos
local function keyInterp(k, u)
	local n = #k - 1 -- o ultimo quadro (u = 1) repete o primeiro
	local i = 1
	while i < n and u > k[i + 1][1] do
		i += 1
	end
	local function P(j)
		local w = 0
		while j < 1 do
			j += n
			w -= 1
		end
		while j > n do
			j -= n
			w += 1
		end
		return k[j][1] + w, k[j][2]
	end
	local u0, v0 = P(i - 1)
	local u1, v1 = P(i)
	local u2, v2 = k[i + 1][1], k[i + 1][2]
	local u3, v3 = P(i + 2)
	if i + 1 == n + 1 then
		u3, v3 = k[2][1] + 1, k[2][2]
	end
	local h = math.max(1e-4, u2 - u1)
	local t = clamp((u - u1) / h, 0, 1)
	local m1 = (v2 - v0) / math.max(1e-4, u2 - u0) * h
	local m2 = (v3 - v1) / math.max(1e-4, u3 - u1) * h
	local t2, t3 = t * t, t * t * t
	return (2 * t3 - 3 * t2 + 1) * v1 + (t3 - 2 * t2 + t) * m1 + (-2 * t3 + 3 * t2) * v2 + (t3 - t2) * m2
end

local function playerLoco(st, dt, pose, spd, vy)
	local P = personaOf(st)
	local H = st.H
	local l1, l2 = st.legL1, st.legL2
	if not l1 then
		local L0 = (st.legLen or H * 0.46) / 1.08
		l1, l2 = L0 * 0.5, L0 * 0.5
	end
	local Lc = l1 + l2 -- quadril -> tornozelo (perna esticada)
	local hum = st.hum
	local flying = (tonumber(A(st, "FlyH")) or 0) > 0.5
	local grounded = flying or (hum and hum.FloorMaterial ~= Enum.Material.Air)
	-- pouso: mede a queda enquanto esta no ar
	if not grounded then
		st.airT = (st.airT or 0) + dt
		st.fallV = math.min(st.fallV or 0, vy)
	elseif (st.airT or 0) > 0.18 then
		st.landK = clamp(-(st.fallV or 0) / 70, 0.35, 1) * P.land
		st.airT = 0
		st.fallV = 0
	else
		st.airT = 0
		st.fallV = 0
	end
	st.landK = math.max(0, (st.landK or 0) - dt * 3.2)
	st.groundK = (st.groundK or 1) + ((if grounded then 1 else 0) - (st.groundK or 1)) * clamp(dt * 14, 0, 1)
	local gK = st.groundK
	-- estados de passo (suavizados): parado -> andar -> correr
	local moveT = clamp((spd - 1.2) / 4, 0, 1)
	st.moveK = (st.moveK or 0) + (moveT - (st.moveK or 0)) * clamp(dt * 10, 0, 1)
	-- velocidade em "pernas por segundo": decide andar x trote x corrida de forma proporcional ao tamanho do rig
	local vn = spd / math.max(0.5, Lc)
	local runT = clamp((vn - 1.6) / 1.8, 0, 1)
	st.runK = (st.runK or 0) + (runT - (st.runK or 0)) * clamp(dt * 6, 0, 1)
	local mv, run = st.moveK, st.runK
	-- CICLO POR QUADROS-CHAVE BIOMECANICOS (u = 0 no contato do calcanhar de cada perna).
	-- coxa: + = para frente; joelho: + = dobrado. Andar: apoio longo, joelho quase reto. Correr: amortece no apoio,
	-- impulsiona, calcanhar sobe atras e o joelho passa a frente (sem "marcha" de joelho alto).
	local duty = 0.6 - 0.25 * run
	local A = clamp(0.55 + 0.13 * vn, 0.55, 1.3) * P.stride -- amplitude cresce com a velocidade
	local function angles(u)
		local tw, kw, tr, kr
		tw = keyInterp(WALK_THIGH, u)
		kw = keyInterp(WALK_KNEE, u)
		tr = keyInterp(RUN_THIGH, u)
		kr = keyInterp(RUN_KNEE, u)
		local th = (tw + (tr - tw) * run) * A
		local kn = (kw + (kr - kw) * run) * (0.75 + 0.25 * A)
		return th, kn
	end
	local function fk(th, kn)
		local a1, a2 = math.rad(th), math.rad(th - kn)
		return l1 * math.sin(a1) + l2 * math.sin(a2), l1 * math.cos(a1) + l2 * math.cos(a2)
	end
	-- SINCRONIA: o pe de apoio percorre D no chao durante o apoio; o corpo tem de andar o mesmo D nesse tempo.
	local xc = fk(angles(0))
	local xo = fk(angles(duty))
	local D = math.max(0.2, xc - xo)
	local f = clamp(spd * duty / D, 0.6, 3.2)
	if mv > 0.01 then
		st.phase01 = ((st.phase01 or 0) + dt * f) % 1
	end
	st.gaitF = f
	local p0 = st.phase01 or 0
	st.hipYawNow = (5 + 3 * run) * P.sway * math.cos(2 * math.pi * (st.phase01 or 0)) * mv
	st.hipRollNow = -2.5 * P.sway * math.sin(2 * math.pi * (st.phase01 or 0)) * mv
	local restV = if st.legLen then st.legLen / 1.08 else Lc * 0.985
	local hy = 0
	local legs = {}
	for i, side in ipairs({ "Right", "Left" }) do
		local u = if i == 1 then p0 else (p0 + 0.5) % 1
		local th, kn = angles(u)
		if u < duty then
			-- APOIO: o pe recua em linha reta exatamente na velocidade do chao (IK); a altura vem do quadro-chave
			local s = u / duty
			local _, ys = fk(th, kn)
			local xl = xc + (xo - xc) * s
			th, kn = legIK(xl, ys, l1, l2)
		end
		-- parado: pernas voltam ao repouso com joelho levemente solto
		th *= mv
		kn = kn * mv + 4 * (1 - mv)
		local _, y = fk(th, kn)
		hy = math.max(hy, y)
		legs[i] = { side = side, u = u, th = th, kn = kn }
	end
	local hipH = hy
	for _, L in ipairs(legs) do
		local u, thigh, knee = L.u, L.th, L.kn
		-- pe: plano no apoio (cancela coxa+joelho), empurra com a ponta no fim do apoio, ponta sobe no balanco
		local toe
		if u < duty then
			local s = u / duty
			toe = (6 * (1 - smooth01(s / 0.2)) - (14 + 16 * run) * smooth01((s - 0.65) / 0.35)) * mv
		else
			local s = (u - duty) / (1 - duty)
			toe = (-(14 + 16 * run) * (1 - smooth01(s / 0.35)) + 12 * math.sin(math.pi * s)) * mv
		end
		local foot = knee - thigh + toe
		local sgn = if L.side == "Right" then 1 else -1
		local cw = if u < duty then 1 else 0.4
		local wd = P.width * (1 - 0.6 * run) - 1.2 * run * mv
		pose[L.side .. "UpperLeg"] = { thigh, -st.hipYawNow * cw, sgn * wd - st.hipRollNow * cw }
		pose[L.side .. "LowerLeg"] = { -knee, 0, 0 }
		pose[L.side .. "Foot"] = { foot, 0, -sgn * wd }
	end
	-- tronco: contra-rotacao do quadril, inclinacao cresce com a corrida, cabeca estavel
	local c2 = math.cos(2 * math.pi * p0)
	local s2 = math.sin(2 * math.pi * p0)
	local breath = math.sin(st.t * 1.6)
	local lean = (P.lean * 0.4 + (3 + P.lean * 0.6) * mv + 9 * run) * gK
	pose.Hips = { 0, st.hipYawNow, st.hipRollNow }
	pose.Spine = { -lean * 0.55 + 0.4 * breath, -(4 + 3 * run) * c2 * mv, 1.2 * s2 * mv }
	pose.Chest = { -lean * 0.45 + P.chest * 0.5 + 1.1 * breath, -(3 + 5 * run) * c2 * mv, 0 }
	pose.Neck = { lean * 0.5 + P.head * 0.6 - 0.4 * breath, (3 + 2 * run) * c2 * mv, 0 }
	pose.Head = { lean * 0.4 + P.head * 0.4, (2 + 2 * run) * c2 * mv * 0.5, 0 }
	pose.Jaw = { -1.2 * (0.5 + 0.5 * breath), 0, 0 }
	-- bracos: contraponto das pernas (braco direito vai a frente quando a perna esquerda vai)
	local style = st.style
	local armedR = style.hands ~= "C"
	local armedL = style.hands == "B"
	local armA = (16 + 30 * run) * P.arm * mv
	local elb = (12 + 62 * run) * P.elbow
	local function arm(side, armed, phSign)
		local sgn = if side == "Right" then 1 else -1
		local sw = armA * phSign * c2
		if armed then
			-- braco da arma: segura a lamina pronta a frente do corpo, balanca pouco
			pose[side .. "UpperArm"] = { 12 + sw * 0.35 + 6 * run, 0, sgn * (P.out * 0.6 + 4) }
			pose[side .. "LowerArm"] = { 26 + 14 * run, 0, 0 }
		else
			pose[side .. "UpperArm"] = { 4 + sw + 4 * run, 0, sgn * (P.out + 2 * run) + sgn * 0.8 * breath }
			pose[side .. "LowerArm"] = { 10 + elb * mv * (0.55 + 0.45 * math.max(0, phSign * c2)), 0, 0 }
		end
	end
	arm("Right", armedR, -1)
	arm("Left", armedL, 1)
	-- NO AR (pulo/queda): sem passada; encolhe subindo, estende as pernas caindo
	local air = 1 - gK
	if air > 0.01 and not flying then
		local up = clamp(vy / 30, 0, 1)
		local down = clamp(-vy / 40, 0, 1)
		local tgt = {
			RightUpperLeg = { 34 * up + 12 * down, 0, 3 }, LeftUpperLeg = { 12 * up - 4 * down, 0, -3 },
			RightLowerLeg = { -(58 * up + 16 * down), 0, 0 }, LeftLowerLeg = { -(26 * up + 24 * down), 0, 0 },
			RightFoot = { 18 * up - 8 * down, 0, 0 }, LeftFoot = { 10 * up - 4 * down, 0, 0 },
			Spine = { -6 * up + 2 * down, 0, 0 }, Chest = { -2 * up + 3 * down, 0, 0 },
		}
		if not armedR then
			tgt.RightUpperArm = { 20 * up - 8 * down, 0, 18 + 16 * down }
			tgt.RightLowerArm = { 30, 0, 0 }
		end
		if not armedL then
			tgt.LeftUpperArm = { 20 * up - 8 * down, 0, -(18 + 16 * down) }
			tgt.LeftLowerArm = { 30, 0, 0 }
		end
		for n, v in pairs(tgt) do
			local p = pose[n] or { 0, 0, 0 }
			pose[n] = { p[1] + (v[1] - p[1]) * air, p[2] + (v[2] - p[2]) * air, p[3] + (v[3] - p[3]) * air }
		end
	end
	-- POUSO: flexiona joelhos e quadril e recupera (peso proporcional a altura da queda)
	local lk = st.landK
	local drop = 0
	if lk > 0.01 then
		local k = math.sin(math.min(1, lk) * math.pi * 0.5)
		local dh = Lc * 0.16 * k
		local th, kn = legIK(0, hipH - dh, l1, l2)
		local th0, kn0 = legIK(0, hipH, l1, l2)
		for _, side in ipairs({ "Right", "Left" }) do
			local p = pose[side .. "UpperLeg"]
			pose[side .. "UpperLeg"] = { p[1] + (th - th0) * gK, p[2], p[3] }
			local q = pose[side .. "LowerLeg"]
			pose[side .. "LowerLeg"] = { q[1] - (kn - kn0) * gK, 0, 0 }
			local r = pose[side .. "Foot"]
			pose[side .. "Foot"] = { r[1] + ((kn - kn0) - (th - th0)) * gK, r[2], r[3] }
		end
		pose.Spine[1] -= 8 * k
		drop = dh * gK
	end
	-- deslocamento vertical do corpo (fracao da altura) para manter o pe de apoio no chao
	return -((restV - hipH) * gK + drop) / H
end


local function basePose(st, dt, pose)
	local style = st.style
	local g = style.gait
	local stc = style.stance
	local strafe = clamp(tonumber(A(st, "Strafe")) or 0, -1, 1)
	local engaged = A(st, "Engaged") == true
	st.engagedK = (st.engagedK or 0) + ((if engaged then 1 else 0) - (st.engagedK or 0)) * clamp(dt * 4, 0, 1)
	local ek = st.engagedK
	local t = st.t
	local H = st.H
	-- velocidade REAL do corpo (medida do proprio deslocamento suavizado): a passada acompanha o chao, sem deslizar
	local cfp = st.smoothCF and st.smoothCF.Position
	local spd, vy = 0, 0
	if cfp and st.lastGaitP and dt > 1e-4 then
		local dp = cfp - st.lastGaitP
		spd = Vector3.new(dp.X, 0, dp.Z).Magnitude / dt
		vy = dp.Y / dt
		if spd > 140 then
			spd, vy = 0, 0 -- teleporte/respawn
		end
	end
	st.lastGaitP = cfp
	if st.pv then
		-- jogador: a fisica local e exata (sem o ruido de quadro do deslocamento)
		local vel = st.root.AssemblyLinearVelocity
		spd = Vector3.new(vel.X, 0, vel.Z).Magnitude
		vy = vel.Y
	end
	st.spdS = (st.spdS or 0) + (spd - (st.spdS or 0)) * clamp(dt * 9, 0, 1)
	st.vyS = (st.vyS or 0) + (vy - (st.vyS or 0)) * clamp(dt * 5, 0, 1)
	spd = st.spdS
	local moving = clamp((spd - 0.6) / 3, 0, 1)
	-- caminhada x corrida em alturas de corpo por segundo (gigantes andam devagar, pequenos correm)
	local sh = spd / math.max(2, H)
	local r0, r1 = if st.pv then 2.4 else 1.0, if st.pv then 3.4 else 2.3
	local run = clamp((sh - r0) / (r1 - r0), 0, 1) * moving
	st.vS = clamp(spd / 26, 0, 1)
	local v = st.vS
	-- amplitude e cadencia: comprimento de passada = 2 L sen(A) (+ fase de voo na corrida)
	local L = st.legLen or H * 0.44
	local swing = g.swing or 1
	local kStride = 4 * L * (1 + 0.8 * run)
	local fMax = (2.0 + 0.6 * run) / math.max(0.75, g.weight ^ 0.5)
	local Abase = (22 + 18 * run) * swing
	local need = math.deg(math.asin(math.min(0.97, spd / math.max(0.1, kStride * fMax))))
	local Adeg = math.min(58, math.max(Abase, need))
	local f = clamp(spd / math.max(0.05, kStride * math.sin(rad(Adeg))), 0.45, fMax)
	if moving > 0.01 then
		st.phase += dt * f * math.pi * 2
	end
	local ph = st.phase
	local Am = Adeg * moving * (1 - abs(strafe) * 0.4)
	-- pernas (direita = ph, esquerda = ph + pi)
	local function leg(side, phi)
		local s, c = sin(phi), cos(phi)
		local th = Am * s
		local knee = (30 + 62 * run) * moving * math.max(0, cos(phi + 0.35)) ^ 1.3 -- balanco: tira o pe do chao
			+ (5 + 9 * run) * moving * math.max(0, -c) * 0.7 -- apoio: amortece o peso
			+ 2
		-- pe plano no apoio; empurra com a ponta ao sair e levanta a ponta no balanco
		local foot = (-th + knee) * 0.92 - 20 * run * moving * math.max(0, -s) * math.max(0, c) + 6 * moving * math.max(0, s) * math.max(0, c)
		setPose(pose, side .. "UpperLeg", th + 2 * run * moving, 0, (if side == "Right" then 1 else -1) * 0.8 + strafe * 7 * s)
		setPose(pose, side .. "LowerLeg", -knee, 0, 0)
		setPose(pose, side .. "Foot", foot, 0, 0)
	end
	leg("Right", ph)
	leg("Left", ph + math.pi)
	local s1, c1 = sin(ph), cos(ph)
	-- respiracao: unico movimento parado (pedido do criador: idle sem mexer membros)
	local breath = sin(t * 1.6)
	-- quadril gira com o passo; tronco contra-gira; inclinacao para frente cresce na corrida
	setPose(pose, "Hips", 0, 6 * moving * s1, 2.5 * moving * c1)
	setPose(pose, "Spine", -(2 + 10 * run) * moving + 0.4 * breath - stc.lean * ek * 0.6, -7 * moving * s1, -1.5 * moving * c1)
	setPose(pose, "Chest", 1.2 * breath - 2 * run * moving - stc.lean * ek * 0.4, -3 * moving * s1, 0)
	setPose(pose, "Neck", (3 + 7 * run) * moving + stc.lean * ek * 0.5 - 0.5 * breath, 2 * moving * s1, 0)
	local look = if st.pv then 0 else 3 * sin(t * 0.37) * (1 - ek) * (1 - moving)
	setPose(pose, "Head", stc.lean * ek * 0.4 + 2 * run * moving, look, 0)
	setPose(pose, "Jaw", -1.2 * (0.5 + 0.5 * breath), 0, 0)
	-- bracos: contraponto das pernas; o braco da arma segura a lamina pronta e balanca pouco
	local armedR = style.hands ~= "C"
	local armedL = style.hands == "B"
	local armA = (18 + 26 * run) * moving
	local kR = if armedR then 0.3 else 1
	local kL = if armedL then 0.3 else 1
	local elbow = (8 + 62 * run) * moving
	setPose(pose, "RightUpperArm", -armA * kR * s1 + (if armedR then 10 else 3), 0, (if armedR then 4 else -5) + 0.8 * breath)
	setPose(pose, "LeftUpperArm", armA * kL * s1 + (if armedL then 10 else 3), 0, (if armedL then -4 else 5) - 0.8 * breath)
	setPose(pose, "RightLowerArm", (if armedR then 24 else 10) + elbow * (if armedR then 0.5 else 1), 0, 0)
	setPose(pose, "LeftLowerArm", (if armedL then 24 else 10) + elbow * (if armedL then 0.5 else 1), 0, 0)
	-- CAMINHADA DAS EVOLUCOES (pedido do criador 08/12): "Casual Walk" da biblioteca Meshy convertida em poses
	-- canonicas (WalkClip). A cadencia segue a velocidade real e a passada cresce com ela: o pe de apoio acompanha o
	-- chao (sem deslizar) e o estilo da caminhada casual (postura, balanco dos bracos, quadril) e preservado.
	local wW = 0 -- 09/12: jogadores usam playerLoco (WalkClip aposentado)
	if wW > 0.01 then
		local Lg = st.legLen or H * 0.44
		local s1 = WalkClip.strideL * Lg
		local sinA = math.sin(rad(WalkClip.clipAmp))
		local need = spd / 2.2 -- passada para no maximo 2.2 ciclos/s
		local kA = clamp(math.deg(math.asin(math.min(0.97, need / math.max(0.1, s1) * sinA))) / WalkClip.clipAmp, 1, 2.3)
		local stride = s1 * math.sin(rad(WalkClip.clipAmp * kA)) / sinA
		local fw = clamp(spd / math.max(0.1, stride), 0.35, 2.6)
		st.walkPh = ((st.walkPh or 0) + dt * fw) % 1
		local n = WalkClip.N
		local u = st.walkPh * n
		local i0 = math.floor(u)
		local fr = u - i0
		local i1 = (i0 + 1) % n
		i0 += 1
		i1 += 1
		local kArm = 1 + (kA - 1) * 0.45
		for bn, arr in pairs(WalkClip.bones) do
			local ax, ay, az = arr[1], arr[2], arr[3]
			local x = ax[i0] + (ax[i1] - ax[i0]) * fr
			local y = ay[i0] + (ay[i1] - ay[i0]) * fr
			local z = az[i0] + (az[i1] - az[i0]) * fr
			if bn:find("Leg") or bn:find("Foot") then
				x *= kA
			elseif bn:find("Arm") then
				x *= kArm
			end
			-- braco da arma: balanca menos e fica um pouco a frente (segura a lamina)
			if (bn == "RightUpperArm" and style.hands ~= "C") or (bn == "LeftUpperArm" and style.hands == "B") then
				x = x * 0.45 + 10
			elseif (bn == "RightLowerArm" and style.hands ~= "C") or (bn == "LeftLowerArm" and style.hands == "B") then
				x = math.max(x, 22)
			end
			local p = pose[bn]
			if p then
				p[1] += (x - p[1]) * wW
				p[2] += (y - p[2]) * wW
				p[3] += (z - p[3]) * wW
			else
				pose[bn] = { x * wW, y * wW, z * wW }
			end
		end
		local hy = WalkClip.hipsY
		st.walkBob = (hy[i0] + (hy[i1] - hy[i0]) * fr) * kA * wW
	else
		st.walkBob = 0
	end
	if st.pv then
		st.walkBob = playerLoco(st, dt, pose, spd, vy)
	end
	-- VOO: pose dinamica pela velocidade (pairar ereto -> cruzeiro deitado como planador; subir/mergulhar)
	local flyTarget = clamp((tonumber(A(st, "FlyH")) or 0) * 3, 0, 1)
	st.flyK = (st.flyK or 0) + (flyTarget - (st.flyK or 0)) * clamp(dt * 3, 0, 1)
	local fk = st.flyK
	if fk > 0.01 then
		local cruise = clamp(spd / 34, 0, 1)
		local climb = clamp(st.vyS / 24, -1, 1)
		st.flyCruise = cruise
		local beat = sin(st.wingPh or t * 3)
		local kick = sin(t * 1.7)
		local hover = 1 - cruise
		local target = {
			-- pairando: pernas soltas com leve pedalada; cruzeiro: pernas estendidas juntas e pontas dos pes esticadas
			RightUpperLeg = { 10 * hover + 5 * kick * hover - 8 * cruise, 0, 1 },
			LeftUpperLeg = { 4 * hover - 5 * kick * hover - 6 * cruise, 0, -1 },
			RightLowerLeg = { -(22 * hover + 6 * cruise) + 4 * kick * hover, 0, 0 },
			LeftLowerLeg = { -(30 * hover + 9 * cruise) - 4 * kick * hover, 0, 0 },
			RightFoot = { -12 * hover - 28 * cruise, 0, 0 },
			LeftFoot = { -10 * hover - 28 * cruise, 0, 0 },
			-- tronco: o corpo inteiro ja inclina na raiz; aqui o peito abre e a cabeca olha para frente
			Hips = { 0, 0, 0 },
			Spine = { -4 * hover + 6 * cruise + 2 * beat * hover, 0, 0 },
			Chest = { 1.5 * beat - 3 * climb, 0, 0 },
			Neck = { 4 * hover + 22 * cruise, 0, 0 },
			Head = { 2 + 16 * cruise, 0, 0 },
			-- bracos livres equilibram no pairar e recolhem ao longo do corpo no cruzeiro
			RightUpperArm = if armedR then { 14 + 6 * cruise, 0, 10 } else { -6 * hover - 34 * cruise + 4 * beat * hover, 0, 22 * hover + 10 * cruise },
			LeftUpperArm = if armedL then { 14 + 6 * cruise, 0, -10 } else { -6 * hover - 34 * cruise - 4 * beat * hover, 0, -(22 * hover + 10 * cruise) },
			RightLowerArm = { if armedR then 34 else 14 + 10 * hover, 0, 0 },
			LeftLowerArm = { if armedL then 34 else 14 + 10 * hover, 0, 0 },
		}
		for n, val in pairs(target) do
			local p = pose[n]
			if p then
				p[1] += (val[1] - p[1]) * fk
				p[2] += (val[2] - p[2]) * fk
				p[3] += (val[3] - p[3]) * fk
			else
				pose[n] = { val[1] * fk, val[2] * fk, val[3] * fk }
			end
		end
		-- inclinacao do corpo inteiro (aplicada na raiz em updateEnemy): deita no cruzeiro, ergue ao subir
		st.flyPitch = -(8 + 52 * cruise) * (1 - 0.45 * math.max(0, climb)) - 14 * math.max(0, -climb) * (0.4 + cruise)
	else
		st.flyCruise = 0
		st.flyPitch = 0
	end
	-- guarda de combate
	local c = stc.crouch * ek * (1 - fk) * (if st.pv then (1 - moving) * (st.groundK or 1) else (1 - 0.6 * moving))
	setPose(pose, "RightUpperLeg", c, 0, 2 * ek)
	setPose(pose, "LeftUpperLeg", c * 0.6, 0, -2 * ek)
	setPose(pose, "RightLowerLeg", -c * 1.8, 0, 0)
	setPose(pose, "LeftLowerLeg", -c * 1.5, 0, 0)
	setPose(pose, "RightFoot", c * 0.8, 0, 0)
	setPose(pose, "LeftFoot", c * 0.7, 0, 0)
	local gd = stc.guard * ek * (1 - 0.5 * moving)
	if style.hands == "C" then
		setPose(pose, "RightUpperArm", 30 * gd, 0, 18 * gd)
		setPose(pose, "LeftUpperArm", 30 * gd, 0, -18 * gd)
		setPose(pose, "RightLowerArm", 30 * gd, 0, 0)
		setPose(pose, "LeftLowerArm", 30 * gd, 0, 0)
	elseif style.hands == "B" then
		-- duas armas: bracos abertos para fora do tronco (antes a lamina direita atravessava o peito do Emperathor)
		setPose(pose, "RightUpperArm", 24 * gd, 8 * gd, 26 * gd)
		setPose(pose, "RightLowerArm", 34 * gd, 0, 0)
		setPose(pose, "LeftUpperArm", 22 * gd, -8 * gd, -26 * gd)
		setPose(pose, "LeftLowerArm", 34 * gd, 0, 0)
	else
		setPose(pose, "RightUpperArm", 28 * gd, -10 * gd, 6 * gd)
		setPose(pose, "RightLowerArm", 40 * gd, 0, 0)
		setPose(pose, "LeftUpperArm", 8 * gd, 0, -6 * gd)
		setPose(pose, "LeftLowerArm", 24 * gd, 0, 0)
	end
	-- sobe e desce com a passada: caminhada mais alta no apoio medio, corrida mais baixa (amortece)
	local bobAmp = (0.01 + 0.018 * run) * (g.bounce or 1) * moving * (1 - fk)
	local bob = bobAmp * cos(ph * 2) * (1 - 2 * run)
	if st.pv then
		bob = (st.walkBob or 0) * (1 - fk)
	end
	-- no voo o corpo acompanha a batida das asas
	local wingBob = 0.012 * fk * (1 - (st.flyCruise or 0) * 0.7) * sin((st.wingPh or 0) + 1.2)
	local hover = (g.hover or 0) * (0.05 + 0.02 * sin(t * 1.3))
	return { 0, (bob - c / 520 + hover + wingBob), 0, 0 }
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

local INK_DASH_ACTS = { DashF = true, DashB = true, DashL = true, DashR = true, DashJumpB = true }
-- some o corpo inteiro (malhas, armas, olhos, aura) durante o dash de tinta
function setInkHidden(st, on)
	st.inkHidden = on
	local k = if on then 1 else 0
	-- emissores: lembra quem estava ligado para nao acender efeitos que estavam desligados
	st.inkPrev = st.inkPrev or {}
	local function em(e)
		if on then
			st.inkPrev[e] = e.Enabled
			e.Enabled = false
		elseif st.inkPrev[e] ~= nil then
			e.Enabled = st.inkPrev[e]
			st.inkPrev[e] = nil
		end
	end
	for p in pairs(st.parts) do
		p.LocalTransparencyModifier = k
	end
	for _, w in ipairs(st.weapons) do
		w.part.LocalTransparencyModifier = k
		if w.trail and on then
			w.trail.Enabled = false
		end
		for _, d in ipairs(w.part:GetDescendants()) do
			if d:IsA("ParticleEmitter") then
				em(d)
			end
		end
	end
	for _, e in ipairs(st.eyes or {}) do
		if e.part then
			e.part.LocalTransparencyModifier = k
		end
	end
	for _, e in ipairs(st.living or {}) do
		for _, p in ipairs(e.parts) do
			p.LocalTransparencyModifier = k
		end
	end
	for _, e in ipairs(st.aura or {}) do
		if typeof(e) == "Instance" and e:IsA("ParticleEmitter") then
			em(e)
		end
	end
	if st.light then
		em(st.light)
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
		-- habilidades: o corpo some (desaparecer/teleporte) enquanto o servidor marcar AbHidden
		local hid = m:GetAttribute("AbHidden") == true
		if hid ~= (st.abHid == true) then
			st.abHid = hid
			setInkHidden(st, hid)
		end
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
	-- DASH GLOBAL DE TINTA: inimigos (estado Dash / golpes de esquiva) e jogadores (atributo local do dash)
	do
		local actNow = A(st, "Act")
		local dashOn = state == "Dash"
		if not dashOn and actNow and INK_DASH_ACTS[actNow] then
			local mvd = Moves[actNow]
			local el = (serverNow() - (tonumber(A(st, "ActT")) or 0)) * (tonumber(A(st, "ActS")) or 1)
			dashOn = mvd ~= nil and el >= 0 and el < mvd.dur * 0.8
		end
		if st.pv then
			local it = tonumber(m:GetAttribute("InkDashT"))
			dashOn = it ~= nil and os.clock() - it < (tonumber(m:GetAttribute("InkDashDur")) or 0.24)
		end
		st.dashOn = dashOn
		if dashOn and not st.inkRunning and st.smoothCF then
			st.inkRunning = true
			InkDash.run({
				getCF = function()
					return if st.root.Parent then st.smoothCF else nil
				end,
				H = st.H,
				dur = 0.7,
				isActive = function()
					return st.dashOn == true
				end,
				tint = st.style.inkTint,
				setHidden = function(on)
					setInkHidden(st, on)
					if not on then
						st.inkRunning = false
					end
				end,
			})
		end
	end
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
			-- 10/12: golpes "upper" (cargas das habilidades) deixam as pernas com a locomocao quando o jogador anda
			local legK = 0
			if mv.upper and st.root then
				local v = st.root.AssemblyLinearVelocity
				local spd = Vector3.new(v.X, 0, v.Z).Magnitude
				st.upperLegK = (st.upperLegK or 0) + (clamp((spd - 1) / 5, 0, 1) - (st.upperLegK or 0)) * clamp(dt * 10, 0, 1)
				legK = st.upperLegK
			end
			if legK > 0.01 then
				for n in pairs(clip) do
					if n:find("Leg") or n:find("Foot") then
						local v = clip[n]
						local b = pose[n] or { 0, 0, 0 }
						clip[n] = { v[1] + (b[1] - v[1]) * legK, v[2] + (b[2] - v[2]) * legK, v[3] + (b[3] - v[3]) * legK }
					end
				end
				cr = { cr[1] * (1 - legK), cr[2] * (1 - legK), cr[3] * (1 - legK), cr[4] }
			end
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
				if not clip[n] and not n:find("Wing") and not n:find("Tail") and not n:find("Cape") and not (legK > 0.01 and (n:find("Leg") or n:find("Foot"))) then
					local k = 1 - actK * 0.85
					pose[n] = { b[1] * k, b[2] * k, b[3] * k }
				end
			end
			rootOff = {
				rootOff[1] + cr[1] * actK, rootOff[2] + cr[2] * actK, rootOff[3] + cr[3] * actK, rootOff[4] + cr[4] * actK,
			}
			-- jogador: o arco de salto do golpe e visual (o servidor nao sobe o root do jogador)
			if st.pv and mv.jump and act ~= "Death" and not (st.flyK and st.flyK > 0.3) then
				local ja, jb, jh = mv.jump[1], mv.jump[2], mv.jump[3]
				if tt > ja and tt < jb then
					rootOff[2] += sin(math.pi * (tt - ja) / (jb - ja)) * jh * 0.65
				end
			end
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
							local ok, err = pcall(swingFX, st, act, i, h, actS)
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
	-- personagens de tunica longa: pernas e asas presas ao manto mexem pouco (sem rasgar a malha)
	local robe = st.style.robe
	if robe then
		for n, p in pairs(pose) do
			local k = if n:find("Leg") or n:find("Foot") then robe.legs elseif n:find("WingC") then robe.wingC elseif n:find("WingB") then (robe.wingB or 1) else nil
			if k then
				pose[n] = { p[1] * k, p[2] * k, p[3] * k }
			end
		end
	end
	-- posiciona o visual
	local scale = H
	local vcf = st.smoothCF * CFrame.new(rootOff[1] * scale, rootOff[2] * scale, rootOff[3] * scale) * CFrame.Angles(0, rad(rootOff[4]), 0)
	if fk > 0.01 then
		-- o corpo inteiro deita no cruzeiro (pitch calculado em basePose); os golpes aereos endireitam o tronco
		local pitch = rad(st.flyPitch or 0) * fk * (1 - 0.6 * actK)
		st.pitchS = (st.pitchS or 0) + (pitch - (st.pitchS or 0)) * clamp(dt * 4, 0, 1)
		vcf = vcf * CFrame.new(0, H * 0.5, 0) * CFrame.Angles(st.pitchS, 0, st.bank) * CFrame.new(0, -H * 0.5, 0)
	end
	st.visualCF = vcf
	for p, off in pairs(st.parts) do
		p.CFrame = vcf * off
	end
	applyPose(st, pose)
	-- 09/12: arma ampliada por habilidade (Fortalecimento Demoniaco: machado 3x), crescendo a partir do punho
	local wsT = if st.pv then (tonumber(m:GetAttribute("WeaponScale")) or 1) else 1
	st.wsK = (st.wsK or 1) + (wsT - (st.wsK or 1)) * clamp(dt * 5, 0, 1)
	local wk = st.wsK
	-- 10/12: arma arremessada por habilidade (Lanca Celestial): some da mao ate voltar (LocalTransparencyModifier)
	local wHidden = st.pv and m:GetAttribute("WeaponHidden") == true
	if wHidden ~= (st.wHidden == true) then
		st.wHidden = wHidden
		for _, w in ipairs(st.weapons) do
			for _, dsc in ipairs(w.part:GetDescendants()) do
				if dsc:IsA("BasePart") then
					dsc.LocalTransparencyModifier = if wHidden then 1 else 0
				elseif dsc:IsA("ParticleEmitter") or dsc:IsA("Trail") or dsc:IsA("Beam") or dsc:IsA("PointLight") then
					if wHidden then
						dsc:SetAttribute("PreHideEnabled", dsc.Enabled)
						dsc.Enabled = false
					else
						dsc.Enabled = dsc:GetAttribute("PreHideEnabled") ~= false
					end
				end
			end
			w.part.LocalTransparencyModifier = if wHidden then 1 else 0
		end
	end
	for _, w in ipairs(st.weapons) do
		if math.abs(wk - 1) > 0.004 then
			w.part.Size = w.size0 * wk
			w.part.CFrame = w.hand.TransformedWorldCFrame * w.rel * CFrame.new(0, -(w.gripY or 0) * (wk - 1), 0)
			w.scaled = true
		else
			if w.scaled then
				w.part.Size = w.size0
				w.scaled = false
			end
			w.part.CFrame = w.hand.TransformedWorldCFrame * w.rel
		end
	end
	updateSwingTracks(st)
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

-- 09/12: consulta local dos rigs (EvoAbilitiesFX usa ossos e armas reais para nascer os efeitos no lugar certo)
do
	local q = ReplicatedStorage:FindFirstChild("SkinRigQuery") or Instance.new("BindableFunction")
	q.Name = "SkinRigQuery"
	q.OnInvoke = function(model)
		local st = live[model]
		if not st then
			return nil
		end
		local ws = {}
		for _, w in ipairs(st.weapons) do
			table.insert(ws, w.part)
		end
		return { visual = st.visual, bones = st.bones, weapons = ws, H = st.H, skin = st.skin }
	end
	q.Parent = ReplicatedStorage
end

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
