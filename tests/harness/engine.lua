-- GoomSwap's engine as it runs in game: LuAshitacast's own code (Thorny's, MIT; fetched once at LAC_COMMIT into
-- tests/.lac) loads a job file and runs its events, over the fake Ashita (ashita.lua) and a test's world (world.lua).
-- Gear moves the way LuAshitacast sends it: its equip packets change what the world has on.
--
--   local g = Engine.Start{ job = 'WAR', sub = 'NIN', file = 'tests/fixtures/WAR.lua', carry = { 'Naegling' } }
--   g.w:set_tp(1500); g:default(); T.eq(g.w:worn('Main'), 'Naegling')
local A = require('tests.harness.ashita')
local W = require('tests.harness.world')

local E = {}
E.LAC_COMMIT = '80e1b23a60cb4b136b872e377c90fdc2e5c14507'
E.LAC_DIR = 'tests/.lac/' .. E.LAC_COMMIT
local REPO = io.popen('pwd'):read('*l')

-- os.execute gives 0 in LuaJIT, true where it is built with Lua 5.2 compatibility (OpenResty's, on CI's Ubuntu)
local function sh(cmd)
    local r = os.execute(cmd)
    return (r == 0) or (r == true)
end

local function fetch_lac()
    local f = io.open(E.LAC_DIR .. '/equip.lua', 'rb')
    if f then f:close() return end
    assert(sh('rm -rf ' .. E.LAC_DIR .. ' && git clone -q https://github.com/ThornyFFXI/LuAshitacast ' .. E.LAC_DIR
        .. ' && git -C ' .. E.LAC_DIR .. ' checkout -q ' .. E.LAC_COMMIT), 'could not fetch LuAshitacast')
end

local loaded = false
-- One engine a test file (its globals are the game's); each Start is a fresh /lac load of the job file.
function E.Start(opts)
    local w = W.New()
    w:set_job(opts.job or 'WAR', opts.level or 99, opts.sub, opts.subLevel)
    for _, def in ipairs(opts.items or {}) do w:item(def[1], def[2], def[3]) end
    for _, name in ipairs(opts.carry or {}) do w:give(name) end
    for _, s in ipairs(opts.spells or {}) do w:spell(s[1], s[2], s[3]) end

    if E.root ~= nil then sh('rm -rf "' .. E.root .. '"') end -- the last Start's game folder
    local root = os.tmpname()
    os.remove(root)
    E.root = root
    local lac = root .. '/config/addons/luashitacast/'
    local char = lac .. w.name .. '_' .. w.id .. '/'
    assert(sh('mkdir -p "' .. char .. '"'))
    for _, d in ipairs({ 'common', 'examples', 'defaults' }) do assert(sh('ln -s "' .. REPO .. '/' .. d .. '" "' .. lac .. d .. '"')) end
    local job = w.JOBS[w.main]
    assert(sh('cp "' .. (opts.file or ('examples/' .. job .. '.lua')) .. '" "' .. char .. job .. '.lua"'))
    A.Install(w, root .. '/')

    if not loaded then
        fetch_lac()
        package.path = E.LAC_DIR .. '/?.lua;' .. package.path
        gConfigGUI = require('config')
        gData = require('data')
        gFunc = require('func')
        gEquip = require('equip')
        gState = require('state')
        -- LuAshitacast reads the clock and weather from game memory (signature scans): the world's instead
        gData.GetTimestamp = function() return { day = A.world.day or 0, hour = 12, minute = 0 } end
        gData.GetWeather = function() return A.world.weather or 0 end
        gPreservedGlobalKeys = {}
        for k in pairs(_G) do gPreservedGlobalKeys[k] = true end
        loaded = true
    end
    if gProfile ~= nil then gState.SafeCall('OnUnload') end -- the last job file goes first, as /lac load does it
    GcAppOn = false -- no companion link in tests
    gPreservedGlobalKeys.GcAppOn = true
    gState.Reset()
    gSettings.SafeCall = false -- a profile error fails the test, not just a line in chat
    gSettings.ForceEnableBags = { 11, 12, 13, 14, 15, 16 }
    gState.PlayerName, gState.PlayerId, gState.PlayerJob = w.name, w.id, w.main
    gState.PositionX, gState.PositionY = 0, 0
    local path = char .. job .. '.lua'
    gProfile = assert(loadfile(path))()
    gProfile.FilePath, gProfile.FileName = path, job .. '.lua'
    gState.SafeCall('OnLoad')
    A.Advance(1) -- InitStep's wait for the player

    local g = { w = w, root = root, log = A.log }
    -- one LuAshitacast event (state.lua HandleEquipEvent): its buffer, then the gear it sends
    function g.event(name) gState.HandleEquipEvent(name, 'auto') end
    -- HandleDefault, then GoomSwap's frame tick (holds, timers)
    function g.default()
        g.event('HandleDefault')
        A.Fire('d3d_present', 'gcinclude_tick')
    end
    -- An action as LuAshitacast sees it go out: its handlers, then the gear on at its end. Returns whether it went
    -- (not cancelled) and the gear then, slot name -> item name.
    function g.act(kind, name)
        local r = (kind == 'Spell') and w.spellByName[string.lower(name)] or w.abilityByName[string.lower(name)]
        assert(r, 'no ' .. kind .. ' ' .. name)
        gState.PlayerAction = { Block = false, Target = w.index, Type = kind, Resource = r }
        if kind == 'Spell' then
            g.event('HandlePrecast')
            if not gState.PlayerAction.Block then g.event('HandleMidcast') end
        else
            g.event((kind == 'Weaponskill') and 'HandleWeaponskill' or 'HandleAbility')
        end
        local went, worn = not gState.PlayerAction.Block, g.worn()
        gState.PlayerAction = nil
        return went, worn
    end
    function g.worn()
        local out = {}
        for slot in pairs(W.SLOTS) do out[slot] = w:worn(slot) end
        return out
    end
    -- a GoomSwap command as its /alias sends it: '/idleset Regain' runs as /lac fwd idleset Regain
    function g.command(text) gProfile.HandleCommand(string.args((string.gsub(text, '^/', '')))) end
    function g.advance(sec)
        A.Advance(sec)
        A.Fire('d3d_present', 'gcinclude_tick')
    end
    function g.said(text) -- whether the engine printed text
        for _, l in ipairs(A.log) do if string.find(l, text, 1, true) then return true end end
        return false
    end
    return g
end

return E
