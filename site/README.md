# QuotaClock website

Dependency-free static HTML, CSS and JavaScript in three languages. Every picture of the app is a real render of its views with made-up accounts; only the timeline is redrawn for the browser so that visitors can move it.

## Build and preview

From the repository root:

```sh
python3 Scripts/build-site.py --production
python3 Scripts/check-site.py
node --check site/app.js && node --check site/timeline.js
python3 -m http.server 18746 --bind 127.0.0.1 --directory _site
```

Open `http://127.0.0.1:18746/`; Simplified and Traditional Chinese are at `/zh-hans/` and `/zh-hant/`. Generated `_site/` is ignored by Git.

The Pages workflow builds, validates and deploys `_site/` on changes to the website, build scripts or `project.yml` on `main`. No package installation is required. `site/config.json` stores the verified release download, release version, DMG size and CPU architectures. The download guide links the release's `SHA256SUMS`, which every release publishes next to the DMG. Minimum macOS comes from `project.yml`; a local app version alone does not create a public download.

`SITE_REPOSITORY`, `SITE_URL` and `SITE_RELEASE_URL` override the corresponding configuration fields. For a custom domain, update the Pages domain and `site_url`; the workflow takes the canonical base URL from `actions/configure-pages`. Relative resources and the generated 404 base support both a project subpath and a domain root.

## Editing

- `sections/01-…08-*.html`: the homepage in order: screen saver, timeline, pages of the app, menu bar and widgets, switching, services, FAQ, download. `@@NATIVE@@` stands for the picture folder of the page's language.
- `template.html`, `styles.css`, `fonts.css`: page shell, design and Chinese type. `styles.css` follows the order of the page.
- `app.js`: navigation, dialogs, the tabs of the app pages and their light and dark look, the rows of the menu panel, and the account switch.
- `timeline.js`: the interactive timeline. It follows `Sources/QuotaClockApp/CycleChart.swift`: past cycles, what is left now, the pace, the next cycle and reset credits. Its figures come from `timeline.json`, which `Scripts/render-website.sh` exports with the pictures. They count in hours from now, so the dates are always today's. The chart starts with the source that runs out early in front and the others faded, until somebody touches it; the words beside it (`data-timeline-note`) stand in the section. Without JavaScript the page shows a picture of the overview instead.
- The menu panel and the switch are complete pictures of the app, one for each state, with transparent buttons on top. The places of these buttons are at the head of each part in `app.js`, in the 1040 pixels of a picture. Check them after drawing new pictures.
- `privacy.html`, `404.html`: supporting pages. The privacy page covers both the app and the website.
- `og.html`: fixed 1200 × 630 composition behind `assets/og-image.png`. Refresh the PNG after changing it or the picture of the screen saver.
- `assets/`: app icon, service marks and their licences. Never include private source PSDs, Apple font files, personal account screenshots or credentials.
- `assets/native/`: the pictures of the app; see its README.

Download buttons stay plain links. On a Mac, an installation guide opens after the click; on phones, tablets and other systems the button offers to share or copy the page link instead, with the DMG still available. The page itself requests nothing from other sites. There are no analytics, third-party fonts, web frameworks or WebGL dependencies.

## The demo accounts

The whole site shows the same five made-up sources: Claude *Studio*, Codex *Alpha* and *Beta*, Antigravity and Grok Build, defined in `Scripts/demo-figures.swift`. Figures quoted in the text (64%, 58%, 82%, 43%, 26%, 91%, 31%, 69%, 30%, 6%, 100%, 67%) must match the pictures.

## Languages

English is the source language at the site root. `Scripts/build-site.py` translates the homepage and Privacy page into static `zh-hans/` and `zh-hant/` pages from `locales.json`, rewrites their asset paths, and adds canonical, `hreflang`, `og:locale` and structured data for each language.

The language switcher links between those pages and stores the explicit choice locally. On a first visit with no stored choice, the English page follows a Chinese browser language to the matching page; Traditional Chinese covers `zh-TW`, `zh-HK`, `zh-MO` and `zh-Hant`. `i18n.js` translates only text written by JavaScript after load, plus the 404 page, which follows the stored choice.

Add every new English string to `locales.json`; `check-site.py` fails when a translated page still contains English words. Words that also appear in the app follow `Localization/`. Regenerate the Simplified Chinese font subsets when adding Chinese copy (see `assets/fonts/README.md`). Traditional Chinese uses the system PingFang TC / Microsoft JhengHei.

## Acceptance

Look at 375, 768, 1024, 1211 and 1440 px in all three languages: no sideways scrolling of the page, readable pictures. The first screen of a desktop shows the whole screen saver; a phone shows the upright one, with its clock and one whole card. Move, zoom and hover the timeline with mouse, touch and keyboard; the page must still scroll over it. Open the rows of the menu panel, play and click through the switch, try reduced motion and the 404 page. After deployment, repeat the main steps on the public URL and confirm the current DMG destination.
