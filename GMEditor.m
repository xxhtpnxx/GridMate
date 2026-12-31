// GridMate - bang chinh truc tiep tren man hinh chinh (giong Atria)
#import <UIKit/UIKit.h>
#import "GMShared.h"

typedef NS_ENUM(NSInteger, GMRowType) { GMSlider, GMIntSlider, GMSwitch, GMButton, GMChoice };

static NSArray<NSString *> *sectionTitles(void) { return @[@"Màn hình", @"Dock", @"Icon", @"Khác"]; }

// type, key, tieu de, min, max
static NSArray<NSArray *> *sectionRows(NSInteger s) {
    switch (s) {
        case 0: return @[
            @[@(GMIntSlider), @"homeRows",      @"Số hàng",               @3,   @10],
            @[@(GMIntSlider), @"homeCols",      @"Số cột",                @3,   @8],
            @[@(GMSlider),    @"homeVSpace",    @"Khoảng cách hàng",      @-40, @60],
            @[@(GMSlider),    @"homeHSpace",    @"Khoảng cách cột",       @-30, @40],
            @[@(GMSlider),    @"homeTopOffset", @"Dời lưới lên / xuống",  @-80, @80],
            @[@(GMSwitch),    @"hideHomeLabels",@"Ẩn tên icon"],
            @[@(GMSwitch),    @"hideSearch",    @"Ẩn ô Tìm kiếm"],
            @[@(GMSwitch),    @"hidePageDots",  @"Ẩn chấm chuyển trang"] ];
        case 1: return @[
            @[@(GMIntSlider), @"dockRows",      @"Số hàng",               @1,   @4],
            @[@(GMIntSlider), @"dockCols",      @"Số cột",                @3,   @7],
            @[@(GMSlider),    @"dockVSpace",    @"Khoảng cách hàng",      @-30, @40],
            @[@(GMSlider),    @"dockHSpace",    @"Khoảng cách cột",       @-30, @40],
            @[@(GMSlider),    @"dockRowHeight", @"Chiều cao mỗi hàng",    @50,  @130],
            @[@(GMSwitch),    @"hideDockBg",    @"Ẩn nền Dock"],
            @[@(GMSwitch),    @"showDockLabels",@"Hiện tên icon Dock"] ];
        case 2: return @[
            @[@(GMSlider),    @"iconScale",     @"Kích thước icon",       @0.5, @1.3],
            @[@(GMSwitch),    @"scaleLabels",   @"Tên + thông báo nhỏ theo icon"],
            @[@(GMSlider),    @"labelScale",    @"Cỡ tên app",            @0.4, @1.3],
            @[@(GMSlider),    @"badgeScale",    @"Cỡ số thông báo",       @0.4, @1.3],
            @[@(GMSwitch),    @"badgeCap",      @"Số thông báo tối đa 99+"] ];
        default: return @[
            @[@(GMSwitch),    @"enabled",       @"Bật GridMate"],
            @[@(GMSwitch),    @"gestureLock",   @"Chạm 2 lần chỗ trống: khoá máy"],
            @[@(GMSwitch),    @"gestureNotif",  @"Vuốt xuống: mở thông báo"],
            @[@(GMSwitch),    @"gestureSearch2",@"Vuốt 2 ngón xuống: Tìm kiếm"],
            @[@(GMChoice),    @"pageEffect",    @"Hiệu ứng chuyển trang", @[@"Tắt", @"Khối", @"Mờ", @"Bay", @"Lật"]],
            @[@(GMSwitch),    @"stripEnabled",  @"Khung trên Dock"],
            @[@(GMSlider),    @"stripOffset",   @"Dời khung lên / xuống", @-40, @40],
            @[@(GMSlider),    @"stripRadius",   @"Bo góc khung",          @0,   @22],
            @[@(GMSwitch),    @"azEnabled",     @"Thanh chữ cái A–Z"],
            @[@(GMChoice),    @"azMode",        @"Chữ cái", @[@"Luôn hiện", @"Khi chạm"]],
            @[@(GMSwitch),    @"lockEnabled",   @"Khoá app bằng Face ID"],
            @[@(GMSwitch),    @"swipeUpEnabled",@"Vuốt lên icon: mở app phụ"],
            @[@(GMSwitch),    @"tapRipple",     @"Gợn sóng khi chạm icon"],
            @[@(GMSwitch),    @"tapHaptic",     @"Rung nhẹ khi chạm icon"],
            @[@(GMSwitch),    @"closeAllButton",@"Nút X đóng tất cả (đa nhiệm)"],
            @[@(GMSwitch),    @"closeAllKeepMusic", @"Giữ app đang phát nhạc"],
            @[@(GMSlider),    @"closeAllSize",  @"Cỡ nút X",              @28,  @60],
            @[@(GMSwitch),    @"animSpeedOn",   @"Tăng tốc mở / đóng app"],
            @[@(GMSlider),    @"animSpeed",     @"Tốc độ (x lần)",        @1.0, @3.0],
            @[@(GMSwitch),    @"noHomeZoom",    @"Tắt màn hình chính thu nhỏ"],
            @[@(GMSwitch),    @"lockLayout",    @"Khoá bố cục khi respring"],
            @[@(GMButton),    @"save",          @"Lưu cấu hình hiện tại"],
            @[@(GMButton),    @"restore",       @"Khôi phục cấu hình đã lưu"],
            @[@(GMButton),    @"respring",      @"Respring"] ];
    }
}

static NSString *fmtValue(GMRowType t, double v) {
    if (t == GMIntSlider) return [NSString stringWithFormat:@"%ld", (long)lround(v)];
    if (fabs(v) < 3) return [NSString stringWithFormat:@"%.2f", v];
    return [NSString stringWithFormat:@"%.0f", v];
}

@interface GMEditorPanel : UIView
@property (nonatomic, strong) UISegmentedControl *tabs;
@property (nonatomic, strong) UIScrollView *scroll;
@property (nonatomic, strong) UIStackView *stack;
@property (nonatomic, strong) NSMutableDictionary<NSValue *, NSArray *> *rowInfo;
@end

static GMEditorPanel *gPanel;
static NSInteger gLastTab;

@implementation GMEditorPanel

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        _rowInfo = [NSMutableDictionary dictionary];
        self.layer.cornerRadius = 22;
        self.layer.cornerCurve = kCACornerCurveContinuous;
        self.clipsToBounds = YES;

        UIVisualEffectView *blur = [[UIVisualEffectView alloc] initWithEffect:
            [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterialDark]];
        blur.frame = self.bounds;
        blur.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [self addSubview:blur];

        // Thanh tieu de (keo de di chuyen bang)
        UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, frame.size.width, 48)];
        header.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        [self addSubview:header];

        UIView *grip = [[UIView alloc] initWithFrame:CGRectMake((frame.size.width - 40) / 2, 6, 40, 5)];
        grip.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
        grip.backgroundColor = [UIColor colorWithWhite:1 alpha:0.35];
        grip.layer.cornerRadius = 2.5;
        [header addSubview:grip];

        UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(16, 14, 200, 28)];
        title.text = @"GridMate";
        title.font = [UIFont systemFontOfSize:20 weight:UIFontWeightBold];
        title.textColor = UIColor.whiteColor;
        [header addSubview:title];

        UIButton *done = [UIButton buttonWithType:UIButtonTypeSystem];
        done.frame = CGRectMake(frame.size.width - 86, 12, 74, 32);
        done.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
        [done setTitle:@"Xong" forState:UIControlStateNormal];
        done.titleLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
        [done addTarget:self action:@selector(close) forControlEvents:UIControlEventTouchUpInside];
        [header addSubview:done];

        [header addGestureRecognizer:[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(drag:)]];

        _tabs = [[UISegmentedControl alloc] initWithItems:sectionTitles()];
        _tabs.frame = CGRectMake(12, 50, frame.size.width - 24, 32);
        _tabs.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        _tabs.selectedSegmentIndex = gLastTab;
        [_tabs addTarget:self action:@selector(tabChanged) forControlEvents:UIControlEventValueChanged];
        [self addSubview:_tabs];

        _scroll = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 90, frame.size.width, frame.size.height - 90)];
        _scroll.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _scroll.alwaysBounceVertical = YES;
        [self addSubview:_scroll];

        _stack = [[UIStackView alloc] init];
        _stack.axis = UILayoutConstraintAxisVertical;
        _stack.spacing = 12;
        _stack.translatesAutoresizingMaskIntoConstraints = NO;
        [_scroll addSubview:_stack];
        [NSLayoutConstraint activateConstraints:@[
            [_stack.leadingAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.leadingAnchor constant:16],
            [_stack.trailingAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.trailingAnchor constant:-16],
            [_stack.topAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.topAnchor constant:4],
            [_stack.bottomAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.bottomAnchor constant:-16],
            [_stack.widthAnchor constraintEqualToAnchor:_scroll.frameLayoutGuide.widthAnchor constant:-32],
        ]];
        [self buildRows];
    }
    return self;
}

- (UILabel *)label:(NSString *)text size:(CGFloat)size {
    UILabel *l = [UILabel new];
    l.text = text;
    l.font = [UIFont systemFontOfSize:size weight:UIFontWeightMedium];
    l.textColor = UIColor.whiteColor;
    return l;
}

- (void)buildRows {
    for (UIView *v in _stack.arrangedSubviews) { [_stack removeArrangedSubview:v]; [v removeFromSuperview]; }
    [_rowInfo removeAllObjects];

    for (NSArray *row in sectionRows(_tabs.selectedSegmentIndex)) {
        GMRowType type = [row[0] integerValue];
        NSString *key = row[1], *title = row[2];

        if (type == GMSlider || type == GMIntSlider) {
            double val = [GMGetPref(key) doubleValue];
            UILabel *name = [self label:title size:15];
            UILabel *value = [self label:fmtValue(type, val) size:15];
            value.textColor = [UIColor colorWithWhite:1 alpha:0.7];
            value.textAlignment = NSTextAlignmentRight;
            [value setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
            UIStackView *top = [[UIStackView alloc] initWithArrangedSubviews:@[name, value]];

            UISlider *s = [UISlider new];
            s.minimumValue = [row[3] floatValue];
            s.maximumValue = [row[4] floatValue];
            s.value = val;
            [s addTarget:self action:@selector(sliderMoved:) forControlEvents:UIControlEventValueChanged];
            [s addTarget:self action:@selector(sliderReleased:) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
            _rowInfo[[NSValue valueWithNonretainedObject:s]] = @[@(type), key, value];

            UIStackView *box = [[UIStackView alloc] initWithArrangedSubviews:@[top, s]];
            box.axis = UILayoutConstraintAxisVertical;
            box.spacing = 4;
            [_stack addArrangedSubview:box];
        } else if (type == GMChoice) {
            UILabel *name = [self label:title size:15];
            UISegmentedControl *seg = [[UISegmentedControl alloc] initWithItems:row[3]];
            seg.selectedSegmentIndex = [GMGetPref(key) integerValue];
            [seg addTarget:self action:@selector(choiceChanged:) forControlEvents:UIControlEventValueChanged];
            _rowInfo[[NSValue valueWithNonretainedObject:seg]] = @[@(type), key];
            UIStackView *box = [[UIStackView alloc] initWithArrangedSubviews:@[name, seg]];
            box.axis = UILayoutConstraintAxisVertical;
            box.spacing = 6;
            [_stack addArrangedSubview:box];
        } else if (type == GMSwitch) {
            UILabel *name = [self label:title size:15];
            UISwitch *sw = [UISwitch new];
            sw.on = [GMGetPref(key) boolValue];
            [sw addTarget:self action:@selector(switched:) forControlEvents:UIControlEventValueChanged];
            _rowInfo[[NSValue valueWithNonretainedObject:sw]] = @[@(type), key];
            UIStackView *h = [[UIStackView alloc] initWithArrangedSubviews:@[name, sw]];
            h.alignment = UIStackViewAlignmentCenter;
            [_stack addArrangedSubview:h];
        } else {
            UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
            [b setTitle:title forState:UIControlStateNormal];
            b.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
            [b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
            b.backgroundColor = [key isEqualToString:@"respring"] ? [UIColor colorWithRed:0.85 green:0.25 blue:0.25 alpha:0.9]
                                                                  : [UIColor colorWithWhite:1 alpha:0.15];
            b.layer.cornerRadius = 12;
            [b.heightAnchor constraintEqualToConstant:44].active = YES;
            [b addTarget:self action:@selector(buttonTapped:) forControlEvents:UIControlEventTouchUpInside];
            _rowInfo[[NSValue valueWithNonretainedObject:b]] = @[@(type), key];
            [_stack addArrangedSubview:b];
        }
    }
    [_scroll setContentOffset:CGPointZero animated:NO];
}

- (void)tabChanged {
    gLastTab = _tabs.selectedSegmentIndex;
    [self buildRows];
}

- (void)sliderMoved:(UISlider *)s {
    NSArray *info = _rowInfo[[NSValue valueWithNonretainedObject:s]];
    GMRowType type = [info[0] integerValue];
    if (type == GMIntSlider) s.value = lround(s.value);
    ((UILabel *)info[2]).text = fmtValue(type, s.value);
    // So thuc: ap dung ngay khi keo. So hang/cot: ap dung khi tha tay.
    if (type == GMSlider) GMSetPref(info[1], @(round(s.value * 100) / 100.0));
}

- (void)sliderReleased:(UISlider *)s {
    NSArray *info = _rowInfo[[NSValue valueWithNonretainedObject:s]];
    GMRowType type = [info[0] integerValue];
    id v = type == GMIntSlider ? @((NSInteger)lround(s.value)) : @(round(s.value * 100) / 100.0);
    if (![GMGetPref(info[1]) isEqual:v]) GMSetPref(info[1], v);
}

- (void)choiceChanged:(UISegmentedControl *)seg {
    NSArray *info = _rowInfo[[NSValue valueWithNonretainedObject:seg]];
    GMSetPref(info[1], @(seg.selectedSegmentIndex));
}

- (void)switched:(UISwitch *)sw {
    NSArray *info = _rowInfo[[NSValue valueWithNonretainedObject:sw]];
    GMSetPref(info[1], @(sw.on));
}

- (void)toast:(NSString *)text {
    UILabel *t = [self label:text size:15];
    t.textAlignment = NSTextAlignmentCenter;
    t.backgroundColor = [UIColor colorWithWhite:0 alpha:0.75];
    t.layer.cornerRadius = 14;
    t.clipsToBounds = YES;
    t.frame = CGRectMake((self.bounds.size.width - 160) / 2, self.bounds.size.height - 60, 160, 36);
    [self addSubview:t];
    [UIView animateWithDuration:0.3 delay:1.2 options:0 animations:^{ t.alpha = 0; } completion:^(BOOL f) { [t removeFromSuperview]; }];
}

- (void)buttonTapped:(UIButton *)b {
    NSString *key = _rowInfo[[NSValue valueWithNonretainedObject:b]][1];
    if ([key isEqualToString:@"save"]) { GMSaveLayout(); [self toast:@"Đã lưu"]; }
    else if ([key isEqualToString:@"restore"]) GMRestoreAndRespring();
    else if ([key isEqualToString:@"respring"]) GMRespring();
}

- (void)drag:(UIPanGestureRecognizer *)g {
    CGPoint d = [g translationInView:self.superview];
    CGRect f = self.frame;
    CGFloat maxY = self.superview.bounds.size.height - 80;
    f.origin.y = MAX(40, MIN(f.origin.y + d.y, maxY));
    self.frame = f;
    [g setTranslation:CGPointZero inView:self.superview];
}

- (void)close {
    [UIView animateWithDuration:0.25 animations:^{
        self.alpha = 0;
        self.transform = CGAffineTransformMakeScale(0.92, 0.92);
    } completion:^(BOOL f) {
        [self removeFromSuperview];
        if (gPanel == self) gPanel = nil;
    }];
}

@end

void GMEditorShow(UIView *host) {
    UIView *container = host.window ?: host;
    if (!container) return;
    if (gPanel && gPanel.superview) { [gPanel.superview bringSubviewToFront:gPanel]; return; }
    CGRect b = container.bounds;
    CGFloat h = MIN(b.size.height * 0.46, 440);
    GMEditorPanel *p = [[GMEditorPanel alloc] initWithFrame:CGRectMake(10, b.size.height - h - 30, b.size.width - 20, h)];
    p.alpha = 0;
    p.transform = CGAffineTransformMakeScale(0.92, 0.92);
    [container addSubview:p];
    gPanel = p;
    [UIView animateWithDuration:0.3 delay:0 usingSpringWithDamping:0.85 initialSpringVelocity:0.5 options:0 animations:^{
        p.alpha = 1;
        p.transform = CGAffineTransformIdentity;
    } completion:nil];
}

void GMEditorToggle(UIView *host) {
    if (gPanel && gPanel.superview) [gPanel close];
    else GMEditorShow(host);
}
