# From GearSwap: `/gcimport`

[← Back to the README](../README.md)

GearSwap is a Windower addon. Ashita and LuAshitacast can't run its files, however you rename, move or edit them.
`/gcimport` reads a GearSwap job file's sets into GoomSwap's example file instead. Your gear is kept; your GearSwap
logic (its functions, `if`s, includes) is not: add rules in `/gcedit` ([Rules](rules.md)).

## Steps

1. Copy GoomSwap's `examples/<JOB>.lua` into your character folder and `/lac load` ([Install](../README.md#install),
   step 2). **This is the file you load**, not your GearSwap file.
2. Put your GearSwap file in the same folder as `<Name>_<JOB>.lua`, never `<JOB>.lua` (that name is the one
   LuAshitacast loads).
3. With the example loaded: `/gcimport <Name>_<JOB>.lua`. The set editor opens on a new file: **the example's file
   (GoomSwap's logic, set names and settings) with your GearSwap file's gear in its sets**. Example sets your file
   has no match for are left empty; your file's other sets are added at the end.
4. **Save + reload** writes that file **over the `<JOB>.lua` you loaded** (the example copy, kept as a backup). From
   then on that is your job file. Your GearSwap file is only read, never changed, and is no longer used.

In the companion app, drop the GearSwap file on its window instead (a job file, or Selindrile's `_Gear.lua`): it
copies the file into your character's folder under that name (with Selindrile's `<Name>-Items.lua` if it is beside
it) and runs `/gcimport` for you. With the game running it asks whether the draft opens in the app or in game; with
no game, the app imports it itself ([Companion](../companion/README.md)).

## Your modes

Three of the example's settings take your file's modes, so its sets get worn:

- `/wm` modes (`gcinclude.WeaponModes`): one per weapon set (`sets.weapons.X` becomes `Weapon_X`), in your file's
  weapon order, added to the example's.
- `/mset` modes (`gcinclude.MeleeModes`): your file's `OffenseMode` / `HybridMode` options (`Normal` is `Default`),
  or without them, the modes your `Tp_` sets are named for. Added to the example's.
- The weapons you load in (`gcinclude.DefaultWeapons`): your file's starting weapon mode; `Unlocked` / `Locked` keeps
  the example's `None` (weapons left alone).

## What changes on the way in

The imported file's top lists each change, but `DW`.

- Not made into `/mset` modes: `SomeAcc` / `FullAcc` (their sets become your `_Acc` sets, `/mset acc`; one there
  already wins), `DW` (GoomSwap wears `Tp_DW` by itself while dual wielding), `AM` / `AM3` (Aftermath: GoomSwap wears
  `Buffs_Tp['Aftermath: Lv.3']` by the buff; rename the set you want in `/gcedit`), `Fodder` (left out).
- Renamed to the example's name when the example has that set and your file doesn't: `Cure_Self` → `Self_Cure`,
  `Refresh_Self` → `Self_Refresh`, `StatusRemoval` → `erase`, `PetAction` → `BloodPact`, and BLU's
  `Blue Magic_Physical` / `_Magical` / `_MagicAccuracy` / `_Stun` / `_Buff` / `_SkillBasedBuff` / `_Healing` →
  `BluPhysical` / `BluMagical` / `BluMagicAccuracy` / `BluStun` / `CMP` / `BluSkill` / `Cure` (and `BluCure` →
  `Cure`, `BluEnmity` → `Enmity`).
- BRD (Mote's / Selindrile's): `SongEffect` → `Buff`, `SongDebuff` → `Wind`, `BardSong` fast cast → `Singing_Precast`,
  `DaurdablaDummy` → `Dummy`, `Honor March` → `Honor`, `Sentinel's Scherzo` → `Scherzo`, `Horde Lullaby` → `Horde`,
  `Lullaby` → `Foe`. Its song sets (`March`, `Madrigal`...) only hold what they add over `SongEffect`, so they get
  the `SongEffect` gear under them; `Minuet`, `Carol`, `Threnody`... get a rule each.
- SMN: `Pet.PhysicalBloodPactRage` → `BloodPact`, `MagicalBloodPactRage` → `BloodPact_Magical`, `BloodPactWard` →
  `BloodPact_Skill`, `DebuffBloodPactWard` → `BloodPact_Enfeebling`, `precast.BloodPactRage` → `BP_Delay`; a pact's own
  set (`Pet['Flaming Crush']`) by its name. BST: `Pet.WS` → `PetAction`, `Pet.ReadyRecast` → `Ready_Delay`;
  `Pet.MagicReady`, `DebuffReady`, `PhysicalDebuffReady`, `MultiHitReady`, `TPBonus` (pet TP under 1900), `Pet.Acc`
  (`/mset acc`), `ReadyRecastDW`, `SpurAxe` / `SpurAxesDW`: a rule each, by its move lists. Its `Favorable` /
  `Neutral` (CorrelationMode) are not worn.
- PUP: Selindrile's `Pet.PetWSGear` by PetMode → `/pupmode`'s `Pet_WS_Melee`, `Pet_WS_Ranger` (Ranged, HybridRanged),
  `Pet_WS_Tank` (Tank, LightTank), `Pet_WS_Mage` (Magic, Nuke, Heal); `PetWSGear` itself for a mode with none. Both
  put it on ahead of the automaton's weapon skill by its TP. Mote's `Pet.WeaponSkill`: a rule on the automaton's
  weapon skills.
- A child set named like a slot (`PetWSGear.Ranged`) is a set, not a Range item.
- `precast.Waltz` / `Step` / `Samba` / `Jig` / `Flourish1-3` → `Waltz` / `Step`...: a rule wears them (DNC's example
  already does); `precast.FC.DT` → `Precast_DT`, worn on `/dt` in combat; NIN's `NinjutsuBuff` / `NinjutsuDebuff`: a
  rule each; `precast.FC.Utsusemi` → NIN's `Precast_Utsusemi`, a rule on jobs whose example wears no `_Precast` by name.

Mote's, Selindrile's and Mirdain's layouts, misspelled item names and more: `/gcimport` in
[Commands and keys](commands.md).
