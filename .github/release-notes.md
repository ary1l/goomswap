## MeebSwap 0.99.8

GoomSwap is MeebSwap now, with `/meeb` commands, ranged and magic modes, and a new app Home. Your GoomSwap data comes over by itself.

**New**
- New name: MeebSwap, in the MeebSuite app. Commands are `/meeb <word>` or `/mb <word>` (`/meeb edit` was `/gcedit`); `/gce` is now `/mbu`. A key still bound to an old `/gc...` command keeps working. GoomSwap's data carries over on load.
- Ranged modes (`/rset`, bar pill "ra"): a job file with `gcinclude.RangedModes = { 'Acc', ... }` wears `Preshot_<mode>` / `Midshot_<mode>` on shots.
- Magic modes (`/magset`, bar pill "mag", Ctrl+F11): a job file with `gcinclude.MagicModes = { 'OA', 'Acc' }` wears `Midcast_<mode>` and `<set>_<mode>` on every spell's midcast. Fast cast is left alone.
- Auto True Shot (`/trueshot`, on by default): wears `Midshot_TrueShot` when you shoot from the weapon's sweet spot. It does nothing without that set.
- App Home: cards for Characters, Updates and Open. Updates shows each part (MeebSwap, MeebUI, LuAshitacast, DecentWarp) with its own Update, plus Update all and Reload all.
- Gear grid settings have their own page (`/meeb grid settings`, or right-click the grid > All grid settings).
- Set up: Loaded at start reads `/exec` scripts and load lines with arguments, and names the lines it misses.

**Fixed**
- Right-clicking the gear grid no longer turns it off with an error.
- After zoning, MeebSwap waits until your bags are loaded, so a carried weapon no longer reads as missing.
