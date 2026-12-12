# GoomSwap companion app

[← Back to the README](../README.md)

The set editor (`/gcedit`) in its own window, outside the game. Windows 64-bit, nothing to install.

![The companion app](../docs/companion.png)

## Set up

1. Run `companion\app\GoomSuite.exe` (or copy the `app` folder anywhere).
2. Have the same release's `common\` in your game ([Install](../README.md#install)), then `/lac reload`.
3. Game and app find each other within a few seconds, in either order. `/gcapp` says if connected; `/gcapp off` /
   `on` stops / starts the link.

## Use

- One button per character on the top strip (green dot: connected). Ctrl+Tab: next.
- Everything works as in `/gcedit`. **Save** (Ctrl+S) writes the file; the game reloads it.
- **No game running:** edit and save from the last data the app kept; the game uses the file from its next
  `/lac reload`. **Reload in game** appears when the game connects.
- **Drop a GearSwap file** on the window: it is imported as a draft ([/gcimport](../docs/gcimport.md)). The character
  needs one login with GoomSwap loaded and the app open first.
- **Home** (the mascot's face, far left): Goomy, Shiny Goomy, Meeble or Daifuku (the theme's, or pick one), the
  release notes, the characters, updates. **Copy diagnostics** (versions, game folders, the link, recent notes;
  character names, your Windows user name and folder paths left out) and **Report a problem** (a GitHub issue with them filled in).
- **Set up** (Home, or drop your Ashita folder on the window): checks debuff, puts LuAshitacast, GoomSwap (and
  goomui, if ticked) in, adds the missing `/addon load` lines to the startup script your boot config names (it asks
  first and keeps a copy beside it), and adds a job file from `examples` for each character folder (never over one).
- **Characters** also shows each game folder's health: GoomSwap or goomui behind, goomui's pictures missing.
- **Updates** (Home): **Check for updates now**, or every 15 minutes to 12 hours; **Install updates automatically**
  (game reloads wait for **Reload in game now**). **Update now** puts the newest GoomSwap (`common`, `examples`),
  [goomui](https://github.com/ary1l/goomui) (where installed), its pictures and LuAshitacast (the version GoomSwap is
  tested with) in each game folder the app knows, keeps the replaced files (in `backup` folders, named
  in the app's notes), reloads connected games and restarts the app if it changed. Job files, settings and hotbars are not touched.
  Tick **DecentWarp** to have it put in and kept up to date too.
- **On top** keeps the window over a windowed / borderless game. Theme, font and **Scale**: Home > Look.
- **Hotbars** (with [goomui](https://github.com/ary1l/goomui)): that character's goomui bars. Drag a spell, ability,
  weapon skill, item, macro or GoomSwap mode onto a slot; drag slot to slot to swap; right-click to clear. Click a
  slot to edit its lines, target, label and key. **Edits** picks the layer (palette, job, all jobs). goomui picks the
  change up within 2 s (`/goomui hb undo` undoes it); edits made in game meanwhile are merged. Pet slots and shared
  macros stay in game.

## Good to know

- Listens on `127.0.0.1:24250` only. It calls out to GitHub for updates (what's newest, then the downloads), and to
  GoomSuite's relay for **Report a problem** and version info. Nothing else about you or your files is sent.
- **Send version info** (Home, on by default): once a day, the app, GoomSwap and goomui versions, the channel (stable,
  dev or alpha), a random ID made on this PC and the optional name you type. No character names, account or address.
- Game and app prove they share the link key (`%APPDATA%\goomswap-companion\link.key`, never sent) before anything
  else. Update the app and `common\` together.
- The game runs only the app's own commands (`/lac reload`, `/lac load`, `/lac pack` (run as Pack), `/gcbuild`, `/gcbar`,
  `/gcimport`, and `/addon reload goomui` / `luashitacast` after an update). A **Drop** waits for your OK in game (60 s).
- Built with [LÖVE](https://love2d.org) 11.5 (zlib: `app\LOVE-license.txt`) and
  [cimgui-love](https://codeberg.org/apicici/cimgui-love) (MIT: `app\cimgui-love-LICENSE.md`).

Source: `src\` (`link.lua`, `shim\`, `hotbars.lua`, `update.lua`, `setup.lua`, `main.lua` loads `common\gcedit.lua`); build: [maintainers](build/README.md).
