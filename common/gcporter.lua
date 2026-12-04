-- Get gear and Pack, step by step, with Thorny's Packer plugin and Porter addon. LuAshitacast hands each the loaded
-- job file's list (every set's gear plus profile.Packer): /lac gear to Packer; /lac preppack, pack, prepunpack and
-- unpack to Porter (LuAshitacast integration.lua; Porter integration.lua).
--   Get gear: by a Porter Moogle, /lac prepunpack (the slips holding this job's pieces into Inventory), then
--     /lac unpack (those pieces off the slips), then /lac gear (Packer: into the wardrobes). Elsewhere, /lac gear.
--   Pack: by a Porter Moogle, /lac preppack (the pieces this job does not use that a slip can hold, and their slips,
--     into Inventory), then /lac pack (onto the slips). /lac pack alone stores only what is already in Inventory.
-- Packer raises packer_finished, packer_failed or packer_interrupted when /lac gear ends. A Porter that raises
-- porter_finished / porter_failed when pack or unpack ends is followed at once; otherwise its run is over once its
-- moogle traffic (trades 0x36, the moogle's menu 0x34, menu answers 0x5B) is quiet for QUIET seconds (Porter retries
-- a trade every 6 s by default). While Packer runs it blocks NPC trades (0x36), so the two
-- never run at once here. Porter's prep sends its bag moves (0x29) at once and waits on nothing; the server answers
-- with item updates (0x1E ITEM_NUM, 0x1F ITEM_LIST, 0x20 ITEM_ATTR: XiPackets). The prep step ends PREP_SETTLE s after
-- the last of them, or at PREP_WAIT if none come (nothing to move).
-- A Porter that raises porter_started when a run begins (prep included) is followed by its events alone: the step
-- ends on porter_finished / porter_failed, not on the waits above (PREP_EVENT_WAIT: a cap past Porter's own).
-- A step that waits on a command starts as the command is queued, so no event can come before it.
local M = {}
M.PREP_WAIT = 3
M.PREP_SETTLE = 0.5
M.QUIET = 8
M.PREP_EVENT_WAIT = 15
M.PORTER_TIMEOUT = 180
M.PACKER_TIMEOUT = 300
M.PORTER_TRAFFIC_OUT = { [0x36] = true, [0x5B] = true }
M.PORTER_TRAFFIC_IN = { [0x34] = true }
M.ITEM_TRAFFIC_IN = { [0x1E] = true, [0x1F] = true, [0x20] = true }
M.PACKER_END = { packer_finished = 'finished', packer_failed = 'failed', packer_interrupted = 'interrupted' }
M.PORTER_END = { porter_finished = 'finished', porter_failed = 'failed' }
M.PORTER_START = 'porter_started'

-- deps: queue(cmd), now() -> seconds, porterNear() -> bool, refresh() (the Packer list again: what you own now),
--       say(msg), err(msg), listen(bool) (start / stop feeding Tick, Traffic and PluginEvent).
function M.New(deps)
    local r = {}
    local steps, current, label = nil, nil, nil
    local function stop()
        steps, current, label = nil, nil, nil
        deps.listen(false)
    end
    local function lac(word) return { kind = 'cmd', cmd = '/lac ' .. word } end
    local function pack_steps(out)
        out[#out + 1] = lac('preppack')
        out[#out + 1] = { kind = 'prep' }
        out[#out + 1] = lac('pack')
        out[#out + 1] = { kind = 'porter' }
    end
    local function start(name, list)
        steps, current, label = list, nil, name
        deps.listen(true)
        return true
    end
    function r.Busy() return steps ~= nil end
    function r.Cancel() if steps ~= nil then stop() end end
    -- thenPack: pack once the gear is in (the job change's swap), only by a Porter Moogle.
    function r.GetGear(thenPack)
        if steps ~= nil then deps.err(label .. ' is still running.'); return false end
        local list = {}
        if deps.porterNear() then
            list[#list + 1] = lac('prepunpack')
            list[#list + 1] = { kind = 'prep' }
            list[#list + 1] = lac('unpack')
            list[#list + 1] = { kind = 'porter' }
        end
        list[#list + 1] = lac('gear')
        list[#list + 1] = { kind = 'packer' }
        if thenPack then list[#list + 1] = { kind = 'pack' } end
        return start('Get gear', list)
    end
    -- quiet: the job change's swap, which says nothing away from a moogle.
    function r.Pack(quiet)
        if steps ~= nil then deps.err(label .. ' is still running.'); return false end
        if not deps.porterNear() then
            if not quiet then deps.err('Pack: stand by a Porter Moogle (the Porter addon stores on its slips).') end
            return false
        end
        local list = {}
        pack_steps(list)
        return start('Pack', list)
    end
    function r.Traffic() -- a Porter packet (see PORTER_TRAFFIC_*)
        if (current ~= nil) and (current.kind == 'porter') then current.last = deps.now() end
    end
    function r.ItemTraffic() -- an item update (see ITEM_TRAFFIC_IN)
        if (current ~= nil) and (current.kind == 'prep') then current.last = deps.now() end
    end
    function r.PluginEvent(name)
        local how = M.PACKER_END[name]
        if (how ~= nil) and (current ~= nil) and (current.kind == 'packer') then current.ended = how end
        local kind = (current ~= nil) and current.kind
        if (name == M.PORTER_START) and ((kind == 'porter') or (kind == 'prep')) then current.started = true end
        how = M.PORTER_END[name]
        if (how ~= nil) and ((kind == 'porter') or ((kind == 'prep') and current.started)) then current.ended = how end
    end
    function r.Tick()
        if steps == nil then return end
        local now = deps.now()
        if current == nil then
            current = table.remove(steps, 1)
            if current == nil then stop(); return end
            current.at = now
        end
        local s = current
        if s.kind == 'cmd' then
            deps.refresh()
            deps.queue(s.cmd)
            current = table.remove(steps, 1) -- its wait starts now: an event can't come before it
            if current ~= nil then current.at = now end
        elseif (s.kind == 'prep') and s.started then
            if s.ended == 'failed' then
                deps.err(label .. ': Porter failed; the steps after it were not run.')
                stop()
            elseif (s.ended == 'finished') or (now - s.at >= M.PREP_EVENT_WAIT) then current = nil end
        elseif s.kind == 'prep' then
            local settled = (s.last ~= nil) and (now - s.last >= M.PREP_SETTLE)
            if settled or (now - s.at >= M.PREP_WAIT) then current = nil end
        elseif s.kind == 'porter' then
            if s.ended == 'failed' then
                deps.err(label .. ': Porter failed; the steps after it were not run.')
                stop()
            elseif (s.ended == 'finished') or ((not s.started) and (now - (s.last or s.at) >= M.QUIET)) then
                current = nil
            elseif now - s.at >= M.PORTER_TIMEOUT then
                deps.err(label .. ': Porter is still busy after ' .. M.PORTER_TIMEOUT .. ' s; stopped here.')
                stop()
            end
        elseif s.kind == 'packer' then
            if s.ended == 'finished' then current = nil
            elseif s.ended ~= nil then
                deps.err(label .. ': Packer ' .. s.ended .. '; the steps after it were not run.')
                stop()
            elseif now - s.at >= M.PACKER_TIMEOUT then
                deps.err(label .. ': Packer did not finish in ' .. M.PACKER_TIMEOUT .. ' s; stopped here.')
                stop()
            end
        elseif s.kind == 'pack' then
            current = nil
            if deps.porterNear() then pack_steps(steps) end
        end
        if (steps ~= nil) and (current == nil) and (#steps == 0) then stop() end
    end
    return r
end

-- Within Porter's own reach of a Porter Moogle (Porter data.lua GetPorterIndex: the same test).
function M.PorterNear()
    local ent = AshitaCore:GetMemoryManager():GetEntity()
    for i = 1, 0x400 do
        if (ent:GetRawEntity(i) ~= nil) and (ent:GetName(i) == 'Porter Moogle') and (ent:GetDistance(i) < 35) then
            return true
        end
    end
    return false
end

-- The game's side: Ashita's events and clock. engine: gcinclude (FillPacker, Say, Err). The events are registered on
-- first use and stay, idle, until Uninstall (gcinclude's unload), as gcmove's pump does.
local registered = false
function M.Install(engine)
    local runner
    local function listen(on)
        if (not on) or registered then return end
        registered = true
        ashita.events.register('d3d_present', 'gcporter_tick', function()
            local ok, e = pcall(runner.Tick)
            if not ok then -- a fault every frame would spam: stop, say it once
                runner.Cancel()
                engine.Err('Get gear / Pack stopped: ' .. tostring(e))
            end
        end)
        ashita.events.register('packet_out', 'gcporter_out', function(e)
            if M.PORTER_TRAFFIC_OUT[e.id] then runner.Traffic() end
        end)
        ashita.events.register('packet_in', 'gcporter_in', function(e)
            if M.PORTER_TRAFFIC_IN[e.id] then runner.Traffic()
            elseif M.ITEM_TRAFFIC_IN[e.id] then runner.ItemTraffic() end
        end)
        ashita.events.register('plugin_event', 'gcporter_plugin', function(e) runner.PluginEvent(e.name) end)
    end
    runner = M.New({
        queue = function(cmd) AshitaCore:GetChatManager():QueueCommand(1, cmd) end,
        now = os.clock,
        porterNear = M.PorterNear,
        refresh = function() engine.FillPacker(true) end,
        say = engine.Say,
        err = engine.Err,
        listen = listen,
    })
    return runner
end
function M.Uninstall()
    if not registered then return end
    registered = false
    ashita.events.unregister('d3d_present', 'gcporter_tick')
    ashita.events.unregister('packet_out', 'gcporter_out')
    ashita.events.unregister('packet_in', 'gcporter_in')
    ashita.events.unregister('plugin_event', 'gcporter_plugin')
end

return M
