# Pictures of the app

Real renders of QuotaClock's views with made-up accounts (`Scripts/demo-figures.swift`), one folder per language: `en`, `zh-hans`, `zh-hant`. They stand in for the interactive interfaces (`site/demo/`) when a browser runs no JavaScript, and serve as the reference for their look. No personal accounts, no retouching.

Draw them all again, and export the figures of the interactive interfaces, with:

```sh
zsh Scripts/render-website.sh
```

`windows` or `surfaces` as an argument draws only one half. The script needs Xcode and Pillow. It opens its own windows behind all others for a few seconds and photographs only those. The live account, credential and network services never start. Look at every picture before publishing it.

| File | What it shows | Source |
| --- | --- | --- |
| `overview-light` | Main window with the overview | `check-windows.sh --demo` |
| `saver` | Screen saver on a display of 1280 × 720 points | `render-website.swift` |
| `menu-rest` | Menu bar panel | `render-website.swift` |
| `switch-asked` | Panel that asks whether to change the Codex account | `render-website.swift` |
| `widget-overview` | Overview widget | `render-website.swift` |

The desktop, the menu bar and its clock behind the panel are drawn by the script. Panel and screen saver are photographed from real windows, because live glass cannot be drawn offscreen. `Scripts/pack-website-images.py` scales everything and writes the WebP files.
