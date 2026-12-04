-- V42 | Mundo III — Abismo de Malakar (reino infernal de mundo aberto, ~4000 x 4000 studs).
-- Sul -> norte: Portao dos Condenados (chegada) -> Campos de Ossos -> Floresta de Agulhas / Cemiterio
-- das Laminas / Rio de Sangue-Fogo -> dominios: Arena dos Cranios Gemeos e Pinaculo da Chama Rubra ->
-- Cidadela de Malakar (Boss Final) num plato elevado com escadaria monumental e catedral ao fundo.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(script.Parent:WaitForChild("RegionKit"))
local Lava = require(script.Parent:WaitForChild("LavaRegion"))
local WorldRegions = require(ReplicatedStorage:WaitForChild("WorldRegions"))

local M = {}

local MAT = {
	dust = Enum.Material.Sandstone,
	cliff = Enum.Material.Basalt,
	road = Enum.Material.Cobblestone,
	crack = Enum.Material.CrackedLava,
	bone = Enum.Material.Limestone,
	plaza = Enum.Material.Pavement,
}

local SPAWN = Vector2.new(0, 1650)
local SKULLS = Vector2.new(-950, -500)
local PINNACLE = Vector2.new(950, -450)
local CITADEL = Vector2.new(0, -1350)
local NEEDLES = Vector2.new(-800, 480)
local GRAVES = Vector2.new(760, 600)
local BONEFIELD = Vector2.new(0, 1150)

local CIT_Y, CIT_R = 150, 150
local SOUL = Color3.fromRGB(176, 90, 255)
local BLOOD = Color3.fromRGB(230, 34, 22)

local function dist(ax, az, b)
	local dx, dz = ax - b.X, az - b.Y
	return math.sqrt(dx * dx + dz * dz)
end

local ROADS = {
	{ hw = 11, pts = { { 0, 1600 }, { 30, 1380 }, { -20, 1150 }, { 30, 900 }, { 0, 620 }, { -30, 330 }, { 10, 40 }, { 0, -260 }, { 0, -560 }, { 0, -1050 }, { 0, -1190 } }, name = "Via dos Condenados" },
	{ hw = 8, pts = { { 30, 900 }, { -300, 760 }, { -560, 520 }, { -760, 160 }, { -880, -180 }, { -950, -380 } }, name = "Trilha das Agulhas" },
	{ hw = 8, pts = { { 0, 620 }, { 330, 640 }, { 620, 460 }, { 800, 160 }, { 900, -160 }, { 950, -330 } }, name = "Trilha das Laminas" },
	{ hw = 6, pts = { { 10, 40 }, { -320, 10 } }, name = "Ramal do Lamento" },
	{ hw = 6, pts = { { 10, 40 }, { 360, -60 } }, name = "Ramal da Vigilia" },
	-- mundo continuo: chega do Passo do Abismo (Terras de Ignivar) ao Portao dos Condenados
	{ hw = 10, corridor = true, pts = { { -700, 1998 }, { -700, 1880 }, { -520, 1750 }, { -260, 1660 }, { -60, 1620 }, { 0, 1600 } }, name = "Descida do Abismo" },
	-- trilha ao norte da Cidadela ate o Mirante Celeste (correntes de vento para o ceu)
	{ hw = 9, corridor = true, pts = { { 0, -950 }, { 300, -1150 }, { 380, -1500 }, { 220, -1800 }, { 60, -1940 }, { 40, -1975 } }, name = "Trilha do Mirante Celeste" },
}

local RIVERS = {
	{ hw = 15, bank = 12, depth = 14, name = "Rio de Sangue-Fogo", pts = { { -1900, -900 }, { -1400, -760 }, { -900, -820 }, { -420, -700 }, { 0, -760 }, { 420, -700 }, { 900, -880 }, { 1400, -820 }, { 1950, -950 } } },
	{ hw = 9, bank = 9, depth = 12, name = "Fenda Carmesim", pts = { { -1500, 300 }, { -1100, 220 }, { -700, 260 }, { -300, 200 }, { 100, 260 }, { 500, 180 }, { 900, 250 }, { 1500, 150 } } },
}

local function vecs(list)
	local out = {}
	for _, p in ipairs(list) do
		table.insert(out, Vector3.new(p[1], 0, p[2]))
	end
	return out
end

function M.build(region, parentFolder, setStage)
	local O = region.origin
	local root = Kit.folder(parentFolder, "Regiao_" .. region.id)
	local terrain = Workspace.Terrain
	terrain:SetMaterialColor(MAT.dust, Color3.fromRGB(62, 44, 44))
	terrain:SetMaterialColor(MAT.road, Color3.fromRGB(64, 50, 54))
	terrain:SetMaterialColor(MAT.bone, Color3.fromRGB(88, 74, 70))

	-- mundo continuo: vales compartilhados (mundo -> local) + vale do Mirante Celeste
	local corridors = {}
	for _, p in ipairs(WorldRegions.PASSES) do
		local pts = {}
		for _, q in ipairs(p.pts) do
			table.insert(pts, { q[1] - O.X, q[2] - O.Z, q[3] })
		end
		table.insert(corridors, { hw = p.hw, wall = p.wall, pts = pts })
	end
	local look = WorldRegions.SKY_LOOKOUT - O
	table.insert(corridors, {
		hw = 32, -- v43: largo o bastante para o Portao do Reino do Ceu e seus guardioes
		wall = 100,
		pts = { { 300, -1150, 16 }, { 380, -1500, 62 }, { 220, -1800, 104 }, { 60, -1940, 120 }, { look.X, -region.half + 2, 120 } },
	})

	local function natural(x, z)
		local h = 4 + 9 * Kit.fbm(x / 380, z / 380, 3, 101) + 3 * Kit.fbm(x / 90, z / 90, 2, 111)
		-- floresta de agulhas: picos negros afiados (ridge noise elevado ao cubo)
		local dN = dist(x, z, NEEDLES)
		if dN < 560 then
			local k = 1 - Kit.smoothstep(320, 560, dN)
			h += (Kit.ridge(x / 52, z / 52, 3.3) ^ 7) * 120 * k
		end
		-- borda: cordilheira de laminas negras (moldura e horizonte dramatico)
		local e = math.max(math.abs(x), math.abs(z))
		if e > 1380 then
			local rim = Kit.smoothstep(1380, 1920, e)
			local crest = 150 + 210 * Kit.ridge(x / 160, z / 160, 7.7) ^ 3 + 40 * Kit.fbm(x / 60, z / 60, 2, 9)
			-- divisa sul (Terras de Ignivar): mesma cordilheira dos dois lados
			local wS = 1 - Kit.smoothstep(20, 380, region.half - z)
			if wS > 0 then
				crest = Kit.lerp(crest, Kit.sharedRim(x + O.X, z + O.Z), wS)
			end
			h = math.max(h, rim * crest)
		end
		-- borda norte: penhascos que despencam no mar de nuvens do Arquipelago de Aurelion
		local wN = Kit.smoothstep(-1850, -region.half + 4, z)
		if wN > 0 then
			h = Kit.lerp(h, -34 + 10 * math.noise(x / 40, 0.5, 3.3), wN)
		end
		for _, c in ipairs(corridors) do
			h = Kit.carveCorridor(h, c, x, z)
		end
		-- plato da cidadela + encosta em degraus
		local dC = dist(x, z, CITADEL)
		if dC < 420 then
			local terr = CIT_Y * (1 - Kit.smoothstep(CIT_R, 400, dC))
			terr = math.floor(terr / 18) * 18 + Kit.smoothstep(0.7, 1, (terr % 18) / 18) * 18
			h = math.max(h, terr)
		end
		-- pinaculo: mesa circular alta
		local dP = dist(x, z, PINNACLE)
		if dP < 240 then
			h = math.max(h, 70 - 76 * Kit.smoothstep(110 + 10 * math.noise(x / 30, z / 30, 4), 150, dP))
		end
		-- arena dos cranios: bacia pavimentada levemente afundada
		local dS = dist(x, z, SKULLS)
		if dS < 200 then
			h = Kit.lerp(-2, h, Kit.smoothstep(120, 200, dS))
		end
		local dSp = dist(x, z, SPAWN)
		if dSp < 200 then
			h = Kit.lerp(10, h, Kit.smoothstep(100, 190, dSp))
		end
		return h
	end

	setStage("Inferno:Caminhos")
	local roads = Kit.newPathSet()
	for _, r in ipairs(ROADS) do
		local path = Kit.addPath(roads, vecs(r.pts), { hw = r.hw, name = r.name })
		local n = #path.samples
		for _, s in ipairs(path.samples) do
			s.raw = natural(s.x, s.z)
		end
		for i, s in ipairs(path.samples) do
			local acc, w = 0, 0
			for j = math.max(1, i - 10), math.min(n, i + 10) do
				local wt = 1 - math.abs(j - i) / 11
				acc += path.samples[j].raw * wt
				w += wt
			end
			s.y = acc / w + 0.6
		end
		if r.corridor then
			for _, s in ipairs(path.samples) do
				for _, c in ipairs(corridors) do
					local d, fy = Kit.corridorAt(c.pts, s.x, s.z)
					if d < c.hw + 60 then
						s.y = Kit.lerp(fy, s.y, Kit.smoothstep(c.hw * 0.5, c.hw + 60, d))
					end
				end
			end
		end
	end
	-- escadaria monumental da cidadela (rampa reta com degraus visuais)
	local stairPath = Kit.addPath(roads, { Vector3.new(CITADEL.X, 0, CITADEL.Y + 400), Vector3.new(CITADEL.X, 0, CITADEL.Y + CIT_R - 6) }, { hw = 16, name = "Escadaria de Malakar", ramp = true }, 6)
	local stairBase = natural(CITADEL.X, CITADEL.Y + 410)
	for _, s in ipairs(stairPath.samples) do
		s.y = Kit.lerp(stairBase, CIT_Y, s.dist / stairPath.length)
	end

	local rivers = Kit.newPathSet()
	local riverPaths = {}
	for _, r in ipairs(RIVERS) do
		local path = Kit.addPath(rivers, vecs(r.pts), { hw = r.hw, bank = r.bank, depth = r.depth, name = r.name })
		for _, s in ipairs(path.samples) do
			s.y = natural(s.x, s.z) - r.depth
		end
		-- rios infernais correm planos (lagos de fogo encadeados): suaviza forte
		local n = #path.samples
		local ys = {}
		for i = 1, n do
			local acc, w = 0, 0
			for j = math.max(1, i - 14), math.min(n, i + 14) do
				acc += path.samples[j].y
				w += 1
			end
			ys[i] = acc / w
		end
		for i, s in ipairs(path.samples) do
			s.rim = natural(s.x, s.z)
			s.y = math.min(ys[i], s.rim - r.depth)
		end
		table.insert(riverPaths, path)
	end

	local function final(wx, wz)
		local x, z = wx - O.X, wz - O.Z
		local h = natural(x, z)
		local mat, steep = MAT.dust, MAT.cliff
		local n = Kit.fbm(x / 80, z / 80, 2, 121)
		if n > 0.24 then
			mat = MAT.crack
		elseif dist(x, z, BONEFIELD) < 420 and Kit.fbm(x / 30, z / 30, 2, 131) > 0.05 then
			mat = MAT.bone
		end
		if math.max(math.abs(x), math.abs(z)) > 1500 and h > 50 then
			mat = MAT.cliff
		end
		local s, d = Kit.nearest(roads, x, z)
		if s then
			local hw = s.path.data.hw
			if d < hw + 14 then
				h = Kit.lerp(s.y, h, Kit.smoothstep(hw, hw + 14, d))
				if d < hw - 1 then
					mat = if s.path.data.ramp then MAT.plaza else MAT.road
					steep = nil
				end
			end
		end
		local rs, rd = Kit.nearest(rivers, x, z)
		if rs then
			local data = rs.path.data
			local reach = data.hw + data.bank
			if rd < reach then
				h = Kit.lavaChannelHeight(h, rs.y, rs.rim or (rs.y + data.depth), rd, data.hw, data.bank)
				if rd < data.hw + 6 then
					mat = MAT.crack
				end
			end
		end
		if dist(x, z, CITADEL) < CIT_R - 4 or dist(x, z, SKULLS) < 125 or dist(x, z, SPAWN) < 100 or dist(x, z, PINNACLE) < 108 then
			mat = MAT.plaza
			steep = nil
		end
		return h, mat, steep
	end

	setStage("Inferno:Terreno")
	terrain:FillBlock(CFrame.new(O.X, -60, O.Z), Vector3.new(region.half * 2, 40, region.half * 2), MAT.cliff)
	Kit.writeTerrain(O.X - region.half, O.Z - region.half, O.X + region.half, O.Z + region.half, -40, final, 256, function(p)
		root:SetAttribute("TerrainProgress", math.floor(p * 100))
	end)

	setStage("Inferno:Fogo")
	local lavaFolder = Kit.folder(root, "RiosDeFogo")
	for _, path in ipairs(riverPaths) do
		local samples = {}
		for _, s in ipairs(path.samples) do
			table.insert(samples, { x = s.x + O.X, z = s.z + O.Z, y = s.y + Kit.LAVA_SINK })
		end
		local seg = Kit.folder(lavaFolder, path.data.name)
		Kit.lavaChannel(samples, path.data.hw, seg, 3, { color = BLOOD, veinColor = Color3.fromRGB(255, 150, 120), reflectColor = Color3.fromRGB(255, 60, 40), lightColor = Color3.fromRGB(255, 50, 30), strataColor = Color3.fromRGB(34, 22, 28), flow = 1.8 })
		local nLava = 0
		for _, p in ipairs(seg:GetChildren()) do
			if p.Name ~= "Lava" then continue end
			nLava += 1
			if nLava % 6 == 0 then
				Kit.glowBillboard(p, Vector3.new(0, 4, 0), 50, Color3.fromRGB(255, 50, 30), 0.55, 3000)
			end
		end
	end

	-- pontes de osso/pedra nos cruzamentos
	setStage("Inferno:Pontes")
	local structures = Kit.folder(root, "Estruturas")
	local crossings = {}
	for _, rp in ipairs(riverPaths) do
		for _, s in ipairs(rp.samples) do
			local q, d = Kit.nearest(roads, s.x, s.z)
			if q and d < 6 and not q.path.data.ramp then
				local dup = false
				for _, c in ipairs(crossings) do
					if (c.q.x - q.x) ^ 2 + (c.q.z - q.z) ^ 2 < 4900 then
						dup = true
					end
				end
				if not dup then
					table.insert(crossings, { q = q, s = s, river = rp })
				end
			end
		end
	end
	for _, c in ipairs(crossings) do
		local q = c.q
		local smp = q.path.samples
		local a0, b0 = smp[math.max(1, q.index - 2)], smp[math.min(#smp, q.index + 2)]
		local dir = Vector2.new(b0.x - a0.x, b0.z - a0.z).Unit
		local span = c.river.data.hw + c.river.data.bank + 8
		local pa = Vector3.new(q.x - dir.X * span + O.X, math.max(q.y, c.s.y + 9) - 0.8, q.z - dir.Y * span + O.Z)
		local pb = Vector3.new(q.x + dir.X * span + O.X, math.max(q.y, c.s.y + 9) - 0.8, q.z + dir.Y * span + O.Z)
		local cf = CFrame.lookAt((pa + pb) * 0.5, pb)
		local len = (pb - pa).Magnitude
		local w = q.path.data.hw * 2 + 2
		local b = Kit.folder(structures, "Ponte dos Lamentos")
		Kit.part(b, "Tabuleiro", Vector3.new(w, 3, len), cf, Color3.fromRGB(56, 44, 48), Enum.Material.Cobblestone)
		for side = -1, 1, 2 do
			Kit.part(b, "Mureta", Vector3.new(1.6, 3.4, len), cf * CFrame.new(side * (w / 2 - 0.8), 3.1, 0), Color3.fromRGB(44, 34, 38), Enum.Material.Basalt)
			for _, zz in ipairs({ -len * 0.42, len * 0.42 }) do
				local post = Kit.part(b, "Coluna", Vector3.new(2.8, 9, 2.8), cf * CFrame.new(side * (w / 2 - 0.8), 5.5, zz), Color3.fromRGB(40, 30, 34), Enum.Material.Basalt)
				Kit.fire(post, Vector3.new(0, 5, 0), 0.9, SOUL, 16)
			end
		end
	end

	setStage("Inferno:Decoracao")
	local props = Kit.folder(root, "Props")
	local rng = Random.new(66613)
	local reserved = { { SPAWN, 120 }, { CITADEL, 430 }, { SKULLS, 210 }, { PINNACLE, 170 } }
	for _, z in ipairs(region.enemyZones) do
		table.insert(reserved, { Vector2.new(z.at.X, z.at.Z), z.radius + 10 })
	end
	local function blocked(x, z, margin)
		for _, r in ipairs(reserved) do
			if dist(x, z, r[1]) < r[2] then
				return true
			end
		end
		local _, d = Kit.nearest(roads, x, z)
		if d < 20 + (margin or 0) then
			return true
		end
		local _, rd = Kit.nearest(rivers, x, z)
		return rd < 32 + (margin or 0)
	end
	local CELL = 44
	local batch = 0
	local placed = 0
	for gx = -region.half + CELL, region.half - CELL, CELL do
		for gz = -region.half + CELL, region.half - CELL, CELL do
			local x = gx + rng:NextNumber(-CELL * 0.42, CELL * 0.42)
			local z = gz + rng:NextNumber(-CELL * 0.42, CELL * 0.42)
			local roll = rng:NextNumber()
			local e = math.max(math.abs(x), math.abs(z))
			local key, scale, tilt = nil, 1, 0
			if e > 1700 then
				if roll < 0.06 then
					key, scale = "HellSpire", rng:NextNumber(2.4, 4.2)
				end
			elseif dist(x, z, NEEDLES) < 520 then
				if roll < 0.3 then
					key, scale, tilt = "HellSpire", rng:NextNumber(0.6, 1.6), 0.15
				elseif roll < 0.4 then
					key, scale, tilt = "ObsidianMonolith", rng:NextNumber(1, 2.2), 0.2
				end
			elseif dist(x, z, GRAVES) < 400 then
				if roll < 0.38 then
					key, scale, tilt = "SwordDebris", rng:NextNumber(1, 2), 0.7
				elseif roll < 0.48 then
					key, scale = "SkullPile", rng:NextNumber(1, 2)
				elseif roll < 0.53 then
					key, scale = "RunePillar", rng:NextNumber(0.8, 1.3)
				end
			elseif dist(x, z, BONEFIELD) < 480 then
				if roll < 0.32 then
					key, scale, tilt = "SkullPile", rng:NextNumber(0.9, 2.4), 0.8
				elseif roll < 0.36 then
					key, scale = "DemonSkull", rng:NextNumber(0.25, 0.5)
				elseif roll < 0.42 then
					key, scale = "CharredTree", rng:NextNumber(0.7, 1.2)
				end
			else
				if roll < 0.07 then
					key, scale = "CharredTree", rng:NextNumber(0.7, 1.4)
				elseif roll < 0.12 then
					key, scale, tilt = "SkullPile", rng:NextNumber(0.8, 1.8), 0.8
				elseif roll < 0.15 then
					key, scale, tilt = "HellSpire", rng:NextNumber(0.5, 1.2), 0.1
				elseif roll < 0.17 then
					key, scale, tilt = "SwordDebris", rng:NextNumber(0.9, 1.5), 0.7
				elseif roll < 0.185 then
					key, scale = "ObsidianMonolith", rng:NextNumber(0.8, 1.6)
				end
			end
			if key and not blocked(x, z, if scale > 2 then 24 else 0) then
				if Kit.place(key, x + O.X, z + O.Z, { scale = scale, yaw = rng:NextNumber(0, 6.28), tilt = tilt }, props) then
					placed += 1
				end
				batch += 1
				if batch >= 60 then
					batch = 0
					task.wait()
				end
			end
		end
	end
	root:SetAttribute("PropCount", placed)

	setStage("Inferno:Dominios")
	M.buildGate(region, structures)
	M.buildSkullArena(region, structures)
	M.buildPinnacle(region, structures)
	M.buildCitadel(region, structures, stairPath)
	root:SetAttribute("Biome", "Inferno")
	return root
end

local function rng01(i)
	return (math.noise(i * 1.37, 0.5, 9.1) + 1) * 0.5
end

local function soulBrazier(x, z, parent, y, scale)
	local mp = Kit.place("SoulBrazier", x, z, { y = y, scale = scale or 1.3, yaw = math.random() * 6.28 }, parent)
	if mp then
		Kit.fire(mp, Vector3.new(0, mp.Size.Y * 0.48, 0), (scale or 1.3) * 0.9, SOUL, 20)
		mp:SetAttribute("AmbientFire", true)
	end
	return mp
end

function M.buildGate(region, parent)
	local O = region.origin
	local g = Kit.folder(parent, "Portao dos Condenados")
	local cx, cz = SPAWN.X + O.X, SPAWN.Y + O.Z
	local gy = Kit.groundAt(cx, cz) or 10
	local arch = Kit.place("BoneArch", cx, cz - 70, { scale = 1.6 }, g)
	local _ = arch
	for i = 0, 5 do
		local a = (i / 6) * math.pi * 2 + 0.5
		soulBrazier(cx + math.cos(a) * 46, cz + math.sin(a) * 46, g, nil, 1.4)
	end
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
	sp.Parent = g
	region.spawnPart = sp
	-- mundo continuo: sem portal (a volta e a pe pelo Passo do Abismo)
end

-- Dominio 1: dois cranios colossais guardam um arco negro sobre praca rachada (referencia: arena dos cranios)
function M.buildSkullArena(region, parent)
	local O = region.origin
	local f = Kit.folder(parent, "Arena dos Cranios Gemeos")
	local cx, cz = SKULLS.X + O.X, SKULLS.Y + O.Z
	local y = Kit.groundAt(cx, cz) or 0
	for side = -1, 1, 2 do
		local s = Kit.place("DemonSkull", cx + side * 78, cz - 92, { scale = 1.7, yaw = 0 }, f)
		if s then
			s.CFrame = CFrame.lookAt(s.Position, Vector3.new(cx, s.Position.Y, cz + 40))
			Kit.glowBillboard(s, Vector3.new(0, s.Size.Y * 0.15, -s.Size.Z * 0.3), 40, SOUL, 0.55)
		end
	end
	Kit.place("BoneArch", cx, cz - 118, { scale = 2.2 }, f)
	for i = 0, 7 do
		local a = (i / 8) * math.pi * 2
		soulBrazier(cx + math.cos(a) * 92, cz + math.sin(a) * 92, f, nil, 1.6)
	end
	for i = 0, 13 do
		local a = rng01(i) * math.pi * 2
		local r = 30 + rng01(i + 40) * 80
		Kit.place("SwordDebris", cx + math.cos(a) * r, cz + math.sin(a) * r, { scale = 1.2 + rng01(i + 9), yaw = a, tilt = 0.6 }, f)
	end
	for i = 0, 23 do
		local a = (i / 24) * math.pi * 2
		Kit.part(f, "Runa", Vector3.new(5, 0.3, 0.9), CFrame.new(cx, y + 0.15, cz) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, 36), SOUL, Enum.Material.Neon, { CanCollide = false, CastShadow = false })
	end
end

-- Dominio 2: mesa alta com pilar de luz rubra (cristal) visivel de todo o reino
function M.buildPinnacle(region, parent)
	local O = region.origin
	local f = Kit.folder(parent, "Pinaculo da Chama Rubra")
	local cx, cz = PINNACLE.X + O.X, PINNACLE.Y + O.Z
	local y = Kit.groundAt(cx, cz) or 70
	local crystal = Kit.place("ObsidianCluster", cx, cz - 60, { scale = 2.4, tint = Color3.fromRGB(255, 120, 120) }, f)
	local beamBase = Vector3.new(cx, y + 20, cz - 60)
	local beam = Kit.part(f, "PilarDeLuz", Vector3.new(7, 420, 7), CFrame.new(beamBase + Vector3.new(0, 210, 0)), Color3.fromRGB(255, 60, 40), Enum.Material.Neon, { CanCollide = false, CastShadow = false, CanQuery = false, Transparency = 0.25 })
	Kit.glowBillboard(beam, Vector3.new(0, -180, 0), 110, Color3.fromRGB(255, 70, 40), 0.35, 6000)
	Kit.glowBillboard(beam, Vector3.new(0, 210, 0), 90, Color3.fromRGB(255, 120, 90), 0.5, 6000)
	Kit.pointLight(beam, Color3.fromRGB(255, 70, 40), 60, 2.5, false)
	local _ = crystal
	-- ruinas em circulo e escada ate o topo
	for i = 0, 9 do
		local a = (i / 10) * math.pi * 2
		Kit.place("RunePillar", cx + math.cos(a) * 96, cz + math.sin(a) * 96, { scale = 1.3, yaw = a }, f)
		if i % 2 == 0 then
			soulBrazier(cx + math.cos(a + 0.3) * 80, cz + math.sin(a + 0.3) * 80, f, nil, 1.5)
		end
	end
	-- rampa espiral de pedra para subir a mesa (lado sul)
	local baseY = Kit.groundAt(cx, cz + 200) or 6
	local steps = 26
	for i = 0, steps - 1 do
		local t = i / steps
		local a = math.rad(90) + t * math.rad(150)
		local r = 128
		local px, pz = cx + math.cos(a) * r, cz + math.sin(a) * r
		local py = Kit.lerp(baseY, y, t)
		Kit.part(f, "Degrau", Vector3.new(18, 3, 16), CFrame.new(px, py - 0.5, pz) * CFrame.Angles(0, -a, 0), Color3.fromRGB(52, 40, 44), Enum.Material.Cobblestone)
	end
end

-- Boss final: cidadela gotica sobre plato em degraus, estatuas aladas, altar ritual e catedral ao fundo
function M.buildCitadel(region, parent, stairPath)
	local O = region.origin
	local f = Kit.folder(parent, "Cidadela de Malakar")
	local cx, cz = CITADEL.X + O.X, CITADEL.Y + O.Z
	local y = CIT_Y
	-- catedral colossal ao fundo (silhueta que domina o horizonte desde a chegada)
	local cathedral = Kit.place("HellCathedral", cx, cz - 110, { y = y - 2, scale = 2.6 }, f)
	if cathedral then
		-- vitrais incandescentes e luz rasante na fachada: a catedral le como silhueta viva, nao bloco escuro
		for i, off in ipairs({ Vector3.new(0, 0.05, 0.42), Vector3.new(-0.22, -0.12, 0.4), Vector3.new(0.22, -0.12, 0.4), Vector3.new(0, 0.28, 0.38) }) do
			Kit.glowBillboard(cathedral, cathedral.Size * off, if i == 1 then 26 else 16, Color3.fromRGB(255, 50, 40), 0.35, 5000)
		end
		local wash = Kit.part(f, "LuzDaFachada", Vector3.new(1, 1, 1), CFrame.new(cx, y + 40, cz - 40), Color3.new(), Enum.Material.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false })
		local spot = Instance.new("SpotLight")
		spot.Face = Enum.NormalId.Front
		spot.Angle = 70
		spot.Range = 120
		spot.Brightness = 3
		spot.Color = Color3.fromRGB(255, 70, 60)
		spot.Parent = wash
	end
	for side = -1, 1, 2 do
		Kit.place("HellCathedral", cx + side * 112, cz - 60, { y = y - 2, scale = 1.5, yaw = side * 0.4 }, f)
		local st = Kit.place("DemonStatue", cx + side * 34, cz + 24, { y = y, scale = 1.5 }, f)
		if st then
			st.CFrame = CFrame.lookAt(st.Position, Vector3.new(cx + side * 34, st.Position.Y, cz + 300))
			Kit.glowBillboard(st, Vector3.new(0, st.Size.Y * 0.32, -2), 14, Color3.fromRGB(255, 40, 30), 0.2)
			Kit.livingStatue(st, "Inferno", f)
		end
	end
	-- altar circular em degraus + runas
	for i, r in ipairs({ 30, 22, 14 }) do
		Kit.part(f, "Altar" .. i, Vector3.new(1.6, r * 2, r * 2), CFrame.new(cx, y + i * 1.5 - 0.6, cz - 6) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(40 + i * 6, 30, 36), Enum.Material.Basalt, { Shape = Enum.PartType.Cylinder })
	end
	for ring, rr in ipairs({ 40, 62 }) do
		local n = if ring == 1 then 24 else 36
		for i = 0, n - 1 do
			local a = (i / n) * math.pi * 2
			Kit.part(f, "Runa", Vector3.new(rr * 0.15, 0.3, 1), CFrame.new(cx, y + 0.15, cz - 6) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, rr), Color3.fromRGB(255, 40, 30), Enum.Material.Neon, { CanCollide = false, CastShadow = false })
		end
	end
	-- pocas de sangue-fogo nas laterais (como no santuario de referencia)
	for side = -1, 1, 2 do
		-- bacia escavada: superficie bem abaixo da borda, paredes em camadas, brilho vindo de baixo
		local pc = Vector3.new(cx + side * 96, 0, cz + 40)
		local rimY = Kit.groundAt(pc.X, pc.Z, y + 60) or y
		Kit.lavaBasin(pc, 29, rimY, f, { name = "PocaDeSangueFogo", damage = 40, color = BLOOD, veinColor = Color3.fromRGB(255, 150, 120), lightColor = Color3.fromRGB(255, 50, 30) })
		for k = 0, 15 do
			local a = k / 16 * math.pi * 2
			Kit.part(f, "BordaDaPoca", Vector3.new(12.2, 1.6, 3), CFrame.new(pc.X, rimY + 0.5, pc.Z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, 30.5), Color3.fromRGB(40, 28, 34), Enum.Material.Basalt)
		end
	end
	-- braseiros de alma ao longo da escadaria e em anel
	local nextMark = 0
	for _, s in ipairs(stairPath.samples) do
		if s.dist >= nextMark then
			nextMark += 48
			for side = -1, 1, 2 do
				soulBrazier(s.x + O.X + side * 19, s.z + O.Z, f, s.y, 1.5)
			end
		end
	end
	for i = 0, 11 do
		local a = (i / 12) * math.pi * 2
		if math.abs(math.sin(a) - 1) > 0.15 then
			soulBrazier(cx + math.cos(a) * (CIT_R - 14), cz + math.sin(a) * (CIT_R - 14), f, y, 1.8)
		end
	end
	local glow = Kit.part(f, "BrilhoDoAltar", Vector3.new(1, 1, 1), CFrame.new(cx, y + 26, cz - 6), Color3.new(), Enum.Material.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false })
	Kit.pointLight(glow, Color3.fromRGB(255, 40, 40), 70, 2.2, false)
	Kit.glowBillboard(glow, Vector3.zero, 160, Color3.fromRGB(255, 40, 40), 0.55, 6000)
end

return M
