#import <Foundation/Foundation.h>

// The visit protocol contains text and registered character identifiers only.
// It deliberately has no relationship to the task executor or its tools.
NSDictionary *BDVisitCreate(NSString *name, NSString *character, NSString *scene, NSString *message, NSTimeInterval now, NSError **error);
NSDictionary *BDVisitDecode(NSData *data, NSTimeInterval now, NSError **error);
NSData *BDVisitEncode(NSDictionary *packet);
NSDictionary *BDVisitReceipt(NSString *identifier, NSString *kind);

@interface BDVisitLedger : NSObject
@property(nonatomic,readonly) NSArray<NSDictionary *> *outgoing;
- (BOOL)receiveVisit:(NSDictionary *)packet peer:(NSString *)peer now:(NSTimeInterval)now;
- (void)sentVisit:(NSDictionary *)packet peer:(NSString *)peer now:(NSTimeInterval)now;
- (BOOL)receiveReceipt:(NSDictionary *)packet peer:(NSString *)peer;
- (void)deliveryFailed:(NSString *)identifier peer:(NSString *)peer;
- (void)disconnected:(NSString *)peer;
- (BOOL)tick:(NSTimeInterval)now;
@end
