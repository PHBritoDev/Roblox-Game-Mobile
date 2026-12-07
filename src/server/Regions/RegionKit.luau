-- V42: kit compartilhado para construir regioes grandes (terreno por campo de altura, caminhos,
-- rios de lava, malhas 3D geradas, luzes e colisores). Tudo deterministico por seed.
local AssetService = game:GetService("AssetService")
local Workspace = game:GetService("Workspace")

local RegionAssets = require(script.Parent:WaitForChild("RegionAssets"))

local Kit = {}

function Kit.smoothstep(e0, e1, x)
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

function Kit.lerp(a, b, t)
	return a + (b - a) * t
end

-- fbm 2D barato (math.noise) com rotacao entre oitavas para nao alinhar padroes
function Kit.fbm(x, z, octaves, seed)
	local sum, amp, freq, norm = 0, 1, 1, 0
	for i = 1, octaves do
		sum += math.noise(x * freq, z * freq, seed + i * 7.31) * amp
		norm += amp
		amp *= 0.5
		freq *= 2.03
		x, z = x * 0.8 - z * 0.6, x * 0.6 + z * 0.8
	end
	return sum / norm
end

-- Ridge noise (cristas afiadas, bom para arestas de rocha vulcanica)
function Kit.ridge(x, z, seed)
	return 1 - math.abs(math.noise(x, z, seed))
end

---------------------------------------------------------------------------
-- Caminhos amostrados + grade espacial (distancia rapida a estradas/rios)
---------------------------------------------------------------------------
local CELL = 64

local function gridKey(cx, cz)
	return cx * 100003 + cz
end

function Kit.newPathSet()
	return { grid = {}, samples = {} }
end

-- points: lista de Vector3 (Y ignorado) ; data: tabela por caminho (halfWidth, etc.)
function Kit.addPath(set, points, data, spacing)
	spacing = spacing or 8
	local path = { data = data, samples = {}, length = 0 }
	local acc = 0
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local seg = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		local len = seg.Magnitude
		local steps = math.max(1, math.ceil(len / spacing))
		for s = 0, steps - (if i < #points - 1 then 1 else 0) do
			local t = s / steps
			local p = { x = a.X + seg.X * t, z = a.Z + seg.Z * t, dist = acc + len * t, path = path }
			p.index = #path.samples + 1
			table.insert(path.samples, p)
			table.insert(set.samples, p)
		end
		acc += len
	end
	path.length = acc
	for _, p in ipairs(path.samples) do
		local cx, cz = math.floor(p.x / CELL), math.floor(p.z / CELL)
		local k = gridKey(cx, cz)
		local bucket = set.grid[k]
		if not bucket then
			bucket = {}
			set.grid[k] = bucket
		end
		table.insert(bucket, p)
	end
	return path
end

-- Retorna amostra mais proxima e distancia (busca 3x3 celulas => alcance garantido ~64 studs)
function Kit.nearest(set, x, z, filter)
	local cx, cz = math.floor(x / CELL), math.floor(z / CELL)
	local best, bestD = nil, math.huge
	for dx = -1, 1 do
		for dz = -1, 1 do
			local bucket = set.grid[gridKey(cx + dx, cz + dz)]
			if bucket then
				for _, p in ipairs(bucket) do
					if not filter or filter(p) then
						local ddx, ddz = p.x - x, p.z - z
						local d = ddx * ddx + ddz * ddz
						if d < bestD then
							bestD = d
							best = p
						end
					end
				end
			end
		end
	end
	return best, math.sqrt(bestD)
end

---------------------------------------------------------------------------
-- Escrita de terreno em blocos, com faixa vertical adaptativa por bloco
---------------------------------------------------------------------------
-- heightFn(x, z) -> height, material   (coordenadas de mundo)
function Kit.writeTerrain(minX, minZ, maxX, maxZ, baseY, heightFn, chunk, onProgress)
	local terrain = Workspace.Terrain
	chunk = chunk or 256
	local RES = 4
	local total = math.ceil((maxX - minX) / chunk) * math.ceil((maxZ - minZ) / chunk)
	local done = 0
	for x0 = minX, maxX - 1, chunk do
		for z0 = minZ, maxZ - 1, chunk do
			local nx = math.floor(math.min(chunk, maxX - x0) / RES)
			local nz = math.floor(math.min(chunk, maxZ - z0) / RES)
			local heights, mats, steepMats = table.create(nx), table.create(nx), table.create(nx)
			local hMax = baseY
			for ix = 1, nx do
				local hc, mc, sc = table.create(nz), table.create(nz), table.create(nz)
				for iz = 1, nz do
					local h, m, ms = heightFn(x0 + (ix - 0.5) * RES, z0 + (iz - 0.5) * RES)
					hc[iz] = h
					mc[iz] = m
					sc[iz] = ms or false
					if h > hMax then
						hMax = h
					end
				end
				heights[ix] = hc
				mats[ix] = mc
				steepMats[ix] = sc
			end
			-- Penhascos: material alternativo onde a inclinacao local passa de ~42 graus
			for ix = 1, nx do
				local hc, mc, sc = heights[ix], mats[ix], steepMats[ix]
				local hl, hr = heights[math.max(1, ix - 1)], heights[math.min(nx, ix + 1)]
				for iz = 1, nz do
					local ms = sc[iz]
					if ms then
						local gx = math.abs(hr[iz] - hl[iz])
						local gz = math.abs(hc[math.min(nz, iz + 1)] - hc[math.max(1, iz - 1)])
						if gx > 7.2 or gz > 7.2 then
							mc[iz] = ms
						end
					end
				end
			end
			local yTop = math.ceil((hMax + 4) / RES) * RES
			local ny = math.max(1, math.floor((yTop - baseY) / RES))
			local materials, occ = table.create(nx), table.create(nx)
			local AIR = Enum.Material.Air
			for ix = 1, nx do
				local mx, ox = table.create(ny), table.create(ny)
				local hc, mc = heights[ix], mats[ix]
				for iy = 1, ny do
					local bottom = baseY + (iy - 1) * RES
					local my, oy = table.create(nz), table.create(nz)
					for iz = 1, nz do
						local o = (hc[iz] - bottom) / RES
						if o <= 0 then
							my[iz] = AIR
							oy[iz] = 0
						else
							my[iz] = mc[iz]
							oy[iz] = if o > 1 then 1 else o
						end
					end
					mx[iy] = my
					ox[iy] = oy
				end
				materials[ix] = mx
				occ[ix] = ox
			end
			terrain:WriteVoxels(
				Region3.new(Vector3.new(x0, baseY, z0), Vector3.new(x0 + nx * RES, baseY + ny * RES, z0 + nz * RES)),
				RES,
				materials,
				occ
			)
			done += 1
			if onProgress then
				onProgress(done / total)
			end
			task.wait()
		end
	end
end

-- Volume flutuante (ilhas): fn(x,z) -> top, bottom, material ; nil = ar. Escreve so a caixa da ilha.
function Kit.writeVolume(minX, minZ, maxX, maxZ, yMin, yMax, fn)
	local terrain = Workspace.Terrain
	local RES = 4
	yMin = math.floor(yMin / RES) * RES
	yMax = math.ceil(yMax / RES) * RES
	local nx = math.floor((maxX - minX) / RES)
	local nz = math.floor((maxZ - minZ) / RES)
	local ny = math.max(1, math.floor((yMax - yMin) / RES))
	local tops, bots, mats, unders = table.create(nx), table.create(nx), table.create(nx), table.create(nx)
	for ix = 1, nx do
		local t, b, m, u = table.create(nz), table.create(nz), table.create(nz), table.create(nz)
		for iz = 1, nz do
			local top, bottom, mat, under = fn(minX + (ix - 0.5) * RES, minZ + (iz - 0.5) * RES)
			t[iz] = top or -math.huge
			b[iz] = bottom or math.huge
			m[iz] = mat or Enum.Material.Air
			u[iz] = under or m[iz]
		end
		tops[ix], bots[ix], mats[ix], unders[ix] = t, b, m, u
	end
	local AIR = Enum.Material.Air
	local materials, occ = table.create(nx), table.create(nx)
	for ix = 1, nx do
		local mx, ox = table.create(ny), table.create(ny)
		local t, b, m, u = tops[ix], bots[ix], mats[ix], unders[ix]
		for iy = 1, ny do
			local cb = yMin + (iy - 1) * RES
			local my, oy = table.create(nz), table.create(nz)
			for iz = 1, nz do
				local o = (math.min(t[iz], cb + RES) - math.max(b[iz], cb)) / RES
				if o <= 0 then
					my[iz] = AIR
					oy[iz] = 0
				else
					my[iz] = if cb + RES < t[iz] - 7 then u[iz] else m[iz]
					oy[iz] = if o > 1 then 1 else o
				end
			end
			mx[iy], ox[iy] = my, oy
		end
		materials[ix], occ[ix] = mx, ox
	end
	terrain:WriteVoxels(Region3.new(Vector3.new(minX, yMin, minZ), Vector3.new(minX + nx * RES, yMin + ny * RES, minZ + nz * RES)), RES, materials, occ)
end

---------------------------------------------------------------------------
-- Malhas 3D geradas (catalogo RegionAssets) com colisao adequada
---------------------------------------------------------------------------
local templates = {}

function Kit.template(key)
	if templates[key] ~= nil then
		return templates[key] or nil
	end
	local spec = RegionAssets[key]
	if not spec then
		templates[key] = false
		return nil
	end
	local fidelity = if spec.collision == "hull" then Enum.CollisionFidelity.Hull
		elseif spec.collision == "precise" then Enum.CollisionFidelity.PreciseConvexDecomposition
		else Enum.CollisionFidelity.Box
	local ok, mp = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromUri(spec.meshId), {
			CollisionFidelity = fidelity,
			RenderFidelity = Enum.RenderFidelity.Automatic,
		})
	end)
	if not ok or not mp then
		warn("[Regioes] malha indisponivel", key, mp)
		templates[key] = false
		return nil
	end
	mp.Name = key
	mp.Anchored = true
	mp.Material = spec.material or Enum.Material.SmoothPlastic
	mp.Color = Color3.new(1, 1, 1)
	pcall(function()
		mp.TextureContent = Content.fromUri(spec.textureId)
	end)
	mp.CanTouch = false
	mp.CastShadow = spec.shadow ~= false
	mp.CanCollide = spec.collision ~= nil and spec.collision ~= "none" and spec.collision ~= "trunk"
	mp.CanQuery = mp.CanCollide
	local entry = { part = mp, spec = spec }
	templates[key] = entry
	return entry
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.IgnoreWater = true

function Kit.groundAt(x, z, fromY)
	rayParams.FilterDescendantsInstances = { Workspace.Terrain }
	local hit = Workspace:Raycast(Vector3.new(x, fromY or 1400, z), Vector3.new(0, -2800, 0), rayParams)
	if hit then
		return hit.Position.Y, hit.Normal, hit.Material
	end
	return nil
end

-- Coloca uma malha do catalogo; opts: scale, yaw, tilt (alinha ao relevo 0..1), sink, y, parent, tint, name
function Kit.place(key, x, z, opts, parent)
	opts = opts or {}
	local entry = Kit.template(key)
	if not entry then
		return nil
	end
	local spec = entry.spec
	local y, normal = opts.y, Vector3.yAxis
	if not y then
		local gy, n = Kit.groundAt(x, z, opts.rayFrom)
		if not gy then
			return nil
		end
		y, normal = gy, n
	end
	local scale = opts.scale or 1
	local native = entry.part.Size
	local size = native * (spec.size.Y / native.Y) * scale
	-- encostas: apoia a peca no ponto MAIS BAIXO da base (nunca fica flutuando no lado de baixo do declive);
	-- em penhascos (desnivel maior que ~45% da altura) a peca nao e colocada
	if not opts.y and not opts.allowFloat then
		local rr = math.max(size.X, size.Z) * 0.36
		local lowest = y
		for k = 0, 5 do
			local a = k * math.pi / 3
			local gy2 = Kit.groundAt(x + math.cos(a) * rr, z + math.sin(a) * rr, opts.rayFrom)
			if gy2 and gy2 < lowest then
				lowest = gy2
			end
		end
		if y - lowest > size.Y * 0.45 then
			return nil
		end
		y = lowest
	end
	local mp = entry.part:Clone()
	mp.Size = size
	if opts.tint then
		mp.Color = opts.tint
	end
	local up = Vector3.yAxis:Lerp(normal, opts.tilt or 0).Unit
	local yaw = opts.yaw or 0
	local base = CFrame.new(x, y, z)
	if (up - Vector3.yAxis).Magnitude > 1e-3 then
		local axis = Vector3.yAxis:Cross(up)
		local ang = math.acos(math.clamp(Vector3.yAxis:Dot(up), -1, 1))
		base *= CFrame.fromAxisAngle(axis.Unit, ang)
	end
	local sink = opts.sink or spec.sink or 0.06
	mp.CFrame = base * CFrame.Angles(0, yaw, 0) * CFrame.new(0, size.Y * (0.5 - sink), 0)
	if opts.name then
		mp.Name = opts.name
	end
	if spec.collision == "trunk" then
		-- colisor simples do tronco: arvores nao bloqueiam com o galho inteiro
		local trunk = Instance.new("Part")
		trunk.Name = "ColisorTronco"
		trunk.Shape = Enum.PartType.Cylinder
		local r = math.max(1.6, size.X * (spec.trunkRatio or 0.16))
		trunk.Size = Vector3.new(size.Y * 0.62, r, r)
		trunk.CFrame = base * CFrame.new(0, size.Y * 0.31, 0) * CFrame.Angles(0, 0, math.rad(90))
		trunk.Transparency = 1
		trunk.Anchored = true
		trunk.CanTouch = false
		trunk.CastShadow = false
		trunk.Parent = mp
	end
	mp.Parent = parent or opts.parent
	return mp
end

-- v44: composicao curada (substitui o espalhamento em grade). Um grupo = peca principal no centro
-- + pecas menores em espiral aurea ao redor, escala decrescente, cada uma com proposito no lugar.
-- off: deslocamento local->mundo; accept(xLocal, zLocal) -> false descarta (estrada, rio, reserva).
function Kit.cluster(key, cx, cz, n, radius, opts, parent, accept)
	opts = opts or {}
	local off = opts.off or Vector3.zero
	local rng = Random.new(math.floor(cx * 7.3 + cz * 13.1 + n))
	local s0, s1 = opts.scaleMax or 1.5, opts.scaleMin or 0.8
	local placed = 0
	for i = 0, n - 1 do
		local t = if n > 1 then i / (n - 1) else 0
		local a = (opts.a0 or 0) + i * 2.39996 + rng:NextNumber(-0.35, 0.35)
		local r = if i == 0 and opts.hero ~= false then 0 else radius * math.sqrt((i + 0.3) / n) * rng:NextNumber(0.85, 1.12)
		local x, z = cx + math.cos(a) * r, cz + math.sin(a) * r
		if not accept or accept(x, z) then
			local o = {
				scale = (s0 + (s1 - s0) * t) * rng:NextNumber(0.9, 1.1),
				yaw = if opts.faceOut then math.atan2(x - cx, z - cz) else rng:NextNumber(0, 6.283),
				tilt = opts.tilt or 0,
				rayFrom = opts.rayFrom,
				tint = opts.tint,
			}
			if Kit.place(key, x + off.X, z + off.Z, o, parent) then
				placed += 1
			end
		end
	end
	return placed
end

-- pecas alinhadas ao longo de um caminho (margem de rio, borda de canion), alternando os lados
function Kit.alongPath(key, pts, every, sideOff, opts, parent, accept)
	opts = opts or {}
	local off = opts.off or Vector3.zero
	local placed, acc, nextAt, side = 0, 0, every * 0.5, 1
	local rng = Random.new(#pts * 31 + every)
	for i = 1, #pts - 1 do
		local a, b = Vector2.new(pts[i][1], pts[i][2]), Vector2.new(pts[i + 1][1], pts[i + 1][2])
		local seg = b - a
		local len = seg.Magnitude
		if len > 0 then
			local dir = seg.Unit
			local nrm = Vector2.new(-dir.Y, dir.X)
			while nextAt <= acc + len do
				local p = a + dir * (nextAt - acc) + nrm * (sideOff * side + rng:NextNumber(-6, 6))
				if not accept or accept(p.X, p.Y) then
					local o = { scale = rng:NextNumber(opts.scaleMin or 0.9, opts.scaleMax or 1.4), yaw = rng:NextNumber(0, 6.283), tilt = opts.tilt or 0, rayFrom = opts.rayFrom }
					if Kit.place(key, p.X + off.X, p.Y + off.Z, o, parent) then
						placed += 1
					end
				end
				if opts.alternate ~= false then
					side = -side
				end
				nextAt += every * rng:NextNumber(0.8, 1.25)
			end
			acc += len
		end
	end
	return placed
end

---------------------------------------------------------------------------
-- Superficie de lava em faixa (segue um caminho com perfil de altura)
---------------------------------------------------------------------------
local LAVA_CORE = Color3.fromRGB(255, 92, 18)
local CRUST_TEX = "rbxassetid://94072284350527" -- textura de rachaduras do projeto (VFXKit.Crack)

-- Lava (v43): sem colisao (o jogador afunda ate o leito), crosta em duas camadas com velocidades
-- diferentes, veios incandescentes e tag "Lava" para o dano no servidor e o efeito de camera no cliente.
local CollectionService = game:GetService("CollectionService")
Kit.LAVA_SINK = 4.5 -- profundidade da lava sobre o leito (jogador fica com o corpo dentro)
Kit.LAVA_BELOW_RIM = 7.6 -- distancia minima entre a borda e a superficie (>= 2 m)

function Kit.lavaSlab(cf, size, parent, opts)
	opts = opts or {}
	local p = Instance.new("Part")
	p.Name = "Lava"
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Material = Enum.Material.Neon
	p.Color = opts.color or LAVA_CORE
	p.CastShadow = false
	p.CanTouch = false
	p.CanCollide = false
	p:SetAttribute("LavaDamage", opts.damage or 26)
	local face = opts.face or Enum.NormalId.Top
	-- crosta escura (placas que derivam devagar)
	local crust = Instance.new("Texture")
	crust.Name = "CrostaLava"
	crust.Texture = CRUST_TEX
	crust.Face = face
	crust.StudsPerTileU = opts.tile or 46
	crust.StudsPerTileV = opts.tile or 46
	crust.Color3 = opts.crustColor or Color3.fromRGB(46, 14, 8)
	crust.Transparency = 0.12
	crust.Parent = p
	-- segunda camada: fissuras quentes, menores e mais rapidas (parallax de fluxo)
	local veins = Instance.new("Texture")
	veins.Name = "CrostaLava"
	veins.Texture = CRUST_TEX
	veins.Face = face
	veins.StudsPerTileU = (opts.tile or 46) * 0.47
	veins.StudsPerTileV = (opts.tile or 46) * 0.53
	veins.Color3 = opts.veinColor or Color3.fromRGB(255, 186, 90)
	veins.Transparency = 0.55
	veins:SetAttribute("FlowMult", 1.7)
	veins:SetAttribute("Drift", 0.35)
	veins.Parent = p
	p:SetAttribute("LavaFlow", opts.flow or 3)
	CollectionService:AddTag(p, "Lava")
	p.Parent = parent
	return p
end

-- Perfil de canal de lava: leito plano, paredes ingremes, borda que volta ao relevo natural.
-- bed = altura do leito; rd = distancia ao eixo; retorna a nova altura (nunca acima do relevo).
function Kit.lavaChannelHeight(h, bed, rim, rd, hw, bank)
	local WALL = 4
	if rd >= hw + WALL + bank then
		return h
	end
	local target
	if rd < hw then
		target = bed
	elseif rd < hw + WALL then
		target = Kit.lerp(bed, rim, Kit.smoothstep(hw, hw + WALL, rd) ^ 0.6)
	else
		target = rim
	end
	return math.min(h, Kit.lerp(target, h, Kit.smoothstep(hw + WALL, hw + WALL + bank, rd)))
end

-- samples: lista {x,z,y = superficie da lava}; hw = meia largura do leito.
-- Cria placas que acompanham o desnivel + estratos de rocha nas paredes + brilho vindo de baixo.
function Kit.lavaChannel(samples, hw, parent, every, opts)
	opts = opts or {}
	every = every or 3
	local made = 0
	local i = 1
	local width = hw * 2 + 2.6
	local thick = Kit.LAVA_SINK + 1
	while i < #samples do
		local j = math.min(#samples, i + every)
		local a, b = samples[i], samples[j]
		local pa, pb = Vector3.new(a.x, a.y, a.z), Vector3.new(b.x, b.y, b.z)
		local len = (pb - pa).Magnitude
		if len > 0.5 then
			local mid = (pa + pb) * 0.5
			local cf = CFrame.lookAt(mid, pb)
			local slope = math.abs(pa.Y - pb.Y) / len
			local flow = math.clamp((opts.flow or 2.6) + slope * 38 + math.noise(made * 0.37, 4.2) * 0.9, 1.2, 11)
			local slab = Kit.lavaSlab(cf * CFrame.new(0, -thick * 0.5, 0), Vector3.new(width, thick, len + width * 0.25), parent, {
				flow = flow,
				damage = opts.damage,
				color = opts.color,
				veinColor = opts.veinColor,
			})
			made += 1
			if opts.strata ~= false then
				for side = -1, 1, 2 do
					-- estrato de basalto saliente + filete incandescente refletindo a lava
					Kit.part(parent, "EstratoDeRocha", Vector3.new(1.6, 2.4, len + 1), cf * CFrame.new(side * (hw + 2.1), 2.4, 0), opts.strataColor or Color3.fromRGB(38, 32, 34), Enum.Material.Basalt, { CastShadow = false })
					Kit.part(parent, "EstratoClaro", Vector3.new(1.2, 1.1, len + 1), cf * CFrame.new(side * (hw + 2.4), 4.9, 0), Color3.fromRGB(70, 58, 54), Enum.Material.Slate, { CastShadow = false })
					Kit.part(parent, "ReflexoDaLava", Vector3.new(0.5, 0.7, len + 1), cf * CFrame.new(side * (hw + 1.1), 0.75, 0), opts.reflectColor or Color3.fromRGB(255, 120, 40), Enum.Material.Neon, { CanCollide = false, CastShadow = false, Transparency = 0.35, CanQuery = false })
				end
			end
			if made % (opts.lightEvery or 7) == 0 then
				local l = Kit.pointLight(slab, opts.lightColor or Color3.fromRGB(255, 110, 40), math.clamp(width * 1.4, 16, 34), 1.5, false)
				l:SetAttribute("DecorLight", true)
			end
		end
		i = j
	end
	return made
end

-- Compatibilidade: rio de lava simples (largura total), agora tambem sem colisao
function Kit.lavaRiver(samples, width, parent, every)
	return Kit.lavaChannel(samples, math.max(2, (width - 2.6) * 0.5), parent, every, { strata = false })
end

-- Bacia de lava escavada no terreno (pocas/lagos sobre plataformas): bordas em camadas de rocha,
-- superficie bem abaixo da borda e leito raso para o jogador afundar sem ficar preso.
function Kit.lavaBasin(center, radius, rimY, parent, opts)
	opts = opts or {}
	local terrain = Workspace.Terrain
	local depthTop = opts.depth or Kit.LAVA_BELOW_RIM
	local lavaTop = rimY - depthTop
	local floorY = lavaTop - Kit.LAVA_SINK
	local bands = { Enum.Material.Basalt, Enum.Material.Slate, Enum.Material.CrackedLava, Enum.Material.Basalt, Enum.Material.Rock }
	local y = floorY - 2
	local k = 1
	while y < rimY do
		local h = math.min(2.2, rimY - y)
		terrain:FillCylinder(CFrame.new(center.X, y + h * 0.5, center.Z), h, radius + 2.5, bands[(k - 1) % #bands + 1])
		y += h
		k += 1
	end
	terrain:FillCylinder(CFrame.new(center.X, (floorY + rimY + 6) * 0.5, center.Z), rimY + 6 - floorY, radius, Enum.Material.Air)
	terrain:FillCylinder(CFrame.new(center.X, floorY - 1, center.Z), 2, radius + 0.5, Enum.Material.Basalt)
	local lava = Kit.lavaSlab(CFrame.new(center.X, lavaTop - (Kit.LAVA_SINK + 1) * 0.5, center.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Vector3.new(Kit.LAVA_SINK + 1, radius * 2 + 1, radius * 2 + 1), parent, { face = Enum.NormalId.Right, damage = opts.damage, color = opts.color, veinColor = opts.veinColor, flow = opts.flow or 1.1 })
	lava.Shape = Enum.PartType.Cylinder
	lava.Name = opts.name or "BaciaDeLava"
	local l = Kit.pointLight(lava, opts.lightColor or Color3.fromRGB(255, 110, 40), radius * 1.3, 2, false)
	l:SetAttribute("DecorLight", true)
	return lava, lavaTop
end

---------------------------------------------------------------------------
-- Luzes e fogo
---------------------------------------------------------------------------
function Kit.pointLight(parent, color, range, brightness, shadows)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = shadows == true
	l.Parent = parent
	return l
end

local FLAME_TEX = "rbxassetid://77428925536590"
local SPARK_TEX = "rbxassetid://86303642909731"
local GLOW_TEX = "rbxassetid://111525707427788"

function Kit.fire(attachParent, offset, scale, color, lightRange)
	scale = scale or 1
	color = color or Color3.fromRGB(255, 140, 50)
	local a = Instance.new("Attachment")
	a.Name = "Chama"
	a.Position = offset or Vector3.zero
	a.Parent = attachParent
	local f = Instance.new("ParticleEmitter")
	f.Name = "Labareda"
	f.Texture = FLAME_TEX
	f.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 0.95, 0.75)),
		ColorSequenceKeypoint.new(0.35, color),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 24, 10)),
	})
	f.LightEmission = 1
	f.LightInfluence = 0
	f.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6 * scale), NumberSequenceKeypoint.new(0.6, 1.2 * scale), NumberSequenceKeypoint.new(1, 0.1) })
	f.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.7, 0.45), NumberSequenceKeypoint.new(1, 1) })
	f.Lifetime = NumberRange.new(0.45, 0.8)
	f.Rate = 14
	f.Speed = NumberRange.new(3 * scale, 5 * scale)
	f.SpreadAngle = Vector2.new(8, 8)
	f.Rotation = NumberRange.new(-20, 20)
	f.RotSpeed = NumberRange.new(-40, 40)
	f.Acceleration = Vector3.new(0, 2, 0)
	f.Parent = a
	local s = Instance.new("ParticleEmitter")
	s.Name = "Fagulhas"
	s.Texture = SPARK_TEX
	s.Color = ColorSequence.new(Color3.fromRGB(255, 196, 110), color)
	s.LightEmission = 1
	s.LightInfluence = 0
	s.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18 * scale), NumberSequenceKeypoint.new(1, 0) })
	s.Lifetime = NumberRange.new(1.2, 2.4)
	s.Rate = 3
	s.Speed = NumberRange.new(4, 8)
	s.SpreadAngle = Vector2.new(30, 30)
	s.Acceleration = Vector3.new(0.6, 1.5, 0)
	s.Drag = 0.6
	s.Parent = a
	if lightRange and lightRange > 0 then
		Kit.pointLight(a, color, lightRange, 1.6, false)
	end
	return a
end

-- Brilho suave sem particula (para fendas/crateras: barato e legivel a distancia)
-- Braseiro montado em pecas (v43): base de basalto, pernas de ferro, bacia e brasas incandescentes.
-- Substitui a malha antiga que tinha uma chama esculpida estatica: aqui so existe o fogo fluido.
function Kit.brazier(x, z, parent, opts)
	opts = opts or {}
	local s = opts.scale or 1.4
	local y = opts.y or Kit.groundAt(x, z)
	if not y then
		return nil
	end
	local color = opts.color or Color3.fromRGB(255, 132, 44)
	local iron = Color3.fromRGB(34, 30, 32)
	local m = Instance.new("Model")
	m.Name = opts.name or "Braseiro"
	local yaw = opts.yaw or ((x * 0.37 + z * 0.11) % 6.28)
	local base = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0)
	Kit.part(m, "Base", Vector3.new(1.2 * s, 2.6 * s, 2.6 * s), base * CFrame.new(0, 0.5 * s, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(46, 40, 44), Enum.Material.Basalt, { Shape = Enum.PartType.Cylinder })
	Kit.part(m, "Coluna", Vector3.new(2.6 * s, 1.1 * s, 1.1 * s), base * CFrame.new(0, 2.3 * s, 0) * CFrame.Angles(0, 0, math.rad(90)), iron, Enum.Material.Metal, { Shape = Enum.PartType.Cylinder })
	for i = 0, 2 do
		local a = i / 3 * math.pi * 2
		Kit.part(m, "Garra", Vector3.new(0.35 * s, 1.9 * s, 0.35 * s), base * CFrame.Angles(0, a, 0) * CFrame.new(0, 3.4 * s, 0.95 * s) * CFrame.Angles(math.rad(-28), 0, 0), iron, Enum.Material.Metal, { CanCollide = false })
	end
	local bowl = Kit.part(m, "Bacia", Vector3.new(0.9 * s, 3.4 * s, 3.4 * s), base * CFrame.new(0, 4.1 * s, 0) * CFrame.Angles(0, 0, math.rad(90)), iron, Enum.Material.CorrodedMetal, { Shape = Enum.PartType.Cylinder })
	Kit.part(m, "Aro", Vector3.new(0.3 * s, 3.8 * s, 3.8 * s), base * CFrame.new(0, 4.55 * s, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(60, 46, 40), Enum.Material.Metal, { Shape = Enum.PartType.Cylinder, CanCollide = false })
	local coals = Kit.part(m, "Brasas", Vector3.new(0.4 * s, 2.9 * s, 2.9 * s), base * CFrame.new(0, 4.6 * s, 0) * CFrame.Angles(0, 0, math.rad(90)), color:Lerp(Color3.fromRGB(120, 20, 6), 0.35), Enum.Material.Neon, { Shape = Enum.PartType.Cylinder, CanCollide = false, CastShadow = false })
	Kit.part(m, "Carvao", Vector3.new(0.5 * s, 2.2 * s, 2.2 * s), base * CFrame.new(0, 4.75 * s, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(24, 20, 20), Enum.Material.Slate, { Shape = Enum.PartType.Cylinder, CanCollide = false, CastShadow = false, Transparency = 0.25 })
	m.PrimaryPart = bowl
	local focus = Kit.part(m, "FocoDoFogo", Vector3.new(0.4, 0.4, 0.4), base * CFrame.new(0, 4.85 * s, 0), color, Enum.Material.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false })
	Kit.fire(focus, Vector3.zero, s * 0.9, color, if opts.light == false then 0 else (opts.lightRange or 22))
	focus:SetAttribute("AmbientFire", true)
	m.Parent = parent
	return focus, m
end

-- v43: estatuas vivas (poucas por area, hierarquia visual). kind: "Inferno" | "Paradise" | "Volcano"
local VORTEX_TEX = "rbxassetid://93009150790641"
local SMOKE_TEX = "rbxassetid://104075324509448"
function Kit.livingStatue(mp, kind, parent)
	if not mp then
		return
	end
	local S = mp.Size
	parent = parent or mp.Parent
	mp:SetAttribute("LivingStatue", kind)
	if kind == "Inferno" then
		-- olhos em vortice vermelho girando
		for s = -1, 1, 2 do
			local a = Instance.new("Attachment")
			a.Name = "OlhoVortice"
			-- v44: posicao medida na malha (raycast na textura dos olhos): rente a superficie do olho
			a.Position = Vector3.new(s * S.X * 0.0385, S.Y * 0.387, -S.Z * 0.272)
			a.Parent = mp
			local e = Instance.new("ParticleEmitter")
			e.Texture = VORTEX_TEX
			e.Color = ColorSequence.new(Color3.fromRGB(255, 60, 40), Color3.fromRGB(160, 0, 10))
			e.LightEmission = 1
			e.LightInfluence = 0
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, S.X * 0.04), NumberSequenceKeypoint.new(1, S.X * 0.046) })
			e.ZOffset = S.Z * 0.02
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.1), NumberSequenceKeypoint.new(1, 1) })
			e.Lifetime = NumberRange.new(1.2, 1.2)
			e.Rate = 2.5
			e.Speed = NumberRange.new(0, 0)
			e.Rotation = NumberRange.new(0, 360)
			e.RotSpeed = NumberRange.new(-260, -200)
			e.LockedToPart = true
			e.Orientation = Enum.ParticleOrientation.FacingCamera
			e.Parent = a
			Kit.pointLight(a, Color3.fromRGB(255, 40, 30), 6, 1.2, false)
		end
		-- aura escura fluida subindo do corpo
		local au = Instance.new("Attachment")
		au.Name = "AuraSombria"
		au.Position = Vector3.new(0, -S.Y * 0.1, 0)
		au.Parent = mp
		local smoke = Instance.new("ParticleEmitter")
		smoke.Texture = SMOKE_TEX
		smoke.Color = ColorSequence.new(Color3.fromRGB(30, 8, 20), Color3.fromRGB(70, 10, 30))
		smoke.LightEmission = 0
		smoke.LightInfluence = 0.3
		smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, S.X * 0.18), NumberSequenceKeypoint.new(1, S.X * 0.42) })
		smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.55), NumberSequenceKeypoint.new(1, 1) })
		smoke.Lifetime = NumberRange.new(3, 5)
		smoke.Rate = 5
		smoke.Speed = NumberRange.new(1.5, 3)
		smoke.SpreadAngle = Vector2.new(30, 30)
		smoke.RotSpeed = NumberRange.new(-30, 30)
		smoke.Shape = Enum.ParticleEmitterShape.Box
		smoke.Parent = au
		-- runas pulsantes no chao em volta
		for k = 0, 5 do
			local ang = k / 6 * math.pi * 2
			local r = math.max(S.X, S.Z) * 0.62
			local base = mp.Position - Vector3.new(0, S.Y * 0.5 - 0.2, 0)
			local rune = Kit.part(parent, "RunaPulsante", Vector3.new(3.2, 0.3, 1), CFrame.new(base) * CFrame.Angles(0, ang, 0) * CFrame.new(0, 0, r), Color3.fromRGB(255, 36, 30), Enum.Material.Neon, { CanCollide = false, CastShadow = false, CanQuery = false })
			rune:SetAttribute("Pulse", 2 + k * 0.4)
		end
	elseif kind == "Paradise" then
		-- arcos de aureola branco/dourado girando devagar sobre a cabeca
		for k = 1, 2 do
			local ring = Kit.part(parent, "ArcoDeAureola", Vector3.new(0.5, S.X * (0.32 + k * 0.1), S.X * (0.32 + k * 0.1)), CFrame.new(mp.Position + Vector3.new(0, S.Y * 0.52 + k * 1.5, 0)) * CFrame.Angles(math.rad(k * 14), 0, math.rad(90)), if k == 1 then Color3.fromRGB(255, 224, 140) else Color3.fromRGB(255, 252, 240), Enum.Material.Neon, { Shape = Enum.PartType.Cylinder, CanCollide = false, CastShadow = false, CanQuery = false, Transparency = 0.55 })
			ring:SetAttribute("Spin", if k == 1 then 0.35 else -0.22)
			ring:SetAttribute("Halo", true)
		end
		local a = Instance.new("Attachment")
		a.Position = Vector3.new(0, S.Y * 0.2, 0)
		a.Parent = mp
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxassetid://111525707427788"
		e.Color = ColorSequence.new(Color3.fromRGB(255, 246, 220), Color3.fromRGB(255, 214, 140))
		e.LightEmission = 1
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.4, 0.5), NumberSequenceKeypoint.new(1, 0) })
		e.Lifetime = NumberRange.new(3, 5)
		e.Rate = 1.2
		e.Speed = NumberRange.new(0.5, 1.5)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Acceleration = Vector3.new(0, 0.6, 0)
		e.Shape = Enum.ParticleEmitterShape.Box
		e.Parent = a
		Kit.pointLight(a, Color3.fromRGB(255, 236, 200), 18, 0.8, false)
	elseif kind == "Volcano" then
		-- fissuras de magma pulsando no chao em volta (e brasas finas)
		local base = mp.Position - Vector3.new(0, S.Y * 0.5 - 0.25, 0)
		for k = 0, 7 do
			local ang = k / 8 * math.pi * 2 + math.noise(k, 1.3) * 0.4
			local r = math.max(S.X, S.Z) * (0.45 + 0.2 * ((k % 3) / 2))
			local f = Kit.part(parent, "FissuraDeMagma", Vector3.new(0.7, 0.35, r * 0.7), CFrame.new(base) * CFrame.Angles(0, ang, 0) * CFrame.new(0, 0, r * 0.75) * CFrame.Angles(0, math.noise(k, 4) * 0.6, 0), Color3.fromRGB(255, 110, 30), Enum.Material.Neon, { CanCollide = false, CastShadow = false, CanQuery = false })
			f:SetAttribute("Pulse", 1.2 + k * 0.17)
		end
		local a = Instance.new("Attachment")
		a.Position = Vector3.new(0, -S.Y * 0.35, 0)
		a.Parent = mp
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxassetid://86303642909731"
		e.Color = ColorSequence.new(Color3.fromRGB(255, 214, 140), Color3.fromRGB(255, 90, 20))
		e.LightEmission = 1
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
		e.Lifetime = NumberRange.new(2, 4)
		e.Rate = 4
		e.Speed = NumberRange.new(2, 5)
		e.SpreadAngle = Vector2.new(40, 40)
		e.Shape = Enum.ParticleEmitterShape.Box
		e.Parent = a
	end
	local CollectionService = game:GetService("CollectionService")
	CollectionService:AddTag(mp, "LivingStatue")
end

function Kit.glowBillboard(parent, offset, size, color, alpha, maxDistance)
	local a = Instance.new("Attachment")
	a.Position = offset or Vector3.zero
	a.Parent = parent
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(size, size)
	bb.LightInfluence = 0
	bb.Brightness = 2
	bb.MaxDistance = maxDistance or 2600
	bb.Adornee = a
	bb.Parent = a
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromScale(1, 1)
	img.Image = GLOW_TEX
	img.ImageColor3 = color
	img.ImageTransparency = alpha or 0.4
	img.Parent = bb
	return a
end

function Kit.part(parent, name, size, cf, color, material, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.Basalt
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanTouch = false
	if props then
		for k, v in pairs(props) do
			p[k] = v
		end
	end
	p.Parent = parent
	return p
end

function Kit.folder(parent, name)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

---------------------------------------------------------------------------
-- Mundo continuo: vales (passos) compartilhados e cordilheira de fronteira
---------------------------------------------------------------------------
-- pts = { {x, z, piso}, ... } ; retorna distancia ao eixo e altura do piso no ponto mais proximo
function Kit.corridorAt(pts, x, z)
	local bestD, bestY = math.huge, 0
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local abx, abz = b[1] - a[1], b[2] - a[2]
		local len2 = abx * abx + abz * abz
		local t = if len2 > 0 then math.clamp(((x - a[1]) * abx + (z - a[2]) * abz) / len2, 0, 1) else 0
		local px, pz = a[1] + abx * t, a[2] + abz * t
		local d = math.sqrt((x - px) ^ 2 + (z - pz) ^ 2)
		if d < bestD then
			bestD, bestY = d, a[3] + (b[3] - a[3]) * t
		end
	end
	return bestD, bestY
end

-- Esculpe o vale: piso plano no eixo e paredes suaves ate o relevo original
function Kit.carveCorridor(h, corridor, x, z)
	local reach = corridor.hw + corridor.wall
	local bb = corridor.bbox
	if not bb then
		bb = { math.huge, math.huge, -math.huge, -math.huge }
		for _, p in ipairs(corridor.pts) do
			bb[1], bb[2] = math.min(bb[1], p[1] - reach), math.min(bb[2], p[2] - reach)
			bb[3], bb[4] = math.max(bb[3], p[1] + reach), math.max(bb[4], p[2] + reach)
		end
		corridor.bbox = bb
	end
	if x < bb[1] or x > bb[3] or z < bb[2] or z > bb[4] then
		return h, math.huge
	end
	local d, floorY = Kit.corridorAt(corridor.pts, x, z)
	if d >= reach then
		return h, d
	end
	local k = Kit.smoothstep(corridor.hw, reach, d)
	-- paredes do vale com degraus naturais de rocha (nao uma calha lisa)
	local wallH = Kit.lerp(floorY, h, k ^ 1.35)
	return wallH, d
end

-- Cordilheira de fronteira em coordenadas de MUNDO: regioes vizinhas usam a mesma funcao junto a
-- divisa, entao as cristas se encontram sem degrau.
function Kit.sharedRim(wx, wz)
	return 175 + 135 * Kit.ridge(wx / 280, wz / 280, 13.7) ^ 2 + 38 * Kit.fbm(wx / 85, wz / 85, 2, 17)
end

return Kit
