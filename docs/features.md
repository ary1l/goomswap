# What the engine does

[← Back to the README](../README.md)

## Weapons

- `/wm` is the weapons you return to; action sets that name weapons still swap them.
- Out of combat, idle sets' own weapons win (`IdleWeapons`).
- At `WeaponTPGuard`+ TP, Main/Sub/Range stay on (Aftermath too: `AftermathHold`). Weapon commands always swap.
- `Weapon_<Mode>_1h` is worn when you can't dual wield.
- Slot picks `/mw` `/subw` `/rw` beat the mode for their slot until the next `/wm`.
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

- `/lac gear` ([Packer](https://github.com/ThornyFFXI/Packer)): gathers every set's gear, plus GoomSwap's own items.
- **Get gear** / **Pack** (`/gcswap`, editor buttons): Packer + [Porter](https://github.com/ThornyFFXI/Porter);
  unpack this job's slips, or pack what nothing names, by a Porter Moogle.
- `/gce <item>`: equip, wait, use an enchanted item (`/gce Warp Ring`). `/warpring` `/mea` `/holla` `/dem`.

## Action checks

Cancelled before gear moves, reason in chat: KO, sleep/stun/terror/charm, Mute, Silence, Amnesia, recast, already
casting. Sneak / Spectral Jig / Stoneskin already up: cancelled with `/cancel`, then sent again.
