#!/usr/bin/env python3
"""Строит values*/strings.xml для Android из русской таблицы, каталога iOS (Shared/Localizable.xcstrings) и ручных переводов.
Запуск из папки android: python3 tools/gen_strings.py"""
import json, re, sys, os
sys.path.insert(0, os.path.dirname(__file__))
from ru import RU, PLURALS_RU
from manual import M, SAME, PLURALS

LANGS = ["en", "es", "fr", "kk", "uk", "ro"]
cat = json.load(open(os.path.join(os.path.dirname(__file__), "../../Shared/Localizable.xcstrings")))["strings"]

def ios_key(v): return re.sub(r"%\d\$s", "%@", re.sub(r"%\d\$d", "%lld", v)).replace("%%", "%")

def from_ios(text, ru):
    """Перевод iOS → плейсхолдеры Android в том же порядке, что у русской строки."""
    order = re.findall(r"%(\d)\$([sd])", ru)
    i = iter(order)
    def rep(m):
        n, t = next(i)
        return f"%{n}${t}"
    out = re.sub(r"%(?:\d\$)?(?:@|lld|d)", rep, text)
    return out.replace("%", "%%").replace("%%1$", "%1$").replace("%%2$", "%2$").replace("%%3$", "%3$") if "%%" in ru else out

def esc(s):
    s = s.replace("\n", "\\n").replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("'", "\\'").replace('"', '\\"')
    if s.startswith(" "): s = '"' + s.replace('\\"', '"') + '"'
    return s

def write(folder, table, plurals):
    os.makedirs(folder, exist_ok=True)
    lines = ['<?xml version="1.0" encoding="utf-8"?>', "<resources>"]
    for k in sorted(table):
        attr = ' translatable="false"' if k in SAME else ""
        if folder.endswith("values") or k not in SAME:
            lines.append(f'    <string name="{k}"{attr}>{esc(table[k])}</string>')
    for k, forms in plurals.items():
        lines.append(f'    <plurals name="{k}">')
        for q, v in forms.items(): lines.append(f'        <item quantity="{q}">{esc(v)}</item>')
        lines.append("    </plurals>")
    lines.append("</resources>")
    open(os.path.join(folder, "strings.xml"), "w").write("\n".join(lines) + "\n")

res = os.path.join(os.path.dirname(__file__), "../app/src/main/res")
write(os.path.join(res, "values"), RU, PLURALS_RU)
missing = []
for li, lang in enumerate(LANGS):
    t = {}
    for k, ru in RU.items():
        if k in SAME: continue
        if k in M: t[k] = M[k][li]; continue
        e = cat.get(ios_key(ru), {}).get("localizations", {}).get(lang, {}).get("stringUnit", {}).get("value")
        if e is None: missing.append((lang, k)); continue
        t[k] = from_ios(e, ru)
    write(os.path.join(res, f"values-{lang}"), t, {k: v[lang] for k, v in PLURALS.items()})
if missing:
    print("missing:", missing); sys.exit(1)
print("ok", len(RU), "strings ×", len(LANGS) + 1, "languages")
