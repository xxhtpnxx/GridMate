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
