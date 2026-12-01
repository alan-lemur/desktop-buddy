#!/usr/bin/env python3
"""Copy the hat shapes from the Mac app (Sources/BuddyCore/Rendering/HatData.swift) into
sprig.html, so both versions draw exactly the same hats. Run by make-standalone.py."""
import json, pathlib, re
here = pathlib.Path(__file__).parent
swift = (here.parent / "Sources/BuddyCore/Rendering/HatData.swift").read_text(encoding="utf-8")
data = json.loads(re.search(r'#"""\n(.*?)\n"""#', swift, re.S).group(1))
compact = json.dumps(data, separators=(",", ":"))
page = here / "sprig.html"
html = page.read_text(encoding="utf-8")
new = re.sub(r"/\*HATS-BEGIN\*/.*?/\*HATS-END\*/", lambda _: "/*HATS-BEGIN*/" + compact + "/*HATS-END*/", html, flags=re.S)
if new != html:
    page.write_text(new, encoding="utf-8")
print(f"synced {len(data)} hats")
