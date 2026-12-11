-- The app's own exe: its name and folder (Windows: GetModuleFileNameA), and the hand-over from the old name.
-- The app was GoomSwap.exe; it is GoomSuite.exe now. Releases carry both (the same build), because the updater
-- of an app from before the rename restarts GoomSwap.exe: that one, finding GoomSuite.exe beside it, starts
-- GoomSuite.exe and closes (conf.lua: then without a window), so old shortcuts keep working.
local ffi = require('ffi')

local X = { NEW = 'GoomSuite.exe', OLD = 'GoomSwap.exe', name = 'GoomSuite.exe', dir = nil }

if jit.os == 'Windows' then
    pcall(ffi.cdef, 'uint32_t GetModuleFileNameA(void* module, char* buf, uint32_t size);')
    pcall(ffi.cdef, 'void* ShellExecuteA(void* w, const char* op, const char* file, const char* params,'
        .. ' const char* dir, int show);')
    pcall(function()
        local buf = ffi.new('char[1024]')
        local n = ffi.C.GetModuleFileNameA(nil, buf, 1024)
        if (n > 0) and (n < 1024) then
            local dir, name = string.match(ffi.string(buf, n), '^(.*)[\\/]([^\\/]+)$')
            if dir ~= nil then X.dir, X.name = dir, name end
        end
    end)
end

-- started under the old name with the new exe beside it
function X.Forward()
    if (X.dir == nil) or (string.lower(X.name) ~= string.lower(X.OLD)) then return false end
    local f = io.open(X.dir .. '\\' .. X.NEW, 'rb')
    if f == nil then return false end
    f:close()
    return true
end

-- start an exe in the app's folder; false when it could not
function X.Start(name)
    if (jit.os ~= 'Windows') or (X.dir == nil) then return false end
    return (pcall(function()
        ffi.load('shell32').ShellExecuteA(nil, 'open', X.dir .. '\\' .. name, nil, X.dir, 1)
    end))
end

return X
