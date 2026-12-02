-- Lua values as one line of Lua text, and back: GoomSwap's companion link (gclink.lua) and the companion app (its
-- build puts this very file in the app: companion/build/build.sh). Unlike JSON it keeps a table's keys as they are
-- (numbers, strings, mixed), binary strings (item extra data) and booleans. Functions and cycles are left out.
-- Reading parses the text itself (serial.Read): data only, nothing in it ever runs.
local serial = {}

local function key_text(k)
    if (type(k) == 'string') and string.match(k, '^[%a_][%w_]*$') and not serial.RESERVED[k] then return k end
    return '[' .. serial.Value(k) .. ']'
end

serial.RESERVED = {}
for w in string.gmatch('and break do else elseif end false for function goto if in local nil not or repeat return '
    .. 'then true until while', '%a+') do serial.RESERVED[w] = true end

-- serial.Raw(text): text already made by serial.Value, put in as it is (gclink's engine part: each field is made
-- once for its size check, not again for the message).
local RAW = {}
function serial.Raw(text) return setmetatable({ text }, RAW) end

-- One output buffer and count for the whole value (key_text's own serial.Value keeps the caller's).
local find, format, gsub = string.find, string.format, string.gsub
local out, n = nil, 0
local function encode(v, seen, depth)
    local t = type(v)
    if t == 'string' then
        local q = format('%q', v)
        -- %q writes a newline as a backslash and a real newline: a line of text must have none
        if find(v, '\n', 1, true) then q = gsub(q, '\\\n', '\\n') end
        n = n + 1; out[n] = q
    elseif t == 'number' then
        n = n + 1
        if v ~= v then out[n] = '0/0'
        elseif v == math.huge then out[n] = '1/0'
        elseif v == -math.huge then out[n] = '-1/0'
        elseif (v % 1 == 0) and (v > -2^53) and (v < 2^53) then out[n] = format('%d', v)
        else out[n] = format('%.17g', v) end
    elseif t == 'boolean' then
        n = n + 1; out[n] = v and 'true' or 'false'
    elseif t == 'table' then
        if getmetatable(v) == RAW then n = n + 1; out[n] = v[1]; return end
        if seen[v] or (depth > 40) then n = n + 1; out[n] = 'nil'; return end
        seen[v] = true
        n = n + 1; out[n] = '{'
        local len = #v
        for i = 1, len do
            encode(v[i], seen, depth + 1)
            n = n + 1; out[n] = ','
        end
        for k, x in pairs(v) do
            local tk, tx = type(k), type(x)
            local inArray = (tk == 'number') and (k >= 1) and (k <= len) and (k % 1 == 0)
            if not inArray and ((tk == 'string') or (tk == 'number') or (tk == 'boolean'))
                and (tx ~= 'function') and (tx ~= 'userdata') and (tx ~= 'thread') and (tx ~= 'cdata') then
                n = n + 1; out[n] = key_text(k)
                n = n + 1; out[n] = '='
                encode(x, seen, depth + 1)
                n = n + 1; out[n] = ','
            end
        end
        n = n + 1; out[n] = '}'
        seen[v] = nil
    else
        n = n + 1; out[n] = 'nil'
    end
end

function serial.Value(v)
    local outerOut, outerN = out, n
    out, n = {}, 0
    encode(v, {}, 0)
    local text = table.concat(out, '', 1, n)
    out, n = outerOut, outerN
    return text
end

-- == Reading: a parser for what serial.Value writes, never the Lua compiler ==
-- Values: nil, true, false, numbers (as %d / %.17g writes them, hex, and the a/b forms 0/0, 1/0, -1/0), quoted
-- strings (every escape Lua's lexer takes: \n \ddd \xXX \z \u{...}...), tables of positional and key = value fields
-- (name = or [value] =; , or ; between). No code runs, so a line can't loop, call or build anything: what the other
-- end of the link sends is data whatever it holds.
local byte, sub, char, tonumber, concat = string.byte, string.sub, string.char, tonumber, table.concat
local MAX_DEPTH = 100
local ESC = { [97] = '\a', [98] = '\b', [102] = '\f', [110] = '\n', [114] = '\r', [116] = '\t', [118] = '\v',
    [92] = '\\', [34] = '"', [39] = "'", [10] = '\n', [13] = '\n' }
local KEYWORD = { ['nil'] = true, ['true'] = true, ['false'] = true }

local function utf8_char(c)
    if c < 0x80 then return char(c) end
    if c < 0x800 then return char(0xC0 + math.floor(c / 0x40), 0x80 + c % 0x40) end
    if c < 0x10000 then
        return char(0xE0 + math.floor(c / 0x1000), 0x80 + math.floor(c / 0x40) % 0x40, 0x80 + c % 0x40)
    end
    return char(0xF0 + math.floor(c / 0x40000), 0x80 + math.floor(c / 0x1000) % 0x40,
        0x80 + math.floor(c / 0x40) % 0x40, 0x80 + c % 0x40)
end

local function parse(text)
    local pos, len = 1, #text
    local value -- (text) -> v: one value at pos

    local function fail(why) error(why .. ' at ' .. pos, 0) end
    local function skip() pos = find(text, '[^ \t\r\n]', pos) or (len + 1) end

    local function read_string(q)
        local parts, np, at = {}, 0, pos + 1
        while true do
            local s = find(text, (q == 34) and '["\\]' or "['\\]", at)
            if s == nil then pos = len + 1; fail('unfinished string') end
            if s > at then np = np + 1; parts[np] = sub(text, at, s - 1) end
            if byte(text, s) == q then pos = s + 1; return concat(parts, '', 1, np) end
            local c = byte(text, s + 1)
            np = np + 1
            if ESC[c] ~= nil then
                parts[np] = ESC[c]
                at = s + 2
                if (c == 13) and (byte(text, at) == 10) then at = at + 1 end -- \ CR LF: one newline
            elseif (c ~= nil) and (c >= 48) and (c <= 57) then -- \ddd: up to three decimal digits
                local d = string.match(text, '^%d%d?%d?', s + 1)
                local v = tonumber(d)
                if v > 255 then pos = s; fail('escape too large') end
                parts[np] = char(v)
                at = s + 1 + #d
            elseif c == 120 then -- \xXX
                local h = string.match(text, '^%x%x', s + 2)
                if h == nil then pos = s; fail('bad \\x escape') end
                parts[np] = char(tonumber(h, 16))
                at = s + 4
            elseif c == 122 then -- \z: skip the white space after it
                parts[np] = ''
                at = find(text, '[^ \t\r\n\v\f]', s + 2) or (len + 1)
            elseif c == 117 then -- \u{XXX}
                local h = string.match(text, '^{(%x+)}', s + 2)
                local v = h and tonumber(h, 16)
                if (v == nil) or (v > 0x7FFFFFFF) then pos = s; fail('bad \\u escape') end
                parts[np] = utf8_char(v)
                at = s + 4 + #h
            else
                pos = s; fail('bad escape')
            end
        end
    end

    local function read_number()
        local s = string.match(text, '^-?0[xX]%x+', pos) or string.match(text, '^-?[%d%.]+[eE][%+%-]?%d+', pos)
            or string.match(text, '^-?[%d%.]+', pos)
        local v = s and tonumber(s)
        if v == nil then fail('bad number') end
        pos = pos + #s
        if byte(text, pos) == 47 then -- a/b: 0/0, 1/0, -1/0 (nan, inf, -inf)
            local d = string.match(text, '^[%d%.]+', pos + 1)
            local dv = d and tonumber(d)
            if dv == nil then fail('bad number') end
            pos = pos + 1 + #d
            v = v / dv
        end
        return v
    end

    local function read_table(depth)
        if depth > MAX_DEPTH then fail('too deep') end
        pos = pos + 1
        local t, i = {}, 0
        while true do
            skip()
            local c = byte(text, pos)
            if c == 125 then pos = pos + 1; return t end -- }
            if c == 91 then -- [key] = value
                pos = pos + 1
                skip()
                local k = value(depth + 1)
                skip()
                if byte(text, pos) ~= 93 then fail("']' expected") end
                pos = pos + 1
                skip()
                if byte(text, pos) ~= 61 then fail("'=' expected") end
                pos = pos + 1
                skip()
                local v = value(depth + 1)
                if (k ~= nil) and (k == k) then t[k] = v end -- (a nil or NaN key: left out)
            else
                local name, after = string.match(text, '^([%a_][%w_]*)%s*=()', pos)
                if (name ~= nil) and not KEYWORD[name] and (byte(text, after) ~= 61) then -- name = value
                    pos = after
                    skip()
                    t[name] = value(depth + 1)
                else -- a positional value
                    i = i + 1
                    t[i] = value(depth + 1)
                end
            end
            skip()
            c = byte(text, pos)
            if (c == 44) or (c == 59) then pos = pos + 1 -- , or ;
            elseif c ~= 125 then fail("',' or '}' expected") end
        end
    end

    value = function(depth)
        local c = byte(text, pos)
        if c == 123 then return read_table(depth) end -- {
        if (c == 34) or (c == 39) then return read_string(c) end
        if (c == 45) or (c == 46) or ((c ~= nil) and (c >= 48) and (c <= 57)) then return read_number() end
        local word = string.match(text, '^%a+', pos)
        if word == 'nil' then pos = pos + 3; return nil end
        if word == 'true' then pos = pos + 4; return true end
        if word == 'false' then pos = pos + 5; return false end
        fail('unexpected ' .. ((c == nil) and 'end' or string.format('%q', sub(text, pos, pos + 9))))
    end

    skip()
    local v = value(0)
    skip()
    if pos <= len then fail('text after the value') end
    return v
end

-- A value from its text, or nil and why.
function serial.Read(text)
    if type(text) ~= 'string' then return nil, 'not text' end
    local ok, v = pcall(parse, text)
    if not ok then return nil, v end
    return v
end

return serial
