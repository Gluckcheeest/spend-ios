#!/usr/bin/env python3
"""Проверка переводов: в каждом языке те же плейсхолдеры, в том же порядке (или с позициями %1$@)."""
import json, re, sys

spec = re.compile(r'%(?:(\d+)\$)?(lld|ld|d|@|f|\.\d+f)')

def seq(s):
    return [(m.group(1), m.group(2)) for m in spec.finditer(s.replace('%%', ''))]

errors = 0
for path in sys.argv[1:]:
    data = json.load(open(path, encoding='utf-8'))
    for key, entry in data['strings'].items():
        kt = [t for _, t in seq(key)]
        for lang, loc in entry.get('localizations', {}).items():
            unit = loc.get('stringUnit')
            if not unit:
                continue
            ts = seq(unit['value'])
            if any(p for p, _ in ts):
                ok = all(p and 0 < int(p) <= len(kt) and kt[int(p) - 1] == t for p, t in ts) and len(ts) == len(kt)
            else:
                ok = [t for _, t in ts] == kt
            if not ok:
                errors += 1
                print(f'{path}: [{lang}] {key!r} -> {unit["value"]!r}')
            if '${' in key and sorted(re.findall(r'\$\{\w+\}', key)) != sorted(re.findall(r'\$\{\w+\}', unit['value'])):
                errors += 1
                print(f'{path}: [{lang}] variables differ in {key!r}')
print(f'checked, errors: {errors}')
sys.exit(1 if errors else 0)
