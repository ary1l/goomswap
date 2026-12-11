-- ashita.fs for the app: exists, get_directory (a folder's file names), create_directory, remove_dir. Windows calls through
-- LuaJIT FFI (no console window, unlike io.popen); elsewhere (tests) plain fallbacks.
local ffi = require('ffi')
local bit = require('bit')
local fs = {}

local function slashes(p) return (string.gsub(p, '/', '\\')) end

if jit.os == 'Windows' then
    pcall(ffi.cdef, [[
        typedef struct {
            uint32_t dwFileAttributes;
            uint32_t ftCreationTime[2], ftLastAccessTime[2], ftLastWriteTime[2];
            uint32_t nFileSizeHigh, nFileSizeLow, dwReserved0, dwReserved1;
            char cFileName[260];
            char cAlternateFileName[14];
        } GCC_WIN32_FIND_DATAA;
        void* FindFirstFileA(const char* name, GCC_WIN32_FIND_DATAA* data);
        int FindNextFileA(void* h, GCC_WIN32_FIND_DATAA* data);
        int FindClose(void* h);
        uint32_t GetFileAttributesA(const char* name);
        int CreateDirectoryA(const char* name, void* security);
        int RemoveDirectoryA(const char* name);
    ]])
    local k32 = ffi.C
    local INVALID_ATTR, DIR = 0xFFFFFFFF, 0x10
    local INVALID_HANDLE = ffi.cast('void*', -1)
    function fs.exists(path)
        local p = slashes(path):gsub('\\+$', '')
        return k32.GetFileAttributesA(p) ~= INVALID_ATTR
    end
    function fs.get_directory(folder, pattern)
        local out = {}
        local data = ffi.new('GCC_WIN32_FIND_DATAA')
        local base = slashes(folder)
        if not string.match(base, '\\$') then base = base .. '\\' end
        local h = k32.FindFirstFileA(base .. '*', data)
        if h == INVALID_HANDLE then return out end
        repeat
            local name = ffi.string(data.cFileName)
            if (name ~= '.') and (name ~= '..') and (bit.band(data.dwFileAttributes, DIR) == 0)
                and ((pattern == nil) or (string.match(name, pattern) ~= nil)) then
                out[#out + 1] = name
            end
        until k32.FindNextFileA(h, data) == 0
        k32.FindClose(h)
        return out
    end
    function fs.create_directory(path) return k32.CreateDirectoryA(slashes(path), nil) ~= 0 end
    -- an empty folder away (false while anything is in it)
    function fs.remove_dir(path) return k32.RemoveDirectoryA((slashes(path):gsub('\\+$', ''))) ~= 0 end
    -- the folders in a folder (names)
    function fs.get_dirs(folder)
        local out = {}
        local data = ffi.new('GCC_WIN32_FIND_DATAA')
        local base = slashes(folder)
        if not string.match(base, '\\$') then base = base .. '\\' end
        local h = k32.FindFirstFileA(base .. '*', data)
        if h == INVALID_HANDLE then return out end
        repeat
            local name = ffi.string(data.cFileName)
            if (name ~= '.') and (name ~= '..') and (bit.band(data.dwFileAttributes, DIR) ~= 0) then out[#out + 1] = name end
        until k32.FindNextFileA(h, data) == 0
        k32.FindClose(h)
        return out
    end
    -- when a file was last written (seconds, as os.time), or nil
    function fs.modified(path)
        local data = ffi.new('GCC_WIN32_FIND_DATAA')
        local h = k32.FindFirstFileA(slashes(path), data)
        if h == INVALID_HANDLE then return nil end
        k32.FindClose(h)
        local t = data.ftLastWriteTime[1] * 4294967296 + data.ftLastWriteTime[0] -- 100 ns since 1601 (UTC)
        return math.floor(t / 10000000 - 11644473600)
    end
else
    local function unix(p) return (string.gsub(p, '\\', '/')) end
    function fs.exists(path)
        return os.execute('test -e "' .. unix(path):gsub('"', '') .. '"') == 0
    end
    function fs.get_directory(folder, pattern)
        local out = {}
        local h = io.popen('ls -1Ap "' .. unix(folder):gsub('"', '') .. '" 2>/dev/null')
        if h == nil then return out end
        for name in h:lines() do
            if not string.match(name, '/$') and ((pattern == nil) or (string.match(name, pattern) ~= nil)) then
                out[#out + 1] = name
            end
        end
        h:close()
        return out
    end
    function fs.create_directory(path) return os.execute('mkdir -p "' .. unix(path):gsub('"', '') .. '"') == 0 end
    function fs.remove_dir(path) return os.remove((unix(path):gsub('/+$', ''))) ~= nil end
    function fs.get_dirs(folder)
        local out = {}
        local h = io.popen('ls -1Ap "' .. unix(folder):gsub('"', '') .. '" 2>/dev/null')
        if h == nil then return out end
        for name in h:lines() do
            local d = string.match(name, '^(.+)/$')
            if d then out[#out + 1] = d end
        end
        h:close()
        return out
    end
    function fs.modified(path)
        local h = io.popen('stat -c %Y "' .. unix(path):gsub('"', '') .. '" 2>/dev/null')
        if h == nil then return nil end
        local t = tonumber(h:read('*l') or '')
        h:close()
        return t
    end
end

return fs
