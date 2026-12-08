# Changelog

## Unreleased

- Keys are handled on a thread of their own at the highest priority, so an open menu or an app switch never delays a key.
- The Telex engine works out each word once per key (about 3 times faster: 6.5 → 2.2 µs per key).
- Fixes in terminals and code editors skip the empty character OpenKey types for browser suggestion boxes: two events fewer per fix.
- Memory: the menu is built only while open; Dấu uses about 12 MB, close to an empty menu bar app (11 MB).
- `dau bench` measures the time per key press.

## 0.1.0 - 2026-12-08

First public release.

- Telex typing straight into applications from the menu bar, without marked text.
- Free tone placement, `w` for ư, automatic ươ after ư, double-key cancel, `z` to remove a tone.
- Backspacing into a finished word lets it take marks again; a mistyped word recovers after its mistake is deleted.
- English words kept as typed, with a user word list in `~/.config/dau/english.txt`.
- Vietnamese or English remembered per application, toggled with ⌥. ; old or new tone placement.
- `dau` command for Neovim, tmux and scripts (mode changes only).
- Opt-in key log for bug reports, switched from the menu only, private to the user, off and deleted after 30 minutes.
- Universal build (Apple silicon and Intel), macOS 13 or later.
