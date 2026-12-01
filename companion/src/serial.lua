-- Lua values as one line of Lua text, and back: GoomSwap's companion link (gclink.lua) and the companion app
-- (companion\serial.lua is a copy: keep them the same). Unlike JSON it keeps a table's keys as they are (numbers,
-- strings, mixed), binary strings (item extra data) and booleans. Functions and cycles are left out. Decode runs
-- the text as a table constructor in an empty environment: data only, no access to anything.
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

-- A value from its text, or nil and why.
function serial.Read(text)
    local fn, err = loadstring('return ' .. text, 'link')
    if fn == nil then return nil, err end
    setfenv(fn, {})
    local ok, v = pcall(fn)
    if not ok then return nil, v end
    return v
end

return serial
