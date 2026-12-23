#!/usr/bin/env python3
"""Validate the deployable artifact: links, accessibility basics, metadata, languages, privacy and budget."""
import argparse, json, os, re
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import urlparse, unquote

root=Path(__file__).resolve().parent.parent
parser=argparse.ArgumentParser()
parser.add_argument('--directory',type=Path,default=root/'_site')
args=parser.parse_args()
errors=[]
catalog=json.loads((root/'site/locales.json').read_text())
seen=set()
for row in catalog:
    if set(row) != {'en','zh-CN','zh-TW'} or not all(isinstance(v,str) and v.strip() for v in row.values()):
        errors.append('Locale entries must contain nonempty en, zh-CN, and zh-TW strings'); continue
    if row['en'] in seen: errors.append('Duplicate locale source: '+row['en'])
    seen.add(row['en'])
    for language in ('zh-CN', 'zh-TW'):
        if sorted(re.findall(r'\{\w+\}',row['en'])) != sorted(re.findall(r'\{\w+\}',row[language])):
            errors.append('Locale interpolation mismatch: '+language+': '+row['en'])
VOID={'area','base','br','col','embed','hr','img','input','link','meta','source','track','wbr'}
class Page(HTMLParser):
    def __init__(self,text):
        super().__init__(convert_charrefs=True)
        self.ids=[];self.links=[];self.images=[];self.headings=[];self.meta={};self.text=[];self.canonical=None;self.base=None
        self.alternates={};self.lang=None;self.jsonld=[];self.visible=[];self.stack=[];self.skip=0
        self.feed(text)
    def handle_starttag(self,tag,attrs):
        a=dict(attrs)
        if 'id' in a:self.ids.append(a['id'])
        if tag in ('a','script','link','img','source','video'):
            for key in ('href','src','poster'):
                if a.get(key):self.links.append(a[key])
            if a.get('srcset'):self.links += [item.split()[0] for item in a['srcset'].split(',')]
        if tag=='img':self.images.append(a)
        if tag in ('h1','h2','h3'):self.headings.append(tag)
        if tag=='html':self.lang=a.get('lang')
        if tag=='meta':self.meta[a.get('name',a.get('property',''))]=a.get('content')
        if tag=='link' and a.get('rel')=='canonical':self.canonical=a.get('href')
        if tag=='link' and a.get('rel')=='alternate' and a.get('hreflang'):self.alternates[a['hreflang']]=a.get('href')
        if tag=='base':self.base=a.get('href')
        if tag not in VOID:
            hidden=tag in ('script','style') or 'data-language-control' in a
            self.stack.append(hidden);self.skip+=hidden
            self.current_jsonld=tag=='script' and a.get('type')=='application/ld+json'
        if tag in ('img',) and a.get('alt'):self.visible.append(a['alt'])
        if a.get('aria-label') and not self.skip:self.visible.append(a['aria-label'])
    def handle_endtag(self,tag):
        if tag not in VOID and self.stack:self.skip-=self.stack.pop()
    def handle_data(self,text):
        self.text.append(text)
        if getattr(self,'current_jsonld',False) and text.strip():self.jsonld.append(text)
        if not self.skip and text.strip():self.visible.append(text)

pages={p.relative_to(args.directory).as_posix():Page(p.read_text()) for p in args.directory.rglob('*.html')}
for name,page in pages.items():
    text=(args.directory/name).read_text()
    folder=(args.directory/name).parent
    if re.search(r'@@[A-Z_]+@@',text):errors.append(f'{name}: unresolved template')
    if len(page.ids)!=len(set(page.ids)):errors.append(f'{name}: duplicate IDs')
    if page.headings.count('h1')!=1:errors.append(f'{name}: requires one h1')
    if any('alt' not in img for img in page.images):errors.append(f'{name}: missing image alt')
    if re.search(r'\b(?:Carey|Alice|Hanz)\b',' '.join(page.visible),re.I):errors.append(f'{name}: personal name in public text')
    for raw in page.links:
        url=urlparse(raw)
        if url.scheme or url.netloc:continue
        path=unquote(url.path)
        if path.startswith('/'):
            errors.append(f'{name}: root-relative resource {raw}');continue
        # The 404 page's <base> always names the site root.
        base=args.directory if page.base else folder
        target=(base/(path or Path(name).name)).resolve()
        if target.is_dir():target=target/'index.html'
        if not target.exists() or args.directory.resolve() not in target.parents:errors.append(f'{name}: missing {raw}');continue
        if url.fragment:
            destination=pages.get(target.relative_to(args.directory.resolve()).as_posix())
            if destination and url.fragment not in destination.ids:errors.append(f'{name}: missing anchor {raw}')
config=json.loads((root/'site/config.json').read_text())
site_url=(os.environ.get('SITE_URL') or config['site_url']).rstrip('/')+'/'
release_url=os.environ.get('SITE_RELEASE_URL') or config['release_url']
languages={'':('en','en'),'zh-hans/':('zh-CN','zh-Hans'),'zh-hant/':('zh-TW','zh-Hant')}
# Lowercase English words left in a translated page usually mean a string is missing from locales.json.
allowed_english={'saver','macos','http','https'}
for prefix,(code,tag) in languages.items():
    for page_name in ('index.html','privacy.html'):
        name=prefix+page_name
        page=pages.get(name)
        if not page:errors.append(f'Missing {name}');continue
        expected=site_url+prefix+('' if page_name=='index.html' else page_name)
        if page.canonical!=expected:errors.append(f'{name}: canonical URL mismatch')
        if page.lang!=code:errors.append(f'{name}: html lang must be {code}')
        if set(page.alternates)!={'en','zh-Hans','zh-Hant','x-default'}:errors.append(f'{name}: incomplete hreflang alternates')
        if code!='en':
            leftovers={word for text in page.visible for word in re.findall(r'(?<![\w.@/-])[a-z]{3,}(?![\w-])',text) if word not in allowed_english}
            if leftovers:errors.append(f'{name}: untranslated text {sorted(leftovers)[:12]}')
    index=pages.get(prefix+'index.html')
    if not index: continue
    for key in ('description','og:title','og:description','og:image','og:image:alt','twitter:card'):
        if not index.meta.get(key):errors.append(f'{prefix}index.html: missing {key}')
    try:
        data=json.loads(index.jsonld[0])
        if data.get('@type')!='SoftwareApplication' or data.get('url')!=site_url+prefix:errors.append(f'{prefix}index.html: invalid structured data')
    except (IndexError,ValueError):errors.append(f'{prefix}index.html: missing structured data')
    expected=['overview','timeline','sources','menu-bar','widgets','screen-saver','switching','accounts','providers','native','open-source','faq','download']
    positions=[index.ids.index(i) if i in index.ids else -1 for i in expected]
    if -1 in positions or positions!=sorted(positions):errors.append(f'{prefix}index.html: section order incorrect')
    if release_url not in index.links:errors.append(f'{prefix}index.html: missing verified download')
if pages['404.html'].base!=urlparse(site_url).path:errors.append('404 base path mismatch')
for file in ('robots.txt','sitemap.xml','.nojekyll','assets/og-image.png'):
    if not (args.directory/file).exists():errors.append(f'Missing {file}')
budgets=[('app.js',14000),('timeline.js',36000),('i18n.js',7000),('locales.js',66000),('styles.css',30000),('fonts.css',3000),('index.html',44000),('zh-hans/index.html',44000),('zh-hant/index.html',44000),('assets/macbook-1200.webp',30000),('assets/macbook-2400.webp',80000),('assets/og-image.png',400000)]
for name,budget in budgets:
    path=args.directory/name
    if not path.exists():errors.append(f'Missing {name}');continue
    if path.stat().st_size>budget:errors.append(f'{name}: exceeds {budget} byte budget ({path.stat().st_size})')
# Every language needs the whole set of pictures; JavaScript opens some of them, outside HTML links.
native_names=['overview-light','overview-dark','source-codex','source-claude','menu-rest']+[f'menu-open-{row}' for row in range(1,5)]
native_names+=['switch-'+state for state in ('rest','pointed','asked','busy','done')]+['widget-'+size for size in ('small','medium','large','overview')]
native_names+=['saver']+['icon-'+style for style in ('clock','provider','detailed')]
native_bytes={}
for language in ('en','zh-hans','zh-hant'):
    folder=args.directory/'assets/native'/language
    found={path.stem for path in folder.glob('*.webp')}
    if found!=set(native_names):errors.append(f'{language}: pictures missing {sorted(set(native_names)-found)}, unknown {sorted(found-set(native_names))}')
    for path in folder.glob('*'):
        data=path.read_bytes();native_bytes[language]=native_bytes.get(language,0)+len(data)
        if data[:4]!=b'RIFF' or data[8:12]!=b'WEBP':errors.append(f'Invalid native WebP {language}/{path.name}')
    if native_bytes.get(language,0)>1350000:errors.append(f'{language}: pictures exceed 1350000 byte budget ({native_bytes[language]})')
font_names={'source-han-serif-semibold.woff2','source-han-sans-regular.woff2'}
for name in font_names:
    font=args.directory/'assets/fonts'/name
    if not font.exists() or font.stat().st_size>150000:errors.append(f'Missing or oversized font {name}')
for path in args.directory.rglob('*'):
    if path.suffix=='.woff2' and (path.name not in font_names or path.parent!=args.directory/'assets/fonts'):errors.append(f'Unexpected font {path.name}')
    if path.suffix.lower() in {'.woff','.ttf','.otf','.dmg','.env','.mov','.mp4'}:errors.append(f'Unexpected public artifact {path.name}')
if errors:raise SystemExit('\n'.join(errors))
print(f'PASS: {len(pages)} HTML pages in {len(languages)} languages; local links/anchors; semantic headings; metadata; hreflang; structured data; demo-name privacy; base path; static assets and transfer budgets.')
print(json.dumps({name:(args.directory/name).stat().st_size for name in ('index.html','zh-hans/index.html','zh-hant/index.html','styles.css','app.js','timeline.js','locales.js','assets/og-image.png')}|{'pictures '+key:value for key,value in native_bytes.items()}))
