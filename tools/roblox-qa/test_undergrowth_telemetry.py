"""Telemetry tests for the intentionally disabled premium undergrowth."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
SOURCE = (ROOT / "src/server/DreamcoreWorld.server.luau").read_text(encoding="utf-8")
EXPORT = (ROOT / "tools/roblox-qa/export_scene.luau").read_text(encoding="utf-8")


class UndergrowthTelemetryTests(unittest.TestCase):
    def test_disabled_state_has_explicit_zeroed_telemetry(self):
        self.assertIn('SetAttribute("ForestUndergrowthModels",0)', SOURCE)
        self.assertIn('SetAttribute("ForestUndergrowthVariants",0)', SOURCE)
        self.assertIn('SetAttribute("ForestUndergrowthPlacementFailures",0)', SOURCE)
        self.assertIn('SetAttribute("ForestUndergrowthLoadStatus","Disabled")', SOURCE)

    def test_snapshot_exports_disabled_tree_policy_and_undergrowth_status(self):
        self.assertIn('treePolicy=world:GetAttribute("VisualTreePolicy")', EXPORT)
        self.assertIn('undergrowthStatus=world:GetAttribute("ForestUndergrowthLoadStatus")', EXPORT)
        self.assertIn('undergrowthFailures=world:GetAttribute("ForestUndergrowthPlacementFailures")', EXPORT)


if __name__ == "__main__":
    unittest.main()
