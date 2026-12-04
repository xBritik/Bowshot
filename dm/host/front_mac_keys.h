// The in-game window that remaps the keyboard and mouse keys (Controls > Keyboard Map...): the same rows as the launcher's Keyboard and mouse tab (dm/mac/KeyMap.swift), one key
// for each action, a key another action has refused with a warning under the action, a light "No key" mark where an action has none. A change applies at once (g_keymap, front_mac.m)
// and is saved as the launcher saves its own (the "keys.map" default of this app, in the form DM_KBD_MAP takes), so the launcher shows it and the next start keeps it.
// Included by front_mac.m after the keymap (keymap_add, keymap_apply); the host is built with ARC.
#pragma once
#import <Carbon/Carbon.h>

// A key's name as the keyboard layout in use prints it (the Y key reads Z on a French keyboard); the keys without a letter by their names
static NSString *keys_label(int code) {
    static NSDictionary<NSNumber *, NSString *> *special;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        special = @{@36: @"Return", @48: @"Tab", @49: @"Space", @51: @"Delete", @53: @"Esc", @56: @"Left Shift", @60: @"Right Shift", @58: @"Left Option", @61: @"Right Option",
                    @59: @"Left Control", @62: @"Right Control", @123: @"←", @124: @"→", @125: @"↓", @126: @"↑",
                    @122: @"F1", @120: @"F2", @99: @"F3", @118: @"F4", @96: @"F5", @97: @"F6", @98: @"F7", @100: @"F8", @101: @"F9", @109: @"F10", @103: @"F11", @111: @"F12",
                    @(KBD_MOUSE_CODE): @"Left click", @(KBD_MOUSE_CODE + 1): @"Right click", @(KBD_MOUSE_CODE + 2): @"Middle click"};
    });
    NSString *named = special[@(code)];
    if (named) return named;
    TISInputSourceRef src = TISCopyCurrentKeyboardLayoutInputSource();
    if (src && !TISGetInputSourceProperty(src, kTISPropertyUnicodeKeyLayoutData)) { CFRelease(src); src = TISCopyCurrentASCIICapableKeyboardLayoutInputSource(); }   // an input method has no layout of its own
    CFDataRef data = src ? (CFDataRef)TISGetInputSourceProperty(src, kTISPropertyUnicodeKeyLayoutData) : NULL;
    NSString *out = nil;
    if (data) {
        CGEventSourceRef es = CGEventSourceCreate(kCGEventSourceStateHIDSystemState);
        UInt32 kbtype = es ? CGEventSourceGetKeyboardType(es) : 0, dead = 0; UniCharCount len = 0; UniChar chars[4];   // ANSI, ISO or JIS: a few keys print differently
        if (es) CFRelease(es);
        if (UCKeyTranslate((const UCKeyboardLayout *)CFDataGetBytePtr(data), (UInt16)code, kUCKeyActionDisplay, 0, kbtype, kUCKeyTranslateNoDeadKeysBit, &dead, 4, &len, chars) == noErr && len > 0)
            out = [[[NSString stringWithCharacters:chars length:len] uppercaseString] stringByTrimmingCharactersInSet:NSCharacterSet.controlCharacterSet];
    }
    if (src) CFRelease(src);
    return out.length ? out : [NSString stringWithFormat:@"Key %d", code];
}

static int keys_of(int act) { for (int i = 0; i < g_keymap_n; i++) if (g_keymap[i].act == act) return g_keymap[i].code; return -1; }   // the action's key, -1 for none
static int keys_holder(int code, int except) { for (int i = 0; i < g_keymap_n; i++) if (g_keymap[i].code == code && g_keymap[i].act != except) return g_keymap[i].act; return -1; }
static void keys_drop(int act) { int k = 0; for (int i = 0; i < g_keymap_n; i++) if (g_keymap[i].act != act) g_keymap[k++] = g_keymap[i]; g_keymap_n = k; }
static void keys_save(void) {   // every action as NAME=#code or NAME=NONE, as KeyMap.text in the launcher writes it
    NSMutableArray *parts = [NSMutableArray array];
    for (int act = 0; act < KA_COUNT; act++) {
        int code = keys_of(act);
        [parts addObject:code < 0 ? [NSString stringWithFormat:@"%s=NONE", k_act_names[act]] : [NSString stringWithFormat:@"%s=#%d", k_act_names[act], code]];
    }
    [NSUserDefaults.standardUserDefaults setObject:[parts componentsJoinedByString:@","] forKey:@"keys.map"];
    [NSUserDefaults.standardUserDefaults synchronize];
}
// Gives the action the key, its only one; a key another action has is refused (nil when it was given, else the warning for the action)
static NSString *keys_assign(int act, int code) {
    int other = keys_holder(code, act);
    if (other >= 0) return [NSString stringWithFormat:@"%@ is already used by %s. Remove it there first.", keys_label(code), k_act_titles[other]];
    keys_drop(act); keymap_add(code, act); keys_save();
    return nil;
}

@interface DmKeysFlipped : NSView @end
@implementation DmKeysFlipped
- (BOOL)isFlipped { return YES; }
@end

@interface DmKeysPanel : NSObject <NSWindowDelegate>
@property (strong) NSWindow *window;
@property (strong) DmKeysFlipped *doc;   // holds the grid of rows, pinned 20 pt from its edges
@property (strong) id monitor;
@property int capturing;   // the action waiting for a key, -1 for none
@property int warnAct;     // the action a warning shows under, -1 for none
@property (copy) NSString *warning;
@end

@implementation DmKeysPanel
- (instancetype)init {
    if (!(self = [super init])) return nil;
    _capturing = -1; _warnAct = -1;
    NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 580, 640) styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskResizable
                                                backing:NSBackingStoreBuffered defer:NO];
    w.title = @"Keyboard Map"; w.releasedWhenClosed = NO; w.delegate = self; w.minSize = NSMakeSize(540, 360);
    NSScrollView *sv = [[NSScrollView alloc] init];
    sv.hasVerticalScroller = YES; sv.drawsBackground = NO; sv.translatesAutoresizingMaskIntoConstraints = NO;
    DmKeysFlipped *doc = [[DmKeysFlipped alloc] init]; _doc = doc;
    sv.documentView = doc;
    doc.translatesAutoresizingMaskIntoConstraints = NO;
    [doc.widthAnchor constraintEqualToAnchor:sv.contentView.widthAnchor].active = YES;
    NSButton *reset = [NSButton buttonWithTitle:@"Reset keys" target:self action:@selector(reset:)];
    NSTextField *note = [NSTextField wrappingLabelWithString:@"One key for each action. Keys are positions on the keyboard, shown as your layout prints them, so the map holds on QWERTY, AZERTY and the others. With a gamepad the keyboard is not read. Changes apply at once and are kept for the next start."];
    note.font = [NSFont systemFontOfSize:11]; note.textColor = NSColor.secondaryLabelColor;
    NSStackView *bottom = [NSStackView stackViewWithViews:@[reset, note]];
    bottom.orientation = NSUserInterfaceLayoutOrientationHorizontal; bottom.alignment = NSLayoutAttributeCenterY; bottom.spacing = 12;
    bottom.edgeInsets = NSEdgeInsetsMake(8, 20, 20, 20); bottom.translatesAutoresizingMaskIntoConstraints = NO;
    NSView *content = [[NSView alloc] init];
    [content addSubview:sv]; [content addSubview:bottom];
    [NSLayoutConstraint activateConstraints:@[
        [sv.topAnchor constraintEqualToAnchor:content.topAnchor], [sv.leadingAnchor constraintEqualToAnchor:content.leadingAnchor], [sv.trailingAnchor constraintEqualToAnchor:content.trailingAnchor],
        [bottom.topAnchor constraintEqualToAnchor:sv.bottomAnchor], [bottom.leadingAnchor constraintEqualToAnchor:content.leadingAnchor],
        [bottom.trailingAnchor constraintEqualToAnchor:content.trailingAnchor], [bottom.bottomAnchor constraintEqualToAnchor:content.bottomAnchor]]];
    w.contentView = content;
    _window = w;
    [w center];
    return self;
}

- (void)show { [self stopCapture]; _warnAct = -1; _warning = nil; [self reload]; [_window makeKeyAndOrderFront:nil]; }

- (void)reload {
    for (NSView *v in [_doc.subviews copy]) [v removeFromSuperview];
    NSGridView *grid = [NSGridView gridViewWithNumberOfColumns:5 rows:0];   // one column each for the name, the key, Clear, Mouse and the button: they line up down the window
    grid.translatesAutoresizingMaskIntoConstraints = NO; grid.rowSpacing = 8; grid.columnSpacing = 8;
    for (int act = 0; act < KA_COUNT; act++) {
        int code = keys_of(act);
        NSTextField *title = [NSTextField labelWithString:[NSString stringWithUTF8String:k_act_titles[act]]];
        NSStackView *name = [NSStackView stackViewWithViews:@[title]];
        name.orientation = NSUserInterfaceLayoutOrientationHorizontal; name.spacing = 8; name.alignment = NSLayoutAttributeFirstBaseline;
        if (*k_act_roles[act]) {
            NSTextField *role = [NSTextField labelWithString:[NSString stringWithUTF8String:k_act_roles[act]]];
            role.font = [NSFont systemFontOfSize:11]; role.textColor = NSColor.secondaryLabelColor; [name addArrangedSubview:role];
        }
        NSTextField *chip = [NSTextField labelWithString:code < 0 ? @"No key" : keys_label(code)];
        chip.font = code < 0 ? [NSFont systemFontOfSize:12] : [NSFont monospacedSystemFontOfSize:12 weight:NSFontWeightRegular];
        chip.textColor = code < 0 ? NSColor.tertiaryLabelColor : NSColor.labelColor;
        NSButton *clear = [NSButton buttonWithImage:[NSImage imageWithSystemSymbolName:@"xmark.circle.fill" accessibilityDescription:[NSString stringWithFormat:@"Remove the key of %s", k_act_titles[act]]]
                                             target:self action:@selector(clear:)];
        clear.tag = act; clear.bordered = NO; clear.contentTintColor = NSColor.tertiaryLabelColor; clear.toolTip = @"Remove this key"; clear.enabled = code >= 0; clear.alphaValue = code >= 0 ? 1 : 0;   // a hidden view would leave the column
        NSPopUpButton *mouse = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:YES];
        mouse.bordered = NO; mouse.toolTip = @"Give this action a mouse button";
        [mouse addItemWithTitle:@""];   // the pull-down's own item is the mouse icon, as in the launcher
        mouse.itemArray.firstObject.image = [NSImage imageWithSystemSymbolName:@"computermouse" accessibilityDescription:[NSString stringWithFormat:@"Give %s a mouse button", k_act_titles[act]]];
        for (int b = 0; b < 3; b++) {
            NSMenuItem *it = [mouse.menu addItemWithTitle:keys_label(KBD_MOUSE_CODE + b) action:@selector(mouseItem:) keyEquivalent:@""];
            it.target = self; it.tag = act * 4 + b;
        }
        NSButton *change = [NSButton buttonWithTitle:_capturing == act ? @"Press a key\u2026" : (code < 0 ? @"Set key" : @"Change key") target:self action:@selector(change:)];
        change.tag = act;
        [grid addRowWithViews:@[name, chip, clear, mouse, change]];
        if (_warnAct == act && _warning) {
            NSTextField *w = [NSTextField labelWithString:[@"\u26A0 " stringByAppendingString:_warning]];
            w.font = [NSFont systemFontOfSize:11]; w.textColor = NSColor.systemOrangeColor;
            NSGridRow *r = [grid addRowWithViews:@[w, NSGridCell.emptyContentView, NSGridCell.emptyContentView, NSGridCell.emptyContentView, NSGridCell.emptyContentView]];
            [r mergeCellsInRange:NSMakeRange(0, 5)];
        }
    }
    [grid columnAtIndex:1].width = 110; [grid columnAtIndex:1].xPlacement = NSGridCellPlacementTrailing;
    [grid columnAtIndex:2].width = 20; [grid columnAtIndex:3].width = 72; [grid columnAtIndex:4].width = 104; [grid columnAtIndex:4].xPlacement = NSGridCellPlacementFill;
    for (NSInteger r = 0; r < grid.numberOfRows; r++) [grid rowAtIndex:r].yPlacement = NSGridCellPlacementCenter;
    [_doc addSubview:grid];
    [NSLayoutConstraint activateConstraints:@[[grid.topAnchor constraintEqualToAnchor:_doc.topAnchor constant:20], [grid.bottomAnchor constraintEqualToAnchor:_doc.bottomAnchor constant:-20],
                                              [grid.leadingAnchor constraintEqualToAnchor:_doc.leadingAnchor constant:20], [grid.trailingAnchor constraintEqualToAnchor:_doc.trailingAnchor constant:-20]]];
}

- (void)assign:(int)act code:(int)code {
    _warning = keys_assign(act, code); _warnAct = _warning ? act : -1;
    LOG("front end: key map: %s %s", k_act_names[act], _warning ? "refused, the key is taken" : keys_label(code).UTF8String);
    [self reload];
}
- (void)clear:(NSButton *)s { keys_drop((int)s.tag); keys_save(); _warnAct = -1; _warning = nil; [self reload]; }
- (void)mouseItem:(NSMenuItem *)it { [self stopCapture]; [self assign:(int)it.tag / 4 code:KBD_MOUSE_CODE + (int)it.tag % 4]; }
- (void)reset:(id)s {
    (void)s; [self stopCapture];
    g_keymap_n = 0; keymap_apply(DM_KBD_DEFAULT, "default keyboard map");
    [NSUserDefaults.standardUserDefaults removeObjectForKey:@"keys.map"]; [NSUserDefaults.standardUserDefaults synchronize];
    _warnAct = -1; _warning = nil; [self reload];
}

// The next key (a Shift, Control or Option key, or the middle button, too) goes to the action; Change Key again ends the wait
- (void)change:(NSButton *)s {
    int act = (int)s.tag;
    if (_capturing == act) { [self stopCapture]; [self reload]; return; }
    [self stopCapture]; _capturing = act; _warnAct = -1; _warning = nil;
    __weak DmKeysPanel *me = self;
    _monitor = [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskKeyDown | NSEventMaskFlagsChanged | NSEventMaskOtherMouseDown handler:^NSEvent *(NSEvent *e) {
        DmKeysPanel *p = me; if (!p || e.window != p.window) return e;
        int code = -1;
        if (e.type == NSEventTypeKeyDown) { if (e.modifierFlags & NSEventModifierFlagCommand) return e; code = e.keyCode; }
        else if (e.type == NSEventTypeOtherMouseDown) { if (e.buttonNumber != 2) return e; code = KBD_MOUSE_CODE + 2; }
        else {
            NSUInteger f = e.modifierFlags; int k = e.keyCode;
            BOOL down = k == 56 ? (f & NX_DEVICELSHIFTKEYMASK) : k == 60 ? (f & NX_DEVICERSHIFTKEYMASK) : k == 59 ? (f & NX_DEVICELCTLKEYMASK) : k == 62 ? (f & NX_DEVICERCTLKEYMASK) :
                        k == 58 ? (f & NX_DEVICELALTKEYMASK) : k == 61 ? (f & NX_DEVICERALTKEYMASK) : NO;
            if (!down) return e;
            code = k;
        }
        int act = p.capturing; [p stopCapture]; [p assign:act code:code];
        return e.type == NSEventTypeFlagsChanged ? e : nil;
    }];
    [self reload];
}
- (void)stopCapture { if (_monitor) [NSEvent removeMonitor:_monitor]; _monitor = nil; _capturing = -1; }
- (void)windowWillClose:(NSNotification *)n { (void)n; [self stopCapture]; }
@end

static DmKeysPanel *g_keys_panel;
static void keys_panel_show(void) { if (!g_keys_panel) g_keys_panel = [[DmKeysPanel alloc] init]; [g_keys_panel show]; }
