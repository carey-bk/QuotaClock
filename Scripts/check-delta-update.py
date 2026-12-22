#!/usr/bin/env python3
"""Let real Sparkle update two throwaway apps from a feed on this Mac: one with a small update, one that was changed and needs the whole archive.
Uses a key made for this run, never the release key, and leaves nothing behind."""
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import os
import plistlib
import shutil
import subprocess
import tempfile
import threading
import time
import xml.etree.ElementTree as ET
import update_deltas

root = Path(__file__).resolve().parent.parent
framework = root/'build.noindex/sparkle-tools/Sparkle.framework'
probe = root/'build.noindex/check-delta-update'
subprocess.run(['xcrun', 'swiftc', '-suppress-warnings', '-D', 'VERSION_POLICY_PROBE', str(root/'Sources/QuotaCore/AppVersion.swift'), str(root/'Sources/QuotaClockApp/ReleaseVersionComparison.swift'), str(root/'Scripts/check-delta-update.swift'), '-parse-as-library', '-F', str(framework.parent), '-framework', 'Sparkle', '-framework', 'AppKit', '-Xlinker', '-rpath', '-Xlinker', '@executable_path/../Frameworks', '-Xlinker', '-rpath', '-Xlinker', str(framework.parent), '-o', str(probe)], check=True)
private, public = subprocess.check_output([str(probe), '--key'], text=True).split()
requests = []


class Handler(SimpleHTTPRequestHandler):
    def log_message(self, *args): pass
    def do_GET(self):
        requests.append(self.path); super().do_GET()


def host(folder, identifier, build, version, port):
    contents = folder/'QuotaClockUpdateTest.app/Contents'
    (contents/'MacOS').mkdir(parents=True); (contents/'Frameworks').mkdir(); (contents/'Resources').mkdir()
    shutil.copy2(probe, contents/'MacOS/Probe')
    subprocess.run(['ditto', str(framework), str(contents/'Frameworks/Sparkle.framework')], check=True)
    (contents/'Resources/same.bin').write_bytes(same); (contents/'Resources/new.txt').write_text(version)
    info = {'CFBundleIdentifier': identifier, 'CFBundleName': 'QuotaClock Update Test', 'CFBundleExecutable': 'Probe', 'CFBundlePackageType': 'APPL', 'CFBundleVersion': build, 'CFBundleShortVersionString': version, 'LSUIElement': True,
            'SUFeedURL': f'http://127.0.0.1:{port}/{identifier}/appcast.xml', 'SUPublicEDKey': public, 'SUEnableAutomaticChecks': False, 'SUAutomaticallyUpdate': False, 'SUVerifyUpdateBeforeExtraction': True, 'NSAppTransportSecurity': {'NSAllowsLocalNetworking': True}}
    (contents/'Info.plist').write_bytes(plistlib.dumps(info))
    subprocess.run(['codesign', '--force', '--sign', '-', '--deep', str(contents.parent)], check=True, capture_output=True)
    return contents.parent


def forget(identifier):
    """Removes what macOS keeps about an app that ran."""
    subprocess.run(['defaults', 'delete', identifier], capture_output=True)
    library = Path.home()/'Library'
    for path in (library/'Preferences'/(identifier+'.plist'), library/'HTTPStorages'/(identifier+'.binarycookies')): path.unlink(missing_ok=True)
    for path in (library/'Caches'/identifier, library/'HTTPStorages'/identifier): shutil.rmtree(path, ignore_errors=True)


same = os.urandom(4_000_000)
with tempfile.TemporaryDirectory(prefix='quotaclock-delta-test-') as temporary:
    directory = Path(temporary).resolve()
    key = directory/'key'; key.write_text(private); key.chmod(0o600)
    sign = [update_deltas.TOOLS/'sign_update', '--ed-key-file', key]
    served = directory/'served'; served.mkdir()
    server = ThreadingHTTPServer(('127.0.0.1', 0), partial(Handler, directory=str(served)))
    threading.Thread(target=server.serve_forever, daemon=True).start()

    def check(name, changed):
        identifier = 'com.quotaclock.delta-test.'+name
        work = directory/name; feed = served/identifier; feed.mkdir(parents=True)
        old = host(work/'installed', identifier, '100', '1.0.0', server.server_port)
        new = host(work/'new', identifier, '101', '1.0.1', server.server_port)
        archives = {}
        for app, build in ((old, '100'), (new, '101')):
            archives[build] = (work if build == '100' else feed)/f'app-{build}.zip'
            subprocess.run(['ditto', '-c', '-k', '--sequesterRsrc', '--keepParent', str(app), str(archives[build])], check=True)
        address = lambda file: f'http://127.0.0.1:{server.server_port}/{identifier}/{file}'
        delta = update_deltas.create(new, archives['101'], archives['100'], feed, sign, address)
        assert delta is not None, 'no small update was made'
        ET.register_namespace('sparkle', update_deltas.NAMESPACE); tag = '{'+update_deltas.NAMESPACE+'}'
        rss = ET.Element('rss', {'version': '2.0'}); item = ET.SubElement(ET.SubElement(rss, 'channel'), 'item')
        for element, value in (('version', '101'), ('shortVersionString', '1.0.1')): ET.SubElement(item, tag+element).text = value
        whole = update_deltas.signature(archives['101'], sign); whole.set('url', address('app-101.zip')); item.append(whole)
        ET.SubElement(item, tag+'deltas').append(delta)
        ET.ElementTree(rss).write(feed/'appcast.xml', encoding='utf-8', xml_declaration=True)
        if changed:
            (old/'Contents/Resources/new.txt').write_text('changed by someone')
            subprocess.run(['codesign', '--force', '--sign', '-', '--deep', str(old)], check=True, capture_output=True)
        result = subprocess.run([str(old/'Contents/MacOS/Probe')], text=True, capture_output=True, timeout=90)
        for _ in range(150):
            if (work/'installed/installed').exists(): break
            time.sleep(0.1)
        asked = [Path(path).suffix for path in requests if identifier in path]
        assert (work/'installed/installed').exists(), (name, asked, result.returncode, result.stdout, result.stderr[-1500:])
        assert update_deltas.same(old, new), name+': the installed app differs from the new version'
        expected = ['.xml', '.delta', '.zip'] if changed else ['.xml', '.delta']
        assert asked == expected, (name, asked)
        print(f"{name}: {' '.join(asked)}, small {int(delta.get('length')) / 1e3:.0f} KB, whole {archives['101'].stat().st_size / 1e6:.1f} MB", flush=True)
    try:
        check('small', False)
        check('changed', True)
        print('PASS')
    finally:
        server.shutdown()
        for name in ('small', 'changed'): forget('com.quotaclock.delta-test.'+name)
