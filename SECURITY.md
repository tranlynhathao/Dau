# Security

Dấu reads every key press to type Vietnamese, so it is held to a higher bar than an ordinary app. This page says what it does with that access, what it guards against, and how to report a problem.

## What Dấu can see and do

- It watches key presses and mouse clicks through a macOS event tap, which needs Accessibility access.
- It types by sending key events (backspaces and Unicode text) to the focused app.
- It has no network code. Nothing typed leaves the Mac.
- It keeps only the word being typed and up to 256 characters before it, in memory, and forgets them on a click, an arrow key, an app switch or sleep.

## What it guards against

- **Password fields.** macOS turns on Secure Input there and hands no keys to Dấu. Dấu never tries to get around this.
- **The key log.** Off unless switched on from the menu (a dot shows in the menu bar while it records). It records only keys Dấu works on, never in password managers, stops at 256 KB, is readable only by your account, and is deleted after 5 minutes, when switched off, or when Dấu quits. The `dau` command cannot switch it on.
- **Other programs.** The `dau` command talks to the app through a distributed notification that any local program can post. Because of that, it only accepts harmless commands: mode changes, reloading the English word list, and quitting.
- **Failed typing.** Every event of a fix is made before the original key is held back; if one cannot be made, the key goes through untouched and the word is forgotten.
- **Downloads.** `scripts/get.sh` checks `Dau.zip` against the release's `SHA256SUMS` and the app's signature before installing, and swaps the app in so a failure leaves the old one in place.

## Known limits

- Release builds are signed ad hoc, not with an Apple Developer ID, and are not notarized. Each update has a new signature, so macOS asks for Accessibility again; this is deliberate, so that no other app with the same bundle id can inherit the grant.
- Builds made with `scripts/install.sh` are signed so that the grant survives rebuilds. Any app signed with the same bundle id would match that grant, so use those builds only on your own Mac.
- Some web pages build password boxes that do not turn on Secure Input. Dấu cannot tell those apart from other text fields.

## Reporting a vulnerability

Please do not open a public issue. Use GitHub's private vulnerability reporting on this repository (Security → Report a vulnerability), with the macOS version, the Dấu version (About in the menu) and the steps to reproduce. You can expect a reply within a week.
