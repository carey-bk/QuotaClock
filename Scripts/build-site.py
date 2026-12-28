#!/usr/bin/env python3
"""Dependency-free static build. Never infer a public release from a local app version."""
import argparse, hashlib, html, json, os, re, shutil
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / 'site'
parser = argparse.ArgumentParser()
parser.add_argument('--output', type=Path, default=ROOT / '_site')
parser.add_argument('--production', action='store_true')
args = parser.parse_args()
config = json.loads((SOURCE / 'config.json').read_text())
config['repository'] = os.environ.get('SITE_REPOSITORY') or config['repository']
config['site_url'] = os.environ.get('SITE_URL') or config['site_url']
config['release_url'] = os.environ.get('SITE_RELEASE_URL') or config['release_url']
repo = config['repository']
if repo and not re.fullmatch(r'[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+', repo):
    raise SystemExit('repository must be owner/name')
for key in ('site_url', 'release_url'):
    if config[key] and (urlparse(config[key]).scheme != 'https' or not urlparse(config[key]).netloc):
        raise SystemExit(f'{key} must be an absolute HTTPS URL')
if args.production and not all(config.get(key) for key in ('repository','site_url','release_url','release_version','architectures')):
    raise SystemExit('Production requires a verified repository, site_url, release_url, release_version and architectures in site/config.json.')
project = (ROOT / 'project.yml').read_text()
version = re.search(r'MARKETING_VERSION:\s*([\d.]+)', project)[1]
macos = re.search(r"MACOSX_DEPLOYMENT_TARGET:\s*['\"]?([\d.]+)", project)[1].removesuffix('.0')
esc = lambda text: html.escape(str(text), quote=True)
repository_url = f'https://github.com/{repo}' if repo else None
release_version = config['release_version'] or version
site_url = config['site_url'].rstrip('/')+'/' if config['site_url'] else None
release_url = config['release_url']
# Every published release carries SHA256SUMS next to the DMG (docs/UPDATES.md).
checksums_url = release_url.rsplit('/', 1)[0]+'/SHA256SUMS' if release_url else None
release_notes_url = f'{repository_url}/releases/tag/v{release_version}' if repository_url else None

# English is the source language at the site root; translations are generated into subdirectories.
LOCALES = [('en', '', 'en', 'en_US'), ('zh-CN', 'zh-hans/', 'zh-Hans', 'zh_CN'), ('zh-TW', 'zh-hant/', 'zh-Hant', 'zh_TW')]
# Every language has its own folder of real pictures of the app (Scripts/render-website.sh).
PICTURES = {'en': 'assets/native/en', 'zh-CN': 'assets/native/zh-hans', 'zh-TW': 'assets/native/zh-hant'}
LABELS = {'en': 'EN', 'zh-CN': '简体', 'zh-TW': '繁體'}

def mark(name):
    """A service's mark as part of the page, in the colour of the text around it."""
    source = (SOURCE/'assets'/f'{name}.svg').read_text()
    box, inner = re.search(r'viewBox="([^"]+)"', source)[1], re.search(r'<svg[^>]*>(.*)</svg>', source, re.S)[1]
    inner = re.sub(r'<title>.*?</title>|\s(?:fill|fill-rule|style)="[^"]*"', '', inner)
    return f'<svg viewBox="{box}" width="18" height="18" fill="currentColor" fill-rule="{"evenodd" if "evenodd" in source else "nonzero"}" aria-hidden="true">{" ".join(inner.split())}</svg>'

def action(label, url, style='', download=False):
    classes = f'button {style}'.strip()
    if url:
        return f'<a class="{classes}" href="{esc(url)}"{" data-download" if download else ""}{" data-glass=button" if download and style == "accent" else ""}>{label}</a>'
    return f'<button class="{classes}" data-release-info>{label}</button>'

def dialogs():
    if not release_url:
        return ('<dialog id="release-dialog" aria-labelledby="release-title"><button class="dialog-close" aria-label="Close release information">×</button>'
                '<img src="assets/app-icon.png" width="64" height="64" alt=""><h2 id="release-title">A little more time.</h2>'
                '<p>The public download is not available yet. Explore the QuotaClock demo while we get it ready.</p>'
                '<button class="button dialog-done">Back to the demo</button></dialog>')
    links = ''.join(f'<a href="{esc(url)}">{label} <span aria-hidden="true">↗</span></a>' for label, url in (('Release notes', release_notes_url), ('SHA-256 checksums', checksums_url)) if url)
    return f'''<dialog id="download-dialog" class="guide-dialog" aria-labelledby="download-dialog-title">
    <button class="dialog-close" aria-label="Close installation guide">×</button>
    <img src="assets/app-icon.png" width="64" height="64" alt="">
    <h2 id="download-dialog-title">Your download is on its way.</h2>
    <ol class="install-steps">
      <li><strong>Install the app</strong><span>Open the DMG and drag QuotaClock into Applications.</span></li>
      <li><strong>Connect your services</strong><span>Open QuotaClock and follow the setup guide.</span></li>
      <li><strong>Add the extras</strong><span>Add widgets with Edit Widgets on your desktop. Install the screen saver under Settings → Widgets and Screen Saver.</span></li>
    </ol>
    <p class="dialog-note">Developer ID signed and notarized by Apple.</p>
    <div class="dialog-links">{links}</div>
    <button class="button dialog-done">Done</button>
  </dialog>
  <dialog id="mac-dialog" class="guide-dialog" aria-labelledby="mac-dialog-title">
    <button class="dialog-close" aria-label="Close">×</button>
    <img src="assets/app-icon.png" width="64" height="64" alt="">
    <h2 id="mac-dialog-title">Made for the Mac.</h2>
    <p>QuotaClock runs on macOS {esc(macos)} or later. Send this page to your Mac and download it there.</p>
    <div class="actions"><button class="button accent" data-share-link>Copy link</button></div>
    <p class="dialog-status" role="status" aria-live="polite"></p>
    <a class="plain-link" href="{esc(release_url)}" data-download-anyway>Download the DMG anyway</a>
  </dialog>'''

parts = sorted((SOURCE/'sections').glob('*.html'))
sections = '\n'.join(part.read_text() for part in parts)
footer = '' if not repository_url else ''.join(f'<a href="{repository_url}{path}">{label}</a>' for label,path in [('GitHub',''),('Releases','/releases')])
# The replicas of the app: their parts make one script, with the made-up figures and the app's own words in front.
minified = lambda name: json.dumps(json.loads((SOURCE/'demo'/name).read_text()), ensure_ascii=False, separators=(',', ':'))
demo = "'use strict';\n(() => {\nconst figures="+minified('figures.json')+',words='+minified('words.json')+';\n'+'\n'.join((SOURCE/'demo'/f'{name}.js').read_text() for name in ('core', 'cards', 'timeline', 'window', 'panel', 'saver', 'parade'))+'})();\n'
specs = [f'macOS {esc(macos)}+', esc(config['architectures'] or ''), f'v{esc(release_version)}', esc(config.get('release_size') or '')]
values = {
 'SECTIONS': sections, 'MIN_MACOS': macos,
 'FONT_HASH':hashlib.sha256((SOURCE/'fonts.css').read_bytes()).hexdigest()[:10],
 'CSS_HASH':hashlib.sha256((SOURCE/'styles.css').read_bytes()).hexdigest()[:10],
 'LOCALE_HASH':hashlib.sha256((SOURCE/'locales.json').read_bytes()).hexdigest()[:10],
 'I18N_HASH':hashlib.sha256((SOURCE/'i18n.js').read_bytes()).hexdigest()[:10],
 'JS_HASH':hashlib.sha256((SOURCE/'app.js').read_bytes()).hexdigest()[:10],
 'GLASS_HASH':hashlib.sha256((SOURCE/'glass.js').read_bytes()).hexdigest()[:10],
 'DEMO_HASH':hashlib.sha256(demo.encode()).hexdigest()[:10],
 'DEMO_CSS_HASH':hashlib.sha256((SOURCE/'demo'/'demo.css').read_bytes()).hexdigest()[:10],
 'VERSION': esc(release_version),
 'ARCHITECTURES': esc(config['architectures'] or ''),
 'RELEASE_SPECS': ' <span>·</span> '.join(item for item in specs if item),
 'RELEASE_NOTES_URL': esc(release_notes_url or '#download'),
 'DOWNLOAD_CTA': action('Download for macOS',release_url,'accent',True),
 'DOWNLOAD_NAV': action('Download',release_url,'small',True),
 'GITHUB_CTA': action('GitHub',repository_url,'secondary'),
 'GITHUB_NAV': f'<a href="{repository_url}">GitHub</a>' if repository_url else '<button class="plain-link" data-release-info>GitHub</button>',
 'FOOTER_LINKS':footer,
 'DIALOGS': dialogs(),
 'REPOSITORY_URL': esc(repository_url or '#open-source'),
 'REPOSITORY':esc(repo or ''),
 **{'MARK_'+name.upper().replace('-','_'): mark(name) for name in ('codex','claude','antigravity','grok-build')},
 'BASE_PATH':esc((urlparse(site_url).path if site_url else '/')),
 'OG_META': (f'<meta property="og:image" content="{esc(site_url)}assets/og-image.png"><meta property="og:image:width" content="1200"><meta property="og:image:height" content="630"><meta property="og:image:alt" content="The QuotaClock screen saver with sample accounts"><meta name="twitter:card" content="summary_large_image">' if site_url else ''),
}

def render(text, table=values, strict=True):
    for _ in range(3):
        text=re.sub(r'@@([A-Z0-9_]+)@@',lambda m:table.get(m[1],m[0]),text)
    if strict and re.search(r'@@[A-Z0-9_]+@@',text): raise SystemExit('Unresolved template token: '+re.search(r'@@[A-Z0-9_]+@@',text)[0])
    return text

# Translation mirrors i18n.js: whole text nodes and selected attributes, exact or {placeholder} matches.
catalog = json.loads((SOURCE/'locales.json').read_text())
normalize = lambda value: re.sub(r'\s+', ' ', value.strip())
exact = {normalize(row['en']): row for row in catalog if '{' not in row['en']}
patterns = []
for row in catalog:
    if '{' not in row['en']: continue
    names = re.findall(r'\{(\w+)\}', row['en'])
    source = ''.join('(.+?)' if re.fullmatch(r'\{\w+\}', part) else re.escape(part) for part in re.split(r'(\{\w+\})', normalize(row['en'])))
    patterns.append((re.compile('^'+source+'$'), names, row))

def translate(value, language):
    if language == 'en': return value
    key = normalize(value)
    if key in exact: return exact[key][language]
    for regex, names, row in patterns:
        match = regex.match(key)
        if match: return re.sub(r'\{(\w+)\}', lambda m: match[names.index(m[1])+1], row[language])
    return value

LOCAL_PAGES = {'', './', 'index.html', 'privacy.html'}
def rebase(url, prefix):
    if not prefix or re.match(r'(#|[a-z][a-z0-9+.-]*:|/)', url, re.I): return url
    return url if re.split(r'[?#]', url)[0] in LOCAL_PAGES else prefix+url

def localize_tag(tag, language, prefix):
    tag = re.sub(r'(\s)(alt|aria-label|title|placeholder)="([^"]*)"', lambda m: f'{m[1]}{m[2]}="{esc(translate(html.unescape(m[3]), language))}"', tag)
    if tag.startswith('<meta') and re.search(r'(name="description"|property="og:(title|description|image:alt)")', tag):
        tag = re.sub(r'(\scontent)="([^"]*)"', lambda m: f'{m[1]}="{esc(translate(html.unescape(m[2]), language))}"', tag)
    if prefix:
        tag = re.sub(r'(\s(?:href|src|poster))="([^"]*)"', lambda m: f'{m[1]}="{rebase(m[2], prefix)}"', tag)
        tag = re.sub(r'(\ssrcset)="([^"]*)"', lambda m: m[1]+'="'+', '.join(rebase(item.strip(), prefix) for item in m[2].split(','))+'"', tag)
    return tag

def localize(text, language, prefix):
    out, skip = [], None
    for part in re.split(r'(<!--.*?-->|<[^>]+>)', text, flags=re.S):
        if not part: continue
        if part.startswith('<'):
            if skip:
                if re.match(rf'</{skip}\s*>', part, re.I): skip = None
                out.append(part); continue
            name = re.match(r'<([a-zA-Z][\w-]*)', part)
            if name and name[1].lower() in ('script', 'style'): skip = name[1].lower()
            out.append(localize_tag(part, language, prefix) if name else part)
        elif skip or not part.strip():
            out.append(part)
        else:
            source = html.unescape(part); result = translate(source, language)
            if result == source: out.append(part)
            else:
                lead, trail = part[:len(part)-len(part.lstrip())], part[len(part.rstrip()):]
                out.append(lead+html.escape(result, quote=False)+trail)
    return ''.join(out)

def page_url(prefix, page):
    return site_url+prefix+('' if page == 'index.html' else page)

def language_head(language, prefix, page):
    if not site_url: return '<meta name="robots" content="noindex,nofollow">'
    url = page_url(prefix, page)
    head = f'<link rel="canonical" href="{esc(url)}"><meta property="og:url" content="{esc(url)}">'
    head += ''.join(f'<link rel="alternate" hreflang="{tag}" href="{esc(page_url(sub, page))}">' for _, sub, tag, _ in LOCALES)
    head += f'<link rel="alternate" hreflang="x-default" href="{esc(page_url("", page))}">'
    head += ''.join(f'<meta property="og:locale{"" if code == language else ":alternate"}" content="{og}">' for code, _, _, og in LOCALES)
    if page == 'index.html':
        data = {'@context':'https://schema.org','@type':'SoftwareApplication','name':'QuotaClock','url':url,
                'description':translate('See what is left of Codex, Claude, Antigravity and more, and when it resets: on your screen saver, in your menu bar and in widgets. A free, open source macOS app.', language),
                'applicationCategory':'UtilitiesApplication','operatingSystem':f'macOS {macos} or later','softwareVersion':release_version,
                'downloadUrl':release_url,'fileSize':config.get('release_size') or None,'image':site_url+'assets/og-image.png','inLanguage':[tag for code, _, tag, _ in LOCALES if code == language][0],
                'offers':{'@type':'Offer','price':'0','priceCurrency':'USD'}}
        head += '<script type="application/ld+json">'+json.dumps({k:v for k,v in data.items() if v},ensure_ascii=False).replace('</','<\\/')+'</script>'
    if language == 'en':
        # First visit only: follow the browser's Chinese preference; an explicit choice from the switcher always wins.
        head += ("<script>(function(){var s;try{s=localStorage.getItem('quotaclock-language')}catch(e){}"
                 "var l=s||(navigator.languages&&navigator.languages[0])||navigator.language||'';"
                 "var t=/^zh-(tw|hk|mo|hant)/i.test(l)?'zh-hant/':/^zh/i.test(l)?'zh-hans/':'';"
                 f"if(t)location.replace(t+'{'' if page == 'index.html' else page}'+location.search+location.hash)}})();</script>")
    return head

def language_switch(language, prefix, page):
    up = '../' if prefix else ''
    links = []
    for code, sub, tag, _ in LOCALES:
        href = (up+sub+('' if page == 'index.html' else page)) or './'
        current = ' aria-current="true"' if code == language else ''
        links.append(f'<a href="{href}" hreflang="{tag}" lang="{code}" data-language="{code}"{current}>{LABELS[code]}</a>')
    return '<div class="language-switch" data-language-control role="group" aria-label="Language / 语言 / 語言">'+'<span aria-hidden="true">/</span>'.join(links)+'</div>'

def build_page(source_text, page):
    common = render(source_text, strict=False)
    for language, prefix, _, _ in LOCALES:
        text = localize(common, language, '../' if prefix else '')
        text = text.replace('<html lang="en">', f'<html lang="{language}" data-locale="{language}" data-root="{"../" if prefix else ""}">', 1)
        text = render(text, {'NATIVE': PICTURES[language], 'LANGUAGE_HEAD': language_head(language, prefix, page), 'LANGUAGE_SWITCH': language_switch(language, prefix, page)})
        target = args.output/prefix/page
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(text)

args.output.mkdir(parents=True,exist_ok=True)
for name in ('styles.css','fonts.css','app.js','i18n.js','glass.js'):
    shutil.copyfile(SOURCE/name,args.output/name)
(args.output/'demo.js').write_text(demo)
shutil.copyfile(SOURCE/'demo'/'demo.css',args.output/'demo.css')
# Safari looks for this one at the root of the host, too.
shutil.copyfile(SOURCE/'apple-touch-icon.png',args.output/'apple-touch-icon.png')
# The iPhone app asks for this one, to learn what it must no longer read by itself. See docs/IPHONE.md.
shutil.copyfile(SOURCE/'iphone.json',args.output/'iphone.json')
shutil.copyfile(SOURCE/'glass'/'licenses.txt',args.output/'glass-licenses.txt')
(args.output/'locales.js').write_text('window.QuotaClockLocales='+json.dumps(catalog,ensure_ascii=False)+';\n')
shutil.copytree(SOURCE/'assets',args.output/'assets',dirs_exist_ok=True)
build_page((SOURCE/'template.html').read_text(), 'index.html')
build_page((SOURCE/'privacy.html').read_text(), 'privacy.html')
for page in ('404','og'):
    source=SOURCE/f'{page}.html'
    if source.exists(): (args.output/f'{page}.html').write_text(render(source.read_text(), {**values, 'NATIVE': PICTURES['en']}))
(args.output/'.nojekyll').touch()
if site_url:
    (args.output/'robots.txt').write_text(f'User-agent: *\nAllow: /\nSitemap: {site_url}sitemap.xml\n')
    entries = ''
    for page in ('index.html', 'privacy.html'):
        alternates = ''.join(f'<xhtml:link rel="alternate" hreflang="{tag}" href="{esc(page_url(sub, page))}"/>' for _, sub, tag, _ in LOCALES)
        entries += ''.join(f'<url><loc>{esc(page_url(sub, page))}</loc>{alternates}</url>' for _, sub, _, _ in LOCALES)
    (args.output/'sitemap.xml').write_text(f'<?xml version="1.0" encoding="UTF-8"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xhtml="http://www.w3.org/1999/xhtml">{entries}</urlset>')
print(f'Built {args.output}: {len(parts)} section files, {len(LOCALES)} languages, app {version}, macOS {macos}+.')
