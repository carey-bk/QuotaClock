#!/bin/sh
# Bundles site/glass into site/glass.js. Run it after a change in site/glass; the result is committed, so that
# the website's own build (build-site.py, GitHub Actions) needs neither Node nor a package.
set -eu
cd "$(dirname "$0")/.."
(cd site/glass/vendor && shasum -a 256 -c SHA256SUMS >/dev/null) || { echo 'site/glass/vendor differs from the original files.' >&2; exit 1; }
${ESBUILD:-npx --yes esbuild@0.28.1} site/glass/glass.js --bundle --minify --format=iife --target=es2022,safari16 \
  --jsx=automatic --alias:react=./site/glass/react.js --alias:react/jsx-runtime=./site/glass/react.js \
  --banner:js='/* Liquid Glass: github.com/bilalgursen/liquid-glass, MIT, (c) 2026 Bilal Abdullah Gursen; its frosted material: Glass HQ, unzoid, ktiays, MIT. Notices: glass-licenses.txt */' \
  --legal-comments=none --outfile=site/glass.js --log-level=warning
printf 'site/glass.js: %s bytes, %s compressed\n' "$(wc -c <site/glass.js | tr -d ' ')" "$(gzip -9c site/glass.js | wc -c | tr -d ' ')"
