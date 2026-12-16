-- MeebSwap's companion app (MeebSuite.exe, before: GoomSuite.exe, GoomSwap.exe): the set editor (/meeb edit) in its own window, outside the game.
-- It runs MeebSwap's own editor files (luashitacast\common\gcedit*.lua, from the game's folder) through stand-ins
-- for the game (shim\): an Ashita-style imgui on cimgui-love, and Ashita / LuaAshitacast / MeebSwap read from what
-- each character's game sends over the link (link.lua; the game connects by itself). Bag moves, Save's reload and other
-- commands go back to that game. Every boxed character connects; the strip on top picks whose file is open.
-- Each character's last game data is kept (link.lua's L.Save), so its files open and save with no game running
-- (offline); when its game comes back, a file saved meanwhile gets a 'Reload in game' button.
local ffi = require('ffi')

local source = love.filesystem.getSource()
local folder = (not love.filesystem.isFused()) and not string.match(string.lower(source), '%.love$')
local base = folder and source or love.filesystem.getSourceBaseDirectory()
package.cpath = string.format('%s;%s/?.dll;%s/?.so', package.cpath, base, base)
-- gcserial and gclinkauth are the game's own files (common\): the build puts them in the app; run from the source
-- folder (love companion/src), they load from the repository's common\
if folder then package.path = string.format('%s/../../common/?.lua;%s', source, package.path) end
local cimgui = require('cimgui')
local serial = require('gcserial')
local textures = require('shim.textures')
local imgui = require('shim.imgui')(cimgui, textures)
package.preload['imgui'] = function() return imgui end
local E = require('shim.ashita')
local L = require('link')
local fs = require('shim.fs')
local hotbars = require('hotbars') -- MeebUI's hotbars (the strip's Hotbars button)
local setup = require('setup') -- a game folder from nothing to working (Home's Set up)
local shorthand = require('shorthand') -- Shorthand's file: its names, commands and settings (Home's Shorthand)
local updater = require('update') -- MeebSwap's newest release: the strip's Update button
local exe = require('exe') -- the app's exe name; the hand-over from GoomSuite.exe; deletes an old GoomSwap.exe

local STRIP = 34 -- the character strip's least height (more for a bigger font); the editor fills the rest
local BANNER = 26 -- the offline bar under the strip, while the open character's game is away
local fontNow -- the app's font: face and size (the LÖVE part, further down)
local app = {
    status = '', -- the strip's line: the open character and file
    editor = nil, -- MeebSwap's gcedit module, from the game's luashitacast folder
    openFor = nil, -- the character whose file is open
    active = nil, -- that character
    db = nil, dbLoad = nil, dbState = nil, -- the game's resources (its cache file), shared by every character
    test = false,
    quitWarned = false,
    dbFresh = false, -- the game was asked to make its item data again (new items since): take its next cache
    saveAt = 0, -- when the characters' changed worlds were last saved
}

local OWN = { bg = { 0.052, 0.064, 0.086, 1 }, panel = { 0.064, 0.080, 0.108, 1 }, btn = { 0.150, 0.170, 0.214, 1 },
    save = { 0.184, 0.435, 0.839, 1 }, okBg = { 0.125, 0.227, 0.169, 1 }, ok = { 0.435, 0.812, 0.557, 1 },
    text = { 0.902, 0.910, 0.925, 1 }, dim = { 0.604, 0.639, 0.698, 1 }, bad = { 0.937, 0.490, 0.490, 1 },
    -- (as common\gcedit.lua's palette: the welcome card and notes before the editor has loaded)
    edge = { 0.180, 0.207, 0.256, 1 }, sel = { 0.365, 0.647, 1.0, 1 }, warn = { 0.941, 0.659, 0.376, 1 },
    warnBg = { 0.259, 0.184, 0.110, 1 }, badBg = { 0.271, 0.133, 0.165, 1 }, saveHi = { 0.290, 0.525, 0.910, 1 },
    btnHi = { 0.200, 0.231, 0.289, 1 }, selBg = { 0.129, 0.204, 0.329, 1 }, cell = { 0.090, 0.108, 0.138, 1 },
    chipBg = { 0.098, 0.110, 0.136, 1 } }
-- each job's colour on the strip, as the bar's (common\gcdisplay.lua JOB_COL)
local JOB_COL = {
    WAR = { 1.00, 0.45, 0.40, 1.0 }, MNK = { 0.96, 0.70, 0.04, 1.0 }, WHM = { 1.00, 0.82, 0.75, 1.0 },
    BLM = { 0.71, 0.39, 1.00, 1.0 }, RDM = { 1.00, 0.22, 0.61, 1.0 }, THF = { 0.53, 1.00, 0.14, 1.0 },
    PLD = { 0.12, 0.71, 1.00, 1.0 }, DRK = { 0.73, 0.44, 0.80, 1.0 }, BST = { 0.85, 0.58, 0.33, 1.0 },
    BRD = { 0.80, 0.85, 0.02, 1.0 }, RNG = { 0.52, 0.65, 0.36, 1.0 }, SAM = { 0.72, 0.49, 0.48, 1.0 },
    NIN = { 0.53, 0.62, 0.70, 1.0 }, DRG = { 0.02, 0.98, 1.00, 1.0 }, SMN = { 0.18, 1.00, 0.76, 1.0 },
    BLU = { 0.19, 0.54, 1.00, 1.0 }, COR = { 0.65, 0.61, 0.10, 1.0 }, PUP = { 1.00, 0.55, 0.74, 1.0 },
    DNC = { 1.00, 0.18, 0.89, 1.0 }, SCH = { 0.82, 0.75, 1.00, 1.0 }, GEO = { 0.11, 0.81, 0.33, 1.0 },
    RUN = { 1.00, 0.45, 0.04, 1.0 },
}
local function pal() -- the editor's palette (follows its theme), else these
    local p = (app.editor ~= nil) and (app.editor.Palette ~= nil) and app.editor.Palette() or nil
    return p or OWN
end
local function v4(c, a) return cimgui.ImVec4_Float(c[1], c[2], c[3], a or c[4] or 1) end
local function name_of(c) return tostring((c.world.hello or {}).char or c.key) end
local function job_of(c) -- its main job's abbreviation (GEO), from the item data's job names
    local names = (app.db ~= nil) and app.db.strings['jobs.names_abbr'] or nil
    local id = (c.world.player or {}).main
    return (names ~= nil) and (id ~= nil) and names[id] or nil
end
local function when(t) return t and os.date('%b %d %H:%M', t) or '?' end
-- an Ashita folder as the updater compares them: forward slashes, one at the end
local function install_root(i)
    if type(i) ~= 'string' then return nil end
    i = string.gsub(i, '\\', '/')
    if string.sub(i, -1) ~= '/' then i = i .. '/' end
    return i
end
-- what a game folder has (MeebSwap's and MeebUI's versions, MeebUI's icons): read again every 10 s, not each frame
local healthOf = {}
local function health(root)
    if root == nil then return nil end
    local h, t = healthOf[root], love.timer.getTime()
    if (h == nil) or (t - h.at > 10) then
        local gs, gu = updater.SRC.goomswap, updater.SRC.goomui
        h = { at = t, gs = gs.installed(root), lac = updater.SRC.lac.installed(root) }
        if gu.present(root) then
            h.gu = gu.installed(root) or '?'
            h.icons = updater.SRC.icons.installed(root) ~= nil -- (MeebUI's set put in by the update, or one's own)
        end
        healthOf[root] = h
    end
    return h
end
-- the MeebUI a game runs: MeebUI writes config/addons/meebui/running/<Name>.txt as a character logs in
-- ({ v, loaded }); read again every 5 s
local runningOf = {}
local function goomui_running(c)
    local h = c.world.hello or {}
    local root, name = install_root(h.install), h.char
    if (root == nil) or (type(name) ~= 'string') or not string.match(name, '^%w+$') then return nil end
    local k, t = root .. name, love.timer.getTime()
    local r = runningOf[k]
    if (r == nil) or (t - r.at > 5) then
        local f = io.open(root .. 'config/addons/meebui/running/' .. name .. '.txt', 'rb')
        local text = f and f:read('*a')
        if f then f:close() end
        r = { at = t, v = text and string.match(text, 'version ([%w%.%-]+)'),
            loaded = text and tonumber(string.match(text, 'loaded (%d+)')) }
        runningOf[k] = r
    end
    return r
end
-- what a character's game folder needs: words, and whether Home's update would fix it
local function health_needs(c, out)
    local h = health(install_root((c.world.hello or {}).install))
    if h == nil then return false end
    local upd, app_v, newest = false, updater.appVersion, updater.latest.goomui
    if h.gs and app_v then
        if updater.Newer(app_v, h.gs) then
            out[#out + 1] = 'MeebSwap ' .. h.gs .. ' > ' .. app_v
            upd = true
        elseif updater.Newer(h.gs, app_v) then
            out[#out + 1] = 'this app is older (' .. app_v .. ')'
            upd = true
        end
    end
    if h.gu and newest and (h.gu ~= '?') and updater.Newer(newest.version, h.gu, 'goomui') then
        out[#out + 1] = 'MeebUI ' .. h.gu .. ' > ' .. newest.version
        upd = true
    end
    local pin = updater.SRC.lac.version
    if h.lac and pin and updater.Newer(pin, h.lac) then
        out[#out + 1] = 'LuAshitacast ' .. h.lac .. ' > ' .. pin
        upd = true
    end
    if h.gu and not h.icons then
        out[#out + 1] = 'MeebUI icons not installed'
        upd = true -- (the update puts MeebUI's set in)
    end
    return upd
end

-- == Notes: what the app says comes up at the top centre, under the strip (a word 4 s, a problem 9 s; a hovered one
-- waits; a click puts it away), and the last 30 stay in the strip's Log. The strip's own line says what is open. ==
local notes = { list = {}, shown = {}, unseen = 0 }
local NOTE_KEEP, NOTE_SHOWN, NOTE_OK, NOTE_BAD, NOTE_FADE = 30, 3, 4, 9, 0.6
function E.Note(text, bad, face, logOnly) -- (logOnly: in the Log, not on screen: it is already showing elsewhere)
    text, bad = tostring(text), bad == true
    print((bad and 'ERR: ' or '') .. text)
    local t = love.timer.getTime()
    local n = { text = text, bad = bad, at = os.time(), born = t, till = t + (bad and NOTE_BAD or NOTE_OK),
        face = face == true } -- (face: the mascot's face beside it)
    table.insert(notes.list, 1, n)
    if #notes.list > NOTE_KEEP then notes.list[#notes.list] = nil end
    if logOnly then return end
    for i, s in ipairs(notes.shown) do -- the same words again: one on screen, its time renewed
        if (s.text == text) and (s.bad == bad) then table.remove(notes.shown, i) break end
    end
    table.insert(notes.shown, 1, n)
    if #notes.shown > NOTE_SHOWN then notes.shown[#notes.shown] = nil end
    if bad then notes.unseen = notes.unseen + 1 end
end

-- the resources indexed by name, as Ashita's GetItemByName / GetAbilityByName look them up
local function index_db(db)
    db.itemByName, db.abilityByName, db.spellByName = {}, {}, {}
    db.items, db.abilities, db.spells, db.strings = db.items or {}, db.abilities or {}, db.spells or {}, db.strings or {}
    for id, r in pairs(db.items) do
        local n = r.Name and r.Name[1]
        if (type(n) == 'string') and (n ~= '') and (db.itemByName[string.lower(n)] == nil) then
            db.itemByName[string.lower(n)] = id
        end
    end
    for id, r in pairs(db.abilities) do
        local n = r.Name and r.Name[1]
        if (type(n) == 'string') and (n ~= '') then db.abilityByName[string.lower(n)] = id end
    end
    for id, r in pairs(db.spells) do
        local n = r.Name and r.Name[1]
        if (type(n) == 'string') and (n ~= '') then db.spellByName[string.lower(n)] = id end
    end
    return db
end

local function root_of(c) -- the luashitacast folder its editor files load from
    return (string.gsub((c.world.hello or {}).install or '', '\\', '/')) .. 'config/addons/luashitacast/'
end

-- the stand-ins read this character
local function activate(c)
    app.active = c
    E.W, E.Eng, E.Root = c.world, c.eng, root_of(c)
    E.Send = function(m) -- to its game; offline, a word instead (Save's reload: E.OnReload has it)
        if c.Send(m) then return true end
        local reload = (m.t == 'cmd') and string.match(tostring(m.text), '^/lac re?load') ~= nil
        if (m.t ~= 'icons') and not reload then
            E.Note(name_of(c) .. ' is offline: that needs its game running.', true)
        end
        return false
    end
    textures.Dir = (c.world.hello or {}).icons
    textures.Ask = function(ids) c.Send({ t = 'icons', ids = ids }) end
    textures.Reset()
    E.Refresh()
end

-- MeebSwap's own gcedit.Open on its job file, as /meeb edit does; or on a draft (src read, target written by Save)
local function open_editor(c, setName, slot, draft)
    activate(c)
    if app.editor == nil then
        local ok, mod = pcall(gFunc.LoadFile, 'common\\gcedit.lua')
        if not ok or type(mod) ~= 'table' then
            E.Note('The editor did not load: ' .. tostring(mod), true)
            return
        end
        app.editor = mod
        if updater.appVersion ~= nil then mod.VERSION = updater.appVersion end -- (no gcinclude here: its menus show the app's)
        local own = (mod.Palette ~= nil) and mod.Palette() or nil
    end
    if app.editor.IsOpen() then app.editor.Close() end
    local ok, err = pcall(app.editor.Open, c.eng, setName, slot, draft)
    if not ok then
        E.Note('The editor did not open: ' .. tostring(err), true)
        return
    end
    if not app.editor.IsOpen() then return end -- (it said why)
    app.openFor, c.openPath = c.key, (draft ~= nil) and draft.target or gProfile.FilePath
    local file = (string.match(tostring(c.openPath), '[^\\/]+$') or '?') .. ((draft ~= nil) and ' (draft)' or '')
    app.title = 'MeebSuite: ' .. name_of(c) .. ' ' .. file -- (love.update adds '* ' while edits are unsaved)
    app.status = name_of(c) .. ': ' .. file -- (offline: the bar under the strip says so)
end

-- Save (or a backup restored) asked the game to reload: open again where it was, once the game is back (offline:
-- now, from the file)
function E.OnReload(setName, slot)
    local c = app.active
    if c == nil then return end
    c.reopen, c.reopenAt = { set = setName, slot = slot }, love.timer.getTime()
    if not c.online then
        c.wantOpen = true
        c.savedOffline = true
    else
        E.Note(name_of(c) .. ': file written; its game reloads it.', false)
    end
end

-- A draft's Save target, as gcinclude.EditorDraft picks it: the loaded file when it is this job's (<JOB>.lua,
-- <Name>_<JOB>.lua; not MeebSwap's example) and /lac reload; else <Name>_<id>\<JOB>.lua and /lac load. Another job's
-- draft (otherOk: an import or a profile) is only written: { inactive = true, job = its id }. nil and why.
local function job_id(abbr)
    local names = (app.db ~= nil) and app.db.strings['jobs.names_abbr'] or {}
    for id = 1, 22 do if names[id] == abbr then return id end end
    return nil
end
local function char_dir(c)
    local h = c.world.hello or {}
    return string.format('%sconfig\\addons\\luashitacast\\%s_%u\\', tostring(h.install or ''), tostring(h.char),
        tonumber(h.id) or 0)
end
local function draft_spec(c, job, src, otherOk)
    local h = c.world.hello or {}
    local now = job_of(c)
    local dir = char_dir(c)
    if (now ~= job) then
        local id = otherOk and job_id(job) or nil
        if id == nil then return nil, 'Next: change to ' .. job .. ' for its draft.' end
        return { src = src, target = dir .. job .. '.lua', inactive = true, job = id }
    end
    local cur = h.profile
    local base = (type(cur) == 'string') and string.lower(string.match(cur, '[^\\/]+$') or '') or ''
    local lj = string.lower(job)
    local ex = string.lower((string.gsub(tostring(h.install or '') .. 'config\\addons\\luashitacast\\examples\\', '/', '\\')))
    local fromExamples = (type(cur) == 'string') and (string.sub(string.lower((string.gsub(cur, '/', '\\'))), 1, #ex) == ex)
    if ((base == (lj .. '.lua')) or (string.sub(base, -(#lj + 5)) == ('_' .. lj .. '.lua'))) and not fromExamples then
        return { src = src, target = cur, reload = '/lac reload' }
    end
    return { src = src, target = dir .. job .. '.lua', reload = '/lac load' }
end
local function open_draft(c, d, what)
    if (c == nil) or (d == nil) then return false end
    if (app.editor ~= nil) and app.editor.IsOpen() and app.editor.Dirty() then
        E.Note('Save or undo your edits first, then ' .. what .. ' again.', true)
        return false
    end
    open_editor(c, nil, nil, d)
    return (app.editor ~= nil) and app.editor.IsOpen() and (app.openFor == c.key)
end

-- a file the game loaded changed since (saved offline, or by hand): the game should reload to use it
local function stale(c)
    local h = c.world.hello or {}
    local at = tonumber(h.loadedAt)
    if at == nil then return false end
    local paths = { h.profile }
    if c.eng ~= nil then
        local ok, own = pcall(c.eng.CharConfigPath)
        if ok then paths[#paths + 1] = own end
        local ok2, shared = pcall(c.eng.SharedConfigPath)
        if ok2 then paths[#paths + 1] = shared end
    end
    for _, path in ipairs(paths) do
        local t = (type(path) == 'string') and fs.modified(path) or nil
        if (t ~= nil) and (t > at + 1) then return true end
    end
    return false
end

-- the game's item data (its cache file), shared by every character; DB_V: the layout this app reads (gclink's)
local DB_V = 3
local function load_db(path)
    if (app.dbLoad ~= nil) or (type(path) ~= 'string') then return end
    app.dbState = 'Reading the game\'s item data...'
    app.dbLoad = L.ReadResources(path, function(db, err)
        if db == nil then
            app.dbState = (app.db == nil) and 'No item data yet: start the game once with this app open.' or nil
            print('item data: ' .. tostring(err))
            return
        end
        local again = app.db ~= nil
        app.db = index_db(db)
        app.dbVersion = db.version or 1
        E.DB = app.db
        app.dbState = nil
        if again then
            E.Note('Item data made again.', false)
            if (gcmove ~= nil) and (gcmove.OnChange ~= nil) then pcall(gcmove.OnChange) end -- the editor reads again
        end
    end)
end

-- an item in its bags that the item data lacks: the game had an update; it makes the data again (once a session)
local function db_misses(c)
    for b = 0, 16 do
        for _, it in pairs(((c.world.bags or {})[b] or {}).items or {}) do
            local id = tonumber(it.Id)
            if (id ~= nil) and (id > 0) and (id < 0xFFFF) and (app.db.items[id] == nil) then return true end
        end
    end
    return false
end

-- == the link ==
L.On.hello = function(c)
    c.hellos = (c.hellos or 0) + 1 -- (a new hello: its MeebSwap loaded again, so a /lac reload sent before it is done)
    if c.eng == nil then c.eng = E.NewEngine(c) end
    if (app.db == nil) and (app.dbLoad == nil) then c.Send({ t = 'resources' }) end
end
-- its game's world is whole (a new connection's): the editor uses it from now
L.On.ready = function(c)
    E.FillEngine(c.eng, c.world.engine)
    c.wantOpen, c.dbChecked, c.reloading = true, false, false
    c.stale = stale(c)
    if not c.seen then E.Note(name_of(c) .. ' connected.', false) end
    c.seen = true
    L.Save(c)
end
L.On.part = function(c, name)
    if (name == 'engine') and (c.world.engine ~= nil) then E.FillEngine(c.eng, c.world.engine) end
end
L.On.resources = function(_, path)
    if (app.db ~= nil) and not app.dbFresh then return end
    app.dbFresh = false
    load_db(path)
end
L.On.refused = function(why) E.Note(why, true) end
L.On.icons = function(_, ids, bad)
    textures.Written(ids)
    if bad ~= nil then E.Note('Item icons: ' .. tostring(bad), true) end
end
L.On.report = function(c, text, bad)
    -- a game whose loaded MeebSwap is older than this app turns down the app's newer reloads (its link's list of
    -- commands): said for any game, with what to type there, since the app can't send that reload itself
    local cmd = type(text) == 'string' and string.match(text, 'not a command the app may run here: (/[%w ]+)$')
    if cmd ~= nil then
        E.Note(name_of(c) .. ' runs an older MeebSwap that turned down ' .. cmd .. '. In that game, type '
            .. '/addon reload luashitacast once (it loads the MeebSwap in its folder)'
            .. ((cmd ~= '/addon reload luashitacast') and (', then ' .. cmd) or '') .. '.', true)
        return
    end
    if c == app.active then
        E.Note(text, bad)
        if gcmove.OnChange ~= nil then pcall(gcmove.OnChange) end -- the editor reads the bags again
    end
end
L.On.draft = function(c, d) -- /meeb import @app: its draft, made by its game
    if type(d) ~= 'table' or (type(d.src) ~= 'string') then return end
    if (app.active ~= c) and (app.editor ~= nil) and app.editor.IsOpen() and app.editor.Dirty() then
        E.Note('Save or undo your edits first, then import again.', true)
        return
    end
    if open_draft(c, d, 'import') then
        E.Note('The import opened as a draft: To fill shows what is missing; Save makes it the job\'s file.', false)
    end
end
-- the editor's own drafts in the app (New job file: From my gear): opened here, as in game
function E.OnDraft(job, proposed, dir)
    local c = app.active
    if c == nil then return end
    local d, why = draft_spec(c, job, proposed, false)
    if d == nil then E.Note(why, false) return end
    open_draft(c, d, 'that')
end
L.On.drop = function(c)
    if c.changed then L.Save(c) end
    if (c == app.active) and (c.reopen == nil) and not c.reloading then -- (a reload asked for: it comes back)
        E.Note(name_of(c) .. ': the game is gone (reloading?). Editing goes on offline.', true)
    end
end

-- a character's world is whole: open its file, or (it came back) open again where Save left it
local function follow(c)
    if not c.wantOpen or (app.db == nil) or not L.Ready(c) then return end
    c.wantOpen = false
    if app.openFor == nil then
        open_editor(c)
    elseif app.openFor == c.key then
        local editing = app.editor and app.editor.IsOpen() and app.editor.Dirty() and (c.reopen == nil)
        if c.reopen ~= nil then
            local r = c.reopen
            c.reopen = nil
            open_editor(c, r.set, r.slot)
            if c.savedOffline and not c.online then
                E.Note('Saved. The game uses it from its next /lac reload or login.', false)
            end
            c.savedOffline = false
        elseif (not editing) and (gProfile.FilePath ~= nil) then
            -- reloaded, reconnected or changed job: the file as it is now (the same file: where it was)
            local set, slot = nil, nil
            if app.editor.IsOpen() and (c.openPath == (c.world.hello or {}).profile) then set, slot = app.editor.Where() end
            open_editor(c, set, slot)
        else
            activate(c) -- unsaved edits stay; the game's data is fresh
            E.Note(name_of(c) .. ': fresh game data; your unsaved edits are kept.', false)
        end
    end
end

-- == The strip, and what sits around the editor ==
local function strip_h() return math.max(STRIP, math.floor(((fontNow ~= nil) and fontNow.size or 17) + 17)) end
local function editing() return (app.editor ~= nil) and app.editor.IsOpen() end
local function offline_now() -- the open character's game is away: the bar under the strip says so
    local a = app.active
    return (a ~= nil) and editing() and (not a.online) and (not app.test)
end
-- the editor theme's own pictures and stitching (meeble's), nil for the others
local function theme_art()
    if (app.editor == nil) or (app.editor.ThemeArt == nil) then return nil end
    local ok, art = pcall(app.editor.ThemeArt)
    return ok and art or nil
end
local STITCH = 9 -- the theme's stitching under the strip (meeble: its belt's), its height
local function stitch_h() return (theme_art() ~= nil) and STITCH or 0 end
local function top_h() return strip_h() + stitch_h() + (offline_now() and BANNER or 0) end
-- a picture of the theme's (art.body, art.icon) from the game's common folder, beside the editor's files
local function art_image(name)
    if (name == nil) or (E.Root == nil) then return nil end
    return textures.Png(E.Root .. 'common/' .. name)
end
local function changes() -- unsaved edits in the open file
    if not editing() then return 0 end
    if app.editor.Changes ~= nil then return app.editor.Changes() end
    return app.editor.Dirty() and 1 or 0
end
local function u32(c, a) return cimgui.GetColorU32_Vec4(v4(c, a)) end
-- the theme's stitching (s: its band and mark colours, 0-255) across x..x+w at y, h tall: crosses on the band
local function stitch(dl, x, y, w, h, s)
    local band = { s.band[1] / 255, s.band[2] / 255, s.band[3] / 255, 1 }
    local mark = { s.mark[1] / 255, s.mark[2] / 255, s.mark[3] / 255, 1 }
    dl:AddRectFilled(cimgui.ImVec2_Float(x, y), cimgui.ImVec2_Float(x + w, y + h), u32(band), 0, 0)
    local r, step, cy = h * 0.3, h * 1.3, y + h / 2
    for cx = x + step / 2, x + w - r, step do
        dl:AddLine(cimgui.ImVec2_Float(cx - r, cy - r), cimgui.ImVec2_Float(cx + r, cy + r), u32(mark), 1.4)
        dl:AddLine(cimgui.ImVec2_Float(cx - r, cy + r), cimgui.ImVec2_Float(cx + r, cy - r), u32(mark), 1.4)
    end
end
local function text_w(t) return cimgui.CalcTextSize(t).x end
local function fit(t, w) -- the text cut to w pixels ('...' at its end), or as it is
    if (w <= 0) then return '' end
    if text_w(t) <= w then return t end
    local lo, hi = 0, #t
    while lo < hi do
        local mid = math.floor((lo + hi + 1) / 2)
        if text_w(string.sub(t, 1, mid) .. '...') <= w then lo = mid else hi = mid - 1 end
    end
    return string.sub(t, 1, lo) .. '...'
end

-- open another character's file: what a click on its button (or Ctrl+Tab) does
local function switch_to(c)
    if (c == nil) or (c == app.active) then return end
    if (changes() > 0) then
        E.Note('Save or undo your edits first, then switch character.', true)
    elseif L.Ready(c) and (app.db ~= nil) then
        open_editor(c)
    else
        E.Note(name_of(c) .. ': still reading its game.', false)
    end
end
-- connected, but its game has said nothing for a while (it beats every 5 s; a game with an older common: never)
local function quiet(c)
    return c.online and (c.beats == true) and ((love.timer.getTime() - (c.heardAt or 0)) > 15)
end
local function heard(c) return math.floor(love.timer.getTime() - (c.heardAt or love.timer.getTime())) end
local function forget(c) -- a character not connected: its saved data goes (its game connecting brings it back)
    if c.online then return end
    if app.openFor == c.key then
        if app.editor ~= nil then app.editor.Close() end
        app.openFor, app.active, app.title, app.status = nil, nil, 'MeebSuite', ''
    end
    L.Forget(c)
    E.Note(name_of(c) .. ' forgotten (its game connecting brings it back).', false)
end
local function reload_in_game(c) -- its job file, again (its files changed since it loaded them)
    if c.Send({ t = 'cmd', text = '/lac reload' }) then
        c.stale, c.reloading = false, true
        E.Note(name_of(c) .. ': reloading its job file...', false)
    end
end
-- Reloads to a game go one at a time, RELOAD_GAP seconds apart, and one already waiting is not queued again:
-- Ashita turns down a reload of an addon that is still reloading ("Addon is not currently in a valid state to be
-- reloaded"), so a burst of them only fills its chat. A /lac reload drops the link until the game's MeebSwap is
-- back: what is queued after it waits for that.
local RELOAD_GAP = 4
local function queue_reload(c, cmd) -- false: no game to send it to
    if not c.online then return false end
    c.rq = c.rq or {}
    for _, q in ipairs(c.rq) do if q == cmd then return true end end
    c.rq[#c.rq + 1] = cmd
    return true
end
-- the same reload sent to this game a moment ago, and the game has not done it yet (no new hello for /lac reload,
-- MeebUI's running file not newer for MeebUI's), with no install since: a second one would only be turned down
local function reload_pending(c, cmd)
    local s = c.sentRl and c.sentRl[cmd]
    local now = os.time()
    if (s == nil) or (now - s.at > 30) or (s.at < (updater.installedAt or 0)) then return false end
    if cmd == '/lac reload' then return (c.hellos or 0) == s.hellos end
    if cmd == '/addon reload meebui' then
        local r = goomui_running(c)
        return not ((r ~= nil) and (r.loaded ~= nil) and (r.loaded >= s.at))
    end
    return now - s.at < 10
end
local function pump_reloads(c, t)
    if (c.rq == nil) or (#c.rq == 0) or not c.online or (t < (c.rqAt or 0)) then return end
    local cmd = table.remove(c.rq, 1)
    if reload_pending(c, cmd) then
        E.Note(name_of(c) .. ': ' .. cmd .. ' not sent again (the one just sent is still under way).', false, nil, true)
        return
    end
    if not c.Send({ t = 'cmd', text = cmd }) then table.insert(c.rq, 1, cmd) return end
    c.sentRl = c.sentRl or {}
    c.sentRl[cmd] = { at = os.time(), hellos = c.hellos or 0 }
    if cmd == '/lac reload' then c.stale, c.reloading = false, true end
    -- (in the Log only: Home's line says how many games are reloading, not one note each)
    E.Note(name_of(c) .. ': ' .. cmd .. ' sent.', false, nil, true)
    c.rqAt = t + RELOAD_GAP
end
-- a game's reloads still going out (queued, or the last one under RELOAD_GAP ago): its buttons wait
local function reload_busy(c)
    return ((c.rq ~= nil) and (#c.rq > 0)) or (love.timer.getTime() < (c.rqAt or 0))
end
-- Check for updates: first the reloads waiting (an automatic install's), then each connected game whose MeebSwap or
-- MeebUI folder holds another version than it loaded (Home > Running's amber boxes): /lac reload, /addon reload meebui
-- (after its /lac reload, when both are due)
local function check_and_reload()
    if updater.Held() > 0 then updater.ReleaseHeld() end
    local later = {} -- the folders whose MeebUI reload already waits for their MeebSwap's
    for _, key in ipairs(L.order) do
        local c = L.chars[key]
        if c.online then
            local hl = c.world.hello or {}
            local root = install_root(hl.install)
            local h = health(root) or {}
            local function due(v, folder) return (v ~= nil) and (folder ~= nil) and (folder ~= '?') and (v ~= folder) end
            local gs = due(hl.gs, h.gs)
            if gs then queue_reload(c, '/lac reload') end
            local r = goomui_running(c)
            if due(r and r.v, h.gu) then
                -- (after its /lac reload: once its MeebSwap is back. One wait per folder: it goes to each of its games)
                if gs and (root ~= nil) then
                    if not later[root] then later[root] = true; updater.ReloadLater(root, '/addon reload meebui', os.time()) end
                elseif queue_reload(c, '/addon reload meebui') then
                    E.Note(name_of(c) .. ': /addon reload MeebUI sent.', false, nil, true)
                end
            end
        end
    end
    updater.Check()
end
-- Home's Reload MeebUI + MeebSwap: MeebUI first (where it runs), then /lac reload (that one drops the link until the
-- game's MeebSwap is back), each through the game's reload queue. LuAshitacast is not reloaded.
local function reload_game(c)
    if not c.online then return false end
    local r = goomui_running(c)
    if (r ~= nil) and (r.v ~= nil) then queue_reload(c, '/addon reload meebui') end
    return queue_reload(c, '/lac reload')
end
local function reload_everywhere()
    local n = 0
    for _, key in ipairs(L.order) do if reload_game(L.chars[key]) then n = n + 1 end end
    E.Note('MeebUI and MeebSwap reload in ' .. n .. ((n == 1) and ' game' or ' games') .. ', one after the other.', false)
end
-- games still reloading (queued or under RELOAD_GAP ago), and games connected
local function reloading_count()
    local n, of = 0, 0
    for _, key in ipairs(L.order) do
        local c = L.chars[key]
        if c.online then of = of + 1; if reload_busy(c) then n = n + 1 end end
    end
    return n, of
end
local function next_character(step)
    local n = #L.order
    if n < 2 then return end
    local at = 0
    for i, key in ipairs(L.order) do if L.chars[key] == app.active then at = i end end
    switch_to(L.chars[L.order[((at - 1 + step) % n) + 1]])
end

-- Ctrl+S: the editor's Save + reload (its review first, as the button)
local function ask_save()
    if editing() and (app.editor.AskSave ~= nil) then app.editor.AskSave() end
end

-- the pin: this window over every other one (windowed or borderless games), SDL 2.0.16+'s SDL_SetWindowAlwaysOnTop
local pinned = false
local sdl_lib -- (further down: LÖVE's own SDL2 through FFI)
local function pin(on)
    local lib = sdl_lib()
    local ok = lib and pcall(function() lib.SDL_SetWindowAlwaysOnTop(lib.SDL_GL_GetCurrentWindow(), on and 1 or 0) end)
    if ok then
        pinned = on
        love.filesystem.write('pin.txt', on and 'on' or 'off')
    else
        E.Note('Keeping the window on top did not work here.', true)
    end
end

local function tip(t) if cimgui.IsItemHovered(0) then cimgui.SetTooltip('%s', t) end end
local homeKey = nil -- Home's tester key box (char[256])
local homePingName = nil -- Home's name for the version list (char[32])
local homeKeyHow = false -- its steps shown
local homeUi = { keyEdit = false, notesAll = {} } -- the key box open to change a saved key; notes shown whole

-- == Motion: short eases (a button's hover colour, a card fading in, a note sliding up). While one runs, the app
-- draws at full speed (love.update skips its idle rate). ==
local function ease_to(cur, target, speed) -- toward target, the same speed at any frame rate
    local dt = math.min(0.1, love.timer.getDelta())
    local nxt = cur + (target - cur) * (1 - math.exp(-dt * speed))
    if math.abs(target - nxt) < 0.01 then nxt = target end
    if nxt ~= target then app.animating = true end
    return nxt
end

-- a button in one of the theme's colours: lighter under the mouse (eased in and out), lighter still pressed
local function lighten(c, k) return { c[1] + (1 - c[1]) * k, c[2] + (1 - c[2]) * k, c[3] + (1 - c[3]) * k, c[4] or 1 } end
local function mixc(a, b, t) return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, a[4] or 1 } end
local hov = {} -- button label -> how lit it is now (0..1)
local function button(label, col, textCol, full, width) -- full: a full-size button (a card's choices), else a small one; width: a full one's own (0: its label's)
    local face = mixc(col, lighten(col, 0.12), hov[label] or 0)
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Button, v4(face))
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_ButtonHovered, v4(face))
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_ButtonActive, v4(lighten(col, 0.24)))
    if textCol ~= nil then cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(textCol)) end
    local hit
    if full then hit = cimgui.Button(label, cimgui.ImVec2_Float(width or 0, 0)) else hit = cimgui.SmallButton(label) end
    cimgui.PopStyleColor((textCol ~= nil) and 4 or 3)
    hov[label] = ease_to(hov[label] or 0, cimgui.IsItemHovered(0) and 1 or 0, 18)
    return hit
end

-- a reload button: dimmed and inert while reloads are going out (why: its tip then)
local function reload_button(label, col, textCol, full, wait)
    if (wait ~= nil) and (wait ~= false) then
        local P = pal()
        button(label, P.btn, P.dim, full)
        tip(type(wait) == 'string' and wait or 'Reloads are going out: wait a moment.')
        return false
    end
    return button(label, col, textCol, full)
end
-- why Home's reload buttons wait now (nil: they don't): the app's own reloads after an update, or c's reloads
local function reload_wait(c)
    local lock = updater.ReloadLock()
    if lock > 0 then return 'The app is reloading the games after the update (about ' .. lock .. ' s more).' end
    if (c ~= nil) and reload_busy(c) then return name_of(c) .. ' is reloading: wait a moment.' end
    if c == nil then
        for _, key in ipairs(L.order) do
            if reload_busy(L.chars[key]) then return 'A game is reloading: wait a moment.' end
        end
    end
    return nil
end

-- A strip icon, drawn in the room the label's leading spaces leave (no icon font, no files): 14 px.
local function icon(dl, kind, P)
    local mn, mx = cimgui.GetItemRectMin(), cimgui.GetItemRectMax()
    local x, y = mn.x + 8, (mn.y + mx.y) / 2 - 7
    local function V(a, b) return cimgui.ImVec2_Float(x + a, y + b) end
    local col, soft = u32(P.text), u32(P.text, 0.72)
    if kind == 'chars' then -- two people
        dl:AddCircleFilled(V(10.6, 5.2), 2.0, soft, 12)
        dl:AddRectFilled(V(8.6, 8.6), V(13.6, 12.6), soft, 3, 0)
        dl:AddCircleFilled(V(5, 4.6), 2.4, col, 12)
        dl:AddRectFilled(V(1.4, 8.2), V(8.6, 12.8), col, 3, 0)
    elseif kind == 'log' then -- lines of text
        dl:AddLine(V(2, 3.5), V(12, 3.5), col, 1.6)
        dl:AddLine(V(2, 7), V(12, 7), col, 1.6)
        dl:AddLine(V(2, 10.5), V(9, 10.5), col, 1.6)
    elseif kind == 'pin' then
        dl:AddCircleFilled(V(7, 4.6), 3, col, 12)
        dl:AddLine(V(7, 7.6), V(7, 13.2), col, 1.6)
    elseif kind == 'update' then -- an arrow down
        dl:AddLine(V(7, 1.5), V(7, 10.5), col, 1.8)
        dl:AddLine(V(3, 7), V(7, 11), col, 1.8)
        dl:AddLine(V(11, 7), V(7, 11), col, 1.8)
        dl:AddLine(V(2, 13), V(12, 13), soft, 1.6)
    elseif kind == 'sets' then -- a grid of gear cards
        for i = 0, 1 do for j = 0, 1 do
            dl:AddRectFilled(V(1.5 + i * 6, 1.5 + j * 6), V(6 + i * 6, 6 + j * 6), (i + j == 1) and soft or col, 1, 0)
        end end
    elseif kind == 'bars' then -- a row of slots
        for i = 0, 2 do dl:AddRectFilled(V(1 + i * 4.6, 4), V(4.6 + i * 4.6, 10), col, 1, 0) end
    elseif kind == 'bug' then -- a little bug: head, body, legs and feelers
        dl:AddCircleFilled(V(7, 3.6), 1.8, col, 10)
        dl:AddCircleFilled(V(7, 8.4), 3.4, col, 12)
        for _, k in ipairs({ -1, 1 }) do
            dl:AddLine(V(7 + k * 2.6, 6.4), V(7 + k * 5.6, 4.8), soft, 1.3)
            dl:AddLine(V(7 + k * 3.2, 8.6), V(7 + k * 6, 8.6), soft, 1.3)
            dl:AddLine(V(7 + k * 2.6, 10.8), V(7 + k * 5.4, 13), soft, 1.3)
            dl:AddLine(V(7 + k * 0.8, 2.2), V(7 + k * 2.6, 0.2), soft, 1.3)
        end
    elseif kind == 'gear' then -- a cog: a ring and eight teeth
        for k = 0, 7 do
            local r = k * math.pi / 4
            dl:AddLine(V(7 + math.cos(r) * 3.6, 7 + math.sin(r) * 3.6), V(7 + math.cos(r) * 6.4, 7 + math.sin(r) * 6.4), col, 2.2)
        end
        dl:AddCircle(V(7, 7), 3.8, col, 12, 2.2)
    elseif kind == 'theme' then -- the theme's own accents
        dl:AddCircleFilled(V(2.6, 7), 2.6, u32(P.sel), 12)
        dl:AddCircleFilled(V(7.6, 7), 2.6, u32(P.ok), 12)
        dl:AddCircleFilled(V(12.6, 7), 2.6, u32(P.warn), 12)
    end
end

-- The theme button's list: the editor menu's own (gcedit.ThemeList), in this popup, in the theme's colours; when it
-- closes, a hovered preview goes back to the chosen theme.
local function theme_popup(P, id) -- (id: the popup's, one per window that opens it)
    local cols = { { cimgui.ImGuiCol_PopupBg, P.panel }, { cimgui.ImGuiCol_Border, P.edge },
        { cimgui.ImGuiCol_Button, P.btn }, { cimgui.ImGuiCol_ButtonHovered, P.btnHi },
        { cimgui.ImGuiCol_ButtonActive, P.selBg }, { cimgui.ImGuiCol_FrameBg, P.cell },
        { cimgui.ImGuiCol_CheckMark, P.sel }, { cimgui.ImGuiCol_Header, P.selBg },
        { cimgui.ImGuiCol_HeaderHovered, P.btnHi }, { cimgui.ImGuiCol_HeaderActive, P.selBg } }
    for _, kc in ipairs(cols) do cimgui.PushStyleColor_Vec4(kc[1], v4(kc[2], 1)) end
    cimgui.PushStyleVar_Vec2(cimgui.ImGuiStyleVar_WindowPadding, cimgui.ImVec2_Float(14, 12))
    cimgui.PushStyleVar_Float(cimgui.ImGuiStyleVar_PopupRounding, 8)
    local open = cimgui.BeginPopup(id, 0)
    if open then
        local ok, err = pcall(app.editor.ThemeList, app.themeOpening == true)
        app.themeOpening = false
        if (not ok) and not app.themeErr then
            app.themeErr = true
            E.Note('Theme list: ' .. tostring(err), true)
        end
        cimgui.EndPopup()
    end
    cimgui.PopStyleVar(2)
    cimgui.PopStyleColor(#cols)
    local was = (app.themeOpen == id)
    if (not open) and was and (app.editor.ThemeRestore ~= nil) then pcall(app.editor.ThemeRestore) end
    if open then app.themeOpen = id elseif was then app.themeOpen = nil end
end

-- == Home: the mascot (the theme's, or the one picked), what it has to say, the update, the characters ==
-- The mascots: Meeble (MeebSuite's own, first) and Daifuku (the meeble and daifuku themes'). The app has them inside
-- it (build.sh copies them from common\); run from source, from common\ itself. (Goomy and Shiny Goomy were here
-- before MeebSuite: a saved pick of theirs shows Meeble.)
local MASCOTS = {
    { key = 'meeble', name = 'Meeble', file = 'meeble_sit.png', face = 'meeble.png', h = 163 },
    { key = 'daifuku', name = 'Daifuku', file = 'daifuku_body.png', face = 'daifuku.png', h = 150 },
}
-- Home's Backdrop pick: behind every page, faint (bg_*.jpg beside main.lua; build.sh puts them in the app). Goomy
-- meadow and Goomy rain were taken out 12-15 (aryl): a saved pick of either shows Goomy forest.
local BACKDROPS = {
    { key = 'plain', name = 'Plain' },
    { key = 'apple', name = 'Goomy apple', file = 'bg_apple.jpg' },
    { key = 'meeble', name = 'Meeble cave', file = 'bg_meeble.jpg' },
    { key = 'grape', name = 'Grape daifuku', file = 'bg_grape.jpg' },
    { key = 'forest', name = 'Goomy forest', file = 'bg_forest.jpg' },
}
local BACKDROP_BY = {}
for _, b in ipairs(BACKDROPS) do BACKDROP_BY[b.key] = b end
local MASCOT_BY = {}
for _, m in ipairs(MASCOTS) do MASCOT_BY[m.key] = m end
local TIPS = {
    'Ctrl+Tab: the next character. Ctrl+S: review and save.',
    'Drop a GearSwap file on this window: it comes in as a draft.',
    'Hotbars: drag spells and abilities onto MeebUI\'s bars.',
    'On top keeps me over a windowed or borderless game.',
    'Right-click a character on the strip to forget one that left.',
    'Every save keeps the old file as a backup.',
}
local home = { hop = -10, tip = 0, pick = nil }
-- the editor's and Hotbars' window background: thinner with a backdrop picked, so the picture shows between the
-- panels (the panels stay solid)
-- with a backdrop: how strong the picture is behind the editor / Hotbars (Home's own: 22%), and the panels' and
-- cards' opacity (Home > Look, saved in backdrop.txt after the picture's key)
home.picA, home.panA = 0.45, 0.7
home.text = 'panel' -- the grey text: dim, bright (as the rest), panel (bright, and Home's rows on a panel)
local TEXT_MODES = { { 'dim', 'Dim' }, { 'bright', 'Bright' }, { 'panel', 'Bright on a panel' } }
local function bg_alpha() return home.bg and 0.2 or 0.88 end
local function panel_a() return home.bg and home.panA or 1 end
local function card_a() return home.bg and math.min(1, home.panA + 0.15) or 1 end
local function save_backdrop()
    love.filesystem.write('backdrop.txt', string.format('%s %.2f %.2f %s\n', home.bg or 'plain', home.picA, home.panA,
        home.text))
end
local function mascot_image(name, pixel)
    local t = textures.Own(name)
    if (t == nil) and folder then t = textures.Png(source .. '/../../common/' .. name) end
    if t == nil then t = art_image(name) end
    if (t ~= nil) and pixel and not t.nearest then textures.Filter(t.id, 'nearest'); t.nearest = true end
    return t
end
local function mascot()
    local k = home.pick
    if (k == nil) or (k == 'auto') then
        local th = editing() and (app.editor.ThemeName ~= nil) and app.editor.ThemeName() or nil
        k = MASCOT_BY[th] and th or 'meeble'
    end
    return MASCOT_BY[k] or MASCOTS[1]
end
-- the waiting updates in a few words: 'MeebSwap 0.9.5', 'MeebUI 2.1', 'MeebSwap 0.9.5 and MeebUI 2.1'
local function pending_words()
    local out = {}
    for _, it in ipairs(app.pending or {}) do out[#out + 1] = it.src.name .. ' ' .. it.version end
    return table.concat(out, ' and ')
end
local rep, report_open -- (the bug report, below: the strip's bug opens it)
-- One window over the app at a time: Characters, Set up and the report are centred over the app dimmed, and opening
-- one closes the others and the Log; the Log is a panel at the right that the rest narrows for (imgui.FillRect).
-- Home, the set editor, Hotbars and Shorthand are what is under them: opening one closes the windows over it.
local function close_overlays(keep)
    if keep ~= 'chars' then app.showChars = false end
    if keep ~= 'setup' then setup.Close() end
    if (keep ~= 'report') and (rep ~= nil) then rep.open = false end
    if keep ~= 'log' then app.showLog = false end
end
local function chars_open(on)
    if on then close_overlays('chars') end
    app.showChars = on
end
local function log_open(on)
    if on then close_overlays('log'); notes.unseen = 0 end
    app.showLog = on
end
local function home_open(on)
    app.showHome = on
    if on then hotbars.Close(); shorthand.Close(); close_overlays('log') end
end
local function setup_open() -- (over what is open, Home too: closed, that shows again)
    close_overlays('setup')
    shorthand.Close()
    setup.Open()
end
local function shorthand_open()
    app.backHome = app.showHome -- (opened from Home: closing it goes back there, not to the set editor)
    app.showHome = false
    close_overlays('log')
    hotbars.Close()
    setup.Close()
    shorthand.Open()
end

-- The set editor: what shows when nothing else covers it (Home, Hotbars, Shorthand and the windows over them closed)
local function sets_open()
    app.backHome = false
    home_open(false)
    hotbars.Close()
    shorthand.Close()
    close_overlays('log')
end

-- MeebSwap settings (the editor's own window), from the strip or Home: over the set editor, the rest closed
local function settings_open()
    if (app.editor == nil) or (app.editor.OpenSettings == nil) then return end
    app.backHome = false
    home_open(false)
    hotbars.Close()
    shorthand.Close()
    close_overlays(nil)
    app.editor.OpenSettings()
end

local HOME_GAP = 14 -- the strip: the room after Home, at its left end (a thin line in it)
-- the strip: Home at the left end, a button per character (a dot: green connected, amber quiet, grey not; its job in the job's colour),
-- the open file, and at the right: unsaved edits, Characters, the Log, the pin
local function draw_strip()
    local w = love.graphics.getWidth()
    local P = pal() -- the theme's: selected, connected, not connected
    cimgui.SetNextWindowPos(cimgui.ImVec2_Float(0, 0))
    cimgui.SetNextWindowSize(cimgui.ImVec2_Float(w, strip_h()))
    -- rounded, roomier buttons, as the editor's; its edge (the line under it) in the theme's
    cimgui.PushStyleVar_Vec2(cimgui.ImGuiStyleVar_WindowPadding, cimgui.ImVec2_Float(8, 7))
    cimgui.PushStyleVar_Vec2(cimgui.ImGuiStyleVar_FramePadding, cimgui.ImVec2_Float(8, 3))
    cimgui.PushStyleVar_Vec2(cimgui.ImGuiStyleVar_ItemSpacing, cimgui.ImVec2_Float(6, 4))
    cimgui.PushStyleVar_Float(cimgui.ImGuiStyleVar_FrameRounding, 6)
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_WindowBg, v4(P.bg))
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(P.text))
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Border, v4(P.edge))
    cimgui.Begin('##strip', nil, bit.bor(cimgui.ImGuiWindowFlags_NoTitleBar, cimgui.ImGuiWindowFlags_NoResize,
        cimgui.ImGuiWindowFlags_NoMove, cimgui.ImGuiWindowFlags_NoScrollbar, cimgui.ImGuiWindowFlags_NoSavedSettings))
    local space = text_w(' ')
    -- room before a label for its dot or icon (about 18 px: 4 spaces in Segoe UI, 2 in a monospace font)
    local IP = string.rep(' ', math.max(1, math.ceil(18 / math.max(1, space))))
    local dl = cimgui.GetWindowDrawList()
    local m = mascot()
    -- the right end (measured first: the characters' buttons get the room before it): unsaved edits (a click: Save's review), Characters, the Log (problems not seen yet: red), the pin
    local n = changes()
    local unsaved = (n > 0) and string.format(IP .. '%d unsaved##unsaved', n) or nil
    local logLabel = (notes.unseen > 0) and string.format(IP .. 'Log (%d)##log', notes.unseen) or IP .. 'Log##log'
    local themes = editing() and (app.editor.ThemeList ~= nil) -- (the theme list is the editor's)
    local themeName = themes and (app.editor.ThemeName ~= nil) and app.editor.ThemeName() or nil
    local themeLabel = IP .. ((type(themeName) == 'string') and (string.upper(string.sub(themeName, 1, 1))
        .. string.sub(themeName, 2)) or 'Theme') .. '##theme' -- the theme in use (Meeble), else Theme
    local labels = { 'Shorthand##shorthand', IP .. 'Characters##chars', logLabel, IP .. 'On top##pin' }
    if updater.REPORT_URL ~= '' then table.insert(labels, IP .. '##bug') end
    if app.active ~= nil then table.insert(labels, 1, IP .. 'Hotbars##hotbars') end
    if app.active ~= nil then table.insert(labels, 1, IP .. 'Settings##gsset') end
    if app.active ~= nil then table.insert(labels, 1, IP .. 'Set editor##sets') end
    if themes then table.insert(labels, 1, themeLabel) end
    if unsaved then table.insert(labels, 1, unsaved) end
    local right = 0
    for _, label in ipairs(labels) do right = right + text_w((string.gsub(label, '##.*$', ''))) + 16 + 6 end
    local rightX = w - 8 - (right - 6)
    cimgui.Dummy(cimgui.ImVec2_Float(0, 0)) -- (the line starts here, with Home)
    local upd = app.pending and (((#app.pending == 1) and (IP .. 'Update ' .. ((app.pending[1].src.key == 'goomswap')
        and app.pending[1].version or pending_words())) or (IP .. 'Updates (' .. #app.pending .. ')')) .. '##update') or nil
    -- Home leads the strip, at the left edge (the app's main button): the mascot, updates (an update waiting:
    -- named on it, glowing); the characters after it
    -- the mascot's face on it, nearly the strip's height (the label starts after it)
    local face = mascot_image(m.face, m.pixel)
    local fh = strip_h() - 4
    local fw = (face ~= nil) and (face.w * fh / face.h) or 0
    local pre = string.rep(' ', math.ceil((fw + 6) / math.max(1, text_w(' '))))
    local homeLabel = upd and (pre .. 'Home: ' .. string.gsub(string.gsub(upd, '##.*$', ''), '^%s+', '') .. '##home')
        or (pre .. 'Home & updates##home')
    cimgui.SameLine(0, 0)
    do -- Home (it glows while an update waits)
        -- always in the accent colour and outlined, so it reads as the main button; brighter while open
        local bg, fg, edge = app.showHome and lighten(P.save, 0.18) or P.save, nil, lighten(P.save, 0.45)
        if upd and not app.showHome then
            local glow = 0.5 + 0.5 * math.sin(love.timer.getTime() * 3)
            app.animating = true
            bg, fg, edge = mixc(P.okBg, P.ok, 0.25 * glow), P.ok, P.ok
        end
        -- a pill (the others are rounded boxes), set apart by a gap and a thin line after it
        cimgui.PushStyleVar_Float(cimgui.ImGuiStyleVar_FrameRounding, 99)
        if button(homeLabel, bg, fg) then home_open(not app.showHome) end
        cimgui.PopStyleVar(1)
        local mn, mx = cimgui.GetItemRectMin(), cimgui.GetItemRectMax()
        local r = (mx.y - mn.y) / 2
        dl:AddRect(mn, mx, u32(edge), r, 0, 2)
        if upd then dl:AddCircleFilled(cimgui.ImVec2_Float(mx.x - r * 0.4, mn.y + 2), 4, u32(P.ok), 12) end -- update badge
        local lx = mx.x + HOME_GAP / 2
        dl:AddLine(cimgui.ImVec2_Float(lx, mn.y + 2), cimgui.ImVec2_Float(lx, mx.y - 2), u32(P.dim, 0.5), 1)
        if face ~= nil then -- over the button's edges, in the strip's whole height; it hops while an update waits,
            -- and lifts a little under the mouse
            local t = love.timer.getTime()
            local hop = upd and (math.abs(math.sin(t * 4)) * 3) or 0
            if upd then app.animating = true end
            local fx, fy = mn.x + 2, (mn.y + mx.y - fh) / 2 - hop - 1.5 * (hov[homeLabel] or 0)
            dl:PushClipRect(cimgui.ImVec2_Float(0, 0), cimgui.ImVec2_Float(w, strip_h()), false)
            dl:AddImage(textures.Ref(face.id), cimgui.ImVec2_Float(fx, fy), cimgui.ImVec2_Float(fx + fw, fy + fh),
                cimgui.ImVec2_Float(0, 0), cimgui.ImVec2_Float(1, 1), 0xFFFFFFFF)
            dl:PopClipRect()
        end
        tip(upd and (pending_words() .. ': Home shows what it updates, then one click.')
            or ('Home: start here. Updates, Set up, characters, settings.'))
    end
    -- the characters' buttons in the room between Home and the right group: long names (FFXI allows 16 letters) are
    -- cut to fit ('...'), each the same width at most; the whole name is on its tooltip
    local nameMax = math.huge
    do
        local a = app.active
        local room = rightX - (cimgui.GetItemRectMax().x - cimgui.GetWindowPos().x) - HOME_GAP - 16
            - (((a ~= nil) and a.online and a.stale) and (text_w('Reload in game') + 28) or 0)
        local need, fixed, names = 0, {}, {}
        for i, key in ipairs(L.order) do
            local c = L.chars[key]
            local job = job_of(c)
            names[i] = name_of(c)
            fixed[i] = text_w(IP) + ((job ~= nil) and text_w(string.rep(' ', math.ceil(text_w(' ' .. job) / space))) or 0) + 16
            need = need + fixed[i] + text_w(names[i]) + ((i > 1) and 6 or 0)
        end
        if (#names > 0) and (need > room) then
            local lo, hi = 0, 0
            for i = 1, #names do hi = math.max(hi, text_w(names[i])) end
            while hi - lo > 1 do -- the widest name allowed so all fit
                local mid = math.floor((lo + hi) / 2)
                local t = 0
                for i = 1, #names do t = t + fixed[i] + math.min(text_w(names[i]), mid) + ((i > 1) and 6 or 0) end
                if t <= room then lo = mid else hi = mid end
            end
            nameMax = math.max(lo, text_w('Ab...'))
        end
    end
    for i, key in ipairs(L.order) do
        local c = L.chars[key]
        cimgui.SameLine(0, (i == 1) and HOME_GAP or -1) -- (the first after Home's gap and line)
        local on = (app.active == c)
        local full, job = name_of(c), job_of(c)
        local name = (text_w(full) > nameMax) and fit(full, nameMax) or full
        -- room for the dot before the name, and for the job after it (drawn over in its colour)
        local jobRoom = (job ~= nil) and string.rep(' ', math.ceil(text_w(' ' .. job) / space)) or ''
        -- a click opens that character's set editor from any page (Home, Updates, Hotbars...), in one click
        if button(IP .. name .. jobRoom .. '##ch' .. i, c.online and (on and P.save or P.okBg) or P.btn) then
            if not on then switch_to(c) end
            if app.active == c then sets_open() end -- (not switched: unsaved edits or still reading; it said why)
        end
        local mn, mx = cimgui.GetItemRectMin(), cimgui.GetItemRectMax()
        dl:AddCircleFilled(cimgui.ImVec2_Float(mn.x + 11, (mn.y + mx.y) / 2), 3.5,
            u32(quiet(c) and P.warn or (c.online and P.ok or P.dim), c.online and 1 or 0.7), 12)
        if job ~= nil then -- on a dark chip: its colour reads on any button (BLU on the selected blue)
            local jx, jw = mn.x + 8 + text_w(IP .. name .. ' '), text_w(job)
            dl:AddRectFilled(cimgui.ImVec2_Float(jx - 3, mn.y + 1), cimgui.ImVec2_Float(jx + jw + 3, mx.y - 1),
                u32(P.bg, 0.6), 4, 0)
            dl:AddText_Vec2(cimgui.ImVec2_Float(jx, mn.y), u32(JOB_COL[job] or P.dim), job, nil)
        end
        if cimgui.BeginPopupContextItem('##chmenu' .. i, 1) then -- right-click: forget a character not connected
            if c.online then
                cimgui.TextDisabled('Connected: its game is on.')
            elseif cimgui.Selectable_Bool('Forget ' .. full, false, 0, cimgui.ImVec2_Float(0, 0)) then
                forget(c)
            end
            cimgui.EndPopup()
        end
        tip(((name ~= full) and (full .. ': ') or '') .. (quiet(c) and ('Connected, but no word from its game for ' .. heard(c) .. ' s (minimized, busy or frozen?).')
            or (c.online and 'Connected to its game. Ctrl+Tab: the next character.')
            or ('Offline: its game data from ' .. when(c.savedAt) .. '. Edit and save; the game uses it at its next'
                .. ' /lac reload.')))
    end
    local a = app.active
    if (a ~= nil) and a.online and a.stale then
        cimgui.SameLine(0, 12)
        if reload_button('Reload in game##stale', P.warnBg, P.warn, false, reload_wait(a)) then queue_reload(a, '/lac reload') end
        tip('Its files changed since the game loaded them (saved here while it was away, or by hand). Reload so the'
            .. ' game uses them.')
    end
    -- the open file (or what the app is doing), cut to the room left
    local text = app.dbState or app.status
    if text ~= '' then
        cimgui.SameLine(0, 16)
        cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(P.dim))
        cimgui.TextUnformatted(fit(text, rightX - cimgui.GetCursorPosX() - 12))
        cimgui.PopStyleColor(1)
    end
    cimgui.SameLine(rightX, 0) -- (the right group: Set editor, Hotbars, Characters, Log, the theme, On top)
    if unsaved then
        if button(unsaved, P.warnBg, P.warn) then ask_save() end
        local mn, mx = cimgui.GetItemRectMin(), cimgui.GetItemRectMax()
        dl:AddCircleFilled(cimgui.ImVec2_Float(mn.x + 11, (mn.y + mx.y) / 2), 3.5, u32(P.warn), 12)
        tip('Unsaved edits. Click or Ctrl+S: review and save.')
        cimgui.SameLine()
    end
    if app.active ~= nil then -- the set editor: what shows when nothing else covers it
        local on = not (app.showHome or app.showChars or hotbars.IsOpen() or setup.IsOpen() or shorthand.IsOpen())
        if button(IP .. 'Set editor##sets', on and P.save or P.btn) and not on then sets_open() end
        icon(dl, 'sets', P)
        tip('The set editor: this character\'s gear sets.')
        cimgui.SameLine()
        if button(IP .. 'Settings##gsset', P.btn) then settings_open() end
        icon(dl, 'gear', P)
        tip('MeebSwap settings: how MeebSwap behaves in game, keys, modes, the bar, this file\'s tools and backups.')
        cimgui.SameLine()
        if button(IP .. 'Hotbars##hotbars', hotbars.IsOpen() and P.save or P.btn) then
            if not hotbars.IsOpen() then app.backHome = app.showHome end
            app.showHome = false
            close_overlays('log')
            hotbars.Toggle()
        end
        icon(dl, 'bars', P)
        tip(hotbars.IsOpen() and (app.backHome and 'Back to Home.' or 'Back to the set editor.') or 'MeebUI\'s hotbars for this character: drag actions onto'
            .. ' slots (MeebUI reads the change in game).')
        cimgui.SameLine()
    end
    if button('Shorthand##shorthand', shorthand.IsOpen() and P.save or P.btn) then -- (no icon: a smaller button)
        if shorthand.IsOpen() then shorthand.Close() else shorthand_open() end
    end
    tip(shorthand.IsOpen() and (app.backHome and 'Back to Home.' or 'Back to the set editor.') or 'Shorthand\'s file: its names, commands and settings.')
    cimgui.SameLine()
    if button(IP .. 'Characters##chars', app.showChars and P.save or P.btn) then chars_open(not app.showChars) end
    icon(dl, 'chars', P)
    tip('Every character: its game, its file, what needs doing.')
    cimgui.SameLine()
    if button(logLabel, app.showLog and P.save or P.btn, (notes.unseen > 0) and P.bad or nil) then log_open(not app.showLog) end
    icon(dl, 'log', P)
    tip(app.showLog and 'Close the Log.' or 'What the app said lately (a panel at the right).')
    cimgui.SameLine()
    if updater.REPORT_URL ~= '' then -- the bug: something wrong? collect the data and say what happened
        if button(IP .. '##bug', rep.open and P.save or P.btn) then report_open() end
        icon(dl, 'bug', P)
        tip('Something wrong? Press to send a report to the dev. Data is collected the moment you press it. No GitHub'
            .. ' account or email needed.')
        cimgui.SameLine()
    end
    if themes then
        if button(themeLabel, (app.themeOpen == '##gcapp_theme') and P.save or P.btn) then
            app.themeOpening = true
            cimgui.OpenPopup_Str('##gcapp_theme', 0)
        end
        icon(dl, 'theme', P)
        tip('Editor colours: a theme, its base, and whether backgrounds take its colour.')
        theme_popup(P, '##gcapp_theme')
        cimgui.SameLine()
    end
    if button(IP .. 'On top##pin', pinned and P.save or P.btn) then pin(not pinned) end
    icon(dl, 'pin', P)
    tip(pinned and 'On top of other windows. Click to let it go.'
        or 'Keep this window on top of the game (a windowed or borderless game).')
    cimgui.End()
    cimgui.PopStyleColor(3)
    cimgui.PopStyleVar(4)
end

local function flags(...) return bit.bor(cimgui.ImGuiWindowFlags_NoSavedSettings, ...) end

-- the theme's stitching under the strip (meeble), the width of the window
local function draw_stitch()
    local art = theme_art()
    if (art == nil) or (art.stitch == nil) then return end
    local w = love.graphics.getWidth()
    cimgui.SetNextWindowPos(cimgui.ImVec2_Float(0, strip_h()))
    cimgui.SetNextWindowSize(cimgui.ImVec2_Float(w, STITCH))
    cimgui.PushStyleVar_Vec2(cimgui.ImGuiStyleVar_WindowPadding, cimgui.ImVec2_Float(0, 0))
    cimgui.PushStyleVar_Float(cimgui.ImGuiStyleVar_WindowBorderSize, 0)
    cimgui.Begin('##stitch', nil, flags(cimgui.ImGuiWindowFlags_NoDecoration, cimgui.ImGuiWindowFlags_NoMove,
        cimgui.ImGuiWindowFlags_NoFocusOnAppearing, cimgui.ImGuiWindowFlags_NoNav, cimgui.ImGuiWindowFlags_NoInputs,
        cimgui.ImGuiWindowFlags_NoBackground))
    stitch(cimgui.GetWindowDrawList(), 0, strip_h(), w, STITCH, art.stitch)
    cimgui.End()
    cimgui.PopStyleVar(2)
end

-- the bar under the strip while the open character's game is away
local function draw_banner()
    if not offline_now() then return end
    local P, w, a = pal(), love.graphics.getWidth(), app.active
    cimgui.SetNextWindowPos(cimgui.ImVec2_Float(0, strip_h() + stitch_h()))
    cimgui.SetNextWindowSize(cimgui.ImVec2_Float(w, BANNER))
    cimgui.PushStyleVar_Vec2(cimgui.ImGuiStyleVar_WindowPadding, cimgui.ImVec2_Float(12, 4))
    cimgui.PushStyleVar_Float(cimgui.ImGuiStyleVar_WindowBorderSize, 0)
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_WindowBg, v4(P.warnBg))
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(P.warn))
    cimgui.Begin('##offline', nil, flags(cimgui.ImGuiWindowFlags_NoDecoration, cimgui.ImGuiWindowFlags_NoMove,
        cimgui.ImGuiWindowFlags_NoFocusOnAppearing, cimgui.ImGuiWindowFlags_NoNav))
    cimgui.TextUnformatted(fit('Offline: ' .. name_of(a) .. '\'s game isn\'t connected. You edit its last game data (from '
        .. when(a.savedAt) .. '); Save writes the file, and the game uses it at its next /lac reload or login.',
        w - 24))
    cimgui.End()
    cimgui.PopStyleColor(2)
    cimgui.PopStyleVar(2)
end

-- A card over the editor (the welcome, Characters, a drop's question): the theme's panel, rounded, an edge (edge: its
-- colour); at (x, y) by pivot (px, py), w wide, as tall as it needs. body(P) draws it; an error there is told once and
-- the card still ends (its Begin, End and colours always paired).
local CARD_PAD = 22
local focusCard = false -- (dim_behind: the next card comes to the front, over its dimmed backdrop)
-- an X at the right of the window's top line (true when clicked): lit under the mouse
local function close_x(P, id)
    local sz = cimgui.GetFrameHeight()
    cimgui.SameLine(cimgui.GetWindowWidth() - cimgui.GetStyle().WindowPadding.x - sz, 0)
    local clicked = cimgui.InvisibleButton('##x_' .. id, cimgui.ImVec2_Float(sz, sz), 0)
    local hot = cimgui.IsItemHovered(0)
    local mn = cimgui.GetItemRectMin()
    local dl = cimgui.GetWindowDrawList()
    if hot then
        dl:AddRectFilled(mn, cimgui.ImVec2_Float(mn.x + sz, mn.y + sz), u32(P.btn), 6, 0)
        cimgui.SetTooltip('%s', 'Close (Esc)')
    end
    local m, col = sz * 0.3, u32(hot and P.text or P.dim)
    dl:AddLine(cimgui.ImVec2_Float(mn.x + m, mn.y + m), cimgui.ImVec2_Float(mn.x + sz - m, mn.y + sz - m), col, 2)
    dl:AddLine(cimgui.ImVec2_Float(mn.x + sz - m, mn.y + m), cimgui.ImVec2_Float(mn.x + m, mn.y + sz - m), col, 2)
    return clicked
end
-- the app under the strip dimmed behind Characters, Set up or the report; a click there closes it (close). Shown
-- anew, it and then its card come to the front, so nothing else stacks over them while it is open.
local dimLast = {}
local function dim_behind(id, close)
    local x, y, w, h = imgui.FillRect()
    local fresh = dimLast[id] ~= (app.frame or 0) - 1
    dimLast[id] = app.frame or 0
    if fresh then cimgui.SetNextWindowFocus(); focusCard = true end
    cimgui.SetNextWindowPos(cimgui.ImVec2_Float(x, y), cimgui.ImGuiCond_Always, cimgui.ImVec2_Float(0, 0))
    cimgui.SetNextWindowSize(cimgui.ImVec2_Float(w, h), cimgui.ImGuiCond_Always)
    cimgui.PushStyleVar_Vec2(cimgui.ImGuiStyleVar_WindowPadding, cimgui.ImVec2_Float(0, 0))
    cimgui.PushStyleVar_Float(cimgui.ImGuiStyleVar_WindowRounding, 0)
    cimgui.PushStyleVar_Float(cimgui.ImGuiStyleVar_WindowBorderSize, 0)
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_WindowBg, cimgui.ImVec4_Float(0, 0, 0, 0.45))
    if cimgui.Begin('##dim_' .. id, nil, flags(cimgui.ImGuiWindowFlags_NoDecoration, cimgui.ImGuiWindowFlags_NoMove,
        cimgui.ImGuiWindowFlags_NoNav)) then
        if cimgui.InvisibleButton('##dimhit_' .. id, cimgui.ImVec2_Float(math.max(1, w), math.max(1, h)), 0) then
            close()
        end
    end
    cimgui.End()
    cimgui.PopStyleColor(1)
    cimgui.PopStyleVar(3)
end
local cardErr, cardSeen = {}, {} -- cardSeen: id -> { at = when it showed, frame = the last frame it was drawn }
local function card(id, x, y, px, py, w, edge, body)
    local P, t = pal(), love.timer.getTime()
    local seen = cardSeen[id]
    if (seen == nil) or (seen.frame < (app.frame or 0) - 1) then -- (shown anew: it fades in)
        seen = { at = t }
        cardSeen[id] = seen
    end
    seen.frame = app.frame or 0
    local alpha = math.min(1, (t - seen.at) / 0.14)
    if alpha < 1 then app.animating = true end
    cimgui.SetNextWindowPos(cimgui.ImVec2_Float(x, y), cimgui.ImGuiCond_Always, cimgui.ImVec2_Float(px, py))
    cimgui.SetNextWindowSize(cimgui.ImVec2_Float(w, 0), cimgui.ImGuiCond_Always)
    cimgui.PushStyleVar_Float(cimgui.ImGuiStyleVar_Alpha, alpha)
    cimgui.PushStyleVar_Vec2(cimgui.ImGuiStyleVar_WindowPadding, cimgui.ImVec2_Float(CARD_PAD, 18))
    cimgui.PushStyleVar_Float(cimgui.ImGuiStyleVar_WindowRounding, 10)
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_WindowBg, v4(P.panel))
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Border, v4(edge or P.edge))
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(P.text))
    if focusCard then cimgui.SetNextWindowFocus(); focusCard = false end
    if cimgui.Begin(id, nil, flags(cimgui.ImGuiWindowFlags_NoDecoration, cimgui.ImGuiWindowFlags_NoMove,
        cimgui.ImGuiWindowFlags_NoNav)) then
        local ok, err = pcall(body, P)
        if (not ok) and not cardErr[id] then
            cardErr[id] = true
            E.Note('Drawing ' .. id .. ': ' .. tostring(err), true)
        end
    end
    cimgui.End()
    cimgui.PopStyleColor(3)
    cimgui.PopStyleVar(3)
end
-- a card's title in the theme's accent, and Close at its right (closeId; true when clicked)
local function card_title(P, title, closeId)
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(P.sel))
    cimgui.TextUnformatted(title)
    cimgui.PopStyleColor(1)
    if closeId == nil then return false end
    return close_x(P, closeId)
end

-- the Log: a panel at the right, under the strip (the rest narrows for it: imgui.FillRect); newest first
local function log_w(w) return math.floor(math.min(520, math.max(320, w * 0.34))) end
local function draw_log()
    if not app.showLog then return end
    local P = pal()
    local W, H = love.graphics.getDimensions()
    local top, lw = top_h(), log_w(W)
    notes.unseen = 0
    cimgui.SetNextWindowPos(cimgui.ImVec2_Float(W - lw, top), cimgui.ImGuiCond_Always, cimgui.ImVec2_Float(0, 0))
    cimgui.SetNextWindowSize(cimgui.ImVec2_Float(lw, H - top), cimgui.ImGuiCond_Always)
    cimgui.PushStyleVar_Vec2(cimgui.ImGuiStyleVar_WindowPadding, cimgui.ImVec2_Float(16, 14))
    cimgui.PushStyleVar_Float(cimgui.ImGuiStyleVar_WindowRounding, 0)
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_WindowBg, v4(P.panel))
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Border, v4(P.edge))
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(P.text))
    if cimgui.Begin('##gcapp_logpanel', nil, flags(cimgui.ImGuiWindowFlags_NoDecoration, cimgui.ImGuiWindowFlags_NoMove,
        cimgui.ImGuiWindowFlags_NoNav)) then
        if card_title(P, 'Log', 'log') then app.showLog = false end
        cimgui.Spacing()
        local foot = cimgui.GetFrameHeightWithSpacing() + 4
        cimgui.BeginChild_Str('##log_list', cimgui.ImVec2_Float(0, -foot), 0, 0)
        cimgui.PushTextWrapPos(0)
        if #notes.list == 0 then cimgui.TextDisabled('Nothing yet.') end
        for _, n in ipairs(notes.list) do
            cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(n.bad and P.bad or P.text))
            cimgui.TextUnformatted(os.date('%H:%M', n.at) .. '  ' .. n.text)
            cimgui.PopStyleColor(1)
        end
        cimgui.PopTextWrapPos()
        cimgui.EndChild()
        if (#notes.list > 0) and button('Clear##gcapp_log', P.btn) then notes.list, notes.shown = {}, {} end
        cimgui.SameLine()
        if (#notes.list > 0) and button('Copy##gcapp_logcopy', P.btn) then
            local out = {}
            for k = #notes.list, 1, -1 do -- (oldest first, as it happened)
                local n = notes.list[k]
                out[#out + 1] = os.date('%H:%M:%S', n.at) .. '  ' .. (n.bad and 'ERR ' or '') .. n.text
            end
            love.system.setClipboardText(table.concat(out, '\n'))
            E.Note('The Log is copied.', false)
        end
    end
    cimgui.End()
    cimgui.PopStyleColor(3)
    cimgui.PopStyleVar(2)
end

-- no file open (no game yet, or none seen before): Meeble, what the app waits for, and each step as it is done
local function draw_welcome()
    if editing() or (hotbars.IsOpen() and (app.active ~= nil)) or app.showHome or setup.IsOpen() or shorthand.IsOpen() then
        return
    end
    local x, y, w, h = imgui.FillRect()
    card('##welcome', x + w / 2, y + h / 2, 0.5, 0.5, math.min(560, w - 40), nil, function(P)
        local inner = cimgui.GetContentRegionAvail().x
        local function centred(t, col)
            cimgui.SetCursorPosX(cimgui.GetCursorPosX() + math.max(0, (inner - text_w(t)) / 2))
            cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(col))
            cimgui.TextUnformatted(t)
            cimgui.PopStyleColor(1)
        end
        local art = theme_art()
        local body = (art ~= nil) and art_image(art.body) or nil -- the theme's own, else Meeble
        local goomy = body or mascot_image('meeble_sit.png')
        if goomy ~= nil then
            local gh = 150
            local gw = goomy.w * gh / goomy.h
            cimgui.SetCursorPosX(cimgui.GetCursorPosX() + math.max(0, (inner - gw) / 2))
            imgui.Image(goomy.id, { gw, gh })
        end
        centred('MeebSuite', P.sel)
        local online, seen = false, #L.order > 0
        for _, key in ipairs(L.order) do if L.chars[key].online then online = true end end
        local dots = string.rep('.', math.floor(love.timer.getTime() * 2) % 4)
        if L.server == nil then
            centred('Port ' .. L.PORT .. ' is taken: is MeebSuite already open?', P.bad)
        elseif app.dbState ~= nil then
            centred(app.dbState, P.dim)
        elseif online then
            centred('Opening the job file' .. dots, P.dim)
        else
            centred('Waiting for the game' .. dots, P.dim)
        end
        cimgui.Spacing()
        local dl = cimgui.GetWindowDrawList()
        if (art ~= nil) and (art.stitch ~= nil) then -- the line as the theme's stitching, edge to edge
            local p, wx, ww = cimgui.GetCursorScreenPos(), cimgui.GetWindowPos().x, cimgui.GetWindowWidth()
            dl:PushClipRect(cimgui.ImVec2_Float(wx, p.y), cimgui.ImVec2_Float(wx + ww, p.y + STITCH), false)
            stitch(dl, wx, p.y, ww, STITCH, art.stitch)
            dl:PopClipRect()
            cimgui.Dummy(cimgui.ImVec2_Float(0, STITCH))
        else
            cimgui.Separator()
        end
        cimgui.Spacing()
        local lineH = cimgui.GetTextLineHeight()
        local function step(done, t) -- a tick in a green disc when done, else an empty ring; its text beside
            local p = cimgui.GetCursorScreenPos()
            local cx, cy = p.x + 9, p.y + lineH / 2
            if done then
                dl:AddCircleFilled(cimgui.ImVec2_Float(cx, cy), 8, u32(P.ok), 16)
                dl:AddLine(cimgui.ImVec2_Float(cx - 4, cy), cimgui.ImVec2_Float(cx - 1, cy + 3), u32(P.panel), 2)
                dl:AddLine(cimgui.ImVec2_Float(cx - 1, cy + 3), cimgui.ImVec2_Float(cx + 4, cy - 3), u32(P.panel), 2)
            else
                dl:AddCircle(cimgui.ImVec2_Float(cx, cy), 8, u32(P.dim), 16, 1.5)
            end
            cimgui.Indent(28)
            cimgui.PushTextWrapPos(0)
            cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(done and P.dim or P.text))
            cimgui.TextUnformatted(t)
            cimgui.PopStyleColor(1)
            cimgui.PopTextWrapPos()
            cimgui.Unindent(28)
            cimgui.Spacing()
        end
        step(seen, 'Start the game with a MeebSwap job file loaded (copy examples\\<JOB>.lua into your character'
            .. ' folder, then /lac load).')
        step(online, 'It connects by itself within a few seconds. In game, /meeb app says whether it is connected'
            .. ' (/meeb app on if you turned it off); /lac reload after updating MeebSwap\'s common folder.')
        step(app.db ~= nil, 'The game writes its item data once (a few seconds); then the job file opens here.')
        cimgui.Spacing()
        if button('Set up a game folder##wel_setup', P.btn, nil, true) then setup_open() end
        tip('Not installed yet? Drop your Ashita folder: it puts MeebSwap in, adds the load lines, and job files.')
        cimgui.Spacing()
        cimgui.PushTextWrapPos(0)
        cimgui.TextDisabled('Characters seen before open here offline, from their last game data, with no game'
            .. ' running. Coming from GearSwap? With a character open, drop its job file on this window.')
        cimgui.PopTextWrapPos()
    end)
end

-- Characters: each one's game, data, file and what needs doing, a click from opening it
local function draw_chars()
    if not app.showChars then return end
    dim_behind('chars', function() app.showChars = false end)
    local x, y, w = imgui.FillRect()
    card('##characters', x + w / 2, y + 40, 0.5, 0, math.min(860, w - 40), nil, function(P)
        if card_title(P, 'Characters (' .. #L.order .. ')', 'chars') then app.showChars = false end
        cimgui.Spacing()
        if #L.order == 0 then
            cimgui.TextDisabled('None yet: a game with a MeebSwap job file loaded connects by itself.')
        elseif cimgui.BeginTable('##chars_t', 5, bit.bor(cimgui.ImGuiTableFlags_RowBg,
            cimgui.ImGuiTableFlags_BordersInnerH, cimgui.ImGuiTableFlags_SizingStretchProp),
            cimgui.ImVec2_Float(0, 0), 0) then
            -- the character's and the game's columns as wide as their text (a bigger font: no words run together)
            local cw, gw = text_w('Character'), text_w('connected')
            for _, key in ipairs(L.order) do
                local c = L.chars[key]
                cw = math.max(cw, text_w(name_of(c) .. ' ' .. (job_of(c) or '')))
                if not c.online then gw = math.max(gw, text_w('offline, data from Dec 31 00:00')) end
            end
            local FIXED = cimgui.ImGuiTableColumnFlags_WidthFixed
            cimgui.TableSetupColumn('Character', FIXED, cw + 30, 0)
            cimgui.TableSetupColumn('Game', FIXED, gw + 16, 0)
            for _, t in ipairs({ { 'Job file', 1.6 }, { 'Needs', 2.0 }, { '', 1.5 } }) do
                cimgui.TableSetupColumn(t[1], cimgui.ImGuiTableColumnFlags_WidthStretch, t[2], 0)
            end
            cimgui.TableHeadersRow()
            local dl = cimgui.GetWindowDrawList()
            local list = {}
            for _, key in ipairs(L.order) do list[#list + 1] = L.chars[key] end -- (a Forget below changes L.order)
            for i, c in ipairs(list) do
                local job = job_of(c)
                local col = quiet(c) and P.warn or (c.online and P.ok or P.dim) -- its dot and its game's words
                cimgui.TableNextRow(0, 0)
                cimgui.TableNextColumn()
                local p = cimgui.GetCursorScreenPos()
                dl:AddCircleFilled(cimgui.ImVec2_Float(p.x + 5, p.y + cimgui.GetTextLineHeight() / 2), 4, u32(col), 12)
                cimgui.SetCursorPosX(cimgui.GetCursorPosX() + 14)
                cimgui.TextUnformatted(name_of(c))
                if job ~= nil then
                    cimgui.SameLine()
                    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(JOB_COL[job] or P.dim))
                    cimgui.TextUnformatted(job)
                    cimgui.PopStyleColor(1)
                end
                cimgui.TableNextColumn()
                cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(col))
                cimgui.TextUnformatted(quiet(c) and ('connected, quiet ' .. heard(c) .. ' s')
                    or (c.online and 'connected' or ('offline, data from ' .. when(c.savedAt))))
                cimgui.PopStyleColor(1)
                cimgui.TableNextColumn()
                cimgui.TextUnformatted(string.match(tostring((c.world.hello or {}).profile), '[^\\/]+$') or '?')
                cimgui.TableNextColumn()
                local needs = {}
                if (c == app.active) and (changes() > 0) then needs[#needs + 1] = changes() .. ' unsaved' end
                if c.online and c.stale then needs[#needs + 1] = 'reload in game' end
                if c.reopen ~= nil then needs[#needs + 1] = 'its game reloading' end
                local upd = health_needs(c, needs)
                cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4((#needs > 0) and P.warn or P.dim))
                if #needs == 0 then cimgui.TextUnformatted('-') end
                for _, n in ipairs(needs) do cimgui.TextWrapped('%s', n) end
                cimgui.PopStyleColor(1)
                cimgui.TableNextColumn()
                if c == app.active then
                    cimgui.TextDisabled('open')
                elseif button('Open##chopen' .. i, P.save) then
                    switch_to(c)
                    if app.active == c then sets_open() end -- (Characters, and Home under it, close: its set editor)
                end
                if c.online and c.stale then
                    cimgui.SameLine()
                    if reload_button('Reload in game##chrl' .. i, P.warnBg, P.warn, false, reload_wait(c)) then queue_reload(c, '/lac reload') end
                end
                if upd and app.pending then
                    cimgui.SameLine()
                    if button('Update##chup' .. i, P.okBg, P.ok) then
                        app.showChars = false
                        home_open(true)
                    end
                    tip('Home has the update, one click.')
                end
                if not c.online then
                    cimgui.SameLine()
                    if button('Forget##chfg' .. i, P.btn) then forget(c) end
                end
            end
            cimgui.EndTable()
        end
        cimgui.Spacing()
        cimgui.PushTextWrapPos(0)
        cimgui.TextDisabled('Drop a GearSwap job file on this window: /meeb import makes a draft of it for the open'
            .. ' character, here or in its game (no game: here).')
        cimgui.PopTextWrapPos()
    end)
end

-- A GearSwap job file dropped on the window: checked, then the app asks where its draft opens (here or in the
-- game's set editor); then it goes into the open character's folder as <Name>_<JOB>.lua (as /meeb import's steps say)
-- and /meeb import runs in its game ('@app': the draft comes back here). No game: /meeb import's own code runs here.
local import_go
local function import_dropped(path)
    local c = app.active
    if c == nil then E.Note('Open a character first, then drop its GearSwap file here.', true) return end
    local base = string.match(tostring(path), '[^\\/]+$') or tostring(path)
    if not string.match(string.lower(base), '%.lua$') then E.Note(base .. ': not a .lua file.', true) return end
    local f = io.open(path, 'rb')
    if f == nil then E.Note('Cannot read ' .. base .. '.', true) return end
    local text = f:read('*a') or ''
    f:close()
    -- /meeb import reads any file that sets sets (a job file's get_sets, Mote's / Selindrile's init_gear_sets in a
    -- _Gear.lua...): one that never names them is not a GearSwap file
    if string.find(text, '%f[%w_]sets%f[^%w_]') == nil then
        E.Note(base .. ' has no GearSwap sets in it.', true)
        return
    end
    local job = nil -- its job from its name (the last one there: Sam_RUN.lua is RUN), else the character's own
    for word in string.gmatch((string.gsub(base, '%.[Ll][Uu][Aa]$', '')), '%a+') do
        if (#word == 3) and (JOB_COL[string.upper(word)] ~= nil) then job = string.upper(word) end
    end
    job = job or job_of(c)
    if job == nil then
        E.Note('Which job is ' .. base .. ' for? Name it <Name>_<JOB>.lua and drop it again.', true)
        return
    end
    local ask = { c = c, base = base, text = text, job = job, dir = string.match(tostring(path), '^(.*[\\/])') }
    if c.online then app.importAsk = ask else import_go(ask, true) end -- no game: only here
end

-- No game: /meeb import's own code (common\gcgsimport.lua) runs here, on the item data its game wrote last
local function import_here(c, name, job)
    if app.db == nil then E.Note('No item data yet: start the game once with this app open.', true) return end
    local okG, G = pcall(gFunc.LoadFile, 'common\\gcgsimport.lua')
    local okF, setFile = pcall(gFunc.LoadFile, 'common\\gcsetfile.lua')
    if (not okG) or (type(G) ~= 'table') or (not okF) or (type(setFile) ~= 'table') then
        E.Note('/meeb import did not load: ' .. tostring(okG and setFile or G), true)
        return
    end
    local ok, job2, proposed = pcall(G.Run, { name, job }, function(t) E.Note(t, false) end,
        function(t) E.Note(t, true) end, setFile)
    if not ok then E.Note('/meeb import: ' .. tostring(job2), true) return end
    if job2 == nil then return end -- (it said why)
    local d, why = draft_spec(c, job2, proposed, true)
    if d == nil then E.Note(why, true) return end
    if open_draft(c, d, 'import') then
        E.Note('The import opened as a draft: To fill shows what is missing; Save makes it the job\'s file.', false)
    end
end

-- Selindrile's <Name>-Items.lua (its gear.X), from beside the dropped file into the character's folder, where
-- /meeb import reads it (G.ItemsFile: <Name>-Items.lua beside the file). One there already is kept.
local function copy_items_file(ask, dir, char)
    if ask.dir == nil then return end
    local prefix = string.match(ask.base, '^([^_]+)_')
    if prefix == nil then return end
    local src = io.open(ask.dir .. prefix .. '-Items.lua', 'rb')
    if src == nil then return end
    local text = src:read('*a') or ''
    src:close()
    local to = dir .. tostring(char) .. '-Items.lua'
    local have = io.open(to, 'rb')
    if have ~= nil then have:close() return end
    local out = io.open(to, 'wb')
    if out ~= nil then out:write(text); out:close() end
end

import_go = function(ask, here)
    local c = ask.c
    if (not c.online) and (not here) then E.Note(name_of(c) .. ' is offline: In game needs its game.', true) return end
    if here and (app.editor ~= nil) and app.editor.IsOpen() and app.editor.Dirty() then
        E.Note('Save or undo your edits first, then drop the file again.', true)
        return
    end
    local h = c.world.hello or {}
    local dir = string.format('%sconfig/addons/luashitacast/%s_%u/', tostring(h.install or ''), tostring(h.char),
        tonumber(h.id) or 0) -- (Windows takes / too)
    if not fs.exists(dir) then fs.create_directory(dir) end
    local name = nil -- <Name>_<JOB>.lua; one there already with other text: _2, _3...
    for n = 1, 9 do
        local try = string.format('%s_%s%s.lua', tostring(h.char), ask.job, (n > 1) and ('_' .. n) or '')
        local g = io.open(dir .. try, 'rb')
        if g == nil then
            local out = io.open(dir .. try, 'wb')
            if out == nil then E.Note('Cannot write ' .. try .. ' in ' .. name_of(c) .. '\'s folder.', true) return end
            out:write(ask.text)
            out:close()
            name = try
            break
        end
        local same = (g:read('*a') == ask.text)
        g:close()
        if same then name = try break end
    end
    if name == nil then E.Note('Too many imported files in ' .. name_of(c) .. '\'s folder: tidy it first.', true) return end
    copy_items_file(ask, dir, h.char)
    if not c.online then import_here(c, name, ask.job) return end
    if c.Send({ t = 'cmd', text = '/lac fwd gcimport ' .. (here and '@app ' or '') .. name .. ' ' .. ask.job }) then
        E.Note(name .. ' is in ' .. name_of(c) .. '\'s folder; /meeb import runs in its game: its draft opens '
            .. (here and 'here.' or 'in the game\'s set editor.'), false)
    end
end

-- where the dropped file's draft opens: a small card over the editor
local function draw_import_ask()
    local ask = app.importAsk
    if ask == nil then return end
    local x, y, w, h = imgui.FillRect()
    card('##importask', x + w / 2, y + h / 3, 0.5, 0.5, math.min(520, w - 40), pal().sel, function(P)
        card_title(P, 'Import ' .. ask.base)
        cimgui.PushTextWrapPos(0)
        cimgui.TextUnformatted('As ' .. name_of(ask.c) .. '\'s ' .. ask.job .. ' draft. Where should it open?')
        cimgui.TextDisabled('Either way Save makes it the job\'s file (the old one kept as a backup).')
        cimgui.PopTextWrapPos()
        cimgui.Spacing()
        if button('In the app##imp_app', P.save, nil, true) then app.importAsk = nil; import_go(ask, true) end
        cimgui.SameLine()
        if button('In game##imp_game', P.btn, nil, true) then app.importAsk = nil; import_go(ask, false) end
        cimgui.SameLine()
        if button('Cancel##imp_no', P.btn, P.dim, true) then app.importAsk = nil end
    end)
end

-- what the mascot says: the news first, else how things stand, else (clicked) a tip
local function home_says()
    if home.say and (love.timer.getTime() < home.say.till) then return home.say.text end
    if home.tip > 0 then return TIPS[(home.tip - 1) % #TIPS + 1] end
    -- a newer update waiting says so first (not the last one's 'All new')
    if app.pending then return pending_words() .. ((#app.pending == 1) and ' is' or ' are') .. ' out. One click below.' end
    if app.justUpdated then return 'All new: ' .. app.justUpdated.to .. '! (from ' .. app.justUpdated.from .. ')' end
    if L.server == nil then return 'Port ' .. L.PORT .. ' is taken: is MeebSuite already open?' end
    local on = 0
    for _, key in ipairs(L.order) do if L.chars[key].online then on = on + 1 end end
    if on > 0 then return string.format('%d character%s connected. All up to date.', on, (on == 1) and '' or 's') end
    if #L.order > 0 then return 'Nobody online: their files still open here.' end
    return 'Waiting for the game...'
end

-- == Diagnostics: what a problem report needs, with names and folder paths left out (a game folder: its own name only,
-- as <Ashita>; any other full path: its last part only, as .../file.lua) ==
local function lit(x) return (string.gsub(x, '%p', '%%%0')) end
local function private_path(p)
    p = string.gsub(tostring(p), '\\', '/')
    for _, root in ipairs(updater.installs()) do
        local r = string.gsub(string.gsub(tostring(root), '\\', '/'), '/+$', '')
        if r ~= '' then p = string.gsub(p, lit(r), '<' .. (string.match(r, '([^/]+)$') or 'ashita') .. '>') end
    end
    p = string.gsub(p, '([Uu]sers/)[^/]+', '%1<you>') -- (first: a user name may have spaces)
    p = string.gsub(p, '/home/[^/]+', '/home/<you>')
    return (string.gsub(p, '%a:/[^%s"\']*', function(m) -- (stops at a space: a folder name with one leaves its rest)
        local last = string.match(string.gsub(m, '/+$', ''), '([^/]+)$')
        return (last ~= nil) and ('.../' .. last) or '...'
    end))
end
local function diagnostics()
    local out = {}
    local function add(...) out[#out + 1] = string.format(...) end
    local lv = { love.getVersion() }
    add('%s %s (%s, LOVE %d.%d.%d)', exe.name, tostring(updater.appVersion), love.system.getOS(), lv[1], lv[2], lv[3])
    add('Link: %s', (L.server ~= nil) and ('listening on ' .. L.PORT) or ('not listening: ' .. tostring(L.err)))
    add('Item data: %s', (app.db ~= nil) and ('layout ' .. tostring(app.db.version)) or 'none')
    for _, root in ipairs(updater.installs()) do
        local gs, gu = updater.SRC.goomswap, updater.SRC.goomui
        add('Ashita %s: MeebSwap %s, LuAshitacast %s, MeebUI %s', private_path(root), tostring(gs.installed(root) or '?'),
            tostring(updater.SRC.lac.installed(root) or 'not installed'),
            gu.present(root) and tostring(gu.installed(root) or '?') or 'not installed')
    end
    local names = {}
    for i, key in ipairs(L.order) do
        local c = L.chars[key]
        local h, pl = c.world.hello or {}, c.world.player or {}
        if h.char then names[#names + 1] = { h.char, 'Character ' .. i } end
        add('Character %d: %s, %s %s, link v%s, file %s, loaded %s', i, c.online and 'online' or 'offline',
            tostring(job_of(c) or '?'), tostring(pl.mainLevel or ''), tostring(h.v or '?'),
            tostring(h.profile and string.match(string.gsub(h.profile, '\\', '/'), '([^/]+)$') or 'none'),
            h.loadedAt and os.date('%Y-%m-%d %H:%M', h.loadedAt) or '?')
    end
    local l = updater.latest
    add('Updates: %s; newest MeebSwap %s, MeebUI %s%s', updater.Auto() and 'checked' or 'off',
        tostring(l.goomswap and l.goomswap.version or '?'), tostring(l.goomui and l.goomui.version or '?'),
        updater.err and ('; last: ' .. updater.err) or '')
    add('Recent notes:')
    for i = 1, math.min(12, #notes.list) do
        local n = notes.list[i]
        local text = n.text
        for _, nm in ipairs(names) do text = string.gsub(text, nm[1], nm[2]) end
        add('  %s %s%s', os.date('%H:%M', n.at), n.bad and '[problem] ' or '', private_path(text))
    end
    return table.concat(out, '\n')
end
local function url_encode(s)
    return (string.gsub(s, '[^%w%-%._~]', function(c) return string.format('%%%02X', string.byte(c)) end))
end
-- a new GitHub issue, filled in (the text the person types goes first; the diagnostics fold away at the end)
local function report_problem()
    local d = diagnostics()
    local function body(text)
        return 'What happened:\n\n\nWhat you expected:\n\n\n<details><summary>Diagnostics</summary>\n\n```\n'
            .. text .. '\n```\n</details>\n'
    end
    local b = url_encode(body(d))
    while (#b > 6000) and (#d > 200) do -- (a link's length has a limit: the oldest notes go first)
        d = string.sub(d, 1, #d - 300)
        b = url_encode(body(d .. '\n...'))
    end
    love.system.openURL('https://github.com/ary1l/goomswap/issues/new?body=' .. b)
end

-- the bug report: the bug in the strip (or Home's Report a problem) collects the diagnostics at that moment, then a small
-- card asks what it's about and what happened (Cancel or Esc closes it); Send hands it to updater.Report (MeebSuite's relay opens an issue on GitHub;
-- no account, no email, character names and the Windows user name left out)
local REPORT_CATS = { { 'Set editor', 'App' }, { 'Hotbars', 'App' }, { 'Characters / connection', 'App' },
    { 'Updates / install', 'App' }, { 'MeebSwap in game', 'GoomSwap' }, { 'MeebUI in game', 'goomui' },
    { 'Freeze / crash', 'App' }, { 'Other', 'Other' } }
rep = { open = false, text = nil, cat = 1, show = false, sending = false, said = nil, bad = false }
local function json_str(v) -- a JSON string (quotes, backslashes and control characters escaped)
    return '"' .. string.gsub(tostring(v), '[%c"\\]', function(c)
        local m = { ['"'] = '\\"', ['\\'] = '\\\\', ['\n'] = '\\n', ['\r'] = '\\r', ['\t'] = '\\t' }
        return m[c] or string.format('\\u%04x', string.byte(c))
    end) .. '"'
end
report_open = function()
    rep.info, rep.at, rep.crash = diagnostics(), os.date('%H:%M:%S'), nil -- (the moment it's pressed, not when it's sent)
    close_overlays('report')
    rep.open, rep.said, rep.bad, rep.focus = true, nil, false, true
end
-- crash files the addons save (MeebUI: config/addons/meebui/crash, MeebSwap: .../luashitacast/meebswap/crash; each
-- keeps its newest names in list.txt there): the newest one not offered yet, as a card (draw_crash) whose Send opens
-- the report with the file as its details; either button sets aside every one found with it (no card per old file).
-- Set aside: crashes.txt in the app's own folder. Looked at every 30 s.
rep.crashes = { seen = nil, new = nil, found = {}, next = 0 }
function rep.crash_check()
    local cr = rep.crashes
    local now = love.timer.getTime()
    if (now < cr.next) or rep.open or (cr.new ~= nil) then return end
    cr.next, cr.found = now + 30, {}
    if cr.seen == nil then
        cr.seen = {}
        for l in string.gmatch(love.filesystem.read('crashes.txt') or '', '[^\r\n]+') do cr.seen[l] = true end
    end
    for _, root in ipairs(updater.installs()) do
        for _, d in ipairs({ { 'config/addons/meebui/crash/', 6, 'MeebUI' },
            { 'config/addons/luashitacast/meebswap/crash/', 5, 'MeebSwap' } }) do
            local f = io.open(root .. d[1] .. 'list.txt', 'rb')
            local list = f and f:read('*a') or ''
            if f then f:close() end
            for name in string.gmatch(list, '[^\r\n]+') do
                local key = root .. d[1] .. name
                local g = (not cr.seen[key]) and io.open(key, 'rb')
                if g then
                    local text = g:read('*a')
                    g:close()
                    cr.found[#cr.found + 1] = key
                    if (cr.new == nil) or (string.match(name, '%d.*') > string.match(cr.new.name, '%d.*')) then
                        cr.new = { key = key, name = name, cat = d[2], who = d[3], text = text }
                    end
                end
            end
        end
    end
end
local function crash_seen(cr)
    for _, k in ipairs(cr.found) do cr.seen[k] = true end
    local keys = {}
    for k in pairs(cr.seen) do keys[#keys + 1] = k end
    love.filesystem.write('crashes.txt', table.concat(keys, '\n') .. '\n')
    cr.new = nil
end
local function draw_crash()
    local cr = rep.crashes
    rep.crash_check()
    if rep.open or (cr.new == nil) then return end
    local x, y, w = imgui.FillRect()
    local n = cr.new
    local Y, M, D, h, m = string.match(n.name, '(%d%d%d%d)(%d%d)(%d%d)%-(%d%d)(%d%d)')
    card('##crash', x + w / 2, y + 40, 0.5, 0, math.min(460, w - 40), nil, function(P)
        card_title(P, n.who .. ' hit an error')
        cimgui.TextWrapped('%s', 'It saved the details' .. (Y and (' on ' .. Y .. '-' .. M .. '-' .. D .. ' at ' .. h .. ':' .. m) or '')
            .. ': the error, its version, zone and job. No names.')
        cimgui.Spacing()
        if button('Send crash report##crash_send', P.save, nil, true) then
            rep.info, rep.at, rep.crash = n.text, os.date('%H:%M:%S'), n.name
            rep.cat = string.find(n.text, 'gcedit', 1, true) and 1 or n.cat -- (editor crash: Set editor)
            rep.open, rep.said, rep.bad, rep.focus = true, nil, false, true
            crash_seen(cr)
        end
        cimgui.SameLine(0, 8)
        if button('Not now##crash_skip', P.btn, nil, true) then crash_seen(cr) end
        tip('It stays in the game folder; this card won\'t show it again.')
    end)
end
local function draw_report()
    if not rep.open then return end
    if rep.text == nil then rep.text = ffi.new('char[4000]') end
    dim_behind('report', function() rep.open = false end)
    local x, y, w = imgui.FillRect()
    if rep.focus then cimgui.SetNextWindowFocus(); rep.focus = false end
    card('##report', x + w / 2, y + 40, 0.5, 0, math.min(520, w - 40), nil, function(P)
        local m = mascot()
        local face = mascot_image(m.face, m.pixel)
        if face ~= nil then
            imgui.Image(face.id, { math.floor(face.w * 44 / face.h + 0.5), 44 })
            cimgui.SameLine(0, 12)
        end
        cimgui.BeginGroup()
        card_title(P, 'Something went wrong?')
        cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(P.ok))
        cimgui.TextUnformatted(rep.crash and 'From the crash file, as saved.' or ('Data was collected (' .. tostring(rep.at) .. ').'))
        cimgui.PopStyleColor(1)
        cimgui.EndGroup()
        cimgui.Spacing()
        local iw = cimgui.GetContentRegionAvail().x
        cimgui.TextDisabled('%s', 'What is it about?')
        cimgui.SetNextItemWidth(iw)
        if cimgui.BeginCombo('##rep_cat', REPORT_CATS[rep.cat][1], 0) then
            for i, c in ipairs(REPORT_CATS) do
                if cimgui.Selectable_Bool(c[1] .. '##rep_c' .. i, i == rep.cat, 0, cimgui.ImVec2_Float(0, 0)) then
                    rep.cat = i
                end
            end
            cimgui.EndCombo()
        end
        local p = cimgui.GetCursorScreenPos()
        cimgui.InputTextMultiline('##rep_text', rep.text, 4000,
            cimgui.ImVec2_Float(iw, cimgui.GetTextLineHeight() * 6 + 8), 0, nil, nil)
        local text = string.gsub(string.gsub(ffi.string(rep.text), '^%s+', ''), '%s+$', '')
        if (text == '') and not cimgui.IsItemActive() then -- the example, inside the empty box
            cimgui.GetWindowDrawList():AddText_Vec2(cimgui.ImVec2_Float(p.x + 6, p.y + 4), u32(P.dim),
                'like: I dragged a ring onto a set and it vanished', nil)
        end
        local can = ((#text >= 10) or (rep.crash ~= nil)) and not rep.sending
        local send = button((rep.sending and 'Sending...' or 'Send report to dev') .. '##rep_send', can and P.save or P.btn,
            nil, true)
        if (#text < 10) and (rep.crash == nil) and not rep.sending then tip('Write a little about what happened first.') end
        cimgui.SameLine(0, 8)
        if button('Cancel##rep_cancel', P.btn, nil, true) then rep.open = false end
        tip('Close without sending (Esc does the same). What you wrote stays for next time.')
        if send and not can and not rep.sending then
            rep.said, rep.bad = 'Not sent yet: write at least 10 characters about what happened (' .. #text .. ' so far).', true
        end
        if send and can then
            rep.sending, rep.said = true, nil
            local c = REPORT_CATS[rep.cat]
            local body = string.format('{"part":"%s","category":%s,"version":"%s","text":%s,"info":%s}', c[2],
                json_str(c[1]), tostring(updater.appVersion or '?'), json_str((text ~= '') and text or '(crash file, no note)'),
                json_str(rep.info))
            updater.Report(body, function(ok, r)
                rep.sending = false
                if ok then
                    rep.said, rep.bad = 'Got it, thank you! It\'s report #' .. r .. '.', false
                    ffi.fill(rep.text, 4000)
                    E.Note('Bug report sent (#' .. r .. ').', false, true)
                else
                    rep.said, rep.bad = 'Not sent: ' .. tostring(r) .. '. Try again, or Copy diagnostics on Home.', true
                end
            end)
        end
        if rep.said then
            cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(rep.bad and P.bad or P.ok))
            cimgui.TextWrapped('%s', rep.said)
            cimgui.PopStyleColor(1)
        end
        cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Button, v4(P.panel, 0))
        cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(P.dim))
        if cimgui.SmallButton((rep.show and 'Hide what gets sent' or 'What gets sent') .. '##rep_show') then
            rep.show = not rep.show
        end
        cimgui.PopStyleColor(2)
        tip('It goes to MeebSuite\'s private bug list, without your name or email.')
        if rep.show then
            local lh = cimgui.GetTextLineHeightWithSpacing()
            cimgui.BeginChild_Str('##rep_preview', cimgui.ImVec2_Float(iw, lh * 10 + 10), cimgui.ImGuiChildFlags_Borders, 0)
            cimgui.TextUnformatted('About: ' .. REPORT_CATS[rep.cat][1] .. '\n\n'
                .. ((text ~= '') and text or '(what you write)') .. '\n\n' .. tostring(rep.info))
            cimgui.EndChild()
        end
    end)
end

-- a release's notes (from the update check's saved answer), in a short scrolling box; the page link under it
local notesCache = {}
local function notes_of(key, version)
    local ck = key .. ' ' .. tostring(version)
    if notesCache[ck] == nil then notesCache[ck] = updater.Notes(key, version) or false end
    return notesCache[ck]
end
local function release_notes(P, key, version, page, title, id, w)
    local lines = notes_of(key, version)
    cimgui.TextDisabled('%s', 'What\'s new in ' .. title)
    if lines and (#lines > 0) then
        local function draw(l)
            if l.heading then
                cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(P.sel))
                cimgui.TextWrapped('%s', l[1])
                cimgui.PopStyleColor(1)
            else
                cimgui.TextWrapped('%s', l[1])
            end
        end
        -- the first 3 lines that say something (headings left out), the rest behind Show all
        local short, n = {}, 0
        for _, l in ipairs(lines) do
            if not l.heading then n = n + 1; if #short < 3 then short[#short + 1] = l end end
        end
        local all = homeUi.notesAll[id] or (n <= 3)
        if all then
            local lh = cimgui.GetTextLineHeightWithSpacing()
            cimgui.BeginChild_Str('##notes' .. id, cimgui.ImVec2_Float(w or 0, math.min(#lines, 8) * lh + 10), cimgui.ImGuiChildFlags_Borders, 0)
            for _, l in ipairs(lines) do draw(l) end
            cimgui.EndChild()
        else
            if w then cimgui.PushTextWrapPos(cimgui.GetCursorPosX() + w) end
            for _, l in ipairs(short) do draw(l) end
            if w then cimgui.PopTextWrapPos() end
        end
        if n > 3 then
            if cimgui.SmallButton((all and 'Show fewer' or ('Show all (' .. n .. ')')) .. '##notes_all' .. id) then
                homeUi.notesAll[id] = not all
            end
        end
    else
        cimgui.TextUnformatted('(no notes written for this one)')
    end
    if page then
        if button('On GitHub##notes_page' .. id, P.btn, nil, true) then love.system.openURL(page) end
    end
end

-- Home, top: the mascot, bobbing (a hop when clicked), its speech bubble and the app's name and version under it.
-- Returns the mascot, the top of its column and its height, and the bubble's left edge and width.
local function home_mascot(P, t, x, y, h, cx, colW, dl)
    -- the mascot, bobbing (a hop when clicked), and its speech bubble beside it
    local m = mascot()
    local img = mascot_image(m.file, m.pixel)
    local top = y + math.max(24, h * 0.08)
    local mw, mh = 120, 150
    if img ~= nil then
        mh = m.scale and (img.h * m.scale) or m.h
        local uw = m.uv and ((m.uv[3] - m.uv[1]) * img.w) or img.w
        local uh = m.uv and ((m.uv[4] - m.uv[2]) * img.h) or img.h
        mw = m.scale and (img.w * m.scale) or math.floor(uw * mh / uh + 0.5)
    end
    local focusedNow = love.window.hasFocus()
    local since = t - home.hop
    local bob = focusedNow and (math.sin(t * 2.2) * 3) or 0
    local hop = (since < 0.45) and (-math.sin(since / 0.45 * math.pi) * 22) or 0
    if focusedNow then app.animating = true end
    local mx, my = x + cx, top + bob + hop
    cimgui.SetCursorScreenPos(cimgui.ImVec2_Float(mx, top - 4))
    if cimgui.InvisibleButton('##mascot', cimgui.ImVec2_Float(mw, mh + 8), 0) then
        home.hop, home.tip = t, home.tip + 1
        app.justUpdated = nil
    end
    tip('Click me for a tip.')
    if img ~= nil then
        local uv = m.uv or { 0, 0, 1, 1 }
        -- (a soft shadow that shrinks as it hops)
        local sh = 1 + hop / 60
        dl:AddEllipseFilled(cimgui.ImVec2_Float(mx + mw / 2, top + mh + 2), cimgui.ImVec2_Float(mw * 0.34 * sh, 6 * sh),
            u32({ 0, 0, 0, 1 }, 0.35), 0, 24)
        dl:AddImage(textures.Ref(img.id), cimgui.ImVec2_Float(mx, my), cimgui.ImVec2_Float(mx + mw, my + mh),
            cimgui.ImVec2_Float(uv[1], uv[2]), cimgui.ImVec2_Float(uv[3], uv[4]), 0xFFFFFFFF)
    end
    -- the bubble
    local says = home_says()
    local bx, bw = mx + mw + 26, colW - mw - 26
    local pad = 14
    local th = cimgui.CalcTextSize(says, nil, false, bw - pad * 2).y
    local by = top + math.max(0, mh * 0.35 - th / 2 - pad)
    local bh = th + pad * 2
    dl:AddRectFilled(cimgui.ImVec2_Float(bx, by), cimgui.ImVec2_Float(bx + bw, by + bh), u32(P.panel), 12, 0)
    dl:AddRect(cimgui.ImVec2_Float(bx, by), cimgui.ImVec2_Float(bx + bw, by + bh), u32(P.edge), 12, 0, 1)
    local ty = by + math.min(bh - 12, 22)
    dl:AddTriangleFilled(cimgui.ImVec2_Float(bx + 1, ty - 8), cimgui.ImVec2_Float(bx - 12, ty),
        cimgui.ImVec2_Float(bx + 1, ty + 8), u32(P.panel))
    dl:AddLine(cimgui.ImVec2_Float(bx, ty - 8), cimgui.ImVec2_Float(bx - 12, ty), u32(P.edge), 1)
    dl:AddLine(cimgui.ImVec2_Float(bx - 12, ty), cimgui.ImVec2_Float(bx, ty + 8), u32(P.edge), 1)
    cimgui.SetCursorScreenPos(cimgui.ImVec2_Float(bx + pad, by + pad))
    cimgui.PushTextWrapPos(cimgui.GetCursorPosX() + bw - pad * 2)
    local said = home.say and (says == home.say.text) and home.say or nil -- (the key test's word: green or red)
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(said and (said.ok and P.ok or P.bad)
        or ((app.pending or app.justUpdated) and P.ok or P.text)))
    cimgui.TextUnformatted(says)
    cimgui.PopStyleColor(1)
    cimgui.PopTextWrapPos()
    -- its name and the version, under the bubble
    cimgui.SetCursorScreenPos(cimgui.ImVec2_Float(bx + 4, by + bh + 10))
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(P.text))
    cimgui.TextUnformatted('MeebSuite') -- (its version: on the updates card)
    cimgui.PopStyleColor(1)
    cimgui.SameLine(0, 10)
    cimgui.TextDisabled('%s', 'with ' .. m.name)
    return m, top, mh, bx, bw
end
-- Home, under the update settings: dev and alpha builds
-- Home: a small coloured heading over a group of settings
local function home_group(P, title)
    cimgui.Spacing()
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(P.text))
    cimgui.TextUnformatted(title)
    cimgui.PopStyleColor(1)
end
-- a closed group under the update button: one small button shows or hides it (closed at each start)
local function home_fold(P, title, key, force)
    cimgui.Spacing()
    local open = (homeUi[key] == true) or force
    if button((open and 'Hide ' or 'Show ') .. title .. '##home_fold_' .. key, P.btn, P.text) then
        homeUi[key] = not open
    end
    return open
end
local function home_builds(P, bw)
    local io = cimgui.GetIO()
    local ca = io.KeyCtrl and io.KeyAlt and not io.KeyShift
    local held = ca and (love.keyboard.isDown('d') or love.keyboard.isDown('a'))
    if not (updater.Dev() or updater.Alpha() or held) then return end
    if not home_fold(P, 'tester settings', 'testers', held) then return end
    if updater.Dev() or (ca and love.keyboard.isDown('d')) then
        local dbox = ffi.new('bool[1]', updater.Dev())
        if cimgui.Checkbox('Dev builds (test versions, may break)##home_dev', dbox) then updater.SetDev(dbox[0]) end
        tip('Test builds: MeebSwap and MeebUI from their dev branch, made on each change (may break). Off again: the'
            .. ' next release replaces them.')
        if updater.Dev() then -- the tester key: dev and alpha builds are in MeebSuite's private repos
            if homeKey == nil then homeKey = ffi.new('char[256]') end
            local has = updater.Key() ~= ''
            if has and not homeUi.keyEdit then -- a saved key: one line, the box only to change it
                cimgui.AlignTextToFramePadding()
                cimgui.TextDisabled('%s', 'Tester key saved')
                cimgui.SameLine(0, 10)
                if button('Test key##home_keytest', P.btn, nil, true) then updater.TestKey() end
                cimgui.SameLine(0, 6)
                if button('Change##home_keychg', P.btn, nil, true) then homeUi.keyEdit = true end
                cimgui.SameLine(0, 6)
                if button('Forget##home_keydel', P.btn, nil, true) then updater.SetKey('') end
            else
                cimgui.SetNextItemWidth(text_w('github_pat_0000000000000000'))
                cimgui.InputTextWithHint('##home_key', has and 'paste the new key' or 'paste your tester key', homeKey,
                    256, cimgui.ImGuiInputTextFlags_Password or 0, nil, nil)
                cimgui.SameLine(0, 6)
                if button('Save key##home_keysave', P.save, nil, true) and (ffi.string(homeKey) ~= '') then
                    updater.SetKey(ffi.string(homeKey))
                    ffi.fill(homeKey, 256)
                    homeUi.keyEdit = false
                    updater.TestKey() -- (then checks for updates, when the key works)
                end
                if has then
                    cimgui.SameLine(0, 6)
                    if button('Cancel##home_keyno', P.btn, nil, true) then ffi.fill(homeKey, 256); homeUi.keyEdit = false end
                end
            end
            local kt = updater.keyTest
            if kt ~= nil then
                cimgui.PushTextWrapPos(cimgui.GetCursorPosX() + bw - 8)
                cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4((kt.state == 'ok') and P.ok
                    or ((kt.state == 'bad') and P.bad or P.dim)))
                cimgui.TextUnformatted(kt.text)
                cimgui.PopStyleColor(1)
                cimgui.PopTextWrapPos()
            elseif has then
                cimgui.TextDisabled('%s', 'Key saved, not tested yet: Test key.')
            end
            tip('Dev and alpha builds come from MeebSuite\'s private repos. Your key stays on this PC (%APPDATA%\\goomswap-companion\\key.txt;'
                .. ' Forget deletes it) and goes only to GitHub, for those downloads.')
            if button((homeKeyHow and 'Hide how to get a key' or 'How to get a tester key') .. '##home_keyhow', P.btn, nil, true) then
                homeKeyHow = not homeKeyHow
            end
            if homeKeyHow then
                cimgui.PushTextWrapPos(cimgui.GetCursorPosX() + bw - 8)
                cimgui.TextUnformatted('1. Accept the invite to MeebSuite\'s GitHub organization (GitHub email; github.com/GoomSuite, or github.com/MeebSuite once renamed).\n'
                    .. '2. Open github.com/settings/personal-access-tokens/new (Fine-grained tokens > Generate new token).\n'
                    .. '3. Name: MeebSuite app. Resource owner: that organization. Expiration: your pick.\n'
                    .. '4. Repository access: Only select repositories > goomswap-dev and goomui-dev (meebswap-dev and meebui-dev once renamed).\n'
                    .. '5. Permissions > Repository permissions > Contents: Read-only. Nothing else.\n'
                    .. '6. Generate token, copy it, paste it here, Save key.\n'
                    .. 'If MeebSuite asks an owner to approve tokens, it works once approved.')
                cimgui.PopTextWrapPos()
            end
        end
    end
    -- alpha builds (the owner's): hidden unless on, or Ctrl + Alt + A held over Home
    if updater.Alpha() or (ca and love.keyboard.isDown('a')) then
        local abox = ffi.new('bool[1]', updater.Alpha())
        if cimgui.Checkbox('Alpha builds (untested, before dev)##home_alpha', abox) then updater.SetAlpha(abox[0]) end
        tip('Builds from the alpha branch: new work before testers get it on dev. Off: back to dev builds.')
    end
end
-- Home > Running: what each connected game runs now
local function home_running(P, x0, nameW, name_cell)
    -- Home > Characters: a row a character: its button (name_cell; nameW wide), then what its game runs now, a column
    -- per addon (MeebSwap, MeebUI, LuAshitacast): its version, warn coloured when its folder holds another one (a
    -- reload is due); then the game's own Reload (MeebUI and MeebSwap, one after the other). Offline: one dim word.
    -- The heads go on the card title's line (the caller drew the title just before).
    local on = {}
    for _, key in ipairs(L.order) do on[#on + 1] = L.chars[key] end
    if #on > 0 then
        local cellW = 14 + math.max(text_w('reload'), text_w('update'), text_w('0.98.0.7777'))
        local gsW = math.max(text_w('MeebSwap'), cellW)
        local guW = math.max(text_w('MeebUI'), cellW)
        local lacW = math.max(text_w('LuAshitacast'), cellW)
        local cGs = x0 + nameW + 24
        local cGu = cGs + gsW + 18
        local cLac = cGu + guW + 18
        local cRel = cLac + lacW + 18
        -- the newest of each (from the last check; this app's own MeebSwap until one): on its head's hover
        local lgs, lgu = updater.latest.goomswap, updater.latest.goomui
        local nGs = (lgs ~= nil) and lgs.version or updater.appVersion
        local nGu = (lgu ~= nil) and lgu.version or nil
        local nLac = updater.SRC.lac.version
        -- the heads: the addon's name over its column, on the title's line
        for _, h in ipairs({ { cGs, 'MeebSwap', nGs }, { cGu, 'MeebUI', nGu }, { cLac, 'LuAshitacast', nLac } }) do
            cimgui.SameLine(h[1], 0)
            cimgui.TextDisabled('%s', h[2])
            tip((h[3] ~= nil) and ('Newest: ' .. h[3] .. '. Green: loaded and the newest. Amber: a reload or update is due.')
                or 'Newest: not known until a check.')
        end
        -- Reload all: over the Reload column, on the title's line (games connected)
        local nOn = 0
        for _, c in ipairs(on) do if c.online then nOn = nOn + 1 end end
        if nOn > 0 then
            cimgui.SameLine(cRel, 0)
            local wait = reload_wait(nil)
            if reload_button('Reload all##home_rlall', P.save, nil, false, wait) then reload_everywhere() end
            if wait == nil then
                tip('Reloads MeebUI and MeebSwap (your job file) in every connected game, one after the other, a few'
                    .. ' seconds apart. LuAshitacast: its own Reload, in Updates, below.')
            end
        end
        -- a box: a dot and one word (its version on hover). Green ok: loaded and the newest. Amber reload: its folder
        -- holds another one. Amber update: a newer one is out. Grey ?: not known. (No newest known: the version.)
        local function ver(v, folder, newest, extra, what)
            local due = (v ~= nil) and (folder ~= nil) and (folder ~= '?') and (v ~= folder)
            local behind = (v ~= nil) and (newest ~= nil) and (v ~= newest) and not due
            local col = (v == nil) and P.dim or ((due or behind) and P.warn or ((v == newest) and P.ok or P.dim))
            local word = (v == nil) and '?' or (due and 'reload' or (behind and 'update'
                or ((v == newest) and 'ok' or tostring(v))))
            cimgui.SetCursorPosX(cimgui.GetCursorPosX() + 14)
            cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4((v == nil) and P.dim or ((due or behind) and P.warn or P.text)))
            cimgui.TextUnformatted(word)
            cimgui.PopStyleColor(1)
            local mn, mx = cimgui.GetItemRectMin(), cimgui.GetItemRectMax() -- (the dot on the word's middle)
            cimgui.GetWindowDrawList():AddCircleFilled(cimgui.ImVec2_Float(mn.x - 10, (mn.y + mx.y) / 2), 3.5, u32(col), 12)
            tip((v == nil) and what.unknown
                or (due and ('Loaded: ' .. v .. (extra or '') .. '. Its folder holds ' .. folder .. ': Reload loads it.')
                or (behind and ('Loaded: ' .. v .. (extra or '') .. '. Newest: ' .. newest .. ' (Update + reload all, in Updates, below).')
                or (what.ok .. ' ' .. v .. (extra or '') .. ((v == newest) and ', the newest.' or '.')))))
            return due
        end
        for i, c in ipairs(on) do
            if i == 1 then cimgui.Dummy(cimgui.ImVec2_Float(1, 2)) end
            name_cell(i, c)
            local hl = c.world.hello or {}
            local h = health(install_root(hl.install)) or {}
            cimgui.SameLine(cGs, 0)
            if not c.online then
                cimgui.TextDisabled('%s', 'offline')
                tip('Not connected: its game is closed, or MeebSwap is not loaded there. Its data is from '
                    .. when(c.savedAt) .. '.')
                goto next_char
            end
            local gsOld = ver(hl.gs, h.gs, nGs, nil, { ok = 'MeebSwap as loaded in this game:',
                unknown = 'This game runs an older MeebSwap that doesn\'t say its version (and turns down some of this app\'s'
                    .. ' reloads). In that game, type /addon reload luashitacast once: it loads the MeebSwap in its folder.' })
            cimgui.SameLine(cGu, 0)
            local r = goomui_running(c)
            local guOld = ver(r and r.v, h.gu, nGu, (r and r.loaded) and (', loaded at ' .. os.date('%H:%M', r.loaded)) or nil,
                { ok = 'MeebUI as loaded in this game:',
                unknown = 'Not known: MeebUI not loaded there, or older than this build (it says its version from then on).' })
            -- LuAshitacast: its folder's version (the game does not say which it loaded)
            cimgui.SameLine(cLac, 0)
            ver(h.lac, nil, nLac, nil, { ok = 'LuAshitacast in this game\'s folder:', unknown = 'Not found in its folder.' })
            -- its Reload: amber when its folder holds a MeebUI or MeebSwap it has not loaded yet
            cimgui.SameLine(cRel, 0)
            local wait = reload_wait(c)
            local due = gsOld or guOld
            if reload_button('Reload##home_rl' .. i, due and P.warnBg or P.btn, due and P.warn or nil, false, wait) then
                reload_game(c)
                E.Note(name_of(c) .. ': MeebUI and MeebSwap reload, one after the other.', false)
            end
            if wait == nil then
                tip('Reloads MeebUI (where it runs) and then MeebSwap (/lac reload: your job file) on ' .. name_of(c)
                    .. ', a few seconds apart.' .. (due and ' Its folder holds a version it has not loaded yet.' or ''))
            end
            ::next_char::
        end
    end
end
-- Home > Look: mascot, backdrop, theme and text
local function home_look(P, row, labW, nW, fW, m, t)
    -- the mascot and backdrop to show (the card's title says Look)
    row('', 2)
    -- two columns, each a dim name then its field: Mascot | Backdrop, and under them Picture | Panels
    local c1, c2 = labW, labW + nW + fW + 18
    local function named(name, x)
        if x ~= c1 then cimgui.SameLine(x, 0) end
        cimgui.TextDisabled('%s', name)
        cimgui.SameLine(x + nW, 0)
        cimgui.SetNextItemWidth(fW)
    end
    named('Mascot', c1)
    local cur = home.pick or 'auto'
    local curName = (cur == 'auto') and ('Match theme (' .. m.name .. ')') or ((MASCOT_BY[cur] or {}).name or cur)
    if cimgui.BeginCombo('##home_mascot', curName, 0) then
        local items = { { 'auto', 'Match theme' } }
        for _, mm in ipairs(MASCOTS) do items[#items + 1] = { mm.key, mm.name } end
        for _, it in ipairs(items) do
            if cimgui.Selectable_Bool(it[2] .. '##hm_' .. it[1], cur == it[1], 0, cimgui.ImVec2_Float(0, 0)) then
                home.pick = (it[1] ~= 'auto') and it[1] or nil
                love.filesystem.write('mascot.txt', it[1] .. '\n')
                home.hop = t
            end
        end
        cimgui.EndCombo()
    end
    tip('Mascot: Match theme shows the theme\'s own (Meeble, Daifuku), else Meeble.')
    named('Backdrop', c2)
    local bcur = BACKDROP_BY[home.bg or 'plain'] or BACKDROPS[1]
    if cimgui.BeginCombo('##home_backdrop', bcur.name, 0) then
        for _, b in ipairs(BACKDROPS) do
            if cimgui.Selectable_Bool(b.name .. '##hb_' .. b.key, bcur.key == b.key, 0, cimgui.ImVec2_Float(0, 0)) then
                home.bg = (b.key ~= 'plain') and b.key or nil
                save_backdrop()
            end
        end
        cimgui.EndCombo()
    end
    tip('Backdrop: a picture behind every page, faint. Plain: the mascot in the corner.')
    row('', 4)
    named('Theme', c1)
    if editing() and (app.editor.ThemeList ~= nil) then
        local tn = (app.editor.ThemeName ~= nil) and app.editor.ThemeName() or nil
        tn = (type(tn) == 'string') and (string.upper(string.sub(tn, 1, 1)) .. string.sub(tn, 2)) or 'Theme'
        if button(tn .. '##home_theme', (app.themeOpen == '##home_themes') and P.save or P.btn, nil, true) then
            app.themeOpening = true
            cimgui.OpenPopup_Str('##home_themes', 0)
        end
        tip('Colours of the app and the set editor: a theme, its base, and whether backgrounds take its colour.')
        theme_popup(P, '##home_themes')
    else
        cimgui.TextDisabled('%s', '(open a character first)')
    end
    named('Text', c2)
    local tcur = 'Bright on a panel'
    for _, tm in ipairs(TEXT_MODES) do if tm[1] == home.text then tcur = tm[2] end end
    if cimgui.BeginCombo('##home_text', tcur, 0) then
        for _, tm in ipairs(TEXT_MODES) do
            if cimgui.Selectable_Bool(tm[2] .. '##ht_' .. tm[1], home.text == tm[1], 0, cimgui.ImVec2_Float(0, 0)) then
                home.text = tm[1]
                save_backdrop()
            end
        end
        cimgui.EndCombo()
    end
    tip('How easy the grey text is to read over a backdrop.\nDim: grey.\nBright: as bright as the rest.\nBright on a'
        .. ' panel (the default): and these rows on a panel, as the update card.')
    if home.bg then -- how it shows behind the editor and Hotbars
        row('', 4)
        local function slider(id, key, fmtS, lo, hi, tipS, x) -- - n% + in steps of 5 (exact, unlike a slider)
            named(string.match(fmtS, '^(%a+)'), x)
            local v = math.floor(home[key] * 100 + 0.5)
            local n = v
            if cimgui.Button('-' .. id .. '_dn', cimgui.ImVec2_Float(0, 0)) then n = math.max(lo, v - 5) end
            tip(tipS)
            cimgui.SameLine(0, 6)
            cimgui.Text(string.gsub(fmtS, '^%a+%s*', ''), v)
            cimgui.SameLine(0, 6)
            if cimgui.Button('+' .. id .. '_up', cimgui.ImVec2_Float(0, 0)) then n = math.min(hi, v + 5) end
            tip(tipS)
            if n ~= v then home[key] = n / 100; save_backdrop() end
        end
        slider('##home_pica', 'picA', 'Picture %.0f%%', 0, 100,
            'How strong the picture is (here a little softer than behind the set editor and Hotbars).', c1)
        slider('##home_pana', 'panA', 'Panels %.0f%%', 30, 100,
            'How solid the panels and cards are, here and in the set editor and Hotbars (less: more picture through them).', c2)
    end
    if app.look_editor ~= nil then app.look_editor(row, named, c1, c2, P) end
end
local HC = {} -- Home's cards and their helpers (one local: main.lua is near Lua's 200 locals)
-- == Home's cards: a panel with a border, the column's width (Characters, Updates, Open, Look) ==
function HC.card(P, id, w, edge, fn)
    local a = (home.text == 'panel') and math.max(0.8, panel_a()) or panel_a() -- (Look > Text: bright on a panel)
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_ChildBg, v4(P.panel, a))
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Border, v4(edge or P.edge))
    cimgui.PushStyleVar_Float(cimgui.ImGuiStyleVar_ChildRounding, 10)
    cimgui.PushStyleVar_Vec2(cimgui.ImGuiStyleVar_WindowPadding, cimgui.ImVec2_Float(14, 12))
    cimgui.BeginChild_Str(id, cimgui.ImVec2_Float(w, 0),
        bit.bor(cimgui.ImGuiChildFlags_Borders, cimgui.ImGuiChildFlags_AutoResizeY), 0)
    cimgui.PopStyleVar(2)
    cimgui.PopStyleColor(2)
    cimgui.PushTextWrapPos(cimgui.GetCursorPosX() + w - 28)
    fn(w - 28) -- (its inner width)
    cimgui.PopTextWrapPos()
    cimgui.EndChild()
end
-- a card's title in the theme's accent, a dim word or two after it
function HC.card_title(P, title, sub)
    cimgui.AlignTextToFramePadding()
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(P.sel))
    cimgui.TextUnformatted(title)
    cimgui.PopStyleColor(1)
    if sub ~= nil then
        cimgui.SameLine(0, 10)
        cimgui.TextDisabled('%s', sub)
    end
end
-- a small button's width (its label without the ## id)
function HC.small_w(label)
    return text_w((string.gsub(label, '##.*$', ''))) + 2 * cimgui.GetStyle().FramePadding.x
end
-- an arrow (installed > new) drawn in the room of a Dummy, so no font needs the glyph
function HC.arrow_here(P, col)
    local lh = cimgui.GetFrameHeight()
    cimgui.Dummy(cimgui.ImVec2_Float(14, lh))
    local mn = cimgui.GetItemRectMin()
    local dl, y = cimgui.GetWindowDrawList(), mn.y + lh / 2
    local c = u32(col or P.dim)
    dl:AddLine(cimgui.ImVec2_Float(mn.x + 1, y), cimgui.ImVec2_Float(mn.x + 12, y), c, 1.5)
    dl:AddLine(cimgui.ImVec2_Float(mn.x + 8, y - 3.5), cimgui.ImVec2_Float(mn.x + 12, y), c, 1.5)
    dl:AddLine(cimgui.ImVec2_Float(mn.x + 8, y + 3.5), cimgui.ImVec2_Float(mn.x + 12, y), c, 1.5)
end

-- Home > Updates > Settings: how it checks, version info, DecentWarp and Tourist pictures
function HC.upd_settings(P, bw)
    local box = ffi.new('bool[1]', updater.Auto())
    if cimgui.Checkbox('Check every##home_upd', box) then updater.SetAuto(box[0]) end
    tip('At start and then every so often, while the app is open. Off: only when you press Check now.')
    cimgui.SameLine(0, 6)
    cimgui.SetNextItemWidth(text_w('15 minutes') + cimgui.GetFrameHeight() + 12)
    if cimgui.BeginCombo('##home_updh', updater.EveryWords(updater.Every()), 0) then
        for _, h in ipairs(updater.EVERY) do
            if cimgui.Selectable_Bool(updater.EveryWords(h), h == updater.Every(), 0, cimgui.ImVec2_Float(0, 0)) then
                updater.SetEvery(h)
            end
        end
        cimgui.EndCombo()
    end
    tip('How often to check (not under 15 minutes: GitHub allows about 60 checks an hour).')
    local ibox = ffi.new('bool[1]', updater.AutoInstall())
    if cimgui.Checkbox('Install updates automatically##home_updi', ibox) then updater.SetAutoInstall(ibox[0]) end
    tip('Off (the default): a check only tells you; you press Update + reload all.\nOn: what the timed check finds installs by'
        .. ' itself (a backup is kept, the app starts again). Skipped while the set editor has unsaved edits.\nThe games'
        .. ' are not reloaded mid-play: Reload in game now (beside the update button) does that when it suits you.')
    -- version info: on by default; the name box only while it's on
    local pbox = ffi.new('bool[1]', updater.PingOn())
    if cimgui.Checkbox('Send version info##home_ping', pbox) then updater.SetPingOn(pbox[0]) end
    tip('Once a day, after a check: which app, MeebSwap and MeebUI versions this PC runs, the channel (stable, dev or'
        .. ' alpha), a random ID made on this PC and the name below if you typed one. No character names, account or'
        .. ' address. Lets the owner see who is on what. Off: nothing is sent.')
    if pbox[0] then
        if homePingName == nil then
            homePingName = ffi.new('char[32]')
            ffi.copy(homePingName, updater.PingName())
        end
        cimgui.Indent(cimgui.GetFrameHeight() + 6)
        cimgui.SetNextItemWidth(text_w('Name for the version list') + 16)
        if cimgui.InputTextWithHint('##home_pingname', 'Name for the version list', homePingName, 25, 0, nil, nil) then
            updater.SetPingName(ffi.string(homePingName))
        end
        tip('Optional: a name the owner sees beside your versions (letters, numbers, spaces, - _ . only). Blank: no name.')
        cimgui.Unindent(cimgui.GetFrameHeight() + 6)
    end
    -- DecentWarp (ary1l/decentwarp): opt in; the update puts it in every game folder the app knows
    local wbox = ffi.new('bool[1]', updater.HasAny('decentwarp'))
    if cimgui.Checkbox('DecentWarp (warp addon)##home_dw', wbox) then
        updater.WantAll('decentwarp', wbox[0])
        if wbox[0] and (updater.latest.decentwarp == nil) then updater.Check() end
    end
    tip('On: Update + reload all puts DecentWarp in addons\\decentwarp in each game folder, and keeps it up to date (load it'
        .. ' in game with /addon load decentwarp, or add the line on Set up). Off: not put in where it isn\'t yet; a'
        .. ' copy already there stays and keeps updating.')
    if wbox[0] then -- its version in each game folder, against the newest
        local st = updater.Status('decentwarp')
        local have, old, none = {}, 0, 0
        for _, r in ipairs(st.roots) do
            if r.version == nil then none = none + 1
            else
                have[r.version] = true
                if st.latest and updater.Newer(st.latest, r.version, 'decentwarp') then old = old + 1 end
            end
        end
        local vs = {}
        for v in pairs(have) do vs[#vs + 1] = v end
        table.sort(vs)
        local line = (#vs > 0) and ('Installed ' .. table.concat(vs, ', ')) or 'Not installed yet'
        if st.latest == nil then line = line .. '; newest: not checked yet'
        elseif (old > 0) or (none > 0) then line = line .. '; newest ' .. st.latest .. ': Update + reload all'
        else line = line .. ' (newest)' end
        cimgui.Indent(cimgui.GetFrameHeight() + 6)
        cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(((old > 0) or (none > 0)) and (st.latest ~= nil) and P.ok or P.dim or P.text))
        cimgui.TextUnformatted(line)
        cimgui.PopStyleColor(1)
        tip(string.format('%d game folder(s) have or want it (addons\\decentwarp). The version is the addon.version line of'
            .. ' decentwarp.lua; the newest is its main branch on GitHub (ary1l/decentwarp).', #st.roots))
        cimgui.Unindent(cimgui.GetFrameHeight() + 6)
    end
    -- Tourist pictures (Bryenne's, for MeebUI's Tourist): opt in; the update puts them in each game folder with meebui
    local tbox = ffi.new('bool[1]', updater.HasAny('tourist'))
    if cimgui.Checkbox('Tourist pictures (about 300 MB)##home_tourist', tbox) then
        updater.WantAll('tourist', tbox[0])
        if tbox[0] and (updater.latest.tourist == nil) then updater.Check() end
    end
    tip('On: Update + reload all downloads the zone pictures for MeebUI\'s Tourist once, straight from their maker Bryenne\'s'
        .. ' own page (github.com/Bryenne-Sylph/tourist), into addons\\meebui\\assets\\tourist in each game folder'
        .. ' with MeebUI. Off: not put in where they aren\'t yet; pictures already there stay.')
    if tbox[0] then
        local st = updater.Status('tourist')
        local none = 0
        for _, r in ipairs(st.roots) do if r.version == nil then none = none + 1 end end
        cimgui.Indent(cimgui.GetFrameHeight() + 6)
        cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4((none > 0) and P.ok or P.dim))
        cimgui.TextUnformatted((none > 0) and string.format('Not in %d game folder(s) yet: Update + reload all', none) or 'Installed')
        cimgui.PopStyleColor(1)
        cimgui.Unindent(cimgui.GetFrameHeight() + 6)
    end
end

-- the Updates card's rows: these always (where some game folder has them), the rest only when an update waits
HC.UPD_ROWS = { 'goomswap', 'goomui', 'lac', 'decentwarp', 'assets', 'icons', 'tourist' }
HC.UPD_ALWAYS = { goomswap = true, goomui = true, lac = true, decentwarp = true }
HC.UPD_FOLDER = { goomswap = 'common', goomui = 'addons\\meebui', lac = 'addons\\luashitacast',
    icons = 'config\\addons\\meebui\\icons', decentwarp = 'addons\\decentwarp' }
-- installed versions of one source in the game folders (r.version nil: not there yet), short: "0.99.0" or
-- "0.98.2 +1"; and one line a folder, for its hover
function HC.have_words(st)
    local vs, seen, none = {}, {}, 0
    for _, r in ipairs(st.roots) do
        if r.version == nil then none = none + 1
        elseif not seen[r.version] then seen[r.version] = true; vs[#vs + 1] = r.version end
    end
    table.sort(vs)
    local short = (#vs == 0) and ((none > 0) and 'not in yet' or '-') or vs[1]
    if #vs > 1 then short = short .. ' +' .. (#vs - 1) end
    return short, (#vs > 1) or (none > 0 and #vs > 0)
end
function HC.have_tip(name, key, st)
    local lines = {}
    for _, r in ipairs(st.roots) do
        lines[#lines + 1] = r.root .. (HC.UPD_FOLDER[key] or '') .. ': ' .. tostring(r.version or 'not in yet')
    end
    if #lines == 0 then return name .. ': no game folder known yet.' end
    return name .. ' in each game folder:\n' .. table.concat(lines, '\n')
end

-- Home > Updates (the lower half of the Characters card): the app's version, Update + reload all / Check now, a row a part (name, installed > new, its
-- own Update), what's new (the update waiting, or the one just put in), and the settings under it
local function updates_body(P, iw)
    do
        local x0 = cimgui.GetCursorPosX()
        local busy = (updater.state == 'downloading') or (updater.state == 'installing')
        local go = (app.pending ~= nil) and not busy
        -- title: Updates, the app's version (always), Settings at the right
        HC.card_title(P, 'Updates', 'MeebSuite ' .. tostring(updater.appVersion or '?'))
        tip('This app\'s version.' .. (updater.checkedAt and (' Last checked ' .. os.date('%H:%M', updater.checkedAt) .. '.') or ''))
        local setL = (homeUi.updSettings and 'Hide settings' or 'Settings') .. '##home_updset'
        cimgui.SameLine(x0 + iw - HC.small_w('Hide settings'), 0)
        if button(setL, P.btn, P.text) then homeUi.updSettings = not homeUi.updSettings end
        tip('How the app checks for updates, version info, DecentWarp and Tourist pictures.')
        -- one main button, the step that fits now: an update waiting: Update + reload all (the install reloads the
        -- connected games itself); an automatic install held: Reload in game now; else Check now. Check now stays
        -- beside Reload in game now, small. (Reload all: on the Characters card.)
        cimgui.Dummy(cimgui.ImVec2_Float(iw, 2))
        local nBusy, nOn = reloading_count()
        local held = updater.Held() > 0
        local checking = updater.state == 'checking'
        local kind = busy and 'busy' or (held and 'held') or (go and 'update') or 'check'
        local label = ({ busy = ((updater.state == 'downloading') and 'Downloading' or 'Installing') .. '...',
            held = 'Reload in game now', update = 'Update + reload all',
            check = checking and 'Checking...' or 'Check now' })[kind] .. '##home_main'
        local inert = (kind == 'busy') or ((kind == 'check') and checking)
        local fpad = cimgui.GetStyle().FramePadding
        cimgui.PushStyleVar_Vec2(cimgui.ImGuiStyleVar_FramePadding, cimgui.ImVec2_Float(fpad.x * 2 + 6, fpad.y * 2 + 3))
        local hit = button(label, inert and P.btn or (((kind == 'update') or (kind == 'held')) and P.okBg or P.save),
            inert and P.dim or (((kind == 'update') or (kind == 'held')) and P.ok or nil), true)
        cimgui.PopStyleVar(1)
        if busy or checking then app.animating = true end
        if hit and not inert then
            if kind == 'update' then updater.ReleaseHeld(); updater.Update()
            elseif kind == 'held' then updater.ReleaseHeld()
            else check_and_reload() end
        end
        if kind == 'update' then
            tip('Installs every update below (' .. pending_words() .. '), then reloads them in every connected game'
                .. ' (MeebUI, then MeebSwap, a game at a time); the app starts again if it changed. Files replaced are'
                .. ' kept first (luashitacast\\meebswap\\backup, luashitacast\\luashitacast-backup,'
                .. ' config\\addons\\meebui\\backup). Job files, settings, hotbars and icons already there are not touched.')
        elseif kind == 'held' then
            tip('An automatic update was installed; the games still run the old one. This sends /lac reload and'
                .. ' /addon reload MeebUI to them, one game at a time (a second or two of reloading: not mid-fight).')
        elseif kind == 'check' and not checking then
            tip('Asks GitHub now for the newest MeebSwap and MeebUI, and reloads in game what changed since a game loaded'
                .. ' it. Once a day it also sends your versions, if Send version info is on.')
        end
        if kind == 'held' then -- (Check now, small, beside the reload)
            cimgui.SameLine(0, 10)
            if button((checking and 'Checking...' or 'Check now') .. '##home_chk', P.btn, checking and P.dim or nil, true)
                and not checking then
                check_and_reload()
            end
            tip('Asks GitHub now for updates.')
        end
        -- What's new, at the line's right: the updates waiting (their notes open under the rows)
        if app.pending then
            local nl = (homeUi.updNotes and 'Hide what\'s new' or 'What\'s new') .. '##upd_notes'
            cimgui.SameLine(x0 + iw - HC.small_w(nl), 0)
            if button(nl, homeUi.updNotes and P.save or P.btn, nil, true) then homeUi.updNotes = not homeUi.updNotes end
            tip('The release notes of the updates waiting.')
        end
        -- the rows: name, installed > new, and its own button
        local rows = {}
        for _, key in ipairs(HC.UPD_ROWS) do
            local src = updater.SRC[key]
            local p = nil
            for _, it in ipairs(app.pending or {}) do if it.src.key == key then p = it end end
            local st = updater.Status(key)
            if (src ~= nil) and ((p ~= nil) or (HC.UPD_ALWAYS[key] and (#st.roots > 0))) then
                local have, mixed = HC.have_words(st)
                rows[#rows + 1] = { key = key, name = src.name, p = p, have = have, mixed = mixed,
                    haveTip = HC.have_tip(src.name, key, st), latest = st.latest }
                if (key == 'goomswap') and (p ~= nil) and p.app then -- (the app comes with MeebSwap's update)
                    rows[#rows + 1] = { key = 'app', name = 'This app', p = p, have = tostring(updater.appVersion or '?'),
                        haveTip = 'This app (MeebSuite.exe). It comes with MeebSwap\'s update and starts again after it.',
                        with = true }
                end
            end
        end
        if #rows > 0 then
            cimgui.Dummy(cimgui.ImVec2_Float(iw, 4))
            local nameW, haveW, newW = text_w('This app'), text_w('Installed'), text_w('up to date')
            for _, r in ipairs(rows) do
                nameW = math.max(nameW, text_w(r.name))
                haveW = math.max(haveW, text_w(r.have))
                newW = math.max(newW, text_w(tostring(r.p and r.p.version or r.latest or '')))
            end
            local actW = math.max(HC.small_w('Update'), HC.small_w('Reload'))
            local cHave = x0 + nameW + 18
            local cArrow = cHave + haveW + 10
            local cNew = cArrow + 14 + 10
            local cAct = x0 + iw - actW
            -- the heads
            cimgui.TextDisabled('%s', '')
            cimgui.SameLine(cHave, 0)
            cimgui.TextDisabled('%s', 'Installed')
            cimgui.SameLine(cNew, 0)
            cimgui.TextDisabled('%s', 'Newest')
            for i, r in ipairs(rows) do
                cimgui.AlignTextToFramePadding()
                if r.with then cimgui.TextDisabled('%s', r.name) else cimgui.TextUnformatted(r.name) end
                tip(r.haveTip)
                cimgui.SameLine(cHave, 0)
                cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4((r.p ~= nil) and P.warn or P.text))
                cimgui.TextUnformatted(r.have)
                cimgui.PopStyleColor(1)
                tip(r.haveTip)
                cimgui.SameLine(cArrow, 0)
                HC.arrow_here(P, (r.p ~= nil) and P.ok or P.dim)
                cimgui.SameLine(cNew, 0)
                if r.p ~= nil then
                    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(P.ok))
                    cimgui.TextUnformatted(tostring(r.p.version))
                    cimgui.PopStyleColor(1)
                elseif r.latest ~= nil then
                    cimgui.TextDisabled('%s', r.mixed and tostring(r.latest) or 'up to date')
                    tip('Newest: ' .. tostring(r.latest) .. '.')
                else
                    cimgui.TextDisabled('%s', 'not checked')
                    tip('Not known until a check (Check now).')
                end
                -- its own button: Update (that part alone), or LuAshitacast's Reload
                if (r.p ~= nil) and not r.with and not busy then
                    cimgui.SameLine(cAct, 0)
                    if button('Update##home_upd_' .. r.key, P.okBg, P.ok) then
                        updater.ReleaseHeld()
                        updater.Update(nil, nil, r.key)
                    end
                    tip('Installs ' .. r.name .. ' ' .. tostring(r.p.version) .. ' alone'
                        .. ((r.key == 'goomswap') and r.p.app and ' (and this app, which starts again)' or '')
                        .. '. Update + reload all puts in every waiting update together.')
                elseif (r.key == 'lac') and (nOn > 0) then
                    cimgui.SameLine(cAct, 0)
                    local wait = reload_wait(nil)
                    if reload_button('Reload##home_rlaca', P.btn, nil, false, wait) then
                        local n = 0
                        for _, key in ipairs(L.order) do
                            local c = L.chars[key]
                            if c.online and queue_reload(c, '/addon reload luashitacast') then n = n + 1 end
                        end
                        E.Note('LuAshitacast reload sent to ' .. n .. ((n == 1) and ' game.' or ' games.'), false)
                    end
                    if wait == nil then
                        tip('Sends /addon reload luashitacast to every connected game: LuAshitacast and every file it'
                            .. ' loads, from nothing (what a MeebSwap update to its link needs). Rarely needed.')
                    end
                end
            end
        end
        if #updater.installs() == 0 then cimgui.TextDisabled('No game folder known yet: a game connecting once adds it.') end
        -- what went wrong, and what is reloading
        if updater.err then
            cimgui.Spacing()
            if updater.state == 'failed' then
                cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(P.bad))
                cimgui.TextWrapped('%s', updater.err)
                cimgui.PopStyleColor(1)
            else
                cimgui.TextDisabled('%s', 'Last check: ' .. updater.err)
            end
        end
        local lock = updater.ReloadLock()
        if (nBusy > 0) or (lock > 0) then
            cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(P.warn))
            cimgui.TextUnformatted((nBusy > 0) and string.format('Reloading in game: %d of %d games...', nBusy, nOn)
                or 'Reloading in game after the update...')
            cimgui.PopStyleColor(1)
            app.animating = true -- (keeps drawing until it is done)
        end
        -- the update just put in: one line (its notes behind What's new), until Close or a click on the mascot
        local ju = app.justUpdated
        if ju then
            local l = updater.latest.goomswap
            local page = (l ~= nil) and (l.version == ju.to) and l.page or nil
            local lines = notes_of('goomswap', ju.to)
            if (page ~= nil) or (lines and (#lines > 0)) then
                cimgui.Separator()
                cimgui.AlignTextToFramePadding()
                cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(P.ok))
                cimgui.TextUnformatted('Updated to ' .. ju.to)
                cimgui.PopStyleColor(1)
                local jl = (homeUi.juNotes and 'Hide what\'s new' or 'What\'s new') .. '##ju_notes'
                cimgui.SameLine(x0 + iw - HC.small_w('Close') - 8 - HC.small_w(jl), 0)
                if button(jl, homeUi.juNotes and P.save or P.btn) then homeUi.juNotes = not homeUi.juNotes end
                tip('What changed in ' .. ju.to .. '.')
                cimgui.SameLine(0, 8)
                if button('Close##whatsnew_x', P.btn) then app.justUpdated = nil end
                tip('Puts this line away (until the next update). The notes are also on the release page on GitHub.')
                if homeUi.juNotes then release_notes(P, 'goomswap', ju.to, page, ju.to, 'ju', iw) end
            end
        end
        -- what's new: the updates waiting (the button is beside Update + reload all)
        if app.pending and homeUi.updNotes then
            cimgui.Separator()
            for i, it in ipairs(app.pending) do
                cimgui.Spacing()
                if it.src.pinned then -- (LuAshitacast and the pinned files: no notes here; its page)
                    if it.page and button(it.src.name .. ' ' .. it.version .. ' on GitHub##notes_page' .. i, P.btn, nil, true) then
                        love.system.openURL(it.page)
                    end
                else
                    release_notes(P, it.src.key, it.version, it.page,
                        ((#app.pending > 1) and (it.src.name .. ' ') or '') .. it.version, i, iw)
                end
            end
        end
        if homeUi.updSettings then
            cimgui.Separator()
            HC.upd_settings(P, iw)
        end
        home_builds(P, iw) -- (dev and alpha builds: hidden unless on, or Ctrl + Alt + D / A held over Home)
    end
end

-- Home > the gear (top right of Home's column): Look, Copy diagnostics, Report a problem
function HC.gear(P, dl, gx, gy)
    cimgui.SetCursorScreenPos(cimgui.ImVec2_Float(gx, gy))
    local open = cimgui.InvisibleButton('##home_gear', cimgui.ImVec2_Float(30, 30), 0)
    local lit = ease_to(hov['##home_gear'] or 0, cimgui.IsItemHovered(0) and 1 or 0, 18)
    hov['##home_gear'] = lit
    local mn, mx = cimgui.GetItemRectMin(), cimgui.GetItemRectMax()
    dl:AddRectFilled(mn, mx, u32(homeUi.look and P.save or mixc(P.btn, P.btnHi, lit)), 6, 0)
    icon(dl, 'gear', P)
    tip('More: Look (mascot, backdrop, theme, text), Copy diagnostics, Report a problem.')
    if open then cimgui.OpenPopup_Str('##home_gearmenu', 0) end
    local cols = { { cimgui.ImGuiCol_PopupBg, P.panel }, { cimgui.ImGuiCol_Border, P.edge },
        { cimgui.ImGuiCol_Header, P.selBg }, { cimgui.ImGuiCol_HeaderHovered, P.btnHi },
        { cimgui.ImGuiCol_HeaderActive, P.selBg }, { cimgui.ImGuiCol_Text, P.text } }
    for _, kc in ipairs(cols) do cimgui.PushStyleColor_Vec4(kc[1], v4(kc[2], 1)) end
    cimgui.PushStyleVar_Vec2(cimgui.ImGuiStyleVar_WindowPadding, cimgui.ImVec2_Float(10, 8))
    cimgui.PushStyleVar_Float(cimgui.ImGuiStyleVar_PopupRounding, 8)
    if cimgui.BeginPopup('##home_gearmenu', 0) then
        if cimgui.Selectable_Bool((homeUi.look and 'Hide look' or 'Look') .. '##home_lookbtn', homeUi.look == true, 0,
            cimgui.ImVec2_Float(0, 0)) then
            homeUi.look = not homeUi.look
        end
        tip('The mascot, the backdrop picture, the theme and the text (a card at Home\'s bottom).')
        if cimgui.Selectable_Bool('Copy diagnostics##home_diag', false, 0, cimgui.ImVec2_Float(0, 0)) then
            love.system.setClipboardText(diagnostics())
            E.Note('Diagnostics copied: paste them where you ask for help.')
        end
        tip('Versions, game folders, the link, and recent notes, ready to paste.\nCharacter names and your Windows user'
            .. ' name are left out.')
        if cimgui.Selectable_Bool('Report a problem##home_report', false, 0, cimgui.ImVec2_Float(0, 0)) then
            if updater.REPORT_URL == '' then report_problem() else report_open() end
        end
        tip((updater.REPORT_URL == '') and ('Opens a new GitHub issue with the diagnostics filled in (you need a GitHub'
            .. ' login). Nothing is sent until you press Submit there.') or ('Something wrong? Keeps this moment and asks'
            .. ' what happened. No GitHub account or email needed.\nThe bug at the top right does the same from anywhere.'))
        cimgui.EndPopup()
    end
    cimgui.PopStyleVar(2)
    cimgui.PopStyleColor(#cols)
end

-- Home > Open: a tile a page (icon, name, a dim line), as many to a line as fit
function HC.tiles(P, iw)
    local tiles = {
        { 'ed', 'Set editor', 'Your job files\' sets', 'sets', false, function() home_open(false) end, primary = true,
            tip = 'The open character\'s job file: its sets, in the editor.' },
        { 'gsset', 'MeebSwap settings', 'Keys, modes, the bar', 'gear', true, settings_open,
            tip = 'How MeebSwap behaves in game, keys, modes, the bar, this file\'s tools and backups.' },
        { 'hb', 'Hotbars', 'MeebUI\'s bars', 'bars', true,
            function() home_open(false); hotbars.Toggle(); app.backHome = true end,
            tip = 'MeebUI\'s hotbars for this character: drag actions onto them.' },
        { 'chars', 'Characters', 'Saved and connected', 'chars', false, function() chars_open(true) end,
            tip = 'Every character the app knows: open, forget, where its data is from.' },
        { 'setup', 'Set up', 'A game folder, working', 'update', false, setup_open,
            tip = 'A game folder from nothing to working: MeebSwap (and MeebUI) put in, the load lines, job files.' },
        { 'sh', 'Shorthand', 'Names and commands', 'log', false, shorthand_open,
            tip = 'View and edit the names and commands of Thorny\'s Shorthand plugin, and its settings.' },
    }
    local lh = cimgui.GetTextLineHeight()
    local tileH = math.floor(lh * 2 + 18)
    local minW = 30 + math.max(text_w('MeebSwap settings'), text_w('A game folder, working')) + 14
    local per = math.max(1, math.min(3, math.floor((iw + 8) / (minW + 8))))
    local tileW = math.floor((iw - (per - 1) * 8) / per)
    local dl = cimgui.GetWindowDrawList()
    for i, tl in ipairs(tiles) do
        if (i - 1) % per ~= 0 then cimgui.SameLine(0, 8) elseif i > 1 then cimgui.Dummy(cimgui.ImVec2_Float(1, 2)) end
        local off = tl[5] and (app.active == nil) -- (needs a character open)
        local id = '##home_' .. tl[1]
        local hit = cimgui.InvisibleButton(id, cimgui.ImVec2_Float(tileW, tileH), 0)
        local lit = ease_to(hov[id] or 0, (cimgui.IsItemHovered(0) and not off) and 1 or 0, 18)
        hov[id] = lit
        local mn, mx = cimgui.GetItemRectMin(), cimgui.GetItemRectMax()
        local base = tl.primary and P.save or P.btn
        dl:AddRectFilled(mn, mx, u32(mixc(base, lighten(base, 0.12), lit), off and 0.45 or 1), 8, 0)
        if not off then icon(dl, tl[4], P) end
        local tx = mn.x + 30
        dl:AddText_Vec2(cimgui.ImVec2_Float(tx, mn.y + 8), u32(off and P.dim or P.text), fit(tl[2], tileW - 38), nil)
        dl:AddText_Vec2(cimgui.ImVec2_Float(tx, mn.y + 8 + lh + 2), u32(tl.primary and P.text or P.dim, 0.8),
            fit(off and 'Open a character first' or tl[3], tileW - 38), nil)
        tip(off and 'Open a character first (Characters, above).' or tl.tip)
        if hit and not off then tl[6]() end
    end
end

local function draw_home()
    if not app.showHome then return end
    local P, t = pal(), love.timer.getTime()
    local x, y, w, h = imgui.FillRect()
    cimgui.SetNextWindowPos(cimgui.ImVec2_Float(x, y), cimgui.ImGuiCond_Always, cimgui.ImVec2_Float(0, 0))
    cimgui.SetNextWindowSize(cimgui.ImVec2_Float(w, h), cimgui.ImGuiCond_Always)
    cimgui.PushStyleVar_Vec2(cimgui.ImGuiStyleVar_WindowPadding, cimgui.ImVec2_Float(0, 0))
    -- scrolls when the window is shorter than Home (the wheel, or its scrollbar at the right)
    cimgui.Begin('##home', nil, flags(cimgui.ImGuiWindowFlags_NoTitleBar, cimgui.ImGuiWindowFlags_NoResize,
        cimgui.ImGuiWindowFlags_NoCollapse, cimgui.ImGuiWindowFlags_NoMove,
        cimgui.ImGuiWindowFlags_NoBackground, cimgui.ImGuiWindowFlags_NoBringToFrontOnFocus))
    y = y - cimgui.GetScrollY() -- (everything below is placed from y: it moves with the scroll)
    -- the rows' columns, from the font: a dim label, then two columns of a name and its field (a field as wide as its
    -- longest choice, Bright on a panel, plus the arrow), and the column as wide as they need (at least 640)
    local labW = text_w('Characters') + 18
    local fp = cimgui.GetStyle().FramePadding.x
    local longest = math.max(text_w('Bright on a panel'), text_w('Match theme (Daifuku)'), text_w('Grape daifuku'))
    local nW, fW = text_w('Backdrop') + 8, math.max(170, longest + cimgui.GetFrameHeight() + fp * 2 + 6)
    -- a character's button label (a dot's room, its name, its job)
    local function ch_label(i, c)
        local job = job_of(c)
        return string.rep(' ', math.ceil(18 / math.max(1, text_w(' ')))) .. name_of(c)
            .. ((job ~= nil) and ('  ' .. job) or '') .. '##home_ch' .. i
    end
    -- the characters' buttons: one width, the longest label's
    local chW = text_w('Characters') + 2 * fp
    for i, key in ipairs(L.order) do
        chW = math.max(chW, text_w((string.gsub(ch_label(i, L.chars[key]), '##.*$', ''))) + 2 * fp)
    end
    local colW = math.min(math.max(640, labW + 2 * (nW + fW) + 18 + 8), w - 76)
    local cardW = colW + 28 -- (a card: the column and its padding)
    local cx = (w - cardW) / 2
    local dl = cimgui.GetWindowDrawList()
    -- the mascot, its bubble and its name: in the room left of the cards when there is enough (the cards then start
    -- at the top), else over them. The gear: right of the cards (or at the column's top right, over them).
    local side = cx >= 330
    local m, top, mh
    if side then
        m, top, mh = home_mascot(P, t, x, y - math.max(24, h * 0.08) + 16, h, 16, math.min(cx - 40, 440), dl)
    else
        m, top, mh = home_mascot(P, t, x, y, h, cx, colW - 38, dl) -- (room for the gear)
    end
    local nameBottom = cimgui.GetCursorScreenPos().y
    if cx >= 48 then HC.gear(P, dl, x + cx + cardW + 10, y + 16) else HC.gear(P, dl, x + cx + cardW - 30, y + 8) end
    -- the cards, one under the other: Open, then Characters with Updates under them, then Look (when open from the gear)
    cimgui.SetCursorScreenPos(cimgui.ImVec2_Float(x + cx, side and (y + 16) or math.max(top + mh + 24, nameBottom + 12)))
    cimgui.BeginGroup()
    local function row(label, gap)
        if gap then cimgui.Dummy(cimgui.ImVec2_Float(colW, gap)) end
        cimgui.AlignTextToFramePadding()
        cimgui.TextDisabled('%s', label)
        cimgui.SameLine(labW, 0)
    end
    HC.card(P, '##home_opencard', cardW, nil, function(iw)
        HC.card_title(P, 'Open')
        HC.tiles(P, iw)
    end)
    cimgui.Dummy(cimgui.ImVec2_Float(cardW, 6))
    HC.card(P, '##home_chcard', cardW, (app.pending ~= nil) and P.ok or nil, function(iw)
        HC.card_title(P, 'Characters', (#L.order == 0) and 'none yet' or nil)
        if #L.order == 0 then
            cimgui.TextDisabled('%s', 'A game with MeebSwap connecting adds its character here. New game folder: Set up, above.')
        end
        -- a row a character: its button (a click opens its set editor), what its game runs, its Reload
        local function name_cell(i, c)
            cimgui.PushStyleVar_Vec2(cimgui.ImGuiStyleVar_ButtonTextAlign, cimgui.ImVec2_Float(0, 0.5))
            local hit = button(ch_label(i, c), (app.active == c) and P.save or P.btn, nil, true, chW)
            cimgui.PopStyleVar(1)
            if hit then
                switch_to(c)
                if app.active == c then sets_open() end -- (not switched: Home stays, the Log says why)
            end
            local mn, mx2 = cimgui.GetItemRectMin(), cimgui.GetItemRectMax()
            cimgui.GetWindowDrawList():AddCircleFilled(cimgui.ImVec2_Float(mn.x + 12, (mn.y + mx2.y) / 2), 3.5,
                u32(quiet(c) and P.warn or (c.online and P.ok or P.dim)), 12)
            tip(c.online and 'Connected: open its file.' or ('Offline (its data from ' .. when(c.savedAt) .. '): open its file.'))
        end
        if #L.order > 0 then home_running(P, cimgui.GetCursorPosX(), chW, name_cell) end
        -- Updates, in the same card under a line
        cimgui.Dummy(cimgui.ImVec2_Float(iw, 4))
        cimgui.Separator()
        cimgui.Dummy(cimgui.ImVec2_Float(iw, 4))
        updates_body(P, iw)
    end)
    if homeUi.look then
        cimgui.Dummy(cimgui.ImVec2_Float(cardW, 6))
        HC.card(P, '##home_lookcard', cardW, nil, function(iw)
            local x0 = cimgui.GetCursorPosX()
            HC.card_title(P, 'Look')
            cimgui.SameLine(x0 + iw - HC.small_w('Close'), 0)
            if button('Close##home_lookx', P.btn) then homeUi.look = false end
            home_look(P, row, labW, nW, fW, m, t)
        end)
    end
    cimgui.EndGroup()
    cimgui.Dummy(cimgui.ImVec2_Float(1, 24)) -- (room under the last card when it scrolls)
    cimgui.End()
    cimgui.PopStyleVar(1)
end

-- the notes on screen, in the middle of the window (aryl 12-14), newest first, each fading out at its end
local function draw_notes()
    local t = love.timer.getTime()
    for i = #notes.shown, 1, -1 do
        if notes.shown[i].till <= t then table.remove(notes.shown, i) end
    end
    if #notes.shown == 0 then return end
    local P, w, h = pal(), love.graphics.getDimensions()
    local total = 0 -- the stack's height (each note's from the frame before; a new one: about 60)
    for _, n in ipairs(notes.shown) do total = total + (n.h or 60) + 8 end
    local y = math.max(strip_h() + 16, math.floor((h - total + 8) / 2))
    for i, n in ipairs(notes.shown) do
        local alpha = math.max(0, math.min(1, (n.till - t) / NOTE_FADE, (t - n.born) / 0.15))
        local rise = math.max(0, 1 - (t - n.born) / 0.22) -- sliding down into place (eased out)
        if (rise > 0) or (alpha < 1) then app.animating = true end
        cimgui.PushStyleVar_Float(cimgui.ImGuiStyleVar_Alpha, alpha)
        cimgui.PushStyleVar_Vec2(cimgui.ImGuiStyleVar_WindowPadding, cimgui.ImVec2_Float(22, 13))
        cimgui.PushStyleVar_Float(cimgui.ImGuiStyleVar_WindowRounding, 10)
        cimgui.PushStyleVar_Float(cimgui.ImGuiStyleVar_WindowBorderSize, 2)
        cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_WindowBg, v4(n.bad and P.badBg or P.panel))
        cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Border, v4(n.bad and P.bad or P.ok))
        cimgui.SetNextWindowPos(cimgui.ImVec2_Float(w / 2, y - rise * rise * 14), cimgui.ImGuiCond_Always,
            cimgui.ImVec2_Float(0.5, 0))
        if cimgui.Begin('##gcapp_note' .. i, nil, flags(cimgui.ImGuiWindowFlags_NoDecoration,
            cimgui.ImGuiWindowFlags_AlwaysAutoResize, cimgui.ImGuiWindowFlags_NoFocusOnAppearing,
            cimgui.ImGuiWindowFlags_NoNav, cimgui.ImGuiWindowFlags_NoMove)) then
            local face = (theme_art() ~= nil) and art_image(theme_art().icon) or nil -- the theme's (meeble)
            if n.face then -- the mascot's own face (Home's), a little bigger
                local m = mascot()
                local mf = mascot_image(m.face, m.pixel)
                if mf ~= nil then
                    imgui.Image(mf.id, { math.floor(mf.w * 40 / mf.h + 0.5), 40 })
                    cimgui.SameLine(0, 10)
                    face = nil
                end
            end
            if face ~= nil then
                imgui.Image(face.id, { 30, 30 })
                cimgui.SameLine(0, 10)
            end
            cimgui.PushTextWrapPos(cimgui.GetCursorPosX() + 520)
            cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(n.bad and P.bad or P.text))
            cimgui.TextUnformatted(n.text)
            cimgui.PopStyleColor(1)
            cimgui.PopTextWrapPos()
            local mn, mx = cimgui.GetItemRectMin(), cimgui.GetItemRectMax() -- its mark: green a word, red a problem
            cimgui.GetWindowDrawList():AddRectFilled(cimgui.ImVec2_Float(mn.x - 8, mn.y), cimgui.ImVec2_Float(mn.x - 5,
                mx.y), u32(n.bad and P.bad or P.ok, alpha), 2, 0)
            if cimgui.IsWindowHovered(0) then
                n.till = math.max(n.till, t + NOTE_FADE + 0.4) -- being read: it waits
                if cimgui.IsMouseClicked(0, false) then n.till = t end -- a click: away
            end
            n.h = cimgui.GetWindowHeight()
            y = y + n.h + 8
        end
        cimgui.End()
        cimgui.PopStyleColor(2)
        cimgui.PopStyleVar(4)
    end
end

-- a test: one character's world and resources from files, no game (love companion --world <dir>)
local function load_test(dir)
    local function read(path)
        local f = assert(io.open(path, 'rb'))
        local t = f:read('*a')
        f:close()
        return t
    end
    local world = assert(serial.Read(read(dir .. '/world.lua')))
    local db = assert(serial.Read(read(dir .. '/db.lua')))
    local c = { key = 'test', online = true, world = world }
    c.Send = function(m) print('TO GAME: ' .. serial.Value(m)) end
    c.eng = E.NewEngine(c)
    E.FillEngine(c.eng, { data = world.engine.data or { settings = world.engine.settings, sets = world.engine.sets,
        RuleWhy = world.engine.RuleWhy, DefaultSettings = world.engine.DefaultSettings,
        WeaponModes = (world.engine.lists or {}).WeaponModes, TwoHandSkills = (world.engine.lists or {}).TwoHandSkills,
        OneHandSkills = (world.engine.lists or {}).OneHandSkills }, tKeys = world.engine.tKeys,
        values = world.engine.values })
    L.chars.test, L.order = c, { 'test' }
    app.db = index_db(db)
    app.dbVersion = db.version or 1
    E.DB = app.db
    app.test = true
    open_editor(c)
end

-- The window never gets smaller than the editor needs for its 4 x 4 slot cards (gcedit.MinSize): SDL's least
-- window size, through LÖVE's own SDL2 (set again only when that size changes, e.g. another spacing).
pcall(ffi.cdef, 'void* SDL_GL_GetCurrentWindow(void); void SDL_SetWindowMinimumSize(void* w, int min_w, int min_h);')
pcall(ffi.cdef, 'void SDL_SetWindowAlwaysOnTop(void* w, int on);') -- SDL 2.0.16+ (LÖVE 11.5 has 2.28.5)
local sdl, minW, minH = nil, 0, 0
sdl_lib = function() -- (declared with the pin, above)
    if sdl == nil then
        sdl = false
        for _, get in ipairs({ function() return ffi.C end, function() return ffi.load('SDL2') end,
            function() return ffi.load('libSDL2-2.0.so.0') end }) do
            local ok, lib = pcall(get)
            if ok and (lib ~= nil) and pcall(function() return lib.SDL_SetWindowMinimumSize end) then
                sdl = lib
                break
            end
        end
    end
    return sdl
end
local function keep_min_size()
    if (app.editor == nil) or not app.editor.IsOpen() or (app.editor.MinSize == nil) then return end
    local w, h = app.editor.MinSize()
    if w == nil then return end
    w, h = math.max(900, math.floor(w)), math.max(500, math.floor(h) + top_h())
    if (w == minW) and (h == minH) then return end
    minW, minH = w, h
    local lib = sdl_lib()
    if lib then pcall(function() lib.SDL_SetWindowMinimumSize(lib.SDL_GL_GetCurrentWindow(), w, h) end) end
end

-- == LÖVE ==
-- Fonts: Windows' own; the face and size picked on Home > Look, kept in font.txt. A face loads
-- once (its bytes kept: Dear ImGui reads them as long as it runs); the size is Dear ImGui's base size (1.92).
local FONTS = { { 'Segoe UI', 'C:/Windows/Fonts/segoeui.ttf' }, { 'Bahnschrift', 'C:/Windows/Fonts/bahnschrift.ttf' },
    { 'Calibri', 'C:/Windows/Fonts/calibri.ttf' }, { 'Verdana', 'C:/Windows/Fonts/verdana.ttf' },
    { 'Tahoma', 'C:/Windows/Fonts/tahoma.ttf' }, { 'Consolas', 'C:/Windows/Fonts/consola.ttf' },
    { 'Segoe UI Semibold', 'C:/Windows/Fonts/seguisb.ttf' }, { 'Segoe UI Light', 'C:/Windows/Fonts/segoeuil.ttf' },
    { 'Arial', 'C:/Windows/Fonts/arial.ttf' }, { 'Trebuchet MS', 'C:/Windows/Fonts/trebuc.ttf' },
    { 'Georgia', 'C:/Windows/Fonts/georgia.ttf' }, { 'Candara', 'C:/Windows/Fonts/candara.ttf' },
    { 'Corbel', 'C:/Windows/Fonts/corbel.ttf' }, { 'Constantia', 'C:/Windows/Fonts/constan.ttf' },
    { 'Franklin Gothic', 'C:/Windows/Fonts/framd.ttf' }, { 'Gadugi', 'C:/Windows/Fonts/gadugi.ttf' },
    { 'Leelawadee UI', 'C:/Windows/Fonts/LeelawUI.ttf' }, { 'Lucida Console', 'C:/Windows/Fonts/lucon.ttf' },
    { 'Cascadia Code', 'C:/Windows/Fonts/CascadiaCode.ttf' }, { 'Cascadia Mono', 'C:/Windows/Fonts/CascadiaMono.ttf' },
    { 'Comic Sans MS', 'C:/Windows/Fonts/comic.ttf' },
    { 'DejaVu Sans', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf' } } -- (the last: Linux tests)
local fontBytes, fontLoaded = {}, {}
fontNow = { face = nil, size = 17, want = nil, wantSize = nil } -- (declared at the top)
local fontThere = {}
local function font_there(path) -- (only looked for once; read when picked)
    if fontThere[path] == nil then
        local f = io.open(path, 'rb')
        fontThere[path] = (f ~= nil)
        if f ~= nil then f:close() end
    end
    return fontThere[path]
end
local function font_apply(path, size) -- between frames
    if (path ~= nil) and font_there(path) then
        if fontLoaded[path] == nil then
            local config = cimgui.ImFontConfig()
            config.FontDataOwnedByAtlas = false
            if fontBytes[path] == nil then
                local f = io.open(path, 'rb')
                fontBytes[path] = f and f:read('*a') or nil
                if f then f:close() end
            end
            local data = fontBytes[path]
            if data == nil then return end
            fontLoaded[path] = cimgui.GetIO().Fonts:AddFontFromMemoryTTF(ffi.cast('void*', data), #data, size, config)
        end
        if fontLoaded[path] ~= nil then
            cimgui.GetIO().FontDefault = fontLoaded[path]
            fontNow.face = path
        end
    end
    fontNow.size = math.max(13, math.min(22, size))
    cimgui.GetStyle().FontSizeBase = fontNow.size
    if GcEditLook ~= nil then -- the editor's cards and room grow with the font (common\gceditui.lua's Density)
        local fs = fontNow.size / 17
        if fs ~= GcEditLook.fontScale then
            GcEditLook.fontScale = fs
            if (app.editor ~= nil) and (app.editor.Relayout ~= nil) then app.editor.Relayout() end
        end
    end
    love.filesystem.write('font.txt', tostring(fontNow.face) .. '\n' .. fontNow.size)
end
GcAppLook = function() home_open(true) end -- the Editor menu's look line: Home, where Look is
-- Home > Look's editor lines: font, spacing, size, scale (the Editor menu points here)
app.look_editor = function(row, named, c1, c2, P)
    row('Editor', 6)
    named('Font', c1)
    local cur = 'Default'
    for _, f in ipairs(FONTS) do if f[2] == fontNow.face then cur = f[1] end end
    if cimgui.BeginCombo('##home_font', cur, 0) then
        for _, f in ipairs(FONTS) do
            if font_there(f[2]) and cimgui.Selectable_Bool(f[1] .. '##hf_' .. f[1], fontNow.face == f[2], 0,
                cimgui.ImVec2_Float(0, 0)) then fontNow.want = f[2] end
        end
        cimgui.EndCombo()
    end
    tip('The app\'s font (the ones Windows has). Saved.')
    named('Spacing', c2)
    local dens = (GcEditSpacing == 'Compact') and 'Compact' or 'Comfortable'
    if cimgui.BeginCombo('##home_spacing', dens, 0) then
        for _, d in ipairs({ 'Compact', 'Comfortable' }) do
            if cimgui.Selectable_Bool(d .. '##hsp_' .. d, dens == d, 0, cimgui.ImVec2_Float(0, 0))
                and (GcSpacingPick ~= nil) then GcSpacingPick(d) end
        end
        cimgui.EndCombo()
    end
    tip('Set editor cards. Compact: each slot as its icon (name and stats on hover), more fits.\nComfortable: each'
        .. ' slot names its piece and what is under it.')
    row('', 4)
    local function stepper(id, text, minus, plus)
        if button('-##' .. id .. 'm', P.btn) then minus() end
        cimgui.SameLine(0, 6)
        cimgui.TextUnformatted(text)
        cimgui.SameLine(0, 6)
        if button('+##' .. id .. 'p', P.btn) then plus() end
    end
    named('Size', c1)
    stepper('hfs', tostring(fontNow.size), function() fontNow.wantSize = fontNow.size - 1 end,
        function() fontNow.wantSize = fontNow.size + 1 end)
    tip('Text size, 13 to 22.')
    named('Scale', c2)
    local sc = tonumber((GcEditLook or {}).scale) or 1
    local function set_scale(v)
        v = math.max(0.8, math.min(1.5, math.floor(v * 20 + 0.5) / 20))
        if GcEditLook ~= nil then GcEditLook.scale = v end
        love.filesystem.write('scale.txt', tostring(v))
        if (app.editor ~= nil) and (app.editor.Relayout ~= nil) then app.editor.Relayout() end
    end
    stepper('hsc', math.floor(sc * 100 + 0.5) .. '%', function() set_scale(sc - 0.1) end,
        function() set_scale(sc + 0.1) end)
    tip('The set editor\'s room: card sizes and corners, 80% to 150%.')
end
local focused = true
local inputAt = 0 -- when the mouse or keyboard last did something here (love.timer.getTime)
local IDLE_AFTER = 1.5 -- s without input: drawn about 20 times a second, as behind the game
local function input() inputAt = love.timer.getTime() end

-- where and how big the window was left (the app's save folder), restored at start. Maximized: the size from before
-- that is kept, with a flag (restored maximized). The window comes back whole on its screen (title bar reachable).
local function save_window()
    if not love.window.isOpen() then return end -- (GoomSuite.exe handing over has none: it saved 0 x 0 = whole screen)
    local max = love.window.isMaximized()
    local x, y, d = love.window.getPosition()
    local w, h = love.graphics.getDimensions()
    if max then -- keep the normal size and place
        local o = { string.match(love.filesystem.read('window.txt') or '', '^(%-?%d+) (%-?%d+) (%d+) (%d+) (%d+)') }
        if o[1] ~= nil then x, y, w, h, d = tonumber(o[1]), tonumber(o[2]), tonumber(o[3]), tonumber(o[4]), tonumber(o[5]) end
    end
    love.filesystem.write('window.txt', string.format('%d %d %d %d %d %d', x, y, w, h, d or 1, max and 1 or 0))
end
local function load_window()
    local t = love.filesystem.read('window.txt')
    local x, y, w, h, d, m = string.match(t or '', '^(%-?%d+) (%-?%d+) (%d+) (%d+) (%d+) ?(%d?)')
    if (x ~= nil) and ((tonumber(w) < 900) or (tonumber(h) < 500)) then x = nil end -- (a bad save: as a first start)
    if x == nil then -- first start: room for the Bags tab beside the set (1760 x 960), as much as the screen has
        local dw, dh = love.window.getDesktopDimensions()
        local w, h = math.max(900, math.min(1760, dw - 80)), math.max(500, math.min(960, dh - 120))
        love.window.updateMode(w, h, {})
        love.window.setPosition(math.max(0, math.floor((dw - w) / 2)), math.max(0, math.floor((dh - h) / 2)))
        return
    end
    d = math.min(math.max(1, tonumber(d)), love.window.getDisplayCount()) -- (a screen since unplugged: the first)
    local dw, dh = love.window.getDesktopDimensions(d)
    w, h = math.min(tonumber(w), dw - 40), math.min(tonumber(h), dh - 80) -- never bigger than the screen
    x = math.min(math.max(0, tonumber(x)), math.max(0, dw - w))
    y = math.min(math.max(32, tonumber(y)), math.max(32, dh - h)) -- its title bar on the screen
    love.window.updateMode(math.max(900, w), math.max(500, h), { display = d })
    love.window.setPosition(x, y, d)
    if m == '1' then love.window.maximize() end
end

-- this app's release: version.txt in the built app (build.sh, from common\gcinclude.lua); run from source, that file
local function app_version()
    local v = love.filesystem.read('version.txt')
    if v ~= nil then return (string.match(v, '[%w%.%-]+')) end
    local f = io.open(love.filesystem.getSource() .. '/../../common/gcinclude.lua', 'r')
    if f == nil then return nil end
    local t = f:read('*a')
    f:close()
    return string.match(t, "gcinclude%.Version = '([^']+)'")
end


function love.load(args)
    -- GoomSuite.exe (the old name) with MeebSuite.exe beside it: start that and close (conf.lua: no window)
    if exe.Forward() then
        if exe.Start(exe.NEW) then
            love.update, love.draw = function() end, function() end
            love.event.quit()
            return
        end
        love.window.setMode(1280, 760, { resizable = true, minwidth = 900, minheight = 500, vsync = 1 })
        love.window.setTitle('MeebSuite')
    end
    if exe.other then -- another MeebSuite app is open (conf.lua exe.Single): only one at a time
        love.update, love.draw = function() end, function() end
        exe.Tell('MeebSuite is already open. Look for it on the taskbar.')
        love.event.quit()
        return
    end
    app.oldExe = not exe.RemoveOld() -- (still running: tried again for a few seconds, in love.update)
    pcall(function() love.window.setIcon(love.image.newImageData('meeble.png')) end)
    pcall(load_window)
    cimgui.love.Init()
    -- a Lua error inside a card, table or child (caught by its pcall) leaves ImGui's stacks open: ImGui closes them
    -- itself and goes on, where its default stopped the whole app on an assert ('Missing EndTable()')
    pcall(function() cimgui.GetIO().ConfigErrorRecoveryEnableAssert = false end)
    textures.Init(cimgui)
    hotbars.Init(cimgui, textures, { bg_alpha = bg_alpha, panel_alpha = panel_a, card_alpha = card_a, db = function() return app.db end, char = function() return app.active end,
        fill = function() return imgui.FillRect() end, note = function(t, bad) E.Note(t, bad) end, u32 = u32, v4 = v4,
        text_w = text_w, fit = fit, button = button, tip = tip,
        chars = function() -- every character the app knows (Hotbars > Copy, save, load: another character)
            local out = {}
            for _, key in ipairs(L.order) do
                local c = L.chars[key]
                if c ~= nil then out[#out + 1] = { c = c, name = name_of(c) } end
            end
            return out
        end })
    GcIconSource = textures.Icon -- the editor's icon() and png() ask these (common\gcedit.lua)
    GcPngSource = textures.Png
    -- the app's own spacing (Comfortable, unless its Editor menu picks another; in game: your EditorSpacing) and its
    -- own look for Comfortable: roomier, rounder (common\gceditui.lua's Comfortable, with more space)
    local picked = love.filesystem.read('spacing.txt')
    GcEditSpacing = ((picked == 'Compact') or (picked == 'Comfortable')) and picked or 'Comfortable'
    GcSpacingPick = function(v)
        GcEditSpacing = v
        love.filesystem.write('spacing.txt', v)
    end
    GcEditLook = { keep4 = true, -- the slot grid stays four cards wide (common\gceditui.lua's Layout)
        scale = math.max(0.8, math.min(1.5, tonumber(love.filesystem.read('scale.txt') or '') or 1)), -- (Scale)
        rects = { settings = { 0.08, 0.1, 0.84, 0.84 } }, -- MeebSwap settings opens big enough to read
        Comfortable = { spacing = { 6, 5 }, padding = { 8, 4 }, cardHeight = 116, card = 172, icon = 32,
            rowIcon = 20, names = true, windowRounding = 8, childRounding = 8, frameRounding = 6, scrollbarSize = 10,
            scrollbarRounding = 6 },
        -- Compact: icon cards as in game, with a little air between rows and in buttons (in game's: 4 x 2, 5 x 2)
        Compact = { spacing = { 5, 4 }, padding = { 7, 3 }, cardHeight = 84, card = 90, icon = 40, rowIcon = 20,
            names = false, windowRounding = 8, childRounding = 8, frameRounding = 6, scrollbarSize = 10,
            scrollbarRounding = 6 } }
    imgui.FillTitle = 'MeebSwap set editor' -- the editor's window fills the app's, under the strip
    imgui.FillRect = function()
        local w, h = love.graphics.getDimensions()
        local top = top_h()
        return 0, top, w - (app.showLog and log_w(w) or 0), h - top
    end
    local saved = love.filesystem.read('font.txt') or ''
    local face, size = string.match(saved, '^([^\n]*)\n(%d+)')
    face = ((face ~= nil) and font_there(face)) and face or nil
    for _, f in ipairs(FONTS) do -- else the first there (Segoe UI on Windows)
        if (face == nil) and font_there(f[2]) then face = f[2] end
    end
    font_apply(face, tonumber(size) or 17)
    local testDir = nil -- (--world <folder>: a test run on that folder's world.lua and db.lua, no game link)
    for i, a in ipairs(args or {}) do
        if a == '--world' and args[i + 1] then testDir = args[i + 1] end
    end
    if love.filesystem.read('pin.txt') == 'on' then pin(true) end
    if testDir ~= nil then -- (no link)
    elseif not L.Start() then -- (just updated: the old app may still be closing; tried again for a few seconds)
        app.linkRetry = love.timer.getTime() + 8
    end
    local picked = string.match(love.filesystem.read('mascot.txt') or '', '^(%w+)')
    home.pick = (picked ~= nil) and (picked ~= 'auto') and MASCOT_BY[picked] and picked or nil
    local bgPick, picA, panA, textM = string.match(love.filesystem.read('backdrop.txt') or '',
        '^(%w+)%s*([%d%.]*)%s*([%d%.]*)%s*(%a*)')
    for _, tm in ipairs(TEXT_MODES) do if tm[1] == textM then home.text = textM end end -- ('normal': the old default)
    home.picA = math.max(0, math.min(1, tonumber(picA) or home.picA))
    home.panA = math.max(0.3, math.min(1, tonumber(panA) or home.panA))
    if (bgPick == 'meadow') or (bgPick == 'rain') then bgPick = 'forest' end
    home.bg = (bgPick ~= nil) and (bgPick ~= 'plain') and BACKDROP_BY[bgPick] and bgPick or nil
    local now, last = app_version(), string.match(love.filesystem.read('last_version.txt') or '', '^([%w%.%-]+)')
    if (now ~= nil) and (last ~= nil) and (last ~= now) then -- just updated: Home says so, once
        app.justUpdated, app.showHome = { from = last, to = now }, true
    end
    if now ~= nil then love.filesystem.write('last_version.txt', now .. '\n') end
    updater.OnKey = function(ok, why) -- the tester key's test: the mascot says how it went (Home's bubble, a hop, a note)
        local t = love.timer.getTime()
        local text = ok and 'Key accepted! Dev builds are yours.' or ('That key didn\'t work: ' .. tostring(why) .. '.')
        home.say, home.hop, home.tip = { text = text, ok = ok, till = t + 12 }, t, 0
        E.Note(text, not ok, true, app.showHome) -- (Home open: its bubble says it, the Log keeps it)
    end
    updater.Init(fs, {
        installs = function() -- each game's Ashita folder the app knows (connected or saved characters)
            local out, seen = {}, {}
            for _, r in ipairs(setup.Folders()) do -- (added in Set up)
                if not seen[string.lower(r)] then seen[string.lower(r)] = true; out[#out + 1] = r end
            end
            for _, key in ipairs(L.order) do
                local i = install_root((L.chars[key].world.hello or {}).install)
                if (i ~= nil) and not seen[string.lower(i)] then seen[string.lower(i)] = true; out[#out + 1] = i end
            end
            return out
        end,
        note = function(t, bad, logOnly) E.Note(t, bad, nil, logOnly) end,
        chars = function(root) -- the games in that folder: what the waiting reloads need
            local out = {}
            for _, key in ipairs(L.order) do
                local c = L.chars[key]
                local h = c.world.hello or {}
                local i = install_root(h.install)
                if (i ~= nil) and (string.lower(i) == string.lower(root)) then
                    out[#out + 1] = { key = key, name = name_of(c), online = c.online, loadedAt = h.loadedAt,
                        send = function(text) return queue_reload(c, text) end }
                end
            end
            return out
        end,
        busy = function()
            if (app.editor ~= nil) and app.editor.IsOpen() and app.editor.Dirty() then
                return 'Unsaved edits: save them (or undo them) before updating.'
            end
        end,
        closeLink = function() if L.server ~= nil then L.server:close(); L.server = nil end end,
    }, app_version())
    setup.Init(cimgui, fs, updater, { note = function(t, bad) E.Note(t, bad) end, button = button, tip = tip,
        v4 = v4, u32 = u32, card = card, card_title = card_title, fill = function() return imgui.FillRect() end })
    shorthand.Init(cimgui, fs, { note = function(t, bad) E.Note(t, bad) end, button = button, tip = tip, v4 = v4,
        card = card, card_title = card_title, fill = function() return imgui.FillRect() end,
        db = function() return app.db end,
        roots = function() return updater.installs() end,
        active = function() -- the open character's game folder and name (Shorthand loads <Name>.xml when there is one)
            local c = app.active
            if c == nil then return nil end
            return { root = install_root((c.world.hello or {}).install), name = (c.world.hello or {}).char }
        end,
        reload = function(root) -- /shh reload to each connected game in that folder: how many it went to, and how
            -- many run a MeebSwap older than this app's (theirs turns /shh reload down: gclink's APP_CMDS)
            local function older(a, b) -- dotted versions: a before b
                local x, y = {}, {}
                for n in string.gmatch(tostring(a), '%d+') do x[#x + 1] = tonumber(n) end
                for n in string.gmatch(tostring(b), '%d+') do y[#y + 1] = tonumber(n) end
                for k = 1, math.max(#x, #y) do
                    if (x[k] or 0) ~= (y[k] or 0) then return (x[k] or 0) < (y[k] or 0) end
                end
                return false
            end
            local n, old = 0, 0
            for _, key in ipairs(L.order) do
                local c = L.chars[key]
                local hl = c.world.hello or {}
                local i = install_root(hl.install)
                if c.online and (i ~= nil) and (string.lower(i) == string.lower(root)) then
                    if (hl.gs == nil) or older(hl.gs, updater.appVersion) then old = old + 1
                    elseif c.Send({ t = 'cmd', text = '/shh reload' }) then n = n + 1 end
                end
            end
            return n, old
        end })
    if testDir ~= nil then
        load_test(testDir)
        return
    end
    -- the characters seen before: their files open now, offline, until their games connect
    local saved = L.LoadSaved()
    for _, c in ipairs(saved) do
        c.eng = E.NewEngine(c)
        pcall(E.FillEngine, c.eng, c.world.engine)
    end
    if saved[1] ~= nil then
        saved[1].wantOpen = true
        load_db(saved[1].world.hello.cache)
    end
    if (saved[1] == nil) and (#setup.Folders() == 0) and (last == nil) then setup_open() end -- (the very first start)
end

-- each character's world, saved when it changed (at most every 30 s), so the app opens it offline next time
local function save_changed(all)
    local t = love.timer.getTime()
    if not all and (t - app.saveAt < 30) then return end
    app.saveAt = t
    for _, key in ipairs(L.order) do
        local c = L.chars[key]
        if c.changed then L.Save(c) end
    end
end

-- Where this app is, for the game: each known game folder's meebswap\app.txt holds the exe's full path, so MeebUI's
-- Home can start the app (its App button). Written when it differs, checked every 30 s (folders are found as games
-- connect).
local appNote = { at = -30, done = {} }
local function note_app_path()
    if (exe.dir == nil) or (love.timer.getTime() - appNote.at < 30) then return end
    appNote.at = love.timer.getTime()
    local path = exe.dir .. '\\' .. exe.NEW
    local f = io.open(path, 'rb')
    if f == nil then path = exe.dir .. '\\' .. exe.name else f:close() end
    for _, root in ipairs(updater.installs()) do
        local dir = root .. 'config/addons/luashitacast/meebswap/'
        if (appNote.done[root] ~= path) and fs.exists(dir) then
            local o = io.open(dir .. 'app.txt', 'wb')
            if o ~= nil then o:write(path); o:close(); appNote.done[root] = path end
        end
    end
end

function love.update(dt)
    pcall(note_app_path)
    if app.linkRetry ~= nil then
        if L.Start() then app.linkRetry = nil
        elseif love.timer.getTime() > app.linkRetry then
            app.linkRetry = nil
            E.Note('The link to the games is off: ' .. tostring(L.err), true)
        end
    end
    updater.Poll()
    if app.oldExe and (love.timer.getTime() < 20) and (love.timer.getTime() - (app.oldExeAt or 0) > 2) then
        app.oldExeAt = love.timer.getTime()
        app.oldExe = not exe.RemoveOld()
    end
    if (next(updater.latest) ~= nil) and (love.timer.getTime() - (app.pendingAt or -10) > 5) then
        app.pendingAt = love.timer.getTime() -- (reads each game's common\gcinclude.lua: every 5 s, not each frame)
        app.pending = updater.Pending()
    end
    -- behind the game, or left alone in front: about 20 frames a second is plenty (input wakes it at once)
    if ((not focused) or (love.timer.getTime() - inputAt > IDLE_AFTER)) and not app.animating then love.timer.sleep(0.04) end
    -- a close warned of unsaved edits: once they are saved or undone, the next close with new ones warns again
    if app.quitWarned and not ((app.editor ~= nil) and app.editor.IsOpen() and app.editor.Dirty()) then
        app.quitWarned = false
    end
    if not app.test then
        L.Pump()
        if app.dbLoad ~= nil then
            if app.dbLoad() then app.dbLoad = nil end
        end
        for _, key in ipairs(L.order) do
            local c = L.chars[key]
            local t = love.timer.getTime()
            if (c.reopen ~= nil) and (c.reopenAt ~= nil) and (t - c.reopenAt > 10) then
                c.reopenAt, c.wantOpen, c.savedOffline = nil, true, true -- Save's reload: no game came back
            end
            if c.online and (c.reopen == nil) and L.Ready(c) and (t - (c.staleAt or 0) > 2) then
                c.staleAt, c.stale = t, stale(c) -- its files against when the game loaded them, every 2 s
            end
            follow(c)
            pump_reloads(c, t)
            if c.online and (c.dbChecked == false) and (app.db ~= nil) and (app.dbLoad == nil) then
                c.dbChecked = true
                local old = (app.dbVersion or 1) < DB_V -- an older layout: no log names, no hotbar fields
                if not app.dbFresh and not app.dbAsked and (old or db_misses(c))
                    and c.Send({ t = 'resources', fresh = true }) then
                    app.dbFresh, app.dbAsked = true, true
                    E.Note(old and 'The item data is from an older MeebSwap: the game makes it again (a few seconds).'
                        or 'Items newer than the item data: the game makes it again (a few seconds).', false)
                end
            end
        end
        save_changed(false)
    end
    if editing() and (app.active ~= nil) and (app.editor.FilePath ~= nil) then -- the file open now (its file menu
        local path, draft = app.editor.FilePath() -- switches it: BLU.lua while on RNG)
        if (path ~= nil) and ((path ~= app.titlePath) or (draft ~= app.titleDraft)) then
            app.titlePath, app.titleDraft = path, draft
            local file = (string.match(tostring(path), '[^\\/]+$') or '?') .. (draft and ' (draft)' or '')
            app.title = 'MeebSuite: ' .. name_of(app.active) .. ' ' .. file
            app.status = name_of(app.active) .. ': ' .. file
        end
    end
    local title = ((changes() > 0) and '* ' or '') .. (app.title or 'MeebSuite')
    if title ~= app.shownTitle then
        app.shownTitle = title
        love.window.setTitle(title)
    end
    cimgui.love.Update(dt)
    if (fontNow.want ~= nil) or (fontNow.wantSize ~= nil) then -- a font picked in the Editor menu: between frames
        font_apply(fontNow.want or fontNow.face, fontNow.wantSize or fontNow.size)
        fontNow.want, fontNow.wantSize = nil, nil
    end
    cimgui.NewFrame()
end

-- Behind everything: a soft gradient from the theme (its accent a little at the top, deeper at the bottom) and a
-- faint mascot (the one in use) at the bottom right, or Home's Backdrop pick (a card's art, filling the window, faint). Seen around the
-- cards, and a little through the editor (its background 88%).
local backdrop = { key = nil, mesh = nil, art = {} }
local function draw_backdrop(P)
    local w, h = love.graphics.getDimensions()
    local top = { P.bg[1] + (P.sel[1] - P.bg[1]) * 0.10, P.bg[2] + (P.sel[2] - P.bg[2]) * 0.10,
        P.bg[3] + (P.sel[3] - P.bg[3]) * 0.10 }
    local bot = { P.bg[1] * 0.80, P.bg[2] * 0.80, P.bg[3] * 0.80 }
    local key = string.format('%d %d %.3f %.3f %.3f %.3f %.3f %.3f', w, h, top[1], top[2], top[3], bot[1], bot[2], bot[3])
    if key ~= backdrop.key then
        backdrop.mesh = love.graphics.newMesh({ { 0, 0, 0, 0, top[1], top[2], top[3], 1 },
            { w, 0, 1, 0, top[1], top[2], top[3], 1 }, { w, h, 1, 1, bot[1], bot[2], bot[3], 1 },
            { 0, h, 0, 1, bot[1], bot[2], bot[3], 1 } }, 'fan', 'static')
        backdrop.key = key
    end
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(backdrop.mesh)
    local pick = home.bg and BACKDROP_BY[home.bg]
    if pick and pick.file then
        if backdrop.art[pick.key] == nil then
            local ok, img = pcall(love.graphics.newImage, pick.file)
            backdrop.art[pick.key] = (ok and (img ~= nil)) and img or false
        end
        local img = backdrop.art[pick.key]
        if img then -- cover: fills the window, centred, cut at the long side
            local s = math.max(w / img:getWidth(), h / img:getHeight())
            love.graphics.setColor(1, 1, 1, home.picA * (app.showHome and 0.6 or 1)) -- (Home > Look's Picture; Home a little softer)
            love.graphics.draw(img, (w - img:getWidth() * s) / 2, (h - img:getHeight() * s) / 2, 0, s, s)
            love.graphics.setColor(1, 1, 1, 1)
            return
        end
    end
    -- Plain: the mascot in use, faint at the bottom right (Meeble / Daifuku: their art)
    local m = mascot()
    local pixel = false
    local file = m.file
    if backdrop.art['corner:' .. file] == nil then
        local ok, img = pcall(love.graphics.newImage, file)
        if not ok or (img == nil) then
            ok, img = pcall(function() -- run from source: the themes' art is in common\
                local f = io.open(source .. '/../../common/' .. file, 'rb')
                if f == nil then return nil end
                local d = f:read('*a'); f:close()
                return love.graphics.newImage(love.image.newImageData(love.filesystem.newFileData(d, file)))
            end)
        end
        img = (ok and (img ~= nil)) and img or false
        if img and pixel then img:setFilter('nearest', 'nearest') end
        backdrop.art['corner:' .. file] = img
    end
    local g = backdrop.art['corner:' .. file]
    if g then
        local sc = pixel and 3 or (150 / g:getHeight())
        love.graphics.setColor(1, 1, 1, 0.08)
        love.graphics.draw(g, w - sc * g:getWidth() - 26, h - sc * g:getHeight() - 24, 0, sc, sc)
        love.graphics.setColor(1, 1, 1, 1)
    end
end

function love.draw()
    app.frame, app.animating = (app.frame or 0) + 1, false
    local P = pal()
    love.graphics.clear(P.bg[1], P.bg[2], P.bg[3], 1)
    pcall(draw_backdrop, P)
    -- Home > Look > Text: the dim text as bright as the rest (where a window doesn't set its own)
    local bright = (home.text ~= 'dim')
    if bright then cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_TextDisabled, v4(P.text, 0.85)) end
    -- Shorthand or Hotbars opened from Home, now closed (its X, Esc, its button): back to Home
    if app.backHome and not (shorthand.IsOpen() or hotbars.IsOpen()) then
        app.backHome = false
        if not app.showHome then home_open(true) end
    end
    draw_strip()
    draw_stitch()
    draw_banner()
    local bars = hotbars.IsOpen() and (app.active ~= nil)
    local ok, err = true, nil
    if app.showHome or shorthand.IsOpen() then -- (Home and Shorthand show instead of the editor: drawn below)
    elseif bars then ok, err = pcall(hotbars.Draw, P)
    else
        local own = (app.editor ~= nil) and (app.editor.Palette ~= nil) and app.editor.Palette() or nil
        if (own ~= nil) and (own.bg ~= nil) then own.bg[4] = bg_alpha() end -- (the backdrop through it)
        if GcEditLook ~= nil then
            GcEditLook.panelAlpha, GcEditLook.cardAlpha = home.bg and panel_a(), home.bg and card_a()
            GcEditLook.brightText = bright
        end
        ok, err = pcall(E.Fire, 'd3d_present')
    end
    if not ok and (err ~= app.lastErr) then
        app.lastErr = err
        E.Note('Render: ' .. tostring(err), true)
    end
    draw_welcome()
    draw_chars()
    draw_import_ask()
    draw_home()
    draw_log()
    if setup.IsOpen() then dim_behind('setup', setup.Close) end
    setup.Draw()
    shorthand.Draw()
    draw_crash()
    draw_report()
    draw_notes()
    keep_min_size()
    if bright then cimgui.PopStyleColor(1) end
    cimgui.Render()
    cimgui.love.RenderDrawLists()
    textures.Flush()
end

love.mousemoved = function(x, y) input(); cimgui.love.MouseMoved(x, y) end
love.mousepressed = function(_, _, button) input(); cimgui.love.MousePressed(button) end
love.mousereleased = function(_, _, button) input(); cimgui.love.MouseReleased(button) end
love.wheelmoved = function(x, y) input(); cimgui.love.WheelMoved(x, y) end
love.keypressed = function(key)
    input()
    if love.keyboard.isDown('lctrl', 'rctrl') then
        if key == 's' then ask_save(); return end
        if (key == 'f') and editing() and (app.editor.FocusFind ~= nil) then app.editor.FocusFind(); return end
        if key == 'tab' then next_character(love.keyboard.isDown('lshift', 'rshift') and -1 or 1); return end
    end
    if (key == 'escape') and rep.open then rep.open = false; return end
    if (key == 'escape') and (app.importAsk ~= nil) then app.importAsk = nil; return end
    if (key == 'escape') and app.showChars then app.showChars = false; return end
    if (key == 'escape') and setup.IsOpen() then setup.Close(); return end
    if (key == 'escape') and shorthand.IsOpen() then shorthand.Close(); return end
    if (key == 'escape') and app.showLog then app.showLog = false; return end
    cimgui.love.KeyPressed(key)
end
love.keyreleased = function(key) input(); cimgui.love.KeyReleased(key) end
love.textinput = function(t) input(); cimgui.love.TextInput(t) end
love.resize = function() input() end
love.directorydropped = function(path) -- an Ashita folder: Set up
    input()
    if setup.Add(path) then setup_open() end
end
love.filedropped = function(file)
    input()
    local ok, err = pcall(import_dropped, file:getFilename())
    if not ok then E.Note('Import: ' .. tostring(err), true) end
end
love.focus = function(f)
    focused = f
    input()
    cimgui.love.Focus(f)
end
love.quit = function()
    -- unsaved edits: the first close only warns (a second one quits without them)
    if (app.editor ~= nil) and app.editor.IsOpen() and app.editor.Dirty() and not app.quitWarned then
        app.quitWarned = true
        E.Note('Unsaved edits: Save + reload first, or close again to quit without them.', true)
        return true
    end
    pcall(save_window)
    if not app.test then pcall(save_changed, true) end
    return cimgui.love.Shutdown()
end
