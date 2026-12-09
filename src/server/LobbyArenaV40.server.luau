-- V40: lobby da Grande Sakura (deck circular integrado ao tronco colossal, escada, lanternas)
-- e arenas japonesas dos chefes (piso reflexivo, borda de pedra, lanternas de papel, sakuras, petalas).
-- Tudo estatico, ancorado e leve; visuais 3D (lanternas e arvores) usam o mesmo sistema de proxies do renderizador.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local deadline = os.clock() + 90
while ReplicatedStorage:GetAttribute("ForestState") ~= "Ready" and os.clock() < deadline do
	task.wait(0.25)
end
local generated = Workspace:WaitForChild("DreamcoreGenerated", 30)
if not generated then
	return
end

local WOOD = Color3.fromRGB(122, 74, 58)
local WOOD_DARK = Color3.fromRGB(78, 44, 38)
local LACQUER = Color3.fromRGB(176, 36, 42)
local STONE = Color3.fromRGB(150, 146, 160)
local PAPER = Color3.fromRGB(255, 170, 120)

local function part(parent, name, size, cf, color, material, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CastShadow = false
	if props then
		for k, v in pairs(props) do
			p[k] = v
		end
	end
	p.Parent = parent
	return p
end

local function lanternProxy(parent, name, pos, yaw, scale)
	local p = part(parent, name, Vector3.new(2.2, 6, 2.2) * scale, CFrame.new(pos + Vector3.new(0, 3 * scale, 0)), STONE, nil, { Transparency = 1, CanTouch = false })
	p:SetAttribute("CollisionRole", "Prop3D")
	p:SetAttribute("PropShadow", true)
	p:SetAttribute("PropScale", scale)
	p:SetAttribute("PropType", "JapaneseStoneLantern")
	p:SetAttribute("BlenderVisualProxy", true)
	p:SetAttribute("PropNormal", Vector3.new(0, 1, 0))
	p:SetAttribute("PropBasePos", pos)
	p:SetAttribute("PropYaw", yaw)
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 190, 130)
	glow.Range = 16
	glow.Brightness = 1.4
	glow.Shadows = false
	glow.Parent = p
	return p
end

local function treeProxy(parent, pos, scale, yaw, palette)
	local m = Instance.new("Model")
	m.Name = "Sakura Arena"
	m:SetAttribute("SakuraArchetype", "Grove")
	m:SetAttribute("TreeYaw", yaw)
	m:SetAttribute("TreeBasePos", pos)
	m:SetAttribute("TreeScale", scale)
	m:SetAttribute("PaletteIdx", palette)
	local trunk = part(m, "Colisao de tronco", Vector3.new(5.5 * scale, 16 * scale, 5.5 * scale), CFrame.new(pos + Vector3.new(0, 8 * scale, 0)), WOOD, nil, { Transparency = 1, CanTouch = false })
	trunk:SetAttribute("CollisionRole", "Trunk")
	trunk:SetAttribute("BlenderVisualProxy", true)
	m.PrimaryPart = trunk
	m:SetAttribute("AuthoredTree", true)
	m.Parent = parent
	return m
end

local function paperLantern(parent, pos, withLight)
	local body = part(parent, "LanternaPapel", Vector3.new(2.2, 2.8, 2.2), CFrame.new(pos), PAPER, Enum.Material.Neon, { Shape = Enum.PartType.Ball, CanCollide = false, CanQuery = false, CanTouch = false })
	body.Size = Vector3.new(2.4, 2.4, 2.4)
	part(parent, "TampaLanterna", Vector3.new(1.4, 0.35, 1.4), CFrame.new(pos + Vector3.new(0, 1.25, 0)), Color3.fromRGB(30, 22, 26), nil, { CanCollide = false, CanQuery = false })
	if withLight then
		local l = Instance.new("PointLight")
		l.Color = Color3.fromRGB(255, 150, 100)
		l.Range = 14
		l.Brightness = 1.2
		l.Parent = body
	end
end

local function rope(parent, a, b, sag, count, lanternEvery)
	local prev = a
	for i = 1, count do
		local t = i / count
		local p = a:Lerp(b, t) - Vector3.new(0, math.sin(t * math.pi) * sag, 0)
		local mid = (prev + p) / 2
		part(parent, "Corda", Vector3.new(0.18, 0.18, (p - prev).Magnitude), CFrame.lookAt(mid, p), Color3.fromRGB(60, 40, 36), nil, { CanCollide = false, CanQuery = false })
		if lanternEvery and i < count and i % lanternEvery == 0 then
			paperLantern(parent, p - Vector3.new(0, 1.8, 0), i % (lanternEvery * 2) == 0)
		end
		prev = p
	end
end

local function petalEmitter(parent, pos, size, rate)
	local emitterPart = part(parent, "ChuvaPetalas", size, CFrame.new(pos), Color3.new(1, 1, 1), nil, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Color = ColorSequence.new(Color3.fromRGB(255, 190, 215), Color3.fromRGB(255, 235, 245))
	pe.LightEmission = 0.15
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0.25) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.85, 0.2), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(7, 10)
	pe.Rate = rate
	pe.Speed = NumberRange.new(1, 3)
	pe.SpreadAngle = Vector2.new(40, 40)
	pe.Acceleration = Vector3.new(1.2, -2.2, 0.6)
	pe.RotSpeed = NumberRange.new(-90, 90)
	pe.Rotation = NumberRange.new(0, 360)
	pe.EmissionDirection = Enum.NormalId.Bottom
	pe.Parent = emitterPart
end

---------------------------------------------------------------------------
-- LOBBY: deck circular de madeira abraçando o tronco da sakura colossal
---------------------------------------------------------------------------
local function buildLobby()
	local hero
	for _, d in ipairs(generated:GetDescendants()) do
		if d:IsA("Model") and d:GetAttribute("SakuraArchetype") == "Hero" then
			hero = d
			break
		end
	end
	if not hero then
		return
	end
	local base = hero:GetAttribute("TreeBasePos")
	if typeof(base) ~= "Vector3" then
		return
	end
	-- colisao do tronco colossal compativel com a nova malha
	local trunk = hero:FindFirstChild("Colisao de tronco", true)
	if trunk and trunk:IsA("BasePart") then
		trunk.Size = Vector3.new(26, 70, 26)
		trunk.CFrame = CFrame.new(base + Vector3.new(0, 35, 0))
	end

	local folder = Instance.new("Folder")
	folder.Name = "Lobby V40 — Deck da Grande Sakura"
	local deckY = base.Y + 24
	local rIn, rOut = 20, 31
	local segs = 28
	local rMid = (rIn + rOut) / 2
	for i = 0, segs - 1 do
		local a = (i + 0.5) / segs * math.pi * 2
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local chord = 2 * rOut * math.sin(math.pi / segs) + 0.6
		local cf = CFrame.lookAt(base + dir * rMid + Vector3.new(0, deckY - base.Y, 0), base + Vector3.new(0, deckY - base.Y, 0))
		part(folder, "TabuaDeck", Vector3.new(chord, 1, rOut - rIn), cf, if i % 2 == 0 then WOOD else Color3.fromRGB(132, 82, 64), Enum.Material.WoodPlanks)
		-- guarda-corpo laqueado
		local railPos = base + dir * (rOut - 0.4) + Vector3.new(0, deckY - base.Y + 2.2, 0)
		part(folder, "Corrimao", Vector3.new(chord, 0.45, 0.45), CFrame.lookAt(railPos, railPos + dir) , LACQUER, Enum.Material.SmoothPlastic, { CanCollide = true })
		if i % 2 == 0 then
			local postPos = base + dir * (rOut - 0.4)
			part(folder, "Pilar", Vector3.new(0.9, deckY - base.Y + 3, 0.9), CFrame.new(postPos + Vector3.new(0, (deckY - base.Y + 3) / 2, 0)), LACQUER)
		end
		if i % 4 == 1 then
			paperLantern(folder, base + dir * (rOut + 0.2) + Vector3.new(0, deckY - base.Y - 1.6, 0), i % 8 == 1)
		end
	end
	-- parede baixa invisivel no anel interno (nao cair no vao entre deck e tronco)
	for i = 0, 15 do
		local a = i / 16 * math.pi * 2
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		part(folder, "BordaInterna", Vector3.new(2 * rIn * math.sin(math.pi / 16) + 0.5, 1, 1), CFrame.lookAt(base + dir * rIn + Vector3.new(0, deckY - base.Y + 0.5, 0), base + Vector3.new(0, deckY - base.Y + 0.5, 0)), WOOD_DARK, Enum.Material.WoodPlanks)
	end
	-- escada tangente descendo em direcao a praca do spawn (lado leste)
	local steps = 24
	local stepRise = (deckY - base.Y) / steps
	local startA = math.pi * 0.58
	local startDir = Vector3.new(math.cos(startA), 0, math.sin(startA))
	local tangent = Vector3.new(-startDir.Z, 0, startDir.X)
	if tangent.Z < 0 then
		tangent = -tangent
	end
	local top = base + startDir * (rOut + 3.2)
	for s = 1, steps do
		local p = top + tangent * (s * 1.7) + Vector3.new(0, deckY - base.Y - s * stepRise, 0)
		local sp = part(folder, "Degrau", Vector3.new(6, 1, 1.9), CFrame.lookAt(p, p + tangent), WOOD, Enum.Material.WoodPlanks)
		sp.Size = Vector3.new(6, 1, 1.9)
		if s % 3 == 0 then
			for side = -1, 1, 2 do
				local sideV = tangent:Cross(Vector3.new(0, 1, 0)).Unit * side * 3.1
				part(folder, "PilarEscada", Vector3.new(0.6, 3.4 + stepRise * 3, 0.6), CFrame.new(p + sideV + Vector3.new(0, 1.7, 0)), LACQUER)
			end
		end
	end
	-- patamar unindo escada e deck
	part(folder, "Patamar", Vector3.new(7, 1, 7), CFrame.lookAt(top + Vector3.new(0, deckY - base.Y, 0), top + tangent + Vector3.new(0, deckY - base.Y, 0)), WOOD_DARK, Enum.Material.WoodPlanks)
	-- torii pequeno na base da escada e cordas de lanternas entre os pilares da praca
	local foot = top + tangent * ((steps + 2) * 1.7)
	for side = -1, 1, 2 do
		local sideV = tangent:Cross(Vector3.new(0, 1, 0)).Unit * side * 4.5
		part(folder, "ToriiPilar", Vector3.new(1.2, 11, 1.2), CFrame.new(foot + sideV + Vector3.new(0, 5.5, 0)), LACQUER)
	end
	local beamCF = CFrame.lookAt(foot + Vector3.new(0, 10.5, 0), foot + Vector3.new(0, 10.5, 0) + tangent:Cross(Vector3.new(0, 1, 0)))
	part(folder, "ToriiViga", Vector3.new(1.2, 1, 13), beamCF, LACQUER)
	part(folder, "ToriiTopo", Vector3.new(1.6, 0.9, 15.5), beamCF * CFrame.new(0, 1.6, 0), Color3.fromRGB(28, 20, 24))
	petalEmitter(folder, base + Vector3.new(0, 60, 0), Vector3.new(120, 2, 120), 26)
	folder.Parent = Workspace
end

---------------------------------------------------------------------------
-- ARENAS DOS CHEFES
---------------------------------------------------------------------------
local function buildArenas()
	local arenaFolder = generated:FindFirstChild("Arenas do Boss Final — Zona D")
	if not arenaFolder then
		return
	end
	local dressing = Instance.new("Folder")
	dressing.Name = "Arenas V40 — Ornamentos"
	local proxies = Instance.new("Folder")
	proxies.Name = "Arenas V40 — Proxies 3D"
	local idx = 0
	for _, floor in ipairs(arenaFolder:GetChildren()) do
		if floor:IsA("BasePart") and floor.Name:find("^Piso Arena Boss") then
			idx += 1
			local c = floor.Position
			-- piso de marmore escuro reflexivo
			floor.Material = Enum.Material.Marble
			floor.Color = Color3.fromRGB(42, 34, 58)
			floor.Reflectance = 0.32
			local center = arenaFolder:FindFirstChild((floor.Name:gsub("Piso", "Centro")))
			if center and center:IsA("BasePart") then
				center.Material = Enum.Material.Marble
				center.Color = Color3.fromRGB(70, 52, 84)
				center.Reflectance = 0.2
			end
			local sx, sz = floor.Size.X, floor.Size.Z
			local topY = c.Y + floor.Size.Y / 2
			-- borda de pedra com degrau
			for _, e in ipairs({
				{ Vector3.new(0, 0, sz / 2 + 1.5), Vector3.new(sx + 6, 1.4, 3) },
				{ Vector3.new(0, 0, -sz / 2 - 1.5), Vector3.new(sx + 6, 1.4, 3) },
				{ Vector3.new(sx / 2 + 1.5, 0, 0), Vector3.new(3, 1.4, sz) },
				{ Vector3.new(-sx / 2 - 1.5, 0, 0), Vector3.new(3, 1.4, sz) },
			}) do
				part(dressing, "BordaPedra", e[2], CFrame.new(Vector3.new(c.X, topY + 0.1, c.Z) + e[1]), STONE, Enum.Material.Slate)
			end
			-- lanternas de pedra 3D com luz quente (4 por lado maior)
			for side = -1, 1, 2 do
				for k = -2, 2 do
					if k ~= 0 then
						local pos = Vector3.new(c.X + k * sx * 0.2, topY, c.Z + side * (sz / 2 + 6.5))
						lanternProxy(proxies, "LanternaArena", pos, if side > 0 then math.pi else 0, 1.15)
					end
				end
				local pos2 = Vector3.new(c.X + side * (sx / 2 + 6.5), topY, c.Z)
				lanternProxy(proxies, "LanternaArena", pos2, side * math.pi / 2, 1.15)
			end
			-- postes laqueados com cordas de lanternas de papel atravessando a arena
			local poles = {}
			for _, corner in ipairs({ Vector3.new(-1, 0, -1), Vector3.new(1, 0, -1), Vector3.new(1, 0, 1), Vector3.new(-1, 0, 1) }) do
				local pp = Vector3.new(c.X + corner.X * (sx / 2 + 4), topY, c.Z + corner.Z * (sz / 2 + 4))
				part(dressing, "PosteLaqueado", Vector3.new(1.4, 22, 1.4), CFrame.new(pp + Vector3.new(0, 11, 0)), LACQUER)
				part(dressing, "TopoPoste", Vector3.new(2.6, 0.8, 2.6), CFrame.new(pp + Vector3.new(0, 22.3, 0)), Color3.fromRGB(28, 20, 24))
				table.insert(poles, pp + Vector3.new(0, 21, 0))
			end
			rope(dressing, poles[1], poles[3], 6, 18, 2)
			rope(dressing, poles[2], poles[4], 6, 18, 2)
			-- sakuras emoldurando a arena (fora do piso)
			local torii = arenaFolder:FindFirstChild((floor.Name:gsub("Piso", "Torii")))
			local entryDir = if torii and torii:IsA("BasePart") then Vector3.new(torii.Position.X - c.X, 0, torii.Position.Z - c.Z).Unit else Vector3.new(0, 0, 1)
			for t = 0, 7 do
				local a = t / 8 * math.pi * 2 + 0.2
				local dirT = Vector3.new(math.cos(a), 0, math.sin(a))
				if dirT:Dot(entryDir) > 0.55 then
					continue
				end
				local pos = Vector3.new(c.X + math.cos(a) * (sx / 2 + 22), topY - 0.5, c.Z + math.sin(a) * (sz / 2 + 22))
				treeProxy(proxies, pos, 1.05 + (t % 3) * 0.12, a * 1.7, (t % 3) + 1)
			end
			petalEmitter(dressing, Vector3.new(c.X, topY + 34, c.Z), Vector3.new(sx, 2, sz), 18)
			-- neblina rasteira lilas
			local mistPart = part(dressing, "NevoaArena", Vector3.new(sx, 1, sz), CFrame.new(c.X, topY + 0.6, c.Z), Color3.new(1, 1, 1), nil, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
			local mist = Instance.new("ParticleEmitter")
			mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
			mist.Color = ColorSequence.new(Color3.fromRGB(196, 170, 230))
			mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.86), NumberSequenceKeypoint.new(1, 1) })
			mist.Size = NumberSequence.new(9, 14)
			mist.Lifetime = NumberRange.new(6, 9)
			mist.Rate = 5
			mist.Speed = NumberRange.new(0.4, 1)
			mist.SpreadAngle = Vector2.new(180, 10)
			mist.Parent = mistPart
		end
	end
	dressing.Parent = Workspace
	proxies.Parent = generated
end

local ok1, err1 = pcall(buildLobby)
if not ok1 then
	warn("[LobbyArenaV40] lobby: " .. tostring(err1))
end
local ok2, err2 = pcall(buildArenas)
if not ok2 then
	warn("[LobbyArenaV40] arenas: " .. tostring(err2))
end
ReplicatedStorage:SetAttribute("LobbyArenaV40", ok1 and ok2)
