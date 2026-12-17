"""Validate local Markdown references, SVGs and recorded load summaries."""
import json
import re
from pathlib import Path
from xml.etree import ElementTree

for page in Path(".").rglob("*.md"):
    for href in re.findall(r'\]\(([^)]+)\)|src="([^"]+)"', page.read_text()):
        url = "".join(href).split("#")[0]
        if url and "://" not in url:
            assert (page.parent / url).exists(), (page, url)
for image in Path("assets").rglob("*.svg"):
    ElementTree.parse(image)
metrics = json.loads(Path("evidence/ingress-ci.json").read_text())["metrics"]
assert metrics["http_reqs"]["count"] == 19545
assert round(metrics["http_req_duration"]["p(95)"], 2) == 4.33
print("Local links, SVG syntax and published ingress figures checked")
