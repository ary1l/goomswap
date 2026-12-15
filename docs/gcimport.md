# From GearSwap: `/meeb import`

[← Back to the README](../README.md)

Ashita can't run GearSwap files. `/meeb import` puts a GearSwap file's gear into MeebSwap's example file. Your gear is
kept; GearSwap logic (functions, `if`s) is not: add rules in the editor ([Rules](rules.md)).

**Easiest:** drag the GearSwap file onto the companion app's window.

**In game:**

1. Load MeebSwap's example: copy `examples/<JOB>.lua` into your character folder, `/lac load`.
2. Put your GearSwap file beside it as `<Name>_<JOB>.lua` (not `<JOB>.lua`).
3. `/meeb import <Name>_<JOB>.lua`. The editor opens with the example's logic and your gear.
4. **Save + reload**. The example copy is kept as a backup; your GearSwap file is only read.

Your weapon sets become `/wm` modes, your `OffenseMode` options `/mset` modes. Set names the example spells
differently are renamed (`Cure_Self` → `Self_Cure`...); the top of the new file lists every change.
