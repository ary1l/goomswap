# MeebSwap

[![Downloads](https://img.shields.io/github/downloads/ary1l/goomswap/total?label=downloads)](https://github.com/ary1l/goomswap/releases)

A LuAshitacast framework for FFXI on **Ashita v4**: one engine, a job file for each of the 22 jobs, and a set editor
in game and in the MeebSuite app. Pick gear you own; the editor writes the Lua.

- **Sets by name:** name a set after an action (`Savage Blade`, `Cure IV`, `Burst`) and it is worn; sets stack slot by
  slot ([how](docs/sets.md#how-sets-stack)).
- **Modes:** weapon, melee, WS, defense, idle, nuke, ranged and magic modes, cycled from the bar or keys.
- **Done for you:** burst sets, obi / Orpheus, actions that can't go off cancelled before gear moves.
- **Gear in and out:** `/meeb swap` at a Porter Moogle packs unused gear onto slips and takes this job's gear out
  ([Items](docs/features.md#items)).
- **Editor, rules, bar and HUD, gear grid**, and the **MeebSuite app** ([details](companion/README.md)): editor outside
  the game, hotbars, every character at once, updates.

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

5. Run `companion\app\GoomSuite.exe` (the MeebSuite app). Its Home > **Set up** can do steps 2 to 4 for you.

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

Then fill empty slots (**To fill** tab) and click **Save + reload** ([editor](docs/gcedit.md)).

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

`/meeb bug` in game, or the bug at the top right of the app. It's posted as a public issue on this repo with versions,
zone, job and errors since load; never character names or your Windows user name. **What gets sent** shows it first.

## More

[Features](docs/features.md) · [Sets](docs/sets.md) · [Commands](docs/commands.md) · [Settings](docs/settings.md) ·
[Companion app](companion/README.md) · [Editor](docs/gcedit.md) · [Rules](docs/rules.md) · [Bar and HUD](docs/bar.md)

MeebSwap began as my own edits of [GetAwayCoxn's LuAshitacast profiles](https://github.com/GetAwayCoxn/Luashitacast-Profiles).
