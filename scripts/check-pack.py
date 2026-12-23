#!/usr/bin/env python3
"""Quick checks of a language pack source (LanguagePacks/<code>/pack.json and book.json), no build needed.

    python3 -I scripts/check-pack.py de

Checks structure, counts, characters, spacing, duplicates, test ids and the crazy-sentence templates. The Swift
tests (LanguagePackTests) add the checks that need macOS: typing every character on the language's layout.
"""
import json, os, re, sys, unicodedata

COMMON = set("0123456789 .,;:!?'\"()-%/$€\n")
LATIN = set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ")
THEMES = ["food", "nature", "science", "sport", "work"]
FULLWIDTH = set("。、，．？！：；「」『』（）・《》～“”")
KANA = {chr(c) for c in list(range(0x3041, 0x3097)) + list(range(0x30A1, 0x30FB))} | {"ー"}


def is_han(ch):
    return 0x3400 <= ord(ch) <= 0x9FFF or 0xF900 <= ord(ch) <= 0xFAFF


def wc(text):
    """Words as the app counts them: runs between spaces; Chinese and Japanese one word per two characters."""
    n = 0
    for token in text.split():
        wide = sum(1 for ch in token if 0x3040 <= ord(ch) <= 0x30FF or 0x3400 <= ord(ch) <= 0x9FFF)
        n += max(1, (wide + 1) // 2) if wide else 1
    return n


def unread(text, readings, longest):
    """Han characters the readings don't cover, with the app's longest-match lookup."""
    missing, i = set(), 0
    while i < len(text):
        for length in range(min(longest, len(text) - i), 0, -1):
            if text[i:i + length] in readings:
                i += length
                break
        else:
            if is_han(text[i]):
                missing.add(text[i])
            i += 1
    return missing


def main(code):
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "LanguagePacks", code)
    pack = json.load(open(os.path.join(root, "pack.json"), encoding="utf-8"))
    book_path = os.path.join(root, "book.json")
    book = json.load(open(book_path, encoding="utf-8")) if os.path.exists(book_path) else None
    problems = []

    def need(cond, msg):
        if not cond:
            problems.append(msg)

    keys = ["format", "code", "name", "englishName", "version", "requires", "direction", "extraLetters",
            "punctuationMarks", "alphabet", "suggestedLayouts", "words", "commonWords", "sentences", "juniorWords",
            "juniorSentences", "themes", "stoneWords", "tests", "numberTests", "reading", "symbols", "accentLessons",
            "crazy"]
    for k in keys:
        need(k in pack, f"missing field {k}")
    if problems:
        return problems
    need(pack["format"] == 1, "format must be 1")
    need(pack["code"] == code, f"code {pack['code']} != folder {code}")
    need(pack["direction"] in ("ltr", "rtl"), "direction")
    need(set(pack["requires"]) <= {"latin", "nonlatin", "rtl", "clusters", "ime"}, f"requires: unknown feature in {pack['requires']}")
    scheme = pack.get("typing")
    readings = pack.get("readings") or {}
    need(scheme in (None, "hangul", "telex", "romaji", "pinyin", "tamil99"), f"typing: unknown scheme {scheme}")
    need((scheme is not None) == ("ime" in pack["requires"]), "typing and the ime feature go together")
    for word, reading in readings.items():
        if scheme == "pinyin":
            need(re.fullmatch(r"[a-zāáǎàēéěèīíǐìōóǒòūúǔùüǖǘǚǜ' ]+", reading) is not None, f"reading {word}: {reading!r} is not pinyin")
        elif scheme == "romaji":
            need(all(ch in KANA for ch in reading), f"reading {word}: {reading!r} is not kana")
        need(any(is_han(ch) for ch in word), f"reading for {word!r}, which has no Chinese characters")
    allowed = set(COMMON) | set(pack["extraLetters"]) | set(pack["punctuationMarks"]) | set(pack["alphabet"]) | set(pack["alphabet"].upper()) | set(pack.get("digits") or "") | set(pack.get("otherCharacters") or "")
    if "latin" in pack["requires"]:
        allowed |= LATIN
    if scheme == "hangul":
        allowed |= {chr(c) for c in range(0xAC00, 0xD7A4)} | {chr(c) for c in range(0x3131, 0x318F)}
    if scheme in ("romaji", "pinyin"):
        allowed |= FULLWIDTH | {ch for w in readings for ch in w}
    if scheme == "romaji":
        allowed |= KANA
    longest = max((len(w) for w in readings), default=0)
    for t in pack["symbols"].get("tokens", {}).values():
        allowed |= set(t.replace("{w}", "").replace("{n}", ""))

    def counts(field, lo, hi=None):
        n = len(pack[field])
        need(n >= lo and (hi is None or n <= hi), f"{field}: {n} (want {lo}–{hi or '∞'})")
    counts("words", 1200, 3000)
    counts("commonWords", 150, 250)
    counts("sentences", 140, 300)
    counts("juniorWords", 200)
    counts("juniorSentences", 40)
    counts("stoneWords", 6, 16)
    need(len(pack["tests"]) == 6, "tests: want 6")
    need(len(pack["numberTests"]) >= 3, "numberTests: want 3")
    need(sorted(pack["themes"]) == THEMES, f"themes must be exactly {THEMES}")
    need(len(pack["reading"]) == 6 and all(len(l) == 3 for l in pack["reading"]), "reading: 6 levels of 3")
    need(len(pack["accentLessons"]) == 5, "accentLessons: 5 strings")
    own = set(pack["extraLetters"]) | set(pack["punctuationMarks"])
    for i, lesson in enumerate(pack["accentLessons"]):
        odd = set(lesson) - own
        need(not odd, f"accentLessons[{i}] has characters outside extraLetters/punctuationMarks: {''.join(sorted(odd))}")
    for field in ["words", "commonWords", "juniorWords"]:
        dup = {w for w in pack[field] if pack[field].count(w) > 1}
        need(not dup, f"{field} duplicates: {sorted(dup)[:10]}")
        bad = [w for w in pack[field] if not all(c.isalpha() or unicodedata.category(c) in ("Mn", "Mc") for c in w)]
        need(not bad, f"{field} not letters only: {bad[:10]}")
        if not pack.get("capitalizedNouns"):
            upper = [w for w in pack[field] if w != w.lower()]
            need(not upper, f"{field} not lower case: {upper[:10]}")
    for t in pack["tests"] + pack["numberTests"]:
        for k in ["id", "title", "level", "category", "body"]:
            need(k in t, f"test {t.get('id', '?')}: missing {k}")
    if problems:
        return problems
    for t in pack["tests"]:
        need(t["id"].startswith(code + "-") and re.fullmatch(r"[A-Za-z0-9-]+", t["id"]), f"test id {t['id']}")
        need(t["level"] in ("Beginner", "Intermediate", "Advanced"), f"test level {t['level']}")
        n = wc(t["body"])
        need(140 <= n <= 260, f"test {t['id']}: {n} words")
    for t in pack["numberTests"]:
        need(t["id"].startswith(code + "-num-"), f"number test id {t['id']}")
    for t in pack["numberTests"]:
        figures = sum(ch.isdigit() for ch in t["body"])
        need(figures >= 40, f"number test {t['id']}: {figures} digits (want at least 40)")
    need([t["level"] for t in pack["numberTests"]] == ["Beginner", "Intermediate", "Advanced"],
         "numberTests levels: want Beginner, Intermediate, Advanced in that order")
    ids = [t["id"] for t in pack["tests"] + pack["numberTests"]]
    need(len(set(ids)) == len(ids), "duplicate test ids")
    targets = [50, 75, 110, 135, 165, 210]
    for i, level in enumerate(pack["reading"]):
        for p in level:
            n = wc(p["body"])
            need(0.7 * targets[i] <= n <= 1.35 * targets[i], f"reading level {i + 1} '{p['title']}': {n} words (about {targets[i]})")

    texts = []
    for f in ["words", "commonWords", "sentences", "juniorWords", "juniorSentences", "stoneWords"]:
        texts += [(f, x) for x in pack[f]]
    for k, v in pack["themes"].items():
        texts += [(f"theme {k}", x) for x in v]
    texts += [(f"test {t['id']}", t["body"]) for t in pack["tests"] + pack["numberTests"]]
    texts += [(f"reading {p['title']}", p["body"]) for l in pack["reading"] for p in l]
    texts += [(f"reading title", p["title"]) for l in pack["reading"] for p in l]
    french_spacing = code == "fr"
    for src, text in texts:
        odd = set(text) - allowed
        need(unicodedata.normalize("NFC", text) == text, f"{src}: not NFC {text[:60]!r}")
        need(not odd, f"{src}: characters {''.join(sorted(odd))!r} in {text[:60]!r}")
        if scheme in ("romaji", "pinyin"):
            missing = unread(text, readings, longest)
            need(not missing, f"{src}: no reading for {''.join(sorted(missing))} in {text[:60]!r}")
        need("  " not in text and text == text.strip(" "), f"{src}: spacing {text[:60]!r}")
        if not french_spacing:
            need(not re.search(r" [.,;:!?]", text), f"{src}: space before punctuation {text[:60]!r}")
    def ends(s):
        if code == "th":  # Thai ends a sentence with a space, not a mark
            return True
        return s.rstrip("\"'»)  」』）")[-1:] in (".", "!", "?", "…", "。", "？", "！", "।", "॥", "؟", "۔")
    for s in pack["sentences"]:
        first = next((ch for ch in s if ch.isalpha()), "")
        need((first.isupper() or not first.isupper() and first.lower() == first.upper()) and ends(s), f"sentence form: {s[:60]!r}")
    for s in pack["juniorSentences"]:
        need(ends(s), f"junior sentence end: {s[:60]!r}")

    c = pack["crazy"]
    for k in ["nouns", "adjectives", "verbs", "prepositions", "genders", "articles", "templates", "rewrites"]:
        need(k in c, f"crazy.{k} missing")
    if all(k in c for k in ["nouns", "templates", "genders", "articles"]):
        need(len(c["nouns"]) >= 30 and len(c["adjectives"]) >= 20 and len(c["verbs"]) >= 20, "crazy lists too short")
        for n in c["nouns"]:
            if ":" in n:
                need(n.split(":", 1)[0] in c["genders"], f"crazy noun gender {n}")
        for a in c["adjectives"] + c["verbs"]:
            need(len(a.split("/")) in (1, len(c["genders"])), f"crazy adjective/verb forms {a}")
        known = {"n1", "n2", "a1", "a2", "verb", "verb2", "prep", "p2"} | {a + i for a in c["articles"] for i in "12"}
        for t in c["templates"]:
            for ph in re.findall(r"\{([^}]*)\}", t):
                need(ph in known, f"crazy template placeholder {{{ph}}} in {t}")
        for r in c["rewrites"]:
            need(isinstance(r, list) and len(r) == 2, f"crazy rewrite {r}")
        for word in c["nouns"] + c["adjectives"] + c["verbs"] + c["prepositions"]:
            odd = set(word.split(":", 1)[-1].replace("/", "")) - allowed
            need(not odd, f"crazy word {word}: {''.join(odd)}")

    if book:
        for k in ["id", "title", "author", "year", "chapters"]:
            need(k in book, f"book.{k} missing")
        need(re.fullmatch(r"[a-z0-9-]+", book.get("id", "")) is not None, "book id")
        need(book.get("year", 3000) < 1930, "book must be published before 1930")
        text = "".join(ch["text"] for ch in book["chapters"])
        if sum(0x0E00 <= ord(c) <= 0x0E7F for c in text) > len(text) / 2:
            # Thai puts spaces between phrases, not words: estimate words from letters (about five per word).
            words = sum(not c.isspace() for c in text) // 5
            need(12000 <= words <= 30000, f"book: about {words} words (want 15,000–25,000)")
        else:
            words = sum(wc(ch["text"]) for ch in book["chapters"])
            need(12000 <= words <= 30000, f"book: {words} words (want 15,000–25,000)")
        for ch in book["chapters"]:
            odd = set(ch["text"]) - allowed
            need(not odd, f"book chapter {ch['title']!r}: characters {''.join(sorted(odd))!r}")
            if scheme in ("romaji", "pinyin"):
                missing = unread(ch["text"], readings, longest)
                need(not missing, f"book chapter {ch['title']!r}: no reading for {''.join(sorted(missing))}")
            need("  " not in ch["text"], f"book chapter {ch['title']!r}: double spaces")
    return problems


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("usage: check-pack.py <code>")
    found = main(sys.argv[1])
    for p in found[:80]:
        print("-", p)
    print(f"{len(found)} problems" if found else "ok")
    sys.exit(1 if found else 0)
