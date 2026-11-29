"""Guards for V35 world expansion POIs, sunset rowboat landmark, bootstrap safety floor and ambient wind."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
WORLD = (ROOT / "src/server/DreamcoreWorld.server.luau").read_text(encoding="utf-8")
WIND = (ROOT / "src/client/AmbientWindAndSound.client.luau").read_text(encoding="utf-8")


class WorldExpansionV35Tests(unittest.TestCase):
    def test_bootstrap_safety_floor_exists_before_async_generation(self):
        self.assertIn('bootstrapSafetyFloor.Name = "PisoSegurancaBootstrap"', WORLD)
        self.assertLess(
            WORLD.index('bootstrapSafetyFloor.Name = "PisoSegurancaBootstrap"'),
            WORLD.index("task.spawn(function()\n local generated, generationError"),
        )

    def test_dry_expanded_3d_sanctuary_and_zero_water_landmarks(self):
        self.assertIn('world:SetAttribute("TerrainBounds", "X -800..800 | Z -800..800")', WORLD)
        self.assertIn('world:SetAttribute("ExpandedPOICount", 5)', WORLD)
        self.assertIn("Torre do Santuario das Nuvens", WORLD)
        self.assertIn("ShrineArch", WORLD)
        self.assertIn("SanctuarySpire", WORLD)
        self.assertIn("Casa de Melhorias", WORLD)
        self.assertIn("BossPalaceTemple", WORLD)
        self.assertNotIn("Enum.Material.Water", WORLD.split("local function groundPlant", 1)[0])
        self.assertNotIn("Barco de Madeira nas Margens", WORLD)
        self.assertNotIn("Ponte de madeira antiga", WORLD)

    def test_ambient_wind_is_bounded_and_client_only(self):
        self.assertIn("local UPDATE_INTERVAL=0.125", WIND)
        self.assertIn("local MAX_SWAY_PARTS=28", WIND)
        self.assertIn("AmbientSoundProfile", WIND)
        self.assertIn("NightCricketsActive", WIND)
        self.assertNotIn("InsertService", WIND)
        self.assertNotIn("RemoteEvent", WIND)


if __name__ == "__main__":
    unittest.main()
