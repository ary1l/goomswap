-- /gcbuild, /gcimport, /gcedit typed while the loaded job file isn't GoomSwap (/lac newlua's, a hand-made one):
-- gcinclude's 'goomswap_fallback' command listener sends them here. Loads luashitacast\examples\<JOB>.lua (GoomSwap
-- then sets its commands), waits for it to finish starting, and runs the command. The editor's Save writes this
-- character's <JOB>.lua, the old one backed up, never the example (gcinclude.LoadedFromExamples).
-- Works only after a GoomSwap file was loaded once this game session: nothing of GoomSwap runs before that.

local fallback = {}

local function say(msg) print(chat.header('GoomSwap'):append(chat.message(msg))) end
local function err(msg) print(chat.header('GoomSwap'):append(chat.error(msg))) end

function fallback.Run(command)
    local words = {}
    for w in string.gmatch(command or '', '%S+') do words[#words + 1] = w end
    local cmd = string.lower(string.sub(words[1] or '', 2))
    local job = AshitaCore:GetResourceManager():GetString('jobs.names_abbr', gState.PlayerJob)
    if (type(job) == 'string') then job = job:trimend('\x00') end
    if (type(job) ~= 'string') or (job == '') then err('/' .. cmd .. ': no job yet'); return end
    local mine = (gProfile ~= nil) and gProfile.FileName or nil
    local example = AshitaCore:GetInstallPath() .. 'config\\addons\\luashitacast\\examples\\' .. job .. '.lua'
    if not ashita.fs.exists(example) then
        err('/' .. cmd .. ': ' .. ((mine ~= nil) and (mine .. ' isn\'t a GoomSwap job file') or ('no ' .. job .. '.lua'))
            .. ', and there is no luashitacast\\examples\\'
            .. job .. '.lua to start from. Copy GoomSwap\'s examples folder there, or change to a job with a '
            .. 'GoomSwap file and run /gcbuild ' .. job .. ' (or /gcimport <file> ' .. job .. ').')
        return
    end
    if (mine == nil) then
        say('No ' .. job .. '.lua yet: loading GoomSwap\'s ' .. job .. ' example for /' .. cmd .. '. Save in the set '
            .. 'editor makes it your ' .. job .. '.lua.')
    else
        say(mine .. ' isn\'t a GoomSwap job file: loading GoomSwap\'s ' .. job .. ' example for /' .. cmd .. '. Save '
            .. 'in the set editor replaces your ' .. mine .. ' (the old one is backed up); until then it is unchanged.')
    end
    GoomSwapReady, GoomSwapFallback = false, cmd -- gcinclude skips its "this is the example" notice
    gState.LoadProfileEx(example)
    if not GoomSwapActive then GoomSwapFallback = nil; err('/' .. cmd .. ': the ' .. job .. ' example did not load GoomSwap.'); return end
    local args = { cmd }
    for i = 2, #words do args[#args + 1] = words[i] end
    local tries = 0
    local function step() -- GoomSwap starts once the player data is in (gcinclude.InitStep, up to 30s)
        if (GoomSwapReady == true) then GoomSwapFallback = nil; gState.SafeCall('HandleCommand', args); return end
        if (GoomSwapActive ~= true) or (tries >= 160) then
            GoomSwapFallback = nil
            err('/' .. cmd .. ': GoomSwap did not finish starting: run /' .. cmd .. ' again.')
            return
        end
        tries = tries + 1
        step:once(0.2)
    end
    step()
end

return fallback
