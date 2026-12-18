# Changelog

## 0.3.1 (18 Dec 2026)

A fix for a build that stopped with Xcode 27.3. If your game already builds, you do not need to build it again.

- **Xcode 27.3 no longer stops the build.** A Metal compiler newer than the tested one (Xcode 27.2) now builds, with a note in the log, as nxnative does. It was not tested with these shaders: if the picture looks wrong, build with Xcode 27.2.
- **Releases no longer attach a separate source ZIP.** GitHub already offers the tag's source on every release. The packager writes `SHA256SUMS.txt` for the builder ZIP only.

## 0.3.0 (14 Dec 2026)

New settings and builder windows, more controller options, a pause in the background, cheats for every player and engine fixes from nxnative.

Build your game again to get these changes. The shaders are translated again, so this rebuild takes much longer than usual.

### In the game

- **Settings window with a sidebar.** One page per subject (Game, Controls, Microphone, Saves, and the rest under **Advanced**). A badge counts the settings on a page that differ from their tested values, **Reset All** has an **Undo**, and the window reopens on the page you left.
- **Cheats for every player.** The build adds the Ocarina of Time cheats to the Cheats menu: rupees, bombs, arrows, Bombchus, Deku Nuts, Sticks and Seeds, No Damage and Refill Hearts. All are off until you turn them on, and a cheats file you already have is left alone. No Damage has not been tried against an enemy.
- **Pause in background.** A new switch, off by default, stops the game while another app is in front, or while its window is minimized or hidden. The game resumes where it was. It starts after the first 120 frames and keeps the game's memory.
- **Invert aiming.** Two switches, horizontal and vertical, turn the right stick the other way while ZR is held, apart from the game's camera setting. Mac gamepads only; not Joy-Cons read one by one or Switch 2 controllers.
- **Stick range.** For a controller whose full push reads short, you choose how far counts as full. Same controllers as above.

### Fixes

- **ProMotion fullscreen.** macOS could drop the game to 53-59 fps after about 100 s. At 30 and 60 fps the game now paces its frames another way; frame generation is unchanged. nxnative measured the drop on macOS 27.2.1. With the fix, a 4 minute run here held 60 fps.
- **16:10 with frame generation.** The picture was squashed into 16:9 with black bars. It now keeps its shape.
- **16:10 in Ocarina of Time.** The camera no longer jumps in zoom, more menu and HUD parts (dungeon minimap icons among them) fit the taller screen, and a race in the camera fix is closed.
- **M1, M2 and M4 graphics** ([#21](https://github.com/xBritik/Bowshot/issues/21)). Fixes for white flashes in foliage on M2, flat trees on M1 and M2, and hangs on M4. Not tested on those chips. The M1 and M2 GPU hang in Death Mountain Crater has a workaround; its cause is still unknown.
- **Flicker in Kokiri Forest's haze on M1 and M2** ([nxnative #3945](https://github.com/seedds/nxnative/issues/3945)). Single pixels flickered 64 pixels apart. nxnative checked the fix on an M2 Pro; not checked here, and a full M1 and M2 retest is still to do.
- **Lens of Truth.** A fix for how the surfaces it reveals are drawn. Not checked in play.
- **Safer saves.** Each save is written in one step, and two processes can no longer write it at once.
- **Smaller Macs.** The shader preparation at startup and the GPU caches now fit the Mac's memory.
- **Old pictures left on textures.** A small texture could keep showing its previous content.
- **Screens below 60 Hz.** On a 48 Hz screen, the game stuttered every 100 frames. Not checked here.

### Under the hood

- Less CPU work per draw, from kid-with-sword-remake L10.5 (measured on an iPhone, not on a Mac).
- 3D, array and cube textures are cleared in one pass.
- New threads start with their creator's floating-point mode, as on the Switch.

### Builder

- **New look**, matching the game's settings window. The four steps are unchanged.
- **NSP and XCI files now build from the window.** These builds stopped at once because the builder never passed `prod.keys` on. The Game screen now asks for yours, or finds one in the game folder or in `~/.switch`. A `.nup` file needs none.
- **Every build is kept** in `Bowshot-build/history/`, with its log and report.
- **Time estimates from your own Mac**, based on your last build of the same kind, with the time left for the whole build. Without a history: about 1 h 15 for a first build and 17 minutes for a rebuild on an M3 Pro.
- **Better time left for the pipeline archive.** It could announce hours for a step of under half an hour.
- **Delete the build caches** from the last screen (about 29 GB for Ocarina of Time), after a warning. The next build then compiles everything again.
- **Shorter last screen.** The **Open Privacy & Security** button is gone; the text says where **Open Anyway** is.
- The builder now recognises an Apple silicon Mac inside a sandbox and under Rosetta.

## 0.2.1 (5 Dec 2026)

Play with the keyboard and the mouse, with the keys you choose, and the final-image MetalFX is off again by default.

- **Keyboard and mouse play.** Set **Play with** to **Keyboard and mouse** in the settings window: the mouse turns the camera (it is the right stick), its buttons are keys of the map (left click Y, right click ZL, middle click the right stick's click by default), and the keyboard plays as before. **Mouse sensitivity** runs from 10 % to 150 % (100 % by default) and **Invert mouse vertical** turns the up and down around. A change of Play with takes a restart of the game.
- **Remappable keys.** Each action of the game has a key, changed in the settings window or in play (**Controls, Keyboard Map…**, ⌥⌘K), in seven groups: Movement, Camera, Action buttons, Triggers, Menus, D-pad and Left stick. The defaults follow the keys' positions, so an AZERTY, QWERTZ or Dvorak keyboard plays the same layout. A Shift, Control or Option key or a mouse button can be an action's key.
- **Button pictures that show your keys.** In Ocarina of Time the game's prompts, the item and ocarina prompts and the icons in the text show the keys of your map as it is when the game starts.
- **Esc gives the pointer and the keyboard back.** To reach the menu bar, another window or a screenshot shortcut, press Esc: neither reaches the game while they are free. A click in the game window or Esc again takes them again. Esc is reserved for this and no action can take it.
- **The Controls menu has only Keyboard Map….** **Keyboard and Mouse** and **Right Stick Motion** are gone from it: the mouse camera is set by Play with, and `DM_STICK_MOTION=1` in `env.txt` still turns Right Stick Motion on.
- **Upscaling is off by default again.** The five Quality stops no longer turn the final-image MetalFX on: it puts grain on hair and fine edges (hair measured at 9.9 against 5.5 without it, one frame of two characters). A player who had it on is put back on Off once, at the first start of this version; a choice made after that is kept.
- **Build times.** The README and the builder's forecast say what a build takes on an Apple M3 Pro: about 1 h 30 the first time and about 20 minutes for a rebuild.

## 0.2.0 (3 Dec 2026)

Xbox and PlayStation controller layouts, amiibo, cheats for Ocarina of Time, and the engine moved onto nxnative `1dae211a` with the kid-with-sword-remake L10 work.

The engine moves to nxnative `1dae211a` (910 commits after the `8c94bd1e` snapshot, then 65 more). Built and played on the Mac: Ocarina of Time ran through three routes (Hyrule Field, its gate, Kakariko Village), three runs of each setting on the build of this release, with every run ending well; see the reports in [docs/perf-reports](docs/perf-reports/).

- **Builder: the build is easier to leave running.** Bowshot keeps the Mac from sleeping on its own while it builds, draws a progress bar on its Dock icon and bounces the icon at the end (a notification would have needed a permission). The Build screen shows each step's own time left when the engine gives one (no estimate for the whole build), and a **Stop Build…** button (also ⌘.) that ends the build and keeps the finished steps. The Game screen warns when the Mac runs on its battery or the disk has less than 60 GB free, read from the game folder's disk (the README said about 100 GB).
- **Builder: after a failure.** **Copy Report** and **Report on GitHub…** give the versions, the Mac's model, the step, the message and the end of the log, with the home and game folders replaced by placeholders; a message that names Xcode or the Metal Toolchain, or disk space, gets a button that goes to the fix. The Done screen has a button to **Privacy & Security** for the first time the game is opened.
- **Launcher: a setting that is not at its default says so.** A small arrow beside it (and its context menu) puts it back; a setting a Quality stop sets is compared with the stop you chose. The count of changed settings is under **Reset to tested defaults**.
- **Launcher: Search settings** (⌘F) finds a setting by its label, note, group or option, and the parts of the page that are not settings rows (Mods, Cloud saves, Backups).
- **Launcher: Backups.** **Restore…** lists the save's backups with date, kind and size, and puts one back; the save you had is first kept as a backup.
- **Launcher: the connected controller** is named on a green line beside the **Controls** title, with the layout it gets as its tooltip and a button to use the one its buttons are labelled for.
- **Launcher: a Ko-fi link.** **Buy me a coffee <3** sits beside **Built with Bowshot** at the foot of the window.
- **Launcher: a support message every third launch.** A sheet over the settings, with a coffee cup icon, says the author works on Bowshot and adds features every week, and that a donation helps; **Buy Me a Coffee** opens Ko-fi. **Not Now** (Escape) closes it.
- **Builder: Update… installs the new Bowshot.** When a release is newer, the banner and the Check for Updates alert offer **Update…**: a window goes with the player through four steps. It downloads the release's zip, checks it against the release's `SHA256SUMS.txt` and checks that the app inside is a Bowshot of that version, then puts it next to this one. It ends by telling the player to open the new Bowshot and build the game again (an update does not change a game that is already built), and **Open Bowshot X** starts it and moves the old copy to the Trash. Nothing changes before the new copy is in place. If anything fails (a folder Bowshot cannot write in, a download that does not match its checksum, no connection), the window says why and **Open the Release Page** goes to GitHub. No password or permission prompt appeared when an app replaced itself in `/Applications` in a test. Only the builder updates itself, only after the player presses Update, and not while a build runs; the game's settings window still only links to the release.

- **A dark icon for the game.** The game app now takes a dark variant of the Bowshot bow when the game files carry no icon of their own (an update alone has none), so it is told apart from the builder in the Dock; an app made from a terminal with no icon at all takes it too, instead of the blank system icon.
- **A Quality slider in the launcher.** Five stops, **Lightest**, **8 GB Mac**, **Balanced**, **Sharp** and **Best Picture**, set the frame rate, Low-memory mode, render scale, filtering, upscaling and Texture Memory Saver together, from the 1 and 2 December tests. **8 GB Mac** is for a Mac with 8 GB (the game's memory in files, 60 fps at half size, Texture Memory Saver: 7.6 to 7.9 GB in the village under an 8 GB cap; under a ballast that left an 18 GB Mac about 10 GB it held 45 to 55 fps with stalls); **Lightest** adds 30 fps and a half-size picture. A Mac below 12 GB starts on **8 GB Mac**, any other on **Balanced**, the tested default (Potato, 16x, MetalFX, Texture Memory Saver). The settings a stop sets move together under **Quality details** in Advanced settings, with Frame rate under the slider, and the slider says **Custom** when they match no stop; a stop name is a button and the stop your Mac suits is marked **Recommended for this Mac**. Mods move under Advanced settings, long notes become tooltips, switches are mini and Escape quits. **Low-memory mode** (`DM_GUEST_FILE`) is a setting there now, and the builder no longer fixes it or Upscaling in the app's `env.txt`, so an app made by an earlier build gets the slider's choices for them only after it is built again. No stop was measured on a real 8 GB Mac; **Lightest** under that ballast held 28 fps at 30 fps with stalls.
- **Engine.** The Metal backend, the host services, the shader tools and the reference notes follow nxnative `0efbf272`. The shader chain becomes `b2e6e3d5287f`, and the shader tables are made at build time instead of being committed.
- **Bowshot's own engine features** are ported onto it: the GPU watchdog, Texture Memory Saver, render-target release pacing, the indirect dispatch clamp, the default upscaler, the render-scale API, amiibo, the launcher and the save sync.
- **The done screen checks the app in Applications.** It compares the app there with the one this build made (the files of `Contents/MacOS`), again whenever the window comes back to the front, and says so when they differ: the one just built is in the `Bowshot-build` folder. A button replaces the app in Applications, and says why when macOS refuses (App Management). The old app is moved aside first, so a refusal never leaves it half removed. Open Game always opens the app this build made.
- **Mods.** The settings window has a Mods section: import a `.zip` or a folder with a `romfs` folder in it, switch each mod on or off, order them and delete them. They are served over the game's files at Play; a mod file bigger than the original gets room in the game's size table. With a mod on, the game reads no input for its first 660 frames, which a mod's piece of Link needs to be drawn. From kid-with-sword-remake. Checked in play with real mods (the owner's report, 2 December; which mods and what was seen were not recorded). A mod that ships its own size table (`System/Resource/*.rsizetable.zs`) now has every entry of it merged into the one served, read with a small zstd decoder in the host: without that, that mod's new models and the files inside its archives had no room and the game crashed about 50 s into play; checked in play with a mod of that kind on 3 December (138 s in Hyrule Field, no crash).
- **Smoother draws.** From kid-with-sword-remake L9 to L10.4: a page the game writes all the time (an OS lock beside texture data) no longer makes every draw throw away its saved arguments and every texture lookup its result, the texture views are looked at again only when their own memory is written, and a new render target is zeroed by a clear inside the frame instead of a separate upload. Run through the three performance routes (Hyrule Field, its gate, Kakariko Village) without a GPU hang or crash; the Kakariko Graveyard ([seedds/nxnative#3274](https://github.com/seedds/nxnative/issues/3274)) was not played.
- **Upstream.** nxnative's 65 commits after `0efbf272`, up to `1dae211a`: texture views, dirty runs across adjacent pools, write barrier epochs, the asynchronous audio stop, the rewriter's jump solver and the session event stream.
- **Ultra Potato.** The Render scale slider goes down to 28 % of the game's own size (400×225 handheld), From kid-with-sword-remake L7.4; the default stays Potato. The host refused values below 0.5 and kept the game's size (fixed); measured after that, it takes 11.3 ms of GPU time in the plain against 12.6 at Potato and 11.7 at half size, with the same memory, so it is only slightly lighter than half size and much blurrier.
- **Taken from nxnative and kid-with-sword-remake.** The packed shader library is mapped once and Metal gets slices of it (nxnative `26c4514e`); the residency set is filled a few pools at a time, so an area change makes a smaller commit (`DM_NVN_RES_TRICKLE_MB`); loads can be read ahead in the background when the guest's memory is in files (`DM_NVN_PREREAD`); a Mic Sensitivity setting raises quiet humming and whistling to Ocarina of Time's note gate (`DM_MIC_BOOST`); Frame Generation shows a 30 fps game at 60 with MetalFX's frame interpolator (experimental: in the tests it takes about 35 % less power than 60 fps and the 99th percentile frame time falls from 48 to 39 ms against plain 30 fps; its input delay and artefacts were not measured); Ocarina's prewarm list gains 2,415 rows. Wide View and the microphone tester are not taken.
- **A Mac with 8 GB or more can build the game.** The builder asked for 16 GB; it now asks for 8 GB to build. Below 16 GB the build runs fewer shader workers at once (half the memory in GB minus one: 3 on 8 GB, 5 on 12 GB), which is slower and keeps its peak memory down; `J` and `DMSH_PROCS` in the environment still win. The Memory row of the setup screen says that the game itself needs 13 to 16 GB while it runs, so on 8 to 15 GB it swaps. With the memory cap an 8 GB Mac gets (8 GB) the game is closed while loading; the `DM_GUEST_FILE=1` switch in the app's `env.txt` (not in the launcher) halves the memory the game is counted at, and with it, Texture Memory Saver and Potato the game stays under 8 GB in the test's routes. Not tried on a Mac of 8 GB (the build's tests stand for one with a fake `sysctl`).
- **Pipeline lists are not sent anywhere.** nxnative's upload of the prewarm lists is not part of Bowshot.
- **Faster than 0.1.4 in Hyrule Field.** At the same size (1280x720, 60 fps, MetalFX) on an M3 Pro with 18 GB, plugged in, three runs each: the slowest frames (99th percentile) are 22 % shorter while running (26.1 to 20.3 ms) and 32 % shorter with the camera moving (30.9 to 21.2 ms), and the GPU time is 2.5 to 5.9 % lower in every part of the route (the test's noise is 3 to 4 %). See [the report](docs/perf-reports/2026-11-30-ocarina-of-time-recovery-build.md) and the table in the README.
- **Measured settings.** On an M3 Pro with 18 GB a battery of runs compared the launcher's settings (render scale, filtering, MetalFX on the final image, upscaler, HDR, Metal 4 pipelines, frame buffering, encode thread, Texture Memory Saver, Frame Generation, full screen). The best picture at no cost is Render scale 720p, Anisotropic filtering 16x and MetalFX on the final image; Texture Memory Saver 512 lowers the game's peak by 150 to 600 MiB for less texture detail; Render scale 100 % is sharper but costs 1.5 ms of 99th percentile frame time and up to 14.2 GB. The game used 12.6 to 14.2 GB on that Mac in every run. See [the report](docs/perf-reports/2026-12-02-ocarina-of-time-best-settings.md) and [the method](dm/tools/perf/battery/README.md). `DM_GUEST_FILE=1` (file mode) lowers the game's counted memory from 13 GB to 6.6 to 8.8 GB and keeps the Mac's memory pressure normal, at the cost of slower frames in the plain; it was tested on an 18 GB Mac only. The report has a ladder of settings from the lightest to the best picture with the cost of each step ([the ladder](docs/perf-reports/2026-12-02-ocarina-of-time-tests-and-settings-ladder.md)). Not measured: an 8 GB Mac, HDR picture quality, Frame Generation latency.
- **Controller layout.** A new Controller layout setting (`DM_PAD_LAYOUT`: Nintendo Switch, Xbox, PlayStation). An Xbox or PlayStation pad then uses its own face-button labels (the bottom button is A), and the button icons in the game match it. `DM_PAD_MAP` remaps single buttons, for example `A=B,B=A`. On the Mac, Automatic picks the layout from the connected controller (PlayStation, Xbox or Switch) when the game starts; the first controller found decides for the whole session.
- **Amiibo.** The game finds a virtual amiibo: the new Amiibo menu in the menu bar lists the figures Ocarina of Time accepts (Young Link and Young Zelda masks, the Zelda series), and the one picked is found at the next scan, so it changes while you play. No amiibo file or key is used. Made from the host work of kid-with-sword-remake (MIT); turn on System, Options, Use amiibo in the game once, then scan as usual. Checked in play on the Mac on 3 December with the Zelda figure (`0101000004190902`): R2 on the amiibo item opens the "Use amiibo" prompt, the game reads the figure, and B closes the prompt and leaves a placement marker in front of the player; on open ground the drops (arrows, bombs, nuts) fall there, and on a spot that cannot take them (against a wall) the marker shows a white X and "Cancel" until the player moves. The daily limit on the drops is lifted by default (`DM_AMIIBO_LIMIT=1` keeps it): the build makes a RomFS overlay from your own copy of the game, so Bowshot carries no Nintendo files.
- **Ocarina of Time on a PlayStation or Xbox pad.** The controller screens, the callout banners and the ocarina and key prompts are redrawn for the pad. The builder makes them from your own copy of the game, so Bowshot carries no Nintendo files. Seen in play on the Mac with the PlayStation layout (the pause menu's prompts, 3 December); the Xbox layout not yet.
- **Cheats for Ocarina of Time.** No cheat file for this build existed, so one was made on the Mac: rupees, Deku Nuts, Bombchus, Bombs and Arrows stay at their cap, and **No Damage** and **Refill Hearts** (two interrupters that write a short routine into the game, only one at a time) keep the hearts. They are in the game's note, [dm/games/0400486024DEC000](dm/games/0400486024DEC000/README.md#cheats), to copy into the cheats folder; the Cheats menu (⌘⇧C for the panel) turns each on. Checked in play on the Mac; Deku Sticks and Deku Seeds were not tried, Max Hearts 20 did nothing and is left out. Their heap addresses were the same after one restart but depend on the game's own allocation order, so another save or build may need them found again.
- **Finding a cheat's address (for cheat authors).** `DM_CHEATS_SCAN=<folder>` searches the running game's memory for a value without stopping it (`first`, `next`, `show` in `<folder>/scan.cmd`, the answer in `scan.out`), with each address named as a cheat file reads it. See [the developer notes](docs/development.md#cheats).

## 0.1.4 (24 Nov 2026)

A fix for the Mac setup screen. Nothing in the engine or the game changes.

- **Build tools install again.** On a Mac without Homebrew, the setup screen's Install button for the build tools failed on glslang ("Could not install glslangValidator") and the build could not start. Khronos ships `glslangValidator` as a link to `glslang`, and the installer unpacked the link without its target. It now installs the real binary under that name. A Mac that already has `glslangValidator` was never affected.
- **zstd installs too.** It follows glslang in the same step, so it was never reached after that failure.
- **A broken tool is replaced.** The setup screen used to count a tool as installed when its file existed, even if it did not start (a Homebrew install that lost a library, for example). It now runs each tool, and Bowshot installs its own copy of one that does not start. The build checks the same way.
- **A failed install says so.** The Build tools line now says the last try failed and points to the log. Before, it looked unchanged.

## 0.1.3 (24 Nov 2026)

0.1.2 was never released: its engine makes the game's GPU hang after a few minutes ([seedds/nxnative#3274](https://github.com/seedds/nxnative/issues/3274)). 0.1.3 keeps 0.1.1's engine and takes only what does not touch it. A game built with 0.1.1 is reused.

- **Forecast.** The Game screen says what the next build keeps or makes again, with a time estimate.
- **Build report.** Every step shows its time and whether it was reused. Each build writes `Bowshot-build/build-report.md`.
- **Shorter first build.** A pipeline cache that only the terminal run command reads is skipped. It saves 12 to 19 minutes and 7 to 9 GB of disk.
- **Stop a build safely.** Closing the window asks first, then stops the build and its compiler jobs. Finished steps are kept.
- **Dynamic resolution** works at 100 % render scale. It sits under Render scale and is greyed out below 100 %. Read from the code, not yet measured in play.
- **Settings window.** Shortcuts are drawn as keys, Advanced settings opens from its whole line, and rows the build fixes are hidden.
- **In the game.** ⌘= and ⌘- show the render scale and the memory in use. The microphone's default gain is 1x (it was 4x).
- **Update check.** The builder and the game's settings window ask GitHub once a day at most. Nothing about you is sent. Turn it off with `DM_UPDATE_CHECK=0` or the Bowshot menu.
- **Game app in Applications** too, as a clone with no extra space. `Bowshot-local` is now `Bowshot-build`.
- **Less disk.** Each build frees old engine copies, the `obsolete` folder and idle Metal build folders. The builder is 60 MB instead of 880 MB.
- **First-start fix.** The engine waits up to 5 minutes for a new native tool to start (it waited 1).
- **Mac only, one game.** Other games and the iPhone app are gone from the source tree.
- **Held back with 0.1.2:** its engine update (40 fps option, memory and stutter fixes, audio recovery). It returns once the GPU hang is understood.

## 0.1.1 (20 Nov 2026)

### Builder (Bowshot.app)

- A new guided interface in four screens: Your Mac (setup), Game (choose or drop your game folder, with the folder checked at once), Build (one progress bar for the whole build, the current step, the time left and the time elapsed) and Done (open the game, show it in Finder). A failed build says why and offers Try Again.
- Setup screen: Bowshot checks Xcode, the Metal Toolchain and the build tools when it opens, and installs what it can with one button each (no Terminal, no Homebrew). `uv`, `glslangValidator` and `zstd` go into `~/Library/Application Support/Bowshot/tools`, with pinned versions and SHA-256 checks. Xcode itself is still installed from the App Store; Build stays off until every step is green.
- xcodegen is no longer required: it is only for iOS builds.
- The step line shows how long the current step has run, ticking every second, and a step that logs nothing for a minute adds a "still running" line to the build log.
- Prewarm pipelines shows its count (`4,887/8,345 lines`), the bases compiled and the time left, read from the host's own progress lines.
- The build log can be selected and copied with ⌘C (there is an Edit menu with Copy and Select All).
- A sound plays when a build finishes.
- Bowshot's icon is shown in the builder window.

### Engine

- A Mac with less than 16 GB of memory cannot build the game: the setup screen shows a Memory line that is not ready, and the build refuses with a clear message.
- The game's memory limit now follows the Mac's memory (2 GB less than the Mac has, between 8 and 48 GB) instead of a fixed 13 GB, which closed the game early on a Mac with more memory (a 18 GB Mac gets 16 GB, a 16 GB Mac 15 GB). The game itself needs 13 to 16 GB, so a Mac with 16 GB is tight. The limit is written when the app is built: rebuild to get it, or set `DM_MEM_CAP_GB` in `~/Library/Application Support/nxnative/0400486024DEC000/env.txt`.
- The render scale now starts on Potato (0.5) for every Mac, because the game already needs 13 to 16 GB of memory at that scale and more as it rises. Normal and Native stay a click away.
- The game's settings window shows a warning right under the Render scale slider when the render scale is above Potato on a Mac with less than 24 GB of memory (the game's memory use grows with the scale and it can close itself).
- Performance record: the game log gets a `perf:` line every 10 seconds (average frame rate, the frame rate of the slowest 1 % of frames, the worst frame, frames over 25 ms, dropped frames, GPU average and 95th percentile). It is the data behind performance reports. `DM_PERF_LOG=<seconds>` changes the interval, `0` turns it off.

## 0.1.0 (21 Nov 2026)

The first Bowshot release: a Mac builder for Zelda: Ocarina of Time (Switch 2, update v131072) on nxnative, built from your own dump. No game material is included.

### Engine

- Upstream nxnative main `8c94bd1e` (21 Nov 2026), pinned as `bowshot-0.1.0-nxnative-8c94bd1e`: Ocarina of Time's lighting, terrain and stability fixes, its foliage no longer crashing Apple's mesh compiler on macOS 26.6 (#3069), a corrected v131072 shader map (#3010), shader library files unmapped once loaded, a real-time audio thread, a startup display fix (#3004).
- MetalFX draws Ocarina of Time's own upscaler networks, the default here (`upscaler_default metalfx`); Game's own keeps Nintendo's network.
- Render targets drawn over are released a few at a time (kid-with-sword-remake L6.3), and Texture Memory Saver, off by default, drops large textures' sharpest level (kid-with-sword-remake L7).
- Safeguards: the GPU-hang watchdog, and the clamps of GPU-written dispatch counts and of texel fetches past a texture's edge.

### Game app (Ocarina of Time.app)

- Render scale slider in the settings window: 50 % to 100 % of 1920×1080 in twelfths, Normal (1280×720) by default, Potato and Native marked under it.
- In game: ⌘= / ⌘- step the Render scale, ⌥⌘P shows or hides the Performance HUD (Apple's Metal HUD); the settings window lists them under While you play, in Advanced settings.
- Frame rate, Display mode and Game's upscaler can be changed in the settings window (defaults: 60 fps, a window, MetalFX); Console mode stays Handheld. Each menu names its default.
- The app is named Ocarina of Time.app; its icon is the game's own, else Bowshot's bow.

### Builder (Bowshot.app)

- New name and icon (an original bow and arrow).
- Build My Local Game turns blue once the folder is valid, with the reason shown when it is not.
- A progress bar with the current step, its percentage and the time left; the game app is a step of its own.
- The full build log is folded under Show build log: blocking errors in red, warnings in orange, the finished app in green.
- scripts/preview_launcher.py shows the game's settings window without a game or a build.
