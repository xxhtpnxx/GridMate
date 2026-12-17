// Trang "Cap app": vuot len icon A de mo app B
#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#import <notify.h>

@interface LSApplicationProxy : NSObject
@property (nonatomic, readonly) NSString *applicationIdentifier;
@property (nonatomic, readonly) NSString *localizedName;
@property (nonatomic, readonly) NSArray *appTags;
@end
@interface LSApplicationWorkspace : NSObject
+ (instancetype)defaultWorkspace;
- (NSArray *)allInstalledApplications;
@end
@interface UIImage (GMIcon)
+ (UIImage *)_applicationIconImageForBundleIdentifier:(NSString *)bundleID format:(int)format scale:(CGFloat)scale;
@end

@interface PSSpecifier (GMValues)
- (void)setValues:(NSArray *)values titles:(NSArray *)titles;
@end

#define kSuite CFSTR("com.gridmate.prefs")

static NSArray<NSDictionary *> *installedApps(void) {
    NSMutableArray *out = [NSMutableArray array];
    for (LSApplicationProxy *p in [[NSClassFromString(@"LSApplicationWorkspace") defaultWorkspace] allInstalledApplications]) {
        NSString *bid = p.applicationIdentifier, *name = p.localizedName;
        if (!bid.length || !name.length) continue;
        if ([p.appTags containsObject:@"hidden"]) continue;
        [out addObject:@{ @"id": bid, @"name": name }];
    }
    [out sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        return [a[@"name"] localizedCaseInsensitiveCompare:b[@"name"]];
    }];
    return out;
}

static NSDictionary *loadPairs(void) {
    CFPreferencesAppSynchronize(kSuite);
    id v = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("swipePairs"), kSuite));
    return [v isKindOfClass:[NSDictionary class]] ? v : @{};
}
static void savePairs(NSDictionary *pairs) {
    CFPreferencesSetAppValue(CFSTR("swipePairs"), (__bridge CFPropertyListRef)pairs, kSuite);
    CFPreferencesAppSynchronize(kSuite);
    notify_post("com.gridmate.prefs/changed");
}

// ---------- Man hinh chon app (co o tim kiem) ----------
@interface GMAppPicker : UITableViewController <UISearchBarDelegate>
@property (nonatomic, copy) void (^onPick)(NSDictionary *app);
@property (nonatomic, strong) NSArray<NSDictionary *> *all, *shown;
@end

@implementation GMAppPicker
- (void)viewDidLoad {
    [super viewDidLoad];
    self.all = self.shown = installedApps();
    UISearchBar *bar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 52)];
    bar.placeholder = @"Tìm app";
    bar.delegate = self;
    self.tableView.tableHeaderView = bar;
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
}
- (void)searchBar:(UISearchBar *)bar textDidChange:(NSString *)text {
    if (!text.length) self.shown = self.all;
    else self.shown = [self.all filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"name CONTAINS[cd] %@ OR id CONTAINS[cd] %@", text, text]];
    [self.tableView reloadData];
}
- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s { return self.shown.count; }
- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *c = [tv dequeueReusableCellWithIdentifier:@"app"] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"app"];
    NSDictionary *a = self.shown[ip.row];
    c.textLabel.text = a[@"name"];
    c.detailTextLabel.text = a[@"id"];
    c.detailTextLabel.textColor = UIColor.secondaryLabelColor;
    if ([UIImage respondsToSelector:@selector(_applicationIconImageForBundleIdentifier:format:scale:)])
        c.imageView.image = [UIImage _applicationIconImageForBundleIdentifier:a[@"id"] format:0 scale:UIScreen.mainScreen.scale];
    return c;
}
- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];
    NSDictionary *a = self.shown[ip.row];
    if (self.onPick) self.onPick(a);
}
@end

// ---------- Danh sach cap app ----------
@interface GMPairsController : PSListController
@end

@implementation GMPairsController

- (NSString *)nameFor:(NSString *)bid {
    for (NSDictionary *a in installedApps()) if ([a[@"id"] isEqualToString:bid]) return a[@"name"];
    return bid;
}

- (NSArray *)specifiers {
    if (!_specifiers) {
        NSMutableArray *specs = [NSMutableArray array];

        PSSpecifier *g = [PSSpecifier emptyGroupSpecifier];
        [g setProperty:@"Vuốt lên trên icon app chính để mở app phụ. Chạm bình thường vẫn mở app chính. Chạm vào một cặp để xoá." forKey:@"footerText"];
        [specs addObject:g];

        PSSpecifier *sw = [PSSpecifier preferenceSpecifierNamed:@"Bật vuốt lên icon" target:self set:@selector(setPreferenceValue:specifier:) get:@selector(readPreferenceValue:) detail:nil cell:PSSwitchCell edit:nil];
        [sw setProperty:@"swipeUpEnabled" forKey:@"key"];
        [sw setProperty:@YES forKey:@"default"];
        [sw setProperty:@"com.gridmate.prefs" forKey:@"defaults"];
        [sw setProperty:@"com.gridmate.prefs/changed" forKey:@"PostNotification"];
        [specs addObject:sw];

        PSSpecifier *g2 = [PSSpecifier groupSpecifierWithName:@"Các cặp app"];
        [specs addObject:g2];

        NSDictionary *pairs = loadPairs();
        for (NSString *main in [pairs.allKeys sortedArrayUsingSelector:@selector(compare:)]) {
            NSString *title = [NSString stringWithFormat:@"%@  →  %@", [self nameFor:main], [self nameFor:pairs[main]]];
            PSSpecifier *p = [PSSpecifier preferenceSpecifierNamed:title target:self set:nil get:nil detail:nil cell:PSButtonCell edit:nil];
            [p setProperty:main forKey:@"gmMain"];
            p.buttonAction = @selector(pairTapped:);
            [specs addObject:p];
        }

        PSSpecifier *add = [PSSpecifier preferenceSpecifierNamed:@"＋ Thêm cặp app" target:self set:nil get:nil detail:nil cell:PSButtonCell edit:nil];
        add.buttonAction = @selector(addPair);
        [specs addObject:add];

        _specifiers = specs;
    }
    return _specifiers;
}

- (void)pickWithTitle:(NSString *)title then:(void (^)(NSDictionary *app))done {
    GMAppPicker *picker = [[GMAppPicker alloc] initWithStyle:UITableViewStyleInsetGrouped];
    picker.title = title;
    __weak GMAppPicker *wp = picker;
    picker.onPick = ^(NSDictionary *app) { [wp dismissViewControllerAnimated:YES completion:^{ done(app); }]; };
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:picker];
    [self presentViewController:nav animated:YES completion:nil];
}

- (void)addPair {
    [self pickWithTitle:@"1. Chọn app chính" then:^(NSDictionary *main) {
        [self pickWithTitle:[NSString stringWithFormat:@"2. Vuốt lên %@ mở…", main[@"name"]] then:^(NSDictionary *alt) {
            if ([main[@"id"] isEqualToString:alt[@"id"]]) return;
            NSMutableDictionary *pairs = [loadPairs() mutableCopy];
            pairs[main[@"id"]] = alt[@"id"];
            savePairs(pairs);
            [self reloadSpecifiers];
        }];
    }];
}

- (void)pairTapped:(PSSpecifier *)spec {
    NSString *main = [spec propertyForKey:@"gmMain"];
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Xoá cặp này?" message:spec.name preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Huỷ" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Xoá" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) {
        NSMutableDictionary *pairs = [loadPairs() mutableCopy];
        [pairs removeObjectForKey:main];
        savePairs(pairs);
        [self reloadSpecifiers];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

@end

// ---------- Trang "Khoa app" ----------
static NSArray *loadLocked(void) {
    CFPreferencesAppSynchronize(kSuite);
    id v = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("lockedApps"), kSuite));
    return [v isKindOfClass:[NSArray class]] ? v : @[];
}
static void saveLocked(NSArray *apps) {
    CFPreferencesSetAppValue(CFSTR("lockedApps"), (__bridge CFPropertyListRef)apps, kSuite);
    CFPreferencesAppSynchronize(kSuite);
    notify_post("com.gridmate.prefs/changed");
}

@interface GMLockController : GMPairsController
@end

@implementation GMLockController

- (PSSpecifier *)gmSwitch:(NSString *)title key:(NSString *)key def:(BOOL)def {
    PSSpecifier *sw = [PSSpecifier preferenceSpecifierNamed:title target:self set:@selector(setPreferenceValue:specifier:) get:@selector(readPreferenceValue:) detail:nil cell:PSSwitchCell edit:nil];
    [sw setProperty:key forKey:@"key"];
    [sw setProperty:@(def) forKey:@"default"];
    [sw setProperty:@"com.gridmate.prefs" forKey:@"defaults"];
    [sw setProperty:@"com.gridmate.prefs/changed" forKey:@"PostNotification"];
    return sw;
}

- (NSArray *)specifiers {
    if (!_specifiers) {
        NSMutableArray *specs = [NSMutableArray array];

        PSSpecifier *g = [PSSpecifier emptyGroupSpecifier];
        [g setProperty:@"Mở app bị khoá phải quét Face ID. Quét không được thì nhập mật mã iPhone." forKey:@"footerText"];
        [specs addObject:g];
        [specs addObject:[self gmSwitch:@"Bật khoá app" key:@"lockEnabled" def:YES]];

        PSSpecifier *g2 = [PSSpecifier groupSpecifierWithName:@"Hỏi lại Face ID"];
        [g2 setProperty:@"\"Đến khi khoá máy\": mở khoá một lần, dùng thoải mái tới lúc khoá màn hình." forKey:@"footerText"];
        [specs addObject:g2];
        PSSpecifier *seg = [PSSpecifier preferenceSpecifierNamed:@"" target:self set:@selector(setPreferenceValue:specifier:) get:@selector(readPreferenceValue:) detail:nil cell:PSSegmentCell edit:nil];
        [seg setProperty:@[@0, @1, @2] forKey:@"validValues"];
        seg.titleDictionary = @{ @0: @"Mỗi lần mở", @1: @"Đến khi khoá máy", @2: @"Sau vài phút" };
        [seg setProperty:@[@"Mỗi lần mở", @"Đến khi khoá máy", @"Sau vài phút"] forKey:@"validTitles"];
        if ([seg respondsToSelector:@selector(setValues:titles:)])
            [seg setValues:@[@0, @1, @2] titles:@[@"Mỗi lần mở", @"Đến khi khoá máy", @"Sau vài phút"]];
        [seg setProperty:@"lockRelock" forKey:@"key"];
        [seg setProperty:@1 forKey:@"default"];
        [seg setProperty:@"com.gridmate.prefs" forKey:@"defaults"];
        [seg setProperty:@"com.gridmate.prefs/changed" forKey:@"PostNotification"];
        [specs addObject:seg];

        PSSpecifier *g3 = [PSSpecifier groupSpecifierWithName:@"Số phút (khi chọn \"Sau vài phút\")"];
        [specs addObject:g3];
        PSSpecifier *sl = [PSSpecifier preferenceSpecifierNamed:@"" target:self set:@selector(setPreferenceValue:specifier:) get:@selector(readPreferenceValue:) detail:nil cell:PSSliderCell edit:nil];
        [sl setProperty:@"lockMinutes" forKey:@"key"];
        [sl setProperty:@5 forKey:@"default"];
        [sl setProperty:@1 forKey:@"min"];
        [sl setProperty:@30 forKey:@"max"];
        [sl setProperty:@YES forKey:@"showValue"];
        [sl setProperty:@YES forKey:@"isSegmented"];
        [sl setProperty:@29 forKey:@"segmentCount"];
        [sl setProperty:@"com.gridmate.prefs" forKey:@"defaults"];
        [sl setProperty:@"com.gridmate.prefs/changed" forKey:@"PostNotification"];
        [specs addObject:sl];

        [specs addObject:[PSSpecifier emptyGroupSpecifier]];
        [specs addObject:[self gmSwitch:@"Che app bị khoá trong đa nhiệm" key:@"lockBlurSwitcher" def:YES]];
        [specs addObject:[self gmSwitch:@"Khoá cả app phụ (vuốt lên icon)" key:@"lockPairs" def:YES]];

        PSSpecifier *g4 = [PSSpecifier groupSpecifierWithName:@"App đang khoá"];
        [g4 setProperty:@"Chạm vào một app để bỏ khoá." forKey:@"footerText"];
        [specs addObject:g4];
        for (NSString *bid in loadLocked()) {
            PSSpecifier *p = [PSSpecifier preferenceSpecifierNamed:[@"🔒  " stringByAppendingString:[self nameFor:bid]] target:self set:nil get:nil detail:nil cell:PSButtonCell edit:nil];
            [p setProperty:bid forKey:@"gmApp"];
            p.buttonAction = @selector(lockedTapped:);
            [specs addObject:p];
        }
        PSSpecifier *add = [PSSpecifier preferenceSpecifierNamed:@"＋ Thêm app cần khoá" target:self set:nil get:nil detail:nil cell:PSButtonCell edit:nil];
        add.buttonAction = @selector(addLocked);
        [specs addObject:add];

        _specifiers = specs;
    }
    return _specifiers;
}

- (void)addLocked {
    [self pickWithTitle:@"Chọn app cần khoá" then:^(NSDictionary *app) {
        NSMutableArray *a = [loadLocked() mutableCopy];
        if (![a containsObject:app[@"id"]]) [a addObject:app[@"id"]];
        saveLocked(a);
        [self reloadSpecifiers];
    }];
}

- (void)lockedTapped:(PSSpecifier *)spec {
    NSString *bid = [spec propertyForKey:@"gmApp"];
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Bỏ khoá app này?" message:[self nameFor:bid] preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Huỷ" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Bỏ khoá" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) {
        NSMutableArray *l = [loadLocked() mutableCopy];
        [l removeObject:bid];
        saveLocked(l);
        [self reloadSpecifiers];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

@end
