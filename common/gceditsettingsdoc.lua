-- /meeb edit Settings: what each setting does and an example in the form its box takes (a number as is, text without
-- quotes, a table as Lua; nil for a checkbox). From the comments beside the defaults (gcruntime.lua, Settings) and
-- docs/settings.md, docs/commands.md (Keys). job: the job file's own options (docs/sets.md Job file, gcinclude.lua).
local settings = {
    Messages = { 'A chat line on every mode change and /gc toggle (DT, TH, Kite...); some always show.' },
    AutoGear = { 'Master switch for the auto sets: Idle_Regen, Idle_Refresh, Dt, Pet_Dt (by the HP/MP % below). /autogear changes them in game.' },
    WScheck = { "Cancels a weapon skill when the target is out of its reach, so the TP isn't wasted.\n"
        .. "Reach, center to center: the weapon skill's range plus your body and the mob's (a big mob reaches "
        .. 'further). Ranges: most 3; Gust Slash, Cyclone, Mistral Axe, Bora Axe 14; bows and guns 20 (21 at '
        .. 'least); Blast Arrow, Blast Shot, Numbing Shot 5.\n'
        .. 'Never less than WS range (yalms), nor than your auto-attacks already reached on that mob.\n'
        .. 'Not checked: Myrkr, Dagan, Moonlight, Starlight (on you).' },
    WSdistance = { 'The least reach in yalms (center to center) a weapon skill gets, while WScheck is on; '
        .. 'a big mob gets more.', '5' },
    AutoTrueShot = { "On a ranged attack in your weapon's True Shot sweet spot, Midshot_TrueShot goes on over the shot's "
        .. 'gear (never Main/Sub/Range/Ammo). Sweet spot past both bodies, center to center: gun 3-4.1, shortbow '
        .. '4-6.3, crossbow 5-8.4, longbow 6-9.4, throwing 0-1.3 yalms; a big mob moves it out. /trueshot shows your '
        .. 'weapon, its kind and the target\'s distance; /trueshot off turns it off. No Midshot_TrueShot set, or a '
        .. 'weapon kind not known: nothing changes. Untested.' },
    TrueShotWeapons = { 'A weapon\'s kind when the game data doesn\'t give it (or a window of your own, in yalms past '
        .. 'both bodies): longbow, shortbow, crossbow, gun, cannon or throwing.', "{ ['Gandiva'] = 'longbow' }" },
    RegenGearHPP = { 'Idle_Regen below this HP %, out of combat only. 0 = never.', '60' },
    RefreshGearMPP = { 'Idle_Refresh below this MP %, out of combat only. 0 = never.', '60' },
    DTGearHPP = { 'Dt below this HP %, in any status. 0 = never.', '50' },
    PetDTGearHPP = { 'Pet_Dt below this pet HP %. 0 = never.', '50' },
    MoonshadeTP = { 'Moonshade Earring on every weapon skill below this TP, never at or above it. 0 = left alone.', '1750' },
    MoonshadeSlot = { 'The ear Moonshade goes in (default Ear1, the left ear); the other one when the WS set has an '
        .. 'earring there that works in that ear only. A WS set with Moonshade in an ear keeps it in that ear.',
        'Ear1' },
    MoonshadeSkip = { 'Weapon skills that never get Moonshade. The default: ones whose TP changes little or no damage (Wildfire, Coronach, Decimation, Shijin Spiral; Victory Smite and Jishnu\'s Radiance, crit rate). Replaces the whole list.', "{ 'Wildfire', 'Myrkr' }" },
    DisplayBar = { "The status bar on load. Once /meeb bar or a drag saved this character's bar (meebswap\\bar\\<name>.txt), its on/off wins." },
    BarKeys = { "Each mode's key (from Keys) in its pill on the bar, in a small keycap: F7 in the weapon, A+F9 (Alt+F9)... The pill grows to fit its key beside the whole value. Its hover lists every key in full; right-click a pill to change or clear its key. Once /meeb bar keys saved this character's choice (meebswap\\bar\\<name>.txt), it wins." },
    DisplayBarX = { "The bar's x position on screen. Not set: centred at the top, or flush right with the HUD on. A drag or /meeb bar pos saves a spot that wins; /meeb bar reset.", '400' },
    DisplayBarY = { "The bar's y position on screen. A drag or /meeb bar pos saves a spot that wins; /meeb bar reset.", '0' },
    AutoSwapOnJob = { 'After a job change (not a reload), about 6s in. off: nothing. gear: Get gear (the new job\'s gear into your Wardrobes and its Packer supplies into Inventory; by a Porter Moogle, pieces you own nowhere come off your storage slips first). swap: by a Porter Moogle Pack what the new job does not use, then Get gear (/meeb swap); away from one, Get gear only. Replaces Get gear on job change and Pack on job change. In chat: /meeb swap auto [on|off|gear].' },
    warp_Ring = { '/warpring: held in Ring2, used once its equip delay is up, then your normal ring comes back.', 'Warp Ring' },
    mea_Ring = { '/mea: held in Ring2, used once its equip delay is up, then your normal ring comes back.', 'Dim. Ring (Mea)' },
    dem_Ring = { '/dem: held in Ring2, used once its equip delay is up, then your normal ring comes back.', 'Dim. Ring (Dem)' },
    holla_Ring = { '/holla: held in Ring2, used once its equip delay is up, then your normal ring comes back.', 'Dim. Ring (Holla)' },
    WeaponTPGuard = { 'At or above this TP, Main/Sub/Range stay on against automatic swaps; /wm, /mw... still swap. 0 = action sets always get their weapons.', '1000' },
    IdleWeapons = { 'Not engaged: weapons your idle sets name (Idle, Town, Dt...) beat the weapon mode; engaging puts the mode\'s on, at any TP. Off = the weapon mode always.' },
    AftermathHold = { 'Aftermath up: Main/Sub/Range stay on against idle/engaged swaps; spells still get theirs; /wm still swaps.' },
    HoldExempt = { 'Spell skills (every spell of it) and ability types (Corsair Roll: every roll, not Corsair\'s Roll '
        .. 'alone) that always get their weapon swaps; a spell or ability name works '
        .. 'too (Dread Spikes).', "{ 'Singing', 'Geomancy', 'Corsair Roll', 'Dread Spikes' }" },
    SmartSwap = { 'Keeps Main/Sub/Range on for the Never swap weapons for spells instead of losing TP to a swap '
        .. '(/smartswap).' },
    SmartSwapTP = { 'SmartSwap acts only at or above this TP.', '1' },
    KeepWeaponsFor = { "Casting these keeps the weapons you hold (Main, Sub, Range), so you don't lose TP. Needs "
        .. 'SmartSwap on and your TP at least SmartSwap from TP; it wins over Always swap weapons for.\n'
        .. 'A spell is its exact name. "Cure/Cura... while Daybreak or Bunzi\'s Rod in hand": any spell starting '
        .. 'with Cure or Cura, only while one of those is in Main or Sub.',
        "{ 'Dia II', { Spells = { 'Cure' }, Worn = { 'Daybreak' } } }" },
    EditorKeepSize = { 'Off: the editor and MeebSwap settings open at their usual spot and size each time. On: they '
        .. 'open where and as big as you left them.' },
    EditorSpacing = { "The set editor's slot cards: Compact (icons; name and stats on hover) or Comfortable (each piece named). Its Editor menu sets it too.", 'Comfortable' },
    EditorIgnoreSuggestions = { 'Exact set names /meeb edit no longer suggests (the add list, Related tab), any case.', "{ 'Singing' }" },
    EditorBackupKeep = { 'Newest dated /meeb edit backups kept per job file after a save. 0 = keep all.', '3' },
    EditorGroups = { 'Your /meeb edit headings and their order; the heading menus write it.', "{ 'Weapons', 'Idle', { 'Two-handed', 'Tp_Chango' } }" },
    EditorHidden = { 'Headings /meeb edit hides: on every job (all) or on one job.', "{ all = { 'Received' }, WAR = { 'Hoxne' } }" },
    EditorSort = { "How a heading sorts its sets: 'file' (the default), 'az' or 'own'.", "{ Melee = 'own', Casting = 'az' }" },
    EditorOrder = { "A heading's sets in your order (EditorSort 'own'); the rest follow in file order.", "{ Melee = { 'Tp_Default', 'Tp_Chango' } }" },
    EnchantWindow = { 'Seconds to wait when an enchanted item has no equip delay in its data.', '12' },
    EnchantDelays = { "An item's wait in seconds, in place of its equip delay.", "{ ['Reraise Earring'] = 30 }" },
    ReceivedSets = { 'Spell or ability name (lowercase, matched as a start) -> the set worn while it is on its way to you. This list replaces the whole default one.', "{ ['cure'] = 'Cure_Received', ['phalanx'] = 'Phalanx_Received' }" },
    ReceivedWindow = { 'Seconds received gear stays on before it gives up.', '8' },
    BarMenuHover = { "The bar's mode menus: each value's load-on and skip buttons drawn only while the mouse is on its row (set ones always show)." },
    Modes = { "Per job, each mode's order, the value it loads on and the values a click or its key skips, set from the bar (right-click a value in a pill's menu). Wins over the job file's (Settings, Modes, Cycling and load).", "{ PLD = { TankSet = { order = { 'Main', 'None', 'MEVA' }, start = 'Main', skip = { 'MEVA' } } } }" },
    MyBoxes = { "Your characters that get the Multisend 'received' notice. Only needed when boxes aren't found by the HUD state file.", "{ 'YourMain', 'YourBox' }" },
    ElementReport = { 'A chat line naming the obi/Orpheus/ring/back each nuke or weapon skill got.' },
    OrpheusPoints = { "{ yalms, affinity % } points for Orpheus's Sash, a straight line between; add tested points in order.", '{ { 1.93, 15 }, { 13, 1 } }' },
    ElementGear = { "Waist (and ring, back) by the spell's element, day and weather: Obis, AnyObi, Distance (Orpheus), DistanceMax, Ring (unset: your Zodiac Ring when you have one; false: never), RingSlot, Back, Cures, BackOnCures, Keep. Replaces the whole table: keep the keys you use.", "{ Obis = { Dark = 'Anrin Obi' }, AnyObi = 'Hachirin-no-Obi', Distance = \"Orpheus's Sash\", RingSlot = 'Ring2', Keep = { 'Oneiros Rope' } }" },
    MBWindow = { 'Magic burst window in seconds from the skillchain; another weapon skill on the mob ends it.', '10' },
    MBSkills = { 'Spell skills that wear Burst when they land in a live skillchain.', "{ 'Elemental Magic', 'Dark Magic' }" },
    ElementSkills = { 'Spell skills that get the obi, Orpheus and element ring. Weapon skills get them from Elemental weapon skills (Trueflight, Leaden Salute, Wildfire...).', "{ 'Elemental Magic', 'Blue Magic' }" },
    ElementalWS = { 'Elemental weapon skills and their element, for the same element gear. Replaces the whole list.', "{ ['Aeolian Edge'] = 'Wind', ['Leaden Salute'] = 'Dark' }" },
    CombatWindow = { 'Seconds you count as in combat after a monster hits you or a party member, or you act on one (auto Idle_Regen/Idle_Refresh wait for it).', '6' },
    SIRSkip = { "Spells /sir never goes over, on every job (their own set stays); a job's gcinclude.SIRSkip adds to it.", "{ 'Absorb-TP', 'Stun' }" },
    THSkip = { "Spells /th never goes over (their own set stays); a job's gcinclude.THSkip adds to it.", "{ 'Absorb-TP', 'Stun' }" },
    HoxneItem = { 'What the Hoxne states keep in your ammo slot.', 'Hoxne Ampulla' },
    HoxneLockSlots = { 'Slots the Hoxne Locked state locks.', "{ 'Ammo', 'Range' }" },
    HoxneAutoUse = { "Hoxne Locked: uses the Ampulla when it is in ammo and Enchantment isn't up." },
    Keybinds = { 'Your keys, the whole list: { key, command }. ^ Ctrl, ! Alt, + Shift, @ Win, # Apps. A command starting with / is bound as is. {} = none.', "{ { 'F7', 'wm' }, { '^F1', '/ja \"Provoke\" <t>' } }" },
    XIRollSet = { 'Worn idle while a Corsair roll sits at 11, when the job file has no XIRoll set.', "{ Ring2 = \"Roller's Ring\" }" },
    HUDOwners = { 'Your main(s): the HUD (the other boxes, under /meeb bar) on with every load; others: /meeb hud.', "{ 'YourMain' }" },
    Theme = { "Colour preset shared with MeebUI: false = MeebUI's; a preset name (/meeb bar theme lists them); 'meebswap' = MeebSwap's own. Typed as Lua.", "'ocean'" },
    HUDAbbr = { 'Extra short names you can type for a value (/wm carn).', "{ ['Carnwenhan'] = 'Carn' }" },
    WeaponClass = { "The bar's weapon colour for items it doesn't know: relic, mythic, empyrean, prime, aeonic or tpbonus.", "{ ['Item Name'] = 'tpbonus' }" },
    LockstyleSet = { '/lockstyleset N 4s after load and job change; a job file can set its own.', '3' },
    Macros = { 'Your macro book and page at load and job change, as book/page: 8/2 is /macro book 8, then /macro set 2 '
        .. '(books 1-40, pages 1-10). 8 alone: the book only; /2 alone: page 2 of the book you are on. Set it for one '
        .. 'job (Change for: that job, or the This job tab) so each job opens on its own.\noff (or the box emptied): no '
        .. 'macro swap, your macros stay as they are; on one job, off wins over a book set for all jobs.', '8/2' },
    GearBags = { 'Where Get gear puts this job\'s gear, the first bag with room, in this order. Inventory and '
        .. 'Wardrobe 1-8 only; leave Inventory out to keep gear out of it. Wardrobes not listed are never touched.',
        "{ 'Wardrobe 3', 'Wardrobe 4', 'Wardrobe' }" },
    PackExclude = { 'Pack never stores these on your storage slips, on any job. Item names, any capitals. Change '
        .. 'for: all jobs saves it for this character only. /meeb swap preview shows what Pack would store. In the Bags tab, '
        .. 'Unused gear: right-click a piece, Never pack.', "{ 'Nyame Helm', 'Malignance Boots' }" },
    PutAwayBags = { 'Where Get gear moves gear this job does not use, in this order, only when a gear bag needs room. '
        .. 'Satchel, Sack, Case, Safe, Safe 2, Locker, Storage only (Safe, Safe 2, Locker, Storage in your Mog House or by a Nomad '
        .. 'Moogle).', "{ 'Case', 'Sack' }" },
    CapacityCapes = { '/capacity wears the carried one worth most (Mecisto. Mantle by its augment).', "{ 'Aptitude Mantle +1', 'Mecisto. Mantle' }" },
    JubileeSlot = { 'The ring slot /jubilee uses.', 'Ring1' },
    BarHide = { "Bar pills left off, by the word on them: melee ws idle nuke weapon tank pup hoxne def sir th kite proc "
        .. "burst death harp lock. Its command and key still work. Default: harp, lock, proc; {} shows every pill.",
        "{ 'harp', 'lock', 'proc', 'kite' }" },
    SleepCancelStoneskin = { 'Asleep with Stoneskin up: /cancel Stoneskin so damage can wake you.' },
}

-- { name, what it does, example (Lua; nil: a checkbox), the value when the file sets none, read-only }
local job = {
    { 'WeaponModes', 'The /wm cycle: one Weapon_<Name> set each. Add one: + /wm mode (WEAPONS heading); take one out: delete its Weapon_ set (Save does the list); right-click a Weapon_ set to move it earlier or later.', nil, "{ 'None' }", true },
    { 'DefaultWeapons', "What /wm starts on at load and /wm default goes back to: a mode's name, or slots.", "{ Weapons = 'Naegling', Range = 'Anarchy +2' }", 'None' },
    { 'WeaponRoles', '/wm shortcuts: words of your own (lower case: aoe, melee...), each the /wm mode it picks. A shortcut wins over a mode of the same name.', "{ melee = 'Savage', ranged = 'Leaden', aoe = 'Club' }" },
    { 'MainModes', '/mw picks: these first, in order; every item your Weapon_ sets put in Main follows anyway.', "{ 'None', 'Naegling' }" },
    { 'SubModes', '/subw picks: these first, in order; every item your Weapon_ sets put in Sub follows anyway.', "{ 'None', 'Duban' }" },
    { 'RangeModes', '/rw picks: these first, in order; every item your Weapon_ sets put in Range follows anyway.', "{ 'None', 'Anarchy +2' }" },
    { 'AmmoModes', '/ammoset picks: ammo by name, None first. The cycle shows with two or more.', "{ 'None', 'Chrono Bullet' }", "{ 'None' }" },
    { 'WeaponItemMap', "A pick's name for one exact item, like an augment path (/mw rostama).", "{ RostamA = { Name = 'Rostam', AugPath = 'A' } }" },
    { 'AlwaysDualWield', 'Counts as able to dual wield whatever the support job (BLU: from its spells), so Weapon_<Mode>_1h is not used.', nil, 'false' },
    { 'MeleeModes', 'The /mset modes, Default first. + /mset mode (MELEE heading, Related tab) adds one too; a mode with no Tp_ set of its own wears Tp_Default.', "{ 'Default', 'SubtleBlow', 'Acc', 'Hybrid' }", "{ 'Default', 'SubtleBlow', 'Acc' }" },
    { 'RangedModes', "The /rset modes (ranged), Default added first. Each wears Preshot_<mode> / Midshot_<mode> on shots, then <each shot set worn>_<mode> (Midshot_<wm>_Acc), never Main/Sub/Range/Ammo (/wm keeps them). With a list, /mset acc no longer changes shot gear. None: no /rset, no ra pill.", "{ 'Acc', 'Crit' }", "none" },
    { 'MagicModes', "The /magset modes (every job; /nukeset is the same), Default added first. Each wears Midcast_<mode> on every spell's midcast, then <each midcast set worn>_<mode> (Nuke_Macc, ['Elemental Magic_OccultAcumen'], Cure_Macc), after the job file and job rules; _Self / _Burst / _Dt go over them (Nuke_Macc_Burst). Rules can read it too (mode magset Macc). Weapons in them are worn (MagicModesKeepWeapons leaves them out). While a mode is on, /mset no longer changes spell sets.", "{ 'Macc', 'OccultAcumen', 'Hybrid' }", "{ 'Macc', 'OccultAcumen' }" },
    { 'MagicModesKeepWeapons', "true: a /magset mode's sets never change Main/Sub/Range/Ammo (as /rset). Not set: they do, like any midcast set (SmartSwap still keeps weapons when it holds TP).", nil, 'false' },
    { 'NukeModes', "Old: the /nukeset list, from before /nukeset became /magset. Still read, as more /magset modes (its Power is Default). New files: MagicModes.", "{ 'Power', 'Macc', 'OccultAcumen' }", "none" },
    { 'profile.Packer', "LuAshitacast's own Packer list for this job: what Get gear fetches with every set's gear (supplies: kept in Inventory up to the count) and the items MeebSwap wears. This job's list: it wins over char.lua's (every job) and meebswap-shared.lua's (everyone) for an item it names; 0 leaves one out. A count, a stack (saved as its size) or all.", "{ 'Echo Drops', { Name = 'Trump Card', Quantity = 99 } }" },
    { 'SIRSkip', 'Spells /sir leaves alone on this job, on top of the SIRSkip setting.', "{ 'Phalanx' }" },
    { 'SIRDefault', '/sir starts on at load and job change on this job (/aminon still turns it off).', nil, 'false' },
    { 'THSkip', 'Spells /th leaves alone on this job, on top of the THSkip setting.', "{ 'Absorb-TP' }" },
    { 'CureObi', 'Hachirin-no-Obi on Cure, Cura, Curaga in Light day or weather: true or false here wins over ElementGear.Cures.', 'true', 'ElementGear.Cures' },
    { 'SafeAmmo', "Ammo put on when a shot is stopped for blocked ammo (Hauksbok): a name, or by its last word.", "{ Bullet = 'Chrono Bullet', Arrow = 'Chrono Arrow' }" },
    { 'RangeAmmo', "Ammo that fits the ranged weapon. Key: a weapon's name or a kind (Bow, Longbow, Shortbow, Crossbow, Gun, Cannon). Value: one ammo, or { TP = ..., WS = ... } (WS while weaponskilling). A set's own ammo stays when it fits; ammo that doesn't becomes this pick, or isn't sent when there is none.", "{ Gun = { TP = 'Chrono Bullet', WS = 'Living Bullet' }, Crossbow = 'Quelling Bolt' }" },
    { 'CORmsg', 'COR: lucky and unlucky roll number messages.', nil, 'true' },
    { 'LockstyleSet', '/lockstyleset N 4s after load and job change, on this job.', '3', 'the LockstyleSet setting' },
    { 'BluMagPhysical', "BLU: physical Blue Magic (the rules' BluPhysical).", "{ 'Sinker Drill', 'Heavy Strike' }",
        "MeebSwap's list" },
    { 'BluMagDebuff', "BLU: debuffs, magic accuracy first (the rules' BluMagicAccuracy).", "{ 'Dream Flower' }",
        "MeebSwap's list" },
    { 'BluMagStun', "BLU: stuns (the rules' BluStun).", "{ 'Head Butt' }", "MeebSwap's list" },
    { 'BluMagBuff', "BLU: buffs on you (the rules' CMP).", "{ 'Cocoon' }", "MeebSwap's list" },
    { 'BluMagSkill', "BLU: spells Blue Magic skill makes stronger (the rules' BluSkill).", "{ 'Metallic Body' }",
        "MeebSwap's list" },
    { 'BluMagCure', "BLU: cures (the rules' Cure).", "{ 'Magic Fruit' }", "MeebSwap's list" },
    { 'BluMagEnmity', "BLU: spells for enmity (the rules' Enmity).", "{ 'Jettatura' }", "MeebSwap's list" },
    { 'BluMagTH', 'BLU: AoE spells that tag every mob hit for Treasure Hunter.', "{ 'Dream Flower' }",
        "MeebSwap's list" },
}

-- Settings most never change (item names, game data, timing windows, what the editor's own menus write): shown
-- with Show all, when a file sets one, or in a search.
local advanced = {}
for _, k in ipairs({ 'HoxneItem', 'HoxneLockSlots', 'warp_Ring', 'mea_Ring', 'dem_Ring', 'holla_Ring', 'ElementalWS',
    'ReceivedSets', 'ReceivedWindow', 'OrpheusPoints', 'CombatWindow', 'MBWindow', 'EnchantWindow', 'EnchantDelays',
    'ElementSkills', 'CapacityCapes', 'XIRollSet', 'JubileeSlot', 'MoonshadeSlot', 'WeaponClass', 'HUDAbbr', 'MyBoxes',
    'DisplayBarX', 'DisplayBarY', 'EditorGroups', 'EditorHidden', 'EditorSort', 'EditorOrder', 'HoldExempt',
    'KeepWeaponsFor', 'WScheck', 'Modes' }) do
    advanced[k] = true
end

-- Number ranges: HP/MP % 0-100 (/autogear clamps the same), TP 0-3000 (the most TP there is), a count of backups
-- 0-1000 (gcsetfile Backups.Keep), seconds and yalms not below 0. { min, max (nil: none), whole numbers only }
local limits = {
    RegenGearHPP = { 0, 100, true }, RefreshGearMPP = { 0, 100, true }, DTGearHPP = { 0, 100, true },
    PetDTGearHPP = { 0, 100, true },
    MoonshadeTP = { 0, 3000, true }, WeaponTPGuard = { 0, 3000, true }, SmartSwapTP = { 0, 3000, true },
    EditorBackupKeep = { 0, 1000, true },
    WSdistance = { 0 }, EnchantWindow = { 0 }, ReceivedWindow = { 0 }, CombatWindow = { 0 }, MBWindow = { 0 },
    LockstyleSet = { 1, nil, true },
}

-- Job-file options the engine reads only on some jobs: shown on others only when the file sets them.
local jobOnly = {
    CORmsg = { COR = true },
    BluMagPhysical = { BLU = true }, BluMagDebuff = { BLU = true }, BluMagStun = { BLU = true },
    BluMagBuff = { BLU = true }, BluMagSkill = { BLU = true }, BluMagCure = { BLU = true },
    BluMagEnmity = { BLU = true }, BluMagTH = { BLU = true },
    NukeModes = {}, -- old: shown only for a job file that still has it
}

-- Plain names the Settings panel shows (the real key on hover), and the category each setting sits in.
local names = {
    Messages = 'Chat line on mode changes', AutoGear = 'Auto idle sets', WScheck = 'WS range check',
    WSdistance = 'WS range (yalms)', AutoTrueShot = 'Auto True Shot set', TrueShotWeapons = 'True Shot weapon kinds', RegenGearHPP = 'Regen gear below HP %', RefreshGearMPP = 'Refresh gear below MP %',
    DTGearHPP = 'DT gear below HP %', PetDTGearHPP = 'Pet DT gear below pet HP %', MoonshadeTP = 'Moonshade below TP',
    MoonshadeSlot = 'Moonshade ear', MoonshadeSkip = 'Weapon skills without Moonshade', DisplayBar = 'Bar on load', BarKeys = "Keys in the bar's pills",
    DisplayBarX = 'Bar position X', DisplayBarY = 'Bar position Y', warp_Ring = '/warpring ring', mea_Ring = '/mea ring',
    dem_Ring = '/dem ring', holla_Ring = '/holla ring', WeaponTPGuard = 'Keep weapons from TP',
    IdleWeapons = "Idle sets' weapons win out of combat", AftermathHold = 'Keep weapons during Aftermath',
    HoldExempt = 'Always swap weapons for', SmartSwap = 'SmartSwap', SmartSwapTP = 'SmartSwap from TP',
    KeepWeaponsFor = 'Never swap weapons for', EditorIgnoreSuggestions = 'Hidden set suggestions',
    EditorBackupKeep = 'Backups kept per job file', EditorSpacing = 'Editor spacing', EditorKeepSize = 'Keep window sizes', EditorGroups = 'Set list headings', EditorHidden = 'Hidden headings',
    EditorSort = 'Heading sort order', EditorOrder = 'Your set order', EnchantWindow = 'Enchanted item wait (s)',
    EnchantDelays = 'Enchanted item waits', ReceivedSets = 'Sets for spells on their way to you',
    ReceivedWindow = 'Received set time (s)', MyBoxes = 'Your boxes (Multisend)', ElementReport = 'Chat line for element gear',
    OrpheusPoints = "Orpheus's Sash curve", ElementGear = 'Obi, Orpheus and element gear', MBWindow = 'Magic burst window (s)',
    MBSkills = 'Skills that magic burst', ElementSkills = 'Spell skills that get element gear', ElementalWS = 'Elemental weapon skills',
    CombatWindow = 'Combat window (s)', SIRSkip = 'Spells /sir skips', SIRDefault = 'Start with /sir on', THSkip = 'Spells /th skips', HoxneItem = 'Hoxne item',
    HoxneLockSlots = 'Hoxne locked slots', HoxneAutoUse = 'Use the Ampulla by itself', AutoSwapOnJob = 'Gear on job change', GearBags = 'Get gear: gear bags', PutAwayBags = 'Get gear: put-away bags', PackExclude = 'Pack: never store',
    AutoGearOnJob = 'Get gear on job change (old)', AutoPackOnJob = 'Pack on job change (old)', Keybinds = 'Keys',
    XIRollSet = 'Set at a roll of 11', HUDOwners = 'HUD owners (your mains)', Theme = 'Colour theme',
    HUDAbbr = 'Short names you can type', WeaponClass = 'Weapon colours', LockstyleSet = 'Lockstyle set',
    Macros = 'Macro book / page',
    CapacityCapes = 'Capacity capes', JubileeSlot = 'Jubilee Ring slot', BarHide = 'Hidden on the bar', Modes = "Bar's mode order, load on, skips", BarMenuHover = 'Menu buttons on hover only', SleepCancelStoneskin = 'Cancel Stoneskin when asleep',
    -- the job file's own
    WeaponModes = '/wm modes', DefaultWeapons = 'Weapons on load', WeaponRoles = '/wm shortcuts',
    MainModes = '/mw picks', SubModes = '/subw picks', RangeModes = '/rw picks', AmmoModes = '/ammoset picks', WeaponItemMap = 'Pick names for exact items',
    AlwaysDualWield = 'Always dual wield', MeleeModes = '/mset modes', RangedModes = '/rset modes', MagicModes = '/magset modes',
    MagicModesKeepWeapons = '/magset keeps weapons', NukeModes = 'Old /nukeset modes',
    ['profile.Packer'] = 'Packer', CureObi = 'Obi on cures', SafeAmmo = 'Ammo when a shot is stopped',
    RangeAmmo = 'Ammo per ranged weapon or kind', CORmsg = 'Lucky / unlucky roll messages',
}
local categories = {
    { 'Common', { 'DTGearHPP', 'RefreshGearMPP', 'RegenGearHPP', 'WeaponTPGuard', 'MoonshadeTP', 'Messages', 'LockstyleSet',
        'Macros', 'DisplayBar', 'AutoGear' } },
    { 'Idle & defense', { 'AutoGear', 'RegenGearHPP', 'RefreshGearMPP', 'DTGearHPP', 'PetDTGearHPP', 'IdleWeapons',
        'CombatWindow', 'XIRollSet', 'SleepCancelStoneskin', 'HoxneAutoUse' } }, -- HoxneItem (always Hoxne Ampulla), HoxneLockSlots: advanced
    { 'Weapons', { 'WeaponTPGuard', 'AftermathHold', 'HoldExempt', 'SmartSwap', 'SmartSwapTP', 'KeepWeaponsFor' } },
    -- OrpheusPoints: BG-Wiki's measured curve, not a preference: All (advanced)
    { 'Casting', { 'SIRSkip', 'THSkip', 'ElementGear', 'ElementSkills', 'MBWindow', 'MBSkills',
        'ElementReport', 'ReceivedSets', 'ReceivedWindow', 'MyBoxes' } },
    { 'Weapon skills', { 'WScheck', 'WSdistance', 'MoonshadeTP', 'MoonshadeSlot', 'MoonshadeSkip', '#Ranged', 'AutoTrueShot', 'TrueShotWeapons' } },
    -- '#Name': a heading inside the page
    { 'Items & Packer', { '#Packer', 'Packer', '#Get gear & Pack', 'AutoSwapOnJob', 'GearBags', 'PutAwayBags', 'PackExclude',
        '#Warp rings', 'warp_Ring', 'mea_Ring', 'dem_Ring', 'holla_Ring',
        '#Capes & enchanted items', 'CapacityCapes', 'JubileeSlot', 'EnchantDelays', 'EnchantWindow' } },
    { 'Keys', { 'Keybinds', 'BarKeys' } },
    { 'Bar & HUD', { 'DisplayBar', 'BarKeys', 'BarHide', 'BarMenuHover', 'DisplayBarX', 'DisplayBarY', 'HUDOwners', 'HUDAbbr', 'WeaponClass',
        'Theme' } },
    -- the worn-gear grid's options (gcgear, saved per character, not in a settings file): drawn by gceditsettingsui
    { 'Gear grid', {} },
    -- EditorGroups / EditorHidden / EditorSort / EditorOrder: the set list's own (its headings' menus): All (advanced)
    { 'Editor', { 'EditorSpacing', 'EditorKeepSize', 'EditorBackupKeep', 'EditorIgnoreSuggestions' } },
}

-- Settings most set for one job: also on the This job tab, above the job's own options (written gcinclude.settings.X).
local jobSettings = { 'Macros' }

return { settings = settings, job = job, advanced = advanced, limits = limits, jobOnly = jobOnly, names = names,
    categories = categories, jobSettings = jobSettings }
