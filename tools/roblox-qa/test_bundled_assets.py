import json
import re
import unittest
from pathlib import Path

from scene_quality import evaluate
from test_scene_quality import flat_scene

ROOT = Path(__file__).resolve().parents[2]


class BundledAssetTests(unittest.TestCase):
    def test_no_premium_library_is_injected_into_any_project(self):
        for filename in ("default.project.json", "bundled.project.json", "mobile-premium.project.json"):
            project = json.loads((ROOT / filename).read_text(encoding="utf-8"))
            self.assertNotIn("ServerStorage", project["tree"], filename)

    def test_runtime_never_loads_external_forest_packages(self):
        source = (ROOT / "src/server/DreamcoreWorld.server.luau").read_text(encoding="utf-8")
        self.assertNotIn("InsertService:LoadAsset", source)
        self.assertNotIn("6933438443", source)
        self.assertNotIn("6432306802", source)
        self.assertIn('SetAttribute("AssetSource", "AuthoredSakura")', source)
        self.assertIn('SetAttribute("ForestUndergrowthLoadStatus", "Placed")', source)

    def test_authored_sakura_forest_policy_active(self):
        source = (ROOT / "src/server/DreamcoreWorld.server.luau").read_text(encoding="utf-8")
        self.assertIn('SetAttribute("VisualTreePolicy", "Authored Sakura Forest")', source)
        self.assertNotIn("branchTree(site.x,site.z,site.s,props)", source)
        self.assertNotIn("local hero=branchTree(", source)

    def test_android_loading_reports_each_server_stage(self):
        server = (ROOT / "src/server/DreamcoreWorld.server.luau").read_text(encoding="utf-8")
        client = (ROOT / "src/client/Welcome.client.luau").read_text(encoding="utf-8")
        stages = set(re.findall(r'stage\("([^"]+)"\)', server))
        hints = set(re.findall(r'^ ([A-Za-z]+)="', client, re.M))
        self.assertFalse(stages - hints, f"Stages missing from Android UI: {stages - hints}")
        self.assertIn('hint.Text=if state=="Generating" then progressHint()', client)
        self.assertIn("local spawn = initialSpawn", server)

    def test_android_mesh_preload_is_local_and_bounded(self):
        client = (ROOT / "src/client/Welcome.client.luau").read_text(encoding="utf-8")
        self.assertIn("local maxSample=64", client)
        self.assertIn("if #ids>=maxSample then break end", client)
        self.assertIn("(item.Position-origin).Magnitude<=160", client)
        self.assertIn("not seen[item.MeshId]", client)
        self.assertIn("ForestMeshFetchSample", client)

    def test_arrival_overlay_dismisses_on_terminal_failure(self):
        client = (ROOT / "src/client/Welcome.client.luau").read_text(encoding="utf-8")
        self.assertIn('if current=="Ready" or current=="Failed" then break end', client)
        self.assertIn("while gui.Parent do", client)
        self.assertIn("task.wait(10)", client)

    def test_scene_quality_checker_validates_authored_sakura_snapshot(self):
        scene = flat_scene()
        scene["meta"].update(worldVersion=35, generationComplete=True)
        scene["assets"] = {
            "source": "AuthoredSakura",
            "treePolicy": "Authored Sakura Forest",
            "reserved": 120,
            "fulfilled": 120,
            "foliageBalls": 0,
            "emptyMeshIds": 0,
            "undergrowthStatus": "Placed",
            "undergrowthFailures": 0,
            "undergrowthFirstError": "",
        }
        report = evaluate(scene)
        self.assertTrue(report["pass"])
        self.assertEqual(report["assetWarnings"], [])


if __name__ == "__main__":
    unittest.main()
