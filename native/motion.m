#import <Cocoa/Cocoa.h>

uint32_t folio_reduce_motion(void) { return NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion; }
