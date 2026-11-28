"""The former premium meadow layer stays disabled until new foliage is authored."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
SRC = (ROOT / "src/server/DreamcoreWorld.server.luau").read_text(encoding="utf-8")


class PremiumMeadowTests(unittest.TestCase):
    def test_no_external_meadow_or_forest_templates_are_loaded(self):
        self.assertNotIn("InsertService:LoadAsset", SRC)
        self.assertNotIn("local meadowPremiumTufts=0", SRC)
        self.assertNotIn("local undergrowthTemplates={}", SRC)

    def test_meadow_telemetry_is_explicitly_disabled(self):
        self.assertIn('SetAttribute("ForestMeadowPremiumTufts",0)', SRC)
        self.assertIn('SetAttribute("ForestUndergrowthModels",0)', SRC)
        self.assertIn('SetAttribute("ForestUndergrowthLoadStatus","Disabled")', SRC)

    def test_new_foliage_is_reserved_for_a_future_authored_pass(self):
        self.assertIn("A nova vegetacao sera reconstruida", SRC)
        self.assertIn('SetAttribute("VisualTreePolicy","Disabled pending new authored forest")', SRC)


if __name__ == "__main__":
    unittest.main()
