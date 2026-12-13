-- Shorthand: view and edit the settings file of Thorny's Shorthand plugin, outside the game (goomui has the same page
-- in game: Settings > Shorthand). Shorthand itself is not part of GoomSuite; this only edits its file.
--   file ...... config\Shorthand\*.xml of a game folder. Picked first: the one Shorthand loads for the open character,
--               <Character>.xml when it exists, else default.xml (ThornyFFXI/shorthand common/Settings.h).
--   format .... shxml.lua (a copy of goomui's): edits change only the lines they touch.
--   names ..... the game's resources from the link's cache (app.db), looked up as Shorthand does (fileio.cpp): ability
--               id + 0x200 and weaponskill id in the abilities, spells by index, items by id (usable or enchanted).
--   save ...... the file on disk first goes to config\addons\goomui\shorthand_backups\ (newest 20 kept), then the new
--               text is written and read back, then /shh reload to each connected game in that folder (gclink's
--               APP_CMDS). A file changed on disk since it was read is not overwritten without asking.
local ffi = require('ffi')
local bit = require('bit')
local X = require('shxml')
local S = {}

local C, fs, K -- cimgui, shim.fs, the app's helpers
local open = false
local KEEP, MAX_ROWS = 20, 400
local KIND_LABEL = { ability = 'Ability', spell = 'Spell', weaponskill = 'Weaponskill', item = 'Item' }
local SETTING_UI = {
    packetws = { 'Send weaponskills as packets', 'Lets you weaponskill while disengaged. Does not work with <st> targets.' },
    gearcheck = { 'Gear check', 'Blocks Honor March, Impact and Dispelga from going out when the gear for them is not'
        .. ' in a bag you can equip from.' },
    impact = { 'Show Impact as known', 'The client shows that you know the spell. You still need the gear on in'
        .. ' precast and midcast (LuAshitacast).' },
    honor = { 'Show Honor March as known', 'The client shows that you know the song. You still need the gear on in'
        .. ' precast and midcast (LuAshitacast).' },
    aria = { 'Show Aria of Passion as known', 'The same switch as Honor March, for Aria of Passion (in Shorthand\'s'
        .. ' code as /shh aria, not in its Xml Layout doc).' },
    dispelga = { 'Show Dispelga as known', 'The client shows that you know the spell. You still need the gear on in'
        .. ' precast and midcast (LuAshitacast).' },
    debug = { 'Debug log', 'Writes every typed command to Ashita\'s debug log (Ashita\'s logging set to debug).' },
}

local st = {
    root = nil, file = nil, path = nil, text = nil, orig = nil, m = nil, err = nil, ver = 0,
    prob = {}, pcount = 0, msg = nil, bad = false, conflict = false, checked = 0,
    sel = nil, kind = 'all', sort = 'file', rows = nil, rows_key = nil, counts = { all = 0 },
    bufs = {}, armed = {},
}
local buf = {} -- ffi: q, used, warn, add_name, add_cmd, new_id, new_name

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
local function say(text, bad) st.msg, st.bad = text, bad == true; if text then K.note('Shorthand: ' .. text, bad) end end
local function trim(s) return (string.match(s or '', '^%s*(.-)%s*$')) end
local function sbuf(b) return ffi.string(b) end
local function setbuf(b, n, v) ffi.fill(b, n); ffi.copy(b, string.sub(v or '', 1, n - 1)) end

-- names, as Shorthand looks the ids up (nil while the game's resources are not read yet)
local function res_of(kind, id)
    local db = K.db()
    if (db == nil) or (id == nil) then return nil end
    if kind == 'ability' then return db.abilities[id + 0x200] end
    if kind == 'weaponskill' then return db.abilities[id] end
    if kind == 'spell' then return db.spells[id] end
    if kind == 'item' then return db.items[id] end
    return nil
end
local function what(kind, id)
    local r = res_of(kind, id)
    local n = r and r.Name and r.Name[1]
    if (n == nil) or (n == '') or (n == '.') then return nil end
    return n
end
local function check(en)
    if K.db() == nil then return nil end -- (can't tell yet)
    if en.id > 65535 then return 'Shorthand turns this id down (too large).' end
    local r = res_of(en.kind, en.id)
    if (r == nil) or (what(en.kind, en.id) == nil) then return 'Shorthand turns this id down: no ' .. en.kind .. ' has it.' end
    if (en.kind == 'item') and (bit.band(tonumber(r.Flags) or 0, 0x0600) == 0) then
        return 'Shorthand only takes usable or enchanted items, so it skips this one.'
    end
    return nil
end
local function display(en) return what(en.kind, en.id) or en.label or ('id ' .. (en.idstr or '?')) end
local function key_of(en) return en.kind .. ':' .. (en.idstr or '') end

-- Find by name: the game's own names of each kind, as Shorthand reads them (its Structs.h: abilities 512..1511 less
-- 512, weaponskills 0..511, spells 0..2047, items that are usable or enchanted), from the link's resources
local found, found_db = {}, nil
local function index(kind)
    local db = K.db()
    if db == nil then return nil end
    if found_db ~= db then found, found_db = {}, db end
    if found[kind] ~= nil then return found[kind] end
    local list = {}
    local function add(id, r)
        local nm = r and r.Name and r.Name[1]
        if (type(nm) == 'string') and (#nm > 1) then list[#list + 1] = { id = id, n = nm } end
    end
    if kind == 'item' then
        for id, r in pairs(db.items) do
            if (id >= 0) and (id <= 65534) and (bit.band(tonumber(r.Flags) or 0, 0x0600) ~= 0) then add(id, r) end
        end
    elseif kind == 'ability' then
        for id = 512, 1511 do add(id - 512, db.abilities[id]) end
    elseif kind == 'weaponskill' then
        for id = 0, 511 do add(id, db.abilities[id]) end
    elseif kind == 'spell' then
        for id = 0, 2047 do add(id, db.spells[id]) end
    end
    found[kind] = list
    return list
end

local function apply(text)
    local m, err = X.model(text)
    if m == nil then say('That change was not made: ' .. err, true); return false end
    st.text, st.m, st.ver = text, m, st.ver + 1
    st.prob, st.pcount = X.problems(m, what, check)
    st.rows = nil
    return true
end
local function dirty() return (st.text ~= nil) and (st.text ~= st.orig) end

-- the folders: added in Set up, and each character's game
local function roots() return K.roots() end
local function files(root)
    local out = {}
    for _, f in ipairs(fs.get_directory(root .. 'config/Shorthand/', '%.[xX][mM][lL]$')) do
        if string.lower(f) ~= 'settings-empty.xml' then out[#out + 1] = f end -- (/shh export's list, not loaded)
    end
    table.sort(out, function(a, b) return string.lower(a) < string.lower(b) end)
    return out
end
-- the file Shorthand loads for the open character in that folder, else default.xml, else the first
local function pick_file(root)
    local list = files(root)
    local a = K.active()
    if (a ~= nil) and (a.root ~= nil) and (string.lower(a.root) == string.lower(root)) and (a.name ~= nil) then
        for _, f in ipairs(list) do if string.lower(f) == string.lower(a.name .. '.xml') then return f end end
    end
    for _, f in ipairs(list) do if string.lower(f) == 'default.xml' then return f end end
    return list[1]
end

local function load(root, file)
    st.root, st.file = root, file
    st.text, st.orig, st.m, st.err, st.conflict, st.sel, st.msg = nil, nil, nil, nil, false, nil, nil
    if (root == nil) or (file == nil) then st.err = 'none'; return end
    st.path = root .. 'config/Shorthand/' .. file
    local t = read(st.path)
    if t == nil then st.err = 'Could not read ' .. file .. '.'; return end
    local m, err = X.model(t)
    if m == nil then
        st.err = 'Could not read ' .. file .. ': ' .. err .. '. Shorthand will not load it either; fix it by hand.'
        return
    end
    st.orig = t
    apply(t)
    st.checked = love.timer.getTime()
end

local function backup(disk)
    local d = st.root .. 'config/addons/goomui/shorthand_backups/'
    fs.create_directory(st.root .. 'config/addons/goomui/')
    fs.create_directory(d)
    local base = string.gsub(st.file, '%.[xX][mM][lL]$', '')
    local stamp = os.date('%Y%m%d-%H%M%S')
    local name, n = base .. '-' .. stamp .. '.xml', 1
    while fs.exists(d .. name) do n = n + 1; name = base .. '-' .. stamp .. '-' .. n .. '.xml' end
    local f = io.open(d .. name, 'wb')
    if f == nil then return nil end
    local ok = f:write(disk)
    f:close()
    if (not ok) or (read(d .. name) ~= disk) then return nil end
    local list, pre = {}, string.lower(base) .. '-'
    for _, f2 in ipairs(fs.get_directory(d, '%.xml$')) do
        if (string.sub(string.lower(f2), 1, #pre) == pre) and string.match(string.sub(f2, #pre + 1), '^%d%d%d%d%d%d%d%d%-%d%d%d%d%d%d') then
            list[#list + 1] = f2
        end
    end
    table.sort(list)
    for i = 1, #list - KEEP do os.remove(d .. list[i]) end
    return name
end

local function save(force)
    local disk = read(st.path)
    if (disk ~= st.orig) and not force then st.conflict = true; return end
    st.conflict = false
    local b = nil
    if disk ~= nil then
        b = backup(disk)
        if b == nil then return say('Not saved: the backup could not be written to config\\addons\\goomui\\shorthand_backups.', true) end
    end
    local f = io.open(st.path, 'wb')
    if f == nil then return say('Not saved: ' .. st.file .. ' could not be opened for writing.', true) end
    local ok = f:write(st.text)
    f:close()
    if (not ok) or (read(st.path) ~= st.text) then
        return say('The save did not go through. Your last file is in shorthand_backups: ' .. (b or '?'), true)
    end
    st.orig = st.text
    local sent, old = K.reload(st.root)
    old = old or 0
    local function games(k) return k .. ' game' .. ((k == 1) and '' or 's') end
    local after
    if old > 0 then
        after = ((sent > 0) and ('/shh reload sent to ' .. games(sent) .. '. ') or '') .. games(old) .. ' run an older'
            .. ' GoomSwap than this app, which turns it down: Reload GoomSwap there (Home), or type /shh reload in game.'
    elseif sent > 0 then
        after = '/shh reload sent to ' .. games(sent) .. '.'
    else
        after = 'No game in this folder is connected: type /shh reload in game.'
    end
    say('Saved (backup: ' .. (b or 'none, there was no file') .. '). ' .. after, old > 0)
end

-- the rows the filters let through. Search: every word must be in the action's name, a name, a command or the id,
-- as typed or folded the way Shorthand compares names (case, spaces and punctuation left out).
local function rows()
    local q = sbuf(buf.q)
    local key = table.concat({ st.ver, q, st.kind, tostring(buf.used[0]), tostring(buf.warn[0]), st.sort,
        tostring(K.db() ~= nil) }, '|')
    if (st.rows ~= nil) and (st.rows_key == key) then return st.rows end
    local words = {}
    for w in string.gmatch(string.lower(q), '%S+') do words[#words + 1] = { w, X.fold(w) } end
    local out, counts = {}, { all = 0 }
    for _, en in ipairs(st.m.entries) do
        local ok = true
        if buf.used[0] then ok = ((#en.names + #en.cmds) > 0) or (st.prob[en] ~= nil) end
        if ok and buf.warn[0] then ok = st.prob[en] ~= nil end
        if ok and (#words > 0) then
            local hay = { string.lower(display(en)), string.lower(en.label or ''), en.idstr or '' }
            for _, n in ipairs(en.names) do hay[#hay + 1] = string.lower(n.v) end
            for _, c in ipairs(en.cmds) do hay[#hay + 1] = string.lower(c.v) end
            local h = table.concat(hay, '\n')
            local hf = X.fold(h)
            for _, w in ipairs(words) do
                if (string.find(h, w[1], 1, true) == nil) and ((w[2] == '') or (string.find(hf, w[2], 1, true) == nil)) then
                    ok = false
                    break
                end
            end
        end
        if ok then
            counts.all = counts.all + 1
            counts[en.kind] = (counts[en.kind] or 0) + 1
            if (st.kind == 'all') or (en.kind == st.kind) then out[#out + 1] = en end
        end
    end
    if st.sort == 'az' then
        for i, en in ipairs(out) do en.sort_i = i end
        table.sort(out, function(a, b)
            local x, y = string.lower(display(a)), string.lower(display(b))
            if x ~= y then return x < y end
            return a.sort_i < b.sort_i
        end)
    end
    st.rows, st.rows_key, st.counts = out, key, counts
    return out
end

local function selected()
    if st.sel == nil then return nil end
    for _, en in ipairs(st.m.entries) do if key_of(en) == st.sel then return en end end
    return nil
end

local function V(x, y) return C.ImVec2_Float(x, y) end
local function coloured(P, col, t)
    C.PushStyleColor_Vec4(C.ImGuiCol_Text, K.v4(col))
    C.PushTextWrapPos(0)
    C.TextUnformatted(t)
    C.PopTextWrapPos()
    C.PopStyleColor(1)
end
local function confirm(P, label, id) -- a second click within 3 s does it
    local live = (st.armed[id] ~= nil) and (love.timer.getTime() < st.armed[id])
    if not K.button((live and ('Click again: ' .. label) or label) .. '##' .. id, live and P.bad or P.btn) then return false end
    if live then st.armed[id] = nil; return true end
    st.armed[id] = love.timer.getTime() + 3
    return false
end
local function choice_row(P, items, cur, id)
    local picked = nil
    for i, it in ipairs(items) do
        if i > 1 then C.SameLine(0, 6) end
        if K.button(it[2] .. '##' .. id .. it[1], (it[1] == cur) and P.save or P.btn) then picked = it[1] end
    end
    return picked
end

-- a name as typed: leading slashes dropped (//amp -> amp). Shorthand compares letters and digits only (RelaxedMatch),
-- so they never mattered; without them the file shows what a name is.
local function clean(tag, v)
    v = trim(v)
    if tag == 'name' then v = trim((string.gsub(v, '^/+', ''))) end
    return v
end

-- one editable value: committed when you leave the box; Remove. true: the text changed (stop drawing this frame)
local function value_row(list, i, id, tag)
    local b = st.bufs[id]
    if b == nil then b = ffi.new('char[256]'); setbuf(b, 256, list[i].v); st.bufs[id] = b end
    C.SetNextItemWidth(260)
    C.InputText('##' .. id, b, 256, 0, nil, nil)
    if C.IsItemDeactivatedAfterEdit() then
        local v = clean(tag, sbuf(b))
        if v == '' then setbuf(b, 256, list[i].v)
        elseif v ~= list[i].v then apply(X.set_value(st.text, list[i].el, v)); return true end
    end
    C.SameLine()
    if C.SmallButton('Remove##' .. id .. '_rm') then apply(X.remove(st.text, list[i].el)); return true end
    return false
end
-- a new command starts as the game's own syntax for the action: /ma "Flurry II", /ja, /ws, /item (edit it to taste)
local PREFIX = { spell = '/ma', ability = '/ja', weaponskill = '/ws', item = '/item' }
local function default_cmd(en)
    local n = what(en.kind, en.id) or en.label
    if (n == nil) or (PREFIX[en.kind] == nil) then return '' end
    return PREFIX[en.kind] .. ' "' .. n .. '"'
end

local function add_row(P, en, tag, b, label, id)
    C.SetNextItemWidth(260)
    local enter = C.InputText('##' .. id, b, 256, C.ImGuiInputTextFlags_EnterReturnsTrue, nil, nil)
    C.SameLine()
    if (K.button(label .. '##' .. id .. '_b', P.btn) or enter) and (clean(tag, sbuf(b)) ~= '') then
        if apply(X.add_child(st.text, en.el, tag, clean(tag, sbuf(b)))) then ffi.fill(b, 256) end
    end
end

local function editor(P, en)
    if (st.bufs.ver ~= st.ver) or (st.bufs.sel ~= st.sel) then st.bufs = { ver = st.ver, sel = st.sel } end
    C.TextUnformatted(display(en))
    C.SameLine()
    C.TextDisabled('%s', KIND_LABEL[en.kind] .. ' ' .. (en.idstr or '?'))
    for _, p in ipairs(st.prob[en] or {}) do coloured(P, P.warn, p) end
    C.Spacing()
    local ex = (en.names[1] ~= nil) and en.names[1].v or 'amp'
    C.TextUnformatted('Names')
    C.SameLine()
    C.TextDisabled('%s', 'you type //' .. ex .. ' or ' .. (PREFIX[en.kind] or '/ma') .. ' ' .. ex)
    K.tip('Extra names for this action. With heal as Cure II\'s name: //heal Name or /ma heal Name.\n'
        .. 'Case, spaces and punctuation do not matter. (Thorny\'s Xml Layout doc)\n'
        .. 'The action\'s own name always works too, so removing it here does not stop it: //panacea still finds'
        .. ' Panacea. (Shorthand reads every name from the game first: its Structs.h)')
    for i = 1, #en.names do if value_row(en.names, i, 'shn_' .. st.sel .. '_' .. i, 'name') then return end end
    add_row(P, en, 'name', buf.add_name, 'Add name', 'sh_addn')
    C.Spacing()
    C.TextUnformatted('Commands')
    C.SameLine()
    C.TextDisabled('%s', 'you type it at the start of the line, like ' .. ((en.cmds[1] ~= nil) and en.cmds[1].v or '/castcure'))
    K.tip('What you type to use it. Shorthand checks the start of the line (case does not matter) and the rest is the'
        .. ' target:\nwith /castcure as Cure II\'s command, /castcure Name casts Cure II on Name. (Thorny\'s processinput.cpp)')
    for i = 1, #en.cmds do if value_row(en.cmds, i, 'shc_' .. st.sel .. '_' .. i, 'command') then return end end
    if st.cmd_for ~= st.sel then -- the game's syntax, unless the entry has it already
        local d = default_cmd(en)
        for _, c in ipairs(en.cmds) do if string.lower(c.v) == string.lower(d) then d = '' end end
        setbuf(buf.add_cmd, 256, d); st.cmd_for = st.sel
    end
    add_row(P, en, 'command', buf.add_cmd, 'Add command', 'sh_addc')
end

local function add_entry_box(P)
    C.TextDisabled('%s', 'Add one that is not in the file:')
    local pick = choice_row(P, { { 'item', 'Item' }, { 'ability', 'Ability' }, { 'spell', 'Spell' },
        { 'weaponskill', 'Weaponskill' } }, st.new_kind or 'item', 'sh_nk')
    if pick ~= nil then st.new_kind = pick; ffi.fill(buf.find, 64) end
    C.SetNextItemWidth(220)
    C.InputTextWithHint('##sh_find', 'Find: its name, like mog amp', buf.find, 64, 0, nil, nil)
    K.tip('Searches the game\'s own names of this type (the ones Shorthand takes). Pick one to fill in its id.')
    local q = trim(sbuf(buf.find))
    if q ~= '' then
        local list = index(st.new_kind or 'item')
        if list == nil then
            C.TextDisabled('%s', 'Names come once a game has connected and sent its resources: type the id instead.')
        else
            local hits, n = X.search(list, q, 12)
            for i, e in ipairs(hits) do
                local inside = st.m.by[(st.new_kind or 'item') .. ':' .. e.id] ~= nil
                if C.Selectable_Bool(e.n .. '  (' .. e.id .. ')' .. (inside and '  in the file' or '') .. '##sh_fd' .. i,
                    tostring(e.id) == sbuf(buf.new_id), 0, V(0, 0)) then
                    setbuf(buf.new_id, 8, tostring(e.id))
                end
            end
            if n == 0 then C.TextDisabled('%s', 'No ' .. (st.new_kind or 'item') .. ' has that name.') end
            if n > #hits then C.TextDisabled('%s', (n - #hits) .. ' more: type more of the name.') end
        end
    end
    C.SetNextItemWidth(90)
    C.InputTextWithHint('##sh_nid', 'id', buf.new_id, 8, C.ImGuiInputTextFlags_CharsDecimal, nil, nil)
    K.tip('Or type the id: Find fills it in. Item ids are also on FFXIAH (the number in the item\'s address).')
    local kind, id = st.new_kind or 'item', tonumber(sbuf(buf.new_id))
    if id == nil then return end
    C.SameLine()
    local en = st.m.by[kind .. ':' .. id]
    if en ~= nil then
        C.TextDisabled('%s', display(en) .. ' is in the file.')
        C.SameLine()
        if C.SmallButton('Show it##sh_show') then st.sel = key_of(en); ffi.fill(buf.q, 64); st.kind = 'all'; buf.used[0] = false end
        return
    end
    local why = check({ kind = kind, id = id })
    if why ~= nil then coloured(P, P.warn, why); return end
    C.TextUnformatted(what(kind, id) or '(name unknown until a game sends its resources)')
    local key = kind .. ':' .. id
    if st.new_for ~= key then setbuf(buf.new_cmd, 256, default_cmd({ kind = kind, id = id })); st.new_for = key end
    local function add(tag, b)
        if apply(X.add_entry(st.text, st.m, kind, id, what(kind, id), tag, clean(tag, sbuf(b)))) then
            st.sel, st.new_for = key, nil
            ffi.fill(buf.new_id, 8); ffi.fill(buf.new_name, 64); ffi.fill(buf.new_cmd, 256); ffi.fill(buf.find, 64)
        end
    end
    C.SetNextItemWidth(-60)
    local ent = C.InputTextWithHint('##sh_nname', 'a name, like pan', buf.new_name, 64, C.ImGuiInputTextFlags_EnterReturnsTrue, nil, nil)
    C.SameLine()
    if (K.button('Add##sh_nadd', P.btn) or ent) and (clean('name', sbuf(buf.new_name)) ~= '') then add('name', buf.new_name); return end
    C.SetNextItemWidth(-60)
    local entc = C.InputText('##sh_ncmd', buf.new_cmd, 256, C.ImGuiInputTextFlags_EnterReturnsTrue, nil, nil)
    K.tip('What you type to use it, like /castcure. Anything after it is the target. (Thorny\'s processinput.cpp)')
    C.SameLine()
    if (K.button('Add##sh_ncadd', P.btn) or entc) and (trim(sbuf(buf.new_cmd)) ~= '') then add('command', buf.new_cmd) end
end

local function list_box(P, h)
    local r = rows()
    C.BeginChild_Str('##sh_list', V(0, h), bit.bor(C.ImGuiChildFlags_Borders or C.ImGuiChildFlags_Border or 1, 0), 0)
    local w = C.GetContentRegionAvail().x
    local tx, nx = math.floor(w * 0.36), math.floor(w * 0.36) + 90
    for i = 1, math.min(#r, MAX_ROWS) do
        local en = r[i]
        local k = key_of(en)
        if C.Selectable_Bool(display(en) .. '##sh_r' .. i, st.sel == k, 0, V(0, 0)) then
            if st.sel ~= k then ffi.fill(buf.add_name, 256); ffi.fill(buf.add_cmd, 256) end
            st.sel = k
        end
        C.SameLine(tx, 0)
        C.TextDisabled('%s', KIND_LABEL[en.kind])
        C.SameLine(nx, 0)
        local bits = {}
        for _, n in ipairs(en.names) do bits[#bits + 1] = n.v end
        for _, c in ipairs(en.cmds) do bits[#bits + 1] = c.v end
        local t = (#bits > 0) and table.concat(bits, ', ') or '-'
        if st.prob[en] ~= nil then
            C.PushStyleColor_Vec4(C.ImGuiCol_Text, K.v4(P.warn))
            C.TextUnformatted('! ' .. t)
            C.PopStyleColor(1)
        else
            C.TextUnformatted(t)
        end
    end
    if #r == 0 then -- the filter that hides them
        local t
        if buf.warn[0] then
            t = (st.pcount == 0) and 'No warnings left. Untick "Only warnings" to see the rest.'
                or 'Nothing matches. Untick "Only warnings" to see the rest.'
        elseif trim(sbuf(buf.q)) ~= '' then
            t = 'Nothing matches the search.' .. (buf.used[0] and ' Untick "Only with names or commands" to search every action.' or '')
        elseif st.kind ~= 'all' then
            t = 'None of this type here. Pick All.'
        else
            t = buf.used[0] and 'Nothing matches. Untick "Only with names or commands" to see every action.' or 'Nothing here.'
        end
        C.TextDisabled('%s', t)
    end
    if #r > MAX_ROWS then C.TextDisabled('%s', (#r - MAX_ROWS) .. ' more: type more of a name to narrow the list.') end
    C.EndChild()
end

function S.Init(cimgui, fsShim, helpers)
    C, fs, K = cimgui, fsShim, helpers
    buf.q = ffi.new('char[64]')
    buf.used = ffi.new('bool[1]', true)
    buf.warn = ffi.new('bool[1]', false)
    buf.add_name, buf.add_cmd = ffi.new('char[256]'), ffi.new('char[256]')
    buf.new_id, buf.new_name = ffi.new('char[8]'), ffi.new('char[64]')
    buf.find = ffi.new('char[64]')
    buf.new_cmd = ffi.new('char[256]')
end
function S.IsOpen() return open end
function S.Close() open = false end
function S.Open()
    open = true
    if not dirty() then
        local rs = roots()
        local root = st.root
        if root == nil then
            local a = K.active()
            root = (a ~= nil) and a.root or rs[1]
        end
        if root ~= nil then load(root, (st.file ~= nil and root == st.root and fs.exists(root .. 'config/Shorthand/' .. st.file))
            and st.file or pick_file(root)) else st.err = 'nofolder' end
    end
end
function S.Dirty() return dirty() end

function S.Draw()
    if not open then return end
    -- an outside edit, every few seconds while nothing waits here: read again
    if (st.text ~= nil) and not dirty() and (love.timer.getTime() - st.checked > 3) then
        st.checked = love.timer.getTime()
        if read(st.path) ~= st.orig then load(st.root, st.file) end
    end
    local x, y, w, h = K.fill()
    K.card('##shorthand', x + w / 2, y + 20, 0.5, 0, math.min(1100, w - 40), nil, function(P)
        if K.card_title(P, 'Shorthand', 'shorthand') then open = false end
        C.PushTextWrapPos(0)
        C.TextDisabled('%s', 'The settings file of Thorny\'s Shorthand plugin: its names and commands for abilities,'
            .. ' spells, weaponskills and items. Shorthand stays its own plugin; this only edits its file.')
        C.PopTextWrapPos()
        -- the folder and the file
        local rs = roots()
        if #rs == 0 then
            C.TextDisabled('%s', 'No game folder yet: connect a game, or add its folder in Set up.')
            return
        end
        if #rs > 1 then
            for i, r in ipairs(rs) do
                if i > 1 then C.SameLine() end
                if K.button(shown(r) .. '##sh_root' .. i, (r == st.root) and P.save or P.btn) and (r ~= st.root) then
                    if dirty() then say('Save or undo your changes first.', true) else load(r, pick_file(r)) end
                end
            end
        end
        if st.root ~= nil then
            local list = files(st.root)
            if #list == 0 then
                C.TextDisabled('%s', 'No Shorthand file in ' .. shown(st.root) .. 'config\\Shorthand yet: /load shorthand'
                    .. ' in game once and it writes default.xml.')
                return
            end
            for i, f in ipairs(list) do
                if i > 1 then C.SameLine() end
                if K.button(f .. '##sh_file' .. i, (f == st.file) and P.save or P.btn) and (f ~= st.file) then
                    if dirty() then say('Save or undo your changes first.', true) else load(st.root, f) end
                end
            end
            K.tip('Shorthand loads <Character>.xml when there is one, else default.xml.')
        end
        if st.err == 'nofolder' or st.err == 'none' then return end
        if (st.err ~= nil) or (st.text == nil) then
            coloured(P, P.bad, st.err or 'Could not read the file.')
            if K.button('Read it again##sh_retry', P.btn) then load(st.root, st.file) end
            return
        end
        -- save, undo, messages
        if dirty() then
            if K.button('Save##sh_save', P.save) then save(false) end
            K.tip('Backs up the file to config\\addons\\goomui\\shorthand_backups (newest 20 kept), saves it, then'
                .. ' sends /shh reload to the connected games in this folder.')
            C.SameLine()
            if confirm(P, 'Undo all changes', 'sh_revert') then apply(st.orig); st.conflict = false; st.msg = nil end
            C.SameLine()
            coloured(P, P.warn, 'Not saved yet')
        end
        if st.conflict then
            coloured(P, P.bad, st.file .. ' changed on disk since it was read here.')
            if K.button('Save over it##sh_force', P.btn) then save(true) end
            K.tip('The file on disk still goes to the backups first.')
            C.SameLine()
            if confirm(P, 'Drop my changes and read it', 'sh_drop') then load(st.root, st.file) end
        end
        if st.msg then coloured(P, st.bad and P.bad or P.ok, st.msg) end
        if K.db() == nil then
            C.TextDisabled('%s', 'Names of actions and id checks come once a game has connected and sent its resources.')
        end
        -- settings
        C.Spacing()
        if C.CollapsingHeader_TreeNodeFlags('Settings##sh_settings', 0) then
            for _, d in ipairs(X.SETTINGS) do
                local on, written = X.setting(st.text, st.m, d)
                local ui = SETTING_UI[d.key]
                local b = ffi.new('bool[1]', on)
                if C.Checkbox(ui[1] .. '##sh_set_' .. d.key, b) then
                    local val = b[0] and 'true' or 'false'
                    if written then apply(X.set_value(st.text, st.m.set[d.key], val))
                    else apply(X.add_setting(st.text, st.m, d.key, val)) end
                end
                K.tip(ui[2] .. (written and '' or ('\nNot in the file: Shorthand\'s default, ' .. (d.def and 'on' or 'off') .. '.')))
            end
        end
        -- filters
        C.Spacing()
        C.SetNextItemWidth(300)
        C.InputTextWithHint('##sh_q', 'Search: name, command, id', buf.q, 64, 0, nil, nil)
        K.tip('Every word must match. Case, spaces and punctuation do not matter, as in Shorthand: holycircle finds Holy Circle.')
        if sbuf(buf.q) ~= '' then
            C.SameLine()
            if C.SmallButton('Clear##sh_qx') then ffi.fill(buf.q, 64) end
        end
        C.SameLine(0, 16)
        C.Checkbox('Only with names or commands##sh_used', buf.used)
        K.tip('Untick to list every action in the file, to give one its first name.')
        if (st.pcount > 0) or buf.warn[0] then -- (kept while it is on, so it can be turned off at 0)
            C.SameLine()
            C.Checkbox('Only warnings (' .. st.pcount .. ')##sh_warn', buf.warn)
            K.tip('Names or commands used twice, ids Shorthand turns down, empty values.')
        end
        rows()
        local c = st.counts
        local pick = choice_row(P, { { 'all', 'All ' .. (c.all or 0) }, { 'ability', 'Abilities ' .. (c.ability or 0) },
            { 'spell', 'Spells ' .. (c.spell or 0) }, { 'weaponskill', 'Weaponskills ' .. (c.weaponskill or 0) },
            { 'item', 'Items ' .. (c.item or 0) } }, st.kind, 'sh_kind')
        if pick ~= nil then st.kind = pick end
        C.SameLine(0, 20)
        pick = choice_row(P, { { 'file', 'File order' }, { 'az', 'A to Z' } }, st.sort, 'sh_sort')
        if pick ~= nil then st.sort = pick end
        -- the list on the left, the one picked on the right
        local lh = math.max(240, h - 330)
        local full = C.GetContentRegionAvail().x
        C.BeginChild_Str('##sh_left', V(full * 0.58, lh), 0, 0)
        list_box(P, lh - 8)
        C.EndChild()
        C.SameLine()
        C.BeginChild_Str('##sh_right', V(0, lh), 0, 0)
        if dirty() then -- Save right by the edit
            coloured(P, P.warn, 'Not saved yet')
            if K.button('Save##sh_save2', P.save) then save(false) end
            K.tip('Saves the file (backed up first), then sends /shh reload so Shorthand uses it at once.')
            C.SameLine()
            if confirm(P, 'Undo all changes', 'sh_revert2') then apply(st.orig); st.conflict = false; st.msg = nil end
            C.Separator()
        end
        local en = selected()
        if en ~= nil then editor(P, en) else C.TextDisabled('%s', 'Pick one on the left to edit its names and commands.') end
        C.Spacing()
        C.Separator()
        C.Spacing()
        add_entry_box(P)
        C.EndChild()
    end)
end

return S
