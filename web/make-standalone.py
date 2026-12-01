#!/usr/bin/env python3
"""Wrap sprig.html (artifact source, no document skeleton) into a standalone
DesktopBuddy.html that opens directly in a browser from disk."""
import pathlib, subprocess, sys
here = pathlib.Path(__file__).parent
subprocess.run([sys.executable, str(here / "sync-hats.py")], check=True)   # hats come from the Mac app's data
body = (here / "sprig.html").read_text(encoding="utf-8")
head = ('<!doctype html><html lang="en"><head><meta charset="utf-8">'
        '<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">'
        '<style>:root{padding-top:env(safe-area-inset-top,0px);padding-bottom:env(safe-area-inset-bottom,0px)}'
        'body{margin:0}[hidden]{display:none!important}</style></head><body>')
(here / "DesktopBuddy.html").write_text(head + body + "</body></html>\n", encoding="utf-8")
print("wrote", here / "DesktopBuddy.html")
