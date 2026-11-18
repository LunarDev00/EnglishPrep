#!/usr/bin/env python3
"""Импортирует выгрузку PDF «Технический английский: разбор всех модулей» в JSON
для приложения: EnglishPrep/Resources/words_all.json, sentences_all.json,
theory_all.json. Модули 1 и 3 в приложении уже есть (words_m1 и т. д.), поэтому
по умолчанию берутся остальные: 2, 4, 5, 6, 7, 8.

Источники в документе:
  • «Тематический словарь Module N»    → слова (unit, en, ru)
  • «Словарь трудных слов и выражений» → выражения (unit «Трудные выражения», note-подсказка)
  • «Типовик · Раздел N»               → предложения по темам X.Y (en, перевод, разбор)
                                         + главы теории (абзац темы) + ключи тестов

Использование: python3 tools/import_pdf.py doc.txt
"""
import json, re, sys, pathlib

OUT = pathlib.Path(__file__).resolve().parent.parent / "EnglishPrep" / "Resources"
MODULES = [2, 4, 5, 6, 7, 8]

PAGE = re.compile(r"^@@PAGE \d+@@$")
FOOTER = re.compile(r"^(?:Module \d+\.|1 https://ru\.scribd\.com)")
SECTION = re.compile(r"^(?:Тематический словарь|Словарь трудных|Типовик|Test \d)")


# --- ключи теста «определи …» по модулям -------------------------------------

def key_m2(text, topic):
    if "Participle I Passive" in text:
        return "Participle I Passive"
    if "Perfect Participle Passive" in text:
        return "Perfect Participle Passive"
    if "Perfect Participle" in text:
        return "Perfect Participle"
    if "Participle I" in text:
        return "Participle I"
    if "Participle II" in text:
        return "Participle II"
    return "Независимый оборот" if re.match(r"2\.[34]", topic) else None


def key_m4(text, topic):
    n = topic.split(".")[1]
    if n == "1":
        return "there + be" if re.search(r"\bthere\b", text) else "it"
    if n == "2":
        return "one" if re.search(r"\bone\b", text, re.I) else "we / you / they"
    return None


def key_m5(text, topic):
    """Функция инфинитива; для оборотов — ключ по теме; если разбор называет
    несколько разных функций — тест пропускает предложение."""
    if topic.startswith("5.2"):
        return "объектный оборот"
    if topic.startswith("5.3"):
        return "субъектный оборот"
    keys = set()
    for p in text.replace("Разбор:", "").split(";"):
        low = p.lower().replace("\u2011", "-")  # неразрывный дефис
        if "for-оборот" in low or "for‑оборот" in low:
            keys.add("for-оборот")
        elif "цель" in low:
            keys.add("обстоятельство цели")
        elif "именная часть" in low or "часть сказуемого" in low:
            keys.add("именная часть сказуемого")
        elif "сложное дополнение" in low:
            keys.add("сложное дополнение")
        elif "подлежащее" in low:
            keys.add("подлежащее")
        elif "определение" in low:
            keys.add("определение")
    return keys.pop() if len(keys) == 1 else None


def key_m6(text, topic):
    """Способ выражения определения; несколько способов в разборе → пропуск."""
    keys = set()
    for p in text.replace("Разбор:", "").split(";"):
        low = p.lower().replace("\u2011", "-")
        if "герундий" in low:
            keys.add("герундий")
        elif "инфинитив" in low:
            keys.add("инфинитив")
        elif "притяжательный" in low:
            keys.add("притяжательный падеж")
        elif "цепочк" in low or "сущ" in low:
            keys.add("существительное")
        elif "прилагательн" in low:
            keys.add("прилагательное")
        elif "придаточн" in low:
            keys.add("придаточное предложение")
        elif "бессоюзн" in low:
            keys.add("бессоюзное")
        elif "participle" in low or "причаст" in low:
            keys.add("причастие")
    if keys:
        return keys.pop() if len(keys) == 1 else None
    if topic.startswith("6.2"):
        return "придаточное предложение"
    if topic.startswith("6.3"):
        return "бессоюзное"
    return None


def key_m7(text, topic):
    low = text.lower()
    if "нулевой" in low:
        return "нулевой"
    if topic.startswith("7.2"):
        return "второй"
    if topic.startswith("7.3"):
        return "третий"
    if topic.startswith("7.4"):
        return "бессоюзное"
    return "первый" if topic.startswith("7.1") else None


def key_m8(text, topic):
    return {"1": "подлежащее", "2": "сказуемое",
            "3": "дополнение", "4": "обстоятельство"}.get(topic.split(".")[1])


QUIZ = {
    2: ("Причастие", "Какая форма у выделенного слова?", key_m2),
    4: ("Конструкция", "Какая конструкция в предложении?", key_m4),
    5: ("Функция инфинитива", "Какая функция у инфинитива?", key_m5),
    6: ("Определение", "Чем выражено определение?", key_m6),
    7: ("Тип условия", "Какой это тип условного предложения?", key_m7),
    8: ("Тип придаточного", "Какой это тип придаточного?", key_m8),
}

# Ошибки источника: в Типовике Темы 5.3 №10–14 переводы перепутаны с другим
# упражнением (не соответствуют английским предложениям) — не импортировать.
DROP = {f"m5:Тема 5.3. Субъектный инфинитивный оборот (сложное подлежащее)#{n}"
        for n in range(10, 15)}


# --- утилиты -----------------------------------------------------------------

def first_cyr_index(s):
    for i, ch in enumerate(s):
        if "\u0400" <= ch <= "\u04FF":
            return i
    return -1


def split_en_ru(s):
    i = first_cyr_index(s)
    if i <= 0:
        return s.strip(), ""
    return s[:i].strip(), s[i:].strip()


def read_lines(path):
    return [l for l in (line.strip() for line in pathlib.Path(path).read_text().split("\n"))
            if l and not PAGE.match(l) and not FOOTER.match(l)]


# --- словари -----------------------------------------------------------------

def parse_dict(lines, i, module, kind):
    items, row, header_seen = [], None, False
    i += 1  # пропустить строку-заголовок раздела
    while i < len(lines):
        line = lines[i]
        if SECTION.match(line) or re.match(r"^Module \d+", line):
            break
        if line.startswith("Юнит English"):
            header_seen, row = True, None
            i += 1
            continue
        if not header_seen:
            i += 1
            continue
        m = re.match(r"^Unit (\d+)\b(.*)$", line)
        if m:
            if row:
                items.append(row)
            row = {"unit_num": int(m.group(1)), "payload": [m.group(2).strip()]}
            i += 1
            continue
        if row is None:
            i += 1
            continue
        if re.match(r"^с\. \d+$", line):
            i += 1
            continue
        row["payload"].append(line)
        i += 1
    if row:
        items.append(row)

    out = []
    for row in items:
        unit = f"Unit {row['unit_num']}"
        text = " ".join(p for p in row["payload"] if p)
        if kind == "words":
            en, ru = split_en_ru(text)
            if not en or not ru:
                print(f"  ! слова M{module}: не разобрана строка «{text[:60]}»")
                continue
            out.append({"id": f"m{module}:{unit}:{en}", "module": module,
                        "unit": unit, "en": en, "ru": ru})
        else:
            # Трудные выражения: строки образуют блоки en → перевод → подсказка.
            # Перевод может переноситься со строчной буквы; как только началась
            # подсказка, всё дальнейшее относится к ней.
            en_lines, ru_lines, hint_lines = [], [], None
            for k, p in enumerate(row["payload"]):
                p = p.strip()
                if not p:
                    continue
                cyr = first_cyr_index(p)
                if hint_lines is not None:
                    hint_lines.append(p)
                elif not ru_lines:
                    if cyr < 0:
                        en_lines.append(p)
                    elif k == 0 and cyr > 0:  # «armature якорь; …» в одной строке
                        en, ru = split_en_ru(p)
                        en_lines.append(en)
                        ru_lines.append(ru)
                    else:
                        ru_lines.append(p)
                elif re.match(r"^[а-яё]", p) and not hint_lines:
                    ru_lines.append(p)
                else:
                    hint_lines = [p]
            en = " ".join(en_lines).strip()
            ru = " ".join(ru_lines).strip()
            note = " ".join(hint_lines or []).strip()
            if not en or not ru:
                print(f"  ! выражения M{module}: пустое en/ru: {row['payload']}")
                continue
            out.append({"id": f"m{module}:Трудные выражения:{en}", "module": module,
                        "unit": "Трудные выражения", "en": en, "ru": ru,
                        **({"note": note} if note else {})})
    return out, i


# --- типовик -----------------------------------------------------------------

def parse_typesec(lines, i):
    """Темы X.Y: теория-абзац и предложения «N. en / ru / Разбор: …»."""
    sections = []
    cur, sent, part = None, None, None
    i += 1  # пропустить строку «Типовик · Раздел N»

    def flush_sent():
        nonlocal sent, part
        if sent and sent["en"]:
            sent["en"] = " ".join(sent["en"]).strip()
            sent["ru"] = " ".join(sent["ru"]).strip()
            analysis = " ".join(sent["analysis"]).strip()
            if analysis.startswith("Разбор:"):
                analysis = analysis[len("Разбор:"):].strip()
            sent["analysis"] = analysis
            cur["sents"].append(sent)
        sent, part = None, None

    while i < len(lines):
        line = lines[i]
        if SECTION.match(line) or re.match(r"^Module \d+", line):
            break
        m = re.match(r"^Тема (\d+\.\d+)\. (.+)$", line)
        if m:
            flush_sent()
            if cur:
                sections.append(cur)
            cur = {"n": m.group(1), "title": m.group(2).strip(), "theory": [], "sents": []}
            part = None
            i += 1
            continue
        if cur is None:
            i += 1
            continue
        # Перенесённый хвост заголовка темы («… неполные обстоятельственные» + «придаточные»)
        if not cur["theory"] and not cur["sents"] and sent is None \
                and re.match(r"^[а-яё]", line):
            cur["title"] += " " + line.strip().lower()
            i += 1
            continue
        if re.match(r"^[абв]\) ", line):  # подзаголовок внутри темы («б) Сказуемое в …»)
            flush_sent()
            i += 1
            continue
        m = re.match(r"^(\d{1,3})\. (.*)$", line)
        if m:
            flush_sent()
            sent = {"en": [m.group(2).strip()], "ru": [], "analysis": []}
            part = "en"
            i += 1
            continue
        if sent is None:
            cur["theory"].append(line)
            i += 1
            continue
        if line.startswith("Разбор:"):
            part = "analysis"
            sent["analysis"].append(line)
            i += 1
            continue
        if part == "en" and first_cyr_index(line) == 0:
            part = "ru"
        sent[part].append(line)
        i += 1
    flush_sent()
    if cur:
        sections.append(cur)
    return sections, i


def main():
    lines = read_lines(sys.argv[1])
    words, sentences, theory = [], [], []
    i = 0
    while i < len(lines):
        line = lines[i]
        m = re.match(r"^Тематический словарь Module (\d+)$", line)
        if m and int(m.group(1)) in MODULES:
            got, i = parse_dict(lines, i, int(m.group(1)), "words")
            words += got
            print(f"Тематический словарь Module {m.group(1)}: {len(got)} слов")
            continue
        m = re.match(r"^Словарь трудных слов и выражений Module (\d+)$", line)
        if m and int(m.group(1)) in MODULES:
            got, i = parse_dict(lines, i, int(m.group(1)), "hard")
            words += got
            print(f"Словарь трудных выражений Module {m.group(1)}: {len(got)} выражений")
            continue
        m = re.match(r"^Типовик · Раздел (\d+)\.", line)
        if m and int(m.group(1)) in MODULES:
            module = int(m.group(1))
            sections, i = parse_typesec(lines, i)
            for sec in sections:
                key_fn = QUIZ[module][2]
                for k, s in enumerate(sec["sents"], 1):
                    if not s["en"] or not s["ru"] or not s["analysis"]:
                        print(f"  ! M{module} Тема {sec['n']} №{k}: неполное предложение: "
                              f"en={bool(s['en'])} ru={bool(s['ru'])} разбор={bool(s['analysis'])}")
                        continue
                    topic = f"Тема {sec['n']}. {sec['title']}"
                    sid = f"m{module}:{topic}#{k}"
                    if sid in DROP:
                        continue
                    key = key_fn(s["analysis"], sec["n"]) if key_fn else None
                    sentences.append({
                        "id": sid,
                        "topic": topic, "module": module,
                        "text": s["en"], "translation": s["ru"],
                        "form": "", "function": "",
                        "formKey": key, "functionKey": None,
                        "note": s["analysis"],
                    })
                theory.append({"id": f"m{module}:Тема {sec['n']}",
                               "title": f"Тема {sec['n']}. {sec['title']}",
                               "module": module,
                               "blocks": ([{"kind": "text", "text": " ".join(sec["theory"])}]
                                          if sec["theory"] else [])})
            print(f"Типовик Раздел {module}: тем {len(sections)}, "
                  f"предложений {sum(len(s['sents']) for s in sections)}")
            continue
        i += 1

    print(f"\nИтого: слов {len(words)}, предложений {len(sentences)}, глав теории {len(theory)}")
    for name, data in (("words_all", words), ("sentences_all", sentences), ("theory_all", theory)):
        path = OUT / f"{name}.json"
        path.write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding="utf-8")
        print(f"  → {path.name}: {len(data)}")


if __name__ == "__main__":
    main()
