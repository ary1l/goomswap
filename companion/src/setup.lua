-- Setup: a game folder from nothing to working, a step at a time. The Ashita folder (dropped on the window, or its
-- path pasted); LuAshitacast and debuff there; MeebSwap's files (and MeebUI, if wanted) put in by the updater; the
-- startup script's /addon load lines (asked first, the script copied first); a job file for each character from
-- MeebSwap's examples (never over one that is there).
-- Ashita v4's layout (AshitaXI/Ashita-v4beta): addons\, config\, scripts\default.txt; config\boot\*.ini's
-- [ashita.boot] script = <name in scripts\>. LuAshitacast (ThornyFFXI) loads config\addons\luashitacast\
-- <Name>_<Id>\<JOB>.lua (its state.lua, AutoLoadProfile).
local ffi = require('ffi')
local S = {}

local C, fs, U, K -- cimgui, shim.fs, the updater, the app's helpers
local open = false
local folders = {} -- the Ashita folders added here: { root } (folders.txt)
local st = { root = nil, path = nil, script = nil, ask = false, job = {}, msg = nil, bad = false }

local function slash(p)
    p = string.gsub(tostring(p), '\\', '/')
    if string.sub(p, -1) ~= '/' then p = p .. '/' end
    return p
end
local function shown(p) return (string.gsub(p, '/', '\\')) end
local function read(path)
    local f = io.open(path, 'rb')
    if f == nil then return nil end
    local d = f:read('*a')
    f:close()
    return d
end
local function write(path, data)
    local f = io.open(path, 'wb')
    if f == nil then return false end
    f:write(data)
    f:close()
    return true
end
local function say(text, bad) st.msg, st.bad = text, bad == true; K.note(text, bad) end

local function save_folders() love.filesystem.write('folders.txt', table.concat(folders, '\n') .. '\n') end
function S.Folders() return folders end

-- an Ashita folder: one with addons\, config\ and scripts\ (the folder dropped, or one above it)
local function ashita_root(path)
    local p = slash(path)
    for _ = 1, 6 do
        if fs.exists(p .. 'addons') and fs.exists(p .. 'config') and fs.exists(p .. 'scripts') then return p end
        local up = string.match(p, '^(.*/)[^/]+/$')
        if (up == nil) or (up == p) then break end
        p = up
    end
    return nil
end

-- a folder given: kept when it is Ashita's; true when it was
function S.Add(path)
    local root = ashita_root(path)
    if root == nil then
        say('Not an Ashita folder (no addons, config and scripts folders in it or above it): ' .. tostring(path), true)
        return false
    end
    local known = false
    for _, f in ipairs(folders) do if string.lower(f) == string.lower(root) then known = true end end
    if not known then
        folders[#folders + 1] = root
        save_folders()
    end
    st.root, st.script, st.ask, st.msg = root, nil, false, nil
    open = true
    return true
end

function S.Init(cimgui, fsShim, updater, helpers)
    C, fs, U, K = cimgui, fsShim, updater, helpers
    for line in string.gmatch(love.filesystem.read('folders.txt') or '', '[^\n]+') do folders[#folders + 1] = line end
    st.path = ffi.new('char[512]')
end
function S.IsOpen() return open end
function S.Open()
    open = true
    if (U.latest.goomswap == nil) and (U.state == 'idle') then U.Check() end
end
function S.Close() open = false end

-- == the startup script ==
-- the scripts the boot configs start with (config\boot\*.ini: [ashita.boot] script = ...), then every scripts\*.txt
local function scripts(root)
    local used, out = {}, {}
    for _, ini in ipairs(fs.get_directory(root .. 'config/boot/', '%.ini$')) do
        local sect
        for line in string.gmatch((read(root .. 'config/boot/' .. ini) or '') .. '\n', '([^\r\n]*)\r?\n') do
            local s = string.match(line, '^%s*%[([^%]]+)%]')
            if s then sect = string.lower(s) end
            local v = string.match(line, '^%s*script%s*=%s*(.-)%s*$')
            if v and (v ~= '') and (sect == 'ashita.boot') then used[string.lower(v)] = ini end
        end
    end
    for _, name in ipairs(fs.get_directory(root .. 'scripts/', '%.txt$')) do
        out[#out + 1] = { name = name, by = used[string.lower(name)] }
    end
    table.sort(out, function(a, b)
        if (a.by ~= nil) ~= (b.by ~= nil) then return a.by ~= nil end
        if (a.name == 'default.txt') ~= (b.name == 'default.txt') then return a.name == 'default.txt' end
        return a.name < b.name
    end)
    return out
end

-- the /addon load lines a script lacks, of those this folder wants
local function wanted_addons(root)
    local list = { 'luashitacast', 'debuff' }
    if U.Wanted('goomui', root) or fs.exists(root .. 'addons/meebui/meebui.lua') then list[#list + 1] = 'meebui' end
    if U.SRC.decentwarp.present(root) then list[#list + 1] = 'decentwarp' end
    return list
end
-- (a line may load with arguments after the name; a script may /exec others in scripts\, followed 3 deep; a UTF-8
-- BOM, as Notepad saves one, is skipped. aryl 12-14: flagged though every load line was there; cause not confirmed)
local function missing_lines(text, list, root, depth, have)
    have = have or {}
    depth = depth or 0
    text = string.gsub(text or '', '^\239\187\191', '')
    for line in string.gmatch(text .. '\n', '([^\n]*)\n') do
        local l = string.lower(line)
        local a = string.match(l, '^%s*/addon%s+load%s+([%w_%-]+)')
        if a then have[a] = true end
        local x = string.match(l, '^%s*/exec%s+"?([^"\r]-)"?%s*$')
        if x and root and (depth < 3) then
            if not string.match(x, '%.txt$') then x = x .. '.txt' end
            missing_lines(read(root .. 'scripts/' .. x), list, root, depth + 1, have)
        end
    end
    local out = {}
    for _, a in ipairs(list) do if not have[a] then out[#out + 1] = '/addon load ' .. a end end
    return out
end
local function add_lines(root, name, lines)
    if #lines == 0 then return end
    local path = root .. 'scripts/' .. name
    local text = read(path)
    if text == nil then return say('Could not read scripts\\' .. name, true) end
    local backup = path .. '.meebswap-' .. os.date('%Y%m%d-%H%M%S')
    if not write(backup, text) then return say('Could not copy scripts\\' .. name .. ' first: nothing changed.', true) end
    local nl = string.find(text, '\r\n', 1, true) and '\r\n' or '\n'
    local add = ((text ~= '') and not string.find(text, '\n$') and nl or '') .. nl .. '# MeebSwap (added by MeebSuite.exe)' .. nl
        .. table.concat(lines, nl) .. nl
    -- MeebUI was goomui: with /addon load meebui added, the old /addon load goomui line is turned off (a comment)
    for _, l in ipairs(lines) do
        if l == '/addon load meebui' then
            text = string.gsub(text, '([^\n]*)', function(line)
                if string.match(string.lower(line), '^%s*/addon%s+load%s+goomui%s*\r?$') then
                    return '# (MeebUI now, below) ' .. line
                end
            end)
        end
    end
    if not write(path, text .. add) then return say('Could not write scripts\\' .. name, true) end
    say(string.format('scripts\\%s: %d line%s added (the old one: %s).', name, #lines, (#lines == 1) and '' or 's',
        string.match(backup, '[^/]+$')))
end

-- == characters: <Name>_<Id> folders under config\addons\* (LuAshitacast's, MeebUI's, any addon's settings) ==
local JOBS = { 'WAR', 'MNK', 'WHM', 'BLM', 'RDM', 'THF', 'PLD', 'DRK', 'BST', 'BRD', 'RNG', 'SAM', 'NIN', 'DRG', 'SMN',
    'BLU', 'COR', 'PUP', 'DNC', 'SCH', 'GEO', 'RUN' }
local charCache = { root = nil, at = -10, list = {} }
local function characters(root)
    local t = love.timer.getTime()
    if (charCache.root == root) and (t - charCache.at < 5) then return charCache.list end
    local seen, list = {}, {}
    for _, addon in ipairs(fs.get_dirs(root .. 'config/addons/')) do
        for _, d in ipairs(fs.get_dirs(root .. 'config/addons/' .. addon .. '/')) do
            if string.match(d, '^[%a]+_%d+$') and not seen[d] then
                seen[d] = true
                list[#list + 1] = d
            end
        end
    end
    table.sort(list)
    for i, d in ipairs(list) do
        local dir = root .. 'config/addons/luashitacast/' .. d .. '/'
        local has = {}
        for _, f in ipairs(fs.get_directory(dir, '%.lua$')) do has[string.upper(string.match(f, '^(.-)%.lua$'))] = true end
        list[i] = { folder = d, name = string.match(d, '^(%a+)_'), has = has }
    end
    charCache.root, charCache.at, charCache.list = root, t, list
    return list
end
local function add_job(root, folder, job)
    local from = root .. 'config/addons/luashitacast/examples/' .. job .. '.lua'
    local dir = root .. 'config/addons/luashitacast/' .. folder .. '/'
    local to = dir .. job .. '.lua'
    if fs.exists(to) then return say(folder .. ' already has ' .. job .. '.lua: left as it is.', true) end
    local data = read(from)
    if data == nil then return say('No examples\\' .. job .. '.lua yet: install MeebSwap first.', true) end
    if not fs.exists(dir) then fs.create_directory(dir) end
    if not write(to, data) then return say('Could not write ' .. shown(to), true) end
    charCache.at = -10
    say(folder .. ': ' .. job .. '.lua added. In game on ' .. job .. ': /lac load (or change job).')
end

-- == drawing ==
local function step(P, done, text, optional)
    local dl = C.GetWindowDrawList()
    local p = C.GetCursorScreenPos()
    local lh = C.GetTextLineHeight()
    local cx, cy = p.x + 9, p.y + lh / 2
    if done then
        dl:AddCircleFilled(C.ImVec2_Float(cx, cy), 8, K.u32(P.ok), 16)
        dl:AddLine(C.ImVec2_Float(cx - 4, cy), C.ImVec2_Float(cx - 1, cy + 3), K.u32(P.panel), 2)
        dl:AddLine(C.ImVec2_Float(cx - 1, cy + 3), C.ImVec2_Float(cx + 4, cy - 3), K.u32(P.panel), 2)
    else
        dl:AddCircle(C.ImVec2_Float(cx, cy), 8, K.u32(optional and P.dim or P.warn), 16, 1.5)
    end
    C.SetCursorPosX(C.GetCursorPosX() + 28)
    C.PushStyleColor_Vec4(C.ImGuiCol_Text, K.v4(done and P.dim or P.text))
    C.TextUnformatted(text)
    C.PopStyleColor(1)
end
local function detail(text)
    C.Indent(28)
    C.PushTextWrapPos(0)
    C.TextDisabled('%s', text)
    C.PopTextWrapPos()
    C.Unindent(28)
end
local function indent_buttons() C.SetCursorPosX(C.GetCursorPosX() + 28) end

local function draw_root(P, root)
    local lac = fs.exists(root .. 'addons/luashitacast/luashitacast.lua')
    local lacV = lac and U.SRC.lac.installed(root) or nil
    step(P, lac, 'LuAshitacast addon' .. (lacV and (' (' .. lacV .. ')') or ''))
    if not lac then
        detail('Not in addons\\luashitacast: Install now (below) puts Thorny\'s LuAshitacast ' .. U.SRC.lac.version
            .. ' in, unchanged (MIT; its LICENSE comes with it).')
    end
    local debuff = fs.exists(root .. 'addons/debuff/debuff.lua')
    step(P, debuff, 'debuff addon (comes with Ashita)')
    if not debuff then detail('Not in addons\\debuff: MeebSwap needs it to cancel Sneak, Stoneskin and the like.') end
    -- MeebSwap's files and MeebUI, by the updater
    local gs = U.SRC.goomswap.installed(root)
    local newest = U.latest.goomswap and U.latest.goomswap.version
    local gsOk = (gs ~= nil) and ((newest == nil) or not U.Newer(newest, gs))
    step(P, gsOk, 'MeebSwap files' .. (gs and (' (' .. gs .. ')') or ''))
    local gu = fs.exists(root .. 'addons/meebui/meebui.lua') and (U.SRC.goomui.installed(root) or '?') or nil
    local box = ffi.new('bool[1]', (gu ~= nil) or U.Wanted('goomui', root))
    C.SetCursorPosX(C.GetCursorPosX() + 28)
    if gu ~= nil then
        C.TextDisabled('%s', 'MeebUI ' .. gu .. ' is here too.')
    elseif C.Checkbox('Also MeebUI (hotbars, party lists; the app edits its bars)##su_gu', box) then
        U.Want('goomui', root, box[0])
    end
    -- MeebUI's icons: MeebUI's set put in by the update where it has none; a set of one's own is left alone
    local icons = ((gu ~= nil) or box[0]) and U.SRC.icons.installed(root) or nil
    if (gu ~= nil) or box[0] then
        step(P, icons ~= nil, 'MeebUI icons' .. (((icons ~= nil) and (icons ~= 'own')) and (' (set ' .. icons .. ')')
            or ((icons == 'own') and ' (your own)' or '')))
        if icons == nil then
            detail('None in config\\addons\\meebui\\icons: Install now puts MeebUI\'s icon set in (abilities,'
                .. ' spells, weapon skills). A set of your own there is left alone.')
        end
    end
    local busy = (U.state == 'downloading') or (U.state == 'installing')
    local pend = U.Pending()
    if busy then
        detail(((U.state == 'downloading') and 'Downloading' or 'Installing') .. '...')
    elseif pend ~= nil then
        local here = false
        for _, it in ipairs(pend) do
            for _, r in ipairs(it.roots) do if string.lower(r.root) == string.lower(root) then here = true end end
        end
        if here then
            detail('Puts in common\\ and examples\\ (config\\addons\\luashitacast)' .. ((not lac)
                and ', LuAshitacast (addons\\luashitacast)' or '') .. (((gu == nil) and box[0])
                and ' and MeebUI (addons\\meebui)' or '') .. ((((gu ~= nil) or box[0]) and (icons == nil))
                and ', MeebUI\'s icons' or '') .. ' from GitHub. Job files and settings are not touched.')
            indent_buttons()
            if K.button('Install now##su_inst', P.save) then U.Update() end
        end
    elseif newest == nil then
        indent_buttons()
        if K.button((U.state == 'checking') and 'Asking GitHub...##su_chk' or 'Find the newest release##su_chk', P.btn) then
            U.Check()
        end
        if U.err then detail(U.err) end
    end
    -- the startup script
    local list = scripts(root)
    if (st.script == nil) and (list[1] ~= nil) then st.script = list[1].name end
    local text = st.script and read(root .. 'scripts/' .. st.script) or nil
    local need = missing_lines(text, wanted_addons(root), root)
    step(P, (text ~= nil) and (#need == 0), 'Loaded at start (the startup script)')
    if (text ~= nil) and (#need > 0) then detail('scripts\\' .. st.script .. ' has no ' .. table.concat(need, ', ') .. '.') end
    if #list == 0 then
        detail('No scripts\\*.txt here: type the /addon load lines in game each time instead.')
    else
        indent_buttons()
        C.SetNextItemWidth(240)
        local cur = list[1]
        for _, s in ipairs(list) do if s.name == st.script then cur = s end end
        if C.BeginCombo('##su_script', 'scripts\\' .. cur.name, 0) then
            for i, s in ipairs(list) do
                local label = s.name .. (s.by and ('  (' .. s.by .. ' starts with it)') or '')
                if C.Selectable_Bool(label .. '##su_s' .. i, s.name == st.script, 0, C.ImVec2_Float(0, 0)) then
                    st.script, st.ask = s.name, false
                end
            end
            C.EndCombo()
        end
        K.tip('The script your boot config names (config\\boot\\*.ini: script = ...) runs when the game starts.')
        if (#need > 0) and not st.ask then
            C.SameLine()
            if K.button('Add ' .. #need .. ' line' .. ((#need == 1) and '' or 's') .. '##su_add', P.save) then st.ask = true end
        end
        if (#need > 0) and st.ask then
            detail('At the end of scripts\\' .. st.script .. ' (a copy of it is kept beside it first):')
            C.Indent(40)
            for _, l in ipairs(need) do C.TextUnformatted(l) end
            C.Unindent(40)
            indent_buttons()
            if K.button('Add them##su_yes', P.save) then
                add_lines(root, st.script, need)
                st.ask = false
            end
            C.SameLine()
            if K.button('Not now##su_no', P.btn) then st.ask = false end
        elseif #need == 0 then
            detail('Has ' .. table.concat(wanted_addons(root), ', ') .. '.')
        end
    end
    -- job files
    local chars = characters(root)
    local any = false
    for _, c in ipairs(chars) do for _ in pairs(c.has) do any = true end end
    step(P, any, 'A job file for each character')
    if #chars == 0 then
        detail('No character folder yet. Log in with LuAshitacast loaded and type /lac newlua once: the folder'
            .. ' appears here (this list looks again every few seconds).')
    end
    for i, c in ipairs(chars) do
        local jobs = {}
        for _, j in ipairs(JOBS) do if c.has[j] then jobs[#jobs + 1] = j end end
        indent_buttons()
        C.TextUnformatted(c.name)
        C.SameLine(0, 10)
        C.TextDisabled('%s', (#jobs > 0) and table.concat(jobs, ' ') or 'no job file')
        C.SameLine(0, 14)
        C.SetNextItemWidth(80)
        local pick = st.job[c.folder] or 'WAR'
        if C.BeginCombo('##su_job' .. i, pick, 0) then
            for _, j in ipairs(JOBS) do
                if C.Selectable_Bool(j .. (c.has[j] and '  (has)' or '') .. '##su_j' .. i .. j, j == pick, 0,
                    C.ImVec2_Float(0, 0)) then
                    st.job[c.folder] = j
                end
            end
            C.EndCombo()
        end
        C.SameLine()
        if c.has[pick] then
            C.TextDisabled('has it')
        elseif K.button('Add ' .. pick .. '.lua##su_addjob' .. i, P.btn) then
            add_job(root, c.folder, pick)
        end
    end
end

function S.Draw()
    if not open then return end
    local x, y, w = K.fill()
    K.card('##setup', x + w / 2, y + 30, 0.5, 0, math.min(760, w - 40), nil, function(P)
        if K.card_title(P, 'Set up a game folder', 'setup') then open = false end
        C.Spacing()
        -- the folders known: added here, and those of the characters seen
        local roots, seen = {}, {}
        for _, r in ipairs(folders) do if not seen[string.lower(r)] then seen[string.lower(r)] = true; roots[#roots + 1] = r end end
        for _, r in ipairs(U.installs()) do if not seen[string.lower(r)] then seen[string.lower(r)] = true; roots[#roots + 1] = r end end
        if (st.root == nil) and (roots[1] ~= nil) then st.root = roots[1] end
        C.PushTextWrapPos(0)
        C.TextDisabled('%s', 'Drop your Ashita folder on this window (the one with addons, config and scripts in it),'
            .. ' or paste its path:')
        C.PopTextWrapPos()
        C.SetNextItemWidth(math.min(520, w - 240))
        local enter = C.InputTextWithHint('##su_path', 'C:\\Games\\Ashita', st.path, 512,
            C.ImGuiInputTextFlags_EnterReturnsTrue, nil, nil)
        C.SameLine()
        if (K.button('Use##su_use', P.btn) or enter) and (ffi.string(st.path) ~= '') then
            if S.Add((string.gsub(ffi.string(st.path), '^%s*"?(.-)"?%s*$', '%1'))) then ffi.fill(st.path, 512) end
        end
        if #roots > 1 then
            for i, r in ipairs(roots) do
                if i > 1 then C.SameLine() end
                if K.button(shown(r) .. '##su_root' .. i, (r == st.root) and P.save or P.btn) then
                    st.root, st.script, st.ask = r, nil, false
                end
            end
        end
        if st.msg then
            C.PushStyleColor_Vec4(C.ImGuiCol_Text, K.v4(st.bad and P.bad or P.ok))
            C.PushTextWrapPos(0)
            C.TextUnformatted(st.msg)
            C.PopTextWrapPos()
            C.PopStyleColor(1)
        end
        if st.root == nil then return end
        C.Spacing()
        C.Separator()
        C.Spacing()
        C.TextDisabled('%s', shown(st.root))
        C.Spacing()
        draw_root(P, st.root)
        C.Spacing()
        C.PushTextWrapPos(0)
        C.TextDisabled('%s', 'Then in game: /lac load (or change job). MeebSuite finds the game by itself.')
        C.PopTextWrapPos()
    end)
end

return S
