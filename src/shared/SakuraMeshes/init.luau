-- Blender 5.3 Sakura 3D Mesh Loader (EditableMesh + EditableImage + MeshPartAsync).
local AssetService = game:GetService("AssetService")

local HeroData = require(script:WaitForChild("HeroData"))
local ArchingWeepingData = require(script:WaitForChild("ArchingWeepingData"))
local GroveHorizonData = require(script:WaitForChild("GroveHorizonData"))
local PropsData = require(script:WaitForChild("PropsData"))
local RpgData = require(script:WaitForChild("RpgData"))
local V40AssetsData = require(script:WaitForChild("V40AssetsData"))
local CraneData = require(script:WaitForChild("CraneData"))
-- Peles V40: um ModuleScript por personagem (SkinsV40_<Rig>), cada um abaixo do limite de 200k caracteres
local SkinsV40Data = {}
for _, child in ipairs(script:GetChildren()) do
	if child:IsA("ModuleScript") and child.Name:sub(1, 9) == "SkinsV40_" then
		local ok, data = pcall(require, child)
		if ok and type(data) == "table" then
			for k, v in pairs(data) do SkinsV40Data[k] = v end
		end
	end
end
local Textures = require(script:WaitForChild("Textures"))

local MESH_CATALOG = {}
for _, group in ipairs({ HeroData, ArchingWeepingData, GroveHorizonData, PropsData, RpgData, V40AssetsData, CraneData, SkinsV40Data }) do
	for name, spec in pairs(group) do
		MESH_CATALOG[name] = spec
	end
end

local B64_LUT = table.create(256, 0)
do
	local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	for i = 1, #alphabet do
		B64_LUT[string.byte(alphabet, i)] = i - 1
	end
end

local function decodeBase64(b64)
	local clean = string.gsub(b64, "%s+", "")
	local n = #clean
	local pad = 0
	if string.sub(clean, -2) == "==" then
		pad = 2
	elseif string.sub(clean, -1) == "=" then
		pad = 1
	end
	local outLen = math.floor(n * 3 / 4) - pad
	local buf = buffer.create(outLen)
	local outIdx = 0
	for i = 1, n, 4 do
		local c0 = B64_LUT[string.byte(clean, i)] or 0
		local c1 = B64_LUT[string.byte(clean, i + 1)] or 0
		local c2 = B64_LUT[string.byte(clean, i + 2)] or 0
		local c3 = B64_LUT[string.byte(clean, i + 3)] or 0
		local triple = bit32.bor(bit32.lshift(c0, 18), bit32.lshift(c1, 12), bit32.lshift(c2, 6), c3)
		if outIdx < outLen then
			buffer.writeu8(buf, outIdx, bit32.band(bit32.rshift(triple, 16), 255))
			outIdx += 1
		end
		if outIdx < outLen then
			buffer.writeu8(buf, outIdx, bit32.band(bit32.rshift(triple, 8), 255))
			outIdx += 1
		end
		if outIdx < outLen then
			buffer.writeu8(buf, outIdx, bit32.band(triple, 255))
			outIdx += 1
		end
	end
	return buf
end

local SakuraMeshes = {}
local templateCache = {}

function SakuraMeshes.getSpec(name)
	return MESH_CATALOG[name]
end

-- Perfil do tronco (fatias horizontais na base da malha) para gerar hitboxes simples que
-- seguem o tronco visual real (inclusive troncos inclinados), parando onde os galhos abrem.
function SakuraMeshes.buildTrunkProfile(points, minY, sy)
	local SLICES = 10
	local band = sy * 0.5 / SLICES
	local bins = {}
	for _, p in ipairs(points) do
		local i = math.clamp(math.floor((p.Y - minY) / band) + 1, 1, SLICES)
		bins[i] = bins[i] or {}
		table.insert(bins[i], p)
	end
	local profile = {}
	local r0 = nil
	for i = 1, SLICES do
		local pts = bins[i]
		if not pts or #pts < 4 then
			if #profile > 0 then break end
			continue
		end
		local sx, sz = 0, 0
		for _, p in ipairs(pts) do sx += p.X; sz += p.Z end
		local c = Vector2.new(sx / #pts, sz / #pts)
		local d = table.create(#pts)
		for k, p in ipairs(pts) do d[k] = (Vector2.new(p.X, p.Z) - c).Magnitude end
		table.sort(d)
		local r = d[math.max(1, math.floor(#d * 0.7))]
		r0 = r0 or r
		if #profile > 0 and r > r0 * 1.9 then break end
		table.insert(profile, { y0 = minY + (i - 1) * band, y1 = minY + i * band, c = c, r = r })
	end
	return profile
end

function SakuraMeshes.createTemplate(name, material, doubleSided, textureKind, solid)
	local cacheKey = name .. "|" .. tostring(material) .. "|" .. tostring(doubleSided == true) .. "|" .. tostring(textureKind or "none") .. "|" .. tostring(solid == true)
	if templateCache[cacheKey] then
		return templateCache[cacheKey]
	end
	local spec = MESH_CATALOG[name]
	if not spec then
		return nil
	end
	local buf = decodeBase64(spec.data)
	local vCount = buffer.readu16(buf, 0)
	local tCount = buffer.readu16(buf, 2)
	local cx = buffer.readf32(buf, 4)
	local cy = buffer.readf32(buf, 8)
	local cz = buffer.readf32(buf, 12)
	local sx = buffer.readf32(buf, 16)
	local sy = buffer.readf32(buf, 20)
	local sz = buffer.readf32(buf, 24)
	local minX, minY, minZ = cx - sx * 0.5, cy - sy * 0.5, cz - sz * 0.5

	local okEm, em = pcall(function()
		return AssetService:CreateEditableMesh()
	end)
	if not okEm or not em then
		return nil
	end
	local vIds = table.create(vCount)
	local nIds = table.create(vCount)
	local cIds = table.create(vCount)
	local uvIds = table.create(vCount)
	local colorCache = {}
	local normalCache = {}
	local uvCache = {}

	local trunkPts = if string.find(name, "Wood") or string.find(name, "Trunk") then {} else nil
	local offset = 28
	for i = 1, vCount do
		local qx = buffer.readu16(buf, offset)
		local qy = buffer.readu16(buf, offset + 2)
		local qz = buffer.readu16(buf, offset + 4)
		local qnx = buffer.readi8(buf, offset + 6)
		local qny = buffer.readi8(buf, offset + 7)
		local qnz = buffer.readi8(buf, offset + 8)
		local cr = buffer.readu8(buf, offset + 9)
		local cg = buffer.readu8(buf, offset + 10)
		local cb = buffer.readu8(buf, offset + 11)
		local qu = buffer.readu8(buf, offset + 12)
		local qv = buffer.readu8(buf, offset + 13)
		offset += 14

		local vx = minX + (qx / 65535) * sx - cx
		local vy = minY + (qy / 65535) * sy - cy
		local vz = minZ + (qz / 65535) * sz - cz
		vIds[i] = em:AddVertex(Vector3.new(vx, vy, vz))
		if trunkPts and (vy + cy - minY) < sy * 0.5 then
			table.insert(trunkPts, Vector3.new(vx + cx, vy + cy, vz + cz))
		end

		local nKey = bit32.bor(bit32.lshift(qnx + 128, 16), bit32.lshift(qny + 128, 8), qnz + 128)
		local nId = normalCache[nKey]
		if not nId then
			local nv = Vector3.new(qnx / 127, qny / 127, qnz / 127)
			nv = if nv.Magnitude < 0.01 then Vector3.new(0, 1, 0) else nv.Unit
			nId = em:AddNormal(nv)
			normalCache[nKey] = nId
		end
		nIds[i] = nId

		local cKey = bit32.bor(bit32.lshift(cr, 16), bit32.lshift(cg, 8), cb)
		local cId = colorCache[cKey]
		if not cId then
			cId = em:AddColor(Color3.fromRGB(cr, cg, cb), 1)
			colorCache[cKey] = cId
		end
		cIds[i] = cId

		local uvKey = bit32.bor(bit32.lshift(qu, 8), qv)
		local uvId = uvCache[uvKey]
		if not uvId then
			uvId = em:AddUV(Vector2.new(qu / 255, qv / 255))
			uvCache[uvKey] = uvId
		end
		uvIds[i] = uvId
	end

	for _ = 1, tCount do
		local a = buffer.readu16(buf, offset) + 1
		local b = buffer.readu16(buf, offset + 2) + 1
		local c = buffer.readu16(buf, offset + 4) + 1
		offset += 6
		local faceId = em:AddTriangle(vIds[a], vIds[b], vIds[c])
		em:SetFaceNormals(faceId, { nIds[a], nIds[b], nIds[c] })
		em:SetFaceColors(faceId, { cIds[a], cIds[b], cIds[c] })
		em:SetFaceUVs(faceId, { uvIds[a], uvIds[b], uvIds[c] })
	end

	local meshObj = em
	local okFixed, fixedEm = pcall(function()
		return AssetService:CreateEditableMeshAsync(Content.fromObject(em), { FixedSize = true })
	end)
	if okFixed and fixedEm then
		em:Destroy()
		meshObj = fixedEm
	end

	local okPart, meshPart = pcall(function()
		if solid then
			return AssetService:CreateMeshPartAsync(Content.fromObject(meshObj), { CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition })
		end
		return AssetService:CreateMeshPartAsync(Content.fromObject(meshObj))
	end)
	if not okPart or not meshPart then
		meshObj:Destroy()
		return nil
	end
	meshPart.Name = name
	meshPart.Anchored = true
	meshPart.CanCollide = solid == true
	meshPart.CanTouch = false
	meshPart.CanQuery = false
	meshPart.DoubleSided = doubleSided == true
	meshPart.Material = material or Enum.Material.SmoothPlastic
	meshPart.Color = Color3.new(1, 1, 1)
	if textureKind then
		local texContent = Textures.getContent(textureKind)
		if texContent then
			meshPart.TextureContent = texContent
		end
	end
	templateCache[cacheKey] = {
		template = meshPart,
		editableMesh = meshObj,
		center = Vector3.new(cx, cy, cz),
		size = Vector3.new(sx, sy, sz),
		trunkProfile = if trunkPts then SakuraMeshes.buildTrunkProfile(trunkPts, minY, sy) else nil,
	}
	return templateCache[cacheKey]
end

return SakuraMeshes
