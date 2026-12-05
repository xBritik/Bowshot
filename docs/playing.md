# Playing

How to build and install a game: [README](../README.md).

- **Settings:** a screen before the game starts sets frame rate, resolution, docked or handheld mode, language, rumble and more. Tap **Play**; your choices are remembered. What each one does: [Settings](settings.md).
- **Saves and logs** are in the Files app, under the game's name: `save/` and `log.txt` (the previous run is `log.prev.txt`). When something goes wrong, send `log.txt`.
- **Reinstalling:** some sideloading tools give a reinstalled app a new data folder. Copy `save/` and `pso_user.tsv` over from the old one to keep your progress.

## Touch controls

The gear at the top centre opens the in-game menu: **Controller layout** switches between **2D** and **3D** (and **Tap**, every touch to the game, in handheld mode), and the settings that take effect at once are there too, such as **Picture**, **Console mode** and **Game rumble** ([In-game menu](settings.md#in-game-menu)). The app remembers your choices. Wonder, Engage, Dread, 13 Sentinels, Link's Awakening, another game, another game, another game, Octopath Traveler 0, another game, another game, another game, another game, another game, another game, another game, another game, another game, another game, another game and another game start in 2D, the other games in 3D (another game's quick save is R3, in the 3D layout).

In 3D, the right stick (the camera in most games) is not drawn: swipe on the right third of the screen, starting anywhere off the buttons. In another game and another game, other touches outside the controls move the pointer; in another game they touch the game's screen (touch blocks, stun enemies), and in another game too (its menus and activities).

A connected game controller hides the touch controls, all but the gear, and keeps every button.

In portrait (an iPad, an iPhone Duo's inner screen) the picture sits above the controls; so it does on a Duo half folded, the picture on the upper half. An iPad game also runs in a window of any size (Stage Manager).

## Rumble

Game vibration uses the iPhone's haptic engine or a compatible connected controller. Controllers with separate left/right haptic outputs keep those effects separate. The settings screen's **Game rumble** and **Rumble strength** control it independently of **Touch feedback**. Phone rumble approximates the Switch's effects; physical feel and controller compatibility still need device testing.

## Motion (gyro)

A controller that supplies gyro data through Apple's controller support (DualSense, DualShock 4) drives the game's motion controls, on the Mac and the iPhone: aiming and tilt puzzles in games that read the controller's motion, such as Breath of the Wild with its Motion Controls option on. A controller without one (Backbone One, Razer Kishi and other controllers the phone mounts in) uses the iPhone's own gyro, as a Switch in handheld. Motion follows the controller in docked mode, the default.

`DM_PHONE_MOTION=0` in `Documents/env.txt` stops the phone's gyro, `DM_MOTION=0` all motion. If motion misbehaves, pack with `--no-motion` (`MOTION = False` in Spyder) for an app without it; `DM_MOTION=1` in `Documents/env.txt` turns it back on.

Joy-Con 2 and Pro Controller 2 gyro come over Bluetooth LE ([Switch 2 controllers](#switch-2-controllers-mac)). On the Mac, nxnative reads a single Switch Pro Controller's, DualShock 4's (over Bluetooth), or 8BitDo Ultimate 2 Wireless's (over Bluetooth, firmware 1.03+) gyro from its own HID reports when GameController provides no usable motion. It also reads gyro reports from identical Pro Controllers over USB when it assigns each one its own player slot. When multiple controllers of the same model connect over Bluetooth, nxnative falls back to GameController motion because it cannot match each HID stream to its player ([controller routing details](reference/services.md#switch-pro-controller-advertises-motion-but-sends-zeroes)). Set `DM_MOTION_HID=0` in the app's `env.txt` (`~/Library/Application Support/nxnative/<title ID>/env.txt`) to disable HID motion in both cases.

**Shaking.** Shake the iPhone to shake the controller, in games that read its motion: another game's motion moves (such as the cap throw on a shake) need it, and Odyssey only takes them in its default docked mode. A light bump does not count; a sharp flick of the phone does.

**Controllers without a gyro (Mac).** In the game window, choose **Controls → Right Stick Motion** or press **⌘⇧G**. With the mode on, player 1's right stick turns the virtual controller. A small push turns it slowly, a full push can flip a maze over, and releasing the stick holds the angle. Turn the mode off to use the right stick for the camera again. The mode is off at launch unless `DM_STICK_MOTION=1` is set.

## Game language

English by default. Pick another when packing with `--language` (`-l`), by code or by name: `-l ja`, `-l zh-Hans`, `-l French` (`LANGUAGE` in Spyder). It must be one the game has; the script prints the game's languages and stops on one it lacks. To change it without rebuilding, pick another on the settings screen.

## Settings in a file

Lines like `DM_OPMODE=0` (handheld mode: lower resolution, higher frame rate) in `Documents/env.txt` win over the settings screen, which then shows them greyed out ([the full list](settings.md#settings-in-a-file)). `DM_FPS_TARGET=30` keeps Breath of the Wild, Tears of the Kingdom, Octopath Traveler 0 and Octopath Traveler II at their original 30 fps, which saves battery; `DM_PRESENT_INTERVAL=game` does the same for another game. `DM_SHOW_FPS=1` shows the frame rate at the top left (`--show-fps` when packing turns it on from the start). `DM_LAUNCHER=0` skips the settings screen.

## Miis and console files

Mii heads and your own Miis come from your console, not from this project. Copy them from your own console into a `system` folder: `Documents/system` on iPhone and iPad, `~/Library/Application Support/nxnative/system` on the Mac (shared by every game):

- `sysdata/<system data ID>/`: a system data archive's files, for example `sysdata/0100000000000802/` (the Switch's Mii heads) or `sysdata/0400000000000849/` (a Switch 2 game's);
- `save/8000000000000030/MiiDatabase.dat`: your console's Miis, listed before the six default ones. The file is only read.

Without them, Miis have no heads, and only the six default Miis are listed ([details](reference/services.md#a-consoles-own-mii-database-and-system-data)). When a game asks you to make a Mii, it gets the default Mii, kept in `system/host/` for every game ([details](reference/services.md#a-mii-made-in-the-editors-place)).

## On the Mac

A Mac app shows the game's settings in a window before the game starts ([The Mac settings window](settings.md#the-mac-settings-window)). Its `env.txt` is `~/Library/Application Support/nxnative/<title ID>/env.txt`, and its log is `~/Library/Logs/nxnative/<title ID>.log`. [NX2Apple](https://github.com/LNPANDY/NX2Apple)'s library can also start it with the settings you pick there.

### Keyboard and mouse (Mac)

With **Play with** set to **Keyboard and mouse** (a gamepad is played otherwise), the keyboard plays as player 1. A key is a **position** on the keyboard, not a letter: the map below holds on QWERTY, AZERTY, QWERTZ, Dvorak and the other layouts, and on ANSI, ISO and JIS keyboards, and the launcher shows each key as your layout prints it (the key written W below reads Z on a French keyboard, so the left hand moves with ZQSD there). The names in this page are the positions of a US keyboard.

| Action | Key |
|---|---|
| Left stick | **W A S D** (Z Q S D on an AZERTY keyboard) |
| Right stick (camera) | the mouse, or **I J K L** |
| D-pad | **arrow keys** |
| Y (attack) | left click |
| B | **R** |
| A (actions, dash when held) | **Left Shift** |
| X (jump) | **Space** |
| ZL (Z-targeting) | right click |
| ZR | **E** |
| L, R | **Q**, **F** (the keys at the same places as A and F on an AZERTY keyboard: the key written Q here reads A there) |
| Left stick press | **Left Control** |
| Right stick press (reset the camera) | middle click |
| + | the key above **Tab** (**@** on a French keyboard, **`** on a US one) |
| − | **Tab** |

In Ocarina of Time the game's button pictures (the controller screen's prompts, the ocarina and item prompts, the icons in the text) show the keys of your map as it is when the game starts, the launcher's changes included (by default **Shift**, **R**, **Space**, a mouse button, **Q** (**A** on an AZERTY keyboard) and the others). A key without a picture of its own (one the library does not draw) keeps the Switch picture, and the sticks, the D-pad and the camera keys have none. The pictures follow the mode and the keys at the start of the game: a change made in the **Keyboard Map** window in play does not redraw them, they change at the next start. The left hand has the movement and the buttons, the right hand stays on the mouse (a trackpad has no middle click: give the camera reset a key). The keyboard is read only in this mode: with a gamepad it does nothing. A key held when the mode turns on or off is released.

**Remap the keys in the launcher.** Under **Controls**, with **Play with** on **Keyboard and mouse**, click **Set key** (or **Change key**) beside an action and press the key (a Shift, Control or Option key, or the middle mouse button, works too), or give it a mouse button with the mouse icon. Each action has one key; a key another action already has is refused with a warning under the action, so take it off that one first. The cross removes a key and **Reset** goes back to the defaults. The choice applies at Play, and the list follows a change of the Mac's keyboard layout while the window is open. An env file that sets `DM_KBD_MAP` wins over the list.

**Remap the keys in play.** **Controls, Keyboard Map…** (⌥⌘K) opens the same list in the game: **Change Key** and press the key, **Mouse** for a mouse button, the cross to remove one. A change applies at once and is kept, so the launcher shows it and the next start uses it; where an env file sets `DM_KBD_MAP`, the change is written into your `env.txt`, so that file does not undo it (a `DM_KBD_MAP` set by the way the game was launched is the exception: the change lasts until the game ends). The game pauses while the window is in front.

**Remap the keys in a file.** `DM_KBD_MAP=` in `env.txt` takes `NAME=KEY` entries separated by commas, for example `DM_KBD_MAP=A=K,B=J,LUP=UP,LLEFT=LEFT,LDOWN=DOWN,LRIGHT=RIGHT` (the arrow keys move, J and K swap). The names are the buttons `A B X Y LS RS L R ZL ZR PLUS MINUS LEFT UP RIGHT DOWN`, the left stick `LUP LLEFT LDOWN LRIGHT`, the right stick `RUP RLEFT RDOWN RRIGHT` (I J K L by default) and `SHAKE` (not mapped, and the key lists do not offer it: the game does not read a shake). A key is written by its position on a US keyboard: a letter, a digit, a punctuation key, `RETURN TAB SPACE ESC DELETE UP DOWN LEFT RIGHT`, `LSHIFT RSHIFT LCTRL RCTRL LOPTION ROPTION`, a mouse button (`MOUSE1` left, `MOUSE2` right, `MOUSE3` middle), or `#<virtual key code>`. `NONE` leaves an action without a key. The first entry for a name drops its default keys, more entries add keys, and a key you give leaves the name that had it. The log says which variable set a map and names any entry it could not read.

**Keyboard and mouse, or a gamepad.** Set **Play with** to **Keyboard and mouse** in the settings (or **Controls, Keyboard and Mouse**, ⌥⌘M, in play) to play with the keyboard and mouse; leave it on **Gamepad** to play with one, and the keyboard is then not read. In this mode the mouse is the right stick: the pointer is held and hidden in the game window, and moving the mouse turns the camera as long as it moves, as a stick pushed that far. **Mouse sensitivity** sets how far it turns, and **Invert mouse vertical** turns the up and down around. The mouse buttons are keys of the map (left click ZL, right click B, middle click ZR by default) and do not touch the screen. Turn it off with ⌥⌘M, or switch to another window, to get the pointer back. Hold **⌘** to get the pointer back at any time, to click the menu bar or another window: let go and the game takes it again at the middle of its window (the keyboard and mouse do nothing in the game while ⌘ is held).

**Match the labels on an Xbox controller.** By default, the game uses Switch button positions, so the Xbox pad's right-hand B presses the game's A. To use the printed Xbox letters in play, connect the controller, open **System Settings → Game Controllers**, and select the controller. In its button settings, map **A to B**, **B to A**, **X to Y** and **Y to X**. Leave the other buttons on **Standard**. Changing the controller's default mapping can affect other apps. The Home quit prompt reads macOS's A and B directly, so its buttons may differ from the game's. [Apple's controller settings guide](https://support.apple.com/en-us/111099)

A controller macOS pairs but Apple's controller support does not list, such as an 8BitDo in its own mode (Ultimate 2C Wireless over Bluetooth), is read as a raw HID gamepad, with full analog sticks: it becomes a player at its first button press (a device that only declares a gamepad, such as a keyboard receiver, never presses one and so takes no player), and the log says `controller '<name>' (HID) connected: press a button to play`, then `a button pressed: player N`. The press that joins also reaches the game. A pad Apple's support says it will list gets two seconds to appear there first, so it is never read twice (an Xbox, PlayStation or Nintendo controller is always left to Apple's support); if it never appears, it is read as HID after that wait, and the log says so. Raw HID pads usually use 8BitDo's numbering. The HORI Taiko Drum for Switch (USB `0f0d:00f0`) and the PDP Wired Fight Pad Pro for Switch (USB `0e6f:0185`) use the Switch wired HID button map, which the log identifies. `DM_HID_MAP=A=1,B=2,X=4,Y=5` in `env.txt` moves them (here: the printed letters instead of the positions), `DM_HID_LOG=1` logs the number of each button pressed, and `DM_HID_PADS=0` turns this off.

A wired Xbox One or Xbox 360 controller from another maker than Microsoft, such as a PDP Wired Controller or Turtle Beach REACT-R, has no macOS driver: macOS sees it on USB, but Apple's controller support never lists it. The game reads it itself: it configures and opens the pad over USB (`Xbox One` pads are powered on so their light comes on), and the pad is a player from its connection; the log says `controller '<name>' (USB, Xbox One|Xbox 360, …): no macOS driver has it: read here`, then `(USB) connected: player N`. Its buttons go by position, as an Xbox controller's do through Apple's support, and an Xbox One pad's Xbox button is Home. Vibration, player lights and (for Xbox 360) the Guide button are not read yet. Only one app can read such a pad at a time, and a pad macOS's own Xbox driver takes (Microsoft's) is left to it. `DM_GIP_PADS=0` (Xbox One) and `DM_XUSB=0` (Xbox 360) in `env.txt` turn these off.

Two identical controllers that Apple's controller support lists as one, such as two Pro Controllers over USB, are each a player of their own: after 3 seconds the log says `GameController lists 1 of 2`, and each takes a player, by USB port. They have no vibration, player lights or Home button to quit. `DM_PAD_IDENTICAL=0` in `env.txt` turns this off.

By default, an Xbox, DualShock 4 or DualSense controller follows the Switch's button **positions** (so the right button is **A** and the bottom button is **B**). Setting **Controller layout** in the launcher to **Xbox** or **PlayStation** (`DM_PAD_LAYOUT=xbox` or `DM_PAD_LAYOUT=playstation` in `env.txt`) switches to your controller's printed labels (Cross / **A** bottom, Circle / **B** right, Square / **X** left, Triangle / **Y** top) and swaps the shared-font button icons (`LB`/`RB`/`LT`/`RT` or `L1`/`R1`/`L2`/`R2` and face symbols) as well as any per-layout RomFS texture overlay (`overlay_<layout>`). **Automatic** (`DM_PAD_LAYOUT=auto`, Mac) reads the controller instead: a PlayStation pad gets PlayStation icons, an Xbox or other pad Xbox icons, a Nintendo pad the Switch's, and every pad uses its printed labels. The first controller found decides, once, when the game starts (the log says `pad layout auto at start:`), or, with none connected then, the first one that connects; a controller of another kind connected later, or one that leaves, changes nothing, because the icons are loaded with the first. With no controller known, the game plays as with the Switch layout. On top of that, `DM_PAD_MAP=L=ZL,ZL=L,R=ZR,ZR=R` remaps or unbinds (`LS=`) individual Switch buttons on any GameController or raw HID gamepad (names `A B X Y LS RS L R ZL ZR PLUS MINUS LEFT UP RIGHT DOWN`).

A controller with player lights (a Switch Pro Controller, a DualSense) shows its player number on the Mac and on iOS: players 1 to 4 light their own, and the log says `controller '<name>': player lights N`. Apple's controller support has player indices only for players 1 to 4, so players 5 to 8 and controllers with no player have their player index cleared (checked on the Mac with a Switch Pro Controller; iOS device confirmation still open).

On the Mac, if a single Switch Pro-compatible controller has a thumbstick that stays at zero in Apple's controller support while its raw HID report `0x30` moves, nxnative automatically switches that stick to the passive HID reader after a brief tilt while keeping buttons, vibration, motion and any working stick on GameController ([details](reference/services.md#switch-pro-controller-stick-stays-zero-in-gamecontroller)). Set `DM_PRO_STICKS=0` in `env.txt` to disable this fallback.

With [Press a button to join](settings.md#press-a-button-to-join) on in the settings (`DM_PAD_PRESS_TO_JOIN=1` in `env.txt`), on the Mac and on iOS, a controller becomes a player only when one of its buttons is pressed, as the lowest player free: the players choose their order and how many play, over Bluetooth or USB, identical pads included, and a controller connected while the game runs joins at its first press. The log says `press a button to play`, then `a button pressed: player N`. The press that joins also reaches the game. When a game asks for more players than it sees, a prompt over the game says how many are wanted and joined and waits for the others: a controller that presses a button (or connects, with the setting off) joins, A finishes once enough are in, and B or Escape closes it, as on a Switch.

To quit with a controller, hold its Home button (the logo button on an Xbox or PlayStation controller) for 2 seconds, then press A to quit or B to go back to the game. Quitting this way is the same as ⌘Q: progress the game has not saved is lost. If holding Home opens the Games app instead, macOS keeps the Home button for itself: its controller settings for the Home button decide whether apps may use it. `DM_HOME_QUIT=0` in `env.txt` turns the hold off.

### Switch 2 controllers (Mac)

Joy-Con 2 and the Pro Controller 2 do not appear in macOS's Bluetooth settings: they speak Nintendo's own Bluetooth LE protocol. Turn on **Switch 2 controllers** in the game's settings window ([Switch 2 controllers](settings.md#switch-2-controllers)), then:

1. **Pair a controller once, in the game.** While the game runs, hold the controller's small Sync button until its player lights sweep. The game pairs it and it plays; the log says `paired with this Mac`. A controller paired this way forgets the console it was paired with: pair it there again to use it with one.
2. **From then on, press any button on it** while a game with the setting on is running: it wakes and connects, no Sync needed. A controller woken for a Switch 2 nearby is left alone.

**Third-party Joy-Con 2s.** Some replacements that advertise as Joy-Con 2s take commands only the way the console sends them (a NYXI Hyperion 3). The game notices within about two seconds of the connection and talks to them that way: buttons, sticks, motion, rumble and pairing all work, and the log says `commands go to the vibration + command channel`. Their stick uses typical calibration ([details](reference/services.md#a-third-party-joy-con-2-that-answers-only-on-the-consoles-command-channel)).

**Pairs and singles.** A left and a right Joy-Con 2 that connect play together as one pair. To make one of a pair a player of its own, held sideways, hold its **SL and SR** (the small rail buttons) for three seconds; to pair two single Joy-Cons again, hold **L** on the left one and **R** on the right one together for three seconds. The player lights show the new player numbers. A game that asks for more players than there are controllers splits a pair itself, as on a Switch (another game's two-player screen). The game sees Joy-Cons as Joy-Cons: a pair is a dual controller with a sensor in each Joy-Con, a single one a sideways Joy-Con with its own sensor and rail buttons; a game that knows no Joy-Cons reads them as a Pro Controller. The gyro works, and so does rumble: each Joy-Con of a pair plays its side, a Joy-Con alone plays both, and **Game rumble**, **Rumble strength** and **Rumble cutoff** apply. Hold **Home** for two seconds for the quit prompt, as on other controllers. Each game app asks for Bluetooth access once. An app packed again asks again: macOS ties the answer to the app's signature, and the NSP script signs each build anew, so the same bundle ID does not carry it over. Not yet: the Joy-Con 2's mouse sensor. On a Pro Controller 2, pairing, every button, the sticks and Home are checked, and its rumble is [another game](../dm/games/<title ID>/README.md#controller-rumble); its gyro scale and axes are borrowed from the Joy-Con 2 and the Pro Controller, not measured on it.

The mouse pointer hides when you press a key or a controller button, or move a stick, while it is over the game picture. Moving the mouse shows it again, as does switching to another window or app.

### Switch 2 controllers (iPhone and iPad)

The same setting, **Switch 2 controllers**, plays Joy-Con 2 and the Pro Controller 2 on iPhone and iPad. iOS does not give an app the device's own Bluetooth address, which a controller needs to wake toward it, so a controller is used without pairing: **hold its Sync button after each start of the game**, until its player lights sweep. A press of a button alone does not connect it. The rest (pairs and singles, rumble, motion) is the Mac's code, and the touch controls hide while a controller is connected.

## Mods

Replacement game files from the player, served over the game's own while they are on. A mod is a folder under `~/Library/Application Support/nxnative/<title ID>/mods/<name>/` with the game's files in a `romfs` folder inside it, laid out as on a Switch (`romfs/Actor/...`). The **Mods** section of the settings window imports a `.zip` or a folder (every `romfs` folder found at any depth becomes a mod, named after the folder around it), lists the installed mods with a switch each, moves them up or down and deletes them. When two mods change the same file, the one higher in the list is used. Mods load when you press Play, over the app's own amiibo files and under no other change to the game.

A mod file bigger than the game file it replaces needs room in the game's resource size table: the host raises that entry in a copy it writes under `mods/.merged` (`dm/host/mods.h`), from the table the build stored (`scripts/oot_mods_rstb.py`; the app has none when the game's files are an extracted folder, and the mod is then served without a raised entry). A mod that ships its own table (`romfs/System/Resource/*.rsizetable.zs`) has every entry of it merged into that copy, the larger value winning, so its new files and the files inside its archives get the room it asks for. With a mod on, the game reads no buttons, sticks or touches for its first 660 presented frames (`mod_input_hold` in the game's profile, `DM_MOD_INPUT_HOLD` overrides, `0` turns it off): a mod's piece of Link that the game sets up earlier is never drawn that session, and a save loads only after the hold. Without mods there is no hold. Made on the Mac from kid-with-sword-remake's host work, and checked in play with PlayableZelda.

## Shaders on first sight

Short stutters the first time a new scene appears are normal: the app compiles graphics for it once and remembers them for the next launch. What it remembered, and what the game's list names, is built before the game starts, behind "Preparing shaders" and a progress bar when that takes more than half a second.

If an NVN game compiles a shader during play and the log says its key is missing from the shader map, run it with `DM_GLSLC_CAPTURE` pointing to a separate folder. For the Mac development run, add `DM_GLSLC_CAPTURE=glslc_play` to the printed run command's environment. On iPhone or iPad, put `DM_GLSLC_CAPTURE=glslc_play` in the app's `Documents/env.txt` and copy `Documents/glslc_play` back from the device after playing the affected scene. Quit the game, then rebuild the same game version with `--glslc-play DIR`, giving the folder that holds the `.glslc` files. [Shaders compiled after boot](reference/shaders.md#shaders-compiled-after-boot)
