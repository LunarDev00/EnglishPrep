#!/usr/bin/env python3
"""Конвертирует текстовую выгрузку документа с разбором модуля в JSON для приложения.

Таблицы распознаются по заголовкам столбцов («№ | Предложение | Перевод | Форма | Функция»,
«№ | Слово | Перевод» и т. д.), результат пишется в Resources/words<N>.json и sentences<N>.json.

Использование: python3 tools/import_doc.py doc.txt 3
"""
import json, re, sys, pathlib

FORMS = {
    2: ["PI Indef. Active", "PI Indef. Passive", "PI Perfect Active", "PI Perfect Passive", "PII"],
    3: ["G Indef. Active", "G Indef. Passive", "G Perfect Active", "G Perfect Passive", "VN", "PI Indef. Active"],
}
FUNCS = {
    2: ["определение", "обстоятельство", "часть сказуемого", "НПО"],
    3: ["подлежащее", "часть сказуемого", "прямое дополнение", "предложное дополнение", "определение", "обстоятельство"],
}

# Заголовок столбца → поле предложения
COLUMNS = {
    "Предложение": "text", "Предложение (с ответом)": "text", "С герундиальным оборотом": "text",
    "Английский перевод": "text",
    "Перевод": "translation", "Русское предложение": "translation",
    "Форма": "form", "Форма герундия": "form", "Что это": "form", "Форма (ключ)": "form",
    "Ответ (ключ)": "form", "Ответ и причина": "form",
    "Функция": "function", "Функция оборота": "function", "Форма и функция": "function",
    "Выражение": "note", "Исходное предложение": "note",
}

def cells(line):
    return [c.strip() for c in line.split(" | ")]

def form_key(form, module):
    base = re.sub(r"\s*\(.*\)$", "", form)  # «G Indef. Active (оба)» → общая форма
    if module == 3 and re.match(r"(Indef|Perfect)\.? ", base):
        base = "G " + base  # в таблицах оборотов форма указана без «G»
    return base if base in FORMS[module] else None

def function_key(func, module):
    if ";" in func:
        return None  # у каждого слова своя функция
    return next((f for f in FUNCS[module] if func.lower().startswith(f.lower())), None)

def main(src, module):
    lines = pathlib.Path(src).read_text().splitlines()
    sentences, words, expressions = [], [], []
    section = unit = task = header = None
    for line in lines:
        if line.startswith("## "):
            section, unit, task, header = line[3:].strip(), None, None, None
            continue
        if line.startswith("### "):
            unit, task, header = line[4:].strip(), None, None
            continue
        if m := re.match(r"\*\*(\d+)\. ", line):  # номер задания в тесте
            task = m.group(1)
            continue
        if " | " not in line:
            continue
        c = cells(line)
        if c[0] == "№" or c[0] == "Выражение":
            header = c
            continue
        if header == ["Выражение", "Перевод", "Выражение", "Перевод"] and len(c) == 4:
            # Устойчивые выражения Unit 9 — в словарь, по два в строке
            for en, ru in (c[0:2], c[2:4]):
                expressions.append({"id": f"Unit 9. Устойчивые выражения#{en}", "unit": "Unit 9. Устойчивые выражения", "en": en, "ru": ru})
            continue
        if not header or not c[0].isdigit() or len(c) != len(header):
            continue
        n = c[0]
        if header[1:] == ["Слово", "Перевод"] and section and section.startswith("Vocabulary"):
            words.append({"id": f"{unit}#{n}", "unit": unit, "en": c[1], "ru": c[2]})
            continue
        row = {COLUMNS[h]: v for h, v in zip(header, c) if h in COLUMNS}
        if "text" not in row or "translation" not in row:
            continue
        topic = section
        if unit and section and section.startswith("Учебник."):
            ex = re.match(r"Ex\. \d+", unit)
            topic = f"{section.removeprefix('Учебник. ')} — {ex.group(0) if ex else unit}"
        elif unit and section and section.startswith("Тест"):
            topic = f"Тест Модуля {module} — {unit}"
        form, func = row.get("form", ""), row.get("function", "")
        if row.get("note") and "Исходное предложение" in header:
            row["note"] = f"Было: {row['note']}"
        s = {
            "id": f"{topic}#{task + '.' if task else ''}{n}", "topic": topic,
            "text": row["text"], "translation": row["translation"],
            "form": form, "function": func,
            "formKey": form_key(form, module) if form else None,
            "functionKey": function_key(func, module) if func else None,
        }
        if row.get("note"):
            s["note"] = row["note"]
        sentences.append(s)
    words += expressions  # после слов юнитов: в документе выражения стоят раньше словаря
    for items in (sentences, words):
        ids = [x["id"] for x in items]
        assert len(ids) == len(set(ids)), "повторяющиеся id"
    out = pathlib.Path(__file__).resolve().parent.parent / "EnglishPrep" / "Resources"
    (out / f"sentences{module}.json").write_text(json.dumps(sentences, ensure_ascii=False, indent=1))
    (out / f"words{module}.json").write_text(json.dumps(words, ensure_ascii=False, indent=1))
    print(f"Модуль {module}: {len(sentences)} предложений "
          f"({sum(1 for s in sentences if s['formKey'])} в тесте на форму, "
          f"{sum(1 for s in sentences if s['functionKey'])} на функцию), {len(words)} слов")

if __name__ == "__main__":
    main(sys.argv[1], int(sys.argv[2]))
