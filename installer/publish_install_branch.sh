#!/usr/bin/env bash
# Publishes the built zips to the "INSTALL" branch, which is where INSTALL.txt's download links point.
# Run build_installer.sh and build_mac.sh first. The branch is rebuilt from scratch each time
# (one commit holding only the current zips + INSTALL.txt), so old binaries never pile up in git history.
# Usage (from anywhere):  installer/publish_install_branch.sh
set -euo pipefail
cd "$(dirname "$0")/.."
for f in export/DimensionShift_Windows.zip export/DimensionShift_Mac.zip; do
  [ -f "$f" ] || { echo "Missing $f - run the build scripts first."; exit 1; }
done
tmp="$(mktemp -d)"
cp export/DimensionShift_Windows.zip export/DimensionShift_Mac.zip INSTALL.txt "$tmp/"
git -C "$tmp" init -q -b INSTALL
git -C "$tmp" add -A
git -C "$tmp" commit -q -m "Installers for the current version ($(date +%Y-%m-%d))"
git -C "$tmp" push -f "$(git remote get-url origin)" INSTALL:INSTALL
rm -rf "$tmp"
echo "Published to the INSTALL branch."
