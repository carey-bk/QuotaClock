#!/usr/bin/env python3
"""Turns the pictures of render-website.sh into the WebP files of the website, and keeps the figures of its interactive interfaces."""
import shutil, sys
from pathlib import Path
from PIL import Image

root = Path(__file__).resolve().parent.parent
raw, target = Path(sys.argv[1]), root/'site/assets/native'
# Name on the website → picture, greatest width in pixels, quality.
pictures = {
    'overview-light': ('light/1-overview', 1600, 84), 'saver': ('saver', 2000, 84),
    'menu-rest': ('menu-rest', 1040, 86), 'switch-asked': ('switch-asked', 1040, 86), 'widget-overview': ('widget-overview', 720, 88)}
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
if (raw/'demo.json').exists(): shutil.copyfile(raw/'demo.json', root/'site/demo/figures.json')
print(f'{total//1000} KB in {target}')
