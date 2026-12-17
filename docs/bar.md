# Status bar and HUD

[← Back to the README](../README.md)

The **bar** shows this box's modes. Hover it and every other box **drops in under it** (the HUD); click a line to
drive that box.

![The bar alone, in game](gcbar_bar.png)

![Hovered: the other boxes dropped under it (names pixelated)](gcbar.png)

- **Show:** `/meeb bar` (or `DisplayBar = true`). `/meeb hud` turns on the drop (`HUDOwners` boxes at load).
- **Move:** drag it. `/meeb bar reset` puts it back. **Size:** `/meeb bar scale 0.5`–`3`.
- **Click** a pill to cycle it. **Right-click** it for its menu: its values (weapon pill: modes and slot picks), its
  **Key**, and:
  - **Save for** `PLD` / `all jobs`: where the changes below go (`char.lua`, `settings.Modes`). A job's own wins over
    all jobs'.
  - Mode values: **drag** one onto another to move it in the cycle; its **dot** loads the job on it; its **slashed**
    button skips it when cycling (dimmed; `/tankset meva` and the menu still pick it). `(no set)`: its set isn't made
    yet; **Ctrl+click** a value opens (or makes) its set in `/meeb edit`.
  - Toggles (`sir` `th` `kite` `proc`, `def`'s dt / mdt / aminon...): the **dot** loads it on or off.
  - Its settings: `idle` Regen / Refresh %, `def` DT %, `sir` / `th` skipped spells.
  - **forget ... choices**, **edit set** / **make set**, **hide from bar**, **all back to load values**.
- **Pills:** outlined and tinted = set or on; dashed grey = default or off; a small dot = not what it loaded with. Each shows its key (`/meeb bar keys off`).
- **Hide** pills you don't use: `BarHide = { 'harp', 'lock', 'proc' }` (the default; `{}` shows all), or right-click a
  pill, **hide from bar**. Commands and keys still work.
- **Colours** follow MeebUI's preset when installed; `Theme = 'ocean'` or `/meeb bar theme <name>` to pick one.
- Hover a box's name in the drop for its gear.

| Part | Shows |
|---|---|
| Job / name | yours: job, `Atk` `Def`; others: name and job/levels |
| Weapon | the `/wm` mode; `+` = a slot pick changed |
| Modes | `melee` `ws` `mag` `idle` `tank` `hox`... |
| `def`, toggles | DT / MDT / Aminon; `sir` `th` `kite` `proc`; the job's own (`mb`, `harp`...) |

## Gear grid (`/meeb grid`)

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
- `/meeb grid scale 0.5`–`3`, `/meeb grid alpha 0.2`–`1`, `/meeb grid reset`. Replaces equipmon.
- `/meeb grid lock [on|off]`: the grid stays put, so clicking a slot can't drag it. `/meeb grid pos x y` still moves it.
- `/meeb grid copy` (or Copy to every character in its right-click menu): its spot, scale, opacity, background and lock go to every other character, and to any new one. A character already logged in takes them when MeebSwap loads again.
- The same options without typing: **Right-click around the icons** (with its background on), or `/meeb edit` Settings > **Bar & HUD** > Gear grid.
