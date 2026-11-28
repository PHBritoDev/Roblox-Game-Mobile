"""Diagnostics for legacy tree placement are replaced by an explicit disabled state."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
SOURCE = (ROOT / "src/server/DreamcoreWorld.server.luau").read_text(encoding="utf-8")


class ForestPlacementDiagnostics(unittest.TestCase):
    def test_all_legacy_tree_sites_are_cleared(self):
        self.assertIn("table.clear(meshTreeSites)", SOURCE)
        self.assertIn("table.clear(forestTreeSites)", SOURCE)
        self.assertIn("local reservedCount,fulfilledCount=0,0", SOURCE)
        self.assertIn('SetAttribute("ReservedTreeSites",reservedCount)', SOURCE)
        self.assertIn('SetAttribute("FulfilledTreeSites",fulfilledCount)', SOURCE)

    def test_legacy_tree_failure_fallback_is_not_called(self):
        self.assertNotIn("branchTree(site.x,site.z,site.s,props)", SOURCE)
        self.assertNotIn("local hero=branchTree(", SOURCE)
        self.assertIn('SetAttribute("ForestMeshTrees",0)', SOURCE)
        self.assertIn('SetAttribute("PremiumTreeSites",0)', SOURCE)

    def test_external_package_loading_is_absent(self):
        self.assertNotIn("InsertService:LoadAsset", SOURCE)
        self.assertNotIn("6933438443", SOURCE)
        self.assertNotIn("6432306802", SOURCE)


if __name__ == "__main__":
    unittest.main()
