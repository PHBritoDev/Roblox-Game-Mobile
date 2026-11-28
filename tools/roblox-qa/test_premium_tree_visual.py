"""Regression tests: authored Sakura forest replaces disabled external packages."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
SOURCE = (ROOT / "src/server/DreamcoreWorld.server.luau").read_text(encoding="utf-8")


class PremiumTreeVisualTests(unittest.TestCase):
    def test_no_external_premium_tree_assets_are_loaded(self):
        self.assertNotIn("InsertService:LoadAsset", SOURCE)
        self.assertNotIn("6933438443", SOURCE)
        self.assertNotIn("6432306802", SOURCE)

    def test_old_tree_builders_are_not_present(self):
        self.assertNotIn("branchTree(site.x,site.z,site.s,props)", SOURCE)
        self.assertNotIn("local hero=branchTree(", SOURCE)

    def test_map_records_authored_sakura_state(self):
        self.assertIn('world:SetAttribute("AssetSource", "AuthoredSakura")', SOURCE)
        self.assertIn('world:SetAttribute("PremiumTreeSites", 0)', SOURCE)
        self.assertIn('world:SetAttribute("VisualTreePolicy", "Authored Sakura Forest")', SOURCE)
        self.assertIn('ReplicatedStorage:SetAttribute("ForestState","Ready")', SOURCE)


if __name__ == "__main__":
    unittest.main()
