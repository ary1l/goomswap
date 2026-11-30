# Building the companion zip (maintainers)

Users download the zip from the repository's releases; nobody else needs this.

`build.sh` (bash, curl, sha256sum, python3 and Node.js; Linux or WSL) downloads LÖVE 11.5 and cimgui-love (pinned by
SHA-256), makes `GoomSwap Companion.exe` (LÖVE fused with the app, Goomy as its icon), and zips it with the DLLs,
licences, `../README.txt` and the repository's `common\` into `out/GoomSwap-Companion-win64.zip`.

To run the app from source instead: put cimgui-love's `cimgui` folder and `cimgui.dll` in `companion\`, then
`love companion`.
