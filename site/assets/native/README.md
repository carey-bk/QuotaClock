# Pictures of the app

Real renders of QuotaClock's views with made-up accounts (`Scripts/demo-figures.swift`), one folder per language: `en`, `zh-hans`, `zh-hant`. No personal accounts, no retouching.

Draw them all again with:

```sh
zsh Scripts/render-website.sh
```

`windows` or `surfaces` as an argument draws only one half. The script needs Xcode and Pillow. It opens its own windows behind all others for a few seconds and photographs only those. The live account, credential and network services never start. Look at every picture before publishing it.

| Files | What they show | Source |
| --- | --- | --- |
| `overview-…`, `codex-…`, `claude-…`, `antigravity-light` and `-dark` | Main window: the overview and the pages of three sources | `check-windows.sh --demo` |
| `menu-rest`, `menu-open-1` … `-4` | Menu bar panel, closed and with each row open | `render-website.swift` |
| `switch-rest`, `-pointed`, `-asked`, `-busy`, `-done` | Switching the Codex account | `render-website.swift` |
| `widget-small`, `-medium`, `-large`, `-overview` | Desktop widgets | `render-website.swift` |
| `saver`, `saver-portrait` | Screen saver on the display of a MacBook, and on an upright display for phones | `render-website.swift` |
| `icon-clock`, `-provider`, `-detailed` | The three menu bar icons | `render-website.swift` |

The desktop, the menu bar and its clock behind the panel are drawn by the script. Panel and screen saver are photographed from real windows, because live glass cannot be drawn offscreen. `Scripts/pack-website-images.py` scales everything and writes the WebP files.
