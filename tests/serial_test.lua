-- serial: what Value writes, Read gives back (against the Lua compiler's own reading), and hostile text stays data.
local T = require('tests.lib')
local serial = T.load('common/gcserial.lua')

local function compiled(text) -- the old reader: Lua's own, in an empty environment
    local fn = assert(loadstring('return ' .. text))
    setfenv(fn, {})
    return fn()
end

local function same(a, b, path)
    path = path or 'v'
    if type(a) ~= type(b) then return false, path .. ': ' .. type(a) .. ' vs ' .. type(b) end
    if type(a) == 'number' then
        if (a ~= a) and (b ~= b) then return true end
        return a == b, path .. ': ' .. tostring(a) .. ' vs ' .. tostring(b)
    end
    if type(a) ~= 'table' then return a == b, path .. ': ' .. tostring(a) .. ' vs ' .. tostring(b) end
    for k, v in pairs(a) do
        local ok, why = same(v, b[k], path .. '[' .. tostring(k) .. ']')
        if not ok then return false, why end
    end
    for k in pairs(b) do if a[k] == nil then return false, path .. '[' .. tostring(k) .. '] extra' end end
    return true
end

local rnd = math.random
local function rstring()
    local n, t = rnd(0, 12), {}
    for i = 1, n do t[i] = string.char(rnd(0, 255)) end
    if rnd() < 0.3 then t[#t + 1] = '\n"\\\r\0' .. tostring(rnd(0, 9)) end
    return table.concat(t)
end
local NUMS = { 0, -0.0, 1, -1, 2^53 - 1, -(2^53 - 1), 2^53, 2^60, 0.1, -1e-300, 5e-324, 1.7976931348623157e308,
    1/0, -1/0, 0/0, 123.456, -987654321.125 }
local function rvalue(depth)
    local r = rnd()
    if (depth > 4) or (r < 0.3) then return NUMS[rnd(#NUMS)] * ((rnd() < 0.5) and 1 or rnd()) end
    if r < 0.55 then return rstring() end
    if r < 0.62 then return rnd() < 0.5 end
    local t = {}
    for i = 1, rnd(0, 6) do t[i] = rvalue(depth + 1) end
    for _ = 1, rnd(0, 6) do
        local kr = rnd()
        local k = (kr < 0.4) and rstring() or ((kr < 0.6) and ('k' .. rnd(1, 99)) or ((kr < 0.7) and (rnd() < 0.5)
            or ((kr < 0.8) and 'end' or rnd(-5, 40) + ((rnd() < 0.2) and 0.5 or 0))))
        if k ~= '' or true then t[k] = rvalue(depth + 1) end
    end
    return t
end

T.test('round trip matches the Lua compiler on 3000 random values', function()
    math.randomseed(12345)
    for i = 1, 3000 do
        local v = rvalue(0)
        local text = serial.Value(v)
        T.no(string.find(text, '\n', 1, true), 'a newline in the line')
        local got, err = serial.Read(text)
        T.ok(err == nil, 'read failed: ' .. tostring(err) .. ' in ' .. text)
        local ok, why = same(compiled(text), got)
        T.ok(ok, 'case ' .. i .. ': ' .. tostring(why) .. ' in ' .. text)
    end
end)

T.test('the forms Lua takes that Value never writes', function()
    local v = serial.Read([[ { 1 ; two = "\x41\u{48}\65\z   B\'" , [ 'k' ] = -0x10 , 3 } ]])
    T.eq(v[1], 1); T.eq(v[2], 3); T.eq(v.two, 'AHAB\''); T.eq(v.k, -16)
    T.eq(serial.Read('"a\\\nb"'), 'a\nb')
    T.eq(serial.Read('{nil,2}')[2], 2)
    T.eq(serial.Read('{[1]=nil,x=nil}').x, nil)
    T.eq(serial.Read('"\\u{20AC}"'), '\226\130\172')
end)

T.test('code is never run, bad text says why', function()
    local bad = {
        '(function() while true do end end)()', 'os.exit()', 'x', '{x}', '{f()}', '"a" .. "b"', '1 + 1',
        '("x"):rep(1e9)', '{', '}', '"open', '{1 2}', '{[1] 2}', '"\\q"', '"\\400"', '1/x', '', 'nil nil',
        string.rep('{', 200) .. string.rep('}', 200), '{a==1}', '--[[ ]] 1', '{true=1}',
    }
    for _, text in ipairs(bad) do
        local v, err = serial.Read(text)
        T.ok((v == nil) and (type(err) == 'string'), 'not refused: ' .. text)
    end
    T.eq(select(2, serial.Read(nil)), 'not text')
end)

T.test('a big line reads in reasonable time', function()
    local items = {}
    for i = 1, 20000 do
        items[i] = { Id = i, Name = { 'Item ' .. i, 'item ' .. i }, Slots = i % 65536, Jobs = 0x7FFFFE,
            Level = i % 99, Extra = string.rep('\0\1\255', 8), Desc = 'Line one\nLine "two"' }
    end
    local text = serial.Value(items)
    local t0 = os.clock()
    local got = serial.Read(text)
    local dt = os.clock() - t0
    T.ok(same(compiled(text), got))
    T.ok(dt < 2, string.format('%.2fs for %d KB', dt, #text / 1024))
    T.note(string.format('%d KB in %.3fs', #text / 1024, dt))
end)
