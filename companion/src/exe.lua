-- The app's own exe: its name and folder (Windows: GetModuleFileNameA), and the hand-over from the old name.
-- The app was GoomSuite.exe (before that GoomSwap.exe); it is MeebSuite.exe now. Releases carry both (the same
-- build), because the updater of an app from before the rename restarts GoomSuite.exe: that one, finding
-- MeebSuite.exe beside it, starts MeebSuite.exe and closes (conf.lua: then without a window), so old shortcuts and
-- pinned icons keep working. A GoomSwap.exe left from before is deleted.
local ffi = require('ffi')

local X = { NEW = 'MeebSuite.exe', OLD = 'GoomSuite.exe', GONE = { 'GoomSwap.exe', 'MeebSwap.exe' },
    name = 'MeebSuite.exe', dir = nil }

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

local function here(name)
    local f = io.open(X.dir .. '\\' .. name, 'rb')
    if f == nil then return false end
    f:close()
    return true
end

-- started under the old name (GoomSuite.exe) with MeebSuite.exe beside it
function X.Forward()
    if (X.dir == nil) or (string.lower(X.name) ~= string.lower(X.OLD)) then return false end
    return here(X.NEW)
end

-- start an exe in the app's folder; false when it could not
function X.Start(name)
    if (jit.os ~= 'Windows') or (X.dir == nil) then return false end
    local ok, r = pcall(function()
        return ffi.load('shell32').ShellExecuteA(nil, 'open', X.dir .. '\\' .. name, nil, X.dir, 1)
    end)
    -- (ShellExecute: 32 or less is an error)
    return ok and (tonumber(ffi.cast('intptr_t', r)) > 32)
end

-- deletes GoomSwap.exe (the name before GoomSuite.exe) beside this app; true when it is gone (or was never there).
-- It fails while that one still runs: try again a little later. GoomSuite.exe stays (it hands over; releases ship it).
function X.RemoveOld()
    if X.dir == nil then return true end
    local all = true
    for _, name in ipairs(X.GONE) do
        if here(name) then all = (os.remove(X.dir .. '\\' .. name) ~= nil) and all end
    end
    return all
end

-- One app at a time (dev 12-16): a named mutex held for as long as this app runs (Windows frees it when the process
-- ends). Another app holding it: wait up to ms for it to end (an update's restart starts the new app while the old one
-- closes), then false. Not Windows, or the call fails: true (nothing stops the app).
function X.Single(ms)
    if jit.os ~= 'Windows' then return true end
    local ok, mine = pcall(function()
        pcall(ffi.cdef, [[
            void* CreateMutexA(void* attr, int owner, const char* name);
            uint32_t WaitForSingleObject(void* h, uint32_t ms);
        ]])
        local k = ffi.load('kernel32')
        local h = k.CreateMutexA(nil, 0, 'Local\\MeebSuiteApp')
        if h == nil then return true end
        X.mutex = h -- (kept: the handle lives as long as the app)
        local r = k.WaitForSingleObject(h, ms or 0)
        return (r == 0) or (r == 0x80) -- WAIT_OBJECT_0, WAIT_ABANDONED (the other app ended without letting go)
    end)
    return (not ok) or mine
end

-- A box saying another app is open (this one has no window).
function X.Tell(text)
    if jit.os ~= 'Windows' then return end
    pcall(function()
        pcall(ffi.cdef, 'int MessageBoxA(void* w, const char* text, const char* caption, unsigned int type);')
        ffi.load('user32').MessageBoxA(nil, text, 'MeebSuite', 0x40) -- MB_ICONINFORMATION
    end)
end

return X
