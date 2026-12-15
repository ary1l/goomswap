# What the engine does

[← Back to the README](../README.md)

## Weapons

- `/wm` is the weapons you return to; action sets that name weapons still swap them.
- Out of combat, idle sets' own weapons win (`IdleWeapons`).
- At `WeaponTPGuard`+ TP, Main/Sub/Range stay on (Aftermath too: `AftermathHold`). Weapon commands always swap.
- `Weapon_<Mode>_1h` is worn when you can't dual wield.
- Slot picks `/mw` `/subw` `/rw` beat the mode for their slot until a `/wm` mode whose set names that slot.
- COR/RNG: `/wm` is the melee pair, `/rw` the gun or bow.

## Defense, locks, Hoxne

- `/aminon`: `Aminon` set (else `mdt`), weapons locked on.
- `/lock` beats everything until `/unlock`.
- `/hoxne`: Ampulla kept in Ammo, used 3s after Enchantment ends. Off on zoning.

## Magic burst

`Burst` goes on when a nuke lands in a live skillchain of its element (within `MBWindow`, 10s). `/burst`: every nuke.

## Spells that need an item

Put on for you, on any job; the spell is cancelled if you don't carry it: Dispelga (Daybreak), Impact (Crepuscular or
Twilight Cloak), Honor March (Marsyas), Aria of Passion (Loughnashade). List: `gcinclude.SpellItems`.

## Items

- **Get gear** (`/meeb gear`, editor button): every set's gear plus the Packer lists. Gear goes from your other
  bags into the first of `GearBags` with room (default Wardrobe 1-8, then Inventory). Gear there that this job doesn't
  use moves out to `PutAwayBags` (default Satchel, Sack, Case, Safe, Safe 2; Locker and Storage can be added), but only when room is
  needed. No other bag is ever used. Both are set in `/meeb edit` Settings, Items & Packer; drag to reorder. Supplies in
  the Packer lists (food, Remedies, Silent Oil...) come into Inventory as whole stacks until it holds the count; what
  Inventory already holds counts first. By a Porter Moogle, pieces you own nowhere come off your storage slips first.
- **Packer lists**, in `/meeb edit` Settings, Items & Packer (Change for picks which): everyone (`Packer` in
  `meebswap-shared.lua`), this character on every job (`Packer` in `char.lua`), this job (the job file's
  `profile.Packer`, written by Save). For an item, the most specific list wins; "none here" leaves it out of one job.
  Add items by name or id; each row shows what you have.
- **Pack** (`/meeb pack`, by a Porter Moogle): gear this job doesn't use goes onto your storage slips.
  `PackExclude` (in `char.lua`, or `meebswap-shared.lua` for every character) lists items Pack never stores: `/meeb edit` Settings, Items & Packer,
  or right-click an item in the Bags tab, Never pack. `/meeb swap preview` lists what `/meeb swap` would do, in its
  order (onto slips, off slips, into your bags), moving nothing.
- `/meeb swap`: both, like Windower's `//po swap`. `/meeb swap stop` is the escape: it ends the run, drops queued bag
  moves and backs out of the moogle's menu.
- `/meeb swap auto` flips this character's swap after a job change on (Pack, then Get gear) or off; `/meeb swap auto gear`
  sets Get gear only. Saved in `char.lua` (`AutoSwapOnJob`), the same as the editor's On job change.
- Older names still work: `/meeb swap gear` is `/meeb gear`, `/meeb swap pack` is `/meeb pack`.
- Built in: no Packer plugin or Porter addon. Never touched: worn, bazaar and linkshell items. Non-gear only moves
  into Inventory as a listed supply. Stacks are never split or merged.
- Inventory full: you're told at the start. Anything that didn't fit is listed at the end.
- `/mbu <item>`: equip, wait, use an enchanted item (`/mbu Nexus Cape`). Warp Ring and the Dim. Rings have their own: `/warpring` `/mea` `/holla` `/dem`.

## Action checks

Cancelled before gear moves, reason in chat: KO, sleep/stun/terror/charm, Mute, Silence, Amnesia, recast, already
casting. Sneak / Spectral Jig / Stoneskin already up: cancelled with `/cancel`, then sent again.
