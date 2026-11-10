#!/usr/bin/env python3
"""Конвертирует текстовую выгрузку документа «Герундий: разбор Модуля 3» в JSON для приложения.

Таблицы распознаются по заголовкам столбцов («№ | Предложение | Перевод | Форма | Функция»,
«№ | Слово | Перевод» и т. д.). Результат: Resources/words.json, sentences.json и theory.json.

Использование: python3 tools/import_doc.py doc.txt
"""
import json, re, sys, pathlib

FORMS = ["G Indef. Active", "G Indef. Passive", "G Perfect Active", "G Perfect Passive", "VN", "PI Indef. Active"]
FUNCS = ["подлежащее", "часть сказуемого", "прямое дополнение", "предложное дополнение", "определение", "обстоятельство"]
EXPRESSIONS = ["Выражение", "Перевод", "Выражение", "Перевод"]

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

def form_key(form):
    base = re.sub(r"\s*\(.*\)$", "", form)  # «G Indef. Active (оба)» → общая форма
    if re.match(r"(Indef|Perfect)\.? ", base):
        base = "G " + base  # в таблицах оборотов форма указана без «G»
    return base if base in FORMS else None

def function_key(func):
    if ";" in func:
        return None  # у каждого слова своя функция
    return next((f for f in FUNCS if func.lower().startswith(f.lower())), None)

def exercises(lines):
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
        if header == EXPRESSIONS and len(c) == 4:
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
            topic = f"Тест Модуля 3 — {unit}"
        form, func = row.get("form", ""), row.get("function", "")
        if row.get("note") and "Исходное предложение" in header:
            row["note"] = f"Было: {row['note']}"
        s = {
            "id": f"{topic}#{task + '.' if task else ''}{n}", "topic": topic,
            "text": row["text"], "translation": row["translation"],
            "form": form, "function": func,
            "formKey": form_key(form) if form else None,
            "functionKey": function_key(func) if func else None,
        }
        if row.get("note"):
            s["note"] = row["note"]
        sentences.append(s)
    return sentences, words + expressions  # выражения после слов юнитов, хотя в документе они раньше

def theory(lines):
    """Главы теории: «Условные обозначения», подразделы «Грамматики Модуля 3»
    и теоретическая часть каждой темы пособия (до таблицы предложений)."""
    chapters, chapter, table, grammar = [], None, None, False

    def start(title):
        nonlocal chapter
        chapter = {"id": title, "title": title, "blocks": []}
        chapters.append(chapter)

    for line in lines:
        if line.startswith("## "):
            title = line[3:].strip()
            grammar = title.startswith("Грамматика")
            chapter = table = None
            if title == "Условные обозначения":
                start("Обозначения и функции")
            elif title.startswith("Пособие. Тема"):
                start(title.removeprefix("Пособие. "))
            continue
        if line.startswith("### "):
            chapter = table = None
            if grammar:
                start(re.sub(r"^Из (пособия|учебника)\. ", "", line[4:].strip()))
            continue
        if chapter is None:
            continue
        if line.startswith("№ |"):  # дальше разбор предложений, теория темы закончилась
            chapter = table = None
            continue
        if " | " in line:
            if table is None:
                table = {"kind": "table", "header": cells(line), "rows": []}
                chapter["blocks"].append(table)
            else:
                table["rows"].append(cells(line))
            continue
        table = None
        if line.startswith("- "):
            chapter["blocks"].append({"kind": "bullet", "text": line[2:]})
        elif line.strip():
            chapter["blocks"].append({"kind": "text", "text": line})

    for ch in chapters:
        for b in ch["blocks"]:
            if b["kind"] == "table" and b["header"] == EXPRESSIONS:
                # по два выражения в строке → одно, на телефоне так читается легче
                b["header"] = EXPRESSIONS[:2]
                b["rows"] = [r[i:i + 2] for r in b["rows"] for i in (0, 2)]
    chapters = [ch for ch in chapters if ch["blocks"]]
    # вопросы на повторение — в самый конец, после тем пособия
    return sorted(chapters, key=lambda ch: ch["title"].startswith("Вопросы"))

def main(src):
    lines = pathlib.Path(src).read_text().splitlines()
    sentences, words = exercises(lines)
    chapters = theory(lines)
    for items in (sentences, words, chapters):
        for item in items:
            item.setdefault("module", 3)
    ids = [i for items in (sentences, words) for i in (x["id"] for x in items)]
    assert len(ids) == len(set(ids)), "повторяющиеся id"
    out = pathlib.Path(__file__).resolve().parent.parent / "EnglishPrep" / "Resources"
    for name, data in (("sentences", sentences), ("words", words), ("theory", chapters)):
        (out / f"{name}.json").write_text(json.dumps(data, ensure_ascii=False, indent=1))
    print(f"{len(sentences)} предложений "
          f"({sum(1 for s in sentences if s['formKey'])} в тесте на форму, "
          f"{sum(1 for s in sentences if s['functionKey'])} на функцию), {len(words)} слов, "
          f"{len(chapters)} глав теории")

if __name__ == "__main__":
    main(sys.argv[1])
