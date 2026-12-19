#pragma once
#import <Cocoa/Cocoa.h>
#include "CoWork.hpp"

@interface BDCoWorkDesk : NSObject
- (instancetype)initWithDefaults:(NSUserDefaults *)defaults;
- (void)openNear:(NSRect)desk screen:(NSScreen *)screen;
- (void)followDesk:(NSRect)desk screen:(NSScreen *)screen;
- (BOOL)startMinutes:(int)minutes at:(double)now;
- (void)tick:(double)now;
- (void)pause;
- (BOOL)resumeAt:(double)now;
- (void)stop;
- (void)hide;
@property(nonatomic,readonly) BOOL active, paused, resting;
@property(nonatomic,readonly) NSInteger totalRounds, totalMinutes, todayRounds;
@property(nonatomic,readonly) double restAge;
@property(nonatomic,readonly) NSString *menuTitle;
@property(nonatomic,copy) void (^willStart)(void);
@property(nonatomic,copy) void (^changed)(void);
@property(nonatomic,copy) void (^notice)(NSString *message);
@property(nonatomic,copy) void (^coffee)(void);
@end
