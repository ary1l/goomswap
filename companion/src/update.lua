-- The app's updater: the newest GitHub release of MeebSwap (ary1l/meebswap: its zip) and of MeebUI (ary1l/meebui: its
-- tag's source zip), checked at start and every hour (Home > Updates: 15 minutes to 12 hours) (off: Home's or the Log's checkbox; update.txt in the app's
-- save folder). Update downloads what is newer and puts it in each Ashita folder the app knows (the characters'
-- games), the files it replaces kept first:
--   MeebSwap: common\ and examples\ into config\addons\luashitacast\ (old ones: luashitacast\meebswap\backup\<old>\),
--     then /lac reload; and the app's own files (companion\app\): renamed away (<name>.old, removed at the next
--     start), or, the running exe (it can't be renamed), written as <name>.new and moved in by a hidden script once
--     this app has closed; then the new app starts.
--   MeebUI (only where addons\meebui\meebui.lua is): the addon into addons\meebui\ (its scripts\ left out; old files:
--     config\addons\meebui\backup\<old>\), then /addon reload MeebUI. With MeebSwap updated too, that waits for the
--     game's new MeebSwap (the one that lets the app send it): once the game's link says it loaded after the update.
--     Kept across the app's restart (update_later.txt).
-- Downloads run in a thread (the window keeps drawing): urlmon's URLDownloadToFileA on Windows (no console window),
-- else curl. Zips are read with LÖVE's own (love.filesystem.mount), nothing to install.
local ffi = require('ffi')
local verify = require('verify') -- (digests and signatures: verify.lua)

local U = {}
-- The owner's public signing key (ECDSA P-256, X and Y: 128 hex digits; companion/build/sign.sh keygen prints it).
-- Set: a MeebSwap or MeebUI release (not dev or alpha builds) is put in only with its goomsuite-manifest.txt signed by
-- that key, every file checked against it. '' until the key is made: releases go in unsigned, as before.
U.SIGN_KEY = '6b2dcfb3d4b39e93cd2771542277737acf0cb095deecae0c79c40534e21abf1087aabedaa4221ed391f3602daf6653d4f0a1732b613e64adf851e590ee295a58'
-- the choices for how often to check, in minutes (update.txt). Not under 15: each check asks GitHub about 3 times,
-- and GitHub answers 60 an hour to one address without a login
local EVERY = { 15, 30, 60, 180, 360, 720 }
local LATER_FOR = 15 * 60 -- a reload waiting for its game's new MeebSwap: given up after 15 minutes
local fs, H -- shim.fs, the app's helpers: installs() -> { root }, chars(root) -> { { key, online, loadedAt, send } },
-- note(text, bad), busy() -> why or nil, closeLink()

U.state = 'idle' -- idle, checking, downloading, installing, failed
U.latest = {} -- source key -> { tag, version, url, page }
U.err = nil
U.appVersion = nil
local checkAt, job, queue = 3, nil, {} -- the first check 3 s after start; the running download; the ones waiting
local auto, every, autoInstall = true, 60, false -- check on its own; every <minutes>; install what it finds
local autoRun = false -- this check was the timed one (installs on its own if autoInstall)
local dev = false -- dev builds (U.SetDev)
local alpha = false -- alpha builds (U.SetAlpha; the owner's: the alpha branch, before dev; implies dev)
local later = {} -- { root, cmd, after, till, done = { char key }, held } (held: an automatic install's, sent on
-- U.ReleaseHeld: a reload in the middle of a fight is not wanted)
local holding = false -- installing automatically: the reloads are held
-- what a folder is to get though it isn't there yet (setup's "also meebui"): 'key\troot' lines in want.txt
local wanted = {}
local function want_key(key, root) return key .. '\t' .. string.lower(root) end
function U.Wanted(key, root) return wanted[want_key(key, root)] == true end
function U.Want(key, root, on)
    wanted[want_key(key, root)] = on and true or nil
    local out = {}
    for k in pairs(wanted) do out[#out + 1] = k end
    love.filesystem.write('want.txt', table.concat(out, '\n') .. '\n')
end

-- every game folder the app knows: wanted (on) or not (off); and whether any has it (in, or wanted)
function U.WantAll(key, on)
    for _, root in ipairs(H.installs()) do U.Want(key, root, on) end
end
function U.HasAny(key)
    local src = U.SRC[key]
    if src == nil then return false end
    for _, root in ipairs(H.installs()) do if src.present(root) then return true end end
    return false
end

-- an addon source's state for Home: { latest = version or nil, roots = { { root, version or nil } } } for every game
-- folder that has it (or wants it)
function U.Status(key)
    local src = U.SRC[key]
    local out = { latest = U.latest[key] and U.latest[key].version or nil, roots = {} }
    if src == nil then return out end
    for _, root in ipairs(H.installs()) do
        if src.present(root) then out.roots[#out.roots + 1] = { root = root, version = src.installed(root) } end
    end
    return out
end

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
local function gc_version(text) return text and string.match(text, "gcinclude%.Version = '([^']+)'") or nil end
local function addon_version(text) return text and string.match(text, "addon%.version%s*=%s*'([^']+)'") or nil end
-- MeebUI's folder name there: 'meebui' (addons\meebui\meebui.lua), or 'goomui' while only the goomui it was (to
-- 0.99.1) is there. Its pictures, icons and config go by it until MeebUI is put in.
local function ui_name(root)
    if (not fs.exists(root .. 'addons/meebui/meebui.lua')) and fs.exists(root .. 'addons/goomui/goomui.lua') then return 'goomui' end
    return 'meebui'
end
-- MeebUI's icons: the version of MeebUI's set the app put in (icons\source.txt), 'own' for icons put there by hand
-- (never replaced), nil for none
local iconsSeen = {} -- root -> { at, v }: a folder listing is kept 10 s (asked each frame while Set up shows)
local function icons_version(root)
    local d = root .. 'config/addons/' .. ui_name(root) .. '/icons/'
    local v = string.match(read(d .. 'source.txt') or '', '^goomui%-icons ([%w%.]+)')
    if v ~= nil then return v end
    local c, t = iconsSeen[root], os.time()
    if (c ~= nil) and (t - c.at < 10) then return c.v end
    v = nil
    for _, sub in ipairs({ 'spells', 'abilities', 'weaponskills' }) do
        if (v == nil) and (#fs.get_directory(d .. sub, '%.png$') > 0) then v = 'own' end
    end
    iconsSeen[root] = { at = t, v = v }
    return v
end

-- MeebUI's pictures there: assets\version.txt; set 1 without it (MeebUI shipped it in its own zip up to 0.98.0.7)
local function assets_version(root)
    local d = root .. 'addons/' .. ui_name(root) .. '/assets/'
    local v = string.match(read(d .. 'version.txt') or '', '^%s*([%w%.]+)')
    if v ~= nil then return v end
    if fs.exists(d .. 'minimap/100_0.jpgs') then return '1' end
    return nil
end

-- Tourist's pictures there (MeebUI's Tourist): assets\tourist\version.txt, which the app writes; nil without it
local function tourist_version(root)
    return string.match(read(root .. 'addons/' .. ui_name(root) .. '/assets/tourist/version.txt') or '', '^%s*([%w%.]+)')
end
-- MeebUI there: meebui, or the goomui it was (to 0.99.1; addons\goomui\goomui.lua)
local function has_goomui(root)
    return U.Wanted('goomui', root) or fs.exists(root .. 'addons/meebui/meebui.lua') or fs.exists(root .. 'addons/goomui/goomui.lua')
end

-- == GitHub names. Each list: MeebSuite's name first (renamed 12-16: org meebSuite, ary1l/meebSwap, ary1l/MeebUI,
-- meebswap-dev, meebui-dev), then the goom-era one (what an app from before 0.99.8 knows). The app asks the first and,
-- when GitHub has no such repo (404), the next; links and signed lists may name any of them. GitHub redirects a
-- renamed repo's links and API, but after an org rename its old name's API answers 404 (GitHub docs, renaming an
-- organization). Lower case (matched against lowered links; GitHub's own spelling has capitals). ==
local NAMES = {
    -- (the private dev repos' owner, MeebSuite since 12-16. Not the old GoomSuite: its API answers 404 since the rename
    -- and the name is free for anyone, so a 404 from MeebSuite (a key without access) must not fall through to an
    -- unsigned dev / alpha build from whoever takes it.)
    orgs = { 'meebsuite' },
    goomswap = { 'ary1l/meebswap', 'ary1l/goomswap' }, goomui = { 'ary1l/meebui', 'ary1l/goomui' },
    ['goomswap-dev'] = { 'meebswap-dev', 'goomswap-dev' }, ['goomui-dev'] = { 'meebui-dev', 'goomui-dev' },
}
U.NAMES = NAMES
local function esc(s) return (string.gsub(s, '[%%%.%-%+%*%?%^%$%(%)%[%]]', '%%%0')) end
-- every private dev repo name: 'org/repo', new first
local function dev_repos(dev)
    local t = {}
    for _, o in ipairs(NAMES.orgs) do for _, r in ipairs(NAMES[dev]) do t[#t + 1] = o .. '/' .. r end end
    return t
end
-- a release source's links, one per name: api (asked in order), signed / asset / page / devAsset / alphaAsset (any
-- matches), archive / tree (the answering repo's)
local function named(src, pub, dev, zip)
    src.repos = NAMES[pub]
    src.repo = src.repos[1]
    src.api, src.signed, src.page, src.archives = {}, {}, {}, {}
    if zip then src.asset = {} end
    for _, r in ipairs(src.repos) do
        local e = esc(r)
        src.api[#src.api + 1] = 'https://api.github.com/repos/' .. r .. '/releases/latest'
        -- the signed list under its old name or MeebSuite's (goomsuite- / meebsuite-manifest.txt and .sig); captures: name, ext
        src.signed[#src.signed + 1] = '^https://github%.com/' .. e .. '/releases/download/[%w%._%-]+/(%a+suite)%-manifest%.(%a+)$'
        src.page[#src.page + 1] = '^https://github%.com/' .. e .. '/releases/tag/'
        src.archives[#src.archives + 1] = 'https://github.com/' .. r .. '/archive/refs/tags/%s.zip'
        if zip then src.asset[#src.asset + 1] = '^https://github%.com/' .. e .. '/releases/download/[%w%._%-]+/[%w%._%-]+%.zip$' end
    end
    src.devApi, src.alphaApi, src.devAsset, src.alphaAsset = {}, {}, {}, {}
    for _, r in ipairs(dev_repos(dev)) do
        local base = 'https://api.github.com/repos/' .. r .. '/contents/'
        src.devApi[#src.devApi + 1] = base .. 'release.json?ref=builds'
        src.alphaApi[#src.alphaApi + 1] = base .. 'release.json?ref=builds-alpha'
        local e = '^https://api%.github%.com/repos/' .. esc(r) .. '/contents/' .. esc(zip or pub)
        src.devAsset[#src.devAsset + 1] = e .. '%-dev%-[%w%.]+%.zip%?ref=builds$'
        src.alphaAsset[#src.alphaAsset + 1] = e .. '%-alpha%-[%w%.]+%.zip%?ref=builds%-alpha$'
    end
    return src
end
-- the first capture of s against any pattern in list (a string: that one), or nil
local function match_any(s, list)
    if type(list) == 'string' then return string.match(s, list) end
    for _, p in ipairs(list) do
        local c = string.match(s, p)
        if c ~= nil then return c end
    end
    return nil
end

local SOURCES = {
    named({ key = 'goomswap', name = 'MeebSwap', app = true, reload = '/lac reload',
        present = function(root) return fs.exists(root .. 'addons') end, -- (every game the app knows runs MeebSwap; a moved or deleted one is skipped)
        installed = function(root) return gc_version(read(root .. 'config/addons/luashitacast/common/gcinclude.lua')) end },
        'goomswap', 'goomswap-dev', 'goomswap'),
    -- (quiet: a failed check says nothing, as GitHub answers 404 while a project has no release; MeebSwap's says)
    named({ key = 'goomui', name = 'MeebUI', reload = '/addon reload meebui', quiet = true,
        present = function(root) return has_goomui(root) end,
        -- (meebui's version, else the goomui it replaces: a newer MeebUI is put in beside it, in addons\meebui\. The app
        -- from before MeebUI puts MeebUI's files in addons\goomui\ (with its goomui.lua, only for that app): none
        -- then, so MeebUI is put in its own folder.)
        installed = function(root)
            local v = addon_version(read(root .. 'addons/meebui/meebui.lua'))
            if (v ~= nil) or fs.exists(root .. 'addons/goomui/meebui.lua') then return v end
            return addon_version(read(root .. 'addons/goomui/goomui.lua'))
        end },
        'goomui', 'goomui-dev'),
    -- MeebUI's pictures (minimap art, Sheol floors, icons: about 70 MB), kept apart from its code on MeebUI's 'assets'
    -- branch so an update of the code is a small download; pinned to that branch's commit, every file checked against
    -- the digest (a new set: the commit, the digest and this version raised, its assets/version.txt the same). Put in addons\meebui\assets\ where MeebUI is.
    { key = 'assets', name = 'MeebUI pictures', reload = '/addon reload meebui',
        pinned = 'f0ef889bf8c7fe56e28f21f1eb5bb7cc63a84e11', version = '4', -- (the 'assets' branch's commit)
        digest = '788c43c70a89170938bc1843eb4f89184855b8788e0fd8f357025c471667c5f0', -- (manifest.py digest --top)
        archive = 'https://github.com/ary1l/meebui/archive/%s.zip',
        tree = 'https://github.com/ary1l/meebui/tree/%s',
        present = function(root) return has_goomui(root) end,
        installed = function(root) return assets_version(root) end },
    -- MeebUI Tourist's pictures (about 300 MB): straight from Bryenne's own repository (Bryenne-Sylph/tourist), at a
    -- fixed commit so they can't change under MeebUI; its data\ put in addons\meebui\assets\tourist\ with her
    -- ReadMe. Opt in (Home > Updates: Tourist pictures), where MeebUI is. Version: her addon's at that commit.
    { key = 'tourist', name = 'Tourist pictures', reload = '/addon reload meebui',
        pinned = '7fc18c9e8403fb785cff13bd99f5a91a5b98aaa6', version = '1.5',
        archive = 'https://github.com/Bryenne-Sylph/tourist/archive/%s.zip',
        tree = 'https://github.com/Bryenne-Sylph/tourist/tree/%s',
        present = function(root)
            return has_goomui(root) and (U.Wanted('tourist', root) or tourist_version(root) ~= nil)
        end,
        installed = tourist_version },
    -- Thorny's LuAshitacast (MIT), unchanged: the version MeebSwap is tested with (pinned to its tag's commit, every
    -- file checked against the digest: moved on by hand, here), from that commit's source zip. Never older over newer: a newer one there is left alone.
    { key = 'lac', name = 'LuAshitacast', reload = '/addon reload luashitacast',
        pinned = '7ed398edd3ebbdc8af86a79e5d3427da42e3a34a', version = '2.14', -- (tag v2.14's commit)
        digest = '951fa0c524dc7f35a9d6822a1546c3496d3fa720d45923ea7386fb2687c7f2e7', -- (manifest.py digest --top)
        archive = 'https://github.com/ThornyFFXI/LuAshitacast/archive/%s.zip',
        tree = 'https://github.com/ThornyFFXI/LuAshitacast/tree/%s',
        present = function(root) return fs.exists(root .. 'addons') end, -- (every MeebSwap game runs it; a moved or deleted one is skipped)
        installed = function(root) return addon_version(read(root .. 'addons/luashitacast/luashitacast.lua')) end },
    -- MeebUI's own icon set (64 px, refined: abilities, spells, weapon skills, misc, skillchains), the zip on MeebUI's
    -- pre-release 'icons' (a pre-release: GitHub's latest release stays MeebUI's own), pinned; version: the set's, in
    -- its source.txt (a new set: its zip replaced on that release, this and its digest raised). Put in where MeebUI has no icons,
    -- and over an older set of these; never over a set of one's own.
    { key = 'icons', name = 'MeebUI icons', reload = '/addon reload meebui',
        pinned = 'icons', version = '2',
        digest = '1aee3a5afabfccd987c7fba57365da41763abdc8dda495316fad80985766c81c', -- (manifest.py digest: the zip's root)
        archive = 'https://github.com/ary1l/meebui/releases/download/%s/goomui_icons.zip',
        tree = 'https://github.com/ary1l/meebui/releases/tag/%s',
        present = function(root) return has_goomui(root) end,
        installed = icons_version },
    -- DecentWarp (ary1l/decentwarp): no releases, its main branch is the release; the version is decentwarp.lua's
    -- addon.version there ('.18'). Put in where Home > Updates: DecentWarp is ticked (U.Want), kept up to date
    -- where it is in addons\decentwarp.
    { key = 'decentwarp', name = 'DecentWarp', reload = '/addon reload decentwarp', quiet = true,
        raw = 'https://raw.githubusercontent.com/ary1l/decentwarp/main/decentwarp.lua', branch = 'main',
        archive = 'https://github.com/ary1l/decentwarp/archive/refs/heads/%s.zip',
        tree = 'https://github.com/ary1l/decentwarp/tree/%s',
        present = function(root) return U.Wanted('decentwarp', root) or fs.exists(root .. 'addons/decentwarp/decentwarp.lua') end,
        installed = function(root) return addon_version(read(root .. 'addons/decentwarp/decentwarp.lua')) end },
}
U.SOURCES = SOURCES
U.SRC = {} -- by key: U.SRC.lac (the list's order is the check's, so never read it by number)
for _, s in ipairs(SOURCES) do U.SRC[s.key] = s end

-- '0.9.10' > '0.9.4'; 'v0.9.4' = '0.9.4'
local function parts(v)
    if type(v) ~= 'string' then return nil end
    local out = {}
    for n in string.gmatch(v, '%d+') do out[#out + 1] = tonumber(n) end
    return (#out > 0) and out or nil
end
-- MeebUI's releases before it took MeebSwap's version (0.98.0.2 on): older than any of these
local LEGACY = { goomui = { ['2.0'] = true, ['2.1'] = true, ['2.2'] = true } }
function U.Newer(a, b, key) -- a newer than b (key: the source, for its legacy versions)
    local old = LEGACY[key or '']
    if old ~= nil then
        if old[b] and not old[a] then return true end
        if old[a] and not old[b] then return false end
    end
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

-- == downloads: one at a time, in a thread ==
local THREAD = [=[
local url, out, ch, cfg, soft = ...
require('love.thread')
local ffi = require('ffi')
local ok, err = false, nil
-- curl with cmd's arguments: Windows 10 and 11's own curl.exe by its full path (never one beside the app or on the
-- PATH), no window; elsewhere the system's. Its exit code, or nil and why
local function curl(cmd)
    if jit.os ~= 'Windows' then
        local r = os.execute(cmd)
        return ((r == 0) or (r == true)) and 0 or 1
    end
    local exe = (os.getenv('SystemRoot') or 'C:\\Windows') .. '\\System32\\curl.exe'
    pcall(ffi.cdef, [[
typedef struct { uint32_t cb; void* r1; void* desk; void* title; uint32_t x, y, w, h, cx, cy, attr, flags;
    uint16_t show, r2; void* r3; void* in; void* out; void* err; } GS_SI;
typedef struct { void* process; void* thread; uint32_t pid, tid; } GS_PI;
int CreateProcessA(const char* app, char* cmd, void* pa, void* ta, int inherit, uint32_t flags, void* env,
    const char* dir, GS_SI* si, GS_PI* pi);
uint32_t WaitForSingleObject(void* h, uint32_t ms);
int GetExitCodeProcess(void* h, uint32_t* code);
int CloseHandle(void* h);]])
    local si, pi = ffi.new('GS_SI'), ffi.new('GS_PI')
    si.cb = ffi.sizeof('GS_SI')
    local buf = ffi.new('char[?]', #cmd + 1, cmd)
    if ffi.C.CreateProcessA(exe, buf, nil, nil, 0, 0x08000000, nil, nil, si, pi) == 0 then
        return nil, 'curl.exe did not start'
    end
    ffi.C.WaitForSingleObject(pi.process, 0xFFFFFFFF)
    local c = ffi.new('uint32_t[1]')
    ffi.C.GetExitCodeProcess(pi.process, c)
    ffi.C.CloseHandle(pi.thread)
    ffi.C.CloseHandle(pi.process)
    return c[0]
end
if cfg ~= '' then -- the private dev repos: curl with the tester key's headers (curl's config file: not on the command line)
    -- (soft: the key test, which reads GitHub's answer even when it says no)
    local code
    code, err = curl(string.format('curl %s --max-time 300 -K "%s" -o "%s" "%s"', soft and '-sSL' or '-fsSL', cfg, out, url))
    ok = (code == 0)
    if (not ok) and (err == nil) then
        err = (code == 22) and ('GitHub said no: the build was likely just replaced by a newer one (Check '
            .. 'now, then Update + reload all), or the tester key can\'t read MeebSuite\'s dev builds')
            or ('curl exit ' .. tostring(code))
    end
    love.thread.getChannel(ch):push({ ok = ok, err = err })
    return
end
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
    local code, e = curl(string.format('curl -fsSL --max-time 300 -o "%s" "%s"', out, url))
    ok = (code == 0)
    if not ok then err = err or e or ('curl exit ' .. tostring(code)) end
end
love.thread.getChannel(ch):push({ ok = ok, err = err })
]=]
-- the tester key (a GitHub fine-grained token, Contents read-only on MeebSuite's private dev repos): key.txt in the
-- app's save folder, on this PC only; sent only to api.github.com for MeebSuite's repos (the dev and alpha builds)
local key = nil
function U.Key()
    if key == nil then key = string.match(love.filesystem.read('key.txt') or '', '^%s*(%S+)') or '' end
    return key
end
function U.SetKey(k)
    key = string.match(k or '', '^%s*(%S+)') or ''
    U.keyTest = nil
    if key == '' then love.filesystem.remove('key.txt') else love.filesystem.write('key.txt', key .. '\n') end
end
local function keyed(url)
    if U.Key() == '' then return false end
    for _, o in ipairs(NAMES.orgs) do -- (meebSuite)
        if string.find(string.lower(url), '^https://api%.github%.com/repos/' .. esc(o) .. '/') then return true end
    end
    return false
end

local function start(q)
    love.filesystem.createDirectory('update')
    love.filesystem.remove('update/' .. q.name)
    local ch = 'gs_update_' .. q.name
    love.thread.getChannel(ch):clear()
    local t = love.thread.newThread(THREAD)
    local cfg = ''
    if q.cfg then -- (a POST: its headers and body file in curl's config file)
        love.filesystem.write('update/curl.cfg', q.cfg)
        cfg = native(save_dir() .. 'update/curl.cfg')
    elseif keyed(q.url) then -- (the key goes only to api.github.com, only for MeebSuite's repos)
        love.filesystem.write('update/curl.cfg', 'header = "Authorization: Bearer ' .. U.Key() .. '"\n'
            .. 'header = "Accept: application/vnd.github.raw+json"\nheader = "X-GitHub-Api-Version: 2022-11-28"\n')
        cfg = native(save_dir() .. 'update/curl.cfg')
    end
    t:start(q.url, native(save_dir() .. 'update/' .. q.name), ch, cfg, q.soft == true)
    job = { thread = t, ch = ch, done = q.done }
end
local function fetch(url, name, done, soft) queue[#queue + 1] = { url = url, name = name, done = done, soft = soft } end
-- urls (a list, or one): asked in order until one answers with something other than GitHub's Not Found (a repo under
-- a name it no longer has); done(ok, err, i): the last one asked
local function fetch_first(urls, name, done, soft)
    if type(urls) == 'string' then urls = { urls } end
    local i = 0
    local function nxt()
        i = i + 1
        fetch(urls[i], name, function(ok, err)
            local text = ok and love.filesystem.read('update/' .. name) or nil
            local missing = (not ok) or ((text ~= nil) and (string.find(text, '"Not Found"', 1, true) ~= nil))
            if missing and (urls[i + 1] ~= nil) then return nxt() end
            done(ok, err, i)
        end, soft)
    end
    nxt()
end

-- == bug reports: sent to MeebSuite's relay (a Cloudflare Worker: goomsuite-notes relay/bugreport), which opens a
-- GitHub issue. No account, no email. '' until the relay is up (then Home's Report a problem opens GitHub instead) ==
U.REPORT_URL = 'https://goomsuite-report.aryllcycle.workers.dev/report'
-- body: the report as JSON text; done(ok, words): ok and the issue's number, or why not
function U.Report(body, done)
    love.filesystem.createDirectory('update')
    love.filesystem.write('update/report.json', body)
    local file = string.gsub(native(save_dir() .. 'update/report.json'), '\\', '\\\\') -- (curl config: \\ for \)
    local cfg = 'request = "POST"\nheader = "Content-Type: application/json"\nheader = "X-GoomSuite: report-1"\n'
        .. 'data-binary = "@' .. file .. '"\n'
    queue[#queue + 1] = { url = U.REPORT_URL, name = 'report_answer.json', soft = true, cfg = cfg, done = function(ok, err)
        love.filesystem.remove('update/report.json')
        local text = ok and love.filesystem.read('update/report_answer.json') or nil
        love.filesystem.remove('update/report_answer.json')
        local n = text and tonumber(string.match(text, '"number"%s*:%s*(%d+)'))
        if n then return done(true, n) end
        done(false, (text and string.match(text, '"error"%s*:%s*"([^"]+)"')) or (ok and 'no answer' or tostring(err)))
    end }
end

-- == version info: at most once a day, after an update check, the relay is told which versions this PC runs (so the
-- owner can see who is on what). Sent: a random install ID made once here (id.txt), the app's, MeebSwap's and MeebUI's
-- versions, the channel (stable, dev or alpha) and the name typed on Home (blank: none); again the same day only when
-- one of those changed. Nothing else; the relay keeps no address. Off on Home (Send version info). ping.txt: 'on|off'
-- then the name ==
U.PING_URL = 'https://goomsuite-report.aryllcycle.workers.dev/ping'
local ping = nil -- { on, name } (read once)
local function ping_load()
    if ping ~= nil then return ping end
    local t = love.filesystem.read('ping.txt') or ''
    ping = { on = t:match('^off') == nil, name = t:match('^%a+\n([^\n]*)') or '' }
    return ping
end
local function ping_save() love.filesystem.write('ping.txt', (ping.on and 'on' or 'off') .. '\n' .. ping.name .. '\n') end
local function clean_name(n) -- (letters, digits, space, - _ . only; 24 at most: plain text in the JSON)
    n = string.gsub(n or '', '[^%w %-_%.]', '')
    return (string.gsub(string.sub(n, 1, 24), '^%s+', ''):gsub('%s+$', ''))
end
function U.PingOn() return ping_load().on end
function U.SetPingOn(on) ping_load().on = on; ping_save() end
function U.PingName() return ping_load().name end
function U.SetPingName(n)
    ping_load().name = clean_name(n)
    ping_save()
end
local function install_id()
    local id = string.match(love.filesystem.read('id.txt') or '', '^(%x+)')
    if (id == nil) or (#id ~= 32) then
        local t = {}
        for i = 1, 8 do t[i] = string.format('%04x', love.math.random(0, 0xFFFF)) end
        id = table.concat(t)
        love.filesystem.write('id.txt', id .. '\n')
    end
    return id
end
local function newest_installed(key) -- the newest version of an addon among this PC's game folders (nil: none)
    local best = nil
    for _, r in ipairs(U.Status(key).roots) do
        if (r.version ~= nil) and ((best == nil) or U.Newer(r.version, best, key)) then best = r.version end
    end
    return best
end
local function ping_due()
    if (U.PING_URL == '') or not ping_load().on or (H == nil) then return end
    local today = os.date('!%Y-%m-%d')
    local function q(v) return (v == nil) and 'null' or ('"' .. clean_name(v) .. '"') end
    local body = '{"id":"' .. install_id() .. '","app":' .. q(U.appVersion) .. ',"goomswap":' .. q(newest_installed('goomswap'))
        .. ',"goomui":' .. q(newest_installed('goomui')) .. ',"channel":"' .. (alpha and 'alpha' or (dev and 'dev' or 'stable'))
        .. '","name":' .. ((ping.name ~= '') and q(ping.name) or 'null') .. '}'
    local sent = today .. '\t' .. body -- (once a day, or again when something in it changed: an update, the name)
    if (love.filesystem.read('pinged.txt') or '') == sent then return end
    love.filesystem.createDirectory('update')
    love.filesystem.write('update/ping.json', body)
    local file = string.gsub(native(save_dir() .. 'update/ping.json'), '\\', '\\\\')
    local cfg = 'request = "POST"\nheader = "Content-Type: application/json"\nheader = "X-GoomSuite: ping-1"\n'
        .. 'data-binary = "@' .. file .. '"\n'
    queue[#queue + 1] = { url = U.PING_URL, name = 'ping_answer.json', soft = true, cfg = cfg, done = function(ok)
        love.filesystem.remove('update/ping.json')
        local text = ok and love.filesystem.read('update/ping_answer.json') or nil
        love.filesystem.remove('update/ping_answer.json')
        if text and string.find(text, '"ok"%s*:%s*true') then love.filesystem.write('pinged.txt', sent) end
    end }
end

-- == the tester key's test: asks GitHub for each private repo (not its builds: there may be none yet); U.keyTest = { state = 'testing' | 'ok' |
-- 'bad', text } (nil: not tested). GitHub's no: 401 Bad credentials (wrong, expired, deleted), 404 Not Found (the
-- key can't see that repo: wrong owner or repos, or MeebSuite's owner has not approved it yet) ==
U.keyTest = nil
U.OnKey = nil -- (the app's: function(ok, why) when a test ends)
local KEY_REPOS = { 'goomswap-dev', 'goomui-dev' }
function U.TestKey()
    if U.Key() == '' then U.keyTest = nil return end
    if (U.keyTest ~= nil) and (U.keyTest.state == 'testing') then return end
    U.keyTest = { state = 'testing', text = 'Testing the key with GitHub...' }
    local i = 0
    local function step()
        i = i + 1
        local repo = KEY_REPOS[i]
        if repo == nil then
            U.keyTest = { state = 'ok', text = 'Key works: it reads goomswap-dev and goomui-dev.' }
            if U.OnKey then pcall(U.OnKey, true) end
            U.Check()
            return
        end
        local urls = {}
        for _, r in ipairs(dev_repos(repo)) do urls[#urls + 1] = 'https://api.github.com/repos/' .. r end
        fetch_first(urls, 'keytest.json',
            function(ok, err)
                local text = ok and love.filesystem.read('update/keytest.json') or nil
                love.filesystem.remove('update/keytest.json')
                local full = text and string.match(string.lower(text), '"full_name"%s*:%s*"([^"]+)"')
                for _, r in ipairs(dev_repos(repo)) do
                    if full == r then return step() end
                end
                local why
                if not ok then why = 'no answer from GitHub (' .. tostring(err) .. ')'
                elseif string.find(text or '', 'Bad credentials', 1, true) then
                    why = 'GitHub does not know this key (mistyped, expired or deleted): make a new one'
                elseif string.find(text or '', 'Not Found', 1, true) then
                    why = 'the key can\'t see ' .. repo .. ': give it MeebSuite as owner and both repos, or wait for'
                        .. ' MeebSuite\'s owner to approve it'
                else
                    why = 'GitHub said: ' .. (string.match(text or '', '"message"%s*:%s*"([^"]+)"') or 'no')
                end
                U.keyTest = { state = 'bad', text = 'Key not working: ' .. why .. '.' }
                if U.OnKey then pcall(U.OnKey, false, why) end
            end, true)
    end
    step()
end

-- == the waiting reloads (kept across a restart) ==
local lockTill = 0 -- os.time(): the app's own reloads after an update are under way; Home's reload buttons wait
local function save_later()
    local out = {}
    for _, l in ipairs(later) do
        local done = {}
        for k in pairs(l.done) do done[#done + 1] = k end
        out[#out + 1] = table.concat({ l.root, l.cmd, l.after, l.till, table.concat(done, ','), l.held and 'held' or '' },
            '\t')
    end
    love.filesystem.write('update_later.txt', table.concat(out, '\n'))
end
local function load_later()
    for line in string.gmatch(love.filesystem.read('update_later.txt') or '', '[^\n]+') do
        local root, cmd, after, till, done, held = string.match(line,
            '^([^\t]+)\t([^\t]+)\t(%d+)\t(%d+)\t?([^\t]*)\t?([^\t]*)$')
        if root and ((held == 'held') or (tonumber(till) > os.time())) then
            local l = { root = root, cmd = cmd, after = tonumber(after), till = tonumber(till), done = {},
                held = (held == 'held') or nil }
            for k in string.gmatch(done or '', '[^,]+') do l.done[k] = true end
            later[#later + 1] = l
            if not l.held then lockTill = os.time() + 30 end -- (the app started again after its update: its reloads)
        end
    end
end
-- cmd to every game at root: now (after = 0), or once its link says it loaded at or after `after`
-- (one per folder and command: the same reload asked again before any game got it joins the one waiting, so a
-- folder with six characters' games is not sent it six times)
local function reload_later(root, cmd, after)
    lockTill = math.max(lockTill, os.time() + 30)
    for _, l in ipairs(later) do
        if (string.lower(l.root) == string.lower(root)) and (l.cmd == cmd) and (next(l.done) == nil) then
            l.after, l.till = math.max(l.after, after), os.time() + LATER_FOR
            l.held = (l.held and holding) or nil
            save_later()
            return
        end
    end
    later[#later + 1] = { root = root, cmd = cmd, after = after, till = os.time() + LATER_FOR, done = {},
        held = holding or nil }
    save_later()
end
local function run_later()
    local changed = false
    for i = #later, 1, -1 do
        local l = later[i]
        if l.held then goto next_one end
        for _, c in ipairs(H.chars(l.root)) do
            if c.online and not l.done[c.key] and ((tonumber(c.loadedAt) or 0) >= l.after) then
                if c.send(l.cmd) then
                    l.done[c.key], changed = true, true
                    lockTill = math.max(lockTill, os.time() + 10)
                    H.note(tostring(c.name or c.key) .. ': ' .. l.cmd .. ' sent.', false, true)
                end
            end
        end
        if os.time() > l.till then
            if next(l.done) == nil then H.note(l.cmd .. ' was not sent (no game came back): type it in game.', true) end
            table.remove(later, i)
            changed = true
        end
        ::next_one::
    end
    if changed then save_later() end
end

function U.Init(fsShim, helpers, version)
    fs, H, U.appVersion = fsShim, helpers, version
    -- update.txt: 'on|off <minutes>m [install]' (no m: hours, as 0.98.0.7.2x wrote it)
    local t = love.filesystem.read('update.txt') or ''
    auto = t:match('^off') == nil
    local n, m = t:match('^%a+%s+(%d+)(m?)')
    every = tonumber(n) and math.max(15, (m == 'm') and tonumber(n) or tonumber(n) * 60) or 60
    autoInstall = t:match('install') ~= nil
    local d = love.filesystem.read('dev.txt') or ''
    alpha = d:match('^alpha') ~= nil
    dev = alpha or (d:match('^on') ~= nil)
    load_later()
    -- the signature check works on this PC (alpha: said each start, to test it; with the key set: said when it doesn't)
    if alpha or (U.SIGN_KEY ~= '') then
        local ok, why = verify.SelfTest(native(save_dir()))
        if not ok then H.note('Update signatures: the check does not work on this PC: ' .. why .. '.', true)
        elseif alpha then H.note('Update signatures: the check works on this PC.', false) end
    end
    for line in string.gmatch(love.filesystem.read('want.txt') or '', '[^\n]+') do wanted[line] = true end
    -- what the last update renamed out of the way (the app's own files, in use then)
    local dir = love.filesystem.isFused() and love.filesystem.getSourceBaseDirectory() or nil
    if dir ~= nil then
        for _, f in ipairs(fs.get_directory(dir, '%.old$')) do os.remove(dir .. '/' .. f) end
    end
end
function U.Auto() return auto end
-- dev builds: the branch 'builds' of GoomSuite/goomswap-dev and GoomSuite/goomui-dev (or their MeebSuite names, NAMES) (private: read with the tester
-- key, U.Key; their dev branch, built on each push; .github/workflows/dev.yml): release.json, read as a release, and the zip it links; versioned <last release>.<build>: newer than that
-- release, older than the next one
function U.Dev() return dev end
function U.SetDev(on)
    dev = on
    if not on then alpha = false end
    love.filesystem.write('dev.txt', alpha and 'alpha\n' or (on and 'on\n' or 'off\n'))
    U.latest = {}
    U.Check()
end
-- alpha builds: the hidden branch 'builds-alpha' (the alpha branch, the owner's, built on each push as dev is; same
-- build numbers, so a later build is always newer whichever branch made it). Off: back to dev builds.
function U.Alpha() return alpha end
function U.SetAlpha(on)
    alpha = on
    U.SetDev(dev or on)
end
-- an automatic install's reloads, waiting for the player (Home: Reload in game now)
function U.Held()
    local n = 0
    for _, l in ipairs(later) do if l.held then n = n + 1 end end
    return n
end
-- cmd to every game at root once it has loaded at or after `after` (os.time()): Check for updates' MeebUI reload
-- after its /lac reload
function U.ReloadLater(root, cmd, after) reload_later(root, cmd, after) end
U.installedAt = 0 -- os.time() of the last install
-- seconds left while the app's own reloads (after an update, or Check for updates) are going out: Home's reload
-- buttons wait that long. 0: none. Held reloads (an automatic install's) do not lock: they wait for the player.
function U.ReloadLock()
    local waiting = false
    for _, l in ipairs(later) do if not l.held then waiting = true end end
    if not waiting and (lockTill > os.time() + 10) then lockTill = os.time() + 10 end
    return math.max(0, lockTill - os.time())
end
function U.ReleaseHeld()
    for _, l in ipairs(later) do
        if l.held then l.held, l.till = nil, os.time() + LATER_FOR; lockTill = math.max(lockTill, os.time() + 30) end
    end
    save_later()
    run_later()
end
function U.installs() return (H ~= nil) and H.installs() or {} end
local function save_auto()
    love.filesystem.write('update.txt', (auto and 'on' or 'off') .. ' ' .. every .. 'm' .. (autoInstall and ' install' or '') .. '\n')
end
function U.SetAuto(on) auto = on; save_auto() end
U.EVERY = EVERY
function U.Every() return every end -- minutes
function U.SetEvery(m) every = m; checkAt = love.timer.getTime() + m * 60; save_auto() end
function U.EveryWords(m) return (m < 60) and (m .. ' minutes') or ((m == 60) and '1 hour' or ((m / 60) .. ' hours')) end
function U.AutoInstall() return autoInstall end
function U.SetAutoInstall(on) autoInstall = on; save_auto() end

-- == the check: each source's newest release ==
local retry = nil -- a Dev / Alpha download that failed: { auto }, to update again once the check after it is done
local function checked() -- every source answered: install on its own if asked to (the timed check only)
    U.state = 'idle'
    U.checkedAt = os.time()
    ping_due()
    if retry ~= nil then -- (the build found before was replaced: this check found the new one; one more try)
        local again = retry
        retry, autoRun = nil, false
        if (U.Pending() ~= nil) and (H.busy() == nil) then U.Update(again.auto, true, again.only) end
        return
    end
    local run = autoRun
    autoRun = false
    if run and autoInstall and (U.Pending() ~= nil) and (H.busy() == nil) then
        H.note('Installing the update automatically (Home > Updates: Install updates automatically).', false)
        U.Update(true)
    end
end
function U.Check()
    if (job ~= nil) or (#queue > 0) or (U.state == 'downloading') or (U.state == 'installing') then return end
    U.state, U.err = 'checking', nil
    local left = #SOURCES
    for _, src in ipairs(SOURCES) do
        if src.pinned then -- (nothing to ask: the version is set here)
            U.latest[src.key] = { tag = src.pinned, version = src.version or (string.gsub(src.pinned, '^v', '')),
                url = string.format(src.archive, src.pinned), page = string.format(src.tree, src.pinned) }
            left = left - 1
            if left == 0 then checked() end
        elseif src.raw then -- (a branch: the version read from its main file)
            fetch(src.raw, src.key .. '.lua', function(ok, err)
                local v = ok and addon_version(love.filesystem.read('update/' .. src.key .. '.lua')) or nil
                if v ~= nil then
                    U.latest[src.key] = { tag = src.branch, version = v, url = string.format(src.archive, src.branch),
                        page = string.format(src.tree, src.branch) }
                elseif not src.quiet then
                    U.err = src.name .. ': ' .. (ok and 'its version did not read' or ('no answer from GitHub (' .. tostring(err) .. ')'))
                end
                left = left - 1
                if left == 0 then checked() end
            end)
        else
        local isDev = dev and (src.devApi ~= nil)
        local isAlpha = isDev and alpha and (src.alphaApi ~= nil)
        if isDev and (U.Key() == '') then
            U.err = 'dev and alpha builds need your tester key (Home, under Dev builds)'
            left = left - 1
            if left == 0 then checked() end
            goto next_src
        end
        fetch_first(isAlpha and src.alphaApi or (isDev and src.devApi or src.api), src.key .. '.json', function(ok, err, which)
            local text = ok and love.filesystem.read('update/' .. src.key .. '.json') or nil
            local tag = text and string.match(text, '"tag_name"%s*:%s*"([^"]+)"')
            -- a dev build's version is its release's title (the tag is always 'dev-build')
            local version = isDev and text and string.match(text, '"name"%s*:%s*"(%d[%d%.]*)"') or nil
            if isDev and (version == nil) then tag = nil end
            local url
            local asset = isAlpha and src.alphaAsset or (isDev and src.devAsset or src.asset)
            if asset then
                for u in string.gmatch(text or '', '"browser_download_url"%s*:%s*"([^"]+)"') do
                    -- (lower case: GitHub names MeebUI's repository MeebUI in its links)
                    if match_any(string.lower(u), asset) then url = u break end
                end
                -- a dev or alpha build's link names the repo it was built in; the API answers 404 for an old org name
                -- (GitHub: an org rename doesn't redirect API calls), so fetch it from the repo that just answered
                local ans = isDev and url and (isAlpha and src.alphaApi or src.devApi)[which or 1]
                local base = ans and string.match(ans, '^(https://api%.github%.com/repos/[^/]+/[^/]+/)')
                if base then
                    url = string.gsub(url, '^https://api%.github%.com/repos/[^/]+/[^/]+/', function() return base end, 1)
                end
            elseif tag and string.match(tag, '^[%w%._%-]+$') then
                -- (the archive of the repo that answered: MeebUI's, under its old or new name)
                url = string.format(src.archives and (src.archives[which] or src.archives[1]) or src.archive, tag)
            end
            if (tag == nil) or (url == nil) then
                -- (a project with no release yet answers 404: nothing to update, not a problem)
                -- (0x800C0006: not found. A dev build is replaced on each change: for a minute it is not there)
                local gone = (not ok) and string.find(string.upper(tostring(err)), '800C0006', 1, true)
                if not src.quiet and not (text and string.find(text, '"Not Found"', 1, true)) then
                    U.err = src.name .. ': ' .. (ok and 'the release page did not read'
                        or ((isDev and gone) and 'a new dev build is being made: Check now again in a minute'
                        or ('no answer from GitHub (' .. tostring(err) .. ')')))
                end
            else
                local page
                for p in string.gmatch(text, '"html_url"%s*:%s*"([^"]+)"') do
                    if match_any(string.lower(p), src.page) then page = p break end
                end
                local l = { tag = tag, version = version or (string.gsub(tag, '^v', '')), url = url, page = page,
                    dev = isDev }
                -- a release (not a dev or alpha build), once the owner's key is set: only with its signed file list
                if (U.SIGN_KEY ~= '') and (not isDev) and src.signed then
                    -- a pair under one name: MeebSuite's when the release has both, else the old one
                    local got = { meebsuite = {}, goomsuite = {} }
                    for u in string.gmatch(text, '"browser_download_url"%s*:%s*"([^"]+)"') do
                        local lu = string.lower(u)
                        for _, pat in ipairs(src.signed) do
                            local nm, ext = string.match(lu, pat)
                            if got[nm] ~= nil and (ext == 'txt' or ext == 'sig') then got[nm][ext] = u break end
                        end
                    end
                    for _, nm in ipairs({ 'meebsuite', 'goomsuite' }) do
                        if got[nm].txt and got[nm].sig then l.manifest, l.sig = got[nm].txt, got[nm].sig break end
                    end
                    if (l.manifest == nil) or (l.sig == nil) then
                        U.err = string.format('%s %s is out but not signed yet: it is offered once it is.', src.name, l.version)
                        l = nil
                    end
                end
                U.latest[src.key] = l
            end
            left = left - 1
            if left == 0 then checked() end
        end)
        end
        ::next_src::
    end
end

-- == release notes (the release's text, from the answer already saved by the check) ==
local function utf8(n)
    if n < 0x80 then return string.char(n) end
    if n < 0x800 then return string.char(0xC0 + math.floor(n / 64), 0x80 + n % 64) end
    if n < 0x10000 then return string.char(0xE0 + math.floor(n / 4096), 0x80 + math.floor(n / 64) % 64, 0x80 + n % 64) end
    return string.char(0xF0 + math.floor(n / 262144), 0x80 + math.floor(n / 4096) % 64, 0x80 + math.floor(n / 64) % 64,
        0x80 + n % 64)
end
local ESC = { n = '\n', r = '', t = '  ', b = '', f = '', ['/'] = '/', ['"'] = '"', ['\\'] = '\\' }
-- a JSON string field's text (the first one of that name), nil when it is missing or null
local function json_str(text, key)
    local _, e = string.find(text, '"' .. key .. '"%s*:%s*"')
    if e == nil then return nil end
    local out, i, n = {}, e + 1, #text
    while i <= n do
        local c = string.sub(text, i, i)
        if c == '"' then return table.concat(out) end
        if c == '\\' then
            local d = string.sub(text, i + 1, i + 1)
            if d == 'u' then
                local u = tonumber(string.sub(text, i + 2, i + 5), 16) or 63
                i = i + 6
                if (u >= 0xD800) and (u < 0xDC00) and (string.sub(text, i, i + 1) == '\\u') then
                    local lo = tonumber(string.sub(text, i + 2, i + 5), 16) or 0
                    if (lo >= 0xDC00) and (lo < 0xE000) then u, i = 0x10000 + (u - 0xD800) * 1024 + (lo - 0xDC00), i + 6 end
                end
                out[#out + 1] = utf8(u)
            else
                out[#out + 1] = ESC[d] or d
                i = i + 2
            end
        else
            out[#out + 1] = c
            i = i + 1
        end
    end
    return nil
end
-- a source's release notes as lines, plain: { { text, heading = bool } }; nil when the saved answer is not that version
function U.Notes(key, version)
    local text = love.filesystem.read('update/' .. key .. '.json')
    if text == nil then return nil end
    local tag = string.match(text, '"tag_name"%s*:%s*"([^"]+)"')
    if tag == 'dev-build' then tag = string.match(text, '"name"%s*:%s*"(%d[%d%.]*)"') end -- (a dev build: its title)
    if (tag == nil) or ((version ~= nil) and (string.gsub(tag, '^v', '') ~= version)) then return nil end
    local lines = {}
    for line in string.gmatch((json_str(text, 'body') or '') .. '\n', '([^\n]*)\n') do
        line = string.gsub(line, '%s+$', '')
        if not string.find(line, '^%*%*Full Changelog%*%*') and not string.find(line, '^<!%-%-') then
            line = string.gsub(line, ' by @[%w%-]+ in https?://%S+', '')
            line = string.gsub(line, '%[([^%]]*)%]%([^%)]*%)', '%1')
            line = string.gsub(line, '%*%*', '')
            line = string.gsub(line, '`', '')
            local h = string.match(line, '^#+%s*(.*)$') or string.match(line, '^(Changes since .+:)$') -- (a dev build's)
            if h then
                lines[#lines + 1] = { h, heading = true }
            elseif line ~= '' then
                local indent, rest = string.match(line, '^(%s*)[%*%-]%s+(.*)$')
                lines[#lines + 1] = { indent and (indent .. '- ' .. rest) or line }
            end
        end
    end
    for _, l in ipairs(lines) do if not l.heading then return lines end end
    return {} -- (headings only: nothing to show)
end

-- what an update would change: { { src, version, app, roots = { { root, version } } } }, nil when nothing
function U.Pending()
    local out = {}
    for _, src in ipairs(SOURCES) do
        local l = U.latest[src.key]
        if l ~= nil then
            local item = { src = src, version = l.version, page = l.page,
                app = src.app and U.Newer(l.version, U.appVersion or '0'), roots = {} }
            for _, root in ipairs(H.installs()) do
                if src.present(root) then
                    local v = src.installed(root)
                    if (v == nil) or U.Newer(l.version, v, src.key) then item.roots[#item.roots + 1] = { root = root, version = v } end
                end
            end
            if item.app or (#item.roots > 0) then out[#out + 1] = item end
        end
    end
    return (#out > 0) and out or nil
end

-- == putting files in ==
-- dir/rel made, a folder at a time (base and any folder above it made too)
local function mkdir_p(p) -- (a folder and any above it that are missing)
    if fs.exists(p) then return end
    local up = string.match(p, '^(.*/)[^/]+/?$')
    if (up ~= nil) and (up ~= p) then mkdir_p(up) end
    fs.create_directory(p)
end
local function mkdirs(base, rel)
    local p = base
    mkdir_p(p)
    for seg in string.gmatch(rel, '[^/]+') do
        p = p .. seg .. '/'
        if not fs.exists(p) then fs.create_directory(p) end
    end
    return p
end
-- every file under from (the mounted zip) into dir; the ones replaced copied to backup first. skip(rel path, name)
local function copy_tree(from, dir, backup, skip, rel, n)
    rel, n = rel or '', n or 0
    mkdirs(dir, rel)
    for _, name in ipairs(love.filesystem.getDirectoryItems(from .. rel)) do
        local info = love.filesystem.getInfo(from .. rel .. name)
        if (info ~= nil) and not ((skip ~= nil) and skip(rel, name)) then
            if info.type == 'directory' then
                n = copy_tree(from, dir, backup, skip, rel .. name .. '/', n)
            elseif info.type == 'file' then
                local data = love.filesystem.read(from .. rel .. name)
                local old = read(dir .. rel .. name)
                if old ~= data then
                    if old ~= nil then write(mkdirs(backup, rel) .. name, old) end
                    if not write(dir .. rel .. name, data) then error('could not write ' .. dir .. rel .. name) end
                    n = n + 1
                end
            end
        end
    end
    return n
end

-- the app's own files: changed ones renamed away (in use), the new ones written; true when the exe changed.
-- A fused LÖVE exe can't be renamed while it runs (PhysFS holds it open without FILE_SHARE_DELETE: Windows says
-- Permission denied): such a file is written as <name>.new and moved in by restart's script once this app has closed.
local moves = {}
local function swap_app(from, dir)
    local exe = false
    for _, name in ipairs(love.filesystem.getDirectoryItems(from)) do
        local data = love.filesystem.read(from .. '/' .. name)
        local path = dir .. '/' .. name
        local old = read(path)
        if (data ~= nil) and (old ~= data) then
            local ok, bak = (old == nil), path .. '.old'
            if not ok then
                os.remove(bak)
                ok = os.rename(path, bak)
                if not ok then bak = path .. '.' .. os.time() .. '.old'; ok = os.rename(path, bak) end
            end
            if ok then
                if not write(path, data) then
                    if old ~= nil then os.rename(bak, path) end
                    error('could not write ' .. path)
                end
            else
                if not write(path .. '.new', data) then error('could not write ' .. path .. '.new') end
                moves[#moves + 1] = name
            end
            if string.match(string.lower(name), '%.exe$') then exe = true end
        end
    end
    return exe
end

local function restart(dir)
    -- MeebSuite.exe (the app's name since 0.99.9); GoomSuite.exe where only that is there
    local f = io.open(dir .. '/MeebSuite.exe', 'rb')
    if f ~= nil then f:close() end
    local name = (f ~= nil) and 'MeebSuite.exe' or 'GoomSuite.exe'
    local exe = native(dir .. '/' .. name)
    if H.closeLink ~= nil then pcall(H.closeLink) end -- (the new app takes the port)
    if jit.os == 'Windows' then
        pcall(ffi.cdef, 'void* ShellExecuteA(void* w, const char* op, const char* file, const char* params,'
            .. ' const char* dir, int show);')
        local file, params, show = exe, '--restart', 1 -- (--restart: the new app waits for this one to close, exe.Single)
        if #moves > 0 then -- a hidden cmd: waits for this app to close, moves the .new files in, starts the new app
            local L = { '@echo off', 'cd /d "' .. native(dir) .. '"', 'set n=0', ':wait', 'set /a n+=1',
                'ping -n 2 127.0.0.1 >nul' }
            for _, m in ipairs(moves) do
                L[#L + 1] = 'if exist "' .. m .. '.new" move /y "' .. m .. '.new" "' .. m .. '" >nul 2>&1'
            end
            for _, m in ipairs(moves) do L[#L + 1] = 'if exist "' .. m .. '.new" if %n% lss 30 goto wait' end
            L[#L + 1] = 'start "" "' .. name .. '" --restart'
            L[#L + 1] = '(goto) 2>nul & del "%~f0"'
            local bat = dir .. '/meebswap_update.cmd'
            if not write(bat, table.concat(L, '\r\n') .. '\r\n') then return false end
            -- (outer quotes doubled: cmd /c strips one pair when the path has ( ) & @ ^, as in "Program Files (x86)")
            file, params, show = 'cmd.exe', '/c ""' .. native(bat) .. '""', 0
        end
        local ok, r = pcall(function() return ffi.load('shell32').ShellExecuteA(nil, 'open', file, params, native(dir), show) end)
        -- ShellExecute: a value of 32 or less is an error (nothing started: keep running)
        if (not ok) or (tonumber(ffi.cast('intptr_t', r)) <= 32) then return false end
    elseif #moves > 0 then
        for _, m in ipairs(moves) do os.rename(dir .. '/' .. m .. '.new', dir .. '/' .. m) end
    end
    love.event.quit()
    return true
end

-- a source's zip mounted at mp, fn(top) run on it (top: the folder its files are in), unmounted again
local function with_zip(name, mp, fn)
    local fd = love.filesystem.newFileData('update/' .. name)
    if not love.filesystem.mount(fd, 'gsupdate-' .. name, mp) then error(name .. ' is not a zip') end
    local ok, err = pcall(fn)
    love.filesystem.unmount(fd)
    if not ok then error(err, 0) end
end

local INSTALL = {}
-- The repository's own files that a copy of it unzipped into luashitacast left there (MeebSwap uses only common\ and
-- examples\): docs\, defaults\ and README.md as the zip has them, .github\'s workflows. Only files of those names go;
-- a folder goes once it is empty, so anything of one's own stays. companion\ stays (the app may run from it).
local GITHUB = { 'workflows/check.yml', 'workflows/release.yml' }
local function prune(zipRel, disk)
    for _, name in ipairs(love.filesystem.getDirectoryItems('gsu_goomswap/' .. zipRel)) do
        local info = love.filesystem.getInfo('gsu_goomswap/' .. zipRel .. name)
        if info and (info.type == 'directory') then prune(zipRel .. name .. '/', disk .. name .. '/')
        elseif info then os.remove(disk .. name) end
    end
    fs.remove_dir(disk)
end
local function tidy_lac(lac)
    for _, d in ipairs({ 'docs', 'defaults' }) do
        if fs.exists(lac .. d) then prune(d .. '/', lac .. d .. '/') end
    end
    if love.filesystem.getInfo('gsu_goomswap/README.md') then os.remove(lac .. 'README.md') end
    if fs.exists(lac .. '.github') then
        for _, f in ipairs(GITHUB) do os.remove(lac .. '.github/' .. f) end
        fs.remove_dir(lac .. '.github/workflows')
        fs.remove_dir(lac .. '.github')
    end
end
function INSTALL.goomswap(item, sentLac)
    local restartDir = nil
    with_zip('goomswap.zip', 'gsu_goomswap', function()
        local v = gc_version(love.filesystem.read('gsu_goomswap/common/gcinclude.lua'))
        if v ~= item.version then error('the MeebSwap zip holds ' .. tostring(v) .. ', not ' .. item.version) end
        for _, r in ipairs(item.roots) do
            local lac = r.root .. 'config/addons/luashitacast/'
            mkdirs(r.root, 'config/addons/luashitacast')
            -- (new here: nothing to keep, so no backup folder)
            local backup = (r.version == nil) and (lac .. 'meebswap/backup/new/')
                or mkdirs(r.root, 'config/addons/luashitacast/meebswap/backup/' .. r.version)
            local n = copy_tree('gsu_goomswap/common/', lac .. 'common/', backup .. 'common/')
            n = n + copy_tree('gsu_goomswap/examples/', lac .. 'examples/', backup .. 'examples/')
            tidy_lac(lac)
            H.note((r.version == nil) and string.format('%s: MeebSwap %s put in (%d files).', r.root, item.version, n)
                or string.format('%s: MeebSwap %s (%d files; the old ones in meebswap\\backup\\%s).', r.root,
                item.version, n, r.version), false)
            reload_later(r.root, '/lac reload', 0)
            sentLac[r.root] = os.time()
        end
        local dir = love.filesystem.isFused() and love.filesystem.getSourceBaseDirectory() or nil
        if item.app and (dir ~= nil) then
            if swap_app('gsu_goomswap/companion/app', dir) then restartDir = dir end
        elseif item.app then
            H.note('Run from source: update the app\'s files with git.', false)
        end
    end)
    return restartDir
end
-- goomui -> MeebUI: each startup script (scripts\*.txt) that loads goomui loads meebui instead, so the next start
-- loads MeebUI and not the old goomui (the script kept first as <name>.meebswap-<date>). A script that already loads
-- meebui keeps its line and the goomui one is turned off (a comment). n scripts changed.
local function boot_swap(root)
    local n = 0
    for _, name in ipairs(fs.get_directory(root .. 'scripts/', '%.txt$')) do
        local path = root .. 'scripts/' .. name
        local text = read(path)
        if text and string.find(string.lower(text), '/addon%s+load%s+goomui') then
            local has = false
            for line in string.gmatch(text .. '\n', '([^\n]*)\n') do
                if string.match(string.lower(line), '^%s*/addon%s+load%s+meebui%s*\r?$') then has = true end
            end
            local changed = 0
            local out = string.gsub(text, '([^\n]*)', function(line)
                local lead, rest = string.match(line, '^(%s*)(/[Aa][Dd][Dd][Oo][Nn]%s+[Ll][Oo][Aa][Dd]%s+[Gg][Oo][Oo][Mm][Uu][Ii])%s*\r?$')
                if lead == nil then return nil end
                changed = changed + 1
                local cr = string.find(line, '\r$') and '\r' or ''
                if has then return '# (MeebUI now) ' .. line end
                has = true
                return lead .. '/addon load meebui' .. cr
            end)
            if (changed > 0) and write(path .. '.meebswap-' .. os.date('%Y%m%d-%H%M%S'), text) and write(path, out) then
                n = n + 1
            end
        end
    end
    return n
end
local GOOMUI_SKIP = { ['scripts'] = true }
function INSTALL.goomui(item, sentLac)
    with_zip('goomui.zip', 'gsu_goomui', function()
        -- MeebUI's zip has meebui.lua; one from before (goomui, to 0.99.1) goomui.lua: that one goes in addons\goomui\
        local top, name
        for _, d in ipairs(love.filesystem.getDirectoryItems('gsu_goomui')) do
            for _, n in ipairs({ 'meebui', 'goomui' }) do
                if (top == nil) and love.filesystem.getInfo('gsu_goomui/' .. d .. '/' .. n .. '.lua') then
                    top, name = 'gsu_goomui/' .. d .. '/', n
                end
            end
        end
        if top == nil then error('the MeebUI zip has no meebui.lua') end
        local v = addon_version(love.filesystem.read(top .. name .. '.lua'))
        if v ~= item.version then error('the MeebUI zip holds ' .. tostring(v) .. ', not ' .. item.version) end
        local skip = function(rel, n)
            return (string.sub(n, 1, 1) == '.') or (n == '__pycache__') or ((rel == '') and GOOMUI_SKIP[n])
        end
        for _, r in ipairs(item.roots) do
            -- goomui there, MeebUI new: put in beside it (the old one stays, for going back); its pictures moved over
            -- (370 MB: not copied). MeebUI copies goomui's settings over itself as it loads.
            local moving = (name == 'meebui') and not fs.exists(r.root .. 'addons/meebui/meebui.lua')
                and fs.exists(r.root .. 'addons/goomui/goomui.lua')
            if moving then
                mkdirs(r.root, 'addons/meebui')
                if fs.exists(r.root .. 'addons/goomui/assets') and not fs.exists(r.root .. 'addons/meebui/assets') then
                    os.rename(r.root .. 'addons/goomui/assets', r.root .. 'addons/meebui/assets')
                end
            end
            local was = (not moving) and r.version or nil
            local backup = (was == nil) and (r.root .. 'config/addons/' .. name .. '/backup/new/')
                or mkdirs(r.root, 'config/addons/' .. name .. '/backup/' .. was)
            local n = copy_tree(top, r.root .. 'addons/' .. name .. '/', backup, skip)
            if moving then -- (once the game's new MeebSwap lets the app send them: goomui out, MeebUI in)
                local sw = boot_swap(r.root)
                H.note(string.format('%s: MeebUI %s put in (it was goomui: addons\\goomui stays, for going back). In'
                    .. ' game: /addon unload goomui, then /addon load meebui.%s', r.root, item.version,
                    (sw > 0) and string.format(' Startup script%s: /addon load meebui now.', (sw == 1) and '' or 's') or ''), false)
                reload_later(r.root, '/addon load meebui', sentLac[r.root] or 0)
                reload_later(r.root, '/addon unload goomui', sentLac[r.root] or 0)
                sentLac['meebui:' .. r.root] = true
            elseif was == nil then -- (new here: nothing to reload; the game loads it next)
                H.note(string.format('%s: MeebUI %s put in. In game: /addon load %s (the setup can add it to the'
                    .. ' startup script).', r.root, item.version, name), false)
                U.Want('goomui', r.root, false)
                sentLac['meebui:' .. r.root] = true
            else
                local sw = (name == 'meebui') and boot_swap(r.root) or 0   -- (a script still loading goomui)
                H.note(string.format('%s: MeebUI %s (%d files; the old ones in config\\addons\\%s\\backup\\%s).%s',
                    r.root, item.version, n, name, was, (sw > 0) and ' Startup script: /addon load meebui now.' or ''), false)
                -- (after MeebSwap's reload, when that came too: the game's new MeebSwap lets the app send it)
                reload_later(r.root, '/addon reload ' .. name, sentLac[r.root] or 0)
                sentLac['meebui:' .. r.root] = true
            end
        end
    end)
end

-- every file under from (the mounted zip) into dir, over one already there only when over; n written
local function copy_icons(from, dir, over, rel, n)
    rel, n = rel or '', n or 0
    mkdirs(dir, rel)
    for _, name in ipairs(love.filesystem.getDirectoryItems(from .. rel)) do
        local info = love.filesystem.getInfo(from .. rel .. name)
        if info ~= nil then
            if info.type == 'directory' then
                n = copy_icons(from, dir, over, rel .. name .. '/', n)
            elseif (info.type == 'file') and (over or not fs.exists(dir .. rel .. name)) then
                local data = love.filesystem.read(from .. rel .. name)
                if read(dir .. rel .. name) ~= data then
                    if not write(dir .. rel .. name, data) then error('could not write ' .. dir .. rel .. name) end
                    n = n + 1
                end
            end
        end
    end
    return n
end
function INSTALL.icons(item, sentLac)
    with_zip('icons.zip', 'gsu_icons', function()
        -- (the pinned set on the 'icons' release was made under goomui: goomui/icons/; a later one may be meebui/icons/)
        local top
        for _, n in ipairs({ 'meebui', 'goomui' }) do
            if (top == nil) and love.filesystem.getInfo('gsu_icons/' .. n .. '/icons/spells') then top = 'gsu_icons/' .. n .. '/icons/' end
        end
        if top == nil then error('the icons zip has no meebui/icons/spells or goomui/icons/spells') end
        for _, r in ipairs(item.roots) do
            local dir = mkdirs(r.root, 'config/addons/' .. ui_name(r.root) .. '/icons')
            -- (none there: never over a stray file; an older set of these: replaced)
            local n = copy_icons(top, dir, r.version ~= nil)
            write(dir .. 'source.txt', 'goomui-icons ' .. item.version .. '\n')
            iconsSeen[r.root] = nil
            H.note(string.format('%s: MeebUI icons %s put in (%d files).', r.root, item.version, n), false)
            -- (MeebUI keeps a missing picture missing until it loads again)
            local un = ui_name(r.root)
            if not sentLac['meebui:' .. r.root] and fs.exists(r.root .. 'addons/' .. un .. '/' .. un .. '.lua') then
                reload_later(r.root, '/addon reload ' .. un, sentLac[r.root] or 0)
            end
        end
    end)
end

function INSTALL.assets(item, sentLac)
    with_zip('assets.zip', 'gsu_assets', function()
        local top
        for _, d in ipairs(love.filesystem.getDirectoryItems('gsu_assets')) do
            if love.filesystem.getInfo('gsu_assets/' .. d .. '/assets/version.txt') then top = 'gsu_assets/' .. d .. '/assets/' end
        end
        if top == nil then error('the MeebUI pictures zip has no assets/version.txt') end
        local v = string.match(love.filesystem.read(top .. 'version.txt') or '', '^%s*([%w%.]+)')
        if v ~= item.version then error('the MeebUI pictures zip holds ' .. tostring(v) .. ', not ' .. item.version) end
        for _, r in ipairs(item.roots) do
            -- (pictures only, the same names a new set has: replaced without a backup of 70 MB)
            local n = copy_icons(top, mkdirs(r.root, 'addons/' .. ui_name(r.root) .. '/assets'), true)
            H.note(string.format('%s: MeebUI pictures %s put in (%d files).', r.root, item.version, n), false)
            local un = ui_name(r.root)
            if not sentLac['meebui:' .. r.root] and fs.exists(r.root .. 'addons/' .. un .. '/' .. un .. '.lua') then
                reload_later(r.root, '/addon reload ' .. un, sentLac[r.root] or 0)
            end
        end
    end)
end

function INSTALL.tourist(item, sentLac)
    with_zip('tourist.zip', 'gsu_tourist', function()
        local top
        for _, d in ipairs(love.filesystem.getDirectoryItems('gsu_tourist')) do
            if love.filesystem.getInfo('gsu_tourist/' .. d .. '/data/large') then top = 'gsu_tourist/' .. d .. '/' end
        end
        if top == nil then error('the Tourist zip has no data/large') end
        local readme = love.filesystem.read(top .. 'ReadMe.md')
        for _, r in ipairs(item.roots) do
            local dir = mkdirs(r.root, 'addons/' .. ui_name(r.root) .. '/assets/tourist')
            -- (pictures only, the same names each time: replaced without a backup of 300 MB)
            local n = copy_icons(top .. 'data/', dir, true)
            if readme ~= nil then write(dir .. 'ReadMe.md', readme) end
            write(dir .. 'source.txt', 'Tourist pictures by Bryenne [Sylph] (zoning lookup by Kenshi), unchanged from '
                .. 'https://github.com/Bryenne-Sylph/tourist at commit ' .. item.src.pinned .. '. Her terms: ReadMe.md '
                .. 'here and the headers of meebui\\modules\\tourist_zonelines.lua and tourist_subtitles.lua.\n')
            write(dir .. 'version.txt', item.version .. '\n')
            H.note(string.format('%s: Tourist pictures %s put in (%d files, Bryenne\'s).', r.root, item.version, n), false)
            local un = ui_name(r.root)
            if not sentLac['meebui:' .. r.root] and fs.exists(r.root .. 'addons/' .. un .. '/' .. un .. '.lua') then
                reload_later(r.root, '/addon reload ' .. un, sentLac[r.root] or 0)
            end
        end
    end)
end

function INSTALL.lac(item, sentLac)
    with_zip('lac.zip', 'gsu_lac', function()
        local top
        for _, d in ipairs(love.filesystem.getDirectoryItems('gsu_lac')) do
            if love.filesystem.getInfo('gsu_lac/' .. d .. '/luashitacast.lua') then top = 'gsu_lac/' .. d .. '/' end
        end
        if top == nil then error('the LuAshitacast zip has no luashitacast.lua') end
        local v = addon_version(love.filesystem.read(top .. 'luashitacast.lua'))
        if v ~= item.version then error('the LuAshitacast zip holds ' .. tostring(v) .. ', not ' .. item.version) end
        local skip = function(_, name) return string.sub(name, 1, 1) == '.' end
        for _, r in ipairs(item.roots) do
            local backup = (r.version == nil) and (r.root .. 'config/addons/luashitacast/luashitacast-backup/new/')
                or mkdirs(r.root, 'config/addons/luashitacast/luashitacast-backup/' .. r.version)
            local n = copy_tree(top, r.root .. 'addons/luashitacast/', backup, skip)
            if r.version == nil then
                H.note(string.format('%s: LuAshitacast %s put in (Thorny\'s, MIT). In game: /addon load luashitacast'
                    .. ' (the setup can add it to the startup script).', r.root, item.version), false)
            else
                H.note(string.format('%s: LuAshitacast %s (%d files; the old ones in config\\addons\\luashitacast\\'
                    .. 'luashitacast-backup\\%s).', r.root, item.version, n, r.version), false)
                -- (after MeebSwap's reload, when that came too: its new link lets the app send this)
                reload_later(r.root, '/addon reload luashitacast', sentLac[r.root] or 0)
            end
        end
    end)
end

function INSTALL.decentwarp(item, sentLac)
    with_zip('decentwarp.zip', 'gsu_dw', function()
        local top
        for _, d in ipairs(love.filesystem.getDirectoryItems('gsu_dw')) do
            if love.filesystem.getInfo('gsu_dw/' .. d .. '/decentwarp.lua') then top = 'gsu_dw/' .. d .. '/' end
        end
        if top == nil then error('the DecentWarp zip has no decentwarp.lua') end
        local v = addon_version(love.filesystem.read(top .. 'decentwarp.lua'))
        if v ~= item.version then error('the DecentWarp zip holds ' .. tostring(v) .. ', not ' .. item.version) end
        local skip = function(_, name) return string.sub(name, 1, 1) == '.' end
        for _, r in ipairs(item.roots) do
            local backup = mkdirs(r.root, 'config/addons/decentwarp/backup/' .. string.gsub(r.version or 'new', '[^%w%.]', '_'))
            local n = copy_tree(top, r.root .. 'addons/decentwarp/', backup, skip)
            H.note(string.format('%s: DecentWarp %s (%d files; the old ones in config\\addons\\decentwarp\\backup\\%s).',
                r.root, item.version, n, r.version or 'new'), false)
            reload_later(r.root, '/addon reload decentwarp', sentLac[r.root] or 0)
        end
    end)
end

-- An older app's update keeps the replaced files in luashitacast\goomswap-backup\<version>\ (the update to this app
-- runs that app's code): moved into meebswap\backup\, where MeebSwap keeps its data, once per game folder.
local merged, mergeAt = {}, 0
local function merge_old_backup(root)
    local old = root .. 'config/addons/luashitacast/goomswap-backup/'
    if fs.exists(old) then
        local new = mkdirs(root, 'config/addons/luashitacast/meebswap/backup')
        for _, d in ipairs(fs.get_dirs(old)) do
            if not fs.exists(new .. d) then os.rename(old .. d, new .. d) end
        end
        fs.remove_dir(old)
    end
    -- and the repository leftovers (tidy_lac): an older app's update didn't clear them; the last MeebSwap zip is kept
    if love.filesystem.getInfo('update/goomswap.zip') then
        with_zip('goomswap.zip', 'gsu_goomswap', function() tidy_lac(root .. 'config/addons/luashitacast/') end)
    end
end

-- each download checked before anything is put in (a failed check: nothing of this update goes in): a pinned source's
-- files against its digest; a signed release's signature, then its files against the signed list
local function check(item)
    local src, l = item.src, U.latest[item.src.key]
    local name = src.key .. '.zip'
    local function one_top(mp) -- (a GitHub source zip: its files in one folder)
        local d = love.filesystem.getDirectoryItems(mp)
        if #d ~= 1 then error(src.name .. ': the zip is not one folder: nothing was put in', 0) end
        return mp .. '/' .. d[1] .. '/'
    end
    if src.digest then
        with_zip(name, 'gsu_check_' .. src.key, function()
            local top = (src.key == 'icons') and ('gsu_check_icons/') or one_top('gsu_check_' .. src.key)
            if verify.Digest(top) ~= src.digest then
                error(src.name .. ': the download is not the pinned files (its digest differs): nothing was put in', 0)
            end
        end)
    end
    if l.manifest then
        local text = love.filesystem.read('update/' .. src.key .. '.manifest.txt')
        local ok, why = verify.Verify(text, love.filesystem.read('update/' .. src.key .. '.manifest.sig'), U.SIGN_KEY,
            native(save_dir() .. 'update/'))
        if not ok then error(src.name .. ' ' .. item.version .. ': ' .. tostring(why) .. ': nothing was put in', 0) end
        local m, e = verify.ParseManifest(text)
        if m == nil then error(src.name .. ': ' .. e .. ': nothing was put in', 0) end
        local mine = false -- (the list names this source's repo, under any of its names)
        for _, r in ipairs(src.repos or { src.repo }) do mine = mine or (string.lower(m.head.repo or '') == r) end
        if (not mine) or (m.head.version ~= item.version) then
            error(src.name .. ': the signed list is for another release: nothing was put in', 0)
        end
        with_zip(name, 'gsu_check_' .. src.key, function()
            local top = (src.key == 'goomswap') and 'gsu_check_goomswap/' or one_top('gsu_check_' .. src.key)
            local fine, err = verify.CheckTree(top, m)
            if not fine then error(src.name .. ' ' .. item.version .. ': ' .. err .. ': nothing was put in', 0) end
        end)
    end
end

local function install(items, auto)
    for _, item in ipairs(items) do check(item) end
    U.installedAt = os.time() -- (a reload sent before this did not load these files: main's pump sends it again)
    holding = auto == true
    local sentLac, restartDir = {}, nil
    for _, item in ipairs(items) do -- (MeebSwap first: SOURCES' order)
        local d = INSTALL[item.src.key](item, sentLac)
        restartDir = restartDir or d
    end
    holding = false
    if auto and (U.Held() > 0) then
        H.note('Updated automatically. In game, when it suits you: Home > Updates > Reload in game now (or /lac reload'
            .. ' and /addon reload MeebUI).', false)
    end
    -- (the app starting again: the new one sends them, once its games are back; sent from here they could be lost
    -- in a queue that closes with this app)
    if restartDir == nil then run_later() end
    if restartDir ~= nil then
        H.note('The app is updated: it starts again.', false)
        if not restart(restartDir) then H.note('Start MeebSuite.exe again to use the new app.', true) end
    end
end

-- again: the one retry after a failed Dev / Alpha download (see below). only: a source's key (Home > Updates, one
-- row's Update): that one alone, else all that are waiting
function U.Update(auto, again, only)
    local items = U.Pending()
    if (items ~= nil) and (only ~= nil) then
        local one = {}
        for _, item in ipairs(items) do if item.src.key == only then one[1] = item end end
        items = (#one > 0) and one or nil
    end
    if (items == nil) or (job ~= nil) or (#queue > 0) then return end
    local why = H.busy()
    if why ~= nil then H.note(why, true) return end
    U.state, U.err = 'downloading', nil
    local gets = {} -- the zips, and a signed release's file list and signature
    for _, item in ipairs(items) do
        local l, k = U.latest[item.src.key], item.src.key
        gets[#gets + 1] = { l.url, k .. '.zip', item.src.name }
        if l.manifest then
            gets[#gets + 1] = { l.manifest, k .. '.manifest.txt', item.src.name .. '\'s signed list' }
            gets[#gets + 1] = { l.sig, k .. '.manifest.sig', item.src.name .. '\'s signature' }
        end
    end
    local left, failed = #gets, nil
    for _, g in ipairs(gets) do
        fetch(g[1], g[2], function(ok, err)
            if not ok then failed = failed or (g[3] .. ' download: ' .. tostring(err)) end
            left = left - 1
            if left > 0 then return end
            if failed then
                -- a Dev / Alpha build is replaced on each push (its old zip deleted): one the check found before the
                -- push is gone. Check again and try once more with the new one, before saying it failed
                local devItem = false
                for _, item in ipairs(items) do
                    local l = U.latest[item.src.key]
                    if l and l.dev then devItem = true end
                end
                if devItem and not again then
                    retry = { auto = auto, only = only }
                    U.state, U.err = 'idle', nil
                    U.Check()
                    return
                end
                U.state, U.err = 'failed', failed
                return
            end
            U.state = 'installing'
            local fine, e = pcall(install, items, auto)
            holding = false
            U.state = fine and 'idle' or 'failed'
            U.err = (not fine) and tostring(e) or nil
            -- (a dev build just made: GitHub serves the old zip for a minute or so)
            if (not fine) and dev and string.find(U.err, 'zip holds', 1, true) then
                U.err = 'the new dev build is still on its way: Update + reload all again in a minute'
            end
            if not fine then H.note('Update: ' .. U.err, true) end
        end)
    end
end

-- once a frame: a finished download's answer, the next one, the waiting reloads, the next check when it's due
local laterAt = 0
function U.Poll()
    if job ~= nil then
        local r = love.thread.getChannel(job.ch):pop()
        local terr = job.thread:getError()
        if (r ~= nil) or (terr ~= nil) then
            local done = job.done
            job = nil
            love.filesystem.remove('update/curl.cfg')
            done(r ~= nil and r.ok, (r ~= nil) and r.err or terr)
        end
        return
    end
    if #queue > 0 then
        start(table.remove(queue, 1))
        return
    end
    local t = love.timer.getTime()
    if (t >= mergeAt) and (H ~= nil) then -- (H: from U.Init; a --world test run never calls it)
        mergeAt = t + 10
        for _, root in ipairs(H.installs()) do
            if not merged[root] then merged[root] = true; pcall(merge_old_backup, root) end
        end
    end
    if (#later > 0) and (t >= laterAt) then
        laterAt = t + 1
        run_later()
    end
    if auto and (t >= checkAt) then
        checkAt = t + every * 60
        autoRun = true
        U.Check()
    end
end

return U
