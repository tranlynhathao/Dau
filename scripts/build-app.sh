#!/bin/bash
# Build Dau.app into build/.
#   scripts/build-app.sh              this Mac's architecture, signed for local use
#   scripts/build-app.sh --release    universal (Apple silicon + Intel), signed for release
set -euo pipefail
cd "$(dirname "$0")/.."

release=false
[ "${1:-}" = "--release" ] && release=true

if $release; then
  arch=(--arch arm64 --arch x86_64)
else
  arch=()
fi
swift build -c release "${arch[@]+"${arch[@]}"}" --product DauApp
swift build -c release "${arch[@]+"${arch[@]}"}" --product dau
bin=$(swift build -c release "${arch[@]+"${arch[@]}"}" --show-bin-path)

app=build/Dau.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources/bin"
cp Resources/Info.plist "$app/Contents/Info.plist"
cp Resources/Dau.icns "$app/Contents/Resources/Dau.icns"
cp "$bin/DauApp" "$app/Contents/MacOS/Dau"
# The command-line tool travels inside the app (Contents/MacOS/dau would clash with Dau on a
# case-insensitive disk).
cp "$bin/dau" "$app/Contents/Resources/bin/dau"

if $release; then
  # Plain ad-hoc signature, bound to this exact build: macOS asks for Accessibility again after
  # an update, but no other app can inherit the grant.
  codesign --force --sign - --timestamp=none "$app/Contents/Resources/bin/dau"
  codesign --force --sign - --timestamp=none "$app"
else
  # Local builds: the requirement names only the bundle id, so the Accessibility grant survives
  # rebuilds on this Mac. The trade-off: any app signed with this bundle id would match it too,
  # so use release builds (scripts/package.sh) for anything you hand to someone else.
  codesign --force --sign - --timestamp=none "$app/Contents/Resources/bin/dau"
  codesign --force --sign - --timestamp=none \
    -r='designated => identifier "com.tranlynhathao.Dau"' "$app"
fi
codesign --verify --deep --strict "$app"
echo "built: $app"
