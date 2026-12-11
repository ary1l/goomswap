-- The app's end of the link: every boxed character's game connects here (common\gclink.lua, by itself). Each
-- character gets a world: what its game sent of itself (hello, player, bags, equipment, modes, records, engine,
-- moves), as GoomSwap's editor reads the game (shim\ashita.lua). Lines of Lua text (serial) both ways.
local socket = require('socket')
local serial = require('gcserial') -- (common\gcserial.lua, as the game reads it)
local auth = require('gclinkauth')

local L = {}
L.PORT = 24250 -- gclink.lua's M.PORT
L.chars = {} -- key (name#id) -> char
L.order = {} -- keys, as they first connected
L.server, L.err = nil, nil
L.On = {} -- handlers: hello(char, first), ready(char), part(char, name), records(char), resources(char, path),
-- icons(char, ids, bad), report(char, text, bad), draft(char, draft), drop(char), refused(why)
L.SAVES = 'characters' -- in the app's save folder: each character's last whole world, to edit without its game

-- The link key (linkauth): in the app's save folder, made once; each game reads it there to prove itself.
local function link_key()
    local k = love.filesystem.read(auth.KEY_FILE)
    k = k and string.match(k, '^%s*(%x+)%s*$')
    if auth.ValidKey(k) then return k end
    k = auth.RandomHex(32)
    if (k ~= nil) and love.filesystem.write(auth.KEY_FILE, k) then return k end
    return nil
end

function L.Start()
    if link_key() == nil then
        L.err = 'no link key: the app\'s save folder (' .. love.filesystem.getSaveDirectory() .. ') can\'t be written'
        return false
    end
    local s, err = socket.bind('127.0.0.1', L.PORT)
    if s == nil then
        L.err = 'port ' .. L.PORT .. ' is taken (' .. tostring(err) .. '): is GoomSwap.exe already open?'
        return false
    end
    s:settimeout(0)
    L.server = s
    return true
end

local function blank_world(hello)
    return { hello = hello, bags = {}, records = { byKey = {}, order = {}, n = 0 }, wornBy = {},
        moves = { pending = 0, kept = {} }, plugins = {} }
end

-- c.world: the last whole world (in use); c.incoming: the one a new connection is sending, until it is whole
local function new_char(key)
    local c = { key = key, online = false, client = nil, tx = '', world = blank_world(nil), incoming = nil,
        changed = false, savedAt = nil }
    c.Send = function(m) -- false: no game to send it to
        if c.client == nil then return false end
        c.tx = c.tx .. serial.Value(m) .. '\n'
        return true
    end
    return c
end

-- a whole world: hello, player, equipment, modes, engine and all 17 bags have come
local function complete(w)
    if not (w and w.hello and w.player and w.equipment and w.modes and w.engine and w.bags) then return false end
    for b = 0, 16 do if w.bags[b] == nil then return false end end
    return true
end
function L.Ready(c) return complete(c.world) end

local function fire(name, ...)
    local f = L.On[name]
    if f ~= nil then
        local ok, err = pcall(f, ...)
        if not ok then print('link ' .. name .. ': ' .. tostring(err)) end
    end
end

local function clock() return (love ~= nil) and love.timer.getTime() or os.clock() end

local function handle(conn, m)
    if m.t == 'hello' and type(m.value) == 'table' then
        local h = m.value
        local key = tostring(h.char) .. '#' .. tostring(h.id)
        local c = L.chars[key]
        local first = (c == nil)
        if first then
            c = new_char(key)
            L.chars[key] = c
            L.order[#L.order + 1] = key
        elseif (c.client ~= nil) and (c.client ~= conn.s) then
            pcall(c.client.close, c.client) -- the game came back (a reload): its old line is gone
        end
        c.client, c.tx, c.online, c.heardAt = conn.s, '', true, clock()
        conn.char = c
        -- a fresh start: what the game sends now makes a new world; the editor keeps the last one until it is whole
        c.incoming = blank_world(h)
        fire('hello', c, first)
        return
    end
    local c = conn.char
    if c == nil then return end
    c.heardAt = clock() -- (its last word: the app's dot turns amber when a game that beats goes quiet)
    if m.t == 'beat' then
        c.beats = true
        return
    end
    local w = c.incoming or c.world
    c.changed = true
    if m.t == 'part' then
        local name, v = m.name, m.value
        if m.bag ~= nil then
            w.bags[tonumber(m.bag)] = v
        elseif name == 'engine' then
            w.engine = v
            w.plugins = (type(v) == 'table') and v.plugins or {}
        elseif (name == 'player') or (name == 'equipment') or (name == 'modes') or (name == 'moves') then
            w[name] = v
        end
        if c.incoming == nil then fire('part', c, name) end
    elseif m.t == 'records' then
        local R = w.records
        for key, r in pairs(m.upd or {}) do R.byKey[key] = r end
        R.order = m.order or R.order
        local keep = {}
        for _, key in ipairs(R.order) do keep[key] = true end
        for key in pairs(R.byKey) do if not keep[key] then R.byKey[key] = nil end end
        R.n = m.n or R.n
        w.wornBy = m.wornBy or w.wornBy
        if c.incoming == nil then fire('records', c) end
    elseif m.t == 'resources' then
        fire('resources', c, m.path)
    elseif m.t == 'icons' then
        fire('icons', c, m.ids, m.bad)
    elseif m.t == 'report' then
        fire('report', c, m.text, m.bad)
    elseif m.t == 'draft' then -- a draft its game made for the app's editor (/gcimport @app)
        fire('draft', c, m.value)
    end
    if (c.incoming ~= nil) and complete(c.incoming) then
        c.world, c.incoming = c.incoming, nil
        fire('ready', c)
    end
end

local RX_MAX = 64 * 1048576 -- a line this long without its end is not the game's: drop that connection

-- The handshake (linkauth) before anything a connection sends counts: its first line must be a game's handshake,
-- its second the proof it holds the link key. Anything else (an older game's hello, a web page's "GET / HTTP/1.1")
-- closes it. false: closed.
local told = {} -- why a connection was refused, said once each
local function refuse(why)
    if not told[why] then
        told[why] = true
        fire('refused', why)
    end
    return false
end
local function shake(conn, m)
    if conn.auth == nil then
        conn.key = link_key()
        if conn.key == nil then return refuse('no link key') end
        local reply, kept = auth.AppAnswer(conn.key, m)
        if reply ~= nil then
            conn.auth, conn.tx = kept, conn.tx .. serial.Value(reply) .. '\n'
            return true
        end
        if (type(m) == 'table') and (m.t == 'hello') then
            return refuse('A game with an older GoomSwap connected: copy the newest common\\ into its '
                .. 'luashitacast folder, then /lac reload there.')
        end
        return false -- not a game at all: closed without a word
    end
    if not auth.AppCheck(conn.key, conn.auth, m) then
        return refuse('A connection failed the link handshake (not a GoomSwap game, or its link key is old: '
            .. '/lac reload in that game).')
    end
    conn.authed = true
    return true
end

-- false: the line is gone (closed), or isn't a game's (shake)
local function read(conn)
    local data, err, partial = conn.s:receive('*a')
    local got = data or partial
    if (got ~= nil) and (#got > 0) then conn.rx = conn.rx .. got end
    -- every whole line, then what is left kept once (not the rest copied again after each line)
    local rx, at = conn.rx, 1
    while true do
        local nl = string.find(rx, '\n', at, true)
        if nl == nil then break end
        local m = serial.Read(string.sub(rx, at, nl - 1))
        at = nl + 1
        if not conn.authed then
            if not shake(conn, m) then
                conn.rx = ''
                return false
            end
        elseif type(m) == 'table' then
            handle(conn, m)
        end
    end
    conn.rx = (at > 1) and string.sub(rx, at) or rx
    if #conn.rx > RX_MAX then return false end
    return err ~= 'closed'
end

local conns = {} -- every open line: { s, rx, char }

function L.Pump()
    if L.server == nil then return end
    while true do
        local s = L.server:accept()
        if s == nil then break end
        s:settimeout(0)
        conns[#conns + 1] = { s = s, rx = '', tx = '' } -- tx: the handshake's own lines, before a char has one
    end
    local function push(s, text) -- what is left of text once the socket took what it could; nil: it is gone
        if #text == 0 then return text end
        local i, e, last = s:send(text)
        if i ~= nil then return text:sub(i + 1) end
        if e == 'timeout' then return text:sub((last or 0) + 1) end
        return nil
    end
    local alive = {}
    for _, conn in ipairs(conns) do
        local ok = read(conn)
        local c = conn.char
        if ok then
            conn.tx = push(conn.s, conn.tx)
            ok = (conn.tx ~= nil)
        end
        if ok and (c ~= nil) and (c.client == conn.s) then
            local rest = push(conn.s, c.tx)
            if rest == nil then ok = false else c.tx = rest end
        end
        if ok then
            alive[#alive + 1] = conn
        else
            pcall(conn.s.close, conn.s)
            if (c ~= nil) and (c.client == conn.s) then
                c.client, c.online, c.incoming = nil, false, nil -- a half-sent world goes; the last whole one stays
                fire('drop', c)
            end
        end
    end
    conns = alive
end

-- == Each character's last whole world, in the app's save folder: open without the game (offline) ==
-- A line each: who and when, then its parts and bags (each as the link carries it).
local PARTS = { 'hello', 'player', 'equipment', 'modes', 'records', 'wornBy', 'engine', 'moves', 'plugins' }
local function file_of(key) return L.SAVES .. '/' .. string.gsub(key, '[^%w#_%-]', '_') .. '.txt' end

function L.Save(c)
    if not complete(c.world) then return false end
    local ok, text = pcall(function()
        local out = { serial.Value({ v = 1, key = c.key, saved = os.time() }) }
        for _, k in ipairs(PARTS) do out[#out + 1] = serial.Value({ k = k, v = c.world[k] }) end
        for b = 0, 16 do out[#out + 1] = serial.Value({ k = 'bag', n = b, v = c.world.bags[b] }) end
        return table.concat(out, '\n') .. '\n'
    end)
    if not ok then return false end
    love.filesystem.createDirectory(L.SAVES)
    if not love.filesystem.write(file_of(c.key), text) then return false end
    c.changed, c.savedAt = false, os.time()
    return true
end

-- a character no longer wanted: its saved world goes, and it leaves the strip (its game connecting brings it back)
function L.Forget(c)
    love.filesystem.remove(file_of(c.key))
    L.chars[c.key] = nil
    for i, key in ipairs(L.order) do
        if key == c.key then table.remove(L.order, i) break end
    end
end

-- every saved character not connected yet, newest first (each added to L.chars and L.order, offline)
function L.LoadSaved()
    local list = {}
    for _, name in ipairs(love.filesystem.getDirectoryItems(L.SAVES)) do
        local text = love.filesystem.read(L.SAVES .. '/' .. name) or ''
        local head, world = nil, blank_world(nil)
        for line in string.gmatch(text, '[^\n]+') do
            local t = serial.Read(line)
            if type(t) == 'table' then
                if head == nil then head = t
                elseif t.k == 'bag' then world.bags[tonumber(t.n) or -1] = t.v
                elseif type(t.k) == 'string' then world[t.k] = t.v end
            end
        end
        if (type(head) == 'table') and (type(head.key) == 'string') and (L.chars[head.key] == nil) and complete(world) then
            local c = new_char(head.key)
            c.world, c.savedAt = world, tonumber(head.saved) or 0
            L.chars[c.key] = c
            list[#list + 1] = c
        end
    end
    table.sort(list, function(a, b) return a.savedAt > b.savedAt end)
    for _, c in ipairs(list) do L.order[#L.order + 1] = c.key end
    return list
end

-- The game's resources, from its cache file: one item, ability, spell or string list a line. Read a slice a frame
-- (a coroutine), so the window keeps drawing; done(db) at the end.
function L.ReadResources(path, done)
    return coroutine.wrap(function()
        local db = { items = {}, abilities = {}, spells = {}, strings = {} }
        local f = io.open((string.gsub(path, '\\', '/')), 'rb')
        if f == nil then
            done(nil, 'cannot read ' .. tostring(path))
            return true
        end
        local n = 0
        for line in f:lines() do
            local kind, text = string.match(line, '^(%u) (.*)$')
            local v = (text ~= nil) and serial.Read(text) or nil
            if type(v) == 'table' then
                if kind == 'I' then db.items[v.Id] = v
                elseif kind == 'A' then db.abilities[v.Id] = v
                elseif kind == 'S' then db.spells[v.Index or v.Id] = v -- by spell index (ISpell.Id: the old recast id)
                elseif kind == 'T' then db.strings[v.name] = v.list
                elseif kind == 'H' then db.version = tonumber(v.v) end -- its layout (gclink's DB_V)
            end
            n = n + 1
            if n % 2000 == 0 then coroutine.yield(false) end
        end
        f:close()
        done(db)
        return true
    end)
end

return L
