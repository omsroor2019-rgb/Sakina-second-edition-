#!/usr/bin/env bash
set -euo pipefail

# Build-time only. This script runs on a developer/CI machine before Flutter
# packages assets. The installed SAKINA app reads only bundled AssetImages;
# it has no runtime page-download code or download UI.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ASSET_DIR="$ROOT_DIR/assets/mushaf/pages"
SOURCE_COMMIT="cca352724b9f29e326e077ce142172ddd9006368"
ARCHIVE_URL="https://codeload.github.com/Miftah-Fentaw/Quran-Images/zip/${SOURCE_COMMIT}"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

mkdir -p "$ASSET_DIR"
printf 'Preparing the 604 bundled mushaf page assets from pinned source %s\n' "$SOURCE_COMMIT"
curl --fail --location --retry 4 --retry-delay 2 "$ARCHIVE_URL" -o "$TMP_DIR/quran-images.zip"
unzip -q "$TMP_DIR/quran-images.zip" -d "$TMP_DIR/source"
SOURCE_DIR="$(find "$TMP_DIR/source" -mindepth 1 -maxdepth 1 -type d | head -n 1)/png"

if [[ ! -d "$SOURCE_DIR" ]]; then
  echo "ERROR: PNG page directory was not found in the source archive." >&2
  exit 1
fi

# Verify every numbered page and its PNG signature before copying anything.
python3 - "$SOURCE_DIR" <<'PY'
from pathlib import Path
import sys

source = Path(sys.argv[1])
missing = []
invalid = []
for number in range(1, 605):
    file = source / f"{number}.png"
    if not file.is_file():
        missing.append(number)
        continue
    with file.open("rb") as stream:
        signature = stream.read(8)
    if signature != b"\x89PNG\r\n\x1a\n" or file.stat().st_size < 1000:
        invalid.append(number)
if missing or invalid:
    print(f"Missing pages: {missing[:30]}{'...' if len(missing) > 30 else ''}")
    print(f"Invalid PNG pages: {invalid[:30]}{'...' if len(invalid) > 30 else ''}")
    raise SystemExit("Mushaf asset validation failed; refusing to build an incomplete reader.")
print("Verified 604 numbered PNG files.")
PY

for page in $(seq 1 604); do
  cp "$SOURCE_DIR/$page.png" "$ASSET_DIR/$page.png"
done

COUNT="$(find "$ASSET_DIR" -maxdepth 1 -type f -name '*.png' | wc -l | tr -d ' ')"
if [[ "$COUNT" != "604" ]]; then
  echo "ERROR: expected 604 bundled pages, found $COUNT." >&2
  exit 1
fi

echo "Done: $COUNT pages copied to assets/mushaf/pages/."
