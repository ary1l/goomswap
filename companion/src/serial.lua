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

local function encode(v, out, seen, depth)
    local t = type(v)
    if t == 'string' then
        -- %q writes a newline as a backslash and a real newline: a line of text must have none
        out[#out + 1] = (string.gsub(string.format('%q', v), '\\\n', '\\n'))
    elseif t == 'number' then
        if v ~= v then out[#out + 1] = '0/0'
        elseif v == math.huge then out[#out + 1] = '1/0'
        elseif v == -math.huge then out[#out + 1] = '-1/0'
        elseif (v % 1 == 0) and (v > -2^53) and (v < 2^53) then out[#out + 1] = string.format('%d', v)
        else out[#out + 1] = string.format('%.17g', v) end
    elseif t == 'boolean' then
        out[#out + 1] = v and 'true' or 'false'
    elseif t == 'table' then
        if seen[v] or (depth > 40) then out[#out + 1] = 'nil'; return end
        seen[v] = true
        out[#out + 1] = '{'
        local n = #v
        for i = 1, n do
            encode(v[i], out, seen, depth + 1)
            out[#out + 1] = ','
        end
        for k, x in pairs(v) do
            local tk, tx = type(k), type(x)
            local inArray = (tk == 'number') and (k >= 1) and (k <= n) and (k % 1 == 0)
            if not inArray and ((tk == 'string') or (tk == 'number') or (tk == 'boolean'))
                and (tx ~= 'function') and (tx ~= 'userdata') and (tx ~= 'thread') and (tx ~= 'cdata') then
                out[#out + 1] = key_text(k)
                out[#out + 1] = '='
                encode(x, out, seen, depth + 1)
                out[#out + 1] = ','
            end
        end
        out[#out + 1] = '}'
        seen[v] = nil
    else
        out[#out + 1] = 'nil'
    end
end

function serial.Value(v)
    local out = {}
    encode(v, out, {}, 0)
    return table.concat(out)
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
