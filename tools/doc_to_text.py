#!/usr/bin/env python3
"""Выгрузка документа (JSON с XML от Claude Docs) → текст, который читает import_doc.py.

Использование: python3 tools/doc_to_text.py dump.json doc.txt
"""
import json, sys, xml.etree.ElementTree as ET

def txt(e):
    s = ""
    for n in e.iter("text"):
        b = n.find("bold")
        s += f"**{''.join(b.itertext())}**" if b is not None else "".join(n.itertext())
    return s

def main(src, dst):
    root = ET.fromstring(json.load(open(src))["data"]["xml"])
    out = []
    for e in root:
        if e.tag == "table":
            out += [" | ".join(txt(c) for c in row) for row in e]
        elif e.tag == "paragraph":
            h = e.get("heading")
            out.append(("#" * int(h) + " " if h else "") + txt(e))
        else:
            out += ["- " + txt(c) for c in e]
    open(dst, "w").write("\n".join(out))

if __name__ == "__main__":
    main(*sys.argv[1:3])
