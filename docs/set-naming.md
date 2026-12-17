# Set naming

[← Back to Sets and job files](sets.md)

A set is worn by its name. A set name that nothing reads is never worn, and LuAshitacast gives no error. Use these
names, or make sets from the editor (**More → Create sets from this...**), which names them for you.

## The rules

- **Case does not matter.** `Midshot_Acc`, `midshot_acc` and `MIDSHOT_ACC` are the same set (gcinclude `FindSet`
  lower-cases every name).
- **Spaces and apostrophes do matter**, except in a gun's name (below). A set for a weapon skill, ability or spell is
  named exactly as the game names it, so it needs Lua's bracket form:
  `sets['Savage Blade']`, `sets["Jishnu's Radiance"]`, `sets['Bolter\'s Roll']`.
- **`_` joins a base to its ending:** `<base>_<ending>`, and endings stack: `Tp_Naegling_Acc`.
- **A missing set is skipped.** Make only the ones whose gear should differ. Each goes on over the one before it.

## Bases

| Base | Worn | Job file call |
|---|---|---|
| `Idle` | standing idle | `gcinclude.EquipIdle()` |
| `Tp_Default` | engaged | `gcinclude.EquipMode('Tp')` |
| `Ws_Default` | any weapon skill, under its own | `gcinclude.EquipMode('Ws')` |
| `['Savage Blade']` | that weapon skill | `ByName(ws.Name)` |
| `['Berserk']`, `['Wild Card']` | that ability | `ByName(ability.Name)` |
| `Precast`, `['Healing Magic_Precast']`, `Stoneskin_Precast` | fast cast; skill, then spell family | `ByName(spell.Skill .. '_Precast')` |
| `Midcast`, `['Enhancing Magic']`, `['Cure IV']` or `Cure` | skill, then the spell, else its family (`Cure IV` → `Cure`) | `ByName(spell.Skill)`, `ByName(spell.Name)` / `ByName(Family(spell.Name))` |
| `Preshot`, `Midshot` | a ranged attack: snapshot, then the shot | `ByName('Preshot')`, `ByName('Midshot')` |
| `Weapon_<Mode>` | `/wm <mode>`: Main, Sub, Range, Ammo | engine (`gcinclude.WeaponModes`) |
| `Dt`, `Town`, `Movement`, `Resting` | `/dt`; in town; moving; resting | engine |

Groups (every roll, every Quick Draw) are not built in. A rule in the job file wears them, as the COR example does:
`{ on = 'Ability', when = { name = { has = 'Roll' } }, wear = 'Phantom Roll' }`.

## Endings

| Ending | Example | On | Goes on |
|---|---|---|---|
| `_<Mode>` (a `/wm` mode) | `Tp_Naegling`, `Ws_Naegling`, `Idle_Naegling`, `['Savage Blade_Naegling']`, `Midshot_Armageddon` | Tp/Ws, Idle, ByName sets | while `/wm` is that mode (by name) |
| `_2h`, `_1h` | `Tp_2h`, `Ws_1h` | same | the Main's weapon type, when the mode has no set of its own |
| `_<gun>` | `Midshot_DeathPenalty` | Preshot / Midshot | a `/wm` mode with no `Midshot_<mode>`, while that gun is in Range |
| `_<MeleeMode>` (`/mset`) | `Tp_Acc`, `Ws_Acc`, `Dt_Acc`, `['Savage Blade_Acc']`, `Tp_Naegling_Acc` | Tp/Ws, ByName sets | with `/mset <mode>` |
| `_<RangedMode>` (`/rset`) | `Midshot_Acc`, `Midshot_Armageddon_Acc` | shot sets, on a job file with `gcinclude.RangedModes` | with `/rset <mode>` (then `/mset` no longer touches shots) |
| `_<MagicMode>` (`/magset`) | `Midcast_OA`, `Nuke_OA` | spell sets | with `/magset <mode>` |
| `_Refresh`, `_Regen`, `_Regain`, `_Reraise` | `Idle_Refresh`, `Idle_Naegling_Refresh` | Idle | `/idleset <mode>`, standing idle |
| `_LowBuff`, `_HighBuff`, `_PDL`, `_Acc`, `_SubtleBlow` | `['Savage Blade_HighBuff']`, `Ws_PDL` | WS sets | `/wsset low / high / pdl / acc / sb` |
| `_Self`, `_Others`, `_Burst`, `_Dt` | `Cure_Self`, `Nuke_Burst`, `Midcast_Dt` | spell sets | on yourself; on others; landing in a skillchain; `/dt` |
| `_Dt` | `Ws_Dt`, `['Savage Blade_Dt']` | WS sets | `/dt` |
| `_DW` | `Tp_DW`, `Tp_DW_Acc` | Tp | dual wielding |
| `_1h` | `Weapon_Naegling_1h` | Weapon_ | `/wm naegling` when you can't dual wield (same `/wm` name) |
| `_TrueShot` | `Midshot_TrueShot`, `DoubleShot_TrueShot` | shot sets | in the gun's True Shot range (`/trueshot`, on by default) |
| `_Received` | `Cure_Received` | any | a spell coming at you (`ReceivedSets`) |

A `_Default` base drops `_Default` for its endings: `Ws_Default` → `Ws_HighBuff`, `Ws_Dt`.

## Shot sets: which one goes on

On `/ra`: `Midshot`, then `Midshot_<wm>` (the `/wm` mode's own). With none, `Midshot_<gun>` from the Range item.
Then the `/rset` (or `/mset`) ending on each set worn, then `_TrueShot` in range.

The gun's name is matched loosely: a trailing ` +N` is dropped, and case, spaces, `_` and punctuation are ignored.

| Range item | Set names that match |
|---|---|
| Anarchy +2 | `Midshot_Anarchy` |
| Death Penalty | `Midshot_DeathPenalty`, `Midshot_Death_Penalty`, `midshot_deathpenalty` |
| Fail-Not | `Midshot_FailNot`, `Midshot_Fail_Not` |

If two sets match the same gun, the first by name is worn and the editor's **Issues** filter flags both.

Two `/wm` modes on one gun (`Armageddon`, `DualArmageddon`): with only `Midshot_Armageddon`, both modes wear it.
Make `Midshot_DualArmageddon` to give the second mode its own.

## The editor's checks

- **Issues** filter, and the set's hover: a word in a name that looks like a typo of a known ending
  (`Midshot_Armagedon` → did you mean `Midshot_Armageddon`?), and two shot sets for the same gun.
- **Unused sets** filter: names nothing looks for (a misspelled weapon skill: `['Savage Blad']`).
- **To fill** tab: sets an action looked for that the file doesn't have, by their exact name.
- **More → Create sets from this...**: every layer a set can have, already named; tick and Make. An ending of your
  own is checked as you type.
