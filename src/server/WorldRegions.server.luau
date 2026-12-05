-- V42: constroi as regioes do MUNDO ABERTO CONTINUO (Floresta Sakura -> Terras de Ignivar -> Abismo de
-- Malakar -> Arquipelago de Aurelion) depois que a floresta fica pronta. Sem portais: tudo se liga por
-- passos nas montanhas e, ate o ceu, por correntes de vento. Cuida tambem de dano de lava, pontos de
-- renascimento (acampamentos) e resgate de quedas no vazio/mar de nuvens.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")

local WorldRegions = require(ReplicatedStorage:WaitForChild("WorldRegions"))
local regionsFolder = script.Parent:WaitForChild("Regions")
local Kit = require(regionsFolder:WaitForChild("RegionKit"))
local LavaRegion = require(regionsFolder:WaitForChild("LavaRegion"))
local InfernoRegion = require(regionsFolder:WaitForChild("InfernoRegion"))
local SkyRegion = require(regionsFolder:WaitForChild("SkyRegion"))
local SakuraHorizon = require(regionsFolder:WaitForChild("SakuraHorizon"))
local Gates = require(regionsFolder:WaitForChild("Gates"))

local BUILDERS = {
	Lava = LavaRegion,
	Inferno = InfernoRegion,
	Sky = SkyRegion,
}

local function setStage(s)
	ReplicatedStorage:SetAttribute("RegionBuildStage", s)
end

local old = Workspace:FindFirstChild("DreamcoreRegions")
if old then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "DreamcoreRegions"
folder.Parent = Workspace

---------------------------------------------------------------------------
-- Barreiras temporarias nos passos: so abrem quando o terreno do outro lado existe
---------------------------------------------------------------------------
local function passBlocker(name, cf, size)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Transparency = 1
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.CFrame = cf
	p.Parent = folder
	return p
end
local exit = WorldRegions.SAKURA_EXIT
local blockers = {
	Lava = passBlocker("BarreiraPasso_Sakura", CFrame.new(exit.X, 60, exit.Z - 2), Vector3.new(200, 220, 4)),
	Inferno = passBlocker("BarreiraPasso_Abismo", CFrame.new(-700, 120, -5196), Vector3.new(320, 400, 4)),
	Sky = passBlocker("BarreiraMirante", CFrame.new(WorldRegions.SKY_LOOKOUT.X, 200, -9196), Vector3.new(400, 500, 4)),
}

local function sakuraSpawn()
	local sp = Workspace:FindFirstChild("Nascimento Dreamcore", true)
	return (sp and sp.Position or Vector3.new(0, 2, 10)) + Vector3.new(0, 4, 0)
end

---------------------------------------------------------------------------
-- Resgate (fade + reposicionamento) usado por quedas no vazio
---------------------------------------------------------------------------
local busy = {}
local lookoutSpawn = nil

local function rescue(player, char, hrp, dest)
	busy[player] = true
	player:SetAttribute("Travelling", true)
	task.wait(0.5)
	pcall(function()
		player:RequestStreamAroundAsync(dest, 8)
	end)
	if char.Parent then
		char:PivotTo(CFrame.new(dest))
		hrp.AssemblyLinearVelocity = Vector3.zero
	end
	task.wait(0.5)
	player:SetAttribute("Travelling", false)
	busy[player] = nil
end

---------------------------------------------------------------------------
-- Teleporte do menu: o cliente so escolhe o NOME do destino; a posicao e sempre do servidor
---------------------------------------------------------------------------
local gameRemotes = ReplicatedStorage:FindFirstChild("GameRemotes") or Instance.new("Folder")
gameRemotes.Name = "GameRemotes"
gameRemotes.Parent = ReplicatedStorage
local teleportFn = gameRemotes:FindFirstChild("Teleport") or Instance.new("RemoteFunction")
teleportFn.Name = "Teleport"
teleportFn.Parent = gameRemotes

local TELEPORT_IDS = { Sakura = true, Lava = true, Inferno = true, Sky = true }
local lastTeleport = {}

local function teleportDestination(id)
	if id == "Sakura" then
		return sakuraSpawn()
	end
	if ReplicatedStorage:GetAttribute("RegionState_" .. id) ~= "Ready" then
		return nil
	end
	local region = WorldRegions.byId and WorldRegions.byId(id)
	if not region then
		for _, r in ipairs(WorldRegions.LIST) do
			if r.id == id then
				region = r
			end
		end
	end
	local sp = region and region.spawnPart
	return sp and sp.Parent and (sp.Position + Vector3.new(0, 4, 0)) or nil
end

teleportFn.OnServerInvoke = function(player, id)
	if type(id) ~= "string" or not TELEPORT_IDS[id] then
		return false, "destino invalido"
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum or hum.Health <= 0 or hum:GetState() == Enum.HumanoidStateType.Dead then
		return false, "indisponivel agora"
	end
	if busy[player] or player:GetAttribute("Travelling") then
		return false, "ja em viagem"
	end
	if os.clock() - (lastTeleport[player] or 0) < 4 then
		return false, "aguarde um instante"
	end
	local dest = teleportDestination(id)
	if not dest then
		return false, "regiao ainda sendo criada"
	end
	lastTeleport[player] = os.clock()
	task.spawn(rescue, player, char, hrp, dest)
	return true
end
Players.PlayerRemoving:Connect(function(p)
	lastTeleport[p] = nil
end)

---------------------------------------------------------------------------
-- Dano de lava (servidor autoritativo, 5 Hz por jogador)
--  * contato: dano forte com debounce; queimadura continua ~5 s depois de sair
--  * fogo visivel preso ao rig (attachments nas partes do corpo), replicado a todos
--  * estado por personagem: morte/renascimento limpam tudo (nada fica preso)
---------------------------------------------------------------------------
local LAVA_CFG = { contactEvery = 0.55, contactFrac = 0.11, burnSeconds = 5, burnEvery = 0.5, burnFrac = 0.016 }
local FLAME_TEX = "rbxassetid://77428925536590"
local SPARK_TEX = "rbxassetid://86303642909731"
local burnState = {} -- [character] = { untilT, nextContact, nextTick, fx = {} }

local lavaOverlap = OverlapParams.new()
lavaOverlap.FilterType = Enum.RaycastFilterType.Include
local lavaDirty = true
CollectionService:GetInstanceAddedSignal("Lava"):Connect(function()
	lavaDirty = true
end)
CollectionService:GetInstanceRemovedSignal("Lava"):Connect(function()
	lavaDirty = true
end)

local function clearBurn(char)
	local st = burnState[char]
	if not st then
		return
	end
	for _, inst in ipairs(st.fx) do
		if inst.Parent then
			inst:Destroy()
		end
	end
	burnState[char] = nil
	local plr = Players:GetPlayerFromCharacter(char)
	if plr then
		plr:SetAttribute("BurningUntil", 0)
	end
end

local BODY = { "HumanoidRootPart", "UpperTorso", "Torso", "LeftUpperLeg", "RightUpperLeg", "Left Leg", "Right Leg", "LeftUpperArm", "RightUpperArm" }
local function igniteFx(char)
	local fx = {}
	local n = 0
	for _, name in ipairs(BODY) do
		local p = char:FindFirstChild(name)
		if p and p:IsA("BasePart") and n < 5 then
			n += 1
			local a = Instance.new("Attachment")
			a.Name = "QueimaduraLava"
			a.Parent = p
			local f = Instance.new("ParticleEmitter")
			f.Name = "Chamas"
			f.Texture = FLAME_TEX
			f.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 190)),
				ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 130, 40)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(110, 20, 8)),
			})
			f.LightEmission = 1
			f.LightInfluence = 0
			f.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.3), NumberSequenceKeypoint.new(0.6, 0.9), NumberSequenceKeypoint.new(1, 0.1) })
			f.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.7, 0.5), NumberSequenceKeypoint.new(1, 1) })
			f.Lifetime = NumberRange.new(0.35, 0.65)
			f.Rate = if name == "HumanoidRootPart" then 22 else 12
			f.Speed = NumberRange.new(2, 4)
			f.SpreadAngle = Vector2.new(25, 25)
			f.Rotation = NumberRange.new(-30, 30)
			f.RotSpeed = NumberRange.new(-60, 60)
			f.Acceleration = Vector3.new(0, 7, 0)
			f.LockedToPart = false
			f.EmissionDirection = Enum.NormalId.Top
			f.Shape = Enum.ParticleEmitterShape.Box
			f.Parent = a
			if name == "HumanoidRootPart" then
				local s = Instance.new("ParticleEmitter")
				s.Name = "Fumaca"
				s.Texture = SPARK_TEX
				s.Color = ColorSequence.new(Color3.fromRGB(255, 190, 110), Color3.fromRGB(255, 90, 30))
				s.LightEmission = 1
				s.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 0) })
				s.Lifetime = NumberRange.new(0.8, 1.6)
				s.Rate = 8
				s.Speed = NumberRange.new(4, 8)
				s.SpreadAngle = Vector2.new(40, 40)
				s.Acceleration = Vector3.new(0, 3, 0)
				s.Parent = a
				local l = Instance.new("PointLight")
				l.Color = Color3.fromRGB(255, 120, 40)
				l.Range = 12
				l.Brightness = 1.6
				l.Parent = a
			end
			table.insert(fx, a)
		end
	end
	return fx
end

local function inLava(hrp)
	if lavaDirty then
		lavaDirty = false
		lavaOverlap.FilterDescendantsInstances = CollectionService:GetTagged("Lava")
	end
	-- caixa do quadril aos pes: detecta a lava mesmo com o jogador afundado nela
	local parts = Workspace:GetPartBoundsInBox(hrp.CFrame * CFrame.new(0, -2.4, 0), Vector3.new(2.2, 3, 2.2), lavaOverlap)
	local best = nil
	for _, p in ipairs(parts) do
		local d = p:GetAttribute("LavaDamage")
		if d and (not best or d > best) then
			best = d
		end
	end
	return best
end

task.spawn(function()
	while true do
		task.wait(0.2)
		local now = os.clock()
		for _, player in ipairs(Players:GetPlayers()) do
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hrp and hum and hum.Health > 0 then
				local dmg = (not WorldRegions.inSakura(hrp.Position)) and inLava(hrp)
				local st = burnState[char]
				if dmg then
					if not st then
						st = { untilT = 0, nextContact = 0, nextTick = 0, fx = igniteFx(char) }
						burnState[char] = st
					end
					st.untilT = now + LAVA_CFG.burnSeconds
					player:SetAttribute("BurningUntil", Workspace:GetServerTimeNow() + LAVA_CFG.burnSeconds)
					if now >= st.nextContact then
						st.nextContact = now + LAVA_CFG.contactEvery
						hum:TakeDamage(math.max(dmg * 0.6, hum.MaxHealth * LAVA_CFG.contactFrac))
						player:SetAttribute("LavaBurnAt", now)
					end
					-- empurrao para cima: da tempo de reagir e sair, nao prende o jogador
					local v = hrp.AssemblyLinearVelocity
					hrp.AssemblyLinearVelocity = Vector3.new(v.X, math.max(v.Y, 30), v.Z)
				elseif st then
					if now >= st.untilT then
						clearBurn(char)
					elseif now >= st.nextTick then
						st.nextTick = now + LAVA_CFG.burnEvery
						hum:TakeDamage(hum.MaxHealth * LAVA_CFG.burnFrac)
					end
				end
			elseif char and burnState[char] then
				clearBurn(char)
			end
		end
		-- personagens que sumiram (renascimento/saida) nunca deixam estado preso
		for char in pairs(burnState) do
			if not char.Parent then
				clearBurn(char)
			end
		end
	end
end)

local function hookCharacter(player)
	player.CharacterAdded:Connect(function(char)
		player:SetAttribute("BurningUntil", 0)
		local hum = char:WaitForChild("Humanoid", 10)
		if hum then
			hum.Died:Connect(function()
				clearBurn(char)
			end)
		end
	end)
end
Players.PlayerAdded:Connect(hookCharacter)
for _, p in ipairs(Players:GetPlayers()) do
	hookCharacter(p)
end

---------------------------------------------------------------------------
-- Pontos de renascimento (acampamentos) + resgate de quedas
---------------------------------------------------------------------------
local function checkpointFor(player)
	local sp = player.RespawnLocation
	if sp and sp.Parent then
		return sp.Position + Vector3.new(0, 4, 0)
	end
	return sakuraSpawn()
end

task.spawn(function()
	while true do
		task.wait(0.3)
		for _, player in ipairs(Players:GetPlayers()) do
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hrp and hum and hum.Health > 0 and not busy[player] then
				local pos = hrp.Position
				local r = WorldRegions.regionAt(pos)
				-- ativa o acampamento mais proximo como ponto de renascimento (estilo estatua/waypoint)
				local nearSp, nearName = nil, nil
				if r and r.spawnPart and (r.spawnPart.Position - pos).Magnitude < 150 then
					nearSp, nearName = r.spawnPart, r.displayName
				elseif lookoutSpawn and (lookoutSpawn.Position - pos).Magnitude < 90 then
					nearSp, nearName = lookoutSpawn, "Mirante Celeste"
				end
				if nearSp and player.RespawnLocation ~= nearSp then
					player.RespawnLocation = nearSp
					player:SetAttribute("CheckpointName", nearName)
					player:SetAttribute("CheckpointAt", os.clock())
				elseif not r and player.RespawnLocation and (pos - sakuraSpawn()).Magnitude < 120 then
					player.RespawnLocation = nil
					player:SetAttribute("CheckpointName", "Floresta Sakura")
					player:SetAttribute("CheckpointAt", os.clock())
				end
				player:SetAttribute("CurrentRegion", if r then r.id else "Sakura")
				-- quedas: mar de nuvens do ceu ou vazio abaixo do mundo
				local limit = if r and r.fallRescueY then r.origin.Y + r.fallRescueY else -220
				if pos.Y < limit then
					local dest
					if r and r.id == "Sky" and lookoutSpawn and (pos.Z - r.origin.Z) > 1880 then
						dest = lookoutSpawn.Position + Vector3.new(0, 4, 0) -- caiu na subida: volta ao Mirante
					elseif r and r.spawnPart and r.id == "Sky" then
						dest = r.spawnPart.Position + Vector3.new(0, 4, 0)
					else
						dest = checkpointFor(player)
					end
					task.spawn(rescue, player, char, hrp, dest)
				end
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(p)
	busy[p] = nil
end)

---------------------------------------------------------------------------
-- Correntes de vento: Mirante Celeste -> degraus flutuantes -> Ilha do Primeiro Vento
---------------------------------------------------------------------------
local WIND = Color3.fromRGB(210, 236, 255)
local function buildWindCurrents()
	local f = Kit.folder(folder, "Correntes de Vento")
	-- Mirante Celeste: ponta do penhasco ao norte da Cidadela, de frente para as ilhas
	local lk = WorldRegions.SKY_LOOKOUT
	local ly = Kit.groundAt(lk.X, lk.Z) or 120
	local mir = Kit.folder(f, "Mirante Celeste")
	local arch = Kit.place("MarbleArch", lk.X, lk.Z + 30, { scale = 1.4 }, mir)
	if arch then
		arch:SetAttribute("Note", "ruina celeste caida no abismo: anuncia o ceu")
	end
	-- anjo caido, meio enterrado (conta a historia do ceu partido sem texto)
	local angel = Kit.place("AngelStatue", lk.X - 34, lk.Z + 52, { scale = 1.2, yaw = math.rad(70) }, mir)
	if angel then
		angel.CFrame = angel.CFrame * CFrame.Angles(math.rad(18), 0, math.rad(-12)) - Vector3.new(0, 3, 0)
	end
	for i, off in ipairs({ Vector3.new(-16, 0, 6), Vector3.new(16, 0, 6), Vector3.new(-16, 0, 40), Vector3.new(16, 0, 40) }) do
		local x, z = lk.X + off.X, lk.Z + off.Z
		local gy = Kit.groundAt(x, z) or ly
		Kit.part(mir, "Lanterna", Vector3.new(1.6, 9, 1.6), CFrame.new(x, gy + 4.5, z), Color3.fromRGB(236, 232, 240), Enum.Material.Marble)
		local orb = Kit.part(mir, "Orbe", Vector3.new(2.4, 2.4, 2.4), CFrame.new(x, gy + 10, z), Color3.fromRGB(200, 226, 255), Enum.Material.Neon, { Shape = Enum.PartType.Ball, CanCollide = false, CastShadow = false })
		if i <= 2 then
			Kit.pointLight(orb, Color3.fromRGB(190, 220, 255), 22, 1.3, false)
		end
	end
	local sp = Instance.new("SpawnLocation")
	sp.Name = "Chegada_MiranteCeleste"
	sp.Size = Vector3.new(10, 1, 10)
	sp.CFrame = CFrame.new(lk.X, ly + 0.5, lk.Z + 22)
	sp.Anchored = true
	sp.Neutral = false
	sp.TeamColor = BrickColor.new("Really black")
	sp.Transparency = 1
	sp.CanTouch = false
	sp.CanCollide = false
	sp.Duration = 0
	sp.Parent = mir
	lookoutSpawn = sp

	for _, wc in ipairs(WorldRegions.WIND_CURRENTS) do
		local fy = Kit.groundAt(wc.from.X, wc.from.Z) or ly
		local ty = Kit.groundAt(wc.to.X, wc.to.Z) or ly
		local from = Vector3.new(wc.from.X, fy, wc.from.Z)
		local to = Vector3.new(wc.to.X, ty, wc.to.Z)
		local m = Instance.new("Model")
		m.Name = wc.name
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		-- disco de marmore com anel de vento (le como mecanismo, nao como portal)
		local base = Kit.part(m, "Base", Vector3.new(1.2, 13, 13), CFrame.new(from + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(236, 232, 240), Enum.Material.Marble, { Shape = Enum.PartType.Cylinder })
		Kit.part(m, "Anel", Vector3.new(0.3, 11, 11), CFrame.new(from + Vector3.new(0, 0.95, 0)) * CFrame.Angles(0, 0, math.rad(90)), if wc.down then Color3.fromRGB(255, 214, 170) else WIND, Enum.Material.Neon, { Shape = Enum.PartType.Cylinder, CanCollide = false, CastShadow = false, Transparency = 0.35 })
		m.PrimaryPart = base
		-- correnteza visivel: listras finas subindo (sem fumaca)
		local att = Instance.new("Attachment")
		att.Position = Vector3.new(0, 0, 0)
		att.Parent = base
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "Correnteza"
		pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		pe.Color = ColorSequence.new(WIND)
		pe.LightEmission = 0.8
		pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.45), NumberSequenceKeypoint.new(1, 1) })
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0.1) })
		pe.Lifetime = NumberRange.new(1.2, 2)
		pe.Rate = 14
		pe.Speed = NumberRange.new(22, 34)
		pe.SpreadAngle = Vector2.new(8, 8)
		pe.EmissionDirection = Enum.NormalId.Right -- cilindro deitado: +X local aponta para cima
		pe.Shape = Enum.ParticleEmitterShape.Disc
		pe.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		pe.Parent = att
		-- fita de vento mostrando o caminho ate o destino
		local a0 = Instance.new("Attachment")
		a0.WorldPosition = from + Vector3.new(0, 2, 0)
		a0.Parent = base
		local holder = Kit.part(m, "Destino", Vector3.new(1, 1, 1), CFrame.new(to + Vector3.new(0, 2, 0)), WIND, Enum.Material.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false })
		local a1 = Instance.new("Attachment")
		a1.Orientation = Vector3.new(0, 0, 90) -- eixo X para cima: a fita chega ao destino por cima
		a1.Parent = holder
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = a0, a1
		beam.Color = ColorSequence.new(WIND)
		beam.LightEmission = 1
		beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.5, 0.8), NumberSequenceKeypoint.new(1, 0.95) })
		beam.Width0, beam.Width1 = 3, 1.2
		beam.FaceCamera = true
		local up = math.max(40, (to.Y - from.Y) * 0.9)
		beam.CurveSize0 = if wc.down then 30 else up
		beam.CurveSize1 = if wc.down then 0 else -up * 0.5
		beam.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		beam.TextureMode = Enum.TextureMode.Wrap
		beam.TextureLength = 6
		beam.TextureSpeed = 1.4
		beam.Segments = 24
		beam.Parent = base
		Kit.pointLight(base, WIND, 18, 1.1, false)
		m:SetAttribute("From", from)
		m:SetAttribute("To", to)
		m:SetAttribute("Down", wc.down == true)
		m.Parent = f
		CollectionService:AddTag(m, "WindCurrent")
	end
end

---------------------------------------------------------------------------
-- Marcos dos passos: braseiros alternados ao longo da trilha + pilares na divisa
---------------------------------------------------------------------------
local function lineDecor(parent, pts, every, key, fireColor, scale)
	local acc, nextAt, side = 0, every * 0.5, 1
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local seg = Vector2.new(b[1] - a[1], b[2] - a[2])
		local len = seg.Magnitude
		local dir = seg.Unit
		local nrm = Vector2.new(-dir.Y, dir.X)
		while nextAt <= acc + len do
			local p = Vector2.new(a[1], a[2]) + dir * (nextAt - acc) + nrm * (15 * side)
			local mp
			if key == "Brazier" then
				-- braseiro de pecas com fogo fluido (a malha antiga tinha chama esculpida estatica)
				Kit.brazier(p.X, p.Y, parent, { scale = scale * 1.15, color = fireColor })
			else
				mp = Kit.place(key, p.X, p.Y, { scale = scale }, parent)
			end
			if mp then
				Kit.fire(mp, Vector3.new(0, mp.Size.Y * 0.5, 0), 1.1 * scale, fireColor, 22)
				mp:SetAttribute("AmbientFire", true)
			end
			side = -side
			nextAt += every
		end
		acc += len
	end
end

local function decoratePasses(regionId)
	local f = folder:FindFirstChild("Passos") or Kit.folder(folder, "Passos")
	if regionId == "Lava" then
		local ex = WorldRegions.SAKURA_EXIT
		-- v43: a trilha logo atras do portao fica livre (primeiro braseiro so a ~80 studs)
		local sakuraPass = { { ex.X, ex.Z - 50 }, { ex.X, ex.Z - 110 }, { ex.X - 50, ex.Z - 270 }, { 60, -1190 } }
		lineDecor(f, sakuraPass, 170, "Brazier", Color3.fromRGB(255, 140, 60), 1.3)
		for side = -1, 1, 2 do
			Kit.place("RunePillar", ex.X + side * 64, ex.Z - 70, { scale = 1.2, yaw = math.rad(90 * side) }, f)
		end
		local abyss = { { -430, -3250 }, { -760, -3470 }, { -1000, -3760 }, { -1250, -4250 }, { -1080, -4750 }, { -760, -5080 }, { -700, -5180 } }
		lineDecor(f, abyss, 260, "Brazier", Color3.fromRGB(255, 120, 40), 1.3)
	elseif regionId == "Inferno" then
		for side = -1, 1, 2 do
			local st = Kit.place("DemonStatue", -700 + side * 34, -5270, { scale = 1.1 }, f)
			if st then
				st.CFrame = CFrame.lookAt(st.Position, st.Position + Vector3.new(0, 0, 50))
				Kit.livingStatue(st, "Inferno", f)
			end
		end
		lineDecor(f, { { -700, -5300 }, { -520, -5450 }, { -260, -5540 }, { -60, -5580 } }, 190, "SoulBrazier", Color3.fromRGB(176, 90, 255), 1.3)
		lineDecor(f, { { 300, -8350 }, { 380, -8700 }, { 220, -9000 }, { 60, -9140 } }, 190, "SoulBrazier", Color3.fromRGB(176, 90, 255), 1.3)
	end
end

---------------------------------------------------------------------------
-- Portoes colossais (Vulcao, Inferno, Reino do Ceu)
---------------------------------------------------------------------------
local function borderWall(x0, x1, z)
	return { cf = CFrame.new((x0 + x1) * 0.5, 500, z), size = Vector3.new(math.abs(x1 - x0), 1400, 6) }
end
local function buildGates(regionId)
	local gf = folder:FindFirstChild("Portoes") or Kit.folder(folder, "Portoes")
	if regionId == "Lava" then
		local ex = WorldRegions.SAKURA_EXIT
		Gates.build({ id = "Vulcao", label = "Portao do Vulcao", style = "Volcano", center = Vector3.new(ex.X, 0, ex.Z + 3), facing = Vector3.new(0, 0, -1), width = 80, height = 64, accent = Color3.fromRGB(255, 120, 40), dust = Color3.fromRGB(120, 100, 96) }, gf)
	elseif regionId == "Inferno" then
		local gx, W = -700, 88
		Gates.build({ id = "Inferno", label = "Portao do Inferno", style = "Inferno", center = Vector3.new(gx, 0, -5200), facing = Vector3.new(0, 0, -1), width = W, height = 72, accent = Color3.fromRGB(255, 40, 30), dust = Color3.fromRGB(110, 70, 70),
			border = { borderWall(-2200, gx - W * 0.5 - 22, -5200), borderWall(gx + W * 0.5 + 22, 2200, -5200) } }, gf)
		local px, PWd = 90, 60
		Gates.build({ id = "Paraiso", label = "Portao do Reino do Ceu", style = "Paradise", center = Vector3.new(px, 0, -9114), facing = Vector3.new(0, 0, -1), width = PWd, height = 58, accent = Color3.fromRGB(255, 236, 190), dust = Color3.fromRGB(230, 226, 220),
			border = { borderWall(-2000, px - PWd * 0.5 - 12, -9114), borderWall(px + PWd * 0.5 + 12, 2000, -9114) } }, gf)
	end
end

---------------------------------------------------------------------------
-- Construcao das regioes (sequencial, em segundo plano)
---------------------------------------------------------------------------
-- Espera a floresta (o jogador ja entra e joga enquanto as regioes sao geradas em segundo plano)
local deadline = os.clock() + 120
while ReplicatedStorage:GetAttribute("ForestState") ~= "Ready" and os.clock() < deadline do
	task.wait(0.5)
end

for _, region in ipairs(WorldRegions.LIST) do
	local builder = BUILDERS[region.id]
	if builder then
		ReplicatedStorage:SetAttribute("RegionState_" .. region.id, "Building")
		local t0 = os.clock()
		local ok, err = pcall(builder.build, region, folder, setStage)
		if ok then
			ReplicatedStorage:SetAttribute("RegionState_" .. region.id, "Ready")
			print(string.format("[Regioes] %s pronta em %.1fs", region.displayName, os.clock() - t0))
			local okD, errD = pcall(decoratePasses, region.id)
			if not okD then
				warn("[Regioes] marcos dos passos", errD)
			end
			if region.id == "Lava" then
				-- horizonte da floresta (leste/oeste/sul) costurado ao vulcao recem-criado
				local tH = os.clock()
				local okH, errH = pcall(SakuraHorizon.build)
				if okH then
					print(string.format("[Regioes] horizonte Sakura em %.1fs", os.clock() - tH))
				else
					warn("[Regioes] horizonte Sakura", errH)
				end
			end
			if region.id == "Sky" then
				local okW, errW = pcall(buildWindCurrents)
				if not okW then
					warn("[Regioes] correntes de vento", errW)
				end
			end
			-- portoes colossais: passam a ser o UNICO caminho fisico entre as areas
			local okG, errG = pcall(buildGates, region.id)
			if not okG then
				warn("[Regioes] portoes", errG)
			end
			-- abre o passo que leva a esta regiao
			if blockers[region.id] then
				blockers[region.id]:Destroy()
				blockers[region.id] = nil
			end
		else
			ReplicatedStorage:SetAttribute("RegionState_" .. region.id, "Failed")
			warn("[Regioes] falha ao gerar", region.id, err)
		end
	end
end
-- tags para o cliente achar fogueiras/giratorios sem varrer a arvore inteira
for i, d in ipairs(folder:GetDescendants()) do
	if d:IsA("BasePart") then
		if d:GetAttribute("AmbientFire") then
			CollectionService:AddTag(d, "AmbientFire")
		end
		if d:GetAttribute("Spin") then
			CollectionService:AddTag(d, "Spin")
		end
		if type(d:GetAttribute("Pulse")) == "number" then
			CollectionService:AddTag(d, "PulseFX")
		end
	end
	if i % 4000 == 0 then
		task.wait()
	end
end
setStage("Ready")
ReplicatedStorage:SetAttribute("RegionsReady", true)
