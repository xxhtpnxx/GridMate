// GridMate 2.1 - tuy chinh luoi man hinh chinh va Dock (iOS 15-16, rootless)
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "GMShared.h"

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
               @"lockLayout": @NO, @"editorGesture": @YES, @"gestureLock": @YES, @"gestureNotif": @YES, @"gestureSearch2": @YES, @"badgeCap": @YES, @"animSpeedOn": @NO, @"animSpeed": @1.5, @"noHomeZoom": @NO, @"closeAllButton": @YES, @"closeAllKeepMusic": @YES, @"closeAllSize": @40.0 };
    });
    return d;
}

static BOOL enabled, hideDockBg, showDockLabels, hideHomeLabels, hideSearch, hidePageDots, scaleLabels, lockLayout, editorGesture, gestureLock, gestureNotif, gestureSearch2, badgeCap, animSpeedOn, noHomeZoom, closeAllButton, closeAllKeepMusic;
static CGFloat animSpeed = 1.5, closeAllSize = 40;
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
}

// ================= Theo doi cac view de cap nhat truc tiep =================
static NSHashTable *gListViews, *gDockViews, *gAccessoryViews, *gHiddenBySearch;
static __weak UIView *gRootFolderView;

static void track(NSHashTable * __strong *table, id obj) {
    if (!*table) *table = [NSHashTable weakObjectsHashTable];
    [*table addObject:obj];
}

typedef NS_ENUM(NSInteger, GMLocation) { GMOther, GMRoot, GMDock };
static char kLocationKey;

static GMLocation locationFromString(NSString *loc) {
    if (![loc isKindOfClass:[NSString class]]) return GMOther;
    if ([loc isEqualToString:@"SBIconLocationRoot"]) return GMRoot;
    if ([loc rangeOfString:@"Dock"].location != NSNotFound) return GMDock;
    return GMOther;
}
static GMLocation locationOf(id config) {
    return locationFromString(objc_getAssociatedObject(config, &kLocationKey));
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
    id layout = %orig;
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
static BOOL wantLabelHidden(UIView *v, BOOL orig) {
    if (!enabled) return orig;
    switch (iconViewLocation(v)) {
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
    if (enabled && showDockLabels && iconViewLocation((UIView *)self) == GMDock) return YES;
    return r;
}
- (void)didMoveToWindow {
    %orig;
    if (((UIView *)self).window) refreshIconView((UIView *)self);
}
- (void)layoutSubviews {
    %orig;
    walkIcon((UIView *)self, (UIView *)self, 0);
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
    if (((UIView *)self).window) { track(&gDockViews, self); applyDockBg((UIView *)self); }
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
}

static void prefsChanged(void) {
    loadPrefs();
    GMRelayoutAll();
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

void GMSaveLayout(void) {
    ensureDir();
    copyOver(kIconState, kBackup);
    CFPreferencesAppSynchronize(kSuite);
    NSMutableDictionary *s = [NSMutableDictionary dictionary];
    for (NSString *k in GMDefaults()) s[k] = GMGetPref(k);
    [s writeToFile:kPrefsBackup atomically:YES];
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

// Chay truoc khi SpringBoard doc bo cuc icon
static void restoreIfNeeded(void) {
    NSFileManager *fm = [NSFileManager defaultManager];
    BOOL once = [fm fileExistsAtPath:kRestoreFlag];
    if ((once || (enabled && lockLayout)) && [fm fileExistsAtPath:kBackup]) {
        copyOver(kBackup, kIconState);
        [fm removeItemAtPath:kDesired error:nil];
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
- (NSArray *)recentAppLayouts;
- (void)_deleteAppLayout:(id)layout forReason:(NSInteger)reason;
- (void)_deleteAppLayoutsMatchingBundleIdentifier:(NSString *)bundleID;
@end
@interface SBFluidSwitcherViewController : UIViewController
@end
@interface SBMediaController : NSObject
+ (instancetype)sharedInstance;
- (id)nowPlayingApplication;
@end

static SBMainSwitcherViewController *mainSwitcher(void) {
    Class c = NSClassFromString(@"SBMainSwitcherViewController");
    return [c respondsToSelector:@selector(sharedInstance)] ? [c sharedInstance] : nil;
}
static NSArray *switcherLayouts(void) {
    SBMainSwitcherViewController *m = mainSwitcher();
    return [m respondsToSelector:@selector(recentAppLayouts)] ? [m recentAppLayouts] : @[];
}
static NSArray<NSString *> *bundleIDsOfLayout(id layout) {
    NSMutableArray *ids = [NSMutableArray array];
    id items = nil;
    @try { items = [layout valueForKey:@"allItems"]; } @catch (NSException *e) {}
    for (id item in ([items isKindOfClass:[NSArray class]] || [items isKindOfClass:[NSSet class]]) ? items : @[]) {
        NSString *b = nil;
        @try { b = [item valueForKey:@"bundleIdentifier"]; } @catch (NSException *e) {}
        if ([b isKindOfClass:[NSString class]]) [ids addObject:b];
    }
    return ids;
}
static NSString *nowPlayingBundleID(void) {
    Class c = NSClassFromString(@"SBMediaController");
    id app = [c respondsToSelector:@selector(sharedInstance)] ? [[c sharedInstance] nowPlayingApplication] : nil;
    NSString *b = nil;
    @try { b = [app valueForKey:@"bundleIdentifier"]; } @catch (NSException *e) {}
    return [b isKindOfClass:[NSString class]] ? b : nil;
}

static void GMCloseAllApps(void) {
    SBMainSwitcherViewController *m = mainSwitcher();
    if (!m) return;
    NSString *music = closeAllKeepMusic ? nowPlayingBundleID() : nil;
    for (id layout in [switcherLayouts() copy]) {
        NSArray *ids = bundleIDsOfLayout(layout);
        if (music && [ids containsObject:music]) continue;   // giu app dang phat nhac
        if ([m respondsToSelector:@selector(_deleteAppLayout:forReason:)]) {
            [m _deleteAppLayout:layout forReason:1];
        } else if ([m respondsToSelector:@selector(_deleteAppLayoutsMatchingBundleIdentifier:)]) {
            for (NSString *b in ids) [m _deleteAppLayoutsMatchingBundleIdentifier:b];
        }
    }
}

@interface GMCloseAllButton : UIButton
@end
@implementation GMCloseAllButton
- (void)fire {
    UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
    [h impactOccurred];
    [UIView animateWithDuration:0.12 animations:^{ self.transform = CGAffineTransformMakeScale(0.85, 0.85); }
                     completion:^(BOOL f) { [UIView animateWithDuration:0.12 animations:^{ self.transform = CGAffineTransformIdentity; }]; }];
    GMCloseAllApps();
}
@end

static GMCloseAllButton *gCloseAll;
static NSTimer *gCloseAllTimer;

static BOOL switcherShowing(void) {
    SBMainSwitcherViewController *m = mainSwitcher();
    return [m respondsToSelector:@selector(isMainSwitcherVisible)] && [m isMainSwitcherVisible];
}

static void updateCloseAllButton(void) {
    if (!gCloseAll) return;
    BOOL show = enabled && closeAllButton && switcherShowing() && switcherLayouts().count > 0;
    CGFloat target = show ? 1.0 : 0.0;
    if (gCloseAll.alpha != target) [UIView animateWithDuration:0.2 animations:^{ gCloseAll.alpha = target; }];
    gCloseAll.userInteractionEnabled = show;
    if (show && gCloseAll.superview) [gCloseAll.superview bringSubviewToFront:gCloseAll];
    // Trong luc dang hien: kiem tra lai dinh ky de an nut ngay khi thoat da nhiem
    if (show && !gCloseAllTimer) {
        gCloseAllTimer = [NSTimer scheduledTimerWithTimeInterval:0.3 repeats:YES block:^(NSTimer *t) { updateCloseAllButton(); }];
    } else if (!show && gCloseAllTimer) {
        [gCloseAllTimer invalidate];
        gCloseAllTimer = nil;
    }
}

static UIImageView *gCloseAllX;
static UIVisualEffectView *gCloseAllBlur;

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

static void attachCloseAll(UIView *host) {
    if (!host) return;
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
    updateCloseAllButton();
}

%hook SBFluidSwitcherViewController
- (void)viewDidLayoutSubviews {
    %orig;
    attachCloseAll(((UIViewController *)self).view);
}
%end

%hook SBMainSwitcherViewController
- (void)viewDidLayoutSubviews {
    %orig;
    updateCloseAllButton();
}
%end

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
    //    Cac "modifier" cua app switcher nam trong file SpringBoard: tim lop nao tu dinh nghia
    //    homeScreenScale / wallpaperScale va ep ve 1.0 khi bat tuy chon.
    double (^noZoom)(double) = ^double(double v) { return (enabled && noHomeZoom) ? 1.0 : v; };
    const char *image = class_getImageName(NSClassFromString(@"SpringBoard"));
    if (!image) return;
    unsigned int n = 0;
    const char **names = objc_copyClassNamesForImage(image, &n);
    SEL s1 = NSSelectorFromString(@"homeScreenScale");
    SEL s2 = NSSelectorFromString(@"wallpaperScale");
    for (unsigned int i = 0; i < n; i++) {
        if (!strstr(names[i], "Modifier") && !strstr(names[i], "HomeScreen")) continue;
        Class c = objc_getClass(names[i]);
        hookDouble(c, s1, noZoom);
        hookDouble(c, s2, noZoom);
    }
    free(names);
}

%ctor {
    installBadgeCap();
    installAnimationHooks();
    loadPrefs();
    restoreIfNeeded();
    CFNotificationCenterRef c = CFNotificationCenterGetDarwinNotifyCenter();
    CFNotificationCenterAddObserver(c, NULL, (CFNotificationCallback)prefsChanged, CFSTR(kNotifyPrefs), NULL, CFNotificationSuspensionBehaviorCoalesce);
    CFNotificationCenterAddObserver(c, NULL, (CFNotificationCallback)GMSaveLayout, CFSTR(kNotifySave), NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
    CFNotificationCenterAddObserver(c, NULL, (CFNotificationCallback)markRestore, CFSTR(kNotifyRestore), NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
    CFNotificationCenterAddObserver(c, NULL, (CFNotificationCallback)openEditorFromSettings, CFSTR(kNotifyEditor), NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
}
