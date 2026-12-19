#import "VisitPanel.h"
#import "Characters.h"
#import <CoreGraphics/CoreGraphics.h>
#include <cassert>

@interface BDVisitPanel (Testing)
- (void)showCompose;
- (void)refresh;
- (void)controls;
- (void)sendNearby:(id)sender;
- (void)toggleNearby:(id)sender;
- (BOOL)showGuest:(NSDictionary *)packet peer:(NSString *)peer;
- (void)seen:(NSButton *)sender;
- (void)home:(NSButton *)sender;
- (void)tick;
- (void)refreshInvitation;
- (void)accept:(id)sender;
- (void)decline:(id)sender;
- (void)passiveNotice:(NSString *)text;
@end
@interface VisitBackgroundPanel : BDVisitPanel @end
@implementation VisitBackgroundPanel
- (void)showCompose { [[self valueForKey:@"compose"] orderBack:nil]; }
@end
@interface VisitFakeNearby : BDNearbyVisits
@property(nonatomic) NSArray *fixturePeers;
@property(nonatomic) NSDictionary *fixtureInvitation;
@property(nonatomic) NSString *fixtureStatus;
@property(nonatomic) BOOL fixtureEnabled;
@property(nonatomic) BOOL failSend;
@property(nonatomic) BOOL failInvite;
@property(nonatomic) NSMutableArray *invited;
@property(nonatomic) NSMutableArray *sentPeers;
@property(nonatomic) BDVisitLedger *fixtureLedger;
@property(nonatomic) NSMutableArray *receipts;
@property(nonatomic) NSMutableArray *sent;
@property(nonatomic) NSNumber *accepted;
@end
@implementation VisitFakeNearby
- (instancetype)init { if((self=[super initWithPeerID:[[MCPeerID alloc] initWithDisplayName:@"模拟测试端点"]])){ _fixturePeers=@[];_fixtureStatus=@"附近串门已关闭（模拟）";_fixtureLedger=[BDVisitLedger new];_receipts=[NSMutableArray new];_sent=[NSMutableArray new];_invited=[NSMutableArray new];_sentPeers=[NSMutableArray new]; }return self; }
- (NSArray *)peers{return _fixturePeers;}
- (NSDictionary *)invitation{return _fixtureInvitation;}
- (NSString *)status{return _fixtureStatus;}
- (BOOL)enabled{return _fixtureEnabled;}
- (BDVisitLedger *)ledger{return _fixtureLedger;}
- (void)setEnabled:(BOOL)enabled{_fixtureEnabled=enabled;if(self.changed)self.changed();}
- (void)stop{_fixtureEnabled=NO;}
- (void)tick{}
- (void)invitePeer:(NSString *)identifier {
    [_invited addObject:identifier];if(_failInvite){_fixtureStatus=@"刚发送过，请稍后再试。（模拟）";if(self.changed)self.changed();return;}
    NSMutableArray *peers=[NSMutableArray new];for(NSDictionary *p in _fixturePeers){NSMutableDictionary *q=[p mutableCopy];if([p[@"id"] isEqual:identifier])q[@"state"]=@"connecting";[peers addObject:q];}_fixturePeers=peers;
    _fixtureStatus=@"核对码 123456 · 等朋友接待（模拟）";if(self.changed)self.changed();
}
- (NSString *)sendVisit:(NSDictionary *)p toPeer:(NSString *)peer{if(_failSend){_fixtureStatus=@"模拟发送失败";if(self.changed)self.changed();return nil;}[_sent addObject:p];[_sentPeers addObject:peer];[_fixtureLedger sentVisit:p peer:peer now:NSDate.date.timeIntervalSince1970];_fixtureStatus=@"宠物已出发（模拟）";if(self.changed)self.changed();return p[@"id"];}
- (void)receipt:(NSString *)kind visit:(NSString *)identifier peer:(NSString *)peer{[_receipts addObject:@{@"kind":kind,@"id":identifier,@"peer":peer}];}
- (void)answerInvitation:(BOOL)accept{_accepted=@(accept);_fixtureInvitation=nil;}
@end
static id get(id obj,NSString *key){return [obj valueForKey:key];}
@interface BDNearbyVisits (DiscoveryTesting)
- (void)browser:(MCNearbyServiceBrowser *)browser lostPeer:(MCPeerID *)peer;
- (void)session:(MCSession *)session peer:(MCPeerID *)peer didChangeState:(MCSessionState)state;
@end
@interface VisitSessionFixture : NSObject
@property(nonatomic) NSArray *connectedPeers;
@end
@implementation VisitSessionFixture @end
// Exercise production discovery/session callbacks without starting any network services.
@interface VisitDiscoveryNearby : BDNearbyVisits
@property(nonatomic) NSUInteger sends;
@end
@implementation VisitDiscoveryNearby
- (void)setEnabled:(BOOL)enabled{[self setValue:@(enabled) forKey:@"_enabled"];if(self.changed)self.changed();}
- (void)stop{[self setValue:@NO forKey:@"_enabled"];}
- (void)invitePeer:(NSString *)identifier{
    NSMutableDictionary *ids=get(self,@"ids"),*states=get(self,@"states");
    for(MCPeerID *peer in ids)if([ids[peer] isEqual:identifier])states[peer]=@"connecting";
    if(self.changed)self.changed();
}
- (NSString *)sendVisit:(NSDictionary *)packet toPeer:(NSString *)peer{++_sends;return packet[@"id"];}
@end
static void drainCallbacks(void){
    dispatch_async(dispatch_get_main_queue(),^{
        [NSApp stop:nil];
        [NSApp postEvent:[NSEvent otherEventWithType:NSEventTypeApplicationDefined location:NSZeroPoint modifierFlags:0 timestamp:0 windowNumber:0 context:nil subtype:0 data1:0 data2:0] atStart:NO];
    });
    [NSApp run];
}
static void discoveryLossRegression(void){
    VisitDiscoveryNearby *nearby=[[VisitDiscoveryNearby alloc] initWithPeerID:[[MCPeerID alloc] initWithDisplayName:@"模拟回调端点"]];
    VisitSessionFixture *session=[VisitSessionFixture new];session.connectedPeers=@[];NSObject *browser=[NSObject new];
    [nearby setValue:session forKey:@"session"];[nearby setValue:browser forKey:@"browser"];
    MCPeerID *peer=[[MCPeerID alloc] initWithDisplayName:@"消失的朋友（模拟）"];
    get(nearby,@"ids")[peer]=@"callback-peer";[get(nearby,@"found") addObject:peer];get(nearby,@"states")[peer]=@"nearby";
    VisitBackgroundPanel *panel=[[VisitBackgroundPanel alloc] initWithNearby:nearby];[get(panel,@"timer") invalidate];[panel open];[nearby setEnabled:YES];[panel refresh];
    NSTextView *input=get(panel,@"input");[(NSTextField *)get(panel,@"name") setStringValue:@"模拟发送者"];input.string=@"朋友消失后不再自动送出（模拟）";[panel controls];[panel sendNearby:nil];
    assert(get(panel,@"pendingPacket")&&nearby.peers.count==1&&nearby.sends==0);
    [nearby browser:(MCNearbyServiceBrowser *)browser lostPeer:peer];drainCallbacks();
    assert(!get(panel,@"pendingPacket")&&input.editable&&nearby.peers.count==0&&[input.string isEqual:@"朋友消失后不再自动送出（模拟）"]);
    session.connectedPeers=@[peer];[nearby session:(MCSession *)session peer:peer didChangeState:MCSessionStateConnected];drainCallbacks();
    assert(nearby.sends==0&&!get(panel,@"pendingPacket")&&input.string.length&&[nearby.peers.firstObject[@"state"] isEqual:@"connected"]);
    // Losing discovery alone must not cancel an established session.
    [nearby browser:(MCNearbyServiceBrowser *)browser lostPeer:peer];drainCallbacks();assert(nearby.peers.count==1&&[nearby.peers.firstObject[@"state"] isEqual:@"connected"]);
    [panel shutdown];
    puts("Production discovery regression passed: disappearance cancels queued send, late callback sends nothing, established session retained.");
}
static void snap(NSWindow *w,NSString *dir,NSString *name){NSView *v=w.contentView.superview;[v layoutSubtreeIfNeeded];[v display];NSBitmapImageRep *rep=[v bitmapImageRepForCachingDisplayInRect:v.bounds];[v cacheDisplayInRect:v.bounds toBitmapImageRep:rep];NSData *png=[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];assert(png.length>10000);assert([png writeToFile:[dir stringByAppendingPathComponent:[name stringByAppendingString:@".png"]] atomically:YES]);}
static NSButton *homeButton(id guest){for(NSView *v in [get(guest,@"view") subviews])if([v isKindOfClass:NSButton.class]&&[[(NSButton *)v title] isEqual:@"送它回家"])return (NSButton *)v;assert(false);return nil;}
static NSTextView *guestText(id guest){for(NSView *v in [get(guest,@"view") subviews])if([v isKindOfClass:NSScrollView.class])return [(NSScrollView *)v documentView];assert(false);return nil;}
static NSDictionary *packet(NSString *c,NSString *s,NSString *message){return BDVisitCreate(@"朋友（模拟测试）",c,s,message,NSDate.date.timeIntervalSince1970,nil);}
int main(int argc,const char **argv){@autoreleasepool{
    assert(argc==2);NSString *shots=[NSString stringWithUTF8String:argv[1]];[NSFileManager.defaultManager createDirectoryAtPath:shots withIntermediateDirectories:YES attributes:nil error:nil];
    [NSApplication sharedApplication];[NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];NSApp.appearance=[NSAppearance appearanceNamed:NSAppearanceNameAqua];
    pid_t front=NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier;CGEventRef e=CGEventCreate(NULL);CGPoint pointer=CGEventGetLocation(e);CFRelease(e);NSString *localCharacter=BDCharacterID();
    id savedName=[NSUserDefaults.standardUserDefaults objectForKey:@"BeagleDesk.VisitName"],savedEnabled=[NSUserDefaults.standardUserDefaults objectForKey:@"BeagleDesk.VisitEnabled"];
    [NSUserDefaults.standardUserDefaults removeObjectForKey:@"BeagleDesk.VisitEnabled"];
    discoveryLossRegression();
    VisitFakeNearby *nearby=[VisitFakeNearby new];VisitBackgroundPanel *panel=[[VisitBackgroundPanel alloc] initWithNearby:nearby];[get(panel,@"timer") invalidate];assert(!nearby.enabled);
    [panel open];NSWindow *compose=get(panel,@"compose");NSTextView *input=get(panel,@"input");NSTextField *name=get(panel,@"name");name.stringValue=@"我（模拟测试）";[panel controls];assert(![get(panel,@"send") isEnabled]&&!compose.keyWindow&&!NSApp.active);snap(compose,shots,@"compose-empty");
    nearby.fixtureEnabled=YES;nearby.fixturePeers=@[@{@"id":@"test-peer-A",@"name":@"朋友的 Mac（模拟）",@"state":@"connected"}];nearby.fixtureStatus=@"朋友的 Mac 已接待（模拟）";[panel refresh];
    input.string=@"下班一起吃饭？我带着小骨头来催你啦。";[panel controls];assert([get(panel,@"send") isEnabled]);snap(compose,shots,@"compose-connected");
    nearby.failSend=YES;[panel sendNearby:nil];assert(input.string.length>0&&nearby.sent.count==0);nearby.failSend=NO;[panel sendNearby:nil];assert(input.string.length==0&&nearby.sent.count==1);
    // Sending to an unconnected friend is the invitation; acceptance sends this exact packet once.
    NSDictionary *aNear=@{@"id":@"test-peer-A",@"name":@"朋友的 Mac（模拟）",@"state":@"nearby"},*aConnected=@{@"id":@"test-peer-A",@"name":@"朋友的 Mac（模拟）",@"state":@"connected"},*bConnected=@{@"id":@"test-peer-B",@"name":@"另一台 Mac（模拟）",@"state":@"connected"};
    nearby.fixturePeers=@[aNear,bConnected];[panel refresh];input.string=@"只送给朋友 A 的一份带话（模拟）";[panel controls];[panel sendNearby:nil];
    assert(nearby.invited.count==1&&nearby.sent.count==1&&get(panel,@"pendingPacket"));NSString *pendingID=get(panel,@"pendingPacket")[@"id"];
    assert(!input.editable&&![get(panel,@"devices") isEnabled]&&[get(panel,@"send") isEnabled]&&[[get(panel,@"send") title] isEqual:@"取消等待"]);snap(compose,shots,@"compose-waiting");
    [(NSPopUpButton *)get(panel,@"devices") selectItemAtIndex:1];nearby.fixturePeers=@[aConnected,bConnected];[panel refresh];[panel refresh];
    assert(nearby.sent.count==2&&[nearby.sent.lastObject[@"id"] isEqual:pendingID]&&[nearby.sentPeers.lastObject isEqual:@"test-peer-A"]&&!get(panel,@"pendingPacket")&&input.string.length==0&&input.editable);
    // Cancellation leaves the draft and never sends when a late connection arrives.
    nearby.fixturePeers=@[aNear];[panel refresh];input.string=@"取消后仍保留（模拟）";[panel controls];[panel sendNearby:nil];assert(get(panel,@"pendingPacket"));[panel sendNearby:nil];
    nearby.fixturePeers=@[aConnected];[panel refresh];assert(nearby.sent.count==2&&[input.string isEqual:@"取消后仍保留（模拟）"]&&!get(panel,@"pendingPacket"));
    // Immediate invitation rejection, refusal/disconnection, disappearance and timeout preserve input.
    nearby.fixturePeers=@[aNear];[panel refresh];nearby.failInvite=YES;[panel controls];[panel sendNearby:nil];assert(!get(panel,@"pendingPacket")&&input.string.length&&nearby.sent.count==2);nearby.failInvite=NO;
    [panel sendNearby:nil];assert(get(panel,@"pendingPacket"));nearby.fixturePeers=@[aNear];nearby.fixtureStatus=@"朋友这次没有接待（模拟）";[panel refresh];assert(!get(panel,@"pendingPacket")&&input.string.length);snap(compose,shots,@"compose-not-accepted");
    [panel sendNearby:nil];nearby.fixturePeers=@[];[panel refresh];assert(!get(panel,@"pendingPacket")&&input.string.length);
    nearby.fixturePeers=@[aNear];[panel refresh];[panel sendNearby:nil];[panel setValue:@(NSDate.date.timeIntervalSince1970-1) forKey:@"pendingDeadline"];[panel tick];assert(!get(panel,@"pendingPacket")&&input.string.length);
    // Transport failure after acceptance preserves the draft; reentrant notifications cannot resend.
    nearby.fixturePeers=@[aNear];[panel refresh];[panel sendNearby:nil];nearby.failSend=YES;nearby.fixturePeers=@[aConnected];[panel refresh];assert(!get(panel,@"pendingPacket")&&input.string.length&&nearby.sent.count==2);nearby.failSend=NO;
    // If something changes the draft while waiting, never erase that newer text.
    nearby.fixturePeers=@[aNear];[panel refresh];[panel sendNearby:nil];input.string=@"后写的内容（模拟）";nearby.fixturePeers=@[aConnected];[panel refresh];assert(nearby.sent.count==3&&[input.string isEqual:@"后写的内容（模拟）"]);
    // Lock/disable/shutdown cancel queued sends. Explicit opt-in persists across panel lifetimes.
    nearby.fixturePeers=@[aNear];[panel refresh];[panel sendNearby:nil];[panel setLocked:YES];assert(!get(panel,@"pendingPacket")&&input.string.length);[panel setLocked:NO];[panel open];
    [panel sendNearby:nil]; // Still connecting after lock; no second invitation allowed.
    assert(!get(panel,@"pendingPacket"));nearby.fixturePeers=@[aNear];[panel refresh];[panel sendNearby:nil];[get(panel,@"enabled") setState:NSControlStateValueOff];[panel toggleNearby:nil];assert(!get(panel,@"pendingPacket")&&input.string.length&&!nearby.enabled);
    [get(panel,@"enabled") setState:NSControlStateValueOn];[panel toggleNearby:nil];assert([NSUserDefaults.standardUserDefaults boolForKey:@"BeagleDesk.VisitEnabled"]);
    VisitFakeNearby *restored=[VisitFakeNearby new];VisitBackgroundPanel *remembered=[[VisitBackgroundPanel alloc] initWithNearby:restored];assert(restored.enabled);[remembered shutdown];assert([NSUserDefaults.standardUserDefaults boolForKey:@"BeagleDesk.VisitEnabled"]);
    nearby.fixturePeers=@[aConnected];nearby.fixtureStatus=@"朋友的 Mac 已接待（模拟）";[panel refresh];
    input.string=@" \n\t ";[panel controls];assert(![get(panel,@"send") isEnabled]&&![get(panel,@"save") isEnabled]);
    input.string=@"你好";name.stringValue=@"   ";[panel controls];assert(![get(panel,@"send") isEnabled]);name.stringValue=@"昵称\n两行";[panel controls];assert(![get(panel,@"send") isEnabled]);
    name.stringValue=[@"字" stringByPaddingToLength:32 withString:@"字" startingAtIndex:0];input.string=[@"这是模拟长消息，不会发给真实设备。\n" stringByPaddingToLength:494 withString:@"下班后一起去吃饭，然后让宠物回家。\n" startingAtIndex:0];input.string=[input.string stringByAppendingString:@"消息末尾标记"];assert(input.string.length==500);[panel controls];assert([get(panel,@"send") isEnabled]);snap(compose,shots,@"compose-long-message");
    input.string=[input.string stringByAppendingString:@"字"];[panel controls];assert(![get(panel,@"send") isEnabled]);snap(compose,shots,@"compose-too-long");
    nearby.fixtureInvitation=@{@"id":@"test-peer-B",@"name":[@"朋友的很长电脑名称（模拟）" stringByPaddingToLength:48 withString:@"名称" startingAtIndex:0],@"code":@"123456"};[panel refreshInvitation];NSWindow *invite=get(panel,@"inviteWindow");assert(!invite.canBecomeKeyWindow&&!invite.keyWindow);assert([[get(panel,@"inviteCode") stringValue] containsString:@"123456"]);snap(invite,shots,@"invitation");[panel accept:nil];assert(nearby.accepted.boolValue);[panel refreshInvitation];assert(!invite.visible);
    NSDictionary *p=packet(@"dong",@"fight",@"朋友托我来带话（模拟）：\n下班吃饭！拿着小骨头也要来喊你。\n看完可以点「看过了」，或者把我送回家。");assert([panel showGuest:p peer:@"test-peer-A"]);NSMutableArray *guests=get(panel,@"guests");id g=guests.firstObject;NSWindow *guest=get(g,@"window");assert(!guest.canBecomeKeyWindow&&!guest.canBecomeMainWindow&&!guest.keyWindow);assert([get(get(g,@"view"),@"frames") count]==8);assert([guestText(g).string isEqual:p[@"message"]]);snap(guest,shots,@"guest-light");
    guest.appearance=[NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];[get(g,@"view") setNeedsDisplay:YES];snap(guest,shots,@"guest-dark");[panel seen:get(g,@"seen")];assert([nearby.receipts.lastObject[@"kind"] isEqual:@"seen"]&&![get(g,@"seen") isEnabled]);
    assert([panel showGuest:p peer:@"test-peer-B"]);id other=guests.lastObject;[panel seen:get(other,@"seen")];assert([nearby.receipts.lastObject[@"peer"] isEqual:@"test-peer-B"]);[panel home:homeButton(other)];assert(guests.count==1&&[nearby.receipts.lastObject[@"peer"] isEqual:@"test-peer-B"]);
    [panel setLocked:YES];assert(!guest.visible&&![panel showGuest:p peer:@"test-peer-C"]&&!compose.visible);[panel setLocked:NO];assert(guest.visible);[panel home:homeButton(g)];assert(guests.count==0&&[nearby.receipts.lastObject[@"kind"] isEqual:@"returned"]);
    NSDictionary *longPacket=BDVisitCreate(name.stringValue,@"usagi",@"disco",[input.string substringToIndex:500],NSDate.date.timeIntervalSince1970,nil);assert([panel showGuest:longPacket peer:@"test-peer-A"]);g=guests.firstObject;assert([guestText(g).string hasSuffix:@"消息末尾标记"]);snap(get(g,@"window"),shots,@"guest-long-message");[panel home:homeButton(g)];
    NSString *tmp=[NSTemporaryDirectory() stringByAppendingPathComponent:[@"BDVisitTest-" stringByAppendingString:NSUUID.UUID.UUIDString]];[NSFileManager.defaultManager createDirectoryAtPath:tmp withIntermediateDirectories:YES attributes:nil error:nil];NSURL *url=[NSURL fileURLWithPath:[tmp stringByAppendingPathComponent:@"simulation.bdvisit"]];[BDVisitEncode(p) writeToURL:url atomically:YES];[panel openVisitURL:url];[panel openVisitURL:url];assert(guests.count==1);g=guests.firstObject;[g setValue:@(NSDate.date.timeIntervalSince1970-601) forKey:@"arrived"];[panel tick];assert(guests.count==0);
    NSDictionary *q=packet(@"nailong",@"swim",@"锁屏排队带话（模拟）");[BDVisitEncode(q) writeToURL:url atomically:YES];[panel setLocked:YES];[panel openVisitURL:url];assert(guests.count==0);[panel setLocked:NO];assert(guests.count==1);[panel home:homeButton(guests.firstObject)];
    for(int i=0;i<3;i++)assert([panel showGuest:packet(@"dong",@"desk",@"三位来访测试（模拟）") peer:@"test-peer-A"]);assert(![panel showGuest:p peer:@"test-peer-B"]);for(id v in [guests copy])[panel home:homeButton(v)];
    NSDictionary *expired=BDVisitCreate(@"朋友（模拟）",@"dong",@"desk",@"已过期带话",NSDate.date.timeIntervalSince1970-901,nil);[BDVisitEncode(expired) writeToURL:url atomically:YES];[panel openVisitURL:url];NSWindow *notice=get(panel,@"noticeWindow");assert(guests.count==0&&notice.visible&&!notice.canBecomeKeyWindow&&!compose.visible);snap(notice,shots,@"passive-error");
    assert([BDCharacterID() isEqual:localCharacter]);
    nearby.fixturePeers=@[aNear];[panel refresh];input.string=@"退出不自动发送（模拟）";[panel controls];[panel sendNearby:nil];assert(get(panel,@"pendingPacket"));[panel shutdown];assert(!get(panel,@"pendingPacket")&&input.string.length);
    [NSUserDefaults.standardUserDefaults setBool:NO forKey:@"BeagleDesk.VisitEnabled"];VisitFakeNearby *disabled=[VisitFakeNearby new];VisitBackgroundPanel *off=[[VisitBackgroundPanel alloc] initWithNearby:disabled];assert(!disabled.enabled);[off shutdown];
    if(savedEnabled)[NSUserDefaults.standardUserDefaults setObject:savedEnabled forKey:@"BeagleDesk.VisitEnabled"];else [NSUserDefaults.standardUserDefaults removeObjectForKey:@"BeagleDesk.VisitEnabled"];
    if(savedName)[NSUserDefaults.standardUserDefaults setObject:savedName forKey:@"BeagleDesk.VisitName"];else [NSUserDefaults.standardUserDefaults removeObjectForKey:@"BeagleDesk.VisitName"];[NSFileManager.defaultManager removeItemAtPath:tmp error:nil];
    e=CGEventCreate(NULL);CGPoint after=CGEventGetLocation(e);CFRelease(e);BOOL focus=front==NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier,pointerOK=CGPointEqualToPoint(pointer,after);assert(!NSApp.active&&focus&&pointerOK);
    NSDictionary *report=@{@"frontmostPreserved":@(focus),@"pointerPreserved":@(pointerOK),@"testAppActivated":@(NSApp.active),@"realMessagesSent":@0,@"captures":@11,@"data":@"All names and messages are synthetic test fixtures",@"checks":@[@"empty/whitespace/control/maximum/overflow input",@"failed send preserves input",@"send invites then acceptance sends exact packet once",@"pending target isolation and synchronous notification reentry",@"cancel, refusal, disappearance, timeout, lock, disable and shutdown preserve draft",@"late connection cannot send cancelled packet",@"production lostPeer callback cancels pending message and preserves draft without starting network services",@"late production connected callback sends nothing after discovery loss",@"discovery loss preserves established connected sessions",@"newer draft never erased",@"nearby opt-in remembers enable and disable",@"long invitation keeps code",@"complete character animation",@"no guest key or main focus",@"separate peers with identical visit UUID",@"seen and return receipt actions",@"lock hiding and queued files",@"file duplicate and expiry",@"three guests and auto return",@"local character preserved"]};[[NSJSONSerialization dataWithJSONObject:report options:NSJSONWritingPrettyPrinted error:nil] writeToFile:[shots stringByAppendingPathComponent:@"verification.json"] atomically:YES];puts("Native visit checks passed: 11 captures, focus/pointer preserved, simulated transport only.");
}}
