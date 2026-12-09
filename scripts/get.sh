#!/bin/bash
# Install or update Dấu from the latest GitHub release:
#   curl -fsSL https://raw.githubusercontent.com/tranlynhathao/Dau/main/scripts/get.sh | bash
#
# Checks the download against the release's SHA256SUMS and the app's signature, quits only the
# copy it replaces, and swaps the new app in so a failure leaves the old one in place.
# DAU_DIR picks the folder (default /Applications, or ~/Applications when that is not writable);
# DAU_NO_OPEN and DAU_NO_LINK skip starting the app and linking `dau` into ~/.local/bin.
# One install runs at a time, and an install that died half way is put right by the next one.
set -euo pipefail

repo="https://github.com/tranlynhathao/Dau"
id="com.tranlynhathao.Dau"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# One release for both files, even if a new one is published meanwhile.
tag=$(curl -fsSLI -o /dev/null -w '%{url_effective}' "$repo/releases/latest")
tag=${tag##*/}
case "$tag" in v[0-9]*) ;; *) echo "Could not find the latest release." >&2; exit 1 ;; esac

echo "Downloading Dấu $tag…"
curl -fsSL "$repo/releases/download/$tag/Dau.zip" -o "$tmp/Dau.zip"
curl -fsSL "$repo/releases/download/$tag/SHA256SUMS" -o "$tmp/SHA256SUMS"
(cd "$tmp" && grep ' Dau.zip$' SHA256SUMS | shasum -a 256 -c - >/dev/null) || {
  echo "Dau.zip does not match the release checksum; nothing was installed." >&2
  exit 1
}
mkdir "$tmp/app"
ditto -x -k "$tmp/Dau.zip" "$tmp/app"
new="$tmp/app/Dau.app"
codesign --verify --deep --strict "$new"
[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$new/Contents/Info.plist")" = "$id" ] || {
  echo "The download is not Dấu; nothing was installed." >&2
  exit 1
}

if [ -n "${DAU_DIR:-}" ]; then dir=$DAU_DIR
elif [ -w /Applications ]; then dir=/Applications
else dir="$HOME/Applications"; fi
mkdir -p "$dir"
dest="$dir/Dau.app"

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
trap 'rm -rf "$tmp" "$lock"' EXIT

# A run that died between the two renames below left the old app aside: put it back first.
if [ ! -e "$dest" ] && [ -e "$dir/.Dau.app.old" ]; then mv "$dir/.Dau.app.old" "$dest"; fi

# Quit the copy being replaced, found by the exact path of its executable (the path is not a
# pattern), and wait until it is gone. Dấu treats this signal as an ordinary quit.
exe=$(printf '%s' "$dest/Contents/MacOS/Dau" | sed 's/[][\\.*^$+?(){}|]/\\&/g')
pid=$(pgrep -f "^$exe\$" || true)
if [ -n "$pid" ]; then
  echo "Quitting the running Dấu…"
  kill -TERM $pid 2>/dev/null || true
  for _ in $(seq 50); do kill -0 $pid 2>/dev/null || break; sleep 0.1; done
  if kill -0 $pid 2>/dev/null; then
    echo "Dấu is still running; quit it from the menu bar and run this again." >&2
    exit 1
  fi
fi

# Swap: the new app next to the old one, then two renames; the old one comes back on failure.
rm -rf "$dir/.Dau.app.new" "$dir/.Dau.app.old"
ditto "$new" "$dir/.Dau.app.new"
if [ -e "$dest" ]; then mv "$dest" "$dir/.Dau.app.old"; fi
if mv "$dir/.Dau.app.new" "$dest"; then
  rm -rf "$dir/.Dau.app.old"
else
  if [ -e "$dir/.Dau.app.old" ]; then mv "$dir/.Dau.app.old" "$dest"; fi
  echo "Could not put the new app in place; the old one is unchanged." >&2
  exit 1
fi

if [ -z "${DAU_NO_LINK:-}" ]; then
  mkdir -p "$HOME/.local/bin"
  rm -f "$HOME/.local/bin/dau"
  ln -s "$dest/Contents/Resources/bin/dau" "$HOME/.local/bin/dau"
fi
[ -z "${DAU_NO_OPEN:-}" ] && open "$dest"
cat <<MSG

Dấu $tag is installed in $dir and running (the V / E letter in the menu bar).
Allow it in System Settings → Privacy & Security → Accessibility.
After an update, turn Dấu off and on again in that list.
The \`dau\` command is in ~/.local/bin.
MSG
