# Changelog

## 1.0.0 (unreleased)

First release. What GoomSwap does and how to install it: [README](README.md).

Since the last pre-release build:

- Companion app: a GearSwap file dropped on the window imports with no game running (the app runs `/gcimport`
  itself). Selindrile's `_Gear.lua` files are accepted, and their `<Name>-Items.lua` comes along.
- The game's item data for the app now holds log names, so the app's imports match names as the game's do. The game
  makes the data again once after this update.
- Editor: Backups shows your `EditorBackupKeep`, not always 3.
- `/gchelp` starts with GoomSwap's version.
- README trimmed; docs brought up to date with the code.
