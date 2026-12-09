# Settings

[Back to README](../README.md)

Easiest: `/gcedit` → **GoomSwap settings**. **Applies to** picks where a change goes.

| Scope | Where |
|---|---|
| Every character | `luashitacast/goomswap-shared.lua` |
| Every job on one character | `luashitacast/<Name>_<Id>/char.lua` (`/gcconfig init` makes it) |
| One job | the job file: `gcinclude.settings.X = value` before `gcinclude.Initialize()` |

Later wins: shared file, then `char.lua`, then the job file. `/gcconfig` prints the paths.

```lua
-- char.lua
return {
    settings = {
        HUDOwners = { 'YourMain' },
        RefreshGearMPP = 50,
    },
    Packer = { ['Grape Daifuku +1'] = 'stack' },               -- Get gear keeps a stack in Inventory, every job
    sets = { Doomed = { Ring1 = 'Purity Ring', Waist = 'Gishdubar Sash' } },
}
```

## Most used

| Setting | Default | Does |
|---|---|---|
| `Macros` | `'off'` | macro book/page on load: `'8/2'` (book 8, set 2), `'8'`, `'/2'` |
| `Keybinds` | F-keys | your keys ([Keys](commands.md#keys)); `T{}` for none |
| `HUDOwners` | none | boxes whose bar shows the others ([HUD](bar.md)) |
| `DisplayBar` | `false` | status bar on load |
| `RegenGearHPP` `RefreshGearMPP` `DTGearHPP` | 60 60 50 | auto `Idle_Regen` / `Idle_Refresh` / `Dt` below this %; 0 never |
| `WeaponTPGuard` | 1000 | TP at which weapons stay on; 0 never hold |
| `IdleWeapons` | `true` | idle sets' weapons win out of combat |
| `MoonshadeTP` | 1750 | Moonshade below this TP; 0 never |
| `LockstyleSet` | none | lockstyle after load |
| `Messages` | `false` | chat line on every mode change |
| `EditorBackupKeep` | 3 | editor backups kept per file; 0 all |
| `AutoSwapOnJob` | `'off'` | on job change: `'gear'` Get gear, `'swap'` Get gear then Pack |

Every setting is listed, with what it does, in **GoomSwap settings**.

## Mode order, load on, skip

Each mode (`/wm` `/mw` `/subw` `/rw` `/ammoset` `/mset` `/wsset` `/idleset` `/nukeset` `/weapon` `/tankset`
`/pupmode`) can step in your order, load on a value of your choice, and skip values when cycled (a click or its
key). A skipped value is still picked by name (`/tankset meva`) or from the bar's menu.

- **Job file**: `/gcedit` → GoomSwap settings → **Modes** → **Cycling and load**: drag a tag to move it, click its
  dot to load on it, click its name to skip it. Written on Save:

```lua
gcinclude.CycleOrder = { TankSet = { 'Main', 'None', 'MEVA' } };
gcinclude.CycleStart = { TankSet = 'Main', IdleSet = 'Refresh' };   -- beats DefaultWeapons for /wm
gcinclude.CycleSkip  = { TankSet = { 'MEVA' } };
```

- **This character** (the bar): right-click a pill, then a value ([Bar](bar.md)). Saved in `char.lua` per job; wins
  over the job file's, mode by mode and field by field:

```lua
settings = { Modes = { PLD = { TankSet = { order = { 'Main', 'None', 'MEVA' }, start = 'Main', skip = { 'MEVA' } } } } }
```

`/idleset` is the base idle set, not an override: the auto `Idle_Regen` / `Idle_Refresh` (below `RegenGearHPP` /
`RefreshGearMPP`, out of combat) still go over it, except on `Reraise`; auto `Dt` (below `DTGearHPP`) always does.

Toggles load on or off the same way: `gcinclude.CycleStart = { TH = true }` (editor: **Cycling and load**, toggles),
or from the bar (`Modes = { THF = { TH = { start = true } }, all = { SIR = { start = true } } }`). `Modes.all` is
every job; a job's own entry wins over it.

A value no longer in its mode (a removed `Weapon_` set) is left out, with one chat line at load.

## LuAshitacast's own

`defaults/settings.lua` is LuAshitacast's `gSettings`, not GoomSwap's. See the
[gSettings reference](https://thornyffxi.github.io/LuAshitacast/gsettings.html).
