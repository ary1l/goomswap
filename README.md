# GoomSwap

A gear-set engine for Final Fantasy XI. Define sets in one job file; GoomSwap layers the relevant sets for spells,
abilities, weapon skills, combat modes, defense and utility gear.

For **Ashita v4** (LuAshitacast). Start from an example job file and the in-game set editor (`/gcedit`).

![The set editor in game: the set list, a weapon skill's set with its slot cards, and To fill (character name pixelated)](docs/gcedit_editor.png)

More pictures of the editor (in game, and mockups of some panels) are in [its docs](docs/gcedit.md).

> [!IMPORTANT]
> **Start from GoomSwap's example job file:** copy `examples/<JOB>.lua` into your character folder and load that.
> A GearSwap file never loads (Ashita can't run them): load the example, then `/gcimport` your GearSwap file
> ([From GearSwap](docs/gcimport.md)). A plain LuAshitacast file doesn't run GoomSwap either.

## Features

- **Gear engine:** weapon modes, TP and Aftermath holds, defense modes, idle Regen/Refresh, status gear, precast and
  midcast layers, TH, elemental gear, magic burst, Moonshade, and safety checks before actions.
- **Set editor** (`/gcedit`): sets, rules, modes, settings and new job files, all without a text editor. It shows
  what each action wore and why, stat totals with caps, what is left to fill, and the sets you could add.
- **Companion app:** the set editor in its own window outside the game (it links by itself), for every boxed character,
  and with no game running too ([Companion](companion/README.md)).
- **Rules:** "when this, wear that" (a buff up, low MP, a spell on you, a mode...). **Convert** turns your job file's
  own `if`s into rules with the same result ([Rules](docs/rules.md)).
- **Bring your files:** `/gcimport` reads a GearSwap job file's sets; **Adopt** takes over a plain LuAshitacast file.
- **Packer:** `/lac gear` (the Packer plugin) fetches every set's gear and the items GoomSwap uses.
- **Bar and HUD:** `/gcbar` status bar, `/gchud` multibox controls, `/gcgear` worn-gear grid.
- **Drafts:** `/gcbuild` writes a job file from the gear you carry.

![The status bar and, hovered, the other boxes' modes](docs/gcbar.png)

## Install

GoomSwap runs on **Ashita v4** with the **LuAshitacast** addon. It does not run on Windower.

1. Download this repository (**Code > Download ZIP**) and copy its `common` and `examples` folders into
   `<your Ashita folder>/config/addons/luashitacast/`. Note the **config**; make the `luashitacast` folder if it isn't
   there.

   ```
   config/addons/luashitacast/
   ├── common/          GoomSwap itself: every GoomSwap job file loads it
   ├── examples/        one GoomSwap job file per job, to start from
   └── <Name>_<ID>/     your character folder: your job files go here
       ├── WAR.lua      a copy of examples/WAR.lua (one per job you play)
       └── char.lua     optional: this character's settings (examples/char.lua)
   ```

2. **Required, once per character:** copy `examples/<JOB>.lua` for the job you're on into your character folder.
   Nothing of GoomSwap runs until a GoomSwap job file loads once on that character; after that, jobs with no
   `<JOB>.lua` load their example by themselves. No character folder yet (or don't know your ID)? Load LuAshitacast
   and run `/lac newlua`: it makes `<Name>_<ID>/` with an empty `<JOB>.lua`. Replace that file with the example's.
3. In game: `/addon load luashitacast`, `/addon load debuff`, then `/lac load`.

**Check it worked** (and the first thing to check whenever GoomSwap seems not to work):

1. `/lac` opens LuAshitacast's window. Nothing opens: LuAshitacast isn't loaded (`/addon load luashitacast`). Under
   **Profile** it shows the loaded job file's path, or `Not loaded.` (no file loaded, or one that can't load, like a
   GearSwap file).
2. `/gchelp` lists GoomSwap's commands. No GoomSwap lines: the loaded file isn't a GoomSwap job file. Copy
   `examples/<JOB>.lua` into your character folder and `/lac load` it.

**Required:** LuAshitacast; `debuff` (its `/cancel` drops Sneak or Stoneskin before a recast).
**Optional:** the Packer plugin (`/load packer`) for `/lac gear`, which fetches your sets' gear;
[Sequencer](https://github.com/ThornyFFXI/Sequencer) and [PacketFlow](https://github.com/ThornyFFXI/PacketFlow) for
action timing; [Multisend](https://github.com/ThornyFFXI/Multisend) so multiboxed characters share incoming Cures and
buffs.

## First use

Start from whichever of these matches what you have:

### New to gear swapping

With the example loaded, `/gcbuild` writes `<JOB>.proposed.lua`: the example's sets with only the gear you own. It
opens in the set editor.

### Coming from GearSwap

Load the example (Install step 2), then `/gcimport <Name>_<JOB>.lua` with your GearSwap file beside it under that
name. Your gear goes into the example's sets; **Save + reload** makes it your `<JOB>.lua`. Steps, modes and renames:
[From GearSwap](docs/gcimport.md).

### Your own LuAshitacast file

Keep it as `<JOB>.lua`. On another job with a GoomSwap file loaded, open `/gcedit`, pick your file in the file name
menu; its Rules page offers **Adopt** ([Rules](docs/rules.md#adopt-a-plain-luashitacast-file)).

### Then

1. In the editor's **To fill** tab, fill the empty or missing slots: click one, pick the item.
2. **Save + reload** writes your `<JOB>.lua` (the old one is backed up in the character's `backups` folder: the
   newest three per job by default, `EditorBackupKeep = 0` keeps all).
3. `/checksets` lists gear your sets name that you don't have.

Other jobs: change job and repeat, or make them in `/gcedit` (file name menu, **New job file**). While a job file is
new, the editor shows a **Getting started** list of these steps.

## Weapon modes

A weapon mode is a `Weapon_<Name>` set (Main, Sub, Range, Ammo). `/wm <name>` picks it (F7 cycles), and its own sets
go over their base (`Tp_<Name>` over `Tp_Default`, `Ws_<Name>`...). Add one: hold the weapons, **+ /wm mode** on the
editor's WEAPONS heading. More: [Set editor](docs/gcedit.md#weapon-modes-wm).

## Common commands

| Command | Purpose |
|---|---|
| `/wm [mode] [sub]` | Weapon mode, optionally with a Sub pick; right-click the bar's weapon for a menu |
| `/mw` `/subw` `/rw [item]` | Main/Sub/Range pick over the mode (any item in a `Weapon_` set) |
| `/mset [mode]` | Melee mode, such as Acc or SubtleBlow |
| `/def` | Cycle DT, MDT, Aminon and off |
| `/th` `/sir` `/kite` | Treasure Hunter, spell interruption resistance, movement gear |
| `/idleset [mode]` | Idle set mode |
| `/lock [slots]` `/unlock` | Hold equipment slots |
| `/gcbar` `/gchud` `/gcgear` | Status bar, multibox HUD, worn-gear grid |
| `/checksets` | Validate sets |
| `/gcbuild` `/gcedit [set]` | Build or edit job sets |
| `/gcapp [on\|off]` | The companion app's link (on by itself): off for this game session, or on again |
| `/gcimport <file> [JOB]` | A GearSwap job file's sets as a draft to edit and save |
| `/lac gear` | Fetch every set's gear and your Packer items (Packer plugin) |
| `/gchelp` | In-game command help |

See [all commands and keys](docs/commands.md).

## Documentation

- [Sets and job files](docs/sets.md)
- [Commands and keys](docs/commands.md)
- [Settings](docs/settings.md)
- [Engine behavior](docs/features.md)
- [Status bar and HUD](docs/bar.md)
- [Building a job file](docs/gcbuild.md)
- [From GearSwap](docs/gcimport.md)
- [Set editor](docs/gcedit.md)
- [Companion app](companion/README.md)
- [Rules, Convert, Adopt](docs/rules.md)

## Troubleshooting

- **`Profile not found matching: <Name>_<JOB>`:** there is no `<JOB>.lua` in your character folder, and GoomSwap has
  never loaded on this character. Do Install step 2: copy `examples/<JOB>.lua` there, then `/lac load`.
- **`Loaded profile`, but `/gchelp` does nothing:** the loaded file isn't a GoomSwap job file, or `common/` isn't in
  `config/addons/luashitacast/` (a `File not found matching: common\gcinclude.lua` line says so).
- **`/gcedit`, `/gcbuild`, `/wm`... do nothing:** the loaded `<JOB>.lua` isn't a GoomSwap job file (an empty
  `/lac newlua` file, your own, or a GearSwap file). Replace it with `examples/<JOB>.lua` and `/lac load`. Once a
  GoomSwap file has loaded that game session, `/gcbuild`, `/gcimport` and `/gcedit` load the example for you.
- **A job with no `<JOB>.lua`:** after GoomSwap's first load on a character, it loads that job's example by itself
  (GoomSwap sets LuAshitacast's `DefaultProfile` to `common\gcstart.lua`, unless you set one).
- **The game crashes changing jobs or zoning:** GoomSwap sets its command aliases (`/alias`) on every job change.
  Turn off alias messages: `aliases.silent = 1` under `[ashita.misc]` in your boot file (`config/boot/<yours>.ini`).
- **Changes do not apply:** `/lac reload`.
- **A slot will not change:** `/unlock`; check TP and Aftermath weapon holds.
- **A set is empty or gear is missing:** run `/checksets` and inspect the set in `/gcedit`.
- **An action is cancelled:** read the reason in chat; the editor's What goes on tab shows the gear path.
- **Bar or HUD is hidden:** `/gcbar on`, `/gchud on`, or `/gcbar reset`; the gear grid: `/gcgear on`, `/gcgear reset`.
