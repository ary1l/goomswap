# Building the companion app (maintainers)

Players run `companion/GoomSwap Companion.exe` as it is in the repository; nobody else needs this.

`build.sh` (bash, curl, sha256sum, python3 and Node.js; Linux or WSL) downloads LÖVE 11.5 and cimgui-love (pinned by
SHA-256) and writes into `companion/`: `GoomSwap Companion.exe` (LÖVE fused with `../src`, Goomy as its icon), the
DLLs beside it and the two licences. Rebuild after changing `src/` and commit what changed: the build is
reproducible, so with `src/` unchanged the exe comes out the same and the DLLs never change.

To run the app from source instead: put cimgui-love's `cimgui` folder and `cimgui.dll` in `companion/src/`, then
`love companion/src`.
