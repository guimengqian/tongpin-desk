#import "Art.hpp"
#import "Characters.h"
#import "Commands.h"
#import "Signals.hpp"
#import "PressCopy.h"
#include <cassert>
#include <unistd.h>

static void checkRhythm(){
    Rhythm r;Sample s={20,10,0,20,10,0};
    assert(r.update(s,100)==Action::Think);
    s.keys++;s.keyAge=.02;assert(r.update(s,100.1)==Action::Type);
    assert(r.update(s,101.1)==Action::Think);
    s.scrolls+=3;s.scrollAge=.01;assert(r.update(s,101.4)==Action::Read);
    s.keys+=1;s.keyAge=.01;assert(r.update(s,101.8)==Action::Type);
    r.applicationChanged(105);r.applicationChanged(106);
    assert(r.update(s,106.6)==Action::Reference);
    assert(r.update(s,108.1)==Action::Think);
    r.context=Context::Review;assert(r.update(s,109)==Action::Read);
    r.context=Context::Meeting;s.keys++;assert(r.update(s,110)==Action::Meeting);
    r.context=Context::Rest;assert(r.update(s,111)==Action::Rest);
    r.context=Context::Auto;s.idleAge=181;assert(r.update(s,291)==Action::Away);
    s.idleAge=.2;assert(r.update(s,292)==Action::Return);
    assert(r.update(s,294)==Action::Think);
    s.keys+=4;s.keyAge=.01;s.scrolls++;s.scrollAge=.04;assert(r.update(s,295)==Action::Type);
    Pose p;p.advance(Action::Type,6,.05,3,0,false);assert(p.action==Action::Type&&p.phase>0&&p.typingProgress==3);
    p.advance(Action::Read,0,.05,0,4,true);assert(p.reducedMotion&&p.action==Action::Read&&p.page>0);
}
static void command(NSString *s,Context ctx,int minutes){
    auto r=understand(s);
    if(!r||r->context!=ctx||r->minutes!=minutes){fprintf(stderr,"command failed: %s\n",s.UTF8String);abort();}
}
static void checkCommands(){
    command(@"接下来我要看半小时材料",Context::Review,30);command(@"审方案20分钟",Context::Review,20);
    command(@"陪我校对稿子二十五分钟",Context::Review,25);command(@"我要写稿一小时",Context::Write,60);
    command(@"开个会45分钟",Context::Meeting,45);command(@"休息十分钟",Context::Rest,10);
    command(@"恢复自动跟随",Context::Auto,0);command(@"会议结束",Context::Auto,0);
    assert(!understand(@"今天吃什么"));assert(!understand(@"不开会"));assert(!understand(@"开会999小时"));
}
static void checkIllustration(){
    const int width=300;
    NSBitmapImageRep *base=deskBitmap(width,Pose{});
    auto pixel=[](NSBitmapImageRep *im,int x,int y) {
        return im.bitmapData + y*im.bytesPerRow + 4*x;
    };
    assert(base.pixelsHigh==225);
    assert(pixel(base,4,5)[3]==0 && pixel(base,199,216)[3]==0);
    assert(pixel(base,105,72)[3]>245 && pixel(base,123,156)[3]>245);
    // Check both the dog and the screen, at the backing size of the small pet.
    for(Action a : {Action::Type,Action::Read,Action::Reference,Action::Meeting,Action::Rest,Action::Away,Action::Return}){
        Pose pose;pose.advance(a,6,.1,4,3,true);
        NSBitmapImageRep *other=deskBitmap(width,pose);
        auto changes=[&](int left,int top,int right,int bottom){
            int count=0;
            for(int y=top;y<bottom;y++)for(int x=left;x<right;x++){
                auto before=pixel(base,x,y), after=pixel(other,x,y);
                if(abs(before[0]-after[0])+abs(before[1]-after[1])+abs(before[2]-after[2])>70)++count;
            }
            return count;
        };
        assert(changes(57,29,176,113)>65);
        if(a!=Action::Return) assert(changes(204,78,271,116)>100);
        assert(changes(239,128,289,164)==0); // Laptop stays on the desk.
    }
}
static void checkPlay(){
    Play p;
    assert(p.collection.owns(Sticker::Plain) && !p.collection.owns(Sticker::Paw));
    assert(p.react(Trick::Pet,0));
    assert(!p.react(Trick::Bump,.1));
    assert(p.react(Trick::Bump,.5) && p.collection.owns(Sticker::Paw));
    for(int n=0;n<3;++n){
        assert(p.react(Trick::Biscuit,1+n));
        assert(p.collection.biscuits==n+1 && p.collection.owns(Sticker::Bone)==(n==2));
    }
    p.update(6);assert(p.trick==Trick::None);
    p.start(10);assert(p.trick==Trick::None && p.round==Round::Aim);
    assert(p.power(10)==0 && std::abs(p.power(11.2)-1)<1e-6);
    assert(!p.react(Trick::Pet,10.1));
    assert(p.shoot(0,11) && !p.hit && p.shotOffset<0);
    assert(!p.shoot(1,11.2));
    p.update(12.2);assert(p.round==Round::Aim && p.shots==1);
    assert(p.shoot(1,12.3) && !p.hit && p.shotOffset>0);
    p.update(13.5);
    assert(p.shoot(p.center(),14));
    p.update(15.1);assert(p.round==Round::Result && p.collection.best==1 && p.hitMask==4);
    p.update(19);assert(p.round==Round::Off);
    p.start(20);
    for(int n=0;n<3;++n){
        assert(p.shoot(p.center(),21+2*n) && p.hit && p.shotOffset==0);
        p.update(22.1+2*n);
    }
    assert(p.collection.owns(Sticker::Plane) && p.collection.best==3 && p.hitMask==7);
    p.clear();p.start(30);p.update(56);
    assert(p.round==Round::Off && p.collection.best==3);
}

static void checkWorkTricks(){
    Play p;
    assert(p.react(Trick::Nudge,10));
    assert(!p.react(Trick::Nudge,11));
    p.update(11.6);
    assert(p.trick==Trick::None && p.workAge(11.6)>=0);
    assert(p.react(Trick::Coffee,12) && p.workAge(12)<0);
    assert(!p.react(Trick::Coffee,13.5) && !p.react(Trick::Nudge,14.7));
    p.update(15.84);assert(p.trick==Trick::Coffee);
    p.update(15.86);assert(p.trick==Trick::None && p.workAge(16)>0);
    assert(p.workAge(20.86)<0);
    assert(p.react(Trick::Coffee,21));p.update(25);p.start(25.1);
    assert(p.workAge(25.1)<0 && !p.react(Trick::Coffee,27));
    p.clear();assert(p.react(Trick::Nudge,28));p.clear();
    p.update(32);assert(p.workAge(32)<0 && p.collection.biscuits==0);
}

static int changedPixels(NSBitmapImageRep *a,NSBitmapImageRep *b,NSRect area){
    int total=0;
    for(int y=NSMinY(area);y<NSMaxY(area);++y)for(int x=NSMinX(area);x<NSMaxX(area);++x){
        auto left=a.bitmapData+a.bytesPerRow*y+x*4,right=b.bitmapData+b.bytesPerRow*y+x*4;
        if(abs(left[3]-right[3])+abs(left[0]-right[0])+abs(left[1]-right[1])>75)++total;
    }
    return total;
}
static void checkPlayArt(){
    // The default 150-point desk on a Retina screen. Check each actual click target.
    NSBitmapImageRep *base=deskBitmap(300,Pose{});
    for(Trick trick : {Trick::Pet,Trick::Bump,Trick::Biscuit}){
        Pose p;p.trick=trick;p.playAge=.4;
        NSRect area=trick==Trick::Pet?NSMakeRect(144,13,31,25):
                    trick==Trick::Bump?NSMakeRect(176,99,24,26):NSMakeRect(174,92,28,20);
        assert(changedPixels(base,deskBitmap(300,p),area)>25);
    }
    for(Sticker sticker : {Sticker::Paw,Sticker::Bone,Sticker::Plane}){
        Pose p;p.sticker=sticker;
        assert(changedPixels(base,deskBitmap(300,p),NSMakeRect(260,130,18,19))>45);
    }
    Pose aim;aim.round=Round::Aim;
    assert(changedPixels(base,deskBitmap(300,aim),NSMakeRect(251,169,38,35))>200);
}
static void checkWorkArt(){
    for(int w : {116,150,300}){
        double k=w/1280.;
        NSRect forepaw=NSMakeRect(652*k,558*k,169*k,155*k);
        NSRect mouth=NSMakeRect(464*k,473*k,128*k,100*k);
        NSRect cup=NSMakeRect(818*k,652*k,107*k,95*k);
        NSRect ear=NSMakeRect(632*k,362*k,107*k,130*k);
        NSRect full=NSMakeRect(0,0,w,std::floor(w*.75));
        Pose p; p.reducedMotion=true;
        auto base=deskBitmap(w,p);
        p.trick=Trick::Coffee;p.playAge=.65;
        auto reach=deskBitmap(w,p);
        p.playAge=2.15;auto sip=deskBitmap(w,p);
        assert(changedPixels(base,reach,forepaw)>9);
        assert(changedPixels(reach,sip,mouth)>20 && changedPixels(reach,sip,cup)>18);
        p.playAge=3.70;auto back=deskBitmap(w,p);
        assert(changedPixels(base,back,cup)==0);
        p.trick=Trick::Nudge;p.playAge=.15;auto recoil=deskBitmap(w,p);
        p.playAge=.91;assert(changedPixels(recoil,deskBitmap(w,p),ear)>12);
        p.trick=Trick::None;p.workAge=.9;
        auto work=deskBitmap(w,p);
        assert(changedPixels(base,work,NSMakeRect(865*k,335*k,280*k,163*k))>60);
        for(auto action : {Action::Read,Action::Meeting,Action::Reference,Action::Type}){
            p.action=action;p.workAge=1.;
            auto live=deskBitmap(w,p);p.workAge=-1;
            assert(changedPixels(live,deskBitmap(w,p),full)==0);
        }
    }
}

static void checkPress() {
    Press press;
    assert(!press.assignPartner() && !press.publish(Edition::Voices));
    assert(press.start() && !press.start());
    double now=100.;
    auto work=[&](bool type,int ticks) {
        for(int i=0;i<ticks;++i) {
            now+=.125;
            press.observe(now,.125,type && i%4==0,0,!type && i%12==0,0);
        }
    };
    press.observe(now,.125,true,0,false,0);
    now+=30;
    assert(!press.observe(now,30,true,0,false,0));
    assert(!press.observe(now+.125,.125,false,0,false,0));
    assert(press.issues[0].voices==.125 && press.issues[0].records==0);
    press.interrupt();
    // When inputs coincide, the newest one wins; a tick never earns both leads.
    press.observe(now,.125,true,.05,true,.01); assert(press.issues[0].records==.125);
    for(int i=0;i<3;++i) {
        if(i) assert(press.start());
        work(true,98);
        assert(press.issues[i].evidence()==1 && !press.publish(Edition::Both));
        if(i==0) assert(press.assignPartner());
        assert(press.issues[i].partner==Edition::Records && !press.assignPartner());
        press.interrupt(); double previous=press.issues[i].records;
        assert(!press.observe(now+.125,.125,false,0,false,0) && press.issues[i].records==previous);
        work(true,100);
        assert(press.issues[i].evidence()==3 && press.publish(Edition(i+1)));
        assert(!press.publish(Edition::Records) && !press.assignPartner());
    }
    assert(press.current()==3 && !press.start());
    Press reader;
    assert(reader.start());
    for(int i=0;i<104;++i) reader.observe(i*.125,.125,false,0,i%8==0,0);
    assert(reader.issues[0].evidence()==2 && !reader.publish(Edition::Voices));
    assert(reader.assignPartner() && reader.issues[0].partner==Edition::Voices);
    assert(reader.publish(Edition::Records) && reader.current()==1);
    assert(reader.start() && reader.issues[1].voices==0 && reader.issues[1].records==0);
    NSMutableSet *endings=[NSMutableSet set];
    for(Edition previous : {Edition::Voices,Edition::Records,Edition::Both}) {
        Story final=storyFor(2,previous);
        for(Edition e : {Edition::Voices,Edition::Records,Edition::Both}) [endings addObject:final.aftermath(e)];
    }
    assert(endings.count==9);
    for(int width : {116,150}) {
        Pose pose;pose.advance(Action::Type,6,.1,3,0,true);
        NSBitmapImageRep *before=deskBitmap(width,pose);
        pose.paperMark=2;pose.gathering=true;
        NSBitmapImageRep *after=deskBitmap(width,pose);
        double k=width/1280.;
        NSRect paper=pressPaperHitArea();
        assert(changedPixels(before,after,NSMakeRect(NSMinX(paper)*k,NSMinY(paper)*k,NSWidth(paper)*k,NSHeight(paper)*k))>65);
        assert(changedPixels(before,after,NSMakeRect(865*k,335*k,280*k,163*k))>60);
    }
}

static void checkScenes() {
    Scenes s;
    s.select(Scene::Disco,10);
    assert(s.tap(11)==SceneResponse::Faster && s.rate(11)==10.);
    assert(s.tap(12)==SceneResponse::Slower && s.rate(12)==5.);
    s.select(Scene::Swim,20);
    assert(s.tap(20)==SceneResponse::Splash && s.eventActive(21));
    assert(!s.eventActive(21.8) && s.visible(22)==Scene::Swim);
    s.select(Scene::Slack,30);
    assert(s.tap(30)==SceneResponse::Caught && s.visible(31)==Scene::Desk);
    assert(s.tap(31)==SceneResponse::Caught && s.eventUntil==34.);
    assert(s.visible(34)==Scene::Slack && !s.caught(34));
    s.select(Scene::Lounge,40);
    assert(s.rate(40)==2. && s.tap(40)==SceneResponse::Rock && s.rate(40)==8.);
    assert(s.rate(42.5)==2.);
    s.select(Scene::Snack,50);
    assert(s.tap(50)==SceneResponse::Bite && s.bites==1);
    assert(s.tap(51)==SceneResponse::Bite && s.bites==2);
    s.select(Scene::Meltdown,60);
    assert(s.tap(60)==SceneResponse::Coffee && s.selected==Scene::Desk);
    s.select(Scene::Fight,70);
    assert(s.rate(70)==4. && s.tap(71)==SceneResponse::Scuffle && s.rate(71)==10.);
    assert(s.age(71)==0. && s.eventActive(72.99) && s.rate(73)==4.);
    assert(s.tap(74)==SceneResponse::Scuffle && s.tap(75)==SceneResponse::Scuffle);
    assert(s.eventUntil==77. && s.rate(77)==4. && s.visible(77)==Scene::Fight);
    s.select(Scene::Desk,76);
    assert(!s.eventActive(76));
    s.tour(100);
    assert(!s.update(119.9) && s.update(120) && s.selected==Scene::Swim);
    assert(s.update(220) && s.selected==Scene::Fight && s.nextScene==240.);
    assert(s.update(240) && s.selected==Scene::Disco && s.nextScene==260.);
    assert(s.update(400) && s.selected==Scene::Swim && s.nextScene==420.);
    s.select(Scene::Slack,401);
    assert(!s.touring && !s.update(900));
    s.select(Scene::Desk,222);
    assert(s.tap(222)==SceneResponse::None);
    // Entertainment never changes the real typing/reading/meeting state.
    Pose live;live.scene=Scene::Disco;
    live.advance(Action::Read,0,.1,0,3,false);
    assert(live.scene==Scene::Disco && live.action==Action::Read && live.page>0);

    NSMutableSet *fingerprints=[NSMutableSet set];
    for(Scene scene : {Scene::Disco,Scene::Swim,Scene::Slack,Scene::Lounge,Scene::Snack,Scene::Meltdown,Scene::Fight}) {
        for(int width : {150,300}) {
            Pose pose;pose.scene=scene;pose.sceneRate=4;
            NSRect full=NSMakeRect(0,0,width,lround(width*.75));
            auto first=deskBitmap(width,pose);
            assert(changedPixels(first,deskBitmap(width,Pose{}),full)>400);
            for(int i=0;i<8;++i) {
                pose.sceneAge=i*.25;
                auto frame=deskBitmap(width,pose);
                // Every shipped pose must render, not silently fall back to the desk.
                NSString *asset=[NSString stringWithFormat:@"Resources/DeskArt/scene-%s-%d.png",sceneKey(scene),i];
                assert([NSFileManager.defaultManager fileExistsAtPath:asset]);
                [fingerprints addObject:[NSData dataWithBytes:frame.bitmapData length:frame.bytesPerRow*frame.pixelsHigh]];
                assert(!deskHitAt(pose,frame,NSMakePoint(10,10)));
                assert(deskHitAt(pose,frame,NSMakePoint(600,390)));
                if(i==2)assert(changedPixels(first,frame,full)>15);
            }
            if(scene==Scene::Swim || scene==Scene::Snack) {
                pose.sceneAge=0;pose.sceneEvent=true;
                assert(changedPixels(first,deskBitmap(width,pose),full)>20);
            }
            pose.sceneEvent=false;pose.reducedMotion=true;pose.sceneAge=0;
            auto still=deskBitmap(width,pose);
            pose.sceneAge=100;
            assert(changedPixels(still,deskBitmap(width,pose),full)==0);
        }
    }
    assert(fingerprints.count>=56);
    // Switching to a small scene must not leave the old desk's click rectangles.
    Pose swim;swim.scene=Scene::Swim;
    auto mask=deskBitmap(180,swim);
    assert(!deskHitAt(swim,mask,NSMakePoint(1150,330)));
    assert(!deskHitAt(swim,mask,NSMakePoint(1200,920)));
    Pose caught;caught.caughtAge=1.;caught.action=Action::Away;
    auto busy=deskBitmap(150,caught);caught.caughtAge=-1;
    assert(changedPixels(busy,deskBitmap(150,caught),NSMakeRect(0,0,150,113))>100);
}

static void writePNG(NSString *path,int width,const Pose &p){
    NSBitmapImageRep *rep=deskBitmap(width,p);
    assert([[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:path atomically:YES]);
}
static void checkCharacters(NSString *folder) {
    Pose idle;NSBitmapImageRep *original=deskBitmap(150,idle);NSBitmapImageRep *prior=original;
    for(NSDictionary *character in BDCharacters()) {
        NSString *identifier=character[@"id"];assert(BDSelectCharacter(identifier));
        NSString *directory=[@"Resources" stringByAppendingPathComponent:BDCharacterDirectory()];
        NSArray *files=[NSFileManager.defaultManager contentsOfDirectoryAtPath:directory error:nil];assert(files.count>=100);
        for(int i=0;i<8;++i)assert(([NSFileManager.defaultManager fileExistsAtPath:[directory stringByAppendingPathComponent:[NSString stringWithFormat:@"scene-fight-%d.png",i]]]));
        NSBitmapImageRep *current=deskBitmap(150,idle);
        if(![identifier isEqual:@"dong"])assert(changedPixels(prior,current,NSMakeRect(0,0,150,113))>200);prior=current;
        for(int width:{90,150,450,480}) {
            Pose type;type.action=Action::Type;type.phase=3.14;
            assert(changedPixels(deskBitmap(width,idle),deskBitmap(width,type),NSMakeRect(0,0,width,width*.75))>20);
            if(folder) {
                writePNG([folder stringByAppendingPathComponent:[NSString stringWithFormat:@"%@-work-%d.png",identifier,width]],width,idle);
                writePNG([folder stringByAppendingPathComponent:[NSString stringWithFormat:@"%@-typing-%d.png",identifier,width]],width,type);
            }
            for(double age:{.6,2.1,3.3}){Pose coffee;coffee.trick=Trick::Coffee;coffee.playAge=age;assert(changedPixels(deskBitmap(width,idle),deskBitmap(width,coffee),NSMakeRect(0,0,width,width*.75))>20);if(folder)writePNG([folder stringByAppendingPathComponent:[NSString stringWithFormat:@"%@-coffee-%.1f-%d.png",identifier,age,width]],width,coffee);}
            for(Scene scene:{Scene::Disco,Scene::Swim,Scene::Slack,Scene::Lounge,Scene::Snack,Scene::Meltdown,Scene::Fight}) {
                Pose a;a.scene=scene;a.sceneAge=0;Pose b=a;b.sceneAge=.5;
                assert(changedPixels(deskBitmap(width,a),deskBitmap(width,b),NSMakeRect(0,0,width,width*.75))>10);
                if(folder)writePNG([folder stringByAppendingPathComponent:[NSString stringWithFormat:@"%@-%s-%d.png",identifier,sceneKey(scene),width]],width,b);
            }
        }
    }
    assert(!BDSelectCharacter(@"missing")&&[BDCharacterID() isEqual:@"usagi"]);assert(BDSelectCharacter(@"dong"));assert(changedPixels(original,deskBitmap(150,idle),NSMakeRect(0,0,150,113))==0);
}
int main(int argc,const char **argv){@autoreleasepool{
    checkRhythm();checkCommands();checkIllustration();checkPlay();checkPlayArt();checkWorkTricks();checkWorkArt();checkPress();checkScenes();
    checkCharacters(argc>2&&!strcmp(argv[1],"characters")?[NSString stringWithUTF8String:argv[2]]:nil);
    if(argc>2 && !strcmp(argv[1],"scenes")) {
        NSString *folder=[NSString stringWithUTF8String:argv[2]];
        for(Scene scene : {Scene::Disco,Scene::Swim,Scene::Slack,Scene::Lounge,Scene::Snack,Scene::Meltdown,Scene::Fight}) {
            for(int width : {150,480})for(int i=0;i<8;++i) {
                Pose p;p.scene=scene;p.sceneRate=4;p.sceneAge=i*.25;
                NSString *name=[NSString stringWithFormat:@"%s-%d-%d.png",sceneKey(scene),width,i];
                writePNG([folder stringByAppendingPathComponent:name],width,p);
                if(scene==Scene::Swim || scene==Scene::Snack) {
                    p.sceneEvent=true;
                    name=[NSString stringWithFormat:@"%s-event-%d-%d.png",sceneKey(scene),width,i];
                    writePNG([folder stringByAppendingPathComponent:name],width,p);
                }
            }
        }
    }else if(argc>2 && !strcmp(argv[1],"frames")){
        NSString *folder=[NSString stringWithUTF8String:argv[2]];Pose p;int frame=0;
        for(Action action:{Action::Think,Action::Type,Action::Read,Action::Reference,Action::Meeting,Action::Rest,Action::Return}){
            for(int i=0;i<14;i++,frame++){
                p.advance(action,6,.1,action==Action::Type&&i%2==0?1:0,action==Action::Read?3:0,false);
                writePNG([folder stringByAppendingPathComponent:[NSString stringWithFormat:@"%03d.png",frame]],480,p);
            }
        }
    }else if(argc>2 && !strcmp(argv[1],"icons")){
        NSString *folder=[NSString stringWithUTF8String:argv[2]];
        for(int n:{16,32,128,256,512})for(int scale:{1,2}){
            int size=n*scale;
            NSBitmapImageRep *rep=[[NSBitmapImageRep alloc] initWithBitmapDataPlanes:nil pixelsWide:size pixelsHigh:size bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:size*4 bitsPerPixel:32];
            CGContextRef g=[NSGraphicsContext graphicsContextWithBitmapImageRep:rep].CGContext;
            CGContextScaleCTM(g,size/128.,size/128.);
            CGPathRef bg=CGPathCreateWithRoundedRect(CGRectMake(5,5,118,118),26,26,nullptr);
            CGContextAddPath(g,bg);CGContextSetRGBFillColor(g,.97,.94,.88,1);CGContextFillPath(g);
            CGContextAddPath(g,bg);CGContextClip(g);CGPathRelease(bg);
            NSImage *portrait=[[NSImage alloc] initWithContentsOfFile:@"Resources/DongArt/portrait.png"];
            CGImageRef dog=[portrait CGImageForProposedRect:nullptr context:nil hints:nil];
            assert(dog);
            CGContextDrawImage(g,CGRectMake(9,9,110,110),dog);
            NSString *file=[NSString stringWithFormat:@"icon_%dx%d%@.png",n,n,scale==2?@"@2x":@""];
            assert([[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:[folder stringByAppendingPathComponent:file] atomically:YES]);
        }
    }else if(argc>1&&!strcmp(argv[1],"observe")){
        Rhythm r;Action prev=Action::Away;
        int duration=argc>2?std::clamp(atoi(argv[2]),1,60):10;
        for(int i=0;i<duration*10;i++){
            Sample s=currentSample();Action a=r.update(s,NSProcessInfo.processInfo.systemUptime);
            if(prev!=a){printf("%.1fs %s\n",i*.1,actionName(a).UTF8String);fflush(stdout);prev=a;}
            usleep(100000);
        }
    }
    puts("Rhythm, play, work gestures, press branches, seven scenes, scene interactions, reduced motion and transparent input checks passed.");
}}

