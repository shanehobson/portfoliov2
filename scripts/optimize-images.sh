#!/usr/bin/env bash
#
# Re-encodes the full-size originals in images-src/ into web-sized WebP files
# in public/images/, and generates video poster frames from public/video/.
#
# Neither directory is in git: images-src/ is gitignored, and public/images/
# is hosted in the S3 media bucket (`npm run media:push` publishes what this
# writes). So this only needs to run when an original changes.
# Requires: magick, cwebp, ffmpeg.
#
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
src="$root/images-src"
video="$root/public/video"
out="$root/public/images"

for tool in magick cwebp ffmpeg; do
  command -v "$tool" >/dev/null || { echo "error: $tool not found on PATH" >&2; exit 1; }
done

[ -d "$src" ] || { echo "error: $src not found (it is gitignored — restore the originals first)" >&2; exit 1; }

mkdir -p "$out"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# encode <input> <output-name> <geometry> <quality> [extra magick args...]
#
# Names an output in public/images/ and reports the saving; the encode itself
# lives in encode-image.sh, which the blog importer shares.
encode() {
  local input="$1" name="$2" geometry="$3" quality="$4"; shift 4
  bash "$root/scripts/encode-image.sh" "$input" "$out/$name.webp" "$geometry" "$quality" "$@"
  printf '  %-24s %6s KB -> %6s KB\n' "$name.webp" \
    "$(( ($(stat -f%z "$input") + 1023) / 1024 ))" \
    "$(( ($(stat -f%z "$out/$name.webp") + 1023) / 1024 ))"
}

# Portfolio screenshots render at most 650px wide; 1300 covers DPR-2 displays.
screenshots=(
  blinds-tracker
  contract-generator
  knecht-insurance
  loader-gallery
)

echo "Screenshots (1300w, q78):"
for name in "${screenshots[@]}"; do
  encode "$src/$name.png" "$name" "1300x>" 78
done

echo "Other images:"
# The hero has no photograph any more — it is type on a ruled grid — so bg.jpg
# is no longer encoded. shane.png is the About portrait.
encode "$src/shane.png"         shane          "600x>" 82
encode "$src/blog.png"          blog          "1300x>" 80
encode "$src/stella-poster.jpg" stella-poster "1300x>" 78
encode "$src/bkb-co-poster.webp" bkb-co-poster "1300x>" 78
# Book.png is 509x346 and renders at most a card wide, so there is nothing to
# downsize — keep the quality high and just change codec.
encode "$src/Book.png"          Book          "1300x>" 90

# The hero. Every one of these is above the fold and competes with the portrait
# for bandwidth, so each is cut to the size its slot actually renders at:
#   - the portrait is 320px wide on a phone, up to ~763px on a desktop, and
#     the master is only 931px, so there is no DPR-2 desktop variant to make.
# Hero.jsx's srcset/sizes and the preload in index.html list the same files.
echo "Hero (portrait 480/640/931 q80):"
encode "$src/shane-cutout.png"  shane-cutout-480  "480x>" 80
encode "$src/shane-cutout.png"  shane-cutout-640  "640x>" 80
encode "$src/shane-cutout.png"  shane-cutout      "931x>" 80

# Video posters: file|output name|timestamp in seconds. Each timestamp is picked
# by eye to show the product at its best, so check it again if a video is
# re-cut. Sized like the screenshots since videos sit in the same panel.
# The homak.dev walkthroughs (zaera, bkb-co, max-manicure, nightingale-nails,
# science-of-dance, odyssey, vault, lumina, hobson-electric) are copied from
# ../homak/public/videos and replace the old screenshots for those projects.
# Stella and BKB & Co. have hand-picked posters in images-src, handled above.
echo "Video posters (1300w, q78):"
posters=(
  "zaera.mp4|zaera-poster|72.5"
  "odyssey.mp4|odyssey-poster|43.3"
  "vault.mp4|vault-poster|75"
  "workout-tracker-video.mp4|workout-tracker-poster|217.95"
  "app-demo-1.mp4|pitching-theory-poster|46"
  "Invoice_Generator.mp4|invoice-generator-poster|201.5"
  "max-manicure.mp4|max-manicure-poster|22.5"
  "nightingale-nails.mp4|nightingale-nails-poster|22.6"
  "science-of-dance.mp4|science-of-dance-poster|1"
  "hobson-electric.mp4|hobson-electric-poster|5.31"
  "lumina.mp4|lumina-poster|1"
)
for entry in "${posters[@]}"; do
  IFS='|' read -r file name at <<< "$entry"
  frame="$tmp/$name-frame.png"
  ffmpeg -loglevel error -y -ss "$at" -i "$video/$file" -frames:v 1 "$frame"
  encode "$frame" "$name" "1300x>" 78
done

echo "Done."
