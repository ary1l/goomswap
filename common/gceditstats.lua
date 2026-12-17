-- /meeb edit: additive listed equipment bonuses; conditional and unknown effects stay separate.
local stats = {}
local aliases, definitions = {}, {}
local groups = { Core = 1, Attributes = 2, Physical = 3, Magic = 4, Defense = 5, Utility = 6, Skills = 7, Weapons = 8,
    Pet = 9, Abilities = 10, Other = 11 }
local function normalize(value) return (value:lower():gsub('[%s%p]', '')) end -- one value, not gsub's count too
local function define(name, group, unit, direction, names, weapon)
    local entry = { name = name, group = group, unit = unit or '', direction = direction or 1,
        order = #definitions + 1, weapon = weapon }
    definitions[#definitions + 1] = entry
    aliases[normalize(name)] = entry
    for _, alias in ipairs(names or {}) do aliases[normalize(alias)] = entry end
end
for _, name in ipairs({ 'HP', 'MP' }) do define(name, 'Core') end
define('Defense', 'Core', '', 1, { 'DEF' })
for _, name in ipairs({ 'STR', 'DEX', 'VIT', 'AGI', 'INT', 'MND', 'CHR' }) do define(name, 'Attributes') end
define('Accuracy', 'Physical', '', 1, { 'Acc.' })
define('Attack', 'Physical', '', 1, { 'Atk.' })
define('Ranged accuracy', 'Physical', '', 1, { 'Ranged Acc.', 'Rng. Acc.', 'R. Acc.', 'R. Accuracy' })
define('Ranged attack', 'Physical', '', 1, { 'Ranged Atk.', 'Rng. Atk.', 'R. Atk.' })
define('Evasion', 'Defense', '', 1, { 'Eva.' })
define('Magic accuracy', 'Magic', '', 1, { 'Magic Acc.', 'Mag. Acc.', 'M.Acc.', 'M. Accuracy' })
define('Magic attack bonus', 'Magic', '', 1, { 'Magic Atk. Bonus', 'Mag. Atk. Bns.', 'MAB' })
define('Magic defense bonus', 'Defense', '', 1, { 'Magic Def. Bonus', 'Mag. Def. Bns.', 'MDB', 'M. Def. B.' })
define('Magic evasion', 'Defense', '', 1, { 'M.Eva.', 'Magic Eva.', 'Mag. Eva.', 'Mag. Evasion', 'MEVA', 'Magic Evastion' }) -- (Foire Tobe +1's typo)
define('Magic damage', 'Magic', '', 1, { 'Magic Dmg.', 'Mag. Dmg.' })
for _, name in ipairs({ 'Haste', 'Fast Cast', 'Snapshot', 'Rapid Shot', 'Double Attack', 'Triple Attack',
    'Quadruple Attack', 'Dual Wield', 'Critical hit rate', 'Critical hit damage', 'Weapon skill damage',
    'Skillchain bonus', 'Skillchain damage' }) do define(name, 'Physical', '%') end
define('Weapon skill accuracy', 'Physical')
aliases[normalize('Crit. hit rate')] = aliases[normalize('Critical hit rate')]
aliases[normalize('Crit. hit damage')] = aliases[normalize('Critical hit damage')]
aliases[normalize('WS damage')] = aliases[normalize('Weapon skill damage')]
aliases[normalize('Dbl. Atk.')] = aliases[normalize('Double Attack')]
aliases[normalize('Quad. Atk.')] = aliases[normalize('Quadruple Attack')]
aliases[normalize('Quad Attack')] = aliases[normalize('Quadruple Attack')] -- Niqmaddu Ring: QUAD_ATTACK 3
aliases[normalize('Slow')] = aliases[normalize('Haste')] -- "Slow"+5%: LandSandBoat HASTE_GEAR -500, so Haste-5%
for _, name in ipairs({ 'Store TP', 'Subtle Blow', 'Subtle Blow II', 'Save TP',
    'Conserve TP' }) do define(name, 'Physical') end
for _, name in ipairs({ 'TP Bonus', 'Martial Arts', 'Fencer' }) do define(name, 'Physical') end
for _, name in ipairs({ 'Physical damage limit', 'Counter', 'Kick Attacks' }) do define(name, 'Physical', '%') end
aliases[normalize('PDL')] = aliases[normalize('Physical damage limit')]
for _, name in ipairs({ 'Magic burst damage', 'Magic burst damage II', 'Cure potency', 'Cure potency II',
    'Enhancing magic duration', 'Enfeebling magic duration', 'Conserve MP' }) do define(name,
        'Magic', '%') end
-- LandSandBoat CURE_POTENCY_RCVD on items with either wording.
define('Cure potency received', 'Magic', '%', 1, { 'Potency of "Cure" effect received',
    'Potency of "Cure" effects received' })
define('Magic critical hit rate', 'Magic', '%') -- MAGIC_CRITHITRATE
define('Magic critical hit damage', 'Magic', '%') -- MAGIC_CRIT_DMG_INCREASE
define('Sword enhancement spell damage', 'Magic') -- ENSPELL_DMG_BONUS
for _, name in ipairs({ 'Elemental', 'Healing', 'Enhancing', 'Enfeebling', 'Dark' }) do
    define(name .. ' magic casting time', 'Magic', '%', -1)
end
define('Elemental magic recast delay', 'Magic', '%', -1)
define('Song recast delay', 'Magic', '', -1) -- SONG_RECAST_DELAY: seconds
define('Avatar perpetuation cost', 'Pet', '', -1) -- PERPETUATION_REDUCTION
define('Geomancy', 'Magic') -- "Geomancy +5": GEOMANCY_BONUS, not the skill
aliases[normalize('Magic burst dmg.')] = aliases[normalize('Magic burst damage')]
aliases[normalize('Magic burst dmg. II')] = aliases[normalize('Magic burst damage II')]
aliases[normalize('Skillchain dmg.')] = aliases[normalize('Skillchain damage')]
aliases[normalize('Enhancing magic effect duration')] = aliases[normalize('Enhancing magic duration')]
aliases[normalize('Enfeebling magic effect duration')] = aliases[normalize('Enfeebling magic duration')]
aliases[normalize('Enh. mag. eff. dur.')] = aliases[normalize('Enhancing magic duration')]
for _, name in ipairs({ 'Cure spellcasting time', 'Song spellcasting time', 'Summoning magic casting time',
    'Blue magic spellcasting time', 'Drain and Aspir spell casting time' }) do define(name, 'Magic', '%', -1) end
for _, name in ipairs({ 'Drain and Aspir potency', 'Song effect duration' }) do define(name, 'Magic', '%') end
define('Ninjutsu magic attack bonus', 'Magic')
define('All songs', 'Magic')
define('Regen potency', 'Magic')
define('Refresh potency', 'Magic')
define('Quick Draw damage', 'Magic')
for _, name in ipairs({ 'Phalanx', 'Phalanx received', 'Stoneskin', 'Cursna', 'Cursna received',
    'Enfeebling magic effect', 'Magic burst accuracy' }) do define(name, 'Magic') end
define('Quick Magic', 'Magic', '%')
define('Blue magic recast delay', 'Magic', '%', -1)
define('Chain Affinity', 'Abilities')
define('Efflux: TP Bonus', 'Abilities', '', 1, { 'Efflux TP Bonus' })
define('Shield block rate', 'Defense', '%', 1, { 'Chance of successful block' }) -- SHIELDBLOCKRATE
define('Blood Pact damage', 'Pet', '%')
define('Blood Pact delay', 'Pet', '', -1)
define('Blood Pact delay II', 'Pet', '', -1)
aliases[normalize('Blood Pact ability delay')] = aliases[normalize('Blood Pact delay')]
aliases[normalize('Blood Pact ability delay II')] = aliases[normalize('Blood Pact delay II')]
define('Waltz potency', 'Utility', '%')
define('Waltz potency received', 'Utility', '%')
define('Waltz delay', 'Utility', '', -1)
define('Phantom Roll', 'Utility')
define('Phantom Roll effect duration', 'Utility')
for _, entry in ipairs({ {'Damage taken', {'DT'}}, {'Physical damage taken', {'Phys. dmg. taken', 'PDT'}},
    {'Magic damage taken', {'Magic dmg. taken', 'MDT'}}, {'Breath damage taken', {'Breath dmg. taken'}},
    {'Damage taken II', {}}, {'Physical damage taken II', {}}, {'Magic damage taken II', {}} }) do
    define(entry[1], 'Defense', '%', -1, entry[2])
end
define('Spell interruption rate down', 'Defense', '%', 1, { 'Spell interruption rate' })
define('Status ailment resistance', 'Defense', '', 1, { 'Resistance to all status ailments' })
define('Stoneskin casting time', 'Magic', '%', -1, { 'Stoneskin spellcasting time' })
define('Aquaveil interruptions', 'Magic')
define('fTP', 'Physical')
for _, name in ipairs({ 'Sleep', 'Poison', 'Paralyze', 'Blind', 'Silence', 'Petrify', 'Virus',
    'Stun', 'Amnesia', 'Bind', 'Slow', 'Gravity', 'Charm', 'Curse', 'Death', 'Terror' }) do
    define('Resist ' .. name, 'Defense')
end
define('Enmity', 'Utility', '', 0)
define('Enemy critical hit rate', 'Defense', '%', -1)
for _, name in ipairs({ 'Regen', 'Refresh', 'Regain', 'Occult Acumen',
    'Treasure Hunter' }) do define(name, 'Utility') end
define('Movement speed', 'Utility', '%')
define('HP recovered while healing', 'Utility')
define('MP recovered while healing', 'Utility')
for _, name in ipairs({ 'Fire', 'Ice', 'Wind', 'Earth', 'Lightning', 'Water', 'Light', 'Dark' }) do
    define(name .. ' resistance', 'Defense', '', 1, { name })
end
for _, name in ipairs({ 'Divine magic', 'Healing magic', 'Enhancing magic', 'Enfeebling magic', 'Elemental magic',
    'Dark magic', 'Summoning magic', 'Ninjutsu', 'Blue magic', 'Singing', 'Wind instrument', 'String instrument',
    'Geomancy', 'Handbell' }) do define(name .. ' skill', 'Skills') end
for _, name in ipairs({ 'Hand-to-hand', 'Dagger', 'Sword', 'Great sword', 'Axe', 'Great axe', 'Scythe',
    'Polearm', 'Katana', 'Great katana', 'Club', 'Staff', 'Archery', 'Marksmanship', 'Throwing',
    'Parrying', 'Magic accuracy' }) do define(name .. ' skill', 'Skills', '', 1, nil, true) end
for _, name in ipairs({ 'Shield', 'Evasion', 'Fishing' }) do define(name .. ' skill', 'Skills') end
define('Guard skill', 'Skills', '', 1, { 'Guarding skill' }, true) -- GUARD; "Guarding skill +242" on weapons
define('Weapon damage', 'Weapons', '', 1, { 'DMG' }, true)
define('Weapon delay', 'Weapons', '', 0, { 'Delay' }, true)
local generic = {} -- quoted bonuses with no stat of their own, by normalized name
-- 'Enhances "Martial Arts" effect' as Hand-to-Hand Delay -N (BG-Wiki: Martial Arts); Kenkonken by its tier.
local MA_ENHANCE = { ['Cirque Necklace'] = 10, ['Shaolin Belt'] = 10, ['Cirq. Pantaloni +1'] = 5,
    ['Cirque Pantaloni +1'] = 5, ['Cirq. Pantaloni +2'] = 10, ['Cirque Pantaloni +2'] = 10, ['Tantra Cyclas +2'] = 5 }
-- "Enhances "<x>" effect" with no number: the amount from BG-Wiki's notes for that item.
local ENHANCE_ITEM = { -- BG-Wiki, Witful Belt: Fast Cast 3%; Loquacious earring (Notes): 2% Fast Cast
    ['Witful Belt'] = { ['fast cast'] = '"Fast Cast"+3%' },
    ['Loquac. Earring'] = { ['fast cast'] = '"Fast Cast"+2%' },
    ['Loquacious Earring'] = { ['fast cast'] = '"Fast Cast"+2%' },
}
-- Amounts the item text leaves out ("Enhances "Cursna" effect"), by item id: from GearInfo's data/misc.lua (Voliathon),
-- each checked on BG-Wiki (Stoneskin, Cursna, Aquaveil and the item pages). Added unless the item's own text or
-- augments already give that stat; its note lines naming the effect (find, lower case) are then dropped. Loquac.
-- Earring and Witful Belt: ENHANCE_ITEM.
local function hidden(line, find) return { line = line, find = find } end
local HIDDEN = {
    [14813] = { hidden('"Double Attack"+5%', 'double attack') }, -- Brutal Earring
    [11051] = { hidden('Status ailment resistance+5', 'ailment') }, -- Hearty Earring
    [14739] = { hidden('"Dual Wield"+5%', 'dual wield') }, -- Suppanomimi
    [10394] = { hidden('"Fast Cast"+5%', 'fast cast') }, -- Orunmila's Torque
    [10325] = { hidden('"Cursna"+10', 'cursna') }, -- Hieros Mittens
    [27136] = { hidden('"Cursna"+15', 'cursna') }, -- Fanatic Gloves
    [10392] = { hidden('"Cursna"+10', 'cursna') }, -- Malison Medallion
    [10393] = { hidden('"Cursna"+15', 'cursna') }, -- Debilis Medallion
    [10790] = { hidden('"Cursna"+10', 'cursna') }, -- Ephedra Ring
    [10791] = { hidden('"Cursna"+15', 'cursna') }, -- Haoma's Ring
    [28619] = { hidden('"Cursna"+15', 'cursna') }, -- Mending Cape
    [10792] = { hidden('"Cursna" received+15', 'cursna') }, -- Saida Ring
    [10793] = { hidden('"Cursna" received+20', 'cursna') }, -- Eshmun's Ring
    [13177] = { hidden('"Stoneskin"+30', 'stoneskin') }, -- Stone Gorget
    [15034] = { hidden('"Stoneskin"+30', 'stoneskin') }, -- Stone Mufflers
    [11949] = { hidden('"Stoneskin"+20', 'stoneskin') }, -- Haven Hose
    [11037] = { hidden('"Stoneskin"+10', 'stoneskin') }, -- Earthcry Earring
    [27524] = { hidden('"Stoneskin"+30', 'stoneskin') }, -- Nodens Gorget
    [15960] = { hidden('"Stoneskin"+20', 'stoneskin') }, -- Siegel Sash (its -8% is the text's Enhancing magic casting time)
    [11917] = { hidden('Stoneskin casting time-15%', 'stoneskin') }, -- Carapacho Cuffs
    [11753] = { hidden('Aquaveil interruptions+1', 'aquaveil') }, -- Emphatikos Rope
    [10329] = { hidden('"Stoneskin"+35', 'stoneskin'), hidden('Aquaveil interruptions+1', 'aquaveil') }, -- Shedir Seraweels
    [21103] = { hidden('Aquaveil interruptions+1', 'aquaveil') }, -- Vadose Rod
    [25644] = { hidden('Aquaveil interruptions+1', 'aquaveil') }, -- Chironic Hat
    [25615] = { hidden('Aquaveil interruptions+1', 'aquaveil') }, -- Amalric Coif
    [25616] = { hidden('Aquaveil interruptions+2', 'aquaveil') }, -- Amalric Coif +1
    [25827] = { hidden('Aquaveil interruptions+2', 'aquaveil') }, -- Regal Cuffs
    [21699] = { hidden('Aquaveil interruptions+1', 'aquaveil') }, -- Nibiru Faussar
}
-- The same by name (lower case; the game's short name or its log name), for items with no id above: BG-Wiki, Stoneskin
-- and Cursna (Equipment Modifying Spell / Ability). Theophany Pantaloons and Gendewitha Galoshes (NQ): BG-Wiki gives no
-- amount, so none. Gambanteinn: its stages share the name, so none.
local function cursna(v) return { hidden('"Cursna"+' .. v, 'cursna') } end
local function cursnaReceived(v) return { hidden('"Cursna" received+' .. v, 'cursna') } end
local HIDDEN_NAMED = {
    ['umuthi hat'] = { hidden('Stoneskin casting time-15%', 'stoneskin') },
    ['doyen pants'] = { hidden('Stoneskin casting time-10%', 'stoneskin') },
    ['querkening brais'] = { hidden('Stoneskin casting time-10%', 'stoneskin') },
    ['theophany pantaloons +1'] = cursna(15), ['theophany pantaloons +2'] = cursna(17),
    ['theophany pantaloons +3'] = cursna(21), ['gende. galosh. +1'] = cursna(10),
    ['gendewitha galoshes +1'] = cursna(10), ['vanya clogs'] = cursna(5), ["menelaus's ring"] = cursna(20),
    ["oretania's cape +1"] = cursna(5), ["alaunus's cape"] = cursna(25),
    ["nicander's necklace"] = cursnaReceived(20), ['purity ring'] = cursnaReceived(7),
    ['gishdubar sash'] = cursnaReceived(10), ['shabti cuisses'] = cursnaReceived(10),
    ['shabti cuisses +1'] = cursnaReceived(15),
}
-- Spells only an item makes castable (gcinclude.SpellItems): its line is no bonus, shown as "Ability to cast <spell>".
local SPELL_ITEMS = { ['Daybreak'] = 'Dispelga', ['Crepuscular Cloak'] = 'Impact', ['Twilight Cloak'] = 'Impact',
    ['Marsyas'] = 'Honor March', ['Loughnashade'] = 'Aria of Passion' }
-- Chances BG-Wiki gives for an item's "Occasionally ..." line (Notes): Shadow Mantle 'Annuls damage 6% of the time',
-- Shadow Ring 'Annuls magic damage 12% of the time'.
local ITEM_CHANCE = {
    ['Shadow Mantle'] = { ['occasionally annuls damage from physical attacks'] = 'Annuls physical damage chance+6%' },
    ['Shadow Ring'] = { ['occasionally annuls magic damage taken'] = 'Annuls magic damage chance+12%' },
}
local AEGIS_BASH = { [''] = 200, II = 215, III = 230, IV = 250, V = 275, VI = 300 }
local MA_KENKONKEN = { [''] = 20, II = 30, III = 40, IV = 45, V = 50 }
-- Anch. Gaiters +4 words its +3's '"Kick Attacks" attack', '"Kick Attacks"' and '"Dodge" effect' as '"Kicks"
-- Attack', '"Kicks"' and 'Evasion effect' (bg-wiki; "Kick Attacks" attack is base kick damage).
local function generic_row(label)
    local entry = { name = label, group = 'Abilities', unit = '', direction = 0, order = #definitions + 1 }
    generic[normalize(label)] = entry
    return entry
end
generic[normalize('"Kicks" Attack')] = generic_row('"Kick Attacks" attack')
aliases[normalize('Evasion effect')] = generic_row('"Dodge" effect')
aliases[normalize('Kicks')] = aliases[normalize('Kick Attacks')]
local weaponSlots = { Main = true, Sub = true, Range = true, Ammo = true }
local owners = { pet = 'Pet', avatar = 'Avatar', automaton = 'Automaton', wyvern = 'Wyvern',
    luopan = 'Luopan', ['song effects'] = 'Song effects', player = '', master = '', you = '' }
-- "Right ear:", "Main hand:": the rest counts only in that slot.
local slotOwners = { ['right ear'] = 'Ear2', ['left ear'] = 'Ear1', ['main hand'] = 'Main' }
-- Shared conditions as the item texts write them (plus "On <day>:", "<x> weather:", "In areas under <nation> army
-- control:").
local envConditions = { nighttime = true, daytime = true, ['dusk to dawn'] = true, reives = true,
    ['dynamis (d)'] = true, ['in dynamis'] = true, besieged = true, campaign = true, assault = true, salvage = true,
    ['domain invasion'] = true, ["in areas under own nation's control"] = true,
    ["in areas outside own nation's control"] = true, ['all jumps'] = true, grimoire = true }
local numericStat = "([%a][%a%s%.'\"/()%-]-)%s*([+%-:])%s*([+%-]?)%s*(%d+%.?%d*)%s*(%%?)"

-- Set bonuses whose amount the item text leaves out ("Set: Increases Accuracy"), by how many pieces are worn.
-- member(item): a piece of the set; lines: its set lines, lower case (not notes then: counted by the pieces worn);
-- bonus(n): what n pieces give (nil: none).
local function has_line(item, lines) -- a set line in the item's text (joined over its newlines)
    local text = string.lower(string.gsub(item.description or '', '%s+', ' '))
    for line in pairs(lines) do
        if string.find(text, line, 1, true) then return true end
    end
    return false
end
local AF_LINES = { ['set: increases accuracy, ranged accuracy, and magic accuracy'] = true,
    ['set: accuracy+ ranged accuracy+ magic accuracy+'] = true } -- +2 and +3 / +4 (June 2025) wording
local KNOWN_SETS = {
    { -- BG-Wiki, Carmine Mask +1 (Notes): 2-5 pieces, Accuracy +20/+30/+40/+50
        member = function(item) return string.match(item.name, '^Carm[%a.]* .+ %+1$') ~= nil end, -- Carm. Sc. Mail +1
        lines = { ['set: increases accuracy'] = true },
        bonus = function(n) return (n >= 2) and ('Accuracy+' .. (10 * math.min(n, 5))) or nil end,
        label = 'Carmine +1 set',
    },
    { -- BG-Wiki, Category:Reforged Artifact Armor +2: +2 and +3 pieces mixed, and the Regal accessories (Regal
      -- Earring: +4 too), 2/3/4/5+ pieces: Accuracy, Ranged Accuracy and Magic Accuracy +15/+30/+45/+60.
      -- (Regal Belt's "Set (avatar only)" is not counted: what it gives the avatar is not written there.)
        member = function(item) return has_line(item, AF_LINES) end,
        lines = AF_LINES,
        bonus = function(n)
            if n < 2 then return nil end
            local v = 15 * (math.min(n, 5) - 1)
            return 'Accuracy+' .. v .. ' Ranged Accuracy+' .. v .. ' Magic Accuracy+' .. v
        end,
        label = 'Reforged Artifact set',
    },
    { -- BG-Wiki, Moliones's Ring (Notes): with Moliones's Sickle, Accuracy+5 (and Souleater 10% -> 12%: not counted)
        member = function(item) return (item.name == "Moliones's Ring") or (item.name == "Moliones's Sickle") end,
        lines = { ['set: increases accuracy'] = true },
        bonus = function(n) return (n >= 2) and 'Accuracy+5' or nil end,
        label = "Moliones's set",
    },
    { -- BG-Wiki, Denali set (Notes): "The set bonus gives Accuracy +20" (here from 2 pieces on, as set bonuses start)
        member = function(item) return string.match(item.name, '^Denali ') ~= nil end,
        lines = { ['set: increases accuracy'] = true },
        bonus = function(n) return (n >= 2) and 'Accuracy+20' or nil end,
        label = 'Denali set',
    },
    { -- BG-Wiki, Kaykaus Tights +1 (Notes): Kaykaus Attire Set +1 only, 2/3/4/5 pieces Cure Potency II +4/+6/+8/+10%
        member = function(item) return string.match(item.name, '^Kaykaus .+ %+1$') ~= nil end,
        lines = { ['set: enhances "cure" potency ii effect'] = true, ['set: enhances cure potency ii effect'] = true },
        bonus = function(n) return (n >= 2) and ('"Cure" potency II+' .. (2 * math.min(n, 5)) .. '%') or nil end,
        label = 'Kaykaus +1 set',
    },
    { -- BG-Wiki, Regal Belt (Notes): with Reforged Artifact +2/+3/+4, an additional +15, for the avatar only
        member = function(item) return item.name == 'Regal Belt' end,
        lines = { ['set (avatar only): increases accuracy, ranged accuracy, and magic accuracy'] = true },
        bonus = function() return nil end, -- counted with the Artifact set's pieces (below)
        label = 'Regal Belt',
        avatar = true,
    },
}

-- Ambuscade +2 armor and its ring (BG-Wiki, Ambuscade: Armor): one step for 2 pieces, one more for each piece after,
-- up to 4 steps at 5 pieces (a 6th adds nothing). NQ and +1 pieces have no set line, so they are not members.
local function ambuscade(lines, step)
    local set = {}
    for _, l in ipairs(lines) do set[l] = true end
    KNOWN_SETS[#KNOWN_SETS + 1] = {
        member = function(item) return has_line(item, set) end,
        lines = set,
        bonus = function(n)
            if n < 2 then return nil end
            return (string.gsub(step, '#(%d+)', function(v) return tostring(tonumber(v) * (math.min(n, 5) - 1)) end))
        end,
        label = 'Ambuscade +2 set',
    }
end
-- Empyrean +2 and Reforged Empyrean armor (any tier, mixed), BG-Wiki, Chevalier's Armor Set (Notes): 2 or more
-- pieces; +1% chance of activation for each piece (2% for two), up to 5%. Only the sets whose line is a chance
-- ("Occ.") are counted, as the chance of that effect; what the effect does each time is not in the totals.
local function empyrean(lines, effect)
    local set = {}
    for _, l in ipairs(lines) do set[l] = true end
    KNOWN_SETS[#KNOWN_SETS + 1] = {
        member = function(item) return has_line(item, set) end,
        lines = set,
        bonus = function(n) return (n >= 2) and (effect .. ' chance+' .. math.min(n, 5) .. '%') or nil end,
        label = 'Empyrean set',
    }
end
empyrean({ 'set: occ. absorbs damage taken', 'set: occasionally absorbs damage taken' },
    'Absorbs damage taken')                                                         -- PLD (Creed/Chev.), RUN
empyrean({ 'set: occ. augments blue magic spells', 'set: occasionally augments blue magic' },
    'Augments Blue magic spells')                                                   -- BLU (Mavi/Hashishin)
empyrean({ 'set: occ. casts geomancy spells without using mp',
    'set: mp occasionally not depleted when using geomancy spells' }, 'Geomancy spells without MP') -- GEO (NQ/+1)
empyrean({ 'set: attack occ. varies with hp', 'set: attack occasionally varies with hp' },
    'Attack varies with HP')                                                        -- DRK (Bale/Heathen's)
empyrean({ "set: attack occ. varies with pet's hp" }, "Attack varies with pet's HP")             -- BST
empyrean({ "set: attack occ. varies with wyvern's hp" }, "Attack varies with wyvern's HP")       -- DRG
empyrean({ "set: attack occ. varies with automaton's hp" }, "Attack varies with automaton's HP") -- PUP
empyrean({ 'set: augments "double attack"' }, 'Doubled hits deal double damage')       -- WAR (Ravager's/Boii)
-- The other "Augments" sets: the same 2-5% (the user, from BG-Wiki's set pages: "like WAR and PLD")
for _, e in ipairs({ { 'kick attacks', 'MNK' }, { 'conserve mp', 'BLM' }, { 'composure', 'RDM' },
    { 'triple attack', 'THF' }, { 'blood boon', 'SMN' }, { 'rapid shot', 'RNG' }, { 'zanshin', 'SAM' },
    { 'dual wield', 'NIN' }, { 'quick draw', 'COR' }, { 'samba', 'DNC' } }) do
    local name = string.gsub(' ' .. e[1], ' (%l)', function(c) return ' ' .. c:upper() end):sub(2)
    empyrean({ 'set: augments "' .. e[1] .. '"' }, 'Augments ' .. name:gsub('Mp$', 'MP'))
end
empyrean({ 'set: augments elemental resistance spells' }, 'Augments elemental resistance spells') -- WHM
empyrean({ 'set: augments grimoire' }, 'Augments grimoire')                                       -- SCH
-- BRD (Aoidos'/Fili), BG-Wiki, Fili set (Notes): songs give recipients, by the song's element, 2/3/4/5 pieces: +1/+2/+3/
-- +5 of a stat or +10/+20/+30/+50 MP.
KNOWN_SETS[#KNOWN_SETS + 1] = {
    member = function(item) return has_line(item, { ['set: augments songs'] = true }) end,
    lines = { ['set: augments songs'] = true },
    bonus = function(n)
        local v = ({ 0, 1, 2, 3, 5 })[math.min(n, 5)]
        return (v > 0) and ('Song recipients stat bonus+' .. v .. ' Song recipients MP bonus+' .. (10 * v)) or nil
    end,
    label = 'Empyrean set (stat or MP, by the song)',
}
-- BG-Wiki, Rao Armor Set (Notes): Rao +1 only, 2/3/4/5 pieces: Martial Arts II +8/+12/+16/+20 (its own row: how
-- Martial Arts II adds to Martial Arts is not written there, so the TP meter does not use it)
KNOWN_SETS[#KNOWN_SETS + 1] = {
    member = function(item) return (string.match(item.name, '^Rao .+ %+1$') ~= nil)
        and has_line(item, { ['set: augments "martial arts"'] = true }) end,
    lines = { ['set: augments "martial arts"'] = true },
    bonus = function(n) return (n >= 2) and ('"Martial Arts II"+' .. (4 * math.min(n, 5))) or nil end,
    label = 'Rao +1 set',
}
-- BG-Wiki, Warder's Charm +1 and Engulfer Cape (Notes): ~5% absorb rate each, and they do not stack: 5% with either
-- or both. (Engulfer Cape +1 and Warder's Charm: no rate given, so not members.)
KNOWN_SETS[#KNOWN_SETS + 1] = {
    member = function(item) return (item.name == "Warder's Charm +1") or (item.name == 'Engulfer Cape') end,
    lines = { ['occasionally absorbs magic damage taken'] = true },
    bonus = function(n) return 'Absorbs magic damage taken chance+5%' end,
    label = 'Magic damage absorb (does not stack)',
}
ambuscade({ 'set: enhances "subtle blow" effect' }, '"Subtle Blow"+#5')              -- Sulevia's: +5~20
ambuscade({ 'set: enhances "counter" effect' }, '"Counter"+#4%')                      -- Hizamaru: +4~16%
ambuscade({ 'set: enhances "refresh" effect' }, '"Refresh"+#1')                       -- Inyanga: +1~4
ambuscade({ 'set: enhances "regen" effect' }, '"Regen"+#3')                           -- Meghanada: +3~12
ambuscade({ 'set: enhances "fast cast"', 'set: enhances "fast cast" effect' }, '"Fast Cast"+#3%') -- Jhakri: +3~12%
ambuscade({ 'set: increases strength, dexterity, and vitality' }, 'STR+#8 DEX+#8 VIT+#8') -- Flamma: +8~32
ambuscade({ "set: increases dexterity, vitality, and charisma", "set: increases vitality, dexterity, and charisma" },
    'DEX+#8 VIT+#8 CHR+#8')                                                                -- Tali'ah (its ring: VIT first)
ambuscade({ 'set: increases dexterity, agility, and charisma' }, 'DEX+#8 AGI+#8 CHR+#8') -- Mummu
ambuscade({ 'set: increases strength, vitality, and mind' }, 'STR+#8 VIT+#8 MND+#8')    -- Ayanmo
ambuscade({ 'set: increases vitality, intelligence, and mind' }, 'VIT+#8 INT+#8 MND+#8') -- Mallquis

local function context_start(line)
    local lower = line:lower()
    local owner = lower:match('^(.-):')
    return (owner and (owners[owner] ~= nil or (not owner:find('%d') and not aliases[normalize(owner)])))
        or lower:match('^set:') or lower:match('^latent') or lower:match('^unity')
        or lower:match('^occasionally') or lower:match('^occ%.') or lower:match('^augments ')
        or lower:match('^enhances ') or lower:match('^grants ') or lower:match('^converts ')
        or lower:match('^while .-:') or lower:match('^during .-:') or lower:match('^when .-:')
end

-- Resource newlines wrap words and sentences as well as separate bonuses.
-- Join continuations before interpreting their numbers, so qualifiers stay attached.
local function description_lines(text)
    local lines, pending = {}, nil
    text = text:gsub('\226\136\146', '-'):gsub('\239\189\158', '~'):gsub('\r', '') -- U+FF5E: "+1～50" is a range
    text = text:gsub('(%S)[ \t]+(%a+):', function(previous, owner)
        return previous .. (owners[owner:lower()] ~= nil and '\n' or ' ') .. owner .. ':'
    end)
    -- A condition after a bonus starts its own line ("DEF:9 On Earthsdays: Evasion+2"), so the bonus before it counts.
    text = text:gsub('([%d%%])[ \t]+(%u[^:%d+\n]-):(%s*%S)', function(previous, condition, after)
        if aliases[normalize(condition)] then return nil end -- "Waltz delay: -2" is a bonus
        return previous .. '\n' .. condition .. ':' .. after
    end)
    text = text:gsub('([%d%%])[ \t]+(Latent [Ee]ffect)', '%1\n%2')
    text = text:gsub('(Cannot [Ee]quip %a+)[ \t]+', '%1\n') -- "Cannot Equip Handgear DEF:1"
    local function flush()
        if pending then lines[#lines + 1], pending = pending, nil end
    end
    for line in (text .. '\n'):gmatch('(.-)\n') do
        line = line:match('^%s*(.-)%s*$')
        if line == '' then
            flush(); lines[#lines + 1] = ''
        else
            local continuation = false
            if pending and line:match('^%l') then continuation = true -- "received +3%", "equipped: Wind damage"
            elseif pending and not context_start(line) then
                local hasNumber = line:find('[+%-:]%s*[+%-]?%s*%d') or line:find('%d+%.?%d*%%')
                local tail = pending:match('([%a%.%s\"]+)$')
                local head = line:match('^([%a%.%s\"]-)[+%-:]')
                -- A line with no number wraps a sentence, not a line of bonuses ("DMG:7 Delay:183").
                continuation = (not hasNumber and not pending:match('[%d%%]$')) or line:match('^[+%-:]')
                    or line:match('^%d')
                    or pending:match('[:+%-]%s*$') or (tail and head and aliases[normalize(tail .. head)] ~= nil)
                    or pending:match('^%a+ elemental$') -- Weatherspoon Ring: 'Light elemental' / '"Magic Atk. Bonus"+10'
            end
            if continuation then pending = pending .. ' ' .. line
            else flush(); pending = line end
        end
    end
    flush()
    return lines
end

function stats.Format(value, unit)
    if value == 0 then value = 0 end
    local number = math.floor(value) == value and string.format('%.0f', value)
        or string.format('%.2f', value):gsub('0+$', ''):gsub('%.$', '')
    return (value > 0 and '+' or '') .. number .. (unit or '')
end

local function sorted(values, keepWhen) -- keepWhen: also rows at 0 with a "when" total (the Stats tab's list)
    local rows = {}
    for _, row in pairs(values) do
        row.value = math.floor(row.value * 100 + 0.5) / 100
        if (row.value ~= 0) or (keepWhen and (row.whenText ~= nil)) then
            row.text = stats.Format(row.value, row.unit); rows[#rows + 1] = row
        end
    end
    table.sort(rows, function(a, b)
        if a.group ~= b.group then return groups[a.group] < groups[b.group] end
        if a.order ~= b.order then return a.order < b.order end
        return a.key < b.key
    end)
    return rows
end

-- A buff's condition key: 'buff:' and its name, case and spaces aside ('Climactic Flourish', a Buffs set's key).
function stats.BuffKey(name) return 'buff:' .. normalize(name) end
-- "Climactic Flourish: Critical hit rate+1 ..." (Maculele Tiara +3): a line owned by a job ability or a spell, so
-- while its effect is up; the name as the resources spell it, else nil. Not a stat ("DEF:"), a number, a pet or slot
-- owner, or a weapon skill (ability ids under 0x200: "Exudation: DMG:+15%" is that WS's damage).
local function buff_owner(owner)
    owner = owner:gsub('"', '')
    local lower = owner:lower()
    if owner:find('%d') or (aliases[normalize(owner)] ~= nil) or (owners[lower] ~= nil) or (slotOwners[lower] ~= nil)
        or (AshitaCore == nil) then return nil end
    local ok, res = pcall(function() return AshitaCore:GetResourceManager() end)
    if (not ok) or (res == nil) then return nil end
    local ability = res:GetAbilityByName(owner, 0)
    if (ability ~= nil) and (ability.Id ~= nil) and (ability.Id >= 0x200) then return owner end
    if res:GetSpellByName(owner, 0) ~= nil then return owner end
    return nil
end
-- conditions: { [key] = true } for the toggles that are on (model.conditions lists each one's key); auto: the same,
-- on for this set by itself (a Buffs set's buff: stats.BuffKey), ticked and not to untick.
function stats.Build(items, coverage, conditions, auto)
    coverage, conditions, auto = coverage or {}, conditions or {}, auto or {}
    local model = { values = {}, rows = {}, notes = {}, noteGroups = {}, grants = {}, pieces = #items,
        unchanged = coverage.unchanged or 0,
        rules = coverage.rules or 0, code = coverage.code or 0, baseOnly = 0, pending = coverage.pending }
    local noted, noteGroups, granted = {}, {}, {}
    model.enhances = {} -- 'Enhances "Wild Card" effect' (no number): { slot, item, what }, for that ability's set
    local function note(item, line, reason)
        local key = item.slot .. '\0' .. line .. '\0' .. reason
        if noted[key] then return end
        noted[key] = true
        local what = (reason == 'Other or unrecognized effect') and line:match('^%s*Enhances%s+"([^"]+)"%s+effect%s*$')
        if what then -- not a note: shown with that ability's set (stats.Focus)
            model.enhances[#model.enhances + 1] = { slot = item.slot, item = item.name, what = what }
            return
        end
        local entry = { slot = item.slot, item = item.name, text = line, reason = reason }
        model.notes[#model.notes + 1] = entry
        local groupKey = item.slot .. '\0' .. item.name
        local group = noteGroups[groupKey]
        if not group then
            group = { slot = item.slot, item = item.name, entries = {} }
            noteGroups[groupKey] = group
            model.noteGroups[#model.noteGroups + 1] = group
        end
        group.entries[#group.entries + 1] = entry
    end
    local function unnote(item, find) -- drops the item's notes naming find (a lower-case word)
        local kept = {}
        for _, entry in ipairs(model.notes) do
            if (entry.slot == item.slot) and (entry.item == item.name) and entry.text:lower():find(find, 1, true) then
                local group = noteGroups[item.slot .. '\0' .. item.name]
                for i = #group.entries, 1, -1 do if group.entries[i] == entry then table.remove(group.entries, i) end end
                if #group.entries == 0 then
                    noteGroups[item.slot .. '\0' .. item.name] = nil
                    for i = #model.noteGroups, 1, -1 do
                        if model.noteGroups[i] == group then table.remove(model.noteGroups, i) end
                    end
                end
            else kept[#kept + 1] = entry end
        end
        model.notes = kept
    end
    -- Toggleable conditions (Stats panel, off by default). Latent, Set and Enchantment are each item's own; days,
    -- time, weather and areas are shared by every item that names them.
    local toggles, setSeen, weaponBase = {}, {}, {}
    model.conditions = {}
    local function toggle_of(item, owner)
        local lower = owner:lower()
        local kind, key, label
        if lower:match('^latent effects?$') or lower:match('^latent effect %(') then kind = 'Latent'
        elseif lower == 'set' then kind = 'Set'
        elseif lower:match('^enchantment$') or lower:match('^enchantment %(') then kind = 'Enchantment'
        elseif envConditions[lower] or lower:match('^on %a+days?$') or lower:match('^on %a+days? or %a+days?$')
            or lower:match('^on %a+days? and %a+days?$') or lower:match('^%a+ weather$')
            or lower:match("^in areas under %a+%.? army control$") then
            key, label = 'env:' .. normalize(lower):gsub('sday', 'day'), owner
        else
            local buff = buff_owner(owner)
            if buff == nil then return nil end
            kind, key, label = 'Buff', stats.BuffKey(buff), buff
        end
        if kind and (kind ~= 'Buff') then key, label = kind .. ':' .. item.name, item.name end
        local info = toggles[key]
        if not info then
            info = { key = key, label = label, kind = kind or 'Condition', lines = {},
                on = (conditions[key] == true) or (auto[key] == true), auto = auto[key] == true }
            toggles[key] = info
        end
        return info
    end
    -- Adds a line's listed bonuses to values; returns whether any counted, and the text that did not.
    -- conditional: the line is under a toggle that is on. "Latent effect: DMG:43" is the damage it becomes
    -- (LandSandBoat stores the difference, e.g. Rune Blade 39 -> 43 as +4), so DMG and Delay replace the item's own;
    -- a "DEF:" there is left out (Priest's Earring "Latent effect: DEF:8" is +8 in LandSandBoat: adds or replaces is
    -- unclear).
    local function accumulate(item, line, scope, values, conditional)
        line = line:gsub('([Ss]pell interruption rate down)%s*(%d+%.?%d*%%)', '%1+%2')
        -- Fotia Gorget / Belt: the latent's "Weapon skill damage +10%" is fTP +25/256, about 0.1 (BG-Wiki, Latent Effect)
        if (item.name == 'Fotia Gorget') or (item.name == 'Fotia Belt') then
            line = line:gsub('[Ww]eapon skill damage%s*%+10%%', 'fTP+0.1')
        end
        if ENHANCE_ITEM[item.name] then -- (also after a bonus: 'MP+30 Enhances "Fast Cast" effect')
            line = line:gsub('Enhances "([^"]+)" effect', function(enh)
                return ENHANCE_ITEM[item.name][enh:lower()]
            end)
        end
        -- "Converts 8% of physical damage taken to MP": its own row, '"Converts physical damage taken to MP"+8%' (quoted: not MP)
        line = line:gsub('[Cc]onverts%s+(%d+%.?%d*)%%%s+of%s+(.-)%s+to%s+(%u%u)%s*$', function(v, what, to)
            what = what:gsub('"', ''):gsub('magic elemental', 'elemental magic') -- Seidr: the other order
            return '"Converts ' .. what .. ' to ' .. to .. '"+' .. v .. '%'
        end)
        -- Aegis's "Augments "Shield Bash"" step: BG-Wiki, Shield Bash (Equipment Modifying Ability), Aegis level 75/80/
        -- 85/90/95/99 = Bash Damage +200/215/230/250/275/300 (the Aegis page's Notes say +240 for V; the table is used)
        local bash = (item.name == 'Aegis') and line:match('^%s*Augments "Shield Bash"%s*(%u*)%s*$')
        if bash and AEGIS_BASH[bash] then line = '"Shield Bash"+' .. AEGIS_BASH[bash] end -- the gauntlets' row
        -- "Converts 150 MP to HP" (Tuisto Earring): HP+150 MP-150 (only as much as your MP, which is not known here)
        line = line:gsub('[Cc]onverts%s+(%d+)%s+MP%s+to%s+HP', 'HP+%1 MP-%1')
            :gsub('[Cc]onverts%s+(%d+)%s+HP%s+to%s+MP', 'MP+%1 HP-%1')
        local rest = line:match('^%s*Enhances "Martial Arts" effect(.*)$') -- Kenkonken: 'effect V Suppresses ...'
        if rest ~= nil then
            local tier, after = rest:match('^%s+([IV]+)(.*)$')
            if (tier == nil) or ((after ~= '') and not after:find('^%s')) then tier, after = '', rest end
            local ma = (item.name == 'Kenkonken') and MA_KENKONKEN[tier] or MA_ENHANCE[item.name]
            if ma then line = '"Martial Arts"+' .. ma .. after end
        end
        -- 'Delay:+138' (a few: 'DMG+181 Delay+116'): hand-to-hand, its delay written over the round's own; every
        -- hand-to-hand weapon in the game's item texts reads so, and nothing else does.
        if (item.slot == 'Main') and not conditional and (line:find('Delay:%s*%+%s*%d')
            or line:find('^%s*DMG:?%s*%+?%d+%s+Delay%+%d')) then model.h2h = true end
        local recognized, fragments, cursor = false, {}, 1
        local function fragment(value)
            if value:find('[%w]') then fragments[#fragments + 1] = value:match('^%s*(.-)%s*$') end
        end
        while true do
            local first, last, name, sign, innerSign, number, percent = line:find(numericStat, cursor)
            if not first then fragment(line:sub(cursor)); break end
            fragment(line:sub(cursor, first - 1))
            local keyName = normalize(name)
            local definition = aliases[keyName]
            if not definition and name:find('"', 1, true) then
                -- a known stat after the quoted words ('Enhances "Stoneskin" effect Enhancing magic casting time -8%',
                -- Siegel Sash): that stat, the words before it a note
                local words = {}
                for w in (name:match('"([^"]*)$') or ''):gmatch('%S+') do words[#words + 1] = w end
                local before, quoted = name:match('^(.-%S)%s+("[^"]+")%s*$') -- ...effect "Store TP"+1 (Brutal Earring)
                if quoted and aliases[normalize(quoted)] then
                    fragment(before)
                    definition, keyName, words = aliases[normalize(quoted)], normalize(quoted), {}
                end
                for k = 2, #words do
                    local tail = table.concat(words, ' ', k)
                    if words[k]:find('^%u') and words[k - 1]:find('%l$') and aliases[normalize(tail)] then
                        fragment(name:match('^(.*")') .. ' ' .. table.concat(words, ' ', 1, k - 1))
                        definition, keyName = aliases[normalize(tail)], normalize(tail)
                        break
                    end
                end
            end
            if not definition and name:find('"', 1, true) then
                -- A bonus to a named ability or spell ("Zanshin"+5, "Samba" duration +45): its own row,
                -- named as written, not rated.
                local label = name:match('^%s*(.-)%s*$')
                if select(2, label:gsub('"', '')) % 2 == 1 then label = '"' .. label end
                definition = generic[keyName]
                if not definition then
                    definition = { name = label, group = 'Abilities', unit = '', direction = 0,
                        order = #definitions + 1 }
                    generic[keyName] = definition
                end
            end
            if not definition and (sign ~= ':') and not name:find(':', 1, true) then
                -- Any other "<words> +N" ("Monster correlation effects +10"): its own row, named as written, when
                -- nothing but another bonus follows the number (not prose like "Adds 5% of current HP to DEF").
                local nextFirst = line:find(numericStat, last + 1)
                local gap = line:sub(last + 1, (nextFirst or (#line + 1)) - 1)
                local label = name:match('^%s*(.-)%s*$')
                -- a known stat at its end ("Avatar: Enhances accuracy Enmity-2"): that stat, the words before it a note
                local words = {}
                for w in label:gmatch('%S+') do words[#words + 1] = w end
                for k = 2, #words do -- (only a capital after a lower-case word: "Magic Defense" is not DEF)
                    local tail = table.concat(words, ' ', k)
                    if words[k]:find('^%u') and words[k - 1]:find('%l$') and not words[k - 1]:find('^%u')
                        and aliases[normalize(tail)] then
                        fragment(table.concat(words, ' ', 1, k - 1))
                        definition, keyName = aliases[normalize(tail)], normalize(tail)
                        break
                    end
                end
                if definition then -- (found at its end)
                elseif (not gap:find('%a')) and (#label > 2) and not label:lower():find('^lv') then
                    label = label:sub(1, 1):upper() .. label:sub(2)
                    definition = generic[keyName]
                    if not definition then
                        definition = { name = label, group = 'Other', unit = '', direction = 0, order = #definitions + 1 }
                        generic[keyName] = definition
                    end
                end
            end
            local value = definition and tonumber(number) * ((sign == '-' or innerSign == '-') and -1 or 1)
            if definition and sign == ':' and definition.group == 'Weapons' then
                local own = weaponBase[item] or {}
                weaponBase[item] = own
                if not conditional then own[definition.name] = own[definition.name] or value
                elseif own[definition.name] then value = value - own[definition.name]
                else definition = nil end
            elseif definition and conditional and sign == ':' and definition.name == 'Defense' then definition = nil end
            if definition then
                if keyName == 'spellinterruptionrate' or keyName == 'slow' then value = -value end
                local unit = percent ~= '' and '%' or definition.unit
                local group, label = definition.group, definition.name
                if scope ~= '' then group, label = scope == 'Song effects' and 'Magic' or 'Pet',
                    scope .. ': ' .. label
                elseif definition.weapon and weaponSlots[item.slot] then group, label = 'Weapons',
                    item.slot .. ': ' .. label
                elseif definition.group == 'Weapons' then definition = nil end
                if definition then
                    local key = label .. '\0' .. unit
                    local row = values[key]
                    if not row then
                        row = { key = key, name = label, group = group, unit = unit, value = 0,
                            order = definition.order, direction = definition.direction }
                        values[key] = row
                    end
                    row.value = row.value + value
                    recognized = true
                else fragment(line:sub(first, last)) end
            else fragment(line:sub(first, last)) end
            cursor = last + 1
        end
        return recognized, fragments
    end
    local function count(item, line, scope, original, conditional)
        local recognized, fragments = accumulate(item, line, scope, model.values, conditional)
        if not recognized then note(item, original, 'Other or unrecognized effect')
        elseif #fragments > 0 then note(item, table.concat(fragments, '; '), 'Other or unrecognized effect') end
    end
    -- "Unity Ranking: DEF:+10~15": the bonus grows with your Unity's rank, which the game does not give here. The
    -- bottom counts; the top shows beside the stat, as a day's does: DEF +690 (+695 at top Unity rank).
    local function unity(item, line, scope) -- line: the bonus after "Unity Ranking:" (on its line or the next)
        local owner, after = line:match('^(%a[%a ]-):%s*(.*)$') -- 'Avatar: "Magic Atk. Bonus"+25~30'
        if owner and owners[owner:lower()] then scope, line = owners[owner:lower()], after end
        local text = line:gsub('(%a)%s*:%s*([+%-])', '%1%2') -- 'DEF:+10' as 'DEF+10'
        local range = '(%d+%.?%d*)%s*~%s*(%d+%.?%d*)'
        count(item, (text:gsub(range, '%1')), scope, 'Unity Ranking: ' .. line)
        if not text:find(range) then return end
        local info = toggles['env:unity']
        if info == nil then
            info = { key = 'env:unity', label = 'at top Unity rank', kind = 'Condition', lines = {}, values = {} }
            toggles['env:unity'] = info
        end
        info.lines[#info.lines + 1] = 'Unity Ranking: ' .. line
        accumulate(item, (text:gsub(range, function(a, b) return tostring(tonumber(b) - tonumber(a)) end)), scope,
            info.values)
    end
    local function parse(item, text)
        -- condition: nil (counts), { toggle = info } (counts when that toggle is on) or { toggle = false } (a note)
        local scope, condition = '', nil
        local lines = description_lines(text)
        -- Ultimate weapons: a weapon skill's name heads its Aftermath ('"Exudation"' or 'Imperator' on its own line, or
        -- '"Expiacion"' joined to the line before): the name goes on the Aftermath note, not a note of its own.
        if weaponSlots[item.slot] then
            for i = 1, #lines - 1 do
                if lines[i + 1]:match('^[Aa]ftermath') and not lines[i]:find('%d') then
                    local name = lines[i]:match('^"([^"]+)"$') -- the line is the name: dropped
                        or lines[i]:match("^(%u[%a'%-]*)$") or lines[i]:match("^(%u[%a'%-]* %u[%a'%-]*)$")
                    if name then lines[i] = false
                    else -- the name joined to the line before it: taken off
                        local before, quoted = lines[i]:match('^(.-%S)%s+"([^"]+)"$')
                        if quoted then lines[i], name = before, quoted end
                    end
                    if name then lines[i + 1] = lines[i + 1] .. ' (' .. name .. ')' end
                end
            end
            local kept = {}
            for _, line in ipairs(lines) do if line then kept[#kept + 1] = line end end
            lines = kept
        end
        for _, line in ipairs(lines) do
            line = line:gsub('^[Oo]cc%.%s*quickens spellcasting', 'Quick Magic') -- the game's words for Quick Magic
            local chance = ITEM_CHANCE[item.name] and ITEM_CHANCE[item.name][(string.gsub(line:lower(), '%s+', ' '))]
            if chance then line = chance end
            local spell = SPELL_ITEMS[item.name]
            if spell and line:lower():find(spell:lower(), 1, true) then
                local grant = item.slot .. ': ' .. item.name .. ': Ability to cast ' .. spell
                if not granted[grant] then granted[grant], model.grants[#model.grants + 1] = true, grant end
                if line:find('%d') then spell = nil end -- a bonus on the same line still counts
            else spell = nil end
            if spell then -- (the grant alone: not a note)
            elseif line == '' then scope, condition = '', nil
            elseif item.knownSet and item.knownSet.lines[(string.gsub(line:lower(), '%s+', ' '))] then -- counted below
            elseif line:lower():match('^unity ranking:') or (condition and condition.unity) then
                local text = line:match('^[Uu]nity [Rr]anking:%s*(.*)$') or line
                if text == '' then condition = { toggle = false, unity = true } -- the bonus is on the next line
                else
                    unity(item, text, scope)
                    condition = { toggle = false }
                end
            else
                local lower = line:lower()
                local original = line
                local owner, rest = line:match('^(.-):%s*(.*)$')
                local toggle = owner and toggle_of(item, owner)
                -- "Exudation: DMG:+15%" (ultimate weapons): that weapon skill's damage, shown beside Weapon skill
                -- damage as a day's bonus is: +X% (+X+15% Exudation). Main and ranged weapons only: a Sub's weapon
                -- skills are not used.
                local wsDmg = owner and (toggle == nil) and ((item.slot == 'Main') or (item.slot == 'Range'))
                    and (aliases[normalize(owner)] == nil) and (owners[owner:lower()] == nil)
                    and rest:match('^DMG:?%s*%+%s*(%d+%.?%d*)%%%s*$')
                if wsDmg then
                    local key = 'ws:' .. normalize(owner)
                    toggle = toggles[key]
                    if not toggle then
                        toggle = { key = key, label = owner, kind = 'Condition', lines = {} }
                        toggles[key] = toggle
                    end
                    rest = 'Weapon skill damage+' .. wsDmg .. '%'
                end
                if toggle then condition, line = { toggle = toggle }, rest
                elseif lower:match('^set[%s:(]') or lower:match('^latent') or lower:match('^unity')
                    or lower:match('^weather:') or lower:match('^day:')
                    or lower:match('^while ') or lower:match('^during ') or lower:match('^after ')
                        or lower:match('^when ')
                    or lower:match('^additional effect:')
                    or lower:match('^enchantment') or lower:match('^aftermath:') then condition = { toggle = false } end
                -- 'Augments "Impetus"' is an effect of its own, not a condition: the lines after it count as usual
                local slotOnly = owner and slotOwners[owner:lower()]
                if toggle then -- the condition's own words are not an inline condition
                elseif slotOnly and slotOnly == item.slot and not condition then line = rest
                elseif owner and owners[owner:lower()] ~= nil then
                    scope, line = owners[owner:lower()], rest
                elseif owner and not owner:find('%d') and not aliases[normalize(owner)] then
                    condition = { toggle = false }
                end
                local body = toggle and rest:lower() or lower
                local plain = body:gsub('[hm]p recovered while healing', '')
                local inlineConditional = plain:find(' while ', 1, true) or body:find(' during ', 1, true)
                    or body:find(' when ', 1, true) or body:find('daytime', 1, true) or body:find('nighttime', 1, true)
                    or body:find(' if ', 1, true) or body:find(' with ', 1, true) or body:find(' under ', 1, true)
                    or body:find(' set:', 1, true) or body:find('latent effect', 1, true)
                local variable = line:find('~', 1, true) or line:find('%d%s*%-%s*%d')
                    or lower:find('occasionally', 1, true) or lower:find('occ%.')
                local info = condition and condition.toggle
                if info and (info.kind == 'Condition') and not inlineConditional and not variable then
                    -- a day, time, weather or area: not a toggle; each stat shows its total then, in brackets
                    info.lines[#info.lines + 1] = original
                    info.values = info.values or {}
                    local ok, rest2 = accumulate(item, line, scope, info.values, true)
                    if (not ok) or (#rest2 > 0) then note(item, original, 'Conditional or variable effect') end
                elseif info and not inlineConditional and not variable then
                    info.lines[#info.lines + 1] = original
                    if info.on then
                        local once = info.kind == 'Set' and normalize(line) -- the same set bonus on several pieces
                        if not (once and setSeen[once]) then
                            if once then setSeen[once] = true end
                            count(item, line, scope, original, true)
                        end
                        info.useful = true
                    else -- off: under Conditions (its lines in the hover), a note only for what it cannot count
                        local ok, rest2 = accumulate(item, line, scope, {}, true)
                        if ok then info.useful = true end
                        if (not ok) or (#rest2 > 0) then note(item, original, 'Conditional or variable effect') end
                    end
                elseif condition or inlineConditional or variable then
                    note(item, original, 'Conditional or variable effect')
                else count(item, line, scope, original) end
            end
        end
    end
    local setPieces = {} -- KNOWN_SETS entry -> { pieces }
    for _, item in ipairs(items) do
        -- Karagoz Scarpe +1 prints its "Automaton: INT+20 MND+20" after "Set:" (the NQ has it as a stat, before the set line)
        if (item.name == 'Karagoz Scarpe +1') and item.description then
            item.description = item.description:gsub('Set:%s*(Automaton: INT%+20 MND%+20)%s*\n', '%1\nSet: ')
        end
        for _, set in ipairs(KNOWN_SETS) do
            if item.name and set.member(item) then
                item.knownSet = set
                setPieces[set] = setPieces[set] or {}
                table.insert(setPieces[set], item)
            end
        end
    end
    for _, item in ipairs(items) do
        local extra, before = (item.id and HIDDEN[item.id]) or HIDDEN_NAMED[string.lower(item.name or '')]
            or HIDDEN_NAMED[(string.gsub(string.lower(item.longName or ''), '^%a+ of ', ''))], {} -- 'pair of ...'
        if extra then for key, row in pairs(model.values) do before[key] = row.value end end
        if item.description and item.description ~= '' then parse(item, item.description)
        else note(item, 'Base description unavailable', 'Unknown base stats') end
        if item.unknownAugments then
            model.baseOnly = model.baseOnly + 1
            note(item, 'Exact augment bonuses are unavailable or ambiguous', 'Base stats only')
        else
            for _, augment in ipairs(item.augments or {}) do parse(item, augment) end
        end
        for _, h in ipairs(extra or {}) do
            local own = {}
            accumulate(item, h.line, '', own)
            local given = false -- the item's own text or augments already have it
            for key in pairs(own) do
                if model.values[key] and (model.values[key].value ~= (before[key] or 0)) then given = true end
            end
            if not given then
                accumulate(item, h.line, '', model.values)
                unnote(item, h.find)
            end
        end
    end
    for set, pieces in pairs(setPieces) do
        local bonus = set.bonus(#pieces)
        if bonus then count(pieces[1], bonus, '', set.label .. ' (' .. #pieces .. ' pieces): ' .. bonus) end
        if set.avatar and (setPieces[KNOWN_SETS[2]] ~= nil) then -- Regal Belt with an Artifact piece on
            count(pieces[1], 'Accuracy+15 Ranged Accuracy+15 Magic Accuracy+15', 'Avatar', 'Regal Belt set (avatar)')
        end
    end
    model.rows = sorted(model.values)
    -- "When" totals: each stat's total on that day, time, weather or area, e.g. VIT +192 (+212 On Darksdays).
    -- model.display: the rows plus those only a condition gives (at 0), for the Stats tab's list.
    local whenRows, envs = {}, {}
    for _, info in pairs(toggles) do
        if (info.kind == 'Condition') and (info.values ~= nil) then envs[#envs + 1] = info end
    end
    table.sort(envs, function(a, b) return a.label < b.label end)
    for _, info in ipairs(envs) do
        for key, v in pairs(info.values) do
            local base = model.values[key]
            local row = whenRows[key]
            if row == nil then
                row = {}
                for k, x in pairs(base or v) do row[k] = x end
                if base == nil then row.value = 0 end
                whenRows[key] = row
            end
            local total = math.floor(((base and base.value) or 0) * 100 + v.value * 100 + 0.5) / 100
            row.whenText = ((row.whenText ~= nil) and (row.whenText .. ', ') or '')
                .. stats.Format(total, row.unit) .. ' ' .. info.label
        end
    end
    for _, row in pairs(whenRows) do row.whenText = '(' .. row.whenText .. ')' end
    do -- the rows with no "when" join them, in order
        local all = {}
        for _, row in ipairs(model.rows) do if whenRows[row.key] == nil then all[row.key] = row end end
        for key, row in pairs(whenRows) do all[key] = row end
        model.display = sorted(all, true)
    end
    for _, info in pairs(toggles) do
        if info.useful and (info.kind ~= 'Condition') then model.conditions[#model.conditions + 1] = info end
    end
    table.sort(model.conditions, function(a, b)
        if (a.kind == 'Condition') ~= (b.kind == 'Condition') then return a.kind == 'Condition' end
        if a.kind ~= b.kind then return a.kind < b.kind end
        return a.label < b.label
    end)
    model.coverage = string.format('%d items | %d unchanged slots | %d rules', model.pieces,
        model.unchanged, model.rules)
    return model
end

function stats.Compare(left, right)
    local rows, seen = {}, {}
    for _, source in ipairs({ left.values, right.values }) do
        for key, entry in pairs(source) do
            if not seen[key] then
                seen[key] = true
                local a, b = left.values[key], right.values[key]
                local before, after = a and a.value or 0, b and b.value or 0
                local delta = math.floor((after - before) * 100 + 0.5) / 100
                local row = { key = key, name = entry.name, group = entry.group, order = entry.order,
                    unit = entry.unit, direction = entry.direction, value = delta,
                    before = stats.Format(before, entry.unit), after = stats.Format(after, entry.unit),
                    delta = delta, deltaText = stats.Format(delta, entry.unit) }
                rows[#rows + 1] = row
            end
        end
    end
    table.sort(rows, function(a,b)
        if a.group ~= b.group then return groups[a.group] < groups[b.group] end
        if a.order ~= b.order then return a.order < b.order end
        return a.key < b.key
    end)
    local warnings, byText = {}, {}
    for side, model in ipairs({ left, right }) do
        for _, message in ipairs(model.layerWarnings or {}) do
            local entry = byText[message]
            if not entry then
                entry = { text = message, sides = 0 }; byText[message] = entry; warnings[#warnings + 1] = entry
            end
            local flag = side == 1 and 1 or 2
            if entry.sides ~= 3 and entry.sides ~= flag then entry.sides = entry.sides + flag end
        end
    end
    return { rows = rows, left = left, right = right, warnings = warnings }
end
-- Compare's pinned stats (names, in order): each one's row from pair.rows, else a 0 / 0 row of that stat.
stats.DefaultPins = { 'Damage taken', 'Physical damage taken', 'Magic damage taken', 'HP', 'MP', 'STR',
    'Weapon skill damage' }
function stats.Pinned(pair, names)
    local out, byName = {}, {}
    for _, row in ipairs(pair.rows or {}) do -- (HP and HP %: both rows, by name)
        local l = string.lower(row.name)
        byName[l] = byName[l] or {}
        table.insert(byName[l], row)
    end
    for _, n in ipairs(names or {}) do
        local e = aliases[normalize(n)] -- DT, PDT: the stat's own name
        local rows = byName[string.lower((e ~= nil) and e.name or n)] or {}
        local row = rows[1] -- the stat's own unit first: HP +1200, not Plat. Mog. Belt's HP +10%
        for _, r in ipairs(rows) do if (e ~= nil) and (r.unit == e.unit) then row = r end end
        if row == nil then
            if e ~= nil then
                local zero = stats.Format(0, e.unit)
                row = { key = e.name, name = e.name, group = e.group, unit = e.unit, direction = e.direction,
                    value = 0, text = zero, before = zero, after = zero, delta = 0, deltaText = zero }
            end
        end
        if row ~= nil then out[#out + 1] = row end
    end
    return out
end
-- The saved pins (EditorComparePins): a list, every job's (as first saved), or { all = list, WAR = list }: a job's
-- own list (empty: none) else all, else the list, else DefaultPins.
function stats.PinsFor(saved, job)
    if type(saved) ~= 'table' then return stats.DefaultPins end
    if (job ~= nil) and (type(saved[job]) == 'table') then return saved[job] end
    if type(saved.all) == 'table' then return saved.all end
    if (saved[1] ~= nil) or (next(saved) == nil) then return saved end
    return stats.DefaultPins
end
-- name pinned or unpinned on this job: a new saved table, the job's own list ({ all = the old list } kept).
function stats.TogglePin(saved, job, name)
    local out = {}
    if type(saved) == 'table' then
        if (saved[1] ~= nil) or (next(saved) == nil) then out.all = saved
        else for k, v in pairs(saved) do out[k] = v end end
    end
    local list, found = {}, false
    for _, n in ipairs(stats.PinsFor(saved, job)) do
        if string.lower(n) == string.lower(name) then found = true else list[#list + 1] = n end
    end
    if not found then list[#list + 1] = name end
    out[job or 'all'] = list
    return out
end
-- == What a set is for: the stats its kind is about, first in the Stats tab and shown at 0 too ==
-- { label, stats, caps (the cap rows to show: gceditui caps' keys), tp (the TP meter), own (also every stat that
-- names the set: '"Quick Draw"', '"Random Deal" effect') }
local MULTI, NONE = { multi = true }, {}
local FOCUS = {
    ws = { 'Weapon skill', { 'Weapon skill damage', 'Physical damage limit', 'TP Bonus', 'Attack', 'Accuracy',
        'Critical hit damage' }, caps = MULTI },
    magicws = { 'Magic weapon skill', { 'Weapon skill damage', 'Magic attack bonus', 'Magic damage', 'Magic accuracy',
        'TP Bonus' }, caps = NONE },
    tp = { 'Melee', { 'Store TP', 'Double Attack', 'Triple Attack', 'Quadruple Attack', 'Dual Wield', 'Accuracy',
        'Attack', 'Critical hit rate', 'Subtle Blow', 'Subtle Blow II' }, caps = { haste = true, dt = true,
        multi = true }, tp = true },
    burst = { 'Magic burst', { 'Magic burst damage', 'Magic burst damage II', 'Magic attack bonus', 'Magic damage',
        'Magic accuracy', 'Magic burst accuracy', 'Magic critical hit rate', 'Magic critical hit damage', 'INT',
        'Elemental magic skill' }, caps = NONE },
    nuke = { 'Nuke', { 'Magic attack bonus', 'Magic damage', 'Magic accuracy', 'Magic critical hit rate',
        'Magic critical hit damage', 'INT', 'Elemental magic skill' }, caps = NONE },
    precast = { 'Precast', { 'Fast Cast', 'Quick Magic' }, caps = { fastcast = true, quickmagic = true } },
    preshot = { 'Preshot', { 'Snapshot', 'Rapid Shot' }, caps = { snapshot = true } },
    midshot = { 'Ranged attack', { 'Ranged accuracy', 'Ranged attack', 'Store TP', 'AGI' }, caps = NONE },
    cure = { 'Cure', { 'Cure potency', 'Cure potency II', 'Healing magic skill', 'MND', 'Conserve MP' },
        caps = { cure = true } },
    enfeebling = { 'Enfeebling', { 'Magic accuracy', 'Enfeebling magic skill', 'Enfeebling magic effect',
        'Enfeebling magic duration', 'MND', 'INT' }, caps = NONE },
    enhancing = { 'Enhancing', { 'Enhancing magic duration', 'Enhancing magic skill' }, caps = NONE },
    dark = { 'Dark magic', { 'Dark magic skill', 'Drain and Aspir potency', 'Magic accuracy', 'INT' }, caps = NONE },
    idle = { 'Idle', { 'Refresh', 'Regen', 'Movement speed' }, caps = { dt = true } },
    quickdraw = { 'Quick Draw', { 'Magic attack bonus', 'Magic accuracy' }, caps = NONE, own = true },
    roll = { 'Phantom Roll', { 'Phantom Roll', 'Phantom Roll effect duration' }, caps = NONE, own = true },
    waltz = { 'Waltz', { 'Waltz potency', 'Waltz delay' }, caps = NONE, own = true },
    ja = { nil, {}, caps = NONE, own = true }, -- any other job ability: the stats that name it
}
-- A spell's skill (resources: 34 Enhancing, 35 Enfeebling, 36 Elemental, 37 Dark Magic), its set's kind.
local SPELL_SKILL = { [34] = 'enhancing', [35] = 'enfeebling', [36] = 'nuke', [37] = 'dark' }
local function spell_kind(name)
    if AshitaCore == nil then return nil end
    local ok, res = pcall(function() return AshitaCore:GetResourceManager() end)
    local spell = (ok and (res ~= nil)) and res:GetSpellByName(name, 0) or nil
    return (spell ~= nil) and SPELL_SKILL[spell.Skill] or nil
end
-- The kind, from the set's name, its built-in heading and its parent's name (Buffs_Ws['Aftermath: Lv.3']: a WS set).
-- elementalWS: MeebSwap settings' ElementalWS (Aeolian Edge: a magic WS). nil: no kind of its own (Midcast, Dt...).
local function focus_kind(set, elementalWS)
    local name = set.parentName or set.name
    local l, g = string.lower(name), set.builtin or set.group
    local base = string.match(name, '^([^_]+)_') or name -- ['Aeolian Edge_Acc'] is Aeolian Edge's
    local lb = string.lower(base)
    if string.find(l, 'bloodpact', 1, true) then return nil end -- the avatar's, not yours
    if string.match(l, '^precast') or string.match(l, '_precast$') then return 'precast' end
    if string.match(l, '^preshot') then return 'preshot' end
    if string.match(l, '^midshot') then return 'midshot' end
    if (g == 'Weapon skills') or (g == 'Named weapon skills') or string.match(l, '^hoxne_ws') or (l == 'buffs_ws')
        or string.match(l, '^buffs_ws_') then
        if (type(elementalWS) == 'table') and (g == 'Named weapon skills')
            and ((elementalWS[name] ~= nil) or (elementalWS[base] ~= nil)) then return 'magicws' end
        return 'ws'
    end
    if (g == 'Melee') or string.match(l, '^hoxne_tp') or (l == 'buffs_tp') then return 'tp' end
    if g == 'Idle' then return 'idle' end
    if g == 'Job abilities' then
        if lb == 'quick draw' then return 'quickdraw' end
        if string.match(lb, ' roll$') or (lb == 'double-up') then return 'roll' end
        if string.find(lb, 'waltz', 1, true) then return 'waltz' end
        return 'ja'
    end
    if g == 'Spells (by name)' then -- (Actinic Burst: a spell, not a burst set)
        if string.find(lb, '^cur[ea]') then return 'cure' end
        return spell_kind(base)
    end
    if string.match(l, 'burst$') then return 'burst' end -- Burst, HelixBurst, ['Elemental Magic_Burst']
    if string.find(l, 'elemental magic', 1, true) or string.find(l, 'nuke', 1, true) then return 'nuke' end
    if string.find(l, 'cur[ea]') or string.find(l, 'healing', 1, true) then return 'cure' end
    if string.find(l, 'enfeebl', 1, true) then return 'enfeebling' end
    if string.find(l, 'enhanc', 1, true) then return 'enhancing' end
    if string.find(l, 'dark magic', 1, true) then return 'dark' end
    return nil
end
-- { label, rows, caps, tp } for the set's kind (rows as Pinned's: each stat, else at 0), or nil (no kind, or a job
-- ability no stat names). settings: MeebSwap's.
function stats.Focus(model, set, settings)
    local kind = (set ~= nil) and focus_kind(set, (type(settings) == 'table') and settings.ElementalWS or nil) or nil
    local cfg = (kind ~= nil) and FOCUS[kind] or nil
    if cfg == nil then return nil end
    local base = string.match(set.parentName or set.name, '^([^_]+)_') or set.parentName or set.name
    local rows = stats.Pinned(model, cfg[2])
    if cfg.own then -- the stats naming the ability: '"Quick Draw"', 'Quick Draw damage', '"Random Deal" effect'
        local have, own = {}, normalize(base)
        for _, r in ipairs(rows) do have[string.lower(r.name)] = true end
        for _, r in ipairs(model.rows or {}) do
            if not have[string.lower(r.name)] and string.find(normalize(r.name), own, 1, true) then
                have[string.lower(r.name)] = true
                rows[#rows + 1] = r
            end
        end
    end
    if cfg.own then -- 'Enhances "Wild Card" effect' on a piece: with Wild Card's set (Phantom Roll's: every roll's)
        local own, anyRoll = normalize(base), (kind == 'roll') and (normalize(base) == 'phantomroll')
        for _, e in ipairs(model.enhances or {}) do
            local w = normalize(e.what)
            if (w == own) or (anyRoll and (string.sub(w, -4) == 'roll')) then
                rows[#rows + 1] = { key = 'enh:' .. w .. e.slot, name = 'Enhances "' .. e.what .. '"', text = e.item,
                    group = 'Abilities', value = 0 }
            end
        end
    end
    if #rows == 0 then return nil end
    return { kind = kind, label = cfg[1] or base, rows = rows, caps = cfg.caps, tp = cfg.tp == true }
end
-- A Buffs set's buffs (Buffs_Tp['Impetus&Footwork']: both), on by themselves in Build (auto); nil for any other set.
function stats.AutoBuffs(set)
    local parent = (set ~= nil) and set.parentName or nil
    if (parent == nil) or (set.key == nil) or not string.match(string.lower(parent), '^buffs') then return nil end
    local out = {}
    for buff in string.gmatch(set.key, '[^&]+') do out[stats.BuffKey(buff)] = true end
    return out
end
-- == The item hover: an item's stats as a grid ==
-- item: { name, description, augments = { text } }. { groups = { { name, cells = { { name, text, aug } } } },
-- other = { text } (lines not added up, as written), aug (any cell its augments change) }; cached by its text.
local gridCache, gridOrder, gridAt = {}, {}, 0
function stats.ItemGrid(item)
    local key = tostring(item.name) .. '\0' .. tostring(item.description) .. '\0'
        .. table.concat(item.augments or {}, '\0')
    if gridCache[key] ~= nil then return gridCache[key] end
    local function build(augs) -- as a Main: its DMG and Delay count too ('Main: ' taken off below)
        return stats.Build({ { name = item.name, slot = 'Main', description = item.description, augments = augs } })
    end
    local base, full = build({}), build(item.augments or {})
    local out, byGroup = { groups = {}, other = {}, aug = false }, {}
    for _, row in ipairs(full.display or full.rows) do
        local was = base.values[row.key]
        local aug = (#(item.augments or {}) > 0) and ((was == nil) or (was.value ~= row.value))
        local g = byGroup[row.group]
        if g == nil then
            g = { name = row.group, cells = {} }
            byGroup[row.group], out.groups[#out.groups + 1] = g, g
        end
        local name, text = string.gsub(string.gsub(row.name, '^Main: ', ''), '^Pet: ', ''), row.text
        if (name == 'Weapon damage') or (name == 'Weapon delay') then -- DMG:166 Delay:240, as the game says them
            name, text = (name == 'Weapon damage') and 'DMG' or 'Delay', string.gsub(text, '^%+', '')
        end
        g.cells[#g.cells + 1] = { name = name, aug = aug,
            text = text .. ((row.whenText ~= nil) and (' ' .. row.whenText) or '') }
        if aug then out.aug = true end
    end
    for _, c in ipairs(full.conditions or {}) do -- 'Latent effect: ...', 'Climactic Flourish: ...' as one line each
        if #c.lines > 0 then out.other[#out.other + 1] = table.concat(c.lines, '  ') end
    end
    for _, e in ipairs(full.enhances or {}) do out.other[#out.other + 1] = 'Enhances "' .. e.what .. '" effect' end
    for _, n in ipairs(full.notes or {}) do
        if (n.reason ~= 'Unknown base stats') and (n.reason ~= 'Base stats only') then
            out.other[#out.other + 1] = n.text
        end
    end
    gridAt = gridAt % 32 + 1
    if gridOrder[gridAt] ~= nil then gridCache[gridOrder[gridAt]] = nil end
    gridOrder[gridAt], gridCache[key] = key, out
    return out
end
-- == TP per hit (BG-Wiki: Tactical Points, Dual Wield, Martial Arts, Store TP, Merit Points; LandSandBoat
-- scripts/combat/basic/tp.lua) ==
-- Traits by job: { level, value }, the best one reached counts (main job, or sub job at its level).
stats.TP_TRAITS = {
    dw = { NIN = { { 10, 10 }, { 25, 15 }, { 45, 25 }, { 65, 30 }, { 85, 35 } },
        DNC = { { 20, 10 }, { 40, 15 }, { 60, 25 }, { 80, 30 } },
        THF = { { 83, 10 }, { 90, 15 }, { 98, 25 } } },
    ma = { MNK = { { 1, 400 }, { 16, 380 }, { 31, 360 }, { 46, 340 }, { 61, 320 }, { 75, 300 }, { 82, 280 } },
        PUP = { { 25, 400 }, { 50, 380 }, { 75, 360 }, { 87, 340 }, { 97, 320 } } },
    stp = { SAM = { { 10, 10 }, { 30, 15 }, { 50, 20 }, { 70, 25 }, { 90, 30 } } },
}
-- Main job only, at 99: job point gifts (on unless turned off), job point categories and merits (at most unless
-- set). key: the option's name in EditorTPOptions.
stats.TP_EXTRAS = {
    -- MNK and SAM gifts: BG-Wiki Monk / Samurai job pages; MNK has no Martial Arts Effect job point category.
    MNK = { { key = 'gift100', label = '100 JP gift (Martial Arts VIII: 275)', kind = 'gift' },
        { key = 'gift1200', label = '1200 JP gift (Martial Arts IX: 270)', kind = 'gift' } },
    PUP = { { key = 'maEffect', label = 'Martial Arts Effect job points (-2 delay each)', kind = 'rank', max = 20 },
        { key = 'gift550', label = '550 JP gift (Martial Arts Effect: delay -5)', kind = 'gift' } },
    THF = { { key = 'gift550', label = '550 JP gift (Dual Wield IV: 30%)', kind = 'gift' } },
    DNC = { { key = 'gift550', label = '550 JP gift (Dual Wield V: 35%)', kind = 'gift' } },
    -- BLU: the traits its set spells give (BG-Wiki: Dual Wield I-VI 10/15/25/30/35/40%, Store TP I-V 10/15/20/25/30):
    -- a tier you set, none unless set.
    BLU = { { key = 'dwTier', label = 'Dual Wield tier from your blue magic (I-VI)', kind = 'tier', max = 6,
            values = { 10, 15, 25, 30, 35, 40 } },
        { key = 'stpTier', label = 'Store TP tier from your blue magic (I-V)', kind = 'tier', max = 5,
            values = { 10, 15, 20, 25, 30 } } },
    SAM = { { key = 'stpMerit', label = 'Store TP Effect merits (+2 each)', kind = 'rank', max = 5 },
        { key = 'gift125', label = '125 JP gift (Store TP Effect +2)', kind = 'gift' },
        { key = 'gift450', label = '450 JP gift (Store TP Effect +2)', kind = 'gift' },
        { key = 'gift1050', label = '1050 JP gift (Store TP Effect +2)', kind = 'gift' },
        { key = 'gift1900', label = '1900 JP gift (Store TP Effect +2)', kind = 'gift' } },
}
local function trait(kind, job, level)
    local best
    for _, t in ipairs((stats.TP_TRAITS[kind][job or ''] or {})) do
        if (level or 0) >= t[1] then best = t[2] end
    end
    return best
end
function stats.TPOption(opts, e) -- the option's value: a gift true unless false, a rank its max unless set
    local v = (opts or {})[e.key]
    if e.kind == 'gift' then return v ~= false end
    if e.kind == 'tier' then return math.max(0, math.min(e.max, tonumber(v) or 0)) end
    return math.max(0, math.min(e.max, tonumber(v) or e.max))
end
-- TP gained per hit at this delay (floored), before Store TP.
function stats.BaseTP(delay)
    local tp
    if delay <= 180 then tp = 61 + (delay - 180) * 63 / 360
    elseif delay <= 540 then tp = 61 + (delay - 180) * 88 / 360
    elseif delay <= 630 then tp = 149 + (delay - 540) * 20 / 360
    elseif delay <= 720 then tp = 154 + (delay - 630) * 28 / 360
    elseif delay <= 900 then tp = 161 + (delay - 720) * 24 / 360
    else tp = 173 + (delay - 900) * 28 / 360 end
    return math.floor(tp)
end
-- who: { job, level, sub, subLevel, opts } (job abbreviations). worn: the weapons you wear (a model), for a set that
-- leaves Main unchanged. nil without a main weapon's delay.
function stats.TP(model, who, worn)
    local t = {}
    for _, row in ipairs(model.rows) do t[row.name] = (t[row.name] or 0) + row.value end
    local h2h, usedWorn = model.h2h, false
    if (t['Main: Weapon delay'] == nil) and (worn ~= nil) then -- the set's other slots, your weapons'
        for _, row in ipairs(worn.rows) do t[row.name] = (t[row.name] or 0) + row.value end
        h2h, usedWorn = worn.h2h, true
    end
    local main, sub = t['Main: Weapon delay'], t['Sub: Weapon delay']
    if (main == nil) or (main <= 0) then return nil end
    who = who or {}
    local opts, isMain99 = who.opts or {}, (who.level or 0) >= 99
    local function extra(key)
        for _, e in ipairs(stats.TP_EXTRAS[who.job or ''] or {}) do
            if e.key == key then return isMain99 and stats.TPOption(opts, e) or false end
        end
        return false
    end
    local function blu(key) -- a BLU tier's value (main job: blue magic is set on BLU only)
        if who.job ~= 'BLU' then return 0 end
        for _, e in ipairs(stats.TP_EXTRAS.BLU) do
            if e.key == key then
                local n = stats.TPOption(opts, e)
                return (n > 0) and e.values[n] or 0
            end
        end
        return 0
    end
    local out = { parts = {}, worn = usedWorn }
    local stpGear, stpTrait = t['Store TP'] or 0, 0
    stpTrait = math.max(trait('stp', who.job, who.level) or 0, trait('stp', who.sub, who.subLevel) or 0,
        blu('stpTier'))
    local stpMerit, stpGift = 0, 0
    if who.job == 'SAM' then
        stpMerit = (extra('stpMerit') or 0) * 2
        for _, k in ipairs({ 'gift125', 'gift450', 'gift1050', 'gift1900' }) do
            if extra(k) then stpGift = stpGift + 2 end
        end
    end
    out.stp = stpGear + stpTrait + stpMerit + stpGift
    local delay
    if h2h then
        local ma = math.min(trait('ma', who.job, who.level) or 480, trait('ma', who.sub, who.subLevel) or 480)
        if who.job == 'MNK' then
            if extra('gift100') then ma = 275 end
            if extra('gift1200') then ma = 270 end
        elseif (who.job == 'PUP') and isMain99 then
            ma = ma - 2 * (extra('maEffect') or 0) - (extra('gift550') and 5 or 0)
        end
        local gear = t['Martial Arts'] or 0
        local round = ma + main - gear
        delay = math.max(math.floor(round / 2), 48) -- a fist: half the round (96 at least)
        out.hands, out.how = 2, 'a fist: (' .. ma .. ' Martial Arts + ' .. main .. ' weapon'
            .. ((gear ~= 0) and (' - ' .. gear .. ' gear') or '') .. ') / 2 = ' .. delay
    elseif (sub ~= nil) and (sub > 0) then
        local dwTrait = math.max(trait('dw', who.job, who.level) or 0, trait('dw', who.sub, who.subLevel) or 0)
        if (who.job == 'THF') and extra('gift550') then dwTrait = math.max(dwTrait, 30) end
        if (who.job == 'DNC') and extra('gift550') then dwTrait = math.max(dwTrait, 35) end
        dwTrait = math.max(dwTrait, blu('dwTier'))
        local dw = dwTrait + (t['Dual Wield'] or 0)
        delay = math.floor((main + sub) * (100 - dw) / 100 / 2)
        out.hands, out.how = 2, 'a hand: (' .. main .. ' + ' .. sub .. ') x (1 - ' .. dw .. '% Dual Wield'
            .. ((dwTrait > 0) and (': trait ' .. dwTrait) or '') .. ') / 2 = ' .. delay
    else
        delay, out.hands, out.how = main, 1, 'delay ' .. main
    end
    out.delay, out.base = delay, stats.BaseTP(delay)
    out.perHit = math.floor(out.base * (100 + out.stp) / 100)
    out.hits = math.ceil(1000 / out.perHit)
    out.rounds = math.ceil(1000 / (out.perHit * out.hands))
    out.stpText = 'Store TP ' .. out.stp .. ' (gear ' .. stpGear .. ((stpTrait > 0) and (', trait ' .. stpTrait) or '')
        .. ((stpMerit > 0) and (', merits ' .. stpMerit) or '') .. ((stpGift > 0) and (', gifts ' .. stpGift) or '')
        .. ')'
    return out
end
-- The picker's stat search. A stat by what was typed: its name, a short name the game's texts use (DT, MAB, PDL...)
-- or one players use (FC, DA, WSD...); else every stat whose name holds each word typed (the stat only when one fits).
local SEARCH_SHORT = { fc = 'Fast Cast', da = 'Double Attack', ta = 'Triple Attack', qa = 'Quadruple Attack',
    wsd = 'Weapon skill damage', crit = 'Critical hit rate', critdmg = 'Critical hit damage', dw = 'Dual Wield',
    stp = 'Store TP', sb = 'Subtle Blow', sird = 'Spell interruption rate down', mbd = 'Magic burst damage',
    mbb = 'Magic burst damage', macc = 'Magic accuracy', matk = 'Magic attack bonus', racc = 'Ranged accuracy',
    ratk = 'Ranged attack', th = 'Treasure Hunter', ms = 'Movement speed', mdmg = 'Magic damage' }
stats.SEARCH_SHORT = SEARCH_SHORT
function stats.Find(text)
    local key = normalize(tostring(text or ''))
    if key == '' then return nil, {} end
    local exact = aliases[key] or ((SEARCH_SHORT[key] ~= nil) and aliases[normalize(SEARCH_SHORT[key])]) or nil
    if exact ~= nil then return exact, { exact } end
    local words, list = {}, {}
    for w in string.gmatch(string.lower(tostring(text)), '%w+') do words[#words + 1] = w end
    for _, d in ipairs(definitions) do
        local name, all = string.lower(d.name), true
        for _, w in ipairs(words) do
            if not string.find(name, w, 1, true) then all = false break end
        end
        if all then list[#list + 1] = d end
    end
    if #list == 1 then return list[1], list end
    return nil, list
end
-- Build's value for that stat (its own unit's rows; else another unit's), and the unit; nil when it has none. A
-- weapon stat counts in a weapon slot as Build names it there (Main: Weapon damage).
function stats.ValueOf(model, def, slot)
    local label = (def.weapon and weaponSlots[slot]) and (slot .. ': ' .. def.name) or def.name
    local own, other, otherUnit = nil, nil, nil
    for _, row in pairs((model or {}).values or {}) do
        if row.name == label then
            if row.unit == def.unit then own = (own or 0) + row.value
            elseif other == nil then other, otherUnit = row.value, row.unit end
        end
    end
    if own ~= nil then return own, def.unit end
    return other, otherUnit
end

return stats
