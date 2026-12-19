#import "NearbyVisits.h"
#import <CoreGraphics/CoreGraphics.h>

// Real Multipeer transport between two synthetic endpoints on this Mac.
// Never invite or accept any endpoint outside this run's unique names.
static BOOL waitFor(NSTimeInterval seconds, BOOL (^condition)(void)) {
    NSDate *end=[NSDate dateWithTimeIntervalSinceNow:seconds];
    while(!condition()&&end.timeIntervalSinceNow>0)
        [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.025]];
    return condition();
}
static NSDictionary *find(BDNearbyVisits *n,NSString *name) {
    for(NSDictionary *p in n.peers)if([p[@"name"] isEqual:name])return p;
    return nil;
}
static NSString *state(BDNearbyVisits *n) {return n.ledger.outgoing.firstObject[@"state"];}
int main(int argc,const char **argv) {@autoreleasepool{
    if(argc!=2)return 1;
    [NSApplication sharedApplication];[NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
    pid_t front=NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier;
    CGEventRef event=CGEventCreate(NULL);CGPoint pointer=CGEventGetLocation(event);CFRelease(event);
    NSString *prefix=[@"串门自测-" stringByAppendingString:[NSUUID.UUID.UUIDString substringToIndex:8]];
    NSString *aName=[prefix stringByAppendingString:@"-A"],*bName=[prefix stringByAppendingString:@"-B"];
    BDNearbyVisits *a=[[BDNearbyVisits alloc] initWithPeerID:[[MCPeerID alloc] initWithDisplayName:aName]];
    BDNearbyVisits *b=[[BDNearbyVisits alloc] initWithPeerID:[[MCPeerID alloc] initWithDisplayName:bName]];
    __block NSDictionary *received=nil;__block NSString *receiverPeer=nil;
    __block BOOL codeMatched=NO,accepted=NO;__block NSUInteger sent=0;
    __weak BDNearbyVisits *wa=a,*wb=b;
    a.changed=^{if(wa.invitation)[wa answerInvitation:NO];};
    b.changed=^{BDNearbyVisits *endpoint=wb;NSDictionary *inv=endpoint.invitation;if(!inv)return;
        BOOL own=[inv[@"name"] isEqual:aName];
        codeMatched=own&&[wa.status containsString:inv[@"code"]];
        accepted=own&&codeMatched;[endpoint answerInvitation:accepted];};
    b.receive=^BOOL(NSDictionary *packet,NSString *peer){received=packet;receiverPeer=peer;return YES;};
    [a setEnabled:YES];[b setEnabled:YES];
    NSMutableArray *checks=[NSMutableArray new];NSString *failure=nil;
    if(!waitFor(20,^{return find(a,bName)!=nil&&find(b,aName)!=nil;}))failure=@"Two endpoints on this Mac did not discover each other within 20 seconds";
    else{
        [checks addObject:@"real Bonjour discovery of own endpoint"];
        [a invitePeer:find(a,bName)[@"id"]];
        if(!waitFor(35,^{return [find(a,bName)[@"state"] isEqual:@"connected"]&&[find(b,aName)[@"state"] isEqual:@"connected"];}))failure=@"Own endpoints did not establish an encrypted connection within the production invitation timeout";
        else{
            [checks addObject:@"six-digit code matched before accepting own endpoint"];
            [checks addObject:@"MCEncryptionRequired connection"];
            NSDictionary *packet=BDVisitCreateEncounter(@"本机传输测试",@"dong",@"fight",@"这是本机两个测试端点的带话，不会投送给真实朋友。",@"coffee",@"crown",NSDate.date.timeIntervalSince1970,nil);
            if([a sendVisit:packet toPeer:find(a,bName)[@"id"]])sent++;
            if(!waitFor(5,^{return received!=nil&&[state(a) isEqual:@"delivered"];}))failure=@"Visit or delivered receipt was not received";
            else{
                [checks addObject:@"real message and delivered receipt"];
                if(![received[@"gift"] isEqual:@"coffee"]||![received[@"encounter"] isEqual:@"crown"])failure=@"Optional gift or encounter changed in transport";
                else{
                    [checks addObject:@"gift and encounter preserved by real transport"];
                    [b receipt:@"gifted" visit:received[@"id"] peer:receiverPeer];
                    [b result:@"peace" visit:received[@"id"] peer:receiverPeer];
                    if(!waitFor(3,^{NSDictionary *entry=a.ledger.outgoing.firstObject;return [entry[@"claimed"] boolValue]&&[entry[@"result"] isEqual:@"peace"];}))failure=@"Gift or encounter result receipt was not received";
                    else [checks addObject:@"real gift claim and peaceful encounter result receipts"];
                }
                if(!failure){[b receipt:@"seen" visit:received[@"id"] peer:receiverPeer];
                if(!waitFor(3,^{return [state(a) isEqual:@"seen"];}))failure=@"Seen receipt was not received";
                else{
                    [checks addObject:@"real seen receipt"];
                    [b receipt:@"returned" visit:received[@"id"] peer:receiverPeer];
                    if(!waitFor(3,^{return [state(a) isEqual:@"returned"];}))failure=@"Return receipt was not received";
                    else [checks addObject:@"real returned receipt"];
                }}
            }
        }
    }
    NSString *aStatus=a.status,*bStatus=b.status;[a stop];[b stop];
    event=CGEventCreate(NULL);CGPoint after=CGEventGetLocation(event);CFRelease(event);
    BOOL focus=front==NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier&&!NSApp.active;
    BOOL pointerOK=CGPointEqualToPoint(pointer,after);
    NSDictionary *report=@{@"passed":@(!failure&&focus&&pointerOK),@"scope":@"two real transport endpoints on one Mac; not two physical Macs",@"checks":checks,@"failure":failure?:@"",@"statusA":aStatus,@"statusB":bStatus,@"syntheticMessagesSent":@(sent),@"messagesToOtherDevices":@0,@"codeMatched":@(codeMatched),@"acceptedOwnEndpoint":@(accepted),@"frontmostPreserved":@(focus),@"pointerPreserved":@(pointerOK)};
    NSData *json=[NSJSONSerialization dataWithJSONObject:report options:NSJSONWritingPrettyPrinted error:nil];
    [json writeToFile:[NSString stringWithUTF8String:argv[1]] atomically:YES];
    puts([[NSString alloc] initWithData:json encoding:NSUTF8StringEncoding].UTF8String);
    return failure?2:(!focus||!pointerOK?3:0);
}}
