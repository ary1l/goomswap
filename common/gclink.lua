-- MeebSwap's link to its companion app (the set editor in its own window, outside the game). On by itself: it
-- connects whenever the app is open; /meeb app off stops it for this game session.
--
-- The app listens on 127.0.0.1:PORT; this side connects to it without ever blocking the game: a non-blocking
-- winsock socket over LuaJIT FFI, connect completion polled with getpeername, reads only what FIONREAD says is
-- waiting (RX_FRAME a frame at most), a one-byte peek once a second to notice an app that closed, retries 3 s
-- doubling to 10 s while it is closed. The same way as AlexandriaAshita's link to its desktop app, whose lessons
-- these follow.
--
-- Nothing but the handshake (gclinkauth) crosses until the app has shown it holds the link key; then this side
-- tells it what the editor reads from the game, each part when it changes, as one line of data (gcserial): who
-- (hello), player, each bag, equipment, modes, the action records, the engine (gcinclude's data), moves; the
-- game's resources go to a cache file once (resources), icons to meebswap\icons\ on request. The app asks back:
-- its few chat commands (APP_CMDS: Save's /lac reload...), bag moves, Get gear; a drop waits for Drop in game.
local M = {}

M.PORT = 24250
M.VERSION = 2
local LOADED_AT = os.time() -- when the job file loaded (this file loads with it): the app compares its save time

local ffi = require('ffi')
local imgui = require('imgui')
local serial = gFunc.LoadFile('common\\gcserial.lua')
local auth = gFunc.LoadFile('common\\gclinkauth.lua')

-- Declared once per Lua state: a /lac reload runs this file again in the same state (a redefinition errors).
pcall(ffi.cdef, [[
    typedef uintptr_t GCL_SOCKET;
    int        WSAStartup(uint16_t wVersionRequested, void* lpWSAData);
    GCL_SOCKET socket(int af, int type, int protocol);
    int        connect(GCL_SOCKET s, const void* name, int namelen);
    int        send(GCL_SOCKET s, const char* buf, int len, int flags);
    int        recv(GCL_SOCKET s, char* buf, int len, int flags);
    int        closesocket(GCL_SOCKET s);
    int        ioctlsocket(GCL_SOCKET s, unsigned long cmd, unsigned long* argp);
    int        getpeername(GCL_SOCKET s, void* addr, int* addrlen);
    int        WSAGetLastError(void);
]])

local AF_INET, SOCK_STREAM, IPPROTO_TCP = 2, 1, 6
local FIONBIO, FIONREAD = 0x8004667E, 0x4004667F
local WOULDBLOCK, ALREADY, INPROGRESS, ISCONN = 10035, 10037, 10036, 10056
local MSG_PEEK = 2
local CONNECT_WAIT = 2 -- s a connect may stay pending before it counts as refused
local RETRY_MIN, RETRY_MAX = 3, 10 -- s between tries while the app is closed: one quiet local connect each
local TX_MAX = 16 * 1048576 -- an app that stopped reading: drop it rather than grow without end
local RX_FRAME = 262144 -- bytes read a frame at most (the app sends little: commands, moves, icon asks)
local RX_MAX = 1048576 -- a line this long without its end isn't the app's: the line is dropped
local AUTH_WAIT = 5 -- s for the app to answer the handshake
local DROP_WAIT = 60 -- s for /meeb app drop to confirm what the app asked to drop

local ws2 = nil
local rxbuf = ffi.new('char[16384]')
local avail = ffi.new('unsigned long[1]')
local peer, peerLen = ffi.new('uint8_t[16]'), ffi.new('int[1]')
local peekByte = ffi.new('char[1]')
local inc = nil

local state = {
    on = false,
    sock = nil, pending = false, connected = false, pendingSince = 0, greeted = false, peekAt = 0,
    key = nil, auth = nil, authAt = 0, -- the link key and the handshake under way (gclinkauth); greeted once it passed
    dropAsk = nil, -- what the app asked to drop: { pieces, untilT }, until /meeb app drop
    retry = RETRY_MIN, nextTry = 0,
    rx = '',
    -- what goes to the app: whole lines, sent from txq[txHead] at txOff (a big part is never copied again for each
    -- piece the socket takes, nor for each line queued behind it); txBytes: how much is still to go
    txq = {}, txHead = 1, txOff = 0, txBytes = 0,
    sent = {}, -- part -> what it last sent (its text), so a part goes again only when it changed
    at = {}, -- part -> when it was last checked
    bagsDirty = true, bagsAt = 0, bagNext = nil, -- bagNext: the next bag of a look spread over frames
    db = nil, -- the resource cache being written: { file, phase, id }
    dbWant = false,
    told = {}, -- the app's requests that failed, told once each
    icons = {}, iconHead = 1, -- item ids the app asked icons for (icons[iconHead] next), written a few a frame
}

local bagPrint = {} -- bag -> its fingerprint when last sent (ids, counts, flags, extra data: cheap to make)
local function now() return os.clock() end
local function invalid(s) return (s == nil) or (tonumber(ffi.cast('uintptr_t', s)) == tonumber(ffi.cast('uintptr_t', -1))) end

local function tx_reset() state.txq, state.txHead, state.txOff, state.txBytes = {}, 1, 0, 0 end

local function close_sock()
    if state.sock ~= nil then pcall(ws2.closesocket, state.sock) end
    state.sock, state.pending, state.connected, state.greeted, state.auth = nil, false, false, false, nil
    state.rx, state.sent, state.icons, state.iconHead, state.bagNext = '', {}, {}, 1, nil
    tx_reset()
    bagPrint = {}
end

local function backoff()
    state.nextTry = now() + state.retry
    state.retry = math.min(state.retry * 2, RETRY_MAX)
end

-- 127.0.0.1:PORT as a sockaddr_in: family 2 (little-endian), port (big-endian), the address, 8 zero bytes
local function sockaddr()
    local a = ffi.new('uint8_t[16]')
    a[0], a[1] = AF_INET, 0
    a[2], a[3] = math.floor(M.PORT / 256), M.PORT % 256
    a[4], a[5], a[6], a[7] = 127, 0, 0, 1
    return a
end

local function try_connect()
    if ws2 == nil then
        local ok, lib = pcall(ffi.load, 'ws2_32')
        if not ok then return end
        ws2 = lib
        local wsa = ffi.new('char[512]')
        ws2.WSAStartup(0x0202, wsa)
    end
    local s = ws2.socket(AF_INET, SOCK_STREAM, IPPROTO_TCP)
    if invalid(s) then backoff(); return end
    -- non-blocking or nothing: a blocking connect would stall the game's frame (the render thread)
    local one = ffi.new('unsigned long[1]', 1)
    if ws2.ioctlsocket(s, FIONBIO, one) ~= 0 then ws2.closesocket(s); backoff(); return end
    state.sock = s
    if ws2.connect(s, sockaddr(), 16) == 0 then
        state.connected = true
        return
    end
    local e = ws2.WSAGetLastError()
    if (e == WOULDBLOCK) or (e == ALREADY) or (e == INPROGRESS) then
        state.pending, state.pendingSince = true, now()
    elseif e == ISCONN then
        state.connected = true
    else
        close_sock(); backoff()
    end
end

local function queue(t)
    local ok, s = pcall(serial.Value, t)
    if ok then
        local q = state.txq
        q[#q + 1] = s .. '\n'
        state.txBytes = state.txBytes + #s + 1
    end
end

-- Only on a greeted line (the handshake passed, hello sent first), so nothing piles up while the app is closed.
local function send(t)
    if state.greeted then queue(t) end
end

local function flush()
    local q = state.txq
    while state.txHead <= #q do
        local line = q[state.txHead]
        local left = #line - state.txOff
        local n = ws2.send(state.sock, ffi.cast('const char*', line) + state.txOff, left, 0)
        if n < 0 then
            if ws2.WSAGetLastError() == WOULDBLOCK then return state.txBytes < TX_MAX end
            return false
        end
        if n == 0 then return true end -- took nothing: the next frame tries again
        state.txBytes = state.txBytes - n
        if n < left then
            state.txOff = state.txOff + n
        else
            q[state.txHead] = false -- sent: its text can go (false, not nil: the queue keeps no holes)
            state.txHead, state.txOff = state.txHead + 1, 0
        end
    end
    if state.txHead > 1 then tx_reset() end
    return true
end

local function pull() -- false: the app hung up
    local got = 0
    while got < RX_FRAME do
        avail[0] = 0
        if ws2.ioctlsocket(state.sock, FIONREAD, avail) ~= 0 then return false end
        local a = tonumber(avail[0])
        if a <= 0 then
            -- nothing waiting; a closed app sends nothing either: once a second, peek one byte (0: closed; an error
            -- other than 'would block': gone), so a reopened app gets a fresh hello
            local t = now()
            if t - state.peekAt >= 1 then
                state.peekAt = t
                local n = ws2.recv(state.sock, peekByte, 1, MSG_PEEK)
                if n == 0 then return false end
                if (n < 0) and (ws2.WSAGetLastError() ~= WOULDBLOCK) then return false end
            end
            return true
        end
        local n = ws2.recv(state.sock, rxbuf, math.min(a, 16384), 0)
        if n == 0 then return false end
        if n < 0 then return ws2.WSAGetLastError() == WOULDBLOCK end
        state.rx = state.rx .. ffi.string(rxbuf, n)
        got = got + n
    end
    return true
end

-- == What the editor reads from the game ==
local function lac_dir() return AshitaCore:GetInstallPath() .. 'config\\addons\\luashitacast\\' end
local function icon_dir() return lac_dir() .. 'meebswap\\icons\\' end
local function cache_path() return lac_dir() .. 'meebswap\\cache\\resources.txt' end
-- the item data's layout: 2 added equipment's log names (the app's /meeb import matches names as the game does); 3 the
-- targets, costs and recast ids of abilities, spells and items (the app's Hotbars: MeebUI's slots)
local DB_V = 3
local EQUIP_BAGS = { 0, 8, 10, 11, 12, 13, 14, 15, 16 } -- LAC's default gSettings.EquipBags

-- a part sent when its text differs from what was sent last
local function part(name, value, extra)
    local ok, text = pcall(serial.Value, value)
    if not ok or (text == state.sent[name]) then return end
    state.sent[name] = text
    local msg = { t = 'part', name = name, value = serial.Raw(text) } -- (its text as made: not made again)
    for k, v in pairs(extra or {}) do msg[k] = v end
    send(msg)
end

local function hello()
    local h = {
        v = M.VERSION, char = gState and gState.PlayerName, id = gState and gState.PlayerId,
        install = AshitaCore:GetInstallPath(), profile = gProfile and gProfile.FilePath,
        equipBags = ((gSettings ~= nil) and (type(gSettings.EquipBags) == 'table')) and gSettings.EquipBags or EQUIP_BAGS,
        icons = icon_dir(), cache = cache_path(), loadedAt = LOADED_AT,
        gs = inc and inc.Version, -- the MeebSwap this game runs (Home > Running)
    }
    send({ t = 'hello', value = h })
end

-- The 2560 ability and spell checks (and their text) only when the jobs or a level changed, else once a minute (a
-- spell learnt...); the rest every look.
local known = { key = nil, at = -1e9, abilities = nil, spells = nil }
local function player_part()
    local p = AshitaCore:GetMemoryManager():GetPlayer()
    local levels = {}
    for job = 1, 22 do levels[job] = p:GetJobLevel(job) end
    local main, mainLevel, sub, subLevel = p:GetMainJob(), p:GetMainJobLevel(), p:GetSubJob(), p:GetSubJobLevel()
    local key = table.concat(levels, ',') .. '|' .. tostring(main) .. ':' .. tostring(mainLevel) .. '/'
        .. tostring(sub) .. ':' .. tostring(subLevel)
    local t = now()
    if (key ~= known.key) or (t - known.at >= 60) then
        local abilities, spells = {}, {}
        for id = 1, 0x600 do if p:HasAbility(id) then abilities[id] = true end end
        for i = 1, 0x400 do if p:HasSpell(i) then spells[i] = true end end
        known.key, known.at = key, t
        known.abilities, known.spells = serial.Raw(serial.Value(abilities)), serial.Raw(serial.Value(spells))
    end
    local ok, gp = pcall(gData.GetPlayer)
    part('player', { main = main, mainLevel = mainLevel, sub = sub, subLevel = subLevel, levels = levels,
        abilities = known.abilities, spells = known.spells, status = ok and gp and gp.Status or nil })
end

-- a bag: its size, whether it is in reach here, and each item with its extra data and decoded augments (the editor's
-- gData.GetAugment in the app returns these: LuaAshitacast decodes them here)
local augCache = {} -- Extra -> decoded
local function bag_part(c)
    local inv = AshitaCore:GetMemoryManager():GetInventory()
    local max = (gcmove ~= nil) and gcmove.Size(c) or (gData.GetContainerMax(c) or 0) -- usable slots
    local reach = (c ~= 3) and (gData.GetContainerAvailable(c) == true)
    local fp = { max, tostring(reach) }
    for i = 1, max do
        local it = inv:GetContainerItem(c, i)
        if (it ~= nil) and (it.Id ~= 0) then
            fp[#fp + 1] = i .. ':' .. it.Id .. ':' .. (it.Count or 0) .. ':' .. (it.Flags or 0) .. ':'
                .. ((type(it.Extra) == 'string') and it.Extra or '')
        end
    end
    fp = table.concat(fp, '|')
    if (bagPrint[c] == fp) and (state.sent['bag' .. c] ~= nil) then return end
    bagPrint[c] = fp
    local items = {}
    for i = 1, max do
        local it = inv:GetContainerItem(c, i)
        if (it ~= nil) and (it.Id ~= 0) and (it.Id ~= 65535) and ((it.Count or 0) > 0) then
            local extra = (type(it.Extra) == 'string') and it.Extra or ''
            local r = AshitaCore:GetResourceManager():GetItemById(it.Id)
            local gear = (r ~= nil) and (r.Slots ~= 0)
            local aug = gear and augCache[extra] or nil -- (gear only: a potion's blank Extra is a plain piece's too)
            if gear and (aug == nil) then
                aug = false
                do
                    local ok, d = pcall(gData.GetAugment, it)
                    if ok and (type(d) == 'table') then
                        local augs = {}
                        for _, v in pairs(d.Augs or {}) do
                            local text = (type(v) == 'table') and v.String or v
                            if type(text) == 'string' then augs[#augs + 1] = text end
                        end
                        aug = { Path = d.Path, Rank = d.Rank, Type = d.Type, Augs = augs }
                    end
                end
                if extra ~= '' then augCache[extra] = aug end
            end
            items[i] = { Id = it.Id, Count = it.Count, Flags = it.Flags, Extra = extra, Index = i, aug = aug or nil }
        end
    end
    part('bag' .. c, { max = max, reach = reach, items = items }, { bag = c })
end

local function equipment_part()
    local inv = AshitaCore:GetMemoryManager():GetInventory()
    local out = {}
    for s = 0, 15 do
        local e = inv:GetEquippedItem(s)
        if (e ~= nil) and ((e.Index or 0) ~= 0) then
            out[s + 1] = { c = math.floor(bit.band(e.Index, 0xFF00) / 256), i = bit.band(e.Index, 0xFF) }
        end
    end
    part('equipment', out)
end

local function modes_part()
    if gcdisplay == nil then return end
    local cycles = {}
    for name, value in pairs(gcdisplay.GetCycles()) do
        local values = gcdisplay.GetCycleValues(name)
        local copy = {}
        for i, v in ipairs(values or {}) do copy[i] = v end
        cycles[name] = { value = value, values = copy }
    end
    part('modes', { cycles = cycles, toggles = gcdisplay.GetToggles(), version = gcdisplay.Version(),
        theme = gcdisplay.Theme })
end

-- the action records: the ones new since the last send, and the order (the app keeps the rest)
local recSeq = 0
local function records_part()
    local R = GcRecords
    if type(R) ~= 'table' then return end
    if (state.sent.recordsN == R.n) and (state.sent.records ~= nil) then return end
    local upd = {}
    for key, r in pairs(R.byKey or {}) do
        if (state.sent.records == nil) or ((r.seq or 0) > recSeq) then upd[key] = r end
    end
    for _, r in pairs(R.byKey or {}) do recSeq = math.max(recSeq, r.seq or 0) end
    state.sent.recordsN, state.sent.records = R.n, true
    send({ t = 'records', n = R.n, order = R.order, upd = upd, wornBy = GcWornBy })
end

-- gcinclude's data (not its functions): settings, defaults, sets, lists, rules... and its answers about now. All
-- of it on connect and once a minute; between, a quick look at what changes in play (QUICK) sends it again sooner.
local BIG = {} -- fields too big to send (a cache), found once
local QUICK = { 'settings', 'WeaponModes', 'MeleeModes', 'Rules', 'sets' }
local quickText = nil
local function quick_text(text_of) -- the QUICK fields' texts as one (a field too big to send counts as '')
    local parts = {}
    for i, k in ipairs(QUICK) do parts[i] = BIG[k] and '' or text_of(k) end
    return table.concat(parts, '\0')
end
local function engine_changed()
    local t = quick_text(function(k)
        local ok, text = pcall(serial.Value, (inc or {})[k])
        return ok and text or ''
    end)
    if t == quickText then return false end
    quickText = t
    return true
end
local function engine_part()
    -- each field made into text once: for its size check, the quick look's baseline and the message itself
    local data, tKeys, texts = {}, {}, {}
    for k, v in pairs(inc or {}) do
        local t = type(v)
        if not BIG[k] and ((t == 'table') or (t == 'string') or (t == 'number') or (t == 'boolean')) then
            local ok, text = pcall(serial.Value, v)
            if ok and (#text < 200000) then
                data[k], texts[k] = serial.Raw(text), text
            else
                BIG[k] = true
            end
        end
    end
    quickText = quick_text(function(k) return texts[k] or 'nil' end) -- (a function or nil field: serial's 'nil')
    for k, v in pairs((inc or {}).DefaultSettings or {}) do
        if (type(v) == 'table') and (getmetatable(v) ~= nil) then tKeys[k] = true end
    end
    local function ask(fn) -- an answer about now, or nil
        if type(fn) ~= 'function' then return nil end
        local ok, v = pcall(fn)
        if ok then return v end
        return nil
    end
    local values = { CanDualWield = ask(inc and inc.CanDualWield), DualWielding = ask(inc and inc.DualWielding),
        MainHands = ask(inc and inc.MainHands), UnchangedExample = ask(inc and inc.UnchangedExample) }
    local pm = AshitaCore:GetPluginManager()
    local plugins = { packer = (pm ~= nil) and (pm:IsLoaded('Packer') == true) or false }
    part('engine', { data = data, tKeys = tKeys, values = values, plugins = plugins })
end

local function moves_part()
    if gcmove == nil then return end
    part('moves', { pending = gcmove.Pending(), kept = gcmove.Kept() })
end

-- Work spread over frames so the game never hitches: a fine clock (gcinclude's performance counter, else os.clock in
-- ~1 ms steps) and how much of a frame each kind of work may take.
local function hires()
    if (inc ~= nil) and (inc.PerfNow ~= nil) then return inc.PerfNow() end
    return os.clock()
end
local DB_SECS, ICON_SECS = 0.003, 0.002

-- == The resource cache: items, abilities, spells, strings, a line each (the app reads it line by line) ==
-- a resource's field, or nil: an Ashita object may refuse a name it doesn't have
local function field(r, k)
    local ok, v = pcall(function() return r[k] end)
    if ok then return v end
    return nil
end
local function first(t) -- r.Name / r.Description: their English text
    local ok, v = pcall(function() return t[1] end)
    return ok and v or nil
end

local function db_step()
    local d = state.db
    local res = AshitaCore:GetResourceManager()
    local function line(kind, v) d.file:write(kind, ' ', serial.Value(v), '\n') end
    local budget, stop = 1500, hires() + DB_SECS -- ~3 ms a frame: about 4 s for a whole game's items, once
    while budget > 0 do
        if d.phase == 'items' then
            local r = res:GetItemById(d.id)
            local name = (r ~= nil) and first(field(r, 'Name')) or nil
            if (type(name) == 'string') and (name ~= '') then
                local slots = field(r, 'Slots')
                local log = ((tonumber(slots) or 0) ~= 0) and first(field(r, 'LogNameSingular')) or nil
                line('I', { Id = d.id, Name = { name }, Description = { first(field(r, 'Description')) or '' },
                    LogNameSingular = ((type(log) == 'string') and (log ~= '')) and { log } or nil,
                    Level = field(r, 'Level'), Jobs = field(r, 'Jobs'), Slots = field(r, 'Slots'),
                    Races = field(r, 'Races'), Skill = field(r, 'Skill'), Flags = field(r, 'Flags'),
                    Type = field(r, 'Type'), StackSize = field(r, 'StackSize'), ItemLevel = field(r, 'ItemLevel'),
                    Targets = field(r, 'Targets') })
            end
            d.id = d.id + 1
            if d.id > 0xFFFE then d.phase, d.id = 'abilities', 1 end
        elseif d.phase == 'abilities' then
            local r = res:GetAbilityById(d.id)
            local name = (r ~= nil) and first(field(r, 'Name')) or nil
            if (type(name) == 'string') and (name ~= '') then
                line('A', { Id = field(r, 'Id') or d.id, Name = { name }, Type = field(r, 'Type'),
                    RecastTimerId = field(r, 'RecastTimerId'), Targets = field(r, 'Targets'),
                    TPCost = field(r, 'TPCost'), ManaCost = field(r, 'ManaCost') })
            end
            d.id = d.id + 1
            if d.id > 0x800 then d.phase, d.id = 'spells', 1 end
        elseif d.phase == 'spells' then
            local r = res:GetSpellById(d.id)
            local name = (r ~= nil) and first(field(r, 'Name')) or nil
            if (type(name) == 'string') and (name ~= '') then
                local lr, req = {}, field(r, 'LevelRequired')
                if req ~= nil then
                    for j = 1, 24 do
                        local ok, v = pcall(function() return req[j] end)
                        if ok then lr[j] = v end
                    end
                end
                line('S', { Id = field(r, 'Id') or d.id, Index = field(r, 'Index'), Name = { name },
                    Skill = field(r, 'Skill'), Element = field(r, 'Element'), LevelRequired = lr, Type = field(r, 'Type'),
                    Targets = field(r, 'Targets'), ManaCost = field(r, 'ManaCost'), CastTime = field(r, 'CastTime'),
                    RecastDelay = field(r, 'RecastDelay'), JobPointMask = field(r, 'JobPointMask'),
                    Requirements = field(r, 'Requirements') })
            end
            d.id = d.id + 1
            if d.id > 0x400 then d.phase = 'strings' end
        else
            for _, tbl in ipairs({ { 'jobs.names_abbr', 0, 23 }, { 'buffs.names', 0, 1023 } }) do
                local list = {}
                for i = tbl[2], tbl[3] do list[i] = res:GetString(tbl[1], i) end
                line('T', { name = tbl[1], list = list })
            end
            d.file:close()
            state.db = nil
            send({ t = 'resources', path = cache_path() })
            return
        end
        budget = budget - 1
        if (budget % 25 == 0) and (hires() >= stop) then return end
    end
end

local function cache_version() -- the item data's layout (its first line), nil when unreadable
    local f = io.open(cache_path(), 'r')
    if f == nil then return nil end
    local head = f:read('*l') or ''
    f:close()
    local h = serial.Read(string.match(head, '^H (.*)$') or 'nil')
    return (type(h) == 'table') and tonumber(h.v) or nil
end
local function db_start(fresh)
    if (not fresh) and ashita.fs.exists(cache_path()) and (cache_version() == DB_V) then
        send({ t = 'resources', path = cache_path() })
        return
    end
    local dir = lac_dir() .. 'meebswap\\cache\\'
    if not ashita.fs.exists(dir) then ashita.fs.create_directory(dir) end
    local f = io.open(cache_path(), 'w')
    if f == nil then return end
    f:write('H ', serial.Value({ v = DB_V, made = os.time() }), '\n')
    state.db = { file = f, phase = 'items', id = 1 }
end

-- Icons: the game's own picture of each item, written once each to meebswap\icons\ as a .bmp. Ashita's item.Bitmap
-- is what its equipmon hands D3DXCreateTextureFromFileInMemoryEx (with item.ImageSize): either a whole .bmp ('BM'
-- first) or a bare bitmap (its info header first, 40 bytes or more), which gets the 14-byte file header here.
local function u32(p, o) return p[o] + p[o + 1] * 256 + p[o + 2] * 65536 + p[o + 3] * 16777216 end
local function le32(n)
    return string.char(n % 256, math.floor(n / 256) % 256, math.floor(n / 65536) % 256, math.floor(n / 16777216) % 256)
end
local function bmp_of(r) -- the .bmp file's bytes, or nil and why
    local raw = field(r, 'Bitmap')
    if raw == nil then return nil, 'no Bitmap' end
    local ok, p = pcall(ffi.cast, 'const uint8_t*', raw)
    if not ok or (p == nil) then return nil, 'Bitmap is a ' .. type(raw) end
    local have = (type(raw) == 'string') and #raw or nil -- its length, when Ashita gives a string
    local limit = math.min(have or 16384, 65536) -- an icon is ~2 KB: past 16 KB is not one
    if (have ~= nil) and (have < 16) then return nil, 'Bitmap is ' .. have .. ' bytes' end
    if (p[0] == 0x42) and (p[1] == 0x4D) then
        local size = u32(p, 2)
        if (size <= 54) or (size > limit) then return nil, 'BMP size ' .. size end
        return ffi.string(p, size)
    end
    local hsz = u32(p, 0)
    if (hsz == 40) or (hsz == 52) or (hsz == 56) or (hsz == 108) or (hsz == 124) then
        local w, h = u32(p, 4), u32(p, 8)
        if h >= 2147483648 then h = 4294967296 - h end -- top-down: a negative height
        local planes, bpp, comp = p[12] + p[13] * 256, p[14] + p[15] * 256, u32(p, 16)
        if (w < 1) or (w > 256) or (h < 1) or (h > 256) or (planes ~= 1) then
            return nil, string.format('bitmap %dx%d, %d planes', w, h, planes)
        end
        local colors = u32(p, 32)
        if (colors == 0) and (bpp <= 8) then colors = 2 ^ bpp end
        local masks = ((hsz == 40) and (comp == 3)) and 12 or 0
        local pixels = u32(p, 20) -- compressed (RLE): its own size
        if (comp == 0) or (comp == 3) then pixels = math.floor((w * bpp + 31) / 32) * 4 * h end
        local total = hsz + masks + colors * 4 + pixels
        if (colors > 256) or (pixels < 1) or (total > limit) then
            return nil, string.format('bitmap %dx%d %d bpp, compression %d, %d bytes', w, h, bpp, comp, total)
        end
        return 'BM' .. le32(14 + total) .. '\0\0\0\0' .. le32(14 + hsz + masks + colors * 4) .. ffi.string(p, total)
    end
    local head = {}
    for i = 0, 7 do head[#head + 1] = string.format('%02X', p[i]) end
    return nil, 'unknown image, starts ' .. table.concat(head, ' ')
end

local iconTold = false -- a failure is told once (game chat and the app)
local function write_icon(dir, id) -- true when its file is there; else nil and why (no why: not an item)
    local path = dir .. tostring(id) .. '.bmp'
    if ashita.fs.exists(path) then return true end
    local r = AshitaCore:GetResourceManager():GetItemById(id)
    if r == nil then return nil end
    local data, why = bmp_of(r)
    if data == nil then
        return nil, string.format('item %d: %s (ImageSize %s)', id, tostring(why), tostring(field(r, 'ImageSize')))
    end
    local f = io.open(path, 'wb')
    if f == nil then return nil, 'cannot write ' .. path end
    f:write(data)
    f:close()
    return true
end

-- the icons asked for, ~2 ms of them a frame (a file each: hundreds at once would hitch the game)
local function icons_step()
    local dir, done, bad = icon_dir(), {}, nil
    if not ashita.fs.exists(dir) then ashita.fs.create_directory(dir) end
    local stop = hires() + ICON_SECS
    local q = state.icons
    while (state.iconHead <= #q) and (#done < 64) do
        local id = q[state.iconHead]
        state.iconHead = state.iconHead + 1
        local ok, why = write_icon(dir, id)
        if ok then done[#done + 1] = id end
        if why ~= nil then bad = bad or why end
        if hires() >= stop then break end
    end
    if state.iconHead > #q then state.icons, state.iconHead = {}, 1 end -- all written: a fresh queue
    if (bad ~= nil) and not iconTold then
        iconTold = true
        if inc ~= nil then inc.Err('Companion: an item icon failed: ' .. bad) end
    else
        bad = nil
    end
    if (#done > 0) or (bad ~= nil) then send({ t = 'icons', ids = done, bad = bad }) end
end

-- == What the app asks ==
-- The chat commands the app sends (Save's /lac reload or load; an older app's Pack: /lac pack, run as Pack) and the MeebSwap
-- commands its buttons forward (/meeb build, /meeb bar on, /meeb import): those exactly, never another /lac command (/lac exec
-- runs any Lua it is given), another addon's or the game's; /addon reload MeebUI, luashitacast and decentwarp after the
-- app's updater wrote their files; /shh reload after the app's Shorthand page saved Shorthand's file.
local APP_CMDS = { ['/lac reload'] = true, ['/lac load'] = true, ['/lac pack'] = true, ['/addon reload meebui'] = true,
    ['/addon reload luashitacast'] = true, ['/addon reload decentwarp'] = true, ['/shh reload'] = true,
    -- MeebUI was goomui: an older app's reload, and the move from goomui to meebui (unload the one, load the other)
    ['/addon reload goomui'] = true, ['/addon unload goomui'] = true, ['/addon load meebui'] = true }
local APP_FWD = { gcbuild = true, gcbar = true, gcimport = true }
function M.AppMayRun(text)
    if (type(text) ~= 'string') or string.find(text, '%c') then return false end
    if APP_CMDS[text] then return true end
    local word = string.match(text, '^/lac fwd (%a+)$') or string.match(text, '^/lac fwd (%a+) ')
    return APP_FWD[word] == true
end

-- == A drop the app asked for: dropped gear is gone for good, so it waits here for DROP_WAIT seconds, for Drop in
-- its window (drop_window) or /meeb app drop ==
local function drop_now(pieces)
    local n, skipped = gcmove.Drop(pieces)
    if #skipped > 0 then send({ t = 'report', text = 'Not dropped: ' .. table.concat(skipped, '; '), bad = true }) end
    if n == 0 and #skipped == 0 then send({ t = 'report', text = 'Nothing to drop.', bad = true }) end
    return n, skipped
end

local function ask_drop(pieces)
    if #pieces == 0 then send({ t = 'report', text = 'Nothing to drop.', bad = true }); return end
    local names = {}
    for i, p in ipairs(pieces) do
        if i > 8 then names[#names + 1] = '+' .. (#pieces - 8) .. ' more'; break end
        names[#names + 1] = ((p.count or 1) > 1) and (p.count .. ' ' .. p.name) or p.name
    end
    state.dropAsk = { pieces = pieces, names = names, untilT = now() + DROP_WAIT }
    if inc ~= nil then
        inc.Err('Companion asks to drop from Inventory: ' .. table.concat(names, ', ') .. '. Drop in its window (or '
            .. '/meeb app drop) within ' .. DROP_WAIT .. 's drops them for good.')
    end
    send({ t = 'report', text = 'Confirm the drop in game: its window, or /meeb app drop (' .. DROP_WAIT .. ' s).' })
end

-- Settles the ask: go drops what it named, else it is kept. Returns what to say.
local function settle_drop(go)
    local ask = state.dropAsk
    state.dropAsk = nil
    if (ask == nil) or (now() > ask.untilT) or (gcmove == nil) then
        return 'no drop is waiting (the app asks first; the ask lasts ' .. DROP_WAIT .. 's).'
    end
    if not go then
        send({ t = 'report', text = 'Kept in game: nothing dropped.' })
        return 'kept: nothing dropped.'
    end
    return 'dropping ' .. drop_now(ask.pieces) .. ' of ' .. #ask.pieces .. ' asked.'
end

local DROP_FLAGS = nil
local dropOpen = { true } -- the window's close box: closing it keeps the gear
local function drop_window()
    local ask = state.dropAsk
    if now() > ask.untilT then
        state.dropAsk = nil
        send({ t = 'report', text = 'Not confirmed in game in time: nothing dropped.', bad = true })
        return
    end
    DROP_FLAGS = DROP_FLAGS or bit.bor(ImGuiWindowFlags_AlwaysAutoResize, ImGuiWindowFlags_NoCollapse,
        ImGuiWindowFlags_NoSavedSettings)
    dropOpen[1] = true
    local choice, ok, why = nil, true, nil
    if imgui.Begin('MeebSwap: drop for good?##gclink_drop', dropOpen, DROP_FLAGS) then
        ok, why = pcall(function()
            imgui.TextUnformatted('The companion app asks to drop from Inventory:')
            for _, name in ipairs(ask.names) do
                imgui.Bullet()
                imgui.SameLine()
                imgui.TextUnformatted(name)
            end
            imgui.TextUnformatted(string.format('Dropped gear is gone for good (%ds left).',
                math.ceil(ask.untilT - now())))
            if imgui.Button('Drop##gclink_drop_go') then choice = true end
            imgui.SameLine()
            if imgui.Button('Keep##gclink_drop_keep') then choice = false end
        end)
    end
    imgui.End()
    if not ok then error(why, 0) end
    if not dropOpen[1] then choice = false end
    if choice ~= nil then
        local say = (inc ~= nil) and inc.Say or print
        say('Companion: ' .. settle_drop(choice))
    end
end

local function handle(m)
    if type(m) ~= 'table' then return end
    if m.t == 'cmd' and (type(m.text) == 'string') then
        if not M.AppMayRun(m.text) then error('not a command the app may run here: ' .. m.text, 0) end
        if (m.text == '/lac pack') and (inc ~= nil) and (inc.Pack ~= nil) then
            inc.Pack() -- an older app's Pack: MeebSwap packs itself now (no Porter addon)
        else
            AshitaCore:GetChatManager():QueueCommand(-1, m.text)
            if m.text == '/shh reload' then -- (Shorthand says nothing when its reload works, only its errors)
                local say = (inc ~= nil) and inc.Say or print
                say('Companion: /shh reload sent (the app saved Shorthand\'s file). Shorthand prints only errors.')
            end
        end
    elseif m.t == 'resources' then
        if state.db == nil then db_start(m.fresh == true) end
    elseif m.t == 'icons' and (type(m.ids) == 'table') then
        for _, id in ipairs(m.ids) do
            id = tonumber(id)
            if (id ~= nil) and (#state.icons - state.iconHead < 4095) then state.icons[#state.icons + 1] = id end
        end
    elseif m.t == 'resync' then
        state.sent, state.bagsDirty = {}, true
    elseif m.t == 'getgear' and (inc ~= nil) and (inc.GetGear ~= nil) then
        inc.GetGear()
    elseif m.t == 'pack' and (inc ~= nil) and (inc.Pack ~= nil) then
        inc.Pack()
    elseif m.t == 'fillpacker' and (inc ~= nil) and (inc.FillPacker ~= nil) then
        if (m.files == true) and (inc.ReadPackerFiles ~= nil) then inc.ReadPackerFiles() end -- the app saved a Packer list
        inc.FillPacker(m.again == true)
    elseif m.t == 'drop' and (gcmove ~= nil) and (gcmove.Drop ~= nil) and (type(m.pieces) == 'table') then
        -- the app's Drop (asked and confirmed there): Inventory only, each found again here by slot, id and extra data
        local pieces = {}
        for _, p in ipairs(m.pieces) do
            local id, index = tonumber(p.id), tonumber(p.i)
            local r = (id ~= nil) and AshitaCore:GetResourceManager():GetItemById(id) or nil
            if (r ~= nil) and (index ~= nil) then
                pieces[#pieces + 1] = { index = index, id = id, name = r.Name[1], extra = p.x, count = tonumber(p.n) }
            end
        end
        ask_drop(pieces)
    elseif m.t == 'cancel' and (gcmove ~= nil) then
        gcmove.Cancel()
    elseif m.t == 'release' and (gcmove ~= nil) then
        gcmove.Release()
    elseif m.t == 'move' and (gcmove ~= nil) and (type(m.pieces) == 'table') and (tonumber(m.to) ~= nil) then
        local pieces = {}
        for _, p in ipairs(m.pieces) do
            local id = tonumber(p.id)
            local r = (id ~= nil) and AshitaCore:GetResourceManager():GetItemById(id) or nil
            if (r ~= nil) and (tonumber(p.b) ~= nil) and (tonumber(p.i) ~= nil) then
                pieces[#pieces + 1] = { bag = tonumber(p.b), index = tonumber(p.i), id = id, name = r.Name[1],
                    extra = p.x }
            end
        end
        gcmove.Move(pieces, tonumber(m.to), { takeOff = m.takeOff == true })
    end
end

local function on_packet(e) -- the bags changed (XiPackets: 0x01E item count, 0x01F item in a bag, 0x020 item data)
    if (e.id == 0x01E) or (e.id == 0x01F) or (e.id == 0x020) then state.bagsDirty = true end
end

local function due(name, every)
    local t = now()
    if t - (state.at[name] or -1e9) >= every then
        state.at[name] = t
        return true
    end
    return false
end

-- == The handshake (gclinkauth): the app shows it holds the link key before anything else crosses ==
local function tell(key, text) -- once a game session each
    if state.told[key] then return end
    state.told[key] = true
    if inc ~= nil then inc.Err('Companion: ' .. text) end
end

local function auth_begin()
    local key = auth.ReadKey(auth.KeyPaths(os.getenv('APPDATA')))
    if key == nil then
        tell('nokey', 'something answers on 127.0.0.1:' .. M.PORT .. ' but there is no link key (%APPDATA%\\'
            .. auth.APP_IDENTITY .. '\\' .. auth.KEY_FILE .. '): open the newest companion\\app\\MeebSuite.exe.')
        return false
    end
    local first, kept = auth.GameStart()
    if first == nil then
        tell('norandom', 'no random numbers for the link handshake.')
        return false
    end
    state.key, state.auth, state.authAt = key, kept, now()
    queue(first)
    return true
end

local function auth_answer(msg) -- true: the app holds the key; hello and everything else follow
    local proof, why = auth.GameCheck(state.key, state.auth, msg)
    if proof == nil then
        tell('auth ' .. why, 'what answers on 127.0.0.1:' .. M.PORT .. ' failed the link handshake (' .. why
            .. '): not MeebSuite.exe, or an older one. Nothing is sent to it.')
        return false
    end
    queue(proof)
    state.greeted, state.retry, state.at, state.bagsDirty = true, RETRY_MIN, {}, true
    hello()
    return true
end

local function pump()
    local t = now()
    if state.sock == nil then
        if t >= state.nextTry then try_connect() end
        return
    end
    if state.pending then
        peerLen[0] = 16
        if ws2.getpeername(state.sock, peer, peerLen) == 0 then
            state.pending, state.connected = false, true
        elseif t - state.pendingSince > CONNECT_WAIT then
            close_sock(); backoff()
            return
        else
            return
        end
    end
    if (state.auth == nil) and not auth_begin() then close_sock(); backoff(); return end
    if not pull() then close_sock(); backoff(); return end
    while true do
        local nl = state.rx:find('\n', 1, true)
        if nl == nil then break end
        local line = state.rx:sub(1, nl - 1)
        state.rx = state.rx:sub(nl + 1)
        local msg = serial.Read(line)
        if not state.greeted then -- the app's handshake answer comes first
            if not auth_answer(msg) then close_sock(); backoff(); return end
        elseif msg ~= nil then
            local ok, e = pcall(handle, msg)
            if not ok then
                local why = tostring((type(msg) == 'table') and msg.t or '?') .. ': ' .. tostring(e)
                if not state.told[why] then
                    state.told[why] = true
                    if inc ~= nil then inc.Err('Companion: ' .. why) end
                    send({ t = 'report', text = 'In game, ' .. why, bad = true })
                end
            end
        end
    end
    if #state.rx > RX_MAX then state.rx = '' end -- a runaway line: dropped
    if not state.greeted then -- the handshake sent, its answer not here yet
        if t - state.authAt > AUTH_WAIT then
            tell('noanswer', 'the app on 127.0.0.1:' .. M.PORT .. ' didn\'t answer the link handshake: open the '
                .. 'newest companion\\app\\MeebSuite.exe.')
            close_sock(); backoff()
        elseif not flush() then
            close_sock(); backoff()
        end
        return
    end
    -- the big work, one a frame at most (at connect it is all due at once): item data, player, engine, bags; icons
    -- in the frames left (a long queue of them never holds the bags back)
    local heavy = false
    if state.db ~= nil then db_step(); heavy = true end
    if due('beat', 5) then send({ t = 'beat' }) end -- (the app's dot: a game that stops answering)
    if due('moves', 0.25) then moves_part() end
    if due('equipment', 0.3) then equipment_part() end
    if due('modes', 0.5) then modes_part() end
    if due('records', 0.5) then records_part() end
    if (not heavy) and due('player', 5) then player_part(); heavy = true end
    if not heavy then
        if due('engine', 60) then
            engine_part(); heavy = true
        elseif due('enginecheck', 10) then
            heavy = true
            if engine_changed() then engine_part() end
        end
    end
    if due('bagcheck', 5) then state.bagsDirty = true end -- a change no packet told of
    -- a look at the bags: 6 a frame, not all 17 (up to 80 items each) in one
    if (not heavy) and (state.bagNext == nil) and state.bagsDirty and (t - state.bagsAt > 0.4) then
        state.bagsDirty, state.bagsAt, state.bagNext = false, t, 0
    end
    if (not heavy) and (state.bagNext ~= nil) then
        local last = math.min(16, state.bagNext + 5)
        for c = state.bagNext, last do bag_part(c) end
        state.bagNext = (last < 16) and (last + 1) or nil
        heavy = true
    end
    if (not heavy) and (state.iconHead <= #state.icons) then icons_step() end
    if not flush() then close_sock(); backoff() end
end

function M.Start()
    if state.on then return end
    state.on, state.retry, state.nextTry = true, RETRY_MIN, 0
    ashita.events.register('d3d_present', 'gclink_pump', function()
        local t0 = ((inc ~= nil) and (inc.Perf ~= nil)) and inc.PerfNow() or nil -- /meeb perf: 'app link'
        local ok, e = xpcall(pump, debug.traceback)
        if t0 ~= nil then inc.PerfAdd('link', t0) end
        if not ok then
            close_sock(); backoff()
            if inc ~= nil then inc.Crash('Companion link', e) end
        end
        if state.dropAsk ~= nil then
            local dok, derr = pcall(drop_window)
            if (not dok) and (inc ~= nil) then inc.Err('Companion drop window: ' .. tostring(derr)) end
        end
    end)
    ashita.events.register('packet_in', 'gclink_packet', function(e) pcall(on_packet, e) end)
    if gcmove ~= nil then
        gcmove.OnReport = function(text, bad) send({ t = 'report', text = text, bad = bad == true }) end
    end
end

function M.Stop()
    if not state.on then return end
    state.on = false
    ashita.events.unregister('d3d_present', 'gclink_pump')
    ashita.events.unregister('packet_in', 'gclink_packet')
    if gcmove ~= nil then gcmove.OnReport = nil end
    if state.db ~= nil then -- cut short: its header says whole, so the next connect would reuse it; gone instead
        pcall(state.db.file.close, state.db.file)
        state.db = nil
        os.remove(cache_path())
    end
    close_sock()
end

function M.SetEngine(include) inc = include end
function M.Report(text, bad) send({ t = 'report', text = tostring(text), bad = bad == true }) end -- (to the app)
function M.Draft(d) send({ t = 'draft', value = d }) end -- a draft for the app's editor: { src, target, reload... }
function M.Connected() return state.on and state.greeted end -- (the handshake passed)

-- /meeb app [on|off]: off for this game session (GcAppOn, a global: it outlives reloads and job changes), on again
function M.Command(args)
    local say = (inc ~= nil) and inc.Say or print
    if args[2] == 'on' then
        GcAppOn = nil
        M.Start()
        say('Companion: on. It connects whenever the app (companion\\app\\MeebSuite.exe) is open (127.0.0.1:' .. M.PORT .. ').')
    elseif args[2] == 'drop' then -- what the app asked to drop (ask_drop), as its window's Drop
        say('Companion: ' .. settle_drop(true))
    elseif args[2] == 'off' then
        GcAppOn = false
        M.Stop()
        say('Companion: off until /meeb app on or the next game session.')
    else
        say('Companion: ' .. (not state.on and 'off (/meeb app on)' or (M.Connected() and 'connected'
            or 'on, the app is not open')) .. '.')
    end
end

return M
