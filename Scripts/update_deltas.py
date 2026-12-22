"""Small updates between releases: only what changed since an earlier version is downloaded. Used by package-update.py and check-updater-feed.py."""
from pathlib import Path
import plistlib
import re
import subprocess
import tempfile
import xml.etree.ElementTree as ET

NAMESPACE = 'http://www.andymatuschak.org/xml-namespaces/sparkle'
TOOLS = Path(__file__).resolve().parent.parent/'build.noindex/sparkle-tools/bin'


def earlier(folder, build, most):
    """The latest archives of earlier builds below a folder, newest first."""
    found = {}
    for path in Path(folder).glob('release-*/QuotaClock-*-*.zip'):
        match = re.fullmatch(r'QuotaClock-\d+\.\d+\.\d+-(\d+)\.zip', path.name)
        if match and int(match[1]) < int(build):
            found.setdefault(int(match[1]), path)
    return [found[number] for number in sorted(found, reverse=True)[:most]]


def signature(archive, signer):
    """What Sparkle needs to trust a file, as attributes of an enclosure. `signer` is the start of the sign_update command."""
    output = subprocess.check_output([*map(str, signer), str(archive)], text=True).strip()
    enclosure = ET.fromstring(f'<enclosure xmlns:sparkle="{NAMESPACE}" {output}/>')
    if not enclosure.get('{'+NAMESPACE+'}edSignature'):
        raise SystemExit('Missing Sparkle signature')
    if int(enclosure.get('length') or -1) != Path(archive).stat().st_size:
        raise SystemExit('Archive byte length does not match Sparkle signature output')
    enclosure.set('type', 'application/octet-stream')
    return enclosure


def same(one, other):
    return subprocess.run(['diff', '-rq', '--no-dereference', str(one), str(other)], capture_output=True).returncode == 0


def create(app, archive, previous, output, signer, address):
    """Writes the difference between an earlier archive and this one, applies it as a trial and returns its enclosure.
    None when it saves too little to be worth it."""
    app_name = Path(app).name
    with tempfile.TemporaryDirectory(prefix='quotaclock-delta-') as temporary:
        old, new, trial = (Path(temporary)/name for name in ('old', 'new', 'trial'))
        # From the archives rather than the build folder, as those are what people have installed.
        for source, target in ((previous, old), (archive, new)):
            subprocess.run(['ditto', '-x', '-k', str(source), str(target)], check=True)
        builds = [str(plistlib.loads((folder/app_name/'Contents/Info.plist').read_bytes())['CFBundleVersion']) for folder in (old, new)]
        delta = Path(output)/f'{Path(app_name).stem}-{builds[1]}-from-{builds[0]}.delta'
        if delta.exists():
            raise SystemExit(f'Refusing to overwrite {delta}')
        subprocess.run([str(TOOLS/'BinaryDelta'), 'create', str(old/app_name), str(new/app_name), str(delta)], check=True, stdout=subprocess.DEVNULL)
        trial.mkdir()
        subprocess.run([str(TOOLS/'BinaryDelta'), 'apply', str(old/app_name), str(trial/app_name), str(delta)], check=True, stdout=subprocess.DEVNULL)
        if not same(new/app_name, trial/app_name):
            raise SystemExit(f'{delta.name} does not lead to the new version')
        subprocess.run(['codesign', '--verify', '--deep', '--strict', str(trial/app_name)], check=True)
    if delta.stat().st_size > Path(archive).stat().st_size * 0.7:
        delta.unlink()
        return None
    enclosure = signature(delta, signer)
    enclosure.set('url', address(delta.name))
    enclosure.set('{'+NAMESPACE+'}deltaFrom', builds[0])
    return enclosure
