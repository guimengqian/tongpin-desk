#import "CoWorkDesk.h"

namespace {
NSString *const progressKey = @"BeagleDesk.CoWorkV1";
double now() { return NSProcessInfo.processInfo.systemUptime; }
NSString *dayKey() {
    NSDateComponents *c = [NSCalendar.currentCalendar components:NSCalendarUnitYear|NSCalendarUnitMonth|NSCalendarUnitDay fromDate:NSDate.date];
    return [NSString stringWithFormat:@"%04ld-%02ld-%02ld", (long)c.year, (long)c.month, (long)c.day];
}
NSInteger count(id value) {
    if (![value isKindOfClass:NSNumber.class] || !std::isfinite([value doubleValue])) return 0;
    return (NSInteger)std::clamp([value doubleValue], 0., 1000000.);
}
NSTextField *label(CGFloat size, NSFontWeight weight, NSColor *color) {
    NSTextField *f = [NSTextField labelWithString:@""];
    f.font = [NSFont systemFontOfSize:size weight:weight]; f.textColor = color;
    f.lineBreakMode = NSLineBreakByTruncatingTail;
    return f;
}
}

@interface BDCoWorkWindow : NSPanel @end
@implementation BDCoWorkWindow
- (BOOL)canBecomeKeyWindow { return NO; }
- (BOOL)canBecomeMainWindow { return NO; }
@end

@implementation BDCoWorkDesk {
    NSUserDefaults *_defaults;
    CoWork _clock;
    NSInteger _totalRounds, _totalMinutes, _todayRounds;
    NSString *_day;
    BDCoWorkWindow *_window;
    NSTextField *_heading, *_time, *_line, *_stats, *_rank, *_footnote;
    NSProgressIndicator *_progress;
    NSSegmentedControl *_duration;
    NSButton *_main, *_stop, *_coffeeButton;
    double _lastRefresh;
}
- (instancetype)initWithDefaults:(NSUserDefaults *)defaults {
    if ((self = [super init])) {
        _defaults = defaults;
        NSDictionary *saved = [defaults dictionaryForKey:progressKey];
        _totalRounds = count(saved[@"rounds"]); _totalMinutes = count(saved[@"minutes"]);
        _todayRounds = std::min(count(saved[@"todayRounds"]), _totalRounds);
        _day = [saved[@"day"] isKindOfClass:NSString.class] ? saved[@"day"] : @"";
        [self updateDay];
    }
    return self;
}
- (void)save {
    [_defaults setObject:@{@"rounds":@(_totalRounds), @"minutes":@(_totalMinutes),
                          @"todayRounds":@(_todayRounds), @"day":_day} forKey:progressKey];
}
- (void)updateDay {
    NSString *day = dayKey();
    if (![_day isEqual:day]) { _day = day; _todayRounds = 0; [self save]; }
}
- (BOOL)active { return _clock.active(); }
- (BOOL)paused { return _clock.paused; }
- (BOOL)resting { return _clock.phase == CoWorkPhase::Rest; }
- (double)restAge { return self.resting ? CoWork::restSeconds-_clock.remaining : 0; }
- (NSInteger)totalRounds { return _totalRounds; }
- (NSInteger)totalMinutes { return _totalMinutes; }
- (NSInteger)todayRounds { [self updateDay]; return _todayRounds; }
- (NSString *)menuTitle {
    if (!_clock.active()) return @"专注搭档 · 一起开工…";
    int seconds = (int)ceil(_clock.remaining);
    return [NSString stringWithFormat:@"专注搭档 · %@ %02d:%02d…",
            _clock.paused ? @"已暂停" : self.resting ? @"休息" : @"开工", seconds/60, seconds%60];
}
- (BOOL)startMinutes:(int)minutes at:(double)time {
    if (!_clock.start(minutes, time)) return NO;
    if (self.willStart) self.willStart();
    if (_duration) _duration.selectedSegment = minutes == 15 ? 0 : minutes == 45 ? 2 : 1;
    if (self.changed) self.changed();
    if (self.notice) self.notice(@"这轮一起干。你开工，我陪着。");
    [self refresh]; return YES;
}
- (void)tick:(double)time {
    CoWorkEvent event = _clock.tick(time);
    if (event == CoWorkEvent::Completed) {
        [self updateDay];
        _totalRounds = std::min(1000000L, _totalRounds + 1);
        _todayRounds = std::min(1000000L, _todayRounds + 1);
        _totalMinutes = std::min(1000000L, _totalMinutes + _clock.minutes);
        [self save];
        if (self.notice) self.notice(_todayRounds == 3 ? @"今日三轮达成！默契 +1，休息五分钟。" : @"这轮拿下！默契 +1，休息五分钟。");
    } else if (event == CoWorkEvent::Rested) {
        if (self.notice) self.notice(@"歇好了。下一轮，等你点头。");
    } else if (event == CoWorkEvent::Interrupted) {
        if (self.notice) self.notice(@"刚才离开了一会，计时已暂停。");
    }
    if (event != CoWorkEvent::None && self.changed) self.changed();
    if (event != CoWorkEvent::None || time - _lastRefresh >= 1) {
        _lastRefresh = time;
        if (_window.visible) [self refresh];
    }
}
- (void)pause { _clock.pause(); [self refresh]; if (self.changed) self.changed(); }
- (BOOL)resumeAt:(double)time {
    BOOL resumed = _clock.resume(time);
    if (resumed && self.willStart) self.willStart();
    [self refresh]; if (resumed && self.changed) self.changed(); return resumed;
}
- (void)stop { _clock.stop(); [self refresh]; if (self.changed) self.changed(); }
- (void)hide { [self pause]; [_window orderOut:nil]; }
- (void)mainAction:(id)sender {
    if (_clock.active()) {
        if (_clock.paused) [self resumeAt:now()]; else [self pause];
    } else {
        constexpr int minutes[] = {15,25,45};
        NSInteger selected = std::clamp(_duration.selectedSegment, 0L, 2L);
        [self startMinutes:minutes[selected] at:now()];
    }
}
- (void)stopAction:(id)sender { [self stop]; }
- (void)coffeeAction:(id)sender { if (_coffeeButton.enabled && self.coffee) self.coffee(); }
- (NSButton *)button:(NSString *)title action:(SEL)action {
    NSButton *button = [NSButton buttonWithTitle:title target:self action:action];
    button.bezelStyle = NSBezelStyleRounded; button.focusRingType = NSFocusRingTypeNone;
    return button;
}
- (void)makeWindow {
    _window = [[BDCoWorkWindow alloc] initWithContentRect:NSMakeRect(0,0,312,300)
        styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskNonactivatingPanel
        backing:NSBackingStoreBuffered defer:NO];
    _window.title = @"专注搭档"; _window.releasedWhenClosed = NO;
    _window.hidesOnDeactivate = NO; _window.level = NSFloatingWindowLevel+2;
    _window.collectionBehavior = NSWindowCollectionBehaviorMoveToActiveSpace|NSWindowCollectionBehaviorFullScreenAuxiliary;
    _heading = label(17,NSFontWeightSemibold,NSColor.labelColor);
    _time = label(34,NSFontWeightMedium,NSColor.labelColor);
    _time.font = [NSFont monospacedDigitSystemFontOfSize:34 weight:NSFontWeightMedium];
    _line = label(12,NSFontWeightRegular,NSColor.secondaryLabelColor);
    _line.lineBreakMode = NSLineBreakByWordWrapping; _line.maximumNumberOfLines = 2;
    _stats = label(12,NSFontWeightMedium,NSColor.labelColor);
    _rank = label(12,NSFontWeightRegular,NSColor.secondaryLabelColor);
    _footnote = label(10,NSFontWeightRegular,NSColor.secondaryLabelColor);
    _footnote.lineBreakMode = NSLineBreakByWordWrapping; _footnote.maximumNumberOfLines = 2;
    _footnote.stringValue = @"关闭卡片继续计时；收起桌宠或锁屏会暂停。\n完成记录保存在本机。";
    _progress = [[NSProgressIndicator alloc] init]; _progress.indeterminate = NO;
    _progress.minValue = 0; _progress.maxValue = 1; _progress.style = NSProgressIndicatorStyleBar;
    _duration = [NSSegmentedControl segmentedControlWithLabels:@[@"15 分钟",@"25 分钟",@"45 分钟"]
        trackingMode:NSSegmentSwitchTrackingSelectOne target:nil action:nil];
    _duration.selectedSegment = 1; _duration.focusRingType = NSFocusRingTypeNone;
    _main = [self button:@"一起开工" action:@selector(mainAction:)];
    _stop = [self button:@"结束这轮" action:@selector(stopAction:)];
    _coffeeButton = [self button:@"奖励咖啡" action:@selector(coffeeAction:)];
    NSStackView *buttons = [NSStackView stackViewWithViews:@[_main,_stop,_coffeeButton]];
    buttons.orientation = NSUserInterfaceLayoutOrientationHorizontal; buttons.spacing = 6;
    buttons.distribution = NSStackViewDistributionFillEqually;
    NSStackView *stack = [NSStackView stackViewWithViews:@[_heading,_time,_line,_progress,_duration,_stats,_rank,buttons,_footnote]];
    stack.orientation = NSUserInterfaceLayoutOrientationVertical;
    stack.alignment = NSLayoutAttributeLeading; stack.spacing = 8;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [_window.contentView addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:_window.contentView.leadingAnchor constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:_window.contentView.trailingAnchor constant:-16],
        [stack.topAnchor constraintEqualToAnchor:_window.contentView.topAnchor constant:15],
        [stack.bottomAnchor constraintEqualToAnchor:_window.contentView.bottomAnchor constant:-15],
        [_progress.widthAnchor constraintEqualToAnchor:stack.widthAnchor],
        [_duration.widthAnchor constraintEqualToAnchor:stack.widthAnchor],
        [buttons.widthAnchor constraintEqualToAnchor:stack.widthAnchor],
        [_line.widthAnchor constraintEqualToAnchor:stack.widthAnchor],
        [_stats.widthAnchor constraintEqualToAnchor:stack.widthAnchor],
        [_rank.widthAnchor constraintEqualToAnchor:stack.widthAnchor],
        [_footnote.widthAnchor constraintEqualToAnchor:stack.widthAnchor]
    ]];
}
- (void)refresh {
    if (!_window) return;
    [self updateDay];
    BOOL active = _clock.active(), rest = self.resting;
    _heading.stringValue = _clock.paused ? @"先歇会，等你回来" : rest ? @"这轮拿下，一起歇会" :
        _clock.phase == CoWorkPhase::Ready ? @"下一轮，等你点头" : active ? @"你干活，我陪你干" : @"搭子就位，随时开工";
    int seconds = active ? (int)ceil(_clock.remaining) : 0;
    _time.stringValue = active ? [NSString stringWithFormat:@"%02d:%02d",seconds/60,seconds%60] : @"准备好了";
    _time.font = active ? [NSFont monospacedDigitSystemFontOfSize:34 weight:NSFontWeightMedium] : [NSFont systemFontOfSize:27 weight:NSFontWeightMedium];
    _line.stringValue = _clock.paused ? @"暂停期间不计时，点继续再一起上工。" : rest ? @"伸个懒腰，给搭子递杯咖啡。" :
        active ? @"敲字、阅读、思考，都算这轮的陪伴。" : @"完成一轮默契 +1；结束未完成的一轮不加分。";
    _progress.doubleValue = _clock.progress(); _duration.enabled = !active;
    _main.title = active ? (_clock.paused ? @"继续" : @"暂停") : @"一起开工";
    _stop.enabled = active || _clock.phase == CoWorkPhase::Ready;
    _coffeeButton.enabled = rest || _clock.phase == CoWorkPhase::Ready;
    _stats.stringValue = [NSString stringWithFormat:@"今日 %ld/3 轮%@ · 默契 %ld", (long)_todayRounds,
        _todayRounds>=3 ? @" ✓" : @"", (long)_totalRounds];
    NSArray *names = @[@"新搭子",@"摸鱼同盟",@"靠谱搭子",@"同频老友",@"王牌搭档"];
    NSInteger level = _totalRounds>=50 ? 4 : _totalRounds>=25 ? 3 : _totalRounds>=10 ? 2 : _totalRounds>=3 ? 1 : 0;
    constexpr NSInteger targets[] = {3,10,25,50};
    _rank.stringValue = level < 4 ? [NSString stringWithFormat:@"%@ · 再 %ld 轮升级", names[level], (long)(targets[level]-_totalRounds)] : @"王牌搭档 · 默契还在继续涨";
    _rank.toolTip = [NSString stringWithFormat:@"累计陪伴 %ld 分钟，完成 %ld 轮。", (long)_totalMinutes, (long)_totalRounds];
}
- (void)followDesk:(NSRect)desk screen:(NSScreen *)screen {
    if (!_window || !screen) return;
    NSRect frame = _window.frame, visible = screen.visibleFrame;
    frame.origin = NSMakePoint(NSMidX(desk)-NSWidth(frame)/2,NSMaxY(desk)+42);
    if (NSMaxY(frame)>NSMaxY(visible)) frame.origin.y = NSMinY(desk)-NSHeight(frame)-8;
    frame.origin.x = std::clamp(frame.origin.x,NSMinX(visible),std::max(NSMinX(visible),NSMaxX(visible)-NSWidth(frame)));
    frame.origin.y = std::clamp(frame.origin.y,NSMinY(visible),std::max(NSMinY(visible),NSMaxY(visible)-NSHeight(frame)));
    if (!NSEqualRects(frame,_window.frame)) [_window setFrame:frame display:NO];
}
- (void)openNear:(NSRect)desk screen:(NSScreen *)screen {
    if (!screen) return;
    if (!_window) [self makeWindow];
    [self refresh];
    [self followDesk:desk screen:screen]; [self show:_window];
}
- (void)show:(NSWindow *)window { [window orderFrontRegardless]; }
@end
