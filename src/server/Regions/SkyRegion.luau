-- V42 | Mundo IV — Arquipelago de Aurelion (ilhas flutuantes sobre um mar de nuvens, ~4400 x 4400 studs).
-- Ilhas de terreno real (topo gramado + base invertida em estalactites) ligadas por pontes de marmore,
-- pedras-degrau e correntes colossais. Progressao sul -> norte ate o Palacio de Aurelion (Boss Final).
local Workspace = game:GetService("Workspace")
local Kit = require(script.Parent:WaitForChild("RegionKit"))
local Gates = require(script.Parent:WaitForChild("Gates"))
local Lava = require(script.Parent:WaitForChild("LavaRegion"))

local M = {}

local MAT = {
	grass = Enum.Material.Grass,
	leafy = Enum.Material.LeafyGrass,
	rock = Enum.Material.Rock,
	plaza = Enum.Material.Concrete,
	cloud = Enum.Material.Snow,
	crystal = Enum.Material.Glacier,
	under = Enum.Material.Slate, -- base das ilhas: pedra clara lavanda (le bem vista de baixo)
}

-- x, z, topo, raio, nome, tipo
local ISLANDS = {
	{ 0, 1700, 0, 228, "Ilha do Primeiro Vento", "spawn" },
	{ -430, 1330, 30, 190, "Jardim das Glicinias" },
	{ 400, 1290, -10, 192, "Prado dos Ventos" },
	{ 0, 1000, 40, 150, "Ilha das Ruinas Brancas" },
	{ -720, 880, 70, 185, "Bosque Lilas" },
	{ 660, 840, 50, 175, "Cascata Celeste", "pond" },
	{ -300, 520, 90, 200, "Santuario dos Cristais", "crystal" },
	{ 460, 440, 110, 190, "Terracos de Marmore" },
	{ 0, 120, 140, 205, "Praca dos Anjos" },
	{ -900, -180, 170, 230, "Jardim Suspenso de Seraphel", "mini" },
	{ 920, -220, 180, 225, "Observatorio Estelar", "mini2" },
	{ 0, -1150, 260, 350, "Palacio de Aurelion", "boss" },
	-- pedras-degrau (exploracao opcional e atalhos)
	{ -250, 1520, 10, 46, "Pedra do Vento" },
	{ 220, 1060, 30, 42, "Pedra Alta" },
	{ -1050, 520, 120, 70, "Mirante Esquecido" },
	{ 1050, 480, 140, 70, "Ninho das Aguias" },
	{ -420, -520, 210, 60, "Degrau Celeste Oeste" },
	{ 420, -560, 220, 60, "Degrau Celeste Leste" },
	-- subida desde o Mirante Celeste (Abismo de Malakar): ilhotas ligadas por correntes de vento
	{ 60, 2074, -420, 40, "Degrau do Vento I", "step" },
	{ -50, 1995, -200, 40, "Degrau do Vento II", "step" },
}

-- pontes (indices das ilhas)
local BRIDGES = { { 1, 2 }, { 1, 3 }, { 1, 4 }, { 2, 5 }, { 3, 6 }, { 4, 7 }, { 4, 8 }, { 5, 7 }, { 6, 8 }, { 7, 9 }, { 8, 9 }, { 9, 10 }, { 9, 11 }, { 9, 12 }, { 1, 13 }, { 4, 14 }, { 5, 15 }, { 6, 16 } }

local SEA_Y = -720
local function dist(ax, az, bx, bz)
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

local function islandRadius(isl, ang)
	local ca, sa = math.cos(ang), math.sin(ang)
	return isl[4] * (1 + 0.16 * math.noise(ca * 1.7 + isl[1] * 0.01, sa * 1.7, 3.3) + 0.07 * math.noise(ca * 5, sa * 5, 9.1))
end

-- topo, fundo, material de uma ilha numa coluna (coordenadas locais)
local function islandColumn(isl, x, z)
	local d = dist(x, z, isl[1], isl[2])
	local ang = math.atan2(z - isl[2], x - isl[1])
	local R = islandRadius(isl, ang)
	if d > R then
		return nil
	end
	local t = d / R
	local flat = isl[6] and isl[6] ~= "pond" and isl[6] ~= "crystal"
	local hills = (Kit.fbm(x / 70, z / 70, 2, isl[3]) + 0.2) * 12 * (if flat then Kit.smoothstep(0.55, 0.9, t) else 1)
	local top = isl[3] + math.max(0, hills) - Kit.smoothstep(0.82, 1, t) * 10
	if isl[6] == "pond" then
		local dp = dist(x, z, isl[1] + 40, isl[2])
		if dp < 44 then
			top -= 7 * (1 - Kit.smoothstep(30, 44, dp))
		end
	end
	local depth = math.min(R * 0.8, 210) * (1 - t ^ 1.6) * (0.8 + 0.35 * Kit.ridge(x / 26, z / 26, 5.1) ^ 2)
	local bottom = top - 8 - depth
	local mat = if Kit.fbm(x / 50, z / 50, 2, 77) > 0.08 then MAT.leafy else MAT.grass
	if t > 0.9 then
		mat = MAT.rock
	end
	if isl[6] == "crystal" and Kit.fbm(x / 40, z / 40, 2, 7) > 0.2 then
		mat = MAT.crystal
	end
	if (isl[6] == "spawn" and d < 90) or ((isl[6] == "mini" or isl[6] == "mini2") and d < 120) or (isl[6] == "boss" and d < 210) then
		mat = MAT.plaza
	end
	return top, bottom, mat, MAT.under
end

function M.build(region, parentFolder, setStage)
	local O = region.origin
	local root = Kit.folder(parentFolder, "Regiao_" .. region.id)
	local terrain = Workspace.Terrain
	terrain:SetMaterialColor(MAT.plaza, Color3.fromRGB(226, 220, 236))
	terrain:SetMaterialColor(MAT.cloud, Color3.fromRGB(236, 214, 240))
	terrain:SetMaterialColor(MAT.crystal, Color3.fromRGB(176, 190, 255))
	terrain:SetMaterialColor(MAT.under, Color3.fromRGB(150, 136, 168))

	-- 1) mar de nuvens (macio, ondulado, cor de algodao rosado)
	setStage("Ceu:Nuvens")
	Kit.writeTerrain(O.X - region.half, O.Z - region.half, O.X + region.half, O.Z + region.half, O.Y + SEA_Y - 24, function(wx, wz)
		local x, z = wx - O.X, wz - O.Z
		-- v43: mar profundo em camadas: ondas largas e lentas + cristas suaves (nada de bolas repetidas)
		local wx2, wz2 = x + 220 * Kit.fbm(x / 900, z / 900, 2, 521), z + 220 * Kit.fbm(x / 900 + 5, z / 900, 2, 523)
		local swell = (Kit.fbm(wx2 / 700, wz2 / 700, 3, 501) + 0.25) * 150
		local crest = Kit.ridge(wx2 / 260, wz2 / 260, 531) ^ 3 * 55
		local fine = math.max(0, Kit.fbm(x / 110, z / 110, 2, 511)) * 18
		local puff = math.max(0, swell + crest + fine)
		return O.Y + SEA_Y + puff, MAT.cloud
	end, 256)

	-- 1b) v43: camadas de nuvens em movimento lento acima do mar (parallax e profundidade)
	do
		local clouds = Kit.folder(root, "CamadasDeNuvens")
		local CLOUD_TEX = "rbxassetid://96115217608267"
		local LAYERS = {
			{ y = SEA_Y + 165, tile = 900, speed = 1.2, drift = 0.5, color = Color3.fromRGB(255, 222, 238), tr = 0.2 },
			{ y = SEA_Y + 250, tile = 1300, speed = 2, drift = -0.8, color = Color3.fromRGB(246, 238, 255), tr = 0.38 },
			{ y = SEA_Y + 340, tile = 1750, speed = 3, drift = 1.1, color = Color3.fromRGB(255, 255, 255), tr = 0.6 },
		}
		local SIZE = 2048
		local n = math.ceil(region.half * 2 / SIZE)
		for li, L in ipairs(LAYERS) do
			for ix = 0, n - 1 do
				for iz = 0, n - 1 do
					local cx = O.X - region.half + (ix + 0.5) * SIZE
					local cz = O.Z - region.half + (iz + 0.5) * SIZE
					local p = Kit.part(clouds, "Nuvens" .. li, Vector3.new(SIZE, 1, SIZE), CFrame.new(cx, O.Y + L.y, cz), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false })
					p:SetAttribute("LavaFlow", L.speed)
					p:SetAttribute("CloudLayer", li)
					for _, face in ipairs({ Enum.NormalId.Top, Enum.NormalId.Bottom }) do
						local t = Instance.new("Texture")
						t.Name = "CrostaLava"
						t.Texture = CLOUD_TEX
						t.Face = face
						t.StudsPerTileU = L.tile
						t.StudsPerTileV = L.tile
						t.OffsetStudsU = (ix * SIZE) % L.tile
						t.OffsetStudsV = (iz * SIZE) % L.tile
						t.Color3 = L.color
						t.Transparency = if face == Enum.NormalId.Top then L.tr else math.min(0.9, L.tr + 0.3)
						t:SetAttribute("Drift", L.drift)
						t:SetAttribute("BaseTransparency", t.Transparency)
						t.Parent = p
					end
					game:GetService("CollectionService"):AddTag(p, "FlowTex")
				end
			end
		end
	end

	-- 2) ilhas (uniao de todas as ilhas que tocam cada bloco de 256)
	setStage("Ceu:Ilhas")
	local CH = 256
	for x0 = -region.half, region.half - 1, CH do
		for z0 = -region.half, region.half - 1, CH do
			local hits = {}
			local yMin, yMax = math.huge, -math.huge
			for _, isl in ipairs(ISLANDS) do
				local R = isl[4] * 1.25
				if isl[1] + R > x0 and isl[1] - R < x0 + CH and isl[2] + R > z0 and isl[2] - R < z0 + CH then
					table.insert(hits, isl)
					yMin = math.min(yMin, isl[3] - math.min(isl[4] * 0.8, 210) * 1.2 - 20)
					yMax = math.max(yMax, isl[3] + 30)
				end
			end
			if #hits > 0 then
				Kit.writeVolume(x0 + O.X, z0 + O.Z, x0 + CH + O.X, z0 + CH + O.Z, yMin + O.Y, yMax + O.Y, function(wx, wz)
					local x, z = wx - O.X, wz - O.Z
					local bt, bb, bm, bu = nil, nil, nil, nil
					for _, isl in ipairs(hits) do
						local t, b, m, u = islandColumn(isl, x, z)
						if t and (not bt or t > bt) then
							bt, bb, bm, bu = t + O.Y, b + O.Y, m, u
						end
					end
					return bt, bb, bm, bu
				end)
				task.wait()
			end
		end
	end
	-- lago da Cascata Celeste
	for _, isl in ipairs(ISLANDS) do
		if isl[6] == "pond" then
			terrain:FillCylinder(CFrame.new(isl[1] + 40 + O.X, isl[3] - 4 + O.Y, isl[2] + O.Z), 6, 36, Enum.Material.Water)
		end
	end

	-- 3) pontes de marmore e ouro
	setStage("Ceu:Pontes")
	local structures = Kit.folder(root, "Estruturas")
	local MARBLE, GOLD = Color3.fromRGB(236, 232, 240), Color3.fromRGB(230, 190, 110)
	for _, br in ipairs(BRIDGES) do
		local A, B = ISLANDS[br[1]], ISLANDS[br[2]]
		local dir = Vector2.new(B[1] - A[1], B[2] - A[2]).Unit
		local angA = math.atan2(dir.Y, dir.X)
		local angB = math.atan2(-dir.Y, -dir.X)
		local ra, rb = islandRadius(A, angA) * 0.82, islandRadius(B, angB) * 0.82
		local pa = Vector2.new(A[1], A[2]) + dir * ra
		local pb = Vector2.new(B[1], B[2]) - dir * rb
		local ya = (Kit.groundAt(pa.X + O.X, pa.Y + O.Z) or (A[3] + O.Y))
		local yb = (Kit.groundAt(pb.X + O.X, pb.Y + O.Z) or (B[3] + O.Y))
		local va, vb = Vector3.new(pa.X + O.X, ya - 0.6, pa.Y + O.Z), Vector3.new(pb.X + O.X, yb - 0.6, pb.Y + O.Z)
		local len = (vb - va).Magnitude
		local wide = if B[6] == "boss" then 26 elseif B[4] < 80 then 8 else 14
		local cf = CFrame.lookAt((va + vb) * 0.5, vb)
		local f = Kit.folder(structures, "Ponte " .. A[5] .. " - " .. B[5])
		Kit.part(f, "Tabuleiro", Vector3.new(wide, 2.4, len), cf, MARBLE, Enum.Material.Marble)
		for side = -1, 1, 2 do
			Kit.part(f, "FrisoDourado", Vector3.new(0.5, 0.5, len), cf * CFrame.new(side * (wide / 2 + 0.1), 0.9, 0), GOLD, Enum.Material.Metal, { CanCollide = false })
			Kit.part(f, "Corrimao", Vector3.new(0.9, 0.9, len), cf * CFrame.new(side * (wide / 2 - 0.45), 3.6, 0), MARBLE, Enum.Material.Marble)
			local posts = math.max(2, math.floor(len / 22))
			for i = 0, posts do
				local zz = -len / 2 + len * (i / posts)
				Kit.part(f, "Balaustre", Vector3.new(1.2, 3.2, 1.2), cf * CFrame.new(side * (wide / 2 - 0.45), 1.9, zz), MARBLE, Enum.Material.Marble)
			end
		end
		-- arcos sob as pontes longas (silhueta elegante vista de baixo)
		local arches = math.floor(len / 60)
		for i = 1, arches do
			local zz = -len / 2 + len * (i / (arches + 1))
			Kit.part(f, "Arco", Vector3.new(wide * 0.7, 10, 6), cf * CFrame.new(0, -6, zz), MARBLE, Enum.Material.Marble)
			Kit.part(f, "Pingente", Vector3.new(3, 14, 3), cf * CFrame.new(0, -16, zz), Color3.fromRGB(210, 200, 230), Enum.Material.Marble)
		end
	end

	-- 4) vegetacao e ruinas por ilha
	setStage("Ceu:Jardins")
	local props = Kit.folder(root, "Props")
	local rng = Random.new(77007)
	local placed = 0
	for _, isl in ipairs(ISLANDS) do
		local area = math.pi * isl[4] ^ 2
		local n = math.floor(area / 900)
		local kind = isl[6]
		for i = 1, n do
			local a = rng:NextNumber(0, math.pi * 2)
			local r = math.sqrt(rng:NextNumber()) * isl[4] * 0.86
			local x, z = isl[1] + math.cos(a) * r, isl[2] + math.sin(a) * r
			local reservedR = if kind == "boss" then 230 elseif kind == "mini" or kind == "mini2" then 130 elseif kind == "spawn" then 100 else 34
			if r > reservedR then
				local roll = rng:NextNumber()
				local key, scale, tilt = nil, 1, 0
				if roll < 0.22 then
					key, scale = "LilacTree", rng:NextNumber(0.8, 1.6)
				elseif roll < 0.6 then
					key, scale, tilt = "FlowerBush", rng:NextNumber(0.9, 2.2), 0.8
				elseif roll < 0.68 then
					key, scale, tilt = "SkyCrystal", rng:NextNumber(0.6, 1.6), 0.4
				elseif roll < 0.72 then
					key, scale = "MarbleArch", rng:NextNumber(0.7, 1.1)
				end
				if kind == "crystal" and roll > 0.4 and roll < 0.75 then
					key, scale, tilt = "SkyCrystal", rng:NextNumber(1, 2.8), 0.3
				end
				if key and Kit.place(key, x + O.X, z + O.Z, { scale = scale, yaw = rng:NextNumber(0, 6.28), tilt = tilt, rayFrom = isl[3] + O.Y + 80 }, props) then
					placed += 1
				end
			end
			if i % 40 == 0 then
				task.wait()
			end
		end
	end
	root:SetAttribute("PropCount", placed)

	-- 5) correntes colossais ancorando ilhas ao abismo (referencia: ilha acorrentada)
	setStage("Ceu:Correntes")
	local chains = Kit.folder(root, "Correntes")
	for _, idx in ipairs({ 10, 11, 12, 12, 12 }) do
		local isl = ISLANDS[idx]
		local a = rng:NextNumber(0, math.pi * 2)
		local start = Vector3.new(isl[1] + math.cos(a) * isl[4] * 0.6, isl[3] - 60, isl[2] + math.sin(a) * isl[4] * 0.6)
		local finish = start + Vector3.new(math.cos(a) * 260, SEA_Y - isl[3] + 40, math.sin(a) * 260)
		local links = math.floor((finish - start).Magnitude / 16)
		for i = 0, links do
			local p = start:Lerp(finish, i / links) + Vector3.new(0, -math.sin(i / links * math.pi) * 30, 0) + O
			local cf = CFrame.lookAt(p, finish + O) * CFrame.Angles(0, 0, if i % 2 == 0 then 0 else math.pi / 2) * CFrame.Angles(math.pi / 2, 0, 0)
			local link = Kit.place("ChainLink", p.X, p.Z, { y = p.Y, scale = 1.4 }, chains)
			if link then
				link.CFrame = cf
				link.CanCollide = false
			end
		end
	end

	setStage("Ceu:Dominios")
	M.buildSpawn(region, structures)
	M.buildSeraphel(region, structures)
	M.buildObservatory(region, structures)
	M.buildPalace(region, structures)
	M.buildWaterfalls(region, structures)
	root:SetAttribute("Biome", "Sky")
	return root
end

local function lantern(x, z, parent, y, color)
	local p = Kit.part(parent, "LanternaCeleste", Vector3.new(1.6, 9, 1.6), CFrame.new(x, y + 4.5, z), Color3.fromRGB(236, 232, 240), Enum.Material.Marble)
	local orb = Kit.part(parent, "Orbe", Vector3.new(2.6, 2.6, 2.6), CFrame.new(x, y + 10, z), color or Color3.fromRGB(255, 226, 170), Enum.Material.Neon, { Shape = Enum.PartType.Ball, CanCollide = false, CastShadow = false })
	Kit.pointLight(orb, color or Color3.fromRGB(255, 220, 170), 22, 1.2, false)
	return p
end

function M.buildSpawn(region, parent)
	local O = region.origin
	local isl = ISLANDS[1]
	local f = Kit.folder(parent, "Ilha do Primeiro Vento")
	local cx, cz = isl[1] + O.X, isl[2] + O.Z
	local gy = Kit.groundAt(cx, cz, O.Y + 200) or (O.Y + isl[3])
	for i = 0, 7 do
		local a = (i / 8) * math.pi * 2 + 0.2
		lantern(cx + math.cos(a) * 60, cz + math.sin(a) * 60, f, (Kit.groundAt(cx + math.cos(a) * 60, cz + math.sin(a) * 60, O.Y + 200) or gy))
	end
	Kit.place("MarbleArch", cx, cz - 80, { scale = 1.5, rayFrom = O.Y + 200 }, f)
	local sp = Instance.new("SpawnLocation")
	sp.Name = "Chegada_" .. region.id
	sp.Size = Vector3.new(14, 1, 14)
	sp.CFrame = CFrame.new(cx, gy + 0.5, cz)
	sp.Anchored = true
	sp.Neutral = false
	sp.TeamColor = BrickColor.new("Really black")
	sp.Transparency = 1
	sp.CanTouch = false
	sp.Duration = 0
	sp:SetAttribute("RegionId", region.id)
	sp.Parent = f
	region.spawnPart = sp
	-- v43: entrada majestosa do Reino do Ceu (marmore, ouro, prata, asas e aureola), logo apos a
	-- ultima corrente de vento: quem chega atravessa o arco e entra na ilha
	local okA, errA = pcall(function()
		Gates.decorArch({ name = "Portal do Reino do Ceu", style = "Paradise", center = Vector3.new(cx, 0, cz + 62), facing = Vector3.new(0, 0, -1), width = 64, height = 62, rayFrom = O.Y + 260 }, f)
	end)
	if not okA then
		warn("[Ceu] arco de entrada", errA)
	end
	-- mundo continuo: sem portal (descida pela Corrente Descendente ate o Mirante Celeste)
end

local function ringArena(f, cx, cy, cz, r, color, statues)
	for i = 0, 15 do
		local a = (i / 16) * math.pi * 2
		local cf = CFrame.new(cx, cy, cz) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, r)
		Kit.part(f, "Borda", Vector3.new(r * 0.42, 1.4, 4), cf * CFrame.new(0, 0.5, 0), Color3.fromRGB(236, 232, 240), Enum.Material.Marble)
		Kit.part(f, "FrisoDourado", Vector3.new(r * 0.42, 0.3, 4.2), cf * CFrame.new(0, 1.3, 0), Color3.fromRGB(230, 190, 110), Enum.Material.Metal, { CanCollide = false })
		if i % 4 == 0 and statues then
			local st = Kit.place("AngelStatue", cx + math.sin(a) * (r + 10), cz + math.cos(a) * (r + 10), { y = cy, scale = 1.3 }, f)
			if st then
				st.CFrame = CFrame.lookAt(st.Position, Vector3.new(cx, st.Position.Y, cz))
				if i % 8 == 0 then
					Kit.livingStatue(st, "Paradise", f)
				end
			end
		elseif i % 2 == 0 then
			lantern(cx + math.sin(a) * (r - 6), cz + math.cos(a) * (r - 6), f, cy, color)
		end
	end
	for i = 0, 31 do
		local a = (i / 32) * math.pi * 2
		Kit.part(f, "Runa", Vector3.new(3.2, 0.25, 0.7), CFrame.new(cx, cy + 0.12, cz) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, r * 0.45), color, Enum.Material.Neon, { CanCollide = false, CastShadow = false })
	end
end

function M.buildSeraphel(region, parent)
	local O = region.origin
	local isl = ISLANDS[10]
	local f = Kit.folder(parent, isl[5])
	local cx, cz = isl[1] + O.X, isl[2] + O.Z
	local cy = Kit.groundAt(cx, cz, O.Y + 400) or (O.Y + isl[3])
	ringArena(f, cx, cy, cz, 90, Color3.fromRGB(150, 200, 255), true)
end

function M.buildObservatory(region, parent)
	local O = region.origin
	local isl = ISLANDS[11]
	local f = Kit.folder(parent, isl[5])
	local cx, cz = isl[1] + O.X, isl[2] + O.Z
	local cy = Kit.groundAt(cx, cz, O.Y + 400) or (O.Y + isl[3])
	ringArena(f, cx, cy, cz, 88, Color3.fromRGB(200, 150, 255), false)
	-- torre de cristal com anel orbital girando lentamente (animado no cliente pelo atributo Spin)
	local spire = Kit.place("SkyCrystal", cx, cz - 104, { y = cy, scale = 4.2 }, f)
	local _ = spire
	local ring = Kit.part(f, "AnelOrbital", Vector3.new(1, 70, 70), CFrame.new(cx, cy + 62, cz - 104) * CFrame.Angles(0.4, 0, math.rad(90)), Color3.fromRGB(200, 170, 255), Enum.Material.Neon, { Shape = Enum.PartType.Cylinder, CanCollide = false, Transparency = 0.6, CastShadow = false })
	ring:SetAttribute("Spin", 0.25)
	Kit.glowBillboard(ring, Vector3.zero, 90, Color3.fromRGB(190, 160, 255), 0.6, 6000)
end

function M.buildPalace(region, parent)
	local O = region.origin
	local isl = ISLANDS[12]
	local f = Kit.folder(parent, isl[5])
	local cx, cz = isl[1] + O.X, isl[2] + O.Z
	local cy = Kit.groundAt(cx, cz, O.Y + 600) or (O.Y + isl[3])
	-- palacio colossal ao fundo da praca
	Kit.place("SkyCastle", cx, cz - 170, { scale = 3.2, rayFrom = O.Y + 600 }, f)
	ringArena(f, cx, cy, cz, 110, Color3.fromRGB(255, 220, 140), true)
	-- escadaria de honra desde a ponte (sul)
	for i = 0, 11 do
		Kit.part(f, "Degrau", Vector3.new(40 - i, 1.2, 4), CFrame.new(cx, cy + 0.6 + i * 0.45, cz + 160 - i * 4), Color3.fromRGB(236, 232, 240), Enum.Material.Marble)
	end
	local glow = Kit.part(f, "LuzDoTrono", Vector3.new(1, 1, 1), CFrame.new(cx, cy + 40, cz), Color3.new(), Enum.Material.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false })
	Kit.glowBillboard(glow, Vector3.zero, 200, Color3.fromRGB(255, 230, 170), 0.6, 8000)
end

-- cascatas que despencam das bordas para o mar de nuvens (cortina branca + nevoa luminosa)
function M.buildWaterfalls(region, parent)
	local O = region.origin
	local f = Kit.folder(parent, "Cascatas")
	for _, spec in ipairs({ { 6, 0.0 }, { 5, 3.6 }, { 10, 2.4 }, { 12, 0.9 }, { 7, 1.6 } }) do
		local isl = ISLANDS[spec[1]]
		local a = spec[2]
		local R = islandRadius(isl, a)
		local x, z = isl[1] + math.cos(a) * (R - 2), isl[2] + math.sin(a) * (R - 2)
		local top = (Kit.groundAt(x + O.X, z + O.Z, O.Y + isl[3] + 80) or (O.Y + isl[3])) - 1
		local bottom = O.Y + SEA_Y + 10
		local h = top - bottom
		local cf = CFrame.lookAt(Vector3.new(x + O.X, (top + bottom) / 2, z + O.Z), Vector3.new(isl[1] + O.X, (top + bottom) / 2, isl[2] + O.Z))
		local sheet = Kit.part(f, "Cascata", Vector3.new(16, h, 1), cf * CFrame.new(0, 0, 2.5), Color3.fromRGB(230, 244, 255), Enum.Material.Glass, { CanCollide = false, CastShadow = false, Transparency = 0.35, CanQuery = false })
		local tex = Instance.new("Texture")
		tex.Name = "CrostaLava" -- reaproveita a animacao de fluxo do cliente
		tex.Texture = "rbxassetid://116079471495575"
		tex.Face = Enum.NormalId.Front
		tex.StudsPerTileU = 16
		tex.StudsPerTileV = 40
		tex.Transparency = 0.3
		tex.Parent = sheet
		sheet:SetAttribute("LavaFlow", -30)
		game:GetService("CollectionService"):AddTag(sheet, "FlowTex")
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, -h / 2 + 6, 0)
		a0.Parent = sheet
		local mist = Instance.new("ParticleEmitter")
		mist.Texture = "rbxassetid://130829529699860"
		mist.Color = ColorSequence.new(Color3.fromRGB(255, 250, 255))
		mist.LightInfluence = 0.6
		mist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 14), NumberSequenceKeypoint.new(1, 40) })
		mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.6), NumberSequenceKeypoint.new(1, 1) })
		mist.Lifetime = NumberRange.new(5, 8)
		mist.Rate = 2
		mist.Speed = NumberRange.new(2, 5)
		mist.SpreadAngle = Vector2.new(60, 60)
		mist.Parent = a0
	end
end

M.ISLANDS = ISLANDS
M.SEA_Y = SEA_Y
return M
