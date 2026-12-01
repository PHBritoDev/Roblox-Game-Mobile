-- Tapete denso de petalas de sakura (V40), gerado em memoria com EditableMesh.
-- Mesmo algoritmo validado no Blender (assets/blender/AmbientBird_v40.blend, objeto DensePetalCarpet3D):
-- petalas com entalhe na ponta, tres nucleos de acumulo e borda recortada (nada de textura plana repetida).
-- Footprint ~18 x 19 studs, ~465 petalas, ~3.7k triangulos. Variantes por semente evitam repeticao visivel.
local AssetService = game:GetService("AssetService")

local PetalCarpet = {}
local cache = {}

local PALETTE = {
	Color3.new(1.0, 0.70, 0.84), Color3.new(0.98, 0.56, 0.78), Color3.new(1.0, 0.80, 0.90),
	Color3.new(0.92, 0.46, 0.72), Color3.new(1.0, 0.64, 0.82), Color3.new(0.95, 0.84, 0.92),
	Color3.new(0.84, 0.40, 0.62),
}
local HALF = { { 0.0, -0.50 }, { 0.30, -0.22 }, { 0.45, 0.12 }, { 0.34, 0.44 }, { 0.14, 0.50 }, { 0.0, 0.28 } }
local OUTLINE = {}
for _, p in ipairs(HALF) do table.insert(OUTLINE, p) end
for i = #HALF - 1, 2, -1 do table.insert(OUTLINE, { -HALF[i][1], HALF[i][2] }) end

function PetalCarpet.createTemplate(seed, petalBudget)
	seed = seed or 4021
	petalBudget = petalBudget or 560
	local key = seed .. ":" .. petalBudget
	if cache[key] then return cache[key] end
	local ok, em = pcall(function() return AssetService:CreateEditableMesh() end)
	if not ok or not em then return nil end
	local rng = Random.new(seed)
	local cores = {
		{ 0, 0, 1.0 },
		{ rng:NextNumber(-4, 4), rng:NextNumber(-4, 4), 0.8 },
		{ rng:NextNumber(-5, 5), rng:NextNumber(-5, 5), 0.7 },
	}
	local up = em:AddNormal(Vector3.new(0, 1, 0))
	local colorIds = {}
	local count = 0
	local minV, maxV = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	for i = 1, petalBudget do
		local c = cores[(i - 1) % 3 + 1]
		local r = (rng:NextNumber() ^ 0.72) * 9.0 * c[3]
		local th = rng:NextNumber() * math.pi * 2
		local px, pz = c[1] + math.cos(th) * r, c[2] + math.sin(th) * r
		local edge = math.sqrt(px * px + pz * pz)
		if edge > 9.3 or (edge > 6.8 and rng:NextNumber() < 0.5) then continue end
		local yaw = rng:NextNumber() * math.pi * 2
		local s = rng:NextNumber(0.72, 1.35)
		local W, L = 1.05 * s, 1.25 * s
		local py = 0.04 + rng:NextNumber() * 0.12 + (if edge < 3 then 0.05 else 0)
		local cy, sy = math.cos(yaw), math.sin(yaw)
		local ci = rng:NextInteger(1, #PALETTE)
		local shade = 0.86 + rng:NextNumber() * 0.14
		local ckey = ci * 100 + math.floor(shade * 50)
		local colorId = colorIds[ckey]
		if not colorId then
			local base = PALETTE[ci]
			colorId = em:AddColor(Color3.new(base.R * shade, base.G * shade, base.B * shade), 1)
			colorIds[ckey] = colorId
		end
		local ids = table.create(#OUTLINE)
		for k, o in ipairs(OUTLINE) do
			local lx, ly = o[1] * W, o[2] * L
			local v = Vector3.new(px + lx * cy - ly * sy, py + math.abs(o[1]) * 0.04 * s, pz + lx * sy + ly * cy)
			minV = minV:Min(v)
			maxV = maxV:Max(v)
			ids[k] = em:AddVertex(v)
		end
		-- leque a partir da base (contorno estrelado em relacao a base -> sem sobreposicao)
		for k = 2, #ids - 1 do
			local f = em:AddTriangle(ids[1], ids[k + 1], ids[k])
			em:SetFaceNormals(f, { up, up, up })
			em:SetFaceColors(f, { colorId, colorId, colorId })
		end
		count += 1
	end
	local okPart, mp = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromObject(em))
	end)
	if not okPart or not mp then
		em:Destroy()
		return nil
	end
	mp.Name = "DensePetalCarpet3D"
	mp.Anchored = true
	mp.CanCollide = false
	mp.CanTouch = false
	mp.CanQuery = false
	mp.CastShadow = false
	mp.DoubleSided = true
	mp.Material = Enum.Material.SmoothPlastic
	mp.Color = Color3.new(1, 1, 1)
	local entry = { template = mp, editableMesh = em, size = mp.Size, center = (minV + maxV) * 0.5, petals = count }
	cache[key] = entry
	return entry
end

return PetalCarpet
