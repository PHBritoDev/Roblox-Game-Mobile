-- Peles 3D autorais V40 (modeladas no Blender, vertex color) aplicadas localmente sobre os rigs articulados.
-- O servidor continua dono do rig (Motor6D, colisao, combate); o cliente troca so o visual de cada membro,
-- entao a animacao existente (CharacterAnimator) move a nova malha sem nenhuma mudanca de rede.
-- Tambem controla piscadas e expressoes (palpebras e sobrancelhas separadas) por estado do personagem.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SakuraMeshes = require(ReplicatedStorage:WaitForChild("SakuraMeshes"))
-- As peles ficam no catalogo do SakuraMeshes (modulos SkinsV40_<Rig>)
local function hasSkin(rigKey)
	return SakuraMeshes.getSpec("Skin_" .. rigKey .. "_Head") ~= nil
end

local PART_NAMES = { "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }
local templates = {}
local function getTemplate(key)
	if templates[key] == nil then
		templates[key] = SakuraMeshes.createTemplate(key, Enum.Material.SmoothPlastic, false) or false
	end
	return templates[key] or nil
end

local skinned = setmetatable({}, { __mode = "k" })
local faces = {}

local function rigKeyOf(model)
	return model:GetAttribute("EnemyKey") or model:GetAttribute("RigType")
end

local function newVisual(tmpl, rigPart, name)
	local v = tmpl.template:Clone()
	v.Name = name
	v.Anchored = false
	v.CanCollide = false
	v.CanQuery = false
	v.CanTouch = false
	v.Massless = true
	v.CastShadow = true
	v.CFrame = rigPart.CFrame * CFrame.new(tmpl.center)
	return v
end

local function applySkin(model, container, rigKey)
	if skinned[model] or not hasSkin(rigKey) then
		return
	end
	local rigParts = {}
	for _, pn in ipairs(PART_NAMES) do
		local rp = container:FindFirstChild("Rig_" .. pn)
		if not rp then return end
		rigParts[pn] = rp
	end
	skinned[model] = true
	local visuals = {}
	for _, pn in ipairs(PART_NAMES) do
		local tmpl = getTemplate("Skin_" .. rigKey .. "_" .. pn)
		if tmpl then
			local rp = rigParts[pn]
			local v = newVisual(tmpl, rp, "SkinV40_" .. pn)
			local w = Instance.new("WeldConstraint")
			w.Part0 = rp
			w.Part1 = v
			w.Parent = v
			v.Parent = rp
			rp.LocalTransparencyModifier = 1
			visuals[pn] = { visual = v, rigPart = rp }
		end
	end
	-- Rosto expressivo: palpebras/sobrancelhas seguem a cabeca com deslocamento por expressao
	local head = rigParts.Head
	local face = { model = model, head = head, items = {}, nextBlink = os.clock() + 1 + math.random() * 3, blinkUntil = 0, visuals = visuals }
	for _, ex in ipairs({ "LidL", "LidR", "BrowL", "BrowR" }) do
		local tmpl = getTemplate("Skin_" .. rigKey .. "_" .. ex)
		if tmpl then
			local v = newVisual(tmpl, head, "SkinV40_" .. ex)
			v.Anchored = true
			v.Massless = false
			v.CastShadow = false
			v.Parent = head
			table.insert(face.items, { kind = ex, part = v, center = tmpl.center, side = if ex:sub(-1) == "L" then -1 else 1 })
		end
	end
	faces[model] = face
end

-- Expressao derivada de estados observaveis (atributos ja replicados)
local function expressionOf(model)
	local state = tostring(model:GetAttribute("ActionState") or model:GetAttribute("ClientAnimState") or "")
	if model:GetAttribute("BossFury") == true then return "Rage" end
	if state == "Defeated" or state == "Hidden" then return "Defeated" end
	if state == "Stunned" or state == "Dizzy" then return "Dazed" end
	if state == "Windup" or state == "Strike" or state == "Spin" or state == "SpinWindup" or state == "TailWindup"
		or state == "Cast" or state == "Chase" or state == "Dash" or state == "Waves" or state == "Special" then
		return "Angry"
	end
	if state == "Flourish" then return "Joy" end
	local hit = tonumber(model:GetAttribute("HitReactNonce")) or 0
	local fm = faces[model]
	if fm then
		if fm.lastHit ~= hit then
			fm.lastHit = hit
			fm.surpriseUntil = os.clock() + 0.45
		end
		if (fm.surpriseUntil or 0) > os.clock() then return "Surprised" end
	end
	return "Neutral"
end

local EXPR = {
	--        brow roll, brow lift(studs), lid closed fraction
	Neutral = { 0, 0, 0 },
	Angry = { 0.38, -0.05, 0.25 },
	Rage = { 0.55, -0.08, 0.35 },
	Surprised = { -0.18, 0.12, 0 },
	Dazed = { -0.25, 0.02, 0.55 },
	Defeated = { -0.1, -0.02, 1 },
	Joy = { -0.12, 0.08, 0.2 },
}

local function updateFace(face, now)
	local head = face.head
	if not head.Parent then return false end
	local visible = head.Transparency < 0.99
	local expr = EXPR[expressionOf(face.model)] or EXPR.Neutral
	face.curRoll = (face.curRoll or 0) + (expr[1] - (face.curRoll or 0)) * 0.35
	face.curLift = (face.curLift or 0) + (expr[2] - (face.curLift or 0)) * 0.35
	-- piscada natural: intervalo irregular, ocasionalmente dupla
	if now >= face.nextBlink then
		face.blinkUntil = now + 0.11
		face.nextBlink = now + 2.2 + math.random() * 3.6
		if math.random() < 0.18 then face.nextBlink = now + 0.28 end
	end
	local closed = math.max(expr[3], if now < face.blinkUntil then 1 else 0)
	for _, it in ipairs(face.items) do
		local cf = head.CFrame * CFrame.new(it.center)
		if it.kind:sub(1, 3) == "Lid" then
			it.part.Transparency = if visible and closed > 0.2 then 0 else 1
			it.part.CFrame = cf * CFrame.new(0, (1 - math.min(1, closed)) * 0.12, 0)
		else
			it.part.Transparency = if visible then 0 else 1
			it.part.CFrame = cf * CFrame.new(0, face.curLift, 0) * CFrame.Angles(0, 0, face.curRoll * it.side)
		end
	end
	-- acompanha visibilidade definida pelo servidor (derrota/respawn)
	for _, vv in pairs(face.visuals) do
		vv.visual.Transparency = vv.rigPart.Transparency
	end
	return true
end

local function scan()
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		local shell = char and char:FindFirstChild("TungTungShell")
		if shell and not skinned[char] then
			applySkin(char, shell, "PlayerTungTung")
		end
	end
	local enemies = Workspace:FindFirstChild("DreamcoreRPGEnemies")
	if enemies then
		for _, m in ipairs(enemies:GetChildren()) do
			if m:IsA("Model") and not skinned[m] then
				local key = rigKeyOf(m)
				if key then applySkin(m, m, key) end
			end
		end
	end
	local world = Workspace:FindFirstChild("DreamcoreGenerated")
	local npc = world and world:FindFirstChild("MysteriousQuestNPC", true)
	if npc and not skinned[npc] then
		applySkin(npc, npc, "MysteriousQuestNPC")
	end
end

task.spawn(function()
	while true do
		pcall(scan)
		task.wait(1)
	end
end)

local acc = 0
RunService.RenderStepped:Connect(function(dt)
	acc += dt
	if acc < 1 / 30 then return end
	acc = 0
	local now = os.clock()
	local cam = Workspace.CurrentCamera
	local cp = cam and cam.CFrame.Position or Vector3.zero
	for model, face in pairs(faces) do
		if not model.Parent then
			faces[model] = nil
		elseif (face.head.Position - cp).Magnitude < 140 then
			if not updateFace(face, now) then faces[model] = nil end
		end
	end
end)
