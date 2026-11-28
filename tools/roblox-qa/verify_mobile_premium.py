#!/usr/bin/env python3
"""Verify that premium forest libraries are excluded from all Roblox builds."""
import argparse
import json
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROJECTS = ("default.project.json", "bundled.project.json", "mobile-premium.project.json")
ASSET_IDS = ("6933438443", "6432306802")


def validate():
    for filename in PROJECTS:
        project = json.loads((ROOT / filename).read_text(encoding="utf-8"))
        assert "ServerStorage" not in project["tree"], f"{filename} still injects ServerStorage assets"
    source = (ROOT / "src/server/DreamcoreWorld.server.luau").read_text(encoding="utf-8")
    assert "InsertService:LoadAsset" not in source, "Runtime still calls InsertService"
    assert all(asset_id not in source for asset_id in ASSET_IDS), "Premium asset ID remains in runtime"
    assert 'SetAttribute("AssetSource", "AuthoredSakura")' in source or 'SetAttribute("AssetSource","AuthoredSakura")' in source
    assert 'SetAttribute("VisualTreePolicy", "Authored Sakura Forest")' in source or 'SetAttribute("VisualTreePolicy","Authored Sakura Forest")' in source
    print("Authored Sakura forest verified: no ServerStorage injection or runtime InsertService calls.")


def validate_built_premium(path):
    root = ET.parse(path).getroot()
    for item in root.iter("Item"):
        name = item.find("./Properties/string[@name='Name']")
        assert not (name is not None and name.text == "ForestLibrary"), "ForestLibrary remains in built place"
    print("Built Roblox place contains no ForestLibrary.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("place", type=Path, nargs="?")
    args = parser.parse_args()
    validate()
    if args.place:
        validate_built_premium(args.place)
