-- luajit tests/run.lua [pattern]: every tests/*_test.lua (or those whose path holds pattern), from the repo root.
-- Each file runs in its own luajit (the engine tests stand in for Ashita with globals), this one adds them up.
package.path = './?.lua;' .. package.path
local write = io.write

local function run_one(file)
    local T = require('tests.lib')
    local chunk, err = loadfile(file)
    if chunk == nil then write('FAIL ', file, ': ', err, '\n'); return 0, 1 end
    local ok, why = pcall(chunk)
    if not ok then write('FAIL ', file, ' (loading): ', tostring(why), '\n'); return 0, 1 end
    local passed, failed = 0, 0
    for _, c in ipairs(T.cases) do
        T.notes = {}
        local cok, cerr = xpcall(c.fn, debug.traceback)
        if cok then
            passed = passed + 1
            write('ok   ', file, ': ', c.name, (#T.notes > 0) and ('  (' .. table.concat(T.notes, '; ') .. ')') or '', '\n')
        else
            failed = failed + 1
            write('FAIL ', file, ': ', c.name, '\n     ', (string.gsub(tostring(cerr), '\n', '\n     ')), '\n')
        end
    end
    return passed, failed
end

if arg[1] == '--one' then
    local p, f = run_one(arg[2])
    write(string.format('#%d %d\n', p, f))
    os.exit(0)
end

local pattern = arg[1]
local passed, failed = 0, 0
local list = io.popen('ls tests/*_test.lua 2>/dev/null')
for file in list:lines() do
    if (pattern == nil) or string.find(file, pattern, 1, true) then
        local p = io.popen('luajit tests/run.lua --one ' .. file .. ' 2>&1')
        local counted = false
        for line in p:lines() do
            local a, b = string.match(line, '^#(%d+) (%d+)$')
            if a then
                passed, failed, counted = passed + tonumber(a), failed + tonumber(b), true
            else
                write(line, '\n')
            end
        end
        p:close()
        if not counted then write('FAIL ', file, ': crashed\n'); failed = failed + 1 end
    end
end
list:close()
write(string.format('%d passed, %d failed\n', passed, failed))
os.exit((failed == 0) and 0 or 1)
