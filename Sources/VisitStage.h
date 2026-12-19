#import <Cocoa/Cocoa.h>

// A short, click-through performance. The real host stays in place; its current
// drawing is temporarily covered, never its working state or keyboard focus.
@interface BDVisitStageView : NSView
@property(nonatomic) NSImage *hostImage;
@property(nonatomic) NSArray<NSImage *> *hostFightFrames,*guestFrames;
@property(nonatomic) NSRect hostRect;
@property(nonatomic) NSString *encounter,*gift;
@property(nonatomic) NSTimeInterval age;
@property(nonatomic) BOOL peace,reducedMotion,fromLeft;
@property(nonatomic,readonly) NSString *phase;
@end
