# Liquid Glass on the website

- `vendor/`: six files of [bilalgursen/liquid-glass](https://github.com/bilalgursen/liquid-glass) at commit `38ed8b9`, byte for byte (`SHA256SUMS`). MIT; the notices are in `vendor/LICENSE` and `licenses.txt`, which is published as `glass-licenses.txt`. Do not edit them: replace them with a newer version and write the checksums again.
- `react.js`: a stand-in for the few hooks `vendor/glass-layer.tsx` and `vendor/glass-lens.tsx` use. There is no React on the website.
- `glass.js`: which elements are glass and how each kind looks. An element asks for it with `data-glass="bar|button|card|lens"`. A `lens` is a row of choices (role `tab` or `radio`) whose mark slides over the labels. It draws text and inline `<svg>`, no `<img>`; `@@MARK_…@@` in a section writes a service’s mark into the page.

`Scripts/build-glass.sh` bundles all of it into `site/glass.js`, which is committed. The website's build and GitHub Actions need neither Node nor a package.

Every glass element has a frosted CSS look in `styles.css`. That look stays without WebGL2, with software rendering, on modest devices, with data saver, and for visitors who asked for reduced motion, reduced transparency or forced colours; `app.js` decides and then does not load `glass.js` at all. It also takes the glass away again when scrolling drops frames. `?glass=off` and `?glass=on` decide by hand; `<html data-look data-look-why>` tells the result.

Glass needs something to bend. Put it over pictures, the dial (`assets/dial.svg`) or a colour, never over plain paper. Off-screen glass is not drawn. There are fourteen pieces on the page: the header, two buttons, eight services and three rows of choices. Keep it at about that. The services go by over the turning dial (`demo/parade.js`), so those on the stage, four at most, read the dial again on every frame (`live`).
