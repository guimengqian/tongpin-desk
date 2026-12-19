#import "PlayHUD.h"

static NSColor *ink(){return [NSColor colorWithSRGBRed:.23 green:.20 blue:.17 alpha:1];}
static NSBezierPath *pill(NSRect r, CGFloat radius){
    return [NSBezierPath bezierPathWithRoundedRect:r xRadius:radius yRadius:radius];
}

@implementation PlayHUD
- (BOOL)isFlipped {return YES;}
- (BOOL)isOpaque {return NO;}
- (BOOL)acceptsFirstMouse:(NSEvent *)e {return YES;}
- (void)drawRect:(NSRect)dirty {
    [NSGraphicsContext.currentContext saveGraphicsState];
    CGContextClearRect(NSGraphicsContext.currentContext.CGContext,self.bounds);
    NSBezierPath *card=pill(NSInsetRect(self.bounds,1,1),10);
    [[NSColor colorWithSRGBRed:.995 green:.966 blue:.907 alpha:1] setFill];[card fill];
    [[ink() colorWithAlphaComponent:.68] setStroke];card.lineWidth=1;[card stroke];
    NSDictionary *type=@{NSFontAttributeName:[NSFont systemFontOfSize:12 weight:NSFontWeightMedium],
                          NSForegroundColorAttributeName:ink()};
    BOOL aim=self.round==Round::Aim;
    NSSize size=[self.message sizeWithAttributes:type];
    CGFloat y=aim?5:floor((NSHeight(self.bounds)-size.height)/2);
    [self.message drawAtPoint:NSMakePoint(floor((NSWidth(self.bounds)-size.width)/2),y) withAttributes:type];
    if(aim){
        CGFloat length=NSWidth(self.bounds)-24;
        NSRect track=NSMakeRect(12,29,length,5);
        [[NSColor colorWithSRGBRed:.81 green:.78 blue:.71 alpha:1] setFill];
        [pill(track,2.5) fill];
        NSRect range=NSMakeRect(12+(self.target-Play::radius)*length,26,2*Play::radius*length,11);
        [[NSColor colorWithSRGBRed:.57 green:.72 blue:.59 alpha:1] setFill];
        NSBezierPath *zone=pill(range,3);[zone fill];[ink() setStroke];zone.lineWidth=1;[zone stroke];
        if(!self.reducedMotion){
            _displayedPower=self.power;
            CGFloat x=12+length*_displayedPower;
            NSBezierPath *mark=pill(NSMakeRect(x-2.5,23,5,17),2);
            [ink() setFill];[mark fill];[[NSColor whiteColor] setStroke];mark.lineWidth=.7;[mark stroke];
        }
    }
    [NSGraphicsContext.currentContext restoreGraphicsState];
}
- (void)mouseDown:(NSEvent *)event {
    if(self.round!=Round::Aim||!self.releaseShot)return;
    NSPoint p=[self convertPoint:event.locationInWindow fromView:nil];
    if(self.reducedMotion && (p.y<22||p.y>42))return;
    double power=self.reducedMotion ? std::clamp((p.x-12)/(NSWidth(self.bounds)-24),0.,1.) : _displayedPower;
    self.releaseShot(power);
}
@end
