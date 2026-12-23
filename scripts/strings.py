"""Localization helper for Grabwell Typing Tutor.

collect <stringsdata dir> <en.json> [--gaps]   gather keys from the compiler's .stringsdata files
check                                           compare every Localization/<lang>.json with en.json
build <app Resources dir>                       write <lang>.lproj/Localizable.strings for the app bundle
"""
import glob, json, os, re, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LOC = os.path.join(ROOT, 'Localization')
PLACEHOLDER = re.compile(r'%(?:\d+\$)?(?:lld|ld|d|@|f|\.\d+f|%)')

def placeholders(s):
    """Placeholder types in order, ignoring positional prefixes: '%2$@ %1$lld' -> ['@','lld'] sorted by position."""
    found = []
    auto = 0
    for m in re.finditer(r'%(?:(\d+)\$)?(lld|ld|d|@|f|\.\d+f|%)', s):
        if m.group(2) == '%':
            continue
        pos = int(m.group(1)) if m.group(1) else (auto := auto + 1)
        found.append((pos, m.group(2)))
    return [t for _, t in sorted(found)]

def collect(src, dest, gaps):
    keys = {}
    for f in sorted(glob.glob(os.path.join(src, '*.stringsdata'))):
        data = json.load(open(f))
        source = os.path.relpath(data.get('source', f), ROOT)
        for table, entries in data.get('tables', {}).items():
            for e in entries:
                k = e['key']
                if not k.strip() or not re.search(r'[A-Za-z]', k):
                    continue
                keys.setdefault(k, {'en': k, 'where': []})
                keys[k]['where'].append(f"{source}:{e['location']['startingLine']}")
    extra = os.path.join(LOC, 'extra-keys.txt')
    if os.path.exists(extra):
        for line in open(extra):
            line = line.rstrip('\n')
            if line and not line.startswith('#'):
                keys.setdefault(line, {'en': line, 'where': ['Localization/extra-keys.txt']})
    out = {k: keys[k] for k in sorted(keys)}
    json.dump(out, open(dest, 'w'), ensure_ascii=False, indent=1)
    print(f'{len(out)} keys -> {os.path.relpath(dest, ROOT)}')
    if gaps:
        known = {re.sub(r'%(?:\d+\$)?(?:lld|ld|d|@|f|\.\d+f)', '%@', k).replace('%%', '%') for k in out}
        for path in sorted(glob.glob(os.path.join(ROOT, 'Sources/TypingTutor/**/*.swift'), recursive=True)):
            for n, s in literals(open(path).read()):
                if re.search(r'[A-Za-z]{2,}', s) and re.search(r'\s', s) and s not in known:
                    print(f'GAP {os.path.relpath(path, ROOT)}:{n}: {s}')

def literals(code):
    """(line, text) for every one-line string literal, interpolations shown as %@ (nested literals listed too)."""
    found, i, line = [], 0, 1
    def lit(i, line):
        # code[i] is the opening quote; returns (text, end index, line)
        start_line, out, i = line, [], i + 1
        while i < len(code) and code[i] not in '"\n':
            if code[i] == '\\' and code[i + 1] == '(':
                depth, i = 1, i + 2
                while i < len(code) and depth:
                    c = code[i]
                    if c == '"':
                        t, i, line = lit(i, line)
                        found.append((line, t))
                        continue
                    depth += (c == '(') - (c == ')')
                    i += 1
                out.append('%@')
            elif code[i] == '\\':
                out.append(code[i:i + 2]); i += 2
            else:
                out.append(code[i]); i += 1
        return ''.join(out), i + 1, start_line
    while i < len(code):
        c = code[i]
        if code.startswith('//', i):
            i = code.find('\n', i)
            if i < 0: break
        elif code.startswith('"""', i):
            j = code.find('"""', i + 3)
            line += code.count('\n', i, j); i = j + 3
        elif c == '"':
            t, i, l = lit(i, line)
            found.append((l, t))
        else:
            line += c == '\n'; i += 1
    return found

def check():
    en = json.load(open(os.path.join(LOC, 'en.json')))
    ok = True
    for path in sorted(glob.glob(os.path.join(LOC, '*.json'))):
        lang = os.path.basename(path)[:-5]
        if lang == 'en':
            continue
        tr = json.load(open(path))
        missing = [k for k in en if k not in tr or not str(tr[k]).strip()]
        stale = [k for k in tr if k not in en]
        bad = [k for k in en if k in tr and placeholders(k) != placeholders(tr[k])]
        status = 'ok' if not (missing or bad) else 'INCOMPLETE'
        print(f'{lang:7} {len(en) - len(missing):4}/{len(en)} translated, {len(stale)} stale, {len(bad)} placeholder errors  {status}')
        for k in bad[:10]:
            print(f'   placeholder mismatch: {k!r} -> {tr[k]!r}')
        ok = ok and not bad
    return 0 if ok else 1

def build(resources):
    en = json.load(open(os.path.join(LOC, 'en.json')))
    langs = []
    for path in sorted(glob.glob(os.path.join(LOC, '*.json'))):
        lang = os.path.basename(path)[:-5]
        table = {k: k for k in en} if lang == 'en' else {
            k: v for k, v in json.load(open(path)).items()
            if k in en and str(v).strip() and placeholders(k) == placeholders(v)}
        d = os.path.join(resources, f'{lang}.lproj')
        os.makedirs(d, exist_ok=True)
        tmp = os.path.join(d, 'Localizable.json')
        json.dump(table, open(tmp, 'w'), ensure_ascii=False)
        subprocess.run(['plutil', '-convert', 'binary1', '-o', os.path.join(d, 'Localizable.strings'), tmp], check=True)
        os.remove(tmp)
        langs.append(lang)
    print(' '.join(langs))

if __name__ == '__main__':
    cmd = sys.argv[1]
    if cmd == 'collect':
        collect(sys.argv[2], sys.argv[3], '--gaps' in sys.argv)
    elif cmd == 'check':
        sys.exit(check())
    elif cmd == 'build':
        build(sys.argv[2])
