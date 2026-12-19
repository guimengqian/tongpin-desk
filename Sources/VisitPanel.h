#import <Cocoa/Cocoa.h>
#import "NearbyVisits.h"

@interface BDVisitPanel : NSObject
@property(nonatomic,copy) NSRunningApplication *(^previousApp)(void);
@property(nonatomic,copy) void (^visibilityChanged)(BOOL visible);
@property(nonatomic,copy) NSDictionary *(^petSnapshot)(void);
@property(nonatomic,copy) NSDictionary *(^petPresentation)(void);
@property(nonatomic,copy) void (^hostCovered)(BOOL covered);
@property(nonatomic,readonly) BDNearbyVisits *nearby;
- (instancetype)initWithNearby:(BDNearbyVisits *)nearby;
- (instancetype)initWithNearby:(BDNearbyVisits *)nearby defaults:(NSUserDefaults *)defaults;
- (void)open;
- (void)openInbox;
- (void)openVisitURL:(NSURL *)url;
- (void)setLocked:(BOOL)locked;
- (void)shutdown;
@end
