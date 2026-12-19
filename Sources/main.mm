#import "Art.hpp"
#import "Commands.h"
#import "Signals.hpp"
#import "PlayHUD.h"
#import "PressDesk.h"
#import "TaskPanel.h"
#import "DeskInput.h"
#import "Characters.h"
#import "VisitPanel.h"
#import "CoWorkDesk.h"

static NSString *const keyboardModeKey=@"BeagleDesk.KeyboardMode";
static double uptime(){return NSProcessInfo.processInfo.systemUptime;}

static constexpr CGFloat defaultDeskWidth=150, minDeskWidth=90, maxDeskWidth=450;

@interface DeskPanel : NSPanel
@end
@implementation DeskPanel
- (BOOL)canBecomeKeyWindow {return NO;}
- (BOOL)canBecomeMainWindow {return NO;}
@end

@interface DeskView : NSView
@property(nonatomic) Pose pose;
@property(nonatomic,copy) void (^dragFinished)(void);
@property(nonatomic,copy) void (^rightClick)(NSEvent *);
@property(nonatomic,copy) void (^tapped)(NSPoint artPoint);
@property(nonatomic,copy) void (^zoom)(CGFloat factor, NSPoint screenPoint, NSPoint fraction);
@property(nonatomic) BOOL pressed;
@property(nonatomic) BOOL meetingCovered;
@property(nonatomic) BOOL zooming;
- (void)recoverPointerAt:(double)now inside:(BOOL)inside buttons:(NSUInteger)buttons;
@end
@implementation DeskView {
    NSPoint _downScreen, _downOrigin;
    BOOL _dragging;
    NSPoint _zoomFraction;
    double _lastZoomAt;
}
- (BOOL)isFlipped {return YES;}
- (BOOL)isOpaque {return NO;}
- (BOOL)acceptsFirstMouse:(NSEvent *)event {return YES;}
- (void)drawRect:(NSRect)dirty {
    if(_meetingCovered){CGContextClearRect(NSGraphicsContext.currentContext.CGContext,self.bounds);return;}
    CGContextRef g=NSGraphicsContext.currentContext.CGContext;
    CGContextClearRect(g,self.bounds);CGContextSaveGState(g);
    CGContextScaleCTM(g,self.bounds.size.width/artWidth,self.bounds.size.height/artHeight);
    drawDesk(g,_pose);CGContextRestoreGState(g);
}
- (void)mouseDown:(NSEvent *)e {
    self.zooming=NO;
    self.pressed=YES;
    _dragging=NO;
    _downScreen=[self.window convertPointToScreen:e.locationInWindow];
    _downOrigin=self.window.frame.origin;
}
- (void)mouseDragged:(NSEvent *)e {
    if(!self.pressed)return;
    NSPoint pt=[self.window convertPointToScreen:e.locationInWindow];
    double dx=pt.x-_downScreen.x,dy=pt.y-_downScreen.y;
    if(!_dragging && hypot(dx,dy)<3.5)return;
    _dragging=YES;
    [self.window setFrameOrigin:NSMakePoint(_downOrigin.x+dx,_downOrigin.y+dy)];
}
- (void)mouseUp:(NSEvent *)e {
    if(!self.pressed)return;
    self.pressed=NO;
    if(_dragging){
        _dragging=NO;
        if(self.dragFinished)self.dragFinished();
        return;
    }
    NSPoint pt=[self convertPoint:e.locationInWindow fromView:nil];
    if(self.tapped && NSPointInRect(pt,self.bounds))
        self.tapped(NSMakePoint(pt.x*1280/NSWidth(self.bounds),pt.y*960/NSHeight(self.bounds)));
}
- (void)rightMouseDown:(NSEvent *)e {if(self.rightClick)self.rightClick(e);}
- (void)recoverPointerAt:(double)now inside:(BOOL)inside buttons:(NSUInteger)buttons {
    // Mouse-up and gesture-end events can be lost when a window moves/resizes.
    // Release stale tracking so transparent pixels become click-through again.
    if(self.pressed && !(buttons & 1)) {
        BOOL dragged=_dragging;
        self.pressed=NO;_dragging=NO;
        if(dragged && self.dragFinished)self.dragFinished();
    }
    if(self.zooming && (!inside || now-_lastZoomAt>.4))self.zooming=NO;
}
- (void)zoomWithEvent:(NSEvent *)event factor:(CGFloat)factor {
    if(self.pressed || !self.zoom)return;
    NSEventPhase phase=event.phase;
    if(phase & NSEventPhaseCancelled){self.zooming=NO;return;}
    _lastZoomAt=uptime();
    NSPoint local=event.locationInWindow;
    if(!self.zooming || (phase & NSEventPhaseBegan)){
        NSRect frame=self.window.frame;
        _zoomFraction=NSMakePoint(local.x/NSWidth(frame),local.y/NSHeight(frame));
    }
    self.zooming=(phase & (NSEventPhaseBegan|NSEventPhaseChanged|NSEventPhaseStationary))!=0;
    if(factor!=1 && std::isfinite(factor))
        self.zoom(factor,[self.window convertPointToScreen:local],_zoomFraction);
}
- (void)magnifyWithEvent:(NSEvent *)event {
    [self zoomWithEvent:event factor:1.+event.magnification];
}
- (void)scrollWheel:(NSEvent *)event {
    if(!(event.modifierFlags & NSEventModifierFlagCommand)){
        self.zooming=NO;
        [super scrollWheel:event];return;
    }
    if(event.momentumPhase!=NSEventPhaseNone)return;
    CGFloat gain=event.hasPreciseScrollingDeltas ? .008 : .12;
    [self zoomWithEvent:event factor:std::exp(std::clamp(event.scrollingDeltaY*gain,-2.,2.))];
}
@end

@interface DeskApp : NSObject <NSApplicationDelegate,NSMenuDelegate>
@end

@implementation DeskApp {
    BDTaskPanel *_tasks;
    BDVisitPanel *_visits;
    BDCoWorkDesk *_cowork;
    NSMutableArray<NSURL *> *_pendingVisits;
    BOOL _taskVisible,_visitVisible;
    BDDeskInput *_input;
    NSString *_taskState;
    DeskPanel *_panel;
    DeskView *_view;
    NSStatusItem *_item;
    NSMenu *_menu;
    NSMenuItem *_stateItem;
    NSTimer *_timer;
    Rhythm _rhythm;
    Play _play;
    Scenes _scenes;
    NSString *_sceneMessage;
    double _sceneMessageUntil;
    NSMenu *_sceneMenu;
    DeskPanel *_hudPanel;
    PlayHUD *_hud;
    PressDesk *_pressDesk;
    NSString *_reaction, *_flightMessage;
    NSUInteger _petCount, _bumpCount;
    double _lastNudge, _lastCoffee;
    NSMenu *_playMenu, *_stickers;
    NSMenu *_sizeMenu, *_characterMenu;
    NSMenuItem *_sizeLabel;
    CGFloat _deskWidth;
    NSMenuItem *_bestItem;
    BOOL _planePreviouslyOwned;
    Pose _pose;
    NSBitmapImageRep *_mask;
    NSDate *_expires;
    double _lastTick,_lastPaint;
    BOOL _hidden,_locked,_commandOpen,_menuOpen;
    NSRunningApplication *_previousApp;
}
static NSUserDefaults *prefs(){return NSUserDefaults.standardUserDefaults;}
- (NSMenuItem *)item:(NSString *)title action:(SEL)action menu:(NSMenu *)menu {
    NSMenuItem *item=[menu addItemWithTitle:title action:action keyEquivalent:@""];
    item.target=self;return item;
}
- (NSMenu *)addSubmenu:(NSString *)name {
    NSMenuItem *parent=[_menu addItemWithTitle:name action:nil keyEquivalent:@""];
    NSMenu *submenu=[[NSMenu alloc] initWithTitle:name];
    parent.submenu=submenu;
    return submenu;
}
- (void)openKeyboard:(id)sender {
    _pose.keyboardSync=!_pose.keyboardSync;
    [prefs() setBool:_pose.keyboardSync forKey:keyboardModeKey];
    [self refreshPlay:uptime()];
}
- (void)inputAccess:(id)sender {[_input requestAccess];}
- (void)openVisits:(id)sender {[_visits open];}
- (void)openVisitInbox:(id)sender {[_visits openInbox];}
- (void)openCoWork:(id)sender {
    if(_locked)return;
    [self revealDesk];
    [_cowork openNear:_panel.frame screen:_panel.screen ?: [self pointerScreen]];
}
- (void)openSettings:(id)sender {[_tasks openSettings];}
- (void)exportPNG:(id)sender {
    NSSavePanel *save=NSSavePanel.savePanel;save.allowedFileTypes=@[@"png"];save.nameFieldStringValue=[BDCharacterName() stringByAppendingString:@"透明画面.png"];
    NSRunningApplication *previous=NSWorkspace.sharedWorkspace.frontmostApplication;
    [NSApp activateIgnoringOtherApps:YES];
    if([save runModal]==NSModalResponseOK){NSError *error=nil;NSData *data=[deskBitmap(1280,_pose) representationUsingType:NSBitmapImageFileTypePNG properties:@{}];if(![data writeToURL:save.URL options:NSDataWritingAtomic error:&error])[NSApp presentError:error];}
    if(previous.processIdentifier!=NSProcessInfo.processInfo.processIdentifier&&NSApp.active)[previous activateWithOptions:0];
}
- (void)saveSkin:(id)sender {
    NSSavePanel *save=NSSavePanel.savePanel;save.allowedFileTypes=@[@"bddesk"];save.nameFieldStringValue=@"我的工位.bddesk";
    NSRunningApplication *previous=NSWorkspace.sharedWorkspace.frontmostApplication;[NSApp activateIgnoringOtherApps:YES];
    if([save runModal]==NSModalResponseOK){NSDictionary *skin=@{@"version":@1,@"character":BDCharacterID(),@"width":@(_deskWidth),@"keyboardSync":@(_pose.keyboardSync),@"accent":@(_pose.keyboardAccent)};NSError *error=nil;NSData *data=[NSJSONSerialization dataWithJSONObject:skin options:NSJSONWritingPrettyPrinted error:&error];if(![data writeToURL:save.URL options:NSDataWritingAtomic error:&error])[NSApp presentError:error];}
    if(previous.processIdentifier!=NSProcessInfo.processInfo.processIdentifier&&NSApp.active)[previous activateWithOptions:0];
}
- (void)application:(NSApplication *)application openURLs:(NSArray<NSURL *> *)urls {
    for(NSURL *url in urls)if(url.isFileURL&&[url.pathExtension.lowercaseString isEqual:@"bdvisit"]){
        if(_visits)[_visits openVisitURL:url];else {if(!_pendingVisits)_pendingVisits=[NSMutableArray new];if(_pendingVisits.count<3)[_pendingVisits addObject:url];}
    }
    for(NSURL *url in urls)if(url.isFileURL&&[url.pathExtension.lowercaseString isEqual:@"bddesk"]){
        NSData *data=[NSData dataWithContentsOfURL:url];if(data.length>16384)continue;
        id skin=data?[NSJSONSerialization JSONObjectWithData:data options:0 error:nil]:nil;
        if(![skin isKindOfClass:NSDictionary.class]||![skin[@"version"] isEqual:@1])continue;
        if([skin[@"character"] isKindOfClass:NSString.class]) [self selectCharacter:skin[@"character"]];
        if([skin[@"width"] isKindOfClass:NSNumber.class]&&std::isfinite([skin[@"width"] doubleValue]))[self resizeFromMenu:[skin[@"width"] doubleValue]];
        if([skin[@"keyboardSync"] isKindOfClass:NSNumber.class]){_pose.keyboardSync=[skin[@"keyboardSync"] boolValue];[prefs() setBool:_pose.keyboardSync forKey:keyboardModeKey];}
        if([skin[@"accent"] isKindOfClass:NSNumber.class]){_pose.keyboardAccent=[skin[@"accent"] unsignedIntValue]&0xffffff;[prefs() setInteger:_pose.keyboardAccent forKey:@"keyboardAccent"];}
        [self refreshPlay:uptime()];
    }
}
- (void)buildMenu {
    _menu=[[NSMenu alloc] initWithTitle:@"同频工位"];_menu.delegate=self;
    _stateItem=[_menu addItemWithTitle:@"同频工位" action:nil keyEquivalent:@""];
    _characterMenu=[self addSubmenu:@"切换角色"];
    for(NSDictionary *character in BDCharacters()) {
        NSMenuItem *entry=[self item:character[@"name"] action:@selector(chooseCharacter:) menu:_characterMenu];
        entry.representedObject=character[@"id"];
    }
    [_menu addItem:NSMenuItem.separatorItem];
    [self item:@"键鼠同步 · 工位键盘" action:@selector(openKeyboard:) menu:_menu];
    [self item:@"交给桌宠办任务…" action:@selector(talk:) menu:_menu];
    [self item:@"串门带话…" action:@selector(openVisits:) menu:_menu];
    [self item:@"朋友留言箱…" action:@selector(openVisitInbox:) menu:_menu];
    [self item:@"专注搭档 · 一起开工…" action:@selector(openCoWork:) menu:_menu];
    [self item:@"模型与机器人设置…" action:@selector(openSettings:) menu:_menu];
    [self item:@"启用精确键鼠反馈…" action:@selector(inputAccess:) menu:_menu];
    for(Context ctx : {Context::Auto,Context::Write,Context::Review,Context::Meeting,Context::Rest}){
        NSString *label=contextName(ctx);
        if(ctx==Context::Meeting)label=@"开会 · 45 分钟";
        if(ctx==Context::Rest)label=@"休息 · 10 分钟";
        NSMenuItem *item=[self item:label action:@selector(chooseContext:) menu:_menu];item.tag=(NSInteger)ctx;
    }
    [_menu addItem:NSMenuItem.separatorItem];
    [self item:@"一起办《末班小报》…" action:@selector(openPress:) menu:_menu];
    _sceneMenu=[self addSubmenu:@"表情包小剧场"];
    for(Scene scene : {Scene::Desk,Scene::Disco,Scene::Swim,Scene::Slack,Scene::Lounge,Scene::Snack,Scene::Meltdown,Scene::Fight})
        [self item:[self sceneTitle:scene] action:@selector(chooseScene:) menu:_sceneMenu].tag=(NSInteger)scene;
    [_sceneMenu addItem:NSMenuItem.separatorItem];
    [self item:@"轮播小剧场 · 每 20 秒" action:@selector(tourScenes:) menu:_sceneMenu];
    [_sceneMenu addItemWithTitle:@"点角色或道具互动，拖动移动" action:nil keyEquivalent:@""].enabled=NO;
    _playMenu=[self addSubmenu:@"互动与小游戏"];
    [self item:@"摸摸头 · 点脑袋" action:@selector(reactFromMenu:) menu:_playMenu].tag=(NSInteger)Trick::Pet;
    [self item:@"碰个爪 · 点键盘" action:@selector(reactFromMenu:) menu:_playMenu].tag=(NSInteger)Trick::Bump;
    [self item:@"喂块饼干 · 点笔记本" action:@selector(reactFromMenu:) menu:_playMenu].tag=(NSInteger)Trick::Biscuit;
    [_playMenu addItem:NSMenuItem.separatorItem];
    [self item:@"拍一下，开工 · 点肚皮" action:@selector(reactFromMenu:) menu:_playMenu].tag=(NSInteger)Trick::Nudge;
    [self item:@"奖励一杯咖啡 · 点咖啡杯" action:@selector(reactFromMenu:) menu:_playMenu].tag=(NSInteger)Trick::Coffee;
    [_playMenu addItem:NSMenuItem.separatorItem];
    [self item:@"纸团投篮 · 点大屏" action:@selector(startRound:) menu:_playMenu];
    [self item:@"结束投篮" action:@selector(endPlay:) menu:_playMenu];
    _stickers=[self addSubmenu:@"笔记本贴纸"];
    _stickers.autoenablesItems=NO;
    for(NSInteger i=0;i<4;i++)
        [self item:@"" action:@selector(wearSticker:) menu:_stickers].tag=i;
    [_stickers addItem:NSMenuItem.separatorItem];
    _bestItem=[_stickers addItemWithTitle:@"" action:nil keyEquivalent:@""];
    _bestItem.enabled=NO;
    [_menu addItem:NSMenuItem.separatorItem];
    _sizeMenu=[self addSubmenu:@"工位大小"];_sizeMenu.autoenablesItems=NO;
    _sizeLabel=[_sizeMenu addItemWithTitle:@"" action:nil keyEquivalent:@""];
    _sizeLabel.enabled=NO;
    [self item:@"放大" action:@selector(stepSize:) menu:_sizeMenu].tag=1;
    [self item:@"缩小" action:@selector(stepSize:) menu:_sizeMenu].tag=-1;
    [_sizeMenu addItem:NSMenuItem.separatorItem];
    for(NSNumber *w in @[@116,@(defaultDeskWidth),@200,@284]){
        NSString *name=w.intValue==116?@"迷你":w.intValue==defaultDeskWidth?@"默认大小（小）":w.intValue==200?@"中":@"大";
        [self item:name action:@selector(resize:) menu:_sizeMenu].tag=w.integerValue;
    }
    [_sizeMenu addItem:NSMenuItem.separatorItem];
    [_sizeMenu addItemWithTitle:@"双指捏合，或 ⌘ + 滚轮" action:nil keyEquivalent:@""].enabled=NO;
    [self item:@"导出透明 PNG（OBS 可用）…" action:@selector(exportPNG:) menu:_menu];
    [self item:@"导出我的工位外观…" action:@selector(saveSkin:) menu:_menu];
    [self item:@"收起工位" action:@selector(toggle:) menu:_menu];
    [self item:@"移到当前屏幕右下角" action:@selector(recenter:) menu:_menu];
    [_menu addItem:NSMenuItem.separatorItem];
    [self item:@"退出同频工位" action:@selector(quit:) menu:_menu];
    _item=[[NSStatusBar systemStatusBar] statusItemWithLength:NSSquareStatusItemLength];
    NSImage *icon=[NSImage imageWithSystemSymbolName:@"pawprint.fill" accessibilityDescription:@"同频工位"];
    [icon setTemplate:YES];_item.button.image=icon;_item.button.toolTip=@"同频工位";_item.menu=_menu;
}
- (void)selectCharacter:(NSString *)identifier {
    if(!BDSelectCharacter(identifier))return;
    [prefs() setObject:BDCharacterID() forKey:@"BeagleDesk.Character"];
    _mask=deskBitmap(360,_pose);_lastPaint=0;_view.pose=_pose;_view.needsDisplay=YES;
    _panel.title=[NSString stringWithFormat:@"同频工位 · %@",BDCharacterName()];
    _item.button.toolTip=_panel.title;
    for(NSMenuItem *entry in _characterMenu.itemArray)entry.state=[entry.representedObject isEqual:BDCharacterID()]?NSControlStateValueOn:NSControlStateValueOff;
}
- (void)chooseCharacter:(NSMenuItem *)sender {[self selectCharacter:sender.representedObject];}
- (void)menuWillOpen:(NSMenu *)menu { _menuOpen=YES; [_pressDesk interrupt]; }
- (void)menuDidClose:(NSMenu *)menu { _menuOpen=NO; }
- (void)menuNeedsUpdate:(NSMenu *)menu {
    NSString *scene=contextName(_rhythm.context),*state=actionName(_rhythm.action);
    if(_scenes.selected!=Scene::Desk)scene=[self sceneTitle:_scenes.selected];
    if(_cowork.active) {
        scene=@"专注搭档";state=_cowork.paused?@"已暂停":_cowork.resting?@"一起休息":@"一起开工";
    }
    for(NSMenuItem *item in _sceneMenu.itemArray) {
        if(item.action==@selector(chooseScene:))item.state=!_scenes.touring && item.tag==(NSInteger)_scenes.selected?NSControlStateValueOn:NSControlStateValueOff;
        if(item.action==@selector(tourScenes:))item.state=_scenes.touring?NSControlStateValueOn:NSControlStateValueOff;
    }
    NSString *time=_expires?[NSString stringWithFormat:@" · 剩 %.0f 分钟",ceil(std::max(0.,_expires.timeIntervalSinceNow)/60.)]:@"";
    _stateItem.title=[NSString stringWithFormat:@"%@ · %@ · %@%@",BDCharacterName(),scene,state,time];
    for(NSMenuItem *entry in _characterMenu.itemArray)entry.state=[entry.representedObject isEqual:BDCharacterID()]?NSControlStateValueOn:NSControlStateValueOff;
    for(NSMenuItem *item in _menu.itemArray){
        if(item.action==@selector(openKeyboard:))item.state=_pose.keyboardSync?NSControlStateValueOn:NSControlStateValueOff;
        if(item.action==@selector(openCoWork:))item.title=_cowork.menuTitle;
        if(item.action==@selector(inputAccess:))item.title=_input.monitoring?@"精确键鼠反馈已开启":@"启用精确键鼠反馈…";
        if(item.action==@selector(chooseContext:))item.state=item.tag==(NSInteger)_rhythm.context?NSControlStateValueOn:NSControlStateValueOff;
        if(item.action==@selector(toggle:))item.title=_hidden?@"展开工位":@"收起工位";
    }
    _sizeLabel.title=[NSString stringWithFormat:@"当前大小 · %.0f%%",100*_deskWidth/defaultDeskWidth];
    for(NSMenuItem *entry in _sizeMenu.itemArray){
        if(entry.action==@selector(resize:))entry.state=entry.tag==lround(_deskWidth)?NSControlStateValueOn:NSControlStateValueOff;
        if(entry.action==@selector(stepSize:))entry.enabled=entry.tag>0?_deskWidth<maxDeskWidth:_deskWidth>minDeskWidth;
    }
    for(NSMenuItem *entry in _playMenu.itemArray){
        if(entry.action==@selector(endPlay:))entry.hidden=_play.round==Round::Off;
        if(entry.action==@selector(startRound:))entry.hidden=_play.round!=Round::Off;
    }
    NSArray *names=@[@"素面",@"爪印",@"小骨头",@"纸飞机"];
    NSArray *conditions=@[@"",@"碰一次爪",[NSString stringWithFormat:@"喂饼干 %d/3",_play.collection.biscuits],@"投篮三投全中"];
    for(NSMenuItem *entry in _stickers.itemArray){
        if(entry.action!=@selector(wearSticker:))continue;
        Sticker sticker=(Sticker)entry.tag;
        entry.enabled=_play.collection.owns(sticker);
        entry.state=sticker==_play.collection.worn?NSControlStateValueOn:NSControlStateValueOff;
        entry.title=entry.enabled?names[entry.tag]:[NSString stringWithFormat:@"%@ · %@",names[entry.tag],conditions[entry.tag]];
    }
    int best=_play.collection.best;
    _bestItem.title=best<0?@"投篮纪录 · 还没开张":[NSString stringWithFormat:@"投篮纪录 · %d/3",best];
}
- (NSString *)sceneTitle:(Scene)scene {
    switch(scene) {
        case Scene::Desk:return @"回到同频工位";
        case Scene::Disco:return @"墨镜蹦迪 · 点我换节奏";
        case Scene::Swim:return @"泳圈划水 · 点我拍水花";
        case Scene::Slack:return @"偷刷手机 · 点我查岗";
        case Scene::Lounge:return @"瘫椅摆烂 · 点我晃一晃";
        case Scene::Snack:return @"吃瓜看戏 · 点我咬一口";
        case Scene::Meltdown:return @"崩溃冒烟 · 点我递咖啡";
        case Scene::Fight:return @"小骨头打架 · 点我加把劲";
    }
    return @"同频工位";
}
- (void)syncScene:(double)now {
    _pose.scene=_scenes.visible(now);_pose.sceneAge=_scenes.age(now);
    _pose.sceneRate=_scenes.rate(now);_pose.sceneEvent=_scenes.eventActive(now);
    _pose.caughtAge=_scenes.caught(now)?now-_scenes.eventSince:-1;
    if([self coWorkRestVisual]) {
        _pose.scene=Scene::Lounge;_pose.sceneAge=_cowork.restAge;
        _pose.sceneRate=2;_pose.sceneEvent=false;_pose.caughtAge=-1;
    }
}
- (BOOL)coWorkRestVisual {
    BOOL taskBusy=[@[@"thinking",@"running"] containsObject:_taskState?:@""];
    return _cowork.active && _cowork.resting && !_cowork.paused && !taskBusy &&
        _play.trick==Trick::None && _play.round==Round::Off;
}
- (void)configureCoWork {
    __weak DeskApp *weakSelf=self;
    _cowork.willStart=^{
        DeskApp *owner=weakSelf;if(!owner)return;
        [owner revealDesk];[owner resetScene:uptime()];[owner endPlay:nil];[owner->_pressDesk interrupt];
        owner->_rhythm.context=Context::Auto;owner->_expires=nil;
    };
    _cowork.changed=^{DeskApp *owner=weakSelf;if(owner){owner->_lastPaint=0;[owner refreshPlay:uptime()];}};
    _cowork.notice=^(NSString *message){
        DeskApp *owner=weakSelf;if(!owner)return;
        owner->_sceneMessage=message;owner->_sceneMessageUntil=uptime()+3.5;[owner refreshPlay:uptime()];
    };
    _cowork.coffee=^{[weakSelf react:Trick::Coffee];};
}
- (void)resetScene:(double)now {
    _scenes.select(Scene::Desk,now);_sceneMessage=nil;_sceneMessageUntil=0;
    [self syncScene:now];
}
- (void)chooseScene:(NSMenuItem *)sender {
    if(_locked)return;
    [_cowork pause];
    double now=uptime();
    _play.clear();[_pressDesk interrupt];[self revealDesk];
    Scene next=(Scene)sender.tag;
    _scenes.select(next,now);_sceneMessage=nil;_sceneMessageUntil=0;
    if(next==Scene::Desk){_rhythm.context=Context::Auto;_expires=nil;}
    [self refreshPlay:now];
}
- (void)tourScenes:(id)sender {
    if(_locked)return;
    [_cowork pause];
    _play.clear();[_pressDesk interrupt];[self revealDesk];
    double now=uptime();_scenes.tour(now);
    _sceneMessage=@"下班节目，轮着来。";_sceneMessageUntil=now+2.5;
    [self refreshPlay:now];
}
- (void)tapScene:(double)now {
    SceneResponse response=_scenes.tap(now);
    switch(response) {
        case SceneResponse::Faster:_sceneMessage=@"提速！今晚我不下班。";break;
        case SceneResponse::Slower:_sceneMessage=@"慢摇，也是一种态度。";break;
        case SceneResponse::Splash:_sceneMessage=@"划水这事，我专业的。";break;
        case SceneResponse::Caught:_sceneMessage=@"没摸鱼，我在回工作消息。";break;
        case SceneResponse::Rock:_sceneMessage=@"椅子晃了，班算上了。";break;
        case SceneResponse::Bite:_sceneMessage=_scenes.bites%2?@"这瓜保熟。你也来一口？":@"别催，等我把这口咽了。";break;
        case SceneResponse::Coffee:[self react:Trick::Coffee];return;
        case SceneResponse::Scuffle:_sceneMessage=@"别惹我，我有小骨头！";break;
        case SceneResponse::None:return;
    }
    _sceneMessageUntil=now+2.5;
    [self refreshPlay:now];
}
- (void)loadCollection {
    NSDictionary *saved=[prefs() dictionaryForKey:@"playCollectionV1"];
    if(!saved)return;
    StickerCollection &c=_play.collection;
    c.bumped=[saved[@"bumped"] boolValue];
    c.biscuits=(int)std::clamp([saved[@"biscuits"] integerValue],0L,3L);
    c.best=saved[@"best"]?(int)std::clamp([saved[@"best"] integerValue],-1L,3L):-1;
    Sticker chosen=(Sticker)std::clamp([saved[@"worn"] integerValue],0L,3L);
    c.worn=c.owns(chosen)?chosen:Sticker::Plain;
    _pose.sticker=c.worn;
}
- (void)saveCollection {
    const StickerCollection &c=_play.collection;
    [prefs() setObject:@{@"bumped":@(c.bumped),@"biscuits":@(c.biscuits),@"best":@(c.best),@"worn":@((int)c.worn)}
                forKey:@"playCollectionV1"];
}
- (void)buildHUD {
    _hudPanel=[[DeskPanel alloc] initWithContentRect:NSMakeRect(0,0,184,44)
        styleMask:NSWindowStyleMaskBorderless|NSWindowStyleMaskNonactivatingPanel
        backing:NSBackingStoreBuffered defer:NO];
    _hudPanel.title=@"桌宠的回应";
    _hudPanel.hasShadow=NO;_hudPanel.opaque=NO;_hudPanel.backgroundColor=NSColor.clearColor;
    _hudPanel.hidesOnDeactivate=NO;_hudPanel.level=_panel.level+1;
    _hudPanel.collectionBehavior=_panel.collectionBehavior;_hudPanel.ignoresMouseEvents=YES;
    _hud=[[PlayHUD alloc] initWithFrame:NSMakeRect(0,0,184,44)];
    _hud.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;
    _hudPanel.contentView=_hud;
    __weak DeskApp *weakSelf=self;
    _hud.releaseShot=^(double power){[weakSelf throwAt:power];};
}
- (void)layoutHUD {
    if(!_hudPanel || (_play.trick==Trick::None && _play.round==Round::Off && uptime()>=_sceneMessageUntil))return;
    NSScreen *screen=_panel.screen ?: [self pointerScreen];
    if(!screen)return;
    NSRect desk=_panel.frame;
    CGFloat height=_play.round==Round::Aim?44:30;
    NSSize text=[_hud.message sizeWithAttributes:@{NSFontAttributeName:[NSFont systemFontOfSize:12 weight:NSFontWeightMedium]}];
    CGFloat width=std::max(_play.round==Round::Aim?184.:84.,ceil(text.width)+22.);
    NSRect r=NSMakeRect(round(NSMidX(desk)-width/2),NSMaxY(desk)+2,width,height);
    if(NSMaxY(r)>NSMaxY(screen.visibleFrame))r.origin.y=NSMinY(desk)-height-2;
    r=[self clamp:r screen:screen];
    if(!NSEqualRects(r,_hudPanel.frame))[_hudPanel setFrame:r display:NO];
}
- (void)panelMoved:(NSNotification *)note {
    [self layoutHUD];
    [_cowork followDesk:_panel.frame screen:_panel.screen ?: [self pointerScreen]];
}
- (void)syncPlay:(double)now {
    _pose.trick=_play.trick;_pose.round=_play.round;_pose.sticker=_play.collection.worn;
    _pose.playAge=std::max(0.,now-_play.since);
    _pose.workAge=_play.workAge(now);
    _pose.shotCount=_play.shots;_pose.hitMask=_play.hitMask;
    _pose.shotOffset=_play.shotOffset;_pose.shotHit=_play.hit;
    BOOL sceneBubble=_sceneMessage && now<_sceneMessageUntil;
    if((_play.round==Round::Off && _play.trick==Trick::None && !sceneBubble) || _hidden || _locked){
        if(_hudPanel.visible)[_hudPanel orderOut:nil];
        return;
    }
    NSString *message=sceneBubble?_sceneMessage:_reaction;
    if(_play.trick==Trick::Coffee){
        if(_pose.playAge>=2.76) message=_rhythm.action==Action::Meeting?@"喝完了，接着听。":_rhythm.action==Action::Read?@"这页翻到哪儿了？有了。":@"行，下一行我来。";
        else if(_pose.playAge>=1.85) message=@"……嗯。这杯行。";
    }
    switch(_play.round){
        case Round::Aim:
            message=[NSString stringWithFormat:@"第 %d 投 · %@",_play.shots+1,
                _pose.reducedMotion?@"点一下条上的目标框":@"指针进框就点一下"];
            break;
        case Round::Flight: message=_flightMessage;break;
        case Round::Result:
            if(_play.score==3 && !_planePreviouslyOwned)message=@"三投全中！纸飞机贴上了。";
            else message=[NSString stringWithFormat:@"进了 %d/3 · %@",_play.score,_play.score==3?@"手感还在。":_play.score?@"收工，回去敲。":@"筐今天有点歪。"];
            break;
        case Round::Off: break;
    }
    BOOL changed=![_hud.message isEqualToString:message] || _hud.round!=_play.round ||
                 _hud.reducedMotion!=_pose.reducedMotion;
    _hud.round=_play.round;_hud.target=_play.center();_hud.reducedMotion=_pose.reducedMotion;
    _hud.power=_play.power(now);
    if(changed){_hud.message=message;[self layoutHUD];}
    if(changed || (_play.round==Round::Aim && !_pose.reducedMotion))_hud.needsDisplay=YES;
    _hudPanel.ignoresMouseEvents=_play.round!=Round::Aim;
    if(!_hudPanel.visible){[self layoutHUD];[_hudPanel orderFrontRegardless];}
}
- (void)refreshPlay:(double)now {
    [self syncScene:now];[self syncPlay:now];
    _view.pose=_pose;_view.needsDisplay=YES;
    _mask=deskBitmap(180,_pose);[self hitTestPointer];
}
- (void)revealDesk {
    if(_hidden){
        _hidden=NO; _lastTick=uptime(); _rhythm.reset(currentSample(),_lastTick);
        [self showIfNeeded];
    }
}
- (void)syncPaper {
    _pose.paperMark=(int)_pressDesk.paperMark;
    _pose.gathering=_pressDesk.gathering;
    _view.pose=_pose; _view.needsDisplay=YES;
}
- (void)openPress:(id)sender {
    if (_locked) return;
    [_cowork pause];
    [self resetScene:uptime()];[self revealDesk]; [self endPlay:nil];
    [_pressDesk interrupt];
    [_pressDesk openNear:_panel.frame screen:_panel.screen ?: [self pointerScreen]];
}
- (void)wearSticker:(NSMenuItem *)sender {
    Sticker sticker=(Sticker)sender.tag;
    if(!_play.collection.owns(sticker))return;
    _play.collection.worn=sticker;
    [self saveCollection];[self refreshPlay:uptime()];
}
- (void)endPlay:(id)sender {
    _play.clear();[self refreshPlay:uptime()];
}
- (void)react:(Trick)trick {
    if(_locked)return;
    double now=uptime();
    if(_scenes.selected!=Scene::Desk){_play.clear();[self resetScene:now];}
    StickerCollection previous=_play.collection;
    if(!_play.react(trick,now))return;
    [self revealDesk];
    switch(trick){
        case Trick::Pet: {
            NSArray *lines=@[@"发型。注意发型。",@"就一下啊。",@"耳朵给我顺顺。"];
            _reaction=lines[_petCount++%lines.count];break;
        }
        case Trick::Bump:
            if(!previous.bumped){
                _play.collection.worn=Sticker::Paw;_reaction=@"碰爪成交。爪印归你。";
            }else _reaction=(_bumpCount++%2)?@"啪！继续。":@"行，这单咱俩接了。";
            break;
        case Trick::Biscuit:
            if(!previous.owns(Sticker::Bone) && _play.collection.owns(Sticker::Bone)){
                _play.collection.worn=Sticker::Bone;_reaction=@"三块收齐，骨头贴上。";
            } else _reaction=previous.biscuits==1?@"还有？那我勉强。":@"这块算加班费。";
            break;
        case Trick::Nudge:
            if(_lastNudge>0 && now-_lastNudge<16) _reaction=@"别拍了，回车键都快冒烟了。";
            else if(_lastCoffee>0 && now-_lastCoffee<20) _reaction=@"咖啡钱我可没白拿。";
            else if(_rhythm.action==Action::Type) _reaction=@"敲着呢。你听这键盘声。";
            else _reaction=@"哎！耳朵都给我拍精神了。";
            _lastNudge=now; break;
        case Trick::Coffee:
            _reaction=(_lastNudge>0 && now-_lastNudge<20)?@"刚拍完就递咖啡？行，拿来。":@"给我的？杯子往这边递。";
            _lastCoffee=now; break;
        case Trick::None: return;
    }
    if(previous.bumped!=_play.collection.bumped || previous.biscuits!=_play.collection.biscuits)[self saveCollection];
    [self refreshPlay:now];
}
- (void)reactFromMenu:(NSMenuItem *)sender {
    if(_play.round!=Round::Off)[self endPlay:nil];
    [self react:(Trick)sender.tag];
}
- (void)startRound:(id)sender {
    if(_locked || _play.round!=Round::Off)return;
    [_cowork pause];
    [self revealDesk];
    double now=uptime();
    [self resetScene:now];
    _planePreviouslyOwned=_play.collection.owns(Sticker::Plane);
    _play.start(now);[self refreshPlay:now];
}
- (void)throwAt:(double)power {
    double now=uptime();
    if(!_play.shoot(power,now))return;
    _flightMessage=_play.hit?@"空心。看见了吧？":@"偏了。这球算我的。";
    [self refreshPlay:now];
}
- (void)tapArt:(NSPoint)p {
    if(_scenes.selected!=Scene::Desk){[self tapScene:uptime()];return;}
    if(_play.round!=Round::Off){
        if(_play.round==Round::Aim && !_pose.reducedMotion)[self throwAt:_hud.displayedPower];
        return;
    }
    if(_pose.paperMark && NSPointInRect(p,pressPaperHitArea())){[self openPress:nil];return;}
    if(NSPointInRect(p,coffeeHitArea()))[self react:Trick::Coffee];
    else if(NSPointInRect(p,NSMakeRect(224,767,614,143)))[self react:Trick::Bump];
    else if(NSPointInRect(p,NSMakeRect(311,573,385,190)))[self react:Trick::Nudge];
    else if(NSPointInRect(p,NSMakeRect(175,93,669,541)))[self react:Trick::Pet];
    else if((p.x>=1080 && p.x<1238 && p.y>std::max(495.,535.-(p.x-1100)*.31) && p.y<682) ||
            NSPointInRect(p,NSMakeRect(925,603,307,91)))[self react:Trick::Biscuit];
    else if(NSPointInRect(p,NSMakeRect(842,257,353,337)))[self startRound:nil];
}
- (NSScreen *)pointerScreen {
    for(NSScreen *s in NSScreen.screens)if(NSPointInRect(NSEvent.mouseLocation,s.frame))return s;
    return NSScreen.mainScreen ?: NSScreen.screens.firstObject;
}
- (NSRect)clamp:(NSRect)r screen:(NSScreen *)screen {
    NSRect f=screen.visibleFrame;
    r.origin.x=std::clamp(r.origin.x,NSMinX(f),std::max(NSMinX(f),NSMaxX(f)-r.size.width));
    r.origin.y=std::clamp(r.origin.y,NSMinY(f),std::max(NSMinY(f),NSMaxY(f)-r.size.height));
    return r;
}
- (NSRect)corner:(NSSize)size screen:(NSScreen *)s {
    NSRect f=s.visibleFrame;
    return [self clamp:NSMakeRect(NSMaxX(f)-size.width-14,NSMinY(f)+8,size.width,size.height) screen:s];
}
- (void)savePosition {
    [prefs() setObject:NSStringFromPoint(_panel.frame.origin) forKey:@"deskOrigin"];
    [prefs() setDouble:_deskWidth forKey:@"deskWidth"];
}
- (void)screenChanged:(NSNotification *)note {
    NSRect r=_panel.frame;
    NSScreen *best=nil;CGFloat maxArea=0;
    for(NSScreen *s in NSScreen.screens){NSRect part=NSIntersectionRect(r,s.visibleFrame);CGFloat area=part.size.width*part.size.height;if(area>maxArea){maxArea=area;best=s;}}
    if(!best){best=[self pointerScreen];if(!best)return;r=[self corner:r.size screen:best];}
    [_panel setFrame:[self clamp:r screen:best] display:YES];[self savePosition];
}
- (void)showIfNeeded {
    if(!_hidden&&!_locked)[_panel orderFrontRegardless];
    else {_view.zooming=NO;[_panel orderOut:nil];}
}
- (void)recenter:(id)sender {
    NSScreen *s=[self pointerScreen];if(!s)return;
    [_panel setFrame:[self corner:_panel.frame.size screen:s] display:YES];
    [self revealDesk];[self savePosition];
}
- (void)setDeskWidth:(CGFloat)width at:(NSPoint)anchor fraction:(NSPoint)fraction {
    NSScreen *screen=_panel.screen ?: [self pointerScreen];
    if(!screen)return;
    CGFloat next=std::clamp(width,minDeskWidth,maxDeskWidth);
    if(next==_deskWidth)return;
    _deskWidth=next;
    CGFloat w=round(next),h=round(w*artHeight/artWidth);
    NSRect frame=NSMakeRect(round(anchor.x-fraction.x*w),round(anchor.y-fraction.y*h),w,h);
    frame=[self clamp:frame screen:screen];
    if(!NSEqualRects(frame,_panel.frame)){
        [_panel setFrame:frame display:YES];_view.needsDisplay=YES;
        [self layoutHUD];
        [_cowork followDesk:_panel.frame screen:screen];
    }
    [self savePosition];
}
- (void)resizeFromMenu:(CGFloat)width {
    NSRect r=_panel.frame;
    [self setDeskWidth:width at:NSMakePoint(NSMaxX(r),NSMinY(r)) fraction:NSMakePoint(1,0)];
}
- (void)resize:(NSMenuItem *)item {
    [self resizeFromMenu:item.tag];
}
- (void)stepSize:(NSMenuItem *)item {
    [self resizeFromMenu:_deskWidth*(item.tag>0?1.25:1./1.25)];
}
- (void)toggle:(id)sender {
    if(_hidden){[self revealDesk];return;}
    _hidden=YES;[_cowork hide];[_pressDesk hide];[self endPlay:nil];[self showIfNeeded];
}
- (void)quit:(id)sender {[NSApp terminate:nil];}
- (void)setContext:(Context)ctx minutes:(int)minutes {
    [_cowork pause];
    [self resetScene:uptime()];
    [self endPlay:nil];
    [_pressDesk interrupt];
    _rhythm.context=ctx;_expires=minutes>0?[NSDate dateWithTimeIntervalSinceNow:minutes*60.]:nil;
    [self tick];
}
- (void)chooseContext:(NSMenuItem *)sender {
    Context c=(Context)sender.tag;[self setContext:c minutes:c==Context::Meeting?45:c==Context::Rest?10:0];
}
- (void)talk:(id)sender {[_pressDesk hide];[_tasks openChat];}
- (void)frontApp:(NSNotification *)note {
    NSRunningApplication *app=note.userInfo[NSWorkspaceApplicationKey];
    if(!app||app.processIdentifier==NSProcessInfo.processInfo.processIdentifier)return;
    _previousApp=app;
    if(!_locked&&!_commandOpen)[self recordSwitch];
}
- (void)recordSwitch {_rhythm.applicationChanged(uptime());}
- (void)lock:(NSNotification *)note {_locked=YES;[_cowork hide];[_visits setLocked:YES];[_input reset];[_pressDesk hide];[self endPlay:nil];[self showIfNeeded];}
- (void)wake:(NSNotification *)note {
    _locked=NO;[_visits setLocked:NO];_rhythm.reset(currentSample(),uptime(),true);
    _lastTick=uptime();[self showIfNeeded];[self tick];
}
- (void)hitTestPointer {
    NSPoint pt=[_view convertPoint:[_panel convertPointFromScreen:NSEvent.mouseLocation] fromView:nil];
    NSRect bounds=_view.bounds;
    [_view recoverPointerAt:uptime() inside:NSPointInRect(pt,bounds) buttons:NSEvent.pressedMouseButtons];
    if(_view.pressed || _view.zooming)return;
    bool hit=false;
    if(NSPointInRect(pt,bounds)){
        NSPoint artPoint=NSMakePoint(pt.x*1280/NSWidth(bounds),pt.y*960/NSHeight(bounds));
        hit=!_view.meetingCovered&&deskHitAt(_view.pose,_mask,artPoint);
    }
    if(_panel.ignoresMouseEvents==hit)_panel.ignoresMouseEvents=!hit;
}
- (void)tick {
    if(_locked)return;
    if(_expires && _expires.timeIntervalSinceNow<=0){_expires=nil;_rhythm.context=Context::Auto;}
    if(_hidden)return;
    double now=uptime(),dt=now-_lastTick;_lastTick=now;
    [_cowork tick:now];
    Sample sample=currentSample();
    uint32_t keys=_rhythm.initialized?sample.keys-_rhythm.keys:0;
    uint32_t scrolls=_rhythm.initialized?sample.scrolls-_rhythm.scrolls:0;
    Action old=_rhythm.action,action=_rhythm.update(sample,now);
    BOOL reduce=NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion;
    bool motionChanged=_pose.reducedMotion!=bool(reduce);
    BOOL taskBusy=[@[@"thinking",@"running"] containsObject:_taskState?:@""];
    Action visibleAction=taskBusy?Action::Type:[self coWorkRestVisual]?Action::Rest:action;
    BOOL visibleActionChanged=_pose.action!=visibleAction;
    _pose.advance(visibleAction,taskBusy?6:_rhythm.speed,dt,keys,scrolls,reduce);
    _pose.keyCode=_input.lastKey;
    _pose.keyAge=_input.lastKeyAt>0?now-_input.lastKeyAt:(keys?0:_pose.keyAge+dt);
    _pose.leftMouse=_input.leftDown;_pose.rightMouse=_input.rightDown;
    NSPoint cursor=NSEvent.mouseLocation;NSRect window=_panel.frame;
    _pose.cursorX=std::clamp((cursor.x-NSMidX(window))/std::max(1.,NSWidth(window)*3),-1.,1.);
    _pose.cursorY=std::clamp((NSMidY(window)-cursor.y)/std::max(1.,NSHeight(window)*3),-1.,1.);
    if(_pose.keyboardSync)[_input start];
    const int oldStage=workGestureStage(_pose.trick,_pose.playAge);
    bool wasBackAtWork=_pose.workAge>=0;
    Round oldRound=_play.round;
    Trick oldTrick=_play.trick;
    _play.update(now);
    if(oldRound==Round::Flight && _play.round==Round::Result){
        if(_play.score==3 && _play.collection.best==3 && !_planePreviouslyOwned)
            _play.collection.worn=Sticker::Plane;
        [self saveCollection];
    }
    const bool playChanged=oldRound!=_play.round || oldTrick!=_play.trick;
    const bool playing=_play.round!=Round::Off || _play.trick!=Trick::None;
    bool sceneChanged=_scenes.update(now);
    Scene previousScene=_pose.scene;bool previousEvent=_pose.sceneEvent;
    [self syncScene:now];
    sceneChanged=sceneChanged || previousScene!=_pose.scene || previousEvent!=_pose.sceneEvent;
    if(_pressDesk.gathering) {
        bool paused=_scenes.selected!=Scene::Desk || playing || playChanged || _commandOpen || _menuOpen || _pressDesk.editing ||
                    (scrolls && _pressDesk.scrollingPaper) || action==Action::Meeting || action==Action::Rest ||
                    action==Action::Away || sample.idleAge>5;
        if(paused) [_pressDesk interrupt];
        else [_pressDesk observe:sample keys:keys scrolls:scrolls at:now elapsed:dt];
    }
    _pose.workAge=_play.workAge(now);
    [self syncPlay:now];
    bool workChanged=wasBackAtWork!=(_pose.workAge>=0) ||
                     oldStage!=workGestureStage(_pose.trick,_pose.playAge);
    double interval=_scenes.selected!=Scene::Desk ? .07 : action==Action::Type ? .07 : action==Action::Away ? .65 : .16;
    bool movingProp=!reduce && (_play.trick!=Trick::None || _play.round==Round::Flight);
    if(sceneChanged || visibleActionChanged || movingProp || workChanged || (_pose.workAge>=0 && !reduce) || playChanged || old!=action || motionChanged || keys || scrolls || (!reduce && now-_lastPaint>=interval) || _lastPaint==0){
        _view.pose=_pose;_view.needsDisplay=YES;_lastPaint=now;
        _mask=deskBitmap(180,_pose);
    }
    [self hitTestPointer];
}
- (void)applicationDidFinishLaunching:(NSNotification *)note {
    BDSelectCharacter([prefs() stringForKey:@"BeagleDesk.Character"]?:@"dong");
    [self loadCollection];
    _pose.keyboardSync=[prefs() boolForKey:keyboardModeKey];
    _pose.keyboardAccent=[prefs() objectForKey:@"keyboardAccent"]?[prefs() integerForKey:@"keyboardAccent"]:0xdab270;
    _input=[BDDeskInput new];[_input start];
    NSURL *support=[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
    BDConfig *config=[[BDConfig alloc] initWithDirectory:[support URLByAppendingPathComponent:@"BeagleDesk" isDirectory:YES]];
    _tasks=[[BDTaskPanel alloc] initWithConfig:config];
    __weak DeskApp *taskSelf=self;
    _tasks.previousApp=^{DeskApp *owner=taskSelf;return owner?owner->_previousApp:nil;};
    _tasks.engine.localCommand=^NSString *(NSString *text){auto c=understand(text);if(!c)return nil;[taskSelf setContext:c->context minutes:c->minutes];return [NSString stringWithFormat:@"一起%@%@。",contextName(c->context),c->minutes>0?[NSString stringWithFormat:@" %d 分钟",c->minutes]:@""];};
    _tasks.engine.petStatus=^{DeskApp *owner=taskSelf;return owner?@{@"characterID":BDCharacterID(),@"character":BDCharacterName(),@"work":contextName(owner->_rhythm.context),@"action":actionName(owner->_rhythm.action),@"width":@(owner->_deskWidth)}:@{};};
    _tasks.visibilityChanged=^(BOOL visible){DeskApp *owner=taskSelf;if(owner){owner->_taskVisible=visible;owner->_commandOpen=owner->_taskVisible||owner->_visitVisible;if(visible)[owner->_pressDesk interrupt];}};
    _tasks.activityChanged=^(NSString *state){DeskApp *owner=taskSelf;if(owner){owner->_taskState=state;owner->_lastPaint=0;}};
    _visits=[BDVisitPanel new];
    _cowork=[[BDCoWorkDesk alloc] initWithDefaults:prefs()];
    _visits.previousApp=^{DeskApp *owner=taskSelf;return owner?owner->_previousApp:nil;};
    _visits.petSnapshot=^{DeskApp *owner=taskSelf;return owner?@{@"character":BDCharacterID(),@"scene":[NSString stringWithUTF8String:sceneKey(owner->_scenes.selected)]}:@{};};
    _visits.petPresentation=^{DeskApp *owner=taskSelf;if(!owner||owner->_hidden||owner->_locked||!owner->_panel.visible||owner->_play.round!=Round::Off)return @{};NSBitmapImageRep *bitmap=deskBitmap((int)NSWidth(owner->_panel.frame)*2,owner->_view.pose);NSImage *image=[[NSImage alloc] initWithSize:bitmap.size];[image addRepresentation:bitmap];return @{@"frame":[NSValue valueWithRect:owner->_panel.frame],@"image":image,@"character":BDCharacterID()};};
    _visits.hostCovered=^(BOOL covered){DeskApp *owner=taskSelf;if(owner){owner->_view.meetingCovered=covered;owner->_view.needsDisplay=YES;if(covered)owner->_panel.ignoresMouseEvents=YES;}};
    _visits.visibilityChanged=^(BOOL visible){DeskApp *owner=taskSelf;if(owner){owner->_visitVisible=visible;owner->_commandOpen=owner->_taskVisible||owner->_visitVisible;if(visible)[owner->_pressDesk interrupt];}};
    NSMenu *main=[NSMenu new];NSMenuItem *edit=[NSMenuItem new];NSMenu *editMenu=[[NSMenu alloc] initWithTitle:@"编辑"];edit.submenu=editMenu;[main addItem:edit];
    for(NSArray *entry in @[@[@"撤销",@"undo:",@"z"],@[@"剪切",@"cut:",@"x"],@[@"复制",@"copy:",@"c"],@[@"粘贴",@"paste:",@"v"],@[@"全选",@"selectAll:",@"a"]])[editMenu addItemWithTitle:entry[0] action:NSSelectorFromString(entry[1]) keyEquivalent:entry[2]];
    NSApp.mainMenu=main;
    [self buildMenu];
    double savedWidth=[prefs() doubleForKey:@"deskWidth"];
    _deskWidth=(savedWidth>=minDeskWidth && savedWidth<=maxDeskWidth)?savedWidth:defaultDeskWidth;
    CGFloat w=round(_deskWidth);
    NSRect r=[self corner:NSMakeSize(w,round(w*artHeight/artWidth)) screen:[self pointerScreen]];
    NSString *saved=[prefs() stringForKey:@"deskOrigin"];
    if(saved){
        NSPoint origin=NSPointFromString(saved);
        r.origin=NSMakePoint(round(origin.x),round(origin.y));
    }
    _panel=[[DeskPanel alloc] initWithContentRect:r styleMask:NSWindowStyleMaskBorderless|NSWindowStyleMaskNonactivatingPanel backing:NSBackingStoreBuffered defer:NO];
    _panel.title=[NSString stringWithFormat:@"同频工位 · %@",BDCharacterName()];_panel.backgroundColor=NSColor.clearColor;_panel.opaque=NO;
    _panel.hasShadow=NO;_panel.hidesOnDeactivate=NO;_panel.level=NSFloatingWindowLevel;
    _panel.ignoresMouseEvents=YES;_panel.releasedWhenClosed=NO;
    _panel.collectionBehavior=NSWindowCollectionBehaviorCanJoinAllSpaces|NSWindowCollectionBehaviorFullScreenAuxiliary|NSWindowCollectionBehaviorStationary|NSWindowCollectionBehaviorIgnoresCycle;
    _view=[[DeskView alloc]initWithFrame:NSMakeRect(0,0,r.size.width,r.size.height)];
    _view.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;_panel.contentView=_view;
    __weak DeskApp *weakSelf=self;
    _pressDesk=[[PressDesk alloc] initWithDefaults:prefs()];
    _pressDesk.changed=^{[weakSelf syncPaper];};[self syncPaper];
    [self buildHUD];
    [self configureCoWork];
    _view.tapped=^(NSPoint p){[weakSelf tapArt:p];};
    _view.zoom=^(CGFloat factor,NSPoint anchor,NSPoint fraction){
        DeskApp *app=weakSelf;
        if(app)[app setDeskWidth:app->_deskWidth*factor at:anchor fraction:fraction];
    };
    _view.dragFinished=^{DeskApp *owner=weakSelf;if(!owner)return;
        NSRect frame=owner->_panel.frame;CGFloat left=CGFLOAT_MAX,right=-CGFLOAT_MAX;
        for(NSScreen *screen in NSScreen.screens){left=MIN(left,NSMinX(screen.visibleFrame));right=MAX(right,NSMaxX(screen.visibleFrame));}
        BOOL visit=NSMinX(frame)<left-32||NSMaxX(frame)>right+32;
        [owner screenChanged:nil];if(visit)[owner openVisits:nil];
    };
    _view.rightClick=^(NSEvent *e){DeskApp *app=weakSelf;if(app)[NSMenu popUpContextMenu:app->_menu withEvent:e forView:app->_view];};
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(panelMoved:) name:NSWindowDidMoveNotification object:_panel];
    [self screenChanged:nil];_mask=deskBitmap(360,Pose{});
    _previousApp=NSWorkspace.sharedWorkspace.frontmostApplication;
    NSNotificationCenter *workspace=NSWorkspace.sharedWorkspace.notificationCenter;
    [workspace addObserver:self selector:@selector(frontApp:) name:NSWorkspaceDidActivateApplicationNotification object:nil];
    for(NSString *name in @[NSWorkspaceWillSleepNotification,NSWorkspaceScreensDidSleepNotification,NSWorkspaceSessionDidResignActiveNotification])
        [workspace addObserver:self selector:@selector(lock:) name:name object:nil];
    for(NSString *name in @[NSWorkspaceDidWakeNotification,NSWorkspaceScreensDidWakeNotification,NSWorkspaceSessionDidBecomeActiveNotification])
        [workspace addObserver:self selector:@selector(wake:) name:name object:nil];
    [NSDistributedNotificationCenter.defaultCenter addObserver:self selector:@selector(lock:) name:@"com.apple.screenIsLocked" object:nil];
    [NSDistributedNotificationCenter.defaultCenter addObserver:self selector:@selector(wake:) name:@"com.apple.screenIsUnlocked" object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(screenChanged:) name:NSApplicationDidChangeScreenParametersNotification object:NSApp];
    [self showIfNeeded];_lastTick=uptime();[self tick];
    for(NSURL *url in _pendingVisits)[_visits openVisitURL:url];_pendingVisits=nil;
    _timer=[NSTimer timerWithTimeInterval:.085 repeats:YES block:^(NSTimer *t){[weakSelf tick];}];_timer.tolerance=.012;
    [NSRunLoop.mainRunLoop addTimer:_timer forMode:NSRunLoopCommonModes];
}
- (void)applicationWillTerminate:(NSNotification *)note { [_cowork hide];[_pressDesk interrupt];[_tasks shutdown];[_visits shutdown];[_input stop]; }
- (BOOL)applicationShouldHandleReopen:(NSApplication *)sender hasVisibleWindows:(BOOL)flag {
    [self revealDesk];[self showIfNeeded];return YES;
}
@end

int main(int argc,const char *argv[]){
    @autoreleasepool {
        NSApplication *app=[NSApplication sharedApplication];
        [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
        Class appClass=DeskApp.class;
        id<NSApplicationDelegate> __attribute__((objc_precise_lifetime)) delegate=[appClass new];
        app.delegate=delegate;
        [app run];(void)delegate;
    }
    return 0;
}

