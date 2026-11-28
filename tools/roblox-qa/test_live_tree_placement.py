"""Verify the runtime and QA no longer activate premium tree packages."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]


class LiveTreePlacementTests(unittest.TestCase):
    def test_generator_has_no_external_asset_calls_or_ids(self):
        generator = (ROOT / "src/server/DreamcoreWorld.server.luau").read_text(encoding="utf-8")
        self.assertNotIn("InsertService:LoadAsset", generator)
        self.assertNotIn("6933438443", generator)
        self.assertNotIn("6432306802", generator)

    def test_snapshot_does_not_inject_premium_fixtures(self):
        snapshot = (ROOT / "tools/roblox-qa/snapshot_scene.py").read_text(encoding="utf-8")
        self.assertIn('fixture = ""  # Premium forest fixture removed with the runtime packages.', snapshot)
        self.assertIn('scene["meta"]["bakedEquivalentFixture"] = False', snapshot)

    def test_runtime_validation_workflow_does_not_probe_external_assets(self):
        workflow = (ROOT / ".github/workflows/validar-arvores-runtime.yml").read_text(encoding="utf-8")
        self.assertIn("verify_mobile_premium.py", workflow)
        self.assertNotIn("--live-insertservice", workflow)
        self.assertNotIn("snapshot_scene.py", workflow)


if __name__ == "__main__":
    unittest.main()
