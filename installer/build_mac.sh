#!/usr/bin/env bash
# Builds export/DimensionShift_Mac.zip: the macOS app (universal: Apple Silicon + Intel,
# ad-hoc signed) zipped with an install guide. Runs on Linux, Windows (Git Bash) or macOS.
# Needs Godot 4.7 with its export templates installed, and zip.
# Usage (from anywhere):  GODOT=/path/to/godot installer/build_mac.sh
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"

mkdir -p export/macos
"$GODOT" --headless --import
"$GODOT" --headless --export-release "macOS" export/macos/DimensionShift.zip

# Repack with the install guide next to the app. -y keeps the app's symlinks intact.
tmp="$(mktemp -d)"
(cd "$tmp" && unzip -q "$OLDPWD/export/macos/DimensionShift.zip")
cp installer/README_mac.txt "$tmp/HOW TO INSTALL (Mac).txt"
rm -f export/DimensionShift_Mac.zip
(cd "$tmp" && zip -q -r -y "$OLDPWD/export/DimensionShift_Mac.zip" "Dimension Shift.app" "HOW TO INSTALL (Mac).txt")
rm -rf "$tmp"
echo "Built export/DimensionShift_Mac.zip"
