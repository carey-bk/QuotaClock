"""Takes the marks of the data engine's services from its sources (MIT) into the asset catalog, square and in black.
Usage: import-service-icons.py [folder of CodexBar's sources]. Services that have a mark of their own in the catalog are left out."""
from pathlib import Path
import json, re, shutil, sys
root = Path(__file__).resolve().parent.parent
source = Path(sys.argv[1] if len(sys.argv) > 1 else root/'build.noindex/CodexBar-upstream')/'Sources/CodexBar/Resources'
target = root/'Assets/QuotaClock.xcassets/Services'
catalog = (root/'Sources/QuotaCore/ProviderEngineCatalog.swift').read_text()
ids = re.findall(r'\.init\(id: "([^"]+)", name:', catalog)
own = set(re.findall(r'"([a-z0-9]+)": "(?:Provider|Service-)', (root/'Sources/QuotaCore/ProductModels.swift').read_text()))
info = {"author": "xcode", "version": 1}
if target.exists(): shutil.rmtree(target)
target.mkdir(parents=True)
(target/'Contents.json').write_text(json.dumps({"info": info}))
missing = []
for name in sorted(set(ids) - own):
    file = source/f'ProviderIcon-{name}.svg'
    if not file.exists(): missing.append(name); continue
    svg = file.read_text()
    x, y, width, height = map(float, re.split(r'[ ,]+', re.search(r'viewBox="([^"]+)"', svg).group(1).strip()))
    side = max(width, height)
    box = ' '.join(f'{value:g}' for value in (x - (side - width) / 2, y - (side - height) / 2, side, side))
    head = re.search(r'<svg[^>]*>', svg).group(0)
    square = re.sub(r'\s(?:width|height)="[^"]*"', '', re.sub(r'viewBox="[^"]+"', f'viewBox="{box}"', head)).replace('<svg', '<svg width="24" height="24"', 1)
    svg = svg.replace(head, square, 1)
    # Only the shape counts. A mark that is all white would be invisible wherever it is not tinted.
    colours = {value.lower() for value in re.findall(r'(?:fill|stroke)="([^"]+)"', svg)} - {'none', 'currentcolor'}
    if colours <= {'white', '#fff', '#ffffff'}: svg = re.sub(r'(fill|stroke)="(?:white|#fff|#ffffff)"', r'\1="#000"', svg, flags=re.I)
    folder = target/f'Service-{name}.imageset'; folder.mkdir()
    (folder/f'Service-{name}.svg').write_text(svg)
    (folder/'Contents.json').write_text(json.dumps({"images": [{"filename": f"Service-{name}.svg", "idiom": "universal"}], "info": info, "properties": {"preserves-vector-representation": True}}))
print(f'{len(ids)} services, {len(list(target.glob("*.imageset")))} marks imported, {len(own & set(ids))} with one of the catalog', *(['missing:', *missing] if missing else []))
