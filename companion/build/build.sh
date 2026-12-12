#!/bin/bash
# Builds the companion app into companion/app/: "GoomSuite.exe" (LÖVE 11.5, 64-bit, fused with the app in
# companion/src/, Goomy as its icon) and the DLLs and licences it runs with, beside it. The build is reproducible:
# with src/ unchanged the exe comes out the same, so commit whatever git shows changed. (app/README.md is not
# built: it says what each file there is.)
# Needs bash, curl, sha256sum, python3 and Node.js (Linux or WSL). Downloads are pinned by SHA-256.
set -euo pipefail
B="$(cd "$(dirname "$0")" && pwd)"
C="$(dirname "$B")"
D="$B/downloads"
W="$B/work"
APP="GoomSuite"
OLD="GoomSwap" # the name before: the same build again, for apps that update from before the rename (src/exe.lua)
LOVE_URL=https://github.com/love2d/love/releases/download/11.5/love-11.5-win64.zip
LOVE_SHA=ba6e56be2685e53c817749c4a5007f51137136fe5a3ab64920508babc2e74369
CIMGUI_URL=https://codeberg.org/apicici/cimgui-love/releases/download/1.92-0-1/cimgui-love-windows-x64-1.92.0-1.zip
CIMGUI_SHA=1e64bb291965b89fbc966bfcaef5fe8e8c037c6de7b665570a6ecdcfef7298cc

fetch() { # url sha256 file: downloaded once, checked every time
    if ! { [ -f "$3" ] && echo "$2  $3" | sha256sum -c --status; }; then
        curl -fsSL -o "$3" "$1"
        echo "$2  $3" | sha256sum -c --status || { echo "Checksum mismatch: $1" >&2; exit 1; }
    fi
}
mkdir -p "$D"
rm -rf "$W"
mkdir -p "$W/game/shim" "$W/app"
fetch "$LOVE_URL" "$LOVE_SHA" "$D/love-win64.zip"
fetch "$CIMGUI_URL" "$CIMGUI_SHA" "$D/cimgui-love-win64.zip"
[ -d "$B/node_modules" ] || (cd "$B" && npm ci --silent)

# the app (game.love): src/ and cimgui-love's Lua side; LÖVE's DLLs and licence and cimgui-love's beside the exe
cp "$C"/src/main.lua "$C"/src/conf.lua "$C"/src/exe.lua "$C"/src/link.lua "$C"/src/hotbars.lua "$C"/src/hbshare.lua "$C"/src/update.lua "$C"/src/setup.lua "$C"/src/goomy.png "$C"/src/goomy_wave.png "$C"/src/bg_meadow.jpg "$C"/src/bg_apple.jpg "$C"/src/bg_meeble.jpg "$C"/src/bg_grape.jpg "$C"/src/bg_forest.jpg "$C"/src/bg_rain.jpg "$W/game/"
# the mascots (Home): from common\, as the game has them
for f in goomy_art.png goomy_shiny.png meeble.png meeble_sit.png daifuku.png daifuku_body.png; do cp "$(dirname "$C")/common/$f" "$W/game/"; done
# the release this app is (the updater compares it with GitHub's newest): common\gcinclude.lua's gcinclude.Version
sed -n "s/^gcinclude\.Version = '\([^']*\)'.*/\1/p" "$(dirname "$C")"/common/gcinclude.lua > "$W/game/version.txt"
[ -s "$W/game/version.txt" ] || { echo "No gcinclude.Version in common/gcinclude.lua" >&2; exit 1; }
# the link's two files are the game's own, so both ends always speak the same
cp "$(dirname "$C")"/common/gcserial.lua "$(dirname "$C")"/common/gclinkauth.lua "$W/game/"
cp "$C"/src/shim/*.lua "$W/game/shim/"
python3 -I - "$D/cimgui-love-win64.zip" "$W" "$D/love-win64.zip" <<'EOF'
import os, sys, zipfile
cimgui, work, love = sys.argv[1:4]
app = os.path.join(work, 'app')
z = zipfile.ZipFile(cimgui)
for n in z.namelist():
    if n.startswith('cimgui/') and not n.endswith('/') and not n.endswith('.txt'):
        p = os.path.join(work, 'game', n)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        open(p, 'wb').write(z.read(n))
open(os.path.join(app, 'cimgui.dll'), 'wb').write(z.read('cimgui.dll'))
open(os.path.join(app, 'cimgui-love-LICENSE.md'), 'wb').write(z.read('LICENSE.md'))
# game.love with fixed dates and order: the same sources make the same exe
g = zipfile.ZipFile(os.path.join(work, 'game.love'), 'w', zipfile.ZIP_DEFLATED)
base = os.path.join(work, 'game')
for root, dirs, files in os.walk(base):
    dirs.sort()
    for f in sorted(files):
        p = os.path.join(root, f)
        info = zipfile.ZipInfo(os.path.relpath(p, base).replace(os.sep, '/'), date_time=(2026, 1, 1, 0, 0, 0))
        info.compress_type, info.external_attr = zipfile.ZIP_DEFLATED, 0o644 << 16
        g.writestr(info, open(p, 'rb').read())
g.close()
z = zipfile.ZipFile(love)
for n in z.namelist():
    name = n.split('/', 1)[1] if '/' in n else n
    if not name or n.endswith('/'):
        continue
    if name == 'love.exe':
        open(os.path.join(work, 'love.exe'), 'wb').write(z.read(n))
    elif name == 'license.txt':
        open(os.path.join(app, 'LOVE-license.txt'), 'wb').write(z.read(n))
    elif name.endswith('.dll'):
        open(os.path.join(app, name), 'wb').write(z.read(n))
EOF

# the exe: Goomy as its icon, then the app inside it (a fused LÖVE game); all of it into companion/app/
node "$B/seticon.mjs" "$W/love.exe" "$B/goomy.ico" "$W/love-goomy.exe" >/dev/null
cat "$W/love-goomy.exe" "$W/game.love" > "$W/app/$APP.exe"
cp "$W/app/$APP.exe" "$W/app/$OLD.exe"
mkdir -p "$C/app"
cp "$W/app/"* "$C/app/"
rm -rf "$W"
echo "Built $C/app/$APP.exe and its copy $OLD.exe (with its DLLs beside them)"
