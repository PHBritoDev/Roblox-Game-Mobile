"""Diagnostics for authored Sakura forest placement without external asset loading."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
SOURCE = (ROOT / "src/server/DreamcoreWorld.server.luau").read_text(encoding="utf-8")


class ForestPlacementDiagnostics(unittest.TestCase):
    def test_authored_tree_sites_are_reserved_and_fulfilled(self):
        self.assertIn('world:SetAttribute("ReservedTreeSites", totalPlantedTrees)', SOURCE)
        self.assertIn('world:SetAttribute("FulfilledTreeSites", totalPlantedTrees)', SOURCE)
        self.assertIn('world:SetAttribute("AuthoredTreeCount", authoredTrees)', SOURCE)

    def test_legacy_tree_failure_fallback_is_not_called(self):
        self.assertNotIn("branchTree(site.x,site.z,site.s,props)", SOURCE)
        self.assertNotIn("local hero=branchTree(", SOURCE)
        self.assertIn('world:SetAttribute("ForestMeshTrees", totalPlantedTrees)', SOURCE)
        self.assertIn('world:SetAttribute("PremiumTreeSites", 0)', SOURCE)

    def test_external_package_loading_is_absent(self):
        self.assertNotIn("InsertService:LoadAsset", SOURCE)
        self.assertNotIn("6933438443", SOURCE)
        self.assertNotIn("6432306802", SOURCE)


if __name__ == "__main__":
    unittest.main()
