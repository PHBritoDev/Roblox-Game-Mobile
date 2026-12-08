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

-- progresso (0..1) da rampa do Pinaculo pelo angulo em torno do centro; nil fora do arco de 150 graus
local RAMP_A0, RAMP_SPAN = math.rad(90), math.rad(150)
function M.pinnacleRampT(dx, dz)
	local da = (math.atan2(dz, dx) - RAMP_A0) % (2 * math.pi)
	if da > RAMP_SPAN then
		return if da < RAMP_SPAN + 0.12 then 1 else nil
	end
	return da / RAMP_SPAN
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
	-- v60: um pouco mais claros para o chao nao virar preto chapado sob a luz vermelha
	terrain:SetMaterialColor(MAT.dust, Color3.fromRGB(84, 62, 62))
	terrain:SetMaterialColor(MAT.road, Color3.fromRGB(90, 74, 78))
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
			-- rampa em espiral esculpida no penhasco (sul -> oeste): chega da Trilha das Laminas ao topo, sem degraus soltos
			local rt = M.pinnacleRampT(x - PINNACLE.X, z - PINNACLE.Y)
			if rt then
				local w = 1 - Kit.smoothstep(10, 16, math.abs(dP - (150 - 22 * rt)))
				if w > 0 then
					h = Kit.lerp(h, 70 * rt, w)
				end
			end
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
			-- v45: "o fogo que nunca se apaga" — labaredas vivas danca sobre o rio (espacadas, nao um tapete)
			if path.data.name == "Rio de Sangue-Fogo" and nLava % 4 == 2 then
				local lat = (((nLava * 37) % 11) / 11 - 0.5) * path.data.hw
				Kit.fire(p, Vector3.new(lat, p.Size.Y * 0.5 + 0.6, 0), 2.3, Color3.fromRGB(255, 84, 30), if nLava % 12 == 2 then 26 else nil)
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
	-- v44: composicao curada (antes: grade de centenas de pecas). Agulhas, cemiterio e campo de ossos
	-- contam a historia do lugar; o resto do abismo fica limpo para leitura das trilhas.
	local placed = 0
	local function ok(x, z)
		return not blocked(x, z, 8)
	end
	local function add(n)
		placed += n
		task.wait()
	end
	-- Agulhas do Abismo: uma floresta de pinaculos de tamanho decrescente
	add(Kit.cluster("HellSpire", NEEDLES.X, NEEDLES.Y, 7, 170, { off = O, scaleMax = 1.9, scaleMin = 0.8, tilt = 0.12 }, props, ok))
	add(Kit.cluster("ObsidianMonolith", NEEDLES.X + 40, NEEDLES.Y + 60, 3, 230, { off = O, hero = false, scaleMax = 1.8, scaleMin = 1.1, tilt = 0.2 }, props, ok))
	-- Cemiterio das Espadas: tumulos em fileiras, todos voltados para a citadela
	-- 08/12: sem grade de pecas iguais. Poucos tumulos espalhados de forma irregular, tamanhos e giros variados.
	local gy0 = math.rad(180)
	local GRAVE_SPOTS = { { -70, -50 }, { -18, -78 }, { 44, -40 }, { 92, -70 }, { -96, 10 }, { 6, 4 }, { 70, 26 }, { -40, 58 }, { 34, 74 } }
	for i, s in ipairs(GRAVE_SPOTS) do
		local jx = math.noise(i * 1.7, 0.3) * 14
		local jz = math.noise(0.6, i * 2.3) * 14
		local x, z = GRAVES.X + s[1] + jx, GRAVES.Y + s[2] + jz
		if ok(x, z) and Kit.place("SwordDebris", x + O.X, z + O.Z, { scale = 1.25 + (i % 4) * 0.22, yaw = gy0 + math.noise(i * 0.9, 4.2) * 1.4, tilt = 0.4 + (i % 3) * 0.15 }, props) then
			placed += 1
		end
	end
	for side = -1, 1, 2 do
		if Kit.place("RunePillar", GRAVES.X + side * 110 + O.X, GRAVES.Y + 70 + O.Z, { scale = 1.3, yaw = 0 }, props) then
			placed += 1
		end
	end
	add(Kit.cluster("SkullPile", GRAVES.X, GRAVES.Y + 120, 3, 40, { off = O, hero = false, scaleMax = 1.8, scaleMin = 1.1, tilt = 0.8 }, props, ok))
	-- Campo de Ossos: cranio colossal meio enterrado, pilhas de ossos e arvores mortas em volta
	if ok(BONEFIELD.X - 160, BONEFIELD.Y) and Kit.place("DemonSkull", BONEFIELD.X - 160 + O.X, BONEFIELD.Y + O.Z, { scale = 0.75, yaw = math.rad(35), sink = 0.35, tilt = 0.5 }, props) then
		placed += 1
	end
	add(Kit.cluster("SkullPile", BONEFIELD.X - 160, BONEFIELD.Y, 4, 130, { off = O, hero = false, scaleMax = 2.2, scaleMin = 1, tilt = 0.8 }, props, ok))
	add(Kit.cluster("CharredTree", BONEFIELD.X + 170, BONEFIELD.Y - 40, 4, 80, { off = O, scaleMax = 1.4, scaleMin = 0.8 }, props, ok))
	root:SetAttribute("PropCount", placed)

	-- Fendas de fogo vivo nos vazios entre os grupos de inimigos: marcos que guiam o olhar e dividem os territorios
	-- (fora de trilhas, rios e arenas; chama fluida com nucleo claro, poucas luzes)
	local vents = Kit.folder(structures, "FendasDeFogo")
	local VENTS = {
		{ -200, 1100 }, { 190, 1060 }, { -560, 860 }, { 560, 900 }, { -600, 300 }, { 600, 240 }, { 0, 560 },
		{ -170, 190 }, { 190, 170 }, { -680, -240 }, { 690, -260 }, { -280, -560 }, { 280, -600 }, { -160, -1180 }, { 160, -1180 },
	}
	local nVents = 0
	for i, v in ipairs(VENTS) do
		local x, z = v[1], v[2]
		if blocked(x, z, 6) then
			continue
		end
		local wx, wz = x + O.X, z + O.Z
		local gy = Kit.groundAt(wx, wz, 700)
		if not gy then
			continue
		end
		-- fendas so em chao plano: em encosta as bordas ficavam no ar de um lado
		local lo, hi = gy, gy
		for k = 0, 7 do
			local a = k * math.pi / 4
			local g2 = Kit.groundAt(wx + math.cos(a) * 15, wz + math.sin(a) * 15, 700)
			if g2 then
				lo, hi = math.min(lo, g2), math.max(hi, g2)
			end
		end
		if hi - lo > 3.5 then
			continue
		end
		nVents += 1
		local yaw = (math.noise(i * 3.1, 0.5, 9.1) + 1) * 0.5 * math.pi
		for k = -1, 1 do
			local len = if k == 0 then 16 else 10
			local cf = CFrame.new(wx, gy + 0.2, wz) * CFrame.Angles(0, yaw + k * 0.55, 0) * CFrame.new(0, 0, k * 9)
			local slab = Kit.lavaSlab(cf, Vector3.new(2.8, 0.6, len), vents, { flow = 1.6, damage = 16, color = Color3.fromRGB(255, 70, 24) })
			slab.Name = "FendaDeFogo"
			for s = -1, 1, 2 do
				Kit.part(vents, "LabioDaFenda", Vector3.new(1.4, 1.8, len + 1), cf * CFrame.new(s * 2, -0.2, 0) * CFrame.Angles(0, 0, s * math.rad(-12)), Color3.fromRGB(36, 26, 30), Enum.Material.Basalt, { CastShadow = false })
			end
			Kit.fire(slab, Vector3.new(0, 0.5, 0), if k == 0 then 2.6 else 1.7, Color3.fromRGB(255, 90, 28), if k == 0 and i % 2 == 1 then 24 else nil)
		end
		task.wait()
	end
	root:SetAttribute("FireVentCount", nVents)

	-- 08/12: segundo poco de lava escura (sangue-fogo frio), escavado no proprio terreno em um vazio do abismo:
	-- bordas irregulares de basalto afundadas, sem anel perfeito, brilho fraco vindo de baixo.
	do
		local PIT_SPOTS = { { -520, 700 }, { 480, 980 }, { -260, 760 }, { 300, 520 } }
		local zones = {}
		for _, z in ipairs(region.enemyZones or {}) do
			table.insert(zones, Vector2.new(z.at.X, z.at.Z))
		end
		for _, s in ipairs(PIT_SPOTS) do
			local x, z = s[1], s[2]
			local free = not blocked(x, z, 40)
			for _, zc in ipairs(zones) do
				if free and dist(x, z, zc) < 110 then
					free = false
				end
			end
			local wx, wz = x + O.X, z + O.Z
			local gy = free and Kit.groundAt(wx, wz, 700)
			if gy then
				local lo, hi = gy, gy
				for k = 0, 7 do
					local a = k * math.pi / 4
					local g2 = Kit.groundAt(wx + math.cos(a) * 40, wz + math.sin(a) * 40, 700)
					if g2 then
						lo, hi = math.min(lo, g2), math.max(hi, g2)
					end
				end
				if hi - lo < 7 then
					local pitF = Kit.folder(structures, "PocoEscuro")
					local R = 34
					Kit.lavaBasin(Vector3.new(wx, 0, wz), R, lo, pitF, { name = "PocoDeLavaEscura", damage = 40, color = Color3.fromRGB(46, 8, 12),
						veinColor = Color3.fromRGB(170, 46, 22), lightColor = Color3.fromRGB(150, 30, 20), flow = 0.6 })
					-- borda organica: rochas de basalto de tamanhos diferentes meio enterradas (nao um anel uniforme)
					for k = 0, 13 do
						local a = k / 14 * math.pi * 2 + math.noise(k * 1.3, 2.2) * 0.25
						local rr = R + 1.5 + math.noise(k * 0.7, 5.1) * 3
						local sz = 4 + (k * 37 % 5)
						local bx, bz = wx + math.cos(a) * rr, wz + math.sin(a) * rr
						local by = Kit.groundAt(bx, bz, 700) or lo
						Kit.part(pitF, "RochaDaBorda", Vector3.new(sz, sz * 0.7, sz * 1.3), CFrame.new(bx, by - sz * 0.25, bz) * CFrame.Angles(math.noise(k, 1) * 0.5, a, math.noise(k, 3) * 0.5),
							Color3.fromRGB(34 + k % 3 * 4, 24, 28), Enum.Material.Basalt)
					end
					root:SetAttribute("DarkPit", Vector3.new(wx, lo, wz))
					break
				end
			end
		end
	end

	setStage("Inferno:FogoEterno")
	M.eternalFire(region, structures)

	setStage("Inferno:Dominios")
	M.buildGate(region, structures)
	M.buildSkullArena(region, structures)
	M.buildPinnacle(region, structures)
	M.buildCitadel(region, structures, stairPath)
	root:SetAttribute("Biome", "Inferno")
	return root
end

-- v45: Avenida do Fogo Eterno — fendas incandescentes com chamas que nunca se apagam ladeando a Via dos
-- Condenados ate a Cidadela, e dois pocos de fogo eterno guardando o pe da escadaria. Ritmo regular
-- (procissao), interrompido na ponte do rio de sangue-fogo.
function M.eternalFire(region, parent)
	local O = region.origin
	local f = Kit.folder(parent, "FogoEterno")
	local FIRE = Color3.fromRGB(255, 92, 28)
	local n = 0
	for z = -340, -1000, -92 do -- 08/12: metade das fendas (antes uma a cada 46 studs, repetitivo)
		if z < -690 and z > -830 then
			continue -- vao da ponte sobre o rio
		end
		for side = -1, 1, 2 do
			local x = side * 27 + (if (z // 46) % 2 == 0 then 1.5 else -1.5) * side
			local wx, wz = x + O.X, z + O.Z
			local gy = Kit.groundAt(wx, wz, 700)
			if gy then
				n += 1
				-- fenda aflorando: o voxel do terreno (4 studs) nao escava um sulco estreito com precisao,
				-- entao a lava fica rente ao solo entre labios de basalto elevados (le-se como fissura)
				local gyL = Kit.groundAt(wx - 3, wz, 700) or gy
				local gyR = Kit.groundAt(wx + 3, wz, 700) or gy
				local top = math.max(gy, gyL, gyR)
				local slab = Kit.lavaSlab(CFrame.new(wx, top + 0.25, wz), Vector3.new(3.6, 0.6, 19.5), f, { flow = 1.4, damage = 18, color = Color3.fromRGB(255, 70, 24) })
				slab.Name = "FendaDoFogoEterno"
				for k = -1, 1, 2 do
					local lip = Kit.part(f, "BordaDaFenda", Vector3.new(1.6, 2.2, 20.5), CFrame.new(wx + k * 2.5, top - 0.1, wz) * CFrame.Angles(0, 0, k * math.rad(-10)), Color3.fromRGB(36, 26, 30), Enum.Material.Basalt, { CastShadow = false })
					local _ = lip
				end
				-- duas labaredas por fenda, defasadas (a chama nunca some, apenas respira)
				Kit.fire(slab, Vector3.new(0, 0.5, -5), 2.5, FIRE, if n % 3 == 0 then 22 else nil)
				Kit.fire(slab, Vector3.new(0, 0.5, 5), 2.1, FIRE, nil)
			end
		end
		task.wait()
	end
	-- pocos de fogo eterno no pe da escadaria: coluna alta de chamas com nucleo branco
	for side = -1, 1, 2 do
		local wx, wz = side * 95 + O.X, -992 + O.Z -- afastado do degrau do terraco (z -1022)
		local rimY = Kit.groundAt(wx, wz, 700)
		if rimY then
			local lava = Kit.lavaBasin(Vector3.new(wx, 0, wz), 13, rimY, f, { name = "PocoDoFogoEterno", damage = 40, color = BLOOD, veinColor = Color3.fromRGB(255, 170, 120), lightColor = Color3.fromRGB(255, 70, 30) })
			for k = 0, 11 do
				local a = k / 12 * math.pi * 2
				Kit.part(f, "BordaDoPoco", Vector3.new(7.4, 1.8, 2.6), CFrame.new(wx, rimY + 0.6, wz) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, 14.2), Color3.fromRGB(40, 28, 34), Enum.Material.Basalt)
			end
			local col = Kit.part(f, "ColunaDeFogo", Vector3.new(1, 1, 1), CFrame.new(wx, rimY - 1, wz), Color3.new(), Enum.Material.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false })
			local a = Kit.fire(col, Vector3.zero, 4.2, Color3.fromRGB(255, 70, 24), 46)
			local fl = a:FindFirstChild("Labareda")
			if fl then
				fl.Rate = 26
				fl.Speed = NumberRange.new(16, 24)
				fl.Lifetime = NumberRange.new(0.8, 1.3)
			end
			Kit.glowBillboard(col, Vector3.new(0, 10, 0), 70, Color3.fromRGB(255, 80, 30), 0.5, 4000)
			local _ = lava
		end
	end
	return n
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
	-- degraus de pedra assentados na rampa esculpida no terreno (seguem o chao real, nunca flutuam)
	local steps = 26
	for i = 1, steps - 1 do
		local t = i / steps
		local a = math.rad(90) + t * math.rad(150)
		local r = 150 - 22 * t
		local px, pz = cx + math.cos(a) * r, cz + math.sin(a) * r
		local py = Kit.groundAt(px, pz) or (O.Y + 70 * t)
		Kit.part(f, "Degrau", Vector3.new(16, 1.6, 7), CFrame.new(px, py + 0.2, pz) * CFrame.Angles(0, -a, 0), Color3.fromRGB(52, 40, 44), Enum.Material.Cobblestone)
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
		-- 08/12: degraus mais grossos e embutidos no piso (antes o primeiro flutuava 0.1 stud e mostrava sombra por baixo)
		local step = Kit.part(f, "Altar" .. i, Vector3.new(3.6, r * 2, r * 2), CFrame.new(cx, y + i * 1.5 - 1.6, cz - 6) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(40 + i * 6, 30, 36), Enum.Material.Basalt, { Shape = Enum.PartType.Cylinder })
		-- o chefe pisa nos degraus: o servidor usa a tag para medir o chao (senao afundava no altar)
		game:GetService("CollectionService"):AddTag(step, "EnemyFloor")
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
				-- apoia no relevo ao lado da escada; se o chao ali estiver longe da altura do degrau, nao coloca (evita braseiro no ar)
				local bx, bz = s.x + O.X + side * 19, s.z + O.Z
				local gy = Kit.groundAt(bx, bz, s.y + 30)
				if gy and math.abs(gy - s.y) < 6 then
					soulBrazier(bx, bz, f, nil, 1.5)
				end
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
