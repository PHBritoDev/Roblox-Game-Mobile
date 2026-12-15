--!nolint
-- Habilidades dos inimigos do Inferno (Area 3, rigados E05..E10). Servidor: tempo, posicao e dano.
-- Visual: EnemyAbilitiesFX/FXInfernoEnemy. Identidade do Inferno: energia NEGRA (nucleo preto, borda carmim-violeta,
-- relampagos negros), nunca o laranja do Vulcao.
local Workspace = game:GetService("Workspace")
local EA = require(script.Parent:WaitForChild("EnemyAbilities"))

local Terrain = Workspace.Terrain
local function carveCrater(pos, r, restoreAfter)
	pcall(function()
		local reg = Region3.new(pos - Vector3.new(r + 4, r + 4, r + 4), pos + Vector3.new(r + 4, r * 0.6, r + 4)):ExpandToGrid(4)
		local mats, occ = Terrain:ReadVoxels(reg, 4)
		Terrain:FillBall(pos + Vector3.new(0, r * 0.35, 0), r, Enum.Material.Air)
		Terrain:FillBall(pos - Vector3.new(0, r * 0.62, 0), r * 0.55, Enum.Material.Basalt)
		task.delay(restoreAfter, function()
			pcall(function()
				Terrain:WriteVoxels(reg, 4, mats, occ)
			end)
		end)
	end)
end

return function(api)
	local flat = EA.flat
	local V3 = Vector3.new
	local VOID = Color3.fromRGB(150, 40, 255)
	local function unitFlat(v, fallback)
		local f = flat(v)
		return if f.Magnitude > 0.05 then f.Unit else (fallback or V3(0, 0, -1))
	end
	local function ground(p)
		return EA.groundAt(V3(p.X, p.Y + 4, p.Z), api.groundYAt(p.X, p.Z))
	end
	local function blackFire(e, dur)
		return { kind = "BlackFire", dur = dur or 3, dps = e.spec.damage * 0.16 * api.enemyDamageMult(e), color = VOID }
	end

	-- =================================================================================
	-- 4.1 HABILIDADE 1 — ESPADA LANCADA E CORTE SOMBRIO (texto do criador): lanca uma das espadas no jogador; se
	-- acertar, teleporta IMEDIATAMENTE para tras dele ja com as duas espadas e desfere um enorme ataque sombrio em
	-- X; o golpe provoca uma explosao em formato de X. Energia negra com identidade propria.
	-- =================================================================================
	local TB = { wind = 0.32, speed = 115, life = 1.1, radius = 1.8, homing = 1.1, xLen = 22, xDmg = 1.7, xR = 11 }
	EA.register({
		id = "ThrownBlade",
		cooldown = 0,
		maxTime = 4.5,
		canStart = function(e, root)
			return root ~= nil
		end,
		run = function(ctx)
			local e = ctx.e
			local sk = e.sk
			ctx.onEnd = function()
				if e.model.Parent and e.model:GetAttribute("ActionState") == "Hidden" then
					e.model:SetAttribute("ActionState", "Chase")
				end
				e.model:SetAttribute("BladeOut", nil)
			end
			EA.faceTo(e, ctx:targetPos())
			api.playAnim(e, "Thrust", 1.2, true)
			ctx:fx("wind", { dur = TB.wind })
			if not ctx:at(TB.wind) then
				return
			end
			local from = e.root.Position + e.root.CFrame.LookVector * 2 + V3(0, e.H * 0.15, 0)
			local tp = ctx:targetPos()
			local v = (tp - from).Unit * TB.speed
			e.model:SetAttribute("BladeOut", "R")
			ctx:fx("throw", { from = from, vel = v, target = ctx.targetRoot and ctx.targetRoot.Parent or nil })
			local hitInfo = nil
			local done = false
			EA.spawnProjectile({
				pos = from, vel = v, radius = TB.radius, life = TB.life, homing = { target = ctx.targetRoot, rate = TB.homing },
				onPlayer = function(info, p)
					hitInfo = info
					done = true
					ctx:hitPlayer(info.player, 0.45, "blade", nil, false)
					ctx:fx("stab", { pos = p })
				end,
				onWorld = function(hit)
					done = true
					ctx:fx("stuck", { pos = hit.Position, n = hit.Normal })
				end,
				onExpire = function(p)
					done = true
					ctx:fx("stuck", { pos = p })
				end,
			})
			local t = ctx:elapsed()
			while not done do
				if not ctx:at(ctx:elapsed() + 0.03) then
					return
				end
				if ctx:elapsed() - t > TB.life + 0.2 then
					break
				end
			end
			if not hitInfo then
				-- errou: a lamina volta para a mao
				ctx:fx("recall", {})
				ctx:at(ctx:elapsed() + 0.45)
				e.model:SetAttribute("BladeOut", nil)
				ctx.recover = 0.35
				return
			end
			-- acertou: some e aparece atras do jogador com as duas espadas
			local r = hitInfo.root
			ctx:fx("vanish", { pos = e.root.Position })
			ctx:pose("Hidden")
			if not ctx:at(ctx:elapsed() + 0.12) then
				return
			end
			local look = unitFlat(r.CFrame.LookVector)
			local behind = r.Position - look * 6
			local g = api.groundYAt(behind.X, behind.Z)
			e.pos = V3(behind.X, g, behind.Z)
			local airH = math.max(0, r.Position.Y - g - e.H * 0.4)
			sk.jumpH = if airH > 2 then airH else nil
			EA.faceTo(e, r.Position)
			e.model:SetAttribute("BladeOut", nil)
			ctx:pose("Chase")
			ctx:fx("appear", { pos = e.root.Position })
			api.playAnim(e, "DualCross", 1.5, true)
			ctx.onEnd = function()
				sk.jumpH = nil
				if e.model.Parent and e.model:GetAttribute("ActionState") == "Hidden" then
					e.model:SetAttribute("ActionState", "Chase")
				end
				e.model:SetAttribute("BladeOut", nil)
			end
			if not ctx:at(ctx:elapsed() + 0.28) then
				return
			end
			local c = r.Position
			local dir = unitFlat(c - e.pos, look)
			ctx:fx("xslash", { pos = c, dir = dir, len = TB.xLen })
			for _, info in ipairs(EA.playersInSphere(c, TB.xR)) do
				if ctx:hitPlayer(info.player, TB.xDmg, "x", dir, true) then
					local st = blackFire(e, 3)
					EA.applyStatus(info.player, st.kind, st.dur, st.dps, st.color)
				end
			end
			if not ctx:at(ctx:elapsed() + 0.3) then
				return
			end
			ctx:fx("xboom", { pos = c, dir = dir, len = TB.xLen })
			for _, info in ipairs(EA.playersInSphere(c, TB.xR * 1.4)) do
				ctx:hitPlayer(info.player, 0.6, "xboom", unitFlat(info.root.Position - c, dir), true)
			end
			sk.jumpH = nil
			ctx:at(ctx:elapsed() + 0.35)
			ctx.recover = 0.4
		end,
	})

	-- =================================================================================
	-- 4.1 HABILIDADE 2 — ESPADA ABISSAL GIGANTE (texto do criador): 50% lanca UMA espada para o alto, ela cresce
	-- ~5x com a ponta brilhando em cor sombria e raios negros em volta, e e lancada no jogador; 50% o mesmo com AS
	-- DUAS. No chao: quebra do terreno, explosao media, fogo negro persistente, dano de impacto e dano extra no fogo.
	-- =================================================================================
	local GB = { toss = 0.45, grow = 0.75, aim = 0.45, speed = 150, scale = 5, impactR = 12, dmg = 1.7, fireR = 10, fireLife = 5.5 }
	EA.register({
		id = "AbyssGiantBlade",
		cooldown = 0,
		maxTime = 6,
		canStart = function(e, root)
			return root ~= nil
		end,
		run = function(ctx)
			local e = ctx.e
			local two = math.random() < 0.5
			ctx.onEnd = function()
				e.model:SetAttribute("BladeOut", nil)
			end
			EA.faceTo(e, ctx:targetPos())
			api.playAnim(e, "Rising", 1.1, true)
			if not ctx:at(0.25) then
				return
			end
			e.model:SetAttribute("BladeOut", if two then "B" else "R")
			local sides = if two then { "R", "L" } else { "R" }
			local tops = {}
			for i, s in ipairs(sides) do
				local side = e.root.CFrame.RightVector * (if s == "R" then 1 else -1) * (if two then 7 else 0)
				tops[i] = e.root.Position + V3(0, e.H + 26, 0) + side
			end
			ctx:fx("toss", { sides = sides, tops = tops, dur = GB.toss, grow = GB.grow, scale = GB.scale })
			if not ctx:at(0.25 + GB.toss + GB.grow) then
				return
			end
			-- mira (posicao real no instante), marca o chao e lanca; a segunda vem logo depois, onde o jogador for
			for i, s in ipairs(sides) do
				local tp = ctx:targetPos()
				local root = ctx.targetRoot
				local vel = if root and root.Parent then root.AssemblyLinearVelocity else Vector3.zero
				local spot = ground(tp + V3(vel.X, 0, vel.Z) * 0.35)
				ctx:fx("aim", { i = i, spot = spot, dur = GB.aim })
				if not ctx:at(ctx:elapsed() + GB.aim) then
					return
				end
				local T = (spot - tops[i]).Magnitude / GB.speed
				ctx:fx("launch", { i = i, from = tops[i], to = spot, dur = T })
				task.delay(T, function()
					if not e.alive then
						return
					end
					ctx:fx("impact", { i = i, pos = spot, r = GB.impactR })
					carveCrater(spot, GB.impactR * 0.4, 10)
					for _, info in ipairs(EA.playersInSphere(spot + V3(0, 2, 0), GB.impactR)) do
						ctx:hitPlayer(info.player, GB.dmg, "gb" .. i, unitFlat(info.root.Position - spot), true)
					end
					EA.addHazard({ pos = spot, r = GB.fireR, h = 6, dur = GB.fireLife, tick = 0.5, dps = e.spec.damage * 0.22 * api.enemyDamageMult(e),
						status = blackFire(e, 2.5) })
				end)
				if i < #sides then
					ctx:at(ctx:elapsed() + 0.3)
				end
			end
			ctx:at(ctx:elapsed() + 0.6)
			e.model:SetAttribute("BladeOut", nil)
			ctx.recover = 0.35
		end,
	})

	return {}
end
