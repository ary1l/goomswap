-- The updater's checks on a download before any file of it is put in:
--   Digest: one SHA-256 over every file of a zip (its folder mounted): the files' own SHA-256s, one line each
--     ("<hex>  <path>", the path from that folder, lines sorted by path), the lines hashed. A pinned source (fixed
--     commit) carries its digest in update.lua: the same commit always gives the same files, whatever zip GitHub makes.
--   Manifest: a release's goomsuite-manifest.txt, the same lines with '# ' lines above them (the project, its
--     version), and goomsuite-manifest.sig, the owner's signature of it (ECDSA P-256, SHA-256: openssl dgst -sha256
--     -sign, companion/build/sign.sh) made with a key kept offline. CheckTree: every file of the zip in the manifest
--     with its hash, and every file of the manifest in the zip. Verify: the signature, checked with update.lua's
--     public key (Windows' own CNG, bcrypt.dll; openssl run from source elsewhere).
-- companion/build/manifest.py makes the same digests and manifests.
local ffi = require('ffi')
local auth = require('gclinkauth') -- (its SHA-256 when LÖVE's own is not there: the tests)

local V = {}

local function sha256(s)
    if love and love.data and love.data.hash then return love.data.hash('sha256', s) end
    return auth.Sha256(s)
end
local function hex(s) return (string.gsub(s, '.', function(c) return string.format('%02x', string.byte(c)) end)) end
local function unhex(h) return (string.gsub(h, '%x%x', function(x) return string.char(tonumber(x, 16)) end)) end
V.Sha256Hex = function(s) return hex(sha256(s)) end

-- every file under top (a mounted folder, ending in /): { { path, hex } }, sorted by path (byte order)
function V.Files(top, rel, out)
    rel, out = rel or '', out or {}
    for _, name in ipairs(love.filesystem.getDirectoryItems(top .. rel)) do
        local info = love.filesystem.getInfo(top .. rel .. name)
        if info and (info.type == 'directory') then
            V.Files(top, rel .. name .. '/', out)
        elseif info then
            local data = love.filesystem.read(top .. rel .. name)
            if data == nil then error('could not read ' .. rel .. name) end
            out[#out + 1] = { rel .. name, V.Sha256Hex(data) }
        end
    end
    if rel == '' then table.sort(out, function(a, b) return a[1] < b[1] end) end
    return out
end
function V.Lines(files)
    local t = {}
    for i, f in ipairs(files) do t[i] = f[2] .. '  ' .. f[1] .. '\n' end
    return table.concat(t)
end
function V.Digest(top) return V.Sha256Hex(V.Lines(V.Files(top))) end

-- a manifest's text: { head = { key = value } ('# key value' lines), files = { path = hex }, n } or nil and why
function V.ParseManifest(text)
    if type(text) ~= 'string' then return nil, 'no manifest' end
    local m = { head = {}, files = {}, n = 0 }
    for line in string.gmatch(text, '([^\n]*)\n') do
        local k, v = string.match(line, '^# (%S+) (.+)$')
        if k then
            m.head[k] = v
        else
            local h, p = string.match(line, '^(%x+)  (.+)$')
            if (h == nil) or (#h ~= 64) or (m.files[p] ~= nil) then return nil, 'the manifest does not read' end
            m.files[p] = string.lower(h)
            m.n = m.n + 1
        end
    end
    if m.head['goomsuite-manifest'] ~= '1' and m.head['meebsuite-manifest'] ~= '1' then return nil, 'not a MeebSuite manifest' end
    return m
end

-- the zip's files (under top) the same as the manifest's: true, or nil and why
function V.CheckTree(top, m)
    local seen = 0
    for _, f in ipairs(V.Files(top)) do
        local want = m.files[f[1]]
        if want == nil then return nil, f[1] .. ' is not in the signed list' end
        if want ~= f[2] then return nil, f[1] .. ' is not the signed file' end
        seen = seen + 1
    end
    if seen ~= m.n then return nil, 'files of the signed list are missing' end
    return true
end

-- openssl dgst's signature (DER: SEQUENCE { INTEGER r, INTEGER s }) as r .. s, 32 bytes each; nil when it isn't one
function V.RawSig(der)
    if (type(der) ~= 'string') or (string.byte(der, 1) ~= 0x30) then return nil end
    local len = string.byte(der, 2)
    if (len == nil) or (len >= 0x80) or (len + 2 ~= #der) then return nil end
    local pos, out = 3, {}
    for i = 1, 2 do
        if string.byte(der, pos) ~= 0x02 then return nil end
        local n = string.byte(der, pos + 1)
        if (n == nil) or (n < 1) or (n > 33) then return nil end
        local v = string.sub(der, pos + 2, pos + 1 + n)
        if #v ~= n then return nil end
        v = string.gsub(v, '^%z+', '')
        if #v > 32 then return nil end
        out[i] = string.rep('\0', 32 - #v) .. v
        pos = pos + 2 + n
    end
    if pos ~= #der + 1 then return nil end
    return out[1] .. out[2]
end

-- == the signature check ==
local function utf16(s) -- (ASCII only: the names below)
    local b = ffi.new('uint16_t[?]', #s + 1)
    for i = 1, #s do b[i - 1] = string.byte(s, i) end
    return b
end
local function verify_cng(hash, raw, pub) -- Windows: bcrypt.dll's ECDSA P-256
    pcall(ffi.cdef, [[
long BCryptOpenAlgorithmProvider(void** alg, const uint16_t* id, const uint16_t* impl, unsigned long flags);
long BCryptImportKeyPair(void* alg, void* imp, const uint16_t* type, void** key, const uint8_t* blob, unsigned long n,
    unsigned long flags);
long BCryptVerifySignature(void* key, void* pad, const uint8_t* hash, unsigned long nh, const uint8_t* sig,
    unsigned long ns, unsigned long flags);
long BCryptDestroyKey(void* key);
long BCryptCloseAlgorithmProvider(void* alg, unsigned long flags);]])
    local okl, bc = pcall(ffi.load, 'bcrypt')
    if not okl then return nil, 'Windows\' bcrypt.dll did not load' end
    local alg, key = ffi.new('void*[1]'), ffi.new('void*[1]')
    local algName, blobType = utf16('ECDSA_P256'), utf16('ECCPUBLICBLOB')
    if bc.BCryptOpenAlgorithmProvider(alg, algName, nil, 0) ~= 0 then return nil, 'ECDSA is not there' end
    -- BCRYPT_ECCKEY_BLOB: 'ECS1' (an ECDSA P-256 public key), 32, then X and Y
    local blobText = 'ECS1' .. '\32\0\0\0' .. pub
    local blob = ffi.new('uint8_t[?]', #blobText)
    ffi.copy(blob, blobText, #blobText)
    local r = bc.BCryptImportKeyPair(alg[0], nil, blobType, key, blob, #blobText, 0)
    if r ~= 0 then
        bc.BCryptCloseAlgorithmProvider(alg[0], 0)
        return nil, 'the key did not load'
    end
    local h, s = ffi.new('uint8_t[32]'), ffi.new('uint8_t[64]')
    ffi.copy(h, hash, 32)
    ffi.copy(s, raw, 64)
    r = bc.BCryptVerifySignature(key[0], nil, h, 32, s, 64, 0)
    bc.BCryptDestroyKey(key[0])
    bc.BCryptCloseAlgorithmProvider(alg[0], 0)
    return r == 0
end
local function b64(s)
    local A = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'
    local out = {}
    for i = 1, #s, 3 do
        local a, b, c = string.byte(s, i, i + 2)
        local n = a * 65536 + (b or 0) * 256 + (c or 0)
        local q = {}
        for k = 1, 4 do
            local d = math.floor(n / 64 ^ (4 - k)) % 64
            q[k] = string.sub(A, d + 1, d + 1)
        end
        if b == nil then q[3] = '=' end
        if c == nil then q[4] = '=' end
        out[#out + 1] = table.concat(q)
    end
    return table.concat(out)
end
local SPKI = unhex('3059301306072a8648ce3d020106082a8648ce3d03010703420004') -- (a P-256 public key's DER, before X Y)
local function verify_openssl(msg, der, pub, dir) -- run from source, not Windows: the openssl on the PATH
    local f = { key = dir .. 'verify_key.pem', sig = dir .. 'verify.sig', msg = dir .. 'verify.txt' }
    local function put(p, d) local h = io.open(p, 'wb') if h == nil then return false end h:write(d) h:close() return true end
    if not (put(f.key, '-----BEGIN PUBLIC KEY-----\n' .. b64(SPKI .. pub) .. '\n-----END PUBLIC KEY-----\n')
        and put(f.sig, der) and put(f.msg, msg)) then return nil, 'could not write the check\'s files' end
    local r = os.execute(string.format('openssl dgst -sha256 -verify "%s" -signature "%s" "%s" >/dev/null 2>&1',
        f.key, f.sig, f.msg))
    for _, p in pairs(f) do os.remove(p) end
    return (r == 0) or (r == true)
end

-- msg signed with the key pubHex (X and Y, 128 hex digits) as der (openssl's signature): true, or nil/false and why.
-- dir: a folder for openssl's files (not Windows)
function V.Verify(msg, der, pubHex, dir)
    if (type(pubHex) ~= 'string') or not string.match(pubHex, '^' .. string.rep('%x', 128) .. '$') then
        return nil, 'no signing key'
    end
    local raw = V.RawSig(der)
    if raw == nil then return nil, 'the signature does not read' end
    local pub = unhex(pubHex)
    local ok, err
    if jit.os == 'Windows' then ok, err = verify_cng(sha256(msg), raw, pub)
    else ok, err = verify_openssl(msg, der, pub, dir or './') end
    if ok then return true end
    return false, err or 'the signature is not the owner\'s'
end
V._b64 = b64

-- a signature made with a throwaway test key (not the owner's): this PC's check must take it, and refuse it on other
-- text. true, or false and why
local TEST_KEY = '0b47cf16028e9491263f0251def89c197b024463effab2e597377c854cba33596b4a482cd8bcf09e084f35e93c38987d84a61b03263c54e4fccf0b63c397238a'
local TEST_SIG = '3045022100f10729d6af69ae5e7992a0c7bbf5826a2eeb449b6e4660435de7147637ca8b4002203c5618bc775b1455186e51519d4cb15bbc5c8b09b2e2f6a7bee2210948f381a7'
function V.SelfTest(dir)
    local msg, der = 'meebsuite signature self-test\n', unhex(TEST_SIG)
    local ok, why = V.Verify(msg, der, TEST_KEY, dir)
    if not ok then return false, 'a good signature was refused (' .. tostring(why) .. ')' end
    if V.Verify(msg .. 'x', der, TEST_KEY, dir) then return false, 'a wrong signature was taken' end
    return true
end

return V
