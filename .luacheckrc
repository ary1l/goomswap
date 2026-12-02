-- luacheck (lunarmodules/luacheck), from the repo root: luacheck .  (CI runs it.)
-- GoomSwap runs in Ashita v4's LuaJIT under LuAshitacast. Their globals are listed here, so a misspelt name is not.
std = 'luajit'
max_line_length = false
unused_args = false -- handlers and callbacks take what their caller passes
-- kept on purpose: shadowing (4xx), an empty branch holding a comment (542), not (a < b) in the rule engine (581)
ignore = { '4', '542', '581' }
exclude_files = { 'tests/.lac/**' }

local function join(...)
    local out = {}
    for _, list in ipairs({ ... }) do for _, v in ipairs(list) do out[#out + 1] = v end end
    return out
end

-- Ashita v4 (and its imgui constants)
local ASHITA = { 'AshitaCore', 'ashita', 'chat', 'struct', 'T', 'imgui', 'addon' }
local IMGUI = {
    'ImGuiChildFlags_AlwaysUseWindowPadding', 'ImGuiChildFlags_AutoResizeY', 'ImGuiChildFlags_Border', 'ImGuiChildFlags_Borders',
    'ImGuiCol_Border', 'ImGuiCol_Button', 'ImGuiCol_ButtonActive', 'ImGuiCol_ButtonHovered',
    'ImGuiCol_CheckMark', 'ImGuiCol_ChildBg', 'ImGuiCol_FrameBg', 'ImGuiCol_FrameBgActive',
    'ImGuiCol_FrameBgHovered', 'ImGuiCol_Header', 'ImGuiCol_HeaderActive', 'ImGuiCol_HeaderHovered',
    'ImGuiCol_PopupBg', 'ImGuiCol_ResizeGrip', 'ImGuiCol_ResizeGripActive', 'ImGuiCol_ResizeGripHovered',
    'ImGuiCol_ScrollbarBg', 'ImGuiCol_ScrollbarGrab', 'ImGuiCol_ScrollbarGrabActive', 'ImGuiCol_ScrollbarGrabHovered',
    'ImGuiCol_Separator', 'ImGuiCol_TableBorderLight', 'ImGuiCol_TableBorderStrong', 'ImGuiCol_TableHeaderBg',
    'ImGuiCol_TableRowBg', 'ImGuiCol_TableRowBgAlt', 'ImGuiCol_Text', 'ImGuiCol_TitleBg',
    'ImGuiCol_TitleBgActive', 'ImGuiCol_TitleBgCollapsed', 'ImGuiCol_WindowBg', 'ImGuiCond_Always',
    'ImGuiCond_Appearing', 'ImGuiCond_FirstUseEver', 'ImGuiHoveredFlags_AllowWhenDisabled', 'ImGuiSelectableFlags_NoAutoClosePopups',
    'ImGuiStyleVar_Alpha', 'ImGuiStyleVar_ButtonTextAlign', 'ImGuiStyleVar_ChildBorderSize', 'ImGuiStyleVar_ChildRounding',
    'ImGuiStyleVar_FrameBorderSize', 'ImGuiStyleVar_FramePadding', 'ImGuiStyleVar_FrameRounding', 'ImGuiStyleVar_GrabRounding',
    'ImGuiStyleVar_ItemSpacing', 'ImGuiStyleVar_PopupBorderSize', 'ImGuiStyleVar_PopupRounding', 'ImGuiStyleVar_ScrollbarRounding',
    'ImGuiStyleVar_ScrollbarSize', 'ImGuiStyleVar_SelectableTextAlign', 'ImGuiStyleVar_WindowBorderSize', 'ImGuiStyleVar_WindowPadding',
    'ImGuiStyleVar_WindowRounding', 'ImGuiTableBgTarget_RowBg0', 'ImGuiTableColumnFlags_WidthStretch', 'ImGuiTableFlags_Borders',
    'ImGuiTableFlags_BordersInnerH', 'ImGuiTableFlags_RowBg', 'ImGuiTableFlags_SizingStretchProp', 'ImGuiTreeNodeFlags_AllowOverlap',
    'ImGuiTreeNodeFlags_Framed', 'ImGuiTreeNodeFlags_NoTreePushOnOpen', 'ImGuiTreeNodeFlags_SpanAvailWidth', 'ImGuiWindowFlags_AlwaysAutoResize',
    'ImGuiWindowFlags_NoBackground', 'ImGuiWindowFlags_NoBringToFrontOnFocus', 'ImGuiWindowFlags_NoCollapse', 'ImGuiWindowFlags_NoDecoration',
    'ImGuiWindowFlags_NoFocusOnAppearing', 'ImGuiWindowFlags_NoInputs', 'ImGuiWindowFlags_NoMove', 'ImGuiWindowFlags_NoNav',
    'ImGuiWindowFlags_NoResize', 'ImGuiWindowFlags_NoSavedSettings', 'ImGuiWindowFlags_NoScrollbar', 'ImGuiWindowFlags_NoTitleBar',
}
-- LuAshitacast: GoomSwap wraps some of these (gFunc.Equip, gEquip.ProcessBuffer...) and sets settings
local LAC = { 'gFunc', 'gData', 'gEquip', 'gState', 'gSettings', 'gProfile', 'gPacketHandlers', 'gDefaultSettings' }
-- GoomSwap's own: modules shared between files, and state that outlives /lac reload
local GOOMSWAP = {
    'gcinclude', 'gcdisplay', 'gcauto', 'gcaction', 'gchud', 'gcmove', 'gclink', 'gcgear',
    'GoomSwapActive', 'GoomSwapReady', 'GoomSwapCommands', 'GoomSwapFallback', 'GoomSwapNextShown',
    'GcRecords', 'GcWornBy', 'GcEncumbrance', 'GcLastJob', 'GcAppOn', 'GcAppMenu', 'GcEditLook', 'GcEditSession',
    'GcEditReopen', 'GcEditFold', 'GcEditSpacing', 'GcSpacingPick', 'GcPngSource', 'GcIconSource',
}

-- Ashita's sugar library adds these to strings (and T{} to tables)
local STRING = { fields = { 'append', 'args', 'contains', 'fmt', 'trimend' } }

read_globals = join(ASHITA, IMGUI)
read_globals.string = STRING
globals = join(LAC, GOOMSWAP)

-- the companion app stands in for Ashita and LuAshitacast (src/shim), inside LÖVE
files['companion/src'] = { globals = join(ASHITA, IMGUI, LAC, GOOMSWAP, { 'love' }) }
-- the tests do too (tests/harness), and set love for the app's link
files['tests'] = { globals = join(ASHITA, IMGUI, LAC, GOOMSWAP, { 'love', 'print', 'loadfile', 'gConfigGUI',
    'gPreservedGlobalKeys', 'os', 'string', 'io' }) }
