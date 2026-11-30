-- Construtor central de Rigs Articulados reais (Motor6D + Humanoid/Animator + Arma na Mao).
-- Alinhamento frontal estrutural canonico: frente real do modelo = -Z (LookVector do HumanoidRootPart).
-- Salva BaseC0 em cada Motor6D para animacao continua imune a sobrescrita do Animator padrao.
local StudioAssets = require(script.Parent:WaitForChild("SakuraMeshes"):WaitForChild("StudioAssets"))

local CharacterRigBuilder = {}

local function makeMotor(name, part0, part1, c0, c1)
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = part0
	m.Part1 = part1
	m.C0 = c0
	m.C1 = c1
	m:SetAttribute("BaseC0", c0)
	m.Parent = part0
	return m
end

function CharacterRigBuilder.buildArticulatedRig(rigKey, rootPart, container, customScale)
	local spec = StudioAssets.RIG_CATALOG[rigKey]
	if not spec then
		return nil
	end

	local s = (spec.scale or 1.0) * (customScale or 1.0)
	local facingRot = CFrame.Angles(0, spec.facingYaw or 0, 0)
	local partOrder = { "Torso", "Head", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }

	-- 1) Pre-carrega todos os 6 MeshParts ANTES de instanciar no Workspace (evita queda durante yield)
	local loadedTemplates = {}
	for _, partName in ipairs(partOrder) do
		loadedTemplates[partName] = StudioAssets.createRigPartTemplate(rigKey, partName)
	end

	-- 2) Cria todos os 6 membros ancorados temporariamente ate todos os Motor6D estarem ligados
	local parts = {}
	for _, partName in ipairs(partOrder) do
		local pSpec = spec.parts[partName]
		local tmpl = loadedTemplates[partName]
		local p
		if tmpl then
			p = tmpl:Clone()
		else
			p = Instance.new("Part")
			p.Color = Color3.fromRGB(168, 122, 86)
			p.Material = Enum.Material.Wood
		end
		p.Name = "Rig_" .. partName
		p.Size = pSpec.size * s
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = (partName == "Torso" or partName == "Head")
		p.Massless = true
		p.CastShadow = true
		p.CFrame = rootPart.CFrame * facingRot * CFrame.new(pSpec.relPos * s)
		p.Parent = container
		parts[partName] = {
			part = p,
			relPos = pSpec.relPos * s,
			size = pSpec.size * s,
		}
	end

	local torsoInfo = parts.Torso
	local headInfo = parts.Head
	local lArmInfo = parts.LeftArm
	local rArmInfo = parts.RightArm
	local lLegInfo = parts.LeftLeg
	local rLegInfo = parts.RightLeg

	local joints = {}

	-- Raiz -> Tronco (frente real = -Z)
	joints.RootJoint = makeMotor(
		"RigRootJoint",
		rootPart,
		torsoInfo.part,
		facingRot * CFrame.new(torsoInfo.relPos),
		CFrame.identity
	)

	-- Tronco -> Cabeca (pivo no pescoco)
	local neckLocalOnHead = Vector3.new(0, -headInfo.size.Y * 0.42, 0)
	local neckPosModel = headInfo.relPos + neckLocalOnHead
	joints.Neck = makeMotor(
		"RigNeck",
		torsoInfo.part,
		headInfo.part,
		CFrame.new(neckPosModel - torsoInfo.relPos),
		CFrame.new(neckLocalOnHead)
	)

	-- Tronco -> Ombro Esquerdo (-X) / Direito (+X) (pivo no topo interno do braco)
	local lShoulderLocal = Vector3.new(lArmInfo.size.X * 0.24, lArmInfo.size.Y * 0.40, 0)
	joints.LeftShoulder = makeMotor(
		"RigLeftShoulder",
		torsoInfo.part,
		lArmInfo.part,
		CFrame.new((lArmInfo.relPos + lShoulderLocal) - torsoInfo.relPos),
		CFrame.new(lShoulderLocal)
	)

	local rShoulderLocal = Vector3.new(-rArmInfo.size.X * 0.24, rArmInfo.size.Y * 0.40, 0)
	joints.RightShoulder = makeMotor(
		"RigRightShoulder",
		torsoInfo.part,
		rArmInfo.part,
		CFrame.new((rArmInfo.relPos + rShoulderLocal) - torsoInfo.relPos),
		CFrame.new(rShoulderLocal)
	)

	-- Tronco -> Quadril Esquerdo / Direito (pivo no topo da perna)
	local lHipLocal = Vector3.new(0, lLegInfo.size.Y * 0.44, 0)
	joints.LeftHip = makeMotor(
		"RigLeftHip",
		torsoInfo.part,
		lLegInfo.part,
		CFrame.new((lLegInfo.relPos + lHipLocal) - torsoInfo.relPos),
		CFrame.new(lHipLocal)
	)

	local rHipLocal = Vector3.new(0, rLegInfo.size.Y * 0.44, 0)
	joints.RightHip = makeMotor(
		"RigRightHip",
		torsoInfo.part,
		rLegInfo.part,
		CFrame.new((rLegInfo.relPos + rHipLocal) - torsoInfo.relPos),
		CFrame.new(rHipLocal)
	)

	-- 3) Libera Anchored somente apos todos os 6 Motor6D conectados ao rootPart
	for _, partName in ipairs(partOrder) do
		parts[partName].part.Anchored = false
	end

	local lowestY = math.min(
		lLegInfo.relPos.Y - lLegInfo.size.Y * 0.5,
		rLegInfo.relPos.Y - rLegInfo.size.Y * 0.5
	)
	local highestY = headInfo.relPos.Y + headInfo.size.Y * 0.5

	return {
		parts = parts,
		joints = joints,
		lowestY = lowestY,
		highestY = highestY,
		totalHeight = highestY - lowestY,
		hipHeight = -lowestY,
		scale = s,
	}
end

-- Anexa uma arma 3D do catalogo diretamente a mao (RightArm ou LeftArm) via Motor6D com BaseC0 salvo!
function CharacterRigBuilder.attachWeaponToArm(rigData, side, weaponKey, weaponScale, gripOffset, gripAngles)
	local armInfo = if side == "Left" then rigData.parts.LeftArm else rigData.parts.RightArm
	if not armInfo then
		return nil, nil
	end
	local wTmpl = StudioAssets.createTemplate(weaponKey)
	local wMesh
	local scale = weaponScale or 1.0
	if wTmpl and wTmpl.template then
		wMesh = wTmpl.template:Clone()
		wMesh.Size = wTmpl.size * scale
	else
		wMesh = Instance.new("Part")
		wMesh.Size = Vector3.new(0.6, 4.8 * scale, 0.6)
		wMesh.Color = Color3.fromRGB(165, 110, 74)
		wMesh.Material = Enum.Material.Wood
	end
	wMesh.Name = "RigWeapon_" .. side
	wMesh.Anchored = true
	wMesh.CanCollide = false
	wMesh.CanTouch = false
	wMesh.CanQuery = false
	wMesh.Massless = true
	wMesh.CastShadow = true
	wMesh.Parent = armInfo.part.Parent

	local handOffset = Vector3.new(0, -armInfo.size.Y * 0.42, 0) + (gripOffset or Vector3.zero)
	local rot = gripAngles or CFrame.Angles(math.rad(15), 0, 0)
	local motor = makeMotor(
		"RigWeaponMotor_" .. side,
		armInfo.part,
		wMesh,
		CFrame.new(handOffset) * rot,
		CFrame.identity
	)
	wMesh.Anchored = false
	return wMesh, motor
end

return CharacterRigBuilder
