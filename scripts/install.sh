#!/bin/bash
# Build Dấu from source and install it into ~/Applications, with `dau` in ~/.local/bin.
# A running copy is quit, replaced and started again.
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/build-app.sh

app=build/Dau.app
dest="$HOME/Applications/Dau.app"
mkdir -p "$HOME/Applications" "$HOME/.local/bin"
rm -f "$HOME/.local/bin/dau"  # may be a link left by get.sh
cp "$app/Contents/Resources/bin/dau" "$HOME/.local/bin/dau"
# Quit the running copy (found by its path), swap the new build in, start it again.
pid=$(pgrep -f "^$dest/Contents/MacOS/Dau\$" || true)
if [ -n "$pid" ]; then
  "$HOME/.local/bin/dau" quit || true
  for _ in $(seq 50); do kill -0 $pid 2>/dev/null || break; sleep 0.1; done
  if kill -0 $pid 2>/dev/null; then
    echo "Dấu is still running (an older copy may not know 'dau quit'): quit it from the menu bar and run this again." >&2
    exit 1
  fi
fi
rm -rf "$dest.new" "$dest.old"
cp -R "$app" "$dest.new"
[ -e "$dest" ] && mv "$dest" "$dest.old"
mv "$dest.new" "$dest"
rm -rf "$dest.old"
if [ -n "$pid" ]; then
  open "$dest"
  echo "updated and restarted: $dest"
else
  echo "installed: $dest (start it with: open \"$dest\")"
fi
