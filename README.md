# GoomSwap

Gear swapping for Final Fantasy XI on **Ashita v4** with **LuAshitacast** (not Windower): the right gear goes on by
itself for every action, mode and situation. Edit it all in the **companion app**, a window outside the game, even
with the game closed.

![The companion app: a button per boxed character, a GEO's Idle set, and what its last actions wore (names pixelated)](docs/companion.png)

**How it works:** your gear goes in **sets** (Idle, Tp_Default, Savage Blade, Cure...) in a **job file**,
`<JOB>.lua`, one per job. GoomSwap wears the right set for whatever you do; you fill the sets (in the app) and switch
modes with commands or keys.

[Install](#install) · [First use](#first-use) · [What it does](#what-it-does) · [Commands](#common-commands) ·
[Troubleshooting](#troubleshooting)

## Install

Needs Ashita v4 with the [LuAshitacast](https://github.com/ThornyFFXI/LuAshitacast) addon and Ashita's `debuff`
addon.

1. Download the zip of the newest [release](https://github.com/ary1l/goomswap/releases) (or **Code > Download ZIP**).
   Copy its `common` and `examples` folders into `<Ashita>/config/addons/luashitacast/`:

   ```
   config/addons/luashitacast/
   ├── common/          GoomSwap itself
   ├── examples/        one job file per job, to start from
   └── <Name>_<ID>/     your character folder
       └── WAR.lua      a copy of examples/WAR.lua (one per job you play)
   ```

2. Copy `examples/<JOB>.lua` for your current job into your character folder (once per character: after that, a job
   with no file of its own loads its example). No folder yet? `/lac newlua` makes it; replace its file with the
   example.
3. In game: `/addon load luashitacast`, `/addon load debuff`, `/lac load`. `/gchelp` lists GoomSwap's commands.
4. Companion app: run `companion\app\GoomSwap.exe` from the download (the `app` folder can go anywhere). It finds
   the game by itself.

Optional: [Packer](https://github.com/ThornyFFXI/Packer) (`/lac gear`, **Get gear**),
[Porter](https://github.com/ThornyFFXI/Porter) (**Pack**, and **Get gear** from a porter moogle's slips), [Multisend](https://github.com/ThornyFFXI/Multisend)
(HUD clicks, `*_Received` sets), [Sequencer](https://github.com/ThornyFFXI/Sequencer),
[PacketFlow](https://github.com/ThornyFFXI/PacketFlow).

## First use

A GearSwap file or a plain LuAshitacast file doesn't run GoomSwap: start from the example (Install step 2), then
bring your gear in:

- **From GearSwap:** drop your GearSwap file on the app's window; its sets become a draft job file
  ([From GearSwap](docs/gcimport.md)). The app needs one Ashita login first (GoomSwap loaded, app open) to know your
  character and items; after that the game can be closed.
- **New to gear swapping:** `/gcbuild` drafts a job file from the example with only the gear you own.
- **Your own LuAshitacast file:** keep it as `<JOB>.lua`; the editor's **Adopt** takes it over
  ([Adopt](docs/rules.md#adopt-a-plain-luashitacast-file)).

Then fill the empty slots (the **To fill** tab) and **Save + reload**. The old file goes to `<Name>_<ID>/backups/`.

## What it does

**Swaps for you**

- **Sets by name:** a set named after a spell, ability, weapon skill or skill (`Savage Blade`, `Cure`,
  `Elemental Magic`) goes on for it; a spell with no set of its own uses its family's (`Cure` for Cure IV).
- **Weapon modes** (`/wm`, F7) and one-slot picks (`/mw` `/subw` `/rw`). Without Dual Wield the mode's `_1h` set goes
  on (NIN 10, DNC 20, THF 83, or /NIN /DNC); a Sub the game refuses is left off 15 s.
- **TP and Aftermath holds:** a Main, Sub or Range swap zeroes TP, so at `WeaponTPGuard` TP and up (1000; 0 in the
  BLM BRD COR GEO RDM SCH SMN WHM examples) your weapons stay on. Songs, rolls, healing, enfeebling, enhancing and
  geomancy still swap. Aftermath holds them too.
- **Modes:** melee and WS (`/mset`, `/wsset`: Acc, SubtleBlow, PDL...), defense (`/def`: DT, MDT, Aminon), idle
  (`/idleset`: Regen, Refresh, Regain, Reraise; idle sets' own weapons win out of combat), `/th`, `/sir`, `/kite`.
- **Auto idle gear:** Regen, Refresh and DT sets below the HP / MP you set (`/autogear`).
- **Magic:** Burst gear when a nuke lands in a live skillchain of its element (`/burst`: every nuke); obi, Orpheus's
  Sash or Zodiac Ring by day, weather and distance; nuke modes (`/nukeset`).
- **Weapon skills:** Moonshade Earring added below `MoonshadeTP`; a WS out of reach is cancelled (`/wsdistance`).
- **Spells that need an item** go on with it: Dispelga (Daybreak), Impact (Twilight or Crepuscular Cloak), Honor
  March (Marsyas), Aria of Passion (Loughnashade).
- **Spells coming at you:** your other boxes' Cure, Phalanx, Refresh... on their way to you put on `*_Received` sets
  (with [Multisend](https://github.com/ThornyFFXI/Multisend)).
- **Rules:** "when this, wear that" (a buff, low MP, a mode, a target...) without code; **Convert** turns a job
  file's `if`s into rules ([Rules](docs/rules.md)).

**Stops what would fail**, before any gear moves, reason in chat: KO, sleep, stun, Silence, Mute, Amnesia, recast
(`m:ss`), already casting, no stratagems, the spell's item not carried. Sneak, Spectral Jig or Stoneskin on you with
it already up: the old one is removed (Ashita's `debuff` addon) and the action goes again.

**Items, one command each**

| Command | Does |
|---|---|
| `/gce <item>` | Any enchanted item you wear (`/gce Warp Ring`, `/gce Reraise Earring`, exp and capacity rings): puts it on, waits its delay, uses it (retries up to 5 times), then gives the slot back. `/gce cancel` stops |
| `/warpring` `/mea` `/holla` `/dem` | The same for the Warp Ring and Dimensional rings |
| `/ontic` `/shard` | Uses Ontic Extremity / V. Con. Shard |
| `/capacity` `/jubilee` `/dynamisrp` | Keeps your best capacity cape / Jubilee Ring / Dynamis neck on |
| `/hoxne` | Hoxne Ampulla kept in Ammo and used 3 s after Enchantment wears |
| `/lock [slots]` `/unlock` | Holds slots |
| `/lac gear` | With the [Packer](https://github.com/ThornyFFXI/Packer) plugin: every set's gear (and the rings, obis... GoomSwap uses) into your bags. `/gcedit`'s **Get gear** also takes them off a porter moogle's slips first, with the [Porter](https://github.com/ThornyFFXI/Porter) addon |
| `/gcswap` | By a porter moogle (Packer and Porter): this job's gear off the storage slips and into your bags, then what it doesn't use onto the slips. Windower's `//po swap` |
| `/checksets` | Gear your sets name that you don't have, bad names, wrong ear or ring |

**Shows you**

- **Companion app:** every boxed character's sets as icon cards, what each action wore and why, stat totals against
  caps, slots left to fill; moves gear between bags ([Companion app](companion/README.md)).
- **`/gcbar` and `/gchud`:** your modes on one bar; hover it and every box's line drops in under it; click a line to
  drive that box ([Status bar and HUD](docs/bar.md)).
- **`/gcgear`:** what you have on, with holds, locks and encumbrance marked.
- **`/gcedit`:** the same editor as the app, as an in-game overlay, for those who'd rather not run the app.

![The status bar and, hovered, the other boxes' modes](docs/gcbar.png)

![Equip order: each layer's pieces, what it wore and why](docs/gcedit_order.png)

## Common commands

| Command | Does |
|---|---|
| `/wm [mode]` (F7) | Weapon mode |
| `/mset` (F9) `/wsset` (Alt+F9) | Melee mode / WS mode |
| `/def` (F10) | DT → MDT → Aminon → off |
| `/idleset` (Shift+F12) | Idle mode |
| `/th` `/sir` `/kite` | Treasure Hunter / spell interruption down / movement speed |
| `/gcbar` `/gchud` `/gcgear` | Bar / HUD / worn gear |
| `/gcapp` | The app's link (`off` for this session; `drop` confirms the app's Drop) |

[All commands and keys](docs/commands.md)

## Documentation

[Sets and job files](docs/sets.md) · [Engine](docs/features.md) · [Commands](docs/commands.md) ·
[Settings](docs/settings.md) · [Companion app](companion/README.md) · [Editor](docs/gcedit.md) ·
[Rules](docs/rules.md) · [Bar and HUD](docs/bar.md) · [/gcbuild](docs/gcbuild.md) · [From GearSwap](docs/gcimport.md)

## Troubleshooting

- **`Profile not found matching: <Name>_<JOB>`:** no `<JOB>.lua` in your character folder yet: Install step 2.
- **`/gchelp`, `/wm`... do nothing:** the loaded file isn't a GoomSwap job file, or `common` isn't in
  `luashitacast/` (`File not found matching: common\gcinclude.lua`). Copy the example over it, `/lac load`.
- **The game crashes changing jobs or zoning:** set `aliases.silent = 1` under `[ashita.misc]` in
  `config/boot/<yours>.ini` (GoomSwap sets its `/alias` commands on each job change).
- **A slot won't change:** `/unlock`, or a TP or Aftermath hold is keeping your weapons.
- **An action is cancelled:** the reason is in chat.
- **The app and the game don't connect:** use the same release of both (an older one on either side says so).
