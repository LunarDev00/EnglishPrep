#!/usr/bin/env python3
"""Конвертирует текстовую выгрузку документа «Модуль 1. Система времён, пассивный
залог и модальные глаголы» в JSON для приложения: Resources/sentences_m1.json,
words_m1.json и theory_m1.json. Уже имеющиеся файлы (Модуль 3) помечаются
полем «module»: 3, новые — «module»: 1.

Использование: python3 tools/import_module1.py doc1.txt
"""
import json, re, sys, pathlib

MODULE = 1
OUT = pathlib.Path(__file__).resolve().parent.parent / "EnglishPrep" / "Resources"

TENSE = re.compile(
    r"\b(?:Present|Past|Future)\s+(?:Continuous|Perfect(?:\s+Continuous)?|Simple)"
    r"(?:-in-the-Past)?(?:\s+(?:Active|Passive))?\b|\bFuture-in-the-Past\b")
INFINITIVE = re.compile(r"\b(Simple|Perfect)(?:\s+(Active|Passive))?\s+Infinitive(?:\s+of\s+be)?\b")


def form_key(note, voice="Active"):
    """Ключ теста «определи форму»: время/залог или вид инфинитива после модального.
    Если разбор называет только время, залог берётся из темы (темы однозалоговые)."""
    m = INFINITIVE.search(note)
    if m:
        return f"{m.group(1)} {m.group(2) or 'Active'} Infinitive"
    m = TENSE.search(note)
    if not m:
        return None
    key = m.group(0)
    if "Active" not in key and "Passive" not in key:
        key += f" {voice}"
    return key


def table_kind(header):
    """Тип таблицы по её заголовку: предложения, слова или None."""
    h = [re.sub(r"\s*[—–]\s*.*$", "", x).strip().lower() for x in header]
    h = [x.rsplit(" (", 1)[0] for x in h]  # «Предложение (с ответом)» без пояснений
    if h[:1] != ["№"]:
        return None
    rest = h[1:]
    if rest in (["предложение", "перевод", "разбор"],
                ["предложение", "перевод"],
                ["предложение с ответом", "перевод"],
                ["ответ", "перевод"],
                ["ответ", "перевод / основание"]):
        return "sentence"
    if rest == ["слово", "ответ", "перевод"]:
        return "word-key"
    if rest == ["слово"]:
        return "word-pair"
    return None


def topic_of(section, sub, voice="Active"):
    """Тема предложений по разделу и подразделу документа."""
    title = re.sub(r"^\d+\.\s*", "", section)  # «4. Учебник. …» → «Учебник. …»
    if title.startswith("Vocabulary") and sub:
        return sub  # имена unit'ов уже полные: «Unit 1. Basic Concepts of Electricity»
    if title.startswith("Тест"):
        stripped = re.sub(r"^\w+ test\.\s*", "", sub)  # «Vocabulary test. Задание 1»
        return f"Тест Модуля {MODULE} — {stripped}"
    if title.startswith("Трудности"):
        unit = re.match(r"Unit \d+", sub)
        return f"Трудности перевода — {unit.group(0) if unit else sub}"
    if sub:
        ex = re.match(r"Ex\. (\S+)", sub)  # «Ex. 1a. Модальные глаголы» → «Ex. 1a»
        label = f"Ex. {ex.group(1).rstrip('.')}" if ex else sub
        return f"{title} — {label}"
    return title


def sentences_words(lines):
    sentences, words = [], []
    section = sub = header = kind = topic = None
    for line in lines:
        if line.startswith("# "):
            section, sub, header, kind, topic = line[2:].strip(), None, None, None, None
            continue
        if line.startswith("## "):
            sub, header, kind, topic = line[3:].strip(), None, None, None
            continue
        if "\t" not in line:
            continue
        c = [x.strip() for x in line.split("\t")]
        if c[0] == "№":  # заголовок таблицы
            header = c
            kind = table_kind(c)
            voice = "Passive" if "ассив" in section else "Active"
            topic = topic_of(section, sub, voice) if kind and section else None
            if kind == "word-key" and topic:
                topic = f"Тест Модуля {MODULE} — Задание 1. Слова"
            continue
        if not kind or not c[0].isdigit() or len(c) != len(header):
            continue
        n = c[0]
        if kind == "sentence":
            s = {"id": f"{topic}#{n}", "topic": topic, "module": MODULE,
                 "text": c[1], "translation": c[2], "form": "", "function": ""}
            if len(c) > 3:
                s["note"] = c[3]
                key = form_key(c[3], voice)
                if key:
                    s["form"] = s["formKey"] = key
            sentences.append(s)
        elif kind == "word-key":  # слово + ответ из теста + перевод
            words.append({"id": f"{topic}#{c[1]}", "unit": topic, "module": MODULE,
                          "en": c[1], "ru": c[3]})
        elif kind == "word-pair":  # «Basic (adj.) - основной»
            en, ru = c[1].split(" - ", 1)
            en = re.sub(r"\s*\([^)]*\)", "", en)          # часть речи: (n.), (v.), pl.
            en = re.sub(r"\s*\[[^\]]*\]", "", en).strip()  # транслитерация
            words.append({"id": f"{topic}#{en}", "unit": topic, "module": MODULE,
                          "en": en, "ru": ru.strip()})
    return sentences, words


THEORY_KEEP = re.compile(
    r"^(Условные обозначения|\d+\.\s*(?:Теория\.|Трудности перевода|Вопросы для повторения|Типичные ловушки))")


def chapters(lines):
    """Главы теории: условные обозначения, разделы «Теория …», трудности
    перевода, вопросы на повторение и ловушки. Остальное пропускается."""
    out, chapter, table, qa, pending_q = [], None, None, False, False
    for line in lines:
        if line.startswith("# "):
            section = line[2:].strip()
            chapter = table = qa = pending_q = None
            if THEORY_KEEP.match(section):
                title = re.sub(r"^\d+\.\s*", "", section)  # «1. Теория.» → «Теория.»
                title = re.sub(r"\s*\(.*?\)\s*$", "", title) if "Условные" not in title else title
                chapter = {"id": f"Модуль {MODULE}. {title}",
                           "title": f"Модуль {MODULE}. {title}", "module": MODULE, "blocks": []}
                out.append(chapter)
            continue
        if chapter is None:
            continue
        if line.startswith("## "):
            # подразделы «Трудностей перевода» не сбрасывают главу: там таблицы-предложения
            table = None
            qa = pending_q = False
            continue
        if "\t" in line:
            c = [x.strip() for x in line.split("\t")]
            if c[0] == "№":
                chapter = table = None
                qa = pending_q = False
                continue
            if table is None:
                table = {"kind": "table", "header": c, "rows": []}
                chapter["blocks"].append(table)
            else:
                table["rows"].append(c)
            qa = pending_q = False
            continue
        table = None
        if not line.strip():
            continue
        if chapter["id"].endswith("Вопросы для повторения с краткими ответами") \
                and re.match(r"^\d+\. ", line):
            chapter["blocks"].append({"kind": "bullet", "text": line})
            pending_q = True
            continue
        if pending_q:  # строка с кратким ответом после вопроса
            chapter["blocks"][-1]["text"] += " — " + line
            pending_q = False
            continue
        chapter["blocks"].append({"kind": "text", "text": line})
    return [ch for ch in out if ch["blocks"]]


def main(src):
    lines = pathlib.Path(src).read_text().splitlines()
    sentences, words = sentences_words(lines)
    theory = chapters(lines)

    # Уже собранные данные Модуля 3 — помечаем module: 3 (идемпотентно)
    for name in ("sentences", "words", "theory"):
        path = OUT / f"{name}.json"
        old = json.loads(path.read_text()) if path.exists() else []
        for item in old:
            item.setdefault("module", 3)
        path.write_text(json.dumps(old, ensure_ascii=False, indent=1))

    for name, data in (("sentences_m1", sentences), ("words_m1", words), ("theory_m1", theory)):
        (OUT / f"{name}.json").write_text(json.dumps(data, ensure_ascii=False, indent=1))

    ids = [s["id"] for s in sentences] + [w["id"] for w in words]
    assert len(ids) == len(set(ids)), "повторяющиеся id"
    print(f"{len(sentences)} предложений ({sum(1 for s in sentences if s.get('formKey'))} "
          f"на форму), {len(words)} слов, {len(theory)} глав теории")
    topics = {}
    for s in sentences:
        topics[s["topic"]] = topics.get(s["topic"], 0) + 1
    for t, n in topics.items():
        print(f"  {n}  {t}")


if __name__ == "__main__":
    main(sys.argv[1])
