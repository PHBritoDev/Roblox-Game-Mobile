-- Texturas PBR estilizadas geradas em memoria via EditableImage (sem downloads externos).
-- Mantem os EditableImages vivos em cache enquanto TextureContent estiver em uso pelos MeshParts.
local AssetService = game:GetService("AssetService")

local Textures = {}
local contentCache = {}
local imageHolders = {}

local SIZE = 64

local function buildTile(kind)
	local ok, img = pcall(function()
		return AssetService:CreateEditableImage({ Size = Vector2.new(SIZE, SIZE) })
	end)
	if not ok or not img then
		return nil
	end
	local buf = buffer.create(SIZE * SIZE * 4)
	for y = 0, SIZE - 1 do
		local v = y / SIZE
		for x = 0, SIZE - 1 do
			local u = x / SIZE
			local r, g, b = 255, 255, 255
			if kind == "SakuraBark" then
				local ridge = math.noise(math.cos(u * math.pi * 2) * 2.4, math.sin(u * math.pi * 2) * 2.4, v * 1.4 + 1.1)
				local grain = math.noise(u * 14, v * 6, 4.7) * 0.42
				local lenticel = math.exp(-((math.sin(v * math.pi * 12 + ridge * 2.0)) ^ 2) * 18) * 0.16
				local tone = math.clamp(0.92 + ridge * 0.14 + grain * 0.10 + lenticel, 0.78, 1.0)
				r = math.floor(tone * 255)
				g = math.floor(tone * 234)
				b = math.floor(tone * 250)
			elseif kind == "SakuraBlossom" then
				local a1 = u * math.pi * 2
				local a2 = v * math.pi * 2
				local cluster = math.noise(math.cos(a1) * 2.2, math.sin(a1) * 2.2, math.cos(a2) * 2.2 + 3.1)
				local petal = math.noise(math.cos(a1 * 2) * 3.0, math.sin(a2 * 2) * 3.0, 7.4)
				local tone = math.clamp(0.92 + cluster * 0.08 + petal * 0.06, 0.82, 1.0)
				r = math.floor(tone * 255)
				g = math.floor(math.clamp(tone - 0.04, 0.78, 1.0) * 255)
				b = math.floor(tone * 255)
			elseif kind == "MossyRock" then
				local a1 = u * math.pi * 2
				local a2 = v * math.pi * 2
				local macro = math.noise(math.cos(a1) * 2.0, math.sin(a1) * 2.0, math.sin(a2) * 2.0 + 5.2)
				local fine = math.noise(u * 16, v * 16, 9.1) * 0.1
				local tone = math.clamp(0.86 + macro * 0.16 + fine, 0.68, 1.0)
				r = math.floor(tone * 246)
				g = math.floor(tone * 252)
				b = math.floor(tone * 255)
			end
			local idx = (y * SIZE + x) * 4
			buffer.writeu8(buf, idx, r)
			buffer.writeu8(buf, idx + 1, g)
			buffer.writeu8(buf, idx + 2, b)
			buffer.writeu8(buf, idx + 3, 255)
		end
	end
	local writeOk = pcall(function()
		img:WritePixelsBuffer(Vector2.new(0, 0), Vector2.new(SIZE, SIZE), buf)
	end)
	if not writeOk then
		img:Destroy()
		return nil
	end
	table.insert(imageHolders, img)
	return Content.fromObject(img)
end

function Textures.getContent(kind)
	if contentCache[kind] ~= nil then
		return contentCache[kind] or nil
	end
	local content = buildTile(kind)
	contentCache[kind] = content or false
	return content
end

return Textures
