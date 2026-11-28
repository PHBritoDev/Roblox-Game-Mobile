"""Regression tests: external packages stay out and authored Sakura trunks are solid."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
SOURCE = (ROOT / "src/server/DreamcoreWorld.server.luau").read_text(encoding="utf-8")


class GroundedTrunkCollisionTests(unittest.TestCase):
    def test_no_external_or_legacy_tree_colliders_are_created(self):
        self.assertNotIn("InsertService:LoadAsset", SOURCE)
        self.assertNotIn("local function syntyGroundY", SOURCE)
        self.assertNotIn("branchTree(site.x,site.z,site.s,props)", SOURCE)
        self.assertNotIn("local hero=branchTree(", SOURCE)

    def test_authored_sakura_trunks_use_solid_collision_role(self):
        self.assertIn('item:SetAttribute("CollisionRole", role or "Trunk")', SOURCE)
        self.assertIn('world:SetAttribute("VisualTreePolicy", "Authored Sakura Forest")', SOURCE)
        self.assertIn('world:SetAttribute("ForestTrunkCollision", "Authored Sakura trunks solid; foliage noncolliding")', SOURCE)


if __name__ == "__main__":
    unittest.main()
