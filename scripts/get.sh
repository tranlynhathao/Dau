#!/bin/bash
# Install or update Dấu from the latest GitHub release:
#   curl -fsSL https://raw.githubusercontent.com/tranlynhathao/Dau/main/scripts/get.sh | bash
set -euo pipefail

url="https://github.com/tranlynhathao/Dau/releases/latest/download/Dau.zip"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

echo "Downloading Dấu…"
curl -fsSL "$url" -o "$tmp/Dau.zip"
ditto -x -k "$tmp/Dau.zip" "$tmp"
codesign --verify --deep --strict "$tmp/Dau.app"

if [ -w /Applications ]; then dir=/Applications; else dir="$HOME/Applications"; mkdir -p "$dir"; fi
if pgrep -x Dau >/dev/null; then
  echo "Quitting the running Dấu…"
  pkill -x Dau || true
  sleep 1
fi
rm -rf "$dir/Dau.app"
ditto "$tmp/Dau.app" "$dir/Dau.app"

mkdir -p "$HOME/.local/bin"
ln -sf "$dir/Dau.app/Contents/Resources/bin/dau" "$HOME/.local/bin/dau"

open "$dir/Dau.app"
cat <<MSG

Dấu is installed in $dir and running (the V / E letter in the menu bar).
Allow it in System Settings → Privacy & Security → Accessibility.
After an update, turn Dấu off and on again in that list.
The \`dau\` command is in ~/.local/bin.
MSG
