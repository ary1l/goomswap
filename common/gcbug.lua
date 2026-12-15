-- /meeb bug: the bug report's capture and send. Capture: MeebSwap's version, the job file's name, zone and job, the last
-- errors (GcRecentErrors), with character names, the Windows user name and the Ashita folder left out. Send: to
-- MeebSuite's report relay (a Cloudflare Worker that opens an issue on GitHub: no account, no email), by Windows' own
-- curl.exe with no window, checked each frame (Poll). The window is the set editor's (gcedit.Bug).
local gcbug = {}
local ffi = require('ffi')

gcbug.URL = 'https://goomsuite-report.aryllcycle.workers.dev/report'
gcbug.CATEGORIES = { 'Gear swaps', 'Set editor', 'Get gear / Pack', 'HUD / bar', 'Combat', 'Not responding',
    'Freeze / crash', 'Other' }

local function scrub(s)
    s = tostring(s)
    local function lit(x) return (string.gsub(x, '%p', '%%%0')) end
    local party = AshitaCore:GetMemoryManager():GetParty()
    for i = 0, 17 do
        local n = party:GetMemberName(i)
        if (n ~= nil) and (#n >= 3) then s = string.gsub(s, lit(n), (i == 0) and '<you>' or '<member>') end
    end
    local root = string.gsub(AshitaCore:GetInstallPath() or '', '[\\/]+$', '')
    if root ~= '' then s = string.gsub(s, lit(root), '<ashita>') end
    s = string.gsub(s, '([Uu]sers[\\/])[^\\/]+', '%1<you>')
    return s
end

gcbug.Scrub = scrub

function gcbug.Capture(engine)
    local out = {}
    local player = AshitaCore:GetMemoryManager():GetPlayer()
    local res = AshitaCore:GetResourceManager()
    out[#out + 1] = string.format('MeebSwap %s (LuAshitacast, Ashita v4)', tostring(engine.Version))
    local file = (gProfile ~= nil) and (type(gProfile.FilePath) == 'string') and string.match(gProfile.FilePath, '([^\\/]+)$')
    out[#out + 1] = 'Job file: ' .. tostring(file or 'none loaded')
    out[#out + 1] = string.format('Zone %s, %s%s', tostring(AshitaCore:GetMemoryManager():GetParty():GetMemberZone(0)),
        tostring(res:GetString('jobs.names_abbr', player:GetMainJob()) or '?'), tostring(player:GetMainJobLevel()))
    local errs = GcRecentErrors or {}
    if #errs == 0 then out[#out + 1] = 'MeebSwap errors since load: none'
    else
        out[#out + 1] = 'MeebSwap errors since load:'
        for _, e in ipairs(errs) do out[#out + 1] = '  ' .. e end
    end
    return scrub(table.concat(out, '\n'))
end

pcall(ffi.cdef, [[
typedef struct { uint32_t cb; void* r1; void* desk; void* title; uint32_t x, y, w, h, cx, cy, attr, flags;
    uint16_t show, r2; void* r3; void* in; void* out; void* err; } GB_SI;
typedef struct { void* process; void* thread; uint32_t pid, tid; } GB_PI;
int CreateProcessA(const char* app, char* cmd, void* pa, void* ta, int inherit, uint32_t flags, void* env,
    const char* dir, GB_SI* si, GB_PI* pi);
uint32_t WaitForSingleObject(void* h, uint32_t ms);
int CloseHandle(void* h);
]])

local function json_str(v)
    return '"' .. string.gsub(tostring(v), '[%c"\\]', function(c)
        local m = { ['"'] = '\\"', ['\\'] = '\\\\', ['\n'] = '\\n', ['\r'] = '\\r', ['\t'] = '\\t' }
        return m[c] or string.format('\\u%04x', string.byte(c))
    end) .. '"'
end
local function write(path, s)
    local f = io.open(path, 'wb')
    if f == nil then return false end
    f:write(s)
    f:close()
    return true
end
local function read(path)
    local f = io.open(path, 'rb')
    if f == nil then return nil end
    local s = f:read('*a')
    f:close()
    return s
end

local job = nil -- the running send: { pi, dir, done }
function gcbug.Busy() return job ~= nil end

-- done(ok, number or why not), from Poll
function gcbug.Send(engine, category, text, info, done)
    if job ~= nil then return 'a report is still on its way' end
    local dir = string.format('%s\\config\\addons\\luashitacast\\report\\',
        (string.gsub(AshitaCore:GetInstallPath(), '[\\/]+$', '')))
    ashita.fs.create_directory(dir)
    local body = string.format('{"part":"GoomSwap","category":%s,"version":%s,"text":%s,"info":%s}', json_str(category),
        json_str(engine.Version), json_str(text), json_str(info))
    os.remove(dir .. 'answer.json')
    local cfg = 'request = "POST"\nheader = "Content-Type: application/json"\nheader = "X-GoomSuite: report-1"\n'
        .. 'data-binary = "@' .. string.gsub(dir .. 'report.json', '\\', '\\\\') .. '"\n'
    if not (write(dir .. 'report.json', body) and write(dir .. 'curl.cfg', cfg)) then return 'could not write the report file' end
    local exe = (os.getenv('SystemRoot') or 'C:\\Windows') .. '\\System32\\curl.exe'
    local cmd = string.format('curl -sSL --max-time 60 -K "%scurl.cfg" -o "%sanswer.json" "%s"', dir, dir, gcbug.URL)
    local si, pi = ffi.new('GB_SI'), ffi.new('GB_PI')
    si.cb = ffi.sizeof('GB_SI')
    local buf = ffi.new('char[?]', #cmd + 1, cmd)
    if ffi.C.CreateProcessA(exe, buf, nil, nil, 0, 0x08000000, nil, nil, si, pi) == 0 then
        return 'curl.exe did not start (Windows 10 or newer has it)'
    end
    job = { pi = pi, dir = dir, done = done }
    return nil
end

function gcbug.Poll()
    if (job == nil) or (ffi.C.WaitForSingleObject(job.pi.process, 0) ~= 0) then return end
    ffi.C.CloseHandle(job.pi.thread)
    ffi.C.CloseHandle(job.pi.process)
    local a = read(job.dir .. 'answer.json') or ''
    os.remove(job.dir .. 'report.json')
    os.remove(job.dir .. 'curl.cfg')
    os.remove(job.dir .. 'answer.json')
    local done = job.done
    job = nil
    local n = tonumber(string.match(a, '"number"%s*:%s*(%d+)'))
    if n then done(true, n) else done(false, string.match(a, '"error"%s*:%s*"([^"]+)"') or 'no answer from the relay') end
end

return gcbug
