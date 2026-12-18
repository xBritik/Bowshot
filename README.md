<p align="center"><img src="launcher/mac/AppIcon.png" alt="Bowshot icon: a bow and arrow" width="160"></p>

<h1 align="center">Bowshot</h1>

<p align="center"><strong>Play The Legend of Zelda: Ocarina of Time (Switch 2) as a native Mac app,<br>built on your Mac from your own game file.</strong></p>

<p align="center">
  <a href="https://github.com/xBritik/Bowshot/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/xBritik/Bowshot?label=latest%20release"></a>
  <img alt="macOS 26.6+ on Apple silicon" src="https://img.shields.io/badge/macOS-26.6%2B%20Apple%20silicon-black?logo=apple">
  <img alt="graphics: Metal and MetalFX" src="https://img.shields.io/badge/graphics-Metal%20%2B%20MetalFX-blue">
  <img alt="license: MIT" src="https://img.shields.io/badge/license-MIT-yellow">
</p>

<p align="center">
  <a href="https://ko-fi.com/G8M72B0DPM"><img alt="Buy me a coffee on Ko-fi" src="https://img.shields.io/static/v1?label=BUY%20A%20COFFEE&amp;message=KO-FI&amp;color=F16B66&amp;labelColor=555555&amp;logo=ko-fi&amp;logoColor=white&amp;style=for-the-badge"></a>
</p>

<p align="center">
  <a href="https://github.com/xBritik/Bowshot/releases/latest">Download</a> &middot;
  <a href="#why-bowshot">Why Bowshot</a> &middot;
  <a href="#features">Features</a> &middot;
  <a href="#install">Install</a> &middot;
  <a href="#play">Play</a> &middot;
  <a href="#if-something-goes-wrong">Troubleshooting</a> &middot;
  <a href="#for-developers">Developers</a> &middot;
  <a href="#credits">Credits</a>
</p>

---

Bowshot turns your own copy of Ocarina of Time into a Mac app. It runs on Apple's Metal, with MetalFX upscaling, controller support and a settings window, and you build it once with a few clicks. **No game files are included**: you can only play the copy you build yourself.

**[Download the latest Bowshot](https://github.com/xBritik/Bowshot/releases/latest)** (currently 0.3.0) · [Changelog](CHANGELOG.md)

<br>

<p align="center">
  <img src="docs/images/builder.png" alt="The Bowshot builder: choose the folder with your game" height="420" align="middle">
  &nbsp;&nbsp;<img src="docs/images/chevron.svg" alt="then" height="160" align="middle">&nbsp;&nbsp;
  <img src="docs/images/launcher.png" alt="The game's settings window: Quality slider, language, display mode, controls" height="420" align="middle">
</p>
<p align="center"><em>The builder (left) turns your game file into an app. The game's settings window (right) opens before each play.</em></p>

## Why Bowshot

[nxnative](https://github.com/seedds/nxnative), the engine under Bowshot, has several good [community front ends](https://github.com/seedds/nxnative#community-front-ends), most of them libraries for many games. **Bowshot is made for one game, Ocarina of Time, on the Mac**, and everything in it is chosen for that game.

- **Nothing to organise.** No library, no game profile to pick: choose the folder with your game and click build.
- **Settings already worked out.** One Quality slider instead of a page of engine options, built from [published measurements](docs/perf-reports/) of Ocarina of Time on an M3 Pro.
- **One small app.** An 18 MB download. The builder installs its own tools, with no Homebrew and no commands to type. A `.nup` file needs no `prod.keys`.
- **Extras made for this game.** Button pictures that match your controller or your keys, remappable keyboard with mouse camera, and amiibo without a dump file or a daily limit.
- **An engine that stays put.** Each Bowshot release carries one fixed version of nxnative, so your game changes only when you update Bowshot and build again.

Your game is still compiled on your Mac, so you need Xcode 27.2 or later, about 60 GB of free space and time for a long first build.

**Choose something else** if you want other games, a game library, iPhone or iPad, or nxnative's newest fixes as soon as they land. See the [front ends list](https://github.com/seedds/nxnative#community-front-ends); [kid-with-sword-remake](https://github.com/cheemu21/kid-with-sword-remake) brings Ocarina of Time to the iPhone.

## Features

- **Easy install.** Four screens (Your Mac, Game, Build, Done) check your tools, build the game and open it. The first build takes about 1 h 15 on an M3 Pro; a rebuild takes about 17 minutes.
- **A picture that fits your Mac.** One **Quality** slider, from **Lightest** to **Best Picture**, sets the frame rate, memory mode, render scale, filtering and upscaling together. It has a stop for a Mac with 8 GB, and a Mac with less than 12 GB starts there.
- **Sharper at lower cost.** MetalFX upscaling sharpens edges and text, dynamic resolution works at 100 % render scale, and ⌘= and ⌘- change the render scale while you play.
- **Your controller.** Nintendo Switch, Xbox or PlayStation face buttons, with matching icons in the game. You can invert aiming and adjust the stick range.
- **Amiibo.** Pick a figure in the Amiibo menu and scan as usual; the daily limit on drops is lifted.
- **Cheats and mods.** Ocarina of Time cheats (rupees, bombs, arrows, hearts, no damage and more) in the Cheats menu, off until you turn them on. A mod manager imports a `romfs` folder or `.zip`.
- **Pause in background.** Turn it on and the game waits while you use another app.
- **Stays current.** The builder checks for a new release once a day and installs it for you; nothing about you is sent.
- **Light on disk.** The builder is about 60 MB, and each build frees what it no longer needs.

## What you need

- A Mac with an **Apple chip** (M1 or newer) running **macOS 26.6 or later**.
- **16 GB of memory or more** to play well. The game uses 13 to 16 GB while it runs. A Mac with 8 GB can build the game and plays it only with the settings under [Which settings to choose](#which-settings-to-choose), which were not tested on an 8 GB Mac.
- About **60 GB of free disk space**, a plugged-in Mac and an internet connection. Allow a few hours for the first build.
- **Your own copy of Ocarina of Time (Switch 2), update v131072**: one `.nup` file, or the `.nsp` files (game and update) with your own `prod.keys`. Bowshot provides neither.

## Install

1. **Download.** On the [latest release page](https://github.com/xBritik/Bowshot/releases/latest), get **`Bowshot-<version>-macOS-arm64.zip`**, not the files named *Source code*.
2. **Install.** Open the zip and drag **Bowshot** into **Applications**.
3. **Open it.** Apple has not signed the app, so your Mac blocks it once. Open **Bowshot**, close the pop-up, go to **System Settings → Privacy & Security** and click **Open Anyway**.
4. **Follow the screens.**
   - **Your Mac.** Bowshot checks Xcode 27.2 or later, the Metal Toolchain and the build tools. Click the button next to each missing item.
   - **Game.** Put your game file in a folder of its own, outside Desktop, Documents and iCloud Drive, choose it, then click **Build My Local Game**.
   - **Build.** Wait. The Mac stays awake, and **Stop Build…** (⌘.) keeps the finished steps. If a build fails, **Copy Report** and **Report on GitHub…** prepare an issue for you.
   - **Done.** Click **Open Game**.

## Play

1. Open **Ocarina of Time** (in Applications). The first time, click **Open Anyway** again in **System Settings → Privacy & Security**.
2. Allow access to a folder if your Mac asks. Saves need it.
3. Click **Play** in the settings window, and use the keyboard or a controller.
4. Press **⌘Q** to quit. **Save in the game first.**

| Keys | What it does |
|---|---|
| **⌘ =** / **⌘ −** | Sharper picture / lighter picture |
| **⌥ ⌘ P** | Show or hide the Performance HUD |
| **⌥ ⌘ I** | Show the memory the game uses |

For smooth play, use a window, keep it visible, close other apps and stay plugged in. Short stutters in a new area are normal; if it stutters often, lower the **Render scale**.

## Which settings to choose

**The Quality slider does it for you.** The stops are built from measurements on an Apple M3 Pro with 18 GB, so they have not been measured on a smaller Mac. If you prefer to choose:

| You want | Choose |
|---|---|
| The best picture (16 GB or more, nothing else open) | Frame rate 60, Render scale Native, Upscaling MetalFX, Texture filtering 16x |
| The best balance | Render scale 720p, Upscaling MetalFX, Texture filtering 16x |
| The smoothest, lightest on memory | The balance above, plus Texture Memory Saver |
| A Mac with 8 GB | Low-memory mode (Performance), Render scale Potato, Texture Memory Saver, Texture filtering 16x, Upscaling MetalFX |

Leave Frame buffering, Encode thread and Game's upscaler off, and keep Metal 4 pipelines on. Whether the game plays well on 8 GB is not known; 16 GB is the lowest expected to. Every measurement is in [the reports](docs/perf-reports/) and in [Settings](docs/settings.md).

## If something goes wrong

| Problem | What to do |
|---|---|
| "The app cannot be opened" | Open **System Settings → Privacy & Security** and click **Open Anyway** next to the app. |
| **Build My Local Game** stays grey | Read the line under the folder: wrong folder, missing game file, or a folder in iCloud or a Git project. |
| A red line about a missing tool, **Xcode 27.2** or the **Metal Toolchain** | Go back to **Your Mac** and use the buttons there. |
| `The supported Ocarina of Time v131072 RomFS image was not found` | Your folder lacks **update v131072**. |
| The build stops | The red line says why, and the full log is `Bowshot-build/build.log` in your game folder. Click **Try Again** to resume. |
| Black game window | Keep the window visible, not in full screen. Quit with ⌘Q and reopen. |

Still stuck? [Open an issue](https://github.com/xBritik/Bowshot/issues) with your Mac model, macOS version and the error. The game's log is `~/Library/Logs/nxnative/0400486024DEC000.log`.

**Never share, upload or publish** `Ocarina of Time.app`, the `Bowshot-build` folder, your game file or your saves, in an issue or anywhere else. They hold game material. Bowshot itself holds none.

To free disk space, delete `Bowshot-build/build`; the next build then starts from zero.

The builder keeps the build caches so that rebuilds are fast. Its last screen shows what they take (about 29 GB for Ocarina of Time; the game does not read them) and **Delete Caches…** removes them. From a terminal, the same is `BOWSHOT_FREE_CACHES=1 bash scripts/bowshot_build.sh --build <game folder>`. Deleting removes `build/shader/cache`, `build/pso/mac-work` and `build/run/pso_archive` once the app is built, and the next build compiles the shaders and the pipelines again (about 1 h 30 instead of 20 minutes).

---

# For developers

### Build Bowshot from source

This makes the **game-free builder**, not a game. It needs Python 3.14, which `uv` installs, and the build tools (the builder's first screen installs them).

```sh
git clone https://github.com/xBritik/Bowshot.git
cd Bowshot
uv run --no-project --python 3.14 tools/check_content.py
uv run --no-project --python 3.14 -m unittest discover -s tests -v
uv run --no-project --python 3.14 tools/package_builder.py
```

`dist/<version>/` holds the builder app and ZIP, `SHA256SUMS.txt` and `CONTENT-CHECK.json`. Publish only the builder ZIP and `SHA256SUMS.txt` as release assets; GitHub adds the source archives itself. `--beta N` makes a local test build. Run `python3 tools/check_content.py --staged` before staging changes: game files, saves, keys and anything generated from them never belong in the repository.

To see the settings window without a game, run `scripts/preview_launcher.py`; for a build without the builder window, run `bash scripts/bowshot_build.sh --build <game folder>`. The internals are in [docs/development.md](docs/development.md).

### Known limitations

- Bowshot is a builder, not a prebuilt copy of the game.
- Performance and visual issues can come from the underlying engine. There is no guarantee of 60 FPS or glitch-free lighting.
- The game's memory limit is your Mac's memory minus 2 GB (minus 1 GB on a 16 GB Mac). On a 16 GB Mac the game can still close itself when an area loads. Bowshot refuses to build on a Mac with less than 8 GB.
- Apple silicon Macs only.

## Credits

The original developers deserve the credit for the runtime, graphics and game support.

| People / project | Contribution |
|---|---|
| [seedds / nxnative](https://github.com/seedds/nxnative) | Base project, host and runtime, Metal integration, rewriter and continuing fixes. Original MIT copyright retained. |
| [Motion_Viz / GreenKid-MV](https://github.com/adi0900/GreenKid-MV) | The project Bowshot is forked from: the local-builder launcher, content checks and packaging, resolution presets, game-file overlays, the GPU-hang watchdog and the dispatch and texel-fetch clamps. |
| [cheemu21 / kid-with-sword-remake](https://github.com/cheemu21/kid-with-sword-remake) | The fork GreenKid-MV 0.1.0 was built on: Ocarina-specific integration, presets and upscaling work. |
| Xipzer, Pedro Nascimento | Performance and graphics-scale work credited in the imported history. |
| [All recorded upstream contributors](AUTHORS.md) | The complete author list from the pinned source snapshot. |
| [jhaizhou-ops / d2r-mobile](https://github.com/jhaizhou-ops/d2r-mobile) | The native-execution foundation acknowledged by nxnative. |
| Ryujinx, LibHac, SPIRV-Cross, Atmosphère, MacNativeGames and the other dependency authors | Translation, extraction, system references and supporting libraries. See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). |

Bowshot, like GreenKid-MV before it, adds the distribution boundary, local-builder launcher and packaging checks. It does not claim authorship of the imported engine fixes. The README layout was inspired by [NX2navi](https://github.com/tangerineturtle1/NX2navi); none of that project's code, artwork or restricted additions were imported.

## Licence

The imported engine retains its [MIT licence](LICENSE). Third-party components retain their own terms and notices.

No software licence grants rights to Nintendo's game content. Removing game data from a release is a technical distribution boundary, not legal clearance. Bowshot is an independent project and is not affiliated with or endorsed by Nintendo. Game and platform names belong to their respective owners.
