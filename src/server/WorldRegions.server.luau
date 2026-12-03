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

-- Espera a floresta (o jogador ja entra e joga enquanto as regioes sao geradas em segundo plano)
local deadline = os.clock() + 120
while ReplicatedStorage:GetAttribute("ForestState") ~= "Ready" and os.clock() < deadline do
	task.wait(0.5)
end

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
-- Dano de lava (servidor autoritativo, leve: 4 Hz por jogador)
---------------------------------------------------------------------------
local lavaParams = RaycastParams.new()
lavaParams.FilterType = Enum.RaycastFilterType.Include
lavaParams.FilterDescendantsInstances = { folder }

task.spawn(function()
	while true do
		task.wait(0.25)
		for _, player in ipairs(Players:GetPlayers()) do
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hrp and hum and hum.Health > 0 and not WorldRegions.inSakura(hrp.Position) then
				local hit = Workspace:Raycast(hrp.Position, Vector3.new(0, -7, 0), lavaParams)
				local dmg = hit and hit.Instance:GetAttribute("LavaDamage")
				if dmg then
					hum:TakeDamage(dmg * 0.25)
					player:SetAttribute("LavaBurnAt", os.clock())
					-- empurrao para cima e para fora: da tempo de reagir, nao prende o jogador
					local v = hrp.AssemblyLinearVelocity
					hrp.AssemblyLinearVelocity = Vector3.new(v.X, math.max(v.Y, 38), v.Z)
				end
			end
		end
	end
end)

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
			local mp = Kit.place(key, p.X, p.Y, { scale = scale }, parent)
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
		local sakuraPass = { { ex.X, ex.Z - 6 }, { ex.X, ex.Z - 110 }, { ex.X - 50, ex.Z - 270 }, { 60, -1190 } }
		lineDecor(f, sakuraPass, 64, "Brazier", Color3.fromRGB(255, 140, 60), 1.3)
		for side = -1, 1, 2 do
			Kit.place("RunePillar", ex.X + side * 20, ex.Z - 40, { scale = 1.2, yaw = math.rad(90 * side) }, f)
		end
		local abyss = { { -430, -3250 }, { -760, -3470 }, { -1000, -3760 }, { -1250, -4250 }, { -1080, -4750 }, { -760, -5080 }, { -700, -5180 } }
		lineDecor(f, abyss, 90, "Brazier", Color3.fromRGB(255, 120, 40), 1.3)
	elseif regionId == "Inferno" then
		for side = -1, 1, 2 do
			local st = Kit.place("DemonStatue", -700 + side * 34, -5270, { scale = 1.1 }, f)
			if st then
				st.CFrame = CFrame.lookAt(st.Position, st.Position + Vector3.new(0, 0, 50))
			end
		end
		lineDecor(f, { { -700, -5300 }, { -520, -5450 }, { -260, -5540 }, { -60, -5580 } }, 80, "SoulBrazier", Color3.fromRGB(176, 90, 255), 1.3)
		lineDecor(f, { { 300, -8350 }, { 380, -8700 }, { 220, -9000 }, { 60, -9140 } }, 80, "SoulBrazier", Color3.fromRGB(176, 90, 255), 1.3)
	end
end

---------------------------------------------------------------------------
-- Construcao das regioes (sequencial, em segundo plano)
---------------------------------------------------------------------------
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
			if region.id == "Sky" then
				local okW, errW = pcall(buildWindCurrents)
				if not okW then
					warn("[Regioes] correntes de vento", errW)
				end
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
setStage("Ready")
ReplicatedStorage:SetAttribute("RegionsReady", true)
