#!/bin/bash
# Release files in dist/: Dau.zip, Dau.dmg and SHA256SUMS, from a universal build.
#   scripts/package.sh 0.1.0
set -euo pipefail
cd "$(dirname "$0")/.."
version="${1:?usage: scripts/package.sh VERSION}"

plist_version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)
if [ "$plist_version" != "$version" ]; then
  echo "Info.plist says $plist_version, not $version" >&2
  exit 1
fi

scripts/build-app.sh --release
rm -rf dist && mkdir -p dist
ditto -c -k --keepParent build/Dau.app dist/Dau.zip

stage=$(mktemp -d)
cp -R build/Dau.app "$stage/"
ln -s /Applications "$stage/Applications"
hdiutil create -quiet -volname "Dấu $version" -srcfolder "$stage" -format UDZO -ov dist/Dau.dmg
rm -rf "$stage"

(cd dist && shasum -a 256 Dau.zip Dau.dmg > SHA256SUMS)
cat dist/SHA256SUMS
