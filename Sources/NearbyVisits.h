#import <Cocoa/Cocoa.h>
#import <MultipeerConnectivity/MultipeerConnectivity.h>
#import "VisitCore.h"

@interface BDNearbyVisits : NSObject
@property(nonatomic,copy) void (^changed)(void);
@property(nonatomic,copy) BOOL (^receive)(NSDictionary *packet, NSString *peer);
@property(nonatomic,readonly) NSArray<NSDictionary *> *peers;
@property(nonatomic,readonly) NSDictionary *invitation;
@property(nonatomic,readonly) NSString *status;
@property(nonatomic,readonly) BOOL enabled;
@property(nonatomic,readonly) BDVisitLedger *ledger;
- (instancetype)initWithName:(NSString *)name;
- (instancetype)initWithPeerID:(MCPeerID *)peer;
- (void)setEnabled:(BOOL)enabled;
- (void)invitePeer:(NSString *)identifier;
- (void)answerInvitation:(BOOL)accept;
- (NSString *)sendVisit:(NSDictionary *)packet toPeer:(NSString *)identifier;
- (void)receipt:(NSString *)kind visit:(NSString *)identifier peer:(NSString *)peer;
- (void)result:(NSString *)result visit:(NSString *)identifier peer:(NSString *)peer;
- (void)tick;
- (void)stop;
@end
