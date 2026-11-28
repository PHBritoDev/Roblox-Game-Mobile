"""The retired Forest Pack / InsertService path must never return to the runtime."""
from pathlib import Path
import unittest

SOURCE = (Path(__file__).resolve().parents[2] / "src/server/DreamcoreWorld.server.luau").read_text(encoding="utf-8")


class ForestFailureCoverage(unittest.TestCase):
    def test_no_pack_load_or_integration_path_remains(self):
        self.assertNotIn("InsertService:LoadAsset", SOURCE)
        self.assertNotIn("6933438443", SOURCE)
        self.assertNotIn("6432306802", SOURCE)
        self.assertNotIn("local forestIntegrated,forestError=", SOURCE)
        self.assertNotIn("local okHero,heroError=", SOURCE)

    def test_authored_sakura_reports_zero_external_failures(self):
        self.assertIn('world:SetAttribute("AssetSource", "AuthoredSakura")', SOURCE)
        self.assertIn('world:SetAttribute("ForestTreePlacementFailures", 0)', SOURCE)
        self.assertIn('world:SetAttribute("PremiumTreeSites", 0)', SOURCE)

    def test_legacy_hero_and_fallback_are_not_created(self):
        self.assertNotIn("local hero=branchTree(", SOURCE)
        self.assertNotIn("plantForest(", SOURCE)
        self.assertIn('world:SetAttribute("HeroUsesMeshOnly", false)', SOURCE)


if __name__ == "__main__":
    unittest.main()
