"""Contract tests for the V35 Sakura Forest reconstruction."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
WORLD = (ROOT / "src/server/DreamcoreWorld.server.luau").read_text(encoding="utf-8")


class SakuraForestV35Tests(unittest.TestCase):
    def test_chunked_3d_terrain_and_no_forbidden_properties(self):
        self.assertIn("terrain:WriteVoxels(", WORLD)
        self.assertIn("local function terrainElevation(x, z)", WORLD)
        self.assertNotIn("terrain.Decoration", WORLD)
        self.assertNotIn("terrain.GrassLength", WORLD)

    def test_five_sakura_archetypes_and_zero_ball_foliage(self):
        for archetype in ('"Horizon"', '"Arching"', '"Weeping"', '"Grove"', '"Hero"'):
            self.assertIn(archetype, WORLD)
        self.assertIn('heroModel.Name = "Grande Sakura das Memorias"', WORLD)
        self.assertIn('"Cerne antigo"', WORLD)
        self.assertIn('"Braco ancestral"', WORLD)
        # Tree builder must never use PartType.Ball for foliage
        tree_section = WORLD.split("local function buildSakuraTree", 1)[1].split("world:SetAttribute(\"AssetSource\"", 1)[0]
        self.assertNotIn("PartType.Ball", tree_section)

    def test_multi_sector_landmarks_present(self):
        for marker in (
            "Pilar Torii Sakura",
            "Cristal da lanterna Sakura",
            "Cascata das Petalas — Nascente Norte",
            "Torre do Santuario das Nuvens",
            "Vale Secreto Bioluminescente",
            "Mirante das Estrelas — Santuario Noroeste",
            "Clareira do Orvalho Dourado — Bosque Leste",
            "Lago do Reflexo — recanto nostalgico",
            "Ponte de madeira antiga",
        ):
            self.assertIn(marker, WORLD)

    def test_mobile_vfx_and_lighting_budget(self):
        self.assertEqual(WORLD.count('Instance.new("PointLight")'), 1)  # helper called 4 times
        self.assertEqual(len(re.findall(r'glow\("[^"]+"', WORLD)), 4)
        self.assertEqual(WORLD.count('Instance.new("ParticleEmitter")'), 1)
        self.assertNotIn("InsertService:LoadAsset", WORLD)
        self.assertNotIn("6933438443", WORLD)
        self.assertNotIn("6432306802", WORLD)

    def test_cylinder_axes_water_alignment_and_fabric_blossoms(self):
        self.assertIn('part("Pilar Torii Sakura", Vector3.new(18.5, 2.3, 2.3)', WORLD)
        self.assertIn('part("Plataforma do mirante", Vector3.new(1.2, 22, 22)', WORLD)
        self.assertIn("CFrame.new(logPos.X, ly + 0.55, logPos.Z) * CFrame.Angles(0, ang, 0)", WORLD)
        self.assertIn("local waterSurfaceY = -4.0", WORLD)
        self.assertIn("Enum.Material.Fabric", WORLD)
        self.assertIn('"Degrau do mirante"', WORLD)


if __name__ == "__main__":
    unittest.main()
