"""Telemetry tests for authored Sakura undergrowth placement."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
SOURCE = (ROOT / "src/server/DreamcoreWorld.server.luau").read_text(encoding="utf-8")
EXPORT = (ROOT / "tools/roblox-qa/export_scene.luau").read_text(encoding="utf-8")


class UndergrowthTelemetryTests(unittest.TestCase):
    def test_authored_undergrowth_reports_placed_telemetry(self):
        self.assertIn('world:SetAttribute("ForestUndergrowthModels", undergrowthCount)', SOURCE)
        self.assertIn('world:SetAttribute("ForestUndergrowthVariants", 5)', SOURCE)
        self.assertIn('world:SetAttribute("ForestUndergrowthPlacementFailures", 0)', SOURCE)
        self.assertIn('world:SetAttribute("ForestUndergrowthLoadStatus", "Placed")', SOURCE)

    def test_snapshot_exports_tree_policy_and_undergrowth_status(self):
        self.assertIn('treePolicy=world:GetAttribute("VisualTreePolicy")', EXPORT)
        self.assertIn('undergrowthStatus=world:GetAttribute("ForestUndergrowthLoadStatus")', EXPORT)
        self.assertIn('undergrowthFailures=world:GetAttribute("ForestUndergrowthPlacementFailures")', EXPORT)


if __name__ == "__main__":
    unittest.main()
