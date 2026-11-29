-- A job with no <JOB>.lua in the character folder: LuAshitacast loads its DefaultProfile (state.lua AutoLoadProfile),
-- which GoomSwap sets to this file (gcinclude, once per character). It loads GoomSwap's example for the job, so
-- /gcbuild, /gcimport and /gcedit work from login on, and says what to do. The editor treats it as the example:
-- its Save writes <Name>_<ID>\<JOB>.lua, never examples\ (gcinclude.LoadedFromExamples).

local install = AshitaCore:GetInstallPath() .. 'config\\addons\\luashitacast\\'
local job = AshitaCore:GetResourceManager():GetString('jobs.names_abbr', gState.PlayerJob)
if (type(job) == 'string') then job = job:trimend('\x00') end
local function say(msg) print(chat.header('GoomSwap'):append(chat.message(msg))) end
local function err(msg) print(chat.header('GoomSwap'):append(chat.error(msg))) end

local example = install .. 'examples\\' .. tostring(job) .. '.lua'
local chunk = (type(job) == 'string') and (job ~= '') and loadfile(example) or nil
if chunk == nil then
    err('No ' .. tostring(job) .. '.lua in your character folder, and no luashitacast\\examples\\' .. tostring(job)
        .. '.lua to start from: copy GoomSwap\'s examples folder there.')
    return { Sets = {}, HandleCommand = function() end }
end

local profile = chunk()
local onLoad = profile.OnLoad
profile.OnLoad = function()
    gProfile.FilePath, gProfile.FileName = example, job .. '.lua' -- the example, as far as GoomSwap is concerned
    GoomSwapFallback = 'start' -- gcinclude: no "this is the example" notice; this one says it
    if onLoad ~= nil then onLoad() end
    local gs = nil
    local dir = string.format('%s%s_%u\\', install, gState.PlayerName, gState.PlayerId)
    for _, n in ipairs({ gState.PlayerName .. '_' .. job .. '.lua' }) do
        local f = io.open(dir .. n, 'rb')
        if f ~= nil then
            if string.find(f:read('*a') or '', 'get_sets', 1, true) then gs = n end
            f:close()
        end
    end
    say('No ' .. job .. '.lua in your character folder: GoomSwap\'s ' .. job .. ' example is loaded. '
        .. ((gs ~= nil) and ('/gcimport ' .. gs .. ' brings your GearSwap sets in') or
            '/gcbuild keeps only the gear you own; /gcimport <file> brings a GearSwap file\'s sets in')
        .. '. Save in the set editor makes it your ' .. job .. '.lua.')
end
return profile
