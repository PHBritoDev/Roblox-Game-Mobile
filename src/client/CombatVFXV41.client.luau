-- Combate V41 (cliente): VFX sincronizados aos marcadores das animacoes por keyframe (CombatClips),
-- impactos em camadas com hit-stop, rastros reais das armas, auras por hierarquia e numeros de dano.
-- Identidades: Jogador = ambar/dourado com vento branco | N.2 = rosa-broto | N.3 = magenta de casca
-- N.4 = violeta-vinho | N.5 = rosa celeste e branco (furia: carmesim).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local SoundService = game:GetService("SoundService")

local localPlayer = Players.LocalPlayer
local VFXKit = require(ReplicatedStorage:WaitForChild("VFXKit"))
local InkDash = require(ReplicatedStorage:WaitForChild("InkDash"))
local Evolutions = require(ReplicatedStorage:WaitForChild("Evolutions"))
local EVO_BY_SKIN = {}
for _, ev in ipairs(Evolutions.LIST) do
	EVO_BY_SKIN[ev.skin] = ev
end

-- finalizador proprio de cada evolucao (5o golpe do combo): nada do anel/rachadura do Tung Tung classico
local function evoFinisherFX(pos, idx, col, look)
	local ev = Evolutions.LIST[idx]
	local fx = ev and ev.fx or { core = Color3.new(1, 1, 1), a = col, a2 = col, b = col }
	local a, a2, b, core = fx.a, fx.a2 or fx.a, fx.b or fx.a, fx.core or Color3.new(1, 1, 1)
	local L = if typeof(look) == "Vector3" and look.Magnitude > 0.01 then Vector3.new(look.X, 0, look.Z).Unit else Vector3.new(0, 0, -1)
	local R = L:Cross(Vector3.new(0, 1, 0))
	local up = Vector3.new(0, 1, 0)
	local g = pos - Vector3.new(0, 2.2, 0)
	VFXKit.impact(pos, a, 1.5, L)
	if idx == 1 then
		-- Sakura: tres arcos em leque e tempestade de petalas
		for i = -1, 1 do
			VFXKit.crescent(CFrame.fromMatrix(pos, R, up) * CFrame.Angles(0, math.rad(i * 35), math.rad(i * 18)), 9, if i == 0 then core else a, { sweep = 1, brightness = 3, duration = 0.36 })
		end
		VFXKit.emit("Petals", pos + up * 1.5, 34, a2)
		VFXKit.shockRing(g + up * 0.3, 11, a2, 0.5)
	elseif idx == 2 then
		-- Coroa de petalas: seis estocadas radiais formando uma coroa
		for i = 0, 5 do
			local d = (L * math.cos(i * math.pi / 3) + R * math.sin(i * math.pi / 3))
			VFXKit.streakLine(pos + d * 2, d, 12, if i % 2 == 0 then a else core, 0.22)
		end
		VFXKit.emit("Petals", pos + up, 22, a2)
		VFXKit.shockRing(pos, 9, a, 0.4, CFrame.fromMatrix(Vector3.zero, R, L))
	elseif idx == 3 then
		-- Magma: chao rachado, erupcao de brasas
		VFXKit.groundCrack(g + L * 2, 10, a, 2.2)
		VFXKit.shockRing(g + up * 0.3, 14, a2, 0.55)
		VFXKit.emit("Embers", g + up, 40, a)
		VFXKit.emit("Smoke", g, 8, b)
	elseif idx == 4 then
		-- Garras de magma: X de rasgos em cima do alvo
		for s = -1, 1, 2 do
			for i = -1, 1 do
				local d = (R * s + up).Unit
				VFXKit.streakLine(pos + L * 3 + R * i * 0.6 - d * 4, d, 9, if i == 0 then core else a, 0.22)
			end
		end
		VFXKit.emit("Embers", pos + L * 3, 26, a)
	elseif idx == 5 then
		-- Profano: machado desce, fumaca escura e rachadura vermelha
		VFXKit.crescent(CFrame.fromMatrix(pos + L * 2, up, -R), 9, a, { sweep = 1, brightness = 3, duration = 0.4 })
		VFXKit.groundCrack(g + L * 3, 9, b, 2)
		VFXKit.emit("Smoke", g + L * 3, 12, b)
		VFXKit.emit("Sparks", g + L * 3, 14, a, up)
	elseif idx == 6 then
		-- Abismo duplo: X de laminas e estilhacos
		VFXKit.crescent(CFrame.fromMatrix(pos + L * 2, R, up) * CFrame.Angles(0, 0, math.rad(45)), 9, a, { sweep = 1, brightness = 3 })
		VFXKit.crescent(CFrame.fromMatrix(pos + L * 2, R, up) * CFrame.Angles(0, 0, math.rad(-45)), 9, a2, { sweep = -1, brightness = 3 })
		VFXKit.emit("Shards", pos + L * 3, 14, b)
		VFXKit.shockRing(pos, 10, a, 0.45)
	elseif idx == 7 then
		-- Aurora: lanca de luz atravessando para a frente
		VFXKit.streakLine(pos - L * 2, L, 26, core, 0.24)
		VFXKit.streakLine(pos - L * 1, L, 20, a, 0.3)
		VFXKit.emit("Sparks", pos + L * 8, 20, a, L)
		VFXKit.shockRing(pos + L * 6, 7, a2, 0.4, CFrame.fromMatrix(Vector3.zero, R, L))
	else
		-- Juizo: pilar de luz e anel dourado
		VFXKit.shockRing(g + up * 0.3, 15, a, 0.6)
		VFXKit.groundCrack(g + L * 2, 9, a2, 2)
		VFXKit.emit("Sparks", pos + up * 2, 24, core, up)
		VFXKit.streakLine(g + L * 3, up, 30, core, 0.35)
	end
	local myRoot = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
	if myRoot and (myRoot.Position - pos).Magnitude < 50 then
		VFXKit.shake(0.32, 8)
		if (myRoot.Position - pos).Magnitude < 16 then
			VFXKit.screenFlash(core:Lerp(a, 0.3), 0.22, 0.2)
			VFXKit.hitStop(0.07)
		end
	end
end
local remotes = ReplicatedStorage:WaitForChild("RPGRemotes", 20)
local CombatVFXEvent = remotes:WaitForChild("CombatVFXEvent")
local clipMarker = ReplicatedStorage:WaitForChild("ClipMarker", 20)

local PALETTE = {
	PlayerTungTung = { main = Color3.fromRGB(255, 186, 84), alt = Color3.fromRGB(255, 244, 214), aura = { Color3.fromRGB(255, 196, 96), Color3.fromRGB(255, 120, 60) } },
	EnemyWeak_N2 = { main = Color3.fromRGB(255, 150, 206), alt = Color3.fromRGB(196, 255, 214), aura = { Color3.fromRGB(255, 170, 220), Color3.fromRGB(180, 255, 200) } },
	EnemyStrong_N3 = { main = Color3.fromRGB(255, 70, 160), alt = Color3.fromRGB(255, 210, 236), aura = { Color3.fromRGB(255, 80, 170), Color3.fromRGB(140, 30, 90) } },
	MiniBoss_N4 = { main = Color3.fromRGB(196, 70, 255), alt = Color3.fromRGB(255, 160, 240), aura = { Color3.fromRGB(190, 70, 255), Color3.fromRGB(90, 20, 60) } },
	FinalBoss_N5 = { main = Color3.fromRGB(255, 150, 232), alt = Color3.fromRGB(255, 255, 255), aura = { Color3.fromRGB(255, 170, 240), Color3.fromRGB(255, 230, 160) } },
}
local FURY = { main = Color3.fromRGB(255, 40, 70), alt = Color3.fromRGB(255, 190, 170) }

local AURA_CFG = {
	PlayerTungTung = { size = 2.2, rate = 9, alpha = 0.5, rise = 6, light = 12, moteRate = 8, drop = 0.4, brightness = 3 },
	EnemyWeak_N2 = { size = 1.5, rate = 5, alpha = 0.65, rise = 4, moteRate = 4, drop = 0.3 },
	EnemyStrong_N3 = { size = 2.6, rate = 9, alpha = 0.55, rise = 5, light = 10, moteRate = 6, drop = 0.6, brightness = 2.6 },
	MiniBoss_N4 = { size = 4.2, rate = 16, alpha = 0.45, rise = 7, light = 16, moteRate = 12, moteSize = 1.6, drop = 1.2, brightness = 3 },
	FinalBoss_N5 = { size = 5.6, rate = 22, alpha = 0.4, rise = 8, light = 22, moteRate = 18, moteSize = 2.2, drop = 1.6, brightness = 3.2 },
}
-- Contorno elemental (silhueta brilhante como nos ARPGs de referencia) — jogador em combate e chefes
local HIGHLIGHT = {
	PlayerTungTung = { fill = 0.92, outline = 0.35 },
	MiniBoss_N4 = { fill = 0.9, outline = 0.45 },
	FinalBoss_N5 = { fill = 0.88, outline = 0.35 },
}

local function playSound(id, pos, vol, pitch)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.CFrame = CFrame.new(pos)
	p.Parent = Workspace
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = vol or 0.6
	s.PlaybackSpeed = pitch or 1
	s.RollOffMaxDistance = 120
	s.Parent = p
	s:Play()
	task.delay(2, function()
		p:Destroy()
	end)
end

local SWING = "rbxasset://sounds/swordslash.wav"
local LUNGE = "rbxasset://sounds/swordlunge.wav"

local function paletteFor(model, rigKey)
	if model and model:GetAttribute("BossFury") == true then
		return FURY
	end
	return PALETTE[rigKey] or PALETTE.PlayerTungTung
end

local function rigScale(model, rigKey)
	if rigKey == "PlayerTungTung" then
		return 1
	end
	local root = model and model:FindFirstChild("HumanoidRootPart")
	return if root then math.clamp(root.Size.Y / 7, 0.8, 2.0) else 1
end

local lastLocalSwingAt = 0

-- =========================================================================
-- MARCADORES DOS CLIPS
-- =========================================================================
if clipMarker then
	clipMarker.Event:Connect(function(model, mk, rigKey)
		local root = model and model:FindFirstChild("HumanoidRootPart")
		if not root then
			return
		end
		-- modelos com skin (evolucoes e inimigos rigados) tem VFX proprio sincronizado a arma (SkinnedEnemies);
		-- o rig classico escondido nao deve mais disparar arcos/aneis por cima
		if model:GetAttribute("Skin") then
			if model == localPlayer.Character then
				lastLocalSwingAt = os.clock()
			end
			return
		end
		local pal = paletteFor(model, rigKey)
		local sc = rigScale(model, rigKey)
		local isMine = (model == localPlayer.Character)
		if isMine then
			lastLocalSwingAt = os.clock()
		end
		local rootCF = root.CFrame
		local hipDrop = if rigKey == "PlayerTungTung" then 2.6 else root.Size.Y * 0.5
		if mk.name == "Slash" then
			local cf = rootCF * CFrame.new(0, (mk.height or 0.5) * sc, -(mk.forward or 1) * sc) * CFrame.Angles(0, 0, math.rad(mk.roll or 0))
			VFXKit.crescent(cf, (mk.radius or 7) * sc, pal.main, {
				sweep = mk.sweep or 1,
				duration = if mk.heavy then 0.38 else 0.3,
				brightness = if mk.heavy then 3 else 2.4,
				line = mk.line,
			})
			playSound(SWING, root.Position, if mk.heavy then 0.7 else 0.5, (if rigKey == "PlayerTungTung" then 1.15 else 0.85) + math.random() * 0.1)
			if mk.heavy and isMine then
				VFXKit.shake(0.25, 9)
			end
		elseif mk.name == "Thrust" then
			local origin = rootCF * CFrame.new(0, (mk.height or 0.4) * sc, -(mk.forward or 2) * sc)
			VFXKit.streakLine(origin.Position - rootCF.LookVector * 1.5, rootCF.LookVector, (mk.length or 8) * sc, pal.main, 0.2)
			VFXKit.emit("Sparks", origin.Position + rootCF.LookVector * 3, 8, pal.main, rootCF.LookVector)
			playSound(LUNGE, root.Position, 0.5, 1.1)
		elseif mk.name == "GroundSlam" then
			local pos = (rootCF * CFrame.new(0, -hipDrop, -(mk.forward or 5) * sc)).Position
			local power = mk.power or 1
			VFXKit.groundCrack(pos, (mk.radius or 7) * sc * 0.75, pal.main, 1.5 + power * 0.3)
			VFXKit.shockRing(pos + Vector3.new(0, 0.3, 0), (mk.radius or 7) * sc, pal.alt, 0.5)
			VFXKit.shockRing(pos + Vector3.new(0, 0.5, 0), (mk.radius or 7) * sc * 0.7, pal.main, 0.38)
			VFXKit.impact(pos + Vector3.new(0, 1, 0), pal.main, power)
			VFXKit.emit("Shards", pos + Vector3.new(0, 1, 0), math.floor(6 * power), Color3.fromRGB(200, 170, 150))
			if mk.petals then
				VFXKit.emit("Petals", pos + Vector3.new(0, 2, 0), 18, Color3.fromRGB(255, 200, 225))
			end
			local myRoot = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
			if myRoot and (myRoot.Position - pos).Magnitude < 60 then
				VFXKit.shake(0.35 * power, 7)
			end
			if mk.finisher and isMine then
				VFXKit.screenFlash(Color3.fromRGB(255, 232, 190), 0.35, 0.22)
				VFXKit.hitStop(0.09)
			end
		elseif mk.name == "Ring" then
			VFXKit.shockRing(root.Position - Vector3.new(0, hipDrop * 0.6, 0), (mk.radius or 10) * sc, pal.main, 0.42)
		end
	end)
end

-- =========================================================================
-- EVENTOS DO SERVIDOR: impacto, dano, investidas
-- =========================================================================
CombatVFXEvent.OnClientEvent:Connect(function(kind, pos, color, arg1, arg2)
	if typeof(pos) ~= "Vector3" then
		return
	end
	if kind == "HitImpact" then
		local isCrit = arg2 == true
		local myRoot = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
		local mine = myRoot and (myRoot.Position - pos).Magnitude < 26 and os.clock() - lastLocalSwingAt < 0.6
		local myEvo = localPlayer.Character and EVO_BY_SKIN[localPlayer.Character:GetAttribute("Skin") or ""]
		local col = if mine then (if myEvo then myEvo.fx.a else PALETTE.PlayerTungTung.main) else (if typeof(color) == "Color3" then color else Color3.new(1, 1, 1))
		local dir = if myRoot then (pos - myRoot.Position) else nil
		VFXKit.impact(pos, col, if isCrit then 1.45 else 1.0, dir)
		if mine then
			VFXKit.hitStop(if isCrit then 0.085 else 0.05)
			VFXKit.shake(if isCrit then 0.32 else 0.16, 10)
		end
	elseif kind == "DamageNumber" then
		VFXKit.damageNumber(pos, tonumber(arg1) or 0, if typeof(color) == "Color3" then color else nil, arg2 == true)
	elseif kind == "PlayerDash" or kind == "PerfectDodge" then
		-- dash global de tinta (todos os jogadores): o corpo some e um traco de pincel atravessa o caminho
		local best, bd = nil, 10
		for _, pl in ipairs(Players:GetPlayers()) do
			local r = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
			if r and (r.Position - pos).Magnitude < bd then
				best, bd = pl, (r.Position - pos).Magnitude
			end
		end
		if best and best.Character then
			local c = best.Character
			local mine = best == localPlayer
			-- o proprio jogador ja tocou o dash localmente (sem atraso de rede)
			if not (mine and os.clock() - (tonumber(c:GetAttribute("InkLocalAt")) or -9) < 0.6) then
				InkDash.forCharacter(c, 0.24)
			end
			if mine and kind == "PerfectDodge" then
				VFXKit.speedLines(Color3.fromRGB(255, 240, 225), 0.25, 0.7)
			end
		end
	elseif kind == "WeaponClash" then
		-- choque de laminas: estrela branca, faiscas para os dois lados, anel curto e tremor perto
		local dir = if typeof(arg2) == "Vector3" and arg2.Magnitude > 0.01 then arg2.Unit else Vector3.new(0, 0, -1)
		local side = dir:Cross(Vector3.new(0, 1, 0))
		local col = if typeof(color) == "Color3" then color else Color3.new(1, 1, 1)
		VFXKit.impact(pos, Color3.new(1, 1, 1):Lerp(col, 0.25), 1.3, dir)
		VFXKit.emit("Sparks", pos, 16, Color3.fromRGB(255, 240, 200), side)
		VFXKit.emit("Sparks", pos, 16, col, -side)
		VFXKit.streakLine(pos - side * 3, side, 6, Color3.new(1, 1, 1), 0.14)
		VFXKit.streakLine(pos - Vector3.new(0, 2.5, 0), Vector3.new(0, 1, 0), 5, col, 0.14)
		VFXKit.shockRing(pos, 4, Color3.new(1, 1, 1), 0.28, CFrame.fromMatrix(Vector3.zero, side, dir))
		local myRoot = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
		if myRoot and (myRoot.Position - pos).Magnitude < 40 then
			VFXKit.shake(0.28, 10)
		end
	elseif kind == "ClashKnock" then
		-- o proprio jogador recua do choque (fisica do personagem e do cliente)
		local root = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
		if root and typeof(arg2) == "Vector3" then
			root.AssemblyLinearVelocity = Vector3.new(arg2.X, 0, arg2.Z) * 32 + Vector3.new(0, 10, 0)
			VFXKit.hitStop(0.07)
		end
	elseif kind == "EvoFinisher" then
		-- 09/12: o servidor nao enxerga a arma; aqui o impacto e puxado para a ponta real da lamina do jogador
		-- que finalizou (a ponta mais distante do corpo, no quadro da ultima janela do 5o golpe)
		local bestRoot, bestD = nil, 16
		for _, pl in ipairs(Players:GetPlayers()) do
			local r = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
			if r then
				local d = (Vector3.new(r.Position.X, 0, r.Position.Z) - Vector3.new(pos.X, 0, pos.Z)).Magnitude
				if d < bestD then
					bestRoot, bestD = r, d
				end
			end
		end
		local pv = workspace:FindFirstChild("PlayerSkinVisuals")
		if bestRoot and pv then
			local tip, tipD = nil, 0
			for _, w in ipairs(pv:GetDescendants()) do
				if w:IsA("BasePart") and w.Name:sub(1, 2) == "W_" and w.Transparency < 1 and (w.Position - bestRoot.Position).Magnitude < 15 then
					local L = math.max(w.Size.X, w.Size.Y, w.Size.Z)
					local ax = if w.Size.Y == L then w.CFrame.UpVector elseif w.Size.X == L then w.CFrame.RightVector else w.CFrame.LookVector
					for _, e in ipairs({ w.Position + ax * L * 0.5, w.Position - ax * L * 0.5 }) do
						local d = (Vector3.new(e.X, 0, e.Z) - Vector3.new(bestRoot.Position.X, 0, bestRoot.Position.Z)).Magnitude
						if d > tipD then
							tip, tipD = e, d
						end
					end
				end
			end
			if tip and tipD > 2 then
				pos = Vector3.new(tip.X, if math.abs(tip.Y - pos.Y) < 6 then pos.Y else tip.Y, tip.Z)
			end
		end
		evoFinisherFX(pos, tonumber(arg1) or 1, if typeof(color) == "Color3" then color else Color3.new(1, 1, 1), arg2)
	elseif kind == "EnemyDefeat" then
		VFXKit.impact(pos, if typeof(color) == "Color3" then color else Color3.new(1, 1, 1), 1.6)
		VFXKit.emit("Petals", pos, 22, Color3.fromRGB(255, 205, 228))
		VFXKit.shockRing(pos - Vector3.new(0, 2, 0), 12, Color3.new(1, 1, 1), 0.5)
	end
end)

-- =========================================================================
-- AURAS + RASTROS DAS ARMAS + AVISO DE ATAQUE
-- =========================================================================
local tracked = setmetatable({}, { __mode = "k" })

local function setupModel(model, rigKey)
	local rec = tracked[model]
	if rec then
		return rec
	end
	local shell = model:FindFirstChild("TungTungShell") or model
	local torso = shell:FindFirstChild("Rig_Torso")
	if not torso then
		return nil
	end
	local pal = PALETTE[rigKey] or PALETTE.PlayerTungTung
	local auraTint = model:GetAttribute("AuraTint")
	if typeof(auraTint) == "Color3" then
		pal = { main = auraTint, alt = auraTint:Lerp(Color3.new(1, 0.92, 0.75), 0.55), aura = { auraTint, auraTint:Lerp(Color3.new(0.25, 0.05, 0.02), 0.6) } }
	end
	local cfg = AURA_CFG[rigKey]
	rec = { rigKey = rigKey, trails = {} }
	local hcfg = HIGHLIGHT[rigKey]
	if hcfg then
		local h = Instance.new("Highlight")
		h.Name = "VFXKitElementGlow"
		h.Adornee = shell
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.FillColor = pal.aura[1]
		h.OutlineColor = pal.alt:Lerp(pal.main, 0.4)
		h.FillTransparency = hcfg.fill
		h.OutlineTransparency = hcfg.outline
		h.Enabled = rigKey ~= "PlayerTungTung"
		h.Parent = shell
		rec.highlight = h
		rec.hcfg = hcfg
	end
	if cfg then
		local c = table.clone(cfg)
		c.colorA = pal.aura[1]
		c.colorB = pal.aura[2]
		rec.aura = VFXKit.attachAura(torso, c)
	end
	for _, d in ipairs(shell:GetChildren()) do
		if d:IsA("BasePart") and (d.Name:find("^RigWeapon_") or d.Name == "TungTungWeapon3D") then
			local old = d:FindFirstChild("EnemyWeaponTrail") or d:FindFirstChild("WeaponMotionTrail")
			if old and old:IsA("Trail") then
				old.Enabled = false
				old:Destroy()
			end
			local tr = VFXKit.attachWeaponTrail(d, pal.main, pal.aura[2], if rigKey == "PlayerTungTung" then 0.3 else 0.2)
			if tr then
				table.insert(rec.trails, tr)
			end
		end
	end
	tracked[model] = rec
	return rec
end

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.1 then
		return
	end
	acc = 0
	-- Jogadores
	for _, pl in ipairs(Players:GetPlayers()) do
		local char = pl.Character
		if char and char:FindFirstChild("TungTungShell") then
			local rec = setupModel(char, "PlayerTungTung")
			if rec and char:GetAttribute("Skin") then
				-- evolucao: sem aura/brilho/rastros do Tung Tung classico
				VFXKit.setAuraIntensity(rec.aura, 0)
				if rec.highlight then
					rec.highlight.Enabled = false
				end
				for _, tr in ipairs(rec.trails) do
					tr.Enabled = false
				end
			elseif rec then
				local st = tostring(char:GetAttribute("ClientAnimState") or "")
				local fighting = st ~= "" and st ~= "Recover"
				VFXKit.setAuraIntensity(rec.aura, if fighting then 1.6 elseif st == "Recover" then 0.9 else 0.25)
				if rec.highlight then
					rec.highlight.Enabled = fighting or st == "Recover"
				end
				if pl ~= localPlayer then
					for _, tr in ipairs(rec.trails) do
						tr.Enabled = (st == "Strike" or st == "Special" or st == "Flourish" or st == "Waves")
					end
				end
			end
		end
	end
	-- Inimigos
	local enemies = Workspace:FindFirstChild("DreamcoreRPGEnemies")
	local camPos = if Workspace.CurrentCamera then Workspace.CurrentCamera.CFrame.Position else Vector3.zero
	if enemies then
		for _, m in ipairs(enemies:GetChildren()) do
			local root = m:FindFirstChild("HumanoidRootPart")
			local key = m:GetAttribute("EnemyKey")
			if root and key and (root.Position - camPos).Magnitude < 240 then
				local rec = setupModel(m, key)
				if rec then
					local st = tostring(m:GetAttribute("ActionState") or "")
					local alive = (tonumber(m:GetAttribute("Health")) or 0) > 0
					local hot = st == "Windup" or st == "Strike" or st == "Spin" or st == "TailStrike" or st == "FuryTransform"
					VFXKit.setAuraIntensity(rec.aura, if not alive then 0 elseif hot then 1.8 elseif st == "Chase" then 1 else 0.6)
					if rec.highlight then
						rec.highlight.Enabled = alive
						local fury = m:GetAttribute("BossFury") == true
						rec.highlight.FillColor = if fury then FURY.main else (PALETTE[key] or PALETTE.PlayerTungTung).aura[1]
						rec.highlight.OutlineTransparency = if hot then rec.hcfg.outline * 0.4 else rec.hcfg.outline
					end
					for _, tr in ipairs(rec.trails) do
						tr.Enabled = alive and (st == "Strike" or st == "Spin")
					end
					-- aviso de ataque: estrela brilhante na arma no inicio da preparacao (leitura clara para esquivar)
					if st == "Windup" and rec.lastState ~= "Windup" then
						local w = m:FindFirstChild("RigWeapon_Right")
						local tip = w and w:FindFirstChild("BladeTip")
						local p = if tip then tip.WorldPosition else root.Position + Vector3.new(0, 3, 0)
						local pal = paletteFor(m, key)
						VFXKit.impact(p, pal.alt, 0.6)
					end
					rec.lastState = st
				end
			end
		end
	end
end)
