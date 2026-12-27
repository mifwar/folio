// "Check for Updates…" in the app menu, and its dialogs. The work is done by the folio-update
// script inside the app: while Folio is open it only looks, and says what it found in its state folder.
#import <Cocoa/Cocoa.h>

static BOOL busy, restart;

static NSString *script(void) { return [NSBundle.mainBundle pathForResource:@"folio-update" ofType:nil]; }

static NSString *said(NSString *name) {
    NSString *dir = [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Application Support/folio-update"];
    NSString *text = [NSString stringWithContentsOfFile:[dir stringByAppendingPathComponent:name] encoding:NSUTF8StringEncoding error:nil];
    return [text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] ?: @"";
}

static BOOL start(NSString *arg, void (^done)(int)) {
    if (!script()) return NO;
    NSTask *task = [NSTask new];
    task.executableURL = [NSURL fileURLWithPath:@"/bin/bash"];
    task.arguments = arg ? @[ script(), arg ] : @[ script() ];
    task.standardInput = task.standardOutput = task.standardError = NSFileHandle.fileHandleWithNullDevice;
    if (done) task.terminationHandler = ^(NSTask *t) {
        int rc = t.terminationStatus;
        dispatch_async(dispatch_get_main_queue(), ^{ done(rc); });
    };
    return [task launchAndReturnError:nil];
}

static void show(NSString *title, NSString *text, NSString *action) {
    NSAlert *alert = [NSAlert new];
    alert.messageText = title;
    alert.informativeText = text;
    [alert addButtonWithTitle:action ?: @"OK"];
    if (action) [alert addButtonWithTitle:@"Later"];
    void (^answer)(NSModalResponse) = ^(NSModalResponse r) {
        if (!action || r != NSAlertFirstButtonReturn) return;
        // Folio saves everything first, and stays open if it cannot.
        restart = YES;
        [NSApp terminate:nil];
    };
    NSWindow *window = NSApp.mainWindow ?: NSApp.windows.firstObject;
    // A sheet leaves Folio's own event loop running; a modal alert would stop it.
    if (window) [alert beginSheetModalForWindow:window completionHandler:answer];
}

void folio_check_updates(void) {
    if (busy) return;
    busy = start(nil, ^(int rc) {
        busy = NO;
        NSString *version = said(@"available"), *message = said(@"last-message");
        NSString *mine = [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
        if (rc == 75) show(@"Folio is already checking for updates", @"Try again in a moment.", nil);
        else if (rc != 0) show(@"Could not check for updates", message, nil);
        else if (version.length) show([NSString stringWithFormat:@"Folio %@ is available", version],
            [NSString stringWithFormat:@"You have %@. Folio saves your notes, closes, updates and opens again.", mine], @"Update and Restart");
        else show(@"You're up to date", message, nil);
    });
    if (!busy) show(@"Updates are not available", @"This copy of Folio was not started from Folio.app.", nil);
}

// Called as Folio quits: a waiting update installs itself once Folio is gone.
void folio_update_after_quit(void) {
    if (restart || said(@"available").length) start(restart ? @"--restart" : @"--after-quit", nil);
}

@interface FolioUpdates : NSObject
@end
@implementation FolioUpdates
- (void)check:(id)sender { folio_check_updates(); }
@end

// Adds the menu item once the menu bar exists, and looks for updates now and every 4 hours.
void folio_updates_init(void) {
    static FolioUpdates *target;
    NSMenu *menu = [NSApp.mainMenu itemAtIndex:0].submenu;
    if (target || !menu) return;
    target = [FolioUpdates new];
    NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:@"Check for Updates…" action:@selector(check:) keyEquivalent:@""];
    item.target = target;
    [menu insertItem:item atIndex:0];
    [menu insertItem:NSMenuItem.separatorItem atIndex:1];
    // Window > Close would take Cmd-W and quit; Folio closes the tab or pane with it. The red button still closes.
    for (NSMenuItem *top in NSApp.mainMenu.itemArray)
        for (NSMenuItem *it in top.submenu.itemArray)
            if (it.action == @selector(performClose:)) it.keyEquivalent = @"";
    start(nil, nil);
    [NSTimer scheduledTimerWithTimeInterval:4 * 3600 repeats:YES block:^(NSTimer *t) { start(nil, nil); }];
}
