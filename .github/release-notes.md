## GoomSwap 0.98.1

A security and clean-up update. Nothing changes in how GoomSwap swaps gear.

**Security**
- Public updates are checked against the owner's signature before they install.
- Fixed downloads (LuAshitacast, Tourist pictures) are pinned and checked against known hashes; every download uses Windows' own curl.
- Hotbar files and tHotBar imports are read as plain data, never run.
- A shared hotbar layout that runs its own command lines says so before you use it.
- SECURITY.md now says exactly what goes over the network (bug reports, the daily version check) and where updates come from.

**Changed**
- **GoomSwap.exe is gone.** GoomSuite.exe deletes it when it starts. If your app is 0.98.0.7 or older, open `companion\app\GoomSuite.exe` once after this update, and point any shortcut at GoomSuite.exe.
- Home: **Check for updates now** turns into **Update now** when an update is ready.
- DecentWarp .20 (opt in on Home): an event skip retries the warp only on the game's own "Event skipped." line, not on a player's chat.
