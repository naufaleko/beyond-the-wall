from __future__ import annotations

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import export_road_map_inspector as inspector


class RoadMapInspectorTests(unittest.TestCase):
    def test_parses_roads_toll_layers_and_junctions(self) -> None:
        sample = """
        Roads = table.freeze({
            table.freeze({
                WayId = 12345,
                Highway = "primary",
                WidthStuds = 24,
                Points = table.freeze({
                    Vector2.new(10.0, 20.0),
                    Vector2.new(30.0, 40.0),
                }),
            }),
        }),
        TollwaySegments = table.freeze({
            table.freeze({ A = Vector2.new(-50.0, 0.0), B = Vector2.new(50.0, 0.0), Layer = 1 }),
        }),
        FourWayJunctions = table.freeze({
            Vector2.new(100.0, -200.0),
        }),
        """
        parsed = inspector.parse_road_network_luau(sample)
        self.assertEqual(len(parsed["roads"]), 1)
        self.assertEqual(parsed["roads"][0]["id"], 12345)
        self.assertEqual(parsed["tollSegments"][0]["layer"], 1)
        self.assertEqual(parsed["junctions"], [[100.0, -200.0]])

    def test_builds_self_contained_html_without_em_dash(self) -> None:
        html = inspector.build_html(
            {"roads": [], "tollSegments": [], "junctions": []},
            [],
        )
        self.assertIn("Jakarta Road Inspector", html)
        self.assertNotIn("\u2014", html)


if __name__ == "__main__":
    unittest.main()
