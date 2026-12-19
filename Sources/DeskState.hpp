#pragma once
#include <algorithm>
#include <cmath>
#include <cstdint>

enum class Action { Think, Type, Read, Reference, Meeting, Rest, Away, Return };
enum class Context { Auto, Write, Review, Meeting, Rest };

struct Sample {
    uint32_t keys, scrolls, clicks;
    double keyAge, scrollAge, idleAge;
};

struct Rhythm {
    Action action = Action::Think;
    double speed = 0;
    uint32_t keys = 0, scrolls = 0, clicks = 0;
    double lastKey = -100, lastScroll = -100, lastChange = -100, welcome = -100;
    double lastSwitch = -100, referenceUntil = -100, lastSample = -1;
    bool initialized = false;
    Context context = Context::Auto;

    void reset(const Sample &s, double now, bool returning = false) {
        keys = s.keys; scrolls = s.scrolls; clicks = s.clicks;
        lastKey = lastScroll = lastSwitch = referenceUntil = -100;
        speed = 0; lastSample = now; initialized = true;
        welcome = returning ? now + 1.6 : -100;
    }
    void applicationChanged(double now) {
        // One quick switch can be incidental. Only animate a cluster, then cool down.
        if (now - lastSwitch < 8 && now - lastChange > 10) {
            referenceUntil = now + 1.6; lastChange = now;
        }
        lastSwitch = now;
    }
    Action update(const Sample &s, double now) {
        if (!initialized) reset(s, now);
        const uint32_t k = s.keys - keys, w = s.scrolls - scrolls;
        const double dt = std::clamp(now - lastSample, 0.001, 1.0);
        speed = std::min(14.0, speed * std::exp(-dt / 0.55) + std::min(k, 12u) / 0.55);
        if (k) lastKey = now - std::max(0., s.keyAge);
        if (w) lastScroll = now - std::max(0., s.scrollAge);
        if (action == Action::Away && s.idleAge < 1) welcome = now + 1.6;
        keys = s.keys; scrolls = s.scrolls; clicks = s.clicks; lastSample = now;
        if (context == Context::Meeting) action = Action::Meeting;
        else if (context == Context::Rest) action = Action::Rest;
        else if (now < welcome) action = Action::Return;
        else if (s.idleAge > 180 && context == Context::Auto) action = Action::Away;
        else if (now - lastKey < .84 && lastKey >= lastScroll) action = Action::Type;
        else if (now - lastScroll < 2.3 && lastScroll > lastKey) action = Action::Read;
        else if (now < referenceUntil) action = Action::Reference;
        else action = context == Context::Review ? Action::Read : Action::Think;
        return action;
    }
};

