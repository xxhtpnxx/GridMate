// GridMate - 3 o tren Dock (Thoi tiet | Tim kiem | CPU-RAM) va thanh chu cai A-Z
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <mach/mach.h>
#import <notify.h>
#import "GMShared.h"

static NSString *const kWeatherCache = @"/var/mobile/Library/GridMate/weather.json";

static BOOL pb(NSString *k) { return [GMGetPref(k) boolValue]; }
static double pd(NSString *k) { return [GMGetPref(k) doubleValue]; }
static BOOL wEnabled(void) { return pb(@"enabled"); }

static UIColor *rgb(int hex, CGFloat a) {
    return [UIColor colorWithRed:((hex >> 16) & 255) / 255.0 green:((hex >> 8) & 255) / 255.0 blue:(hex & 255) / 255.0 alpha:a];
}
static UILabel *mkLabel(CGFloat size, UIFontWeight w, UIColor *c) {
    UILabel *l = [UILabel new];
    l.font = [UIFont systemFontOfSize:size weight:w];
    l.textColor = c ?: UIColor.whiteColor;
    l.adjustsFontSizeToFitWidth = YES;
    l.minimumScaleFactor = 0.6;
    return l;
}
static UIVisualEffectView *mkGlass(CGFloat radius) {
    UIVisualEffectView *g = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialDark]];
    g.layer.cornerRadius = radius;
    g.layer.cornerCurve = kCACornerCurveContinuous;
    g.layer.masksToBounds = YES;
    g.layer.borderWidth = 1.0 / UIScreen.mainScreen.scale * 2;
    g.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.22].CGColor;
    g.contentView.backgroundColor = rgb(0x2a2060, 0.22);
    g.userInteractionEnabled = NO;
    return g;
}

// ================= Trang thai man hinh (de tiet kiem pin) =================
static BOOL gScreenOff;
static BOOL homeScreenVisible(UIView *v) {
    if (gScreenOff || !v.window || v.window.hidden || v.alpha < 0.05) return NO;
    UIApplication *app = UIApplication.sharedApplication;
    SEL fm = NSSelectorFromString(@"_accessibilityFrontMostApplication");
    if ([app respondsToSelector:fm] && ((id (*)(id, SEL))objc_msgSend)(app, fm)) return NO;
    Class lm = NSClassFromString(@"SBLockScreenManager");
    id mgr = [lm respondsToSelector:@selector(sharedInstance)] ? [lm performSelector:@selector(sharedInstance)] : nil;
    SEL locked = NSSelectorFromString(@"isUILocked");
    if ([mgr respondsToSelector:locked] && ((BOOL (*)(id, SEL))objc_msgSend)(mgr, locked)) return NO;
    return YES;
}

// ================= CPU / RAM =================
static host_cpu_load_info_data_t gPrevCPU;
static BOOL gHavePrev;
static double readCPU(void) {
    host_cpu_load_info_data_t info;
    mach_msg_type_number_t n = HOST_CPU_LOAD_INFO_COUNT;
    if (host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, (host_info_t)&info, &n) != KERN_SUCCESS) return -1;
    double r = -1;
    if (gHavePrev) {
        double user = info.cpu_ticks[CPU_STATE_USER] - gPrevCPU.cpu_ticks[CPU_STATE_USER];
        double sys  = info.cpu_ticks[CPU_STATE_SYSTEM] - gPrevCPU.cpu_ticks[CPU_STATE_SYSTEM];
        double nice = info.cpu_ticks[CPU_STATE_NICE] - gPrevCPU.cpu_ticks[CPU_STATE_NICE];
        double idle = info.cpu_ticks[CPU_STATE_IDLE] - gPrevCPU.cpu_ticks[CPU_STATE_IDLE];
        double tot = user + sys + nice + idle;
        if (tot > 0) r = (user + sys + nice) / tot;
    }
    gPrevCPU = info;
    gHavePrev = YES;
    return r;
}
static void readRAM(double *usedFrac, double *usedGB, double *totalGB) {
    vm_statistics64_data_t vm;
    mach_msg_type_number_t n = HOST_VM_INFO64_COUNT;
    double total = NSProcessInfo.processInfo.physicalMemory;
    *totalGB = total / 1073741824.0;
    if (host_statistics64(mach_host_self(), HOST_VM_INFO64, (host_info64_t)&vm, &n) != KERN_SUCCESS) { *usedFrac = -1; return; }
    vm_size_t page = 0;
    host_page_size(mach_host_self(), &page);
    double used = ((double)vm.active_count + vm.wire_count + vm.compressor_page_count) * page;
    *usedFrac = MIN(1, used / total);
    *usedGB = used / 1073741824.0;
}

// ================= Thoi tiet =================
static double nv(id x) { return [x isKindOfClass:NSNumber.class] ? [x doubleValue] : 0; }
static id at(id arr, NSInteger i) { return ([arr isKindOfClass:NSArray.class] && i >= 0 && i < (NSInteger)[arr count]) ? arr[i] : nil; }
static NSArray *arr(id x) { return [x isKindOfClass:NSArray.class] ? x : @[]; }
static NSDictionary *gWeather;
static NSTimeInterval gWeatherAt;
static BOOL gWeatherLoading;

static NSArray *cityList(void) {
    return @[ @[@"TP. Hồ Chí Minh", @10.7769, @106.7009], @[@"TP.HCM · Quận 7", @10.7340, @106.7215],
              @[@"Hà Nội", @21.0285, @105.8542], @[@"Đà Nẵng", @16.0544, @108.2022],
              @[@"Hải Phòng", @20.8449, @106.6881], @[@"Cần Thơ", @10.0452, @105.7469],
              @[@"Biên Hoà", @10.9574, @106.8427], @[@"Thủ Dầu Một", @10.9804, @106.6519],
              @[@"Vũng Tàu", @10.3460, @107.0843], @[@"Nha Trang", @12.2388, @109.1967],
              @[@"Đà Lạt", @11.9404, @108.4583], @[@"Huế", @16.4637, @107.5909],
              @[@"Quy Nhơn", @13.7820, @109.2197], @[@"Buôn Ma Thuột", @12.6667, @108.0500],
              @[@"Vinh", @18.6796, @105.6813], @[@"Hạ Long", @20.9599, @107.0425],
              @[@"Phú Quốc", @10.2899, @103.9840] ];
}
static void weatherPlace(NSString **name, double *lat, double *lon) {
    NSInteger i = [GMGetPref(@"weatherCity") integerValue];
    NSArray *cs = cityList();
    if (i >= 0 && i < (NSInteger)cs.count) { *name = cs[i][0]; *lat = [cs[i][1] doubleValue]; *lon = [cs[i][2] doubleValue]; return; }
    NSString *n = GMGetPref(@"weatherName");
    *name = [n isKindOfClass:NSString.class] && n.length ? n : @"Vị trí của bạn";
    *lat = [[GMGetPref(@"weatherLat") description] doubleValue];
    *lon = [[GMGetPref(@"weatherLon") description] doubleValue];
}
static NSArray *wmo(NSInteger c) {   // emoji, mo ta
    if (c == 0) return @[@"☀️", @"Trời quang"];
    if (c == 1) return @[@"🌤", @"Ít mây"];
    if (c == 2) return @[@"⛅", @"Nhiều mây"];
    if (c == 3) return @[@"☁️", @"U ám"];
    if (c == 45 || c == 48) return @[@"🌫", @"Sương mù"];
    if (c >= 51 && c <= 57) return @[@"🌦", @"Mưa phùn"];
    if (c == 61 || c == 80) return @[@"🌦", @"Mưa nhỏ"];
    if (c == 63 || c == 81) return @[@"🌧", @"Mưa vừa"];
    if (c == 65 || c == 82 || c == 66 || c == 67) return @[@"🌧", @"Mưa to"];
    if (c >= 71 && c <= 77) return @[@"🌨", @"Tuyết"];
    if (c == 85 || c == 86) return @[@"🌨", @"Mưa tuyết"];
    if (c >= 95) return @[@"⛈", @"Dông"];
    return @[@"🌡", @"—"];
}
static NSInteger currentHourIndex(NSDictionary *w) {
    NSArray *times = arr(w[@"hourly"][@"time"]);
    NSDateFormatter *f = [NSDateFormatter new];
    f.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    NSString *tz = w[@"timezone"];
    if ([tz isKindOfClass:NSString.class]) f.timeZone = [NSTimeZone timeZoneWithName:tz];
    f.dateFormat = @"yyyy-MM-dd'T'HH";
    NSString *now = [f stringFromDate:NSDate.date];
    for (NSUInteger i = 0; i < times.count; i++) if ([times[i] isKindOfClass:NSString.class] && [times[i] hasPrefix:now]) return i;
    return -1;
}
// Gio mua tiep theo trong hom nay (xac suat >= 50%), tra ve chi so bat dau va ket thuc
static BOOL nextRain(NSDictionary *w, NSInteger *from, NSInteger *to, NSInteger *prob) {
    NSInteger i0 = currentHourIndex(w);
    NSArray *t = arr(w[@"hourly"][@"time"]), *p = arr(w[@"hourly"][@"precipitation_probability"]);
    if (i0 < 0 || p.count < t.count) return NO;
    NSString *day = [t[i0] isKindOfClass:NSString.class] && [t[i0] length] >= 10 ? [t[i0] substringToIndex:10] : nil;
    if (!day) return NO;
    for (NSInteger i = i0; i < (NSInteger)t.count && [t[i] isKindOfClass:NSString.class] && [t[i] hasPrefix:day]; i++) {
        if (nv(p[i]) >= 50) {
            NSInteger j = i, mx = (NSInteger)nv(p[i]);
            while (j + 1 < (NSInteger)t.count && [t[j + 1] isKindOfClass:NSString.class] && [t[j + 1] hasPrefix:day] && nv(p[j + 1]) >= 50) { j++; mx = MAX(mx, (NSInteger)nv(p[j])); }
            *from = i; *to = j; *prob = mx;
            return YES;
        }
    }
    return NO;
}
static NSInteger hourOf(NSString *t) { return [t isKindOfClass:NSString.class] && t.length >= 13 ? [[t substringWithRange:NSMakeRange(11, 2)] integerValue] : 0; }

static void loadWeatherCache(void) {
    if (gWeather) return;
    NSData *d = [NSData dataWithContentsOfFile:kWeatherCache];
    id j = d ? [NSJSONSerialization JSONObjectWithData:d options:0 error:nil] : nil;
    if ([j isKindOfClass:NSDictionary.class] && [j[@"current"] isKindOfClass:NSDictionary.class] && [j[@"hourly"] isKindOfClass:NSDictionary.class] && [j[@"daily"] isKindOfClass:NSDictionary.class]) {
        gWeather = j;
        gWeatherAt = [[[NSFileManager defaultManager] attributesOfItemAtPath:kWeatherCache error:nil].fileModificationDate timeIntervalSince1970];
    }
}
static void fetchWeather(void (^done)(void)) {
    if (gWeatherLoading) return;
    NSString *name; double lat, lon;
    weatherPlace(&name, &lat, &lon);
    if (lat == 0 && lon == 0) return;
    gWeatherLoading = YES;
    NSString *url = [NSString stringWithFormat:@"https://api.open-meteo.com/v1/forecast?latitude=%.4f&longitude=%.4f"
        "&current=temperature_2m,apparent_temperature,relative_humidity_2m,weather_code"
        "&hourly=temperature_2m,precipitation_probability,weather_code"
        "&daily=weather_code,temperature_2m_max,temperature_2m_min&timezone=auto&forecast_days=5", lat, lon];
    NSURLSessionConfiguration *cfg = NSURLSessionConfiguration.ephemeralSessionConfiguration;
    cfg.timeoutIntervalForRequest = 15;
    cfg.waitsForConnectivity = NO;
    [[[NSURLSession sessionWithConfiguration:cfg] dataTaskWithURL:[NSURL URLWithString:url] completionHandler:^(NSData *data, NSURLResponse *r, NSError *e) {
        id j = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            gWeatherLoading = NO;
            if ([j isKindOfClass:NSDictionary.class] && [j[@"current"] isKindOfClass:NSDictionary.class] && [j[@"hourly"] isKindOfClass:NSDictionary.class] && [j[@"daily"] isKindOfClass:NSDictionary.class]) {
                gWeather = j;
                gWeatherAt = NSDate.date.timeIntervalSince1970;
                [[NSFileManager defaultManager] createDirectoryAtPath:kWeatherCache.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil];
                [data writeToFile:kWeatherCache atomically:YES];
            }
            if (done) done();
        });
    }] resume];
}

// ================= Danh sach app (cho A-Z va Tim kiem) =================
static NSString *foldName(NSString *s) {
    NSString *f = [s stringByFoldingWithOptions:NSDiacriticInsensitiveSearch | NSCaseInsensitiveSearch locale:nil];
    return [[f stringByReplacingOccurrencesOfString:@"đ" withString:@"d"] stringByReplacingOccurrencesOfString:@"Đ" withString:@"d"].lowercaseString;
}
static NSArray<NSDictionary *> *allApps(void) {   // @{name, bid, fold}
    Class ic = NSClassFromString(@"SBIconController");
    id ctl = [ic respondsToSelector:@selector(sharedInstance)] ? [ic performSelector:@selector(sharedInstance)] : nil;
    id model = nil, leaf = nil;
    @try { model = [ctl valueForKey:@"model"]; leaf = [model valueForKey:@"leafIcons"]; } @catch (NSException *e) {}
    NSMutableArray *out = [NSMutableArray array];
    NSMutableSet *seen = [NSMutableSet set];
    for (id icon in ([leaf isKindOfClass:NSSet.class] || [leaf isKindOfClass:NSArray.class]) ? leaf : @[]) {
        NSString *bid = nil, *name = nil;
        @try { if ([icon respondsToSelector:@selector(applicationBundleID)]) bid = [icon valueForKey:@"applicationBundleID"]; } @catch (NSException *e) {}
        @try { if ([icon respondsToSelector:@selector(displayName)]) name = [icon valueForKey:@"displayName"]; } @catch (NSException *e) {}
        if (![bid isKindOfClass:NSString.class] || ![name isKindOfClass:NSString.class] || !name.length || [seen containsObject:bid]) continue;
        [seen addObject:bid];
        [out addObject:@{ @"name": name, @"bid": bid, @"fold": foldName(name) }];
    }
    [out sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) { return [a[@"fold"] compare:b[@"fold"]]; }];
    return out;
}
static NSString *letterOf(NSDictionary *app) {
    NSString *f = app[@"fold"];
    unichar c = f.length ? [f characterAtIndex:0] : '#';
    return (c >= 'a' && c <= 'z') ? [NSString stringWithFormat:@"%C", (unichar)(c - 32)] : @"#";
}
static UIImage *appIcon(NSString *bid) {
    SEL s = NSSelectorFromString(@"_applicationIconImageForBundleIdentifier:format:scale:");
    if (![UIImage respondsToSelector:s]) return nil;
    return ((UIImage *(*)(id, SEL, NSString *, int, CGFloat))objc_msgSend)(UIImage.class, s, bid, 2, UIScreen.mainScreen.scale);
}

// Thu mo Spotlight goc cua iOS (quet cac ham co ten "...Spotlight...")
static BOOL openNativeSpotlight(UIView *root) {
    Class ic = NSClassFromString(@"SBIconController");
    id ctl = [ic respondsToSelector:@selector(sharedInstance)] ? [ic performSelector:@selector(sharedInstance)] : nil;
    NSMutableArray *objs = [NSMutableArray array];
    if (ctl) [objs addObject:ctl];
    for (NSString *k in @[@"_rootFolderController", @"rootFolderController"]) {
        id o = nil;
        @try { if ([ctl respondsToSelector:NSSelectorFromString(k)]) o = [ctl valueForKey:k]; } @catch (NSException *e) {}
        if (o) [objs addObject:o];
    }
    if (root) [objs addObject:root];
    for (id o in objs) {
        unsigned n = 0;
        Method *ms = class_copyMethodList([o class], &n);
        SEL pick = NULL;
        for (unsigned i = 0; i < n && !pick; i++) {
            NSString *name = NSStringFromSelector(method_getName(ms[i]));
            NSString *low = name.lowercaseString;
            if ([low rangeOfString:@"spotlight"].location == NSNotFound) continue;
            if (!([low hasPrefix:@"present"] || [low hasPrefix:@"_present"] || [low hasPrefix:@"reveal"] || [low hasPrefix:@"_reveal"])) continue;
            if ([low rangeOfString:@"dismiss"].location != NSNotFound) continue;
            NSMethodSignature *sig = [o methodSignatureForSelector:method_getName(ms[i])];
            BOOL ok = sig != nil;
            for (NSUInteger a = 2; ok && a < sig.numberOfArguments; a++) {
                const char *t = [sig getArgumentTypeAtIndex:a];
                ok = strchr("cBqQiIlL@", t[0]) != NULL;
            }
            if (ok) pick = method_getName(ms[i]);
        }
        free(ms);
        if (!pick) continue;
        NSMethodSignature *sig = [o methodSignatureForSelector:pick];
        NSInvocation *inv = [NSInvocation invocationWithMethodSignature:sig];
        inv.target = o; inv.selector = pick;
        for (NSUInteger a = 2; a < sig.numberOfArguments; a++) {
            const char *t = [sig getArgumentTypeAtIndex:a];
            if (t[0] == 'c' || t[0] == 'B') { BOOL y = YES; [inv setArgument:&y atIndex:a]; }
            else if (t[0] == '@') { id nilObj = nil; [inv setArgument:&nilObj atIndex:a]; }
            else { long long z = 0; [inv setArgument:&z atIndex:a]; }
        }
        @try { [inv invoke]; return YES; } @catch (NSException *e) {}
    }
    return NO;
}

// ================= Lop phu (bang mo rong) =================
@interface GMOverlay : UIControl
@property (nonatomic, strong) UIView *panel;
@property (nonatomic, copy) BOOL (^passThrough)(CGPoint p);
@end
@implementation GMOverlay
- (UIView *)hitTest:(CGPoint)p withEvent:(UIEvent *)e {
    if (self.passThrough && self.passThrough(p)) return nil;
    return [super hitTest:p withEvent:e];
}
- (void)dismiss {
    [self endEditing:YES];
    [UIView animateWithDuration:0.18 animations:^{ self.alpha = 0; self.panel.transform = CGAffineTransformMakeScale(0.96, 0.96); }
                     completion:^(BOOL f) { [self removeFromSuperview]; }];
}
@end
static __weak GMOverlay *gOverlay;

static GMOverlay *presentPanel(UIView *anchorRoot, CGRect panelFrame, UIView *content) {
    [gOverlay dismiss];
    UIWindow *win = anchorRoot.window;
    if (!win) return nil;
    GMOverlay *ov = [[GMOverlay alloc] initWithFrame:win.bounds];
    ov.backgroundColor = [UIColor colorWithWhite:0 alpha:0.28];
    [ov addTarget:ov action:@selector(dismiss) forControlEvents:UIControlEventTouchUpInside];
    UIView *panel = [[UIView alloc] initWithFrame:panelFrame];
    UIVisualEffectView *g = mkGlass(22);
    g.frame = panel.bounds;
    g.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [panel addSubview:g];
    content.frame = panel.bounds;
    [panel addSubview:content];
    [ov addSubview:panel];
    ov.panel = panel;
    ov.alpha = 0;
    panel.transform = CGAffineTransformMakeScale(0.96, 0.96);
    [win addSubview:ov];
    [UIView animateWithDuration:0.22 delay:0 usingSpringWithDamping:0.85 initialSpringVelocity:0.4 options:0 animations:^{
        ov.alpha = 1; panel.transform = CGAffineTransformIdentity;
    } completion:nil];
    gOverlay = ov;
    return ov;
}

// ================= Bang thoi tiet =================
static UIView *weatherSheetContent(CGFloat W) {
    UIScrollView *sc = [UIScrollView new];
    sc.showsVerticalScrollIndicator = NO;
    CGFloat pad = 16, y = 14;
    NSDictionary *w = gWeather;
    NSString *place; double la, lo;
    weatherPlace(&place, &la, &lo);
    if (!w) {
        UILabel *l = mkLabel(14, UIFontWeightRegular, nil);
        l.text = gWeatherLoading ? @"Đang tải thời tiết…" : @"Chưa có dữ liệu. Kiểm tra mạng rồi chạm lại.";
        l.numberOfLines = 0;
        l.frame = CGRectMake(pad, y, W - 2 * pad, 40);
        [sc addSubview:l];
        sc.contentSize = CGSizeMake(W, 70);
        return sc;
    }
    NSDictionary *cur = w[@"current"];
    NSArray *ic = wmo((NSInteger)nv(cur[@"weather_code"]));
    NSDictionary *daily = w[@"daily"];
    UILabel *big = mkLabel(48, UIFontWeightRegular, nil);
    big.text = ic[0];
    big.frame = CGRectMake(pad, y, 60, 60);
    [sc addSubview:big];
    UILabel *tp = mkLabel(44, UIFontWeightLight, nil);
    tp.text = [NSString stringWithFormat:@"%ld°", lround(nv(cur[@"temperature_2m"]))];
    tp.frame = CGRectMake(pad + 64, y + 2, 92, 56);
    [sc addSubview:tp];
    UILabel *ds = mkLabel(13, UIFontWeightRegular, rgb(0xd6d2ff, 1));
    ds.numberOfLines = 4;
    ds.adjustsFontSizeToFitWidth = NO;
    NSString *hi = @"", *lo2 = @"";
    if (arr(daily[@"temperature_2m_max"]).count) { hi = [NSString stringWithFormat:@"%ld", lround(nv(at(daily[@"temperature_2m_max"], 0)))]; lo2 = [NSString stringWithFormat:@"%ld", lround(nv(at(daily[@"temperature_2m_min"], 0)))]; }
    NSMutableAttributedString *as = [[NSMutableAttributedString alloc] initWithString:place attributes:@{NSFontAttributeName: [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold], NSForegroundColorAttributeName: UIColor.whiteColor}];
    [as appendAttributedString:[[NSAttributedString alloc] initWithString:[NSString stringWithFormat:@"\n%@ · Cảm giác %ld°\nẨm %ld%% · Cao %@° · Thấp %@°", ic[1], lround(nv(cur[@"apparent_temperature"])), (long)nv(cur[@"relative_humidity_2m"]), hi, lo2]]];
    ds.attributedText = as;
    ds.frame = CGRectMake(pad + 160, y, W - pad * 2 - 160, 62);
    [sc addSubview:ds];
    y += 72;

    NSInteger rf, rt, rp;
    NSArray *ht = arr(w[@"hourly"][@"time"]);
    if (nextRain(w, &rf, &rt, &rp)) {
        UILabel *al = mkLabel(12.5, UIFontWeightRegular, nil);
        al.numberOfLines = 2;
        al.adjustsFontSizeToFitWidth = NO;
        al.text = rf == rt ? [NSString stringWithFormat:@"🌧  Có thể mưa khoảng %ldh (%ld%%). Nhớ mang áo mưa.", (long)hourOf(ht[rf]), (long)rp]
                           : [NSString stringWithFormat:@"🌧  Có thể mưa khoảng %ldh–%ldh (tới %ld%%). Nhớ mang áo mưa.", (long)hourOf(ht[rf]), (long)hourOf(ht[rt]) + 1, (long)rp];
        UIView *box = [[UIView alloc] initWithFrame:CGRectMake(pad, y, W - 2 * pad, 44)];
        box.backgroundColor = rgb(0xef9f27, 0.18);
        box.layer.cornerRadius = 12;
        box.layer.borderWidth = 1;
        box.layer.borderColor = rgb(0xef9f27, 0.45).CGColor;
        al.frame = CGRectInset(box.bounds, 10, 4);
        [box addSubview:al];
        [sc addSubview:box];
        y += 54;
    }

    // Theo gio
    NSInteger i0 = MAX(0, currentHourIndex(w));
    UIScrollView *hr = [[UIScrollView alloc] initWithFrame:CGRectMake(pad, y, W - 2 * pad, 76)];
    hr.showsHorizontalScrollIndicator = NO;
    CGFloat hx = 0;
    id htemp = w[@"hourly"][@"temperature_2m"], hp = w[@"hourly"][@"precipitation_probability"], hc = w[@"hourly"][@"weather_code"];
    for (NSInteger i = i0; i < MIN((NSInteger)ht.count, i0 + 12); i++) {
        UIView *c = [[UIView alloc] initWithFrame:CGRectMake(hx, 0, 46, 76)];
        c.backgroundColor = i == i0 ? rgb(0x6b55e8, 0.45) : [UIColor colorWithWhite:1 alpha:0.07];
        c.layer.cornerRadius = 12;
        NSString *p = nv(at(hp, i)) >= 10 ? [NSString stringWithFormat:@"%ld%%", lround(nv(at(hp, i)))] : @"";
        NSArray *parts = @[ i == i0 ? @"Giờ" : [NSString stringWithFormat:@"%ldh", (long)hourOf(ht[i])], wmo((NSInteger)nv(at(hc, i)))[0],
                            [NSString stringWithFormat:@"%ld°", lround(nv(at(htemp, i)))], p ];
        for (int k = 0; k < 4; k++) {
            UILabel *l = mkLabel(k == 2 ? 13 : (k == 3 ? 9.5 : 11), k == 2 ? UIFontWeightBold : UIFontWeightRegular, k == 3 ? rgb(0x8fc7ff, 1) : nil);
            l.textAlignment = NSTextAlignmentCenter;
            l.text = parts[k];
            l.frame = CGRectMake(0, 5 + k * 17, 46, 16);
            [c addSubview:l];
        }
        [hr addSubview:c];
        hx += 50;
    }
    hr.contentSize = CGSizeMake(hx - 4, 76);
    [sc addSubview:hr];
    y += 88;

    UILabel *sec = mkLabel(12, UIFontWeightSemibold, rgb(0xb8b2f0, 1));
    sec.text = @"5 NGÀY TỚI";
    sec.frame = CGRectMake(pad, y, 200, 16);
    [sc addSubview:sec];
    y += 22;
    NSArray *dt = arr(daily[@"time"]); id dmax = daily[@"temperature_2m_max"], dmin = daily[@"temperature_2m_min"], dc = daily[@"weather_code"];
    double gmin = 99, gmax = -99;
    for (NSUInteger i = 0; i < dt.count; i++) { gmin = MIN(gmin, nv(at(dmin, i))); gmax = MAX(gmax, nv(at(dmax, i))); }
    double span = MAX(1, gmax - gmin);
    NSDateFormatter *inF = [NSDateFormatter new];
    inF.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    inF.dateFormat = @"yyyy-MM-dd";
    NSArray *wd = @[@"", @"Chủ nhật", @"Thứ 2", @"Thứ 3", @"Thứ 4", @"Thứ 5", @"Thứ 6", @"Thứ 7"];
    for (NSUInteger i = 0; i < dt.count; i++) {
        NSDate *d = [dt[i] isKindOfClass:NSString.class] ? [inF dateFromString:dt[i]] : nil;
        NSInteger wdi = d ? [[NSCalendar currentCalendar] component:NSCalendarUnitWeekday fromDate:d] : 0;
        UILabel *dn = mkLabel(13, UIFontWeightRegular, nil);
        dn.text = i == 0 ? @"Hôm nay" : wd[wdi];
        dn.frame = CGRectMake(pad, y, 70, 28);
        [sc addSubview:dn];
        UILabel *di = mkLabel(15, UIFontWeightRegular, nil);
        di.text = wmo((NSInteger)nv(at(dc, i)))[0];
        di.frame = CGRectMake(pad + 72, y, 24, 28);
        [sc addSubview:di];
        CGFloat bx = pad + 102, bw = W - pad * 2 - 102 - 72;
        UIView *track = [[UIView alloc] initWithFrame:CGRectMake(bx, y + 12, bw, 4)];
        track.backgroundColor = [UIColor colorWithWhite:1 alpha:0.15];
        track.layer.cornerRadius = 2;
        CGFloat a = (nv(at(dmin, i)) - gmin) / span, b = (nv(at(dmax, i)) - gmin) / span;
        CAGradientLayer *gr = [CAGradientLayer layer];
        gr.frame = CGRectMake(a * bw, 0, MAX(6, (b - a) * bw), 4);
        gr.cornerRadius = 2;
        gr.startPoint = CGPointMake(0, 0.5); gr.endPoint = CGPointMake(1, 0.5);
        gr.colors = @[(id)rgb(0x5dcaa5, 1).CGColor, (id)rgb(0xef9f27, 1).CGColor];
        [track.layer addSublayer:gr];
        [sc addSubview:track];
        UILabel *tl = mkLabel(13, UIFontWeightRegular, rgb(0xd6d2ff, 1));
        tl.textAlignment = NSTextAlignmentRight;
        NSMutableAttributedString *t = [[NSMutableAttributedString alloc] initWithString:[NSString stringWithFormat:@"%ld°  ", lround(nv(at(dmin, i)))]];
        [t appendAttributedString:[[NSAttributedString alloc] initWithString:[NSString stringWithFormat:@"%ld°", lround(nv(at(dmax, i)))] attributes:@{NSForegroundColorAttributeName: UIColor.whiteColor, NSFontAttributeName: [UIFont systemFontOfSize:13 weight:UIFontWeightBold]}]];
        tl.attributedText = t;
        tl.frame = CGRectMake(W - pad - 68, y, 68, 28);
        [sc addSubview:tl];
        y += 32;
    }
    UILabel *ft = mkLabel(10.5, UIFontWeightRegular, rgb(0x9a94d0, 1));
    NSInteger mins = (NSInteger)((NSDate.date.timeIntervalSince1970 - gWeatherAt) / 60);
    ft.text = [NSString stringWithFormat:@"Cập nhật %@ · Nguồn: Open-Meteo", mins < 1 ? @"vừa xong" : [NSString stringWithFormat:@"%ld phút trước", (long)mins]];
    ft.frame = CGRectMake(pad, y + 4, W - 2 * pad, 16);
    [sc addSubview:ft];
    sc.contentSize = CGSizeMake(W, y + 30);
    return sc;
}

// ================= O tren Dock =================
@interface GMStripView : UIControl
@property (nonatomic, strong) UIView *weather, *search, *stats;
@property (nonatomic, strong) UILabel *wIcon, *wTemp, *wSub, *sLabel, *cpuV, *ramV, *cpuT, *ramT;
@property (nonatomic, strong) UIView *cpuBar, *ramBar, *cpuFill, *ramFill;
@property (nonatomic, strong) UIImageView *sIcon;
@property (nonatomic) BOOL roundSearch;
@property (nonatomic, weak) UIView *root;
@property (nonatomic, strong) NSTimer *timer;
@property (nonatomic) double cpu, ram, ramGB, ramTotal;
@property (nonatomic, strong) NSMutableArray<NSNumber *> *cpuHist;
@end

@interface GMStripView (Search)
- (void)openSearch;
@end

static __weak GMStripView *gStrip;
static void GMStripRestartTimer(void);

@implementation GMStripView
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        _cpu = -1; _ram = -1;
        _cpuHist = [NSMutableArray array];
        _weather = [self cell]; _search = [self cell]; _stats = [self cell];
        _wIcon = mkLabel(16, UIFontWeightRegular, nil); _wIcon.textAlignment = NSTextAlignmentCenter;
        _wTemp = mkLabel(13, UIFontWeightBold, nil);
        _wSub = mkLabel(8.5, UIFontWeightRegular, rgb(0xd6d2ff, 1));
        for (UIView *v in @[_wIcon, _wTemp, _wSub]) [_weather addSubview:v];
        _sLabel = mkLabel(13, UIFontWeightMedium, nil);
        _sLabel.textAlignment = NSTextAlignmentCenter;
        _sLabel.text = @"🔍 Tìm";
        [_search addSubview:_sLabel];
        _sIcon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"magnifyingglass" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:11 weight:UIImageSymbolWeightSemibold]]];
        _sIcon.tintColor = [UIColor colorWithWhite:1 alpha:0.92];
        _sIcon.contentMode = UIViewContentModeCenter;
        [_search addSubview:_sIcon];
        _cpuT = mkLabel(9, UIFontWeightMedium, rgb(0xd6d2ff, 1)); _cpuT.text = @"CPU";
        _ramT = mkLabel(9, UIFontWeightMedium, rgb(0xd6d2ff, 1)); _ramT.text = @"RAM";
        _cpuV = mkLabel(10, UIFontWeightBold, nil); _cpuV.textAlignment = NSTextAlignmentRight; _cpuV.text = @"—";
        _ramV = mkLabel(10, UIFontWeightBold, nil); _ramV.textAlignment = NSTextAlignmentRight; _ramV.text = @"—";
        _cpuBar = [UIView new]; _ramBar = [UIView new];
        _cpuFill = [UIView new]; _ramFill = [UIView new];
        _cpuFill.backgroundColor = rgb(0x5dcaa5, 1); _ramFill.backgroundColor = rgb(0xef9f27, 1);
        for (UIView *b in @[_cpuBar, _ramBar]) { b.backgroundColor = [UIColor colorWithWhite:1 alpha:0.16]; b.layer.cornerRadius = 1.5; b.clipsToBounds = YES; }
        [_cpuBar addSubview:_cpuFill]; [_ramBar addSubview:_ramFill];
        for (UIView *v in @[_cpuT, _ramT, _cpuV, _ramV, _cpuBar, _ramBar]) [_stats addSubview:v];
        [self refreshWeatherCell];
        readCPU();
    }
    return self;
}
- (UIView *)cell {
    UIView *c = [UIView new];
    UIVisualEffectView *g = mkGlass(10);
    g.tag = 77;
    [c addSubview:g];
    [self addSubview:c];
    return c;
}
- (void)layoutCells:(NSArray<NSValue *> *)frames {
    NSArray *cells = @[_weather, _search, _stats];
    for (NSUInteger i = 0; i < 3; i++) {
        UIView *c = cells[i];
        c.frame = [frames[i] CGRectValue];
        CGFloat r = (c == _search && _roundSearch) ? c.bounds.size.height / 2 : MAX(0, MIN(c.bounds.size.height / 2, pd(@"stripRadius")));
        UIView *g = [c viewWithTag:77];
        g.frame = c.bounds;
        g.layer.cornerRadius = r;
    }
    CGFloat h = _weather.bounds.size.height, w = _weather.bounds.size.width;
    _wIcon.frame = CGRectMake(4, 0, MIN(26, w * 0.3), h);
    CGFloat tx = CGRectGetMaxX(_wIcon.frame) + 2;
    _wTemp.frame = CGRectMake(tx, h * 0.10, w - tx - 5, h * 0.48);
    _wSub.frame = CGRectMake(tx, h * 0.55, w - tx - 5, h * 0.34);
    _sLabel.frame = CGRectInset(_search.bounds, 4, 0);
    _sIcon.frame = _search.bounds;
    _sLabel.hidden = _roundSearch;
    _sIcon.hidden = !_roundSearch;
    CGFloat sw = _stats.bounds.size.width, sh = _stats.bounds.size.height;
    CGFloat lh = sh / 2, p = 8;
    _cpuT.frame = CGRectMake(p, 2, 24, lh - 2);
    _ramT.frame = CGRectMake(p, lh, 24, lh - 2);
    _cpuV.frame = CGRectMake(sw - p - 30, 2, 30, lh - 2);
    _ramV.frame = CGRectMake(sw - p - 30, lh, 30, lh - 2);
    CGFloat bx = p + 26, bw = MAX(8, sw - bx - p - 33);
    _cpuBar.frame = CGRectMake(bx, 2 + (lh - 2) / 2 - 1.5, bw, 3);
    _ramBar.frame = CGRectMake(bx, lh + (lh - 2) / 2 - 1.5, bw, 3);
    [self applyStats:NO];
}
- (void)applyVisibility {
    _weather.hidden = !pb(@"stripWeather");
    _search.hidden = !pb(@"stripSearch");
    _stats.hidden = !pb(@"stripStats");
}
- (void)refreshWeatherCell {
    NSDictionary *w = gWeather;
    if (!w) { _wIcon.text = @"🌡"; _wTemp.text = @"—°"; _wSub.text = gWeatherLoading ? @"Đang tải" : @"Thời tiết"; return; }
    NSDictionary *cur = w[@"current"];
    NSArray *ic = wmo((NSInteger)nv(cur[@"weather_code"]));
    _wIcon.text = ic[0];
    _wTemp.text = [NSString stringWithFormat:@"%ld°", lround(nv(cur[@"temperature_2m"]))];
    NSInteger rf, rt, rp;
    if (nextRain(w, &rf, &rt, &rp)) {
        NSInteger h = hourOf(at(w[@"hourly"][@"time"], rf));
        _wSub.text = rf == currentHourIndex(w) ? @"Đang mưa" : [NSString stringWithFormat:@"Mưa %ldh", (long)h];
    } else _wSub.text = ic[1];
}
- (void)applyStats:(BOOL)animated {
    CGFloat bw = _cpuBar.bounds.size.width, bh = _cpuBar.bounds.size.height;
    void (^set)(void) = ^{
        self.cpuFill.frame = CGRectMake(0, 0, bw * MAX(0, MIN(1, self.cpu)), bh);
        self.ramFill.frame = CGRectMake(0, 0, bw * MAX(0, MIN(1, self.ram)), bh);
    };
    if (animated) [UIView animateWithDuration:0.35 animations:set]; else set();
    if (_cpu >= 0) _cpuV.text = [NSString stringWithFormat:@"%ld%%", lround(_cpu * 100)];
    if (_ram >= 0) _ramV.text = [NSString stringWithFormat:@"%ld%%", lround(_ram * 100)];
}
- (void)tick {
    if (!homeScreenVisible(self)) return;
    if (pb(@"stripStats")) {
        double c = readCPU();
        if (c >= 0) { _cpu = c; [_cpuHist addObject:@(c)]; if (_cpuHist.count > 40) [_cpuHist removeObjectAtIndex:0]; }
        double f, u, t; readRAM(&f, &u, &t);
        if (f >= 0) { _ram = f; _ramGB = u; _ramTotal = t; }
        [self applyStats:YES];
    }
    if (pb(@"stripWeather")) {
        double every = MAX(15, pd(@"weatherInterval")) * 60;
        if (NSDate.date.timeIntervalSince1970 - gWeatherAt >= every)
            fetchWeather(^{ [gStrip refreshWeatherCell]; });
    }
}
- (UIView *)cellAt:(CGPoint)p {
    for (UIView *c in @[_weather, _search, _stats]) if (!c.hidden && CGRectContainsPoint(CGRectInset(c.frame, -3, -6), p)) return c;
    return nil;
}
- (UIView *)hitTest:(CGPoint)p withEvent:(UIEvent *)e {
    if (self.hidden || self.alpha < 0.05) return nil;
    return [self cellAt:p] ? self : nil;
}
- (BOOL)beginTrackingWithTouch:(UITouch *)t withEvent:(UIEvent *)e {
    UIView *c = [self cellAt:[t locationInView:self]];
    [UIView animateWithDuration:0.12 animations:^{ c.transform = CGAffineTransformMakeScale(0.95, 0.95); }];
    return YES;
}
- (void)endTrackingWithTouch:(UITouch *)t withEvent:(UIEvent *)e {
    CGPoint p = [t locationInView:self];
    for (UIView *c in @[_weather, _search, _stats]) [UIView animateWithDuration:0.15 animations:^{ c.transform = CGAffineTransformIdentity; }];
    UIView *c = [self cellAt:p];
    if (!c) return;
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
    if (c == _weather) [self openWeather];
    else if (c == _search) [self openSearch];
    else [self openStats];
}
- (void)cancelTrackingWithEvent:(UIEvent *)e {
    for (UIView *c in @[_weather, _search, _stats]) c.transform = CGAffineTransformIdentity;
}
- (CGRect)sheetFrameMaxHeight:(CGFloat)want {
    UIWindow *win = self.window;
    CGRect s = [self convertRect:self.bounds toView:win];
    CGFloat top = win.safeAreaInsets.top + 12;
    CGFloat h = MIN(want, CGRectGetMinY(s) - 10 - top);
    return CGRectMake(CGRectGetMinX(s), CGRectGetMinY(s) - 10 - h, s.size.width, h);
}
- (void)openWeather {
    CGRect f = [self sheetFrameMaxHeight:520];
    presentPanel(self, f, weatherSheetContent(f.size.width));
    if (!gWeather || NSDate.date.timeIntervalSince1970 - gWeatherAt > 10 * 60)
        fetchWeather(^{
            [gStrip refreshWeatherCell];
            GMOverlay *ov = gOverlay;
            if (!ov.superview) return;
            UIView *old = ov.panel.subviews.lastObject;
            UIView *n = weatherSheetContent(ov.panel.bounds.size.width);
            n.frame = ov.panel.bounds;
            [old removeFromSuperview];
            [ov.panel addSubview:n];
        });
}
- (void)openStats {
    CGRect f = [self sheetFrameMaxHeight:300];
    UIView *v = [[UIView alloc] initWithFrame:CGRectMake(0, 0, f.size.width, f.size.height)];
    CGFloat W = f.size.width, pad = 16, y = 16;
    double c = readCPU(); if (c >= 0) _cpu = c;
    double fr, u, t; readRAM(&fr, &u, &t); if (fr >= 0) { _ram = fr; _ramGB = u; _ramTotal = t; }
    NSArray *rows = @[ @[@"CPU", [NSString stringWithFormat:@"%ld%%", lround(MAX(0, _cpu) * 100)], @(MAX(0, _cpu)), @0x5dcaa5,
                         [NSString stringWithFormat:@"%lu nhân", (unsigned long)NSProcessInfo.processInfo.activeProcessorCount]],
                       @[@"RAM", [NSString stringWithFormat:@"%ld%%", lround(MAX(0, _ram) * 100)], @(MAX(0, _ram)), @0xef9f27,
                         [NSString stringWithFormat:@"%.1f / %.1f GB", _ramGB, _ramTotal]] ];
    NSDictionary *fs = [[NSFileManager defaultManager] attributesOfFileSystemForPath:@"/var/mobile" error:nil];
    double tot = [fs[NSFileSystemSize] doubleValue], fre = [fs[NSFileSystemFreeSize] doubleValue];
    if (tot > 0) rows = [rows arrayByAddingObject:@[@"Bộ nhớ", [NSString stringWithFormat:@"%.0f%%", (1 - fre / tot) * 100], @(1 - fre / tot), @0x8fc7ff,
                                                     [NSString stringWithFormat:@"Còn trống %.0f GB", fre / 1e9]]];
    for (NSArray *r in rows) {
        UILabel *n = mkLabel(13, UIFontWeightSemibold, nil); n.text = r[0]; n.frame = CGRectMake(pad, y, 80, 18); [v addSubview:n];
        UILabel *val = mkLabel(20, UIFontWeightBold, nil); val.text = r[1]; val.textAlignment = NSTextAlignmentRight;
        val.frame = CGRectMake(W - pad - 90, y - 4, 90, 24); [v addSubview:val];
        UILabel *sub = mkLabel(11, UIFontWeightRegular, rgb(0xc9c4ff, 1)); sub.text = r[4]; sub.frame = CGRectMake(pad, y + 20, W - 2 * pad - 90, 14); [v addSubview:sub];
        UIView *tr = [[UIView alloc] initWithFrame:CGRectMake(pad, y + 40, W - 2 * pad, 6)];
        tr.backgroundColor = [UIColor colorWithWhite:1 alpha:0.14]; tr.layer.cornerRadius = 3; tr.clipsToBounds = YES;
        UIView *fl = [[UIView alloc] initWithFrame:CGRectMake(0, 0, tr.bounds.size.width * MIN(1, [r[2] doubleValue]), 6)];
        fl.backgroundColor = rgb([r[3] intValue], 1); [tr addSubview:fl]; [v addSubview:tr];
        y += 60;
    }
    if (_cpuHist.count > 2) {
        UILabel *h = mkLabel(11, UIFontWeightRegular, rgb(0xb8b2f0, 1)); h.text = @"CPU gần đây"; h.frame = CGRectMake(pad, y, 120, 14); [v addSubview:h];
        CGFloat gw = W - 2 * pad, gh = 34;
        UIBezierPath *path = [UIBezierPath bezierPath];
        for (NSUInteger i = 0; i < _cpuHist.count; i++) {
            CGPoint p = CGPointMake(pad + gw * i / (_cpuHist.count - 1), y + 18 + gh * (1 - MIN(1, _cpuHist[i].doubleValue)));
            if (i) [path addLineToPoint:p]; else [path moveToPoint:p];
        }
        CAShapeLayer *ln = [CAShapeLayer layer]; ln.path = path.CGPath; ln.strokeColor = rgb(0x5dcaa5, 1).CGColor; ln.fillColor = nil; ln.lineWidth = 1.5;
        [v.layer addSublayer:ln];
        y += 18 + gh + 10;
    }
    NSTimeInterval up = NSProcessInfo.processInfo.systemUptime;
    UILabel *ft = mkLabel(11, UIFontWeightRegular, rgb(0x9a94d0, 1));
    ft.text = [NSString stringWithFormat:@"Máy đã chạy %ld ngày %ld giờ", (long)(up / 86400), (long)((long)up % 86400 / 3600)];
    ft.frame = CGRectMake(pad, y, W - 2 * pad, 14); [v addSubview:ft];
    y += 26;
    f.origin.y += f.size.height - MIN(f.size.height, y);
    f.size.height = MIN(f.size.height, y);
    presentPanel(self, f, v);
}
@end

// ================= Bang tim kiem app =================
@interface GMAppList : UIView <UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate>
@property (nonatomic, strong) UITableView *table;
@property (nonatomic, strong) UITextField *field;
@property (nonatomic, strong) NSArray<NSDictionary *> *all, *shown;
@property (nonatomic, weak) UIView *root;
@property (nonatomic, copy) NSString *title;
@end
@implementation GMAppList
- (instancetype)initWithFrame:(CGRect)f apps:(NSArray *)apps search:(BOOL)search title:(NSString *)title {
    if ((self = [super initWithFrame:f])) {
        _all = apps; _shown = apps; _title = title;
        CGFloat top = 10;
        if (search) {
            _field = [[UITextField alloc] initWithFrame:CGRectMake(12, 12, f.size.width - 24 - 78, 36)];
            _field.backgroundColor = [UIColor colorWithWhite:1 alpha:0.12];
            _field.layer.cornerRadius = 10;
            _field.textColor = UIColor.whiteColor;
            _field.tintColor = rgb(0xb8a9ff, 1);
            _field.attributedPlaceholder = [[NSAttributedString alloc] initWithString:@"Tìm app…" attributes:@{NSForegroundColorAttributeName: [UIColor colorWithWhite:1 alpha:0.45]}];
            _field.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 10, 10)];
            _field.leftViewMode = UITextFieldViewModeAlways;
            _field.clearButtonMode = UITextFieldViewModeWhileEditing;
            _field.returnKeyType = UIReturnKeyGo;
            _field.autocorrectionType = UITextAutocorrectionTypeNo;
            _field.keyboardAppearance = UIKeyboardAppearanceDark;
            _field.delegate = self;
            [_field addTarget:self action:@selector(changed) forControlEvents:UIControlEventEditingChanged];
            [self addSubview:_field];
            UIButton *sp = [UIButton buttonWithType:UIButtonTypeSystem];
            [sp setTitle:@"Spotlight" forState:UIControlStateNormal];
            sp.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
            [sp setTitleColor:rgb(0xc9bfff, 1) forState:UIControlStateNormal];
            sp.frame = CGRectMake(f.size.width - 12 - 74, 12, 74, 36);
            [sp addTarget:self action:@selector(spotlight) forControlEvents:UIControlEventTouchUpInside];
            [self addSubview:sp];
            top = 56;
        } else if (title) {
            UILabel *t = mkLabel(26, UIFontWeightBold, nil);
            t.text = title;
            t.frame = CGRectMake(16, 8, 120, 34);
            [self addSubview:t];
            UILabel *c = mkLabel(12, UIFontWeightRegular, rgb(0xc9c4ff, 1));
            c.text = [NSString stringWithFormat:@"%lu app", (unsigned long)apps.count];
            c.textAlignment = NSTextAlignmentRight;
            c.frame = CGRectMake(f.size.width - 116, 16, 100, 20);
            [self addSubview:c];
            top = 44;
        }
        _table = [[UITableView alloc] initWithFrame:CGRectMake(0, top, f.size.width, f.size.height - top - 6) style:UITableViewStylePlain];
        _table.backgroundColor = UIColor.clearColor;
        _table.separatorColor = [UIColor colorWithWhite:1 alpha:0.08];
        _table.rowHeight = 48;
        _table.dataSource = self; _table.delegate = self;
        _table.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
        _table.autoresizingMask = UIViewAutoresizingFlexibleHeight | UIViewAutoresizingFlexibleWidth;
        [self addSubview:_table];
    }
    return self;
}
- (void)changed {
    NSString *q = foldName(_field.text ?: @"");
    q = [q stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    if (!q.length) { _shown = _all; [_table reloadData]; return; }
    NSMutableArray *pre = [NSMutableArray array], *mid = [NSMutableArray array];
    for (NSDictionary *a in _all) {
        NSString *f = a[@"fold"];
        if ([f hasPrefix:q]) [pre addObject:a];
        else if ([f rangeOfString:q].location != NSNotFound || [[a[@"bid"] lowercaseString] rangeOfString:q].location != NSNotFound) [mid addObject:a];
    }
    _shown = [pre arrayByAddingObjectsFromArray:mid];
    [_table reloadData];
}
- (BOOL)textFieldShouldReturn:(UITextField *)t {
    if (_shown.count) [self launch:_shown[0]];
    return NO;
}
- (void)spotlight {
    UIView *root = _root;
    [gOverlay dismiss];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ openNativeSpotlight(root); });
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return _shown.count ?: 1; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *c = [t dequeueReusableCellWithIdentifier:@"a"] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"a"];
    c.backgroundColor = UIColor.clearColor;
    c.textLabel.textColor = UIColor.whiteColor;
    c.textLabel.font = [UIFont systemFontOfSize:15];
    UIView *sel = [UIView new]; sel.backgroundColor = [UIColor colorWithWhite:1 alpha:0.12]; c.selectedBackgroundView = sel;
    if (!_shown.count) { c.textLabel.text = @"Không tìm thấy app"; c.textLabel.textColor = [UIColor colorWithWhite:1 alpha:0.5]; c.imageView.image = nil; return c; }
    NSDictionary *a = _shown[ip.row];
    c.textLabel.text = a[@"name"];
    UIImage *img = appIcon(a[@"bid"]);
    if (img) {
        UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(32, 32)];
        c.imageView.image = [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, 32, 32) cornerRadius:7.5] addClip];
            [img drawInRect:CGRectMake(0, 0, 32, 32)];
        }];
    } else c.imageView.image = nil;
    return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [t deselectRowAtIndexPath:ip animated:YES];
    if (_shown.count) [self launch:_shown[ip.row]];
}
- (void)launch:(NSDictionary *)a {
    [self endEditing:YES];
    [gOverlay dismiss];
    NSString *bid = a[@"bid"];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.12 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ GMLaunchBundle(bid); });
}
@end

@implementation GMStripView (SearchImpl)
- (void)openSearch {
    UIWindow *win = self.window;
    CGRect s = [self convertRect:self.bounds toView:win];
    CGFloat top = win.safeAreaInsets.top + 12;
    CGRect f = CGRectMake(CGRectGetMinX(s), top, s.size.width, MIN(360, win.bounds.size.height * 0.42));
    GMAppList *l = [[GMAppList alloc] initWithFrame:CGRectMake(0, 0, f.size.width, f.size.height) apps:allApps() search:YES title:nil];
    l.root = self.root;
    presentPanel(self, f, l);
    dispatch_async(dispatch_get_main_queue(), ^{ [l.field becomeFirstResponder]; });
}
@end

// ================= Thanh chu cai A-Z =================
static NSArray<NSString *> *azLetters(void) {
    static NSArray *a;
    if (!a) {
        NSMutableArray *m = [NSMutableArray array];
        for (unichar c = 'A'; c <= 'Z'; c++) [m addObject:[NSString stringWithFormat:@"%C", c]];
        [m addObject:@"#"];
        a = m;
    }
    return a;
}

@interface GMAZBar : UIControl
@property (nonatomic, strong) UIView *lettersBox;
@property (nonatomic, strong) UIVisualEffectView *glass;
@property (nonatomic, strong) NSArray<UILabel *> *labels;
@property (nonatomic, strong) NSArray<NSDictionary *> *apps;
@property (nonatomic, strong) NSSet<NSString *> *present;
@property (nonatomic) NSInteger current;
@property (nonatomic, strong) UISelectionFeedbackGenerator *fb;
@property (nonatomic, strong) UILabel *bubble;
@end
static __weak GMAZBar *gAZ;

@implementation GMAZBar
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        _current = -1;
        _lettersBox = [[UIView alloc] initWithFrame:self.bounds];
        _lettersBox.userInteractionEnabled = NO;
        _glass = mkGlass(9);
        [_lettersBox addSubview:_glass];
        NSMutableArray *ls = [NSMutableArray array];
        for (NSString *s in azLetters()) {
            UILabel *l = mkLabel(9, UIFontWeightSemibold, nil);
            l.textAlignment = NSTextAlignmentCenter;
            l.text = s;
            [_lettersBox addSubview:l];
            [ls addObject:l];
        }
        _labels = ls;
        [self addSubview:_lettersBox];
        _bubble = mkLabel(30, UIFontWeightBold, nil);
        _bubble.textAlignment = NSTextAlignmentCenter;
        _bubble.backgroundColor = rgb(0x6b55e8, 0.92);
        _bubble.layer.cornerRadius = 26;
        _bubble.layer.masksToBounds = YES;
        _bubble.alpha = 0;
        [self addSubview:_bubble];
        self.clipsToBounds = NO;
        [self applyMode];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    _lettersBox.frame = self.bounds;
    _glass.frame = CGRectInset(self.bounds, 1, 0);
    CGFloat h = self.bounds.size.height / _labels.count;
    for (NSUInteger i = 0; i < _labels.count; i++) _labels[i].frame = CGRectMake(0, i * h, self.bounds.size.width, h);
}
- (void)applyMode {
    BOOL always = [GMGetPref(@"azMode") integerValue] == 0;
    _lettersBox.alpha = always ? 1 : 0;
}
- (void)refreshPresence {
    _apps = allApps();
    NSMutableSet *p = [NSMutableSet set];
    for (NSDictionary *a in _apps) [p addObject:letterOf(a)];
    _present = p;
    for (UILabel *l in _labels) l.alpha = [p containsObject:l.text] ? 1 : 0.3;
}
- (UIView *)hitTest:(CGPoint)p withEvent:(UIEvent *)e {
    if (self.hidden || self.alpha < 0.05) return nil;
    return CGRectContainsPoint(CGRectInset(self.bounds, -4, 0), p) ? self : nil;
}
- (NSInteger)indexAt:(CGPoint)p {
    NSInteger i = (NSInteger)floor(p.y / (self.bounds.size.height / _labels.count));
    return MAX(0, MIN((NSInteger)_labels.count - 1, i));
}
- (void)gmPick:(NSInteger)i {
    if (i == _current) return;
    _current = i;
    NSString *L = azLetters()[i];
    for (NSUInteger k = 0; k < _labels.count; k++) {
        _labels[k].textColor = k == (NSUInteger)i ? rgb(0xc9bfff, 1) : UIColor.whiteColor;
        _labels[k].transform = k == (NSUInteger)i ? CGAffineTransformMakeScale(1.35, 1.35) : CGAffineTransformIdentity;
    }
    [_fb selectionChanged];
    [_fb prepare];
    _bubble.text = L;
    CGFloat y = (i + 0.5) * self.bounds.size.height / _labels.count;
    _bubble.frame = CGRectMake(-70, y - 26, 52, 52);
    _bubble.alpha = 1;
}
- (BOOL)beginTrackingWithTouch:(UITouch *)t withEvent:(UIEvent *)e {
    [gOverlay dismiss];
    [self refreshPresence];
    _fb = [UISelectionFeedbackGenerator new];
    [_fb prepare];
    _current = -1;
    [UIView animateWithDuration:0.15 animations:^{ self.lettersBox.alpha = 1; }];
    [self gmPick:[self indexAt:[t locationInView:self]]];
    return YES;
}
- (BOOL)continueTrackingWithTouch:(UITouch *)t withEvent:(UIEvent *)e {
    [self gmPick:[self indexAt:[t locationInView:self]]];
    return YES;
}
- (void)finish {
    [UIView animateWithDuration:0.2 animations:^{ self.bubble.alpha = 0; }];
    for (UILabel *l in _labels) { l.transform = CGAffineTransformIdentity; l.textColor = UIColor.whiteColor; }
}
- (void)endTrackingWithTouch:(UITouch *)t withEvent:(UIEvent *)e {
    NSInteger i = _current;
    [self finish];
    if (i >= 0) [self showLetter:azLetters()[i]];
    _current = -1;
}
- (void)cancelTrackingWithEvent:(UIEvent *)e { [self finish]; [self fadeIfNeeded]; _current = -1; }
- (void)fadeIfNeeded {
    if ([GMGetPref(@"azMode") integerValue] == 0) return;
    [UIView animateWithDuration:0.3 delay:0.6 options:UIViewAnimationOptionBeginFromCurrentState animations:^{ self.lettersBox.alpha = 0; } completion:nil];
}
- (void)showLetter:(NSString *)L {
    NSMutableArray *list = [NSMutableArray array];
    for (NSDictionary *a in _apps) if ([letterOf(a) isEqualToString:L]) [list addObject:a];
    UIWindow *win = self.window;
    CGRect bar = [self convertRect:self.bounds toView:win];
    CGFloat W = MIN(250, win.bounds.size.width - 90);
    CGFloat H = MIN(44 + 6 + 48 * MAX(1, list.count), 44 + 6 + 48 * 7.5);
    CGFloat cy = bar.origin.y + (([azLetters() indexOfObject:L] + 0.5) * bar.size.height / azLetters().count);
    CGFloat y = MAX(win.safeAreaInsets.top + 10, MIN(cy - H / 2, win.bounds.size.height - win.safeAreaInsets.bottom - 10 - H));
    CGRect f = CGRectMake(CGRectGetMinX(bar) - 10 - W, y, W, H);
    GMAppList *l = [[GMAppList alloc] initWithFrame:CGRectMake(0, 0, W, H) apps:list search:NO title:L];
    GMOverlay *ov = presentPanel(self, f, l);
    __weak GMAZBar *weak = self;
    ov.passThrough = ^BOOL(CGPoint p) {   // cho phep cham tiep vao thanh chu cai khi bang dang mo
        GMAZBar *b = weak;
        return b && CGRectContainsPoint(CGRectInset([b convertRect:b.bounds toView:b.window], -4, 0), p);
    };
    [ov addTarget:self action:@selector(fadeIfNeeded) forControlEvents:UIControlEventTouchUpInside];
}
@end

// ================= Gan vao man hinh chinh va tinh vi tri =================
static UIView *findView(UIView *v, NSString *cls, int depth) {
    if (!v || depth > 9) return nil;
    if ([NSStringFromClass(v.class) isEqualToString:cls]) return v;
    for (UIView *s in v.subviews) { UIView *f = findView(s, cls, depth + 1); if (f) return f; }
    return nil;
}
static BOOL insideDock(UIView *v) {
    for (UIView *p = v; p; p = p.superview) if ([NSStringFromClass(p.class) containsString:@"Dock"]) return YES;
    return NO;
}
static void collectLists(UIView *v, NSMutableArray *out, int depth) {
    if (!v || depth > 8) return;
    if ([NSStringFromClass(v.class) isEqualToString:@"SBIconListView"] && !insideDock(v)) { [out addObject:v]; return; }
    for (UIView *s in v.subviews) collectLists(s, out, depth + 1);
}
static UIView *imageViewOf(UIView *iv, int d) {
    if (d > 3) return nil;
    for (UIView *v in iv.subviews) {
        if ([NSStringFromClass(v.class) containsString:@"IconImageView"]) return v;
        UIView *f = imageViewOf(v, d + 1);
        if (f) return f;
    }
    return nil;
}

typedef struct { BOOL ok; CGFloat x0, px, iw, y0, py, lastBottom, dockTop; NSInteger cols, rows; } GMGrid;
static GMGrid gGrid;

static GMGrid measure(UIView *root) {
    GMGrid g = {0};
    NSMutableArray *lists = [NSMutableArray array];
    collectLists(root, lists, 0);
    UIView *best = nil; NSUInteger bestN = 0;
    for (UIView *l in lists) {
        NSUInteger n = 0;
        for (UIView *s in l.subviews) if ([NSStringFromClass(s.class) isEqualToString:@"SBIconView"] && !s.hidden) n++;
        if (n > bestN) { bestN = n; best = l; }
    }
    if (!best) return g;
    NSMutableOrderedSet *xs = [NSMutableOrderedSet orderedSet], *ys = [NSMutableOrderedSet orderedSet];
    CGFloat iw = 0;
    for (UIView *s in best.subviews) {
        if (![NSStringFromClass(s.class) isEqualToString:@"SBIconView"] || s.hidden) continue;
        UIView *img = imageViewOf(s, 0) ?: s;
        CGRect r = [img convertRect:img.bounds toView:best];
        iw = MAX(iw, MIN(r.size.width, r.size.height));
        [xs addObject:@(round(CGRectGetMidX(r)))];
        [ys addObject:@(round([best convertPoint:CGPointMake(0, CGRectGetMidY(r)) toView:root].y))];
    }
    NSArray *sx = [xs.array sortedArrayUsingSelector:@selector(compare:)], *sy = [ys.array sortedArrayUsingSelector:@selector(compare:)];
    if (!sx.count) return g;
    NSInteger cols = MAX(1, [GMGetPref(@"homeCols") integerValue]), rows = MAX(1, [GMGetPref(@"homeRows") integerValue]);
    g.iw = iw;
    g.x0 = [sx.firstObject doubleValue];
    g.px = sx.count > 1 ? ([sx.lastObject doubleValue] - g.x0) / (sx.count - 1) : (root.bounds.size.width - 2 * g.x0) / MAX(1, cols - 1);
    g.y0 = [sy.firstObject doubleValue];
    g.py = sy.count > 1 ? ([sy.lastObject doubleValue] - g.y0) / (sy.count - 1) : iw * 1.6;
    // dung so cot da quan sat de can le, so hang theo cai dat
    g.cols = sx.count > 1 ? sx.count : cols;
    g.rows = rows;
    BOOL labels = ![GMGetPref(@"hideHomeLabels") boolValue];
    CGFloat lastCenter = g.y0 + (rows - 1) * g.py;
    g.lastBottom = lastCenter + iw / 2 + (labels ? 4 + 13 * ([GMGetPref(@"scaleLabels") boolValue] ? MIN(1, pd(@"iconScale")) * pd(@"labelScale") : 1) : 0);
    UIView *dock = findView(root.window, @"SBDockView", 0);
    g.dockTop = dock ? [dock convertRect:dock.bounds toView:root].origin.y : root.bounds.size.height - 120;
    // Neu dock co icon thi lay mep tren icon dau tien cho chinh xac
    if (dock) {
        CGFloat minY = CGFLOAT_MAX;
        NSMutableArray *dl = [NSMutableArray array];
        UIView *dlist = findView(dock, @"SBDockIconListView", 0) ?: findView(dock, @"SBIconListView", 0);
        if (dlist) [dl addObject:dlist];
        for (UIView *l in dl) for (UIView *s in l.subviews) if ([NSStringFromClass(s.class) isEqualToString:@"SBIconView"]) {
            UIView *img = imageViewOf(s, 0) ?: s;
            minY = MIN(minY, [img convertRect:img.bounds toView:root].origin.y);
        }
        if (minY < CGFLOAT_MAX) g.dockTop = minY;
    }
    g.ok = iw > 10;
    return g;
}

static CGFloat leftOfCol(GMGrid g, NSInteger c)  { return g.x0 + c * g.px - g.iw / 2; }
static CGFloat rightOfCol(GMGrid g, NSInteger c) { return g.x0 + c * g.px + g.iw / 2; }

static void layoutWidgets(UIView *root) {
    BOOL on = wEnabled();
    BOOL stripOn = on && pb(@"stripEnabled") && (pb(@"stripWeather") || pb(@"stripSearch") || pb(@"stripStats"));
    BOOL azOn = on && pb(@"azEnabled");
    GMStripView *strip = gStrip;
    GMAZBar *az = gAZ;
    if (!stripOn) { [strip removeFromSuperview]; [strip.timer invalidate]; strip = nil; }
    if (!azOn) { [az removeFromSuperview]; az = nil; }
    if (!stripOn && !azOn) return;
    GMGrid g;
    extern CFTimeInterval gLastScrollExt(void);
    if (gGrid.ok && CACurrentMediaTime() - gLastScrollExt() < 0.6) g = gGrid;
    else {
        g = measure(root);
        if (g.ok) {
            // chi chap nhan so do moi khi lech ro (>1pt), tranh rung 0.5pt
            if (gGrid.ok && fabs(g.x0 - gGrid.x0) < 1 && fabs(g.y0 - gGrid.y0) < 1 && fabs(g.dockTop - gGrid.dockTop) < 1 && g.cols == gGrid.cols && g.rows == gGrid.rows) g = gGrid;
            gGrid = g;
        } else if (gGrid.ok) g = gGrid; else return;
    }

    if (stripOn) {
        if (!strip || strip.superview != root) {
            [strip removeFromSuperview];
            strip = [[GMStripView alloc] initWithFrame:CGRectZero];
            strip.root = root;
            [root addSubview:strip];
            gStrip = strip;
            loadWeatherCache();
            [strip refreshWeatherCell];
            GMStripRestartTimer();
            dispatch_async(dispatch_get_main_queue(), ^{ [gStrip tick]; });
        }
        [strip applyVisibility];
        CGFloat h = MAX(24, MIN(44, pd(@"stripHeight")));
        CGFloat cy = (g.lastBottom + g.dockTop) / 2 + pd(@"stripOffset");
        NSInteger n = g.cols;
        NSMutableArray *frames = [NSMutableArray array];
        CGFloat L = leftOfCol(g, 0), R = rightOfCol(g, n - 1);
        if (n % 3 == 0) {
            NSInteger span = n / 3;
            for (NSInteger k = 0; k < 3; k++)
                [frames addObject:[NSValue valueWithCGRect:CGRectMake(leftOfCol(g, k * span) - L, 0, rightOfCol(g, (k + 1) * span - 1) - leftOfCol(g, k * span), h)]];
        } else {
            CGFloat gap = MAX(6, g.px - g.iw), w = (R - L - 2 * gap) / 3;
            for (NSInteger k = 0; k < 3; k++) [frames addObject:[NSValue valueWithCGRect:CGRectMake(k * (w + gap), 0, w, h)]];
        }
        // Kieu o Tim kiem: 0 = tron giu cot, 1 = tron + 2 ben dai ra, 2 = chu nhat
        NSInteger style = [GMGetPref(@"stripSearchStyle") integerValue];
        strip.roundSearch = style != 2;
        if (style != 2) {
            CGRect w = [frames[0] CGRectValue], m = [frames[1] CGRectValue], st = [frames[2] CGRectValue];
            CGRect c = CGRectMake(round(CGRectGetMidX(m) - h / 2), 0, h, h);
            if (style == 1) {
                CGFloat gap = CGRectGetMinX(m) - CGRectGetMaxX(w);
                w.size.width = CGRectGetMinX(c) - gap - w.origin.x;
                CGFloat sr = CGRectGetMaxX(st);
                st.origin.x = CGRectGetMaxX(c) + gap;
                st.size.width = sr - st.origin.x;
            }
            frames = [@[[NSValue valueWithCGRect:w], [NSValue valueWithCGRect:c], [NSValue valueWithCGRect:st]] mutableCopy];
        }
        strip.frame = CGRectMake(L, round(cy - h / 2), R - L, h);
        [strip layoutCells:frames];
        [root bringSubviewToFront:strip];
    }
    if (azOn) {
        if (!az || az.superview != root) {
            [az removeFromSuperview];
            az = [[GMAZBar alloc] initWithFrame:CGRectZero];
            [root addSubview:az];
            gAZ = az;
            [az refreshPresence];
        }
        [az applyMode];
        CGFloat top = g.y0 - g.iw / 2, bottom = g.lastBottom;
        CGFloat W = 16;
        CGFloat x = root.bounds.size.width - W - MAX(2, root.safeAreaInsets.right);
        CGFloat maxH = MIN(bottom - top, 27 * 15);
        az.frame = CGRectMake(x, top + (bottom - top - maxH) / 2, W, maxH);
        [root bringSubviewToFront:az];
    }
}

// ================= Hen gio (chi chay khi man hinh sang) =================
static void GMStripRestartTimer(void) {
    GMStripView *s = gStrip;
    [s.timer invalidate];
    s.timer = nil;
    if (!s || gScreenOff) return;
    double every = pb(@"stripStats") ? MAX(1, MIN(10, pd(@"statsInterval"))) : 60;
    __weak GMStripView *ws = s;
    s.timer = [NSTimer scheduledTimerWithTimeInterval:every repeats:YES block:^(NSTimer *t) { [ws tick]; }];
    s.timer.tolerance = every * 0.3;
}

void GMWidgetsLayout(UIView *root) {
    if (!root.window) return;
    static BOOL busy;
    if (busy) return;
    busy = YES;
    layoutWidgets(root);
    busy = NO;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        int tok;
        notify_register_dispatch("com.apple.springboard.hasBlankedScreen", &tok, dispatch_get_main_queue(), ^(int t) {
            uint64_t st = 0;
            notify_get_state(t, &st);
            gScreenOff = st != 0;
            if (gScreenOff) [gOverlay dismiss];
            GMStripRestartTimer();
            if (!gScreenOff) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [gStrip tick]; });
        });
    });
}

void GMWidgetsPrefsChanged(UIView *root) {
    GMStripView *s = gStrip;
    if (s) {
        // doi khu vuc => tai lai thoi tiet
        static NSString *lastPlace;
        NSString *n; double la, lo; weatherPlace(&n, &la, &lo);
        NSString *key = [NSString stringWithFormat:@"%.3f,%.3f", la, lo];
        if (lastPlace && ![lastPlace isEqualToString:key]) { gWeather = nil; gWeatherAt = 0; [[NSFileManager defaultManager] removeItemAtPath:kWeatherCache error:nil]; [s refreshWeatherCell]; }
        lastPlace = key;
    }
    if (root) GMWidgetsLayout(root);
    GMStripRestartTimer();
    [gAZ refreshPresence];
}

// Mo dan khi vuot sang Today / Thu vien ung dung.
// Cong phan hien cua tat ca trang icon: giua 2 trang icon van = 1 => dung yen.
static CFTimeInterval gLastScroll;
void GMWidgetsScrolled(UIScrollView *sv) {
    if (!gStrip && !gAZ) return;
    gLastScroll = CACurrentMediaTime();
    CGFloat W = sv.bounds.size.width;
    if (W <= 0) return;
    CGFloat cover = 0;
    BOOL any = NO;
    for (UIView *v in sv.subviews) {
        if (![NSStringFromClass(v.class) isEqualToString:@"SBIconListView"]) continue;
        any = YES;
        // dung center + bounds (khong bi anh huong boi hieu ung chuyen trang)
        CGFloat l = v.center.x - v.bounds.size.width / 2, r = l + v.bounds.size.width;
        CGFloat a = MAX(l, sv.bounds.origin.x), b = MIN(r, sv.bounds.origin.x + W);
        if (b > a) cover += (b - a) / W;
    }
    if (!any) return;
    CGFloat alpha = MAX(0, MIN(1, (cover - 0.3) / 0.6));
    alpha = round(alpha * 20) / 20;
    if (gStrip.alpha != alpha) gStrip.alpha = alpha;
    if (gAZ.alpha != alpha) gAZ.alpha = alpha;
}
CFTimeInterval gLastScrollExt(void) { return gLastScroll; }
