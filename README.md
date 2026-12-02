# GoomSwap

A gear-set engine for Final Fantasy XI on **Ashita v4** with **LuAshitacast** (not Windower). Define sets in one job
file; GoomSwap layers the right ones for spells, abilities, weapon skills, modes, defense and utility gear. Edit it all
in the set editor, in game (`/gcedit`) or in the companion app.

![The set editor in the companion app: a button per boxed character, a GEO's Idle set, and what its last actions wore (names pixelated)](docs/companion.png)

> [!IMPORTANT]
> Load GoomSwap's example job file (`examples/<JOB>.lua`). Ashita can't run GearSwap files, and a plain LuAshitacast
> file doesn't run GoomSwap: load the example first, then bring your sets in ([First use](#first-use)).

## Features

- **Engine:** weapon modes, TP and Aftermath weapon holds, defense modes, auto idle Regen/Refresh, status gear,
  precast and midcast layers, TH, elemental gear, magic burst, Moonshade, and checks that cancel an action that would
  fail.
- **Set editor** (`/gcedit`): sets, rules, modes, settings and new job files without a text editor. Shows what each
  action wore and why, stat totals against caps, slots left to fill and sets you could add; moves gear between bags.
  [More pictures](docs/gcedit.md).
- **Companion app:** the editor in its own window outside the game, for every boxed character, even with no game
  running ([Companion](companion/README.md)).
- **Rules:** "when this, wear that" (a buff, low MP, a spell on you, a mode...). **Convert** turns a job file's own
  `if`s into rules ([Rules](docs/rules.md)).
- **Bring your files:** `/gcimport` reads a GearSwap file's sets; **Adopt** takes over a plain LuAshitacast file;
  `/gcbuild` drafts a job file from the gear you own.
- **Bar and HUD:** `/gcbar` status bar, `/gchud` multibox controls, `/gcgear` worn-gear grid.

![The status bar and, hovered, the other boxes' modes](docs/gcbar.png)

## Install

Needs Ashita v4, the LuAshitacast addon, and Ashita's `debuff` addon (its `/cancel` drops Sneak or Stoneskin before a
recast).

1. Download this repository (**Code > Download ZIP**, or the zip of the newest
   [release](https://github.com/ary1l/goomswap/releases)). Copy its `common` and `examples` folders into
   `<Ashita>/config/addons/luashitacast/` (make the `luashitacast` folder if it isn't there):

   ```
   config/addons/luashitacast/
   ├── common/          GoomSwap itself: every GoomSwap job file loads it
   ├── examples/        one GoomSwap job file per job, to start from
   └── <Name>_<ID>/     your character folder
       ├── WAR.lua      a copy of examples/WAR.lua (one per job you play)
       └── char.lua     optional: this character's settings (examples/char.lua)
   ```

2. Copy `examples/<JOB>.lua` for your current job into your character folder. Needed once per character: after a
   GoomSwap job file has loaded, a job with no `<JOB>.lua` loads its example by itself. No character folder yet? Load
   LuAshitacast and run `/lac newlua`: it makes `<Name>_<ID>/` with a stub `<JOB>.lua`; replace that with the example.
3. In game: `/addon load luashitacast`, `/addon load debuff`, `/lac load`.

**Check:** `/lac` opens LuAshitacast's window: **Profile** shows the loaded file (`Not loaded.` if none). Then
`/gchelp` lists GoomSwap's commands; if it lists none, the loaded file isn't a GoomSwap job file.

**Optional:**

- [Packer](https://github.com/ThornyFFXI/Packer) plugin (`/load packer`): `/lac gear` fetches every set's gear.
- [Multisend](https://github.com/ThornyFFXI/Multisend) plugin (`/load multisend`): click a HUD line to drive that box;
  your boxes are told when another of your boxes casts on them (`*_Received` sets).
- [Sequencer](https://github.com/ThornyFFXI/Sequencer): stops LuAshitacast actions registering twice.
- [PacketFlow](https://github.com/ThornyFFXI/PacketFlow): less delay between the game's packets.

## First use

- **New to gear swapping:** `/gcbuild` writes `<JOB>.proposed.lua` (the example's sets with only gear you own) and
  opens it in the editor.
- **From GearSwap:** with the example loaded, put your GearSwap file in the character folder as `<Name>_<JOB>.lua`
  and run `/gcimport <Name>_<JOB>.lua`. Its gear goes into the example's sets ([From GearSwap](docs/gcimport.md)).
- **Your own LuAshitacast file:** keep it as `<JOB>.lua`. On another job with a GoomSwap file loaded, pick it in
  `/gcedit`'s file name menu; its Rules page offers **Adopt** ([Adopt](docs/rules.md#adopt-a-plain-luashitacast-file)).

Then:

1. In the editor's **To fill** tab, click each empty or missing slot and pick the item.
2. **Save + reload** writes `<JOB>.lua`. The old file goes to `<Name>_<ID>/backups/` (newest 3 per job;
   `EditorBackupKeep = 0` keeps all).
3. `/checksets` lists gear your sets name that you don't have.

Other jobs: change job and repeat, or **New job file** in the editor's file name menu. A new job file shows a
**Getting started** list of these steps.

## Weapon modes

A weapon mode is a `Weapon_<Name>` set (Main, Sub, Range, Ammo). `/wm <name>` picks it (F7 cycles); its own sets go
over their base (`Tp_<Name>` over `Tp_Default`, `Ws_<Name>`...). Add one: hold the weapons, click **+ /wm mode** on
the editor's WEAPONS heading ([more](docs/gcedit.md#weapon-modes-wm)).

## Common commands

| Command | Does |
|---|---|
| `/wm [mode] [sub]` | Weapon mode, optionally with a Sub pick; right-click the bar's weapon for a menu |
| `/mw` `/subw` `/rw [item]` | Main/Sub/Range pick over the mode (any item in a `Weapon_` set) |
| `/mset [mode]` | Melee mode, such as Acc or SubtleBlow |
| `/def` | Cycle DT, MDT, Aminon, off |
| `/th` `/sir` `/kite` | Treasure Hunter, Spell interruption rate down, Movement speed gear |
| `/idleset [mode]` | Idle set mode |
| `/lock [slots]` `/unlock` | Hold equipment slots |
| `/gcbar` `/gchud` `/gcgear` | Status bar, multibox HUD, worn-gear grid |
| `/gcedit [set]` | Set editor |
| `/gcbuild` `/gcimport <file> [JOB]` | Draft a job file from your gear / from a GearSwap file |
| `/checksets` | Check sets for missing gear and bad names |
| `/gcapp [on\|off\|drop]` | Companion app link (on by itself); `off` for this game session; `drop` confirms the app's Drop |
| `/lac gear` | Fetch every set's gear (Packer plugin) |
| `/gchelp` | In-game help |

[All commands and keys](docs/commands.md).

## Documentation

- [Sets and job files](docs/sets.md)
- [Commands and keys](docs/commands.md)
- [Settings](docs/settings.md)
- [Engine behavior](docs/features.md)
- [Status bar and HUD](docs/bar.md)
- [Set editor](docs/gcedit.md)
- [Companion app](companion/README.md)
- [Rules, Convert, Adopt](docs/rules.md)
- [Building a job file](docs/gcbuild.md)
- [From GearSwap](docs/gcimport.md)

## Troubleshooting

- **`Profile not found matching: <Name>_<JOB>`:** no `<JOB>.lua` in your character folder, and GoomSwap has never
  loaded on this character. Do Install step 2.
- **`/gchelp`, `/gcedit`, `/wm`... do nothing:** the loaded `<JOB>.lua` isn't a GoomSwap job file (a `/lac newlua`
  stub, your own, or a GearSwap file), or `common/` isn't in `config/addons/luashitacast/` (chat shows
  `File not found matching: common\gcinclude.lua`). Copy `examples/<JOB>.lua` over it and `/lac load`. Once a
  GoomSwap file has loaded that game session, `/gcbuild`, `/gcimport` and `/gcedit` load the example for you.
- **A job with no `<JOB>.lua` doesn't load its example:** GoomSwap sets LuAshitacast's `DefaultProfile` to
  `common\gcstart.lua` only if you haven't set one.
- **The game crashes changing jobs or zoning:** GoomSwap sets its `/alias` commands on every job change. Turn off
  alias messages: `aliases.silent = 1` under `[ashita.misc]` in `config/boot/<yours>.ini`.
- **Changes don't apply:** `/lac reload`.
- **A slot won't change:** `/unlock`; check TP and Aftermath weapon holds.
- **A set is empty or gear is missing:** `/checksets`, then open the set in `/gcedit`.
- **An action is cancelled:** the reason is in chat; the editor's **What goes on** tab shows what went on and why.
- **Bar, HUD or gear grid hidden:** `/gcbar on`, `/gchud on`, `/gcgear on`; `/gcbar reset` and `/gcgear reset` move
  them back to their first spot.
