#import "DeskInput.h"
@interface BDDeskInput ()
- (void)observe:(CGEventType)type event:(CGEventRef)event;
@end
static CGEventRef inputEvent(CGEventTapProxy proxy,CGEventType type,CGEventRef event,void *context) {
    [(__bridge BDDeskInput *)context observe:type event:event];
    return event; // Listen-only; never suppress or rewrite another app's input.
}
@implementation BDDeskInput { CFMachPortRef _tap;CFRunLoopSourceRef _source; }
- (BOOL)monitoring {return _tap&&CGEventTapIsEnabled(_tap);}
- (void)start {
    if(_tap||!CGPreflightListenEventAccess())return;
    CGEventMask events=CGEventMaskBit(kCGEventKeyDown)|CGEventMaskBit(kCGEventKeyUp)|CGEventMaskBit(kCGEventLeftMouseDown)|CGEventMaskBit(kCGEventLeftMouseUp)|CGEventMaskBit(kCGEventRightMouseDown)|CGEventMaskBit(kCGEventRightMouseUp);
    _tap=CGEventTapCreate(kCGSessionEventTap,kCGHeadInsertEventTap,kCGEventTapOptionListenOnly,events,inputEvent,(__bridge void *)self);
    if(!_tap)return;_source=CFMachPortCreateRunLoopSource(nullptr,_tap,0);CFRunLoopAddSource(CFRunLoopGetMain(),_source,kCFRunLoopCommonModes);CGEventTapEnable(_tap,true);
}
- (void)observe:(CGEventType)type event:(CGEventRef)event {
    if(type==kCGEventTapDisabledByTimeout||type==kCGEventTapDisabledByUserInput){[self reset];if(_tap)CGEventTapEnable(_tap,true);return;}
    if(type==kCGEventKeyDown){_lastKey=(int)CGEventGetIntegerValueField(event,kCGKeyboardEventKeycode);_lastKeyAt=NSProcessInfo.processInfo.systemUptime;}
    // Only keycodes and button state. No unicode, text, log or event history.
    if(type==kCGEventLeftMouseDown)_leftDown=YES;
    if(type==kCGEventLeftMouseUp)_leftDown=NO;
    if(type==kCGEventRightMouseDown)_rightDown=YES;
    if(type==kCGEventRightMouseUp)_rightDown=NO;
}
- (void)requestAccess {if(CGRequestListenEventAccess())[self start];}
- (void)reset {_lastKeyAt=0;_leftDown=NO;_rightDown=NO;}
- (void)stop {if(_source){CFRunLoopRemoveSource(CFRunLoopGetMain(),_source,kCFRunLoopCommonModes);CFRelease(_source);_source=nullptr;}if(_tap){CFMachPortInvalidate(_tap);CFRelease(_tap);_tap=nullptr;}[self reset];}
- (void)dealloc {[self stop];}
@end
