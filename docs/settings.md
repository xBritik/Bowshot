# Settings

The screen before the game starts shows the settings the game supports. A setting that only matters while another is on appears under it and disappears when that one is turned off. Tap **Play** to start; the app remembers your choices for the next start. All settings are on one scrollable screen, under **Game**, **Controls** and **Performance**. Tap a menu or move a slider there; no settings page needs opening. **Upscaling** is in **Game**, beside **Console mode**. A Mac app shows the same settings in a [window of its own](#the-mac-settings-window).

- [Tested defaults](#tested-defaults)
- [Game](#game): [Frame rate](#frame-rate), [Frame Generation](#frame-generation), [Render scale](#render-scale), [Console mode](#console-mode), [Upscaling](#upscaling), [Game's upscaler](#games-upscaler), [HDR](#hdr), [Texture filtering](#texture-filtering), [Game language](#game-language), [Picture](#picture), [Rotation](#rotation), [Frame-rate counter](#frame-rate-counter)
- [Controls](#controls): [Touch feedback](#touch-feedback), [Game rumble](#game-rumble), [Rumble strength](#rumble-strength), [Rumble cutoff](#rumble-cutoff), [Press a button to join](#press-a-button-to-join)
- [Performance](#performance): [Frame buffering](#frame-buffering), [Metal 4 pipelines](#metal-4-pipelines), [Pipeline prebuild](#pipeline-prebuild), [Encode thread](#encode-thread), [Texture Memory Saver](#texture-memory-saver), [Low-memory mode](#low-memory-mode), [Hold frames when late](#hold-frames-when-late), [Performance HUD](#performance-hud), [Performance test](#performance-test), [Reset to tested defaults](#reset-to-tested-defaults)
- [The Mac settings window](#the-mac-settings-window): [Quality](#quality), [Display mode](#display-mode), [Pause in background](#pause-in-background)
- [In-game menu](#in-game-menu)
- [TV](#tv)
- [Settings in a file](#settings-in-a-file)

## Tested defaults

Each game comes with the settings it was tested with: its profile in this repository says, for example, that Breath of the Wild runs with Frame buffering and Metal 4 pipelines on, because that combination held a steady 60 fps on an iPhone 17 Pro Max. Those are the defaults the settings screen shows the first time.

When you change a setting and tap **Play**, the app keeps your choice, also when a later build of the app ships other defaults. A setting you leave at its default is not stored: it follows the defaults of the build you have, so a newer build's tested settings reach you without doing anything. **Reset to tested defaults** at the bottom sets every setting back to its default, and **Play** then forgets your choices, so the game's defaults apply again. For testing, a line in `Documents/env.txt` overrides any setting ([Settings in a file](#settings-in-a-file)).

A Mac app carries the same list (`Contents/Resources/dm/launcher.json`), without the iPhone's own Frame-rate counter and Touch feedback, for a front end that starts the app with the chosen values ([Front ends](frontends.md)).

## Game

### Frame rate

Games whose speed the app controls (Breath of the Wild, Tears of the Kingdom and a few others) offer **30 fps** or **60 fps**. 60 is smoother; 30 is what the Switch ran and uses less power, so the phone stays cooler and the battery lasts longer. The game runs at real speed either way.

On a Mac, a game checked at that speed (another game, another game) also offers **120 fps**. It needs a screen that shows 120 Hz, and uses more GPU and power. When frames do not fit, during movies, or on a slower screen, the game drops to 60 for a while, so it keeps its real speed. If you see the frame rate move between 60 and 120 and would rather it stayed still, choose 60.

Ocarina of Time also offers **40 fps**, on the iPhone and the Mac. Each frame stays on screen for 25 ms, three refreshes of a 120 Hz screen, so motion is smoother than 30 and costs less than 60. It needs a screen that runs at 120 Hz (ProMotion): on a 60 Hz screen, in Low Power Mode, while the phone is hot, and during movies, the game runs at 30 instead (or 60 for 60-picture movies), at real speed.

### Frame Generation

Offered with the **30 fps** frame rate. The game draws 30 pictures a second and MetalFX's frame interpolator (macOS 26 or later) makes a picture between each two, so the screen shows 60: less GPU work and heat than a true 60 fps, but more delay between a button and the picture than real 60, and fast motion can smear. The picture between two presents is built from both: the motion is found by comparing them (`dm/gfx/msl/fgmv.metal`), blocks whose motion is not trusted take the game's own pixels, and still HUD pixels are taken from the game's present. It pauses in the game's menus. It needs the display link (the default). This setting comes from kid-with-sword-remake's work on the iPhone; on a Mac it has been tested only with the graphics tests (`t_framegen`) and has not been played yet, so treat it as experimental.

### Dynamic resolution

Off, the default, keeps the 3D picture at full size. On lets the game lower its resolution when frames run heavy and raise it again when they fit, as on the Switch: steadier frame rate, at times a softer picture. Only games whose resolution control the app can hold offer it (NieR:Automata, Ocarina of Time). It is a switch under **Render scale**, greyed out until the render scale is 100 % (Native), and off whatever its position when the scale is lower.

### Render scale

The size of the 3D picture, from 50 to 100 %. Below 100 % the size is fixed there and the game's own dynamic resolution is off; 100 % keeps the game's own. Lower can be lighter on the GPU but is blurrier; the HUD and text keep their sharpness. Only games the app can scale offer it.

Bowshot, Ocarina of Time: the slider moves in eighteenths of the game's own size, each step a whole 16:9 size, with **Ultra Potato** (28 %, 400×225 handheld, the lowest; it saves 0.4 ms of GPU time against half size and 1.3 ms against Potato, with the same memory), **Potato** (67 %, 960×540 handheld, the default), **720p** (89 %, 1280×720 handheld) and **Native** (100 %, 1440×810 handheld), whose name follows the value. ⌘= and ⌘- change it while you play ([The View menu](#the-view-menu)); the settings window lists those shortcuts under **Debug shortcuts**. While you play, ⌘= goes from Native to Dynamic (Native with [Dynamic resolution](#dynamic-resolution) on), ⌘- from Dynamic back to Native, and any step below Native turns it off.

Another game goes up to 300 %: it renders its whole picture, the HUD and text included, at 1280x720 docked and handheld, and above 100 % it renders larger instead of being scaled up: 150 % is 1920x1080, 200 % 2560x1440, 300 % 3840x2160. Sharper on a large screen or window, at more GPU time (about 2.5 times the GPU time at 200 % on an Apple M6); on a small screen the difference is slight. [Its note](../dm/games/<title ID>/README.md#rendering) has the measurements.

### Console mode

**Docked** renders at the Switch's TV resolution, **Handheld** at its lower handheld resolution, which is lighter on the phone and can give a higher frame rate.

### Upscaling

A game that renders below the screen's resolution is scaled up to the screen. **Standard**, the default, scales smoothly (a player who had chosen MetalFX is put back on Standard once, at the first start of a build with that reset; a choice made after that is kept); **MetalFX** uses Apple's MetalFX upscaler, which sharpens edges and text as it scales.

```mermaid
flowchart LR
    G["Game's picture<br/>handheld 1280x720<br/>docked 1920x1080"] --> S{Upscaling}
    S -->|Standard| B["Smooth scaling"]
    S -->|MetalFX| M["MetalFX: sharper edges and text"]
    B --> D["Screen<br/>2868x1320 on an iPhone 17 Pro Max"]
    M --> D
```

Breath of the Wild renders 1280x720 in handheld mode. Docked it renders its world at 900p and scales that to 1080p itself, before the app sees the picture. MetalFX works in either mode: handheld saves the most GPU time and heat, docked looks sharper than smooth scaling. Rendering at the screen's resolution stays the sharpest picture, where the GPU can afford it.

- **When to change it:** turn it on if the picture looks soft and the device has GPU time to spare: on a Mac, or on an iPhone in handheld mode at 30 fps. For long sessions at 60 fps on an iPhone leave it at Standard.
- **Cost:** more GPU time each frame, which can increase heat on an iPhone. [Breath of the Wild's measurements](../dm/games/<title ID>/README.md#upscaling-current) cover Mac and iPhone; the matching iPhone Standard run and MetalFX's share of the thermal cost remain unmeasured. Nothing changes while the game's picture is as large as the screen. Unsupported devices and sizes use Standard scaling.
- **On the Mac:** choose **MetalFX** under **Upscaling** in the [settings window](#the-mac-settings-window) (on its **Quality details** page for a game with the Quality slider, else its **Game** page), or set `DM_PRESENT_UPSCALE=metalfx` in its `env.txt` (off by default). It helps in a large window or on a 4K screen.

### Game's upscaler

Shown only for games that upscale their own picture with a network of their own before the app sees it: agl's NDSR network, in another game and another game. **Game's own**, the default, keeps the game's upscaler (Bowshot: Ocarina of Time defaults to MetalFX, its profile's `upscaler_default`; the menu marks the default). **MetalFX** replaces it with Apple's MetalFX spatial scaler: the same input and output sizes, at a fraction of the GPU time, but Apple's scaler's picture rather than the game's.

```mermaid
flowchart LR
    R["Game's render<br/>e.g. 960x540"] --> U{Game's upscaler}
    U -->|Game's own| N["The game's network<br/>3.5-5 ms on an M1"]
    U -->|MetalFX| M["MetalFX spatial scaler<br/>about 1 ms on an M1"]
    N --> O["Game's output, e.g. 1920x1080<br/>then the game draws its HUD"]
    M --> O
```

- **When to change it:** when the game falls short of its frame rate in busy scenes because of GPU time: another game's upscaler is the largest single piece of a heavy frame on an M1 (3.5-5 ms of about 24 in handheld mode). Compare the look side by side before keeping it.
- **Cost:** none in GPU time (it saves 2.5-4 ms a frame in that case); the picture is Apple's scaler's rather than the game's. Frames where the game renders at its output size are not upscaled and keep the game's shader either way. Devices without MetalFX keep the game's upscaler.
- **Not the same as [Upscaling](#upscaling):** that one scales the finished picture, HUD included, to the screen; this one replaces the game's own step inside the frame. Both can be on.

### HDR

For a screen that shows HDR (Apple calls it EDR: a MacBook Pro's or an iPad Pro's XDR screen, an iPhone's, an HDR monitor). **Off**, the default, is the usual picture.

- **BT.2446:** every game is told the screen is SDR, renders its usual picture, and the app brightens it (the BT.2446 Method A inverse tone map). The whole picture gets brighter, not only the highlights: white goes as bright as the screen allows, and mid tones rise with it. On a MacBook Pro's XDR screen at a low brightness setting (room for about 15 times the usual white), a mid grey goes from 0.18 to about 0.8 to 0.9 of the usual white, and white menus and text are as bright as the brightest highlight. No grey gets darker than with Off.
- **Game's HDR:** a Switch 2 game that renders HDR (Ocarina of Time) is told the screen has HDR and shows its own HDR picture: highlights brighter than white, while its menus and text stay at the screen's usual white. A game that cannot render HDR (it never asks whether the display has it) runs as BT.2446. For such a game the settings screen (iPhone and Mac) does not list Game's HDR, and a Game's HDR choice saved earlier goes back to Off. `DM_HDR=2` in `env.txt` still fixes the row, as any `env.txt` value does, and runs as BT.2446; the row then shows no value.
- **Brightness** follows the screen's brightness setting. With BT.2446, white goes to the top of the room the screen has above its usual white at that setting and mid tones rise with it, so less room gives less, and with no room left the picture is the same as with Off. With Game's HDR, a game that renders HDR keeps its menus and text at the screen's usual white, and its highlights go as far above it as the screen has room for. At a low brightness setting there is more room above white than at full brightness.
- **On a screen without HDR** nothing changes: the picture is the same as with Off. Moving the window to such a screen goes back to SDR within about a second, and back to the chosen mode on an HDR screen.
- **While you play (Mac):** Window › HDR switches between Off, BT.2446 and Game's HDR at once, and **Next HDR Mode** (⌃⌘H) steps through them. The current mode is ticked. Game's HDR is greyed out for a game that cannot render HDR, and both HDR modes and Next HDR Mode while the window is on a screen without HDR (your choice stays and comes back on an HDR screen). The choice is kept for the next start, as the settings window keeps it.
- **Cost:** bright pictures use more of the screen's power, which matters on a battery; the GPU time is a fraction of a millisecond.

### Texture filtering

Mac (NVN games). Sets a minimum anisotropic filtering level (**2x** to **16x**) on mipmapped linear surface samplers while leaving lookup, pixel-art, shadow-comparison, reduction and single-LOD samplers unchanged. **Game default**, the default, keeps the game's own sampler settings.

### Game language

The game's own languages. The app was packed with one of them; pick another here without repacking. A game packed from a dump or a NUP may come without its list: every language is offered then, with a note, and a game that lacks the one you pick may show another.

### Picture

iPhone and iPad; the Mac's window does not list it (use [Picture shape](#picture-shape), or `DM_PICTURE_FIT=fill` in an `env.txt`). **Fit**, the default, shows the game's picture (16:9, or the taller one of [Picture shape](#picture-shape)) as large as it fits, with black bars where the screen has another shape. **Fill** enlarges it until it covers the whole screen and crops what lies outside; nothing is stretched. An iPhone loses some of the top and bottom, an iPad some of each side, so health bars, subtitles or maps near the edges can be cut off. A picture that fills the screen without cropping needs a patch for each game that renders a wider view. On iPhone and iPad, Fill applies in landscape; in portrait the picture stays fitted above the controls, and on a TV it is always fitted. On a Mac, Fill crops the picture to the window's shape: in fullscreen on a 16:10 screen a 16:9 game fills it and loses about 5.5 % at each side, with nothing stretched.

### Picture shape

Games whose profile supports it (Breath of the Wild, another game). **iPhone Duo screen (1.43:1)** renders a taller picture of the Duo's own shape: the sides of 16:9 with more above and below, and the HUD at the screen's edges; the Mac offers **MacBook (16:10)** instead. **16:9** is the Switch's picture. The taller picture has about a quarter more pixels, so it runs a little slower and warmer.

### Rotation

iPhone and iPad. **Automatic**, the default, turns with the device as before: landscape either way on an iPhone, any way on an iPad. **Landscape** stays in landscape, either way up. **Portrait** stays upright, with the picture above the touch controls (or centred when a controller is connected). The screen turns as soon as you pick it, on the settings screen or in the in-game menu.

### Frame-rate counter

Shows the frames per second at the top left.

**Microphone (Mac).** Apps that support microphone input have this switch off by default. Turn it on and press Play to grant macOS access. The first enabled launch can ask even if the settings window is hidden. Choose an input device while the switch is on. Microphone gain is on the same **Microphone** page.

**Mic Sensitivity (Mac, greyed out until Microphone is on).** Ocarina of Time starts a note only when the microphone reaches a fixed level, and a Mac's built-in microphone leaves quiet humming under it. This slider (0 to 100 %, 60 % by default) raises quiet humming and whistling that stand out from the room's background so the game hears them as a note, by up to 40 dB across the slider. Higher hears quieter notes from farther away, but also more of the room and the game's own sound; 0 % gives the game the microphone as it is. Anything that is not clearly a voice, and anything loud, passes untouched, and nothing is turned down. Microphone gain still applies after it.

## Controls

**Amiibo (Mac).** A game whose profile lists its amiibo (`amiibo.tsv`, for now Ocarina of Time) has an **Amiibo** menu in the menu bar while it runs. Turn on **System, Options, Use amiibo** in the game once (without it the game never starts a scan), pick a figure, then use amiibo in the game as usual (Ocarina of Time: Items, the amiibo icon, ZR): the game finds the figure the next time it scans, so it changes while you play. **None** takes the amiibo away. The figure's ID goes into `amiibo.txt` in the game's folder under `~/Library/Application Support/nxnative/<title ID>`, which `DM_AMIIBO` names. No amiibo file or key is read: the game sees the figure's ID, an owner and a nickname, and the application area it creates, which the host keeps in an `amiibo` folder beside the save.

### Touch feedback

A light tap from the phone when you press an on-screen button.

### Game rumble

The game's vibration, on the phone or on a connected controller.

### Rumble strength

How strong the game's vibration is, from 0 to 300 %.

### Rumble cutoff

A controller's vibration weaker than this stays off, and the rest is spread over the full range. Off (0 %) by default. A controller with rotating motors can rumble all the time in a game that sends a quiet texture: another game needs about 45 % to rumble only on crashes and drifts. The phone's own vibration is not affected.

### Press a button to join

Off by default: each controller is a player as soon as it connects, in the order the system lists them. On: a controller becomes a player only when you press one of its buttons, as the lowest player free, so the players choose their order and how many play. That press also reaches the game. When a game asks for more players than have joined, a prompt over the game waits for the others to press a button; B closes it.

### Controller layout

`Nintendo Switch` by default: a pad that is not a Nintendo one has its face buttons by position, so the right button is A and the bottom one is B, as on the console. `Xbox` or `PlayStation`: they follow the labels printed on the pad (the bottom button is A, or Cross), and the game's button icons (the shared font) become Xbox's A, B, X, Y with LB / LT, or PlayStation's Cross, Circle, Square, Triangle with L1 / L2. Icons a game draws as pictures in its own files stay the Switch's. `DM_PAD_MAP` (in `env.txt`, not a setting) remaps single buttons: `DM_PAD_MAP=A=B,B=A` presses the game's A with the pad's B and the reverse; `X=` leaves X unbound.

### Switch 2 controllers

**Off** by default. On, the game takes Joy-Con 2 and Pro Controller 2 over Bluetooth: hold the small Sync button on one during the game, until its player lights sweep, to pair it. On the Mac it pairs with this Mac, and after that a press of any of its buttons connects it ([Switch 2 controllers](playing.md#switch-2-controllers-mac)); macOS asks for Bluetooth access the first time, and again after the app is packed again. On iPhone and iPad it is used without pairing, so hold Sync again after each start of the game ([on iPhone and iPad](playing.md#switch-2-controllers-iphone-and-ipad)); iOS asks for Bluetooth access the first time. In an `env.txt`: `DM_SW2=1`.

### Play with

**Gamepad** by default (Mac): the game shows the Switch's button pictures, and the gamepad settings (Game rumble, Controller layout) are shown. **Keyboard and mouse** shows the keys of the map below in the game's button pictures, and the mouse is the right stick, the camera in most games (the pointer is hidden and held in the game window, and its movement turns the camera). The pointer comes back when the game window loses focus or when you press **Esc** (reserved for it), which gives back the keyboard too, to reach the menu bar, another window or a screenshot shortcut: click in the game window, or press Esc again, and they are taken again. By default the left button is Y, the right one ZL (Z-targeting) and the middle one resets the camera (the right stick's click); none touches the screen. The settings of the other way are hidden. In an `env.txt`: `DM_MOUSE_CAMERA=1`.

### Mouse sensitivity

How far the camera turns for a movement of the mouse, 100 % by default, from 10 % to 150 % (100 % turns as far as 225 % did in earlier builds; shown while Play with is Keyboard and mouse).

### Invert mouse vertical

Off by default (shown while Play with is Keyboard and mouse). On, moving the mouse up turns the camera down.

### Keyboard and mouse keys

Under **Controls** (Mac), shown while Play with is Keyboard and mouse. The keys of the game when it is played with the keyboard and mouse. Click **Set key** beside an action and press the key, or give it a mouse button; each action has one key, and a key another action has is refused with a warning; the keys are positions on the keyboard, shown as the Mac's keyboard layout prints them, so the list holds on QWERTY, AZERTY and the others ([Keyboard and mouse](playing.md#keyboard-and-mouse-mac)). The same list opens in play from **Controls, Keyboard Map…** (⌥⌘K), and a change made there is kept for the launcher. A map you did not change leaves the game on its own defaults, and an `env.txt` that sets `DM_KBD_MAP` wins.

### Stick range

Mac, shown while Play with is Gamepad. 100 % by default, which leaves the sticks as they are. A controller whose full push reads short of full tilt (a worn stick, a small gate) cannot make the game run or turn at full speed; at 80 %, a push that reaches 80 % of the stick's travel counts as a full one. It applies to both sticks, keeps the direction of the push and caps it on the round gate the game expects, so a diagonal is not stronger than a straight push. It does not apply to Joy-Cons read one by one or to Switch 2 controllers. In an `env.txt`: `DM_STICK_RANGE=0.8`.

### Invert aiming horizontal / vertical

Mac, shown while Play with is Gamepad. Off by default. While ZR is held, the aiming button of Ocarina of Time, the right stick's left and right, or up and down, turns the other way. It flips whatever the game does with the stick, so it sets aiming apart from the camera's own inversion in the game. The host sees the button and not what Link is doing: it flips whenever ZR is held. It does not apply to Joy-Cons read one by one or to Switch 2 controllers. In an `env.txt`: `DM_INVERT_AIM_X=1`, `DM_INVERT_AIM_Y=1`.

## Performance

These settings change how the app hands frames to the screen and how it prepares the GPU's work. The game's tested defaults are a good start; change them when a game stutters, runs hot, or you want less latency.

### Frame buffering

Each finished frame is copied into a buffer of two images that the screen shows from, so the game can start its next frame at once instead of waiting for the screen to give its image back.

```mermaid
sequenceDiagram
    participant Game as Game (CPU)
    participant GPU
    participant Screen
    Note over Game,Screen: Frame buffering off
    Game->>GPU: frame 1
    GPU->>Screen: frame 1, shown at the next refresh
    Note over GPU: idle until the screen gives the image back
    Screen-->>Game: image free again
    Game->>GPU: frame 2
    Note over Game,Screen: Frame buffering on
    Game->>GPU: frame 1, then a copy into the buffer
    Note over Game: image free once copied
    Game->>GPU: frame 2
    GPU->>Screen: frame 1 from the buffer, at the next refresh
    Note over GPU: keeps working: frame 2 while frame 1 is on screen
```

Without it the GPU idles between frames, and iOS reads that idle time as room to spare: it lowers the GPU's clock, and the frames take longer still. On an iPhone 17 Pro Max, Breath of the Wild fell to 30 fps without frame buffering and held 60 with it.

- **When to change it:** turn it off if you notice the controls lag behind and the game holds its frame rate without it.
- **Cost:** up to one frame more latency between your input and the screen (about 28 ms more on an iPhone 17 Pro Max), and two more frame-sized images in memory.

### Metal 4 pipelines

Before the GPU can draw something, the app has to build a *pipeline* for it: the game's shaders compiled for the iPhone's GPU, with the drawing settings. Building one takes tens of milliseconds, so a scene full of new ones stutters. With Metal 4 pipelines the app keeps what it built in a pipeline archive on the phone, and builds most pipelines in a few microseconds from a shared base.

```mermaid
flowchart TD
    start([Game starts]) --> prepare["Prepare, before the first frame:<br/>build what the archive<br/>and the prewarm lists name"]
    prepare --> pre{"Prebuild done for<br/>this game version?"}
    pre -->|no: first start,<br/>game or app update| prebuild["Pipeline prebuild:<br/>a stand-in for every shader pair<br/>(Preparing pipelines, a few minutes, once)"]
    prebuild --> archive
    pre -->|yes| draw
    draw{"A draw needs<br/>a pipeline"}
    draw -->|built already| ok[Draw]
    draw -->|never seen| stand{"Stand-in for its<br/>shader pair?"}
    stand -->|yes| hybrid["Draw with the stand-in<br/>(hybrid pipeline)"]
    hybrid --> bg[Build the real pipeline<br/>in the background]
    stand -->|no| wait["Build it now:<br/>the game waits, a stutter"]
    bg --> archive[(Pipeline archive<br/>and prewarm list)]
    wait --> archive
    archive -.->|next start| prepare
```

At start, before the game's first frame, the app prepares what it already knows: the pipelines in the archive and those the prewarm lists name (one comes with the game, one grows on the phone as you play); with a warm archive that takes well under a second. A pipeline never seen before is drawn meanwhile with a stand-in for its pair of shaders, a *hybrid* pipeline that reads the draw's vertices in a general way and draws the same picture, while the real pipeline is built in the background and archived for the next start.

- **When to change it:** turn it off only if a game crashes or runs out of memory with it.
- **Cost:** memory for the archive while the game runs, and storage on the phone.

### Pipeline prebuild

Builds a stand-in for every pair of shaders the game has (15,767 for Breath of the Wild) and puts them into the pipeline archive, so that a scene you have never seen has a stand-in for each of its draws instead of a stutter. It runs before the game's first frame, behind a **Preparing pipelines** screen: the first start waits a few minutes for it, once, and so does the first start after a game update or an app update that brings new shaders. Every other start skips it. It needs Metal 4 pipelines, and its row shows only while that option is on.

Built in the background while playing instead, the stand-ins took an iPhone 17 Pro Max's GPU from about 13 to 15–18 ms a frame in Breath of the Wild, so the app does the work up front.

- **When to change it:** turn it off if you don't want to wait at that first start.
- **Cost:** on, a wait of a few minutes once. Off, no wait, but a pipeline seen for the first time makes the game stall briefly while it is built, until the archive holds it.

### Encode thread

The app turns the game's graphics commands into Metal commands on a thread of its own instead of the game's submitting thread, so the game's thread can go on sooner (in Breath of the Wild about 4 ms per frame instead of 8). Frame buffering needs it for games that present their frames from another thread than the one that draws them. It is on by default on the iPhone; on the Mac it is off, where it lowered the typical frame time but made the slowest frames slower.

- **When to change it:** leave it on unless a game misbehaves with it; turning it off is a diagnostic step.

### Texture Memory Saver

Bowshot, from kid-with-sword-remake: large textures are made without their sharpest detail level, about a quarter of their memory and shorter area loads, slightly softer close up. Off by default, except in the Quality stops that save memory (Lightest, 8 GB Mac, Balanced). In an `env.txt`: `DM_NVN_TEX_MIP_SKIP=512`.

### Low-memory mode

Mac only. The game's memory is kept in files that macOS can drop and read again, so those pages no longer count in the footprint the game's memory watchdog watches (`DM_GUEST_FILE=1`). On an M3 Pro with 18 GB the game's counted memory fell from 13 GB to 6.6 to 7.2 GB in the plain and the gate and 7.8 to 8.8 GB in the village, and the Mac's memory pressure stayed normal. It costs slower frames now and then (the 99th percentile in the plain went from 19 to 23 to 28 ms). With the memory cap an 8 GB Mac gets, the game stops while loading without it and completes with it. Off by default, and on in the **Lightest** and **8 GB Mac** [Quality](#quality) stops; on the **Performance** page, under the window's Advanced heading. It has not been tested on a Mac with 8 GB: there the pages the game gives to files are dropped and read again from the SSD. In an `env.txt`: `DM_GUEST_FILE=1`.

### Hold frames when late

For games whose frame rate the app controls ([Frame rate](#frame-rate)). With 60 fps chosen, each frame is meant to stay on screen for one refresh. When a frame comes late, the app can either slow the game down to 30 fps for a while, or keep 60 and show late frames as they come.

```mermaid
flowchart LR
    subgraph on["Hold frames when late: on"]
        direction LR
        a60["60 fps:<br/>each frame shown<br/>for 1 refresh"] -->|3 late frames in a row| a30["30 fps:<br/>each frame shown<br/>for 2 refreshes"]
        a30 -->|frames fit again| a60
    end
    subgraph off["Hold frames when late: off"]
        direction LR
        b60["60 fps:<br/>each frame shown<br/>for 1 refresh"] -->|a late frame| late["shown one<br/>refresh later"]
        late --> b60
    end
```

- **On** (the default for most games): an even 30 fps (or 20) in heavy scenes instead of a mix of 30 and 60.
- **Off:** the game keeps aiming at the chosen rate (60 or 120); a late frame is shown at the next refresh and the next one goes on as usual, so heavy scenes look less even but stay closer to the target on average. At 120 fps, games that step by their target frame rate run in slow motion when frames come late, so leave this **On** there if you notice slowdowns.
- **When to change it:** turn it off if the game often falls to 30 fps although it is only slightly late.

### Performance HUD

Apple's performance overlay shows frame rate, frame and GPU times, and memory. It helps compare settings. Leave it off for play. On iPhone and iPad, switch it on, press **Play** to save the choice, then quit and reopen the app. The saved choice enables the HUD at launch. Switching it off before **Play** hides it for that session and saves the off choice.

### Performance test

On a Mac, a game that has a performance test shows **Run performance test…** on its **Performance test** page, under the window's Advanced heading, and in the app's menu (⇧⌘T). The game opens by itself and plays a fixed route from a copy of a reference save, with the settings the window shows. Do not touch the keyboard or a controller while it runs. The route is a few minutes long (the first start of a new build also prepares its pipelines first). When it ends, a report opens in your browser: your Mac and its settings, then for each part of the route (a segment) the frame rate, the frame time (median, 95th and 99th percentile), the GPU time and the memory use. A segment marked warm-up is shown but is only the game filling its caches. Your own save is not used and your cloud saves are not touched, and the settings you test are not kept as your choices.

The same route and the same settings give nearly the same numbers on every run, so a report is meant to be compared with another one: after a test with the same route and settings, the report shows the change in GPU time against it. Reports are kept in the app's support folder (`perf/reports/<date>/`, with `report.json` for scripts and, for each route, `host.log`: the game's own log lines for that route). `perf/history.jsonl` in the same folder gets one line a test, appended and never rewritten, so a test stays on record after its folder is deleted. All of it stays on your Mac: nothing is sent anywhere. A report warns when the Mac ran on battery, in Low Power Mode or already warm, because those change the numbers.

### Reset to tested defaults

Sets every setting back to the game's tested default (on the Mac, **Reset All** at the foot of the settings window's sidebar); **Play** then forgets your choices, so those defaults apply, and those of later builds too ([Tested defaults](#tested-defaults)). Settings fixed by `Documents/env.txt` stay as the file says.

## The Mac settings window

A Mac app ([A Mac app](development.md#a-mac-app)) shows its settings in a window before the game starts. They are the same settings as on the iPhone, with the same defaults. A sidebar lists the window's pages, and the window opens on the page you looked at last: **Game** (**Quality** first, for a game with presets, then the game's language and the picture settings), **Controls**, **Microphone** and **Saves** (Cloud saves and Save backups), then under an **Advanced** heading the technical pages: **Quality details**, **Performance**, **Mods**, **Performance test** and **Debug shortcuts** (the game window's keys), when the game has them. Each section is one card, its most used settings first. A page whose settings differ from their tested values carries their count in the sidebar, and each such row has a small arrow beside its name that puts it back. The Quality slider on another stop than the tested one counts as one change, whatever number of settings the stop sets, with the same arrow beside **Quality**. **Render scale** shows the picture's size in pixels beside the percentage for the chosen **Console mode**, when the game's profile has it (Breath of the Wild: 1600 × 900 docked, 1280 × 720 handheld at 100 %). The search field at the top of the sidebar (⌘F) finds a setting on any page. **Play** and **Quit** stay at the foot of the window, with the Bowshot version the app was built with, the Ko-fi link and, when there is one, a newer Bowshot. **Reset All**, at the foot of the sidebar, works when a setting differs from its tested value; right after it, the same button is **Undo Reset All** (or ⌘Z) until you change another setting. The window opens where and as large as you left it. Each page has an icon tile in its colour; every page under Advanced shares an indigo tile, and the Quality card has the accent's tint. A long note under a setting shows as its tooltip instead. **Frame-rate counter** and **Touch feedback** are only on the iPhone.

Click **Play** (or press Return) to start the game. **Quit**, ⌘Q or closing the window ends the app without the game. The app remembers your choices for that game, and a game started without the window, from a front end or with the window turned off, uses them too ([Saved choices](frontends.md#saved-choices)). A setting fixed by an `env.txt` or by the program that started the app is shown greyed out.

The window opens at every start. (A Mac where **Show this window at launch** was turned off in an earlier build still starts without it; hold Option while the app opens to see it.) `DM_LAUNCHER=0` in the app's `env.txt` (`~/Library/Application Support/nxnative/<title ID>/env.txt`) or in its environment, or opening it with `open <app> --args --no-launcher`, skips the window; your choices still apply. `DM_SAVED_CHOICES=0` starts with the tested defaults instead.

### Quality

For a game with presets (Bowshot: Ocarina of Time), the window starts with a **Quality** slider of five stops, from the lightest on the left to the best picture on the right. Each stop sets several settings together, **Frame rate** and **Low-memory mode** included, so one move replaces six choices. **Console mode** is still a row of its own. The settings the stops set are together on the **Quality details** page, under the window's Advanced heading, in the order of the table below, and **Frame rate** sits under the slider. A stop name is a button: click it to set that stop. The stop your Mac's memory suits says **Recommended for this Mac**. When they match no stop, the slider says **Custom** and rests on the nearest one; moving the slider or clicking a stop sets all its values again, over your own mix.

| Stop | For | Frame rate | Low-memory mode | Render scale | Texture Memory Saver | Measured |
|---|---|---|---|---|---|---|
| **Lightest** | A weak Mac, battery, heat; a small laptop screen or a window | 30 fps | on | 50 % | on | 17 to 19 W against 31 W; under an 8 GB ballast 28 fps with 80 to 113 ms slowest frames |
| **8 GB Mac** | A Mac with 8 GB; a small laptop screen or a window | 60 fps | on | 50 % | on | The village at 7.6 to 7.9 GB, under an 8 GB cap; under an 8 GB ballast 45 to 55 fps with stalls |
| **Balanced** (the default) | A Mac with 16 GB; a laptop screen | 60 fps | off | 67 % (Potato) | on | The smoothest frames of the finalists (99th percentile 20 ms) |
| **Sharp** | GPU and memory to spare; a laptop screen or a monitor up to 1440p | 60 fps | off | 89 % (720p) | off | Detail 1.82; +1.1 to +1.3 ms of GPU time |
| **Best Picture** | A Mac with memory to spare; a large monitor, a 4K screen or a TV | 60 fps | off | 100 % (Native) | off | +1 ms more, up to 14.2 GB |

The screens in the **For** column are a judgment from the render size against the screen's size (the lower the render, the smaller the screen should be for the picture to stay sharp once scaled up), not a measurement per screen: the tests ran on one MacBook Pro screen in its 2560x1600 mode, none on a monitor or a TV.

Every stop has **Texture filtering** 16x, which costs no measurable GPU time and raises the picture detail from 0.80 to 0.95 against a reference, and **Upscaling** Off: MetalFX on the final image makes the picture sharper but puts grain on hair and fine edges (hair measured at 9.9 against 5.5 without it, one frame of two characters), so turn it on on the **Quality details** page if you prefer sharpness. It helps most on a 4K screen, where the picture is scaled up the most. A Mac with less than 12 GB starts on **8 GB Mac**, any other on **Balanced**, until you have pressed **Play** once: then your stop is kept. **Reset All** goes back to the stop your Mac started on. Each stop but the first is a configuration of [the tests and the ladder of settings](perf-reports/2026-12-02-ocarina-of-time-tests-and-settings-ladder.md); none was measured on a Mac with 8 GB itself, only on a Mac with 18 GB under an 8 GB memory cap and under a ballast.

**Why only two stops use Low-memory mode.** It halves the game's counted memory and keeps the Mac's memory pressure normal, but it makes the slowest frames in the plain slower (28 ms against 19 ms), it needs free disk space (the game stops when the disk has less than 8 GB beyond the files' own need), and the project's notes record unkillable freezes and GPU hangs with it on some 16 GB Macs. A Mac with room for the game gains nothing from it. On a 16 GB Mac with many apps open, turn it on by hand with **Sharp**: under a 5 GB ballast the 720p file-mode run kept 54 fps against 52 fps and a far worse 99th percentile for the default mode at Potato.

The stops are a game's `presets.tsv` ([Quality presets](frontends.md#quality-presets)).

### Display mode

**Window** or **Fullscreen**: how the game's window opens. Ocarina of Time starts in **Fullscreen** (no Quality stop sets it, so a choice of **Window** stays yours). ⌃⌘F or the green button changes it while you play. In an `env.txt`: `DM_FULLSCREEN=1` or `0`.

### Pause in background

Off by default. On, the game stops while another app is in front, its window is minimized or no part of it is on screen, and carries on where it was when you come back: the picture is no longer drawn, the sound is paused and the game's clock stands still, as when the iPhone app goes to the background. It frees the GPU and the battery for the other app. Input is released while it is stopped. It does not free the game's memory: the game keeps what it holds, and macOS may move it out of RAM while another app needs it, so coming back can take a moment on a Mac short of memory. It starts only after the game has drawn its first frames, so the first start's shader preparation goes on while you are elsewhere, and a load screen is paused like the rest. A game that the Mac drives with a time source (the performance test, scripted runs) never pauses. In an `env.txt`: `DM_PAUSE_BG=1`.

### Cloud saves folder

**Choose…** (**Change…** once one is set) picks the iCloud Drive folder the game's save is synced through, the one the iPhone app chose in its launcher's **Cloud saves**, or the game's own folder inside it, named after its title ID ([Cloud saves](#cloud-saves)); **Turn Off** stops it. Off by default. macOS may ask once whether the app may open iCloud Drive; if the game log says `this app may not open iCloud Drive`, allow it in System Settings › Privacy & Security › Files and Folders. In an `env.txt`: `DM_SAVE_SYNC=<folder>`, or `DM_SAVE_SYNC=icloud` for iCloud Drive › nxnative Saves; the window then shows it fixed.


### The View menu

Bowshot, while you play: **Show Performance HUD** (⌥⌘P) shows or hides Apple's Metal Performance HUD over the game (frames a second, GPU time, memory and the frame-time graph) and keeps the choice as [Performance HUD](#performance-hud)'s for the next start. **Increase Render Scale** (⌘=) and **Decrease Render Scale** (⌘-) move the Render scale one step at the next frame (after Native, ⌘= turns on Dynamic resolution, a stop of its own) and keep the new value as your choice for the next start. The settings window lists these shortcuts under **Debug shortcuts**.

## Cloud saves

The Mac app and the iPhone app of one game can share a save through iCloud Drive. Choose the same iCloud Drive folder on both: **Cloud saves** › **Choose…** in the Mac settings window, and **Cloud saves** in the iPhone launcher (any folder, for instance one named **nxnative Saves**). Each game keeps one file there, `<title ID>/save.dmsync`, which holds the whole save.

When the game starts, it brings the save from iCloud Drive in if only that one changed since the last sync; a few seconds after the game saves, it sends its save if only this one changed. The iPhone app also sends when it goes to the background, and the Mac app once the game has quit. If you played on both without the save getting across in between, **Play** asks which save to keep: each with its date and size, since the newer one is not always the one with more progress (a new game saved a minute later is newer). The one you don't pick is kept, as below. Without the settings screen (the Mac's `DM_LAUNCHER=0`), the newer save wins.

A save that is replaced, on the device or in iCloud Drive, is kept first, beside the save in a folder named after it with `-backups` (on the iPhone `save-backups` in the Files app, under the app's name; on the Mac `~/Library/Application Support/nxnative/<title ID>/save-backups`): `<date> local` holds this device's save, `<date> cloud` the one that was in iCloud Drive. The newest 10 of each kind stay, and older ones are removed; other folders you put there are left alone. The same folder also holds the copies taken at each start ([Save backups](#save-backups)).

iCloud Drive takes a moment to carry a file from one device to the other. Quit the game on one device and give it a few seconds before you start it on the other. **Play** waits for the save in iCloud Drive to download, with **Play Without It** to go on at once; without a connection, or when it has not come in a minute, it says so and offers this device's save or another try. The game then plays on with the save it has and sends it later. If the save in iCloud Drive changed meanwhile, the game sends nothing that session, and the next start decides between the two as above. The game log says what came in and what went out (lines starting with `save sync:`).

### Search, changed settings, backups and the controller

**Search settings** (the field at the top of the sidebar, or ⌘F) lists the settings whose label, note, group or options hold every word you type, with the Advanced ones marked; Escape clears it. A setting that is not at its default has a small arrow beside its name that puts it back (also in its context menu). For a setting a Quality stop sets, the default is that stop, the last one the settings were exactly on. **Reset All** sits at the foot of the sidebar. Under **Controller layout**, the window names the controller the Mac sees and the layout it gets; a controller whose buttons are labelled for another layout gets a button to switch. **Save backups** lists the backups below with **Restore…**: the chosen one is put back after a confirmation, and the save you had is first kept in the same folder as `<date> before restore` (the host leaves that name alone). With cloud saves on, the next **Play** compares the restored save with the cloud's and asks which to keep.

## Save backups

Each time the game starts, with or without cloud saves, the save it starts from is cloned to `<date> start` in the same `-backups` folder as above (on the iPhone `save-backups` in the Files app, under the app's name; on the Mac `~/Library/Application Support/nxnative/<title ID>/save-backups`), before the game can write to it. A save the game breaks or a mod then costs at most the session since that start: quit the game and copy the `save` folder (and `save_device`, when there is one) from the backup over the save. A copy is made only when the save changed since the newest one, so starting again without playing adds none, and a first start with no save makes none. Up to 10 start copies stay within a 256 MB total size budget (always keeping at least the newest 1), apart from the 10 `local` and 10 `cloud` backups cloud saves keep, so start copies never push those out. On the iPhone and iPad, `save-backups` is excluded from iCloud and Finder device backups so older copies do not use iCloud backup space (the live `save` folder stays backed up). Set `DM_SAVE_BACKUPS=0` in `env.txt` or the environment to turn start copies off. If a copy cannot be made, the log says so (a line starting with `[RED] save backup:`) and the game starts as usual.

## In-game menu

On the iPhone and iPad the gear at the top centre of the touch controls opens a menu while the game runs; it stays when a controller hides the other controls. It holds **Console mode**, **Picture**, **Rotation** and the **Frame-rate counter**, then **Controller layout** (**2D**, **3D**, and **Tap**, no controls and every touch to the game, in handheld mode), **Touch feedback** and **Game rumble**: the settings that take effect at once. A choice opens to show its options, the current one ticked. The menu's text keeps one size whatever the system text size, so it stays short over the game. A change is remembered as on the settings screen, which shows it at the next start; a setting `Documents/env.txt` fixes is shown, not changed. The other settings need the game to start again, so they are only on the settings screen: close the app fully and open it again.

Console mode changes as on a Switch put in or taken out of its dock. While a TV shows the game it stays **Docked**, and the mode you pick applies when the TV is disconnected. **Docked** removes the Tap layout, as a docked Switch reads no touch screen.

## TV

Connect a TV or monitor by cable, or start Screen Mirroring to an Apple TV or AirPlay TV. The game fills it in 16:9 at up to 1080p and switches to **Docked**; the iPhone or iPad keeps the controls. Disconnect to bring the game back to the device in its earlier mode. AirPlay adds some delay; a cable has almost none.

## Settings in a file

A line like `DM_PRESENT_SNAP=0` in `Documents/env.txt` (in the Files app, under the app's name) sets a setting from the file: the settings screen shows it greyed out, and the file wins over your choice and the game's default. Fully close and reopen the app after editing the file. The variables:

| Setting | Variable | Values |
|---|---|---|
| Frame rate | `DM_FPS_TARGET` | `30`, `40` (Ocarina of Time, a 120 Hz screen), `60`, `120` (games with `fps_max 120`) |
| Render scale | `DM_RENDER_SCALE` | `0.5` to `1.0` (another game: to `3.0`) |
| Console mode | `DM_OPMODE` | `1` docked, `0` handheld |
| Game language | `DM_LANG` | a language code, such as `ja` |
| Display mode (Mac) | `DM_FULLSCREEN` | `1` fullscreen, `0` a window |
| Pause in background (Mac) | `DM_PAUSE_BG` | `1` pauses the game while the app is not in front, `0` keeps it running |
| Stick range (Mac) | `DM_STICK_RANGE` | `0.7` to `1`: the share of a stick's travel that counts as a full push; `1` leaves the sticks as they are |
| Invert aiming (Mac) | `DM_INVERT_AIM_X`, `DM_INVERT_AIM_Y` | `1` turns that axis of the right stick the other way while ZR is held |
| Cloud saves folder (Mac) | `DM_SAVE_SYNC` | a folder; `icloud`: iCloud Drive › nxnative Saves; `0`: off |
| Start save backups | `DM_SAVE_BACKUPS` | `0`: off (on by default: keeps up to 10 / 256 MB in `<save>-backups/<date> start`) |
| Picture | `DM_PICTURE_FIT` | `fit` 16:9 with black bars, `fill` covers the screen (or Mac window), cropped |
| Picture shape | `DM_SCREEN_ASPECT` | On builds with screen-shape stubs, `auto` the app window's own shape where it is taller than 16:9 (iPad 4:3, iPhone Duo 1.43:1), else 16:9 (iOS only); `1.6` MacBook (16:10, Mac only); `1.43` the iPhone Duo's shape (offered on iOS only), `0` 16:9 |
| Rotation (iPhone and iPad) | `DM_ROTATION` | `auto` as the device turns, `landscape`, `portrait` |
| Frame-rate counter | `DM_SHOW_FPS` | `1`, `0` |
| Touch feedback | `DM_TOUCH_HAPTICS` | `1`, `0` |
| Game rumble | `DM_RUMBLE` | `1`, `0` |
| Rumble strength | `DM_RUMBLE_GAIN` | `0` to `3` |
| Rumble cutoff | `DM_RUMBLE_MIN` | `0` to `0.9` |
| Press a button to join | `DM_PAD_PRESS_TO_JOIN` | `1`, `0` |
| Controller layout | `DM_PAD_LAYOUT` | `switch`, `xbox`, `playstation`, `auto` |
| Upscaling | `DM_PRESENT_UPSCALE` | `off`, `metalfx` |
| Game's upscaler | `DM_UPSCALER` | `game`, `metalfx` |
| HDR | `DM_HDR` | `0` Off, `1` BT.2446, `2` Game's HDR |
| Texture filtering (Mac, NVN) | `DM_NVN_ANISO` | `0` game default, or `2` to `16` |
| Frame buffering | `DM_PRESENT_SNAP` | `1`, `0` |
| Metal 4 pipelines | `DM_PSO_MTL4` | `1`, `0` |
| Pipeline prebuild | `DM_PSO_PREBUILD` | `1`, `0` |
| Encode thread | `DM_NVN_ENC_THREAD` | `1`, `0` |
| Hold frames when late | `DM_FPS_HOLD` | `on`, `off` |
| Performance HUD | `DM_METAL_HUD` | `1`, `0` |

`DM_LAUNCHER=0` skips the settings screen; the choices you saved there still apply. `DM_SAVED_CHOICES=0` starts with the tested defaults and keeps your saved choices for later. How the settings are listed for each game: [dm/games/settings.tsv](../dm/games/settings.tsv).
