#!/usr/bin/env python3
"""Package the generic builder. This never imports a game folder or a game app."""
import argparse
import hashlib
import json
import plistlib
import shutil
import subprocess
import zipfile
from pathlib import Path
from check_content import ROOT, check, publication_files

# What the builder app does not carry: the project's tests and fuzz corpora, its developer documentation and contribution files. A build reads none of them (the setup, build and launcher scripts, the engine,
# the host and shader sources, the game profile and the licences are what it runs), and they were most of the app's size next to the other games' profiles.
NOT_IN_BUILDER_DIRS = {'tests', 'fuzz'}
NOT_IN_BUILDER_TOP = {'docs', '.github', 'AGENTS.md', 'CONTRIBUTING.md', 'pyproject.toml'}

def in_builder(rel):
    return not (set(rel.parts[:-1]) & NOT_IN_BUILDER_DIRS or rel.parts[0] in NOT_IN_BUILDER_TOP)

def run(*args):
    subprocess.run([str(x) for x in args], check=True)

def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--skip-execution-check', action='store_true', help='Cross-compile on an Intel CI host; still verify the bundle signature')
    ap.add_argument('--beta', type=int, metavar='N', help='A local test build: its version is <VERSION>-beta-<N> (the app name, the builder window title, the "Built with Bowshot" line of the games it builds); the VERSION file stays')
    args = ap.parse_args()
    paths = list(publication_files(ROOT))
    fixtures = json.loads((ROOT / 'tools/publish-fixtures.json').read_text())
    errors, report = check(ROOT, paths, fixtures)
    if errors:
        raise SystemExit(json.dumps(errors, indent=2))
    version = (ROOT / 'VERSION').read_text().strip()
    if args.beta: version += f'-beta-{args.beta}'
    dist = ROOT / 'dist' / version   # one folder a version (dist/0.1.3, dist/0.1.3-beta-2): earlier ones stay as they were
    dist.mkdir(parents=True, exist_ok=True)
    app = dist / f'Bowshot {version}.app'   # the name Finder shows, and the builder window's title (launcher/mac/main.swift)
    if app.exists():
        raise SystemExit(f'{app.relative_to(ROOT)} already exists. Keep the previous release and use a fresh output folder before packaging again.')
    contents = app / 'Contents'
    executable = contents / 'MacOS/Bowshot'
    resources = contents / 'Resources'
    engine = resources / 'engine'
    executable.parent.mkdir(parents=True)
    docs = resources / 'Documentation'
    docs.mkdir(parents=True)
    print('Copying checked source and compiler tools; no game inputs are accepted.', flush=True)
    for p in paths:
        if not in_builder(p.relative_to(ROOT)): continue   # the source ZIP below keeps them; the builder app carries only what a build runs
        target = engine / p.relative_to(ROOT)
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(p, target)
    if args.beta: (engine / 'VERSION').write_text(version + '\n')   # the engine copy the builder runs says the beta too: the games it builds show it
    for name in ('README.md', 'CREDITS.md', 'AUTHORS.md', 'LICENSE', 'THIRD_PARTY_NOTICES.md'):
        shutil.copy2(ROOT / name, docs / name)
    sound = ROOT / 'launcher/mac/BuildDone.mp3'   # played when a build finishes (the builder falls back to a system sound without it)
    if sound.exists():
        shutil.copy2(sound, resources / 'BuildDone.mp3')
    run('xcrun', 'swiftc', '-swift-version', '5', '-O', '-target', 'arm64-apple-macos15.0', '-framework', 'AppKit', '-framework', 'SwiftUI', '-framework', 'IOKit', *sorted((ROOT / 'launcher/mac').glob('*.swift')), ROOT / 'dm/mac/UpdateCheck.swift', ROOT / 'dm/mac/BowshotStyle.swift', '-o', executable)   # UpdateCheck.swift and BowshotStyle.swift (the controls) are shared with the game app's settings window   # main.swift (window, menus), Model.swift, Views.swift
    info = {
        'CFBundleName': f'Bowshot {version}', 'CFBundleDisplayName': f'Bowshot {version}',
        'CFBundleIdentifier': 'local.bowshot.builder', 'CFBundleExecutable': 'Bowshot',
        'CFBundlePackageType': 'APPL', 'CFBundleShortVersionString': version.split('-')[0],
        'CFBundleVersion': '1', 'BowshotVersion': version, 'LSMinimumSystemVersion': '15.0',
        'NSHighResolutionCapable': True,
        'NSDownloadsFolderUsageDescription': 'Build a private local game from the dump folder you choose.',
        'NSDocumentsFolderUsageDescription': 'Build a private local game from the dump folder you choose.'
    }
    icon_src = ROOT / 'launcher/mac/AppIcon.png'   # the Bowshot bow and arrow: an original icon, no game artwork
    if icon_src.exists():
        iconset = dist / 'AppIcon.iconset'
        shutil.rmtree(iconset, ignore_errors=True); iconset.mkdir()
        for size in (16, 32, 128, 256, 512):
            for scale in (1, 2):
                name = f'icon_{size}x{size}{"@2x" if scale == 2 else ""}.png'
                run('sips', '-z', size * scale, size * scale, icon_src, '--out', iconset / name)
        resources.mkdir(parents=True, exist_ok=True)
        run('iconutil', '-c', 'icns', iconset, '-o', resources / 'AppIcon.icns')
        shutil.rmtree(iconset)
        info['CFBundleIconFile'] = 'AppIcon'
    (contents / 'Info.plist').write_bytes(plistlib.dumps(info))
    (contents / 'PkgInfo').write_text('APPL????')
    run('codesign', '--force', '--sign', '-', app)
    run('codesign', '--verify', '--strict', app)
    if not args.skip_execution_check:
        run(executable, '--self-check')
    errors, bundled_report = check(engine, list(publication_files(engine)), fixtures)
    if errors:
        raise SystemExit('Bundled engine failed content check: ' + json.dumps(errors))
    archive = dist / f'Bowshot-{version}-macOS-arm64.zip'
    run('ditto', '-c', '-k', '--norsrc', '--noextattr', '--noacl', '--keepParent', app, archive)  # no __MACOSX/ metadata entries
    source_zip = dist / f'Bowshot-{version}-source.zip'
    with zipfile.ZipFile(source_zip, 'w', compression=zipfile.ZIP_DEFLATED, compresslevel=6) as z:
        for p in paths:
            z.write(p, 'Bowshot/' + p.relative_to(ROOT).as_posix())
    hashes = []
    for p in (archive, source_zip):
        digest = hashlib.file_digest(p.open('rb'), 'sha256').hexdigest()
        hashes.append(f'{digest}  {p.name}')
    (dist / 'SHA256SUMS.txt').write_text('\n'.join(hashes) + '\n')
    (dist / 'CONTENT-CHECK.json').write_text(json.dumps({'source': report, 'bundled_engine': bundled_report, 'upstream_revision': (ROOT / 'UPSTREAM-REVISION').read_text().strip(), 'game_assets_included': False}, indent=2) + '\n')
    print('Prepared game-free release files in ' + str(dist))

if __name__ == '__main__':
    main()
