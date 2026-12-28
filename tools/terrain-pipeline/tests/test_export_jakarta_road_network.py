from __future__ import annotations

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import export_jakarta_road_network as road_network


class RoadNetworkExportTests(unittest.TestCase):
    def test_clips_centerlines_to_map_bounds(self) -> None:
        self.assertEqual(
            road_network.clip_segment((-5000.0, 0.0), (5000.0, 0.0)),
            ((-4096.0, 0.0), (4096.0, 0.0)),
        )
        self.assertIsNone(road_network.clip_segment((-5000.0, 0.0), (-4500.0, 200.0)))

    def test_local_width_filter_preserves_supported_streets(self) -> None:
        self.assertEqual(road_network.supported_width_m({"width": "6"}, "residential"), 6.0)
        self.assertEqual(road_network.supported_width_m({"lanes": "2"}, "residential"), 5.0)
        self.assertIsNone(road_network.supported_width_m({"width": "3.5"}, "residential"))
        self.assertIsNone(road_network.supported_width_m({"lanes": "1"}, "residential"))

    def test_export_excludes_tolls_bridges_and_narrow_local_roads(self) -> None:
        osm = {
            "elements": [
                {"type": "node", "id": 1, "lat": -6.2980, "lon": 106.8495},
                {"type": "node", "id": 2, "lat": -6.2980, "lon": 106.8496},
                {"type": "node", "id": 3, "lat": -6.2980, "lon": 106.8497},
                {"type": "node", "id": 4, "lat": -6.2981, "lon": 106.8495},
                {
                    "type": "way",
                    "id": 100,
                    "nodes": [1, 2],
                    "tags": {"highway": "residential", "width": "6"},
                },
                {
                    "type": "way",
                    "id": 101,
                    "nodes": [1, 4],
                    "tags": {"highway": "residential", "width": "3"},
                },
                {
                    "type": "way",
                    "id": 102,
                    "nodes": [2, 3],
                    "tags": {"highway": "motorway"},
                },
                {
                    "type": "way",
                    "id": 103,
                    "nodes": [3, 4],
                    "tags": {"highway": "tertiary", "width": "5", "bridge": "yes"},
                },
            ]
        }

        module, metrics = road_network.build_module(osm, use_fallback_rail=False)

        self.assertIn("WayId = 100", module)
        self.assertNotIn("WayId = 101", module)
        self.assertIn("WayId = 103", module)
        self.assertIn("IsBridge = true", module)
        self.assertIn("Layer = 0", module)
        self.assertEqual(metrics["included_ways"], 2)
        self.assertEqual(metrics["tollway_segments"], 1)
        self.assertEqual(metrics["bridge_ways"], 1)
        self.assertEqual(metrics["unsupported_width_ways"], 1)

    def test_toll_layer_parsing_for_bridges_and_tunnels(self) -> None:
        self.assertEqual(road_network.parse_toll_layer({"highway": "motorway"}), 0)
        self.assertEqual(road_network.parse_toll_layer({"highway": "motorway", "bridge": "yes"}), 1)
        self.assertEqual(road_network.parse_toll_layer({"highway": "motorway", "tunnel": "yes"}), -1)
        self.assertEqual(road_network.parse_toll_layer({"highway": "motorway", "layer": "2"}), 2)


if __name__ == "__main__":
    unittest.main()
