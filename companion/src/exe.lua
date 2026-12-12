-- The app's own exe: its name and folder (Windows: GetModuleFileNameA). The app was GoomSwap.exe; it is
-- GoomSuite.exe now, and a GoomSwap.exe left beside it is deleted.
local ffi = require('ffi')

local X = { NEW = 'GoomSuite.exe', OLD = 'GoomSwap.exe', name = 'GoomSuite.exe', dir = nil }

if jit.os == 'Windows' then
    pcall(ffi.cdef, 'uint32_t GetModuleFileNameA(void* module, char* buf, uint32_t size);')
    pcall(function()
        local buf = ffi.new('char[1024]')
        local n = ffi.C.GetModuleFileNameA(nil, buf, 1024)
        if (n > 0) and (n < 1024) then
            local dir, name = string.match(ffi.string(buf, n), '^(.*)[\\/]([^\\/]+)$')
            if dir ~= nil then X.dir, X.name = dir, name end
        end
    end)
end

-- deletes GoomSwap.exe beside GoomSuite.exe; true when it is gone (or was never there). It fails while that one
-- still runs (an old shortcut's GoomSwap.exe starting this one, then closing): try again a little later.
function X.RemoveOld()
    if (X.dir == nil) or (string.lower(X.name) ~= string.lower(X.NEW)) then return true end
    local path = X.dir .. '\\' .. X.OLD
    local f = io.open(path, 'rb')
    if f == nil then return true end
    f:close()
    return os.remove(path) ~= nil
end

return X
