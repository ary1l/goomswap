# Sets and job files

[← Back to the README](../README.md)

## How sets stack

Later wins, slot by slot. `<weapon>` is the `/wm` mode (else `2h` / `1h` by the Main), `<mset>` the `/mset` mode.

- **Idle / engaged:** `Idle` (+ `_<weapon>`, `_<mode>`) or `Tp_Default` → `Tp_<weapon>` → `Tp_<mset>` (`Tp_DW` while
  dual wielding) → buff sets → `Dt` (`/dt`) → `Movement` → weapon mode → `mdt`/`Aminon` → `TH` → `Buffs`, `Buffs_Tp` /
  `Buffs_Idle` → `Incapacitated` / `Sleeping` / `Doomed`.
- **Precast:** `Precast` → skill / spell `_Precast` → `Buffs_Precast`.
- **Midcast:** `Midcast` → skill → spell (or its family: `Cure IV` → `Cure`) → `_Self` `_Others` `_Burst` `_Dt` →
  `Buffs_Midcast` → obi/Orpheus → `SIR`.
- **WS:** `Ws_Default` → `Ws_<weapon>` → `Ws_<mset>` → the WS's own set (and its `_<weapon>`, `_<mset>`) → `/wsset`
  (`_LowBuff` `_HighBuff` `_PDL` `_Acc` `_SubtleBlow`) → `_Dt` → `Buffs_Ws` → Moonshade → obi/Orpheus.

A missing set is skipped. Make one by name in the editor and it is worn.

## Set names

Full rules, every ending and the editor's checks: [Set naming](set-naming.md).

| Set | Worn |
|---|---|
| `['Savage Blade']`, `['Savage Blade_Acc']` | that WS; with `/mset acc` |
| `Ws_Default`, `Ws_Acc` | any WS, under its own |
| `['Berserk']` | that job ability |
| `['Enhancing Magic']`, `['Cure']` | skill, then spell or family |
| `['Healing Magic_Precast']` | over `Precast` |
| `Tp_Default`, `Tp_Acc` | engaged, `/mset` |
| `Weapon_<Mode>`, `Weapon_<Mode>_1h` | `/wm` mode; without dual wield |
| `Tp_<Mode>`, `Ws_<Mode>` | that weapon mode's TP / WS gear |
| `Dt`, `mdt`, `Aminon`, `SIR`, `TH` | `/dt`, `/def`, `/sir`, `/th` |
| `Idle_Refresh`, `Idle_Regen`, `Idle_Regain` | `/idleset`; low MP/HP |
| `Burst` (`<set>_Burst`) | a nuke landing in a skillchain |
| `Buffs['Haste']` | while that buff is up (`Buffs_Tp`, `Buffs_Ws`... one kind); `['Impetus&Footwork']`: both up |
| `Hoxne_Tp`, `Hoxne_Ws`... | `/hoxne` with Enchantment up |
| `Proc`, `Ws_Proc` | `/proc` |
| `*_Received` | a spell coming at you |

Groups keep a plain name: `Phantom Roll` for every roll, `Quick Draw`, `Step`, `Waltz`.

## Extras

- **Moonshade:** added to WS sets below `MoonshadeTP` TP, in Ear1 (`MoonshadeSlot`).
- **Element gear:** obi or Orpheus picked by day, weather and distance (`ElementGear`).
- **Slot words:** `'remove'` empty, `'displaced'` empty without a packet, `'ignore'` leave alone.
- **Fallback piece:** `Neck = { Name = 'Vim Torque +1', When = { hpp = { ge = 50 } }, Else = 'Loricate Torque +1' }`
  (editor: right-click a slot, **Fallback**).

## Job file

```lua
profile.OnLoad = function()
    gcinclude.WeaponModes = {'None', 'Savage', 'Leaden'};
    gcinclude.DefaultWeapons = 'Savage';
    gcinclude.MeleeModes = {'Default', 'Acc'};
    gcinclude.settings.Macros = '8/2';            -- /macro book 8, set 2
    gcinclude.Initialize();
end
```

| Helper | Does |
|---|---|
| `gcinclude.EquipIdle()` | `Idle` and its weapon / mode versions |
| `gcinclude.EquipMode('Ws')` | `Ws_Default` and its weapon / mode versions |
| `gcinclude.ByName(name)` | set `name` and its versions; false if none |
| `gcinclude.CheckTH(force)` | `TH` at an untagged mob |
