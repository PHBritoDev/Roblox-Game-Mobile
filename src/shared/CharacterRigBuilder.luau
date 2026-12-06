-- Construtor central de Rigs Articulados reais (Motor6D + Humanoid/Animator + Arma na Mao).
-- Alinhamento frontal estrutural canonico: frente real do modelo = -Z (LookVector do HumanoidRootPart).
-- Salva BaseC0 em cada Motor6D para animacao continua imune a sobrescrita do Animator padrao.
local StudioAssets = require(script.Parent:WaitForChild("SakuraMeshes"):WaitForChild("StudioAssets"))

local CharacterRigBuilder = {}
-- Escala global de corpo (jogador e inimigos articulados): personagens pareciam pequenos diante do mundo.
-- 1.25 = maior sem exagero; armas acompanham. Mantido em sincronia com EnemyStyles.BODY_SCALE.
CharacterRigBuilder.BODY_SCALE = 1.25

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

	local s = (spec.scale or 1.0) * (customScale or 1.0) * CharacterRigBuilder.BODY_SCALE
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

	-- V41: Pelve oculta (pivo no quadril) -> Cintura -> Tronco. Permite torcer o tronco sem girar as pernas.
	local pelvisRel = Vector3.new(torsoInfo.relPos.X, torsoInfo.relPos.Y - torsoInfo.size.Y * 0.40, torsoInfo.relPos.Z)
	local pelvis = Instance.new("Part")
	pelvis.Name = "Rig_Pelvis"
	pelvis.Size = Vector3.new(torsoInfo.size.X * 0.6, 0.3, torsoInfo.size.Z * 0.6)
	pelvis.Transparency = 1
	pelvis.CanCollide = false
	pelvis.CanTouch = false
	pelvis.CanQuery = false
	pelvis.Massless = true
	pelvis.Anchored = true
	pelvis.CFrame = rootPart.CFrame * facingRot * CFrame.new(pelvisRel)
	pelvis.Parent = container
	parts.Pelvis = { part = pelvis, relPos = pelvisRel, size = pelvis.Size }

	joints.RootJoint = makeMotor(
		"RigRootJoint",
		rootPart,
		pelvis,
		facingRot * CFrame.new(pelvisRel),
		CFrame.identity
	)
	joints.Waist = makeMotor(
		"RigWaist",
		pelvis,
		torsoInfo.part,
		CFrame.new(torsoInfo.relPos - pelvisRel),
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
		pelvis,
		lLegInfo.part,
		CFrame.new((lLegInfo.relPos + lHipLocal) - pelvisRel),
		CFrame.new(lHipLocal)
	)

	local rHipLocal = Vector3.new(0, rLegInfo.size.Y * 0.44, 0)
	joints.RightHip = makeMotor(
		"RigRightHip",
		pelvis,
		rLegInfo.part,
		CFrame.new((rLegInfo.relPos + rHipLocal) - pelvisRel),
		CFrame.new(rHipLocal)
	)

	-- V41: Maos ocultas com pulso articulado (a arma fica presa na mao e o pulso gira de verdade nos golpes)
	for _, side in ipairs({ "Left", "Right" }) do
		local armInfo = parts[side .. "Arm"]
		local hand = Instance.new("Part")
		hand.Name = "Rig_" .. side .. "Hand"
		hand.Size = Vector3.new(0.2, 0.2, 0.2)
		hand.Transparency = 1
		hand.CanCollide = false
		hand.CanTouch = false
		hand.CanQuery = false
		hand.Massless = true
		local handLocal = Vector3.new(0, -armInfo.size.Y * 0.40, -armInfo.size.Z * 0.08)
		hand.CFrame = armInfo.part.CFrame * CFrame.new(handLocal)
		hand.Anchored = true
		hand.Parent = container
		parts[side .. "Hand"] = { part = hand, relPos = armInfo.relPos + handLocal, size = hand.Size }
		joints[side .. "Wrist"] = makeMotor("Rig" .. side .. "Wrist", armInfo.part, hand, CFrame.new(handLocal), CFrame.identity)
	end

	-- 3) Libera Anchored somente apos todos os 6 Motor6D conectados ao rootPart
	for _, info in pairs(parts) do
		info.part.Anchored = false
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

local AXIS_ROT = {
	["-Z"] = CFrame.identity,
	["+Z"] = CFrame.Angles(0, math.pi, 0),
	["+Y"] = CFrame.Angles(math.rad(90), 0, 0),
	["-Y"] = CFrame.Angles(math.rad(-90), 0, 0),
	["+X"] = CFrame.Angles(0, math.rad(-90), 0),
	["-X"] = CFrame.Angles(0, math.rad(90), 0),
}
local AXIS_VEC = { ["-Z"] = Vector3.new(0, 0, -1), ["+Z"] = Vector3.new(0, 0, 1), ["+Y"] = Vector3.new(0, 1, 0), ["-Y"] = Vector3.new(0, -1, 0), ["+X"] = Vector3.new(1, 0, 0), ["-X"] = Vector3.new(-1, 0, 0) }

-- V41: a arma e soldada na MAO pelo ponto de empunhadura real do cabo (nao pelo centro da malha).
-- No referencial da mao: -Z = direcao da lamina/cabeca da arma, saindo do punho fechado.
function CharacterRigBuilder.attachWeaponToArm(rigData, side, weaponKey, weaponScale, _gripOffset, gripAngles)
	local handInfo = rigData.parts[side .. "Hand"]
	local armInfo = if side == "Left" then rigData.parts.LeftArm else rigData.parts.RightArm
	if not armInfo then
		return nil, nil
	end
	local catalog = StudioAssets.CATALOG[weaponKey]
	local wTmpl = StudioAssets.createTemplate(weaponKey)
	local wMesh
	local scale = (weaponScale or 1.0) * CharacterRigBuilder.BODY_SCALE
	local size
	if wTmpl and wTmpl.template then
		wMesh = wTmpl.template:Clone()
		size = wTmpl.size * scale
	else
		wMesh = Instance.new("Part")
		size = Vector3.new(0.6, 0.6, 4.8 * scale)
		wMesh.Color = Color3.fromRGB(165, 110, 74)
		wMesh.Material = Enum.Material.Wood
	end
	wMesh.Size = size
	wMesh.Name = "RigWeapon_" .. side
	wMesh.Anchored = true
	wMesh.CanCollide = false
	wMesh.CanTouch = false
	wMesh.CanQuery = false
	wMesh.Massless = true
	wMesh.CastShadow = true
	wMesh.Parent = armInfo.part.Parent

	local grip = catalog and catalog.grip or { point = Vector3.new(0, 0, 0.36), bladeAxis = "-Z", roll = 0 }
	local gripPoint = grip.point * size
	local axisRot = AXIS_ROT[grip.bladeAxis] or CFrame.identity
	local c1 = CFrame.new(gripPoint) * axisRot * CFrame.Angles(0, 0, math.rad(grip.roll or 0))

	-- Pontos da lamina para o rastro (base logo acima do punho, ponta na extremidade oposta)
	local axisVec = AXIS_VEC[grip.bladeAxis] or Vector3.new(0, 0, -1)
	local extent = math.abs(axisVec:Dot(size)) * 0.5
	local baseAtt = Instance.new("Attachment")
	baseAtt.Name = "BladeBase"
	baseAtt.Position = gripPoint + axisVec * (extent * 0.35)
	baseAtt.Parent = wMesh
	local tipAtt = Instance.new("Attachment")
	tipAtt.Name = "BladeTip"
	tipAtt.Position = axisVec * extent * 0.98
	tipAtt.Parent = wMesh
	wMesh:SetAttribute("BladeLength", (tipAtt.Position - gripPoint).Magnitude)

	local part0 = if handInfo then handInfo.part else armInfo.part
	local baseC0 = if handInfo then CFrame.identity else CFrame.new(0, -armInfo.size.Y * 0.42, 0)
	local motor = makeMotor(
		"RigWeaponMotor_" .. side,
		part0,
		wMesh,
		baseC0 * (gripAngles or CFrame.Angles(math.rad(12), 0, 0)),
		c1
	)
	wMesh.Anchored = false
	return wMesh, motor
end

return CharacterRigBuilder
