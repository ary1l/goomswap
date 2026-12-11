-- The GoomSuite app's window (LÖVE 11.5). Started under its old name (GoomSwap.exe) with GoomSuite.exe beside it:
-- no window, it only starts GoomSuite.exe (exe.lua).
local exe = require('exe')
function love.conf(t)
    t.identity = 'goomswap-companion' -- its save folder (imgui.ini: where things were left); kept through the rename
    t.version = '11.5'
    t.console = false
    t.window.title = 'GoomSuite'
    t.window.width = 1280
    t.window.height = 760
    t.window.minwidth = 900
    t.window.minheight = 500
    t.window.resizable = true
    t.window.vsync = 1
    -- what it doesn't use
    t.modules.audio = false
    t.modules.sound = false
    t.modules.joystick = false
    t.modules.physics = false
    t.modules.video = false
    if exe.Forward() then t.window = false end
end
