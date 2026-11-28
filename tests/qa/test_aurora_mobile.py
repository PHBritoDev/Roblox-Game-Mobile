"""Guard the optional local aurora against high mobile costs and daylight artifacts."""
from pathlib import Path
import re
import unittest

SRC = (Path(__file__).resolve().parents[2] / "src/client/Aurora.client.luau").read_text(encoding="utf-8")


class AuroraMobileTests(unittest.TestCase):
    def test_bounded_client_only_beams(self):
        for phrase in [
            "local MAX_BANDS=6",
            "local UPDATE_INTERVAL=0.12",
            "RunService.Heartbeat:Connect",
            'Instance.new("Beam")',
            "beam.FaceCamera=true",
            "beam.Segments=28",
            "beam.LightInfluence=0",
            "p.CanCollide=false",
            "p.CanTouch=false",
            "p.CanQuery=false",
            "p.CastShadow=false",
            "connection:Disconnect()",
            "folder:Destroy()",
            "Reflexo Aurora Lago",
            "Reflexo Aurora Rio",
            "sampleOpenSky(",
        ]:
            self.assertIn(phrase, SRC)
        for disallowed in ["SoundId", "RemoteEvent", "InsertService", "require("]:
            self.assertNotIn(disallowed, SRC)

    def test_daylight_and_unready_world_are_hidden(self):
        self.assertIn("hour>=20.5", SRC)
        self.assertIn("hour<5.4", SRC)
        self.assertIn("return 0", SRC)
        self.assertIn('ForestState")~="Ready"', SRC)
        self.assertIn("band.beam.Enabled=false", SRC)
        self.assertIn("lakeShimmer.Enabled=false", SRC)
        self.assertIn("riverShimmer.Enabled=false", SRC)

    def test_subtle_motion_and_gradient(self):
        self.assertTrue(re.search(r"math\.sin\(clock\*0\.\d+\+band\.phase\)", SRC))
        self.assertIn("NumberSequenceKeypoint.new(0,1)", SRC)
        self.assertIn("NumberSequenceKeypoint.new(1,1)", SRC)
        self.assertIn("band.beam.Enabled=true", SRC)


if __name__ == "__main__":
    unittest.main()
