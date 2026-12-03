# GoomSwap companion app

[← Back to the README](../README.md)

The set editor (`/gcedit`) in its own window, outside the game, so it doesn't cover the game while you trade or
sort. It is the in-game editor itself: the app runs GoomSwap's own editor files from your game's folder. Windows,
64-bit; nothing to install.

![The companion app: a button per boxed character, then the set editor (names pixelated)](../docs/companion.png)

## Set up (once)

1. It comes with GoomSwap: `companion\app\GoomSwap.exe` in this repository, with the DLLs it needs beside it
   ([what each file is](app/README.md)). Run it from there, or copy the `app` folder anywhere.
2. Have GoomSwap's newest `common\` in your game (as in [Install](../README.md#install)): the game's side of the
   app's link is in it. Then in game: `/lac reload` (or log in).
3. Start the game and the app in either order: they find each other by themselves within a few seconds.
   `/gcapp off` stops the link for that game session (`/gcapp on` starts it again); `/gcapp` alone says whether it
   is connected.

## Use

- Each character with a GoomSwap job file loaded gets a button on the top strip (a green dot: connected; its job in
  the job's colour); click one to edit it, or Ctrl+Tab to the next. Several boxed characters can be connected at
  once. Before any has connected, a card with Goomy says what the app is waiting for.
- Unsaved edits show at the strip's right (and a `*` in the title): click it or press Ctrl+S for Save's review.
  What the app says pops up at the bottom right for a few seconds; **Log** keeps the last 30 (red: a problem not
  seen yet). **On top** keeps the window over the game (a windowed or borderless game). The theme button (named for
  the theme in use) opens the editor's theme list right there (hover a theme to preview it); `meeble` adds a Meeble
  and its belt's stitching, `daifuku` a Grape Daifuku +1 and grape stitching.
- The Editor menu's app lines: the font and its size, and **Scale** (the editor's room, card sizes and corners,
  80-150%).
- **Characters** (on the strip): every character, its game (an amber dot: connected but quiet for 15 s, as a
  minimized or frozen game), its job file and what it needs (unsaved edits, a reload in game); Open, Reload in game,
  Forget. Esc closes it. Ctrl+F: the set list's find box.
- Drop a GearSwap file on the window (a job file, or Selindrile's `_Gear.lua`): it is copied into the open
  character's folder as `<Name>_<JOB>.lua` (the job from its name, else the character's), with Selindrile's
  `<Name>-Items.lua` if it is beside it, and `/gcimport` makes a draft of it ([From GearSwap](../docs/gcimport.md)).
  With the game running the app asks where the draft opens, **In the app** or **In game**; with no game, the app
  imports it itself. Save makes it the job's file. The character needs one Ashita login first, with a GoomSwap job
  file loaded and the app open: that gives the app the character, its folder and the game's item data, which an
  import checks the gear against. From then on, no game is needed.
- Sets, rules, Bags, settings: everything works as in `/gcedit`. **Save** writes the file; the game reloads it and
  the app reopens where you were.
- **No game running:** the app keeps each character's last game data, and with no game it opens the job file from
  that (grey strip buttons: not connected; an amber bar says so). Edit and Save as usual; the game uses the file from its next
  `/lac reload` or login. When the game connects and its files changed since it loaded them, the orange
  **Reload in game** button reloads them there. Moving gear and other things only the game can do say so.
- The game writes its item data to `luashitacast\goomswap-cache` (again by itself when newer items show up, or when a GoomSwap update changes what it holds) and
  item icons to `luashitacast\goomswap-icons`, as the app needs them.

## Good to know

- The app listens on `127.0.0.1:24250` only (this PC). Nothing is sent anywhere else.
- Game and app check each other before anything else crosses: each proves it holds the app's link key
  (`%APPDATA%\goomswap-companion\link.key`, made on the app's first run; never sent) by answering the other's random
  challenge. A program that isn't GoomSwap gets nothing from the game and can't steer it or the app. Update the app
  and `common\` together: an older one on either side fails the check and says so.
- From the app the game runs only the app's own commands (`/lac reload`, `/lac load`, `/lac pack`, and `/gcbuild`,
  `/gcbar on`, `/gcimport`), never others. A **Drop** waits for its OK in game (60 s), in a small window (**Drop** or
  **Keep**) or `/gcapp drop`: dropped gear is gone for good.
- Closing with unsaved edits warns once; close again to quit without them. Switching character with unsaved edits
  is blocked: save or undo first.
- A rule's "conditions hold now" says "checked in game" here: the app can't test them live.
- Behind the game, or left alone for a moment, it draws about 20 frames a second, to stay light.
- Built with [LÖVE](https://love2d.org) 11.5 (zlib licence: `app\LOVE-license.txt`) and
  [cimgui-love](https://codeberg.org/apicici/cimgui-love) (MIT: `app\cimgui-love-LICENSE.md`).

## How it works

- In game, `common\gclink.lua` connects to the app by itself, without ever blocking the game
  (non-blocking winsock over LuaJIT FFI; its work is spread over frames). It sends what the editor reads from the
  game, each part when it changes, as a line of data (`common\gcserial.lua`: read by a parser, never run), after the
  handshake (`common\gclinkauth.lua`), and does what the app asks: Save's reload, bag moves, `/lac gear`.
- The app's source is in `src\`: `link.lua` keeps each character's world (and saves it, for no-game editing);
  `shim\` stands in for Ashita, LuAshitacast and GoomSwap over that world, with an Ashita-style imgui on cimgui;
  `main.lua` loads `common\gcedit.lua` from the game's folder and draws it. `build\` makes the exe
  ([maintainers](build/README.md)).
