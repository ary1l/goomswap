-- A small test runner: T.test(name, fn) records, run.lua runs every tests/*_test.lua with LuaJIT from the repo root.
local T = { cases = {}, notes = {} }

function T.test(name, fn) T.cases[#T.cases + 1] = { name = name, fn = fn } end

local function fail(msg, level) error(msg or 'failed', (level or 1) + 1) end
function T.ok(v, msg) if not v then fail(msg or 'expected a true value', 2) end end
function T.no(v, msg) if v then fail(msg or ('expected no value, got ' .. tostring(v)), 2) end end
function T.eq(a, b, msg)
    if a ~= b then fail((msg and (msg .. ': ') or '') .. 'expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end
function T.note(text) T.notes[#T.notes + 1] = text end

-- A repo file run as a chunk (LuaAshitacast's gFunc.LoadFile does the same), with optional extra arguments.
function T.load(path, ...)
    local chunk = assert(loadfile(path))
    return chunk(...)
end

return T
