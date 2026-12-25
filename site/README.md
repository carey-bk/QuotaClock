# QuotaClock website

Dependency-free static HTML, CSS and JavaScript in three languages. The app is shown on two devices, a Studio Display and a MacBook Pro. Its interfaces are rebuilt for the browser at the app's own measures and with its own words, so that visitors can operate them. All accounts are made up.

## Build and preview

From the repository root:

```sh
python3 Scripts/build-site.py --production
python3 Scripts/check-site.py
node --check site/app.js && node --check _site/demo.js
python3 -m http.server 18746 --bind 127.0.0.1 --directory _site
```

Open `http://127.0.0.1:18746/`; Simplified and Traditional Chinese are at `/zh-hans/` and `/zh-hant/`. Generated `_site/` is ignored by Git.

The Pages workflow builds, validates and deploys `_site/` on changes to the website, its build scripts or `project.yml` on `main`. No package installation is required. `site/config.json` stores the verified release download, release version, DMG size and CPU architectures. The download guide links the release's `SHA256SUMS`, which every release publishes next to the DMG. Minimum macOS comes from `project.yml`; a local app version alone does not create a public download.

`SITE_REPOSITORY`, `SITE_URL` and `SITE_RELEASE_URL` override the corresponding configuration fields. For a custom domain, update the Pages domain and `site_url`; the workflow takes the canonical base URL from `actions/configure-pages`. Relative resources and the generated 404 base support both a project subpath and a domain root.

## Editing

- `sections/01-…08-*.html`: the homepage in order: screen saver, timeline, main window, menu bar and widgets, switching, services, FAQ, download. `@@NATIVE@@` stands for the picture folder of the page's language.
- `template.html`, `styles.css`, `fonts.css`: page shell, design and Chinese type. `styles.css` follows the order of the page.
- `app.js`: navigation, download guide and dialogs.
- `demo/`: the interfaces one can operate; see below.
- `privacy.html`, `404.html`: supporting pages. The privacy page covers both the app and the website.
- `og.html`: fixed 1200 × 630 composition behind `assets/og-image.png`. Refresh the PNG after changing it, the display or the picture of the screen saver.
- `apple-touch-icon.png`: 180 × 180 without transparency, the app icon out to the edges. Safari uses it for favourites and the Home Screen and also asks for it at the root of the host.
- `assets/`: app icon, service marks and their licences. Never include private source PSDs, Apple font files, personal account screenshots or credentials.
- `assets/native/`: pictures of the app for browsers without JavaScript; see its README.
- `assets/devices/`: the two devices. `display.webp` is drawn by `Scripts/render-display.py` in Blender; the MacBook comes from LS Graphics, whose terms are beside it. Both are empty frames. The places of their screens are at the head of `demo/demo.css`.

Download buttons stay plain links. On a Mac, an installation guide opens after the click; on phones, tablets and other systems the button offers to share or copy the page link instead, with the DMG still available. The page itself requests nothing from other sites. There are no analytics, third-party fonts or web frameworks. The glass of the header, the download buttons, the services and the rows of choices is one WebGL script, loaded after the page; see `glass/README.md`.

## The interfaces of the app

`build-site.py` joins the files of `demo/` into one `demo.js`:

| File | What it is | Follows in the app |
| --- | --- | --- |
| `core.js` | words, figures, icons, scaling, and the state all interfaces share | `AppText.swift`, `SurfaceParts.swift` |
| `cards.js` | cards, list rows and widgets | `SourceCard.swift`, `SourceList.swift`, `ProviderCard….swift`, `WidgetCardContent.swift` |
| `timeline.js` | the large timeline and the one in the window | `CycleChart.swift` |
| `window.js` | the MacBook's desktop and the main window | `MainWindowView.swift`, `OverviewView.swift`, `SourceDetailView.swift` |
| `panel.js` | menu bar, panel, icon styles and the Codex switch | `MenuPanelView.swift`, `MenuSourceRow.swift`, `MenuBarStatusLabel.swift` |
| `saver.js` | the screen saver, the desktop it unlocks to, and the widgets on the page | `AmbientDisplay.swift` |
| `parade.js` | the services going by over the turning dial | – |
| `demo.css` | how all of them look | |

- Everything is laid out in the app's points and scaled as a whole. On a phone both devices stay whole; the laptop there is a picture that follows the tabs, and the same window stands below it once more (`data-closeup`), in the width there is, to be used.
- The display of the opening shows the screen saver for three seconds after it comes into view, then unlocks to the desktop with the main window (`mainWindow(…, desk)`, 2048 points across, the window at its default 1000 × 800). Picking an account keeps the screen saver; the line below the display goes back and forth.
- The services move only without `prefers-reduced-motion`. The cards repeat the table below them and are hidden from screen readers; under the pointer they stop, and a button stops everything.
- Featuring an account or signing in with the other Codex account shows everywhere on the page at once. The switching section keeps its own accounts, with Codex *Alpha* nearly used up.
- `figures.json` holds the made-up figures. `Scripts/render-website.sh` exports it. Times count in hours from now, so the dates are always today's.
- `words.json` holds the app's wording. Run `python3 Scripts/demo-words.py` after changing a word in the app or using a new one in `demo/`. Words the app does not have go to `locales.json`.
- Settings, adding a service and other parts that need the real app answer with a short notice.
- When the app's look changes, compare the replicas with new pictures from `render-website.sh`.

## The demo accounts

The whole site shows the same five made-up sources: Claude *Studio*, Codex *Alpha* and *Beta*, Antigravity and Grok Build, defined in `Scripts/demo-figures.swift`. Grok Build has a weekly quota and no 5-hour one, as the subscriptions of today do (`cursorHasUnifiedWeeklyPool` in the engine). Figures quoted in the text (64%, 58%, 82%, 43%, 26%, 91%, 31%, 69%, 30%, 6%, 100%, 67%) must match `demo/figures.json`.

## Languages

English is the source language at the site root. `Scripts/build-site.py` translates the homepage and Privacy page into static `zh-hans/` and `zh-hant/` pages from `locales.json`, rewrites their asset paths, and adds canonical, `hreflang`, `og:locale` and structured data for each language.

The language switcher links between those pages and stores the explicit choice locally. On a first visit with no stored choice, the English page follows a Chinese browser language to the matching page; Traditional Chinese covers `zh-TW`, `zh-HK`, `zh-MO` and `zh-Hant`. `i18n.js` translates only text written by JavaScript after load, plus the 404 page, which follows the stored choice.

Add every new English string to `locales.json`; `check-site.py` fails when a translated page still contains English words. Words that also appear in the app follow `Localization/`. Regenerate the Simplified Chinese font subsets when adding Chinese copy (see `assets/fonts/README.md`). Traditional Chinese uses the system PingFang TC / Microsoft JhengHei.

## Acceptance

Look at 375, 768, 1024, 1211 and 1440 px in all three languages: no sideways scrolling of the page, nothing cut off in the replicas. The first screen of a desktop shows the whole Studio Display; a phone shows an upright one, with its clock and one whole card. Move, zoom and hover the timeline with mouse, touch and keyboard; the page must still scroll over it and over the window. Click through the window, the panel, the widgets and the switch, in light and dark. Try the keyboard alone, reduced motion, a browser without JavaScript and the 404 page. After deployment, repeat the main steps on the public URL and confirm the current DMG destination.
