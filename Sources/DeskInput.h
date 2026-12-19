#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
@interface BDDeskInput : NSObject
@property(nonatomic,readonly) BOOL monitoring;
@property(nonatomic,readonly) int lastKey;
@property(nonatomic,readonly) double lastKeyAt;
@property(nonatomic,readonly) BOOL leftDown;
@property(nonatomic,readonly) BOOL rightDown;
- (void)start;
- (void)requestAccess;
- (void)stop;
- (void)reset;
@end
