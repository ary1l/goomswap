# MeebSwap

[![Downloads](https://img.shields.io/github/downloads/ary1l/goomswap/total?label=downloads)](https://github.com/ary1l/goomswap/releases)

A LuAshitacast framework for FFXI on **Ashita v4**: one shared engine, a Lua job file for each of the 22 jobs, and a
set editor (in game and as a desktop app). You build sets by picking gear you own; the editor writes the Lua, no text
editor needed.

- **Pack, then Get gear:** one command (`/meeb swap`, at a Porter Moogle) packs what this job doesn't use onto storage slips,
  then takes this job's gear off the slips and into your Wardrobes and tops up your Packer supplies (food, meds) in
  Inventory. `/meeb pack` and `/meeb gear` do one part each; `/meeb swap auto` does it after every job change. Built in, no
  Packer or Porter needed. `/meeb swap stop` stops it ([Items](docs/features.md#items)).
- **Editor:** every slot shows if you own the piece and where it is; **To fill** lists empty slots; Stats totals the
  set with the stats that matter for it first; drag gear between bags.
- **Sets by name:** name a set after an action (`Savage Blade`, `Cure IV`, `Burst`) and it is worn. Sets stack slot by
  slot: base → weapon mode → melee mode → the action's own set → buffs ([how](docs/sets.md#how-sets-stack)).
- **Modes:** weapon modes with per-slot picks and `_1h` sets when you can't dual wield; melee, WS, defense, idle and
  nuke modes; TP and Aftermath keep weapons on. `/autogear` swaps to regen/refresh/DT idle sets at set HP/MP.
- **Done for you:** burst set when a nuke lands in a live skillchain of its element; obi/Orpheus; actions that can't
  go off (silenced, KO, recast...) cancelled before gear moves; items some spells need equipped.
- **Rules:** "while Cover is up, wear Fealty" made in the editor ([Rules](docs/rules.md)).
- **Bring sets in:** from a GearSwap file, or a starting file built from gear you own.
- **Bar and HUD:** modes as clickable pills, every boxed character under it; worn-gear grid.
- **MeebSuite app** ([details](companion/README.md)): the set editor outside the game, MeebUI's hotbars, every
  character at once, and updates for MeebSwap, MeebUI, LuAshitacast and (opt in) DecentWarp.

![The companion app](docs/companion.png)

## You need

- [ ] **Ashita v4**
- [ ] **LuAshitacast** addon ([download](https://github.com/ThornyFFXI/LuAshitacast); the app's **Set up** can put it
      in for you)
- [ ] **debuff** addon (comes with Ashita). **Required.** Without it, Sneak / Stoneskin / Spectral Jig can't be
      cancelled and recast.

Optional:

- [ ] [Multisend](https://github.com/ThornyFFXI/Multisend) plugin: multibox HUD (`/load multisend`)

## Install

1. Download the newest [release](https://github.com/ary1l/goomswap/releases) zip.
2. Copy its `common` and `examples` folders into `<Ashita>/config/addons/luashitacast/`.
3. Copy `examples/<JOB>.lua` into your character folder `luashitacast/<Name>_<ID>/`.
   No folder yet? Type `/lac newlua` in game, then replace the file it made with the example.
4. In game, type all three:

   ```
   /addon load luashitacast
   /addon load debuff
   /lac load
   ```

5. Run `companion\app\GoomSuite.exe`. It finds the game by itself. (It deletes an old MeebSwap.exe beside it.)

Or run the app first: Home > **Set up** covers steps 2 to 4 for every game folder (it asks before changing your boot script).

Done when this works:

```
config/addons/luashitacast/
├── common/
├── examples/
└── <Name>_<ID>/
    └── WAR.lua
```

## Bring your gear in

- **From GearSwap:** drag your GearSwap file onto the app window. ([details](docs/gcimport.md))
- **Starting fresh:** `/meeb build` makes a job file from gear you own. ([details](docs/gcbuild.md))
- **Own LuAshitacast file:** **Adopt** in the editor. ([details](docs/rules.md#adopt-a-plain-luashitacast-file))

Then fill empty slots (**To fill** tab) and click **Save + reload**.

**Stats** tab: the stats that matter for the set come first (WS: WSD, PDL; TP: Store TP; burst: MBD, MAB).
([details](docs/gcedit.md))

## Main commands

| Command | Does |
|---|---|
| `/meeb help` | Help window with all commands (`/meeb help chat`: in chat) |
| `/wm` (F7) | Weapon mode |
| `/mset` (F9) | Melee mode |
| `/def` (F10) | DT → MDT → Aminon → off |
| `/idleset` (Shift+F12) | Idle mode |
| `/meeb bar` | Mode bar |
| `/meeb edit` | In-game editor |

[All commands](docs/commands.md)

## Not working?

| Problem | Fix |
|---|---|
| `Profile not found matching: <Name>_<JOB>` | No `<JOB>.lua` in your character folder. Install step 3. |
| `File not found matching: common\gcinclude.lua` | `common` folder is in the wrong place. Install step 2. |
| `/meeb help` does nothing | Your job file isn't a MeebSwap file. Copy the example over it, `/lac load`. |
| `/cancel ... did nothing` | `/addon load debuff` |
| Crash on job change / zoning | In `config/boot/<yours>.ini`, under `[ashita.misc]`, set `aliases.silent = 1` |
| A slot won't change | `/unlock`. Or a TP / Aftermath hold is keeping your weapons on purpose. |
| Action got cancelled | Reason is in chat. |
| App won't connect | App and addon must be the same release. |

## Report a bug

`/meeb bug` in game, or the bug at the top right of the [app](companion/README.md). Pick what it's about, say what happened,
press **Send report to dev**. No GitHub account or email. It's posted as a public issue on this repo.

Sent: versions, zone and job, job file name, errors since load (the app adds its link, each character's job and file,
and recent notes). Never character names or your Windows user name. **What gets sent** shows it before you send.

## More

[Features](docs/features.md) · [Sets](docs/sets.md) · [Commands](docs/commands.md) · [Settings](docs/settings.md) ·
[Companion app](companion/README.md) · [Editor](docs/gcedit.md) · [Rules](docs/rules.md) · [Bar and HUD](docs/bar.md)

MeebSwap began as my own edits of [GetAwayCoxn's LuAshitacast profiles](https://github.com/GetAwayCoxn/Luashitacast-Profiles).
