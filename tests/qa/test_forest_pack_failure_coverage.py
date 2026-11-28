"""The retired Forest Pack failure path must not return to the runtime."""
from pathlib import Path
import unittest

SOURCE = (Path(__file__).resolve().parents[2] / "src/server/DreamcoreWorld.server.luau").read_text(encoding="utf-8")


class ForestFailureCoverage(unittest.TestCase):
    def test_no_pack_load_or_integration_path_remains(self):
        self.assertNotIn("InsertService:LoadAsset", SOURCE)
        self.assertNotIn("local forestIntegrated,forestError=", SOURCE)
        self.assertNotIn("local okHero,heroError=", SOURCE)

    def test_disabled_forest_reports_zero_failures_and_sites(self):
        self.assertIn('SetAttribute("ForestTreePlacementFailures",0)', SOURCE)
        self.assertIn('SetAttribute("ForestTreePlacementFailures",0)', SOURCE)
        self.assertIn("table.clear(forestTreeSites)", SOURCE)
        self.assertIn('SetAttribute("PremiumTreeSites",0)', SOURCE)

    def test_legacy_hero_and_fallback_are_not_created(self):
        self.assertNotIn("local hero=branchTree(", SOURCE)
        self.assertNotIn("plantForest(", SOURCE)
        self.assertIn('SetAttribute("HeroUsesMeshOnly",false)', SOURCE)


if __name__ == "__main__":
    unittest.main()
