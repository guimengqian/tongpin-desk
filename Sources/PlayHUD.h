#import <Cocoa/Cocoa.h>
#import "Play.hpp"

@interface PlayHUD : NSView
@property(nonatomic,copy) NSString *message;
@property(nonatomic) Round round;
@property(nonatomic) double power, target;
@property(nonatomic) BOOL reducedMotion;
@property(nonatomic,readonly) double displayedPower;
@property(nonatomic,copy) void (^releaseShot)(double power);
@end
