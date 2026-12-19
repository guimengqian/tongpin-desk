#import <Cocoa/Cocoa.h>
#import "TaskEngine.h"
@interface BDTaskPanel : NSObject
@property(nonatomic,copy) NSRunningApplication *(^previousApp)(void);
@property(nonatomic,copy) void (^activityChanged)(NSString *state);
@property(nonatomic,copy) void (^visibilityChanged)(BOOL visible);
@property(nonatomic,readonly) BDTaskEngine *engine;
- (instancetype)initWithConfig:(BDConfig *)config;
- (void)openChat;
- (void)openSettings;
- (void)shutdown;
@end
