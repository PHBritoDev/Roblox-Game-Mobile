"""Guards for the 5-phase Sakura dawn/afternoon/dusk/twilight/night loop and midnight wrap."""
from pathlib import Path
import unittest

SRC = (Path(__file__).resolve().parents[2] / "src/server/DreamcoreWorld.server.luau").read_text(encoding="utf-8")


def clock_at(start, target, t):
    delta = (target - start + 12) % 24 - 12
    return (start + delta * t) % 24


class LightingCycleTests(unittest.TestCase):
    def test_five_sakura_moods_are_present(self):
        for label in (
            "First Light Meadow",
            "Sunlit Sakura Afternoon",
            "Golden Nostalgia",
            "Cold Twilight",
            "Starry Dream Night",
        ):
            self.assertIn('name = "' + label + '"', SRC)
        self.assertIn("local sequence={1,2,3,4,5}", SRC)

    def test_midnight_interpolation_never_jumps_to_midday(self):
        self.assertIn("local clockDelta=(target.clock-start.clock+12)%24-12", SRC)
        self.assertIn("Lighting.ClockTime=(start.clock+clockDelta*smooth)%24", SRC)
        self.assertGreater(clock_at(23.75, 7.15, 0.5), 0)
        self.assertLess(clock_at(23.75, 7.15, 0.5), 7.15)
        self.assertAlmostEqual(clock_at(23.75, 7.15, 1), 7.15)

    def test_mobile_update_interval_preserved(self):
        self.assertIn("task.wait(0.5)", SRC)
        self.assertIn("if t>=1 then break end", SRC)


if __name__ == "__main__":
    unittest.main()
