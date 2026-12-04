-- v43: horizonte da Floresta Sakura (leste, oeste e sul). Tres cordilheiras em camadas com vales
-- entre elas (profundidade de leitura), cristas assimetricas por ruido "ridge" com dominio torcido
-- (nada de cones repetidos), picos nevados ao fundo. Fica alem das barreiras: so paisagem.
-- Ao norte quem fecha o horizonte e o proprio Vulcao (mundo continuo), entao nada e escrito ali.
local Kit = require(script.Parent:WaitForChild("RegionKit"))

local M = {}

local HALF = 800 -- borda da floresta
local REACH = 1052 -- cordilheiras mais proximas: terreno distante some pelo limite de render (mobile)

local MAT = {
	low = Enum.Material.LeafyGrass,
	meadow = Enum.Material.Grass,
	rock = Enum.Material.Rock,
	slate = Enum.Material.Slate,
	snow = Enum.Material.Snow,
	glacier = Enum.Material.Glacier,
}

-- distancia para fora do quadrado da floresta (cantos arredondados)
local function outside(x, z)
	local dx = math.max(0, math.abs(x) - HALF)
	local dz = math.max(0, z - HALF)
	return math.sqrt(dx * dx + dz * dz)
end

local function bump(e, c, w)
	local t = (e - c) / w
	return math.exp(-t * t)
end

-- edge: funcao (x,z) -> altura do terreno vizinho ja existente (floresta/vulcao) para costurar
function M.heightFn(edgeSakura, edgeLava)
	return function(x, z)
		local e = outside(x, z)
		-- dominio torcido: as cordilheiras serpenteiam em vez de seguir o quadrado
		local wx = x + 140 * Kit.fbm(x / 600, z / 600, 2, 401)
		local wz = z + 140 * Kit.fbm(x / 600 + 9, z / 600 - 4, 2, 409)
		local ew = e + 90 * Kit.fbm(wx / 380, wz / 380, 2, 417)

		-- 1) colinas proximas (verdes, macias)
		local r1 = Kit.ridge(wx / 170, wz / 170, 431)
		local l1 = 150 * bump(ew, 95, 110) * (0.45 + 0.55 * r1 * r1)
		-- 2) serra media (rocha, cristas afiadas)
		local r2 = Kit.ridge(wx / 260, wz / 260, 443)
		local l2 = 330 * bump(ew, 300, 170) * (0.35 + 0.65 * r2 ^ 2.2)
		-- 3) picos ao fundo (nevados, silhueta alta)
		local r3 = Kit.ridge(wx / 360, wz / 360, 457)
		local l3 = 560 * bump(ew, 600, 240) * (0.3 + 0.7 * r3 ^ 3)
		local base = 46 + 40 * Kit.smoothstep(0, 260, ew)
		local h = base + math.max(l1, l2 * 0.92 + l1 * 0.25, l3 * 0.95 + l2 * 0.2) + 14 * Kit.fbm(x / 70, z / 70, 3, 467)

		-- costura com a floresta (primeiros 70 studs) e com o vulcao ao norte
		local hs = edgeSakura(x, z)
		if hs then
			h = Kit.lerp(hs, h, Kit.smoothstep(0, 70, e))
		end
		if z < -560 then
			local hl = edgeLava(x)
			if hl then
				h = Kit.lerp(h, hl, Kit.smoothstep(-560, -800, z))
			end
		end

		local mat, steep = MAT.low, MAT.rock
		if h > 470 then
			mat, steep = MAT.snow, MAT.glacier
		elseif h > 330 then
			mat = if Kit.fbm(x / 40, z / 40, 2, 471) > 0.05 then MAT.snow else MAT.slate
			steep = MAT.slate
		elseif h > 170 then
			mat = if Kit.fbm(x / 60, z / 60, 2, 479) > 0.1 then MAT.meadow else MAT.rock
		elseif Kit.fbm(x / 90, z / 90, 2, 483) > 0.15 then
			mat = MAT.meadow
		end
		return h, mat, steep
	end
end

function M.build(onProgress)
	-- alturas da borda da floresta (amostradas no terreno real)
	local sakuraEdgeE, sakuraEdgeW, sakuraEdgeS = {}, {}, {}
	for i = -100, 100 do
		local v = i * 8
		sakuraEdgeE[i] = Kit.groundAt(HALF - 4, v, 300) or 50
		sakuraEdgeW[i] = Kit.groundAt(-HALF + 4, v, 300) or 50
		sakuraEdgeS[i] = Kit.groundAt(v, HALF - 4, 300) or 50
	end
	local function edgeSakura(x, z)
		local function at(tab, v)
			local i = math.clamp(math.floor(v / 8 + 0.5), -100, 100)
			return tab[i]
		end
		local ax, az = math.abs(x) - HALF, z - HALF
		if ax >= az then
			return at(if x > 0 then sakuraEdgeE else sakuraEdgeW, math.clamp(z, -HALF, HALF))
		end
		return at(sakuraEdgeS, math.clamp(x, -HALF, HALF))
	end
	-- alturas do vulcao logo ao norte (z = -804), para costurar os cantos nordeste/noroeste
	local lavaEdge = {}
	for i = -290, 290 do
		lavaEdge[i] = Kit.groundAt(i * 8, -HALF - 4, 1400)
	end
	local function edgeLava(x)
		local i = math.clamp(math.floor(x / 8 + 0.5), -290, 290)
		return lavaEdge[i]
	end

	local fn = M.heightFn(edgeSakura, edgeLava)
	local far = HALF + REACH
	local parts = {
		{ HALF, -HALF, far, far },
		{ -far, -HALF, -HALF, far },
		{ -HALF, HALF, HALF, far },
	}
	for i, r in ipairs(parts) do
		Kit.writeTerrain(r[1], r[2], r[3], r[4], -20, fn, 256, function(p)
			if onProgress then
				onProgress(((i - 1) + p) / #parts)
			end
		end)
	end
end

return M
