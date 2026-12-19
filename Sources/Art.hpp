#pragma once
#import <Cocoa/Cocoa.h>
#include "DeskState.hpp"
#include "Play.hpp"
#include "Scenes.hpp"

struct Pose {
    Action action = Action::Think;
    double clock = 0, phase = 0, page = 0, typingProgress = 0;
    Trick trick = Trick::None;
    Round round = Round::Off;
    Sticker sticker = Sticker::Plain;
    double playAge = 0, shotOffset = 0, workAge = -1;
    int shotCount = 0;
    unsigned hitMask = 0;
    int paperMark = 0;
    bool gathering = false;
    bool shotHit = false;
    bool reducedMotion = false;
    bool keyboardSync=false, leftMouse=false, rightMouse=false;
    int keyCode=0;unsigned keyboardAccent=0xdab270;
    double keyAge=100, cursorX=0, cursorY=0;
    Scene scene = Scene::Desk;
    double sceneAge = 0, sceneRate = 4, caughtAge = -1;
    bool sceneEvent = false;
    void advance(Action next, double keySpeed, double dt, unsigned keyDelta,
                 unsigned scrollDelta, bool reduceMotion);
};
constexpr double artWidth = 360, artHeight = 270;
inline NSRect pressPaperHitArea() { return NSMakeRect(850,745,212,134); }
inline NSRect coffeeHitArea() { return NSMakeRect(780,652,147,92); }
void drawWorkProps(CGContextRef graphics, const Pose &pose);
int workGestureStage(Trick trick, double age);
void drawPlay(CGContextRef graphics, const Pose &pose);
void drawDesk(CGContextRef graphics, const Pose &pose);
NSBitmapImageRep *deskBitmap(int width, const Pose &pose);
bool deskHitAt(const Pose &pose, NSBitmapImageRep *mask, NSPoint artPoint);
