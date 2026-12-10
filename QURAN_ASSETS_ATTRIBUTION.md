# SAKINA — bundled Mushaf page assets

## Runtime behaviour

The Madani Mushaf reader in SAKINA loads only Flutter assets from:

`assets/mushaf/pages/1.png` through `assets/mushaf/pages/604.png`

The reader does not make HTTP requests for page images, does not download pages on first run, and has no in-app page-download action. The Android CI workflow obtains the page archive on the build machine, verifies every numbered PNG, and bundles the files into the APK before compilation.

## Page image source and attribution

- Archive: https://github.com/Miftah-Fentaw/Quran-Images
- Pinned source commit: `cca352724b9f29e326e077ce142172ddd9006368`
- Source files used: `png/1.png` through `png/604.png` (copied unchanged)
- Archive license: MIT; the source repository's `LICENSE` and attribution are retained in this project.
- Upstream attribution stated by the archive: Quran-PNG by GovarJabbar (https://github.com/GovarJabbar/Quran-PNG), generated from quran.com-images (https://github.com/quran/quran.com-images), with page/font source context attributed to the King Fahd Glorious Quran Printing Complex.

The page archive itself states that the upstream Quran-PNG repository does not include a license file, while the archive's MIT terms apply to the archive as published by its maintainer. The King Fahd Complex source material may also carry separate conditions. Before commercial distribution or republication, verify the permissions applicable to the exact page artwork and keep all applicable notices. Page files are copied byte-for-byte; SAKINA does not alter Quranic text or page artwork.

## Build-time preparation

Run on a connected build machine before `flutter pub get` / `flutter build`:

```bash
bash tool/prepare_mushaf_assets.sh
```

The script downloads a pinned archive, validates PNG signatures and all 604 page numbers, then copies the files into the declared Flutter asset directory. A failed or incomplete page archive causes the build to stop rather than producing an incomplete Mushaf.
