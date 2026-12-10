-- The editor's textures in the app: item icons (the game writes them, one .bmp each, on request) and the pictures
-- beside the editor's files (goomy*.png). The editor gets { id = number } as it does in game; imgui.Image(id) here
-- turns that number back into the LÖVE image.
local T = {}

local images, refs, nextId = {}, {}, 1
local byItem, byPath = {}, {} -- item id / file path -> { id } or false (asked, or missing)
local imgui = nil
T.Ask = nil -- fn(ids): ask the game for these icons (set by the link)
local wanted = {}

function T.Init(cimgui) imgui = cimgui end

local function add(img)
    local id = nextId
    nextId = nextId + 1
    images[id] = img
    return id
end

function T.Ref(id)
    local r = refs[id]
    if r ~= nil then return r end
    local img = images[id]
    if img == nil then return nil end
    r = imgui.love.TextureRef(img)
    refs[id] = r
    return r
end

local function read(path)
    local f = io.open((string.gsub(path, '\\', '/')), 'rb') -- Windows takes / too
    if f == nil then return nil end
    local data = f:read('*a')
    f:close()
    return data
end

-- a texture's scaling: 'nearest' for pixel art drawn bigger (Goomy), unblurred
function T.Filter(id, mode)
    local img = images[id]
    if img ~= nil then img:setFilter(mode, mode) end
end

-- a picture file as a LÖVE image (nil if it isn't there or doesn't read; then whether it was there). key: black is
-- see-through, as Ashita's own addons load the game's item icons (colour key 0xFF000000: equipmon, tHotBar)
local function image(path, key)
    local data = read(path)
    if data == nil then return nil, false end
    local ok, img = pcall(function()
        local file = love.filesystem.newFileData(data, string.match(path, '[^\\/]+$') or 'x.png')
        if not key then return love.graphics.newImage(file) end
        local px = love.image.newImageData(file)
        px:mapPixel(function(_, _, r, g, b, a)
            if (r == 0) and (g == 0) and (b == 0) then return 0, 0, 0, 0 end
            return r, g, b, a
        end)
        return love.graphics.newImage(px)
    end)
    return ok and img or nil, true
end

-- GcPngSource: a picture beside the editor's files
function T.Png(path)
    local t = byPath[path]
    if t ~= nil then return t or nil end
    local img = image(path)
    byPath[path] = img and { id = add(img), w = img:getWidth(), h = img:getHeight() } or false
    return byPath[path] or nil
end

-- a picture inside the app itself (beside main.lua, in the exe): { id, w, h }, made once; nil if it isn't there
function T.Own(name)
    local key = 'app:' .. name
    local t = byPath[key]
    if t ~= nil then return t or nil end
    local ok, img = pcall(love.graphics.newImage, name)
    byPath[key] = (ok and (img ~= nil)) and { id = add(img), w = img:getWidth(), h = img:getHeight() } or false
    return byPath[key] or nil
end

-- GcIconSource: an item's icon; nil until the game has written it (asked once, in a batch at the frame's end)
T.Dir = nil -- where the game writes them (its hello)
function T.Icon(itemId)
    local t = byItem[itemId]
    if t ~= nil then return t or nil end
    if T.Dir ~= nil then
        local img, there = image(T.Dir .. tostring(itemId) .. '.bmp', true)
        if img ~= nil then
            byItem[itemId] = { id = add(img) }
            return byItem[itemId]
        end
        if there then -- written but unreadable: asking again would only write the same
            byItem[itemId] = false
            return nil
        end
    end
    byItem[itemId] = false
    wanted[#wanted + 1] = itemId
    return nil
end

-- the icons asked for this frame, to the game (call once a frame)
function T.Flush()
    if (#wanted == 0) or (T.Ask == nil) then return end
    local ids = wanted
    wanted = {}
    for i = 1, #ids, 64 do
        local chunk = {}
        for j = i, math.min(i + 63, #ids) do chunk[#chunk + 1] = ids[j] end
        T.Ask(chunk)
    end
end

-- the game wrote these: forget they were missing, so the next frame loads them
function T.Written(ids)
    for _, id in ipairs(ids or {}) do
        if byItem[id] == false then byItem[id] = nil end
    end
end

-- another character (or the game reconnected): icons ask again when missing
function T.Reset()
    for id, t in pairs(byItem) do
        if t == false then byItem[id] = nil end
    end
end

return T
