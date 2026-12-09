# Set editor (the companion app, and `/gcedit` in game)

[Back to README](../README.md)

The [companion app](../companion/README.md) and `/gcedit` are the same editor: the app in its own window outside the
game, `/gcedit` as an in-game overlay for those who'd rather not run the app. This page covers both.

It edits your loaded job file. Nothing is written until you save. `/gcedit Savage Blade` opens that set.

![The main view in game (Compact): the set list, the open set as icon cards, and What goes on: each slot's piece and the set that put it there (character name pixelated; JOB ABILITIES' count is lower now)](gcedit_list.png)

## Layout

- **Top bar:** your character and job, the job file (click it for your other job files and **New job file**), the
  save state, then **GoomSwap settings**, **Editor** and **Save + reload**.
- **Editor** menu: Spacing, theme, the Bags tab, **Backups, Reload file...** (GoomSwap settings' Home, with Unused
  gear and Rescan bags), **Remove /gcbuild notes** and Diagnostics. The bags are scanned again on their own a
  second after the game changes them (Porter, trades, the auction house), so Rescan bags is seldom needed.
- **Three panes** of fixed width: your sets, the open set, and the tabs **What goes on**, **Gear**, **Stats**,
  **Compare** (while comparing), **Related**, **To fill** and **Bags** (every bag: move or drop items; unused gear). The Rules page uses the whole width.
- **Window:** opens at about 43% of the screen's width (so the game stays in view) and 63% of its height. Drag the corner to resize it (smallest
  900 × 500). Keep it off other addons' buttons: some, like tHotBar, also react to a click under it.
- **Spacing** (one setting for every job, `EditorSpacing`):
  - **Compact:** icon cards. Each shows the slot, its bag and the icon; hover for the name and stats. A card too
    narrow for both on one line shows the bag in its bottom-right corner.
  - **Comfortable:** named cards, with each piece's name and what is under it; its rank as a bar (RP colour until done).
  - Either way a thin stripe along a card's top shows its bag at a glance: green, you can equip it from there; amber,
    move it first; red, not owned.
- **Theme** (Editor menu): the bar's colours (default), **Match goomui**, GoomSwap's own, or one of 32 presets
  (`meeble`: GoomSwap's own, plum, with a Meeble in Goomy's places and, in the companion app, its belt's stitching
  under the strip; `daifuku`: GoomSwap's own too, grape, with a Grape Daifuku +1 in Goomy's places and grape
  stitching under the strip; `onyx` and `obsidian`: near-black backgrounds, ice-blue or violet accents; a saved
  `retro` or `mocha` becomes one of them). A preset themes the whole editor (backgrounds, panels, cards, edges,
  headings) unless **Backgrounds take the theme's colour** is off (then only its accents); **Base**: Dark (GoomSwap's
  own) or Darker. Kept per character (`gcedit-theme.txt`).

## Add a set or mode

1. **+ New set** (top of the set list) lists every set you could add, by heading. **+N** at the right of a heading
   lists that heading's. Pick one and **Make** it.
2. Click a slot and pick gear on the **Gear** tab, or press **Use worn**.
3. **Save + reload**, check the review, confirm. A new set still empty is flagged there: **Drop empty** leaves those
   out (an empty set changes nothing).

**The add list:**

- Most useful first: names your actions looked for and didn't find, the engine's sets, the job example's, your
  `/mset` and `/wm` modes' sets, your ability groups (DNC: `Step`, `Samba`, `Jig`, `Flourish`), then the job
  abilities and weapon skills you know. Spells are left out (too many).
- Under BUFFS: one row for each of your JAs that has a buff of the same name (Saber Dance), and for each buff a
  holder of your file already has a set for (`Buffs_Ws['Aftermath: Lv.3']`); any other buff: type its name as the
  buff list shows it (`Aftermath: Lv.3`). Its buttons make the
  set worn while the buff is up: **Idle+TP** `Buffs['Saber Dance']` (idle and engaged), **TP** `Buffs_Tp[...]`
  (engaged only), **Idle** `Buffs_Idle[...]` (not engaged), **WS** `Buffs_Ws[...]`, **Precast** `Buffs_Precast[...]`
  (RDM: `Buffs_Precast['Spontaneity']`, no fast cast needed), **Midcast** `Buffs_Midcast[...]`.
  A holder your file lacks (`Buffs_Tp = {...}`) is made with it. A green button is made already and opens it.
  A line above the first buff row says what each button means.
- An ability group (`Step`) is a set your job file's HandleAbility puts on for every ability with that word in its
  name, under the ability's own set.
- **More** holds the rarely used ones (Aminon, Sleeping, Doomed...) and abilities a group set covers (Curing Waltz
  III: `Waltz`). You can still make them, for a set of their own.
- Job abilities and weapon skills show **now:** what the action wears until you make its set (`Ws_Default`, your
  `Waltz`, or **no change**: you keep what you have on).
- Each says what it is for; hover it for when it goes on. **Make** creates it empty; **from...** starts it as a copy
  of a set you pick. The new set opens on its first slot, ready to fill.
- Typing filters the list. A name it doesn't have gets its own **Make** (any set, like `Cure IV`), with when it would
  go on. `Weapon_<Name>` opens **New /wm mode** instead.
- **x** at a row's end hides it for good (it joins **Hidden set suggestions**, `EditorIgnoreSuggestions`, in
  Settings, which takes it back).
- JOB ABILITIES and NAMED WEAPON SKILLS show even before your first set there.

**How sets are named:**

| Set | Goes on |
|---|---|
| `Savage Blade`, `Trance`, `Cure` | When you use that action. A spell with no set uses its family's (`Cure` for Cure IV). |
| `Savage Blade_Acc`, `Savage Blade_Mpu` | Over it, with `/mset acc` / `/wm mpu` |
| `Tp_Mpu`, `Ws_Mpu` | Over `Tp_Default` / `Ws_Default` while `/wm mpu` is on |
| `Tp_2h`, `Tp_1h` (and `Ws_`, `Dt_`, `Idle_`) | For a weapon with no set of its own, by its Main ([How sets stack](sets.md#how-sets-stack)) |
| `Buffs['Haste']` | While that buff is up, idle and engaged. `Buffs_Tp` / `Buffs_Idle` hold engaged-only / idle-only ones (over `Buffs`), `Buffs_Ws`, `Buffs_Precast` and `Buffs_Midcast` the ones for weapon skills, precast and midcast. |

To add a buff set by hand: open `Buffs`, type the buff's name as the game shows it, **New buff set**.

### Weapon modes (`/wm`)

1. Hold the weapons. **+ /wm mode** (on the WEAPONS heading, in Getting started, or the bar's weapon menu).
2. Type the name: `Mpu` gives `Weapon_Mpu` and `/wm mpu`. It must be one word, and not a name `/wm` would read as
   another mode's `/mset` set (`MpuAcc`).
3. **Start from the weapons you hold** fills Main, Sub, Range and Ammo. **Create**.
4. **Weapon sets for /wm Mpu** opens: tick the sets that should differ with it (`Tp_Mpu`, `Ws_Mpu`, `Weapon_Mpu_1h`,
   a weapon skill's...) and **Make**. Layers start empty: fill only what differs.
5. **Save + reload**. The mode is then in `/wm`, F7 and the bar.

- Your job's first mode also becomes **Weapons on load**. **Keep None** in Weapon sets undoes that.
- A `Weapon_` set only puts on Main, Sub, Range and Ammo. Its card shows just those, **Use worn** copies just those,
  and armor in one is flagged with **Move to** `Tp_<Name>` or **Clear them**.
- A `Weapon_` set that `/wm` doesn't list is flagged, with **Add /wm** to add it.
- The engine also wears `Weapon_Mpu_1h` when you can't dual wield, and `Weapon_MpuAcc` (or `Weapon_Mpu_Acc`) with
  `/mset acc`.
- **Delete set...** on `Weapon_Mpu` takes the mode out on Save, and offers to delete the sets worn only with it.
- Swap the weapon: **Rename set...** (`Weapon_Malignance` to `Weapon_<New>`) renames the mode everywhere the file
  names it.
- To start from a set you have, right-click `Tp_Default` (or `Dt`, `Idle`, a WS's set): **Copy as a weapon set**.
- A Hoxne set for one weapon skill: right-click `Hoxne_Ws`, **Add a set for one WS** (`Hoxne_Ruthless Stroke`, a copy
  of `Hoxne_Ws`, worn over it on that WS).

### Melee modes (`/mset`)

**+ /mset mode** on the MELEE heading (or the Related tab): name it, tick the sets to make (`Tp_<mode>`, `Ws_<mode>`,
`Dt_<mode>`, `Savage Blade_<mode>`...), **Add**. They start empty: fill only what differs. Save adds the mode to
`gcinclude.MeleeModes`.

### Mode order

Every mode list in **GoomSwap settings**, Modes, reorders by right-click: **Earlier** / **Later** on a value (`/wm`,
`/mset`, `/nukeset`, `/mw` `/subw` `/rw` `/ammoset` picks), written by Save. The built-in cycles (`/idleset`,
`/wsset`, `/tankset`, `/weapon`, `/pupmode`) too: Save writes `gcinclude.CycleOrder = { IdleSet = {...} }`, and the job
still loads on Default (None, Club, Tank). `/wm` also reorders from a `Weapon_` set's right-click, **/wm order**.

### Weapon picks (`/mw` `/subw` `/rw`)

Every item in a `Weapon_` set is a pick already. Add others in **GoomSwap settings**, this job's options (`/mw`,
`/subw`, `/rw` picks). A COR or RNG gun goes in `/rw` picks.

## Rules

**RULES** (top of the set list) is "when this, wear that" without code, plus **Convert** for your job file's own `if`s.

Most swaps need no rule: a set with an action's exact name goes on by itself. Rules are the extras. In a set's
**More...**, **Wear this when...** opens the rule builder with that set. See [Rules](rules.md).

## New job file

- The file name menu ends with **New job file**. Pick a job, then:
  - **From my gear:** the example with only what you own, as a draft to fill (like `/gcbuild`).
  - **The example** as it is.
  - **Empty sets:** the example's set names, handlers and rules, no gear.
- From GearSwap: `/gcimport <file>` ([Rules](rules.md) for its logic).
- A new file shows **Getting started**: your own gear, what is left to fill, a weapon mode, one Save, the status bar.
  Each step ticks itself. **Hide** hides it until you restart the game.

## Set list

- **Each row:** a dot for its state (amber unsaved, red missing gear, green all 16 slots, teal all 12 armor slots),
  tags for empty slots and pieces you don't own, a violet dot if a piece needs RP, and how many slots it names.
- **Over the list:** how many pieces need RP (hover: which; click: only those sets) and **On you now** (the sets
  wearing something on you).
- **Filters:** Unsaved, Issues, Missing, Needs RP, Unused, Show hidden.
- **Search** by a set's name or an item (`nyame`: every set with a Nyame piece).
- **Hover a set** to see its gear as icons, and what it is for (`Tp_Default`: *Fighting*).
- **Recent** (over the slots): the sets you opened this session.

### Headings

- **Right-click a heading:** Move up / down, **New heading below**, and for your own headings **Rename** and **Remove**.
  **Built-in order** undoes it all.
- **Right-click a set:** **Move to heading**, **Move up / down**. **Back to where its name puts it** undoes the move.
- **Drag a set** onto a heading, or onto another set to put it just before.
- **Hide on** `<JOB>` / **Hide on every job** (heading menu). **Show hidden** shows them again.
- **Sets in it:** **File order**, **A-Z** or **Your order**.
- **Share with every character** puts your headings in the shared settings file. **Only this character** copies them
  back.
- Folded headings stay folded until you restart the game.

Headings are saved in `char.lua` (or the shared file) as `EditorGroups`, `EditorHidden`, `EditorSort` and
`EditorOrder`. By hand:

```lua
EditorGroups = {
    { 'Weapons', 'Weapon_*' },  -- a heading and the set names it takes ('*': any text, any case)
    'Idle', 'Defense', 'Melee', 'Weapon skills', 'Job abilities', 'Casting', 'Named weapon skills', 'Hoxne',
    { 'Two-handed', 'Tp_Chango', 'Ws_Chango' }, -- your own heading: these exact sets
},
EditorHidden = { all = { 'Received' }, WAR = { 'Hoxne' } }, -- hidden on every job / on WAR
EditorSort = { Melee = 'own', Casting = 'az' },             -- 'file' (the default), 'az', 'own'
EditorOrder = { Melee = { 'Tp_Default', 'Tp_Chango' } },    -- 'own': these first, the rest in file order
```

## The open set

- **Title:** heading and name, tags (`2 need RP`...), what it is used for, and how many slots it names. **Used for**
  also names where your job file's code wears it (hover for the lines). A comment right after the set's `{` in the
  file shows as its **Note**.
- **Rename** (More...) is written on Save, with every place your code names the set (`sets.X`, `ByName('X')`) and,
  ticked, its variants (`X_Acc`).
- **Buttons:** **Undo edit** / **Redo**, **Use worn**, **Copy from...**, **Compare...**, **Weapon sets...** (on a
  `Weapon_` set), **More...** (Revert, Rename, Delete, Wear this when...).
- **Click a slot**, then pick an item on **Gear**. Right-click a card: inspect, choose, undo, **Clear slot**, or
  **Set displaced rule**.

| On a card | Means |
|---|---|
| Blue outline | The slot being edited, or hovered |
| No fill | The set leaves this slot alone |
| Amber fill | Unsaved change |
| Violet | Needs RP |
| Bag tag, green / amber / red | Equippable / move it to a wardrobe / not owned |
| Faded icon | Not in this set: an earlier set puts it there (named cards say which) |
| Replaced | A later set of the action picked in What goes on wins this slot |

On Compact's icon cards the words are left out; hover a card for the rest.

### Gear tab (the picker)

- Search by name or stat (`nyame damage`). Three or more letters also list items you don't own, to plan a set.
- **Stat** (`Fast Cast`, or short: `FC`, `DT`, `MAB`, `WSD`...): only the gear with that stat (its description and
  augments), best first, its value before its name (`+12%`). A stat where less is better (`DT`)
  lists the lowest first. Several stats fit what you typed: pick one.
- Filters: **Any job / level**, **Can equip now**, **Needs RP**, **Augmented**.
- Each row shows what it changes against the piece in the slot (`DT -3%  HP +8`): green better, red worse.
- One row per copy you own, each with its own bag (two Chirich Ring +1: two rows). The same ring or earring in both
  slots of a pair: the second slot (Ring2, Ear2) shows the other copy and its bag, as LuAshitacast puts each copy in
  one slot only. The file names the piece, not the bag.
- Drag a row onto a card to put it there.
- **Put in other sets...**: the same piece into the same slot of the sets you tick.
- Changed a piece that other sets still have? Under the grid: **Replace in all N**, **Pick...** or **Not now**.

## Right-side tabs

- **What goes on:** what an action wore, slot by slot, and which set put each piece on. Over the table, each layer
  (numbered, first to last) in its own colour with how many slots it won, beside a small map of the 16 slots as the
  equipment screen lays them out, each square in its winner's colour (hover one for its slot); each row's tag takes
  the same colour. **Equip order** lists the layers first to last, with why each went on.
- **Stats:** the set's totals, inherited layers included. Over them, the **caps**: haste, Fast Cast, Snapshot,
  damage taken (physical, magic, breath), each with what is over or left and a gauge under it: filled toward the cap
  mark, ok once there, amber past it. **Multi-attack**: the chance a swing hits more than once from the gear's
  Double, Triple and Quadruple Attack, and its 4, 3 and 2 hits as one bar. **TP a hit**: the TP each hit gives and
  the hits and rounds to 1000 TP, from the weapons' delay, Dual Wield or Martial Arts, and Store TP (gear, your job's
  and sub job's traits at their levels, and the main job's gifts, job points and merits: counted unless you turn
  them off under it; BLU's from the Dual Wield and Store TP tiers you set there; saved in char.lua, `EditorTPOptions`).
  A set that leaves Main unchanged uses the weapons you wear (it says so). For a weapon set's TP: select it under
  WEAPONS, tick Include inherited gear and set **Base** to the armor set it fights in (`Weapon_Godhands`, Base
  `Tp_Default`); a blue line under the meter says when that is still to do. Not on your current job: counted at 99
  with no sub job. A day, time, weather or area bonus shows beside its stat, the total then in brackets:
  `VIT +192 (+212 On Darksdays)`. A Unity Ranking bonus counts at its bottom, its top in brackets:
  `DEF +695 (+700 at top Unity rank)`. Set bonuses the text gives no number for count by the pieces worn: Reforged
  Artifact +2/+3/+4 and Regal Earring/Ring (2-5+ pieces: Accuracy, Ranged and Magic Accuracy +15/+30/+45/+60) and
  Carmine +1 (Accuracy +20/+30/+40/+50), the Ambuscade +2 sets with their rings (one step at 2 pieces, one more
  a piece up to 5: Sulevia's Subtle Blow +5, Hizamaru Counter +4%, Inyanga Refresh +1, Meghanada Regen +3, Jhakri
  Fast Cast +3%, the Nyzul/Limbus ones' three stats +8), Denali (Accuracy +20), Moliones's (Accuracy +5) and Regal Belt
  (avatar Accuracy, Ranged and Magic Accuracy +15 with an Artifact piece). Empyrean +2 and Reforged Empyrean sets
  whose effect is a chance ("Set: Occ. absorbs damage taken", Blue magic, geomancy, "Attack occ. varies with HP")
  count as that chance: 2% at 2 pieces, +1% a piece, up to 5%; every Empyrean "Augments ..." set counts the same way
  (Boii/Ravager's "Augments Double Attack": doubled hits deal double damage). Fili/Aoidos' "Augments songs": recipients +1/+2/+3/+5 stat or +10/+20/+30/+50 MP (by the
  song's element) at 2/3/4/5 pieces. Item chances from BG-Wiki: Shadow Mantle (annuls physical damage 6%), Shadow
  Ring (magic 12%), Warder's Charm +1 and Engulfer Cape (absorbs magic damage ~5%; they do not stack). Rao +1 set:
  Martial Arts II +8/+12/+16/+20 at 2/3/4/5 pieces (its own row, not used by the TP meter). Conditions lists Latent
  effects, Set bonuses, Enchantments and buffs (**While up**: a line a job ability or spell owns, as Maculele Tiara
  +3's `Climactic Flourish: Critical hit rate+1 Critical hit damage +31%`): tick one to count it. A Buffs set has
  its own buff ticked (`Buffs_Ws['Climactic Flourish']`, both of `['Impetus&Footwork']`). **Not in the totals**
  (what can't be added up: Occasionally..., ranges) is folded under the totals: click to open.
  **What the set is for** comes first, at 0 too, under its kind's name: weapon skill sets (WSD, PDL, TP Bonus,
  Attack, Accuracy, Critical hit damage; an `ElementalWS` one: WSD, MAB, Magic damage, Magic accuracy, TP Bonus),
  `Tp_` sets (Store TP, Double/Triple/Quadruple Attack, Dual Wield, Accuracy, Attack, Critical hit rate, Subtle Blow
  and II), a name ending in `Burst` (Magic burst damage and II, MAB, Magic damage, Magic accuracy, Magic critical hit
  rate and damage, INT, Elemental magic skill), `Elemental Magic` / `Nuke` (the same but MBD), Precast (Fast Cast,
  Quick Magic), Preshot (Snapshot, Rapid Shot), Midshot (Ranged accuracy and attack, Store TP, AGI), cures (Cure
  potency and II, Healing magic skill, MND, Conserve MP), Enfeebling, Enhancing, Dark Magic and Idle (Refresh, Regen,
  Movement speed). `Buffs_Ws` / `Buffs_Tp` and `Hoxne_Ws` / `Hoxne_Tp` sets count as WS / TP sets. A spell's own
  set goes by its skill (`Drain`: Dark magic, `Fire V`: Nuke). Job ability sets show the stats that name the ability
  (`"Quick Draw"`, `"Random Deal" effect`) and its "Enhances ... effect" pieces; Quick Draw adds MAB and Magic
  accuracy, rolls Phantom Roll and its duration (`Phantom Roll`: every roll's pieces), waltzes Waltz potency and
  delay. Then only the caps and meters that kind uses (TP sets: haste, DT, Multi-attack, TP a hit; WS: Multi-attack;
  Precast: Fast Cast, Quick Magic...), and the other stats folded under **All stats**. "Enhances ... effect" lines
  are no longer notes.
  **Pinned** stats come next and always show: click a stat's name to pin or unpin it (the same pins as Compare's).
  **Weapons** (beside Base): the weapon mode the preview fights with. Its `Weapon_` set's Main, Sub, Range and Ammo
  go on as the game's weapon layer does: engaged, over the sets; idle, where the idle sets name no weapon; a weapon
  skill, spell or ability, under the set. Its sets come too (`Ws_Naegling`, `['Savage Blade_Naegling']`). Auto: your
  `/wm` mode in game now; a set named for a mode (`Tp_Naegling`) uses that one.
- **Compare:** both sets' stats and the difference, or slot by slot. **Pinned** stats come first and always show, equal or not (DT, PDT, MDT, HP, MP, STR, Weapon skill damage to start): click a stat's name to pin or unpin it (Stats too). Pins are each job's own (saved in char.lua, `EditorComparePins`: `{ MNK = { 'Kick Attacks', 'HP' } }`; a job with no list of its own uses `all`, else the start list).
- **BLU spell lists:** a rule's "in GoomSwap's spell list" tooltip lists the spells; change them in GoomSwap settings, BLU options (`BluMagDebuff`... written to BLU.lua).
- **Related:** the sets that go on with this one, in order. The ones you don't have are listed with **make**.
- **To fill:** slots left out, missing or in a bag you can't equip from. Click one, pick the item, and you are back
  in the list for the next. **Fill all** puts one pick in every listed use.

![Equip order: each layer's pieces as icons, what it wore and why (in game)](gcedit_order.png)

![Caps over the Stats totals (mockup)](gcedit_caps.png)

![Related: modes, the weapon loadouts in one entry, a buff set and its Hoxne version (mockup)](gcedit_related.png)

## Moving gear between bags

- **A slot's piece** (right-click the slot): **Move it to** Inventory (to trade it, say to augment it) or a Wardrobe
  with room. The exact copy the slot names moves, augments and all. A piece you are wearing is taken off first and
  its slot kept empty, so a set doesn't put it back on while you trade it. **Put back** (under the top bar) or
  `/gcmove release` returns it to the bag it came from (augmented since or not), then lets the slot swap again.
- **Get its gear** (the **Bags** tab, or a set's **More...** or right-click): its pieces in bags you can't equip from (Satchel, Safe...)
  go into a Wardrobe with room for all of them, else Inventory.
- **Put them away in** (Unused gear): see above.
- **All bags** (the **Bags** tab): every bag with how full it is, and what is in the one you pick (any item, not only
  gear; **Find** narrows it). **Drag** an item onto a bag on the left to move it there (a ticked item takes the other
  ticked ones with it), or tick items and **Move N to** a bag. Safe, Storage, Locker and Safe 2 are listed everywhere
  and move in your Mog House. **Drop N...** (Inventory only, as the game's own menu) throws ticked items away: it asks
  first, and for a single stack, how many; from the companion app, the game asks too (a **Drop** / **Keep** window).
  Worn items, your bazaar's and an equipped linkshell stay.

How: one move at a time, each checked landed before the next. A move between two bags that aren't Inventory goes
through Inventory, so it needs one free Inventory slot. With [Bellhop](https://github.com/ThornyFFXI/Bellhop) loaded
(`/load bellhop`), a piece whose item is the only one of it in its bag moves with `/bh get` / `/bh put`; otherwise
(two copies of one item, or no Bellhop) GoomSwap sends the game's item-move packet for that exact slot. What is in reach is
LuAshitacast's: Safe, Safe 2 and Locker in your Mog House or by a Nomad Moogle; Storage in your Mog House. **Stop** (under the top bar) or
`/gcmove cancel` stops after the move in flight. Drops go the same way: one at a time, each checked gone before the
next, with the game's item-drop packet for that exact Inventory slot.

## Across job files

- **The file name** opens your other job files. They are edited without changing your active job, and saved with
  **Save file**.
- **Copy to other jobs** (right-click a set): its pieces into the job files you tick. A piece that job can't wear is
  left out and listed.
- **Find in every job file** (right-click a slot): every set that names the item.
- **/wm order** (right-click a `Weapon_` set): its place in the `/wm` cycle.
- **Unused** (filter): sets nothing seems to look for. **Delete these** stages them. Check first: a set your code
  builds a name for can look unused.
- **Unused gear** (the **Bags** tab): gear in your Inventory and Wardrobes that nothing of this character names.
  Tick what to store (a piece may still be used by hand or a macro), then **Put N away in** a storage bag you can
  reach (worn pieces stay).

![Backups, Unused gear, and the Replace-in-all offer (mockup)](gcedit_tools.png)

## Settings

**GoomSwap settings** (top bar) is GoomSwap's own behaviour, for every job file: what an include file's settings are
in GearSwap or LuAshitacast. The editor's own look is in **Editor**.

- Each setting has a plain name (hover: what it does and its key), its value, and where it comes from: **default**,
  **Everyone** (the shared file), your character (`char.lua`) or this job.
- **Applies to** picks where a change goes: all your jobs, this job, or everyone.
- Categories on the left, **find a setting** to search, and this job's options (macro book and page, weapons, picks,
  Packer...).
- **Modes**: every mode list for this job in one place: `/wm` (one per `Weapon_` set), weapons on load, `/wm` roles,
  the `/mw` `/subw` `/rw` `/ammoset` picks, `/mset` and `/nukeset` modes (chips: add, take out), the fixed ones
  (`/idleset`, `/wsset`...) and the bar pills you hide (`BarHide`).
- A setting with a few values (Editor spacing, Moonshade ear, theme...) is a picker; the pills at the top say what
  each colour of "where it comes from" means. The window is never narrower than a full setting name.
- `char.lua` and the shared file are written at once. Changes for this job wait for **Save + reload**.
- A value the engine would refuse is refused here. Details: [Settings](settings.md).

## Save and backups

- **Save + reload** shows a review (each set before and after, new, deleted and renamed sets, modes). Cancel writes
  nothing.
- Saving checks the file didn't change on disk and still loads, writes a dated backup, then reloads.
- Only the sets, rules and settings you changed are rewritten. A set written as code is shown, not edited.
- **Backups** (GoomSwap settings' Home; the Editor menu goes there): this file's backups, newest first, each with what
  differs. **Compare** or **Restore** one. They are in the `backups` folder beside the file (`<Name>_<id>\backups\`);
  the newest 3 are kept (`EditorBackupKeep`; `0` keeps all). Backups from before that folder, beside their files, move
  into it when the editor opens.
