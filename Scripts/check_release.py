#!/usr/bin/env python3
"""Sanity-check App Store metadata that does not require Xcode."""
from __future__ import annotations

import json
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LOCALES = {"en", "ja", "zh-Hant", "es", "fr", "ko", "de"}
errors: list[str] = []


def fail(message: str) -> None:
    errors.append(message)


def load_catalog(path: Path) -> dict:
    if not path.exists():
        fail(f"missing {path.relative_to(ROOT)}")
        return {}
    data = json.loads(path.read_text(encoding="utf-8"))
    if data.get("sourceLanguage") != "en":
        fail(f"{path.name} sourceLanguage must be en")
    for key, entry in data.get("strings", {}).items():
        locs = entry.get("localizations", {})
        missing = LOCALES - set(locs)
        if missing:
            fail(f"{path.name} {key} missing {sorted(missing)}")
        for locale, unit in locs.items():
            value = unit.get("stringUnit", {}).get("value", "")
            if not str(value).strip():
                fail(f"{path.name} {key} empty {locale}")
    return data


def png_info(path: Path) -> tuple[int, int, int]:
    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("not a PNG")
    width, height, _bit, color = struct.unpack(">IIBB", data[16:26])
    return width, height, color


def main() -> int:
    privacy = ROOT / "Oriversi" / "PrivacyInfo.xcprivacy"
    text = privacy.read_text(encoding="utf-8") if privacy.exists() else ""
    if "NSPrivacyAccessedAPICategoryUserDefaults" not in text or "CA92.1" not in text:
        fail("PrivacyInfo.xcprivacy must declare UserDefaults CA92.1")
    if "<key>NSPrivacyTracking</key>" not in text or "<false/>" not in text:
        fail("PrivacyInfo.xcprivacy must declare tracking false")

    catalog = load_catalog(ROOT / "Oriversi" / "Localizable.xcstrings")
    load_catalog(ROOT / "Oriversi" / "InfoPlist.xcstrings")
    lesson_keys = [f"lesson.{i:02d}" for i in range(17)]
    for key in lesson_keys:
        if key not in catalog.get("strings", {}):
            fail(f"missing lesson key {key}")

    icon = ROOT / "Oriversi" / "Assets.xcassets" / "AppIcon.appiconset" / "Oriversi.png"
    try:
        width, height, color = png_info(icon)
        if (width, height) != (1024, 1024):
            fail(f"app icon must be 1024x1024, got {width}x{height}")
        if color in (4, 6) or b"tRNS" in icon.read_bytes():
            fail("app icon must not include an alpha channel")
    except Exception as exc:  # noqa: BLE001
        fail(f"app icon unreadable: {exc}")

    project = (ROOT / "Oriversi.xcodeproj" / "project.pbxproj").read_text(encoding="utf-8")
    if 'INFOPLIST_KEY_CFBundleDisplayName = "Oriversi"' not in project:
        fail("default display name should be Oriversi for global launch")
    if "ITSAppUsesNonExemptEncryption = \"NO\"" not in project:
        fail("export compliance flag missing")

    if errors:
        print("\n".join(errors), file=sys.stderr)
        return 1
    print("release metadata checks passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
