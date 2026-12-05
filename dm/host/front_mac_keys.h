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
    if (out.length) {   // a mark that needs a letter before it is no label
        BOOL base = NO; for (NSUInteger i = 0; i < out.length; i++) if (![NSCharacterSet.nonBaseCharacterSet characterIsMember:[out characterAtIndex:i]]) base = YES;
        if (base) return out;
    }
    for (size_t i = 0; i < sizeof k_key_names / sizeof *k_key_names; i++) if (k_key_names[i].code == code) return [NSString stringWithUTF8String:k_key_names[i].name];   // the key's place on a US keyboard
    return [NSString stringWithFormat:@"Key %d", code];
}

static int keys_of(int act) { for (int i = 0; i < g_keymap_n; i++) if (g_keymap[i].act == act) return g_keymap[i].code; return -1; }   // the action's key, -1 for none
static int keys_holder(int code, int except) { for (int i = 0; i < g_keymap_n; i++) if (g_keymap[i].code == code && g_keymap[i].act != except) return g_keymap[i].act; return -1; }
static void keys_drop(int act) { int k = 0; for (int i = 0; i < g_keymap_n; i++) if (g_keymap[i].act != act) g_keymap[k++] = g_keymap[i]; g_keymap_n = k; }
// Whether a space-separated list (DM_ENV_FILE_KEYS, DM_ENV_LAUNCH_KEYS: the settings an env file or the launch environment set) names the variable
static int keys_listed(const char *list, const char *name) {
    size_t n = strlen(name);
    for (const char *p = list; p && (p = strstr(p, name)); p += n) if ((p == list || p[-1] == ' ') && (p[n] == ' ' || !p[n])) return 1;
    return 0;
}
// The launch environment fixes DM_KBD_MAP: a change lasts until the game ends (the launcher cannot write the launch environment)
static int keys_launch_pinned(void) { return keys_listed(getenv("DM_ENV_LAUNCH_KEYS"), "DM_KBD_MAP"); }
// A DM_KBD_MAP in an env file wins over the saved choice at the next start (launcher.c: the launch environment, the player's env.txt, the bundle's, saved choices). The change is
// written into the player's env.txt too, as its DM_KBD_MAP line (the first file read, so over the bundle's): replaced where there is one, added where there is none
static void keys_env_file(NSString *text) {
    const char *root = getenv("DM_ROOT");
    if (!root || keys_launch_pinned() || !keys_listed(getenv("DM_ENV_FILE_KEYS"), "DM_KBD_MAP")) return;
    NSString *path = [[NSString stringWithUTF8String:root] stringByAppendingPathComponent:@"env.txt"];
    NSString *old = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil] ?: @"";
    NSMutableArray<NSString *> *lines = [[old componentsSeparatedByString:@"\n"] mutableCopy];
    if (lines.count && [lines.lastObject length] == 0) [lines removeLastObject];
    NSString *line = [@"DM_KBD_MAP=" stringByAppendingString:text];
    BOOL done = NO;
    for (NSUInteger i = 0; i < lines.count; i++) {
        NSString *t = [lines[i] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
        if (![t hasPrefix:@"DM_KBD_MAP"]) continue;
        NSString *rest = [[t substringFromIndex:10] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
        if (![rest hasPrefix:@"="]) continue;
        lines[i] = line; done = YES; break;
    }
    if (!done) [lines addObject:line];
    NSError *err = nil;
    if (![[[lines componentsJoinedByString:@"\n"] stringByAppendingString:@"\n"] writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:&err])
        LOG("front end: key map: %s not written: %s", path.UTF8String, err.localizedDescription.UTF8String);
}
// Keeps the map for the next start: as the launcher's choice (every action as NAME=#code or NAME=NONE, as KeyMap.text writes it; none when it is the default), and in the env file that fixes it
static void keys_save(int is_default) {
    NSMutableArray *parts = [NSMutableArray array];
    for (int i = 0; k_act_at(i) >= 0; i++) {
        int act = k_act_at(i);
        if (!k_act_shown(act)) continue;
        int code = keys_of(act);
        [parts addObject:code < 0 ? [NSString stringWithFormat:@"%s=NONE", k_act_names[act]] : [NSString stringWithFormat:@"%s=#%d", k_act_names[act], code]];
    }
    NSString *text = [parts componentsJoinedByString:@","];
    if (is_default) [NSUserDefaults.standardUserDefaults removeObjectForKey:@"keys.map"];
    else [NSUserDefaults.standardUserDefaults setObject:text forKey:@"keys.map"];
    [NSUserDefaults.standardUserDefaults synchronize];
    keys_env_file(text);
    kbd_icons_refresh();   // the button pictures' folder for the new keys (front_mac.m)
}
// Gives the action the key, its only one; a key another action has is refused (nil when it was given, else the warning for the action)
static NSString *keys_assign(int act, int code) {
    if (code == 53) return @"Esc is reserved to release mouse capture.";
    int other = keys_holder(code, act);
    if (other >= 0) return [NSString stringWithFormat:@"%@ is already used by %s. Remove it there first.", keys_label(code), k_act_titles[other]];
    keys_drop(act); keymap_add(code, act); keys_save(0);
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
    NSPanel *w = [[NSPanel alloc] initWithContentRect:NSMakeRect(0, 0, 580, 640) styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskResizable
                                                backing:NSBackingStoreBuffered defer:NO];
    w.title = @"Keyboard Map"; w.releasedWhenClosed = NO; w.delegate = self; w.minSize = NSMakeSize(540, 360);
    w.floatingPanel = YES; w.hidesOnDeactivate = NO;   // above the game window, resized or not, until it is closed
    w.collectionBehavior = NSWindowCollectionBehaviorFullScreenAuxiliary | NSWindowCollectionBehaviorMoveToActiveSpace;   // over the fullscreen game too, and never a fullscreen space of its own
    NSScrollView *sv = [[NSScrollView alloc] init];
    sv.hasVerticalScroller = YES; sv.drawsBackground = NO; sv.translatesAutoresizingMaskIntoConstraints = NO;
    DmKeysFlipped *doc = [[DmKeysFlipped alloc] init]; _doc = doc;
    sv.documentView = doc;
    doc.translatesAutoresizingMaskIntoConstraints = NO;
    [doc.widthAnchor constraintEqualToAnchor:sv.contentView.widthAnchor].active = YES;
    NSButton *reset = [NSButton buttonWithTitle:@"Reset keys" target:self action:@selector(reset:)];
    NSMutableArray *bottomViews = [NSMutableArray arrayWithObject:reset];
    if (keys_launch_pinned()) {   // the only note left: a change cannot be kept when the launch environment fixes the map
        NSTextField *note = [NSTextField wrappingLabelWithString:@"DM_KBD_MAP is set by the way the game was launched, so changes last until the game ends."];
        note.font = [NSFont systemFontOfSize:11]; note.textColor = NSColor.secondaryLabelColor;
        [bottomViews addObject:note];
    }
    if (kbd_icons_active()) {   // the game keeps the button pictures it loaded (kbd_icons.h): the new keys are on them at the next start
        NSTextField *note = [NSTextField wrappingLabelWithString:@"The key icons in the game do not change while you play. They show the new keys at the next start."];
        note.font = [NSFont systemFontOfSize:11]; note.textColor = NSColor.secondaryLabelColor;
        [bottomViews addObject:note];
    }
    NSStackView *bottom = [NSStackView stackViewWithViews:bottomViews];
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
    __weak DmKeysPanel *me = self;   // a change of the Mac's keyboard layout while the window is open: the keys are shown as the new layout prints them
    [NSNotificationCenter.defaultCenter addObserverForName:NSTextInputContextKeyboardSelectionDidChangeNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n) { (void)n; [me reload]; }];
    [w center];
    return self;
}

- (void)show { [self stopCapture]; _warnAct = -1; _warning = nil; [self reload]; [_window makeKeyAndOrderFront:nil]; }

- (void)reload {
    for (NSView *v in [_doc.subviews copy]) [v removeFromSuperview];
    NSGridView *grid = [NSGridView gridViewWithNumberOfColumns:5 rows:0];   // one column each for the name, the key, Clear, Mouse and the button: they line up down the window
    grid.translatesAutoresizingMaskIntoConstraints = NO; grid.rowSpacing = 8; grid.columnSpacing = 8;
    for (int gi = 0; gi < KG_COUNT; gi++) for (int gj = -1; gj < k_groups[gi].n; gj++) {
        if (gj < 0) {   // the group's title, over its rows
            NSTextField *gt = [NSTextField labelWithString:[NSString stringWithUTF8String:k_groups[gi].title]];
            gt.font = [NSFont boldSystemFontOfSize:12]; gt.textColor = NSColor.secondaryLabelColor;
            NSGridRow *gr = [grid addRowWithViews:@[gt, NSGridCell.emptyContentView, NSGridCell.emptyContentView, NSGridCell.emptyContentView, NSGridCell.emptyContentView]];
            [gr mergeCellsInRange:NSMakeRange(0, 5)]; if (gi) gr.topPadding = 12;
            continue;
        }
        int act = k_groups[gi].acts[gj];
        if (!k_act_shown(act)) continue;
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
- (void)clear:(NSButton *)s { keys_drop((int)s.tag); keys_save(0); _warnAct = -1; _warning = nil; [self reload]; }
- (void)mouseItem:(NSMenuItem *)it { [self stopCapture]; [self assign:(int)it.tag / 4 code:KBD_MOUSE_CODE + (int)it.tag % 4]; }
- (void)reset:(id)s {
    (void)s; [self stopCapture];
    g_keymap_n = 0; keymap_apply(kbd_default(), "default keyboard map");
    keys_save(1);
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
