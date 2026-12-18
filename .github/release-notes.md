## MeebSwap 0.99.12

**New**
- Gear grid: Copy to every character (its right-click menu, its settings page, or `/meeb grid copy`) sends its spot, scale, opacity, background and lock to your other characters, so you set it up once. Characters already logged in with the grid shown take it within a few seconds, with no reload.

**Fixed**
- Get gear by a Porter Moogle: with Inventory nearly full it kept moving this job's gear into the Wardrobes and taking more off your slips only three times, then stopped with "Inventory is full". Now it goes on as long as each round makes room, and stops only when nothing more fits.

## MeebSwap 0.99.11

**Fixed**
- The "won't go on" ammo stop from 0.99.10 is gone: it could stop set ammo like BLU's pebble by mistake. Ammo that doesn't fit your ranged weapon is still never sent.

## MeebSwap 0.99.10

Auto True Shot now knows your bow, crossbow or gun by itself, and you can make True Shot sets for Double Shot and other shot buffs.

**New**
- Auto True Shot reads the weapon kind from the item (longbow, shortbow, crossbow, gun, cannon; list from LandSandBoat), so most players need no TrueShotWeapons list. A TrueShotWeapons entry still wins. `/trueshot` shows the item and where its kind came from.
- True Shot combo sets: in True Shot range, after `Midshot_TrueShot`, each set the shot wore gets its `<set>_TrueShot`, like `DoubleShot_TrueShot`, so you pick which pieces win when both apply.
- Ammo that fits your ranged weapon: RangeAmmo now takes a kind (Bow, Crossbow, Gun, Cannon) as well as a weapon name, and a TP and a WS ammo, like `Gun = { TP = 'Chrono Bullet', WS = 'Living Bullet' }`. A set's own ammo stays when it fits (a magical WS set's bullet); ammo that doesn't fit the weapon you have on becomes your pick, or isn't sent at all.
- Sets your job rules put on (like a Double Shot rule's set) now also get their /rset versions, like `DoubleShot_Acc`.
- Shot sets by gun: with no `Midshot_<mode>` for your /wm mode, `Midshot_<gun>` goes on by the gun in your Range slot (`Midshot_Anarchy` for Anarchy +2, `Midshot_DeathPenalty` for Death Penalty), so two weapon modes on one gun share its shot sets. Case, spaces, `_` and +N don't matter. The same for Preshot.
- Buff sets for one weapon skill: `['Buffs_Ws_Last Stand'] = { ['Aftermath: Lv.3'] = {...}, ['Aftermath: Lv.3&Haste'] = {...} }` goes on for that weapon skill only, over `Buffs_Ws`. `&` means all of those buffs are up.
- Set editor: More > Create sets from this... lists every layered set a set can have (weapon mode, gun, /mset, /wsset, /rset, /magset, buffs, /idleset), named for you: tick, Make. Or type an ending, checked as you type.
- Set naming guide: `docs/set-naming.md`, every ending and when it's worn.
- Set editor Issues: a set name with a near-miss word (`Midshot_Armagedon`) asks "did you mean", and two sets for the same gun say which one is worn.

**Fixed**
- Updates use the new GitHub names (meebSwap, MeebUI, meebSuite) first; the old names still work.
- Set editor: a weapon-mode version's "Used for" line says it goes on while /wm is that mode's name, not whenever you hold that weapon.
- Ammo the game won't put on (like bullets with a crossbow from Ammo mode) is no longer re-sent every moment, which made your character blink. MeebSwap stops after a few seconds, says so once, and tries again when you change the ranged weapon.

## MeebSwap 0.99.9

The app is MeebSuite.exe now, and only one copy opens at a time.

**New**
- The app is MeebSuite.exe, with Meeble as its icon. Old GoomSuite.exe shortcuts still open it.
- One app at a time: a second start says MeebSuite is already open.
- MeebUI's App button starts the app, and its Equipment window shows your worn gear's totals and augments.
- Gear grid: kept on screen and sized by screen height (1440p and 4K), with a reset.
- App Home: Characters and Updates in one card, and Reload all beside Characters.

## MeebSwap 0.99.8

GoomSwap is MeebSwap now, with `/meeb` commands, ranged and magic modes, and a new app Home. Your GoomSwap data comes over by itself.

**New**
- New name: MeebSwap, in the MeebSuite app. Commands are `/meeb <word>` or `/mb <word>` (`/meeb edit` was `/gcedit`); `/gce` is now `/mbu`. A key still bound to an old `/gc...` command keeps working. GoomSwap's data carries over on load.
- Ranged modes (`/rset`, bar pill "ra"): a job file with `gcinclude.RangedModes = { 'Acc', ... }` wears `Preshot_<mode>` / `Midshot_<mode>` on shots.
- Magic modes (`/magset`, bar pill "mag", Shift+F11) on every job, replacing nuke modes. Built in: Default, Macc and OccultAcumen; `gcinclude.MagicModes = { ... }` sets your own. Each wears `Midcast_<mode>` and `<set>_<mode>` (like `Nuke_Macc`) on every spell's midcast, and rules can check it. Fast cast is left alone.
- `/nukeset`, `gcinclude.NukeModes` and rules that check nukeset still work: they are read as `/magset` (Power is Default).
- Auto True Shot (`/trueshot`, on by default): wears `Midshot_TrueShot` when you shoot from the weapon's sweet spot. It does nothing without that set.
- App Home: cards for Characters, Updates and Open. Updates shows each part (MeebSwap, MeebUI, LuAshitacast, DecentWarp) with its own Update, plus Update all and Reload all.
- Gear grid settings have their own page (`/meeb grid settings`, or right-click the grid > All grid settings).
- Set up: Loaded at start reads `/exec` scripts and load lines with arguments, and names the lines it misses.

**Fixed**
- Right-clicking the gear grid no longer turns it off with an error.
- After zoning, MeebSwap waits until your bags are loaded, so a carried weapon no longer reads as missing.
