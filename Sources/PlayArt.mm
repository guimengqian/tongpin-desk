#import "Art.hpp"

namespace {
constexpr unsigned ink=0x493b32, cream=0xfff0d4, mint=0x9eb6a1, coral=0xdb8c73, gold=0xe0ab69;
void fill(CGContextRef g,unsigned rgb){
    CGContextSetRGBFillColor(g,(rgb>>16)/255.,((rgb>>8)&255)/255.,(rgb&255)/255.,1);
}
void outline(CGContextRef g,double width){
    CGContextSetRGBStrokeColor(g,.285,.231,.196,1); CGContextSetLineWidth(g,width);
    CGContextSetLineJoin(g,kCGLineJoinRound); CGContextSetLineCap(g,kCGLineCapRound);
}
void polygon(CGContextRef g,const CGPoint *p,size_t n,unsigned color,double edge){
    fill(g,color); outline(g,edge); CGContextBeginPath(g); CGContextAddLines(g,p,n);
    CGContextClosePath(g); CGContextDrawPath(g,edge?kCGPathFillStroke:kCGPathFill);
}
void oval(CGContextRef g,double x,double y,double w,double h,unsigned color,double edge=0){
    CGRect r=CGRectMake(x-w/2,y-h/2,w,h);
    fill(g,color); CGContextFillEllipseInRect(g,r);
    if(edge){outline(g,edge); CGContextStrokeEllipseInRect(g,r);}
}
void line(CGContextRef g,CGPoint a,CGPoint b,double width){
    outline(g,width);CGContextBeginPath(g);CGContextMoveToPoint(g,a.x,a.y);
    CGContextAddLineToPoint(g,b.x,b.y);CGContextStrokePath(g);
}
void bone(CGContextRef g) {
    // Outline all five overlapping biscuit shapes as one silhouette.
    for (int pass=0;pass<2;pass++) {
        double r=pass?10:14;
        fill(g,pass?gold:ink);CGContextFillRect(g,CGRectMake(-22,-r,44,2*r));
        for (double x : {-21.,21.}) for(double y : {-7.,7.}) oval(g,x,y,2*r,2*r,pass?gold:ink);
    }
    oval(g,-5,1,4,4,ink);oval(g,6,-3,4,4,ink);
}
void heart(CGContextRef g,double x,double y,double scale){
    CGContextSaveGState(g);CGContextTranslateCTM(g,x,y);CGContextScaleCTM(g,scale,scale);
    fill(g,coral);outline(g,3);CGContextBeginPath(g);CGContextMoveToPoint(g,0,16);
    CGContextAddCurveToPoint(g,-33,-4,-20,-25,0,-12);
    CGContextAddCurveToPoint(g,20,-25,33,-4,0,16);
    CGContextClosePath(g);CGContextDrawPath(g,kCGPathFillStroke);CGContextRestoreGState(g);
}
void sticker(CGContextRef g,Sticker s){
    if(s==Sticker::Plain)return;
    CGContextSaveGState(g);CGContextTranslateCTM(g,1150,592);
    CGContextRotateCTM(g,-.22);CGContextScaleCTM(g,.72,.79);
    oval(g,0,0,83,74,cream,4);
    switch (s) {
        case Sticker::Paw:
            oval(g,0,10,37,24,ink);
            oval(g,-22,-4,14,19,ink);oval(g,-8,-15,14,20,ink);
            oval(g,9,-15,14,20,ink);oval(g,23,-4,14,19,ink);break;
        case Sticker::Bone: bone(g);break;
        case Sticker::Plane: {
            CGPoint shape[]={{-29,-7},{31,-17},{5,22},{-2,6},{-15,13},{-14,0}};
            polygon(g,shape,6,mint,3.5);line(g,{-14,0},{27,-14},3.5);break;
        }
        case Sticker::Plain: break;
    }
    CGContextRestoreGState(g);
}
void pressPaper(CGContextRef g,int mark) {
    // The folded sheet sits between the keyboard and the paper basket.
    CGContextSaveGState(g);
    CGContextTranslateCTM(g,-28,290);
    if(mark==4 || mark==5){
        CGPoint backing[]={{904,484},{1080,470},{1088,555},{1069,568},{914,586}};
        polygon(g,backing,5,mark==4?0xbc7658:0xb39c7d,5);
    }
    CGPoint page[]={{897,475},{1069,456},{1078,538},{1063,556},{908,576}};
    polygon(g,page,5,mark==5?0xe5d5b2:0xf8edd5,5);
    CGPoint heading[]={{916,499},{1049,485},{1050,497},{917,512}};
    polygon(g,heading,4,mark==5?ink:0x976148,0);
    line(g,{921,529},{975,523},5); line(g,{989,522},{1047,516},5);
    line(g,{923,544},{966,539},4); line(g,{991,536},{1032,532},4);
    CGPoint clip[]={{954,467},{979,464},{983,492},{959,495}};
    polygon(g,clip,4,mark==1?mint:mark==5?ink:0xc75237,4);
    CGContextRestoreGState(g);
}
void basket(CGContextRef g){
    CGContextSaveGState(g);
    CGContextTranslateCTM(g,74,75);
    CGPoint body[]={{1006,672},{1150,672},{1132,790},{1030,790}};
    polygon(g,body,4,mint,7);
    for(int i=1;i<=3;i++)line(g,{1009.+i*34,690},{1025.+i*27,771},5);
    oval(g,1078,674,145,32,0x647b70,7);
    CGContextRestoreGState(g);
}
void ball(CGContextRef g,double x,double y,double angle){
    CGContextSaveGState(g);CGContextTranslateCTM(g,x,y);CGContextRotateCTM(g,angle);
    CGPoint paper[]={{-22,-9},{-10,-23},{13,-20},{24,-5},{18,16},{-3,23},{-21,12}};
    polygon(g,paper,7,cream,5);
    line(g,{-15,-7},{2,2},3);line(g,{2,2},{14,-12},3);line(g,{2,2},{7,15},3);
    CGContextRestoreGState(g);
}
} // namespace

void drawPlay(CGContextRef g,const Pose &p){
    sticker(g,p.sticker);
    if(p.paperMark)pressPaper(g,p.paperMark);
    if(p.round!=Round::Off){
        basket(g);
        if(p.round==Round::Aim) ball(g,809,487,-.25);
        if(p.round==Round::Flight){
            const double t=p.reducedMotion?1.:std::min(1.,p.playAge/.78);
            double end=p.shotHit?1152:1152+p.shotOffset;
            if(!p.shotHit || t<.96)
                ball(g,809+(end-809)*t,487+(p.shotHit?262:366)*t*t-550*t*(1-t),t*3.7);
        }
    }
    double t=p.reducedMotion?.6:std::clamp(p.playAge,0.,2.4);
    if(p.trick==Trick::Pet){
        heart(g,644+t*13,128-std::min(t,1.5)*30,1.32);
        heart(g,716,91-std::min(t,1.5)*19,.75);
    } else if(p.trick==Trick::Bump){
        const double grow=p.reducedMotion?1.:std::min(1.,t*5);
        for (auto dir : {CGPoint{.15,-1},CGPoint{.73,-.70},CGPoint{1.,-.1}}) {
            const CGPoint start={784+dir.x*29,506+dir.y*29};
            line(g,start,{start.x+dir.x*27*grow,start.y+dir.y*27*grow},8);
        }
    } else if(p.trick==Trick::Biscuit){
        double path=p.reducedMotion?1.:std::min(1.,t/.75);
        if(t<.98 || p.reducedMotion){
            CGContextSaveGState(g);CGContextTranslateCTM(g,1148-665*path,607-94*path-480*path*(1-path));
            CGContextRotateCTM(g,-.32+std::sin(path*3.14)*1.6);CGContextScaleCTM(g,1.32,1.32);
            bone(g);CGContextRestoreGState(g);
        } else if(t<1.65){
            for(int i=0;i<3;++i) oval(g,473+i*14,512+std::sin(i*2.)*13+(t-.98)*30,9,8,gold,2);
        }
    }
}
