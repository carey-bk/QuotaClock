#!/usr/bin/env python3
"""Takes the words that the replicas on the website use from the app's own tables, so both say the same.
Run it after changing site/demo/*.js or the app's wording. It writes site/demo/words.json: English → [Simplified, Traditional]."""
import json, re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
text = (ROOT/'Sources/Shared/AppText.swift').read_text()

def table(name):
    start = text.index(f'private static let {name}: [String:String] = ['); body = text[start:text.index('\n    ]', start)]
    return {json.loads(f'"{key}"'): json.loads(f'"{value}"') for key, value in re.findall(r'^\s+"((?:[^"\\]|\\.)*)": "((?:[^"\\]|\\.)*)",?$', body, re.M)}

simplified, traditional = table('chinese'), table('traditionalChinese')
code = '\n'.join(path.read_text() for path in sorted((ROOT/'site/demo').glob('*.js')))
# Whatever stands in quotes in the code and in the app's tables is one of its words.
site = {row['en'] for row in json.loads((ROOT/'site/locales.json').read_text())}
missing = sorted(key for key in re.findall(r"\bt\('([^']+)'", code) if key not in simplified and key not in site)
words = {key: [simplified[key], traditional.get(key, simplified[key])] for key in sorted(simplified) if f"'{key}'" in code or f'"{key}"' in code}
# The app shows this one in English only, as the service itself names it.
words['TOTAL LIMIT'] = ['TOTAL LIMIT', 'TOTAL LIMIT']
(ROOT/'site/demo/words.json').write_text(json.dumps(words, ensure_ascii=False, indent=1)+'\n')
print(f'{len(words)} words of the app.', 'Not in locales.json either: '+', '.join(missing) if missing else 'Nothing is missing.')
