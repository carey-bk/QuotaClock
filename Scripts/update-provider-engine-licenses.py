#!/usr/bin/env python3
"""Generate or verify Assets/ProviderEngine-LICENSES.txt from Vendor/CodexBar metadata."""
import argparse
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
UPSTREAM = ROOT / "Vendor/CodexBar/UPSTREAM.md"
UPSTREAM_LICENSE = ROOT / "Vendor/CodexBar/LICENSE"
ACKNOWLEDGEMENTS = ROOT / "Vendor/CodexBar/Sources/CodexBarCore/Resources/Acknowledgements.json"
OUTPUT = ROOT / "Assets/ProviderEngine-LICENSES.txt"


def render() -> str:
    upstream_text = UPSTREAM.read_text(encoding="utf-8")
    match = re.search(r"Pinned commit:\s*`?([0-9a-f]{40})`?", upstream_text)
    if not match:
        raise SystemExit(f"Could not find pinned commit in {UPSTREAM}")
    revision = match.group(1)

    parts = [
        "CodexBar data engine",
        "Source https://github.com/steipete/CodexBar",
        f"Revision {revision}",
        "",
        UPSTREAM_LICENSE.read_text(encoding="utf-8").strip(),
    ]

    entries = json.loads(ACKNOWLEDGEMENTS.read_text(encoding="utf-8"))
    for entry in entries:
        name = entry["name"]
        license_name = entry.get("license", "")
        url = entry.get("url", "")
        rev = entry.get("revision", "")
        header = [f"{name}"]
        meta = [item for item in [license_name, url, f"Revision {rev}" if rev else ""] if item]
        if meta:
            header.append(" | ".join(meta))
        parts.append("\n\n" + "\n".join(header))
        for src in entry.get("sources", []):
            src_path = src.get("path", "")
            text = src.get("text", "").strip()
            if src_path:
                parts.append(f"\n[{name} / {src_path}]\n{text}")
            else:
                parts.append(f"\n{text}")

    return "\n".join(parts).rstrip() + "\n"


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Verify Assets/ProviderEngine-LICENSES.txt matches generated output")
    args = parser.parse_args()

    expected = render()
    if args.check:
        actual = OUTPUT.read_text(encoding="utf-8") if OUTPUT.exists() else ""
        if actual != expected:
            raise SystemExit(
                "Assets/ProviderEngine-LICENSES.txt is out of sync with Vendor/CodexBar. "
                "Run: python3 Scripts/update-provider-engine-licenses.py"
            )
        print("PASS: Assets/ProviderEngine-LICENSES.txt matches Vendor/CodexBar revision and acknowledgements.")
        return

    OUTPUT.write_text(expected, encoding="utf-8")
    print(f"Updated {OUTPUT} ({len(expected.encode('utf-8'))} bytes)")


if __name__ == "__main__":
    main()
