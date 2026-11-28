"""Regression tests: the test build must not bundle premium forest assets."""
from pathlib import Path
import json
import unittest

from verify_mobile_premium import ROOT, validate


class MobilePremiumDeploymentTests(unittest.TestCase):
    def test_all_project_variants_exclude_forest_library(self):
        validate()

    def test_publishing_uses_verified_project_and_place(self):
        deploy = (ROOT / ".github/workflows/publicar-teste-roblox.yml").read_text(encoding="utf-8")
        self.assertIn("rojo build mobile-premium.project.json -o DreamcorePrototype.rbxlx", deploy)
        self.assertIn("python3 tools/roblox-qa/verify_mobile_premium.py DreamcorePrototype.rbxlx", deploy)
        self.assertIn("environment: roblox-teste", deploy)
        self.assertIn("--data-binary @DreamcorePrototype.rbxlx", deploy)

    def test_premium_project_has_no_serverstorage_library(self):
        project = json.loads((ROOT / "mobile-premium.project.json").read_text(encoding="utf-8"))
        self.assertNotIn("ServerStorage", project["tree"])


if __name__ == "__main__":
    unittest.main()
