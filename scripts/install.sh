#!/bin/bash
# Build Dấu from source and install it into ~/Applications, with `dau` in ~/.local/bin.
# A running copy is quit, replaced and started again; a failed swap leaves the old build in place.
# DAU_DIR picks another folder (for trying the script out).
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/build-app.sh

app=build/Dau.app
dir="${DAU_DIR:-$HOME/Applications}"
dest="$dir/Dau.app"
mkdir -p "$dir" "$HOME/.local/bin"

# One install at a time. A lock whose owner is gone (a run that died) is taken over.
lock="$dir/.Dau.install.lock"
if ! mkdir "$lock" 2>/dev/null; then
  owner=$(cat "$lock/pid" 2>/dev/null || true)
  if [ -n "$owner" ] && kill -0 "$owner" 2>/dev/null; then busy=yes
  elif [ -z "$owner" ] && [ -z "$(find "$lock" -maxdepth 0 -mmin +1 2>/dev/null)" ]; then busy=yes  # being made right now
  else busy=""; fi
  if [ -z "$busy" ]; then rm -rf "$lock"; mkdir "$lock" 2>/dev/null || busy=yes; fi
  if [ -n "$busy" ]; then
    echo "Another install of Dấu is running. If none is, remove $lock and run this again." >&2
    exit 1
  fi
fi
echo $$ > "$lock/pid"
trap 'rm -rf "$lock"' EXIT

# A run that died between the two renames below left the old app aside: put it back first.
if [ ! -e "$dest" ] && [ -e "$dest.old" ]; then mv "$dest.old" "$dest"; fi

rm -f "$HOME/.local/bin/dau"  # may be a link left by get.sh
cp "$app/Contents/Resources/bin/dau" "$HOME/.local/bin/dau"
# Quit the running copy, found by the exact path of its executable (the path is not a pattern).
exe=$(printf '%s' "$dest/Contents/MacOS/Dau" | sed 's/[][\\.*^$+?(){}|]/\\&/g')
pid=$(pgrep -f "^$exe\$" || true)
if [ -n "$pid" ]; then
  "$HOME/.local/bin/dau" quit || true
  for _ in $(seq 50); do kill -0 $pid 2>/dev/null || break; sleep 0.1; done
  if kill -0 $pid 2>/dev/null; then
    echo "Dấu is still running (an older copy may not know 'dau quit'): quit it from the menu bar and run this again." >&2
    exit 1
  fi
fi
# Swap: the new build next to the old one, then two renames; the old one comes back on failure.
rm -rf "$dest.new" "$dest.old"
cp -R "$app" "$dest.new"
if [ -e "$dest" ]; then mv "$dest" "$dest.old"; fi
if mv "$dest.new" "$dest"; then
  rm -rf "$dest.old"
else
  if [ -e "$dest.old" ]; then mv "$dest.old" "$dest"; fi
  echo "Could not put the new build in place; the old one is unchanged." >&2
  [ -n "$pid" ] && open "$dest"
  exit 1
fi
if [ -n "$pid" ]; then
  open "$dest"
  echo "updated and restarted: $dest"
else
  echo "installed: $dest (start it with: open \"$dest\")"
fi
