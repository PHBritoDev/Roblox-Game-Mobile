#!/usr/bin/env python3
"""Check that every Roblox build excludes the disabled premium forest libraries."""
from pathlib import Path
import argparse
import json
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]


def count_meshes(path):
    root = ET.parse(path).getroot()
    return sum(1 for node in root.iter("Item") if node.get("class") == "MeshPart")


def validate(light_file, full_file):
    projects = [json.loads((ROOT / name).read_text(encoding="utf-8"))
                for name in ("default.project.json", "bundled.project.json", "mobile-premium.project.json")]
    assert all("ServerStorage" not in project["tree"] for project in projects), "A project still injects ForestLibrary"
    assert projects[0] == projects[1] == projects[2], "Project variants differ after disabling premium libraries"
    lightweight_count = count_meshes(light_file)
    full_count = count_meshes(full_file)
    assert lightweight_count == 0, f"Unexpected {lightweight_count} MeshParts in startup build"
    assert full_count == 0, f"Unexpected {full_count} MeshParts in bundled build"
    print("All build variants verified: no premium forest library is deserialized.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("light_file", type=Path)
    parser.add_argument("full_file", type=Path)
    args = parser.parse_args()
    validate(args.light_file, args.full_file)
