-- /meeb help: MeebSwap's commands in a window (search box, one row per topic) instead of ~30 chat lines.
-- /meeb help again closes it; /meeb help chat prints the list in chat as before. Loaded on first use (gcinclude.Help).
-- Topic colour: the bar's colour preset (gcdisplay.Theme), its MP shade; MeebSwap's own blue without one.
local gchelp = {}

local imgui = require('imgui')

local inc = nil -- gcinclude (Open)
local open = { false } -- the window's X sets [1] false
local search = { '' }
local registered = false

local TOPIC = { 0.55, 0.75, 1.0, 1.0 }
local DIM = { 0.65, 0.67, 0.72, 1.0 }
local TABLE_FLAGS = bit.bor(ImGuiTableFlags_RowBg or 0, ImGuiTableFlags_BordersInnerH or 0,
    ImGuiTableFlags_SizingStretchProp or 0)

local themeMod, themeKey = nil, nil
local function colours()
    local key = ((gcdisplay ~= nil) and gcdisplay.Theme) or 'goomswap'
    if (key == themeKey) then return end
    themeKey = key
    if (themeMod == nil) then
        local ok, m = pcall(gFunc.LoadFile, 'common\\gctheme.lua')
        themeMod = (ok and (type(m) == 'table')) and m or false
    end
    local c = (themeMod and (key ~= 'goomswap')) and themeMod.Color(key, 'mp') or nil
    if (c ~= nil) then TOPIC[1], TOPIC[2], TOPIC[3] = c[1], c[2], c[3] else TOPIC[1], TOPIC[2], TOPIC[3] = 0.55, 0.75, 1.0 end
end

local rows = {} -- { topic, text, find } from gcinclude.HelpRows, made on Open
local function filtered()
    local q = string.lower(string.match(search[1] or '', '^%s*(.-)%s*$'))
    if (q == '') then return rows end
    local out = {}
    for _, r in ipairs(rows) do
        if (string.find(r.find, q, 1, true) ~= nil) then out[#out + 1] = r end
    end
    return out
end

local function body()
    imgui.TextColored(TOPIC, 'MeebSwap ' .. tostring(inc.Version))
    imgui.SameLine()
    imgui.TextColored(DIM, 'docs: github.com/ary1l/meebswap')
    imgui.TextColored(DIM, 'Search')
    imgui.SameLine()
    imgui.SetNextItemWidth(-1)
    imgui.InputText('##gchelp_search', search, 64)
    imgui.Spacing()
    imgui.BeginChild('##gchelp_list', { 0, -imgui.GetFrameHeightWithSpacing() }, 0)
    local list = filtered()
    if (#list == 0) then
        imgui.TextColored(DIM, 'No command matches.')
    elseif imgui.BeginTable('##gchelp_table', 2, TABLE_FLAGS) then
        imgui.TableSetupColumn('Topic', 0, 0.22)
        imgui.TableSetupColumn('Commands', 0, 1.0)
        for _, r in ipairs(list) do
            imgui.TableNextRow()
            imgui.TableNextColumn()
            imgui.TextColored(TOPIC, r.topic)
            imgui.TableNextColumn()
            imgui.TextWrapped(r.text)
        end
        imgui.EndTable()
    end
    imgui.EndChild()
    imgui.TextColored(DIM, '/meeb help again closes this. /meeb help chat prints the list in chat.')
end

local function render()
    if not open[1] then return end
    colours()
    local fs = imgui.GetFontSize()
    imgui.SetNextWindowSize({ fs * 46, fs * 32 }, ImGuiCond_FirstUseEver)
    local display = imgui.GetIO().DisplaySize
    if (display ~= nil) and (imgui.SetNextWindowPos ~= nil) then -- the middle of the screen the first time
        imgui.SetNextWindowPos({ (display.x or display[1]) / 2, (display.y or display[2]) / 2 },
            ImGuiCond_FirstUseEver or 4, { 0.5, 0.5 })
    end
    local ok, why = true, nil
    if imgui.Begin('MeebSwap help###gchelp', open, ImGuiWindowFlags_NoCollapse) then ok, why = pcall(body) end
    imgui.End()
    if not ok then error(why, 0) end
end

local function present()
    local ok, why = xpcall(render, debug.traceback)
    if not ok then
        open[1] = false
        if (inc ~= nil) then inc.Crash('Help window closed after an error', why) end
    end
    if not open[1] then gchelp.Stop() end -- closed (X, /meeb help, an error): no per-frame work
end

function gchelp.IsOpen() return open[1] == true end

function gchelp.Open(gcinclude)
    inc = gcinclude
    rows = {}
    for _, r in ipairs(inc.HelpRows()) do
        rows[#rows + 1] = { topic = r[1], text = r[2], find = string.lower(r[1] .. ' ' .. r[2]) }
    end
    open[1], themeKey = true, nil
    if not registered then
        ashita.events.register('d3d_present', 'gchelp_render', present)
        registered = true
    end
end

function gchelp.Stop()
    open[1] = false
    if registered then
        ashita.events.unregister('d3d_present', 'gchelp_render')
        registered = false
    end
end

return gchelp
