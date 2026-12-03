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

---------------------------------------------------------------------------
-- Superficie de lava em faixa (segue um caminho com perfil de altura)
---------------------------------------------------------------------------
local LAVA_CORE = Color3.fromRGB(255, 92, 18)
local CRUST_TEX = "rbxassetid://94072284350527" -- textura de rachaduras do projeto (VFXKit.Crack)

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
	p.CanCollide = true
	p:SetAttribute("LavaDamage", opts.damage or 26)
	-- crosta escura flutuante (animada no cliente: atributo LavaFlow)
	local crust = Instance.new("Texture")
	crust.Name = "CrostaLava"
	crust.Texture = CRUST_TEX
	crust.Face = Enum.NormalId.Top
	crust.StudsPerTileU = opts.tile or 46
	crust.StudsPerTileV = opts.tile or 46
	crust.Color3 = Color3.fromRGB(46, 14, 8)
	crust.Transparency = 0.12
	crust.Parent = p
	p:SetAttribute("LavaFlow", opts.flow or 3)
	p.Parent = parent
	return p
end

-- samples: lista {x,z,y} seguindo o leito; cria segmentos inclinados que acompanham o desnivel
function Kit.lavaRiver(samples, width, parent, every)
	every = every or 3
	local made = 0
	local i = 1
	while i < #samples do
		local j = math.min(#samples, i + every)
		local a, b = samples[i], samples[j]
		local pa, pb = Vector3.new(a.x, a.y, a.z), Vector3.new(b.x, b.y, b.z)
		local len = (pb - pa).Magnitude
		if len > 0.5 then
			local mid = (pa + pb) * 0.5
			local cf = CFrame.lookAt(mid, pb)
			Kit.lavaSlab(cf * CFrame.new(0, -1, 0), Vector3.new(width, 2, len + width * 0.35), parent, { flow = 4 })
			made += 1
		end
		i = j
	end
	return made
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
