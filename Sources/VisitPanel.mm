#import "VisitPanel.h"
#import "Characters.h"

@interface BDVisitForm : NSView @end
@implementation BDVisitForm
- (BOOL)isFlipped{return YES;}
@end
@interface BDVisitInput : NSTextView
@property(nonatomic,copy) void (^send)(void);
@end
@implementation BDVisitInput
- (void)keyDown:(NSEvent *)event {if((event.modifierFlags&NSEventModifierFlagCommand)&&event.keyCode==36){if(self.send)self.send();return;}[super keyDown:event];}
@end
@interface BDGuestPanel : NSPanel @end
@implementation BDGuestPanel
- (BOOL)canBecomeKeyWindow{return NO;}
- (BOOL)canBecomeMainWindow{return NO;}
@end
static NSTextField *visitLabel(NSView *v,NSString *s,NSRect r,CGFloat size,BOOL secondary){NSTextField *f=[NSTextField wrappingLabelWithString:s];f.frame=r;f.font=[NSFont systemFontOfSize:size];f.textColor=secondary?NSColor.secondaryLabelColor:NSColor.labelColor;[v addSubview:f];return f;}
static NSButton *visitButton(NSView *v,NSString *s,NSRect r,id target,SEL action){NSButton *b=[NSButton buttonWithTitle:s target:target action:action];b.frame=r;b.bezelStyle=NSBezelStyleRounded;[v addSubview:b];return b;}
static NSURL *visitResources(void){NSBundle *b=NSBundle.mainBundle;if([b.bundleURL.pathExtension isEqual:@"app"])return b.resourceURL;return [b.executableURL.URLByDeletingLastPathComponent.URLByDeletingLastPathComponent URLByAppendingPathComponent:@"Resources"];}
static NSArray<NSImage *> *visitFrames(NSDictionary *packet){NSString *directory=nil;for(NSDictionary *c in BDCharacters())if([c[@"id"] isEqual:packet[@"character"]])directory=c[@"directory"];if(!directory)return @[];
    NSURL *root=[visitResources() URLByAppendingPathComponent:directory];NSMutableArray *frames=[NSMutableArray new];NSString *scene=packet[@"scene"];
    NSUInteger count=[scene isEqual:@"desk"]?1:8;
    for(NSUInteger i=0;i<count;i++){NSString *name=count==1?@"neutral.png":[NSString stringWithFormat:@"scene-%@-%lu.png",scene,(unsigned long)i];NSImage *img=[[NSImage alloc] initWithContentsOfURL:[root URLByAppendingPathComponent:name]];if(img)[frames addObject:img];}return frames;
}
@interface BDGuestView : BDVisitForm
@property(nonatomic) NSArray<NSImage *> *frames;
@property(nonatomic) NSUInteger frameIndex;
@end
@implementation BDGuestView {NSPoint _down,_origin;}
- (BOOL)isOpaque{return NO;}
- (BOOL)acceptsFirstMouse:(NSEvent *)event{return YES;}
- (void)drawRect:(NSRect)dirty {
    [NSColor.windowBackgroundColor setFill];[[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(0,115,320,225) xRadius:14 yRadius:14] fill];
    if(_frames.count)[_frames[_frameIndex%_frames.count] drawInRect:NSMakeRect(85,0,150,112.5) fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1 respectFlipped:YES hints:nil];
}
- (void)mouseDown:(NSEvent *)e {_down=[self.window convertPointToScreen:e.locationInWindow];_origin=self.window.frame.origin;}
- (void)mouseDragged:(NSEvent *)e {NSPoint p=[self.window convertPointToScreen:e.locationInWindow];NSRect f=self.window.frame;f.origin=NSMakePoint(_origin.x+p.x-_down.x,_origin.y+p.y-_down.y);NSScreen *screen=self.window.screen?:NSScreen.screens.firstObject;if(screen){NSRect s=screen.visibleFrame;f.origin.x=MAX(NSMinX(s),MIN(f.origin.x,NSMaxX(s)-f.size.width));f.origin.y=MAX(NSMinY(s),MIN(f.origin.y,NSMaxY(s)-f.size.height));}[self.window setFrameOrigin:f.origin];}
@end
@interface BDGuest : NSObject
@property(nonatomic) BDGuestPanel *window;
@property(nonatomic) BDGuestView *view;
@property(nonatomic) NSDictionary *packet;
@property(nonatomic) NSString *peer;
@property(nonatomic) NSString *controlID;
@property(nonatomic) NSTimeInterval arrived;
@property(nonatomic) NSButton *seen;
@end
@implementation BDGuest @end

@interface BDVisitPanel () <NSWindowDelegate,NSTextViewDelegate,NSTextFieldDelegate,NSSharingServiceDelegate>
@end
@implementation BDVisitPanel {
    BDNearbyVisits *_nearby;
    NSWindow *_compose;
    BDGuestPanel *_inviteWindow;
    BDGuestPanel *_noticeWindow;
    NSTextField *_noticeText;
    NSMutableArray<NSURL *> *_lockedFiles;
    NSTextField *_inviteText,*_inviteName,*_inviteCode,*_name,*_status,*_receipt,*_counter,*_peerHint;
    NSPopUpButton *_devices,*_character,*_scene;
    NSButton *_enabled,*_send,*_airdrop,*_save;
    BDVisitInput *_input;
    NSArray<NSDictionary *> *_peers;
    NSMutableArray<BDGuest *> *_guests;
    NSMutableDictionary<NSString *,NSNumber *> *_opened;
    NSTimer *_timer;
    NSRunningApplication *_returnTo;
    NSSharingService *_sharing;
    NSURL *_shareURL;
    BOOL _locked;
    NSString *_notice;
    NSDictionary *_pendingPacket;
    NSString *_pendingPeer,*_pendingText;
    NSTimeInterval _pendingDeadline;
}
- (instancetype)init {
    NSString *name=[NSUserDefaults.standardUserDefaults stringForKey:@"BeagleDesk.VisitName"]?:NSUserName();
    return [self initWithNearby:[[BDNearbyVisits alloc] initWithName:name]];
}
- (instancetype)initWithNearby:(BDNearbyVisits *)nearby {
    if((self=[super init])){
        _nearby=nearby;_guests=[NSMutableArray new];_opened=[NSMutableDictionary new];_lockedFiles=[NSMutableArray new];
        __weak BDVisitPanel *weak=self;_nearby.changed=^{[weak refresh];};_nearby.receive=^BOOL(NSDictionary *packet,NSString *peer){return [weak showGuest:packet peer:peer];};
        _timer=[NSTimer timerWithTimeInterval:.25 repeats:YES block:^(NSTimer *t){[weak tick];}];_timer.tolerance=.04;[NSRunLoop.mainRunLoop addTimer:_timer forMode:NSRunLoopCommonModes];
        // Remember explicit opt-in; shutdown stops transport without changing the preference.
        [_nearby setEnabled:[NSUserDefaults.standardUserDefaults boolForKey:@"BeagleDesk.VisitEnabled"]];
    }return self;
}
- (BDNearbyVisits *)nearby{return _nearby;}
- (void)showCompose {
    NSRunningApplication *front=NSWorkspace.sharedWorkspace.frontmostApplication;
    if(front.processIdentifier!=NSProcessInfo.processInfo.processIdentifier)_returnTo=front;else if(!_returnTo&&self.previousApp)_returnTo=self.previousApp();
    [NSApp activateIgnoringOtherApps:YES];[_compose makeKeyAndOrderFront:nil];if(self.visibilityChanged)self.visibilityChanged(YES);
}
- (void)open {
    if(!_compose){
        _compose=[[NSWindow alloc] initWithContentRect:NSMakeRect(0,0,560,668) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskMiniaturizable backing:NSBackingStoreBuffered defer:NO];_compose.title=@"桌宠 · 串门带话";_compose.releasedWhenClosed=NO;_compose.delegate=self;[_compose center];
        BDVisitForm *v=[[BDVisitForm alloc] initWithFrame:NSMakeRect(0,0,560,668)];_compose.contentView=v;
        visitLabel(v,@"让宠物替你带句话",NSMakeRect(24,20,512,30),22,NO).font=[NSFont systemFontOfSize:22 weight:NSFontWeightSemibold];
        visitLabel(v,@"选朋友、写句话、点发送；对方接待后，宠物自动到他的桌面。",NSMakeRect(24,59,512,36),13,YES);
        visitLabel(v,@"带话人的昵称",NSMakeRect(24,108,272,19),13,NO);
        _name=[[NSTextField alloc] initWithFrame:NSMakeRect(24,132,272,28)];_name.font=[NSFont systemFontOfSize:13];_name.delegate=self;_name.stringValue=[NSUserDefaults.standardUserDefaults stringForKey:@"BeagleDesk.VisitName"]?:NSUserName();[v addSubview:_name];
        _enabled=[NSButton checkboxWithTitle:@"开启附近串门与接待" target:self action:@selector(toggleNearby:)];_enabled.frame=NSMakeRect(320,132,216,28);[v addSubview:_enabled];
        visitLabel(v,@"去哪台电脑",NSMakeRect(24,178,512,19),13,NO);
        _devices=[[NSPopUpButton alloc] initWithFrame:NSMakeRect(24,202,512,28) pullsDown:NO];_devices.target=self;_devices.action=@selector(selectPeer:);[v addSubview:_devices];
        _peerHint=visitLabel(v,@"双方开启串门，并打开 Wi-Fi 和蓝牙。",NSMakeRect(24,240,512,34),12,YES);
        visitLabel(v,@"带哪只宠物",NSMakeRect(24,288,170,19),13,NO);visitLabel(v,@"出场动作",NSMakeRect(226,288,310,19),13,NO);
        _character=[[NSPopUpButton alloc] initWithFrame:NSMakeRect(24,311,182,28) pullsDown:NO];for(NSDictionary *c in BDCharacters()){[_character addItemWithTitle:c[@"name"]];_character.lastItem.representedObject=c[@"id"];}[v addSubview:_character];
        _scene=[[NSPopUpButton alloc] initWithFrame:NSMakeRect(226,311,310,28) pullsDown:NO];for(NSArray *s in @[@[@"带着工位来",@"desk"],@[@"蹦迪登场",@"disco"],@[@"划水飘来",@"swim"],@[@"摸鱼带话",@"slack"],@[@"躺椅串门",@"lounge"],@[@"吃瓜围观",@"snack"],@[@"崩溃求救",@"meltdown"],@[@"小骨头叫阵",@"fight"]]){[_scene addItemWithTitle:s[0]];_scene.lastItem.representedObject=s[1];}[v addSubview:_scene];
        visitLabel(v,@"要带的话",NSMakeRect(24,358,512,19),13,NO);
        NSScrollView *scroll=[[NSScrollView alloc] initWithFrame:NSMakeRect(24,382,512,104)];scroll.borderType=NSBezelBorder;scroll.hasVerticalScroller=YES;
        _input=[[BDVisitInput alloc] initWithFrame:NSMakeRect(0,0,492,104)];_input.font=[NSFont systemFontOfSize:14];_input.richText=NO;_input.delegate=self;_input.textColor=NSColor.labelColor;_input.backgroundColor=NSColor.textBackgroundColor;_input.textContainerInset=NSMakeSize(8,8);_input.autoresizingMask=NSViewWidthSizable;_input.textContainer.widthTracksTextView=YES;scroll.documentView=_input;[v addSubview:scroll];
        __weak BDVisitPanel *weak=self;_input.send=^{BDVisitPanel *panel=weak;if(panel&&!panel->_pendingPacket)[panel sendNearby:nil];};_compose.initialFirstResponder=_input;
        _counter=visitLabel(v,@"0 / 500 字 · ⌘↩ 发送",NSMakeRect(24,495,512,18),12,YES);
        _status=visitLabel(v,@"",NSMakeRect(24,533,512,36),13,NO);_receipt=visitLabel(v,@"",NSMakeRect(24,575,512,18),12,YES);
        _save=visitButton(v,@"导出带话文件…",NSMakeRect(24,609,138,32),self,@selector(saveVisit:));_airdrop=visitButton(v,@"隔空投送…",NSMakeRect(170,609,126,32),self,@selector(airdrop:));_send=visitButton(v,@"发送带话",NSMakeRect(392,609,144,32),self,@selector(sendNearby:));
        visitLabel(v,@"隔空投送：对方接收后打开带话文件；这种方式没有在线回执。",NSMakeRect(24,645,512,18),11,YES);
    }
    NSDictionary *pet=!_pendingPacket&&self.petSnapshot?self.petSnapshot():nil;
    for(NSMenuItem *i in _character.itemArray)if([i.representedObject isEqual:pet[@"character"]])[_character selectItem:i];
    for(NSMenuItem *i in _scene.itemArray)if([i.representedObject isEqual:pet[@"scene"]])[_scene selectItem:i];
    [self refresh];[self showCompose];[_compose makeFirstResponder:_input];
}
- (void)windowWillClose:(NSNotification *)note {
    if(note.object!=_compose)return;
    [self cancelPending:@"已取消等待，带话仍在这里。"];
    dispatch_async(dispatch_get_main_queue(),^{if(self.visibilityChanged)self.visibilityChanged(NO);for(NSWindow *w in NSApp.windows)if(w!=self->_compose&&w.visible&&w.canBecomeKeyWindow)return;if(NSApp.active&&self->_returnTo&&!self->_returnTo.terminated)[self->_returnTo activateWithOptions:0];});
}
- (void)textDidChange:(NSNotification *)note {_notice=nil;[self controls];}
- (void)controlTextDidChange:(NSNotification *)note {_notice=nil;[self controls];}
- (void)selectPeer:(id)sender {_notice=nil;[self controls];}
- (NSDictionary *)selectedPeer {NSInteger index=_devices.indexOfSelectedItem;return index>=0&&index<(NSInteger)_peers.count?_peers[index]:nil;}
- (void)controls {
    NSError *validation=nil;
    BOOL valid=_input&&_input.string.length<=500&&BDVisitCreate(_name.stringValue,_character.selectedItem.representedObject,_scene.selectedItem.representedObject,_input.string,NSDate.date.timeIntervalSince1970,&validation)!=nil;
    NSDictionary *peer=[self selectedPeer];BOOL waiting=_pendingPacket!=nil;
    _send.title=waiting?@"取消等待":@"发送带话";
    _send.enabled=waiting||(valid&&_nearby.enabled&&([peer[@"state"] isEqual:@"connected"]||[peer[@"state"] isEqual:@"nearby"]));
    _input.editable=!waiting;_name.enabled=!waiting;_character.enabled=!waiting;_scene.enabled=!waiting;_devices.enabled=!waiting&&_peers.count>0;
    _save.enabled=valid&&!waiting;_airdrop.enabled=valid&&!waiting&&_sharing==nil;
    _counter.stringValue=[NSString stringWithFormat:@"%lu / 500 字 · ⌘↩ 发送",(unsigned long)_input.string.length];_counter.textColor=_input.string.length>500?NSColor.systemRedColor:NSColor.secondaryLabelColor;
    if(_name.stringValue.length>32)_status.stringValue=@"昵称超过 32 字，请缩短后发送。";
    else if(_notice)_status.stringValue=_notice;
    else if(_input.string.length>500)_status.stringValue=@"带话超过 500 字，请缩短后发送。";
    else if(_input.string.length&&validation)_status.stringValue=validation.localizedDescription;
    else _status.stringValue=_nearby.status;
    if(!_nearby.enabled)_peerHint.stringValue=@"开启附近串门后寻找朋友；也可直接使用隔空投送。";
    else if(!_peers.count)_peerHint.stringValue=@"还没找到朋友。双方开启串门、Wi-Fi 和蓝牙；也可用隔空投送。";
    else if(waiting)_peerHint.stringValue=@"等朋友点「接待」后自动送出。点「取消等待」可保留文字、继续修改。";
    else if([peer[@"state"] isEqual:@"connected"])_peerHint.stringValue=@"已互相接待。你的带话会直接在对方桌面显示；关闭串门可结束连接。";
    else _peerHint.stringValue=@"写好后点「发送带话」，朋友接待后自动送达；首次接待请核对六位码。";
}
- (void)refresh {
    NSString *selected=[self selectedPeer][@"id"];_peers=_nearby.peers;[_devices removeAllItems];
    for(NSDictionary *p in _peers){NSString *state=[p[@"state"] isEqual:@"connected"]?@"已接待":[p[@"state"] isEqual:@"connecting"]?@"连接中":[p[@"state"] isEqual:@"invited"]?@"待接待":@"附近";[_devices addItemWithTitle:[NSString stringWithFormat:@"%@ · %@",p[@"name"],state]];_devices.lastItem.representedObject=p[@"id"];if([p[@"id"] isEqual:selected])[_devices selectItem:_devices.lastItem];}
    if(!_peers.count)[_devices addItemWithTitle:_nearby.enabled?@"正在寻找附近电脑…":@"请先开启附近串门"];
    _devices.enabled=_peers.count>0;_enabled.state=_nearby.enabled?NSControlStateValueOn:NSControlStateValueOff;
    NSDictionary *last=_nearby.ledger.outgoing.lastObject;NSDictionary *names=@{@"sending":@"宠物在路上…",@"delivered":@"已送达对方桌面",@"seen":@"对方点了「看过了」",@"returned":@"宠物已回家",@"busy":@"对方正忙，暂未接待这次来访",@"uncertain":@"尚未确认送达，请核对后重发"};_receipt.stringValue=last?[NSString stringWithFormat:@"最近一次：%@",names[last[@"state"]]?:@"等待回执"]:@"接待一次后，本次连接中可以继续互相带话。";
    [self resolvePending];[self controls];[self refreshInvitation];
}
- (void)toggleNearby:(id)sender {
    _notice=nil;BOOL enabled=_enabled.state==NSControlStateValueOn;
    [NSUserDefaults.standardUserDefaults setBool:enabled forKey:@"BeagleDesk.VisitEnabled"];
    [_nearby setEnabled:enabled];[self refresh];
}
- (NSDictionary *)packet {
    NSError *error=nil;NSDictionary *p=BDVisitCreate(_name.stringValue,_character.selectedItem.representedObject,_scene.selectedItem.representedObject,_input.string,NSDate.date.timeIntervalSince1970,&error);
    if(!p){_notice=error.localizedDescription;[self controls];}else [NSUserDefaults.standardUserDefaults setObject:_name.stringValue forKey:@"BeagleDesk.VisitName"];
    return p;
}
- (void)cancelPending:(NSString *)notice {
    if(!_pendingPacket)return;
    _pendingPacket=nil;_pendingPeer=nil;_pendingText=nil;_pendingDeadline=0;_notice=notice;[self controls];
}
- (void)resolvePending {
    if(!_pendingPacket)return;
    if(!_nearby.enabled){[self cancelPending:@"串门已关闭，带话已保留。"];return;}
    if(NSDate.date.timeIntervalSince1970>=_pendingDeadline){[self cancelPending:@"朋友还没接待，带话已保留。稍后可重新发送。"];return;}
    NSDictionary *target=nil;for(NSDictionary *peer in _peers)if([peer[@"id"] isEqual:_pendingPeer]){target=peer;break;}
    if([target[@"state"] isEqual:@"connected"]){
        NSDictionary *packet=_pendingPacket;NSString *peer=_pendingPeer,*text=_pendingText;
        // Clear first: sendVisit synchronously notifies observers and can re-enter refresh.
        _pendingPacket=nil;_pendingPeer=nil;_pendingText=nil;_pendingDeadline=0;
        if([_nearby sendVisit:packet toPeer:peer]){if([_input.string isEqual:text])_input.string=@"";}
        else _notice=@"这次没能送出，带话已保留。检查连接后再发送。";
        [self controls];
    }else if(![target[@"state"] isEqual:@"connecting"]){
        [self cancelPending:[NSString stringWithFormat:@"%@ 带话已保留，请稍后重新发送。",_nearby.status]];
    }
}
- (void)sendNearby:(id)sender {
    if(_pendingPacket){[self cancelPending:@"已取消这次带话，文字已保留。"];return;}
    if(!_send.enabled)return;NSDictionary *p=[self packet];if(!p)return;_notice=nil;
    NSDictionary *peer=[self selectedPeer];
    if([peer[@"state"] isEqual:@"connected"]){
        if([_nearby sendVisit:p toPeer:peer[@"id"]])_input.string=@"";
    }else{
        _pendingPacket=p;_pendingPeer=peer[@"id"];_pendingText=[_input.string copy];_pendingDeadline=NSDate.date.timeIntervalSince1970+32;
        [_nearby invitePeer:_pendingPeer];[self refresh];
    }
    [self controls];
}
- (void)saveVisit:(id)sender {
    NSDictionary *p=[self packet];if(!p)return;NSSavePanel *save=NSSavePanel.savePanel;save.allowedFileTypes=@[@"bdvisit"];save.nameFieldStringValue=@"宠物带话.bdvisit";
    [save beginSheetModalForWindow:_compose completionHandler:^(NSModalResponse response){if(response!=NSModalResponseOK)return;NSError *error=nil;BOOL ok=[BDVisitEncode(p) writeToURL:save.URL options:NSDataWritingAtomic error:&error];self->_notice=ok?@"带话文件已导出，15 分钟内让朋友打开。":@"导出失败，请换一个保存位置重试。";[self controls];}];
}
- (void)airdrop:(id)sender {
    NSDictionary *p=[self packet];if(!p)return;
    NSSharingService *service=[NSSharingService sharingServiceNamed:NSSharingServiceNameSendViaAirDrop];
    if(!service){_notice=@"这台 Mac 暂不支持隔空投送，请导出带话文件传给朋友。";[self controls];return;}
    NSURL *dir=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:@"BeagleDeskVisits"] isDirectory:YES];[NSFileManager.defaultManager createDirectoryAtURL:dir withIntermediateDirectories:YES attributes:nil error:nil];_shareURL=[dir URLByAppendingPathComponent:[p[@"id"] stringByAppendingPathExtension:@"bdvisit"]];
    if(![BDVisitEncode(p) writeToURL:_shareURL options:NSDataWritingAtomic error:nil]){_notice=@"带话文件准备失败，请稍后重试。";[self controls];return;}
    if(![service canPerformWithItems:@[_shareURL]]){[NSFileManager.defaultManager removeItemAtURL:_shareURL error:nil];_shareURL=nil;_notice=@"隔空投送暂不可用，请导出带话文件。";[self controls];return;}
    _sharing=service;service.delegate=self;_notice=@"在隔空投送里选朋友的 Mac；对方接收后打开文件就能接待。";[self controls];[service performWithItems:@[_shareURL]];
}
- (void)sharingService:(NSSharingService *)service didShareItems:(NSArray *)items {if(service!=_sharing)return;_notice=@"隔空投送已完成；请让朋友打开收到的带话文件。这种方式没有在线回执。";[self finishSharing];}
- (void)sharingService:(NSSharingService *)service didFailToShareItems:(NSArray *)items error:(NSError *)error {if(service!=_sharing)return;_notice=@"隔空投送未完成，可以重试或导出带话文件。";[self finishSharing];}
- (void)finishSharing {if(_shareURL)[NSFileManager.defaultManager removeItemAtURL:_shareURL error:nil];_shareURL=nil;_sharing.delegate=nil;_sharing=nil;[self controls];}
- (void)refreshInvitation {
    NSDictionary *p=_nearby.invitation;
    if(_locked&&p){[_nearby answerInvitation:NO];return;}
    if(!p){[_inviteWindow orderOut:nil];return;}
    if(!_inviteWindow){_inviteWindow=[[BDGuestPanel alloc] initWithContentRect:NSMakeRect(0,0,350,184) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskNonactivatingPanel backing:NSBackingStoreBuffered defer:NO];_inviteWindow.title=@"有朋友想来串门";_inviteWindow.releasedWhenClosed=NO;_inviteWindow.hidesOnDeactivate=NO;_inviteWindow.level=NSFloatingWindowLevel;_inviteWindow.collectionBehavior=NSWindowCollectionBehaviorCanJoinAllSpaces|NSWindowCollectionBehaviorFullScreenAuxiliary;BDVisitForm *v=[[BDVisitForm alloc] initWithFrame:NSMakeRect(0,0,350,184)];_inviteWindow.contentView=v;
        _inviteName=visitLabel(v,@"",NSMakeRect(20,16,310,20),13,NO);_inviteName.maximumNumberOfLines=1;_inviteName.lineBreakMode=NSLineBreakByTruncatingTail;
        _inviteCode=visitLabel(v,@"",NSMakeRect(20,42,310,24),17,NO);_inviteCode.font=[NSFont systemFontOfSize:17 weight:NSFontWeightSemibold];
        _inviteText=visitLabel(v,@"核对相同的码后点「接待」，宠物就会带着话自动过来。",NSMakeRect(20,78,310,42),13,YES);visitButton(v,@"这次不接待",NSMakeRect(20,136,130,30),self,@selector(decline:));visitButton(v,@"接待",NSMakeRect(218,136,112,30),self,@selector(accept:));
        NSScreen *s=NSScreen.screens.firstObject;NSRect f=_inviteWindow.frame;if(s)f.origin=NSMakePoint(NSMaxX(s.visibleFrame)-f.size.width-20,NSMaxY(s.visibleFrame)-f.size.height-20);[_inviteWindow setFrameOrigin:f.origin];}
    _inviteName.stringValue=[NSString stringWithFormat:@"%@ 想来串门",p[@"name"]];_inviteName.toolTip=p[@"name"];_inviteCode.stringValue=[NSString stringWithFormat:@"核对码 %@",p[@"code"]];[_inviteWindow orderFrontRegardless];
}
- (void)decline:(id)sender {[_nearby answerInvitation:NO];}
- (void)accept:(id)sender {[_nearby answerInvitation:YES];}
- (BOOL)showGuest:(NSDictionary *)packet peer:(NSString *)peer {
    if(_locked||_guests.count>=3)return NO;
    NSArray *frames=visitFrames(packet);if(!frames.count)return NO;
    BDGuest *g=[BDGuest new];g.packet=packet;g.peer=peer;g.controlID=NSUUID.UUID.UUIDString;g.arrived=NSDate.date.timeIntervalSince1970;
    g.window=[[BDGuestPanel alloc] initWithContentRect:NSMakeRect(0,0,320,340) styleMask:NSWindowStyleMaskBorderless|NSWindowStyleMaskNonactivatingPanel backing:NSBackingStoreBuffered defer:NO];g.window.title=[NSString stringWithFormat:@"%@ 的宠物来带话",packet[@"name"]];g.window.backgroundColor=NSColor.clearColor;g.window.opaque=NO;g.window.hasShadow=NO;g.window.hidesOnDeactivate=NO;g.window.level=NSFloatingWindowLevel;g.window.releasedWhenClosed=NO;g.window.collectionBehavior=NSWindowCollectionBehaviorCanJoinAllSpaces|NSWindowCollectionBehaviorFullScreenAuxiliary|NSWindowCollectionBehaviorIgnoresCycle;
    g.view=[[BDGuestView alloc] initWithFrame:NSMakeRect(0,0,320,340)];g.view.frames=frames;g.window.contentView=g.view;
    NSTextField *sender=visitLabel(g.view,[NSString stringWithFormat:@"%@ 托我带句话",packet[@"name"]],NSMakeRect(16,129,288,19),13,NO);sender.font=[NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];sender.maximumNumberOfLines=1;sender.lineBreakMode=NSLineBreakByTruncatingTail;sender.toolTip=packet[@"name"];
    NSScrollView *scroll=[[NSScrollView alloc] initWithFrame:NSMakeRect(16,157,288,109)];scroll.hasVerticalScroller=YES;scroll.drawsBackground=NO;NSTextView *text=[[NSTextView alloc] initWithFrame:NSMakeRect(0,0,272,109)];text.string=packet[@"message"];text.editable=NO;text.selectable=NO;text.drawsBackground=NO;text.font=[NSFont systemFontOfSize:14];text.textColor=NSColor.labelColor;text.textContainerInset=NSMakeSize(0,3);text.autoresizingMask=NSViewWidthSizable;text.textContainer.widthTracksTextView=YES;scroll.documentView=text;[g.view addSubview:scroll];
    visitLabel(g.view,@"可拖动 · 10 分钟后自动回家",NSMakeRect(16,274,288,18),11,YES);
    g.seen=visitButton(g.view,@"看过了",NSMakeRect(16,299,116,30),self,@selector(seen:));g.seen.identifier=g.controlID;NSButton *home=visitButton(g.view,@"送它回家",NSMakeRect(168,299,136,30),self,@selector(home:));home.identifier=g.controlID;
    NSScreen *s=NSScreen.screens.firstObject;NSRect f=g.window.frame;if(s)f.origin=NSMakePoint(NSMinX(s.visibleFrame)+14+_guests.count*28,NSMinY(s.visibleFrame)+8+_guests.count*28);[g.window setFrameOrigin:f.origin];[_guests addObject:g];[g.window orderFrontRegardless];return YES;
}
- (void)seen:(NSButton *)sender {for(BDGuest *g in _guests)if([g.controlID isEqual:sender.identifier]){g.seen.title=@"已看过";g.seen.enabled=NO;if(g.peer.length)[_nearby receipt:@"seen" visit:g.packet[@"id"] peer:g.peer];return;}}
- (void)returnGuest:(BDGuest *)g {if(g.peer.length)[_nearby receipt:@"returned" visit:g.packet[@"id"] peer:g.peer];[g.window orderOut:nil];[_guests removeObject:g];}
- (void)home:(NSButton *)sender {for(BDGuest *g in [_guests copy])if([g.controlID isEqual:sender.identifier]){[self returnGuest:g];return;}}
- (void)tick {
    [_nearby tick];[self resolvePending];NSTimeInterval now=NSDate.date.timeIntervalSince1970;
    for(BDGuest *g in [_guests copy]){if(now-g.arrived>=600){[self returnGuest:g];continue;}NSUInteger frame=NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion?0:(NSUInteger)((now-g.arrived)*4)%MAX(g.view.frames.count,1ul);if(g.view.frameIndex!=frame){g.view.frameIndex=frame;g.view.needsDisplay=YES;}}
}
- (void)openVisitURL:(NSURL *)url {
    if(!url.isFileURL)return;
    if(_locked){if(_lockedFiles.count<3&&![_lockedFiles containsObject:url])[_lockedFiles addObject:url];return;}
    NSFileHandle *handle=[NSFileHandle fileHandleForReadingFromURL:url error:nil];NSData *data=[handle readDataUpToLength:8193 error:nil];[handle closeFile];NSError *error=nil;NSDictionary *p=BDVisitDecode(data,NSDate.date.timeIntervalSince1970,&error);
    if(![p[@"kind"] isEqual:@"visit"]){[self passiveNotice:error.localizedDescription?:@"这不是宠物带话文件。"];return;}
    NSTimeInterval now=NSDate.date.timeIntervalSince1970;for(NSString *key in _opened.allKeys)if(now-_opened[key].doubleValue>1800)[_opened removeObjectForKey:key];
    if(_opened[p[@"id"]])return;
    if([self showGuest:p peer:@""]){_opened[p[@"id"]]=@(now);if(_opened.count>256)[_opened removeObjectForKey:_opened.allKeys.firstObject];}
    else {[self passiveNotice:@"桌面已有三位来访，请先送一位回家再打开文件。"];}
}
- (void)passiveNotice:(NSString *)text {
    _notice=text;[self controls];
    if(!_noticeWindow){_noticeWindow=[[BDGuestPanel alloc] initWithContentRect:NSMakeRect(0,0,350,116) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskNonactivatingPanel backing:NSBackingStoreBuffered defer:NO];_noticeWindow.title=@"宠物带话";_noticeWindow.releasedWhenClosed=NO;_noticeWindow.hidesOnDeactivate=NO;_noticeWindow.level=NSFloatingWindowLevel;BDVisitForm *v=[[BDVisitForm alloc] initWithFrame:NSMakeRect(0,0,350,116)];_noticeWindow.contentView=v;_noticeText=visitLabel(v,@"",NSMakeRect(20,16,310,54),13,NO);visitButton(v,@"知道了",NSMakeRect(218,78,112,30),self,@selector(dismissNotice:));}
    _noticeText.stringValue=text;NSScreen *s=NSScreen.screens.firstObject;NSRect f=_noticeWindow.frame;if(s)f.origin=NSMakePoint(NSMaxX(s.visibleFrame)-f.size.width-20,NSMaxY(s.visibleFrame)-f.size.height-20);[_noticeWindow setFrameOrigin:f.origin];[_noticeWindow orderFrontRegardless];
}
- (void)dismissNotice:(id)sender {[_noticeWindow orderOut:nil];}
- (void)setLocked:(BOOL)locked {_locked=locked;if(locked){[self cancelPending:@"等待已取消，解锁后可继续发送。"];[_noticeWindow orderOut:nil];[_compose orderOut:nil];if(self.visibilityChanged)self.visibilityChanged(NO);if(_nearby.invitation)[_nearby answerInvitation:NO];}for(BDGuest *g in _guests)if(locked)[g.window orderOut:nil];else [g.window orderFrontRegardless];[self refreshInvitation];if(!locked){NSArray *urls=[_lockedFiles copy];[_lockedFiles removeAllObjects];for(NSURL *url in urls)[self openVisitURL:url];}}
- (void)shutdown {[self cancelPending:@"等待已取消，文字已保留。"];[_timer invalidate];_timer=nil;for(BDGuest *g in [_guests copy])[self returnGuest:g];[_nearby stop];[_compose orderOut:nil];[_inviteWindow orderOut:nil];[_noticeWindow orderOut:nil];[_lockedFiles removeAllObjects];[self finishSharing];}
@end
