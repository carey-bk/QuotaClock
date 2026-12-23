#!/usr/bin/env python3
"""Turns the pictures of render-website.sh into the WebP files of the website, and keeps the figures of its time axis."""
import json, shutil, sys
from pathlib import Path
from PIL import Image

root = Path(__file__).resolve().parent.parent
raw, target = Path(sys.argv[1]), root/'site/assets/native'
# Name on the website → picture, greatest width in pixels, quality.
pictures = {
    'overview-light': ('light/1-overview', 2000, 88), 'overview-dark': ('dark/1-overview-dark', 2000, 88),
    **{f'{name}-{look}': (f'{look}/2-source-{place}{end}', 2000, 88) for name, place in (('claude', 0), ('codex', 1), ('antigravity', 3)) for look, end in (('light', ''), ('dark', '-dark'))},
    **{name: (name, 1040, 88) for name in ('menu-rest', 'menu-open-1', 'menu-open-2', 'menu-open-3', 'menu-open-4', 'switch-rest', 'switch-pointed', 'switch-asked', 'switch-busy', 'switch-done')},
    **{name: (name, 720, 90) for name in ('widget-small', 'widget-medium', 'widget-large', 'widget-overview')},
    'saver': ('saver', 2268, 84), 'saver-portrait': ('saver-portrait', 1080, 84), 'icon-clock': ('icon-clock', 400, 90), 'icon-provider': ('icon-provider', 400, 90), 'icon-detailed': ('icon-detailed', 400, 90)}
total = 0
for language in ('en', 'zh-hans', 'zh-hant'):
    (target/language).mkdir(parents=True, exist_ok=True)
    for name, (source, width, quality) in pictures.items():
        file = raw/language/f'{source}.png'
        if not file.exists(): print(f'skipped {language}/{name}: no picture'); continue
        image = Image.open(file).convert('RGBA')
        if image.width > width: image = image.resize((width, round(image.height*width/image.width)), Image.LANCZOS)
        if image.getextrema()[3][0] == 255: image = image.convert('RGB')
        output = target/language/f'{name}.webp'
        image.save(output, quality=quality, method=6)
        total += output.stat().st_size
if (raw/'timeline.json').exists():
    figures = json.loads((raw/'timeline.json').read_text())
    (root/'site/timeline.json').write_text(json.dumps(figures, ensure_ascii=False, separators=(',', ':'))+'\n')
print(f'{total//1000} KB in {target}')
