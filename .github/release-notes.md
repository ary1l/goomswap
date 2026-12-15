## MeebSwap 0.99.1

A rebuilt MeebSuite app Home, a gear grid you set up with a right-click, and Shorthand item lookup. MeebSwap and MeebUI now share one version number. Nothing changes in how MeebSwap swaps gear.

**New**
- App Home: updates on one card (Update now or Check, Reload MeebUI + MeebSwap, What's new), a dot and one word per addon in the game table, and one window at a time.
- Click a character's name anywhere in the app to open its set editor.
- Gear grid (`/gcgrid`): right-click around the icons for Lock, Scale, Background, Icon opacity, Reset and Hide, also in `/gcedit` Settings > Bar & HUD. It snaps and attaches in MeebUI's Move windows.
- Shorthand: find an item, ability, spell or weaponskill by name to fill in its id; Add starts with the game's command; easier adding and saving.
- `/gchelp` opens a searchable help window (`/gchelp chat` prints the old list).
- Packer: lists for everyone, all jobs or this job; find items by name or id.
- Gear stat card: tidier layout, augments in blue, the item's cap or requirement beside its name.
- MeebSwap settings show how many edits are waiting, with Save + reload in the window.
- Colour presets: the same 16 as MeebUI, with text accents lightened where they were hard to read.

**Changed**
- Commands: `/gcgrid` is the worn-gear grid, `/gcgear` is Get gear, `/gcpack` is Pack. `/gcswap` does both as before; `/gcswap auto on|off|gear` sets swapping on job change.
- `/ontic` and `/shard` are gone. Use Shorthand entries for those item uses.

**Fixed**
- A Sub weapon with no Main is no longer sent again with every packet.
- Reloads after an update go once per game folder and wait their turn, so nothing is sent twice.
- A failed Dev or Alpha download retries once on its own.
- A game with an older MeebSwap that turns down the app's reload says what to type there.
- Bug report: Send says when the note is too short.
