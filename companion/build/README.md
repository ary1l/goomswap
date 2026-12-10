# Building the companion app (maintainers)

Players run `companion/app/GoomSwap.exe` as it is in the repository; nobody else needs this.

`build.sh` (bash, curl, sha256sum, python3 and Node.js; Linux or WSL) downloads LÖVE 11.5 and cimgui-love (pinned by
SHA-256) and writes into `companion/app/`: `GoomSwap.exe` (LÖVE fused with `../src`, Goomy as its icon), the
DLLs beside it and the two licences. The link's own files, `common/gcserial.lua` and `common/gclinkauth.lua`, go in
too, so the app and the game always speak the same. `version.txt` (the app's release, for its updater) is taken from
`common/gcinclude.lua`'s `gcinclude.Version`: bump that before building a release. Rebuild after changing `src/` or
those two, and commit what changed: the build is reproducible, so with them unchanged the exe comes out the same and the DLLs never change.

To run the app from source instead: put cimgui-love's `cimgui` folder and `cimgui.dll` in `companion/src/`, then
`love companion/src` (it loads the link's two files from `common/`).
