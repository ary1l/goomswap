-- Shared profiles: job files you and your friends pass around through one cloud folder each of you syncs
-- (OneDrive, Dropbox, Google Drive...). Plain files, no server: <folder>\<JOB>\<By> - <Title>.lua, each a GoomSwap
-- job file under a short header (title, by, job, date, note). The app lists them, opens one as a draft (its Save
-- makes it your <JOB>.lua, the old one backed up) and shares yours. A new folder starts with GoomSwap's examples.
local fs = require('shim.fs')

local P = {}
P.NAME = 'GoomSwap Profiles' -- the folder made in a cloud folder
P.JOBS = { 'WAR', 'MNK', 'WHM', 'BLM', 'RDM', 'THF', 'PLD', 'DRK', 'BST', 'BRD', 'RNG', 'SAM', 'NIN', 'DRG', 'SMN',
    'BLU', 'COR', 'PUP', 'DNC', 'SCH', 'GEO', 'RUN' }
local HEAD = '-- GoomSwap profile: '

local function slash(p) return (string.gsub(tostring(p), '\\', '/')) end
local function read(path)
    local f = io.open(slash(path), 'rb')
    if f == nil then return nil end
    local t = f:read('*a')
    f:close()
    return t
end
local function write(path, text)
    local f = io.open(slash(path), 'wb')
    if f == nil then return false end
    f:write(text)
    f:close()
    return true
end
P.Read = read

-- == Where: the folder kept in the app's own save folder (profiles.txt) ==
function P.Folder()
    local t = love.filesystem.read('profiles.txt')
    t = (t ~= nil) and string.match(t, '^%s*(.-)%s*$') or ''
    return (t ~= '') and t or nil
end
function P.SetFolder(path) love.filesystem.write('profiles.txt', tostring(path or '')) end
function P.By() -- the name you share under (kept: by.txt)
    local t = love.filesystem.read('by.txt')
    return (t ~= nil) and string.match(t, '^%s*(.-)%s*$') or ''
end
function P.SetBy(by) love.filesystem.write('by.txt', tostring(by or '')) end

-- The cloud folders this PC syncs, OneDrive first (it comes with Windows), then Dropbox, then Google Drive:
-- { { label, root, folder } } where folder = root\GoomSwap Profiles. Read where each app says it keeps its folder:
-- OneDrive's environment variables; Dropbox's info.json ("path"); Google Drive's drive letter (My Drive).
function P.Candidates()
    local out, seen = {}, {}
    local function add(label, root)
        if (root == nil) or (root == '') then return end
        local key = string.lower(slash(root))
        if seen[key] or not fs.exists(root) then return end
        seen[key] = true
        out[#out + 1] = { label = label, root = root, folder = root .. '\\' .. P.NAME }
    end
    add('OneDrive', os.getenv('OneDriveConsumer'))
    add('OneDrive', os.getenv('OneDrive'))
    add('OneDrive (work or school)', os.getenv('OneDriveCommercial'))
    for _, base in ipairs({ os.getenv('APPDATA'), os.getenv('LOCALAPPDATA') }) do
        local info = (base ~= nil) and read(base .. '\\Dropbox\\info.json') or nil
        for path in string.gmatch(info or '', '"path"%s*:%s*"(.-)"') do
            add('Dropbox', (string.gsub(path, '\\\\', '\\')))
        end
    end
    for _, letter in ipairs({ 'G', 'H', 'I', 'J', 'K' }) do add('Google Drive', letter .. ':\\My Drive') end
    return out
end

-- the folder and its job folders, made when missing; false and why
function P.Make(folder)
    if not fs.exists(folder) then fs.create_directory(folder) end
    if not fs.exists(folder) then return false, 'cannot make ' .. folder end
    for _, job in ipairs(P.JOBS) do
        local d = folder .. '\\' .. job
        if not fs.exists(d) then fs.create_directory(d) end
    end
    return true
end

-- == A profile: the header (title, by, job, shared, note) and the job file under it ==
function P.Header(meta)
    local lines = { HEAD .. tostring(meta.title or '?') }
    for _, k in ipairs({ 'by', 'job', 'shared', 'note' }) do
        if (meta[k] ~= nil) and (meta[k] ~= '') then
            lines[#lines + 1] = '-- ' .. k .. ': ' .. string.gsub(tostring(meta[k]), '[\r\n]+', ' ')
        end
    end
    lines[#lines + 1] = '-- (from the GoomSwap app\'s Profiles: it opens as a draft, and its Save makes it your '
        .. tostring(meta.job or '<JOB>') .. '.lua)'
    return table.concat(lines, '\n') .. '\n\n'
end
-- { title, by, job, shared, note }, and the job file without the header (as it was shared)
function P.Parse(text)
    text = tostring(text or '')
    if string.sub(text, 1, #HEAD) ~= HEAD then return nil, text end
    local meta, at = {}, 1
    while at <= #text do -- the header's lines: up to the blank line after it
        local nl = string.find(text, '\n', at, true)
        local line = string.gsub(string.sub(text, at, (nl or (#text + 1)) - 1), '\r$', '')
        if not string.match(line, '^%-%-') then break end
        local title = string.match(line, '^%-%- GoomSwap profile: (.*)$')
        local k, v = string.match(line, '^%-%- (%a+): (.*)$')
        if title ~= nil then meta.title = title elseif k ~= nil then meta[k] = v end
        at = (nl or #text) + 1
    end
    local body = string.gsub(string.sub(text, at), '^\r?\n', '')
    return meta, body
end

-- A safe file name: no \ / : * ? " < > | and no dots or spaces at its ends.
local function clean(s)
    s = string.gsub(tostring(s or ''), '[\\/:%*%?"<>|%c]', '')
    s = string.gsub(s, '^[%s%.]+', '')
    return (string.gsub(s, '[%s%.]+$', ''))
end

-- Every profile in the folder: { path, file, job, title, by, shared, note }, by job then title.
function P.List(folder)
    local out = {}
    for _, job in ipairs(P.JOBS) do
        local dir = folder .. '\\' .. job .. '\\'
        for _, file in ipairs(fs.get_directory(dir, '%.[Ll][Uu][Aa]$') or {}) do
            local text = read(dir .. file) or ''
            local meta = P.Parse(string.sub(text, 1, 4096)) or {}
            out[#out + 1] = { path = dir .. file, file = file, job = job, title = meta.title or (string.gsub(file,
                '%.[Ll][Uu][Aa]$', '')), by = meta.by or '', shared = meta.shared or '', note = meta.note or '' }
        end
    end
    table.sort(out, function(a, b)
        if a.job ~= b.job then return a.job < b.job end
        return string.lower(a.title) < string.lower(b.title)
    end)
    return out
end

-- GoomSwap's examples into a folder: each job's examples\<JOB>.lua as <JOB>\GoomSwap - <JOB> example.lua (one
-- there already: left as it is). How many were written.
function P.Seed(folder, examplesDir)
    local n = 0
    for _, job in ipairs(P.JOBS) do
        local text = read(examplesDir .. job .. '.lua')
        local path = folder .. '\\' .. job .. '\\GoomSwap - ' .. job .. ' example.lua'
        if (text ~= nil) and (read(path) == nil) then
            local meta = { title = job .. ' example', by = 'GoomSwap', job = job, shared = os.date('%Y-%m-%d'),
                note = 'GoomSwap\'s own example: every set it looks for, ready to fill with your gear.' }
            if write(path, P.Header(meta) .. text) then n = n + 1 end
        end
    end
    return n
end

-- == Names out of a shared file ==
-- A file's parts as Lua reads them, in order: code, comments (-- and --[[ ]]) and strings ('', "", [[ ]]).
local function lex(text)
    local parts, i, start, n = {}, 1, 1, #text
    local function push(kind, a, b) if b >= a then parts[#parts + 1] = { kind = kind, text = string.sub(text, a, b) } end end
    while true do
        local at = string.find(text, '[%-\'"%[]', i)
        if at == nil then break end
        local c = string.sub(text, at, at)
        local j = nil
        if (c == '-') and (string.sub(text, at, at + 1) == '--') then
            local lvl = string.match(text, '^%[(=*)%[', at + 2)
            if lvl ~= nil then
                local _, e = string.find(text, ']' .. lvl .. ']', at + 4 + #lvl, true)
                j = e or n
            else
                local e = string.find(text, '\n', at + 2, true)
                j = e and (e - 1) or n
            end
            push('code', start, at - 1)
            push('comment', at, j)
        elseif (c == '"') or (c == "'") then
            j = at + 1
            while j <= n do
                local d = string.sub(text, j, j)
                if d == '\\' then j = j + 2
                elseif (d == c) or (d == '\n') then break
                else j = j + 1 end
            end
            j = math.min(j, n)
            push('code', start, at - 1)
            push('string', at, j)
        elseif (c == '[') and (string.match(text, '^%[=*%[', at) ~= nil) then
            local lvl = string.match(text, '^%[(=*)%[', at)
            local _, e = string.find(text, ']' .. lvl .. ']', at + 2 + #lvl, true)
            j = e or n
            push('code', start, at - 1)
            push('string', at, j)
        end
        if j ~= nil then i, start = j + 1, j + 1 else i = at + 1 end
    end
    push('code', start, n)
    return parts
end

local function name_pattern(name) -- the name as a whole word, any case
    local p = string.gsub(tostring(name), '%a', function(ch) return '[' .. string.upper(ch) .. string.lower(ch) .. ']' end)
    return '%f[%w]' .. p .. '%f[%W]'
end

-- The settings whose values are character names (common\gcruntime.lua: the HUD's owners, your Multisend boxes).
P.NAME_SETTINGS = { 'HUDOwners', 'MyBoxes' }

-- A file with character names left out: yours as Me, your other characters' and any in its name settings as Box1,
-- Box2... in the order they first show. Only where a name is a name, so gear, spells and code stay as they are:
-- comments; a string that is just the name ('Goomy': HUDOwners, MyBoxes, a name compared); a chat command string
-- ('/ms sendto Goomy ...'). The file, and { { name, as, n } } for each name it had.
function P.Anonymize(text, own, others)
    local names, seen = {}, {}
    local function add(name, as)
        if (type(name) ~= 'string') or not string.match(name, '^%a%a%a+$') then return end -- (FFXI names: 3+ letters)
        local key = string.lower(name)
        if seen[key] then return end
        seen[key] = true
        names[#names + 1] = { name = name, as = as, n = 0 }
    end
    add(own, 'Me')
    for _, name in ipairs(others or {}) do add(name, nil) end
    for _, setting in ipairs(P.NAME_SETTINGS) do
        for body in string.gmatch(text, setting .. '%s*=%s*T?%s*(%b{})') do
            for _, word in string.gmatch(body, '([\'"])(%a+)%1') do add(word, nil) end
        end
    end
    local boxes = 0
    local function as_of(e) -- its stand-in, given the first time it is used
        e.n = e.n + 1
        if e.as == nil then boxes = boxes + 1; e.as = 'Box' .. boxes end
        return e.as
    end
    local parts = lex(text)
    for _, part in ipairs(parts) do
        if part.kind == 'comment' then
            for _, e in ipairs(names) do
                part.text = string.gsub(part.text, name_pattern(e.name), function() return as_of(e) end)
            end
        elseif part.kind == 'string' then
            local q = string.sub(part.text, 1, 1)
            if ((q == '"') or (q == "'")) and (#part.text >= 2) and (string.sub(part.text, -1) == q) then
                local inner = string.sub(part.text, 2, -2)
                local whole = string.lower(string.match(inner, '^%s*(.-)%s*$'))
                local done = false
                for _, e in ipairs(names) do
                    if whole == string.lower(e.name) then part.text, done = q .. as_of(e) .. q, true break end
                end
                if not done and string.match(inner, '^%s*/') then -- a chat command: names in it
                    for _, e in ipairs(names) do
                        inner = string.gsub(inner, name_pattern(e.name), function() return as_of(e) end)
                    end
                    part.text = q .. inner .. q
                end
            end
        end
    end
    local out, list = {}, {}
    for i, part in ipairs(parts) do out[i] = part.text end
    for _, e in ipairs(names) do if e.n > 0 then list[#list + 1] = { name = e.name, as = e.as, n = e.n } end end
    return table.concat(out), list
end

-- Share a job file: <folder>\<JOB>\<By> - <Title>.lua (one there by someone else: (2), (3)...; your own: replaced).
-- The path written, or nil and why.
function P.Share(folder, meta, text)
    local ok, why = P.Make(folder)
    if not ok then return nil, why end
    local base = clean((meta.by ~= '' and (meta.by .. ' - ') or '') .. meta.title)
    if base == '' then return nil, 'give it a title' end
    local dir = folder .. '\\' .. meta.job .. '\\'
    for n = 1, 20 do
        local path = dir .. base .. ((n > 1) and (' (' .. n .. ')') or '') .. '.lua'
        local old = read(path)
        local oldBy = (old ~= nil) and (P.Parse(old) or {}).by or nil
        if (old == nil) or (oldBy == meta.by) then
            if not write(path, P.Header(meta) .. text) then return nil, 'cannot write ' .. path end
            return path
        end
    end
    return nil, 'too many profiles named ' .. base
end

return P
