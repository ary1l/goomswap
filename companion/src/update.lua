-- The app's updater: GoomSwap's newest release on GitHub (ary1l/goomswap, releases/latest: its tag and its zip),
-- checked at start and every 6 hours (off: the Log's checkbox; update.txt in the app's save folder). Update: the zip
-- is downloaded, then its common\ and examples\ go into each Ashita install the app knows (the characters' games; the
-- files they replace kept in luashitacast\goomswap-backup\<old version>\), connected games reload, and the app's own
-- files (companion\app\) are swapped: a running exe can't be written, but it can be renamed (<name>.old, removed at
-- the next start), then the new one starts and this one closes.
-- Downloads run in a thread (the window keeps drawing): urlmon's URLDownloadToFileA on Windows (no console window),
-- else curl. The zip is read with LÖVE's own (love.filesystem.mount), nothing to install.
local ffi = require('ffi')

local U = {}
local API = 'https://api.github.com/repos/ary1l/goomswap/releases/latest'
local ZIP = '^https://github%.com/ary1l/goomswap/releases/download/[%w%._%-]+/[%w%._%-]+%.zip$'
local EVERY = 6 * 3600
local fs, H -- shim.fs, the app's helpers: installs() -> { root }, note(text, bad), reload(root), busy() -> why or nil,
-- closeLink()

U.state = 'idle' -- idle, checking, downloading, installing, failed
U.latest = nil -- { tag, version, url, page }
U.err = nil
U.appVersion = nil
local checkAt, job = 3, nil -- the first check 3 s after start; the running download
local auto = true

-- '0.9.10' > '0.9.4'; 'v0.9.4' = '0.9.4'; nil when it isn't one
local function parts(v)
    if type(v) ~= 'string' then return nil end
    local out = {}
    for n in string.gmatch(v, '%d+') do out[#out + 1] = tonumber(n) end
    return (#out > 0) and out or nil
end
function U.Newer(a, b) -- a newer than b
    local x, y = parts(a), parts(b)
    if (x == nil) or (y == nil) then return false end
    for i = 1, math.max(#x, #y) do
        local p, q = x[i] or 0, y[i] or 0
        if p ~= q then return p > q end
    end
    return false
end

local function save_dir() return love.filesystem.getSaveDirectory() .. '/' end
local function native(p) return (jit.os == 'Windows') and (string.gsub(p, '/', '\\')) or p end
local function read(path)
    local f = io.open(path, 'rb')
    if f == nil then return nil end
    local s = f:read('*a')
    f:close()
    return s
end
local function write(path, data)
    local f = io.open(path, 'wb')
    if f == nil then return false end
    local ok = f:write(data) ~= nil
    return f:close() and ok
end
local function version_in(text) return text and string.match(text, "gcinclude%.Version = '([^']+)'") or nil end
function U.CommonVersion(root) -- an Ashita folder's GoomSwap (common\gcinclude.lua), or nil
    return version_in(read(root .. 'config/addons/luashitacast/common/gcinclude.lua'))
end

local THREAD = [[
local url, out, ch = ...
require('love.thread')
local ffi = require('ffi')
local ok, err = false, nil
if jit.os == 'Windows' then
    pcall(ffi.cdef, 'long URLDownloadToFileA(void* c, const char* url, const char* file, unsigned long r, void* cb);')
    pcall(ffi.cdef, 'int DeleteUrlCacheEntryA(const char* url);')
    pcall(function() ffi.load('wininet').DeleteUrlCacheEntryA(url) end) -- (never an old copy from the cache)
    local okl, um = pcall(ffi.load, 'urlmon')
    if okl then
        local r = um.URLDownloadToFileA(nil, url, out, 0, nil)
        ok = (r == 0)
        if not ok then err = string.format('error 0x%08X', require('bit').band(r, 0xFFFFFFFF)) end
    end
end
if not ok then
    local r = os.execute(string.format('curl -fsSL --max-time 300 -o "%s" "%s"', out, url))
    ok = (r == 0) or (r == true)
    if not ok then err = err or 'curl failed' end
end
love.thread.getChannel(ch):push({ ok = ok, err = err })
]]
local function fetch(url, name, done)
    love.filesystem.createDirectory('update')
    love.filesystem.remove('update/' .. name)
    local ch = 'gs_update_' .. name
    love.thread.getChannel(ch):clear()
    local t = love.thread.newThread(THREAD)
    t:start(url, native(save_dir() .. 'update/' .. name), ch)
    job = { thread = t, ch = ch, done = done, name = name }
end

function U.Init(fsShim, helpers, version)
    fs, H, U.appVersion = fsShim, helpers, version
    auto = (love.filesystem.read('update.txt') or ''):match('^off') == nil
    -- what the last update renamed out of the way (the app's own files, in use then)
    local dir = love.filesystem.isFused() and love.filesystem.getSourceBaseDirectory() or nil
    if dir ~= nil then
        for _, f in ipairs(fs.get_directory(dir, '%.old$')) do os.remove(dir .. '/' .. f) end
    end
end
function U.Auto() return auto end
function U.SetAuto(on)
    auto = on
    love.filesystem.write('update.txt', on and 'on\n' or 'off\n')
end

function U.Check()
    if (job ~= nil) or (U.state == 'installing') then return end
    U.state, U.err = 'checking', nil
    fetch(API, 'latest.json', function(ok, err)
        U.state = 'idle'
        local text = ok and love.filesystem.read('update/latest.json') or nil
        local tag = text and string.match(text, '"tag_name"%s*:%s*"([^"]+)"')
        local url = nil
        for u in string.gmatch(text or '', '"browser_download_url"%s*:%s*"([^"]+)"') do
            if string.match(u, ZIP) then url = u break end
        end
        if (tag == nil) or (url == nil) then
            U.err = ok and 'the release page did not read' or ('no answer from GitHub (' .. tostring(err) .. ')')
            return
        end
        U.latest = { tag = tag, version = string.gsub(tag, '^v', ''), url = url,
            page = string.match(text, '"html_url"%s*:%s*"(https://github%.com/ary1l/goomswap/releases/tag/[^"]+)"') }
    end)
end

-- what an update would change: the app (newer release) and the installs whose common\ is older; nil when nothing
function U.Pending()
    local l = U.latest
    if l == nil then return nil end
    local out = { app = U.Newer(l.version, U.appVersion or '0'), roots = {} }
    for _, root in ipairs(H.installs()) do
        local v = U.CommonVersion(root)
        if (v == nil) or U.Newer(l.version, v) then out.roots[#out.roots + 1] = { root = root, version = v } end
    end
    if (not out.app) and (#out.roots == 0) then return nil end
    return out
end

-- every file of a folder in the mounted zip into dir (old files there copied to backup first, when given)
local function copy_folder(from, dir, backup)
    if not fs.exists(dir) then fs.create_directory(dir) end
    local n = 0
    for _, name in ipairs(love.filesystem.getDirectoryItems(from)) do
        local info = love.filesystem.getInfo(from .. '/' .. name)
        if (info ~= nil) and (info.type == 'file') then
            local data = love.filesystem.read(from .. '/' .. name)
            local old = read(dir .. name)
            if old ~= data then
                if (backup ~= nil) and (old ~= nil) then
                    if not fs.exists(backup) then fs.create_directory(backup) end
                    write(backup .. name, old)
                end
                if not write(dir .. name, data) then error('could not write ' .. dir .. name) end
                n = n + 1
            end
        end
    end
    return n
end

-- the app's own files: changed ones renamed away (in use), the new ones written; true when the exe changed
local function swap_app(from, dir)
    local exe = false
    for _, name in ipairs(love.filesystem.getDirectoryItems(from)) do
        local data = love.filesystem.read(from .. '/' .. name)
        local path = dir .. '/' .. name
        local old = read(path)
        if (data ~= nil) and (old ~= data) then
            if old ~= nil then
                os.remove(path .. '.old')
                if not os.rename(path, path .. '.old') then error('could not move ' .. name .. ' (in use?)') end
            end
            if not write(path, data) then
                if old ~= nil then os.rename(path .. '.old', path) end
                error('could not write ' .. path)
            end
            if string.match(string.lower(name), '%.exe$') then exe = true end
        end
    end
    return exe
end

local function restart(dir)
    local exe = native(dir .. '/GoomSwap.exe')
    if H.closeLink ~= nil then pcall(H.closeLink) end -- (the new app takes the port)
    if jit.os == 'Windows' then
        pcall(ffi.cdef, 'void* ShellExecuteA(void* w, const char* op, const char* file, const char* params,'
            .. ' const char* dir, int show);')
        local ok = pcall(function() ffi.load('shell32').ShellExecuteA(nil, 'open', exe, nil, native(dir), 1) end)
        if not ok then return false end
    end
    love.event.quit()
    return true
end

local function install()
    local l = U.latest
    local fd = love.filesystem.newFileData('update/goomswap.zip')
    if not love.filesystem.mount(fd, 'goomswap-update.zip', 'gsupdate') then error('the download is not a zip') end
    local ok, err = pcall(function()
        local v = version_in(love.filesystem.read('gsupdate/common/gcinclude.lua'))
        if v ~= l.version then error('the zip holds ' .. tostring(v) .. ', not ' .. l.version) end
        local pend = U.Pending() or { roots = {} }
        for _, r in ipairs(pend.roots) do
            local lac = r.root .. 'config/addons/luashitacast/'
            local backup = lac .. 'goomswap-backup/'
            if not fs.exists(backup) then fs.create_directory(backup) end
            backup = backup .. (r.version or 'unknown') .. '/'
            if not fs.exists(backup) then fs.create_directory(backup) end
            local n = copy_folder('gsupdate/common', lac .. 'common/', backup .. 'common/')
            n = n + copy_folder('gsupdate/examples', lac .. 'examples/', backup .. 'examples/')
            H.note(string.format('%s: GoomSwap %s (%d files; the old ones in goomswap-backup\\%s).', r.root,
                l.version, n, r.version or 'unknown'), false)
            H.reload(r.root)
        end
        local dir = love.filesystem.isFused() and love.filesystem.getSourceBaseDirectory() or nil
        if pend.app and (dir ~= nil) then
            if swap_app('gsupdate/companion/app', dir) then
                H.note('The app is updated: it starts again.', false)
                if not restart(dir) then H.note('Start GoomSwap.exe again to use the new app.', true) end
            end
        elseif pend.app then
            H.note('Run from source: update the app\'s files with git.', false)
        end
    end)
    love.filesystem.unmount(fd)
    if not ok then error(err, 0) end
end

function U.Update()
    if (U.latest == nil) or (job ~= nil) then return end
    local why = H.busy()
    if why ~= nil then H.note(why, true) return end
    U.state, U.err = 'downloading', nil
    fetch(U.latest.url, 'goomswap.zip', function(ok, err)
        if not ok then
            U.state, U.err = 'failed', 'download: ' .. tostring(err)
            return
        end
        U.state = 'installing'
        local fine, e = pcall(install)
        U.state = fine and 'idle' or 'failed'
        U.err = (not fine) and tostring(e) or nil
        if not fine then H.note('Update: ' .. U.err, true) end
    end)
end

-- once a frame: a finished download's answer; the next check when it's due
function U.Poll()
    if job ~= nil then
        local r = love.thread.getChannel(job.ch):pop()
        local terr = job.thread:getError()
        if (r ~= nil) or (terr ~= nil) then
            local done = job.done
            job = nil
            done(r ~= nil and r.ok, (r ~= nil) and r.err or terr)
        end
        return
    end
    local t = love.timer.getTime()
    if auto and (t >= checkAt) then
        checkAt = t + EVERY
        U.Check()
    end
end

return U
