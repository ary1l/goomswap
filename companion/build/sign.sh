#!/usr/bin/env bash
# GoomSuite's release signing, by the owner, on their own PC, with a key kept off GitHub (never in a repository or an
# Actions secret: whoever has it can sign an update every player's app puts in). Git Bash on Windows (Git for Windows
# brings openssl and curl), or any bash with openssl and curl.
#
#   sign.sh keygen [key.pem]            once: makes the key (asks for a passphrase) and prints its public key, the
#                                       128 hex digits for U.SIGN_KEY in companion/src/update.lua
#   sign.sh pubkey [key.pem]            prints that public key again
#   sign.sh release-all VERSION [GOOMUI_VERSION] [key.pem]
#                                       release day: GoomSwap's and goomui's releases of that version (goomui's
#                                       own when it differs) signed in one go, one passphrase. Each signature goes in
#                                       ./sig-<project>-<version>/goomsuite-manifest.sig (meebsuite- once releases
#                                       name it so), to attach to its release
#   sign.sh release goomswap|goomui VERSION [key.pem]
#                                       one release: the same for that one
# Both fetch each release's goomsuite-manifest.txt from GitHub (no login), show it, ask, sign it, check the signature.
# Nothing is uploaded: attaching the .sig on the release's page is the last step (no GitHub token on this PC).
# key.pem: the argument, else $GOOMSUITE_KEY, else goomsuite-signing.pem here.
set -euo pipefail

die() { echo "$*" >&2; exit 1; }
command -v openssl >/dev/null || die "openssl is not here (Git Bash has it)"
key=${GOOMSUITE_KEY:-goomsuite-signing.pem}

ask_pass() {
    read -r -s -p "Key passphrase: " GS_PASS; echo
    export GS_PASS
}
pubhex() { openssl pkey -in "$key" -passin env:GS_PASS -pubout -outform DER | tail -c 64 | od -An -tx1 | tr -d ' \n'; echo; }

case "${1:-}" in
keygen)
    key=${2:-$key}
    [ -e "$key" ] && die "$key is there already: not made again"
    openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -aes-256-cbc -out "$key"
    echo "Key: $key (keep it off GitHub; a copy on a second USB stick)."
    ask_pass
    echo "Public key, for U.SIGN_KEY:"
    pubhex
    ;;
pubkey)
    key=${2:-$key}
    ask_pass
    pubhex
    ;;
release|release-all)
    if [ "$1" = release ]; then
        p=${2:-}; v=${3:-}; key=${4:-$key}
        case "$p" in goomswap|goomui) ;; *) die "sign.sh release goomswap|goomui VERSION [key.pem]" ;; esac
        jobs=("$p $v")
    else
        v=${2:-}; vu=${3:-$v}; key=${4:-$key}
        [ -n "$v" ] || die "sign.sh release-all VERSION [GOOMUI_VERSION] [key.pem]"
        jobs=("goomswap $v" "goomui $vu")
    fi
    [ -r "$key" ] || die "no key at $key"
    command -v curl >/dev/null || die "curl is not here"
    dir=$(mktemp -d)
    trap 'rm -rf "$dir"' EXIT
    # every manifest fetched and checked before anything is signed
    for j in "${jobs[@]}"; do
        set -- $j
        [[ "$2" =~ ^[A-Za-z0-9._-]+$ ]] || die "the version: letters, digits, . _ - only"
        m="$dir/$1.txt"
        # (the public repo under its goom name or its MeebSuite name: GitHub redirects the old one after a rename)
        case "$1" in goomswap) new=meebswap ;; goomui) new=meebui ;; esac
        # the list under MeebSuite's name or the old one, in the public repo under either name
        got=
        for r in "$new" "$1"; do
            for n in meebsuite goomsuite; do
                if [ -z "$got" ] && curl -fsSL -o "$m" "https://github.com/ary1l/$r/releases/download/$2/$n-manifest.txt" 2>/dev/null; then
                    got=$n; echo "$n" > "$dir/$1.name"
                fi
            done
        done
        [ -n "$got" ] || die "$1 $2: no goomsuite-manifest.txt (or meebsuite-manifest.txt) on its release yet (not published, or still being made): nothing signed"
        [ "$(sed -n 1p "$m")" = "# $got-manifest 1" ] || die "$1 $2: not a MeebSuite manifest: nothing signed"
        r2=$(sed -n 2p "$m"); r2=${r2,,}   # (GitHub's spelling: ary1l/meebSwap, ary1l/MeebUI)
        [ "$r2" = "# repo ary1l/$1" ] || [ "$r2" = "# repo ary1l/$new" ] || die "$1 $2: the manifest is for another project: nothing signed"
        [ "$(sed -n 3p "$m")" = "# version $2" ] || die "$1 $2: the manifest is for another version: nothing signed"
        echo "$1 $2: $(grep -vc '^#' "$m") files."
    done
    read -r -p "Tested in game, and sign these? [y/N] " yes
    [ "$yes" = y ] || [ "$yes" = Y ] || die "Not signed."
    ask_pass
    openssl pkey -in "$key" -passin env:GS_PASS -pubout -out "$dir/pub.pem" || die "the key did not open (passphrase?)"
    for j in "${jobs[@]}"; do
        set -- $j
        m="$dir/$1.txt"
        out="sig-$1-$2"
        mkdir -p "$out"
        n=$(cat "$dir/$1.name")   # the .sig is named as the list it signs
        openssl dgst -sha256 -sign "$key" -passin env:GS_PASS -out "$out/$n-manifest.sig" "$m"
        openssl dgst -sha256 -verify "$dir/pub.pem" -signature "$out/$n-manifest.sig" "$m" >/dev/null \
            || die "$1 $2: the signature did not check"
        echo "Signed $1 $2: $PWD/$out/$n-manifest.sig"
        echo "  attach it at https://github.com/$(sed -n 's/^# repo //p' "$m")/releases/edit/$2 (drop the file in, Update release)"
    done
    unset GS_PASS
    echo "Players' apps offer each release once its .sig is attached."
    ;;
*)
    sed -n '2,20p' "$0"
    exit 1
    ;;
esac
