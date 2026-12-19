#import <Cocoa/Cocoa.h>
#import "NearbyVisits.h"

@interface BDVisitPanel : NSObject
@property(nonatomic,copy) NSRunningApplication *(^previousApp)(void);
@property(nonatomic,copy) void (^visibilityChanged)(BOOL visible);
@property(nonatomic,copy) NSDictionary *(^petSnapshot)(void);
@property(nonatomic,readonly) BDNearbyVisits *nearby;
- (instancetype)initWithNearby:(BDNearbyVisits *)nearby;
- (void)open;
- (void)openVisitURL:(NSURL *)url;
- (void)setLocked:(BOOL)locked;
- (void)shutdown;
@end
