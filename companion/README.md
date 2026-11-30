# GoomSwap Companion

[← Back to the README](../README.md)

The set editor (`/gcedit`) in its own window, outside the game, so it doesn't cover the game while you trade or
sort. It is the in-game editor itself: the app runs GoomSwap's own editor files from your game's folder. Windows,
64-bit; nothing to install: unzip and run.

## Set up (once)

1. Copy `common\` (this repository's, or the zip's `GoomSwap files\common`) over
   `<Ashita>\config\addons\luashitacast\common`.
2. In game: `/lac reload`, then `/gcapp on`. It stays on through reloads and job changes, until `/gcapp off` or
   the game closes. `/gcapp` alone says whether it is connected.
3. Run `GoomSwap Companion.exe` (keep the DLLs beside it). Start the game and the app in either order: they find
   each other within a few seconds.

## Use

- Each character with `/gcapp on` gets a button on the top strip; click one to edit its job file. Several boxed
  characters can be connected at once.
- Sets, rules, Bags, settings: everything works as in `/gcedit`. **Save** writes the file; the game reloads it and
  the app reopens where you were.
- **No game running:** the app keeps each character's last game data, and with no game it opens the job file from
  that (grey strip buttons: not connected). Edit and Save as usual; the game uses the file from its next
  `/lac reload` or login. When the game connects and its files changed since it loaded them, the orange
  **Reload in game** button reloads them there. Moving gear and other things only the game can do say so.
- The game writes its item data to `luashitacast\goomswap-cache` (again by itself when newer items show up) and
  item icons to `luashitacast\goomswap-icons`, as the app needs them.

The app listens on `127.0.0.1:24250` only (this PC). Nothing is sent anywhere else.

## How it works

- In game, `common\gclink.lua` (on with `/gcapp on`) connects to the app without ever blocking the game
  (non-blocking winsock over LuaJIT FFI). It sends what the editor reads from the game, each part when it changes,
  as a line of Lua data (`common\gcserial.lua`), and does what the app asks: Save's reload, bag moves, `/lac gear`.
- The app ([LÖVE](https://love2d.org) 11.5 with [cimgui-love](https://codeberg.org/apicici/cimgui-love)):
  `link.lua` keeps each character's world (and saves it, for no-game editing); `shim\` stands in for Ashita,
  LuAshitacast and GoomSwap over that world, with an Ashita-style imgui on cimgui; `main.lua` loads
  `common\gcedit.lua` from the game's folder and draws it.

## Build the zip

`companion/build/build.sh` (bash, curl, python3 and Node.js; Linux or WSL) downloads LÖVE and cimgui-love (pinned by
SHA-256), makes the exe with Goomy as its icon, and zips it with `README.txt` and `common\` into
`companion/build/out/`.

To run from source instead: put cimgui-love's `cimgui` folder and `cimgui.dll` in `companion\`, then
`love companion`.
