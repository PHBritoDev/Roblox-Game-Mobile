"""Regression tests: old premium and procedural trees stay out of the live map."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
SOURCE = (ROOT / "src/server/DreamcoreWorld.server.luau").read_text(encoding="utf-8")


class PremiumTreeVisualTests(unittest.TestCase):
    def test_no_external_premium_tree_assets_are_loaded(self):
        self.assertNotIn("InsertService:LoadAsset", SOURCE)
        self.assertNotIn("6933438443", SOURCE)
        self.assertNotIn("6432306802", SOURCE)

    def test_old_tree_sites_and_hero_are_not_spawned(self):
        self.assertIn("table.clear(meshTreeSites)", SOURCE)
        self.assertIn("table.clear(forestTreeSites)", SOURCE)
        self.assertNotIn("branchTree(site.x,site.z,site.s,props)", SOURCE)
        self.assertNotIn("local hero=branchTree(", SOURCE)

    def test_map_records_explicit_disabled_state(self):
        self.assertIn('SetAttribute("AssetSource","Disabled")', SOURCE)
        self.assertIn('SetAttribute("PremiumTreeSites",0)', SOURCE)
        self.assertIn('SetAttribute("VisualTreePolicy","Disabled pending new authored forest")', SOURCE)
        self.assertIn('SetAttribute("ForestState","Ready")', SOURCE)


if __name__ == "__main__":
    unittest.main()
