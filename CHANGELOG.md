# Changelog

## 0.1.1 - 2026-12-08

- Keys are handled on a thread of their own at the highest priority, so an open menu or an app switch never delays a key.
- The Telex engine works out each word once per key: engine time per key about 3 times lower (6.5 → 2.2 µs, measured by `dau bench`, not including event delivery).
- Fixes in terminals and code editors skip the empty character OpenKey types for browser suggestion boxes: two events fewer per fix.
- Memory: the menu is built only while open; Dấu uses about 12 MB, close to an empty menu bar app (11 MB).
- `dau bench` measures the time per key press.
- Words that are both English and Vietnamese (is/í, of/ò, has/há) follow the words before them, instead of always turning English; words in ~/.config/dau/english.txt are always English.
- An independent test corpus of about 300 hand-written Vietnamese words, with Telex keys derived from Unicode decomposition rather than from Dấu's own tables.
- Switching apps or modes updates settings and forgets the word in one step; ⌥. takes effect on the next key.
- A fix is sent only if every event for it could be made; otherwise the key goes through untouched.
- A held, repeating key is typed as is ("aaaa", not "âaa").
- The word is forgotten after sleep or a session switch; losing Accessibility shows "!" and Dấu waits for it again.
- Words longer than 16 keys are typed as is.
- Key log: 5 minutes instead of 30, only keys Dấu works on, never in password managers, at most 256 KB, deleted when Dấu quits.
- get.sh checks the release checksum and bundle id, quits only the copy it replaces, and swaps the app in with rollback; install.sh stops if the running copy does not quit.
- SECURITY.md; GitHub Actions pinned to a commit.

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
