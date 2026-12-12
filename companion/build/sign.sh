#!/usr/bin/env bash
# GoomSuite's release signing, by the owner, on their own PC, with a key kept off GitHub (never in a repository or an
# Actions secret: whoever has it can sign an update every player's app puts in). Git Bash on Windows (Git for Windows
# brings openssl and curl), or any bash with openssl and curl.
#
#   sign.sh keygen [key.pem]            once: makes the key (asks for a passphrase) and prints its public key, the
#                                       128 hex digits for U.SIGN_KEY in companion/src/update.lua
#   sign.sh pubkey [key.pem]            prints that public key again
#   sign.sh release goomswap|goomui VERSION [key.pem]
#                                       each public release, once GitHub has made it: fetches its
#                                       goomsuite-manifest.txt, shows it, signs it as goomsuite-manifest.sig, checks
#                                       the signature, and uploads it to the release (gh) or says where to attach it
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
release)
    project=${2:-}; version=${3:-}; key=${4:-$key}
    case "$project" in goomswap|goomui) ;; *) die "sign.sh release goomswap|goomui VERSION [key.pem]" ;; esac
    [[ "$version" =~ ^[A-Za-z0-9._-]+$ ]] || die "the version: letters, digits, . _ - only"
    [ -r "$key" ] || die "no key at $key"
    command -v curl >/dev/null || die "curl is not here"
    dir=$(mktemp -d)
    trap 'rm -rf "$dir"' EXIT
    url="https://github.com/ary1l/$project/releases/download/$version/goomsuite-manifest.txt"
    curl -fsSL -o "$dir/goomsuite-manifest.txt" "$url" || die "no goomsuite-manifest.txt on $project's release $version yet"
    m="$dir/goomsuite-manifest.txt"
    head -3 "$m"
    [ "$(sed -n 1p "$m")" = "# goomsuite-manifest 1" ] || die "not a GoomSuite manifest"
    [ "$(sed -n 2p "$m")" = "# repo ary1l/$project" ] || die "the manifest is for another project"
    [ "$(sed -n 3p "$m")" = "# version $version" ] || die "the manifest is for another version"
    echo "$(grep -vc '^#' "$m") files."
    read -r -p "Tested in game, and sign $project $version? [y/N] " yes
    [ "$yes" = y ] || [ "$yes" = Y ] || die "Not signed."
    ask_pass
    openssl dgst -sha256 -sign "$key" -passin env:GS_PASS -out "$dir/goomsuite-manifest.sig" "$m"
    openssl pkey -in "$key" -passin env:GS_PASS -pubout -out "$dir/pub.pem"
    openssl dgst -sha256 -verify "$dir/pub.pem" -signature "$dir/goomsuite-manifest.sig" "$m" >/dev/null \
        || die "the signature did not check: not uploaded"
    cp "$dir/goomsuite-manifest.sig" ./goomsuite-manifest.sig
    if command -v gh >/dev/null && gh release upload "$version" goomsuite-manifest.sig -R "ary1l/$project" --clobber; then
        echo "Signed and uploaded: players' apps offer $project $version now."
    else
        echo "Signed: ./goomsuite-manifest.sig. Attach it to the release: https://github.com/ary1l/$project/releases/tag/$version"
        echo "(Edit, drop the file in, Update release.) Players' apps offer it once it is there."
    fi
    ;;
*)
    sed -n '2,15p' "$0"
    exit 1
    ;;
esac
