# Status bar and HUD

[← Back to the README](../README.md)

The **bar** shows this box's modes. Hover it and every other box **drops in under it** (the HUD); click a line to
drive that box.

![The bar alone, in game](gcbar_bar.png)

![Hovered: the other boxes dropped under it (names pixelated)](gcbar.png)

- **Show:** `/gcbar` (or `DisplayBar = true`). `/gchud` turns on the drop (`HUDOwners` boxes at load).
- **Move:** drag it. `/gcbar reset` puts it back. **Size:** `/gcbar scale 0.5`–`3`.
- **Click** a pill to cycle it. **Right-click** for its values (weapon pill: modes and slot picks) and its **Key**.
- **Mode order / load on / skip:** right-click a pill, then right-click a value: **Earlier** / **Later** in the cycle,
  **Load on this** (the value after a load or job change; marked with a dot), **Skip when cycling** (dimmed; a click
  or key passes over it, `/tankset meva` and the menu still pick it), **Back to the job file's**. Saved per job in
  `char.lua` (`settings.Modes`), and wins over the job file's ([Settings](settings.md#mode-order-load-on-skip)).
- **Pills:** outlined and tinted = set or on; dashed grey = default or off. Each shows its key (`/gcbar keys off`).
- **Hide** pills you don't use: `BarHide = { 'harp', 'lock' }`.
- **Colours** follow goomui's preset when installed; `Theme = 'ocean'` or `/gcbar theme <name>` to pick one.
- Hover a box's name in the drop for its gear.

| Part | Shows |
|---|---|
| Job / name | yours: job, `Atk` `Def`; others: name and job/levels |
| Weapon | the `/wm` mode; `+` = a slot pick changed |
| Modes | `melee` `ws` `idle` `nuke` `tank` `hox`... |
| `def`, toggles | DT / MDT / Aminon; `sir` `th` `kite` `proc`; the job's own (`mb`, `harp`...) |

## Gear grid (`/gcgear`)

What you have on, 4x4 like the equipment window, with marks:

| Mark | Means |
|---|---|
| Red padlock | your `/lock` |
| Purple padlock | Aminon, Hoxne, `/proc`, an item use or a hold |
| Amber dot | held to keep your TP or Aftermath |
| Pink corner | needs RP |
| Orange `!` | a swap that didn't go on (hover: why) |

- **Hover** a slot: the item and the set that put it on. **Right-click**: open that set in the editor.
- **Ctrl+click**: lock / unlock. **Alt+click**: take it off. **Shift+click**: pick another piece for the slot.
- `/gcgear scale 0.5`–`3`, `/gcgear alpha 0.2`–`1`, `/gcgear reset`. Replaces equipmon.
