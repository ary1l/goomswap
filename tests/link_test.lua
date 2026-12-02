-- The companion link: the app's end (companion/src/link.lua) with a fake socket and LÖVE, the game's end with what
-- it lets the app run (common/gclink.lua's AppMayRun).
local T = require('tests.lib')

-- == The app's end ==
local files = {}
love = {
    filesystem = {
        read = function(name) return files[name] end,
        write = function(name, text) files[name] = text; return true end,
        getSaveDirectory = function() return '/save' end,
    },
    timer = { getTime = os.clock },
}
local incoming = {} -- connections waiting to be accepted
local function fake_client()
    local c = { inbox = '', sent = '', closed = false }
    function c:settimeout() end
    function c:receive()
        local d = self.inbox
        self.inbox = ''
        return nil, 'timeout', d
    end
    function c:send(text) self.sent = self.sent .. text; return #text end
    function c:close() self.closed = true end
    return c
end
package.preload['socket'] = function()
    return { bind = function()
        return { settimeout = function() end, accept = function() return table.remove(incoming, 1) end }
    end }
end
package.path = './companion/src/?.lua;' .. package.path
package.loaded['link'], package.loaded['serial'], package.loaded['linkauth'] = nil, nil, nil
local L = require('link')
local serial = require('serial')
local auth = require('linkauth')
local refused = {}
L.On.refused = function(why) refused[#refused + 1] = why end
local hellos = {}
L.On.hello = function(c) hellos[#hellos + 1] = c.key end

local function lines(text)
    local out = {}
    for l in string.gmatch(text, '([^\n]*)\n') do out[#out + 1] = serial.Read(l) end
    return out
end
local function connect()
    local c = fake_client()
    incoming[#incoming + 1] = c
    L.Pump()
    return c
end
local HELLO = { t = 'hello', value = { char = 'Goomy', id = 1, install = 'C:\\Ashita\\' } }

T.test('the app makes a link key and a game holding it gets in', function()
    T.ok(L.Start(), tostring(L.err))
    local key = files[auth.KEY_FILE]
    T.ok(auth.ValidKey(key), 'no key written')
    local c = connect()
    local first, kept = auth.GameStart()
    c.inbox = serial.Value(first) .. '\n'
    L.Pump()
    local answer = lines(c.sent)[1]
    local proof = auth.GameCheck(key, kept, answer)
    T.ok(proof ~= nil, 'the app\'s answer failed')
    c.inbox = serial.Value(proof) .. '\n' .. serial.Value(HELLO) .. '\n'
    L.Pump()
    T.eq(hellos[#hellos], 'Goomy#1')
    T.no(c.closed)
    T.eq(files[auth.KEY_FILE], key, 'the key changed')
end)

T.test('an older game, a stranger and a wrong key are closed before anything counts', function()
    local n = #hellos
    local old = connect() -- an older GoomSwap: hello first
    old.inbox = serial.Value(HELLO) .. '\n'
    L.Pump()
    T.ok(old.closed); T.ok(string.find(refused[#refused] or '', 'older GoomSwap', 1, true))
    local web = connect() -- a web page's request
    web.inbox = 'GET / HTTP/1.1\r\n'
    L.Pump()
    T.ok(web.closed); T.eq(web.sent, '')
    local wrong = connect() -- right first line, then a proof made with another key
    local first = auth.GameStart()
    wrong.inbox = serial.Value(first) .. '\n'
    L.Pump()
    wrong.inbox = serial.Value({ t = 'auth', mac = auth.Hmac(auth.RandomHex(32), 'x') }) .. '\n'
        .. serial.Value(HELLO) .. '\n'
    L.Pump()
    T.ok(wrong.closed)
    T.eq(#hellos, n, 'a hello counted')
end)

-- == The game's end: what the app may run there ==
gFunc = { LoadFile = function(rel) return assert(loadfile((string.gsub(rel, '\\', '/'))))() end }
local link = gFunc.LoadFile('common\\gclink.lua')

T.test('the game runs only the app\'s own commands', function()
    for _, ok in ipairs({ '/lac reload', '/lac load', '/lac pack', '/lac fwd gcbuild', '/lac fwd gcbar on',
        '/lac fwd gcimport @app Goomy_WAR.lua WAR', '/lac fwd gcimport Goomy_WAR.lua WAR' }) do
        T.ok(link.AppMayRun(ok), 'refused: ' .. ok)
    end
    for _, bad in ipairs({ '/lac exec os.exit()', '/lac  reload', '/lac reload now', '/lac edit', '/lac newlua',
        '/lac fwd warpring', '/lac fwd gcbuildx', '/lac fwd gcbuild\n/lac exec x', '/echo hi', '/lac load\0', '' }) do
        T.no(link.AppMayRun(bad), 'allowed: ' .. bad)
    end
end)
