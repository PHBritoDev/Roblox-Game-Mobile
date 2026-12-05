-- V42: malhas 3D texturizadas geradas no Roblox Studio (IA de malhas, sem custo) para as novas regioes.
-- size = tamanho base em studs (altura define a escala; proporcao vem da propria malha).
-- collision: "hull" (rochas/construcoes), "box", "trunk" (colisor cilindrico no tronco), "none" (decoracao).
local function a(meshId, textureId, x, y, z, collision, extra)
	local t = {
		meshId = "rbxassetid://" .. meshId,
		textureId = "rbxassetid://" .. textureId,
		size = Vector3.new(x, y, z),
		collision = collision,
	}
	if extra then
		for k, v in pairs(extra) do
			t[k] = v
		end
	end
	return t
end

return {
	-- Mundo de Lava
	ObsidianCluster = a(94144597615565, 133283738589400, 30.0, 37.9, 29.5, "precise", { sink = 0.08 }),
	EmberFlowers = a(103236248753238, 82431105270315, 2.6, 3.0, 2.6, "none", { shadow = false, sink = 0.1 }),
	ObsidianThrone = a(78250564208957, 131828498522912, 16.7, 30.0, 12.0, "precise", { sink = 0.02 }),
	FortressGate = a(119458493375996, 133170059466681, 60.0, 48.3, 22.0, "precise", { sink = 0.02 }),
	RunePillar = a(106803562088353, 73442144073405, 7.9, 19.3, 8.0, "hull", { sink = 0.06 }),
	Fumarole = a(113733065253164, 123675725535803, 4.3, 8.0, 4.4, "hull", { sink = 0.25 }),
	CharredTree = a(110896734509835, 83636456782536, 24.0, 32.7, 23.5, "trunk", { sink = 0.04, trunkRatio = 0.17 }),
	BasaltColumns = a(72990767029876, 73039867528267, 12.8, 16.0, 12.7, "precise", { sink = 0.12 }),
	ObsidianMonolith = a(102690825471115, 115045410982745, 18.2, 30.8, 18.0, "hull", { sink = 0.06 }),
	ForgeRuin = a(75120143912033, 92780716415560, 23.3, 22.0, 23.6, "precise", { sink = 0.04 }),
	Brazier = a(132154965606593, 131446210414940, 4.0, 6.3, 4.0, "box", { sink = 0.02 }),
	FireGuardian = a(124831141289478, 134942237134541, 18.0, 22.0, 18.0, "precise", { sink = 0.02 }),
	VolcanoFar = a(122862124703369, 97426525829869, 99.4, 70.0, 99.7, "none", { shadow = false, sink = 0 }),

	-- Inferno
	HellCathedral = a(126238532754862, 125225439447708, 22.0, 70.0, 20.9, "hull", { sink = 0.03 }),
	SkullPile = a(110571829327113, 111585494414794, 8.2, 4.0, 8.2, "hull", { sink = 0.2 }),
	SoulBrazier = a(124740424610535, 139424711876485, 3.8, 8.0, 3.8, "box", { sink = 0.02 }),
	DemonStatue = a(110620863013975, 125581990675597, 25.2, 26.9, 14.0, "precise", { sink = 0.02 }),
	HellSpire = a(108017239744960, 101181934449790, 26.0, 54.9, 26.0, "precise", { sink = 0.08 }),
	BoneArch = a(117269540549226, 86344451167986, 34.8, 34.0, 9.5, "precise", { sink = 0.04 }),
	DemonSkull = a(94972926788174, 87105958650072, 37.0, 46.0, 29.9, "precise", { sink = 0.08 }),
	SwordDebris = a(128193870501003, 108408222753935, 5.3, 6.0, 5.1, "hull", { sink = 0.15 }),

	-- Arquipelago de Aurelion (Ceu)
	AngelStatue = a(118679260418965, 105162140821313, 22.0, 21.5, 7.8, "precise", { sink = 0.02 }),
	LilacTree = a(117832463825998, 90953367140237, 29.4, 34.0, 29.3, "trunk", { sink = 0.04, trunkRatio = 0.16 }),
	FlowerBush = a(101399951259945, 126450097562434, 3.2, 4.0, 2.9, "none", { sink = 0.1, shadow = false }),
	SkyCrystal = a(108426047186721, 103672669852664, 10.0, 7.2, 10.0, "hull", { sink = 0.1 }),
	ChainLink = a(139461323810792, 75339662043315, 7.0, 10.8, 4.0, "none", { sink = 0 }),
	MarbleArch = a(100461235925407, 108895581809061, 16.7, 15.9, 8.0, "precise", { sink = 0.03 }),
	SkyCastle = a(93263047569730, 90926705264976, 59.9, 76.9, 60.0, "precise", { sink = 0.02 }),

	-- v43: portoes colossais
	GateHornSkull = a(89555547497809, 114638792688455, 14.2, 13.1, 10.0, "none", { sink = 0 }),
	GateSkullCrown = a(111307936972282, 92549182757910, 22.4, 26.0, 19.6, "precise", { sink = 0 }),
	GateAngel = a(99147249809136, 120365464840737, 20.0, 20.1, 6.8, "precise", { sink = 0 }),
}
