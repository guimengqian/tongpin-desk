#import "VisitStage.h"
#include <cmath>
#include <algorithm>

static CGFloat ease(CGFloat t){t=std::clamp(t,0.0,1.0);return t*t*(3-2*t);}
static void oval(NSRect rect,NSColor *color){[color setFill];[[NSBezierPath bezierPathWithOvalInRect:rect] fill];}
static void sprite(NSImage *image,NSRect r,BOOL flip,BOOL crop,CGFloat alpha){if(!image)return;[NSGraphicsContext saveGraphicsState];
    if(flip){NSAffineTransform *t=[NSAffineTransform transform];[t translateXBy:NSMidX(r)*2 yBy:0];[t scaleXBy:-1 yBy:1];[t concat];}
    NSRect src=crop?NSMakeRect(image.size.width*.105,image.size.height*.21,image.size.width*.545,image.size.height*.7):NSZeroRect;
    [image drawInRect:r fromRect:src operation:NSCompositingOperationSourceOver fraction:alpha respectFlipped:YES hints:nil];[NSGraphicsContext restoreGraphicsState];}
@implementation BDVisitStageView
- (BOOL)isFlipped{return YES;}
- (BOOL)isOpaque{return NO;}
- (NSString *)phase {return _age<1.2?@"灯光进场":_age<2.6?@"靠近":_age<5?@"见面":_age<7?@"收尾":@"退场";}
- (void)drawRect:(NSRect)dirty {
    CGContextClearRect(NSGraphicsContext.currentContext.CGContext,self.bounds);
    CGFloat age=std::isfinite(_age)?MAX(0,_age):8.5,s=NSWidth(_hostRect)/150.0,d=_fromLeft?-1:1;
    NSRect h=_hostRect;CGFloat hx=NSMidX(h),base=NSMaxY(h),w=NSWidth(h)*.84;
    BOOL duel=[_encounter isEqual:@"duel"],crown=[_encounter isEqual:@"crown"],calm=_peace&&age>=2.6;
    NSColor *color=calm?[NSColor colorWithSRGBRed:.93 green:.69 blue:.34 alpha:1]:duel?[NSColor colorWithSRGBRed:.98 green:.43 blue:.38 alpha:1]:crown?[NSColor colorWithSRGBRed:.64 green:.49 blue:.94 alpha:1]:[NSColor colorWithSRGBRed:.3 green:.77 blue:.78 alpha:1];
    CGFloat arrival=ease((age-1.2)/1.4),leave=ease((age-7)/1.5),end=hx+d*(NSWidth(h)*.62),start=hx+d*NSWidth(h)*2.1;
    CGFloat gx=start+(end-start)*arrival+(start-end)*leave,gy=base-w*.88;
    CGFloat opacity=age<.7?ease(age/.7):1-leave;
    if(_reducedMotion){gx=end;opacity=age<7?1:1-leave;}
    CGFloat light=age<2.6?1:MAX(0,1-(age-2.6)/3.5);
    if(light>0){
        // Soft, bounded pools of light, without strobing or a screen-wide flash.
        for(int i=7;i>=0;i--)oval(NSMakeRect(start-35*s-i*3*s,base-16*s-i*1.5*s,70*s+i*6*s,20*s+i*3*s),[color colorWithAlphaComponent:light*.035]);
        NSBezierPath *beam=[NSBezierPath bezierPath];[beam moveToPoint:NSMakePoint(start-8*s,base-142*s)];[beam lineToPoint:NSMakePoint(start-38*s,base)];[beam lineToPoint:NSMakePoint(start+38*s,base)];[beam lineToPoint:NSMakePoint(start+8*s,base-142*s)];[beam closePath];[[color colorWithAlphaComponent:light*.09] setFill];[beam fill];
        NSBezierPath *ring=[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(start-33*s,base-10*s,66*s,17*s)];ring.lineWidth=2*s;[[color colorWithAlphaComponent:light*.75] setStroke];[ring stroke];
    }
    // The receiving workstation gets a steady matching glow as the pets meet.
    CGFloat contact=ease((age-2.3)/.6)*(1-ease((age-6.5)/.5));
    if(contact>0){for(int i=6;i>=0;i--)oval(NSMakeRect(hx-NSWidth(h)*.55-i*3*s,base-12*s-i*s,NSWidth(h)*1.1+i*6*s,16*s+i*2*s),[color colorWithAlphaComponent:contact*.025]);}
    CGFloat beat=_reducedMotion?0:sin(age*12)*4*s;
    if(duel&&!calm&&age>=2.6&&age<5){h.origin.x-=d*beat;h.origin.y-=fabs(beat)*.6;}
    NSImage *host=duel&&!calm&&age>=2.6&&age<5&&_hostFightFrames.count?_hostFightFrames[(NSUInteger)(age*5)%_hostFightFrames.count]:_hostImage;
    sprite(host,h,duel&&!calm&&age>=2.6&&age<5&&_fromLeft,NO,1);
    if(age>=2.6&&age<7&&!calm){
        if(crown){CGFloat jump=ease((age-2.6)/.8),drop=ease((age-5.8)/1.2);gx=end+(hx-NSWidth(h)*.1-end)*jump*(1-drop);gy-=NSHeight(h)*.69*jump*(1-drop);if(!_reducedMotion)gy-=sin(jump*3.14159)*28*s;w*=1-.2*jump*(1-drop);}
        else if(duel){gx-=d*fabs(beat)*1.5;gy-=fabs(beat);}
        else {gx-=d*13*s*ease((age-2.6)/.5);gy-=(_reducedMotion?0:fabs(sin((age-2.6)*4))*8*s);}
    }
    NSRect guest=NSMakeRect(gx-w*.5,gy,w,w*.88);
    if(age>=1.2||_reducedMotion){oval(NSMakeRect(gx-w*.32,base-7*s,w*.64,10*s),[[NSColor blackColor] colorWithAlphaComponent:opacity*.08]);NSImage *frame=_guestFrames.count?_guestFrames[_reducedMotion?0:(NSUInteger)(age*5)%_guestFrames.count]:nil;sprite(frame,guest,!_fromLeft,!duel||calm,opacity);}
    if(age>=2.6&&age<7){
        NSString *line=calm?@"停战！咖啡比骨头香 ☕️":crown?(age<5.8?@"借你脑袋坐一会儿！":@"下来啦，下次还敢") :duel?(age<5?@"接招！啪！啪！":@"算你厉害，下次再来"):(age<5?@"碰个爪，搭子！":@"朋友的话，我带到啦");
        NSFont *font=[NSFont systemFontOfSize:MAX(11,12*s) weight:NSFontWeightSemibold];NSDictionary *attrs=@{NSFontAttributeName:font,NSForegroundColorAttributeName:[NSColor colorWithSRGBRed:.24 green:.2 blue:.27 alpha:1]};NSSize size=[line sizeWithAttributes:attrs];
        NSRect bubble=NSMakeRect(std::clamp(hx-size.width*.5,8.0,MAX(8.0,NSWidth(self.bounds)-size.width-24)),MAX(8.0,MIN(NSMinY(h)-52*s,crown&&!calm?NSMinY(guest)-32*s:NSMinY(h)-52*s)),size.width+20,size.height+12);
        [[NSColor colorWithSRGBRed:1 green:.98 blue:.95 alpha:.97] setFill];[[NSBezierPath bezierPathWithRoundedRect:bubble xRadius:12 yRadius:12] fill];[line drawAtPoint:NSMakePoint(bubble.origin.x+10,bubble.origin.y+6) withAttributes:attrs];
        if(duel&&!calm&&age<5){NSString *burst=@"✦";[burst drawAtPoint:NSMakePoint((hx+gx)*.5-8*s,base-58*s-fabs(beat)) withAttributes:@{NSFontAttributeName:[NSFont systemFontOfSize:28*s weight:NSFontWeightBlack],NSForegroundColorAttributeName:color}];}
        if(!duel&&!crown&&!calm&&age<5)[@"🐾" drawAtPoint:NSMakePoint((hx+gx)*.5-10*s,base-54*s) withAttributes:@{NSFontAttributeName:[NSFont systemFontOfSize:20*s]}];
        if(crown&&!calm&&age<5.8)[@"?!" drawAtPoint:NSMakePoint(hx+NSWidth(h)*.3,NSMinY(h)) withAttributes:@{NSFontAttributeName:[NSFont systemFontOfSize:18*s weight:NSFontWeightBlack],NSForegroundColorAttributeName:color}];
    }
    if((calm||_gift.length)&&age>=5&&age<7){NSString *emoji=calm||[_gift isEqual:@"coffee"]?@"☕️":@"🍪";CGFloat t=ease((age-5)/1.2);[emoji drawAtPoint:NSMakePoint(gx+(hx-gx)*t,base-40*s-(_reducedMotion?0:sin(t*3.14159)*22*s)) withAttributes:@{NSFontAttributeName:[NSFont systemFontOfSize:24*s]}];}
}
@end
