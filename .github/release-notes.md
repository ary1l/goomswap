## GoomSwap 0.98.1

A security and clean-up update. Nothing changes in how GoomSwap swaps gear.

**Security**
- Updates for GoomSwap and goomui install only when the release carries the owner's signature.
- Fixed downloads (LuAshitacast, Tourist pictures) are pinned and checked against known hashes; every download uses Windows' own curl.
- Hotbar files and tHotBar imports are read as plain data, never run.
- Importing a shared hotbar layout first lists what it holds: what you can't use and why, and the slots that run their own command lines.
- SECURITY.md now says exactly what goes over the network (bug reports, the daily version check) and where updates come from.

**Changed**
- **GoomSwap.exe is gone.** GoomSuite.exe deletes it when it starts. If your app is 0.98.0.7 or older, open `companion\app\GoomSuite.exe` once after this update, and point any shortcut at GoomSuite.exe.
- Home: **Check for updates now** turns into **Update now** when an update is ready, and also reloads in game whatever changed since each game loaded it.

**Fixed**
- The app's DecentWarp reload after an update now goes through in game.
- DecentWarp .20 (opt in on Home): an event skip retries the warp only on the game's own "Event skipped." line, not on a player's chat.
