#import "TaskPanel.h"

@interface BDForm : NSView @end
@implementation BDForm
- (BOOL)isFlipped {return YES;}
@end
@interface BDInput : NSTextView
@property(nonatomic,copy) void (^send)(void);
@end
@implementation BDInput
- (void)keyDown:(NSEvent *)event {if((event.modifierFlags&NSEventModifierFlagCommand)&&event.keyCode==36){if(self.send)self.send();return;}[super keyDown:event];}
@end
static NSString *stateName(NSString *state) {return @{@"idle":@"准备开工",@"thinking":@"正在思考…",@"running":@"正在执行…",@"awaiting_confirmation":@"等待你确认操作",@"succeeded":@"已完成",@"failed":@"未完成",@"cancelled":@"已停止"}[state]?:state;}
static NSTextField *label(NSView *view,NSString *text,NSRect rect,BOOL secondary) {NSTextField *f=[NSTextField wrappingLabelWithString:text];f.frame=rect;f.font=[NSFont systemFontOfSize:secondary?12:13];f.textColor=secondary?NSColor.secondaryLabelColor:NSColor.labelColor;[view addSubview:f];return f;}
static NSButton *button(NSView *view,NSString *text,NSRect rect,id target,SEL action){NSButton *b=[NSButton buttonWithTitle:text target:target action:action];b.frame=rect;b.bezelStyle=NSBezelStyleRounded;[view addSubview:b];return b;}
static NSTextField *field(NSView *view,NSString *title,NSString *hint,CGFloat y,BOOL secret){label(view,title,NSMakeRect(24,y,492,19),NO);NSTextField *f=secret?[[NSSecureTextField alloc] initWithFrame:NSMakeRect(24,y+24,492,28)]:[[NSTextField alloc] initWithFrame:NSMakeRect(24,y+24,492,28)];f.placeholderString=hint;f.font=[NSFont systemFontOfSize:13];[view addSubview:f];return f;}

@interface BDTaskPanel () <NSWindowDelegate, NSTextViewDelegate>
@end
@implementation BDTaskPanel {
    BDConfig *_config;BDHTTP *_http;NSWindow *_chat,*_settings;NSTextView *_transcript;BDInput *_input;
    NSTextField *_status,*_settingStatus,*_approval,*_endpoint,*_model,*_apiKey,*_botName,*_appId,*_appSecret;
    NSButton *_send,*_cancel,*_confirm,*_reject,*_clear,*_test,*_saveBot,*_deleteBot,*_saveModel,*_clearModel;
    NSPopUpButton *_profiles;NSArray *_profileIds;NSString *_editingId;BDFeishu *_tester;NSUInteger _testGeneration;
    NSRunningApplication *_returnTo;BOOL _testing;
    NSTabView *_tabs;NSSegmentedControl *_settingsSections;
}
- (instancetype)initWithConfig:(BDConfig *)config {
    if((self=[super init])){_config=config;_http=[BDHTTP new];_engine=[[BDTaskEngine alloc] initWithConfig:config transport:_http];__weak BDTaskPanel *weakSelf=self;_engine.changed=^{[weakSelf refresh];};}return self;
}
- (NSWindow *)window:(NSString *)title size:(NSSize)size {
    NSWindow *w=[[NSWindow alloc] initWithContentRect:NSMakeRect(0,0,size.width,size.height) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskMiniaturizable backing:NSBackingStoreBuffered defer:NO];w.title=title;w.releasedWhenClosed=NO;w.delegate=self;[w center];return w;
}
- (void)show:(NSWindow *)window {
    NSRunningApplication *front=NSWorkspace.sharedWorkspace.frontmostApplication;
    if(front.processIdentifier!=NSProcessInfo.processInfo.processIdentifier)_returnTo=front;
    else if(!_returnTo&&self.previousApp)_returnTo=self.previousApp();
    [NSApp activateIgnoringOtherApps:YES];[window makeKeyAndOrderFront:nil];if(self.visibilityChanged)self.visibilityChanged(YES);
}
- (void)windowWillClose:(NSNotification *)notification {
    NSWindow *window=notification.object;
    if(window==_settings){++_testGeneration;[_tester cancel];_tester=nil;_testing=NO;}
    dispatch_async(dispatch_get_main_queue(),^{
        BOOL visible=self->_chat.visible||self->_settings.visible;if(self.visibilityChanged)self.visibilityChanged(visible);if(visible)return;
        for(NSWindow *w in NSApp.windows)if(w!=window&&w.visible&&w.canBecomeKeyWindow)return;
        if(NSApp.active&&self->_returnTo&&!self->_returnTo.terminated)[self->_returnTo activateWithOptions:0];
    });
}
- (void)openChat {
    if(!_chat){_chat=[self window:@"桌宠 · 任务工位" size:NSMakeSize(600,720)];BDForm *v=[[BDForm alloc] initWithFrame:NSMakeRect(0,0,600,720)];_chat.contentView=v;
        label(v,@"交给桌宠",NSMakeRect(24,20,380,30),NO).font=[NSFont systemFontOfSize:22 weight:NSFontWeightSemibold];
        button(v,@"模型与机器人设置…",NSMakeRect(394,19,182,30),self,@selector(settings:));
        _status=label(v,@"准备开工",NSMakeRect(24,59,552,22),YES);
        NSScrollView *scroll=[[NSScrollView alloc] initWithFrame:NSMakeRect(24,90,552,342)];scroll.hasVerticalScroller=YES;scroll.borderType=NSBezelBorder;
        _transcript=[[NSTextView alloc] initWithFrame:NSMakeRect(0,0,532,342)];_transcript.editable=NO;_transcript.selectable=YES;_transcript.font=[NSFont systemFontOfSize:13];_transcript.textColor=NSColor.labelColor;_transcript.backgroundColor=NSColor.textBackgroundColor;_transcript.textContainerInset=NSMakeSize(12,12);_transcript.autoresizingMask=NSViewWidthSizable;_transcript.textContainer.widthTracksTextView=YES;scroll.documentView=_transcript;[v addSubview:scroll];
        _approval=label(v,@"",NSMakeRect(24,444,552,96),NO);_approval.selectable=YES;
        _reject=button(v,@"不发送",NSMakeRect(384,538,88,30),self,@selector(reject:));_confirm=button(v,@"确认发送",NSMakeRect(476,538,100,30),self,@selector(confirm:));
        NSScrollView *inputScroll=[[NSScrollView alloc] initWithFrame:NSMakeRect(24,578,552,72)];inputScroll.borderType=NSBezelBorder;inputScroll.hasVerticalScroller=YES;
        _input=[[BDInput alloc] initWithFrame:NSMakeRect(0,0,532,72)];_input.font=[NSFont systemFontOfSize:14];_input.textContainerInset=NSMakeSize(8,8);_input.textColor=NSColor.labelColor;_input.backgroundColor=NSColor.textBackgroundColor;_input.richText=NO;_input.delegate=self;_input.autoresizingMask=NSViewWidthSizable;_input.textContainer.widthTracksTextView=YES;inputScroll.documentView=_input;[v addSubview:inputScroll];
        _clear=button(v,@"清空记录",NSMakeRect(24,665,90,30),self,@selector(clear:));_cancel=button(v,@"停止",NSMakeRect(376,665,90,30),self,@selector(cancel:));_send=button(v,@"交给桌宠",NSMakeRect(476,665,100,30),self,@selector(send:));
        label(v,@"⌘↩ 提交 · 记录仅存本机",NSMakeRect(130,672,235,18),YES);__weak BDTaskPanel *weakSelf=self;_input.send=^{[weakSelf send:nil];};_chat.initialFirstResponder=_input;
    }[self refresh];[self show:_chat];[_chat makeFirstResponder:_input];
}
- (void)textDidChange:(NSNotification *)note {[self refreshControls];}
- (void)refreshControls {
    BOOL busy=_engine.busy,locked=busy||_testing;
    NSString *text=[_input.string stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    _send.enabled=!locked&&text.length>0&&text.length<=12000;_cancel.enabled=busy;_clear.enabled=!busy;_input.editable=!busy;
    BOOL pending=_engine.pendingWrite!=nil;_confirm.hidden=!pending;_reject.hidden=!pending;_approval.hidden=!pending;
    _profiles.enabled=!locked;BOOL selected=_profiles&&_profileIds.count&&_profiles.indexOfSelectedItem>=0&&[_profileIds[_profiles.indexOfSelectedItem] length]>0;
    _saveBot.enabled=!locked&&selected;_deleteBot.enabled=!locked&&_editingId.length>0;_test.enabled=!locked&&_editingId.length>0;
    _saveModel.enabled=!locked;_clearModel.enabled=!locked;
    _endpoint.enabled=_model.enabled=_apiKey.enabled=!locked;
    _botName.enabled=_appId.enabled=_appSecret.enabled=!locked&&selected;
    if(text.length>12000)_status.stringValue=@"输入超过 12,000 字，请缩短后提交。";
    else {NSDictionary *profile=[_config activeProfile];NSString *channel=_engine.busy?(_engine.history.lastObject[@"channel"]?:@"仅本地"):(profile?profile[@"name"]:@"仅本地");_status.stringValue=[NSString stringWithFormat:@"%@ · 渠道：%@",stateName(_engine.state),channel];}
}

- (void)refresh {
    NSDictionary *profile=[_config activeProfile];NSString *channel=_engine.busy?(_engine.history.lastObject[@"channel"]?:@"仅本地"):(profile?profile[@"name"]:@"仅本地");_status.stringValue=[NSString stringWithFormat:@"%@ · 渠道：%@",stateName(_engine.state),channel];
    NSMutableAttributedString *text=[NSMutableAttributedString new];
    if(!_engine.history.count)[text appendAttributedString:[[NSAttributedString alloc] initWithString:@"试试「写稿 30 分钟」：不用配置就能让桌宠一起开工。\n\n配置模型后，可以让桌宠整理想法、读取授权的飞书文档，或起草并发送消息。\n\n先在设置里填写你自己的模型和机器人。" attributes:@{NSFontAttributeName:[NSFont systemFontOfSize:14],NSForegroundColorAttributeName:NSColor.secondaryLabelColor}]];
    for(NSDictionary *r in _engine.history){NSString *idPart=[r[@"id"] substringToIndex:MIN(8,[r[@"id"] length])];NSString *heading=[NSString stringWithFormat:@"你 · %@\n",idPart];[text appendAttributedString:[[NSAttributedString alloc] initWithString:heading attributes:@{NSFontAttributeName:[NSFont systemFontOfSize:12 weight:NSFontWeightSemibold],NSForegroundColorAttributeName:NSColor.secondaryLabelColor}]];
        NSString *body=[NSString stringWithFormat:@"%@\n\n",r[@"input"]];
        [text appendAttributedString:[[NSAttributedString alloc] initWithString:body attributes:@{NSFontAttributeName:[NSFont systemFontOfSize:13],NSForegroundColorAttributeName:NSColor.labelColor}]];
        for(NSDictionary *event in r[@"events"]){NSString *audit=[NSString stringWithFormat:@"%@ · %@\n%@\n\n",event[@"status"],event[@"tool"],event[@"detail"]];[text appendAttributedString:[[NSAttributedString alloc] initWithString:audit attributes:@{NSFontAttributeName:[NSFont systemFontOfSize:12],NSForegroundColorAttributeName:NSColor.secondaryLabelColor}]];}
        NSString *result=[NSString stringWithFormat:@"桌宠 · %@ · %@\n%@%@\n\n",stateName(r[@"state"]),r[@"channel"]?:@"本地",[r[@"output"] length]?r[@"output"]:@"正在处理这次任务。",r[@"storageWarning"]?[NSString stringWithFormat:@"\n%@",r[@"storageWarning"]]:@""];
        [text appendAttributedString:[[NSAttributedString alloc] initWithString:result attributes:@{NSFontAttributeName:[NSFont systemFontOfSize:13],NSForegroundColorAttributeName:NSColor.labelColor}]];

    }
    [_transcript.textStorage setAttributedString:text];[_transcript scrollRangeToVisible:NSMakeRange(text.length,0)];
    NSDictionary *pending=_engine.pendingWrite;
    if(pending){NSDictionary *args=pending[@"arguments"];BOOL sending=[pending[@"tool"] isEqual:@"feishu_send_message"];
        _confirm.title=sending?@"确认发送":@"确认执行";_reject.title=sending?@"不发送":@"不执行";
        NSString *preview=sending?args[@"text"]:[[NSString alloc] initWithData:[NSJSONSerialization dataWithJSONObject:args options:NSJSONWritingPrettyPrinted|NSJSONWritingSortedKeys error:nil] encoding:NSUTF8StringEncoding];
        _approval.stringValue=sending?[NSString stringWithFormat:@"机器人：%@\n接收：%@（%@）\n请核对上方完整消息，然后确认。",pending[@"profile"],args[@"receive_id"],args[@"receive_id_type"]]:[NSString stringWithFormat:@"渠道：%@\n操作：%@\n请核对上方全部参数，然后确认。",pending[@"profile"],pending[@"tool"]];
        NSAttributedString *write=[[NSAttributedString alloc] initWithString:[NSString stringWithFormat:@"待确认的%@\n%@\n",sending?@"完整消息":@"操作参数",preview] attributes:@{NSFontAttributeName:[NSFont systemFontOfSize:13],NSForegroundColorAttributeName:NSColor.labelColor}];[_transcript.textStorage appendAttributedString:write];[_transcript scrollRangeToVisible:NSMakeRange(_transcript.string.length,0)];}

    [self refreshControls];if(self.activityChanged)self.activityChanged(_engine.state);
}
- (void)send:(id)sender {if(_engine.busy||_testing)return;NSString *text=[_input.string copy];if(!text.length||text.length>12000){[self refreshControls];return;}_input.string=@"";[_engine submit:text];}
- (void)cancel:(id)sender {[_engine cancel];}
- (void)clear:(id)sender {[_engine clearHistory];}
- (void)confirm:(id)sender {[_engine approveWrite:YES];}
- (void)reject:(id)sender {[_engine approveWrite:NO];}
- (void)settings:(id)sender {[self openSettings];}
- (void)openSettings {
    if(!_settings){_settings=[self window:@"桌宠 · 模型与机器人设置" size:NSMakeSize(560,700)];BDForm *root=[[BDForm alloc] initWithFrame:NSMakeRect(0,0,560,700)];_settings.contentView=root;
        label(root,@"自己的模型，自己的机器人",NSMakeRect(24,20,510,28),NO).font=[NSFont systemFontOfSize:20 weight:NSFontWeightSemibold];
        label(root,@"密钥保存在 macOS 钥匙串。留空保留已有密钥；更换服务或 App ID 时需重新填写。",NSMakeRect(24,57,512,34),YES);
        _settingsSections=[NSSegmentedControl segmentedControlWithLabels:@[@"模型",@"飞书机器人"] trackingMode:NSSegmentSwitchTrackingSelectOne target:self action:@selector(selectSettingsSection:)];
        _settingsSections.frame=NSMakeRect(24,100,512,28);_settingsSections.selectedSegment=0;[root addSubview:_settingsSections];
        NSTabView *tabs=[[NSTabView alloc] initWithFrame:NSMakeRect(12,136,536,480)];_tabs=tabs;tabs.tabViewType=NSNoTabsNoBorder;
        NSTabViewItem *modelTab=[[NSTabViewItem alloc] initWithIdentifier:@"model"];modelTab.label=@"模型";BDForm *mv=[[BDForm alloc] initWithFrame:NSMakeRect(0,0,540,480)];modelTab.view=mv;
        _endpoint=field(mv,@"OpenAI 兼容 API 基础地址",@"https://api.openai.com/v1",24,NO);
        _model=field(mv,@"模型名称",@"填写服务提供方的模型 ID",98,NO);
        _apiKey=field(mv,@"API Key",@"输入新密钥；留空保留",172,YES);
        label(mv,@"使用支持 Chat Completions + 工具调用的服务。地址应包含 /v1，不含 /chat/completions。本地 localhost 服务可用 HTTP、可不填密钥。",NSMakeRect(24,252,492,58),YES);
        _saveModel=button(mv,@"保存模型",NSMakeRect(390,338,126,32),self,@selector(saveModel:));_clearModel=button(mv,@"移除模型密钥",NSMakeRect(24,338,146,32),self,@selector(clearModel:));
        label(mv,@"工作状态指令在离线时也能执行。模型任务会把本次输入及工具返回的内容发给你配置的模型服务。",NSMakeRect(24,402,492,60),YES);[tabs addTabViewItem:modelTab];
        NSTabViewItem *botTab=[[NSTabViewItem alloc] initWithIdentifier:@"feishu"];botTab.label=@"飞书机器人";BDForm *bv=[[BDForm alloc] initWithFrame:NSMakeRect(0,0,540,480)];botTab.view=bv;
        label(bv,@"当前执行渠道",NSMakeRect(24,18,492,19),NO);_profiles=[[NSPopUpButton alloc] initWithFrame:NSMakeRect(24,43,492,28) pullsDown:NO];_profiles.target=self;_profiles.action=@selector(selectProfile:);[bv addSubview:_profiles];
        _botName=field(bv,@"配置名称",@"如：我的工作机器人",91,NO);_appId=field(bv,@"飞书自建应用 App ID",@"cli_…",160,NO);_appSecret=field(bv,@"App Secret",@"输入新密钥；留空保留",229,YES);
        _deleteBot=button(bv,@"删除此配置",NSMakeRect(24,310,122,32),self,@selector(deleteBot:));_test=button(bv,@"测试身份",NSMakeRect(260,310,114,32),self,@selector(testBot:));_saveBot=button(bv,@"保存并启用",NSMakeRect(382,310,134,32),self,@selector(saveBot:));
        label(bv,@"在飞书开放平台创建自己的企业自建应用，开启机器人能力并发布。按用途申请消息、群列表、docx 读取权限，并给机器人资源访问权限。测试只查询身份，不发送消息。",NSMakeRect(24,368,492,74),YES);
        label(bv,@"切换为「仅本地」后，任务不会使用飞书。新机器人需先保存再测试。",NSMakeRect(24,448,492,36),YES);[tabs addTabViewItem:botTab];[root addSubview:tabs];
        _settingStatus=label(root,@"先保存配置，再测试机器人身份。",NSMakeRect(24,637,512,48),YES);
    }
    NSDictionary *model=_config.data[@"model"];_endpoint.stringValue=model[@"endpoint"]?:@"";_model.stringValue=model[@"name"]?:@"";_apiKey.stringValue=@"";[self reloadProfiles];[self refreshControls];[self show:_settings];
}
- (void)selectSettingsSection:(NSSegmentedControl *)sender {[_tabs selectTabViewItemAtIndex:sender.selectedSegment];}
- (void)settingMessage:(NSString *)message error:(BOOL)error {_settingStatus.stringValue=message;_settingStatus.textColor=error?NSColor.systemRedColor:NSColor.secondaryLabelColor;}
- (void)reloadProfiles {
    [_profiles removeAllItems];NSMutableArray *ids=[NSMutableArray arrayWithObject:@""];[_profiles addItemWithTitle:@"仅本地（不接入飞书）"];
    for(NSDictionary *p in _config.data[@"profiles"]){[ids addObject:p[@"id"]];[_profiles addItemWithTitle:p[@"name"]];}
    [ids addObject:@"new"];[_profiles addItemWithTitle:@"＋ 添加自己的机器人…"];_profileIds=ids;
    NSInteger index=[ids indexOfObject:_config.data[@"activeProfile"]];if(index==NSNotFound)index=0;[_profiles selectItemAtIndex:index];[self loadProfile];
}
- (void)loadProfile {
    NSString *pid=_profileIds[_profiles.indexOfSelectedItem];_editingId=([pid isEqual:@"new"]||!pid.length)?nil:pid;NSDictionary *selected=nil;
    for(NSDictionary *p in _config.data[@"profiles"])if([p[@"id"] isEqual:pid])selected=p;
    _botName.stringValue=selected[@"name"]?:@"";_appId.stringValue=selected[@"appId"]?:@"";_appSecret.stringValue=@"";BOOL local=!pid.length;_botName.enabled=!local;_appId.enabled=!local;_appSecret.enabled=!local;[self refreshControls];
}
- (void)selectProfile:(id)sender {
    if(_engine.busy||_testing)return;[self loadProfile];NSString *pid=_profileIds[_profiles.indexOfSelectedItem];
    if([pid isEqual:@"new"]){[self settingMessage:@"填写自己的 App ID / Secret，然后保存并启用。" error:NO];return;}
    NSMutableDictionary *next=[_config.data mutableCopy];next[@"activeProfile"]=pid;NSError *error=nil;
    if(![_config commit:next secrets:@{} error:&error]){[self reloadProfiles];[self settingMessage:error.localizedDescription error:YES];return;}
    [self settingMessage:pid.length?@"已切换机器人；下一次任务使用此配置。":@"已切换为仅本地。" error:NO];[self refresh];
}
- (NSString *)trim:(NSTextField *)f {return [f.stringValue stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];}
- (void)saveModel:(id)sender {
    if(_engine.busy||_testing)return;NSString *endpoint=[self trim:_endpoint],*model=[self trim:_model];NSURL *url=[NSURL URLWithString:endpoint];BOOL local=[@[@"localhost",@"127.0.0.1",@"::1",@"[::1]"] containsObject:url.host];
    if(!model.length||!url.host.length||url.user.length||url.password.length||url.query.length||url.fragment.length||(![url.scheme isEqual:@"https"]&&!(local&&[url.scheme isEqual:@"http"]))){[self settingMessage:@"请输入模型名称和有效的 HTTPS 基础地址（本地模型允许 HTTP）。" error:YES];return;}
    NSString *key=[self trim:_apiKey];NSURL *oldURL=[NSURL URLWithString:_config.data[@"model"][@"endpoint"]];BOOL changed=![(oldURL.host?:@"") isEqual:url.host]||![(oldURL.scheme?:@"") isEqual:url.scheme]||![(oldURL.port?:@0) isEqual:(url.port?:@0)];
    if(!local&&!key.length&&(changed||![_config secret:@"model.apiKey"].length)){[self settingMessage:@"首次配置或更换模型服务时，请填写该服务对应的 API Key。" error:YES];return;}
    NSMutableDictionary *next=[_config.data mutableCopy];next[@"model"]=@{@"endpoint":endpoint,@"name":model};NSDictionary *secrets=key.length?@{@"model.apiKey":key}:(changed?@{@"model.apiKey":@""}:@{});NSError *error=nil;
    if(![_config commit:next secrets:secrets error:&error]){[self settingMessage:error.localizedDescription error:YES];return;}_apiKey.stringValue=@"";[self settingMessage:@"模型配置已保存，可以回任务工位提交任务。" error:NO];
}
- (void)clearModel:(id)sender {if(_engine.busy||_testing)return;NSError *error=nil;if(![_config setSecret:@"" account:@"model.apiKey" error:&error]){[self settingMessage:error.localizedDescription error:YES];return;}_apiKey.stringValue=@"";[self settingMessage:@"模型密钥已从钥匙串移除。" error:NO];}
- (void)saveBot:(id)sender {
    if(_engine.busy||_testing)return;NSString *pid=_profileIds[_profiles.indexOfSelectedItem];if(!pid.length){[self settingMessage:@"请先选择添加机器人。" error:NO];return;}
    NSString *name=[self trim:_botName],*appId=[self trim:_appId],*secret=[self trim:_appSecret];if(!name.length||name.length>80||![appId hasPrefix:@"cli_"]||appId.length>100){[self settingMessage:@"请填写配置名称和以 cli_ 开头的飞书 App ID。" error:YES];return;}
    NSString *newId=_editingId?:NSUUID.UUID.UUIDString;NSString *account=[@"feishu." stringByAppendingString:newId];NSDictionary *oldProfile=nil;for(NSDictionary *p in _config.data[@"profiles"])if([p[@"id"] isEqual:newId])oldProfile=p;
    if(!secret.length&&(!oldProfile||![oldProfile[@"appId"] isEqual:appId]||![_config secret:account].length)){[self settingMessage:@"新机器人或更换 App ID 时必须填写对应 App Secret。" error:YES];return;}
    NSError *error=nil;
    NSMutableDictionary *next=[_config.data mutableCopy];NSMutableArray *profiles=[_config.data[@"profiles"] mutableCopy];if(oldProfile)[profiles removeObject:oldProfile];[profiles addObject:@{@"id":newId,@"name":name,@"type":@"feishu",@"appId":appId}];next[@"profiles"]=profiles;next[@"activeProfile"]=newId;
    if(![_config commit:next secrets:secret.length?@{account:secret}:@{} error:&error]){[self settingMessage:error.localizedDescription error:YES];return;}[self reloadProfiles];[self settingMessage:@"机器人已保存并启用。点击「测试身份」核对它是谁。" error:NO];[self refresh];
}
- (void)deleteBot:(id)sender {
    if(_engine.busy||_testing||!_editingId.length)return;NSString *pid=_editingId;NSError *error=nil;
    NSMutableDictionary *next=[_config.data mutableCopy];NSMutableArray *profiles=[NSMutableArray array];for(NSDictionary *p in _config.data[@"profiles"])if(![p[@"id"] isEqual:pid])[profiles addObject:p];next[@"profiles"]=profiles;next[@"activeProfile"]=@"";
    if(![_config commit:next secrets:@{[@"feishu." stringByAppendingString:pid]:@""} error:&error]){[self settingMessage:error.localizedDescription error:YES];return;}[self reloadProfiles];[self settingMessage:@"已删除此配置与密钥，切回仅本地。" error:NO];[self refresh];
}
- (void)testBot:(id)sender {
    if(_engine.busy||_testing||!_editingId.length)return;NSDictionary *profile=[_config activeProfile];NSString *secret=[_config secret:[@"feishu." stringByAppendingString:profile[@"id"]]];
    if(!secret.length){[self settingMessage:@"App Secret 无法读取，请重新填写并保存。" error:YES];return;}_testing=YES;NSUInteger generation=++_testGeneration;_tester=[[BDFeishu alloc] initWithProfile:profile secret:secret transport:_http];[self settingMessage:@"正在鉴权并读取机器人真实身份…" error:NO];[self refreshControls];
    [_tester test:^(id result,NSError *error){if(generation!=self->_testGeneration)return;self->_testing=NO;self->_tester=nil;[self settingMessage:error?error.localizedDescription:[NSString stringWithFormat:@"已连接机器人「%@」。身份测试通过；实际读写还需对应资源权限。",result[@"name"]] error:error!=nil];[self refreshControls];}];
}
- (void)shutdown {[_engine cancel];[_tester cancel];++_testGeneration;}
@end
