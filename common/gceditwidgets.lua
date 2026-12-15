-- /meeb edit's controls for table values, so a list or a table is never typed as Lua: names as chips (x takes one out,
-- a box adds one), name -> value rows, Packer counts (a number, a stack, all) and keybinds (modifier ticks, a key, a
-- command). Each returns the whole new value when it changed this frame, else nil; the caller saves it. Values are
-- copied, never changed in place. No file access.
return function(imgui, palette, set_tip)
    local W = {}
    local boxes = {} -- [id] = { a = { text }, b = { text } }: the add row's boxes
    local function box(id)
        boxes[id] = boxes[id] or { a = { '' }, b = { '' } }
        return boxes[id]
    end
    local function trim(s) return (string.match(s or '', '^%s*(.-)%s*$')) end
    W.Trim = trim -- the editor's one copy
    local function vec(a, b) -- ImGui vectors come back as two numbers or as a table, by Ashita version
        if type(a) == 'table' then return a.x or a[1] or 0, a.y or a[2] or 0 end
        return a or 0, b or 0
    end
    local function width(text)
        return (vec(imgui.CalcTextSize(text)))
    end
    local width_of = width
    W.Width = width
    -- An ImGui vector as two numbers (two numbers or a table, by Ashita version); nil, nil when it is neither. The
    -- editor's one copy (gcedit's xy, the Rules page's vec).
    function W.Vec(a, b)
        if type(a) == 'table' then return a.x or a[1], a.y or a[2] end
        if type(a) == 'number' then return a, b end
        return nil, nil
    end
    -- Wrapping flow for chips: SameLine while the next one fits the row.
    local function flow_start() return { used = 0, avail = (vec(imgui.GetContentRegionAvail())) } end
    local function flow_next(f, w)
        if (f.used > 0) and (f.used + w + 8 <= f.avail) then imgui.SameLine() else f.used = 0 end
        f.used = f.used + w + 8
    end
    local function list_copy(t)
        local o = {}
        for i, v in ipairs(t or {}) do o[i] = v end
        return o
    end
    local function map_copy(t)
        local o = {}
        for k, v in pairs(t or {}) do o[k] = v end
        return o
    end
    local function sorted_keys(t)
        local out = {}
        for k in pairs(t or {}) do
            if type(k) == 'string' then out[#out + 1] = k end
        end
        table.sort(out, function(x, y) return string.lower(x) < string.lower(y) end)
        return out
    end

    -- A dropdown that looks like one: a field (the input boxes' fill, a thin edge, text on the left) with a chevron
    -- on its right; a click lists the options, the one shown highlighted. options: values or { value, label }.
    -- width: the field's (default: its text and the chevron). The pick, or nil.
    local function draw_list()
        local dl = (imgui.GetWindowDrawList ~= nil) and imgui.GetWindowDrawList() or nil
        if (type(dl) == 'userdata') or (type(dl) == 'table') then return dl end
        return nil
    end
    local P1, P2 = { 0, 0 }, { 0, 0 }
    local function u32(c) return imgui.GetColorU32(c) end
    -- Buttons by what they do, the editor's one set of looks: primary (Save rule, Convert: the save blue), accent
    -- (add, on: blue text on the tab blue), plain, danger (grey until hovered, then red), ghost (text only).
    -- big: a full-size Button, else a SmallButton; off: drawn greyed, never clicks; size: a Button of that size.
    local CLEAR = { 0, 0, 0, 0 }
    local KINDS = {
        primary = function() return palette.save, palette.saveHi, palette.saveHi, nil end,
        accent = function() return palette.selBg, palette.save, palette.save, palette.blue end,
        plain = function() return palette.btn, palette.btnHi, palette.btnHi, nil end,
        danger = function() return palette.btn, palette.red, palette.redHi, nil end,
        ghost = function() return CLEAR, palette.btnHi, palette.btnHi, palette.dim end,
    }
    local function button(label, kind, big, off, size)
        local b, h, a, t = (KINDS[kind or 'plain'] or KINDS.plain)()
        local disabled = off and (imgui.BeginDisabled ~= nil)
        if disabled then imgui.BeginDisabled() end
        imgui.PushStyleColor(ImGuiCol_Button, b)
        imgui.PushStyleColor(ImGuiCol_ButtonHovered, h)
        imgui.PushStyleColor(ImGuiCol_ButtonActive, a)
        if t ~= nil then imgui.PushStyleColor(ImGuiCol_Text, t) end
        local hit
        if size ~= nil then hit = imgui.Button(label, size)
        elseif big then hit = imgui.Button(label)
        else hit = imgui.SmallButton(label) end -- one of them, never two
        imgui.PopStyleColor((t ~= nil) and 4 or 3)
        if disabled then imgui.EndDisabled() end
        return hit and not off
    end
    W.Button = button
    -- An either/or switch: its choices as joined buttons, the one on lit. options: { { value, label, tip } }.
    -- The choice clicked when it isn't the one on, else nil.
    function W.Switch(id, options, current)
        local picked = nil
        for i, o in ipairs(options) do
            if i > 1 then imgui.SameLine(0, 1) end
            local on = (o[1] == current)
            if button(o[2] .. '##' .. id .. '_' .. i, on and 'accent' or 'plain', true) and not on then picked = o[1] end
            if (o[3] ~= nil) and (set_tip ~= nil) and imgui.IsItemHovered() then set_tip(o[3]) end
        end
        return picked
    end
    -- a key as a key cap: its name on a rounded fill with an edge
    -- text on a rounded fill (a tag): where a value comes from, a state
    -- a rounded fill behind the text about to be drawn (pad px each side; edge: an outline too)
    local function backing(text, pad, round, fill, edge)
        local dl = (imgui.GetWindowDrawList ~= nil) and imgui.GetWindowDrawList() or nil
        if ((type(dl) ~= 'userdata') and (type(dl) ~= 'table')) or (imgui.GetCursorScreenPos == nil)
            or (imgui.GetColorU32 == nil) then return end
        local x, y = vec(imgui.GetCursorScreenPos())
        local w, h = vec(imgui.CalcTextSize(text))
        if (x == nil) or (y == nil) or (w == nil) or (h == nil) or (w <= 0) then return end
        P1[1], P1[2], P2[1], P2[2] = x - pad, y - 1, x + w + pad, y + h + 1
        dl:AddRectFilled(P1, P2, u32(fill), round)
        if edge ~= nil then dl:AddRect(P1, P2, u32(edge), round, 0, 1) end
    end
    function W.Pill(text, fg, bg)
        backing(text, 5, 8, bg or palette.cell or palette.btn)
        imgui.TextColored(fg or palette.dim, text)
    end
    local function keycap(text)
        backing(text, 4, 4, palette.cell or palette.btn, palette.edge or palette.dim)
        imgui.TextUnformatted(text)
    end
    -- A list open (W.Pick): its scroll to the current pick, for 2 frames (the first only sizes the list)
    local pickOpen, pickScroll = {}, {}
    function W.Pick(id, label, options, width)
        label = tostring(label)
        local w = width or (width_of(label) + 34)
        local shown = label -- cut with ... to the field, clear of the chevron
        if width_of(shown) > w - 30 then
            while (#shown > 1) and (width_of(shown .. '...') > w - 30) do shown = string.sub(shown, 1, #shown - 1) end
            shown = shown .. '...'
        end
        imgui.PushStyleColor(ImGuiCol_Button, palette.cell or palette.btn)
        imgui.PushStyleColor(ImGuiCol_ButtonHovered, palette.edge or palette.btnHi)
        imgui.PushStyleColor(ImGuiCol_ButtonActive, palette.selBg or palette.btnHi)
        local align = (ImGuiStyleVar_ButtonTextAlign ~= nil) and (imgui.PushStyleVar ~= nil)
        if align then imgui.PushStyleVar(ImGuiStyleVar_ButtonTextAlign, { 0, 0.5 }) end
        local clicked = imgui.Button(shown .. '##pick_' .. id, { w, 0 })
        if align then imgui.PopStyleVar() end
        imgui.PopStyleColor(3)
        local dl = draw_list()
        if (dl ~= nil) and (imgui.GetItemRectMin ~= nil) and (imgui.GetColorU32 ~= nil) then
            local x1, y1 = vec(imgui.GetItemRectMin())
            local x2, y2 = vec(imgui.GetItemRectMax())
            if (x1 ~= nil) and (y1 ~= nil) and (x2 ~= nil) and (y2 ~= nil) and (x2 > x1) then
                P1[1], P1[2], P2[1], P2[2] = x1, y1, x2, y2
                dl:AddRect(P1, P2, u32(palette.edge or palette.dim), 3, 0, 1)
                local cx, cy = x2 - 11, (y1 + y2) / 2
                P1[1], P1[2], P2[1], P2[2] = cx - 4, cy - 2, cx, cy + 2
                dl:AddLine(P1, P2, u32(palette.dim), 1.5)
                P1[1], P1[2], P2[1], P2[2] = cx, cy + 2, cx + 4, cy - 2
                dl:AddLine(P1, P2, u32(palette.dim), 1.5)
            end
        end
        if clicked then
            imgui.OpenPopup('##pick_' .. id)
            pickOpen[id], pickScroll[id] = true, 2
        end
        local out = nil
        -- a long list (the 48 keys) is 12 rows tall and scrolls; as wide as the field at least
        local long = (#options > 12) and (imgui.SetNextWindowSizeConstraints ~= nil)
            and (imgui.GetTextLineHeightWithSpacing ~= nil)
        if long and pickOpen[id] then
            local rows = imgui.GetTextLineHeightWithSpacing() * 12 + 16 -- with the list's padding
            pcall(imgui.SetNextWindowSizeConstraints, { w, 0 }, { 100000, rows })
        end
        if imgui.BeginPopup('##pick_' .. id) then
            for i, o in ipairs(options) do
                local value, text = o, tostring(o)
                if type(o) == 'table' then value, text = o[1], o[2] end
                if imgui.Selectable(text .. '##' .. id .. '_' .. i, text == label) then out = value end
                if long and (text == label) and ((pickScroll[id] or 0) > 0) and (imgui.SetScrollHereY ~= nil) then
                    imgui.SetScrollHereY(0.5)
                end
            end
            if (pickScroll[id] or 0) > 0 then pickScroll[id] = pickScroll[id] - 1 end
            imgui.EndPopup()
        else
            pickOpen[id], pickScroll[id] = nil, nil
        end
        return out
    end

    -- Suggestions under an add box: up to 8 of opts.suggest(text), a click fills the box.
    local function suggestions(id, b, suggest)
        local text = trim(b.a[1])
        if (suggest == nil) or (#text < 2) then return end
        local shown = 0
        for _, name in ipairs(suggest(text) or {}) do
            if shown >= 8 then break end
            if string.lower(name) ~= string.lower(text) then
                shown = shown + 1
                if shown > 1 then imgui.SameLine() end
                if button(name .. '##sug_' .. id .. '_' .. shown, 'ghost') then b.a[1] = name end
            end
        end
    end

    -- Right-click order: the item's index per popup, and the popup itself: Earlier / Later. Returns the moved
    -- copy of list when one was picked, else nil. fixed(i): an index that keeps its place (None).
    local listMove = {}
    function W.MoveMenu(popup, list, at, fixed)
        if not imgui.BeginPopup(popup) then return nil end
        local out = nil
        if (at ~= nil) and (list[at] ~= nil) then
            imgui.TextColored(palette.dim, tostring(list[at]))
            for _, mv in ipairs({ { 'Earlier', -1 }, { 'Later', 1 } }) do
                local to = at + mv[2]
                while (fixed ~= nil) and (to >= 1) and (to <= #list) and fixed(to) do to = to + mv[2] end
                local ok = (to >= 1) and (to <= #list)
                if not ok and (imgui.BeginDisabled ~= nil) then imgui.BeginDisabled() end
                local clicked = imgui.Selectable(mv[1] .. '##move_item', false)
                if not ok and (imgui.BeginDisabled ~= nil) then imgui.EndDisabled() end
                if clicked and ok then
                    out = {}
                    for i, v in ipairs(list) do out[i] = v end
                    out[at], out[to] = out[to], out[at]
                end
            end
        end
        imgui.EndPopup()
        return out
    end

    -- Drag-to-reorder state: list id -> index of the chip being dragged. Dragging never removes a chip.
    local listDrag = {}
    local function mouse_over_item()
        if (imgui.GetMousePos == nil) or (imgui.GetItemRectMin == nil) then return false end
        local mx, my = vec(imgui.GetMousePos())
        local x1, y1 = vec(imgui.GetItemRectMin())
        local x2, y2 = vec(imgui.GetItemRectMax())
        return (mx ~= nil) and (x1 ~= nil) and (x2 ~= nil) and (mx >= x1) and (mx <= x2) and (my >= y1) and (my <= y2)
    end
    -- A list of names. opts: hint (the add box's), suggest(text) -> names, unique (default true), width.
    function W.List(id, list, opts)
        opts = opts or {}
        local out, changed = list_copy(list), false
        local f = flow_start()
        local held = listDrag[id]
        local released = (held ~= nil) and (imgui.IsMouseDown ~= nil) and not imgui.IsMouseDown(0)
        for i, v in ipairs(list or {}) do
            local text = (opts.label ~= nil) and opts.label(v) or tostring(v)
            if opts.ordered then -- one a row, numbered: the name drags, its x takes it out
                imgui.TextColored(palette.dim, ((i < 10) and ' ' or '') .. i .. '.')
                imgui.SameLine(0, 6)
                button(text .. '##' .. id .. '_' .. i, (held == i) and 'accent' or 'plain', true, false,
                    { math.max(120, width(text) + 20), 0 })
            else
                flow_next(f, width(text .. '  x') + 8)
                if button(text .. '  x##' .. id .. '_' .. i, (held == i) and 'accent' or 'danger') and (held == nil) then
                    table.remove(out, i)
                    changed = true
                end
            end
            if (held == nil) and (#list > 1) and (imgui.IsItemActive ~= nil) and (imgui.IsMouseDragging ~= nil)
                and imgui.IsItemActive() and imgui.IsMouseDragging(0) then
                listDrag[id] = i
            end
            if released and (i ~= held) and (not changed) and mouse_over_item() then
                local moved = table.remove(out, held)
                table.insert(out, i, moved)
                changed = true
            end
            if (held ~= nil) and (held ~= i) and mouse_over_item() then set_tip('Drop: ' .. tostring(list[held])
                .. ' goes here.') end
            if (held == nil) and imgui.IsItemHovered() then
                set_tip(((opts.tip ~= nil) and (opts.tip(v) .. '\n') or '') .. (opts.ordered and '' or 'Click to remove it.')
                    .. ((#list > 1) and ((opts.ordered and '' or '\n') .. 'Drag it onto another to move it there (or right-click: earlier, later).')
                    or ''))
            end
            if imgui.IsItemClicked(1) and (#list > 1) then
                listMove[id] = i
                imgui.OpenPopup('##move_' .. id)
            end
            if opts.ordered then
                imgui.SameLine()
                if button('x##' .. id .. '_x' .. i, 'danger') and (held == nil) then
                    table.remove(out, i)
                    changed = true
                end
                if imgui.IsItemHovered() then set_tip('Take ' .. text .. ' out.') end
            end
        end
        if released then listDrag[id] = nil end
        local moved = W.MoveMenu('##move_' .. id, out, listMove[id])
        if moved ~= nil then out, changed = moved, true end
        if #(list or {}) == 0 then imgui.TextColored(palette.dim, opts.empty or '(none yet)') end
        if (opts.note ~= nil) and (#(list or {}) > 0) then imgui.TextColored(palette.dim, opts.note) end
        if opts.pickOnly and (opts.choices ~= nil) then -- only these values: a dropdown adds one, no text box
            local have, left = {}, {}
            for _, v in ipairs(out) do have[string.lower(tostring(v))] = true end
            for _, c in ipairs(opts.choices() or {}) do
                if not have[string.lower(tostring(c))] then left[#left + 1] = c end
            end
            if #left > 0 then
                local nv = W.Pick(id .. '_choices', opts.choicesLabel or 'add...', left, opts.width or 200)
                if nv ~= nil then out[#out + 1], changed = nv, true end
            end
            return changed and out or nil
        end
        local b = box(id)
        imgui.PushItemWidth(opts.width or 200)
        local enter = imgui.InputTextWithHint('##add_' .. id, opts.hint or 'add...', b.a, 96)
        imgui.PopItemWidth()
        imgui.SameLine()
        local text = trim(b.a[1])
        if (button('+ Add##' .. id, 'accent') or (enter and (imgui.IsItemActive == nil))) and (text ~= '') then
            local dup = false
            if opts.unique ~= false then
                for _, v in ipairs(out) do
                    if string.lower(tostring(v)) == string.lower(text) then dup = true end
                end
            end
            if not dup then
                out[#out + 1] = text
                changed = true
                -- bag item added under a different name
                if (b.item ~= nil) and (opts.alias ~= nil) and (string.lower(text) ~= string.lower(b.item)) then
                    opts.alias(text, b.item)
                end
            end
            b.a[1], b.item = '', nil
        end
        if (b.item ~= nil) and (trim(b.a[1]) == '') then b.item = nil end -- box cleared: forget the bag item
        if opts.choices ~= nil then -- dropdown of choices not already in the list
            local have, left = {}, {}
            for _, v in ipairs(out) do have[string.lower(tostring(v))] = true end
            for _, c in ipairs(opts.choices() or {}) do
                if not have[string.lower(tostring(c))] then left[#left + 1] = c end
            end
            if #left > 0 then
                imgui.SameLine()
                local nv = W.Pick(id .. '_choices', opts.choicesLabel or 'pick one...', left, opts.width or 200)
                if nv ~= nil then -- fill the box so it can be renamed before + Add
                    b.a[1], b.item = tostring(nv), tostring(nv)
                    if string.lower(b.item) == 'none' then b.item = nil end
                end
            end
        end
        if b.item ~= nil then
            imgui.TextColored(palette.dim, 'Rename it in the box if you like (a short name to type and show on the '
                .. 'bar), then + Add.')
        end
        suggestions(id, b, opts.suggest)
        return changed and out or nil
    end

    -- KeepWeaponsFor: spell names, and { Spells, Worn } rows (spells starting with Spells, while a Worn item is in
    -- Main or Sub) as 'Cure/Cura... while Daybreak or Bunzi's Rod in hand'. Added as a name, or 'A, B while X, Y'.
    function W.KeepText(v)
        if type(v) ~= 'table' then return tostring(v) end
        return table.concat(v.Spells or {}, '/') .. '... while ' .. table.concat(v.Worn or {}, ' or ') .. ' in hand'
    end
    function W.ParseKeep(text)
        local spells, worn = string.match(text, '^(.-)%s+[Ww][Hh][Ii][Ll][Ee]%s+(.+)$')
        if spells == nil then return text end
        local row = { Spells = {}, Worn = {} }
        for s in string.gmatch(spells, '[^,]+') do if trim(s) ~= '' then table.insert(row.Spells, trim(s)) end end
        for s in string.gmatch(worn, '[^,]+') do if trim(s) ~= '' then table.insert(row.Worn, trim(s)) end end
        if (#row.Spells == 0) or (#row.Worn == 0) then return text end
        return row
    end
    function W.KeepList(id, list, opts)
        local out, changed = {}, false
        for i, v in ipairs(list or {}) do out[i] = v end
        local f = flow_start()
        for i, v in ipairs(list or {}) do
            local text = W.KeepText(v)
            flow_next(f, width(text .. '  x') + 8)
            if button(text .. '  x##' .. id .. '_' .. i, 'danger') then
                table.remove(out, i)
                changed = true
            end
            if imgui.IsItemHovered() then
                set_tip(((type(v) == 'table') and ('Spells whose name starts with ' .. table.concat(v.Spells or {}, ' or ')
                    .. ', only while ' .. table.concat(v.Worn or {}, ' or ') .. ' is in Main or Sub.\n') or '')
                    .. 'Click to remove it.')
            end
        end
        if #(list or {}) == 0 then imgui.TextColored(palette.dim, '(none yet)') end
        -- two plain boxes: the spell (or the start of names: Cure covers Cure IV), then what it needs in hand
        local b, held = box(id), box(id .. '_held')
        imgui.TextColored(palette.dim, 'Add a spell')
        imgui.SameLine()
        imgui.PushItemWidth(200)
        imgui.InputTextWithHint('##add_' .. id, 'e.g. Dia II', b.a, 128)
        imgui.PopItemWidth()
        if imgui.IsItemHovered() then
            set_tip('Its exact name. With a weapon in the next box, the start of names works too: Cure covers Cure IV.')
        end
        suggestions(id, b, opts and opts.suggest)
        imgui.TextColored(palette.dim, 'only while holding')
        imgui.SameLine()
        imgui.PushItemWidth(200)
        imgui.InputTextWithHint('##held_' .. id, 'optional, e.g. Daybreak', held.a, 128)
        imgui.PopItemWidth()
        if imgui.IsItemHovered() then
            set_tip('Leave it blank to keep your weapons for that spell always. A weapon here (or several, with '
                .. 'commas): only while one of them is in Main or Sub.')
        end
        imgui.SameLine()
        local text, hand = trim(b.a[1]), trim(held.a[1])
        if button('+ Add##' .. id, 'accent') and (text ~= '') then
            local row, dup = W.ParseKeep(text), false
            if hand ~= '' then -- several names: a comma between
                row = { Spells = {}, Worn = {} }
                for x in string.gmatch(text, '[^,]+') do if trim(x) ~= '' then table.insert(row.Spells, trim(x)) end end
                for x in string.gmatch(hand, '[^,]+') do if trim(x) ~= '' then table.insert(row.Worn, trim(x)) end end
            end
            for _, v in ipairs(out) do
                if string.lower(W.KeepText(v)) == string.lower(W.KeepText(row)) then dup = true end
            end
            if not dup then
                out[#out + 1] = row
                changed = true
            end
            b.a[1], held.a[1] = '', ''
        end
        return changed and out or nil
    end

    -- name -> value rows. opts: keyHint, valueHint, number (values are numbers), suggest(text) -> names.
    function W.Map(id, map, opts)
        opts = opts or {}
        local out, changed = map_copy(map), false
        for i, k in ipairs(sorted_keys(map)) do
            imgui.TextUnformatted(k)
            imgui.SameLine(opts.at or 180)
            local b = boxes[id .. '_v' .. i]
            if (b == nil) or (b.base ~= tostring(map[k])) or (b.key ~= k) then
                b = { base = tostring(map[k]), key = k, a = { tostring(map[k]) } }
                boxes[id .. '_v' .. i] = b
            end
            imgui.PushItemWidth(opts.valueWidth or 140)
            imgui.InputText('##' .. id .. '_val' .. i, b.a, 128)
            imgui.PopItemWidth()
            if trim(b.a[1]) ~= b.base then
                imgui.SameLine()
                if button('Set##' .. id .. '_set' .. i, 'accent') then
                    local v = trim(b.a[1])
                    if opts.number then v = tonumber(v) end
                    if v ~= nil and v ~= '' then
                        out[k] = v
                        changed = true
                    end
                end
            end
            imgui.SameLine()
            if button('x##' .. id .. '_del' .. i, 'danger') then
                out[k] = nil
                changed = true
            end
            if imgui.IsItemHovered() then set_tip('Take ' .. k .. ' out.') end
        end
        local b = box(id)
        imgui.PushItemWidth(170)
        imgui.InputTextWithHint('##' .. id .. '_newk', opts.keyHint or 'name', b.a, 96)
        imgui.PopItemWidth()
        imgui.SameLine()
        imgui.PushItemWidth(opts.valueWidth or 140)
        imgui.InputTextWithHint('##' .. id .. '_newv', opts.valueHint or 'value', b.b, 128)
        imgui.PopItemWidth()
        imgui.SameLine()
        local k, v = trim(b.a[1]), trim(b.b[1])
        if opts.number then v = tonumber(v) end
        if button('+ Add##' .. id, 'accent') and (k ~= '') and (v ~= nil) and (v ~= '') then
            out[k] = v
            changed = true
            b.a[1], b.b[1] = '', ''
        end
        suggestions(id, b, opts.suggest)
        return changed and out or nil
    end

    -- == Packer: name -> count. 'map' form (char.lua: { ['Item'] = 'stack' }) or LAC's 'list' form (profile.Packer:
    -- { 'Item', { Name = 'Item', Quantity = 12 } }, where a stack is written as its size: LAC takes a number or 'all').
    -- Rows read either form; an entry with augments (a LAC table with more than Name and Quantity) is kept as it is.
    -- A count of 0 is "not here": a wider list's item left out of this one (gcpackerlist.Resolve). ==
    local function packer_rows(value)
        local rows = {}
        for k, v in pairs(value or {}) do
            if type(k) == 'string' then
                rows[#rows + 1] = { name = k, n = v }
            elseif type(v) == 'string' then
                rows[#rows + 1] = { name = v, n = 1 }
            elseif (type(v) == 'table') and (type(v.Name) == 'string') then
                local extra = false
                for f in pairs(v) do
                    if (f ~= 'Name') and (f ~= 'Quantity') then extra = true end
                end
                rows[#rows + 1] = { name = v.Name, n = (v.Quantity == nil) and 1 or v.Quantity, raw = extra and v or nil }
            end
        end
        table.sort(rows, function(a, b) return string.lower(a.name) < string.lower(b.name) end)
        return rows
    end
    local function packer_value(rows, form, stackOf)
        local out = {}
        for _, r in ipairs(rows) do
            if form == 'map' then
                out[r.name] = r.n
            elseif r.raw ~= nil then
                local e = map_copy(r.raw)
                e.Quantity = (r.n ~= 1) and r.n or nil
                out[#out + 1] = e
            else
                local n = r.n
                if (n == 'stack') or (n == true) then n = (stackOf ~= nil) and stackOf(r.name) or 1 end
                out[#out + 1] = (n == 1) and r.name or { Name = r.name, Quantity = n }
            end
        end
        return out
    end
    local function count_label(n, stack)
        if n == 'stack' or n == true then return 'a stack' .. (((stack or 1) > 1) and (' (' .. stack .. ')') or '') end
        if n == 'all' then return 'all you have' end
        if n == 0 then return 'none here' end
        if (type(n) == 'number') and ((stack or 1) > 1) and (n == stack) then return n .. ' (a stack)' end
        return tostring(n)
    end
    local function count_options(stack, none)
        local o = {}
        if (stack or 1) > 1 then o[#o + 1] = { stack, 'a stack (' .. stack .. ')' } end
        o[#o + 1] = { 1, '1' }
        o[#o + 1] = { 'all', 'all you have' }
        o[#o + 1] = { 'count', 'a count...' }
        if none then o[#o + 1] = { 0, 'none here' } end
        return o
    end
    -- form: 'map' or 'list'. opts: known(name) -> the game's spelling or nil; stackOf(name) -> its stack size;
    -- find(text) -> up to 10 { id, name, stack } and whether more matched (nil, why: still reading names);
    -- have(name) -> Inventory count, count in your other bags; none: 'none here' (0) is offered;
    -- under(name) -> a wider list's count and its label, shown beside the row.
    function W.Packer(id, value, form, opts)
        opts = opts or {}
        local rows, changed = packer_rows(value), false
        local nameW, countW = 140, 130
        for _, r in ipairs(rows) do nameW = math.max(nameW, width(r.name .. ((r.raw ~= nil) and ' (augmented)' or '')) + 16) end
        local x0 = (imgui.GetCursorPosX ~= nil) and imgui.GetCursorPosX() or nil
        local function at(x)
            imgui.SameLine()
            if (x0 ~= nil) and (imgui.SetCursorPosX ~= nil) then imgui.SetCursorPosX(x0 + x) end
        end
        if #rows > 0 then
            imgui.TextColored(palette.dim, 'Item')
            at(nameW); imgui.TextColored(palette.dim, 'Keep in Inventory')
            if opts.have ~= nil then at(nameW + countW + 30); imgui.TextColored(palette.dim, 'You have') end
        end
        for i, r in ipairs(rows) do
            local stack = (opts.stackOf ~= nil) and opts.stackOf(r.name) or 1
            imgui.TextUnformatted(r.name .. ((r.raw ~= nil) and ' (augmented)' or ''))
            at(nameW)
            local pick = W.Pick(id .. '_n' .. i, count_label(r.n, stack), count_options(stack, opts.none), countW)
            if pick == 'count' then
                boxes[id .. '_c' .. i] = { a = { (type(r.n) == 'number') and tostring(r.n) or '' } }
            elseif pick ~= nil then
                r.n, changed = pick, true
            end
            local cb = boxes[id .. '_c' .. i]
            if cb ~= nil then
                imgui.SameLine()
                imgui.PushItemWidth(50)
                imgui.InputText('##' .. id .. '_cn' .. i, cb.a, 8)
                imgui.PopItemWidth()
                imgui.SameLine()
                local n = tonumber(trim(cb.a[1]))
                if button('Set##' .. id .. '_cs' .. i, 'accent') and (n ~= nil) and (n >= 0) then
                    r.n, changed = math.floor(n), true
                    boxes[id .. '_c' .. i] = nil
                end
            else
                if opts.have ~= nil then
                    local inv, other = opts.have(r.name)
                    at(nameW + countW + 30)
                    local want = (r.n == 'stack' or r.n == true) and stack or r.n
                    local short = (type(want) == 'number') and (inv < want)
                    imgui.TextColored(short and palette.warn or palette.dim, inv .. ' in Inventory, ' .. other .. ' elsewhere')
                    if imgui.IsItemHovered() then
                        set_tip((r.n == 0) and 'Left out here: Get gear does not keep it.'
                            or (short and ('Get gear brings whole stacks from your other bags until Inventory holds '
                            .. want .. ' (' .. ((other > 0) and 'it can' or 'none elsewhere') .. ').')
                            or 'Inventory holds enough: Get gear moves none.'))
                    end
                end
            end
            if opts.under ~= nil then
                local n, label = opts.under(r.name)
                if n ~= nil then
                    imgui.SameLine()
                    imgui.TextColored(palette.dim, '(' .. label .. ': ' .. count_label(n, stack) .. ')')
                end
            end
            imgui.SameLine()
            if button('x##' .. id .. '_x' .. i, 'danger') then
                r.gone, changed = true, true
            end
            if imgui.IsItemHovered() then set_tip('Take ' .. r.name .. ' out of this list.') end
        end
        if #rows == 0 then imgui.TextColored(palette.dim, '(none yet)') end
        -- Add: find an item by its name or id (the game's own names), pick one, its count, + Add
        local b = box(id)
        b.n = b.n or { '' }
        imgui.PushItemWidth(220)
        imgui.InputTextWithHint('##' .. id .. '_new', 'find an item: name or id', b.a, 96)
        imgui.PopItemWidth()
        if imgui.IsItemHovered() then
            set_tip('Type part of its name (grape dai) or its id (FFXIAH\'s item number), then pick it below.')
        end
        local text = trim(b.a[1])
        local function add(name)
            for _, r in ipairs(rows) do
                if string.lower(r.name) == string.lower(name) then b.err = name .. ' is in this list already.'; return end
            end
            local real = (opts.known == nil) and name or opts.known(name) -- the game's spelling, nil: no such item
            if real == nil then b.err = 'No item is named ' .. name .. '.'; return end
            local stack = (opts.stackOf ~= nil) and opts.stackOf(real) or 1
            local typed, n = tonumber(trim(b.n[1])), nil
            if typed ~= nil then n = math.max(0, math.floor(typed))
            elseif form == 'map' then n = 'stack'
            else n = stack end
            rows[#rows + 1] = { name = real, n = n }
            b.a[1], b.n[1], b.err, b.sel, changed = '', '', nil, nil, true
        end
        if b.sel ~= nil then
            imgui.SameLine()
            imgui.PushItemWidth(50)
            imgui.InputTextWithHint('##' .. id .. '_newn', tostring(b.sel.stack), b.n, 8)
            imgui.PopItemWidth()
            if imgui.IsItemHovered() then set_tip('How many to keep in Inventory (empty: a stack, ' .. b.sel.stack .. ').') end
            imgui.SameLine()
            if button('+ Add ' .. b.sel.name .. '##' .. id, 'accent') then add(b.sel.name) end
        end
        if (text ~= '') and (opts.find ~= nil) and ((b.sel == nil) or (string.lower(b.sel.name) ~= string.lower(text))) then
            local hits, more = opts.find(text)
            if hits == nil then
                imgui.TextColored(palette.dim, tostring(more or 'Reading item names...'))
            elseif #hits == 0 then
                imgui.TextColored(palette.dim, 'No item has that name or id.')
            else
                for i, h in ipairs(hits) do
                    local label = h.name .. '  #' .. h.id .. (((h.stack or 1) > 1) and ('  stack ' .. h.stack) or '')
                    if opts.have ~= nil then
                        local inv, other = opts.have(h.name)
                        if inv + other > 0 then label = label .. '  (you have ' .. (inv + other) .. ')' end
                    end
                    if imgui.Selectable(label .. '##' .. id .. '_hit' .. i) then
                        b.sel, b.a[1], b.n[1], b.err = { name = h.name, stack = h.stack or 1 }, h.name, '', nil
                    end
                end
                if more then imgui.TextColored(palette.dim, 'More match: type more of the name.') end
            end
        elseif (text ~= '') and (opts.find == nil) then
            imgui.SameLine()
            if button('+ Add##' .. id, 'accent') then add(text) end
        end
        if (b.sel ~= nil) and (string.lower(b.sel.name) ~= string.lower(text)) then b.sel = nil end
        if b.err ~= nil then imgui.TextColored(palette.warn, b.err) end
        if not changed then return nil end
        local keep = {}
        for _, r in ipairs(rows) do
            if not r.gone then keep[#keep + 1] = r end
        end
        return packer_value(keep, form, opts.stackOf)
    end

    -- == Keybinds: { { key, command } }. A key is modifiers (^ Ctrl, ! Alt, + Shift, @ Win) and a key name. ==
    local MODS = { { '^', 'Ctrl' }, { '!', 'Alt' }, { '+', 'Shift' }, { '@', 'Win' } }
    local KEYS = {}
    for i = 1, 12 do KEYS[#KEYS + 1] = 'F' .. i end
    for c in string.gmatch('ABCDEFGHIJKLMNOPQRSTUVWXYZ', '.') do KEYS[#KEYS + 1] = c end
    for i = 0, 9 do KEYS[#KEYS + 1] = tostring(i) end -- the keys MeebSwap's own binds use; others: /meeb key
    W.KEYS = KEYS
    function W.KeyText(key) -- '^!F1' -> 'Ctrl+Alt+F1'
        local mods, rest = string.match(key or '', '^([%^!%+@#]*)(.*)$')
        local out = {}
        for _, m in ipairs(MODS) do
            if string.find(mods or '', m[1], 1, true) then out[#out + 1] = m[2] end
        end
        if string.find(mods or '', '#', 1, true) then out[#out + 1] = 'Apps' end
        out[#out + 1] = rest
        return table.concat(out, '+')
    end
    function W.Keybinds(id, list)
        local out, changed = {}, false
        local keyW, cmdW = 60, 120
        for _, b in ipairs(list or {}) do
            keyW = math.max(keyW, width_of(W.KeyText(b[1])) + 24)
            cmdW = math.max(cmdW, math.min(width_of(tostring(b[2])) + 20, 360))
        end
        local x0 = (imgui.GetCursorPosX ~= nil) and imgui.GetCursorPosX() or nil
        local function at(x) -- the next item at this column of the row
            imgui.SameLine()
            if (x0 ~= nil) and (imgui.SetCursorPosX ~= nil) then imgui.SetCursorPosX(x0 + x) end
        end
        for i, b in ipairs(list or {}) do
            out[i] = { b[1], b[2] }
            imgui.Indent(4)
            keycap(W.KeyText(b[1]))
            imgui.Unindent(4)
            at(keyW)
            local cmd = tostring(b[2])
            imgui.TextUnformatted(cmd)
            if imgui.IsItemHovered() then set_tip(W.KeyText(b[1]) .. ' runs: ' .. cmd) end
            at(keyW + cmdW)
            if button('x##' .. id .. '_x' .. i, 'danger') then out[i], changed = false, true end
            if imgui.IsItemHovered() then set_tip('Unbind ' .. W.KeyText(b[1]) .. '.') end
        end
        if #(list or {}) == 0 then imgui.TextColored(palette.dim, '(none yet)') end
        imgui.Spacing()
        local b = box(id)
        b.mods = b.mods or {}
        b.key = b.key or 'F1'
        imgui.TextColored(palette.dim, 'New:')
        for _, m in ipairs(MODS) do
            b.mods[m[1]] = b.mods[m[1]] or { false }
            imgui.SameLine(0, 4)
            if button(m[2] .. '##' .. id .. '_m' .. m[1], b.mods[m[1]][1] and 'accent' or 'plain') then
                b.mods[m[1]][1] = not b.mods[m[1]][1]
            end
            if imgui.IsItemHovered() then set_tip('Hold ' .. m[2] .. ' with the key (click: on / off).') end
        end
        imgui.SameLine(0, 6)
        local pick = W.Pick(id .. '_key', b.key, KEYS, 80)
        if pick ~= nil then b.key = pick end
        imgui.SameLine()
        imgui.PushItemWidth(240)
        imgui.InputTextWithHint('##' .. id .. '_cmd', 'wm, or /ma "Cure IV" <stpc>', b.a, 128)
        imgui.PopItemWidth()
        if imgui.IsItemHovered() then
            set_tip('A MeebSwap command without the slash (wm, mset acc) or any chat command (/ja "Provoke" <t>).')
        end
        imgui.SameLine()
        local cmd = trim(b.a[1])
        if button('+ Bind##' .. id, 'accent') and (cmd ~= '') then
            local key = ''
            for _, m in ipairs(MODS) do
                if b.mods[m[1]][1] then key = key .. m[1] end
            end
            key = key .. b.key
            for i, e in ipairs(out) do
                if e and (e[1] == key) then out[i] = false end -- one command per key
            end
            out[#out + 1] = { key, cmd }
            b.a[1], changed = '', true
        end
        local preview = ''
        for _, m in ipairs(MODS) do
            if b.mods[m[1]][1] then preview = preview .. m[1] end
        end
        if imgui.IsItemHovered() then set_tip('Binds ' .. W.KeyText(preview .. b.key) .. ' (it replaces what that key had).') end
        if not changed then return nil end
        local keep = {}
        for _, e in ipairs(out) do
            if e then keep[#keep + 1] = e end
        end
        return keep
    end

    W.PackerRows, W.PackerValue = packer_rows, packer_value -- for tests
    -- A mode's values as tags, in the order its cycle steps: drag one onto another to move it there, click its dot to
    -- load on it (again: off), click its name to skip it when cycling (again: back). opts: start (the value it loads
    -- on), skipped(v) -> bool, tip(v) -> text. Looks: loads on it = green with a filled dot; skipped = hollow, dim and
    -- struck through. Returns nil, or { move = new list } / { start = v } / { skip = v }.
    local modeDrag = {}
    local CA, CB, CC = { 0, 0 }, { 0, 0 }, { 0, 0 }
    function W.ModeTags(id, list, opts)
        opts = opts or {}
        local dl, out = draw_list(), nil
        local held = modeDrag[id]
        local released = (held ~= nil) and (imgui.IsMouseDown ~= nil) and not imgui.IsMouseDown(0)
        local _, lh = vec(imgui.CalcTextSize('Ag'))
        local h = lh + 6
        -- the dot's room: spaces before the name (the label is the button's own text; no draw-list text)
        local pad = '    '
        local dotW = width(pad)
        local avail, used = (vec(imgui.GetContentRegionAvail())), 0
        local mx, my = nil, nil
        if imgui.GetMousePos ~= nil then mx, my = vec(imgui.GetMousePos()) end
        local function eq(a, b) return (a ~= nil) and (b ~= nil) and (string.lower(tostring(a)) == string.lower(tostring(b))) end
        for i, v in ipairs(list or {}) do
            local text = tostring(v)
            local tw = width(text)
            local w = dotW + tw + 12
            if (i > 1) and (used + w + 6 <= avail) then
                imgui.SameLine(0, 6)
            elseif (i > 1) then
                used = 0
                if opts.indent ~= nil then imgui.SetCursorPosX(opts.indent) end
            end
            used = used + w + 6
            local x, y = vec(imgui.GetCursorScreenPos())
            local start = (opts.started ~= nil) and (opts.started(v) == true) or eq(v, opts.start)
            local skip = (opts.skipped ~= nil) and opts.skipped(v)
            local over = (mx ~= nil) and (x ~= nil) and (mx >= x) and (mx <= x + w) and (my >= y) and (my <= y + h)
            local target = (held ~= nil) and (held ~= i) and over
            -- under the label: the fill, the edge and the dot
            if (dl ~= nil) and (x ~= nil) then
                local fill = start and palette.okBg or ((held == i) and palette.selBg) or (not skip and palette.chipBg) or nil
                local edge = start and palette.ok or (over and palette.blue) or (palette.edge or palette.dim)
                CA[1], CA[2], CB[1], CB[2] = x, y, x + w, y + h
                if fill ~= nil then dl:AddRectFilled(CA, CB, u32(fill), h / 2) end
                dl:AddRect(CA, CB, u32(edge), h / 2, 0, 1)
                CC[1], CC[2] = x + 6 + dotW / 2, y + h / 2
                if start then dl:AddCircleFilled(CC, 3.5, u32(palette.ok), 12)
                else dl:AddCircle(CC, 3.5, u32(palette.dim), 12, 1) end
            end
            imgui.PushStyleColor(ImGuiCol_Button, CLEAR)
            imgui.PushStyleColor(ImGuiCol_ButtonHovered, CLEAR)
            imgui.PushStyleColor(ImGuiCol_ButtonActive, CLEAR)
            imgui.PushStyleColor(ImGuiCol_Text, start and palette.ok or (skip and palette.dim) or palette.text)
            local clicked = imgui.Button(pad .. text .. '##mt_' .. id .. '_' .. i, { w, h })
            imgui.PopStyleColor(4)
            local hover = imgui.IsItemHovered()
            if (held == nil) and (#list > 1) and (opts.noDrag ~= true) and imgui.IsItemActive()
                and (imgui.IsMouseDragging ~= nil) and imgui.IsMouseDragging(0) then
                modeDrag[id], held = i, i
            end
            local onDot = (mx ~= nil) and (x ~= nil) and (mx < x + 6 + dotW)
            if clicked and (held == nil) then
                if onDot then out = { start = v } else out = { skip = v } end
            end
            if released and target and (out == nil) then
                local moved = list_copy(list)
                local m = table.remove(moved, held)
                table.insert(moved, i, m)
                out = { move = moved }
            end
            if (dl ~= nil) and (x ~= nil) then
                if skip then -- struck through, over the label
                    local tx = x + (w - width(pad .. text)) / 2 + dotW
                    CA[1], CA[2], CB[1], CB[2] = tx - 1, y + h / 2, tx + tw + 1, y + h / 2
                    dl:AddLine(CA, CB, u32(palette.dim), 1)
                end
                if target then -- where it drops: a bar on this tag's near side
                    local bx = (held > i) and (x - 3) or (x + w + 3)
                    CA[1], CA[2], CB[1], CB[2] = bx, y, bx, y + h
                    dl:AddLine(CA, CB, u32(palette.blue), 2)
                end
            end
            if hover and (held == nil) and (set_tip ~= nil) then
                if opts.noDrag then
                    set_tip(((opts.tip ~= nil) and (opts.tip(v) .. '\n') or '')
                        .. (start and 'Click: loads off' or 'Click: loads on'))
                else
                set_tip(((opts.tip ~= nil) and (opts.tip(v) .. '\n') or '')
                    .. (onDot and (start and 'Click: back to its usual load value' or 'Click: load on ' .. text)
                        or (skip and 'Click: back in the cycle' or 'Click: skip it when cycling (its command still picks it)'))
                    .. ((#list > 1) and '\nDrag: move it in the cycle' or ''))
                end
            elseif target and (set_tip ~= nil) then
                set_tip('Drop: ' .. tostring(list[held]) .. ' goes here')
            end
        end
        if released then modeDrag[id] = nil end
        return out
    end

    return W
end
