-- /meeb build, /meeb import, /meeb edit typed while the loaded job file isn't MeebSwap (/lac newlua's, a hand-made one):
-- gcinclude's 'meebswap_fallback' command listener sends them here. Loads luashitacast\examples\<JOB>.lua (MeebSwap
-- then sets its commands), waits for it to finish starting, and runs the command. The editor's Save writes this
-- character's <JOB>.lua, the old one backed up, never the example (gcinclude.LoadedFromExamples).
-- Works only after a MeebSwap file was loaded once this game session: nothing of MeebSwap runs before that.

local fallback = {}

local function say(msg) print(chat.header('MeebSwap'):append(chat.message(msg))) end
local function err(msg) print(chat.header('MeebSwap'):append(chat.error(msg))) end
local function show(cmd) return '/meeb ' .. string.sub(cmd, 3) end -- gcedit -> /meeb edit, as typed

-- This job's GearSwap file, when one is where LAC or a GearSwap user would put it: its name, else nil. A GearSwap
-- file has get_sets (GearSwap calls it to build the sets); LAC can't load one (it returns no profile table).
local function gearswap_file(job)
    local root = AshitaCore:GetInstallPath() .. 'config\\addons\\luashitacast\\'
    local dir = string.format('%s%s_%u\\', root, gState.PlayerName, gState.PlayerId)
    for _, p in ipairs({ dir .. job .. '.lua', dir .. gState.PlayerName .. '_' .. job .. '.lua',
        root .. gState.PlayerName .. '_' .. job .. '.lua' }) do
        local f = io.open(p, 'rb')
        if (f ~= nil) then
            local text = f:read('*a') or ''
            f:close()
            if string.find(text, 'get_sets', 1, true) then return string.match(p, '[^\\]+$') end
        end
    end
    return nil
end

-- Another /gc... command (/meeb bar, /meeb hud...) while no MeebSwap file is loaded: why, and what to do. Nothing loads.
function fallback.NotLoaded(word)
    local job = AshitaCore:GetResourceManager():GetString('jobs.names_abbr', gState.PlayerJob)
    if (type(job) == 'string') then job = job:trimend('\x00') end
    if (type(job) ~= 'string') or (job == '') then err(word .. ': MeebSwap isn\'t loaded (no job yet).'); return end
    local gs = gearswap_file(job)
    local mine = (gProfile ~= nil) and gProfile.FileName or nil
    local what = (gs == job .. '.lua') and (gs .. ' is a GearSwap file (Ashita can\'t load those)')
        or ((mine ~= nil) and (mine .. ' isn\'t a MeebSwap job file') or ('there is no ' .. job .. '.lua'))
    local fix = (gs ~= nil)
        and ('/meeb edit or /meeb import ' .. gs .. ' brings your GearSwap sets in; /meeb build starts from MeebSwap\'s '
            .. job .. ' example without them')
        or ('/meeb edit or /meeb build loads MeebSwap\'s ' .. job .. ' example')
    err(word .. ': MeebSwap isn\'t loaded on ' .. job .. ': ' .. what .. '. ' .. fix .. '; or copy examples\\' .. job .. '.lua into your character folder and /lac load.')
end

function fallback.Run(command)
    local words = {}
    for w in string.gmatch(command or '', '%S+') do words[#words + 1] = w end
    local first = string.lower(words[1] or '')
    if ((first == '/meeb') or (first == '/mb')) and (words[2] ~= nil) then -- /meeb edit -> gcedit (the code's name)
        table.remove(words, 1)
        words[1] = '/gc' .. string.lower(words[1])
    end
    local cmd = string.lower(string.sub(words[1] or '', 2))
    local job = AshitaCore:GetResourceManager():GetString('jobs.names_abbr', gState.PlayerJob)
    if (type(job) == 'string') then job = job:trimend('\x00') end
    if (type(job) ~= 'string') or (job == '') then err(show(cmd) .. ': no job yet'); return end
    local mine = (gProfile ~= nil) and gProfile.FileName or nil
    local gs = gearswap_file(job)
    local note = nil
    if (gs ~= nil) and ((cmd == 'gcedit') or ((cmd == 'gcimport') and (#words == 1))) then
        -- their sets are in it: /meeb edit and a bare /meeb import import it (Save writes <JOB>.lua, the old one backed up)
        if (cmd == 'gcedit') then note = gs .. ' is a GearSwap file: importing its sets (/meeb import ' .. gs .. ').' end
        cmd, words = 'gcimport', { '/meeb import', gs }
    elseif (gs ~= nil) and (cmd == 'gcbuild') then
        note = gs .. ' is a GearSwap file: /meeb build starts from the example and leaves its sets out. /meeb import '
            .. gs .. ' brings them in instead.'
    end
    if (mine == nil) and (gs == job .. '.lua') then mine = gs end -- the file Save replaces (Name_JOB.lua isn't)
    local example = AshitaCore:GetInstallPath() .. 'config\\addons\\luashitacast\\examples\\' .. job .. '.lua'
    if not ashita.fs.exists(example) then
        err(show(cmd) .. ': ' .. ((mine ~= nil) and (mine .. ' isn\'t a MeebSwap job file') or ('no ' .. job .. '.lua'))
            .. ', and there is no luashitacast\\examples\\'
            .. job .. '.lua to start from. Copy MeebSwap\'s examples folder there, or change to a job with a '
            .. 'MeebSwap file and run /meeb build ' .. job .. ' (or /meeb import <file> ' .. job .. ').')
        return
    end
    if (note ~= nil) then say(note) end
    if (mine == nil) then
        say('No ' .. job .. '.lua yet: loading MeebSwap\'s ' .. job .. ' example for ' .. show(cmd) .. '. Save in the set '
            .. 'editor makes it your ' .. job .. '.lua.')
    else
        say(mine .. ' isn\'t a MeebSwap job file: loading MeebSwap\'s ' .. job .. ' example for ' .. show(cmd) .. '. Save '
            .. 'in the set editor replaces your ' .. mine .. ' (the old one is backed up); until then it is unchanged.')
    end
    GoomSwapReady, GoomSwapFallback = false, cmd -- gcinclude skips its "this is the example" notice
    gState.LoadProfileEx(example)
    if not GoomSwapActive then GoomSwapFallback = nil; err(show(cmd) .. ': the ' .. job .. ' example did not load MeebSwap.'); return end
    local args = { cmd }
    for i = 2, #words do args[#args + 1] = words[i] end
    local tries = 0
    local function step() -- MeebSwap starts once the player data is in (gcinclude.InitStep, up to 30s)
        if (GoomSwapReady == true) then GoomSwapFallback = nil; gState.SafeCall('HandleCommand', args); return end
        if (GoomSwapActive ~= true) or (tries >= 160) then
            GoomSwapFallback = nil
            err(show(cmd) .. ': MeebSwap did not finish starting: run ' .. show(cmd) .. ' again.')
            return
        end
        tries = tries + 1
        step:once(0.2)
    end
    step()
end

return fallback
