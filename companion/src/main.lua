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

local STRIP = 34 -- the character strip's height; the editor fills the rest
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
    text = { 0.902, 0.910, 0.925, 1 }, dim = { 0.604, 0.639, 0.698, 1 }, bad = { 0.937, 0.490, 0.490, 1 } }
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

function E.Note(text, bad)
    app.status, app.bad = tostring(text), bad == true
    print((bad and 'ERR: ' or '') .. tostring(text))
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

-- GoomSwap's own gcedit.Open on its job file, as /gcedit does
local function open_editor(c, setName, slot)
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
    local ok, err = pcall(app.editor.Open, c.eng, setName, slot)
    if not ok then
        E.Note('The editor did not open: ' .. tostring(err), true)
        return
    end
    app.openFor, c.openPath = c.key, gProfile.FilePath
    love.window.setTitle('GoomSwap: ' .. name_of(c) .. ' ' .. (string.match(tostring(gProfile.FilePath), '[^\\/]+$') or ''))
    app.status, app.bad = name_of(c) .. ': ' .. (string.match(tostring(gProfile.FilePath), '[^\\/]+$') or '?')
        .. (c.online and '' or ('  (offline: game data from ' .. when(c.savedAt) .. ')')), false
end

-- Save asked the game to reload: open again where it was, once the game is back (offline: now, from the file)
function E.OnReload(setName, slot)
    local c = app.active
    if c == nil then return end
    c.reopen, c.reopenAt = { set = setName, slot = slot }, love.timer.getTime()
    if not c.online then
        c.wantOpen = true
        c.savedOffline = true
    end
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

-- the strip: a button per character (green: connected), and the last word
local function draw_strip()
    local w = love.graphics.getWidth()
    cimgui.SetNextWindowPos(cimgui.ImVec2_Float(0, 0))
    cimgui.SetNextWindowSize(cimgui.ImVec2_Float(w, STRIP))
    -- rounded, roomier buttons, as the editor's
    cimgui.PushStyleVar_Vec2(cimgui.ImGuiStyleVar_WindowPadding, cimgui.ImVec2_Float(8, 7))
    cimgui.PushStyleVar_Vec2(cimgui.ImGuiStyleVar_FramePadding, cimgui.ImVec2_Float(8, 3))
    cimgui.PushStyleVar_Vec2(cimgui.ImGuiStyleVar_ItemSpacing, cimgui.ImVec2_Float(6, 4))
    cimgui.PushStyleVar_Float(cimgui.ImGuiStyleVar_FrameRounding, 6)
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_WindowBg, v4(pal().bg)) -- the theme's, as the editor's
    cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(pal().text))
    cimgui.Begin('##strip', nil, bit.bor(cimgui.ImGuiWindowFlags_NoTitleBar, cimgui.ImGuiWindowFlags_NoResize,
        cimgui.ImGuiWindowFlags_NoMove, cimgui.ImGuiWindowFlags_NoScrollbar, cimgui.ImGuiWindowFlags_NoSavedSettings))
    for i, key in ipairs(L.order) do
        local c = L.chars[key]
        if i > 1 then cimgui.SameLine() end
        local on = (app.active == c)
        local P = pal() -- the theme's: selected, connected, not connected
        local col = c.online and (on and P.save or P.okBg) or P.btn
        cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Button, v4(col))
        local job = job_of(c)
        if cimgui.SmallButton(name_of(c) .. (job and (' ' .. job) or '') .. '##ch' .. i) and not on then
            if app.editor and app.editor.IsOpen() and app.editor.Dirty() then
                E.Note('Save or undo your edits first, then switch character.', true)
            elseif L.Ready(c) and (app.db ~= nil) then
                open_editor(c)
            else
                E.Note(name_of(c) .. ': still reading its game.', false)
            end
        end
        cimgui.PopStyleColor(1)
        if cimgui.BeginPopupContextItem('##chmenu' .. i, 1) then -- right-click: forget a character not connected
            if c.online then
                cimgui.TextDisabled('Connected: its game is on.')
            elseif cimgui.Selectable_Bool('Forget ' .. name_of(c), false, 0, cimgui.ImVec2_Float(0, 0)) then
                if app.openFor == c.key then
                    if app.editor ~= nil then app.editor.Close() end
                    app.openFor, app.active = nil, nil
                    love.window.setTitle('GoomSwap')
                end
                L.Forget(c)
                E.Note(name_of(c) .. ' forgotten (its game connecting brings it back).', false)
            end
            cimgui.EndPopup()
        end
        if cimgui.IsItemHovered(0) then
            cimgui.SetTooltip(c.online and 'Connected to its game.'
                or ('Offline: its game data from ' .. when(c.savedAt) .. '. Edit and save; the game uses it at its'
                    .. ' next /lac reload.'))
        end
    end
    local a = app.active
    if (a ~= nil) and a.online and a.stale then
        cimgui.SameLine(0, 12)
        cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Button, cimgui.ImVec4_Float(0.62, 0.42, 0.10, 1))
        if cimgui.SmallButton('Reload in game##stale') and a.Send({ t = 'cmd', text = '/lac reload' }) then
            a.stale, a.reloading = false, true
            E.Note(name_of(a) .. ': reloading its job file...', false)
        end
        cimgui.PopStyleColor(1)
        if cimgui.IsItemHovered(0) then
            cimgui.SetTooltip('Its files changed since the game loaded them (saved here while it was away, or by hand).'
                .. ' Reload so the game uses them.')
        end
    end
    if #L.order > 0 then cimgui.SameLine(0, 16) end
    local text = app.dbState or app.status
    if app.bad then cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(pal().bad)) end
    if not app.bad then cimgui.PushStyleColor_Vec4(cimgui.ImGuiCol_Text, v4(pal().dim)) end
    cimgui.TextUnformatted(text) -- (a note in grey; a problem in red)
    cimgui.PopStyleColor(1)
    cimgui.End()
    cimgui.PopStyleColor(2)
    cimgui.PopStyleVar(4)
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
local sdl, minW, minH = nil, 0, 0
local function sdl_lib()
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
    w, h = math.max(900, math.floor(w)), math.max(500, math.floor(h) + STRIP)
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
local fontNow = { face = nil, size = 17, want = nil, wantSize = nil }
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
        return 0, STRIP, w, h - STRIP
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
    local ok, err = pcall(E.Fire, 'd3d_present')
    if not ok and (err ~= app.lastErr) then
        app.lastErr = err
        E.Note('Render: ' .. tostring(err), true)
    end
    keep_min_size()
    cimgui.Render()
    cimgui.love.RenderDrawLists()
    textures.Flush()
end

love.mousemoved = function(x, y) input(); cimgui.love.MouseMoved(x, y) end
love.mousepressed = function(_, _, button) input(); cimgui.love.MousePressed(button) end
love.mousereleased = function(_, _, button) input(); cimgui.love.MouseReleased(button) end
love.wheelmoved = function(x, y) input(); cimgui.love.WheelMoved(x, y) end
love.keypressed = function(key) input(); cimgui.love.KeyPressed(key) end
love.keyreleased = function(key) input(); cimgui.love.KeyReleased(key) end
love.textinput = function(t) input(); cimgui.love.TextInput(t) end
love.resize = function() input() end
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
