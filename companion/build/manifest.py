#!/usr/bin/env python3
"""The updater's file lists (companion/src/verify.lua makes and checks the same).

Lines: "<sha256 hex>  <path>\\n" for every file of a zip, the path from the zip's root or, with --top, from its one
top folder (a GitHub source zip's <repo>-<ref>/), sorted by path (bytes).

  manifest.py digest ZIP [--top]                  a pinned source's digest for update.lua: the lines' SHA-256
  manifest.py make ZIP --repo R --version V [--top] [-o FILE]
                                                  a release's goomsuite-manifest.txt (sign it: sign.sh)
"""
import argparse
import hashlib
import sys
import zipfile


def lines(path, top):
    out = []
    with zipfile.ZipFile(path) as z:
        names = [i.filename for i in z.infolist() if not i.is_dir()]
        prefix = ''
        if top:
            tops = {n.split('/', 1)[0] for n in names}
            if len(tops) != 1 or any('/' not in n for n in names):
                sys.exit('%s: not one top folder' % path)
            prefix = tops.pop() + '/'
        for n in names:
            rel = n[len(prefix):]
            if '\n' in rel or rel.startswith('/') or '..' in rel.split('/'):
                sys.exit('%s: odd path %r' % (path, n))
            out.append((rel.encode('utf-8'), hashlib.sha256(z.read(n)).hexdigest()))
    out.sort()
    return ''.join('%s  %s\n' % (h, rel.decode('utf-8')) for rel, h in out)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('cmd', choices=['digest', 'make'])
    ap.add_argument('zip')
    ap.add_argument('--top', action='store_true')
    ap.add_argument('--repo')
    ap.add_argument('--version')
    ap.add_argument('-o', '--out')
    a = ap.parse_args()
    body = lines(a.zip, a.top)
    if a.cmd == 'digest':
        print(hashlib.sha256(body.encode('utf-8')).hexdigest())
        return
    if not a.repo or not a.version:
        sys.exit('make: --repo and --version')
    text = '# goomsuite-manifest 1\n# repo %s\n# version %s\n' % (a.repo, a.version) + body
    if a.out:
        with open(a.out, 'w', encoding='utf-8', newline='\n') as f:
            f.write(text)
    else:
        sys.stdout.write(text)


if __name__ == '__main__':
    main()
