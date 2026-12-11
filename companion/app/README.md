# GoomSwap companion app: the files

Run `GoomSuite.exe`; keep the other files beside it ([how to use it](../README.md)). Windows looks for an exe's DLLs
next to it, and each one here is needed at start.

| File | What it is | From |
|---|---|---|
| `GoomSuite.exe` | LÖVE 11.5's `love.exe`, with Goomy as its icon and the app (`../src`) inside it | built by [`../build/build.sh`](../build/build.sh) (reproducible) |
| `GoomSwap.exe` | the same build under the app's old name: it starts `GoomSuite.exe` (apps from before the rename update to it, old shortcuts point at it) | built by [`../build/build.sh`](../build/build.sh) |
| `love.dll` | the LÖVE game framework | [LÖVE 11.5](https://github.com/love2d/love/releases/tag/11.5), win64, unchanged |
| `lua51.dll` | LuaJIT, the Lua the app runs on | LÖVE 11.5, unchanged |
| `SDL2.dll` | window, keyboard and mouse | LÖVE 11.5, unchanged |
| `OpenAL32.dll`, `mpg123.dll` | sound libraries LÖVE is built with: Windows won't start it without them (the app itself plays no sound) | LÖVE 11.5, unchanged |
| `msvcp120.dll`, `msvcr120.dll` | Microsoft Visual C++ 2013 runtime | LÖVE 11.5, unchanged |
| `cimgui.dll` | Dear ImGui, which draws the editor | [cimgui-love 1.92.0-1](https://codeberg.org/apicici/cimgui-love/releases), Windows x64, unchanged |
| `LOVE-license.txt`, `cimgui-love-LICENSE.md` | their licences (zlib, MIT) | the same downloads |

`build.sh` downloads both releases and checks them against fixed SHA-256 fingerprints before using them.
