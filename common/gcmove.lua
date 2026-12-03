-- Moving gear between bags, one leg at a time, each confirmed before the next goes.
--
-- How a leg goes (outgoing 0x029, atom0s XiPackets GP_CLI_COMMAND_ITEM_MOVE: ItemNum u32 @4, Category1 @8,
-- Category2 @9, ItemIndex1 @10, ItemIndex2 @11; 82 = 0x52 when moving to another container):
--   - Bellhop (Thorny's plugin) when it is loaded and the item's id is the only one of it in the bag it leaves:
--     /bh get <id> <n> <bag> (bag to Inventory) or /bh put <id> <n> <bag> (Inventory to bag). Bellhop names items by
--     id, never by slot, so it is only asked when it can't pick the wrong copy.
--   - else the packet itself, for that exact slot: two augmented copies of one item move the one asked for.
-- A move between two bags that aren't Inventory goes through Inventory (Bellhop only moves to or from Inventory).
-- Paced: one leg in flight, then MOVE_GAP before the next (a burst of item moves reads as a flood to the server).
-- Dropping (M.Drop) goes through the same queue: outgoing 0x028 (atom0s XiPackets GP_CLI_COMMAND_ITEM_DUMP: ItemNum
-- u32 @4, Category @8, ItemIndex @9; 12 bytes), from Inventory only, as the game's own menu, each confirmed (Inventory
-- holds less of it) before the next.
-- Bags you can reach from here: LuAshitacast's gData.GetContainerAvailable (Mog House / Nomad Moogle for Safe,
-- Storage, Locker, Safe 2; account flags for Satchel and Wardrobes 3-8).
local M = {}

M.BAG_NAMES = { [0] = 'Inventory', 'Safe', 'Storage', 'Temporary', 'Locker', 'Satchel', 'Sack', 'Case', 'Wardrobe',
    'Safe 2', 'Wardrobe 2', 'Wardrobe 3', 'Wardrobe 4', 'Wardrobe 5', 'Wardrobe 6', 'Wardrobe 7', 'Wardrobe 8' }
-- Bellhop's container names (its main.cpp ContainerNames), by bag id
local BH_NAMES = { [0] = 'inventory', 'safe', 'storage', 'temporary', 'locker', 'satchel', 'sack', 'case', 'wardrobe',
    'safe2', 'wardrobe2', 'wardrobe3', 'wardrobe4', 'wardrobe5', 'wardrobe6', 'wardrobe7', 'wardrobe8' }
M.WARDROBES = { 8, 10, 11, 12, 13, 14, 15, 16 }
M.STORE_BAGS = { 5, 6, 7, 1, 9, 4, 2 } -- Satchel, Sack, Case, Safe, Safe 2, Locker, Storage: where unused gear goes
M.TO_BAGS = { 5, 6, 7, 1, 9, 4, 2, 0, 8, 10, 11, 12, 13, 14, 15, 16 } -- every bag a piece can go to: those, then
-- Inventory and the Wardrobes (not Temporary); the ones in reach here are offered (M.Available)

local MOVE_GAP = 0.25 -- s between legs
local LEG_WAIT = 6 -- s for a sent leg to land before it counts as refused
local OFF_WAIT = 4 -- s for a piece taken off to leave its slot
-- Flags the game sets on an item that can't move (Bellhop skips the same): equipped, in your bazaar, equipped LS
-- (Windower packets/fields.lua enum itemstat: 0x05 Equipped, 0x13 Active linkshell, 0x19 Bazaaring)
local STUCK = { [5] = 'equipped', [19] = 'an equipped linkshell', [25] = 'in your bazaar' }
M.STUCK = STUCK

local inc = nil -- gcinclude: Say / Err and the slot locks (M.SetEngine)
local legs, active, nextAt, report = {}, nil, 0, nil
local registered = false -- the d3d_present pump
local homes = {} -- slot kept empty -> { id, name, extra, bag }: the piece taken off there and the bag it came from
local releaseAfter = false -- unlock the kept slots once the put-back moves are done
M.OnChange = nil -- fn(): the bags changed (the editor rescans)
M.OnReport = nil -- fn(text, bad): how a run of moves went (the companion link)

function M.SetEngine(include) inc = include end

local function inventory() return AshitaCore:GetMemoryManager():GetInventory() end
local function say(t) if inc ~= nil then inc.Say(t) else print('[GoomSwap] ' .. t) end end
local function err(t) if inc ~= nil then inc.Err(t) else print('[GoomSwap] ' .. t) end end

function M.Available(bag)
    if bag == 3 then return false end
    return (gData.GetContainerAvailable(bag) == true)
end

-- Usable slots in a bag: Ashita's size (as atom0s' invmon shows it), less the gil slot for Inventory only (a full
-- Inventory reads 81; other bags read their slots: a full Wardrobe reads 80, seen in game). Not gData.GetContainerMax
-- for Inventory: it clamps to 80, so a 79-slot Inventory read as 80 (one free slot too many).
function M.Size(bag)
    local n = (inventory():GetContainerCountMax(bag) or 0) - ((bag == 0) and 1 or 0)
    if (n < 0) then return 0 end
    return (n > 80) and 80 or n
end

function M.Free(bag)
    local used, size = 0, M.Size(bag)
    local inv = inventory()
    for i = 1, size do
        local it = inv:GetContainerItem(bag, i)
        if (it ~= nil) and (it.Id ~= 0) and (it.Id ~= 65535) and ((it.Count or 0) > 0) then used = used + 1 end
    end
    return math.max(0, size - used)
end

-- The copy at bag/index if it is still the one (same id and extra data), else where that copy is now in bag, or nil.
local function find(bag, index, id, extra)
    local inv = inventory()
    local it = (index ~= nil) and inv:GetContainerItem(bag, index) or nil
    if (it ~= nil) and (it.Id == id) and ((extra == nil) or (it.Extra == extra)) and ((it.Count or 0) > 0) then
        return it, index
    end
    for i = 1, (gData.GetContainerMax(bag) or 0) do
        it = inv:GetContainerItem(bag, i)
        if (it ~= nil) and (it.Id == id) and ((extra == nil) or (it.Extra == extra)) and ((it.Count or 0) > 0) then
            return it, i
        end
    end
    return nil
end

-- How many of this copy (same id and extra data) a bag holds.
local function count_of(bag, id, extra)
    local n, inv = 0, inventory()
    for i = 1, (gData.GetContainerMax(bag) or 0) do
        local it = inv:GetContainerItem(bag, i)
        if (it ~= nil) and (it.Id == id) and ((extra == nil) or (it.Extra == extra)) then n = n + (it.Count or 0) end
    end
    return n
end

local function copies_in(bag, id)
    local n, inv = 0, inventory()
    for i = 1, (gData.GetContainerMax(bag) or 0) do
        local it = inv:GetContainerItem(bag, i)
        if (it ~= nil) and (it.Id == id) and ((it.Count or 0) > 0) then n = n + 1 end
    end
    return n
end

local function bellhop_loaded()
    local pm = AshitaCore:GetPluginManager()
    return (pm ~= nil) and ((pm:Get('Bellhop') ~= nil) or (pm:Get('bellhop') ~= nil))
end

-- The packet: 12 bytes, header id 0x029 with size 3 (dwords) in its top 7 bits, sync 0.
local function send_packet(from, to, index, count)
    local p = { 0x29, 0x06, 0x00, 0x00,
        count % 256, math.floor(count / 256) % 256, math.floor(count / 65536) % 256, math.floor(count / 16777216) % 256,
        from, to, index, 0x52 }
    AshitaCore:GetPacketManager():AddOutgoingPacket(0x29, p)
end

-- The drop packet: 12 bytes, header id 0x028 with size 3 (dwords) in its top 7 bits, sync 0; Category 0 (Inventory).
local function send_drop(index, count)
    local p = { 0x28, 0x06, 0x00, 0x00,
        count % 256, math.floor(count / 256) % 256, math.floor(count / 65536) % 256, math.floor(count / 16777216) % 256,
        0, index, 0x00, 0x00 }
    AshitaCore:GetPacketManager():AddOutgoingPacket(0x28, p)
end

local function send(leg, it, index)
    local count = leg.count or it.Count or 1
    if bellhop_loaded() and (copies_in(leg.from, it.Id) == 1) then
        local cmd = (leg.to == 0) and string.format('/bh get %d %d %s', it.Id, count, BH_NAMES[leg.from])
            or string.format('/bh put %d %d %s', it.Id, count, BH_NAMES[leg.to])
        AshitaCore:GetChatManager():QueueCommand(-1, cmd)
    else
        send_packet(leg.from, leg.to, index, count)
    end
end

-- The equip slot (LAC's 1-16) wearing bag/index, or nil.
local function worn_slot(bag, index)
    local inv = inventory()
    for s = 0, 15 do
        local e = inv:GetEquippedItem(s)
        if (e ~= nil) and ((e.Index or 0) ~= 0) and (bit.band(e.Index, 0xFF) == index)
            and (math.floor(bit.band(e.Index, 0xFF00) / 256) == bag) then
            return s + 1
        end
    end
    return nil
end

local function slot_name(s) return (inc ~= nil) and inc.SlotName(s) or tostring(s) end

-- Take a worn piece off and keep its slot empty (lock owner 'move') until M.Release. False: someone else holds it.
local function take_off(slot, leg)
    if inc == nil then return false, 'GoomSwap is not loaded' end
    local owners = inc.LockedSlots[slot] or {}
    for o in pairs(owners) do
        if o ~= 'move' then
            return false, slot_name(slot) .. ' is locked (' .. tostring(inc.LockOwnerFix(o, slot)) .. ' first)'
        end
    end
    if inc.HeldSlots[slot] ~= nil then return false, slot_name(slot) .. ' is held for your TP' end
    -- LuAshitacast skips a disabled slot even for a force equip and 'remove' (equip.lua CheckEquipTable,
    -- PrepareEquip): free it, take the piece off, then lock it
    gState.Disabled[slot] = false
    gFunc.ForceEquipSet({ [slot_name(slot)] = 'remove' })
    inc.LockSlots({ slot }, 'move')
    homes[slot] = { id = leg.id, name = leg.name, extra = leg.extra, bag = leg.from } -- Release puts it back
    return true
end

-- The slots kept empty for moves, by name.
function M.Kept()
    local out = {}
    for slot, owners in pairs((inc ~= nil) and inc.LockedSlots or {}) do
        if owners.move then out[#out + 1] = slot_name(slot) end
    end
    table.sort(out)
    return out
end

local function unlock_kept()
    releaseAfter = false
    homes = {}
    local freed = inc.UnlockSlots(nil, 'move')
    if #freed > 0 then say('Moves: ' .. #freed .. ' slot' .. ((#freed == 1) and '' or 's') .. ' swap again.') end
end

-- Put each piece taken off for a move back in the bag it came from (found in Inventory by its data, or, augmented
-- since, as the only copy of its id there), then let the kept slots swap again. Left where it is when it isn't in
-- Inventory (moved by hand) or two copies could be it.
function M.Release()
    if inc == nil then return end
    local back, unsure = {}, {}
    for _, h in pairs(homes) do
        if h.bag ~= 0 then
            local it, index = find(0, nil, h.id, h.extra)
            if (it == nil) and (copies_in(0, h.id) == 1) then it, index = find(0, nil, h.id, nil) end
            if it ~= nil then
                back[h.bag] = back[h.bag] or {}
                table.insert(back[h.bag], { bag = 0, index = index, id = h.id, name = h.name, extra = it.Extra })
            elseif copies_in(0, h.id) > 1 then
                unsure[#unsure + 1] = h.name
            end
        end
    end
    if #unsure > 0 then err('Moves: not put back, two copies in Inventory: ' .. table.concat(unsure, ', ')) end
    local queued = 0
    for bag, pieces in pairs(back) do queued = queued + (M.Move(pieces, bag)) end
    if queued > 0 then
        releaseAfter = true -- after they land: unlocked now, a set could wear one from Inventory and pin it there
        say('Moves: putting ' .. queued .. ((queued == 1) and ' piece' or ' pieces') .. ' back, then the slots swap '
            .. 'again.')
    else
        unlock_kept()
    end
end

function M.Busy() return (active ~= nil) or (#legs > 0) end
function M.Pending() return #legs + ((active ~= nil) and 1 or 0) end
function M.Cancel()
    legs, active = {}, nil
    if report ~= nil then report.cancelled = true end
end

local pump -- below
local start_pump -- below

local function finish()
    local r = report
    report = nil
    if r == nil then return end
    local parts = {}
    if r.asked > 0 then parts[#parts + 1] = 'Moved ' .. r.moved .. ' of ' .. r.asked .. ((r.asked == 1) and ' piece' or ' pieces') end
    if (r.askedDrop or 0) > 0 then
        parts[#parts + 1] = 'Dropped ' .. (r.dropped or 0) .. ' of ' .. r.askedDrop .. ((r.askedDrop == 1) and ' item' or ' items')
    end
    local t = table.concat(parts, '; ')
    if #r.failed > 0 then t = t .. '. Not done: ' .. table.concat(r.failed, '; ') end
    if r.cancelled then t = t .. ' (stopped)' end
    if (#r.failed > 0) or r.cancelled then err(t) else say(t) end
    if M.OnReport ~= nil then pcall(M.OnReport, t, (#r.failed > 0) or r.cancelled) end -- the companion app (gclink)
    if releaseAfter and (inc ~= nil) then unlock_kept() end
    if M.OnChange ~= nil then pcall(M.OnChange) end
end

local function fail(leg, why)
    if report ~= nil then report.failed[#report.failed + 1] = leg.name .. ': ' .. why end
    -- the rest of this piece's route goes with it
    local keep = {}
    for _, l in ipairs(legs) do if l.piece ~= leg.piece then keep[#keep + 1] = l end end
    legs = keep
end

pump = function()
    local now = os.clock()
    if active ~= nil then
        local leg = active
        -- landed: the target holds more of it and the source less (an identical copy may sit in either already); a
        -- drop: Inventory holds less of it
        local landed = (leg.drop ~= nil) and (count_of(0, leg.id, leg.extra) < leg.fromN)
            or ((leg.drop == nil) and (count_of(leg.to, leg.id, leg.extra) > leg.toN)
                and (count_of(leg.from, leg.id, leg.extra) < leg.fromN))
        if landed then
            active, nextAt = nil, now + MOVE_GAP
            if (report ~= nil) and (leg.drop ~= nil) then report.dropped = (report.dropped or 0) + 1
            elseif leg.last and (report ~= nil) then report.moved = report.moved + 1 end
        elseif now > leg.deadline then
            active, nextAt = nil, now + MOVE_GAP
            fail(leg, (leg.drop ~= nil) and 'the server did not drop it (a menu open?)'
                or 'the server did not move it (a menu open, or the bag full?)')
        end
        return
    end
    if now < nextAt then return end
    local leg = table.remove(legs, 1)
    if leg == nil then -- all done: say how it went, once
        if report ~= nil then finish() end
        return
    end
    -- checks at send time: the bags can have changed since it was queued
    local it, index = find(leg.from, leg.index, leg.id, leg.extra)
    if it == nil then fail(leg, 'no longer in ' .. M.BAG_NAMES[leg.from]); return end
    if leg.drop ~= nil then -- a drop: from Inventory, not worn or otherwise held
        if it.Flags == 5 then fail(leg, 'worn: take it off first'); return end
        if STUCK[it.Flags] ~= nil then fail(leg, STUCK[it.Flags]); return end
        leg.index, leg.extra, leg.deadline = index, leg.extra or it.Extra, now + LEG_WAIT
        leg.fromN = count_of(0, leg.id, leg.extra)
        send_drop(index, math.max(1, math.min(leg.drop, it.Count or 1)))
        active = leg
        return
    end
    if not M.Available(leg.from) then fail(leg, M.BAG_NAMES[leg.from] .. ' is out of reach here'); return end
    if not M.Available(leg.to) then fail(leg, M.BAG_NAMES[leg.to] .. ' is out of reach here'); return end
    if M.Free(leg.to) < 1 then fail(leg, M.BAG_NAMES[leg.to] .. ' is full'); return end
    if (it.Flags == 5) and not leg.takeOff then fail(leg, 'worn now'); return end
    if it.Flags == 5 then -- worn: take it off first (and keep the slot empty), then try again
        local slot = worn_slot(leg.from, index)
        if leg.offSince == nil then
            local ok, why = false, 'worn, but not found in an equip slot'
            if slot ~= nil then ok, why = take_off(slot, leg) end
            if not ok then fail(leg, why or 'worn'); return end
            leg.offSince = now
        elseif now > leg.offSince + OFF_WAIT then
            fail(leg, 'still worn'); return
        end
        table.insert(legs, 1, leg)
        nextAt = now + MOVE_GAP
        return
    end
    if STUCK[it.Flags] ~= nil then fail(leg, STUCK[it.Flags]); return end
    leg.index, leg.extra, leg.deadline = index, leg.extra or it.Extra, now + LEG_WAIT
    leg.fromN, leg.toN = count_of(leg.from, leg.id, leg.extra), count_of(leg.to, leg.id, leg.extra)
    send(leg, it, index)
    active = leg
end

-- The pump, registered once while there is work (idle when nothing is queued; gcinclude's unload unregisters it).
start_pump = function(queued)
    if (queued > 0) and not registered then
        registered = true
        ashita.events.register('d3d_present', 'gcmove_pump', function()
            local ok, e = pcall(pump)
            if not ok then -- a fault every frame would spam: stop the moves, say it once
                M.Cancel()
                err('Moves stopped: ' .. tostring(e))
                pcall(finish)
            end
        end)
    end
    if (queued == 0) and not M.Busy() then
        report = nil
    end
end

-- Queue moves. pieces: { { bag, index, id, name, extra? } } (extra: the copy's Extra, to know it again);
-- to: a bag id. Each piece goes through Inventory when neither end is Inventory. opts.takeOff: a worn piece is taken
-- off first and its slot kept empty (lock owner 'move', /gcmove release); else a worn piece isn't moved.
-- Returns how many were queued and why any were not.
function M.Move(pieces, to, opts)
    local queued, skipped = 0, {}
    report = report or { asked = 0, moved = 0, failed = {} }
    for _, p in ipairs(pieces) do
        if p.bag == to then
            skipped[#skipped + 1] = p.name .. ': already in ' .. M.BAG_NAMES[to]
        else
            local it = find(p.bag, p.index, p.id, p.extra)
            if it == nil then
                skipped[#skipped + 1] = p.name .. ': not found in ' .. tostring(M.BAG_NAMES[p.bag])
            else
                local piece = {}
                local route = ((p.bag ~= 0) and (to ~= 0)) and { { p.bag, 0 }, { 0, to } } or { { p.bag, to } }
                for i, r in ipairs(route) do
                    legs[#legs + 1] = { piece = piece, from = r[1], to = r[2], index = (i == 1) and p.index or nil,
                        id = p.id, extra = it.Extra, count = it.Count, name = p.name, last = (i == #route),
                        takeOff = (opts ~= nil) and (opts.takeOff == true) }
                end
                queued = queued + 1
            end
        end
    end
    report.asked = report.asked + queued
    start_pump(queued)
    return queued, skipped
end

-- Drop (throw away) items from Inventory, paced with the moves. pieces: { { index, id, name, extra?, count? } }
-- (count: how many of that stack; the whole stack when nil). Returns how many were queued and why any were not.
function M.Drop(pieces)
    local queued, skipped = 0, {}
    report = report or { asked = 0, moved = 0, failed = {} }
    for _, p in ipairs(pieces) do
        local it = find(0, p.index, p.id, p.extra)
        if it == nil then
            skipped[#skipped + 1] = tostring(p.name) .. ': not found in Inventory'
        elseif STUCK[it.Flags] ~= nil then
            skipped[#skipped + 1] = tostring(p.name) .. ': ' .. STUCK[it.Flags]
        else
            local n = math.max(1, math.min(tonumber(p.count) or it.Count or 1, it.Count or 1))
            legs[#legs + 1] = { piece = {}, from = 0, drop = n, index = p.index, id = p.id, extra = it.Extra,
                name = p.name, last = true }
            queued = queued + 1
        end
    end
    report.askedDrop = (report.askedDrop or 0) + queued
    start_pump(queued)
    return queued, skipped
end

-- Where gear for a set goes: the first reachable Wardrobe with room (keeps Inventory free), else Inventory.
function M.EquipTarget(need)
    for _, b in ipairs(M.WARDROBES) do
        if M.Available(b) and (M.Free(b) >= (need or 1)) then return b end
    end
    if M.Free(0) >= (need or 1) then return 0 end
    return nil
end

return M
