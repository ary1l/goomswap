# MeebSwap companion app

[← Back to the README](../README.md)

The set editor (`/meeb edit`) in its own window, outside the game. Windows 64-bit, nothing to install.

![The companion app](../docs/companion.png)

## Set up

1. Run `companion\app\MeebSuite.exe` (or copy the `app` folder anywhere).
2. Have the same release's `common\` in your game ([Install](../README.md#install)), then `/lac reload`.
3. Game and app find each other within a few seconds, in either order. `/meeb app` says if connected; `/meeb app off` /
   `on` stops / starts the link.

## Use

- One button per character on the top strip (green dot: connected). Ctrl+Tab: next.
- Everything works as in `/meeb edit`. **Save** (Ctrl+S) writes the file; the game reloads it.
- **No game running:** edit and save from the last data the app kept; the game uses the file from its next
  `/lac reload`. **Reload in game** appears when the game connects.
- **Drop a GearSwap file** on the window: it is imported as a draft ([/meeb import](../docs/gcimport.md)). The character
  needs one login with MeebSwap loaded and the app open first.
- **Home** (the mascot's face, top right): **Open** on top (Set editor, MeebSwap settings, Hotbars, Characters, Set up,
  Shorthand), then one card with **Characters** (each game's versions, its Reload, and **Reload all**) and **Updates**. The gear at the top right holds **Look**, **Copy diagnostics**
  (versions, game folders and recent notes, without character names or your Windows user name) and **Report a problem**.
- **Report a bug:** the bug at the top right (or Home > gear > **Report a problem**) keeps that moment; pick what it's about,
  say what happened, **Send report to dev**. Sent: app and addon versions, the link, each character's job and file,
  update status, recent notes (**What gets sent** shows it). No character names, GitHub account or email. It's posted as a public issue on the MeebSwap repo.
- **Set up** (Home, or drop your Ashita folder on the window): checks debuff, puts LuAshitacast, MeebSwap (and
  MeebUI, if ticked) in, adds the missing `/addon load` lines to the startup script your boot config names (it asks
  first and keeps a copy beside it), and adds a job file from `examples` for each character folder (never over one).
- **Characters** also shows each game folder's health: MeebSwap or MeebUI behind, MeebUI's pictures missing.
- **Updates** (Home): the app's version, then a row per part (MeebSwap, MeebUI, LuAshitacast, DecentWarp, and
  pictures or icons when they have an update): installed, newest, and its own **Update**. Checked every 15 minutes to
  12 hours, or **Check now**. The main button does the step that fits: **Update + reload all** puts the newest MeebSwap,
  [meebui](https://github.com/ary1l/goomui) and its pictures, and LuAshitacast in each game folder the app knows, keeps
  the old files in `backup` folders, then reloads them in every connected game; with nothing to update it is **Check
  now**. **Reload all** (Characters' title line) reloads MeebUI and MeebSwap in every connected game. LuAshitacast's row has its own **Reload**. **What's new** (the update waiting, or the one just put in) is on the same card. Job files,
  settings and hotbars are never touched. Tick **DecentWarp** (Updates > Settings) to keep it up to date too.
- **On top** keeps the window over a windowed / borderless game. Theme, font and **Scale**: Home > gear > Look.
- **Hotbars** (with MeebUI): drag actions onto that character's MeebUI bars, slot to slot to swap, right-click to
  clear. **Edits** picks the layer (palette, job, all jobs). MeebUI loads the change within 2 s. Pet slots and shared
  macros stay in game.

## Good to know

- Listens on `127.0.0.1:24250` only. It calls out to GitHub for updates, and to MeebSuite's relay for bug reports
  and version info. Nothing else is sent.
- **Send version info** (Home > Updates > Settings, on by default): once a day, the app, MeebSwap and MeebUI versions, the channel, a
  random ID made on this PC and the optional name you type.
- Game and app prove they share the link key (`%APPDATA%\goomswap-companion\link.key`, never sent) before anything
  else. Update the app and `common\` together.
- The game runs only the app's own commands (`/lac reload`, `/lac load`, `/lac pack` (run as Pack), `/meeb build`, `/meeb bar`,
  `/meeb import`, and `/addon reload meebui` / `luashitacast` after an update). A **Drop** waits for your OK in game (60 s).
- Built with [LÖVE](https://love2d.org) 11.5 (zlib: `app\LOVE-license.txt`) and
  [cimgui-love](https://codeberg.org/apicici/cimgui-love) (MIT: `app\cimgui-love-LICENSE.md`).

Source: `src\` (`link.lua`, `shim\`, `hotbars.lua`, `update.lua`, `setup.lua`, `main.lua` loads `common\gcedit.lua`); build: [maintainers](build/README.md).
