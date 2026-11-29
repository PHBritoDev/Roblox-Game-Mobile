"""Terrain-grounding and reserved-corridor guards for 3D fantasy flora."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
SRC = (ROOT / "src/server/DreamcoreWorld.server.luau").read_text(encoding="utf-8")
FLOWERS = SRC.split("local flowerRng = Random.new(340217)", 1)[1].split("world:SetAttribute(\"MeadowEdgeClusters\"", 1)[0]


class GroundedFlowerTests(unittest.TestCase):
    def test_independent_randomization_and_bounded_plant_count(self):
        self.assertIn("local flowerRng = Random.new(340217)", SRC)
        self.assertIn("for i = 1, 140 do", FLOWERS)
        self.assertNotIn("rng:", FLOWERS.replace("flowerRng:", ""))

    def test_ground_and_access_checks_before_parts(self):
        cast = FLOWERS.index("local hit = Workspace:Raycast")
        plant_call = FLOWERS.index("if groundPlant(")
        self.assertLess(cast, plant_call)
        for requirement in (
            "reservedSite(x, z, 3)",
            "hit.Material == Enum.Material.Water",
            "hit.Normal.Y < 0.76",
            "hit.Position.Y < -0.5",
            'world:SetAttribute("GroundedDecorativePlants"',
            'world:SetAttribute("SkippedDecorativePlantSites"',
        ):
            self.assertIn(requirement, FLOWERS)

    def test_decorative_parts_have_no_physics(self):
        self.assertIn("optimizeDecorativeMesh(proxy, false)", SRC)


if __name__ == "__main__":
    unittest.main()
