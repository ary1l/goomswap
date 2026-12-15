# Set editor

[Back to README](../README.md)

The [companion app](../companion/README.md) and `/meeb edit` (in game) are the same editor. It edits your loaded job
file; nothing is written until **Save + reload**. `/meeb edit Savage Blade` opens that set.

## Layout

- **Top bar:** character, job file (click: other job files, **New job file**), **MeebSwap settings**, **Editor**
  (spacing and theme; in game only, the app has them on Home > gear > Look), **Save + reload**.
- **Left:** your sets by heading. **Middle:** the open set. **Right:** tabs **What goes on**, **Gear**, **Stats**,
  **Related**, **To fill**, **Bags**.
- **Spacing:** Compact (icon cards, hover for names) or Comfortable (named cards).
- Card stripe: green equippable, amber move it first, red not owned. Violet: needs RP.

## Make a set

1. **+ New set** (or **+N** on a heading): pick a name, **Make** (empty) or **from...** (a copy).
2. Click a slot, pick gear on **Gear**, or **Use worn**.
3. **Save + reload**.

| Set | Worn |
|---|---|
| `Savage Blade`, `Cure`, `Trance` | when you use that action (a spell with no set uses its family's) |
| `Savage Blade_Acc`, `Savage Blade_Mpu` | over it, with `/mset acc` / `/wm mpu` |
| `Tp_Mpu`, `Ws_Mpu` | over `Tp_Default` / `Ws_Default` with `/wm mpu` |
| `Buffs['Haste']` | while the buff is up (`Buffs_Tp`, `Buffs_Ws`, `Buffs_Precast`... for one kind) |

More in [Sets](sets.md).

### Weapon modes (`/wm`)

Hold the weapons, **+ /wm mode** (WEAPONS heading), name it (`Mpu` → `Weapon_Mpu`), **Create**. Tick the sets that
differ with it (`Tp_Mpu`, `Ws_Mpu`...), **Make**, Save. A `Weapon_` set only holds Main, Sub, Range, Ammo.

### Melee modes (`/mset`)

**+ /mset mode** (MELEE heading): name it, tick the sets to make, **Add**. Fill only what differs.

## Rules

**RULES** (top of the set list): "when this, wear that" without code. See [Rules](rules.md).

## Tabs

- **What goes on:** what an action wore, slot by slot, and which set put each piece on.
- **Gear:** search by name or stat (`nyame`, `DT`, `MAB`); each row shows what it changes. Drag onto a card.
- **Stats:** the set's totals, inherited layers included.
  - **Base** / **Weapons**: the set worn before this one, and the `/wm` mode it fights with (Auto: yours in game).
  - **Caps** for the set's kind (haste, DT, Fast Cast...), and **TP a hit** on TP sets.
  - **The set's kind first**: WS (WSD, PDL...), TP (Store TP, multi-attack...), Burst (MAB, MBD...), Quick Draw,
    rolls...; then **Pinned** (click a stat to pin it); **All stats** folded.
  - **Conditions:** tick a latent, set bonus or buff to count it.
  - **Compare with** another set: both sets' stats side by side.
- **Related:** the sets that go on with this one; missing ones have **make**.
- **To fill:** empty or missing slots. Click one, pick, next.
- **Bags:** every bag; drag items between them, **This set** with **Get it into:** for the open set's gear, **Unused gear** to put away.

![Equip order: each layer's pieces, what it wore and why](gcedit_order.png)

## Across job files

- Click the file name to edit another job's file (saved with **Save file**).
- Right-click a set: **Copy to other jobs**. Right-click a slot: **Find in every job file**.

## Save and backups

**Save + reload** shows a review first. Every save keeps a dated backup (`backups` folder beside the file, newest 3:
`EditorBackupKeep`). **MeebSwap settings → Home → Backups** to compare or restore.
