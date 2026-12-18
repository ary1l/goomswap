-- Get gear and Pack without Thorny's Packer plugin or Porter addon: MeebSwap does both itself.
--   Get gear: by a Porter Moogle, this job's pieces you don't own come off your storage slips first (Unpack); then
--     the pieces this job uses are moved out of your other bags (Satchel, Sack, Case; Safe, Storage, Locker, Safe 2
--     where in reach) into your gear bags, the first with room (settings.GearBags, in order: Wardrobe 1-8, then
--     Inventory). Gear there this job doesn't use goes out to settings.PutAwayBags (Satchel, Sack, Case, Safe,
--     Safe 2 by default, in order) only when there is no room. Nothing goes to a bag not in those lists.
--   Pack: by a Porter Moogle, the gear this job does not use that one of your slips can hold goes onto that slip.
-- Gear only, with one exception: an item with no equip slot (its resource Slots is 0) is never traded or stored, and
-- moves only as a supply: one named in a Packer list (everyone's, this character's or this job's: gcpackerlist.Merged)
-- comes into Inventory, whole stacks from your other bags, until Inventory holds the count asked (food, Remedies,
-- Silent Oil...). Nothing is ever moved out of Inventory that isn't gear. Stacks are never split or merged (a stack,
-- ammo or a supply, moves whole). Never touched either: an item whose Flags is not 0 (worn 5, linkshell
-- 19, bazaar 25...), and linkshells, linkpearls and pearlsacks by name. Every loop is bounded: a trade or menu answer
-- is sent M.TRIES times at most, a slip the moogle took nothing from is not traded again, and a run trades M.ROUNDS
-- times at most per step. The list: every set's gear plus profile.Packer, built as
-- LuAshitacast's integration.lua CreateOrderStruct does (MIT, ThornyFFXI) so a job file reads the same as /lac gear.
--
-- The moogle (from Thorny's Porter addon, MIT, ThornyFFXI: pack.lua, unpack.lua, data.lua; packet layouts checked
-- against atom0s' XiPackets):
--   - trade: outgoing 0x036 GP_CLI_ITEM_TRANSFER (UniqueNo u32 @4, ItemNumTbl u32[10] @8, PropertyItemIndexTbl
--     u8[10] @0x30, ActIndex u16 @0x3A, ItemNum u8 @0x3C; 0x40 bytes), from Inventory only, 8 items at most.
--   - the moogle's menu: incoming 0x034 GP_SERV_EVENTNUM (UniqueNo @4, num[8] @8, ActIndex @0x28, EventNum @0x2A,
--     EventPara @0x2C: the menu id below). It is blocked, so no menu opens. For a slip traded to take items off, num[0..5]
--     (@8, 192 bits) are the items on it and the byte @0x24 is the slip's number - 1.
--   - incoming 0x05C GP_SERV_PENDINGNUM (num[8] @4): the menu after an item is taken off (items bits @4, slip item id
--     u16 @0x1C).
--   - answers: outgoing 0x05B GP_CLI_EVENTEND (UniqueNo @4, EndPara u32 @8, ActIndex @0x0C, Mode u16 @0x0E,
--     EventNum @0x10, EventPara @0x12). Take an item off: Mode 1, EndPara = its place in the menu's list. Store what
--     was traded: Mode 0, EndPara 0. Leave: Mode 0, EndPara 0x40000000 (the client's own cancel value).
--   - in a menu, your entity status is 4 (an event); out of it, not.
-- Bag moves go through gcmove.lua (0x029, paced and confirmed one at a time).
local M = {}

M.RETRY = 6         -- s: a trade or menu answer not answered is sent again (Porter's RetryDelay)
M.TRIES = 3         -- sends of one trade or answer before the run stops
M.MOVE_TIMEOUT = 120 -- s for gcmove to finish one batch
M.ROUNDS = 60       -- trades in one run at most (a guard: each stores up to 7 or takes off one slip's pieces)

-- Menu ids by zone (Porter pack.lua / unpack.lua MenuIdByZone; Windower PorterPacker has the same, one apart).
M.STORE_MENU = { [26] = 620, [50] = 958, [53] = 329, [80] = 660, [87] = 602, [94] = 524, [231] = 873, [235] = 546,
    [240] = 869, [245] = 10105, [247] = 137, [248] = 1138, [249] = 337, [250] = 308, [252] = 245, [256] = 42,
    [279] = 12, [280] = 801, [298] = 12 }
M.TAKE_MENU = { [26] = 621, [50] = 959, [53] = 330, [80] = 661, [87] = 603, [94] = 525, [231] = 874, [235] = 547,
    [240] = 870, [245] = 10106, [247] = 138, [248] = 1139, [249] = 338, [250] = 309, [252] = 246, [256] = 43,
    [279] = 13, [280] = 802, [298] = 13 }
M.SLIP_IDS = {}
for i = 1, 33 do M.SLIP_IDS[i] = 29311 + i end -- Storage Slip 01..33: 29312..29344
local RELIC_SLIPS = { [29324] = true, [29328] = true, [29329] = true, [29337] = true, [29338] = true }
M.EQUIP_BAGS = { 0, 8, 10, 11, 12, 13, 14, 15, 16 }  -- Inventory and the Wardrobes
M.WARDROBES = { 8, 10, 11, 12, 13, 14, 15, 16 }
M.STORE_BAGS = { 5, 6, 7, 1, 9 }                     -- Satchel, Sack, Case, Safe, Safe 2 (PutAwayBags' default)
M.ALL_BAGS = { 0, 1, 2, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16 } -- not Temporary (3)
local KEYWORDS = { displaced = true, remove = true, ignore = true }
-- Bag names for the GearBags / PutAwayBags settings (any case, spaces ignored), by id.
M.BAG_IDS = { inventory = 0, safe = 1, mogsafe = 1, storage = 2, locker = 4, satchel = 5, sack = 6, case = 7,
    wardrobe = 8, wardrobe1 = 8, safe2 = 9, mogsafe2 = 9, wardrobe2 = 10, wardrobe3 = 11, wardrobe4 = 12,
    wardrobe5 = 13, wardrobe6 = 14, wardrobe7 = 15, wardrobe8 = 16 }
M.GEAR_BAGS = { 8, 10, 11, 12, 13, 14, 15, 16, 0 } -- defaults: the Wardrobes in order, then Inventory
-- Bags as the settings name them, in order: ids and what was refused. equip: only Inventory and the Wardrobes (gear
-- you can wear); else only the storage bags (never Inventory or a Wardrobe).
function M.Bags(list, equip, default)
    if type(list) ~= 'table' then return default, {} end
    local out, bad, seen = {}, {}, {}
    for _, v in ipairs(list) do
        local id = (type(v) == 'number') and v or M.BAG_IDS[string.gsub(string.lower(tostring(v)), '%s', '')]
        local isEquip = false
        for _, b in ipairs(M.EQUIP_BAGS) do if b == id then isEquip = true end end
        if (id == nil) or (id == 3) or (id < 0) or (id > 16) or (isEquip ~= equip) then
            bad[#bad + 1] = tostring(v)
        elseif not seen[id] then
            seen[id], out[#out + 1] = true, id
        end
    end
    return out, bad
end
local NEVER = { linkshell = true, linkpearl = true, pearlsack = true }
-- An item MeebSwap may move: gear, in no use (Flags 0: not worn, in a bazaar or an equipped linkshell), not a
-- linkshell / linkpearl / pearlsack.
function M.Movable(c) return c.gear and (c.flags == 0) and not NEVER[c.lname] end

-- == The list (LAC integration.lua CreateOrder / CombineItems / IntegrateItems) ==
local function order_of(item, supply)
    if type(item) == 'string' then
        if KEYWORDS[string.lower(item)] then return nil end
        return { name = string.lower(item), qty = 1, augs = {}, supply = supply }
    end
    if (type(item) ~= 'table') or (type(item.Name) ~= 'string') or KEYWORDS[string.lower(item.Name)] then
        return nil
    end
    local o = { name = string.lower(item.Name), augs = {}, supply = supply }
    local q = item.Quantity
    if q == 'all' then o.qty = -1 elseif type(q) == 'number' then o.qty = math.floor(q) else o.qty = 1 end
    if type(item.AugPath) == 'string' then o.path = string.upper(item.AugPath) end
    if type(item.AugRank) == 'number' then o.rank = item.AugRank end
    if type(item.AugTrial) == 'number' then o.trial = item.AugTrial end
    if type(item.Augment) == 'table' then
        for k, v in ipairs(item.Augment) do o.augs[k] = (string.gsub(v, '"', "'")) end
    elseif type(item.Augment) == 'string' then
        o.augs[1] = (string.gsub(item.Augment, '"', "'"))
    end
    return o
end
local function same(a, b)
    if (a.name ~= b.name) or (a.path ~= b.path) or (a.rank ~= b.rank) or (a.trial ~= b.trial) then return false end
    if #a.augs ~= #b.augs then return false end
    for i = 1, #a.augs do if a.augs[i] ~= b.augs[i] then return false end end
    return true
end
local function integrate(base, orders)
    for _, o in ipairs(orders) do
        local found = false
        for _, v in ipairs(base) do
            if same(o, v) then
                if (o.qty == -1) or (v.qty == -1) then v.qty = -1 elseif o.qty > v.qty then v.qty = o.qty end
                v.supply = v.supply or o.supply
                found = true
            end
        end
        if not found then base[#base + 1] = o end
    end
end
-- sets: profile.Sets; packer: profile.Packer (gcinclude.FillPacker's: the three Packer lists and MeebSwap's own;
-- its orders are .supply: a non-gear one is kept in Inventory). Each set counts its own copies (two of a ring:
-- 2); across sets the larger count wins.
function M.Orders(sets, packer)
    local all = {}
    for _, set in pairs((type(sets) == 'table') and sets or {}) do
        if type(set) == 'table' then
            local mine = {}
            for _, equip in pairs(set) do
                local o = order_of(equip)
                if o ~= nil then
                    local hit = false
                    for _, v in ipairs(mine) do
                        if same(o, v) then
                            if (o.qty == -1) or (v.qty == -1) then v.qty = -1 else v.qty = v.qty + o.qty end
                            hit = true
                            break
                        end
                    end
                    if not hit then mine[#mine + 1] = o end
                end
            end
            integrate(all, mine)
        end
    end
    for _, item in pairs((type(packer) == 'table') and packer or {}) do
        local o = order_of(item, true)
        if o ~= nil then integrate(all, { o }) end
    end
    return all
end

-- Does an owned copy fit an order? c: { lname, aug = { path, rank, augs } or nil } (aug read only when asked for).
function M.Fits(o, c, augOf)
    if o.name ~= c.lname then return false end
    if (o.path == nil) and (o.rank == nil) and (#o.augs == 0) then return true end
    local a = augOf(c)
    if a == nil then return false end
    if (o.path ~= nil) and (string.upper(tostring(a.path or '')) ~= o.path) then return false end
    if (o.rank ~= nil) and (a.rank ~= o.rank) then return false end
    for _, want in ipairs(o.augs) do
        local hit = false
        for _, have in ipairs(a.augs or {}) do if have == want then hit = true; break end end
        if not hit then return false end
    end
    return true
end

-- == Slips ==
local slipIndex = nil -- item id -> { slip item id, bit index (1-based) }
function M.SlipOf(slips, id)
    if slipIndex == nil then
        slipIndex = {}
        for _, sid in ipairs(M.SLIP_IDS) do
            for i, iid in ipairs(slips[sid] or {}) do
                if (iid ~= 0) and (slipIndex[iid] == nil) then slipIndex[iid] = { sid, i } end
            end
        end
    end
    local s = slipIndex[id]
    if s == nil then return nil end
    return s[1], s[2]
end
-- Bit n (1-based) of a byte string, low bit first, from byte `from` (1-based).
function M.Bit(data, from, n)
    local byte = string.byte(data, from + math.floor((n - 1) / 8))
    if byte == nil then return false end
    return math.floor(byte / 2 ^ ((n - 1) % 8)) % 2 == 1
end
-- The item ids a slip's bits say are on it, in menu order (bit order).
function M.OnSlip(slips, sid, data, from)
    local out = {}
    for i, iid in ipairs(slips[sid] or {}) do
        if (iid ~= 0) and M.Bit(data, from, i) then out[#out + 1] = iid end
    end
    return out
end
-- Can this copy go on its slip? (Porter data.lua CheckAugment.) bits(extraTable, offset, count): ashita.bits.unpack_be.
function M.CanSlip(sid, extra, bits)
    if type(extra) ~= 'string' then return true end
    local t = { string.byte(extra, 1, -1) }
    local augType, augFlag = t[1] or 0, t[2] or 0
    local maxAugs = 5
    if math.floor(augFlag / 0x40) % 2 == 1 then -- Magian: an unfinished trial can't be stored
        maxAugs = 4
        if (bits(t, 80, 15) ~= 0) and (bits(t, 95, 1) == 0) then return false end
    end
    local augmented = (augType == 2) or (augType == 3)
    if sid == 29313 then return not augmented end -- Storage Slip 02: never augmented
    if RELIC_SLIPS[sid] then -- relic slips: only augmented copies
        if not augmented then return false end
        for i = 1, maxAugs do if bits(t, 16 * i, 11) > 0 then return true end end
        return false
    end
    return true
end

-- == Packets ==
local function u32(n) return { n % 256, math.floor(n / 256) % 256, math.floor(n / 65536) % 256, math.floor(n / 16777216) % 256 } end
local function u16(n) return { n % 256, math.floor(n / 256) % 256 } end
local function put(t, at, bytes) for i, b in ipairs(bytes) do t[at + i] = b end end -- at: 0-based offset
-- 0x036: up to 8 { index, count } from Inventory.
function M.TradePacket(npcId, npcIndex, items)
    local p = {}
    for i = 1, 0x40 do p[i] = 0 end
    put(p, 0, { 0x36, 0x20, 0, 0 }) -- id 0x036, size 0x40 / 4 = 0x10 dwords in the top 7 bits
    put(p, 4, u32(npcId))
    for i, it in ipairs(items) do
        put(p, 8 + (i - 1) * 4, u32(it.count))
        p[0x30 + i] = it.index
    end
    put(p, 0x3A, u16(npcIndex))
    p[0x3C + 1] = #items
    return p
end
-- 0x05B: mode 1 (take an item off) or 0 (end).
function M.MenuPacket(npcId, npcIndex, endPara, mode, zone, menu)
    local p = {}
    for i = 1, 0x14 do p[i] = 0 end
    put(p, 0, { 0x5B, 0x0A, 0, 0 }) -- size 0x14 / 4 = 5 dwords
    put(p, 4, u32(npcId))
    put(p, 8, u32(endPara))
    put(p, 0x0C, u16(npcIndex))
    put(p, 0x0E, u16(mode))
    put(p, 0x10, u16(zone))
    put(p, 0x12, u16(menu))
    return p
end
M.LEAVE = 0x40000000
local function struct_u16(data, at) -- little-endian, at: 0-based
    local a, b = string.byte(data, at + 1, at + 2)
    return (a or 0) + (b or 0) * 256
end
local function struct_u32(data, at)
    local a, b, c, d = string.byte(data, at + 1, at + 4)
    return (a or 0) + (b or 0) * 256 + (c or 0) * 65536 + (d or 0) * 16777216
end

-- == The runner ==
-- g: the game (M.Game below, or a fake): scan() -> { { bag, index, id, count, flags, extra, lname, gear } },
--   available(bag), free(bag), move(pieces, to) (gcmove.Move), moving() (gcmove.Busy), porter() -> index, id or nil,
--   status() (your entity status), zone(), send(id, bytes), now(), slips (gcslips), bits, augOf(copy),
--   ids(lname) -> item ids with that name that a slip holds, nameOf(id), say(text), err(text), listen(bool),
--   packExclude() -> item names Pack never stores (settings.PackExclude; nil: none), bagName(bag).
-- orders(): M.Orders of the loaded job file (read when a run starts).
function M.New(g, orders)
    local r = {}
    local run = nil -- { label, steps = { 'unpack' | 'fill' | 'pack' }, step, st, ... }
    local lastMenu = nil -- the last moogle menu answered: { npcId, npcIndex, menuId } (r.Reset backs out of it)
    local function leave_menu(m) -- only while in an event, by that same moogle (not some other NPC's menu)
        local npc = g.porter()
        if (m ~= nil) and (g.status() == 4) and (npc ~= nil) and (npc.index == m.npcIndex) then
            g.send(0x5B, M.MenuPacket(m.npcId, m.npcIndex, M.LEAVE, 0, g.zone(), m.menuId))
            return true
        end
        return false
    end

    local function stop(why, bad)
        if run == nil then return end
        local label = run.label
        leave_menu(lastMenu) -- never leave you stuck in the moogle's (blocked, unseen) menu
        run = nil
        g.listen(false)
        if why ~= nil then
            if bad then g.err(label .. ': ' .. why) else g.say(label .. ': ' .. why) end
        end
    end
    local function owned_anywhere(items, id)
        for _, c in ipairs(items) do if c.id == id then return true end end
        return false
    end

    -- Copies each order keeps: the best ones first (already in an equip bag), never one copy for two orders.
    local function claim(items, list)
        local used, plan = {}, {}
        for _, o in ipairs(list) do
            local have, extra = {}, {}
            for _, c in ipairs(items) do
                if (not used[c]) and c.gear and (not NEVER[c.lname]) and M.Fits(o, c, g.augOf) then
                    local eq = false
                    for _, b in ipairs(M.EQUIP_BAGS) do if c.bag == b then eq = true end end
                    if eq then have[#have + 1] = c else extra[#extra + 1] = c end
                end
            end
            local n = 0
            for _, c in ipairs(have) do
                if (o.qty ~= -1) and (n >= o.qty) then break end
                used[c], n = true, n + c.count
            end
            for _, c in ipairs(extra) do
                if (o.qty ~= -1) and (n >= o.qty) then break end
                if g.available(c.bag) and M.Movable(c) then
                    used[c], n = true, n + c.count
                    plan[#plan + 1] = c
                end
            end
        end
        return used, plan
    end
    local function names(list)
        local t = {}
        for _, o in ipairs(list) do t[o.name] = true end
        return t
    end

    -- == Fill: this job's gear into the Wardrobes ==
    local function fill_plan()
        local items, list = g.scan(), run.orders
        local used, fetch = claim(items, list)
        local free = {}
        for _, b in ipairs(M.ALL_BAGS) do free[b] = g.available(b) and g.free(b) or 0 end
        local moves = {} -- { copy, to }, in order
        -- listed gear in Inventory goes to a Wardrobe (keeps Inventory free), then gear from the other bags
        local want = {}
        for _, c in ipairs(items) do if used[c] and (c.bag == 0) and M.Movable(c) then want[#want + 1] = c end end
        for _, c in ipairs(fetch) do want[#want + 1] = c end
        local need = 0 -- pieces that need a gear bag's room (gear in Inventory, when Inventory is a gear bag, can stay)
        for _, c in ipairs(want) do if (c.bag ~= 0) or not run.invIsGearBag then need = need + 1 end end
        local gearBags, putBags = run.gearBags, run.putBags
        local room = 0
        for _, b in ipairs(gearBags) do if b ~= 0 then room = room + free[b] end end
        -- no room: gear in the Wardrobes no order names goes out to a storage bag, as much as is needed
        -- (a move between two bags that aren't Inventory goes through it: gcmove; it needs one free Inventory slot)
        if (room < need) and (free[0] > 0) then
            local keep = names(list)
            for _, c in ipairs(items) do
                if room >= need then break end
                local inGearBag = false -- only your gear bags are made room in (never Inventory)
                for _, b in ipairs(gearBags) do if (b ~= 0) and (c.bag == b) then inGearBag = true end end
                if inGearBag and M.Movable(c) and (not keep[c.lname]) then
                    for _, b in ipairs(putBags) do
                        if free[b] > 0 then
                            moves[#moves + 1] = { c, b }
                            free[b], free[c.bag], room = free[b] - 1, free[c.bag] + 1, room + 1
                            break
                        end
                    end
                end
            end
        end
        -- supplies (not gear) into Inventory, whole stacks, until it holds the count
        for _, o in ipairs(list) do
            if o.supply then
                local have, stacks = 0, {}
                for _, c in ipairs(items) do
                    if (not c.gear) and (c.lname == o.name) and not NEVER[c.lname] then
                        if c.bag == 0 then have = have + c.count
                        elseif (c.flags == 0) and g.available(c.bag) then stacks[#stacks + 1] = c end
                    end
                end
                local had, got, name = have, 0, nil
                for _, c in ipairs(stacks) do
                    if (o.qty ~= -1) and (have >= o.qty) then break end
                    if free[0] > 0 then
                        moves[#moves + 1] = { c, 0 }
                        free[0], free[c.bag], have = free[0] - 1, free[c.bag] + 1, have + c.count
                        got, name = got + c.count, name or g.nameOf(c.id)
                    else
                        run.short = (run.short or 0) + 1
                    end
                end
                if got > 0 then -- said when the run starts: what Inventory held, so a count that looks wrong can be seen
                    run.supplies = run.supplies or {}
                    run.supplies[#run.supplies + 1] = string.format('%s %d (Inventory had %d, keeps %s)', tostring(name),
                        got, had, (o.qty == -1) and 'all' or tostring(o.qty))
                end
            end
        end
        for _, c in ipairs(want) do
            local to = nil -- the first of your gear bags with room (Inventory only if it is in them; gear in it stays
            -- there unless a bag before Inventory has room)
            for _, b in ipairs(gearBags) do
                if (to == nil) and (b == c.bag) then break end
                if (to == nil) and (free[b] > 0) then to = b end
            end
            if (to ~= nil) and (to ~= 0) and (c.bag ~= 0) and (free[0] < 1) then to = nil end -- can't route
            if to ~= nil then
                moves[#moves + 1] = { c, to }
                free[to], free[c.bag] = free[to] - 1, free[c.bag] + 1
            elseif c.bag ~= 0 then -- (gear left in Inventory is still wearable: not counted)
                run.short = (run.short or 0) + 1
            end
        end
        return moves
    end
    local function queue_moves(moves)
        -- in the order planned (room made first, then what fills it): one gcmove call per run of the same target,
        -- so nothing goes into a bag before what leaves it has gone (gcmove runs its queue in order)
        local n, batch, batchTo = 0, nil, nil
        local function flush()
            if batch ~= nil then n = n + (g.move(batch, batchTo) or 0) end
            batch, batchTo = nil, nil
        end
        for _, m in ipairs(moves) do
            local c, to = m[1], m[2]
            if to ~= batchTo then flush(); batch, batchTo = {}, to end
            batch[#batch + 1] = { bag = c.bag, index = c.index, id = c.id, name = g.nameOf(c.id), extra = c.extra }
        end
        flush()
        return n
    end

    -- GearBags / PutAwayBags into r (run or a preview): bag ids; returns the names left out of each.
    local function bag_prefs(r)
        local gearList, putList = nil, nil
        if g.bagPrefs ~= nil then gearList, putList = g.bagPrefs() end
        local bad1, bad2
        r.gearBags, bad1 = M.Bags(gearList, true, M.GEAR_BAGS)
        r.putBags, bad2 = M.Bags(putList, false, M.STORE_BAGS)
        for _, b in ipairs(r.gearBags) do if b == 0 then r.invIsGearBag = true end end
        return bad1, bad2
    end

    -- == Unpack: this job's pieces you own nowhere, off your slips ==
    local function wanted_ids(items)
        local out = {}
        for _, o in ipairs(run.orders) do
            for _, id in ipairs(g.ids(o.name)) do
                if not owned_anywhere(items, id) then out[id] = true end
            end
        end
        return out
    end
    -- Your slips: slip item id -> copy (the first reachable one).
    local function my_slips(items)
        local out = {}
        for _, c in ipairs(items) do
            if (g.slips[c.id] ~= nil) and (c.flags == 0) and g.available(c.bag) and (out[c.id] == nil) then out[c.id] = c end
        end
        return out
    end

    -- == Pack: gear this job does not use, onto your slips ==
    -- orders: this job's (run.orders); the character's PackExclude names are kept too (g.packExclude).
    local function pack_candidates(items, orders)
        local keep, mine, bySlip = names(orders), my_slips(items), {}
        for _, n in ipairs((g.packExclude ~= nil) and g.packExclude() or {}) do
            if type(n) == 'string' then keep[string.lower(n)] = true end
        end
        for _, c in ipairs(items) do
            if M.Movable(c) and (c.count == 1) and (c.stack == 1) and (not keep[c.lname]) and g.available(c.bag) then
                local sid, bitN = M.SlipOf(g.slips, c.id)
                local slip = (sid ~= nil) and mine[sid] or nil
                if (slip ~= nil) and (not M.Bit(slip.extra or '', 1, bitN)) and M.CanSlip(sid, c.extra, g.bits) then
                    local t = bySlip[sid]
                    if t == nil then t = { slip = slip, items = {}, ids = {} }; bySlip[sid] = t end
                    if not t.ids[c.id] then t.ids[c.id] = true; t.items[#t.items + 1] = c end -- one copy of an id
                end
            end
        end
        return bySlip
    end

    -- == Steps ==
    local function next_step()
        run.step, run.st, run.at, run.tries, run.rounds = table.remove(run.steps, 1), 'start', g.now(), 0, 0
        if run.step == nil then
            local parts = {}
            if (run.took or 0) > 0 then parts[#parts + 1] = run.took .. ' off your slips' end
            if (run.moved or 0) > 0 then parts[#parts + 1] = 'bag moves done' end -- gcmove reports each batch
            if (run.stored or 0) > 0 then parts[#parts + 1] = run.stored .. ' stored on your slips' end
            local t = (#parts > 0) and (table.concat(parts, ', ') .. '.') or 'nothing to do.'
            local bad = {}
            if (run.short or 0) > 0 then
                bad[#bad + 1] = run.short .. ' piece(s) or stack(s) did not fit: your gear bags (GearBags) or Inventory are full'
            end
            for _, n in ipairs(run.notes or {}) do bad[#bad + 1] = n end
            if #bad > 0 then
                stop(t .. ' Not done: ' .. table.concat(bad, '; ') .. '.', true)
            else
                stop(t)
            end
        end
    end
    local function wait_moves(now)
        if g.moving() then
            if now - run.at > M.MOVE_TIMEOUT then stop('bag moves did not finish; stopped.', true) end
            return true
        end
        return false
    end
    local function in_menu() return g.status() == 4 end

    local function trade(npc, list)
        g.send(0x36, M.TradePacket(npc.id, npc.index, list))
        run.st, run.at, run.tries = 'traded', g.now(), (run.tries or 0) + 1
    end

    local function tick_fill(now)
        if run.st == 'start' then
            local moves = fill_plan()
            if run.supplies ~= nil then g.say(run.label .. ': supplies to Inventory: ' .. table.concat(run.supplies, ', ') .. '.') end
            run.supplies = nil
            run.moved = (run.moved or 0) + queue_moves(moves)
            run.st, run.at = 'moving', now
        elseif run.st == 'moving' then
            if not wait_moves(now) then next_step() end
        end
    end

    local function tick_unpack(now)
        local npc = g.porter()
        if npc == nil then return stop('the Porter Moogle is out of reach; stopped.', true) end
        local st = run.st
        if st == 'start' then
            if (run.rounds or 0) >= M.ROUNDS then return next_step() end
            local items = g.scan()
            local want = wanted_ids(items)
            -- the slip holding most wanted pieces
            local best, bestN = nil, 0
            for sid, slip in pairs(my_slips(items)) do
                local n = 0
                for _, iid in ipairs(M.OnSlip(g.slips, sid, slip.extra or '', 1)) do if want[iid] then n = n + 1 end end
                if (n > bestN) and not (run.doneSlips or {})[sid] then best, bestN = slip, n end
            end
            if best == nil then return next_step() end
            if g.free(0) == 0 then -- full: this job's gear into the Wardrobes, then on with the slips
                -- stop only when the last fill made no room (nothing came off a slip since it). Before, 3 fills at
                -- most: with a few slots free each round takes a few pieces, so a run with many stopped half done
                -- (dev 12-18: "Inventory is full" after the Wardrobes took 2 pieces)
                if (run.refillTook ~= nil) and (run.refillTook == (run.took or 0)) then
                    return stop('Inventory is full: no room to take pieces off your slips (this job\'s gear in it '
                        .. 'could not go to a Wardrobe: your gear bags are full, or the rest isn\'t this job\'s gear).', true)
                end
                run.refillTook = run.took or 0
                table.insert(run.steps, 1, 'unpack')
                table.insert(run.steps, 1, 'fill')
                return next_step()
            end
            run.want, run.slip = want, best
            if best.bag ~= 0 then
                g.move({ { bag = best.bag, index = best.index, id = best.id, name = g.nameOf(best.id), extra = best.extra } }, 0)
                run.st, run.at = 'slipmove', now
            else
                run.st = 'trade'
            end
        elseif st == 'slipmove' then
            if not wait_moves(now) then run.st = 'trade' end
        elseif st == 'trade' then
            local slip = nil
            for _, c in ipairs(g.scan()) do if (c.bag == 0) and (c.id == run.slip.id) then slip = c end end
            if slip == nil then -- the move failed (gcmove said why): leave this slip
                run.doneSlips = run.doneSlips or {}
                run.doneSlips[run.slip.id] = true
                run.st = 'start'
                return
            end
            run.rounds, run.tries = (run.rounds or 0) + 1, 0
            run.st = 'trade_send'
            run.tradeItem = { index = slip.index, count = 1 }
        elseif st == 'trade_send' then
            if run.tries >= M.TRIES then return stop('the Porter Moogle did not answer the trade; stopped.', true) end
            trade(npc, { run.tradeItem })
            run.st = 'traded'
            run.menuWant = M.TAKE_MENU
        elseif st == 'traded' then
            if now - run.at > M.RETRY then run.st = 'trade_send' end
        elseif st == 'menu' then -- the 0x034 came (OnPacket): wait to be in the event
            if in_menu() then run.st, run.tries = 'request', 0
            elseif now - run.at > M.RETRY then run.st = 'leave' end
        elseif st == 'request' then
            local items = g.scan()
            if g.free(0) == 0 then run.full, run.st = true, 'leave'; return end
            -- one at a time (Porter's MaxPackets 1); last first, so the places of the others don't move
            for i = #run.menu, 1, -1 do
                local iid = run.menu[i]
                if run.want[iid] and not owned_anywhere(items, iid) then
                    if run.pendingId == iid then run.tries = run.tries + 1 else run.tries = 0 end
                    if run.tries >= M.TRIES then
                        run.notes = run.notes or {}
                        run.notes[#run.notes + 1] = g.nameOf(iid) .. ' did not come off ' .. g.nameOf(run.slip.id)
                        run.st = 'leave'
                        return
                    end
                    g.send(0x5B, M.MenuPacket(run.npcId, run.npcIndex, i - 1, 1, g.zone(), run.menuId))
                    run.pendingId, run.st, run.at = iid, 'requested', now
                    return
                end
            end
            run.st = 'leave'
        elseif st == 'requested' then
            local got = false
            for _, c in ipairs(g.scan()) do if c.id == run.pendingId then got = true end end
            if got then
                run.took = (run.took or 0) + 1
                for i = #run.menu, 1, -1 do if run.menu[i] == run.pendingId then table.remove(run.menu, i) end end
                run.pendingId, run.st = nil, 'request'
            elseif now - run.at > M.RETRY then
                run.st = 'request'
            end
        elseif st == 'leave' then
            run.tries = 0
            run.st = 'leave_send'
        elseif st == 'leave_send' then
            if run.tries >= M.TRIES then return stop('could not leave the Porter Moogle\'s menu; stopped.', true) end
            g.send(0x5B, M.MenuPacket(run.npcId, run.npcIndex, M.LEAVE, 0, g.zone(), run.menuId))
            run.st, run.at, run.tries = 'leaving', now, run.tries + 1
        elseif st == 'leaving' then
            if not in_menu() then
                if not run.full then -- left with Inventory full: this slip still has pieces to take off
                    run.doneSlips = run.doneSlips or {}
                    run.doneSlips[run.slip.id] = true
                end
                run.full, run.st = nil, 'start'
            elseif now - run.at > M.RETRY then
                run.st = 'leave_send'
            end
        end
    end

    local function tick_pack(now)
        local npc = g.porter()
        if npc == nil then return stop('the Porter Moogle is out of reach; stopped.', true) end
        local st = run.st
        if st == 'start' then
            if (run.rounds or 0) >= M.ROUNDS then return next_step() end
            local best, bestN = nil, 0
            for sid, t in pairs(pack_candidates(g.scan(), run.orders)) do
                if (#t.items > bestN) and not (run.noProgress or {})[sid] then best, bestN = t, #t.items end
            end
            if best == nil then return next_step() end
            -- the slip and up to 7 of its pieces into Inventory, as far as there is room
            local room = g.free(0)
            local moves, inInv = {}, 0
            if best.slip.bag ~= 0 then
                if room < 2 then return stop('Inventory is full: no room to store on your slips.', true) end
                moves[#moves + 1] = { best.slip, 0 }
                room = room - 1
            end
            for _, c in ipairs(best.items) do
                if inInv >= 7 then break end
                if c.bag == 0 then
                    inInv = inInv + 1
                elseif room > 0 then
                    moves[#moves + 1] = { c, 0 }
                    room, inInv = room - 1, inInv + 1
                end
            end
            if inInv == 0 then return stop('Inventory is full: no room to store on your slips.', true) end
            run.sid, run.before = best.slip.id, bestN
            queue_moves(moves)
            run.st, run.at = 'moving', now
        elseif st == 'moving' then
            if not wait_moves(now) then run.st = 'trade' end
        elseif st == 'trade' then
            local t = pack_candidates(g.scan(), run.orders)[run.sid]
            if (t == nil) or (t.slip.bag ~= 0) then -- nothing left for it, or the slip didn't reach Inventory
                run.noProgress = run.noProgress or {}
                run.noProgress[run.sid] = true
                run.st = 'start'
                return
            end
            local list = { { index = t.slip.index, count = 1 } }
            for _, c in ipairs(t.items) do
                if #list >= 8 then break end
                if c.bag == 0 then list[#list + 1] = { index = c.index, count = 1 } end
            end
            if #list < 2 then
                run.noProgress = run.noProgress or {}
                run.noProgress[run.sid] = true
                run.st = 'start'
                return
            end
            run.tradeList, run.tries, run.rounds = list, 0, (run.rounds or 0) + 1
            run.st = 'trade_send'
        elseif st == 'trade_send' then
            if run.tries >= M.TRIES then return stop('the Porter Moogle did not answer the trade; stopped.', true) end
            trade(npc, run.tradeList)
            run.menuWant = M.STORE_MENU
        elseif st == 'traded' then
            if now - run.at > M.RETRY then run.st = 'trade_send' end
        elseif st == 'menu' then
            if in_menu() then run.st, run.tries = 'store_send', 0
            elseif now - run.at > M.RETRY then run.st = 'store_send' end
        elseif st == 'store_send' then
            if run.tries >= M.TRIES then return stop('could not finish storing on the slip; stopped.', true) end
            g.send(0x5B, M.MenuPacket(run.npcId, run.npcIndex, 0, 0, g.zone(), run.menuId))
            run.st, run.at, run.tries = 'storing', now, run.tries + 1
        elseif st == 'storing' then
            if not in_menu() then
                local t = pack_candidates(g.scan(), run.orders)[run.sid]
                local left = (t ~= nil) and #t.items or 0
                run.stored = (run.stored or 0) + math.max(0, run.before - left)
                if left >= run.before then -- the moogle took nothing: don't trade this slip again
                    run.notes = run.notes or {}
                    run.notes[#run.notes + 1] = 'the moogle stored nothing on ' .. g.nameOf(run.sid)
                    run.noProgress = run.noProgress or {}
                    run.noProgress[run.sid] = true
                end
                run.st = 'start'
            elseif now - run.at > M.RETRY then
                run.st = 'store_send'
            end
        end
    end

    function r.Busy() return run ~= nil end
    function r.Cancel() stop('stopped.', true) end
    -- The escape (/meeb swap stop): end the run, drop queued bag moves, and back out of the moogle's menu if you are
    -- still in it. Works with no run going too. Returns what it did.
    function r.Reset()
        local did = {}
        if run ~= nil then
            stop() -- leaves the menu itself
            did[#did + 1] = 'run stopped'
        elseif leave_menu(lastMenu) then
            did[#did + 1] = 'left the moogle\'s menu'
        end
        if (g.cancelMoves ~= nil) and g.moving() then g.cancelMoves(); did[#did + 1] = 'bag moves dropped' end
        g.listen(false)
        return did
    end
    -- What /meeb swap would do now, in a run's order, moving and trading nothing. Each part: { { name, items = { names } } },
    -- sorted by name. pack: by slip; unpack: by slip; fill: by the bag each piece goes to. short: pieces fill finds no
    -- room for. Only slips you carry in a bag you can open here count, as in a run. Fill is planned on your bags as
    -- they are now: pieces unpack would take off a slip are not in it yet.
    function r.Preview()
        if run ~= nil then return nil, run.label .. ' is running' end
        local function group(map)
            local out = {}
            for k, list in pairs(map) do
                table.sort(list)
                out[#out + 1] = { name = k, items = list }
            end
            table.sort(out, function(a, b) return a.name < b.name end)
            return out
        end
        local res = {}
        run = { label = 'Preview', steps = {}, orders = orders() } -- fill_plan and wanted_ids read run
        local ok, err = pcall(function()
            bag_prefs(run)
            local items = g.scan()
            local packed = {}
            for sid, t in pairs(pack_candidates(items, run.orders)) do
                local list = {}
                for _, c in ipairs(t.items) do list[#list + 1] = g.nameOf(c.id) end
                packed[g.nameOf(sid)] = list
            end
            res.pack = group(packed)
            local want, taken = wanted_ids(items), {}
            for sid, slip in pairs(my_slips(items)) do
                for _, iid in ipairs(M.OnSlip(g.slips, sid, slip.extra or '', 1)) do
                    if want[iid] then
                        local k = g.nameOf(sid)
                        taken[k] = taken[k] or {}
                        table.insert(taken[k], g.nameOf(iid))
                    end
                end
            end
            res.unpack = group(taken)
            local filled = {}
            for _, m in ipairs(fill_plan()) do
                local k = (g.bagName ~= nil) and g.bagName(m[2]) or tostring(m[2])
                filled[k] = filled[k] or {}
                table.insert(filled[k], g.nameOf(m[1].id))
            end
            res.fill, res.short = group(filled), run.short or 0
        end)
        run = nil
        if not ok then return nil, tostring(err) end
        return res
    end
    -- steps: list of 'unpack', 'fill', 'pack'
    function r.Start(label, steps)
        if run ~= nil then g.err(run.label .. ' is still running.'); return false end
        run = { label = label, steps = steps, orders = orders() }
        local bad1, bad2 = bag_prefs(run)
        if #bad1 > 0 then g.err(label .. ': GearBags takes Inventory and Wardrobe 1-8 only; left out: '
            .. table.concat(bad1, ', ') .. '.') end
        if #bad2 > 0 then g.err(label .. ': PutAwayBags takes Satchel, Sack, Case, Safe, Safe 2, Locker, Storage only; '
            .. 'left out: ' .. table.concat(bad2, ', ') .. '.') end
        if g.free(0) == 0 then -- said at once; the run goes on (Get gear can free some by moving gear to the Wardrobes)
            g.err(label .. ': Inventory is full. Gear moves between other bags and anything off or onto a slip need '
                .. 'a free Inventory slot.')
        end
        g.listen(true)
        next_step()
        return true
    end
    function r.Tick()
        if run == nil then return end
        local now = g.now()
        if run.step == 'fill' then tick_fill(now)
        elseif run.step == 'unpack' then tick_unpack(now)
        elseif run.step == 'pack' then tick_pack(now) end
    end
    -- Incoming 0x034 / 0x05C. Returns true to block the packet (the moogle's menu, while we answer it).
    function r.OnPacket(id, data)
        if (run == nil) or ((run.step ~= 'unpack') and (run.step ~= 'pack')) then return false end
        if id == 0x34 then
            if run.st ~= 'traded' then return false end
            local npc = g.porter()
            local index = struct_u16(data, 0x28)
            if (npc == nil) or (index ~= npc.index) then return false end
            local menu = struct_u16(data, 0x2C)
            local expect = (run.menuWant or {})[g.zone()]
            if menu ~= expect then -- not ours: the menu shows as usual, and nothing is answered for it
                lastMenu = nil
                stop(string.format('the Porter Moogle\'s menu is %d, not %s; stopped.', menu, tostring(expect)), true)
                return false
            end
            run.menuId, run.npcIndex, run.npcId = menu, index, struct_u32(data, 0x04)
            lastMenu = { npcId = run.npcId, npcIndex = index, menuId = menu }
            if run.step == 'unpack' then
                local sid = M.SLIP_IDS[(string.byte(data, 0x24 + 1) or 0) + 1]
                run.menu = (sid ~= nil) and M.OnSlip(g.slips, sid, data, 0x08 + 1) or {}
            end
            run.st, run.at = 'menu', g.now()
            return true
        elseif (id == 0x5C) and (run.step == 'unpack') and ((run.st == 'request') or (run.st == 'requested')) then
            local sid = struct_u16(data, 0x1C)
            if g.slips[sid] ~= nil then run.menu = M.OnSlip(g.slips, sid, data, 0x04 + 1) end
        end
        return false
    end
    return r
end

-- == The game's side ==
-- Within Porter's reach of a Porter Moogle (Porter data.lua GetPorterIndex): its entity index and server id, or nil.
function M.Porter()
    local ent = AshitaCore:GetMemoryManager():GetEntity()
    for i = 1, 0x400 do
        if (ent:GetRawEntity(i) ~= nil) and (ent:GetName(i) == 'Porter Moogle') and (ent:GetDistance(i) < 35) then
            return { index = i, id = ent:GetServerId(i) }
        end
    end
    return nil
end
function M.PorterNear() return M.Porter() ~= nil end

-- engine: gcinclude (Say, Err, StackOf...); gcmove, slips, augmentInfo: the modules.
function M.Game(engine, gcmove, slips, augmentInfo, listen)
    local res = AshitaCore:GetResourceManager()
    local nameIds = nil -- lowercase name -> ids a slip holds (Porter integration.lua CreateItemList)
    local g = { slips = slips, bits = ashita.bits.unpack_be, listen = listen, now = os.clock,
        say = engine.Say, err = engine.Err, available = gcmove.Available, free = gcmove.Free,
        bagPrefs = function() local st = engine.settings or {}; return st.GearBags, st.PutAwayBags end,
        packExclude = function() local st = engine.settings or {}; return st.PackExclude end,
        bagName = function(b) return gcmove.BAG_NAMES[b] or tostring(b) end,
        move = gcmove.Move, moving = gcmove.Busy, cancelMoves = gcmove.Cancel, porter = M.Porter }
    function g.scan()
        local inv, out = AshitaCore:GetMemoryManager():GetInventory(), {}
        for _, bag in ipairs(M.ALL_BAGS) do
            for i = 1, (gData.GetContainerMax(bag) or 0) do
                local it = inv:GetContainerItem(bag, i)
                if (it ~= nil) and (it.Id ~= 0) and (it.Id ~= 65535) and ((it.Count or 0) > 0) then
                    local r = res:GetItemById(it.Id)
                    local name = (r ~= nil) and (r.Name ~= nil) and r.Name[1] or nil
                    out[#out + 1] = { bag = bag, index = i, id = it.Id, count = it.Count, flags = it.Flags,
                        extra = it.Extra, lname = (name ~= nil) and string.lower(name) or '',
                        gear = (r ~= nil) and ((r.Slots or 0) > 0) or false,
                        stack = (r ~= nil) and (r.StackSize or 1) or 1, raw = it }
                end
            end
        end
        return out
    end
    function g.augOf(c)
        if c.aug == nil then
            local a = (augmentInfo ~= nil) and augmentInfo.Read(c.raw, gData.GetAugment) or nil
            c.aug = (a ~= nil) and { path = a.path, rank = a.rank, augs = a.augs } or false
        end
        return c.aug or nil
    end
    function g.ids(lname)
        if nameIds == nil then
            nameIds = {}
            for _, sid in ipairs(M.SLIP_IDS) do
                for _, iid in ipairs(slips[sid] or {}) do
                    local r = (iid ~= 0) and res:GetItemById(iid) or nil
                    if (r ~= nil) and (r.Name ~= nil) and (r.Name[1] ~= nil) and ((r.StackSize or 1) == 1) then
                        local k = string.lower(r.Name[1])
                        nameIds[k] = nameIds[k] or {}
                        table.insert(nameIds[k], iid)
                    end
                end
            end
        end
        return nameIds[lname] or {}
    end
    function g.nameOf(id)
        local r = res:GetItemById(id)
        return ((r ~= nil) and (r.Name ~= nil) and r.Name[1]) or tostring(id)
    end
    function g.status()
        local mm = AshitaCore:GetMemoryManager()
        return mm:GetEntity():GetStatus(mm:GetParty():GetMemberTargetIndex(0))
    end
    function g.zone() return AshitaCore:GetMemoryManager():GetParty():GetMemberZone(0) end
    function g.send(id, bytes) AshitaCore:GetPacketManager():AddOutgoingPacket(id, bytes) end
    return g
end

-- Events registered on first use, idle until Uninstall (gcinclude's unload), as gcmove's pump does.
local registered = false
function M.Install(engine, gcmove, slips, augmentInfo, orders)
    local runner
    local function listen(on)
        if (not on) or registered then return end
        registered = true
        ashita.events.register('d3d_present', 'gcmoogle_tick', function()
            local ok, e = xpcall(runner.Tick, debug.traceback)
            if not ok then -- a fault every frame would spam: stop, say it once
                runner.Cancel()
                engine.Crash('Get gear / Pack stopped', e)
            end
        end)
        ashita.events.register('packet_in', 'gcmoogle_in', function(e)
            if (e.id ~= 0x34) and (e.id ~= 0x5C) then return end
            local ok, block = pcall(runner.OnPacket, e.id, e.data)
            if ok and block then e.blocked = true end
        end)
    end
    runner = M.New(M.Game(engine, gcmove, slips, augmentInfo, listen), orders)
    return runner
end
function M.Uninstall()
    if not registered then return end
    registered = false
    ashita.events.unregister('d3d_present', 'gcmoogle_tick')
    ashita.events.unregister('packet_in', 'gcmoogle_in')
end

return M
