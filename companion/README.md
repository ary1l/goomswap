# GoomSwap companion app

[← Back to the README](../README.md)

The set editor (`/gcedit`) in its own window, outside the game, so it doesn't cover the game while you trade or
sort. It is the in-game editor itself: the app runs GoomSwap's own editor files from your game's folder. Windows,
64-bit; nothing to install.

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
  seen yet). **On top** keeps the window over the game (a windowed or borderless game).
- **Characters** (on the strip): every character, its game (an amber dot: connected but quiet for 15 s, as a
  minimized or frozen game), its job file and what it needs (unsaved edits, a reload in game); Open, Reload in game,
  Forget. Esc closes it. Ctrl+F: the set list's find box.
- Drop a GearSwap job file on the window: the app asks where its draft opens, **In the app** or **In game**; then it
  is copied into the open character's folder as `<Name>_<JOB>.lua` (the job from its name, else the character's) and
  `/gcimport` runs in its game ([From GearSwap](../docs/gcimport.md)). Either way Save makes it the job's file.

## Profiles: sets shared with friends

**Profiles** (on the strip) is a folder of job files you and your friends share through a cloud app each of you
already syncs: no server, no accounts beyond that app's.

1. **Pick the folder.** The app lists the cloud folders it finds on this PC (OneDrive first: it comes with Windows;
   then Dropbox, Google Drive), or type any folder. It makes `GoomSwap Profiles` there, one folder per job, and starts
   it with GoomSwap's example for every job.
2. **Share it** with your friends from your cloud app (its Share). Once it syncs on their PC, they pick the same
   folder in their app.
3. **Open as draft** on any profile: it opens in the editor as a draft for the open character. To fill shows the gear
   you lack; Save makes it your `<JOB>.lua` (the old one kept as a backup). Another job's profile is written as that
   job's file (no reload).
4. **Share** yours: the open character's job file, as saved, under a title and a nickname. Character names never leave:
   yours becomes `Me`, your other characters' and any in its `HUDOwners` or `MyBoxes` settings `Box1`, `Box2`...: in
   comments, in a setting or string that is just a name, and in chat commands (`/ms sendto ...`). Gear, spells and
   code stay as they are. The panel lists the names it leaves out before you share.

Each profile is a plain file (`<JOB>\<By> - <Title>.lua`, a short header, then the job file), so a friend without
the app can use one too: drop the header lines and save it as their `<JOB>.lua`.
- Sets, rules, Bags, settings: everything works as in `/gcedit`. **Save** writes the file; the game reloads it and
  the app reopens where you were.
- **No game running:** the app keeps each character's last game data, and with no game it opens the job file from
  that (grey strip buttons: not connected; an amber bar says so). Edit and Save as usual; the game uses the file from its next
  `/lac reload` or login. When the game connects and its files changed since it loaded them, the orange
  **Reload in game** button reloads them there. Moving gear and other things only the game can do say so.
- The game writes its item data to `luashitacast\goomswap-cache` (again by itself when newer items show up) and
  item icons to `luashitacast\goomswap-icons`, as the app needs them.

## Good to know

- The app listens on `127.0.0.1:24250` only (this PC). Nothing is sent anywhere else. A connection that doesn't
  start like a game's (a web page's request, say) is closed at once, and the game runs only LuaAshitacast's own
  commands (`/lac ...`) from the app.
- Closing with unsaved edits warns once; close again to quit without them. Switching character with unsaved edits
  is blocked: save or undo first.
- A rule's "conditions hold now" says "checked in game" here: the app can't test them live.
- Behind the game, or left alone for a moment, it draws about 20 frames a second, to stay light.
- Built with [LÖVE](https://love2d.org) 11.5 (zlib licence: `app\LOVE-license.txt`) and
  [cimgui-love](https://codeberg.org/apicici/cimgui-love) (MIT: `app\cimgui-love-LICENSE.md`).

## How it works

- In game, `common\gclink.lua` connects to the app by itself, without ever blocking the game
  (non-blocking winsock over LuaJIT FFI; its work is spread over frames). It sends what the editor reads from the
  game, each part when it changes, as a line of Lua data (`common\gcserial.lua`), and does what the app asks:
  Save's reload, bag moves, `/lac gear`.
- The app's source is in `src\`: `link.lua` keeps each character's world (and saves it, for no-game editing);
  `shim\` stands in for Ashita, LuAshitacast and GoomSwap over that world, with an Ashita-style imgui on cimgui;
  `main.lua` loads `common\gcedit.lua` from the game's folder and draws it. `build\` makes the exe
  ([maintainers](build/README.md)).
