#import <Preferences/PSListController.h>
#import <notify.h>

@interface FBSSystemService : NSObject
+ (instancetype)sharedService;
- (void)sendActions:(NSSet *)actions withResult:(id)result;
@end
@interface SBSRelaunchAction : NSObject
+ (instancetype)actionWithReason:(NSString *)reason options:(NSUInteger)options targetURL:(NSURL *)url;
@end

@interface GMRootListController : PSListController
@end

static void doRespring(void) {
    Class relaunch = NSClassFromString(@"SBSRelaunchAction");
    Class service  = NSClassFromString(@"FBSSystemService");
    id action = [relaunch actionWithReason:@"RestartRenderServer" options:4 targetURL:nil];
    [[service sharedService] sendActions:[NSSet setWithObject:action] withResult:nil];
}

@implementation GMRootListController

- (NSArray *)specifiers {
    if (!_specifiers) _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    return _specifiers;
}

- (void)ask:(NSString *)title message:(NSString *)msg ok:(NSString *)ok action:(void (^)(void))block {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Huỷ" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:ok style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { block(); }]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)respring {
    [self ask:@"Respring" message:@"Khởi động lại SpringBoard để áp dụng?" ok:@"Respring" action:^{ doRespring(); }];
}

- (void)saveLayout {
    [self ask:@"Lưu cấu hình" message:@"Lưu cách sắp xếp icon và toàn bộ cài đặt GridMate hiện tại?" ok:@"Lưu" action:^{
        notify_post("com.gridmate/save");
        UIAlertController *d = [UIAlertController alertControllerWithTitle:@"Đã lưu" message:nil preferredStyle:UIAlertControllerStyleAlert];
        [d addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:d animated:YES completion:nil];
    }];
}

- (void)restoreLayout {
    [self ask:@"Khôi phục" message:@"Đưa icon và cài đặt về bản đã lưu, rồi respring?" ok:@"Khôi phục" action:^{
        notify_post("com.gridmate/restore");
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ doRespring(); });
    }];
}

- (void)openEditor {
    notify_post("com.gridmate/editor");
    UIAlertController *d = [UIAlertController alertControllerWithTitle:@"Đã mở bảng chỉnh" message:@"Vuốt về màn hình chính để chỉnh trực tiếp." preferredStyle:UIAlertControllerStyleAlert];
    [d addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:d animated:YES completion:nil];
}

- (void)resetDefaults {
    [self ask:@"Mặc định" message:@"Đưa mọi tuỳ chỉnh về mặc định?" ok:@"Đồng ý" action:^{
        for (NSString *k in @[@"enabled", @"homeRows", @"homeCols", @"dockRows", @"dockCols", @"iconScale", @"dockRowHeight", @"homeHSpace", @"homeVSpace", @"homeTopOffset", @"dockHSpace", @"dockVSpace", @"hideDockBg", @"showDockLabels", @"hideHomeLabels", @"hideSearch", @"hidePageDots", @"scaleLabels", @"labelScale", @"badgeScale", @"lockLayout", @"editorGesture", @"gestureLock", @"gestureNotif", @"gestureSearch2", @"badgeCap", @"animSpeedOn", @"animSpeed", @"noHomeZoom", @"closeAllButton", @"closeAllKeepMusic", @"closeAllSize", @"swipeUpEnabled", @"pageEffect", @"tapRipple", @"tapHaptic", @"lockEnabled", @"lockRelock", @"lockMinutes", @"lockBlurSwitcher", @"lockPairs", @"autoBackup", @"autoRepair"])
            CFPreferencesSetAppValue((__bridge CFStringRef)k, NULL, CFSTR("com.gridmate.prefs"));
        CFPreferencesAppSynchronize(CFSTR("com.gridmate.prefs"));
        notify_post("com.gridmate.prefs/changed");
        [self reloadSpecifiers];
    }];
}

@end
