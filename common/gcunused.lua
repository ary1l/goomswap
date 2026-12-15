-- Gear nothing names: shared by /meeb edit's Bags tab (ctx.cleanup_scan) and the companion link (gclink.lua).
-- A piece is named when its name is a string in one of the texts ('Name', "Name", 'Chasseur\'s'), so code naming it
-- counts, or is in the extra names (unsaved edits, MeebSwap's own sets). Read only: moves nothing.
local unused = {}

-- texts: the files' contents; names: more names that count (any case). Returns is_named(lowercase name).
function unused.Namer(texts, names)
    local blob = string.lower(table.concat(texts, '\n'))
    -- every string in them, once (an escaped quote kept), then a plain search for what that missed
    local named, esc = {}, string.gsub(string.gsub(blob, "\\'", '\1'), '\\"', '\2')
    for q in string.gmatch(esc, "'([^'\n]*)'") do named[(string.gsub(q, '\1', "'"))] = true end
    for q in string.gmatch(esc, '"([^"\n]*)"') do named[(string.gsub(q, '\2', '"'))] = true end
    for _, n in ipairs(names or {}) do
        if type(n) == 'string' then named[string.lower(n)] = true end
    end
    return function(l)
        if named[l] == nil then
            named[l] = (string.find(blob, "'" .. string.gsub(l, "'", "\\'") .. "'", 1, true) ~= nil)
                or (string.find(blob, '"' .. l .. '"', 1, true) ~= nil)
        end
        return named[l]
    end
end

-- The piece names in MeebSwap's own sets (gcinclude.sets: { Slot = 'Name' or { Name = ... } }).
function unused.SetNames(sets)
    local out = {}
    for _, set in pairs(sets or {}) do
        for _, v in pairs((type(set) == 'table') and set or {}) do
            local n = (type(v) == 'table') and v.Name or v
            if type(n) == 'string' then out[#out + 1] = n end
        end
    end
    return out
end

-- items: owned pieces ({ id, name, lname, bag, level, order, equippable, ... }); the ones in equip bags nothing names,
-- one row per name and bag: { id, name, lname, bag, level, count, at (bag id), items }. Returns rows (by bag, then
-- name), the count per bag name and the total.
function unused.Rows(items, is_named)
    local rows, byKey, perBag, n = {}, {}, {}, 0
    for _, g in ipairs(items) do
        if g.equippable and not is_named(g.lname) then
            local key = g.lname .. '|' .. g.bag
            local r = byKey[key]
            if r == nil then
                r = { id = g.id, name = g.name, lname = g.lname, bag = g.bag, level = g.level, count = 0,
                    at = math.floor((g.order or 0) / 1000), items = {} }
                byKey[key], rows[#rows + 1] = r, r
            end
            r.count = r.count + 1
            r.items[#r.items + 1] = g
            perBag[g.bag] = (perBag[g.bag] or 0) + 1
            n = n + 1
        end
    end
    table.sort(rows, function(a, b)
        if a.at ~= b.at then return a.at < b.at end
        return a.lname < b.lname
    end)
    return rows, perBag, n
end

return unused
