"""Regression tests for removal of external and legacy tree collision systems."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
SOURCE = (ROOT / "src/server/DreamcoreWorld.server.luau").read_text(encoding="utf-8")


class GroundedTrunkCollisionTests(unittest.TestCase):
    def test_no_external_or_legacy_tree_colliders_are_created(self):
        self.assertNotIn("InsertService:LoadAsset", SOURCE)
        self.assertEqual(SOURCE.count("trunkProxy("), 1)  # apenas a definição, nenhuma chamada
        self.assertNotIn("local function syntyGroundY", SOURCE)
        self.assertNotIn("branchTree(site.x,site.z,site.s,props)", SOURCE)
        self.assertNotIn("local hero=branchTree(", SOURCE)

    def test_tree_population_is_explicitly_disabled(self):
        self.assertIn("table.clear(meshTreeSites)", SOURCE)
        self.assertIn("table.clear(forestTreeSites)", SOURCE)
        self.assertIn('SetAttribute("PremiumTreeSites",0)', SOURCE)
        self.assertIn('SetAttribute("VisualTreePolicy","Disabled pending new authored forest")', SOURCE)


if __name__ == "__main__":
    unittest.main()
