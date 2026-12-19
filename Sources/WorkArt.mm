#import "Characters.h"
#import "Art.hpp"
#include <array>

namespace {
constexpr unsigned ink=0x251917;
constexpr CGPoint elbow={555,427}, coaster={728,558};
unsigned pawInk(){
    if([BDCharacterID() isEqual:@"nailong"])return 0xd9a333;
    if([BDCharacterID() isEqual:@"usagi"])return 0x493027;
    return ink;
}
void color(CGContextRef g,unsigned c,bool stroke=false){
    CGFloat r=((c>>16)&255)/255., b=(c&255)/255., green=((c>>8)&255)/255.;
    if(stroke) CGContextSetRGBStrokeColor(g,r,green,b,1);
    else CGContextSetRGBFillColor(g,r,green,b,1);
}
void finish(CGContextRef g,unsigned paint,double weight=3.6){
    color(g,paint); color(g,ink,true); CGContextSetLineWidth(g,weight);
    CGContextClosePath(g); CGContextDrawPath(g,weight?kCGPathFillStroke:kCGPathFill);
}
void begin(CGContextRef g,double x,double y){CGContextBeginPath(g);CGContextMoveToPoint(g,x,y);}
void curve(CGContextRef g,double a,double b,double c,double d,double x,double y){
    CGContextAddCurveToPoint(g,a,b,c,d,x,y);
}
void stroke(CGContextRef g,unsigned paint,double width){
    color(g,paint,true); CGContextSetLineWidth(g,width);CGContextStrokePath(g);
}
void oval(CGContextRef g,double x,double y,double w,double h,unsigned paint){
    color(g,paint);CGContextFillEllipseInRect(g,CGRectMake(x-w/2,y-h/2,w,h));
}
void paw(CGContextRef g,double weight){
    CGContextClosePath(g);
    if(![BDCharacterID() isEqual:@"nailong"]){
        color(g,BDCharacterColor());color(g,pawInk(),true);CGContextSetLineWidth(g,weight);
        CGContextDrawPath(g,kCGPathFillStroke);return;
    }
    CGPathRef outline=CGContextCopyPath(g);
    CGRect bounds=CGPathGetBoundingBox(outline);
    CGContextSaveGState(g);CGContextClip(g);
    const CGFloat shades[]={1.,.945,.541,1., 1.,.882,.357,1., 1.,.808,.235,1., .937,.678,.153,1.};
    const CGFloat stops[]={0.,.48,.83,1.};
    CGColorSpaceRef space=CGColorSpaceCreateDeviceRGB();
    CGGradientRef gradient=CGGradientCreateWithColorComponents(space,shades,stops,4);
    CGPoint light={bounds.origin.x+bounds.size.width*.32,bounds.origin.y+bounds.size.height*.24};
    CGContextDrawRadialGradient(g,gradient,light,0,light,std::hypot(bounds.size.width,bounds.size.height)*.86,kCGGradientDrawsAfterEndLocation);
    CGGradientRelease(gradient);CGColorSpaceRelease(space);CGContextRestoreGState(g);
    CGContextAddPath(g,outline);color(g,pawInk(),true);CGContextSetLineWidth(g,2.5);
    CGContextStrokePath(g);CGPathRelease(outline);
}

// Coordinates are on the original 1280×960 drawing. The grip is the contact
// point on the handle. The mug and the fingers rotate about that same point.
struct Move { double time,x,y,tilt; };
constexpr std::array<Move,10> coffee={{
    {0,600,452,0},{.50,680,527,0},{.77,680,527,0},
    {1.09,652,474,-.04},{1.52,527,403,-.07},{1.85,411,387,-.17},
    {2.36,413,390,-.34},{2.76,548,418,-.08},{3.29,680,527,0},
    {Play::coffeeDuration,606,444,0}
}};
constexpr std::array<Move,5> adjust={{
    {.36,648,367,0},{.61,614,326,0},{.86,574,284,0},
    {1.09,568,268,0},{Play::nudgeDuration,648,373,0}
}};
template<size_t N> Move sample(const std::array<Move,N> &moves,double t){
    Move a=moves.front();
    for(size_t i=1;i<N;i++){
        Move b=moves[i];
        if(t<=b.time){
            double f=std::clamp((t-a.time)/(b.time-a.time),0.,1.);
            f=f*f*(3.-2.*f);
            return {t,a.x+(b.x-a.x)*f,a.y+(b.y-a.y)*f,a.tilt+(b.tilt-a.tilt)*f};
        }
        a=b;
    }
    return a;
}
void arm(CGContextRef g,const Move &m,bool adjusting){
    double lift=adjusting ? std::clamp((373.-m.y)/110.,0.,1.) : 0.;
    CGPoint origin=elbow;
    if([BDCharacterID() isEqual:@"nailong"])origin={543,395};
    if([BDCharacterID() isEqual:@"usagi"])origin={542,410};
    CGPoint joint={origin.x+6*lift,origin.y-16*lift};
    double dx=m.x-joint.x,dy=m.y-joint.y,length=std::hypot(dx,dy);
    CGContextSaveGState(g);CGContextTranslateCTM(g,joint.x,joint.y);
    CGContextRotateCTM(g,std::atan2(dy,dx));
    begin(g,-6,-16);curve(g,length*.20,-24,length*.68,-17,length-23,-19);
    curve(g,length-6,-25,length+12,-11,length+7,0);
    curve(g,length+13,13,length-1,23,length-18,19);
    curve(g,length*.66,15,length*.28,30,-5,24);
    curve(g,-22,21,-23,-8,-6,-16);
    paw(g,8);
    if(![BDCharacterID() isEqual:@"usagi"]){
        begin(g,length-10,-6);curve(g,length-4,-8,length+2,-5,length+5,-1);stroke(g,pawInk(),[BDCharacterID() isEqual:@"nailong"]?2.5:4.8);
    }
    CGContextRestoreGState(g);
}
void cup(CGContextRef g,const Move &m,bool held,bool steam){
    CGContextSaveGState(g);CGContextTranslateCTM(g,m.x,m.y);CGContextRotateCTM(g,m.tilt);
    // Glazed handle, an open loop so that the paw can slip through it.
    begin(g,20,-16);curve(g,-19,-32,-26,14,9,16);curve(g,16,16,18,14,21,11);
    stroke(g,ink,13);
    begin(g,20,-16);curve(g,-19,-32,-26,14,9,16);curve(g,16,16,18,14,21,11);
    stroke(g,0xf5d49b,7);
    begin(g,9,-23);curve(g,10,1,15,22,22,27);
    curve(g,36,33,67,33,78,23);curve(g,84,9,87,-10,87,-23);
    finish(g,0xf5d195,4.6);
    begin(g,17,8);curve(g,33,15,64,17,81,8);stroke(g,0xffedcb,4);
    oval(g,48,-23,81,22,ink);oval(g,48,-23,75,17,0xffe3b7);
    oval(g,48,-21,65,11,0x604536);
    begin(g,30,-22);curve(g,42,-26,65,-24,65,-20);
    curve(g,64,-17,46,-17,45,-20);stroke(g,0xf1c79a,2.4);
    if(steam){
        begin(g,52,-40);curve(g,62,-48,45,-49,54,-60);stroke(g,0xc4b59e,3);
    }
    if(held){
        begin(g,-11,-11);curve(g,-7,-19,6,-18,10,-13);
        curve(g,13,-7,9,-4,4,-4);curve(g,11,-4,12,3,7,7);
        curve(g,1,12,-9,7,-13,6);curve(g,-17,2,-16,-6,-11,-11);
        paw(g,3.6);
        if(![BDCharacterID() isEqual:@"usagi"]){
            begin(g,-4,-5);curve(g,1,-7,5,-6,7,-5);stroke(g,pawInk(),2);
        }
    }
    CGContextRestoreGState(g);
}
void pop(CGContextRef g){
    // A brief cloth-snap beside the clicked shoulder.
    begin(g,205,322);CGContextAddLineToPoint(g,179,299);stroke(g,ink,8);
    begin(g,194,339);CGContextAddLineToPoint(g,161,338);stroke(g,0xb96b52,8);
    begin(g,208,354);CGContextAddLineToPoint(g,186,371);stroke(g,ink,6);
}
} // namespace

int workGestureStage(Trick trick,double age){
    if(trick==Trick::Coffee) return age<.5?0:age<1.85?1:age<2.65?2:age<3.29?3:4;
    if(trick==Trick::Nudge) return age<.36?0:age<1.15?1:2;
    return -1;
}
void drawWorkProps(CGContextRef g,const Pose &p){
    CGContextSaveGState(g);
    CGContextSetLineJoin(g,kCGLineJoinRound);CGContextSetLineCap(g,kCGLineCapRound);
    // Match the translation and scale of the 560-point dog in the baked scene.
    CGContextTranslateCTM(g,-9,65.4);
    CGContextScaleCTM(g,1.2,1.2);
    oval(g,coaster.x,coaster.y,89,14,0x93877a);
    oval(g,coaster.x,coaster.y-2,85,10,0xd9ccba);
    Move resting=coffee[1];
    if(p.trick==Trick::Coffee){
        constexpr double stillTimes[]={0,.63,2.25,2.80,3.74};
        double t=p.reducedMotion ? stillTimes[workGestureStage(p.trick,p.playAge)] : p.playAge;
        auto moves=coffee;
        // Put the rim at this character's mouth, rather than a shared face anchor.
        if([BDCharacterID() isEqual:@"nailong"]){moves[5]={1.85,393,326,-.17};moves[6]={2.36,398,333,-.34};}
        if([BDCharacterID() isEqual:@"usagi"]){moves[5]={1.85,376,382,-.17};moves[6]={2.36,381,389,-.34};}
        Move paw=sample(moves,t);
        bool holding=t>=coffee[1].time && t<=coffee[8].time;
        arm(g,paw,false);cup(g,holding?paw:resting,holding,true);
    } else {
        cup(g,resting,false,true);
        if(p.trick==Trick::Nudge){
            if(p.playAge<.36)pop(g);
            else {
                constexpr double stillTimes[]={0.,.91,1.43};
                double t=p.reducedMotion ? stillTimes[workGestureStage(p.trick,p.playAge)] : p.playAge;
                auto moves=adjust;
                if([BDCharacterID() isEqual:@"nailong"]){moves[2]={.86,551,229,0};moves[3]={1.09,541,196,0};}
                arm(g,sample(moves,t),true);
            }
        }
    }
    CGContextRestoreGState(g);
}
