#pragma once
#import <CoreGraphics/CoreGraphics.h>
#include "DeskState.hpp"

inline Sample currentSample() {
    auto source=kCGEventSourceStateCombinedSessionState;
    auto count=[&](CGEventType t){return CGEventSourceCounterForEventType(source,t);};
    auto age=[&](CGEventType t){return CGEventSourceSecondsSinceLastEventType(source,t);};
    return {count(kCGEventKeyDown),count(kCGEventScrollWheel),count(kCGEventLeftMouseDown),
            age(kCGEventKeyDown),age(kCGEventScrollWheel),age(kCGAnyInputEventType)};
}

