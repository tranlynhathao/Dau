#!/bin/bash
# Tries scripts/get.sh without the network: `curl` is replaced by a stand-in that serves the
# release files in dist/ (make them first with scripts/package.sh VERSION). Each case installs
# into a folder of its own, starts nothing and links nothing.
set -uo pipefail
cd "$(dirname "$0")/.."
[ -f dist/Dau.zip ] && [ -f dist/SHA256SUMS ] || { echo "dist/ is empty: run scripts/package.sh VERSION first" >&2; exit 2; }

work=$(mktemp -d) && [ -d "$work" ] || { echo "no temporary folder: nothing was tried" >&2; exit 2; }
trap 'rm -rf "$work"' EXIT
mkdir "$work/bin"
cat > "$work/bin/curl" <<SHIM
#!/bin/bash
# Stand-in for curl: the latest release is v0.0.0-test, its files are those in dist/.
out=""; url=""
while [ \$# -gt 0 ]; do
  case "\$1" in
    -o) out="\$2"; shift ;;
    -w) shift ;;
    -*) ;;
    *) url="\$1" ;;
  esac
  shift
done
case "\$url" in
  */releases/latest) printf '%s' "https://example.invalid/releases/tag/v0.0.0-test" ;;
  */Dau.zip) cp "$PWD/dist/Dau.zip" "\$out" ;;
  */SHA256SUMS) cp "$PWD/dist/SHA256SUMS" "\$out" ;;
  *) exit 22 ;;
esac
SHIM
chmod +x "$work/bin/curl"

fail=0
check() {  # check "what" command…
  local what=$1; shift
  if "$@"; then echo "ok    $what"; else echo "FAIL  $what"; fail=1; fi
}
get() { DAU_DIR="$1" DAU_NO_OPEN=1 DAU_NO_LINK=1 PATH="$2$work/bin:$PATH" bash scripts/get.sh >"$work/out" 2>&1; }
version() { /usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$1/Dau.app/Contents/Info.plist" 2>/dev/null; }
clean() { [ -z "$(ls -A "$1" | grep -v '^Dau\.app$')" ]; }  # nothing but the app is left behind

d="$work/fresh"; mkdir "$d"
check "fresh install" get "$d" ""
check "  the app is there and signed" codesign --verify --deep --strict "$d/Dau.app"
check "  nothing else is left in the folder" clean "$d"

check "update over an installed copy" get "$d" ""
check "  nothing else is left in the folder" clean "$d"

mkdir "$work/nomv"
cat > "$work/nomv/mv" <<'SHIM'
#!/bin/bash
# Fails only when the new app is moved into place.
case "$1" in *.Dau.app.new) exit 1 ;; esac
exec /bin/mv "$@"
SHIM
chmod +x "$work/nomv/mv"

# The old app was moved aside and the run died. The next run cannot put the new one in place
# either: the old app must be where it was, not deleted with the leftovers.
d="$work/halfway"; mkdir "$d"
get "$d" ""; mv "$d/Dau.app" "$d/.Dau.app.old"; touch "$d/.Dau.app.old/MARK"
check "after an install that died between the renames, a failing run…" bash -c '! DAU_DIR="$1" DAU_NO_OPEN=1 DAU_NO_LINK=1 PATH="$2/nomv:$2/bin:$PATH" bash scripts/get.sh >/dev/null 2>&1' _ "$d" "$work"
check "  …still leaves the old app in place" test -e "$d/Dau.app/MARK"
check "  and a working run then installs over it" get "$d" ""
check "  nothing else is left in the folder" clean "$d"

d="$work/rollback"; mkdir "$d"
get "$d" ""; touch "$d/Dau.app/MARK"
check "the new app cannot be put in place: get.sh fails" bash -c '! DAU_DIR="$1" DAU_NO_OPEN=1 DAU_NO_LINK=1 PATH="$2/nomv:$2/bin:$PATH" bash scripts/get.sh >/dev/null 2>&1' _ "$d" "$work"
check "  and the old app is back, untouched" test -e "$d/Dau.app/MARK"

d="$work/locked"; mkdir "$d"
sleep 30 & holder=$!
mkdir "$d/.Dau.install.lock"; echo "$holder" > "$d/.Dau.install.lock/pid"
check "another install is running: get.sh refuses" bash -c '! DAU_DIR="$1" DAU_NO_OPEN=1 DAU_NO_LINK=1 PATH="$2/bin:$PATH" bash scripts/get.sh >/dev/null 2>&1' _ "$d" "$work"
check "  and installs nothing" test ! -e "$d/Dau.app"
kill "$holder" 2>/dev/null; wait "$holder" 2>/dev/null
check "a lock left by a run that died is taken over" get "$d" ""
check "  the app is there" test -d "$d/Dau.app"
check "  the lock is gone" test ! -e "$d/.Dau.install.lock"

d="$work/odd (dir)+[1]"; mkdir "$d"
check "a folder name full of pattern characters" get "$d" ""

exit $fail
