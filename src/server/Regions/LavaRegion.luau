-- V42 | Mundo II — Terras de Ignivar (regiao vulcanica de mundo aberto, ~4400 x 4400 studs).
-- Progressao sul -> norte: Acampamento das Cinzas (chegada) -> planicies de fendas -> bosque carbonizado /
-- campo de obsidiana / canion dos rios de magma -> dominios dos mini chefes (Fortaleza da Ponte Acorrentada
-- e Caldeirao Abissal) -> Vulcao de Ignivar, com estrada em espiral ate o Trono da Cratera (Boss Final).
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(script.Parent:WaitForChild("RegionKit"))
local WorldRegions = require(ReplicatedStorage:WaitForChild("WorldRegions"))

local M = {}

local MAT = {
	ash = Enum.Material.Mud,
	cliff = Enum.Material.Basalt,
	road = Enum.Material.Asphalt,
	crack = Enum.Material.CrackedLava,
	sulfur = Enum.Material.Sandstone,
	paved = Enum.Material.Pavement,
	scree = Enum.Material.Limestone,
}

-- Pontos-chave (coordenadas locais)
local SPAWN = Vector2.new(0, 1760)
local VOLC = Vector2.new(0, -900)
local FORT = Vector2.new(-1150, -150)
local FORT_APPROACH = Vector2.new(-1150, 170)
local CAUL = Vector2.new(1100, -250)
local CANYON = Vector2.new(900, 600)
local FOREST = Vector2.new(-900, 640)
local OBSIDIAN = Vector2.new(-20, 400)
local SULFUR = Vector2.new(560, 980)

local V_R, V_RIM, V_H = 1000, 205, 800
local CRATER_FLOOR, LAKE_Y, ARENA_Y, ARENA_R = 717.5, 722, 730, 62
local FORT_Y, GORGE_BED, GORGE_LAVA = 64, -30, -24
local CAUL_RIM, CAUL_SHELF, CAUL_LAVA = 46, -22, -30

local SPIRAL_TURNS = 1.2
local SPIRAL_START_R, SPIRAL_END_R = 900, 212

local function dist(ax, az, b)
	local dx, dz = ax - b.X, az - b.Y
	return math.sqrt(dx * dx + dz * dz)
end

local function coneHeight(d, ang)
	if d >= V_R then
		return 0
	end
	local t = math.clamp((d - V_RIM) / (V_R - V_RIM), 0, 1)
	-- perfil estratovulcao: base larga e suave, topo ingreme (silhueta forte a distancia)
	local h = V_H * (1 - t) ^ 1.85
	-- borda da cratera irregular (dentes de rocha e brechas)
	-- (ruido em cos/sin do angulo: sem costura no lado oeste)
	local ca, sa = math.cos(ang), math.sin(ang)
	local lip = (1 - Kit.smoothstep(0, 0.07, t)) * (math.noise(ca * 2.2, sa * 2.2, 8.2) * 34 + Kit.ridge(ca * 5.5, sa * 5.5, 2.2) ^ 2 * 26)
	-- esporoes radiais afiados (cristas de lava solidificada) + ravinas entre eles
	local spur = (Kit.ridge(ca * 6.4, sa * 6.4, 4.4 + d / 420) ^ 2.2 - 0.35) * 70 * math.sin(math.pi * math.min(1, t * 1.15))
	local gully = math.noise(ca * 3.8, sa * 3.8, 3.7 + d / 120) * 22 * math.sin(math.pi * t)
	return h + lip + spur * (1 - t * 0.6) + gully * (1 - t)
end

local function spiralAt(t)
	local ang = math.pi * 0.5 + t * SPIRAL_TURNS * math.pi * 2
	local r = SPIRAL_START_R + (SPIRAL_END_R - SPIRAL_START_R) * t
	return VOLC.X + math.cos(ang) * r, VOLC.Y + math.sin(ang) * r, ang, r
end

-- Caminhos (estradas e rios) declarados em coordenadas locais
local ROADS = {
	{ name = "Estrada Principal", hw = 11, pts = { { 0, 1690 }, { 30, 1500 }, { -20, 1250 }, { 40, 1000 }, { 10, 760 }, { -20, 560 }, { 10, 300 }, { 4, 120 }, { 0, 0 } } },
	{ name = "Trilha do Poente", hw = 9, pts = { { -20, 1250 }, { -300, 1120 }, { -620, 960 }, { -860, 760 }, { -1000, 520 }, { -1100, 330 }, { -1150, 190 } } },
	{ name = "Trilha do Canion", hw = 9, pts = { { 40, 1000 }, { 330, 900 }, { 600, 760 }, { 760, 520 }, { 900, 330 }, { 1050, 180 }, { 1100, 92 } } },
	{ name = "Ramal das Sentinelas Oeste", hw = 7, pts = { { 10, 300 }, { -300, -110 }, { -430, -250 } } },
	{ name = "Ramal das Sentinelas Leste", hw = 7, pts = { { 10, 300 }, { 300, -100 }, { 440, -280 } } },
	{ name = "Ramal da Sulfatara", hw = 6, pts = { { 30, 1500 }, { 300, 1280 }, { 380, 1300 }, { 560, 980 } } },
	-- mundo continuo: desce da Floresta Sakura pelo passo nas montanhas ate o acampamento
	{ name = "Passo das Cinzas Rosadas", hw = 10, corridor = true, pts = { { 200, 2198 }, { 200, 2090 }, { 150, 1930 }, { 60, 1810 }, { 0, 1690 } } },
	-- contorna o vulcao pelo oeste e sobe ao Passo do Abismo (fronteira com o Abismo de Malakar)
	{ name = "Estrada do Abismo", hw = 10, corridor = true, pts = { { -430, -250 }, { -760, -470 }, { -1000, -760 }, { -1250, -1250 }, { -1080, -1750 }, { -760, -2080 }, { -700, -2198 } } },
}

local RIVERS = {
	{ name = "Rio de Magma do Poente", hw = 13, bank = 12, depth = 14, pts = { { -430, -1060 }, { -560, -820 }, { -700, -560 }, { -830, -300 }, { -930, -80 }, { -980, -20 } } },
	{ name = "Rio de Magma do Canion", hw = 16, bank = 14, depth = 14, pts = { { 430, -950 }, { 560, -640 }, { 640, -380 }, { 760, 150 }, { 860, 560 }, { 1010, 980 }, { 1320, 1450 }, { 1720, 1900 }, { 2150, 2150 } } },
	{ name = "Fenda Rubra", hw = 5, bank = 7, depth = 12, damage = 14, pts = { { -170, 1540 }, { -300, 1400 }, { -430, 1260 }, { -700, 1150 }, { -980, 1080 } } },
	{ name = "Fenda da Sulfatara", hw = 4, bank = 6, depth = 12, damage = 14, pts = { { 700, 1180 }, { 600, 1060 }, { 470, 900 }, { 300, 820 } } },
	-- v45: veio estreito que corta a borda oeste do Bosque Carbonizado e morre no Poco do Veio (le-se de longe a noite)
	{ name = "Veio das Brasas", hw = 5, bank = 8, depth = 11, damage = 14, pts = { { -1200, 920 }, { -1110, 820 }, { -1020, 730 }, { -1000, 640 }, { -1040, 560 }, { -1180, 500 }, { -1300, 470 } } },
	-- v45: afluente que desce da escarpa leste e alimenta o Rio do Canion (cria a cascata vista do Mirante)
	{ name = "Afluente da Escarpa", hw = 7, bank = 9, depth = 12, damage = 16, pts = { { 1520, 430 }, { 1400, 470 }, { 1270, 500 }, { 1150, 540 }, { 1030, 580 }, { 905, 610 } } },
}

-- v45: pocos de magma em pontos com motivo (fim do veio; borda do campo de obsidiana) — nada espalhado ao acaso
local BASINS = {
	{ name = "PocoDoVeio", at = Vector2.new(-1320, 465), r = 22 },
	{ name = "OlhoDeObsidiana", at = Vector2.new(-190, 470), r = 17 },
	-- v46: pocos de lava nos vazios entre os grupos (marcos visuais e perigo a contornar, longe do spawn e das trilhas)
	{ name = "PocoDasCinzas", at = Vector2.new(-560, 1210), r = 18 },
	{ name = "PocoDoMirante", at = Vector2.new(190, 1140), r = 15 },
	{ name = "PocoDaEscoria", at = Vector2.new(-170, 640), r = 19 },
	{ name = "PocoDoCanionLeste", at = Vector2.new(740, 430), r = 22 },
	{ name = "PocoDoSopeOeste", at = Vector2.new(-760, 160), r = 20 },
	{ name = "PocoDoSopeLeste", at = Vector2.new(760, 120), r = 20 },
	{ name = "OlhoDoVulcao", at = Vector2.new(-240, 90), r = 16 },
}

-- Corridas de lava nas encostas: nascem na borda da cratera e descem pelas ravinas
-- (duas delas alimentam os grandes rios de magma; a do sul e visivel desde o acampamento)
do
	local flows = {
		{ deg = 200, toR = 452, name = "Corrida do Poente" },
		{ deg = 353, toR = 428, name = "Corrida do Canion" },
		{ deg = 96, toR = 900, name = "Corrida do Sul" },
		{ deg = 212, toR = 900, name = "Corrida Noroeste" },
		{ deg = 283, toR = 900, name = "Corrida Norte" },
		{ deg = 335, toR = 900, name = "Corrida Nordeste" },
	}
	for i, f in ipairs(flows) do
		local pts = {}
		local steps = 9
		for s = 0, steps do
			local t = s / steps
			local r = (V_RIM + 14) + (f.toR - V_RIM - 14) * t
			local wob = math.noise(i * 3.7, t * 2.6, 1.9) * math.rad(9) * t
			local a = math.rad(f.deg) + wob
			table.insert(pts, { VOLC.X + math.cos(a) * r, VOLC.Y + math.sin(a) * r })
		end
		table.insert(RIVERS, { name = f.name, hw = 10, bank = 10, depth = 12, pts = pts, flank = true })
	end
end

-- Desfiladeiro de lava que protege a fortaleza (leito absoluto)
local GORGE = { { -960, -20 }, { -1050, 25 }, { -1150, 45 }, { -1300, 50 }, { -1480, 62 }, { -1750, 90 }, { -2000, 130 }, { -2250, 170 } }
local GORGE_HW, GORGE_BANK = 36, 8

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

	terrain:SetMaterialColor(MAT.ash, Color3.fromRGB(62, 52, 50))
	terrain:SetMaterialColor(MAT.cliff, Color3.fromRGB(50, 46, 52))
	terrain:SetMaterialColor(MAT.road, Color3.fromRGB(58, 50, 48))
	terrain:SetMaterialColor(MAT.crack, Color3.fromRGB(76, 46, 40))
	terrain:SetMaterialColor(MAT.sulfur, Color3.fromRGB(168, 142, 70))
	terrain:SetMaterialColor(MAT.paved, Color3.fromRGB(70, 60, 62))
	terrain:SetMaterialColor(MAT.scree, Color3.fromRGB(88, 74, 70))

	---------------------------------------------------------------------
	-- 0) Mundo continuo: borda norte da Floresta Sakura (amostrada do terreno real) e passos
	---------------------------------------------------------------------
	local sakuraEdgeZ = O.Z + region.half + 3 -- ultima fileira de voxels da floresta
	local sakuraEdge = {}
	for i = 0, 200 do
		sakuraEdge[i] = Kit.groundAt(-800 + i * 8, sakuraEdgeZ, 300) or 40
	end
	local function sakuraEdgeAt(x)
		local f = math.clamp((x + 800) / 8, 0, 199.999)
		local i = math.floor(f)
		return Kit.lerp(sakuraEdge[i], sakuraEdge[i + 1], f - i)
	end
	local exitL = WorldRegions.SAKURA_EXIT - O
	local exitY = sakuraEdgeAt(exitL.X)
	-- vale do passo sul (coordenadas locais): da trilha da floresta ao plato do acampamento
	local southPass = {
		hw = 22,
		wall = 120,
		pts = { { exitL.X, region.half + 4, exitY }, { exitL.X, 2090, exitY + 3 }, { exitL.X - 50, 1930, exitY + 11 }, { 60, 1810, 18 } },
	}
	-- passos compartilhados (mundo -> local)
	local sharedPasses = {}
	for _, p in ipairs(WorldRegions.PASSES) do
		local pts = {}
		for _, q in ipairs(p.pts) do
			table.insert(pts, { q[1] - O.X, q[2] - O.Z, q[3] })
		end
		table.insert(sharedPasses, { hw = p.hw, wall = p.wall, pts = pts })
	end
	local corridors = { southPass, table.unpack(sharedPasses) }

	---------------------------------------------------------------------
	-- 1) Campo de altura natural (sem estradas/rios)
	---------------------------------------------------------------------
	local function natural(x, z)
		-- planicie ondulada de cinzas
		local h = 6 + 11 * Kit.fbm(x / 430, z / 430, 3, 11) + 4 * Kit.fbm(x / 110, z / 110, 2, 21)
		-- campo de obsidiana: cristas serrilhadas baixas
		local dObs = dist(x, z, OBSIDIAN)
		if dObs < 360 then
			h += (Kit.ridge(x / 46, z / 46, 5.5) ^ 3) * 9 * (1 - Kit.smoothstep(220, 360, dObs))
		end
		-- canion: mesas em degraus (camadas de basalto como nos penhascos de referencia)
		local dCan = dist(x, z, CANYON)
		if dCan < 640 then
			local m = Kit.fbm(x / 250, z / 250, 2, 41)
			local raw = math.clamp((m + 0.05) * 230, 0, 96)
			local step = 22
			local base = math.floor(raw / step) * step
			local frac = (raw - base) / step
			local terr = base + Kit.smoothstep(0.62, 1, frac) * step
			h = math.max(h, Kit.lerp(h, 8 + terr, 1 - Kit.smoothstep(470, 640, dCan)))
		end
		-- montanhas da borda: moldura de horizonte, impede sair do mapa
		local e = math.max(math.abs(x), math.abs(z))
		if e > 1560 then
			local rim = Kit.smoothstep(1560, 2120, e)
			local crest = 170 + 120 * Kit.ridge(x / 300, z / 300, 9.1) + 40 * Kit.fbm(x / 90, z / 90, 2, 3)
			-- divisa norte (Abismo de Malakar): a mesma cordilheira dos dois lados
			local wN = 1 - Kit.smoothstep(20, 380, z + region.half)
			if wN > 0 then
				crest = Kit.lerp(crest, Kit.sharedRim(x + O.X, z + O.Z), wN)
			end
			h = math.max(h, rim * crest)
		end
		-- vales dos passos (mundo continuo)
		for _, c in ipairs(corridors) do
			h = Kit.carveCorridor(h, c, x, z)
		end
		-- divisa sul: o relevo termina exatamente no perfil real da Floresta Sakura (sem degrau)
		local wS = Kit.smoothstep(1960, region.half - 4, z) * (1 - Kit.smoothstep(790, 900, math.abs(x)))
		if wS > 0 then
			h = Kit.lerp(h, sakuraEdgeAt(x), wS)
		end
		-- vulcao
		local dV = dist(x, z, VOLC)
		if dV < V_R then
			local ang = math.atan2(z - VOLC.Y, x - VOLC.X)
			if dV >= V_RIM then
				local c = coneHeight(dV, ang)
				local k = Kit.smoothstep(V_R, V_R - 220, dV)
				h = math.max(h, Kit.lerp(h, c, k))
			else
				h = V_H - (V_H - CRATER_FLOOR) * Kit.smoothstep(V_RIM, V_RIM - 58, dV)
			end
		end
		-- fortaleza: mesa com penhascos
		local dF = dist(x, z, FORT)
		if dF < 200 then
			h = math.max(h, FORT_Y - 74 * Kit.smoothstep(128 + 10 * math.noise(x / 40, z / 40, 6), 152, dF))
		end
		local dA = dist(x, z, FORT_APPROACH)
		if dA < 170 then
			h = math.max(h, FORT_Y - 4 - 66 * Kit.smoothstep(96 + 12 * math.noise(x / 36, z / 36, 7), 128, dA))
		end
		-- caldeirao: anel de cratera
		local dC = dist(x, z, CAUL)
		if dC < 340 then
			if dC >= 255 then
				h = math.max(h, CAUL_RIM * (1 - Kit.smoothstep(262, 335, dC)) + h * Kit.smoothstep(262, 335, dC))
			else
				local rimTop = CAUL_RIM + 6 * math.noise(x / 30, z / 30, 1.3)
				h = Kit.lerp(CAUL_SHELF, rimTop, Kit.smoothstep(226, 252, dC))
				if dC < 204 then
					h = CAUL_LAVA - Kit.LAVA_SINK
				end
				if dC < 58 then
					h = CAUL_SHELF + 2
				end
			end
		end
		-- acampamento: plato acolhedor de chegada
		local dS = dist(x, z, SPAWN)
		if dS < 230 then
			h = Kit.lerp(18, h, Kit.smoothstep(120, 220, dS))
		end
		return h
	end

	---------------------------------------------------------------------
	-- 2) Estradas e rios com perfis suavizados
	---------------------------------------------------------------------
	setStage("Lava:Caminhos")
	local roads = Kit.newPathSet()
	for _, r in ipairs(ROADS) do
		local path = Kit.addPath(roads, vecs(r.pts), { hw = r.hw, name = r.name })
		for _, s in ipairs(path.samples) do
			s.raw = natural(s.x, s.z)
		end
		local n = #path.samples
		for i, s in ipairs(path.samples) do
			local acc, w = 0, 0
			for j = math.max(1, i - 12), math.min(n, i + 12) do
				local wt = 1 - math.abs(j - i) / 13
				acc += path.samples[j].raw * wt
				w += wt
			end
			s.y = acc / w + 0.6
		end
		-- dentro de um passo a estrada segue exatamente o piso do vale (emenda perfeita na divisa)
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

	-- espiral do vulcao (amostrada a cada ~8 studs)
	local spiralPts = {}
	local steps = 520
	for i = 0, steps do
		local x, z = spiralAt(i / steps)
		table.insert(spiralPts, Vector3.new(x, 0, z))
	end
	local spiralPath = Kit.addPath(roads, spiralPts, { hw = 12, name = "Estrada Espiral de Ignivar", spiral = true }, 8)
	for _, s in ipairs(spiralPath.samples) do
		local dV = dist(s.x, s.z, VOLC)
		s.y = V_H * (1 - math.clamp((dV - V_RIM) / (V_R - V_RIM), 0, 1)) ^ 1.85 - 1.5
	end
	-- garante subida monotona e emenda suave com a estrada principal
	for i = 2, #spiralPath.samples do
		local a, b = spiralPath.samples[i - 1], spiralPath.samples[i]
		if b.y < a.y then
			b.y = a.y
		end
	end
	local endX, endZ, endAng = spiralAt(1)
	local rampDir = Vector2.new(VOLC.X - endX, VOLC.Y - endZ).Unit
	local rampStart = Vector2.new(endX, endZ)
	-- a rampa termina na borda da arena, do lado de quem chega
	local rampEnd = Vector2.new(VOLC.X - rampDir.X * (ARENA_R - 6), VOLC.Y - rampDir.Y * (ARENA_R - 6))
	local _ = endAng
	local spiralTopY = spiralPath.samples[#spiralPath.samples].y
	local rampPath = Kit.addPath(roads, { Vector3.new(rampStart.X, 0, rampStart.Y), Vector3.new(rampEnd.X, 0, rampEnd.Y) }, { hw = 11, name = "Rampa da Cratera", ramp = true }, 6)
	for _, s in ipairs(rampPath.samples) do
		local t = s.dist / rampPath.length
		s.y = Kit.lerp(spiralTopY, ARENA_Y, Kit.smoothstep(0, 1, t))
	end

	-- acessos dos dominios
	local caulRamp = Kit.addPath(roads, { Vector3.new(CAUL.X, 0, CAUL.Y + 345), Vector3.new(CAUL.X, 0, CAUL.Y + 226) }, { hw = 12, name = "Rampa do Caldeirao", ramp = true }, 6)
	local caulOuterY = natural(CAUL.X, CAUL.Y + 350)
	for _, s in ipairs(caulRamp.samples) do
		local t = s.dist / caulRamp.length
		s.y = Kit.lerp(caulOuterY, CAUL_SHELF + 0.5, t)
	end
	local caulCause = Kit.addPath(roads, { Vector3.new(CAUL.X, 0, CAUL.Y + 226), Vector3.new(CAUL.X, 0, CAUL.Y + 54) }, { hw = 10, name = "Passadico do Caldeirao", ramp = true }, 6)
	for _, s in ipairs(caulCause.samples) do
		s.y = CAUL_SHELF + 1
	end

	local rivers = Kit.newPathSet()
	local riverPaths = {}
	for _, r in ipairs(RIVERS) do
		local path = Kit.addPath(rivers, vecs(r.pts), { hw = r.hw, bank = r.bank, depth = r.depth, name = r.name, damage = r.damage })
		local n = #path.samples
		for _, s in ipairs(path.samples) do
			s.raw = natural(s.x, s.z)
		end
		for i, s in ipairs(path.samples) do
			local acc, w = 0, 0
			for j = math.max(1, i - 6), math.min(n, i + 6) do
				acc += path.samples[j].raw
				w += 1
			end
			s.rim = acc / w
			s.y = s.rim - r.depth
		end
		for i = 2, n do
			local a, b = path.samples[i - 1], path.samples[i]
			if b.y > a.y - 0.05 then
				b.y = a.y - 0.05
			end
		end
		table.insert(riverPaths, path)
	end
	local gorgePath = Kit.addPath(rivers, vecs(GORGE), { hw = GORGE_HW, bank = GORGE_BANK, gorge = true, name = "Desfiladeiro Acorrentado" })
	for _, s in ipairs(gorgePath.samples) do
		s.y = GORGE_BED
	end

	---------------------------------------------------------------------
	-- 3) Altura final + material por coluna
	---------------------------------------------------------------------
	local function final(wx, wz)
		local x, z = wx - O.X, wz - O.Z
		local h = natural(x, z)
		local dV = dist(x, z, VOLC)
		local mat, steep = MAT.ash, MAT.cliff

		-- variacao de material base
		local crackN = Kit.fbm(x / 70, z / 70, 2, 51)
		-- fissuras em veios ramificados (nada de manchas repetidas espalhadas pelo chao)
		local wx3, wz3 = x + 90 * Kit.fbm(x / 300, z / 300, 2, 57), z + 90 * Kit.fbm(x / 300 + 9, z / 300, 2, 58)
		local vein = math.max(Kit.ridge(wx3 / 260, wz3 / 260, 51), Kit.ridge(wx3 / 120 + 3, wz3 / 120, 52) - 0.02)
		local veinOn = vein > 0.975 and Kit.fbm(x / 520, z / 520, 2, 59) > -0.15
		if veinOn and dV > V_RIM then
			mat = MAT.crack
		elseif Kit.fbm(x / 160, z / 160, 2, 61) > 0.3 then
			mat = MAT.scree
		end
		if dist(x, z, SULFUR) < 210 and Kit.fbm(x / 40, z / 40, 2, 71) > -0.1 then
			mat = MAT.sulfur
		end
		if dV < V_R then
			if h > 380 then
				mat = if crackN > 0.05 then MAT.crack else MAT.cliff
			elseif h > 120 then
				mat = if crackN > 0.18 then MAT.crack else MAT.scree
			end
		end
		if math.max(math.abs(x), math.abs(z)) > 1700 and h > 60 then
			mat = MAT.cliff
		end

		-- estradas (achatam o relevo numa plataforma suave)
		local s, d = Kit.nearest(roads, x, z)
		if s then
			local hw = s.path.data.hw
			if d < hw + 14 then
				local k = Kit.smoothstep(hw, hw + 14, d)
				h = Kit.lerp(s.y, h, k)
				if d < hw - 1 + 2 * math.noise(x / 9, z / 9, 2) then
					mat = if s.path.data.ramp then MAT.paved else MAT.road
					steep = nil
				end
			end
		end

		-- rios e desfiladeiro (prioridade maxima: cortam tudo)
		local rs, rd = Kit.nearest(rivers, x, z)
		if rs then
			local data = rs.path.data
			local reach = data.hw + data.bank
			if rd < reach then
				local k = Kit.smoothstep(data.hw * 0.55, reach, rd)
				local bed = rs.y
				if data.gorge then
					-- paredes quase verticais
					k = Kit.smoothstep(data.hw - 2, reach, rd)
					h = Kit.lerp(bed, math.max(h, bed), k ^ 0.35)
				else
					h = Kit.lavaChannelHeight(h, bed, rs.rim or (bed + data.depth), rd, data.hw, data.bank)
				end
				if rd < data.hw + 6 then
					mat = MAT.crack
				end
			end
		end

		-- crater: arena e lago
		if dV < V_RIM - 40 then
			mat = MAT.cliff
			if dV < ARENA_R + 8 then
				h = math.max(h, Kit.lerp(ARENA_Y, CRATER_FLOOR, Kit.smoothstep(ARENA_R, ARENA_R + 8, dV)))
				if dV < ARENA_R then
					mat = MAT.paved
					steep = nil
				end
			end
		end
		-- caldeirao: plataforma central
		local dC = dist(x, z, CAUL)
		if dC < 62 then
			h = math.max(h, CAUL_SHELF + 2)
			mat = MAT.paved
			steep = nil
		elseif dC < 255 and dC > 204 then
			if h < CAUL_SHELF + 3 then
				mat = MAT.scree
			end
		end
		-- fortaleza: patio pavimentado
		if dist(x, z, FORT) < 120 then
			mat = MAT.paved
			steep = nil
		end
		if dist(x, z, SPAWN) < 118 then
			mat = if math.noise(x / 14, z / 14, 8) > 0.15 then MAT.paved else MAT.ash
			steep = nil
		end
		return h, mat, steep
	end

	setStage("Lava:Terreno")
	local minX, minZ = O.X - region.half, O.Z - region.half
	local maxX, maxZ = O.X + region.half, O.Z + region.half
	terrain:FillBlock(CFrame.new(O.X, -60, O.Z), Vector3.new(region.half * 2, 40, region.half * 2), MAT.cliff)
	Kit.writeTerrain(minX, minZ, maxX, maxZ, -40, final, 256, function(p)
		root:SetAttribute("TerrainProgress", math.floor(p * 100))
	end)

	---------------------------------------------------------------------
	-- 4) Lava: rios, desfiladeiro, lagos
	---------------------------------------------------------------------
	setStage("Lava:Magma")
	local lavaFolder = Kit.folder(root, "Lava")
	local function worldSamples(path, yOffset, every)
		local out = {}
		for i = 1, #path.samples, every or 1 do
			local s = path.samples[i]
			table.insert(out, { x = s.x + O.X, z = s.z + O.Z, y = s.y + yOffset })
		end
		local last = path.samples[#path.samples]
		table.insert(out, { x = last.x + O.X, z = last.z + O.Z, y = last.y + yOffset })
		return out
	end
	for _, path in ipairs(riverPaths) do
		local seg = Kit.folder(lavaFolder, path.data.name)
		Kit.lavaChannel(worldSamples(path, Kit.LAVA_SINK, 1), path.data.hw, seg, 3, { damage = path.data.damage, flow = if path.data.flank then 3.4 else 2.4 })
		if path.data.flank then
			-- halos espacados: as corridas desenham riscos incandescentes no vulcao vistos de longe
			local nLava = 0
			for _, p in ipairs(seg:GetChildren()) do
				if p.Name ~= "Lava" then continue end
				nLava += 1
				if nLava % 5 == 0 then
					Kit.glowBillboard(p, Vector3.new(0, 4, 0), 58, Color3.fromRGB(255, 110, 36), 0.5, 5000)
				end
			end
		end
	end
	local gorgeFolder = Kit.folder(lavaFolder, "Desfiladeiro")
	Kit.lavaRiver(worldSamples(gorgePath, GORGE_LAVA - GORGE_BED, 1), GORGE_HW * 1.8, gorgeFolder, 4)
	-- cascata de lava onde o rio do poente despenca no desfiladeiro
	do
		local last = riverPaths[1].samples[#riverPaths[1].samples]
		local topY = last.y + Kit.LAVA_SINK
		local fallH = topY - GORGE_LAVA
		if fallH > 4 then
			local fall = Kit.lavaSlab(
				CFrame.new(last.x + O.X - 14, GORGE_LAVA + fallH * 0.5, last.z + O.Z) * CFrame.Angles(0, 0, math.rad(90)),
				Vector3.new(fallH, 3, 24),
				gorgeFolder,
				{ flow = 9 }
			)
			fall.Name = "CascataDeLava"
		end
	end

	-- lago da cratera e lago do caldeirao (cilindros deitados, sem colisao: o jogador afunda ate o leito)
	local function lakeDisc(name, center, topY, diameter, color, damage)
		local thick = Kit.LAVA_SINK + 1
		local p = Kit.lavaSlab(CFrame.new(center.X, topY - thick * 0.5, center.Z) * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(thick, diameter, diameter), lavaFolder, { face = Enum.NormalId.Right, tile = 54, flow = 1.2, damage = damage, color = color })
		p.Shape = Enum.PartType.Cylinder
		p.Name = name
		return p
	end
	lakeDisc("LagoDaCratera", Vector3.new(O.X + VOLC.X, 0, O.Z + VOLC.Y), LAKE_Y, 300, Color3.fromRGB(255, 96, 20), 34)
	lakeDisc("LagoDoCaldeirao", Vector3.new(O.X + CAUL.X, 0, O.Z + CAUL.Y), CAUL_LAVA, 420, Color3.fromRGB(255, 84, 16), 30)
	for _, b in ipairs(BASINS) do
		local rimY = natural(b.at.X, b.at.Y) + O.Y
		local lava = Kit.lavaBasin(Vector3.new(O.X + b.at.X, 0, O.Z + b.at.Y), b.r, rimY, lavaFolder, { name = b.name, damage = 22 })
		-- nucleo incandescente que pulsa (le-se como fonte viva, nao poca parada)
		Kit.glowBillboard(lava, Vector3.new(3, 0, 0), b.r * 2.6, Color3.fromRGB(255, 120, 40), 0.55, 3000)
	end

	---------------------------------------------------------------------
	-- 5) Pontes onde estradas cruzam rios
	---------------------------------------------------------------------
	setStage("Lava:Pontes")
	local structures = Kit.folder(root, "Estruturas")
	local STONE = Color3.fromRGB(58, 52, 56)
	local function stoneBridge(a, b, y, width, ya, yb)
		local pa, pb = Vector3.new(a.X, (ya or y) - 1.3, a.Y), Vector3.new(b.X, (yb or y) - 1.3, b.Y)
		local mid = (pa + pb) * 0.5
		local len = (pb - pa).Magnitude
		local cf = CFrame.lookAt(mid, pb)
		local bridge = Kit.folder(structures, "Ponte de Basalto")
		Kit.part(bridge, "Tabuleiro", Vector3.new(width, 3, len), cf, STONE, Enum.Material.Basalt)
		for side = -1, 1, 2 do
			Kit.part(bridge, "Mureta", Vector3.new(1.6, 3.2, len), cf * CFrame.new(side * (width * 0.5 - 0.8), 3, 0), Color3.fromRGB(46, 40, 44), Enum.Material.Basalt)
			for i = 0, 2 do
				local z = (i - 1) * (len * 0.45)
				local post = Kit.part(bridge, "Pilar", Vector3.new(2.6, 6, 2.6), cf * CFrame.new(side * (width * 0.5 - 0.8), 4.4, z), Color3.fromRGB(40, 36, 40), Enum.Material.Basalt)
				if i ~= 1 then
					local glow = Kit.part(bridge, "Runa", Vector3.new(2.7, 0.5, 2.7), post.CFrame * CFrame.new(0, 2.2, 0), Color3.fromRGB(255, 120, 40), Enum.Material.Neon, { CanCollide = false, CastShadow = false })
					glow.Transparency = 0.15
				end
			end
		end
		-- arco inferior
		Kit.part(bridge, "Arco", Vector3.new(width - 2, 6, len * 0.6), cf * CFrame.new(0, -4, 0), Color3.fromRGB(44, 40, 44), Enum.Material.Basalt)
	end
	-- toda amostra de rio que encosta numa estrada (inclusive a espiral) vira travessia; agrupa por 70 studs
	local crossings = {}
	for _, rp in ipairs(riverPaths) do
		for _, s in ipairs(rp.samples) do
			local q, d = Kit.nearest(roads, s.x, s.z)
			if q and d < 6 and not q.path.data.ramp then
				local dup = false
				for _, c in ipairs(crossings) do
					if (c.q.x - q.x) ^ 2 + (c.q.z - q.z) ^ 2 < 4900 then
						dup = true
						break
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
		local samples = q.path.samples
		local a0 = samples[math.max(1, q.index - 2)]
		local b0 = samples[math.min(#samples, q.index + 2)]
		local dir = Vector2.new(b0.x - a0.x, b0.z - a0.z)
		if dir.Magnitude > 0.1 then
			dir = dir.Unit
			local span = c.river.data.hw + c.river.data.bank + 8
			local a = Vector2.new(q.x, q.z) - dir * span
			local b = Vector2.new(q.x, q.z) + dir * span
			local qa = Kit.nearest(roads, a.X, a.Y, function(p) return p.path == q.path end)
			local qb = Kit.nearest(roads, b.X, b.Y, function(p) return p.path == q.path end)
			local minY = c.s.y + 9
			local ya = math.max(if qa then qa.y else q.y, minY) + 0.5
			local yb = math.max(if qb then qb.y else q.y, minY) + 0.5
			stoneBridge(Vector2.new(a.X + O.X, a.Y + O.Z), Vector2.new(b.X + O.X, b.Y + O.Z), (ya + yb) * 0.5, q.path.data.hw * 2 + 2, ya, yb)
		end
	end
	root:SetAttribute("BridgeCount", #crossings)

	---------------------------------------------------------------------
	-- 6) Malhas 3D distribuidas por bioma (jitter grid deterministico)
	---------------------------------------------------------------------
	setStage("Lava:Vegetacao")
	local props = Kit.folder(root, "Props")
	local rng = Random.new(42042)
	local reservedPts = {
		{ SPAWN, 130 }, { VOLC, V_RIM + 30 }, { FORT, 210 }, { FORT_APPROACH, 110 }, { CAUL, 345 },
	}
	for _, b in ipairs(BASINS) do
		table.insert(reservedPts, { b.at, b.r + 14 })
	end
	for _, z in ipairs(region.enemyZones) do
		table.insert(reservedPts, { Vector2.new(z.at.X, z.at.Z), z.radius + 10 })
	end
	local function blocked(x, z, margin)
		for _, r in ipairs(reservedPts) do
			if dist(x, z, r[1]) < r[2] then
				return true
			end
		end
		local _, d = Kit.nearest(roads, x, z)
		if d < 20 + (margin or 0) then
			return true
		end
		local _, rd = Kit.nearest(rivers, x, z)
		if rd < 34 + (margin or 0) then
			return true
		end
		return false
	end

	-- v44: composicao curada (antes: centenas de pecas em grade pelo mapa todo). Cada grupo existe
	-- por um motivo do lugar: bosque calcinado, campo de obsidiana, sulfatara na fenda, colunas de
	-- basalto nas margens dos rios. Fora desses lugares o terreno respira.
	local placed = 0
	local function ok(x, z)
		return not blocked(x, z, 8)
	end
	local function add(n)
		placed += n
		task.wait()
	end
	-- Floresta Calcinada: tres bosques com clareiras entre eles
	for _, g in ipairs({ { -990, 560, 6, 95 }, { -760, 780, 5, 80 }, { -1060, 840, 4, 70 } }) do
		add(Kit.cluster("CharredTree", g[1], g[2], g[3], g[4], { off = O, scaleMax = 1.6, scaleMin = 0.85 }, props, ok))
	end
	add(Kit.cluster("BasaltColumns", -880, 660, 2, 40, { off = O, scaleMax = 1.2, scaleMin = 0.8, tilt = 0.5 }, props, ok))
	-- Campo de Obsidiana (a oeste da estrada): cristal central e coroa de monolitos voltados para fora
	add(Kit.cluster("ObsidianCluster", -230, 430, 1, 0, { off = O, scaleMax = 1.7 }, props, ok))
	add(Kit.cluster("ObsidianMonolith", -230, 430, 7, 120, { off = O, hero = false, faceOut = true, scaleMax = 2.1, scaleMin = 1.1, tilt = 0.15 }, props, ok))
	-- Sulfatara: fumarolas ao longo da fenda (o vapor sai de onde a terra rachou)
	local sulf
	for _, r in ipairs(RIVERS) do
		if r.name == "Fenda da Sulfatara" then
			sulf = r.pts
		end
	end
	if sulf then
		add(Kit.alongPath("Fumarole", sulf, 70, 18, { off = O, scaleMin = 1.3, scaleMax = 2.4, tilt = 0.6 }, props, ok))
	end
	-- Colunas de basalto nas margens dos grandes rios (lava resfriada)
	for _, r in ipairs(RIVERS) do
		if r.name == "Rio de Magma do Canion" then
			add(Kit.alongPath("BasaltColumns", { r.pts[3], r.pts[4], r.pts[5], r.pts[6] }, 170, r.hw + r.bank + 10, { off = O, scaleMin = 1.1, scaleMax = 1.9, tilt = 0.4 }, props, ok))
		elseif r.name == "Rio de Magma do Poente" then
			add(Kit.alongPath("BasaltColumns", r.pts, 190, r.hw + r.bank + 10, { off = O, scaleMin = 1, scaleMax = 1.6, tilt = 0.4 }, props, ok))
		end
	end
	for _, mp in ipairs(props:GetChildren()) do
		if mp.Name == "Fumarole" and rng:NextNumber() < 0.5 then
			M.heatVent(mp)
		end
	end

	-- Flores de brasa: poucos canteiros onde ha vida (beira da estrada, clareiras do bosque)
	local flowers = Kit.folder(root, "FloresDeBrasa")
	local fcount = 0
	for _, p in ipairs({ { 50, 1420 }, { -40, 1180 }, { 60, 880 }, { -900, 700 }, { -840, 520 }, { -150, 470 }, { 470, 1060 } }) do
		fcount += Kit.cluster("EmberFlowers", p[1], p[2], 7, 24, { off = O, hero = false, scaleMax = 2, scaleMin = 1, tilt = 0.8 }, flowers, function(x, z)
			return not blocked(x, z, -12)
		end)
	end
	root:SetAttribute("PropCount", placed)
	root:SetAttribute("FlowerCount", fcount)

	---------------------------------------------------------------------
	-- 7) Locais especiais
	---------------------------------------------------------------------
	setStage("Lava:Acampamento")
	M.buildCamp(region, structures, SPAWN)
	setStage("Lava:Fortaleza")
	M.buildFortress(region, structures, natural)
	setStage("Lava:Caldeirao")
	M.buildCauldron(region, structures)
	setStage("Lava:Cratera")
	M.buildCrater(region, structures, rampDir, spiralPath)
	M.buildVolcanoProxy(region, root)
	M.atmosphere(region, root)

	return root
end

---------------------------------------------------------------------------
-- Detalhes
---------------------------------------------------------------------------
local SPARK_TEX = "rbxassetid://86303642909731"
local SMOKE_TEX = "rbxassetid://130829529699860"

function M.heatVent(mp)
	local a = Instance.new("Attachment")
	a.Position = Vector3.new(0, mp.Size.Y * 0.45, 0)
	a.Parent = mp
	local steam = Instance.new("ParticleEmitter")
	steam.Name = "VaporSulfuroso"
	steam.Texture = SMOKE_TEX
	steam.Color = ColorSequence.new(Color3.fromRGB(236, 214, 170), Color3.fromRGB(150, 130, 120))
	steam.LightEmission = 0.05
	steam.LightInfluence = 0.9
	steam.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 11) })
	steam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.72), NumberSequenceKeypoint.new(1, 1) })
	steam.Lifetime = NumberRange.new(3.5, 5.5)
	steam.Rate = 1.6
	steam.Speed = NumberRange.new(3, 5)
	steam.SpreadAngle = Vector2.new(10, 10)
	steam.Rotation = NumberRange.new(0, 360)
	steam.RotSpeed = NumberRange.new(-12, 12)
	steam.Acceleration = Vector3.new(1.2, 0.6, 0.4)
	steam.Drag = 0.4
	steam.Parent = a
end

local function rng01(i)
	return (math.noise(i * 1.37, 0.5, 9.1) + 1) * 0.5
end

local function brazier(x, z, parent, y, scale)
	-- braseiro de pecas: so fogo fluido (sem chama esculpida estatica)
	return Kit.brazier(x, z, parent, { y = y, scale = (scale or 1.4) * 1.15 })
end

function M.portalRing(cf, parent, color, label)
	local ring = Instance.new("Model")
	ring.Name = label or "Portal"
	-- anel de pedra: 16 blocos chanfrados em circulo + runas emissivas
	local R = 11
	for i = 0, 15 do
		local a = (i / 16) * math.pi * 2
		local p = Instance.new("Part")
		p.Name = "Aduela"
		p.Anchored = true
		p.Size = Vector3.new(3.2, 4.6, 3.4)
		p.CFrame = cf * CFrame.new(0, 13, 0) * CFrame.Angles(0, 0, a) * CFrame.new(0, R, 0)
		p.Material = Enum.Material.Basalt
		p.Color = Color3.fromRGB(62, 56, 62)
		p.CanTouch = false
		p.Parent = ring
		if i % 2 == 0 then
			local rune = Instance.new("Part")
			rune.Name = "Runa"
			rune.Anchored = true
			rune.CanCollide = false
			rune.CanTouch = false
			rune.CastShadow = false
			rune.Size = Vector3.new(1.2, 2.2, 3.5)
			rune.CFrame = p.CFrame * CFrame.new(0, 0, 0.05)
			rune.Material = Enum.Material.Neon
			rune.Color = color
			rune.Parent = ring
		end
	end
	local base = Instance.new("Part")
	base.Name = "Base"
	base.Anchored = true
	base.Size = Vector3.new(30, 2, 12)
	base.CFrame = cf * CFrame.new(0, 0.6, 0)
	base.Material = Enum.Material.Basalt
	base.Color = Color3.fromRGB(54, 48, 54)
	base.Parent = ring
	-- veu do portal (disco translucido com brilho suave e particulas espirais)
	local veil = Instance.new("Part")
	veil.Name = "Veu"
	veil.Shape = Enum.PartType.Cylinder
	veil.Anchored = true
	veil.CanCollide = false
	veil.CanTouch = false
	veil.CastShadow = false
	veil.Size = Vector3.new(0.4, R * 2 - 2, R * 2 - 2)
	veil.CFrame = cf * CFrame.new(0, 13, 0) * CFrame.Angles(0, math.rad(90), 0)
	veil.Material = Enum.Material.Neon
	veil.Color = color
	veil.Transparency = 0.55
	veil.Parent = ring
	local a = Instance.new("Attachment")
	a.Parent = veil
	local swirl = Instance.new("ParticleEmitter")
	swirl.Texture = SPARK_TEX
	swirl.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	swirl.LightEmission = 1
	swirl.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 0) })
	swirl.Lifetime = NumberRange.new(1.5, 2.5)
	swirl.Rate = 12
	swirl.Speed = NumberRange.new(0.5, 1.5)
	swirl.SpreadAngle = Vector2.new(180, 180)
	swirl.RotSpeed = NumberRange.new(-90, 90)
	swirl.Shape = Enum.ParticleEmitterShape.Disc
	swirl.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	swirl.Parent = a
	Kit.pointLight(veil, color, 26, 1.4, false)
	ring.PrimaryPart = base
	ring.Parent = parent
	return ring, veil
end

function M.buildCamp(region, parent, spawnL)
	local O = region.origin
	local camp = Kit.folder(parent, "Acampamento das Cinzas")
	local c = Vector3.new(spawnL.X + O.X, 0, spawnL.Y + O.Z)
	local gy = Kit.groundAt(c.X, c.Z) or 18
	-- forja ancestral: coracao do acampamento
	local forge = Kit.place("ForgeRuin", c.X + 62, c.Z - 30, { scale = 1.35, yaw = math.rad(-120) }, camp)
	if forge then
		Kit.fire(forge, Vector3.new(0, forge.Size.Y * 0.1, 0), 2.2, Color3.fromRGB(255, 120, 36), 34)
		forge:SetAttribute("AmbientFire", true)
	end
	-- circulo de braseiros e pilares runicos
	for i = 0, 7 do
		local a = (i / 8) * math.pi * 2 + 0.2
		local x, z = c.X + math.cos(a) * 52, c.Z + math.sin(a) * 52
		if i % 2 == 0 then
			brazier(x, z, camp, nil, 1.5)
		else
			Kit.place("RunePillar", x, z, { scale = 0.9, yaw = a }, camp)
		end
	end
	-- spawn proprio da regiao (nao neutro: so usado via RespawnLocation)
	local sp = Instance.new("SpawnLocation")
	sp.Name = "Chegada_" .. region.id
	sp.Size = Vector3.new(14, 1, 14)
	sp.CFrame = CFrame.new(c.X, gy + 0.5, c.Z)
	sp.Anchored = true
	sp.Neutral = false
	sp.AllowTeamChangeOnTouch = false
	sp.TeamColor = BrickColor.new("Really black")
	sp.Transparency = 1
	sp.CanTouch = false
	sp.Duration = 0
	sp:SetAttribute("RegionId", region.id)
	sp.Parent = camp
	region.spawnPart = sp
	-- mundo continuo: sem portal; a volta para a Floresta Sakura e a pe pelo Passo das Cinzas Rosadas
end

function M.buildFortress(region, parent, natural)
	local O = region.origin
	local fort = Kit.folder(parent, "Fortaleza da Ponte Acorrentada")
	local fx, fz = FORT.X + O.X, FORT.Y + O.Z
	local topY = Kit.groundAt(fx, fz) or FORT_Y
	-- portao principal no limite sul da mesa, voltado para a ponte
	local gateZ = fz + 128 - 10
	local gate = Kit.place("FortressGate", fx, gateZ, { y = topY - 1, scale = 1.45, yaw = 0 }, fort)
	-- muralhas ligando o portao as bordas do penhasco
	local WALL = Color3.fromRGB(52, 46, 52)
	-- muralha acompanha a borda da mesa (raio 120) dos dois lados do portao, ate o fundo
	for side = -1, 1, 2 do
		for i = 0, 11 do
			local ang = math.rad(24 + i * 13)
			local wx, wz = fx + side * math.sin(ang) * 121, fz + math.cos(ang) * 121
			local wy = Kit.groundAt(wx, wz) or topY
			local tangent = Vector3.new(side * math.cos(ang), 0, -math.sin(ang))
			local cf = CFrame.lookAt(Vector3.new(wx, wy + 11, wz), Vector3.new(wx, wy + 11, wz) + tangent)
			local w = Kit.part(fort, "Muralha", Vector3.new(9, 28, 28.5), cf, WALL, Enum.Material.Basalt)
			for c = -1, 1 do
				Kit.part(fort, "Ameia", Vector3.new(9.4, 5, 6), w.CFrame * CFrame.new(0, 16.5, c * 9.5), WALL, Enum.Material.Basalt)
			end
			if i % 3 == 1 then
				local tower = Kit.part(fort, "Torre", Vector3.new(16, 42, 16), CFrame.new(wx, wy + 18, wz), Color3.fromRGB(46, 40, 46), Enum.Material.Basalt)
				Kit.fire(Kit.part(fort, "Lanterna", Vector3.new(4, 1, 4), tower.CFrame * CFrame.new(0, 21.5, 0), Color3.fromRGB(36, 30, 30), Enum.Material.Metal), Vector3.new(0, 1, 0), 1.5, Color3.fromRGB(255, 120, 40), 0)
			end
		end
	end
	-- ponte acorrentada sobre o desfiladeiro (tabuas + correntes + pilares)
	local southY = (Kit.groundAt(fx, fz + 236) or (FORT_Y - 4))
	local bz0, bz1 = gateZ + 6, fz + 240
	local by0, by1 = topY - 0.6, southY - 0.6
	local planks = Kit.folder(fort, "Ponte Acorrentada")
	local n = math.floor((bz1 - bz0) / 2.4)
	for i = 0, n do
		local t = i / n
		local z = Kit.lerp(bz0, bz1, t)
		local sag = math.sin(t * math.pi) * 5
		local y = Kit.lerp(by0, by1, t) - sag
		local plank = Kit.part(planks, "Tabua", Vector3.new(15, 0.8, 2.2), CFrame.new(fx, y, z) * CFrame.Angles(0, (math.noise(i * 0.7, 2) * 0.05), math.noise(i * 0.9, 3) * 0.04), Color3.fromRGB(70 + (i % 3) * 6, 50, 40), Enum.Material.WoodPlanks)
		plank.CastShadow = true
		if i % 4 == 0 then
			for side = -1, 1, 2 do
				Kit.part(planks, "Corrente", Vector3.new(0.6, 3.6, 0.6), CFrame.new(fx + side * 7.2, y + 1.8, z), Color3.fromRGB(40, 36, 36), Enum.Material.Metal, { CanCollide = false })
			end
		end
	end
	-- corrimaos de corrente (parede invisivel evita queda acidental mas permite pular por cima)
	for side = -1, 1, 2 do
		local segs = 12
		for i = 0, segs - 1 do
			local t0, t1 = i / segs, (i + 1) / segs
			local p0 = Vector3.new(fx + side * 7.2, Kit.lerp(by0, by1, t0) - math.sin(t0 * math.pi) * 5 + 3.6, Kit.lerp(bz0, bz1, t0))
			local p1 = Vector3.new(fx + side * 7.2, Kit.lerp(by0, by1, t1) - math.sin(t1 * math.pi) * 5 + 3.6, Kit.lerp(bz0, bz1, t1))
			local mid = (p0 + p1) / 2
			local len = (p1 - p0).Magnitude
			Kit.part(planks, "CorrenteGuia", Vector3.new(0.5, 0.5, len), CFrame.lookAt(mid, p1), Color3.fromRGB(36, 32, 32), Enum.Material.Metal)
		end
		-- torres de ancoragem
		for _, zz in ipairs({ bz0 - 3, bz1 + 3 }) do
			local yy = if zz < (bz0 + bz1) / 2 then by0 else by1
			Kit.part(planks, "PilarDeAncoragem", Vector3.new(3.4, 12, 3.4), CFrame.new(fx + side * 8.5, yy + 5.5, zz), WALL, Enum.Material.Basalt)
			Kit.fire(Kit.part(planks, "Topo", Vector3.new(3.6, 1, 3.6), CFrame.new(fx + side * 8.5, yy + 12, zz), Color3.fromRGB(40, 34, 34), Enum.Material.Metal), Vector3.new(0, 1, 0), 1.1, Color3.fromRGB(255, 120, 40), 18)
		end
	end
	-- patio interno: braseiros, pilares quebrados e guardioes
	for i = 0, 5 do
		local a = (i / 6) * math.pi * 2 + math.pi / 6
		brazier(fx + math.cos(a) * 82, fz + math.sin(a) * 82, fort, nil, 1.7)
	end
	for i = 0, 7 do
		local a = (i / 8) * math.pi * 2
		Kit.place("RunePillar", fx + math.cos(a) * 104, fz + math.sin(a) * 104, { scale = rng01(i) * 0.6 + 1.1, yaw = a }, fort)
	end
	Kit.livingStatue(Kit.place("FireGuardian", fx, fz - 96, { scale = 2.1, yaw = 0 }, fort), "Volcano", fort)
	local _ = gate, natural
end

function M.buildCauldron(region, parent)
	local O = region.origin
	local caul = Kit.folder(parent, "Caldeirao Abissal")
	local cx, cz = CAUL.X + O.X, CAUL.Y + O.Z
	local topY = CAUL_SHELF + 2
	-- borda octogonal de obsidiana com runas
	for i = 0, 7 do
		local a = (i / 8) * math.pi * 2
		local cf = CFrame.new(cx, topY + 0.3, cz) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, 54)
		Kit.part(caul, "BordaObsidiana", Vector3.new(46, 3.2, 7), cf, Color3.fromRGB(30, 26, 32), Enum.Material.Basalt)
		Kit.part(caul, "VeioDeMagma", Vector3.new(40, 0.4, 1.2), cf * CFrame.new(0, 1.7, -1.5), Color3.fromRGB(255, 110, 30), Enum.Material.Neon, { CanCollide = false, CastShadow = false })
		if i ~= 0 then
			brazier(cx + math.sin(a + math.pi / 8) * 48, cz + math.cos(a + math.pi / 8) * 48, caul, topY + 1.8, 1.6)
		end
	end
	-- circulo runico central
	for i = 0, 23 do
		local a = (i / 24) * math.pi * 2
		Kit.part(caul, "Runa", Vector3.new(4.2, 0.3, 0.8), CFrame.new(cx, topY + 0.1, cz) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, 20), Color3.fromRGB(255, 96, 28), Enum.Material.Neon, { CanCollide = false, CastShadow = false })
	end
	-- cascatas de lava despencando da borda
	-- (escorrem pela parede interna seguindo a inclinacao real do terreno, ate o lago)
	for i = 0, 4 do
		local a = (i / 5) * math.pi * 2 + 0.35
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		if dir.Z < 0.85 then -- nunca sobre o passadico (lado sul)
			local topR, botR = 256, 200
			local tx, tz = cx + dir.X * topR, cz + dir.Z * topR
			local ty = (Kit.groundAt(tx, tz) or CAUL_RIM) + 0.8
			local top = Vector3.new(tx, ty, tz)
			local bot = Vector3.new(cx + dir.X * botR, CAUL_LAVA + 0.5, cz + dir.Z * botR)
			local len = (top - bot).Magnitude
			local fall = Kit.lavaSlab(CFrame.lookAt((top + bot) * 0.5, bot) * CFrame.new(0, 1.2, 0), Vector3.new(12, 1.6, len), caul, { flow = 12, tile = 28 })
			fall.Name = "CascataDeLava"
			fall.CanCollide = false
			Kit.glowBillboard(fall, Vector3.new(0, 4, -len * 0.4), 70, Color3.fromRGB(255, 120, 40), 0.6)
		end
	end
	Kit.place("RunePillar", cx - 30, cz - 30, { y = topY, scale = 1.5, yaw = 0.7 }, caul)
	Kit.place("RunePillar", cx + 30, cz - 30, { y = topY, scale = 1.3, yaw = 2.1 }, caul)
	local glow = Kit.part(caul, "BrilhoDoLago", Vector3.new(1, 1, 1), CFrame.new(cx, CAUL_LAVA + 18, cz), Color3.new(), Enum.Material.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false })
	Kit.pointLight(glow, Color3.fromRGB(255, 110, 40), 60, 2.2, false)
	-- sinal do mini boss (redesenhado 08/12): sem coluna de neon do chao ao ceu. Brasas e cinza quente sobem
	-- devagar da ilha e um brilho baixo pulsa sobre a cratera — le-se de longe como "algo vivo ali", sem parede de luz.
	local anchor = Kit.part(caul, "BrasasDoCaldeirao", Vector3.new(30, 1, 30), CFrame.new(cx, topY + 2, cz), Color3.new(), Enum.Material.SmoothPlastic,
		{ Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	local embers = Instance.new("ParticleEmitter")
	embers.Name = "BrasasSubindo"
	embers.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	embers.LightEmission = 1
	embers.LightInfluence = 0
	embers.Color = ColorSequence.new(Color3.fromRGB(255, 200, 110), Color3.fromRGB(255, 70, 20))
	embers.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0.1) })
	embers.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	embers.Lifetime = NumberRange.new(5, 8)
	embers.Rate = 14
	embers.Speed = NumberRange.new(7, 13)
	embers.SpreadAngle = Vector2.new(18, 18)
	embers.Acceleration = Vector3.new(0, 1.5, 0)
	embers.Drag = 0.4
	embers.EmissionDirection = Enum.NormalId.Top
	embers.Parent = anchor
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "CinzaQuente"
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.LightEmission = 0.35
	smoke.Color = ColorSequence.new(Color3.fromRGB(255, 120, 60), Color3.fromRGB(60, 30, 26))
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 10), NumberSequenceKeypoint.new(1, 26) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.75), NumberSequenceKeypoint.new(1, 1) })
	smoke.Lifetime = NumberRange.new(7, 10)
	smoke.Rate = 2
	smoke.Speed = NumberRange.new(4, 7)
	smoke.RotSpeed = NumberRange.new(-12, 12)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.Parent = anchor
	Kit.glowBillboard(anchor, Vector3.new(0, 26, 0), 70, Color3.fromRGB(255, 120, 50), 0.72)
end

function M.buildCrater(region, parent, rampDir, spiralPath)
	local O = region.origin
	local crater = Kit.folder(parent, "Trono da Cratera")
	local cx, cz = VOLC.X + O.X, VOLC.Y + O.Z
	local entry = Vector3.new(cx + rampDir.X * -(ARENA_R - 4), ARENA_Y, cz + rampDir.Y * -(ARENA_R - 4))
	local throneP = Vector3.new(cx + rampDir.X * (ARENA_R - 16), ARENA_Y, cz + rampDir.Y * (ARENA_R - 16))
	local throne = Kit.place("ObsidianThrone", throneP.X, throneP.Z, { y = ARENA_Y - 0.2, scale = 1.7 }, crater)
	if throne then
		throne.CFrame = CFrame.lookAt(throne.Position, Vector3.new(entry.X, throne.Position.Y, entry.Z))
		Kit.glowBillboard(throne, Vector3.new(0, 6, 0), 40, Color3.fromRGB(255, 90, 30), 0.6)
	end
	-- piso ritual: dois aneis de runas de magma + raios (le-se a distancia como "lugar de poder")
	for ring, rr in ipairs({ 22, 44 }) do
		local n = if ring == 1 then 18 else 32
		for i = 0, n - 1 do
			local a = (i / n) * math.pi * 2
			Kit.part(crater, "Runa", Vector3.new(rr * 0.2, 0.3, 1), CFrame.new(cx, ARENA_Y + 0.15, cz) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, rr), Color3.fromRGB(255, 96, 28), Enum.Material.Neon, { CanCollide = false, CastShadow = false })
		end
	end
	for i = 0, 7 do
		local a = (i / 8) * math.pi * 2 + math.pi / 8
		Kit.part(crater, "Raio", Vector3.new(0.8, 0.3, 20), CFrame.new(cx, ARENA_Y + 0.15, cz) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, 33), Color3.fromRGB(255, 140, 50), Enum.Material.Neon, { CanCollide = false, CastShadow = false })
	end
	Kit.part(crater, "PisoDeObsidiana", Vector3.new(1, ARENA_R * 2 - 4, ARENA_R * 2 - 4), CFrame.new(cx, ARENA_Y - 0.4, cz) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(34, 28, 34), Enum.Material.Basalt, { Shape = Enum.PartType.Cylinder })
	-- anel de braseiros
	for i = 0, 9 do
		local a = (i / 10) * math.pi * 2
		local x, z = cx + math.cos(a) * (ARENA_R - 5), cz + math.sin(a) * (ARENA_R - 5)
		local toEntry = (Vector3.new(x, 0, z) - Vector3.new(entry.X, 0, entry.Z)).Magnitude
		local sideV = Vector3.new(-rampDir.Y, 0, rampDir.X)
		local nearGuard = false
		for s = -1, 1, 2 do
			local gp = Vector3.new(cx, 0, cz) + sideV * (s * 38) + Vector3.new(rampDir.X, 0, rampDir.Y) * 12
			if (Vector3.new(x, 0, z) - gp).Magnitude < 26 then nearGuard = true end
		end
		if toEntry > 24 and not nearGuard then
			brazier(x, z, crater, ARENA_Y, 1.8)
		end
	end
	-- guardioes colossais na borda, emoldurando a rampa
	local top = spiralPath.samples[#spiralPath.samples]
	local tx, tz = top.x + O.X, top.z + O.Z
	local side = Vector3.new(-rampDir.Y, 0, rampDir.X)
	-- v43: os guardioes saem da beira estreita da rampa e ficam no plato amplo da arena,
	-- ladeando o trono e encarando quem chega (caminho central totalmente livre)
	local _ = tx + tz
	for s = -1, 1, 2 do
		local p = Vector3.new(cx, 0, cz) + side * (s * 38) + Vector3.new(rampDir.X, 0, rampDir.Y) * 12
		local g = Kit.place("FireGuardian", p.X, p.Z, { y = ARENA_Y - 0.2, scale = 1.9 }, crater)
		if g then
			g.CFrame = CFrame.lookAt(g.Position, Vector3.new(entry.X, g.Position.Y, entry.Z))
			g:SetAttribute("CollisionRole", "Solid")
			Kit.livingStatue(g, "Volcano", crater)
		end
	end
	-- coluna de brasas subindo da cratera (sem fumaca pesada: brilho + fagulhas lentas)
	local core = Kit.part(crater, "NucleoDaCratera", Vector3.new(1, 1, 1), CFrame.new(cx, LAKE_Y + 4, cz), Color3.new(), Enum.Material.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false })
	Kit.pointLight(core, Color3.fromRGB(255, 110, 40), 60, 2.5, false)
	local a = Instance.new("Attachment")
	a.Parent = core
	local embers = Instance.new("ParticleEmitter")
	embers.Name = "BrasasDaCratera"
	embers.Texture = SPARK_TEX
	embers.Color = ColorSequence.new(Color3.fromRGB(255, 220, 140), Color3.fromRGB(255, 80, 20))
	embers.LightEmission = 1
	embers.LightInfluence = 0
	embers.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
	embers.Lifetime = NumberRange.new(5, 9)
	embers.Rate = 22
	embers.Speed = NumberRange.new(14, 30)
	embers.SpreadAngle = Vector2.new(30, 30)
	embers.Acceleration = Vector3.new(2, -1.2, 0)
	embers.Drag = 0.2
	embers.Shape = Enum.ParticleEmitterShape.Disc
	embers.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	embers.Parent = a
	-- marcos ao longo da espiral: pilares com braseiro a cada ~420 studs
	local nextMark = 300
	for _, s in ipairs(spiralPath.samples) do
		if s.dist >= nextMark and s.dist < spiralPath.length - 120 then
			nextMark += 420
			local dV = Vector2.new(s.x - VOLC.X, s.z - VOLC.Y)
			local out = dV.Unit
			local px, pz = s.x + out.X * 16 + O.X, s.z + out.Y * 16 + O.Z
			Kit.place("RunePillar", px, pz, { scale = 1.25, yaw = math.atan2(out.X, out.Y) }, crater)
			brazier(px + out.Y * 6, pz - out.X * 6, crater, nil, 1.3)
		end
	end
end

-- Silhueta distante do vulcao: sempre carregada (Persistent) e menor que o terreno,
-- fica escondida dentro dele quando o terreno real esta transmitido ao jogador.
function M.buildVolcanoProxy(region, root)
	local O = region.origin
	local model = Instance.new("Model")
	model.Name = "SilhuetaDoVulcao"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local mp = Kit.place("VolcanoFar", VOLC.X + O.X, VOLC.Y + O.Z, { y = -6, scale = 1 }, model)
	if mp then
		mp.Size = Vector3.new(V_R * 1.55, V_H * 0.93, V_R * 1.55)
		mp.CFrame = CFrame.new(VOLC.X + O.X, mp.Size.Y * 0.5 - 8, VOLC.Y + O.Z)
		mp.CanCollide = false
		mp.CanQuery = false
		mp.CastShadow = false
	end
	-- brilho da cratera e coluna lenta de cinzas iluminadas por baixo: farol visivel de toda a regiao
	local beacon = Kit.part(model, "FarolDaCratera", Vector3.new(1, 1, 1), CFrame.new(VOLC.X + O.X, V_H + 50, VOLC.Y + O.Z), Color3.new(), Enum.Material.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false })
	Kit.glowBillboard(beacon, Vector3.new(0, -10, 0), 520, Color3.fromRGB(255, 110, 40), 0.45, 8000)
	Kit.glowBillboard(beacon, Vector3.new(0, 30, 0), 260, Color3.fromRGB(255, 190, 110), 0.6, 8000)
	local a = Instance.new("Attachment")
	a.Parent = beacon
	local plume = Instance.new("ParticleEmitter")
	plume.Name = "ColunaDeCinzas"
	plume.Texture = SMOKE_TEX
	plume.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 120, 60)),
		ColorSequenceKeypoint.new(0.25, Color3.fromRGB(120, 70, 60)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(58, 48, 52)),
	})
	plume.LightEmission = 0.12
	plume.LightInfluence = 0.4
	plume.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 70), NumberSequenceKeypoint.new(0.5, 180), NumberSequenceKeypoint.new(1, 300) })
	plume.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0.62), NumberSequenceKeypoint.new(0.7, 0.8), NumberSequenceKeypoint.new(1, 1) })
	plume.Lifetime = NumberRange.new(22, 30)
	plume.Rate = 0.9
	plume.Speed = NumberRange.new(12, 18)
	plume.SpreadAngle = Vector2.new(8, 8)
	plume.Rotation = NumberRange.new(0, 360)
	plume.RotSpeed = NumberRange.new(-4, 4)
	plume.Acceleration = Vector3.new(3, 0.5, 1)
	plume.Parent = a
	model.Parent = root
end

-- Brasas e cinzas no ar ficam no cliente (RegionAtmosphere); aqui so marcamos a regiao
function M.atmosphere(region, root)
	root:SetAttribute("Biome", "Lava")
	root:SetAttribute("CraterCenter", Vector3.new(VOLC.X, LAKE_Y, VOLC.Y) + region.origin)
end

M.VOLCANO = VOLC
return M
