# GoomSwap Companion

[← Back to the README](../README.md)

The set editor (`/gcedit`) in its own window, outside the game, so it doesn't cover the game while you trade or
sort. It is the in-game editor itself: the app runs GoomSwap's own editor files from your game's folder. Windows,
64-bit; nothing to install: unzip and run.

## Set up (once)

1. Download [GoomSwap-Companion-win64.zip](https://github.com/ary1l/goomswap/raw/main/companion/GoomSwap-Companion-win64.zip)
   and unzip it anywhere.
2. Update GoomSwap's `common\` folder from this repository (as in [Install](../README.md#install)): the app needs
   the newest files, which hold the game's side of its link. Then in game: `/lac reload` (or log in).
3. Run `GoomSwap Companion.exe` (keep the DLLs beside it). Start the game and the app in either order: they find
   each other by themselves within a few seconds. `/gcapp off` stops the link for that game session (`/gcapp on`
   starts it again); `/gcapp` alone says whether it is connected.

## Use

- Each character with a GoomSwap job file loaded gets a button on the top strip; click one to edit it. Several boxed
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

- In game, `common\gclink.lua` connects to the app by itself, without ever blocking the game
  (non-blocking winsock over LuaJIT FFI). It sends what the editor reads from the game, each part when it changes,
  as a line of Lua data (`common\gcserial.lua`), and does what the app asks: Save's reload, bag moves, `/lac gear`.
- The app ([LÖVE](https://love2d.org) 11.5 with [cimgui-love](https://codeberg.org/apicici/cimgui-love)):
  `link.lua` keeps each character's world (and saves it, for no-game editing); `shim\` stands in for Ashita,
  LuAshitacast and GoomSwap over that world, with an Ashita-style imgui on cimgui; `main.lua` loads
  `common\gcedit.lua` from the game's folder and draws it.
