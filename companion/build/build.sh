#!/bin/bash
# Builds companion/GoomSwap-Companion-win64.zip (the download, kept in the repository): LÖVE 11.5 (64-bit) fused
# with the app (an exe with Goomy as its icon), its DLLs and cimgui-love's, the licences and README.txt. GoomSwap's
# own files are not in it: players get common\ from the repository, so the zip only changes when the app does.
# Needs bash, curl, sha256sum, python3 and Node.js (Linux or WSL). Downloads are pinned by SHA-256.
set -euo pipefail
B="$(cd "$(dirname "$0")" && pwd)"
C="$(dirname "$B")"
D="$B/downloads"
W="$B/work"
O="$B/out"
APP="GoomSwap Companion"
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
rm -rf "$W" "$O"
mkdir -p "$W/game/shim" "$O/$APP"
fetch "$LOVE_URL" "$LOVE_SHA" "$D/love-win64.zip"
fetch "$CIMGUI_URL" "$CIMGUI_SHA" "$D/cimgui-love-win64.zip"
[ -d "$B/node_modules" ] || (cd "$B" && npm ci --silent)

# the app (game.love): companion's files and cimgui-love's Lua side
cp "$C"/main.lua "$C"/conf.lua "$C"/link.lua "$C"/serial.lua "$C"/goomy.png "$W/game/"
cp "$C"/shim/*.lua "$W/game/shim/"
python3 -I - "$D/cimgui-love-win64.zip" "$W" "$O/$APP" "$D/love-win64.zip" <<'EOF'
import os, sys, zipfile
cimgui, work, out, love = sys.argv[1:5]
z = zipfile.ZipFile(cimgui)
for n in z.namelist():
    if n.startswith('cimgui/') and not n.endswith('/') and not n.endswith('.txt'):
        p = os.path.join(work, 'game', n)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        open(p, 'wb').write(z.read(n))
open(os.path.join(out, 'cimgui.dll'), 'wb').write(z.read('cimgui.dll'))
open(os.path.join(out, 'cimgui-love-LICENSE.md'), 'wb').write(z.read('LICENSE.md'))
g = zipfile.ZipFile(os.path.join(work, 'game.love'), 'w', zipfile.ZIP_DEFLATED)
for root, dirs, files in os.walk(os.path.join(work, 'game')):
    dirs.sort()
    for f in sorted(files):
        p = os.path.join(root, f)
        g.write(p, os.path.relpath(p, os.path.join(work, 'game')))
g.close()
# LÖVE's DLLs and licence (not its exes, icons or notes)
z = zipfile.ZipFile(love)
for n in z.namelist():
    name = n.split('/', 1)[1] if '/' in n else n
    if not name or n.endswith('/'):
        continue
    if name == 'love.exe':
        open(os.path.join(work, 'love.exe'), 'wb').write(z.read(n))
    elif name not in ('lovec.exe', 'love.ico', 'game.ico', 'changes.txt', 'readme.txt'):
        open(os.path.join(out, name), 'wb').write(z.read(n))
EOF

# the exe: Goomy as its icon, then the app inside it (a fused LÖVE game)
node "$B/seticon.mjs" "$W/love.exe" "$B/goomy.ico" "$W/love-goomy.exe" >/dev/null
cat "$W/love-goomy.exe" "$W/game.love" > "$O/$APP/$APP.exe"
cp "$C/README.txt" "$O/$APP/"

python3 -I - "$O" "$APP" <<'EOF'
import os, sys, zipfile
out, app = sys.argv[1:3]
z = zipfile.ZipFile(os.path.join(out, 'GoomSwap-Companion-win64.zip'), 'w', zipfile.ZIP_DEFLATED)
for root, dirs, files in os.walk(os.path.join(out, app)):
    dirs.sort()
    for f in sorted(files):
        p = os.path.join(root, f)
        z.write(p, os.path.relpath(p, out))
z.close()
EOF
rm -rf "$W"
cp "$O/GoomSwap-Companion-win64.zip" "$C/GoomSwap-Companion-win64.zip"
echo "Built $C/GoomSwap-Companion-win64.zip (commit it)"
