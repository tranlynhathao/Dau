#!/bin/bash
# Build Dấu from source and install it into ~/Applications, with `dau` in ~/.local/bin.
# A running copy is quit, replaced and started again.
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/build-app.sh

app=build/Dau.app
dest="$HOME/Applications/Dau.app"
mkdir -p "$HOME/Applications" "$HOME/.local/bin"
cp "$app/Contents/Resources/bin/dau" "$HOME/.local/bin/dau"
# Quit the running copy, put the new build in its place, start it again.
running=false
if pgrep -x Dau >/dev/null; then
  running=true
  "$HOME/.local/bin/dau" quit
  for _ in $(seq 20); do pgrep -x Dau >/dev/null || break; sleep 0.2; done
fi
rm -rf "$dest" "$dest.new"
cp -R "$app" "$dest"
if $running; then
  open "$dest"
  echo "updated and restarted: $dest"
else
  echo "installed: $dest (start it with: open \"$dest\")"
fi
