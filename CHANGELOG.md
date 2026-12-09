# Changelog

## Unreleased

- `as` and `its` are written `á` and `ít` at the start of a line and after an English term (`cái harness á`, `model ít tham số`); since 0.1.1 they turned English unless the word before carried a Vietnamese mark. They are still English inside English prose (`it is as`, `it has its own`), and `ass` always gives `as`.
- A word that ends in c, ch, p or t without a tone, its marks made by doubled vowels alone, is written as typed: `deep`, `root`, `keep` and `meet` no longer turn into `dêp`, `rôt`, `kêp` and `mêt`, and `data` stays `data` after a Vietnamese word (0.1.1 wrote `chạy dât`). Words made with `w` or `dd` are as before (`đat`, `rưc`). The tone can still be added: `vieet`, space, backspace, `j` gives `việt`.
- A word written as English turns Vietnamese when it is typed again: go back into it, delete some of it and type the same keys (`bánh test`, delete `st`, type `st`: `bánh tét`; `it is as`, delete `s`, type `s`: `it is á`).
- After backspacing into an earlier word, English or Vietnamese is read from the text now before the cursor, not from words that were deleted (`it`, deleted, then `has`: `há`).
- Letters that run on past the longest known word go straight to the application: time and memory per key no longer grow with the run (0.1.1 kept every key of it), and Dấu remembers at most 256 characters before the cursor.
- A held ⌥. switches once instead of once per repeat, and the switch is recorded for the application the key was pressed in, also when another one is in front by the time the menu updates.
- Key log: a line that would pass 256 KB is not written (0.1.1 passed the limit by up to one line), and at most 64 lines wait for the disk.
- SIGTERM quits Dấu the ordinary way, so the key log is deleted then as well.
- The Telex engine holds a word as bytes and small numbers instead of strings, keeps what it worked out for one key for the next, and compares what is on screen with what should be there byte by byte where the text allows it: engine time per key about 8 times lower (2.6 → 0.3 µs, `dau bench`), and all of Dấu's work on a key about 3.5 times lower (3.2 → 0.8 µs in terminals and editors, 3.7 → 1.0 µs elsewhere, `Dau --bench`). Neither number includes the delivery of events by macOS. What is typed does not change.
- Mouse drags no longer pass through Dấu: macOS waited for it on every movement of the pointer while a button was held. The word is forgotten when the button goes down, as before, and again when it comes up.
- Text that another tool sends as one key event is no longer cut to its first four UTF-16 units when a word has to be put right before it (`test` shown as `tét`, then the text): up to 32 units are read, and longer text goes on as the event it came in.
- `Dau --bench [rounds]` times the whole decision for a key on made-up key events, without watching the keyboard, and checks that the events it would send leave on screen what the engine expects. `dau bench [rounds]` also prints the mean.
- install.sh and get.sh: one install at a time, with a lock that is taken over when its owner is gone; an app left aside by an interrupted run is put back before anything is removed; the running copy is found by the exact path of its executable. install.sh swaps the build in with rollback, as get.sh does. `scripts/test-get.sh` tries get.sh offline against the files in `dist/`.

## 0.1.1 - 2026-12-08

- Keys are handled on a thread of their own at the highest priority, so an open menu or an app switch never delays a key.
- The Telex engine works out each word once per key: engine time per key about 3 times lower (6.5 → 2.2 µs, measured by `dau bench`, not including event delivery).
- Fixes in terminals and code editors skip the empty character OpenKey types for browser suggestion boxes: two events fewer per fix.
- Memory: the menu is built only while open; Dấu uses about 12 MB, close to an empty menu bar app (11 MB).
- `dau bench` measures the time per key press.
- Words that are both English and Vietnamese (is/í, of/ò, has/há) follow the words before them, instead of always turning English; words in ~/.config/dau/english.txt are always English.
- An independent test corpus of 234 hand-written Vietnamese words, with Telex keys derived from Unicode decomposition rather than from Dấu's own tables.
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
