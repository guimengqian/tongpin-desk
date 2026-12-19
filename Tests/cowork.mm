#import "CoWorkDesk.h"
#include <cassert>
#include <limits>

static NSString *const key = @"BeagleDesk.CoWorkV1";
static void coreChecks() {
    for (int duration : {15,25,45}) {
        CoWork clock;
        assert(!clock.start(20,0) && !clock.start(duration,NAN));
        assert(clock.start(duration,0) && !clock.start(duration,0));
        assert(clock.progress()==0);
        for (int second=1; second<=duration*60; ++second) {
            auto event=clock.tick(second);
            assert(event==(second==duration*60?CoWorkEvent::Completed:CoWorkEvent::None));
        }
        assert(clock.phase==CoWorkPhase::Rest && clock.remaining==300 && clock.progress()==0);
        for (int second=1; second<=300; ++second)
            assert(clock.tick(duration*60+second)==(second==300?CoWorkEvent::Rested:CoWorkEvent::None));
        assert(clock.phase==CoWorkPhase::Ready && !clock.active() && clock.progress()==1);
        assert(clock.tick(1e6)==CoWorkEvent::None && clock.start(duration,1e6));
        clock.stop();assert(!clock.active() && clock.progress()==0);
    }
    CoWork clock;assert(clock.start(15,10));clock.tick(12);
    clock.pause();double remaining=clock.remaining;
    assert(clock.tick(1000)==CoWorkEvent::None && clock.remaining==remaining);
    assert(!clock.resume(NAN) && clock.paused && clock.resume(1000));
    clock.tick(1002);assert(clock.remaining==remaining-2);
    assert(clock.tick(1008)==CoWorkEvent::Interrupted && clock.paused);
    remaining=clock.remaining;clock.tick(9000);assert(clock.remaining==remaining);
    assert(clock.resume(9000));assert(clock.tick(8999)==CoWorkEvent::Interrupted);
    assert(clock.resume(9000));assert(clock.tick(NAN)==CoWorkEvent::Interrupted);
    assert(clock.resume(9000));assert(clock.tick(INFINITY)==CoWorkEvent::Interrupted);
    assert(clock.resume(9000));assert(clock.tick(9005)==CoWorkEvent::None);
    clock.stop();assert(!clock.resume(9006));
    assert(clock.start(15,0));clock.tick(5);assert(clock.remaining==895);
    puts("Co-work clock checks passed: 15/25/45-minute rounds, manual next round, pause/resume and missed-time protection.");
}

static NSUserDefaults *fixture(NSString **suite) {
    *suite=[@"BDCoWorkTests." stringByAppendingString:NSUUID.UUID.UUIDString];
    return [[NSUserDefaults alloc] initWithSuiteName:*suite];
}
static void runRound(BDCoWorkDesk *desk, int duration, double start) {
    assert([desk startMinutes:duration at:start]);
    for (int s=1; s<=duration*60; ++s) [desk tick:start+s];
    assert(desk.active && desk.resting && !desk.paused);
}
static void storageChecks() {
    NSString *suite;NSUserDefaults *defaults=fixture(&suite);
    BDCoWorkDesk *desk=[[BDCoWorkDesk alloc] initWithDefaults:defaults];
    __block NSInteger completed=0,changes=0;
    desk.notice=^(NSString *message){if([message containsString:@"默契 +1"])++completed;};
    desk.changed=^{++changes;};
    assert([desk startMinutes:15 at:0]);[desk tick:1];[desk stop];
    assert(desk.totalRounds==0 && desk.totalMinutes==0);
    for(int round=0;round<3;++round) {
        runRound(desk,round==1?25:15,round*10000);
        assert(desk.totalRounds==round+1 && desk.todayRounds==round+1);
        [desk tick:round*10000+(round==1?1500:900)]; // duplicate observation
        assert(desk.totalRounds==round+1);
        [desk stop];
    }
    assert(completed==3 && desk.totalMinutes==55 && changes>=8);
    BDCoWorkDesk *restored=[[BDCoWorkDesk alloc] initWithDefaults:defaults];
    assert(!restored.active && restored.totalRounds==3 && restored.totalMinutes==55 && restored.todayRounds==3);
    runRound(desk,45,50000);[desk hide];assert(desk.paused);
    restored=[[BDCoWorkDesk alloc] initWithDefaults:defaults];assert(!restored.active && restored.totalRounds==4);
    NSMutableDictionary *saved=[[defaults dictionaryForKey:key] mutableCopy];saved[@"day"]=@"2000-01-01";
    [defaults setObject:saved forKey:key];restored=[[BDCoWorkDesk alloc] initWithDefaults:defaults];
    assert(restored.totalRounds==4 && restored.totalMinutes==100 && restored.todayRounds==0);
    [defaults setObject:@{@"rounds":@"invalid",@"minutes":@(-12),@"todayRounds":@999,@"day":@42} forKey:key];
    restored=[[BDCoWorkDesk alloc] initWithDefaults:defaults];assert(restored.totalRounds==0 && restored.totalMinutes==0 && restored.todayRounds==0);
    [defaults setObject:@{@"rounds":@(INFINITY),@"minutes":@(1e30)} forKey:key];
    restored=[[BDCoWorkDesk alloc] initWithDefaults:defaults];assert(restored.totalRounds==0 && restored.totalMinutes==1000000);
    [defaults removePersistentDomainForName:suite];
    puts("Co-work storage checks passed: completion credited once, early stop earns nothing, local totals survive restart and daily reset.");
}

@interface BDCoWorkDesk (Testing)
- (void)show:(NSWindow *)window;
- (void)mainAction:(id)sender;
- (void)coffeeAction:(id)sender;
@end
@interface BackgroundCoWork : BDCoWorkDesk @end
@implementation BackgroundCoWork
- (void)show:(NSWindow *)window { [window orderBack:nil]; }
@end
static id get(id object,NSString *name) { return [object valueForKey:name]; }
static void snap(NSWindow *window,NSString *directory,NSString *name) {
    NSView *view=window.contentView.superview;[view layoutSubtreeIfNeeded];[view display];
    NSBitmapImageRep *rep=[view bitmapImageRepForCachingDisplayInRect:view.bounds];
    [view cacheDisplayInRect:view.bounds toBitmapImageRep:rep];
    NSData *png=[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];assert(png.length>10000);
    assert([png writeToFile:[directory stringByAppendingPathComponent:[name stringByAppendingString:@".png"]] atomically:YES]);
}
static void uiChecks(NSString *directory) {
    [NSApplication sharedApplication];[NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
    NSApp.appearance=[NSAppearance appearanceNamed:NSAppearanceNameAqua];
    pid_t front=NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier;
    CGEventRef e=CGEventCreate(NULL);CGPoint pointer=CGEventGetLocation(e);CFRelease(e);
    NSString *suite;NSUserDefaults *defaults=fixture(&suite);
    BackgroundCoWork *desk=[[BackgroundCoWork alloc] initWithDefaults:defaults];
    __block NSInteger coffee=0,starts=0;desk.coffee=^{++coffee;};desk.willStart=^{++starts;};
    NSScreen *screen=NSScreen.screens.firstObject;assert(screen);
    NSRect anchor=NSMakeRect(NSMinX(screen.visibleFrame)+20,NSMinY(screen.visibleFrame)+20,150,112);
    [desk openNear:anchor screen:screen];NSWindow *window=get(desk,@"window");
    assert(!window.canBecomeKeyWindow && !window.canBecomeMainWindow && !window.keyWindow);
    assert(NSContainsRect(screen.visibleFrame,window.frame));
    assert(![get(desk,@"coffeeButton") isEnabled]);[desk coffeeAction:nil];assert(coffee==0);
    snap(window,directory,@"ready");
    runRound(desk,15,100); // no real waiting, uses synthetic clock observations
    assert(starts==1 && desk.totalRounds==1);[get(desk,@"coffeeButton") performClick:nil];assert(coffee==1);
    snap(window,directory,@"rest");
    [get(desk,@"main") performClick:nil];assert(desk.paused);snap(window,directory,@"paused");
    [get(desk,@"main") performClick:nil];assert(!desk.paused && starts==2);
    [desk hide];assert(desk.paused && !window.visible);
    [desk openNear:anchor screen:screen];assert(desk.paused); // opening is not permission to resume
    [desk resumeAt:2000];for(int s=1;s<=300;++s)[desk tick:2000+s];
    assert(!desk.active && desk.totalRounds==1 && [get(desk,@"coffeeButton") isEnabled]);
    [get(desk,@"main") performClick:nil];assert(desk.active && !desk.resting && starts==4);
    assert([[get(desk,@"duration") valueForKey:@"enabled"] boolValue]==NO);
    snap(window,directory,@"work");
    window.appearance=[NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];snap(window,directory,@"work-dark");
    [window performClose:nil];assert(!window.visible && desk.active && !desk.paused);
    [desk openNear:NSMakeRect(NSMaxX(screen.visibleFrame)-80,NSMaxY(screen.visibleFrame)-50,150,112) screen:screen];
    assert(NSContainsRect(screen.visibleFrame,window.frame));
    [get(desk,@"stop") performClick:nil];assert(!desk.active && desk.totalRounds==1);
    [desk hide];[defaults removePersistentDomainForName:suite];
    e=CGEventCreate(NULL);CGPoint after=CGEventGetLocation(e);CFRelease(e);
    BOOL focus=front==NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier;
    BOOL pointerOK=CGPointEqualToPoint(pointer,after);assert(focus && pointerOK && !NSApp.active);
    NSDictionary *report=@{@"frontmostPreserved":@(focus),@"pointerPreserved":@(pointerOK),@"testAppActivated":@(NSApp.active),
        @"captures":@5,@"realNetworkRequests":@0,@"clock":@"Synthetic time observations; no timer waits"};
    [[NSJSONSerialization dataWithJSONObject:report options:NSJSONWritingPrettyPrinted error:nil]
        writeToFile:[directory stringByAppendingPathComponent:@"verification.json"] atomically:YES];
    puts("Native co-work card checks passed: five captures, button actions, coffee callback, screen bounds, close/hide distinction, focus and pointer preserved.");
}
int main(int argc,const char **argv) { @autoreleasepool {
    coreChecks();storageChecks();
    if(argc==2) {
        NSString *directory=[NSString stringWithUTF8String:argv[1]];
        [NSFileManager.defaultManager createDirectoryAtPath:directory withIntermediateDirectories:YES attributes:nil error:nil];
        uiChecks(directory);
    }
} }
