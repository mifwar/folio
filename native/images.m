// Images from the clipboard, a drop or the web, into the notes folder and to pixels.
#import <Cocoa/Cocoa.h>
#import <ImageIO/ImageIO.h>
#import <objc/runtime.h>

static NSString *str(const uint8_t *p, size_t n) { return [[NSString alloc] initWithBytes:p length:n encoding:NSUTF8StringEncoding] ?: @""; }

static BOOL is_image(NSString *path) {
    return [@[ @"png", @"jpg", @"jpeg", @"gif", @"webp", @"heic", @"svg" ] containsObject:path.pathExtension.lowercaseString];
}

// The folder for new images: the one set in Obsidian, or _Media.
static NSString *media_folder(NSString *root, NSString *dir) {
    NSData *json = [NSData dataWithContentsOfFile:[root stringByAppendingPathComponent:@".obsidian/app.json"]];
    id conf = json ? [NSJSONSerialization JSONObjectWithData:json options:0 error:nil] : nil;
    id set = [conf isKindOfClass:NSDictionary.class] ? conf[@"attachmentFolderPath"] : nil;
    if (![set isKindOfClass:NSString.class] || ![set length]) return [root stringByAppendingPathComponent:@"_Media"];
    // "./x" is next to the note; ".." could leave the notes folder.
    if ([[set pathComponents] containsObject:@".."]) return [root stringByAppendingPathComponent:@"_Media"];
    if ([set isEqual:@"."] || [set hasPrefix:@"./"]) return [dir stringByAppendingPathComponent:[set substringFromIndex:1]];
    return [root stringByAppendingPathComponent:set];
}

typedef struct { NSString *name; NSData *data; } Image;

static Image from_file(NSURL *file) {
    // These would end or split the link.
    NSCharacterSet *bad = [NSCharacterSet characterSetWithCharactersInString:@"[]|#^\n"];
    return (Image){ [[file.lastPathComponent componentsSeparatedByCharactersInSet:bad] componentsJoinedByString:@"-"], [NSData dataWithContentsOfURL:file] };
}

// Pixels without a file, such as a screenshot. No name when there are none.
static Image from_pixels(NSPasteboard *pb) {
    NSData *data = [pb dataForType:NSPasteboardTypePNG];
    if (!data) {
        NSData *tiff = [pb dataForType:NSPasteboardTypeTIFF];
        if (!tiff) return (Image){ nil, nil };
        data = [[NSBitmapImageRep imageRepWithData:tiff] representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
    }
    NSDateFormatter *f = [NSDateFormatter new];
    f.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    f.dateFormat = @"yyyyMMddHHmmss";
    return (Image){ [NSString stringWithFormat:@"Pasted image %@.png", [f stringFromDate:NSDate.date]], data };
}

static NSArray<NSURL *> *files_on(NSPasteboard *pb) {
    return [pb readObjectsForClasses:@[ NSURL.class ] options:@{ NSPasteboardURLReadingFileURLsOnlyKey : @YES }] ?: @[];
}

// Saves an image, never over an existing file. Writes its file name to `out` and returns the
// length; 0 when there is no image, 1 when saving failed.
static size_t save(Image image, NSString *folder, uint8_t *out, size_t out_n) {
    if (!image.name) return 0;
    if (!image.data.length || ![NSFileManager.defaultManager createDirectoryAtPath:folder withIntermediateDirectories:YES attributes:nil error:nil]) return 1;
    NSString *free = image.name;
    for (int i = 1; i < 1000; i++) {
        NSError *err = nil;
        if ([image.data writeToFile:[folder stringByAppendingPathComponent:free] options:NSDataWritingWithoutOverwriting error:&err]) {
            NSData *utf8 = [free dataUsingEncoding:NSUTF8StringEncoding];
            if (utf8.length > out_n) return 1;
            memcpy(out, utf8.bytes, utf8.length);
            return utf8.length;
        }
        if (err.code != NSFileWriteFileExistsError) return 1;
        free = [NSString stringWithFormat:@"%@ %d.%@", image.name.stringByDeletingPathExtension, i, image.name.pathExtension];
    }
    return 1;
}

size_t folio_paste_image(const uint8_t *root, size_t root_n, const uint8_t *dir, size_t dir_n, uint8_t *out, size_t out_n) {
    @autoreleasepool {
        NSPasteboard *pb = NSPasteboard.generalPasteboard;
        Image image = { nil, nil };
        NSURL *file = files_on(pb).firstObject;
        if (file) {
            if (is_image(file.path)) image = from_file(file);
        } else if (![pb stringForType:NSPasteboardTypeString].length) {
            // Text wins: spreadsheets and editors offer a picture of it as well.
            image = from_pixels(pb);
        }
        return save(image, media_folder(str(root, root_n), str(dir, dir_n)), out, out_n);
    }
}

// Images dropped on the window and not saved yet: blocks, so that files are read one at a time.
static NSMutableArray<Image (^)(void)> *dropped;

// Blood has no drop event, so a drop reaches the note under it as a ⌥⇧⌘ click. The button comes up
// outside the window: a control under the drop must not take it as a click.
static void announce(NSWindow *window, NSPoint at) {
    if (!dropped.count) return;
    for (int up = 0; up < 2; up++)
        [NSApp postEvent:[NSEvent mouseEventWithType:up ? NSEventTypeLeftMouseUp : NSEventTypeLeftMouseDown location:up ? NSMakePoint(-99, -99) : at
                                       modifierFlags:NSEventModifierFlagCommand | NSEventModifierFlagOption | NSEventModifierFlagShift
                                           timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:window.windowNumber
                                             context:nil eventNumber:0 clickCount:1 pressure:up ? 0 : 1] atStart:NO];
}

static NSDragOperation drag_over(id self, SEL cmd, id<NSDraggingInfo> info) {
    NSPasteboard *pb = info.draggingPasteboard;
    NSArray<NSURL *> *files = files_on(pb);
    for (NSURL *file in files) if (is_image(file.path)) return NSDragOperationCopy;
    return files.count ? NSDragOperationNone : NSDragOperationCopy;
}

static BOOL drag_prepared(id self, SEL cmd, id<NSDraggingInfo> info) { return YES; }

static BOOL drag_performed(id self, SEL cmd, id<NSDraggingInfo> info) {
    NSPasteboard *pb = info.draggingPasteboard;
    NSWindow *window = info.draggingDestinationWindow;
    NSPoint at = info.draggingLocation;
    dropped = [NSMutableArray new];
    NSArray<NSURL *> *files = files_on(pb);
    NSArray<NSFilePromiseReceiver *> *promises = files.count ? @[] : [pb readObjectsForClasses:@[ NSFilePromiseReceiver.class ] options:nil];
    for (NSURL *file in files)
        if (is_image(file.path)) [dropped addObject:^{ return from_file(file); }];
    if (promises.count) {
        // Photos and browsers write the file only once it is dropped.
        NSURL *temp = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString]];
        [NSFileManager.defaultManager createDirectoryAtURL:temp withIntermediateDirectories:YES attributes:nil error:nil];
        for (NSFilePromiseReceiver *promise in promises)
            [promise receivePromisedFilesAtDestination:temp options:@{} operationQueue:NSOperationQueue.mainQueue reader:^(NSURL *file, NSError *err) {
                if (err || !is_image(file.path)) return;
                Image image = from_file(file);
                [NSFileManager.defaultManager removeItemAtURL:file error:nil];
                [dropped addObject:^{ return image; }];
                announce(window, at);
            }];
    } else if (!files.count) {
        Image image = from_pixels(pb);
        if (image.name) [dropped addObject:^{ return image; }];
    }
    announce(window, at);
    return dropped.count || promises.count;
}

// Blood does not report right-clicks on the Mac either. One is remembered here and announced as a
// mouse move, which no control takes as a click; the view under it then asks `folio_right_click`.
static NSPoint right_at;
static NSTimeInterval right_time;

static void right_down(NSView *self, SEL cmd, NSEvent *e) {
    right_at = [self convertPoint:e.locationInWindow fromView:nil];
    right_time = NSProcessInfo.processInfo.systemUptime;
    [NSApp postEvent:[NSEvent mouseEventWithType:NSEventTypeMouseMoved location:e.locationInWindow modifierFlags:0 timestamp:e.timestamp
                                    windowNumber:e.windowNumber context:nil eventNumber:0 clickCount:0 pressure:0] atStart:NO];
}

// 1 when the right button was pressed at this point just now; only once for each press.
uint32_t folio_right_click(float x, float y) {
    if (fabs(right_at.x - x) > 1 || fabs(right_at.y - y) > 1 || NSProcessInfo.processInfo.systemUptime - right_time > 0.5) return 0;
    right_time = 0;
    return 1;
}

void folio_pictures_init(void) {
    static Class canvas;
    if (canvas) return;
    for (NSView *view in NSApp.windows.firstObject.contentView.subviews) {
        // The view Blood draws in. Its class is Blood's own, so nothing else gets these methods.
        if (![view.className isEqual:@"UiMetalView"]) continue;
        canvas = view.class;
        class_addMethod(canvas, @selector(draggingEntered:), (IMP)drag_over, "Q@:@");
        class_addMethod(canvas, @selector(draggingUpdated:), (IMP)drag_over, "Q@:@");
        class_addMethod(canvas, @selector(prepareForDragOperation:), (IMP)drag_prepared, "B@:@");
        class_addMethod(canvas, @selector(performDragOperation:), (IMP)drag_performed, "B@:@");
        class_addMethod(canvas, @selector(rightMouseDown:), (IMP)right_down, "v@:@");
        [view registerForDraggedTypes:[@[ NSPasteboardTypeFileURL, NSPasteboardTypePNG, NSPasteboardTypeTIFF ] arrayByAddingObjectsFromArray:NSFilePromiseReceiver.readableDraggedTypes]];
        return;
    }
}

size_t folio_drop_image(const uint8_t *root, size_t root_n, const uint8_t *dir, size_t dir_n, uint8_t *out, size_t out_n) {
    @autoreleasepool {
        if (!dropped.count) return 0;
        Image image = dropped[0]();
        [dropped removeObjectAtIndex:0];
        return save(image, media_folder(str(root, root_n), str(dir, dir_n)), out, out_n);
    }
}

// The file an embed names: next to the note, from the top of the notes folder, or anywhere by name.
static NSString *find(NSString *root, NSString *dir, NSString *target) {
    NSFileManager *fm = NSFileManager.defaultManager;
    for (NSString *base in @[ dir, root ]) {
        NSString *path = [base stringByAppendingPathComponent:target];
        if ([fm fileExistsAtPath:path]) return path;
    }
    NSString *name = target.lastPathComponent.precomposedStringWithCanonicalMapping;
    NSDirectoryEnumerator *all = [fm enumeratorAtURL:[NSURL fileURLWithPath:root] includingPropertiesForKeys:nil
                                             options:NSDirectoryEnumerationSkipsHiddenFiles errorHandler:nil];
    for (NSURL *u in all)
        if ([u.lastPathComponent.precomposedStringWithCanonicalMapping caseInsensitiveCompare:name] == NSOrderedSame) return u.path;
    return nil;
}

static const int64_t WEB_MAX = 32 << 20;

// The bytes behind a web address, or nil while they are on their way: ask again later. Kept on disk,
// so a picture is fetched once and also shows offline. The same address is not asked for again within a
// minute: it may have failed, or not be an image.
static NSData *from_web(NSURL *url) {
    static NSURLSession *web;
    static NSMutableDictionary<NSURL *, id> *asked;
    if (!web) {
        // No cookies: a note must not identify its reader.
        NSURLSessionConfiguration *conf = NSURLSessionConfiguration.ephemeralSessionConfiguration;
        NSURL *caches = [NSFileManager.defaultManager URLsForDirectory:NSCachesDirectory inDomains:NSUserDomainMask].firstObject;
        conf.URLCache = [[NSURLCache alloc] initWithMemoryCapacity:0 diskCapacity:20 * WEB_MAX directoryURL:[caches URLByAppendingPathComponent:@"com.mifwar.folio/pictures"]];
        conf.requestCachePolicy = NSURLRequestReturnCacheDataElseLoad;
        conf.timeoutIntervalForResource = 60;
        web = [NSURLSession sessionWithConfiguration:conf delegate:nil delegateQueue:NSOperationQueue.mainQueue];
        asked = [NSMutableDictionary new];
    }
    id got = asked[url];
    if ([got isKindOfClass:NSData.class]) { asked[url] = NSDate.date; return got; }
    if ([got isKindOfClass:NSURLSessionTask.class]) {
        if ([got countOfBytesReceived] > WEB_MAX) [got cancel];
        return nil;
    }
    if ([got isKindOfClass:NSDate.class] && [got timeIntervalSinceNow] > -60) return nil;
    NSURLSessionTask *task = [web dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        BOOL ok = !err && data.length && data.length <= WEB_MAX && [(NSHTTPURLResponse *)resp statusCode] == 200;
        asked[url] = ok ? data : NSDate.date;
    }];
    asked[url] = task;
    [task resume];
    return nil;
}

// Decodes an image, at most `side` pixels on its longest side. `own` gets its own size.
static CGImageRef decode(NSData *data, int side, NSSize *own) {
    CGImageSourceRef src = CGImageSourceCreateWithData((__bridge CFDataRef)data, NULL);
    CGImageRef img = src ? CGImageSourceCreateThumbnailAtIndex(src, 0, (__bridge CFDictionaryRef)@{
        (id)kCGImageSourceCreateThumbnailFromImageAlways : @YES,
        (id)kCGImageSourceCreateThumbnailWithTransform : @YES,
        (id)kCGImageSourceThumbnailMaxPixelSize : @(side),
    }) : NULL;
    if (img) {
        NSDictionary *props = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(src, 0, NULL));
        size_t w = CGImageGetWidth(img), h = CGImageGetHeight(img);
        // A photo turned by its camera has width and height swapped; the decoded one is right.
        double longest = MAX([props[(id)kCGImagePropertyPixelWidth] doubleValue], [props[(id)kCGImagePropertyPixelHeight] doubleValue]);
        double k = MAX(1.0, longest / MAX(w, h));
        *own = NSMakeSize(w * k, h * k);
    } else {
        // SVG: drawn as large as allowed, so that it stays sharp when made wider.
        NSImage *drawing = [[NSImage alloc] initWithData:data];
        *own = drawing.size;
        double longest = MAX(own->width, own->height);
        if (drawing.valid && MIN(own->width, own->height) >= 1) {
            NSRect r = NSMakeRect(0, 0, own->width * side / longest, own->height * side / longest);
            img = CGImageRetain([drawing CGImageForProposedRect:&r context:nil hints:nil]);
        }
    }
    if (src) CFRelease(src);
    return img;
}

// Decodes an image into `rgba` (straight alpha), scaled down to fit it. `size` gets the pixel
// width and height, then the image's own width and height. Returns 0 if it cannot be shown (yet).
uint32_t folio_load_image(const uint8_t *root, size_t root_n, const uint8_t *dir, size_t dir_n, const uint8_t *target, size_t target_n,
                          uint8_t *rgba, size_t rgba_n, uint32_t *size, size_t size_n) {
    @autoreleasepool {
        NSString *r = str(root, root_n), *d = str(dir, dir_n), *t = str(target, target_n);
        NSData *data = nil;
        if ([t hasPrefix:@"https://"]) {
            NSURL *url = [NSURL URLWithString:t];
            data = url ? from_web(url) : nil;
        } else {
            NSString *path = find(r, d, t) ?: (t.stringByRemovingPercentEncoding ? find(r, d, t.stringByRemovingPercentEncoding) : nil);
            if (path && is_image(path)) data = [NSData dataWithContentsOfFile:path];
        }
        if (!data || size_n < 4) return 0;
        int side = (int)sqrt((double)(rgba_n / 4));
        NSSize own;
        CGImageRef img = decode(data, side, &own);
        if (!img) return 0;
        // A Retina screen can double what was asked for.
        double k = MIN(1.0, (double)side / MAX(CGImageGetWidth(img), CGImageGetHeight(img)));
        size_t w = MAX(1, CGImageGetWidth(img) * k), h = MAX(1, CGImageGetHeight(img) * k);
        CGColorSpaceRef srgb = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
        memset(rgba, 0, w * h * 4);
        CGContextRef ctx = CGBitmapContextCreate(rgba, w, h, 8, w * 4, srgb, (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
        CGColorSpaceRelease(srgb);
        if (ctx) CGContextDrawImage(ctx, CGRectMake(0, 0, w, h), img);
        CGImageRelease(img);
        if (!ctx) return 0;
        CGContextRelease(ctx);
        for (size_t i = 0; i < w * h * 4; i += 4) {
            uint8_t a = rgba[i + 3];
            if (a && a < 255) for (int c = 0; c < 3; c++) rgba[i + c] = (uint8_t)MIN(255, rgba[i + c] * 255 / a);
        }
        size[0] = (uint32_t)w; size[1] = (uint32_t)h;
        size[2] = (uint32_t)MAX(1, own.width); size[3] = (uint32_t)MAX(1, own.height);
        return 1;
    }
}
