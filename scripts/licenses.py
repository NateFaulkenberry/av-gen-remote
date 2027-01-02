#!/usr/bin/env python3
"""The font licenses on the app's page in the Settings app (docs/kit-issues.md, K9).

scripts/licenses.py                 writes App/AVGen/Settings.bundle from the kit's license files
scripts/licenses.py --check <app>   the built app must have the whole text of both
"""
import plistlib
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FONTS = {"Inter": "Inter", "JetBrainsMono": "JetBrains Mono"}


def paragraphs(font):
    """The kit's lines are cut at 70 characters. A phone breaks them by itself."""
    text = (ROOT / f"remote-kit/brand/fonts/LICENSE-{font}.txt").read_text()
    text = re.sub(r"^-+$", "", text, flags=re.M)
    text = re.sub(r"^([A-Z &]+)$", r"\1\n", text, flags=re.M)  # a heading
    return [" ".join(part.split()) for part in re.split(r"\n\s*\n", text) if part.strip()]


def page(title, rows):
    return {"Title": title, "PreferenceSpecifiers": rows}


def link(title, file):
    return {"Type": "PSChildPaneSpecifier", "Title": title, "File": file}


def pages():
    yield "Root", page("AV Gen", [{"Type": "PSGroupSpecifier"}, link("Licenses", "Licenses")])
    yield "Licenses", page("Licenses", [link(name, font) for font, name in FONTS.items()])
    for font, name in FONTS.items():
        yield font, page(name, [{"Type": "PSGroupSpecifier", "FooterText": text} for text in paragraphs(font)])


if sys.argv[1:2] == ["--check"]:
    bundle = Path(sys.argv[2]) / "Settings.bundle"
    for file, wanted in pages():
        path = bundle / f"{file}.plist"
        if not path.exists() or plistlib.loads(path.read_bytes()) != wanted:
            sys.exit(f"{path} is missing or isn't what the kit's license files say. Run scripts/licenses.py.")
    print("ok    font licenses")
else:
    bundle = ROOT / "App/AVGen/Settings.bundle"
    bundle.mkdir(exist_ok=True)
    for file, content in pages():
        (bundle / f"{file}.plist").write_bytes(plistlib.dumps(content, sort_keys=False))
