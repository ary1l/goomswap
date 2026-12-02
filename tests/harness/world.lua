-- The game a test plays: one character, its bags and worn gear, and the items, spells, abilities and buffs a test
-- names. tests/harness/ashita.lua serves it to LuAshitacast and GoomSwap as Ashita would; a test changes it (job,
-- TP, status, buffs, gear) between events.
local W = {}

W.JOBS = { 'WAR', 'MNK', 'WHM', 'BLM', 'RDM', 'THF', 'PLD', 'DRK', 'BST', 'BRD', 'RNG', 'SAM', 'NIN', 'DRG', 'SMN',
    'BLU', 'COR', 'PUP', 'DNC', 'SCH', 'GEO', 'RUN' }
W.STATUS = { Idle = 0, Engaged = 1, Dead = 2, Resting = 33 } -- (LAC's EntityStatus is indexed by these + 1)
W.SLOTS = { Main = 1, Sub = 2, Range = 3, Ammo = 4, Head = 5, Body = 6, Hands = 7, Legs = 8, Feet = 9, Neck = 10,
    Waist = 11, Ear1 = 12, Ear2 = 13, Ring1 = 14, Ring2 = 15, Back = 16 }
-- The buffs a test can put on, by name; all there from the start, as the game's resources are (the engine caches
-- what a name matches). Aftermath's ids are the game's (gcinclude.AftermathUp reads 270-273 by number).
W.BUFF_IDS = { ['Aftermath: Lv.1'] = 270, ['Aftermath: Lv.2'] = 271, ['Aftermath: Lv.3'] = 272, ['Aftermath'] = 273,
    ['SJ Restriction'] = 157 }
-- Spell skills, types and elements as the game's resources number them (LuAshitacast's constants tables are these
-- plus one: ResolveString reads table[value + 1]).
W.SKILLS = { Divine = 32, Healing = 33, Enhancing = 34, Enfeebling = 35, Elemental = 36, Dark = 37, Singing = 40,
    Geomancy = 44 }
W.SPELL_TYPES = { White = 1, Black = 2, Song = 5 }
W.ELEMENTS = { Fire = 0, Ice = 1, Wind = 2, Earth = 3, Thunder = 4, Water = 5, Light = 6, Dark = 7 }

function W.job_id(abbr)
    for i, j in ipairs(W.JOBS) do if j == abbr then return i end end
    error('no job ' .. tostring(abbr))
end

function W.New()
    local w = {
        name = 'Goomy', id = 0x1234, index = 100, zone = 1,
        main = 1, mainLevel = 99, sub = 0, subLevel = 0, zoning = false,
        hp = 2000, hpMax = 2000, mp = 1000, mpMax = 1000, tp = 0, status = 0, moving = false,
        buffs = {}, -- buff ids
        items = {}, byName = {}, nextItem = 30000, -- resources: id -> { Id, Name, Slots, Jobs, Level, Flags... }
        spells = {}, spellByName = {}, abilities = {}, abilityByName = {}, buffNames = {},
        bags = {}, -- bag -> index -> { Id, Index, Count, Flags, Extra }
        equip = {}, -- slot 1-16 -> { bag, index }
        sent = {}, -- chat commands the engine queued
        packets = {}, -- outgoing packets: { id, bytes }
    }
    for b = 0, 16 do w.bags[b] = {} end
    for name, id in pairs(W.BUFF_IDS) do w.buffNames[id] = name end
    return setmetatable(w, { __index = W })
end

-- == Resources ==
-- An item every job can wear in the given slots (names: W.SLOTS keys). opts: resource fields, as the game's: a weapon's
-- Skill (3 Sword, 11 Club, 12 Staff...), a shield's ShieldSize (1-5; 0 with Skill 0 in Sub alone: a grip).
function W:item(name, slots, opts)
    if self.byName[string.lower(name)] then return self.byName[string.lower(name)] end
    local bits = 0
    for _, s in ipairs(slots) do bits = bits + 2 ^ (assert(W.SLOTS[s], s) - 1) end
    self.nextItem = self.nextItem + 1
    local r = { Id = self.nextItem, Name = { name, name }, Slots = bits, Jobs = 0x7FFFFE, Level = 1, ItemLevel = 0,
        Flags = 0x800, StackSize = 1, Skill = 0, Type = 4, Races = 0x1FE }
    for k, v in pairs(opts or {}) do r[k] = v end
    self.items[r.Id], self.byName[string.lower(name)] = r, r
    return r
end

function W:spell(name, skill, opts)
    local key = string.lower(name)
    if self.spellByName[key] then return self.spellByName[key] end
    local id = #self.spells + 1
    local r = { Index = id, Id = id, Name = { name, name }, Skill = assert(W.SKILLS[skill], skill), Type = 2,
        Element = W.ELEMENTS.Light, CastTime = 8, ManaCost = 10, RecastDelay = 20, Targets = 5, LevelRequired = {} }
    for k, v in pairs(opts or {}) do r[k] = v end
    self.spells[id], self.spellByName[key] = r, r
    return r
end

-- A weapon skill (ids below 0x200, as LuAshitacast reads them) or a job ability (0x200 and up).
function W:ability(name, ws, opts)
    local key = string.lower(name)
    if self.abilityByName[key] then return self.abilityByName[key] end
    local n = 0
    for _ in pairs(self.abilities) do n = n + 1 end
    local id = (ws and 1 or 0x201) + n
    local r = { Id = id, Name = { name, name }, RecastTimerId = ws and 0 or (300 + n), Type = ws and 3 or 1 }
    for k, v in pairs(opts or {}) do r[k] = v end
    self.abilities[id], self.abilityByName[key] = r, r
    return r
end

function W:buff_id(name) return assert(W.BUFF_IDS[name], 'add ' .. name .. ' to W.BUFF_IDS') end

-- == The character ==
function W:set_job(main, level, sub, subLevel)
    self.main, self.mainLevel = W.job_id(main), level or 99
    self.sub, self.subLevel = sub and W.job_id(sub) or 0, subLevel or (sub and math.floor((level or 99) / 2)) or 0
end

function W:set_status(s) self.status = assert(W.STATUS[s], s) end
function W:set_tp(tp) self.tp = tp end
function W:add_buff(name) self.buffs[#self.buffs + 1] = self:buff_id(name) end
function W:remove_buff(name)
    local id = self:buff_id(name)
    for i = #self.buffs, 1, -1 do if self.buffs[i] == id then table.remove(self.buffs, i) end end
end

-- Puts a copy of the item in bag (default: Wardrobe, 8); returns its slot in the bag.
function W:give(name, bag)
    bag = bag or 8
    local r = assert(self.byName[string.lower(name)], 'no item ' .. name)
    local items = self.bags[bag]
    local index = 1
    while items[index] ~= nil do index = index + 1 end
    items[index] = { Id = r.Id, Index = index, Count = 1, Flags = 0, Extra = '' }
    return index
end

-- What a slot (name or 1-16) has on: the item's name, or nil.
function W:worn(slot)
    local e = self.equip[(type(slot) == 'string') and W.SLOTS[slot] or slot]
    if e == nil then return nil end
    local it = self.bags[e.bag][e.index]
    return it and self.items[it.Id].Name[1] or nil
end

-- Wears an item at once, as if equipped by hand.
function W:wear(slot, name)
    for bag = 0, 16 do
        for index, it in pairs(self.bags[bag]) do
            if self.items[it.Id].Name[1] == name then
                self.equip[W.SLOTS[slot]] = { bag = bag, index = index }
                return
            end
        end
    end
    error('not carried: ' .. name)
end

-- An outgoing packet LuAshitacast sent: equip (0x050) and equip set (0x051) change what is worn (XiPackets
-- GP_CLI_COMMAND_EQUIP_SET / EQUIPSET_SET: item index @4, equip slot @5, bag @6; the set's count @4, then 4 bytes a
-- piece from @8). Index 0 takes the slot off.
function W:packet(id, bytes)
    self.packets[#self.packets + 1] = { id = id, bytes = bytes }
    local function put(index, slot0, bag)
        local slot = slot0 + 1
        if index == 0 then self.equip[slot] = nil; return end
        for s, e in pairs(self.equip) do -- one copy is worn in one slot at a time
            if (e.bag == bag) and (e.index == index) then self.equip[s] = nil end
        end
        self.equip[slot] = { bag = bag, index = index }
    end
    if id == 0x50 then put(bytes[5], bytes[6], bytes[7]) end
    if id == 0x51 then
        for i = 1, bytes[5] do
            local at = 4 + i * 4 + 1
            put(bytes[at], bytes[at + 1], bytes[at + 2])
        end
    end
end

return W
