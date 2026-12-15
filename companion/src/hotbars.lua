-- MeebUI's hotbars in the app: the open character's bars (MeebUI's file, config\addons\meebui\<Name>_<id>\hotbar.lua)
-- and a library of what it knows (its game's data, as the set editor reads it). Drag an action onto a slot (or click
-- one, then a slot); drag a slot onto another to swap them; right-click a slot to clear it. Every change reads the
-- file again first, changes it and writes it whole, in MeebUI's own format (MeebUI's modules/hotbar.lua ser); meebui
-- reads a changed file again within 2 s (and binds its keys again). Click a slot: its lines, target, label and key are
-- edited below the grid, as MeebUI's slot panel. Pet layers and shared macros stay MeebUI's (/meebui > Hotbars).
-- Kept as MeebUI has them (modules/hotbar.lua, modules/hbui.lua): the slots' layers (palette > job > all jobs), the
-- job key (WAR, or WAR/SAM with per-subjob layouts), a slot's entry ({ kind, id, name, lines }), the default target
-- (<t> when the action's Targets has a bit of 0xFC, else <me>; weapon skills too), the id ranges (weapon skills
-- 1-0x1FF, job abilities 0x200-0x600) and icon names (spells\<Index>.png, weaponskills\<Id>.png,
-- abilities\<Id - 0x200>.png or 1hr.png for recast timer 0 / 254) from config\addons\meebui\icons.
local ffi = require('ffi')
local bit = require('bit')
local fs = require('shim.fs')
local share = require('hbshare') -- Share with friends: the same file as MeebUI's modules/hbshare.lua

local HB = {}
local C, T, K -- cimgui, shim.textures, the app's helpers (main.lua)

local HEAD = '-- MeebUI hotbars (written by MeebUI; edit in game: /meebui > Hotbars)\nreturn '
local CARRIED = { 0, 3, 8, 10, 11, 12, 13, 14, 15, 16 } -- inventory, temporary, wardrobes 1-8 (MeebUI's library)
local CMD = { ma = '/ma', ja = '/ja', ws = '/ws', item = '/item' }
local VERB = { ['/ja'] = 'ja', ['/jobability'] = 'ja', ['/pet'] = 'ja', ['/ma'] = 'ma', ['/magic'] = 'ma',
    ['/ninjutsu'] = 'ma', ['/song'] = 'ma', ['/ws'] = 'ws', ['/weaponskill'] = 'ws', ['/item'] = 'item' }
local KEYSHOW = { ['^'] = 'C', ['!'] = 'A', ['+'] = 'S', ['@'] = 'W', ['#'] = 'M' }
local PREFIX = { '', '^', '!', '+', '@' }
local COLKEY = { '1', '2', '3', '4', '5', '6', '7', '8', '9', '0', '-', '=' }
local SET_NAMES = { 'L2', 'R2', 'L2 > R2', 'R2 > L2', 'L2 x2', 'R2 x2' } -- MeebUI's modules/pad.lua
-- crossbar buttons, slot order (MeebUI modules/hotbar.lua: dpad up, right, down, left, face top, right, bottom, left);
-- face names per controller as MeebUI's pad.lua maps them by default
local DPAD = { 'Up', 'Right', 'Down', 'Left' }
local FACE = { xbox = { 'Y', 'B', 'A', 'X' }, dualsense = { 'Tri', 'Cir', 'Crs', 'Sq' },
    switchpro = { 'X', 'A', 'B', 'Y' }, stadia = { 'Y', 'B', 'A', 'X' } }
local XY = { { 1, 0 }, { 2, 1 }, { 1, 2 }, { 0, 1 } } -- up, right, down, left in the diamond (MeebUI's own)
-- MeebSwap's mode commands, as MeebUI's slots know them (MeebUI modules/hotbar.lua GS): word, mode, name, short
local GS = {
    { 'wm', 'Weapons', 'Weapon mode', 'Weapon' }, { 'mset', 'MeleeSet', 'Melee mode', 'Melee' },
    { 'wsset', 'WsSet', 'WS mode', 'WS' }, { 'idleset', 'IdleSet', 'Idle mode', 'Idle' },
    { 'def', 'DTset', 'Defense (DT > MDT > Aminon > off)', 'Def' },
    { 'dt', 'DTset', 'DT', 'DT' }, { 'mdt', 'MDTset', 'MDT', 'MDT' }, { 'aminon', 'Aminon', 'Aminon', 'Aminon' },
    { 'nukeset', 'NukeSet', 'Nuke mode', 'Nuke' }, { 'burst', 'Burst', 'Burst every nuke', 'Burst' },
    { 'mw', 'Main', 'Main pick', 'Main' }, { 'subw', 'Sub', 'Sub pick', 'Sub' }, { 'rw', 'Range', 'Range pick', 'Range' },
    { 'ammoset', 'Ammo', 'Ammo pick', 'Ammo' }, { 'sir', 'SIR', 'SIR', 'SIR' }, { 'th', 'TH', 'TH', 'TH' },
    { 'kite', 'Kite', 'Kite', 'Kite' }, { 'proc', 'PROC', 'Proc', 'Proc' },
    { 'tankset', 'TankSet', 'Tank set', 'Tank' }, { 'weapon', 'Weapon', 'Club / Staff', 'Weapon' },
    { 'death', 'Death', 'Death set', 'Death' }, { 'hoxne', 'Hoxne', 'Hoxne', 'Hoxne' },
    { 'pupmode', 'PupMode', 'PUP mode', 'PUP' }, { 'forcestring', 'String', 'Harp every song', 'Harp' },
    { 'songlock', 'SongLock', 'Song lock', 'Lock' },
}
local KINDS = { { 'ma', 'Spells' }, { 'ja', 'Abilities' }, { 'ws', 'Weapon skills' }, { 'item', 'Items' },
    { 'macro', 'Macros' }, { 'gs', 'MeebSwap' } }
-- the library's second row: spells by their skill (the resource's Skill; 0 = trusts), weapon skills by weapon
local SUBS = {
    ma = { { 33, 'Healing' }, { 34, 'Enhancing' }, { 35, 'Enfeebling' }, { 36, 'Elemental' }, { 37, 'Dark' },
        { 32, 'Divine' }, { 38, 'Summoning' }, { 39, 'Ninjutsu' }, { 40, 'Songs' }, { 43, 'Blue' }, { 44, 'Geomancy' },
        { 0, 'Trust' } },
    ws = { { 1, 'H2H' }, { 2, 'Dagger' }, { 3, 'Sword' }, { 4, 'GS' }, { 5, 'Axe' }, { 6, 'GA' }, { 7, 'Scythe' },
        { 8, 'Polearm' }, { 9, 'Katana' }, { 10, 'GK' }, { 11, 'Club' }, { 12, 'Staff' }, { 25, 'Archery' },
        { 26, 'Marksmanship' } },
}
-- weapon skill id -> its weapon's skill (Windower resources weapon_skills.lua `skill`; 158 Tachi: Suikawari has
-- none there: Great Katana)
local WS_SKILL = {}
for sk, spans in pairs({ [1] = '1-15,228,230-231', [2] = '16-31,224,232', [3] = '32-47,225-227,229,233,238-239',
    [4] = '48-62', [5] = '64-78', [6] = '80-94', [7] = '96-110', [8] = '112-126', [9] = '128-142', [10] = '144-159',
    [11] = '160-175,234', [12] = '176-191,235,240', [25] = '192-194,196-204', [26] = '208-210,212-222' }) do
    for a, b in string.gmatch(spans .. ',', '(%d+)%-?(%d*),') do
        for id = tonumber(a), tonumber(b ~= '' and b or a) do WS_SKILL[id] = sk end
    end
end
local LAYERS = { { 'job', 'Main job' }, { 'sub', 'Sub job' }, { 'pal', 'Palette' }, { 'all', 'All jobs' } }
local FROM = { pal = 'this palette', sub = 'the sub job (every palette)', job = 'the main job (every subjob and palette)',
    all = 'all jobs' }

local st = {
    open = false,
    path = nil, text = nil, S = nil, readAt = -10, err = nil,
    barId = nil, ctx = nil, pal = 1, layer = 'job', -- Main job by default; palettes are extras
    kind = 'ma', known = ffi.new('bool[1]', true), find = ffi.new('char[64]'),
    sub = {}, -- kind -> the second row's pick (nil: all)
    pick = nil, drag = nil, dragSlot = nil, dragBar = nil,
    palOf = {}, -- 'ctx|bar id' -> the palette shown and edited on that bar (first: the one the game has on it)
    toJob = ffi.new('char[16]'), palName = ffi.new('char[33]'), ask = nil,
    undo = {}, lists = {}, listKey = nil,
    share = { pick = 1, msg = nil, P = nil, drop = ffi.new('bool[1]', false), files = nil, filesAt = 0 },
}

function HB.Init(cimgui, textures, helpers) C, T, K = cimgui, textures, helpers end
function HB.IsOpen() return st.open end
function HB.Toggle() st.open = not st.open end
function HB.Close() st.open = false end

-- == the file ==
local function file_of(c)
    local h = (c ~= nil) and c.world.hello or {}
    if (h.install == nil) or (h.char == nil) or (tonumber(h.id) or 0) == 0 then return nil end
    return string.format('%sconfig/addons/meebui/%s_%d/', (string.gsub(h.install, '\\', '/')), h.char, tonumber(h.id))
end
local function read(path)
    local f = io.open(path, 'r')
    if f == nil then return nil end
    local s = f:read('*a')
    f:close()
    return s
end
-- Lua text only: LuaJIT also loads compiled bytecode (first byte 27), which can reach past setfenv
local function text_chunk(text, name)
    if (text == nil) or text:find('\27', 1, true) then return nil end
    return loadstring(text, name)
end
local function parse(text)
    local fn = text_chunk(text, '=hotbar.lua')
    if fn == nil then return nil end
    setfenv(fn, {})
    local ok, t = pcall(fn)
    return (ok and (type(t) == 'table') and (type(t.bars) == 'table')) and t or nil
end
-- MeebUI's ser (modules/hotbar.lua): the same text for the same table
local function ser(v, ind, out)
    local t = type(v)
    if t == 'table' then
        out[#out + 1] = '{\n'
        local keys = {}
        for k in pairs(v) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b)
            local ta, tb = type(a), type(b)
            if ta ~= tb then return ta < tb end
            return a < b
        end)
        for _, k in ipairs(keys) do
            out[#out + 1] = ind .. '    '
            out[#out + 1] = (type(k) == 'number') and ('[' .. k .. '] = ') or ('[' .. string.format('%q', k) .. '] = ')
            ser(v[k], ind .. '    ', out)
            out[#out + 1] = ',\n'
        end
        out[#out + 1] = ind .. '}'
    elseif t == 'string' then
        out[#out + 1] = string.format('%q', v)
    elseif (t == 'number') or (t == 'boolean') then
        out[#out + 1] = tostring(v)
    else
        out[#out + 1] = 'nil'
    end
end
-- written beside it, then put in its place (MeebUI never reads half a file: it waits for one that reads whole)
local function write_text(path, text)
    local tmp = path .. '.app'
    local f = io.open(tmp, 'w')
    if f == nil then return false end
    f:write(text)
    f:close()
    os.remove(path)
    if not os.rename(tmp, path) then return false end
    return true
end
local function reread(force)
    local now = love.timer.getTime()
    if (not force) and (now - st.readAt < 1) then return end
    st.readAt = now
    local text = read(st.path .. 'hotbar.lua')
    if (text == st.text) and (st.S ~= nil) then return end
    local S = parse(text)
    if S == nil then
        st.err = (text == nil) and 'none' or 'bad'
        if text == nil then st.S, st.text = nil, nil end
        return
    end
    st.err, st.S, st.text = nil, S, text
end
-- a change: the file as it is now, changed by fn(S) (false: nothing to write), written whole; one undo step
local function edit(fn)
    local path = st.path .. 'hotbar.lua'
    local text = read(path)
    local S = parse(text)
    if S == nil then
        K.note('MeebUI\'s hotbar file did not read: nothing changed.', true)
        return
    end
    if fn(S) == false then return end
    local out = { HEAD }
    ser(S, '', out)
    out[#out + 1] = ';\n'
    local now = table.concat(out)
    if now == text then return end
    if not write_text(path, now) then
        K.note('MeebUI\'s hotbar file could not be written.', true)
        return
    end
    st.undo[#st.undo + 1] = { before = text, after = now }
    if #st.undo > 30 then table.remove(st.undo, 1) end
    st.S, st.text = S, now
end
-- (only while the file is still as this app wrote it: a change made in game since is never written over)
local function undo()
    local u = st.undo[#st.undo]
    if (u == nil) or (parse(u.before) == nil) then return end
    if read(st.path .. 'hotbar.lua') ~= u.after then
        st.undo = {}
        K.note('The bars changed in game since: undo there (/meebui hb undo).', true)
        return
    end
    table.remove(st.undo)
    if write_text(st.path .. 'hotbar.lua', u.before) then st.S, st.text = parse(u.before), u.before end
end

-- == MeebUI's layers (modules/hotbar.lua job_store, all_store, slot_raw, resolve) ==
local function deep_copy(t)
    if type(t) ~= 'table' then return t end
    local o = {}
    for k, v in pairs(t) do o[k] = deep_copy(v) end
    return o
end
-- palettes, the main job layer and pets belong to the main job ('WAR'); 'WAR/SAM' holds only its sub job slots
local function main_of(ctx) return string.match(tostring(ctx), '^([^/]+)') or tostring(ctx) end
local function has_sub(ctx) return string.find(tostring(ctx), '/', 1, true) ~= nil end
local function job_store(S, b, ctx)
    ctx = main_of(ctx)
    S.binds[ctx] = S.binds[ctx] or {}
    local id = tostring(b.id)
    local js = S.binds[ctx][id]
    if js == nil then
        js = { pal = 1, pals = { { name = 'Base', slots = {} } } }
        S.binds[ctx][id] = js
    end
    if (type(js.pals) ~= 'table') or (#js.pals == 0) then js.pals = { { name = 'Base', slots = {} } } end
    if (js.pal == nil) or (js.pals[js.pal] == nil) then js.pal = 1 end
    if type(js.slots) ~= 'table' then js.slots = {} end
    if type(js.pets) ~= 'table' then js.pets = {} end
    return js
end
local function job_read(S, b, ctx) -- as it is, nothing made (nil: none yet)
    ctx = main_of(ctx)
    return S.binds[ctx] and S.binds[ctx][tostring(b.id)]
end
local function sub_read(S, b, ctx)
    if not has_sub(ctx) then return nil end
    local ss = S.binds[ctx] and S.binds[ctx][tostring(b.id)]
    return (type(ss) == 'table') and ss or nil
end
local function layer_of(S, b, ctx, where, pal)
    if where == 'all' then
        S.binds.ALL = S.binds.ALL or {}
        local id = tostring(b.id)
        S.binds.ALL[id] = S.binds.ALL[id] or { slots = {} }
        return S.binds.ALL[id].slots
    end
    if (where == 'sub') and has_sub(ctx) then
        S.binds[ctx] = S.binds[ctx] or {}
        local id = tostring(b.id)
        local ss = S.binds[ctx][id]
        if type(ss) ~= 'table' then ss = { slots = {} }; S.binds[ctx][id] = ss end
        if type(ss.slots) ~= 'table' then ss.slots = {} end
        return ss.slots
    end
    local js = job_store(S, b, ctx)
    if where == 'job' then return js.slots end
    js.pals[pal] = js.pals[pal] or { name = 'Palette ' .. pal, slots = {} }
    js.pals[pal].slots = js.pals[pal].slots or {}
    return js.pals[pal].slots
end
local function slot_raw(S, b, ctx, pal, n)
    local key = tostring(n)
    local js = job_read(S, b, ctx)
    local p = js and (type(js.pals) == 'table') and js.pals[pal]
    local v = p and p.slots and p.slots[key]
    if v ~= nil then return v, 'pal' end
    local ss = sub_read(S, b, ctx)
    v = ss and (type(ss.slots) == 'table') and ss.slots[key]
    if v ~= nil then return v, 'sub' end
    v = js and js.slots and js.slots[key]
    if v ~= nil then return v, 'job' end
    local a = S.binds.ALL and S.binds.ALL[tostring(b.id)]
    v = a and a.slots and a.slots[key]
    if v ~= nil then return v, 'all' end
    return nil, nil
end
local function resolve(S, v)
    if (v ~= nil) and (v.macro ~= nil) then return (S.macros or {})[tostring(v.macro)] end
    return v
end

-- == what a slot shows ==
local function db() return K.db() or { spells = {}, abilities = {}, items = {}, strings = {}, spellByName = {},
    abilityByName = {}, itemByName = {} } end
local function line_action(l)
    local verb, rest = string.match(l, '^%s*(/%a+)%s+(.+)$')
    local kind = verb and VERB[string.lower(verb)]
    if kind == nil then return nil end
    local name = string.match(rest, '^"([^"]+)"') or string.match(rest, '^(.-)%s+<[^>]+>%s*$')
        or string.match(rest, '^(.-)%s*$')
    if (name == nil) or (name == '') then return nil end
    local D, low = db(), string.lower(name)
    local res
    if kind == 'ma' then res = D.spells[D.spellByName[low] or -1]
    elseif kind == 'item' then res = D.items[D.itemByName[low] or -1]
    else res = D.abilities[D.abilityByName[low] or -1] end
    if res == nil then return nil end
    if (kind == 'ja') and (res.Id < 0x200) then kind = 'ws' end
    return kind, res
end
local function meta(bd) -- kind, resource (a command: its last action line, as MeebUI)
    local D = db()
    if bd.kind == 'ma' then return 'ma', D.spells[bd.id or -1] end
    if (bd.kind == 'ja') or (bd.kind == 'ws') then return bd.kind, D.abilities[bd.id or -1] end
    if bd.kind == 'item' then return 'item', D.items[bd.id or -1] end
    local lines = bd.lines or {}
    for i = #lines, 1, -1 do
        local k, r = line_action(lines[i])
        if k ~= nil then return k, r end
    end
    return 'cmd', nil
end
local function name_of(r) return r and r.Name and r.Name[1] or nil end
-- a picture from MeebUI's icons: { id, w, h } and its art's part (96 px pack icons: above their label strip)
local function png(rel)
    local dir = st.path and string.gsub(st.path, '[^/]+/$', '') .. 'icons/' or nil
    if dir == nil then return nil end
    local t = T.Png(dir .. rel)
    if t == nil then return nil end
    local art = 1
    if t.w == 96 then art = (string.sub(rel, 1, 13) == 'weaponskills/') and (71 / 96) or (67 / 96) end
    return t, art
end
local function icon_of(kind, res, own)
    if (type(own) == 'string') and (own ~= '') then
        local id = string.match(own, '^item:(%d+)$')
        if id ~= nil then return T.Icon(tonumber(id)), 1 end
        local t, a = png(own)
        if t ~= nil then return t, a end
    end
    if res == nil then return png('misc/command.png') end
    if kind == 'ma' then return png(string.format('spells/%d.png', res.Index or -1)) end
    if kind == 'ws' then return png(string.format('weaponskills/%d.png', res.Id)) end
    if kind == 'ja' then
        local t, a = png(string.format('abilities/%d.png', res.Id - 0x200))
        if (t == nil) and ((res.RecastTimerId == 0) or (res.RecastTimerId == 254)) then return png('abilities/1hr.png') end
        return t, a
    end
    if kind == 'item' then return T.Icon(res.Id), 1 end
    return png('misc/command.png')
end
local P1, P2, U1, U2
local function draw_icon(dl, t, art, x, y, sz, dim)
    if (t == nil) or (T.Ref(t.id) == nil) then return false end
    art = art or 1
    P1.x, P1.y, P2.x, P2.y = x, y, x + sz, y + sz
    U1.x, U1.y, U2.x, U2.y = (1 - art) / 2, 0, (1 + art) / 2, art
    dl:AddImage(T.Ref(t.id), P1, P2, U1, U2, dim and 0x80FFFFFF or 0xFFFFFFFF)
    return true
end

-- == the character ==
local function player() return K.char().world.player or {} end
local function abbr(id)
    local n = db().strings['jobs.names_abbr']
    return (n ~= nil) and (id ~= nil) and (id ~= 0) and n[id] or nil
end
local function ctx_now(S)
    local p = player()
    local main = abbr(p.main) or 'NONE'
    local sub = abbr(p.sub)
    return sub and (main .. '/' .. sub) or main
end
-- a spell its jobs cast now: main job (level, or job points: taken as had), else sub job (MeebUI's spell_jobs,
-- without the buffs: SCH's addendum spells show)
local function spell_on_job(r)
    local lr, p = r.LevelRequired, player()
    if type(lr) ~= 'table' then return true end
    local jpm, main, sub = tonumber(r.JobPointMask) or 0, p.main or 0, p.sub or 0
    local mr = lr[main + 1]
    if (mr ~= nil) and (mr >= 0) then
        if bit.band(bit.rshift(jpm, main), 1) == 1 then return true end
        if (p.mainLevel or 0) >= mr then return true end
    end
    local sr = lr[sub + 1]
    return (bit.band(bit.rshift(jpm, sub), 1) == 0) and (sr ~= nil) and (sr >= 0) and ((p.subLevel or 0) >= sr)
end
-- a trust spell: magic type 8 (Trust; Windower ResourceExtractor MagicType, ISpell.Type), skill 0 (only trusts
-- have none), or castable by WAR at 1 (tHotBar's check: only trusts are)
local function is_trust(r)
    if (tonumber(r.Type) == 8) or (tonumber(r.Skill) == 0) then return true end
    local lr = r.LevelRequired
    return (type(lr) == 'table') and (lr[2] == 1)
end
local function default_target(kind, r)
    return (bit.band(tonumber(r.Targets) or 0, 0xFC) ~= 0) and '<t>' or '<me>'
end
local function has_targets() -- the game's data is new enough (DB_V 3: Targets)
    for _, r in pairs(db().abilities) do return r.Targets ~= nil end
    return false
end

-- the library: kind -> { { name, low, entry, kind, res, known } }, made again when the character or its data change
-- Job ability menu groups: each opens a list in the game's menu, not an ability to use (its own abilities are
-- listed). Same list as MeebUI's Bind window (modules/hbui.lua); Windower resources job_abilities.lua. Ready
-- (BST, 251) is left in there too: whether using it alone does anything is not checked yet.
local MENU_GROUP = { Stratagems = true, ['Phantom Roll'] = true, ['Quick Draw'] = true, Sambas = true, Waltzes = true,
    Jigs = true, Steps = true, ['Flourishes I'] = true, ['Flourishes II'] = true, ['Flourishes III'] = true,
    ['Rune Enchantment'] = true, Ward = true, Effusion = true, ['Blood Pact: Rage'] = true, ['Blood Pact: Ward'] = true }

local function build(kind)
    local D, p, w = db(), player(), K.char().world
    local out = {}
    local function add(name, entry, k, res, known, icon)
        out[#out + 1] = { name = name, low = string.lower(name), entry = entry, kind = k, res = res, known = known,
            icon = icon }
    end
    local function action(k, r)
        local nm = name_of(r)
        if (nm == nil) or (nm == '') or (nm == '.') then return end
        add(nm, { kind = k, id = (k == 'ma') and (r.Index or r.Id) or r.Id, name = nm, lines = { string.format('%s "%s" %s', CMD[k], nm,
            default_target(k, r)) } }, k, r, nil)
    end
    if kind == 'ma' then
        local seen = {}
        for _, r in pairs(D.spells) do
            local nm = name_of(r)
            if (nm ~= nil) and not seen[nm] then
                action('ma', r)
                seen[nm] = out[#out]
                out[#out].known = ((p.spells or {})[r.Index] == true) and spell_on_job(r)
                out[#out].sub = r.Skill
            end
            -- a name any trust spell has is a trust (Trust only, not in All), whichever id of it was listed
            if (nm ~= nil) and is_trust(r) then seen[nm].sub = 0 end
        end
    elseif (kind == 'ja') or (kind == 'ws') then
        local seen = {}
        for id, r in pairs(D.abilities) do
            local nm = name_of(r)
            local ws = id < 0x200
            if (nm ~= nil) and not MENU_GROUP[nm] -- (menu groups, not abilities)
                and not seen[nm] and (ws == (kind == 'ws')) and (id <= 0x600) then
                seen[nm] = true
                action(kind, r)
                out[#out].known = (p.abilities or {})[id] == true
                if ws then out[#out].sub = WS_SKILL[r.Id] end
            end
        end
    elseif kind == 'item' then
        local seen = {}
        for _, c in ipairs(CARRIED) do
            for _, it in pairs(((w.bags or {})[c] or {}).items or {}) do
                local r = D.items[it.Id]
                if (r ~= nil) and not seen[it.Id] then
                    seen[it.Id] = true
                    action('item', r)
                    out[#out].known = true
                end
            end
        end
    elseif kind == 'macro' then
        for id, m in pairs((st.S or {}).macros or {}) do
            add(tostring(m.name or ('Macro ' .. id)), { macro = tonumber(id) or id }, 'macro', nil, true, m.icon)
            out[#out].lines = m.lines
        end
    elseif kind == 'gs' then
        local modes = w.modes or {}
        for i, g in ipairs(GS) do
            local has = ((modes.toggles or {})[g[2]] ~= nil) or ((modes.cycles or {})[g[2]] ~= nil)
            add(g[3] .. '  /' .. g[1], { kind = 'cmd', name = g[3], lines = { '/' .. g[1] }, label = g[4] }, 'gs', nil,
                has)
            out[#out].order = i
        end
        table.sort(out, function(a, b) return a.order < b.order end)
        return out
    end
    table.sort(out, function(a, b) return a.low < b.low end)
    return out
end
local function list(kind)
    local c = K.char()
    local key = table.concat({ tostring(c), tostring(K.db()), tostring(c.world.player), tostring(c.world.modes),
        tostring(st.S) }, '|')
    if st.listKey ~= key then st.lists, st.listKey = {}, key end
    st.lists[kind] = st.lists[kind] or build(kind)
    return st.lists[kind]
end

-- == drawing ==
local function V(x, y) return C.ImVec2_Float(x, y) end
local function label_of(bd, kind, res)
    if (bd.label ~= nil) and (bd.label ~= '') then return bd.label end
    return ((kind ~= 'cmd') and name_of(res)) or bd.name or '?'
end
local function tip_entry(name, lines, extra)
    C.BeginTooltip()
    C.TextUnformatted(name)
    for _, l in ipairs(lines or {}) do C.TextDisabled('%s', l) end
    if extra then C.TextDisabled('%s', extra) end
    C.EndTooltip()
end

local PRI = { pal = 4, sub = 3, job = 2, all = 1 } -- which layer wins (MeebUI's slot_raw order; pets are MeebUI's)
-- a slot's entry in a layer over the edited one would hide it: that one is taken out, a move (MeebUI hbui U.put)
local function assign(b, n, entry)
    edit(function(S)
        for _, x in ipairs(S.bars) do
            if x.id == b.id then
                local _, where = slot_raw(S, x, st.ctx, st.pal, n)
                if (where ~= nil) and (where ~= st.layer) and (PRI[where] > PRI[st.layer]) then
                    layer_of(S, x, st.ctx, where, st.pal)[tostring(n)] = nil
                end
                layer_of(S, x, st.ctx, st.layer, st.pal)[tostring(n)] = deep_copy(entry)
                return true
            end
        end
        return false
    end)
end
local function clear(b, n, where)
    edit(function(S)
        for _, x in ipairs(S.bars) do
            if x.id == b.id then
                local t = layer_of(S, x, st.ctx, where, st.pal)
                if t[tostring(n)] == nil then return false end
                t[tostring(n)] = nil
                return true
            end
        end
        return false
    end)
end
local function swap(b, from, to) -- two slots of the chosen layer (what each shows from it)
    edit(function(S)
        for _, x in ipairs(S.bars) do
            if x.id == b.id then
                local t = layer_of(S, x, st.ctx, st.layer, st.pal)
                local a, z = t[tostring(from)], t[tostring(to)]
                if (a == nil) and (z == nil) then return false end
                t[tostring(from)], t[tostring(to)] = z, a
                return true
            end
        end
        return false
    end)
end

-- the palette shown on bar b for the job picked (MeebUI's js.pal at first; picked on its card after that)
local function pal_for(b)
    local key = main_of(st.ctx) .. '|' .. tostring(b.id)
    local p = st.palOf[key]
    if p == nil then
        local js = st.S and job_read(st.S, b, st.ctx)
        p = tonumber(js and js.pal) or 1
        st.palOf[key] = p
    end
    return p
end
-- slot `from` of bar fb and slot `to` of bar tb swap (the chosen layer, each bar's palette): a move when one is empty
local function swap2(fb, from, tb, to)
    edit(function(S)
        local xa, xz
        for _, x in ipairs(S.bars) do
            if x.id == fb.id then xa = x end
            if x.id == tb.id then xz = x end
        end
        if (xa == nil) or (xz == nil) then return false end
        local ta = layer_of(S, xa, st.ctx, st.layer, pal_for(xa))
        local tz = layer_of(S, xz, st.ctx, st.layer, pal_for(xz))
        local a, z = ta[tostring(from)], tz[tostring(to)]
        if (a == nil) and (z == nil) then return false end
        ta[tostring(from)], tz[tostring(to)] = z, a
        return true
    end)
end

-- == copies: a job's layout to another job, to / from another character, saved layouts (MeebUI's hotbar_jobs\:
-- the same files as its Hotbars page > Job layouts, so either side loads what the other saved) ==
local function walk_macros(t, fn)
    if type(t) ~= 'table' then return end
    if t.macro ~= nil then fn(t) end
    for _, v in pairs(t) do if type(v) == 'table' then walk_macros(v, fn) end end
end
-- a job's bars, their names and the shared macros they use (MeebUI's job_save)
local function job_pack(S, ctx)
    local out = { ctx = ctx, bars = {}, names = {}, macros = {} }
    local function take(t) walk_macros(t, function(v)
        local m = (S.macros or {})[tostring(v.macro)]
        if m ~= nil then out.macros[tostring(v.macro)] = deep_copy(m) end
    end) end
    for _, b in ipairs(S.bars) do
        local id = tostring(b.id)
        local js = S.binds and S.binds[ctx] and S.binds[ctx][id]
        if js ~= nil then
            out.bars[id] = deep_copy(js)
            out.names[id] = b.name
            take(js)
        end
        for k, bs in pairs(S.binds or {}) do -- its sub job layers (MeebUI's job_save: subs[SUB])
            local sub = (type(k) == 'string') and string.match(k, '^' .. ctx .. '/(.+)$')
            if (sub ~= nil) and (type(bs) == 'table') and (bs[id] ~= nil) then
                out.subs = out.subs or {}
                out.subs[sub] = out.subs[sub] or {}
                out.subs[sub][id] = deep_copy(bs[id])
                out.names[id] = b.name
                take(bs[id])
            end
        end
    end
    return out
end
-- into S's job ctx (MeebUI's job_load): bars by id, else by name; another file's macros as new ones here
local function job_unpack(S, t, ctx, sameFile)
    local remap = {}
    if not sameFile then
        S.macros = S.macros or {}
        for old, m in pairs(t.macros or {}) do
            local id = tonumber(S.next_macro) or 1
            while S.macros[tostring(id)] ~= nil do id = id + 1 end
            S.next_macro = id + 1
            local nm = deep_copy(m)
            nm.id = id
            S.macros[tostring(id)] = nm
            remap[tostring(old)] = id
        end
    end
    S.binds = S.binds or {}
    local function put(key, id, js)
        local bar = nil
        for _, b in ipairs(S.bars) do if tostring(b.id) == id then bar = b; break end end
        if bar == nil then
            for _, b in ipairs(S.bars) do if b.name == (t.names or {})[id] then bar = b; break end end
        end
        if bar == nil then return false end
        local c = deep_copy(js)
        if not sameFile then walk_macros(c, function(v) v.macro = remap[tostring(v.macro)] or v.macro end) end
        S.binds[key] = S.binds[key] or {}
        S.binds[key][tostring(bar.id)] = c
        return true
    end
    local n, miss = 0, {}
    for id, js in pairs(t.bars or {}) do
        if put(ctx, id, js) then n = n + 1 else miss[#miss + 1] = tostring((t.names or {})[id] or id) end
    end
    for sub, bs in pairs((type(t.subs) == 'table') and t.subs or {}) do
        for id, ss in pairs(bs) do put(ctx .. '/' .. sub, id, ss) end
    end
    return n, miss
end
local function job_has(S, ctx) return (S.binds ~= nil) and (S.binds[ctx] ~= nil) and (next(S.binds[ctx]) ~= nil) end
local function jobs_dir() return (string.match(st.path, '^(.*/)[^/]+/$') or st.path) .. 'hotbar_jobs/' end
local function job_file(ctx) return jobs_dir() .. (string.gsub(ctx, '[^%w]', '_')) .. '.lua' end
local function miss_words(miss)
    return (#miss > 0) and (' (no bar here for: ' .. table.concat(miss, ', ') .. ')') or ''
end
-- another character's hotbar.lua: read, changed by fn(S), written whole (hotbar.lua.bak: the file before)
local function edit_other(path, fn)
    local text = read(path)
    local S = parse(text)
    if S == nil then return false, 'its hotbar file did not read' end
    if fn(S) == false then return false, 'nothing to copy' end
    local out = { HEAD }
    ser(S, '', out)
    out[#out + 1] = ';\n'
    write_text(path .. '.bak', text)
    if not write_text(path, table.concat(out)) then return false, 'its hotbar file could not be written' end
    return true
end

-- a crossbar as MeebUI's Hotbars page adds one (modules/hotbar.lua new_cross: the same fields and defaults)
local function add_cross()
    edit(function(S)
        for _, b in ipairs(S.bars) do if b.cross then return false end end
        local id = tonumber(S.next_id) or 2
        for _, b in ipairs(S.bars) do if (tonumber(b.id) or 0) >= id then id = b.id + 1 end end
        S.bars[#S.bars + 1] = { id = id, name = 'Crossbar', on = true, cross = true, rows = 6, cols = 8, x = 600,
            y = 700, size = 44, gap = 4, scale = 1.0, device = 'xbox', dbl_tap = true, priority = true, tap = 0.4,
            inv_pass = true, idle = 'show', bind_hold = 1.0, map = {}, keys = {} }
        S.next_id = id + 1
        st.barId = id
        return true
    end)
end

-- slot n's key: its own (keys['n'], '' = none), else the bar's default rows when keyrows is on (MeebUI slot_key)
local function default_key(b, n)
    if b.cross or not b.keyrows then return '' end
    local r, c = math.floor((n - 1) / b.cols) + 1, (n - 1) % b.cols + 1
    if (PREFIX[r] == nil) or (COLKEY[c] == nil) then return '' end
    return PREFIX[r] .. COLKEY[c]
end
local function slot_key(b, n)
    if b.cross then return '' end
    local k = b.keys and b.keys[tostring(n)]
    if k ~= nil then return k end
    return default_key(b, n)
end
-- == Thorny's tHotBar / tCrossBar import (as MeebUI's modules/hbimport.lua) ==
-- Their bindings: config/addons/<addon>/<Name>_<id>/bindings/globals.lua (all jobs) and <JOB>.lua = { Default (the
-- job), Palettes = { { Name, Bindings } } }, written as 'return T{ ... }'. A binding is keyed by its hotkey ('1', '^1':
-- MeebUI's key syntax) or, tCrossBar, '<combo>:<button>' (LT RT LTRT RTLT LT2 RT2 = the crossbar's rows, buttons 1-8
-- its columns). Fields: ActionType (Ability / Weaponskill / Item: Id; Spell / Trust: Id = the spell's Index;
-- Command), Macro lines, Label, Image.
local TB_KIND = { Ability = 'ja', Weaponskill = 'ws', Spell = 'ma', Trust = 'ma', Item = 'item', Command = 'cmd' }
local TC_ROW = { LT = 1, RT = 2, LTRT = 3, RTLT = 4, LT2 = 5, RT2 = 6 }
local function tb_read(path)
    local text = read(path)
    local fn = text_chunk(text, '=' .. path)
    if fn == nil then return nil end
    setfenv(fn, { T = function(t) return t end })
    local ok, t = pcall(fn)
    return (ok and (type(t) == 'table')) and t or nil
end
local function tb_default_icon(e, img) -- tHotBar's own picture for the action: dropped, MeebUI picks its own
    if e.kind == 'ja' then return (img == string.format('abilities/%d.png', e.id - 0x200)) or (img == 'abilities/1hr.png') end
    if e.kind == 'ma' then return img == string.format('spells/%d.png', e.id) end
    if e.kind == 'ws' then return img == string.format('weaponskills/%d.png', e.id) end
    if e.kind == 'item' then return img == string.format('ITEM:%d', e.id) end
    return img == 'misc/command.png'
end
local function tb_entry(v)
    local kind = (type(v) == 'table') and TB_KIND[v.ActionType] or nil
    if kind == nil then return nil end
    local e = { kind = kind, lines = {} }
    for _, l in ipairs((type(v.Macro) == 'table') and v.Macro or {}) do
        if (type(l) == 'string') and string.match(l, '%S') then e.lines[#e.lines + 1] = l end
    end
    if #e.lines == 0 then return nil end
    if kind ~= 'cmd' then
        local D, id = db(), tonumber(v.Id)
        local res = (id == nil) and nil or ((kind == 'ma') and D.spells[id] or (kind == 'item') and D.items[id]
            or D.abilities[id])
        local nm = name_of(res)
        if (nm == nil) or (nm == '') then e.kind = 'cmd' else e.id, e.name = id, nm end
    end
    local label = ((type(v.Label) == 'string') and (v.Label ~= '')) and v.Label or nil
    if e.kind == 'cmd' then e.name = label or e.lines[1] end
    if (label ~= nil) and (label ~= e.name) then e.label = label end
    local img = (type(v.Image) == 'string') and v.Image or ''
    if (img ~= '') and not string.match(img, '^STATUS:') and not tb_default_icon(e, img) then
        local item = string.match(img, '^ITEM:(%d+)$')
        e.icon = item and ('item:' .. item) or img
    end
    return e
end
-- which: 'thotbar' | 'tcrossbar'. Their slots replace MeebUI's in the same place (one undo step). A job's layout
-- goes to that job and to each of its main/sub layouts made so far (Layouts per subjob: those are shown).
local function import_thorny(which)
    local cross = (which == 'tcrossbar')
    local addon = cross and 'tCrossBar' or 'tHotBar'
    local dir = string.gsub(st.path, 'config/addons/meebui/', 'config/addons/' .. addon .. '/', 1) .. 'bindings/'
    local msg
    edit(function(S)
        local where = {}
        for _, b in ipairs(S.bars) do
            if cross and b.cross and (where.cross == nil) then where.cross = b end
            if (not cross) and not b.cross then
                for n = 1, b.rows * b.cols do
                    local k = string.lower(slot_key(b, n))
                    if (k ~= '') and (where[k] == nil) then where[k] = { b, n } end
                end
            end
        end
        if cross and (where.cross == nil) then msg = 'Add a crossbar first.'; return false end
        local function spot(key)
            if type(key) ~= 'string' then return nil end
            if cross then
                local c, btn = string.match(key, '^(%w+):(%d+)$')
                local row, col = TC_ROW[c or ''], tonumber(btn)
                if (row == nil) or (col == nil) or (col < 1) or (col > 8) then return nil end
                return where.cross, (row - 1) * 8 + col
            end
            local w = where[string.lower(key)]
            if w == nil then return nil end
            return w[1], w[2]
        end
        local set, miss, files = 0, 0, {}
        local function put(slots_of, binds)
            if type(binds) ~= 'table' then return end
            for key, v in pairs(binds) do
                local b, n = spot(key)
                local e = (b ~= nil) and tb_entry(v) or nil
                if e ~= nil then
                    for _, slots in ipairs(slots_of(b)) do slots[tostring(n)] = deep_copy(e) end
                    set = set + 1
                else miss = miss + 1 end
            end
        end
        local g = tb_read(dir .. 'globals.lua')
        if g ~= nil then files[#files + 1] = 'all jobs'; put(function(b) return { layer_of(S, b, nil, 'all') } end, g) end
        for j = 1, 22 do
            local ab = abbr(j)
            local t = ab and tb_read(dir .. ab .. '.lua') or nil
            if t ~= nil then
                files[#files + 1] = ab
                local ctxs = { ab } -- the main job (sub job layers stay over it)
                put(function(b)
                    local out = {}
                    for _, c in ipairs(ctxs) do out[#out + 1] = job_store(S, b, c).slots end
                    return out
                end, t.Default)
                for _, p in ipairs((type(t.Palettes) == 'table') and t.Palettes or {}) do
                    local pname = ((type(p) == 'table') and (type(p.Name) == 'string') and (p.Name ~= '')) and p.Name or 'Base'
                    put(function(b)
                        local out = {}
                        for _, c in ipairs(ctxs) do
                            local js, found = job_store(S, b, c), nil
                            for _, q in ipairs(js.pals) do
                                if string.lower(tostring(q.name)) == string.lower(pname) then found = q; break end
                            end
                            if found == nil then
                                found = { name = pname, slots = {} }
                                js.pals[#js.pals + 1] = found
                            end
                            found.slots = found.slots or {}
                            out[#out + 1] = found.slots
                        end
                        return out
                    end, p.Bindings)
                end
            end
        end
        if #files == 0 then
            msg = string.format('No %s bindings for this character (looked in %s).', addon, dir)
            return false
        end
        msg = string.format('%s: %d slot(s) imported (%s)%s.%s', addon, set, table.concat(files, ', '),
            (miss > 0) and string.format(', %d left out (no MeebUI slot on that key)', miss) or '',
            (set > 0) and ' Undo puts back what they replaced.' or '')
        return set > 0
    end)
    if msg ~= nil then K.note(msg, string.match(msg, '^No ') ~= nil or string.match(msg, '^Add ') ~= nil) end
end
local function key_label(b, n, k)
    k = k or slot_key(b, n)
    if k == '' then return '' end
    local out = ''
    while (#k > 1) and (KEYSHOW[string.sub(k, 1, 1)] ~= nil) do
        out = out .. KEYSHOW[string.sub(k, 1, 1)]
        k = string.sub(k, 2)
    end
    return out .. string.upper(k)
end

-- == the picked slot: lines, target, label and key, as MeebUI's own slot panel (modules/hbui.lua draw_slot_panel) ==
local TARGETS = { '<t>', '<st>', '<me>', '<stpc>', '<stnpc>', '<bt>', '<stal>' } -- MeebUI hbui TARGETS
local MODS = { { '^', 'Ctrl' }, { '!', 'Alt' }, { '+', 'Shift' }, { '@', 'Win' } } -- MeebUI's capture order
local KEYS = {} -- only key names MeebUI (1-0 - =) and MeebSwap (F1-F12) already bind with
for _, k in ipairs(COLKEY) do KEYS[#KEYS + 1] = k end
for i = 1, 12 do KEYS[#KEYS + 1] = 'F' .. i end
local GS_KEYS = { F7 = 'wm', ['+F7'] = 'wm default', F9 = 'mset', ['^F9'] = 'tankset', ['!F9'] = 'wsset',
    F10 = 'def', ['!F10'] = 'kite', ['@F10'] = 'hoxne', ['+F11'] = 'nukeset', ['^F11'] = 'magset', ['!F11'] = 'burst',
    ['+F12'] = 'idleset', ['!F12'] = 'def off',
    ['^!@F12'] = 'lac reload' } -- MeebSwap's default Keybinds (common/gcruntime.lua; ^@!F12 there, in this order here)
local ed = nil -- the picked slot: { at, barId, n, where, lines, label, orig, kind, id, name, icon, macro }

local function ed_load(b, n)
    local v, where = slot_raw(st.S, b, st.ctx, st.pal, n)
    local bd = resolve(st.S, v)
    ed = { at = st.ctx .. '|' .. st.pal .. '|' .. b.id .. '|' .. n, barId = b.id, n = n, where = where,
        lines = ffi.new('char[4096]'), label = ffi.new('char[33]'), macro = v and v.macro }
    if bd ~= nil then
        ed.kind, ed.id, ed.name, ed.icon = bd.kind, bd.id, bd.name, bd.icon
        ed.orig = table.concat(bd.lines or {}, '\n')
        ffi.copy(ed.lines, string.sub(ed.orig, 1, 4095))
        ffi.copy(ed.label, string.sub(tostring(bd.label or ''), 1, 32))
    else
        ed.orig = ''
    end
end

-- what Save puts in (MeebUI hbui ed_entry): changed lines make it a command, named after its last action line
local function ed_entry()
    local text, lines = ffi.string(ed.lines), {}
    for l in string.gmatch(text, '[^\r\n]+') do if string.match(l, '%S') then lines[#lines + 1] = l end end
    if #lines == 0 then return nil end
    local lab = ffi.string(ed.label)
    local e = { kind = ed.kind, id = ed.id, name = ed.name, lines = lines, label = (lab ~= '') and lab or nil,
        icon = ed.icon }
    if (text ~= ed.orig) or (e.kind == nil) or (CMD[e.kind] == nil) then
        e.kind, e.id = 'cmd', nil
        local _, res = meta(e)
        e.name = name_of(res) or e.label or 'Command'
    end
    return e
end

local function set_key(b, n, k)
    edit(function(S)
        for _, x in ipairs(S.bars) do
            if x.id == b.id then
                x.keys = x.keys or {}
                local was = x.keys[tostring(n)]
                x.keys[tostring(n)] = (k ~= default_key(x, n)) and k or nil
                return was ~= x.keys[tostring(n)]
            end
        end
        return false
    end)
end

-- another slot MeebUI binds the same key on (it binds the first it meets: bars in order, slots in order)
local function key_clash(b, n, k)
    if k == '' then return nil end
    for _, x in ipairs(st.S.bars) do
        if x.on and not x.cross then
            for m = 1, (x.rows or 1) * (x.cols or 10) do
                if ((x.id ~= b.id) or (m ~= n)) and (slot_key(x, m) == k) then
                    return tostring(x.name or ('Bar ' .. x.id)) .. ' slot ' .. m
                end
            end
        end
    end
    return nil
end

local SZ = 56 -- a slot's size: set by draw_bar / draw_cross to fill the panel (52 to 96 / 56 to 84)
-- slot names cut to the slot's width: worked out once per name, size and font (not every frame)
local fitc, fitW, fitF = {}, 0, 0
local function fit_label(t)
    local w, f = SZ + 6, C.GetFontSize()
    if (w ~= fitW) or (f ~= fitF) then fitc, fitW, fitF = {}, w, f end
    local v = fitc[t]
    if v == nil then v = K.fit(t, w); fitc[t] = v end
    return v
end

local function draw_slot(P, dl, b, n, hint)
    local S = st.S
    local v, where = slot_raw(S, b, st.ctx, st.pal, n)
    local bd = resolve(S, v)
    local x, y = C.GetCursorScreenPos().x, C.GetCursorScreenPos().y
    C.InvisibleButton('##hbs' .. n, V(SZ, SZ + C.GetFontSize() + 3), 0) -- (its name under it, any font size)
    local hov = C.IsItemHovered(0)
    local mine = (where == st.layer)
    dl:AddRectFilled(V(x, y), V(x + SZ, y + SZ), K.u32(P.cell or P.panel, 1), 5, 0)
    if bd ~= nil then
        local kind, res = meta(bd)
        local t, art = icon_of(kind, res, bd.icon)
        if not draw_icon(dl, t, art, x + 4, y + 4, SZ - 8, not mine) then
            t, art = png('misc/command.png')
            if not draw_icon(dl, t, art, x + 4, y + 4, SZ - 8, not mine) then
                dl:AddText_Vec2(V(x + 6, y + (SZ - C.GetFontSize()) / 2), K.u32(P.dim), '/', nil)
            end
        end
        local lab = fit_label(label_of(bd, kind, res))
        dl:AddText_Vec2(V(x + (SZ - K.text_w(lab)) / 2, y + SZ + 1), K.u32(mine and P.text or P.dim), lab, nil)
        if v.macro ~= nil then dl:AddCircleFilled(V(x + SZ - 7, y + 7), 3.5, K.u32(P.ok), 10) end
    elseif hint ~= nil then
        dl:AddText_Vec2(V(x + (SZ - K.text_w(hint)) / 2, y + (SZ - C.GetFontSize()) / 2), K.u32(P.dim, 0.6), hint, nil)
        if hov and (st.pick == nil) and (st.drag == nil) and not C.IsMouseDragging(0, -1) then
            C.SetTooltip('%s', 'Empty. Drag an action here from the list on the right (or click one there, then here).')
        end
    end
    local key = key_label(b, n)
    if key ~= '' then
        dl:AddRectFilled(V(x + 2, y + 2), V(x + 6 + K.text_w(key), y + 18), K.u32(P.bg, 0.75), 3, 0)
        dl:AddText_Vec2(V(x + 4, y + 2), K.u32(P.text), key, nil)
    end
    local picked = (ed ~= nil) and (ed.barId == b.id) and (ed.n == n)
    local edge = ((hov and (st.pick ~= nil or st.drag ~= nil)) or picked) and P.sel or (mine and P.edge or P.btn)
    dl:AddRect(V(x, y), V(x + SZ, y + SZ), K.u32(edge), 5, 0, (hov or picked) and 2 or 1)
    -- a click with an action picked: it goes here; without one, the slot is picked for the editor below
    if C.IsItemClicked(0) then
        if st.pick ~= nil then
            assign(b, n, st.pick.entry)
            st.pick = nil
        end
        ed_load(b, n)
    end
    -- drag a slot (its own layer's) onto another: they swap
    if mine and C.BeginDragDropSource(0) then
        st.dragSlot, st.dragBar = n, b
        C.SetDragDropPayload('MEEBUI_SLOT', nil, 0, 0)
        C.TextUnformatted('Move ' .. tostring((bd or {}).name or ('slot ' .. n)))
        C.EndDragDropSource()
    end
    if C.BeginDragDropTarget() then
        if (C.AcceptDragDropPayload('MEEBUI_ENTRY', 0) ~= nil) and (st.drag ~= nil) then assign(b, n, st.drag.entry) end
        if (C.AcceptDragDropPayload('MEEBUI_SLOT', 0) ~= nil) and (st.dragSlot ~= nil) and (st.dragBar ~= nil)
            and ((st.dragSlot ~= n) or (st.dragBar.id ~= b.id)) then
            swap2(st.dragBar, st.dragSlot, b, n)
        end
        C.EndDragDropTarget()
    end
    if C.BeginPopupContextItem('##hbm' .. n, 1) then
        if bd == nil then
            C.TextDisabled('Empty.')
        else
            C.TextUnformatted(tostring(bd.name or '?'))
            C.Separator()
            if C.Selectable_Bool('Clear (from ' .. FROM[where] .. ')', false, 0, V(0, 0)) then clear(b, n, where) end
        end
        C.EndPopup()
    end
    if hov and (bd ~= nil) and not C.IsMouseDragging(0, -1) then
        tip_entry(tostring(bd.name or '?'), bd.lines, 'From ' .. FROM[where] .. ((v.macro ~= nil) and
            ' (a shared macro)' or '') .. (mine and '' or ': under it, the chosen layer is empty here'))
    end
end

-- Spells this app put in before 0.98.0.8 carry the spell's old recast id (ISpell.Id), not its index: MeebUI then shows
-- another spell's picture. Once per character, each such entry gets the index of the spell its name names.
local function fix_spell_ids()
    local D = K.db()
    if (D == nil) or (D.spellByName == nil) or (next(D.spells or {}) == nil) then return end
    st.fixed = st.fixed or {}
    if st.fixed[st.path] then return end
    st.fixed[st.path] = true
    local n = 0
    edit(function(S)
        local seen = {}
        local function walk(t)
            if seen[t] then return end
            seen[t] = true
            if (t.kind == 'ma') and (type(t.name) == 'string') and (type(t.id) == 'number') then
                local r = D.spells[t.id]
                if (r == nil) or (name_of(r) ~= t.name) then
                    local id = D.spellByName[string.lower(t.name)]
                    if (id ~= nil) and (id ~= t.id) then t.id, n = id, n + 1 end
                end
            end
            for _, v in pairs(t) do if type(v) == 'table' then walk(v) end end
        end
        walk(S)
        return n > 0
    end)
    if n > 0 then K.note(string.format('Hotbars: %d spell(s) put in by an older app now show their own picture (Undo puts'
        .. ' them back).', n), false) end
end

local function combo(id, preview, items, cur, width)
    C.SetNextItemWidth(width)
    local pick = nil
    if C.BeginCombo(id, preview, 0) then
        for i, it in ipairs(items) do
            if C.Selectable_Bool(it[2] .. '##' .. id .. i, it[1] == cur, 0, V(0, 0)) then pick = it[1] end
        end
        C.EndCombo()
    end
    return pick
end

-- a crossbar as MeebUI draws it: each trigger set a dpad diamond and a face diamond; L2 sets left, R2 sets right
local function draw_cross(P, dl, b)
    local face = FACE[b.device or 'xbox'] or FACE.xbox
    -- as big as the panel's width allows (the two sets side by side are 12 slots + 120 wide)
    SZ = math.max(56, math.min(84, math.floor((C.GetContentRegionAvail().x - 120) / 12)))
    local ox, oy = SZ + 6, math.floor(SZ * 0.72)   -- diamond centre -> slot, across and down (slots: SZ + a line)
    local dw, dh = 2 * ox + SZ, 2 * oy + SZ + C.GetFontSize() + 3 -- one diamond
    local sw = 2 * dw + 18                          -- one set: dpad + face
    local x0, y0 = C.GetCursorScreenPos().x, C.GetCursorScreenPos().y
    local fh = C.GetFontSize()
    for r = 0, 2 do
        for side = 0, 1 do
            local set = r * 2 + side + 1
            local hx, hy = x0 + side * (sw + 36), y0 + r * (dh + fh + 18)
            local t = SET_NAMES[set] or '?'
            dl:AddText_Vec2(V(hx + (sw - K.text_w(t)) / 2, hy), K.u32(P.text), t, nil)
            for cl = 0, 1 do
                local dx = hx + cl * (dw + 18)
                for k = 1, 4 do
                    local i = cl * 4 + k
                    C.SetCursorScreenPos(V(dx + XY[k][1] * ox, hy + fh + 6 + XY[k][2] * oy))
                    draw_slot(P, dl, b, (set - 1) * 8 + i, (cl == 0) and DPAD[k] or face[k])
                end
            end
        end
    end
    C.SetCursorScreenPos(V(x0, y0))
    C.Dummy(V(2 * sw + 36, 3 * (dh + fh + 18)))
end

local function draw_editor(P, b)
    local at = st.ctx .. '|' .. st.pal .. '|' .. b.id .. '|'
    if (ed == nil) or (string.sub(ed.at, 1, #at) ~= at) then
        ed = nil
        C.TextDisabled('%s', 'Click a slot to edit its lines, target, label and key.')
        return
    end
    local n = ed.n
    C.TextUnformatted('Slot ' .. n .. ((slot_key(b, n) ~= '') and (' (' .. key_label(b, n) .. ')') or ''))
    C.SameLine(0, 8)
    C.TextDisabled('%s', ed.where and ('from ' .. FROM[ed.where]) or 'empty: Save puts it in ' .. FROM[st.layer])
    local lw = K.text_w('Target') + 12
    local function row(name) C.AlignTextToFramePadding(); C.TextUnformatted(name); C.SameLine(lw, 0) end
    if ed.macro ~= nil then
        local m = (st.S.macros or {})[tostring(ed.macro)]
        C.TextUnformatted(m and ('Shared macro: ' .. tostring(m.name)) or 'This macro was deleted.')
        for _, l in ipairs((m and m.lines) or {}) do C.TextDisabled('  %s', l) end
        C.TextDisabled('%s', 'Shared macros are edited in game: /meebui > Hotbars.')
    else
        row('Lines')
        C.InputTextMultiline('##hbe_lines', ed.lines, 4096, V(-1, C.GetTextLineHeight() * 4 + 8), 0, nil, nil)
        K.tip('One command each. /wait 2 on its own line, or <wait 2> at the end of one, pauses.')
        row('Target')
        for i, t in ipairs(TARGETS) do
            if i > 1 then C.SameLine(0, 4) end
            if K.button(t .. '##hbe_t', P.btn) then
                -- the last line's trailing <target> (kept an action when nothing else changed): MeebUI's own
                local txt = ffi.string(ed.lines)
                local head, last = string.match(txt, '^(.*\n)([^\n]*)$')
                if last == nil then head, last = '', txt end
                local nl, cnt = string.gsub(last, '<%a+>(%s*)$', t .. '%1', 1)
                if (cnt == 0) and string.match(last, '%S') then nl = last .. ' ' .. t end
                local new = head .. nl
                if (ed.kind ~= 'cmd') and (CMD[ed.kind] ~= nil) and (txt == ed.orig) then ed.orig = new end
                ffi.copy(ed.lines, string.sub(new, 1, 4095))
            end
        end
        row('Label')
        C.SetNextItemWidth(200)
        C.InputTextWithHint('##hbe_label', 'its name', ed.label, 33, 0, nil, nil)
    end
    if not b.cross then
        local k = slot_key(b, n)
        local mods, base = {}, k
        while (#base > 1) and (KEYSHOW[string.sub(base, 1, 1)] ~= nil) do
            mods[string.sub(base, 1, 1)] = true
            base = string.sub(base, 2)
        end
        row('Key')
        local function put(pre, key)
            if key == '' then return set_key(b, n, '') end
            local p = ''
            for _, m in ipairs(MODS) do if pre[m[1]] then p = p .. m[1] end end
            set_key(b, n, p .. key)
        end
        for i, m in ipairs(MODS) do
            if i > 1 then C.SameLine(0, 4) end
            if K.button(m[2] .. '##hbe_m', mods[m[1]] and P.save or P.btn) and (base ~= '') then
                mods[m[1]] = not mods[m[1]] or nil
                put(mods, base)
            end
        end
        C.SameLine(0, 8)
        local items = { { '', 'none' } }
        for _, x in ipairs(KEYS) do items[#items + 1] = { x, x } end
        local pick = combo('##hbe_key', (base ~= '') and base or 'none', items, base, 80)
        if pick ~= nil then put(mods, pick) end
        local dk = default_key(b, n)
        if (dk ~= '') and (k ~= dk) then
            C.SameLine(0, 8)
            if K.button('Default (' .. key_label(b, n, dk) .. ')##hbe_kd', P.btn) then set_key(b, n, dk) end
        end
        local clash = key_clash(b, n, k)
        if clash or GS_KEYS[k] then
            C.SameLine(0, 8)
            C.TextColored(K.v4(P.warn), '%s', clash and ('also on ' .. clash) or ('MeebSwap binds it: /' .. GS_KEYS[k]))
        end
    end
    if ed.macro == nil then
        if K.button('Save##hbe_save', P.save) then
            local e = ed_entry()
            if e == nil then
                if ed.where ~= nil then clear(b, n, ed.where) end
            else
                edit(function(S)
                    for _, x in ipairs(S.bars) do
                        if x.id == b.id then
                            layer_of(S, x, st.ctx, ed.where or st.layer, st.pal)[tostring(n)] = e
                            return true
                        end
                    end
                    return false
                end)
            end
            ed_load(b, n)
        end
        K.tip('Into the layer it comes from (MeebUI reads it in a couple of seconds). No lines: the slot is cleared.')
        C.SameLine(0, 6)
        if K.button('Revert##hbe_rev', P.btn) then ed_load(b, n) end
    end
    if ed.where ~= nil then
        C.SameLine(0, 6)
        if K.button('Clear##hbe_clr', P.btn) then clear(b, n, ed.where); ed_load(b, n) end
    end
end

local function draw_bar(P, b)
    local dl = C.GetWindowDrawList()
    if b.cross then return draw_cross(P, dl, b) end
    local cols, rows = b.cols or 10, b.rows or 1
    -- the slots as wide as the panel allows (every bar is shown, one under another: the panel scrolls)
    local av = C.GetContentRegionAvail()
    SZ = math.max(52, math.min(96, math.floor((av.x - (cols - 1) * 8) / cols)))
    for r = 1, rows do
        for c = 1, cols do
            if c > 1 then C.SameLine(0, 8) end
            draw_slot(P, dl, b, (r - 1) * cols + c, '+')
        end
    end
end

local function draw_library(P)
    local room, used = C.GetContentRegionAvail().x, 0
    for i, k in ipairs(KINDS) do
        local bw = K.text_w(k[2]) + 16
        if (i > 1) and (used + 4 + bw <= room) then C.SameLine(0, 4); used = used + 4 else used = 0 end
        used = used + bw
        if K.button(k[2] .. '##hbk', (st.kind == k[1]) and P.save or P.btn) then st.kind = k[1] end
    end
    local subs, sub = SUBS[st.kind], st.sub[st.kind]
    if subs ~= nil then -- the second row: All, then the types this list has
        local L = list(st.kind)
        local hk = tostring(L) .. tostring(st.known[0])
        if st.hasKey ~= hk then -- (worked out again only when the list or Known only changes)
            st.hasKey, st.has = hk, {}
            for _, e in ipairs(L) do
                if (e.sub ~= nil) and ((not st.known[0]) or e.known) then st.has[e.sub] = true end
            end
        end
        local has = st.has
        if (sub ~= nil) and not has[sub] then sub = nil; st.sub[st.kind] = nil end -- (none left of it: all)
        used = 0
        for i, k in ipairs((next(has) ~= nil) and { { nil, 'All' }, unpack(subs) } or {}) do
            if (i == 1) or has[k[1]] then
                local bw = K.text_w(k[2]) + 16
                if (used > 0) and (used + 4 + bw <= room) then C.SameLine(0, 4); used = used + 4 else used = 0 end
                used = used + bw
                if K.button(k[2] .. '##hbs', (sub == k[1]) and P.save or P.btn) then st.sub[st.kind] = k[1]; sub = k[1] end
            end
        end
    end
    C.SetNextItemWidth(-(C.GetFrameHeight() + K.text_w('Known only') + 20)) -- (the checkbox whole beside it)
    C.InputTextWithHint('##hbfind', 'Find', st.find, 64, 0, nil, nil)
    C.SameLine(0, 8)
    C.Checkbox('Known only', st.known)
    K.tip('Spells learned that the jobs cast now, abilities the jobs have now, items carried, modes this job file has.')
    local find = string.lower(ffi.string(st.find))
    C.BeginChild_Str('##hblist', V(0, 0), 0, 0)
    local dl = C.GetWindowDrawList()
    local shown = 0
    for i, e in ipairs(list(st.kind)) do
        if ((not st.known[0]) or e.known) and ((sub == nil and not (e.kind == 'ma' and e.sub == 0)) or (e.sub == sub))
            and ((find == '') or (string.find(e.low, find, 1, true) ~= nil)) then
            shown = shown + 1
            local pos = C.GetCursorScreenPos()
            local px, py = pos.x, pos.y
            local picked = (st.pick ~= nil) and (st.pick.low == e.low) and (st.pick.kind == e.kind)
            local rowH = math.max(28, C.GetFontSize() + 8)
            if C.Selectable_Bool('##hbe' .. i, picked, 0, V(0, rowH)) then
                if picked then st.pick = nil else st.pick = e end
            end
            if C.BeginDragDropSource(0) then
                st.drag = e
                C.SetDragDropPayload('MEEBUI_ENTRY', nil, 0, 0)
                C.TextUnformatted(e.name)
                C.EndDragDropSource()
            end
            if C.IsItemHovered(0) and not C.IsMouseDragging(0, -1) then
                tip_entry(e.name, e.entry.lines or e.lines, (not e.known) and 'Not known on these jobs now.' or nil)
            end
            local t, art = icon_of(e.kind, e.res, e.icon)
            if (e.kind == 'macro') and (t == nil) then t, art = png('misc/command.png') end
            draw_icon(dl, t, art, px + 2, py + (rowH - 24) / 2, 24, not e.known)
            dl:AddText_Vec2(V(px + 34, py + (rowH - C.GetFontSize()) / 2), K.u32(e.known and P.text or P.dim), e.name, nil)
        end
    end
    if shown == 0 then
        C.PushTextWrapPos(0)
        local all = 0 -- (any at all in this list and row, known or not)
        if find == '' then
            for _, e in ipairs(list(st.kind)) do
                if (sub == nil and not (e.kind == 'ma' and e.sub == 0)) or (e.sub == sub) then all = all + 1; break end
            end
        end
        C.TextDisabled('%s', (find ~= '') and ('Nothing matches "' .. find .. '".')
            or ((st.known[0] and all > 0) and ('None known on ' .. tostring(st.ctx or 'this job')
                .. ' now. Untick Known only to see them all.') or 'Nothing here.'))
        C.PopTextWrapPos()
    end
    C.EndChild()
end

-- the bars and the library each on a panel (the theme's panel colour, rounded, an edge), as the app's cards
-- (never under 85% solid here: the slots and names must read over a backdrop, whatever Home's Panels slider says)
-- the tools row: a caption in the dim colour, and a thin upright line between groups
local function caption(t) C.AlignTextToFramePadding(); C.TextDisabled('%s', t) end
local function group_gap(P)
    C.SameLine(0, 10)
    local p, h = C.GetCursorScreenPos(), C.GetFrameHeight()
    C.GetWindowDrawList():AddLine(V(p.x, p.y + 3), V(p.x, p.y + h - 3), K.u32(P.edge), 1)
    C.Dummy(V(1, h))
    C.SameLine(0, 10)
end

local function panel_a() return math.max(0.85, K.panel_alpha and K.panel_alpha() or 1) end
local function panel_begin(P, id, size, flags, cflags)
    C.PushStyleColor_Vec4(C.ImGuiCol_ChildBg, K.v4({ P.panel[1], P.panel[2], P.panel[3], panel_a() }))
    C.PushStyleColor_Vec4(C.ImGuiCol_Border, K.v4(P.edge or P.btn))
    C.PushStyleVar_Float(C.ImGuiStyleVar_ChildRounding, 8)
    C.PushStyleVar_Vec2(C.ImGuiStyleVar_WindowPadding, V(10, 8))
    C.BeginChild_Str(id, size, bit.bor(C.ImGuiChildFlags_Borders or C.ImGuiChildFlags_Border or 1, cflags or 0), flags)
    C.PopStyleVar(2)
    C.PopStyleColor(2)
end

-- a bar's palette: copy it, rename it, delete it (in the bar's ID scope: one popup a bar)
function HB.pal_menu(P, b)
    if not C.BeginPopup('##hbpalmenu', 0) then return end
    local p, key = pal_for(b), main_of(st.ctx) .. '|' .. tostring(b.id)
    local function with_js(fn)
        edit(function(S)
            for _, x in ipairs(S.bars) do
                if x.id == b.id then return fn(job_store(S, x, st.ctx)) end
            end
            return false
        end)
    end
    if C.Selectable_Bool('Copy this palette (a new one, the same slots)##hbpc', false, 0, V(0, 0)) then
        with_js(function(js)
            local src = js.pals[p] or { name = 'Base', slots = {} }
            local c = deep_copy(src)
            c.name = string.sub(tostring(src.name or 'Palette') .. ' copy', 1, 32)
            js.pals[#js.pals + 1] = c
            st.palOf[key] = #js.pals
            return true
        end)
        C.CloseCurrentPopup()
    end
    C.SetNextItemWidth(180)
    C.InputTextWithHint('##hbpn', 'its name', st.palName, 33, 0, nil, nil)
    C.SameLine(0, 6)
    if K.button('Rename##hbpr', P.btn, nil, true) and (ffi.string(st.palName) ~= '') then
        local nm = ffi.string(st.palName)
        with_js(function(js)
            if js.pals[p] == nil then return false end
            js.pals[p].name = nm
            return true
        end)
        C.CloseCurrentPopup()
    end
    local js = job_read(st.S, b, st.ctx)
    if (js ~= nil) and (type(js.pals) == 'table') and (#js.pals > 1) then
        if st.ask ~= ('del' .. b.id) then
            if C.Selectable_Bool('Delete this palette...##hbpd', false, 1, V(0, 0)) then st.ask = 'del' .. b.id end
        else
            C.TextColored(K.v4(P.warn), '%s', 'Delete it? (Undo puts it back)')
            if K.button('Yes, delete##hbpdy', P.btn, nil, true) then
                with_js(function(j)
                    if (j.pals[p] == nil) or (#j.pals < 2) then return false end
                    table.remove(j.pals, p)
                    if j.pal == p then j.pal = 1 elseif (tonumber(j.pal) or 1) > p then j.pal = j.pal - 1 end
                    return true
                end)
                st.palOf[key], st.ask = 1, nil
                C.CloseCurrentPopup()
            end
            C.SameLine(0, 6)
            if K.button('Cancel##hbpdn', P.btn, nil, true) then st.ask = nil end
        end
    end
    C.EndPopup()
end

-- == Share with friends (hbshare.lua, the same as MeebUI's): a text to paste or a .txt in
-- config\addons\meebui\hotbar_share\ (MeebUI's Hotbars page > Share with friends reads the same) ==
local function share_dir() return (string.match(st.path, '^(.*/)[^/]+/$') or st.path) .. 'hotbar_share/' end
local function share_env()
    local D, p = db(), player()
    local n = D.strings['jobs.names_abbr'] or {}
    return {
        spell = function(i) return D.spells[i] end,
        ability = function(i) return D.abilities[i] end,
        item = function(i) return D.items[i] end,
        learned = (type(p.spells) == 'table') and function(i) return p.spells[i] == true end or nil,
        has_ability = (type(p.abilities) == 'table') and function(i) return p.abilities[i] == true end or nil,
        job_id = function(ab) for id, a in pairs(n) do if a == ab then return tonumber(id) end end return nil end,
        main = abbr(p.main), sub = abbr(p.sub),
    }
end
local function share_popup_part(P, S, ctx)
    local sh = st.share
    C.Separator()
    C.TextDisabled('%s', 'Share with friends (a text to paste, or a file; MeebUI\'s Hotbars page reads the same)')
    local ch = share.choices(S, ctx)
    if sh.pick > #ch then sh.pick = 1 end
    local items = {}
    for i, c in ipairs(ch) do items[i] = { i, c[1] } end
    local pk = combo('##hbshwhat', ch[sh.pick][1], items, sh.pick, 360)
    if pk then sh.pick = pk end
    K.tip('This main job\'s whole layout (every bar), or one bar\'s palette or layer. Actions go by their id, so any'
        .. ' character reads them; shared macros go with them.')
    local h = (K.char() or { world = {} }).world.hello or {}
    local function out(to_file)
        local Pk, why = share.pack(S, ch[sh.pick][2], h.char and tostring(h.char) or nil)
        if Pk == nil then K.note('Hotbars: ' .. why, true); return end
        local text = share.encode(Pk)
        if not to_file then
            love.system.setClipboardText(text)
            K.note(string.format('Hotbars: share copied (%d letters): paste it to a friend.', #text), false)
            return
        end
        if not fs.exists(share_dir()) then fs.create_directory(share_dir()) end
        local name = share.file_name(Pk, (Pk.by and (Pk.by .. ' ') or '') .. ch[sh.pick][1])
        local ok = write_text(share_dir() .. name, text .. '\n')
        sh.files = nil
        K.note(ok and ('Hotbars: saved hotbar_share/' .. name .. ': send the file; they put it in the same folder.')
            or ('Hotbars: could not write ' .. share_dir() .. name), not ok)
    end
    C.SameLine(0, 6)
    if K.button('Copy text##hbshc', P.save, nil, true) then out(false) end
    K.tip('Copies a text (starts ' .. share.TAG .. ') to paste in chat, Discord ...')
    C.SameLine(0, 6)
    if K.button('Save file##hbshf', P.btn, nil, true) then out(true) end
    K.tip('A .txt in config\\addons\\meebui\\hotbar_share\\.')
    local function look(text)
        local Pk, why = share.decode(text)
        sh.P = Pk
        sh.msg = (Pk == nil) and why or (share.describe(Pk) .. '. ' .. share.report(share.plan(S, Pk, share_env()), false, false))
    end
    C.AlignTextToFramePadding()
    C.TextUnformatted('Import')
    C.SameLine(0, 6)
    if K.button('Paste##hbshp', P.btn, nil, true) then look(love.system.getClipboardText() or '') end
    K.tip('Reads a share text you copied. Shows what it holds first; nothing changes until Import.')
    local tnow = love.timer.getTime()
    if (sh.files == nil) or (tnow - (sh.filesAt or 0) > 2) then
        sh.files, sh.filesAt = (fs.exists(share_dir()) and fs.get_directory(share_dir(), '%.txt$')) or {}, tnow
        table.sort(sh.files)
    end
    for i, f in ipairs(sh.files) do
        C.SameLine(0, 6)
        if K.button((string.gsub(f, '%.txt$', '')) .. '##hbshl' .. i, P.btn, nil, true) then look(read(share_dir() .. f)) end
    end
    if sh.msg ~= nil then
        C.PushTextWrapPos(C.GetCursorPosX() + 520)
        C.TextUnformatted(sh.msg)
        C.PopTextWrapPos()
    end
    if sh.P ~= nil then
        C.Checkbox('Leave out what this character can\'t use##hbshd', sh.drop)
        K.tip('Spells not learned or not castable by that job; job abilities the job does not have (checked only while'
            .. ' the character is on that job in game). Off: they go in greyed.')
        C.SameLine(0, 12)
        if K.button('Import##hbshi', P.save, nil, true) then
            local Pk, drop, msg = sh.P, sh.drop[0], nil
            edit(function(S2)
                local R = share.plan(S2, Pk, share_env())
                local n = share.apply(S2, R, drop)
                msg = share.describe(Pk) .. ': ' .. share.report(R, drop, true)
                return n > 0
            end)
            sh.P, sh.msg = nil, msg
            if msg ~= nil then K.note('Hotbars: ' .. msg .. ' Undo puts back what was here.', false) end
        end
        C.SameLine(0, 6)
        if K.button('Cancel##hbshx', P.btn, nil, true) then sh.P, sh.msg = nil, nil end
    end
end

-- Copy, save, load: this job's layout to another job, to / from another character, saved layouts
function HB.copy_popup(P, S)
    if not C.BeginPopup('##hbcopyp', 0) then return end
    local ctx = main_of(st.ctx)
    local has = job_has(S, ctx)
    C.TextUnformatted('Layout of ' .. ctx .. ' (every bar, its palettes, its sub job layers and the shared macros they use)')
    if not has then C.TextDisabled('%s', 'Nothing on ' .. ctx .. ' yet: copy or load one into it below.') end
    -- another main job of this character (with its sub job layers)
    C.Separator()
    C.TextDisabled('%s', 'Another job, this character')
    C.SetNextItemWidth(110)
    C.InputTextWithHint('##hbtojob', 'e.g. COR', st.toJob, 16, 0, nil, nil)
    for k in pairs(S.binds or {}) do
        if (k ~= 'ALL') and (k ~= ctx) and not has_sub(k) then
            C.SameLine(0, 4)
            if K.button(k .. '##hbjob_' .. k, P.btn) then ffi.copy(st.toJob, string.sub(k, 1, 15)) end
        end
    end
    local to = string.upper((string.gsub(ffi.string(st.toJob), '%s', '')))
    local okJob = string.match(to, '^%u%u%u$') and (to ~= ctx)
    if okJob then
        if has and K.button('Copy ' .. ctx .. ' to ' .. to .. '##hbcj1', P.save, nil, true) then
            edit(function(S2) return job_unpack(S2, job_pack(S2, ctx), to, true) > 0 end)
            K.note('Hotbars: ' .. ctx .. ' copied to ' .. to .. ' (Undo puts ' .. to .. ' back).', false)
        end
        if job_has(S, to) then
            C.SameLine(0, 6)
            if K.button('Copy ' .. to .. ' into ' .. ctx .. '##hbcj2', P.btn, nil, true) then
                edit(function(S2) return job_unpack(S2, job_pack(S2, to), ctx, true) > 0 end)
                K.note('Hotbars: ' .. to .. ' copied into ' .. ctx .. ' (Undo puts it back).', false)
            end
        end
    else
        C.TextDisabled('%s', 'A main job as MeebUI names it: WAR (its sub job layers go with it).')
    end
    -- the other characters (their own files; hotbar.lua.bak beside each: the file before)
    local others = {}
    for _, o in ipairs(K.chars and K.chars() or {}) do
        local path = file_of(o.c)
        if (path ~= nil) and (path ~= st.path) then others[#others + 1] = { name = o.name, path = path } end
    end
    if #others > 0 then
        C.Separator()
        C.TextDisabled('%s', 'Another character (' .. ctx .. ' to ' .. ctx .. ')')
        for i, o in ipairs(others) do
            C.AlignTextToFramePadding()
            C.TextUnformatted(o.name)
            C.SameLine(140, 0)
            if has and K.button('Copy to ' .. o.name .. '##hbco' .. i, P.btn, nil, true) then
                local pack = job_pack(S, ctx)
                local n, miss = 0, {}
                local ok, err = edit_other(o.path .. 'hotbar.lua', function(T)
                    n, miss = job_unpack(T, pack, ctx, false)
                    return n > 0
                end)
                K.note(ok and ('Hotbars: ' .. ctx .. ' copied to ' .. o.name .. ' (' .. n .. ' bar(s))' .. miss_words(miss)
                    .. '; its file before: hotbar.lua.bak.') or ('Hotbars: not copied to ' .. o.name .. ': ' .. err .. '.'),
                    not ok)
            end
            C.SameLine(0, 6)
            if K.button('Copy from ' .. o.name .. '##hbcf' .. i, P.btn, nil, true) then
                local T = parse(read(o.path .. 'hotbar.lua'))
                if (T == nil) or not job_has(T, ctx) then
                    K.note('Hotbars: ' .. o.name .. ' has no ' .. ctx .. ' layout.', true)
                else
                    local pack, n, miss = job_pack(T, ctx), 0, {}
                    edit(function(S2) n, miss = job_unpack(S2, pack, ctx, false); return n > 0 end)
                    K.note('Hotbars: ' .. o.name .. '\'s ' .. ctx .. ' copied here' .. miss_words(miss) .. ' (Undo puts'
                        .. ' it back).', false)
                end
            end
        end
    end
    -- saved layouts: config\addons\meebui\hotbar_jobs\ (MeebUI's Hotbars page > Job layouts reads the same)
    C.Separator()
    C.TextDisabled('%s', 'Saved layouts (any character, also MeebUI\'s Hotbars page > Job layouts)')
    if has and K.button('Save ' .. ctx .. ' layout##hbsv', P.save, nil, true) then
        local pack = job_pack(S, ctx)
        local h = (K.char() or { world = {} }).world.hello or {}
        pack.by, pack.at = tostring(h.char or '?'), os.time()
        local dir = jobs_dir()
        if not fs.exists(dir) then fs.create_directory(dir) end
        local out = { '-- MeebUI saved job layout (written by MeebSwap\'s app: Hotbars > Copy, save, load)\nreturn ' }
        ser(pack, '', out)
        out[#out + 1] = ';\n'
        local ok = write_text(job_file(ctx), table.concat(out))
        st.saved = nil
        K.note(ok and ('Hotbars: ' .. ctx .. ' layout saved: any character loads it here or in game.')
            or ('Hotbars: could not write ' .. job_file(ctx)), not ok)
    end
    -- (read again once a second while this is open)
    local tnow = love.timer.getTime()
    if (st.saved == nil) or (tnow - (st.savedAt or 0) > 1) then
        st.saved, st.savedAt = {}, tnow
        for _, f in ipairs(fs.exists(jobs_dir()) and fs.get_directory(jobs_dir(), '%.lua$') or {}) do
            local t = parse(read(jobs_dir() .. f))
            if t ~= nil then st.saved[#st.saved + 1] = t end
        end
        table.sort(st.saved, function(a, b) return tostring(a.ctx) < tostring(b.ctx) end)
    end
    local saved = st.saved
    for i, t in ipairs(saved) do
        if K.button('Load ' .. tostring(t.ctx) .. ((t.ctx ~= ctx) and (' into ' .. ctx) or '') .. '##hbld' .. i, P.btn,
            nil, true) then
            local n, miss = 0, {}
            edit(function(S2) n, miss = job_unpack(S2, t, ctx, false); return n > 0 end)
            K.note('Hotbars: saved ' .. tostring(t.ctx) .. ' layout loaded on ' .. ctx .. miss_words(miss) .. ' (Undo puts'
                .. ' it back).', false)
        end
        K.tip('Saved by ' .. tostring(t.by or '?') .. ((tonumber(t.at) ~= nil) and (', ' .. os.date('%Y-%m-%d %H:%M',
            tonumber(t.at))) or '') .. '. Replaces ' .. ctx .. '\'s bars that it has.')
    end
    if #saved == 0 then C.TextDisabled('%s', 'None saved yet.') end
    share_popup_part(P, S, ctx)
    C.EndPopup()
end

function HB.Draw(P)
    if not st.open then return end
    local c = K.char()
    local x, y, w, h = K.fill()
    C.SetNextWindowPos(V(x, y), 0, V(0, 0))
    C.SetNextWindowSize(V(w, h), 0)
    C.PushStyleColor_Vec4(C.ImGuiCol_WindowBg, K.v4({ P.bg[1], P.bg[2], P.bg[3], K.bg_alpha and K.bg_alpha() or 1 }))
    C.Begin('##meebui_hotbars', nil, bit.bor(C.ImGuiWindowFlags_NoTitleBar, C.ImGuiWindowFlags_NoResize,
        C.ImGuiWindowFlags_NoMove, C.ImGuiWindowFlags_NoSavedSettings, C.ImGuiWindowFlags_NoCollapse))
    P1, P2, U1, U2 = V(0, 0), V(0, 0), V(0, 0), V(0, 0)
    local path = file_of(c)
    if path ~= st.path then -- another character: its own job, bar and palette, not the last one's
        st.path, st.S, st.text, st.undo, st.readAt, st.pick = path, nil, nil, {}, -10, nil
        st.ctx, st.ctxPicked, st.barId, st.pal, st.palFor, st.palOf, st.saved = nil, false, nil, 1, nil, {}, nil
        st.share.P, st.share.msg, st.share.files = nil, nil, nil
    end
    if path ~= nil then reread(false) end
    if (path ~= nil) and (st.S ~= nil) then fix_spell_ids() end
    local S = st.S
    if path == nil then
        C.TextDisabled('%s', 'No character: its game connects by itself.')
    elseif S == nil then
        C.TextUnformatted((st.err == 'bad') and 'MeebUI\'s hotbar file does not read (being written?): trying again.'
            or 'No MeebUI hotbars for this character yet: log in with MeebUI loaded once.')
        C.TextDisabled('%s', path .. 'hotbar.lua')
    elseif not has_targets() then
        C.TextUnformatted('The game\'s data is from an older MeebSwap: with this character\'s game running, it makes'
            .. ' it again (a few seconds).')
    else
        -- the job (layout), the bar, the layer edited
        local now = ctx_now(S)
        if not st.ctxPicked then st.ctx = now end -- follows the game's job until one is picked here
        local ctxs, seen = { { now, now .. ' (now)' } }, { [now] = true }
        for k in pairs(S.binds or {}) do
            if (k ~= 'ALL') and not seen[k] then ctxs[#ctxs + 1] = { k, k }; seen[k] = true end
        end
        if not seen[st.ctx] then ctxs[#ctxs + 1] = { st.ctx, st.ctx } end
        panel_begin(P, '##hbtools', V(0, 0), 0, C.ImGuiChildFlags_AutoResizeY or 32)
        caption('Job')
        C.SameLine(0, 6)
        local pick = combo('##hbctx', st.ctx, ctxs, st.ctx, 120)
        if pick then st.ctx, st.ctxPicked, st.palFor = pick, pick ~= now, nil end
        group_gap(P)
        caption('Edits')
        if (st.layer == 'sub') and not has_sub(st.ctx) then st.layer = 'job' end
        for _, l in ipairs(LAYERS) do
            if (l[1] ~= 'sub') or has_sub(st.ctx) then
                C.SameLine(0, 6)
                local nm = (l[1] == 'sub') and ('Sub job (' .. st.ctx .. ')') or (l[1] == 'job') and ('Main job ('
                    .. main_of(st.ctx) .. ')') or l[2]
                if K.button(nm .. '##hbl' .. l[1], (st.layer == l[1]) and P.save or P.btn, nil, true) then st.layer = l[1] end
            end
        end
        K.tip('Where a change goes. A slot shows its palette\'s action, else the sub job\'s (this main/sub only), else'
            .. ' the main job\'s (every subjob), else all jobs\' (MeebUI\'s layers); dimmed: it comes from under the'
            .. ' chosen one. Palettes belong to the main job.')
        group_gap(P)
        if K.button(string.format('Undo (%d)##hbundo', #st.undo), P.btn, nil, true) and (#st.undo > 0) then undo() end
        K.tip('Puts back the file as it was before this app\'s last change (in game: /meebui hb undo).')
        C.SameLine(0, 16)
        if K.button('Copy, save, load##hbcopy', P.save, nil, true) then C.OpenPopup_Str('##hbcopyp', 0) end
        K.tip('This job\'s layout to another job (another subjob), to or from another character, or saved for any'
            .. ' character to load (the same saved layouts as MeebUI\'s Hotbars page > Job layouts); share it with friends.')
        local hasCross = false
        for _, b in ipairs(S.bars) do if b.cross then hasCross = true end end
        if not hasCross then
            C.SameLine(0, 16)
            if K.button('Add crossbar##hbaddx', P.btn, nil, true) then add_cross() end
            K.tip('A controller crossbar (6 trigger sets x 8 buttons), as MeebUI\'s Hotbars page adds it. Its'
                .. ' controller and buttons are set in game: /meebui > Hotbars > Crossbar.')
        end
        group_gap(P)
        caption('Import')
        for _, w in ipairs({ { 'thotbar', 'tHotBar' }, { 'tcrossbar', 'tCrossBar' } }) do
            C.SameLine(0, 6)
            if K.button(w[2] .. '##hbimp' .. w[1], P.btn, nil, true) then import_thorny(w[1]) end
            K.tip('Thorny\'s ' .. w[2] .. ' bindings for this character (all jobs and each job, with their palettes)'
                .. ' into these bars, on the same keys' .. ((w[1] == 'tcrossbar') and ' (the crossbar)' or '')
                .. '. They replace what is there; Undo puts it back.')
        end
        HB.copy_popup(P, S)
        C.EndChild()
        C.Dummy(V(0, 2))
        local libW = math.min(380, math.max(280, w * 0.3))
        panel_begin(P, '##hbbars', V(w - libW - 24, 0), 0)
        C.PushTextWrapPos(0)
        C.TextDisabled('%s', (st.pick ~= nil) and ('Picked: ' .. st.pick.name .. '. Click a slot to put it there.')
            or 'Drag an action onto a slot (or click it, then a slot). Drag a slot onto another (any bar): they swap.'
            .. ' Right-click: clear. MeebUI reads each change in a couple of seconds.')
        C.PopTextWrapPos()
        -- every bar, one under another, each on its own card with its palette
        local edBar = nil
        for _, b in ipairs(S.bars) do
            C.PushID_Int(tonumber(b.id) or 0)
            C.Dummy(V(0, 4))
            C.AlignTextToFramePadding()
            C.TextColored(K.v4(P.sel), '%s', tostring(b.name or ('Bar ' .. b.id)))
            C.SameLine(0, 8)
            C.TextDisabled('%s', (b.on == false) and 'off in game' or (b.cross and 'crossbar'
                or string.format('%d x %d', b.rows or 1, b.cols or 10)))
            local js = job_read(S, b, st.ctx)
            local pals = {}
            for i, pp in ipairs((js and js.pals) or { { name = 'Base' } }) do pals[i] = { i, tostring(pp.name or i) } end
            local key = st.ctx .. '|' .. tostring(b.id)
            if pal_for(b) > #pals then st.palOf[key] = 1 end
            C.SameLine(0, 16)
            C.TextUnformatted('Palette')
            C.SameLine(0, 6)
            local pk = combo('##hbpal', pals[pal_for(b)][2], pals, pal_for(b), 130)
            if pk then st.palOf[key] = pk end
            K.tip('The palette shown and edited on this bar (first: the one the game has on it now).')
            C.SameLine(0, 6)
            if K.button('...##hbpalm', P.btn, nil, true) then
                st.palMenu = b.id
                ffi.copy(st.palName, string.sub(pals[pal_for(b)][2], 1, 32))
                C.OpenPopup_Str('##hbpalmenu', 0)
            end
            K.tip('This palette: copy it (a new one to change a little, e.g. for another subjob), rename or delete it.')
            HB.pal_menu(P, b)
            st.pal = pal_for(b)
            draw_bar(P, b)
            if (ed ~= nil) and (ed.barId == b.id) then edBar = b end
            C.PopID()
        end
        C.Separator()
        if edBar ~= nil then st.pal = pal_for(edBar) end
        if (edBar or S.bars[1]) ~= nil then draw_editor(P, edBar or S.bars[1]) end
        C.EndChild()
        C.SameLine(0, 12)
        panel_begin(P, '##hblib', V(libW, 0), 0)
        draw_library(P)
        C.EndChild()
    end
    -- (a drop arrives the frame after the button is let go: the dragged entry is kept until then)
    if not C.IsMouseDown(0) and (C.GetDragDropPayload() == nil) then st.drag, st.dragSlot, st.dragBar = nil, nil, nil end
    C.End()
    C.PopStyleColor(1)
end

return HB
