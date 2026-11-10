#!/usr/bin/env bash
# Builds export/DimensionShift_Setup.exe and export/DimensionShift_Windows.zip.
# Needs Godot 4.7 with its export templates installed, NSIS (makensis) and zip.
# Usage (from anywhere):  GODOT=/path/to/godot installer/build_installer.sh
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"

mkdir -p export/windows
"$GODOT" --headless --import
"$GODOT" --headless --export-release "Windows Desktop" export/windows/DimensionShift.exe
makensis -V2 installer/DimensionShift.nsi

rm -f export/DimensionShift_Windows.zip
(cd export && cp ../installer/README.txt . && zip -q DimensionShift_Windows.zip DimensionShift_Setup.exe README.txt && rm README.txt)
echo "Built export/DimensionShift_Windows.zip"
