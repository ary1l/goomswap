# Building the companion zip (maintainers)

Players download `companion/GoomSwap-Companion-win64.zip` from the repository; nobody else needs this.

`build.sh` (bash, curl, sha256sum, python3 and Node.js; Linux or WSL) downloads LÖVE 11.5 and cimgui-love (pinned by
SHA-256), makes `GoomSwap Companion.exe` (LÖVE fused with the app, Goomy as its icon), and zips it with the DLLs,
licences and `../README.txt` into `companion/GoomSwap-Companion-win64.zip`. Rebuild and commit it when the app
(`companion\*.lua`, `shim\`) changes. GoomSwap's own files are not in it: players update `common\` from the
repository as usual.

To run the app from source instead: put cimgui-love's `cimgui` folder and `cimgui.dll` in `companion\`, then
`love companion`.
