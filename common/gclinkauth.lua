-- The companion link's handshake: before anything else crosses 127.0.0.1, the game and the app each prove they
-- hold the same link key (a random secret the app keeps in its save folder, which only this Windows user reads),
-- without sending it: each side answers the other's fresh nonce with HMAC-SHA256(key, role:nonces). So a program
-- that took the app's port can't run commands in the game, and one posing as a game can't steer the app.
-- (The companion app's build puts this very file in the app: companion/build/build.sh.)
--
--   game -> app   { t = 'auth', v = 1, n = gameNonce }
--   app -> game   { t = 'auth', v = 1, n = appNonce, mac = HMAC(key, 'app:' .. gameNonce .. ':' .. appNonce) }
--   game -> app   { t = 'auth', mac = HMAC(key, 'game:' .. appNonce .. ':' .. gameNonce) }, then its hello
local bit = require('bit')
local band, bor, bxor, bnot, rshift, lshift, ror, tobit =
    bit.band, bit.bor, bit.bxor, bit.bnot, bit.rshift, bit.lshift, bit.ror, bit.tobit
local byte, char, rep, format = string.byte, string.char, string.rep, string.format

local A = {}
A.VERSION = 1
A.KEY_FILE = 'link.key' -- in the app's save folder
A.APP_IDENTITY = 'goomswap-companion' -- companion\src\conf.lua's t.identity

-- == SHA-256 (FIPS 180-4) and HMAC (RFC 2104) ==
local K = {
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
}

local function u32be(x) return char(band(rshift(x, 24), 255), band(rshift(x, 16), 255), band(rshift(x, 8), 255), band(x, 255)) end

-- The 32-byte digest of msg.
function A.Sha256(msg)
    local bits = #msg * 8
    msg = msg .. '\128' .. rep('\0', (55 - #msg) % 64) .. u32be(math.floor(bits / 4294967296)) .. u32be(bits % 4294967296)
    local h0, h1, h2, h3, h4, h5, h6, h7 =
        0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19
    local w = {}
    for at = 1, #msg, 64 do
        for i = 0, 15 do
            local p = at + i * 4
            local b1, b2, b3, b4 = byte(msg, p, p + 3)
            w[i] = bor(lshift(b1, 24), lshift(b2, 16), lshift(b3, 8), b4)
        end
        for i = 16, 63 do
            local x, y = w[i - 15], w[i - 2]
            local s0 = bxor(ror(x, 7), ror(x, 18), rshift(x, 3))
            local s1 = bxor(ror(y, 17), ror(y, 19), rshift(y, 10))
            w[i] = tobit(w[i - 16] + s0 + w[i - 7] + s1)
        end
        local a, b, c, d, e, f, g, h = h0, h1, h2, h3, h4, h5, h6, h7
        for i = 0, 63 do
            local t1 = tobit(h + bxor(ror(e, 6), ror(e, 11), ror(e, 25)) + bxor(band(e, f), band(bnot(e), g)) + K[i + 1] + w[i])
            local t2 = tobit(bxor(ror(a, 2), ror(a, 13), ror(a, 22)) + bxor(band(a, b), band(a, c), band(b, c)))
            h, g, f, e, d, c, b, a = g, f, e, tobit(d + t1), c, b, a, tobit(t1 + t2)
        end
        h0, h1, h2, h3 = tobit(h0 + a), tobit(h1 + b), tobit(h2 + c), tobit(h3 + d)
        h4, h5, h6, h7 = tobit(h4 + e), tobit(h5 + f), tobit(h6 + g), tobit(h7 + h)
    end
    return u32be(h0) .. u32be(h1) .. u32be(h2) .. u32be(h3) .. u32be(h4) .. u32be(h5) .. u32be(h6) .. u32be(h7)
end

local function hex(s) return (string.gsub(s, '.', function(c) return format('%02x', byte(c)) end)) end
A.Hex = hex

local function xor_with(s, pad)
    return (string.gsub(s, '.', function(c) return char(bxor(byte(c), pad)) end))
end

-- HMAC-SHA256 of msg under key, as 64 hex digits.
function A.Hmac(key, msg)
    if #key > 64 then key = A.Sha256(key) end
    key = key .. rep('\0', 64 - #key)
    return hex(A.Sha256(xor_with(key, 0x5c) .. A.Sha256(xor_with(key, 0x36) .. msg)))
end

-- Same text, compared in a time that doesn't depend on where they differ.
function A.Equal(a, b)
    if (type(a) ~= 'string') or (type(b) ~= 'string') or (#a ~= #b) then return false end
    local d = 0
    for i = 1, #a do d = bor(d, bxor(byte(a, i), byte(b, i))) end
    return d == 0
end

-- == Randomness: Windows' RtlGenRandom, else /dev/urandom (tests, Linux) ==
local rtl = nil
local function os_random(n)
    local ok, ffi = pcall(require, 'ffi')
    if ok and (ffi.os == 'Windows') then
        if rtl == nil then
            -- RtlGenRandom: BOOLEAN WINAPI (stdcall on 32-bit, which the game is)
            pcall(ffi.cdef, 'unsigned char __stdcall SystemFunction036(void* buffer, unsigned long length);')
            local lok, lib = pcall(ffi.load, 'advapi32')
            rtl = lok and lib or false
        end
        if rtl then
            local buf = ffi.new('uint8_t[?]', n)
            if rtl.SystemFunction036(buf, n) ~= 0 then return ffi.string(buf, n) end
        end
    end
    local f = io.open('/dev/urandom', 'rb')
    if f ~= nil then
        local s = f:read(n)
        f:close()
        if (s ~= nil) and (#s == n) then return s end
    end
    return nil
end

-- n random bytes as 2n hex digits (nil: no source of randomness, so no key or nonce).
function A.RandomHex(n)
    local s = os_random(n)
    return (s ~= nil) and hex(s) or nil
end

-- A key as the app writes it: 64 hex digits.
function A.ValidKey(k)
    return (type(k) == 'string') and (string.match(k, '^%x+$') ~= nil) and (#k == 64)
end

-- Where the game finds the app's key: LÖVE's save folder for the app, fused (MeebSuite.exe, or GoomSuite.exe before) or run as a folder.
function A.KeyPaths(appdata)
    if (type(appdata) ~= 'string') or (appdata == '') then return {} end
    return { appdata .. '\\' .. A.APP_IDENTITY .. '\\' .. A.KEY_FILE,
        appdata .. '\\LOVE\\' .. A.APP_IDENTITY .. '\\' .. A.KEY_FILE }
end

function A.ReadKey(paths)
    for _, p in ipairs(paths) do
        local f = io.open(p, 'rb')
        if f ~= nil then
            local k = f:read('*a')
            f:close()
            k = k and string.match(k, '^%s*(%x+)%s*$')
            if A.ValidKey(k) then return k end
        end
    end
    return nil
end

-- == The exchange ==
local function nonce_ok(n) return (type(n) == 'string') and (#n == 32) and (string.match(n, '^%x+$') ~= nil) end

-- Game: the first line. Returns the message and what to keep for the answer (nil: no randomness).
function A.GameStart()
    local n = A.RandomHex(16)
    if n == nil then return nil end
    return { t = 'auth', v = A.VERSION, n = n }, { n = n }
end

-- Game: the app's answer. Returns the game's proof to send, or nil and why.
function A.GameCheck(key, kept, m)
    if (type(m) ~= 'table') or (m.t ~= 'auth') or not nonce_ok(m.n) then return nil, 'no handshake answer' end
    if not A.Equal(m.mac, A.Hmac(key, 'app:' .. kept.n .. ':' .. m.n)) then return nil, 'wrong key' end
    return { t = 'auth', mac = A.Hmac(key, 'game:' .. m.n .. ':' .. kept.n) }
end

-- App: the game's first line. Returns the answer and what to keep for its proof, or nil and why.
function A.AppAnswer(key, m)
    if (type(m) ~= 'table') or (m.t ~= 'auth') then return nil, 'no handshake' end
    if (m.v ~= A.VERSION) or not nonce_ok(m.n) then return nil, 'handshake version ' .. tostring(m.v) end
    local n = A.RandomHex(16)
    if n == nil then return nil, 'no randomness' end
    return { t = 'auth', v = A.VERSION, n = n, mac = A.Hmac(key, 'app:' .. m.n .. ':' .. n) }, { n = n, peer = m.n }
end

-- App: the game's proof.
function A.AppCheck(key, kept, m)
    return (type(m) == 'table') and (m.t == 'auth')
        and A.Equal(m.mac, A.Hmac(key, 'game:' .. kept.n .. ':' .. kept.peer))
end

return A
