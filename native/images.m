// Images from the clipboard into the notes folder, and from there to pixels.
#import <Cocoa/Cocoa.h>
#import <ImageIO/ImageIO.h>

static NSString *str(const uint8_t *p, size_t n) { return [[NSString alloc] initWithBytes:p length:n encoding:NSUTF8StringEncoding] ?: @""; }

static BOOL is_image(NSString *path) {
    return [@[ @"png", @"jpg", @"jpeg", @"gif", @"webp", @"heic" ] containsObject:path.pathExtension.lowercaseString];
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

// Saves the copied image, never over an existing file. Writes its file name to `out` and returns the
// length; 0 when the clipboard holds no image, 1 when saving failed.
size_t folio_paste_image(const uint8_t *root, size_t root_n, const uint8_t *dir, size_t dir_n, uint8_t *out, size_t out_n) {
    @autoreleasepool {
        NSPasteboard *pb = NSPasteboard.generalPasteboard;
        NSData *data = nil;
        NSString *name = nil;
        NSURL *file = [pb readObjectsForClasses:@[ NSURL.class ] options:@{ NSPasteboardURLReadingFileURLsOnlyKey : @YES }].firstObject;
        if (file) {
            if (!is_image(file.path)) return 0;
            data = [NSData dataWithContentsOfURL:file];
            // These would end or split the link.
            name = [[file.lastPathComponent componentsSeparatedByCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"[]|#^\n"]] componentsJoinedByString:@"-"];
        } else {
            // Text wins: spreadsheets and editors offer a picture of it as well.
            if ([pb stringForType:NSPasteboardTypeString].length) return 0;
            data = [pb dataForType:NSPasteboardTypePNG];
            if (!data) {
                NSData *tiff = [pb dataForType:NSPasteboardTypeTIFF];
                if (!tiff) return 0;
                data = [[NSBitmapImageRep imageRepWithData:tiff] representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
            }
            NSDateFormatter *f = [NSDateFormatter new];
            f.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
            f.dateFormat = @"yyyyMMddHHmmss";
            name = [NSString stringWithFormat:@"Pasted image %@.png", [f stringFromDate:NSDate.date]];
        }
        NSString *folder = media_folder(str(root, root_n), str(dir, dir_n));
        if (!data.length || ![NSFileManager.defaultManager createDirectoryAtPath:folder withIntermediateDirectories:YES attributes:nil error:nil]) return 1;
        NSString *free = name;
        for (int i = 1; i < 1000; i++) {
            NSError *err = nil;
            if ([data writeToFile:[folder stringByAppendingPathComponent:free] options:NSDataWritingWithoutOverwriting error:&err]) {
                NSData *utf8 = [free dataUsingEncoding:NSUTF8StringEncoding];
                if (utf8.length > out_n) return 1;
                memcpy(out, utf8.bytes, utf8.length);
                return utf8.length;
            }
            if (err.code != NSFileWriteFileExistsError) return 1;
            free = [NSString stringWithFormat:@"%@ %d.%@", name.stringByDeletingPathExtension, i, name.pathExtension];
        }
        return 1;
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

// Decodes an image into `rgba` (straight alpha), scaled down to fit it. `size` gets the pixel
// width and height, then the image's own width and height. Returns 0 if it cannot be shown.
uint32_t folio_load_image(const uint8_t *root, size_t root_n, const uint8_t *dir, size_t dir_n, const uint8_t *target, size_t target_n,
                          uint8_t *rgba, size_t rgba_n, uint32_t *size, size_t size_n) {
    @autoreleasepool {
        NSString *r = str(root, root_n), *d = str(dir, dir_n), *t = str(target, target_n);
        NSString *path = find(r, d, t) ?: (t.stringByRemovingPercentEncoding ? find(r, d, t.stringByRemovingPercentEncoding) : nil);
        if (!path || !is_image(path) || size_n < 4) return 0;
        CGImageSourceRef src = CGImageSourceCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:path], NULL);
        if (!src) return 0;
        int side = (int)sqrt((double)(rgba_n / 4));
        CGImageRef img = CGImageSourceCreateThumbnailAtIndex(src, 0, (__bridge CFDictionaryRef)@{
            (id)kCGImageSourceCreateThumbnailFromImageAlways : @YES,
            (id)kCGImageSourceCreateThumbnailWithTransform : @YES,
            (id)kCGImageSourceThumbnailMaxPixelSize : @(side),
        });
        NSDictionary *props = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(src, 0, NULL));
        CFRelease(src);
        if (!img) return 0;
        size_t w = CGImageGetWidth(img), h = CGImageGetHeight(img);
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
        // A photo turned by its camera has width and height swapped; the decoded one is right.
        double longest = MAX([props[(id)kCGImagePropertyPixelWidth] doubleValue], [props[(id)kCGImagePropertyPixelHeight] doubleValue]);
        double k = MAX(1.0, longest / MAX(w, h));
        size[0] = (uint32_t)w; size[1] = (uint32_t)h;
        size[2] = (uint32_t)(w * k); size[3] = (uint32_t)(h * k);
        return 1;
    }
}
