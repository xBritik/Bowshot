#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Frees the caches a finished build kept only to make the next build faster (bowshot_build.sh runs it at the end when BOWSHOT_FREE_CACHES=1).

The game app does not read them: it holds its own copy of the shader libraries, and clones of the game files and of the pipeline archive, which the folders below
only held first. What goes, under <build folder> (Bowshot-build/build):
  shader/cache      the Mac shader libraries the build made and the Metal compile cache (cas-<chain>.db): the next build compiles every shader again
  pso/mac-work      the pipeline archive compiler's work files: the next build makes the pipeline archive again
  run/pso_archive   the pipeline prebuild of the Mac run command (a development command; the app carries its own archive)
What stays: the extracted game (extract/: the next build starts from it instead of extracting again, and the app's game files are a clone of it, so removing it frees no space
while the app exists), the shader package (shader/pkg), the pipeline archive the app was packed from (pso/mac, pso/mac-prewarm) and the app.
Usage: free_build_caches.py <build folder> [--dry-run]; prints "freed <bytes> <names>" (the folders it removed, comma-separated)"""
import os
import shutil
import sys
from pathlib import Path

CACHES = ('shader/cache', 'pso/mac-work', 'run/pso_archive')


def disk_bytes(p):   # what removing the folder frees: its blocks, a hard link counted once and only when every link to the file is inside the folder (a file also linked from outside stays)
    inside, blocks, links = {}, {}, {}
    for root, dirs, files in os.walk(p):
        for n in dirs + files:
            try: st = os.lstat(os.path.join(root, n))
            except OSError: continue
            key = (st.st_dev, st.st_ino)
            inside[key] = inside.get(key, 0) + 1; blocks[key] = st.st_blocks * 512; links[key] = st.st_nlink
    return sum(blocks[k] for k in blocks if inside[k] >= links[k])


def free(work, dry_run=False):
    """Removes the caches under work; returns (names removed, bytes they took). A folder that cannot be removed stays and is reported on stderr"""
    work, names, total = Path(work), [], 0
    for rel in CACHES:
        p = work / rel
        if p.is_symlink() or not p.is_dir(): continue   # never follow a link out of the build folder
        n = disk_bytes(p)
        if not dry_run:
            try: shutil.rmtree(p)
            except OSError as e:
                print(f'[RED] could not remove {p}: {e}', file=sys.stderr); continue
        names.append(rel); total += n
    return names, total


def main(argv):
    args = [a for a in argv if not a.startswith('--')]
    if len(args) != 1 or not Path(args[0]).is_dir():
        print('usage: free_build_caches.py <build folder> [--dry-run]', file=sys.stderr); return 2
    if not (Path(args[0]) / 'extract').is_dir():   # not a build folder: nothing is removed
        print('freed 0'); return 0
    names, total = free(args[0], '--dry-run' in argv)
    print(f'freed {total} {",".join(names)}')
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
