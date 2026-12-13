// SPDX-License-Identifier: Apache-2.0

#import <AppKit/AppKit.h>
#import "DockIcon.h"

// AppKit hosts this plug-in separately from ZFlash while the app is closed.
// Keep it independent of Qt and draw only the artwork shipped in the plug-in.
@interface ZFlashIconView : NSView
@property(nonatomic, strong) NSImage *image;
@end

@implementation ZFlashIconView
- (void)drawRect:(NSRect)dirtyRect {
    // Same inset as the running app's PlatformHelper::setAppIcon.
    NSRect bounds = self.bounds;
    NSRect rect = NSInsetRect(bounds, bounds.size.width * 100 / 1024, bounds.size.height * 100 / 1024);
    [self.image drawInRect:rect];
}
@end

@interface ZFlashDockTile : NSObject <NSDockTilePlugIn>
@property(nonatomic, strong) NSDockTile *tile;
@end

@implementation ZFlashDockTile
- (void)setDockTile:(NSDockTile *)tile {
    NSDistributedNotificationCenter *center = NSDistributedNotificationCenter.defaultCenter;
    [center removeObserver:self name:ZFlashDockIconChanged object:nil];
    self.tile = tile;
    if (!tile)
        return;

    [center addObserver:self selector:@selector(refreshIcon:) name:ZFlashDockIconChanged
                 object:nil suspensionBehavior:NSNotificationSuspensionBehaviorDeliverImmediately];
    [self refreshIcon:nil];
}

- (void)refreshIcon:(NSNotification *)notification {
    // QSettings uses the legacy organization domain and application name in
    // main.cpp. Read the saved key directly so previews and Cancel stay local.
    NSUserDefaults *settings = [[NSUserDefaults alloc] initWithSuiteName:@"com.raspberrypi.Raspberry Pi Imager"];
    NSString *key = [settings stringForKey:@"appIcon"] ?: @"default";
    NSDictionary *artwork = @{
        @"classic": @"app-icon", @"classic-dark": @"app-icon-dark",
        @"light": @"app-icon-theme-light", @"dark": @"app-icon-theme-dark",
        @"solarized": @"app-icon-theme-solarized", @"funky": @"app-icon-theme-funky",
        @"ocean": @"app-icon-theme-ocean", @"deep-ocean": @"app-icon-theme-deep-ocean"
    };
    NSString *name = artwork[key];
    NSBundle *bundle = [NSBundle bundleForClass:ZFlashDockTile.class];
    NSURL *url = name ? [bundle URLForResource:name withExtension:@"svg"] : nil;
    NSImage *icon = url ? [[NSImage alloc] initWithContentsOfURL:url] : nil;
    if (icon) {
        ZFlashIconView *view = [[ZFlashIconView alloc] initWithFrame:(NSRect){NSZeroPoint, self.tile.size}];
        view.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
        view.image = icon;
        self.tile.contentView = view;
    } else {
        // Let macOS choose the bundled light/dark appearance for Default.
        self.tile.contentView = nil;
    }
    [self.tile display];
}
@end
