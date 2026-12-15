#!/usr/bin/env bash
# test_image_batch.sh — smoke test for image_batch.hew
#
# Requires: ImageMagick CLI tools (convert, identify)
# Skips gracefully when they are not found.

set -euo pipefail
cd "$(dirname "$0")"

if ! command -v convert &>/dev/null || ! command -v identify &>/dev/null; then
    echo "SKIP: ImageMagick CLI tools (convert, identify) not found"
    exit 0
fi

HEW_BIN="${HEW_BIN:-hew}" ../scripts/bootstrap-packages.sh

TMPDIR_LOC="$(mktemp -d)"
trap 'rm -rf "$TMPDIR_LOC"' EXIT

INPUT="$TMPDIR_LOC/test_input.png"
OUTPUT="$TMPDIR_LOC/test_output.png"
JOBS="$TMPDIR_LOC/jobs.csv"

# Create a 128x128 test image
convert -size 128x128 xc:blue "$INPUT"

# Write a single-job CSV
printf 'input,output,width,height\n%s,%s,64,64\n' "$INPUT" "$OUTPUT" > "$JOBS"

# Run the program
# --link-lib passes extra linker flags for ImageMagick native libraries (not auto-discovered)
OUTPUT_TEXT=$(env -u HEW_ECOSYSTEM_DIR "${HEW_BIN:-hew}" run \
    --link-lib "-lMagickWand-7.Q16" --link-lib "-lMagickCore-7.Q16" \
    image_batch.hew -- "$JOBS" 2>/dev/null)

# Check the output file was created
[ -f "$OUTPUT" ] || { echo "FAIL: output file not created"; exit 1; }

# Check dimensions
DIMS=$(identify -format "%wx%h" "$OUTPUT")
[ "$DIMS" = "64x64" ] || { echo "FAIL: expected 64x64, got $DIMS"; exit 1; }

# Check program printed status lines
echo "$OUTPUT_TEXT" | grep -q "converted:" \
    || { echo "FAIL: no converted: line in output"; exit 1; }
echo "$OUTPUT_TEXT" | grep -q "images converted" \
    || { echo "FAIL: no summary line in output"; exit 1; }

echo "PASS: image_batch"
