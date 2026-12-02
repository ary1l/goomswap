-- luajit tests/run.lua [pattern]: every tests/*_test.lua (or those matching pattern), from the repo root.
package.path = './?.lua;' .. package.path
local pattern = arg and arg[1]
local files = {}
local p = io.popen('ls tests/*_test.lua 2>/dev/null')
for f in p:lines() do
    if (pattern == nil) or string.find(f, pattern, 1, true) then files[#files + 1] = f end
end
p:close()
local passed, failed = 0, 0
for _, f in ipairs(files) do
    package.loaded['tests.lib'] = nil
    local T = require('tests.lib')
    local chunk, err = loadfile(f)
    if chunk == nil then
        print('FAIL ' .. f .. ': ' .. err); failed = failed + 1
    else
        local ok, why = pcall(chunk)
        if not ok then print('FAIL ' .. f .. ' (loading): ' .. tostring(why)); failed = failed + 1 end
        for _, c in ipairs(T.cases) do
            T.notes = {}
            local cok, cerr = xpcall(c.fn, debug.traceback)
            if cok then
                passed = passed + 1
                print('ok   ' .. f .. ': ' .. c.name .. ((#T.notes > 0) and ('  (' .. table.concat(T.notes, '; ') .. ')') or ''))
            else
                failed = failed + 1
                print('FAIL ' .. f .. ': ' .. c.name .. '\n     ' .. tostring(cerr):gsub('\n', '\n     '))
            end
        end
    end
end
print(string.format('%d passed, %d failed', passed, failed))
os.exit((failed == 0) and 0 or 1)
