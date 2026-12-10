-- 10/12: Ressonancia Tung (Ondas [R]) do Tung Tung Sahur classico — apresentacao completa no cliente.
-- Fantasia: o Tung Tung "acorda o mundo" batendo o bastao de madeira; cada batida "TUNG" vira uma onda de corte
-- que persegue o alvo. Camadas por batida:
--   formacao  : brasas ambar convergem para a ponta do bastao, brilho e luz crescem durante a antecipacao
--   batida    : flash na ponta + aneis de ressonancia (a "onda sonora" visivel) + som de madeira afinado por batida
--   projetil  : meia-lua com nucleo quente + halo, rastro, luz propria e ondulacoes de ressonancia deixadas no ar
--   impacto   : estrela/faiscas + corte cruzado; a 3a batida (golpe no chao) racha o solo, levanta poeira e lascas
--   dissipacao: o brilho do bastao apaga devagar, petalas assentam
-- Tempos: CombatConfig.PLAYER_ABILITY.Beats (os mesmos do servidor e da animacao) + 'flight' calculado no servidor,
-- entao o impacto visual coincide com o dano. Nada de dano e decidido aqui.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CombatConfig = require(ReplicatedStorage:WaitForChild("CombatConfig"))
local VK = require(ReplicatedStorage:WaitForChild("VFXKit"))
local CombatVFXEvent = ReplicatedStorage:WaitForChild("RPGRemotes"):WaitForChild("CombatVFXEvent")

local AB = CombatConfig.PLAYER_ABILITY
local SFX = CombatConfig.AUDIO.SFX
local TEX = VK.TEX
local lp = Players.LocalPlayer

local AMBER = Color3.fromRGB(255, 184, 82)
local WARM = Color3.fromRGB(255, 222, 156)
local CORE = Color3.fromRGB(255, 249, 232)
local PINK = Color3.fromRGB(255, 152, 208)
local WOOD = Color3.fromRGB(168, 112, 62)
local DUST = Color3.fromRGB(214, 192, 170)

local V3, CF = Vector3.new, CFrame.new

local function lowQuality()
	local ok, q = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
	end)
	return ok and q > 0 and q <= 3
end

local function camPos()
	local cam = Workspace.CurrentCamera
	return if cam then cam.CFrame.Position else Vector3.zero
end

local function sfx(id, pos, vol, pitch, parent)
	if not id or (camPos() - pos).Magnitude > 180 then
		return
	end
	local host = parent
	if not host then
		host = VK.part("TungSfx", V3(0.2, 0.2, 0.2), CF(pos))
		host.Parent = VK.folder()
		task.delay(3, function()
			host:Destroy()
		end)
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = vol or 0.6
	s.PlaybackSpeed = pitch or 1
	s.RollOffMinDistance = 12
	s.RollOffMaxDistance = 180
	s.Parent = host
	s:Play()
	s.Ended:Connect(function()
		if parent then
			s:Destroy()
		end
	end)
end

local function shakeNear(pos, amp)
	local d = (camPos() - pos).Magnitude
	if d < 120 then
		VK.shake(amp * math.clamp(1 - d / 120, 0.2, 1), 9)
	end
end

-- ponta do bastao: extremidade do maior eixo do bastao mais distante da mao
local function weaponOf(char)
	local shell = char and char:FindFirstChild("TungTungShell")
	if not shell then
		return nil
	end
	for _, d in ipairs(shell:GetChildren()) do
		if d:IsA("BasePart") and (d.Name == "TungTungWeapon3D" or d.Name:find("^RigWeapon_")) then
			return d
		end
	end
	return nil
end
local function weaponTip(char, fallback)
	local w = weaponOf(char)
	if not w then
		return fallback
	end
	local s = w.Size
	local axis, half
	if s.X >= s.Y and s.X >= s.Z then
		axis, half = w.CFrame.RightVector, s.X * 0.5
	elseif s.Y >= s.Z then
		axis, half = w.CFrame.UpVector, s.Y * 0.5
	else
		axis, half = w.CFrame.LookVector, s.Z * 0.5
	end
	local arm = char.TungTungShell:FindFirstChild("Rig_RightArm")
	local ref = if arm then arm.Position else w.Position
	local a, b = w.Position + axis * half * 0.85, w.Position - axis * half * 0.85
	return if (a - ref).Magnitude >= (b - ref).Magnitude then a else b
end

-- plano com textura cujo "rosto" aponta para 'dir'
local function facing(pos, dir)
	local d = if dir.Magnitude > 0.01 then dir.Unit else V3(0, 0, -1)
	local up = if math.abs(d.Y) > 0.95 then V3(1, 0, 0) else V3(0, 1, 0)
	return CFrame.lookAt(pos, pos + d, up) * CFrame.Angles(-math.pi / 2, 0, 0)
end

-- anel de ressonancia: expande e some (onda sonora visivel)
local function ripple(cf, r0, r1, dur, color, bright, drift)
	if not VK.budgetOk(cf.Position) then
		return
	end
	local p, labels = VK.plane("TungRipple", cf, Vector2.new(r0 * 2, r0 * 2), TEX.Ring, color, bright or 3)
	VK.animate(p, dur, function(a)
		local e = VK.easeOut(a, 2.6)
		local r = r0 + (r1 - r0) * e
		p.Size = V3(r * 2, 0.05, r * 2)
		if drift then
			p.CFrame = cf + drift * e
		end
		local tr = math.clamp(0.05 + a ^ 1.5, 0, 1)
		for _, img in ipairs(labels) do
			img.ImageTransparency = tr
		end
	end)
end

-- brasas que convergem para um ponto em movimento (formacao da energia)
local function converge(getPos, n, dur, color)
	for i = 1, n do
		local off = Random.new():NextUnitVector() * (2.2 + math.random() * 1.6)
		local p, _, img = VK.billboard("TungMote", getPos() + off, 0.55 + math.random() * 0.35, TEX.Glow, color, 4)
		img.ImageTransparency = 1
		local delay = (i - 1) / n * dur * 0.5
		local t0 = os.clock()
		VK.animate(p, dur, function(a)
			local el = (os.clock() - t0) - delay
			if el < 0 then
				return
			end
			local u = math.clamp(el / (dur - delay), 0, 1)
			local e = u * u
			local swirl = CFrame.Angles(0, u * 2.4, 0)
			p.CFrame = CF(getPos() + (swirl * off) * (1 - e))
			img.ImageTransparency = if u < 0.2 then 1 - u / 0.2 else 0.1 + 0.9 * math.max(0, (u - 0.85) / 0.15)
		end)
	end
end

local function light(parent, color, range, bright)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = bright
	l.Shadows = false
	l.Parent = parent
	return l
end

---------------------------------------------------------------------------
-- Uma conjuracao
---------------------------------------------------------------------------
local function play(origin, info)
	local caster = if typeof(info.caster) == "Instance" and info.caster:IsA("Player") then info.caster else nil
	local char = caster and caster.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local isMine = caster == lp
	local low = lowQuality()
	local dir = if typeof(info.dir) == "Vector3" and info.dir.Magnitude > 0.01 then info.dir.Unit else V3(0, 0, -1)
	local goal0 = if typeof(info.goal) == "Vector3" then info.goal else origin + dir * AB.WaveRange * 0.8
	local tModel = if typeof(info.target) == "Instance" then info.target else nil
	local flight = tonumber(info.flight) or 0.5
	local beats = AB.Beats or { 0.3, 0.62, 1.02 }

	-- relogio da conjuracao: quem conjurou usa o instante local do botao (animacao comeca sem esperar a rede)
	local t0 = tonumber(info.t0) or Workspace:GetServerTimeNow()
	if isMine then
		local lt = tonumber(lp:GetAttribute("WavesLocalT0"))
		if lt and math.abs(lt - t0) < 0.6 then
			t0 = lt
		end
	end
	local function at(t, fn)
		local wait = t - (Workspace:GetServerTimeNow() - t0)
		if wait <= 0 then
			task.spawn(fn)
		else
			task.delay(wait, fn)
		end
	end
	local function alive()
		return hum ~= nil and hum.Health > 0 and hum.Parent ~= nil and root ~= nil and root.Parent ~= nil
	end
	local function tip()
		if alive() then
			return weaponTip(char, root.Position + V3(0, 2, 0) + root.CFrame.LookVector * 2)
		end
		return origin + V3(0, 2, 0) + dir * 2
	end
	local function goalNow()
		local r = tModel and tModel.Parent and tModel:FindFirstChild("HumanoidRootPart")
		if r and r:IsA("BasePart") then
			return r.Position + V3(0, math.min(3, r.Size.Y * 0.2), 0)
		end
		return goal0 + V3(0, 1.2, 0)
	end

	-- brilho do bastao (formacao -> batidas -> dissipacao)
	local glowP, glowBB, glowImg = VK.billboard("TungBatGlow", tip(), 3.2, TEX.Glow, AMBER, 3)
	glowImg.ImageTransparency = 1
	local glowL = light(glowP, AMBER, 10, 0)
	local pulse = 0
	local total = (AB.Duration or 1.55) + 0.35
	local cStart = os.clock()
	VK.animate(glowP, total, function(a)
		local el = a * total
		glowP.CFrame = CF(tip())
		pulse = math.max(0, pulse - 1 / 60 * 6)
		local charge = math.clamp(el / beats[1], 0, 1)
		local fade = math.clamp((el - (beats[#beats] + 0.12)) / 0.45, 0, 1)
		local k = (0.35 + 0.65 * charge * charge) * (1 - fade)
		local flick = 1 + 0.08 * math.sin(os.clock() * 31)
		glowImg.ImageTransparency = 1 - math.clamp(k * 0.85 + pulse * 0.15, 0, 1)
		glowBB.Size = UDim2.fromScale((2.2 + 2.6 * k + 3 * pulse) * flick, (2.2 + 2.6 * k + 3 * pulse) * flick)
		glowL.Brightness = (1.2 * k + 3.5 * pulse) * flick
		glowL.Range = 8 + 8 * k + 6 * pulse
		if not alive() and os.clock() - cStart > 0.05 then
			glowP:Destroy()
		end
	end)
	converge(tip, if low then 5 else 9, beats[1] + 0.05, WARM)
	sfx(SFX.WoodLand, tip(), 0.35, 0.62) -- madeira rangendo na antecipacao

	for w = 1, #beats do
		local isLast = w == #beats
		at(beats[w], function()
			if not alive() then
				return -- morte/respawn: as ondas restantes nao saem (o servidor tambem nao aplica dano)
			end
			local tp = tip()
			local col = if w == 2 then PINK else AMBER
			local accent = if w == 2 then WARM else PINK
			pulse = 1
			-- TUNG: madeira afinada subindo nas duas primeiras batidas, grave e pesada na terceira
			sfx(SFX.WoodLand, tp, if isLast then 1 else 0.85, if w == 1 then 1.05 elseif w == 2 then 1.2 else 0.78)
			sfx(SFX.Swing, tp, 0.45, if isLast then 0.9 else 1.15)
			-- aneis de ressonancia saindo da ponta na direcao do alvo
			local toGoal = goalNow() - tp
			local fdir = if toGoal.Magnitude > 0.5 then toGoal.Unit else dir
			local rings = if low then 1 else 2
			for r = 1, rings do
				task.delay((r - 1) * 0.045, function()
					ripple(facing(tp + fdir * (1.2 + r * 0.9), fdir), 0.3, 1.1 + r * 0.55, 0.3 + r * 0.04, if r == 1 then WARM else AMBER, 2.8 - r * 0.5, fdir * (2 + r * 1.5))
				end)
			end
			local fp, _, fimg = VK.billboard("TungBeatFlare", tp, 3.4, TEX.Flare, WARM, 4)
			fimg.Rotation = math.random(0, 90)
			VK.animate(fp, 0.16, function(a)
				local s = 0.6 + 0.7 * VK.easeOut(a, 3)
				fimg.Size = UDim2.fromScale(s, s)
				fimg.ImageTransparency = a ^ 1.3
			end)
			VK.emit("Sparks", tp, if low then 5 else 9, col, fdir)
			if isLast then
				-- golpe no chao: anel rasteiro, rachadura incandescente, poeira e lascas de madeira
				local gp = root.Position - V3(0, 2.6, 0) + root.CFrame.LookVector * 2.2
				ripple(CF(gp + V3(0, 0.15, 0)), 1, 11, 0.55, AMBER, 2.6)
				ripple(CF(gp + V3(0, 0.25, 0)), 0.6, 6, 0.4, WARM, 2.6)
				VK.groundCrack(gp + V3(0, 1, 0), 4.2, AMBER, 1.4)
				VK.emit("Smoke", gp + V3(0, 0.6, 0), if low then 3 else 6, DUST)
				VK.emit("Shards", gp + V3(0, 0.8, 0), if low then 4 else 8, WOOD)
				VK.emit("Petals", gp + V3(0, 1.2, 0), if low then 6 else 12, PINK)
				shakeNear(gp, 0.55)
				if isMine then
					local cam = Workspace.CurrentCamera
					if cam then
						cam.FieldOfView += 5 -- o controle de camera devolve o FOV suavemente
					end
				end
			else
				shakeNear(tp, 0.2)
			end

			-- projetil: meia-lua viajante que curva ate o alvo
			local side = if w == 1 then 1 elseif w == 2 then -1 else 0
			local roll = if w == 1 then math.rad(38) elseif w == 2 then math.rad(-38) else math.rad(90)
			local start = tp + fdir * 1.5
			local dist = (goalNow() - start).Magnitude
			local right = fdir:Cross(Vector3.yAxis)
			right = if right.Magnitude > 0.01 then right.Unit else Vector3.xAxis
			local ctrl = start + fdir * dist * 0.45 + right * side * math.min(10, dist * 0.32) + V3(0, if side == 0 then 2.5 else 1.2, 0)
			local prevP = start
			local lp0 = VK.part("TungWaveLight", V3(0.2, 0.2, 0.2), CF(start))
			lp0.Parent = VK.folder()
			light(lp0, col, if isLast then 16 else 11, if isLast then 2.6 else 1.8)
			local rippleAcc = 0
			local rippleStep = if low then 0.16 else 0.1
			VK.travelCrescent({
				color = col,
				accent = accent,
				radius = if isLast then 5.2 else 4.1,
				duration = flight,
				emitKey = if low then nil else "Petals",
				emitCount = 1,
				trailLife = if isLast then 0.3 else 0.24,
				getCF = function(a, dt)
					local g = goalNow()
					local u = 1 - (1 - a) ^ 1.6
					local p = start:Lerp(ctrl, u):Lerp(ctrl:Lerp(g, u), u)
					local tan = p - prevP
					prevP = p
					if tan.Magnitude < 0.01 then
						tan = g - start
					end
					if lp0.Parent then
						lp0.CFrame = CF(p)
					end
					rippleAcc += dt or 0
					if rippleAcc >= rippleStep and a > 0.08 and a < 0.9 then
						rippleAcc = 0
						ripple(facing(p, tan), 0.5, if isLast then 2.2 else 1.6, 0.24, AMBER, 1.8)
					end
					return CFrame.lookAt(p, p + tan.Unit) * CFrame.Angles(0, 0, roll)
				end,
				onDone = function(cf)
					lp0:Destroy()
					local hp = cf.Position
					local hdir = cf.LookVector
					VK.impact(hp, col, if isLast then 1.6 else 1.05, hdir)
					VK.crescent(CFrame.lookAt(hp, hp + hdir) * CFrame.Angles(0, 0, -roll), if isLast then 5.8 else 4.2, col, { duration = 0.26, line = isLast, sweep = if w == 2 then -1 else 1 })
					ripple(facing(hp, hdir), 0.5, if isLast then 4.2 else 2.6, 0.3, WARM, 2.6)
					VK.emit("Shards", hp, if low then 3 else 6, WOOD)
					sfx(SFX.Hit, hp, if isLast then 0.75 else 0.5, if isLast then 0.85 else 1.1)
					if isLast then
						sfx(SFX.HeavyImpact, hp, 0.4, 1.25)
						VK.shockRing(hp - V3(0, 1.6, 0), 10, AMBER, 0.45)
						VK.groundCrack(hp, 3.6, AMBER, 1.2)
						VK.emit("Petals", hp, if low then 8 else 16, PINK)
						shakeNear(hp, 0.4)
						if isMine then
							VK.hitStop(0.06)
						end
					else
						shakeNear(hp, 0.15)
					end
				end,
			})
		end)
	end
end

CombatVFXEvent.OnClientEvent:Connect(function(kind, pos, _color, _n, info)
	if kind ~= "PlayerWaves" or typeof(pos) ~= "Vector3" then
		return
	end
	play(pos, if typeof(info) == "table" then info else {})
end)
