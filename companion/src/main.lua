-- GoomSwap's companion app (GoomSwap.exe): the set editor (/gcedit) in its own window, outside the game.
-- It runs GoomSwap's own editor files (luashitacast\common\gcedit*.lua, from the game's folder) through stand-ins
-- for the game (shim\): an Ashita-style imgui on cimgui-love, and Ashita / LuaAshitacast / GoomSwap read from what
-- each character's game sends over the link (link.lua; the game connects by itself). Bag moves, Save's reload and other
-- commands go back to that game. Every boxed character connects; the strip on top picks whose file is open.
-- Each character's last game data is kept (link.lua's L.Save), so its files open and save with no game running
-- (offline); when its game comes back, a file saved meanwhile gets a 'Reload in game' button.
local ffi = require('ffi')

local source = love.filesystem.getSource()
local folder = (not love.filesystem.isFused()) and not string.match(string.lower(source), '%.love$')
local base = folder and source or love.filesystem.getSourceBaseDirectory()
package.cpath = string.format('%s;%s/?.dll;%s/?.so', package.cpath, base, base)
local cimgui = require('cimgui')
local serial = require('serial')
local textures = require('shim.textures')
local imgui = require('shim.imgui')(cimgui, textures)
package.preload['imgui'] = function() return imgui end
local E = require('shim.ashita')
local L = require('link')
local fs = require('shim.fs')
local profiles = require('profiles')

local STRIP = 34 -- the character strip's least height (more for a bigger font); the editor fills the rest
local BANNER = 26 -- the offline bar under the strip, while the open character's game is away
local fontNow -- the app's font: face and size (the LÖVE part, further down)
local prof -- the Profiles panel's state (with the panel, further down)
local app = {
    status = 'Waiting for the game: it connects by itself while a GoomSwap job file is loaded'
        .. ' (with GoomSwap\'s newest common folder).', bad = false,
    editor = nil, -- GoomSwap's gcedit module, from the game's luashitacast folder
    openFor = nil, -- the character whose file is open
    active = nil, -- that character
    db = nil, dbLoad = nil, dbState = nil, -- the game's resources (its cache file), shared by every character
    test = false,
    quitWarned = false,
    dbFresh = false, -- the game was asked to make its item data again (new items since): take its next cache
    saveAt = 0, -- when the characters' changed worlds were last saved
}

local OWN = { bg = { 0.067, 0.082, 0.110, 1 }, panel = { 0.082, 0.102, 0.137, 1 }, btn = { 0.176, 0.200, 0.251, 1 },
    save = { 0.184, 0.435, 0.839, 1 }, okBg = { 0.125, 0.227, 0.169, 1 }, ok = { 0.435, 0.812, 0.557, 1 },
    text = { 0.902, 0.910, 0.925, 1 }, dim = { 0.604, 0.639, 0.698, 1 }, bad = { 0.937, 0.490, 0.490, 1 },
    -- (as common\gcedit.lua's palette: the welcome card and notes before the editor has loaded)
    edge = { 0.208, 0.239, 0.294, 1 }, sel = { 0.365, 0.647, 1.0, 1 }, warn = { 0.941, 0.659, 0.376, 1 },
    warnBg = { 0.259, 0.184, 0.110, 1 }, badBg = { 0.271, 0.133, 0.165, 1 }, saveHi = { 0.290, 0.525, 0.910, 1 } }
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

-- == Notes: what the app says comes up at the bottom right (a word 4 s, a problem 9 s; a hovered one waits; a
-- click puts it away), and the last 30 stay in the strip's Log. The strip's own line says what is open. ==
local notes = { list = {}, shown = {}, unseen = 0 }
local NOTE_KEEP, NOTE_SHOWN, NOTE_OK, NOTE_BAD, NOTE_FADE = 30, 3, 4, 9, 0.6
function E.Note(text, bad)
    text, bad = tostring(text), bad == true
    print((bad and 'ERR: ' or '') .. text)
    local t = love.timer.getTime()
    local n = { text = text, bad = bad, at = os.time(), born = t, till = t + (bad and NOTE_BAD or NOTE_OK) }
    table.insert(notes.list, 1, n)
    if #notes.list > NOTE_KEEP then notes.list[#notes.list] = nil end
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

-- GoomSwap's own gcedit.Open on its job file, as /gcedit does; or on a draft (src read, target written by Save)
local function open_editor(c, setName, slot, draft)
    activate(c)
    if app.editor == nil then
        local ok, mod = pcall(gFunc.LoadFile, 'common\\gcedit.lua')
        if not ok or type(mod) ~= 'table' then
            E.Note('The editor did not load: ' .. tostring(mod), true)
            return
        end
        app.editor = mod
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
    app.title = 'GoomSwap: ' .. name_of(c) .. ' ' .. file -- (love.update adds '* ' while edits are unsaved)
    app.status, app.bad = name_of(c) .. ': ' .. file, false -- (offline: the bar under the strip says so)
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
-- <Name>_<JOB>.lua; not GoomSwap's example) and /lac reload; else <Name>_<id>\<JOB>.lua and /lac load. Another job's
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

-- the game's item data (its cache file), shared by every character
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
L.On.icons = function(_, ids, bad)
    textures.Written(ids)
    if bad ~= nil then E.Note('Item icons: ' .. tostring(bad), true) end
end
L.On.report = function(c, text, bad)
    if c == app.active then
        E.Note(text, bad)
        if gcmove.OnChange ~= nil then pcall(gcmove.OnChange) end -- the editor reads the bags again
    end
end
L.On.draft = function(c, d) -- /gcimport @app: its draft, made by its game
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
local function top_h() return strip_h() + (offline_now() and BANNER or 0) end
local function changes() -- unsaved edits in the open file
    if not editing() then return 0 end
    if app.editor.Changes ~= nil then return app.editor.Changes() end
    return app.editor.Dirty() and 1 or 0
end
local function u32(c, a) return cimgui.GetColorU32_Vec4(v4(c, a)) end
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
        app.openFor, app.active, app.title = nil, nil, 'GoomSwap'
    end
    L.Forget(c)
    E.Note(name_of(c) .. ' forgotten (its game connecting brings it back).', false)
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

local function log_popup()
    if not cimgui.BeginPopup('##gcapp_log', 0) then return end
    local P = pal()
    cimgui.PushTextWrapPos(cimgui.GetCursorPosX() + 460)
    if #notes.list == 0 then cimgui.TextDisabled('Nothing yet.') end
    for _, n in ipairs(notes.list) do
        cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(n.bad and P.bad or P.text))
        cimgui.TextUnformatted(os.date('%H:%M', n.at) .. '  ' .. n.text)
        cimgui.PopStyleColor(1)
    end
    cimgui.PopTextWrapPos()
    if (#notes.list > 0) and cimgui.SmallButton('Clear##gcapp_log') then
        notes.list, notes.shown = {}, {}
        cimgui.CloseCurrentPopup()
    end
    cimgui.EndPopup()
end

-- the strip: a button per character (a dot: green connected, grey not; its job in the job's colour), the open file,
-- and at the right: unsaved edits, the Log, the pin
local function draw_strip()
    local w = love.graphics.getWidth()
    local P = pal() -- the theme's: selected, connected, not connected
    cimgui.SetNextWindowPos(cimgui.ImVec2_Float(0, 0))
    cimgui.SetNextWindowSize(cimgui.ImVec2_Float(w, strip_h()))
    -- rounded, roomier buttons, as the editor's
    cimgui.PushStyleVar_Vec2(cimgui.ImGuiStyleVar_WindowPadding, cimgui.ImVec2_Float(8, 7))
    cimgui.PushStyleVar_Vec2(cimgui.ImGuiStyleVar_FramePadding, cimgui.ImVec2_Float(8, 3))
    cimgui.PushStyleVar_Vec2(cimgui.ImGuiStyleVar_ItemSpacing, cimgui.ImVec2_Float(6, 4))
    cimgui.PushStyleVar_Float(cimgui.ImGuiStyleVar_FrameRounding, 6)
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_WindowBg, v4(P.bg)) -- the theme's, as the editor's
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(P.text))
    cimgui.Begin('##strip', nil, bit.bor(cimgui.ImGuiWindowFlags_NoTitleBar, cimgui.ImGuiWindowFlags_NoResize,
        cimgui.ImGuiWindowFlags_NoMove, cimgui.ImGuiWindowFlags_NoScrollbar, cimgui.ImGuiWindowFlags_NoSavedSettings))
    local space = text_w(' ')
    local dl = cimgui.GetWindowDrawList()
    for i, key in ipairs(L.order) do
        local c = L.chars[key]
        if i > 1 then cimgui.SameLine() end
        local on = (app.active == c)
        local col = c.online and (on and P.save or P.okBg) or P.btn
        cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Button, v4(col))
        local name, job = name_of(c), job_of(c)
        -- room for the dot before the name, and for the job after it (drawn over in its colour)
        local jobRoom = (job ~= nil) and string.rep(' ', math.ceil(text_w(' ' .. job) / space)) or ''
        if cimgui.SmallButton('    ' .. name .. jobRoom .. '##ch' .. i) and not on then switch_to(c) end
        local mn, mx = cimgui.GetItemRectMin(), cimgui.GetItemRectMax()
        dl:AddCircleFilled(cimgui.ImVec2_Float(mn.x + 11, (mn.y + mx.y) / 2), 3.5,
            u32(quiet(c) and P.warn or (c.online and P.ok or P.dim), c.online and 1 or 0.7), 12)
        if job ~= nil then -- on a dark chip: its colour reads on any button (BLU on the selected blue)
            local jx, jw = mn.x + 8 + text_w('    ' .. name .. ' '), text_w(job)
            dl:AddRectFilled(cimgui.ImVec2_Float(jx - 3, mn.y + 1), cimgui.ImVec2_Float(jx + jw + 3, mx.y - 1),
                u32(P.bg, 0.6), 4, 0)
            dl:AddText_Vec2(cimgui.ImVec2_Float(jx, mn.y), u32(JOB_COL[job] or P.dim), job, nil)
        end
        cimgui.PopStyleColor(1)
        if cimgui.BeginPopupContextItem('##chmenu' .. i, 1) then -- right-click: forget a character not connected
            if c.online then
                cimgui.TextDisabled('Connected: its game is on.')
            elseif cimgui.Selectable_Bool('Forget ' .. name, false, 0, cimgui.ImVec2_Float(0, 0)) then
                forget(c)
            end
            cimgui.EndPopup()
        end
        if cimgui.IsItemHovered(0) then
            cimgui.SetTooltip('%s', quiet(c) and ('Connected, but no word from its game for ' .. heard(c)
                    .. ' s (minimized, busy or frozen?).')
                or (c.online and 'Connected to its game. Ctrl+Tab: the next character.')
                or ('Offline: its game data from ' .. when(c.savedAt) .. '. Edit and save; the game uses it at its'
                    .. ' next /lac reload.'))
        end
    end
    local a = app.active
    if (a ~= nil) and a.online and a.stale then
        cimgui.SameLine(0, 12)
        cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Button, v4(P.warnBg))
        cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(P.warn))
        if cimgui.SmallButton('Reload in game##stale') and a.Send({ t = 'cmd', text = '/lac reload' }) then
            a.stale, a.reloading = false, true
            E.Note(name_of(a) .. ': reloading its job file...', false)
        end
        cimgui.PopStyleColor(2)
        if cimgui.IsItemHovered(0) then
            cimgui.SetTooltip('%s', 'Its files changed since the game loaded them (saved here while it was away, or by'
                .. ' hand). Reload so the game uses them.')
        end
    end
    -- the right end: unsaved edits (a click: Save's review), the Log (problems not seen yet: red), the pin
    local n = changes()
    local unsaved = (n > 0) and string.format('%d unsaved##unsaved', n) or nil
    local logLabel = (notes.unseen > 0) and string.format('Log (%d)##log', notes.unseen) or 'Log##log'
    local pinLabel = 'On top##pin'
    local charsLabel = 'Characters##chars'
    local profLabel = 'Profiles##profiles'
    local function bw(label) return text_w((string.gsub(label, '##.*$', ''))) + 16 end
    local right = bw(charsLabel) + 6 + bw(profLabel) + 6 + bw(logLabel) + 6 + bw(pinLabel)
        + (unsaved and (bw('    ' .. unsaved) + 6) or 0)
    local rightX = w - 8 - right
    -- the open file (or what the app is doing), cut to the room left
    if #L.order > 0 then cimgui.SameLine(0, 16) end
    local text = app.dbState or app.status
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(app.bad and P.bad or P.dim))
    cimgui.TextUnformatted(fit(text, rightX - cimgui.GetCursorPosX() - 12))
    cimgui.PopStyleColor(1)
    cimgui.SameLine(rightX, 0)
    if unsaved then
        cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Button, v4(P.warnBg))
        cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(P.warn))
        if cimgui.SmallButton('    ' .. unsaved) then ask_save() end
        local mn, mx = cimgui.GetItemRectMin(), cimgui.GetItemRectMax()
        dl:AddCircleFilled(cimgui.ImVec2_Float(mn.x + 11, (mn.y + mx.y) / 2), 3.5, u32(P.warn), 12)
        cimgui.PopStyleColor(2)
        if cimgui.IsItemHovered(0) then cimgui.SetTooltip('%s', 'Unsaved edits. Click or Ctrl+S: review and save.') end
        cimgui.SameLine()
    end
    local open = app.showChars -- (as pushed: the click below flips it)
    if open then cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Button, v4(P.save)) end
    if cimgui.SmallButton(charsLabel) then app.showChars, app.showProfiles = not app.showChars, false end
    if open then cimgui.PopStyleColor(1) end
    if cimgui.IsItemHovered(0) then cimgui.SetTooltip('%s', 'Every character: its game, its file, what needs doing.') end
    cimgui.SameLine()
    local profOpen = app.showProfiles -- (as pushed: the click below flips it)
    if profOpen then cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Button, v4(P.save)) end
    if cimgui.SmallButton(profLabel) then
        app.showProfiles, app.showChars = not app.showProfiles, false
        if app.showProfiles then prof.list, prof.filter = nil, nil end -- (read again: friends may have shared)
    end
    if profOpen then cimgui.PopStyleColor(1) end
    if cimgui.IsItemHovered(0) then
        cimgui.SetTooltip('%s', 'Job files shared with friends through a cloud folder: open one as a draft, share yours.')
    end
    cimgui.SameLine()
    local red = notes.unseen > 0 -- (as pushed: the click below sets it back to 0)
    if red then cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(P.bad)) end
    if cimgui.SmallButton(logLabel) then
        notes.unseen = 0
        cimgui.OpenPopup_Str('##gcapp_log', 0)
    end
    if red then cimgui.PopStyleColor(1) end
    if cimgui.IsItemHovered(0) then cimgui.SetTooltip('%s', 'What the app said lately.') end
    log_popup()
    cimgui.SameLine()
    local lit = pinned -- (as pushed: the click below flips it)
    if lit then cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Button, v4(P.save)) end
    if cimgui.SmallButton(pinLabel) then pin(not pinned) end
    if lit then cimgui.PopStyleColor(1) end
    if cimgui.IsItemHovered(0) then
        cimgui.SetTooltip('%s', pinned and 'On top of other windows. Click to let it go.'
            or 'Keep this window on top of the game (a windowed or borderless game).')
    end
    cimgui.End()
    cimgui.PopStyleColor(2)
    cimgui.PopStyleVar(4)
end

local function flags(...) return bit.bor(cimgui.ImGuiWindowFlags_NoSavedSettings, ...) end

-- the bar under the strip while the open character's game is away
local function draw_banner()
    if not offline_now() then return end
    local P, w, a = pal(), love.graphics.getWidth(), app.active
    cimgui.SetNextWindowPos(cimgui.ImVec2_Float(0, strip_h()))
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

-- no file open (no game yet, or none seen before): Goomy, what the app waits for, and each step as it is done
local function draw_welcome()
    if editing() then return end
    local P = pal()
    local x, y, w, h = imgui.FillRect()
    local cw = math.min(560, w - 40)
    cimgui.SetNextWindowPos(cimgui.ImVec2_Float(x + w / 2, y + h / 2), cimgui.ImGuiCond_Always, cimgui.ImVec2_Float(0.5, 0.5))
    cimgui.SetNextWindowSize(cimgui.ImVec2_Float(cw, 0), cimgui.ImGuiCond_Always)
    cimgui.PushStyleVar_Vec2(cimgui.ImGuiStyleVar_WindowPadding, cimgui.ImVec2_Float(24, 20))
    cimgui.PushStyleVar_Float(cimgui.ImGuiStyleVar_WindowRounding, 10)
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_WindowBg, v4(P.panel))
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Border, v4(P.edge))
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(P.text))
    if cimgui.Begin('##welcome', nil, flags(cimgui.ImGuiWindowFlags_NoDecoration, cimgui.ImGuiWindowFlags_NoMove,
        cimgui.ImGuiWindowFlags_NoNav)) then
        local inner = cimgui.GetContentRegionAvail().x
        local function centred(t, col)
            local tw = text_w(t)
            cimgui.SetCursorPosX(cimgui.GetCursorPosX() + math.max(0, (inner - tw) / 2))
            cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(col))
            cimgui.TextUnformatted(t)
            cimgui.PopStyleColor(1)
        end
        local goomy = textures.Own('goomy_wave.png') or textures.Own('goomy.png')
        if goomy ~= nil then
            cimgui.SetCursorPosX(cimgui.GetCursorPosX() + math.max(0, (inner - goomy.w) / 2))
            imgui.Image(goomy.id, { goomy.w, goomy.h })
        end
        centred('GoomSwap companion', P.sel)
        local online, seen = false, #L.order > 0
        for _, key in ipairs(L.order) do if L.chars[key].online then online = true end end
        local dots = string.rep('.', math.floor(love.timer.getTime() * 2) % 4)
        if L.server == nil then
            centred('Port ' .. L.PORT .. ' is taken: is GoomSwap.exe already open?', P.bad)
        elseif app.dbState ~= nil then
            centred(app.dbState, P.dim)
        elseif online then
            centred('Opening the job file' .. dots, P.dim)
        else
            centred('Waiting for the game' .. dots, P.dim)
        end
        cimgui.Spacing()
        cimgui.Separator()
        cimgui.Spacing()
        local dl = cimgui.GetWindowDrawList()
        local lineH = cimgui.GetTextLineHeight()
        local function step(done, t)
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
        step(seen, 'Start the game with a GoomSwap job file loaded (copy examples\\<JOB>.lua into your character'
            .. ' folder, then /lac load).')
        step(online, 'It connects by itself within a few seconds. In game, /gcapp says whether it is connected'
            .. ' (/gcapp on if you turned it off); /lac reload after updating GoomSwap\'s common folder.')
        step(app.db ~= nil, 'The game writes its item data once (a few seconds); then the job file opens here.')
        cimgui.Spacing()
        cimgui.PushTextWrapPos(0)
        cimgui.TextDisabled('Characters seen before open here offline, from their last game data, with no game'
            .. ' running.')
        cimgui.PopTextWrapPos()
    end
    cimgui.End()
    cimgui.PopStyleColor(3)
    cimgui.PopStyleVar(2)
end

-- Characters: each one's game, data, file and what needs doing, a click from opening it
local function draw_chars()
    if not app.showChars then return end
    local P = pal()
    local x, y, w = imgui.FillRect()
    cimgui.SetNextWindowPos(cimgui.ImVec2_Float(x + w / 2, y + 40), cimgui.ImGuiCond_Always, cimgui.ImVec2_Float(0.5, 0))
    cimgui.SetNextWindowSize(cimgui.ImVec2_Float(math.min(860, w - 40), 0), cimgui.ImGuiCond_Always)
    cimgui.PushStyleVar_Vec2(cimgui.ImGuiStyleVar_WindowPadding, cimgui.ImVec2_Float(18, 14))
    cimgui.PushStyleVar_Float(cimgui.ImGuiStyleVar_WindowRounding, 10)
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_WindowBg, v4(P.panel))
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Border, v4(P.edge))
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(P.text))
    if cimgui.Begin('##characters', nil, flags(cimgui.ImGuiWindowFlags_NoDecoration, cimgui.ImGuiWindowFlags_NoMove,
        cimgui.ImGuiWindowFlags_NoNav)) then
        cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(P.sel))
        cimgui.TextUnformatted('Characters')
        cimgui.PopStyleColor(1)
        cimgui.SameLine(cimgui.GetWindowWidth() - 18 - text_w('Close') - 16, 0)
        if cimgui.SmallButton('Close##chars') then app.showChars = false end
        if #L.order == 0 then
            cimgui.TextDisabled('None yet: a game with a GoomSwap job file loaded connects by itself.')
        elseif cimgui.BeginTable('##chars_t', 5, bit.bor(cimgui.ImGuiTableFlags_RowBg,
            cimgui.ImGuiTableFlags_BordersInnerH, cimgui.ImGuiTableFlags_SizingStretchProp),
            cimgui.ImVec2_Float(0, 0), 0) then
            for _, t in ipairs({ { 'Character', 1.2 }, { 'Game', 1.6 }, { 'Job file', 1.6 }, { 'Needs', 1.4 },
                { '', 1.5 } }) do
                cimgui.TableSetupColumn(t[1], cimgui.ImGuiTableColumnFlags_WidthStretch, t[2], 0)
            end
            cimgui.TableHeadersRow()
            local dl = cimgui.GetWindowDrawList()
            local list = {}
            for _, key in ipairs(L.order) do list[#list + 1] = L.chars[key] end -- (a Forget below changes L.order)
            for i, c in ipairs(list) do
                local job = job_of(c)
                cimgui.TableNextRow(0, 0)
                cimgui.TableNextColumn()
                local p = cimgui.GetCursorScreenPos()
                local lineH = cimgui.GetTextLineHeight()
                dl:AddCircleFilled(cimgui.ImVec2_Float(p.x + 5, p.y + lineH / 2), 4,
                    u32(quiet(c) and P.warn or (c.online and P.ok or P.dim)), 12)
                cimgui.SetCursorPosX(cimgui.GetCursorPosX() + 14)
                cimgui.TextUnformatted(name_of(c))
                if job ~= nil then
                    cimgui.SameLine()
                    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(JOB_COL[job] or P.dim))
                    cimgui.TextUnformatted(job)
                    cimgui.PopStyleColor(1)
                end
                cimgui.TableNextColumn()
                local game = quiet(c) and ('connected, quiet ' .. heard(c) .. ' s')
                    or (c.online and 'connected' or ('offline, data from ' .. when(c.savedAt)))
                cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(quiet(c) and P.warn or (c.online and P.ok or P.dim)))
                cimgui.TextUnformatted(game)
                cimgui.PopStyleColor(1)
                cimgui.TableNextColumn()
                cimgui.TextUnformatted(string.match(tostring((c.world.hello or {}).profile), '[^\\/]+$') or '?')
                cimgui.TableNextColumn()
                local needs = {}
                if (c == app.active) and (changes() > 0) then needs[#needs + 1] = changes() .. ' unsaved' end
                if c.online and c.stale then needs[#needs + 1] = 'reload in game' end
                if c.reopen ~= nil then needs[#needs + 1] = 'its game reloading' end
                cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4((#needs > 0) and P.warn or P.dim))
                cimgui.TextUnformatted((#needs > 0) and table.concat(needs, ', ') or '-')
                cimgui.PopStyleColor(1)
                cimgui.TableNextColumn()
                if c == app.active then
                    cimgui.TextDisabled('open')
                elseif cimgui.SmallButton('Open##chopen' .. i) then
                    switch_to(c)
                    if app.active == c then app.showChars = false end
                end
                if c.online and c.stale then
                    cimgui.SameLine()
                    if cimgui.SmallButton('Reload in game##chrl' .. i) and c.Send({ t = 'cmd', text = '/lac reload' }) then
                        c.stale, c.reloading = false, true
                        E.Note(name_of(c) .. ': reloading its job file...', false)
                    end
                end
                if not c.online then
                    cimgui.SameLine()
                    if cimgui.SmallButton('Forget##chfg' .. i) then forget(c) end
                end
            end
            cimgui.EndTable()
        end
        cimgui.Spacing()
        cimgui.TextDisabled('Drop a GearSwap job file on this window: it goes to the open character\'s folder and'
            .. ' /gcimport runs in its game.')
    end
    cimgui.End()
    cimgui.PopStyleColor(3)
    cimgui.PopStyleVar(2)
end

-- A GearSwap job file dropped on the window: checked, then the app asks where its draft opens (here or in the
-- game's set editor); then it goes into the open character's folder as <Name>_<JOB>.lua (as /gcimport's steps say)
-- and /gcimport runs in its game ('@app': the draft comes back here).
local function import_dropped(path)
    local c = app.active
    if c == nil then E.Note('Open a character first, then drop its GearSwap file here.', true) return end
    if not c.online then E.Note(name_of(c) .. ' is offline: /gcimport needs its game running.', true) return end
    local base = string.match(tostring(path), '[^\\/]+$') or tostring(path)
    if not string.match(string.lower(base), '%.lua$') then E.Note(base .. ': not a .lua file.', true) return end
    local f = io.open(path, 'rb')
    if f == nil then E.Note('Cannot read ' .. base .. '.', true) return end
    local text = f:read('*a') or ''
    f:close()
    if string.find(text, 'get_sets', 1, true) == nil then
        E.Note(base .. ' is not a GearSwap job file (it has no get_sets).', true)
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
    app.importAsk = { c = c, base = base, text = text, job = job }
end

local function import_go(ask, here)
    local c = ask.c
    if not c.online then E.Note(name_of(c) .. ' is offline: /gcimport needs its game running.', true) return end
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
    if c.Send({ t = 'cmd', text = '/lac fwd gcimport ' .. (here and '@app ' or '') .. name .. ' ' .. ask.job }) then
        E.Note(name .. ' is in ' .. name_of(c) .. '\'s folder; /gcimport runs in its game: its draft opens '
            .. (here and 'here.' or 'in the game\'s set editor.'), false)
    end
end

-- where the dropped file's draft opens: a small card over the editor
local function draw_import_ask()
    local ask = app.importAsk
    if ask == nil then return end
    local P = pal()
    local x, y, w, h = imgui.FillRect()
    cimgui.SetNextWindowPos(cimgui.ImVec2_Float(x + w / 2, y + h / 3), cimgui.ImGuiCond_Always, cimgui.ImVec2_Float(0.5, 0.5))
    cimgui.SetNextWindowSize(cimgui.ImVec2_Float(math.min(520, w - 40), 0), cimgui.ImGuiCond_Always)
    cimgui.PushStyleVar_Vec2(cimgui.ImGuiStyleVar_WindowPadding, cimgui.ImVec2_Float(20, 16))
    cimgui.PushStyleVar_Float(cimgui.ImGuiStyleVar_WindowRounding, 10)
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_WindowBg, v4(P.panel))
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Border, v4(P.sel))
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(P.text))
    if cimgui.Begin('##importask', nil, flags(cimgui.ImGuiWindowFlags_NoDecoration, cimgui.ImGuiWindowFlags_NoMove,
        cimgui.ImGuiWindowFlags_NoNav)) then
        cimgui.PushTextWrapPos(0)
        cimgui.TextUnformatted('Import ' .. ask.base .. ' as ' .. name_of(ask.c) .. '\'s ' .. ask.job .. ' draft.')
        cimgui.TextDisabled('Where should the draft open? Either way Save makes it the job\'s file (the old one kept'
            .. ' as a backup).')
        cimgui.PopTextWrapPos()
        cimgui.Spacing()
        cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Button, v4(P.save))
        if cimgui.Button('In the app##imp_app', cimgui.ImVec2_Float(0, 0)) then app.importAsk = nil; import_go(ask, true) end
        cimgui.PopStyleColor(1)
        cimgui.SameLine()
        if cimgui.Button('In game##imp_game', cimgui.ImVec2_Float(0, 0)) then app.importAsk = nil; import_go(ask, false) end
        cimgui.SameLine()
        if cimgui.Button('Cancel##imp_no', cimgui.ImVec2_Float(0, 0)) then app.importAsk = nil end
    end
    cimgui.End()
    cimgui.PopStyleColor(3)
    cimgui.PopStyleVar(2)
end

-- == Profiles: job files shared through one cloud folder (companion\src\profiles.lua) ==
prof = { list = nil, filter = nil, folderBox = { '' }, title = { '' }, by = { '' }, note = { '' },
    candidates = nil, preview = nil }
local function others_of(c) -- your other characters' names (left out of what you share)
    local out = {}
    for _, key in ipairs(L.order) do
        local o = L.chars[key]
        if (o ~= nil) and (o ~= c) then out[#out + 1] = name_of(o) end
    end
    return out
end
local function prof_refresh()
    local folder = profiles.Folder()
    prof.list = (folder ~= nil) and profiles.List(folder) or {}
end
local function examples_dir() return (E.Root ~= nil) and (E.Root .. 'examples/') or nil end
local function prof_use(folder) -- this folder from now: made, and started with GoomSwap's examples when empty
    local ok, why = profiles.Make(folder)
    if not ok then E.Note('Profiles: ' .. tostring(why), true) return end
    profiles.SetFolder(folder)
    prof_refresh()
    if (#prof.list == 0) and (examples_dir() ~= nil) then
        local n = profiles.Seed(folder, examples_dir())
        prof_refresh()
        if n > 0 then E.Note('Profiles: started with GoomSwap\'s ' .. n .. ' examples.', false) end
    end
end
local function open_profile(pf) -- as a draft of the open character: Save makes it its <JOB>.lua
    local c = app.active
    if c == nil then E.Note('Open a character first: a profile opens as its draft.', true) return end
    local text = profiles.Read(pf.path)
    if text == nil then E.Note('Cannot read ' .. pf.file .. ' (still syncing?).', true) return end
    local _, body = profiles.Parse(text)
    local d, why = draft_spec(c, pf.job, nil, true)
    if d == nil then E.Note(why, true) return end
    local dir = char_dir(c)
    if not fs.exists(dir) then fs.create_directory(dir) end
    d.src = dir .. pf.job .. '.proposed.lua'
    local f = io.open((string.gsub(d.src, '\\', '/')), 'wb')
    if f == nil then E.Note('Cannot write ' .. d.src, true) return end
    f:write(body)
    f:close()
    if open_draft(c, d, 'open it') then
        app.showProfiles = false
        E.Note(pf.title .. (pf.by ~= '' and (' by ' .. pf.by) or '') .. ': a draft now. To fill shows what you lack;'
            .. ' Save makes it your ' .. pf.job .. '.lua (the old one kept as a backup).', false)
    end
end
local function share_profile(c)
    local folder = profiles.Folder()
    local path, job = (c.world.hello or {}).profile, job_of(c)
    local text = (path ~= nil) and profiles.Read(path) or nil
    if (text == nil) or (job == nil) then E.Note('Profiles: cannot read ' .. name_of(c) .. '\'s job file.', true) return end
    text = profiles.Anonymize(text, name_of(c), others_of(c)) -- (names never leave: yours, your boxes', HUDOwners...)
    profiles.SetBy(prof.by[1])
    local out, why = profiles.Share(folder, { title = prof.title[1], by = prof.by[1], job = job,
        shared = os.date('%Y-%m-%d'), note = prof.note[1] }, text)
    if out == nil then E.Note('Profiles: ' .. tostring(why), true) return end
    prof_refresh()
    E.Note('Shared: ' .. (string.match(out, '[^\\/]+$') or out) .. ((changes() > 0) and ' (as saved: not your'
        .. ' unsaved edits)' or ''), false)
end

local function draw_profiles()
    if not app.showProfiles then return end
    local P = pal()
    local x, y, w = imgui.FillRect()
    cimgui.SetNextWindowPos(cimgui.ImVec2_Float(x + w / 2, y + 30), cimgui.ImGuiCond_Always, cimgui.ImVec2_Float(0.5, 0))
    cimgui.SetNextWindowSize(cimgui.ImVec2_Float(math.min(900, w - 40), 0), cimgui.ImGuiCond_Always)
    cimgui.PushStyleVar_Vec2(cimgui.ImGuiStyleVar_WindowPadding, cimgui.ImVec2_Float(18, 14))
    cimgui.PushStyleVar_Float(cimgui.ImGuiStyleVar_WindowRounding, 10)
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_WindowBg, v4(P.panel))
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Border, v4(P.edge))
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(P.text))
    if cimgui.Begin('##profiles', nil, flags(cimgui.ImGuiWindowFlags_NoDecoration, cimgui.ImGuiWindowFlags_NoMove,
        cimgui.ImGuiWindowFlags_NoNav)) then
        cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(P.sel))
        cimgui.TextUnformatted('Profiles')
        cimgui.PopStyleColor(1)
        cimgui.SameLine(cimgui.GetWindowWidth() - 18 - text_w('Close') - 16, 0)
        if cimgui.SmallButton('Close##prof') then app.showProfiles = false end
        cimgui.PushTextWrapPos(0)
        local folder = profiles.Folder()
        if folder == nil then
            cimgui.TextDisabled('Job files you and your friends share: one folder each of you syncs with a cloud app.'
                .. ' Pick yours; a new one starts with GoomSwap\'s examples.')
            prof.candidates = prof.candidates or profiles.Candidates()
            for i, cand in ipairs(prof.candidates) do
                if cimgui.SmallButton('Use ' .. cand.label .. ': ' .. cand.folder .. '##profc' .. i) then
                    prof_use(cand.folder)
                end
                if i == 1 then
                    cimgui.SameLine()
                    cimgui.TextDisabled((cand.label == 'OneDrive') and '(best: OneDrive comes with Windows)' or '(found)')
                end
            end
            if #prof.candidates == 0 then
                cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(P.warn))
                cimgui.TextUnformatted('No OneDrive, Dropbox or Google Drive folder found on this PC. OneDrive comes'
                    .. ' with Windows (sign in to it), or type any folder below.')
                cimgui.PopStyleColor(1)
            end
            cimgui.TextDisabled('Or any folder:')
            cimgui.SameLine()
            imgui.PushItemWidth(math.max(120, cimgui.GetContentRegionAvail().x - text_w('Use') - 30))
            imgui.InputTextWithHint('##prof_folder', 'D:\\Dropbox\\GoomSwap Profiles', prof.folderBox, 260)
            imgui.PopItemWidth()
            cimgui.SameLine()
            if cimgui.SmallButton('Use##prof_any') and (prof.folderBox[1] ~= '') then prof_use(prof.folderBox[1]) end
        else
            if prof.list == nil then prof_refresh() end
            cimgui.TextDisabled('Folder: ' .. folder)
            cimgui.SameLine()
            if cimgui.SmallButton('Open folder##prof') then
                pcall(love.system.openURL, 'file:///' .. (string.gsub(folder, '\\', '/')))
            end
            cimgui.SameLine()
            if cimgui.SmallButton('Refresh##prof') then prof_refresh() end
            cimgui.SameLine()
            if cimgui.SmallButton('Change##prof') then
                profiles.SetFolder('')
                prof.list, prof.candidates = nil, nil
            end
            -- which job: the open character's at first; All, or a job that has profiles
            local have, a = {}, app.active
            for _, pf in ipairs(prof.list) do have[pf.job] = true end
            if prof.filter == nil then prof.filter = ((a ~= nil) and have[job_of(a) or '']) and job_of(a) or 'All' end
            for i, j in ipairs({ 'All', unpack(profiles.JOBS) }) do
                if (j == 'All') or have[j] then
                    if i > 1 then cimgui.SameLine() end
                    local on = (prof.filter == j)
                    if on then cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Button, v4(P.save)) end
                    if cimgui.SmallButton(j .. '##pfj') then prof.filter = j end
                    if on then cimgui.PopStyleColor(1) end
                end
            end
            local shown = 0
            if (#prof.list > 0) and cimgui.BeginTable('##prof_t', 5, bit.bor(cimgui.ImGuiTableFlags_RowBg,
                cimgui.ImGuiTableFlags_BordersInnerH, cimgui.ImGuiTableFlags_SizingStretchProp),
                cimgui.ImVec2_Float(0, 0), 0) then
                for _, t in ipairs({ { 'Job', 0.5 }, { 'Profile', 2.4 }, { 'By', 1.0 }, { 'Shared', 0.9 }, { '', 1.1 } }) do
                    cimgui.TableSetupColumn(t[1], cimgui.ImGuiTableColumnFlags_WidthStretch, t[2], 0)
                end
                cimgui.TableHeadersRow()
                for i, pf in ipairs(prof.list) do
                    if (prof.filter == 'All') or (prof.filter == pf.job) then
                        shown = shown + 1
                        cimgui.TableNextRow(0, 0)
                        cimgui.TableNextColumn()
                        cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(JOB_COL[pf.job] or P.dim))
                        cimgui.TextUnformatted(pf.job)
                        cimgui.PopStyleColor(1)
                        cimgui.TableNextColumn()
                        cimgui.TextUnformatted(pf.title)
                        if (pf.note ~= '') and cimgui.IsItemHovered(0) then cimgui.SetTooltip('%s', pf.note) end
                        cimgui.TableNextColumn()
                        cimgui.TextUnformatted((pf.by ~= '') and pf.by or '-')
                        cimgui.TableNextColumn()
                        cimgui.TextDisabled(pf.shared)
                        cimgui.TableNextColumn()
                        if cimgui.SmallButton('Open as draft##pfo' .. i) then open_profile(pf) end
                        if cimgui.IsItemHovered(0) then
                            cimgui.SetTooltip('%s', 'Opens in the editor as a draft for ' .. ((a ~= nil) and name_of(a)
                                or 'the open character') .. ': To fill shows the gear you lack; Save makes it your '
                                .. pf.job .. '.lua (the old one kept as a backup).')
                        end
                    end
                end
                cimgui.EndTable()
            end
            if #prof.list == 0 then
                cimgui.TextDisabled('Nothing here yet.')
                if examples_dir() ~= nil then
                    cimgui.SameLine()
                    if cimgui.SmallButton('Start it with GoomSwap\'s examples##prof_seed') then
                        local n = profiles.Seed(folder, examples_dir())
                        prof_refresh()
                        E.Note('Profiles: ' .. n .. ' examples added.', false)
                    end
                end
            end
            -- share yours: the open character's loaded job file, as it is saved
            cimgui.Spacing()
            cimgui.Separator()
            cimgui.Spacing()
            local job = (a ~= nil) and job_of(a) or nil
            if (a == nil) or (job == nil) then
                cimgui.TextDisabled('Open a character to share its job file.')
            else
                local file = string.match(tostring((a.world.hello or {}).profile), '[^\\/]+$') or '?'
                cimgui.TextUnformatted('Share ' .. name_of(a) .. '\'s ' .. file .. ' (' .. job .. '):')
                if prof.title[1] == '' then prof.title[1] = job .. ' sets' end
                if (prof.by[1] == '') and (prof.byLoaded == nil) then prof.by[1], prof.byLoaded = profiles.By(), true end
                imgui.PushItemWidth(220)
                imgui.InputTextWithHint('##prof_title', 'Title: Tank sets', prof.title, 64)
                cimgui.SameLine()
                imgui.PushItemWidth(140)
                imgui.InputTextWithHint('##prof_by', 'By: a nickname', prof.by, 32)
                imgui.PopItemWidth()
                imgui.PopItemWidth()
                imgui.PushItemWidth(-1)
                imgui.InputTextWithHint('##prof_note', 'Note (optional): what it is for, what it needs', prof.note, 160)
                imgui.PopItemWidth()
                -- the names it will leave out (looked at again every 2 s)
                local pv, now = prof.preview, love.timer.getTime()
                if (pv == nil) or (pv.c ~= a) or (now - pv.at > 2) then
                    local text = profiles.Read((a.world.hello or {}).profile or '') or ''
                    local _, names = profiles.Anonymize(text, name_of(a), others_of(a))
                    local words = {}
                    for _, e in ipairs(names) do words[#words + 1] = e.name .. ' as ' .. e.as .. ' (' .. e.n .. ')' end
                    pv = { c = a, at = now, text = (#words > 0) and ('Names left out: ' .. table.concat(words, ', ')
                        .. '.') or 'No character names in it.' }
                    prof.preview = pv
                end
                cimgui.TextDisabled(pv.text)
                if cimgui.IsItemHovered(0) then
                    cimgui.SetTooltip('%s', 'Yours, your other characters\' and any in its HUDOwners or MyBoxes settings:'
                        .. ' in comments, in a setting or string that is just a name, in a chat command (/ms sendto ...).'
                        .. ' Gear, spells and code stay as they are.')
                end
                cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Button, v4(P.save))
                if cimgui.SmallButton('Share##prof_share') then share_profile(a) end
                cimgui.PopStyleColor(1)
                if changes() > 0 then
                    cimgui.SameLine()
                    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(P.warn))
                    cimgui.TextUnformatted('Shares the file as saved: Save first for your edits.')
                    cimgui.PopStyleColor(1)
                end
            end
            cimgui.Spacing()
            cimgui.TextDisabled('Friends: share this folder from your cloud app (its Share); once it syncs on their PC,'
                .. ' they pick it here too.')
        end
        cimgui.PopTextWrapPos()
    end
    cimgui.End()
    cimgui.PopStyleColor(3)
    cimgui.PopStyleVar(2)
end

-- the notes on screen, newest at the bottom right, each fading out at its end
local function draw_notes()
    local t = love.timer.getTime()
    for i = #notes.shown, 1, -1 do
        if notes.shown[i].till <= t then table.remove(notes.shown, i) end
    end
    if #notes.shown == 0 then return end
    local P, w, h = pal(), love.graphics.getDimensions()
    local y = h - 14
    for i, n in ipairs(notes.shown) do
        local alpha = math.max(0, math.min(1, (n.till - t) / NOTE_FADE, (t - n.born) / 0.15))
        cimgui.PushStyleVar_Float(cimgui.ImGuiStyleVar_Alpha, alpha)
        cimgui.PushStyleVar_Vec2(cimgui.ImGuiStyleVar_WindowPadding, cimgui.ImVec2_Float(14, 9))
        cimgui.PushStyleVar_Float(cimgui.ImGuiStyleVar_WindowRounding, 8)
        cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_WindowBg, v4(n.bad and P.badBg or P.panel))
        cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Border, v4(n.bad and P.bad or P.edge))
        cimgui.SetNextWindowPos(cimgui.ImVec2_Float(w - 14, y), cimgui.ImGuiCond_Always, cimgui.ImVec2_Float(1, 1))
        if cimgui.Begin('##gcapp_note' .. i, nil, flags(cimgui.ImGuiWindowFlags_NoDecoration,
            cimgui.ImGuiWindowFlags_AlwaysAutoResize, cimgui.ImGuiWindowFlags_NoFocusOnAppearing,
            cimgui.ImGuiWindowFlags_NoNav, cimgui.ImGuiWindowFlags_NoMove)) then
            cimgui.PushTextWrapPos(cimgui.GetCursorPosX() + 380)
            cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(n.bad and P.bad or P.text))
            cimgui.TextUnformatted(n.text)
            cimgui.PopStyleColor(1)
            cimgui.PopTextWrapPos()
            if cimgui.IsWindowHovered(0) then
                n.till = math.max(n.till, t + NOTE_FADE + 0.4) -- being read: it waits
                if cimgui.IsMouseClicked(0, false) then n.till = t end -- a click: away
            end
            y = y - cimgui.GetWindowHeight() - 8
        end
        cimgui.End()
        cimgui.PopStyleColor(2)
        cimgui.PopStyleVar(3)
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
-- Fonts: Windows' own; the face and size picked in the Editor menu (GcAppMenu), kept in font.txt. A face loads
-- once (its bytes kept: Dear ImGui reads them as long as it runs); the size is Dear ImGui's base size (1.92).
local FONTS = { { 'Segoe UI', 'C:/Windows/Fonts/segoeui.ttf' }, { 'Bahnschrift', 'C:/Windows/Fonts/bahnschrift.ttf' },
    { 'Calibri', 'C:/Windows/Fonts/calibri.ttf' }, { 'Verdana', 'C:/Windows/Fonts/verdana.ttf' },
    { 'Tahoma', 'C:/Windows/Fonts/tahoma.ttf' }, { 'Consolas', 'C:/Windows/Fonts/consola.ttf' },
    { 'DejaVu Sans', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf' } } -- (the last: Linux tests)
local fontBytes, fontLoaded = {}, {}
fontNow = { face = nil, size = 17, want = nil, wantSize = nil } -- (declared at the top)
local function font_there(path)
    if fontBytes[path] ~= nil then return true end
    local f = io.open(path, 'rb')
    if f == nil then return false end
    fontBytes[path] = f:read('*a')
    f:close()
    return true
end
local function font_apply(path, size) -- between frames
    if (path ~= nil) and font_there(path) then
        if fontLoaded[path] == nil then
            local config = cimgui.ImFontConfig()
            config.FontDataOwnedByAtlas = false
            local data = fontBytes[path]
            fontLoaded[path] = cimgui.GetIO().Fonts:AddFontFromMemoryTTF(ffi.cast('void*', data), #data, size, config)
        end
        if fontLoaded[path] ~= nil then
            cimgui.GetIO().FontDefault = fontLoaded[path]
            fontNow.face = path
        end
    end
    fontNow.size = math.max(13, math.min(22, size))
    cimgui.GetStyle().FontSizeBase = fontNow.size
    love.filesystem.write('font.txt', tostring(fontNow.face) .. '\n' .. fontNow.size)
end
GcAppMenu = function(palette) -- the Editor menu's app lines: font and size
    imgui.Separator()
    imgui.TextColored(palette.dim, 'Font')
    for _, f in ipairs(FONTS) do
        if font_there(f[2]) then
            imgui.SameLine()
            local on = (fontNow.face == f[2])
            if on then imgui.PushStyleColor(ImGuiCol_Button, palette.selBg) end
            if imgui.SmallButton(f[1] .. '##appfont_' .. f[1]) then fontNow.want = f[2] end
            if on then imgui.PopStyleColor() end
        end
    end
    imgui.TextColored(palette.dim, 'Size')
    imgui.SameLine()
    if imgui.SmallButton('-##appfs') then fontNow.wantSize = fontNow.size - 1 end
    imgui.SameLine()
    imgui.Text(tostring(fontNow.size))
    imgui.SameLine()
    if imgui.SmallButton('+##appfs') then fontNow.wantSize = fontNow.size + 1 end
    imgui.TextColored(palette.dim, 'Keys: Ctrl+S save (its review first), Ctrl+F find a set, Ctrl+Tab the next character')
end
local focused = true
local inputAt = 0 -- when the mouse or keyboard last did something here (love.timer.getTime)
local IDLE_AFTER = 1.5 -- s without input: drawn about 20 times a second, as behind the game
local function input() inputAt = love.timer.getTime() end

-- where and how big the window was left (the app's save folder), restored at start
local function save_window()
    local x, y, d = love.window.getPosition()
    local w, h = love.graphics.getDimensions()
    love.filesystem.write('window.txt', string.format('%d %d %d %d %d', x, y, w, h, d or 1))
end
local function load_window()
    local t = love.filesystem.read('window.txt')
    local x, y, w, h, d = string.match(t or '', '^(%-?%d+) (%-?%d+) (%d+) (%d+) (%d+)')
    if x == nil then return end
    love.window.updateMode(tonumber(w), tonumber(h), { display = tonumber(d) })
    love.window.setPosition(tonumber(x), tonumber(y), tonumber(d))
end

function love.load(args)
    pcall(function() love.window.setIcon(love.image.newImageData('goomy.png')) end)
    pcall(load_window)
    cimgui.love.Init()
    textures.Init(cimgui)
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
        rects = { settings = { 0.08, 0.1, 0.84, 0.84 } }, -- GoomSwap settings opens big enough to read
        Comfortable = { spacing = { 6, 5 }, padding = { 8, 4 }, cardHeight = 116, card = 172, icon = 32,
            rowIcon = 20, names = true, windowRounding = 8, childRounding = 8, frameRounding = 6, scrollbarSize = 10,
            scrollbarRounding = 6 } }
    imgui.FillTitle = 'GoomSwap set editor' -- the editor's window fills the app's, under the strip
    imgui.FillRect = function()
        local w, h = love.graphics.getDimensions()
        local top = top_h()
        return 0, top, w, h - top
    end
    local saved = love.filesystem.read('font.txt') or ''
    local face, size = string.match(saved, '^([^\n]*)\n(%d+)')
    face = ((face ~= nil) and font_there(face)) and face or nil
    for _, f in ipairs(FONTS) do -- else the first there (Segoe UI on Windows)
        if (face == nil) and font_there(f[2]) then face = f[2] end
    end
    font_apply(face, tonumber(size) or 17)
    for i, a in ipairs(args or {}) do
        if a == '--world' and args[i + 1] then
            load_test(args[i + 1])
            return
        end
    end
    if love.filesystem.read('pin.txt') == 'on' then pin(true) end
    if not L.Start() then
        E.Note('Port ' .. L.PORT .. ' is taken (' .. tostring(L.err) .. '): is GoomSwap.exe already open?', true)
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

function love.update(dt)
    -- behind the game, or left alone in front: about 20 frames a second is plenty (input wakes it at once)
    if (not focused) or (love.timer.getTime() - inputAt > IDLE_AFTER) then love.timer.sleep(0.04) end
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
            if c.online and (c.dbChecked == false) and (app.db ~= nil) and (app.dbLoad == nil) then
                c.dbChecked = true
                if not app.dbFresh and not app.dbAsked and db_misses(c) and c.Send({ t = 'resources', fresh = true }) then
                    app.dbFresh, app.dbAsked = true, true
                    E.Note('Items newer than the item data: the game makes it again (a few seconds).', false)
                end
            end
        end
        save_changed(false)
    end
    local title = ((changes() > 0) and '* ' or '') .. (app.title or 'GoomSwap')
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

function love.draw()
    local bg = pal().bg
    love.graphics.clear(bg[1], bg[2], bg[3], 1)
    draw_strip()
    draw_banner()
    local ok, err = pcall(E.Fire, 'd3d_present')
    if not ok and (err ~= app.lastErr) then
        app.lastErr = err
        E.Note('Render: ' .. tostring(err), true)
    end
    draw_welcome()
    draw_chars()
    draw_profiles()
    draw_import_ask()
    draw_notes()
    keep_min_size()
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
    if (key == 'escape') and (app.importAsk ~= nil) then app.importAsk = nil; return end
    if (key == 'escape') and app.showChars then app.showChars = false; return end
    if (key == 'escape') and app.showProfiles then app.showProfiles = false; return end
    cimgui.love.KeyPressed(key)
end
love.keyreleased = function(key) input(); cimgui.love.KeyReleased(key) end
love.textinput = function(t) input(); cimgui.love.TextInput(t) end
love.resize = function() input() end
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
