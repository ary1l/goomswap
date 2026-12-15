local gcdisplay = {}

local imgui = require('imgui')
local function say(msg) print(chat.header('MeebSwap'):append(chat.message(msg))) end
local function err(msg) print(chat.header('MeebSwap'):append(chat.error(msg))) end
local cfg = nil
local inc = nil -- gcinclude: the bar's mode names and labels
local barPlaced = false
local placedX, placedY, heldSeen = nil, nil, false -- where the bar's own line was put; a mouse press since (a drag)

local Toggles = {}
local DefToggles = {}
local DefCycles = {}
local Cycles = {}
local Def = 0
local Attk = 0
local MainLV = 0
local SubLV = 0
local Main = 'FOO'
local Sub = 'BAR'
local headText = ''
local headMID, headSID = nil, nil
local version = 0 -- bumped on every toggle/cycle change: the bar's model and the HUD's state line rebuild on it
function gcdisplay.Version() return version end
function gcdisplay.Touch() version = version + 1 end -- a setting the bar shows changed (BarHide): rebuild it

function gcdisplay.AdvanceCycle(name)
    local ctable = Cycles[name]
    if (type(ctable) ~= 'table') then return; end

    -- steps over the values its cycling skips (gcinclude.ApplyModePrefs); all of them skipped: the next one
    local skip, n, open = ctable.Skip or {}, #ctable.Array, 0
    for _, v in ipairs(ctable.Array) do if not skip[v] then open = open + 1 end end
    if (open == 0) then skip = {} end
    for _ = 1, n do
        ctable.Index = ctable.Index + 1
        if (ctable.Index > n) then ctable.Index = 1; end
        if not skip[ctable.Array[ctable.Index]] then break end
    end
    version = version + 1
end

-- skip: { [value] = true }, the values the cycle's own stepping passes over (a command or menu still picks them)
function gcdisplay.SetCycleSkip(name, skip)
    local ctable = Cycles[name]
    if (type(ctable) ~= 'table') then return end
    ctable.Skip = skip or {}
    version = version + 1
end

function gcdisplay.IsCycleSkipped(name, v)
    local ctable = Cycles[name]
    return (type(ctable) == 'table') and (ctable.Skip ~= nil) and (ctable.Skip[v] == true)
end

function gcdisplay.SetCycle(name,val)
    local ctable = Cycles[name]
    if (type(ctable) ~= 'table') then return; end

    for k,v in pairs(ctable.Array) do
        if val == v then
            if (ctable.Index ~= k) then ctable.Index = k; version = version + 1 end
            return true
        end
    end
    return false
end

function gcdisplay.AdvanceToggle(name)
    if (type(Toggles[name]) == 'boolean') then Toggles[name] = not Toggles[name]; version = version + 1 end
end

function gcdisplay.SetToggle(name, val)
    if (type(Toggles[name]) ~= 'boolean') then return end
    if (Toggles[name] ~= (val == true)) then Toggles[name] = (val == true); version = version + 1 end
end

-- Only the bar shows these, so nothing is read while it is off (BarCommand reads them when it goes on).
function gcdisplay.Update()
    if (cfg == nil) or (cfg.DisplayBar ~= true) then return end
    local player = AshitaCore:GetMemoryManager():GetPlayer()
    if (player == nil) then return; end

    local MID, SID = player:GetMainJob(), player:GetSubJob()
    local mlv, slv = player:GetMainJobLevel(), player:GetSubJobLevel()
    Def = player:GetDefense()
    Attk = player:GetAttack()
    -- job text unchanged
    if (MID == headMID) and (SID == headSID) and (mlv == MainLV) and (slv == SubLV) and (headText ~= '') then return end
    headMID, headSID, MainLV, SubLV = MID, SID, mlv, slv
    Main = AshitaCore:GetResourceManager():GetString("jobs.names_abbr", MID) or 'NON'
    Sub = AshitaCore:GetResourceManager():GetString("jobs.names_abbr", SID) or 'NON'
    headText = string.format('%s%d/%s%d', Main, MainLV, Sub, SubLV)
end

function gcdisplay.CreateToggle(name, default)
    Toggles[name] = default
    version = version + 1
end

function gcdisplay.GetToggle(name)
    return Toggles[name] or false
end

function gcdisplay.GetToggles()
    local out = {}
    for k, v in pairs(Toggles) do out[k] = v end
    return out
end

function gcdisplay.GetCycles()
    local out = {}
    for k, v in pairs(Cycles) do out[k] = v.Array[v.Index] end
    return out
end

function gcdisplay.GetCycleValues(name) -- the cycle's value list (read only), nil if no such cycle
    local ctable = Cycles[name]
    return (type(ctable) == 'table') and ctable.Array or nil
end

function gcdisplay.CreateCycle(name, values)
    local newCycle = { Index = 1, Array = values }
    Cycles[name] = newCycle
    version = version + 1
end

function gcdisplay.GetCycle(name)
    local ctable = Cycles[name]
    if (name == 'NukeSet') and (ctable == nil) then -- a job file's old /nukeset read: /magset, Default as Power
        local m = gcdisplay.GetCycle('MagicSet')
        return (m == 'Default') and 'Power' or m
    end
    if (type(ctable) == 'table') then
        return ctable.Array[ctable.Index]
    else
        return 'Unknown'
    end
end

function gcdisplay.ClearAll()
    Toggles = {}
    Cycles = {}
    DefToggles = {}
    DefCycles = {}
    version = version + 1
end

-- Snapshot of every toggle and cycle right after the job loads; the HUD hides values still at it.
function gcdisplay.MarkDefaults()
    DefToggles, DefCycles = {}, {}
    for k, v in pairs(Toggles) do DefToggles[k] = v end
    for k, v in pairs(Cycles) do DefCycles[k] = v.Array[v.Index] end -- the value: a reorder keeps it
    version = version + 1
end

-- Each cycle's and toggle's load value (MarkDefaults) and value now: { cycles = { [name] = { load, now, index } },
-- toggles = { [name] = { load, now } } }; the bar's 'all back to load values'.
function gcdisplay.LoadValues()
    local out = { cycles = {}, toggles = {} }
    for k, c in pairs(Cycles) do
        local i = nil
        for n, v in ipairs(c.Array) do if (v == DefCycles[k]) then i = n end end
        if (i ~= nil) then out.cycles[k] = { load = c.Array[i], now = c.Array[c.Index], index = i } end
    end
    for k, v in pairs(Toggles) do
        if (DefToggles[k] ~= nil) then out.toggles[k] = { load = DefToggles[k], now = v } end
    end
    return out
end

-- A bar pill (its column id) of this box no longer on what it loaded with: def (any of dt mdt aminon), the weapon
-- pill (the mode or a slot pick), a mode, a toggle.
local CHANGE_PARTS = { Def = { 'DTset', 'MDTset', 'Aminon' }, wpn = { 'Weapons', 'Main', 'Sub', 'Ammo' } }
function gcdisplay.ChangedSinceLoad(id)
    for _, k in ipairs(CHANGE_PARTS[id] or { id }) do
        if (Cycles[k] ~= nil) and (DefCycles[k] ~= nil) and not gcdisplay.IsDefault('cycle', k) then return true end
        if (Toggles[k] ~= nil) and (DefToggles[k] ~= nil) and not gcdisplay.IsDefault('toggle', k) then return true end
    end
    return false
end

function gcdisplay.IsDefault(kind, name)
    if (kind == 'toggle') then return (DefToggles[name] ~= nil) and (DefToggles[name] == Toggles[name]) end
    local c = Cycles[name]
    return (c ~= nil) and (DefCycles[name] ~= nil) and (DefCycles[name] == c.Array[c.Index])
end

-- Bar colours: labels blue-grey, values white. One rounded capsule in three parts, split by thin lines: job | modes |
-- def
-- and the toggles. Every mode and toggle is a pill (gcdisplay.Pill, the HUD's cells too): set or on, outlined and
-- tinted
-- in its colour with a solid dot; at its default or off, a dashed grey outline with a ring; a weapon, plain.
local COL_HEAD = { 0.93, 0.93, 0.96, 1.0 }
local COL_KEY = { 0.62, 0.68, 0.80, 1.0 }
-- Every job its own colour (picked to tell all 22 apart on the dark bar; RNG moss green, COR mustard gold, WHM light
-- rose). Ashita outlines the job text: the main job's
-- half in its colour, the sub job's in its.
local JOB_COL = {
    WAR = { 1.00, 0.45, 0.40, 1.0 }, MNK = { 0.96, 0.70, 0.04, 1.0 }, WHM = { 1.00, 0.82, 0.75, 1.0 },
    BLM = { 0.71, 0.39, 1.00, 1.0 }, RDM = { 1.00, 0.22, 0.61, 1.0 }, THF = { 0.53, 1.00, 0.14, 1.0 },
    PLD = { 0.12, 0.71, 1.00, 1.0 }, DRK = { 0.73, 0.44, 0.80, 1.0 }, BST = { 0.85, 0.58, 0.33, 1.0 },
    BRD = { 0.80, 0.85, 0.02, 1.0 }, RNG = { 0.52, 0.65, 0.36, 1.0 }, SAM = { 0.72, 0.49, 0.48, 1.0 },
    NIN = { 0.53, 0.62, 0.70, 1.0 }, DRG = { 0.02, 0.98, 1.00, 1.0 }, SMN = { 0.18, 1.00, 0.76, 1.0 },
    BLU = { 0.19, 0.54, 1.00, 1.0 }, COR = { 0.65, 0.61, 0.10, 1.0 }, PUP = { 1.00, 0.55, 0.74, 1.0 },
    DNC = { 1.00, 0.18, 0.89, 1.0 }, SCH = { 0.82, 0.75, 1.00, 1.0 }, GEO = { 0.11, 0.81, 0.33, 1.0 },
    RUN = { 1.00, 0.45, 0.04, 1.0 }
}
local function job_col(j) return JOB_COL[string.upper(tostring(j or ''))] or COL_HEAD end
local COL_DIV = { 1.0, 1.0, 1.0, 0.20 }
local COL_EDGE = { 1.0, 1.0, 1.0, 0.10 }
local COL_BAR_BG = { 0.04, 0.045, 0.06 }

-- Mode and toggle colours, the bar's and the HUD's: every meaning its own.
local CYAN, MAGENTA, PURPLE = { 0.25, 0.88, 1.00, 1.0 }, { 0.94, 0.35, 0.90, 1.0 }, { 0.65, 0.40, 1.00, 1.0 }
local MODE_COL = {
    MeleeSet = { Acc = CYAN, SubtleBlow = MAGENTA },
    RangedSet = { Acc = CYAN },
    MagicSet = { Acc = CYAN, Macc = { 0.24, 0.82, 0.71, 1.0 }, OccultAcumen = { 1.00, 0.59, 0.55, 1.0 } }, -- teal, salmon
    WsSet = { High = PURPLE, PDL = MAGENTA, Acc = CYAN, SubtleBlow = MAGENTA },
    -- mp blue, hp green, tp yellow
    IdleSet = { Refresh = { 0.45, 0.70, 1.00, 1.0 }, Regen = { 0.40, 0.90, 0.50, 1.0 },
        Regain = { 0.95, 0.85, 0.35, 1.0 }, Reraise = { 1.00, 0.95, 0.78, 1.0 } }, -- pale gold
    Hoxne = { Locked = { 0.82, 0.63, 0.39, 1.0 } }, -- bronze
    TankSet = { Main = { 0.55, 0.74, 1.00, 1.0 }, MEVA = { 0.71, 0.94, 0.35, 1.0 } }, -- periwinkle, lime
}
-- a job file's own modes: lime, salmon, periwinkle
local COL_MORE = { { 0.71, 0.94, 0.35, 1.0 }, { 1.00, 0.59, 0.55, 1.0 }, { 0.55, 0.74, 1.00, 1.0 } }
local MODE_EMPTY = { MeleeSet = 'Default', WsSet = 'Default', RangedSet = 'Default', MagicSet = 'Default', IdleSet = 'Default',
    Hoxne = 'Off', TankSet = 'None' } -- each mode's nothing-laid-over value
local EMPTY_ANY = { None = true, Off = true, Default = true, Unknown = true }
-- always something
local MODE_PLAIN = { Weapons = true, Main = true, Sub = true, Range = true, Ammo = true, Weapon = true, PupMode = true }
local MODE_TEXT = { MeleeSet = { SubtleBlow = 'sb' }, WsSet = { SubtleBlow = 'sb' },
    IdleSet = { Refresh = 'mp', Regen = 'hp', Regain = 'tp', Reraise = 'rr' }, MagicSet = { OccultAcumen = 'oa' },
    Hoxne = { Locked = 'hoxne' } }
local TOGGLE_COL = { DTset = { 1.00, 0.54, 0.24, 1.0 }, MDTset = { 0.43, 0.53, 1.00, 1.0 },
    Aminon = { 0.75, 0.47, 0.85, 1.0 },
    SIR = { 0.24, 0.82, 0.71, 1.0 }, TH = { 0.95, 0.85, 0.35, 1.0 }, Kite = { 0.35, 0.95, 0.45, 1.0 },
    Burst = { 1.00, 0.48, 0.72, 1.0 }, PROC = { 1.00, 0.35, 0.35, 1.0 }, String = { 0.24, 0.82, 0.71, 1.0 },
    SongLock = { 0.65, 0.40, 1.00, 1.0 }, Death = { 1.00, 0.35, 0.35, 1.0 } }
-- Colour preset (gctheme, shared with MeebUI): each meaning takes the preset's shade for it. MeebSwap's own colours
-- are kept to restore ('meebswap'). Job and weapon-class colours never change.
local THEMED = {
    { MODE_COL.MeleeSet, 'Acc', 'hit' }, { MODE_COL.MeleeSet, 'SubtleBlow', 'ws' }, { MODE_COL.WsSet, 'High', 'tp' },
    { MODE_COL.IdleSet, 'Refresh', 'mp' }, { MODE_COL.IdleSet, 'Regen', 'hp_full' },
        { MODE_COL.IdleSet, 'Regain', 'tp_max' },
    { MODE_COL.MagicSet, 'Macc', 'spell' }, { MODE_COL.MagicSet, 'OccultAcumen', 'item' },
        { MODE_COL.TankSet, 'Main', 'mp' },
    { MODE_COL.TankSet, 'MEVA', 'heal' }, { COL_MORE, 1, 'heal' }, { COL_MORE, 2, 'hp_25' }, { COL_MORE, 3, 'r3' },
    { TOGGLE_COL, 'DTset', 'hp_25' }, { TOGGLE_COL, 'MDTset', 'mp' }, { TOGGLE_COL, 'Aminon', 'item' },
    { TOGGLE_COL, 'SIR', 'spell' }, { TOGGLE_COL, 'TH', 'crit' }, { TOGGLE_COL, 'Kite', 'heal' },
        { TOGGLE_COL, 'Burst', 'ws' },
    { TOGGLE_COL, 'PROC', 'counter' }, { TOGGLE_COL, 'String', 'spell' }, { TOGGLE_COL, 'SongLock', 'tp' },
    { TOGGLE_COL, 'Death', 'hp_0' },
}
local themeMod = nil
local function gctheme()
    themeMod = themeMod or gFunc.LoadFile('common\\gctheme.lua')
    return themeMod
end
local OWN = {}
for i, t in ipairs(THEMED) do OWN[i] = { t[1][t[2]][1], t[1][t[2]][2], t[1][t[2]][3] } end
gcdisplay.Theme = nil -- the preset in use, nil = MeebSwap's own
function gcdisplay.ApplyTheme(name)
    local presets = gctheme()
    name = (type(presets) == 'table') and (presets.PRESETS[name or ''] ~= nil) and name or nil
    for i, t in ipairs(THEMED) do
        local c = t[1][t[2]]
        local p = (name ~= nil) and presets.Color(name, t[3]) or OWN[i]
        c[1], c[2], c[3] = p[1], p[2], p[3]
    end
    gcdisplay.Theme = name
    version = version + 1
    return name
end

-- Following MeebUI (Theme unset or false, no /meeb bar theme <preset> this session): MeebUI's saved preset is read
-- again every MEEBUI_POLL s, so a preset picked in MeebUI (Look page, /meebui look, Apply to all) shows here without
-- a reload. MeebUI saves bar.lua as soon as the preset changes.
local GOOMUI_POLL = 2
local followGoomui, goomuiNext = false, 0
local function follow_goomui()
    local now = os.clock()
    if (now < goomuiNext) then return end
    goomuiNext = now + GOOMUI_POLL
    local t = gctheme()
    local text = t.GoomuiText()
    -- no file (no MeebUI, not logged in) or one read mid-save: keep the colours shown
    if (text == nil) or (string.match(text, '%[%s*["\']theme["\']%s*%]%s*=') == nil) then return end
    local name = t.Resolve(nil, text)
    if (name ~= gcdisplay.Theme) then gcdisplay.ApplyTheme(name) end
end

-- A cycle value's pill: 'plain' (weapons, element...: always something), 'def' (nothing laid over) or 'set', and its
-- colour.
function gcdisplay.ModeKind(k, v)
    v = tostring(v or '')
    if MODE_PLAIN[k] then return 'plain', nil end
    if (v == MODE_EMPTY[k]) or EMPTY_ANY[v] then return 'def', nil end
    local c = MODE_COL[k] and MODE_COL[k][v]
    if (c == nil) then
        local n = 0
        for i = 1, #v do n = n + string.byte(v, i) end
        c = COL_MORE[(n % #COL_MORE) + 1]
    end
    return 'set', c
end
function gcdisplay.ModeText(k, v) -- lower case, short: sb, mp, oa...
    v = tostring(v or '')
    local t = MODE_TEXT[k] and MODE_TEXT[k][v]
    if (t ~= nil) then return t end
    if (inc ~= nil) and (inc.ModeLabel ~= nil) then v = tostring(inc.ModeLabel(k, v)) end
    return string.lower(v)
end
-- The weapon pill's colour: its weapon's class, as a job's colour. Classes from the game's own item descriptions
-- (Windower resources: each class has its own Aftermath) and BG-Wiki's Prime Weapons; TP bonus = the Ambuscade +2
-- weapons named here. settings.WeaponClass = { ['Item Name'] = 'tpbonus' } adds or overrides (classes as below).
local WEAPON_COL = { relic = { 0.45, 0.80, 1.00, 1.0 }, mythic = { 0.35, 0.85, 0.45, 1.0 },
    empyrean = { 1.00, 0.35, 0.35, 1.0 },
    -- light blue, green (ergon too), red, purple, orange, dark blue
    prime = { 0.70, 0.45, 1.00, 1.0 }, aeonic = { 1.00, 0.62, 0.20, 1.0 }, tpbonus = { 0.30, 0.45, 1.00, 1.0 } }
local WEAPON_CLASS = {}
for cls, list in pairs({
    relic = { 'Spharai', 'Mandau', 'Excalibur', 'Ragnarok', 'Guttler', 'Bravura', 'Apocalypse', 'Gungnir', 'Kikoku',
        'Amanomurakumo',
        'Mjollnir', 'Claustrum', 'Annihilator', 'Yoichinoyumi' },
    mythic = { 'Conqueror', 'Glanzfaust', 'Yagrush', 'Laevateinn', 'Murgleis', 'Vajra', 'Burtgang', 'Liberator',
        'Aymur', 'Carnwenhan',
        'Gastraphetes', 'Kogarasumaru', 'Nagi', 'Ryunohige', 'Nirvana', 'Tizona', 'Death Penalty', 'Kenkonken',
            'Terpsichore', 'Tupsimati',
        'Idris', 'Epeolatry' }, -- the last two: Ergon
    empyrean = { 'Verethragna', 'Twashtar', 'Almace', 'Caladbolg', 'Farsha', 'Ukonvasara', 'Redemption',
        'Rhongomiant', 'Kannagi',
        'Masamune', 'Gambanteinn', 'Hvergelmir', 'Gandiva', 'Armageddon' },
    aeonic = { 'Godhands', 'Aeneas', 'Sequence', 'Lionheart', 'Tri-edge', 'Chango', 'Anguta', 'Trishula',
        'Heishi Shorinken',
        'Dojikiri Yasutsuna', 'Tishtrya', 'Khatvanga', 'Fail-Not', 'Fomalhaut' },
    prime = { 'Varga Purnikawa', 'Mpu Gandring', 'Caliburnus', 'Helheim', 'Foenaria', 'Spalirisos', 'Laphria',
        'Kusanagi', 'Gae Buide',
        'Dokoku', 'Lorg Mor', 'Opashoro', 'Pinaka', 'Earp', 'Duban', 'Loughnashade' },
    tpbonus = { 'Sparrowhawk +2', 'Anarchy +2' },
}) do
    for _, n in ipairs(list) do WEAPON_CLASS[string.lower(n)] = cls end
end
local function item_class(v)
    local n = (type(v) == 'table') and (v.Name or v.name) or v
    if (type(n) ~= 'string') then return nil end
    n = string.lower(n)
    local user = (cfg ~= nil) and cfg.WeaponClass or nil
    if (type(user) == 'table') then
        for k, c in pairs(user) do
            if (string.lower(tostring(k)) == n) and (WEAPON_COL[string.lower(tostring(c))] ~= nil) then
                return string.lower(tostring(c))
            end
        end
    end
    return WEAPON_CLASS[n]
end
-- A weapon mode's class: its set's Main if classed, else Range (guns, bows), else Sub; a slot pick (no modes): the
-- item.
local function mode_class(wk, v)
    if (v == nil) then return nil end
    if (wk ~= 'Weapons') then return item_class(v) end
    local set = (inc ~= nil) and (inc.FindSet ~= nil) and inc.FindSet('Weapon_' .. tostring(v)) or nil
    if (type(set) ~= 'table') then return item_class(v) end
    return item_class(set.Main) or item_class(set.Range) or item_class(set.Sub)
end
function gcdisplay.WeaponClass() -- this box's, for the HUD line (the other boxes' drop shows it)
    local wk = ((Cycles.Weapons ~= nil) and 'Weapons') or ((Cycles.Main ~= nil) and 'Main') or nil
    if (wk == nil) then return nil end
    local c = Cycles[wk]
    return mode_class(wk, c.Array[c.Index])
end

-- Pills. LEAD: px from the pill's left edge to its text (the dot before it); PLAIN_LEAD with no dot; TAIL after the
-- text.
local PILL_GREY = { 0.50, 0.50, 0.56 }
local COL_PILL_TEXT = { 0.93, 0.93, 0.96, 1.0 }
local COL_PILL_DIM = { 0.55, 0.55, 0.61, 0.90 }
gcdisplay.PILL_LEAD, gcdisplay.PILL_PLAIN_LEAD, gcdisplay.PILL_TAIL = 13, 5, 5
gcdisplay.COL_PILL_TEXT, gcdisplay.COL_PILL_DIM = COL_PILL_TEXT, COL_PILL_DIM
-- Scratch points and colour for the draw calls: ImGui copies each argument when it is called and keeps none, so
-- the bar (every frame; one dashed pill alone is ~40 lines) makes no new tables for them.
local VA, VB, CC = { 0, 0 }, { 0, 0 }, { 0, 0, 0, 1 }
local function va(x, y) VA[1], VA[2] = x, y; return VA end
local function vb(x, y) VB[1], VB[2] = x, y; return VB end
local function rgba(c, a) CC[1], CC[2], CC[3], CC[4] = c[1], c[2], c[3],
    a or c[4] or 1.0; return imgui.GetColorU32(CC) end
local PLAIN_EDGE = { 0.80, 0.80, 0.84 }
-- A rounded outline as dashes (ImGui draws no dashed lines), per pill size, worked out once: { x1, y1, xm, ym, x2, y2 }
-- each, from the top left, the middle point keeping the dashes on the round ends.
local dashCache = {}
local function dashes(w, h)
    local key = w .. 'x' .. h
    local hit = dashCache[key]
    if (hit ~= nil) then return hit end
    local r = math.min(h / 2, w / 2)
    local sx, sy, q = w - 2 * r, h - 2 * r, math.pi * r / 2
    local runs = { -- clockwise from the top edge; each { length, fn(t) -> x, y }
        { sx, function(t) return r + t, 0 end },
        { q, function(t) local a = -math.pi / 2 + t / r; return w - r + r * math.cos(a), r + r * math.sin(a) end },
        { sy, function(t) return w, r + t end },
        { q, function(t) local a = t / r; return w - r + r * math.cos(a), h - r + r * math.sin(a) end },
        { sx, function(t) return w - r - t, h end },
        { q, function(t) local a = math.pi / 2 + t / r; return r + r * math.cos(a), h - r + r * math.sin(a) end },
        { sy, function(t) return 0, h - r - t end },
        { q, function(t) local a = math.pi + t / r; return r + r * math.cos(a), r + r * math.sin(a) end },
    }
    local total = 0
    for _, run in ipairs(runs) do total = total + run[1] end
    local function at(s)
        for _, run in ipairs(runs) do
            if (s <= run[1]) then return run[2](s) end
            s = s - run[1]
        end
        return r, 0
    end
    local n = math.max(4, math.floor(total / 5 + 0.5)) -- ~3px on, 2px off, evenly round
    local period = total / n
    local out = {}
    for i = 0, n - 1 do
        local s = i * period
        local ax, ay = at(s)
        local mx, my = at(s + period * 0.3)
        local bx, by = at(s + period * 0.6)
        out[#out + 1] = { ax, ay, mx, my, bx, by }
    end
    dashCache[key] = out
    return out
end
-- kind: 'set' (col: outline, tint, solid dot), 'plain' (col or grey: outline, tint if col, no dot), 'def' (dashed grey,
-- ring).
function gcdisplay.Pill(dl, x1, y1, x2, y2, kind, col)
    local h = y2 - y1
    local r, cy = h / 2, y1 + h / 2
    if (kind == 'set') or ((kind == 'plain') and (col ~= nil)) then
        -- on: lit inside its own outline (a fuller tint, a firmer edge), so what is on reads at a glance and the
        -- bar stays one line tall, nothing past the pill
        local on = (kind == 'set')
        dl:AddRectFilled(va(x1, y1), vb(x2, y2), rgba(col, on and 0.30 or 0.18), r)
        dl:AddRect(va(x1, y1), vb(x2, y2), rgba(col, on and 1.0 or 0.90), r, 0, on and 1.5 or 1)
        if (kind == 'set') then dl:AddCircleFilled(va(x1 + 7, cy), 3, rgba(col, 1.0), 12) end
    elseif (kind == 'plain') then
        dl:AddRect(va(x1, y1), vb(x2, y2), rgba(PLAIN_EDGE, 0.45), r, 0, 1)
    else
        local grey = rgba(PILL_GREY, 0.60)
        local ox, oy = x1 + 0.5, y1 + 0.5
        for _, d in ipairs(dashes(math.floor(x2 - x1 - 1), math.floor(h - 1))) do
            dl:AddLine(va(ox + d[1], oy + d[2]), vb(ox + d[3], oy + d[4]), grey, 1)
            dl:AddLine(va(ox + d[3], oy + d[4]), vb(ox + d[5], oy + d[6]), grey, 1)
        end
        dl:AddCircle(va(x1 + 7, cy), 2.6, rgba(PILL_GREY, 0.85), 12, 1.2)
    end
end
-- An outline split at x: left in colour a, right in b (the job box: main | sub).
function gcdisplay.SplitOutline(dl, x1, y1, x2, y2, split, a, b)
    local r = (y2 - y1) / 2
    if (dl.PushClipRect ~= nil) and (dl.PopClipRect ~= nil) then
        dl:PushClipRect(va(x1 - 1, y1 - 1), vb(split, y2 + 1), true)
        dl:AddRect(va(x1, y1), vb(x2, y2), rgba(a, 0.90), r, 0, 1)
        dl:PopClipRect()
        dl:PushClipRect(va(split, y1 - 1), vb(x2 + 1, y2 + 1), true)
        dl:AddRect(va(x1, y1), vb(x2, y2), rgba(b, 0.90), r, 0, 1)
        dl:PopClipRect()
    else
        dl:AddRect(va(x1, y1), vb(x2, y2), rgba(a, 0.90), r, 0, 1)
    end
end

-- The bar's pills, in this order: weapon | melee ws ranged (job files with RangedModes) magic idle weapon tank pup hoxne | def sir th kite proc +
-- the job's own toggles. Each as wide as its widest text, so the bar keeps its width while you cycle.
local BAR_ORDER = { 'MeleeSet', 'WsSet', 'RangedSet', 'MagicSet', 'IdleSet', 'Weapon', 'TankSet', 'PupMode', 'Hoxne' }
local BAR_LABEL = { MeleeSet = 'melee', WsSet = 'ws', RangedSet = 'ra', MagicSet = 'mag', IdleSet = 'idle', Weapon = 'wpn',
    TankSet = 'tank', PupMode = 'pup', Hoxne = 'hox' } -- short, as players write them (BarHide still takes the old words)
local BAR_TOGGLES = { 'SIR', 'TH', 'Kite', 'PROC', 'Burst', 'Death', 'String', 'SongLock' }
local TOGGLE_LABEL = { SIR = 'sir', TH = 'th', Kite = 'kite', PROC = 'proc', Burst = 'mb', Death = 'death',
    String = 'harp', SongLock = 'lock' }
local DEF_PARTS = { { 'DTset', 'dt' }, { 'MDTset', 'mdt' }, { 'Aminon', 'amin' } }
-- settings.BarHide: pills left off the bar, by the word on them ('harp', 'lock'), their command or their name
-- Click a pill: the command that cycles it, as the HUD's cells send (ctrl+click the weapon: /mset).
local BAR_CMD = { Weapons = 'wm', Main = 'mw', Sub = 'subw', Range = 'rw', Ammo = 'ammoset', MeleeSet = 'mset',
    WsSet = 'wsset', RangedSet = 'rset', MagicSet = 'magset', Weapon = 'weapon', TankSet = 'tankset', Hoxne = 'hoxne',
    PupMode = 'pupmode', IdleSet = 'idleset' }
local BAR_TCMD = { DTset = 'dt', MDTset = 'mdt', Aminon = 'aminon', SIR = 'sir', TH = 'th', Kite = 'kite',
    Burst = 'burst',
    PROC = 'proc', String = 'forcestring', SongLock = 'songlock', Death = 'death' }
-- The weapon pill: the weapon mode (else the main pick, e.g. PLD), a + when a slot pick (/mw /subw /ammoset) is changed;
-- a Range pick (/rw) gets its own pill beside it.
-- A job without either shows melee, ws and hoxne only once changed (most mages never touch them).
local SLOT_PICKS = { 'Main', 'Sub', 'Range', 'Ammo' }
local WEAPONLESS = { MeleeSet = true, WsSet = true, Hoxne = true }

local function xy(a, b)
    if (type(a) == 'table') then return tonumber(a[1] or a.x), tonumber(a[2] or a.y) end
    return tonumber(a), tonumber(b)
end

local function value_text(k, v) -- a weapon's text, as typed (Anarchy+)
    v = tostring(v)
    if (v == 'None') or (v == 'Off') then return '-' end
    if (inc ~= nil) and (inc.ModeLabel ~= nil) then return tostring(inc.ModeLabel(k, v)) end
    return v
end

-- Per-character bar state (x, y, on) in config\addons\luashitacast\meebswap\bar\<name>.txt,
-- kept out of the hud folder so gchud never reads it.
local function bar_path()
    local p = gData.GetPlayer()
    if (p == nil) or (p.Name == nil) or (p.Name == '') then return nil, nil end
    return string.format('%sconfig\\addons\\luashitacast\\meebswap\\bar\\', AshitaCore:GetInstallPath()), p.Name .. '.txt'
end

local keysSaved = nil -- 'on' / 'off' once /meeb bar keys saved this character's choice (it wins over settings.BarKeys)
local function bar_save()
    local dir, file = bar_path()
    if (dir == nil) then return end
    if not ashita.fs.exists(dir) then ashita.fs.create_directory(dir) end
    local f = io.open(dir .. file, 'w')
    if (f == nil) then return end
    local x = (tonumber(cfg.DisplayBarX) ~= nil) and string.format('%d', cfg.DisplayBarX) or 'auto'
    f:write(string.format('%s,%d,%s,%s%s', x, cfg.DisplayBarY or 0, (cfg.DisplayBar == true) and 'on' or 'off',
        tostring(tonumber(cfg.DisplayBarScale) or 1), (keysSaved ~= nil) and (',' .. keysSaved) or ''))
    f:close()
end

local function bar_load()
    local dir, file = bar_path()
    if (dir == nil) then return end
    local f = io.open(dir .. file, 'r')
    if (f == nil) then return end
    local text = f:read('*a') or ''
    f:close()
    local x, y, on, scale, keys = string.match(text, '^(%-?%w+),(%-?%d+),(%a+),?([%d%.]*),?(%a*)')
    if (x == nil) then return end
    if (keys == 'on') or (keys == 'off') then keysSaved, cfg.BarKeys = keys, (keys == 'on') end -- older files: none
    cfg.DisplayBarScale = tonumber(scale) -- nil (an older file): 1
    if (x == '300') and (y == '0') then x = 'auto' end -- the old default, never dragged
    cfg.DisplayBarX, cfg.DisplayBarY = tonumber(x), tonumber(y) -- 'auto': nil
    cfg.DisplayBar = (on == 'on')
end

-- Dragged (moved from where it was put, after a mouse press): that spot is saved and kept (no longer auto).
local function track_drag(ownDy) -- ownDy: px from the window's top to this box's own line (the drop rising above it)
    local x, y = xy(imgui.GetWindowPos())
    if (x == nil) or (y == nil) or imgui.IsMouseDown(0) or not heldSeen then return end
    heldSeen = false
    x, y = math.floor(x + 0.5), math.floor(y + (ownDy or 0) + 0.5)
    -- a click, not a drag
    if (placedX ~= nil) and (math.abs(x - placedX) <= 1) and (math.abs(y - (placedY or 0)) <= 1) then return end
    if (y > 0) and (y <= 8) then y = 0; barPlaced = false end -- dropped near the top: flush with it
    cfg.DisplayBarX, cfg.DisplayBarY = x, y
    placedX, placedY = x, y
    bar_save()
end

-- Lines: this box's (the bar) and, hovered with /meeb hud on, one per other box dropped under it (gchud's rows), every
-- pill in its column: as wide as its widest text so far, blank where a line's job has no such mode.
local hud = nil -- gchud: the other boxes' modes, and sending them a click
local menuFor = nil -- the box whose pill menu is open (nil: this one)
local keyFor = nil -- this box's pill whose menu is open: { cmd, title, picking, mods } (its Key row)
local menuKey = nil -- that menu: 'wpn' (weapon modes and picks) or a mode's cycle name
local menuCol = nil -- the right-clicked pill's colour: the current weapon mode drawn as on the bar
-- the frame being drawn; s: /meeb bar scale
local B = { dl = nil, lh = 0, wx = nil, first = true, gapNext = nil, extra = 0, s = 1, menu = false }
-- Hover text: each pill's name, before its full value.
local TIP_NAME = { Weapons = 'Weapon mode', Main = 'Main pick', Sub = 'Sub pick', Range = 'Range pick',
    Ammo = 'Ammo pick',
    MeleeSet = 'Melee mode', WsSet = 'WS mode', RangedSet = 'Ranged mode', MagicSet = 'Magic mode', IdleSet = 'Idle mode', Weapon = 'Mage weapon',
    TankSet = 'Tank mode', PupMode = 'Pup mode', Hoxne = 'Hoxne', SIR = 'SIR set', TH = 'TH',
        Kite = 'Kite', PROC = 'Proc',
    Burst = 'Burst on every nuke', Death = 'Death set', String = 'Forced harp', SongLock = 'Song lock' }
local menuLists = { until_ = 0 } -- that box's lists, as last read
local barH = nil -- the bar's own height (its line alone), measured while the drop is shut
function gcdisplay.SetHud(h) hud = h end
local gear = nil -- gcgear: a dropped box's gear, shown when its name is hovered
function gcdisplay.SetGear(g) gear = g end
-- Grouped, a divider between groups: weapons | modes | defense | toggles | the job's own
local LINE_COLS = { 'wpn', 'Main', 'Sub', 'Range', 'Ammo', 'Weapon', '|', 'MeleeSet', 'WsSet', 'RangedSet', 'MagicSet',
    'IdleSet',
    'TankSet', 'PupMode', 'Hoxne', '|', 'Def', '|', 'SIR', 'TH', 'Kite', 'PROC', '|', 'Burst', 'Death', 'String',
    'SongLock' }
-- One line's pills by column. cyc(k): value, still at its load default; vals(k): every value (own box only, for
-- widths);
-- tog(k): true / false / nil (the job has none).
local function build_line(cyc, vals, tog, wclass)
    local map = {}
    local wk = (cyc('Weapons') ~= nil) and 'Weapons' or ((cyc('Main') ~= nil) and 'Main' or nil)
    if (wk ~= nil) then
        local picked = false
        for _, k in ipairs(SLOT_PICKS) do
            local v, d = cyc(k)
            if (k == 'Range') and (k ~= wk) and (v ~= nil) and (value_text(k, v) ~= '-') then
                -- the gun or bow, its own pill (COR/RNG: /wm is the melee pair, /rw the gun)
                local texts = {}
                for _, x in ipairs(vals(k) or {}) do texts[#texts + 1] = value_text(k, x) end
                map.Range = { kind = 'plain', text = value_text(k, v), texts = texts, cmd = BAR_CMD[k],
                    col = WEAPON_COL[item_class(v) or ''],
                    menu = 'wpn', tip = { 'Range pick: ' .. tostring(v),
                        'Click: next\nRight-click: weapon modes and picks' } }
            elseif (k ~= wk) and (v ~= nil) and (value_text(k, v) ~= '-') and not d then
                picked = true -- set, and not the job's own default pick (PLD's Aegis): a + means you changed one
            end
        end
        local texts = {}
        for _, x in ipairs(vals(wk) or {}) do texts[#texts + 1] = value_text(wk, x) .. '+' end
        local ctrl = (cyc('MeleeSet') ~= nil) and 'mset' or nil
        map.wpn = { kind = 'plain', text = value_text(wk, (cyc(wk))) .. (picked and '+' or ''), texts = texts,
            cmd = BAR_CMD[wk],
            ctrl = ctrl, col = WEAPON_COL[wclass(wk, (cyc(wk))) or ''], menu = 'wpn',
            tip = { TIP_NAME[wk] .. ': ' .. tostring((cyc(wk))),
                (picked and '+: a slot pick changed\n' or '') .. 'Click: next'
                .. (ctrl and '\nCtrl+click: next melee mode' or '') .. '\nRight-click: weapon modes and picks' } }
    else
        for _, k in ipairs(SLOT_PICKS) do -- no weapon pill to carry them: each once changed
            local v, d = cyc(k)
            if (v ~= nil) and not d then
                map[k] = { kind = 'plain', text = value_text(k, v), cmd = BAR_CMD[k], menu = 'wpn',
                    tip = { TIP_NAME[k] .. ': ' .. tostring(v), 'Click: next\nRight-click: weapon picks' } }
            end
        end
    end
    for _, k in ipairs(BAR_ORDER) do
        local v = cyc(k)
        if (v ~= nil) then
            local kind, col = gcdisplay.ModeKind(k, v)
            if (wk ~= nil) or not WEAPONLESS[k] or (kind ~= 'def') then
                local texts = { BAR_LABEL[k] }
                for _, x in ipairs(vals(k) or {}) do texts[#texts + 1] = gcdisplay.ModeText(k, x) end
                local menu = (k ~= 'Hoxne') and k or nil
                map[k] = { kind = kind, col = col, text = (kind == 'def') and BAR_LABEL[k] or gcdisplay.ModeText(k, v),
                    texts = texts, cmd = BAR_CMD[k],
                    menu = menu, tip = { TIP_NAME[k] .. ': ' .. tostring(v),
                        'Click: next' .. (menu and '\nRight-click: pick one' or '') } }
            end
        end
    end
    -- def: DT, MDT, Aminon as one pill (/def), the first on (+ when more)
    local parts, any = {}, false
    for _, p in ipairs(DEF_PARTS) do
        local on = tog(p[1])
        if (on ~= nil) then any = true end
        if (on == true) then parts[#parts + 1] = p end
    end
    if any then
        local first = parts[1]
        map.Def = { kind = (first ~= nil) and 'set' or 'def', col = (first ~= nil) and TOGGLE_COL[first[1]] or nil,
            text = (first ~= nil) and (first[2] .. ((#parts > 1) and '+' or '')) or 'def', texts = { 'def', 'dt+',
                'mdt+', 'amin+' }, cmd = 'def',
            tip = { 'Defense: ' .. ((first ~= nil) and string.upper(first[2]) or 'off'),
                'Click: next (DT > MDT > Aminon > off)' } }
    end
    for _, k in ipairs(BAR_TOGGLES) do
        local on = tog(k)
        if (on ~= nil) then
            map[k] = { kind = (on == true) and 'set' or 'def', col = TOGGLE_COL[k], text = TOGGLE_LABEL[k],
                cmd = BAR_TCMD[k],
                tip = { (TIP_NAME[k] or k) .. ': ' .. ((on == true) and 'on' or 'off'),
                    'Click: turn ' .. ((on == true) and 'off' or 'on') } }
        end
    end
    local hide = (cfg ~= nil) and cfg.BarHide or nil
    if (type(hide) == 'table') and (next(hide) ~= nil) then
        local want = {}
        for _, h in pairs(hide) do want[string.lower(tostring(h))] = true end
        for k in pairs(map) do
            local label = BAR_LABEL[k] or TOGGLE_LABEL[k] or ((k == 'Def') and 'def') or nil
            local cmd = BAR_CMD[k] or BAR_TCMD[k]
            if (label ~= nil) and (want[label] or want[string.lower(k)] or ((cmd ~= nil) and want[cmd])) then
                map[k] = nil
            end
        end
    end
    return map
end

local modelVer, ownLine = -1, nil -- this box's line: rebuilt when a toggle or cycle changes (gcdisplay's version)
local function own_line()
    if (modelVer ~= version) then
        ownLine = build_line(
            function(k) local c = Cycles[k]; if (c == nil) then return nil end; return c.Array[c.Index],
                gcdisplay.IsDefault('cycle', k) end,
            function(k) local c = Cycles[k]; return (c ~= nil) and c.Array or nil end,
            function(k) return Toggles[k] end,
            mode_class)
        modelVer = version
    end
    return ownLine
end
local function strip(raw) -- a shared value: '~' marks one still at its load default
    raw = tostring(raw or '')
    if (string.sub(raw, 1, 1) == '~') then return string.sub(raw, 2), true end
    return raw, false
end
local altLines = setmetatable({}, { __mode = 'k' }) -- per gchud row (kept while its content is unchanged)
local function alt_line(row)
    local l = altLines[row]
    if (l == nil) then
        l = build_line(
            function(k) local raw = row.Cycles[k]; if (raw == nil) then return nil end; return strip(raw) end,
            function() return nil end,
            function(k) local raw = row.Toggles[k]; if (raw == nil) then return nil end; return (strip(raw) == 'true') end,
            -- shared by that box
            function() return (row.Cycles.WpnClass ~= nil) and strip(row.Cycles.WpnClass) or nil end)
        altLines[row] = l
    end
    return l
end

local function textw(t)
    local w = imgui.CalcTextSize(t)
    if (type(w) == 'table') then w = w[1] or w.x end
    return tonumber(w) or 0
end

local colW, colUnit = {}, nil -- each column's widest text so far (px), until the text size changes
-- A pill's key (settings.BarKeys): short (A+F10), in smaller text, at its right end; the pill grows to hold it
-- beside its whole value (idle stays idle, not idl).
local KEY_SCALE, KEY_GAP, KEY_TAIL, CAP_PAD = 0.65, 3, 2, 2 -- the key's text size; px at scale 1: before its
-- keycap, after it, and inside it each side
local COL_CAP, COL_CAP_TEXT = { 0.62, 0.68, 0.80 }, { 0.84, 0.88, 0.96, 1.0 }
local leadW = {} -- px from the window's left to the end of each line's name/job part, by line ('' = this box)
-- This box's columns first, in bar order, then (after a divider) what only the other boxes have: your own pills sit
-- where they are whether the drop is open or shut, and the shut bar is only as wide as your line.
local function columns(lines)
    local unit = textw('M')
    if (unit ~= colUnit) then colUnit, colW, leadW = unit, {}, {} end
    local cols = { { id = '|' } }
    local function divider()
        if (cols[#cols].id ~= '|') then cols[#cols + 1] = { id = '|' } end
    end
    local function add(id)
        local w = colW[id] or 0
        for _, l in ipairs(lines) do
            local e = l[id]
            if (e ~= nil) then
                if (e.wu ~= unit) then
                    local tw = textw(e.text)
                    for _, t in ipairs(e.texts or {}) do tw = math.max(tw, textw(t)) end
                    e.w, e.wu = tw, unit
                end
                w = math.max(w, e.w)
            end
        end
        local mine = lines[1][id] -- this box's key in its pill: room for it after the whole value
        if (mine ~= nil) and (mine.key ~= nil) and (mine.kw ~= nil) and (mine.w ~= nil) then
            w = math.max(w, mine.w + (KEY_GAP + KEY_TAIL + 2 * CAP_PAD) * B.s + mine.kw)
        end
        colW[id] = w
        local lead = ((id == 'wpn') or MODE_PLAIN[id]) and gcdisplay.PILL_PLAIN_LEAD or gcdisplay.PILL_LEAD
        cols[#cols + 1] = { id = id, lead = lead, pw = math.floor((lead + gcdisplay.PILL_TAIL) * B.s + w + 0.5) }
    end
    local own = lines[1]
    for _, id in ipairs(LINE_COLS) do
        if (id == '|') then divider() elseif (own[id] ~= nil) then add(id) end
    end
    local extra = false
    for _, id in ipairs(LINE_COLS) do
        if (id ~= '|') and (own[id] == nil) then
            for i = 2, #lines do
                if (lines[i][id] ~= nil) then
                    if not extra then divider(); extra = true end
                    add(id)
                    break
                end
            end
        end
    end
    if (cols[#cols].id == '|') then cols[#cols] = nil end
    return cols
end

local btnIds = {} -- '##gcl_<line><column>', made once per line and column
local function button_id(line, col)
    local t = btnIds[line]
    if (t == nil) then t = {}; btnIds[line] = t end
    local s = t[col]
    if (s == nil) then s = '##gcl_' .. line .. col; t[col] = s end
    return s
end
-- The helpers below are made once, not every frame (each frame's new closures and tables were garbage 60 times
-- a second); B is the frame being drawn.
local SEG, PGAP = 9, 5 -- px at scale 1: each side of a divider, between pills
local function place(gap)
    if B.first then B.first = false else imgui.SameLine(0, (B.gapNext or gap or 14) * B.s + B.extra) end
    B.gapNext, B.extra = nil, 0
end
local function run(name, cmd, ctrl) -- a click: this box runs it, or the other box (gchud)
    local ok, io = pcall(imgui.GetIO)
    -- gcclick: the new value is said in chat (an alt's comes back as [Name])
    cmd = 'gcclick ' .. ((ok and (io ~= nil) and io.KeyCtrl and ctrl) or cmd)
    if (name == nil) then AshitaCore:GetChatManager():QueueCommand(-1, '/lac fwd ' .. cmd)
    elseif (hud ~= nil) then hud.Send(name, cmd) end
end
local function put(text, col, gap)
    place(gap)
    imgui.PushStyleColor(ImGuiCol_Text, col)
    imgui.Text(text)
    imgui.PopStyleColor()
end
local function hold(text, widest) -- keep a number's spot as wide as its widest
    B.extra = math.max(0, textw(widest) - textw(text))
end
local function lead_end() -- window x just past this line's last item
    imgui.SameLine(0, 0)
    local x = imgui.GetCursorPosX() + B.extra
    B.extra = 0
    return x
end
-- the job box: two coloured texts, outlined main | sub, the outline turning at split
local function job_box(a, aCol, mid, b, bCol)
    local split = nil
    local x, y = xy(imgui.GetCursorScreenPos())
    put(a, aCol)
    if (mid ~= nil) then put(mid, COL_KEY, 0) end
    local s1, s2 = xy(imgui.GetItemRectMin()), xy(imgui.GetItemRectMax())
    if (s1 ~= nil) and (s2 ~= nil) then split = (mid ~= nil) and ((s1 + s2) / 2) or s2 end
    if (b ~= '') then put(b, bCol, 0) end
    if (x ~= nil) and (y ~= nil) and (split ~= nil) then
        local x2, y2 = xy(imgui.GetItemRectMax())
        local pad = 5 * B.s
        -- 1px in from the edge
        if (x2 ~= nil) and (y2 ~= nil) then gcdisplay.SplitOutline(B.dl, x - pad, y + 1, x2 + pad, y2 - 1,
            split, aCol, bCol) end
    end
end
-- Hovered pill: what it is, its full value and what each click does (built with the line, shown only on hover).
local TIP_PAD = { 8, 5 }
-- == Keys on the modes: every key bound here (gcinclude.KeyMap: settings.Keybinds, /meeb key, the bar's Key menu; else
-- settings.Keybinds alone) by the command each pill runs (F7 'wm': the weapon pill), named as you press them
-- (Ashita's ^ Ctrl, ! Alt, + Shift, @ Win, # Apps). A key's command in any form: 'mset acc', '/mset acc' or
-- '/lac fwd mset acc'. Each pill's hover lists them; the first (a plain one if bound) sits in the pill, short, in a
-- keycap (settings.BarKeys, /meeb bar keys). The def pill shows /dt /mdt /aminon keys after its own. B.keys: { src,
-- ver, by = cmd -> { { key, short, bind, word, what, plain } } } ==
local KEY_MODS = { ['^'] = 'Ctrl+', ['!'] = 'Alt+', ['+'] = 'Shift+', ['@'] = 'Win+', ['#'] = 'Apps+' }
local KEY_SHORT = { ['^'] = 'C+', ['!'] = 'A+', ['+'] = 'S+', ['@'] = 'W+', ['#'] = 'Ap+' } -- in the pills
local KEY_WORDS = { def = true } -- the commands the pills run: a '/word' key is one of ours
for _, t in ipairs({ BAR_CMD, BAR_TCMD }) do for _, w in pairs(t) do KEY_WORDS[w] = true end end
local KEY_GROUP = { def = { 'dt', 'mdt', 'aminon' } } -- shown in that pill too, after its own keys
local function key_name(key, names) -- '!F9' -> 'Alt+F9' (names: KEY_SHORT for 'A+F9')
    local mods, rest = string.match(tostring(key), '^([%^!%+@#]*)(.+)$')
    return string.gsub(mods or '', '.', names or KEY_MODS) .. (rest or tostring(key))
end
local function key_word(command) -- 'mset acc', '/mset acc', '/lac fwd mset acc' -> 'mset', 'acc'; nil: not ours
    local c = tostring(command or '')
    local fwd = string.match(c, '^%s*/[Ll][Aa][Cc]%s+[Ff][Ww][Dd]%s+(.-)%s*$')
    local slash = (fwd == nil) and string.match(c, '^%s*/(.-)%s*$') or nil
    local word, arg = string.match(fwd or slash or c, '^%s*(%S+)%s*(.-)%s*$')
    if (word == nil) then return nil end
    word = string.lower(word)
    if (slash ~= nil) and not KEY_WORDS[word] then return nil end -- another addon's or the game's command
    return word, arg
end
local function key_source() -- what keys_for reads and its version: gcinclude's map, else the settings list
    if (inc ~= nil) and (type(inc.KeyMap) == 'table') then return inc.KeyMap, inc.KeyVer, true end
    local binds = (cfg ~= nil) and cfg.Keybinds or nil
    return binds, (type(binds) == 'table') and #binds or nil, false
end
local function keys_for(cmd)
    local src, ver, isMap = key_source()
    if type(src) ~= 'table' then return nil end
    if (B.keys == nil) or (B.keys.src ~= src) or (B.keys.ver ~= ver) then
        local by = {}
        local function add(key, command)
            if (type(key) ~= 'string') or (command == nil) then return end
            local word, arg = key_word(command)
            if (word == nil) then return end
            by[word] = by[word] or {}
            table.insert(by[word], { key = key_name(key), short = key_name(key, KEY_SHORT), bind = key, word = word,
                what = (arg ~= '') and arg or 'next', plain = (string.match(key, '^[%^!%+@#]') == nil) })
        end
        if isMap then
            for _, b in pairs(src) do add(b.key, b.cmd) end
        else
            for _, b in ipairs(src) do if (type(b) == 'table') then add(b[1], b[2]) end end
        end
        local function order(a, b) -- a key without modifiers first: the one in the pill
            if (a.plain ~= b.plain) then return a.plain end
            return a.key < b.key
        end
        for _, list in pairs(by) do table.sort(list, order) end
        for word, extra in pairs(KEY_GROUP) do -- the pill's own keys first, then its group's
            local list = {}
            for _, k in ipairs(by[word] or {}) do list[#list + 1] = k end
            for _, w in ipairs(extra) do
                for _, k in ipairs(by[w] or {}) do
                    list[#list + 1] = { key = k.key, short = k.short, bind = k.bind, word = k.word, plain = k.plain,
                        what = w .. ((k.what ~= 'next') and (' ' .. k.what) or '') }
                end
            end
            by['@' .. word] = (#list > 0) and list or nil
        end
        B.keys = { src = src, ver = ver, by = by }
    end
    if (cmd == nil) then return nil end
    return B.keys.by['@' .. cmd] or B.keys.by[cmd]
end
local function key_runs(key) -- what key runs now (gcinclude's map), or nil
    if (inc == nil) or (type(inc.KeyMap) ~= 'table') or (inc.KeyId == nil) then return nil end
    local b = inc.KeyMap[inc.KeyId(key)]
    return (b ~= nil) and b.cmd or nil
end

local function key_font(fn, ...) -- fn run with the keys' smaller text (as /meeb bar scale sizes it); full size if neither way
    local s = B.s * KEY_SCALE
    if (imgui.SetWindowFontScale ~= nil) then
        imgui.SetWindowFontScale(s)
        local ok, r = pcall(fn, ...)
        imgui.SetWindowFontScale(B.s)
        if not ok then error(r, 0) end
        return r
    end
    local pushed = pcall(imgui.PushFont, imgui.GetFont(), imgui.GetStyle().FontSizeBase * s)
    local ok, r = pcall(fn, ...)
    if pushed then imgui.PopFont() end
    if not ok then error(r, 0) end
    return r
end
local function draw_key(x, y, t) B.dl:AddText(va(x, y), imgui.GetColorU32(COL_CAP_TEXT), t) end
local function key_cap(kx, y, kw, t) -- the key t (kw wide, smaller text) at kx, in a keycap centred on the line at y
    local h = math.floor(B.lh * KEY_SCALE + 2 * B.s + 0.5)
    local y1 = y + math.floor((B.lh - h) / 2 + 0.5)
    local x1, x2 = kx - CAP_PAD * B.s, kx + kw + CAP_PAD * B.s
    B.dl:AddRectFilled(va(x1, y1), vb(x2, y1 + h), rgba(COL_CAP, 0.16), 3 * B.s)
    B.dl:AddRect(va(x1, y1), vb(x2, y1 + h), rgba(COL_CAP, 0.40), 3 * B.s, 0, 1)
    key_font(draw_key, kx, y1 + B.s, t)
end

local function tip(e, name)
    if (e.tip == nil) or not imgui.IsItemHovered() then return end
    imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, TIP_PAD)
    imgui.PushStyleVar(ImGuiStyleVar_WindowRounding, 8)
    imgui.BeginTooltip()
    imgui.PushStyleColor(ImGuiCol_Text, COL_HEAD)
    imgui.TextUnformatted(e.tip[1])
    imgui.PopStyleColor()
    imgui.PushStyleColor(ImGuiCol_Text, COL_KEY)
    local how = e.tip[2]
    if (name == nil) and (e.cmd ~= nil) and (inc ~= nil) and (inc.SetKey ~= nil) then -- this box's: its key too
        how = (e.menu ~= nil) and (string.gsub(how, '(Right%-click: [^\n]*)', '%1, or its key'))
            or (how .. '\nRight-click: its key')
    end
    imgui.TextUnformatted(how)
    if (name ~= nil) then imgui.TextUnformatted('Runs on ' .. name) end
    imgui.PopStyleColor()
    local keys = (name == nil) and keys_for(e.cmd) or nil -- (this box's keys)
    if keys ~= nil then
        local parts = {}
        for _, k in ipairs(keys) do parts[#parts + 1] = k.key .. ': ' .. k.what end
        imgui.PushStyleColor(ImGuiCol_Text, COL_HEAD)
        imgui.TextUnformatted('Keys  ' .. table.concat(parts, ',  '))
        imgui.PopStyleColor()
    end
    imgui.EndTooltip()
    imgui.PopStyleVar(2)
end
local function cells(line, cols, name, id)
    local dl, lh, wx = B.dl, B.lh, B.wx
    local _, top = xy(imgui.GetCursorScreenPos()) -- this line's top (after an item the cursor moves on)
    for _, c in ipairs(cols) do
        if (c.id == '|') then
            if (wx ~= nil) and (top ~= nil) then
                dl:AddLine(va(wx + c.x, top + 1), vb(wx + c.x, top + lh - 1), imgui.GetColorU32(COL_DIV), 1)
            end
        else
            local e = line[c.id]
            if (e ~= nil) then
                imgui.SameLine(c.x)
                local x, y = xy(imgui.GetCursorScreenPos())
                if imgui.Button(button_id(id, c.id), va(c.pw, lh)) and (e.cmd ~= nil) then run(name, e.cmd, e.ctrl) end
                if imgui.IsItemClicked(1) then
                    -- this box's pill: its Key row too (in its menu; a pill without one opens the Key row alone)
                    keyFor = ((name == nil) and (e.cmd ~= nil) and (inc ~= nil) and (inc.SetKey ~= nil))
                        and { cmd = e.cmd, title = (e.tip ~= nil) and e.tip[1] or e.cmd, id = c.id } or nil
                    if (e.menu ~= nil) then
                        menuFor, menuKey, menuCol = name, e.menu, e.col
                        imgui.OpenPopup((e.menu == 'wpn') and '##gcbar_wpn' or '##gcbar_mode')
                    elseif (keyFor ~= nil) then
                        menuFor = nil
                        imgui.OpenPopup('##gcbar_key')
                    end
                end
                tip(e, name)
                if (x ~= nil) and (y ~= nil) then
                    gcdisplay.Pill(dl, x, y + 1, x + c.pw, y + lh - 1, e.kind, e.col)
                    if (name == nil) and gcdisplay.ChangedSinceLoad(c.id) then -- a small dot: not its load value
                        dl:AddCircleFilled(va(x + c.pw - 3 * B.s, y + 3 * B.s), 1.8 * B.s, imgui.GetColorU32(COL_HEAD), 8)
                    end
                    local mine = (name == nil) and (e.key ~= nil) -- this box's key: the value cut short for it
                    dl:AddText(va(x + c.lead * B.s, y),
                        imgui.GetColorU32((e.kind == 'def') and COL_PILL_DIM or COL_PILL_TEXT), mine and e.cut or e.text)
                    if mine then key_cap(x + c.pw - (KEY_TAIL + CAP_PAD) * B.s - e.kw, y, e.kw, e.key) end
                end
            end
        end
    end
end
local function rule() -- a thin line between the bar and the dropped boxes, across the window
    local _, y = xy(imgui.GetCursorScreenPos())
    local ww = xy(imgui.GetWindowSize())
    if (B.wx ~= nil) and (y ~= nil) and (ww ~= nil) then
        B.dl:AddLine(va(B.wx, y - 2), vb(B.wx + ww, y - 2), imgui.GetColorU32(COL_DIV), 1)
    end
end
local function own_row(L)
    B.first = true
    if (headText ~= '') then -- set by Update
        job_box(Main .. tostring(MainLV or ''), job_col(Main), '/', Sub .. tostring(SubLV or ''), job_col(Sub))
    else
        put(headText, COL_HEAD)
    end
    -- labelled, so it doesn't read as HP
    put('Atk ', COL_KEY, 13); put(tostring(Attk), COL_HEAD, 0); hold(tostring(Attk), '0000')
    put('Def ', COL_KEY, 8); put(tostring(Def), COL_HEAD, 0); hold(tostring(Def), '0000')
    leadW[''] = lead_end()
    cells(L.lines[1], L.cols, nil, 'me')
end
local function alt_row(L, drop, i)
    local r = drop[i]
    B.first = true
    local x0, y0 = xy(imgui.GetCursorScreenPos())
    local short = r.Name
    local mj, sj = string.match(tostring(r.Job or ''), '^(%a+)'), string.match(tostring(r.Job or ''), '/(%a+)')
    local half = math.ceil(#short / 2)
    -- first half of the letters in the main job's colour, the rest the sub's, outlined the same
    job_box(string.sub(short, 1, half), job_col(mj), nil, string.sub(short, half + 1), job_col(sj or mj))
    put(tostring(r.Job or ''), COL_KEY, 13)
    if (gear ~= nil) and (x0 ~= nil) and (y0 ~= nil) then -- its name and job hovered: that box's gear (/meeb grid)
        local x1, y1 = xy(imgui.GetItemRectMax())
        if (x1 ~= nil) and (y1 ~= nil) and imgui.IsWindowHovered() and imgui.IsMouseHoveringRect(va(x0, y0), vb(x1, y1))
            then gear.AltTip(r.Name, r.Job) end
    end
    leadW[r.Name] = lead_end()
    cells(L.lines[i + 1], L.cols, r.Name, r.Name)
end

-- Lines and columns: rebuilt only when this box's modes, the dropped boxes or the text size change.
local L = { ver = -1, drop = false, unit = nil, keys = nil, lines = nil, names = nil, cols = nil }
local function layout(drop)
    local unit = textw('M')
    local keysOn = (cfg ~= nil) and (cfg.BarKeys ~= false)
    local ksrc, kver = key_source() -- a bind changed (/meeb key, the Key menu, a reload): the pills' keys again
    if (L.ver ~= version) or (L.drop ~= (drop or false)) or (L.unit ~= unit) or (L.keys ~= keysOn)
        or (L.ksrc ~= ksrc) or (L.kver ~= kver) or (L.cols == nil) then
        local lines, names = { own_line() }, { '' }
        for _, r in ipairs(drop or {}) do lines[#lines + 1] = alt_line(r); names[#names + 1] = r.Name end
        for _, e in pairs(lines[1]) do -- this box's key in each of its pills: the first (a plain one if bound)
            local ks = keysOn and keys_for(e.cmd) or nil
            e.key = (ks ~= nil) and ks[1].short or nil
            e.kw = (e.key ~= nil) and key_font(textw, e.key) or nil
            e.cut = nil
        end
        if (L.keys ~= keysOn) then colW = {} end -- keys on or off: the pills' widths again
        L.ver, L.drop, L.unit, L.keys, L.lines, L.names = version, drop or false, unit, keysOn, lines, names
        L.ksrc, L.kver = ksrc, kver
        L.cols = columns(lines)
        for _, c in ipairs(L.cols) do -- the pill has room for both (cut only if a value outgrew it since)
            local e = (c.id ~= '|') and lines[1][c.id] or nil
            if (e ~= nil) and (e.key ~= nil) then
                local room, t = c.pw - (c.lead + KEY_GAP + KEY_TAIL + 2 * CAP_PAD) * B.s - e.kw, e.text
                while (#t > 0) and (textw(t) > room) do t = string.sub(t, 1, -2) end
                e.cut = t
            end
        end
    end
    return L
end

-- Right-click on a pill: the weapon pill lists that box's weapon modes and slot picks side by side; any other mode
-- pill lists its values. A click runs the same command as typing it, by number (/wm 3, /mset 2), on that box.
-- Drawn like the bar: its background and edge, rounded; each value a pill-sized button, the current one drawn as
-- the bar draws it, the others as text with the pills' soft hover.
local MENU_COLS = { { 'Weapons', 'mode' }, { 'Main', 'main' }, { 'Sub', 'sub' }, { 'Range', 'range' },
    { 'Ammo', 'ammo' } }
local MENU_PAD, MENU_GAP, MENU_COL_GAP = { 8, 6 }, { 6, 2 }, 8
local function menu_lists(drop) -- the open menu's box: its lists and current values
    local lists, now = {}, {}
    if (menuFor == nil) then
        for k, c in pairs(Cycles) do lists[k], now[k] = c.Array, c.Array[c.Index] end
    elseif (hud ~= nil) and (hud.Lists ~= nil) then
        if (menuLists.name ~= menuFor) or (os.clock() > menuLists.until_) then -- read once a second, not every frame
            menuLists = { name = menuFor, lists = hud.Lists(menuFor) or {}, until_ = os.clock() + 1 }
        end
        lists = menuLists.lists
        for _, r in ipairs(drop or {}) do
            if (r.Name == menuFor) then
                for k, raw in pairs(r.Cycles or {}) do now[k] = (string.gsub(tostring(raw), '^~', '')) end
            end
        end
    end
    return lists, now
end
-- Pushed before a menu's BeginPopup (the popup reads them as it opens), popped after it whether it opened or not.
local function push_menu()
    imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, MENU_PAD)
    imgui.PushStyleVar(ImGuiStyleVar_ItemSpacing, MENU_GAP)
    imgui.PushStyleVar(ImGuiStyleVar_PopupRounding, 10)
    if (ImGuiStyleVar_FrameRounding ~= nil) then imgui.PushStyleVar(ImGuiStyleVar_FrameRounding, B.lh / 2); return 4 end
    return 3
end
local function label(text, x)
    if (x ~= nil) then imgui.SameLine(x) end
    imgui.PushStyleColor(ImGuiCol_Text, COL_KEY)
    imgui.TextUnformatted(text)
    imgui.PopStyleColor()
end
-- One value: a pill-sized button; the current one as its pill (kind, col), none dimmed.
local function menu_item(id, text, w, lead, current, kind, col, dim)
    local x, y = xy(imgui.GetCursorScreenPos())
    local clicked = imgui.Button(id, va(w, B.lh))
    if (x ~= nil) and (y ~= nil) then
        local dl = imgui.GetWindowDrawList() -- the menu's own
        if current then gcdisplay.Pill(dl, x, y + 1, x + w, y + B.lh - 1, kind, col) end
        dl:AddText(va(x + lead * B.s, y), imgui.GetColorU32(dim and COL_PILL_DIM or COL_PILL_TEXT), text)
    end
    return clicked
end
-- This box's menus end with '+ new mode...': /meeb edit opens on the new mode (gcinclude.EditorRequest). Not on another
-- box's line: its editor would open on that box's screen.
local NEW_MODE, ADD_PICK = '+ new mode...', '+ add...'
-- each column's last row on this box's weapon menu: what it asks /meeb edit for, and its hover text
local MENU_ADD = {
    Weapons = { NEW_MODE, 'wm', 'A /wm mode: /meeb edit opens on New set, Weapon_ typed (as its WEAPONS heading\'s '
        .. '+ /wm mode).' },
    Main = { ADD_PICK, 'MainModes', '/mw picks: /meeb edit Settings opens on MainModes. Every Main in a Weapon_ set is '
        .. 'one already.' },
    Sub = { ADD_PICK, 'SubModes', '/subw picks: /meeb edit Settings opens on SubModes. Every Sub in a Weapon_ set is one '
        .. 'already.' },
    Range = { ADD_PICK, 'RangeModes', '/rw picks: /meeb edit Settings opens on RangeModes. Every Range in a Weapon_ set '
        .. 'is one already.' },
    Ammo = { ADD_PICK, 'AmmoModes', '/ammoset picks: /meeb edit Settings opens on AmmoModes.' },
}
local function ctrl_down()
    local ok, io = pcall(imgui.GetIO)
    return ok and (io ~= nil) and (io.KeyCtrl == true)
end
local function menu_tip(text)
    imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, TIP_PAD)
    imgui.BeginTooltip()
    imgui.PushStyleColor(ImGuiCol_Text, COL_KEY)
    imgui.TextUnformatted(text)
    imgui.PopStyleColor()
    imgui.EndTooltip()
    imgui.PopStyleVar()
end
local function new_mode_item(id, x, w, kind, tipText, text)
    if (x ~= nil) then imgui.SameLine(x) end -- under its column
    if menu_item(id, text or NEW_MODE, w, gcdisplay.PILL_PLAIN_LEAD, false, 'plain', nil, true) then
        if (inc ~= nil) and (inc.EditorRequest ~= nil) then inc.EditorRequest(kind) end
        imgui.CloseCurrentPopup()
    end
    if imgui.IsItemHovered() then menu_tip(tipText) end
end
-- == The Key row (this box's pills, at the end of their menu): the pill's own key, Change (Ctrl Alt Shift Win, then
-- F1-F12; a taken one dimmed, its hover says what it runs) and Clear. inc.SetKey binds it now and saves Keybinds in
-- char.lua. ==
local KEY_FKEYS = { 'F1', 'F2', 'F3', 'F4', 'F5', 'F6', 'F7', 'F8', 'F9', 'F10', 'F11', 'F12' }
local KEY_MOD_ORDER = { { '^', 'Ctrl' }, { '!', 'Alt' }, { '+', 'Shift' }, { '@', 'Win' } }
local function key_said(ok, msg)
    if (inc == nil) then return end
    if ok and (inc.Say ~= nil) then inc.Say('Key: ' .. tostring(msg))
    elseif (not ok) and (inc.Err ~= nil) then inc.Err('Key: ' .. tostring(msg)) end
end
local function key_row()
    if (keyFor == nil) or (menuFor ~= nil) then return end
    local own = nil -- the pill's own key (its command's, not a group's: /dt in def)
    for _, k in ipairs(keys_for(keyFor.cmd) or {}) do
        if (k.word == keyFor.cmd) then own = k; break end
    end
    local wx = xy(imgui.GetWindowPos())
    local ww = xy(imgui.GetWindowSize())
    local _, y0 = xy(imgui.GetCursorScreenPos())
    if (wx ~= nil) and (ww ~= nil) and (ww > 12) and (y0 ~= nil) then -- a thin line above it, across the menu
        imgui.GetWindowDrawList():AddLine(va(wx + 6, y0 - 1), vb(wx + ww - 6, y0 - 1), imgui.GetColorU32(COL_DIV), 1)
    end
    label('Key')
    imgui.SameLine()
    imgui.PushStyleColor(ImGuiCol_Text, COL_HEAD)
    imgui.TextUnformatted((own ~= nil) and own.key or 'none')
    imgui.PopStyleColor()
    local bw = math.floor(textw('change') + 12 * B.s + 0.5)
    imgui.SameLine()
    if menu_item('##gcbar_keychg', keyFor.picking and 'close' or 'change', bw, gcdisplay.PILL_PLAIN_LEAD,
        keyFor.picking == true, 'plain', COL_KEY, false) then
        keyFor.picking = not keyFor.picking
        keyFor.mods = {} -- from the pill's key
        local m = (own ~= nil) and string.match(own.bind, '^([%^!%+@#]*)') or ''
        for _, mo in ipairs(KEY_MOD_ORDER) do keyFor.mods[mo[1]] = (string.find(m, mo[1], 1, true) ~= nil) end
    end
    if (own ~= nil) then
        imgui.SameLine()
        if menu_item('##gcbar_keyclr', 'clear', bw, gcdisplay.PILL_PLAIN_LEAD, false, 'plain', nil, true) then
            key_said(inc.SetKey(keyFor.cmd, own.bind, nil))
            imgui.CloseCurrentPopup()
        end
    end
    if not keyFor.picking then return end
    local mw = math.floor(textw('Shift') + 12 * B.s + 0.5)
    for i, mo in ipairs(KEY_MOD_ORDER) do
        if (i > 1) then imgui.SameLine() end
        local on = keyFor.mods[mo[1]] == true
        if menu_item('##gcbar_keymod' .. i, mo[2], mw, gcdisplay.PILL_PLAIN_LEAD, on, 'plain', COL_KEY, not on) then
            keyFor.mods[mo[1]] = not on
        end
    end
    local prefix = ''
    for _, mo in ipairs(KEY_MOD_ORDER) do if keyFor.mods[mo[1]] then prefix = prefix .. mo[1] end end
    local fw = math.floor(textw('F12') + 12 * B.s + 0.5)
    for i, f in ipairs(KEY_FKEYS) do
        if ((i - 1) % 6 ~= 0) then imgui.SameLine() end
        local key = prefix .. f
        local runs = key_runs(key)
        local mine = (own ~= nil) and (inc.KeyId(own.bind) == inc.KeyId(key))
        if menu_item('##gcbar_keyf' .. i, f, fw, gcdisplay.PILL_PLAIN_LEAD, mine, 'plain', COL_KEY,
            (runs ~= nil) and not mine) then
            key_said(inc.SetKey(keyFor.cmd, (own ~= nil) and own.bind or nil, key))
            imgui.CloseCurrentPopup()
        end
        if imgui.IsItemHovered() then
            menu_tip(key_name(key) .. ': ' .. (mine and 'this pill\'s key' or ((runs ~= nil)
                and ('runs ' .. runs .. ' now. Click: this pill\'s instead') or 'free. Click: this pill\'s key')))
        end
    end
end
local own_prefs, pref_skipped, pref_w, dragging, pref_row, scope_row, menu_footer, toggle_load_row
do
-- This box's menus, beside each mode value: drag the value to move it in the cycle; its dot button loads the job on
-- it, its slashed button skips it when cycling (gcinclude.SetModePref: saved in char.lua). Skipped values are dimmed.
local barDrag = nil -- { cname, index }: the value being dragged
local barScope = 'job' -- where this box's menus save: 'job' (this job) or 'all' (every job, char.lua Modes.all)
local PREF_GAP = 3
local COL_PREF_DIM, COL_SKIP = { 0.55, 0.55, 0.61, 0.55 }, { 1.00, 0.59, 0.55, 1.0 }
own_prefs = function() -- this box's, nil for another box's menu
    if (menuFor ~= nil) or (inc == nil) or (inc.ModePrefs == nil) or (inc.ActiveJobId == nil) then return nil end
    return inc.ModePrefs(inc.JobName(inc.ActiveJobId))
end
local function same_value(a, b) return (a ~= nil) and (b ~= nil) and (string.lower(tostring(a)) == string.lower(tostring(b))) end
pref_skipped = function(prefs, cname, v) -- dimmed in the menu
    return (prefs ~= nil) and gcdisplay.IsCycleSkipped(cname, v)
end
pref_w = function(prefs) -- the room the two buttons take after a value
    return (prefs ~= nil) and math.floor(2 * (B.lh + PREF_GAP * B.s) + 0.5) or 0
end
local function pref_said(ok, msg)
    if ok and (inc.Say ~= nil) then inc.Say(msg) elseif (not ok) and (inc.Err ~= nil) then inc.Err(msg) end
end
local function mouse_at()
    local ok, a, b = pcall(imgui.GetMousePos)
    if not ok then return nil end
    return xy(a, b)
end
dragging = function() return (barDrag ~= nil) end
-- After a value's menu_item (same line): its drag, then its two buttons.
pref_row = function(prefs, cname, v, i, n, tip) -- tip: the value's own click line
    local p = (prefs ~= nil) and prefs[cname] or nil
    if (p == nil) then return end
    local x1, y1 = xy(imgui.GetItemRectMin())
    local x2, y2 = xy(imgui.GetItemRectMax())
    if (barDrag == nil) and (n > 1) and imgui.IsItemActive() and (imgui.IsMouseDragging ~= nil) and imgui.IsMouseDragging(0) then
        barDrag = { cname, i, v }
    end
    local mx, my = mouse_at()
    local over = (mx ~= nil) and (x1 ~= nil) and (mx >= x1) and (mx <= x2) and (my >= y1) and (my <= y2)
    if (barDrag ~= nil) and (barDrag[1] == cname) and (barDrag[2] ~= i) and over then
        local ly = (barDrag[2] > i) and (y1 - 1) or (y2 + 1) -- where it lands
        imgui.GetWindowDrawList():AddLine(va(x1 + 4, ly), vb(x2 - 4, ly), imgui.GetColorU32(COL_HEAD), 2)
        if (imgui.IsMouseDown ~= nil) and not imgui.IsMouseDown(0) then
            pref_said(inc.SetModePref(cname, barDrag[3], 'move', i, barScope))
            barDrag = nil
        end
    elseif (barDrag ~= nil) and (barDrag[1] == cname) and (barDrag[2] == i) then
        menu_tip('Drop it on another value: it goes there')
    elseif (barDrag == nil) and imgui.IsItemHovered() then
        menu_tip((tip or 'Click: pick') .. ((n > 1) and '\nDrag: move it in the cycle' or ''))
    end
    local start, skip = same_value(p.start, v), gcdisplay.IsCycleSkipped(cname, v)
    local sz = B.lh
    -- settings.BarMenuHover: a row's buttons drawn only while the mouse is on its row (or while set)
    local quiet = (cfg ~= nil) and (cfg.BarMenuHover == true) and not ((my ~= nil) and (y1 ~= nil) and (my >= y1) and (my <= y2))
    for _, act in ipairs({ 'start', 'skip' }) do
        imgui.SameLine(0, PREF_GAP * B.s)
        local bx, by = xy(imgui.GetCursorScreenPos())
        local hit = imgui.Button('##gcbar_pf_' .. act .. cname .. '_' .. i, va(sz, sz))
        local hov = imgui.IsItemHovered()
        if (bx ~= nil) and (by ~= nil) and not (quiet and not ((act == 'start') and start) and not ((act == 'skip') and skip)) then
            local dl, cx, cy, r = imgui.GetWindowDrawList(), bx + sz / 2, by + sz / 2, sz * 0.24
            if (act == 'start') then
                if start then dl:AddCircleFilled(va(cx, cy), r, imgui.GetColorU32(COL_HEAD), 12)
                else dl:AddCircle(va(cx, cy), r, imgui.GetColorU32(hov and COL_KEY or COL_PREF_DIM), 12, 1.2) end
            else
                local c = imgui.GetColorU32(skip and COL_SKIP or (hov and COL_KEY or COL_PREF_DIM))
                dl:AddCircle(va(cx, cy), r, c, 12, 1.2)
                dl:AddLine(va(cx - r * 0.7, cy + r * 0.7), vb(cx + r * 0.7, cy - r * 0.7), c, 1.2)
            end
        end
        if hit and not dragging() then
            pref_said(inc.SetModePref(cname, v, act, nil, barScope))
        end
        if hov and not dragging() then
            menu_tip((act == 'start') and (start and 'Loads on ' .. tostring(v) .. '. Click: back to its usual value'
                or 'Click: load on ' .. tostring(v) .. ' after a reload or job change')
                or (skip and 'Skipped when cycling. Click: back in the cycle'
                or 'Click: skip it when cycling (its command and this menu still pick it)'))
        end
    end
end
-- A plain menu line as wide as its text: clicked or not. dim: drawn dimmed; on: as a set pill.
local function line_item(id, text, dim, on, x)
    if (x ~= nil) then imgui.SameLine(x) end
    return menu_item(id, text, math.floor(textw(text) + 12 * B.s + 0.5), gcdisplay.PILL_PLAIN_LEAD, on == true,
        'plain', nil, dim == true)
end
-- The top of this box's menus: where their changes save, this job or every job.
scope_row = function(prefs)
    if (prefs == nil) then return end
    local job = inc.JobName(inc.ActiveJobId) or 'this job'
    label('Save for')
    imgui.SameLine()
    for i, sc in ipairs({ { 'job', job }, { 'all', 'all jobs' } }) do
        if (i > 1) then imgui.SameLine() end
        if line_item('##gcbar_scope_' .. sc[1], sc[2], barScope ~= sc[1], barScope == sc[1]) then barScope = sc[1] end
        if imgui.IsItemHovered() then
            menu_tip((sc[1] == 'job') and ('Load-on, order and skips you set here: ' .. job .. ' only')
                or ('Load-on, order and skips you set here: every job (' .. job .. "'s own choice for the same thing "
                .. 'is taken out so it shows). A job\'s own still wins over all jobs.'))
        end
    end
end
-- A setting's number with - and + (step), saved in char.lua (gcinclude.SetCharSetting).
local function number_row(key, text, step, lo, hi)
    local v = tonumber((cfg ~= nil) and cfg[key]) or 0
    local job = (inc.JobSetsSetting ~= nil) and inc.JobSetsSetting(key)
    label(text .. ': ' .. ((v > 0) and tostring(v) or 'off') .. (job and '*' or ''))
    if job and imgui.IsItemHovered() then
        menu_tip((inc.JobName(inc.ActiveJobId) or 'This job') .. "'s job file sets " .. key .. ' itself: a change here '
            .. 'lasts until the next load. To keep one: /meeb edit Settings, This job (or take that line out)')
    end
    for i, d in ipairs({ { '-', -step }, { '+', step } }) do
        imgui.SameLine()
        local nv = math.max(lo, math.min(hi, v + d[2]))
        if line_item('##gcbar_num_' .. key .. i, d[1], nv == v) and (nv ~= v) then pref_said(inc.SetCharSetting(key, nv)) end
        if imgui.IsItemHovered() then menu_tip(key .. ' ' .. tostring(nv) .. ((nv == 0) and ' (off)' or '') .. '. Saved in char.lua') end
    end
    -- off in one click (0); on again: MeebSwap's default for it (else 50)
    imgui.SameLine()
    local d = tonumber((inc.DefaultSettings ~= nil) and inc.DefaultSettings[key]) or 0
    local back = (d > 0) and d or 50
    if line_item('##gcbar_numoff_' .. key, (v > 0) and 'off' or 'on', true) then
        pref_said(inc.SetCharSetting(key, (v > 0) and 0 or back))
    end
    if imgui.IsItemHovered() then
        menu_tip((v > 0) and ('Click: never (' .. key .. ' 0)') or ('Click: on again at ' .. back .. ' %'))
    end
end
-- A list setting: how many, and a link to it in /meeb edit Settings.
local function list_row(key, text)
    local v = (cfg ~= nil) and cfg[key] or nil
    local n = (type(v) == 'table') and #v or 0
    if line_item('##gcbar_list_' .. key, text .. ' (' .. n .. ')...', true) and (inc.EditorRequest ~= nil) then
        inc.EditorRequest('setting:' .. key)
        imgui.CloseCurrentPopup()
    end
    if imgui.IsItemHovered() then
        local names = {}
        for i, x in ipairs((type(v) == 'table') and v or {}) do if (i <= 8) then names[#names + 1] = tostring(x) end end
        menu_tip(((n > 0) and (table.concat(names, ', ') .. ((n > 8) and ', ...' or '') .. '\n') or '')
            .. 'Click: edit it in /meeb edit Settings (' .. key .. ')')
    end
end
-- Each pill's own settings in its menu
local PILL_SETTINGS = {
    IdleSet = function()
        number_row('RegenGearHPP', 'Idle_Regen below HP %', 5, 0, 100)
        number_row('RefreshGearMPP', 'Idle_Refresh below MP %', 5, 0, 100)
    end,
    Def = function() number_row('DTGearHPP', 'Dt by itself below HP %', 5, 0, 100) end,
    SIR = function() list_row('SIRSkip', 'Spells /sir skips') end,
    TH = function() list_row('THSkip', 'Spells /th skips') end,
}
-- The pill's word for BarHide (nil: the weapon pill, never hidden)
local function hide_word(id)
    if (id == 'Def') then return 'def' end
    return BAR_LABEL[id] or TOGGLE_LABEL[id]
end
-- The whole box back to the values it loaded with (each a click on its pill: the same commands)
local function back_to_load()
    local loads = gcdisplay.LoadValues()
    local order = { 'Weapons', 'Main', 'Sub', 'Range', 'Ammo' }
    local seen = {}
    for _, k in ipairs(order) do seen[k] = true end
    for k in pairs(loads.cycles) do if not seen[k] then order[#order + 1] = k end end
    local n = 0
    for _, k in ipairs(order) do
        local c = loads.cycles[k]
        if (c ~= nil) and (c.now ~= c.load) and (BAR_CMD[k] ~= nil) then
            run(nil, BAR_CMD[k] .. ' ' .. ((k == 'Hoxne') and string.lower(tostring(c.load)) or tostring(c.index)))
            n = n + 1
        end
    end
    for k, t in pairs(loads.toggles) do
        if (t.now ~= t.load) and (BAR_TCMD[k] ~= nil) then
            run(nil, BAR_TCMD[k])
            n = n + 1
        end
    end
    return n
end
-- The end of this box's menus: let go of a drag anywhere; per name its char.lua choices forgotten; the set it wears
-- in /meeb edit; off the bar; everything back to its load values.
menu_footer = function(prefs, names, id, setName)
    if (barDrag ~= nil) and (imgui.IsMouseDown ~= nil) and not imgui.IsMouseDown(0) then barDrag = nil end
    if (prefs == nil) then return end
    local x0, first = nil, true
    local function next_item()
        if first then
            local wx = xy(imgui.GetWindowPos())
            local ww = xy(imgui.GetWindowSize())
            local _, y0 = xy(imgui.GetCursorScreenPos())
            if (wx ~= nil) and (ww ~= nil) and (y0 ~= nil) and (ww > 12) then
                imgui.GetWindowDrawList():AddLine(va(wx + 6, y0 - 1), vb(wx + ww - 6, y0 - 1), imgui.GetColorU32(COL_DIV), 1)
            end
            first = false
        end
    end
    local sel = PILL_SETTINGS[id]
    if (sel ~= nil) then next_item(); sel() end
    for _, c in ipairs(names) do
        local p = prefs[c]
        if (p ~= nil) and (next(p.own) ~= nil) then
            local where = {}
            for _, l in pairs(p.own) do where[l] = true end
            for _, sc in ipairs({ 'job', 'all' }) do
                if where[sc] then
                    next_item()
                    local text = 'forget ' .. ((sc == 'all') and 'all jobs\'' or (inc.JobName(inc.ActiveJobId) .. '\'s'))
                        .. ' choices' .. ((#names > 1) and (' (' .. (TIP_NAME[c] or c) .. ')') or '')
                    if line_item('##gcbar_pf_reset' .. c .. sc, text, true) then pref_said(inc.SetModePref(c, nil, 'reset', nil, sc)) end
                    if imgui.IsItemHovered() then menu_tip('Takes them out of char.lua: the job file\'s (or all jobs\') come back') end
                end
            end
        end
    end
    if (setName ~= nil) and (inc.EditorMake ~= nil) then
        next_item()
        local have = (inc.FindSet ~= nil) and (inc.FindSet(setName) ~= nil)
        if line_item('##gcbar_edit', (have and 'edit set ' or 'make set ') .. setName, not have) then
            inc.EditorMake(setName)
            imgui.CloseCurrentPopup()
        end
        if imgui.IsItemHovered() then
            menu_tip(have and ('/meeb edit on ' .. setName) or ('No ' .. setName .. ' set yet: /meeb edit makes it (empty, unsaved) and opens it'))
        end
    end
    local word = hide_word(id)
    if (word ~= nil) and (inc.SetBarHide ~= nil) then
        next_item()
        if line_item('##gcbar_hide', 'hide from bar', true) then
            pref_said(inc.SetBarHide(word, true))
            imgui.CloseCurrentPopup()
        end
        if imgui.IsItemHovered() then menu_tip('Leaves the ' .. word .. ' pill off the bar; its command and key still work. Back: /meeb edit Settings, Bar & HUD (BarHide)') end
    end
    next_item()
    if line_item('##gcbar_back', 'all back to load values', true) then
        local n = back_to_load()
        if (inc.Say ~= nil) then inc.Say((n > 0) and ('Back to load values (' .. n .. ' changed)') or 'Already on the load values') end
        imgui.CloseCurrentPopup()
    end
    if imgui.IsItemHovered() then menu_tip('Every mode and toggle of this box back to what it had after the last load') end
end
-- A toggle's load-on: its dot button and name (this box's toggle menus)
toggle_load_row = function(prefs, name, text)
    local p = prefs[name]
    if (p == nil) then return end
    local on = inc.ToggleStart(name, p)
    local sz = B.lh
    local bx, by = xy(imgui.GetCursorScreenPos())
    local hit = imgui.Button('##gcbar_tl_' .. name, va(sz, sz))
    local hov = imgui.IsItemHovered()
    if (bx ~= nil) and (by ~= nil) then
        local dl, cx, cy, r = imgui.GetWindowDrawList(), bx + sz / 2, by + sz / 2, sz * 0.24
        if on then dl:AddCircleFilled(va(cx, cy), r, imgui.GetColorU32(COL_HEAD), 12)
        else dl:AddCircle(va(cx, cy), r, imgui.GetColorU32(hov and COL_KEY or COL_PREF_DIM), 12, 1.2) end
    end
    if hit then pref_said(inc.SetModePref(name, nil, 'start', not on, barScope)) end
    if hov then menu_tip(on and ('Loads on. Click: load off') or ('Loads off. Click: load on after a reload or job change')) end
    imgui.SameLine(0, PREF_GAP * B.s)
    label(text .. (on and ': loads on' or ': loads off'))
end
end
local function key_menu() -- a pill without a menu of its own (sir, kite, def...): its Key row alone
    local vars = push_menu()
    local shown = imgui.BeginPopup('##gcbar_key')
    if shown then
        if (keyFor ~= nil) then label(keyFor.title) end
        local prefs = own_prefs()
        local id = (keyFor ~= nil) and keyFor.id or nil
        local names = {}
        if (prefs ~= nil) and (id ~= nil) then
            scope_row(prefs)
            if (id == 'Def') then
                for _, d in ipairs(DEF_PARTS) do
                    if (prefs[d[1]] ~= nil) then
                        names[#names + 1] = d[1]
                        toggle_load_row(prefs, d[1], d[2])
                    end
                end
            elseif (prefs[id] ~= nil) then
                names[1] = id
                toggle_load_row(prefs, id, TOGGLE_LABEL[id] or id)
            end
        end
        local setName = nil
        if (#names == 1) and (inc.SetFor ~= nil) then setName = inc.SetFor(names[1]) end
        if (id == 'Def') and (inc.SetFor ~= nil) then setName = inc.SetFor('DTset') end
        menu_footer(prefs, names, id, setName)
        key_row()
        imgui.EndPopup()
    end
    imgui.PopStyleVar(vars)
    return shown
end
local function weapon_menu(drop)
    local vars = push_menu()
    local shown = imgui.BeginPopup('##gcbar_wpn')
    if shown then
        local lists, now = menu_lists(drop)
        local cols, rows = {}, 0
        local x = MENU_PAD[1] * B.s
        for _, mc in ipairs(MENU_COLS) do
            local list = lists[mc[1]]
            if (type(list) == 'table') and (#list > 1) then
                local c = { key = mc[1], label = mc[2], list = list, texts = {} }
                local w = textw(mc[2])
                if (menuFor == nil) and (MENU_ADD[mc[1]] ~= nil) then w = math.max(w, textw(MENU_ADD[mc[1]][1])) end
                for i, v in ipairs(list) do
                    c.texts[i] = (v == 'None') and 'none' or value_text(mc[1], v)
                    w = math.max(w, textw(c.texts[i]))
                end
                c.lead = gcdisplay.PILL_PLAIN_LEAD
                c.w = math.floor(w + (c.lead + gcdisplay.PILL_TAIL) * B.s + 0.5)
                c.x, x, rows = x, x + c.w + MENU_COL_GAP * B.s, math.max(rows, #list)
                cols[#cols + 1] = c
            end
        end
        if (#cols == 0) then
            label((menuFor ~= nil) and (menuFor .. ': no weapon lists shared yet') or 'No weapon modes or picks')
            if (menuFor == nil) then
                new_mode_item('##gcbar_newwm', nil, math.floor(textw(NEW_MODE) + 12 * B.s), 'wm',
                    'A /wm mode: /meeb edit opens on New set, Weapon_ typed.')
            end
        else
            local prefs = own_prefs()
            scope_row(prefs)
            if (prefs ~= nil) then -- each column wider by the two buttons
                local shift = 0
                for _, c in ipairs(cols) do c.x, shift = c.x + shift, shift + pref_w(prefs) end
            end
            for i, c in ipairs(cols) do label(c.label, (i > 1) and c.x or nil) end
            for r = 1, rows do
                for i, c in ipairs(cols) do
                    if (i > 1) then imgui.SameLine(c.x) end
                    local v = c.list[r]
                    if (v == nil) then
                        imgui.Dummy(va(c.w + pref_w(prefs), B.lh))
                    else
                        local current = (v == now[c.key])
                        local col = (c.key == 'Weapons') and menuCol or WEAPON_COL[item_class(v) or '']
                        if menu_item('##gcbar_mi' .. c.key .. '_' .. r, c.texts[r], c.w, c.lead, current, 'plain', col,
                            (v == 'None') or pref_skipped(prefs, c.key, v)) and not dragging() then
                            if (c.key == 'Weapons') and (menuFor == nil) and (v ~= 'None') and ctrl_down()
                                and (inc ~= nil) and (inc.EditorCommand ~= nil) then
                                inc.EditorCommand('Weapon_' .. v) -- ctrl+click: its set in /meeb edit
                            else
                                run(menuFor, BAR_CMD[c.key] .. ' ' .. r)
                            end
                            imgui.CloseCurrentPopup()
                        end
                        local wtip = ((c.key == 'Weapons') and (menuFor == nil) and (v ~= 'None'))
                            and ('Click: /wm ' .. string.lower(tostring(v)) .. '\nCtrl+click: edit Weapon_' .. v .. ' in /meeb edit')
                            or nil
                        if (prefs == nil) and (wtip ~= nil) and imgui.IsItemHovered() then menu_tip(wtip) end
                        pref_row(prefs, c.key, v, r, #c.list, wtip)
                    end
                end
            end
            local keys = {}
            for _, c in ipairs(cols) do keys[#keys + 1] = c.key end
            menu_footer(prefs, keys, 'wpn', nil)
            if (menuFor == nil) then -- one last row: + new mode... under the modes, + add... under each pick list
                for i, c in ipairs(cols) do
                    local a = MENU_ADD[c.key]
                    if (a ~= nil) then
                        new_mode_item('##gcbar_add' .. c.key, (i > 1) and c.x or nil, c.w, a[2], a[3], a[1])
                    elseif (i == 1) then
                        imgui.Dummy(va(c.w, B.lh))
                    end
                end
            end
        end
        key_row()
        imgui.EndPopup()
    end
    imgui.PopStyleVar(vars)
    return shown
end
local function mode_menu(drop)
    local vars = push_menu()
    local shown = imgui.BeginPopup('##gcbar_mode')
    if shown then
        local k = menuKey
        local lists, now = menu_lists(drop)
        local list = lists[k]
        label((TIP_NAME[k] or tostring(k)) .. ((menuFor ~= nil) and (' on ' .. menuFor) or ''))
        if (type(list) ~= 'table') or (#list == 0) then
            label((menuFor ~= nil) and 'not shared by that box yet' or 'no values')
        else
            local w = 0
            local own = (k == 'MeleeSet') and (menuFor == nil) -- this box's melee modes: + new mode...
            for _, v in ipairs(list) do w = math.max(w, textw(tostring(v) .. ' (no set)')) end
            if own then w = math.max(w, textw(NEW_MODE)) end
            w = math.floor(w + (gcdisplay.PILL_LEAD + gcdisplay.PILL_TAIL) * B.s + 0.5)
            local prefs = own_prefs()
            scope_row(prefs)
            for i, v in ipairs(list) do
                local kind, col = gcdisplay.ModeKind(k, v)
                -- the set it wears (this box): missing ones say so; ctrl+click opens or makes it in /meeb edit
                local setName, set = nil, nil
                if (prefs ~= nil) and (inc.SetFor ~= nil) then setName, set = inc.SetFor(k, v) end
                local text = tostring(v) .. (((setName ~= nil) and (set == nil)) and ' (no set)' or '')
                if menu_item('##gcbar_mi' .. tostring(k) .. '_' .. i, text, w, gcdisplay.PILL_LEAD, v == now[k],
                    kind, col, pref_skipped(prefs, k, v) or ((setName ~= nil) and (set == nil))) and not dragging() then
                    if (setName ~= nil) and ctrl_down() then
                        inc.EditorMake(setName)
                    else
                        run(menuFor, BAR_CMD[k] .. ' ' .. i)
                    end
                    imgui.CloseCurrentPopup()
                end
                pref_row(prefs, k, v, i, #list, (setName ~= nil)
                    and ('Click: pick\nCtrl+click: ' .. ((set ~= nil) and 'edit ' or 'make ') .. setName .. ' in /meeb edit') or nil)
            end
            menu_footer(prefs, { k }, k, nil)
            if own then
                new_mode_item('##gcbar_newms', nil, w, 'mset',
                    'A /mset mode of your own: /meeb edit opens on its popup (the name, then the sets to make for it).')
            end
        end
        key_row()
        imgui.EndPopup()
    end
    imgui.PopStyleVar(vars)
    return shown
end

local function bar_body(drop, open, up) -- drop: the other boxes (their columns hold even while shut)
    -- Pills, lines and outlines are drawn shapes on the window's draw list.
    B.dl, B.lh, B.wx = imgui.GetWindowDrawList(), imgui.GetTextLineHeight(), xy(imgui.GetWindowPos())
    B.first, B.gapNext, B.extra = true, nil, 0
    local s = B.s
    local lay = layout(drop)
    local lead = 0
    for _, n in ipairs(lay.names) do lead = math.max(lead, leadW[n] or 0) end
    local x, prevPill = lead, false
    for _, c in ipairs(lay.cols) do -- positions only: the lead moves with Atk/Def and the job text
        if (c.id == '|') then c.x = x + SEG * s; x = c.x + SEG * s; prevPill = false
        else
            if prevPill then x = x + PGAP * s end
            c.x, x, prevPill = x, x + c.pw, true
        end
    end
    B.endX = x -- the open drop's right end (window x): the auto spot leaves room for it, shut or open
    local n = open and #(drop or {}) or 0
    if up then -- the drop rises above the bar: the other boxes first, this box's line last (at the bottom)
        for i = 1, n do alt_row(lay, drop, i) end
        if (n > 0) then rule() end
        own_row(lay)
    else
        own_row(lay)
        if (n > 0) then rule() end
        for i = 1, n do alt_row(lay, drop, i) end
    end
    B.menu = weapon_menu(drop)
    B.menu = mode_menu(drop) or B.menu -- shown: the drop stays open (render_bar)
    B.menu = key_menu() or B.menu
    track_drag((up and (barH ~= nil)) and ((select(2, xy(imgui.GetWindowSize())) or barH) - barH) or 0)
end

-- Hovered with /meeb hud on: the other boxes drop in; in the screen's bottom half they rise above the bar instead.
local hoverUntil, closedFrames, dropUp, barW = 0, 0, false, nil
local function viewport_h() return imgui.GetMainViewport().Size.y end
local function viewport_w() return imgui.GetMainViewport().Size.x end
local function screen_h()
    local ok, h = pcall(viewport_h)
    return ok and tonumber(h) or nil
end
local function screen_w()
    local ok, w = pcall(viewport_w)
    return ok and tonumber(w) or nil
end
-- Made once, not every frame: imgui reads these when they are pushed and keeps none of them.
local BAR_PAD, BAR_GAP, PILL_PAD, PIVOT_BOTTOM = { 10, 1 }, { 5, 3 }, { 1, 0 }, { 0, 1 }
local COL_NONE, COL_PILL_HOVER = { 0, 0, 0, 0 }, { 1, 1, 1, 0.12 }
local barBg, barPos, barFlags = { COL_BAR_BG[1], COL_BAR_BG[2], COL_BAR_BG[3], 0.70 }, { 0, 0 }, nil
local menuBg = { COL_BAR_BG[1], COL_BAR_BG[2], COL_BAR_BG[3], 0.94 } -- menus and hover text: the bar's, nearly opaque
-- Hidden with the game's interface (its hide-UI key), in cutscenes and while zoning, as Thorny's tHotBar and
-- luashitaview do (same FFXiMain signatures); also when Ashita's own GUI is hidden.
local pInterfaceHidden, pEventSystem = 0, 0
if (ashita ~= nil) and (ashita.memory ~= nil) then
    pInterfaceHidden = ashita.memory.find('FFXiMain.dll', 0,
        '8B4424046A016A0050B9????????E8????????F6D81BC040C3', 0, 0) or 0
    pEventSystem = ashita.memory.find('FFXiMain.dll', 0,
        'A0????????84C0741AA1????????85C0741166A1????????663B05????????0F94C0C3', 0, 0) or 0
end
local function ui_hidden()
    if (pInterfaceHidden ~= 0) then
        local ptr = ashita.memory.read_uint32(pInterfaceHidden + 10)
        if (ptr ~= 0) and (ashita.memory.read_uint8(ptr + 0xB4) == 1) then return true end
    end
    if (pEventSystem ~= 0) then
        local ptr = ashita.memory.read_uint32(pEventSystem + 1)
        if (ptr ~= 0) and (ashita.memory.read_uint8(ptr) == 1) then return true end
    end
    if (AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0) == 0) then return true end -- zoning
    return (AshitaCore:GetGuiManager():GetVisible() == false)
end
function gcdisplay.UiHidden() -- for /meeb grid's window: hidden when the bar is
    local ok, hidden = pcall(ui_hidden)
    return ok and (hidden == true)
end

-- /meeb bar scale: Ashita's ImGui (1.92) sizes a font when it is pushed (PushFont(font, size)); an older one has
-- SetWindowFontScale. True when a font was pushed (popped before End).
local function scale_font(s)
    if (imgui.SetWindowFontScale ~= nil) then imgui.SetWindowFontScale(s); return false end
    return pcall(function() imgui.PushFont(imgui.GetFont(), imgui.GetStyle().FontSizeBase * s) end) == true
end

-- Hovered with /meeb hud on: the other boxes drop in; in the screen's bottom half they rise above the bar instead.
local function render_bar()
    if (cfg == nil) or (cfg.DisplayBar ~= true) then return end
    local okHidden, hidden = pcall(ui_hidden) -- a failed read never costs the bar
    if okHidden and hidden then return end
    local now = os.clock()
    local drop = (hud ~= nil) and hud.DropRows() or nil
    local open = (drop ~= nil) and (#drop > 0) and ((now < hoverUntil) or B.menu) -- B.menu: a menu shown last frame
    local held = imgui.IsMouseDown(0)
    if held then heldSeen = true end
    -- Not dragged yet (DisplayBarX unset, or /meeb bar pos auto): centred at the top, or with the drop on (/meeb hud,
    -- HUDOwners) at the right, leaving room for the open drop (shut, it ends short of the edge); re-placed when that
    -- width changes.
    local tx, ty = tonumber(cfg.DisplayBarX), cfg.DisplayBarY or 0
    if (tx == nil) then
        local sw = screen_w()
        local fullW = (B.endX ~= nil) and (B.endX + BAR_PAD[1] + 1) or barW -- open width: opening never moves the bar
        tx = ((sw ~= nil) and (barW ~= nil)) and math.max(0,
            math.floor((drop ~= nil) and (sw - (fullW or barW)) or ((sw - barW) / 2))) or 300
        if (tx ~= placedX) and not held then barPlaced = false end
    end
    if not held then
        local sh = screen_h()
        dropUp = (sh ~= nil) and ((ty + (barH or 0) / 2) > sh / 2)
    end
    local up = open and dropUp and (barH ~= nil)
    if up and not held then -- pin this box's line (the bottom) where it is
        barPos[1], barPos[2] = tx, ty + barH
        imgui.SetNextWindowPos(barPos, ImGuiCond_Always, PIVOT_BOTTOM)
        placedX, placedY, barPlaced = tx, ty, false
    elseif (not barPlaced) and not held then
        barPos[1], barPos[2] = tx, ty
        imgui.SetNextWindowPos(barPos, ImGuiCond_Always)
        placedX, placedY, barPlaced = tx, ty, true
    end
    if (barFlags == nil) then
        barFlags = bit.bor(ImGuiWindowFlags_AlwaysAutoResize, ImGuiWindowFlags_NoFocusOnAppearing,
            ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoScrollbar, ImGuiWindowFlags_NoResize)
    end
    imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, BAR_PAD) -- 1px above and below the text: room for the job outline
    imgui.PushStyleVar(ImGuiStyleVar_ItemSpacing, BAR_GAP) -- 3px between dropped lines
    imgui.PushStyleVar(ImGuiStyleVar_WindowRounding, 12) -- a capsule
    imgui.PushStyleVar(ImGuiStyleVar_WindowBorderSize, 1)
    imgui.PushStyleVar(ImGuiStyleVar_PopupBorderSize, 1)
    -- pills are borderless buttons under their drawn outline: hovered, a soft fill as round as the pill
    local styleVars = 5
    if (ImGuiStyleVar_FramePadding ~= nil) then
        imgui.PushStyleVar(ImGuiStyleVar_FramePadding, PILL_PAD); styleVars = styleVars + 1
    end
    if (ImGuiStyleVar_FrameBorderSize ~= nil) then
        imgui.PushStyleVar(ImGuiStyleVar_FrameBorderSize, 0); styleVars = styleVars + 1
    end
    if (ImGuiStyleVar_FrameRounding ~= nil) then
        imgui.PushStyleVar(ImGuiStyleVar_FrameRounding, 7); styleVars = styleVars + 1
    end
    imgui.PushStyleColor(ImGuiCol_WindowBg, barBg)
    imgui.PushStyleColor(ImGuiCol_PopupBg, menuBg) -- the menus and hover text opened from the bar
    imgui.PushStyleColor(ImGuiCol_Border, COL_EDGE)
    imgui.PushStyleColor(ImGuiCol_Button, COL_NONE)
    imgui.PushStyleColor(ImGuiCol_ButtonHovered, COL_PILL_HOVER)
    imgui.PushStyleColor(ImGuiCol_ButtonActive, COL_PILL_HOVER)
    local ok, why, pushed = true, nil, false
    if imgui.Begin('GC##gcdisplay_bar', true, barFlags) then
        B.s = tonumber(cfg.DisplayBarScale) or 1
        if (B.s ~= 1) then
            pushed = scale_font(B.s)
            -- neither way: pills stay matched to the text
            if (not pushed) and (imgui.SetWindowFontScale == nil) then B.s = 1 end
        end
        -- an error here must not skip End/PopStyleVar, or ImGui asserts every frame after (as in gchud)
        ok, why = pcall(bar_body, drop, open, up)
        -- a menu open: the drop stays
        if ((imgui.IsWindowHovered ~= nil) and imgui.IsWindowHovered()) or B.menu then hoverUntil = now + 0.6 end
        closedFrames = open and 0 or (closedFrames + 1)
        local w = xy(imgui.GetWindowSize())
        if (w ~= nil) and (w > 0) then barW = math.floor(w + 0.5) end
        if (closedFrames >= 3) then -- the bar's own height, once the window has fit it
            local _, h = xy(imgui.GetWindowSize())
            if (h ~= nil) and (h > 0) then barH = h end
        end
        if pushed then imgui.PopFont() end
    end
    imgui.End()
    imgui.PopStyleColor(6)
    imgui.PopStyleVar(styleVars)
    if (ok ~= true) then error(why, 0) end
end

function gcdisplay.BarCommand(args)
    if (cfg == nil) then return end
    local arg = (args[2] ~= nil) and string.lower(args[2]) or nil
    if (arg == 'pos') and (tonumber(args[3]) ~= nil) and (tonumber(args[4]) ~= nil) then
        cfg.DisplayBarX, cfg.DisplayBarY = tonumber(args[3]), tonumber(args[4])
        barPlaced = false
        bar_save()
        return
    -- back to the auto spot
    elseif (arg == 'reset') or ((arg == 'pos') and (string.lower(tostring(args[3])) == 'auto')) then
        cfg.DisplayBarX, cfg.DisplayBarY = nil, 0
        barPlaced = false
        bar_save()
        return
    elseif (arg == 'scale') then -- /meeb bar scale [0.5-3]: text and pills, saved per character
        local n = tonumber(args[3])
        if (n == nil) then
            say('Bar scale: ' .. tostring(tonumber(cfg.DisplayBarScale) or 1) .. ' (/meeb bar scale 0.5-3)'); return
        end
        cfg.DisplayBarScale = math.max(0.5, math.min(3, n))
        barPlaced = false
        bar_save()
        say('Bar scale: ' .. tostring(cfg.DisplayBarScale))
        return
    -- /meeb bar theme [name|meebui|meebswap]: try a preset until reload (Theme in char.lua keeps one)
    elseif (arg == 'theme') then
        local presets = gctheme()
        local want = (args[3] ~= nil) and string.lower(args[3]) or nil
        if (want == nil) then
            say('Theme: ' .. (gcdisplay.Theme or 'goomswap') .. '. Presets: ' .. table.concat(presets.ORDER, ' ')
                .. '; MeebUI (follow MeebUI), meebswap (own colours)')
            return
        end
        local name = (want == 'goomui') and presets.Resolve(nil, presets.GoomuiText()) or presets.Resolve(want)
        if (name == nil) and (want ~= 'goomswap') and (want ~= 'goomui') then
            err('No theme ' .. want .. ' (/meeb bar theme lists them)')
            return
        end
        followGoomui = (want == 'goomui')
        gcdisplay.ApplyTheme(name)
        say('Theme: ' .. (name or 'goomswap'))
        return
    elseif (arg == 'keys') then -- /meeb bar keys [on|off]: each mode's key in its pill; saved per character (it wins)
        local v = (args[3] ~= nil) and string.lower(args[3]) or nil
        if (v ~= nil) and (v ~= 'on') and (v ~= 'off') then err('usage: /meeb bar keys [on|off]'); return end
        local on = (v == 'on') or ((v == nil) and (cfg.BarKeys == false))
        cfg.BarKeys, keysSaved = on, on and 'on' or 'off'
        bar_save()
        say('Keys in the bar: ' .. (on and 'On' or 'Off'))
        return
    elseif (arg == 'on') then cfg.DisplayBar = true
    elseif (arg == 'off') then cfg.DisplayBar = false
    elseif (arg == nil) then cfg.DisplayBar = (cfg.DisplayBar ~= true)
    else
        err('usage: /meeb bar [on|off|pos x y|reset|scale N|theme name|keys on|off]')
        return
    end
    gcdisplay.Update()
    barPlaced = false
    bar_save()
    say('Display bar: ' .. (cfg.DisplayBar and 'On' or 'Off'))
end

function gcdisplay.Unload()
    ashita.events.unregister('d3d_present', 'gcdisplay_bar')
end

function gcdisplay.Initialize(settings, include)
    cfg = settings
    inc = include
    barPlaced = false
    pcall(bar_load)
    pcall(function() gcdisplay.ApplyTheme(gctheme().Resolve(settings.Theme or nil, gctheme().GoomuiText())) end)
    followGoomui, goomuiNext = (type(settings.Theme) ~= 'string'), 0
    gcdisplay.Update()
    ashita.events.register('d3d_present', 'gcdisplay_bar', function ()
        local t0 = (inc ~= nil) and (inc.Perf ~= nil) and inc.PerfNow() or nil -- /meeb perf
        if followGoomui then pcall(follow_goomui) end
        local ok, why = xpcall(render_bar, debug.traceback)
        if (t0 ~= nil) then inc.PerfAdd('bar', t0) end
        if (not ok) and (cfg ~= nil) and (cfg.DisplayBar == true) then
            cfg.DisplayBar = false
            if (inc ~= nil) then inc.Crash('Display bar off after an error', why) else err('Display bar off after an error: ' .. tostring(why)) end
        end
    end)
end

return gcdisplay