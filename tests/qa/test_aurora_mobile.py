"""Guard the v44 client aurora (sky ribbons) against high mobile costs and daylight artifacts."""
from pathlib import Path
import unittest

SRC = (Path(__file__).resolve().parents[2] / "src/client/Aurora.client.luau").read_text(encoding="utf-8")


class AuroraMobileTests(unittest.TestCase):
    def test_bounded_client_only_beams(self):
        for phrase in [
            'Instance.new("Beam")',
            "b.LightInfluence = 0",
            "p.CanCollide = false",
            "p.CanTouch = false",
            "p.CanQuery = false",
            "p.CastShadow = false",
            "if acc < 1 / 20 then",
            "fill.Shadows = false",
            "gfx >= rb.r.minGfx",
        ]:
            self.assertIn(phrase, SRC)
        # Server owns the event state; the client only draws.
        for disallowed in ["RemoteEvent", "InsertService", "FireServer", "Reflexo Aurora Lago", "Reflexo Aurora Rio"]:
            self.assertNotIn(disallowed, SRC)

    def test_daylight_and_unready_world_are_hidden(self):
        self.assertIn("if hour >= 20.5 then", SRC)
        self.assertIn("if hour < 5.4 then", SRC)
        self.assertIn('GetAttribute("ForestState") == "Ready"', SRC)
        self.assertIn("rb.beams[i].Enabled = false", SRC)
        self.assertIn("fill.Enabled = false", SRC)

    def test_subtle_motion_and_edge_fade(self):
        self.assertIn("math.sin(s / 1300 + t * 0.03 + rb.phase)", SRC)
        self.assertIn("local function edgeFade(u)", SRC)
        self.assertIn("NumberSequence.new(1 - s0 * 0.95, 1 - s1 * 0.95)", SRC)


if __name__ == "__main__":
    unittest.main()
