#!/usr/bin/env python3
"""Конвертирует текстовую выгрузку документа «Причастия: разбор предложений» в JSON для приложения.

Использование: python3 tools/import_doc.py doc.txt
"""
import json, re, sys, pathlib

FORMS = ["PI Indef. Active", "PI Indef. Passive", "PI Perfect Active", "PI Perfect Passive", "PII"]
FUNCS = ["определение", "обстоятельство", "часть сказуемого", "НПО"]

def cells(line):
    return [c.strip() for c in line.split(" | ")]

def main(src):
    lines = pathlib.Path(src).read_text().splitlines()
    sentences, words = [], []
    section = unit = None
    for line in lines:
        if line.startswith("## "):
            section, unit = line[3:].strip(), None
            continue
        if line.startswith("### "):
            unit = line[4:].strip()
            continue
        topic = section
        if unit and section and section.startswith("Учебник."):
            ex = re.match(r"Ex\. \d+", unit)
            topic = f"{section.removeprefix('Учебник. ')} — {ex.group(0) if ex else unit}"
        if " | " not in line or line.startswith("№ |"):
            continue
        c = cells(line)
        if not c[0].isdigit():
            continue
        if len(c) == 5 and section:
            n, text, tr, form, func = c
            base = re.sub(r"\s*\(.*\)$", "", form)  # «PI Indef. Active (оба)» → общая форма
            pure_form = base if base in FORMS else None
            pure_func = next((f for f in FUNCS if func.lower().startswith(f.lower())), None)
            if pure_func and ";" in func:
                pure_func = None
            sentences.append({
                "id": f"{topic}#{n}", "topic": topic, "text": text, "translation": tr,
                "form": form, "function": func, "formKey": pure_form, "functionKey": pure_func,
            })
        elif len(c) == 3 and unit:
            n, en, ru = c
            words.append({"id": f"{unit}#{n}", "unit": unit, "en": en, "ru": ru})
    out = pathlib.Path(__file__).resolve().parent.parent / "EnglishPrep" / "Resources"
    (out / "sentences.json").write_text(json.dumps(sentences, ensure_ascii=False, indent=1))
    (out / "words.json").write_text(json.dumps(words, ensure_ascii=False, indent=1))
    print(f"{len(sentences)} предложений, {len(words)} слов")

if __name__ == "__main__":
    main(sys.argv[1])
