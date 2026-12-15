-- The game as MeebSwap's editor sees it, in the app: Ashita (AshitaCore, ashita.*), LuaAshitacast (gData, gFunc,
-- gState, gProfile, gSettings) and MeebSwap's own globals (gcinclude, gcdisplay, gcmove, GcRecords, GcWornBy),
-- all read from the active character's snapshot (W), which the game sends over the link (common\gclink.lua).
-- What the editor asks the game to do (chat commands, bag moves, Get gear) goes back over the link.
local fs = require('shim.fs')

local E = {}
E.W = nil -- the active character: { hello, player, bags, equipment, modes, records, wornBy, engine, moves, plugins }
E.DB = nil -- items, abilities, spells, strings (the game's resources, from its cache file)
E.Send = function(_) end -- fn(message): to the active character's game
E.Note = function(_, _) end -- fn(text, bad): the app's own message line
E.OnReload = nil -- fn(): the editor asked the game to reload its job file (Save)
E.Root = nil -- the luashitacast folder the editor's files load from (from the game, or a test's)

local EMPTY = { Id = 0, Count = 0, Flags = 0, Extra = '', Index = 0 }

-- == Ashita's T{} ==
local TT = {}
for k, v in pairs(table) do TT[k] = v end
function TT.contains(t, v)
    for _, x in pairs(t) do if x == v then return true end end
    return false
end
function TT.append(t, v) t[#t + 1] = v; return t end
function TT.each(t, fn) for k, v in pairs(t) do fn(v, k) end return t end
local TMETA = { __index = TT }
function T(t) return setmetatable(t or {}, TMETA) end
E.T = T

local function W() return E.W or {} end
local function lower(s) return string.lower(tostring(s or '')) end

-- == AshitaCore ==
local inventory = {
    GetContainerItem = function(_, c, i)
        local bag = (W().bags or {})[c]
        local it = bag and bag.items and bag.items[i]
        return it or EMPTY
    end,
    GetContainerCountMax = function(_, c)
        local bag = (W().bags or {})[c]
        return bag and bag.max or 0
    end,
    GetEquippedItem = function(_, s)
        local e = (W().equipment or {})[s + 1]
        if e == nil then return { Index = 0 } end
        return { Index = e.c * 256 + e.i }
    end,
}
local player = {
    GetMainJob = function() return (W().player or {}).main or 0 end,
    GetMainJobLevel = function() return (W().player or {}).mainLevel or 0 end,
    GetSubJob = function() return (W().player or {}).sub or 0 end,
    GetSubJobLevel = function() return (W().player or {}).subLevel or 0 end,
    GetJobLevel = function(_, job) return ((W().player or {}).levels or {})[job] or 0 end,
    HasAbility = function(_, id) return (((W().player or {}).abilities or {})[id]) == true end,
    HasSpell = function(_, index) return (((W().player or {}).spells or {})[index]) == true end,
}
local memory = {
    GetInventory = function() return inventory end,
    GetPlayer = function() return player end,
    GetParty = function()
        return { GetMemberTP = function() return 0 end, GetMemberName = function() return (W().hello or {}).char end }
    end,
}
local resources = {
    GetItemById = function(_, id) return (E.DB and E.DB.items[id]) or nil end,
    GetItemByName = function(_, name)
        if E.DB == nil then return nil end
        local id = E.DB.itemByName[lower(name)]
        return id and E.DB.items[id] or nil
    end,
    GetAbilityById = function(_, id) return (E.DB and E.DB.abilities[id]) or nil end,
    GetAbilityByName = function(_, name)
        if E.DB == nil then return nil end
        local id = E.DB.abilityByName[lower(name)]
        return id and E.DB.abilities[id] or nil
    end,
    GetSpellById = function(_, id) return (E.DB and E.DB.spells[id]) or nil end,
    GetSpellByName = function(_, name)
        if E.DB == nil then return nil end
        local id = E.DB.spellByName[lower(name)]
        return id and E.DB.spells[id] or nil
    end,
    GetString = function(_, tableName, id)
        local t = E.DB and E.DB.strings[tableName]
        return t and t[id] or nil
    end,
}
local chat = {
    QueueCommand = function(_, _, cmd)
        cmd = tostring(cmd)
        local profile = (W().hello or {}).profile
        if (profile ~= nil) and ((cmd == '/lac reload') or string.match(cmd, '^/lac load')) then
            -- the editor's Save: the game's MeebSwap would reopen its own editor from this marker (time, set, slot);
            -- the app reopens its editor there instead, once the game is back
            local marker = profile .. '.gcedit-reopen'
            local f = io.open((string.gsub(marker, '\\', '/')), 'r')
            local set, slot = nil, nil
            if f ~= nil then
                f:read('*l')
                set, slot = f:read('*l'), f:read('*l')
                f:close()
                os.remove((string.gsub(marker, '\\', '/')))
            end
            if E.OnReload ~= nil then E.OnReload((set ~= '') and set or nil, (slot ~= '') and slot or nil) end
        end
        E.Send({ t = 'cmd', text = cmd })
    end,
}
local visible = { GetVisible = function() return true end }
local plugins = {
    IsLoaded = function(_, name) return ((W().plugins or {})[lower(name)]) == true end,
    Get = function(_, name) return (((W().plugins or {})[lower(name)]) == true) and {} or nil end,
}
AshitaCore = {
    GetInstallPath = function() return (W().hello or {}).install or '' end,
    GetMemoryManager = function() return memory end,
    GetResourceManager = function() return resources end,
    GetChatManager = function() return chat end,
    GetGuiManager = function() return visible end,
    GetFontManager = function() return visible end,
    GetPluginManager = function() return plugins end,
    GetPacketManager = function() return { AddOutgoingPacket = function() end } end,
}

-- == LuaAshitacast ==
local SLOT_NAMES = { 'Main', 'Sub', 'Range', 'Ammo', 'Head', 'Neck', 'Ear1', 'Ear2', 'Body', 'Hands', 'Ring1',
    'Ring2', 'Back', 'Waist', 'Legs', 'Feet' }
gData = {
    GetPlayer = function()
        local p, h = W().player or {}, W().hello or {}
        local abbr = resources.GetString(nil, 'jobs.names_abbr', p.main or 0)
        return { Name = h.char, MainJob = abbr, MainJobLevel = p.mainLevel, MainJobSync = p.mainLevel,
            SubJob = resources.GetString(nil, 'jobs.names_abbr', p.sub or 0), SubJobLevel = p.subLevel,
            SubJobSync = p.subLevel, Status = p.status or 'Idle', HPP = 100, MPP = 100, TP = 0 }
    end,
    GetEquipment = function()
        local out = {}
        for s, e in pairs(W().equipment or {}) do
            local it = inventory.GetContainerItem(nil, e.c, e.i)
            if it.Id ~= 0 then
                local r = resources.GetItemById(nil, it.Id)
                out[SLOT_NAMES[s]] = { Container = e.c, Item = it, Name = r and r.Name[1] or nil, Resource = r }
            end
        end
        return out
    end,
    GetContainerMax = function(c) return inventory.GetContainerCountMax(nil, c) end,
    GetContainerAvailable = function(c)
        local b = (W().bags or {})[c]
        return (b ~= nil) and (b.reach == true)
    end,
    GetAugment = function(it) return it and it.aug or nil end, -- decoded in game, sent with the item
}
gState = setmetatable({ Disabled = {}, Encumbrance = {} }, { __index = function(_, k)
    local h = W().hello or {}
    if k == 'PlayerName' then return h.char end
    if k == 'PlayerId' then return h.id end
    return nil
end })
gProfile = setmetatable({}, { __index = function(_, k)
    if k == 'FilePath' then return (W().hello or {}).profile end
    return nil
end })
gSettings = setmetatable({}, { __index = function(_, k)
    if k == 'EquipBags' then return (W().hello or {}).equipBags end
    return nil
end })
gFunc = {
    -- LuaAshitacast's: run a file from its folder (a fresh run each call)
    LoadFile = function(rel)
        local path = E.Root .. string.gsub(rel, '\\', '/')
        local chunk, err = loadfile(path)
        if chunk == nil then error(err, 2) end
        return chunk()
    end,
    EquipSet = function() end,
    ForceEquipSet = function() end,
}

-- == ashita.* ==
local handlers = {} -- event -> name -> fn
ashita = {
    fs = fs,
    events = {
        register = function(ev, name, fn)
            handlers[ev] = handlers[ev] or {}
            handlers[ev][name] = fn
        end,
        unregister = function(ev, name)
            if handlers[ev] then handlers[ev][name] = nil end
        end,
    },
}
function E.Fire(ev, ...)
    local list = {}
    for _, fn in pairs(handlers[ev] or {}) do list[#list + 1] = fn end
    for _, fn in ipairs(list) do fn(...) end
end
package.preload['d3d8'] = function()
    return { get_device = function() return nil end, gc_safe_release = function(x) return x end }
end

-- == MeebSwap's globals ==
local function family(name) -- gcinclude.Family
    local base = string.match(name, '^(.-):') or name
    return (string.gsub(base, ' [IVX]+$', ''))
end

-- gcinclude, as the editor uses it (gearEngine): one object per character, which the editor keeps; the game's data
-- (every plain field of gcinclude: settings, DefaultSettings, sets, lists, Rules...) replaced in it, in place, as
-- it arrives; what the engine answers about now (dual wield...) from the game; what it would do in game sent back.
local function check_config(values) -- gcruntime's config.Check: what /meeb edit's settings writes must pass
    if type(values) ~= 'table' then return nil, 'must return a table' end
    if values.settings ~= nil and type(values.settings) ~= 'table' then return nil, 'settings must be a table' end
    if values.sets ~= nil and type(values.sets) ~= 'table' then return nil, 'sets must be a table' end
    local personal = values.settings or {}
    for _, name in ipairs({ 'HUDOwners', 'Keybinds' }) do
        if personal[name] ~= nil and personal[name] ~= false and type(personal[name]) ~= 'table' then
            return nil, name .. ' must be a table or false'
        end
    end
    for _, owner in ipairs(personal.HUDOwners or {}) do
        if type(owner) ~= 'string' then return nil, 'HUDOwners must contain character names' end
    end
    for name, set in pairs(values.sets or {}) do
        if type(set) ~= 'table' then return nil, 'set ' .. tostring(name) .. ' must be a table' end
    end
    return true
end

function E.NewEngine(char) -- char: the link's record of that character (its world, and send)
    local eng = { _now = {} }
    local FN = {
        Say = function(t) E.Note(t, false) end,
        Err = function(t) E.Note(t, true) end,
        Family = family,
        CanDualWield = function() return eng._now.CanDualWield == true end,
        DualWielding = function() return eng._now.DualWielding == true end,
        MainHands = function() return eng._now.MainHands end,
        UnchangedExample = function() return eng._now.UnchangedExample end,
        JobName = function(id) return resources.GetString(nil, 'jobs.names_abbr', id) end,
        PackerReady = function() return true end, -- Get gear / Pack are MeebSwap's own (gcmoogle.lua): nothing to load
        GetGear = function() return E.Send({ t = 'getgear' }) end,
        Pack = function() return E.Send({ t = 'pack' }) end, -- the game's gcinclude.Pack (by a porter moogle)
        -- again: rebuilt; the game first reads the Packer lists of char.lua and meebswap-shared.lua again (one may be new)
        FillPacker = function(again) E.Send({ t = 'fillpacker', again = again == true, files = again == true }) end,
        StackOf = function(name)
            local r = resources.GetItemByName(nil, name, 0)
            return (r ~= nil) and (r.StackSize or 1) or 1
        end,
        CharConfigPath = function()
            local h = char.world.hello or {}
            if h.char and h.id then
                return string.format('%sconfig\\addons\\luashitacast\\%s_%u\\char.lua', h.install or '', h.char, h.id)
            end
            local folder = type(h.profile) == 'string' and h.profile:match('^(.*[\\/])')
            return folder and (folder .. 'char.lua') or nil
        end,
        SharedConfigPath = function()
            return ((char.world.hello or {}).install or '') .. 'config\\addons\\luashitacast\\meebswap-shared.lua'
        end,
        CheckConfig = check_config,
        EditorDraft = function(job, proposed, dir) if E.OnDraft then E.OnDraft(job, proposed, dir) end end,
        EditorRequest = function() end,
    }
    eng._fn = FN
    for k, f in pairs(FN) do eng[k] = f end
    return eng
end

-- the game's engine part into its object, in place: its data, T{} where the game has methods on them, its answers
function E.FillEngine(eng, payload)
    for k, v in pairs(eng) do
        if (k ~= '_fn') and (k ~= '_now') and (eng._fn[k] == nil) then eng[k] = nil end
    end
    for k, v in pairs(payload.data or {}) do
        if eng._fn[k] == nil then eng[k] = v end
    end
    for k in pairs(payload.tKeys or {}) do
        for _, layer in ipairs({ eng.DefaultSettings, eng.settings }) do
            if (type(layer) == 'table') and (type(layer[k]) == 'table') then T(layer[k]) end
        end
    end
    for k, v in pairs(eng) do -- the engine's lists (WeaponModes, TwoHandSkills, SIRSkip...) have T{}'s methods
        if (type(v) == 'table') and (v[1] ~= nil) and (getmetatable(v) == nil) then T(v) end
    end
    eng._now = payload.values or {}
end

-- gcdisplay: the modes as the game has them
gcdisplay = {
    GetCycle = function(name) local c = ((W().modes or {}).cycles or {})[name]; return c and c.value or 'Unknown' end,
    GetCycleValues = function(name)
        local c = ((W().modes or {}).cycles or {})[name]
        return c and T(c.values or {}) or nil
    end,
    GetToggle = function(name) return ((W().modes or {}).toggles or {})[name] or false end,
    Version = function() return (W().modes or {}).version or 0 end,
}

-- gcmove: bag moves done by the game; what is in reach and free from the snapshot
local BAG_NAMES = { [0] = 'Inventory', 'Safe', 'Storage', 'Temporary', 'Locker', 'Satchel', 'Sack', 'Case',
    'Wardrobe', 'Safe 2', 'Wardrobe 2', 'Wardrobe 3', 'Wardrobe 4', 'Wardrobe 5', 'Wardrobe 6', 'Wardrobe 7',
    'Wardrobe 8' }
gcmove = {
    BAG_NAMES = BAG_NAMES,
    WARDROBES = { 8, 10, 11, 12, 13, 14, 15, 16 },
    STORE_BAGS = { 5, 6, 7, 1, 9, 4, 2 },
    TO_BAGS = { 5, 6, 7, 1, 9, 4, 2, 0, 8, 10, 11, 12, 13, 14, 15, 16 },
    OnChange = nil,
    Available = function(b) return gData.GetContainerAvailable(b) end,
    Size = function(b) -- the game sends each bag's usable slots as its max (gclink bag_part, gcmove.Size)
        local bag = (W().bags or {})[b]
        return bag and bag.max or 0
    end,
    Free = function(b)
        local bag = (W().bags or {})[b]
        if bag == nil then return 0 end
        local used = 0
        for _, it in pairs(bag.items or {}) do if (it.Id or 0) ~= 0 then used = used + 1 end end
        return math.max(0, (bag.max or 0) - used)
    end,
    Pending = function() return (W().moves or {}).pending or 0 end,
    Kept = function() return (W().moves or {}).kept or {} end,
    Busy = function() return ((W().moves or {}).pending or 0) > 0 end,
    Move = function(pieces, to, opts)
        local out = {}
        for _, p in ipairs(pieces) do
            out[#out + 1] = { b = p.bag, i = p.index, id = p.id, x = p.extra }
        end
        E.Send({ t = 'move', to = to, pieces = out, takeOff = (opts ~= nil) and (opts.takeOff == true) or nil })
        return #out, {}
    end,
    Cancel = function() E.Send({ t = 'cancel' }) end,
    -- Drop: done by the game (it finds each again there); { { index, id, name, extra, count? } } from Inventory
    Drop = function(pieces)
        local out = {}
        for _, p in ipairs(pieces) do out[#out + 1] = { i = p.index, id = p.id, x = p.extra, n = p.count } end
        E.Send({ t = 'drop', pieces = out })
        return #out, {}
    end,
    STUCK = { [5] = 'equipped', [19] = 'an equipped linkshell', [25] = 'in your bazaar' }, -- (as common\gcmove.lua)
    Release = function() E.Send({ t = 'release' }) end,
}
function gcmove.EquipTarget(need)
    for _, b in ipairs(gcmove.WARDROBES) do
        if gcmove.Available(b) and (gcmove.Free(b) >= (need or 1)) then return b end
    end
    if gcmove.Free(0) >= (need or 1) then return 0 end
    return nil
end

-- the records and worn-by globals, and gcinclude itself, for the active character
E.Eng = nil -- the active character's engine object
function E.Refresh()
    GcRecords = W().records
    GcWornBy = W().wornBy
    gcinclude = E.Eng
end

return E
