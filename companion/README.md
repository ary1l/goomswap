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
  character names and your Windows user name left out) and **Report a problem** (a GitHub issue with them filled in).
- **Set up** (Home, or drop your Ashita folder on the window): checks debuff, puts LuAshitacast, GoomSwap (and
  goomui, if ticked) in, adds the missing `/addon load` lines to the startup script your boot config names (it asks
  first and keeps a copy beside it), and adds a job file from `examples` for each character folder (never over one).
- **Characters** also shows each game folder's health: GoomSwap or goomui older than the newest, goomui's icons missing.
- **Update** shows when GoomSwap, [goomui](https://github.com/ary1l/goomui) or LuAshitacast has a newer version
  (LuAshitacast: the one GoomSwap is tested with, Thorny's own, unchanged; a newer one you have is left alone; replaced
  files in `luashitacast\luashitacast-backup\<old version>`). One click downloads
  it from GitHub and puts it in each game folder the app knows: GoomSwap's `common` and `examples` (replaced files
  kept in `luashitacast\goomswap\backup\<old version>`), goomui where it is installed (`addons\goomui`; replaced
  files in `config\addons\goomui\backup\<old version>`). Connected games reload both, and the app restarts if it
  changed. Job files, settings, hotbars and icons already there are not touched. Where goomui has no icons, it puts
  in goomui's icon set (`goomui_icons.zip` on goomui's `icons-2` pre-release) in `config\addons\goomui\icons`; a
  set of your own there is left alone.
- **On top** keeps the window over a windowed/borderless game. Theme, font and **Scale** are in the Editor menu.
- **Hotbars** (with [goomui](https://github.com/ary1l/goomui)): that character's goomui bars. Drag a spell, ability,
  weapon skill, item, macro or GoomSwap mode onto a slot (or click it, then a slot); drag a slot onto another to swap;
  right-click to clear. **Edits** picks the layer (palette, job, all jobs); a slot's entry in a layer over it is taken
  out (a move, as goomui does). **Add crossbar** (no crossbar yet) adds goomui's controller crossbar; its controller
  and buttons are set in game (`/goomui` > Hotbars > Crossbar). goomui picks the change up in game within 2 s
  (`/goomui hb undo` undoes it); a change made in game meanwhile is merged with it. **Undo** here works only while
  the file is as the app left it. Click a slot to edit its lines (commands), target, label and key below the grid. Pet slots and shared
  macros stay in game (`/goomui` > Hotbars). Needs this
  release's `common\` in game once (its item data gains the hotbar fields).

## Good to know

- Listens on `127.0.0.1:24250` only. The one call out: the update check asks GitHub for GoomSwap's and goomui's newest releases
  (at start and every 6 hours; off in the **Log**). Nothing about you or your files is sent.
- Game and app prove they share the link key (`%APPDATA%\goomswap-companion\link.key`, never sent) before anything
  else. Update the app and `common\` together.
- The game runs only the app's own commands (`/lac reload`, `/lac load`, `/lac pack` (run as Pack), `/gcbuild`, `/gcbar on`,
  `/gcimport`). A **Drop** waits for your OK in game (60 s).
- Built with [LÖVE](https://love2d.org) 11.5 (zlib: `app\LOVE-license.txt`) and
  [cimgui-love](https://codeberg.org/apicici/cimgui-love) (MIT: `app\cimgui-love-LICENSE.md`).

Source: `src\` (`link.lua`, `shim\`, `hotbars.lua`, `update.lua`, `setup.lua`, `main.lua` loads `common\gcedit.lua`); build: [maintainers](build/README.md).
