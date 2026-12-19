#!/usr/bin/env python3
"""Sign an app-only Sparkle ZIP and emit the GitHub Release appcast. Does not publish."""
import argparse
from email.utils import formatdate
from pathlib import Path
import plistlib
import re
import subprocess
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parent.parent
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--app', type=Path, default=ROOT/'build.noindex/Build/Products/Release/QuotaClock.app')
parser.add_argument('--output', type=Path, required=True)
parser.add_argument('--description', default='QuotaClock update. Screen saver updates are available from About.')
args = parser.parse_args()
info = plistlib.loads((args.app/'Contents/Info.plist').read_bytes())
version, build = info['CFBundleShortVersionString'], info['CFBundleVersion']
if not re.fullmatch(r'\d+\.\d+\.\d+', version) or not str(build).isdigit():
    raise SystemExit('Expected a stable version and numeric build')
project = (ROOT/'project.yml').read_text()
for key, actual in [('MARKETING_VERSION', version), ('CURRENT_PROJECT_VERSION', str(build))]:
    expected = re.search(r'^    '+key+r':\s*(\S+)\s*$', project, re.M)
    if not expected or expected.group(1) != actual:
        raise SystemExit(f'{key} differs from project.yml; rebuild before packaging')
subprocess.run(['codesign', '--verify', '--deep', '--strict', str(args.app)], check=True)
args.output.mkdir(parents=True, exist_ok=True)
archive = args.output/f'QuotaClock-{version}-{build}.zip'
if archive.exists():
    raise SystemExit(f'Refusing to overwrite {archive}')
subprocess.run(['ditto', '-c', '-k', '--sequesterRsrc', '--keepParent', str(args.app), str(archive)], check=True)
signer = ROOT/'build.noindex/sparkle-tools/bin/sign_update'
signature = subprocess.check_output([str(signer), '--account', 'com.quotaclock.app', str(archive)], text=True).strip()
# Parse only the documented XML attributes from Sparkle's output.
enclosure = ET.fromstring('<enclosure xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle" '+signature+'/>')
namespace = 'http://www.andymatuschak.org/xml-namespaces/sparkle'
ed_signature = enclosure.get('{'+namespace+'}edSignature')
if not ed_signature:
    raise SystemExit('Missing Sparkle signature')
if int(enclosure.get('length') or -1) != archive.stat().st_size:
    raise SystemExit('Archive byte length does not match Sparkle signature output')
public_key = subprocess.check_output([str(signer.parent/'generate_keys'), '--account', 'com.quotaclock.app', '-p'], text=True).strip()
if public_key != info['SUPublicEDKey']:
    raise SystemExit('Signing key does not match the shipped app')
subprocess.run([str(signer), '--account', 'com.quotaclock.app', '--verify', str(archive), ed_signature], check=True)
ET.register_namespace('sparkle', namespace)
rss = ET.Element('rss', {'version':'2.0'})
channel = ET.SubElement(rss, 'channel')
ET.SubElement(channel, 'title').text = 'QuotaClock Updates'
item = ET.SubElement(channel, 'item')
ET.SubElement(item, 'title').text = f'QuotaClock {version}'
ET.SubElement(item, 'pubDate').text = formatdate(usegmt=True)
for key, value in [('version', str(build)), ('shortVersionString', version), ('minimumSystemVersion', '14.0')]:
    ET.SubElement(item, '{'+namespace+'}'+key).text = value
ET.SubElement(item, 'description').text = args.description
enclosure.set('url', f'https://github.com/carey-bk/QuotaClock/releases/download/v{version}/{archive.name}')
enclosure.set('type', 'application/octet-stream')
item.append(enclosure)
ET.indent(rss)
ET.ElementTree(rss).write(args.output/'appcast.xml', encoding='utf-8', xml_declaration=True)
print(archive)
print(args.output/'appcast.xml')
