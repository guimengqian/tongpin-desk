// Exercise production integration without launching the app or any services.
#define main BDDesktopMain
#include "../Sources/main.mm"
#undef main
#include <cassert>

@interface DeskApp (CoWorkTesting)
- (Pose)testPose;
- (Scene)testSelectedScene;
- (Context)testContext;
@end
@implementation DeskApp (CoWorkTesting)
- (Pose)testPose { return _pose; }
- (Scene)testSelectedScene { return _scenes.selected; }
- (Context)testContext { return _rhythm.context; }
@end
@interface CoWorkTestApp : DeskApp @end
@implementation CoWorkTestApp
- (void)refreshPlay:(double)time { [self syncScene:time]; }
- (void)showIfNeeded {} // no visible windows
- (void)tick {} // synthetic time is supplied directly to the controller
@end
int main() { @autoreleasepool {
    NSString *suite=[@"BDCoWorkAppTests." stringByAppendingString:NSUUID.UUID.UUIDString];
    NSUserDefaults *defaults=[[NSUserDefaults alloc] initWithSuiteName:suite];
    BDCoWorkDesk *clock=[[BDCoWorkDesk alloc] initWithDefaults:defaults];
    CoWorkTestApp *app=[CoWorkTestApp new];[app setValue:clock forKey:@"cowork"];[app configureCoWork];
    [app setContext:Context::Meeting minutes:45];
    assert([clock startMinutes:15 at:0] && [app testContext]==Context::Auto);
    for(int s=1;s<=900;++s)[clock tick:s];
    assert([app coWorkRestVisual] && [app testPose].scene==Scene::Lounge && [app testSelectedScene]==Scene::Desk);
    clock.coffee();assert(![app coWorkRestVisual] && [app testPose].scene==Scene::Desk && clock.resting);
    [app endPlay:nil];assert([app coWorkRestVisual] && [app testPose].scene==Scene::Lounge);
    [app setValue:@"running" forKey:@"taskState"];[app refreshPlay:901];
    assert(![app coWorkRestVisual] && [app testPose].scene==Scene::Desk);
    [app setValue:@"succeeded" forKey:@"taskState"];[app refreshPlay:901];assert([app coWorkRestVisual]);
    NSMenuItem *choice=[NSMenuItem new];choice.tag=(NSInteger)Scene::Disco;[app chooseScene:choice];
    assert(clock.paused && [app testSelectedScene]==Scene::Disco && [app testPose].scene==Scene::Disco);
    assert([clock resumeAt:1000] && [app testSelectedScene]==Scene::Desk && [app coWorkRestVisual]);
    [app lock:nil];assert(clock.paused && ![app coWorkRestVisual]);
    [app wake:nil];assert(clock.paused); // wake never resumes a round implicitly
    assert([clock resumeAt:2000]);[app toggle:nil];assert(clock.paused);
    [app toggle:nil];assert(clock.paused); // reveal does not resume either
    assert([clock resumeAt:3000]);[app setContext:Context::Review minutes:0];assert(clock.paused);
    assert([clock resumeAt:4000]);[app startRound:nil];assert(clock.paused && ![app coWorkRestVisual]);
    assert([clock resumeAt:5000]);[clock stop];assert(![app coWorkRestVisual] && [app testPose].scene==Scene::Desk);
    assert(clock.totalRounds==1);[defaults removePersistentDomainForName:suite];
    puts("Production co-work integration passed: rest overlay, coffee, task priority, scene/game switching, lock/wake, hide/reveal and stop.");
} }
