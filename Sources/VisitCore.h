#import <Foundation/Foundation.h>

// The visit protocol contains text and registered character identifiers only.
// It deliberately has no relationship to the task executor or its tools.
NSDictionary *BDVisitCreate(NSString *name, NSString *character, NSString *scene, NSString *message, NSTimeInterval now, NSError **error);
NSDictionary *BDVisitCreateWithGift(NSString *name, NSString *character, NSString *scene, NSString *message, NSString *gift, NSTimeInterval now, NSError **error);
NSString *BDVisitGiftName(NSString *gift);
NSString *BDVisitEncounterName(NSString *encounter);
NSDictionary *BDVisitCreateEncounter(NSString *name, NSString *character, NSString *scene, NSString *message, NSString *gift, NSString *encounter, NSTimeInterval now, NSError **error);
NSDictionary *BDVisitResultReceipt(NSString *identifier, NSString *result);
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

// Messages stay local. Reply targets are held only for the current transport
// lifetime and never recovered by matching a friend's display name.
@interface BDVisitInbox : NSObject
@property(nonatomic,readonly) NSArray<NSDictionary *> *entries;
@property(nonatomic,readonly) NSUInteger unreadCount;
- (instancetype)initWithDefaults:(NSUserDefaults *)defaults;
- (NSString *)recordVisit:(NSDictionary *)packet peer:(NSString *)peer now:(NSTimeInterval)now;
- (BOOL)markSeen:(NSString *)key;
- (BOOL)claimGift:(NSString *)key;
- (NSString *)targetForKey:(NSString *)key;
- (void)removeEntry:(NSString *)key;
@end
