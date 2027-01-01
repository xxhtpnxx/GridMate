// GridMate 2.8 - tuy chinh luoi man hinh chinh va Dock (iOS 15-16, rootless)
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "GMShared.h"
#import <LocalAuthentication/LocalAuthentication.h>

typedef struct SBIconImageInfo {
    CGSize size;
    CGFloat scale;
    CGFloat continuousCornerRadius;
} SBIconImageInfo;

@interface SBIconListGridLayoutConfiguration : NSObject
@end
@interface SBIconListFlowLayout : NSObject
- (SBIconListGridLayoutConfiguration *)layoutConfiguration;
@end
@interface SBIconView : UIView
- (void)setLabelHidden:(BOOL)hidden;
@end
@interface SBIconListView : UIView
@end
@interface SBDockView : UIView
@end
@interface SBRootFolderView : UIView
@end
@interface SBFolderScrollAccessoryView : UIView
@end
@interface SBIconBadgeView : UIView
@end
@interface SBIconListView (GM)
- (void)layoutIconsNow;
@end
@interface UIApplication (GM)
- (void)_relaunchSpringBoardNow;
@end
@interface FBSSystemService : NSObject
+ (instancetype)sharedService;
- (void)sendActions:(NSSet *)actions withResult:(id)result;
@end
@interface UIApplication (GMLock)
- (void)_simulateLockButtonPress;
@end
@interface SBLockScreenManager : NSObject
+ (instancetype)sharedInstance;
- (void)lockUIFromSource:(int)source withOptions:(id)options;
@end
@interface SBCoverSheetPresentationManager : NSObject
+ (instancetype)sharedInstance;
- (void)setCoverSheetPresented:(BOOL)presented animated:(BOOL)animated withCompletion:(id)completion;
@end
@interface SBSRelaunchAction : NSObject
+ (instancetype)actionWithReason:(NSString *)reason options:(NSUInteger)options targetURL:(NSURL *)url;
@end

#define kSuite         CFSTR("com.gridmate.prefs")
#define kNotifyPrefs   "com.gridmate.prefs/changed"
#define kNotifySave    "com.gridmate/save"
#define kNotifyRestore "com.gridmate/restore"
#define kNotifyEditor  "com.gridmate/editor"

static NSString *const kIconState   = @"/var/mobile/Library/SpringBoard/IconState.plist";
static NSString *const kDesired     = @"/var/mobile/Library/SpringBoard/DesiredIconState.plist";
static NSString *const kDir         = @"/var/mobile/Library/GridMate";
static NSString *const kBackup      = @"/var/mobile/Library/GridMate/IconState.plist";
static NSString *const kPrefsBackup = @"/var/mobile/Library/GridMate/Settings.plist";
static NSString *const kRestoreFlag = @"/var/mobile/Library/GridMate/.restore";

// ================= Cai dat =================
NSDictionary *GMDefaults(void) {
    static NSDictionary *d;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        d = @{ @"enabled": @YES, @"homeRows": @6, @"homeCols": @4, @"dockRows": @1, @"dockCols": @4,
               @"iconScale": @1.0, @"dockRowHeight": @90.0,
               @"homeHSpace": @0.0, @"homeVSpace": @0.0, @"homeTopOffset": @0.0,
               @"dockHSpace": @0.0, @"dockVSpace": @0.0,
               @"hideDockBg": @NO, @"showDockLabels": @NO, @"hideHomeLabels": @NO,
               @"hideSearch": @NO, @"hidePageDots": @NO,
               @"scaleLabels": @YES, @"labelScale": @1.0, @"badgeScale": @1.0,
               @"lockLayout": @NO, @"editorGesture": @YES, @"gestureLock": @YES, @"gestureNotif": @YES, @"gestureSearch2": @YES, @"badgeCap": @YES, @"animSpeedOn": @NO, @"animSpeed": @1.5, @"noHomeZoom": @NO, @"closeAllButton": @YES, @"closeAllKeepMusic": @YES, @"closeAllSize": @40.0, @"swipeUpEnabled": @YES, @"pageEffect": @0, @"tapRipple": @YES, @"tapHaptic": @YES, @"lockEnabled": @YES, @"lockRelock": @1, @"lockMinutes": @5, @"lockBlurSwitcher": @YES, @"lockPairs": @YES, @"autoBackup": @YES, @"autoRepair": @YES,
               @"stripEnabled": @YES, @"stripWeather": @YES, @"stripSearch": @YES, @"stripStats": @YES, @"stripHeight": @32.0, @"stripOffset": @0.0,
               @"statsInterval": @3, @"weatherCity": @1, @"weatherInterval": @30, @"weatherName": @"", @"weatherLat": @"", @"weatherLon": @"",
               @"azEnabled": @YES, @"azMode": @0, @"stripSearchStyle": @0, @"stripRadius": @10.0 };
    });
    return d;
}

static BOOL enabled, hideDockBg, showDockLabels, hideHomeLabels, hideSearch, hidePageDots, scaleLabels, lockLayout, editorGesture, gestureLock, gestureNotif, gestureSearch2, badgeCap, animSpeedOn, noHomeZoom, closeAllButton, closeAllKeepMusic;
static CGFloat animSpeed = 1.5, closeAllSize = 40;
static BOOL swipeUpEnabled = YES, tapRipple = YES, tapHaptic = YES, lockEnabled = YES, lockBlurSwitcher = YES, lockPairs = YES;
static NSInteger lockRelock = 1, lockMinutes = 5;
static BOOL autoBackup = YES, autoRepair = YES;
static NSSet *gLockedApps;
static NSInteger pageEffect = 0;
static NSDictionary *gPairs;
static NSInteger homeRows, homeCols, dockRows, dockCols;
static CGFloat iconScale, labelScale, badgeScale, dockRowHeight;
static CGFloat homeHSpace, homeVSpace, homeTopOffset, dockHSpace, dockVSpace;

id GMGetPref(NSString *key) {
    id v = CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)key, kSuite));
    return v ?: GMDefaults()[key];
}

static void loadPrefs(void) {
    CFPreferencesAppSynchronize(kSuite);
    enabled        = [GMGetPref(@"enabled") boolValue];
    homeRows       = MAX(1, MIN([GMGetPref(@"homeRows") integerValue], 12));
    homeCols       = MAX(1, MIN([GMGetPref(@"homeCols") integerValue], 10));
    dockRows       = MAX(1, MIN([GMGetPref(@"dockRows") integerValue], 4));
    dockCols       = MAX(1, MIN([GMGetPref(@"dockCols") integerValue], 10));
    iconScale      = MAX(0.5, MIN([GMGetPref(@"iconScale") doubleValue], 1.5));
    labelScale     = MAX(0.3, MIN([GMGetPref(@"labelScale") doubleValue], 1.5));
    badgeScale     = MAX(0.3, MIN([GMGetPref(@"badgeScale") doubleValue], 1.5));
    dockRowHeight  = [GMGetPref(@"dockRowHeight") doubleValue];
    homeHSpace     = [GMGetPref(@"homeHSpace") doubleValue];
    homeVSpace     = [GMGetPref(@"homeVSpace") doubleValue];
    homeTopOffset  = [GMGetPref(@"homeTopOffset") doubleValue];
    dockHSpace     = [GMGetPref(@"dockHSpace") doubleValue];
    dockVSpace     = [GMGetPref(@"dockVSpace") doubleValue];
    hideDockBg     = [GMGetPref(@"hideDockBg") boolValue];
    showDockLabels = [GMGetPref(@"showDockLabels") boolValue];
    hideHomeLabels = [GMGetPref(@"hideHomeLabels") boolValue];
    hideSearch     = [GMGetPref(@"hideSearch") boolValue];
    hidePageDots   = [GMGetPref(@"hidePageDots") boolValue];
    // Khung tren Dock nam dung cho o Tim kiem goc => an han o goc + cham trang de khong chong len nhau
    if ([GMGetPref(@"stripEnabled") boolValue] && ([GMGetPref(@"stripWeather") boolValue] || [GMGetPref(@"stripSearch") boolValue] || [GMGetPref(@"stripStats") boolValue])) {
        hideSearch = YES;
        hidePageDots = YES;
    }
    scaleLabels    = [GMGetPref(@"scaleLabels") boolValue];
    lockLayout     = [GMGetPref(@"lockLayout") boolValue];
    editorGesture  = [GMGetPref(@"editorGesture") boolValue];
    gestureLock    = [GMGetPref(@"gestureLock") boolValue];
    gestureNotif   = [GMGetPref(@"gestureNotif") boolValue];
    gestureSearch2 = [GMGetPref(@"gestureSearch2") boolValue];
    badgeCap       = [GMGetPref(@"badgeCap") boolValue];
    animSpeedOn    = [GMGetPref(@"animSpeedOn") boolValue];
    animSpeed      = MAX(1.0, MIN([GMGetPref(@"animSpeed") doubleValue], 3.0));
    noHomeZoom     = [GMGetPref(@"noHomeZoom") boolValue];
    closeAllButton = [GMGetPref(@"closeAllButton") boolValue];
    closeAllKeepMusic = [GMGetPref(@"closeAllKeepMusic") boolValue];
    closeAllSize   = MAX(28, MIN([GMGetPref(@"closeAllSize") doubleValue], 60));
    swipeUpEnabled = [GMGetPref(@"swipeUpEnabled") boolValue];
    pageEffect     = MAX(0, MIN([GMGetPref(@"pageEffect") integerValue], 4));
    tapRipple      = [GMGetPref(@"tapRipple") boolValue];
    tapHaptic      = [GMGetPref(@"tapHaptic") boolValue];
    lockEnabled    = [GMGetPref(@"lockEnabled") boolValue];
    lockRelock     = [GMGetPref(@"lockRelock") integerValue];
    lockMinutes    = MAX(1, [GMGetPref(@"lockMinutes") integerValue]);
    lockBlurSwitcher = [GMGetPref(@"lockBlurSwitcher") boolValue];
    lockPairs      = [GMGetPref(@"lockPairs") boolValue];
    autoBackup     = [GMGetPref(@"autoBackup") boolValue];
    autoRepair     = [GMGetPref(@"autoRepair") boolValue];
    id la = GMGetPref(@"lockedApps");
    gLockedApps = [la isKindOfClass:[NSArray class]] ? [NSSet setWithArray:la] : [NSSet set];
    id pairs = GMGetPref(@"swipePairs");
    gPairs = [pairs isKindOfClass:[NSDictionary class]] ? pairs : @{};
}

// ================= Theo doi cac view de cap nhat truc tiep =================
static NSHashTable *gListViews, *gDockViews, *gAccessoryViews, *gHiddenBySearch;
static __weak UIView *gRootFolderView;

static void track(NSHashTable * __strong *table, id obj) {
    if (!*table) *table = [NSHashTable weakObjectsHashTable];
    [*table addObject:obj];
}

typedef NS_ENUM(NSInteger, GMLocation) { GMOther, GMRoot, GMDock };
static void attachIconSwipe(UIView *iv);
static BOOL GMIsLocked(NSString *bid);
static void GMRequireAuth(NSString *bid, void (^proceed)(void));
static void updateSwitcherBlur(UIView *container);
static char kLocationKey;

static GMLocation locationFromString(NSString *loc) {
    if (![loc isKindOfClass:[NSString class]]) return GMOther;
    if ([loc isEqualToString:@"SBIconLocationRoot"]) return GMRoot;
    if ([loc rangeOfString:@"Dock"].location != NSNotFound) return GMDock;
    return GMOther;
}
// Vi tri dang duoc tao (dat TRUOC khi SpringBoard dung lay out) de cac gia tri doc
// trong luc khoi tao (vd suc chua trang) da dung so hang/cot cua GridMate.
static NSString *gPendingLocation;
static GMLocation locationOf(id config) {
    NSString *loc = objc_getAssociatedObject(config, &kLocationKey);
    if (!loc && gPendingLocation && config) {
        loc = gPendingLocation;
        objc_setAssociatedObject(config, &kLocationKey, loc, OBJC_ASSOCIATION_COPY_NONATOMIC);
    }
    return locationFromString(loc);
}
static GMLocation iconViewLocation(UIView *iv) {
    NSString *loc = nil;
    @try { if ([iv respondsToSelector:@selector(location)]) loc = [iv valueForKey:@"location"]; } @catch (NSException *e) {}
    return locationFromString(loc);
}
static BOOL isClass(UIView *v, NSString *name) {
    Class c = NSClassFromString(name);
    return c && [v isKindOfClass:c];
}
static BOOL nameHas(UIView *v, NSString *part) {
    return [NSStringFromClass([v class]) rangeOfString:part].location != NSNotFound;
}
static UIView *iconViewAncestor(UIView *v) {
    for (UIView *s = v.superview; s; s = s.superview) if (isClass(s, @"SBIconView")) return s;
    return nil;
}
static BOOL insideDock(UIView *v) {
    for (UIView *s = v.superview; s; s = s.superview) if (isClass(s, @"SBDockView")) return YES;
    return NO;
}

// ================= Luoi: hang, cot, icon, khoang cach =================
%hook SBHDefaultIconListLayoutProvider
- (id)makeLayoutForIconLocation:(NSString *)location {
    NSString *prev = gPendingLocation;
    gPendingLocation = location;
    id layout = %orig;
    gPendingLocation = prev;
    if ([layout respondsToSelector:@selector(layoutConfiguration)]) {
        id config = [layout layoutConfiguration];
        if (config) objc_setAssociatedObject(config, &kLocationKey, location, OBJC_ASSOCIATION_COPY_NONATOMIC);
    }
    return layout;
}
%end

%hook SBIconListGridLayoutConfiguration
- (NSUInteger)numberOfPortraitRows {
    if (!enabled) return %orig;
    switch (locationOf(self)) {
        case GMRoot: return homeRows;
        case GMDock: return dockRows;
        default:     return %orig;
    }
}
- (NSUInteger)numberOfPortraitColumns {
    if (!enabled) return %orig;
    switch (locationOf(self)) {
        case GMRoot: return homeCols;
        case GMDock: return dockCols;
        default:     return %orig;
    }
}
- (SBIconImageInfo)iconImageInfo {
    SBIconImageInfo info = %orig;
    if (enabled && iconScale != 1.0 && locationOf(self) != GMOther) {
        info.size.width  *= iconScale;
        info.size.height *= iconScale;
        info.continuousCornerRadius *= iconScale;
    }
    return info;
}
// Man hinh chinh: icon chia deu trong vung le => doi le = doi khoang cach
- (UIEdgeInsets)portraitLayoutInsets {
    UIEdgeInsets in = %orig;
    if (!enabled || locationOf(self) != GMRoot) return in;
    CGFloat dx = homeHSpace * MAX(homeCols - 1, 0) / 2.0;
    CGFloat dy = homeVSpace * MAX(homeRows - 1, 0) / 2.0;
    in.left -= dx; in.right -= dx;
    in.top  -= dy; in.bottom -= dy;
    in.top  += homeTopOffset; in.bottom -= homeTopOffset;
    return in;
}
%end

// Ban sao cau hinh luoi phai giu nhan vi tri, neu khong se ve suc chua mac dinh (24 icon)
static void installLayoutSafety(void) {
    Class cfg = NSClassFromString(@"SBIconListGridLayoutConfiguration");
    SEL cp = @selector(copyWithZone:);
    Method m = cfg ? class_getInstanceMethod(cfg, cp) : NULL;
    if (m) {
        IMP orig = method_getImplementation(m);
        IMP repl = imp_implementationWithBlock(^id(id me, void *zone) {
            id copy = ((id (*)(id, SEL, void *))orig)(me, cp, zone);
            NSString *loc = objc_getAssociatedObject(me, &kLocationKey);
            if (copy && copy != me && loc) objc_setAssociatedObject(copy, &kLocationKey, loc, OBJC_ASSOCIATION_COPY_NONATOMIC);
            return copy;
        });
        if (!class_addMethod(cfg, cp, repl, method_getTypeEncoding(m))) method_setImplementation(m, repl);
    }
    // Suc chua toi da cua trang = hang x cot cua GridMate
    Class flow = NSClassFromString(@"SBIconListFlowLayout");
    SEL mx = NSSelectorFromString(@"maximumIconCount");
    Method mm = flow ? class_getInstanceMethod(flow, mx) : NULL;
    if (mm) {
        char *ret = method_copyReturnType(mm);
        BOOL isInt = ret && strchr("QqILil", ret[0]);
        free(ret);
        if (isInt) {
            IMP orig = method_getImplementation(mm);
            IMP repl = imp_implementationWithBlock(^NSUInteger(id me) {
                NSUInteger v = ((NSUInteger (*)(id, SEL))orig)(me, mx);
                if (!enabled || ![me respondsToSelector:@selector(layoutConfiguration)]) return v;
                GMLocation l = locationOf([me layoutConfiguration]);
                if (l == GMRoot) return MAX(v, (NSUInteger)(homeRows * homeCols));
                if (l == GMDock) return MAX(v, (NSUInteger)(dockRows * dockCols));
                return v;
            });
            if (!class_addMethod(flow, mx, repl, method_getTypeEncoding(mm))) method_setImplementation(mm, repl);
        }
    }
}


// ================= Suc chua that cua Dock / trang (model) - iOS 15/16 =================
// Model danh sach icon duoc tao LUC NAP bo cuc voi luoi goc (Dock 4, trang 4x6). Neu khong
// sua o day, iOS se day icon thua ra ngoai roi ghi de file bo cuc.
typedef struct { unsigned short columns; unsigned short rows; } GMGridSize;
static BOOL gmIsRootFolderClass(Class c) {
    Class root = objc_getClass("SBRootFolder");
    return root && c && (c == root || [c isSubclassOfClass:root]);
}
static GMGridSize (*gOrigDockGrid)(id, SEL);
static GMGridSize (*gOrigMgrGrid)(id, SEL, Class);
static GMGridSize (*gOrigModelGrid)(id, SEL, Class);

static GMGridSize gmDockGrid(id self, SEL _cmd) {
    GMGridSize g = gOrigDockGrid(self, _cmd);
    if (!enabled) return g;
    // Dock nhieu hang: tong o >= hang x cot
    unsigned short c = (unsigned short)MAX(g.columns, dockCols), r = (unsigned short)MAX(g.rows, dockRows);
    g.columns = c; g.rows = r;
    return g;
}
static GMGridSize gmRootGrid(Class folderClass, GMGridSize g) {
    if (!enabled || !gmIsRootFolderClass(folderClass)) return g;
    g.columns = (unsigned short)homeCols;
    g.rows = (unsigned short)homeRows;
    return g;
}
static GMGridSize gmMgrGrid(id self, SEL _cmd, Class fc) { return gmRootGrid(fc, gOrigMgrGrid(self, _cmd, fc)); }
static GMGridSize gmModelGrid(id self, SEL _cmd, Class fc) { return gmRootGrid(fc, gOrigModelGrid(self, _cmd, fc)); }

// Chi hook khi phuong thuc ton tai va dung kieu {SS}, tranh van tren ban iOS khac
static void gmHookGrid(const char *cls, const char *selName, int argc, IMP repl, IMP *orig) {
    Class c = objc_getClass(cls);
    SEL sel = sel_registerName(selName);
    Method m = c ? class_getInstanceMethod(c, sel) : NULL;
    if (!m) return;
    char ret[64] = {0};
    method_getReturnType(m, ret, sizeof ret);
    if (!strstr(ret, "=SS}") || (int)method_getNumberOfArguments(m) != argc) return;
    if (argc == 3) { char a[16] = {0}; method_getArgumentType(m, 2, a, sizeof a); if (a[0] != '#') return; }
    *orig = method_getImplementation(m);
    if (!class_addMethod(c, sel, repl, method_getTypeEncoding(m))) method_setImplementation(m, repl);
}

static void installCapacityHooks(void) {
    gmHookGrid("SBDockIconListModel", "gridSize", 2, (IMP)gmDockGrid, (IMP *)&gOrigDockGrid);
    gmHookGrid("SBHIconManager", "listGridSizeForFolderClass:", 3, (IMP)gmMgrGrid, (IMP *)&gOrigMgrGrid);
    gmHookGrid("SBHIconModel", "listGridSizeForFolderClass:", 3, (IMP)gmModelGrid, (IMP *)&gOrigModelGrid);
}

// ================= Khoi phuc bo cuc khi SpringBoard dang chay (importState) =================
@interface NSObject (GMIconState)
- (NSURL *)currentIconStateURL;
- (BOOL)importState:(id)state;
- (void)noteIconStateChangedExternally;
- (id)dockListView;
- (id)iconManager;
- (id)icons;
- (void)setAutomaticallyAdjustsLayoutMetricsToFit:(BOOL)v;
@end

static id gmIconController(void) {
    Class ic = objc_getClass("SBIconController");
    return [ic respondsToSelector:@selector(sharedInstance)] ? [ic performSelector:@selector(sharedInstance)] : nil;
}
static id gmDockListView(void) {
    id ctl = gmIconController();
    id mgr = [ctl respondsToSelector:@selector(iconManager)] ? [ctl iconManager] : nil;
    id dock = [mgr respondsToSelector:@selector(dockListView)] ? [mgr dockListView] : nil;
    if (!dock && [ctl respondsToSelector:@selector(dockListView)]) dock = [ctl dockListView];
    return dock;
}
static id gmModelOfList(id lv) {
    for (NSString *k in @[@"model", @"iconListModel", @"displayedModel"])
        if ([lv respondsToSelector:NSSelectorFromString(k)]) { id m = [lv valueForKey:k]; if (m) return m; }
    return nil;
}

// Mo rong luoi THAT cua model Dock (model giu luoi rieng, sua getter thoi la chua du)
static void GMPatchDockGrid(void) {
    if (!enabled) return;
    id dock = gmDockListView();
    if (!dock) return;
    if ([dock respondsToSelector:@selector(setAutomaticallyAdjustsLayoutMetricsToFit:)])
        [dock setAutomaticallyAdjustsLayoutMetricsToFit:NO];
    id model = gmModelOfList(dock);
    SEL setG = sel_registerName("setGridSize:");
    Method m = model ? class_getInstanceMethod([model class], setG) : NULL;
    if (m && method_getNumberOfArguments(m) == 3) {
        char a[64] = {0};
        method_getArgumentType(m, 2, a, sizeof a);
        if (strstr(a, "=SS}")) {
            GMGridSize g = { (unsigned short)dockCols, (unsigned short)dockRows };
            ((void (*)(id, SEL, GMGridSize))objc_msgSend)(model, setG, g);
        }
    }
    [(UIView *)dock setNeedsLayout];
}

static NSUInteger gmLiveDockCount(void) {
    id model = gmModelOfList(gmDockListView());
    id icons = [model respondsToSelector:@selector(icons)] ? [model icons] : nil;
    return [icons respondsToSelector:@selector(count)] ? [icons count] : 0;
}

static BOOL gHoldSaves;   // chan iOS ghi de file bang bo cuc da bi xep lai truoc khi kip khoi phuc

static NSString *liveIconStatePath(void) {
    Class st = objc_getClass("SBDefaultIconModelStore");
    id store = [st respondsToSelector:@selector(sharedInstance)] ? [st performSelector:@selector(sharedInstance)] : nil;
    NSURL *u = [store respondsToSelector:@selector(currentIconStateURL)] ? [store currentIconStateURL] : nil;
    return u.path.length ? u.path : kIconState;
}

static BOOL GMApplyIconState(NSDictionary *state) {
    if (!state.count) return NO;
    id ctl = gmIconController();
    id model = [ctl respondsToSelector:@selector(model)] ? [ctl performSelector:@selector(model)] : nil;
    BOOL ok = NO;
    @try {
        NSString *path = liveIconStatePath();
        GMPatchDockGrid();   // mo rong suc chua truoc khi nap
        ok = [state writeToFile:path atomically:YES];
        if ([model respondsToSelector:@selector(importState:)]) ok = [model importState:state] || ok;
        if (ok && [ctl respondsToSelector:@selector(noteIconStateChangedExternally)]) [ctl noteIconStateChangedExternally];
    } @catch (NSException *e) { ok = NO; }
    return ok;
}

// Chan luu trong luc cho khoi phuc
static IMP gOrigSaveState, gOrigSaveURL;
static void installSaveGuard(void) {
    Class c = objc_getClass("SBIconModelPropertyListFileStore");
    SEL s1 = sel_registerName("saveCurrentIconState:error:");
    Method m1 = c ? class_getInstanceMethod(c, s1) : NULL;
    if (m1 && method_getNumberOfArguments(m1) == 4) {
        gOrigSaveState = method_getImplementation(m1);
        method_setImplementation(m1, imp_implementationWithBlock(^BOOL(id me, id st, NSError **err) {
            if (gHoldSaves) return YES;
            return ((BOOL (*)(id, SEL, id, NSError **))gOrigSaveState)(me, s1, st, err);
        }));
    }
    SEL s2 = sel_registerName("_save:url:error:");
    Method m2 = c ? class_getInstanceMethod(c, s2) : NULL;
    if (m2 && method_getNumberOfArguments(m2) == 5) {
        gOrigSaveURL = method_getImplementation(m2);
        method_setImplementation(m2, imp_implementationWithBlock(^BOOL(id me, id st, NSURL *u, NSError **err) {
            if (gHoldSaves) return YES;
            return ((BOOL (*)(id, SEL, id, NSURL *, NSError **))gOrigSaveURL)(me, s2, st, u, err);
        }));
    }
}

// ================= Dock: khoang cach hang/cot (dich tung icon) =================
static void adjustDockSpacing(UIView *listView) {
    if (!insideDock(listView)) return;
    NSMutableArray<UIView *> *icons = [NSMutableArray array];
    for (UIView *v in listView.subviews) if (isClass(v, @"SBIconView")) [icons addObject:v];
    BOOL on = enabled && (dockHSpace != 0 || dockVSpace != 0);

    NSMutableArray<NSNumber *> *xs = [NSMutableArray array], *ys = [NSMutableArray array];
    void (^addUnique)(NSMutableArray *, CGFloat) = ^(NSMutableArray *arr, CGFloat val) {
        for (NSNumber *n in arr) if (fabs(n.doubleValue - val) < 6) return;
        [arr addObject:@(val)];
    };
    for (UIView *v in icons) { addUnique(xs, v.center.x); addUnique(ys, v.center.y); }
    [xs sortUsingSelector:@selector(compare:)];
    [ys sortUsingSelector:@selector(compare:)];
    NSInteger (^indexOf)(NSArray *, CGFloat) = ^NSInteger(NSArray *arr, CGFloat val) {
        for (NSInteger i = 0; i < (NSInteger)arr.count; i++) if (fabs([arr[i] doubleValue] - val) < 6) return i;
        return 0;
    };
    for (UIView *v in icons) {
        if (!on) { if (!CGAffineTransformIsIdentity(v.transform)) v.transform = CGAffineTransformIdentity; continue; }
        CGFloat col = indexOf(xs, v.center.x), row = indexOf(ys, v.center.y);
        CGFloat dx = (col - (xs.count - 1) / 2.0) * dockHSpace;
        CGFloat dy = (row - (ys.count - 1) / 2.0) * dockVSpace;
        v.transform = CGAffineTransformMakeTranslation(dx, dy);
    }
}

%hook SBIconListView
- (void)didMoveToWindow {
    %orig;
    if (((UIView *)self).window) track(&gListViews, self);
}
- (void)layoutSubviews {
    %orig;
    adjustDockSpacing((UIView *)self);
}
%end

// ================= Ten app + so thong bao =================
static BOOL insideDock(UIView *v);
// Icon Dock: dua vao location, va ca view cha (location doi tam thoi khi mo/dong app)
static GMLocation labelLocation(UIView *v) {
    GMLocation l = iconViewLocation(v);
    if (l != GMDock && v.window && insideDock(v)) return GMDock;
    return l;
}
static BOOL wantLabelHidden(UIView *v, BOOL orig) {
    if (!enabled) return orig;
    switch (labelLocation(v)) {
        case GMDock: return !showDockLabels;
        case GMRoot: return hideHomeLabels ? YES : orig;
        default:     return orig;
    }
}

// Ten app ve bang anh trong layer con => dung sublayerTransform (SpringBoard khong dat lai)
static void scaleLabelView(UIView *v, CGFloat sc) {
    CATransform3D t = CATransform3DIdentity;
    if (sc != 1.0) {
        t = CATransform3DTranslate(t, 0, -(1 - sc) * v.bounds.size.height / 2.0, 0);
        t = CATransform3DScale(t, sc, sc, 1);
    }
    if (!CATransform3DEqualToTransform(v.layer.sublayerTransform, t)) v.layer.sublayerTransform = t;
}
static CGFloat labelFactor(UIView *iconView) {
    if (!enabled || iconViewLocation(iconView) == GMOther) return 1.0;
    return (scaleLabels ? iconScale : 1.0) * labelScale;
}
static CGFloat badgeFactor(UIView *iconView) {
    if (!iconView || !enabled || iconViewLocation(iconView) == GMOther) return 1.0;
    return (scaleLabels ? MAX(iconScale, 0.6) : 1.0) * badgeScale;
}
static void walkIcon(UIView *root, UIView *iconView, int depth) {
    if (depth > 4) return;
    for (UIView *v in root.subviews) {
        if (nameHas(v, @"Badge")) {
            v.transform = CGAffineTransformIdentity; // di qua hook setTransform: ben duoi
        } else if (nameHas(v, @"Label")) {
            scaleLabelView(v, labelFactor(iconView));
        } else {
            walkIcon(v, iconView, depth + 1);
        }
    }
}
static void refreshIconView(UIView *iv) {
    if (!isClass(iv, @"SBIconView")) return;
    [(SBIconView *)iv setLabelHidden:NO];
    walkIcon(iv, iv, 0);
}

%hook SBIconView
- (void)setLabelHidden:(BOOL)hidden {
    %orig(wantLabelHidden((UIView *)self, hidden));
}
- (BOOL)allowsLabelArea {
    BOOL r = %orig;
    if (enabled && showDockLabels && labelLocation((UIView *)self) == GMDock) return YES;
    return r;
}
- (void)didMoveToWindow {
    %orig;
    if (((UIView *)self).window) { refreshIconView((UIView *)self); attachIconSwipe((UIView *)self); }
}
- (void)didMoveToSuperview {
    %orig;
    if (((UIView *)self).window) [(SBIconView *)self setLabelHidden:NO];
}
- (void)setLocation:(id)loc {
    %orig;
    if (enabled && showDockLabels) [(SBIconView *)self setLabelHidden:NO];
}
- (void)layoutSubviews {
    %orig;
    UIView *me = (UIView *)self;
    // Tu sua: icon Dock dang bi an ten thi hien lai
    if (enabled && showDockLabels && me.window && !me.layer.animationKeys.count && labelLocation(me) == GMDock) {
        BOOL hiddenNow = NO;
        @try { if ([me respondsToSelector:@selector(isLabelHidden)]) hiddenNow = [[me valueForKey:@"labelHidden"] boolValue]; } @catch (NSException *e) {}
        if (hiddenNow) [(SBIconView *)self setLabelHidden:NO];
        for (UIView *v in me.subviews) if (nameHas(v, @"Label") && (v.hidden || v.alpha < 0.01)) { v.hidden = NO; v.alpha = 1; }
    }
    walkIcon(me, me, 0);
}
%end

// So thong bao ve tren chinh layer cua no => phai scale ca view.
// Moi lan SpringBoard dat transform (hieu ung hien badge...) ta nhan them he so.
%hook SBIconBadgeView
- (void)setTransform:(CGAffineTransform)t {
    CGFloat f = badgeFactor(iconViewAncestor((UIView *)self));
    %orig(f == 1.0 ? t : CGAffineTransformScale(t, f, f));
}
- (void)didMoveToWindow {
    %orig;
    if (((UIView *)self).window) ((UIView *)self).transform = CGAffineTransformIdentity;
}
%end

// ================= Dock: chieu cao + nen =================
static void applyDockBg(UIView *dock) {
    BOOL hide = enabled && hideDockBg;
    for (UIView *v in dock.subviews) {
        if (nameHas(v, @"IconList")) continue;
        if (nameHas(v, @"Material") || nameHas(v, @"Background") || nameHas(v, @"Backdrop") || nameHas(v, @"Platter"))
            v.hidden = hide;
    }
    @try {
        UIView *bg = [dock valueForKey:@"backgroundView"];
        if ([bg isKindOfClass:[UIView class]]) bg.hidden = hide;
    } @catch (NSException *e) {}
}

%hook SBDockView
- (double)dockHeight {
    double h = %orig;
    if (enabled && dockRows > 1) h += (dockRows - 1) * (dockRowHeight * MAX(iconScale, 0.7) + dockVSpace);
    return h;
}
- (void)setBackgroundAlpha:(double)a {
    %orig((enabled && hideDockBg) ? 0.0 : a);
}
- (void)layoutSubviews {
    %orig;
    applyDockBg((UIView *)self);
}
- (void)didMoveToWindow {
    %orig;
    if (((UIView *)self).window) {
        track(&gDockViews, self);
        applyDockBg((UIView *)self);
        dispatch_async(dispatch_get_main_queue(), ^{ GMPatchDockGrid(); });
    }
}
%end

// ================= O Tim kiem + cham trang =================
static BOOL isPageControl(UIView *v) {
    return [v isKindOfClass:[UIPageControl class]] || nameHas(v, @"PageControl");
}
static BOOL containsPageControl(UIView *v) {
    if (isPageControl(v)) return YES;
    for (UIView *c in v.subviews) if (containsPageControl(c)) return YES;
    return NO;
}
static void gmHide(UIView *v) {
    if (!v.hidden) { v.hidden = YES; track(&gHiddenBySearch, v); }
}
static void stripBackgrounds(UIView *root) {
    for (UIView *v in root.subviews) {
        if (nameHas(v, @"Platter") || nameHas(v, @"Material") || nameHas(v, @"Background") ||
            nameHas(v, @"Backdrop") || nameHas(v, @"VisualEffect")) gmHide(v);
        else stripBackgrounds(v);
    }
}
static void hideSearchViews(UIView *root) {
    for (UIView *v in root.subviews) {
        if (isPageControl(v)) {
            if (hidePageDots) gmHide(v);
            else {
                if ([v isKindOfClass:[UIPageControl class]])
                    ((UIPageControl *)v).backgroundStyle = UIPageControlBackgroundStyleMinimal;
                stripBackgrounds(v);
            }
        } else if (containsPageControl(v)) {
            hideSearchViews(v);
        } else {
            gmHide(v);
        }
    }
}
static void updateAccessoryView(UIView *acc) {
    if (enabled && (hideSearch || hidePageDots)) {
        hideSearchViews(acc);
    } else if (gHiddenBySearch.count) {
        for (UIView *v in gHiddenBySearch.allObjects) v.hidden = NO;
        [gHiddenBySearch removeAllObjects];
    }
}

%hook SBFolderScrollAccessoryView
- (void)layoutSubviews {
    %orig;
    updateAccessoryView((UIView *)self);
}
- (void)didMoveToWindow {
    %orig;
    if (((UIView *)self).window) { track(&gAccessoryViews, self); updateAccessoryView((UIView *)self); }
}
%end

// ================= Cap nhat truc tiep =================
static void updateSearchPull(UIView *root, int depth);
static void GMRelayoutAll(void) {
    for (UIView *lv in gListViews.allObjects) {
        if ([lv respondsToSelector:@selector(layoutIconsNow)]) [lv performSelector:@selector(layoutIconsNow)];
        [lv setNeedsLayout];
        for (UIView *iv in lv.subviews) { refreshIconView(iv); [iv setNeedsLayout]; }
        [lv layoutIfNeeded];
        adjustDockSpacing(lv);
    }
    for (UIView *d in gDockViews.allObjects) {
        applyDockBg(d);
        [d setNeedsLayout];
        [d.superview setNeedsLayout];
        [d.superview layoutIfNeeded];
    }
    for (UIView *a in gAccessoryViews.allObjects) updateAccessoryView(a);
    updateSearchPull(gRootFolderView, 0);
}

void GMSetPref(NSString *key, id value) {
    CFPreferencesSetAppValue((__bridge CFStringRef)key, (__bridge CFPropertyListRef)value, kSuite);
    CFPreferencesAppSynchronize(kSuite);
    loadPrefs();
    GMRelayoutAll();
    GMWidgetsPrefsChanged(gRootFolderView);
}

static void GMPatchDockGrid(void);
static void prefsChanged(void) {
    loadPrefs();
    GMPatchDockGrid();
    GMRelayoutAll();
    UIView *root = gRootFolderView;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ GMWidgetsPrefsChanged(root); });
}

// ================= Luu / khoi phuc bo cuc =================
static void ensureDir(void) {
    [[NSFileManager defaultManager] createDirectoryAtPath:kDir withIntermediateDirectories:YES attributes:nil error:nil];
}
static void copyOver(NSString *src, NSString *dst) {
    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm fileExistsAtPath:src]) return;
    [fm removeItemAtPath:dst error:nil];
    [fm copyItemAtPath:src toPath:dst error:nil];
}

// Bat SpringBoard ghi bo cuc hien tai xuong file truoc khi sao luu
static void forceSaveIconState(void) {
    Class ic = NSClassFromString(@"SBIconController");
    id ctl = [ic respondsToSelector:@selector(sharedInstance)] ? [ic performSelector:@selector(sharedInstance)] : nil;
    NSMutableArray *targets = [NSMutableArray array];
    for (NSString *k in @[@"iconManager", @"model", @"iconModel"]) {
        id o = nil;
        @try { if ([ctl respondsToSelector:NSSelectorFromString(k)]) o = [ctl valueForKey:k]; } @catch (NSException *e) {}
        if (o) [targets addObject:o];
        id inner = nil;
        @try { if ([o respondsToSelector:@selector(iconModel)]) inner = [o valueForKey:@"iconModel"]; } @catch (NSException *e) {}
        if (inner) [targets addObject:inner];
    }
    for (id t in targets)
        for (NSString *sn in @[@"saveIconState", @"_saveIconState", @"saveIconStateIfNeeded"]) {
            SEL sel = NSSelectorFromString(sn);
            if ([t respondsToSelector:sel]) { ((void (*)(id, SEL))objc_msgSend)(t, sel); break; }
        }
}

static void backupNow(void) {
    ensureDir();
    NSString *live = liveIconStatePath();
    NSDictionary *cur = [NSDictionary dictionaryWithContentsOfFile:live];
    if (cur.count) [cur writeToFile:kBackup atomically:YES]; else copyOver(kIconState, kBackup);
    CFPreferencesAppSynchronize(kSuite);
    NSMutableDictionary *s = [NSMutableDictionary dictionary];
    for (NSString *k in GMDefaults()) s[k] = GMGetPref(k);
    [s writeToFile:kPrefsBackup atomically:YES];
}

void GMSaveLayout(void) {
    forceSaveIconState();
    // Doi SpringBoard ghi xong file roi moi chep
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ backupNow(); });
}

static BOOL GMLayoutLooksHealthy(NSDictionary *cur);
// Tu sao luu moi lan khoa may (chi khi bo cuc dang dung, khong luu ban bi xep lai)
static void autoBackupOnLock(void) {
    if (!enabled || !autoBackup) return;
    forceSaveIconState();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        NSDictionary *cur = [NSDictionary dictionaryWithContentsOfFile:kIconState];
        if (cur && GMLayoutLooksHealthy(cur)) backupNow();
    });
}

static void markRestore(void) {
    ensureDir();
    [[NSData data] writeToFile:kRestoreFlag atomically:YES];
    NSDictionary *s = [NSDictionary dictionaryWithContentsOfFile:kPrefsBackup];
    for (NSString *k in s) CFPreferencesSetAppValue((__bridge CFStringRef)k, (__bridge CFPropertyListRef)s[k], kSuite);
    CFPreferencesAppSynchronize(kSuite);
}

void GMRespring(void) {
    id app = [UIApplication sharedApplication];
    if ([app respondsToSelector:@selector(_relaunchSpringBoardNow)]) {
        [app performSelector:@selector(_relaunchSpringBoardNow)];
        return;
    }
    Class relaunch = NSClassFromString(@"SBSRelaunchAction");
    Class service  = NSClassFromString(@"FBSSystemService");
    id action = [relaunch actionWithReason:@"RestartRenderServer" options:4 targetURL:nil];
    [[service sharedService] sendActions:[NSSet setWithObject:action] withResult:nil];
}

void GMRestoreAndRespring(void) {
    markRestore();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ GMRespring(); });
}

// ---- Phat hien bo cuc bi iOS xep lai khi GridMate khong chay (tat tweak / Safe Mode) ----
static NSUInteger pageCount(id page) { return [page isKindOfClass:[NSArray class]] ? [(NSArray *)page count] : 0; }
static NSUInteger maxPageSize(NSDictionary *st) {
    NSUInteger m = 0;
    for (id pg in st[@"iconLists"]) m = MAX(m, pageCount(pg));
    return m;
}
// iOS goc: Dock toi da 4 icon, moi trang toi da 24 icon. Neu ban sao luu co Dock/trang lon hon
// ma file hien tai lai "vua khit" kieu goc => bo cuc vua bi xep lai.
static BOOL layoutWasReflowed(NSDictionary *cur, NSDictionary *bak) {
    if (![cur isKindOfClass:[NSDictionary class]] || ![bak isKindOfClass:[NSDictionary class]]) return NO;
    NSUInteger curDock = pageCount(cur[@"buttonBar"]), bakDock = pageCount(bak[@"buttonBar"]);
    NSUInteger curMax = maxPageSize(cur), bakMax = maxPageSize(bak);
    BOOL dockShrunk  = bakDock > 4 && curDock <= 4;
    BOOL pagesShrunk = bakMax > 24 && curMax <= 24 && pageCount(cur[@"iconLists"]) > pageCount(bak[@"iconLists"]);
    return dockShrunk || pagesShrunk;
}
static BOOL GMLayoutLooksHealthy(NSDictionary *cur) {
    NSDictionary *bak = [NSDictionary dictionaryWithContentsOfFile:kBackup];
    return !bak || !layoutWasReflowed(cur, bak);
}

// Chay truoc khi SpringBoard doc bo cuc icon
static void restoreIfNeeded(void) {
    NSFileManager *fm = [NSFileManager defaultManager];
    BOOL once = [fm fileExistsAtPath:kRestoreFlag];
    BOOL reflowed = enabled && autoRepair && [fm fileExistsAtPath:kBackup] &&
        layoutWasReflowed([NSDictionary dictionaryWithContentsOfFile:kIconState], [NSDictionary dictionaryWithContentsOfFile:kBackup]);
    if ((once || reflowed || (enabled && lockLayout)) && [fm fileExistsAtPath:kBackup]) {
        copyOver(kBackup, kIconState);
        [fm removeItemAtPath:kDesired error:nil];
        // Sau khi SpringBoard nap xong, ap lai ban luu qua model (phong khi iOS da xep lai luc nap)
        gHoldSaves = YES;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            NSDictionary *bak = [NSDictionary dictionaryWithContentsOfFile:kBackup];
            GMPatchDockGrid();
            NSUInteger want = [bak[@"buttonBar"] isKindOfClass:[NSArray class]] ? [bak[@"buttonBar"] count] : 0;
            if (once || gmLiveDockCount() < want || lockLayout) GMApplyIconState(bak);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ gHoldSaves = NO; });
        });
    }
    if (once) [fm removeItemAtPath:kRestoreFlag error:nil];
}

// ================= Cu chi tren man hinh chinh =================
static void GMLockDevice(void) {
    UIApplication *app = [UIApplication sharedApplication];
    if ([app respondsToSelector:@selector(_simulateLockButtonPress)]) { [app _simulateLockButtonPress]; return; }
    Class m = NSClassFromString(@"SBLockScreenManager");
    if ([m respondsToSelector:@selector(sharedInstance)]) [[m sharedInstance] lockUIFromSource:1 withOptions:nil];
}

static void GMOpenNotifications(void) {
    Class m = NSClassFromString(@"SBCoverSheetPresentationManager");
    id mgr = [m respondsToSelector:@selector(sharedInstance)] ? [m sharedInstance] : nil;
    if ([mgr respondsToSelector:@selector(setCoverSheetPresented:animated:withCompletion:)])
        [mgr setCoverSheetPresented:YES animated:YES withCompletion:nil];
}

// Vuot xuong 1 ngon = thong bao. Cu chi Tim kiem goc cua iOS duoc doi sang 2 ngon
// (hoac tat han neu khong bat tuy chon 2 ngon).
static char kOrigTouchesKey;
static void updateSearchPull(UIView *root, int depth) {
    if (!root || depth > 3) return;
    BOOL takeOver = enabled && gestureNotif;
    for (UIGestureRecognizer *g in root.gestureRecognizers) {
        NSString *d = NSStringFromClass([g.delegate class]) ?: @"";
        NSString *n = g.name ?: @"";
        NSString *c = NSStringFromClass([g class]);
        BOOL isSearch = [d rangeOfString:@"Search"].location != NSNotFound || [d rangeOfString:@"Spotlight"].location != NSNotFound ||
                        [n rangeOfString:@"Search"].location != NSNotFound || [n rangeOfString:@"Spotlight"].location != NSNotFound ||
                        [c rangeOfString:@"Search"].location != NSNotFound;
        if (!isSearch) continue;
        if ([g isKindOfClass:[UIPanGestureRecognizer class]]) {
            UIPanGestureRecognizer *pan = (UIPanGestureRecognizer *)g;
            NSNumber *orig = objc_getAssociatedObject(pan, &kOrigTouchesKey);
            if (!orig) { orig = @(pan.minimumNumberOfTouches); objc_setAssociatedObject(pan, &kOrigTouchesKey, orig, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
            if (takeOver && gestureSearch2) {
                pan.minimumNumberOfTouches = 2;
                if (pan.maximumNumberOfTouches < 2) pan.maximumNumberOfTouches = 2;
                pan.enabled = YES;
            } else {
                pan.minimumNumberOfTouches = orig.unsignedIntegerValue;
                pan.enabled = !takeOver;
            }
        } else {
            g.enabled = !takeOver;
        }
    }
    for (UIView *v in root.subviews) updateSearchPull(v, depth + 1);
}

@interface GMGestureTarget : NSObject <UIGestureRecognizerDelegate>
@end
@implementation GMGestureTarget
+ (instancetype)shared { static GMGestureTarget *t; static dispatch_once_t o; dispatch_once(&o, ^{ t = [self new]; }); return t; }
- (void)handle:(UITapGestureRecognizer *)g {
    if (g.state == UIGestureRecognizerStateRecognized && editorGesture) GMEditorToggle(g.view);
}
- (void)handleLock:(UITapGestureRecognizer *)g {
    if (g.state == UIGestureRecognizerStateRecognized && enabled && gestureLock) GMLockDevice();
}
- (void)handleSwipe:(UISwipeGestureRecognizer *)g {
    if (g.state == UIGestureRecognizerStateRecognized && enabled && gestureNotif) GMOpenNotifications();
}
// Bo qua cham len icon va len bang chinh GridMate
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch {
    for (UIView *v = touch.view; v; v = v.superview) {
        if (isClass(v, @"SBIconView") || nameHas(v, @"GMEditorPanel") || [v isKindOfClass:[UIControl class]]) return NO;
    }
    return YES;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)o {
    return YES;
}
@end

static char kGestureKey;
%hook SBRootFolderView
- (void)didMoveToWindow {
    %orig;
    UIView *me = (UIView *)self;
    if (!me.window) return;
    gRootFolderView = me;
    updateSearchPull(me, 0);
    __weak UIView *wr = me;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ GMWidgetsLayout(wr); });
    if (objc_getAssociatedObject(me, &kGestureKey)) return;
    GMGestureTarget *t = [GMGestureTarget shared];

    UITapGestureRecognizer *editor = [[UITapGestureRecognizer alloc] initWithTarget:t action:@selector(handle:)];
    editor.numberOfTouchesRequired = 2;
    editor.numberOfTapsRequired = 2;
    editor.cancelsTouchesInView = NO;
    editor.delegate = t;
    [me addGestureRecognizer:editor];

    UITapGestureRecognizer *lock = [[UITapGestureRecognizer alloc] initWithTarget:t action:@selector(handleLock:)];
    lock.numberOfTouchesRequired = 1;
    lock.numberOfTapsRequired = 2;
    lock.cancelsTouchesInView = NO;
    lock.delegate = t;
    [lock requireGestureRecognizerToFail:editor];
    [me addGestureRecognizer:lock];

    UISwipeGestureRecognizer *swipe = [[UISwipeGestureRecognizer alloc] initWithTarget:t action:@selector(handleSwipe:)];
    swipe.direction = UISwipeGestureRecognizerDirectionDown;
    swipe.numberOfTouchesRequired = 1;
    swipe.cancelsTouchesInView = NO;
    swipe.delegate = t;
    [me addGestureRecognizer:swipe];

    objc_setAssociatedObject(me, &kGestureKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
- (void)layoutSubviews {
    %orig;
    updateSearchPull((UIView *)self, 0);
    GMWidgetsLayout((UIView *)self);
}
%end

static void openEditorFromSettings(void) {
    UIView *root = gRootFolderView;
    if (root) GMEditorShow(root);
}

// ================= Nut X dong tat ca app trong da nhiem =================
@interface SBMainSwitcherViewController : UIViewController
+ (instancetype)sharedInstance;
- (BOOL)isMainSwitcherVisible;
@end
@interface SBFluidSwitcherViewController : UIViewController
@property (readonly, nonatomic) NSArray *appLayouts;
- (id)_itemContainerForAppLayoutIfExists:(id)layout;
- (void)killContainer:(id)container forReason:(NSInteger)reason;
@end
@interface SBMediaController : NSObject
+ (instancetype)sharedInstance;
- (id)nowPlayingApplication;
@end

static __weak SBFluidSwitcherViewController *gFluidVC;

static NSArray *switcherLayouts(void) {
    SBFluidSwitcherViewController *vc = gFluidVC;
    NSArray *a = nil;
    @try { if ([vc respondsToSelector:@selector(appLayouts)]) a = vc.appLayouts; } @catch (NSException *e) {}
    return [a isKindOfClass:[NSArray class]] ? a : @[];
}
static NSArray<NSString *> *bundleIDsOfLayout(id layout) {
    NSMutableArray *ids = [NSMutableArray array];
    id items = nil;
    @try { items = [layout valueForKey:@"allItems"]; } @catch (NSException *e) {}
    for (id item in ([items isKindOfClass:[NSArray class]] || [items isKindOfClass:[NSSet class]]) ? items : @[]) {
        NSString *bid = nil;
        @try { bid = [item valueForKey:@"bundleIdentifier"]; } @catch (NSException *e) {}
        if ([bid isKindOfClass:[NSString class]]) [ids addObject:bid];
    }
    return ids;
}
static NSString *nowPlayingBundleID(void) {
    Class c = NSClassFromString(@"SBMediaController");
    id app = [c respondsToSelector:@selector(sharedInstance)] ? [[c sharedInstance] nowPlayingApplication] : nil;
    NSString *bid = nil;
    @try { bid = [app valueForKey:@"bundleIdentifier"]; } @catch (NSException *e) {}
    return [bid isKindOfClass:[NSString class]] ? bid : nil;
}

static void GMCloseAllApps(void) {
    SBFluidSwitcherViewController *vc = gFluidVC;
    if (!vc) return;
    NSString *music = closeAllKeepMusic ? nowPlayingBundleID() : nil;
    for (id layout in [switcherLayouts() copy]) {
        if (music && [bundleIDsOfLayout(layout) containsObject:music]) continue; // giu app dang phat nhac
        id container = nil;
        if ([vc respondsToSelector:@selector(_itemContainerForAppLayoutIfExists:)])
            container = [vc _itemContainerForAppLayoutIfExists:layout];
        if (container && [vc respondsToSelector:@selector(killContainer:forReason:)])
            [vc killContainer:container forReason:0];
    }
}

@interface GMCloseAllButton : UIButton
@end
@implementation GMCloseAllButton
- (void)fire {
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium] impactOccurred];
    [UIView animateWithDuration:0.12 animations:^{ self.transform = CGAffineTransformMakeScale(0.85, 0.85); }
                     completion:^(BOOL f) { [UIView animateWithDuration:0.12 animations:^{ self.transform = CGAffineTransformIdentity; }]; }];
    GMCloseAllApps();
}
@end

static GMCloseAllButton *gCloseAll;
static UIImageView *gCloseAllX;
static UIVisualEffectView *gCloseAllBlur;
static NSTimer *gCloseAllTimer;
static NSValue *gLastCardFrame;
static int gMissCount;

// Tim cac the app dang hien (SBFluidSwitcherItemContainer)
static void collectContainers(UIView *v, NSMutableArray *out, int depth) {
    if (depth > 7 || v.hidden || v.alpha < 0.01) return;
    if (nameHas(v, @"ItemContainer")) { [out addObject:v]; return; }
    for (UIView *c in v.subviews) collectContainers(c, out, depth + 1);
}

// Da nhiem dang mo khi: iOS bao vay, HOAC co the app thu nho dung yen (khong trong hieu ung mo/dong app)
static BOOL switcherShowing(void) {
    Class mc = NSClassFromString(@"SBMainSwitcherViewController");
    id main = [mc respondsToSelector:@selector(sharedInstance)] ? [mc sharedInstance] : nil;
    if ([main respondsToSelector:@selector(isMainSwitcherVisible)] && [main isMainSwitcherVisible]) return YES;

    UIView *root = gFluidVC.view;
    if (!root.window) { gLastCardFrame = nil; return NO; }
    NSMutableArray *cards = [NSMutableArray array];
    collectContainers(root, cards, 0);
    CGFloat sw = root.window.bounds.size.width;
    UIView *best = nil;
    for (UIView *c in cards) {
        CGRect f = [c convertRect:c.bounds toView:nil];
        if (f.size.width < sw * 0.8 && f.size.width > sw * 0.3 && CGRectIntersectsRect(f, root.window.bounds)) { best = c; break; }
    }
    if (!best) { gLastCardFrame = nil; return NO; }
    CGRect f = [best convertRect:best.bounds toView:nil];
    BOOL still = gLastCardFrame && fabs(gLastCardFrame.CGRectValue.size.width - f.size.width) < 1 &&
                 fabs(gLastCardFrame.CGRectValue.origin.y - f.origin.y) < 1;
    gLastCardFrame = [NSValue valueWithCGRect:f];
    return still;
}

static void updateCloseAllButton(void) {
    if (!gCloseAll) return;
    BOOL detected = enabled && closeAllButton && switcherLayouts().count > 0 && switcherShowing();
    // Khong an ngay khi dang vuot qua lai giua cac the: can 3 lan lien tiep khong thay moi an
    if (detected) gMissCount = 0; else gMissCount++;
    BOOL show = detected || (gCloseAll.alpha > 0 && gMissCount < 3 && enabled && closeAllButton && gFluidVC.view.window);
    CGFloat target = show ? 1.0 : 0.0;
    if (gCloseAll.alpha != target) [UIView animateWithDuration:0.2 animations:^{ gCloseAll.alpha = target; }];
    gCloseAll.userInteractionEnabled = show;
    if (show && gCloseAll.superview) [gCloseAll.superview bringSubviewToFront:gCloseAll];
}

// Chi kiem tra trong luc da nhiem (hoac hieu ung) dang dien ra; tu dung khi khong con the app nao
static void stopCloseAllWatch(void) {
    [gCloseAllTimer invalidate];
    gCloseAllTimer = nil;
}
static void startCloseAllWatch(void) {
    if (gCloseAllTimer || !enabled || !closeAllButton) return;
    gCloseAllTimer = [NSTimer scheduledTimerWithTimeInterval:0.15 repeats:YES block:^(NSTimer *t) {
        if (!gFluidVC.view.window) { gCloseAll.alpha = 0; gCloseAll.userInteractionEnabled = NO; stopCloseAllWatch(); return; }
        updateCloseAllButton();
        if (gCloseAll.alpha == 0 && gMissCount >= 4) stopCloseAllWatch();
    }];
    updateCloseAllButton();
}

static void sizeCloseAll(void) {
    CGFloat d = closeAllSize;
    CGPoint c = gCloseAll.center;
    gCloseAll.bounds = CGRectMake(0, 0, d, d);
    gCloseAll.center = c;
    gCloseAll.layer.cornerRadius = d / 2.0;
    gCloseAllBlur.frame = gCloseAll.bounds;
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:d * 0.36 weight:UIImageSymbolWeightSemibold];
    gCloseAllX.image = [UIImage systemImageNamed:@"xmark" withConfiguration:cfg];
    [gCloseAllX sizeToFit];
    gCloseAllX.center = CGPointMake(d / 2.0, d / 2.0);
}

static void attachCloseAll(SBFluidSwitcherViewController *vc) {
    UIView *host = vc.view;
    if (!host) return;
    gFluidVC = vc;
    if (!gCloseAll) {
        gCloseAll = [GMCloseAllButton buttonWithType:UIButtonTypeCustom];
        gCloseAll.clipsToBounds = YES;
        gCloseAllBlur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterialDark]];
        gCloseAllBlur.userInteractionEnabled = NO;
        [gCloseAll addSubview:gCloseAllBlur];
        gCloseAllX = [UIImageView new];
        gCloseAllX.tintColor = UIColor.whiteColor;
        gCloseAllX.userInteractionEnabled = NO;
        [gCloseAll addSubview:gCloseAllX];
        gCloseAll.layer.borderWidth = 1;
        gCloseAll.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.3].CGColor;
        gCloseAll.alpha = 0;
        [gCloseAll addTarget:gCloseAll action:@selector(fire) forControlEvents:UIControlEventTouchUpInside];
    }
    if (gCloseAll.superview != host) [host addSubview:gCloseAll];
    if (fabs(gCloseAll.bounds.size.width - closeAllSize) > 0.5) sizeCloseAll();
    CGRect b = host.bounds;
    gCloseAll.center = CGPointMake(CGRectGetMidX(b), b.size.height - 36 - closeAllSize / 2.0);
    startCloseAllWatch();
}

static SBFluidSwitcherViewController *fluidVCFor(UIView *v) {
    Class c = NSClassFromString(@"SBFluidSwitcherViewController");
    for (UIResponder *r = v; r; r = r.nextResponder) if (c && [r isKindOfClass:c]) return (SBFluidSwitcherViewController *)r;
    return nil;
}

%hook SBFluidSwitcherViewController
- (void)viewDidLayoutSubviews {
    %orig;
    attachCloseAll(self);
}
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    attachCloseAll(self);
}
%end

%hook SBFluidSwitcherItemContainer
- (void)layoutSubviews {
    %orig;
    if (!gCloseAll || gCloseAll.superview == nil) {
        SBFluidSwitcherViewController *vc = fluidVCFor((UIView *)self);
        if (vc) attachCloseAll(vc);
    } else {
        startCloseAllWatch();
    }
    updateSwitcherBlur((UIView *)self);
}
%end

// ================= Vuot len icon de mo app phu =================
@interface UIApplication (GMLaunch)
- (BOOL)launchApplicationWithIdentifier:(NSString *)identifier suspended:(BOOL)suspended;
@end

static NSString *bundleIDOfIconView(UIView *iv) {
    id icon = nil;
    @try { icon = [iv valueForKey:@"icon"]; } @catch (NSException *e) {}
    NSString *b = nil;
    @try { if ([icon respondsToSelector:@selector(applicationBundleID)]) b = [icon valueForKey:@"applicationBundleID"]; } @catch (NSException *e) {}
    return [b isKindOfClass:[NSString class]] ? b : nil;
}

@interface GMIconSwipe : NSObject <UIGestureRecognizerDelegate>
@end
@implementation GMIconSwipe
+ (instancetype)shared { static GMIconSwipe *t; static dispatch_once_t o; dispatch_once(&o, ^{ t = [self new]; }); return t; }
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g {
    if (!enabled || !swipeUpEnabled) return NO;
    NSString *b = bundleIDOfIconView(g.view);
    return b && gPairs[b] != nil;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)o { return YES; }
- (void)swiped:(UISwipeGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateRecognized) return;
    NSString *alt = gPairs[bundleIDOfIconView(g.view) ?: @""];
    if (![alt isKindOfClass:[NSString class]]) return;
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
    CAKeyframeAnimation *a = [CAKeyframeAnimation animationWithKeyPath:@"transform.translation.y"];
    a.values = @[@0, @-14, @0];
    a.additive = YES;
    a.duration = 0.25;
    [g.view.layer addAnimation:a forKey:@"gmSwipeUp"];
    NSString *main = bundleIDOfIconView(g.view);
    void (^launch)(void) = ^{
        UIApplication *app = [UIApplication sharedApplication];
        if ([app respondsToSelector:@selector(launchApplicationWithIdentifier:suspended:)])
            [app launchApplicationWithIdentifier:alt suspended:NO];
    };
    // App phu bi khoa, hoac app chinh bi khoa va bat "khoa ca app phu"
    NSString *need = GMIsLocked(alt) ? alt : ((lockPairs && GMIsLocked(main)) ? main : nil);
    if (need) GMRequireAuth(need, ^{ if (need != alt && GMIsLocked(alt)) GMRequireAuth(alt, launch); else launch(); });
    else launch();
}
@end

static char kIconSwipeKey;
static void attachIconSwipe(UIView *iv) {
    if (objc_getAssociatedObject(iv, &kIconSwipeKey)) return;
    UISwipeGestureRecognizer *sw = [[UISwipeGestureRecognizer alloc] initWithTarget:[GMIconSwipe shared] action:@selector(swiped:)];
    sw.direction = UISwipeGestureRecognizerDirectionUp;
    sw.cancelsTouchesInView = YES;
    sw.delegate = [GMIconSwipe shared];
    [iv addGestureRecognizer:sw];
    objc_setAssociatedObject(iv, &kIconSwipeKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

// ================= Hieu ung chuyen trang =================
// 0 tat, 1 khoi 3D, 2 mo dan, 3 bay lan luot, 4 lat the
static char kPageFxKey;
static void resetPage(UIView *lv) {
    if (!objc_getAssociatedObject(lv, &kPageFxKey)) return;
    lv.layer.transform = CATransform3DIdentity;
    lv.alpha = 1;
    for (UIView *iv in lv.subviews) if (isClass(iv, @"SBIconView")) iv.layer.transform = CATransform3DIdentity;
    objc_setAssociatedObject(lv, &kPageFxKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static void applyPageEffect(UIScrollView *sv) {
    CGFloat w = sv.bounds.size.width;
    if (w <= 0) return;
    BOOL on = enabled && pageEffect > 0;
    CGFloat ox = sv.contentOffset.x;
    for (UIView *lv in sv.subviews) {
        if (!isClass(lv, @"SBIconListView")) continue;
        CGFloat p = (lv.center.x - ox - w / 2.0) / w;     // -1..1: vi tri trang so voi man hinh
        if (!on || fabs(p) < 0.001 || fabs(p) > 1.02) { resetPage(lv); continue; }
        objc_setAssociatedObject(lv, &kPageFxKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        CGFloat ap = fabs(p);
        CATransform3D t = CATransform3DIdentity;
        t.m34 = -1.0 / 700.0;
        switch (pageEffect) {
            case 1: {   // khoi 3D: xoay quanh canh chung voi trang ben canh
                CGFloat pivot = p > 0 ? -w / 2.0 : w / 2.0;
                t = CATransform3DTranslate(t, pivot, 0, 0);
                t = CATransform3DRotate(t, p * M_PI_2, 0, 1, 0);
                t = CATransform3DTranslate(t, -pivot, 0, 0);
                lv.layer.transform = t;
                lv.alpha = 1 - ap * 0.35;
                break;
            }
            case 2: {   // mo dan + thu nho
                CGFloat sc = 1 - 0.2 * ap;
                lv.layer.transform = CATransform3DMakeScale(sc, sc, 1);
                lv.alpha = 1 - ap;
                break;
            }
            case 3: {   // bay lan luot theo cot
                lv.layer.transform = CATransform3DIdentity;
                lv.alpha = 1;
                CGFloat lw = MAX(lv.bounds.size.width, 1);
                for (UIView *iv in lv.subviews) {
                    if (!isClass(iv, @"SBIconView")) continue;
                    CGFloat f = iv.center.x / lw;                      // 0 trai .. 1 phai
                    CGFloat lag = p > 0 ? f : (1 - f);
                    iv.layer.transform = CATransform3DMakeTranslation(p * w * 0.45 * lag, 0, 0);
                }
                break;
            }
            case 4: {   // lat the tai cho
                t = CATransform3DTranslate(t, -p * w, 0, 0);
                t = CATransform3DRotate(t, p * M_PI, 0, 1, 0);
                lv.layer.doubleSided = NO;
                lv.layer.transform = t;
                lv.alpha = ap > 0.5 ? 0 : 1;
                break;
            }
        }
    }
}

static IMP gOrigSetContentOffset;
static void installPageEffectHook(void) {
    Class c = NSClassFromString(@"SBIconScrollView");
    SEL sel = @selector(setContentOffset:);
    Method m = c ? class_getInstanceMethod(c, sel) : NULL;
    if (!m) return;
    gOrigSetContentOffset = method_getImplementation(m);
    IMP repl = imp_implementationWithBlock(^(UIScrollView *me, CGPoint off) {
        ((void (*)(id, SEL, CGPoint))gOrigSetContentOffset)(me, sel, off);
        GMWidgetsScrolled(me);
        if (pageEffect > 0 || objc_getAssociatedObject(me, &kPageFxKey)) {
            objc_setAssociatedObject(me, &kPageFxKey, pageEffect > 0 ? @YES : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            applyPageEffect(me);
        }
    });
    if (!class_addMethod(c, sel, repl, method_getTypeEncoding(m))) method_setImplementation(m, repl);
}

// ================= Gon song khi cham icon =================
static UIView *iconImageViewOf(UIView *iv, int depth) {
    if (depth > 3) return nil;
    for (UIView *v in iv.subviews) {
        if (nameHas(v, @"IconImageView")) return v;
        UIView *f = iconImageViewOf(v, depth + 1);
        if (f) return f;
    }
    return nil;
}
static void playRipple(UIView *iv) {
    if (!enabled || !iv.window) return;
    GMLocation l = iconViewLocation(iv);
    if (l == GMOther) return;
    if (tapHaptic) [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
    if (!tapRipple) return;
    UIView *img = iconImageViewOf(iv, 0) ?: iv;
    CGRect r = [img convertRect:img.bounds toView:iv];
    CGFloat d = MAX(r.size.width, r.size.height);
    CAShapeLayer *ring = [CAShapeLayer layer];
    ring.frame = CGRectMake(CGRectGetMidX(r) - d / 2, CGRectGetMidY(r) - d / 2, d, d);
    ring.path = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(0, 0, d, d)].CGPath;
    ring.fillColor = [UIColor colorWithWhite:1 alpha:0.35].CGColor;
    ring.strokeColor = [UIColor colorWithWhite:1 alpha:0.7].CGColor;
    ring.lineWidth = 1.5;
    [iv.layer addSublayer:ring];
    CABasicAnimation *sc = [CABasicAnimation animationWithKeyPath:@"transform.scale"];
    sc.fromValue = @0.4; sc.toValue = @1.9;
    CABasicAnimation *op = [CABasicAnimation animationWithKeyPath:@"opacity"];
    op.fromValue = @1; op.toValue = @0;
    CAAnimationGroup *g = [CAAnimationGroup animation];
    g.animations = @[sc, op];
    g.duration = 0.5;
    g.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
    g.removedOnCompletion = NO;
    g.fillMode = kCAFillModeForwards;
    [CATransaction begin];
    [CATransaction setCompletionBlock:^{ [ring removeFromSuperlayer]; }];
    [ring addAnimation:g forKey:@"gmRipple"];
    [CATransaction commit];
}

// Ham setHighlighted: duoc goi khi ngon tay cham xuong icon
static IMP gOrigSetHighlighted;
static void installRippleHook(void) {
    Class c = NSClassFromString(@"SBIconView");
    SEL sel = @selector(setHighlighted:);
    Method m = c ? class_getInstanceMethod(c, sel) : NULL;
    if (!m) return;
    gOrigSetHighlighted = method_getImplementation(m);
    IMP repl = imp_implementationWithBlock(^(UIView *me, BOOL h) {
        BOOL was = NO;
        @try { was = [[me valueForKey:@"highlighted"] boolValue]; } @catch (NSException *e) {}
        ((void (*)(id, SEL, BOOL))gOrigSetHighlighted)(me, sel, h);
        if (h && !was) playRipple(me);
    });
    if (!class_addMethod(c, sel, repl, method_getTypeEncoding(m))) method_setImplementation(m, repl);
}

// ================= Khoa app bang Face ID / mat ma iPhone =================
// lockRelock: 0 = moi lan mo, 1 = den khi khoa may, 2 = sau lockMinutes phut
static NSMutableDictionary<NSString *, NSDate *> *gUnlocked;
static BOOL gAuthInProgress;

static BOOL GMIsLocked(NSString *bid) {
    if (!enabled || !lockEnabled || !bid || ![gLockedApps containsObject:bid]) return NO;
    NSDate *t = gUnlocked[bid];
    if (!t) return YES;
    if (lockRelock == 0) return YES;
    if (lockRelock == 2 && -[t timeIntervalSinceNow] > lockMinutes * 60) return YES;
    return NO;
}

static void GMRequireAuth(NSString *bid, void (^proceed)(void)) {
    if (!GMIsLocked(bid)) { proceed(); return; }
    if (gAuthInProgress) return;
    gAuthInProgress = YES;
    LAContext *ctx = [LAContext new];
    ctx.localizedFallbackTitle = @"Nhập mật mã";
    NSString *reason = @"Mở khoá app bằng GridMate";
    [ctx evaluatePolicy:LAPolicyDeviceOwnerAuthentication localizedReason:reason reply:^(BOOL ok, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            gAuthInProgress = NO;
            if (!ok) return;
            if (!gUnlocked) gUnlocked = [NSMutableDictionary dictionary];
            gUnlocked[bid] = [NSDate date];
            proceed();
        });
    }];
}

static void GMRelockAll(void) { [gUnlocked removeAllObjects]; }

// Danh sach cac ham mo app tu icon; hook cai nao co tren may
static void hookLaunch(NSString *className, NSString *selName) {
    Class c = NSClassFromString(className);
    SEL sel = NSSelectorFromString(selName);
    unsigned int count = 0;
    Method *list = c ? class_copyMethodList(c, &count) : NULL;
    Method m = NULL;
    for (unsigned int i = 0; i < count; i++) if (method_getName(list[i]) == sel) { m = list[i]; break; }
    free(list);
    if (!m || method_getNumberOfArguments(m) != 4) return;   // self, _cmd, 2 tham so object
    IMP orig = method_getImplementation(m);
    IMP repl = imp_implementationWithBlock(^(id me, id a1, id a2) {
        NSString *bid = nil;
        @try { if ([me respondsToSelector:@selector(applicationBundleID)]) bid = [me valueForKey:@"applicationBundleID"]; } @catch (NSException *e) {}
        if (![bid isKindOfClass:[NSString class]] || !GMIsLocked(bid)) {
            ((void (*)(id, SEL, id, id))orig)(me, sel, a1, a2);
            return;
        }
        GMRequireAuth(bid, ^{ ((void (*)(id, SEL, id, id))orig)(me, sel, a1, a2); });
    });
    method_setImplementation(m, repl);
}

static void installAppLock(void) {
    for (NSString *cn in @[@"SBApplicationIcon", @"SBLeafIcon", @"SBIcon"])
        hookLaunch(cn, @"launchFromLocation:context:");
    // Khoa may => khoa lai tat ca
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), NULL,
        (CFNotificationCallback)GMRelockAll, CFSTR("com.apple.springboard.lockcomplete"), NULL,
        CFNotificationSuspensionBehaviorDeliverImmediately);
}

// Che noi dung app bi khoa trong da nhiem
static char kLockBlurKey;
static void updateSwitcherBlur(UIView *container) {
    id layout = nil;
    @try { layout = [container valueForKey:@"appLayout"]; } @catch (NSException *e) {}
    BOOL locked = NO;
    if (enabled && lockEnabled && lockBlurSwitcher && layout)
        for (NSString *b in bundleIDsOfLayout(layout)) if ([gLockedApps containsObject:b] && GMIsLocked(b)) locked = YES;
    UIVisualEffectView *blur = objc_getAssociatedObject(container, &kLockBlurKey);
    if (locked && !blur) {
        blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterialDark]];
        blur.userInteractionEnabled = NO;
        UIImageView *lk = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"lock.fill" withConfiguration:
            [UIImageSymbolConfiguration configurationWithPointSize:34 weight:UIImageSymbolWeightSemibold]]];
        lk.tintColor = UIColor.whiteColor;
        lk.tag = 77;
        [blur.contentView addSubview:lk];
        objc_setAssociatedObject(container, &kLockBlurKey, blur, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (!locked) { [blur removeFromSuperview]; return; }
    if (blur.superview != container) [container addSubview:blur];
    blur.frame = container.bounds;
    blur.layer.cornerRadius = 30;
    blur.clipsToBounds = YES;
    [blur.contentView viewWithTag:77].center = CGPointMake(CGRectGetMidX(container.bounds), CGRectGetMidY(container.bounds));
    [container bringSubviewToFront:blur];
}

// ================= Gioi han so thong bao 99+ =================
static id capBadge(id v) {
    if (!enabled || !badgeCap || !v) return v;
    NSInteger n = 0;
    if ([v isKindOfClass:[NSNumber class]]) n = [v integerValue];
    else if ([v isKindOfClass:[NSString class]]) {
        NSString *digits = [[(NSString *)v componentsSeparatedByCharactersInSet:
            [[NSCharacterSet decimalDigitCharacterSet] invertedSet]] componentsJoinedByString:@""];
        if (digits.length == [(NSString *)v stringByReplacingOccurrencesOfString:@"." withString:@""].length
            && digits.length > 0) n = digits.integerValue;   // chi so (co the co dau cham ngan cach)
    }
    return n > 99 ? @"99+" : v;
}

// Chi hook khi chinh lop do co phuong thuc va phuong thuc tra ve object
static void hookBadgeMethod(NSString *className, SEL sel) {
    Class c = NSClassFromString(className);
    if (!c) return;
    unsigned int count = 0;
    Method *list = class_copyMethodList(c, &count);
    Method m = NULL;
    for (unsigned int i = 0; i < count; i++) if (method_getName(list[i]) == sel) { m = list[i]; break; }
    free(list);
    if (!m) return;
    char *ret = method_copyReturnType(m);
    BOOL isObject = ret && ret[0] == '@';
    free(ret);
    if (!isObject) return;
    IMP orig = method_getImplementation(m);
    IMP repl = imp_implementationWithBlock(^id(id me) {
        return capBadge(((id (*)(id, SEL))orig)(me, sel));
    });
    method_setImplementation(m, repl);
}

static void installBadgeCap(void) {
    NSArray *classes = @[@"SBIcon", @"SBLeafIcon", @"SBApplicationIcon", @"SBFolderIcon", @"SBBookmarkIcon", @"SBWidgetIcon"];
    NSArray *sels = @[@"badgeNumberOrString", @"displayedBadgeValue", @"badgeValueForDisplay"];
    for (NSString *cn in classes)
        for (NSString *sn in sels) hookBadgeMethod(cn, NSSelectorFromString(sn));
}

// ================= Hieu ung mo / dong app =================
#import <mach-o/dyld.h>
static BOOL ownMethod(Class c, SEL sel, Method *out) {
    unsigned int count = 0;
    Method *list = class_copyMethodList(c, &count);
    Method m = NULL;
    for (unsigned int i = 0; i < count; i++) if (method_getName(list[i]) == sel) { m = list[i]; break; }
    free(list);
    if (!m) return NO;
    char *ret = method_copyReturnType(m);
    BOOL isDouble = ret && ret[0] == 'd';
    free(ret);
    if (isDouble && out) *out = m;
    return isDouble;
}
static void hookDouble(Class c, SEL sel, double (^fn)(double orig)) {
    Method m = NULL;
    if (!c || !ownMethod(c, sel, &m)) return;
    IMP orig = method_getImplementation(m);
    IMP repl = imp_implementationWithBlock(^double(id me) {
        return fn(((double (*)(id, SEL))orig)(me, sel));
    });
    method_setImplementation(m, repl);
}

static void installAnimationHooks(void) {
    // 1) Tang toc: hieu ung "fluid" cua SpringBoard (mo/dong app, app switcher...)
    double (^faster)(double) = ^double(double v) {
        return (enabled && animSpeedOn && v > 0) ? v / animSpeed : v;
    };
    for (NSString *cn in @[@"SBFFluidBehaviorSettings", @"SBFluidBehaviorSettings"]) {
        Class c = NSClassFromString(cn);
        hookDouble(c, @selector(response), faster);
        hookDouble(c, NSSelectorFromString(@"trackingResponse"), faster);
    }

    // 2) Bo hieu ung man hinh chinh thu nho/phong lai khi mo, dong app.
    //    Quet moi lop trong SpringBoard: phuong thuc nao ten co "homeScreenScale" / "wallpaperScale"
    //    va tra ve so thuc => ep ve 1.0 khi bat tuy chon (ho tro 0-2 tham so kieu so nguyen/object).
    const char *image = class_getImageName(NSClassFromString(@"SpringBoard"));
    if (!image) return;
    unsigned int n = 0;
    const char **names = objc_copyClassNamesForImage(image, &n);
    for (unsigned int i = 0; i < n; i++) {
        Class c = objc_getClass(names[i]);
        if (!c) continue;
        unsigned int mc = 0;
        Method *ml = class_copyMethodList(c, &mc);
        for (unsigned int k = 0; k < mc; k++) {
            const char *sn = sel_getName(method_getName(ml[k]));
            if (!strcasestr(sn, "homescreenscale") && !strcasestr(sn, "wallpaperscale")) continue;
            if (strstr(sn, "set") == sn || strstr(sn, "_set") == sn) continue;
            char *ret = method_copyReturnType(ml[k]);
            BOOL dbl = ret && ret[0] == 'd';
            free(ret);
            if (!dbl) continue;
            unsigned int argc = method_getNumberOfArguments(ml[k]) - 2;
            BOOL ok = argc <= 2;
            for (unsigned int ai = 0; ok && ai < argc; ai++) {
                char *t = method_copyArgumentType(ml[k], ai + 2);
                if (!t || strchr("dfS{(", t[0])) ok = NO;   // chi nhan tham so so nguyen / object
                free(t);
            }
            if (!ok) continue;
            SEL sel = method_getName(ml[k]);
            IMP orig = method_getImplementation(ml[k]);
            IMP repl = NULL;
            if (argc == 0) repl = imp_implementationWithBlock(^double(id me) {
                double v = ((double (*)(id, SEL))orig)(me, sel); return (enabled && noHomeZoom) ? 1.0 : v; });
            else if (argc == 1) repl = imp_implementationWithBlock(^double(id me, void *a1) {
                double v = ((double (*)(id, SEL, void *))orig)(me, sel, a1); return (enabled && noHomeZoom) ? 1.0 : v; });
            else repl = imp_implementationWithBlock(^double(id me, void *a1, void *a2) {
                double v = ((double (*)(id, SEL, void *, void *))orig)(me, sel, a1, a2); return (enabled && noHomeZoom) ? 1.0 : v; });
            method_setImplementation(ml[k], repl);
        }
        free(ml);
    }
    free(names);
}

// Mo app tu thanh A-Z / o Tim kiem (ton trong khoa app)
void GMLaunchBundle(NSString *bid) {
    if (!bid.length) return;
    void (^go)(void) = ^{
        UIApplication *app = [UIApplication sharedApplication];
        if ([app respondsToSelector:@selector(launchApplicationWithIdentifier:suspended:)])
            [app launchApplicationWithIdentifier:bid suspended:NO];
    };
    if (GMIsLocked(bid)) GMRequireAuth(bid, go); else go();
}

%ctor {
    loadPrefs();
    installCapacityHooks();
    installSaveGuard();
    installLayoutSafety();
    installBadgeCap();
    installAnimationHooks();
    installPageEffectHook();
    installRippleHook();
    installAppLock();
    loadPrefs();
    restoreIfNeeded();
    CFNotificationCenterRef c = CFNotificationCenterGetDarwinNotifyCenter();
    CFNotificationCenterAddObserver(c, NULL, (CFNotificationCallback)prefsChanged, CFSTR(kNotifyPrefs), NULL, CFNotificationSuspensionBehaviorCoalesce);
    CFNotificationCenterAddObserver(c, NULL, (CFNotificationCallback)GMSaveLayout, CFSTR(kNotifySave), NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
    CFNotificationCenterAddObserver(c, NULL, (CFNotificationCallback)markRestore, CFSTR(kNotifyRestore), NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
    CFNotificationCenterAddObserver(c, NULL, (CFNotificationCallback)openEditorFromSettings, CFSTR(kNotifyEditor), NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
    CFNotificationCenterAddObserver(c, NULL, (CFNotificationCallback)autoBackupOnLock, CFSTR("com.apple.springboard.lockcomplete"), NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
}
