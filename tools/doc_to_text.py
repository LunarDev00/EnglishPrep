#!/usr/bin/env python3
"""Выгрузка документа (JSON с XML от Claude Docs) → текст, который читает import_doc.py.

Большой документ Claude Docs отдаёт по частям: каждую часть сохраните в свой файл
и передайте их по порядку, пропущенные куски (<gap>) заполнятся следующими частями.

Использование: python3 tools/doc_to_text.py doc.txt part1.json [part2.json ...]
"""
import json, sys, xml.etree.ElementTree as ET

def txt(e):
    s = ""
    for n in e.iter("text"):
        b = n.find("bold")
        s += f"**{''.join(b.itertext())}**" if b is not None else "".join(n.itertext())
    return s

def walk(e, out):
    for c in e:
        if c.tag == "gap":
            continue
        if c.tag == "table":
            out.append("")  # пустая строка разделяет соседние таблицы
            out += [" | ".join(txt(cell) for cell in row) for row in c if row.tag == "row"]
        elif c.tag == "paragraph":
            h = c.get("heading")
            out.append(("#" * int(h) + " " if h else "") + txt(c))
        else:
            out += ["- " + txt(p) for p in c.iter("paragraph")]

def main(dst, *parts):
    out = []
    for src in parts:
        walk(ET.fromstring(json.load(open(src))["data"]["xml"]), out)
    open(dst, "w").write("\n".join(out))

if __name__ == "__main__":
    main(*sys.argv[1:])
