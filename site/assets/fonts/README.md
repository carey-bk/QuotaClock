# Chinese website fonts

Self-hosted Source Han Serif CN SemiBold (600) and Source Han Sans CN Regular (400), from Adobe's official `release/SubsetOTF/CN` distributions:

- https://github.com/adobe-fonts/source-han-serif
- https://github.com/adobe-fonts/source-han-sans

Licensed under the accompanying SIL Open Font License files. WOFF2 subsets contain the characters the website uses. Regenerate when adding Chinese copy using fontTools `pyftsubset` with `--text-file` containing all `zh-CN` values of `site/locales.json`, the Simplified words of `site/demo/words.json`, the names of months and weekdays, and printable ASCII, `--flavor=woff2`. The Serif subset is currently made from Noto Serif CJK SC SemiBold 2.001, which has the same measures and, but for barely visible differences in a few characters, the same outlines as Source Han Serif; keep only its default and Simplified Chinese language rules, which shape quotes and dashes (`--layout-scripts=` with `.dflt` and `.ZHS` of DFLT, cyrl, grek, hani, kana and latn). No third-party font requests are made by visitors.
