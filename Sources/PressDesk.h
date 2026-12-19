#pragma once
#import <Cocoa/Cocoa.h>
#import "DeskState.hpp"

@interface PressDesk : NSObject
- (instancetype)initWithDefaults:(NSUserDefaults *)defaults;
- (void)openNear:(NSRect)desk screen:(NSScreen *)screen;
- (void)observe:(Sample)sample keys:(unsigned)keys scrolls:(unsigned)scrolls at:(double)now elapsed:(double)dt;
- (void)interrupt;
- (void)hide;
@property(nonatomic,readonly) NSInteger paperMark; // 0 absent, 1 gathering, 2–4 sources, 5 printed.
@property(nonatomic,readonly) BOOL gathering;
@property(nonatomic,readonly) BOOL editing;
@property(nonatomic,readonly) BOOL scrollingPaper;
@property(nonatomic,copy) void (^changed)(void);
@end
