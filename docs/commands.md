# Commands and keys

[← Back to the README](../README.md)

## Commands

- **MeebSwap's own commands** are `/meeb <word>`, or `/mb <word>` for short: `/meeb edit` = `/mb edit`, `/meeb help`.
  They were `/gc<word>` before (`/gcedit`); `/gce` is now `/mbu`. A key still bound to an old `/gc...` name runs it.
- **Toggles** take `on` / `off`; no word flips them.
- **Modes** take a value in any case: no word = next; else its name, start, initials, part, number, or your `HUDAbbr`
  name (`/wm max`, `/mset sb`, `/wm 3`).

### Weapons and melee

| Command | Does |
|---|---|
| `/wm [name\|N\|none\|default] [sub]` | Weapon mode (`/wm cali bunzi` also picks Sub); `force` re-applies |
| `/mw` `/subw` `/rw` `/ammoset [name\|none]` | One slot's pick over the mode |
| `/dw [on\|off\|auto]` | Dual Wield; `off` = `_1h` sets always |
| `/smartswap` | Light spells (Dia, Blink...) keep weapons at `SmartSwapTP`+ |
| `/mset [sb\|acc\|base]` | Melee mode: `_Default` → `_SubtleBlow` → `_Acc` TP/WS sets; `acc` also wears `Midshot_Acc` (COR/RNG/PLD files) |
| `/wsset [default\|low\|high\|pdl\|acc\|sb]` | WS sets add `_LowBuff` (attack not capped) / `_HighBuff` / `_PDL` / `_Acc` / `_SubtleBlow` |
| `/rset [default\|<mode>]` | Ranged mode. Only on a job file with `gcinclude.RangedModes = { 'Acc', 'Crit' }` (OnLoad). Shots wear `Preshot_<mode>` / `Midshot_<mode>`, then `<each shot set worn>_<mode>` (`Midshot_<wm>_Acc`), with Main/Sub/Range/Ammo left out (`/wm` keeps them). With it, `/mset acc` no longer changes shot gear. Bar pill `ra` |
| `/magset [default\|macc\|oa\|<mode>]` | Magic mode, every job (`/nukeset` is the same; its `power` is `default`). Built in: `Default`, `Macc`, `OccultAcumen` (`oa`); a job file's `gcinclude.MagicModes = { ... }` replaces them. Every spell's midcast wears `Midcast_<mode>`, then `<each midcast set worn>_<mode>` (`Nuke_Macc`, `['Elemental Magic_OccultAcumen']`, `Cure_Macc`), after the job file and job rules; `_Self` / `_Burst` / `_Dt` go over them. Rules read it as `mode magset Macc`. Precast (fast cast) is left alone. `gcinclude.MagicModesKeepWeapons = true` leaves Main/Sub/Range/Ammo out. While a mode is on, `/mset` no longer changes spell sets. Bar pill `mag`, key Shift+F11 |
| `/th` | `TH` until tagged (THF main: always) |
| `/wsdistance [yalms\|on\|off]` | Cancel a WS out of reach; no word: state and target's distance |
| `/trueshot [on\|off]` | Auto True Shot (on by default, `/trueshot off` opts out): Midshot_TrueShot in the weapon's sweet spot; no word: weapon, kind, window, target's distance (untested) |
| `/tankset` `/proc` | PLD/RUN tank set / `Proc` set only (any job) |

### Defense and idle

| Command | Does |
|---|---|
| `/def [dt\|mdt\|aminon\|off]` | DT → MDT → Aminon → off; `/dt` `/mdt` `/aminon` one |
| `/sir` `/kite` | SIR over midcasts (not `SIRSkip`) / Movement set |
| `/idleset [refresh\|regen\|regain\|reraise]` | `Idle_<mode>` over `Idle` |
| `/autogear [regen\|refresh\|dt\|petdt N]` | Auto idle set thresholds |
| `/lock [slots\|all]` `/unlock [slots\|all]` | Freeze slots |
| `/hoxne [off\|use]` | Hoxne Ampulla in Ammo |

### Magic

| Command | Does |
|---|---|
| `/burst` | `Burst` on every nuke |
| `/weapon` `/death` | BLM/SCH Club/Staff / BLM Death set |
| `/forcestring` `/songlock` | BRD: Daurdabla every song / keep Main+Sub on enemy songs |
| `/siphon` `/pupmode` | SMN / PUP |

### Items

| Command | Does |
|---|---|
| `/mbu <item>` `/mbu cancel` | Equip enchanted item, wait, use, free the slot |
| `/warpring` `/mea` `/holla` `/dem` | Warp/dim rings |
| `/capacity` `/jubilee` `/dynamisrp` | Hold cape / ring / Dynamis neck |
| `/abyproc` | Head, hands, legs, feet bare (Abyssea procs) |
| `/meeb swap` | Windower's `//po swap`, by a Porter Moogle: pack, unpack, gear ([Items](features.md#items)) |
| `/meeb gear` | Get gear: this job's gear into the Wardrobes, Packer supplies into Inventory (slips first by a moogle) |
| `/meeb pack` | Unused gear onto storage slips (by a Porter Moogle); `PackExclude` items stay |
| `/meeb swap preview` | What `/meeb swap` would do: onto slips, off slips, into your bags; moves nothing |
| `/meeb swap stop` | Escape: stop the run, drop queued bag moves, leave the moogle's menu |
| `/meeb swap auto [on\|off\|gear]` | After a job change, this character: Pack then Get gear (on), Get gear only, or nothing. No word flips it |
| `/meeb move [release\|cancel]` | Bag moves started in the editor's **Bags** tab |

### Editor and display

| Command | Does |
|---|---|
| `/meeb edit [set]` | Set editor ([Editor](gcedit.md)) |
| `/meeb edit last [slot]` | Editor on the set your last action (or that slot) used |
| `/meeb build [JOB]` | Job file from gear you own ([/meeb build](gcbuild.md)) |
| `/meeb import <file> [JOB]` | GearSwap file → job file ([/meeb import](gcimport.md)) |
| `/checksets [all]` | Bad names, empty sets, gear not owned or in the wrong bag |
| `/meeb bar` `/meeb hud` | Status bar / boxes under it ([Bar](bar.md)) |
| `/meeb bar scale <0.5-3>` `/meeb bar keys [on\|off]` | Bar size / keys on pills |
| `/meeb grid [on\|off]` | Worn-gear grid ([Gear grid](bar.md#gear-grid-gcgrid)) |
| `/meeb grid scale` `alpha` `bg` `reset` | Its size, opacity, panel, spot |
| `/meeb grid settings` | MeebSwap settings, Gear grid page (also: right-click around the grid's icons, All grid settings...) |
| `/meeb grid lock [on\|off]` | Keep the grid from moving when clicked |
| `/meeb grid copy` | Copy the grid's spot, scale, opacity, background and lock to every character |
| `/meeb app [on\|off\|drop]` | Companion app link ([Companion](../companion/README.md)) |
| `/meeb config [init]` | Settings file paths; `init` makes `char.lua` ([Settings](settings.md)) |
| `/meeb perf` | Timings in chat; `/meeb perf off` stops |
| `/meeb messages` | Chat lines |
| `/meeb help [chat]` | Help window with every command and a search box; again closes it. `chat`: the list in chat |
| `/meeb bug` | Report a bug: say what happened, **Send report to dev**. Sends versions, zone and job, job file name, errors since load (**What gets sent** shows it). No GitHub account or email |
| `/meeb key <key> <cmd>` | Bind a key |

## Keys

Bound on load, removed on unload/job change.

| Key | Runs | Key | Runs |
|---|---|---|---|
| F7 | `/wm` | Shift+F7 | `/wm default` |
| F9 | `/mset` | Ctrl+F9 | `/tankset` |
| Alt+F9 | `/wsset` | Shift+F11 | `/magset` |
| F10 | `/def` | Alt+F10 | `/kite` |
| Win+F10 | `/hoxne` | | |
| Alt+F11 | `/burst` | Shift+F12 | `/idleset` |
| Alt+F12 | `/def off` | Ctrl+Win+Alt+F12 | reload |

Your own (`^` Ctrl, `!` Alt, `+` Shift, `@` Win, `#` Apps):

- Now: `/meeb key ^F1 /ma "Cure IV" <stpc>`.
- Saved: right-click a pill on the bar, **Key** (goes in `char.lua`).

- One character: `char.lua` `settings = { Keybinds = { {'F7','wm'}, {'^F1','/ja "Provoke" <t>'} } }` (whole list).
- One job: `table.insert(gcinclude.settings.Keybinds, {'^F2', '/ja "Sentinel" <me>'});` in `OnLoad`.
