-- Colour presets shared with MeebUI: the same names, order and colours (MeebUI modules/theme.lua; only the keys used
-- here). onyx, meeble and daifuku also have their own backgrounds (base) and pictures (art), here only.
-- MeebSwap follows the preset MeebUI saved for this character (config/addons/meebui/<Name>_<id>/bar.lua, `theme`);
-- settings.Theme names one instead ('meebswap' = MeebSwap's own colours). Neither: MeebSwap's own colours.
-- Meanings stay fixed: job and weapon-class colours never change; mode, toggle and state colours take the
-- preset's shade for the same meaning (MP blue, HP green, TP...).
local gctheme = {}

gctheme.ORDER = { 'vivid', 'ocean', 'abyss', 'moss', 'royal', 'dusk', 'nord', 'dracula', 'onyx', 'sunset', 'galaxy',
    'gems', 'bloodmoon', 'classic', 'meeble', 'daifuku' }
gctheme.PRESETS = {
    vivid = { hp_full = { 95, 211, 106 }, hp_50 = { 242, 201, 76 }, hp_25 = { 240, 138, 60 }, hp_0 = { 229, 72, 77 },
        mp = { 76, 156, 255 }, tp = { 140, 124, 240 }, tp_rdy = { 180, 156, 255 }, tp_max = { 255, 207, 74 },
        spell = { 111, 208, 160 }, item = { 196, 156, 255 }, hit = { 90, 168, 255 }, crit = { 255, 207, 74 },
        ws = { 224, 124, 240 }, heal = { 95, 211, 106 }, counter = { 229, 72, 77 }, r3 = { 140, 202, 255 } },
    ocean = { hp_full = { 46, 230, 198 }, hp_50 = { 242, 208, 107 }, hp_25 = { 240, 144, 90 }, hp_0 = { 229, 84, 106 },
        mp = { 58, 134, 255 }, tp = { 108, 99, 255 }, tp_rdy = { 157, 140, 255 }, tp_max = { 255, 209, 102 },
        spell = { 46, 196, 182 }, item = { 157, 140, 255 }, hit = { 26, 159, 176 }, crit = { 255, 209, 102 },
        ws = { 157, 140, 255 }, heal = { 46, 230, 198 }, counter = { 229, 84, 106 }, r3 = { 63, 208, 217 } },
    abyss = { hp_full = { 89, 195, 195 }, hp_50 = { 233, 196, 106 }, hp_25 = { 244, 132, 95 }, hp_0 = { 247, 37, 133 },
        mp = { 67, 97, 238 }, tp = { 114, 9, 183 }, tp_rdy = { 181, 23, 158 }, tp_max = { 247, 37, 133 },
        spell = { 76, 201, 240 }, item = { 181, 23, 158 }, hit = { 67, 97, 238 }, crit = { 247, 37, 133 },
        ws = { 181, 23, 158 }, heal = { 89, 195, 195 }, counter = { 229, 72, 77 }, r3 = { 76, 201, 240 } },
    moss = { hp_full = { 156, 191, 90 }, hp_50 = { 224, 195, 90 }, hp_25 = { 217, 135, 74 }, hp_0 = { 196, 84, 74 },
        mp = { 111, 159, 160 }, tp = { 168, 148, 106 }, tp_rdy = { 210, 182, 122 }, tp_max = { 240, 210, 122 },
        spell = { 156, 191, 90 }, item = { 210, 182, 122 }, hit = { 143, 191, 95 }, crit = { 240, 210, 122 },
        ws = { 210, 182, 122 }, heal = { 156, 191, 90 }, counter = { 229, 72, 77 }, r3 = { 143, 191, 95 } },
    royal = { hp_full = { 212, 175, 55 }, hp_50 = { 224, 154, 60 }, hp_25 = { 217, 102, 60 }, hp_0 = { 192, 57, 43 },
        mp = { 122, 106, 224 }, tp = { 155, 89, 182 }, tp_rdy = { 195, 155, 211 }, tp_max = { 241, 196, 15 },
        spell = { 212, 175, 55 }, item = { 195, 155, 211 }, hit = { 155, 89, 182 }, crit = { 241, 196, 15 },
        ws = { 212, 175, 55 }, heal = { 127, 209, 127 }, counter = { 229, 72, 77 }, r3 = { 155, 89, 182 } },
    dusk = { hp_full = { 246, 193, 119 }, hp_50 = { 234, 154, 151 }, hp_25 = { 224, 113, 122 },
        hp_0 = { 235, 111, 146 }, mp = { 156, 207, 216 }, tp = { 166, 139, 214 }, tp_rdy = { 196, 167, 231 },
        tp_max = { 246, 193, 119 }, spell = { 235, 188, 186 }, item = { 196, 167, 231 }, hit = { 156, 207, 216 },
        crit = { 246, 193, 119 }, ws = { 196, 167, 231 }, heal = { 156, 207, 216 }, counter = { 229, 72, 77 },
        r3 = { 196, 167, 231 } },
    nord = { hp_full = { 163, 190, 140 }, hp_50 = { 235, 203, 139 }, hp_25 = { 208, 135, 112 }, hp_0 = { 191, 97, 106 },
        mp = { 129, 161, 193 }, tp = { 157, 132, 184 }, tp_rdy = { 180, 142, 173 }, tp_max = { 235, 203, 139 },
        spell = { 136, 192, 208 }, item = { 180, 142, 173 }, hit = { 129, 161, 193 }, crit = { 235, 203, 139 },
        ws = { 180, 142, 173 }, heal = { 163, 190, 140 }, counter = { 229, 72, 77 }, r3 = { 136, 192, 208 } },
    dracula = { hp_full = { 80, 250, 123 }, hp_50 = { 241, 250, 140 }, hp_25 = { 255, 184, 108 },
        hp_0 = { 255, 85, 85 }, mp = { 139, 233, 253 }, tp = { 189, 147, 249 }, tp_rdy = { 255, 121, 198 },
        tp_max = { 241, 250, 140 }, spell = { 139, 233, 253 }, item = { 255, 121, 198 }, hit = { 189, 147, 249 },
        crit = { 241, 250, 140 }, ws = { 255, 121, 198 }, heal = { 80, 250, 123 }, counter = { 255, 85, 85 },
        r3 = { 189, 147, 249 } },
    -- onyx: near-black backgrounds of its own (base, as meeble's), for a black window
    onyx = { hp_full = { 120, 215, 150 }, hp_50 = { 235, 205, 110 }, hp_25 = { 235, 150, 90 }, hp_0 = { 230, 90, 95 },
        mp = { 150, 190, 255 }, tp = { 170, 160, 220 }, tp_rdy = { 200, 190, 255 }, tp_max = { 240, 220, 150 },
        spell = { 140, 210, 200 }, item = { 200, 190, 255 }, hit = { 150, 190, 255 }, crit = { 240, 220, 150 },
        ws = { 200, 190, 255 }, heal = { 120, 215, 150 }, counter = { 230, 90, 95 }, r3 = { 170, 180, 200 },
        base = { bg = { 4, 4, 6 }, panel = { 9, 9, 12 }, cell = { 16, 16, 20 }, edge = { 44, 46, 54 },
            title = { 14, 14, 18 }, btn = { 30, 31, 37 }, btnHi = { 44, 46, 54 }, chipBg = { 20, 20, 25 },
            grab = { 44, 46, 54 }, grabHi = { 62, 65, 76 }, section = { 150, 175, 215 }, text = { 232, 234, 238 },
            dim = { 150, 154, 162 } } },
    sunset = { hp_full = { 255, 207, 107 }, hp_50 = { 255, 150, 113 }, hp_25 = { 255, 111, 145 },
        hp_0 = { 201, 24, 74 }, mp = { 132, 94, 194 }, tp = { 214, 93, 177 }, tp_rdy = { 255, 111, 145 },
        tp_max = { 255, 199, 95 }, spell = { 255, 150, 113 }, item = { 214, 93, 177 }, hit = { 214, 93, 177 },
        crit = { 255, 199, 95 }, ws = { 255, 111, 145 }, heal = { 255, 207, 107 }, counter = { 229, 72, 77 },
        r3 = { 255, 111, 145 } },
    galaxy = { hp_full = { 224, 170, 255 }, hp_50 = { 255, 214, 165 }, hp_25 = { 255, 158, 125 },
        hp_0 = { 255, 77, 109 }, mp = { 123, 44, 191 }, tp = { 157, 78, 221 }, tp_rdy = { 199, 125, 255 },
        tp_max = { 255, 243, 176 }, spell = { 199, 125, 255 }, item = { 224, 170, 255 }, hit = { 157, 78, 221 },
        crit = { 255, 243, 176 }, ws = { 224, 170, 255 }, heal = { 224, 170, 255 }, counter = { 229, 72, 77 },
        r3 = { 157, 78, 221 } },
    gems = { hp_full = { 46, 204, 113 }, hp_50 = { 255, 215, 0 }, hp_25 = { 255, 140, 0 }, hp_0 = { 224, 17, 95 },
        mp = { 15, 82, 186 }, tp = { 155, 17, 30 }, tp_rdy = { 224, 17, 95 }, tp_max = { 255, 215, 0 },
        spell = { 46, 204, 113 }, item = { 153, 102, 204 }, hit = { 15, 82, 186 }, crit = { 255, 215, 0 },
        ws = { 224, 17, 95 }, heal = { 46, 204, 113 }, counter = { 229, 72, 77 }, r3 = { 224, 17, 95 } },
    bloodmoon = { hp_full = { 217, 217, 217 }, hp_50 = { 224, 159, 62 }, hp_25 = { 200, 60, 60 }, hp_0 = { 139, 0, 0 },
        mp = { 74, 78, 105 }, tp = { 157, 2, 8 }, tp_rdy = { 200, 60, 60 }, tp_max = { 253, 240, 213 },
        spell = { 192, 192, 192 }, item = { 157, 2, 8 }, hit = { 157, 2, 8 }, crit = { 253, 240, 213 },
        ws = { 200, 60, 60 }, heal = { 192, 192, 192 }, counter = { 214, 86, 86 }, r3 = { 157, 2, 8 } },
    classic = { hp_full = { 31, 140, 31 }, hp_50 = { 255, 204, 0 }, hp_25 = { 255, 115, 0 }, hp_0 = { 230, 26, 26 },
        mp = { 63, 127, 232 }, tp = { 106, 99, 214 }, tp_rdy = { 150, 140, 255 }, tp_max = { 255, 208, 64 },
        spell = { 89, 158, 255 }, item = { 184, 117, 255 }, hit = { 0, 0, 237 }, crit = { 119, 119, 237 },
        ws = { 184, 117, 255 }, heal = { 102, 255, 7 }, counter = { 237, 0, 0 }, r3 = { 60, 220, 120 } },
    -- MeebSwap's own (not MeebUI's): Adoulin's Meebles. Plum backgrounds of its own (base, when backgrounds take the
    -- theme's colour), a Meeble in the mascot's places (art: beside gcedit.lua) and its belt's stitching under the
    -- companion app's strip
    meeble = { hp_full = { 141, 209, 140 }, hp_50 = { 232, 196, 110 }, hp_25 = { 229, 165, 75 }, hp_0 = { 226, 92, 98 },
        mp = { 232, 135, 159 }, tp = { 190, 120, 160 }, tp_rdy = { 224, 160, 200 }, tp_max = { 240, 200, 120 },
        spell = { 126, 190, 180 }, item = { 224, 160, 200 }, hit = { 232, 135, 159 }, crit = { 240, 200, 120 },
        ws = { 224, 160, 200 }, heal = { 141, 209, 140 }, counter = { 226, 92, 98 }, r3 = { 201, 154, 106 },
        base = { bg = { 31, 20, 24 }, panel = { 38, 26, 31 }, cell = { 45, 30, 36 }, edge = { 78, 52, 61 },
            title = { 56, 35, 43 }, btn = { 62, 42, 49 }, btnHi = { 82, 55, 64 }, chipBg = { 50, 33, 40 },
            grab = { 82, 55, 64 }, grabHi = { 104, 70, 81 }, section = { 229, 145, 154 }, text = { 236, 226, 229 },
            dim = { 170, 146, 152 } },
        art = { icon = 'meeble.png', body = 'meeble_sit.png', bodySize = { 150, 163 },
            stitch = { band = { 74, 45, 36 }, mark = { 201, 154, 106 } } } },
    -- MeebSwap's own too: Grape Daifuku +1 (item 6344). Grape-skin backgrounds of its own (base), the daifuku in
    -- the mascot's places (art: drawn from the game's icon, beside gcedit.lua) and stitching in grape colours under the
    -- companion app's strip
    daifuku = { hp_full = { 146, 204, 120 }, hp_50 = { 232, 196, 110 }, hp_25 = { 230, 160, 90 },
        hp_0 = { 228, 96, 112 }, mp = { 190, 152, 220 }, tp = { 150, 110, 180 }, tp_rdy = { 222, 186, 240 },
        tp_max = { 238, 206, 140 }, spell = { 120, 190, 200 }, item = { 222, 186, 240 }, hit = { 190, 152, 220 },
        crit = { 238, 206, 140 }, ws = { 222, 186, 240 }, heal = { 146, 204, 120 }, counter = { 228, 96, 112 },
        r3 = { 238, 206, 140 },
        base = { bg = { 24, 19, 31 }, panel = { 30, 24, 39 }, cell = { 37, 30, 48 }, edge = { 68, 56, 88 },
            title = { 45, 35, 59 }, btn = { 52, 41, 68 }, btnHi = { 70, 56, 90 }, chipBg = { 41, 33, 54 },
            grab = { 70, 56, 90 }, grabHi = { 90, 73, 115 }, section = { 206, 176, 232 }, text = { 240, 234, 244 },
            dim = { 164, 152, 178 } },
        art = { icon = 'daifuku.png', body = 'daifuku_body.png', bodySize = { 203, 168 },
            stitch = { band = { 58, 38, 74 }, mark = { 214, 190, 232 } } } },
}

-- Presets taken out: a saved old name takes the closest kept one (MeebUI's theme.RENAMED the same).
gctheme.RENAMED = {
    ember = 'sunset', synth = 'dracula', aurora = 'ocean', frost = 'nord', sakura = 'dusk', citrus = 'vivid',
    candy = 'dusk', toxic = 'dracula', matrix = 'moss', obsidian = 'onyx', duality = 'abyss', vaporwave = 'galaxy',
    desert = 'sunset', gameboy = 'moss', crystal = 'gems', mono = 'onyx', retro = 'onyx', mocha = 'onyx' }
local function known(name)
    name = gctheme.RENAMED[name] or name
    return (gctheme.PRESETS[name] ~= nil) and name or nil
end

-- Which preset: the setting, else MeebUI's saved one (its default 'vivid' when bar.lua names none), else nil.
function gctheme.Resolve(setting, goomuiText)
    if type(setting) == 'string' then return known(string.lower(setting)) end
    if type(goomuiText) ~= 'string' then return nil end
    local name = string.match(goomuiText, '%[%s*["\']theme["\']%s*%]%s*=%s*["\']([%w_]+)["\']')
    return known(string.lower(name or 'vivid'))
end

-- MeebUI's bar.lua for this character, as text (never run); nil off Ashita or without MeebUI.
function gctheme.GoomuiText()
    if (gState == nil) or (gState.PlayerName == nil) or (gState.PlayerId == nil) then return nil end
    local path = string.format('%sconfig\\addons\\meebui\\%s_%u\\bar.lua', AshitaCore:GetInstallPath(),
        gState.PlayerName, gState.PlayerId)
    local f = io.open(path, 'r')
    if f == nil then return nil end
    local text = f:read('*a')
    f:close()
    return text
end

-- A preset's colour as ImGui floats, or nil.
function gctheme.Color(name, key, alpha)
    local p = gctheme.PRESETS[name or '']
    local c = p and p[key]
    return c and { c[1] / 255, c[2] / 255, c[3] / 255, alpha or 1.0 } or nil
end

-- How far apart two colours look (CIE76 delta E; ImGui floats 0-1). Under ~25 they are hard to tell apart.
local function lab(c)
    local function lin(v) return (v <= 0.04045) and (v / 12.92) or (((v + 0.055) / 1.055) ^ 2.4) end
    local function f(t) return (t > 0.008856) and (t ^ (1 / 3)) or (7.787 * t + 16 / 116) end
    local r, g, b = lin(c[1]), lin(c[2]), lin(c[3])
    local x = f((r * 0.4124 + g * 0.3576 + b * 0.1805) / 0.95047)
    local y = f(r * 0.2126 + g * 0.7152 + b * 0.0722)
    local z = f((r * 0.0193 + g * 0.1192 + b * 0.9505) / 1.08883)
    return 116 * y - 16, 500 * (x - y), 200 * (y - z)
end
-- How colourful (CIE76 chroma; under ~10 it reads as grey or white)
function gctheme.Chroma(c)
    local _, a, b = lab(c)
    return math.sqrt(a * a + b * b)
end
function gctheme.Delta(a, b)
    local l1, a1, b1 = lab(a)
    local l2, a2, b2 = lab(b)
    return math.sqrt((l1 - l2) ^ 2 + (a1 - a2) ^ 2 + (b1 - b2) ^ 2)
end

-- How far apart two colours are in brightness (WCAG contrast ratio, 1 to 21; ImGui floats 0-1).
local function luminance(c)
    local function lin(v) return (v <= 0.04045) and (v / 12.92) or (((v + 0.055) / 1.055) ^ 2.4) end
    return 0.2126 * lin(c[1]) + 0.7152 * lin(c[2]) + 0.0722 * lin(c[3])
end
function gctheme.Contrast(a, b)
    local la, lb = luminance(a), luminance(b)
    if la < lb then la, lb = lb, la end
    return (la + 0.05) / (lb + 0.05)
end
-- A preset colour shown as text on bg: under 3:1 (hard to read, as Blood Moon's MP and HP 0) it is lightened toward
-- white until it reaches 4.5:1; others as they are. MeebUI's settings window does the same with its accent.
function gctheme.Readable(c, bg)
    if gctheme.Contrast(c, bg) >= 3 then return { c[1], c[2], c[3] } end
    local out = { c[1], c[2], c[3] }
    for t = 0.05, 1.0001, 0.05 do
        out = { c[1] + (1 - c[1]) * t, c[2] + (1 - c[2]) * t, c[3] + (1 - c[3]) * t }
        if gctheme.Contrast(out, bg) >= 4.5 then break end
    end
    return out
end

-- Colours that must stay told apart (a preset may give two meanings the same shade): in order, each keeps its
-- colour if far enough from the ones before it, else takes the first that is: own[key], then a lighter, then a
-- darker shade of its colour (none: the farthest). colors[key] changed in place.
function gctheme.KeepApart(colors, order, own, gap)
    local placed = {}
    for _, key in ipairs(order) do
        local c = colors[key]
        local function mix(to, amount)
            return { c[1] + (to - c[1]) * amount, c[2] + (to - c[2]) * amount, c[3] + (to - c[3]) * amount }
        end
        local best, bestGap = nil, -1
        for _, cand in ipairs({ { c[1], c[2], c[3] }, own[key] or c, mix(1, 0.45), mix(0, 0.35) }) do
            local near = math.huge
            for _, p in ipairs(placed) do near = math.min(near, gctheme.Delta(cand, p)) end
            if near > bestGap then best, bestGap = cand, near end
            if near >= gap then break end
        end
        c[1], c[2], c[3] = best[1], best[2], best[3]
        placed[#placed + 1] = c
    end
end

return gctheme
