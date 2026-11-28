"""Authored Sakura undergrowth replaces retired external meadow templates."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
SRC = (ROOT / "src/server/DreamcoreWorld.server.luau").read_text(encoding="utf-8")


class PremiumMeadowTests(unittest.TestCase):
    def test_no_external_meadow_or_forest_templates_are_loaded(self):
        self.assertNotIn("InsertService:LoadAsset", SRC)
        self.assertNotIn("local meadowPremiumTufts=0", SRC)
        self.assertNotIn("local undergrowthTemplates={}", SRC)

    def test_authored_meadow_telemetry_is_placed_and_zero_failures(self):
        self.assertIn('world:SetAttribute("ForestUndergrowthModels", undergrowthCount)', SRC)
        self.assertIn('world:SetAttribute("ForestUndergrowthLoadStatus", "Placed")', SRC)
        self.assertIn('world:SetAttribute("ForestUndergrowthPlacementFailures", 0)', SRC)

    def test_authored_sakura_policy_is_active(self):
        self.assertIn('world:SetAttribute("AssetSource", "AuthoredSakura")', SRC)
        self.assertIn('world:SetAttribute("VisualTreePolicy", "Authored Sakura Forest")', SRC)


if __name__ == "__main__":
    unittest.main()
