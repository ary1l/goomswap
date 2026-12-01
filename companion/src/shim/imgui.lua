-- Ashita v4's imgui, as GoomSwap's editor calls it, on cimgui-love (Dear ImGui for LÖVE).
-- Ashita's binding takes and gives Lua values: vectors and colours as tables ({ x, y }, { r, g, b, a }), a checkbox's
-- or window's open state as { true }, a text box as { 'text' } with its size; vector results come back as two
-- numbers. cimgui-love takes FFI values (ImVec2, bool*, char[]) and names overloads (BeginChild_Str...). Each
-- function the editor uses is mapped here, one by one; anything else is nil (the editor checks `imgui.X ~= nil`).
local ffi = require('ffi')
local bit = require('bit')

return function(C, textures)
    local A = {}

    -- every ImGui constant as a global, as Ashita's imgui.lua has them (ImGuiCol_Text, ImGuiWindowFlags_NoMove...)
    for k, v in pairs(C) do
        if (type(v) == 'number') and string.match(k, '^ImGui') then _G[k] = v end
    end
    ImGuiChildFlags_Border = ImGuiChildFlags_Border or ImGuiChildFlags_Borders -- the pre-1.91 name

    local vec2, vec4 = ffi.typeof('ImVec2'), ffi.typeof('ImVec4')
    local function V2(t, dx, dy)
        if t == nil then return vec2(dx or 0, dy or 0) end
        if type(t) == 'cdata' then return t end
        return vec2(tonumber(t.x or t[1]) or 0, tonumber(t.y or t[2]) or 0)
    end
    -- colours: the editor's palette tables, reused every frame; a table's ImVec4 is kept while its values stay
    local colours = setmetatable({}, { __mode = 'k' })
    local function V4(t)
        if type(t) == 'cdata' then return t end
        local r, g, b, a = tonumber(t.r or t[1]) or 0, tonumber(t.g or t[2]) or 0, tonumber(t.b or t[3]) or 0,
            tonumber(t.a or t[4]) or 1
        local c = colours[t]
        if (c ~= nil) and (c[1] == r) and (c[2] == g) and (c[3] == b) and (c[4] == a) then return c[5] end
        local v = vec4(r, g, b, a)
        colours[t] = { r, g, b, a, v }
        return v
    end
    local function xy(v) return v.x, v.y end
    local boolBox = ffi.new('bool[1]')

    -- == windows ==
    -- A Begin whose title matches A.FillTitle (the set editor) fills the app's window: no title bar, no moving.
    A.FillTitle = nil
    A.FillRect = nil -- function() -> x, y, w, h
    -- Another window the editor opens (GoomSwap settings) stays inside the app's: in game it floats over the game,
    -- here nothing past the app's edges shows it. Moved back in, and made to fit, every frame.
    local function keep_inside()
        local x, y, w, h = A.FillRect()
        local p, s = C.GetWindowPos(), C.GetWindowSize()
        local sw, sh = math.min(s.x, w), math.min(s.y, h)
        if (sw < s.x) or (sh < s.y) then C.SetWindowSize_Vec2(vec2(sw, sh), 0) end
        local nx, ny = math.max(x, math.min(p.x, x + w - sw)), math.max(y, math.min(p.y, y + h - sh))
        if (nx ~= p.x) or (ny ~= p.y) then C.SetWindowPos_Vec2(vec2(nx, ny), 0) end
    end
    function A.Begin(name, open, flags)
        flags = flags or 0
        local fill = (A.FillTitle ~= nil) and (string.find(name, A.FillTitle, 1, true) ~= nil) and (A.FillRect ~= nil)
        if fill then
            local x, y, w, h = A.FillRect()
            C.SetNextWindowPos(vec2(x, y), ImGuiCond_Always)
            C.SetNextWindowSize(vec2(w, h), ImGuiCond_Always)
            flags = bit.bor(flags, ImGuiWindowFlags_NoMove, ImGuiWindowFlags_NoResize, ImGuiWindowFlags_NoCollapse,
                ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoBringToFrontOnFocus)
            open = nil
        end
        local p = nil
        if type(open) == 'table' then
            boolBox[0] = open[1] ~= false
            p = boolBox
        end
        local shown = C.Begin(name, p, flags)
        if p ~= nil then open[1] = boolBox[0] end
        if not fill and (A.FillRect ~= nil) then keep_inside() end
        return shown
    end
    function A.End() C.End() end
    function A.BeginChild(id, size, childFlags, windowFlags)
        if type(childFlags) == 'boolean' then childFlags = childFlags and ImGuiChildFlags_Borders or 0 end
        return C.BeginChild_Str(id, V2(size), childFlags or 0, windowFlags or 0)
    end
    function A.EndChild() C.EndChild() end
    function A.SetNextWindowPos(pos, cond, pivot) C.SetNextWindowPos(V2(pos), cond or 0, V2(pivot)) end
    function A.SetNextWindowSize(size, cond) C.SetNextWindowSize(V2(size), cond or 0) end
    function A.SetNextWindowSizeConstraints(min, max) C.SetNextWindowSizeConstraints(V2(min), V2(max), nil, nil) end
    function A.SetNextWindowFocus() C.SetNextWindowFocus() end
    function A.GetWindowPos() return xy(C.GetWindowPos()) end
    function A.GetWindowSize() return xy(C.GetWindowSize()) end
    function A.GetWindowWidth() return C.GetWindowWidth() end
    function A.GetWindowHeight() return C.GetWindowHeight() end
    function A.GetScrollY() return C.GetScrollY() end
    function A.SetScrollY(y) C.SetScrollY(y) end
    function A.SetScrollHereY(r) C.SetScrollHereY(r or 0.5) end
    function A.GetMainViewport() return C.GetMainViewport() end
    function A.GetIO() return C.GetIO() end
    function A.GetStyle() return C.GetStyle() end
    -- a window keeps its draw list: its wrapper is made once (by address), not anew on every call
    local drawLists = {}
    function A.GetWindowDrawList()
        local dl = C.GetWindowDrawList()
        local key = tonumber(ffi.cast('uintptr_t', dl))
        local w = drawLists[key]
        if w ~= nil then return w end
        w = {
            AddRect = function(_, a, b, col, rounding, flags, thickness)
                dl:AddRect(V2(a), V2(b), col, rounding or 0, flags or 0, thickness or 1)
            end,
            AddRectFilled = function(_, a, b, col, rounding, flags)
                dl:AddRectFilled(V2(a), V2(b), col, rounding or 0, flags or 0)
            end,
            AddCircle = function(_, c, r, col, segments, thickness)
                dl:AddCircle(V2(c), r, col, segments or 0, thickness or 1)
            end,
            AddCircleFilled = function(_, c, r, col, segments) dl:AddCircleFilled(V2(c), r, col, segments or 0) end,
            AddLine = function(_, a, b, col, thickness) dl:AddLine(V2(a), V2(b), col, thickness or 1) end,
        }
        drawLists[key] = w
        return w
    end

    -- == text ==
    function A.Text(t) C.TextUnformatted(tostring(t)) end
    function A.TextUnformatted(t) C.TextUnformatted(tostring(t)) end
    function A.TextColored(col, t)
        C.PushStyleColor_Vec4(ImGuiCol_Text, V4(col))
        C.TextUnformatted(tostring(t))
        C.PopStyleColor(1)
    end
    function A.TextWrapped(t)
        C.PushTextWrapPos(0)
        C.TextUnformatted(tostring(t))
        C.PopTextWrapPos()
    end
    function A.CalcTextSize(t) return xy(C.CalcTextSize(tostring(t))) end
    function A.GetTextLineHeight() return C.GetTextLineHeight() end
    function A.GetTextLineHeightWithSpacing() return C.GetTextLineHeightWithSpacing() end
    function A.GetFrameHeightWithSpacing() return C.GetFrameHeightWithSpacing() end
    function A.GetFontSize() return C.GetFontSize() end
    function A.PushTextWrapPos(x) C.PushTextWrapPos(x or 0) end
    function A.PopTextWrapPos() C.PopTextWrapPos() end

    -- == layout ==
    function A.SameLine(offset, spacing) C.SameLine(offset or 0, spacing or -1) end
    function A.NewLine() C.NewLine() end
    function A.Spacing() C.Spacing() end
    function A.Separator() C.Separator() end
    function A.Dummy(size) C.Dummy(V2(size)) end
    function A.Indent(w) C.Indent(w or 0) end
    function A.Unindent(w) C.Unindent(w or 0) end
    function A.BeginGroup() C.BeginGroup() end
    function A.EndGroup() C.EndGroup() end
    function A.GetCursorPosX() return C.GetCursorPosX() end
    function A.GetCursorPosY() return C.GetCursorPosY() end
    function A.SetCursorPosX(x) C.SetCursorPosX(x) end
    function A.SetCursorPosY(y) C.SetCursorPosY(y) end
    function A.GetCursorScreenPos() return xy(C.GetCursorScreenPos()) end
    function A.GetContentRegionAvail() return xy(C.GetContentRegionAvail()) end
    function A.PushItemWidth(w) C.PushItemWidth(w) end
    function A.SetKeyboardFocusHere(offset) C.SetKeyboardFocusHere(offset or 0) end
    function A.PopItemWidth() C.PopItemWidth() end

    -- == style ==
    function A.PushStyleColor(idx, col)
        if type(col) == 'number' then C.PushStyleColor_U32(idx, col) else C.PushStyleColor_Vec4(idx, V4(col)) end
    end
    function A.PopStyleColor(n) C.PopStyleColor(n or 1) end
    function A.PushStyleVar(idx, v)
        if type(v) == 'number' then C.PushStyleVar_Float(idx, v) else C.PushStyleVar_Vec2(idx, V2(v)) end
    end
    function A.PopStyleVar(n) C.PopStyleVar(n or 1) end
    function A.GetColorU32(col)
        if type(col) == 'number' then return C.GetColorU32_Col(col, 1) end
        return C.GetColorU32_Vec4(V4(col))
    end

    -- == widgets ==
    function A.Button(label, size) return C.Button(label, V2(size)) end
    function A.SmallButton(label) return C.SmallButton(label) end
    function A.Selectable(label, selected, flags, size)
        if type(selected) == 'table' then
            boolBox[0] = selected[1] == true
            local hit = C.Selectable_BoolPtr(label, boolBox, flags or 0, V2(size))
            selected[1] = boolBox[0]
            return hit
        end
        return C.Selectable_Bool(label, selected == true, flags or 0, V2(size))
    end
    function A.Checkbox(label, box)
        boolBox[0] = (type(box) == 'table') and (box[1] == true) or false
        local hit = C.Checkbox(label, boolBox)
        if type(box) == 'table' then box[1] = boolBox[0] end
        return hit
    end
    -- a text box: { 'text' } and its size in bytes; the edited text written back
    local function textBuffer(box, size)
        size = math.max(2, tonumber(size) or 256)
        local s = (type(box) == 'table') and tostring(box[1] or '') or ''
        local buf = ffi.new('char[?]', size)
        ffi.copy(buf, s, math.min(#s, size - 1))
        return buf, size
    end
    function A.InputText(label, box, size, flags)
        local buf, n = textBuffer(box, size)
        local hit = C.InputText(label, buf, n, flags or 0, nil, nil)
        if type(box) == 'table' then box[1] = ffi.string(buf) end
        return hit
    end
    function A.InputTextWithHint(label, hint, box, size, flags)
        local buf, n = textBuffer(box, size)
        local hit = C.InputTextWithHint(label, hint or '', buf, n, flags or 0, nil, nil)
        if type(box) == 'table' then box[1] = ffi.string(buf) end
        return hit
    end
    function A.InputTextMultiline(label, box, size, dims, flags)
        local buf, n = textBuffer(box, size)
        local hit = C.InputTextMultiline(label, buf, n, V2(dims), flags or 0, nil, nil)
        if type(box) == 'table' then box[1] = ffi.string(buf) end
        return hit
    end
    -- Image: the editor's texture id (a number from the icon / picture hooks) -> the app's LÖVE image
    function A.Image(id, size, uv0, uv1)
        local ref = textures.Ref(id)
        if ref == nil then
            C.Dummy(V2(size))
            return
        end
        C.Image(ref, V2(size), V2(uv0, 0, 0), V2(uv1, 1, 1))
    end
    function A.TreeNodeEx(label, flags) return C.TreeNodeEx_Str(label, flags or 0) end
    function A.SetNextItemOpen(open, cond) C.SetNextItemOpen(open == true, cond or 0) end
    function A.CollapsingHeader(label, flags) return C.CollapsingHeader_TreeNodeFlags(label, flags or 0) end
    function A.BeginDisabled(disabled) C.BeginDisabled(disabled ~= false) end
    function A.EndDisabled() C.EndDisabled() end

    -- == items, mouse ==
    function A.IsItemHovered(flags) return C.IsItemHovered(flags or 0) end
    function A.IsItemClicked(button) return C.IsItemClicked(button or 0) end
    function A.IsItemActive() return C.IsItemActive() end
    function A.IsMouseDown(button) return C.IsMouseDown(button or 0) end
    function A.IsMouseDragging(button, threshold) return C.IsMouseDragging(button or 0, threshold or -1) end
    function A.GetMousePos() return xy(C.GetMousePos()) end
    function A.GetItemRectMin() return xy(C.GetItemRectMin()) end
    function A.GetItemRectMax() return xy(C.GetItemRectMax()) end

    -- == popups, menus, tooltips ==
    function A.OpenPopup(id, flags) C.OpenPopup_Str(id, flags or 0) end
    function A.BeginPopup(id, flags) return C.BeginPopup(id, flags or 0) end
    function A.EndPopup() C.EndPopup() end
    function A.CloseCurrentPopup() C.CloseCurrentPopup() end
    function A.BeginMenu(label, enabled) return C.BeginMenu(label, enabled ~= false) end
    function A.EndMenu() C.EndMenu() end
    function A.BeginTooltip() return C.BeginTooltip() end
    function A.EndTooltip() C.EndTooltip() end
    function A.SetTooltip(t) C.SetTooltip('%s', tostring(t)) end

    -- == tables ==
    function A.BeginTable(id, columns, flags, outer, inner)
        return C.BeginTable(id, columns, flags or 0, V2(outer), inner or 0)
    end
    function A.EndTable() C.EndTable() end
    function A.TableSetupColumn(label, flags, width, userId) C.TableSetupColumn(label, flags or 0, width or 0, userId or 0) end
    function A.TableNextRow(flags, height) C.TableNextRow(flags or 0, height or 0) end
    function A.TableNextColumn() return C.TableNextColumn() end
    function A.TableHeadersRow() C.TableHeadersRow() end
    function A.TableSetBgColor(target, col, column)
        C.TableSetBgColor(target, (type(col) == 'number') and col or C.GetColorU32_Vec4(V4(col)), column or -1)
    end

    return A
end
