-- Ashita v4 as LuAshitacast and GoomSwap's engine call it, over a test's world (tests/harness/world.lua): the
-- memory and resource managers, events, a clock the test moves (os.clock, function:once), and Ashita's few Lua
-- extras they use (T{}, string:fmt...). Anything not stood in for errors by name, so a gap shows at once.
local A = {}

-- == Clock: os.clock is the test's, and function:once runs when the test moves time past it ==
A.now, A.timers = 1000, {}
os.clock = function() return A.now end
function A.Advance(sec)
    local stop = A.now + sec
    while true do
        table.sort(A.timers, function(a, b) return a.at < b.at end)
        local t = A.timers[1]
        if (t == nil) or (t.at > stop) then break end
        table.remove(A.timers, 1)
        A.now = math.max(A.now, t.at)
        t.fn()
    end
    A.now = stop
end
debug.setmetatable(function() end, { __index = {
    once = function(fn, delay) A.timers[#A.timers + 1] = { at = A.now + (delay or 0), fn = fn } end,
} })

-- == Ashita's Lua extras (its sugar library: the few that LuAshitacast and GoomSwap call) ==
local TM = {}
for k, v in pairs(table) do TM[k] = v end
function TM.append(t, v) t[#t + 1] = v; return t end
function TM.contains(t, v) for _, x in pairs(t) do if x == v then return true end end return false end
function TM.find(t, v) for k, x in pairs(t) do if x == v then return k, x end end return nil, nil end
function T(t) return setmetatable(t or {}, { __index = TM }) end
string.fmt = string.format
function string.append(s, x) return s .. x end
function string.contains(s, sub) return string.find(s, sub, nil, true) ~= nil end
function string.trimend(s, c) -- one character, repeated, off the end (default a space)
    c = c or ' '
    while (#s > 0) and (string.sub(s, -1) == c) do s = string.sub(s, 1, -2) end
    return s
end
function string.args(s) local out = {} for w in string.gmatch(s, '%S+') do out[#out + 1] = w end return out end

-- Unknown members error by name.
local function strict(name, t)
    return setmetatable(t, { __index = function(_, k) error('fake Ashita: ' .. name .. '.' .. tostring(k), 2) end })
end

-- Paths: GoomSwap and LuAshitacast write Windows paths; here a backslash is a folder too.
local function fix(p) return (type(p) == 'string') and (string.gsub(p, '\\', '/')) or p end
local rawOpen, rawLoadfile = io.open, loadfile
io.open = function(p, ...) return rawOpen(fix(p), ...) end
loadfile = function(p, ...) return rawLoadfile(fix(p), ...) end
local function exists(p) local f = rawOpen(fix(p), 'rb') if f then f:close() return true end return false end

-- Ashita's struct library, unpack only, little-endian, for the formats LuAshitacast and GoomSwap read (B H I L).
local SIZES = { B = 1, H = 2, I = 4, L = 4 }
A.struct = { unpack = function(fmt, data, pos)
    pos = pos or 1
    local out = {}
    for c in string.gmatch(fmt, '%a') do
        local n = SIZES[c] or error('fake Ashita: struct format ' .. c, 2)
        local v = 0
        for i = n, 1, -1 do v = v * 256 + (string.byte(data, pos + i - 1) or 0) end
        out[#out + 1], pos = v, pos + n
    end
    out[#out + 1] = pos
    return unpack(out)
end }

-- The managers are made once and read the world of the latest Install at each call: LuAshitacast's modules keep the
-- managers they got when they loaded.
local installed = false
local handlers = {} -- event -> name -> fn
function A.Install(world, root)
    -- a fresh game: the last one's timers and event handlers go with it
    A.world, A.root, A.log, A.timers = world, root, {}, {}
    handlers = {}
    if installed then return end
    installed = true
    local w = setmetatable({}, { __index = function(_, k)
        local v = A.world[k]
        if type(v) == 'function' then return function(_, ...) return v(A.world, ...) end end
        return v
    end })
    local EMPTY = { Id = 0, Index = 0, Count = 0, Flags = 0, Extra = '' }

    local player = strict('Player', {
        GetMainJob = function() return w.main end,
        GetMainJobLevel = function() return w.mainLevel end,
        GetSubJob = function() return w.sub end,
        GetSubJobLevel = function() return w.subLevel end,
        GetJobLevel = function(_, j) return (j == w.main) and w.mainLevel or ((j == w.sub) and w.subLevel or 0) end,
        GetHPMax = function() return w.hpMax end,
        GetMPMax = function() return w.mpMax end,
        GetBuffs = function()
            local b = {}
            for i = 1, 32 do b[i] = w.buffs[i] or -1 end
            return b
        end,
        GetIsZoning = function() return w.zoning and 1 or 0 end,
        GetJobPointsSpent = function() return 0 end,
        GetAttack = function() return 0 end,
        GetDefense = function() return 0 end,
        GetResist = function() return 0 end,
        GetPetTP = function() return 0 end,
    })
    local party = strict('Party', {
        GetMemberTP = function(_, i) return (i == 0) and w.tp or 0 end,
        GetMemberHP = function(_, i) return (i == 0) and w.hp or 0 end,
        GetMemberHPPercent = function(_, i) return (i == 0) and math.floor(100 * w.hp / w.hpMax) or 0 end,
        GetMemberMP = function(_, i) return (i == 0) and w.mp or 0 end,
        GetMemberMPPercent = function(_, i) return (i == 0) and math.floor(100 * w.mp / math.max(1, w.mpMax)) or 0 end,
        GetMemberName = function(_, i) return (i == 0) and w.name or '' end,
        GetMemberServerId = function(_, i) return (i == 0) and w.id or 0 end,
        GetMemberTargetIndex = function(_, i) return (i == 0) and w.index or 0 end,
        GetMemberIsActive = function(_, i) return (i == 0) and 1 or 0 end,
        GetMemberZone = function(_, i) return (i == 0) and w.zone or 0 end,
    })
    local function me(i) return i == w.index end
    local entity = strict('Entity', {
        GetStatus = function(_, i) return me(i) and w.status or 0 end,
        GetLocalPositionX = function(_, i) return (me(i) and w.moving) and 1 or 0 end,
        GetLocalPositionY = function() return 0 end,
        GetName = function(_, i) return me(i) and w.name or 'Target' end,
        GetServerId = function(_, i) return me(i) and w.id or (0x1000000 + i) end,
        GetHPPercent = function() return 100 end,
        GetDistance = function() return 9 end,
        GetSpawnFlags = function(_, i) return me(i) and 0x0D or 0x10 end,
        GetModelHitboxSize = function() return 1 end,
        GetType = function() return 0 end,
        GetPetTargetIndex = function() return 0 end,
        GetRenderFlags = function() return 0 end,
        GetTargetIndex = function() return 0 end,
    })
    local target = strict('Target', {
        GetTargetIndex = function() return w.target or 0 end,
        GetIsSubTargetActive = function() return 0 end,
    })
    local inventory = strict('Inventory', {
        GetContainerItem = function(_, bag, i) return (w.bags[bag] or {})[i] or EMPTY end,
        GetContainerCountMax = function() return 80 end,
        GetEquippedItem = function(_, slot0)
            local e = w.equip[slot0 + 1]
            return { Slot = slot0, Index = e and (e.bag * 256 + e.index) or 0 }
        end,
    })
    local recast = strict('Recast', {
        GetSpellTimer = function() return 0 end,
        GetAbilityTimer = function() return 0 end,
        GetAbilityTimerId = function() return 0 end,
    })
    local memory = strict('MemoryManager', {
        GetPlayer = function() return player end,
        GetParty = function() return party end,
        GetEntity = function() return entity end,
        GetTarget = function() return target end,
        GetInventory = function() return inventory end,
        GetRecast = function() return recast end,
    })
    local function byName(t, name) return t[string.lower(name or '')] end
    local resources = strict('ResourceManager', {
        GetItemById = function(_, id) return w.items[id] end,
        GetItemByName = function(_, name) return byName(w.byName, name) end,
        GetSpellById = function(_, id) return w.spells[id] end,
        GetSpellByName = function(_, name) return byName(w.spellByName, name) end,
        GetAbilityById = function(_, id) return w.abilities[id] end,
        GetAbilityByName = function(_, name) return byName(w.abilityByName, name) end,
        GetString = function(_, tbl, id)
            if tbl == 'buffs.names' then return w.buffNames[id] end
            if (tbl == 'jobs.names_abbr') or (tbl == 'jobs.names') then return w.JOBS[id] or 'NON' end
            return nil
        end,
    })
    AshitaCore = strict('AshitaCore', {
        GetMemoryManager = function() return memory end,
        GetResourceManager = function() return resources end,
        GetChatManager = function() return { QueueCommand = function(_, _, cmd) w.sent[#w.sent + 1] = cmd end,
            AddChatMessage = function() end } end,
        GetPacketManager = function() return { AddOutgoingPacket = function(_, id, bytes) w:packet(id, bytes) end,
            AddIncomingPacket = function() end } end,
        GetPluginManager = function() return { Get = function() return nil end, IsLoaded = function() return false end } end,
        GetGuiManager = function() return { GetVisible = function() return true end } end,
        GetConfigurationManager = function() return { GetInt32 = function(...) return select(select('#', ...), ...) end,
            GetBool = function() return false end, GetString = function() return nil end } end,
        GetInstallPath = function() return A.root end,
    })

    -- events: each registered handler by event and name; A.Fire runs one event's (all, or the one named)
    function A.Fire(event, name, ...)
        for n, fn in pairs(handlers[event] or {}) do if (name == nil) or (n == name) then fn(...) end end
    end
    ashita = {
        interface_version = 4.3, addons_version = 4.3,
        events = {
            register = function(event, name, fn) handlers[event] = handlers[event] or {}; handlers[event][name] = fn end,
            unregister = function(event, name) if handlers[event] then handlers[event][name] = nil end end,
        },
        fs = { exists = exists, create_directory = function(p) os.execute('mkdir -p "' .. fix(p) .. '"') return true end,
            create_dir = function(p) os.execute('mkdir -p "' .. fix(p) .. '"') return true end },
        memory = { find = function() return 0 end, read_uint32 = function() return 0 end,
            read_uint8 = function() return 0 end, read_uint16 = function() return 0 end },
        time = { qpc = function() return { q = A.now * 1e6 } end, qpf = function() return { q = 1e6 } end },
        misc = { execute = function() end },
    }
    chat = setmetatable({}, { __index = function() return function(...) return tostring(select(select('#', ...), ...)) end end })
    imgui = setmetatable({}, { __index = function() return function() return false end end })
    struct = A.struct
    package.preload['common'] = function() return true end
    package.preload['chat'] = function() return chat end
    package.preload['imgui'] = function() return imgui end
    package.preload['settings'] = function() return { load = function(t) return t end, register = function() end,
        save = function() end } end
    package.preload['encoding'] = function()
        local e = {}
        function e:ShiftJIS_To_UTF8(s) return s end
        function e:UTF8_To_ShiftJIS(s) return s end
        return e
    end
    -- what the engine prints goes to A.log (TEST_VERBOSE=1 shows it)
    local verbose = os.getenv('TEST_VERBOSE') == '1'
    print = function(...)
        local parts = {}
        for i = 1, select('#', ...) do parts[i] = tostring(select(i, ...)) end
        A.log[#A.log + 1] = table.concat(parts, ' ')
        if verbose then io.stdout:write(A.log[#A.log], '\n') end
    end
end

return A
