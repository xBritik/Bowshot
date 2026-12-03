#!/usr/bin/env python3
"""Publish a release by hand, from the tagged commit, on an Apple silicon Mac (there is no CI for releases).

    git tag -a vX.Y.Z <merged commit> -m "Bowshot X.Y.Z" && git push origin vX.Y.Z
    python3 tools/publish_release.py            # checks, packages, then asks nothing: it publishes

It refuses to go on unless the checkout is clean and sits exactly on the tag, the tag equals VERSION and is on GitHub, the content check and the
tests pass, and the packaged files match their SHA256SUMS.txt. The release notes are the README's "What's new in X.Y.Z" section (links to the
repository turned into plain text) with a pointer to the changelog; the changelog's `## X.Y.Z ` section is the fallback. `--dry-run` stops before
`gh release create` and writes the notes to dist/X.Y.Z/RELEASE-NOTES.md. A published version is never rewritten (CONTRIBUTING.md)."""
import argparse, re, subprocess, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REPO = 'xBritik/Bowshot'

def run(*args, capture=False):
    r = subprocess.run([str(a) for a in args], cwd=ROOT, check=True, text=True, capture_output=capture)
    return r.stdout.strip() if capture else ''

def notes(version):
    readme = (ROOT / 'README.md').read_text()
    m = re.search(rf"^## What's new in {re.escape(version)}\n(.*?)(?=^Earlier highlights|^## )", readme, re.S | re.M)
    body = m.group(1).strip() if m else ''
    if not body:
        change = (ROOT / 'CHANGELOG.md').read_text()
        m = re.search(rf'^## {re.escape(version)} .*?\n(.*?)(?=^## )', change, re.S | re.M)
        body = m.group(1).strip() if m else 'See CHANGELOG.md.'
    body = re.sub(r'\[([^\]]+)\]\((?!http)[^)]*\)', r'\1', body)   # a relative link means nothing in a release page
    return (body + f'\n\n[Full changelog](https://github.com/{REPO}/blob/v{version}/CHANGELOG.md). The app is signed ad hoc: the first time you open it, '
            'macOS may ask you to allow it in Privacy & Security (the README explains the steps).\n')

def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--dry-run', action='store_true', help='check and package, write the notes, publish nothing')
    args = ap.parse_args()
    version = (ROOT / 'VERSION').read_text().strip()
    tag = f'v{version}'
    if run('git', 'status', '--porcelain', capture=True): sys.exit('the checkout is not clean: commit or stash first')
    try: on_tag = run('git', 'describe', '--tags', '--exact-match', capture=True)
    except subprocess.CalledProcessError: on_tag = ''
    if on_tag != tag: sys.exit(f'HEAD is not on {tag} (check out the tag: git checkout {tag})')
    if not run('git', 'ls-remote', '--tags', 'origin', tag, capture=True): sys.exit(f'{tag} is not on GitHub: git push origin {tag}')
    if run('gh', 'release', 'list', '--json', 'tagName', '--jq', f'.[]|select(.tagName=="{tag}")|.tagName', capture=True):
        sys.exit(f'{tag} is already published; a published version is never rewritten')
    run('python3', 'tools/check_content.py', '--staged')
    run('python3', '-m', 'unittest', 'discover', '-s', 'tests')
    dist = ROOT / 'dist' / version
    if dist.exists(): sys.exit(f'{dist} exists: remove it first (the packager needs a fresh folder)')
    run('python3', 'tools/package_builder.py')
    subprocess.run(['shasum', '-a', '256', '-c', 'SHA256SUMS.txt'], cwd=dist, check=True)
    files = [dist / f'Bowshot-{version}-macOS-arm64.zip', dist / f'Bowshot-{version}-source.zip', dist / 'SHA256SUMS.txt']
    text = notes(version)
    (dist / 'RELEASE-NOTES.md').write_text(text)
    if args.dry_run: print(f'dry run: {len(files)} files and notes ready in {dist}'); return
    run('gh', 'release', 'create', tag, '--verify-tag', '--latest', '--title', f'Bowshot {version}', '--notes-file', dist / 'RELEASE-NOTES.md', *files)
    print(run('gh', 'release', 'view', tag, '--json', 'url', '--jq', '.url', capture=True))

if __name__ == '__main__':
    main()
