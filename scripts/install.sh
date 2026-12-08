#!/bin/bash
# Build Dấu from source and install it into ~/Applications, with `dau` in ~/.local/bin.
# A running copy swaps the new build in and restarts itself.
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/build-app.sh

app=build/Dau.app
dest="$HOME/Applications/Dau.app"
mkdir -p "$HOME/Applications" "$HOME/.local/bin"
cp "$app/Contents/Resources/bin/dau" "$HOME/.local/bin/dau"
if pgrep -x Dau >/dev/null; then
  rm -rf "$dest.new"
  cp -R "$app" "$dest.new"
  "$HOME/.local/bin/dau" restart
  echo "updated; Dấu restarts itself"
else
  rm -rf "$dest"
  cp -R "$app" "$dest"
  echo "installed: $dest (start it with: open \"$dest\")"
fi
