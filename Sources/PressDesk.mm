#import "PressDesk.h"
#import "PressCopy.h"
#include <cmath>

namespace {
constexpr CGFloat width=364, margin=19, column=width-2*margin;
NSColor *ink() { return [NSColor colorWithSRGBRed:.18 green:.19 blue:.16 alpha:1]; }
NSColor *rust() { return [NSColor colorWithSRGBRed:.57 green:.24 blue:.15 alpha:1]; }
NSColor *muted() { return [NSColor colorWithSRGBRed:.32 green:.36 blue:.32 alpha:1]; }
NSColor *paper() { return [NSColor colorWithSRGBRed:.976 green:.957 blue:.901 alpha:1]; }
NSFont *face(CGFloat size, BOOL title=NO) {
    if (title) return [NSFont fontWithName:@"SongtiSC-Bold" size:size] ?: [NSFont boldSystemFontOfSize:size];
    return [NSFont systemFontOfSize:size];
}
NSString *editionName(Edition e) {
    switch(e) {
        case Edition::Voices: return @"人物版";
        case Edition::Records: return @"档案版";
        case Edition::Both: return @"双面合刊";
        case Edition::Draft: return @"采编中";
    }
}
double seconds(id value) {
    if (![value isKindOfClass:NSNumber.class]) return 0;
    double n=[value doubleValue];
    return std::isfinite(n)?std::clamp(n,0.,Issue::needed):0;
}
}
@interface PressPage : NSView
@end
@implementation PressPage
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)dirty { [paper() setFill]; NSRectFill(dirty); }
@end

@interface PressDesk () <NSTextFieldDelegate>
@end

@implementation PressDesk {
    NSUserDefaults *_defaults;
    Press _press;
    NSMutableArray<NSString *> *_notes;
    NSPanel *_window;
    NSScrollView *_scroll;
    PressPage *_page;
    NSRect _anchor;
    NSScreen *_screen;
    CGFloat _y;
    int _selected;
    BOOL _dirty;
    double _lastSave;
    NSTextField *_note, *_voiceState, *_recordState;
}
- (instancetype)initWithDefaults:(NSUserDefaults *)defaults {
    if ((self=[super init])) {
        _defaults=defaults;
        _notes=[@[@"",@"",@""] mutableCopy];
        NSArray *saved=[defaults arrayForKey:@"nightDeskPressV1"];
        for (int i=0;i<std::min<NSInteger>(3,saved.count);++i) {
            NSDictionary *row=saved[i];
            if (![row isKindOfClass:NSDictionary.class]) break;
            Issue &issue=_press.issues[i];
            issue.started=[row[@"started"] isEqual:@YES];
            if (!issue.started) break;
            issue.voices=seconds(row[@"voices"]); issue.records=seconds(row[@"records"]);
            id partner=row[@"partner"];
            if ([partner isEqual:@1] && issue.records>=Issue::needed) issue.partner=Edition::Voices;
            if ([partner isEqual:@2] && issue.voices>=Issue::needed) issue.partner=Edition::Records;
            if ([row[@"note"] isKindOfClass:NSString.class]) _notes[i]=row[@"note"];
            NSInteger raw=[row[@"edition"] isKindOfClass:NSNumber.class]?[row[@"edition"] integerValue]:0;
            if (raw<1 || raw>3 || !issue.canPrint(Edition(raw))) break;
            issue.edition=Edition(raw);
        }
    }
    return self;
}
- (void)save {
    if (!_dirty) return;
    NSMutableArray *rows=[NSMutableArray array];
    for (int i=0;i<3;++i) {
        const Issue &s=_press.issues[i];
        [rows addObject:@{@"started":@(s.started), @"edition":@(int(s.edition)), @"voices":@(s.voices),
                          @"records":@(s.records), @"partner":@(int(s.partner)), @"note":_notes[i]}];
    }
    [_defaults setObject:rows forKey:@"nightDeskPressV1"];
    _dirty=NO;
}
- (BOOL)gathering {
    int i=_press.current();
    return i<3 && _press.issues[i].started;
}
- (NSInteger)paperMark {
    if (self.gathering) return 1+_press.issues[_press.current()].evidence();
    return _press.current()>0?5:0;
}
- (BOOL)editing { return _window.keyWindow; }
- (BOOL)scrollingPaper { return _window.visible && NSPointInRect(NSEvent.mouseLocation,_window.frame); }
- (void)interrupt { _press.interrupt(); [self save]; }
- (void)hide { [self interrupt]; [_window orderOut:nil]; }
- (void)observe:(Sample)s keys:(unsigned)k scrolls:(unsigned)w at:(double)now elapsed:(double)dt {
    if (!self.gathering) return;
    NSInteger mark=self.paperMark;
    if (!_press.observe(now,dt,k,s.keyAge,w,s.scrollAge)) return;
    _dirty=YES;
    if (mark!=self.paperMark || now-_lastSave>=4) { [self save]; _lastSave=now; }
    if (mark!=self.paperMark) {
        if (_window.visible && _selected==_press.current()) [self render];
        if (self.changed) self.changed();
    } else if (_window.visible && _selected==_press.current()) [self updateProgress];
}
- (void)makeWindow {
    _window=[[NSPanel alloc] initWithContentRect:NSMakeRect(0,0,width,330)
        styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskUtilityWindow|NSWindowStyleMaskNonactivatingPanel
        backing:NSBackingStoreBuffered defer:NO];
    _window.appearance=[NSAppearance appearanceNamed:NSAppearanceNameAqua];
    _window.becomesKeyOnlyIfNeeded=YES;
    _window.title=@"末班小报"; _window.releasedWhenClosed=NO;
    _window.backgroundColor=paper(); _window.hidesOnDeactivate=NO;
    _window.level=NSFloatingWindowLevel+2;
    _window.collectionBehavior=NSWindowCollectionBehaviorMoveToActiveSpace|NSWindowCollectionBehaviorFullScreenAuxiliary;
    _scroll=[[NSScrollView alloc] initWithFrame:_window.contentView.bounds];
    _scroll.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;
    _scroll.drawsBackground=YES; _scroll.backgroundColor=paper();
    _scroll.hasVerticalScroller=YES; _scroll.scrollerStyle=NSScrollerStyleOverlay; _scroll.autohidesScrollers=YES;
    _window.contentView=_scroll;
}
- (void)openNear:(NSRect)desk screen:(NSScreen *)screen {
    if (!screen) return;
    if (!_window) [self makeWindow];
    _anchor=desk; _screen=screen;
    _selected=std::min(_press.current(),2);
    [self render];
    [_window orderFrontRegardless];
}
- (NSTextField *)label:(NSString *)value size:(CGFloat)size color:(NSColor *)color title:(BOOL)title {
    NSTextField *f=[NSTextField wrappingLabelWithString:value];
    f.font=face(size,title); f.textColor=color;
    f.allowsDefaultTighteningForTruncation=NO; f.maximumNumberOfLines=0;
    f.preferredMaxLayoutWidth=column;
    NSSize fit=[f.cell cellSizeForBounds:NSMakeRect(0,0,column,2000)];
    f.frame=NSMakeRect(margin,_y,column,ceil(fit.height)+2);
    [_page addSubview:f];
    _y=NSMaxY(f.frame)+5;
    return f;
}
- (void)rule {
    _y+=2;
    NSBox *rule=[[NSBox alloc] initWithFrame:NSMakeRect(margin,_y,column,1)];
    rule.boxType=NSBoxSeparator; [_page addSubview:rule]; _y+=10;
}
- (NSButton *)button:(NSString *)name action:(SEL)action tag:(NSInteger)tag x:(CGFloat)x {
    NSButton *b=[NSButton buttonWithTitle:name target:self action:action];
    b.bezelStyle=NSBezelStyleRounded; b.tag=tag; b.font=face(12);
    [b sizeToFit]; NSSize s=b.frame.size;
    b.frame=NSMakeRect(x,_y,s.width+3,std::max<CGFloat>(25,s.height));
    [_page addSubview:b]; return b;
}
- (void)updateProgress {
    const Issue &s=_press.issues[_selected];
    if (_voiceState) _voiceState.stringValue=s.voices==0?@"口述　等你动笔":s.voices<6?@"口述　搭档在听录音…":@"口述　正在誊最后几句…";
    if (_recordState) _recordState.stringValue=s.records==0?@"档案　等你翻资料":s.records<6?@"档案　搭档在翻旧档…":@"档案　正在对最后一页…";
}
- (void)render {
    _note=nil; _voiceState=nil; _recordState=nil;
    _page=[[PressPage alloc] initWithFrame:NSMakeRect(0,0,width,480)];
    _y=9;
    const int current=_press.current();
    if (current>0) {
        for (int i=0;i<=std::min(current,2);++i) {
            NSString *name=[NSString stringWithFormat:@"第 %d 期",i+1];
            CGFloat x=margin+i*74;
            if (i==_selected) {
                NSTextField *here=[NSTextField labelWithString:name];
                here.font=face(13,YES); here.textColor=rust(); here.alignment=NSTextAlignmentCenter;
                here.frame=NSMakeRect(x,_y+4,62,20); [_page addSubview:here];
            } else [self button:name action:@selector(selectIssue:) tag:i x:x];
        }
        _y+=35; [self rule];
    } else _y+=6;
    const Issue &s=_press.issues[_selected];
    Edition prev=_selected?_press.issues[_selected-1].edition:Edition::Draft;
    Story copy=storyFor(_selected,prev);
    BOOL printed=s.edition!=Edition::Draft;
    NSString *status=printed?editionName(s.edition):s.started?@"采编桌":@"待开稿";
    [self label:[NSString stringWithFormat:@"末班小报　／　夜班街区　　%02d · %@",_selected+1,status] size:12 color:rust() title:YES];
    [self label:printed?copy.headline(s.edition):copy.question size:24 color:ink() title:YES];
    _y+=3;
    if (printed) {
        if (int(s.edition)&1) [self label:copy.voice size:14 color:ink() title:NO];
        if (int(s.edition)&2) [self label:copy.record size:14 color:ink() title:NO];
        [self rule];
        [self label:copy.aftermath(s.edition) size:15 color:rust() title:YES];
        if (_notes[_selected].length)
            [self label:[@"主编手记　" stringByAppendingString:_notes[_selected]] size:13 color:muted() title:NO];
        if (_selected<2) {
            [self button:@"翻到下一期 →" action:@selector(selectIssue:) tag:_selected+1 x:margin]; _y+=30;
        } else [self label:@"夜班街区 · 全三期印毕" size:12 color:muted() title:YES];
    } else {
        [self label:copy.pitch size:14 color:ink() title:NO];
        if (_selected && _notes[_selected-1].length)
            [self label:[@"你上期留下的话　" stringByAppendingString:_notes[_selected-1]] size:13 color:muted() title:NO];
        [self rule];
        const Edition beat=_press.usualBeat(_selected);
        if (!s.started && beat!=Edition::Draft) {
            NSString *routine=beat==Edition::Voices?@"搭档把耳机挂在椅背上。「老规矩，你先查到档案，口述那边我接。」":@"搭档把档案夹拖到自己这边。「老规矩，你先拿到口述，旧档我来核。」";
            [self label:routine size:13 color:rust() title:NO];
        }
        if (!s.started) {
            [self label:@"你敲键盘，他就誊口述。你滚动翻页，他就核旧档。每条线约需 12 秒。点键盘右侧的小报，随时回来看稿。" size:13 color:muted() title:NO];
            [self button:@"一起开稿" action:@selector(startIssue:) tag:0 x:margin]; _y+=30;
        } else {
            unsigned evidence=s.evidence();
            if (evidence&1) [self label:[@"口述　" stringByAppendingString:copy.voice] size:14 color:ink() title:NO];
            else _voiceState=[self label:@"口述　等你动笔" size:13 color:muted() title:NO];
            if (evidence&2) [self label:[@"档案　" stringByAppendingString:copy.record] size:14 color:ink() title:NO];
            else _recordState=[self label:@"档案　等你翻资料" size:13 color:muted() title:NO];
            [self updateProgress];
            if (s.partner!=Edition::Draft) {
                NSString *beatName=s.partner==Edition::Voices?@"口述":@"旧档";
                NSString *caption=evidence==3?[NSString stringWithFormat:@"搭档对完%@，啪地把第二份材料扣在你的稿子上。",beatName]:[NSString stringWithFormat:@"搭档接了%@。「你忙你的，我在隔壁对。」你接着忙，等小报上叠出第二张纸就回来定版。",beatName];
                [self label:caption size:13 color:rust() title:NO];
            } else if (s.missingLead()!=Edition::Draft) {
                NSString *task=s.missingLead()==Edition::Voices?@"让搭档听口述":@"让搭档核旧档";
                [self button:task action:@selector(assignPartner:) tag:0 x:margin]; _y+=30;
            }
            _y+=3;
            _note=[NSTextField textFieldWithString:_notes[_selected]];
            _note.placeholderString=@"留一句主编手记（可选，随本期印出）";
            _note.accessibilityLabel=@"主编手记";
            _note.frame=NSMakeRect(margin,_y,column,24); _note.font=face(12);
            [_page addSubview:_note]; _y+=32;
            _note.delegate=self;
            if (evidence) {
                [self label: evidence==3?(_selected==2?@"收刊号的两条材料都到了。这次的头版会留在夜班街区。":@"两条材料都到了。定下头版，就沿那条线追下一期。"):@"这条线可以付印了。也可以再追另一条，让两边同上头版。" size:13 color:muted() title:NO];
                for (Edition e:{Edition::Voices,Edition::Records,Edition::Both}) {
                    if (!s.canPrint(e)) continue;
                    NSString *name=[NSString stringWithFormat:@"印%@　·　%@",editionName(e),copy.headline(e)];
                    [self button:name action:@selector(printIssue:) tag:int(e) x:margin]; _y+=29;
                }
            } else {
                [self label:@"先回工位。键盘旁小报的夹子变红，就有材料可以看了。" size:13 color:muted() title:NO];
            }
        }
    }
    _y+=9;
    [_page setFrameSize:NSMakeSize(width,_y)]; _scroll.documentView=_page;
    NSScreen *screen=_screen ?: NSScreen.mainScreen;
    NSRect safe=NSInsetRect(screen.visibleFrame,5,5);
    CGFloat h=std::min(_y,NSHeight(safe)-32);
    NSSize framed=[_window frameRectForContentRect:NSMakeRect(0,0,width,h)].size;
    CGFloat x=NSMaxX(_anchor)-framed.width;
    CGFloat y=NSMaxY(_anchor)+5;
    if (y+framed.height>NSMaxY(safe)) y=NSMinY(_anchor)-framed.height-5;
    x=std::clamp(x,NSMinX(safe),std::max(NSMinX(safe),NSMaxX(safe)-framed.width));
    y=std::clamp(y,NSMinY(safe),std::max(NSMinY(safe),NSMaxY(safe)-framed.height));
    [_window setFrame:NSMakeRect(x,y,framed.width,framed.height) display:YES];
    [_page scrollPoint:NSZeroPoint];
}
- (void)controlTextDidChange:(NSNotification *)n {
    if (n.object!=_note || _selected!=_press.current()) return;
    _notes[_selected]=_note.stringValue;
    _dirty=YES; [self save];
}
- (void)selectIssue:(NSButton *)button {
    if (button.tag<0 || button.tag>std::min(_press.current(),2)) return;
    _selected=(int)button.tag; [self render];
}
- (void)startIssue:(id)sender {
    if (_selected!=_press.current() || !_press.start()) return;
    _dirty=YES; [self save]; if (self.changed) self.changed();
    [_window orderOut:nil];
}
- (void)assignPartner:(id)sender {
    if (_selected!=_press.current() || !_press.assignPartner()) return;
    _dirty=YES; [self save]; [_window orderOut:nil];
}
- (void)printIssue:(NSButton *)button {
    if (_selected!=_press.current() || !_press.publish(Edition(button.tag))) return;
    _dirty=YES; [self save]; [self render]; if (self.changed) self.changed();
}
@end
