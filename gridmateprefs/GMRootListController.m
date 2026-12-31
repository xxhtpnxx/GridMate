#import <Preferences/PSListController.h>
#import <notify.h>
#import <Preferences/PSSpecifier.h>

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

// Mo ta ban sao luu bo cuc: Dock bao nhieu icon, bao nhieu trang, luu luc nao
static NSString *backupSummary(void) {
    NSString *path = @"/var/mobile/Library/GridMate/IconState.plist";
    NSDictionary *st = [NSDictionary dictionaryWithContentsOfFile:path];
    if (!st) return @"Chưa có bản lưu bố cục.";
    NSUInteger dock = [st[@"buttonBar"] isKindOfClass:[NSArray class]] ? [st[@"buttonBar"] count] : 0;
    NSArray *pages = [st[@"iconLists"] isKindOfClass:[NSArray class]] ? st[@"iconLists"] : @[];
    NSUInteger total = 0, maxp = 0;
    for (id pg in pages) if ([pg isKindOfClass:[NSArray class]]) { total += [pg count]; maxp = MAX(maxp, [pg count]); }
    NSDate *d = [[NSFileManager defaultManager] attributesOfItemAtPath:path error:nil][NSFileModificationDate];
    NSDateFormatter *f = [NSDateFormatter new];
    f.dateFormat = @"HH:mm dd/MM/yyyy";
    NSString *warn = (dock <= 4 && maxp <= 24) ? @"\n⚠️ Bản lưu này giống bố cục gốc của iOS (Dock ≤ 4, trang ≤ 24 icon): có thể đã bị lưu sau khi iOS xếp lại." : @"";
    return [NSString stringWithFormat:@"Bản lưu hiện tại: Dock %lu icon · %lu trang · %lu icon · trang nhiều nhất %lu icon · lưu lúc %@%@",
            (unsigned long)dock, (unsigned long)pages.count, (unsigned long)total, (unsigned long)maxp, d ? [f stringFromDate:d] : @"?", warn];
}

- (NSArray *)specifiers {
    if (!_specifiers) {
        _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
        for (PSSpecifier *sp in _specifiers) {
            if ([[sp propertyForKey:@"label"] isEqualToString:@"CẤU HÌNH"] || [sp.name isEqualToString:@"CẤU HÌNH"]) {
                NSString *old = [sp propertyForKey:@"footerText"] ?: @"";
                [sp setProperty:[NSString stringWithFormat:@"%@\n\n%@", old, backupSummary()] forKey:@"footerText"];
            }
        }
    }
    return _specifiers;
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self reloadSpecifiers];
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
