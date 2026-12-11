# Building the companion app (maintainers)

Players run `companion/app/GoomSuite.exe` as it is in the repository; nobody else needs this.

`build.sh` (bash, curl, sha256sum, python3 and Node.js; Linux or WSL) downloads LÖVE 11.5 and cimgui-love (pinned by
SHA-256) and writes into `companion/app/`: `GoomSuite.exe` (LÖVE fused with `../src`, Goomy as its icon; also as `GoomSwap.exe`, the old name), the
DLLs beside it and the two licences. The link's own files, `common/gcserial.lua` and `common/gclinkauth.lua`, go in
too, so the app and the game always speak the same. `version.txt` (the app's release, for its updater) is taken from
`common/gcinclude.lua`'s `gcinclude.Version`: bump that before building a release. Rebuild after changing `src/` or
those two, and commit what changed: the build is reproducible, so with them unchanged the exe comes out the same and the DLLs never change.

To run the app from source instead: put cimgui-love's `cimgui` folder and `cimgui.dll` in `companion/src/`, then
`love companion/src` (it loads the link's two files from `common/`).

**Releasing:** bump `gcinclude.Version` in `common/gcinclude.lua` and merge to main. `.github/workflows/release.yml`
builds the app, zips the release (`goomswap-<version>.zip`), tags it and publishes it with GitHub's notes; players'
apps offer it within 6 hours (or at their next start). Commit the rebuilt exe too, so the repository's matches (the
workflow warns when it doesn't).

**Moving LuAshitacast on:** test GoomSwap with Thorny's new tag, then set `pinned` in `companion/src/update.lua`
(`SOURCES`, key `lac`) to it and release. Players' apps put it in where theirs is older (never over a newer one).
