// Mac keyboard map vocabulary and defaults (front_mac.m). The launcher's Keyboard section (dm/mac/KeyMap.swift) carries the same tables, and
// dm/tools/tests/test_kbd_map.py fails when the two differ: change both.
//
// A key is a macOS virtual key code, which names a position on the keyboard, not a letter: the same key on QWERTY, AZERTY, QWERTZ or Dvorak, so a map
// written here holds for every layout the Mac is set to. The names below are the positions of a US keyboard (W is the key that reads Z on an AZERTY keyboard);
// the launcher shows each key as the layout in use prints it. Letters, digits, Return, Tab, Space, Escape and the arrows sit at the same codes on ANSI, ISO and JIS
// keyboards. A key without a name is written #<code>.
#pragma once

#define KBD_MOUSE_CODE 256   // a mouse button's code: 256 left, 257 right, 258 middle (the map reads them while the mouse is the camera)

// Actions 0 to 15 are the buttons' bits (DM_BTN_* order), then the left stick, the right stick and the shake
enum { KA_LUP = 16, KA_LLEFT, KA_LDOWN, KA_LRIGHT, KA_RUP, KA_RLEFT, KA_RDOWN, KA_RRIGHT, KA_SHAKE, KA_COUNT };
static const char *const k_act_names[KA_COUNT] = {
    "A", "B", "X", "Y", "LS", "RS", "L", "R", "ZL", "ZR", "PLUS", "MINUS", "LEFT", "UP", "RIGHT", "DOWN",
    "LUP", "LLEFT", "LDOWN", "LRIGHT", "RUP", "RLEFT", "RDOWN", "RRIGHT", "SHAKE",
};

// What the in-game key window (front_mac_keys.h) shows for each action: its title and what it does in Ocarina of Time as the game's Basic Controls screen words it ("" for none).
// The launcher's copies (KeyTables.actionTitles and actionRoles in dm/mac/KeyMap.swift) must agree: test_kbd_map.py
static const char *const k_act_titles[KA_COUNT] = {
    "A", "B", "X", "Y", "Left stick press", "Right stick press", "L", "R", "ZL (Z-targeting)", "ZR", "+ (Plus)", "\xE2\x88\x92 (Minus)", "D-pad left", "D-pad up", "D-pad right", "D-pad down",
    "Move up", "Move left", "Move down", "Move right", "Camera up", "Camera left", "Camera down", "Camera right", "Shake the controller",
};
static const char *const k_act_roles[KA_COUNT] = {
    "Actions; Dash (Hold)", "Put Away", "Jump", "Attack", "", "Reset Camera (Press)", "Quick Select Items", "Quick Select Items", "Target", "Use Item", "Open Menu", "Open Map",
    "Play Ocarina", "Equip Accessory", "Talk to Navi", "Equip Boots", "", "", "", "", "", "", "", "", "",
};

// The shake stays valid in DM_KBD_MAP but is not offered in the key window (the game does not read a shake)
static inline int k_act_shown(int act) { return act != KA_SHAKE; }
// The groups of the key window and of the launcher's list (KeyTables.groups in dm/mac/KeyMap.swift: the same titles and order, test_kbd_map.py); the shake is not in one
#define KG_COUNT 7
static const struct { const char *title; int n; int acts[5]; } k_groups[KG_COUNT] = {
    {"Movement", 4, {KA_LUP, KA_LLEFT, KA_LDOWN, KA_LRIGHT}},
    {"Camera", 5, {KA_RUP, KA_RLEFT, KA_RDOWN, KA_RRIGHT, 5}},
    {"Action buttons", 4, {0, 1, 2, 3}},
    {"Triggers", 4, {6, 7, 8, 9}},
    {"Menus", 2, {10, 11}},
    {"D-pad", 4, {12, 13, 14, 15}},
    {"Left stick", 1, {4}},
};
// The order of the key lists: the left stick, the camera, then the buttons
static inline int k_act_at(int i) { return i < 8 ? KA_LUP + i : i < 24 ? i - 8 : -1; }

static const struct { const char *name; unsigned short code; } k_key_names[] = {
    {"A", 0}, {"S", 1}, {"D", 2}, {"F", 3}, {"H", 4}, {"G", 5}, {"Z", 6}, {"X", 7}, {"C", 8}, {"V", 9}, {"B", 11}, {"Q", 12}, {"W", 13}, {"E", 14}, {"R", 15},
    {"Y", 16}, {"T", 17}, {"1", 18}, {"2", 19}, {"3", 20}, {"4", 21}, {"6", 22}, {"5", 23}, {"=", 24}, {"9", 25}, {"7", 26}, {"-", 27}, {"8", 28}, {"0", 29},
    {"]", 30}, {"O", 31}, {"U", 32}, {"[", 33}, {"I", 34}, {"P", 35}, {"RETURN", 36}, {"L", 37}, {"J", 38}, {"'", 39}, {"K", 40}, {";", 41}, {"\\", 42},
    {",", 43}, {"/", 44}, {"N", 45}, {"M", 46}, {".", 47}, {"TAB", 48}, {"SPACE", 49}, {"`", 50}, {"DELETE", 51}, {"ESC", 53},
    {"LSHIFT", 56}, {"LOPTION", 58}, {"LCTRL", 59}, {"RSHIFT", 60}, {"ROPTION", 61}, {"RCTRL", 62},
    {"LEFT", 123}, {"RIGHT", 124}, {"DOWN", 125}, {"UP", 126},
    {"MOUSE1", 256}, {"MOUSE2", 257}, {"MOUSE3", 258},
};

// TOPLEFT in the default is the key above Tab, whose code depends on the keyboard: front_mac.m kbd_default() writes it as #10 on an ISO keyboard (the key left of 1: @ on a French one) and #50 on an ANSI or JIS one (`).
// The map in use while the game is played with the keyboard and mouse (DM_KBD_MAP rewrites it): the left hand moves and holds the buttons, the three mouse buttons are Y (attack), ZL (Z-targeting) and the camera reset, the arrow keys are the D-pad, the key above Tab is + and I J K L turn the camera
// with the mouse. With a gamepad the keyboard is not read.
#define DM_KBD_DEFAULT "A=LSHIFT,B=R,X=SPACE,Y=MOUSE1,LS=LCTRL,RS=MOUSE3,L=Q,R=F,ZL=MOUSE2,ZR=E,PLUS=TOPLEFT,MINUS=TAB,LEFT=LEFT,UP=UP,RIGHT=RIGHT,DOWN=DOWN,LUP=W,LLEFT=A,LDOWN=S,LRIGHT=D,RUP=I,RLEFT=J,RDOWN=K,RRIGHT=L"
