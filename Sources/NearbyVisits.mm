#import "NearbyVisits.h"

static NSString *const serviceType=@"bd-visit-v1";
static NSTimeInterval visitNow(){return NSDate.date.timeIntervalSince1970;}

@interface BDNearbyVisits () <MCSessionDelegate, MCNearbyServiceBrowserDelegate, MCNearbyServiceAdvertiserDelegate>
@end
@implementation BDNearbyVisits {
    MCPeerID *_identity;
    MCSession *_session;
    MCNearbyServiceBrowser *_browser;
    MCNearbyServiceAdvertiser *_advertiser;
    NSMutableDictionary<MCPeerID *,NSString *> *_ids;
    NSMutableSet<MCPeerID *> *_found;
    NSMutableDictionary<MCPeerID *,NSString *> *_states;
    NSDictionary *_invitation;
    void (^_invitationHandler)(BOOL, MCSession *);
    NSTimeInterval _invitationDeadline;
    NSString *_status;
    BOOL _enabled;
    BDVisitLedger *_ledger;
    NSUInteger _generation;
    NSMutableDictionary<MCPeerID *,NSNumber *> *_lastInvite;
    NSMutableDictionary<MCPeerID *,NSMutableArray<NSNumber *> *> *_rate;
    NSMutableDictionary<MCPeerID *,NSMutableArray<NSNumber *> *> *_outRate;
}
- (instancetype)initWithName:(NSString *)name {
    NSUserDefaults *defaults=NSUserDefaults.standardUserDefaults;
    NSData *saved=[defaults dataForKey:@"BeagleDesk.VisitIdentity"];
    MCPeerID *peer=saved?[NSKeyedUnarchiver unarchivedObjectOfClass:MCPeerID.class fromData:saved error:nil]:nil;
    NSString *display=NSProcessInfo.processInfo.hostName;
    if([display hasSuffix:@".local"])display=[display substringToIndex:display.length-6];
    if(!display.length)display=name.length?name:@"朋友的 Mac";
    if(!peer){peer=[[MCPeerID alloc] initWithDisplayName:[display substringToIndex:MIN(display.length,48)]];NSData *data=[NSKeyedArchiver archivedDataWithRootObject:peer requiringSecureCoding:YES error:nil];if(data)[defaults setObject:data forKey:@"BeagleDesk.VisitIdentity"];}
    return [self initWithPeerID:peer];
}
- (instancetype)initWithPeerID:(MCPeerID *)peer {
    if((self=[super init])){
        _identity=peer;_ids=[NSMutableDictionary new];_states=[NSMutableDictionary new];_found=[NSMutableSet new];_ledger=[BDVisitLedger new];_lastInvite=[NSMutableDictionary new];_rate=[NSMutableDictionary new];_outRate=[NSMutableDictionary new];_status=@"附近串门已关闭";
    }return self;
}
- (BOOL)enabled{return _enabled;}
- (NSString *)status{return _status;}
- (NSDictionary *)invitation{return _invitation;}
- (BDVisitLedger *)ledger{return _ledger;}
- (NSString *)identifier:(MCPeerID *)peer {if(!_ids[peer])_ids[peer]=NSUUID.UUID.UUIDString;return _ids[peer];}
- (NSArray *)peers {
    NSMutableArray *list=[NSMutableArray new];
    for(MCPeerID *peer in _ids)if([_found containsObject:peer]||![_states[peer] isEqual:@"offline"])
        [list addObject:@{@"id":[self identifier:peer],@"name":peer.displayName,@"state":_states[peer]?:@"nearby"}];
    [list sortUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){return [a[@"name"] localizedStandardCompare:b[@"name"]];}];return list;
}
- (void)notify{if(self.changed)self.changed();}
- (void)setEnabled:(BOOL)enabled {
    if(_enabled==enabled)return;
    if(!enabled){[self stop];return;}
    _enabled=YES;++_generation;
    _session=[[MCSession alloc] initWithPeer:_identity securityIdentity:nil encryptionPreference:MCEncryptionRequired];_session.delegate=self;
    _browser=[[MCNearbyServiceBrowser alloc] initWithPeer:_identity serviceType:serviceType];_browser.delegate=self;
    _advertiser=[[MCNearbyServiceAdvertiser alloc] initWithPeer:_identity discoveryInfo:@{@"protocol":@"1"} serviceType:serviceType];_advertiser.delegate=self;
    _status=@"正在寻找附近的同频工位…";[_advertiser startAdvertisingPeer];[_browser startBrowsingForPeers];[self notify];
}
- (void)stop {
    _enabled=NO;++_generation;
    if(_invitationHandler)_invitationHandler(NO,nil);_invitationHandler=nil;_invitation=nil;
    [_browser stopBrowsingForPeers];[_advertiser stopAdvertisingPeer];[_session disconnect];
    _session.delegate=nil;_browser.delegate=nil;_advertiser.delegate=nil;_session=nil;_browser=nil;_advertiser=nil;
    for(MCPeerID *p in _ids)[_ledger disconnected:_ids[p]];
    [_ids removeAllObjects];[_found removeAllObjects];[_states removeAllObjects];[_rate removeAllObjects];[_outRate removeAllObjects];[_lastInvite removeAllObjects];
    _status=@"附近串门已关闭；已有来访仍可送客";[self notify];
}
- (MCPeerID *)peerForID:(NSString *)identifier {for(MCPeerID *p in _ids)if([_ids[p] isEqual:identifier])return p;return nil;}
- (void)invitePeer:(NSString *)identifier {
    MCPeerID *peer=[self peerForID:identifier];if(!_enabled||!peer||![_found containsObject:peer]||[_states[peer] isEqual:@"connected"]||[_states[peer] isEqual:@"connecting"])return;
    // One connection at a time makes the consent and code unambiguous.
    for(NSString *s in _states.allValues)if([s isEqual:@"connecting"]){_status=@"请先等当前邀请完成，或关闭串门取消。";[self notify];return;}
    if(visitNow()-[_lastInvite[peer] doubleValue]<10){_status=@"刚邀请过这台电脑，请稍后再试。";[self notify];return;}
    _lastInvite[peer]=@(visitNow());NSString *code=[NSString stringWithFormat:@"%06u",arc4random_uniform(1000000)];
    NSData *context=BDVisitEncode(@{@"version":@1,@"code":code});
    _states[peer]=@"connecting";_status=[NSString stringWithFormat:@"邀请 %@ · 核对码 %@ · 等对方接待",peer.displayName,code];[self notify];
    [_browser invitePeer:peer toSession:_session withContext:context timeout:30];
    NSUInteger generation=_generation;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,31*NSEC_PER_SEC),dispatch_get_main_queue(),^{
        if(generation!=self->_generation||![self->_states[peer] isEqual:@"connecting"])return;
        self->_states[peer]=@"nearby";self->_status=@"对方未接待或邀请已超时，可以重新发送。";[self notify];
    });
}
- (void)answerInvitation:(BOOL)accept {
    if(!_invitationHandler)return;
    BOOL allowed=accept&&_enabled&&visitNow()<_invitationDeadline;
    NSString *identifier=_invitation[@"id"];MCPeerID *peer=[self peerForID:identifier];
    void (^handler)(BOOL,MCSession *)=_invitationHandler;_invitationHandler=nil;_invitation=nil;
    _states[peer]=allowed?@"connecting":@"nearby";_status=allowed?@"已接待，正在连接…":@"这次没有接待";
    handler(allowed,allowed?_session:nil);[self notify];
}
- (NSString *)sendVisit:(NSDictionary *)packet toPeer:(NSString *)identifier {
    MCPeerID *peer=[self peerForID:identifier];NSError *validation=nil;packet=BDVisitDecode(BDVisitEncode(packet),visitNow(),&validation);
    if(!packet||![packet[@"kind"] isEqual:@"visit"]||!peer||![_session.connectedPeers containsObject:peer]){_status=validation.localizedDescription?:@"这台电脑尚未接待，请重新发送并等待接待。";[self notify];return nil;}
    NSTimeInterval now=visitNow();NSMutableArray *times=_outRate[peer];if(!times)_outRate[peer]=times=[NSMutableArray new];while(times.count&&now-[times.firstObject doubleValue]>60)[times removeObjectAtIndex:0];
    if(times.count>=10||(times.count&&now-[times.lastObject doubleValue]<1)){_status=@"宠物需要歇一会儿，请稍后再带话。";[self notify];return nil;}
    for(NSDictionary *r in _ledger.outgoing)if([r[@"id"] isEqual:packet[@"id"]]&&[r[@"peer"] isEqual:identifier]){_status=@"这份带话已经出发，请等回执或写一份新带话。";[self notify];return nil;}
    [times addObject:@(now)];
    [_ledger sentVisit:packet peer:identifier now:visitNow()];NSError *error=nil;
    if(![_session sendData:BDVisitEncode(packet) toPeers:@[peer] withMode:MCSessionSendDataReliable error:&error]){[_ledger deliveryFailed:packet[@"id"] peer:identifier];_status=@"发送中断，尚未确认送达；请检查双方连接。";[self notify];return nil;}
    else _status=[NSString stringWithFormat:@"宠物已出发去 %@，等待桌面接收回执…",peer.displayName];
    [self notify];return packet[@"id"];
}
- (void)receipt:(NSString *)kind visit:(NSString *)identifier peer:(NSString *)identifierPeer {
    MCPeerID *peer=[self peerForID:identifierPeer];if(!peer||![_session.connectedPeers containsObject:peer])return;
    [_session sendData:BDVisitEncode(BDVisitReceipt(identifier,kind)) toPeers:@[peer] withMode:MCSessionSendDataReliable error:nil];
}
- (void)tick {
    if(_invitation&&visitNow()>=_invitationDeadline)[self answerInvitation:NO];
    if([_ledger tick:visitNow()]){_status=@"未收到送达回执；对方可能已断线，请核对后重发。";[self notify];}
}
- (void)result:(NSString *)result visit:(NSString *)identifier peer:(NSString *)identifierPeer {
    MCPeerID *peer=[self peerForID:identifierPeer];NSDictionary *packet=BDVisitDecode(BDVisitEncode(BDVisitResultReceipt(identifier,result)),visitNow(),nil);
    if(!peer||!packet||![_session.connectedPeers containsObject:peer])return;
    [_session sendData:BDVisitEncode(packet) toPeers:@[peer] withMode:MCSessionSendDataReliable error:nil];
}
- (void)browser:(MCNearbyServiceBrowser *)browser foundPeer:(MCPeerID *)peer withDiscoveryInfo:(NSDictionary *)info {
    dispatch_async(dispatch_get_main_queue(),^{if(browser!=self->_browser||![info[@"protocol"] isEqual:@"1"]||self->_ids.count>=32)return;[self identifier:peer];[self->_found addObject:peer];if(!self->_states[peer]||[self->_states[peer] isEqual:@"offline"])self->_states[peer]=@"nearby";[self notify];});
}
- (void)browser:(MCNearbyServiceBrowser *)browser lostPeer:(MCPeerID *)peer {
    dispatch_async(dispatch_get_main_queue(),^{
        if(browser!=self->_browser)return;
        [self->_found removeObject:peer];
        // Discovery loss cancels an unaccepted send, even if a handshake finishes later.
        // A connected session remains usable without continued discovery.
        if(![self->_session.connectedPeers containsObject:peer]){
            self->_states[peer]=@"offline";
            self->_status=[NSString stringWithFormat:@"%@ 已离开附近",peer.displayName];
        }
        [self notify];
    });
}
- (void)browser:(MCNearbyServiceBrowser *)browser didNotStartBrowsingForPeers:(NSError *)error {
    dispatch_async(dispatch_get_main_queue(),^{if(browser!=self->_browser)return;self->_status=@"找不到附近电脑。请检查 Wi-Fi、蓝牙和系统的本地网络权限，或改用隔空投送。";[self notify];});
}
- (void)advertiser:(MCNearbyServiceAdvertiser *)advertiser didNotStartAdvertisingPeer:(NSError *)error {
    dispatch_async(dispatch_get_main_queue(),^{if(advertiser!=self->_advertiser)return;self->_status=@"暂时无法接待。请检查本地网络权限，或改用隔空投送。";[self notify];});
}
- (void)advertiser:(MCNearbyServiceAdvertiser *)advertiser didReceiveInvitationFromPeer:(MCPeerID *)peer withContext:(NSData *)context invitationHandler:(void (^)(BOOL,MCSession *))handler {
    dispatch_async(dispatch_get_main_queue(),^{
        id p=context.length>0&&context.length<=256?[NSJSONSerialization JSONObjectWithData:context options:0 error:nil]:nil;
        NSString *code=[p isKindOfClass:NSDictionary.class]?p[@"code"]:nil;
        BOOL valid=[p isKindOfClass:NSDictionary.class]&&[p[@"version"] isEqual:@1]&&[code isKindOfClass:NSString.class]&&code.length==6&&[code rangeOfCharacterFromSet:NSCharacterSet.decimalDigitCharacterSet.invertedSet].location==NSNotFound;
        if(advertiser!=self->_advertiser||!self->_enabled||self->_invitationHandler||!valid||self->_session.connectedPeers.count>=7||self->_ids.count>=32||visitNow()-[self->_lastInvite[peer] doubleValue]<10){handler(NO,nil);return;}
        for(NSString *s in self->_states.allValues)if([s isEqual:@"connecting"]){handler(NO,nil);return;}
        self->_lastInvite[peer]=@(visitNow());self->_invitationHandler=[handler copy];self->_invitationDeadline=visitNow()+30;
        self->_invitation=@{@"id":[self identifier:peer],@"name":peer.displayName,@"code":code};self->_states[peer]=@"invited";
        self->_status=[NSString stringWithFormat:@"%@ 想来串门 · 核对码 %@",peer.displayName,code];[self notify];
    });
}
- (void)session:(MCSession *)session peer:(MCPeerID *)peer didChangeState:(MCSessionState)state {
    dispatch_async(dispatch_get_main_queue(),^{if(session!=self->_session)return;
        NSString *identifier=[self identifier:peer];
        self->_states[peer]=state==MCSessionStateConnected?@"connected":state==MCSessionStateConnecting?@"connecting":([self->_found containsObject:peer]?@"nearby":@"offline");
        if(state==MCSessionStateConnected)self->_status=[NSString stringWithFormat:@"%@ 已接待，连接完成",peer.displayName];
        else if(state==MCSessionStateNotConnected){[self->_ledger disconnected:identifier];self->_status=[NSString stringWithFormat:@"与 %@ 的连接已结束，可以重新发送",peer.displayName];}
        [self notify];
    });
}
- (void)session:(MCSession *)session didReceiveData:(NSData *)data fromPeer:(MCPeerID *)peer {
    // Parse before hopping queues; cap both message size and per-peer rate.
    if(data.length>8192)return;
    dispatch_async(dispatch_get_main_queue(),^{if(session!=self->_session||![session.connectedPeers containsObject:peer])return;
        NSTimeInterval now=visitNow();NSDictionary *p=BDVisitDecode(data,now,nil);if(!p)return;
        NSString *identifier=[self identifier:peer];
        if(![p[@"kind"] isEqual:@"visit"]){if([self->_ledger receiveReceipt:p peer:identifier])[self notify];return;}
        NSMutableArray *times=self->_rate[peer];if(!times)self->_rate[peer]=times=[NSMutableArray new];
        while(times.count&&now-[times.firstObject doubleValue]>60)[times removeObjectAtIndex:0];
        if(times.count>=10){[self receipt:@"busy" visit:p[@"id"] peer:identifier];return;}[times addObject:@(now)];
        if(![self->_ledger receiveVisit:p peer:identifier now:now])return;
        BOOL accepted=self.receive&&self.receive(p,identifier);
        [self receipt:accepted?@"delivered":@"busy" visit:p[@"id"] peer:identifier];
    });
}
- (void)session:(MCSession *)session didReceiveStream:(NSInputStream *)stream withName:(NSString *)name fromPeer:(MCPeerID *)peer {[stream close];}
- (void)session:(MCSession *)session didStartReceivingResourceWithName:(NSString *)name fromPeer:(MCPeerID *)peer withProgress:(NSProgress *)progress {[progress cancel];}
- (void)session:(MCSession *)session didFinishReceivingResourceWithName:(NSString *)name fromPeer:(MCPeerID *)peer atURL:(NSURL *)url withError:(NSError *)error {}
@end
