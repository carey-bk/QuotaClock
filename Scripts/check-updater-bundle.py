#!/usr/bin/env python3
"""Validate the shipping updater configuration and bundled component identities."""
import base64
from pathlib import Path
import plistlib
import subprocess
import sys

def require(condition, message):
    if not condition:
        raise SystemExit(message)

app = Path(sys.argv[1])
info = plistlib.loads((app/'Contents/Info.plist').read_bytes())
require(info.get('SUFeedURL') == 'https://github.com/carey-bk/QuotaClock/releases/latest/download/appcast.xml', 'Unexpected SUFeedURL')
require(len(base64.b64decode(info.get('SUPublicEDKey', ''), validate=True)) == 32, 'Invalid SUPublicEDKey')
require(info.get('SUEnableAutomaticChecks') is True, 'SUEnableAutomaticChecks must be true')
require(info.get('SUAutomaticallyUpdate') is False, 'SUAutomaticallyUpdate must be false')
require(info.get('SUSendProfileInfo') is False, 'SUSendProfileInfo must be false')
require(info.get('SUScheduledCheckInterval') == 86400, 'SUScheduledCheckInterval must be 86400')
require(info.get('SUVerifyUpdateBeforeExtraction') is True, 'SUVerifyUpdateBeforeExtraction must be true')
for relative, identifier in [
    ('Contents/PlugIns/QuotaWidget.appex', 'com.quotaclock.app.providerwidget'),
    ('Contents/Resources/QuotaClock.saver', 'com.quotaclock.saver'),
]:
    bundle = app/relative
    child = plistlib.loads((bundle/'Contents/Info.plist').read_bytes())
    require(child.get('CFBundleIdentifier') == identifier, f'Unexpected bundle identifier for {relative}')
    require(child.get('CFBundleVersion') == info['CFBundleVersion'], f'Mismatched CFBundleVersion for {relative}')
    require(child.get('CFBundleShortVersionString') == info['CFBundleShortVersionString'], f'Mismatched CFBundleShortVersionString for {relative}')
    subprocess.run(['codesign', '--verify', '--deep', '--strict', str(bundle)], check=True)
require((app/'Contents/Frameworks/Sparkle.framework').exists(), 'Missing Sparkle.framework')
subprocess.run(['codesign', '--verify', '--deep', '--strict', str(app)], check=True)
print('PASS: HTTPS feed, public signing key, daily checks, confirmation before downloads, signed app/widget/saver, matching versions')
