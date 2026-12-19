#import "TaskPanel.h"
#define main BDExecutorTestsMain
#include "tasks.mm"
#undef main
@interface BDTaskPanel (Testing)
- (void)show:(NSWindow *)window;
- (void)refresh;
- (void)refreshControls;
- (void)send:(id)sender;
- (void)selectProfile:(id)sender;
- (void)saveBot:(id)sender;
- (void)saveModel:(id)sender;
- (void)testBot:(id)sender;
- (void)reject:(id)sender;
- (void)deleteBot:(id)sender;
@end
@interface BackgroundPanel : BDTaskPanel @end
@implementation BackgroundPanel
- (void)show:(NSWindow *)window {[window orderBack:nil];if(self.visibilityChanged)self.visibilityChanged(YES);}
@end
static id item(id object,NSString *key){return [object valueForKey:key];}
static void snap(NSWindow *window,NSString *directory,NSString *name){
    NSView *v=window.contentView.superview;[v layoutSubtreeIfNeeded];[v display];
    NSBitmapImageRep *rep=[v bitmapImageRepForCachingDisplayInRect:v.bounds];[v cacheDisplayInRect:v.bounds toBitmapImageRep:rep];
    NSData *png=[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];assert(png.length>10000);
    assert([png writeToFile:[directory stringByAppendingPathComponent:[name stringByAppendingString:@".png"]] atomically:YES]);
}
int main(int argc,const char **argv){@autoreleasepool{
    assert(argc==2);NSString *shots=[NSString stringWithUTF8String:argv[1]];[NSFileManager.defaultManager createDirectoryAtPath:shots withIntermediateDirectories:YES attributes:nil error:nil];
    [NSApplication sharedApplication];[NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
    pid_t front=NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier;CGEventRef event=CGEventCreate(NULL);CGPoint cursor=CGEventGetLocation(event);CFRelease(event);
    NSURL *dir=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:[@"BeaglePanel-" stringByAppendingString:NSUUID.UUID.UUIDString]]];
    TestConfig *config=[[TestConfig alloc] initWithDirectory:dir];config.keys=[NSMutableDictionary dictionary];
    FakeHTTP *wire=[FakeHTTP new];BackgroundPanel *panel=[[BackgroundPanel alloc] initWithConfig:config];[panel setValue:wire forKey:@"http"];
    BDTaskEngine *engine=[[BDTaskEngine alloc] initWithConfig:config transport:wire];[panel setValue:engine forKey:@"engine"];__weak BackgroundPanel *weak=panel;engine.changed=^{[weak refresh];};engine.localCommand=^NSString *(NSString *s){return [s isEqual:@"写稿 30 分钟"]?@"一起写稿 30 分钟。":nil;};
    [panel openChat];NSWindow *chat=item(panel,@"chat");NSTextView *input=item(panel,@"input");assert(chat.firstResponder==input&&!chat.keyWindow&&!NSApp.active);snap(chat,shots,@"chat-empty");
    input.string=@"写稿 30 分钟";[panel refreshControls];assert([item(panel,@"send") isEnabled]);[panel send:nil];assert([engine.state isEqual:@"succeeded"]&&wire.requests.count==0);
    input.string=[@"字" stringByPaddingToLength:12001 withString:@"字" startingAtIndex:0];[panel refreshControls];assert(![item(panel,@"send") isEnabled]&&[[item(panel,@"status") stringValue] containsString:@"12,000"]);input.string=@"";[panel refreshControls];assert(![[item(panel,@"status") stringValue] containsString:@"12,000"]);
    [panel openSettings];NSWindow *settings=item(panel,@"settings");snap(settings,shots,@"settings-model");NSPopUpButton *profiles=item(panel,@"profiles");assert(![item(panel,@"saveBot") isEnabled]);
    NSTextField *endpoint=item(panel,@"endpoint"),*model=item(panel,@"model"),*key=item(panel,@"apiKey");endpoint.stringValue=@"https://model.example/v1";model.stringValue=@"test-model";[panel saveModel:nil];assert([[item(panel,@"settingStatus") stringValue] containsString:@"API Key"]);key.stringValue=@"fake-model-key";[panel saveModel:nil];assert([config.data[@"model"][@"endpoint"] isEqual:endpoint.stringValue]);
    endpoint.stringValue=@"https://other.example/v1";[panel saveModel:nil];assert([config.data[@"model"][@"endpoint"] isEqual:@"https://model.example/v1"]);endpoint.stringValue=@"http://localhost:1234/v1";[panel saveModel:nil];assert(![config secret:@"model.apiKey"].length);endpoint.stringValue=@"https://model.example/v1";key.stringValue=@"fake-model-key";[panel saveModel:nil];
    NSTabView *tabs=nil;for(NSView *v in settings.contentView.subviews)if([v isKindOfClass:NSTabView.class])tabs=(NSTabView *)v;assert(tabs);[tabs selectTabViewItemAtIndex:1];[(NSSegmentedControl *)item(panel,@"settingsSections") setSelectedSegment:1];
    [profiles selectItemAtIndex:profiles.numberOfItems-1];[panel selectProfile:nil];assert([item(panel,@"saveBot") isEnabled]);snap(settings,shots,@"settings-add-bot");
    NSTextField *name=item(panel,@"botName"),*appID=item(panel,@"appId"),*secret=item(panel,@"appSecret");name.stringValue=@"演示机器人（模拟）";appID.stringValue=@"cli_test";[panel saveBot:nil];assert(!config.activeProfile);secret.stringValue=@"fake-bot-secret";[panel saveBot:nil];assert(config.activeProfile&&secret.stringValue.length==0);NSString *pid=config.activeProfile[@"id"];
    appID.stringValue=@"cli_changed";[panel saveBot:nil];assert([config.activeProfile[@"appId"] isEqual:@"cli_test"]);appID.stringValue=@"cli_test";
    wire.hold=YES;[panel testBot:nil];assert(!endpoint.enabled&&!profiles.enabled&&![item(panel,@"saveBot") isEnabled]&&![item(panel,@"send") isEnabled]);
    BDResult release=wire.held.lastObject;wire.hold=NO;[wire.responses addObject:bot()];release(token(),nil);spin(^{return [item(panel,@"test") isEnabled];});assert([[item(panel,@"settingStatus") stringValue] containsString:@"Test A"]);snap(settings,shots,@"settings-bot-connected");
    NSString *message=[@"这是模拟长消息，不会发送。\n" stringByPaddingToLength:3990 withString:@"请检查完整内容，再决定是否发送。\n" startingAtIndex:0];message=[message stringByAppendingString:@"消息末尾标记"];
    [wire.responses addObject:calls(@[call(@"feishu_send_message",@{@"receive_id_type":@"chat_id",@"receive_id":@"oc_demo_not_real",@"text":message})])];
    input.string=@"给演示群发这段消息（模拟测试）";[panel send:nil];spin(^{return engine.pendingWrite!=nil;});assert(!input.editable&&!profiles.enabled&&![item(panel,@"confirm") isHidden]);assert([[item(panel,@"transcript") string] containsString:message]);assert([[item(panel,@"approval") stringValue] containsString:@"oc_demo_not_real"]);snap(chat,shots,@"chat-feishu-confirmation");
    [wire.responses addObject:answer(@"你选择了不发送，没有调用发送 API。")];[panel reject:nil];spin(^{return !engine.busy;});assert([[item(panel,@"transcript") string] containsString:@"你已拒绝"]);snap(chat,shots,@"chat-result");
    for(NSURLRequest *request in wire.requests)assert(![request.URL.path containsString:@"im/v1/messages"]);
    OtherConnector *other=[OtherConnector new];config.data[@"profiles"]=@[@{@"id":@"Other",@"type":@"other",@"name":@"其他渠道（模拟）",@"appId":@"other"}];config.data[@"activeProfile"]=@"Other";config.keys[@"other.Other"]=@"fake";[engine registerConnector:@"other" factory:^id<BDConnector>(NSDictionary *p,NSString *s,id<BDTransport>t){return other;}];
    [wire.responses addObject:calls(@[call(@"other_write",@{})])];input.string=@"模拟其他渠道写入";[panel send:nil];spin(^{return engine.pendingWrite!=nil;});assert([[item(panel,@"confirm") title] isEqual:@"确认执行"]&&[[item(panel,@"transcript") string] containsString:@"操作参数"]);snap(chat,shots,@"chat-other-confirmation");[engine cancel];
    config.data[@"profiles"]=@[@{@"id":pid,@"type":@"feishu",@"name":@"演示机器人",@"appId":@"cli_test"}];config.data[@"activeProfile"]=pid;[panel openSettings];[panel deleteBot:nil];assert(!config.activeProfile&&![config secret:[@"feishu." stringByAppendingString:pid]].length);
    [panel shutdown];[chat orderOut:nil];[settings orderOut:nil];event=CGEventCreate(NULL);CGPoint after=CGEventGetLocation(event);CFRelease(event);printf("Focus before=%d after=%d active=%d pointer before=(%.0f,%.0f) after=(%.0f,%.0f)\n",front,NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier,NSApp.active,cursor.x,cursor.y,after.x,after.y);assert(!NSApp.active);
    NSDictionary *report=@{@"frontmostPreserved":@(front==NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier),@"pointerPreserved":@(CGPointEqualToPoint(cursor,after)),@"testAppActivated":@(NSApp.active),@"realNetworkRequests":@0,@"realMessagesSent":@0,@"captures":@7,@"checks":@[@"first responder without activation",@"local task",@"long input",@"new bot",@"app ID key pairing",@"model host key pairing",@"testing and task locks",@"full 4000-character confirmation",@"denial audit",@"alternate connector",@"delete credentials"]};[[NSJSONSerialization dataWithJSONObject:report options:NSJSONWritingPrettyPrinted error:nil] writeToFile:[shots stringByAppendingPathComponent:@"verification.json"] atomically:YES];[NSFileManager.defaultManager removeItemAtURL:dir error:nil];puts("Native task/settings checks passed; 7 captures; no activation, pointer movement, real network or messages.");
}}
