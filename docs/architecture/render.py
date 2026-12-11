"""Embed the unmodified official icons in the editable diagram source."""

import base64
from pathlib import Path
import re
import xml.etree.ElementTree as ET


ROOT = Path(__file__).resolve().parent
SOURCE = ROOT / "architecture.source.svg"
OUTPUT = ROOT / "architecture.svg"


def embed(match: re.Match[str]) -> str:
    icon = ROOT / match.group(1)
    if icon.parent != ROOT / "icons" or icon.suffix != ".svg":
        raise ValueError(f"Unexpected image reference: {icon}")
    ET.parse(icon)
    encoded = base64.b64encode(icon.read_bytes()).decode("ascii")
    return f'href="data:image/svg+xml;base64,{encoded}"'


source = SOURCE.read_text(encoding="utf-8")
ET.fromstring(source)
rendered, count = re.subn(r'href="(icons/[^"]+)"', embed, source)
if not count or 'href="icons/' in rendered:
    raise ValueError("Expected every official icon to be embedded.")
ET.fromstring(rendered)
OUTPUT.write_text(rendered, encoding="utf-8")
print(f"Embedded {count} icons into {OUTPUT.name}")
