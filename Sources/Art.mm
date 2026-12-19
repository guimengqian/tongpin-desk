#import "Characters.h"
#import "Art.hpp"
#import <ImageIO/ImageIO.h>
#include <array>

namespace {
constexpr double artPi = 3.141592653589793;
constexpr CGFloat sourceWidth = 1280, sourceHeight = 960;

NSString *poseFrame(const Pose &p) {
    if (p.scene != Scene::Desk) {
        int frame = p.reducedMotion ? 1 : int(std::fmod(std::floor(p.sceneAge*p.sceneRate),8.));
        bool event = p.sceneEvent && (p.scene == Scene::Swim || p.scene == Scene::Snack);
        return [NSString stringWithFormat:@"scene-%s%@-%d",sceneKey(p.scene),event?@"-event":@"",frame];
    }
    NSString *family;
    // A level is a point along the illustrated motion, from relaxed to extended.
    double level;
    const auto wave = [](double radians) { return (1. - std::cos(radians)) * .5; };
    if (p.trick == Trick::Coffee || p.trick == Trick::Nudge) {
        if (p.trick == Trick::Nudge && p.playAge < .36) return @"recoil";
        if (p.trick == Trick::Coffee && p.playAge>=1.85 && p.playAge<2.65) return @"sip";
        return @"reach";
    }
    if (p.round == Round::Aim) return @"bump-2";
    if (p.round == Round::Result) return @"return-4";
    if (p.trick == Trick::Pet) return @"sleep-1";
    if (p.trick == Trick::Biscuit) return p.playAge < .75 ? @"return-4" : @"meeting-2";
    if (p.trick == Trick::Bump || p.round == Round::Flight) {
        double t = p.reducedMotion ? .35 : std::min(1.,p.playAge);
        int n = 1 + std::lround(3*std::sin(artPi*std::min(1.,t/.9)));
        return [NSString stringWithFormat:@"bump-%d",n];
    }
    switch (p.action) {
        case Action::Think:
            family = @"think"; level = p.reducedMotion ? 0 : wave(p.clock * 2.15); break;
        case Action::Type:
            family = @"type"; level = p.reducedMotion ? .75 : wave(p.phase); break;
        case Action::Read:
            family = @"read"; level = p.reducedMotion ? .75 : .48 + .52 * wave(p.clock * 1.6 + p.page / 14.); break;
        case Action::Reference:
            family = @"reference"; level = p.reducedMotion ? 1 : .4 + .6 * wave(p.clock * 4.5); break;
        case Action::Meeting:
            family = @"meeting"; level = p.reducedMotion ? .75 : wave(p.clock * 2.7); break;
        case Action::Rest:
        case Action::Away:
            family = @"sleep"; level = p.reducedMotion ? .75 : .55 + .45 * wave(p.clock * 1.45); break;
        case Action::Return:
            family = @"return"; level = p.reducedMotion ? 1 : std::sin(artPi * std::min(1.,p.clock/1.6)); break;
    }
    NSInteger frame = std::lround(level * 4);
    if (!frame && p.action==Action::Type) frame=1;
    if (!frame && p.action != Action::Rest && p.action != Action::Away) return @"neutral";
    return [NSString stringWithFormat:@"%@-%ld",family,(long)frame];
}

id illustration(NSString *name) {
    static NSURL *resourceRoot;
    static NSCache<NSString *,id> *cache;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSBundle *bundle = NSBundle.mainBundle;
        if ([bundle.bundleURL.pathExtension isEqualToString:@"app"]) {
            resourceRoot = bundle.resourceURL;
        } else {
            // The build-time checker and icon exporter use the same renderer.
            NSURL *root = bundle.executableURL.URLByDeletingLastPathComponent.URLByDeletingLastPathComponent;
            resourceRoot = [root URLByAppendingPathComponent:@"Resources"];
        }
        cache = [NSCache new];
        cache.countLimit = 24;
    });
    NSString *cacheKey=[NSString stringWithFormat:@"%@:%@",BDCharacterID(),name];
    NSURL *directory=[resourceRoot URLByAppendingPathComponent:BDCharacterDirectory()];
    id cached = [cache objectForKey:cacheKey];
    if (cached) return cached;
    NSURL *url = [[directory URLByAppendingPathComponent:name] URLByAppendingPathExtension:@"png"];
    CGImageSourceRef source = CGImageSourceCreateWithURL((__bridge CFURLRef)url,nullptr);
    if (!source) return nil;
    NSDictionary *options = @{(__bridge NSString *)kCGImageSourceShouldCacheImmediately:@YES};
    CGImageRef image = CGImageSourceCreateImageAtIndex(source,0,(__bridge CFDictionaryRef)options);
    CFRelease(source);
    if (!image) return nil;
    id value = CFBridgingRelease(image);
    [cache setObject:value forKey:cacheKey];
    return value;
}

// Normalized screen coordinates follow the four inside corners of the illustrated bezel.
struct Display {
    CGContextRef g;
    CGPoint point(double x, double y) const {
        CGPoint top = {862 + 304*x, 334 - 48*x}, bottom = {862 + 304*x, 510 - 10*x};
        return {top.x + y*(bottom.x-top.x), top.y + y*(bottom.y-top.y)};
    }
    void ink(unsigned rgb) const {
        CGContextSetRGBFillColor(g, ((rgb>>16)&255)/255., ((rgb>>8)&255)/255., (rgb&255)/255., 1);
    }
    void rect(double x, double y, double w, double h, unsigned rgb) const {
        CGPoint pts[] = {point(x,y),point(x+w,y),point(x+w,y+h),point(x,y+h)};
        ink(rgb); CGContextBeginPath(g); CGContextAddLines(g,pts,4); CGContextClosePath(g); CGContextFillPath(g);
    }
    void disc(double x, double y, double rx, double ry, unsigned rgb) const {
        std::array<CGPoint,36> pts;
        for (size_t i=0;i<pts.size();++i) {
            double a=2*artPi*i/pts.size();
            pts[i]=point(x+rx*std::cos(a),y+ry*std::sin(a));
        }
        ink(rgb); CGContextBeginPath(g); CGContextAddLines(g,pts.data(),pts.size()); CGContextClosePath(g); CGContextFillPath(g);
    }
};

constexpr unsigned sage = 0xc6d9d6, dark = 0x54676b, paper = 0xfff8e9, soft = 0xa2b6b7;
void drawScreen(CGContextRef g, const Pose &p) {
    Display s{g};
    if (p.round!=Round::Off) {
        s.rect(0,0,1,1,dark);
        for(int i=0;i<3;++i){
            double x=.21+.29*i;
            if(i<p.shotCount){
                if(p.hitMask & (1u<<i)){
                    s.disc(x,.48,.092,.11,paper);
                    s.disc(x,.48,.044,.055,dark);
                }else{
                    s.rect(x-.073,.455,.146,.05,0xe9ab89);
                }
            }else{
                s.disc(x,.48,.035,.045,sage);
            }
            if(i==p.shotCount && p.round==Round::Aim)s.rect(x-.088,.70,.176,.044,paper);
        }
        return;
    }
    if (p.action==Action::Think || p.action==Action::Return) return;
    if (p.action==Action::Rest || p.action==Action::Away) {
        constexpr unsigned night = 0x58677a;
        s.rect(0,0,1,1,night);
        s.disc(.50,.48,.15,.18,paper); s.disc(.55,.42,.14,.17,night);
        s.disc(.69,.34,.018,.023,paper);
        return;
    }
    s.rect(0,0,1,1,sage);
    if (p.gathering && (p.action==Action::Type || p.action==Action::Read)) {
        constexpr unsigned rust=0x995741;
        s.rect(.08,.09,.84,.83,paper);
        s.rect(.16,.18,.68,.095,rust);
        s.rect(.16,.31,.68,.024,dark);
        s.rect(.16,.42,.28,.22,p.action==Action::Type ? sage : rust);
        s.rect(.16,.70,.28,.045,dark);
        double shift=p.action==Action::Read ? p.page/360. : 0.;
        for(int i=0;i<3;++i) s.rect(.52,.46+.13*i-shift,i==1?.23:.31,.045,dark);
        double length=p.action==Action::Type ? .05+.24*p.typingProgress/24. : .21;
        s.rect(.52,.81-shift,length,.045,rust);
    } else if (p.action==Action::Type) {
        s.rect(.12,.13,.76,.76,paper);
        s.rect(.12,.13,.76,.12,dark);
        s.rect(.21,.37,.55,.055,soft); s.rect(.21,.50,.39,.055,soft);
        double length=.09+std::fmod(p.typingProgress,24.)/24.*.45;
        s.rect(.21,.65,length,.065,dark); s.rect(.23+length,.63,.028,.12,dark);
    } else if (p.action==Action::Read) {
        s.rect(.22,.07,.56,.85,paper);
        // Clip each line at the page margins as the user scrolls.
        for (int i=-1;i<6;i++) {
            double y=.19+.16*i-p.page/100.;
            double top=std::max(.17,y), bottom=std::min(.84,y+.06);
            if (bottom>top) s.rect(.29,top,i%2==0 ? .35 : .28,bottom-top,dark);
        }
    } else if (p.action==Action::Reference) {
        s.rect(.065,.14,.43,.70,paper); s.rect(.065,.14,.43,.15,dark);
        s.rect(.54,.23,.39,.63,0xe9cb9e); s.rect(.54,.23,.39,.14,0x9c7657);
        s.rect(.12,.41,.26,.06,soft); s.rect(.12,.55,.19,.06,soft); s.rect(.60,.50,.25,.06,0x9c7657);
    } else if (p.action==Action::Meeting) {
        s.rect(.06,.17,.42,.61,paper); s.rect(.52,.17,.42,.61,0xe9cb9e);
        for (double x : {.27,.73}) {
            s.disc(x,.39,.076,.09,dark);
            s.disc(x,.61,.13,.085,dark);
        }
        s.rect(.37,.83,.26,.055,dark);
    }
}
} // namespace

void Pose::advance(Action next,double keySpeed,double dt,unsigned keyDelta,unsigned scrollDelta,bool reduce) {
    dt=std::clamp(dt,0.,.3);
    if (next!=action) {clock=0;phase=artPi/2;}
    action=next;
    reducedMotion=reduce;
    if (!reduce) {
        clock+=dt;
        phase=std::fmod(phase+dt*(6.+std::min(keySpeed,12.)*1.15),2*artPi);
    }
    typingProgress=std::fmod(typingProgress+keyDelta,24.);
    page=std::fmod(page+scrollDelta*.95,32.);
}

void drawDesk(CGContextRef g,const Pose &input) {
    Pose p=input;
    if (p.caughtAge >= 0) {
        p.action=Action::Type; p.phase=p.caughtAge*15.;
        p.typingProgress=p.reducedMotion?10.:std::floor(p.caughtAge*9.);
        p.gathering=false;
    }
    // Idle beats can show the dog getting a head start. Real typing, reading,
    // switching references and meetings always drive the corresponding scene.
    if (p.workAge>=0 && (p.action==Action::Think || p.action==Action::Rest ||
                         p.action==Action::Away || p.action==Action::Return)) {
        p.action=Action::Type;
        p.phase=p.workAge*12.;
        p.typingProgress=p.reducedMotion?10.:std::floor(p.workAge*7.);
        p.gathering=false;
    }
    id frame = illustration(poseFrame(p));
    if (!frame) frame = illustration(@"neutral");
    if (!frame) return;
    CGContextSaveGState(g);
    CGContextScaleCTM(g,artWidth/sourceWidth,artHeight/sourceHeight);
    CGContextSaveGState(g);
    CGContextTranslateCTM(g,0,sourceHeight); CGContextScaleCTM(g,1,-1);
    CGContextSetInterpolationQuality(g,kCGInterpolationHigh);
    CGContextDrawImage(g,CGRectMake(0,0,sourceWidth,sourceHeight),(__bridge CGImageRef)frame);
    CGContextRestoreGState(g);
    if (p.scene==Scene::Desk || p.scene==Scene::Slack || p.scene==Scene::Meltdown) drawScreen(g,p);
    if (p.scene==Scene::Desk && p.keyboardSync) {
        // Own input feedback projected onto the workstation keyboard, in master coordinates.
        CGFloat red=((p.keyboardAccent>>16)&255)/255.,green=((p.keyboardAccent>>8)&255)/255.,blue=(p.keyboardAccent&255)/255.;
        for(int row=0;row<3;row++)for(int col=0;col<11;col++) {
            double x=265+col*37+row*8,y=781+row*18;
            bool lit=p.keyAge<.22 && ((p.keyCode%33)==row*11+col || (!row&&p.action==Action::Type&&col==int(p.typingProgress)%11));
            CGContextSetRGBFillColor(g,lit?red:.96,lit?green:.94,lit?blue:.88,lit?.96:.22);
            CGPathRef path=CGPathCreateWithRoundedRect(CGRectMake(x,y,30,12),3,3,nullptr);CGContextAddPath(g,path);CGContextFillPath(g);CGPathRelease(path);
        }
        Display screen{g};
        screen.disc(.5+p.cursorX*.34,.5+p.cursorY*.3,.02,.035,p.leftMouse||p.rightMouse?p.keyboardAccent:0x716356);
    }
    if (p.scene==Scene::Desk) {
        drawWorkProps(g,p);
        drawPlay(g,p);
    }
    CGContextRestoreGState(g);
}

NSBitmapImageRep *deskBitmap(int width,const Pose &p){
    int height=(int)std::lround(width*artHeight/artWidth);
    NSBitmapImageRep *rep=[[NSBitmapImageRep alloc] initWithBitmapDataPlanes:nil pixelsWide:width pixelsHigh:height bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:width*4 bitsPerPixel:32];
    NSGraphicsContext *gc=[NSGraphicsContext graphicsContextWithBitmapImageRep:rep];
    CGContextRef g=gc.CGContext;CGContextSaveGState(g);CGContextTranslateCTM(g,0,height);
    CGContextScaleCTM(g,width/artWidth,-height/artHeight);drawDesk(g,p);CGContextRestoreGState(g);
    return rep;
}

bool deskHitAt(const Pose &pose,NSBitmapImageRep *mask,NSPoint artPoint) {
    if (!mask || artPoint.x<0 || artPoint.y<0 || artPoint.x>=1280 || artPoint.y>=960) return false;
    NSInteger x=artPoint.x/1280*mask.pixelsWide,y=artPoint.y/960*mask.pixelsHigh;
    if (mask.bitmapData[y*mask.bytesPerRow+x*4+3]>50) return true;
    if (pose.scene!=Scene::Desk) return false;
    if (NSPointInRect(artPoint,coffeeHitArea())) return true;
    if (pose.paperMark && NSPointInRect(artPoint,pressPaperHitArea())) return true;
    return pose.round!=Round::Off && NSPointInRect(artPoint,NSMakeRect(1070,725,168,150));
}
